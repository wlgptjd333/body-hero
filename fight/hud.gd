extends CanvasLayer
## 경기 중 화면 표시: 체력, 기력, 콤보, 시간, 공격 경고, 가운데 큰 글자.

signal pause_pressed

const B := preload("res://state/balance.gd")
const LOW_HP := 0.3

@onready var _enemy_bar: ProgressBar = $EnemyBar
@onready var _enemy_name: Label = $EnemyName
@onready var _hp_bar: ProgressBar = $Bars/Hp
@onready var _stamina_bar: ProgressBar = $Bars/Stamina
@onready var _time: Label = $Time
@onready var _combo: Label = $Combo
@onready var _center: Label = $Band/Row/Center
@onready var _hint: Label = $Band/Row/Hint

var _chip: ProgressBar          ## 적 체력 바 뒤에서 늦게 따라 줄어드는 바
var _chip_tween: Tween
var _danger := TextureRect.new()   ## 체력이 적을 때 붉어지는 가장자리
var _low := 0.0
var _combo_tween: Tween


func _ready() -> void:
	$Pause.pressed.connect(func() -> void: pause_pressed.emit())
	_chip = _enemy_bar.duplicate()
	_chip.theme_type_variation = "ChipBar"
	add_child(_chip)
	move_child(_chip, _enemy_bar.get_index())
	_enemy_bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(UITheme.C_DANGER, 0.0), Color(UITheme.C_DANGER, 0.75)])
	g.offsets = PackedFloat32Array([0.62, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 1.0)
	_danger.texture = tex
	_danger.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_danger.set_anchors_preset(Control.PRESET_FULL_RECT)
	_danger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_danger.modulate.a = 0.0
	add_child(_danger)
	move_child(_danger, 0)
	center("")


func _process(_delta: float) -> void:
	_danger.modulate.a = _low * (0.7 + 0.3 * sin(Time.get_ticks_msec() * 0.007))


func set_enemy(name: String, hp: float, max_hp: float) -> void:
	_enemy_name.text = name
	_fill(_enemy_bar, hp, max_hp)
	_chip.max_value = max_hp
	if _chip_tween:
		_chip_tween.kill()
	if hp >= _chip.value:
		_chip.value = hp
		return
	_chip_tween = create_tween()
	_chip_tween.tween_interval(0.25)
	_chip_tween.tween_property(_chip, "value", hp, 0.35).set_trans(Tween.TRANS_QUAD)


func set_player(rules: RefCounted) -> void:
	_fill(_hp_bar, rules.hp, rules.max_hp)
	_low = clampf((LOW_HP - rules.hp / rules.max_hp) / LOW_HP, 0.0, 1.0) if rules.hp > 0.0 else 0.0
	_fill(_stamina_bar, rules.stamina, rules.max_stamina)
	$Bars/HpText.text = "체력 %d / %d" % [ceili(rules.hp), roundi(rules.max_hp)]
	$Bars/StaminaText.text = "기력 %d" % int(rules.stamina)


func set_combo(n: int) -> void:
	_combo.text = "%d 콤보" % n if n >= 2 else ""
	if n < 2:
		return
	if _combo_tween:
		_combo_tween.kill()
	_combo.pivot_offset = Vector2(_combo.size.x, _combo.size.y / 2.0)
	_combo.scale = Vector2.ONE * (1.7 if n % B.COMBO_STEP == 0 else 1.25)   # 공격력이 오르는 순간은 더 크게
	_combo_tween = _combo.create_tween()
	_combo_tween.tween_property(_combo, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func hide_combo() -> void:
	_combo.text = ""


func set_time(sec: float, note: String = "") -> void:
	sec = floorf(sec * 10.0) / 10.0
	_time.text = "%d:%04.1f%s" % [int(sec / 60.0), fmod(sec, 60.0), note]


## 화면을 가로지르는 띠에 큰 글자와 안내를 한 줄로 보여 준다. 빈 글자면 띠를 치운다.
func center(text: String, hint: String = "") -> void:
	_center.text = text
	_hint.text = hint
	$Band.visible = text != ""


func _fill(bar: ProgressBar, v: float, max_v: float) -> void:
	bar.max_value = max_v
	bar.value = v
