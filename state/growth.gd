extends "res://state/save_part.gd"
## 스웨트(재화)와 체력·스태미너·회복 업그레이드.

const B := preload("res://state/balance.gd")
const KINDS := {
	"hp": {"name": "체력", "base": B.MAX_HP, "step": B.UPGRADE_HP, "unit": "", "key": "up_hp"},
	"stamina": {"name": "스태미너", "base": B.MAX_STAMINA, "step": B.UPGRADE_STAMINA, "unit": "", "key": "up_sta"},
	"regen": {"name": "스태미너 회복", "base": B.STAMINA_REGEN, "step": B.UPGRADE_REGEN, "unit": "/초", "key": "up_rec"},
}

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


func can_upgrade(kind: String) -> bool:
	return sweat >= 1 and levels[kind] < B.UPGRADE_STEPS


func upgrade(kind: String) -> bool:
	if not can_upgrade(kind):
		return false
	levels[kind] += 1
	return spend(1)


func spent() -> int:
	return levels["hp"] + levels["stamina"] + levels["regen"]


func refund() -> void:
	var back := spent()
	for k: String in levels:
		levels[k] = 0
	add_sweat(back)


func save_to(cfg: ConfigFile) -> void:
	cfg.set_value("meta", "sweat", sweat)
	for k: String in KINDS:
		cfg.set_value("meta", KINDS[k]["key"], levels[k])


func load_from(cfg: ConfigFile) -> void:
	sweat = maxi(0, int(cfg.get_value("meta", "sweat", 0)))
	for k: String in KINDS:
		levels[k] = clampi(int(cfg.get_value("meta", KINDS[k]["key"], 0)), 0, B.UPGRADE_STEPS)


func reset() -> void:
	sweat = 0
	for k: String in levels:
		levels[k] = 0
