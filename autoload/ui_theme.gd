extends Node
## 게임 전체의 UI 테마. 색과 글자 크기는 여기서만 정하고, 각 화면은
## theme_type_variation("Title", "PrimaryButton" 등)만 고른다.

const C_ACCENT := Color(0.0, 0.9, 1.0)
const C_DANGER := Color(1.0, 0.2, 0.4)
const C_WARN := Color(1.0, 0.76, 0.18)
const C_HEAVY := Color(1.0, 0.27, 0.13)   ## 적의 강한 공격, 내 강타
const C_SUCCESS := Color(0.2, 0.95, 0.55)
const C_TEXT := Color(0.96, 0.97, 1.0)
const C_TEXT_DIM := Color(0.72, 0.79, 0.88)
const C_PANEL := Color(0.04, 0.05, 0.10, 0.94)
const C_PANEL_SOFT := Color(0.04, 0.05, 0.10, 0.72)

const DISPLAY_FONT := "res://assets/fonts/BlackHanSans-Regular.ttf"
## 굵은 제목 글꼴을 쓰는 것들. 나머지는 읽기 쉬운 기본 글꼴
const DISPLAY: Array[String] = ["Title", "Big", "Combo", "Number", "Note", "HudText", "BarText", "PrimaryButton"]

## 이름: [글자 크기, 색, 외곽선 두께]
const LABELS := {
	"Title": [30, C_TEXT, 6], "Section": [19, C_ACCENT, 0], "Caption": [14, C_TEXT_DIM, 0],
	"HudText": [24, C_TEXT, 6], "BarText": [17, Color(0.05, 0.03, 0.06), 0], "Big": [54, C_TEXT, 12], "Combo": [40, C_WARN, 8],
	"Number": [46, C_TEXT, 10], "Note": [28, C_TEXT, 8],
}
const BARS := {"EnemyBar": Color(0.95, 0.2, 0.27), "ChipBar": Color(1.0, 0.93, 0.75), "HpBar": Color(0.2, 0.85, 0.45), "StaminaBar": Color(1.0, 0.7, 0.18)}


func _ready() -> void:
	# 창(root)에만 걸면 CanvasLayer 아래의 UI에는 닿지 않아서 기본 테마에 합친다
	ThemeDB.get_default_theme().merge_with(build())


static func build() -> Theme:
	var t := Theme.new()
	t.default_font_size = 16
	t.set_color("font_color", "Label", C_TEXT)
	for name: String in LABELS:
		t.set_type_variation(name, "Label")
		t.set_font_size("font_size", name, LABELS[name][0])
		t.set_color("font_color", name, LABELS[name][1])
		t.set_color("font_outline_color", name, Color(0, 0, 0, 0.85))
		t.set_constant("outline_size", name, LABELS[name][2])
	var font: Font = load(DISPLAY_FONT) if ResourceLoader.exists(DISPLAY_FONT) else null   # 새로 받은 저장소를 처음 가져오는 중에는 아직 없다
	for name: String in DISPLAY:
		if font:
			t.set_font("font", name, font)
	_button(t, "Button", Color(0.12, 0.16, 0.26, 0.95), Color(1, 1, 1, 0.22), 16)
	_button(t, "PrimaryButton", Color(0.0, 0.42, 0.55, 0.95), C_ACCENT, 20)
	_button(t, "DangerButton", Color(0.42, 0.06, 0.15, 0.95), C_DANGER, 16)
	_button(t, "OptionButton", Color(0.12, 0.16, 0.26, 0.95), Color(1, 1, 1, 0.22), 16)
	for base: String in ["LineEdit", "SpinBox"]:
		t.set_stylebox("normal", base, box(Color(0.02, 0.03, 0.06, 0.95), Color(1, 1, 1, 0.22), 6))
	t.set_stylebox("panel", "PanelContainer", box(C_PANEL, Color(C_ACCENT, 0.4), 18))
	t.set_type_variation("SoftPanel", "PanelContainer")
	t.set_stylebox("panel", "SoftPanel", box(C_PANEL_SOFT, Color(C_ACCENT, 0.25), 14))
	t.set_type_variation("Card", "PanelContainer")
	t.set_stylebox("panel", "Card", box(Color(0.10, 0.13, 0.22, 0.85), Color(1, 1, 1, 0.12), 10))
	for sep: String in ["VBoxContainer", "HBoxContainer"]:
		t.set_constant("separation", sep, 10)
	_bar(t, "ProgressBar", C_ACCENT)
	for name: String in BARS:
		t.set_type_variation(name, "ProgressBar")
		_bar(t, name, BARS[name])
	return t


static func box(bg: Color, border: Color, margin: float, radius: int = 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1 if border.a < 1.0 else 2)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	return s


static func _button(t: Theme, name: String, bg: Color, border: Color, font_size: int) -> void:
	if name.ends_with("Button") and name not in ["Button", "OptionButton"]:
		t.set_type_variation(name, "Button")
	t.set_font_size("font_size", name, font_size)
	t.set_color("font_color", name, C_TEXT)
	t.set_stylebox("normal", name, box(bg, border, 9))
	t.set_stylebox("hover", name, box(bg.lightened(0.15), C_TEXT, 9))
	t.set_stylebox("pressed", name, box(bg.darkened(0.25), C_ACCENT, 9))
	t.set_stylebox("disabled", name, box(Color(bg.darkened(0.4), 0.6), Color(1, 1, 1, 0.08), 9))
	var focus := box(Color.TRANSPARENT, C_WARN, 9)
	focus.draw_center = false
	t.set_stylebox("focus", name, focus)


static func _bar(t: Theme, name: String, color: Color) -> void:
	var back := _bar_box(Color(0.03, 0.02, 0.05, 0.85))
	back.border_color = Color(0.03, 0.02, 0.05, 0.85)
	back.set_border_width_all(4)
	back.set_expand_margin_all(4)
	var fill := _bar_box(color)
	fill.border_color = color.darkened(0.3)   # 아래쪽만 어둡게 해서 두께감을 준다
	fill.border_width_bottom = 6
	t.set_stylebox("background", name, back)
	t.set_stylebox("fill", name, fill)
	t.set_font_size("font_size", name, 13)
	t.set_constant("outline_size", name, 4)
	t.set_color("font_outline_color", name, Color(0, 0, 0, 0.8))


static func _bar_box(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.skew = Vector2(0.35, 0)
	s.anti_aliasing = true
	return s


# ── 화면을 코드로 만들 때 쓰는 짧은 함수 ──

static func label(text: String, variation: String = "", wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func button(text: String, on_press: Callable, variation: String = "") -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = variation
	b.pressed.connect(on_press)
	return b


static func row(children: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	for c: Control in children:
		h.add_child(c)
	return h
