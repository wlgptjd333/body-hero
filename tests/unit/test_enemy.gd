extends GutTest
## 적의 상태 전환과 공격 시간

const EnemyScript := preload("res://fight/enemy.gd")
const Stages := preload("res://state/stages.gd")

var e: Node2D
var landed: Array = []


func before_each() -> void:
	landed = []
	e = _make("stage_1")


func _make(id: String) -> Node2D:
	var n: Node2D = EnemyScript.new()
	var s := AnimatedSprite2D.new()
	s.name = "Sprite"
	n.add_child(s)
	add_child_autofree(n)
	n.set_process(false)
	n.setup(Stages.config(id), "normal")
	n.attack_landed.connect(func(d: float, _heavy: bool) -> void: landed.append(d))
	return n


func _run(sec: float) -> void:
	for i: int in roundi(sec * 60.0):
		e._process(1.0 / 60.0)


func _to_windup(kind: String = "hit") -> void:
	_run(e.INTRO_SEC + 0.05)
	e._evade_left = INF
	e._start_attack(kind)
	_run(0.02)
	assert_eq(e.state, e.State.WINDUP)


func test_attack_lands_after_windup() -> void:
	_to_windup()
	_run(e.config.windup - 0.1)
	assert_eq(landed, [])
	_run(0.15)
	assert_eq(landed, [e.config.damage])
	_run(0.5)
	assert_eq(e.state, e.State.IDLE)


func test_punches_do_not_stop_an_attack() -> void:
	_to_windup()
	for i: int in 9:
		e.hit(1.0, "punch_l", i % 2 == 0)
		_run(0.12)
	assert_eq(landed.size(), 1)


func test_nonstop_punching_does_not_delay_attacks() -> void:
	_run(e.INTRO_SEC + 0.05)
	e._evade_left = INF
	for i: int in 40:
		e.hit(0.5, "punch_r")
		_run(0.1)
	assert_gt(landed.size(), 0)


func test_uppercut_interrupts_windup() -> void:
	_to_windup()
	assert_true(e.can_be_countered())
	e.hit(6.0, "upper_l")
	assert_eq(e.state, e.State.STAGGER)
	_run(0.9)
	assert_eq(landed, [])


func test_combination_attacks_land_several_times() -> void:
	for kind: String in ["double", "triple"]:
		landed = []
		e = _make("stage_1")
		_to_windup(kind)
		_run(3.0)
		assert_gte(landed.size(), e.MOVES[kind].size(), kind)
		assert_almost_eq(landed[1], e.config.damage * e.MOVES[kind][1][1], 0.001, kind)


func test_interrupting_the_first_blow_cancels_the_rest() -> void:
	_to_windup("triple")
	e.hit(1.0, "upper_l")
	_run(e.B.STAGGER_SEC + 0.5)
	assert_eq(landed, [])


func test_feint_hits_only_the_second_time() -> void:
	_to_windup("feint")
	_run(maxf(e.MIN_WINDUP, e.config.windup * 0.6) + 0.05)
	assert_eq(landed, [])
	assert_ne(e.state, e.State.IDLE)
	_run(e.CHAIN_SEC + e.config.windup * 0.7 + 0.1)
	assert_eq(landed, [e.config.damage])


func test_every_attack_gives_time_to_react() -> void:
	for id: String in Stages.IDS:
		e = _make(id)
		var shortest := [INF]
		e.attack_started.connect(func(sec: float, _heavy: bool, _side: float) -> void: shortest[0] = minf(shortest[0], sec))
		for kind: String in e.config.moves:
			assert_true(e.MOVES.has(kind), "%s의 공격 %s" % [id, kind])
			_run(e.INTRO_SEC + 0.05)
			e.revive()
			_to_windup(kind)
			_run(2.5)
		assert_gte(shortest[0], e.MIN_WINDUP, id)


func test_armor_needs_two_uppercuts_or_one_strong() -> void:
	e = _make("stage_4")
	_to_windup()
	e.hit(1.0, "upper_l")
	assert_eq(e.state, e.State.WINDUP)
	e.hit(1.0, "upper_r")
	assert_eq(e.state, e.State.STAGGER)
	e = _make("stage_4")
	_to_windup()
	e.hit(1.0, "upper_l", true)
	assert_eq(e.state, e.State.STAGGER)


func test_perfect_guard_staggers_after_impact() -> void:
	e.attack_landed.connect(func(_d: float, _heavy: bool) -> void: e.stagger())
	_to_windup()
	_run(e.config.windup + 0.05)
	assert_eq(e.state, e.State.STAGGER)


func test_evading_enemy_cannot_be_hit() -> void:
	_run(e.INTRO_SEC + 0.05)
	e._attack_left = 5.0
	e._evade_left = 0.0
	_run(0.02)
	assert_eq(e.state, e.State.EVADE)
	e.hit(50.0, "punch_l")
	assert_eq(e.hp, e.max_hp)


func test_dies_once_and_revives() -> void:
	watch_signals(e)
	_run(e.INTRO_SEC + 0.05)
	e.hit(200.0, "punch_l")
	e.hit(200.0, "punch_l")
	assert_signal_emit_count(e, "died", 1)
	assert_eq(e.state, e.State.DEAD)
	e.revive()
	assert_eq(e.hp, e.max_hp)


func test_boss_rages_at_half_and_attacks_faster() -> void:
	e = _make("stage_6")
	watch_signals(e)
	_run(e.INTRO_SEC + 0.05)
	e._evade_left = INF
	e.hit(e.max_hp * 0.52, "punch_l")
	assert_eq(e.state, e.State.RAGE)
	e.hit(50.0, "punch_l")
	assert_almost_eq(e.hp, e.max_hp * 0.48, 0.01, "끓어오르는 동안에는 맞지 않는다")
	_run(e.RAGE_SEC + 0.05)
	assert_signal_emit_count(e, "enraged", 1)
	assert_almost_eq(e._delay_mul, 0.6, 0.001)
	e.revive()
	assert_false(e.raged)
	assert_almost_eq(e._delay_mul, 1.0, 0.001)


func test_difficulty_changes_hp_and_damage() -> void:
	e.setup(Stages.config("stage_1"), "hard")
	assert_almost_eq(e.max_hp, e.config.hp * 1.6, 0.001)
	assert_almost_eq(e._damage, e.config.damage * 1.6, 0.001)


func test_training_enemy_does_no_damage_and_does_not_evade() -> void:
	e = _make("training")
	_run(6.0)
	assert_gt(landed.size(), 0)
	assert_eq(landed.max(), 0.0)
	assert_ne(e.state, e.State.EVADE)
