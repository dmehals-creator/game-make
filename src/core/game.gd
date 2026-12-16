extends Node
## 전역(자동 로드 Game): 색, 글꼴, 입력 지도, 설정, 히트스톱·화면 흔들림, 소리, 시험 옵션

# ---------- 색 (docs/design.md 8절) ----------
const PAPER := Color("#EFE6D2")
const INK := Color("#1E1C1A")
const INK2 := Color("#3A3632")
const INK3 := Color("#6B645B")
const INK4 := Color("#A39A8C")
const HAN := Color("#B3261E")
const CHU := Color("#2F6F62")
const ZHAO := Color("#F4F1E8")
const QIN := Color("#151515")
const GOLD := Color("#C9A227")
const BLOOD := Color("#8E1B14")

var font_body: FontVariation
var font_bold: FontVariation
var font_title: FontVariation
var font_brush: FontFile

var args := PackedStringArray()
var settings := {"blood": true, "shake": true, "volume": 0.8}
var hero_id := "hanxin"
var last_result := {}
var pad := false
var shake := 0.0
var _hitstop := 0.0
var _slow_t := 0.0
var _slow_scale := 1.0
var _sfx: Dictionary = {}
var _players: Array = []
var _music: AudioStreamPlayer
var _music_name := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	args = OS.get_cmdline_user_args()
	var noto: FontFile = load("res://assets/fonts/NotoSerifKR-VF.ttf")
	font_body = _weight(noto, 500)
	font_bold = _weight(noto, 800)
	font_title = _weight(noto, 900)
	font_brush = load("res://assets/fonts/NanumBrushScript-Regular.ttf")
	_setup_input()
	_load_sfx()
	_music = AudioStreamPlayer.new()
	add_child(_music)
	for i in 24:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)


func _weight(base: FontFile, w: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = base
	f.variation_opentype = {"wght": w}
	return f


# ---------- 시험 옵션 ----------
func has_arg(a: String) -> bool:
	return a in args


func arg_value(a: String, fallback: String = "") -> String:
	var i := args.find(a)
	if i >= 0 and i + 1 < args.size():
		return args[i + 1]
	return fallback


# ---------- 히트스톱과 화면 흔들림 ----------
func hitstop(sec: float) -> void:
	_hitstop = maxf(_hitstop, sec)


## 잠깐 느리게(실제 시간 sec 동안 scale 배속)
func slowmo(scale: float, sec: float) -> void:
	_slow_scale = scale
	_slow_t = maxf(_slow_t, sec)


func reset_time() -> void:
	_hitstop = 0.0
	_slow_t = 0.0
	Engine.time_scale = 1.0


func add_shake(v: float) -> void:
	if settings.shake:
		shake = maxf(shake, v)


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.0001)
	if get_tree().paused:
		return
	_hitstop = maxf(0.0, _hitstop - real)
	_slow_t = maxf(0.0, _slow_t - real)
	if _hitstop > 0.0:
		Engine.time_scale = 0.06
	elif _slow_t > 0.0:
		Engine.time_scale = _slow_scale
	else:
		Engine.time_scale = 1.0


# ---------- 입력 ----------
func _setup_input() -> void:
	var keys := {
		"move_left": [KEY_A], "move_right": [KEY_D], "move_up": [KEY_W], "move_down": [KEY_S],
		"light": [KEY_J], "heavy": [KEY_K], "dodge": [KEY_SPACE], "guard": [KEY_SHIFT],
		"ultimate": [KEY_Q], "command": [KEY_TAB], "lock": [KEY_F], "interact": [KEY_E],
		"cmd_charge": [KEY_1], "cmd_hold": [KEY_2], "cmd_follow": [KEY_3], "cmd_volley": [KEY_4],
		"pause": [KEY_ESCAPE], "ui_ok": [KEY_ENTER],
	}
	var pads := {
		"light": [JOY_BUTTON_X], "heavy": [JOY_BUTTON_Y], "dodge": [JOY_BUTTON_A], "guard": [JOY_BUTTON_B],
		"ultimate": [JOY_BUTTON_RIGHT_SHOULDER], "interact": [JOY_BUTTON_LEFT_SHOULDER], "lock": [JOY_BUTTON_RIGHT_STICK],
		"cmd_charge": [JOY_BUTTON_DPAD_UP], "cmd_hold": [JOY_BUTTON_DPAD_DOWN], "cmd_follow": [JOY_BUTTON_DPAD_LEFT],
		"cmd_volley": [JOY_BUTTON_DPAD_RIGHT], "pause": [JOY_BUTTON_START],
	}
	var axes := {
		"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
		"move_up": [JOY_AXIS_LEFT_Y, -1.0], "move_down": [JOY_AXIS_LEFT_Y, 1.0],
		"cam_left": [JOY_AXIS_RIGHT_X, -1.0], "cam_right": [JOY_AXIS_RIGHT_X, 1.0],
		"cam_up": [JOY_AXIS_RIGHT_Y, -1.0], "cam_down": [JOY_AXIS_RIGHT_Y, 1.0],
		"command": [JOY_AXIS_TRIGGER_LEFT, 1.0],
	}
	var mouse := {"light": MOUSE_BUTTON_LEFT, "heavy": MOUSE_BUTTON_RIGHT}
	var names := {}
	for d in [keys, pads, axes, mouse]:
		for a in d:
			names[a] = true
	for a in names:
		if InputMap.has_action(a):
			InputMap.erase_action(a)
		InputMap.add_action(a, 0.2)
		if keys.has(a):
			for k in keys[a]:
				var ev := InputEventKey.new()
				ev.physical_keycode = k
				InputMap.action_add_event(a, ev)
		if pads.has(a):
			for b in pads[a]:
				var jb := InputEventJoypadButton.new()
				jb.button_index = b
				InputMap.action_add_event(a, jb)
		if axes.has(a):
			var jm := InputEventJoypadMotion.new()
			jm.axis = axes[a][0]
			jm.axis_value = axes[a][1]
			InputMap.action_add_event(a, jm)
		if mouse.has(a):
			var mb := InputEventMouseButton.new()
			mb.button_index = mouse[a]
			InputMap.action_add_event(a, mb)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		pad = true
	elif event is InputEventJoypadMotion:
		if absf(event.axis_value) > 0.5:
			pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		pad = false


## 버튼 이름(키보드·패드 자동 전환)
func button_name(action: String) -> String:
	var k := {"light": "J·좌클릭", "heavy": "K·우클릭", "dodge": "Space", "guard": "Shift", "ultimate": "Q",
		"command": "Tab", "interact": "E", "cmd_charge": "1", "cmd_hold": "2", "cmd_follow": "3", "cmd_volley": "4", "lock": "F"}
	var p := {"light": "X", "heavy": "Y", "dodge": "A", "guard": "B", "ultimate": "RB",
		"command": "LT", "interact": "LB", "cmd_charge": "↑", "cmd_hold": "↓", "cmd_follow": "←", "cmd_volley": "→", "lock": "R3"}
	var d: Dictionary = p if pad else k
	return d.get(action, action)


# ---------- 소리 ----------
func _load_sfx() -> void:
	var dir := DirAccess.open("res://assets/audio/sfx")
	if dir == null:
		return
	for f in dir.get_files():
		var base := f.trim_suffix(".import")
		if base.ends_with(".wav") or base.ends_with(".ogg"):
			var key := base.get_basename()
			if not _sfx.has(key):
				_sfx[key] = load("res://assets/audio/sfx/" + base)


## 효과음. name은 파일 이름(확장자 빼고). 같은 이름_1, _2 … 가 있으면 무작위로 고른다.
func sfx(name: String, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	var cands := []
	for k in _sfx:
		if k == name or (k.begins_with(name + "_") and k.substr(name.length() + 1).is_valid_int()):
			cands.append(k)
	if cands.is_empty():
		return
	var stream: AudioStream = _sfx[cands[randi() % cands.size()]]
	for p in _players:
		var ap: AudioStreamPlayer = p
		if not ap.playing:
			ap.stream = stream
			ap.volume_db = vol_db + linear_to_db(maxf(0.001, settings.volume))
			ap.pitch_scale = pitch * randf_range(0.94, 1.06)
			ap.play()
			return


## 음악(되풀이). 같은 곡이면 그대로 둔다.
func music(name: String, vol_db: float = -6.0, loop: bool = true) -> void:
	if name == _music_name and _music.playing:
		return
	_music_name = name
	if name == "":
		_music.stop()
		return
	var st = load("res://assets/audio/music/%s.wav" % name)
	if st is AudioStreamWAV:
		var w: AudioStreamWAV = st
		if loop:
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			w.loop_begin = 0
			w.loop_end = w.data.size() / 2
		else:
			w.loop_mode = AudioStreamWAV.LOOP_DISABLED
	_music.stream = st
	_music.volume_db = vol_db + linear_to_db(maxf(0.001, settings.volume))
	_music.play()
