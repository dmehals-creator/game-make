extends Node3D
## 정형의 전장: 땅, 강(면만수), 먼 산, 붉은 해, 조나라 진(흰 깃발), 한의 강가 진, 갈대, 바위, 빛
## 좌표: x 동(+)·서(-), z 남(+)·북(-). 강은 남쪽, 조의 진은 북동쪽 언덕.

const Trees = preload("res://src/battle/trees.gd")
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

## 전장을 가로지르는 얕은 강(대계 「수공」의 자리, 그림은 flood.gd). 가운데 줄 z = bed_c.x + bed_c.y·sin(x·bed_c.z + bed_c.w)
static var bed_on := false
static var bed_c := Vector4(-24.0, 3.5, 0.04, 0.0)
const BED_HALF := 8.5             # 강바닥의 반폭
const BED_DEEP := 1.05            # 한가운데의 깊이
const BED_X := 228.0              # 여기까지만 파여 있다(그 너머는 안개)
## 물이 불어 건널 수 없는 동안 참: 걸어서는 둑을 넘지 못한다. surge = 물머리의 x와 흐르는 쪽(아직 닿지 않은 곳은 걸을 수 있다)
static var torrent := false
static var surge := Vector2(1000.0, 1.0)

## 벽을 쌓은 길(거록의 용도) — julu_field.gd의 ROAD. 비어 있으면 없음
static var road := {}
## 장수가 지나가지 못하는 둥근 자리(집·수레) [Vector3(x, z, 반지름)…]
static var blocks: Array = []
const Julu = preload("res://src/battle/julu_field.gd")
const Pengcheng = preload("res://src/battle/pengcheng_field.gd")
## 열전의 전장: 그 싸움에만 있는 것을 짓는 파일(build(field) · light(fx))
const Gaixia = preload("res://src/battle/gaixia_field.gd")
const Weishui = preload("res://src/battle/weishui_field.gd")
const Hanxia = preload("res://src/battle/hanxia_field.gd")
const SPECIAL := {"julu": Julu, "pengcheng": Pengcheng, "gaixia": Gaixia, "weishui": Weishui, "hanxia": Hanxia}
const DRY := ["ambush", "defend", "hanxia", "gaixia"]      # 등 뒤에 강이 없는 전장
const HOME_Z := 34.0                  # 지키는 싸움: 우리 등 뒤에 선 성(문 앞면의 가운데, 앞은 -z)
var extra: Node3D = null
## 싸우는 땅의 모습(지도의 싸움): {"model": 명물 모형, "flag": 성의 깃발 색, "seed": 땅마다 다른 마을}. 비어 있으면 없음
const Vista = preload("res://src/battle/vista.gd")
const Banner = preload("res://src/render/banner.gd")
static var seals := ["漢", "趙"]       # 깃발에 물들일 글자: 우리 · 적(battle.gd가 정한다)
static var scape := {}
static var tints := [Color("#B3261E"), Color("#F4F1E8")]      # 막사와 휘장의 색: 우리 · 적(battle.gd가 정한다)
const Works = preload("res://src/render/works.gd")
const Camp = preload("res://src/battle/camp.gd")
const Rampart = preload("res://src/battle/rampart.gd")
const People = preload("res://src/battle/people.gd")
const Engines = preload("res://src/battle/engines.gd")
const Bulwark = preload("res://src/battle/bulwark.gd")
var engines: Engines = null           # 성을 치는 것(운제 · 발석거 · 충차): 성을 두고 싸울 때 양옆에
var city := {}                        # 적의 성(공성): 성 위의 군사 men · 깃발 cloth
var home := {}                        # 우리 성(지키기)
var porters: People = null            # 우리 진영에서 밥을 짓고 군량을 나르는 사람들
var folk: People = null               # 백성: 성문으로 뛰어드는 사람들 · 성 앞의 살림(성을 두고 싸울 때)
var foe_camp: Camp = null             # 적진(언덕 위)
var our_camp: Camp = null             # 우리 진
static var moat := false              # 성벽 앞에 해자가 있다(외황) — 가운데 길로만 건넌다
const MOAT_GAP := 8.0
var vista: Vista = null
var _holds: Array = []

var zhao_flags: MultiMeshInstance3D
var han_flags: MultiMeshInstance3D
var env: Environment
var sun_light: DirectionalLight3D
var sun_disc: MeshInstance3D       # 하늘의 붉은 해
var _grass_mat: ShaderMaterial
var grass: MultiMesh          # 그림 품질에 따라 보이는 수를 줄인다(심은 차례가 뒤섞여 있어 고르게 성겨진다)
var _flag_mesh: Mesh
var _flag_mat: ShaderMaterial


func _ready() -> void:
	Works.fresh()
	road = Julu.ROAD if layout == "julu" else {}
	blocks = []
	moat = layout == "siege" and scape.get("model", "") == "moat"
	_holds = Vista.spots(layout, String(scape.get("model", ""))) if not scape.is_empty() else []
	if layout in ["siege", "defend"]:
		_holds.append_array(Engines.plots(layout, _flanks()))
	_build_environment()
	_build_ground()
	if not layout in DRY and not bed_on:
		_build_river()
	_build_mountains()
	if not scape.is_empty():
		vista = Vista.new()
		add_child(vista)
		vista.build(self, layout, String(scape.get("model", "")), scape.get("flag", Game.HAN), int(scape.get("seed", 1)))
	if has_camp():
		_build_zhao_camp()
	if layout == "siege":
		city = _build_city_wall(Transform3D(Basis(), Vector3(0, 0, WALL_Z)), tint(true), String(scape.get("hanja", "")), {"spikes": not moat and not Bulwark.on, "men": 60 if not Bulwark.on else 0, "leaves": not Bulwark.on})
		zhao_flags = city.cloth
		if Bulwark.on:
			_build_inner_city()
	if layout == "ambush":
		_build_pass()
	elif SPECIAL.has(layout):
		extra = SPECIAL[layout].new()
		add_child(extra)
		extra.build(self)
	else:
		_build_han_camp()
	if layout in ["siege", "defend"]:
		folk = People.new()
		add_child(folk, false, Node.INTERNAL_MODE_BACK)
		folk.setup(self, Transform3D(Basis(), Vector3(0, 0, WALL_Z)) if layout == "siege" else Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, HOME_Z)), int(scape.get("seed", 7)))
		if layout == "defend":
			folk.yard()
		engines = Engines.new()
		add_child(engines, false, Node.INTERNAL_MODE_BACK)
		engines.build(self, folk.frame, tint(false) if layout == "siege" else tints[1], layout, _flanks(), not moat, int(scape.get("seed", 7)) + 3)
	_build_reeds()
	_build_rocks()
	_build_grass()
	_build_trees()


## 싸움이 시작될 때 이미 타고 있는 것: 두 진의 화덕과 횃불, 그 싸움터에만 있는 것. dark = 어두운 만큼(밤 1)
func light(fx, dark := 0.0) -> void:
	for y in [foe_camp, our_camp]:
		if y != null:
			y.light(fx, dark)
	if extra != null:
		extra.light(fx)
	if engines != null:
		engines.fx = fx


## 성을 치는 병기가 설 수 있는 쪽(그 땅의 명물이 왼쪽 곁에 있으면 오른쪽만)
func _flanks() -> Array:
	var model := String(scape.get("model", ""))
	return [1.0] if model == "cliff" or model in Vista.LOW else [1.0, -1.0]


## 싸움이 흐르는 동안: t = 싸움이 시작되고 흐른 초, tide = 우리 쪽으로 기운 전세(-100~100)
func tend(t: float, tide: float) -> void:
	if engines != null:
		engines.advance(t, tide if layout == "siege" else -tide)


# ---------- 빛과 하늘 ----------
func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Game.PAPER
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.80, 0.85, 0.93)       # 맑은 날의 빛은 weather.gd의 SKY["clear"]와 같은 값(함께 고칠 것)
	env.ambient_light_energy = 0.46
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.2
	# 번짐: 1을 넘는 밝기(불 · 칼빛 · 해를 받은 쇠와 금)에만. 종이빛은 1 아래라 번지지 않는다
	env.glow_enabled = true
	env.set_meta("glow", true)
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_intensity = 0.62
	env.glow_strength = 0.92
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	env.glow_hdr_scale = 2.0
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
	sun_light.light_color = Color(1.0, 0.905, 0.755)
	sun_light.light_energy = 1.95
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun_light.directional_shadow_max_distance = 110.0
	sun_light.rotation_degrees = Vector3(-31.0, -68.0, 0.0)       # 옆에서 낮게: 그림자가 길게 누워 부대의 두께가 보인다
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
uniform vec4 veil : source_color = vec4(0.88, 0.86, 0.80, 1.0);          // 해를 가린 구름의 빛(weather.gd)
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); }
void fragment() {
	// 붓으로 찍은 해: 가장자리가 물에 번지고, 아래로 갈수록 옆으로 긴 구름 띠에 잠긴다
	vec2 q = UV - 0.5;
	float d = length(q) * 2.0 + (n(UV * 9.0) - 0.5) * 0.030;
	if (d > 1.0) { discard; }
	float wash = n(UV * vec2(5.0, 7.0) + 2.0) * 0.6 + n(UV * 19.0) * 0.4;
	vec3 c = col.rgb * mix(0.86, 1.16, wash);
	c = mix(c, col.rgb * 0.80, smoothstep(0.80, 0.96, d) * (1.0 - smoothstep(0.96, 1.0, d)));
	vec2 s = vec2(UV.x * 1.3 + TIME * 0.006, UV.y * 8.0);
	float streak = n(s) * 0.62 + n(s * vec2(2.3, 2.1) + 7.0) * 0.38;
	float low = smoothstep(0.42, 1.02, UV.y);
	float cloud = smoothstep(0.70 - 0.56 * low, 1.06 - 0.36 * low, streak);
	ALBEDO = mix(c, veil.rgb, cloud * mix(0.55, 0.94, low));
}
"""
	return s


## 날씨(weather.gd): 풀이 눕는 바람의 세기와 풀에 얹힌 눈
func set_grass(gale: float, snow: float) -> void:
	Works.mood("wind", gale)
	if _grass_mat != null:
		_grass_mat.set_shader_parameter("gale", gale)
		_grass_mat.set_shader_parameter("snow", snow)


## 바람이 도는 싸움(화공): 풀이 눕는 쪽
func set_wind(w: Vector2) -> void:
	if _grass_mat != null and w.length() > 0.1:
		_grass_mat.set_shader_parameter("wind_dir", w.normalized())
		_grass_mat.set_shader_parameter("gale", 0.8 + w.length() * 0.28)


func grass_material() -> ShaderMaterial:
	return _grass_mat


# ---------- 땅 ----------
var _ground_mat: ShaderMaterial


## 땅 재질(마른 풀·풀·흙·진흙 사진 질감, Poly Haven CC0). 언덕과 강 건너 둑도 같이 쓴다.
func ground_material() -> ShaderMaterial:
	if _ground_mat == null:
		_ground_mat = ShaderMaterial.new()
		_ground_mat.shader = load("res://src/render/ground.gdshader")
		if bed_on:
			_ground_mat.set_shader_parameter("bed_c", bed_c)
			_ground_mat.set_shader_parameter("bed_half", BED_HALF)
		# 강·진영이 없는 전장(공성·지키기·산길)에는 그 자리의 흙자국도 없앤다
		var far := Vector2(9999.0, 9999.0)
		_ground_mat.set_shader_parameter("river_z", 9999.0 if layout in DRY or bed_on else RIVER_Z)
		_ground_mat.set_shader_parameter("zhao_camp", Vector2(ZHAO_CAMP.x, ZHAO_CAMP.z) if has_camp() else far)
		_ground_mat.set_shader_parameter("han_camp", Vector2(0.0, 21.0) if layout == "gaixia" else far if layout in DRY else Vector2(HAN_CAMP.x, HAN_CAMP.z))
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
	if bed_on:
		g.material_override = _build_bed(m)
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


## 강바닥: 너른 땅에는 강 자리를 비워 두고(셰이더의 discard) 그 자리에 파인 땅을 끼운다.
## 돌려줌: 강 자리를 비운 땅 재질(너른 땅에 쓸 것). 강이 없는 전장에는 discard가 없어 느려지지 않는다
func _build_bed(m: ShaderMaterial) -> ShaderMaterial:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xs := PackedFloat32Array()
	var x := -BED_X
	while x < BED_X + 0.01:
		xs.append(x)
		x += 2.0 if x >= -100.0 and x < 100.0 else 8.0
	var cols := 20
	for i in xs.size():
		var c := bed_z(xs[i])
		for j in cols + 1:
			var d := (float(j) / cols * 2.0 - 1.0) * BED_HALF
			st.set_uv(Vector2(xs[i], d))
			st.add_vertex(Vector3(xs[i], -bed_dip(xs[i], c + d), c + d))
	for i in xs.size() - 1:
		for j in cols:
			var a := i * (cols + 1) + j
			for q in [a, a + cols + 1, a + 1, a + 1, a + cols + 1, a + cols + 2]:
				st.add_index(q)
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# 자갈: 강바닥에 흩어진 잔돌
	var stone := StandardMaterial3D.new()
	stone.vertex_color_use_as_albedo = true
	stone.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	stone.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	stone.roughness = 0.25
	var rng := RandomNumberGenerator.new()
	rng.seed = 205
	for v in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _rock_mesh(v)
		mm.instance_count = 130
		for i in 130:
			var px := rng.randf_range(-110.0, 110.0)
			var pz := bed_z(px) + rng.randfn(0.0, BED_HALF * 0.42)
			var sc := rng.randf_range(0.10, 0.34) if rng.randf() < 0.9 else rng.randf_range(0.45, 0.8)
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc * rng.randf_range(0.9, 1.5), sc * rng.randf_range(0.4, 0.7), sc))
			mm.set_instance_transform(i, Transform3D(b, Vector3(px, ground_at(px, pz) - sc * 0.12, pz)))
		var ri := MultiMeshInstance3D.new()
		ri.multimesh = mm
		ri.material_override = stone
		add_child(ri)
	var far := m.duplicate() as ShaderMaterial
	var sh := Shader.new()
	sh.code = (m.shader as Shader).code.replace("//@bed", "if (bed_d < bed_half - 0.05 && abs(p.x) < %.1f) { discard; }" % BED_X)
	far.shader = sh
	_bed_mats = [far]
	return far


## 강 자리를 비운 땅 재질(날씨·흔적이 땅 재질의 값을 바꿀 때 함께 바꾼다)
var _bed_mats: Array = []

func set_ground(key: String, v: Variant) -> void:
	ground_material().set_shader_parameter(key, v)
	if key in ["snow", "wet"]:
		Works.mood(key, v)
	for q in _bed_mats:
		q.set_shader_parameter(key, v)


## 강 가운데 줄의 z
static func bed_z(x: float) -> float:
	return bed_c.x + bed_c.y * sin(x * bed_c.z + bed_c.w)


## 강바닥에서 파인 깊이(강 밖이면 0)
static func bed_dip(x: float, z: float) -> float:
	var d := absf(z - bed_z(x))
	return BED_DEEP * smoothstep(BED_HALF, BED_HALF * 0.4, d) if d < BED_HALF else 0.0


## 강바닥에 들어서 있는가(k = 반폭의 몇 할까지)
static func in_bed(p: Vector2, k: float = 0.92) -> bool:
	return bed_on and absf(p.y - bed_z(p.x)) < BED_HALF * k


## 마른 갈대밭: 두 군대 사이에 띠처럼 우거진다(blaze.gd가 그리고 태운다). 강과 함께 있지는 않다
static var reeds_on := false
static var fire = null              # 불타는 갈대밭(blaze.gd). 불길 속으로는 아무도 걸어 들어가지 않는다
static var ablaze := false          # 불길이 두 군대를 갈라놓은 동안 참
const REED_C := -21.0
const REED_HALF := 11.5


## 갈대밭 안인가. loose = 가장자리를 얼마나 넉넉히 볼지. 군데군데 빈터가 있다
static func in_reeds(p: Vector2, loose: float = 0.0) -> bool:
	if not reeds_on:
		return false
	var c := REED_C + sin(p.x * 0.11 + 1.3) * 1.5 + sin(p.x * 0.27 + 4.0) * 0.9
	if absf(p.y - c) > REED_HALF * (0.90 + 0.10 * sin(p.x * 0.19 + 2.0) + loose):
		return false
	return sin(p.x * 0.31 + p.y * 0.23) * sin(p.y * 0.37 - p.x * 0.13 + 2.0) < 0.84


## 대계의 자리(강바닥 또는 갈대밭)가 있는 전장인가 · 그 가운데 z · 너비의 반 · 그 안인가
static func trap_on() -> bool:
	return bed_on or reeds_on


static func trap_z(x: float) -> float:
	return bed_z(x) if bed_on else REED_C


static func trap_half() -> float:
	return BED_HALF if bed_on else REED_HALF


static func in_trap(p: Vector2) -> bool:
	return in_bed(p, 1.0) if bed_on else in_reeds(p)


## 불길 앞에서는 멈춘다. 이미 불길 속에 있으면 빠져나올 수 있다
static func fire_wall(p: Vector2, prev: Vector2) -> Vector2:
	return prev if ablaze and fire != null and fire.hot(p) > 0 and fire.hot(prev) == 0 else p


## 불어난 물은 걸어서 넘지 못한다: 있던 쪽 둑에 머물고, 물속에 있던 사람은 조금씩 기어 나온다
static func water_wall(p: Vector2, prev: Vector2, pad: float) -> Vector2:
	if not torrent or (surge.x - p.x) * surge.y < 0.0:
		return p
	var c := bed_z(p.x)
	var lim := BED_HALF * 0.86 + pad
	var was := prev.y - bed_z(prev.x)
	var side := 1.0 if was >= 0.0 else -1.0
	var off := (p.y - c) * side
	if off < lim:
		p.y = c + side * maxf(off, minf(lim, was * side + 0.3))
	return p


## 불어난 강이나 불길이 두 자리를 갈라놓았는가
static func parted(a: Vector2, b: Vector2) -> bool:
	if Bulwark.on and Bulwark.parted(a, b):
		return true
	return (torrent or ablaze) and (a.y > trap_z(a.x)) != (b.y > trap_z(b.x))


## 전장마다 강이 다르게 굽이친다(이름으로 정해 같은 땅은 늘 같은 강)
static func lay_bed(name: String, on: bool, reeds: bool = false) -> void:
	bed_on = on
	reeds_on = reeds and not on
	torrent = false
	ablaze = false
	fire = null
	surge = Vector2(1000.0, 1.0)
	var h := absi(name.hash())
	bed_c = Vector4(-24.0, 2.4 + float(h % 17) * 0.09, 0.030 + float(h / 17 % 13) * 0.0011, float(h / 211 % 628) * 0.01)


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
	if Bulwark.on and z < -76.2:
		return Bulwark.height(x, z)
	var up := 0.0
	if bed_on:
		var bd := absf(z - bed_c.x - bed_c.y * sin(x * bed_c.z + bed_c.w))
		if bd < BED_HALF:
			return -BED_DEEP * smoothstep(BED_HALF, BED_HALF * 0.4, bd)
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
static func camp_wall(p: Vector2, prev: Vector2, pad: float, flee := false) -> Vector2:
	if torrent:
		p = water_wall(p, prev, pad)
	if ablaze:
		p = fire_wall(p, prev)
	if Bulwark.on:
		var edge := Vista.MOAT_Z + Vista.MOAT_HALF + 1.2 + pad
		if moat and p.y < edge and p.y > Bulwark.Z + 0.5:
			if prev.y < edge and absf(prev.x) <= MOAT_GAP:
				p.x = clampf(p.x, -MOAT_GAP, MOAT_GAP)
			elif absf(p.x) > MOAT_GAP - pad:
				p.y = edge
		return Bulwark.walk(p, prev, pad)
	if layout == "siege":
		# 성벽: 문 돈대와 치는 앞으로 튀어나왔고, 달아나는 적은 문길로 들어간다
		var ax := absf(p.x)
		var front := 3.0 if ax > 17.0 else 3.9
		if absf(ax - 52.0) < 6.2:
			front = 5.4
		p.y = maxf(p.y, WALL_Z + front + pad if not flee or ax > 3.3 else WALL_Z - 9.0)
		var bank := Vista.MOAT_Z + Vista.MOAT_HALF + 1.2 + pad
		if moat and p.y < bank and p.y > WALL_Z + 2.0:
			if prev.y < bank and absf(prev.x) <= MOAT_GAP:
				p.x = clampf(p.x, -MOAT_GAP, MOAT_GAP)          # 이미 가운데 길 위에 있다
			elif absf(p.x) > MOAT_GAP - pad:
				p.y = bank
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


## 안개가 짙을수록(k 0~1) 산도 묻힌다. 낮은 앞산부터: 그대로 두면 안개에 묻힌 성이 짙은 산 앞에 오려 붙인 듯 떠 보인다
const HAZE := [[0.48, 0.64], [0.28, 0.86], [0.10, 0.92]]
func haze(k: float) -> void:
	for i in hills.size():
		hills[i].set_shader_parameter("fade", lerpf(HAZE[i][0], HAZE[i][1], smoothstep(0.0, 0.62, k)))


func _build_mountains() -> void:
	var sh: Shader = load("res://src/render/mountain.gdshader")
	# [반지름, 높이, 씨앗, 산 높이(0~1), 옅기(0=짙음, HAZE의 앞 값), 한 바퀴 산줄기 수, 먹빛(멀수록 푸르다), 능선의 거칠기, 소나무, 바위 결]
	# 앞의 두 겹은 낮다: 싸울 때의 카메라는 내려다보므로 하늘이 좁아, 높으면 능선이 화면 밖으로 나가고 회색 장막만 남는다
	var rings := [
		[330.0, 140.0, 1.3, 0.8, 0.48, 18.0, Color(0.215, 0.365, 0.490), 1.0, 0.0, 1.0],
		[265.0, 72.0, 4.1, 0.72, 0.28, 22.0, Color(0.140, 0.245, 0.310), 1.1, 0.75, 1.0],
		[205.0, 40.0, 7.7, 0.66, 0.10, 28.0, Color(0.120, 0.172, 0.165), 1.3, 1.0, 0.8],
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
		m.set_shader_parameter("ink_col", R[6])
		m.set_shader_parameter("rough", R[7])
		m.set_shader_parameter("tall", R[1])
		m.set_shader_parameter("pines", R[8])
		m.set_shader_parameter("crag", R[9])
		m.set_shader_parameter("aspect", float(R[1]) / (TAU * float(R[0])))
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


## 깃발 묶음(깃대 + 천). mark = 물들인 글자(Banner.OURS · THEIRS · PLAIN). 돌려줌: 천의 MultiMeshInstance3D(깃대는 바로 앞의 자식)
func make_flags(points: Array, color: Color, pole_h: float = 5.0, mark := -1.0) -> MultiMeshInstance3D:
	if mark < 0.0:
		mark = Banner.OURS if color.is_equal_approx(Game.ours) else Banner.THEIRS
	var poles := MultiMesh.new()
	poles.transform_format = MultiMesh.TRANSFORM_3D
	poles.mesh = Banner.mast(pole_h)
	poles.instance_count = points.size()
	var cloth := MultiMesh.new()
	cloth.transform_format = MultiMesh.TRANSFORM_3D
	cloth.use_colors = true
	cloth.use_custom_data = true
	if _flag_mesh == null:
		_flag_mesh = Banner.cloth(2.10, 1.50)
		_flag_mat = Banner.material(self, seals)
	cloth.mesh = _flag_mesh
	cloth.instance_count = points.size()
	for i in points.size():
		var p: Vector3 = points[i]
		poles.set_instance_transform(i, Transform3D(Basis(), p + Vector3(0, pole_h * 0.5, 0)))
		var b := Basis(Vector3.UP, randf_range(-0.5, 0.5) + PI * 0.15)
		cloth.set_instance_transform(i, Transform3D(b, p + Vector3(0, pole_h - 0.86, 0)))
		cloth.set_instance_color(i, color)
		cloth.set_instance_custom_data(i, Color(randf(), randf_range(-0.4, 0.4), mark, 0))
	var pi := MultiMeshInstance3D.new()
	pi.multimesh = poles
	pi.material_override = Banner.wood()
	add_child(pi)
	var ci := MultiMeshInstance3D.new()
	ci.multimesh = cloth
	ci.material_override = _flag_mat
	add_child(ci)
	return ci


## 선 깃발을 다른 군대의 것으로 바꾼다(정형: 조나라의 성벽에 한의 붉은 깃발)
static func turn_flag(cloth: MultiMesh, i: int, color: Color, mark: float) -> void:
	var c := cloth.get_instance_custom_data(i)
	cloth.set_instance_color(i, color)
	cloth.set_instance_custom_data(i, Color(c.r, c.g, mark, 0))


# ---------- 진영 ----------
## 적진: 언덕 위의 둥근 목책, 우리 쪽(남서)으로 난 원문
func _build_zhao_camp() -> void:
	var c := ZHAO_CAMP
	foe_camp = Camp.foe(self, tints[1], c, Vector2(-0.7071, 0.7071), RING_R, 0.22)
	foe_camp.raise()
	# 깃발: 목책 둘레와 진 안(막사는 비켜)
	var fpts := []
	for i in 24:
		var a := TAU * i / 24.0
		if absf(wrapf(a - deg_to_rad(135.0), -PI, PI)) < 0.22:
			continue
		var p := c + Vector3(cos(a), 0, sin(a)) * (RING_R - 1.2)
		p.y = mound_height(p)
		fpts.append(p)
	for i in 60:
		var p := c + Vector3(randf_range(-13, 13), 0, randf_range(-13, 13))
		if fpts.size() >= 46 or Vector2(p.x - c.x, p.z - c.z).length() > RING_R - 2.5:
			continue
		if foe_camp.tents.any(func(q: Vector3) -> bool: return Vector2(q.x - p.x, q.z - p.z).length() < 3.0):
			continue
		p.y = mound_height(p)
		fpts.append(p)
	zhao_flags = make_flags(fpts, Game.ZHAO, 5.5)


# ---------- 성벽(공성) ----------
## 다져 쌓은 흙 성벽과 가운데 성문 다락(rampart.gd). 적은 성문으로 나오고, 무너지면 성문으로 달아난다.
## at = 성문 앞면의 가운데(앞은 +z). 거록 · 팽성은 먼 곳에 제 나라의 성으로 세운다. 돌려주는 것은 성 위의 군사와 깃발
func _build_city_wall(at := Transform3D(Basis(), Vector3(0, 0, WALL_Z)), team: Color = tints[1], title := String(scape.get("hanja", "")), opt := {}) -> Dictionary:
	var c := Rampart.raise(self, at, team, title, {"men": 60, "seed": int(scape.get("seed", 7))}.merged(opt, true))
	c["cloth"] = make_flags(c.flags, team, 4.5)
	return c


## 문 안의 마당과 거리, 벽을 오르내리는 계단(bulwark.gd의 셈과 같은 자리)
func _build_inner_city() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(scape.get("seed", 7)) + 5
	Rampart.streets(self, Transform3D(Basis(), Vector3(0, 0, WALL_Z)), tint(true), rng, Rect2(-52, -96, 104, 66), Vector3(0, 0, -62), 1.0)
	var w := Works.new()
	var n := 18
	var dz := (Bulwark.STAIR_B - Bulwark.STAIR_A) / n
	w.ink(Works.ROCK.darkened(0.04), Works.STONE)
	for i in n:
		var h := Bulwark.TOP * (1.0 - (i + 0.5) / n)
		w.box(Vector3(0, 0, dz * (i + 0.5)), Vector3(2.9, h, absf(dz) + 0.02))
	w.ink(Works.MUD.darkened(0.06), Works.EARTH)
	for s in [-1.0, 1.0]:
		for i in 6:
			var h2 := Bulwark.TOP * (1.0 - i / 6.0)
			w.box(Vector3(s * 1.62, 0, dz * 3.0 * (i + 0.5)), Vector3(0.36, h2 + 0.5, absf(dz) * 3.0 + 0.02))
	var m := w.mesh()
	for s in [-1.0, 1.0]:
		Works.alone(self, m, Transform3D(Basis(), Vector3(s * Bulwark.STAIR, 0, Bulwark.STAIR_A)))
	# 벽 위에서 문루 앞길로 오르는 네 단
	var st := Works.new()
	st.ink(Works.ROCK.darkened(0.02), Works.STONE)
	for s in [-1.0, 1.0]:
		for i in 4:
			st.box(Vector3(s * (17.26 - 0.475 * i), Bulwark.TOP - 0.02, -85.1), Vector3(0.49, 0.35 * (i + 1), 1.3))
	Works.alone(self, st.mesh())


## 성을 가진 편(inside)과 치는 편의 색
static func tint(inside: bool) -> Color:
	return tints[Bulwark.held if inside else 1 - Bulwark.held]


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


# ---------- 우리 진 ----------
## 등 뒤가 강이면 강 건너에 진을 치고 배다리로 잇는다. 강을 앞에 둔 싸움이면 바로 뒤에. 정형의 배수진은 물가에 북과 깃발뿐
func _our_way() -> String:
	if layout == "":
		return "water"
	if layout == "defend":
		return "city"
	if layout == "ambush" or SPECIAL.has(layout) and not bed_on:
		return ""
	return "land" if bed_on else "bank"


func _build_han_camp() -> void:
	var way := _our_way()
	var fpts := []
	if way == "city":
		_build_home()
		return
	for i in 14:
		var x := -26.0 + i * 4.0
		if way == "land" and absf(x) < 9.0:
			continue
		fpts.append(Vector3(x, 0, HAN_CAMP.z + (3.5 if way == "land" else 0.25) + randf_range(-0.4, 0.4)))
	han_flags = make_flags(fpts, Game.ours if Bulwark.held == 1 else tints[1], 5.0)
	our_camp = Camp.ours(self, tints[0 if Bulwark.held == 1 else 1], way)
	our_camp.raise()
	if way in ["bank", "land"]:
		porters = People.new()
		add_child(porters, false, Node.INTERNAL_MODE_BACK)
		if way == "bank":
			# 강 건너의 진 0.1 · 배다리의 널 0.75 · 양 끝은 비스듬한 널(camp.gd의 _bridge)
			porters.deck = func(_x: float, z: float) -> float:
				var e := absf(z - 22.0)
				return lerpf(0.75, 0.0, smoothstep(7.7, 9.6, e)) + (0.10 * smoothstep(7.7, 9.6, e) if z > 22.0 else 0.0)
		porters.setup(self, our_camp.base_of(way), 9)
		porters.camp(way == "bank")


const SIEGE_CAMP := Vector3(16.0, 0, -124.0)      # 지키는 싸움: 쳐들어온 적의 진

## 지키는 싸움의 등 뒤: 우리 성과 문 앞의 살림. 싸움터 너머에는 에우러 온 적의 진
func _build_home() -> void:
	var at := Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, HOME_Z))
	home = _build_city_wall(at, tints[0], String(scape.get("hanja", "")), {"men": 22, "half": 110.0})
	var rng := RandomNumberGenerator.new()
	rng.seed = int(scape.get("seed", 7)) + 5
	Rampart.streets(self, at, tints[0], rng, Rect2(-46.0, -78.0, 92.0, 64.0), Vector3(21.0, 0, -44.0), 1.2)
	our_camp = Camp.new(self, tints[0], at)
	our_camp.front()
	var fpts := []
	for i in 10:
		var x := (11.0 + (i / 2) * 5.6) * (1.0 if i % 2 == 0 else -1.0)
		fpts.append(Vector3(x, 0, HOME_Z - 13.0 + randf_range(-0.4, 0.4)))
	han_flags = make_flags(fpts, Game.ours, 5.0)
	our_camp.raise()
	foe_camp = Camp.siege(self, tints[1], SIEGE_CAMP)
	foe_camp.raise()
	fpts = []
	for i in 14:
		fpts.append(SIEGE_CAMP + Vector3((6.6 + (i / 2) * 7.4) * (1.0 if i % 2 == 0 else -1.0), 0, 11.0 - 0.7 * (i / 2)))
	make_flags(fpts, tints[1], 5.5)


## 싸움을 여는 그림이 차례로 바라볼 곳들 [카메라 자리, 바라보는 곳, 머무는 초]. 그다음에 우리 군대 뒤로 날아온다.
## 지키는 싸움이면 성벽 위에서 싸움터를 내다보고, 치는 싸움이면 성문으로 뛰어드는 백성 → 그 땅의 명물
func opening() -> Array:
	if not home.is_empty():
		return [[Vector3(-22.6, 2.2, HOME_Z - 13.2), Vector3(-8.2, 2.4, HOME_Z - 3.0), 1.4], [Vector3(25.5, 12.3, HOME_Z + 6.6), Vector3(9.0, 2.0, -26.0), 0.6]]
	var seen: Array = vista.shot() if vista != null else []
	var out := []
	if layout == "siege":
		out.append([Vector3(9.4, 2.7, WALL_Z + 27.0), Vector3(-1.6, 3.7, WALL_Z), 1.4])
	if not seen.is_empty():
		out.append([seen[0], seen[1], 0.9 if out.is_empty() else 0.6])
	return out


# ---------- 갈대와 바위 ----------
func _build_reeds() -> void:
	if layout == "defend" and not bed_on:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _reed_mesh()
	var pts := []
	for i in 2600:
		var x := randf_range(-150, 150)
		var side := -1.0 if randf() < 0.6 else 1.0
		var z := RIVER_Z + side * (7.0 + absf(randfn(0.0, 1.6)))
		if bed_on:
			# 가로지르는 강의 두 둑: 싸움이 벌어지는 가운데는 성글게
			if absf(x) < 34.0 and randf() < 0.72:
				continue
			z = bed_z(x) + side * (BED_HALF - 0.7 + absf(randfn(0.0, 1.5)))
		if extra != null and extra.has_method("bare") and extra.bare(Vector2(x, z)):
			continue
		pts.append(Vector3(x, ground_at(x, z) if bed_on else 0.0, z))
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
	mat.vertex_color_is_srgb = true
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.roughness = 1.0
	var way := _our_way()
	for v in 3:
		var pts := []
		for i in 40:
			var p := Vector3(randf_range(-130, 130), 0, randf_range(-160, 60))
			if way == "city" and p.z < -100.0 or absf(p.z - RIVER_Z) < 9.0 or in_bed(Vector2(p.x, p.z), 1.15) or in_reeds(Vector2(p.x, p.z), 0.15) or Vista.held(_holds, p) or Camp.held(way, p):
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
	var tall := PackedFloat32Array()
	var tries := 0
	# 풀은 무리 지어 자란다: 우거진 데와 맨땅이 갈마든다
	var patch := FastNoiseLite.new()
	patch.seed = 77
	patch.frequency = 0.042
	var way := _our_way()
	while pts.size() < 14000 and tries < 90000:
		tries += 1
		var p := Vector3(randf_range(-115, 115), 0, randf_range(-150, 48))
		var lush := smoothstep(-0.30, 0.42, patch.get_noise_2d(p.x, p.z) + randf_range(-0.10, 0.10))
		if randf() > 0.10 + 0.90 * lush * lush:
			continue
		if absf(p.z - RIVER_Z) < 8.2 and not bed_on and not layout in DRY or in_bed(Vector2(p.x, p.z), 0.97) or in_reeds(Vector2(p.x, p.z)):
			continue
		if Vector2(p.x - ZHAO_CAMP.x, p.z - ZHAO_CAMP.z).length() < RING_R + 1.0 or on_road(p) or Vista.held(_holds, p):
			continue
		if layout == "siege" and (p.z < WALL_Z + 2.0 or absf(p.x) < 4.6 and p.z < WALL_Z + 14.0):
			continue
		if Vector2((p.x - HAN_CAMP.x) * 0.5, p.z - HAN_CAMP.z).length() < 9.0:
			continue
		var trampled := p.z > -6.0 and p.z < 18.0 and absf(p.x) < 40.0
		if trampled and randf() < 0.55 or p.z > 20.0 and Camp.held(way, p):
			continue
		p.y = ground_at(p.x, p.z)
		pts.append(p)
		tall.append(lush)
	var sown := pts.size()
	# 싸움터 가운데의 풀숲: 여남은 포기씩 모여 선다. 제 주사위를 써서 싸움의 우연을 건드리지 않는다
	var own := RandomNumberGenerator.new()
	own.seed = 9091
	for g in 230:
		var c := Vector3(own.randf_range(-70, 70), 0, own.randf_range(-105, 14))
		for k in own.randi_range(9, 24):
			var p := c + Vector3(own.randfn(0.0, 1.0), 0, own.randfn(0.0, 0.55))
			if absf(p.z - RIVER_Z) < 8.2 or in_bed(Vector2(p.x, p.z), 0.97) or in_reeds(Vector2(p.x, p.z)) or on_road(p) or Vista.held(_holds, p) or Camp.held(way, p):
				continue
			if Vector2(p.x - ZHAO_CAMP.x, p.z - ZHAO_CAMP.z).length() < RING_R + 1.0 or layout == "siege" and p.z < WALL_Z + 14.0:
				continue
			p.y = ground_at(p.x, p.z)
			pts.append(p)
	mm.instance_count = pts.size()
	for i in range(sown, pts.size()):
		var sc := own.randf_range(0.55, 1.05)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, own.randf() * TAU).scaled(Vector3(sc, sc * own.randf_range(1.0, 1.5), sc)), pts[i]))
		mm.set_instance_custom_data(i, Color(own.randf() * 0.6, own.randf(), 0, 0))
	for i in sown:
		var sc := randf_range(0.62, 1.12) * lerpf(0.72, 1.45, tall[i])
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
## 전장 가장자리와 산기슭의 나무(trees.gd): 두세 그루씩 모여 선다. 가운데 싸움터는 비운다.
func _build_trees() -> void:
	var bark: Material = Trees.bark_material()
	var leaf: Material = Trees.leaf_material()
	var rr := RandomNumberGenerator.new()
	rr.seed = 5150
	var spots := [[], [], []]
	var way := _our_way()
	for i in 96:
		var c := Vector3(rr.randf_range(-165, 165), 0, rr.randf_range(-190, 70))
		var v: int = [0, 0, 0, 1, 2][rr.randi() % 5]
		for k in rr.randi_range(1, 3):
			var p := c + Vector3(rr.randf_range(-6.5, 6.5), 0, rr.randf_range(-6.5, 6.5)) * float(mini(k, 1))
			if absf(p.z - RIVER_Z) < 10.0 or on_road(p) or Vista.held(_holds, p) or Camp.held(way, p):
				continue
			if way == "city" and absf(p.x - SIEGE_CAMP.x) < 64.0 and absf(p.z - SIEGE_CAMP.z) < 24.0:
				continue
			if absf(p.x) < 62.0 and p.z > -125.0 and p.z < 40.0:
				continue
			if Vector2(p.x - ZHAO_CAMP.x, p.z - ZHAO_CAMP.z).length() < MOUND_R.x + 8.0:
				continue
			p.y = ground_at(p.x, p.z)
			spots[v].append([p, rr.randf_range(0.75, 1.3) * (0.72 if k > 0 else 1.0), rr.randf() * TAU, rr.randf_range(0.94, 1.1)])
	for v in 3:
		for part in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = Trees.build(v)[part]
			mm.instance_count = spots[v].size()
			for i in spots[v].size():
				var q: Array = spots[v][i]
				mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, q[2]).scaled(Vector3(q[1], q[1] * q[3], q[1])), q[0]))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = bark if part == 0 else leaf
			add_child(mi)


