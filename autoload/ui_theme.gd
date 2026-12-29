extends Node
## 게임 전체의 UI 테마. 색과 글자 크기는 여기서만 정하고, 각 화면은
## theme_type_variation("Title", "PrimaryButton" 등)만 고른다.

const C_ACCENT := Color(0.45, 0.82, 0.74)   ## 웹캠, 완벽한 가드
const C_DANGER := Color(1.0, 0.2, 0.4)
const C_WARN := Color(1.0, 0.76, 0.18)
const C_HEAVY := Color(1.0, 0.27, 0.13)   ## 적의 강한 공격, 내 강타
const C_SUCCESS := Color(0.2, 0.95, 0.55)
const C_TEXT := Color(0.98, 0.94, 0.86)
const C_TEXT_DIM := Color(0.8, 0.71, 0.61)
const C_PRIMARY := Color(0.86, 0.22, 0.10)   ## 가장 중요한 단추
const C_BUTTON := Color(0.25, 0.17, 0.135)
const C_PANEL := Color(0.105, 0.068, 0.058, 0.985)
const C_PANEL_SOFT := Color(0.075, 0.045, 0.04, 0.8)
const C_PAPER := Color(0.85, 0.71, 0.5)   ## 그림이 놓이는 포장지
const C_INK := Color(0.09, 0.05, 0.04)

const SWEAT := "res://assets/textures/items/sweat.svg"   ## 재화 스웨트의 동전 그림
const BODY_FONT := "res://assets/fonts/Pretendard-Medium.otf"   ## 컴퓨터에 한글 글꼴이 없어도 읽히도록 함께 넣는다
const DISPLAY_FONT := "res://assets/fonts/BlackHanSans-Regular.ttf"
## 굵은 제목 글꼴을 쓰는 것들. 나머지는 읽기 쉬운 기본 글꼴
const DISPLAY: Array[String] = ["Logo", "Title", "Section", "Count", "Combo", "Number", "Note", "HudText", "KeyText", "Stat", "StatGood", "BarText", "PrimaryButton", "ChosenButton", "MenuItem", "Tab", "TabOn"]

## 이름: [글자 크기, 색, 외곽선 두께]
const LABELS := {
	"Logo": [84, C_TEXT, 16], "Title": [30, C_TEXT, 6], "Section": [20, C_TEXT, 0], "Caption": [14, C_TEXT_DIM, 3],
	"HudText": [24, C_TEXT, 6], "BarText": [18, C_TEXT, 4], "Count": [60, C_WARN, 12], "Combo": [40, C_WARN, 8],
	"Number": [46, C_TEXT, 10], "Note": [28, C_TEXT, 8], "KeyText": [17, C_WARN, 0], "Stat": [34, C_TEXT, 6], "StatGood": [34, C_WARN, 6],
}
const BARS := {"EnemyBar": Color(0.95, 0.2, 0.27), "ChipBar": Color(1.0, 0.93, 0.75), "HpBar": Color(0.45, 0.74, 0.3), "StaminaBar": Color(1.0, 0.7, 0.18)}


func _ready() -> void:
	# 창(root)에만 걸면 CanvasLayer 아래의 UI에는 닿지 않아서 기본 테마에 합친다
	var t := build()
	ThemeDB.get_default_theme().merge_with(t)
	ThemeDB.get_default_theme().default_font = t.default_font   # merge_with가 옮기지 않는다


static func build() -> Theme:
	var t := Theme.new()
	t.default_font = _font(BODY_FONT)
	t.default_font_size = 16
	t.set_color("font_color", "Label", C_TEXT)
	for name: String in LABELS:
		t.set_type_variation(name, "Label")
		t.set_font_size("font_size", name, LABELS[name][0])
		t.set_color("font_color", name, LABELS[name][1])
		t.set_color("font_outline_color", name, Color(0, 0, 0, 0.85))
		t.set_constant("outline_size", name, LABELS[name][2])
	var above := StyleBoxEmpty.new()   # 제목은 위의 내용보다 아래 내용에 가깝게
	above.content_margin_top = 7
	t.set_stylebox("normal", "Section", above)
	var font := _font(DISPLAY_FONT)
	for name: String in DISPLAY:
		if font:
			t.set_font("font", name, font)
	_button(t, "Button", C_BUTTON, 16)
	_button(t, "OptionButton", C_BUTTON, 16)
	_button(t, "PrimaryButton", C_PRIMARY, 22, 0.14)
	_button(t, "ChosenButton", C_WARN, 18)
	t.set_color("font_color", "ChosenButton", C_INK)
	for state: String in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(state, "ChosenButton", C_INK)
	_tabs(t)
	_button(t, "DangerButton", Color(0.45, 0.07, 0.12), 16)
	_menu_item(t)
	_thumb(t, "Thumb", C_INK)
	_thumb(t, "ThumbOn", C_WARN)
	for base: String in ["LineEdit", "SpinBox"]:
		t.set_stylebox("normal", base, box(Color(0.05, 0.03, 0.025), 6))
	t.set_stylebox("panel", "PanelContainer", box(C_PANEL, 20))
	t.set_type_variation("SoftPanel", "PanelContainer")
	t.set_stylebox("panel", "SoftPanel", box(C_PANEL_SOFT, 16))
	t.set_type_variation("Band", "PanelContainer")
	var band := box(Color(0.06, 0.035, 0.03, 0.82), 4, C_PRIMARY)
	band.border_width_top = 3
	band.border_width_bottom = 3
	t.set_stylebox("panel", "Band", band)
	t.set_type_variation("WideBand", "PanelContainer")
	var wide := band.duplicate() as StyleBoxFlat
	wide.bg_color.a = 0.92
	wide.content_margin_top = 22
	wide.content_margin_bottom = 22
	t.set_stylebox("panel", "WideBand", wide)
	t.set_type_variation("Said", "PanelContainer")
	var said := box(Color(C_INK, 0.88), 8)
	said.content_margin_left = 14
	said.content_margin_right = 14
	t.set_stylebox("panel", "Said", said)
	t.set_type_variation("Paper", "PanelContainer")
	t.set_stylebox("panel", "Paper", box(C_PAPER, 0, C_INK, 4))
	# 메뉴판의 한 줄. 상자 대신 아래 선으로만 나누고, 고른 줄만 바탕을 깐다
	for r: Array in [["Row", Color.TRANSPARENT], ["RowOn", Color(0.165, 0.108, 0.088)]]:
		t.set_type_variation(r[0], "PanelContainer")
		var s := box(r[1], 12, Color(C_TEXT_DIM, 0.22))
		s.border_width_bottom = 1
		s.content_margin_top = 10
		s.content_margin_bottom = 11
		t.set_stylebox("panel", r[0], s)
	for sep: String in ["VBoxContainer", "HBoxContainer"]:
		t.set_constant("separation", sep, 10)
	_slider(t)
	_bar(t, "ProgressBar", C_WARN)
	t.set_stylebox("background", "ProgressBar", _bar_box(Color(0.27, 0.19, 0.15)))   # 창 안의 얇은 막대는 빈 칸도 보이게
	(t.get_stylebox("fill", "ProgressBar") as StyleBoxFlat).border_width_bottom = 0
	for name: String in BARS:
		t.set_type_variation(name, "ProgressBar")
		_bar(t, name, BARS[name])
	return t


static func box(bg: Color, margin: float, border: Color = Color.TRANSPARENT, width: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_content_margin_all(margin)
	return s


static func _font(path: String) -> Font:
	return load(path) if ResourceLoader.exists(path) else null   # 새로 받은 저장소를 처음 가져오는 중에는 아직 없다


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


## 첫 화면의 메뉴: 상자 없이 글자만 있다가, 고르면 기울어진 겨자색 띠가 깔린다.
static func _menu_item(t: Theme) -> void:
	t.set_type_variation("MenuItem", "Button")
	t.set_font_size("font_size", "MenuItem", 26)
	t.set_color("font_color", "MenuItem", C_TEXT)
	for state: String in ["font_hover_color", "font_focus_color", "font_hover_pressed_color", "font_pressed_color"]:
		t.set_color(state, "MenuItem", C_INK)
	var on := box(C_WARN, 4)
	on.skew = Vector2(0.14, 0)
	var off := StyleBoxEmpty.new()
	off.set_content_margin_all(4)
	on.content_margin_left = 20
	off.content_margin_left = 20
	for state: String in ["normal", "disabled"]:
		t.set_stylebox(state, "MenuItem", off)
	for state: String in ["hover", "pressed", "focus"]:
		t.set_stylebox(state, "MenuItem", on)


## 창 위쪽의 갈래. 고른 것만 바탕이 있다.
static func _tabs(t: Theme) -> void:
	for name: String in ["Tab", "TabOn"]:
		t.set_type_variation(name, "Button")
		t.set_font_size("font_size", name, 20)
		var on := name == "TabOn"
		var plain := box(C_WARN if on else Color.TRANSPARENT, 7)
		plain.content_margin_left = 16
		plain.content_margin_right = 16
		plain.skew = Vector2(0.14, 0)
		var lit := plain.duplicate() as StyleBoxFlat
		if not on:
			lit.bg_color = C_BUTTON
		var focus := plain.duplicate() as StyleBoxFlat
		focus.draw_center = false
		focus.border_color = C_TEXT if on else C_WARN
		focus.set_border_width_all(2)
		for s: Array in [["normal", plain], ["hover", lit], ["pressed", lit], ["disabled", plain], ["focus", focus]]:
			t.set_stylebox(s[0], name, s[1])
		for state: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			t.set_color(state, name, C_INK if on else C_TEXT_DIM if state == "font_color" else C_TEXT)


## 그림이 들어가는 단추. 그림은 자식으로 넣고 테두리만 그 위에 그린다.
static func _thumb(t: Theme, name: String, border: Color) -> void:
	t.set_type_variation(name, "Panel")
	var s := box(Color.TRANSPARENT, 0, border, 4 if name == "ThumbOn" else 2)
	s.draw_center = false
	t.set_stylebox("panel", name, s)


static func _slider(t: Theme) -> void:
	for part: Array in [["slider", Color(0.27, 0.19, 0.15)], ["grabber_area", C_WARN], ["grabber_area_highlight", C_WARN]]:
		var s := _bar_box(part[1])
		s.content_margin_top = 5
		s.content_margin_bottom = 5
		t.set_stylebox(part[0], "HSlider", s)
	var knob := Image.create_empty(14, 30, false, Image.FORMAT_RGBA8)
	knob.fill(C_TEXT)
	for icon: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(icon, "HSlider", ImageTexture.create_from_image(knob))


static func _bar(t: Theme, name: String, color: Color) -> void:
	var back := _bar_box(Color(0.06, 0.035, 0.03, 0.85))
	back.border_color = Color(0.06, 0.035, 0.03, 0.85)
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
		l.text = keep_words(text)
	return l


## 한글은 아무 글자 사이에서나 줄이 바뀌어 "됩/니다"처럼 끊긴다. 낱말 안에 보이지 않는 이음표를 넣어 띄어쓰기에서만 바뀌게 한다.
static func keep_words(text: String) -> String:
	return " ".join(Array(text.split(" ")).map(func(w: String) -> String: return "\u2060".join(w.split(""))))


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


## 스웨트를 나타내는 동전과 숫자. 화면에는 이름 대신 늘 이 모양으로 보여 준다.
static func sweat(amount: int, variation: String = "KeyText", sign: String = "") -> HBoxContainer:
	var number := label("%s%d" % [sign, amount], variation)
	number.size_flags_horizontal = Control.SIZE_FILL
	number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var h := row([coin(LABELS[variation][0] * 1.15), number])
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h


static func coin(size: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(SWEAT)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.custom_minimum_size = Vector2.ONE * roundf(size)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## 값이 적힌 단추 앞에 동전을 붙인다.
static func with_coin(b: Button) -> Button:
	b.icon = load(SWEAT)
	b.add_theme_constant_override("icon_max_width", 22)
	b.add_theme_constant_override("h_separation", 7)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT   # 가운데로 두면 동전과 숫자가 떨어진다
	return b
