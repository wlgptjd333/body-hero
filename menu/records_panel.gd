extends "res://menu/popup.gd"
## 기록: 운동, 상대마다의 전적, 업적.

const StageSelect := preload("res://menu/stage_select.gd")
const Stars := preload("res://menu/stars.gd")
const DailyChart := preload("res://menu/daily_chart.gd")
const TABS: Array[String] = ["운동", "전적", "업적"]

var _tab := 0


func _init() -> void:
	super("기록", 1040, 600)


func _build(box: VBoxContainer) -> void:
	var a := GameState.achievements
	var names := TABS.duplicate()
	names[2] += "   %d / %d" % [a.done.size(), a.DEFS.size()]
	tabs(names, _tab, func(i: int) -> void: _tab = i)
	[_workout, _fights, _achievements][_tab].call(box)


func _workout(box: VBoxContainer) -> void:
	var w := GameState.workout
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 370
	left.add_child(UITheme.label("오늘", "Section"))
	var today := UITheme.label("", "Title")
	var filled := bar(w.today_kcal(), w.goal(), 0.0, 16.0)
	var show_goal := func() -> void:   # 목표나 체중을 바꾸면 바로 보이게
		today.text = "%.0f / %.0f kcal" % [w.today_kcal(), w.goal()]
		filled.max_value = w.goal()
	show_goal.call()
	left.add_child(today)
	left.add_child(filled)
	for r: Array in [["하루 목표 (0이면 권장 %.0f)" % w.recommended_goal(), number(w.custom_goal, 0, w.GOAL_MAX, 10, "kcal", func(v: float) -> void:
				w.set_goal(v)
				show_goal.call())],
			["오늘 체중", number(w.weight_kg, 30, 180, 0.1, "kg", func(v: float) -> void:
				w.log_weight(v)
				show_goal.call())]]:
		left.add_child(UITheme.row([UITheme.label(r[0]), r[1]]))
	left.add_child(UITheme.label("이어서 운동한 날 %d일" % w.streak(), "Section"))
	left.add_child(UITheme.label("지금까지 한 동작", "Section"))
	for a: String in w.ACTIONS:
		left.add_child(UITheme.row([UITheme.label(w.ACTIONS[a]), _value("%d번" % w.totals.get(a, 0))]))
	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.add_child(UITheme.label("최근 30일 동안 태운 열량", "Section"))
	_chart(right, w.recent(w.daily_kcal), "kcal", false, UITheme.C_WARN)
	right.add_child(UITheme.label("최근 30일 체중", "Section"))
	_chart(right, w.recent(w.daily_weight), "kg", true, UITheme.C_ACCENT)
	right.add_child(UITheme.label("열량은 동작 횟수와 몸 정보로 어림한 값이라 실제와 다를 수 있습니다.", "Caption", true))
	var row := UITheme.row([left, right])
	row.add_theme_constant_override("separation", 28)
	box.add_child(row)


static func _value(text: String) -> Label:
	var l := UITheme.label(text)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l


func _chart(box: VBoxContainer, points: Array, unit: String, as_line: bool, color: Color) -> void:
	var c := DailyChart.new()
	c.custom_minimum_size.y = 170
	c.setup(points, unit, as_line, color)
	box.add_child(c)


func _fights(box: VBoxContainer) -> void:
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
		v.add_child(UITheme.label("%s   콤보 %d   피해 %d" % [s.time_text(r["best_time"]), r["best_combo"], ceili(maxf(r["least_dmg"], 0.0))] if stars > 0 else "아직 이기지 못했습니다.", "" if stars > 0 else "Caption"))
		grid.add_child(v)
	box.add_child(grid)
	if not s.history.is_empty():
		box.add_child(UITheme.label("최근에 이긴 시간   " + "   ".join(s.history.map(s.time_text)), "Caption", true))


func _achievements(box: VBoxContainer) -> void:
	var a := GameState.achievements
	var grid := _grid(a.GROUPS.size(), 24)
	for group: String in a.GROUPS:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", 0)
		column.add_child(UITheme.label(a.GROUPS[group], "Section"))
		for id: String in a.in_group(group):
			column.add_child(_achievement(a.DEFS[id], int(a.progress.get(id, 0)), a.done.get(id, false)))
		grid.add_child(column)
	box.add_child(grid)


func _achievement(d: Dictionary, n: int, got: bool) -> Control:
	var title := UITheme.label(d["title"], "KeyText" if got else "Section")
	var desc := UITheme.label(d["desc"], "Caption")
	var text := VBoxContainer.new()
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.size_flags_vertical = SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", 1)
	for l: Label in [title, desc]:
		text.add_child(l)
	title.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	title.add_theme_font_size_override("font_size", 20)
	var side: Control = Stamp.new()
	if not got:
		side = VBoxContainer.new()
		side.size_flags_vertical = SIZE_SHRINK_CENTER
		side.add_theme_constant_override("separation", 3)
		side.add_child(UITheme.sweat(d["reward"]))
		if d["target"] > 1:
			side.add_child(bar(n, d["target"], 66.0, 6.0))
			if n > 0:
				desc.text += "   지금 %d" % n
	var row := PanelContainer.new()
	row.theme_type_variation = "Row"
	row.custom_minimum_size.y = 68
	row.add_child(UITheme.row([text, side]))
	return row


## 이룬 업적에 찍히는 도장
class Stamp extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(68, 40)
		size_flags_vertical = SIZE_SHRINK_CENTER

	func _draw() -> void:
		draw_set_transform(size * 0.5, -0.12)
		draw_rect(Rect2(-30, -15, 60, 30), UITheme.C_HEAVY, false, 3.0, true)
		draw_string(get_theme_font("font", "Section"), Vector2(-28, 7), "달성", HORIZONTAL_ALIGNMENT_CENTER, 56, 20, UITheme.C_HEAVY)


static func _grid(columns: int, gap: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", gap)
	g.add_theme_constant_override("v_separation", 12)
	return g
