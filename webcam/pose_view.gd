extends Control
## 웹캠에 잡힌 상반신을 작은 뼈대로 그리고 인식 상태를 글로 보여 준다.

const BONES := [[1, 2], [1, 3], [3, 5], [2, 4], [4, 6], [1, 7], [2, 8], [7, 8]]

var always_box := false   ## 잡힌 몸이 없을 때도 빈 화면을 그린다 (설정)

@onready var _label: Label = $Status


func _process(_delta: float) -> void:
	_label.text = WebcamLink.status_text()
	queue_redraw()


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, Vector2(size.x, size.x * 0.75))
	var p := WebcamLink.pose
	if always_box or p.size() >= 9:
		draw_rect(box, Color(0, 0, 0, 0.45))
	if p.size() < 9:
		return
	var color := UITheme.C_ACCENT if WebcamLink.status == "ready" else UITheme.C_WARN
	# 웹캠 화면은 위아래를 채운 정사각형 좌표다. 가운데 4:3만 그린다
	var at := func(i: int) -> Vector2:
		return Vector2(p[i].x * box.size.x, (p[i].y - 0.125) * box.size.x).clamp(Vector2.ZERO, box.size)
	for b: Array in BONES:
		draw_line(at.call(b[0]), at.call(b[1]), color, 3.0, true)
	draw_circle(at.call(0), size.x * 0.05, color)
	for i: int in [5, 6]:
		draw_circle(at.call(i), size.x * 0.035, UITheme.C_DANGER)
