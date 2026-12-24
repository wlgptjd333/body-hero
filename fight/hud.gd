extends CanvasLayer
## 경기 중 화면 표시: 체력, 스태미너, 콤보, 시간, 공격 경고, 가운데 큰 글자.

signal pause_pressed

@onready var _enemy_bar: ProgressBar = $EnemyBar
@onready var _enemy_name: Label = $EnemyName
@onready var _hp_bar: ProgressBar = $Bars/Hp
@onready var _stamina_bar: ProgressBar = $Bars/Stamina
@onready var _time: Label = $Time
@onready var _combo: Label = $Combo
@onready var _warning: Label = $Warning
@onready var _center: Label = $Center
@onready var _hint: Label = $Hint


func _ready() -> void:
	$Pause.pressed.connect(func() -> void: pause_pressed.emit())
	hide_warning()
	center("")


func set_enemy(name: String, hp: float, max_hp: float) -> void:
	_enemy_name.text = name
	_fill(_enemy_bar, hp, max_hp)


func set_player(rules: RefCounted) -> void:
	_fill(_hp_bar, rules.hp, rules.max_hp)
	_fill(_stamina_bar, rules.stamina, rules.max_stamina)
	$Bars/HpText.text = "체력 %d / %d" % [ceili(rules.hp), roundi(rules.max_hp)]
	$Bars/StaminaText.text = "스태미너 %d" % int(rules.stamina)


func set_combo(n: int) -> void:
	_combo.text = "%d 콤보" % n if n >= 2 else ""


func set_time(sec: float, note: String = "") -> void:
	_time.text = "%d:%04.1f%s" % [int(sec / 60.0), fmod(sec, 60.0), note]


## 적의 공격 예고. 닿을 때까지 커진다.
func warn(pos: Vector2, sec: float, special: bool) -> void:
	_warning.text = "!!" if special else "!"
	_warning.position = pos - _warning.size / 2.0
	_warning.pivot_offset = _warning.size / 2.0
	_warning.scale = Vector2.ONE * 0.6
	_warning.visible = true
	var t := _warning.create_tween()
	t.tween_property(_warning, "scale", Vector2.ONE * (1.7 if special else 1.35), sec)


func hide_warning() -> void:
	_warning.visible = false


func center(text: String, hint: String = "") -> void:
	_center.text = text
	_hint.text = hint


func _fill(bar: ProgressBar, v: float, max_v: float) -> void:
	bar.max_value = max_v
	bar.value = v
