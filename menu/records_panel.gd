extends "res://menu/popup.gd"
## 기록: 운동, 스테이지, 업적.

const StageSelect := preload("res://menu/stage_select.gd")
const Stars := preload("res://menu/stars.gd")
const DailyChart := preload("res://menu/daily_chart.gd")
const TABS: Array[String] = ["운동", "스테이지", "업적"]

var _tab := 0


func _init() -> void:
	super("기록", 1040, 600)


func _build(box: VBoxContainer) -> void:
	var a := GameState.achievements
	var names := TABS.duplicate()
	names[2] += "   %d / %d" % [a.done_count(), a.DEFS.size()]
	tabs(names, _tab, func(i: int) -> void: _tab = i)
	[_workout, _stages, _achievements][_tab].call(box)


func _workout(box: VBoxContainer) -> void:
	var w := GameState.workout
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 370
	left.add_child(UITheme.label("오늘", "Section"))
	left.add_child(UITheme.label("%.0f / %.0f kcal" % [w.today_kcal(), w.goal()], "Title"))
	left.add_child(bar(w.today_kcal(), w.goal(), 0.0, 16.0))
	for r: Array in [["하루 목표 (0 = 권장 %.0f)" % w.recommended_goal(), number(w.custom_goal, 0, w.GOAL_MAX, 10, "kcal", w.set_goal)],
			["오늘 체중", number(w.weight_kg, 30, 180, 0.1, "kg", w.log_weight)], ["BMI", _value("%.1f (%s)" % [w.bmi(), w.bmi_label()])]]:
		left.add_child(UITheme.row([UITheme.label(r[0]), r[1]]))
	left.add_child(UITheme.label("지금까지", "Section"))
	for a: String in w.ACTIONS:
		left.add_child(UITheme.row([UITheme.label(w.ACTIONS[a]), _value("%d회" % w.totals.get(a, 0))]))
	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.add_child(UITheme.label("최근 30일 칼로리", "Section"))
	_chart(right, w.recent(w.daily_kcal), "kcal", true, UITheme.C_WARN)
	right.add_child(UITheme.label("최근 30일 체중", "Section"))
	_chart(right, w.recent(w.daily_weight), "kg", false, UITheme.C_ACCENT)
	right.add_child(UITheme.label("칼로리는 동작 횟수와 몸 정보로 추정한 값이라 실제와 다를 수 있습니다.", "Caption", true))
	var row := UITheme.row([left, right])
	row.add_theme_constant_override("separation", 28)
	box.add_child(row)


static func _value(text: String) -> Label:
	var l := UITheme.label(text)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l


func _chart(box: VBoxContainer, points: Array, unit: String, from_zero: bool, color: Color) -> void:
	var c := DailyChart.new()
	c.custom_minimum_size.y = 170
	c.setup(points, unit, from_zero, color)
	box.add_child(c)


func _stages(box: VBoxContainer) -> void:
	var s := GameState.stages
	var grid := _grid(3, 16)
	for id: String in s.IDS:
		var r := s.record(id)
		var stars := int(s.stars.get(id, 0))
		var c: StageConfig = s.config(id)
		var view := StageSelect.scene(c, Vector2(0, 166), 0.9 if stars > 0 else 0.35)
		var name := UITheme.label(c.monster, "HudText")
		name.position = Vector2(10, 6)
		view.add_child(name)
		if stars > 0:
			var got := Stars.make(stars, 12.0)
			got.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 8)
			view.add_child(got)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 5)
		v.add_child(view)
		v.add_child(UITheme.label("최단 %s   콤보 %d   피해 %.0f" % [s.time_text(r["best_time"]), r["best_combo"], maxf(r["least_dmg"], 0.0)] if stars > 0 else "아직 이기지 못함", "" if stars > 0 else "Caption"))
		grid.add_child(v)
	box.add_child(grid)
	if not s.history.is_empty():
		box.add_child(UITheme.label("최근 클리어 시간   " + "   ".join(s.history.map(s.time_text)), "Caption", true))


func _achievements(box: VBoxContainer) -> void:
	var a := GameState.achievements
	var grid := _grid(2, 36)
	grid.add_theme_constant_override("v_separation", 0)
	for id: String in a.DEFS:
		var d: Dictionary = a.DEFS[id]
		var n := int(a.progress.get(id, 0))
		var got: bool = a.done.get(id, false)
		var text := VBoxContainer.new()
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		text.add_theme_constant_override("separation", 2)
		text.add_child(UITheme.label(d["title"], "HudText"))
		text.add_child(UITheme.label(d["desc"], "Caption"))
		var row := PanelContainer.new()
		row.theme_type_variation = "Row"
		row.size_flags_horizontal = SIZE_EXPAND_FILL
		row.custom_minimum_size.y = 84
		row.add_child(UITheme.row([text, Stamp.new() if got else _progress(n, d["target"])]))
		grid.add_child(row)
	box.add_child(grid)


func _progress(n: int, target: int) -> Control:
	var v := VBoxContainer.new()
	v.size_flags_vertical = SIZE_SHRINK_CENTER
	v.custom_minimum_size.x = 130
	v.add_child(_value("%d / %d" % [n, target]))
	v.add_child(bar(n, target, 0.0, 6.0))
	return v


## 이룬 업적에 찍히는 도장
class Stamp extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(104, 50)
		size_flags_vertical = SIZE_SHRINK_CENTER

	func _draw() -> void:
		draw_set_transform(size * 0.5, -0.12)
		draw_rect(Rect2(-41, -19, 82, 38), UITheme.C_HEAVY, false, 3.0, true)
		draw_string(get_theme_font("font", "Section"), Vector2(-38, 9), "달성", HORIZONTAL_ALIGNMENT_CENTER, 76, 25, UITheme.C_HEAVY)


static func _grid(columns: int, gap: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", gap)
	g.add_theme_constant_override("v_separation", 12)
	return g
