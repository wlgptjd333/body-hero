extends Control
## 상점의 그림: 경기 장면 미리보기, 버프 물건, 능력치 칸.

const Player := preload("res://fight/player.gd")
const HitFx := preload("res://fight/hit_fx.gd")
const INK := Color(0.09, 0.05, 0.04)
const GLOVES: Array[Texture2D] = [preload("res://assets/textures/characters/player/left_glove.png"), preload("res://assets/textures/characters/player/right_glove.png")]
const REPEAT_SEC := 0.9
const JAB_SEC := 0.12

var _paint := Callable()
var _color := Color.WHITE
var _fx: Node2D
var _hands: Array[Sprite2D] = []
var _clock := 0.0
var _side := 0


func _init() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_process(_fx != null)


## 지금 상대에게 이 글러브와 이 효과로 주먹을 날리는 모습
static func fight(stage: StageConfig, glove: Color, effect: Color) -> Control:
	var p: Control = new()
	p._color = effect
	for part: Array in [[stage.background, TextureRect.STRETCH_KEEP_ASPECT_COVERED, 0.62], [stage.portrait(), TextureRect.STRETCH_KEEP_ASPECT_CENTERED, 1.0]]:
		var t := TextureRect.new()
		t.texture = part[0]
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = part[1]
		t.set_anchors_preset(PRESET_FULL_RECT)
		t.offset_bottom = -70 if part[2] == 1.0 else 0
		t.modulate = Color(part[2], part[2], part[2])
		t.mouse_filter = MOUSE_FILTER_IGNORE
		p.add_child(t)
	for i: int in 2:
		var h := Sprite2D.new()
		h.texture = GLOVES[i]
		h.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		h.material = Player.glove_material(glove)
		p._hands.append(h)
		p.add_child(h)
	p._fx = HitFx.new()
	p.add_child(p._fx)
	return p


static func thing(id: String) -> Control:
	var p: Control = new()
	p._paint = Callable(p, "_" + id)
	return p


## 단계 수만큼 채워지는 칸
static func notches(level: int, steps: int) -> Control:
	var p: Control = new()
	p.custom_minimum_size = Vector2(steps * 19.0, 26.0)
	p.size_flags_vertical = SIZE_SHRINK_CENTER
	p._paint = p._notches.bind(level, steps)
	return p


func _process(delta: float) -> void:
	_clock += delta
	if _clock >= REPEAT_SEC:
		_clock = 0.0
		_side = 1 - _side
	var scale_by := size.y / 420.0
	var hit := Vector2(size.x * (0.44 if _side == 0 else 0.56), size.y * 0.36)
	for i: int in 2:
		var home := Vector2(size.x * (0.3 if i == 0 else 0.7), size.y - 52.0 * scale_by)
		var out := 0.0
		if i == _side:
			out = minf(_clock / JAB_SEC, 1.0) if _clock < JAB_SEC else maxf(0.0, 1.0 - (_clock - JAB_SEC) / 0.2)
		_hands[i].position = home.lerp(hit + Vector2(0, 40), out * out)
		_hands[i].scale = Vector2.ONE * 0.24 * scale_by * lerpf(1.0, 0.8, out)
	if _clock >= JAB_SEC and _clock - delta < JAB_SEC:
		_fx.position = hit
		_fx.scale = Vector2.ONE * scale_by * 0.8
		var dir := Vector2(0.6 if _side == 0 else -0.6, -0.5)
		_fx.impact(Vector2.ZERO, dir, _color, 1.0)
		_fx.embers(Vector2.ZERO, dir, _color, 9)


func _draw() -> void:
	if _paint.is_valid():
		_paint.call()


func _notches(level: int, steps: int) -> void:
	for i: int in steps:
		var x := i * 19.0
		draw_colored_polygon(PackedVector2Array([Vector2(x + 5, 3), Vector2(x + 17, 3), Vector2(x + 12, 23), Vector2(x, 23)]), UITheme.C_WARN if i < level else Color(0.27, 0.19, 0.15))


## 버프 그림은 100 x 100 안에 그리고, 붙여 놓은 스티커처럼 조금 기울인다.
func _place() -> void:
	draw_set_transform(size * 0.5, -0.12, Vector2.ONE * minf(size.x, size.y) / 140.0)


func _shape(points: Array, color: Color) -> void:
	var p := PackedVector2Array(points)
	draw_colored_polygon(p, color)
	p.append(p[0])
	p.append(p[1])
	draw_polyline(p, INK, 4.0, true)


## 아드레날린: 번개
func _buff_speed() -> void:
	_place()
	_shape([Vector2(10, -46), Vector2(-26, 6), Vector2(-4, 6), Vector2(-14, 46), Vector2(27, -11), Vector2(5, -11)], UITheme.C_WARN)
	draw_colored_polygon(PackedVector2Array([Vector2(4, -31), Vector2(-17, 1), Vector2(-9, 1)]), Color(1.0, 0.9, 0.55))


## 에너지 드링크: 캔
func _buff_heal() -> void:
	_place()
	_shape([Vector2(-17, -42), Vector2(17, -42), Vector2(23, -32), Vector2(23, 34), Vector2(17, 43), Vector2(-17, 43), Vector2(-23, 34), Vector2(-23, -32)], Color(0.72, 0.74, 0.72))
	_shape([Vector2(-23, -28), Vector2(23, -28), Vector2(23, 30), Vector2(-23, 30)], Color(0.25, 0.62, 0.36))
	_shape([Vector2(-23, 6), Vector2(23, -14), Vector2(23, 2), Vector2(-23, 22)], UITheme.C_WARN)


## 바세린: 뚜껑이 있는 통
func _buff_shield() -> void:
	_place()
	_shape([Vector2(-34, -8), Vector2(34, -8), Vector2(30, 34), Vector2(-30, 34)], Color(0.42, 0.62, 0.78))
	_shape([Vector2(-38, -28), Vector2(38, -28), Vector2(38, -8), Vector2(-38, -8)], Color(0.24, 0.36, 0.55))
	_shape([Vector2(-22, 3), Vector2(22, 3), Vector2(20, 23), Vector2(-20, 23)], Color(0.95, 0.86, 0.6))


## 가드 마스터리: 얼굴 앞에 모은 두 글러브
func _guard_mastery() -> void:
	draw_set_transform(size * 0.5)
	var k := minf(size.x, size.y) / 140.0
	for i: int in 2:
		var s := GLOVES[i].get_size() * 0.145 * k
		draw_texture_rect(GLOVES[i], Rect2(Vector2((-24.0 if i == 0 else 24.0) * k, 0) - s * 0.5, s), false)
