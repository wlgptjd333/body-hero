extends GutTest
## 메뉴 창이 모두 오류 없이 열리고, 설정·상점 단추가 듣는지

const MENU := "res://menu/main_menu.tscn"


const PATH := "user://test_menus_save.cfg"

var _real_path := ""


func before_all() -> void:
	WebcamLink.auto_start = false
	_real_path = GameState._path


func before_each() -> void:
	GameState._path = PATH
	GameState.reset_all()


func after_all() -> void:
	GameState._path = _real_path
	GameState.load_from_disk()
	for end: String in ["", GameState.BACKUP]:
		DirAccess.remove_absolute(PATH + end)
	WebcamLink.auto_start = true


func _menu() -> Control:
	var m: Control = load(MENU).instantiate()
	add_child_autofree(m)
	await wait_physics_frames(2)
	return m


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
	assert_has(texts, "자정\n피자")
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
		assert_gt(p.find_children("*", "Label", true, false).size(), 8, p.TABS[i])


func test_webcam_settings_show_a_live_view_and_three_choices() -> void:
	var p: Control = load("res://menu/settings_panel.gd").new()
	add_child_autofree(p)
	await wait_physics_frames(2)
	var views := p.find_children("*", "Control", true, false).filter(func(c: Control) -> bool: return c.get_script() == load("res://webcam/pose_view.gd"))
	assert_eq(views.size(), 1)
	assert_eq(views[0]._label.text, WebcamLink.status_text())
	assert_has(_buttons(p), "다시 찾기")
	assert_eq(_buttons(p).count("고르기"), Settings.SENSITIVITIES.size() - 1)


func test_reset_needs_two_presses() -> void:
	var p: Control = load("res://menu/settings_panel.gd").new()
	add_child_autofree(p)
	p._tab = p.TABS.find("내 정보")
	p.refresh()
	assert_has(_buttons(p), "모두 지우기")
	p._confirm_reset = true
	p.refresh()
	assert_has(_buttons(p), "정말 지우기")


## 창마다 갈래를 모두 열어 보고, 단추가 창 밖으로 나가거나 스크롤해야 보이지 않는지
func test_tabs_fit_without_scrolling() -> void:
	GameState.growth.levels["hp"] = 3   # 되돌리기 단추까지 보이게
	for path: String in ["shop_panel", "how_to_play_panel", "records_panel", "settings_panel"]:
		var p: Control = load("res://menu/%s.gd" % path).new()
		add_child_autofree(p)
		for i: int in p.TABS.size():
			p._tab = i
			p.refresh()
			await wait_physics_frames(3)
			assert_lte(p._body.get_parent().size.y, p._scroll.size.y + 1.0, "%s %s 높이" % [path, p.TABS[i]])
			assert_lte(p._body.get_parent().size.x, p._scroll.size.x + 1.0, "%s %s 폭" % [path, p.TABS[i]])
	GameState.growth.levels["hp"] = 0


func test_default_glove_takes_the_bought_one_off() -> void:
	var shop := GameState.shop
	shop.owned["glove_blue"] = true
	shop.equip("glove", "glove_blue")
	var p: Control = load("res://menu/shop_panel.gd").new()
	add_child_autofree(p)
	p._tab = 2
	p.refresh()
	var first: Button = p.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "쓰기")[0]
	first.pressed.emit()
	assert_eq(shop.equipped["glove"], "")
	shop.reset()


func test_keyboard_focus_stays_after_buying() -> void:
	GameState.growth.sweat = 50
	var p: Control = load("res://menu/shop_panel.gd").new()
	add_child_autofree(p)
	p._buttons()[5].grab_focus()
	p._buttons()[5].pressed.emit()
	await wait_physics_frames(3)
	assert_eq(GameState.growth.levels["stamina"], 1)
	assert_eq(get_viewport().gui_get_focus_owner(), p._buttons()[5])
	GameState.growth.reset()


func test_every_demo_move_uses_known_poses() -> void:
	var F := load("res://menu/move_figure.gd")
	for m: String in F.MOVES:
		var f: Control = autofree(F.make(m))
		for i: int in 20:
			for j: Vector2 in f.joints(F.MOVES[m][-1][0] * i / 19.0):
				assert_true(Rect2(-40, -120, 120, 125).has_point(j), "%s %s" % [m, j])


## 오른쪽 위에 붙인 별이 그림 밖으로 밀려나 잘린 적이 있다
func test_stars_stay_inside_the_picture() -> void:
	GameState.stages.record_clear("stage_1", 41.0, 22, 12.0)
	var records: Control = load("res://menu/records_panel.gd").new()
	records._tab = 1
	for p: Control in [load("res://menu/stage_select.gd").new(), records]:
		add_child_autofree(p)
		await wait_physics_frames(3)
		var stars := p.find_children("*", "Control", true, false).filter(func(c: Control) -> bool: return c.get_script() == load("res://menu/stars.gd"))
		assert_eq(stars.size(), 1)
		assert_true(stars[0].get_parent().get_global_rect().encloses(stars[0].get_global_rect()))


func test_korean_lines_break_only_at_spaces() -> void:
	var plain := "카운터가 되어 피해가 두 배입니다"
	var text := UITheme.keep_words(plain)
	assert_eq(text.replace("\u2060", ""), plain)
	assert_gt(_broken_words(plain), 0, "이음표가 없으면 낱말이 끊긴다")
	assert_eq(_broken_words(text), 0)


## 띄어쓰기가 아닌 곳에서 시작하는 줄의 수
func _broken_words(text: String) -> int:
	var lines := TextParagraph.new()
	lines.width = 90.0
	lines.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	lines.add_string(text, ThemeDB.get_default_theme().default_font if ThemeDB.get_default_theme().default_font else ThemeDB.fallback_font, 16)
	var n := 0
	for i: int in range(1, lines.get_line_count()):
		if text[lines.get_line_range(i).x - 1] != " ":
			n += 1
	return n


## 한글 글꼴이 없는 컴퓨터에서 네모로 깨지지 않게, 게임에 든 글꼴만으로 그릴 수 있어야 한다
func test_shipped_fonts_draw_korean() -> void:
	for name: String in ["Label", "Caption", "Button", "Title", "HudText", "KeyText"]:
		var font := ThemeDB.get_default_theme().get_font("font", name)
		if not ThemeDB.get_default_theme().has_font("font", name):
			font = ThemeDB.get_default_theme().default_font
		assert_true(font is FontFile and font.has_char("힣".unicode_at(0)) and font.has_char("뻗".unicode_at(0)), name)


func test_first_screen_follows_reset() -> void:
	GameState.stages.record_clear("stage_3", 10.0, 30, 0.0)
	GameState.stages.set_last_played("stage_3")
	var m: Control = await _menu()
	m._open(m.PANELS["설정"])
	GameState.reset_all()
	m.get_node("PopupLayer").get_child(0).close()
	await wait_physics_frames(2)
	assert_eq(m.get_node("Hour").text, GameState.stages.config("stage_1").title)
	assert_eq(m.get_node("NextStars").get_child(0).got, 0)


func test_panels_can_be_used_with_the_keyboard_only() -> void:
	var m: Control = await _menu()
	for name: String in m.PANELS:
		m._open(m.PANELS[name])
		await wait_physics_frames(3)
		var p: Control = m.get_node("PopupLayer").get_child(0)
		var owner_: Control = get_viewport().gui_get_focus_owner()
		assert_true(owner_ != null and p.is_ancestor_of(owner_), name)
		p.close()
		await wait_physics_frames(2)


func test_closing_a_panel_returns_to_the_same_menu_item() -> void:
	var m: Control = await _menu()
	for name: String in m.PANELS:
		var item: Button = m._menu.get_children().filter(func(b: Button) -> bool: return b.text == name)[0]
		item.grab_focus()
		item.pressed.emit()
		await wait_physics_frames(3)
		m.get_node("PopupLayer").get_child(0).close()
		await wait_physics_frames(2)
		assert_eq(get_viewport().gui_get_focus_owner(), item, name)


func test_changing_the_goal_shows_at_once() -> void:
	var p: Control = load("res://menu/records_panel.gd").new()
	add_child_autofree(p)
	var box: SpinBox = p.find_children("*", "SpinBox", true, false)[0]
	box.value = 700
	var texts := p.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	assert_has(texts, "0 / 700 kcal")
	assert_eq(GameState.workout.custom_goal, 700.0)
