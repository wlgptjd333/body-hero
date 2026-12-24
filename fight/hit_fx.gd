extends Node2D
## 타격 이펙트: 불꽃 조각, 스파크 선, 떠오르는 글자.


## 사방으로 튀는 조각. power가 클수록 많고 크다.
func burst(pos: Vector2, color: Color, power: float) -> void:
	for white: bool in [false, true]:
		var p := CPUParticles2D.new()
		p.position = pos
		p.one_shot = true
		p.explosiveness = 0.95
		p.amount = int((18.0 if white else 44.0) * power)
		p.lifetime = 0.42
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 14.0 * power
		p.spread = 180.0
		p.gravity = Vector2(0, 380)
		p.initial_velocity_min = 160.0 * power
		p.initial_velocity_max = 420.0 * power
		p.scale_amount_min = 2.0
		p.scale_amount_max = 6.0 if not white else 4.0
		p.color = Color.WHITE if white else color
		var fade := Gradient.new()
		fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		p.color_ramp = fade
		p.finished.connect(p.queue_free)
		add_child(p)
		p.emitting = true


## 때린 방향으로 긋는 선.
func spark(pos: Vector2, dir: Vector2, color: Color, power: float) -> void:
	for angle: float in [-0.5, 0.0, 0.5]:
		var line := Line2D.new()
		var d := dir.normalized().rotated(angle)
		line.points = PackedVector2Array([pos + d * 24.0, pos + d * (24.0 + 80.0 * power)])
		line.width = 5.0 * power
		line.default_color = color.lightened(0.4)
		add_child(line)
		var t := line.create_tween()
		t.tween_property(line, "modulate:a", 0.0, 0.14)
		t.tween_callback(line.queue_free)


func text(pos: Vector2, message: String, color: Color, big: bool = false) -> void:
	var l := Label.new()
	l.text = message
	l.theme_type_variation = "Combo" if big else "Title"
	l.modulate = color
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(400, 44)
	l.position = pos - Vector2(200, 22)
	add_child(l)
	var t := l.create_tween()
	t.tween_property(l, "position:y", l.position.y - 46.0, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.3).set_delay(0.4)
	t.tween_callback(l.queue_free)
