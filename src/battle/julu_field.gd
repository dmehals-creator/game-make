extends Node3D
## 거록의 전장에만 있는 것: 가라앉힌 배와 태운 움막(강가), 벽을 쌓은 군량길 용도(동쪽), 벽 위에서 구경하는 제후의 진(서쪽), 에워싸인 거록성(먼 북쪽).
## 『사기』 「항우본기」: "皆沉船，破釜甑，燒廬舍，持三日糧" · "諸將皆從壁上觀" · 「장이진여열전」: "築甬道屬河，餉王離"

## 용도: 서쪽 벽 x0, 동쪽 벽 x1, 북쪽 끝 z0(진의 목책), 남쪽 끝 z1(강 나루), 문이 열린 곳 gate(z)
const Banner = preload("res://src/render/banner.gd")
const ROAD := {"x0": 38.0, "x1": 45.0, "z0": -51.5, "z1": 16.0, "gate": Vector2(-24.5, -15.5)}
const WALL_H := 2.5
const CARTS := 7
const LORDS := [["#35506b", -46.0], ["#8a6a2e", -21.0], ["#6b6f72", 4.0]]      # 제나라 · 위나라 · 연나라의 깃발

var field = null
var carts: Array = []
var burnt := false
var _t := 0.0
var _watch: Array = []         # 구경하는 제후의 군사 [MultiMesh, [자리…]]
var _bow := -1.0
var _wall_mat: Material
var _by_gate: Array = []       # 문 옆의 벽(불타면 무너진다)


func build(f) -> void:
	field = f
	_wall_mat = f.toon(Color("#b59d79"))
	_boats()
	_huts()
	_road()
	_forts()
	_city()


# ---------- 강가 ----------
## 뱃머리와 고물이 뾰족한 나무배 한 척
func _hull(l: float, w: float, h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := []
	var bot := []
	for i in 9:
		var u := float(i) / 8.0 * 2.0 - 1.0
		var k := sqrt(maxf(0.0, 1.0 - pow(absf(u), 3.0)))
		var up := h * (0.75 + 0.5 * u * u)
		top.append([Vector3(u * l * 0.5, up, -w * 0.5 * k), Vector3(u * l * 0.5, up, w * 0.5 * k)])
		bot.append([Vector3(u * l * 0.44, 0.0, -w * 0.3 * k), Vector3(u * l * 0.44, 0.0, w * 0.3 * k)])
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
		for p in [a, b, c, a, c, d, a, c, b, a, d, c]:
			st.add_vertex(p)
	for i in 8:
		quad.call(top[i][0], top[i + 1][0], bot[i + 1][0], bot[i][0])
		quad.call(bot[i][1], bot[i + 1][1], top[i + 1][1], top[i][1])
		quad.call(bot[i][0], bot[i + 1][0], bot[i + 1][1], bot[i][1])
	st.generate_normals()
	return st.commit()


func _boats() -> void:
	var hull := _hull(9.0, 2.6, 1.3)
	var char_wood: Material = field.toon(Color("#2b211a"))
	var wood: Material = field.toon(Color("#5b4530"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 207
	for i in 7:
		var b := Node3D.new()
		add_child(b)
		var burning := i < 5
		var x: float = [-31.0, -17.0, -3.0, 11.0, 25.0, -44.0, 36.0][i]
		b.position = Vector3(x, [-0.35, -0.75, -0.2, -0.6, -0.4, -0.9, -0.8][i], 21.5 + rng.randf_range(-1.6, 1.8))
		b.rotation = Vector3(rng.randf_range(-0.28, 0.28), rng.randf_range(-0.6, 0.6), rng.randf_range(-0.2, 0.2))
		var mi := MeshInstance3D.new()
		mi.mesh = hull
		mi.material_override = char_wood if burning else wood
		b.add_child(mi)
		# 돛대(기울거나 부러짐)와 찢긴 돛
		var mast := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.07
		cm.bottom_radius = 0.12
		cm.height = 5.4 if i % 2 == 0 else 3.0
		cm.radial_segments = 6
		mast.mesh = cm
		mast.material_override = char_wood
		mast.position = Vector3(0.4, cm.height * 0.5 + 0.2, 0)
		mast.rotation.x = rng.randf_range(-0.12, 0.12)
		b.add_child(mast)
		if i % 2 == 0:
			var sail := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(1.7, 1.9)
			sail.mesh = q
			var sm: StandardMaterial3D = field.toon(Color("#8c7a5c") if not burning else Color("#4a3a2c"))
			sm.cull_mode = BaseMaterial3D.CULL_DISABLED
			sail.material_override = sm
			sail.position = Vector3(1.2, 3.6, 0.1)
			sail.rotation = Vector3(0.1, 0.3, rng.randf_range(-0.25, 0.1))
			b.add_child(sail)


## 태운 움막과 깬 솥
func _huts() -> void:
	var post_m: Material = field.toon(Color("#241c17"))
	var iron: Material = field.toon(Color("#2f2d2b"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for x in [-34.0, -24.0, 19.0, 29.0]:
		# 뼈대만 남은 움막
		for k in 5:
			var p := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.05
			cm.bottom_radius = 0.1
			cm.height = rng.randf_range(1.6, 3.0)
			cm.radial_segments = 5
			p.mesh = cm
			p.material_override = post_m
			var a := TAU * k / 5.0
			p.position = Vector3(x + cos(a) * 1.5, cm.height * 0.46, 15.6 + sin(a) * 1.2)
			p.rotation = Vector3(sin(a) * -0.28 + rng.randf_range(-0.1, 0.1), 0, cos(a) * 0.28)
			add_child(p)
	for k in 9:
		# 엎어지고 깨진 솥(세 발 솥)
		var pot := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.42
		sp.height = 0.42
		sp.is_hemisphere = true
		sp.radial_segments = 10
		sp.rings = 4
		pot.mesh = sp
		pot.material_override = iron
		var px := rng.randf_range(-14.0, 14.0)
		pot.position = Vector3(px, 0.05, 14.4 + rng.randf_range(-0.6, 1.4))
		pot.rotation = Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.7, 0.7))
		add_child(pot)


# ---------- 용도 ----------
func _wall_seg(x: float, za: float, zb: float) -> Node3D:
	var holder := Node3D.new()
	add_child(holder)
	holder.position = Vector3(x, 0, (za + zb) * 0.5)
	var l := absf(zb - za)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.1, WALL_H, l)
	m.mesh = bm
	m.material_override = _wall_mat
	m.position.y = WALL_H * 0.5
	holder.add_child(m)
	for k in 2:
		var band := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(1.14, 0.07, l)
		band.mesh = bb
		band.material_override = field.toon(Color("#98835f"))
		band.position.y = 0.8 + k * 0.85
		holder.add_child(band)
	return holder


func _road() -> void:
	var g: Vector2 = ROAD.gate
	for x in [ROAD.x0, ROAD.x1]:
		# 문 옆의 한 토막은 따로 세워 불탈 때 무너지게 한다
		_wall_seg(x, ROAD.z0, g.x - 9.0)
		_wall_seg(x, g.y + 9.0, ROAD.z1)
		if x == ROAD.x0:
			_by_gate.append(_wall_seg(x, g.x - 9.0, g.x))
			_by_gate.append(_wall_seg(x, g.y, g.y + 9.0))
		else:
			_wall_seg(x, g.x - 9.0, g.y + 9.0)
	# 문: 기둥 둘과 들보, 그 위 망보는 자리
	var wood: Material = field.toon(Color("#4d3a29"))
	for z in [g.x, g.y]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.6, 4.6, 0.6)
		post.mesh = pm
		post.material_override = wood
		post.position = Vector3(ROAD.x0, 2.3, z)
		add_child(post)
	var beam := MeshInstance3D.new()
	var b2 := BoxMesh.new()
	b2.size = Vector3(1.5, 0.45, g.y - g.x + 1.4)
	beam.mesh = b2
	beam.material_override = wood
	beam.position = Vector3(ROAD.x0, 4.6, (g.x + g.y) * 0.5)
	add_child(beam)
	# 벽 위의 작은 깃발
	var pts := []
	var z2: float = ROAD.z0 + 3.0
	while z2 < ROAD.z1:
		if z2 < g.x - 0.5 or z2 > g.y + 0.5:
			pts.append(Vector3(ROAD.x0, WALL_H - 0.4, z2))
		z2 += 7.5
	pts.append(Vector3(ROAD.x0, 4.5, g.x + 0.3))
	pts.append(Vector3(ROAD.x0, 4.5, g.y - 0.3))
	field.make_flags(pts, Color("#24211f"), 3.4)
	# 다져진 길바닥
	var fl := MeshInstance3D.new()
	var fm := PlaneMesh.new()
	fm.size = Vector2(ROAD.x1 - ROAD.x0, ROAD.z1 - ROAD.z0)
	fl.mesh = fm
	fl.material_override = field.toon(Color("#a08a68"))
	fl.position = Vector3((ROAD.x0 + ROAD.x1) * 0.5, 0.03, (ROAD.z0 + ROAD.z1) * 0.5)
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fl)
	for i in CARTS:
		var c := _cart()
		add_child(c)
		carts.append(c)
	_place_carts(0.0)


## 군량 수레: 바퀴 둘, 가마니 여섯, 미는 사람 둘
func _cart() -> Node3D:
	var c := Node3D.new()
	var wood: Material = field.toon(Color("#5a4632"))
	var sack: Material = field.toon(Color("#c9b48a"))
	var cloth: Material = field.toon(Color("#3a3531"))
	var skin: Material = field.toon(Color("#b98f6c"))
	var add := func(mesh: Mesh, m: Material, at: Vector3, rot := Vector3.ZERO) -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = m
		mi.position = at
		mi.rotation = rot
		c.add_child(mi)
	var bed := BoxMesh.new()
	bed.size = Vector3(1.5, 0.16, 2.6)
	add.call(bed, wood, Vector3(0, 0.95, 0))
	var wh := CylinderMesh.new()
	wh.top_radius = 0.72
	wh.bottom_radius = 0.72
	wh.height = 0.12
	wh.radial_segments = 14
	for sx in [-0.85, 0.85]:
		add.call(wh, wood, Vector3(sx, 0.72, 0.1), Vector3(0, 0, PI * 0.5))
	var sk := CapsuleMesh.new()
	sk.radius = 0.36
	sk.height = 1.15
	sk.radial_segments = 8
	sk.rings = 2
	for k in 6:
		add.call(sk, sack, Vector3(0.0, 1.3 + 0.52 * float(k / 3), -0.8 + 0.78 * (k % 3) + 0.2 * float(k / 3)), Vector3(0, 0, PI * 0.5))
	var body := CapsuleMesh.new()
	body.radius = 0.24
	body.height = 1.3
	body.radial_segments = 8
	body.rings = 2
	var head := SphereMesh.new()
	head.radius = 0.14
	head.height = 0.28
	head.radial_segments = 8
	head.rings = 4
	for sx in [-0.45, 0.45]:
		add.call(body, cloth, Vector3(sx, 0.85, 1.75), Vector3(-0.3, 0, 0))
		add.call(head, skin, Vector3(sx, 1.58, 1.5))
	return c


## 수레는 나루에서 진으로(북쪽으로) 줄지어 간다
func _place_carts(t: float) -> void:
	var l: float = ROAD.z1 - ROAD.z0 - 4.0
	for i in carts.size():
		var s := fposmod(t * 1.7 + float(i) * l / CARTS, l)
		var c: Node3D = carts[i]
		c.position = Vector3((ROAD.x0 + ROAD.x1) * 0.5 + sin(float(i) * 2.1) * 0.7, 0.02 + absf(sin(t * 6.0 + i)) * 0.03, ROAD.z1 - 2.0 - s)


func _process(delta: float) -> void:
	if not burnt:
		_t += delta
		_place_carts(_t)
	if _bow >= 0.0 and _bow < 1.0:
		_bow = minf(1.0, _bow + delta * 0.55)
		_pose_watch(smoothstep(0.0, 1.0, _bow))


## 군량길이 불탄다: 문 옆 벽이 무너지고, 불길이 수레를 타고 양쪽으로 번진다
func burn(fx) -> void:
	if burnt:
		return
	burnt = true
	var mid: float = (ROAD.gate.x + ROAD.gate.y) * 0.5
	var x: float = (ROAD.x0 + ROAD.x1) * 0.5
	for w in _by_gate:
		var tw := create_tween()
		tw.tween_property(w, "rotation:z", 0.75 * (1.0 if w == _by_gate[0] else 0.85), 0.9).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(w, "position:y", -0.9, 0.9)
	fx.dust(Vector3(ROAD.x0, 0.0, mid), 7.0, 40, 2.6)
	var zs := []
	var z: float = mid
	while z > float(ROAD.z0) + 3.0:
		zs.append(z)
		z -= 7.0
	z = mid + 7.0
	while z < float(ROAD.z1) - 2.0:
		zs.append(z)
		z += 7.0
	for q in zs:
		var wait: float = absf(float(q) - mid) / 30.0          # 화면이 느려져도 불은 제 빠르기로 번진다
		get_tree().create_timer(0.1 + wait, false, false, true).timeout.connect(func() -> void:
			if is_inside_tree():
				fx.fire(Vector3(x, 0.4, q), 2.8, 70.0)
				fx.dust(Vector3(x, 0.0, q), 3.0, 8, 1.6))
	var black: Material = field.toon(Color("#1d1916"))
	for c in carts:
		var wait2: float = absf(c.position.z - mid) / 30.0
		get_tree().create_timer(0.5 + wait2, false, false, true).timeout.connect(func() -> void:
			if is_inside_tree():
				for m in c.get_children():
					(m as MeshInstance3D).material_override = black
				c.rotation.z = randf_range(-0.35, 0.35))


## 적 진이 불탄다
func burn_camp(fx) -> void:
	var c: Vector3 = field.ZHAO_CAMP
	for k in 7:
		var a := TAU * k / 7.0 + 0.4
		var p := c + Vector3(cos(a) * 9.0, 0, sin(a) * 8.0)
		p.y = field.mound_height(p) + 1.0
		get_tree().create_timer(0.3 * k, false).timeout.connect(func() -> void:
			if is_inside_tree():
				fx.fire(p, 2.2, 60.0))


## 싸움이 시작될 때 이미 타고 있는 것: 강의 배와 움막
func light(fx) -> void:
	for q in [[-31.0, 1.2, 21.5], [-17.0, 0.5, 21.8], [-3.0, 1.3, 21.2], [11.0, 0.7, 21.8], [25.0, 0.9, 21.4]]:
		fx.fire(Vector3(q[0], q[1], q[2]), 1.5, 900.0)
	for x in [-34.0, -24.0, 19.0, 29.0]:
		fx.fire(Vector3(x, 0.5, 15.6), 1.0, 900.0)


# ---------- 제후의 진 ----------
## 흙벽 위에 나와 구경하는 군사들. 싸움이 끝나면 모두 무릎을 꿇는다
func _forts() -> void:
	var earth: Material = field.toon(Color("#a8956f"))
	for L in LORDS:
		var z: float = L[1]
		var col := Color(String(L[0]))
		var base := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(15.0, 4.2, 19.0)
		base.mesh = bm
		base.material_override = earth
		base.position = Vector3(-75.0, 2.1, z)
		add_child(base)
		for k in 3:
			field._tent(Vector3(-78.0, 4.2, z - 6.0 + k * 6.0), 2.0, 2.5, Color("#d3cab6"))
		# 앞쪽 목책
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var cm := CylinderMesh.new()
		cm.top_radius = 0.04
		cm.bottom_radius = 0.15
		cm.height = 2.0
		cm.radial_segments = 5
		mm.mesh = cm
		mm.instance_count = 34
		for i in 34:
			mm.set_instance_transform(i, Transform3D(Basis(), Vector3(-67.7, 4.4, z - 9.2 + i * 0.557)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = field.toon(Color("#5a4632"))
		add_child(mi)
		var pts := []
		for k in 7:
			pts.append(Vector3(-69.0 - (k % 2) * 1.5, 4.2, z - 8.4 + k * 2.8))
		field.make_flags(pts, col, 5.4, Banner.PLAIN)
		_watchers(z, col)
	_pose_watch(0.0)


func _watchers(z: float, col: Color) -> void:
	# 도포를 입고 창을 세운 군사(멀리서 보므로 간단하게): 몸 · 소매 · 머리 · 상투 · 창
	var st := SurfaceTool.new()
	var cone := func(r0: float, r1: float, h: float, at: Vector3, rot := Vector3.ZERO, shade := 1.0) -> void:
		var c := CylinderMesh.new()
		c.top_radius = r0
		c.bottom_radius = r1
		c.height = h
		c.radial_segments = 7
		c.rings = 1
		var a := c.get_mesh_arrays()
		var cols := PackedColorArray()
		cols.resize((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		cols.fill(Color(shade, shade, shade))
		a[Mesh.ARRAY_COLOR] = cols
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		st.append_from(am, 0, Transform3D(Basis.from_euler(rot), at))
	cone.call(0.17, 0.33, 0.85, Vector3(0, 0.43, 0), Vector3.ZERO, 0.82)      # 치마
	cone.call(0.23, 0.18, 0.55, Vector3(0, 1.1, 0))                           # 윗몸
	cone.call(0.07, 0.10, 0.62, Vector3(0.06, 1.08, 0.27), Vector3(0.22, 0, 0.12), 0.9)
	cone.call(0.07, 0.10, 0.62, Vector3(0.10, 1.10, -0.28), Vector3(-0.3, 0, 0.5), 0.9)
	cone.call(0.10, 0.09, 0.24, Vector3(0, 1.52, 0), Vector3.ZERO, 1.55)      # 얼굴
	cone.call(0.07, 0.125, 0.12, Vector3(0, 1.67, 0), Vector3.ZERO, 0.3)      # 두건
	cone.call(0.018, 0.022, 2.5, Vector3(0.24, 1.3, -0.33), Vector3.ZERO, 0.5)  # 창
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = st.commit()
	var pts := []
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(z) * 10.0) + 3
	for i in 44:
		pts.append(Vector3(-68.6 - float(i / 22) * 1.3 + rng.randf_range(-0.25, 0.25), 4.2, z - 8.8 + (i % 22) * 0.83 + rng.randf_range(-0.2, 0.2)))
	mm.instance_count = pts.size()
	for i in pts.size():
		mm.set_instance_color(i, col.lerp(Color("#4a443d"), rng.randf_range(0.1, 0.7)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m: StandardMaterial3D = field.toon(Color.WHITE)
	m.vertex_color_use_as_albedo = true
	mi.material_override = m
	add_child(mi)
	_watch.append([mm, pts])


func _pose_watch(k: float) -> void:
	for w in _watch:
		var mm: MultiMesh = w[0]
		for i in w[1].size():
			var p: Vector3 = w[1][i]
			var late := clampf(k * 1.5 - 0.5 * float((i * 7) % 22) / 22.0, 0.0, 1.0)
			# 무릎을 꿇고 앞으로 엎드린다
			var b := Basis(Vector3.BACK, -0.75 * late).scaled(Vector3(1.0, 1.0 - 0.42 * late, 1.0)).rotated(Vector3.UP, 0.35 * sin(float(i) * 2.4) * (1.0 - late))
			mm.set_instance_transform(i, Transform3D(b, p))


func bow() -> void:
	if _bow < 0.0:
		_bow = 0.0


# ---------- 거록성 ----------
## 공성전의 성벽을 그대로 지어 먼 북쪽으로 옮긴다
func _city() -> void:
	var n0: int = field.get_child_count()
	var keep = field.zhao_flags
	field._build_city_wall()
	for i in range(n0, field.get_child_count()):
		field.get_child(i).position.z -= 64.0
	field.zhao_flags = keep
