extends "res://state/save_part.gd"
## 스웨트(재화)와 능력치. 스웨트는 움직인 만큼 쌓이고, 이기거나 도전·업적을 이루면 더 받는다.

const B := preload("res://state/balance.gd")
const KINDS := {
	"hp": {"name": "체력", "base": B.MAX_HP, "step": B.UPGRADE_HP, "unit": "", "key": "up_hp"},
	"stamina": {"name": "기력", "base": B.MAX_STAMINA, "step": B.UPGRADE_STAMINA, "unit": "", "key": "up_sta"},
	"regen": {"name": "기력 회복", "base": B.STAMINA_REGEN, "step": B.UPGRADE_REGEN, "unit": "/초", "key": "up_rec"},
}
const VERSION := 2
const OLD_SWEAT := 10        ## 예전 저장의 스웨트 하나를 지금의 몇으로 바꿀지
const OLD_STEPS := 4         ## 예전 능력치 네 단계가 지금의 한 단계

var sweat := 0
var levels := {"hp": 0, "stamina": 0, "regen": 0}


func value(kind: String) -> float:
	return KINDS[kind]["base"] + KINDS[kind]["step"] * levels[kind]


func add_sweat(amount: int) -> void:
	sweat = maxi(0, sweat + amount)
	changed.emit()


func spend(amount: int) -> bool:
	if amount > sweat:
		return false
	add_sweat(-amount)
	return true


func is_full(kind: String) -> bool:
	return levels[kind] >= B.UPGRADE_PRICES.size()


## 다음 단계의 값. 다 올렸으면 0.
func price(kind: String) -> int:
	return 0 if is_full(kind) else B.UPGRADE_PRICES[levels[kind]]


func can_upgrade(kind: String) -> bool:
	return not is_full(kind) and sweat >= price(kind)


func upgrade(kind: String) -> bool:
	if not can_upgrade(kind):
		return false
	var cost := price(kind)
	levels[kind] += 1
	return spend(cost)


## 능력치에 쓴 스웨트를 모두 더한 값
func spent() -> int:
	var sum := 0
	for k: String in levels:
		for i: int in levels[k]:
			sum += B.UPGRADE_PRICES[i]
	return sum


func refund() -> void:
	var back := spent()
	for k: String in levels:
		levels[k] = 0
	add_sweat(back)


func save_to(cfg: ConfigFile) -> void:
	cfg.set_value("meta", "version", VERSION)
	cfg.set_value("meta", "sweat", sweat)
	for k: String in KINDS:
		cfg.set_value("meta", KINDS[k]["key"], levels[k])


func load_from(cfg: ConfigFile) -> void:
	sweat = maxi(0, int(cfg.get_value("meta", "sweat", 0)))
	for k: String in KINDS:
		levels[k] = maxi(0, int(cfg.get_value("meta", KINDS[k]["key"], 0)))
	if int(cfg.get_value("meta", "version", 1)) < VERSION:
		_convert_old()
	for k: String in KINDS:
		levels[k] = mini(levels[k], B.UPGRADE_PRICES.size())


## 예전에는 20단계였고 단계마다 스웨트 1이었다. 같은 능력치로 옮기고, 나누어떨어지지 않은 단계는 스웨트로 돌려준다.
func _convert_old() -> void:
	sweat *= OLD_SWEAT
	for k: String in KINDS:
		var old: int = mini(levels[k], OLD_STEPS * B.UPGRADE_PRICES.size())
		levels[k] = old / OLD_STEPS
		sweat += old % OLD_STEPS * OLD_SWEAT


func reset() -> void:
	sweat = 0
	for k: String in levels:
		levels[k] = 0
