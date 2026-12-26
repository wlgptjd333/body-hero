extends Node
## 효과음. 어디서든 Sfx.play("이름")으로 낸다. 같은 이름에 파일이 여러 개면 번갈아 쓴다.
## 소리를 만든 방법과 출처: experiments/sfx/, assets/audio/sfx/CREDITS.txt

const DIR := "res://assets/audio/sfx/"
const VOICES := 14        ## 동시에 낼 수 있는 소리
const UI_GAP_MS := 40     ## 마우스와 포커스가 같은 단추에서 겹쳐 울리지 않게
## 이름: [파일 수, 크기(dB), 매번 달라지는 음높이 폭]
const SOUNDS := {
	"hit_weak": [3, -9.0, 0.05], "hit": [4, -4.0, 0.05], "hit_strong": [3, 0.0, 0.04], "counter": [1, -4.0, 0.02],
	"swing": [3, -13.0, 0.06], "swing_strong": [1, -8.0, 0.05], "miss": [1, -9.0, 0.05],
	"guard": [2, -2.0, 0.05], "guard_perfect": [1, -2.0, 0.02], "hurt": [1, -1.0, 0.04], "hurt_heavy": [1, 0.0, 0.03],
	"dodge": [1, -6.0, 0.04], "recover": [1, -6.0, 0.0], "warn_heavy": [1, -5.0, 0.0],
	"land": [1, -3.0, 0.0], "count": [1, -4.0, 0.0], "bell": [1, -7.0, 0.0], "bell_ko": [1, -8.0, 0.0], "rage": [1, -4.0, 0.0],
	"star": [1, -3.0, 0.0], "win": [1, -4.0, 0.0], "lose": [1, -4.0, 0.0],
	"ui_move": [1, -4.0, 0.0], "ui_ok": [1, -3.0, 0.0], "ui_back": [1, -4.0, 0.0], "ui_buy": [1, -4.0, 0.0], "achievement": [1, -7.0, 0.0],
}

var _streams := {}
var _voices: Array[AudioStreamPlayer] = []
var _turn := {}
var _last_ui := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for name: String in SOUNDS:
		var n: int = SOUNDS[name][0]
		_streams[name] = range(n).map(func(i: int) -> AudioStream: return load(DIR + (name if n == 1 else "%s_%d" % [name, i + 1]) + ".wav"))
	for i: int in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_voices.append(p)


func play(name: String, pitch: float = 1.0, db: float = 0.0) -> void:
	var s: Array = SOUNDS[name]
	_turn[name] = (int(_turn.get(name, -1)) + 1) % int(s[0])
	var p := _free_voice()
	p.stream = _streams[name][_turn[name]]
	p.pitch_scale = pitch * randf_range(1.0 - s[2], 1.0 + s[2])
	p.volume_db = s[1] + db
	p.set_meta("sound", name)
	p.play()


func stop(name: String) -> void:
	for p: AudioStreamPlayer in _voices:
		if p.playing and p.get_meta("sound") == name:
			p.stop()


## 단추 위로 옮겨 갔을 때. 창이 열리며 저절로 잡힌 포커스에는 소리를 내지 않는다.
func ui_move(by_mouse: bool) -> void:
	var moved := by_mouse
	for a: String in ["ui_up", "ui_down", "ui_left", "ui_right", "ui_focus_next", "ui_focus_prev"]:
		moved = moved or Input.is_action_pressed(a)
	if moved and Time.get_ticks_msec() - _last_ui >= UI_GAP_MS:
		_last_ui = Time.get_ticks_msec()
		play("ui_move")


## 노는 재생기가 없으면 가장 많이 재생된(끝나 가는) 소리를 끊는다.
func _free_voice() -> AudioStreamPlayer:
	var oldest := _voices[0]
	for p: AudioStreamPlayer in _voices:
		if not p.playing:
			return p
		if p.get_playback_position() > oldest.get_playback_position():
			oldest = p
	return oldest
