extends "res://src/story/prologue.gd"
## 형양의 서장: 유방의 목소리로 듣는 팽성의 참패, 여섯 장면(팽성의 술 → 새벽의 삼만 → 큰 바람 → 수레 → 안장 → 형양).
## 이야기의 근거는 『사기』 「항우본기」·「고조본기」·「유후세가」·「번역등관열전」(docs/history.md 23절). 생성형 AI 그림은 없다.
## 그림의 바탕(막·인형·소품·흐름)은 prologue.gd를 이어받는다. 시험: --jump prologue --era xingyang [--beat 말번호]

const XY_BEATS := [
	{"scene": "feast", "who": "liubang", "key": "p2_feast", "tell": true, "hold": 0.4},
	{"scene": "dawn", "who": "liubang", "key": "p2_dawn", "tell": true, "hold": 0.5},
	{"scene": "wind", "who": "liubang", "key": "p2_wind", "tell": true, "hold": 1.5},
	{"scene": "cart", "who": "liubang", "key": "p2_cart", "tell": true, "hold": 0.3},
	{"who": "xiahouying", "key": "p2_cart", "hold": 1.0},
	{"scene": "saddle", "who": "liubang", "key": "p2_saddle"},
	{"who": "zhangliang", "key": "p2_three", "hold": 1.4},
	{"scene": "stand", "who": "liubang", "key": "p2_end", "tell": true, "hold": 2.8},
]
const PAPER := Color(0.955, 0.895, 0.770)
const RED := Color(0.70, 0.13, 0.09)
const LAMP := Color(1.0, 0.83, 0.47)
const NAMED := ["영포", "팽월", "한신"]
## 말을 탄 사람
const RIDE := {"leg_r": Vector3(-1.15, 0, -0.30), "leg_l": Vector3(-1.15, 0, 0.30), "knee_r": Vector3(1.25, 0, 0), "knee_l": Vector3(1.25, 0, 0),
	"torso": Vector3(0.30, 0, 0), "head": Vector3(-0.12, 0, 0), "arm_l": Vector3(-0.75, 0, 0.10), "elbow_l": Vector3(-0.55, 0, 0)}
## 다리를 뻗고 뒤로 기대앉음(유방의 버릇: 箕踞)
const SPRAWL := {"hips_y": -0.70, "leg_r": Vector3(-1.45, 0, -0.22), "leg_l": Vector3(-1.95, 0, 0.16), "knee_r": Vector3(0.55, 0, 0), "knee_l": Vector3(1.75, 0, 0),
	"torso": Vector3(-0.22, 0, 0), "head": Vector3(0.10, 0, 0), "arm_l": Vector3(0.55, 0, 0.35), "elbow_l": Vector3(-0.30, 0, 0)}


const XY_CAPTIONS := {
	"feast": ["팽성의 술", "日置酒高會"],
	"dawn": ["새벽의 삼만", "晨擊漢軍"],
	"wind": ["큰 바람", "大風從西北而起"],
	"cart": ["수레", "如是者三"],
	"saddle": ["안장에 기대어", "誰可與共功者"],
	"stand": ["형양", "滎陽 · 기원전 205년"],
}
const XY_NAMES := {"liubang": "유방", "xiahouying": "하후영", "zhangliang": "장량"}
const XY_CAP_AT := {"feast": Vector2(118, 58), "dawn": Vector2(108, 70), "wind": Vector2(700, 52), "cart": Vector2(1250, 84), "saddle": Vector2(108, 76), "stand": Vector2(108, 76)}


func _init() -> void:
	beats = XY_BEATS
	captions = XY_CAPTIONS
	names = XY_NAMES
	seals = {}
	cap_pale = ["feast"]
	cap_at = XY_CAP_AT


func _air_of(id: String) -> Color:
	match id:
		"wind":
			return Color(0.58, 0.53, 0.44)
		"feast":
			return Color(0.72, 0.58, 0.40)
	return Color(0.80, 0.69, 0.52)


# ---------- 인형을 꾸미는 것 ----------
## 마디가 이어진 긴 띠(소매·관끈). 마디 목록을 돌려준다
func _tail(par: Node3D, at: Vector3, n: int, seg: float, w0: float, w1: float, mat: Material) -> Array:
	var out: Array = []
	var p: Node3D = par
	for i in n:
		var s := Node3D.new()
		s.position = at if i == 0 else Vector3(0, -seg, 0)
		p.add_child(s)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.014, seg * 1.08, lerpf(w0, w1, float(i) / maxf(1.0, n - 1)))
		mi.mesh = bm
		mi.position = Vector3(0, -seg * 0.5, 0)
		mi.material_override = mat
		s.add_child(mi)
		out.append(s)
		p = s
	return out


## 춤추는 긴 소매 두 가닥: 손목에서 이어져 손을 통째로 덮는다(손은 처음부터 끝까지 소매 속에 있다)
func _long_sleeves(d: Node3D, n: int, seg: float, w0: float, w1: float, mat: Material) -> void:
	var out: Array = []
	for side in ["r", "l"]:
		d.skel.set_bone_pose_scale(d.skel.find_bone("DEF-hand." + side.to_upper()), Vector3.ONE * 0.01)
		out.append(_tail(_limb(d, "elbow", side), Vector3(0, -FORE + 0.02, 0), n, seg, w0, w1, mat))
	d.set_meta("sl", out)


func _dark(haze: float = 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://src/story/shade.gdshader")
	m.set_shader_parameter("haze", haze)
	m.set_shader_parameter("air", _air)
	m.set_shader_parameter("rim", 0.0)
	return m


## 유방: 대껍질로 엮은 높은 관(劉氏冠)과 붉은 관끈 두 가닥
func _king(id: String, at: Vector3, yaw: float, look: Dictionary = {}, sc: float = 1.0) -> Node3D:
	var l := look.duplicate()
	l.merge({"head": "bun", "sleeve": 0.16, "skirt": 0.78})
	var d := _man(id, at, yaw, l, sc)
	var head: Node3D = d.j["head"]
	# 이마에서 뒤로 비스듬히 솟은 긴 판(長冠)
	for q in [[Vector3(0.095, 0.06, 0.33), Vector3(0, 0.262, -0.075), 0.50], [Vector3(0.095, 0.05, 0.11), Vector3(0, 0.338, -0.265), 0.02], [Vector3(0.115, 0.075, 0.12), Vector3(0, 0.185, 0.045), 0.35]]:
		var hat := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = q[0]
		hat.mesh = bm
		hat.position = q[1]
		hat.rotation.x = q[2]
		head.add_child(hat)
		_ink(hat, 0.0, 0.0)
	var red := _flat(RED)
	d.set_meta("strings", [_tail(head, Vector3(0.05, 0.20, -0.13), 5, 0.085, 0.045, 0.025, red), _tail(head, Vector3(-0.05, 0.20, -0.13), 4, 0.085, 0.045, 0.025, red)])
	return d


## 네 박자로 내닫는 말. 앞은 −X(dir 1) 또는 +X(dir −1)
func _steed(id: String, at: Vector3, dir: float, sc: float, haze: float = 0.0, man: int = 0) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.scale = Vector3(dir * sc, sc, sc)
	stage.add_child(n)
	var fr: Array = []
	for f in 4:
		var c := Cut.new(60 + f)
		c.gallop(Vector2.ZERO, f)
		if man > 0:
			c.rider(Vector2(0, [0.10, 0.0, 0.06, -0.02][f]), man == 1)
		var mi := MeshInstance3D.new()
		mi.mesh = c.mesh()
		_ink(mi, haze, 0.0)
		n.add_child(mi)
		fr.append(mi)
	# 선 자세
	var sc2 := Cut.new(66)
	sc2.horse(Vector2.ZERO, 0.0)
	if man > 0:
		sc2.rider(Vector2(0.02, 0.0), man == 1)
	var sm := MeshInstance3D.new()
	sm.mesh = sc2.mesh()
	_ink(sm, haze, 0.0)
	n.add_child(sm)
	fr.append(sm)
	n.set_meta("frames", fr)
	n.set_meta("base", at)
	if id != "":
		props[id] = n
	return n


## 달리는 박자를 고른다. fps가 0이면 서 있다(4)
func _run_frames(n: Node3D, t: float, fps: float = 11.0) -> int:
	var fr: Array = n.get_meta("frames")
	var k := int(maxf(0.0, t) * fps) % 4 if fps > 0.0 else 4
	for i in 5:
		(fr[i] as Node3D).visible = i == k
	return k


## 흐르는 것들(먼지·바람결·나뭇잎): [마디, x 빠르기, y 빠르기, 왼쪽 끝, 오른쪽 끝, 돌기]
func _bit(c: Cut, at: Vector3, v: Vector2, x0: float, x1: float, spin: float = 0.0, haze: float = 0.0, mat: Material = null) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = c.mesh()
	mi.position = at
	stage.add_child(mi)
	if mat != null:
		mi.material_override = mat
	else:
		_ink(mi, haze, 0.0)
	if not props.has("bits"):
		props["bits"] = []
	props["bits"].append([mi, v.x, v.y, x0, x1, spin, at.y])


func _blow(delta: float, k: float = 1.0) -> void:
	for b in props.get("bits", []):
		var n: Node3D = b[0]
		n.visible = k > 0.02
		n.position.x += b[1] * k * delta
		n.position.y += b[2] * k * delta
		n.rotation.z += b[5] * k * delta
		if (b[1] > 0.0 and n.position.x > b[4]) or (b[1] < 0.0 and n.position.x < b[3]):
			n.position.x = b[3] if b[1] > 0.0 else b[4]
			n.position.y = b[6]


func _banner(par_z: float, x: float, y0: float, h: float, g: String, haze: float, w: float = 0.62) -> Node3D:
	var n := Node3D.new()
	n.position = Vector3(x, y0, par_z)
	stage.add_child(n)
	var c := Cut.new(70)
	c.rect(-0.025, 0, 0.05, h)
	c.quad(Vector2(0.025, h - 0.06), Vector2(w, h - 0.12), Vector2(w * 0.94, h * 0.56), Vector2(0.025, h * 0.54))
	var mi := MeshInstance3D.new()
	mi.mesh = c.mesh()
	_ink(mi, haze, 0.0)
	n.add_child(mi)
	if g != "":
		_glyph(n, g, Vector3(w * 0.50, h * 0.77, 0.03), w * 0.72, Color(0.93, 0.80, 0.58).lerp(_air, haze * 0.7))
	return n


func _act(delta: float) -> void:
	super(delta)
	if scene_id == "" or stage == null:
		return
	var wind: float = props.get("wind", 0.25)
	for m in men.values():
		if not m.has_meta("strings"):
			continue
		for ch in m.get_meta("strings"):
			for i in ch.size():
				(ch[i] as Node3D).rotation.x = ((0.30 + 1.05 * wind) if i == 0 else 0.05 * wind) + sin(scene_t * 6.0 - i * 0.8) * (0.04 + 0.16 * wind)


## 이 말이 흐른 정도(0~1)
func _part_of(pad: float = 0.0) -> float:
	return clampf(beat_t / maxf(1.0, beat_len - pad), 0.0, 1.0) if _spoken else 0.0


# ---------- 1. 팽성의 술: 날마다 잔치 ----------
func _set_feast() -> void:
	_sky_set({"hills": 0.0, "glow": Vector2(0.56, 0.52), "glow_r": 0.66, "seed": 3.0})
	var g := Cut.new(34)
	g.rect(-14, -6, 28, 6.02)
	_put("", g, Vector3(0, 0, -0.7))
	# 열린 문밖: 밤의 팽성 지붕과 수없이 꽂힌 한의 깃발
	var out := Cut.new(35)
	out.house(-6.6, 3.0, 1.5, 0.8)
	out.house(-2.9, 2.5, 1.3, 0.7)
	out.house(0.3, 3.2, 1.6, 0.85)
	out.house(4.0, 2.8, 1.4, 0.75)
	for i in 26:
		var x := -7.2 + i * 0.57 + 0.12 * (i % 3)
		var h := 2.5 + 0.35 * ((i * 5) % 4)
		out.rect(x, 0, 0.028, h)
		out.quad(Vector2(x + 0.028, h), Vector2(x + 0.36, h - 0.03), Vector2(x + 0.33, h - 0.55), Vector2(x + 0.028, h - 0.52))
	_put("", out, Vector3(0, 0.15, -6.2), 0.62)
	# 기둥과 들보, 늘어뜨린 휘장
	var c := Cut.new(38)
	for x in [-5.1, -1.75, 1.7, 4.85]:
		c.rect(x, 0, 0.26, 5)
	c.rect(-7, 3.70, 14, 0.34)
	c.rect(-7, 3.44, 14, 0.07)
	for i in 5:
		var x := -5.0 + i * 3.3 - 1.6
		var pts := PackedVector2Array([Vector2(x, 3.8)])
		for k in 13:
			var t := k / 12.0
			pts.append(Vector2(x + 3.3 * t, 3.72 - 0.62 * sin(t * PI) - 0.10 * absf(sin(t * PI * 3.0))))
		pts.append(Vector2(x + 3.3, 3.8))
		c.poly(pts)
		c.poly(PackedVector2Array([Vector2(x - 0.16, 3.8), Vector2(x + 0.16, 3.8), Vector2(x + 0.22, 2.35), Vector2(x - 0.20, 2.42)]))
	_put("", c, Vector3(0, 0, -2.6), 0.12)
	# 등롱
	props["lamps"] = []
	for i in 4:
		var n := Node3D.new()
		n.position = Vector3([-3.35, -0.55, 1.95, 3.95][i], 3.46, -2.2)
		stage.add_child(n)
		var fr := Cut.new(39)
		fr.rect(-0.012, -0.34, 0.024, 0.36)
		fr.disc(Vector2(0, -0.62), 0.235, 0.275)
		fr.rect(-0.12, -0.93, 0.24, 0.06)
		fr.rect(-0.012, -1.18, 0.024, 0.28)
		var a := MeshInstance3D.new()
		a.mesh = fr.mesh()
		_ink(a, 0.0, 0.0)
		n.add_child(a)
		for k in 4:
			var lc := Cut.new(1)
			lc.disc(Vector2(-0.159 + 0.106 * k, -0.62), 0.045, [0.17, 0.235, 0.235, 0.17][k], 0.0, 0.0, 14)
			var b := MeshInstance3D.new()
			b.mesh = lc.mesh()
			b.material_override = _flat(LAMP)
			b.position.z = 0.02
			n.add_child(b)
		props["lamps"].append(n)
	# 높은 자리와 상
	var ds := Cut.new(42)
	ds.rect(1.35, 0, 2.75, 0.30)
	ds.rect(1.20, 0.27, 3.05, 0.07)
	_put("", ds, Vector3(0, 0, -0.35))
	var tb := Cut.new(43)
	tb.rect(0.25, 0.52, 1.35, 0.06)
	tb.rect(0.36, 0, 0.07, 0.54)
	tb.rect(1.42, 0, 0.07, 0.54)
	tb.poly(PackedVector2Array([Vector2(0.40, 0.58), Vector2(0.74, 0.58), Vector2(0.82, 0.84), Vector2(0.66, 1.03), Vector2(0.66, 1.12), Vector2(0.48, 1.12), Vector2(0.48, 1.03), Vector2(0.32, 0.84)]))
	tb.disc(Vector2(1.14, 0.62), 0.20, 0.045)
	for q in [[1.03, 0.69], [1.15, 0.69], [1.26, 0.69], [1.09, 0.78], [1.20, 0.78]]:
		tb.disc(Vector2(q[0], q[1]), 0.062, 0.062)
	_put("table", tb, Vector3(0, 0, 0.16))
	# 술독 더미
	var jr := Cut.new(44)
	for q in [[-4.45, 0.0, 1.0], [-3.92, 0.0, 0.92], [-4.18, 0.62, 0.85]]:
		var at := Vector2(q[0], q[1])
		var s: float = q[2]
		jr.disc(at + Vector2(0, 0.32) * s, 0.27 * s, 0.32 * s)
		jr.rect(at.x - 0.11 * s, at.y + 0.56 * s, 0.22 * s, 0.13 * s)
	_put("", jr, Vector3(0, 0, -1.3), 0.12)
	_king("king", Vector3(2.75, 0.33, -0.05), -PI * 0.5, {"skirt": 0.34})
	var cup := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.075
	cm.bottom_radius = 0.045
	cm.height = 0.09
	cup.mesh = cm
	cup.position = Vector3(0, -PALM_AT, 0.05)
	_limb(men["king"], "hand").add_child(cup)
	_ink(cup, 0.0, 0.0)
	# 춤추는 사람: 긴 소매
	var d := _man("dance", Vector3(-1.05, 0, 0.05), PI * 0.5, {"head": "bun", "skirt": 0.92, "sleeve": 0.075}, 0.93)
	var ink := _dark(0.0)
	_long_sleeves(d, 9, 0.115, 0.11, 0.06, ink)
	# 취한 장수들과 북 치는 악사
	_man("a", Vector3(-2.95, 0, -0.55), PI * 0.5, {"head": "scarf", "armored": true, "skirt": 0.5, "sleeve": 0.10}, 1.05, 0.10)
	_man("b", Vector3(-3.65, 0, -1.0), PI * 0.5, {"head": "cap", "skirt": 0.7, "sleeve": 0.13}, 0.98, 0.20)
	_man("drummer", Vector3(0.35, 0, -1.7), -PI * 0.5, {"head": "bun", "skirt": 0.6, "sleeve": 0.09}, 0.96, 0.24)
	var dr := Cut.new(47)
	dr.disc(Vector2(-0.42, 0.55), 0.25, 0.30)
	dr.rect(-0.62, 0, 0.05, 0.4)
	dr.rect(-0.27, 0, 0.05, 0.4)
	_put("", dr, Vector3(0.1, 0, -1.65), 0.22)
	props["wind"] = 0.05
	props["pan"] = 0.7
	Game.sfx("jar", -9.0, 1.1)


func _act_feast(delta: float) -> void:
	var t := scene_t
	# 끝에 가서 땅이 울리고 등불이 흔들린다
	var omen := _ease(_part_of(0.4), 0.72, 0.90)
	if omen > 0.05 and not props.get("rumble", false):
		props["rumble"] = true
		Game.sfx("quake", -13.0, 0.62)
		Game.sfx("gallop", -17.0, 0.8)
	var live := 1.0 - omen
	# 유방: 잔을 높이 들었다가 마신다 → 잔이 멈춘다
	var sip := 0.5 - 0.5 * cos(t * 1.55)
	var king := _with(SPRAWL, {"arm_r": Vector3(lerpf(-1.55, -1.05, sip), 0.12, -0.10), "elbow_r": Vector3(lerpf(-0.45, -1.95, sip), 0, 0),
		"torso": Vector3(-0.22 - 0.10 * sip, 0, 0), "head": Vector3(0.10 - 0.42 * sip + 0.05 * sin(t * 8.0) * (1.0 - sip), 0, 0)})
	if omen > 0.3:
		king["arm_r"] = Vector3(-1.05, 0.12, -0.10)
		king["elbow_r"] = Vector3(-0.85, 0, 0)
		king["torso"] = Vector3(0.02, 0, 0)
		king["head"] = Vector3(-0.05, 0, 0)
	_to("king", king, delta, 7.0)
	# 춤: 몸을 돌리며 소매를 뿌린다
	var d: Node3D = men["dance"]
	d.rotation.y = PI * 0.5 + sin(t * 1.7) * 1.05 * live
	d.position.x = -1.05 + 0.28 * sin(t * 0.85) * live
	var a := sin(t * 2.6)
	_to("dance", {"torso": Vector3(-0.10 + 0.10 * a * live, 0, 0.12 * a * live), "head": Vector3(-0.05, 0.3 * a * live, 0),
		"arm_r": Vector3(-1.6 - 0.95 * a * live, 0, -0.35), "elbow_r": Vector3(-0.25, 0, 0), "arm_l": Vector3(-1.2 + 0.95 * a * live, 0, 0.35), "elbow_l": Vector3(-0.25, 0, 0),
		"leg_r": Vector3(-0.22 * a * live, 0, -0.03), "leg_l": Vector3(0.22 * a * live, 0, 0.03), "knee_r": Vector3(0.25 * maxf(0.0, a), 0, 0), "knee_l": Vector3(0.25 * maxf(0.0, -a), 0, 0)}, delta, 8.0)
	var sl: Array = d.get_meta("sl")
	for s in 2:
		var ch: Array = sl[s]
		for i in ch.size():
			var ph := t * 5.2 - i * 0.55 + s * PI
			(ch[i] as Node3D).rotation.x = (sin(ph) * 0.34 + 0.10) * live + (0.55 if i == 0 else 0.0)
	for id in ["a", "b"]:
		var r := absf(sin(t * (5.0 if id == "a" else 5.7) + (0.0 if id == "a" else 1.0))) * live
		var up := maxf(0.0, sin(t * 1.3 + (0.5 if id == "a" else 2.4))) * live
		_to(id, _with(KNEEL, {"torso": Vector3(0.05 + 0.20 * r, 0, 0), "head": Vector3(-0.22 * r, 0, 0), "arm_r": Vector3(-0.6 - 1.0 * up, 0, -0.1), "elbow_r": Vector3(-0.9 + 0.3 * up, 0, 0)}), delta, 9.0)
	var bt := sin(t * 7.8)
	_to("drummer", _with(KNEEL, {"torso": Vector3(0.12, 0, 0), "arm_r": Vector3(-0.95 - 0.35 * bt * live, 0, -0.05), "arm_l": Vector3(-0.95 + 0.35 * bt * live, 0, 0.05),
		"elbow_r": Vector3(-0.55, 0, 0), "elbow_l": Vector3(-0.55, 0, 0)}), delta, 16.0)
	for i in props["lamps"].size():
		(props["lamps"][i] as Node3D).rotation.z = sin(t * (1.4 + 0.13 * i) + i) * 0.025 + sin(t * 11.0 + i * 1.3) * 0.085 * omen
	(props["table"] as Node3D).position.y = absf(sin(t * 21.0)) * 0.014 * omen
	_sky.set_shader_parameter("glow_r", 0.66 - 0.13 * omen + (0.010 * sin(t * 9.0) + 0.006 * sin(t * 23.0)) * (1.0 + 2.0 * omen))


# ---------- 2. 새벽의 삼만: 항우가 해를 마주 보고 달린다 ----------
func _set_dawn() -> void:
	_sky_set({"sun": Vector3(0.80, 0.60, 0.115), "sun_a": 1.0, "hills": 0.85, "horizon": 0.66, "amp": 0.17, "seed": 17.0, "glow": Vector2(0.70, 0.52), "glow_r": 0.85})
	var g := Cut.new(80)
	g.ground(-14, 62, 0.0, 0.0, 0.06, 0.8)
	_put("ground", g, Vector3(0, 0, -0.5))
	# 한군의 진영: 아직 자고 있는 군막과 깃발
	props["camp"] = []
	for i in 9:
		var n := Node3D.new()
		var x := 3.0 + i * 2.35 + 0.5 * (i % 2)
		n.position = Vector3(x, 0, -1.5 - 0.5 * (i % 2))
		stage.add_child(n)
		var c := Cut.new(82 + i)
		c.tent(Vector2.ZERO, 1.05 + 0.12 * (i % 3), 1.45 + 0.2 * (i % 2))
		var mi := MeshInstance3D.new()
		mi.mesh = c.mesh()
		_ink(mi, 0.20 + 0.10 * (i % 2), 0.0)
		n.add_child(mi)
		var b := _banner(-1.45 - 0.5 * (i % 2), x + 1.15, 0.0, 2.75, "漢" if i % 2 == 0 else "", 0.10 + 0.10 * (i % 2), 0.66)
		props["camp"].append([n, b, x])
	# 뒤따르는 기병: 두 겹
	for i in 7:
		_steed("r%d" % i, Vector3(-4.6 - i * 1.55 + 0.4 * (i % 2), 0.16, -2.6), -1.0, 0.86, 0.30, 1 if i % 3 != 1 else 2)
	for i in 6:
		_steed("q%d" % i, Vector3(-3.4 - i * 1.9, 0.30, -4.8), -1.0, 0.80, 0.52, 1 if i % 3 != 0 else 2)
	# 항우
	_steed("horse", Vector3(-6.4, 0, 0), -1.0, 1.10)
	var k := _man("xiang", Vector3(-6.4, 0.52, 0), PI * 0.5, {"head": "crest", "armored": true, "skirt": 0.36, "sleeve": 0.0, "weapon": "ji", "cape": true}, 1.12)
	k.set_meta("dummy", true)
	# 달아나는 한군
	for i in 5:
		_man("f%d" % i, Vector3(1.9 + i * 0.95, 0, -0.15 - 0.35 * (i % 2)), PI * 0.5, {"head": "scarf", "robe": 0.5, "skirt": 0.36, "sleeve": 0.0}, [1.0, 0.95, 1.03, 0.97, 1.0][i], 0.06 + 0.08 * (i % 2))
	# 말발굽 먼지
	for i in 8:
		var c := Cut.new(100 + i)
		for q in 4:
			c.disc(Vector2(q * 0.20 - 0.3, 0.035 * (q % 2)), 0.20 - 0.025 * q, 0.075)
		_bit(c, Vector3(-4.0 + i * 0.7, 0.06 + 0.05 * (i % 3), 0.1 - 0.3 * (i % 2)), Vector2(-3.4 - 0.35 * (i % 4), 0.16), -5.4, 0.9, 0.0, 0.74)
	props["wind"] = 0.9
	props["pan"] = 0.6
	props["run"] = 0.0
	Game.sfx("horn", -9.0, 0.82)
	Game.sfx("gallop", -7.0, 0.95)


func _act_dawn(delta: float) -> void:
	var t := scene_t
	var p := _part_of(0.4)
	var fast := 5.4
	props["run"] += fast * delta
	var run: float = props["run"]
	(props["ground"] as Node3D).position.x = -fmod(run, 40.0)
	var come := _ease(t, 0.2, 2.2)
	var hx := lerpf(-6.4, -1.15, come) + 0.10 * sin(t * 1.3)
	var h: Node3D = props["horse"]
	h.position.x = hx
	var f := _run_frames(h, t, 12.0)
	var lift: float = [0.10, 0.0, 0.06, -0.02][f]
	var x: Node3D = men["xiang"]
	x.position = Vector3(hx - 0.10, 0.50 + lift * 1.1, 0)
	# 창을 세웠다가 앞으로 내리꽂는다
	var hit := absf(sin(t * 1.9))
	_to("xiang", _with(RIDE, {"arm_r": Vector3(lerpf(-2.35, -1.15, hit), 0.0, -0.15), "elbow_r": Vector3(lerpf(-0.65, -0.12, hit), 0, 0), "wrist_r": Vector3(lerpf(0.4, 0.05, hit), 0, 0)}), delta, 10.0)
	for i in 7:
		var r: Node3D = props["r%d" % i]
		r.position.x = (r.get_meta("base") as Vector3).x + 3.6 * come + 0.12 * sin(t * 1.7 + i)
		_run_frames(r, t + i * 0.13, 11.0)
	for i in 6:
		var r: Node3D = props["q%d" % i]
		r.position.x = (r.get_meta("base") as Vector3).x + 2.6 * come + 0.10 * sin(t * 1.4 + i * 2.0)
		_run_frames(r, t + i * 0.19, 10.0)
	# 군막과 깃발이 말 앞에서 하나씩 쓰러진다
	var idx := 0
	for q in props["camp"]:
		var nx: float = q[2] - run * 0.62
		var n: Node3D = q[0]
		var b: Node3D = q[1]
		n.position.x = nx
		b.position.x = nx + 1.15
		var fall := smoothstep(1.5, -0.5, nx)
		n.scale = Vector3(1.0 + 0.25 * fall, lerpf(1.0, 0.22, fall), 1.0)
		n.rotation.z = -0.10 * fall
		b.rotation.z = -1.42 * smoothstep(1.2, -0.2, nx + 1.15)
		if fall > 0.4 and not q.has("fell") and nx > -3.0:
			q.append("fell")
			Game.sfx("crack", -15.0, 0.9)
		idx += 1
	# 한군: 놀라 달아난다. 한낮이 되면 아무도 없다
	var gone := _ease(p, 0.45, 0.82)
	for i in 5:
		var m: Node3D = men["f%d" % i]
		m.position.x = 1.9 + i * 0.95 + 0.25 * sin(t * 1.1 + i) + gone * 5.5 + 2.6 * (1.0 - come)
		var w := _walk({"torso": Vector3(0.34, 0, 0), "head": Vector3(-0.2, 0, 0), "arm_r": Vector3(-1.9 + 0.5 * sin(t * 9.0 + i), 0, -0.3), "elbow_r": Vector3(-0.5, 0, 0),
			"arm_l": Vector3(-1.6 - 0.5 * sin(t * 9.0 + i), 0, 0.3), "elbow_l": Vector3(-0.5, 0, 0)}, t * 1.55 + i * 0.7, 1.7)
		_to("f%d" % i, w, delta, 14.0)
	_blow(delta, 1.0)
	if t > 2.0 and not props.get("cry", false):
		props["cry"] = true
		Game.sfx("roar", -11.0, 0.86)
	if t > 3.4 and not props.get("again", false):
		props["again"] = true
		Game.sfx("gallop", -9.0, 1.0)
	# 해: 새벽에서 한낮으로
	var up := _ease(p, 0.35, 0.95)
	_sky.set_shader_parameter("sun", Vector3(0.80, lerpf(0.60, 0.20, up), lerpf(0.115, 0.075, up)))
	_sky.set_shader_parameter("glow", Vector2(0.70, lerpf(0.52, 0.30, up)))


# ---------- 3. 큰 바람: 세 겹 포위를 흩는다 ----------
func _set_wind() -> void:
	_sky_set({"sun_a": 0.0, "hills": 0.7, "horizon": 0.58, "amp": 0.16, "seed": 26.0, "water": 1.0, "night": 0.42, "glow": Vector2(0.60, 0.40), "glow_r": 0.86})
	# 강을 메운 것: 부러진 창과 방패, 깃발, 뒤집힌 수레바퀴
	var rv := Cut.new(110)
	for i in 34:
		var x := -7.4 + i * 0.45 + rv.rnd(-0.15, 0.15)
		var y := rv.rnd(-0.10, 0.16)
		var a := rv.rnd(0.5, 2.6)
		rv.stroke([Vector2(x, y), Vector2(x + cos(a) * 0.95, y + sin(a) * 0.62)], 0.035, 0.03, 0.0, 1)
		if i % 4 == 0:
			rv.disc(Vector2(x + 0.2, y + 0.10), 0.36, 0.13, 0.0, rv.rnd(-0.4, 0.4))
		if i % 6 == 2:
			rv.quad(Vector2(x, y + 0.1), Vector2(x + 0.8, y + 0.02), Vector2(x + 0.7, y + 0.30), Vector2(x + 0.05, y + 0.36))
	rv.ring(Vector2(-3.4, 0.12), 0.52, 0.06)
	rv.ring(Vector2(4.6, 0.06), 0.48, 0.06)
	_put("", rv, Vector3(0, 0.02, -3.3), 0.34)
	var bank := Cut.new(112)
	bank.ground(-14, 14, 0.0, 0.02, 0.06, 0.8)
	_put("", bank, Vector3(0, 0, -0.5))
	# 세 겹으로 에워싼 초군: 창의 숲
	props["rows"] = []
	for r in 3:
		var n := Node3D.new()
		var z: float = [-7.4, -5.6, -1.9][r]
		n.position = Vector3(0, [0.62, 0.42, 0.0][r], z)
		stage.add_child(n)
		var c := Cut.new(114 + r)
		var cnt: int = [40, 30, 13][r]
		var span: float = [17.0, 14.5, 10.2][r]
		for i in cnt:
			var x := -span * 0.5 + span * i / (cnt - 1) + c.rnd(-0.08, 0.08)
			# 가까운 줄은 가운데가 비어 있다(유방이 갇힌 자리)
			if r == 2 and absf(x - 0.7) < 2.5:
				continue
			c.poly(PackedVector2Array([Vector2(x - 0.17, 0.0), Vector2(x + 0.17, 0.0), Vector2(x + 0.14, 0.55), Vector2(x + 0.19, 0.92), Vector2(x + 0.09, 1.08), Vector2(x - 0.09, 1.08), Vector2(x - 0.19, 0.92), Vector2(x - 0.13, 0.55)]))
			c.disc(Vector2(x + 0.01, 1.19), 0.085, 0.11)
			c.rect(x - 0.03, 1.27, 0.08, 0.09)
			if i % 2 == 0:
				c.poly(PackedVector2Array([Vector2(x - 0.26, 0.24), Vector2(x + 0.06, 0.24), Vector2(x + 0.06, 0.78), Vector2(x - 0.02, 0.90), Vector2(x - 0.10, 0.86), Vector2(x - 0.18, 0.90), Vector2(x - 0.26, 0.78)]))
			c.stroke([Vector2(x + 0.16, 0.2), Vector2(x + 0.20 + c.rnd(-0.05, 0.05), 2.2 + c.rnd(-0.1, 0.15))], 0.03, 0.022, 0.0, 1)
			c.tri(Vector2(x + 0.16, 2.2), Vector2(x + 0.25, 2.2), Vector2(x + 0.21, 2.46))
		var mi := MeshInstance3D.new()
		mi.mesh = c.mesh()
		_ink(mi, [0.60, 0.44, 0.12][r], 0.0)
		n.add_child(mi)
		props["rows"].append(n)
	props["flags"] = []
	for q in [[-3.7, 0.0, -1.95, "楚", 0.10], [4.3, 0.0, -1.95, "楚", 0.10], [-1.3, 0.42, -5.5, "楚", 0.42], [2.9, 0.42, -5.5, "", 0.42], [0.6, 0.62, -7.3, "楚", 0.58]]:
		props["flags"].append(_banner(q[2], q[0], q[1], 3.3, q[3], q[4], 0.86))
	# 꺾이는 나무
	var tr := Node3D.new()
	tr.position = Vector3(-3.15, 0, -0.75)
	stage.add_child(tr)
	var lo := Cut.new(120)
	lo.stroke([Vector2(0, -0.1), Vector2(0.08, 0.7), Vector2(0.02, 1.45)], 0.34, 0.24)
	var lm := MeshInstance3D.new()
	lm.mesh = lo.mesh()
	_ink(lm, 0.02, 0.0)
	tr.add_child(lm)
	var top := Node3D.new()
	top.position = Vector3(0.02, 1.42, 0)
	tr.add_child(top)
	var hi := Cut.new(121)
	hi.stroke([Vector2.ZERO, Vector2(0.10, 0.7), Vector2(0.34, 1.5)], 0.25, 0.10)
	for i in 8:
		var a := Vector2(0.06 + 0.04 * i, 0.35 + 0.16 * i)
		var e := a + Vector2(hi.rnd(0.5, 1.2) * (1.0 if i % 3 != 1 else -0.7), hi.rnd(0.2, 0.7))
		hi.stroke([a, a.lerp(e, 0.5) + Vector2(0, 0.1), e], 0.075, 0.02, 0.0, 3)
		for k in 9:
			hi.disc(a.lerp(e, hi.rnd(0.3, 1.1)) + Vector2(hi.rnd(-0.1, 0.1), hi.rnd(-0.1, 0.1)), 0.13, 0.055, 0.0, hi.rnd(-1.0, 1.0), 8)
	var hm := MeshInstance3D.new()
	hm.mesh = hi.mesh()
	_ink(hm, 0.02, 0.0)
	top.add_child(hm)
	props["tree"] = top
	# 유방과 남은 기병 셋
	_steed("mine", Vector3(0.95, 0, 0.05), -1.0, 0.98)
	_king("king", Vector3(0.85, 0.44, 0.05), PI * 0.5, {"skirt": 0.40})
	for i in 3:
		_steed("g%d" % i, Vector3([-0.75, 2.45, -1.75][i], 0.03, [-0.35, -0.45, -0.25][i]), -1.0, 0.90, 0.08, 1)
	# 바람결 · 모래 · 나뭇잎 · 기와
	for i in 26:
		var c := Cut.new(130 + i)
		var ln := c.rnd(1.2, 3.4)
		c.stroke([Vector2.ZERO, Vector2(ln * 0.4, -0.10 + c.rnd(-0.05, 0.05)), Vector2(ln, -0.42)], 0.030, 0.006, 0.0, 4)
		_bit(c, Vector3(c.rnd(-9, 7), c.rnd(0.3, 4.2), 0.5 - 0.9 * (i % 3)), Vector2(c.rnd(9, 15), -1.6), -10.0, 8.0, 0.0, 0.34 + 0.12 * (i % 3))
	for i in 26:
		var c := Cut.new(160 + i)
		if i % 5 == 0:
			c.poly(PackedVector2Array([Vector2(-0.17, -0.06), Vector2(0.17, -0.10), Vector2(0.19, 0.04), Vector2(-0.15, 0.09)]))
		else:
			c.disc(Vector2.ZERO, 0.075, 0.03, 0.0, 0.0, 8)
		_bit(c, Vector3(c.rnd(-9, 7), c.rnd(0.2, 4.0), 0.55 - 0.4 * (i % 2)), Vector2(c.rnd(6, 11), -0.7), -9.0, 8.0, c.rnd(-9, 9), 0.05)
	props["wind"] = 0.1
	props["pan"] = 0.7


func _act_wind(delta: float) -> void:
	var t := scene_t
	var p := _part_of(1.4)
	var gust := _ease(p, 0.52, 0.72)
	if gust > 0.02 and not props.get("howl", false):
		props["howl"] = true
		Game.sfx("gale", -2.0, 0.9)
	props["wind"] = 0.15 + 1.25 * gust
	_blow(delta, 0.10 + 0.95 * gust)
	for b in props["bits"]:
		(b[0] as Node3D).visible = gust > 0.05
	# 창의 숲이 떠밀려 눕고 흩어진다
	for i in props["rows"].size():
		var n: Node3D = props["rows"][i]
		var k := _ease(p, 0.56 + 0.04 * i, 0.88)
		n.rotation.z = -0.055 * k + 0.012 * sin(t * 6.0 + i) * gust
		n.position.x = [0.25, 0.5, 1.6][i] * k * k + 0.05 * sin(t * 1.5 + i)
		n.scale.y = lerpf(1.0, [0.90, 0.82, 0.62][i], k)
	for i in props["flags"].size():
		var b: Node3D = props["flags"][i]
		var k := _ease(p, 0.58 + 0.05 * i, 0.72 + 0.05 * i)
		b.rotation.z = -0.05 * sin(t * 2.0 + i) * (1.0 - k) - 1.25 * k
		b.position.x += k * delta * 5.0
		b.position.y += k * delta * 0.5 * (1.0 if i % 2 == 0 else 0.0)
	var snap := _ease(p, 0.64, 0.70)
	(props["tree"] as Node3D).rotation.z = -0.05 * sin(t * 1.6) - 0.34 * gust - 1.15 * snap
	if snap > 0.05 and not props.get("snap", false):
		props["snap"] = true
		Game.sfx("crack", -3.0, 0.7)
	# 유방: 이리저리 둘러보다가, 바람이 불자 그 틈으로 빠져나간다
	var go := _ease(p, 0.74, 1.0)
	var away := maxf(0.0, beat_t - beat_len * 0.80) if _spoken else 0.0
	var dx := go * go * 2.2 + away * away * 1.4
	var h: Node3D = props["mine"]
	h.position.x = 0.95 + dx
	var f := 0
	if go > 0.02:
		f = _run_frames(h, t, 12.0)
	else:
		_run_frames(h, 0.0, 0.0)
		f = 1
	men["king"].position = Vector3(0.83 + dx, 0.43 + [0.10, 0.0, 0.06, -0.02][f], 0.05)
	var look := sin(t * 1.5) * (1.0 - gust)
	men["king"].rotation.y = PI * 0.5 + 0.55 * look
	_to("king", _with(RIDE, {"torso": Vector3(lerpf(0.12, 0.55, gust), 0, 0), "head": Vector3(lerpf(-0.05, 0.15, gust), 0.5 * look, 0),
		"arm_r": Vector3(lerpf(-0.75, -2.0, gust), 0.3 * gust, -0.1), "elbow_r": Vector3(lerpf(-0.6, -1.35, gust), 0, 0)}), delta, 7.0)
	for i in 3:
		var g: Node3D = props["g%d" % i]
		g.position.x = (g.get_meta("base") as Vector3).x + dx * (1.05 + 0.06 * i)
		if go > 0.02:
			_run_frames(g, t + i * 0.17, 11.0)
		else:
			_run_frames(g, 0.0, 0.0)
	_sky.set_shader_parameter("night", lerpf(0.42, 0.66, gust))


# ---------- 4. 수레: 밀어낸 아이들, 다시 태우는 하후영 ----------
func _set_cart() -> void:
	_sky_set({"sun": Vector3(0.18, 0.47, 0.10), "sun_a": 0.95, "hills": 0.8, "horizon": 0.64, "amp": 0.18, "seed": 31.0, "glow": Vector2(0.40, 0.46), "glow_r": 0.82})
	var g := Cut.new(140)
	g.ground(-62, 14, 0.0, 0.0, 0.055, 0.9)
	_put("ground", g, Vector3(0, 0, -0.55))
	# 지나가는 마른 나무와 갈대
	var far := Cut.new(141)
	for i in 13:
		var x := -58.0 + i * 5.3
		if i % 3 == 0:
			far.reeds(Vector2(x, 0), 0.9, 14, 0.6, 1.3, 0.2)
		else:
			far.stroke([Vector2(x, 0), Vector2(x + 0.1, 0.9), Vector2(x - 0.05, 1.8), Vector2(x + 0.2, 2.6)], 0.24, 0.06)
			for k in 5:
				var a := Vector2(x + 0.04 * k, 1.1 + 0.32 * k)
				far.stroke([a, a + Vector2(far.rnd(-0.9, 0.9), far.rnd(0.3, 0.7))], 0.06, 0.015, 0.0, 2)
	_put("far", far, Vector3(0, 0.05, -2.6), 0.30)
	# 멀리 쫓아오는 초의 기병
	for i in 6:
		_steed("c%d" % i, Vector3(4.6 + i * 1.05, 0.42, -6.4 + 0.3 * (i % 2)), 1.0, 0.62, 0.56, 1 if i % 3 != 2 else 2)
	# 수레: 끄는 말 둘, 몸, 바퀴
	var car := Node3D.new()
	stage.add_child(car)
	props["car"] = car
	var bm := Cut.new(142)
	bm.wagon(Vector2(0.55, 0))
	var bi := MeshInstance3D.new()
	bi.mesh = bm.mesh()
	_ink(bi, 0.0, 0.0)
	car.add_child(bi)
	var wn := MeshInstance3D.new()
	var wc := Cut.new(143)
	wc.wheel(Vector2.ZERO, 0.62)
	wn.mesh = wc.mesh()
	_ink(wn, 0.0, 0.0)
	wn.position = Vector3(0.55, 0.62, 0.06)
	car.add_child(wn)
	props["wheel"] = wn
	for i in 2:
		var s := _steed("h%d" % i, Vector3(-2.45 + 0.22 * i, 0.02 * i, 0.02 - 0.12 * i), 1.0, 0.95, 0.05 * i)
		s.get_parent().remove_child(s)
		car.add_child(s)
	_man("ying", Vector3(-0.15, 0.80, 0.0), -PI * 0.5, {"head": "cap", "sleeve": 0.13, "skirt": 0.6}, 0.93)
	_king("king", Vector3(0.62, 0.80, -0.05), -PI * 0.5, {}, 0.95)
	for i in 2:
		var k := MeshInstance3D.new()
		var kc := Cut.new(144 + i)
		kc.child(Vector2(0, -0.40), [0.98, 0.80][i], i == 0)
		k.mesh = kc.mesh()
		_ink(k, 0.0, 0.0)
		stage.add_child(k)
		props["kid%d" % i] = k
	# 바퀴 먼지
	for i in 7:
		var c := Cut.new(150 + i)
		for q in 4:
			c.disc(Vector2(q * 0.18 - 0.3, 0.035 * (q % 2)), 0.18 - 0.025 * q, 0.07)
		_bit(c, Vector3(0.6 + i * 0.55, 0.08 + 0.05 * (i % 3), 0.12 - 0.3 * (i % 2)), Vector2(3.6 + 0.4 * (i % 3), 0.14), 0.4, 5.6, 0.0, 0.64)
	props["wind"] = 0.8
	props["pan"] = -0.7
	props["run"] = 0.0
	props["speed"] = 1.0
	Game.sfx("gallop", -8.0, 1.05)


func _act_cart(delta: float) -> void:
	var t := scene_t
	var b := scene_beat
	var p := _part_of(0.3)
	var stop := 0.0
	if b == 1:
		stop = _ease(beat_t, 0.0, 0.7) * (1.0 - _ease(beat_t, beat_len - 0.9, beat_len - 0.1))
	var v := 1.0 - stop
	props["run"] += 5.0 * v * delta
	var run: float = props["run"]
	(props["ground"] as Node3D).position.x = fmod(run, 44.0)
	(props["far"] as Node3D).position.x = fmod(run * 0.7, 44.0)
	(props["wheel"] as Node3D).rotation.z = run / 0.62
	var bump := absf(sin(run * 2.3)) * 0.035 * v
	(props["car"] as Node3D).position.y = bump
	for i in 2:
		if v > 0.05:
			_run_frames(props["h%d" % i], t + i * 0.09, 12.0 * maxf(0.4, v))
		else:
			_run_frames(props["h%d" % i], 0.0, 0.0)
	# 쫓는 기병이 조금씩 가까워진다
	for i in 6:
		var r: Node3D = props["c%d" % i]
		r.position.x = (r.get_meta("base") as Vector3).x - 0.16 * t + 0.1 * sin(t * 1.6 + i)
		_run_frames(r, t + i * 0.15, 11.0)
	_blow(delta, v)
	# 유방: 뒤를 돌아보고 → 아이들을 민다 → (하후영이 나무랄 때) 고개를 돌린다
	var king: Node3D = men["king"]
	var turn := _ease(p, 0.10, 0.22) if b == 0 else 1.0 - _ease(beat_t, 0.0, 0.6)
	var push := _ease(p, 0.52, 0.60) * (1.0 - _ease(p, 0.72, 0.86)) if b == 0 else 0.0
	king.rotation.y = lerpf(-PI * 0.5, PI * 0.5, turn)
	king.position = Vector3(0.52, 0.80 + bump, -0.05)
	var low := {"torso": Vector3(0.20, 0, 0), "head": Vector3(0.32, 0, 0), "arm_r": Vector3(-0.55, 0, -0.1), "elbow_r": Vector3(-0.9, 0, 0), "arm_l": Vector3(-0.45, 0, 0.1), "elbow_l": Vector3(-0.9, 0, 0)}
	var shove := {"torso": Vector3(0.42, 0, 0), "head": Vector3(0.28, 0, 0), "arm_r": Vector3(-1.15, 0, -0.1), "elbow_r": Vector3(-0.08, 0, 0), "arm_l": Vector3(-1.15, 0, 0.1), "elbow_l": Vector3(-0.08, 0, 0)}
	_to("king", Doll.mix_pose(low, shove, push), delta, 14.0)
	# 아이들: 수레 뒤에 앉아 있다가 굴러떨어지고, 하후영의 두 팔에 안겨 돌아온다
	var ying: Node3D = men["ying"]
	var back := 0.0
	var yx := -0.15
	var yy := 0.80 + bump
	var on_ground := false
	if b == 1:
		# 뛰어내려 뒤로 갔다가 → 아이들을 안고 돌아온다
		var out := _ease(beat_t, 0.35, 1.2)
		back = _ease(beat_t, 1.5, maxf(2.6, beat_len - 1.5))
		var up := _ease(beat_t, beat_len - 1.4, beat_len - 0.9)
		yx = lerpf(lerpf(-0.15, 3.1, out), 1.55, back)
		yx = lerpf(yx, 1.05, up)
		yy = lerpf(lerpf(0.80, 0.0, _ease(beat_t, 0.35, 0.7)), 0.80, up)
		on_ground = up < 0.5
	ying.position = Vector3(yx, yy, 0.30 if b == 1 else 0.0)
	ying.rotation.y = -PI * 0.5 if b == 0 or back > 0.0 else PI * 0.5
	if b == 0:
		_to("ying", {"torso": Vector3(0.22, 0, 0), "arm_r": Vector3(-1.0 - 0.18 * sin(t * 12.0), 0, -0.1), "elbow_r": Vector3(-0.45, 0, 0), "arm_l": Vector3(-1.0 + 0.18 * sin(t * 12.0), 0, 0.1), "elbow_l": Vector3(-0.45, 0, 0),
			"head": Vector3(-0.08, 0, 0)}, delta, 12.0)
	else:
		var hold := {"torso": Vector3(-0.10, 0, 0), "head": Vector3(-0.12, 0, 0), "arm_r": Vector3(-0.85, 0, -0.15), "elbow_r": Vector3(-1.25, 0, 0), "arm_l": Vector3(-0.85, 0, 0.15), "elbow_l": Vector3(-1.25, 0, 0)}
		var moving := 1.0 if on_ground and (beat_t < 1.2 or back > 0.02 and back < 0.98) else 0.0
		_to("ying", _walk(hold, t, moving * (1.4 if beat_t < 1.2 else 0.8)), delta, 12.0)
	for i in 2:
		var k: Node3D = props["kid%d" % i]
		var seat := Vector3(1.22 + 0.32 * i, 1.22 + bump, 0.10)
		if b == 0:
			var fall := clampf((p - 0.57 - 0.03 * i) * beat_len, 0.0, 9.0)
			if fall <= 0.0:
				k.position = seat
				k.rotation.z = 0.05 * sin(t * 9.0 + i)
			else:
				var a := minf(fall, 0.62)
				k.position = Vector3(seat.x + fall * (1.7 + 0.35 * i), maxf(0.36, seat.y + 0.9 * a - 4.2 * a * a), 0.25)
				k.rotation.z = -minf(fall, 1.15) * 5.4
				if fall > 0.35 and not k.has_meta("thud"):
					k.set_meta("thud", true)
					Game.sfx("fall", -12.0, 1.25)
		else:
			# 안긴 자리
			var held := _ease(beat_t, 1.15, 1.5)
			var lie := Vector3(3.35 + 0.35 * i, 0.36, 0.25)
			var arms := ying.position + Vector3(-0.30 + 0.22 * i, 0.98 + 0.05 * i, 0.12 if i == 0 else -0.10)
			k.position = lie.lerp(arms, held)
			k.rotation.z = lerpf(-1.3, 0.10 - 0.2 * i, held)


# ---------- 5. 안장에 기대어: 누구와 함께 이기겠나 ----------
func _set_saddle() -> void:
	_sky_set({"sun": Vector3(0.50, 0.50, 0.20), "sun_a": 0.85, "hills": 0.9, "horizon": 0.70, "amp": 0.20, "seed": 41.0, "glow": Vector2(0.50, 0.46), "glow_r": 0.86})
	var g := Cut.new(170)
	g.ground(-14, 14, 0.0, 0.02, 0.05, 0.9)
	_put("", g, Vector3(0, 0, -0.5))
	# 마른 나무와 찢긴 깃발
	var tr := Cut.new(171)
	tr.stroke([Vector2(3.55, -0.1), Vector2(3.7, 0.9), Vector2(3.45, 1.9), Vector2(3.8, 3.0)], 0.32, 0.10)
	for q in [[3.6, 1.35, -1.0, 0.55], [3.5, 1.9, 1.15, 0.7], [3.62, 2.4, -0.85, 0.75], [3.74, 2.75, 0.7, 0.65], [3.78, 3.0, -0.25, 0.8]]:
		var s := Vector2(q[0], q[1])
		var e := s + Vector2(q[2], q[3])
		tr.stroke([s, s.lerp(e, 0.5) + Vector2(0, 0.08), e], 0.095, 0.022)
		tr.stroke([s.lerp(e, 0.6), s.lerp(e, 0.6) + Vector2(q[2] * 0.25, 0.42)], 0.04, 0.012, 0.0, 2)
	_put("", tr, Vector3(0.42, 0, -1.2), 0.08)
	var fl := Cut.new(172)
	fl.stroke([Vector2(-3.55, 0), Vector2(-3.35, 2.7)], 0.055, 0.045, 0.0, 1)
	fl.poly(PackedVector2Array([Vector2(-3.35, 2.68), Vector2(-2.62, 2.50), Vector2(-2.70, 2.18), Vector2(-2.52, 1.98), Vector2(-2.86, 1.86), Vector2(-2.80, 1.52), Vector2(-3.10, 1.64), Vector2(-3.42, 1.42)]))
	var fm := _put("", fl, Vector3(0, 0, -0.9), 0.04)
	_glyph(fm, "漢", Vector3(-3.02, 2.12, 0.03), 0.52, Color(0.93, 0.80, 0.58))
	# 고개 숙인 말
	var hs := Cut.new(173)
	hs.horse(Vector2.ZERO, 0.02)
	var hm := _put("", hs, Vector3(-2.62, 0, -0.55), 0.03)
	hm.scale = Vector3(-0.92, 0.92, 0.92)
	# 땅에 내려놓은 안장
	var sd := Cut.new(174)
	sd.poly(PackedVector2Array([Vector2(-0.46, 0.0), Vector2(0.44, 0.0), Vector2(0.52, 0.20), Vector2(0.40, 0.47), Vector2(0.24, 0.42), Vector2(0.10, 0.31), Vector2(-0.14, 0.31), Vector2(-0.30, 0.44), Vector2(-0.46, 0.50), Vector2(-0.55, 0.22)]))
	_put("", sd, Vector3(-0.68, 0, 0.10))
	_king("king", Vector3(-0.72, 0.18, 0), PI * 0.5)
	_man("zhang", Vector3(1.45, 0, 0), -PI * 0.5, {"head": "cap", "sleeve": 0.19, "skirt": 0.92}, 0.96)
	# 하늘에 떠오르는 세 사람
	props["three"] = []
	var xs := [-2.30, 0.42, 3.10]
	var gl := ["黥布", "彭越", "韓信"]
	for i in 3:
		var nm: String = ["bu", "yue", "xin"][i]
		var look: Dictionary = [{"head": "crest", "armored": true, "skirt": 0.55, "sleeve": 0.0, "weapon": "ji"},
			{"head": "scarf", "robe": 0.5, "skirt": 0.5, "sleeve": 0.08, "weapon": "sword"},
			{"head": "cap", "armored": true, "skirt": 0.8, "sleeve": 0.12, "weapon": "sword", "sash": true, "cape": true}][i]
		var m := _man(nm, Vector3(xs[i], 0.55, -7.0), -PI * 0.5 + 0.5, look, 2.15, 0.94)
		m.visible = false
		var box := Node3D.new()
		box.position = Vector3(xs[i] + 1.10, 4.35, -6.6)
		stage.add_child(box)
		_glyph(box, String(NAMED[i]), Vector3.ZERO, 0.86, Color(RED, 0.0), Game.font_brush)
		_glyph(box, gl[i], Vector3(0.02, -0.62, 0), 0.34, Color(RED, 0.0))
		props["three"].append([m, box, -1.0])
	props["wind"] = 0.35
	props["pan"] = 0.5


func _act_saddle(delta: float) -> void:
	var t := scene_t
	var b := scene_beat
	var p := _part_of(0.2)
	# 유방: 팔을 크게 휘둘러 관동을 가리키고, 그다음 손바닥을 내보이며 묻는다
	var sit := {"hips_y": -0.56, "leg_r": Vector3(-1.32, 0, -0.25), "leg_l": Vector3(-1.62, 0, 0.18), "knee_r": Vector3(0.85, 0, 0), "knee_l": Vector3(1.55, 0, 0),
		"torso": Vector3(0.10, 0, 0), "head": Vector3(0.02, 0, 0), "arm_l": Vector3(0.35, 0, 0.25), "elbow_l": Vector3(-0.45, 0, 0), "arm_r": Vector3(-0.5, 0, -0.1), "elbow_r": Vector3(-0.7, 0, 0)}
	var king := sit
	if b == 0:
		var wide := _ease(p, 0.04, 0.16) * (1.0 - _ease(p, 0.46, 0.56))
		var ask := _ease(p, 0.56, 0.68)
		king = _with(sit, {"arm_r": Vector3(-0.5 - 1.15 * wide - 0.55 * ask, 0.0, -0.1 - 0.35 * wide), "elbow_r": Vector3(-0.7 + 0.62 * wide + 0.15 * ask, 0, 0),
			"torso": Vector3(0.10 - 0.14 * wide + 0.20 * ask, 0, 0), "head": Vector3(0.02 - 0.10 * ask, 0, 0)})
	else:
		var up := _ease(p, 0.55, 0.85)
		king = _with(sit, {"torso": Vector3(0.24 - 0.22 * up, 0, 0), "head": Vector3(-0.10 - 0.16 * up, 0, 0), "arm_r": Vector3(-0.85, 0, -0.1), "elbow_r": Vector3(-0.95, 0, 0)})
	_to("king", king, delta, 6.0)
	# 장량: 두 손을 모으고 듣다가, 한 사람씩 꼽는다
	var z := _cup({"torso": Vector3(0.16, 0, 0), "head": Vector3(0.10, 0, 0)}, 0.8)
	var marks := [0.04, 0.17, 0.33]
	if b == 1:
		var beatup := 0.0
		for m in marks:
			beatup = maxf(beatup, _ease(p, m - 0.02, m + 0.04) * (1.0 - _ease(p, m + 0.07, m + 0.13)))
		var end := _ease(p, 0.48, 0.58)
		z = {"torso": Vector3(0.02, 0, 0), "head": Vector3(-0.05, 0, 0), "arm_l": Vector3(-0.55, 0.2, 0.1), "elbow_l": Vector3(-1.25, 0, 0),
			"arm_r": Vector3(-1.05 - 0.55 * beatup - 0.35 * end, 0.0, -0.12), "elbow_r": Vector3(-0.85 + 0.55 * beatup + 0.45 * end, 0, 0)}
		for i in 3:
			var q: Array = props["three"][i]
			if p >= marks[i] and q[2] < 0.0 and _spoken:
				q[2] = t
				(q[0] as Node3D).visible = true
				Game.sfx("drum", -8.0, 0.8 - 0.06 * i)
			if q[2] >= 0.0:
				var k := clampf((t - q[2]) / 0.9, 0.0, 1.0)
				var m: Node3D = q[0]
				m.position.y = lerpf(0.25, 0.62, 1.0 - pow(1.0 - k, 3.0))
				if q.size() < 4 or float(q[3]) < 1.0:
					_fade(m, lerpf(1.0, 0.50, k))
					if q.size() < 4:
						q.append(k)
					else:
						q[3] = k
				for l in (q[1] as Node3D).get_children():
					(l as Label3D).modulate = Color(RED, k * 0.95)
	_to("zhang", z, delta, 7.0)
	# 세 사람의 자세
	_to("bu", {"arm_r": Vector3(-0.42, 0, -0.12), "elbow_r": Vector3(-0.62, 0, 0), "wrist_r": Vector3(-0.53, 0, 0), "torso": Vector3(-0.04, 0, 0), "leg_l": Vector3(-0.15, 0, 0.06), "leg_r": Vector3(0.15, 0, -0.06)}, delta, 4.0)
	_to("yue", {"arm_r": Vector3(0.15, 0, -0.25), "elbow_r": Vector3(-0.6, 0, 0), "arm_l": Vector3(-0.3, 0, 0.3), "elbow_l": Vector3(-1.5, 0, 0), "torso": Vector3(0.12, 0, 0), "hips_y": -0.05, "leg_l": Vector3(-0.35, 0, 0.06), "knee_l": Vector3(0.4, 0, 0), "leg_r": Vector3(0.2, 0, -0.06)}, delta, 4.0)
	_to("xin", {"arm_r": Vector3(0.05, 0, -0.18), "elbow_r": Vector3(-0.3, 0, 0), "arm_l": Vector3(0.25, 0, 0.2), "elbow_l": Vector3(-0.9, 0, 0), "torso": Vector3(-0.05, 0, 0), "head": Vector3(-0.08, 0, 0)}, delta, 4.0)


## 인형 전체의 안개빛(1이면 막에 묻혀 보이지 않음). 한신의 붉은 띠도 함께 옅어진다
func _fade(n: Node, haze: float) -> void:
	if n is MeshInstance3D:
		var m: Material = (n as MeshInstance3D).material_override
		if m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.resource_path.ends_with("shade.gdshader"):
			(m as ShaderMaterial).set_shader_parameter("haze", haze)
		elif m is StandardMaterial3D:
			(m as StandardMaterial3D).albedo_color = RED.lerp(_air, haze * 0.8)
	for c in n.get_children():
		_fade(c, haze)


# ---------- 6. 형양: 성문 앞에 다시 선 깃발 ----------
func _set_stand() -> void:
	_sky_set({"sun": Vector3(0.315, 0.42, 0.10), "sun_a": 1.0, "hills": 1.0, "horizon": 0.68, "amp": 0.28, "seed": 47.0, "glow": Vector2(0.40, 0.46), "glow_r": 0.88})
	# 형양성: 긴 성벽과 성문 다락
	var w := Cut.new(180)
	w.gate_tower(2.6, 3.9, 5.7)
	w.rect(-14, 0, 13.2, 2.15)
	w.rect(6.0, 0, 8.5, 2.15)
	for i in 30:
		w.rect(-13.9 + i * 0.62, 2.15, 0.36, 0.26)
	w.poly(PackedVector2Array([Vector2(-6.6, 0), Vector2(-4.6, 0), Vector2(-4.75, 3.1), Vector2(-6.45, 3.1)]))
	for i in 4:
		w.rect(-6.55 + i * 0.52, 3.1, 0.30, 0.26)
	# 성벽 위에 선 사람들
	for i in 15:
		var x := -4.2 + i * 0.36 + 0.1 * (i % 3)
		w.disc(Vector2(x, 2.42), 0.10, 0.36)
		w.disc(Vector2(x, 2.84), 0.075, 0.085)
		w.stroke([Vector2(x + 0.13, 2.2), Vector2(x + 0.13, 3.55)], 0.025, 0.02, 0.0, 1)
	_put("", w, Vector3(0, 0.30, -6.4), 0.46)
	var gf := Cut.new(182)
	gf.ground(-14, 14, 0.0, 0.0, 0.05, 0.5)
	_put("", gf, Vector3(0, 0.36, -5.6), 0.34)
	props["flags"] = []
	for i in 6:
		var x: float = [-3.6, -1.9, -0.6, 5.3, 6.4, 7.6][i]
		var b := _banner(-6.2, x, 2.4, 2.35, "漢" if i % 2 == 1 else "", 0.36, 0.95)
		b.scale.y = 0.01
		props["flags"].append(b)
	var g := Cut.new(181)
	g.ground(-14, -0.4, 0.02, 0.0, 0.05, 0.8)
	g.ground(-0.4, 14, 0.0, 0.0, 0.05, 0.8)
	_put("", g, Vector3(0, 0, -0.5))
	# 유방과 그 사람들
	_king("king", Vector3(-1.55, 0, 0.05), PI * 0.5, {"waist": true, "cape": true}, 1.06)
	_man("kuai", Vector3(-2.55, 0, -0.35), PI * 0.5, {"head": "scarf", "armored": true, "skirt": 0.5, "sleeve": 0.0, "weapon": "ji"}, 1.14, 0.05)
	_man("liang", Vector3(-3.25, 0, -0.15), PI * 0.5, {"head": "cap", "sleeve": 0.18, "skirt": 0.92}, 0.95, 0.04)
	_man("ying", Vector3(-3.95, 0, -0.45), PI * 0.5, {"head": "cap", "sleeve": 0.13}, 0.95, 0.10)
	# 관중에서 온 사람들: 늙은이와 아이들까지, 창을 메고 성문으로 걸어 들어간다
	for i in 7:
		var boy := i % 3 == 1
		var old := i % 3 == 2
		_man("s%d" % i, Vector3(6.2 + i * 0.95, 0.10, -2.1 - 0.3 * (i % 2)), -PI * 0.5, {"head": "bun" if old else "scarf", "robe": 0.5, "skirt": 0.5 if not old else 0.75, "sleeve": 0.06, "weapon": "ji" if not old else ""}, 0.74 if boy else 0.93, 0.26)
		men["s%d" % i].set_meta("old", old)
	props["wind"] = 0.9
	props["pan"] = 1.1
	Game.sfx("drum", -5.0, 0.7)


func _act_stand(delta: float) -> void:
	var t := scene_t
	var p := _part_of(1.8)
	var up := _ease(p, 0.30, 0.55)
	_to("king", {"torso": Vector3(-0.03 + 0.012 * sin(t * 1.6), 0, 0), "head": Vector3(0.08 - 0.20 * up, 0, 0), "arm_l": Vector3(0.18, 0, 0.14), "elbow_l": Vector3(-0.8, 0, 0),
		"arm_r": Vector3(lerpf(0.10, -1.35, _ease(p, 0.66, 0.78)), 0, -0.14), "elbow_r": Vector3(lerpf(-0.25, -0.12, _ease(p, 0.66, 0.78)), 0, 0),
		"leg_l": Vector3(-0.10, 0, 0.05), "leg_r": Vector3(0.10, 0, -0.05)}, delta, 4.0)
	_to("kuai", _with(GUARD, {"torso": Vector3(-0.04, 0, 0)}), delta, 5.0)
	_to("liang", _cup({"torso": Vector3(0.04 + 0.01 * sin(t * 1.3), 0, 0)}, 0.72), delta, 5.0)
	_to("ying", _with(REST, {"torso": Vector3(0.02 + 0.01 * sin(t * 1.5), 0, 0)}), delta, 5.0)
	for i in 7:
		var m: Node3D = men["s%d" % i]
		var old: bool = m.get_meta("old")
		m.position.x = 6.2 + i * 0.95 - t * 0.62
		# 성문 안으로 사라진다
		m.visible = m.position.x > 1.85
		var pose := _walk({"torso": Vector3(0.38 if old else 0.10, 0, 0), "head": Vector3(-0.15 if old else 0.0, 0, 0), "arm_r": Vector3(-0.55, 0, -0.1), "elbow_r": Vector3(-1.1, 0, 0), "wrist_r": Vector3(-0.25, 0, 0),
			"arm_l": Vector3(0.25 * sin(t * 6.0 + i), 0, 0.1), "elbow_l": Vector3(-0.2, 0, 0)}, t * 0.82 + i * 0.6, 0.62)
		_to("s%d" % i, pose, delta, 9.0)
	# 깃발이 하나씩 선다
	for i in props["flags"].size():
		var b: Node3D = props["flags"][i]
		var k := _ease(p, 0.18 + 0.085 * i, 0.28 + 0.085 * i)
		if k > 0.05 and b.scale.y < 0.05:
			Game.sfx("drum", -15.0, 0.9 + 0.03 * i)
		b.scale.y = maxf(0.01, k)
		b.rotation.z = -0.02 * sin(t * 2.4 + i)
	_sky.set_shader_parameter("sun", Vector3(0.315, lerpf(0.46, 0.235, clampf(t / 9.0, 0.0, 1.0)), 0.10))
