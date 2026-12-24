extends CanvasLayer
## 화면 흔들림, 번쩍임, 히트스톱.

const HITSTOP_SCALE := 0.05

var _flash := ColorRect.new()
var _flash_tween: Tween
var _shake := 0.0
var _shake_left := 0.0
var _shake_sec := 1.0
var _hitstop_until := 0


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.visible = false
	add_child(_flash)


func _process(delta: float) -> void:
	if _hitstop_until > 0 and Time.get_ticks_msec() >= _hitstop_until:
		_hitstop_until = 0
		Engine.time_scale = 1.0
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	if get_tree().paused or _shake_left <= 0.0:
		cam.offset = Vector2.ZERO
		return
	_shake_left -= delta
	var power := _shake * maxf(_shake_left, 0.0) / _shake_sec
	cam.offset = Vector2(randf_range(-power, power), randf_range(-power, power))


func shake(power: float, sec: float) -> void:
	_shake = power
	_shake_sec = sec
	_shake_left = sec


## 맞는 순간 잠깐 느려진다. 실제 시간으로 재므로 느려진 동안에도 정확히 끝난다.
func hitstop(ms: int) -> void:
	_hitstop_until = Time.get_ticks_msec() + ms
	Engine.time_scale = HITSTOP_SCALE


func flash(color: Color, sec: float, alpha: float = 0.35) -> void:
	if _flash_tween:
		_flash_tween.kill()
	_flash.color = Color(color, alpha)
	_flash.visible = true
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "color:a", 0.0, sec)
	_flash_tween.tween_callback(_flash.hide)
