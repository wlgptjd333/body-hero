extends Node
## 화면·소리·카메라·키 설정. 바꾸면 바로 적용하고 저장한다.

signal camera_changed

const SIZES: Array[Vector2i] = [Vector2i(1152, 648), Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]
const MOTIONS := {1.0: "그대로", 0.4: "약하게", 0.0: "끄기"}
const BUSES := {"Master": "전체", "Music": "배경음악", "SFX": "효과음"}
const SENSITIVITIES := {
	"safe": {"name": "차분하게", "desc": "헛나가는 주먹이 가장 적은 대신 조금 늦습니다."},
	"normal": {"name": "보통", "desc": "빠르기와 정확도가 고릅니다. 먼저 이걸로 해 보세요."},
	"fast": {"name": "예민하게", "desc": "작은 동작도 바로 잡지만 가끔 헛나갑니다."},
}
const KEY_ACTIONS := {
	"punch_left": "왼손 펀치", "punch_right": "오른손 펀치", "upper_left": "왼손 어퍼컷",
	"upper_right": "오른손 어퍼컷", "guard": "가드", "squat": "스쿼트",
}

var window_size := SIZES[0]
var fullscreen := false
var volumes := {"Master": 1.0, "Music": 1.0, "SFX": 1.0}
var motion := 1.0          ## 화면 흔들림·번쩍임의 세기
var camera_index := 0
var sensitivity := "normal"
var camera_preview := false

var _path := "user://display_settings.cfg"
var _keys_path := "user://input.cfg"


func _ready() -> void:
	_load()
	_load_keys()
	apply_window()
	for bus: String in volumes:
		_apply_volume(bus)


func set_window(p_size: Vector2i, p_fullscreen: bool) -> void:
	window_size = p_size
	fullscreen = p_fullscreen
	apply_window()
	_save()


func apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var win := get_tree().root
	win.mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
	if not fullscreen:
		win.size = window_size
		win.move_to_center()


func set_motion(v: float) -> void:
	motion = v if MOTIONS.has(v) else 1.0
	_save()


func set_volume(bus: String, v: float) -> void:
	volumes[bus] = clampf(v, 0.0, 1.0)
	_apply_volume(bus)
	_save()


func _apply_volume(bus: String) -> void:
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(i, volumes[bus] <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(volumes[bus], 0.001)))


func set_camera(index: int, p_sensitivity: String, preview: bool) -> void:
	if index == camera_index and p_sensitivity == sensitivity and preview == camera_preview:
		return
	camera_index = clampi(index, 0, 9)
	sensitivity = p_sensitivity if SENSITIVITIES.has(p_sensitivity) else "normal"
	camera_preview = preview
	_save()
	camera_changed.emit()


# ── 키 ──

func key_text(action: String) -> String:
	var names := _codes(action).map(func(c: int) -> String: return OS.get_keycode_string(c))
	return " / ".join(names) if not names.is_empty() else "없음"


## 다른 동작이 쓰던 키면 그쪽에서 뺀다.
func bind_key(action: String, physical: int) -> void:
	for other: String in KEY_ACTIONS:
		if other != action and physical in _codes(other):
			_set_codes(other, _codes(other).filter(func(c: int) -> bool: return c != physical))
	_set_codes(action, [physical])
	_save_keys()


func reset_keys() -> void:
	InputMap.load_from_project_settings()
	DirAccess.remove_absolute(_keys_path)


func _codes(action: String) -> Array:
	return InputMap.action_get_events(action).filter(func(e: InputEvent) -> bool: return e is InputEventKey) \
		.map(func(e: InputEventKey) -> int: return e.physical_keycode)


func _set_codes(action: String, codes: Array) -> void:
	InputMap.action_erase_events(action)
	for c: int in codes:
		var ev := InputEventKey.new()
		ev.physical_keycode = c as Key
		InputMap.action_add_event(action, ev)


func _load_keys() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(_keys_path) != OK:
		return
	for action: String in KEY_ACTIONS:
		if cfg.has_section_key("input", action):
			var codes := [int(cfg.get_value("input", action)), int(cfg.get_value("input", action + "_aux", 0))]
			_set_codes(action, codes.filter(func(c: int) -> bool: return c > 0))


func _save_keys() -> void:
	var cfg := ConfigFile.new()
	for action: String in KEY_ACTIONS:
		var codes := _codes(action)
		cfg.set_value("input", action, codes[0] if codes.size() > 0 else 0)
		if codes.size() > 1:
			cfg.set_value("input", action + "_aux", codes[1])
	cfg.save(_keys_path)


# ── 파일 ──

func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(_path) != OK:
		return
	var s := Vector2i(int(cfg.get_value("display", "width", 0)), int(cfg.get_value("display", "height", 0)))
	window_size = s if s.x >= 640 and s.y >= 360 else SIZES[0]
	fullscreen = int(cfg.get_value("display", "window_mode", 0)) != 0
	var m := float(cfg.get_value("display", "motion", 1.0))
	motion = m if MOTIONS.has(m) else 1.0
	for bus: String in volumes:
		volumes[bus] = clampf(float(cfg.get_value("audio", bus, 1.0)), 0.0, 1.0)
	camera_index = clampi(int(cfg.get_value("camera", "index", 0)), 0, 9)
	camera_preview = bool(cfg.get_value("camera", "preview", false))
	# v1.1까지의 프로필(ml_speed_profile) 5개는 새 인식 모델과 맞지 않아 모두 '기본'에서 시작한다
	var sens := str(cfg.get_value("camera", "sensitivity", "normal"))
	sensitivity = sens if SENSITIVITIES.has(sens) else "normal"


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("display", "width", window_size.x)
	cfg.set_value("display", "height", window_size.y)
	cfg.set_value("display", "window_mode", int(fullscreen))
	cfg.set_value("display", "motion", motion)
	for bus: String in volumes:
		cfg.set_value("audio", bus, volumes[bus])
	cfg.set_value("camera", "index", camera_index)
	cfg.set_value("camera", "sensitivity", sensitivity)
	cfg.set_value("camera", "preview", camera_preview)
	cfg.save(_path)
