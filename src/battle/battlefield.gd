extends Node3D
## 정형의 전장: 땅, 강(면만수), 먼 산, 붉은 해, 조나라 진(흰 깃발), 한의 강가 진, 갈대, 바위, 빛
## 좌표: x 동(+)·서(-), z 남(+)·북(-). 강은 남쪽, 조의 진은 북동쪽 언덕.

const RIVER_Z := 22.0
const ZHAO_CAMP := Vector3(34.0, 0.0, -68.0)
const HAN_CAMP := Vector3(0.0, 0.0, 15.0)
const MOUND_R := Vector2(32.0, 26.0)
const MOUND_H := 3.2
const RING_R := 17.0

var zhao_flags: MultiMeshInstance3D
var han_flags: MultiMeshInstance3D
var env: Environment
var sun_light: DirectionalLight3D
var _flag_mesh: Mesh


func _ready() -> void:
	_build_environment()
	_build_ground()
	_build_river()
	_build_mountains()
	_build_zhao_camp()
	_build_han_camp()
	_build_reeds()
	_build_rocks()


# ---------- 빛과 하늘 ----------
func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Game.PAPER
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.93, 0.89, 0.81)
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.2
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Game.PAPER
	env.fog_density = 1.0
	env.fog_depth_begin = 45.0
	env.fog_depth_end = 300.0
	env.fog_depth_curve = 1.4
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun_light = DirectionalLight3D.new()
	sun_light.light_color = Color(1.0, 0.95, 0.88)
	sun_light.light_energy = 1.15
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun_light.directional_shadow_max_distance = 110.0
	sun_light.rotation_degrees = Vector3(-46.0, -38.0, 0.0)
	add_child(sun_light)
	# 붉은 해(낙관처럼)
	var sun := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(64, 64)
	sun.mesh = q
	var sm := ShaderMaterial.new()
	sm.shader = _sun_shader()
	sun.material_override = sm
	sun.position = Vector3(-160.0, 150.0, -420.0)
	sun.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sun)


func _sun_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform vec4 col : source_color = vec4(0.72, 0.16, 0.12, 1.0);
void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); }
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	if (d > 1.0) { discard; }
	float rim = smoothstep(0.86, 1.0, d);
	ALBEDO = mix(col.rgb, col.rgb * 0.75, rim);
}
"""
	return s


# ---------- 땅 ----------
func _build_ground() -> void:
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2400, 2400)
	pm.subdivide_width = 16
	pm.subdivide_depth = 16
	g.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = load("res://src/render/ground.gdshader")
	m.set_shader_parameter("river_z", RIVER_Z)
	g.material_override = m
	add_child(g)
	# 조나라 진 언덕
	var mound := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 1.0
	sp.height = 2.0
	sp.radial_segments = 48
	sp.rings = 16
	mound.mesh = sp
	mound.material_override = m
	mound.scale = Vector3(MOUND_R.x, MOUND_H, MOUND_R.y)
	mound.position = ZHAO_CAMP + Vector3(0, -0.02, 0)
	add_child(mound)


func mound_height(p: Vector3) -> float:
	return ground_at(p.x, p.z)


## 땅 높이(조나라 진 언덕만 솟아 있다). 군중·영웅·부장이 함께 쓴다.
static func ground_at(x: float, z: float) -> float:
	var dx := (x - ZHAO_CAMP.x) / MOUND_R.x
	var dz := (z - ZHAO_CAMP.z) / MOUND_R.y
	var k := 1.0 - dx * dx - dz * dz
	return MOUND_H * sqrt(k) if k > 0.0 else 0.0


## 목책은 벽: 밖에 있던 것은 밖에, 안에 있던 것은 안에 머문다
static func camp_wall(p: Vector2, prev: Vector2, pad: float) -> Vector2:
	var c := Vector2(ZHAO_CAMP.x, ZHAO_CAMP.z)
	var was_in := prev.distance_to(c) < RING_R
	var d := p - c
	var l := d.length()
	var n := d / l if l > 0.01 else Vector2(-0.7071, 0.7071)
	if was_in and l > RING_R - pad:
		return c + n * (RING_R - pad)
	if not was_in and l < RING_R + pad:
		return c + n * (RING_R + pad)
	return p


# ---------- 강 ----------
func _build_river() -> void:
	var r := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(520, 14)
	pm.subdivide_width = 120
	r.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = load("res://src/render/river.gdshader")
	r.material_override = m
	r.position = Vector3(0, 0.06, RIVER_Z)
	add_child(r)
	# 강 건너 둑
	var far_bank := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(520, 0.6, 30)
	far_bank.mesh = bm
	var gm := ShaderMaterial.new()
	gm.shader = load("res://src/render/ground.gdshader")
	gm.set_shader_parameter("river_z", RIVER_Z)
	far_bank.material_override = gm
	far_bank.position = Vector3(0, -0.2, RIVER_Z + 22.0)
	add_child(far_bank)


# ---------- 먼 산 ----------
## 전장을 빙 두른 산 고리 셋(가까울수록 짙다). 고리라서 어느 쪽을 보아도 끝이 보이지 않는다.
const MOUNTAIN_CENTER := Vector3(0.0, 0.0, -40.0)


func _build_mountains() -> void:
	var sh: Shader = load("res://src/render/mountain.gdshader")
	# [반지름, 높이, 씨앗, 산 높이(0~1), 옅기(0=짙음), 한 바퀴 산줄기 수]
	var rings := [
		[330.0, 175.0, 1.3, 0.8, 0.55, 18.0],
		[265.0, 110.0, 4.1, 0.72, 0.36, 22.0],
		[205.0, 70.0, 7.7, 0.66, 0.16, 28.0],
	]
	for R in rings:
		var mi := MeshInstance3D.new()
		mi.mesh = _ring_mesh(R[0], R[1], 160)
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("seed", R[2])
		m.set_shader_parameter("height", R[3])
		m.set_shader_parameter("fade", R[4])
		m.set_shader_parameter("freq", R[5])
		mi.material_override = m
		mi.position = MOUNTAIN_CENTER + Vector3(0, -2.0, 0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 50.0
		add_child(mi)


## 안쪽을 보는 원통 벽. UV.x는 한 바퀴 0→1, UV.y는 위 0 → 아래 1.
func _ring_mesh(radius: float, h: float, seg: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in seg + 1:
		var a := TAU * float(i) / float(seg)
		var d := Vector3(cos(a), 0.0, sin(a))
		verts.append(d * radius + Vector3(0, h, 0))
		verts.append(d * radius)
		uvs.append(Vector2(float(i) / float(seg), 0.0))
		uvs.append(Vector2(float(i) / float(seg), 1.0))
		norms.append(-d)
		norms.append(-d)
	for i in seg:
		var t0 := i * 2
		idx.append_array([t0, t0 + 2, t0 + 1, t0 + 1, t0 + 2, t0 + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


# ---------- 공통 ----------
func toon(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 1.0
	return m


func flag_mesh() -> Mesh:
	if _flag_mesh == null:
		var pm := PlaneMesh.new()
		pm.size = Vector2(1.7, 1.05)
		pm.subdivide_width = 10
		pm.subdivide_depth = 2
		pm.orientation = PlaneMesh.FACE_Z
		pm.center_offset = Vector3(0.85, 0, 0)
		_flag_mesh = pm
	return _flag_mesh


## 깃발 묶음(장대 + 천). 돌려줌: 천의 MultiMeshInstance3D
func make_flags(points: Array, color: Color, pole_h: float = 5.0) -> MultiMeshInstance3D:
	var poles := MultiMesh.new()
	poles.transform_format = MultiMesh.TRANSFORM_3D
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.07
	cm.height = pole_h
	cm.radial_segments = 6
	poles.mesh = cm
	poles.instance_count = points.size()
	var cloth := MultiMesh.new()
	cloth.transform_format = MultiMesh.TRANSFORM_3D
	cloth.use_colors = true
	cloth.use_custom_data = true
	cloth.mesh = flag_mesh()
	cloth.instance_count = points.size()
	for i in points.size():
		var p: Vector3 = points[i]
		poles.set_instance_transform(i, Transform3D(Basis(), p + Vector3(0, pole_h * 0.5, 0)))
		var b := Basis(Vector3.UP, randf_range(-0.5, 0.5) + PI * 0.15)
		cloth.set_instance_transform(i, Transform3D(b, p + Vector3(0, pole_h - 0.6, 0)))
		cloth.set_instance_color(i, color)
		cloth.set_instance_custom_data(i, Color(randf(), randf_range(-0.4, 0.4), 0, 0))
	var pi := MultiMeshInstance3D.new()
	pi.multimesh = poles
	pi.material_override = toon(Color("#4a3a2a"))
	add_child(pi)
	var ci := MultiMeshInstance3D.new()
	ci.multimesh = cloth
	var fm := ShaderMaterial.new()
	fm.shader = load("res://src/render/flag.gdshader")
	ci.material_override = fm
	add_child(ci)
	return ci


func _tent(pos: Vector3, r: float, h: float, c: Color) -> void:
	var t := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.08
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 10
	t.mesh = cm
	t.material_override = toon(c)
	t.position = pos + Vector3(0, h * 0.5, 0)
	add_child(t)


# ---------- 조나라 진 ----------
func _build_zhao_camp() -> void:
	var c := ZHAO_CAMP
	# 목책: 남서쪽에 문
	var stakes := MultiMesh.new()
	stakes.transform_format = MultiMesh.TRANSFORM_3D
	var sm := CylinderMesh.new()
	sm.top_radius = 0.02
	sm.bottom_radius = 0.17
	sm.height = 3.2
	sm.radial_segments = 6
	stakes.mesh = sm
	var pts := []
	var ring_r := RING_R
	var n := int(TAU * ring_r / 0.55)
	for i in n:
		var a := TAU * i / n
		var gate := absf(wrapf(a - deg_to_rad(135.0), -PI, PI)) < 0.22
		if gate:
			continue
		var p := c + Vector3(cos(a) * ring_r, 0, sin(a) * ring_r)
		p.y = mound_height(p)
		pts.append(p)
	stakes.instance_count = pts.size()
	for i in pts.size():
		var tilt := Basis(Vector3(randf() - 0.5, 0, randf() - 0.5).normalized(), randf_range(0.0, 0.08))
		stakes.set_instance_transform(i, Transform3D(tilt, pts[i] + Vector3(0, 1.4, 0)))
	var si := MultiMeshInstance3D.new()
	si.multimesh = stakes
	si.material_override = toon(Color("#5a4632"))
	add_child(si)
	# 군막
	for k in 7:
		var a := TAU * k / 7.0 + 0.4
		var p := c + Vector3(cos(a) * 9.0, 0, sin(a) * 8.0)
		p.y = mound_height(p)
		_tent(p, 2.2, 2.6, Color("#d8d2c4"))
	_tent(c + Vector3(0, MOUND_H, 0), 3.6, 4.2, Color("#e4dfd2"))
	# 망루
	var tower := Node3D.new()
	add_child(tower)
	tower.position = c + Vector3(-11, mound_height(c + Vector3(-11, 0, 6)), 6)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var post := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.25, 7.0, 0.25)
			post.mesh = bm
			post.material_override = toon(Color("#4a3a2a"))
			post.position = Vector3(sx * 1.2, 3.5, sz * 1.2)
			tower.add_child(post)
	var deck := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(3.2, 0.3, 3.2)
	deck.mesh = dm
	deck.material_override = toon(Color("#5a4632"))
	deck.position = Vector3(0, 6.6, 0)
	tower.add_child(deck)
	# 흰 깃발: 진 안과 목책 둘레
	var fpts := []
	for i in 24:
		var a := TAU * i / 24.0
		var p := c + Vector3(cos(a) * (ring_r - 1.2), 0, sin(a) * (ring_r - 1.2))
		p.y = mound_height(p)
		fpts.append(p)
	for i in 30:
		var p := c + Vector3(randf_range(-13, 13), 0, randf_range(-11, 11))
		if Vector2(p.x - c.x, p.z - c.z).length() > ring_r - 2.5:
			continue
		p.y = mound_height(p)
		fpts.append(p)
	zhao_flags = make_flags(fpts, Game.ZHAO, 5.5)


# ---------- 한의 강가 진 ----------
func _build_han_camp() -> void:
	var fpts := []
	for i in 14:
		fpts.append(Vector3(-26.0 + i * 4.0, 0, HAN_CAMP.z + 3.5 + randf_range(-0.6, 0.6)))
	han_flags = make_flags(fpts, Game.HAN, 5.0)
	for x in [-20.0, 4.0, 22.0]:
		_tent(Vector3(x, 0, HAN_CAMP.z + 5.5), 1.9, 2.3, Color("#d9d1c0"))
	# 큰 북 둘
	for x in [-6.0, 6.0]:
		var drum := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.9
		cm.bottom_radius = 0.9
		cm.height = 0.9
		drum.mesh = cm
		drum.material_override = toon(Color("#7a2a1e"))
		drum.rotation_degrees = Vector3(90, 0, 0)
		drum.position = Vector3(x, 1.5, HAN_CAMP.z + 4.5)
		add_child(drum)
		var stand := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.6, 1.1, 0.4)
		stand.mesh = bm
		stand.material_override = toon(Color("#4a3a2a"))
		stand.position = Vector3(x, 0.55, HAN_CAMP.z + 4.5)
		add_child(stand)


# ---------- 갈대와 바위 ----------
func _build_reeds() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 1.4)
	q.center_offset = Vector3(0, 0.7, 0)
	mm.mesh = q
	var pts := []
	for i in 2600:
		var x := randf_range(-150, 150)
		var side := -1.0 if randf() < 0.6 else 1.0
		var z := RIVER_Z + side * (7.0 + absf(randfn(0.0, 1.6)))
		pts.append(Vector3(x, 0, z))
	mm.instance_count = pts.size()
	for i in pts.size():
		var s := randf_range(0.7, 1.5)
		var b := Basis(Vector3.UP, randf() * TAU).scaled(Vector3(s, s, s))
		mm.set_instance_transform(i, Transform3D(b, pts[i]))
		mm.set_instance_custom_data(i, Color(randf(), 0, 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := ShaderMaterial.new()
	var s2 := Shader.new()
	s2.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
void vertex() {
	float h = clamp(VERTEX.y / 1.4, 0.0, 1.0);
	float ph = INSTANCE_CUSTOM.x * 6.2831;
	VERTEX.x += sin(TIME * 1.6 + ph) * 0.18 * h * h;
	VERTEX.z += cos(TIME * 1.3 + ph) * 0.08 * h * h;
}
void fragment() { ALBEDO = mix(vec3(0.28, 0.27, 0.24), vec3(0.55, 0.52, 0.46), UV.y); ROUGHNESS = 1.0; }
"""
	m.shader = s2
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_rocks() -> void:
	var mat := toon(Color("#8a8276"))
	for i in 26:
		var r := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 1.0
		sp.height = 2.0
		sp.radial_segments = 7
		sp.rings = 4
		r.mesh = sp
		r.material_override = mat
		var s := randf_range(0.5, 2.2)
		r.scale = Vector3(s * randf_range(1.0, 1.8), s * randf_range(0.5, 0.9), s)
		var p := Vector3(randf_range(-120, 120), 0, randf_range(-150, 10))
		if absf(p.x) < 30 and p.z > -40:
			p.x += 60.0 * signf(p.x + 0.01)
		r.position = p
		r.rotation.y = randf() * TAU
		add_child(r)
