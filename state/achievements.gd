extends "res://state/save_part.gd"
## 업적. progress가 target에 닿으면 열리고, reward만큼 스웨트를 받는다(주는 일은 GameState가 한다).
## id는 저장 파일에 남으므로 바꾸지 않는다. 숫자가 붙은 옛 id는 지금의 목표와 다를 수 있다.

signal unlocked(id: String)

const GROUPS := {"foe": "상대", "skill": "기술", "body": "운동"}
const DEFS := {
	"first_blood": {"group": "foe", "title": "첫 야식 격퇴", "desc": "상대를 처음 쓰러뜨리기", "target": 1, "reward": 10},
	"all_clear": {"group": "foe", "title": "오늘 밤은 안 먹어", "desc": "여섯 상대 모두 이기기", "target": 6, "reward": 50},
	"all_stars": {"group": "foe", "title": "별점 만점", "desc": "모든 상대에게 별 3개 받기", "target": 18, "reward": 100},
	"speedrun": {"group": "foe", "title": "패스트푸드", "desc": "30초 안에 이기기", "target": 1, "reward": 30},
	"no_damage": {"group": "foe", "title": "손도 못 대게", "desc": "한 대도 맞지 않고 이기기", "target": 1, "reward": 30},
	"hot_boss": {"group": "foe", "title": "국물까지 완식", "desc": "마라탕을 매운맛으로 이기기", "target": 1, "reward": 80},
	"combo_10": {"group": "skill", "title": "예열 끝", "desc": "10콤보", "target": 10, "reward": 10},
	"combo_30": {"group": "skill", "title": "쉬지 않고", "desc": "30콤보", "target": 30, "reward": 20},
	"combo_50": {"group": "skill", "title": "무한 리필", "desc": "50콤보", "target": 50, "reward": 40},
	"counters": {"group": "skill", "title": "끊어 먹기", "desc": "카운터 30번", "target": 30, "reward": 30},
	"perfects": {"group": "skill", "title": "칼같이", "desc": "완벽한 가드 30번", "target": 30, "reward": 30},
	"strongs": {"group": "skill", "title": "손맛", "desc": "웹캠으로 강타 100번", "target": 100, "reward": 40},
	"punch_100": {"group": "body", "title": "천 번째 주먹", "desc": "펀치 1,000번", "target": 1000, "reward": 30},
	"punch_500": {"group": "body", "title": "만 번째 주먹", "desc": "펀치 10,000번", "target": 10000, "reward": 100},
	"upper_50": {"group": "body", "title": "아래에서 위로", "desc": "어퍼컷 500번", "target": 500, "reward": 30},
	"guard_50": {"group": "body", "title": "철벽", "desc": "가드 500번", "target": 500, "reward": 30},
	"squats": {"group": "body", "title": "계단이 무섭다", "desc": "스쿼트 300번", "target": 300, "reward": 30},
	"streak_4": {"group": "body", "title": "작심삼일 넘기기", "desc": "나흘 이어서 운동하기", "target": 4, "reward": 40},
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


func in_group(group: String) -> Array:
	return DEFS.keys().filter(func(id: String) -> bool: return DEFS[id]["group"] == group)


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
