extends "res://state/save_part.gd"
## 업적. progress가 목표에 닿으면 열린다.

signal unlocked(id: String)

const DEFS := {
	"first_blood": {"title": "첫 KO", "desc": "처음으로 적을 쓰러뜨리세요", "target": 1},
	"combo_10": {"title": "콤보 초보", "desc": "10콤보 달성", "target": 10},
	"combo_30": {"title": "콤보 마스터", "desc": "30콤보 달성", "target": 30},
	"combo_50": {"title": "콤보의 신", "desc": "50콤보 달성", "target": 50},
	"punch_100": {"title": "주먹 단련", "desc": "누적 펀치 1000회", "target": 1000},
	"punch_500": {"title": "복싱 중독", "desc": "누적 펀치 10000회", "target": 10000},
	"upper_50": {"title": "어퍼킹", "desc": "누적 어퍼컷 500회", "target": 500},
	"guard_50": {"title": "철벽 수비", "desc": "누적 가드 500회", "target": 500},
	"speedrun": {"title": "스피드러너", "desc": "30초 안에 스테이지 클리어", "target": 1},
	"no_damage": {"title": "무적", "desc": "한 번도 맞지 않고 클리어", "target": 1},
}

var done := {}
var progress := {}


## 지금까지의 최고값(콤보, 누적 횟수 등)을 알린다. 줄어들지는 않는다.
func reach(id: String, amount: int) -> void:
	var target: int = DEFS[id]["target"]
	var now := mini(maxi(int(progress.get(id, 0)), amount), target)
	if now == int(progress.get(id, 0)) and (now < target or done.get(id, false)):
		return
	progress[id] = now
	if now >= target and not done.get(id, false):
		done[id] = true
		unlocked.emit(id)
	changed.emit()


func add(id: String, amount: int = 1) -> void:
	reach(id, int(progress.get(id, 0)) + amount)


func done_count() -> int:
	return done.size()


func save_to(cfg: ConfigFile) -> void:
	put_section(cfg, "achievements_unlocked", done)
	put_section(cfg, "achievement_progress", progress)


func load_from(cfg: ConfigFile) -> void:
	reset()
	var d := section(cfg, "achievements_unlocked")
	var p := section(cfg, "achievement_progress")
	for id: String in DEFS:
		if d.get(id, false):
			done[id] = true
			progress[id] = DEFS[id]["target"]
		elif p.has(id):
			progress[id] = clampi(int(p[id]), 0, DEFS[id]["target"])


func reset() -> void:
	done = {}
	progress = {}
