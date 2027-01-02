extends "res://state/save_part.gd"
## 상점: 글러브와 타격 효과(계속 가짐), 다음 경기에 쓰는 준비물.
## id는 저장 파일에 남으므로 이름을 바꿔도 그대로 둔다.

const ITEMS := {
	"buff_speed": {"name": "붕대", "kind": "buff", "price": 15, "desc": "공격력 +15%", "effect": {"damage_mul": 1.15}},
	"buff_heal": {"name": "이온 음료", "kind": "buff", "price": 15, "desc": "최대 체력 +20%", "effect": {"max_hp_mul": 1.2}},
	"buff_shield": {"name": "마우스피스", "kind": "buff", "price": 20, "desc": "처음 맞는 한 대는 아프지 않음", "effect": {"shields": 1}},
	"guard_mastery": {"name": "헤드기어", "kind": "buff", "price": 40, "desc": "가드하면 피해 없음 (붉은 고리는 조금 아픔)", "effect": {"guard_reduction": 1.0}},
	"glove_red": {"name": "고추장", "kind": "glove", "price": 40, "color": Color(0.6, 0.03, 0.12)},
	"glove_green": {"name": "깻잎", "kind": "glove", "price": 40, "color": Color(0.2, 0.52, 0.22)},
	"glove_blue": {"name": "블루레모네이드", "kind": "glove", "price": 60, "color": Color(0.25, 0.5, 1)},
	"glove_black": {"name": "흑임자", "kind": "glove", "price": 60, "color": Color(0.2, 0.19, 0.2)},
	"glove_gold": {"name": "단무지", "kind": "glove", "price": 100, "color": Color(1, 0.7, 0.12)},
	"cyan_lightning": {"name": "사이다", "kind": "hit_effect", "price": 80, "color": Color(0.45, 0.9, 0.95), "bits": "bubble"},
	"purple_shock": {"name": "포도즙", "kind": "hit_effect", "price": 80, "color": Color(0.62, 0.3, 0.85), "bits": "drop"},
	"golden_star": {"name": "참깨", "kind": "hit_effect", "price": 100, "color": Color(0.98, 0.84, 0.5), "bits": "seed"},
	"flame": {"name": "불닭", "kind": "hit_effect", "price": 150, "color": Color(1.0, 0.27, 0.08), "bits": "flame"},
}
const DEFAULT_COLOR := {"glove": Color.WHITE, "hit_effect": Color(1.0, 0.62, 0.15)}
const SAVE_KEY := {"glove": "equipped_glove_skin", "hit_effect": "equipped_hit_effect"}

var owned := {}
var buffs := {}      ## 소모품 id -> 개수
var equipped := {"glove": "", "hit_effect": ""}
var just_used: Array[String] = []   ## 이번 경기에 쓴 준비물의 id. 저장하지 않는다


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
	return color_of(kind, equipped[kind])


func bits() -> String:
	return bits_of(equipped["hit_effect"])


## id가 ""이면 기본
static func color_of(kind: String, id: String) -> Color:
	return ITEMS[id]["color"] if ITEMS.has(id) else DEFAULT_COLOR[kind]


## 타격 효과에서 튀는 조각의 모양 (hit_fx.gd의 BITS)
static func bits_of(id: String) -> String:
	return ITEMS.get(id, {}).get("bits", "dot")


## 가진 준비물을 종류마다 하나씩 쓰고 효과를 합쳐 돌려준다. 경기 시작 때 한 번 부른다.
func use_buffs() -> Dictionary:
	var effect := {}
	just_used = []
	for id: String in buffs:
		if buffs[id] > 0:
			buffs[id] -= 1
			effect.merge(ITEMS[id]["effect"], true)
			just_used.append(id)
	if not effect.is_empty():
		changed.emit()
	return effect


## 방금 쓴 준비물을 되돌린다.
func return_buffs() -> void:
	for id: String in just_used:
		buffs[id] += 1
	if not just_used.is_empty():
		just_used = []
		changed.emit()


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
	just_used = []
