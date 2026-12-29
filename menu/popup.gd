extends Control
## 메뉴 위에 뜨는 창의 공통 틀: 어두운 배경, 제목, 닫기, 스크롤되는 내용.
## 내용은 _build(body)에서 만들고, 값이 바뀌면 refresh()로 다시 만든다.

signal closed

var _body := VBoxContainer.new()
var _head: HBoxContainer
var _scroll := ScrollContainer.new()


func _init(title: String = "", width: float = 640.0, height: float = 560.0) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(width, height)
	center.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	_head = UITheme.row([UITheme.label(title, "Title"), UITheme.button("닫기", close, "", "")])
	box.add_child(_head)
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_child(_body)
	_scroll.add_child(pad)


func _ready() -> void:
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func close() -> void:
	Sfx.play("ui_back")
	closed.emit()
	queue_free()


func refresh() -> void:
	var held := _buttons().find(get_viewport().gui_get_focus_owner()) if is_inside_tree() else -1
	for c: Node in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_build(_body)
	if held >= 0:   # 키보드로 고르던 자리를 잃지 않게
		var now := _buttons()
		if held < now.size():
			now[held].grab_focus.call_deferred()


func _buttons() -> Array:
	return _body.find_children("*", "BaseButton", true, false)


func _build(_box: VBoxContainer) -> void:
	pass


func section(text: String) -> void:
	_body.add_child(UITheme.label(text, "Section"))


## 위쪽의 갈래 단추. 고르면 on_pick(번호)를 부르고 다시 그린다.
func tabs(names: Array[String], current: int, on_pick: Callable) -> void:
	var row: Array = []
	for i: int in names.size():
		var b := UITheme.button(names[i], func() -> void:
			on_pick.call(i)
			refresh.call_deferred(), "ChosenButton" if i == current else "")
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		row.append(b)
	_body.add_child(UITheme.row(row))


## 그림이 위에 있는 세로 카드. 한 줄에 여러 개를 나란히 놓는다.
static func picture_card(picture: Control, picture_height: float, title: String, note: String, desc: String, control: Control = null, chosen: bool = false) -> Control:
	var v := VBoxContainer.new()
	picture.custom_minimum_size.y = picture_height
	v.add_child(picture)
	for part: Array in [[title, "HudText"], [note, "KeyText"], [desc, ""]]:
		if part[0] != "":
			var l := UITheme.label(part[0], part[1], true)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
	if control:
		var gap := Control.new()
		gap.size_flags_vertical = SIZE_EXPAND_FILL
		v.add_child(gap)
		v.add_child(control)
	var panel := PanelContainer.new()
	panel.theme_type_variation = "CardOn" if chosen else "Card"
	panel.custom_minimum_size.x = 10   # 글 길이와 상관없이 폭을 똑같이 나눈다
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.add_child(v)
	return panel


## 왼쪽에 이름, 오른쪽에 조작하는 것들
func line(name: String, controls: Array) -> void:
	_body.add_child(UITheme.row([UITheme.label(name)] + controls))


## 제목·설명과 오른쪽 단추가 있는 카드
func card(title: String, desc: String, controls: Array = []) -> void:
	var text := VBoxContainer.new()
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 2)
	text.add_child(UITheme.label(title))
	if desc != "":
		text.add_child(UITheme.label(desc, "Caption", true))
	var panel := PanelContainer.new()
	panel.theme_type_variation = "Card"
	panel.add_child(UITheme.row([text] + controls))
	_body.add_child(panel)


static func bar(value: float, max_value: float, width: float = 0.0, height: float = 12.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = maxf(max_value, 0.001)
	b.value = value
	b.show_percentage = false
	b.custom_minimum_size = Vector2(width, height)
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	return b


static func options(names: Array, selected: int, on_pick: Callable) -> OptionButton:
	var o := OptionButton.new()
	for n: String in names:
		o.add_item(n)
	o.select(selected)
	o.custom_minimum_size.x = 220
	o.item_selected.connect(on_pick)
	return o


static func number(value: float, low: float, high: float, step: float, unit: String, on_change: Callable) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = low
	s.max_value = high
	s.step = step
	s.suffix = unit
	s.value = value
	s.custom_minimum_size.x = 150
	s.value_changed.connect(on_change)
	return s
