extends Control
## 메뉴판에서 이름과 값을 잇는 점선.

func _init() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(24, 8)
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var y := size.y * 0.5 + 6.0
	for i: int in int((size.x - 4.0) / 9.0):
		draw_circle(Vector2(size.x - 4.0 - i * 9.0, y), 1.4, Color(UITheme.C_TEXT_DIM, 0.55))
