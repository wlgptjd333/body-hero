extends RefCounted
## 연결된 카메라 번호 찾기. 파이썬이 하나씩 열어 보느라 몇 초 걸려서 다른 스레드에서 돌린다.


static func run(tree: SceneTree) -> Array:
	var link := tree.root.get_node("WebcamLink")
	var thread := Thread.new()
	thread.start(_ask.bind(link.python_path(), link.tools_dir().path_join("list_cameras.py")))
	while thread.is_alive():
		await tree.process_frame
	return thread.wait_to_finish()


static func _ask(python: String, script: String) -> Array:
	var out: Array = []
	OS.execute(python, [script], out)
	return parse("" if out.is_empty() else out[0])


static func parse(text: String) -> Array:
	var found: Array = []
	for l: String in text.split("\n"):
		if l.strip_edges().is_valid_int():
			found.append(int(l))
	return found
