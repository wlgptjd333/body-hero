extends Node
## 웹캠 동작 인식 프로그램(tools/webcam_bridge.py)을 켜고, 꺼지면 다시 켜고, 결과를 받아 알린다.
## 씬이 바뀌거나 일시정지해도 계속 돈다. 일시정지 중의 동작을 쓸지는 받는 쪽이 정한다.

signal action(name: String, id: int)
signal guard_changed(on: bool)
signal status_changed

const PacketReader := preload("res://webcam/packet_reader.gd")
const PythonSetup := preload("res://webcam/python_setup.gd")

const PORT := 4242
const REPLY_EVERY_SEC := 1.0
const SILENT_SEC := 2.0
const EXIT_NO_CAMERA := 3
const RETRY_SEC := 5.0
const HANG_SEC := 90.0      ## 켜는 중에 이만큼 아무 말이 없으면 멈춘 것으로 보고 다시 켠다
const MAX_CRASHES := 3

const STATUS_TEXT := {
	"off": "웹캠 꺼짐",
	"installing": "웹캠 인식 준비물을 내려받는 중 (처음 한 번)",
	"loading": "웹캠 인식 켜는 중",
	"no_camera": "카메라를 찾을 수 없음",
	"no_person": "사람을 찾는 중",
	"off_center": "화면 가운데로 와 주세요",
	"ready": "인식 중",
	"failed": "웹캠 인식을 켤 수 없음 (키보드로 플레이 가능)",
	"port_busy": "다른 Body Hero가 웹캠을 쓰는 중",
}

var auto_start := true    ## 테스트에서 진짜 웹캠을 켜지 않으려고 끈다
var status := "off"
var guard := false
var pose := PackedVector2Array()
var fps := 0.0

var _reader := PacketReader.new()
var _udp := PacketPeerUDP.new()
var _pid := -1
var _crashes := 0
var _reply_left := 0.0
var _silent := 0.0
var _retry_left := -1.0
var _port_left := RETRY_SEC


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -10  # 같은 프레임에 게임보다 먼저 받는다
	listen(PORT)
	Settings.camera_changed.connect(restart)


func listen(p_port: int) -> void:
	_udp.close()
	_set_status("off" if _udp.bind(p_port, "127.0.0.1") == OK else "port_busy")


func port() -> int:
	return _udp.get_local_port()


func _exit_tree() -> void:
	stop()
	_udp.close()


func status_text() -> String:
	return STATUS_TEXT.get(status, status)


## 동작의 세기 (평소 = 1.0). 키보드 동작(번호 0)은 늘 1.0.
func power(id: int) -> float:
	return _reader.power(id) if id > 0 else 1.0


## 어깨에서 본 손의 위치 (어깨 너비 = 1, 오른쪽·아래가 +). 안 보이면 null.
func hand(side: String) -> Variant:
	if pose.size() < 7:
		return null
	var width := maxf(pose[1].distance_to(pose[2]), 0.03)
	# 화면을 거울처럼 뒤집어 처리하므로 사용자의 왼손은 MediaPipe의 오른손(16번)이다
	return (pose[6] - pose[2]) / width if side == "l" else (pose[5] - pose[1]) / width


# ── 프로그램 켜고 끄기 ──

## 아직 안 켰으면 켠다. 화면이 열릴 때마다 불러도 된다.
func ensure_started() -> void:
	if auto_start and status == "off":
		_first_start()


func restart() -> void:
	_crashes = 0
	if auto_start and status not in ["off", "installing", "port_busy"]:
		stop()
		_set_status("off")
		ensure_started()   # 파이썬을 받지 못해 멈춰 있었으면 다시 받는다


func start() -> void:
	_retry_left = -1.0
	_reader.only_sid = randi_range(1, 0x7fffffff)   # 예전 게임이 남긴 프로그램과 섞이지 않게
	var args := PackedStringArray([
		tools_dir().path_join("webcam_bridge.py"), "--exit-with-game", "--sid", str(_reader.only_sid),
		"--camera-index", str(Settings.camera_index), "--sensitivity", Settings.sensitivity,
	])
	if Settings.camera_preview:
		args.append("--preview")
	_pid = OS.create_process(python_path(), args)
	_silent = 0.0
	if _pid <= 0:
		_set_status("failed")
	elif status != "no_camera":   # 카메라를 다시 찾는 동안에는 글자가 오락가락하지 않게 둔다
		_set_status("loading")


func stop() -> void:
	if _pid > 0 and OS.is_process_running(_pid):
		OS.kill(_pid)
	_pid = -1
	_reader.only_sid = 0
	_retry_left = -1.0
	_clear_input()


func _first_start() -> void:
	if not PythonSetup.needed(tools_dir(), _own_python()):
		start()
		return
	_set_status("installing")
	var setup := PythonSetup.new()
	add_child(setup)
	var ok: bool = await setup.install(tools_dir().path_join("python_embed"))
	setup.queue_free()
	_set_status("off")
	if ok:
		start()
	else:
		_set_status("failed")


static func tools_dir() -> String:
	var beside_exe := OS.get_executable_path().get_base_dir().path_join("tools")
	return beside_exe if FileAccess.file_exists(beside_exe.path_join("webcam_bridge.py")) else ProjectSettings.globalize_path("res://tools")


static func python_path() -> String:
	var own := _own_python()
	return own if own != "" else "python.exe" if OS.get_name() == "Windows" else "python3"


## 게임과 함께 온 파이썬 → BODY_HERO_PYTHON_EXE → tools/venv_ml. 없으면 "".
static func _own_python() -> String:
	var win := OS.get_name() == "Windows"
	for p: String in [
		tools_dir().path_join("python_embed/python.exe" if win else "python_embed/bin/python3"),
		OS.get_environment("BODY_HERO_PYTHON_EXE"),
		tools_dir().path_join("venv_ml/Scripts/python.exe" if win else "venv_ml/bin/python"),
	]:
		if p != "" and FileAccess.file_exists(p):
			return p
	return ""


# ── 매 프레임 ──

func _process(delta: float) -> void:
	_silent += delta
	while _udp.is_bound() and _udp.get_available_packet_count() > 0:
		_receive(_udp.get_packet())
	_reply_left -= delta
	if _reply_left <= 0.0 and _silent < SILENT_SEC and _udp.get_packet_port() > 0:
		# 이 답장이 끊기면 웹캠 프로그램이 스스로 꺼진다
		_reply_left = REPLY_EVERY_SEC
		_udp.set_dest_address(_udp.get_packet_ip(), _udp.get_packet_port())
		_udp.put_packet("ok".to_utf8_buffer())
	if _silent > SILENT_SEC and status in ["ready", "no_person", "off_center"]:
		_clear_input()
		_set_status("loading" if _pid > 0 else "off")
	_watch_process(delta)
	_watch_port(delta)


func _receive(bytes: PackedByteArray) -> void:
	var was_guarding := _reader.guard
	var actions: Variant = _reader.read(bytes)
	if _reader.stranger:   # 예전 게임이 남긴 프로그램이 카메라를 쥐고 있다. 바로 끄게 한다
		_udp.set_dest_address(_udp.get_packet_ip(), _udp.get_packet_port())
		_udp.put_packet("bye".to_utf8_buffer())
	if actions == null:
		return
	_silent = 0.0
	pose = _reader.pose
	fps = _reader.fps
	guard = _reader.guard
	if not (status == "no_camera" and _reader.status == "loading"):
		_set_status(_reader.status)
	if _reader.status == "ready":
		_crashes = 0
	if guard != was_guarding:
		guard_changed.emit(guard)
	for a: Array in actions:
		action.emit(a[1], a[0])


## 다른 Body Hero가 꺼지면 그때부터 웹캠을 쓴다.
func _watch_port(delta: float) -> void:
	if status != "port_busy" or not auto_start:
		return
	_port_left -= delta
	if _port_left <= 0.0:
		_port_left = RETRY_SEC
		listen(PORT)
		ensure_started()


func _watch_process(delta: float) -> void:
	if _pid > 0 and _silent > HANG_SEC:
		OS.kill(_pid)
		_silent = 0.0
	if _pid > 0 and not OS.is_process_running(_pid):
		var code := OS.get_process_exit_code(_pid)
		_pid = -1
		_clear_input()
		if code == EXIT_NO_CAMERA:
			_set_status("no_camera")
			_retry_left = RETRY_SEC
			return
		_crashes += 1
		push_warning("웹캠 인식 프로그램이 꺼졌습니다 (코드 %d, %d번째)" % [code, _crashes])
		if _crashes < MAX_CRASHES:
			_retry_left = 1.0
			_set_status("loading")
		else:
			_set_status("failed")
	if _retry_left > 0.0:
		_retry_left -= delta
		if _retry_left <= 0.0:
			start()


func _clear_input() -> void:
	pose = PackedVector2Array()
	_reader.guard = false
	if guard:
		guard = false
		guard_changed.emit(false)


func _set_status(s: String) -> void:
	if s != status:
		status = s
		status_changed.emit()
