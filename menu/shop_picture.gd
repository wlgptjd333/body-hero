extends Control
## 상점 카드에 들어가는 그림: 능력치 눈금, 버프 물건, 글러브, 타격 효과 미리보기.

const Player := preload("res://fight/player.gd")
const HitFx := preload("res://fight/hit_fx.gd")
const INK := Color(0.06, 0.03, 0.06)
const GLOVES: Array[Texture2D] = [preload("res://assets/textures/characters/player/left_glove.png"), preload("res://assets/textures/characters/player/right_glove.png")]
const CROP: Array[Rect2] = [Rect2(230, 176, 402, 660), Rect2(109, 176, 402, 600)]   ## 그림에서 빈 곳을 뺀 자리
const REPEAT_SEC := 1.1

var _paint := Callable()
var _color := Color.WHITE
var _fx: Node2D
var _wait := 0.0


func _init() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_process(_fx != null)


## 단계만큼 채워지는 둥근 눈금과 가운데 값
static func gauge(text: String, level: int, steps: int, color: Color) -> Control:
	var p: Control = new()
	p._paint = p._gauge.bind(level, steps, color)
	var l := UITheme.label(text, "Stat")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_preset(PRESET_FULL_RECT)
	p.add_child(l)
	return p


static func thing(id: String) -> Control:
	var p: Control = new()
	p._paint = Callable(p, "_" + id)
	return p


static func gloves(color: Color) -> Control:
	var p: Control = new()
	p.material = Player.glove_material(color)
	p.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	p._paint = p._gloves
	return p


## 경기에서 쓰는 효과를 그대로 되풀이해 보여 준다.
static func effect(color: Color) -> Control:
	var p: Control = new()
	p._color = color
	p._fx = HitFx.new()
	p.add_child(p._fx)
	return p


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = REPEAT_SEC
		_fx.position = size * 0.5
		_fx.scale = Vector2.ONE * size.y / 300.0
		_fx.impact(Vector2.ZERO, Vector2(-0.6, -0.5), _color, 1.0)
		_fx.embers(Vector2.ZERO, Vector2(-0.4, -1.0), _color, 9)


func _draw() -> void:
	if _paint.is_valid():
		draw_set_transform(size * 0.5, 0.0, Vector2.ONE * minf(size.x, size.y) / 100.0)   # 그림은 100 x 100 안에 그린다
		_paint.call()


func _gauge(level: int, steps: int, color: Color) -> void:
	var slot := TAU * 0.75 / steps
	for i: int in steps:
		var a := PI * 0.75 + slot * i
		draw_arc(Vector2(0, 2), 40.0, a + slot * 0.14, a + slot * 0.86, 6, color if i < level else Color(1, 1, 1, 0.13), 9.0, true)


func _gloves() -> void:
	for i: int in 2:
		var s := CROP[i].size * 72.0 / CROP[i].size.y
		draw_texture_rect_region(GLOVES[i], Rect2(Vector2(-s.x - 2.0 if i == 0 else 2.0, -s.y * 0.5), s), CROP[i])


func _shape(points: Array, color: Color) -> void:
	var p := PackedVector2Array(points)
	draw_colored_polygon(p, color)
	p.append(p[0])
	p.append(p[1])
	draw_polyline(p, INK, 4.0, true)


## 아드레날린: 번개
func _buff_speed() -> void:
	_shape([Vector2(10, -40), Vector2(-24, 6), Vector2(-3, 6), Vector2(-12, 40), Vector2(25, -10), Vector2(4, -10)], UITheme.C_WARN)


## 에너지 드링크: 캔
func _buff_heal() -> void:
	_shape([Vector2(-15, -38), Vector2(15, -38), Vector2(20, -29), Vector2(20, 31), Vector2(15, 39), Vector2(-15, 39), Vector2(-20, 31), Vector2(-20, -29)], UITheme.C_SUCCESS)
	draw_line(Vector2(-18, -29), Vector2(18, -29), INK, 3.0, true)
	draw_line(Vector2(-18, 30), Vector2(18, 30), INK, 3.0, true)
	draw_line(Vector2(0, -13), Vector2(0, 15), INK, 9.0)
	draw_line(Vector2(-14, 1), Vector2(14, 1), INK, 9.0)


## 바세린: 뚜껑이 있는 통
func _buff_shield() -> void:
	_shape([Vector2(-31, -8), Vector2(31, -8), Vector2(28, 32), Vector2(-28, 32)], Color(0.35, 0.62, 0.95))
	_shape([Vector2(-34, -26), Vector2(34, -26), Vector2(34, -8), Vector2(-34, -8)], Color(0.2, 0.36, 0.72))
	_shape([Vector2(-19, 3), Vector2(19, 3), Vector2(18, 21), Vector2(-18, 21)], Color(0.97, 0.9, 0.62))


## 가드 마스터리: 방패
func _guard_mastery() -> void:
	_shape([Vector2(0, -40), Vector2(32, -28), Vector2(30, 6), Vector2(18, 26), Vector2(0, 40), Vector2(-18, 26), Vector2(-30, 6), Vector2(-32, -28)], Color(0.0, 0.62, 0.78))
	draw_colored_polygon(PackedVector2Array([Vector2(0, -30), Vector2(23, -21), Vector2(21, 4), Vector2(12, 20), Vector2(0, 29)]), UITheme.C_ACCENT)
