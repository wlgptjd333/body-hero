extends GutTest
## 경기 규칙: 피해, 콤보, 스태미너, 가드, 스쿼트, 버프

const MatchState := preload("res://fight/match_state.gd")
const B := preload("res://state/balance.gd")

var m: RefCounted


func before_each() -> void:
	m = MatchState.new()
	m.setup(200.0, 100.0, 10.0)
	m.tick(10.0)  # 시작 직후(0초)와 구분


func test_punch_and_uppercut_damage() -> void:
	assert_eq(m.land("punch_l", 1.0), B.PUNCH_DAMAGE)
	assert_eq(m.land("upper_r", 1.0), B.UPPER_DAMAGE)


func test_counter_uppercut_doubles_damage() -> void:
	assert_eq(m.land("upper_l", 1.0, true), B.UPPER_DAMAGE * B.COUNTER_DAMAGE_MUL)


func test_harder_punches_do_more_damage() -> void:
	assert_almost_eq(m.land("punch_l", 1.0, false, m.Power.WEAK), B.PUNCH_DAMAGE * B.WEAK_DAMAGE_MUL, 0.001)
	assert_almost_eq(m.land("punch_l", 1.0, false, m.Power.STRONG), B.PUNCH_DAMAGE * B.STRONG_DAMAGE_MUL, 0.001)
	assert_eq(m.strong_hits, 1)


func test_speed_becomes_three_levels() -> void:
	assert_eq([0.4, 1.0, 2.0].map(m.power_of), [m.Power.WEAK, m.Power.NORMAL, m.Power.STRONG])


func test_heavy_attack_goes_through_guard_but_not_perfect_guard() -> void:
	m.set_guard(true)
	assert_eq(m.take_hit(40.0, true), m.Defense.PERFECT)
	m.tick(1.0)
	assert_eq(m.take_hit(40.0, true), m.Defense.GUARD)
	assert_almost_eq(m.max_hp - m.hp, 40.0 * (1.0 - B.GUARD_REDUCTION * B.HEAVY_GUARD_REDUCTION_MUL), 0.001)


func test_combo_raises_damage_every_ten_hits() -> void:
	for i: int in 10:
		m.land("punch_l", 1.0)
	assert_almost_eq(m.land("punch_l", 1.0), B.PUNCH_DAMAGE * 1.08, 0.001)


func test_combo_times_out() -> void:
	m.land("punch_l", 1.0)
	m.tick(B.COMBO_KEEP_SEC - 0.1)
	assert_eq(m.combo, 1)
	m.tick(0.2)
	assert_eq(m.combo, 0)
	assert_eq(m.max_combo, 1)


func test_tired_punch_still_goes_out_but_weaker() -> void:
	m.stamina = 1.0
	assert_eq(m.spend_attack("punch_l"), B.TIRED_DAMAGE_MUL)
	assert_eq(m.stamina, 1.0)
	m.stamina = 50.0
	assert_eq(m.spend_attack("upper_l"), 1.0)
	assert_eq(m.stamina, 40.0)


func test_hit_breaks_combo_and_costs_hp() -> void:
	m.land("punch_l", 1.0)
	assert_eq(m.take_hit(30.0), MatchState.Defense.HIT)
	assert_eq(m.hp, 170.0)
	assert_eq(m.combo, 0)
	assert_eq(m.damage_taken, 30.0)


func test_guard_reduces_damage_and_keeps_combo() -> void:
	m.stamina = 50.0
	m.land("punch_l", 1.0)
	m.set_guard(true)
	m.tick(1.0)
	assert_eq(m.take_hit(30.0), MatchState.Defense.GUARD)
	assert_almost_eq(m.hp, 194.0, 0.001)
	assert_eq(m.combo, 1)
	assert_almost_eq(m.stamina, 50.0 + 10.0 + B.GUARD_STAMINA, 0.001)


func test_guard_just_before_impact_is_perfect() -> void:
	m.set_guard(true)
	m.tick(0.2)
	assert_eq(m.take_hit(30.0), MatchState.Defense.PERFECT)
	assert_eq(m.hp, 200.0)


func test_guard_held_signal_does_not_renew_perfect_window() -> void:
	m.set_guard(true)
	m.tick(1.0)
	m.set_guard(true)
	assert_eq(m.take_hit(30.0), MatchState.Defense.GUARD)


func test_squat_dodges_then_wears_off() -> void:
	m.squat()
	m.tick(0.3)
	assert_eq(m.take_hit(30.0), MatchState.Defense.DODGE)
	m.tick(0.5)
	assert_eq(m.take_hit(30.0), MatchState.Defense.HIT)


func test_squat_heals_only_once_per_interval() -> void:
	m.take_hit(100.0)
	assert_true(m.squat())
	assert_eq(m.hp, 120.0)
	m.tick(1.0)
	assert_false(m.squat())
	m.tick(B.SQUAT_HEAL_EVERY_SEC)
	assert_true(m.squat())


func test_shield_blocks_one_hit() -> void:
	m.apply({"shields": 1})
	assert_eq(m.take_hit(30.0), MatchState.Defense.SHIELD)
	assert_eq(m.take_hit(30.0), MatchState.Defense.HIT)


func test_buffs_change_the_fight() -> void:
	m.take_hit(100.0)
	m.apply({"max_hp_mul": 1.2, "damage_mul": 1.25, "stamina_cost_mul": 0.8, "combo_keep": 2.0})
	assert_eq(m.max_hp, 240.0)
	assert_eq(m.hp, 140.0)
	assert_eq(m.land("punch_l", 1.0), B.PUNCH_DAMAGE * 1.25)
	m.spend_attack("punch_l")
	assert_eq(m.stamina, 96.0)
	assert_eq(m.combo_keep, B.COMBO_KEEP_SEC + 2.0)


func test_weaker_guard_buff_never_replaces_mastery() -> void:
	m.apply({"guard_reduction": 1.0})
	m.apply({"guard_reduction": 0.9})
	m.set_guard(true)
	m.tick(1.0)
	m.take_hit(30.0)
	assert_eq(m.hp, 200.0)


func test_dies_at_zero() -> void:
	m.take_hit(500.0)
	assert_true(m.is_dead())
	assert_eq(m.hp, 0.0)
