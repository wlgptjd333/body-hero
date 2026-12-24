extends Node2D
## 적: 쉬기 → (공격 예고 → 타격) 또는 피하기를 되풀이한다. 보스는 체력 절반에서 분노한다.
## 맞는 동안에도 공격 시계는 계속 가므로 연타만으로 적을 묶어 둘 수 없다. 묶으려면 어퍼컷으로 끊어야 한다.

signal attack_started(windup: float, special: bool)
signal attack_landed(damage: float)
signal hp_changed
signal enraged       ## 분노 연출이 끝났다
signal died

enum State { INTRO, IDLE, WINDUP, RECOVER, EVADE, STAGGER, RAGE, DEAD }

const B := preload("res://state/balance.gd")
const EVADE_SHIFT := 110.0
const HIT_POSE_SEC := 0.16
const RECOVER_SEC := 0.35
const RAGE_SEC := 1.2
const RAGE_DELAY_MUL := 0.6
const INTRO_SEC := 0.7
const IDLE_FPS := 5.0
const TRANSITIONS := {
	State.INTRO: [State.IDLE],
	State.IDLE: [State.WINDUP, State.EVADE, State.RAGE, State.DEAD],
	State.WINDUP: [State.RECOVER, State.STAGGER, State.RAGE, State.DEAD],
	State.RECOVER: [State.IDLE, State.STAGGER, State.RAGE, State.DEAD],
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
var rng := RandomNumberGenerator.new()

var _damage := 0.0
var _base_delay := 1.0    ## 난이도가 정한 쉬는 시간 배율
var _delay_mul := 1.0
var _left := 0.0          ## 지금 상태가 끝날 때까지
var _attack_left := 0.0
var _evade_left := INF
var _hit_left := 0.0
var _special := false
var _home := Vector2.ZERO
var _tween: Tween

@onready var sprite: AnimatedSprite2D = $Sprite


func setup(p_config: StageConfig, difficulty: String) -> void:
	config = p_config
	var d: Dictionary = B.DIFFICULTY[difficulty]
	max_hp = config.hp * d["hp"]
	_damage = config.damage * d["damage"]
	_base_delay = d["delay"]
	_home = config.enemy_position
	position = _home
	sprite.scale = Vector2.ONE * config.enemy_scale
	sprite.sprite_frames = _build_frames(config.sprites)
	revive()


func revive() -> void:
	hp = max_hp
	raged = false
	_hit_left = 0.0
	_delay_mul = _base_delay
	modulate = Color.WHITE
	hp_changed.emit()
	state = State.INTRO
	_left = INTRO_SEC
	_play("intro" if sprite.sprite_frames.has_animation("intro") else "idle", INTRO_SEC)
	_animate(func(t: Tween) -> void:
		position = _home + Vector2(0, -80)
		t.tween_property(self, "position", _home, INTRO_SEC * 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT))


# ── 맞기 ──

func can_be_hit() -> bool:
	return state in [State.IDLE, State.WINDUP, State.RECOVER, State.STAGGER]


func can_be_countered() -> bool:
	return state in [State.WINDUP, State.STAGGER]


func hit(damage: float, action: String) -> void:
	if not can_be_hit():
		return
	hp = maxf(0.0, hp - damage)
	hp_changed.emit()
	if hp <= 0.0:
		_die()
	elif config.boss and not raged and hp <= max_hp * 0.5:
		_rage()
	elif state == State.WINDUP and action.begins_with("upper"):
		stagger()
	else:
		_hit_pose(action)


## 비틀거린다: 어퍼컷으로 공격을 끊거나 딱 맞춰 막았을 때.
func stagger() -> void:
	if state in [State.WINDUP, State.RECOVER]:
		_enter(State.STAGGER, B.STAGGER_SEC)
		_hit_left = 0.0
		_play("hit", B.STAGGER_SEC)
		_animate(func(t: Tween) -> void:
			for x: float in [-10.0, 10.0, -6.0, 6.0, 0.0]:
				t.tween_property(self, "position", _home + Vector2(x, 0), 0.06))


func _hit_pose(action: String) -> void:
	var push := Vector2(14.0 if action.ends_with("_l") else -14.0, -18.0 if action.begins_with("upper") else 0.0)
	if state != State.WINDUP:   # 공격 예고 자세는 가리지 않는다
		_hit_left = HIT_POSE_SEC
		_play("uhit" if action.begins_with("upper") and sprite.sprite_frames.has_animation("uhit") else "hit", HIT_POSE_SEC)
	_animate(func(t: Tween) -> void:
		position = _home + push
		t.tween_property(self, "position", _home, 0.12))
	sprite.modulate = Color(1.4, 0.55, 0.55)
	create_tween().tween_property(sprite, "modulate", _base_color(), 0.14)


func _die() -> void:
	_enter(State.DEAD, INF)
	_play("ko", 0.75)
	_animate(func(t: Tween) -> void: t.tween_property(self, "position", _home + Vector2(0, 36), 0.4))
	died.emit()


func _rage() -> void:
	raged = true
	_enter(State.RAGE, RAGE_SEC)
	_delay_mul *= RAGE_DELAY_MUL
	_play("rage" if sprite.sprite_frames.has_animation("rage") else "idle", RAGE_SEC)
	sprite.modulate = _base_color()


func _base_color() -> Color:
	return Color(1.0, 0.72, 0.68) if raged else Color.WHITE


# ── 매 프레임 ──

func _process(delta: float) -> void:
	if state == State.DEAD or config == null:
		return
	if _hit_left > 0.0:
		_hit_left -= delta
		if _hit_left <= 0.0 and state in [State.IDLE, State.RECOVER, State.STAGGER]:
			_play("hit" if state == State.STAGGER else "idle")
	_left -= delta
	match state:
		State.IDLE:
			_attack_left -= delta
			_evade_left -= delta
			if _attack_left <= 0.0:
				_start_attack()
			elif _evade_left <= 0.0 and _hit_left <= 0.0:
				_evade()
		State.WINDUP:
			if _left <= 0.0:
				_enter(State.RECOVER, RECOVER_SEC)
				sprite.frame = maxi(sprite.frame, _impact_frame())
				attack_landed.emit(_damage * (B.SPECIAL_DAMAGE_MUL if _special else 1.0))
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
	_play("idle")


func _start_attack() -> void:
	_special = config.boss and sprite.sprite_frames.has_animation("special") and rng.randf() < B.SPECIAL_CHANCE
	var windup := config.windup * (1.35 if _special else 1.0)
	_enter(State.WINDUP, windup)
	_hit_left = 0.0
	var anim := "special" if _special else "attack"
	# 닿는 그림(impact)이 예고가 끝나는 순간에 나오게 재생 속도를 맞춘다
	_play(anim, windup * sprite.sprite_frames.get_frame_count(anim) / float(_impact_frame()))
	attack_started.emit(windup, _special)


func _impact_frame() -> int:
	return maxi(1, sprite.sprite_frames.get_frame_count(sprite.animation) - 2)


func _evade() -> void:
	_enter(State.EVADE, config.evade_sec)
	var x := EVADE_SHIFT * (1.0 if rng.randf() < 0.5 else -1.0)
	_animate(func(t: Tween) -> void:
		t.tween_property(self, "position", _home + Vector2(x, 8), config.evade_sec * 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_interval(config.evade_sec * 0.35)
		t.tween_property(self, "position", _home, config.evade_sec * 0.35).set_trans(Tween.TRANS_QUAD))


func _enter(next: State, sec: float) -> void:
	assert(next in TRANSITIONS[state], "잘못된 상태 전환 %s → %s" % [State.keys()[state], State.keys()[next]])
	state = next
	_left = sec


func _animate(build: Callable) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	build.call(_tween)


# ── 그림 ──

## sec를 주면 그 시간에 맞춰 한 번 재생한다.
func _play(anim: String, sec: float = 0.0) -> void:
	var f := sprite.sprite_frames
	sprite.stop()
	sprite.play(anim, 1.0 if sec <= 0.0 else f.get_frame_count(anim) / sec / f.get_animation_speed(anim))


static func _build_frames(dir: String) -> SpriteFrames:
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
