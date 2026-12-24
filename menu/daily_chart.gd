extends Control
## 날짜별 세로 막대 차트. 값이 0인 날은 기록이 없는 날이다.

const LEFT := 44.0
const BOTTOM := 22.0
const TOP := 8.0

var _points: Array = []     ## [[날짜 "YYYY-MM-DD", 값], ...]
var _unit := ""
var _color := Color.WHITE
var _low := 0.0
var _high := 1.0


func setup(points: Array, unit: String, from_zero: bool, color: Color) -> void:
	_points = points
	_unit = unit
	_color = color
	var values := points.map(func(p: Array) -> float: return p[1]).filter(func(v: float) -> bool: return v > 0.0)
	if not values.is_empty():
		_high = values.max() * 1.05 if from_zero else values.max() + 2.0
		_low = 0.0 if from_zero else maxf(0.0, values.min() - 2.0)
	queue_redraw()


func _draw() -> void:
	var plot := Rect2(LEFT, TOP, size.x - LEFT, size.y - TOP - BOTTOM)
	draw_rect(plot, Color(0, 0, 0, 0.35))
	var font := get_theme_default_font()
	var slot := plot.size.x / maxf(_points.size(), 1.0)
	var empty := true
	for i: int in _points.size():
		var v: float = _points[i][1]
		var x := plot.position.x + slot * i
		if v > 0.0:
			empty = false
			var h := plot.size.y * (v - _low) / (_high - _low)
			draw_rect(Rect2(x + slot * 0.2, plot.end.y - h, slot * 0.6, h), _color)
		if i % 5 == 4:
			var day: String = _points[i][0]
			draw_string(font, Vector2(x - 14, size.y - 5), "%d/%d" % [int(day.substr(5, 2)), int(day.substr(8, 2))], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.C_TEXT_DIM)
	if empty:
		draw_string(font, plot.get_center() - Vector2(40, 0), "기록 없음", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.C_TEXT_DIM)
		return
	draw_string(font, Vector2(0, TOP + 11), "%.0f" % _high, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.C_TEXT_DIM)
	draw_string(font, Vector2(0, TOP + 27), _unit, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.C_TEXT_DIM)
	draw_string(font, Vector2(0, plot.end.y), "%.0f" % _low, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.C_TEXT_DIM)
