extends RefCounted
## 저장 파일의 한 부분. GameState가 묶어서 읽고 쓴다.
## 값이 바뀌면 changed만 알리고, 디스크에 쓰는 시점은 GameState가 정한다.

signal changed


func save_to(_cfg: ConfigFile) -> void:
	pass


func load_from(_cfg: ConfigFile) -> void:
	pass


func reset() -> void:
	pass


static func section(cfg: ConfigFile, name: String) -> Dictionary:
	var out := {}
	if cfg.has_section(name):
		for k: String in cfg.get_section_keys(name):
			out[k] = cfg.get_value(name, k)
	return out


static func put_section(cfg: ConfigFile, name: String, values: Dictionary) -> void:
	for k: String in values:
		cfg.set_value(name, k, values[k])
