extends GutTest
## 진짜 경기 화면에서: 키보드·웹캠(UDP) 입력 → 글러브 → 적이 맞기 → 승패 창까지.
## 사용자의 저장 파일과 웹캠은 쓰지 않는다.

const PATH := "user://test_fight_save.cfg"
const STEP := 1.0 / 60.0

var f: Node2D
var _real_path := ""
var _sender := PacketPeerUDP.new()
var _acts: Array = []
var _sid := 0


func before_all() -> void:
	process_mode = PROCESS_MODE_ALWAYS   # 일시정지를 시험하는 동안 GUT까지 멈추지 않게
	_real_path = GameState._path
	WebcamLink.auto_start = false
	WebcamLink.listen(0)   # 게임을 켜 둔 채로도 테스트할 수 있게 빈 포트를 쓴다
	_sender.set_dest_address("127.0.0.1", WebcamLink.port())


func before_each() -> void:
	GameState._path = PATH
	GameState.reset_all()
	WebcamLink.status = "off"
	_acts = []
	_sid += 1


func after_each() -> void:
	get_tree().paused = false


func after_all() -> void:
	GameState._path = _real_path
	GameState.load_from_disk()
	for end: String in ["", GameState.BACKUP]:
		DirAccess.remove_absolute(PATH + end)
	WebcamLink.auto_start = true
	WebcamLink.listen(WebcamLink.PORT)


func _open(id: String = "stage_1") -> void:
	GameState.stage_id = id
	f = load("res://fight/fight.tscn").instantiate()
	f.process_mode = PROCESS_MODE_PAUSABLE
	add_child_autofree(f)
	f._countdown = 0.01
	f._skip_wait = true
	await wait_until(func() -> bool: return f.phase == f.Phase.FIGHT and f._enemy.state == f._enemy.State.IDLE, 3.0)
	f._enemy._attack_left = 99.0
	f._enemy._evade_left = 99.0


func _key(action: String, down: bool = true) -> void:
	var ev: InputEventKey = InputMap.action_get_events(action)[0].duplicate()
	ev.keycode = ev.physical_keycode   # 진짜 자판처럼. 단추는 이 값을 본다
	ev.device = 0
	ev.pressed = down
	Input.parse_input_event(ev)


func _webcam(act: Array = [], guard: int = 0, power: int = 100) -> void:
	for a: String in act:
		_acts.append([_acts.size() + 1, a, power])
	_sender.put_packet(JSON.stringify({"v": 3, "sid": _sid, "st": "ready", "guard": guard, "act": _acts.slice(-4), "fps": 30, "pose": []}).to_utf8_buffer())


func _hp() -> float:
	return f._enemy.hp


func test_enemy_lands_during_the_countdown_and_waits() -> void:
	GameState.stage_id = "stage_2"
	f = load("res://fight/fight.tscn").instantiate()
	add_child_autofree(f)
	await wait_seconds(1.8)
	assert_eq(f.phase, f.Phase.READY)
	assert_almost_eq(f._enemy.position.y, f.config.enemy_position.y, 1.0, "카운트다운 중에 이미 바닥에 서 있다")
	f._enemy._attack_left = 0.0
	await wait_physics_frames(5)
	assert_eq(f._enemy.state, f._enemy.State.IDLE, "시작 전에는 때리지 않는다")


func test_keyboard_punch_hits_the_enemy() -> void:
	await _open()
	_key("punch_left")
	await wait_seconds(0.2)
	assert_eq(_hp(), f._enemy.max_hp - 3.0)
	assert_eq(GameState.workout.totals["punch_l"], 1)


func test_webcam_punch_hits_quickly() -> void:
	await _open()
	_webcam()
	await wait_physics_frames(3)
	var hit_at := [0]
	f._player.strike_landed.connect(func(_a: String, _s: float, _p: int) -> void: hit_at[0] = Time.get_ticks_msec())
	var sent := Time.get_ticks_msec()
	_webcam(["punch_r"])
	await wait_until(func() -> bool: return hit_at[0] > 0, 1.0)
	assert_lt(hit_at[0] - sent, 140, "보낸 뒤 맞을 때까지 (ms)")
	assert_eq(_hp(), f._enemy.max_hp - 3.0)


func test_harder_punch_does_more_damage() -> void:
	await _open()
	_webcam()
	await wait_physics_frames(3)
	var lost := []
	for power: int in [50, 100, 160]:
		var before := _hp()
		_webcam(["punch_l"], 0, power)
		await wait_seconds(0.4)
		lost.append(before - _hp())
	assert_almost_eq(lost[0], 3.0 * 0.8, 0.001)
	assert_almost_eq(lost[1], 3.0, 0.001)
	assert_almost_eq(lost[2], 3.0 * 1.4, 0.001)
	assert_eq(f.rules.strong_hits, 1)


func test_power_measured_while_the_glove_is_flying_counts() -> void:
	await _open()
	_webcam()
	await wait_physics_frames(3)
	_webcam(["punch_l"], 0, 90)
	await wait_physics_frames(2)
	_acts[-1][2] = 160
	_webcam()
	await wait_seconds(0.2)
	assert_almost_eq(_hp(), f._enemy.max_hp - 3.0 * 1.4, 0.001)


func test_every_webcam_action_in_one_frame_counts() -> void:
	await _open()
	_webcam()
	await wait_physics_frames(3)
	_webcam(["punch_l"])
	_webcam(["punch_r"])
	await wait_seconds(0.2)
	assert_eq(_hp(), f._enemy.max_hp - 6.0)
	assert_eq(f.rules.combo, 2)


func test_second_punch_while_first_is_flying_is_not_lost() -> void:
	await _open()
	_key("punch_left")
	await wait_physics_frames(2)
	_key("punch_left", false)
	_key("punch_left")
	await wait_seconds(0.35)
	assert_eq(_hp(), f._enemy.max_hp - 6.0)


func test_actions_during_pause_are_not_replayed() -> void:
	await _open()
	_webcam()
	await wait_physics_frames(3)
	f._pause()
	_webcam(["punch_l", "punch_r"])
	await wait_seconds(0.1)
	f._overlay.choose(0)
	assert_false(get_tree().paused)
	await wait_seconds(0.2)
	assert_eq(_hp(), f._enemy.max_hp)


func test_webcam_guard_stays_up_as_long_as_it_is_held() -> void:
	await _open()
	_webcam([], 1)
	await wait_seconds(0.6)
	assert_true(f.rules.guarding)
	f._enemy.attack_landed.emit(30.0, false)
	assert_almost_eq(f.rules.hp, 194.0, 0.001)
	_webcam([], 0)
	await wait_seconds(0.1)
	assert_false(f.rules.guarding)


func test_counter_uppercut_staggers_enemy() -> void:
	await _open()
	f._enemy._attack_left = 0.0
	await wait_physics_frames(3)
	_key("upper_right")
	await wait_seconds(0.25)
	assert_eq(_hp(), f._enemy.max_hp - 12.0)
	assert_eq(f._enemy.state, f._enemy.State.STAGGER)
	assert_false(f._telegraph.visible, "끊은 공격의 예고는 사라진다")


func test_win_gives_reward_once_and_opens_result() -> void:
	await _open()
	f._enemy.hp = 1.0
	_key("punch_left")
	await wait_until(func() -> bool: return f._overlay.visible, 3.0)
	assert_eq(f.phase, f.Phase.OVER)
	assert_gte(GameState.growth.sweat, 10 + 5)
	assert_true(GameState.achievements.done["first_blood"])
	assert_gt(int(GameState.stages.stars["stage_1"]), 0)
	assert_true(GameState.achievements.done["no_damage"])
	assert_eq(f._overlay._title.text, "오늘은 참았다")
	assert_string_contains(f._overlay._body.text, f.config.line_beaten)
	await wait_physics_frames(2)
	for b: Button in f._overlay._buttons.get_children():
		assert_true(f.get_viewport_rect().encloses(b.get_global_rect()), "단추가 화면 안에 있다: %s" % b.text)
	assert_eq(f._overlay._stars.get_child_count(), 3)
	assert_eq(f._overlay._stars.get_children().filter(func(star: Control) -> bool: return star.got == 1).size(),
		int(GameState.stages.stars["stage_1"]), "받은 별만 노랗다")


func test_loss_records_no_clear() -> void:
	await _open()
	f._enemy.attack_landed.emit(999.0, false)
	await wait_until(func() -> bool: return f._overlay.visible, 2.0)
	assert_eq(f._overlay._title.text, "결국 먹었다")
	assert_string_contains(f._overlay._body.text, f.config.line_won)
	assert_false(f._overlay._stars.visible)
	assert_eq(GameState.stages.record("stage_1")["best_time"], -1.0)
	assert_false(GameState.achievements.done.has("first_blood"))


func test_boss_offers_help_chosen_by_punch() -> void:
	await _open("stage_6")
	f._enemy.hit(f._enemy.max_hp * 0.52, "punch_l")
	await wait_until(func() -> bool: return f._overlay.visible, 3.0)
	assert_eq(f.phase, f.Phase.CHOICE)
	_webcam()
	await wait_physics_frames(3)
	_webcam(["punch_l"])
	await wait_seconds(0.1)
	assert_true(f._overlay.visible, "뜨자마자 날아온 주먹으로는 골라지지 않는다")
	f._overlay._armed_at = 0
	_webcam(["punch_r"])
	await wait_seconds(0.1)
	assert_false(f._overlay.visible)
	assert_eq(f.phase, f.Phase.FIGHT)
	assert_almost_eq(_hp(), f._enemy.max_hp * 0.48, 0.01)


func test_training_enemy_gets_up_again() -> void:
	await _open("training")
	f._enemy.hit(500.0, "punch_l")
	await wait_seconds(1.3)
	assert_eq(_hp(), f._enemy.max_hp)
	assert_eq(f.kills, 1)
	assert_eq(GameState.growth.sweat, 0)


func test_shop_buffs_apply_and_are_used_up() -> void:
	GameState.shop.buffs = {"buff_heal": 1, "buff_speed": 1}
	await _open()
	assert_eq(f.rules.max_hp, 240.0)
	assert_eq(f.rules.hp, 240.0)
	assert_almost_eq(f.rules.damage_mul, 1.15, 0.001)
	assert_eq(GameState.shop.buffs["buff_heal"], 0)


func test_equipped_glove_color_survives_being_hit() -> void:
	GameState.shop.owned = {"glove_gold": true}
	GameState.shop.equip("glove", "glove_gold")
	await _open()
	f._enemy.attack_landed.emit(10.0, false)
	await wait_seconds(0.3)
	assert_eq(f._player.get_node("LeftGlove").material.get_shader_parameter("tint"), GameState.shop.ITEMS["glove_gold"]["color"])
	assert_eq(f._player.get_node("LeftGlove").modulate, Color.WHITE)


func test_guard_key_released_during_pause_does_not_stick() -> void:
	await _open()
	_key("guard")
	await wait_physics_frames(3)
	assert_true(f.rules.guarding)
	f._pause()
	await wait_physics_frames(2)
	_key("guard", false)
	await wait_physics_frames(2)
	f._overlay.choose(0)
	await wait_physics_frames(3)
	assert_false(get_tree().paused)
	assert_false(f.rules.guarding, "멈춘 동안 키를 뗐으면 가드도 풀린다")


func test_escape_closes_the_pause_window() -> void:
	await _open()
	for paused: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = KEY_ESCAPE
		ev.physical_keycode = KEY_ESCAPE
		ev.pressed = true
		Input.parse_input_event(ev)
		await wait_physics_frames(3)
		assert_eq(get_tree().paused, paused)
		assert_eq(f._overlay.visible, paused)


func test_leaving_before_the_bell_gives_supplies_back() -> void:
	GameState.shop.buffs = {"buff_heal": 1}
	GameState.stage_id = "stage_1"
	f = load("res://fight/fight.tscn").instantiate()
	add_child(f)
	assert_eq(GameState.shop.buffs["buff_heal"], 0)
	f.free()
	assert_eq(GameState.shop.buffs["buff_heal"], 1)
	GameState.shop.buffs = {"buff_heal": 1}
	await _open()
	f.free()
	assert_eq(GameState.shop.buffs["buff_heal"], 0, "종이 울린 뒤에는 쓴 것이다")


func test_challenge_done_while_leaving_shows_nothing() -> void:
	await _open("training")
	GameState.daily.list()
	GameState.daily.picks[2] = "burn_kcal"
	for i: int in 200:
		GameState.workout.add_action("punch_l")
	remove_child(f)
	assert_eq(GameState.daily.progress["burn_kcal"], 30)
	assert_false(f._fx._notes.has("toast0"), "떠나는 화면에는 글자를 띄우지 않는다")


func test_choosing_with_a_key_does_not_also_punch() -> void:
	await _open("stage_6")
	f._enemy.hit(f._enemy.max_hp * 0.52, "punch_l")
	await wait_until(func() -> bool: return f._overlay.visible, 3.0)
	f._overlay._armed_at = 0
	_key("punch_left")
	await wait_physics_frames(1)
	assert_false(f._overlay.visible)
	assert_eq(f.rules.stamina, f.rules.max_stamina)


func test_guarding_as_a_window_opens_does_not_pick() -> void:
	await _open("stage_6")
	f._enemy.hit(f._enemy.max_hp * 0.52, "punch_l")
	await wait_until(func() -> bool: return f._overlay.visible, 3.0)
	await wait_physics_frames(2)
	for down: bool in [true, false]:
		_key("guard", down)
		await wait_physics_frames(2)
	assert_true(f._overlay.visible, "가드 키(스페이스)는 단추를 누르는 키이기도 하다")
	f._overlay._armed_at = 0
	for down: bool in [true, false]:
		_key("guard", down)
		await wait_physics_frames(2)
	assert_false(f._overlay.visible)
