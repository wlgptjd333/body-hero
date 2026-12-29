extends Node2D
## 경기 진행: 준비 → 경기 → (보스가 화나면 도움 고르기) → 끝.
## 입력을 글러브로 보내고, 글러브가 닿으면 적을 때리고, 적의 공격을 규칙(match_state)에 넘긴다.

enum Phase { READY, FIGHT, CHOICE, OVER }

const MatchState := preload("res://fight/match_state.gd")
const Stages := preload("res://state/stages.gd")
const SettingsPanel := preload("res://menu/settings_panel.gd")
## 글자가 뜨는 자리. 맞힌 결과는 때린 손 쪽, 막은 결과는 두 글러브 사이
const NUMBER_AT := {-1.0: Vector2(318, 300), 1.0: Vector2(834, 300)}
const PLAYER_AT := Vector2(576, 512)
const CENTER_TOP := Vector2(576, 130)
const TOAST_AT := Vector2(228, 76)
const COUNTDOWN_SEC := 3.0
const RESPAWN_SEC := 1.0
const ENTER_DELAY := 0.4   ## 화면 막이 걷힌 뒤에 적이 떨어진다
## 웹캠 상태가 이 중 하나면 사람이 화면에 들어올 때까지 시작을 기다린다
const WAIT_STATUS: Array[String] = ["installing", "loading", "no_person", "off_center"]
const KEYS := {
	"punch_left": "punch_l", "punch_right": "punch_r", "upper_left": "upper_l", "upper_right": "upper_r", "squat": "squat",
}
## 마라탕이 끓어오를 때 둘 중 하나를 고른다
const BOSS_HELP := [
	{"name": "매운 주먹", "desc": "공격력 +25%", "effect": {"damage_mul": 1.25}},
	{"name": "힘 빼고 치기", "desc": "공격할 때 드는 기력 -20%", "effect": {"stamina_cost_mul": 0.8}},
	{"name": "팔꿈치 붙이기", "desc": "가드할 때 받는 피해 절반", "effect": {"guard_reduction": 0.9}},
	{"name": "크게 숨쉬기", "desc": "기력 회복 +30%", "effect": {"regen_mul": 1.3}},
	{"name": "찬물 한 잔", "desc": "최대 체력 +20%", "effect": {"max_hp_mul": 1.2}},
	{"name": "박자 타기", "desc": "콤보가 2초 더 이어짐", "effect": {"combo_keep": 2.0}},
]

var phase := Phase.READY
var rules := MatchState.new()
var config: StageConfig
var kills := 0

var _countdown := COUNTDOWN_SEC
var _skip_wait := false
var _key_guard := false
var _toasts := 0
var _toast_until := 0

@onready var _player := $Player
@onready var _enemy := $Enemy
@onready var _telegraph := $Telegraph
@onready var _hud := $HUD
@onready var _fx := $Fx
@onready var _overlay := $Overlay


func _ready() -> void:
	WebcamLink.ensure_started()
	ScreenFx.wipe()
	config = Stages.config(GameState.stage_id)
	_place_background()
	var g := GameState.growth
	rules.setup(g.value("hp"), g.value("stamina"), g.value("regen"), {} if _training() else GameState.shop.use_buffs())
	rules.hp_changed.connect(_refresh_player)
	rules.stamina_changed.connect(_refresh_player)
	rules.combo_changed.connect(func() -> void: _hud.set_combo(rules.combo))
	_player.rules = rules
	_player.strike_landed.connect(_on_strike)
	_enemy.hp_changed.connect(_refresh_enemy)
	_enemy.attack_started.connect(_on_enemy_windup)
	_enemy.attack_landed.connect(_on_enemy_hit)
	_enemy.enraged.connect(_on_enraged)
	_enemy.died.connect(_on_enemy_died)
	_enemy.landed.connect(func() -> void:
		ScreenFx.shake(9.0, 0.22)
		Sfx.play("land"))
	_enemy.waiting = true
	_enemy.setup(config, GameState.difficulty, ENTER_DELAY)
	_hud.pause_pressed.connect(_pause)
	WebcamLink.action.connect(_on_action)
	WebcamLink.guard_changed.connect(func(_on: bool) -> void: _update_guard())
	GameState.achievements.unlocked.connect(func(id: String) -> void:
		_toast("업적   %s" % GameState.achievements.DEFS[id]["title"]))
	GameState.daily.completed.connect(func(_id: String) -> void: _toast("오늘의 도전   스웨트 +%d" % GameState.Balance.SWEAT_DAILY))
	_refresh_player()
	_hud.set_combo(0)


func _exit_tree() -> void:
	ScreenFx.reset()
	if phase == Phase.READY and not _training():
		GameState.shop.return_buffs()   # 종이 울리기 전에 나가면 준비물은 쓰지 않은 것이다
	GameState.finish_workout()   # 도중에 나가도 움직인 만큼은 받는다


func _place_background() -> void:
	var bg: Sprite2D = $Background
	bg.texture = config.background
	var view := get_viewport_rect().size
	bg.position = view / 2.0
	var s := view / config.background.get_size()
	bg.scale = Vector2.ONE * maxf(s.x, s.y) * 1.04  # 흔들려도 가장자리가 안 보이게 조금 크게


func _training() -> bool:
	return config.id == Stages.TRAINING


# ── 입력 (키보드와 웹캠이 같은 길로 들어온다) ──

func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed("ui_cancel"):
		_pause()
	elif event.is_action("guard"):
		_key_guard = event.is_pressed()
		_skip_wait = true
		_update_guard()
	else:
		for key: String in KEYS:
			if event.is_action_pressed(key):
				_skip_wait = true
				_on_action(KEYS[key])


func _input(event: InputEvent) -> void:
	# 창이 떠 있을 때도 주먹 키로 고를 수 있다. 엔터·스페이스는 단추가 처리한다
	if _overlay.visible and not event.is_echo():
		for key: String in KEYS:
			if event.is_action_pressed(key):
				_overlay.attack(KEYS[key])
				if not _overlay.visible:   # 고른 키가 주먹으로도 나가지 않게
					get_viewport().set_input_as_handled()
					return


func _on_action(action: String, id: int = 0) -> void:
	if _overlay.visible:
		_overlay.attack(action)
	elif phase == Phase.FIGHT and not get_tree().paused:
		if action == "squat":
			_squat()
		else:
			_player.attack(action, id)


func _update_guard() -> void:
	var on: bool = phase == Phase.FIGHT and (_key_guard or WebcamLink.guard)
	if on and not rules.guarding:
		GameState.workout.add_action("guard")
		GameState.achievements.reach("guard_50", GameState.workout.totals["guard"])
	_player.set_guard(on)


# ── 진행 ──

func _process(delta: float) -> void:
	match phase:
		Phase.READY:
			_wait_ready(delta)
		Phase.FIGHT:
			rules.tick(delta)
			if _enemy.state != _enemy.State.WINDUP:
				_telegraph.stop()   # 어퍼컷에 끊겼거나 이미 때렸다
			GameState.workout.tick(delta, rules.guarding)
			_hud.set_time(rules.elapsed, "   쓰러뜨림 %d번" % kills if _training() else "")


func _wait_ready(delta: float) -> void:
	if WebcamLink.status in WAIT_STATUS and not _skip_wait:
		_countdown = COUNTDOWN_SEC
		_hud.center("준비", "%s\n키보드로 하려면 아무 공격 키나 누르세요." % WebcamLink.status_text())
		return
	var before := ceili(_countdown)
	_countdown -= delta
	if ceili(_countdown) != before and _countdown > 0.0:
		Sfx.play("count")
	_hud.center(str(ceili(_countdown)), _opening())
	if _countdown <= 0.0:
		_hud.center("")
		Sfx.play("bell")
		_fx.text("center", CENTER_TOP, "시작", UITheme.C_WARN, true)
		GameState.workout.start_session()
		_set_phase(Phase.FIGHT)


## 카운트다운 옆의 글: 상대가 거는 말, 없으면 상대의 특징. 쓴 준비물이 있으면 같이 알린다.
func _opening() -> String:
	var used: Array = []
	if not _training():
		used = GameState.shop.just_used.map(func(id: String) -> String: return GameState.shop.ITEMS[id]["name"])
	return ("“%s”" % config.line if config.line != "" else config.description) + ("\n준비물: %s" % ", ".join(used) if not used.is_empty() else "")


func _set_phase(p: Phase) -> void:
	phase = p
	# 끝났을 때는 KO 그림이 마저 나와야 하므로 적을 멈추지 않는다
	_enemy.process_mode = Node.PROCESS_MODE_DISABLED if p == Phase.CHOICE else Node.PROCESS_MODE_INHERIT
	_enemy.waiting = p != Phase.FIGHT
	_player.enabled = p == Phase.FIGHT
	if p != Phase.FIGHT:
		_telegraph.stop()
	_update_guard()


# ── 플레이어의 공격 ──

func _on_strike(action: String, strength: float, power: MatchState.Power) -> void:
	if phase != Phase.FIGHT:
		return
	var w := GameState.workout
	w.add_action(action)
	var upper := action.begins_with("upper")
	GameState.achievements.reach("upper_50" if upper else "punch_100", _total("upper" if upper else "punch"))
	if not upper:
		GameState.achievements.reach("punch_500", _total("punch"))
	var side := -1.0 if action.ends_with("_l") else 1.0
	var pos: Vector2 = _enemy.position + (Vector2(side * 44.0, -70) if upper else Vector2(side * 40.0, 0))
	if not _enemy.can_be_hit():
		_fx.text("n%d" % side, NUMBER_AT[side], "빗나감", UITheme.C_TEXT_DIM)
		Sfx.play("miss")
		return
	var counter: bool = upper and _enemy.can_be_countered()
	var damage := rules.land(action, strength, counter, power)
	GameState.daily.add("upper" if upper else "punch")
	for id: String in ["combo_10", "combo_30", "combo_50"]:
		GameState.achievements.reach(id, rules.combo)
	if counter:
		GameState.daily.add("counter")
		GameState.achievements.add("counters")
	if power == MatchState.Power.STRONG:
		GameState.achievements.add("strongs")
	_hit_effect(pos, side, upper, counter, strength < 1.0, power)
	_show_damage(side, damage, counter, strength < 1.0, power)
	_enemy.hit(damage, action, power == MatchState.Power.STRONG, GameState.shop.color("hit_effect"))


func _total(kind: String) -> int:
	return int(GameState.workout.totals.get(kind + "_l", 0)) + int(GameState.workout.totals.get(kind + "_r", 0))


func _hit_effect(pos: Vector2, side: float, upper: bool, counter: bool, tired: bool, power: MatchState.Power) -> void:
	var strong := power == MatchState.Power.STRONG
	var size: float = (1.35 if upper else 1.0) * [0.6, 1.0, 1.45][power] * (1.25 if counter else 1.0) * (0.55 if tired else 1.0)
	var color: Color = GameState.shop.color("hit_effect")
	_fx.impact(pos, Vector2(-side * 0.6, -1.0 if upper else -0.3), color, size, power)
	_fx.embers(pos, Vector2(-side * 0.4, -1.0), color, roundi(9.0 * size), GameState.shop.bits())
	if counter:
		_fx.ring(pos, UITheme.C_WARN, 230.0)
	if strong or counter:
		ScreenFx.zoom(0.05 if strong and counter else 0.03)
	Sfx.play(["hit_weak", "hit", "hit_strong"][power], 0.86 if upper else 1.0, -8.0 if tired else 0.0)
	if counter:
		Sfx.play("counter")
	ScreenFx.shake((11.0 if upper else 7.0) * size, 0.12 + 0.05 * power)
	ScreenFx.hitstop((70 if counter else 40 if upper else 20) + (30 if strong else 0))


func _show_damage(side: float, damage: float, counter: bool, tired: bool, power: MatchState.Power) -> void:
	var strong := power == MatchState.Power.STRONG
	var word := "지침" if tired else "카운터" if counter else "강타" if strong else ""
	var color := UITheme.C_TEXT_DIM if tired else UITheme.C_WARN if counter else UITheme.C_HEAVY if strong else UITheme.C_TEXT
	_fx.number("n%d" % side, NUMBER_AT[side], damage, power, color, word)


func _squat() -> void:
	_player.squat()
	GameState.workout.add_action("squat")
	GameState.daily.add("squat")
	GameState.achievements.reach("squats", GameState.workout.totals["squat"])
	if rules.squat():
		_fx.text("player", PLAYER_AT, "회복", UITheme.C_SUCCESS)
		Sfx.play("recover")


# ── 적의 공격 ──

func _on_enemy_windup(sec: float, heavy: bool, _side: float) -> void:
	_telegraph.start(sec, heavy, _enemy.fist_position)


func _on_enemy_hit(damage: float, heavy: bool) -> void:
	_telegraph.stop()
	if phase != Phase.FIGHT:
		return
	match rules.take_hit(damage, heavy):
		MatchState.Defense.DODGE:
			_fx.text("player", PLAYER_AT, "회피", UITheme.C_SUCCESS)
			Sfx.play("dodge")
		MatchState.Defense.SHIELD:
			_fx.text("player", PLAYER_AT, "마우스피스", UITheme.C_ACCENT)
			Sfx.play("guard")
		MatchState.Defense.PERFECT:
			_blocked("완벽한 가드", true)
			_enemy.stagger()
		MatchState.Defense.GUARD:
			_blocked("뚫림" if heavy else "가드", false, UITheme.C_HEAVY if heavy else UITheme.C_ACCENT)
			if heavy:
				_player.flinch(0.6)
				Sfx.play("hurt", 1.0, -5.0)
				ScreenFx.flash(UITheme.C_DANGER, 0.25, 0.2)
				ScreenFx.shake(18.0, 0.2)
		MatchState.Defense.HIT:
			_player.flash(Color(1.6, 0.4, 0.4))
			ScreenFx.flash(UITheme.C_DANGER, 0.35)
			_player.flinch(1.3 if heavy else 0.9)
			ScreenFx.shake(42.0 if heavy else 28.0, 0.32 if heavy else 0.26)
			ScreenFx.zoom(0.06 if heavy else 0.03, 0.25)
			Sfx.play("hurt_heavy" if heavy else "hurt")
	if rules.is_dead():
		_lose()


func _blocked(text: String, perfect: bool, color: Color = UITheme.C_ACCENT) -> void:
	GameState.daily.add("guard")
	_player.flash(Color(0.6, 1.5, 1.7))
	_fx.text("player", PLAYER_AT, text, color)
	Sfx.play("guard_perfect" if perfect else "guard")
	ScreenFx.shake(6.0, 0.1)
	if perfect:
		GameState.daily.add("perfect")
		GameState.achievements.add("perfects")
		_fx.ring(_player.position + Vector2(0, -90), UITheme.C_ACCENT, 300.0)
		ScreenFx.hitstop(60)


# ── 끓어오름, 승패 ──

func _on_enraged() -> void:
	_set_phase(Phase.CHOICE)
	# 헤드기어를 썼다면 가드 쪽은 더 좋아지지 않으므로 뺀다
	var picks := BOSS_HELP.filter(func(b: Dictionary) -> bool: return b["effect"].get("guard_reduction", 1.0) > rules.guard_reduction or not b["effect"].has("guard_reduction"))
	picks.shuffle()
	var choices := picks.slice(0, 2).map(func(b: Dictionary) -> Array:
		return ["%s\n%s" % [b["name"], b["desc"]], _take_help.bind(b)])
	_overlay.open("마라탕이 끓어오릅니다", "여기서부터 더 빨라집니다. 하나 골라서 버티세요.", choices)


func _take_help(help: Dictionary) -> void:
	rules.apply(help["effect"])
	_set_phase(Phase.FIGHT)


func _on_enemy_died() -> void:
	ScreenFx.shake(24.0, 0.3)
	ScreenFx.hitstop(140)
	ScreenFx.zoom(0.08, 0.5)
	_fx.ring(_enemy.position, UITheme.C_WARN, 330.0)
	if _training():
		kills += 1
		await get_tree().create_timer(RESPAWN_SEC, false).timeout
		_enemy.revive()
		return
	_set_phase(Phase.OVER)
	ScreenFx.slow(600)
	_hud.hide_combo()
	Sfx.play("bell_ko")
	_fx.text("center", CENTER_TOP, "KO", UITheme.C_WARN, true)
	var won := GameState.win(config.id, rules.elapsed, rules.max_combo, rules.damage_taken)
	var next := GameState.stages.next_id(config.id)
	var forward := ["다음 상대", GameState.start_fight.bind(next)] if next != "" else ["한 번 더", GameState.start_fight.bind(config.id)]
	_finish("오늘은 참았다", 1.0, forward, config.line_beaten, won)


func _lose() -> void:
	_set_phase(Phase.OVER)
	_enemy.process_mode = Node.PROCESS_MODE_DISABLED
	_finish("결국 먹었다", 0.6, ["다시 붙기", GameState.start_fight.bind(config.id)], config.line_won)


func _finish(title: String, wait: float, forward: Array, said: String, won: Dictionary = {}) -> void:
	GameState.daily.add("session")
	var workout := GameState.finish_workout()
	var win := not won.is_empty()
	var stats := [
		["시간", Stages.time_text(rules.elapsed), "%d초 안에" % Stages.STAR_TIME_SEC, win and rules.elapsed <= Stages.STAR_TIME_SEC],
		["최고 콤보", str(rules.max_combo), "%d 이상" % Stages.STAR_COMBO, win and rules.max_combo >= Stages.STAR_COMBO],
		["받은 피해", str(ceili(rules.damage_taken)), "%d 이하" % Stages.STAR_DAMAGE, win and rules.damage_taken <= Stages.STAR_DAMAGE],
		["강타", "%d번" % rules.strong_hits, "", false],
		["태운 열량", "%.0f kcal" % workout["kcal"], "", false],
		["스웨트", "+%d" % (workout["sweat"] + won.get("sweat", 0)), "가진 것 %d" % GameState.growth.sweat, false],
	]
	await get_tree().create_timer(wait).timeout
	_hud.hide()
	Sfx.play("win" if win else "lose")
	_overlay.open(title, "%s  “%s”" % [config.monster, said], [forward, ["첫 화면으로", _quit]], true, {"stars": won.get("stars", 0), "stats": stats})


# ── 일시정지 ──

func _pause() -> void:
	if get_tree().paused or _overlay.visible or phase == Phase.OVER:
		return
	get_tree().paused = true
	_overlay.open("잠깐 쉬는 중", "", [
		["계속하기", _resume],
		["처음부터", GameState.start_fight.bind(config.id)],
		["설정", _open_settings],
		["첫 화면으로", _quit],
	], false)


func _resume() -> void:
	get_tree().paused = false
	_key_guard = Input.is_action_pressed("guard")   # 멈춘 동안 뗀 키는 여기까지 오지 않는다
	_update_guard()


func _open_settings() -> void:
	var panel := SettingsPanel.new()
	$PopupLayer.add_child(panel)
	panel.closed.connect(func() -> void:
		get_tree().paused = false
		_pause())


func _quit() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://menu/main_menu.tscn")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and phase == Phase.FIGHT and not Settings.camera_preview:
		_pause()


# ── 표시 ──

func _refresh_player() -> void:
	_hud.set_player(rules)


func _refresh_enemy() -> void:
	_hud.set_enemy(config.monster, _enemy.hp, _enemy.max_hp)


## 왼쪽 위의 짧은 알림. 한꺼번에 여러 개가 뜨면 아래로 쌓는다.
func _toast(message: String) -> void:
	if not _fx.is_inside_tree():   # 경기를 떠나면서 이룬 것
		return
	_toasts = _toasts + 1 if Time.get_ticks_msec() < _toast_until else 0
	if _toasts == 0:
		Sfx.play("achievement")
	_toast_until = Time.get_ticks_msec() + 1600
	_fx.text("toast%d" % _toasts, TOAST_AT + Vector2(0, 32 * _toasts), message, UITheme.C_WARN, false, 1.4)
