extends Node2D
## 플레이어의 두 글러브: 펀치, 어퍼컷, 가드, 스쿼트의 움직임.
## 피해·스태미너 계산은 match_state.gd, 맞았는지 판정은 fight.gd가 한다.

signal strike_landed(action: String, strength: float)   ## 글러브가 닿는 순간
signal guard_changed(on: bool)

const BUFFER_SEC := 0.25
## 자세: 쉬는 위치에서 옮길 거리(왼손 기준), 크기 배율
const PUNCH_REACH := Vector2(76, -205)
const PUNCH_SCALE := Vector2(0.84, 0.8)
const UPPER_DIP := Vector2(6, 30)
const UPPER_REACH := Vector2(66, -275)
const UPPER_SCALE := Vector2(1.06, 1.16)
const GUARD_OFFSET := Vector2(42, -90)
const GUARD_SCALE := Vector2(1.25, 1.25)
const PUNCH_OUT_SEC := 0.075
const PUNCH_BACK_SEC := 0.10
const UPPER_DIP_SEC := 0.03
const UPPER_OUT_SEC := 0.08
const UPPER_BACK_SEC := 0.12
const FOLLOW := Vector2(26, 34)      ## 실제 손 위치를 따라 움직이는 폭
const FOLLOW_SPEED := 18.0
const SQUAT_DROP := 90.0


class Hand:
	var node: Sprite2D
	var side: String
	var home: Vector2
	var size: Vector2
	var tween: Tween
	var flying := false        ## 뻗는 중(아직 닿기 전)
	var moving := false        ## 뻗거나 거두는 중
	var next := ""             ## 뻗는 중에 들어온 다음 공격
	var next_at := 0.0

	func mirror(v: Vector2) -> Vector2:
		return v if side == "l" else Vector2(-v.x, v.y)


var rules: RefCounted                ## fight/match_state.gd
var enabled := true

var _hands := {}
var _body: Tween
var _tint := Color.WHITE
var _clock := 0.0


func _ready() -> void:
	for side: String in ["l", "r"]:
		var h := Hand.new()
		h.node = $LeftGlove if side == "l" else $RightGlove
		h.side = side
		h.home = h.node.position
		h.size = h.node.scale
		_hands[side] = h
	set_tint(GameState.shop.color("glove"))


func set_tint(c: Color) -> void:
	_tint = c
	for side: String in _hands:
		_hands[side].node.modulate = c


func _process(delta: float) -> void:
	_clock += delta
	for side: String in _hands:
		var h: Hand = _hands[side]
		if not h.moving:
			var weight := 1.0 - exp(-FOLLOW_SPEED * delta)
			h.node.position = h.node.position.lerp(_rest_position(h), weight)
			h.node.scale = h.node.scale.lerp(h.size * (GUARD_SCALE if rules and rules.guarding else Vector2.ONE), weight)


## 쉬는 위치. 웹캠에 손이 보이면 실제 손을 조금 따라간다.
func _rest_position(h: Hand) -> Vector2:
	if rules and rules.guarding:
		return h.home + h.mirror(GUARD_OFFSET)
	var hand: Variant = WebcamLink.hand(h.side)
	if hand == null:
		return h.home + Vector2(0, sin(_clock * 3.0 + (0.0 if h.side == "l" else 0.6)) * 3.0)
	return h.home + (hand as Vector2).clamp(-Vector2.ONE, Vector2.ONE) * FOLLOW


# ── 입력 ──

func attack(action: String) -> void:
	if not enabled or rules.guarding:
		return
	var h: Hand = _hands[action.right(1)]
	if h.flying:
		h.next = action
		h.next_at = _clock
		return
	_strike(h, action)


func set_guard(on: bool) -> void:
	on = on and enabled
	if on == rules.guarding:
		return
	rules.set_guard(on)
	if on:
		for side: String in _hands:
			_stop(_hands[side])
	guard_changed.emit(on)


func squat() -> void:
	if _body:
		_body.kill()
	_body = create_tween().set_trans(Tween.TRANS_QUAD)
	var home := Vector2(position.x, get_meta("home_y", position.y))
	set_meta("home_y", home.y)
	_body.tween_property(self, "position:y", home.y + SQUAT_DROP, 0.10)
	_body.tween_interval(0.35)
	_body.tween_property(self, "position:y", home.y, 0.16)


## 맞거나 막았을 때 글러브가 잠깐 물든다. 끝나면 장착한 색으로 돌아온다.
func flash(color: Color, sec: float = 0.18) -> void:
	for side: String in _hands:
		var node: Sprite2D = _hands[side].node
		node.modulate = color
		create_tween().tween_property(node, "modulate", _tint, sec)


# ── 움직임 ──

func _strike(h: Hand, action: String) -> void:
	_stop(h)
	h.flying = true
	h.moving = true
	var strength: float = rules.spend_attack(action)
	var t := create_tween()
	h.tween = t
	if action.begins_with("upper"):
		t.tween_property(h.node, "position", h.home + h.mirror(UPPER_DIP), UPPER_DIP_SEC)
		_move(t, h, UPPER_REACH, UPPER_SCALE, UPPER_OUT_SEC)
		t.tween_callback(_land.bind(h, action, strength))
		_move_home(t, h, UPPER_BACK_SEC)
	else:
		_move(t, h, PUNCH_REACH, PUNCH_SCALE, PUNCH_OUT_SEC)
		t.tween_callback(_land.bind(h, action, strength))
		_move_home(t, h, PUNCH_BACK_SEC)


func _move(t: Tween, h: Hand, offset: Vector2, mul: Vector2, sec: float) -> void:
	t.tween_property(h.node, "position", h.home + h.mirror(offset), sec).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(h.node, "scale", h.size * mul, sec)


func _move_home(t: Tween, h: Hand, sec: float) -> void:
	t.tween_property(h.node, "position", h.home, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(h.node, "scale", h.size, sec)
	t.tween_callback(func() -> void: h.moving = false)


func _land(h: Hand, action: String, strength: float) -> void:
	h.flying = false
	strike_landed.emit(action, strength)
	if h.next != "":
		var next := h.next
		h.next = ""
		if _clock - h.next_at <= BUFFER_SEC:
			attack.call_deferred(next)


func _stop(h: Hand) -> void:
	if h.tween:
		h.tween.kill()
	h.flying = false
	h.moving = false
	h.next = ""
