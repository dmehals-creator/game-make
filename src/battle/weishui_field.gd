extends Node3D
## 유수(濰水) 가의 전장에만 있는 것: 상류를 막은 모래주머니 둑과 밤새 모래를 나르는 군사들, 강 건너에 끝없이 늘어선 용저의 군사.
## 『사기』 「회음후열전」: "韓信乃夜令人為萬餘囊，滿盛沙，壅水上流" · "信使人決壅囊，水大至。龍且軍大半不得渡 … 龍且水東軍散走"
## 강은 북으로 흐르고 우리는 서쪽에서 동쪽을 본다: 화면 오른쪽(+x)이 상류, 해는 적의 등 뒤에서 뜬다.

const Battlefield = preload("res://src/battle/battlefield.gd")

const DAM_X := 118.0               # 둑이 있는 곳(싸움터에서는 안개에 가려 보이지 않는다)
const WIDE := 10.4                 # 둑 너비의 반
const TOP := 1.55                  # 둑의 높이
const ROW := 0.33                  # 주머니 한 켜의 높이
const LOAD_N := 15                 # 모래를 메고 가는 사람과 빈손으로 돌아가는 사람
const HOST := [[-52.0, -80.0], [-26.0, -84.0], [0.0, -80.0], [26.0, -84.0], [52.0, -80.0], [-39.0, -100.0], [-13.0, -102.0], [13.0, -102.0], [39.0, -100.0]]

var field = null
var _bags: MultiMesh
var _home: Array[Transform3D] = []
var _pos := PackedVector3Array()
var _vel := PackedVector3Array()
var _rot: Array[Basis] = []
var _spin := PackedVector3Array()
var _wait := PackedFloat32Array()  # 터진 뒤 이 주머니가 풀리기까지
var _bt := -1.0                    # 터진 뒤 흐른 때
var _stakes: Array = []
var _men: Array = []               # 일꾼: MultiMesh 둘(두 병종)
var _loads: MultiMesh
var _night := false
var _wt := 0.0
var _p := PackedVector2Array()     # 강 건너의 군사
var _yaw := PackedFloat32Array()
var _r := PackedFloat32Array()
var _kind := PackedInt32Array()
var _slot := PackedInt32Array()
var _mms: Array = []
var _run := -1.0                   # 흩어져 달아나기 시작한 뒤의 때
var _flags: MultiMesh
var _poles: MultiMesh
var _flag_p: Array = []
var _fires: Array = []


func build(f) -> void:
	field = f
	f._build_han_camp()
	_dam()


## 앞 이야기의 밤: 둑가의 횃불과 강 건너 적진의 모닥불
func light(fx) -> void:
	var c := Battlefield.bed_z(DAM_X)
	# 둑 앞 마른 강바닥에 세운 두 자루가 모래주머니를 비춘다
	for q in [Vector3(DAM_X - 3.4, 1.0, c + 5.2), Vector3(DAM_X - 3.8, 1.0, c - 5.6), Vector3(DAM_X - 4.0, 1.7, c + 12.6), Vector3(DAM_X - 15.0, 1.7, c + 15.8)]:
		_torch(q)
		_fires.append(fx.fire(q, 0.16, 900.0, 1.5))
	for h in HOST:
		_fires.append(fx.fire(Vector3(h[0] + 8.5, 0.2, h[1] + 6.5), 0.8, 900.0, 0.6))


func _torch(at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = 0.07
	m.bottom_radius = 0.05
	m.height = 1.9
	m.radial_segments = 6
	mi.mesh = m
	mi.material_override = field.toon(Color("#4a382a"))
	mi.position = at - Vector3(0, 0.95, 0)
	add_child(mi)


# ---------- 둑 ----------
## 모래주머니: 가운데가 부른 자루
static func bag_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 7
	var seg := 10
	for r in rings + 1:
		var u := float(r) / rings
		var x := (u - 0.5) * 0.98
		var fat := pow(sin(PI * clampf(u, 0.03, 0.97)), 0.42)
		if r == 0 or r == rings:
			fat = 0.16                      # 묶은 주둥이
		for a in seg:
			var an := TAU * a / seg
			var y := sin(an)
			var z := cos(an)
			# 눌려서 위아래가 납작하다
			st.set_uv(Vector2(u, float(a) / seg))
			st.add_vertex(Vector3(x, signf(y) * pow(absf(y), 0.8) * 0.19 * fat, z * 0.30 * fat))
	for r in rings:
		for a in seg:
			var a2 := (a + 1) % seg
			for i in [r * seg + a, r * seg + a2, (r + 1) * seg + a, r * seg + a2, (r + 1) * seg + a2, (r + 1) * seg + a]:
				st.add_index(i)
	st.generate_normals()
	return st.commit()


func _dam() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 203
	var c := Battlefield.bed_z(DAM_X)
	var y := -Battlefield.BED_DEEP + ROW * 0.5
	var k := 0
	while y < TOP:
		var up := (y + Battlefield.BED_DEEP) / (TOP + Battlefield.BED_DEEP)
		var thick := 3 if up < 0.55 else 2
		for d in thick:
			var z := -WIDE + rng.randf_range(0.0, 0.5)
			while z < WIDE:
				var at := Vector3(DAM_X + (d - (thick - 1) * 0.5) * 0.72 + rng.randf_range(-0.06, 0.06), y + rng.randf_range(-0.03, 0.03), c + z)
				# 땅에 묻히는 것은 놓지 않는다. 맨 위는 군데군데 이가 빠졌다
				if at.y > Battlefield.ground_at(at.x, at.z) - 0.05 and not (y + ROW > TOP and rng.randf() < 0.35):
					var yaw := PI * 0.5 + rng.randf_range(-0.12, 0.12) if (k + d) % 2 == 0 else rng.randf_range(-0.2, 0.2)
					_home.append(Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3(0, 0, 1), rng.randf_range(-0.06, 0.06)), at))
				z += (0.94 if (k + d) % 2 == 0 else 0.62) + rng.randf_range(-0.02, 0.05)
		y += ROW
		k += 1
	# 양쪽 둑에 아직 쌓지 않은 주머니 더미
	for side in [1.0, -1.0]:
		for i in 46:
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * 1.9
			var h := (1.0 - r / 1.9) * 0.95
			_home.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3(0, 0, 1), rng.randf_range(-0.25, 0.25)),
				Vector3(DAM_X - 3.4 + cos(a) * r, 0.16 + h * rng.randf(), c + side * 14.2 + sin(a) * r * 0.7)))
	var cloth := _bag_mat()
	_bags = MultiMesh.new()
	_bags.transform_format = MultiMesh.TRANSFORM_3D
	_bags.use_colors = true
	_bags.mesh = bag_mesh()
	_bags.instance_count = _home.size()
	for i in _home.size():
		_bags.set_instance_transform(i, _home[i])
		_bags.set_instance_color(i, Color("#b59b6b").lerp(Color("#8d7650"), rng.randf()))
		_pos.append(_home[i].origin)
		_rot.append(_home[i].basis)
		var dz: float = _home[i].origin.z - c
		# 가운데부터 터지고, 바깥은 조금 늦게 쓸린다
		_wait.append(absf(dz) / 11.0 + rng.randf_range(0.0, 0.12) + maxf(0.0, 0.25 - 0.1 * _home[i].origin.y))
		_vel.append(Vector3(-rng.randf_range(6.0, 13.0), rng.randf_range(2.0, 6.5), dz * 0.25 + rng.randf_range(-2.2, 2.2)))
		_spin.append(Vector3(rng.randf_range(-5, 5), rng.randf_range(-4, 4), rng.randf_range(-7, 7)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _bags
	mi.material_override = cloth
	mi.custom_aabb = AABB(Vector3(DAM_X - 60, -3, c - 30), Vector3(80, 14, 60))
	add_child(mi)
	# 앞을 받치는 말뚝
	var wood: Material = field.toon(Color("#4a382a"))
	for i in 9:
		var z := -WIDE + 1.6 + i * (WIDE * 2.0 - 3.2) / 8.0
		var m := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.09
		cy.bottom_radius = 0.12
		cy.height = 3.5
		cy.radial_segments = 7
		m.mesh = cy
		m.material_override = wood
		m.position = Vector3(DAM_X - 1.45, 0.25, c + z)
		m.rotation = Vector3(0.0, 0.0, -0.30)
		add_child(m)
		_stakes.append({"n": m, "v": Vector3(-rng.randf_range(5.0, 9.0), rng.randf_range(3.0, 6.0), rng.randf_range(-2.0, 2.0)), "w": absf(z) / 11.0, "s": rng.randf_range(-4.0, 4.0)})


func _bag_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 1.0
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


## 둑이 터진다. 볼거리는 느린 시간 속에서 흐르므로 진짜 시간을 받는다
func burst() -> void:
	if _bt < 0.0:
		_bt = 0.0


func blow(rdt: float) -> void:
	if _bt < 0.0 or _bt > 7.0:
		return
	_bt += rdt
	for i in _pos.size():
		if _bt < _wait[i]:
			# 터지기 직전에 들썩인다
			if _bt > _wait[i] - 0.25:
				_bags.set_instance_transform(i, _home[i].translated(Vector3(-0.12, randf_range(0.0, 0.07), 0.0)))
			continue
		var p := _pos[i]
		if p.x < DAM_X - 58.0:
			continue
		var v := _vel[i]
		v.y -= 13.0 * rdt
		var g := Battlefield.ground_at(p.x, p.z) + 0.5
		p += v * rdt
		if p.y < g:
			# 물에 떠밀려 간다
			p.y = g
			v.y = absf(v.y) * 0.18
			v.x = lerpf(v.x, -12.0, minf(1.0, 3.0 * rdt))
			v.z *= 1.0 - minf(1.0, 2.0 * rdt)
		_pos[i] = p
		_vel[i] = v
		_rot[i] = Basis.from_euler(_spin[i] * rdt) * _rot[i]
		_bags.set_instance_transform(i, Transform3D(_rot[i].orthonormalized(), p))
	for s in _stakes:
		if _bt < float(s.w):
			continue
		var n: Node3D = s.n
		s.v.y -= 11.0 * rdt
		n.position += s.v * rdt
		n.rotation.z += float(s.s) * rdt
		if n.position.y < -0.6:
			n.position.y = -0.6
			s.v.y = 0.0


# ---------- 밤새 모래를 나르는 군사 ----------
## 둑 양쪽으로 두 줄: 모래를 메고 가는 줄과 빈손으로 돌아오는 줄
func crew(crowd) -> void:
	var n := [0, 0]
	for i in LOAD_N * 4:
		n[i % 2] += 1
	for k in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = crowd.mm_nodes[k][0].multimesh.mesh
		mm.instance_count = n[k]
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = crowd.mm_nodes[k][0].material_override
		mi.custom_aabb = AABB(Vector3(DAM_X - 60, -3, -70), Vector3(90, 12, 90))
		add_child(mi)
		_men.append(mi)
	_loads = MultiMesh.new()
	_loads.transform_format = MultiMesh.TRANSFORM_3D
	_loads.use_colors = true
	_loads.mesh = _bags.mesh
	_loads.instance_count = LOAD_N * 2
	for i in LOAD_N * 2:
		_loads.set_instance_color(i, Color("#b59b6b").lerp(Color("#8d7650"), fmod(i * 0.37, 1.0)))
	var li := MultiMeshInstance3D.new()
	li.multimesh = _loads
	li.material_override = _bag_mat()
	li.custom_aabb = AABB(Vector3(DAM_X - 60, -3, -70), Vector3(90, 12, 90))
	add_child(li)
	_men.append(li)
	_night = true
	_work(0.0)


## 날이 밝으면 일꾼들은 둑 뒤로 숨는다
func rest(fx) -> void:
	_night = false
	for m in _men:
		m.visible = false
	# 둑가의 횃불은 끄고, 적진의 모닥불은 몇만 남긴다
	for i in _fires.size():
		if i < 4 or i % 2 == 0:
			fx.douse(_fires[i], 0.6)
	_fires.clear()


func _work(delta: float) -> void:
	_wt += delta
	var c := Battlefield.bed_z(DAM_X)
	for side in 2:
		var sg := 1.0 if side == 0 else -1.0
		var from := Vector2(DAM_X - 27.0, c + sg * 20.0)
		var to := Vector2(DAM_X - 1.6, c + sg * 11.2)
		var way := (to - from).normalized()
		var off := Vector2(-way.y, way.x) * 1.7 * sg
		for i in LOAD_N * 2:
			var there: bool = i < LOAD_N
			var u := fmod(_wt * 0.052 + float(i % LOAD_N) / LOAD_N + 0.013 * float((i * 7) % 5), 1.0)
			var p := from.lerp(to, u) if there else to.lerp(from, u) + off
			var d := way if there else -way
			var yaw := atan2(d.x, d.y)
			var id := side * LOAD_N * 2 + i
			var r := fmod(id * 0.618, 1.0)
			var y := Battlefield.ground_at(p.x, p.y)
			var step := fmod(_wt * 1.02 + r, 1.0)
			# 짐을 멘 사람은 앞으로 숙인다
			var b := Basis(Vector3.UP, yaw) * Basis(Vector3(1, 0, 0), 0.16 if there else 0.02)
			var mm: MultiMesh = _men[id % 2].multimesh
			mm.set_instance_transform(id / 2, Transform3D(b, Vector3(p.x, y, p.y)))
			mm.set_instance_custom_data(id / 2, Color(5.0, step, r, 0.0))
			if there:
				var h := y + 1.50 + 0.035 * sin(step * TAU * 2.0)
				_loads.set_instance_transform(side * LOAD_N + i, Transform3D(Basis(Vector3.UP, yaw + 0.25), Vector3(p.x, h, p.y) + Vector3(d.x, 0, d.y) * 0.16))


func _process(delta: float) -> void:
	if _night:
		_work(delta)
	if _run >= 0.0 and _run < 12.0:
		_scatter(delta)


# ---------- 강 건너의 이십만 ----------
## 싸우지 않고 뒤에 늘어서 있는 군사. 용저가 쓰러지면 모두 흩어져 달아난다
func host(crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 200
	var n := [0, 0]
	for q in HOST:
		for row in 4:
			for i in 12:
				var kd := row % 2
				_p.append(Vector2(q[0] + (i - 5.5) * 1.55 + rng.randf_range(-0.2, 0.2), q[1] - row * 1.7 + rng.randf_range(-0.2, 0.2)))
				_yaw.append(rng.randf_range(-0.1, 0.1))
				_r.append(rng.randf())
				_kind.append(kd)
				_slot.append(n[kd])
				n[kd] += 1
	for k in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = crowd.mm_nodes[k][1].multimesh.mesh
		mm.instance_count = n[k]
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = crowd.mm_nodes[k][1].material_override
		mi.custom_aabb = AABB(Vector3(-100, -3, -190), Vector3(200, 14, 130))
		add_child(mi)
		_mms.append(mm)
	for j in _p.size():
		_put(j, _p[j], _yaw[j], 0.0, 0.0)
	var pts := []
	for q in HOST:
		for x in [-6.0, 0.0, 6.0]:
			pts.append(Vector3(q[0] + x, 0.0, q[1] + 1.8))
			_flag_p.append(Vector2(q[0] + x, q[1] + 1.8))
	var at: int = field.get_child_count()
	var cloth: MultiMeshInstance3D = field.make_flags(pts, Game.CHU, 5.4)
	_flags = cloth.multimesh
	_poles = (field.get_child(at) as MultiMeshInstance3D).multimesh


func _put(j: int, p: Vector2, yaw: float, anim: float, at: float) -> void:
	var mm: MultiMesh = _mms[_kind[j]]
	mm.set_instance_transform(_slot[j], Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, Battlefield.ground_at(p.x, p.y), p.y)))
	mm.set_instance_custom_data(_slot[j], Color(anim, at, _r[j], 1.0))


func scatter() -> void:
	if _run < 0.0:
		_run = 0.0


func _scatter(delta: float) -> void:
	_run += delta
	for j in _p.size():
		var r := _r[j]
		var t := _run - r * 1.6
		if t < 0.0:
			continue
		var dir := Vector2(0, -1).rotated((r - 0.5) * 1.9)
		var p := _p[j] + dir * 6.4 * t
		_put(j, p, lerp_angle(_yaw[j], atan2(dir.x, dir.y), clampf(t * 2.6, 0.0, 1.0)), 5.0, fmod(t * 1.9 + r, 1.0))
	# 깃발이 하나둘 쓰러진다
	for i in _flag_p.size():
		var f: Vector2 = _flag_p[i]
		var k := clampf((_run - 0.5 - fmod(i * 0.37, 1.0) * 2.0) / 0.9, 0.0, 1.0)
		if k <= 0.0:
			continue
		var fall := Transform3D(Basis(Vector3(1, 0, 0), -1.45 * k * k), Vector3(f.x, 0.0, f.y))
		_poles.set_instance_transform(i, fall * Transform3D(Basis(), Vector3(-f.x, 0.0, -f.y)) * _pole0(i))
		_flags.set_instance_transform(i, fall * Transform3D(Basis(), Vector3(-f.x, 0.0, -f.y)) * _flag0(i))


var _p0: Array = []
var _f0: Array = []

func _pole0(i: int) -> Transform3D:
	if _p0.is_empty():
		for j in _flag_p.size():
			_p0.append(_poles.get_instance_transform(j))
			_f0.append(_flags.get_instance_transform(j))
	return _p0[i]


func _flag0(i: int) -> Transform3D:
	_pole0(i)
	return _f0[i]


func bare(p: Vector2) -> bool:
	# 둑가의 풀은 밟혀 없어졌다
	var c := Battlefield.bed_z(DAM_X)
	return p.x > DAM_X - 30.0 and p.x < DAM_X + 8.0 and absf(p.y - c) < 24.0
