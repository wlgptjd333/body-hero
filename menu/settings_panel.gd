extends "res://menu/popup.gd"
## 설정: 웹캠, 화면, 소리, 내 몸 정보, 키, 초기화. 바꾸면 바로 저장된다.

const CameraScan := preload("res://webcam/camera_scan.gd")

var _cameras: Array = []
var _scanning := false
var _wait_key := ""        ## 새 키를 기다리는 동작
var _confirm_reset := false


func _init() -> void:
	super("설정", 640)


func _build(box: VBoxContainer) -> void:
	var s := Settings
	section("웹캠")
	var cams := _cameras.duplicate()
	if not s.camera_index in cams:
		cams.append(s.camera_index)
	cams.sort()
	var find := UITheme.button("찾는 중..." if _scanning else "다시 찾기", _scan)
	find.disabled = _scanning
	line("카메라", [options(cams.map(func(i: int) -> String: return "카메라 %d" % (i + 1)), cams.find(s.camera_index),
		func(i: int) -> void: s.set_camera(cams[i], s.sensitivity, s.camera_preview)), find])
	var sens := s.SENSITIVITIES.keys()
	line("동작 인식 민감도", [options(sens.map(func(k: String) -> String: return s.SENSITIVITIES[k]), sens.find(s.sensitivity),
		func(i: int) -> void: s.set_camera(s.camera_index, sens[i], s.camera_preview))])
	box.add_child(UITheme.label("동작이 멋대로 나가면 안정, 작은 동작이 자주 안 먹히면 민감을 고르세요.", "Caption", true))
	line("웹캠 영상 창 보기", [_check(s.camera_preview, func(on: bool) -> void: s.set_camera(s.camera_index, s.sensitivity, on))])

	section("화면")
	line("전체 화면", [_check(s.fullscreen, func(on: bool) -> void: s.set_window(s.window_size, on))])
	if not s.fullscreen:
		var sizes := s.SIZES.duplicate()
		if not s.window_size in sizes:
			sizes.append(s.window_size)
		line("창 크기", [options(sizes.map(func(v: Vector2i) -> String: return "%d × %d" % [v.x, v.y]), sizes.find(s.window_size),
			func(i: int) -> void: s.set_window(sizes[i], false))])

	section("소리")
	for bus: String in s.BUSES:
		var slider := HSlider.new()
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = s.volumes[bus]
		slider.custom_minimum_size.x = 260
		slider.size_flags_vertical = SIZE_SHRINK_CENTER
		slider.value_changed.connect(func(v: float) -> void: s.set_volume(bus, v))
		line(s.BUSES[bus], [slider])

	section("내 몸 정보 (칼로리 계산용)")
	var w := GameState.workout
	line("키", [number(w.height_cm, 120, 220, 0.5, "cm", func(v: float) -> void: w.set_body(v, w.weight_kg, w.age, w.gender))])
	line("체중", [number(w.weight_kg, 30, 180, 0.5, "kg", func(v: float) -> void: w.set_body(w.height_cm, v, w.age, w.gender))])
	line("나이", [number(w.age, 10, 100, 1, "세", func(v: float) -> void: w.set_body(w.height_cm, w.weight_kg, int(v), w.gender))])
	var genders := w.GENDERS.keys()
	line("성별", [options(w.GENDERS.values(), genders.find(w.gender),
		func(i: int) -> void: w.set_body(w.height_cm, w.weight_kg, w.age, genders[i]))])

	section("키보드")
	for a: String in s.KEY_ACTIONS:
		var b := UITheme.button("누를 키를 입력하세요" if a == _wait_key else s.key_text(a), func() -> void:
			_wait_key = a
			refresh.call_deferred())
		b.custom_minimum_size.x = 220
		b.focus_mode = FOCUS_NONE
		line(s.KEY_ACTIONS[a], [b])
	line("", [UITheme.button("키 기본값으로", func() -> void:
		s.reset_keys()
		refresh.call_deferred())])

	section("초기화")
	line("기록·재화·업적을 모두 지웁니다", [UITheme.button("정말 지우기" if _confirm_reset else "모두 지우기", _reset, "DangerButton")])


func _check(on: bool, on_toggle: Callable) -> Button:
	var b := UITheme.button("켜짐" if on else "꺼짐", func() -> void:
		on_toggle.call(not on)
		refresh.call_deferred(), "PrimaryButton" if on else "")
	b.custom_minimum_size.x = 110
	return b


func _input(event: InputEvent) -> void:
	if _wait_key == "" or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	get_viewport().set_input_as_handled()
	var key := event as InputEventKey
	if key.physical_keycode != KEY_ESCAPE:
		Settings.bind_key(_wait_key, key.physical_keycode)
	_wait_key = ""
	refresh.call_deferred()


func _scan() -> void:
	_scanning = true
	refresh.call_deferred()
	var found: Array = await CameraScan.run(get_tree())
	_scanning = false
	_cameras = found
	if is_inside_tree():
		refresh()


func _reset() -> void:
	if _confirm_reset:
		GameState.reset_all()
	_confirm_reset = not _confirm_reset
	refresh.call_deferred()
