extends GutTest
## 설정: 키 바꾸기, 소리, 카메라 찾기 결과. 사용자의 진짜 설정 파일은 건드리지 않는다.

const CameraScan := preload("res://webcam/camera_scan.gd")
const FILES: Array[String] = ["user://test_settings.cfg", "user://test_input.cfg"]

var s: Node


func before_each() -> void:
	_clean()
	s = _make()


func after_all() -> void:
	_clean()
	Settings._load_keys()
	for bus: String in Settings.volumes:
		Settings._apply_volume(bus)


func _clean() -> void:
	InputMap.load_from_project_settings()
	for f: String in FILES:
		DirAccess.remove_absolute(f)


func _make() -> Node:
	var n: Node = preload("res://autoload/settings.gd").new()
	n._path = FILES[0]
	n._keys_path = FILES[1]
	return autofree(n)


func test_binding_a_used_key_moves_it() -> void:
	assert_eq(s.key_text("punch_left"), "A / Z")
	s.bind_key("guard", KEY_Z)
	assert_eq(s.key_text("guard"), "Z")
	assert_eq(s.key_text("punch_left"), "A")


func test_keys_survive_restart_and_reset() -> void:
	s.bind_key("squat", KEY_X)
	InputMap.load_from_project_settings()
	_make()._load_keys()
	assert_eq(s.key_text("squat"), "X")
	assert_eq(s.key_text("punch_left"), "A / Z")
	s.reset_keys()
	assert_eq(s.key_text("squat"), "S")
	assert_false(FileAccess.file_exists(FILES[1]))


func test_volume_reaches_the_bus_and_is_saved() -> void:
	s.set_volume("SFX", 0.5)
	assert_almost_eq(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX")), linear_to_db(0.5), 0.01)
	s.set_volume("Music", 0.0)
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")))
	var again := _make()
	again._load()
	assert_eq(again.volumes, {"Master": 1.0, "Music": 0.0, "SFX": 0.5})


func test_old_settings_file_is_read() -> void:
	var c := ConfigFile.new()
	c.set_value("display", "width", 1600)
	c.set_value("display", "height", 900)
	c.set_value("display", "window_mode", 2)
	c.set_value("camera", "index", 1)
	c.set_value("camera", "ml_speed_profile", "rapid")
	c.save(FILES[0])
	s._load()
	assert_eq(s.window_size, Vector2i(1600, 900))
	assert_true(s.fullscreen)
	assert_eq(s.camera_index, 1)
	assert_eq(s.sensitivity, "normal")
	assert_eq(s.motion, 1.0)


func test_motion_is_saved_and_scales_shaking() -> void:
	s.set_motion(0.4)
	var again := _make()
	again._load()
	assert_eq(again.motion, 0.4)
	again.set_motion(7.0)
	assert_eq(again.motion, 1.0, "모르는 값은 기본으로")


func test_camera_change_is_announced_only_when_different() -> void:
	watch_signals(s)
	s.set_camera(0, "normal", false)
	assert_signal_not_emitted(s, "camera_changed")
	s.set_camera(2, "fast", false)
	assert_signal_emit_count(s, "camera_changed", 1)
	assert_eq([s.camera_index, s.sensitivity], [2, "fast"])


func test_camera_list_ignores_other_output() -> void:
	assert_eq(CameraScan.parse("[ WARN] x\n0\r\n2\n\n"), [0, 2])


func test_action_without_a_key_says_so() -> void:
	s.bind_key("squat", KEY_K)
	s.bind_key("guard", KEY_K)
	assert_eq(s.key_text("squat"), "없음")
