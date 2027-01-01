extends Node
## 전역(자동 로드 Game): 색, 글꼴, 입력 지도, 설정, 히트스톱·화면 흔들림, 소리, 시험 옵션

## 시험판 이름(처음 화면 맨 아래). 빌드 워크플로의 STAGE · STAGE_TITLE과 같아야 한다 — 다르면 빌드가 멈춘다
const STAGE := "M4-11"
const STAGE_TITLE := "공성과 수성의 꾀"

# ---------- 색 (docs/design.md 8절) ----------
const PAPER := Color("#EFE6D2")
const INK := Color("#1E1C1A")
const INK2 := Color("#3A3632")
const INK3 := Color("#6B645B")
const INK4 := Color("#A39A8C")
const HAN := Color("#B3261E")
## 이 싸움에서 우리 군대의 색(한은 붉은색, 항우의 초는 푸른색) — battle.gd가 정한다
var ours := HAN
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
var settings := {"hit_stop": 1, "hitch": "", "blood": true, "shake": true, "volume": 0.8, "voice": 1.0, "difficulty": 1, "seen_prologue": false, "seen_prologue_hanzhong_end": false, "bags": {}, "seen": {}, "seen_prologue_xingyang": false, "seen_prologue_xingyang_end": false,
	"fullscreen": true, "quality": 0, "auto_quality": 0, "auto_told": 0, "gpu": "", "look": 2, "zoom": 8.0, "knows": {}}
const DIFFICULTY_NAMES := ["쉬움", "보통", "어려움"]
const SETTINGS_PATH := "user://settings.cfg"
## 등급(이긴 판만): 이 점수를 넘으면 갑·을, 아니면 병. 진 판은 정.
## 12/16 봇 30판(공격을 쉬지 않는 봇) 259~358점, 가운데 305 → 봇은 대개 을.
## 갑은 받아치기·아군 지키기·덜 맞기가 더해져야 나온다.
const GRADE_A := 340
const GRADE_B := 250
## 난이도별 최고 점수(이긴 판만, 설정 파일의 records 칸에 저장)
var best_scores := [0, 0, 0]
var hero_id := "hanxin"
var last_result := {}
## 천하 지도의 상태(지도 화면과 전투 장면을 오가는 동안 들고 다님)
var world: World = null
## 지도에서 직접 싸우러 들어간 전투의 설정(비어 있으면 정형 전장 연습)
var battle_setup: Dictionary = {}
## 천하 지도의 3D 그림이 다 만들어졌는가(시험 사진용)
var map_ready := false
var pad := false
var pad_id := 0
var shake := 0.0
var _slow_t := 0.0
var _slow_scale := 1.0
var _sfx: Dictionary = {}
var _players: Array = []
var _music: AudioStreamPlayer
var _music_name := ""
var _music_vol := 0.0
## F3: 화면 속도(초당 그리는 장수) 표시. 운영자 PC에서 끊김을 잴 때 쓴다.
var _fps_label: Label
var _fps_acc := 0.0
var _fade_tw: Tween


## 줄을 바꿀 때 낱말 가운데를 끊지 않는다("이/리 오게"가 아니라 "/이리 오게"). ICU의 한국어 줄바꿈 규칙(lw=phrase)
func _keep_words(n: Node) -> void:
	if n is Label or n is RichTextLabel:
		n.language = "ko@lw=phrase"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().set_auto_accept_quit(false)
	get_tree().node_added.connect(_keep_words)
	args = OS.get_cmdline_user_args()
	var noto: FontFile = load("res://assets/fonts/NotoSerifKR-VF.ttf")
	font_body = _weight(noto, 500)
	font_bold = _weight(noto, 800)
	font_title = _weight(noto, 900)
	font_brush = load("res://assets/fonts/NanumBrushScript-Regular.ttf")
	_setup_input()
	_load_sfx()
	for bn in ["Music", "Voice"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bn)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	# 큰 소리가 한꺼번에 겹쳐도 깨지지 않게(12/22 싸움 소리를 녹음해 재 보니 큰 타격이 겹칠 때 넘침)
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.6
	lim.release = 0.15
	AudioServer.add_bus_effect(0, lim)
	load_settings()
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)
	_voice = AudioStreamPlayer.new()
	_voice.bus = "Voice"
	add_child(_voice)
	_voice.finished.connect(_voice_end)
	_din = AudioStreamPlayer.new()
	_din.volume_db = -60.0
	add_child(_din)
	_air = AudioStreamPlayer.new()
	_air.volume_db = -60.0
	add_child(_air)
	var fl := CanvasLayer.new()
	fl.layer = 100
	add_child(fl)
	_fps_label = Label.new()
	_fps_label.visible = false
	_fps_label.position = Vector2(12, 8)
	_fps_label.add_theme_font_override("font", font_bold)
	_fps_label.add_theme_font_size_override("font_size", 20)
	_fps_label.add_theme_color_override("font_color", Color(1, 0.95, 0.8))
	_fps_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_fps_label.add_theme_constant_override("outline_size", 6)
	fl.add_child(_fps_label)
	# 게임 바깥 일을 알리는 종이 쪽지(위쪽 가운데)
	_note_label = Label.new()
	_note_label.visible = false
	_note_label.add_theme_font_override("font", font_bold)
	_note_label.add_theme_font_size_override("font_size", 24)
	_note_label.add_theme_color_override("font_color", INK)
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color(PAPER, 0.95)
	paper.border_color = INK2
	paper.set_border_width_all(2)
	paper.set_corner_radius_all(4)
	paper.set_content_margin_all(12)
	paper.content_margin_left = 22
	paper.content_margin_right = 22
	_note_label.add_theme_stylebox_override("normal", paper)
	fl.add_child(_note_label)
	_note_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_note_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_note_label.offset_top = 134
	apply_window()
	for i in 24:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_players.append(p)


func _weight(base: FontFile, w: int, extra := true) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = base
	# 이름("wght")을 그대로 쓰면 조용히 무시되어 가장 가는 획(200)으로 나온다 → 숫자 꼬리표로
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
	if extra:
		# 본 글꼴에 없는 한자 셋(濰·眜·賨). 새 한자를 쓰면 tools/check_glyphs.py로 확인
		f.fallbacks = [_weight(load("res://assets/fonts/NotoSerifCJK-extra-VF.ttf"), w, false)]
	return f


# ---------- 시험 옵션 ----------
## 이 색 위에 쓰는 글자의 색: 밝은 바탕에는 먹, 어두운 바탕에는 종이
static func over(c: Color) -> Color:
	return INK if c.srgb_to_linear().get_luminance() > 0.33 else PAPER


## 나라의 색으로 종이 위에 글씨를 쓸 때: 밝은 색(제의 누런빛, 은의 분홍)은 읽힐 만큼 진하게
static func on_paper(c: Color) -> Color:
	for i in 12:
		if (0.80 + 0.05) / (c.srgb_to_linear().get_luminance() + 0.05) >= 4.2:
			break
		c = c.darkened(0.08)
	return c


func has_arg(a: String) -> bool:
	return a in args


func arg_value(a: String, fallback: String = "") -> String:
	var i := args.find(a)
	if i >= 0 and i + 1 < args.size():
		return args[i + 1]
	return fallback


# ---------- 타격 멈춤과 화면 흔들림 ----------
## 타격 멈춤은 온 세상이 아니라 때린 몸과 맞은 몸만(battle.gd의 stop) — 온 세상을 멈추면 끊긴 것처럼 보인다(12/30)
const STOP_K := [0.0, 1.0, 1.7]
const STOP_NAMES := ["끔", "약하게", "세게"]


func stop_k() -> float:
	return STOP_K[clampi(int(settings.hit_stop), 0, 2)]


## 잠깐 느리게(실제 시간 sec 동안 scale 배속)
func slowmo(scale: float, sec: float) -> void:
	_slow_scale = scale
	_slow_t = maxf(_slow_t, sec)


func reset_time() -> void:
	_slow_t = 0.0
	Engine.time_scale = 1.0


func add_shake(v: float) -> void:
	if settings.shake:
		shake = maxf(shake, v)
		# 게임패드도 함께 떤다: 약공격은 작은 모터만 톡, 강공격부터 큰 모터까지
		if pad and v >= 0.25:
			Input.start_joy_vibration(pad_id, clampf(v * 0.35, 0.1, 0.65), clampf((v - 0.45) * 0.6, 0.0, 0.85), 0.05 + minf(v, 2.0) * 0.1)


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.0001)
	_duck_music(real)
	_din_tick(real)
	_air_tick(real)
	_speed_tick(real)
	if _fps_label.visible:
		_fps_acc += real
		if _fps_acc > 0.5:
			_fps_acc = 0.0
			_fps_label.text = "초당 %d장 · %s · 그림 품질 %s" % [Engine.get_frames_per_second(), RenderingServer.get_video_adapter_name(), QUALITY_NAMES[quality_level() + 1]]
	if get_tree().paused:
		return
	_slow_t = maxf(0.0, _slow_t - real)
	if _slow_t > 0.0:
		Engine.time_scale = _slow_scale
	else:
		Engine.time_scale = 1.0


# ---------- 입력 ----------
func _setup_input() -> void:
	var keys := {
		"move_left": [KEY_A], "move_right": [KEY_D], "move_up": [KEY_W], "move_down": [KEY_S],
		"light": [KEY_J], "heavy": [KEY_K], "dodge": [KEY_SPACE], "guard": [KEY_SHIFT],
		"ultimate": [KEY_Q], "lock": [KEY_F], "interact": [KEY_E], "chance": [KEY_E],
		"cmd_view": [KEY_TAB], "stratagem": [KEY_R],
		"cmd_charge": [KEY_1], "cmd_hold": [KEY_2], "cmd_follow": [KEY_3], "cmd_volley": [KEY_4],
		"ally_1": [KEY_Z], "ally_2": [KEY_X], "ally_3": [KEY_C],
		"pause": [KEY_ESCAPE], "ui_ok": [KEY_ENTER],
		# 천하 지도: 땅 고르기(왼쪽·오른쪽 차례), 달을 넘기기, 온 천하 ↔ 앞줄, 지도 밀기
		"map_prev": [KEY_Q], "map_next": [KEY_E], "map_end": [KEY_N], "map_wide": [KEY_M],
		"pan_left": [KEY_A], "pan_right": [KEY_D], "pan_up": [KEY_W], "pan_down": [KEY_S],
	}
	var pads := {
		"light": [JOY_BUTTON_X], "heavy": [JOY_BUTTON_Y], "dodge": [JOY_BUTTON_A], "guard": [JOY_BUTTON_B],
		"ultimate": [JOY_BUTTON_RIGHT_SHOULDER], "interact": [JOY_BUTTON_LEFT_SHOULDER], "lock": [JOY_BUTTON_RIGHT_STICK],
		"cmd_charge": [JOY_BUTTON_DPAD_UP], "cmd_hold": [JOY_BUTTON_DPAD_DOWN], "cmd_follow": [JOY_BUTTON_DPAD_LEFT],
		"cmd_volley": [JOY_BUTTON_DPAD_RIGHT], "pause": [JOY_BUTTON_START],
		"cmd_view": [JOY_BUTTON_LEFT_SHOULDER], "stratagem": [JOY_BUTTON_LEFT_STICK],
		"map_prev": [JOY_BUTTON_LEFT_SHOULDER], "map_next": [JOY_BUTTON_RIGHT_SHOULDER], "map_end": [JOY_BUTTON_BACK],
		"map_wide": [JOY_BUTTON_RIGHT_STICK],
	}
	var axes := {
		"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
		"move_up": [JOY_AXIS_LEFT_Y, -1.0], "move_down": [JOY_AXIS_LEFT_Y, 1.0],
		"cam_left": [JOY_AXIS_RIGHT_X, -1.0], "cam_right": [JOY_AXIS_RIGHT_X, 1.0],
		"cam_up": [JOY_AXIS_RIGHT_Y, -1.0], "cam_down": [JOY_AXIS_RIGHT_Y, 1.0],
		"pan_left": [JOY_AXIS_RIGHT_X, -1.0], "pan_right": [JOY_AXIS_RIGHT_X, 1.0],
		"pan_up": [JOY_AXIS_RIGHT_Y, -1.0], "pan_down": [JOY_AXIS_RIGHT_Y, 1.0],
		"command": [JOY_AXIS_TRIGGER_LEFT, 1.0], "chance": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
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
				InputMap.action_add_event(a, _pad_button(b))
		if axes.has(a):
			var jm := InputEventJoypadMotion.new()
			jm.device = -1
			jm.axis = axes[a][0]
			jm.axis_value = axes[a][1]
			InputMap.action_add_event(a, jm)
		if mouse.has(a):
			var mb := InputEventMouseButton.new()
			mb.button_index = mouse[a]
			InputMap.action_add_event(a, mb)
	# 창의 단추: 엔진의 기본에는 게임패드의 A(누르기)와 B(닫기)가 들어 있지 않다
	InputMap.action_add_event("ui_accept", _pad_button(JOY_BUTTON_A))
	InputMap.action_add_event("ui_cancel", _pad_button(JOY_BUTTON_B))


## 몇 번째 게임패드든 알아듣게
func _pad_button(b: int) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = -1
	e.button_index = b as JoyButton
	return e


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F3:
		_fps_label.visible = not _fps_label.visible
		_fps_acc = 1.0
		_fps_label.text = "초당 …장"
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_F11 or event.physical_keycode == KEY_ENTER and event.alt_pressed):
		toggle_fullscreen()
		get_viewport().set_input_as_handled()
	if event is InputEventJoypadButton:
		pad = true
		pad_id = event.device
	elif event is InputEventJoypadMotion:
		if absf(event.axis_value) > 0.5:
			pad = true
			pad_id = event.device
	elif event is InputEventKey or event is InputEventMouseButton:
		pad = false


## 지도에서 땅을 고를 때 쓰는 단추
func pick_keys() -> String:
	return "LB·RB 옮기기 · A 고르기 · B 그만두기" if pad else "Q·E 옮기기 · Enter 고르기 · Esc 그만두기"


## 버튼 이름(키보드·패드 자동 전환)
func button_name(action: String) -> String:
	var k := {"light": "J·좌클릭", "heavy": "K·우클릭", "dodge": "Space", "guard": "Shift", "ultimate": "Q",
		"cmd_view": "Tab", "stratagem": "R", "interact": "E", "chance": "E", "cmd_charge": "1", "cmd_hold": "2", "cmd_follow": "3", "cmd_volley": "4", "lock": "F",
		"ally_1": "Z", "ally_2": "X", "ally_3": "C"}
	var p := {"light": "X", "heavy": "Y", "dodge": "A", "guard": "B", "ultimate": "RB",
		"command": "LT", "cmd_view": "LB", "stratagem": "L3", "interact": "LB", "chance": "RT", "cmd_charge": "↑", "cmd_hold": "↓", "cmd_follow": "←", "cmd_volley": "→", "lock": "R3",
		"ally_1": "LT+X", "ally_2": "LT+Y", "ally_3": "LT+B"}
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
			if not key in ["din", "rain", "wind"] and not _sfx.has(key):      # 되풀이해 까는 소리는 따로 튼다
				_sfx[key] = load("res://assets/audio/sfx/" + base)


# ---------- 설정: 바꾸면 바로 저장하고, 다음에 켤 때 불러온다 ----------
func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK or cf.load(SETTINGS_PATH + ".tmp") == OK:      # .tmp: 제자리에 앉히다 꺼진 것
		for k in settings.keys():
			var v = cf.get_value("settings", k, settings[k])
			if typeof(v) == typeof(settings[k]):
				settings[k] = v
		for i in 3:
			best_scores[i] = maxi(0, int(cf.get_value("records", "best_%d" % i, 0)))
		var ts = cf.get_value("records", "tales", {})
		if ts is Dictionary:
			for k in ts:
				if ts[k] is Array and ts[k].size() == 2:
					tales[String(k)] = [int(ts[k][0]), String(ts[k][1])]
	settings.difficulty = clampi(int(arg_value("--difficulty", str(settings.difficulty))), 0, 2)
	settings.volume = clampf(float(settings.volume), 0.0, 1.0)
	settings.voice = clampf(float(settings.voice), 0.0, 1.0)
	_guess_quality()
	settings.auto_quality = maxi(_gpu_floor, int(settings.auto_quality) - 1)      # 지난번에 낮췄으면 한 단계 위에서 다시 재 본다
	settings.quality = clampi(int(arg_value("--quality", str(settings.quality))), 0, 3)
	settings.look = clampi(int(settings.look), 0, 4)
	settings.zoom = clampf(float(settings.zoom), ZOOM_MIN, ZOOM_MAX)
	apply_volume()


func save_settings() -> void:
	var cf := ConfigFile.new()
	for k in settings.keys():
		cf.set_value("settings", k, settings[k])
	for i in 3:
		cf.set_value("records", "best_%d" % i, best_scores[i])
	cf.set_value("records", "tales", tales)
	if cf.save(SETTINGS_PATH + ".tmp") == OK:
		World.settle(SETTINGS_PATH)


func grade_for(score: float, win: bool) -> String:
	return grade_by(score, win, [GRADE_A, GRADE_B])


func grade_by(score: float, win: bool, at: Array) -> String:
	if not win:
		return "정"
	return "갑" if score > at[0] else ("을" if score > at[1] else "병")


## 열전 싸움마다 난이도마다의 최고 점수와 등급: {"julu/1": [점수, 등급]}. 새 기록이면 저장한다. 지난 기록([점수, 등급], 없으면 빈 배열)을 돌려준다.
var tales := {}

func submit_tale(id: String, difficulty: int, score: int, grade: String) -> Array:
	var k := "%s/%d" % [id, clampi(difficulty, 0, 2)]
	var prev: Array = tales.get(k, [])
	if prev.is_empty() or score > int(prev[0]):
		tales[k] = [score, grade]
		if args.is_empty():
			save_settings()
	return prev


## 그 싸움에서 여태 받은 가장 높은 등급과 그 난이도: [등급, 난이도]. 없으면 빈 배열
func best_tale(id: String) -> Array:
	var best := []
	for d in 3:
		var r: Array = tales.get("%s/%d" % [id, d], [])
		if id == "" and int(best_scores[d]) > 0:
			r = [best_scores[d], grade_for(float(best_scores[d]), true)]      # 정형 전투는 점수만 따로 남긴다
		if not r.is_empty() and (best.is_empty() or "갑을병".find(r[1]) <= "갑을병".find(best[0])):
			best = [r[1], d]
	return best


## 이긴 판의 점수를 그 난이도의 최고 기록과 견주고, 넘으면 저장한다. 지난 최고 점수(없으면 0)를 돌려준다.
func submit_score(score: int, difficulty: int) -> int:
	var d := clampi(difficulty, 0, 2)
	var prev: int = best_scores[d]
	if score > prev:
		best_scores[d] = score
		save_settings()
	return prev


## 소리 크기는 전체(Master) 버스에 건다
func apply_volume() -> void:
	var v: float = settings.volume
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(0, v <= 0.001)
	var vb := AudioServer.get_bus_index("Voice")
	if vb >= 0:
		var vv: float = settings.voice
		AudioServer.set_bus_volume_db(vb, linear_to_db(maxf(vv, 0.0001)))
		AudioServer.set_bus_mute(vb, vv <= 0.001)


# ---------- 전체 화면과 그림 품질 ----------
## 그림 품질: 입체 그림을 그리는 크기의 몫(FSR로 키움) · 구석 그늘 · 그림자 결 · 풀. 글과 단추는 언제나 화면 크기 그대로 또렷하게 그린다.
const QUALITY_NAMES := ["알아서", "높음", "보통", "낮음"]
const QUALITY := [
	{"scale": 1.0, "ssao": true, "shadow": 4096, "grass": 1.0, "near": 26.0, "sun": 110.0},      # near = 이 거리(미터) 안의 병사는 자세한 모델 · sun = 해 그림자가 보이는 거리
	{"scale": 0.8, "ssao": true, "shadow": 2048, "grass": 0.65, "near": 21.0, "sun": 80.0},
	{"scale": 0.64, "ssao": false, "shadow": 1024, "grass": 0.4, "near": 16.0, "sun": 55.0}]
const SMOOTH_FPS := 42.0        # 이보다 느린 때가 5초쯤 이어지면 '알아서'가 한 단계 낮춘다
signal quality_changed
var _watch: Node = null         # 지금 입체 그림을 그리는 장면(전투·천하 지도). 없으면 재지 않는다
var _note_label: Label
var _note_t := 0.0
var _speed_wait := 4.0
var _speed_t := 0.0
var _speed_n := 0
var _slow_seen := 0
var _long_seen := 0


## 시험 옵션 없이 켰을 때만(사진 크기를 지킨다)
func apply_window() -> void:
	if not args.is_empty() or DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


func toggle_fullscreen() -> void:
	settings.fullscreen = not settings.fullscreen
	save_settings()
	apply_window()


func fullscreen_text() -> String:
	return "전체 화면: " + ("켬" if settings.fullscreen else "끔")


## 그래픽카드를 보고 처음 품질을 고른다(느린 PC에서 첫 싸움부터 끊기지 않게, 12/30). 바뀐 카드면 다시 고른다
var _gpu_floor := 0

func _guess_quality() -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().is_empty():
		return
	var name := RenderingServer.get_video_adapter_name()
	var kind := RenderingServer.get_video_adapter_type()
	# 본체에 든 내장 그래픽은 '보통'에서, 그래픽카드가 없으면 '낮음'에서 시작한다. 그래도 느리면 '알아서'가 더 낮춘다
	var first := 1 if kind == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU else (2 if kind == RenderingDevice.DEVICE_TYPE_CPU else 0)
	_gpu_floor = first
	if String(settings.gpu) != name:
		settings.gpu = name
		settings.auto_quality = first
		settings.auto_told = first


## 0 높음 · 1 보통 · 2 낮음
func quality_level() -> int:
	return clampi(int(settings.quality) - 1 if int(settings.quality) > 0 else int(settings.auto_quality), 0, 2)


func quality_text() -> String:
	var q := int(settings.quality)
	return "그림 품질: " + ("알아서(지금 %s)" % QUALITY_NAMES[quality_level() + 1] if q == 0 else QUALITY_NAMES[q])


func next_quality() -> String:
	settings.quality = (int(settings.quality) + 1) % QUALITY_NAMES.size()
	settings.auto_quality = _gpu_floor
	settings.auto_told = _gpu_floor
	_speed_reset(4.0)
	save_settings()
	quality_changed.emit()
	return quality_text()


## 이 화면의 입체 그림을 지금 품질에 맞춘다(전투·지도가 처음과 quality_changed 때 부름). px = 화면 세로 점 수
func fit_view(vp: Viewport, px: float, env: Environment, grass: MultiMesh = null) -> void:
	var q: Dictionary = QUALITY[quality_level()]
	# 4K처럼 점이 아주 촘촘한 화면은 세로 1440점까지만 그려서 키운다
	var k: float = float(q.scale) * minf(1.0, 1440.0 / maxf(px, 1.0))
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if k < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = k
	env.ssao_enabled = q.ssao
	if env.has_meta("glow"):
		env.glow_enabled = q.ssao          # 번짐도 '낮음'에서는 끈다
	RenderingServer.directional_shadow_atlas_set_size(int(q.shadow), true)
	if grass != null:
		grass.visible_instance_count = int(grass.instance_count * float(q.grass))


## 이 장면이 떠 있는 동안 화면 속도를 잰다
func watch_speed(scene: Node) -> void:
	_watch = scene
	_speed_reset(4.0)


func _speed_reset(wait: float) -> void:
	_speed_wait = wait
	_speed_t = 0.0
	_speed_n = 0
	_slow_seen = 0


## '알아서': 2초 반마다 초당 장수를 재어, 두 번 잇따라 느리면 한 단계 낮춘다. 불러오는 동안의 멈칫은 세지 않는다
func _speed_tick(real: float) -> void:
	if _note_t > 0.0:
		_note_t -= real
		_note_label.visible = _note_t > 0.0
		_note_label.modulate.a = clampf(_note_t, 0.0, 1.0)
	if int(settings.quality) != 0 or quality_level() >= 2 or not is_instance_valid(_watch) or not _watch.is_inside_tree() or not args.is_empty():
		return
	# 한두 장이 오래 걸리는 것은 불러오는 멈칫이지만, 잇따르면 정말 느린 것이다
	_long_seen = _long_seen + 1 if real > 0.3 else 0
	if get_tree().paused or (_long_seen > 0 and _long_seen < 6) or not get_window().has_focus():
		_speed_reset(1.5)
		return
	if _speed_wait > 0.0:
		_speed_wait -= real
		return
	_speed_t += real
	_speed_n += 1
	if _speed_t < 2.5:
		return
	_slow_seen = _slow_seen + 1 if _speed_n / _speed_t < SMOOTH_FPS else 0
	_speed_t = 0.0
	_speed_n = 0
	if _slow_seen >= 2:
		settings.auto_quality = quality_level() + 1
		_speed_reset(2.0)
		if quality_level() > int(settings.auto_told):      # 같은 말을 켤 때마다 되풀이하지 않는다
			settings.auto_told = quality_level()
			_note_label.text = "움직임이 부드럽도록 그림 품질을 '%s'으로 낮췄습니다 — Esc를 눌러 바꿀 수 있습니다" % QUALITY_NAMES[quality_level() + 1]
			_note_t = 7.0
		save_settings()
		quality_changed.emit()


# ---------- 새 조작 귀띔: 해 본 것은 다시 말하지 않는다 ----------
## settings.knows[조작] = 1이면 해 본 것, 음수면 그만큼 말해 준 것(네 번이면 그만둔다)
func knows(id: String) -> bool:
	return int(settings.knows.get(id, 0)) > 0


func untaught(id: String) -> bool:
	return int(settings.knows.get(id, 0)) in [0, -1, -2, -3]


func told(id: String) -> void:
	settings.knows[id] = int(settings.knows.get(id, 0)) - 1
	save_settings()


func learned(id: String) -> void:
	if not knows(id):
		settings.knows[id] = 1
		save_settings()


## 싸움에서 마우스·오른쪽 스틱으로 카메라를 돌리는 빠르기
const LOOK := [["아주 느리게", 0.5], ["느리게", 0.75], ["보통", 1.0], ["빠르게", 1.35], ["아주 빠르게", 1.8]]


func look_mult() -> float:
	return LOOK[int(settings.look)][1]


func look_text() -> String:
	return "카메라 빠르기: " + String(LOOK[int(settings.look)][0])


## 싸움에서 카메라와 한신 사이(m): 휠로 조금씩, 설정 단추로는 세 단계
const ZOOM := [["가까이", 6.2], ["보통", 8.0], ["멀리", 11.0]]
const ZOOM_MIN := 5.0
const ZOOM_MAX := 14.0


func _zoom_step() -> int:
	var best := 0
	for k in ZOOM.size():
		if absf(float(ZOOM[k][1]) - float(settings.zoom)) < absf(float(ZOOM[best][1]) - float(settings.zoom)):
			best = k
	return best


func zoom_text() -> String:
	return "카메라 거리: " + String(ZOOM[_zoom_step()][0])


func next_zoom() -> void:
	settings.zoom = float(ZOOM[(_zoom_step() + 1) % ZOOM.size()][1])
	save_settings()


func zoom_by(step: float) -> void:
	settings.zoom = clampf(float(settings.zoom) + step, ZOOM_MIN, ZOOM_MAX)


## 난이도에 따라 받는 피해 배율
func damage_taken_mult() -> float:
	return [0.6, 1.0, 1.45][int(settings.difficulty)]


## 끝내기. 재생 중인 소리를 먼저 멈추고 두 프레임 뒤에 끝내야 엔진이 "아직 쓰는 자원" 오류를 찍지 않는다.
func quit(code: int = 0) -> void:
	for p in _players:
		var ap: AudioStreamPlayer = p
		ap.stop()
		ap.stream = null
	if _music != null:
		_music.stop()
		_music.stream = null
	if _din != null:
		_din_want = 0.0
		_din_now = 0.0
		_din.stop()
		_din.stream = null
	air("", 0.0)
	_air.stop()
	_air.stream = null
	voice_stop()
	_music_name = ""
	_music_file = ""
	get_tree().paused = false
	await get_tree().process_frame
	# 소리 스레드가 멈춘 소리를 치울 시간(실제 시간). 빨리 돌리는 자동 시험에서도 필요하다.
	OS.delay_msec(250)
	await get_tree().process_frame
	# 사람 모델 원본 자료(정적 캐시)를 비워 끝낼 때 '남은 자원' 경고가 나오지 않게 한다
	preload("res://src/render/mannequin.gd").clear()
	preload("res://src/render/banner.gd").clear()
	preload("res://src/render/ribbon.gd").clear()
	preload("res://src/map3d/city.gd").clear()
	get_tree().quit(code)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit(0)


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
			ap.volume_db = vol_db
			ap.pitch_scale = pitch * randf_range(0.94, 1.06)
			ap.play()
			return


# ---------- 목소리 ----------
## 대사 글은 data/voices.json(만든 곳: tools/ai/voices_src.py), 녹음은 assets/voice/<인물>/<대사>.ogg.
## 녹음이 없어도 글은 돌려주므로 화면에는 늘 자막이 나온다. 한 번에 한 사람만 말한다.
var _voice: AudioStreamPlayer
var _voices: Dictionary = {}
var voice_who := ""
var _voice_rank := 0
signal voice_ended(who: String)


## 유방이 아닌 임금의 판에서 바꾸어 단 말(lords.gd의 retell): "사람/말 이름" → 글. 여기 든 말은 글로만 나오고 녹음을 틀지 않는다
var retold := {}


func voice_text(who: String, key: String) -> String:
	if not retold.is_empty() and retold.has(who + "/" + key):
		return retold[who + "/" + key]
	return String(voice_table().get(who, {}).get("lines", {}).get(key, ""))


## 대사표(data/voices.json): 사람 → {lines: {말 이름: 글}}
func voice_table() -> Dictionary:
	if _voices.is_empty():
		var f := FileAccess.open("res://data/voices.json", FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_voices = d
	return _voices


## 싸움에 나올 사람의 목소리를 뒤에서 미리 읽어 둔다: 첫마디에서 멈칫하지 않게
var _held_voice := {}


func warm_voices(who: Array) -> void:
	_held_voice.clear()
	for id in who:
		for key in voice_table().get(String(id), {}).get("lines", {}):
			var k := String(key)
			if k.begins_with("m_"):
				continue
			var path := "res://assets/voice/%s/%s.ogg" % [id, k]
			if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK:
				_held_voice[path] = null


## 말하기. rank가 지금 말하는 대사보다 낮으면 끼어들지 않는다. 대사 글을 돌려준다(없으면 "").
func voice(who: String, key: String, rank: int = 1, vol_db: float = 0.0) -> String:
	var t := voice_text(who, key)
	if t != "" and has_arg("--log-voice"):
		print("[말] %s %s %s" % [who, key, t])
	if t == "" or _voice == null or retold.has(who + "/" + key):
		return t
	if _voice.playing and rank < _voice_rank:
		return t
	var path := "res://assets/voice/%s/%s.ogg" % [who, key]
	if not ResourceLoader.exists(path):
		return t
	if _voice.playing:
		_voice.stop()
		_voice_end()
	if _held_voice.has(path) and _held_voice[path] == null:
		_held_voice[path] = ResourceLoader.load_threaded_get(path)
	_voice.stream = _held_voice[path] if _held_voice.get(path) != null else load(path)
	_voice.volume_db = vol_db
	_voice.play()
	voice_who = who
	_voice_rank = rank
	_lip = String(lips_table().get(who, {}).get(key, ""))
	return t


# ---------- 입 모양 ----------
## data/lips.json(tools/ai/voice/lips.py가 녹음과 글을 맞춰 만듦): 인물 → 말 이름 → 25분의 1초마다 두 글자
## (벌림 0~9, 모양 a 옆으로 벌림(이) ~ e 보통(아) ~ i 오므림(우)).
const LIP_FPS := 25.0
var _lips := {}
var _lip := ""


func lips_table() -> Dictionary:
	if _lips.is_empty():
		_lips = {"_": {}}
		var f := FileAccess.open("res://data/lips.json", FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_lips = d
	return _lips


## 지금 말하는 목소리의 입 모양: x 벌림(0~1), y 오므림(-1~1). 적어 둔 것이 없으면 소리 크기로 어림한다.
func voice_mouth() -> Vector2:
	if not voice_playing():
		return Vector2.ZERO
	var n := _lip.length() / 2
	if n < 2:
		return Vector2(clampf(voice_amp() * 5.5, 0.0, 1.0), 0.0)
	# 소리 장치의 늦음까지 셈해 지금 귀에 들리는 곳
	var at := maxf(0.0, _voice.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()) * LIP_FPS
	var i := clampi(int(at), 0, n - 1)
	return _lip_at(i).lerp(_lip_at(mini(i + 1, n - 1)), clampf(at - float(i), 0.0, 1.0))


func _lip_at(i: int) -> Vector2:
	return Vector2(float(_lip.unicode_at(i * 2) - 48) / 9.0, float(_lip.unicode_at(i * 2 + 1) - 101) / 4.0)


func voice_stop() -> void:
	if _voice != null and _voice.playing:
		_voice.stop()
	_voice_end()
	if _voice != null:
		_voice.stream = null


## 목소리 크기 단추: 100 → 60 → 30 → 끔 → 100. 새 글자를 돌려준다(한마디 들려줌).
func next_voice_volume() -> String:
	var steps := [1.0, 0.6, 0.3, 0.0]
	var k := 0
	for i in steps.size():
		if absf(float(settings.voice) - float(steps[i])) < 0.08:
			k = i
	settings.voice = steps[(k + 1) % steps.size()]
	apply_volume()
	save_settings()
	voice("hanxin", "ok", 9)
	return voice_volume_text()


func voice_volume_text() -> String:
	var v := int(roundf(float(settings.voice) * 100.0))
	return "목소리: " + ("끔" if v <= 0 else "%d%%" % v)


## 지금 나는 목소리의 길이(초). 없으면 0
func voice_len() -> float:
	return _voice.stream.get_length() if voice_playing() and _voice.stream != null else 0.0


func voice_playing() -> bool:
	return _voice != null and _voice.playing


func _voice_end() -> void:
	var who := voice_who
	voice_who = ""
	_voice_rank = 0
	if who != "":
		voice_ended.emit(who)


## 지금 나는 목소리의 크기(0~1). 그림의 입이 이만큼 열린다.
func voice_amp() -> float:
	var b := AudioServer.get_bus_index("Voice")
	if b < 0 or not voice_playing():
		return 0.0
	return db_to_linear(maxf(AudioServer.get_bus_peak_volume_left_db(b, 0), AudioServer.get_bus_peak_volume_right_db(b, 0)))


var _duck := 0.0


# ---------- 전장 소음 ----------
## 멀리서 뒤엉켜 싸우는 소리(tools/mix_sfx.py의 din). 싸움이 붙은 만큼(0~1) 크게 깔리고, 말하는 동안은 음악처럼 낮아진다.
const DIN_TOP := -5.0
var _din: AudioStreamPlayer
var _din_want := 0.0
var _din_now := 0.0


func din(level: float) -> void:
	_din_want = clampf(level, 0.0, 1.0)


func _din_tick(delta: float) -> void:
	var want := 0.0 if get_tree().paused else _din_want * (0.62 if voice_playing() else 1.0)
	_din_now = lerpf(_din_now, want, 1.0 - exp(-delta * (2.6 if want > _din_now else 1.7)))
	if _din_now < 0.012:
		if _din.playing and want <= 0.0:
			_din.stop()
		return
	if not _din.playing:
		if _din.stream == null:
			_din.stream = load("res://assets/audio/sfx/din.ogg")
			if _din.stream is AudioStreamOggVorbis:
				(_din.stream as AudioStreamOggVorbis).loop = true
		_din.play(randf() * 20.0)
	_din.volume_db = DIN_TOP + linear_to_db(sqrt(_din_now))


## 날씨 소리: 빗소리 · 바람 소리를 되풀이해 깐다(name이 비면 잦아든다)
const AIR_DB := {"rain": -13.0, "wind": -12.0, "torrent": -9.0, "burning": -9.0}
var _air: AudioStreamPlayer
var _air_name := ""
var _air_want := 0.0
var _air_now := 0.0


func air(name: String, level: float) -> void:
	_air_want = clampf(level, 0.0, 1.0) if name != "" else 0.0
	if name == "" or name == _air_name:
		return
	_air_name = name
	var path := "res://assets/audio/sfx/%s.ogg" % name
	if not ResourceLoader.exists(path):
		return
	_air.stream = load(path)
	(_air.stream as AudioStreamOggVorbis).loop = true
	_air_now = 0.0


func _air_tick(delta: float) -> void:
	var want := 0.0 if get_tree().paused else _air_want * (0.7 if voice_playing() else 1.0)
	_air_now = lerpf(_air_now, want, 1.0 - exp(-delta * 1.6))
	if _air_now < 0.01:
		if _air.playing and want <= 0.0:
			_air.stop()
			_air_name = ""
		return
	if not _air.playing and _air.stream != null:
		_air.play(randf() * 8.0)
	_air.volume_db = float(AIR_DB.get(_air_name, -12.0)) + linear_to_db(_air_now)


## 말하는 동안 음악을 조금 낮춘다
func _duck_music(delta: float) -> void:
	var b := AudioServer.get_bus_index("Music")
	if b < 0:
		return
	var want := -8.0 if voice_playing() and float(settings.voice) > 0.01 else 0.0
	_duck = lerpf(_duck, want, 1.0 - exp(-delta * (9.0 if want < _duck else 2.2)))
	AudioServer.set_bus_volume_db(b, _duck)


## 장면 이름 → 곡 파일(assets/audio/music/<파일>.ogg). 같은 파일을 쓰는 장면끼리 바뀌면 처음부터 다시 틀지 않고 크기만 바꾼다.
## 곡은 tools/music/render.py가 만든다(12/16 운영자가 듣기 페이지에서 고름: 지도 「천하」·전투 「출진」·승리 「개선」).
const MUSIC_FILES := {"title": "map", "map": "map", "battle": "battle", "chase": "battle", "victory": "victory"}
var _music_file := ""
var _music_loops := {}


func _music_loop_offset(file: String) -> float:
	if _music_loops.is_empty():
		var f := FileAccess.open("res://assets/audio/music/loops.json", FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_music_loops = d
	return float(_music_loops.get(file, 0.0))


## 음악. loop가 참이면 곡마다 정해 둔 되풀이 시작점(loops.json)으로 돌아가며 이어진다.
func music(name: String, vol_db: float = -6.0, loop: bool = true) -> void:
	if name == _music_name and _music.playing:
		# 같은 곡이 이어진다: 크기만 맞춘다(말소리 아래 낮춰 둔 서장의 곡이 지도에서 제 크기로)
		if not is_equal_approx(vol_db, _music_vol):
			_music_vol = vol_db
			if _fade_tw != null and _fade_tw.is_valid():
				_fade_tw.kill()
			_fade_tw = create_tween().set_ignore_time_scale(true)
			_fade_tw.tween_property(_music, "volume_db", vol_db, 1.5)
		return
	if _fade_tw != null and _fade_tw.is_valid():
		_fade_tw.kill()
	_music_name = name
	_music_vol = vol_db
	if name == "":
		_music.stop()
		_music_file = ""
		return
	var file: String = MUSIC_FILES.get(name, name)
	if file == _music_file and _music.playing:
		_fade_tw = create_tween().set_ignore_time_scale(true)
		_fade_tw.tween_property(_music, "volume_db", vol_db, 1.5)
		return
	var st = load("res://assets/audio/music/%s.ogg" % file)
	if st == null:
		_music.stop()
		_music_file = ""
		return
	if st is AudioStreamOggVorbis:
		var o: AudioStreamOggVorbis = st
		var off := _music_loop_offset(file)
		o.loop = loop and off >= 0.0
		o.loop_offset = maxf(off, 0.0)
	_music_file = file
	_music.stream = st
	_music.volume_db = vol_db
	_music.play()


## 음악을 천천히 줄이다 멈춘다
func music_fade(sec: float = 0.8) -> void:
	if not _music.playing:
		return
	_music_name = ""
	if _fade_tw != null and _fade_tw.is_valid():
		_fade_tw.kill()
	_fade_tw = create_tween().set_ignore_time_scale(true)
	_fade_tw.tween_property(_music, "volume_db", -40.0, sec)
	_fade_tw.tween_callback(_music.stop)
	_music_file = ""
