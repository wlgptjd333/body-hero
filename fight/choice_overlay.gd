extends CanvasLayer
## 일시정지·승패·보스전 도움 고르기에 함께 쓰는 창. 화면을 가로지르는 띠 하나에 모두 담는다.
## 첫 번째 단추는 왼손, 두 번째 단추는 오른손 공격으로도 고를 수 있다(카메라 앞에서 마우스까지 가지 않도록).

const ARM_SEC := 1.0   ## 창이 뜨기 전에 날린 주먹으로 바로 골라지지 않게 기다리는 시간
const Stars := preload("res://menu/stars.gd")
const GLOVES := [
	preload("res://assets/textures/characters/player/left_glove.png"),
	preload("res://assets/textures/characters/player/right_glove.png"),
]
const GLOVE_AREAS := [Rect2(234, 180, 394, 651), Rect2(113, 180, 394, 589)]   ## 그림에서 여백을 뺀 부분

var _choices: Array[Callable] = []
var _armed_at := 0
var _by_hand := true
var _arming: Tween

@onready var _title: Label = $Center/Panel/Box/Title
@onready var _stars: HBoxContainer = $Center/Panel/Box/Stars
@onready var _stats: HBoxContainer = $Center/Panel/Box/Stats
@onready var _body: Label = $Center/Panel/Box/Body
@onready var _buttons: HBoxContainer = $Center/Panel/Box/Buttons
@onready var _hint: Label = $Center/Panel/Box/Hint


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()


## choices: [[글자, 함수], ...]
## result는 경기가 끝났을 때만: {"stars": 별 개수, "stats": [[이름, 값, 별 조건, 채웠는지], ...]}
func open(title: String, body: String, choices: Array, by_hand: bool = true, result: Dictionary = {}) -> void:
	if _arming:
		_arming.kill()
	_title.text = title
	_title.theme_type_variation = "Title" if result.is_empty() else "Logo"
	_title.modulate = UITheme.C_WARN if result.get("stars", 0) > 0 else Color.WHITE
	_body.text = body
	_body.visible = body != ""
	_hint.visible = by_hand
	_by_hand = by_hand
	_choices = []
	for box: HBoxContainer in [_stars, _stats, _buttons]:
		for old: Node in box.get_children():
			box.remove_child(old)
			old.queue_free()
	_show_stars(result.get("stars", 0))
	_stats.visible = result.has("stats")
	for s: Array in result.get("stats", []):
		_stats.add_child(_stat(s[0], s[1], s[2], s[3]))
	for i: int in choices.size():
		_choices.append(choices[i][1])
		# 보스전 도움처럼 어느 쪽도 정답이 아닌 선택은 둘 다 같은 모양으로 보여 준다
		var main := i == 0 or (by_hand and result.is_empty())
		var b := UITheme.button(choices[i][0], _press.bind(i), "PrimaryButton" if main else "", "")
		b.custom_minimum_size = Vector2(170, 52)
		if by_hand and i < 2:
			b.custom_minimum_size = Vector2(290, 72)
			var glove := AtlasTexture.new()
			glove.atlas = GLOVES[i]
			glove.region = GLOVE_AREAS[i]
			b.icon = glove
			b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
			b.add_theme_constant_override("icon_max_width", 50)
			b.add_theme_constant_override("h_separation", 14)
		_buttons.add_child(b)
	(_buttons.get_child(0) as Button).grab_focus.call_deferred()
	_armed_at = Time.get_ticks_msec() + int(ARM_SEC * 1000.0) if by_hand else 0
	if by_hand:   # 고를 수 있게 될 때까지 단추가 서서히 밝아진다
		_buttons.modulate.a = 0.35
		_arming = _buttons.create_tween().set_ignore_time_scale()
		_arming.tween_property(_buttons, "modulate:a", 1.0, ARM_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	else:
		_buttons.modulate.a = 1.0
	show()


func choose(i: int) -> void:
	if not visible or i >= _choices.size():
		return
	hide()
	Sfx.play("ui_ok")
	_choices[i].call()


## 단추를 눌렀다. 스페이스는 가드 키이기도 해서, 막으려던 손에 골라지지 않게 기다린다.
func _press(i: int) -> void:
	if Time.get_ticks_msec() >= _armed_at:
		choose(i)


## 멈춤 창은 Esc로도 닫는다. 첫 번째 단추가 '계속하기'다.
func _unhandled_input(event: InputEvent) -> void:
	if visible and not _by_hand and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		choose(0)


func attack(action: String) -> void:
	if visible and _by_hand and Time.get_ticks_msec() >= _armed_at and action != "squat":
		choose(0 if action.ends_with("_l") else 1)


## 받은 별이 하나씩 쿵쿵 박힌다.
func _show_stars(count: int) -> void:
	_stars.visible = count > 0
	for i: int in 3 if count > 0 else 0:
		var got := i < count
		var star := Stars.make(1 if got else 0, 34.0, 1)
		_stars.add_child(star)
		if got:
			star.modulate.a = 0.0
			star.pivot_offset = star.get_combined_minimum_size() / 2.0
			star.scale = Vector2.ONE * 2.6
			var t := star.create_tween().set_ignore_time_scale()
			t.tween_interval(0.25 + i * 0.22)
			t.tween_callback(Sfx.play.bind("star", [1.0, 1.26, 1.5][i]))
			t.tween_property(star, "modulate:a", 1.0, 0.06)
			t.parallel().tween_property(star, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _stat(name: String, value: String, goal: String, reached: bool) -> Control:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 150
	v.add_theme_constant_override("separation", 0)
	for part: Array in [[name, "Caption"], [value, "StatGood" if reached else "Stat"], [goal, "Caption"]]:
		var l := UITheme.label(part[0], part[1])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	return v
