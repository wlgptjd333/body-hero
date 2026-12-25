extends Node2D
## 적 발밑의 그림자. 적이 뛰면 바닥에 남아서 작아진다.

var width := 150.0
var lift := 0.0:     ## 바닥에서 떠 있는 높이
	set(v):
		if not is_equal_approx(v, lift):
			lift = v
			queue_redraw()


func _draw() -> void:
	var near := clampf(1.0 - lift / 300.0, 0.3, 1.0)
	for i: int in 6:
		var r := width * near * (1.0 - i * 0.13)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.2))
		draw_circle(Vector2.ZERO, r, Color(0, 0, 0, 0.13 * near))
