extends "res://menu/popup.gd"
## 스테이지와 난이도 고르기.


func _init() -> void:
	super("스테이지 선택", 960, 636)


func _build(box: VBoxContainer) -> void:
	var levels: Array = []
	for d: String in GameState.Balance.DIFFICULTY:
		var b := UITheme.button(GameState.Balance.DIFFICULTY[d]["label"], func() -> void:
			GameState.difficulty = d
			refresh.call_deferred(), "PrimaryButton" if d == GameState.difficulty else "")
		b.custom_minimum_size.x = 110
		levels.append(b)
	line("난이도", levels)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)
	for id: String in GameState.stages.IDS:
		grid.add_child(_stage(id))


func _stage(id: String) -> Control:
	var c: StageConfig = GameState.stages.config(id)
	var pic := TextureRect.new()
	pic.texture = c.portrait()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(240, 72)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.add_child(pic)
	v.add_child(UITheme.label("%s  %s" % [c.title, c.monster]))
	var desc := UITheme.label(c.description, "Caption", true)
	desc.custom_minimum_size.y = 40
	desc.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(desc)
	var go := UITheme.button("시작", GameState.start_fight.bind(id), "PrimaryButton" if id == GameState.stages.last_played else "")
	var stars := UITheme.label(GameState.stages.star_text(int(GameState.stages.stars.get(id, 0))))
	stars.modulate = UITheme.C_WARN
	v.add_child(UITheme.row([stars, go]))
	var panel := PanelContainer.new()
	panel.theme_type_variation = "Card"
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.add_child(v)
	return panel
