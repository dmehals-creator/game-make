extends Node3D
## 서장: 한신의 젊은 날. 등불 비친 종이 막 앞에서 먹 그림자 인형이 움직이는 그림자극(다섯 장면 + 한중).
## 이야기의 근거는 『사기』 「회음후열전」(docs/history.md 15절). 그림은 모두 코드로 만든 도형과 CC0 사람 몸이고 생성형 AI 그림은 없다.
## 말이 끝나면 저절로 넘어간다. 누르기·Enter·A = 다음 말, Esc·Start·「건너뛰기」 = 끝내기.
## 시험: --jump prologue [--beat 말번호] (--shot-frames로 그 말의 몇 초째인지 고름)
signal done

const Doll = preload("res://src/hero/doll.gd")
const Mannequin = preload("res://src/render/mannequin.gd")
const Cut = preload("res://src/story/cut.gd")

## 말 순서. scene이 있으면 그 말부터 새 장면, hold는 말이 끝난 뒤 더 머무는 초
const BEATS := [
	{"scene": "river", "who": "hanxin", "key": "p_river", "tell": true},
	{"who": "hanxin", "key": "p_vow"},
	{"who": "piaomu", "key": "p_rice", "hold": 0.4},
	{"scene": "market", "who": "tuzhong", "key": "p_dare"},
	{"who": "hanxin", "key": "p_kneel", "tell": true, "hold": 2.8},
	{"scene": "tent", "who": "hanxin", "key": "p_spear", "tell": true, "hold": 0.6},
	{"scene": "block", "who": "hanxin", "key": "p_block", "tell": true},
	{"who": "hanxin", "key": "p_cry"},
	{"who": "xiahouying", "key": "p_spare", "hold": 0.6},
	{"scene": "lamp", "who": "hanxin", "key": "p_lamp", "tell": true},
	{"who": "xiaohe", "key": "p_grain", "hold": 0.3},
	{"scene": "cliff", "who": "hanxin", "key": "p_end", "tell": true, "hold": 2.6},
]
const CAPTION := {
	"river": ["밥 한 그릇", "一飯千金"],
	"market": ["가랑이 밑", "胯下之辱"],
	"tent": ["창잡이", "執戟郎"],
	"block": ["열네 번째 차례", "何爲斬壯士"],
	"lamp": ["소하의 밤", "何奇之"],
	"cliff": ["한중", "漢中 · 기원전 206년"],
}
const NAMES := {"hanxin": "한신", "piaomu": "빨래하던 노파", "tuzhong": "백정 젊은이", "xiahouying": "하후영", "xiaohe": "소하"}
const SEALS := {"piaomu": "漂母", "tuzhong": "屠"}
const BOTTOM := 196.0           # 아래 자막 자리(px)
const PALE := Color(0.95, 0.90, 0.79)
const UPPER := 0.274            # 어깨 → 팔꿈치(뼈의 길이, m)
const FORE := 0.273             # 팔꿈치 → 손목
const PALM_AT := 0.085          # 손목 → 손바닥 가운데
const CAP_AT := {"river": Vector2(800, 92), "block": Vector2(108, 66), "lamp": Vector2(400, 150), "cliff": Vector2(690, 96)}   # 장면 제목 자리(없으면 왼쪽 위)

## 이 서장의 말 순서·장면 제목·이름. 다른 시나리오의 서장(xingyang.gd)은 이 파일을 이어받아 이것만 바꾸고 장면을 더한다
var beats: Array = BEATS
var captions: Dictionary = CAPTION
var names: Dictionary = NAMES
var seals: Dictionary = SEALS
var cap_at: Dictionary = CAP_AT
var cap_pale: Array = []        # 제목을 밝은 글씨로 쓰는 장면(뒤가 어두운 곳)
var start_beat := 0
var beat := -1
var beat_t := 0.0
var beat_len := 1.0
var scene_id := ""
var scene_t := 0.0
var scene_beat := 0             # 이 장면에서 몇 번째 말인지
var stage: Node3D
var cam: Camera3D
var men := {}                   # 이름 → 인형
var props := {}                 # 이름 → 소품
var _sky: ShaderMaterial
var _frame: ShaderMaterial
var _ui: CanvasLayer
var _cap: VBoxContainer
var _name: Label
var _line: Label
var _face: Control
var _face_box: Control
var _wipe := 1.0
var _wipe_to := 0.0
var _next_scene := ""
var _spoken := false
var _ending := false
var _mesh_cache := {}
var _air := Color(0.80, 0.69, 0.52)


func _ready() -> void:
	cam = Camera3D.new()
	cam.fov = 30.0
	cam.position = Vector3(0, 1.28, 9.2)
	cam.far = 60.0
	add_child(cam)
	cam.current = true
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.07, 0.06, 0.055)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(25.2, 14.17)
	q.mesh = qm
	q.position = Vector3(0, 1.28, -14)
	_sky = ShaderMaterial.new()
	_sky.shader = load("res://src/story/screen.gdshader")
	q.material_override = _sky
	add_child(q)
	_build_ui()
	_go(start_beat)


# ---------- 화면 글 ----------
func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 4
	add_child(_ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(root)
	_cap = VBoxContainer.new()
	_cap.position = Vector2(108, 84)
	_cap.add_theme_constant_override("separation", -8)
	_cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_cap)
	var fr := ColorRect.new()
	fr.set_anchors_preset(Control.PRESET_FULL_RECT)
	fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame = ShaderMaterial.new()
	_frame.shader = load("res://src/story/frame.gdshader")
	_frame.set_shader_parameter("bottom", BOTTOM)
	_frame.set_shader_parameter("wipe", 1.0)
	fr.material = _frame
	root.add_child(fr)
	# 아래 자막: 얼굴 · 이름 · 말
	_face_box = Control.new()
	_face_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_face_box.position = Vector2(150, -184)
	_face_box.size = Vector2(164, 164)
	_face_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_face_box)
	_name = _label("", 28, Color(0.86, 0.68, 0.36), Game.font_bold)
	_name.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_name.position = Vector2(350, -178)
	root.add_child(_name)
	_line = _label("", 40, PALE, Game.font_bold)
	_line.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_line.position = Vector2(350, -138)
	_line.size = Vector2(1230, 120)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.add_theme_constant_override("line_spacing", 2)
	root.add_child(_line)
	var skip := Button.new()
	skip.text = "건너뛰기  " + ("Start" if Game.pad else "Esc")
	skip.focus_mode = Control.FOCUS_NONE
	skip.add_theme_font_override("font", Game.font_bold)
	skip.add_theme_font_size_override("font_size", 24)
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.13 if st == "hover" else 0.0)
		sb.border_color = Color(PALE, 0.35)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(4)
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		sb.content_margin_top = 6
		sb.content_margin_bottom = 8
		skip.add_theme_stylebox_override(st, sb)
	for cn in ["font_color", "font_hover_color", "font_pressed_color"]:
		skip.add_theme_color_override(cn, Color(PALE, 0.85))
	skip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	skip.position = Vector2(-306, -116)
	skip.size = Vector2(206, 50)
	skip.pressed.connect(finish)
	root.add_child(skip)
	var tip := _label("누르면 다음", 22, Color(PALE, 0.55), Game.font_body)
	tip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	tip.position = Vector2(-306, -160)
	tip.size = Vector2(206, 30)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(tip)


func _label(t: String, size: int, col: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _caption(id: String) -> void:
	for c in _cap.get_children():
		c.queue_free()
	_cap.position = cap_at.get(id, Vector2(108, 84))
	var pale := id in cap_pale
	var a := _label(String(captions[id][0]), 92, Color(0.96, 0.88, 0.72) if pale else Color(0.11, 0.10, 0.09), Game.font_brush)
	_cap.add_child(a)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var bar := ColorRect.new()
	bar.color = Game.HAN
	bar.custom_minimum_size = Vector2(10, 36)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	row.add_child(_label(String(captions[id][1]), 34, Color(0.98, 0.52, 0.38) if pale else Game.HAN, Game.font_title))
	_cap.add_child(row)
	_cap.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_interval(0.5)
	tw.tween_property(_cap, "modulate:a", 1.0, 0.7)


# ---------- 흐름 ----------
func _go(k: int) -> void:
	if k >= beats.size():
		finish()
		return
	beat = k
	beat_t = 0.0
	beat_len = 99.0
	_spoken = false
	Game.voice_stop()
	# 어느 장면의 몇 번째 말인지
	var i := k
	while not beats[i].has("scene"):
		i -= 1
	scene_beat = k - i
	var sc: String = beats[i].scene
	if sc != scene_id:
		_next_scene = sc
		_wipe_to = 1.0
		_line.text = ""
		_name.text = ""
		_set_face("")
	else:
		_say()


func _say() -> void:
	_spoken = true
	var b: Dictionary = beats[beat]
	var who: String = b.who
	var t: String = b.text if b.has("text") else Game.voice(who, b.key, 9)
	var tell: bool = b.get("tell", false)
	_line.text = _fold(t if tell else "“%s”" % t, 40, 1230.0)
	_line.add_theme_color_override("font_color", Color(0.90, 0.80, 0.62) if tell else PALE)
	_name.text = String(names.get(who, ""))
	_set_face(who)
	beat_len = 1.6 + t.length() * 0.095
	if who != "" and Game.voice_who == who:
		beat_len = Game.voice_len() + 0.8
	beat_len += float(b.get("hold", 0.0))
	beat_t = 0.0


## 낱말 가운데에서 끊기지 않게, 한 줄이 넘치면 가운데에 가까운 빈칸에서 줄을 바꾼다
func _fold(t: String, size: int, w: float) -> String:
	if Game.font_bold.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= w:
		return t
	var best := -1
	for i in t.length():
		if t[i] == " " and (best < 0 or absi(i - t.length() / 2) < absi(best - t.length() / 2)):
			best = i
	return t if best < 0 else t.substr(0, best) + "\n" + t.substr(best + 1)


func _set_face(who: String) -> void:
	if _face != null and _face.get_meta("who", "") == who:
		return
	if _face != null:
		_face.queue_free()
		_face = null
	if who == "":
		return
	if Portrait.has_pic(who):
		var p := Portrait.make(who, _face_box.size, Portrait.FACE)
		p.live = true
		p.speaking = true
		p.frame_col = Color(0.86, 0.68, 0.36)
		p.frame_w = 2.0
		p.modulate = Color(0.965, 0.905, 0.79)
		_face = p
	else:
		var sq := Panel.new()
		sq.size = _face_box.size
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.13, 0.115, 0.10)
		sb.border_color = Color(0.86, 0.68, 0.36, 0.7)
		sb.set_border_width_all(2)
		sq.add_theme_stylebox_override("panel", sb)
		var g: String = seals.get(who, "")
		var l := _label(g, 62 if g.length() > 1 else 84, PALE, Game.font_title)
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sq.add_child(l)
		_face = sq
	_face.set_meta("who", who)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face_box.add_child(_face)


func _advance() -> void:
	if _ending:
		return
	if _next_scene != "" and _wipe_to > 0.5:
		return
	Game.sfx("ui_move", -10.0)
	_go(beat + 1)


## 끝(또는 건너뛰기): 먹이 화면을 덮은 뒤 알린다
func finish() -> void:
	if _ending:
		return
	_ending = true
	Game.voice_stop()
	_wipe_to = 1.0


func _unhandled_input(event: InputEvent) -> void:
	var pad := event is InputEventJoypadButton          # 게임패드의 B는 건너뛰지 않고 다음 말로(건너뛰기는 Start)
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel") and not pad:
		get_viewport().set_input_as_handled()
		finish()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		get_viewport().set_input_as_handled()
		_advance()


func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	if _wipe != _wipe_to:
		_wipe = move_toward(_wipe, _wipe_to, delta * (2.4 if _wipe_to > 0.5 else 1.5))
		_frame.set_shader_parameter("wipe", _wipe)
	if _ending:
		if _wipe >= 1.0:
			set_process(false)
			done.emit()
		return
	if _next_scene != "":
		if _wipe < 1.0:
			return
		_open_scene(_next_scene)
		_next_scene = ""
		_wipe_to = 0.0
		return
	scene_t += delta
	beat_t += delta
	if not _spoken and _wipe < 0.45:
		_say()
	_act(delta)
	# 천천히 흐르는 카메라
	var k := clampf(scene_t / 16.0, 0.0, 1.0)
	var near: float = props.get("near", 0.0)      # 이 장면에서 얼마나 다가가는지
	cam.position = Vector3(lerpf(-0.28, 0.28, k) * float(props.get("pan", 1.0)), 1.28 - near * 0.10, lerpf(9.35, 8.75, k * k * (3.0 - 2.0 * k)) - near)
	if _spoken and beat_t >= beat_len:
		_go(beat + 1)


# ---------- 인형과 소품 ----------
func _ink(n: Node, haze: float, rim: float = 0.16) -> void:
	if n is MeshInstance3D:
		var m := ShaderMaterial.new()
		m.shader = load("res://src/story/shade.gdshader")
		m.set_shader_parameter("haze", haze)
		m.set_shader_parameter("air", _air)
		m.set_shader_parameter("rim", rim)
		(n as MeshInstance3D).material_override = m
	for c in n.get_children():
		_ink(c, haze, rim)


func _flat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = col
	return m


## 인형 하나. look: head(bun·scarf·cap·crest) · robe · weapon(sword·ji·"") · sash(붉은 띠 = 한신) · waist(허리에 찬 긴 칼)
func _man(id: String, at: Vector3, yaw: float, look: Dictionary = {}, sc: float = 1.0, haze: float = 0.0) -> Node3D:
	var head: String = look.get("head", "bun")
	var robe: float = look.get("robe", 1.0)
	var ck := "%s_%.2f_%s" % [head, robe, str(look.get("armored", false))]
	if not _mesh_cache.has(ck):
		_mesh_cache[ck] = Mannequin.body_mesh({"armored": look.get("armored", false), "head": head, "robe": robe})
	var d := Doll.new()
	var wp: String = look.get("weapon", "")
	# 무기를 쥔 손만 주먹을 쥐고, 빈손은 느슨히 편다(그림자에서 손이 손으로 보이게)
	var curl: Vector2 = {"": Vector2(0.30, 0.30), "sword": Vector2(1.0, 0.30)}.get(wp, Vector2(1.0, 0.8))
	d.build({"mesh": _mesh_cache[ck], "cape": Color.BLACK if look.get("cape", false) else null, "weapon": wp, "curl": look.get("curl", curl)})
	d.position = at
	d.rotation.y = yaw
	d.scale = Vector3.ONE * sc
	_ink(d, haze)
	if wp == "":
		d.sword_base.visible = false
	stage.add_child(d)
	var hips: Node3D = d.j["hips"]
	_robe(d, look.get("skirt", 0.72), look.get("sleeve", 0.105), haze)
	if look.get("waist", false):
		var s := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.035, 0.06, 1.02)
		s.mesh = bm
		s.position = Vector3(0.21, 0.0, -0.22)
		s.rotation = Vector3(-0.42, 0.0, 0.0)
		hips.add_child(s)
		_ink(s, haze)
		d.set_meta("blade", s)
	if look.get("sash", false):
		var red := _flat(Color(0.70, 0.13, 0.09))
		var b := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.185
		cm.bottom_radius = 0.19
		cm.height = 0.085
		cm.radial_segments = 20
		b.mesh = cm
		b.scale = Vector3(1.0, 1.0, 0.82)
		b.position = Vector3(0, 0.12, 0)
		b.material_override = red
		hips.add_child(b)
		# 띠 끝: 마디 다섯이 이어져 나부낀다
		var chain: Array = []
		var par: Node3D = hips
		for i in 5:
			var seg := Node3D.new()
			seg.position = Vector3(0.0, 0.1, -0.17) if i == 0 else Vector3(0, -0.13, 0)
			par.add_child(seg)
			var mi := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.018, 0.14, 0.075 - i * 0.008)
			mi.mesh = pm
			mi.position = Vector3(0, -0.065, 0)
			mi.material_override = red
			seg.add_child(mi)
			chain.append(seg)
			par = seg
		d.set_meta("chain", chain)
	men[id] = d
	return d


## 돌림 꼴: [높이, 반지름] 목록을 세로로 이어 돌린 면(옷자락·소매)
func _lathe(prof: Array, flat: float, seg: int = 18) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in prof.size():
		for k in seg + 1:
			var a := TAU * k / seg
			var n := Vector3(cos(a), 0, sin(a) / flat).normalized()
			st.set_normal(n)
			st.add_vertex(Vector3(cos(a) * float(prof[i][1]), float(prof[i][0]), sin(a) * float(prof[i][1]) * flat))
	var w := seg + 1
	for i in prof.size() - 1:
		for k in seg:
			for q in [i * w + k, i * w + k + 1, (i + 1) * w + k, i * w + k + 1, (i + 1) * w + k + 1, (i + 1) * w + k]:
				st.add_index(q)
	return st.commit()


## 진짜 팔뼈를 따라가는 자리. which: "arm" 위팔 · "elbow" 아래팔 · "hand" 손 · "neck" 목 · "head" 머리. 팔은 −Y가 손끝 쪽.
## 소매와 손에 든 것은 꼭 여기에 단다: 옛 관절(d.j)은 뼈보다 팔이 길어, 거기에 달면 팔을 굽힐 때마다 손이 소매 속으로 숨는다(12/29).
func _limb(d: Node3D, which: String, side: String = "r") -> Node3D:
	var key := "limb_%s_%s" % [which, side]
	if d.has_meta(key):
		return d.get_meta(key)
	var bn: String = {"arm": "DEF-upper_arm.", "elbow": "DEF-forearm.", "hand": "DEF-hand.", "neck": "DEF-neck", "head": "DEF-head"}[which]
	if bn.ends_with("."):
		bn += side.to_upper()
	var ba := BoneAttachment3D.new()
	ba.bone_name = bn
	d.skel.add_child(ba)
	var n := Node3D.new()
	n.transform = Transform3D((d._g0[d._b[bn]] as Basis).inverse(), Vector3.ZERO)
	ba.add_child(n)
	d.set_meta(key, n)
	return n


## 옷자락: 몸통을 감싼 저고리, 허리 아래 치맛자락(길이 skirt), 팔의 소매(끝 반지름 sleeve). 소매는 손목에서 끝나 손이 늘 나와 있다
func _robe(d: Node3D, skirt: float, sleeve: float, haze: float) -> void:
	var add := func(par: Node3D, prof: Array, flat: float) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = _lathe(prof, flat)
		par.add_child(mi)
		_ink(mi, haze, 0.10)
		return mi
	add.call(d.j["torso"], [[0.60, 0.02], [0.585, 0.10], [0.52, 0.185], [0.42, 0.215], [0.24, 0.205], [0.06, 0.18], [-0.02, 0.185]], 0.82)
	var nape: MeshInstance3D = add.call(_limb(d, "neck"), [[0.19, 0.03], [0.16, 0.066], [0.05, 0.074], [-0.03, 0.090], [-0.10, 0.13]], 1.15)
	nape.position.z = -0.030
	# 옆얼굴: 콧날 · 입술 · 턱(옆에서 본 그림자가 사람의 얼굴로 읽히게)
	var pf := MeshInstance3D.new()
	var pc := Cut.new(1)
	pc.poly(PackedVector2Array([Vector2(0.05, 0.20), Vector2(0.112, 0.178), Vector2(0.108, 0.148), Vector2(0.146, 0.098), Vector2(0.118, 0.086), Vector2(0.128, 0.066), Vector2(0.116, 0.056),
		Vector2(0.124, 0.040), Vector2(0.106, 0.026), Vector2(0.116, 0.002), Vector2(0.090, -0.018), Vector2(0.04, 0.0)]))
	pf.mesh = pc.mesh()
	pf.rotation.y = -PI * 0.5
	_limb(d, "head").add_child(pf)
	_ink(pf, haze, 0.0)
	if skirt > 0.0:
		var h := skirt * 0.17
		d.set_meta("skirt", add.call(d.j["hips"], [[0.12, 0.175], [0.0, 0.2], [-0.16, 0.215 + h * 0.15], [0.10 - skirt * 0.75, 0.21 + h * 0.62], [0.10 - skirt, 0.205 + h]], 0.92))
	if sleeve > 0.0:
		for side in ["r", "l"]:
			add.call(_limb(d, "arm", side), [[0.075, 0.02], [0.06, 0.072], [0.0, 0.098], [-0.14, 0.092], [-UPPER - 0.02, 0.082]], 1.0)
			add.call(_limb(d, "elbow", side), [[0.05, 0.05], [0.0, 0.082], [-0.12, lerpf(0.082, sleeve, 0.60)], [-FORE + 0.004, sleeve], [-FORE, sleeve * 0.55]], 1.0)


func _put(id: String, c: Cut, at: Vector3, haze: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = c.mesh()
	mi.position = at
	_ink(mi, haze, 0.0)
	stage.add_child(mi)
	if id != "":
		props[id] = mi
	return mi


func _glyph(parent: Node3D, t: String, at: Vector3, size: float, col: Color, font: Font = null) -> void:
	var l := Label3D.new()
	l.text = t
	l.font = font if font != null else Game.font_title
	l.font_size = 128
	l.pixel_size = size / 128.0
	l.modulate = col
	l.outline_size = 0
	l.shaded = false
	l.double_sided = true
	l.position = at
	parent.add_child(l)


func _bowl(id: String) -> void:
	var b := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.13
	cm.bottom_radius = 0.06
	cm.height = 0.085
	b.mesh = cm
	stage.add_child(b)
	_ink(b, 0.0, 0.0)
	# 김
	for i in 2:
		var s := MeshInstance3D.new()
		var c := Cut.new(5 + i)
		c.stroke([Vector2(0, 0.07), Vector2(0.03, 0.17), Vector2(-0.03, 0.27), Vector2(0.015, 0.38)], 0.022, 0.006)
		s.mesh = c.mesh()
		s.position = Vector3(-0.04 + 0.08 * i, 0, 0)
		s.material_override = _flat(Color(0.98, 0.95, 0.86))
		b.add_child(s)
	props[id] = b


func _sky_set(d: Dictionary) -> void:
	var base := {"glow": Vector2(0.5, 0.42), "glow_r": 0.78, "sun": Vector3(0.72, 0.30, 0.06), "sun_a": 0.0, "hills": 0.8,
		"horizon": 0.66, "amp": 0.22, "seed": 1.0, "water": 0.0, "night": 0.0}
	for k in base:
		_sky.set_shader_parameter(k, d.get(k, base[k]))


# ---------- 자세 ----------
const REST := {"arm_r": Vector3(0.04, 0, -0.14), "arm_l": Vector3(0.04, 0, 0.14), "elbow_r": Vector3(-0.15, 0, 0), "elbow_l": Vector3(-0.15, 0, 0)}
const SIT := {"hips_y": -0.73, "leg_r": Vector3(-1.95, 0, -0.14), "leg_l": Vector3(-1.8, 0, 0.14), "knee_r": Vector3(1.75, 0, 0), "knee_l": Vector3(1.5, 0, 0),
	"torso": Vector3(0.34, 0, 0), "head": Vector3(0.42, 0, 0), "arm_r": Vector3(-0.95, 0, -0.08), "arm_l": Vector3(-1.0, 0, 0.08),
	"elbow_r": Vector3(-0.55, 0, 0), "elbow_l": Vector3(-0.5, 0, 0)}
const KNEEL := {"hips_y": -0.69, "leg_r": Vector3(-1.25, 0, -0.12), "leg_l": Vector3(-1.25, 0, 0.12), "knee_r": Vector3(2.8, 0, 0), "knee_l": Vector3(2.8, 0, 0),
	"torso": Vector3(0.05, 0, 0), "arm_r": Vector3(-0.42, 0, -0.1), "arm_l": Vector3(-0.42, 0, 0.1), "elbow_r": Vector3(-0.85, 0, 0), "elbow_l": Vector3(-0.85, 0, 0)}
const CRAWL := {"hips_y": -0.46, "hips": Vector3(1.36, 0, 0), "leg_r": Vector3(-1.36, 0, -0.06), "leg_l": Vector3(-1.36, 0, 0.06),
	"knee_r": Vector3(1.5, 0, 0), "knee_l": Vector3(1.5, 0, 0), "torso": Vector3(0.1, 0, 0), "head": Vector3(0.15, 0, 0),
	"arm_r": Vector3(-1.2, 0, -0.06), "arm_l": Vector3(-1.2, 0, 0.06), "elbow_r": Vector3(-0.35, 0, 0), "elbow_l": Vector3(-0.35, 0, 0)}
const ASTRIDE := {"hips_y": -0.15, "leg_l": Vector3(-0.60, 0, 0.05), "leg_r": Vector3(0.60, 0, -0.05), "knee_l": Vector3(0.06, 0, 0), "knee_r": Vector3(0.04, 0, 0),
	"torso": Vector3(-0.05, 0, 0), "arm_r": Vector3(0.45, 0, -0.75), "elbow_r": Vector3(-1.9, 0, 0), "arm_l": Vector3(0.45, 0, 0.75), "elbow_l": Vector3(-1.9, 0, 0)}
const GUARD := {"arm_r": Vector3(-0.42, 0, -0.12), "elbow_r": Vector3(-0.62, 0, 0), "wrist_r": Vector3(-0.53, 0, 0),
	"arm_l": Vector3(0.05, 0, 0.14), "elbow_l": Vector3(-0.15, 0, 0)}


## 걷는 다리를 자세에 얹는다. v = 걸음 빠르기(0이면 섬)
func _walk(p: Dictionary, t: float, v: float) -> Dictionary:
	var o := p.duplicate()
	var s := sin(t * 7.0) * 0.42 * v
	var c := cos(t * 7.0)
	o["leg_r"] = Vector3(s, 0, -0.03)
	o["leg_l"] = Vector3(-s, 0, 0.03)
	o["knee_r"] = Vector3(maxf(0.0, c) * 0.7 * v, 0, 0)
	o["knee_l"] = Vector3(maxf(0.0, -c) * 0.7 * v, 0, 0)
	return o


func _with(p: Dictionary, more: Dictionary) -> Dictionary:
	var o := p.duplicate()
	for k in more:
		o[k] = more[k]
	return o


## 두 손을 모아 읍하는 팔
func _cup(p: Dictionary, k: float = 1.0) -> Dictionary:
	return _with(p, {"arm_r": Vector3(-1.05 * k, 0.35 * k, -0.12), "arm_l": Vector3(-1.05 * k, -0.35 * k, 0.12),
		"elbow_r": Vector3(-0.75 * k, 0, 0), "elbow_l": Vector3(-0.75 * k, 0, 0)})


static func _ease(t: float, a: float, b: float) -> float:
	return smoothstep(a, b, t)


## 손바닥의 자리(진짜 손뼈에서)
func _hand(id: String, side: String = "r") -> Vector3:
	var sk: Skeleton3D = men[id].skel
	return sk.global_transform * (sk.get_bone_global_pose(sk.find_bone("DEF-hand." + side.to_upper())) * Vector3(0, PALM_AT, 0))


# ---------- 장면 ----------
## 멀리 있는 것이 묻히는 종이빛
func _air_of(id: String) -> Color:
	return Color(0.62, 0.60, 0.56) if id == "tent" else Color(0.80, 0.69, 0.52)


func _open_scene(id: String) -> void:
	scene_id = id
	scene_t = 0.0
	beat_t = 0.0
	men = {}
	props = {}
	if stage != null:
		stage.queue_free()
	stage = Node3D.new()
	add_child(stage)
	_air = _air_of(id)
	call("_set_" + id)
	_caption(id)
	Game.sfx("drum", -13.0, 0.62)
	# 첫 자세를 바로 잡아 둔다
	for i in 2:
		_act(0.0)
	for m in men.values():
		m.apply(m.get_meta("want", {}), 0.0, 0.0)


func _act(delta: float) -> void:
	if scene_id != "" and stage != null:
		call("_act_" + scene_id, delta)
		_ribbons()


## 자세를 향해 부드럽게. 처음(delta 0)에는 바로
func _to(id: String, p: Dictionary, delta: float, rate: float = 7.0) -> void:
	men[id].set_meta("want", p)
	men[id].apply(p, 0.0 if delta <= 0.0 else rate, delta)


func _ribbons() -> void:
	var wind: float = props.get("wind", 0.25)
	for m in men.values():
		var lean: float = (m.j["hips"] as Node3D).rotation.x
		if m.has_meta("skirt"):
			# 엎드리면 자락이 짧게 말린다
			(m.get_meta("skirt") as Node3D).scale.y = lerpf(1.0, 0.45, clampf(lean / 1.3, 0.0, 1.0))
		if m.has_meta("blade"):
			(m.get_meta("blade") as Node3D).rotation.x = -0.42 - lean * 0.72
		if not m.has_meta("chain"):
			continue
		var ch: Array = m.get_meta("chain")
		for i in ch.size():
			(ch[i] as Node3D).rotation.x = ((0.75 * wind - lean) if i == 0 else 0.10 * wind) + sin(scene_t * 5.5 - i * 0.9) * (0.05 + 0.22 * wind)


# 1. 강가: 낚시하는 한신, 빨래하는 노파
func _set_river() -> void:
	_sky_set({"sun": Vector3(0.80, 0.20, 0.055), "sun_a": 0.9, "hills": 0.75, "horizon": 0.60, "amp": 0.20, "seed": 2.0, "water": 1.0, "glow": Vector2(0.56, 0.40)})
	var far := Cut.new(3)
	far.ground(-14, 14, -0.02, 0.05, 0.12, 0.4)
	for i in 5:
		far.reeds(Vector2(-6.0 + i * 2.7, 0.0), 0.6, 12, 0.5, 1.2, 0.2)
	_put("", far, Vector3(0, 0.12, -6), 0.62)
	var bank := Cut.new(7)
	bank.ground(-14, 1.05, 0.03, 0.0, 0.05)
	bank.ground(1.05, 1.9, 0.0, -0.9, 0.05, 0.4)
	_put("", bank, Vector3(0, 0, -0.35))
	var w := Cut.new(11)
	w.willow(Vector2(-4.0, -0.1), 3.4)
	_put("", w, Vector3(0, 0, -1.4), 0.10)
	var r := Cut.new(23)
	r.reeds(Vector2(3.6, -0.95), 0.75, 26, 1.0, 2.1, -0.22)
	r.reeds(Vector2(-3.7, -0.35), 0.5, 10, 0.5, 1.0, 0.25)
	_put("", r, Vector3(0, 0, 0.6))
	# 빨랫돌과 대야
	var st := Cut.new(31)
	st.disc(Vector2(0, 0.05), 0.42, 0.13)
	st.disc(Vector2(0.06, 0.2), 0.26, 0.09)
	_put("", st, Vector3(-1.55, 0, -0.1))
	var bk := Cut.new(33)
	bk.poly(PackedVector2Array([Vector2(-0.34, 0), Vector2(0.34, 0), Vector2(0.44, 0.3), Vector2(-0.44, 0.3)]))
	bk.disc(Vector2(-0.1, 0.33), 0.3, 0.13)
	bk.disc(Vector2(0.18, 0.36), 0.2, 0.12)
	_put("", bk, Vector3(-3.0, 0, -0.1))
	_man("old", Vector3(-2.25, 0, 0), PI * 0.5, {"head": "bun", "skirt": 0.84, "sleeve": 0.12}, 0.9)
	_man("han", Vector3(0.45, 0, 0), PI * 0.5, {"sash": true, "waist": true})
	# 방망이
	var bat := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.07, 0.07, 0.5)
	bat.mesh = bm
	bat.position = Vector3(0, -PALM_AT, 0.2)
	_limb(men["old"], "hand").add_child(bat)
	_ink(bat, 0.0)
	props["bat"] = bat
	# 낚싯대와 줄
	var rod := Cut.new(41)
	rod.stroke([Vector2(0, 0), Vector2(0.95, 0.62), Vector2(1.75, 0.95)], 0.032, 0.010)
	rod.stroke([Vector2(1.75, 0.95), Vector2(1.79, 0.1), Vector2(1.80, -0.95)], 0.007, 0.007, 0.0, 2)
	_put("rod", rod, Vector3(0.98, 0.42, 0.12))
	_bowl("bowl")
	props["wind"] = 0.3


func _act_river(delta: float) -> void:
	var t := scene_t
	var b := scene_beat
	var han := SIT
	var old := {}
	var ox := -2.25
	var give := 0.0
	if b == 0:
		if t < 3.4:
			# 방망이질
			var h := absf(sin(t * 5.2))
			old = _with(KNEEL, {"torso": Vector3(0.42 + 0.12 * (1.0 - h), 0, 0), "arm_r": Vector3(-0.75 - 1.1 * h, 0, -0.05), "elbow_r": Vector3(-0.45 - 0.5 * h, 0, 0),
				"arm_l": Vector3(-0.8, 0, 0.1), "elbow_l": Vector3(-0.3, 0, 0)})
		else:
			props["bat"].visible = false
			ox = lerpf(-2.25, -0.55, _ease(t, 4.0, 6.0))
			var walking := 1.0 if t > 4.0 and t < 6.0 else 0.0
			old = _walk({"torso": Vector3(0.38, 0, 0), "head": Vector3(-0.15, 0, 0)}, t, walking * 0.7)
			old["arm_r"] = Vector3(-1.0, 0.1, -0.05)
			old["arm_l"] = Vector3(-1.0, -0.1, 0.05)
			old["elbow_r"] = Vector3(-0.35, 0, 0)
			old["elbow_l"] = Vector3(-0.35, 0, 0)
			give = _ease(t, 6.0, 6.9)
			if t > 5.2:
				# 돌아보고 두 손으로 받는다
				han = _with(KNEEL, {"head": Vector3(-0.28, 0, 0), "arm_r": Vector3(-1.25, 0.12, -0.05), "arm_l": Vector3(-1.25, -0.12, 0.05),
					"elbow_r": Vector3(-0.3, 0, 0), "elbow_l": Vector3(-0.3, 0, 0)})
	else:
		props["bat"].visible = false
		ox = -0.55
		give = 1.0
		if b == 1:
			# 고개 숙여 다짐
			var bow := _ease(beat_t, 0.1, 1.2)
			han = _with(KNEEL, {"torso": Vector3(0.05 + 0.55 * bow, 0, 0), "head": Vector3(0.35 * bow, 0, 0), "arm_r": Vector3(-1.15, 0.2, -0.05),
				"arm_l": Vector3(-1.15, -0.2, 0.05), "elbow_r": Vector3(-0.55, 0, 0), "elbow_l": Vector3(-0.55, 0, 0)})
			old = {"torso": Vector3(0.24, 0, 0), "head": Vector3(0.05, 0, 0), "arm_r": Vector3(-0.35, 0, -0.1), "arm_l": Vector3(-0.3, 0, 0.1),
				"elbow_r": Vector3(-0.7, 0, 0), "elbow_l": Vector3(-0.7, 0, 0)}
		else:
			# 손사래
			var sh := sin(t * 9.0) * _ease(beat_t, 0.1, 0.4) * (1.0 - _ease(beat_t, 2.6, 3.4))
			han = _with(KNEEL, {"torso": Vector3(0.3, 0, 0), "head": Vector3(-0.1, 0, 0), "arm_r": Vector3(-1.0, 0.2, -0.05), "arm_l": Vector3(-1.0, -0.2, 0.05),
				"elbow_r": Vector3(-0.6, 0, 0), "elbow_l": Vector3(-0.6, 0, 0)})
			old = {"torso": Vector3(0.2, 0, 0), "head": Vector3(0.12, 0, 0), "arm_r": Vector3(-1.35, 0.3 * sh, -0.2), "elbow_r": Vector3(-0.45 - 0.35 * sh, 0, 0),
				"arm_l": Vector3(0.4, 0, 0.5), "elbow_l": Vector3(-1.5, 0, 0)}
	men["old"].position.x = ox
	var face := _ease(t, 4.9, 5.6) if b == 0 else 1.0
	men["han"].rotation.y = lerpf(PI * 0.5, -PI * 0.5, face)
	men["han"].position.x = lerpf(0.45, 0.55, face)
	props["rod"].visible = face < 0.3
	_to("old", old, delta, 9.0)
	_to("han", han, delta, 6.0)
	var bowl: Node3D = props["bowl"]
	bowl.visible = b > 0 or t > 4.0
	var a := (_hand("old", "r") + _hand("old", "l")) * 0.5 + Vector3(0.05, 0.05, 0)
	var c := (_hand("han", "r") + _hand("han", "l")) * 0.5 + Vector3(-0.05, 0.05, 0)
	bowl.global_position = a.lerp(c, give)


# 2. 저잣거리: 가랑이 밑
func _set_market() -> void:
	_sky_set({"hills": 0.32, "horizon": 0.52, "amp": 0.16, "seed": 5.0, "glow": Vector2(0.5, 0.52), "glow_r": 0.70})
	var g := Cut.new(4)
	g.ground(-14, 14, 0.0, 0.0, 0.035, 0.12)
	_put("", g, Vector3(0, 0, -0.45))
	var gt := Cut.new(5)
	gt.gate_tower(0.6, 4.2, 5.6)
	gt.rect(-14, 0, 10.5, 2.3)
	gt.rect(4.7, 0, 9.3, 2.3)
	_put("", gt, Vector3(0, 0.05, -9.0), 0.70)
	var hs := Cut.new(6)
	hs.house(-8.2, 2.9, 1.95, 1.0)
	hs.house(-4.5, 2.3, 1.75, 0.85)
	hs.house(2.4, 2.5, 1.85, 0.95)
	hs.house(5.7, 3.0, 2.0, 1.05)
	# 주막 깃대
	hs.rect(-1.65, 0, 0.05, 3.1)
	hs.quad(Vector2(-1.6, 3.0), Vector2(-1.05, 2.95), Vector2(-1.1, 1.95), Vector2(-1.6, 2.0))
	_put("", hs, Vector3(0, 0, -5.2), 0.52)
	# 푸줏간: 걸린 고기와 도마
	var m := Cut.new(8)
	m.rect(2.45, 0.0, 0.09, 2.5)
	m.rect(4.6, 0.0, 0.09, 2.5)
	m.quad(Vector2(2.1, 2.45), Vector2(5.0, 2.45), Vector2(5.3, 2.72), Vector2(1.8, 2.72))
	for i in 4:
		var x := 2.8 + i * 0.48
		m.rect(x - 0.01, 1.95, 0.02, 0.5)
		m.disc(Vector2(x, 1.72 - 0.05 * (i % 2)), 0.13 + 0.02 * (i % 3), 0.3, 0.0, 0.1 * (i - 1.5))
	m.rect(2.6, 0.78, 1.9, 0.12)
	m.rect(2.75, 0.0, 0.12, 0.8)
	m.rect(4.2, 0.0, 0.12, 0.8)
	_put("", m, Vector3(0, 0, -2.2), 0.34)
	# 구경꾼
	var xs := [-4.15, -3.45, -2.85, 2.75, 3.4, 4.1]
	for i in xs.size():
		_man("c%d" % i, Vector3(xs[i], 0, -1.15 - 0.25 * (i % 2)), PI * 0.5 if i < 3 else -PI * 0.5,
			{"head": "scarf" if i % 2 == 0 else "bun", "skirt": [0.5, 0.8, 0.45, 0.8, 0.5, 0.82][i], "sleeve": 0.12 if i % 2 == 1 else 0.09}, [1.0, 0.95, 1.03, 0.97, 1.02, 0.94][i], 0.27)
	_man("bully", Vector3(-0.35, 0, 0), PI * 0.5, {"head": "scarf", "robe": 0.12, "skirt": 0.26, "sleeve": 0.0}, 1.14)
	_man("han", Vector3(1.75, 0, 0), -PI * 0.5, {"sash": true, "waist": true})
	props["wind"] = 0.1
	props["pan"] = 0.5


func _act_market(delta: float) -> void:
	var t := scene_t
	var laugh := 0.25
	var bully := ASTRIDE.duplicate()
	var han := {}
	var hx := 1.75
	if scene_beat == 0:
		# 팔짱을 풀고 을러대다가 다리 밑을 가리킨다
		var point := _ease(beat_t, beat_len * 0.55, beat_len * 0.55 + 0.5) if _spoken else 0.0
		var step := _ease(t, 0.4, 1.0)
		bully = Doll.mix_pose({"torso": Vector3(0.05, 0, 0), "arm_r": Vector3(0.45, 0, -0.75), "elbow_r": Vector3(-1.9, 0, 0),
			"arm_l": Vector3(0.45, 0, 0.75), "elbow_l": Vector3(-1.9, 0, 0)}, ASTRIDE, maxf(point, step * 0.35))
		var jab := sin(t * 6.0) * 0.12 * (1.0 - point)
		bully["torso"] = Vector3(0.10 + 0.05 * sin(t * 3.0) - 0.12 * point, 0, 0)
		bully["arm_r"] = Vector3(-1.45 + jab, 0.0, -0.1).lerp(Vector3(-0.42, 0, -0.1), point)
		bully["elbow_r"] = Vector3(-0.2, 0, 0).lerp(Vector3(-0.05, 0, 0), point)
		bully["head"] = Vector3(0.05 + 0.18 * point, 0, 0)
		han = _with(REST, {"arm_l": Vector3(0.12, 0, 0.12), "elbow_l": Vector3(-0.75, 0, 0), "torso": Vector3(-0.02, 0, 0)})
	else:
		var bt := beat_t
		# 오래 바라보고 → 무릎 꿇고 → 기어서 지나간다
		var down := _ease(bt, 2.0, 3.0)
		var go := clampf((bt - 3.1) / maxf(1.0, beat_len - 3.5), 0.0, 1.0)
		laugh = lerpf(0.25, 1.0, _ease(bt, 2.6, 3.4))
		bully["torso"] = Vector3(-0.10 - 0.10 * laugh * absf(sin(t * 7.0)), 0, 0)
		bully["head"] = Vector3(-0.15 * laugh, 0, 0)
		if down <= 0.0:
			han = _with(REST, {"head": Vector3(0.12 * _ease(bt, 0.6, 1.8), 0, 0)})
		else:
			var s := sin(bt * 6.0) * 0.32 * (1.0 if go > 0.0 and go < 1.0 else 0.0)
			han = _with(CRAWL, {"arm_r": Vector3(-1.2 + s, 0, -0.06), "arm_l": Vector3(-1.2 - s, 0, 0.06),
				"leg_r": Vector3(-1.36 - s, 0, -0.06), "leg_l": Vector3(-1.36 + s, 0, 0.06)})
		hx = lerpf(1.75, 1.35, down) - go * 3.0
	men["han"].position.x = hx
	_to("bully", bully, delta, 8.0)
	_to("han", han, delta, 5.0)
	for i in 6:
		var ph := i * 1.7
		var r := absf(sin(t * (6.0 + i * 0.35) + ph)) * laugh
		var point := 1.0 if i % 3 == 1 and laugh > 0.6 else 0.0
		_to("c%d" % i, {"torso": Vector3(0.05 + 0.26 * r, 0, 0), "head": Vector3(-0.25 * r, 0, 0),
			"arm_r": Vector3(-0.55 - 0.9 * point, 0, -0.1), "elbow_r": Vector3(-1.3 + 1.0 * point, 0, 0),
			"arm_l": Vector3(-0.45 * laugh, 0, 0.12), "elbow_l": Vector3(-1.2 * laugh - 0.1, 0, 0)}, delta, 9.0)


# 3. 항우의 막사: 창잡이
func _set_tent() -> void:
	_sky_set({"sun": Vector3(0.40, 0.22, 0.052), "sun_a": 1.0, "hills": 0.75, "horizon": 0.60, "amp": 0.24, "seed": 9.0, "night": 0.72, "glow": Vector2(0.60, 0.50), "glow_r": 0.85})
	var g := Cut.new(14)
	g.ground(-14, 14, 0.0, 0.04, 0.05, 0.6)
	_put("", g, Vector3(0, 0, -0.45))
	# 멀리 군막과 깃발
	var f := Cut.new(16)
	for i in 7:
		var x := -8.4 + i * 2.6
		f.tri(Vector2(x - 1.0, 0), Vector2(x + 1.0, 0), Vector2(x, 1.35 + 0.2 * (i % 2)))
		f.rect(x + 1.2, 0, 0.04, 2.5)
		f.quad(Vector2(x + 1.24, 2.45), Vector2(x + 1.95, 2.38), Vector2(x + 1.85, 1.95), Vector2(x + 1.24, 1.9))
	_put("", f, Vector3(0, 0.1, -6.2), 0.55)
	# 큰 군막: 불 밝힌 문
	var tc := Vector2(2.2, 0.0)
	var t := Cut.new(18)
	t.poly(PackedVector2Array([tc + Vector2(-2.04, -0.3), tc + Vector2(-0.64, -0.3), tc + Vector2(-0.44, 2.25), tc + Vector2(0.44, 2.25), tc + Vector2(0.64, -0.3),
		tc + Vector2(2.34, -0.3), tc + Vector2(1.72, 1.9), tc + Vector2(0.9, 2.62), tc + Vector2(0.0, 3.05), tc + Vector2(-0.9, 2.62), tc + Vector2(-1.6, 1.9)]))
	t.rect(tc.x - 0.035, 3.0, 0.07, 0.6)
	_put("tent", t, Vector3(0, 0, -1.1), 0.0)
	var lit := MeshInstance3D.new()
	var lc := Cut.new(1)
	lc.poly(PackedVector2Array([tc + Vector2(-0.95, -0.3), tc + Vector2(0.95, -0.3), tc + Vector2(0.8, 2.6), tc + Vector2(-0.8, 2.6)]))
	lit.mesh = lc.mesh()
	lit.material_override = _flat(Color(0.98, 0.80, 0.50))
	lit.position = Vector3(0, 0, -1.6)
	stage.add_child(lit)
	props["lit"] = lit
	var flap := MeshInstance3D.new()
	var fc := Cut.new(1)
	fc.poly(PackedVector2Array([Vector2(-0.70, 0), Vector2(0.70, 0), Vector2(0.48, 2.3), Vector2(-0.48, 2.3)]))
	flap.mesh = fc.mesh()
	_ink(flap, 0.05, 0.0)
	flap.position = Vector3(tc.x, 0, -1.02)
	flap.scale.x = 0.01
	stage.add_child(flap)
	props["flap"] = flap
	# 楚 깃발
	var b := Cut.new(20)
	b.rect(-0.03, 0, 0.06, 3.35)
	b.quad(Vector2(0.03, 3.28), Vector2(0.92, 3.2), Vector2(0.86, 1.72), Vector2(0.03, 1.8))
	var bn := _put("", b, Vector3(-2.8, 0, -0.9), 0.05)
	_glyph(bn, "楚", Vector3(0.46, 2.5, 0.03), 0.72, Color(0.86, 0.74, 0.52))
	_man("king", Vector3(tc.x, 0, -1.3), -PI * 0.5, {"head": "crest", "armored": true, "skirt": 0.8, "sleeve": 0.16}, 1.17)
	_man("han", Vector3(-1.0, 0, 0), -PI * 0.5, {"sash": true, "weapon": "ji", "armored": true, "head": "scarf", "skirt": 0.5, "sleeve": 0.0})
	_man("g2", Vector3(4.05, 0, -0.3), PI * 0.5, {"weapon": "ji", "armored": true, "head": "scarf", "skirt": 0.5, "sleeve": 0.0}, 1.0, 0.04)
	# 죽간 두루마리
	var sc := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.36, 0.12, 0.12)
	sc.mesh = bm
	_ink(sc, 0.0, 0.0)
	stage.add_child(sc)
	props["scroll"] = sc
	props["wind"] = 0.35
	props["pan"] = -0.8


func _act_tent(delta: float) -> void:
	var t := scene_t
	var L := maxf(6.0, beat_len) if _spoken else 8.0
	# 앞 셋째: 서 있다 → 돌아서 무릎 꿇고 죽간을 올린다 → 항우가 돌아서고 문이 닫힌다 → 다시 창을 짚고 선다
	var turn := _ease(t, L * 0.34, L * 0.42) * (1.0 - _ease(t, L * 0.86, L * 0.94))
	var offer := _ease(t, L * 0.40, L * 0.50) * (1.0 - _ease(t, L * 0.82, L * 0.90))
	var away := _ease(t, L * 0.66, L * 0.76)
	men["han"].rotation.y = lerpf(-PI * 0.5, PI * 0.5, turn)
	var knee := {"hips_y": -0.42, "leg_r": Vector3(0.05, 0, -0.05), "knee_r": Vector3(1.55, 0, 0), "leg_l": Vector3(-1.5, 0, 0.05), "knee_l": Vector3(1.5, 0, 0),
		"torso": Vector3(0.22, 0, 0), "head": Vector3(0.2, 0, 0), "arm_r": GUARD["arm_r"], "elbow_r": GUARD["elbow_r"], "wrist_r": Vector3(-0.75, 0, 0),
		"arm_l": Vector3(-1.65, 0, 0.05), "elbow_l": Vector3(-0.1, 0, 0)}
	_to("han", Doll.mix_pose(GUARD, knee, offer), delta, 10.0)
	_to("g2", GUARD, delta)
	men["king"].rotation.y = lerpf(-PI * 0.5, PI * 0.5, away)
	var cross := {"arm_r": Vector3(-0.55, 0.5, -0.1), "elbow_r": Vector3(-1.5, 0, 0), "arm_l": Vector3(-0.55, -0.5, 0.1), "elbow_l": Vector3(-1.5, 0, 0), "torso": Vector3(-0.06, 0, 0)}
	var wave := _with(cross, {"arm_r": Vector3(-1.25, 0, -0.35), "elbow_r": Vector3(-0.45 - 0.5 * absf(sin(t * 5.0)), 0, 0)})
	_to("king", Doll.mix_pose(cross, wave, _ease(t, L * 0.56, L * 0.62) * (1.0 - away)), delta, 9.0)
	props["flap"].scale.x = lerpf(0.01, 1.0, _ease(t, L * 0.76, L * 0.84))
	var s: Node3D = props["scroll"]
	s.visible = offer > 0.05
	s.global_position = _hand("han", "l") + Vector3(0.06, 0.05, 0)


# 4. 형장: 열네 번째 차례
func _set_block() -> void:
	_sky_set({"sun": Vector3(0.57, 0.40, 0.21), "sun_a": 1.0, "hills": 0.85, "horizon": 0.64, "amp": 0.2, "seed": 13.0, "glow": Vector2(0.5, 0.42), "glow_r": 0.8})
	var g := Cut.new(24)
	g.ground(-14, 14, 0.0, 0.0, 0.05, 0.5)
	_put("", g, Vector3(0, 0, -0.5))
	# 앞의 열세 사람: 주인 잃은 형틀 말뚝 열셋
	var p := Cut.new(26)
	for i in 13:
		var x := -5.6 + i * 0.93
		p.rect(x - 0.035, 0, 0.07, 0.95 + 0.06 * ((i * 7) % 3))
		p.quad(Vector2(x - 0.16, 0.62), Vector2(x + 0.16, 0.66), Vector2(x + 0.16, 0.94), Vector2(x - 0.16, 0.9))
	_put("", p, Vector3(0, 0.08, -3.6), 0.38)
	var b := Cut.new(28)
	b.rect(-0.035, 0, 0.07, 3.5)
	b.quad(Vector2(0.035, 3.42), Vector2(0.72, 3.38), Vector2(0.68, 1.55), Vector2(0.035, 1.6))
	var bn := _put("", b, Vector3(3.62, 0, -1.0), 0.05)
	_glyph(bn, "軍\n法", Vector3(0.37, 2.5, 0.03), 0.52, Color(0.93, 0.80, 0.58))
	_man("han", Vector3(1.3, 0, 0), -PI * 0.5, {"sash": true})
	_man("axe", Vector3(2.3, 0, -0.12), -PI * 0.5, {"weapon": "sword", "head": "scarf", "robe": 0.5, "skirt": 0.45, "sleeve": 0.0}, 1.12)
	# 하후영의 수레가 왼쪽에서 들어온다
	var car := Node3D.new()
	stage.add_child(car)
	props["car"] = car
	var hc := Cut.new(30)
	hc.horse(Vector2(-0.0, 0.0), 0.1)
	hc.chariot(Vector2(2.55, 0.0))
	var hm := MeshInstance3D.new()
	hm.mesh = hc.mesh()
	_ink(hm, 0.0, 0.0)
	car.add_child(hm)
	car.scale = Vector3(-0.86, 0.86, 0.86)
	_man("lord", Vector3(-6, 0.72, -0.1), PI * 0.5, {"head": "cap", "sleeve": 0.17}, 0.93)
	props["wind"] = 0.45


func _act_block(delta: float) -> void:
	var t := scene_t
	var tied := {"arm_r": Vector3(0.75, 0.5, 0.12), "arm_l": Vector3(0.75, -0.5, -0.12), "elbow_r": Vector3(-0.35, 0, 0), "elbow_l": Vector3(-0.35, 0, 0)}
	var han := _with(KNEEL, tied)
	han["torso"] = Vector3(0.42, 0, 0)
	han["head"] = Vector3(0.45, 0, 0)
	var up := 0.0
	# 수레: 두 번째 말부터 들어와 선다
	var come := 0.0
	if scene_beat == 0:
		up = _ease(t, 3.6, 4.6)
	elif scene_beat == 1:
		up = 1.0
		come = _ease(beat_t, 0.2, 2.6)
		var k := _ease(beat_t, 0.0, 0.5)
		han["torso"] = Vector3(lerpf(0.42, -0.14, k), 0, 0)
		han["head"] = Vector3(lerpf(0.45, -0.32, k) + 0.04 * sin(t * 13.0) * (1.0 if Game.voice_playing() else 0.0), 0, 0)
	else:
		come = 1.0
		up = 1.0 - _ease(beat_t, 0.8, 1.6)
		han["torso"] = Vector3(0.02, 0, 0)
		han["head"] = Vector3(-0.15, 0, 0)
		if beat_t > 2.4:
			# 묶인 손이 풀린다
			han["arm_r"] = Vector3(-0.42, 0, -0.1)
			han["arm_l"] = Vector3(-0.42, 0, 0.1)
			han["elbow_r"] = Vector3(-0.8, 0, 0)
			han["elbow_l"] = Vector3(-0.8, 0, 0)
	_to("han", han, delta, 7.0)
	var high := {"torso": Vector3(-0.12, 0, 0), "head": Vector3(0.25, 0, 0), "arm_r": Vector3(-2.75, 0, -0.1), "elbow_r": Vector3(-0.55, 0, 0),
		"arm_l": Vector3(-2.6, 0.15, 0.1), "elbow_l": Vector3(-0.75, 0, 0), "leg_l": Vector3(-0.28, 0, 0.05), "leg_r": Vector3(0.28, 0, -0.05), "hips_y": -0.03}
	var low := {"arm_r": Vector3(-0.15, 0, -0.15), "elbow_r": Vector3(-0.25, 0, 0), "wrist_r": Vector3(0.95, 0, 0), "arm_l": Vector3(0.05, 0, 0.15), "elbow_l": Vector3(-0.2, 0, 0),
		"leg_l": Vector3(-0.2, 0, 0.05), "leg_r": Vector3(0.2, 0, -0.05), "head": Vector3(0.2, 0, 0)}
	_to("axe", Doll.mix_pose(low, high, up), delta, 8.0)
	var x := lerpf(-7.4, -1.0, come)
	var car: Node3D = props["car"]
	car.position = Vector3(x, 0.02 * absf(sin(t * 12.0)) * (1.0 if come > 0.0 and come < 1.0 else 0.0), 0.05)
	men["lord"].position = Vector3(x - 2.2, 0.62, 0.0)
	var halt := _ease(beat_t, 0.05, 0.4) if scene_beat == 2 else 0.0
	_to("lord", Doll.mix_pose({"arm_r": Vector3(-0.9, 0, -0.1), "elbow_r": Vector3(-0.6, 0, 0), "arm_l": Vector3(-0.9, 0, 0.1), "elbow_l": Vector3(-0.6, 0, 0), "torso": Vector3(0.08, 0, 0)},
		{"arm_r": Vector3(-1.95, 0, -0.1), "elbow_r": Vector3(-0.05, 0, 0), "arm_l": Vector3(-0.5, 0, 0.1), "elbow_l": Vector3(-0.9, 0, 0), "torso": Vector3(-0.06, 0, 0)}, halt), delta, 10.0)


# 5. 소하의 밤: 등불을 사이에 두고
func _set_lamp() -> void:
	_sky_set({"sun": Vector3(0.70, 0.30, 0.050), "sun_a": 0.0, "hills": 0.0, "glow": Vector2(0.5, 0.56), "glow_r": 0.50, "seed": 3.0})
	var g := Cut.new(34)
	g.rect(-14, -6, 28, 6.02)
	_put("", g, Vector3(0, 0, -0.5))
	# 창살 창: 달이 지나간다
	var night := MeshInstance3D.new()
	var nc := Cut.new(1)
	nc.rect(-0.1, -0.1, 2.75, 1.65)
	night.mesh = nc.mesh()
	night.material_override = _flat(Color(0.30, 0.31, 0.34))
	night.position = Vector3(1.75, 1.75, -4.0)
	stage.add_child(night)
	var moon := MeshInstance3D.new()
	var mc := Cut.new(1)
	mc.disc(Vector2.ZERO, 0.2, 0.2, 0.0, 0.0, 40)
	moon.mesh = mc.mesh()
	moon.material_override = _flat(Color(0.97, 0.94, 0.82))
	stage.add_child(moon)
	props["moon"] = moon
	var w := Cut.new(36)
	for i in 9:
		w.rect(i * 0.3075, 0, 0.04, 1.45)
	for i in 5:
		w.rect(0, i * 0.355, 2.5, 0.035)
	w.rect(-0.12, -0.12, 2.74, 0.13)
	w.rect(-0.12, 1.42, 2.74, 0.13)
	w.rect(-0.12, -0.12, 0.13, 1.6)
	w.rect(2.49, -0.12, 0.13, 1.6)
	_put("", w, Vector3(1.75, 1.75, -3.6), 0.16)
	# 기둥과 들보
	var c := Cut.new(38)
	c.rect(-5.0, 0, 0.32, 5)
	c.rect(4.9, 0, 0.32, 5)
	c.rect(-7, 3.62, 14, 0.3)
	_put("", c, Vector3(0, 0, -2.6), 0.10)
	# 쌀섬 더미
	var r := Cut.new(40)
	for q in [[-4.0, 0.24], [-3.2, 0.24], [-2.45, 0.24], [-3.62, 0.66], [-2.85, 0.66], [-3.25, 1.08]]:
		var at := Vector2(q[0], q[1])
		r.disc(at, 0.42, 0.24, 0.0, 0.03)
		r.tri(at + Vector2(0.36, 0.05), at + Vector2(0.36, -0.05), at + Vector2(0.52, 0.09))
	_put("", r, Vector3(0, 0, -1.9), 0.14)
	# 낮은 상과 등잔, 죽간
	var tb := Cut.new(42)
	tb.rect(-0.95, 0.40, 1.9, 0.07)
	tb.rect(-0.8, 0.0, 0.08, 0.42)
	tb.rect(0.72, 0.0, 0.08, 0.42)
	tb.rect(-0.02, 0.47, 0.04, 0.42)
	tb.disc(Vector2(0, 0.49), 0.16, 0.035)
	tb.poly(PackedVector2Array([Vector2(-0.14, 0.95), Vector2(0.14, 0.95), Vector2(0.07, 0.86), Vector2(-0.07, 0.86)]))
	for i in 3:
		tb.disc(Vector2(0.52 + 0.1 * (i % 2), 0.52 + 0.07 * i), 0.15, 0.04, 0.0, 0.05 * i)
		tb.disc(Vector2(-0.55, 0.52 + 0.07 * i), 0.13, 0.04)
	_put("", tb, Vector3(0, 0, 0.1))
	var fl := MeshInstance3D.new()
	var fc := Cut.new(1)
	fc.poly(PackedVector2Array([Vector2(-0.045, 0), Vector2(0.045, 0), Vector2(0.055, 0.07), Vector2(0.0, 0.24), Vector2(-0.05, 0.08)]))
	fl.mesh = fc.mesh()
	fl.material_override = _flat(Color(1.0, 0.86, 0.48))
	fl.position = Vector3(0, 0.955, 0.12)
	stage.add_child(fl)
	props["flame"] = fl
	_man("han", Vector3(-1.45, 0, 0), PI * 0.5, {"sash": true})
	_man("xiao", Vector3(1.45, 0, 0), -PI * 0.5, {"head": "cap", "sleeve": 0.18})
	props["wind"] = 0.0
	props["pan"] = 0.6
	props["near"] = 1.5


func _act_lamp(delta: float) -> void:
	var t := scene_t
	var talk := 1.0 if scene_beat == 0 else 0.0
	var a := sin(t * 2.3) * 0.5 + 0.5
	var han := _with(KNEEL, {"torso": Vector3(0.10 + 0.08 * sin(t * 2.3), 0, 0), "head": Vector3(-0.06 + 0.05 * sin(t * 6.0) * talk, 0, 0),
		"arm_r": Vector3(-0.6 - 0.75 * a * talk, 0.1, -0.1), "elbow_r": Vector3(-0.95 + 0.6 * a * talk, 0, 0)})
	_to("han", han, delta, 6.0)
	var nod := maxf(0.0, sin(t * 2.0 + 1.0)) * 0.22 * talk
	var xiao := _with(KNEEL, {"torso": Vector3(0.12, 0, 0), "head": Vector3(nod, 0, 0)})
	if scene_beat == 1:
		# 무릎을 치며 탄식
		var k := _ease(beat_t, 0.0, 0.5)
		xiao["torso"] = Vector3(0.12 - 0.16 * k, 0, 0)
		xiao["head"] = Vector3(-0.10 * k + 0.05 * sin(t * 5.0), 0, 0)
		xiao["arm_r"] = Vector3(-1.2 * k - 0.2, 0.1, -0.15)
		xiao["elbow_r"] = Vector3(-0.5, 0, 0)
	_to("xiao", xiao, delta, 6.0)
	var fl: Node3D = props["flame"]
	fl.scale = Vector3(1.0 + 0.10 * sin(t * 17.0), 1.0 + 0.14 * sin(t * 13.0 + 1.0), 1.0)
	_sky.set_shader_parameter("glow_r", 0.50 + 0.010 * sin(t * 9.0) + 0.006 * sin(t * 23.0))
	# 밤이 깊어 가는 달
	var m := clampf(t / 9.0, 0.0, 1.0)
	props["moon"].position = Vector3(lerpf(1.95, 4.05, m), 2.35 + sin(m * PI) * 0.55, -3.85)


# 6. 한중: 해 뜨는 벼랑
func _set_cliff() -> void:
	_sky_set({"sun": Vector3(0.66, 0.47, 0.085), "sun_a": 1.0, "hills": 1.0, "horizon": 0.72, "amp": 0.36, "seed": 21.0, "glow": Vector2(0.64, 0.46), "glow_r": 0.85})
	# 건너편 벼랑의 잔도
	var f := Cut.new(44)
	f.poly(PackedVector2Array([Vector2(9.5, -3), Vector2(9.5, 7), Vector2(5.4, 6.8), Vector2(5.0, 5.0), Vector2(4.35, 4.1), Vector2(4.5, 2.6), Vector2(3.8, 1.7), Vector2(3.9, 0.4), Vector2(3.1, -0.9), Vector2(3.0, -3)]))
	_put("", f, Vector3(0, 0, -4.8), 0.50)
	var rd := Cut.new(45)
	rd.stroke([Vector2(3.05, 0.95), Vector2(10.0, 2.1)], 0.075, 0.075, 0.0, 1)
	rd.stroke([Vector2(3.05, 1.27), Vector2(10.0, 2.42)], 0.022, 0.022, 0.0, 1)
	for i in 15:
		var y := 0.95 + i * 0.0745
		var x := 3.1 + i * 0.45
		rd.rect(x - 0.015, y, 0.03, 0.34)
		rd.stroke([Vector2(x, y), Vector2(x + 0.34, y - 0.52)], 0.042, 0.042, 0.0, 1)
	# 잔도를 건너는 한의 군사들
	for i in 9:
		var at := Vector2(3.5 + i * 0.42, 1.06 + i * 0.0695)
		rd.disc(at + Vector2(0, 0.20), 0.055, 0.17)
		rd.disc(at + Vector2(-0.01, 0.42), 0.042, 0.048)
		rd.stroke([at + Vector2(0.05, 0.05), at + Vector2(0.02, 0.78)], 0.013, 0.013, 0.0, 1)
		if i % 4 == 1:
			rd.quad(at + Vector2(0.02, 0.86), at + Vector2(0.26, 0.82), at + Vector2(0.25, 0.60), at + Vector2(0.03, 0.62))
	_put("", rd, Vector3(0, 0, -4.4), 0.20)
	var g := Cut.new(46)
	g.poly(PackedVector2Array([Vector2(-14, -6), Vector2(-14, 0.35), Vector2(-5.2, 0.22), Vector2(-3.4, 0.06), Vector2(-1.4, 0.0), Vector2(-0.35, -0.03), Vector2(-0.18, -0.28),
		Vector2(-0.5, -0.75), Vector2(-0.35, -1.4), Vector2(-0.95, -2.4), Vector2(-0.8, -6)]))
	g.ground(-9, -0.6, 0.14, -0.02, 0.05, 0.8)
	_put("", g, Vector3(0, 0, -0.4))
	# 벼랑 끝의 굽은 소나무
	var p := Cut.new(48)
	p.stroke([Vector2(-4.7, 0.1), Vector2(-4.45, 1.0), Vector2(-4.85, 1.8), Vector2(-4.3, 2.7), Vector2(-3.7, 3.1)], 0.34, 0.12)
	for q in [[-4.75, 1.75, -1.1, 0.25], [-4.6, 2.2, 1.25, 0.12], [-4.2, 2.8, 1.35, 0.42], [-4.4, 2.6, -1.2, 0.5], [-3.7, 3.1, 0.8, 0.35]]:
		var s := Vector2(q[0], q[1])
		var e := s + Vector2(q[2], q[3])
		p.stroke([s, s.lerp(e, 0.5) + Vector2(0, 0.1), e], 0.09, 0.03)
		for i in 5:
			p.disc(s.lerp(e, 0.35 + 0.17 * i) + Vector2(0, 0.08 + 0.03 * (i % 2)), 0.36 - 0.03 * i, 0.10, 0.0, 0.05 * (i - 2))
	_put("", p, Vector3(0, 0, -0.9), 0.04)
	_man("han", Vector3(-0.95, 0, 0), PI * 0.5, {"sash": true, "waist": true}, 1.06)
	props["wind"] = 1.0
	props["pan"] = 1.3


func _act_cliff(delta: float) -> void:
	var t := scene_t
	_to("han", {"torso": Vector3(-0.03 + 0.012 * sin(t * 1.6), 0, 0), "head": Vector3(-0.12, 0, 0), "arm_r": Vector3(0.10, 0, -0.16), "elbow_r": Vector3(-0.25, 0, 0),
		"arm_l": Vector3(0.18, 0, 0.14), "elbow_l": Vector3(-0.8, 0, 0), "leg_l": Vector3(-0.10, 0, 0.05), "leg_r": Vector3(0.10, 0, -0.05)}, delta, 4.0)
	_sky.set_shader_parameter("sun", Vector3(0.66, lerpf(0.50, 0.36, clampf(t / 11.0, 0.0, 1.0)), 0.085))
