extends Node3D
## 해하의 밤에만 있는 것: 여러 겹으로 에워싼 한군의 모닥불, 초의 노래를 부르는 세 진영, 항우의 장막과 오추마, 떠날 채비를 한 팔백 기, 달.
## 『사기』 「항우본기」: "漢軍及諸侯兵圍之數重。夜聞漢軍四面皆楚歌" · "於是項王乃上馬騎，麾下壯士騎從者八百餘人，直夜潰圍南出"

const Battlefield = preload("res://src/battle/battlefield.gd")
const Heroes = preload("res://src/hero/heroes.gd")
const Mannequin = preload("res://src/render/mannequin.gd")
const Crowd = preload("res://src/battle/crowd.gd")

## 우리 진(노래가 닿는 곳)과 노래하는 세 진영
const HOME := Vector2(0.0, 6.0)
const CAMPS := [Vector2(-39.0, -24.0), Vector2(39.0, -29.0), Vector2(-2.0, -61.0)]
## 진영마다 부르는 노래(지은 가사). 한 줄씩 밤하늘에 떠오른다
const SONGS := [["강동의 밭에", "서리가 내렸네", "누가 보리를 거두나"], ["늙은 어미는", "사립문에 기대어", "해마다 같은 길을 보네"], ["창을 놓고", "돌아오라", "등불을 끄지 않았다네"]]
const TENT := Vector3(-8.5, 0.0, 16.6)
const KING := Vector2(-3.6, 13.6)       # 항우와 오추마가 서 있는 곳
const RIDERS := 58
const RIDE_V := 17.0
const START := 3.0                      # 내달리기 시작하는 자리(z)
const LANE := 6.5                       # 팔백 기가 지나는 길의 반너비
const WALL_Z := -78.0                   # 한군이 두른 목책. 팔백 기가 가운데를 부수고 나간다
const LIES := 4.0                       # 병사 동작표의 쓰러진 자세

var field = null
var fx = null
var king: Node3D = null
var _king_doll = null
var _horse: MultiMesh
var _horse_mi: MultiMeshInstance3D
## 진영마다 {"mm": [MultiMesh…], "p", "yaw", "k", "i", "r", "out", "f"(달아난 지 몇 초, -1 = 노래하는 중), "cut"(베인 방향), "left", "on", "fire", "wave"}
var _sing: Array = []
var _ride_mm: Array = []
var _ride_mi: Array = []
var _far: ShaderMaterial                # 멀리 에워싼 모닥불
var _stakes: MultiMesh                  # 목책 가운데(부서지는 곳)
var _st: Array = []                     # 부서진 말뚝: [자리, 속도, 돌기, 돈 정도, 기울기]
var _broke := -1.0
var _turn := 0
var _rp := PackedVector2Array()
var _rd := PackedFloat32Array()         # 떠나는 때
var _rr := PackedFloat32Array()
var _ri := PackedInt32Array()
var _rk := PackedInt32Array()
var ride_t := -1.0
var _north: Array = []                  # 북쪽 진영의 북과 장작(동틀 녘에 치운다)
var _t := 0.0
var _song_t := [1.0, 2.6, 4.2]
var _line := [0, 0, 0]


## 갈대가 자라지 않는 자리: 항우의 장막 둘레
func bare(p: Vector2) -> bool:
	return p.y < 24.0 and absf(p.x + 5.0) < 15.0


func build(f) -> void:
	field = f
	_fires()
	_tents()
	_home()
	_palisade()


# ---------- 에워싼 모닥불 ----------
## 멀리 여러 겹으로 이어진 불빛. 멀어도 점으로 남게 크기를 거리에 맞춘다
func _fires() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 202
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	mm.mesh = q
	var pts := []
	for ring in 5:
		var r := 74.0 + ring * 17.0
		var n := 34 + ring * 13
		for i in n:
			var a := TAU * (i + rng.randf_range(-0.32, 0.32)) / n
			var p := Vector2(cos(a), sin(a) * 0.92) * (r + rng.randf_range(-6.0, 6.0)) + Vector2(0.0, -22.0)
			if p.y > 12.0 and p.y < 32.0:
				continue
			pts.append(Vector3(p.x, 0.0, p.y))
	mm.instance_count = pts.size()
	for i in pts.size():
		mm.set_instance_transform(i, Transform3D(Basis(), pts[i]))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float dim = 0.0;
varying vec4 r;
void vertex() {
	r = INSTANCE_CUSTOM;
	vec3 at = MODEL_MATRIX[3].xyz;
	vec4 v = VIEW_MATRIX * vec4(at + vec3(0.0, 0.9, 0.0), 1.0);
	float d = -v.z;
	float s = (1.5 + 1.1 * r.x) + d * 0.012;
	v.xy += VERTEX.xy * s * vec2(1.0, 1.25);
	POSITION = PROJECTION_MATRIX * v;
}
void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float fl = 0.78 + 0.22 * sin(TIME * (6.0 + 5.0 * r.y) + r.z * 40.0) * sin(TIME * 3.7 + r.w * 20.0);
	// 가운데는 붓으로 찍은 불꽃, 둘레는 옅게 번지는 빛
	float core = 1.0 - smoothstep(0.16, 0.30, length(c * vec2(1.35, 1.0) + vec2(0.05 * sin(TIME * 9.0 + r.x * 30.0) * (1.0 - UV.y), 0.12)));
	float glow = pow(max(0.0, 1.0 - length(c)), 2.2) * 0.62 * fl;
	ALBEDO = mix(vec3(0.86, 0.33, 0.08), vec3(1.0, 0.80, 0.42), core);
	ALPHA = clamp(core * 0.95 + glow, 0.0, 1.0) * (1.0 - dim);
}
"""
	m.render_priority = 10
	_far = m
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-260, -5, -260), Vector3(520, 40, 520))
	add_child(mi)


## 불빛 곁의 군막들(그림자처럼 어둡다)
func _tents() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	var cm := CylinderMesh.new()
	cm.top_radius = 0.08
	cm.bottom_radius = 2.3
	cm.height = 2.9
	cm.radial_segments = 8
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cm
	var list := []
	for ring in 3:
		var n := 26 + ring * 9
		for i in n:
			var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / n
			var p := Vector2(cos(a), sin(a) * 0.92) * (70.0 + ring * 14.0 + rng.randf_range(-3.0, 3.0)) + Vector2(0.0, -22.0)
			if p.y > 10.0 or p.distance_to(Vector2(0, -90)) < 13.0:
				continue
			list.append(Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.8, 1.35)), Vector3(p.x, 1.4, p.y)))
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = field.toon(Color("#8d8474"))
	add_child(mi)
	var pts := []
	for i in 30:
		var a := TAU * i / 30.0
		var p := Vector2(cos(a), sin(a) * 0.92) * 66.0 + Vector2(0.0, -22.0)
		if p.y < 8.0 and absf(p.x) > 7.0:
			pts.append(Vector3(p.x, 0.0, p.y))
	field.make_flags(pts, Game.HAN, 5.4)


# ---------- 우리 진 ----------
## 항우의 큰 장막, 화톳불, 푸른 깃발
func _home() -> void:
	var wood: Material = field.toon(Color("#4d3a29"))
	var cloth: Color = Color("#2b5a50")
	_big_tent(TENT, 4.6, 2.3, 5.2, cloth)
	for q in [[12.5, 17.2, 2.4], [19.0, 16.0, 2.0], [-21.0, 17.0, 2.2], [27.0, 17.4, 2.2], [-29.5, 16.4, 2.0]]:
		field._tent(Vector3(q[0], 0.0, q[1]), q[2], float(q[2]) * 1.2, Color("#9a917e"))
	var pts := []
	for x in [-33.0, -25.0, -16.5, -2.5, 8.0, 16.0, 23.0, 32.0]:
		pts.append(Vector3(x, 0.0, 14.8 + 0.5 * absf(sin(x))))
	field.make_flags(pts, Game.CHU, 5.6, Battlefield.Banner.OURS)
	# 목책 몇 토막
	for x in range(-44, 45, 4):
		if absi(x) < 7:
			continue
		for k in 3:
			var p := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.03
			cm.bottom_radius = 0.12
			cm.height = 2.1
			cm.radial_segments = 5
			p.mesh = cm
			p.material_override = wood
			p.position = Vector3(x + k * 0.6, 0.95, 18.8 + sin(x + k) * 0.15)
			p.rotation = Vector3(-0.25, 0.0, 0.05 * sin(x * 3.0 + k))
			add_child(p)


## 기둥이 선 네모 장막: 안에서 불빛이 새어 나온다
func _big_tent(at: Vector3, w: float, h: float, d: float, col: Color) -> void:
	var t := Node3D.new()
	add_child(t)
	t.position = at
	t.rotation.y = 0.28
	var m: StandardMaterial3D = field.toon(col)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var gold: Material = field.toon(Color("#b08a3c"))
	var wall := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w * 1.7, h, d)
	wall.mesh = bm
	wall.material_override = m
	wall.position = Vector3(0, h * 0.5, 1.2)
	t.add_child(wall)
	var roof := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.25
	cm.bottom_radius = w * 1.32
	cm.height = 2.5
	cm.radial_segments = 4
	roof.mesh = cm
	roof.material_override = field.toon(col.darkened(0.18))
	roof.rotation.y = PI * 0.25
	roof.scale = Vector3(1.0, 1.0, 0.86)
	roof.position = Vector3(0, h + 1.2, 1.2)
	t.add_child(roof)
	var knob := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.26
	sp.height = 0.52
	knob.mesh = sp
	knob.material_override = gold
	knob.position = Vector3(0, h + 2.6, 1.2)
	t.add_child(knob)
	# 걷어 올린 앞자락 안의 불빛
	var glow := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.2, h * 0.86)
	glow.mesh = q
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color(0.98, 0.70, 0.34)
	glow.material_override = gm
	glow.position = Vector3(0, h * 0.43, 1.2 - d * 0.5 - 0.03)
	glow.rotation.y = PI
	t.add_child(glow)
	for sx in [-1.25, 1.25]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.16, h + 0.2, 0.16)
		post.mesh = pm
		post.material_override = gold
		post.position = Vector3(sx, h * 0.5, 1.2 - d * 0.5 - 0.1)
		t.add_child(post)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.70, 0.38)
	lamp.light_energy = 1.7
	lamp.omni_range = 9.0
	lamp.position = Vector3(0, 1.7, 1.2 - d * 0.5 - 1.6)
	t.add_child(lamp)
	Battlefield.blocks.append(Vector3(at.x, at.z + 0.6, 4.4))


## 싸움이 시작될 때 이미 타고 있는 것
func light(f) -> void:
	fx = f
	for q in [Vector2(-15.5, 13.8), Vector2(5.6, 14.6), Vector2(-31.0, 13.6), Vector2(30.0, 14.0)]:
		fx.fire(Vector3(q.x, 0.25, q.y), 0.55, 900.0, 2.4)
	for k in CAMPS.size():
		var at: Vector2 = CAMPS[k]
		_sing[k].fire = fx.fire(Vector3(at.x, 0.3, at.y), 1.7, 900.0, 3.4)
		var wood := _logs(at)
		if k == 2:
			_north.append(wood)
		Battlefield.blocks.append(Vector3(at.x, at.y, 1.5))


func _logs(at: Vector2) -> Node3D:
	var wood: Material = field.toon(Color("#2c2019"))
	var n := Node3D.new()
	add_child(n)
	for k in 7:
		var p := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.09
		cm.bottom_radius = 0.15
		cm.height = 2.3
		cm.radial_segments = 6
		p.mesh = cm
		p.material_override = wood
		var a := TAU * k / 7.0
		p.position = Vector3(at.x + cos(a) * 0.62, 0.72, at.y + sin(a) * 0.62)
		p.rotation = Vector3(-sin(a) * 0.72, 0.0, cos(a) * 0.72)
		n.add_child(p)
	return n


# ---------- 노래하는 진영 ----------
## 모닥불을 등지지 않고 우리 쪽을 보고 둘러선 군사들과 큰북. 싸우지는 않는다
func choirs(crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for k in CAMPS.size():
		var at: Vector2 = CAMPS[k]
		var out := (at - HOME).normalized()
		var base := out.angle()
		var s := {"p": PackedVector2Array(), "yaw": PackedFloat32Array(), "k": PackedInt32Array(), "i": PackedInt32Array(), "r": PackedFloat32Array(),
			"f": PackedFloat32Array(), "cut": {}, "out": out, "left": 0, "away": 0.0, "on": true, "mm": [], "fire": {}, "wave": null, "busy": 0.0}
		var n := [0, 0]
		for row in 3:
			var r := 8.6 + row * 1.7
			var m := 17 + row * 3
			for i in m:
				var a := base + lerpf(-1.45, 1.45, (i + 0.5) / m) + rng.randf_range(-0.03, 0.03)
				var p := at + Vector2(cos(a), sin(a)) * (r + rng.randf_range(-0.2, 0.2))
				var kd := (i + row) % 2
				s.p.append(p)
				s.yaw.append(Crowd.yaw_of(at - p) + rng.randf_range(-0.12, 0.12))
				s.k.append(kd)
				s.i.append(n[kd])
				s.r.append(rng.randf())
				s.f.append(-1.0)
				n[kd] += 1
		s.left = s.p.size()
		for kd in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			# 창을 세워 든 군사와 칼을 찬 군사를 섞는다
			mm.mesh = crowd.mm_nodes[kd][1].multimesh.mesh
			mm.instance_count = n[kd]
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = crowd.mm_nodes[kd][1].material_override
			mi.custom_aabb = AABB(Vector3(at.x - 60, -3, at.y - 60), Vector3(120, 12, 120))
			add_child(mi)
			s.mm.append(mm)
		s.wave = _wave(at, out)
		var drum := _drum(at + out.rotated(1.75) * 7.2, at)
		if k == 2:
			_north.append(drum)
		_sing.append(s)
		_pose_choir(s, 0.0)
	_column(crowd)
	_king_node()


func _pose_choir(s: Dictionary, delta: float) -> void:
	for j in s.p.size():
		var p: Vector2 = s.p[j]
		var r: float = s.r[j]
		var mm: MultiMesh = s.mm[s.k[j]]
		var yaw: float = s.yaw[j]
		var anim := 0.0
		var at := 0.0
		var b := Basis(Vector3.UP, yaw)
		var t: float = s.f[j]
		if s.cut.has(j):
			# 칼에 쓰러졌다: 뒤로 밀리며 눕는다
			if t > 1.6:
				continue
			s.f[j] = t + delta
			var d: Vector2 = s.cut[j]
			p += d * 1.7 * (1.0 - exp(-t * 4.0))
			b = Basis(Vector3.UP, atan2(-d.x, -d.y))
			anim = LIES
			at = clampf(t * 1.3, 0.0, 1.0)
		elif t >= 0.0:
			if t > 8.0:
				continue
			s.f[j] = t + delta
			var dir: Vector2 = (s.out as Vector2).rotated((r - 0.5) * 1.3)
			p += dir * 6.2 * t
			yaw = lerp_angle(yaw, atan2(dir.x, dir.y), clampf(t * 3.0, 0.0, 1.0))
			b = Basis(Vector3.UP, yaw)
			anim = 5.0
			at = fmod(t * 1.9 + r, 1.0)
			if t + delta > 7.4:
				b = b.scaled(Vector3.ONE * 0.001)
		else:
			# 노래에 맞춰 몸이 좌우로 흔들린다
			b = b * Basis(Vector3(0, 0, 1), 0.075 * sin(_t * 1.45 + r * 0.8))
		mm.set_instance_transform(s.i[j], Transform3D(b, Vector3(p.x, Battlefield.ground_at(p.x, p.y), p.y)))
		mm.set_instance_custom_data(s.i[j], Color(anim, at, r, 1.0))


func _drum(p: Vector2, face: Vector2) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.position = Vector3(p.x, 0.0, p.y)
	n.rotation.y = Crowd.yaw_of(face - p)
	var wood: Material = field.toon(Color("#5a3323"))
	var skin: Material = field.toon(Color("#cdb68c"))
	var c := CylinderMesh.new()
	c.top_radius = 0.95
	c.bottom_radius = 0.95
	c.height = 1.1
	c.radial_segments = 18
	var body := MeshInstance3D.new()
	body.mesh = c
	body.material_override = field.toon(Color("#8a2a20"))
	body.position = Vector3(0, 1.75, 0)
	body.rotation.x = PI * 0.5
	n.add_child(body)
	for sz in [-0.56, 0.56]:
		var h := MeshInstance3D.new()
		var hc := CylinderMesh.new()
		hc.top_radius = 0.9
		hc.bottom_radius = 0.9
		hc.height = 0.03
		h.mesh = hc
		h.material_override = skin
		h.position = Vector3(0, 1.75, sz)
		h.rotation.x = PI * 0.5
		n.add_child(h)
	for sx in [-0.85, 0.85]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.14, 2.9, 0.14)
		post.mesh = pm
		post.material_override = wood
		post.position = Vector3(sx * 1.2, 1.45, 0)
		n.add_child(post)
	return n


## 노랫소리가 땅을 타고 번지는 물결(노래하는 동안만)
func _wave(at: Vector2, out: Vector2) -> ShaderMaterial:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(112, 112)
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec2 to;
uniform float k = 1.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 p = (UV - 0.5) * 112.0;
	float d = length(p);
	float ph = d / 9.5 - TIME * 0.42;
	float w = abs(fract(ph) - 0.5) * 2.0;
	float brush = n(vec2(atan(p.y, p.x) * 9.0, floor(ph) * 7.0));
	float line = smoothstep(0.90 - 0.05 * brush, 0.985, w) * smoothstep(0.24, 0.62, brush);
	float dir = smoothstep(0.10, 0.92, dot(normalize(p + vec2(0.001)), to));
	float fade = smoothstep(9.0, 15.0, d) * (1.0 - smoothstep(26.0, 55.0, d));
	ALBEDO = vec3(0.96, 0.80, 0.48);
	ALPHA = line * dir * fade * 0.50 * k;
}
"""
	m.render_priority = 9
	m.set_shader_parameter("to", -out)
	mi.material_override = m
	mi.position = Vector3(at.x, 0.09, at.y)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return m


## 아직 노래하는 정도(0~1)
func singing(k: int) -> float:
	var s: Dictionary = _sing[k]
	return float(s.left) / maxf(1.0, s.p.size()) if s.on else 0.0


## 노래하던 군사들이 하나둘 달아난다. amount = 진영 전체를 1로 본 몫
func scatter(k: int, amount: float) -> void:
	var s: Dictionary = _sing[k]
	if not s.on:
		return
	s.away += amount * s.p.size()
	while s.away >= 1.0 and s.left > 0:
		s.away -= 1.0
		var j := randi() % int(s.p.size())
		for q in s.p.size():
			if float(s.f[(j + q) % s.p.size()]) < 0.0:
				_flee(s, (j + q) % s.p.size())
				break


func _flee(s: Dictionary, j: int) -> void:
	s.f[j] = 0.0
	s.left -= 1
	s.busy = 9.0


## 칼춤이 노래하는 군사들 사이를 지나간다. inside(자리) = 칼에 닿았나. 닿은 자는 쓰러지고 곁의 자들은 달아난다
func cut(inside: Callable, dir: Vector2, heavy: bool, at: Vector2) -> int:
	var n := 0
	for k in _sing.size():
		var s: Dictionary = _sing[k]
		if not s.on or at.distance_to(CAMPS[k]) > 18.0:
			continue
		var hit := []
		for j in s.p.size():
			if float(s.f[j]) < 0.0 and inside.call(s.p[j]):
				hit.append(j)
		for j in hit:
			if n >= (9 if heavy else 5):
				break
			n += 1
			_flee(s, j)
			var d: Vector2 = ((s.p[j] as Vector2) - at).normalized()
			s.cut[j] = (d * 0.7 + dir * 0.3).normalized()
			if fx != null and n <= 4:
				fx.splash(Vector3(s.p[j].x, 1.2, s.p[j].y), Vector3(d.x, 0.3, d.y), true, heavy)
			for q in s.p.size():
				if float(s.f[q]) < 0.0 and (s.p[q] as Vector2).distance_to(s.p[j]) < 1.7 and randf() < 0.42:
					_flee(s, q)
	return n


## 노래가 멎는다: 불이 꺼지고 남은 군사들이 흩어진다
## 그 진영에서 가장 가까운, 아직 노래하는 사람의 자리(없으면 INF — 시험 봇이 벨 곳)
func near_singer(k: int, p: Vector2) -> Vector2:
	var s: Dictionary = _sing[k]
	var best := Vector2.INF
	for j in s.p.size():
		if float(s.f[j]) < 0.0 and not s.cut.has(j) and (best == Vector2.INF or p.distance_squared_to(s.p[j]) < p.distance_squared_to(best)):
			best = s.p[j]
	return best


func hush(k: int) -> void:
	var s: Dictionary = _sing[k]
	if not s.on:
		return
	s.on = false
	for j in s.p.size():
		if float(s.f[j]) < 0.0:
			_flee(s, j)
	var at: Vector2 = CAMPS[k]
	fx.douse(s.fire)
	fx.dust(Vector3(at.x, 0.8, at.y), 2.2, 30, 3.0, Color(0.42, 0.44, 0.50))
	fx.dust(Vector3(at.x, 0.2, at.y), 5.0, 26, 2.0, Color(0.24, 0.24, 0.28))
	var m: ShaderMaterial = s.wave
	create_tween().tween_method(func(v: float) -> void: m.set_shader_parameter("k", v), 1.0, 0.0, 0.7)


# ---------- 팔백 기 ----------
func _column(crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 800
	var n := [0, 0]
	for j in RIDERS:
		# 장막 양옆에 줄지어 기다린다
		var side := -1.0 if j % 2 == 0 else 1.0
		var a := j / 2
		var p := Vector2(side * (12.5 + (a % 8) * 2.5) + (4.0 if side > 0 else -9.0), 12.6 + (a / 8) * 3.0) + Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3))
		_rp.append(p)
		_rd.append(0.0)
		_rr.append(rng.randf())
		var near := 0 if j < 18 else 1
		_rk.append(near)
		_ri.append(n[near])
		n[near] += 1
	for q in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = crowd.mm_nodes[Mannequin.K_CAV][q].multimesh.mesh
		mm.instance_count = n[q]
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = crowd.mm_nodes[Mannequin.K_CAV][q].material_override
		mi.custom_aabb = AABB(Vector3(-60, -3, -140), Vector3(120, 12, 190))
		add_child(mi)
		_ride_mm.append(mm)
		_ride_mi.append(mi)
	for j in RIDERS:
		_put_rider(j, _rp[j], PI, 0.0, 0.0)


func _put_rider(j: int, p: Vector2, yaw: float, anim: float, at: float) -> void:
	var mm: MultiMesh = _ride_mm[_rk[j]]
	mm.set_instance_transform(_ri[j], Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, Battlefield.ground_at(p.x, p.y), p.y)))
	mm.set_instance_custom_data(_ri[j], Color(anim, at, _rr[j], 0.0))


## 장막 앞에 선 항우와 검은 말 오추마
func _king_node() -> void:
	king = Node3D.new()
	add_child(king)
	king.position = Vector3(KING.x, 0.0, KING.y)
	king.rotation.y = PI - 0.35
	_horse = MultiMesh.new()
	_horse.transform_format = MultiMesh.TRANSFORM_3D
	_horse.use_custom_data = true
	_horse.mesh = Mannequin.horse_mesh()
	_horse.instance_count = 1
	_horse_mi = MultiMeshInstance3D.new()
	_horse_mi.multimesh = _horse
	_horse_mi.material_override = Mannequin.crowd_material(Mannequin.K_CAV)
	_horse_mi.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 6, 8))
	king.add_child(_horse_mi)
	_king_doll = load("res://src/hero/doll.gd").new()
	king.add_child(_king_doll)
	var look: Dictionary = Heroes.look("xiangyu")
	_king_doll.build(look)
	_king_doll.scale = Vector3.ONE * 1.24
	# 곁의 화톳불이 얼굴을 비춘다
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.66, 0.36)
	lamp.light_energy = 2.2
	lamp.omni_range = 6.5
	lamp.position = Vector3(1.4, 2.3, 2.2)
	king.add_child(lamp)
	_stand_king()


## 말고삐 곁에 서서 고개를 숙이고 있다
func _stand_king() -> void:
	_horse.set_instance_transform(0, Transform3D(Basis(Vector3.UP, 0.25).scaled(Vector3.ONE * 1.2), Vector3(-1.75, 0.0, 0.3)))
	_horse.set_instance_custom_data(0, Color(0.0, 0.0, 0.55, 0.0))
	_king_doll.position = Vector3(0.0, 0.0, 0.2)
	_king_doll.apply({"hips": Vector3(0, 0.1, 0), "torso": Vector3(0.16, 0, 0), "head": Vector3(0.42, 0.15, 0),
		"arm_r": Vector3(-0.55, 0.0, -0.32), "elbow_r": Vector3(-0.5, 0, 0), "wrist_r": Vector3(-0.45, 0, 0),
		"arm_l": Vector3(-0.25, 0, 0.42), "elbow_l": Vector3(-0.55, 0, 0),
		"leg_r": Vector3(-0.05, 0, -0.12), "leg_l": Vector3(0.04, 0, 0.12)}, 0.0, 0.0)


## 말에 올라 극을 치켜든다
func mount() -> void:
	king.rotation.y = PI
	_king_doll.position = Vector3(0.0, 0.62, -0.05)
	_ride_pose(0.0)


func _ride_pose(ph: float) -> void:
	var bob := absf(sin(ph * TAU)) * 0.10 if ride_t >= 0.0 else 0.0
	_horse.set_instance_transform(0, Transform3D(Basis().scaled(Vector3.ONE * 1.2), Vector3.ZERO))
	_horse.set_instance_custom_data(0, Color(1.0 if ride_t >= 0.0 else 0.0, fmod(ph, 1.0), 0.55, 0.0))
	_king_doll.position.y = 0.60 + bob
	var up := clampf(1.0 - ride_t / 2.2, 0.0, 1.0) if ride_t >= 0.0 else 1.0
	_king_doll.apply({"hips": Vector3(0, 0, 0), "torso": Vector3(lerpf(0.34, -0.06, up), 0, 0), "head": Vector3(lerpf(-0.22, -0.12, up), 0, 0),
		"arm_r": Vector3(lerpf(-1.05, -2.75, up), 0.0, -0.25), "elbow_r": Vector3(-0.15, 0, 0), "wrist_r": Vector3(lerpf(1.25, 0.9, up), 0, 0),
		"arm_l": Vector3(-0.75, 0, 0.22), "elbow_l": Vector3(-0.8, 0, 0),
		"leg_r": Vector3(-1.15, 0, -0.62), "knee_r": Vector3(1.35, 0, 0), "leg_l": Vector3(-1.15, 0, 0.62), "knee_l": Vector3(1.35, 0, 0)}, 0.0, 0.0)
	_king_doll.set_cape(1.3 if ride_t >= 0.0 else 0.2)


## 내달린다. 장면이 바뀌는 때라 항우 바로 뒤에 쐐기꼴로 다시 세운다
func ride() -> void:
	ride_t = 0.0
	king.position = Vector3(0.0, 0.0, START)
	for j in RIDERS:
		var l := j % 8
		var row := j / 8
		var off := (l - 3.5) * 1.72
		_rp[j] = Vector2(off + (_rr[j] - 0.5) * 0.7, START + 2.6 + row * 2.6 + absf(off) * 0.55 + (fmod(_rr[j] * 7.0, 1.0) - 0.5) * 1.1)
		_rd[j] = _rr[j] * 0.22


## 항우가 와 있는 자리(z)
func front() -> float:
	return START - _run(ride_t)


## 떠난 지 t초에 달려온 거리(처음 잠깐은 발을 뗀다)
func _run(t: float) -> float:
	return RIDE_V * maxf(0.0, t - 0.35 * (1.0 - exp(-t * 3.0))) if t > 0.0 else 0.0


func _ride_tick(delta: float) -> void:
	ride_t += delta
	if ride_t > 14.0:
		king.visible = false
		for m in _ride_mi:
			m.visible = false
		return
	king.position = Vector3(0.0, 0.0, front())
	_ride_pose(ride_t * 1.55)
	for j in RIDERS:
		var t := ride_t - _rd[j]
		var at := _rp[j]
		at.x += sin(ride_t * 1.3 + _rr[j] * 9.0) * 0.25
		at.y -= _run(t)
		_put_rider(j, at, PI, 1.0 if t > 0.0 else 0.0, fmod(maxf(0.0, t) * 1.5 + _rr[j], 1.0))


func _process(delta: float) -> void:
	_t += delta
	_turn += 1
	for k in _sing.size():
		var s: Dictionary = _sing[k]
		s.busy = maxf(0.0, float(s.busy) - delta)
		# 흔들리는 것만이면 세 번에 한 번씩 돌아가며 움직인다
		if float(s.busy) > 0.0:
			_pose_choir(s, delta)
		elif s.on and _turn % 3 == k:
			_pose_choir(s, delta)
		if s.on:
			_song_t[k] -= delta
			if _song_t[k] <= 0.0:
				_song_t[k] = 5.4
				_letters(k)
	if ride_t >= 0.0 and ride_t <= 14.0:
		_ride_tick(delta)
	if _broke >= 0.0 and _broke < 3.0:
		_splinter(delta)


# ---------- 목책 ----------
## 한군이 두른 끝을 뾰족하게 깎은 말뚝 울타리. 가운데는 따로 두어 부서질 수 있게 한다
func _palisade() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 78
	var cm := CylinderMesh.new()
	cm.top_radius = 0.03
	cm.bottom_radius = 0.17
	cm.height = 3.0
	cm.radial_segments = 5
	var side := []
	var x := -58.0
	while x < 58.0:
		var b := Basis(Vector3(1, 0, 0), rng.randf_range(-0.10, 0.06)) * Basis(Vector3(0, 0, 1), rng.randf_range(-0.07, 0.07))
		b = b.scaled(Vector3(1.0, rng.randf_range(0.86, 1.14), 1.0))
		var tr := Transform3D(b, Vector3(x, 1.25, WALL_Z + sin(x * 0.35) * 0.35 + rng.randf_range(-0.12, 0.12)))
		if absf(x) < LANE + 1.5:
			_st.append({"tr": tr, "v": Vector3(rng.randf_range(-4.0, 4.0) + x * 0.5, rng.randf_range(4.0, 10.0), rng.randf_range(-15.0, -7.0)),
				"ax": Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.6, 0.6), rng.randf_range(-1.0, 1.0)).normalized(), "w": rng.randf_range(4.0, 11.0)})
		else:
			side.append(tr)
		x += rng.randf_range(0.40, 0.52)
	var wood: Material = field.toon(Color("#6b5138"))
	for list in [side, _st.map(func(q): return q.tr)]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = cm
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = wood
		mi.custom_aabb = AABB(Vector3(-62, -2, WALL_Z - 40), Vector3(124, 24, 60))
		add_child(mi)
		_stakes = mm
	# 가로로 묶은 나무
	for s in [-1.0, 1.0]:
		for y in [0.95, 1.95]:
			var bar := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(50.0, 0.13, 0.13)
			bar.mesh = bm
			bar.material_override = wood
			bar.position = Vector3(s * (LANE + 1.5 + 25.0), y, WALL_Z + 0.22)
			add_child(bar)


## 말이 들이받아 목책이 터져 나간다. 처음 한 번만 참
func break_wall() -> bool:
	if _broke >= 0.0:
		return false
	_broke = 0.0
	if fx != null:
		for x in [-5.0, 0.0, 5.0]:
			fx.dust(Vector3(x, 0.4, WALL_Z - 1.0), 3.6, 18, 2.4)
	return true


func _splinter(delta: float) -> void:
	_broke += delta
	for i in _st.size():
		var q: Dictionary = _st[i]
		var tr: Transform3D = q.tr
		var t := _broke
		var v: Vector3 = q.v
		var y: float = tr.origin.y + v.y * t - 11.0 * t * t
		var stop := 1.0
		if y < 0.12:
			# 땅에 떨어지면 거기 눕는다
			var land: float = (v.y + sqrt(v.y * v.y + 44.0 * maxf(0.0, tr.origin.y - 0.12))) / 22.0
			stop = land / maxf(0.001, t)
			y = 0.12
		var at := tr.origin + Vector3(v.x, 0.0, v.z) * t * stop
		at.y = y
		var b := Basis(q.ax, float(q.w) * t * stop) * tr.basis
		if y <= 0.12:
			b = Basis(Vector3.UP, float(q.w)) * Basis(Vector3(1, 0, 0), PI * 0.5) * Basis().scaled(tr.basis.get_scale())
		_stakes.set_instance_transform(i, Transform3D(b, at))


## 동이 튼다: 불빛은 사그라들고 연기만 남는다
func dawn() -> void:
	_far.set_shader_parameter("dim", 0.86)
	ride_t = 15.0
	king.visible = false
	# 길목 한복판의 북과 타다 남은 장작은 밤사이 치웠다(싸움을 가린다)
	for n in _north:
		n.visible = false
	Battlefield.blocks.erase(Vector3(CAMPS[2].x, CAMPS[2].y, 1.5))
	for m in _ride_mi:
		m.visible = false
	if _broke < 0.0:
		break_wall()
	if fx != null:
		for q in [Vector2(-39, -24), Vector2(39, -29), Vector2(-52, -70), Vector2(48, -66)]:
			fx.dust(Vector3(q.x, 1.2, q.y), 2.6, 26, 6.0, Color(0.44, 0.40, 0.42))


## 노랫말 한 줄이 밤하늘에 떠올라 우리 진 쪽으로 흘러간다
func _letters(k: int) -> void:
	var words: Array = SONGS[k]
	var w: String = words[_line[k] % words.size()]
	_line[k] += 1
	var at: Vector2 = CAMPS[k]
	var to := (HOME - at).normalized()
	var lab := Label3D.new()
	lab.text = w
	lab.font = Game.font_brush
	lab.font_size = 150
	lab.pixel_size = 0.0185
	lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lab.modulate = Color(0.98, 0.86, 0.58, 0.0)
	lab.outline_size = 22
	lab.outline_modulate = Color(0.05, 0.05, 0.08, 0.0)
	lab.no_depth_test = false
	lab.fixed_size = false
	lab.render_priority = 13
	lab.outline_render_priority = 12
	add_child(lab)
	var from := Vector3(at.x + to.x * 3.0, 6.2, at.y + to.y * 3.0)
	lab.position = from
	var tw := lab.create_tween()
	tw.tween_property(lab, "position", from + Vector3(to.x * 15.0, 3.6, to.y * 15.0), 5.2)
	tw.parallel().tween_property(lab, "modulate:a", 0.92, 0.9)
	tw.parallel().tween_property(lab, "outline_modulate:a", 0.55, 0.9)
	tw.parallel().tween_property(lab, "modulate:a", 0.0, 1.5).set_delay(3.6)
	tw.parallel().tween_property(lab, "outline_modulate:a", 0.0, 1.5).set_delay(3.6)
	tw.tween_callback(lab.queue_free)


## 싸움이 끝난 자리에 붉은 꽃잎이 진다 — 우미인초(虞美人草) 이야기에서
func petals(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 90
	p.lifetime = 7.0
	p.preprocess = 0.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(9.0, 0.6, 9.0)
	p.direction = Vector3(0.4, -1.0, 0.2)
	p.spread = 25.0
	p.gravity = Vector3(0.12, -0.16, 0.05)
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.1
	p.angular_velocity_min = -160.0
	p.angular_velocity_max = 160.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.5
	var q := QuadMesh.new()
	q.size = Vector2(0.11, 0.075)
	p.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.72, 0.07, 0.09)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	p.material_override = m
	p.position = at + Vector3(0, 7.5, 0)
	add_child(p)
	p.emitting = true
