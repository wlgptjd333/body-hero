extends "res://state/save_part.gd"
## 운동 기록: 동작 횟수, 칼로리 추정, 몸 정보, 날짜별 칼로리·체중. (의료용 수치가 아니다)

const B := preload("res://state/balance.gd")
const Day := preload("res://state/day.gd")
const ACTIONS := {
	"punch_l": "왼손 펀치", "punch_r": "오른손 펀치", "upper_l": "왼손 어퍼컷",
	"upper_r": "오른손 어퍼컷", "guard": "가드", "squat": "스쿼트",
}
const GENDERS := {"male": "남성", "female": "여성", "other": "기타"}
const GOAL_MIN := 50.0
const GOAL_MAX := 2000.0
const REST_SEC := 15.0      ## 이보다 오래 가만히 있으면 운동한 시간으로 치지 않는다

var totals := {}            ## 동작 -> 누적 횟수
var weight_kg := 70.0
var height_cm := 170.0
var age := 30
var gender := "male"
var custom_goal := 0.0      ## 0이면 권장 목표를 쓴다
var last_kcal := 0.0
var daily_kcal := {}
var daily_weight := {}

var _active := false
var _sec := 0.0
var _still := 0.0           ## 마지막으로 움직인 뒤 지난 시간
var _kcal := 0.0
var _count := 0


# ── 경기 중 ──

func start_session() -> void:
	_active = true
	_sec = 0.0
	_still = 0.0
	_kcal = 0.0
	_count = 0


func add_action(action: String) -> void:
	totals[action] = int(totals.get(action, 0)) + 1
	_still = 0.0
	if _active:
		_count += 1
		_kcal += B.KCAL[action]
	changed.emit()


func tick(delta: float, guarding: bool) -> void:
	if not _active:
		return
	_still = 0.0 if guarding else _still + delta
	if _still <= REST_SEC:
		_sec += delta
	_kcal += B.KCAL_GUARD_PER_SEC * delta if guarding else 0.0


func is_active() -> bool:
	return _active


## 경기 하나를 마치고 칼로리를 오늘 기록에 더한다. 두 번 불러도 한 번만 더한다.
func end_session() -> float:
	if not _active:
		return last_kcal
	_active = false
	if _count == 0:
		last_kcal = 0.0
		return 0.0
	var minutes := maxf(_sec / 60.0, 0.1)
	# 분당 동작 수로 운동 강도(MET)를 정하고, 동작별 합계와 비교해 큰 쪽을 쓴다
	var met := clampf(5.5 + 0.08 * (_count / minutes - 30.0), 5.5, 11.0)
	last_kcal = maxf(met * 3.5 * weight_kg / 200.0 * minutes, _kcal * 0.8) * _body_factor()
	daily_kcal[Day.today()] = today_kcal() + last_kcal
	changed.emit()
	return last_kcal


# ── 몸 정보 ──

func set_body(p_height: float, p_weight: float, p_age: int, p_gender: String) -> void:
	height_cm = clampf(p_height, 120.0, 220.0)
	weight_kg = clampf(p_weight, 30.0, 180.0)
	age = clampi(p_age, 10, 100)
	gender = p_gender if GENDERS.has(p_gender) else "male"
	changed.emit()


func log_weight(kg: float) -> void:
	daily_weight[Day.today()] = clampf(kg, 30.0, 180.0)
	set_body(height_cm, kg, age, gender)


func bmi() -> float:
	return weight_kg / pow(height_cm / 100.0, 2.0)


func bmr() -> float:  # Mifflin-St Jeor
	return 10.0 * weight_kg + 6.25 * height_cm - 5.0 * age + {"male": 5.0, "female": -161.0}.get(gender, -78.0)


func _body_factor() -> float:
	return clampf(bmr() / 1617.5, 0.85, 1.2)  # 70 kg·170 cm·30세 남성 기준


# ── 목표와 날짜별 기록 ──

func recommended_goal() -> float:
	var b := bmi()
	if b < 18.5:
		return roundf(clampf(0.08 * bmr(), 90.0, 220.0))
	if b < 25.0:
		return roundf(clampf(0.12 * bmr(), 150.0, 380.0))
	if b < 30.0:
		return roundf(clampf(0.15 * bmr(), 200.0, 450.0))
	return roundf(clampf(0.18 * bmr(), 250.0, 550.0))


func goal() -> float:
	return custom_goal if custom_goal > 0.0 else recommended_goal()


## 0을 주면 권장 목표로 되돌린다.
func set_goal(kcal: float) -> void:
	custom_goal = clampf(kcal, GOAL_MIN, GOAL_MAX) if kcal > 0.0 else 0.0
	changed.emit()


## 오늘까지 하루도 거르지 않고 운동한 날 수. 오늘 아직 안 했으면 어제까지를 센다.
func streak() -> int:
	var n := 0
	var i := 0 if today_kcal() > 0.0 else 1
	while float(daily_kcal.get(Day.ago(i), 0.0)) > 0.0:
		n += 1
		i += 1
	return n


func today_kcal() -> float:
	return float(daily_kcal.get(Day.today(), 0.0))


## 최근 days일의 [날짜, 값]. 기록이 없는 날은 0.
func recent(log: Dictionary, days: int = 30) -> Array:
	return range(days - 1, -1, -1).map(func(i: int) -> Array: return [Day.ago(i), float(log.get(Day.ago(i), 0.0))])


func save_to(cfg: ConfigFile) -> void:
	put_section(cfg, "stats", totals)
	put_section(cfg, "workout", {
		"last_session_calories": last_kcal, "weight_kg": weight_kg, "height_cm": height_cm,
		"age": age, "gender": gender, "daily_kcal_goal": custom_goal,
	})
	put_section(cfg, "daily_calories", daily_kcal)
	put_section(cfg, "daily_weight_log", daily_weight)


func load_from(cfg: ConfigFile) -> void:
	reset()
	for a: String in ACTIONS:
		totals[a] = int(cfg.get_value("stats", a, 0))
	var w := section(cfg, "workout")
	last_kcal = float(w.get("last_session_calories", 0.0))
	set_body(float(w.get("height_cm", 170.0)), float(w.get("weight_kg", 70.0)), int(w.get("age", 30)), str(w.get("gender", "male")))
	var g := float(w.get("daily_kcal_goal", 0.0))
	# v1.1까지는 목표를 정하지 않아도 읽을 때마다 최솟값 50으로 바뀌었다. 지금 저장한 50은 직접 고른 것이다
	var old := not cfg.has_section_key("meta", "version")
	set_goal(0.0 if old and g <= GOAL_MIN else g)
	daily_kcal = section(cfg, "daily_calories")
	daily_weight = section(cfg, "daily_weight_log")


func reset() -> void:
	totals = {}
	weight_kg = 70.0
	height_cm = 170.0
	age = 30
	gender = "male"
	custom_goal = 0.0
	last_kcal = 0.0
	daily_kcal = {}
	daily_weight = {}
	_active = false
