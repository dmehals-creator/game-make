extends Node3D
## 정형의 전장: 땅, 강(면만수), 먼 산, 붉은 해, 조나라 진(흰 깃발), 한의 강가 진, 갈대, 바위, 빛
## 좌표: x 동(+)·서(-), z 남(+)·북(-). 강은 남쪽, 조의 진은 북동쪽 언덕.

const RIVER_Z := 22.0
const ZHAO_CAMP := Vector3(34.0, 0.0, -68.0)
const HAN_CAMP := Vector3(0.0, 0.0, 15.0)
const MOUND_R := Vector2(32.0, 26.0)
const MOUND_H := 3.2
const RING_R := 17.0
## 전장 모양: "" 정형(강·조나라 진) · "field" 들판(적 진) · "siege" 공성(성벽과 성문, 적 진 없음)
## · "ambush" 산길 기습(양옆 벼랑, 강 없음) · "defend" 지키기(적 진 없음) · 열전의 전장(SPECIAL). 전투가 만들기 전에 정한다.
static var layout := ""
## 성벽 앞면(공성)
const WALL_Z := -84.0
## 산길 기습: 이 z보다 남쪽은 양옆이 벼랑(골짜기 반폭)
const PASS_Z := -36.0
const PASS_HALF := 36.0


## 다투는 언덕(부대 싸움). INF면 없음. 전장 모양에 따라 battle.gd가 정한다.
static var hill := Vector2.INF
const HILL_R := 15.0
const HILL_H := 2.7


static func has_camp() -> bool:
	return layout in ["", "field", "ambush", "julu"]

## 벽을 쌓은 길(거록의 용도) — julu_field.gd의 ROAD. 비어 있으면 없음
static var road := {}
## 장수가 지나가지 못하는 둥근 자리(집·수레) [Vector3(x, z, 반지름)…]
static var blocks: Array = []
const Julu = preload("res://src/battle/julu_field.gd")
const Pengcheng = preload("res://src/battle/pengcheng_field.gd")
## 열전의 전장: 그 싸움에만 있는 것을 짓는 파일(build(field) · light(fx))
const Gaixia = preload("res://src/battle/gaixia_field.gd")
const SPECIAL := {"julu": Julu, "pengcheng": Pengcheng, "gaixia": Gaixia}
var extra: Node3D = null

var zhao_flags: MultiMeshInstance3D
var han_flags: MultiMeshInstance3D
var env: Environment
var sun_light: DirectionalLight3D
var sun_disc: MeshInstance3D       # 하늘의 붉은 해
var _grass_mat: ShaderMaterial
var grass: MultiMesh          # 그림 품질에 따라 보이는 수를 줄인다(심은 차례가 뒤섞여 있어 고르게 성겨진다)
var _flag_mesh: Mesh


func _ready() -> void:
	road = Julu.ROAD if layout == "julu" else {}
	blocks = []
	_build_environment()
	_build_ground()
	if layout != "ambush":
		_build_river()
	_build_mountains()
	if has_camp():
		_build_zhao_camp()
	if layout == "siege":
		_build_city_wall()
	if layout == "ambush":
		_build_pass()
	elif SPECIAL.has(layout):
		extra = SPECIAL[layout].new()
		add_child(extra)
		extra.build(self)
	else:
		_build_han_camp()
	_build_reeds()
	_build_rocks()
	_build_grass()
	_build_trees()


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
	sun_disc = sun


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


## 날씨(weather.gd): 풀이 눕는 바람의 세기와 풀에 얹힌 눈
func set_grass(gale: float, snow: float) -> void:
	if _grass_mat != null:
		_grass_mat.set_shader_parameter("gale", gale)
		_grass_mat.set_shader_parameter("snow", snow)


# ---------- 땅 ----------
var _ground_mat: ShaderMaterial


## 땅 재질(마른 풀·풀·흙·진흙 사진 질감, Poly Haven CC0). 언덕과 강 건너 둑도 같이 쓴다.
func ground_material() -> ShaderMaterial:
	if _ground_mat == null:
		_ground_mat = ShaderMaterial.new()
		_ground_mat.shader = load("res://src/render/ground.gdshader")
		# 강·진영이 없는 전장(공성·지키기·산길)에는 그 자리의 흙자국도 없앤다
		var far := Vector2(9999.0, 9999.0)
		_ground_mat.set_shader_parameter("river_z", 9999.0 if layout == "ambush" else RIVER_Z)
		_ground_mat.set_shader_parameter("zhao_camp", Vector2(ZHAO_CAMP.x, ZHAO_CAMP.z) if has_camp() else far)
		_ground_mat.set_shader_parameter("han_camp", far if layout == "ambush" else Vector2(HAN_CAMP.x, HAN_CAMP.z))
		var dir := "res://assets/textures/ground/"
		for pair in [["dry", "withered_grass"], ["grass", "grass_ground"], ["dirt", "dry_mud_field_001"], ["mud", "brown_mud_02"]]:
			_ground_mat.set_shader_parameter("t_" + pair[0], load(dir + pair[1] + "_diff_1k.jpg"))
			_ground_mat.set_shader_parameter("n_" + pair[0], load(dir + pair[1] + "_nor_gl_1k.jpg"))
	return _ground_mat


func _build_ground() -> void:
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2400, 2400)
	pm.subdivide_width = 16
	pm.subdivide_depth = 16
	g.mesh = pm
	var m := ground_material()
	g.material_override = m
	add_child(g)
	if hill != Vector2.INF:
		_build_hill(m)
	# 조나라 진 언덕(진이 있는 전장에만. 공성·지키기에는 없다)
	if not has_camp():
		return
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


## 다투는 언덕: ground_at과 똑같은 높이로 만든 둥근 땅
func _build_hill(m: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 14
	var seg := 40
	for r in rings + 1:
		var rr := HILL_R * 1.02 * r / rings
		for a in seg:
			var an := TAU * a / seg
			var x := cos(an) * rr
			var z := sin(an) * rr
			var h := ground_at(hill.x + x, hill.y + z)
			st.set_uv(Vector2(x, z))
			st.add_vertex(Vector3(x, h - (0.06 if r == rings else 0.0) + 0.015, z))
	for r in rings:
		for a in seg:
			var a2 := (a + 1) % seg
			var i0 := r * seg + a
			var i1 := r * seg + a2
			var j0 := (r + 1) * seg + a
			var j1 := (r + 1) * seg + a2
			for i in [i0, j0, i1, i1, j0, j1]:
				st.add_index(i)
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.position = Vector3(hill.x, 0.0, hill.y)
	add_child(mi)


func mound_height(p: Vector3) -> float:
	return ground_at(p.x, p.z)


## 땅 높이(조나라 진 언덕만 솟아 있다). 군중·영웅·부장이 함께 쓴다.
static func ground_at(x: float, z: float) -> float:
	var up := 0.0
	if hill != Vector2.INF:
		var hx := x - hill.x
		var hz := z - hill.y
		var hd := sqrt(hx * hx + hz * hz)
		if hd < HILL_R:
			# 위는 평평하고 기슭은 완만하게
			up = HILL_H * smoothstep(HILL_R, HILL_R * 0.42, hd)
	if not has_camp():
		return up
	var dx := (x - ZHAO_CAMP.x) / MOUND_R.x
	var dz := (z - ZHAO_CAMP.z) / MOUND_R.y
	var k := 1.0 - dx * dx - dz * dz
	return maxf(up, MOUND_H * sqrt(k)) if k > 0.0 else up


static func on_road(p: Vector3) -> bool:
	return not road.is_empty() and p.x > float(road.x0) - 1.0 and p.x < float(road.x1) + 1.0 and p.z > float(road.z0) and p.z < float(road.z1)


## 목책은 벽: 밖에 있던 것은 밖에, 안에 있던 것은 안에 머문다
static func camp_wall(p: Vector2, prev: Vector2, pad: float) -> Vector2:
	if layout == "siege":
		p.y = maxf(p.y, WALL_Z + 3.0 + pad)
	elif layout == "ambush" and p.y > PASS_Z:
		p.x = clampf(p.x, -PASS_HALF + pad, PASS_HALF - pad)
	if not road.is_empty() and p.x > float(road.x0) - pad - 3.0 and p.y > float(road.z0) and p.y < float(road.z1):
		# 용도의 벽: 문이 열린 곳에서만 드나든다
		var open: bool = p.y > road.gate.x and p.y < road.gate.y
		if prev.x > float(road.x1):
			p.x = maxf(p.x, float(road.x1) + pad)
		elif prev.x > float(road.x0):
			p.x = minf(p.x, float(road.x1) - pad) if open else clampf(p.x, float(road.x0) + pad, float(road.x1) - pad)
		elif not open:
			p.x = minf(p.x, float(road.x0) - pad)
	if not has_camp():
		return p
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
	far_bank.material_override = ground_material()
	far_bank.position = Vector3(0, -0.2, RIVER_Z + 22.0)
	add_child(far_bank)


# ---------- 먼 산 ----------
## 전장을 빙 두른 산 고리 셋(가까울수록 짙다). 고리라서 어느 쪽을 보아도 끝이 보이지 않는다.
const MOUNTAIN_CENTER := Vector3(0.0, 0.0, -40.0)


var hills: Array[ShaderMaterial] = []

## 산 아래가 풀리는 안개의 빛을 하늘빛에 맞춘다
func set_mist(c: Color) -> void:
	for m in hills:
		m.set_shader_parameter("mist", c)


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
		hills.append(m)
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


# ---------- 성벽(공성) ----------
## 다져 쌓은 흙 성벽(판축)과 가운데 성문 다락. 적은 성문으로 나오고, 무너지면 성문으로 달아난다.
func _build_city_wall() -> void:
	var earth := toon(Color("#b8a382"))
	var dark := toon(Color("#2a2520"))
	var roof := toon(Color("#3b3733"))
	var wood := toon(Color("#5a4632"))
	var gate_half := 7.0
	var h := 9.0
	for side in [-1.0, 1.0]:
		var seg := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(150.0 - gate_half, h, 7.0)
		seg.mesh = bm
		seg.material_override = earth
		seg.position = Vector3(side * (gate_half + (150.0 - gate_half) * 0.5), h * 0.5, WALL_Z - 3.5)
		add_child(seg)
	# 판축 결: 가로 줄(조금 어두운 띠)
	for k in 4:
		var band := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(300.0, 0.12, 0.1)
		band.mesh = bb
		band.material_override = toon(Color("#9c8768"))
		band.position = Vector3(0, 1.8 + k * 1.9, WALL_Z + 0.02)
		add_child(band)
	# 여장(성가퀴)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cb := BoxMesh.new()
	cb.size = Vector3(1.3, 1.3, 0.8)
	mm.mesh = cb
	var pts := []
	var x := -148.0
	while x < 148.0:
		if absf(x) > gate_half + 1.0:
			pts.append(Vector3(x, h + 0.65, WALL_Z - 0.4))
		x += 2.6
	mm.instance_count = pts.size()
	for i in pts.size():
		mm.set_instance_transform(i, Transform3D(Basis(), pts[i]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = earth
	add_child(mi)
	# 치(튀어나온 망대)
	for bx in [-96.0, -52.0, 52.0, 96.0]:
		var b := MeshInstance3D.new()
		var bm2 := BoxMesh.new()
		bm2.size = Vector3(9.0, h + 1.6, 5.0)
		b.mesh = bm2
		b.material_override = earth
		b.position = Vector3(bx, (h + 1.6) * 0.5, WALL_Z + 1.5)
		add_child(b)
	# 성문: 어두운 문 안쪽, 문짝 둘(열림), 위 다락과 지붕
	var hole := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(gate_half * 2.0, 6.5, 6.0)
	hole.mesh = hm
	hole.material_override = dark
	hole.position = Vector3(0, 3.25, WALL_Z - 3.8)
	add_child(hole)
	var lintel := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(gate_half * 2.0 + 0.4, h - 6.5, 7.0)
	lintel.mesh = lm
	lintel.material_override = earth
	lintel.position = Vector3(0, 6.5 + (h - 6.5) * 0.5, WALL_Z - 3.5)
	add_child(lintel)
	for side in [-1.0, 1.0]:
		var door := MeshInstance3D.new()
		var dm := BoxMesh.new()
		dm.size = Vector3(0.35, 6.2, gate_half - 0.6)
		door.mesh = dm
		door.material_override = wood
		door.position = Vector3(side * (gate_half - 0.4), 3.1, WALL_Z + (gate_half - 0.6) * 0.5 - 0.2)
		add_child(door)
	var hall := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(20.0, 4.2, 8.0)
	hall.mesh = hb
	hall.material_override = toon(Color("#8a3b2b"))
	hall.position = Vector3(0, h + 2.1, WALL_Z - 3.5)
	add_child(hall)
	for side in [-1.0, 1.0]:
		var rf := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(25.0, 0.5, 6.2)
		rf.mesh = rb
		rf.material_override = roof
		rf.rotation_degrees = Vector3(side * 28.0, 0, 0)
		rf.position = Vector3(0, h + 5.4, WALL_Z - 3.5 + side * 2.6)
		add_child(rf)
	# 성벽 위 깃발(적 세력 색으로 바뀐다)
	var fpts := []
	var fx := -140.0
	while fx < 141.0:
		if absf(fx) > 12.0:
			fpts.append(Vector3(fx + randf_range(-1.0, 1.0), h + 0.2, WALL_Z - 1.2))
		fx += 9.0
	for gx in [-8.5, 8.5]:
		fpts.append(Vector3(gx, h + 4.3, WALL_Z + 0.6))
	zhao_flags = make_flags(fpts, Game.ZHAO, 4.5)


# ---------- 산길(기습) ----------
## 양옆 벼랑과 남쪽 산(가운데로 지나온 길). 우리는 골짜기에서 쏟아져 나와 적 진을 친다.
func _build_pass() -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.roughness = 1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 2061
	for v in 3:
		var pts := []
		for i in 26:
			var side := -1.0 if i % 2 == 0 else 1.0
			var z := rng.randf_range(PASS_Z - 6.0, 46.0)
			var xin := PASS_HALF + 4.0 + rng.randf_range(0.0, 6.0)
			var sc := rng.randf_range(7.0, 13.0)
			pts.append([Vector3(side * (xin + sc * 0.8), -1.0, z), sc, rng.randf_range(1.1, 1.8)])
		for i in 9:
			# 남쪽 산(지나온 길은 가운데를 비움)
			var sx := rng.randf_range(16.0, 60.0) * (-1.0 if i % 2 == 0 else 1.0)
			var sc2 := rng.randf_range(8.0, 14.0)
			pts.append([Vector3(sx, -1.0, rng.randf_range(30.0, 46.0)), sc2, rng.randf_range(1.0, 1.6)])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _rock_mesh(v + 3)
		mm.instance_count = pts.size()
		for i in pts.size():
			var sc: float = pts[i][1]
			var tall: float = pts[i][2]
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc * rng.randf_range(0.9, 1.3), sc * tall, sc))
			mm.set_instance_transform(i, Transform3D(b, pts[i][0]))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		add_child(mi)


# ---------- 한의 강가 진 ----------
func _build_han_camp() -> void:
	var fpts := []
	for i in 14:
		fpts.append(Vector3(-26.0 + i * 4.0, 0, HAN_CAMP.z + 3.5 + randf_range(-0.6, 0.6)))
	han_flags = make_flags(fpts, Game.ours, 5.0)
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
	mm.mesh = _reed_mesh()
	var pts := []
	for i in 2600:
		var x := randf_range(-150, 150)
		var side := -1.0 if randf() < 0.6 else 1.0
		var z := RIVER_Z + side * (7.0 + absf(randfn(0.0, 1.6)))
		if extra != null and extra.has_method("bare") and extra.bare(Vector2(x, z)):
			continue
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
	float h = clamp(VERTEX.y / 1.6, 0.0, 1.2);
	float ph = INSTANCE_CUSTOM.x * 6.2831;
	VERTEX.x += sin(TIME * 1.6 + ph) * 0.18 * h * h;
	VERTEX.z += cos(TIME * 1.3 + ph) * 0.08 * h * h;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.6));
}
// 거칠기 0.25 = 먹선을 긋지 않는 풀(ink_post)
void fragment() { ALBEDO = COLOR.rgb * mix(0.62, 1.0, UV.y); ROUGHNESS = 0.25; }
"""
	m.shader = s2
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## 갈대 한 포기: 가는 줄기, 휘어 늘어진 잎 셋, 바람에 쏠린 이삭
func _reed_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 띠: 중심 점들과 너비로 잇는다
	var strip := func(pts: Array, wid: Array, side: Vector3, col0: Color, col1: Color) -> void:
		for i in pts.size() - 1:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var u0 := float(i) / (pts.size() - 1)
			var u1 := float(i + 1) / (pts.size() - 1)
			var q := [[a - side * wid[i], u0], [a + side * wid[i], u0], [b + side * wid[i + 1], u1], [a - side * wid[i], u0], [b + side * wid[i + 1], u1], [b - side * wid[i + 1], u1]]
			for v in q:
				st.set_color(col0.lerp(col1, v[1]))
				st.set_normal(Vector3(0, 0.5, 1).normalized())
				st.set_uv(Vector2(0.5, clampf((v[0] as Vector3).y / 1.2, 0.0, 1.0)))
				st.add_vertex(v[0])
	var stem := Color(0.40, 0.37, 0.25)
	strip.call([Vector3(0, 0, 0), Vector3(0.02, 0.7, 0), Vector3(0.09, 1.34, 0.01)], [0.014, 0.011, 0.006], Vector3(1, 0, 0), stem.darkened(0.3), stem)
	for q in [[0.25, 0.0, 0.46], [0.52, 2.3, 0.42], [0.80, 4.3, 0.36]]:
		var d := Vector3(cos(q[1]), 0, sin(q[1]))
		var s := Vector3(-d.z, 0, d.x)
		var y: float = q[0]
		var l: float = q[2]
		strip.call([Vector3(0.02, y, 0), Vector3(0.02, y + l * 0.62, 0) + d * l * 0.32, Vector3(0.02, y + l * 0.78, 0) + d * l * 0.72, Vector3(0.02, y + l * 0.52, 0) + d * l * 1.08],
			[0.012, 0.024, 0.017, 0.0], s, Color(0.36, 0.37, 0.24), Color(0.55, 0.50, 0.33))
	var ear := Color(0.72, 0.66, 0.55)
	strip.call([Vector3(0.08, 1.26, 0.01), Vector3(0.14, 1.42, 0.02), Vector3(0.24, 1.56, 0.03), Vector3(0.36, 1.62, 0.04)], [0.006, 0.042, 0.034, 0.0], Vector3(0.75, -0.45, 0.3).normalized(), ear.darkened(0.18), ear)
	return st.commit()


func _build_rocks() -> void:
	# 울퉁불퉁한 바위 세 가지 모양을 MultiMesh로 흩는다(전장 가운데는 비움)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.roughness = 1.0
	for v in 3:
		var pts := []
		for i in 40:
			var p := Vector3(randf_range(-130, 130), 0, randf_range(-160, 60))
			if absf(p.z - RIVER_Z) < 9.0:
				continue
			var big := randf() < 0.25
			if not big and absf(p.x) < 34.0 and p.z > -30.0 and p.z < 20.0:
				continue
			if big and absf(p.x) < 55.0 and p.z > -100.0:
				p.x += 75.0 * signf(p.x + 0.01)
			if Vector2(p.x - ZHAO_CAMP.x, p.z - ZHAO_CAMP.z).length() < RING_R + 4.0 or on_road(p):
				continue
			p.y = ground_at(p.x, p.z) - 0.1
			pts.append([p, randf_range(1.6, 3.2) if big else randf_range(0.25, 0.9)])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _rock_mesh(v)
		mm.instance_count = pts.size()
		for i in pts.size():
			var sc: float = pts[i][1]
			var b := Basis(Vector3.UP, randf() * TAU).scaled(Vector3(sc * randf_range(0.9, 1.4), sc * randf_range(0.55, 0.9), sc))
			mm.set_instance_transform(i, Transform3D(b, pts[i][0]))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		add_child(mi)


## 바위 하나: 깎은 이십면체를 잡음으로 울퉁불퉁하게, 바닥은 평평하게(면마다 평평한 빛)
func _rock_mesh(seed_i: int) -> ArrayMesh:
	var t := (1.0 + sqrt(5.0)) * 0.5
	var vs := [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t), Vector3(0, 1, t),
		Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var fs := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	# 한 번 나눔
	var mids := {}
	var faces2 := []
	for f in fs:
		var m := []
		for e in 3:
			var a: int = f[e]
			var b: int = f[(e + 1) % 3]
			var key := Vector2i(mini(a, b), maxi(a, b))
			if not mids.has(key):
				mids[key] = vs.size()
				vs.append((vs[a] + vs[b]) * 0.5)
			m.append(mids[key])
		faces2.append([f[0], m[0], m[2]])
		faces2.append([f[1], m[1], m[0]])
		faces2.append([f[2], m[2], m[1]])
		faces2.append([m[0], m[1], m[2]])
	var rng := RandomNumberGenerator.new()
	rng.seed = 911 + seed_i * 77
	var noise := FastNoiseLite.new()
	noise.seed = 31 + seed_i
	noise.frequency = 0.9
	var pts := []
	for v in vs:
		var d: Vector3 = (v as Vector3).normalized()
		var r := 1.0 + noise.get_noise_3dv(d * 1.3) * 0.35 + rng.randf_range(-0.06, 0.06)
		var q := d * r
		q.y = maxf(q.y, -0.25)
		pts.append(q)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := Color(0.50, 0.47, 0.42)
	for f in faces2:
		var shade := rng.randf_range(0.82, 1.08)
		for k in [0, 2, 1]:
			var q: Vector3 = pts[f[k]]
			var c := base.darkened(clampf(0.25 - q.y * 0.2, 0.0, 0.35)) * shade
			c.a = 1.0
			st.set_color(c)
			st.add_vertex(q)
	st.generate_normals()
	return st.commit()


# ---------- 풀 ----------
## 마른 풀 무더기 수천 개(바람에 흔들림). 강, 두 진 안, 한군이 버티는 강가 앞은 성기게.
func _build_grass() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _tuft_mesh()
	var pts := []
	var tries := 0
	while pts.size() < 14000 and tries < 60000:
		tries += 1
		var p := Vector3(randf_range(-115, 115), 0, randf_range(-150, 48))
		if absf(p.z - RIVER_Z) < 8.2:
			continue
		if Vector2(p.x - ZHAO_CAMP.x, p.z - ZHAO_CAMP.z).length() < RING_R + 1.0 or on_road(p):
			continue
		if Vector2((p.x - HAN_CAMP.x) * 0.5, p.z - HAN_CAMP.z).length() < 9.0:
			continue
		var trampled := p.z > -6.0 and p.z < 18.0 and absf(p.x) < 40.0
		if trampled and randf() < 0.8:
			continue
		p.y = ground_at(p.x, p.z)
		pts.append(p)
	mm.instance_count = pts.size()
	for i in pts.size():
		var sc := randf_range(0.7, 1.35)
		var b := Basis(Vector3.UP, randf() * TAU).scaled(Vector3(sc, sc * randf_range(0.8, 1.25), sc))
		mm.set_instance_transform(i, Transform3D(b, pts[i]))
		mm.set_instance_custom_data(i, Color(randf() * randf(), randf(), 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = load("res://src/render/grass.gdshader")
	mi.material_override = m
	_grass_mat = m
	grass = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 2.0
	add_child(mi)


## 풀 무더기 하나: 바깥으로 휘는 잎 일곱 장(잎마다 삼각형 셋). UV.y = 높이(0 뿌리 → 1 끝)
func _tuft_mesh() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blades := 7
	for bi in blades:
		var a := TAU * float(bi) / float(blades) + rng.randf_range(-0.4, 0.4)
		var lean := rng.randf_range(0.25, 0.6)
		var h := rng.randf_range(0.26, 0.52)
		var w := rng.randf_range(0.018, 0.03)
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x)
		var root := dir * rng.randf_range(0.0, 0.07)
		var mid := root + dir * lean * h * 0.35 + Vector3(0, h * 0.6, 0)
		var tip := root + dir * lean * h + Vector3(0, h, 0)
		var v := [root - side * w, root + side * w, mid + side * w * 0.55, mid - side * w * 0.55, tip]
		var hh := [0.0, 0.0, 0.6, 0.6, 1.0]
		for tri in [[0, 1, 2], [0, 2, 3], [3, 2, 4]]:
			for k in tri:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(float(bi) / float(blades), hh[k]))
				st.add_vertex(v[k])
	var am := st.commit()
	return am


# ---------- 나무 ----------
## 전장 가장자리와 산기슭에 성긴 나무(줄기 + 잎 덩어리 몇 개). 가운데 싸움터는 비운다.
func _build_trees() -> void:
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.24, 0.20, 0.17)
	bark.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	bark.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var leaf := StandardMaterial3D.new()
	leaf.vertex_color_use_as_albedo = true
	leaf.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	leaf.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	leaf.roughness = 1.0
	for v in 3:
		var meshes := _tree_meshes(v)
		var pts := []
		for i in 60:
			var p := Vector3(randf_range(-170, 170), 0, randf_range(-190, 70))
			if absf(p.z - RIVER_Z) < 10.0:
				continue
			if absf(p.x) < 62.0 and p.z > -125.0 and p.z < 40.0:
				continue
			if Vector2(p.x - ZHAO_CAMP.x, p.z - ZHAO_CAMP.z).length() < MOUND_R.x + 8.0:
				continue
			p.y = ground_at(p.x, p.z)
			pts.append(p)
		for part in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = meshes[part]
			mm.instance_count = pts.size()
			for i in pts.size():
				var rr := RandomNumberGenerator.new()
				rr.seed = i * 13 + v * 1000
				var sc := rr.randf_range(0.8, 1.5)
				mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rr.randf() * TAU).scaled(Vector3(sc, sc * rr.randf_range(0.9, 1.2), sc)), pts[i]))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = bark if part == 0 else leaf
			add_child(mi)


## 나무 한 그루: [줄기, 잎] 메시. 종류마다 줄기 높이와 잎 덩어리 배치가 다르다.
func _tree_meshes(v: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + v * 31
	var h: float = [6.5, 8.5, 5.0][v]
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.12
	trunk.bottom_radius = 0.28
	trunk.height = h
	trunk.radial_segments = 7
	trunk.rings = 1
	var ta := trunk.get_mesh_arrays()
	var tv: PackedVector3Array = ta[Mesh.ARRAY_VERTEX]
	for i in tv.size():
		var y: float = tv[i].y + h * 0.5
		tv[i] = Vector3(tv[i].x + sin(y * 0.7) * 0.12, y, tv[i].z)
	ta[Mesh.ARRAY_VERTEX] = tv
	var tm := ArrayMesh.new()
	tm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ta)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blobs := 4 + v
	var base_col: Color = [Color(0.30, 0.33, 0.24), Color(0.26, 0.29, 0.22), Color(0.42, 0.36, 0.22)][v]
	for b in blobs:
		var t := float(b) / float(blobs - 1)
		var c := Vector3(rng.randf_range(-1.1, 1.1) * (1.0 - t * 0.5), h * lerpf(0.62, 1.0, t), rng.randf_range(-1.1, 1.1) * (1.0 - t * 0.5))
		var r := rng.randf_range(1.3, 2.1) * (1.0 - t * 0.35)
		_blob(st, c, Vector3(r, r * 0.72, r), base_col, rng)
	st.generate_normals()
	return [tm, st.commit()]


## 잎 덩어리: 일그러진 팔면체를 두 번 나눈 공(면마다 평평)
func _blob(st: SurfaceTool, c: Vector3, rad: Vector3, col: Color, rng: RandomNumberGenerator) -> void:
	var rings := 4
	var seg := 7
	var pts := []
	for i in rings + 1:
		var ph := PI * float(i) / float(rings)
		var row := []
		for j in seg:
			var th := TAU * float(j) / float(seg) + (0.3 if i % 2 == 1 else 0.0)
			var d := Vector3(sin(ph) * cos(th), cos(ph), sin(ph) * sin(th))
			row.append(c + d * rad * rng.randf_range(0.85, 1.12))
		pts.append(row)
	for i in rings:
		for j in seg:
			var a: Vector3 = pts[i][j]
			var b: Vector3 = pts[i][(j + 1) % seg]
			var d2: Vector3 = pts[i + 1][j]
			var e: Vector3 = pts[i + 1][(j + 1) % seg]
			var k := rng.randf_range(0.85, 1.1) * lerpf(1.15, 0.7, float(i) / float(rings))
			var cc := Color(col.r * k, col.g * k, col.b * k)
			for q in [a, d2, b, b, d2, e]:
				st.set_color(cc)
				st.add_vertex(q)
