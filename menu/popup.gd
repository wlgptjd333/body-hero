extends Control
## 메뉴 위에 뜨는 창의 공통 틀: 어두운 배경, 제목, 닫기, 스크롤되는 내용.
## 내용은 _build(body)에서 만들고, 값이 바뀌면 refresh()로 다시 만든다.

signal closed

const Leader := preload("res://menu/leader.gd")

var _body := VBoxContainer.new()
var _head: HBoxContainer
var _picked_row := 0   ## picker에서 처음 고를 줄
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
	_focus_first.call_deferred()


## 마우스 없이도 쓸 수 있게 처음 단추를 잡아 둔다. 창이 스스로 잡은 것이 있으면 그대로 둔다.
func _focus_first() -> void:
	var now := get_viewport().gui_get_focus_owner()
	if now != null and is_ancestor_of(now):
		return
	for b: BaseButton in _buttons():
		if b.focus_mode == FOCUS_ALL and not b.disabled:
			b.grab_focus()
			return
	(_head.get_child(1) as Control).grab_focus()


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


## 위쪽의 갈래. 고르면 on_pick(번호)를 부르고 다시 그린다.
func tabs(names: Array[String], current: int, on_pick: Callable) -> void:
	var row: Array = []
	for i: int in names.size():
		row.append(UITheme.button(names[i], func() -> void:
			on_pick.call(i)
			refresh.call_deferred(), "TabOn" if i == current else "Tab"))
	var h := UITheme.row(row)
	h.add_theme_constant_override("separation", 4)
	_body.add_child(h)


## 왼쪽의 큰 그림과 오른쪽의 목록. 줄에 마우스나 포커스가 닿으면 그림이 바뀐다.
## items: [{"title", "side"(오른쪽 값), "desc", "control"(단추)}, ...]. picture(번호)가 그림을 만든다.
func picker(items: Array, picture: Callable, area: Vector2) -> Control:
	var frame := PanelContainer.new()
	frame.theme_type_variation = "Paper"
	frame.custom_minimum_size = area
	frame.size_flags_vertical = SIZE_SHRINK_BEGIN
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 0)
	var select := func(i: int) -> void:
		if frame.get_child_count() > 0 and i == _picked_row:
			return
		_picked_row = i
		for old: Node in frame.get_children():
			frame.remove_child(old)
			old.queue_free()
		frame.add_child(picture.call(i))
		for j: int in list.get_child_count():
			list.get_child(j).theme_type_variation = "RowOn" if j == i else "Row"
	for i: int in items.size():
		list.add_child(_row(items[i], select.bind(i)))
	select.call(clampi(_picked_row, 0, items.size() - 1))
	var h := UITheme.row([frame, list])
	h.add_theme_constant_override("separation", 22)
	return h


func _row(item: Dictionary, on_pick: Callable) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = "Row"
	panel.custom_minimum_size.y = 84 if item.get("desc", "") != "" else 68
	var pick := Button.new()   # 줄 전체가 눌리게 맨 뒤에 깐다
	pick.flat = true
	pick.mouse_entered.connect(on_pick)
	pick.focus_entered.connect(on_pick)
	pick.focus_entered.connect(Sfx.ui_move.bind(false))
	panel.add_child(pick)
	var control: Control = item.get("control")
	var text := VBoxContainer.new()
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.size_flags_vertical = SIZE_SHRINK_CENTER
	text.mouse_filter = MOUSE_FILTER_IGNORE
	text.add_theme_constant_override("separation", 2)
	text.add_child(entry(item["title"], item.get("side", ""), control != null))
	if item.get("desc", "") != "":
		text.add_child(UITheme.label(item["desc"], "", true))
	var h := UITheme.row([text])
	h.mouse_filter = MOUSE_FILTER_IGNORE
	if control:
		pick.focus_mode = FOCUS_NONE   # 단추가 있는 줄은 단추만 고를 수 있으면 된다
		control.focus_entered.connect(on_pick)
		control.mouse_entered.connect(on_pick)
		h.add_child(control)
	panel.add_child(h)
	return panel


## 메뉴판의 한 줄: 이름 ······ 값
static func entry(title: String, value: Variant, dots: bool = true) -> HBoxContainer:
	var name := UITheme.label(title, "HudText")
	name.size_flags_horizontal = SIZE_FILL
	var h := UITheme.row([name, Leader.new()] if dots else [name])
	h.mouse_filter = MOUSE_FILTER_IGNORE
	if value is Control:
		h.add_child(value)
	elif value != "":
		var v := UITheme.label(value, "KeyText")
		v.size_flags_horizontal = SIZE_FILL if dots else SIZE_EXPAND_FILL
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(v)
	return h


## 이름과 짧은 설명, 오른쪽에 조작하는 것들
func line(name: String, controls: Array, desc: String = "", into: Control = _body) -> void:
	var text := VBoxContainer.new()
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.size_flags_vertical = SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", 1)
	text.add_child(UITheme.label(name, "HudText"))
	if desc != "":
		text.add_child(UITheme.label(desc, "Caption", true))
	for c: Control in controls:
		c.size_flags_vertical = SIZE_SHRINK_CENTER
	var row := PanelContainer.new()
	row.theme_type_variation = "Row"
	row.add_child(UITheme.row([text] + controls))
	into.add_child(row)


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
