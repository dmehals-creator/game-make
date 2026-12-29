extends "res://src/story/xingyang.gd"
## 한중의 끝맺음: 관중을 얻은 판에서 한 번, 기록 창이 열리기 전에 흐르는 세 장면(함양의 재 → 발돋움하는 밤 → 동쪽으로).
## 다음 시대 「형양」의 서장(팽성의 술)으로 이어진다. 한신이나 소하를 떠나보낸 판에서는 그 사람의 말이 빠진다.
## 이야기의 근거는 『사기』 「항우본기」·「고조본기」·「소상국세가」·「한신노관열전」(docs/history.md 26절). 생성형 AI 그림은 없다.
## 시험: --jump prologue --era hanzhong_end [--beat 말번호], 끝까지 흐르는지 --autotest --prologue --era hanzhong_end

const TOE_BEATS := [
	{"scene": "ash", "who": "liubang", "key": "p4_ash", "hold": 0.6},
	{"who": "xiaohe", "key": "p4_book", "hold": 0.9},
	{"who": "liubang", "key": "p4_book", "hold": 1.2},
	{"scene": "toes", "who": "hanxin", "key": "p4_toes", "hold": 0.5},
	{"who": "liubang", "key": "p4_home", "hold": 1.4},
	{"who": "hanxin", "key": "p4_edge", "hold": 1.6},
	{"scene": "east", "who": "liubang", "key": "p4_east", "tell": true, "hold": 0.8},
	{"who": "xiangyu", "key": "p4_turn", "hold": 3.0},
]
const KINGS := ["漢", "魏", "漢", "韓", "漢", "趙", "漢", "魏"]          # 함께 간 제후의 깃발(원문에 이름이 보이는 나라만)


func _init() -> void:
	super()
	beats = _cast_beats()
	captions = {
		"ash": ["함양의 재", "咸陽 · 火三月不滅"],
		"toes": ["발돋움하는 밤", "日夜跂而望歸"],
		"east": ["동쪽으로", "東伐楚 · 기원전 205년 봄"],
	}
	names = {"liubang": "유방", "xiaohe": "소하", "hanxin": "한신", "xiangyu": "항우"}
	cap_pale = []
	cap_at = {"ash": Vector2(108, 70), "toes": Vector2(108, 70), "east": Vector2(300, 70)}


## 이 판에서 곁에 없는 사람의 말은 뺀다(다시 보기·시험에서는 다 나온다)
func _cast_beats() -> Array:
	var w: World = Game.world
	var gone := []                  # 사진: --gone hanxin,xiaohe
	if Game.arg_value("--gone", "") != "":
		gone = Array(Game.arg_value("--gone", "").split(","))
	elif w == null or w.start_id != "hanzhong" or not (w.ended == "victory" or w.flags.has("act1_won")):
		return TOE_BEATS
	else:
		gone = ["hanxin", "xiaohe"].filter(func(x: String) -> bool: return not (w.active(x) and w.chars[x].faction == w.player))
	var out: Array = []
	var scene := ""
	for b in TOE_BEATS:
		if b.has("scene"):
			scene = b.scene
		var who: String = b.who
		if who in gone:
			continue
		if b.key == "p4_book" and who == "liubang" and out.back().who != "xiaohe":          # 소하가 없으면 그 대답도 없다
			continue
		var c: Dictionary = b.duplicate()
		if scene != "":
			c["scene"] = scene
			scene = ""
		out.append(c)
	return out


func _has(who: String, scene: String) -> bool:
	var on := false
	for b in beats:
		if b.has("scene"):
			on = b.scene == scene
		if on and b.who == who:
			return true
	return false


## 지금 흐르는 말이 누구의 무엇인지(말이 빠져도 몸짓이 어긋나지 않게)
func _now(key: String, who: String) -> bool:
	return beat >= 0 and beat < beats.size() and beats[beat].key == key and beats[beat].who == who


func _air_of(id: String) -> Color:
	match id:
		"ash":
			return Color(0.72, 0.60, 0.45)
		"toes":
			return Color(0.56, 0.54, 0.50)
		"east":
			return Color(0.80, 0.67, 0.50)
	return super(id)


## 네 박자로 걷는 말(앞은 +X). man: 0 빈 말 · 1 창 든 사람 · 2 깃발 든 사람
func _pacer(at: Vector3, sc: float, haze: float, man: int = 0) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.scale = Vector3(-sc, sc, sc)
	stage.add_child(n)
	var fr: Array = []
	for st in [0.0, 0.11, 0.0, -0.11]:
		var c := Cut.new(410)
		c.horse(Vector2.ZERO, st)
		c.poly(PackedVector2Array([Vector2(-0.30, 1.42), Vector2(0.36, 1.42), Vector2(0.44, 1.60), Vector2(0.24, 1.55), Vector2(-0.14, 1.55), Vector2(-0.34, 1.66)]))
		if man > 0:
			c.rider(Vector2(0.04, 0.02), man == 1)
		var mi := MeshInstance3D.new()
		mi.mesh = c.mesh()
		_ink(mi, haze, 0.0)
		n.add_child(mi)
		fr.append(mi)
	n.set_meta("frames", fr)
	return n


func _pace(n: Node3D, k: int) -> void:
	var fr: Array = n.get_meta("frames")
	for i in fr.size():
		(fr[i] as Node3D).visible = i == k % fr.size()


# ---------- 1. 함양의 재: 타지 않은 것 ----------
func _set_ash() -> void:
	_sky_set({"sun": Vector3(0.755, 0.42, 0.085), "sun_a": 0.85, "hills": 0.5, "horizon": 0.63, "amp": 0.12, "seed": 61.0, "night": 0.12, "glow": Vector2(0.66, 0.46), "glow_r": 0.80})
	# 무너진 궁궐: 겹겹의 대와 타다 남은 기둥
	var far := Cut.new(400)
	far.rect(-14, -4, 28, 4.04)
	far.poly(PackedVector2Array([Vector2(-10, 0), Vector2(10, 0), Vector2(8.2, 0.62), Vector2(6.4, 0.62), Vector2(5.8, 1.18), Vector2(-4.0, 1.18), Vector2(-4.8, 0.62), Vector2(-8.6, 0.62)]))
	for i in 17:
		var x := -3.7 + i * 0.58
		var h := far.rnd(0.35, 1.0) if i % 3 != 1 else far.rnd(1.6, 2.7)
		far.rect(x, 1.1, 0.17, h)
		far.tri(Vector2(x, 1.1 + h), Vector2(x + 0.17, 1.1 + h), Vector2(x + far.rnd(0.0, 0.17), 1.1 + h + far.rnd(0.12, 0.34)))
	far.stroke([Vector2(-3.2, 3.35), Vector2(-1.35, 2.85)], 0.15, 0.12, 0.0, 1)
	far.stroke([Vector2(1.4, 1.2), Vector2(3.15, 3.0)], 0.15, 0.11, 0.0, 1)
	far.stroke([Vector2(4.2, 3.0), Vector2(5.5, 2.2)], 0.14, 0.10, 0.0, 1)
	# 반만 남은 지붕
	far.poly(PackedVector2Array([Vector2(-1.7, 3.0), Vector2(0.35, 3.55), Vector2(0.9, 3.42), Vector2(0.2, 3.22), Vector2(-0.2, 3.0), Vector2(-0.9, 2.86)]))
	props["ruin"] = _put("", far, Vector3(0.2, 0.10, -6.4), 0.52)
	var mid := Cut.new(401)
	mid.ground(-14, 14, 0.0, 0.0, 0.05, 0.1)
	for q in [[-4.65, 2.05, 0.34], [-3.55, 0.95, 0.32], [3.35, 0.9, 0.32], [4.35, 3.05, 0.36]]:
		var x: float = q[0]
		var h: float = q[1]
		var wd: float = q[2]
		mid.rect(x - 0.10, 0, wd + 0.20, 0.16)
		mid.rect(x, 0, wd, h)
		mid.poly(PackedVector2Array([Vector2(x, h), Vector2(x + wd, h), Vector2(x + wd * 0.86, h + 0.24), Vector2(x + wd * 0.55, h + 0.10), Vector2(x + wd * 0.30, h + 0.42), Vector2(x + wd * 0.10, h + 0.15)]))
	mid.stroke([Vector2(-4.4, 1.75), Vector2(-2.3, 0.05)], 0.26, 0.20, 0.0, 1)
	mid.stroke([Vector2(4.6, 2.15), Vector2(2.75, 0.02)], 0.24, 0.18, 0.0, 1)
	props["ruin2"] = _put("", mid, Vector3(0, 0.02, -2.6), 0.26)
	# 지도와 호적에서 되살아나는 땅: 집과 밭과 사람(소하의 말에 떠오른다)
	var land := Cut.new(402)
	land.ground(-14, 14, 0.0, 0.0, 0.05, 0.5)
	for q in [[-5.4, 1.7, 0.9, 0.6], [-3.0, 2.0, 1.05, 0.7], [0.2, 1.8, 0.95, 0.62], [2.6, 2.1, 1.1, 0.72], [5.3, 1.7, 0.9, 0.6]]:
		land.house(q[0], q[1], q[2], q[3])
	land.willow(Vector2(-0.75, 0.0), 2.5, 1.0)
	land.willow(Vector2(7.2, 0.0), 2.2, -1.0)
	for i in 6:          # 밭일하는 사람과 아이
		var x: float = [-6.2, -3.55, -0.2, 2.25, 5.0, 7.3][i]
		land.child(Vector2(x, 0.0), [0.86, 0.60, 0.92, 0.55, 0.88, 0.9][i], i % 2 == 1)
	props["land"] = _put("", land, Vector3(0, 0.34, -5.2), 1.0)
	props["land"].visible = false
	# 재에서 오르는 연기: 엷은 먹을 여러 번 겹친다
	props["wisps"] = []
	var haze := StandardMaterial3D.new()
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.cull_mode = BaseMaterial3D.CULL_DISABLED
	haze.albedo_color = Color(0.20, 0.15, 0.11, 0.075)
	haze.render_priority = 10
	for i in 6:
		var c := Cut.new(404 + i)
		var bend := c.rnd(0.5, 1.1)
		for k in 15:
			var u := k / 14.0
			c.disc(Vector2(0.26 * sin(u * 5.0 + i) * u + bend * u * u, 3.0 * u), 0.07 + 0.42 * u * c.rnd(0.8, 1.2), 0.16 + 0.24 * u, 0.0, c.rnd(-0.5, 0.5), 16)
		var mi := MeshInstance3D.new()
		mi.mesh = c.mesh()
		mi.material_override = haze
		mi.position = Vector3([-3.9, -2.2, -0.5, 1.4, 3.1, 5.0][i], 0.9 - 0.25 * (i % 3), -5.6 + 0.2 * (i % 2))
		stage.add_child(mi)
		props["wisps"].append(mi)
	# 발밑: 재 더미와 쓰러진 기둥, 깨진 기와
	var g := Cut.new(411)
	g.ground(-14, 14, 0.02, 0.0, 0.07, 0.15)
	for i in 26:
		var x := -5.2 + i * 0.41 + g.rnd(-0.12, 0.12)
		g.disc(Vector2(x, -0.02), g.rnd(0.10, 0.34), g.rnd(0.03, 0.09))
		if i % 4 == 0:
			g.stroke([Vector2(x - 0.18, 0.02), Vector2(x + 0.05, g.rnd(0.14, 0.34))], 0.07, 0.04, 0.0, 1)
	_put("", g, Vector3(0, 0, -0.5))
	var lg := Cut.new(412)
	lg.stroke([Vector2(-4.7, -0.10), Vector2(-2.9, 0.06)], 0.30, 0.26, 0.0, 1)
	lg.stroke([Vector2(3.2, -0.06), Vector2(4.8, 0.10)], 0.24, 0.28, 0.0, 1)
	_put("", lg, Vector3(0, -0.08, 0.7))
	# 내리는 재
	props["flakes"] = []
	for i in 30:
		var c := Cut.new(420 + i)
		c.disc(Vector2.ZERO, c.rnd(0.018, 0.045), c.rnd(0.010, 0.024), 0.0, c.rnd(-1.0, 1.0), 7)
		var mi := _put("", c, Vector3.ZERO, 0.20 + 0.16 * (i % 3))
		props["flakes"].append([mi, c.rnd(-5.0, 5.0), c.rnd(0.0, 1.0), c.rnd(0.24, 0.46), -1.6 * (i % 3) + 0.6])
	_king("king", Vector3(-4.8, 0, 0.05), PI * 0.5, {"skirt": 0.78, "sleeve": 0.16, "waist": true}, 1.06)
	# 손가락 사이로 흘러내리는 재
	props["grains"] = []
	for i in 9:
		var c := Cut.new(450 + i)
		c.disc(Vector2.ZERO, 0.022, 0.030, 0.0, 0.0, 7)
		var mi := _put("", c, Vector3.ZERO, 0.10)
		mi.visible = false
		props["grains"].append(mi)
	props["wind"] = 0.12
	props["pan"] = 0.7
	Game.sfx("wind", -15.0, 0.7)
	if not _has("xiaohe", "ash"):
		return
	# 소하와 장부 궤를 멘 두 사람
	_man("he", Vector3(5.6, 0, -0.05), -PI * 0.5, {"head": "cap", "sleeve": 0.16, "skirt": 0.86, "robe": 1.15}, 0.95)
	for i in 2:
		_man("c%d" % i, Vector3(7.0 + 1.5 * i, 0, -0.65), -PI * 0.5, {"head": "scarf", "robe": 0.5, "skirt": 0.42, "sleeve": 0.05}, 0.95, 0.14)
	var ch := Cut.new(413)
	ch.stroke([Vector2(-0.98, 1.50), Vector2(0.98, 1.50)], 0.055, 0.055, 0.0, 1)
	for sx in [-0.30, 0.30]:
		ch.stroke([Vector2(sx * 0.6, 1.50), Vector2(sx, 0.98)], 0.022, 0.022, 0.0, 1)
	ch.rect(-0.42, 0.40, 0.84, 0.56)
	ch.rect(-0.47, 0.92, 0.94, 0.07)
	for i in 7:          # 궤 위로 넘친 죽간 두루마리
		ch.disc(Vector2(-0.33 + 0.11 * i, 1.04 + 0.05 * (i % 2)), 0.062, 0.062, 0.0, 0.0, 10)
	props["chest"] = _put("", ch, Vector3(7.75, 0, -0.60), 0.14)
	# 펼친 죽간: 두 사람 사이에서 빛난다
	var sheet := Node3D.new()
	stage.add_child(sheet)
	var lc := Cut.new(1)
	lc.rect(-1.0, -0.20, 1.0, 0.40)
	var lit := MeshInstance3D.new()
	lit.mesh = lc.mesh()
	lit.material_override = _flat(LAMP)
	sheet.add_child(lit)
	var sl := Cut.new(414)
	for i in 19:
		sl.rect(-1.0 + i / 18.0 - 0.0055, -0.20, 0.011, 0.40)
	sl.rect(-1.0, 0.10, 1.0, 0.014)
	sl.rect(-1.0, -0.12, 1.0, 0.014)
	for i in 18:          # 대쪽마다 글자 몇 획
		for k in 4:
			if (i * 7 + k * 3) % 5 != 0:
				sl.rect(-1.0 + (i + 0.32) / 18.0, 0.06 - 0.052 * k, 0.018, 0.022)
	var sm := MeshInstance3D.new()
	sm.mesh = sl.mesh()
	sm.position.z = 0.01
	_ink(sm, 0.0, 0.0)
	sheet.add_child(sm)
	sheet.visible = false
	props["sheet"] = sheet
	var roll := Cut.new(415)
	roll.disc(Vector2.ZERO, 0.085, 0.235, 0.0, 0.0, 14)
	props["roll"] = _put("", roll, Vector3.ZERO, 0.0)
	props["roll"].visible = false


func _act_ash(delta: float) -> void:
	var t := scene_t
	var p := _part_of(0.5)
	var first := _now("p4_ash", "liubang")
	var book := _now("p4_book", "xiaohe")
	var laugh := _now("p4_book", "liubang")
	# 재가 내리고 연기가 흔들린다
	for i in props["flakes"].size():
		var q: Array = props["flakes"][i]
		var k := fmod(t * float(q[3]) * 0.30 + float(q[2]), 1.0)
		(q[0] as Node3D).position = Vector3(float(q[1]) + 0.35 * sin(t * 0.7 + i) - 0.5 * k, 4.0 - 4.3 * k, float(q[4]))
		(q[0] as Node3D).rotation.z = t * (0.6 + 0.1 * (i % 5))
	for i in props["wisps"].size():
		var n: Node3D = props["wisps"][i]
		n.rotation.z = 0.05 * sin(t * 0.45 + i * 1.3)
		n.scale = Vector3(1.0 + 0.12 * sin(t * 0.6 + i), 1.0 + 0.05 * sin(t * 0.5 + i * 2.0), 1.0)
	# 유방: 걸어 들어와 무릎을 꿇고, 재를 한 줌 쥐었다가 흘려보낸다
	var k: Node3D = men["king"]
	var walk := _ease(t, 0.0, 3.6)
	var going := t < 3.5 and first
	var kneel := 0.0
	var hold := 0.0
	if first:
		kneel = _ease(p, 0.44, 0.56)
		hold = _ease(p, 0.62, 0.74)
	elif book:
		kneel = 1.0 - _ease(p, 0.10, 0.24)
		hold = 1.0 - _ease(p, 0.06, 0.16)
	var step := 0.0
	if laugh:
		step = _ease(p, 0.10, 0.34)
	k.position = Vector3(lerpf(-4.8, -1.30, walk if first else 1.0) + 1.02 * step, 0, 0.05)
	var stand := {"torso": Vector3(0.05 + 0.012 * sin(t * 1.4), 0, 0), "head": Vector3(0.12, 0, 0), "arm_r": Vector3(0.08, 0, -0.14), "elbow_r": Vector3(-0.25, 0, 0), "arm_l": Vector3(0.12, 0, 0.14), "elbow_l": Vector3(-0.35, 0, 0)}
	if going:
		stand = _walk(stand, t * 0.58, 0.60 * (1.0 - _ease(t, 3.0, 3.5)))
	var down := {"hips_y": -0.44, "leg_r": Vector3(0.10, 0, -0.05), "knee_r": Vector3(1.60, 0, 0), "leg_l": Vector3(-1.45, 0, 0.05), "knee_l": Vector3(1.45, 0, 0),
		"torso": Vector3(lerpf(0.62, 0.20, hold), 0, 0), "head": Vector3(lerpf(0.25, 0.34, hold), 0, 0), "arm_r": Vector3(lerpf(-0.95, -1.30, hold), 0, -0.05), "elbow_r": Vector3(lerpf(-0.10, -0.55, hold), 0, 0),
		"arm_l": Vector3(-0.55, 0, 0.12), "elbow_l": Vector3(-0.9, 0, 0)}
	var pose := Doll.mix_pose(stand, down, kneel)
	var opened := 0.0
	if book:
		opened = _ease(p, 0.40, 0.64)
	elif laugh:
		opened = 1.0 - _ease(p, 0.02, 0.20)
	if book and p > 0.22:          # 죽간의 다른 쪽 끝을 받아 든다
		var h := _ease(p, 0.24, 0.40)
		pose = Doll.mix_pose(pose, _with(stand, {"arm_r": Vector3(-1.20, 0, -0.08), "elbow_r": Vector3(-0.42, 0, 0), "arm_l": Vector3(-1.10, 0, 0.08), "elbow_l": Vector3(-0.42, 0, 0), "head": Vector3(0.30, 0, 0)}), h)
	if laugh:
		var ha := sin(t * 8.5) * 0.05 * _ease(p, 0.04, 0.10) * (1.0 - _ease(p, 0.30, 0.40))
		var pat := _ease(p, 0.36, 0.48)
		var tap := 0.10 * absf(sin(t * 5.0)) * _ease(p, 0.46, 0.50) * (1.0 - _ease(p, 0.66, 0.74))
		var easy := {"torso": Vector3(-0.08 + ha, 0, 0), "head": Vector3(-0.10 + ha * 1.6, 0, 0), "arm_r": Vector3(lerpf(-0.20, -1.42 + tap, pat), 0, -0.10), "elbow_r": Vector3(lerpf(-0.55, -0.12, pat), 0, 0), "arm_l": Vector3(0.18, 0, 0.14), "elbow_l": Vector3(-0.75, 0, 0)}
		pose = _walk(easy, t * 0.55, 0.45) if step > 0.02 and step < 0.98 else easy
	_to("king", pose, delta, 6.5)
	var hd := _hand("king", "r")
	var spill := hold if first else 0.0
	for i in props["grains"].size():
		var n: Node3D = props["grains"][i]
		var f := fmod(t * 1.15 + i / 9.0, 1.0)
		n.visible = spill > 0.6 and f < 0.86
		n.position = Vector3(hd.x + 0.04 - 0.10 * f * f + 0.02 * sin(i * 2.4), hd.y - 0.06 - (hd.y - 0.02) * f * f, 0.12)
	# 되살아나는 땅
	var seen := opened if book else (1.0 if laugh else 0.0)
	if not (book or laugh):
		seen = 0.0
	var land: Node3D = props["land"]
	land.visible = seen > 0.02
	if land.visible:
		_fade(land, lerpf(1.0, 0.46, seen))
		land.position.y = 0.34 - 0.30 * (1.0 - seen)
	_fade(props["ruin"], lerpf(0.52, 0.95, seen))
	_sky.set_shader_parameter("glow_r", 0.80 + 0.14 * seen + 0.006 * sin(t * 7.0))
	if not men.has("he"):
		return
	# 소하: 궤를 앞세워 들어와 죽간을 펼친다
	var he: Node3D = men["he"]
	var come := 0.0 if first else (_ease(beat_t, 0.0, 2.2) if book else 1.0)
	he.position.x = lerpf(5.6, 0.98, come)
	var coming := book and come < 0.98 and come > 0.0
	var hp := {"torso": Vector3(0.20 + 0.01 * sin(t * 1.2), 0, 0), "head": Vector3(0.06, 0, 0), "arm_r": Vector3(-1.10, 0, -0.08), "elbow_r": Vector3(-0.50, 0, 0), "arm_l": Vector3(-1.18, 0, 0.08), "elbow_l": Vector3(-0.50, 0, 0)}
	if laugh:
		var shy := _ease(p, 0.40, 0.55)
		hp = _cup({"torso": Vector3(0.20 + 0.20 * shy, 0, 0), "head": Vector3(0.10 + 0.22 * shy, 0, 0)}, 0.85)
	_to("he", _walk(hp, t * 0.72, 0.52) if coming else hp, delta, 8.0)
	for i in 2:
		var c: Node3D = men["c%d" % i]
		c.position.x = lerpf(7.0 + 1.5 * i, 2.55 + 1.72 * i, come)
		var cp := {"torso": Vector3(0.10, 0, 0), "arm_r": Vector3(-2.55, 0, -0.10), "elbow_r": Vector3(-0.85, 0, 0), "arm_l": Vector3(0.10, 0, 0.12), "elbow_l": Vector3(-0.2, 0, 0)}
		_to("c%d" % i, _walk(cp, t * 0.78 + i * 0.35, 0.5) if coming else cp, delta, 9.0)
	(props["chest"] as Node3D).position = Vector3(lerpf(7.75, 3.41, come), 0.02 * sin(t * 6.0) * float(coming), -0.60)
	var a := _hand("he", "l")
	var sheet: Node3D = props["sheet"]
	var span := clampf(a.x - (k.position.x + 0.52), 0.2, 1.6)
	sheet.visible = opened > 0.02
	sheet.position = Vector3(a.x + 0.02, a.y + 0.02 + 0.012 * sin(t * 1.7), 0.32)
	sheet.scale = Vector3(maxf(0.02, span * opened), 1.0, 1.0)
	var roll: Node3D = props["roll"]
	roll.visible = come > 0.0 and not first
	roll.position = Vector3(a.x + 0.04, a.y + 0.02, 0.34)
	if opened > 0.05 and not props.get("rang", false):
		props["rang"] = true
		Game.sfx("bow", -17.0, 0.55)
		Game.sfx("gong", -20.0, 1.3)


# ---------- 2. 발돋움하는 밤 ----------
## 언덕에 선 병사 하나(오른쪽을 본다). kind 0 이마에 손 · 1 창을 짚음 · 2 두 손을 모음
func _gazer(sd: int, h: float, kind: int) -> Cut:
	var c := Cut.new(sd)
	c.poly(PackedVector2Array([Vector2(-0.19, 0.28 * h), Vector2(0.17, 0.28 * h), Vector2(0.13, 0.58 * h), Vector2(0.17, 0.78 * h), Vector2(0.09, 0.89 * h), Vector2(-0.09, 0.89 * h), Vector2(-0.17, 0.76 * h), Vector2(-0.13, 0.58 * h)]))
	c.stroke([Vector2(-0.08, 0.34 * h), Vector2(-0.09, -0.40)], 0.12, 0.09, 0.0, 1)
	c.stroke([Vector2(0.07, 0.34 * h), Vector2(0.08, -0.40)], 0.12, 0.09, 0.0, 1)
	c.stroke([Vector2(0.0, 0.86 * h), Vector2(0.06, 0.98 * h)], 0.11, 0.09, 0.0, 1)
	c.disc(Vector2(0.09, 1.05 * h), 0.100, 0.120)
	c.disc(Vector2(0.18, 1.03 * h), 0.022, 0.028)
	if sd % 3 == 0:          # 두건 자락
		c.stroke([Vector2(0.0, 1.12 * h), Vector2(-0.14, 1.06 * h), Vector2(-0.20, 0.94 * h)], 0.07, 0.03, 0.0, 3)
	else:
		c.disc(Vector2(0.03, 1.05 * h + 0.145), 0.045, 0.055)
	match kind:
		0:
			c.stroke([Vector2(0.0, 0.82 * h), Vector2(0.27, 0.90 * h), Vector2(0.20, 1.085 * h)], 0.085, 0.055, 0.0, 3)
			c.stroke([Vector2(0.17, 1.085 * h), Vector2(0.30, 1.09 * h)], 0.05, 0.03, 0.0, 1)
		1:
			c.stroke([Vector2(0.0, 0.82 * h), Vector2(0.17, 0.66 * h), Vector2(0.27, 0.78 * h)], 0.085, 0.06, 0.0, 3)
			c.stroke([Vector2(0.27, -0.4), Vector2(0.29, 1.72 * h)], 0.034, 0.026, 0.0, 1)
			c.tri(Vector2(0.25, 1.70 * h), Vector2(0.33, 1.70 * h), Vector2(0.29, 1.88 * h))
		2:
			c.stroke([Vector2(0.0, 0.82 * h), Vector2(0.13, 0.62 * h), Vector2(0.24, 0.72 * h)], 0.09, 0.06, 0.0, 3)
	return c


func _set_toes() -> void:
	_sky_set({"sun": Vector3(0.435, 0.205, 0.060), "sun_a": 1.0, "hills": 0.62, "horizon": 0.655, "amp": 0.15, "seed": 67.0, "night": 0.62, "glow": Vector2(0.86, 0.60), "glow_r": 0.86})
	# 동쪽 끝에 어리는 고향: 유방의 말에 떠오른다
	var home := Cut.new(500)
	home.house(-1.9, 1.7, 0.9, 0.6)
	home.house(0.6, 1.9, 1.0, 0.66)
	home.willow(Vector2(0.1, 0.0), 2.6, 1.0)
	home.stroke([Vector2(1.9, 1.62), Vector2(2.02, 2.1), Vector2(1.86, 2.6), Vector2(2.08, 3.2)], 0.05, 0.20, 0.0, 6)
	home.child(Vector2(-2.5, 0.0), 0.8, true)
	home.child(Vector2(3.0, 0.0), 0.95)
	home.rect(-3.4, -0.06, 7.2, 0.08)
	props["home"] = _put("", home, Vector3(4.1, 2.52, -8.0), 1.0)
	props["home"].visible = false
	props["home"].scale = Vector3.ONE * 0.80
	# 기러기: 동쪽으로 간다
	var gs := Cut.new(501)
	for i in 9:
		var a := Vector2(-0.42 * absf(i - 4.0), 0.21 * (i - 4.0))
		gs.stroke([a + Vector2(-0.17, 0.10), a + Vector2(0.02, 0.0), a + Vector2(-0.10, -0.13)], 0.028, 0.012, 0.0, 3)
		gs.stroke([a + Vector2(-0.10, 0.0), a + Vector2(0.16, 0.015)], 0.034, 0.012, 0.0, 1)
	props["geese"] = _put("", gs, Vector3(-7.0, 4.1, -9.0), 0.30)
	# 뒤쪽 군막
	var tn := Cut.new(502)
	for i in 5:
		tn.tent(Vector2(-7.6 + i * 1.75, 0.0), 0.85, 1.15 + 0.12 * (i % 2))
	_put("", tn, Vector3(0, 0.22, -5.0), 0.50)
	# 언덕과 그 위의 병사들
	var rg := Cut.new(503)
	rg.ground(-2.6, 0.9, -0.55, 0.88, 0.05, 0.6)
	rg.ground(0.9, 14, 0.88, 1.10, 0.06, 0.8)
	_put("", rg, Vector3(0, 0, -2.2), 0.20)
	props["gaze"] = []
	for i in 13:
		var c := _gazer(510 + i, [1.02, 0.95, 1.06, 0.98, 1.0, 0.92, 1.04, 0.97, 1.05, 0.94, 1.0, 0.98, 1.03][i], [1, 0, 2, 0, 1, 2, 0, 1, 0, 0, 1, 2, 0][i])
		var x := 0.62 + i * 0.395 + c.rnd(-0.05, 0.05)
		var y := 0.80 + 0.013 * i if i > 0 else 0.74
		var z := -2.3 if i % 2 == 0 else -2.55
		var n := _put("", c, Vector3(x, y, z), 0.20 if i % 2 == 0 else 0.30)
		props["gaze"].append([n, y, 0.11 * i])
	# 등성이 너머에서 일어서는 창끝
	var sp := Cut.new(530)
	for i in 44:
		var x := -1.0 + i * 0.165 + sp.rnd(-0.04, 0.04)
		var h := sp.rnd(2.05, 2.75)
		sp.stroke([Vector2(x, -1.0), Vector2(x + sp.rnd(-0.03, 0.03), h)], 0.026, 0.020, 0.0, 1)
		sp.tri(Vector2(x - 0.038, h - 0.02), Vector2(x + 0.038, h - 0.02), Vector2(x, h + 0.20))
	props["points"] = _put("", sp, Vector3(0.4, -3.2, -3.1), 0.36)
	# 앞마당과 모닥불
	var g := Cut.new(504)
	g.ground(-14, 14, 0.0, 0.02, 0.05, 0.8)
	_put("", g, Vector3(0, 0, -0.5))
	var wd := Cut.new(505)
	for q in [[-0.34, 0.02, 0.30, 0.16], [0.34, 0.02, -0.28, 0.17], [-0.22, -0.02, 0.38, 0.05]]:
		wd.stroke([Vector2(q[0], q[1]), Vector2(q[2], q[3])], 0.075, 0.055, 0.0, 1)
	_put("", wd, Vector3(-3.35, 0.03, 0.14))
	props["fire"] = []
	for q in [[0.0, 0.20, 0.36, 1.0], [-0.11, 0.13, 0.24, 1.4], [0.12, 0.13, 0.27, 1.2]]:
		var c := Cut.new(1)
		var r: float = q[1]
		var h: float = q[2]
		c.poly(PackedVector2Array([Vector2(-r * 0.55, 0), Vector2(r * 0.55, 0), Vector2(r * 0.62, h * 0.42), Vector2(r * 0.22, h * 0.78), Vector2(0.02, h * 1.25), Vector2(-r * 0.30, h * 0.80), Vector2(-r * 0.60, h * 0.40)]))
		var mi := MeshInstance3D.new()
		mi.mesh = c.mesh()
		mi.material_override = _flat(Color(1.0, 0.74, 0.36))
		mi.position = Vector3(-3.35 + float(q[0]), 0.10, 0.10)
		stage.add_child(mi)
		props["fire"].append([mi, float(q[3])])
	_king("king", Vector3(-2.35, 0, 0.0), PI * 0.5, {"skirt": 0.80, "sleeve": 0.15}, 1.05)
	if _has("hanxin", "toes"):
		_man("xin", Vector3(-1.05, 0, -0.10), PI * 0.5, {"head": "cap", "armored": true, "skirt": 0.8, "sleeve": 0.12, "weapon": "sword", "sash": true, "cape": true}, 1.05)
		men["xin"].sword_base.visible = false
		# 칼날에 스치는 빛
		var c := Cut.new(1)
		c.poly(PackedVector2Array([Vector2(-0.30, 0), Vector2(0, 0.035), Vector2(0.30, 0), Vector2(0, -0.035)]))
		c.poly(PackedVector2Array([Vector2(0, -0.30), Vector2(0.035, 0), Vector2(0, 0.30), Vector2(-0.035, 0)]))
		var gl := MeshInstance3D.new()
		gl.mesh = c.mesh()
		gl.material_override = _flat(Color(1.0, 0.98, 0.92))
		gl.visible = false
		stage.add_child(gl)
		props["glint"] = gl
	props["wind"] = 0.35
	props["pan"] = 0.8
	Game.sfx("wind", -15.0, 0.9)


func _act_toes(delta: float) -> void:
	var t := scene_t
	var p := _part_of(0.6)
	var ask := _now("p4_toes", "hanxin")
	var home := _now("p4_home", "liubang")
	var edge := _now("p4_edge", "hanxin")
	(props["geese"] as Node3D).position = Vector3(-7.0 + t * 0.62, 4.1 + 0.10 * sin(t * 0.8), -9.0)
	(props["geese"] as Node3D).scale.y = 1.0 + 0.16 * sin(t * 5.2)
	for q in props["fire"]:
		(q[0] as Node3D).scale = Vector3(1.0 + 0.10 * sin(t * 9.0 * float(q[1])), 1.0 + 0.24 * sin(t * 7.1 * float(q[1]) + 1.0), 1.0)
	# 병사들: 차례로 발꿈치를 든다. 칼을 뽑으면 모두 함께 일어선다
	var all := _ease(p, 0.62, 0.72) if edge else 0.0
	for i in props["gaze"].size():
		var q: Array = props["gaze"][i]
		var up := maxf(0.0, sin(t * 0.95 - float(q[2]) * 3.4))
		if home:
			up = lerpf(up, 1.0, _ease(p, 0.10, 0.40))
		(q[0] as Node3D).position.y = float(q[1]) + 0.115 * lerpf(smoothstep(0.0, 0.7, up), 1.2, all)
		(q[0] as Node3D).rotation.z = -0.045 * lerpf(up, 0.4, all)
	# 고향이 어린다
	var h := _ease(p, 0.16, 0.46) if home else (1.0 - _ease(p, 0.0, 0.22) if edge else 0.0)
	var hn: Node3D = props["home"]
	hn.visible = h > 0.02
	if hn.visible:
		_fade(hn, lerpf(1.0, 0.66, h))
		hn.position.y = 2.52 + 0.05 * sin(t * 0.7)
	_sky.set_shader_parameter("glow_r", 0.86 + 0.12 * h + 0.008 * sin(t * 8.0) + 0.10 * all)
	# 유방: 불가에 앉아 있다가 일어나, 저도 모르게 발돋움을 한다
	var k: Node3D = men["king"]
	var rise := _ease(p, 0.05, 0.22) if home else (1.0 if edge else 0.0)
	var toe := _ease(p, 0.58, 0.72) if home else (1.0 - _ease(p, 0.05, 0.20) if edge else 0.0)
	k.position = Vector3(-2.35 + 0.16 * rise, 0.065 * toe, 0.0)
	var sit := _with(SIT, {"torso": Vector3(0.10, 0, 0), "head": Vector3(-0.05 + 0.02 * sin(t * 1.1), 0, 0), "arm_l": Vector3(-0.85, 0, 0.10), "elbow_l": Vector3(-0.55, 0, 0)})
	var up2 := {"torso": Vector3(-0.02 + 0.15 * toe, 0, 0), "head": Vector3(-0.08 - 0.16 * toe, 0, 0), "arm_r": Vector3(lerpf(0.05, -0.30, toe), 0, -0.16), "elbow_r": Vector3(-0.35, 0, 0), "arm_l": Vector3(0.16, 0, 0.16), "elbow_l": Vector3(-0.45, 0, 0),
		"leg_r": Vector3(0.05, 0, -0.04), "leg_l": Vector3(-0.05, 0, 0.04)}
	_to("king", Doll.mix_pose(sit, up2, rise), delta, 5.5)
	if not men.has("xin"):
		return
	# 한신: 언덕을 가리키고, 끝에는 칼을 뽑아 동쪽을 겨눈다
	var x: Node3D = men["xin"]
	var turn := 0.0
	var draw := 0.0
	if ask:
		turn = 0.0
	elif home:
		turn = _ease(p, 0.0, 0.10)
	elif edge:
		turn = 1.0 - _ease(p, 0.44, 0.56)
		draw = _ease(p, 0.56, 0.66)
	x.rotation.y = lerpf(PI * 0.5, -PI * 0.5, turn)
	var point := _ease(p, 0.14, 0.30) * (1.0 - _ease(p, 0.80, 0.94)) if ask else 0.0
	var pose := {"torso": Vector3(-0.02 + 0.012 * sin(t * 1.5), 0, 0), "head": Vector3(-0.04, 0, 0), "arm_r": Vector3(lerpf(0.10, -1.50, point), 0, -0.14), "elbow_r": Vector3(lerpf(-0.30, -0.10, point), 0, 0),
		"arm_l": Vector3(0.24, 0, 0.18), "elbow_l": Vector3(-0.85, 0, 0), "leg_l": Vector3(-0.10, 0, 0.05), "leg_r": Vector3(0.10, 0, -0.05)}
	if edge:
		var grip := _ease(p, 0.10, 0.24) * (1.0 - draw)          # 말하는 동안 왼손이 칼자루로 간다
		pose["torso"] = Vector3(0.10 * grip - 0.06 * draw, 0, 0)
		pose["arm_l"] = Vector3(lerpf(0.24, -0.20, grip), 0, 0.10)
		pose["elbow_l"] = Vector3(lerpf(-0.85, -1.05, grip), 0, 0)
		if draw > 0.0:
			pose["arm_r"] = Vector3(lerpf(0.55, -1.78, draw), 0, -0.10)
			pose["elbow_r"] = Vector3(lerpf(-1.2, -0.06, draw), 0, 0)
			pose["wrist_r"] = Vector3(lerpf(0.0, 0.12, draw), 0, 0)
			pose["leg_l"] = Vector3(-0.32 * draw, 0, 0.05)
			pose["leg_r"] = Vector3(0.26 * draw, 0, -0.05)
	x.sword_base.visible = draw > 0.03
	_to("xin", pose, delta, 13.0 if edge and draw > 0.0 else 7.0)
	if draw > 0.05 and not props.get("drawn", false):
		props["drawn"] = true
		Game.sfx("clang", -8.0, 1.35)
		Game.sfx("swing_heavy", -8.0, 1.1)
	var gl: Node3D = props["glint"]
	var flash := clampf(1.0 - absf(p - 0.70) / 0.05, 0.0, 1.0) if edge else 0.0
	gl.visible = flash > 0.02
	gl.global_position = x.sword_tip.global_position + Vector3(0, -0.05, 0.10)
	gl.scale = Vector3.ONE * (0.4 + 1.3 * flash)
	gl.rotation.z = t * 0.8
	# 창끝이 일어선다
	(props["points"] as Node3D).position.y = lerpf(-3.2, -0.10, all)
	if all > 0.05 and not props.get("risen", false):
		props["risen"] = true
		Game.sfx("drum", -5.0, 0.72)
		Game.sfx("roar", -13.0, 0.82)


# ---------- 3. 동쪽으로: 쉰여섯 만, 그리고 돌아보는 한 사람 ----------
func _set_east() -> void:
	_sky_set({"sun": Vector3(0.785, 0.345, 0.150), "sun_a": 1.0, "hills": 0.7, "horizon": 0.665, "amp": 0.14, "seed": 73.0, "glow": Vector2(0.74, 0.48), "glow_r": 0.92})
	# 군사를 다 덮고 일어서는 그림자(끝에야 떠오른다). 등불에 바짝 댄 인형처럼 크고 검다
	var gi := _man("xiang", Vector3(3.12, -6.6, -1.15), PI * 0.5, {"head": "crest", "armored": true, "skirt": 0.4, "sleeve": 0.0, "weapon": "ji", "cape": true}, 2.9, 1.0)
	gi.visible = false
	# 지평선의 군사: 두 겹
	props["ranks"] = []
	for r in 2:
		var c := Cut.new(600 + r)
		c.ground(-13, 13, 0.0, 0.0, 0.03, 0.0)
		var gap: float = [0.20, 0.30][r]
		var n := int(26.0 / gap)
		var tall: float = [0.62, 0.95][r]
		for i in n:
			var x := -13.0 + i * gap + c.rnd(-0.05, 0.05)
			var h := tall * c.rnd(0.92, 1.08)
			c.poly(PackedVector2Array([Vector2(x - 0.10 * tall, 0.0), Vector2(x + 0.10 * tall, 0.0), Vector2(x + 0.13 * tall, 0.60 * h), Vector2(x + 0.06 * tall, 0.76 * h), Vector2(x - 0.06 * tall, 0.76 * h), Vector2(x - 0.13 * tall, 0.60 * h)]))
			c.disc(Vector2(x + 0.02, 0.87 * h), 0.065 * tall, 0.085 * tall, 0.0, 0.0, 10)
			if i % 3 != 2:
				c.stroke([Vector2(x + 0.13 * tall, 0.1), Vector2(x + 0.20 * tall, 1.75 * h)], 0.022, 0.016, 0.0, 1)
			if i % 17 == 4:
				c.rect(x, 0, 0.03, 2.5 * tall)
				c.quad(Vector2(x, 2.5 * tall), Vector2(x - 0.62 * tall, 2.42 * tall), Vector2(x - 0.54 * tall, 1.72 * tall), Vector2(x, 1.70 * tall))
		props["ranks"].append([_put("", c, Vector3(0, [0.62, 0.36][r], [-8.2, -5.8][r]), [0.66, 0.50][r]), [0.22, 0.36][r]])
	# 가운데 줄: 말 탄 군사와 수레, 다섯 나라의 깃발
	props["mid"] = []
	for i in 9:
		var x := -7.4 + i * 1.85
		var n := _pacer(Vector3(x, 0.12, -3.1), 0.84, 0.30, 1 if i % 3 != 1 else 2)
		props["mid"].append([n, x, i])
	props["flags"] = []
	for i in 8:
		var x := -7.0 + i * 2.05
		var b := _banner(-2.7, x, 0.0, 3.05 + 0.22 * (i % 2), KINGS[i], 0.20, 0.72)
		props["flags"].append([b, x])
	# 앞의 길
	var g := Cut.new(604)
	g.ground(-14, 34, 0.0, 0.0, 0.05, 0.7)
	_put("ground", g, Vector3(0, 0, -0.5))
	# 유방의 말과 뒤따르는 번쾌
	props["own"] = _pacer(Vector3(-6.4, 0, 0), 1.06, 0.0)
	_king("king", Vector3(-6.4, 0.53, 0), PI * 0.5, {"skirt": 0.36, "waist": true, "cape": true}, 1.08)
	props["own2"] = _pacer(Vector3(-8.6, 0, -0.7), 1.04, 0.08)
	_man("kuai", Vector3(-8.6, 0.52, -0.7), PI * 0.5, {"head": "scarf", "armored": true, "skirt": 0.36, "sleeve": 0.0, "weapon": "ji"}, 1.10, 0.08)
	for i in 10:
		var c := Cut.new(620 + i)
		for q in 4:
			c.disc(Vector2(q * 0.22 - 0.3, 0.04 * (q % 2)), 0.20 - 0.025 * q, 0.07)
		_bit(c, Vector3(-6.0 + i * 1.2, 0.08 + 0.05 * (i % 3), -0.2 - 0.9 * (i % 3)), Vector2(-0.95 - 0.12 * (i % 4), 0.02), -6.6, 6.4, 0.0, 0.70)
	props["wind"] = 0.7
	props["pan"] = 0.9
	props["run"] = 0.0
	Game.sfx("drum", -6.0, 0.80)
	Game.sfx("horn", -13.0, 1.0)


func _act_east(delta: float) -> void:
	var t := scene_t
	var p := _part_of(1.4)
	var last := _now("p4_turn", "xiangyu")
	var halt := _ease(p, 0.02, 0.16) if last else 0.0          # 행군이 멎는다
	var go := 1.0 - halt
	props["run"] += go * delta
	var run: float = props["run"]
	(props["ground"] as Node3D).position.x = -fmod(run * 0.85, 20.0)
	for q in props["ranks"]:
		(q[0] as Node3D).position.x = fmod(run * float(q[1]), 3.4) - 1.7
		(q[0] as Node3D).position.y += 0.0
	for q in props["mid"]:
		var n: Node3D = q[0]
		n.position.x = wrapf(float(q[1]) + run * 0.42, -8.3, 8.3)
		if halt > 0.0:
			_fade(n, lerpf(0.30, 0.56, halt))
		_pace(n, int(run * 4.2 + q[2]))
	for i in props["flags"].size():
		var q: Array = props["flags"][i]
		var b: Node3D = q[0]
		b.position.x = wrapf(float(q[1]) + run * 0.42, -8.2, 8.2)
		b.rotation.z = -0.03 * sin(run * 2.4 + i)
		# 바람이 멎으면 깃발이 처진다
		b.scale.x = lerpf(1.0 + 0.05 * sin(t * 3.0 + i), 0.60, halt)
		# 해 앞의 깃발은 저절로 내려간다
		b.position.y = -2.1 * halt * smoothstep(0.7, 1.7, b.position.x)
	_blow(delta, go)
	props["wind"] = 0.7 * go + 0.05
	# 유방: 말 위에서 고개를 젖히고 웃으며 간다 → 해를 올려다보고 굳는다
	var come := _ease(t, 0.0, 3.8)
	var k: Node3D = men["king"]
	var kx := lerpf(-6.4, -1.75, come)
	var bob := 0.030 * absf(sin(run * 4.2 * PI * 0.5)) * go
	k.position = Vector3(kx - 0.08, 0.53 + bob, 0)
	(props["own"] as Node3D).position = Vector3(kx, bob * 0.5, 0)
	_pace(props["own"], int(run * 4.2))
	(props["own2"] as Node3D).position = Vector3(kx - 2.35, bob * 0.5, -0.7)
	_pace(props["own2"], int(run * 4.2 + 1.0))
	men["kuai"].position = Vector3(kx - 2.43, 0.52 + bob, -0.7)
	var proud := (0.5 + 0.5 * sin(t * 1.1)) * go
	_to("king", _with(RIDE, {"torso": Vector3(lerpf(-0.10, 0.02, halt), 0, 0), "head": Vector3(lerpf(-0.06 - 0.10 * proud, -0.30, halt), 0, 0), "arm_r": Vector3(lerpf(-0.55 - 0.75 * proud, 0.15, halt), 0, -0.16), "elbow_r": Vector3(-0.35, 0, 0)}), delta, 4.5)
	_to("kuai", _with(RIDE, {"torso": Vector3(0.05, 0, 0), "arm_r": Vector3(-0.62, 0, -0.12), "elbow_r": Vector3(-0.60, 0, 0), "wrist_r": Vector3(-0.30, 0, 0), "head": Vector3(-0.05 - 0.15 * halt, 0, 0)}), delta, 5.0)
	# 항우: 등을 보이고 일어섰다가, 천천히 돌아본다
	var g: Node3D = men["xiang"]
	var up := _ease(p, 0.04, 0.40) if last else 0.0
	var turn := _ease(p, 0.44, 0.60) if last else 0.0
	g.visible = up > 0.01
	if g.visible:
		_fade(g, lerpf(0.70, 0.03, up))
		g.position = Vector3(3.12, lerpf(-6.6, -2.30, up), -1.15)
		g.rotation.y = lerpf(PI * 0.5, -PI * 0.5, turn)
	var raise := _ease(p, 0.66, 0.84) if last else 0.0
	_to("xiang", _with(GUARD, {"torso": Vector3(-0.04 + 0.05 * turn, 0, 0), "head": Vector3(0.02 + 0.10 * turn, 0, 0), "arm_r": Vector3(lerpf(-0.42, -1.35, raise), 0, lerpf(-0.12, -0.40, raise)), "elbow_r": Vector3(lerpf(-0.62, -0.95, raise), 0, 0)}), delta, 4.0)
	_sky.set_shader_parameter("glow_r", lerpf(0.92, 0.50, _ease(p, 0.10, 0.95) if last else 0.0) + 0.006 * sin(t * 6.0))
	_sky.set_shader_parameter("sun", Vector3(0.785, 0.345, 0.150 + 0.030 * up))
	if last and up > 0.05 and not props.get("dread", false):
		props["dread"] = true
		Game.sfx("quake", -9.0, 0.60)
		Game.sfx("horn", -11.0, 0.55)
	if last and raise > 0.10 and not props.get("blade", false):
		props["blade"] = true
		Game.sfx("clang", -10.0, 0.62)
		Game.sfx("drum", -3.0, 0.55)
	if last and p > 0.93 and not props.get("ride", false):
		props["ride"] = true
		Game.sfx("gallop", -7.0, 0.88)
