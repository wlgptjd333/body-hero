extends "res://menu/popup.gd"
## 상점과 능력치 업그레이드. 둘 다 스웨트를 쓴다.

const Picture := preload("res://menu/shop_picture.gd")
const TABS: Array[String] = ["능력치", "버프", "글러브", "타격 효과"]
const GAUGE: Array[Color] = [UITheme.C_SUCCESS, UITheme.C_WARN, UITheme.C_ACCENT]
const PICTURE := 200.0

var _tab := 0
var _sweat := UITheme.label("", "Title")


func _init() -> void:
	super("상점", 1040, 580)
	_sweat.add_theme_color_override("font_color", UITheme.C_WARN)
	_sweat.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_head.add_child(_sweat)
	_head.move_child(_sweat, 1)
	_head.add_theme_constant_override("separation", 20)


func _build(box: VBoxContainer) -> void:
	_sweat.text = "스웨트 %d" % GameState.growth.sweat
	tabs(TABS, _tab, func(i: int) -> void: _tab = i)
	var cards: Array = [_upgrades, _buffs, _looks.bind("glove"), _looks.bind("hit_effect")][_tab].call()
	var row := UITheme.row(cards)
	row.custom_minimum_size.y = 370
	box.add_child(row)
	var g := GameState.growth
	if _tab == 0 and g.spent() > 0:
		line("", [UITheme.button("업그레이드 되돌리기 (스웨트 %d 돌려받음)" % g.spent(), _do.bind(g.refund))])
	else:
		box.add_child(UITheme.label("스웨트는 스테이지를 이길 때마다 1개씩 얻습니다.", "Caption"))


func _upgrades() -> Array:
	var g := GameState.growth
	var steps: int = GameState.Balance.UPGRADE_STEPS
	return g.KINDS.keys().map(func(kind: String) -> Control:
		var k: Dictionary = g.KINDS[kind]
		var level: int = g.levels[kind]
		var b := UITheme.button("끝까지 올림" if level >= steps else "+%s   스웨트 1" % _num(k["step"]), _do.bind(g.upgrade.bind(kind)), "", "ui_buy")
		b.disabled = not g.can_upgrade(kind)
		var color := GAUGE[g.KINDS.keys().find(kind)]
		return picture_card(Picture.gauge(_num(g.value(kind)) + k["unit"], level, steps, color), PICTURE, k["name"], "%d / %d단계" % [level, steps], "", _tall(b)))


func _buffs() -> Array:
	var shop := GameState.shop
	return shop.of_kind("buff").map(func(id: String) -> Control:
		var have: int = shop.buffs.get(id, 0)
		return picture_card(Picture.thing(id), PICTURE, shop.ITEMS[id]["name"], "%d개 가짐" % have if have > 0 else "", shop.ITEMS[id]["desc"], _buy(id), have > 0))


## 색만 바뀌는 것들. 맨 앞은 늘 가지고 있는 기본이다.
func _looks(kind: String) -> Array:
	var shop := GameState.shop
	return ([""] + shop.of_kind(kind)).map(func(id: String) -> Control:
		var color: Color = shop.DEFAULT_COLOR[kind] if id == "" else shop.ITEMS[id]["color"]
		var on: bool = shop.equipped[kind] == id
		var b: Button
		if id == "" or shop.owned.get(id, false):
			b = _tall(UITheme.button("장착 중" if on else "장착", _do.bind(shop.equip.bind(kind, id)), "ChosenButton" if on else ""))
		else:
			b = _buy(id)
		var picture := Picture.gloves(color) if kind == "glove" else Picture.effect(color)
		return picture_card(picture, PICTURE, "기본" if id == "" else shop.ITEMS[id]["name"], "", "", b, on))


func _buy(id: String) -> Button:
	var price: int = GameState.shop.ITEMS[id]["price"]
	var b := _tall(UITheme.button("스웨트 %d" % price, _do.bind(GameState.shop.buy.bind(id, GameState.growth)), "", "ui_buy"))
	b.disabled = GameState.growth.sweat < price
	return b


static func _tall(b: Button) -> Button:
	b.custom_minimum_size.y = 44
	return b


static func _num(v: float) -> String:
	return String.num(v, 1).trim_suffix(".0")


func _do(what: Callable) -> void:
	what.call()
	refresh.call_deferred()
