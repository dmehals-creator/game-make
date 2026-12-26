extends "res://src/story/xingyang.gd"
## 형양의 끝맺음: 해하를 이긴 판에서 한 번, 기록 창이 열리기 전에 흐르는 세 장면(오강 → 낙양 남궁 → 큰 바람의 노래).
## 서장과 짝을 이룬다: 팽성의 큰 바람은 고향의 노래가 되고, 하늘에 떠올랐던 세 사람(영포·팽월·한신)은 노래의 마지막 줄에서 하나씩 사라진다.
## 남궁의 등불에는 이 판에서 끝까지 함께한 사람들의 이름이 켜진다. 이야기의 근거는 『사기』 「항우본기」·「고조본기」·「유후세가」(docs/history.md 25절). 생성형 AI 그림은 없다.
## 시험: --jump prologue --era xingyang_end [--beat 말번호], 끝까지 흐르는지 --autotest --prologue --era xingyang_end

const END_BEATS := [
	{"scene": "wujiang", "who": "liubang", "key": "p3_boat", "tell": true, "hold": 0.5},
	{"who": "xiangyu", "key": "p3_none", "hold": 0.6},
	{"who": "xiangyu", "key": "p3_horse", "hold": 5.4},
	{"scene": "nangong", "who": "liubang", "key": "xy_victory", "hold": 2.4},
	{"scene": "song", "who": "liubang", "key": "p3_song1", "hold": 0.6},
	{"who": "liubang", "key": "p3_song2", "hold": 4.2},
]
const BOAT_Y := -0.13          # 배가 뜬 높이
const POEM := ["大風起兮雲飛揚", "威加海內兮歸故鄕", "安得猛士兮守四方"]
## 등불에 이름이 켜질 사람이 없을 때(다시 보기·시험)
const GUESTS := ["번쾌", "조참", "관영", "주발", "하후영", "진평", "노관", "역이기"]


func _init() -> void:
	super()
	beats = END_BEATS
	captions = {
		"wujiang": ["오강", "烏江 · 天之亡我"],
		"nangong": ["낙양 남궁", "此三者 皆人傑也"],
		"song": ["큰 바람의 노래", "大風歌 · 기원전 196년"],
	}
	names = {"liubang": "유방", "xiangyu": "항우"}
	cap_pale = []
	cap_at = {"wujiang": Vector2(108, 70), "nangong": Vector2(1290, 128), "song": Vector2(108, 62)}


func _air_of(id: String) -> Color:
	match id:
		"wujiang":
			return Color(0.80, 0.62, 0.45)
		"nangong":
			return Color(0.78, 0.63, 0.43)
	return Color(0.80, 0.69, 0.52)


## 걷는 말: 네 박자. 앞은 −X
func _walker(id: String, at: Vector3, sc: float) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.scale = Vector3.ONE * sc
	stage.add_child(n)
	var fr: Array = []
	for st in [0.0, 0.11, 0.0, -0.11]:
		var c := Cut.new(210)
		c.horse(Vector2.ZERO, st)
		# 안장과 고삐
		c.poly(PackedVector2Array([Vector2(-0.30, 1.42), Vector2(0.36, 1.42), Vector2(0.44, 1.60), Vector2(0.24, 1.55), Vector2(-0.14, 1.55), Vector2(-0.34, 1.66)]))
		var mi := MeshInstance3D.new()
		mi.mesh = c.mesh()
		_ink(mi, 0.0, 0.0)
		n.add_child(mi)
		fr.append(mi)
	n.set_meta("frames", fr)
	props[id] = n
	return n


func _step(n: Node3D, k: int) -> void:
	var fr: Array = n.get_meta("frames")
	for i in fr.size():
		(fr[i] as Node3D).visible = i == k % fr.size()


## 창을 든 군사들의 먼 줄
func _spears(cnt: int, x0: float, gap: float, sd: int) -> Cut:
	var c := Cut.new(sd)
	for i in cnt:
		var x := x0 + i * gap + c.rnd(-0.07, 0.07)
		c.poly(PackedVector2Array([Vector2(x - 0.16, 0.0), Vector2(x + 0.16, 0.0), Vector2(x + 0.18, 0.92), Vector2(x + 0.08, 1.08), Vector2(x - 0.08, 1.08), Vector2(x - 0.18, 0.92)]))
		c.disc(Vector2(x, 1.19), 0.085, 0.11)
		c.stroke([Vector2(x + 0.17, 0.1), Vector2(x + 0.19 + c.rnd(-0.05, 0.05), 2.25 + c.rnd(-0.1, 0.15))], 0.03, 0.022, 0.0, 1)
	return c


# ---------- 1. 오강: 배는 떠나고, 그는 돌아선다 ----------
func _set_wujiang() -> void:
	_sky_set({"sun": Vector3(0.24, 0.475, 0.12), "sun_a": 1.0, "hills": 0.7, "horizon": 0.60, "amp": 0.10, "seed": 53.0, "water": 1.0, "glow": Vector2(0.30, 0.46), "glow_r": 0.92})
	# 강 건너: 함께 건너온 팔천 사람의 그림자(말이 끝나면 하나도 없다)
	props["ghosts"] = []
	for r in 2:
		var gh := Cut.new(212 + r)
		for i in 25:
			var x := -7.0 + i * 0.35 + gh.rnd(-0.09, 0.09)
			var h := gh.rnd(0.92, 1.06)
			gh.poly(PackedVector2Array([Vector2(x - 0.10, 0.0), Vector2(x + 0.10, 0.0), Vector2(x + 0.09, 0.34 * h), Vector2(x + 0.13, 0.58 * h), Vector2(x + 0.06, 0.68 * h), Vector2(x - 0.06, 0.68 * h), Vector2(x - 0.13, 0.58 * h), Vector2(x - 0.09, 0.34 * h)]))
			gh.disc(Vector2(x, 0.77 * h), 0.058, 0.075)
			if i % 2 == 0:
				gh.stroke([Vector2(x + 0.12, 0.0), Vector2(x + 0.14 + gh.rnd(-0.03, 0.03), 1.42)], 0.020, 0.014, 0.0, 1)
		props["ghosts"].append(_put("", gh, Vector3(0.3 * r, 0.62 + 0.16 * r, -7.0 - 1.2 * r), 0.62 + 0.08 * r))
	# 이쪽 기슭
	var bank := Cut.new(214)
	bank.ground(-0.75, 14, 0.02, 0.05, 0.05, 0.9)
	bank.ground(-1.75, -0.75, -0.95, 0.02, 0.05, 0.4)
	_put("", bank, Vector3(0, 0, -0.45))
	var rd := Cut.new(215)
	rd.reeds(Vector2(-3.9, -1.05), 0.75, 30, 1.0, 2.0, 0.26)
	rd.reeds(Vector2(-1.15, -0.55), 0.42, 11, 0.7, 1.35, -0.22)
	rd.reeds(Vector2(3.9, -0.15), 0.55, 18, 0.9, 1.8, -0.25)
	_put("", rd, Vector3(0, 0, 0.6))
	# 배와 사공
	var bt := Node3D.new()
	bt.position = Vector3(-2.45, BOAT_Y, 0.12)
	stage.add_child(bt)
	var hull := Cut.new(216)
	hull.poly(PackedVector2Array([Vector2(-1.98, 0.56), Vector2(-1.52, 0.31), Vector2(1.36, 0.31), Vector2(1.80, 0.52), Vector2(1.44, -0.06), Vector2(-1.50, -0.06)]))
	hull.rect(-1.20, 0.29, 2.2, 0.07)
	# 뱃전의 물결
	hull.stroke([Vector2(-2.5, -0.05), Vector2(-0.4, -0.09), Vector2(2.3, -0.05)], 0.035, 0.012, 0.0, 6)
	var hm := MeshInstance3D.new()
	hm.mesh = hull.mesh()
	_ink(hm, 0.0, 0.0)
	bt.add_child(hm)
	props["boat"] = bt
	_man("old", Vector3(-3.68, 0.18, 0.05), PI * 0.5, {"head": "bun", "robe": 0.5, "skirt": 0.56, "sleeve": 0.08}, 0.88)
	var pole := Cut.new(217)
	pole.stroke([Vector2(0, -1.35), Vector2(0.10, 0.6), Vector2(0.14, 2.35)], 0.042, 0.032, 0.0, 2)
	_put("pole", pole, Vector3(-3.34, 0.3, 0.16))
	# 삿갓
	var hat := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.015
	cm.bottom_radius = 0.27
	cm.height = 0.14
	hat.mesh = cm
	hat.position = Vector3(0, 0.25, 0)
	men["old"].j["head"].add_child(hat)
	_ink(hat, 0.0, 0.0)
	# 항우와 그의 말
	_man("xiang", Vector3(1.45, 0, 0), -PI * 0.5, {"head": "crest", "armored": true, "skirt": 0.44, "sleeve": 0.0, "weapon": "ji", "cape": true}, 1.14)
	_walker("horse", Vector3(-0.05, 0.0, -0.12), 0.92)
	props["horse"].rotation.y = PI
	# 뒤쫓아 온 한군: 마지막에 지평선으로 올라온다
	var far := Cut.new(218)
	far.ground(0.4, 4.2, -1.25, 0.02, 0.05, 0.2)
	far.ground(4.2, 14, 0.02, 0.30, 0.05, 0.4)
	_put("", far, Vector3(0, 0.30, -6.0), 0.52)
	var sp := _spears(17, 4.35, 0.30, 219)
	props["han"] = _put("", sp, Vector3(0, -3.0, -6.2), 0.50)
	props["flags"] = []
	for i in 3:
		props["flags"].append(_banner(-6.1, [4.1, 5.6, 7.1][i], -4.4, 3.0, "漢" if i != 1 else "", 0.48, 0.80))
	# 물결을 따라 흐르는 갈꽃
	for i in 12:
		var c := Cut.new(220 + i)
		c.disc(Vector2.ZERO, 0.055, 0.022, 0.0, 0.3, 8)
		_bit(c, Vector3(c.rnd(-5, 5), c.rnd(0.4, 3.0), 0.5), Vector2(c.rnd(0.35, 0.8), -0.06), -5.5, 5.5, 0.5, 0.10)
	props["wind"] = 0.25
	props["pan"] = 0.8
	Game.sfx("wind", -14.0, 0.8)


func _act_wujiang(delta: float) -> void:
	var t := scene_t
	var b := scene_beat
	var p := _part_of(0.2)
	_blow(delta)
	var bob := sin(t * 1.1) * 0.035
	var x: Node3D = men["xiang"]
	var h: Node3D = props["horse"]
	var boat: Node3D = props["boat"]
	var stroke := 0.0
	var turn := 0.0
	var out := 0.0
	if b == 2:
		stroke = _ease(p, 0.02, 0.10) * (1.0 - _ease(p, 0.36, 0.44))
		turn = _ease(p, 0.40, 0.50)
		out = _ease(p, 0.62, 1.0)
	# 강 건너의 사람들은 말이 흐르는 동안 하나둘 묻힌다
	var fade := 0.0 if b == 0 else (_ease(p, 0.42, 0.92) if b == 1 else 1.0)
	for i in props["ghosts"].size():
		var g: Node3D = props["ghosts"][i]
		if fade < 1.0:
			_fade(g, lerpf(0.62 + 0.08 * i, 1.0, fade))
		g.visible = fade < 0.99
		g.position.x = 0.3 * i + 0.10 * sin(t * 0.7 + i)
	# 항우: 강을 보다가 고개를 숙이고, 말의 목을 쓰다듬은 뒤 돌아선다
	var pose := _with(GUARD, {"torso": Vector3(-0.03 + 0.012 * sin(t * 1.4), 0, 0), "head": Vector3(-0.04, 0, 0)})
	if b == 1:
		pose["head"] = Vector3(-0.10 + 0.52 * _ease(p, 0.50, 0.74), 0, 0)
		pose["torso"] = Vector3(-0.03 + 0.14 * _ease(p, 0.50, 0.74), 0, 0)
	elif b == 2:
		var rub := sin(t * 3.2) * 0.12 * stroke
		pose["arm_l"] = Vector3(lerpf(0.05, -1.42 + rub, stroke), 0, 0.10)
		pose["elbow_l"] = Vector3(lerpf(-0.15, -0.35, stroke), 0, 0)
		pose["head"] = Vector3(0.30 * stroke - 0.06 * turn, 0, 0)
		if turn > 0.0:
			var go := _ease(p, 0.55, 0.62)
			var w := _walk(pose, t * 0.62, 0.62 * go)
			pose = w
			x.position.x = 1.45 + maxf(0.0, p - 0.55) * beat_len * 0.36
		x.rotation.y = lerpf(-PI * 0.5, PI * 0.5, turn)
	_to("xiang", pose, delta, 6.0)
	# 말: 주인을 보고 섰다가, 돌아서서 배에 오른다
	var hx := -0.05
	var on := 0.0
	if b == 2:
		h.rotation.y = lerpf(PI, 0.0, _ease(p, 0.36, 0.44))
		on = _ease(p, 0.42, 0.64)
		hx = lerpf(-0.05, -1.95, on)
	var moving := on > 0.0 and on < 1.0
	_step(h, int(t * 5.0) if moving else 0)
	h.position = Vector3(hx - out * 3.6, lerpf(0.0, BOAT_Y + 0.31 + bob, on) + (0.03 * absf(sin(t * 7.8)) if moving else 0.0), -0.12)
	if b == 2 and out > 0.35:
		# 떠나는 배에서 주인을 돌아본다
		h.rotation.y = lerpf(0.0, PI, _ease(out, 0.35, 0.55))
	boat.position = Vector3(-2.45 - out * 3.6, BOAT_Y + bob, 0.12)
	boat.rotation.z = 0.012 * sin(t * 0.9 + 0.7)
	# 사공: 어서 타시라고 손짓하다가, 끝에는 장대를 민다
	var beg := absf(sin(t * 2.0)) * (1.0 - _ease(t, 3.4, 4.4)) if b == 0 else 0.0
	men["old"].position = Vector3(-3.68 - out * 3.6, BOAT_Y + 0.31 + bob, 0.05)
	_to("old", {"torso": Vector3(0.24 + 0.10 * beg + 0.16 * out, 0, 0), "head": Vector3(-0.12, 0, 0), "arm_r": Vector3(-1.05 - 0.35 * sin(t * 1.8) * out, 0, -0.05), "elbow_r": Vector3(-0.55, 0, 0),
		"arm_l": Vector3(-0.85 - 0.75 * beg, 0, 0.10), "elbow_l": Vector3(-0.55 + 0.35 * beg, 0, 0), "leg_l": Vector3(-0.22, 0, 0.05), "leg_r": Vector3(0.20, 0, -0.05)}, delta, 8.0)
	var pl: Node3D = props["pole"]
	pl.position = Vector3(-3.34 - out * 3.6, 0.02 * sin(t * 1.8) + 0.22, 0.16)
	pl.rotation.z = -0.03 + 0.10 * sin(t * 1.8) * out
	# 한군이 지평선에 선다
	var up := _ease(p, 0.60, 0.92) if b == 2 else 0.0
	(props["han"] as Node3D).position.y = lerpf(-3.0, 0.20, up)
	for i in props["flags"].size():
		var f: Node3D = props["flags"][i]
		f.position.y = lerpf(-4.4, 0.34, _ease(up, 0.10 * i, 0.70 + 0.10 * i))
		f.rotation.z = -0.02 * sin(t * 2.2 + i)
	if up > 0.1 and not props.get("march", false):
		props["march"] = true
		Game.sfx("drum", -7.0, 0.58)
		Game.sfx("horn", -16.0, 0.8)
	_sky.set_shader_parameter("night", 0.10 * up)


# ---------- 2. 낙양 남궁: 세 사람, 그리고 등불에 켜진 이름들 ----------
## 이 판에서 끝까지 함께한 사람들: 공이 큰 차례로(유방과 앞에 선 세 사람은 빼고)
func _guests() -> Array:
	var w: World = Game.world
	var ids: Array = []
	if w != null and w.scen_id == "xingyang":
		for cid in w.chars:
			if w.active(cid) and w.chars[cid].faction == w.player and not cid in ["liubang", "zhangliang", "xiaohe", "hanxin"]:
				ids.append(cid)
		ids.sort_custom(func(a: String, b: String) -> bool: return int(w.chars[a].get("merit", 0)) > int(w.chars[b].get("merit", 0)))
	if ids.is_empty():
		return GUESTS
	return ids.slice(0, 10).map(func(c: String) -> String: return w.cname(c))


func _set_nangong() -> void:
	_sky_set({"hills": 0.0, "glow": Vector2(0.52, 0.50), "glow_r": 0.80, "seed": 6.0})
	var g := Cut.new(240)
	g.rect(-14, -6, 28, 6.02)
	_put("", g, Vector3(0, 0, -0.7))
	# 열린 문밖: 낙양의 지붕과 다락
	var out := Cut.new(241)
	out.house(-7.0, 3.0, 1.4, 0.8)
	out.house(-3.3, 2.6, 1.2, 0.7)
	out.gate_tower(0.2, 2.7, 3.4)
	out.house(3.8, 2.9, 1.3, 0.75)
	_put("", out, Vector3(0, 0.15, -6.4), 0.66)
	# 기둥과 들보
	var c := Cut.new(242)
	for x in [-5.3, -1.95, 1.45, 4.85]:
		c.rect(x, 0, 0.28, 5)
		c.poly(PackedVector2Array([Vector2(x - 0.26, 3.86), Vector2(x + 0.54, 3.86), Vector2(x + 0.28, 3.52), Vector2(x, 3.52)]))
	c.rect(-7, 3.84, 14, 0.5)
	c.rect(-7, 3.72, 14, 0.05)
	_put("", c, Vector3(0, 0, -2.6), 0.12)
	# 등불마다 이름
	props["lamps"] = []
	var who := _guests()
	var gap := 6.5 / maxf(1.0, who.size())
	for i in who.size():
		var n := Node3D.new()
		n.position = Vector3(-4.95 + gap * (i + 0.5), 3.86 - 0.14 * (i % 2), -2.2)
		stage.add_child(n)
		var fr := Cut.new(243)
		fr.rect(-0.012, -0.34, 0.024, 0.36)
		fr.disc(Vector2(0, -0.68), 0.245, 0.345)
		fr.rect(-0.12, -1.06, 0.24, 0.06)
		fr.rect(-0.012, -1.20, 0.024, 0.16)
		var a := MeshInstance3D.new()
		a.mesh = fr.mesh()
		_ink(a, 0.0, 0.0)
		n.add_child(a)
		var lc := Cut.new(1)
		lc.disc(Vector2(0, -0.68), 0.215, 0.315)
		var lit := MeshInstance3D.new()
		lit.mesh = lc.mesh()
		var mat := _flat(Color(0.34, 0.24, 0.15))
		lit.material_override = mat
		lit.position.z = 0.02
		n.add_child(lit)
		var tag := Label3D.new()
		tag.text = "\n".join(Array(String(who[i]).split("")).slice(0, 4))
		tag.font = Game.font_bold
		tag.font_size = 96
		tag.line_spacing = -22.0
		tag.pixel_size = (0.185 if String(who[i]).length() <= 2 else (0.160 if String(who[i]).length() == 3 else 0.125)) / 96.0
		tag.modulate = Color(0.16, 0.09, 0.05, 0.0)
		tag.outline_size = 0
		tag.position = Vector3(0, -0.68, 0.05)
		n.add_child(tag)
		props["lamps"].append([n, mat, tag, 0.0])
	# 임금의 자리와 상
	var ds := Cut.new(250)
	ds.rect(1.45, 0, 3.3, 0.24)
	ds.rect(1.30, 0.21, 3.6, 0.07)
	ds.rect(3.62, 0.24, 0.12, 1.5)
	ds.rect(3.50, 1.68, 0.36, 0.10)
	_put("", ds, Vector3(0, 0, -0.35))
	var tb := Cut.new(251)
	tb.rect(0.85, 0.66, 1.10, 0.06)
	tb.rect(0.95, 0.2, 0.07, 0.48)
	tb.rect(1.78, 0.2, 0.07, 0.48)
	tb.poly(PackedVector2Array([Vector2(1.02, 0.72), Vector2(1.34, 0.72), Vector2(1.42, 0.96), Vector2(1.27, 1.13), Vector2(1.27, 1.22), Vector2(1.10, 1.22), Vector2(1.10, 1.13), Vector2(0.95, 0.96)]))
	tb.disc(Vector2(1.62, 0.76), 0.17, 0.04)
	_put("table", tb, Vector3(0.18, 0, 0.16))
	_king("king", Vector3(2.75, 0.27, -0.05), -PI * 0.5, {"skirt": 0.40})
	var cup := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.075
	cm.bottom_radius = 0.045
	cm.height = 0.09
	cup.mesh = cm
	cup.position = Vector3(0, -0.36, 0.04)
	men["king"].j["elbow_r"].add_child(cup)
	_ink(cup, 0.0, 0.0)
	# 장량 · 소하 · 한신
	props["three"] = []
	var xs := [-3.35, -2.05, -0.72]
	var looks := [{"head": "cap", "sleeve": 0.19, "skirt": 0.92}, {"head": "cap", "sleeve": 0.16, "skirt": 0.86, "robe": 1.15},
		{"head": "cap", "armored": true, "skirt": 0.8, "sleeve": 0.12, "sash": true, "waist": true, "cape": true}]
	for i in 3:
		var m := _man(["liang", "he", "xin"][i], Vector3(xs[i], 0, 0.0 - 0.06 * i), PI * 0.5, looks[i], [0.97, 0.95, 1.04][i], 0.80)
		var tagn := Node3D.new()
		tagn.position = Vector3(xs[i], [2.05, 2.01, 2.18][i], 0.05)
		stage.add_child(tagn)
		_glyph(tagn, ["장량", "소하", "한신"][i], Vector3.ZERO, 0.40, Color(RED, 0.0), Game.font_brush)
		props["three"].append([m, tagn, -1.0, 0.0])
	props["wind"] = 0.05
	props["pan"] = 0.6


func _act_nangong(delta: float) -> void:
	var t := scene_t
	var p := _part_of(1.6)
	# 등불이 하나씩 켜지고 이름이 비친다
	for i in props["lamps"].size():
		var q: Array = props["lamps"][i]
		var k := _ease(t, 0.5 + 0.42 * i, 1.2 + 0.42 * i)
		if k > 0.05 and float(q[3]) <= 0.05:
			Game.sfx("ui_move", -16.0, 0.72 + 0.03 * i)
		q[3] = k
		(q[1] as StandardMaterial3D).albedo_color = Color(0.34, 0.24, 0.15).lerp(LAMP, k)
		(q[2] as Label3D).modulate.a = k
		(q[0] as Node3D).rotation.z = 0.022 * sin(t * (1.3 + 0.11 * i) + i)
	# 이름을 부를 때마다 한 사람씩 앞으로 나선다
	var marks := [0.0, 0.10, 0.20]
	for i in 3:
		var q: Array = props["three"][i]
		if _spoken and p >= marks[i] and float(q[2]) < 0.0 and beat_t > 0.05:
			q[2] = t
			Game.sfx("drum", -9.0, 0.82 - 0.06 * i)
		if float(q[2]) >= 0.0 and float(q[3]) < 1.0:
			var k := clampf((t - float(q[2])) / 0.7, 0.0, 1.0)
			q[3] = k
			_fade(q[0], lerpf(0.80, 0.0, k))
			for l in (q[1] as Node3D).get_children():
				(l as Label3D).modulate = Color(RED, k)
	var toast := _ease(p, 0.60, 0.72)
	var drink := _ease(p, 0.86, 0.96)
	var laugh := sin(t * 8.0) * 0.05 * _ease(p, 0.34, 0.40) * (1.0 - _ease(p, 0.52, 0.58))
	_to("king", _with(SPRAWL, {"torso": Vector3(-0.10 + laugh + 0.12 * toast - 0.20 * drink, 0, 0), "head": Vector3(0.04 + laugh - 0.32 * drink, 0, 0),
		"arm_r": Vector3(lerpf(-0.95, lerpf(-1.75, -1.30, drink), toast), 0.12, -0.10), "elbow_r": Vector3(lerpf(-0.95, lerpf(-0.12, -1.95, drink), toast), 0, 0)}), delta, 6.0)
	var bow := _ease(p, 0.70, 0.82)
	for i in 3:
		var id: String = ["liang", "he", "xin"][i]
		_to(id, _cup({"torso": Vector3(0.05 + 0.34 * bow + 0.01 * sin(t * 1.4 + i), 0, 0), "head": Vector3(0.04 + 0.20 * bow, 0, 0)}, 0.35 + 0.65 * bow), delta, 5.0)
	_sky.set_shader_parameter("glow_r", 0.80 + 0.010 * sin(t * 9.0) + 0.006 * sin(t * 23.0))


# ---------- 3. 큰 바람의 노래 ----------
func _set_song() -> void:
	_sky_set({"sun": Vector3(0.70, 0.44, 0.13), "sun_a": 0.9, "hills": 0.85, "horizon": 0.66, "amp": 0.15, "seed": 71.0, "glow": Vector2(0.62, 0.44), "glow_r": 0.92})
	# 패의 마을
	var out := Cut.new(260)
	out.house(-7.6, 2.4, 1.0, 0.7)
	out.house(-4.6, 2.0, 0.9, 0.6)
	out.house(-1.9, 2.3, 1.0, 0.65)
	out.house(1.2, 2.0, 0.9, 0.6)
	out.house(4.2, 2.6, 1.05, 0.7)
	_put("", out, Vector3(0, 0.42, -6.6), 0.62)
	# 술자리에 둘러앉은 고향의 늙은이들
	var ol := Cut.new(261)
	ol.ground(-14, 14, 0.0, 0.0, 0.04, 0.4)
	for i in 13:
		var x := -5.6 + i * 0.92 + ol.rnd(-0.10, 0.10)
		ol.poly(PackedVector2Array([Vector2(x - 0.34, 0.0), Vector2(x + 0.34, 0.0), Vector2(x + 0.24, 0.32), Vector2(x + 0.17, 0.74), Vector2(x - 0.17, 0.74), Vector2(x - 0.26, 0.32)]))
		ol.disc(Vector2(x + 0.02, 0.90), 0.115, 0.145)
		ol.disc(Vector2(x + 0.02, 1.07), 0.05, 0.055)
		if i % 2 == 0:
			ol.stroke([Vector2(x + 0.15, 0.62), Vector2(x + 0.38, 0.72), Vector2(x + 0.40, 0.90)], 0.10, 0.05, 0.0, 3)
			ol.rect(x + 0.32, 0.90, 0.15, 0.08)
	_put("", ol, Vector3(0, 0.20, -3.6), 0.42)
	var g := Cut.new(262)
	g.ground(-14, 14, 0.0, 0.02, 0.05, 0.9)
	_put("", g, Vector3(0, 0, -0.5))
	# 바람에 휘지만 꺾이지 않는 나무
	var tr := Node3D.new()
	tr.position = Vector3(-3.75, 0, -0.85)
	stage.add_child(tr)
	var lo := Cut.new(263)
	lo.stroke([Vector2(0, -0.1), Vector2(-0.06, 0.6), Vector2(0.04, 1.15)], 0.36, 0.26)
	var lm := MeshInstance3D.new()
	lm.mesh = lo.mesh()
	_ink(lm, 0.02, 0.0)
	tr.add_child(lm)
	var top := Node3D.new()
	top.position = Vector3(0.04, 1.12, 0)
	top.scale = Vector3.ONE * 0.86
	tr.add_child(top)
	var hi := Cut.new(264)
	hi.stroke([Vector2.ZERO, Vector2(0.12, 0.6), Vector2(0.42, 1.25)], 0.27, 0.10)
	for i in 8:
		var a := Vector2(0.06 + 0.05 * i, 0.22 + 0.14 * i)
		var e := a + Vector2(hi.rnd(0.5, 1.15) * (1.0 if i % 3 != 1 else -0.7), hi.rnd(0.15, 0.55))
		hi.stroke([a, a.lerp(e, 0.5) + Vector2(0, 0.1), e], 0.075, 0.02, 0.0, 3)
		for k in 9:
			hi.disc(a.lerp(e, hi.rnd(0.3, 1.1)) + Vector2(hi.rnd(-0.1, 0.1), hi.rnd(-0.1, 0.1)), 0.13, 0.055, 0.0, hi.rnd(-1.0, 1.0), 8)
	var hm := MeshInstance3D.new()
	hm.mesh = hi.mesh()
	_ink(hm, 0.02, 0.0)
	top.add_child(hm)
	props["tree"] = top
	# 노래를 배운 패의 아이들
	props["kids"] = []
	for i in 9:
		var kc := Cut.new(265 + i)
		kc.child(Vector2.ZERO, [1.02, 1.16, 0.94, 1.10, 1.20, 0.98, 1.12, 0.92, 1.06][i], i % 3 == 2)
		var n := _put("", kc, Vector3(1.35 + (i % 5) * 0.60 + (0.30 if i >= 5 else 0.0), 0.0 if i < 5 else 0.10, 0.05 if i < 5 else -0.62), 0.0 if i < 5 else 0.12)
		props["kids"].append(n)
	# 늙은 유방: 긴 소매, 바람에 날리는 수염
	var kg := _king("king", Vector3(-1.05, 0, 0.05), PI * 0.5, {"skirt": 0.90, "sleeve": 0.12}, 1.02)
	var ink := _dark(0.0)
	kg.set_meta("sl", [_tail(kg.j["elbow_r"], Vector3(0, -0.24, 0), 8, 0.105, 0.17, 0.08, ink), _tail(kg.j["elbow_l"], Vector3(0, -0.24, 0), 8, 0.105, 0.17, 0.08, ink)])
	kg.set_meta("beard", _tail(kg.j["head"], Vector3(0, 0.02, 0.105), 4, 0.075, 0.10, 0.03, ink))
	# 하늘에 떠오르는 세 사람: 서장과 같은 그림자. 노래의 마지막 줄에서 하나씩 사라진다
	props["three"] = []
	var xs := [-3.05, -0.20, 2.60]
	for i in 3:
		var look: Dictionary = [{"head": "crest", "armored": true, "skirt": 0.55, "sleeve": 0.0, "weapon": "ji"},
			{"head": "scarf", "robe": 0.5, "skirt": 0.5, "sleeve": 0.08, "weapon": "sword"},
			{"head": "cap", "armored": true, "skirt": 0.8, "sleeve": 0.12, "weapon": "sword", "sash": true, "cape": true}][i]
		var m := _man(["bu", "yue", "xin"][i], Vector3(xs[i], 0.62, -7.0), -PI * 0.5 + 0.5, look, 2.05, 1.0)
		m.visible = false
		var box := Node3D.new()
		box.position = Vector3(xs[i] + 1.05, 4.15, -6.6)
		stage.add_child(box)
		_glyph(box, String(NAMED[i]), Vector3.ZERO, 0.78, Color(RED, 0.0), Game.font_brush)
		props["three"].append([m, box])
	# 노래의 세 줄(오른쪽부터 내려쓴 글씨)
	props["poem"] = []
	for i in 3:
		var l := Label3D.new()
		l.text = ""
		l.font = Game.font_title
		l.font_size = 128
		l.line_spacing = -26.0
		l.pixel_size = 0.232 / 128.0
		l.modulate = Color(0.13, 0.11, 0.09, 0.0)
		l.outline_size = 0
		l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		l.position = Vector3(4.10 - 0.38 * i, 3.66 - 0.10 * i, -0.9)
		stage.add_child(l)
		props["poem"].append(l)
	# 달리는 구름
	for i in 9:
		var c := Cut.new(280 + i)
		var w := c.rnd(0.9, 1.9)
		for k in 6:
			c.disc(Vector2(w * (k / 5.0 - 0.5) * 2.0, c.rnd(-0.08, 0.10)), c.rnd(0.35, 0.75), c.rnd(0.09, 0.22), 0.0, 0.0, 16)
		_bit(c, Vector3(c.rnd(-9, 9), 3.2 + 0.55 * (i % 4) + c.rnd(-0.1, 0.2), -9.0), Vector2(c.rnd(1.5, 2.6), 0.0), -10.5, 10.5, 0.0, 0.72 + 0.04 * (i % 4))
	# 바람결과 나뭇잎
	for i in 14:
		var c := Cut.new(290 + i)
		var ln := c.rnd(1.0, 2.6)
		c.stroke([Vector2.ZERO, Vector2(ln * 0.4, -0.08), Vector2(ln, 0.10)], 0.022, 0.005, 0.0, 4)
		_bit(c, Vector3(c.rnd(-8, 7), c.rnd(0.4, 3.4), 0.4 - 0.7 * (i % 3)), Vector2(c.rnd(5.5, 8.5), 0.0), -9.0, 8.0, 0.0, 0.42 + 0.12 * (i % 3))
	for i in 16:
		var c := Cut.new(310 + i)
		c.disc(Vector2.ZERO, 0.075, 0.03, 0.0, 0.0, 8)
		_bit(c, Vector3(c.rnd(-8, 7), c.rnd(0.3, 3.4), 0.5 - 0.4 * (i % 2)), Vector2(c.rnd(3.0, 6.0), -0.15), -9.0, 8.0, c.rnd(-6, 6), 0.05)
	props["wind"] = 0.8
	props["pan"] = 0.9
	Game.sfx("gale", -9.0, 1.05)


func _act_song(delta: float) -> void:
	var t := scene_t
	var b := scene_beat
	var p := _part_of(0.4)
	# 노래가 끝나면 바람도 잦아든다
	var calm := _ease(p, 0.62, 1.0) if b == 1 else 0.0
	var live := 1.0 - calm
	props["wind"] = lerpf(0.10, 0.85 + 0.15 * sin(t * 1.3), live)
	_blow(delta, 0.12 + 0.88 * live)
	(props["tree"] as Node3D).rotation.z = -(0.10 + 0.20 * live) - 0.05 * sin(t * 2.1) * live
	# 유방의 춤: 넓은 소매를 바람에 맡긴다 → 마지막 줄에서 두 팔을 떨구고 하늘을 본다
	var k: Node3D = men["king"]
	var sad := _ease(p, 0.34, 0.60) if b == 1 else 0.0
	var dn := 1.0 - sad
	k.rotation.y = PI * 0.5 + sin(t * 0.95) * 0.95 * dn
	k.position.x = -1.05 + 0.24 * sin(t * 0.6) * dn
	var a := sin(t * 1.45)
	var look_up := _ease(p, 0.40, 0.56) * (1.0 - _ease(p, 0.80, 0.92)) if b == 1 else 0.0
	var weep := _ease(p, 0.82, 0.95) if b == 1 else 0.0
	_to("king", {"torso": Vector3(-0.08 + 0.10 * a * dn + 0.10 * sad + 0.22 * weep, 0, 0.10 * a * dn), "head": Vector3(-0.10 - 0.34 * look_up + 0.42 * weep, 0.25 * a * dn, 0),
		"arm_r": Vector3(lerpf(-1.75 - 0.80 * a, lerpf(-0.10, -1.55, weep), sad), 0, lerpf(-0.45, -0.12, sad)), "elbow_r": Vector3(lerpf(-0.22, lerpf(-0.15, -1.85, weep), sad), 0, 0),
		"arm_l": Vector3(lerpf(-1.35 + 0.80 * a, 0.02, sad), 0, lerpf(0.45, 0.14, sad)), "elbow_l": Vector3(-0.22, 0, 0),
		"leg_r": Vector3(-0.18 * a * dn, 0, -0.04), "leg_l": Vector3(0.18 * a * dn, 0, 0.04), "knee_r": Vector3(0.22 * maxf(0.0, a) * dn, 0, 0), "knee_l": Vector3(0.22 * maxf(0.0, -a) * dn, 0, 0)}, delta, 6.0)
	var sl: Array = k.get_meta("sl")
	for s in 2:
		var ch: Array = sl[s]
		for i in ch.size():
			var ph := t * 4.6 - i * 0.55 + s * PI
			(ch[i] as Node3D).rotation.x = (sin(ph) * 0.26 + 0.14) * live + ((0.50 * live) if i == 0 else 0.0)
		# 춤이 그치면 소매가 아래로 늘어진다(팔이 기운 만큼 되돌림)
		var side: String = ["r", "l"][s]
		var lean: float = k.j["torso"].rotation.x + k.j["arm_" + side].rotation.x + k.j["elbow_" + side].rotation.x
		(ch[0] as Node3D).rotation.x -= lean * sad
	var bd: Array = k.get_meta("beard")
	for i in bd.size():
		(bd[i] as Node3D).rotation.x = (0.55 * live if i == 0 else 0.12 * live) + sin(t * 5.0 - i * 0.7) * (0.03 + 0.10 * live)
	# 아이들: 몸을 흔들며 따라 부른다
	for i in props["kids"].size():
		var n: Node3D = props["kids"][i]
		n.rotation.z = 0.075 * sin(t * 2.9 + (i % 2) * 0.4) * live
		n.scale.y = 1.0 + 0.030 * absf(sin(t * 2.9 + 0.5)) * live
	# 글씨가 내려온다
	var from := [0.02, 0.50, 0.02]
	for i in 3:
		var l: Label3D = props["poem"][i]
		var on := (b == 0 and i < 2 and _spoken) or b == 1
		var r := 1.0
		if b == (0 if i < 2 else 1):
			r = (_part_of(0.9) - float(from[i])) / (0.40 if i < 2 else 0.34)
		if not on:
			r = 0.0
		var line: String = POEM[i]
		var cnt := clampi(int(ceilf(clampf(r, 0.0, 1.0) * line.length())), 0, line.length())
		var txt := "\n".join(Array(line.substr(0, cnt).split("")))
		if l.text != txt:
			l.text = txt
		l.modulate.a = clampf(r * 6.0, 0.0, 0.92)
	# 세 사람: 어디서 굳센 사람을 얻어 — 떠올랐다가, 하나씩 사라진다
	for i in 3:
		var q: Array = props["three"][i]
		var m: Node3D = q[0]
		var on := _ease(p, 0.02 + 0.05 * i, 0.16 + 0.05 * i) if b == 1 else 0.0
		var off := _ease(p, 0.46 + 0.13 * i, 0.60 + 0.13 * i) if b == 1 else 0.0
		var v := on * (1.0 - off)
		m.visible = v > 0.01
		if m.visible:
			_fade(m, lerpf(1.0, 0.56, v))
			m.position.y = 0.62 + 0.30 * off
		for l in (q[1] as Node3D).get_children():
			(l as Label3D).modulate = Color(RED, v * 0.92)
	_to("bu", {"arm_r": Vector3(-0.42, 0, -0.12), "elbow_r": Vector3(-0.62, 0, 0), "wrist_r": Vector3(-0.53, 0, 0), "torso": Vector3(-0.04, 0, 0), "leg_l": Vector3(-0.15, 0, 0.06), "leg_r": Vector3(0.15, 0, -0.06)}, delta, 4.0)
	_to("yue", {"arm_r": Vector3(0.15, 0, -0.25), "elbow_r": Vector3(-0.6, 0, 0), "arm_l": Vector3(-0.3, 0, 0.3), "elbow_l": Vector3(-1.5, 0, 0), "torso": Vector3(0.12, 0, 0), "hips_y": -0.05, "leg_l": Vector3(-0.35, 0, 0.06), "knee_l": Vector3(0.4, 0, 0), "leg_r": Vector3(0.2, 0, -0.06)}, delta, 4.0)
	_to("xin", {"arm_r": Vector3(0.05, 0, -0.18), "elbow_r": Vector3(-0.3, 0, 0), "arm_l": Vector3(0.25, 0, 0.2), "elbow_l": Vector3(-0.9, 0, 0), "torso": Vector3(-0.05, 0, 0), "head": Vector3(-0.08, 0, 0)}, delta, 4.0)
