extends Node
## 저장되는 진행 상황 전부. 경기 중 체력·스태미너·콤보는 fight/match_state.gd에 있다.
## 부분마다 모듈이 따로 있고, 여기서는 묶어서 읽고 쓰기만 한다.

const SAVE_PATH := "user://body_hero_stats.cfg"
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


func load_from_disk() -> void:
	var cfg := ConfigFile.new()
	cfg.load(_path)  # 파일이 없으면 빈 값 그대로 = 처음 시작
	for p: RefCounted in _parts:
		p.load_from(cfg)
	difficulty = str(cfg.get_value("progress", "difficulty", "normal"))
	_dirty = false


func save_now() -> void:
	var cfg := ConfigFile.new()
	for p: RefCounted in _parts:
		p.save_to(cfg)
	cfg.set_value("progress", "difficulty", difficulty)
	var err := cfg.save(_path)
	if err != OK:
		push_error("진행 상황 저장 실패 (%s): %s" % [_path, error_string(err)])
		return
	_dirty = false


func reset_all() -> void:
	for p: RefCounted in _parts:
		p.reset()
	difficulty = "normal"
	save_now()


func _mark_dirty() -> void:
	_dirty = true
	if is_inside_tree() and _timer.is_stopped():
		_timer.start()
