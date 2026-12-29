extends Control
## 첫 화면: 왼쪽에 제목과 메뉴, 가운데에 다음 상대, 오른쪽에 오늘의 운동과 도전.

const Popup_ := preload("res://menu/popup.gd")
const Stars := preload("res://menu/stars.gd")
const Enemy := preload("res://fight/enemy.gd")
const PANELS := {
	"상대 고르기": preload("res://menu/stage_select.gd"),
	"상점": preload("res://menu/shop_panel.gd"),
	"기록": preload("res://menu/records_panel.gd"),
	"하는 법": preload("res://menu/how_to_play_panel.gd"),
	"설정": preload("res://menu/settings_panel.gd"),
}

const FRONT: Array[String] = ["Shade", "Shadow", "Enemy", "Hour", "Next", "NextStars", "Logo", "Logo2", "Tagline", "Menu", "Today", "Webcam"]

var _clock := 0.0

@onready var _menu: VBoxContainer = $Menu
@onready var _today: VBoxContainer = $Today/Box
@onready var _enemy: AnimatedSprite2D = $Enemy
@onready var _enemy_y: float = $Enemy.position.y


func _ready() -> void:
	WebcamLink.ensure_started()
	ScreenFx.wipe()
	var start := UITheme.button("싸우기", func() -> void: GameState.start_fight(GameState.stages.last_played), "PrimaryButton")
	start.custom_minimum_size.y = 62
	_menu.add_child(start)
	for name: String in PANELS:
		_item(name, _open.bind(PANELS[name]))
		if name == "상대 고르기":
			_item("몸풀기", GameState.start_fight.bind(GameState.stages.TRAINING))
	_item("끝내기", _quit)
	start.grab_focus()
	_show_next()
	_show_today()


func _show_next() -> void:
	var s := GameState.stages
	var next: StageConfig = s.config(s.last_played)
	$Background.texture = next.background
	_enemy.sprite_frames = Enemy.build_frames(next.sprites)
	_enemy.play("idle")
	$Shadow.position = _enemy.position + Vector2(0, next.feet * _enemy.scale.y)
	$Hour.text = next.title
	$Next.text = next.monster
	for old: Node in $NextStars.get_children():
		$NextStars.remove_child(old)
		old.queue_free()
	$NextStars.add_child(Stars.make(int(s.stars.get(s.last_played, 0)), 15.0))


func _process(delta: float) -> void:
	_clock += delta
	_enemy.position.y = _enemy_y + sin(_clock * 3.0) * 4.0


func _item(text: String, on_press: Callable) -> void:
	var b := UITheme.button(text, on_press, "MenuItem")
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.mouse_entered.connect(b.grab_focus)   # 마우스와 키보드가 서로 다른 줄을 가리키지 않게
	_menu.add_child(b)


func _show_today() -> void:
	for c: Node in _today.get_children():
		_today.remove_child(c)
		c.queue_free()
	var w := GameState.workout
	_today.add_child(UITheme.label("오늘의 운동", "Section"))
	_goal("%.0f / %.0f kcal" % [w.today_kcal(), w.goal()], w.today_kcal(), w.goal())
	_today.add_child(UITheme.row([UITheme.label("오늘의 도전", "Section"), UITheme.sweat(GameState.Balance.SWEAT_DAILY, "KeyText", "+")]))
	for c: Dictionary in GameState.daily.list():
		_goal(c["title"], c["current"], c["target"], c["completed"])
	_today.add_child(UITheme.sweat(GameState.growth.sweat, "HudText"))


func _goal(text: String, value: float, target: float, done: bool = false) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.add_child(UITheme.label(text + "   완료" if done else text, "KeyText" if done else ""))
	v.add_child(Popup_.bar(value, target, 0.0, 8.0))
	_today.add_child(v)


func _open(panel: GDScript) -> void:
	var from := get_viewport().gui_get_focus_owner()
	var p: Control = panel.new()
	$PopupLayer.add_child(p)
	# 창 뒤로 글자가 비치지 않게 첫 화면은 배경만 남긴다
	_show_front(false)
	p.closed.connect(func() -> void:
		_show_front(true)
		_show_next()   # 설정에서 기록을 지웠을 수 있다
		_show_today()
		if from:
			from.grab_focus())


func _show_front(on: bool) -> void:
	for n: String in FRONT:
		get_node(n).visible = on


func _quit() -> void:
	WebcamLink.stop()
	GameState.save_now()
	get_tree().quit()
