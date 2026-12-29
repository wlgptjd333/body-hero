extends Node2D
## 타격 이펙트. 화면이 지저분해지지 않게 맞을 때마다 획(impact), 조각(embers), 숫자 하나를 쓰고,
## 카운터에만 고리를 더한다. 글자는 자리마다 하나씩만 떠서 겹치지 않는다.

const INK := Color(0.10, 0.03, 0.05)
const STROKES: Array[int] = [3, 5, 8]     ## 세기(약, 보통, 강)에 따른 획 수
const NUMBER_SCALE: Array[float] = [0.75, 1.0, 1.45]

## 조각 모양: [그림, 떨어지는 힘(음수면 떠오른다), 돌면서 날아가는지]
const BITS := {
	"dot": [preload("res://assets/textures/bits/dot.svg"), 900.0, false],
	"bubble": [preload("res://assets/textures/bits/bubble.svg"), -420.0, false],
	"drop": [preload("res://assets/textures/bits/drop.svg"), 1100.0, false],
	"seed": [preload("res://assets/textures/bits/seed.svg"), 900.0, true],
	"flame": [preload("res://assets/textures/bits/flame.svg"), -700.0, false],
}

var _notes := {}   ## 자리 이름 -> 지금 떠 있는 글자


## 맞은 자리의 뾰족한 불꽃 하나와, 때린 방향으로 베듯 지나가는 긴 획들. 그림체에 맞춰 먹색 테두리를 두른다.
class Impact extends Node2D:
	var color := Color.WHITE
	var size := 1.0
	var progress := 0.0:
		set(v):
			progress = v
			queue_redraw()
	var strokes: Array = []   ## [각도, 길이, 굵기]
	var core := PackedVector2Array()

	func _draw() -> void:
		var out := 1.0 - pow(1.0 - progress, 4.0)
		var thin := 1.0 - progress * progress
		for ink: bool in [true, false]:
			for s: Array in strokes:
				var dir := Vector2.from_angle(s[0])
				var half: float = s[2] * thin * size + (4.0 if ink else 0.0)
				if half < 0.3:
					continue   # 다 사그라든 획은 면적이 없어 그릴 수 없다
				var side: Vector2 = dir.orthogonal() * half
				var length: float = s[1] * size
				var from: Vector2 = dir * length * lerpf(0.05, 0.75, progress)   # 뒤쪽 끝이 따라오며 사라진다
				var to: Vector2 = dir * length * lerpf(0.45, 1.0, out)
				if ink:
					from -= dir * 6.0
					to += dir * 9.0
				var mid := from.lerp(to, 0.35)
				draw_colored_polygon(PackedVector2Array([from, mid + side, to, mid - side]), INK if ink else color)
		var left := 1.0 - progress / 0.6   # 불꽃은 획보다 먼저 꺼진다
		if left > 0.05:
			for layer: Array in [[1.18, INK], [1.0, color], [0.55, color.lerp(Color(1.0, 0.95, 0.7), 0.75)]]:
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * size * layer[0] * (0.55 + 0.45 * out) * sqrt(left))
				draw_colored_polygon(core, layer[1])
			draw_set_transform(Vector2.ZERO)


class Ring extends Node2D:
	var color := Color.WHITE
	var radius := 0.0
	var width := 0.0

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if width > 0.5:
			draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, color, width, true)


## dir 쪽으로 더 길게 뻗는 획. power는 0(약), 1(보통), 2(강).
func impact(pos: Vector2, dir: Vector2, color: Color, size: float, power: int = 1) -> void:
	var fx := Impact.new()
	fx.position = pos
	fx.color = color
	fx.size = size
	# 때린 방향과 그 반대쪽으로 길고, 옆으로는 짧다
	var n := STROKES[power]
	for i: int in n:
		var angle := dir.angle() + (PI if i % 3 == 2 else 0.0) + randf_range(-0.75, 0.75)
		fx.strokes.append([angle, randf_range(120.0, 215.0) * (0.7 if i % 3 == 2 else 1.0), randf_range(4.0, 9.0)])
	for i: int in 14:
		var r := randf_range(48.0, 74.0) if i % 2 == 0 else randf_range(20.0, 28.0)
		fx.core.append(Vector2.from_angle(TAU * i / 14.0 + randf_range(-0.12, 0.12)) * r)
	add_child(fx)
	var t := fx.create_tween()
	t.tween_property(fx, "progress", 1.0, 0.24)
	t.tween_callback(fx.queue_free)


## 맞은 자리에서 튀는 조각. 획보다 조금 오래 남아서 세기를 느끼게 한다. bits는 상점 타격 효과의 모양.
func embers(pos: Vector2, dir: Vector2, color: Color, count: int, bits: String = "dot") -> void:
	var p := CPUParticles2D.new()
	p.position = pos
	p.texture = BITS[bits][0]
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = count
	p.lifetime = 0.45 if bits == "dot" else 0.6
	p.direction = dir
	p.spread = 75.0
	p.gravity = Vector2(0, BITS[bits][1])
	p.initial_velocity_min = 260.0
	p.initial_velocity_max = 620.0
	if BITS[bits][2]:
		p.angle_min = -180.0
		p.angle_max = 180.0
		p.angular_velocity_max = 400.0
	p.damping_min = 0.0 if BITS[bits][1] > 0.0 else 500.0   # 떠오르는 것은 멀리 날아가지 않는다
	p.damping_max = p.damping_min
	p.scale_amount_min = 0.25
	p.scale_amount_max = 0.45 if bits == "dot" else 0.8
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	p.scale_amount_curve = shrink
	p.color = color
	p.finished.connect(p.queue_free)
	add_child(p)
	p.emitting = true


## 퍼져 나가는 얇은 고리. 카운터, 완벽한 가드, KO에만 쓴다.
func ring(pos: Vector2, color: Color, radius: float) -> void:
	var r := Ring.new()
	r.position = pos
	r.color = color
	r.radius = radius * 0.5
	r.width = 9.0
	add_child(r)
	var t := r.create_tween()
	t.tween_property(r, "radius", radius, 0.3).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(r, "width", 0.0, 0.3)
	t.tween_callback(r.queue_free)


## 준 피해와 그 밑의 짧은 말. 같은 자리의 앞 숫자는 바로 지운다. power는 0(약), 1(보통), 2(강).
func number(slot: String, pos: Vector2, damage: float, power: int, color: Color, word: String = "") -> void:
	var l := _note(slot, pos, str(maxi(1, roundi(damage))), "Number", color)
	if word != "":
		var w := _label(word, "Note", color)
		w.position = Vector2(0, l.size.y - 14.0)
		w.size.x = l.size.x
		l.add_child(w)
	_pop(l, NUMBER_SCALE[power])


## 짧은 알림. 같은 자리(slot)의 앞 글자를 바꿔 쓴다.
func text(slot: String, pos: Vector2, message: String, color: Color, big: bool = false, hold: float = 0.4) -> void:
	_pop(_note(slot, pos, message, "Number" if big else "Note", color), 1.0, hold)


func _note(slot: String, pos: Vector2, message: String, style: String, color: Color) -> Label:
	if is_instance_valid(_notes.get(slot)):
		_notes[slot].queue_free()
	var l := _label(message, style, color)
	l.size = Vector2(420, 60 if style == "Number" else 34)
	if slot.begins_with("toast"):
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT   # 쌓이는 알림은 앞을 맞춘다
	l.pivot_offset = l.size / 2.0
	l.position = pos - l.pivot_offset
	l.z_index = 1   # 획이 지나가도 글자가 위에 보이게
	add_child(l)
	_notes[slot] = l
	return l


func _label(message: String, style: String, color: Color) -> Label:
	var l := Label.new()
	l.text = message
	l.theme_type_variation = style
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _pop(l: Label, size: float, hold: float = 0.4) -> void:
	l.scale = Vector2.ONE * size * 1.35
	var t := l.create_tween()
	t.tween_property(l, "scale", Vector2.ONE * size, 0.12).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	t.tween_interval(hold)
	t.tween_property(l, "modulate:a", 0.0, 0.2)
	t.tween_callback(l.queue_free)
