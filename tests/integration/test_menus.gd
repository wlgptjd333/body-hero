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
		assert_gt(p._body.get_child_count(), 0, name)
		assert_gt(p.find_children("*", "Label", true, false).size(), 5, name)
		p.close()
		await wait_physics_frames(2)
		assert_eq(menu.get_node("PopupLayer").get_child_count(), 0, name)


func test_picking_an_opponent_shows_it_and_keeps_last_played() -> void:
	var p: Control = load("res://menu/stage_select.gd").new()
	add_child_autofree(p)
	var last: String = GameState.stages.last_played
	p._picked = "stage_4"
	p.refresh()
	var texts := p.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	assert_has(texts, "스테이지 4\n피자")
	assert_has(_buttons(p), "싸우기")
	assert_eq(GameState.stages.last_played, last, "고르기만 해서는 기록이 바뀌지 않는다")


func test_front_comes_back_after_closing_a_panel() -> void:
	var menu: Control = load(MENU).instantiate()
	add_child_autofree(menu)
	menu._open(menu.PANELS["설정"])
	assert_false(menu.get_node("Menu").visible)
	menu.get_node("PopupLayer").get_child(0).close()
	assert_true(menu.get_node("Menu").visible)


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
