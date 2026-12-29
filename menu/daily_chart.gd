extends Control
## 날짜별 차트. 하루하루 쌓은 양은 막대로, 체중처럼 이어지는 값은 선으로 그린다. 값이 0인 날은 기록이 없는 날이다.

const LEFT := 44.0
const BOTTOM := 22.0
const TOP := 8.0

var _points: Array = []     ## [[날짜 "YYYY-MM-DD", 값], ...]
var _unit := ""
var _color := Color.WHITE
var _as_line := false
var _low := 0.0
var _high := 1.0


func setup(points: Array, unit: String, as_line: bool, color: Color) -> void:
	_points = points
	_unit = unit
	_as_line = as_line
	_color = color
	var values := points.map(func(p: Array) -> float: return p[1]).filter(func(v: float) -> bool: return v > 0.0)
	if not values.is_empty():
		_high = values.max() + 2.0 if as_line else values.max() * 1.05
		_low = maxf(0.0, values.min() - 2.0) if as_line else 0.0
	queue_redraw()


func _draw() -> void:
	var plot := Rect2(LEFT, TOP, size.x - LEFT, size.y - TOP - BOTTOM)
	draw_rect(plot, Color(0, 0, 0, 0.35))
	var font := get_theme_default_font()
	var slot := plot.size.x / maxf(_points.size(), 1.0)
	var line := PackedVector2Array()
	var empty := true
	for i: int in _points.size():
		var v: float = _points[i][1]
		var x := plot.position.x + slot * i
		if v > 0.0:
			empty = false
			var h := plot.size.y * (v - _low) / (_high - _low)
			if _as_line:
				line.append(Vector2(x + slot * 0.5, plot.end.y - h))
			else:
				draw_rect(Rect2(x + slot * 0.2, plot.end.y - h, slot * 0.6, h), _color)
		if i % 5 == 4:
			var day: String = _points[i][0]
			draw_string(font, Vector2(x - 14, size.y - 5), "%d/%d" % [int(day.substr(5, 2)), int(day.substr(8, 2))], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.C_TEXT_DIM)
	if empty:
		draw_string(font, plot.get_center() - Vector2(70, 0), "아직 기록이 없습니다.", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.C_TEXT_DIM)
		return
	if line.size() > 1:
		draw_polyline(line, _color, 3.0, true)
	if not line.is_empty():
		draw_circle(line[-1], 5.0, _color, true, -1.0, true)
	draw_string(font, Vector2(0, TOP + 11), "%.0f" % _high, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.C_TEXT_DIM)
	draw_string(font, Vector2(0, TOP + 27), _unit, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.C_TEXT_DIM)
	draw_string(font, Vector2(0, plot.end.y), "%.0f" % _low, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.C_TEXT_DIM)
