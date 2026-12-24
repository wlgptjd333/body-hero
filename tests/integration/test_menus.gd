extends GutTest
## 메뉴 창이 모두 오류 없이 열리고, 설정·상점 단추가 듣는지

const MENU := "res://menu/main_menu.tscn"


func before_all() -> void:
	WebcamLink.auto_start = false


func after_all() -> void:
	WebcamLink.auto_start = true


func _buttons(n: Node) -> Array:
	return n.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text)


func test_every_panel_opens_and_closes() -> void:
	var menu: Control = load(MENU).instantiate()
	add_child_autofree(menu)
	for name: String in menu.PANELS:
		menu._open(menu.PANELS[name])
		await wait_physics_frames(2)
		var p: Control = menu.get_node("PopupLayer").get_child(0)
		assert_gt(p._body.get_child_count(), 1, name)
		p.close()
		await wait_physics_frames(2)
		assert_eq(menu.get_node("PopupLayer").get_child_count(), 0, name)


func test_record_tabs() -> void:
	var p: Control = load("res://menu/records_panel.gd").new()
	add_child_autofree(p)
	for i: int in p.TABS.size():
		p._tab = i
		p.refresh()
		await wait_physics_frames(2)
		assert_gt(p._body.get_child_count(), 3, p.TABS[i])


func test_settings_shows_only_what_is_needed() -> void:
	var p: Control = load("res://menu/settings_panel.gd").new()
	add_child_autofree(p)
	var sections := p.find_children("*", "Label", true, false) \
		.filter(func(l: Label) -> bool: return l.theme_type_variation == "Section").map(func(l: Label) -> String: return l.text)
	assert_eq(sections, ["웹캠", "화면", "소리", "내 몸 정보 (칼로리 계산용)", "키보드", "초기화"])
	assert_has(_buttons(p), "다시 찾기")


func test_reset_needs_two_presses() -> void:
	var p: Control = load("res://menu/settings_panel.gd").new()
	add_child_autofree(p)
	p._confirm_reset = false
	p.refresh()
	assert_has(_buttons(p), "모두 지우기")
	p._confirm_reset = true
	p.refresh()
	assert_has(_buttons(p), "정말 지우기")
