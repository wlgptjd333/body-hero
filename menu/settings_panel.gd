extends "res://menu/popup.gd"
## 설정: 웹캠, 소리, 화면, 조작, 내 정보. 바꾸면 바로 적용하고 저장한다.

const CameraScan := preload("res://webcam/camera_scan.gd")
const PoseView := preload("res://webcam/pose_view.gd")
const TABS: Array[String] = ["웹캠", "소리", "화면", "조작", "내 정보"]
const VIEW_WIDTH := 330.0

var _tab := 0
var _cameras: Array = []
var _scanning := false
var _wait_key := ""        ## 새 키를 기다리는 동작
var _confirm_reset := false


func _init() -> void:
	super("설정", 900, 580)


func _build(box: VBoxContainer) -> void:
	tabs(TABS, _tab, func(i: int) -> void:
		_tab = i
		_wait_key = ""
		_confirm_reset = false)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 0)
	[_webcam, _sound, _screen, _keys, _me][_tab].call(list)
	for row: Control in list.get_children():   # 줄이 적은 갈래는 넉넉하게
		row.custom_minimum_size.y = 84 if list.get_child_count() <= 5 and _tab > 0 else 0
	if _tab == 0:
		var row := UITheme.row([_pose_view(), list])
		row.add_theme_constant_override("separation", 22)
		box.add_child(row)
	else:
		box.add_child(list)


# ── 웹캠 ──

## 지금 웹캠에 잡힌 모습. 바꾼 것이 잘 먹히는지 바로 볼 수 있다.
func _pose_view() -> Control:
	var view := PoseView.new()
	view.always_box = true
	view.custom_minimum_size = Vector2(VIEW_WIDTH, VIEW_WIDTH * 0.75 + 60.0)
	view.size_flags_vertical = SIZE_SHRINK_BEGIN
	var status := UITheme.label("", "HudText", true)
	status.name = "Status"
	status.add_theme_font_size_override("font_size", 18)
	status.position = Vector2(0, VIEW_WIDTH * 0.75 + 8.0)
	status.size = Vector2(VIEW_WIDTH, 50)
	view.add_child(status)
	return view


func _webcam(list: Control) -> void:
	var s := Settings
	var cams := _cameras.duplicate()
	if not s.camera_index in cams:
		cams.append(s.camera_index)
	cams.sort()
	var pick := options(cams.map(func(i: int) -> String: return "%d번" % (i + 1)), cams.find(s.camera_index),
		func(i: int) -> void: s.set_camera(cams[i], s.sensitivity, s.camera_preview))
	pick.custom_minimum_size.x = 90
	var find := UITheme.button("찾는 중" if _scanning else "다시 찾기", _scan)
	find.disabled = _scanning
	line("카메라", [pick, find], "", list)
	for k: String in s.SENSITIVITIES:
		var on: bool = s.sensitivity == k
		var b := UITheme.button("쓰는 중" if on else "고르기", func() -> void:
			s.set_camera(s.camera_index, k, s.camera_preview)
			refresh.call_deferred(), "ChosenButton" if on else "")
		b.custom_minimum_size.x = 92
		line(s.SENSITIVITIES[k]["name"], [b], s.SENSITIVITIES[k]["desc"], list)
	line("웹캠 영상 창", [_check(s.camera_preview, func(on: bool) -> void: s.set_camera(s.camera_index, s.sensitivity, on))],
		"인식하는 영상을 따로 띄웁니다.", list)


func _scan() -> void:
	_scanning = true
	refresh.call_deferred()
	var found: Array = await CameraScan.run(get_tree())
	_scanning = false
	_cameras = found
	if is_inside_tree():
		refresh()


# ── 소리, 화면 ──

func _sound(list: Control) -> void:
	for bus: String in Settings.BUSES:
		var percent := UITheme.label("%.0f" % (Settings.volumes[bus] * 100.0), "Stat")
		percent.size_flags_horizontal = SIZE_FILL
		percent.custom_minimum_size.x = 76
		percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var slider := HSlider.new()
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = Settings.volumes[bus]
		slider.custom_minimum_size.x = 420
		slider.value_changed.connect(func(v: float) -> void:
			Settings.set_volume(bus, v)
			percent.text = "%.0f" % (v * 100.0))
		slider.drag_ended.connect(func(_changed: bool) -> void:
			if bus != "Music":
				Sfx.play("hit"))   # 얼마나 큰지 들려준다
		line(Settings.BUSES[bus], [slider, percent], "", list)


func _screen(list: Control) -> void:
	var s := Settings
	line("전체 화면", [_check(s.fullscreen, func(on: bool) -> void: s.set_window(s.window_size, on))], "", list)
	if not s.fullscreen:
		var sizes := s.SIZES.duplicate()
		if not s.window_size in sizes:
			sizes.append(s.window_size)
		line("창 크기", [options(sizes.map(func(v: Vector2i) -> String: return "%d × %d" % [v.x, v.y]), sizes.find(s.window_size),
			func(i: int) -> void: s.set_window(sizes[i], false))], "", list)
	var motions := s.MOTIONS.keys()
	line("화면 흔들림과 번쩍임", [options(s.MOTIONS.values(), motions.find(s.motion), func(i: int) -> void:
		s.set_motion(motions[i])
		ScreenFx.flash(UITheme.C_WARN, 0.3))], "어지러우면 줄이세요. 피해나 판정은 그대로입니다.", list)


func _check(on: bool, on_toggle: Callable) -> Button:
	var b := UITheme.button("켜짐" if on else "꺼짐", func() -> void:
		on_toggle.call(not on)
		refresh.call_deferred(), "ChosenButton" if on else "")
	b.custom_minimum_size.x = 92
	return b


# ── 조작 ──

func _keys(list: Control) -> void:
	for a: String in Settings.KEY_ACTIONS:
		var b := UITheme.button("새 키를 누르세요" if a == _wait_key else Settings.key_text(a), func() -> void:
			_wait_key = a
			refresh.call_deferred())
		b.custom_minimum_size.x = 220
		b.focus_mode = FOCUS_NONE
		line(Settings.KEY_ACTIONS[a], [b], "", list)
	var back := UITheme.button("처음 키로 되돌리기", func() -> void:
		Settings.reset_keys()
		refresh.call_deferred())
	line("", [back], "", list)


func _input(event: InputEvent) -> void:
	if _wait_key == "" or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	var key := event as InputEventKey
	if key.physical_keycode != KEY_ESCAPE:
		Settings.bind_key(_wait_key, key.physical_keycode)
	_wait_key = ""
	refresh.call_deferred()


# ── 내 정보 ──

func _me(list: Control) -> void:
	var w := GameState.workout
	var genders := w.GENDERS.keys()
	line("키", [number(w.height_cm, 120, 220, 0.5, "cm", func(v: float) -> void: w.set_body(v, w.weight_kg, w.age, w.gender))], "몸 정보는 태운 열량을 어림할 때만 쓰고, 이 컴퓨터에만 저장합니다.", list)
	line("체중", [number(w.weight_kg, 30, 180, 0.5, "kg", func(v: float) -> void: w.set_body(w.height_cm, v, w.age, w.gender))], "", list)
	line("나이", [number(w.age, 10, 100, 1, "세", func(v: float) -> void: w.set_body(w.height_cm, w.weight_kg, int(v), w.gender))], "", list)
	line("성별", [options(w.GENDERS.values(), genders.find(w.gender),
		func(i: int) -> void: w.set_body(w.height_cm, w.weight_kg, w.age, genders[i]))], "", list)
	line("처음부터 다시 하기", [UITheme.button("정말 지우기" if _confirm_reset else "모두 지우기", _reset, "DangerButton")],
		"되돌릴 수 없습니다. 한 번 더 누르면 지웁니다." if _confirm_reset else "전적, 스웨트, 산 물건, 업적, 운동 기록을 지웁니다.", list)


func _reset() -> void:
	if _confirm_reset:
		GameState.reset_all()
	_confirm_reset = not _confirm_reset
	refresh.call_deferred()
