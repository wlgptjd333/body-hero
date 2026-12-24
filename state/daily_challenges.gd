extends "res://state/save_part.gd"
## 날마다 바뀌는 도전 과제 3개.

const Day := preload("res://state/day.gd")
const DEFS := {
	"punches_25": {"title": "펀치 25회 맞히기", "kind": "punch", "target": 25},
	"punches_12": {"title": "펀치 12회 맞히기", "kind": "punch", "target": 12},
	"uppers_10": {"title": "어퍼컷 10회 맞히기", "kind": "upper", "target": 10},
	"guards_15": {"title": "공격 15회 막기", "kind": "guard", "target": 15},
	"kcal_40": {"title": "오늘 40 kcal 태우기", "kind": "kcal", "target": 40},
	"sessions_1": {"title": "경기 1회 끝내기", "kind": "session", "target": 1},
}
const PER_DAY := 3

var date := ""
var picks: Array[String] = []
var progress := {}


func add(kind: String, amount: int = 1) -> void:
	_roll_if_new_day()
	for id: String in picks:
		if DEFS[id]["kind"] == kind:
			progress[id] = mini(int(progress.get(id, 0)) + amount, DEFS[id]["target"])
	changed.emit()


## [{title, current, target, completed}]
func list(today_kcal: float) -> Array[Dictionary]:
	_roll_if_new_day()
	var out: Array[Dictionary] = []
	for id: String in picks:
		var target: int = DEFS[id]["target"]
		var n := int(today_kcal) if DEFS[id]["kind"] == "kcal" else int(progress.get(id, 0))
		out.append({"title": DEFS[id]["title"], "current": mini(n, target), "target": target, "completed": n >= target})
	return out


func _roll_if_new_day() -> void:
	if date == Day.today() and picks.size() == PER_DAY:
		return
	date = Day.today()
	progress = {}
	picks = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(date)
	var pool := DEFS.keys()
	for i: int in PER_DAY:
		picks.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	changed.emit()


func save_to(cfg: ConfigFile) -> void:
	cfg.set_value("daily_challenges", "date", date)
	for i: int in picks.size():
		cfg.set_value("daily_challenges", "pick_%d" % i, picks[i])
	put_section(cfg, "daily_challenge_progress", progress)


func load_from(cfg: ConfigFile) -> void:
	reset()
	date = str(cfg.get_value("daily_challenges", "date", ""))
	for i: int in PER_DAY:
		var id := str(cfg.get_value("daily_challenges", "pick_%d" % i, ""))
		if DEFS.has(id):
			picks.append(id)
	for id: String in picks:
		progress[id] = int(cfg.get_value("daily_challenge_progress", id, 0))
	# v1.1까지는 경기 횟수를 따로 저장했다
	if picks.has("sessions_1"):
		progress["sessions_1"] = maxi(progress["sessions_1"], int(cfg.get_value("daily_challenges", "sessions_completed", 0)))


func reset() -> void:
	date = ""
	picks = []
	progress = {}
