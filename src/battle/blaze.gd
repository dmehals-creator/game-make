extends Node3D
## 마른 갈대밭과 그 불: 두 군대 사이에 띠처럼 우거진 갈대에 불이 붙어 바람을 타고 번진다.
## 누가 타는지는 grand.gd가 셈하고, 여기는 갈대·번지는 칸·불꽃·연기의 그림만.

const Battlefield = preload("res://src/battle/battlefield.gd")
const Fx = preload("res://src/battle/fx.gd")

enum { BARE, REED, FIRE, ASH }
const CELL := 3.0
const NX := 34
const NZ := 9
const X0 := -51.0
const BURN_SEC := 7.5              # 한 칸이 활활 타는 시간
const HOT_SEC := 5.0               # 꺼진 뒤에도 뜨거워 들어갈 수 없는 시간
const PER := 2                     # 칸마다 불꽃 몇 폭
const LAMPS := 5

var cell := PackedByteArray()
var age := PackedFloat32Array()    # 그 상태가 된 지 몇 초
var heat := PackedFloat32Array()   # 옆 칸의 불에 데워진 만큼(1이 되면 붙는다)
var wind := Vector2(0.0, 0.0)      # 바람(m/s쯤): 불이 번지는 쪽
var _roll := 0.0                   # 갈대밭을 지나는 물결의 자리
var lit := 0                       # 지금 타는 칸
var burnt := 0                     # 다 탄 칸
var _z0 := -34.5
var _mm: MultiMesh                 # 갈대
var _rmat: ShaderMaterial
var _map: Image                    # 칸마다 불의 세기(r)와 재(g): 갈대 셰이더가 읽는다
var _tex: ImageTexture
var _flames: MultiMesh
var _fl := PackedFloat32Array()    # 불꽃 하나에 [x, z, 크기, 난수]
var _fmat: ShaderMaterial
var _smoke: CPUParticles3D
var _sparks: CPUParticles3D
var _lamps := []
var _t := 0.0
var _dirty := false
var _birds: MultiMesh = null
var _bird := []                    # 새 한 마리에 [각도, 반지름, 높이, 도는 빠르기]
var _bird_node: Node3D = null
var _bird_t := 0.0
var _flee_t := -1.0


func _ready() -> void:
	_z0 = Battlefield.REED_C - NZ * CELL * 0.5
	var n := NX * NZ
	cell.resize(n)
	age.resize(n)
	heat.resize(n)
	for i in n:
		cell[i] = REED if Battlefield.in_reeds(_mid(i)) else BARE
	_map = Image.create(NX, NZ, false, Image.FORMAT_RG8)
	_tex = ImageTexture.create_from_image(_map)
	_build_reeds()
	_build_fire()


func _mid(i: int) -> Vector2:
	return Vector2(X0 + (i % NX + 0.5) * CELL, _z0 + (i / NX + 0.5) * CELL)


func at(p: Vector2) -> int:
	var x := int(floorf((p.x - X0) / CELL))
	var z := int(floorf((p.y - _z0) / CELL))
	return z * NX + x if x >= 0 and x < NX and z >= 0 and z < NZ else -1


## 이 자리가 타는가: 0 아님 · 1 활활 · 2 막 꺼져 뜨겁다
func hot(p: Vector2) -> int:
	var i := at(p)
	if i < 0:
		return 0
	if cell[i] == FIRE:
		return 1 if age[i] > 0.2 else 0
	return 2 if cell[i] == ASH and age[i] < HOT_SEC else 0


# ---------- 새 떼 ----------
## 갈대밭에 누가 숨어 있으면 새들이 내려앉지 못하고 맴돈다. on = false면 흩어져 날아간다
func flock(on: bool) -> void:
	if on and _birds == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for sx in [-1.0, 1.0]:
			for p in [Vector3(0, 0, -0.34), Vector3(sx * 0.62, 0, 0.10), Vector3(0, 0, 0.22)]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(absf(p.x) / 0.62, 0.0))
				st.add_vertex(p)
		_birds = MultiMesh.new()
		_birds.transform_format = MultiMesh.TRANSFORM_3D
		_birds.use_custom_data = true
		_birds.mesh = st.commit()
		_birds.instance_count = 30
		for i in 30:
			_birds.set_instance_custom_data(i, Color(randf(), randf(), randf(), 0))
			_bird.append([randf() * TAU, randf_range(4.0, 17.0), randf_range(6.5, 12.0), randf_range(0.42, 0.75) * (1.0 if i % 5 else -1.0)])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = _birds
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
void vertex() {
	float f = sin(TIME * (9.0 + INSTANCE_CUSTOM.y * 4.0) + INSTANCE_CUSTOM.x * 6.28);
	VERTEX.y += UV.x * (0.10 + f * 0.36);
}
void fragment() { ALBEDO = vec3(0.05, 0.047, 0.045); ROUGHNESS = 0.25; }
"""
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-90, 0, -90), Vector3(180, 60, 140))
		add_child(mi)
		_bird_node = mi
	_flee_t = -1.0 if on else 0.0
	if not on and _birds != null:
		Game.sfx("arrows", -8.0, 1.7)


func _process(delta: float) -> void:
	if _birds == null or _flee_t > 7.0:
		return
	_bird_t += delta
	if _flee_t >= 0.0:
		_flee_t += delta
		_bird_node.visible = _flee_t < 7.0
	var away := maxf(_flee_t, 0.0)
	for i in _bird.size():
		var b: Array = _bird[i]
		var a: float = b[0] + _bird_t * b[3]
		var r: float = b[1] + away * (7.0 + 6.0 * absf(b[3]))
		var y: float = b[2] + sin(_bird_t * 0.8 + b[0] * 3.0) * 0.9 + away * 3.4
		var at := Vector3(4.0 + cos(a) * r * 1.5, y, Battlefield.REED_C + sin(a) * r * 0.8)
		var go := Vector3(-sin(a) * 1.5, 0.12 if away <= 0.0 else 0.5, cos(a) * 0.8) * signf(b[3])
		if away > 0.0:
			go += Vector3(cos(a) * 1.5, 0.4, sin(a) * 0.8) * minf(1.0, away)
		_birds.set_instance_transform(i, Transform3D(Basis.looking_at(go.normalized(), Vector3.UP), at))


# ---------- 갈대 ----------
func _build_reeds() -> void:
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = _clump()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var pts := []
	for i in 21000:
		var p := Vector2(rng.randf_range(X0 - 26.0, -X0 + 26.0), rng.randf_range(_z0 - 3.0, _z0 + NZ * CELL + 3.0))
		if Battlefield.in_reeds(p, rng.randf_range(-0.10, 0.16)):
			pts.append(p)
	pts.resize(mini(pts.size(), 5400))
	_mm.instance_count = pts.size()
	for i in pts.size():
		var p: Vector2 = pts[i]
		var s := rng.randf_range(0.82, 1.24)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.58, 0.80), s))          # 허리에서 가슴께: 사람의 키를 넘으면 그 속의 싸움이 보이지 않는다
		_mm.set_instance_transform(i, Transform3D(b, Vector3(p.x, Battlefield.ground_at(p.x, p.y) - 0.03, p.y)))
		_mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	_rmat = ShaderMaterial.new()
	_rmat.shader = _reed_shader()
	_rmat.set_shader_parameter("fire_map", _tex)
	_rmat.set_shader_parameter("fire_rect", Vector4(X0, _z0, NX * CELL, NZ * CELL))
	mi.material_override = _rmat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 3.0
	add_child(mi)


## 갈대 한 무더기: 곧은 줄기 다섯, 늘어진 잎, 한쪽으로 쏠린 이삭. UV.y = 높이, COLOR = 색
func _clump() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var put := func(pts: Array, cols: Array, plume: Array = []) -> void:
		for k in pts.size():
			st.set_normal(Vector3.UP)
			st.set_color(cols[k])
			st.set_uv(Vector2(0.5, clampf((pts[k] as Vector3).y / 2.2, 0.0, 1.0)))
			st.set_uv2(plume[k] if not plume.is_empty() else Vector2(-1.0, 0.0))
			st.add_vertex(pts[k])
	var stem := Color(0.50, 0.41, 0.25)
	var leaf := Color(0.72, 0.60, 0.36)
	var ear := Color(0.90, 0.80, 0.61)
	for i in 5:
		var a := TAU * i / 5.0 + rng.randf_range(-0.5, 0.5)
		var root := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.04, 0.30)
		var h := rng.randf_range(1.55, 2.2)
		var lean := Vector3(rng.randf_range(-0.12, 0.30), 0, rng.randf_range(-0.16, 0.16))
		var side := Vector3(-sin(a), 0, cos(a))
		var top := root + lean + Vector3(0, h, 0)
		put.call([root - side * 0.017, root + side * 0.017, top], [stem.darkened(0.25), stem.darkened(0.25), stem])
		for q in 2:
			var y: float = h * (0.34 + 0.27 * q)
			var b := a + 2.1 * (q + 1) + rng.randf_range(-0.4, 0.4)
			var d := Vector3(cos(b), 0, sin(b))
			var w := Vector3(-d.z, 0, d.x) * 0.028
			var o := root + lean * (y / h) + Vector3(0, y, 0)
			var m := o + d * 0.30 + Vector3(0, 0.26, 0)
			var e := o + d * 0.66 + Vector3(0, 0.02, 0)
			put.call([o, m - w, m + w, m - w, e, m + w], [leaf.darkened(0.2), leaf, leaf, leaf, leaf.lightened(0.08), leaf])
		# 이삭: 바람 쪽으로 고개 숙인 깃털(가까이서는 가닥가닥 갈라진다 — 셰이더의 plume)
		var n := top + Vector3(0.12, 0.17, 0.02)
		var f := top + Vector3(0.46, 0.10, 0.06)
		var u := Vector3(-0.35, 0.8, 0.45).normalized() * 0.078
		put.call([top, n - u, n + u, n - u, f, n + u], [ear.darkened(0.2), ear.darkened(0.07), ear, ear.darkened(0.07), ear, ear],
			[Vector2(0.0, 0.0), Vector2(0.38, -1.0), Vector2(0.38, 1.0), Vector2(0.38, -1.0), Vector2(1.0, 0.0), Vector2(0.38, 1.0)])
	return st.commit()


func _reed_shader() -> Shader:
	var s := Shader.new()
	s.code = """
// 마른 갈대: 바람이 지나가는 물결을 따라 눕고, 밟히면 쓰러지고, 불이 붙으면 끝부터 벌겋게 타서 그루터기만 남는다
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform vec2 wind = vec2(1.0, 0.2);
uniform float roll_t = 0.0;         // 물결이 지나온 만큼(blow가 쌓는다)
uniform float sway = 1.0;           // 흔들림의 크기
uniform sampler2D scar : hint_default_transparent, filter_linear, repeat_disable;
uniform vec4 scar_rect = vec4(-64.0, -112.0, 128.0, 128.0);
uniform sampler2D fire_map : hint_default_black, filter_linear, repeat_disable;
uniform vec4 fire_rect;
uniform float snow = 0.0;
uniform float wet = 0.0;
uniform vec3 hero = vec3(0.0, -100.0, 0.0);
varying float v_h;
varying vec2 v_ear;
varying float v_far;
varying vec2 v_fire;
varying float v_tone;
void vertex() {
	v_h = UV.y;
	vec3 wp = MODEL_MATRIX[3].xyz;
	vec2 fuv = (wp.xz - fire_rect.xy) / fire_rect.zw;
	vec2 fm = textureLod(fire_map, clamp(fuv, 0.0, 1.0), 0.0).rg * step(-0.02, fuv.x) * step(fuv.x, 1.02);
	vec2 suv = (wp.xz - scar_rect.xy) / scar_rect.zw;
	float trod = textureLod(scar, clamp(suv, 0.0, 1.0), 0.0).r;
	float h2 = UV.y * UV.y;
	float sp = length(wind);
	vec2 wd = wind / max(sp, 0.001);
	// 바람 쪽으로 지긋이 누운 채, 물결이 천천히 지나간다. 물결이 간 만큼(roll_t)은 밖에서 셈한다:
	// 시간에 바람의 세기를 곱하거나 도는 바람의 쪽으로 물결을 놓으면, 바람이 바뀔 때마다 물결이 건너뛰어 싸움이 길어질수록 미친 듯이 떤다
	float roll = sin(roll_t - dot(wp.xz, vec2(0.93, 0.37)) * 0.17 + INSTANCE_CUSTOM.y * 0.9) * 0.5 + 0.5;
	float shake = sin(TIME * 1.7 + INSTANCE_CUSTOM.x * 6.28) * 0.012;
	vec3 push = vec3(wd.x, 0.0, wd.y) * (0.02 + sp * 0.030 + (0.05 + sp * 0.012) * roll + shake) * h2 * sway;
	mat3 m = mat3(MODEL_MATRIX);
	VERTEX += transpose(m) * push / dot(m[0], m[0]);
	VERTEX.y -= length(push) * 0.35 * h2;
	// 영웅의 곁과 카메라 앞은 갈대가 누워 길이 트인다(영웅이 가려지지 않게)
	vec2 eye = CAMERA_POSITION_WORLD.xz;
	vec2 to = hero.xz - eye;
	float along = clamp(dot(wp.xz - eye, to) / max(dot(to, to), 0.01), -0.4, 1.0);
	float gap = length(wp.xz - eye - to * along);
	float lane = (1.0 - smoothstep(1.2, 4.0, gap)) * step(-50.0, hero.y) * (1.0 - smoothstep(6.0, 10.0, CAMERA_POSITION_WORLD.y - hero.y));
	// 밟히면 옆으로 쓰러진다
	float down = max(smoothstep(0.07, 0.42, trod) * 0.86, lane * 0.80);
	float a = INSTANCE_CUSTOM.x * 6.2831;
	VERTEX.xz += vec2(cos(a), sin(a)) * down * VERTEX.y * 0.75;
	VERTEX.y *= 1.0 - down;
	// 다 타면 그루터기
	VERTEX.y *= mix(1.0, 0.10 + 0.10 * INSTANCE_CUSTOM.y, smoothstep(0.25, 0.95, fm.g));
	v_fire = fm;
	v_tone = INSTANCE_CUSTOM.y;
	v_ear = UV2;
	v_far = distance(wp, CAMERA_POSITION_WORLD);
	NORMAL = normalize(vec3(0.0, 1.0, 0.0));
}
void fragment() {
	// 이삭은 가까이서 보면 가운데 줄기에서 비스듬히 뻗은 털이다
	float hair = 0.0;
	if (v_ear.x >= 0.0) {
		float w = abs(v_ear.y);
		hair = abs(fract(v_ear.x * 13.0 - w * 1.9 + v_tone * 3.0) - 0.5) * 2.0;
		float cut = w * mix(1.25, 0.0, smoothstep(9.0, 26.0, v_far));
		if (w > 0.16 && hair < cut)
			discard;
	}
	vec3 c = COLOR.rgb * mix(0.40, 1.06, smoothstep(0.0, 0.85, v_h)) * mix(0.86, 1.08, v_tone);
	if (v_ear.x >= 0.0)          // 무더기마다 희고 누름이 달라야 멀리서 눈밭처럼 뭉치지 않는다
		c *= mix(0.80, 1.0, max(hair, smoothstep(9.0, 26.0, v_far))) * mix(0.62, 1.10, v_tone);
	// 눈: 이삭과 잎 끝에만 얹힌다. 온통 희면 눈밭과 한 덩어리가 되어 그 속의 군사가 보이지 않는다
	c *= mix(vec3(1.0), vec3(0.46, 0.30, 0.13), snow);          // 짙고 누른 짚빛: 채도가 낮으면 후처리가 종이빛으로 되돌린다
	c = mix(c, vec3(0.84, 0.86, 0.89), snow * smoothstep(0.40, 0.72, v_h) * mix(0.03, 0.30, step(0.78, v_tone)));
	c *= 1.0 - wet * 0.28;
	c = mix(c, vec3(0.045, 0.038, 0.034), clamp(v_fire.g * 1.15 + v_fire.r * 0.55, 0.0, 1.0));
	// 뒷면도 하늘을 보게(뒤집힌 법선이면 잿빛으로 죽는다). 조금만 어둡게
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		c *= 0.80;
	}
	ALBEDO = c;
	// 타들어 가는 끝
	EMISSION = mix(vec3(0.75, 0.16, 0.03), vec3(1.0, 0.62, 0.18), v_h) * v_fire.r * (1.0 - v_fire.g) * smoothstep(0.15, 0.8, v_h + v_fire.r * 0.4) * 1.1;
	ROUGHNESS = 0.25;
}
"""
	return s


## 날씨와 흔적: 눈 · 비에 젖음 · 밟힌 자국 그림
func shade(snow: float, wet: float, scar: Texture2D) -> void:
	_rmat.set_shader_parameter("snow", snow)
	_rmat.set_shader_parameter("wet", wet)
	if scar != null:
		_rmat.set_shader_parameter("scar", scar)


## 영웅이 선 자리: 그 둘레와 카메라 앞의 갈대를 눕힌다
func part(at: Vector3) -> void:
	_rmat.set_shader_parameter("hero", at)


## 바람을 바꾼다: 갈대와 풀이 눕는 쪽, 연기가 흐르는 쪽
func blow(w: Vector2, delta := 0.0) -> void:
	wind = w
	_roll += delta * (0.50 + w.length() * 0.05)          # 물결 하나가 지나는 데 일고여덟 초
	_rmat.set_shader_parameter("wind", w)
	_rmat.set_shader_parameter("roll_t", _roll)
	if _smoke != null:
		_fmat.set_shader_parameter("wind", w)
		_smoke.gravity = Vector3(w.x * 0.62, 0.30, w.y * 0.62)
		_sparks.gravity = Vector3(w.x * 1.1, 1.0, w.y * 1.1)


# ---------- 불 ----------
func _build_fire() -> void:
	_flames = MultiMesh.new()
	_flames.transform_format = MultiMesh.TRANSFORM_3D
	_flames.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(1.7, 1.25)
	q.center_offset = Vector3(0, 0.6, 0)
	q.subdivide_depth = 5
	_flames.mesh = q
	var n := NX * NZ * PER
	_flames.instance_count = n
	for i in n:
		var c := _mid(i / PER)
		_fl.append_array([c.x + randf_range(-1.5, 1.5), c.y + randf_range(-1.5, 1.5), randf_range(2.9, 4.9), randf()])
		_flames.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -60, 0)))
		_flames.set_instance_custom_data(i, Color(0, 0, 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _flames
	_fmat = ShaderMaterial.new()
	_fmat.shader = _flame_shader()
	_fmat.render_priority = Fx.PRIO + 1
	mi.material_override = _fmat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-70, -2, -60), Vector3(140, 14, 70))
	add_child(mi)
	var sm := ShaderMaterial.new()
	sm.shader = _smoke_shader()
	sm.render_priority = Fx.PRIO
	_smoke = _puffs(210, 5.0, Vector2(2.6, 5.0), 4.6, sm, Vector2(2.1, 2.1), 11.0)
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.55))
	sc.add_point(Vector2(0.35, 1.25))
	sc.add_point(Vector2(1.0, 2.5))
	_smoke.scale_amount_curve = sc
	var g := Gradient.new()
	g.set_color(0, Color(2.4, 1.6, 0.62, 1.0))
	g.set_color(1, Color(1.1, 0.25, 0.05, 0.0))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.render_priority = Fx.PRIO + 2
	Fx.ember_look(m)
	_sparks = _puffs(170, 2.3, Vector2(0.6, 1.5), 6.5, m, Vector2(0.12, 0.12), 30.0)
	_sparks.color_ramp = g
	for i in LAMPS:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.56, 0.24)
		l.light_energy = 0.0
		l.omni_range = 24.0
		l.omni_attenuation = 1.1
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		_lamps.append(l)


## 불의 벽: 폭마다 넓은 불길 하나. 위로 흐르는 결이 혓바닥을 갉아 내고, 바람 쪽으로 눕는다.
## INSTANCE_CUSTOM = 세기 · (안 씀) · 앞줄인 정도 · 난수
func _flame_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, shadows_disabled;
uniform vec2 wind = vec2(0.0);
varying float v_k;
varying float v_front;
varying float v_seed;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() {
	v_k = INSTANCE_CUSTOM.x;
	v_front = INSTANCE_CUSTOM.z;
	v_seed = INSTANCE_CUSTOM.w;
	vec3 at = MODEL_MATRIX[3].xyz;
	float sc = length(MODEL_MATRIX[1].xyz);
	vec3 to = normalize(vec3(CAMERA_POSITION_WORLD.x - at.x, 0.0001, CAMERA_POSITION_WORLD.z - at.z));
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), to));
	float up = max(VERTEX.y, 0.0) * sc;
	vec3 w = at + side * VERTEX.x * sc + vec3(0.0, VERTEX.y * sc, 0.0);
	w.xz += wind * 0.042 * pow(up, 1.35);
	w.y -= length(wind) * 0.012 * up * up * 0.5;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
}
void fragment() {
	float y = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 2.0;
	float t = TIME * (0.85 + 0.3 * v_seed);
	float s = v_seed * 57.0;
	// 불길의 높이: 넓게 일렁인다
	float top = (0.50 + 0.50 * n(vec2(x * 1.5 + s, t * 0.9))) * v_k * (1.0 - pow(abs(x), 3.2) * 0.9);
	float yy = y / max(top, 0.02);
	// 위로 길게 흐르는 결: 높이 오를수록 옆으로 휘어 혀처럼 날름거린다
	float bend = (n(vec2(x * 1.1 + s, y * 1.5 - t * 1.3)) - 0.5) * 1.5 + sin(y * 6.0 - t * 3.4 + s) * 0.16;
	vec2 q = vec2((x + bend * y) * 3.9 + s, y * 1.25 - t * 1.55);
	float tongue = n(q) * 0.72 + n(vec2(q.x * 2.3, q.y * 1.7) + 5.0) * 0.28;
	float b = (1.0 - yy) * 0.92 + (tongue - 0.60) * 1.75 * smoothstep(0.0, 0.42, yy);
	b -= smoothstep(0.10, 0.0, y + (n(vec2(x * 7.0 + s, 1.0)) - 0.5) * 0.10) * 0.8;      // 밑동은 갈대 사이로 스러진다
	b -= smoothstep(0.70, 0.99, y + (n(vec2(x * 4.0 + s, t * 2.0)) - 0.5) * 0.26) * 1.5;      // 폭의 맨 위에서 싹둑 잘리지 않고 뾰족하게 스러진다
	float e = fwidth(b) + 0.004;
	// 붓결: 색의 경계가 결을 따라 갈라진다
	float dry = (n(vec2(q.x * 5.0, q.y * 1.4)) - 0.5) * 0.17;
	vec3 c = vec3(0.15, 0.022, 0.016);
	c = mix(c, vec3(0.62, 0.080, 0.030), smoothstep(0.045 - e, 0.045 + e, b));
	c = mix(c, vec3(0.86, 0.225, 0.045), smoothstep(0.17 - e, 0.20 + e, b + dry * 0.6));
	c = mix(c, vec3(0.97, 0.46, 0.10), smoothstep(0.39 - e, 0.45 + e, b + dry));
	c = mix(c, vec3(1.0, 0.76, 0.33), smoothstep(0.62 - e, 0.70 + e, b + dry));
	c = mix(c, vec3(1.0, 0.92, 0.66), smoothstep(0.86, 0.98, b + dry) * v_front);
	c *= mix(0.72, 1.0, smoothstep(0.0, 0.22, y));
	// 속불은 1을 넘게 밝다: 번짐(battlefield.gd의 glow)이 붙어 불이 스스로 빛나 보인다
	float core = smoothstep(0.34, 0.92, b + dry * 0.5) * smoothstep(0.02, 0.20, y);
	c = mix(c, vec3(1.0, 0.70, 0.27), core * 0.34) * (1.0 + 0.95 * core);
	ALBEDO = c;
	float a = smoothstep(-e, e, b);
	if (a < 0.08) discard;
	ALPHA = a;
}
"""
	return s


## 짙은 연기: 먹 덩어리가 겹겹이 뭉게뭉게. 밑동은 불빛을 받아 벌겋다
func _smoke_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
varying float v_life;
varying float v_seed;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() {
	v_life = INSTANCE_CUSTOM.y;
	v_seed = fract(float(INSTANCE_ID) * 0.618034);
	vec3 at = MODEL_MATRIX[3].xyz;
	float sc = length(MODEL_MATRIX[1].xyz);
	vec3 to = normalize(CAMERA_POSITION_WORLD - at);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), to));
	vec3 up = cross(to, side);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side * sc, 0.0), vec4(up * sc, 0.0), vec4(to * sc, 0.0), vec4(at, 1.0));
}
void fragment() {
	vec2 c = (UV - 0.5) * 2.0;
	float d = length(c);
	vec2 q = UV * 2.7 + vec2(v_seed * 31.0, v_seed * 17.0 + v_life * 1.1);
	q += (vec2(n(q * 0.7), n(q * 0.7 + 9.0)) - 0.5) * 0.9;
	float nz = n(q) * 0.55 + n(q * 2.1) * 0.30 + n(q * 4.6) * 0.15;
	float b = 1.0 - d * 1.15 + (nz - 0.5) * 1.5 - v_life * 0.22 - smoothstep(0.72, 1.0, d) * 0.7;
	// 덩어리마다 위쪽은 옅고 아래쪽은 짙다
	float lit = smoothstep(-0.5, 0.75, -c.y * 0.55 + (nz - 0.5) * 1.9);
	float tone = mix(0.035, 0.115, smoothstep(0.30, 0.40, lit)) + 0.085 * smoothstep(0.62, 0.72, lit);
	tone = mix(tone, tone + 0.20, smoothstep(0.35, 1.0, v_life));
	vec3 col = vec3(tone * 1.03, tone * 0.97, tone * 0.90);
	float glow = smoothstep(0.30, 0.0, v_life) * smoothstep(0.1, 0.9, c.y * 0.5 + 0.5);
	col = mix(col, vec3(0.62, 0.17, 0.05), glow * 0.7);
	ALBEDO = col;
	ALPHA = smoothstep(0.0, 0.30, b) * smoothstep(0.0, 0.07, v_life) * smoothstep(1.0, 0.62, v_life) * 0.88 * COLOR.a;
}
"""
	return s


func _puffs(n: int, life: float, size: Vector2, up: float, mat: Material, quad: Vector2, spread: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	p.emission_points = PackedVector3Array([Vector3(0, -60, 0)])
	p.direction = Vector3.UP
	p.spread = spread
	p.initial_velocity_min = up * 0.55
	p.initial_velocity_max = up
	p.gravity = Vector3(0.5, 0.35, 0.0)
	p.scale_amount_min = size.x
	p.scale_amount_max = size.y
	var q := QuadMesh.new()
	q.size = quad
	p.mesh = q
	p.material_override = mat
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	add_child(p)
	return p


## 이 자리에 불을 붙인다
func ignite(p: Vector2) -> void:
	var i := at(p)
	if i >= 0 and cell[i] == REED:
		cell[i] = FIRE
		age[i] = 0.0
		lit += 1


## 불을 놓기 좋은 자리: 바람을 등진 갈대밭 가장자리를 따라 n곳
func fuse(n: int) -> Array:
	var out := []
	var near := wind.y < 0.0            # 적에게 부는 바람이면 우리 쪽 가장자리부터
	for k in n:
		var x := lerpf(-37.0, 37.0, (k + 0.5) / n) + randf_range(-1.5, 1.5)
		var zs := range(NZ - 1, -1, -1) if near else range(NZ)
		for z in zs:
			var p := Vector2(x, _z0 + (z + 0.5) * CELL)
			if cell[at(p)] == REED:
				out.append(p)
				break
	return out


func tick(delta: float) -> void:
	_t += delta
	if lit == 0 and not _dirty:
		return
	var sp := wind.length()
	var wd := wind / maxf(sp, 0.001)
	_dirty = false
	for i in cell.size():
		var c := cell[i]
		if c != FIRE and c != ASH:
			continue
		age[i] += delta
		if c == ASH:
			if age[i] < 1.4:
				_dirty = true
			continue
		_dirty = true
		if age[i] >= BURN_SEC * (0.8 + 0.4 * _fl[i * PER * 4 + 3]):
			cell[i] = ASH
			age[i] = 0.0
			lit -= 1
			burnt += 1
			continue
		if age[i] < 0.22 or age[i] > 5.0:
			continue
		var x := i % NX
		var z := i / NX
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dz == 0 or x + dx < 0 or x + dx >= NX or z + dz < 0 or z + dz >= NZ:
					continue
				var j := i + dz * NX + dx
				if cell[j] != REED:
					continue
				var d := Vector2(dx, dz)
				var k := maxf(0.16, 0.55 + wd.dot(d.normalized()) * sp * 0.36) / d.length()
				heat[j] += delta * k * (0.7 + 0.6 * _fl[j * PER * 4 + 3])
				if heat[j] >= 1.0:
					cell[j] = FIRE
					age[j] = 0.0
					lit += 1
	_draw()


## 불꽃·불빛·연기와 갈대 그림을 지금 상태에 맞춘다
func _draw() -> void:
	var pts := PackedVector3Array()
	var sum := []
	for k in LAMPS:
		sum.append([0.0, Vector2.ZERO])
	for i in cell.size():
		var c := cell[i]
		if c != FIRE and c != ASH:
			continue
		var f := 0.0
		var g := 1.0
		if c == FIRE:
			f = smoothstep(0.0, 0.7, age[i]) * (1.0 - smoothstep(BURN_SEC * 0.55, BURN_SEC, age[i]) * 0.7)
			g = smoothstep(1.2, BURN_SEC * 0.8, age[i])
			var m := _mid(i)
			for q in (3 if age[i] < 2.4 else 1):          # 갓 붙은 앞줄에서 연기가 가장 많이 오른다
				pts.append(Vector3(m.x + randf_range(-1.4, 1.4), 1.6, m.y + randf_range(-1.4, 1.4)))
			var b := clampi(int((m.x - X0) / (NX * CELL) * LAMPS), 0, LAMPS - 1)
			sum[b][0] += f
			sum[b][1] += m * f
		else:
			f = 0.35 * (1.0 - smoothstep(0.0, 1.4, age[i]))
		_map.set_pixel(i % NX, i / NX, Color(f, g, 0))
		for k in PER:
			var o := (i * PER + k) * 4
			# 갓 붙었을 때 가장 높이 솟고, 줄기가 타 버리면 낮게 깔린다
			var front := 1.0 - smoothstep(1.2, 3.4, age[i])
			var life := 0.0
			if c == FIRE:
				life = smoothstep(0.0, 0.55, age[i]) * lerpf(0.42, 1.0, 1.0 - smoothstep(1.6, BURN_SEC * 0.7, age[i])) * (1.0 - smoothstep(BURN_SEC * 0.72, BURN_SEC * 0.98, age[i]))
			var s: float = _fl[o + 2] * (0.86 + 0.24 * front)
			if life <= 0.02:
				_flames.set_instance_transform(i * PER + k, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -60, 0)))
				continue
			# 바람을 따라 불꽃이 앞으로 쏠린다
			_flames.set_instance_transform(i * PER + k, Transform3D(Basis().scaled(Vector3.ONE * s), Vector3(_fl[o] + wind.x * 0.10, 0.0, _fl[o + 1] + wind.y * 0.10)))
			_flames.set_instance_custom_data(i * PER + k, Color(life, 0, front, _fl[o + 3]))
	_tex.update(_map)
	var on := pts.size() > 0
	if on:
		_smoke.emission_points = pts
		_sparks.emission_points = pts
	# 불이 잦아들수록 연기도 옅어진다
	_smoke.color = Color(1, 1, 1, clampf(lit / 46.0, 0.22, 1.0))
	_smoke.emitting = on
	_sparks.emitting = on
	for k in LAMPS:
		var l: OmniLight3D = _lamps[k]
		var w: float = sum[k][0]
		l.visible = w > 0.05
		if w > 0.05:
			var m2: Vector2 = sum[k][1] / w
			l.position = Vector3(m2.x, 3.0, m2.y)
			l.light_energy = minf(3.4, 0.6 + w * 0.22) * (0.84 + 0.16 * sin(_t * 11.0 + k * 2.1) + 0.10 * sin(_t * 23.0 + k))
