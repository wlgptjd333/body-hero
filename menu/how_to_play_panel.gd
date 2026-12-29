extends "res://menu/popup.gd"
## 게임 방법. 움직이는 그림으로 먼저 보여 주고 글은 짧게 쓴다.

const Figure := preload("res://menu/move_figure.gd")
const TABS: Array[String] = ["동작", "막기와 반격", "점수", "웹캠 준비"]
const PICTURE := 200.0

var _tab := 0


func _init() -> void:
	super("게임 방법", 1040, 600)


func _build(box: VBoxContainer) -> void:
	tabs(TABS, _tab, func(i: int) -> void: _tab = i)
	[_moves, _defence, _score, _camera][_tab].call(box)


func _moves(box: VBoxContainer) -> void:
	var s := Settings
	box.add_child(UITheme.row([
		picture_card(Figure.make("punch"), PICTURE, "펀치", "왼 %s    오른 %s" % [s.key_text("punch_left"), s.key_text("punch_right")], "앞으로 곧게 뻗습니다. 빠르고 스태미너를 적게 씁니다."),
		picture_card(Figure.make("upper"), PICTURE, "어퍼컷", "왼 %s    오른 %s" % [s.key_text("upper_left"), s.key_text("upper_right")], "아래에서 위로 올립니다. 세지만 스태미너를 두 배로 씁니다."),
		picture_card(Figure.make("guard"), PICTURE, "가드", "%s 누르고 있기" % s.key_text("guard"), "두 주먹을 얼굴 앞에 모읍니다. 덜 아프고 스태미너를 얻습니다."),
		picture_card(Figure.make("squat"), PICTURE, "스쿼트", s.key_text("squat"), "앉아서 피합니다. 4초에 한 번 체력도 10% 찹니다."),
	]))
	card("세게 치면 더 아프게", "웹캠은 손이 움직인 빠르기를 잽니다. 평소보다 빠르게 치면 '강타'가 되어 피해가 40% 늘어납니다. 키보드는 늘 보통입니다.")


func _defence(box: VBoxContainer) -> void:
	box.add_child(UITheme.row([
		picture_card(Figure.make("ready", 1.5), PICTURE, "고리를 보세요", "", "고리가 가운데 원에 닿는 순간 맞습니다. 그 전에 막거나 앉으세요."),
		picture_card(Figure.make("squat", 1.05, 99.0, true), PICTURE, "붉은 두 겹 고리", "", "강한 공격입니다. 가드로는 절반쯤만 막히니 앉아서 피하세요."),
		picture_card(Figure.make("late_guard", 1.35), PICTURE, "완벽한 가드", "", "맞기 직전에 가드를 올리면 피해가 없고 적이 비틀거립니다."),
		picture_card(Figure.make("counter", 1.5, 0.96), PICTURE, "카운터 어퍼컷", "", "고리가 떠 있거나 적이 비틀거릴 때 맞히면 피해 2배, 공격도 끊깁니다."),
	]))
	card("적마다 버릇이 다릅니다", "이어 때리기, 속임수, 한 번으로 안 끊기는 공격이 있습니다. 상대 고르기 화면에 힌트가 있습니다.")


func _score(box: VBoxContainer) -> void:
	var stars: Array = []
	for t: Array in [["★", "이기기"], ["★★", "이기기 + 조건 1개"], ["★★★", "이기기 + 조건 2개"]]:
		stars.append(_big(t[0], t[1], "Star"))
	box.add_child(UITheme.row(stars))
	box.add_child(UITheme.label("조건은 45초 안에 이기기, 20콤보, 받은 피해 30 이하입니다. 셋 중 둘이면 별 3개입니다.", "", true))
	card("콤보", "4초 안에 계속 맞히면 이어지고 10콤보마다 공격력이 8% 오릅니다. 맞으면 끊깁니다.")
	card("스태미너", "바닥나면 주먹이 약해집니다. 잠깐 쉬거나 가드로 막아서 채우세요.")
	card("스웨트", "이길 때마다 1개. 상점에서 능력치를 올리거나 물건을 삽니다.")


func _big(text: String, desc: String, style: String) -> Control:
	var big := UITheme.label(text, style)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return picture_card(big, 90.0, "", desc, "")


func _camera(box: VBoxContainer) -> void:
	var view := Figure.make("ready")
	view.laptop = true
	view.custom_minimum_size = Vector2(520, 330)
	var frame := PanelContainer.new()
	frame.theme_type_variation = "Card"
	frame.add_child(view)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	for t: Array in [["1~2 m 떨어져 서세요", "머리부터 골반까지 화면에 들어와야 합니다."],
			["몸을 화면 가운데에", "첫 화면 오른쪽 아래에 뼈대가 보이고 '인식 중'이 뜨면 준비가 끝난 것입니다."],
			["혼자 서세요", "다른 사람은 화면 밖에 있는 편이 좋습니다."],
			["카메라가 안 잡히면", "설정에서 '다시 찾기'를 누르고 다른 카메라를 고르세요."]]:
		var part := VBoxContainer.new()
		part.add_theme_constant_override("separation", 3)
		part.add_child(UITheme.label(t[0], "HudText"))
		part.add_child(UITheme.label(t[1], "", true))
		text.add_child(part)
	text.add_theme_constant_override("separation", 20)
	var row := UITheme.row([frame, text])
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
