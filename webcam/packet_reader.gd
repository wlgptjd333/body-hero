extends RefCounted
## 웹캠 프로그램이 보낸 UDP 패킷 해석 (형식: docs/udp-protocol.md).
## 소켓을 모르므로 바이트만 넣어 테스트할 수 있다.

const VERSION := 3
const ACTIONS: Array[String] = ["punch_l", "punch_r", "upper_l", "upper_r", "squat"]

var status := ""
var guard := false
var fps := 0.0
var pose := PackedVector2Array()   ## 0~1 화면 좌표. 순서는 webcam_bridge.py의 POSE_POINTS

var only_sid := 0      ## 게임이 켠 프로그램의 번호. 0이면 누가 보내든 받는다(손으로 켰을 때)
var stranger := false  ## 직전 패킷이 다른 프로그램의 것이었다

var _sid := -1
var _power := {}   ## 최근 동작 번호 -> 세기
var _last_id := 0


## 동작의 세기. 이 사람의 평소가 1.0. 보낸 뒤에도 잠깐 고쳐지므로 닿는 순간에 읽는다.
func power(id: int) -> float:
	return _power.get(id, 1.0)


## 새로 들어온 동작 [[번호, 이름], ...]. 모르는 형식이면 null.
func read(bytes: PackedByteArray) -> Variant:
	var json := JSON.new()
	if json.parse(bytes.get_string_from_utf8()) != OK or not json.data is Dictionary:
		return null
	var d: Dictionary = json.data
	if int(d.get("v", 0)) != VERSION:
		return null
	var sid := int(d.get("sid", 0))
	stranger = only_sid != 0 and sid != only_sid
	if stranger:
		return null
	status = str(d.get("st", ""))
	guard = int(d.get("guard", 0)) == 1
	fps = float(d.get("fps", 0.0))
	pose = _points(d.get("pose", []))
	var first := sid != _sid
	if first:
		_sid = sid
		_last_id = 0
	var fresh := []
	_power.clear()
	for a: Variant in d.get("act", []):
		if not a is Array or a.size() != 3:
			continue
		var id := int(a[0])
		_power[id] = clampf(float(a[2]) / 100.0, 0.1, 3.0)
		if id <= _last_id:
			continue
		_last_id = id
		# 연결되기 전에 했던 동작은 버린다
		if not first and str(a[1]) in ACTIONS:
			fresh.append([id, str(a[1])])
	return fresh


static func _points(raw: Variant) -> PackedVector2Array:
	var out := PackedVector2Array()
	if raw is Array:
		for i: int in range(0, raw.size() - 1, 2):
			out.append(Vector2(raw[i], raw[i + 1]) / 1000.0)
	return out
