extends Control
## 별 세 개. 글자(★) 대신 경기 그림처럼 먹선을 두르고 조금씩 삐뚤게 그린다.

const INK := Color(0.09, 0.05, 0.04)
const TILT: Array[float] = [-0.16, 0.05, 0.2]

var got := 0
var total := 3
var radius := 12.0


static func make(p_got: int, p_radius: float = 12.0, p_total: int = 3) -> Control:
	var s: Control = new()
	s.got = p_got
	s.total = p_total
	s.radius = p_radius
	s.custom_minimum_size = Vector2(p_radius * 2.3 * p_total, p_radius * 2.3)
	s.size_flags_horizontal = SIZE_SHRINK_CENTER
	s.size_flags_vertical = SIZE_SHRINK_CENTER
	s.grow_horizontal = GROW_DIRECTION_BEGIN   # 오른쪽 위에 붙여도 화면 밖으로 나가지 않게
	s.mouse_filter = MOUSE_FILTER_IGNORE
	return s


func _draw() -> void:
	for i: int in total:
		draw_set_transform(Vector2(radius * 2.3 * (i + 0.5), size.y * 0.5 + radius * 0.06), TILT[i % 3])
		draw_colored_polygon(_star(radius * 1.12), INK)
		draw_colored_polygon(_star(radius * 0.86), UITheme.C_WARN if i < got else Color(0.27, 0.19, 0.15))


static func _star(r: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i: int in 10:
		p.append(Vector2.from_angle(-PI / 2.0 + PI * i / 5.0) * (r if i % 2 == 0 else r * 0.5))
	return p
