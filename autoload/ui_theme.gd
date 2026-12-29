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
const C_PRIMARY := Color(0.86, 0.22, 0.10)   ## 가장 중요한 단추
const C_BUTTON := Color(0.15, 0.16, 0.24)
const C_PANEL := Color(0.045, 0.045, 0.08, 0.97)
const C_PANEL_SOFT := Color(0.03, 0.03, 0.06, 0.72)

const DISPLAY_FONT := "res://assets/fonts/BlackHanSans-Regular.ttf"
## 굵은 제목 글꼴을 쓰는 것들. 나머지는 읽기 쉬운 기본 글꼴
const DISPLAY: Array[String] = ["Logo", "Title", "Section", "Count", "Combo", "Number", "Note", "HudText", "KeyText", "Stat", "StatGood", "BarText", "PrimaryButton", "ChosenButton", "MenuItem"]

## 이름: [글자 크기, 색, 외곽선 두께]
const LABELS := {
	"Logo": [84, C_TEXT, 16], "Title": [30, C_TEXT, 6], "Section": [20, C_WARN, 0], "Caption": [14, C_TEXT_DIM, 3],
	"HudText": [24, C_TEXT, 6], "BarText": [18, C_TEXT, 4], "Count": [60, C_WARN, 12], "Combo": [40, C_WARN, 8],
	"Number": [46, C_TEXT, 10], "Note": [28, C_TEXT, 8], "KeyText": [17, C_WARN, 0], "Stat": [34, C_TEXT, 6], "StatGood": [34, C_WARN, 6],
	"Star": [64, C_WARN, 12], "StarOff": [64, Color(1, 1, 1, 0.14), 0],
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
	_button(t, "Button", C_BUTTON, 16)
	_button(t, "OptionButton", C_BUTTON, 16)
	_button(t, "PrimaryButton", C_PRIMARY, 22, 0.14)
	_button(t, "ChosenButton", C_WARN, 18)
	t.set_color("font_color", "ChosenButton", Color(0.1, 0.06, 0.02))
	for state: String in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(state, "ChosenButton", Color(0.1, 0.06, 0.02))
	_button(t, "DangerButton", Color(0.45, 0.07, 0.12), 16)
	_menu_item(t)
	_thumb(t, "Thumb", Color(1, 1, 1, 0.12))
	_thumb(t, "ThumbOn", C_WARN)
	for base: String in ["LineEdit", "SpinBox"]:
		t.set_stylebox("normal", base, box(Color(0.02, 0.03, 0.06), 6))
	t.set_stylebox("panel", "PanelContainer", box(C_PANEL, 20))
	t.set_type_variation("SoftPanel", "PanelContainer")
	t.set_stylebox("panel", "SoftPanel", box(C_PANEL_SOFT, 16))
	t.set_type_variation("Band", "PanelContainer")
	var band := box(Color(0.03, 0.02, 0.05, 0.82), 4, C_PRIMARY)
	band.border_width_top = 3
	band.border_width_bottom = 3
	band.set_corner_radius_all(0)
	t.set_stylebox("panel", "Band", band)
	t.set_type_variation("WideBand", "PanelContainer")
	var wide := band.duplicate() as StyleBoxFlat
	wide.bg_color.a = 0.92
	wide.content_margin_top = 22
	wide.content_margin_bottom = 22
	t.set_stylebox("panel", "WideBand", wide)
	t.set_type_variation("Card", "PanelContainer")
	t.set_stylebox("panel", "Card", box(Color(1, 1, 1, 0.055), 12))
	t.set_type_variation("CardOn", "PanelContainer")
	t.set_stylebox("panel", "CardOn", box(Color(C_WARN, 0.1), 12, C_WARN, 2))
	for sep: String in ["VBoxContainer", "HBoxContainer"]:
		t.set_constant("separation", sep, 10)
	_bar(t, "ProgressBar", C_ACCENT)
	for name: String in BARS:
		t.set_type_variation(name, "ProgressBar")
		_bar(t, name, BARS[name])
	return t


static func box(bg: Color, margin: float, border: Color = Color.TRANSPARENT, width: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(margin)
	return s


static func _button(t: Theme, name: String, bg: Color, font_size: int, skew: float = 0.0) -> void:
	if name in ["PrimaryButton", "DangerButton", "ChosenButton"]:
		t.set_type_variation(name, "Button")
	t.set_font_size("font_size", name, font_size)
	t.set_color("font_color", name, C_TEXT)
	t.set_color("font_disabled_color", name, Color(C_TEXT, 0.35))
	var focus := box(Color.TRANSPARENT, 9, C_WARN, 2)
	focus.draw_center = false
	for state: Array in [["normal", box(bg, 9)], ["hover", box(bg.lightened(0.14), 9)], ["pressed", box(bg.darkened(0.25), 9)],
			["disabled", box(Color(bg.darkened(0.3), 0.6), 9)], ["focus", focus]]:
		var s: StyleBoxFlat = state[1]
		s.skew = Vector2(skew, 0)
		if skew != 0.0:
			s.content_margin_left = 22
			s.content_margin_right = 22
		t.set_stylebox(state[0], name, s)


## 첫 화면의 메뉴: 상자 없이 글자만 있다가, 고르면 기울어진 띠가 깔린다.
static func _menu_item(t: Theme) -> void:
	t.set_type_variation("MenuItem", "Button")
	t.set_font_size("font_size", "MenuItem", 26)
	t.set_constant("outline_size", "MenuItem", 6)
	t.set_color("font_outline_color", "MenuItem", Color(0, 0, 0, 0.7))
	t.set_color("font_color", "MenuItem", C_TEXT)
	for state: String in ["font_hover_color", "font_focus_color", "font_hover_pressed_color", "font_pressed_color"]:
		t.set_color(state, "MenuItem", C_WARN)
	var on := box(Color(0, 0, 0, 0.55), 4)
	on.border_color = C_PRIMARY
	on.border_width_left = 7
	on.skew = Vector2(0.14, 0)
	var off := StyleBoxEmpty.new()
	off.set_content_margin_all(4)
	on.content_margin_left = 20
	off.content_margin_left = 20
	for state: String in ["normal", "disabled"]:
		t.set_stylebox(state, "MenuItem", off)
	for state: String in ["hover", "pressed", "focus"]:
		t.set_stylebox(state, "MenuItem", on)


## 그림이 들어가는 단추. 그림은 자식으로 넣고 테두리만 그 위에 그린다.
static func _thumb(t: Theme, name: String, border: Color) -> void:
	t.set_type_variation(name, "Panel")
	var s := box(Color.TRANSPARENT, 0, border, 4 if name == "ThumbOn" else 2)
	s.draw_center = false
	t.set_stylebox("panel", name, s)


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


## sound는 누를 때 나는 소리. 빈 글자면 내지 않는다.
static func button(text: String, on_press: Callable, variation: String = "", sound: String = "ui_ok") -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = variation
	if sound != "":
		b.pressed.connect(func() -> void: Sfx.play(sound))
	b.pressed.connect(on_press)
	b.focus_entered.connect(Sfx.ui_move.bind(false))
	b.mouse_entered.connect(Sfx.ui_move.bind(true))
	return b


static func row(children: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	for c: Control in children:
		h.add_child(c)
	return h
