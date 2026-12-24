extends "res://menu/popup.gd"
## 기록: 운동, 스테이지, 업적.

const DailyChart := preload("res://menu/daily_chart.gd")
const TABS: Array[String] = ["운동", "스테이지", "업적"]

var _tab := 0


func _init() -> void:
	super("기록", 720)


func _build(box: VBoxContainer) -> void:
	var tabs: Array = []
	for i: int in TABS.size():
		var b := UITheme.button(TABS[i], func() -> void:
			_tab = i
			refresh.call_deferred(), "PrimaryButton" if i == _tab else "")
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		tabs.append(b)
	box.add_child(UITheme.row(tabs))
	[_workout, _stages, _achievements][_tab].call(box)


func _workout(box: VBoxContainer) -> void:
	var w := GameState.workout
	line("오늘 %.0f / %.0f kcal" % [w.today_kcal(), w.goal()], [bar(w.today_kcal(), w.goal(), 320)])
	line("하루 목표 (0 = 권장 %.0f)" % w.recommended_goal(), [number(w.custom_goal, 0, w.GOAL_MAX, 10, "kcal", w.set_goal)])
	line("오늘 체중", [number(w.weight_kg, 30, 180, 0.1, "kg", w.log_weight)])
	line("BMI", [UITheme.label("%.1f (%s)" % [w.bmi(), w.bmi_label()])])
	section("최근 30일 칼로리")
	_chart(box, w.recent(w.daily_kcal), "kcal", true, UITheme.C_WARN)
	section("최근 30일 체중")
	_chart(box, w.recent(w.daily_weight), "kg", false, UITheme.C_ACCENT)
	section("누적 동작")
	for a: String in w.ACTIONS:
		line(w.ACTIONS[a], [UITheme.label("%d회" % w.totals.get(a, 0))])
	box.add_child(UITheme.label("칼로리는 동작 횟수와 몸 정보로 추정한 값이라 실제와 다를 수 있습니다.", "Caption", true))


func _chart(box: VBoxContainer, points: Array, unit: String, from_zero: bool, color: Color) -> void:
	var c := DailyChart.new()
	c.custom_minimum_size.y = 170
	c.setup(points, unit, from_zero, color)
	box.add_child(c)


func _stages(box: VBoxContainer) -> void:
	var s := GameState.stages
	for id: String in s.IDS:
		var r := s.record(id)
		var desc := "아직 깨지 못함"
		if int(s.stars.get(id, 0)) > 0:
			desc = "최단 %s · 최고 콤보 %d · 최소 피해 %.0f" % [s.time_text(r["best_time"]), r["best_combo"], maxf(r["least_dmg"], 0.0)]
		card("%s  %s   %s" % [s.config(id).title, s.config(id).monster, s.star_text(int(s.stars.get(id, 0)))], desc)
	section("최근 클리어 시간")
	box.add_child(UITheme.label("없음" if s.history.is_empty() else "   ".join(s.history.map(s.time_text)), "Caption", true))


func _achievements(box: VBoxContainer) -> void:
	var a := GameState.achievements
	box.add_child(UITheme.label("%d / %d 달성" % [a.done_count(), a.DEFS.size()], "Section"))
	for id: String in a.DEFS:
		var d: Dictionary = a.DEFS[id]
		var n := int(a.progress.get(id, 0))
		card(("★ " if a.done.get(id, false) else "") + d["title"], "%s  (%d / %d)" % [d["desc"], n, d["target"]], [bar(n, d["target"], 180)])
