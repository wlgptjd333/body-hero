extends "res://state/save_part.gd"
## 오늘의 도전. 날마다 공격·방어·운동에서 하나씩, 모두 세 개를 뽑는다. 이루면 스웨트를 받는다(주는 일은 GameState가 한다).

signal completed(id: String)

const Day := preload("res://state/day.gd")
## [공격, 방어, 운동]
const POOLS := [
	{
		"land_punch": {"title": "펀치 100번 맞히기", "kind": "punch", "target": 100},
		"land_upper": {"title": "어퍼컷 30번 맞히기", "kind": "upper", "target": 30},
		"land_counter": {"title": "카운터 5번", "kind": "counter", "target": 5},
	},
	{
		"block_any": {"title": "공격 15번 막기", "kind": "guard", "target": 15},
		"block_perfect": {"title": "완벽한 가드 3번", "kind": "perfect", "target": 3},
		"do_squat": {"title": "스쿼트 20번", "kind": "squat", "target": 20},
	},
	{
		"burn_kcal": {"title": "30 kcal 태우기", "kind": "kcal", "target": 30},
		"play_three": {"title": "세 판 끝까지 하기", "kind": "session", "target": 3},
		"win_two": {"title": "두 번 이기기", "kind": "win", "target": 2},
	},
]

var date := ""
var picks: Array[String] = []
var progress := {}


static func def(id: String) -> Dictionary:
	for pool: Dictionary in POOLS:
		if pool.has(id):
			return pool[id]
	return {}


func add(kind: String, amount: int = 1) -> void:
	_change(kind, func(now: int) -> int: return now + amount)


## 더해 가는 것이 아니라 오늘의 값 자체를 알릴 때 (칼로리)
func reach(kind: String, value: int) -> void:
	_change(kind, func(now: int) -> int: return maxi(now, value))


func _change(kind: String, next: Callable) -> void:
	_roll_if_new_day()
	for id: String in picks:
		var d := def(id)
		var now := int(progress.get(id, 0))
		if d["kind"] == kind and now < d["target"]:
			progress[id] = mini(next.call(now), d["target"])
			changed.emit()
			if progress[id] >= d["target"]:
				completed.emit(id)


## [{title, current, target, completed}]
func list() -> Array[Dictionary]:
	_roll_if_new_day()
	var out: Array[Dictionary] = []
	for id: String in picks:
		var d := def(id)
		var n := int(progress.get(id, 0))
		out.append({"title": d["title"], "current": n, "target": d["target"], "completed": n >= d["target"]})
	return out


func _roll_if_new_day() -> void:
	if date == Day.today() and picks.size() == POOLS.size():
		return
	date = Day.today()
	progress = {}
	picks = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(date)
	for pool: Dictionary in POOLS:
		picks.append(pool.keys()[rng.randi_range(0, pool.size() - 1)])
	changed.emit()


func save_to(cfg: ConfigFile) -> void:
	cfg.set_value("daily_challenges", "date", date)
	for i: int in picks.size():
		cfg.set_value("daily_challenges", "pick_%d" % i, picks[i])
	put_section(cfg, "daily_challenge_progress", progress)


## 예전 버전의 도전은 여기에 없는 id라서 버려지고, 오늘 것을 새로 뽑는다.
func load_from(cfg: ConfigFile) -> void:
	reset()
	date = str(cfg.get_value("daily_challenges", "date", ""))
	for i: int in POOLS.size():
		var id := str(cfg.get_value("daily_challenges", "pick_%d" % i, ""))
		if not def(id).is_empty():
			picks.append(id)
			progress[id] = int(cfg.get_value("daily_challenge_progress", id, 0))


func reset() -> void:
	date = ""
	picks = []
	progress = {}
