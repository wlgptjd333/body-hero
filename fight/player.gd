extends Node2D
## 플레이어의 두 글러브: 펀치, 어퍼컷, 가드, 스쿼트의 움직임.
## 피해·스태미너 계산은 match_state.gd, 맞았는지 판정은 fight.gd가 한다.

## 글러브가 닿는 순간. strength는 지친 정도(1.0 = 멀쩡함), power는 주먹의 세기(MatchState.Power)
signal strike_landed(action: String, strength: float, power: int)
signal guard_changed(on: bool)

const MatchState := preload("res://fight/match_state.gd")
const GLOVE_SHADER := preload("res://fight/glove.gdshader")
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
const PUNCH_TWIST := 0.22            ## 뻗을 때 손목을 비트는 각도 (왼손 기준, 라디안)
const UPPER_TWIST := 0.35
## 세기(약, 보통, 강)에 따른 뻗는 시간과 거리
const POWER_TIME: Array[float] = [1.2, 1.0, 0.85]
const POWER_REACH: Array[float] = [0.8, 1.0, 1.12]
const TRAIL_SEC := 0.13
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
	var trail := false         ## 잔상을 남기는 중
	var next := ""             ## 뻗는 중에 들어온 다음 공격
	var next_id := 0
	var next_at := 0.0

	func mirror(v: Vector2) -> Vector2:
		return v if side == "l" else Vector2(-v.x, v.y)


var rules: RefCounted                ## fight/match_state.gd
var enabled := true

var _hands := {}
var _body: Tween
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


## 글러브 색. 흰색은 그림 그대로(빨강)라는 뜻이다. 상점 그림도 같은 것을 쓴다.
static func glove_material(c: Color) -> ShaderMaterial:
	if c == Color.WHITE:
		return null
	var m := ShaderMaterial.new()
	m.shader = GLOVE_SHADER
	m.set_shader_parameter("tint", c)
	return m


func set_tint(c: Color) -> void:
	var m := glove_material(c)
	for side: String in _hands:
		_hands[side].node.material = m


func _process(delta: float) -> void:
	_clock += delta
	for side: String in _hands:
		var h: Hand = _hands[side]
		if h.flying and h.trail:
			_leave_trail(h)
		if not h.moving:
			var weight := 1.0 - exp(-FOLLOW_SPEED * delta)
			h.node.position = h.node.position.lerp(_rest_position(h), weight)
			h.node.rotation = lerpf(h.node.rotation, 0.0, weight)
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

## id는 웹캠 동작의 번호. 세기를 찾을 때 쓰고, 키보드는 0이다.
func attack(action: String, id: int = 0) -> void:
	if not enabled or rules.guarding:
		return
	var h: Hand = _hands[action.right(1)]
	if h.flying:
		h.next = action
		h.next_id = id
		h.next_at = _clock
		return
	_strike(h, action, id)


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


## 맞았다: 두 손이 튕겨 나갔다가 돌아온다.
func flinch(force: float) -> void:
	for side: String in _hands:
		var h: Hand = _hands[side]
		_stop(h)
		h.node.position = h.home + h.mirror(Vector2(-46, 52)) * force
		h.node.rotation = -0.3 * force if side == "l" else 0.3 * force


## 맞거나 막았을 때 글러브가 잠깐 물든다. 끝나면 장착한 색으로 돌아온다.
func flash(color: Color, sec: float = 0.18) -> void:
	for side: String in _hands:
		var node: Sprite2D = _hands[side].node
		node.modulate = color
		create_tween().tween_property(node, "modulate", Color.WHITE, sec)


# ── 움직임 ──

func _strike(h: Hand, action: String, id: int) -> void:
	_stop(h)
	h.flying = true
	h.moving = true
	var strength: float = rules.spend_attack(action)
	var upper := action.begins_with("upper")
	# 뻗기 시작할 때의 세기는 아직 어림값이라 움직임에만 쓰고, 피해는 닿는 순간의 값으로 정한다
	var power := MatchState.power_of(WebcamLink.power(id))
	var time := POWER_TIME[power]
	var reach := POWER_REACH[power]
	Sfx.play("swing_strong" if power == MatchState.Power.STRONG else "swing", 0.85 if upper else 1.0)
	h.trail = upper or power == MatchState.Power.STRONG
	var t := create_tween()
	h.tween = t
	if upper:
		t.tween_property(h.node, "position", h.home + h.mirror(UPPER_DIP), UPPER_DIP_SEC)
		_move(t, h, UPPER_REACH * reach, UPPER_SCALE, UPPER_OUT_SEC * time, UPPER_TWIST)
		t.tween_callback(_land.bind(h, action, strength, id))
		_move_home(t, h, UPPER_BACK_SEC)
	else:
		_move(t, h, PUNCH_REACH * reach, PUNCH_SCALE, PUNCH_OUT_SEC * time, PUNCH_TWIST)
		t.tween_callback(_land.bind(h, action, strength, id))
		_move_home(t, h, PUNCH_BACK_SEC)


func _move(t: Tween, h: Hand, offset: Vector2, mul: Vector2, sec: float, twist: float) -> void:
	t.tween_property(h.node, "position", h.home + h.mirror(offset), sec).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(h.node, "scale", h.size * mul, sec)
	t.parallel().tween_property(h.node, "rotation", twist if h.side == "l" else -twist, sec)


func _move_home(t: Tween, h: Hand, sec: float) -> void:
	t.tween_property(h.node, "position", h.home, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(h.node, "scale", h.size, sec)
	t.parallel().tween_property(h.node, "rotation", 0.0, sec)
	t.tween_callback(func() -> void: h.moving = false)


func _leave_trail(h: Hand) -> void:
	var g := Sprite2D.new()
	g.texture = h.node.texture
	g.transform = h.node.transform
	g.material = h.node.material
	g.modulate = Color(1, 1, 1, 0.3)
	add_child(g)
	move_child(g, 0)   # 진짜 글러브 뒤에 그린다
	var t := g.create_tween()
	t.tween_property(g, "modulate:a", 0.0, TRAIL_SEC)
	t.tween_callback(g.queue_free)


func _land(h: Hand, action: String, strength: float, id: int) -> void:
	h.flying = false
	strike_landed.emit(action, strength, MatchState.power_of(WebcamLink.power(id)))
	if h.next != "":
		var next := h.next
		h.next = ""
		if _clock - h.next_at <= BUFFER_SEC:
			attack.call_deferred(next, h.next_id)


func _stop(h: Hand) -> void:
	if h.tween:
		h.tween.kill()
	h.flying = false
	h.moving = false
	h.next = ""
