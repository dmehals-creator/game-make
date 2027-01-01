extends "res://src/story/tiptoe.gd"
## 지도에서 큰일을 고른 바로 뒤의 짧은 그림자극(M4-12, 운영자: "특별한 이벤트는 애니메이션으로 봤으면"): 대장군의 단 · 성을 바치는 임금 · 기신의 수레.
## 말은 글로만 흐른다(녹음 없음). 시나리오 자료에서 고른 답에 "play": 이름을 붙이면 map_screen.gd가 interlude로 튼다. 한 번 본 것은 다시 나오지 않는다(between.gd)
const MO_BEATS := [
	{"scene": "altar", "who": "", "key": "", "text": "좋은 날을 골라 몸을 씻고, 단을 쌓아 예를 갖추었다.", "tell": true, "hold": 0.8},
	{"who": "", "key": "", "text": "장수마다 기뻐했다. 대장의 자리가 저마다 제 것인 줄 알았다.", "tell": true, "hold": 0.6},
	{"who": "", "key": "", "text": "단에 오른 사람은 한신이었다. 온 군사가 놀랐다.", "tell": true, "hold": 4.6},
	{"scene": "yield", "who": "", "key": "", "text": "성문이 열리고, 흰 말이 끄는 흰 수레가 나왔다.", "tell": true, "hold": 1.0},
	{"who": "", "key": "", "text": "임금은 목에 끈을 두르고, 도장을 두 손으로 바쳤다.", "tell": true, "hold": 1.6},
	{"who": "", "key": "", "text": "문루에 새 깃발이 올랐다.", "tell": true, "hold": 2.2},
	{"scene": "decoy", "who": "", "key": "", "text": "한밤, 형양의 동문이 열리고 누런 일산을 씌운 임금의 수레가 나왔다.", "tell": true, "hold": 0.8},
	{"who": "", "key": "", "text": "“한왕이 항복한다!” 초의 군사가 만세를 부르며 모두 동쪽으로 몰려들었다.", "tell": true, "hold": 0.8},
	{"who": "", "key": "", "text": "수레에 앉은 사람은 기신이었다. 한왕은 이미 서문을 나선 뒤였다.", "tell": true, "hold": 2.6},
]
const MO_CAPTIONS := {
	"altar": ["단에 오르다", "拜大將"],
	"yield": ["흰 수레", "素車白馬"],
	"decoy": ["임금의 수레", "黃屋車"],
}
const MO_CAP_AT := {"altar": Vector2(108, 66), "yield": Vector2(108, 66), "decoy": Vector2(108, 66)}
const PALEST := Color(0.95, 0.92, 0.84)
const STAIR := Vector2(-0.7, 1.1)          # 단의 층계가 놓인 x
const STAIR_H := 1.08


## 깃대와 붉은 기 하나
func _flagpole(at: Vector3, h: float, col: Color, w := 0.62) -> MeshInstance3D:
	var p := Cut.new(3)
	p.stroke([Vector2(0, 0), Vector2(0, h)], 0.045, 0.035, 0.0, 1)
	_put("", p, at, 0.05)
	var f := Cut.new(4)
	f.poly(PackedVector2Array([Vector2(0.02, 0), Vector2(w, -0.06), Vector2(w * 0.86, -0.22), Vector2(w * 1.04, -0.40), Vector2(w * 0.9, -0.60), Vector2(0.02, -0.56)]))
	var m := _put("", f, at + Vector3(0, h - 0.05, 0.02))
	m.material_override = _flat(col)
	return m


## 늘어선 군사의 그림자: 투구 쓴 머리와 어깨, 창
func _ranks(id: String, n: int, x0: float, dx: float, at: Vector3, haze: float, spear := true) -> void:
	var c := Cut.new(31)
	for i in n:
		var x := x0 + i * dx + c.rnd(-0.05, 0.05)
		var h := 1.5 + c.rnd(-0.05, 0.06)
		# 어깨 → 허리띠 → 갑옷 자락 → 두 다리
		c.poly(PackedVector2Array([Vector2(x - 0.07, h * 0.90), Vector2(x - 0.20, h * 0.83), Vector2(x - 0.21, h * 0.60), Vector2(x - 0.14, h * 0.55), Vector2(x - 0.21, h * 0.27),
			Vector2(x + 0.21, h * 0.27), Vector2(x + 0.14, h * 0.55), Vector2(x + 0.21, h * 0.60), Vector2(x + 0.20, h * 0.83), Vector2(x + 0.07, h * 0.90)]))
		for k in [-1.0, 1.0]:
			c.stroke([Vector2(x + 0.09 * k, h * 0.30), Vector2(x + 0.10 * k, 0.0)], 0.13, 0.09, 0.0, 1)
			c.rect(x + 0.10 * k - 0.10, 0.0, 0.15, 0.06)
		c.disc(Vector2(x, h + 0.05), 0.105, 0.13)
		c.tri(Vector2(x - 0.03, h + 0.15), Vector2(x + 0.03, h + 0.15), Vector2(x, h + 0.29))
	_put("", c, at, haze)
	if spear:
		var s := Cut.new(32)
		for i in n:
			var x := x0 + i * dx + 0.17
			s.stroke([Vector2(x, 0.35), Vector2(x + 0.02, 2.25)], 0.024, 0.02, 0.0, 1)
			s.tri(Vector2(x - 0.035, 2.22), Vector2(x + 0.075, 2.22), Vector2(x + 0.02, 2.46))
		_put(id, s, at + Vector3(0, 0, -0.02), haze)


# ---------- 대장군의 단 ----------
func _set_altar() -> void:
	_sky_set({"sun": Vector3(0.30, 0.40, 0.075), "sun_a": 1.0, "hills": 1.0, "horizon": 0.70, "amp": 0.30, "seed": 9.0, "glow": Vector2(0.36, 0.44), "glow_r": 0.85})
	_ranks("far", 13, -5.4, 0.46, Vector3(0, 0.0, -3.2), 0.42)
	_ranks("close", 7, -5.0, 0.52, Vector3(0, -0.15, -1.3), 0.14)
	var g := Cut.new(51)
	g.ground(-9, 9, -0.05, -0.02, 0.04, 0.3)
	_put("", g, Vector3(0, 0, -0.4))
	# 흙을 다져 쌓은 세 층의 단과 층계
	var d := Cut.new(52)
	var pts := PackedVector2Array([Vector2(STAIR.x, -0.3)])
	for i in 6:
		var x := lerpf(STAIR.x, STAIR.y, i / 6.0)
		var y := STAIR_H * (i + 1) / 6.0
		pts.append_array([Vector2(x, y), Vector2(x + (STAIR.y - STAIR.x) / 6.0, y)])
	pts.append_array([Vector2(7.0, STAIR_H), Vector2(7.0, -0.3)])
	d.poly(pts)
	for i in 9:
		d.rect(1.25 + i * 0.5, STAIR_H, 0.05, 0.30)
	d.rect(1.2, STAIR_H + 0.28, 5.0, 0.05)
	_put("", d, Vector3(0, 0, -0.35))
	for q in [[1.5, 2.0], [3.7, 2.5], [4.5, 2.2]]:
		props["f%d" % int(q[0])] = _flagpole(Vector3(q[0], STAIR_H, -0.9), q[1], Color(0.70, 0.13, 0.09))
	_man("king", Vector3(3.0, STAIR_H, 0), -PI * 0.5, {"head": "crown", "sash": true, "skirt": 0.8, "sleeve": 0.14}, 1.05)
	_man("han", Vector3(-6.0, 0, 0.1), PI * 0.5, {"sash": true, "waist": false}, 1.06)
	_man("gen", Vector3(-2.5, 0, 0.2), PI * 0.5, {"armored": true, "head": "helm", "weapon": ""}, 1.10)
	# 대장의 칼: 두 손 위에 가로놓인다
	var s := Cut.new(53)
	s.rect(-0.55, -0.025, 1.1, 0.05)
	s.rect(-0.36, -0.07, 0.04, 0.14)
	_put("blade", s, Vector3.ZERO)
	(props["blade"] as MeshInstance3D).material_override = _flat(Color(0.78, 0.58, 0.26))
	props["wind"] = 0.7
	props["near"] = 0.35


func _stair(x: float) -> float:
	return STAIR_H * clampf((x - STAIR.x + 0.15) / (STAIR.y - STAIR.x), 0.0, 1.0)


func _act_altar(delta: float) -> void:
	var t := scene_t
	var u := beat_t if scene_beat >= 2 else 0.0
	var hold := {"arm_r": Vector3(-1.15, 0.1, -0.10), "arm_l": Vector3(-1.15, -0.1, 0.10), "elbow_r": Vector3(-0.35, 0, 0), "elbow_l": Vector3(-0.35, 0, 0)}
	# 한신: 마지막 말에 들어와 단에 오르고, 칼을 받고, 군사를 돌아본다
	var x := lerpf(-4.9, 2.05, clampf(u / 4.6, 0.0, 1.0))
	var go := u > 0.0 and u < 4.6
	var took := _ease(u, 5.0, 5.7)
	var turn := _ease(u, 6.1, 6.7)
	men["han"].position = Vector3(x, _stair(x), 0.1)
	men["han"].rotation.y = lerpf(PI * 0.5, -PI * 0.5, turn)
	var p: Dictionary = _walk(REST, u, 1.0) if go else REST
	if u >= 4.6:
		p = _with(REST, {"torso": Vector3(0.42 * took * (1.0 - turn), 0, 0)})
		p = _with(p, hold) if turn < 0.5 else _with(p, {"arm_r": Vector3(-2.7, 0, -0.1), "elbow_r": Vector3(-0.1, 0, 0), "head": Vector3(-0.12, 0, 0)})
	_to("han", p, delta, 8.0)
	_to("king", _with(REST, hold if took < 0.9 else {"head": Vector3(0.1, 0, 0)}), delta, 4.0)
	# 저인 줄 알고 가슴을 펴던 장수: 한신이 지나가자 고개가 따라간다
	var proud := scene_beat == 1
	_to("gen", _with(REST, {"torso": Vector3(-0.14 if proud else 0.05, 0, 0), "head": Vector3(-0.16 if proud else 0.22 * _ease(u, 1.5, 2.4), 0, 0), "arm_r": Vector3(0.35, 0, -0.55) if proud else Vector3(0.04, 0, -0.14),
		"elbow_r": Vector3(-1.5, 0, 0) if proud else Vector3(-0.15, 0, 0)}), delta, 4.0)
	var who := "king" if took < 0.5 else "han"
	var b: MeshInstance3D = props["blade"]
	b.global_position = _hand(who) + Vector3(0, 0.05, 0.12)
	b.rotation.z = 1.35 if turn > 0.5 else 0.0
	# 군사들이 창을 들썩인다
	var cheer := _ease(u, 6.4, 7.0)
	for k in ["far", "close"]:
		(props[k] as Node3D).position.y = (0.0 if k == "far" else -0.15) + 0.16 * cheer * absf(sin(t * 6.0 + (1.0 if k == "far" else 0.0)))


# ---------- 성을 바치는 임금 ----------
func _set_yield() -> void:
	_sky_set({"sun": Vector3(0.24, 0.34, 0.07), "sun_a": 1.0, "hills": 0.8, "horizon": 0.70, "amp": 0.2, "seed": 15.0, "glow": Vector2(0.3, 0.42), "glow_r": 0.8})
	var w := Cut.new(61)
	w.gate_tower(3.0, 1.9, 2.95)
	w.rect(-1.5, 0, 2.9, 1.72)
	w.rect(4.7, 0, 5.0, 1.72)
	for i in 8:
		w.rect(-1.5 + i * 0.4, 1.70, 0.2, 0.16)
	_put("", w, Vector3(0, 0, -3.4), 0.36)
	_ranks("host", 6, -5.2, 0.5, Vector3(0, -0.1, -1.4), 0.12)
	var g := Cut.new(62)
	g.ground(-9, 9, -0.05, 0.0, 0.04, 0.7)
	_put("", g, Vector3(0, 0, -0.4))
	for h in ["horse", "car"]:
		var c := Cut.new(63)
		if h == "horse":
			c.horse(Vector2(-3.0, 0))
		else:
			c.chariot(Vector2(0, 0))
		var m := _put(h, c, Vector3(3.6, 0, -0.9))
		m.material_override = _flat(PALEST if h == "horse" else Color(0.86, 0.82, 0.73))
	_man("lord", Vector3(3.6, 0, 0.1), -PI * 0.5, {"head": "crown", "skirt": 0.8, "sleeve": 0.14}, 1.03)
	_man("han", Vector3(-1.75, 0, 0.1), PI * 0.5, {"armored": true, "head": "helm", "sash": true, "waist": true}, 1.10)
	# 목에 두른 흰 끈과 도장을 담은 함
	var box := Cut.new(64)
	box.rect(-0.11, 0.0, 0.22, 0.15)
	box.rect(-0.05, 0.15, 0.10, 0.05)
	_put("seal", box, Vector3.ZERO).material_override = _flat(Color(0.76, 0.16, 0.10))
	props["flag"] = _flagpole(Vector3(3.0, 2.7, -3.3), 1.35, Color(0.72, 0.13, 0.09), 0.9)
	props["wind"] = 0.5
	props["near"] = 0.35


func _act_yield(delta: float) -> void:
	var u := beat_t
	var k := _ease(scene_t, 0.0, 4.2)
	var x := lerpf(6.6, 4.3, k)
	(props["car"] as Node3D).position.x = x
	(props["horse"] as Node3D).position.x = x + 0.15
	var out := 1.0 if scene_beat >= 1 else 0.0
	var gone := minf(1.0, u / 2.0) if scene_beat == 1 else out
	men["lord"].position = Vector3(lerpf(2.1, 0.15, gone), 0, 0.1)
	men["lord"].visible = scene_t > 1.2
	var down := _ease(u, 2.2, 3.0) if scene_beat == 1 else out
	var offer := {"arm_r": Vector3(-1.5, 0.1, -0.08), "arm_l": Vector3(-1.5, -0.1, 0.08), "elbow_r": Vector3(-0.3, 0, 0), "elbow_l": Vector3(-0.3, 0, 0), "head": Vector3(0.45, 0, 0), "torso": Vector3(0.18, 0, 0)}
	var hold := {"arm_r": Vector3(-0.7, 0.1, -0.08), "arm_l": Vector3(-0.7, -0.1, 0.08), "elbow_r": Vector3(-0.9, 0, 0), "elbow_l": Vector3(-0.9, 0, 0), "head": Vector3(0.3, 0, 0)}
	_to("lord", _with(KNEEL, offer) if down > 0.4 else _with(_walk(REST, scene_t, 0.7 if scene_beat == 1 and u < 2.0 else 0.0), hold), delta, 5.0)
	var took := scene_beat >= 2
	_to("han", _with(REST, {"arm_r": Vector3(-1.05, 0, -0.1), "elbow_r": Vector3(-0.4, 0, 0), "torso": Vector3(0.12, 0, 0)}) if took else REST, delta, 4.0)
	(props["seal"] as Node3D).visible = men["lord"].visible
	(props["seal"] as Node3D).global_position = _hand("lord").lerp(_hand("han"), _ease(u, 0.2, 1.0) if took else 0.0) + Vector3(0, 0.03, 0.12)
	(props["flag"] as Node3D).position.y = lerpf(3.1, 4.02, _ease(u, 0.3, 2.0) if took else 0.0)
	(props["flag"] as Node3D).visible = took


# ---------- 기신의 수레 ----------
func _set_decoy() -> void:
	_sky_set({"sun": Vector3(0.47, 0.20, 0.05), "sun_a": 0.6, "hills": 0.8, "horizon": 0.70, "amp": 0.2, "seed": 27.0, "night": 1.0, "glow": Vector2(0.45, 0.55), "glow_r": 0.6})
	var w := Cut.new(71)
	w.gate_tower(3.2, 2.0, 3.5)
	w.rect(-0.4, 0, 1.9, 2.05)
	w.rect(5.0, 0, 5.0, 2.05)
	_put("", w, Vector3(0, 0, -3.4), 0.30)
	_ranks("far", 12, -5.6, 0.44, Vector3(0, 0, -2.6), 0.32)
	_ranks("host", 6, -5.6, 0.52, Vector3(0, -0.1, -1.3), 0.10)
	var g := Cut.new(72)
	g.ground(-9, 9, -0.05, 0.0, 0.04, 0.5)
	_put("", g, Vector3(0, 0, -0.4))
	# 횃불
	for i in 5:
		var at := Vector3(-4.6 + i * 1.05, 2.05 + 0.15 * (i % 2), -1.25)
		var fl := Cut.new(80 + i)
		fl.disc(Vector2(0, 0.10), 0.075, 0.17)
		fl.tri(Vector2(-0.06, 0.18), Vector2(0.06, 0.18), Vector2(0.02, 0.42))
		_put("torch%d" % i, fl, at).material_override = _flat(Color(1.0, 0.62, 0.22))
	var c := Cut.new(73)
	c.chariot(Vector2.ZERO)
	c.horse(Vector2(-3.0, 0))
	_put("car", c, Vector3(5, 0, 0.1))
	var top := Cut.new(74)
	top.poly(PackedVector2Array([Vector2(-0.95, 2.70), Vector2(-0.45, 3.00), Vector2(0.4, 3.16), Vector2(1.2, 3.00), Vector2(1.7, 2.70), Vector2(0.4, 2.84)]))
	for i in 9:
		top.rect(-0.85 + i * 0.29, 2.56, 0.05, 0.2)
	_put("top", top, Vector3(5, 0, 0.14)).material_override = _flat(Color(0.90, 0.68, 0.20))
	_man("ji", Vector3(5, 0.72, 0.0), -PI * 0.5, {"head": "crown", "skirt": 0.6, "sleeve": 0.14}, 0.98)
	props["wind"] = 0.5
	props["near"] = 0.25


func _act_decoy(delta: float) -> void:
	var x := lerpf(5.6, 0.7, _ease(scene_t, 0.0, 10.0))
	for k in ["car", "top"]:
		(props[k] as Node3D).position.x = x
		(props[k] as Node3D).position.y = 0.012 * sin(scene_t * 9.0) * (1.0 - _ease(scene_t, 7.5, 9.0))
	men["ji"].position.x = x - 0.05
	var u := beat_t if scene_beat >= 2 else 0.0
	_to("ji", _with(REST, {"head": Vector3(-0.30 * _ease(u, 0.3, 1.2), 0, 0), "torso": Vector3(-0.10 * _ease(u, 0.3, 1.2), 0, 0), "arm_r": Vector3(-0.5, 0, -0.1), "elbow_r": Vector3(-0.9, 0, 0), "arm_l": Vector3(-0.5, 0, 0.1), "elbow_l": Vector3(-0.9, 0, 0)}), delta, 4.0)
	var cheer := 1.0 if scene_beat == 1 else (1.0 - _ease(u, 0.0, 1.0) if scene_beat >= 2 else 0.0)
	for k in ["far", "host"]:
		(props[k] as Node3D).position.y = (0.0 if k == "far" else -0.1) + 0.18 * cheer * absf(sin(scene_t * 6.0 + (1.0 if k == "far" else 0.0)))
	for i in 5:
		var f: Node3D = props["torch%d" % i]
		f.scale = Vector3(1.0 + 0.10 * sin(scene_t * 11.0 + i), 1.0 + 0.22 * sin(scene_t * 13.0 + i * 2.1), 1.0)
