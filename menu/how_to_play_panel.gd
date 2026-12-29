extends "res://menu/popup.gd"
## 게임 방법. 왼쪽 그림이 고른 동작을 되풀이해 보여 준다.

const Figure := preload("res://menu/move_figure.gd")
const Stars := preload("res://menu/stars.gd")
const TABS: Array[String] = ["동작", "막기와 반격", "점수", "웹캠 준비"]
const AREA := Vector2(430, 424)

var _tab := 0


func _init() -> void:
	super("게임 방법", 1040, 600)


func _build(box: VBoxContainer) -> void:
	tabs(TABS, _tab, func(i: int) -> void:
		_tab = i
		_picked_row = 0)
	[_moves, _defence, _score, _camera][_tab].call(box)


func _moves(box: VBoxContainer) -> void:
	var s := Settings
	box.add_child(picker([
		{"title": "펀치", "side": "왼 %s    오른 %s" % [s.key_text("punch_left"), s.key_text("punch_right")], "desc": "앞으로 곧게 뻗습니다. 웹캠은 손의 빠르기를 재서, 평소보다 빠르면 피해가 40% 늘어납니다."},
		{"title": "어퍼컷", "side": "왼 %s    오른 %s" % [s.key_text("upper_left"), s.key_text("upper_right")], "desc": "아래에서 위로 올립니다. 세지만 스태미너를 두 배로 씁니다."},
		{"title": "가드", "side": "%s 누르고 있기" % s.key_text("guard"), "desc": "두 주먹을 얼굴 앞에 모읍니다. 덜 아프고 스태미너를 얻습니다."},
		{"title": "스쿼트", "side": s.key_text("squat"), "desc": "앉아서 피합니다. 4초에 한 번 체력도 10% 찹니다."},
	], func(i: int) -> Control: return Figure.make(["punch", "upper", "guard", "squat"][i]), AREA))


func _defence(box: VBoxContainer) -> void:
	box.add_child(picker([
		{"title": "고리가 좁혀지면", "desc": "가운데 원에 닿는 순간 맞습니다. 그 전에 막거나 앉으세요."},
		{"title": "붉은 두 겹 고리는", "desc": "강한 공격입니다. 가드로는 절반쯤만 막히니 앉아서 피하세요."},
		{"title": "닿기 직전에 가드", "desc": "완벽한 가드가 되어 피해가 없고 적이 비틀거립니다."},
		{"title": "고리가 떠 있을 때 어퍼컷", "desc": "카운터가 되어 피해가 2배이고 공격도 끊깁니다. 적이 비틀거릴 때도 됩니다."},
	], func(i: int) -> Control:
		return [Figure.make.bind("ready", 1.5), Figure.make.bind("squat", 1.05, 99.0, true), Figure.make.bind("late_guard", 1.35), Figure.make.bind("counter", 1.5, 0.96)][i].call(), AREA))
	box.add_child(UITheme.label("이어 때리거나 속이는 적도 있습니다. 상대 고르기 화면에 힌트가 있습니다.", "Caption"))


func _score(box: VBoxContainer) -> void:
	var top := Control.new()
	top.custom_minimum_size.y = 6
	box.add_child(top)
	section("하나마다 별 하나, 세 개까지 받습니다")
	for t: String in ["이기기", "45초 안에 이기기", "20콤보 넘기기", "받은 피해 30 이하"]:
		box.add_child(entry(t, Stars.make(1, 13.0, 1)))
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	box.add_child(gap)
	for t: Array in [["콤보", "4초 안에 계속 맞히면 이어지고 10콤보마다 공격력이 8% 오릅니다. 맞으면 끊깁니다."],
			["스태미너", "바닥나면 주먹이 약해집니다. 잠깐 쉬거나 가드로 막아서 채우세요."],
			["스웨트", "이길 때마다 1개. 상점에서 능력치를 올리거나 물건을 삽니다."]]:
		var name := UITheme.label(t[0], "HudText")
		name.size_flags_horizontal = SIZE_FILL
		name.custom_minimum_size.x = 130
		box.add_child(UITheme.row([name, UITheme.label(t[1], "", true)]))


func _camera(box: VBoxContainer) -> void:
	var view := Figure.make("ready")
	view.laptop = true
	var frame := PanelContainer.new()
	frame.theme_type_variation = "Paper"
	frame.custom_minimum_size = Vector2(560, 400)
	frame.add_child(view)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 20)
	for t: Array in [["1~2 m 떨어져 서세요", "머리부터 골반까지 화면에 들어와야 합니다."],
			["몸을 화면 가운데에", "첫 화면 오른쪽 아래에 뼈대가 보이고 '인식 중'이 뜨면 준비가 끝난 것입니다."],
			["혼자 서세요", "다른 사람은 화면 밖에 있는 편이 좋습니다."],
			["카메라가 안 잡히면", "설정에서 '다시 찾기'를 누르고 다른 카메라를 고르세요."]]:
		var part := VBoxContainer.new()
		part.add_theme_constant_override("separation", 3)
		part.add_child(UITheme.label(t[0], "HudText"))
		part.add_child(UITheme.label(t[1], "", true))
		text.add_child(part)
	var row := UITheme.row([frame, text])
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
