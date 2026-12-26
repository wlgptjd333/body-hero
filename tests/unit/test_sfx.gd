extends GutTest
## 코드에서 부르는 효과음이 모두 있고, 소리가 겹쳐도 재생기가 모자라지 않는지


func test_every_sound_has_its_files() -> void:
	for name: String in Sfx.SOUNDS:
		assert_eq(Sfx._streams[name].size(), Sfx.SOUNDS[name][0], name)
		for s: Variant in Sfx._streams[name]:
			assert_not_null(s, name)


func test_every_name_used_in_code_exists() -> void:
	var re := RegEx.create_from_string("Sfx\\.(?:play|stop)\\(([^\\n]*)")
	var quoted := RegEx.create_from_string("\"([a-z_]+)\"")
	var used := {}
	for dir: String in ["res://fight", "res://menu", "res://autoload"]:
		for file: String in DirAccess.get_files_at(dir):
			if file.ends_with(".gd") and file != "sfx.gd":
				for m: RegExMatch in re.search_all(FileAccess.get_file_as_string(dir + "/" + file)):
					for q: RegExMatch in quoted.search_all(m.get_string(1)):
						used[q.get_string(1)] = true
	for name: String in used:
		assert_has(Sfx.SOUNDS, name)
	assert_gt(used.size(), 15)


func test_many_sounds_at_once_and_stop() -> void:
	for i: int in 40:
		Sfx.play("hit")
	Sfx.play("warn_heavy")
	assert_true(Sfx._voices.any(func(p: AudioStreamPlayer) -> bool: return p.playing and p.get_meta("sound") == "warn_heavy"))
	Sfx.stop("warn_heavy")
	assert_false(Sfx._voices.any(func(p: AudioStreamPlayer) -> bool: return p.playing and p.get_meta("sound") == "warn_heavy"))
