extends GutTest
## 웹캠 UDP 패킷 해석

const PacketReader := preload("res://webcam/packet_reader.gd")

var r: RefCounted


func before_each() -> void:
	r = PacketReader.new()


func _read(d: Dictionary) -> Variant:
	d.merge({"v": 3, "sid": 7, "st": "ready", "guard": 0, "act": [], "fps": 30, "pose": []})
	return r.read(JSON.stringify(d).to_utf8_buffer())


func _names(fresh: Array) -> Array:
	return fresh.map(func(a: Array) -> String: return a[1])


func test_new_action_is_reported_once_even_if_resent() -> void:
	_read({})
	assert_eq(_names(_read({"act": [[1, "punch_l", 100]]})), ["punch_l"])
	assert_eq(_names(_read({"act": [[1, "punch_l", 100]]})), [])
	assert_eq(_names(_read({"act": [[1, "punch_l", 100], [2, "upper_r", 100]]})), ["upper_r"])


func test_power_can_be_corrected_by_a_later_packet() -> void:
	_read({})
	assert_eq(_read({"act": [[1, "punch_l", 80]]}), [[1, "punch_l"]])
	assert_almost_eq(r.power(1), 0.8, 0.001)
	assert_eq(_read({"act": [[1, "punch_l", 140]]}), [], "같은 동작이 다시 나가지 않는다")
	assert_almost_eq(r.power(1), 1.4, 0.001)
	assert_eq(r.power(99), 1.0, "모르는 동작은 보통")


func test_lost_packet_is_recovered_from_the_next_one() -> void:
	_read({"act": [[1, "punch_l", 100]]})
	assert_eq(_names(_read({"act": [[1, "punch_l", 100], [2, "punch_r", 100], [3, "squat", 100]]})), ["punch_r", "squat"])


func test_actions_before_connecting_are_dropped() -> void:
	assert_eq(_names(_read({"act": [[1, "punch_l", 100], [2, "punch_r", 100]]})), [])
	assert_eq(_names(_read({"act": [[2, "punch_r", 100], [3, "punch_l", 100]]})), ["punch_l"])


func test_restarted_sender_starts_over() -> void:
	_read({"act": [[50, "punch_l", 100]]})
	_read({"sid": 8})
	assert_eq(_names(_read({"sid": 8, "act": [[1, "punch_r", 100]]})), ["punch_r"])


func test_guard_status_and_pose() -> void:
	_read({"guard": 1, "pose": [500, 250, 0, 1000]})
	assert_true(r.guard)
	assert_eq(r.status, "ready")
	assert_eq(r.pose, PackedVector2Array([Vector2(0.5, 0.25), Vector2(0, 1)]))


func test_bad_packets_are_ignored() -> void:
	for text: String in ["", "punch_l", "[1]", '{"v":1,"act":[[1,"punch_l"]]}']:
		assert_null(r.read(text.to_utf8_buffer()), text)
	_read({})
	assert_eq(_names(_read({"act": [[1, "dance", 100], ["x"], 3, [2, "squat", 100]]})), ["squat"])


func test_only_our_own_program_is_listened_to() -> void:
	r.only_sid = 7
	_read({})
	assert_eq(_names(_read({"act": [[1, "punch_l", 100]]})), ["punch_l"])
	assert_null(_read({"sid": 8, "guard": 1, "st": "no_camera"}), "예전 게임이 남긴 프로그램")
	assert_true(r.stranger)
	assert_eq(r.status, "ready")
	assert_eq(_names(_read({"act": [[1, "punch_l", 100], [2, "upper_r", 100]]})), ["upper_r"], "끼어들어도 다음 동작을 놓치지 않는다")
	assert_false(r.stranger)
