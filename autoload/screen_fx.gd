extends CanvasLayer
## 화면 흔들림, 번쩍임, 히트스톱.

const HITSTOP_SCALE := 0.05
const SLOW_SCALE := 0.3

var _flash := ColorRect.new()
var _flash_tween: Tween
var _shake := 0.0
var _shake_left := 0.0
var _shake_sec := 1.0
var _hitstop_until := 0
var _slow_until := 0
var _zoom: Tween
var _curtain := Polygon2D.new()   ## 화면이 바뀔 때 비스듬히 걷히는 막
var _curtain_tween: Tween


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.visible = false
	add_child(_flash)
	add_child(_curtain)
	_curtain.hide()


func _process(delta: float) -> void:
	if _hitstop_until > 0 and Time.get_ticks_msec() >= _hitstop_until:
		_hitstop_until = 0
		Engine.time_scale = SLOW_SCALE if _slow_until > 0 else 1.0
	if _hitstop_until == 0 and _slow_until > 0 and Time.get_ticks_msec() >= _slow_until:
		_slow_until = 0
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


## 더 센 흔들림이 남아 있으면 약한 흔들림은 무시한다.
func shake(power: float, sec: float) -> void:
	power *= Settings.motion
	if _shake_left > 0.0 and power < _shake * _shake_left / _shake_sec:
		return
	_shake = power
	_shake_sec = sec
	_shake_left = sec


## 맞는 순간 잠깐 느려진다. 실제 시간으로 재므로 느려진 동안에도 정확히 끝난다.
func hitstop(ms: int) -> void:
	_hitstop_until = maxi(_hitstop_until, Time.get_ticks_msec() + ms)
	Engine.time_scale = HITSTOP_SCALE


## 멈춘 뒤 ms 동안 느리게 이어진다 (쓰러뜨렸을 때).
func slow(ms: int) -> void:
	_slow_until = maxi(_hitstop_until, Time.get_ticks_msec()) + ms
	if _hitstop_until == 0:
		Engine.time_scale = SLOW_SCALE


## 멈춤과 느려짐을 바로 끝낸다 (화면을 떠날 때).
func reset() -> void:
	_hitstop_until = 0
	_slow_until = 0
	_shake_left = 0.0
	Engine.time_scale = 1.0


## 화면을 순간 당겼다가 놓는다. amount 0.05면 5% 확대.
func zoom(amount: float, sec: float = 0.2) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	if _zoom:
		_zoom.kill()
	cam.zoom = Vector2.ONE * (1.0 + amount * Settings.motion)
	_zoom = cam.create_tween()
	_zoom.tween_property(cam, "zoom", Vector2.ONE, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## 새 화면이 비스듬히 걷히며 나타난다. 화면의 _ready에서 부른다. 입력은 막지 않는다.
func wipe(sec: float = 0.4) -> void:
	var view := get_viewport().get_visible_rect().size
	var lean := view.y * 0.35
	_curtain.color = UITheme.C_INK
	_curtain.polygon = PackedVector2Array([Vector2(-lean, 0), Vector2(view.x + lean, 0), Vector2(view.x + lean, view.y), Vector2(-lean * 2.0, view.y)])
	_curtain.position = Vector2.ZERO
	_curtain.show()
	if _curtain_tween:
		_curtain_tween.kill()
	_curtain_tween = create_tween().set_ignore_time_scale()
	_curtain_tween.tween_interval(0.05)
	_curtain_tween.tween_property(_curtain, "position:x", view.x + lean * 2.0, sec).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_curtain_tween.tween_callback(_curtain.hide)


func flash(color: Color, sec: float, alpha: float = 0.35) -> void:
	if _flash_tween:
		_flash_tween.kill()
	_flash.color = Color(color, alpha * Settings.motion)
	_flash.visible = true
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "color:a", 0.0, sec)
	_flash_tween.tween_callback(_flash.hide)
