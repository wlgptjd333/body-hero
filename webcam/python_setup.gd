extends Node
## 웹캠 인식에 쓰는 파이썬 꾸러미를 GitHub 릴리스에서 받아 푼다 (Windows, 처음 한 번).

const URL := "https://github.com/wlgptjd333/body-hero/releases/download/python-embed-v1.0/python_embed.zip"


static func needed(tools: String, own_python: String) -> bool:
	return OS.get_name() == "Windows" and own_python == "" and FileAccess.file_exists(tools.path_join("webcam_bridge.py"))


## 성공하면 true. 압축 풀기는 다른 스레드에서 해서 게임이 멈추지 않는다.
func install(target: String) -> bool:
	DirAccess.make_dir_recursive_absolute(target)
	var zip := target.path_join("python_embed.zip")
	if not FileAccess.file_exists(zip) and not await _download(zip):
		return false
	var thread := Thread.new()
	thread.start(_extract.bind(zip, target))
	while thread.is_alive():
		await get_tree().process_frame
	var ok: bool = thread.wait_to_finish()
	DirAccess.remove_absolute(zip)  # 다 풀었거나 깨진 파일이다. 남겨 두면 다음에도 깨진 파일을 다시 쓴다
	return ok


func _download(zip: String) -> bool:
	var http := HTTPRequest.new()
	http.download_file = zip + ".part"
	http.use_threads = true
	add_child(http)
	if http.request(URL) != OK:
		return false
	var r: Array = await http.request_completed
	http.queue_free()
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		push_warning("파이썬 꾸러미를 받지 못했습니다 (결과 %d, HTTP %d)" % [r[0], r[1]])
		DirAccess.remove_absolute(zip + ".part")
		return false
	return DirAccess.rename_absolute(zip + ".part", zip) == OK


static func _extract(zip: String, target: String) -> bool:
	var reader := ZIPReader.new()
	if reader.open(zip) != OK:
		return false
	# 도중에 꺼지면 다음에 처음부터 다시 받도록, 다 풀렸다는 표시인 python.exe를 맨 나중에 쓴다
	var paths := Array(reader.get_files())
	paths.sort_custom(func(a: String, b: String) -> bool: return b.get_file() == "python.exe" and a.get_file() != "python.exe")
	for path: String in paths:
		var out := target.path_join(path).simplify_path()
		if not out.begins_with(target.simplify_path() + "/"):
			continue
		if path.ends_with("/"):
			DirAccess.make_dir_recursive_absolute(out)
			continue
		DirAccess.make_dir_recursive_absolute(out.get_base_dir())
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f == null:
			return false
		if not f.store_buffer(reader.read_file(path)):
			return false   # 디스크가 가득 찼다
	return true
