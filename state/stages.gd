extends "res://state/save_part.gd"
## 상대 목록과 별·기록. 각 상대의 수치와 그림은 fight/stages/<id>.tres에 있다.

const IDS: Array[String] = ["stage_1", "stage_2", "stage_3", "stage_4", "stage_5", "stage_6"]
const TRAINING := "training"
const HISTORY_MAX := 15
const STAR_TIME_SEC := 45.0
const STAR_COMBO := 20
const STAR_DAMAGE := 30.0

var stars := {}
var records := {}   ## id -> {best_time, best_combo, least_dmg}
var last_played := "stage_1"
var best_sec := -1.0
var last_sec := -1.0
var history: Array[float] = []


static func config(id: String) -> Resource:
	return load("res://fight/stages/%s.tres" % id)


func next_id(id: String) -> String:
	var i := IDS.find(id)
	return IDS[i + 1] if i >= 0 and i + 1 < IDS.size() else ""


func total_stars() -> int:
	return IDS.reduce(func(sum: int, id: String) -> int: return sum + int(stars.get(id, 0)), 0)


func cleared() -> int:
	return IDS.filter(func(id: String) -> bool: return int(stars.get(id, 0)) > 0).size()


## 이기면 별 1개, 조건(시간·콤보·피해) 하나마다 1개 더. 최대 3개.
static func rate(sec: float, combo: int, damage: float) -> int:
	return mini(3, 1 + int(sec <= STAR_TIME_SEC) + int(combo >= STAR_COMBO) + int(damage <= STAR_DAMAGE))


## 이겼을 때만 부른다. 이번 별 개수를 돌려준다.
func record_clear(id: String, sec: float, combo: int, damage: float) -> int:
	var n := rate(sec, combo, damage)
	stars[id] = maxi(int(stars.get(id, 0)), n)
	var r := record(id)
	r["best_time"] = sec if r["best_time"] < 0.0 else minf(r["best_time"], sec)
	r["best_combo"] = maxi(r["best_combo"], combo)
	r["least_dmg"] = damage if r["least_dmg"] < 0.0 else minf(r["least_dmg"], damage)
	records[id] = r
	last_sec = sec
	best_sec = sec if best_sec < 0.0 else minf(best_sec, sec)
	history.push_front(sec)
	history.resize(mini(history.size(), HISTORY_MAX))
	changed.emit()
	return n


func record(id: String) -> Dictionary:
	return records.get(id, {"best_time": -1.0, "best_combo": 0, "least_dmg": -1.0}).duplicate()


func set_last_played(id: String) -> void:
	if id in IDS and id != last_played:
		last_played = id
		changed.emit()


static func time_text(sec: float) -> String:
	if sec < 0.0:
		return "기록 없음"
	sec = floorf(sec * 10.0 + 0.001) / 10.0   # 59.97초가 '60.0초'로 반올림되지 않게
	return "%.1f초" % sec if sec < 60.0 else "%d분 %.1f초" % [int(sec / 60.0), fmod(sec, 60.0)]


func save_to(cfg: ConfigFile) -> void:
	cfg.set_value("time_attack", "best_sec", best_sec)
	cfg.set_value("time_attack", "last_sec", last_sec)
	cfg.set_value("time_attack", "history_csv", ",".join(history.map(func(v: float) -> String: return str(v))))
	cfg.set_value("meta", "last_played_stage", last_played)
	put_section(cfg, "stage_stars", stars)
	for id: String in records:
		for k: String in records[id]:
			cfg.set_value("stage_records", "%s_%s" % [id, k], records[id][k])


func load_from(cfg: ConfigFile) -> void:
	reset()
	best_sec = float(cfg.get_value("time_attack", "best_sec", -1.0))
	last_sec = float(cfg.get_value("time_attack", "last_sec", -1.0))
	for part: String in str(cfg.get_value("time_attack", "history_csv", "")).split(",", false):
		if part.to_float() > 0.0:
			history.append(part.to_float())
	var last := str(cfg.get_value("meta", "last_played_stage", "stage_1"))
	last_played = last if last in IDS else "stage_1"
	for id: String in IDS:
		if cfg.has_section_key("stage_stars", id):
			stars[id] = clampi(int(cfg.get_value("stage_stars", id)), 0, 3)
		# v1.1까지는 진 경기도 기록했다. 별이 없는 상대는 이긴 적이 없으므로 버린다
		if stars.get(id, 0) > 0:
			var r := record(id)
			r["best_time"] = float(cfg.get_value("stage_records", id + "_best_time", -1.0))
			r["best_combo"] = int(cfg.get_value("stage_records", id + "_best_combo", 0))
			r["least_dmg"] = float(cfg.get_value("stage_records", id + "_least_dmg", -1.0))
			records[id] = r


func reset() -> void:
	stars = {}
	records = {}
	last_played = "stage_1"
	best_sec = -1.0
	last_sec = -1.0
	history = []
