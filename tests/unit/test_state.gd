extends GutTest
## 저장되는 상태: 옛 저장 파일 읽기, 저장 후 다시 읽기, 상점·업적·기록·운동 계산

const GameStateScript := preload("res://autoload/game_state.gd")
const Day := preload("res://state/day.gd")
const PATH := "user://test_save.cfg"

var g: Node


func before_each() -> void:
	_remove_saves()
	g = _new_state()


func after_all() -> void:
	_remove_saves()


func _remove_saves() -> void:
	for end: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(PATH + end)


func _new_state() -> Node:
	var s: Node = GameStateScript.new()
	s._path = PATH
	add_child_autofree(s)
	return s


## v1.1이 저장하던 모든 항목
func _write_old_save() -> void:
	var c := ConfigFile.new()
	for k: String in ["guard", "squat", "punch_l", "punch_r", "upper_l", "upper_r"]:
		c.set_value("stats", k, 12)
	c.set_value("workout", "last_session_calories", 8.5)
	c.set_value("workout", "weight_kg", 61.5)
	c.set_value("workout", "intensity_factor", 1.0)
	c.set_value("workout", "height_cm", 165.0)
	c.set_value("workout", "age", 24)
	c.set_value("workout", "gender", "female")
	c.set_value("workout", "daily_kcal_goal", 0.0)
	c.set_value("daily_calories", "2026-05-01", 33.0)
	c.set_value("daily_weight_log", "2026-05-01", 62.0)
	c.set_value("time_attack", "best_sec", 21.5)
	c.set_value("time_attack", "last_sec", 40.0)
	c.set_value("time_attack", "history_csv", "40.0,21.5")
	c.set_value("meta", "sweat", 7)
	c.set_value("meta", "up_hp", 3)
	c.set_value("meta", "up_sta", 2)
	c.set_value("meta", "up_rec", 1)
	c.set_value("meta", "last_played_stage", "stage_3")
	c.set_value("progress", "difficulty", "hard")
	c.set_value("stage_stars", "stage_1", 3)
	c.set_value("stage_records", "stage_1_best_time", 21.5)
	c.set_value("stage_records", "stage_1_best_combo", 25)
	c.set_value("stage_records", "stage_1_least_dmg", 0.0)
	c.set_value("stage_records", "stage_2_best_time", 9.0)  # 진 경기가 남긴 기록
	c.set_value("achievements_unlocked", "first_blood", true)
	c.set_value("achievement_progress", "punch_100", 24)
	c.set_value("shop_owned", "glove_blue", true)
	c.set_value("shop_inventory", "buff_heal", 2)
	c.set_value("shop", "equipped_glove_skin", "glove_blue")
	c.set_value("shop", "equipped_hit_effect", "")
	c.set_value("boss", "phase", 1)
	c.save(PATH)


func test_old_save_file_is_kept() -> void:
	_write_old_save()
	g.load_from_disk()
	assert_eq(g.workout.totals["punch_l"], 12)
	assert_eq(g.workout.weight_kg, 61.5)
	assert_eq(g.workout.gender, "female")
	assert_eq(g.workout.daily_kcal["2026-05-01"], 33.0)
	assert_eq(g.workout.daily_weight["2026-05-01"], 62.0)
	assert_eq(g.stages.best_sec, 21.5)
	assert_eq(g.stages.history, [40.0, 21.5] as Array[float])
	assert_eq(g.stages.last_played, "stage_3")
	assert_eq(g.stages.stars["stage_1"], 3)
	assert_eq(g.stages.record("stage_1"), {"best_time": 21.5, "best_combo": 25, "least_dmg": 0.0})
	assert_eq(g.stages.record("stage_2")["best_time"], -1.0, "이긴 적 없는 상대의 기록은 버린다")
	assert_eq(g.growth.sweat, 130, "스웨트 7과, 다섯 단계 중 하나를 못 채운 능력치 3+2+1을 스웨트로 돌려받고 열 배")
	assert_eq(g.growth.value("hp"), 200.0)
	assert_eq(g.difficulty, "hard")
	assert_true(g.achievements.done["first_blood"])
	assert_eq(g.achievements.progress["punch_100"], 24)
	assert_eq(g.shop.equipped["glove"], "glove_blue")
	assert_eq(g.shop.buffs["buff_heal"], 2)


func test_saving_and_loading_again_changes_nothing() -> void:
	_write_old_save()
	g.load_from_disk()
	g.save_now()
	var before := FileAccess.get_file_as_string(PATH)
	var again := _new_state()
	again.save_now()
	assert_eq(FileAccess.get_file_as_string(PATH), before)


func test_no_goal_stays_no_goal() -> void:
	g.save_now()
	g.load_from_disk()
	assert_eq(g.workout.custom_goal, 0.0)
	assert_eq(g.workout.goal(), g.workout.recommended_goal())
	g.workout.set_goal(300.0)
	g.save_now()
	g.load_from_disk()
	assert_eq(g.workout.goal(), 300.0)


func test_lowest_goal_is_kept() -> void:
	g.workout.set_goal(50.0)
	g.save_now()
	g.load_from_disk()
	assert_eq(g.workout.custom_goal, 50.0)


## v1.1까지는 목표를 정하지 않아도 50으로 저장됐다
func test_old_automatic_goal_is_dropped() -> void:
	var c := ConfigFile.new()
	c.set_value("workout", "daily_kcal_goal", 50.0)
	c.save(PATH)
	g.load_from_disk()
	assert_eq(g.workout.custom_goal, 0.0)


func test_change_marks_save_and_quit_writes_it() -> void:
	g.growth.add_sweat(5)
	assert_true(g._dirty)
	g._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert_false(g._dirty)
	assert_eq(_new_state().growth.sweat, 5)


func test_old_upgrades_keep_their_value() -> void:
	_write_old_save()
	var c := ConfigFile.new()
	c.load(PATH)
	c.set_value("meta", "up_hp", 20)
	c.set_value("meta", "up_sta", 6)
	c.set_value("meta", "up_rec", 0)
	c.save(PATH)
	g.load_from_disk()
	assert_eq(g.growth.value("hp"), 300.0, "예전에도 다 올리면 300이었다")
	assert_eq(g.growth.value("stamina"), 120.0)
	assert_eq(g.growth.sweat, 70 + 20)
	g.save_now()
	g.load_from_disk()
	assert_eq([g.growth.value("hp"), g.growth.sweat], [300.0, 90], "두 번 바꾸지 않는다")


func test_upgrades_get_dearer_and_refund_everything() -> void:
	g.growth.add_sweat(65)
	assert_true(g.growth.upgrade("hp"))
	assert_true(g.growth.upgrade("hp"))
	assert_eq(g.growth.sweat, 5)
	assert_false(g.growth.upgrade("regen"), "스웨트가 모자라다")
	assert_eq(g.growth.value("hp"), 240.0)
	g.growth.refund()
	assert_eq(g.growth.sweat, 65)
	assert_eq(g.growth.value("hp"), 200.0)
	g.growth.levels["hp"] = 5
	g.growth.sweat = 9999
	assert_false(g.growth.upgrade("hp"), "다 올렸다")
	assert_eq(g.growth.sweat, 9999)


func test_sweat_from_moving_winning_and_stars() -> void:
	g.workout.start_session()
	g.workout.add_action("punch_l")
	g.workout.tick(600.0, false)
	var moved: Dictionary = g.finish_workout()
	assert_eq(moved["sweat"], roundi(moved["kcal"]))
	assert_eq(g.growth.sweat, moved["sweat"], "져도 움직인 만큼은 받는다")
	assert_eq(g.finish_workout()["sweat"], 0, "두 번 받지 않는다")
	assert_eq(g.win("stage_1", 100.0, 3, 90.0), {"stars": 1, "sweat": 15})
	assert_eq(g.win("stage_1", 100.0, 3, 90.0), {"stars": 1, "sweat": 10}, "이미 받은 별에는 더 주지 않는다")
	g.difficulty = "hard"
	assert_eq(g.win("stage_1", 40.0, 25, 10.0), {"stars": 3, "sweat": 30})


func test_shop_buy_equip_and_use() -> void:
	assert_false(g.shop.buy("glove_red", g.growth))
	g.growth.add_sweat(75)
	assert_true(g.shop.buy("glove_red", g.growth))
	assert_false(g.shop.buy("glove_red", g.growth), "이미 있다")
	assert_true(g.shop.equip("glove", "glove_red"))
	assert_false(g.shop.equip("hit_effect", "glove_red"), "종류가 다르다")
	assert_eq(g.shop.color("glove"), g.shop.ITEMS["glove_red"]["color"])
	g.shop.buy("buff_speed", g.growth)
	g.shop.buy("buff_shield", g.growth)
	assert_eq(g.growth.sweat, 0)
	assert_eq(g.shop.use_buffs(), {"damage_mul": 1.15, "shields": 1})
	assert_eq(g.shop.just_used, ["buff_speed", "buff_shield"] as Array[String])
	assert_eq(g.shop.use_buffs(), {}, "한 경기에 하나씩 쓴다")
	assert_eq(g.shop.just_used, [] as Array[String])


func test_achievement_unlocks_once() -> void:
	watch_signals(g.achievements)
	g.achievements.reach("combo_10", 9)
	assert_signal_not_emitted(g.achievements, "unlocked")
	g.achievements.reach("combo_10", 12)
	g.achievements.reach("combo_10", 15)
	assert_signal_emit_count(g.achievements, "unlocked", 1)
	g.achievements.reach("combo_30", 5)
	g.achievements.reach("combo_30", 3)
	assert_eq(g.achievements.progress["combo_30"], 5, "줄어들지 않는다")


func test_achievements_pay_once() -> void:
	g.achievements.reach("combo_10", 10)
	g.achievements.reach("combo_10", 11)
	assert_eq(g.growth.sweat, g.achievements.DEFS["combo_10"]["reward"])


func test_every_group_has_as_many_achievements() -> void:
	for group: String in g.achievements.GROUPS:
		assert_eq(g.achievements.in_group(group).size(), g.achievements.DEFS.size() / g.achievements.GROUPS.size(), group)


func test_boss_and_all_clear_achievements() -> void:
	for id: String in g.stages.IDS:
		g.win(id, 100.0, 3, 90.0)
	assert_true(g.achievements.done["all_clear"])
	assert_false(g.achievements.done.has("hot_boss"), "보통맛이었다")
	g.difficulty = "hard"
	g.win("stage_6", 40.0, 25, 0.0)
	assert_true(g.achievements.done["hot_boss"])
	assert_eq(g.achievements.progress["all_stars"], 8)


func test_streak_counts_back_from_today() -> void:
	var w: RefCounted = g.workout
	assert_eq(w.streak(), 0)
	for i: int in [1, 2, 3, 5]:
		w.daily_kcal[Day.ago(i)] = 10.0
	assert_eq(w.streak(), 3, "오늘 아직 안 했으면 어제까지")
	w.daily_kcal[Day.today()] = 10.0
	assert_eq(w.streak(), 4)


func test_daily_challenges() -> void:
	watch_signals(g.daily)
	assert_eq(g.daily.list().size(), 3)
	g.daily.picks = ["land_upper", "do_squat", "burn_kcal"] as Array[String]
	for i: int in 31:
		g.daily.add("upper")
	g.daily.reach("kcal", 10)
	g.daily.reach("kcal", 7)
	var l: Array = g.daily.list()
	assert_eq([l[0]["current"], l[0]["completed"]], [30, true])
	assert_eq([l[1]["current"], l[1]["completed"]], [0, false])
	assert_eq([l[2]["current"], l[2]["completed"]], [10, false], "오늘의 값은 줄어들지 않는다")
	assert_signal_emit_count(g.daily, "completed", 1)
	assert_eq(g.growth.sweat, g.Balance.SWEAT_DAILY)
	g.daily.date = "2020-01-01"
	assert_eq(g.daily.list()[0]["current"], 0, "날이 바뀌면 새로 시작")


func test_old_daily_challenges_are_replaced() -> void:
	var c := ConfigFile.new()
	c.set_value("daily_challenges", "date", Day.today())
	for i: int in 3:
		c.set_value("daily_challenges", "pick_%d" % i, ["punches_12", "kcal_40", "sessions_1"][i])
	c.save(PATH)
	g.load_from_disk()
	var titles: Array = g.daily.list().map(func(d: Dictionary) -> String: return d["title"])
	assert_eq(titles.size(), 3)
	assert_does_not_have(titles, "")


func test_stage_stars_and_records() -> void:
	assert_eq(g.stages.record_clear("stage_2", 100.0, 3, 90.0), 1)
	assert_eq(g.stages.record_clear("stage_2", 40.0, 25, 0.0), 3)
	assert_eq(g.stages.record_clear("stage_2", 60.0, 1, 80.0), 1)
	assert_eq(g.stages.stars["stage_2"], 3)
	assert_eq(g.stages.record("stage_2"), {"best_time": 40.0, "best_combo": 25, "least_dmg": 0.0})
	assert_eq(g.stages.next_id("stage_2"), "stage_3")
	assert_eq(g.stages.next_id("stage_6"), "")


func test_every_shop_item_can_be_shown() -> void:
	for id: String in g.shop.ITEMS:
		var item: Dictionary = g.shop.ITEMS[id]
		match item["kind"]:
			"buff":
				assert_true(ResourceLoader.exists("res://assets/textures/items/%s.svg" % id), id)
			"hit_effect":
				assert_has(preload("res://fight/hit_fx.gd").BITS, item["bits"])


func test_every_stage_has_config_and_art() -> void:
	for id: String in g.stages.IDS + [g.stages.TRAINING]:
		var c: StageConfig = g.stages.config(id)
		assert_eq(c.id, id)
		assert_not_null(c.background, id)
		assert_not_null(c.portrait(), id)
		assert_ne(c.description, "", id)
		if id != g.stages.TRAINING:
			assert_false("" in [c.title, c.line, c.line_beaten, c.line_won], "%s의 말" % id)


func test_session_counts_whole_time_and_only_once() -> void:
	var w: RefCounted = g.workout
	w.start_session()
	for i: int in 30:
		w.add_action("punch_l")
	w.tick(60.0, false)
	var kcal: float = w.end_session()
	# 70 kg, 1분, 분당 30동작 = 5.5 MET
	assert_almost_eq(kcal, 0.42 * 30 * 0.8, 0.001)
	assert_eq(w.end_session(), kcal)
	assert_almost_eq(w.today_kcal(), kcal, 0.001)
	w.start_session()
	for i: int in 60:
		w.add_action("guard")
		w.tick(10.0, false)
	assert_almost_eq(w.end_session(), 5.5 * 3.5 * 70.0 / 200.0 * 10.0, 0.001, "오래 하면 시간으로 계산한 값이 크다")


func test_recent_days_end_today() -> void:
	g.workout.log_weight(65.0)
	var days: Array = g.workout.recent(g.workout.daily_weight, 7)
	assert_eq(days.size(), 7)
	assert_eq(days[6], [Day.today(), 65.0])
	assert_eq(days[0], [Day.ago(6), 0.0])


func test_reset_all() -> void:
	_write_old_save()
	g.load_from_disk()
	g.reset_all()
	var again := _new_state()
	assert_eq(again.growth.sweat, 0)
	assert_eq(again.stages.stars, {})
	assert_eq(again.workout.totals["punch_l"], 0)


## 카운트다운 중에 모두 지우고 나가면, 지운 준비물을 되돌리지 않는다
func test_reset_forgets_supplies_in_use() -> void:
	g.growth.add_sweat(15)
	g.shop.buy("buff_speed", g.growth)
	g.shop.use_buffs()
	g.reset_all()
	g.shop.return_buffs()
	assert_eq(g.shop.just_used, [] as Array[String])
	assert_eq(g.shop.buffs, {})


func test_standing_still_earns_nothing() -> void:
	var w: RefCounted = g.workout
	w.start_session()
	w.add_action("punch_l")
	for i: int in 3600:
		w.tick(1.0, false)
	assert_lt(w.end_session(), 2.0, "주먹 한 번 뻗고 한 시간 세워 두어도 한 시간 운동은 아니다")


func test_times_never_show_sixty_seconds() -> void:
	assert_eq(g.stages.time_text(59.97), "59.9초")
	assert_eq(g.stages.time_text(119.98), "1분 59.9초")
	assert_eq(g.stages.time_text(60.0), "1분 0.0초")


func test_broken_save_falls_back_to_the_one_before() -> void:
	g.growth.add_sweat(50)
	g.save_now()
	g.growth.add_sweat(5)
	g.save_now()
	FileAccess.open(PATH, FileAccess.WRITE).store_string("[meta\nsweat=")   # 저장하다 전원이 꺼졌다
	assert_eq(_new_state().growth.sweat, 50)


func test_reset_leaves_no_old_copy() -> void:
	g.growth.add_sweat(50)
	g.save_now()
	g.reset_all()
	assert_false(FileAccess.file_exists(PATH + ".bak"))
