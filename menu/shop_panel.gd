extends "res://menu/popup.gd"
## 상점과 능력치 업그레이드. 둘 다 스웨트를 쓴다.


func _init() -> void:
	super("상점", 680)


func _build(box: VBoxContainer) -> void:
	var g := GameState.growth
	var shop := GameState.shop
	box.add_child(UITheme.label("가진 스웨트 %d   (스테이지를 깰 때마다 1개)" % g.sweat, "Section"))
	section("업그레이드")
	for kind: String in g.KINDS:
		var k: Dictionary = g.KINDS[kind]
		var up := UITheme.button("+%s  (1)" % _num(k["step"]), _do.bind(g.upgrade.bind(kind)), "", "ui_buy")
		up.disabled = not g.can_upgrade(kind)
		card("%s  %s%s" % [k["name"], _num(g.value(kind)), k["unit"]], "%d / %d단계" % [g.levels[kind], GameState.Balance.UPGRADE_STEPS], [up])
	if g.spent() > 0:
		line("", [UITheme.button("업그레이드 되돌리기 (스웨트 %d 돌려받음)" % g.spent(), _do.bind(g.refund))])
	section("다음 경기 버프")
	for id: String in shop.of_kind("buff"):
		_item(id, " · 가진 개수 %d" % shop.buffs.get(id, 0))
	section("글러브")
	for id: String in shop.of_kind("glove"):
		_item(id)
	section("타격 이펙트")
	for id: String in shop.of_kind("hit_effect"):
		_item(id)


func _item(id: String, note: String = "") -> void:
	var shop := GameState.shop
	var item: Dictionary = shop.ITEMS[id]
	var b: Button
	if shop.owned.get(id, false):
		var on: bool = shop.equipped[item["kind"]] == id
		b = UITheme.button("해제" if on else "장착", _do.bind(shop.equip.bind(item["kind"], "" if on else id)), "ChosenButton" if on else "")
	else:
		b = UITheme.button("구매 (%d)" % item["price"], _do.bind(shop.buy.bind(id, GameState.growth)), "", "ui_buy")
		b.disabled = GameState.growth.sweat < item["price"]
	b.custom_minimum_size.x = 110
	var controls: Array = [b]
	if item.has("color"):
		var swatch := ColorRect.new()
		swatch.color = item["color"]
		swatch.custom_minimum_size = Vector2(28, 28)
		swatch.size_flags_vertical = SIZE_SHRINK_CENTER
		controls.push_front(swatch)
	card(item["name"], item["desc"] + note, controls)


static func _num(v: float) -> String:
	return String.num(v, 1).trim_suffix(".0")


func _do(what: Callable) -> void:
	what.call()
	refresh.call_deferred()
