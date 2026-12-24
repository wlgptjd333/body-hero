extends Control
## 첫 화면: 오늘의 운동과 도전 과제, 메뉴.

const Popup_ := preload("res://menu/popup.gd")
const PANELS := {
	"스테이지 선택": preload("res://menu/stage_select.gd"),
	"상점": preload("res://menu/shop_panel.gd"),
	"기록": preload("res://menu/records_panel.gd"),
	"게임 방법": preload("res://menu/how_to_play_panel.gd"),
	"설정": preload("res://menu/settings_panel.gd"),
}

@onready var _menu: VBoxContainer = $Menu
@onready var _today: VBoxContainer = $Today/Box


func _ready() -> void:
	WebcamLink.ensure_started()
	var s := GameState.stages
	var start := UITheme.button("이어서 싸우기\n%s" % s.config(s.last_played).monster, GameState.start_fight.bind(s.last_played), "PrimaryButton")
	start.custom_minimum_size.y = 76
	_menu.add_child(start)
	for name: String in PANELS:
		_menu.add_child(UITheme.button(name, _open.bind(PANELS[name])))
		if name == "스테이지 선택":
			_menu.add_child(UITheme.button("훈련", GameState.start_fight.bind(s.TRAINING)))
	_menu.add_child(UITheme.button("끝내기", _quit))
	start.grab_focus()
	_show_today()


func _show_today() -> void:
	for c: Node in _today.get_children():
		_today.remove_child(c)
		c.queue_free()
	var w := GameState.workout
	_today.add_child(UITheme.label("오늘의 운동", "Section"))
	_today.add_child(UITheme.label("%.0f / %.0f kcal" % [w.today_kcal(), w.goal()]))
	_today.add_child(Popup_.bar(w.today_kcal(), w.goal()))
	_today.add_child(UITheme.label("오늘의 도전", "Section"))
	for c: Dictionary in GameState.daily.list(w.today_kcal()):
		_today.add_child(UITheme.label("%s%s  (%d/%d)" % ["★ " if c["completed"] else "", c["title"], c["current"], c["target"]]))
		_today.add_child(Popup_.bar(c["current"], c["target"]))
	_today.add_child(UITheme.label("스웨트 %d" % GameState.growth.sweat, "Section"))


func _open(panel: GDScript) -> void:
	var p: Control = panel.new()
	$PopupLayer.add_child(p)
	p.closed.connect(_show_today)


func _quit() -> void:
	WebcamLink.stop()
	GameState.save_now()
	get_tree().quit()
