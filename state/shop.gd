extends "res://state/save_part.gd"
## 상점: 글러브 색, 히트 이펙트(영구)와 다음 경기 버프(소모품).

const ITEMS := {
	"glove_red": {"name": "붉은 글러브", "kind": "glove", "price": 5, "desc": "짙은 붉은색 글러브", "color": Color(0.6, 0.03, 0.12)},
	"glove_blue": {"name": "푸른 글러브", "kind": "glove", "price": 5, "desc": "푸른색 글러브", "color": Color(0.25, 0.5, 1)},
	"glove_gold": {"name": "황금 글러브", "kind": "glove", "price": 20, "desc": "화려한 황금 글러브", "color": Color(1, 0.7, 0.12)},
	"buff_speed": {"name": "아드레날린", "kind": "buff", "price": 3, "desc": "다음 경기 공격력 +15%", "effect": {"damage_mul": 1.15}},
	"buff_heal": {"name": "에너지 드링크", "kind": "buff", "price": 3, "desc": "다음 경기 최대 체력 +20%", "effect": {"max_hp_mul": 1.2}},
	"buff_shield": {"name": "바세린", "kind": "buff", "price": 4, "desc": "다음 경기 첫 피해 1회 무효", "effect": {"shields": 1}},
	"guard_mastery": {"name": "가드 마스터리", "kind": "buff", "price": 8, "desc": "다음 경기 가드하면 피해 0", "effect": {"guard_reduction": 1.0}},
	"cyan_lightning": {"name": "청록 번개", "kind": "hit_effect", "price": 50, "desc": "청록색 타격 이펙트", "color": Color(0.3, 0.95, 1.0)},
	"purple_shock": {"name": "보라 충격", "kind": "hit_effect", "price": 80, "desc": "보라색 타격 이펙트", "color": Color(0.8, 0.4, 1.0)},
	"flame": {"name": "화염", "kind": "hit_effect", "price": 100, "desc": "불꽃 타격 이펙트", "color": Color(1.0, 0.45, 0.12)},
	"golden_star": {"name": "금성", "kind": "hit_effect", "price": 120, "desc": "금색 타격 이펙트", "color": Color(1.0, 0.85, 0.3)},
}
const DEFAULT_COLOR := {"glove": Color.WHITE, "hit_effect": Color(1.0, 0.62, 0.15)}
const SAVE_KEY := {"glove": "equipped_glove_skin", "hit_effect": "equipped_hit_effect"}

var owned := {}
var buffs := {}      ## 소모품 id -> 개수
var equipped := {"glove": "", "hit_effect": ""}


func of_kind(kind: String) -> Array:
	return ITEMS.keys().filter(func(id: String) -> bool: return ITEMS[id]["kind"] == kind)


func buy(id: String, growth: RefCounted) -> bool:
	var item: Dictionary = ITEMS.get(id, {})
	if item.is_empty() or owned.get(id, false) or not growth.spend(item["price"]):
		return false
	if item["kind"] == "buff":
		buffs[id] = int(buffs.get(id, 0)) + 1
	else:
		owned[id] = true
	changed.emit()
	return true


## id가 ""이면 기본으로 되돌린다.
func equip(kind: String, id: String) -> bool:
	if id != "" and not (owned.get(id, false) and ITEMS[id]["kind"] == kind):
		return false
	equipped[kind] = id
	changed.emit()
	return true


func color(kind: String) -> Color:
	var id: String = equipped[kind]
	return ITEMS[id]["color"] if ITEMS.has(id) else DEFAULT_COLOR[kind]


## 가진 버프를 종류마다 하나씩 쓰고 효과를 합쳐 돌려준다. 경기 시작 때 한 번 부른다.
func use_buffs() -> Dictionary:
	var effect := {}
	for id: String in buffs:
		if buffs[id] > 0:
			buffs[id] -= 1
			effect.merge(ITEMS[id]["effect"], true)
	if not effect.is_empty():
		changed.emit()
	return effect


func save_to(cfg: ConfigFile) -> void:
	put_section(cfg, "shop_owned", owned)
	put_section(cfg, "shop_inventory", buffs)
	for kind: String in SAVE_KEY:
		cfg.set_value("shop", SAVE_KEY[kind], equipped[kind])


func load_from(cfg: ConfigFile) -> void:
	reset()
	var o := section(cfg, "shop_owned")
	var b := section(cfg, "shop_inventory")
	for id: String in ITEMS:
		if o.get(id, false):
			owned[id] = true
		if int(b.get(id, 0)) > 0 and ITEMS[id]["kind"] == "buff":
			buffs[id] = int(b[id])
	for kind: String in SAVE_KEY:
		var id := str(cfg.get_value("shop", SAVE_KEY[kind], ""))
		equipped[kind] = id if owned.has(id) else ""


func reset() -> void:
	owned = {}
	buffs = {}
	equipped = {"glove": "", "hit_effect": ""}
