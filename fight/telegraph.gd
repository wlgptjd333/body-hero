extends Node2D
## 공격 예고. 적의 주먹이 나올 자리에 원을 띄우고, 바깥 고리가 좁혀져 원에 닿는 순간 맞는다.
## 강한 공격은 색이 붉고 고리가 두 겹이다.

const TARGET := 40.0
const FAR := 128.0

const WARN_SEC := 0.75   ## 강한 공격을 알리는 소리의 길이. 맞는 순간에 끝나게 튼다

var _sec := 0.0
var _warned := false
var _left := 0.0
var _heavy := false
var _follow := Callable()   ## 매 프레임 주먹 위치를 돌려주는 함수


func start(sec: float, heavy: bool, follow: Callable) -> void:
	_sec = sec
	_left = sec
	_heavy = heavy
	_warned = false
	_follow = follow
	position = follow.call()
	show()


func stop() -> void:
	if visible and _warned:
		Sfx.stop("warn_heavy")
	hide()


func _process(delta: float) -> void:
	if not visible:
		return
	_left = maxf(0.0, _left - delta)
	if _heavy and not _warned and _left <= WARN_SEC:
		_warned = true
		Sfx.play("warn_heavy")
	position = _follow.call()
	queue_redraw()


func _draw() -> void:
	if _sec <= 0.0:
		return
	var left := _left / _sec
	var color := UITheme.C_HEAVY if _heavy else UITheme.C_WARN
	var radius := lerpf(TARGET, FAR, left)
	var shown := minf(1.0, (1.0 - left) * 5.0)   # 나타날 때 툭 튀지 않게
	draw_circle(Vector2.ZERO, TARGET, Color(color, 0.22 * shown))
	_ring(TARGET, 3.0, Color(color, 0.7 * shown))
	_ring(radius, lerpf(9.0, 4.0, left), Color(color, shown))
	if _heavy:
		_ring(radius + 14.0, 3.0, Color(color, 0.8 * shown))


func _ring(radius: float, width: float, color: Color) -> void:
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 72, Color(0.08, 0.02, 0.04, color.a * 0.75), width + 5.0, true)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 72, color, width, true)
