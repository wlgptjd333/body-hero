extends "res://menu/popup.gd"
## 상대 고르기: 왼쪽에서 고르면 오른쪽에 크게 보여 준다.

const Stars := preload("res://menu/stars.gd")
const THUMB := Vector2(166, 146)
const PREVIEW := Vector2(620, 330)

var _picked := ""


func _init() -> void:
	super("상대 고르기", 1040, 600)


func _build(box: VBoxContainer) -> void:
	if _picked == "":
		_picked = GameState.stages.last_played
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for id: String in GameState.stages.IDS:
		grid.add_child(_thumb(id))
	var row := UITheme.row([grid, _detail()])
	row.add_theme_constant_override("separation", 22)
	box.add_child(row)


func _thumb(id: String) -> Control:
	var c: StageConfig = GameState.stages.config(id)
	var view := scene(c, THUMB, 0.92 if id == _picked else 0.68)
	var name := UITheme.label(c.monster, "HudText")
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	name.offset_top = -34
	view.add_child(name)
	var hour := UITheme.label(c.title, "KeyText")
	hour.position = Vector2(9, 5)
	view.add_child(hour)
	var frame := Panel.new()
	frame.theme_type_variation = "ThumbOn" if id == _picked else "Thumb"
	frame.set_anchors_preset(PRESET_FULL_RECT)
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	view.add_child(frame)
	var pick := Button.new()
	pick.flat = true
	pick.mouse_entered.connect(Sfx.ui_move.bind(true))
	pick.focus_entered.connect(Sfx.ui_move.bind(false))
	pick.set_anchors_preset(PRESET_FULL_RECT)
	pick.pressed.connect(func() -> void:
		_picked = id
		Sfx.play("ui_ok")
		refresh.call_deferred())
	view.add_child(pick)
	return view


func _detail() -> Control:
	var s := GameState.stages
	var c: StageConfig = s.config(_picked)
	var view := scene(c, PREVIEW, 1.0)
	var title := UITheme.label("%s\n%s" % [c.title, c.monster], "Title")
	title.position = Vector2(18, 12)
	view.add_child(title)
	var stars := Stars.make(int(s.stars.get(_picked, 0)), 17.0)
	stars.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 14)
	view.add_child(stars)

	var said := PanelContainer.new()   # 상대가 거는 말
	said.theme_type_variation = "Said"
	said.add_child(UITheme.label("“%s”" % c.line, "HudText"))
	said.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT, PRESET_MODE_MINSIZE, 14)
	said.grow_vertical = GROW_DIRECTION_BEGIN
	view.add_child(said)

	var desc := UITheme.label(c.description, "", true)
	desc.custom_minimum_size.y = 50
	var r := s.record(_picked)
	var best := "아직 이기지 못했습니다."
	if int(s.stars.get(_picked, 0)) > 0:
		best = "가장 빠른 기록 %s   최고 콤보 %d" % [s.time_text(r["best_time"]), r["best_combo"]]
	var levels: Array = [UITheme.label("맵기", "HudText")]
	for d: String in GameState.Balance.DIFFICULTY:
		var b := UITheme.button(GameState.Balance.DIFFICULTY[d]["label"], func() -> void:
			GameState.difficulty = d
			refresh.call_deferred(), "ChosenButton" if d == GameState.difficulty else "")
		b.custom_minimum_size.x = 84
		levels.append(b)
	var go := UITheme.button("싸우기", GameState.start_fight.bind(_picked), "PrimaryButton")
	go.custom_minimum_size = Vector2(190, 52)
	levels.append(go)
	go.ready.connect(go.grab_focus)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	for part: Control in [view, desc, UITheme.label(best, "Caption"), UITheme.row(levels)]:
		v.add_child(part)
	return v


## 배경 앞에 적이 서 있는 그림.
static func scene(c: StageConfig, area: Vector2, light: float) -> Control:
	var view := Control.new()
	view.custom_minimum_size = area
	view.clip_contents = true
	for part: Array in [[c.background, TextureRect.STRETCH_KEEP_ASPECT_COVERED, 0.6], [c.portrait(), TextureRect.STRETCH_KEEP_ASPECT_CENTERED, 1.0]]:
		var t := TextureRect.new()
		t.texture = part[0]
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = part[1]
		t.set_anchors_preset(PRESET_FULL_RECT)
		t.mouse_filter = MOUSE_FILTER_IGNORE
		var l: float = light * part[2]
		t.modulate = Color(l, l, l)
		view.add_child(t)
	return view
