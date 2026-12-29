extends "res://menu/popup.gd"
## 상점과 능력치 업그레이드. 둘 다 스웨트를 쓴다. 식당 메뉴판처럼 이름과 값을 점선으로 잇는다.

const Picture := preload("res://menu/shop_picture.gd")
const TABS: Array[String] = ["능력치", "버프", "글러브", "타격 효과"]
const AREA := Vector2(430, 440)

var _tab := 0
var _sweat := UITheme.label("", "Title")


func _init() -> void:
	super("상점", 1040, 590)
	_sweat.add_theme_color_override("font_color", UITheme.C_WARN)
	_sweat.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_head.add_child(_sweat)
	_head.move_child(_sweat, 1)
	_head.add_theme_constant_override("separation", 20)


func _build(box: VBoxContainer) -> void:
	_sweat.text = "스웨트 %d" % GameState.growth.sweat
	tabs(TABS, _tab, func(i: int) -> void:
		_tab = i
		var kind: String = ["", "", "glove", "hit_effect"][i]
		_picked_row = maxi(0, ([""] + GameState.shop.of_kind(kind)).find(GameState.shop.equipped[kind])) if kind != "" else 0)
	[_upgrades, _buffs, _looks.bind("glove"), _looks.bind("hit_effect")][_tab].call(box)


func _upgrades(box: VBoxContainer) -> void:
	var g := GameState.growth
	var steps: int = GameState.Balance.UPGRADE_STEPS
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	for kind: String in g.KINDS:
		var k: Dictionary = g.KINDS[kind]
		var level: int = g.levels[kind]
		var b := UITheme.button("다 올림" if level >= steps else "스웨트 1", _do.bind(g.upgrade.bind(kind)), "", "ui_buy")
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		b.disabled = not g.can_upgrade(kind)
		b.custom_minimum_size = Vector2(130, 46)
		var value := UITheme.label(_num(g.value(kind)) + k["unit"], "Stat")
		value.size_flags_horizontal = SIZE_FILL
		var name := entry(k["name"], value)
		name.size_flags_horizontal = SIZE_EXPAND_FILL
		var next := UITheme.label("" if level >= steps else "+%s" % _num(k["step"]), "KeyText")
		next.size_flags_horizontal = SIZE_FILL
		next.custom_minimum_size.x = 44
		var row := PanelContainer.new()
		row.theme_type_variation = "Row"
		row.custom_minimum_size.y = 96
		row.add_child(UITheme.row([name, next, Picture.notches(level, steps), b]))
		list.add_child(row)
	box.add_child(list)
	box.add_child(UITheme.label("스웨트는 스테이지를 이길 때마다 1개씩 얻습니다.", "Caption"))
	if g.spent() > 0:
		line("", [UITheme.button("업그레이드 되돌리기 (스웨트 %d 돌려받음)" % g.spent(), _do.bind(g.refund))])


func _buffs(box: VBoxContainer) -> void:
	var shop := GameState.shop
	var ids: Array = shop.of_kind("buff")
	box.add_child(picker(ids.map(func(id: String) -> Dictionary:
		var have: int = shop.buffs.get(id, 0)
		return {"title": shop.ITEMS[id]["name"], "desc": shop.ITEMS[id]["desc"] + ("   (%d개 있음)" % have if have > 0 else ""), "control": _buy(id)}),
		func(i: int) -> Control: return Picture.thing(ids[i]), AREA))


## 색만 바뀌는 것들. 맨 앞은 늘 가지고 있는 기본이다. 고른 색으로 때리는 모습을 보여 준다.
func _looks(box: VBoxContainer, kind: String) -> void:
	var shop := GameState.shop
	var ids: Array = [""] + shop.of_kind(kind)
	var color := func(id: String) -> Color: return shop.DEFAULT_COLOR[kind] if id == "" else shop.ITEMS[id]["color"]
	var stage: StageConfig = GameState.stages.config(GameState.stages.last_played)
	box.add_child(picker(ids.map(func(id: String) -> Dictionary:
		var on: bool = shop.equipped[kind] == id
		var b: Button
		if id == "" or shop.owned.get(id, false):
			b = _wide(UITheme.button("장착 중" if on else "장착", _do.bind(shop.equip.bind(kind, id)), "ChosenButton" if on else ""))
		else:
			b = _buy(id)
		return {"title": "기본" if id == "" else shop.ITEMS[id]["name"], "control": b}),
		func(i: int) -> Control:
			var c: Color = color.call(ids[i])
			return Picture.fight(stage, c if kind == "glove" else shop.color("glove"), c if kind == "hit_effect" else shop.color("hit_effect")), AREA))


func _buy(id: String) -> Button:
	var price: int = GameState.shop.ITEMS[id]["price"]
	var b := _wide(UITheme.button("스웨트 %d" % price, _do.bind(GameState.shop.buy.bind(id, GameState.growth)), "", "ui_buy"))
	b.disabled = GameState.growth.sweat < price
	return b


static func _wide(b: Button) -> Button:
	b.custom_minimum_size = Vector2(130, 46)
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	return b


static func _num(v: float) -> String:
	return String.num(v, 1).trim_suffix(".0")


func _do(what: Callable) -> void:
	what.call()
	refresh.call_deferred()
