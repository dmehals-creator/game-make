extends Node3D
## 해하(垓下)의 싸움터에만 있는 것: 북쪽 벼랑 위 항우의 영채, 우리 양옆과 뒤에 늘어선 한과 제후의 군사(그림만 있고 셈은 하지 않는다),
## 그날 밤 사방을 두른 모닥불과 노랫말.
## 『사기』 「고조본기」: "孔將軍居左，費將軍居右，皇帝在後" · 「항우본기」: "項王軍壁垓下，兵少食盡，漢軍及諸侯兵圍之數重。夜聞漢軍四面皆楚歌"

const Battlefield = preload("res://src/battle/battlefield.gd")
const Mannequin = preload("res://src/render/mannequin.gd")
const Crowd = preload("res://src/battle/crowd.gd")

const EDGE := -96.0                # 벼랑의 앞자락
const HIGH := 7.5                  # 벼랑의 높이
const GATE_X := 0.0                # 영채의 문과 거기로 오르는 비탈
const TENT := Vector3(-9.0, 0.0, -124.0)
const RING_X := 46.5               # 자루가 닫힌 뒤 두 날개가 서는 줄
const RING_Z := -49.0
const FOOT := 48                   # 보병 한 무리(12 × 4)
const HORSE := 24                  # 기병 한 무리(8 × 3)
const RUN := 5.4                   # 날개가 덮어 오는 데 걸리는 초(진짜 시간)
const LIES := 4.0                  # 병사 동작표의 쓰러진 자세
## 무리: [말탄 무리인가, 처음 자리, 닫힌 뒤의 자리, 닫힌 뒤 보는 쪽, 늦게 떠나는 초, 누구의 군사인가("" = 한)]. 왼쪽 것만 적고 오른쪽은 뒤집는다
const WING := [
	[false, Vector2(-63.0, -10.0), Vector2(-RING_X, -8.0), Vector2(1, 0), 0.0, ""],
	[false, Vector2(-63.0, 8.0), Vector2(-RING_X, 9.0), Vector2(1, 0), 0.25, ""],
	[false, Vector2(-79.0, -2.0), Vector2(-RING_X, -25.0), Vector2(1, 0), 0.1, "guest"],
	[true, Vector2(-66.0, -27.0), Vector2(-RING_X + 5.0, -42.0), Vector2(0.7, 0.7), 0.0, ""],
	[true, Vector2(-82.0, -24.0), Vector2(-27.0, RING_Z), Vector2(0, 1), 0.0, "guest"],
	[true, Vector2(-86.0, -12.0), Vector2(-10.0, RING_Z - 1.0), Vector2(0, 1), 0.15, ""],
]
## 한왕의 본진: 우리 뒤에 서서 끝까지 움직이지 않는다
const REAR := [Vector2(-34.0, 31.0), Vector2(-12.0, 33.5), Vector2(12.0, 33.5), Vector2(34.0, 31.0)]

var field = null
var fx = null
var closed := -1.0                 # 날개가 떠난 뒤 흐른 때
var _mm := []                      # [보병 하나, 보병 둘, 기병] × 색
var _pal := {}                     # 색 이름 → 그 색의 MultiMesh 셋
var _p0 := PackedVector2Array()
var _p1 := PackedVector2Array()
var _y0 := PackedFloat32Array()
var _y1 := PackedFloat32Array()
var _late := PackedFloat32Array()
var _r := PackedFloat32Array()
var _down := PackedFloat32Array()  # 항우의 극에 쓰러진 때(음수면 서 있다)
var _slot := []                    # [MultiMesh, 번호]
var _horse := PackedByteArray()
var _flags := []                   # [{cloth, poles, c0, p0, from, to, late}]
var _sea: ShaderMaterial = null
var _sea_mi: MultiMeshInstance3D = null
var _camp_fires: Array = []
var _lamp: OmniLight3D = null
var _glow: MeshInstance3D = null
var _night := -1.0
var _lines := 0


## 벼랑의 높이. 문 앞은 비탈길이다
static func lift(x: float, z: float) -> float:
	var edge := EDGE + 3.0 * sin(x * 0.045) + 1.5 * sin(x * 0.13 + 2.0)
	var cliff := smoothstep(0.0, 4.6, edge - z)
	var road := 1.0 - smoothstep(4.2, 9.0, absf(x - GATE_X))
	var ramp := smoothstep(0.0, 1.0, clampf((EDGE + 11.0 - z) / 20.0, 0.0, 1.0))
	return HIGH * lerpf(cliff, ramp, road) + 0.35 * sin(x * 0.21 + z * 0.17) * cliff


func build(f) -> void:
	field = f
	# 섣달: 서리가 얇게 덮였다
	f.set_ground("snow", 0.42)
	f.set_grass(1.2, 0.5)
	_bluff()
	_camp()


## 벼랑과 그 위의 평평한 땅
func _bluff() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var zs := []
	var z := EDGE + 12.0
	while z > EDGE - 16.0:
		zs.append(z)
		z -= 1.0
	for q in [-22.0, -32.0, -48.0, -70.0, -96.0]:
		zs.append(EDGE + q)
	var xs := []
	var x := -190.0
	while x < 190.1:
		xs.append(x)
		x += 1.6 if absf(x) < 60.0 else 5.0
	for i in xs.size():
		for j in zs.size():
			var h := lift(xs[i], zs[j])
			if j == zs.size() - 1 or i == 0 or i == xs.size() - 1:
				h = -1.0
			st.set_uv(Vector2(xs[i], zs[j]) * 0.1)
			st.add_vertex(Vector3(xs[i], h - (0.05 if h < 0.02 else 0.0), zs[j]))
	var n := zs.size()
	for i in xs.size() - 1:
		for j in n - 1:
			var a := i * n + j
			for q in [a, a + n, a + 1, a + 1, a + n, a + n + 1]:
				st.add_index(q)
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = field.ground_material()
	add_child(mi)


## 항우의 영채: 목책과 문, 군막, 푸른 깃발, 큰 장막
func _camp() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 202
	var wood: Material = field.toon(Color("#5f4832"))
	# 목책: 벼랑 가장자리를 따라. 문 자리는 비운다
	var cm := CylinderMesh.new()
	cm.top_radius = 0.03
	cm.bottom_radius = 0.17
	cm.height = 3.1
	cm.radial_segments = 5
	var trs := []
	var x := -84.0
	while x < 84.0:
		if absf(x - GATE_X) > 4.6:
			var z := EDGE - 6.4 + 3.0 * sin(x * 0.045) + 1.5 * sin(x * 0.13 + 2.0)
			var b := Basis(Vector3(1, 0, 0), rng.randf_range(-0.10, 0.06)) * Basis(Vector3(0, 0, 1), rng.randf_range(-0.07, 0.07))
			trs.append(Transform3D(b.scaled(Vector3(1.0, rng.randf_range(0.86, 1.14), 1.0)), Vector3(x, lift(x, z) + 1.3, z)))
		x += rng.randf_range(0.42, 0.56)
	_many(cm, trs, wood)
	# 문: 높은 기둥 둘과 가로대, 그 위의 망루 둘
	for s in [-1.0, 1.0]:
		var gx: float = GATE_X + s * 4.4
		var gz := EDGE - 7.0
		_box(Vector3(gx, HIGH + 2.8, gz), Vector3(0.5, 6.4, 0.5), wood)
		_tower(Vector3(GATE_X + s * 17.0, lift(GATE_X + s * 17.0, EDGE - 11.0), EDGE - 11.0), wood)
	_box(Vector3(GATE_X, HIGH + 5.6, EDGE - 7.0), Vector3(10.2, 0.5, 0.5), wood)
	# 군막
	var tm := CylinderMesh.new()
	tm.top_radius = 0.08
	tm.bottom_radius = 2.4
	tm.height = 3.0
	tm.radial_segments = 8
	var tents := []
	for i in 64:
		var p := Vector2(rng.randf_range(-78.0, 78.0), rng.randf_range(EDGE - 58.0, EDGE - 17.0))
		if p.distance_to(Vector2(TENT.x, TENT.z)) < 13.0 or absf(p.x - GATE_X) < 6.5:
			continue
		tents.append(Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.8, 1.3)), Vector3(p.x, lift(p.x, p.y) + 1.4, p.y)))
	_many(tm, tents, field.toon(Color("#9b9179")))
	# 푸른 깃발(지도의 색으로 바뀐다)
	var pts := []
	for i in 34:
		var fx0 := -80.0 + i * 160.0 / 33.0
		if absf(fx0 - GATE_X) > 5.0:
			var fz := EDGE - 9.0 + 3.0 * sin(fx0 * 0.045)
			pts.append(Vector3(fx0, lift(fx0, fz), fz))
	for q in [Vector2(-3.0, -5.0), Vector2(3.5, -4.0), Vector2(-7.0, 3.0), Vector2(6.5, 4.0)]:
		pts.append(Vector3(TENT.x + q.x, HIGH, TENT.z + q.y))
	field.zhao_flags = field.make_flags(pts, Game.CHU, 6.2)
	_big_tent()


func _many(mesh: Mesh, list: Array, mat: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	add_child(mi)
	return mm


func _box(at: Vector3, size: Vector3, mat: Material, to: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = at
	(to if to != null else self).add_child(mi)
	return mi


func _tower(at: Vector3, wood: Material) -> void:
	for q in [Vector2(-1.1, -1.1), Vector2(1.1, -1.1), Vector2(-1.1, 1.1), Vector2(1.1, 1.1)]:
		var leg := _box(at + Vector3(q.x, 3.0, q.y), Vector3(0.24, 6.4, 0.24), wood)
		leg.rotation = Vector3(-q.y * 0.05, 0.0, q.x * 0.05)
	_box(at + Vector3(0, 5.2, 0), Vector3(3.0, 0.2, 3.0), wood)
	for q in [[Vector3(0, 5.8, 1.4), Vector3(3.0, 1.0, 0.14)], [Vector3(0, 5.8, -1.4), Vector3(3.0, 1.0, 0.14)], [Vector3(1.4, 5.8, 0), Vector3(0.14, 1.0, 3.0)], [Vector3(-1.4, 5.8, 0), Vector3(0.14, 1.0, 3.0)]]:
		_box(at + q[0], q[1], wood)
	var roof := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.1
	cm.bottom_radius = 2.7
	cm.height = 1.4
	cm.radial_segments = 4
	roof.mesh = cm
	roof.material_override = field.toon(Color("#4b4a40"))
	roof.rotation.y = PI * 0.25
	roof.position = at + Vector3(0, 8.0, 0)
	add_child(roof)


## 항우의 큰 장막. 밤이 되면 안에 불이 켜진다
func _big_tent() -> void:
	var t := Node3D.new()
	add_child(t)
	t.position = Vector3(TENT.x, HIGH, TENT.z)
	t.rotation.y = 0.16
	var cloth: Material = field.toon(Color("#2b5a50"))
	var gold: Material = field.toon(Color("#b08a3c"))
	_box(Vector3(0, 1.9, 0), Vector3(9.0, 3.8, 6.0), cloth, t)
	var roof := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.3
	cm.bottom_radius = 7.2
	cm.height = 3.4
	cm.radial_segments = 4
	roof.mesh = cm
	roof.material_override = field.toon(Color("#234b43"))
	roof.rotation.y = PI * 0.25
	roof.scale = Vector3(1.0, 1.0, 0.8)
	roof.position = Vector3(0, 5.4, 0)
	t.add_child(roof)
	var knob := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.34
	sp.height = 0.68
	knob.mesh = sp
	knob.material_override = gold
	knob.position = Vector3(0, 7.3, 0)
	t.add_child(knob)
	for sx in [-1.7, 1.7]:
		_box(Vector3(sx, 2.0, 3.1), Vector3(0.2, 4.0, 0.2), gold, t)
	_glow = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(3.0, 3.3)
	_glow.mesh = q
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color(0.98, 0.70, 0.34)
	_glow.material_override = gm
	_glow.position = Vector3(0, 1.7, 3.04)
	_glow.visible = false
	t.add_child(_glow)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.70, 0.38)
	_lamp.light_energy = 0.0
	_lamp.omni_range = 16.0
	_lamp.position = Vector3(0, 2.4, 6.0)
	t.add_child(_lamp)


func light(f) -> void:
	fx = f


# ---------- 늘어선 군사 ----------
## 두 날개와 한왕의 본진. guests = 온 제후(없으면 그 자리가 빈다), colors = 제후마다의 옷과 깃발 빛
func host(crowd, guests: Array, colors: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 30
	# 왼쪽은 영포, 오른쪽은 팽월
	var who := [String("yingbu") if "yingbu" in guests else "", String("pengyue") if "pengyue" in guests else ""]
	var count := {}
	var all := []
	for side in 2:
		var sg := -1.0 if side == 0 else 1.0
		for w in WING:
			if w[5] == "guest" and who[side] == "":
				continue
			var from: Vector2 = w[1]
			var to: Vector2 = w[2]
			var see: Vector2 = w[3]
			all.append({"horse": w[0], "from": Vector2(from.x * -sg, from.y), "to": Vector2(to.x * -sg, to.y), "see": Vector2(see.x * -sg, see.y),
				"see0": Vector2(-sg * 0.9, -0.45), "late": float(w[4]) + side * 0.12, "who": who[side] if w[5] == "guest" else ""})
	for at in REAR:
		all.append({"horse": false, "from": at, "to": at, "see": Vector2(0, -1), "see0": Vector2(0, -1), "late": 0.0, "who": ""})
	for b in all:
		var n: int = HORSE if b.horse else FOOT
		var cols := 8 if b.horse else 12
		var gap: float = 2.5 if b.horse else 1.45
		var back: float = 3.4 if b.horse else 1.6
		if not _pal.has(b.who):
			_pal[b.who] = _set_of(crowd, colors.get(b.who, null))
			count[b.who] = [0, 0, 0]
		for i in n:
			var c := (i % cols - (cols - 1) * 0.5) * gap
			var r := -(i / cols) * back
			var jit := Vector2(rng.randf_range(-0.22, 0.22), rng.randf_range(-0.22, 0.22))
			var k: int = 2 if b.horse else i / cols % 2
			_p0.append(b.from + _turn(Vector2(c, r), b.see0) + jit)
			_p1.append(b.to + _turn(Vector2(c, r), b.see) + jit)
			_y0.append(Crowd.yaw_of(b.see0) + rng.randf_range(-0.08, 0.08))
			_y1.append(Crowd.yaw_of(b.see) + rng.randf_range(-0.10, 0.10))
			_late.append(b.late + rng.randf_range(0.0, 0.4))
			_r.append(rng.randf())
			_down.append(-1.0)
			_horse.append(1 if b.horse else 0)
			_slot.append([_pal[b.who][k], count[b.who][k]])
			count[b.who][k] += 1
		var col: Color = colors.get(b.who, Game.ours)
		var pts := []
		for q in ([-6.0, 0.0, 6.0] if not b.horse else [-5.0, 5.0]):
			pts.append(_turn(Vector2(q, 1.7), b.see0))
		_banner(b, pts, col)
	for w in _pal:
		for k in 3:
			(_pal[w][k] as MultiMesh).instance_count = count[w][k]
	for j in _p0.size():
		_put(j, _p0[j], _y0[j], 0.0, 0.0)


static func _turn(v: Vector2, see: Vector2) -> Vector2:
	return Crowd._rot(v, Crowd.yaw_of(see))


## 한 색의 병사들: 보병 두 가지와 기병. 멀리서만 보이므로 성긴 모델을 쓴다
func _set_of(crowd, col) -> Array:
	var out := []
	for k in [0, 1, Mannequin.K_CAV]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = crowd.mm_nodes[k][1].multimesh.mesh
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var mat: ShaderMaterial = crowd.mm_nodes[k][1].material_override
		if col != null:
			mat = mat.duplicate()
			mat.set_shader_parameter("han_col", col)
		mi.material_override = mat
		mi.custom_aabb = AABB(Vector3(-130, -3, -80), Vector3(260, 14, 150))
		add_child(mi)
		out.append(mm)
	return out


## 무리의 깃발. 날개가 움직이면 함께 간다
func _banner(b: Dictionary, pts: Array, col: Color) -> void:
	var at := []
	for q in pts:
		at.append(Vector3(b.from.x + q.x, 0.0, b.from.y + q.y))
	var before: int = field.get_child_count()
	var cloth: MultiMeshInstance3D = field.make_flags(at, col, 5.4, Battlefield.Banner.OURS)
	var poles: MultiMesh = (field.get_child(before) as MultiMeshInstance3D).multimesh
	var c0 := []
	var p0 := []
	for i in at.size():
		c0.append(cloth.multimesh.get_instance_transform(i))
		p0.append(poles.get_instance_transform(i))
	# 떠나간 뒤에도 보이게(움직이는 깃발은 테두리 상자를 넓게 잡는다)
	cloth.custom_aabb = AABB(Vector3(-130, -3, -80), Vector3(260, 24, 150))
	(field.get_child(before) as MultiMeshInstance3D).custom_aabb = cloth.custom_aabb
	_flags.append({"cloth": cloth.multimesh, "poles": poles, "c0": c0, "p0": p0, "go": b.to - b.from, "late": b.late + 0.2, "moves": b.to != b.from})


func _put(j: int, p: Vector2, yaw: float, anim: float, at: float) -> void:
	var mm: MultiMesh = _slot[j][0]
	mm.set_instance_transform(_slot[j][1], Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, Battlefield.ground_at(p.x, p.y), p.y)))
	mm.set_instance_custom_data(_slot[j][1], Color(anim, at, _r[j], 0.0))


## 날개를 놓는다: 양옆의 군사가 달려와 자루의 입을 묶는다
func release() -> void:
	if closed < 0.0:
		closed = 0.0


## 볼거리는 시간이 느려도 제 빠르기로 흐르게 진짜 시간을 받는다
func close_step(rdt: float) -> void:
	if closed < 0.0 or closed > RUN + 1.6:
		return
	closed += rdt
	for j in _p0.size():
		if _p0[j] == _p1[j]:
			continue
		var t := clampf((closed - _late[j]) / (RUN - 0.7), 0.0, 1.0)
		if t <= 0.0:
			continue
		var way := _p1[j] - _p0[j]
		# 처음과 끝은 천천히
		var k := t * t * (3.0 - 2.0 * t) * 0.5 + t * 0.5
		var p := _p0[j] + way * k
		if t >= 1.0:
			_put(j, _p1[j], _y1[j], 0.0, 0.0)
			continue
		var yaw := lerp_angle(lerp_angle(_y0[j], Crowd.yaw_of(way), clampf(t * 7.0, 0.0, 1.0)), _y1[j], smoothstep(0.86, 1.0, t))
		_put(j, p, yaw, 1.0 if _horse[j] == 1 else 5.0, fmod(closed * (1.5 if _horse[j] == 1 else 1.7) + _r[j], 1.0))
	for q in _flags:
		if not q.moves:
			continue
		var t := clampf((closed - float(q.late)) / (RUN - 0.7), 0.0, 1.0)
		var k := t * t * (3.0 - 2.0 * t) * 0.5 + t * 0.5
		var go := Vector3(q.go.x, 0.0, q.go.y) * k
		for i in q.c0.size():
			(q.cloth as MultiMesh).set_instance_transform(i, Transform3D(Basis(), go) * (q.c0[i] as Transform3D))
			(q.poles as MultiMesh).set_instance_transform(i, Transform3D(Basis(), go) * (q.p0[i] as Transform3D))


## 볼거리를 건너뛰거나 시험할 때: 바로 닫힌 모습
func shut_now() -> void:
	closed = RUN + 0.9
	close_step(0.8)


## 항우가 길을 뚫는 자리의 군사가 쓰러진다. 돌려줌: 이번에 쓰러진 수
func hew(at: Vector2, r: float, most: int) -> int:
	var n := 0
	for j in _p1.size():
		if n >= most:
			break
		if _down[j] < 0.0 and _p1[j].distance_to(at) < r:
			_down[j] = 0.0
			n += 1
	return n


## 노려볼 만한 자리: 닫힌 줄에서 p에 가장 가까운 군사
func nearest(p: Vector2) -> Vector2:
	var best := Vector2.INF
	var bd := 1e9
	for j in _p1.size():
		if _down[j] < 0.0:
			var d := _p1[j].distance_to(p)
			if d < bd:
				bd = d
				best = _p1[j]
	return best


func _process(delta: float) -> void:
	for j in _down.size():
		if _down[j] >= 0.0 and _down[j] < 1.0:
			_down[j] = minf(1.0, _down[j] + delta * 1.5)
			_put(j, _p1[j], _y1[j], LIES, _down[j])
	if _night >= 0.0:
		_night += delta
		if _sea != null:
			_sea.set_shader_parameter("dim", 1.0 - smoothstep(0.0, 1.6, _night))


func bare(p: Vector2) -> bool:
	return p.y < EDGE + 13.0 or absf(p.x) < 30.0 and p.y > -30.0          # 가운데가 물러나며 싸우는 자리에는 갈대가 없다


# ---------- 그날 밤 ----------
## 해가 지고, 에워싼 군사의 모닥불이 사방에 켜진다
func night() -> void:
	if _night >= 0.0:
		return
	_night = 0.0
	field.set_ground("snow", 0.42)
	field.set_grass(1.0, 0.5)
	_glow.visible = true
	_lamp.light_energy = 2.6
	_fire_sea()
	if fx != null:
		for q in [Vector2(-22, -112), Vector2(14, -116), Vector2(38, -110), Vector2(-46, -118), Vector2(4, -138)]:
			fx.fire(Vector3(q.x, lift(q.x, q.y) + 0.2, q.y), 0.75, 900.0, 0.7)


## 둘레의 불: 벼랑 너머까지 여러 겹. 가운데(영채)는 비어 어둡다
func _fire_sea() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2021
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	mm.mesh = q
	var pts := []
	var c := Vector2(0.0, -124.0)
	for ring in 9:
		var r := 78.0 + ring * 20.0
		var n := 40 + ring * 17
		for i in n:
			var a := TAU * (i + rng.randf_range(-0.36, 0.36)) / n
			var p := c + Vector2(cos(a), sin(a) * 0.80) * (r + rng.randf_range(-8.0, 8.0))
			if p.y > -40.0 and absf(p.x) < 46.0:
				continue                # 싸움터였던 자리
			var h := lift(p.x, p.y) if p.y < EDGE + 14.0 and p.y > EDGE - 90.0 and absf(p.x) < 186.0 else 0.0
			# 먼 뒤쪽은 산자락을 따라 조금씩 높아진다
			h += maxf(0.0, -p.y - 190.0) * 0.16
			pts.append(Vector3(p.x, h, p.y))
	mm.instance_count = pts.size()
	for i in pts.size():
		mm.set_instance_transform(i, Transform3D(Basis(), pts[i]))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	_sea = ShaderMaterial.new()
	_sea.shader = Shader.new()
	_sea.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float dim = 1.0;
varying vec4 r;
void vertex() {
	r = INSTANCE_CUSTOM;
	vec3 at = MODEL_MATRIX[3].xyz;
	vec4 v = VIEW_MATRIX * vec4(at + vec3(0.0, 0.9, 0.0), 1.0);
	float d = -v.z;
	float s = (1.4 + 1.0 * r.x) + d * 0.011;
	v.xy += VERTEX.xy * s * vec2(1.0, 1.25);
	POSITION = PROJECTION_MATRIX * v;
}
void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float fl = 0.78 + 0.22 * sin(TIME * (6.0 + 5.0 * r.y) + r.z * 40.0) * sin(TIME * 3.7 + r.w * 20.0);
	float core = 1.0 - smoothstep(0.16, 0.30, length(c * vec2(1.35, 1.0) + vec2(0.05 * sin(TIME * 9.0 + r.x * 30.0) * (1.0 - UV.y), 0.12)));
	float glow = pow(max(0.0, 1.0 - length(c)), 2.2) * 0.62 * fl;
	// 멀리서부터 하나둘 켜진다
	float on = smoothstep(dim - 0.12, dim + 0.12, 1.0 - r.w * 0.86);
	ALBEDO = mix(vec3(0.86, 0.33, 0.08), vec3(1.0, 0.80, 0.42), core);
	ALPHA = clamp(core * 0.95 + glow, 0.0, 1.0) * on * (1.0 - step(0.999, dim));
}
"""
	_sea.render_priority = 10
	_sea.set_shader_parameter("dim", 1.0)
	_sea_mi = MultiMeshInstance3D.new()
	_sea_mi.multimesh = mm
	_sea_mi.material_override = _sea
	_sea_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sea_mi.custom_aabb = AABB(Vector3(-320, -5, -360), Vector3(640, 80, 440))
	add_child(_sea_mi)


## 노랫말 한 줄이 어둠 속에서 떠올라 영채 쪽으로 흘러간다
func sing(text: String, at: Vector3) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = Game.font_brush
	l.font_size = 120
	l.pixel_size = 0.026 if at.z > -130.0 else 0.038          # 먼 산 쪽의 노랫말도 읽히게
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.shaded = false
	l.no_depth_test = true
	l.render_priority = 12
	l.outline_render_priority = 11
	l.outline_size = 0
	l.modulate = Color(0.97, 0.90, 0.74, 0.0)
	l.position = at
	add_child(l)
	_lines += 1
	var to := at.lerp(Vector3(TENT.x, HIGH + 6.0, TENT.z), 0.32) + Vector3(0, 3.0, 0)
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position", to, 5.6)
	tw.tween_property(l, "modulate:a", 0.92, 1.1)
	tw.tween_property(l, "modulate:a", 0.0, 1.8).set_delay(3.6)
	tw.chain().tween_callback(l.queue_free)
