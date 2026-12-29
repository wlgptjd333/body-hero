extends Control
## 게임 방법에 나오는 움직이는 사람. 오른쪽을 보고 서서 동작 하나를 되풀이한다.
## 좌표는 발이 (0, 0), 키가 100쯤이고 위가 -y다.

enum {HEAD, NECK, HIP, KNEE_A, FOOT_A, KNEE_B, FOOT_B, ELBOW_A, FIST_A, ELBOW_B, FIST_B}   ## A가 앞쪽(카메라 쪽) 팔다리

const INK := Color(0.06, 0.03, 0.06)
const SKIN := Color(0.95, 0.72, 0.55)
const SHIRT := Color(0.93, 0.94, 0.98)
const PANTS := Color(0.18, 0.24, 0.48)
const GLOVE := Color(0.88, 0.16, 0.14)
const FAR_SIDE := 0.72   ## 먼 쪽 팔다리의 밝기

const READY: Array[Vector2] = [Vector2(6, -90), Vector2(1, -74), Vector2(-3, -44), Vector2(10, -23), Vector2(8, 0), Vector2(-12, -23), Vector2(-22, 0),
	Vector2(8, -55), Vector2(20, -72), Vector2(16, -58), Vector2(28, -76)]
## 자세 이름 -> 준비 자세에서 달라지는 관절
const POSES := {
	"ready": {},
	"punch": {HEAD: Vector2(14, -88), NECK: Vector2(8, -73), HIP: Vector2(2, -44), KNEE_B: Vector2(-8, -22), ELBOW_A: Vector2(32, -74), FIST_A: Vector2(56, -78), ELBOW_B: Vector2(18, -56), FIST_B: Vector2(24, -76)},
	"drop": {HEAD: Vector2(8, -84), NECK: Vector2(2, -68), HIP: Vector2(-4, -40), KNEE_A: Vector2(13, -21), KNEE_B: Vector2(-10, -20), ELBOW_A: Vector2(-2, -44), FIST_A: Vector2(16, -38)},
	"upper": {HEAD: Vector2(7, -93), NECK: Vector2(5, -77), HIP: Vector2(1, -47), KNEE_B: Vector2(-10, -24), ELBOW_A: Vector2(27, -78), FIST_A: Vector2(33, -104), ELBOW_B: Vector2(15, -58), FIST_B: Vector2(22, -76)},
	"guard": {HEAD: Vector2(2, -87), NECK: Vector2(-2, -72), ELBOW_A: Vector2(13, -60), FIST_A: Vector2(17, -86), ELBOW_B: Vector2(18, -62), FIST_B: Vector2(24, -90)},
	"squat": {HEAD: Vector2(9, -62), NECK: Vector2(2, -47), HIP: Vector2(-14, -20), KNEE_A: Vector2(15, -26), KNEE_B: Vector2(2, -27), FOOT_B: Vector2(-14, 0), ELBOW_A: Vector2(14, -32), FIST_A: Vector2(22, -50), ELBOW_B: Vector2(19, -36), FIST_B: Vector2(29, -54)},
}
## 동작 -> [[시각(초), 자세], ...]. 마지막 시각이 한 바퀴의 길이다.
const MOVES := {
	"ready": [[0.0, "ready"], [2.0, "ready"]],
	"punch": [[0.0, "ready"], [0.5, "ready"], [0.62, "punch"], [0.85, "punch"], [1.1, "ready"], [1.6, "ready"]],
	"upper": [[0.0, "ready"], [0.4, "ready"], [0.65, "drop"], [0.8, "upper"], [1.1, "upper"], [1.4, "ready"], [1.8, "ready"]],
	"guard": [[0.0, "ready"], [0.5, "ready"], [0.65, "guard"], [1.7, "guard"], [1.95, "ready"], [2.2, "ready"]],
	"squat": [[0.0, "ready"], [0.4, "ready"], [0.7, "squat"], [1.4, "squat"], [1.75, "ready"], [2.1, "ready"]],
	"late_guard": [[0.0, "ready"], [1.18, "ready"], [1.3, "guard"], [2.0, "guard"], [2.25, "ready"], [2.6, "ready"]],
	"counter": [[0.0, "ready"], [0.6, "ready"], [0.82, "drop"], [0.96, "upper"], [1.4, "upper"], [1.75, "ready"], [2.4, "ready"]],
}
const RING_AT := Vector2(46, -74)   ## 적의 주먹이 오는 자리
const Telegraph := preload("res://fight/telegraph.gd")

var move := "ready"
var ring := 0.0          ## 고리가 닿는 시각. 0이면 고리가 없다
var ring_cut := 99.0     ## 이 시각에 고리가 끊긴다 (카운터)
var heavy := false
var clock := 0.0
var laptop := false      ## 웹캠 준비 그림: 앞에 노트북과 거리를 그린다
var _scale := 1.0
var _origin := Vector2.ZERO


static func make(p_move: String, p_ring: float = 0.0, p_cut: float = 99.0, p_heavy: bool = false) -> Control:
	var f: Control = new()
	f.move = p_move
	f.ring = p_ring
	f.ring_cut = p_cut
	f.heavy = p_heavy
	return f


func _init() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	clock = fmod(clock + delta, MOVES[move][-1][0])
	queue_redraw()


## 지금 시각의 관절 위치
func joints(at: float) -> Array[Vector2]:
	var keys: Array = MOVES[move]
	var out := READY.duplicate()
	for i: int in range(1, keys.size()):
		if at <= keys[i][0]:
			var t := ease(inverse_lerp(keys[i - 1][0], keys[i][0], at), 0.4)
			for j: int in out.size():
				out[j] = _joint(keys[i - 1][1], j).lerp(_joint(keys[i][1], j), t)
			break
	out[HEAD].y += sin(at * TAU / float(keys[-1][0]) * 2.0) * 0.8
	return out


static func _joint(pose: String, j: int) -> Vector2:
	return POSES[pose].get(j, READY[j])


func _draw() -> void:
	_scale = size.y / 132.0
	_origin = Vector2(size.x * (0.27 if laptop else 0.5) - 14.0 * _scale, size.y - 12.0 * _scale)
	draw_set_transform(_origin, 0.0, Vector2(_scale, _scale * 0.22))
	draw_circle(Vector2(-4, 0), 34.0, Color(0, 0, 0, 0.4))
	draw_set_transform(_origin, 0.0, Vector2.ONE * _scale)
	if laptop:
		_laptop()
	var p := joints(clock)
	_trail()
	_limb([p[HIP], p[KNEE_B], p[FOOT_B]], 9.0, PANTS * Color(FAR_SIDE, FAR_SIDE, FAR_SIDE))
	_limb([p[NECK] + Vector2(3, 5), p[ELBOW_B], p[FIST_B]], 6.5, SKIN * Color(FAR_SIDE, FAR_SIDE, FAR_SIDE))
	_ball(p[FIST_B], 8.5, GLOVE * Color(FAR_SIDE, FAR_SIDE, FAR_SIDE))
	_limb([p[HIP], p[KNEE_A], p[FOOT_A]], 10.0, PANTS)
	_limb([p[NECK] + Vector2(0, 5), p[HIP]], 19.0, SHIRT)
	_ball(p[HEAD], 11.5, SKIN)
	_hair(p[HEAD])
	_limb([p[NECK] + Vector2(-1, 6), p[ELBOW_A], p[FIST_A]], 7.0, SKIN)
	_ball(p[FIST_A], 9.5, GLOVE)
	_ring()


func _laptop() -> void:
	var see := Color(UITheme.C_ACCENT, 0.13)   # 카메라가 보는 곳
	draw_colored_polygon(PackedVector2Array([Vector2(123, -62), Vector2(-30, -112), Vector2(-30, -26)]), see)
	_limb([Vector2(104, -32), Vector2(152, -32)], 5.0, Color(0.42, 0.28, 0.2))
	_limb([Vector2(110, -32), Vector2(110, 0)], 4.0, Color(0.34, 0.22, 0.16))
	_limb([Vector2(146, -32), Vector2(146, 0)], 4.0, Color(0.34, 0.22, 0.16))
	_limb([Vector2(117, -38), Vector2(140, -38)], 3.0, Color(0.55, 0.58, 0.68))
	_limb([Vector2(118, -39), Vector2(125, -61)], 3.0, Color(0.55, 0.58, 0.68))
	draw_circle(Vector2(123, -62), 2.6, UITheme.C_ACCENT)
	var y := 6.0
	for end: Array in [[12.0, 1.0], [108.0, -1.0]]:
		draw_line(Vector2(60 - 18 * end[1], y), Vector2(end[0], y), UITheme.C_WARN, 1.6, true)
		draw_colored_polygon(PackedVector2Array([Vector2(end[0], y), Vector2(end[0] + 6 * end[1], y - 3.5), Vector2(end[0] + 6 * end[1], y + 3.5)]), UITheme.C_WARN)
	draw_string(get_theme_font("font", "Section"), Vector2(41, y + 4), "1~2 m", HORIZONTAL_ALIGNMENT_CENTER, 38, 11, UITheme.C_WARN)


func _hair(head: Vector2) -> void:
	var cap := PackedVector2Array()
	for i: int in 15:
		cap.append(head + Vector2.from_angle(lerpf(PI * 0.93, PI * 1.82, i / 14.0)) * 11.5)
	cap.append(head + Vector2(3, -5))
	cap.append(head + Vector2(-5, -2))
	draw_colored_polygon(cap, Color(0.24, 0.14, 0.13))
	draw_circle(head + Vector2(6.5, -1.0), 1.4, INK)


## 먹색 테두리를 두른 둥근 팔다리
func _limb(points: Array, width: float, color: Color) -> void:
	color.a = 1.0
	for layer: Array in [[width + 4.0, INK], [width, color]]:
		for i: int in points.size() - 1:
			draw_line(points[i], points[i + 1], layer[1], layer[0], true)
		for q: Vector2 in points:
			draw_circle(q, layer[0] * 0.5, layer[1], true, -1.0, true)


func _ball(at: Vector2, radius: float, color: Color) -> void:
	color.a = 1.0
	draw_circle(at, radius + 2.0, INK, true, -1.0, true)
	draw_circle(at, radius, color, true, -1.0, true)


## 주먹이 지나간 자리. 때리는 짧은 동안만 보인다.
func _trail() -> void:
	var hit := 0.62 if move == "punch" else 0.8 if move == "upper" else 0.96 if move == "counter" else -1.0
	var since := clock - hit + 0.08
	if hit < 0.0 or since < 0.0 or since > 0.4:
		return
	var color := Color(UITheme.C_WARN, 0.85 * (1.0 - since / 0.4))
	if move == "punch":
		for s: Array in [[-94.0, 24.0], [-64.0, 30.0]]:
			draw_colored_polygon(PackedVector2Array([Vector2(s[1], s[0]), Vector2(56, s[0] - 2.2), Vector2(56, s[0] + 2.2)]), color)
	else:
		var outer := PackedVector2Array()   # 아래에서 가늘게 시작해 위로 갈수록 두꺼워지는 초승달
		var inner := PackedVector2Array()
		for i: int in 17:
			var on := Vector2.from_angle(lerpf(PI * 0.55, -PI * 0.1, i / 16.0)) * Vector2(27, 36)
			outer.append(Vector2(18, -72) + on)
			inner.append(Vector2(18, -72) + on * (1.0 - 0.24 * i / 16.0))
		inner.reverse()
		inner.resize(16)   # 맨 아래 점은 두 줄이 만나는 곳
		draw_colored_polygon(outer + inner, color)


func _ring() -> void:
	if ring <= 0.0 or clock > minf(ring, ring_cut):
		var since := clock - minf(ring, ring_cut)
		if ring > 0.0 and since < 0.35:   # 막거나 끊은 순간
			draw_arc(RING_AT, 14.0 + since * 60.0, 0.0, TAU, 48, Color(UITheme.C_ACCENT, 1.0 - since / 0.35), 4.0, true)
		return
	draw_set_transform(_origin + RING_AT * _scale, 0.0, Vector2.ONE * _scale * 0.34)
	Telegraph.paint(self, 1.0 - clock / ring, heavy)
