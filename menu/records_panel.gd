extends "res://menu/popup.gd"
## 기록: 운동, 스테이지, 업적.

const StageSelect := preload("res://menu/stage_select.gd")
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
	var grid := _grid(3)
	for id: String in s.IDS:
		var r := s.record(id)
		var stars := int(s.stars.get(id, 0))
		var c: StageConfig = s.config(id)
		var view := StageSelect.scene(c, Vector2(0, 142), 0.9 if stars > 0 else 0.35)
		var name := UITheme.label(c.monster, "HudText")
		name.position = Vector2(10, 6)
		view.add_child(name)
		if stars > 0:
			var got := UITheme.label(s.star_text(stars), "HudText")
			got.add_theme_color_override("font_color", UITheme.C_WARN)
			got.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			got.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
			got.offset_right = -10
			got.offset_top = 6
			view.add_child(got)
		var desc := "최단 %s   콤보 %d   피해 %.0f" % [s.time_text(r["best_time"]), r["best_combo"], maxf(r["least_dmg"], 0.0)] if stars > 0 else "아직 이기지 못함"
		grid.add_child(picture_card(view, 142.0, "", "", desc))
	box.add_child(grid)
	if not s.history.is_empty():
		box.add_child(UITheme.label("최근 클리어 시간   " + "   ".join(s.history.map(s.time_text)), "Caption", true))


func _achievements(box: VBoxContainer) -> void:
	var a := GameState.achievements
	var grid := _grid(2)
	for id: String in a.DEFS:
		var d: Dictionary = a.DEFS[id]
		var n := int(a.progress.get(id, 0))
		var got: bool = a.done.get(id, false)
		var text := VBoxContainer.new()
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		text.add_theme_constant_override("separation", 3)
		text.add_child(UITheme.label(d["title"], "KeyText" if got else ""))
		text.add_child(UITheme.label(d["desc"], "Caption"))
		text.add_child(bar(n, d["target"], 0.0, 8.0))
		var count := _value("달성" if got else "%d / %d" % [n, d["target"]])
		count.custom_minimum_size.x = 104
		count.size_flags_horizontal = SIZE_SHRINK_END
		var panel := PanelContainer.new()
		panel.theme_type_variation = "CardOn" if got else "Card"
		panel.size_flags_horizontal = SIZE_EXPAND_FILL
		panel.add_child(UITheme.row([text, count]))
		grid.add_child(panel)
	box.add_child(grid)


static func _grid(columns: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	return g
