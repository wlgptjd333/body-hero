extends "res://menu/popup.gd"
## 상점: 능력치, 한 경기에 쓰는 준비물, 글러브, 타격 효과. 모두 스웨트로 산다.

const Picture := preload("res://menu/shop_picture.gd")
const TABS: Array[String] = ["능력치", "준비물", "글러브", "타격 효과"]
const KINDS: Array[String] = ["", "buff", "glove", "hit_effect"]
const AREA := Vector2(430, 440)

var _tab := 0
var _sweat := HBoxContainer.new()


func _init() -> void:
	super("상점", 1040, 600)
	_head.add_child(_sweat)
	_head.move_child(_sweat, 1)
	_head.add_theme_constant_override("separation", 20)


func _build(box: VBoxContainer) -> void:
	for old: Node in _sweat.get_children():
		_sweat.remove_child(old)
		old.queue_free()
	_sweat.add_child(UITheme.sweat(GameState.growth.sweat, "StatGood"))
	tabs(TABS, _tab, func(i: int) -> void:
		_tab = i
		_picked_row = maxi(0, _looks_of(KINDS[i]).find(GameState.shop.equipped[KINDS[i]])) if i >= 2 else 0)
	match _tab:
		0: _abilities(box)
		1: _supplies(box)
		_: _looks(box, KINDS[_tab])


func _abilities(box: VBoxContainer) -> void:
	var g := GameState.growth
	var steps: int = GameState.Balance.UPGRADE_PRICES.size()
	var about := {"hp": "맞아도 버티는 힘", "stamina": "쉬지 않고 때릴 수 있는 힘", "regen": "쓴 기력이 다시 차는 빠르기"}
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 0)
	for kind: String in g.KINDS:
		var k: Dictionary = g.KINDS[kind]
		var level: int = g.levels[kind]
		var b := _wide(UITheme.button("다 올림" if g.is_full(kind) else str(g.price(kind)), _do.bind(g.upgrade.bind(kind)), "", "ui_buy"))
		if not g.is_full(kind):
			UITheme.with_coin(b)
		b.disabled = not g.can_upgrade(kind)
		var value := UITheme.label(_num(g.value(kind)) + k["unit"], "Stat")
		value.size_flags_horizontal = SIZE_FILL
		var text := VBoxContainer.new()
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		text.size_flags_vertical = SIZE_SHRINK_CENTER
		text.add_theme_constant_override("separation", 0)
		text.add_child(entry(k["name"], value))
		text.add_child(UITheme.label(about[kind], "", true))
		var next := UITheme.label("" if g.is_full(kind) else "+%s" % _num(k["step"]), "KeyText")
		next.size_flags_horizontal = SIZE_FILL
		next.custom_minimum_size.x = 44
		var row := PanelContainer.new()
		row.theme_type_variation = "Row"
		row.custom_minimum_size.y = 112
		row.add_child(UITheme.row([text, next, Picture.notches(level, steps), b]))
		list.add_child(row)
	box.add_child(list)
	box.add_child(UITheme.label("스웨트는 움직인 만큼 쌓이고, 이기거나 오늘의 도전과 업적을 이루면 더 받습니다.", "Caption"))
	if g.spent() > 0:
		var back := UITheme.with_coin(UITheme.button("%d 돌려받고 처음으로" % g.spent(), _do.bind(g.refund)))
		back.size_flags_horizontal = SIZE_SHRINK_END
		box.add_child(back)


func _supplies(box: VBoxContainer) -> void:
	var shop := GameState.shop
	var ids: Array = shop.of_kind("buff")
	box.add_child(picker(ids.map(func(id: String) -> Dictionary:
		var have: int = shop.buffs.get(id, 0)
		return {"title": shop.ITEMS[id]["name"] + ("  %d개" % have if have > 0 else ""), "desc": shop.ITEMS[id]["desc"], "control": _buy(id)}),
		func(i: int) -> Control: return Picture.thing(ids[i]), AREA - Vector2(0, 14)))
	box.add_child(UITheme.label("가진 것은 다음 경기에 종류마다 하나씩 저절로 씁니다. 몸풀기에서는 쓰지 않습니다.", "Caption"))


## 맨 앞의 ""는 늘 가지고 있는 기본
static func _looks_of(kind: String) -> Array:
	return [""] + GameState.shop.of_kind(kind)


## 보이는 것만 바뀌는 물건들. 고른 것으로 때리는 모습을 보여 준다.
func _looks(box: VBoxContainer, kind: String) -> void:
	var shop := GameState.shop
	var ids := _looks_of(kind)
	var stage: StageConfig = GameState.stages.config(GameState.stages.last_played)
	box.add_child(picker(ids.map(func(id: String) -> Dictionary:
		var on: bool = shop.equipped[kind] == id
		var b: Button
		if id == "" or shop.owned.get(id, false):
			b = _wide(UITheme.button("쓰는 중" if on else "쓰기", _do.bind(shop.equip.bind(kind, id)), "ChosenButton" if on else ""))
		else:
			b = _buy(id)
		return {"title": "기본" if id == "" else shop.ITEMS[id]["name"], "control": b}),
		func(i: int) -> Control:
			var look := {"glove": shop.color("glove"), "hit_effect": shop.color("hit_effect")}
			look[kind] = shop.color_of(kind, ids[i])
			return Picture.fight(stage, look["glove"], look["hit_effect"], shop.bits_of(ids[i]) if kind == "hit_effect" else shop.bits()), AREA))


func _buy(id: String) -> Button:
	var price: int = GameState.shop.ITEMS[id]["price"]
	var b := UITheme.with_coin(_wide(UITheme.button(str(price), _do.bind(GameState.shop.buy.bind(id, GameState.growth)), "", "ui_buy")))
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
