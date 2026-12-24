extends GutTest
## 웹캠 UDP 패킷 해석

const PacketReader := preload("res://webcam/packet_reader.gd")

var r: RefCounted


func before_each() -> void:
	r = PacketReader.new()


func _read(d: Dictionary) -> Variant:
	d.merge({"v": 2, "sid": 7, "st": "ready", "guard": 0, "act": [], "fps": 30, "pose": []})
	return r.read(JSON.stringify(d).to_utf8_buffer())


func test_new_action_is_reported_once_even_if_resent() -> void:
	_read({})
	assert_eq(_read({"act": [[1, "punch_l"]]}), ["punch_l"])
	assert_eq(_read({"act": [[1, "punch_l"]]}), [])
	assert_eq(_read({"act": [[1, "punch_l"], [2, "upper_r"]]}), ["upper_r"])


func test_lost_packet_is_recovered_from_the_next_one() -> void:
	_read({"act": [[1, "punch_l"]]})
	assert_eq(_read({"act": [[1, "punch_l"], [2, "punch_r"], [3, "squat"]]}), ["punch_r", "squat"])


func test_actions_before_connecting_are_dropped() -> void:
	assert_eq(_read({"act": [[1, "punch_l"], [2, "punch_r"]]}), [])
	assert_eq(_read({"act": [[2, "punch_r"], [3, "punch_l"]]}), ["punch_l"])


func test_restarted_sender_starts_over() -> void:
	_read({"act": [[50, "punch_l"]]})
	_read({"sid": 8})
	assert_eq(_read({"sid": 8, "act": [[1, "punch_r"]]}), ["punch_r"])


func test_guard_status_and_pose() -> void:
	_read({"guard": 1, "pose": [500, 250, 0, 1000]})
	assert_true(r.guard)
	assert_eq(r.status, "ready")
	assert_eq(r.pose, PackedVector2Array([Vector2(0.5, 0.25), Vector2(0, 1)]))


func test_bad_packets_are_ignored() -> void:
	for text: String in ["", "punch_l", "[1]", '{"v":1,"act":[[1,"punch_l"]]}']:
		assert_null(r.read(text.to_utf8_buffer()), text)
	_read({})
	assert_eq(_read({"act": [[1, "dance"], ["x"], 3, [2, "squat"]]}), ["squat"])
