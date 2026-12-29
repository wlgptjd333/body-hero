extends Node
## 저장되는 진행 상황 전부. 경기 중 체력·기력·콤보는 fight/match_state.gd에 있다.
## 부분마다 모듈이 따로 있고, 여기서는 묶어서 읽고 쓰기만 한다.

const SAVE_PATH := "user://body_hero_stats.cfg"
const BACKUP := ".bak"
const SAVE_DELAY_SEC := 1.0
const Balance := preload("res://state/balance.gd")

var workout := preload("res://state/workout.gd").new()
var growth := preload("res://state/growth.gd").new()
var shop := preload("res://state/shop.gd").new()
var stages := preload("res://state/stages.gd").new()
var achievements := preload("res://state/achievements.gd").new()
var daily := preload("res://state/daily_challenges.gd").new()

var difficulty := "normal": set = set_difficulty
var stage_id := "stage_1"   ## 다음에 열릴 경기. 저장하지 않는다

var _parts: Array = [workout, growth, shop, stages, achievements, daily]
var _path := SAVE_PATH
var _dirty := false
var _timer := Timer.new()


func _ready() -> void:
	_timer.one_shot = true
	_timer.wait_time = SAVE_DELAY_SEC
	_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_timer.timeout.connect(save_now)
	add_child(_timer)
	load_from_disk()
	for p: RefCounted in _parts:
		p.changed.connect(_mark_dirty)
	achievements.unlocked.connect(func(id: String) -> void: growth.add_sweat(achievements.DEFS[id]["reward"]))
	daily.completed.connect(func(_id: String) -> void: growth.add_sweat(Balance.SWEAT_DAILY))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		if _dirty:
			save_now()


func set_difficulty(v: String) -> void:
	difficulty = v if Balance.DIFFICULTY.has(v) else "normal"
	_mark_dirty()


func start_fight(id: String) -> void:
	stage_id = id
	stages.set_last_played(id)
	get_tree().paused = false
	get_tree().change_scene_to_file("res://fight/fight.tscn")


## 경기가 어떻게 끝나든(나가도) 한 번 부른다. 움직인 만큼 스웨트를 주고 {kcal, sweat}를 돌려준다.
func finish_workout() -> Dictionary:
	if not workout.is_active():
		return {"kcal": workout.last_kcal, "sweat": 0}
	var kcal := workout.end_session()
	var earned := roundi(kcal * Balance.SWEAT_PER_KCAL)
	growth.add_sweat(earned)
	daily.reach("kcal", int(workout.today_kcal()))
	achievements.reach("streak_4", workout.streak())
	return {"kcal": kcal, "sweat": earned}


## 이겼을 때 별을 적고 스웨트를 준다. {stars, sweat}
func win(id: String, sec: float, combo: int, damage: float) -> Dictionary:
	var before := int(stages.stars.get(id, 0))
	var got := stages.record_clear(id, sec, combo, damage)
	var sweat := roundi(Balance.SWEAT_WIN * Balance.DIFFICULTY[difficulty]["sweat"]) + maxi(0, got - before) * Balance.SWEAT_NEW_STAR
	growth.add_sweat(sweat)
	daily.add("win")
	achievements.reach("first_blood", 1)
	achievements.reach("all_clear", stages.cleared())
	achievements.reach("all_stars", stages.total_stars())
	if sec <= 30.0:
		achievements.reach("speedrun", 1)
	if damage <= 0.0:
		achievements.reach("no_damage", 1)
	if id == stages.IDS[-1] and difficulty == "hard":
		achievements.reach("hot_boss", 1)
	return {"stars": got, "sweat": sweat}


func load_from_disk() -> void:
	var cfg := ConfigFile.new()
	# 저장하다 전원이 꺼져 파일이 깨졌으면 바로 앞의 저장을 쓴다. 둘 다 없으면 처음 시작
	if cfg.load(_path) != OK and FileAccess.file_exists(_path + BACKUP):
		cfg = ConfigFile.new()
		cfg.load(_path + BACKUP)
	for p: RefCounted in _parts:
		p.load_from(cfg)
	difficulty = str(cfg.get_value("progress", "difficulty", "normal"))
	_dirty = false


func save_now() -> void:
	var cfg := ConfigFile.new()
	for p: RefCounted in _parts:
		p.save_to(cfg)
	cfg.set_value("progress", "difficulty", difficulty)
	# 다 쓴 다음에 이름을 바꾸므로, 도중에 꺼져도 온전한 저장이 하나는 남는다
	var err := cfg.save(_path + ".tmp")
	if err == OK:
		if FileAccess.file_exists(_path):
			DirAccess.rename_absolute(_path, _path + BACKUP)
		err = DirAccess.rename_absolute(_path + ".tmp", _path)
	if err != OK:
		push_error("진행 상황 저장 실패 (%s): %s" % [_path, error_string(err)])
		return
	_dirty = false


func reset_all() -> void:
	for p: RefCounted in _parts:
		p.reset()
	difficulty = "normal"
	save_now()
	DirAccess.remove_absolute(_path + BACKUP)   # 지웠다고 했으면 남기지 않는다


func _mark_dirty() -> void:
	_dirty = true
	if is_inside_tree() and _timer.is_stopped():
		_timer.start()
