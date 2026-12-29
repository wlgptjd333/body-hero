extends "res://menu/popup.gd"
## 하는 법. 왼쪽 그림이 고른 동작을 되풀이해 보여 준다.

const Figure := preload("res://menu/move_figure.gd")
const Stars := preload("res://menu/stars.gd")
const TABS: Array[String] = ["때리기와 피하기", "공격 읽기", "별과 스웨트", "웹캠 앞에 서기"]
const AREA := Vector2(430, 440)

var _tab := 0


func _init() -> void:
	super("하는 법", 1040, 600)


func _build(box: VBoxContainer) -> void:
	tabs(TABS, _tab, func(i: int) -> void:
		_tab = i
		_picked_row = 0)
	[_moves, _reading, _score, _camera][_tab].call(box)


func _moves(box: VBoxContainer) -> void:
	var s := Settings
	box.add_child(picker([
		{"title": "펀치", "side": "왼 %s    오른 %s" % [s.key_text("punch_left"), s.key_text("punch_right")], "desc": "앞으로 곧게 뻗습니다. 웹캠 앞에서 평소보다 빠르게 뻗으면 강타가 되어 40% 더 아픕니다."},
		{"title": "어퍼컷", "side": "왼 %s    오른 %s" % [s.key_text("upper_left"), s.key_text("upper_right")], "desc": "아래에서 위로 올려 칩니다. 피해가 두 배인 대신 기력도 두 배로 듭니다."},
		{"title": "가드", "side": "%s 누르고 있기" % s.key_text("guard"), "desc": "두 주먹을 얼굴 앞에 모읍니다. 피해가 크게 줄고, 막을 때마다 기력이 찹니다."},
		{"title": "스쿼트", "side": s.key_text("squat"), "desc": "앉아서 피합니다. 4초에 한 번은 체력도 10% 찹니다."},
	], func(i: int) -> Control: return Figure.make(["punch", "upper", "guard", "squat"][i]), AREA))


func _reading(box: VBoxContainer) -> void:
	box.add_child(picker([
		{"title": "노란 고리", "desc": "때리겠다는 신호입니다. 고리가 가운데 원에 닿는 순간 주먹이 옵니다."},
		{"title": "붉은 두 겹 고리", "desc": "강한 공격입니다. 가드로는 절반쯤만 막히니 앉아서 피하세요."},
		{"title": "닿기 직전에 가드", "desc": "완벽한 가드가 됩니다. 하나도 아프지 않고 상대가 비틀거립니다."},
		{"title": "고리가 떠 있을 때 어퍼컷", "desc": "카운터가 됩니다. 피해가 두 배이고 공격도 끊깁니다. 비틀거리는 상대에게도 통합니다."},
	], func(i: int) -> Control:
		return [Figure.make.bind("ready", 1.5), Figure.make.bind("squat", 1.05, 99.0, true), Figure.make.bind("late_guard", 1.35), Figure.make.bind("counter", 1.5, 0.96)][i].call(), AREA))


func _score(box: VBoxContainer) -> void:
	var stages := GameState.stages
	var b := GameState.Balance
	var left := _column("별: 이기면 하나, 조건마다 하나 더", [["이기기", Stars.make(1, 13.0, 1)], ["%d초 안에 이기기" % stages.STAR_TIME_SEC, Stars.make(1, 13.0, 1)],
		["%d콤보 넘기기" % stages.STAR_COMBO, Stars.make(1, 13.0, 1)], ["받은 피해 %d 아래로" % stages.STAR_DAMAGE, Stars.make(1, 13.0, 1)]])
	left.add_child(UITheme.label("한 상대에게 세 개까지 받습니다.", "Caption"))
	var right := _column("스웨트: 상점에서 쓰는 동전", [["움직이기", "1 kcal에 %d" % b.SWEAT_PER_KCAL],
		["이기기", " / ".join(b.DIFFICULTY.values().map(func(d: Dictionary) -> String: return "%s %d" % [d["label"], roundi(b.SWEAT_WIN * d["sweat"])]))],
		["새로 받은 별", "하나에 %d" % b.SWEAT_NEW_STAR], ["오늘의 도전", "하나에 %d" % b.SWEAT_DAILY], ["업적", "하나에 10~100"]])
	var row := UITheme.row([left, right])
	row.add_theme_constant_override("separation", 48)
	box.add_child(row)
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	box.add_child(gap)
	for t: Array in [["콤보", "%d초 안에 계속 맞히면 이어지고, %d콤보마다 공격력이 %d%%씩 오릅니다. 맞으면 끊깁니다." % [b.COMBO_KEEP_SEC, b.COMBO_STEP, roundi(b.COMBO_BONUS * 100.0)]],
			["기력", "주먹을 낼 때마다 줄고, 바닥나면 주먹이 약해집니다. 잠깐 쉬거나 가드로 막으면 다시 찹니다."]]:
		var name := UITheme.label(t[0], "HudText")
		name.size_flags_horizontal = SIZE_FILL
		name.custom_minimum_size.x = 76
		box.add_child(UITheme.row([name, UITheme.label(t[1], "", true)]))


func _column(title: String, lines: Array) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	var head := UITheme.label(title, "Section")
	v.add_child(UITheme.row([UITheme.coin(22), head]) if title.begins_with("스웨트") else head)
	for l: Array in lines:
		v.add_child(entry(l[0], l[1]))
	return v


func _camera(box: VBoxContainer) -> void:
	var view := Figure.make("ready")
	view.laptop = true
	var frame := PanelContainer.new()
	frame.theme_type_variation = "Paper"
	frame.custom_minimum_size = Vector2(560, 400)
	frame.add_child(view)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 22)
	for t: Array in [["1~2 m 떨어지기", "머리부터 골반까지 화면에 들어와야 합니다."],
			["화면 가운데에 서기", "첫 화면 오른쪽 아래에 내 뼈대가 보이고 '인식 중'이라고 나오면 준비가 끝났습니다."],
			["혼자 서기", "다른 사람이 화면에 들어오면 그 사람을 따라갈 수 있습니다."],
			["잘 안 될 때", "설정의 웹캠에서 카메라를 바꾸거나 '예민하게'를 골라 보세요. 키보드로도 모두 할 수 있습니다."]]:
		var part := VBoxContainer.new()
		part.add_theme_constant_override("separation", 3)
		part.add_child(UITheme.label(t[0], "HudText"))
		part.add_child(UITheme.label(t[1], "", true))
		text.add_child(part)
	var row := UITheme.row([frame, text])
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
