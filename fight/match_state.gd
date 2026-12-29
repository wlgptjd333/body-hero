extends RefCounted
## 경기 하나의 규칙과 수치: 체력, 기력, 콤보, 가드, 도움. 노드를 모르므로 그대로 테스트할 수 있다.

signal hp_changed
signal stamina_changed
signal combo_changed

const B := preload("res://state/balance.gd")

enum Power { WEAK, NORMAL, STRONG }
enum Defense { HIT, GUARD, PERFECT, DODGE, SHIELD }

## 상점의 준비물과 보스전에서 고른 도움이 바꾸는 값
var damage_mul := 1.0
var stamina_cost_mul := 1.0
var regen_mul := 1.0
var guard_reduction := B.GUARD_REDUCTION
var combo_keep := B.COMBO_KEEP_SEC
var shields := 0

var max_hp := B.MAX_HP
var hp := B.MAX_HP
var max_stamina := B.MAX_STAMINA
var stamina := B.MAX_STAMINA
var regen := B.STAMINA_REGEN
var guarding := false
var combo := 0
var max_combo := 0
var damage_taken := 0.0
var strong_hits := 0
var elapsed := 0.0

var _guard_at := -99.0
var _dodge_until := -99.0
var _heal_at := -99.0
var _combo_left := 0.0


func setup(p_max_hp: float, p_max_stamina: float, p_regen: float, effect: Dictionary = {}) -> void:
	max_hp = p_max_hp
	max_stamina = p_max_stamina
	regen = p_regen
	apply(effect)
	hp = max_hp
	stamina = max_stamina


## 준비물이나 도움의 효과를 더한다. 키는 위 변수 이름과 같고, max_hp_mul만 체력을 늘리며 그만큼 회복도 시킨다.
func apply(effect: Dictionary) -> void:
	for k: String in effect:
		match k:
			"max_hp_mul":
				var gain: float = max_hp * (effect[k] - 1.0)
				max_hp += gain
				hp += gain
				hp_changed.emit()
			"damage_mul", "stamina_cost_mul", "regen_mul":
				set(k, get(k) * effect[k])
			"combo_keep", "shields":
				set(k, get(k) + effect[k])
			"guard_reduction":
				guard_reduction = maxf(guard_reduction, effect[k])


func tick(delta: float) -> void:
	elapsed += delta
	if stamina < max_stamina:
		stamina = minf(max_stamina, stamina + regen * regen_mul * delta)
		stamina_changed.emit()
	if combo > 0:
		_combo_left -= delta
		if _combo_left <= 0.0:
			break_combo()


# ── 공격 ──

## 공격 한 번의 기력을 쓰고 세기(1.0 또는 지친 주먹)를 돌려준다. 지쳐도 주먹은 항상 나간다.
func spend_attack(action: String) -> float:
	var cost := (B.UPPER_STAMINA if action.begins_with("upper") else B.PUNCH_STAMINA) * stamina_cost_mul
	if stamina < cost:
		return B.TIRED_DAMAGE_MUL
	_add_stamina(-cost)
	return 1.0


## 맞힌 공격의 피해. 콤보를 하나 올린다.
func land(action: String, strength: float, counter: bool = false, power: Power = Power.NORMAL) -> float:
	var upper := action.begins_with("upper")
	var dmg := (B.UPPER_DAMAGE if upper else B.PUNCH_DAMAGE) * strength * damage_mul * combo_mul()
	dmg *= [B.WEAK_DAMAGE_MUL, 1.0, B.STRONG_DAMAGE_MUL][power]
	strong_hits += int(power == Power.STRONG)
	combo += 1
	max_combo = maxi(max_combo, combo)
	_combo_left = combo_keep
	combo_changed.emit()
	return dmg * (B.COUNTER_DAMAGE_MUL if counter else 1.0)


## 손목 속도(평소 = 1.0)를 세 단계로.
static func power_of(speed: float) -> Power:
	return Power.WEAK if speed < B.WEAK_BELOW else Power.STRONG if speed >= B.STRONG_ABOVE else Power.NORMAL


func combo_mul() -> float:
	return 1.0 + floorf(combo / float(B.COMBO_STEP)) * B.COMBO_BONUS


func break_combo() -> void:
	combo = 0
	combo_changed.emit()


# ── 방어 ──

func set_guard(on: bool) -> void:
	if on and not guarding:
		_guard_at = elapsed
	guarding = on


## 스쿼트. 잠깐 공격을 피하고, 가끔 체력을 회복한다. 회복했으면 true.
func squat() -> bool:
	_dodge_until = elapsed + B.SQUAT_DODGE_SEC
	if elapsed - _heal_at < B.SQUAT_HEAL_EVERY_SEC or stamina < B.SQUAT_STAMINA or hp >= max_hp:
		return false
	_heal_at = elapsed
	_add_stamina(-B.SQUAT_STAMINA)
	hp = minf(max_hp, hp + max_hp * B.SQUAT_HEAL)
	hp_changed.emit()
	return true


## 적의 공격이 닿았다. 어떻게 막았는지(Defense) 돌려준다.
func take_hit(damage: float, heavy: bool = false) -> Defense:
	if elapsed < _dodge_until:
		return Defense.DODGE
	if guarding:
		_add_stamina(B.GUARD_STAMINA)
		if elapsed - _guard_at <= B.PERFECT_GUARD_SEC:
			return Defense.PERFECT
		_lose_hp(damage * (1.0 - guard_reduction * (B.HEAVY_GUARD_REDUCTION_MUL if heavy else 1.0)))
		return Defense.GUARD
	if shields > 0:
		shields -= 1
		return Defense.SHIELD
	break_combo()
	_lose_hp(damage)
	return Defense.HIT


func is_dead() -> bool:
	return hp <= 0.0


func _lose_hp(amount: float) -> void:
	if amount <= 0.0:
		return
	damage_taken += amount
	hp = maxf(0.0, hp - amount)
	hp_changed.emit()


func _add_stamina(amount: float) -> void:
	stamina = clampf(stamina + amount, 0.0, max_stamina)
	stamina_changed.emit()
