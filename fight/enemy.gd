extends Node2D
## 적: 쉬기 → (예고 → 타격)을 한 번에서 세 번 → 쉬기, 사이사이 피하기. 보스는 체력 절반에서 끓어오른다.
## 맞는 동안에도 공격 시계는 계속 가므로 연타만으로 적을 묶어 둘 수 없다. 묶으려면 어퍼컷으로 끊어야 한다.

signal landed        ## 등장하면서 바닥에 닿았다
signal attack_started(windup: float, heavy: bool, side: float)
signal attack_landed(damage: float, heavy: bool)
signal staggered
signal hp_changed
signal enraged       ## 끓어오르는 연출이 끝났다
signal died

enum State { INTRO, IDLE, WINDUP, RECOVER, EVADE, STAGGER, RAGE, DEAD }

const B := preload("res://state/balance.gd")
const RIM := preload("res://fight/rim.gdshader")
const Shadow := preload("res://fight/shadow.gd")
const EVADE_SHIFT := 110.0
const HIT_POSE_SEC := 0.16
const RECOVER_SEC := 0.35
const CHAIN_SEC := 0.12        ## 이어 때릴 때 다음 예고까지
const MIN_WINDUP := 0.42       ## 아무리 빠른 공격도 이만큼은 예고한다
const RAGE_SEC := 1.2
const RAGE_DELAY_MUL := 0.6
const INTRO_SEC := 0.7
const DROP_FROM := 640.0       ## 등장할 때 떨어지는 높이. 화면 밖이다
const IDLE_FPS := 5.0
## 공격 종류: [[예고 시간 배율, 피해 배율], ...]. 피해 0은 때리는 척만 한다
const MOVES := {
	"hit": [[1.0, 1.0]],
	"double": [[1.0, 0.65], [0.55, 0.65]],
	"triple": [[1.0, 0.5], [0.5, 0.5], [0.5, 0.5]],
	"feint": [[0.6, 0.0], [0.7, 1.0]],
	"heavy": [[1.4, 1.5]],
}
const TRANSITIONS := {
	State.INTRO: [State.IDLE],
	State.IDLE: [State.WINDUP, State.EVADE, State.RAGE, State.DEAD],
	State.WINDUP: [State.RECOVER, State.STAGGER, State.RAGE, State.DEAD],
	State.RECOVER: [State.IDLE, State.WINDUP, State.STAGGER, State.RAGE, State.DEAD],
	State.EVADE: [State.IDLE],
	State.STAGGER: [State.IDLE, State.RAGE, State.DEAD],
	State.RAGE: [State.IDLE],
	State.DEAD: [State.INTRO],
}

var config: StageConfig
var max_hp := 100.0
var hp := 100.0
var state := State.INTRO
var raged := false
var waiting := false      ## 경기 시작 전이라 때리지도 피하지도 않는다
var rng := RandomNumberGenerator.new()

var _damage := 0.0
var _base_delay := 1.0    ## 난이도가 정한 쉬는 시간 배율
var _delay_mul := 1.0
var _left := 0.0          ## 지금 상태가 끝날 때까지
var _attack_left := 0.0
var _evade_left := INF
var _hit_left := 0.0
var _steps: Array = []    ## 이번 공격에서 아직 남은 타격
var _step_damage := 0.0
var _fake := false        ## 때리는 척만 하는 중
var _heavy := false
var _armor_left := 0
var _side := 1.0          ## 때리는 손. 1은 그림 그대로, -1은 뒤집은 그림
var _home := Vector2.ZERO
var _size := Vector2.ONE
var _clock := 0.0
var _move: Tween          ## 몸 전체의 위치
var _pose: Tween          ## 그림의 크기·기울기
var _glow: Tween

var _shadow := Shadow.new()

@onready var sprite: AnimatedSprite2D = $Sprite


## delay초 뒤에 등장한다.
func setup(p_config: StageConfig, difficulty: String, delay: float = 0.0) -> void:
	config = p_config
	var d: Dictionary = B.DIFFICULTY[difficulty]
	max_hp = config.hp * d["hp"]
	_damage = config.damage * d["damage"]
	_base_delay = d["delay"]
	_home = config.enemy_position
	_size = Vector2.ONE * config.enemy_scale
	position = _home
	sprite.sprite_frames = build_frames(config.sprites)
	var m := ShaderMaterial.new()
	m.shader = RIM
	sprite.material = m
	if _shadow.get_parent() == null:
		add_child(_shadow)
		move_child(_shadow, 0)
	revive(delay)


func revive(delay: float = 0.0) -> void:
	hp = max_hp
	raged = false
	_hit_left = 0.0
	_steps = []
	_delay_mul = _base_delay
	modulate = Color.WHITE
	sprite.modulate = Color.WHITE
	sprite.flip_h = false
	hp_changed.emit()
	state = State.INTRO
	_left = INTRO_SEC + delay
	_play("intro" if sprite.sprite_frames.has_animation("intro") else "idle", INTRO_SEC)
	position = _home + Vector2(0, -DROP_FROM)
	_move = _fresh(_move)
	_move.tween_interval(delay)
	_move.tween_property(self, "position", _home, INTRO_SEC * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_move.tween_callback(landed.emit)
	# 떨어져서 납작해졌다가 돌아온다
	var t := _new_pose()
	sprite.scale = _size * Vector2(0.92, 1.1)
	t.tween_interval(delay + INTRO_SEC * 0.45)
	t.tween_property(sprite, "scale", _size * Vector2(1.16, 0.82), 0.05)
	t.tween_property(sprite, "scale", _size, INTRO_SEC * 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


# ── 맞기 ──

func can_be_hit() -> bool:
	return state in [State.IDLE, State.WINDUP, State.RECOVER, State.STAGGER]


func can_be_countered() -> bool:
	return state in [State.WINDUP, State.STAGGER]


## strong이면 평소보다 세게 친 공격: 더 크게 밀리고 맷집을 두 번만큼 깎는다.
func hit(damage: float, action: String, strong: bool = false, color: Color = Color(1.0, 0.62, 0.15)) -> void:
	if not can_be_hit():
		return
	hp = maxf(0.0, hp - damage)
	hp_changed.emit()
	_flash(color, 1.0 if strong else 0.7)
	if hp <= 0.0:
		_die(action)
	elif config.boss and not raged and hp <= max_hp * 0.5:
		_rage()
	elif state == State.WINDUP and action.begins_with("upper"):
		_armor_left -= 2 if strong else 1
		if _armor_left < 0:
			stagger()
	else:
		_hit_pose(action, strong)


## 비틀거린다: 어퍼컷으로 공격을 끊거나 딱 맞춰 막았을 때. 이어지던 공격도 끝난다.
func stagger() -> void:
	if state not in [State.WINDUP, State.RECOVER]:
		return
	_enter(State.STAGGER, B.STAGGER_SEC)
	_steps = []
	_hit_left = 0.0
	_play("hit", B.STAGGER_SEC)
	_move_to(_home, 0.12)
	var t := _new_pose()
	t.tween_property(sprite, "scale", _size * Vector2(0.94, 1.05), 0.08)
	for lean: float in [-0.13, 0.11, -0.08, 0.05]:
		t.tween_property(sprite, "rotation", lean * _side, B.STAGGER_SEC / 5.0).set_trans(Tween.TRANS_SINE)
	_settle(t, 0.12)
	staggered.emit()


func _hit_pose(action: String, strong: bool) -> void:
	var dir := 1.0 if action.ends_with("_l") else -1.0
	var upper := action.begins_with("upper")
	var force := 1.7 if strong else 1.0
	if state == State.WINDUP:   # 공격 예고 자세는 가리지 않는다
		return
	if state != State.STAGGER:
		_hit_left = HIT_POSE_SEC
	sprite.flip_h = false
	_play("uhit" if upper and sprite.sprite_frames.has_animation("uhit") else "hit", HIT_POSE_SEC)
	position = _home + Vector2(16.0 * dir, -26.0 if upper else -4.0) * force
	_move_to(_home, 0.2 * force)
	var t := _new_pose()
	sprite.scale = _size * (Vector2(0.9, 1.13) if upper else Vector2(1.1, 0.91)).lerp(Vector2.ONE, 0.0 if strong else 0.35)
	sprite.rotation = (0.05 if upper else 0.09) * dir * force
	_settle(t, 0.28)


func _die(action: String) -> void:
	_enter(State.DEAD, INF)
	_steps = []
	sprite.flip_h = false
	_play("ko", 0.75)
	var dir := 1.0 if action.ends_with("_l") else -1.0
	position = _home
	_move = _fresh(_move)
	_move.tween_property(self, "position", _home + Vector2(26.0 * dir, -54), 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_move.tween_property(self, "position", _home + Vector2(44.0 * dir, 44), 0.34).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var t := _new_pose()
	t.tween_property(sprite, "rotation", 0.2 * dir, 0.2)
	t.parallel().tween_property(sprite, "scale", _size * Vector2(0.95, 1.08), 0.2)
	t.tween_property(sprite, "scale", _size * Vector2(1.08, 0.88), 0.14)
	t.parallel().tween_property(sprite, "rotation", 0.08 * dir, 0.14)
	t.tween_property(sprite, "scale", _size, 0.2)
	died.emit()


func _rage() -> void:
	raged = true
	_enter(State.RAGE, RAGE_SEC)
	_steps = []
	_delay_mul *= RAGE_DELAY_MUL
	sprite.flip_h = false
	_play("rage" if sprite.sprite_frames.has_animation("rage") else "idle", RAGE_SEC)
	sprite.modulate = Color(1.0, 0.72, 0.68)
	Sfx.play("rage")
	_move_to(_home, 0.1)
	var t := _new_pose()
	t.tween_property(sprite, "scale", _size * 0.88, 0.25).set_trans(Tween.TRANS_QUAD)
	t.tween_property(sprite, "scale", _size * 1.2, 0.12).set_trans(Tween.TRANS_BACK)
	for i: int in 6:
		t.tween_property(sprite, "rotation", 0.035 * (1 if i % 2 == 0 else -1), 0.05)
	_settle(t, 0.3)


# ── 매 프레임 ──

func _process(delta: float) -> void:
	if config:
		_shadow.lift = maxf(0.0, _home.y - position.y)
		_shadow.position.y = config.feet * _size.y + _home.y - position.y
	if state == State.DEAD or config == null:
		return
	_clock += delta
	if _hit_left > 0.0:
		_hit_left -= delta
		if _hit_left <= 0.0 and state in [State.IDLE, State.RECOVER]:
			_play("idle")
	_left -= delta
	match state:
		State.IDLE:
			sprite.position.y = sin(_clock * 3.4) * 4.0
			if waiting:
				return
			_attack_left -= delta
			_evade_left -= delta
			if _attack_left <= 0.0:
				_start_attack()
			elif _evade_left <= 0.0 and _hit_left <= 0.0:
				_evade()
		State.WINDUP:
			if _left <= 0.0:
				_strike()
		State.RECOVER:
			if _left <= 0.0:
				if _steps.is_empty():
					_rest()
				else:
					_next_step()
		State.RAGE:
			if _left <= 0.0:
				_rest()
				enraged.emit()
		_:
			if _left <= 0.0:
				_rest()


func _rest() -> void:
	_enter(State.IDLE, INF)
	_attack_left = rng.randf_range(config.attack_delay.x, config.attack_delay.y) * _delay_mul
	_evade_left = rng.randf_range(config.evade_delay.x, config.evade_delay.y) if config.evade_delay.x > 0.0 else INF
	sprite.flip_h = false
	if _hit_left <= 0.0:   # 맞는 그림은 끝까지 보여 준다
		_play("idle")


# ── 공격 ──

func _start_attack(kind: String = "") -> void:
	if kind == "":
		kind = _pick(config.moves)
	_steps = MOVES[kind].duplicate()
	_heavy = kind == "heavy"
	_armor_left = config.armor
	_side = 1.0 if rng.randf() < 0.5 else -1.0
	_next_step()


func _pick(weights: Dictionary) -> String:
	var at := rng.randf() * float(weights.values().reduce(func(a: float, b: float) -> float: return a + b, 0.0))
	for k: String in weights:
		at -= weights[k]
		if at < 0.0:
			return k
	return weights.keys()[0]


func _next_step() -> void:
	var step: Array = _steps.pop_front()
	var windup := maxf(MIN_WINDUP, config.windup * step[0])
	_step_damage = _damage * step[1]
	_fake = step[1] <= 0.0
	_side = -_side
	_enter(State.WINDUP, windup)
	_hit_left = 0.0
	var anim := "special" if _heavy and sprite.sprite_frames.has_animation("special") else "attack"
	sprite.flip_h = _side < 0.0
	sprite.position.y = 0.0
	# 닿는 그림(impact)이 예고가 끝나는 순간에 나오게 재생 속도를 맞춘다
	_play(anim, windup * sprite.sprite_frames.get_frame_count(anim) / float(_impact_frame(anim)))
	if _fake:
		sprite.speed_scale = 0.55   # 속임수: 팔을 다 뻗지 않는다
	# 몸을 뒤로 젖혔다가 마지막에 덮치듯 나온다
	var back := windup * 0.72
	var big := 1.0 + (0.24 if _heavy else 0.14)
	_move = _fresh(_move)
	_move.tween_property(self, "position", _home + Vector2(14.0 * _side, -16), back).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var t := _new_pose()
	t.tween_property(sprite, "scale", _size * (0.86 if _heavy else 0.93), back).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(sprite, "rotation", 0.09 * _side, back)
	if not _fake:
		_move.tween_property(self, "position", _home + Vector2(-10.0 * _side, 30), windup - back).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		t.tween_property(sprite, "scale", _size * big, windup - back).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(sprite, "rotation", -0.05 * _side, windup - back)
	if _heavy:
		_flash(UITheme.C_HEAVY, 1.0, windup)
	attack_started.emit(windup, _heavy, _side)


func _strike() -> void:
	_enter(State.RECOVER, RECOVER_SEC if _steps.is_empty() else CHAIN_SEC)
	sprite.speed_scale = 1.0
	_move_to(_home, 0.22)
	_settle(_new_pose(), 0.25)
	if not _fake:
		sprite.frame = maxi(sprite.frame, _impact_frame(sprite.animation))
		attack_landed.emit(_step_damage, _heavy)
	else:
		_play("idle")


## 이번 공격의 주먹이 닿을 자리 (이 노드의 부모 좌표).
func fist_position() -> Vector2:
	var at := Vector2(0, 70) if sprite.animation == "special" else config.fist   # 보스의 특수 공격은 몸에서 뿜는다
	return position + Vector2(at.x * (-1.0 if sprite.flip_h else 1.0), at.y) * _size


func _impact_frame(anim: String) -> int:
	return maxi(1, sprite.sprite_frames.get_frame_count(anim) - 2)


func _evade() -> void:
	_enter(State.EVADE, config.evade_sec)
	var dir := 1.0 if rng.randf() < 0.5 else -1.0
	_move = _fresh(_move)
	_move.tween_property(self, "position", _home + Vector2(EVADE_SHIFT * dir, 8), config.evade_sec * 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_move.tween_interval(config.evade_sec * 0.35)
	_move.tween_property(self, "position", _home, config.evade_sec * 0.35).set_trans(Tween.TRANS_QUAD)
	var t := _new_pose()
	t.tween_property(sprite, "rotation", 0.16 * dir, config.evade_sec * 0.3)
	t.tween_interval(config.evade_sec * 0.3)
	_settle(t, config.evade_sec * 0.4)


func _enter(next: State, sec: float) -> void:
	assert(next in TRANSITIONS[state], "잘못된 상태 전환 %s → %s" % [State.keys()[state], State.keys()[next]])
	state = next
	_left = sec


# ── 움직임과 그림 ──

func _fresh(old: Tween) -> Tween:
	if old:
		old.kill()
	return create_tween()


func _new_pose() -> Tween:
	_pose = _fresh(_pose)
	return _pose


func _settle(t: Tween, sec: float) -> void:
	t.tween_property(sprite, "scale", _size, sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(sprite, "rotation", 0.0, sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _move_to(to: Vector2, sec: float, trans := Tween.TRANS_QUAD, ease := Tween.EASE_OUT) -> void:
	_move = _fresh(_move)
	_move.tween_property(self, "position", to, sec).set_trans(trans).set_ease(ease)


func _flash(color: Color, amount: float, sec: float = 0.14) -> void:
	var m: ShaderMaterial = sprite.material
	if m == null:
		return
	m.set_shader_parameter("rim_color", color)
	_glow = _fresh(_glow)
	_glow.tween_method(func(v: float) -> void: m.set_shader_parameter("amount", v), amount, 0.0, sec)


## sec를 주면 그 시간에 맞춰 한 번 재생한다.
func _play(anim: String, sec: float = 0.0) -> void:
	var f := sprite.sprite_frames
	sprite.stop()
	sprite.speed_scale = 1.0
	sprite.play(anim, 1.0 if sec <= 0.0 else f.get_frame_count(anim) / sec / f.get_animation_speed(anim))


## 폴더의 그림을 이름으로 모은다. 첫 화면도 쓴다.
static func build_frames(dir: String) -> SpriteFrames:
	var f := SpriteFrames.new()
	f.remove_animation("default")
	var files := {"idle": "idle", "hit": "hit", "uhit": "uhit", "ko": "ko", "attack": "punch_l", "intro": "intro", "rage": "rage", "special": "special"}
	for anim: String in files:
		var n := 1
		while ResourceLoader.exists("%s/%s_%s_%02d.png" % [dir, dir.get_file(), files[anim], n]):
			if n == 1:
				f.add_animation(anim)
				f.set_animation_loop(anim, anim == "idle")
				f.set_animation_speed(anim, IDLE_FPS)
			f.add_frame(anim, load("%s/%s_%s_%02d.png" % [dir, dir.get_file(), files[anim], n]))
			n += 1
	return f
