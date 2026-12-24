extends CanvasLayer
## 일시정지·승리·패배·버프 선택에 함께 쓰는 창.
## 첫 번째 단추는 왼손, 두 번째 단추는 오른손 공격으로도 고를 수 있다(카메라 앞에서 마우스까지 가지 않도록).

const ARM_SEC := 1.0   ## 창이 뜨기 전에 날린 주먹으로 바로 골라지지 않게 기다리는 시간

var _choices: Array[Callable] = []
var _armed_at := 0
var _by_hand := true

@onready var _title: Label = $Center/Panel/Box/Title
@onready var _body: Label = $Center/Panel/Box/Body
@onready var _buttons: HBoxContainer = $Center/Panel/Box/Buttons


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()


## choices: [[글자, 함수], ...]
func open(title: String, body: String, choices: Array, by_hand: bool = true) -> void:
	_title.text = title
	_body.text = body
	_body.visible = body != ""
	_by_hand = by_hand
	_choices = []
	for old: Node in _buttons.get_children():
		_buttons.remove_child(old)
		old.queue_free()
	for i: int in choices.size():
		_choices.append(choices[i][1])
		var text: String = choices[i][0]
		if by_hand and i < 2:
			text = ("왼손 공격\n" if i == 0 else "오른손 공격\n") + text
		var b := UITheme.button(text, choose.bind(i), "PrimaryButton" if i == 0 else "")
		b.custom_minimum_size = Vector2(170, 0)
		_buttons.add_child(b)
	(_buttons.get_child(0) as Button).grab_focus.call_deferred()
	_armed_at = Time.get_ticks_msec() + int(ARM_SEC * 1000.0)
	show()


func choose(i: int) -> void:
	if not visible or i >= _choices.size():
		return
	hide()
	_choices[i].call()


func attack(action: String) -> void:
	if visible and _by_hand and Time.get_ticks_msec() >= _armed_at and action != "squat":
		choose(0 if action.ends_with("_l") else 1)
