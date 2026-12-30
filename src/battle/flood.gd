extends Node3D
## 전장을 가로지르는 강의 물(강바닥은 battlefield.gd의 bed_c): 얕은 여울 → 상류를 막아 말라붙은 바닥 →
## 둑을 터 밀려오는 물머리 → 깊고 사나운 물 → 다시 여울. 누가 쓸려 가는지는 grand.gd가 셈하고, 여기는 물의 높이와 그림만.

const Battlefield = preload("res://src/battle/battlefield.gd")

enum { FORD, DRY, SURGE, HIGH, FALL }
const LEVEL_FORD := -0.70           # 정강이가 잠기는 여울(다리가 뚝 잘려 보이지 않게 얕게)
const LEVEL_DRY := -0.95            # 바닥에 한 줄기만
const LEVEL_HIGH := 0.34            # 둑을 넘친 물
const FAR := 96.0                   # 물머리가 이만큼 밖에서 와서 이만큼 밖으로 나간다
const WAVE_H := 4.4                 # 물머리의 높이

var stage := FORD
var level := LEVEL_FORD             # 물머리가 지나간 쪽의 높이
var low := LEVEL_FORD               # 아직 오지 않은 쪽
var front := -1000.0                # 물머리의 x
var dir := 1.0                      # 흐르는 쪽(+x 또는 -x)
var speed := 17.0
var power := 1.0                    # 모인 물의 힘(0.4~1)
var rage := 0.0                     # 사나움(0 잔잔 ~ 1)
var _run := 0.0                     # 흘러간 거리(무늬가 끊기지 않게 쌓아 간다)
var _grow := 0.45                   # 물머리가 자란 만큼
var _mat: ShaderMaterial
var _wave: MeshInstance3D
var _wmat: ShaderMaterial
var _drops: CPUParticles3D
var _mist: CPUParticles3D
var _logs: MultiMesh
var _log := []                      # 떠내려가는 것 [{x, d, spin, a, r, s}]
var _foam_t := 0.0
var held := INF                     # 눈에 보이는 둑이 있는 x(그 위로는 물이 차 있다). INF면 둑은 보이지 않는 상류에 있다


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = _water_shader()
	_mat.set_shader_parameter("bed_c", Battlefield.bed_c)
	_mat.set_shader_parameter("bed_half", Battlefield.BED_HALF)
	_mat.set_shader_parameter("bed_deep", Battlefield.BED_DEEP)
	var w := MeshInstance3D.new()
	w.mesh = _strip()
	w.material_override = _mat
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.extra_cull_margin = 6.0
	add_child(w)
	_push()


## 강을 따라 누운 물의 면. 둑 밖까지 조금 넓다(넘친 물)
func _strip() -> ArrayMesh:
	var xs := PackedFloat32Array()
	var x := -190.0
	while x < 190.01:
		xs.append(x)
		x += 1.0 if x >= -100.0 and x < 100.0 else 6.0
	var half := Battlefield.BED_HALF + 6.5
	var cols := 26
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in xs.size():
		var c := Battlefield.bed_z(xs[i])
		for j in cols + 1:
			v.append(Vector3(xs[i], 0.0, c + (float(j) / cols * 2.0 - 1.0) * half))
			n.append(Vector3.UP)
	for i in xs.size() - 1:
		for j in cols:
			var a := i * (cols + 1) + j
			idx.append_array([a, a + cols + 1, a + 1, a + 1, a + cols + 1, a + cols + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


const NOISE := """
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
"""


## 강물: 잔잔하면 붓으로 그은 결, 사나우면 남빛 먹에 흰 거품이 소용돌이친다
func _water_shader() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled, shadows_disabled;
uniform vec4 bed_c;
uniform float bed_half = 8.5;
uniform float bed_deep = 1.0;
uniform float level = -0.6;
uniform float low = -0.6;
uniform float front = -1000.0;
uniform float dir = 1.0;
uniform float rage = 0.0;
uniform float run = 0.0;
varying vec3 wpos;
varying float v_pass;
""" + NOISE + """
float off(vec2 p) { return p.y - bed_c.x - bed_c.y * sin(p.x * bed_c.z + bed_c.w); }
float ground(vec2 p) { float d = abs(off(p)); return -bed_deep * (1.0 - smoothstep(bed_half * 0.4, bed_half, d)); }
float surf(vec2 p) {
	float d = abs(off(p));
	// 둑 쪽은 물머리가 얇으므로 물이 조금 앞서 나온다(둘 사이에 마른 땅이 비치지 않게)
	float s = (front - p.x) * dir + (vnoise(vec2(p.y * 0.55, 3.0)) - 0.5) * 2.6 + 3.2 * smoothstep(0.55, 1.0, d / (bed_half + 1.0));
	float pass = smoothstep(-0.5, 4.0, s);
	float L = mix(low, level, pass);
	// 넘친 물은 둑 밖으로 갈수록 얕다(물가는 들쭉날쭉)
	float over = max(0.0, d - bed_half - (vnoise(vec2(p.x * 0.23, p.y * 0.1)) - 0.5) * 3.0);
	L -= over * 0.16 + over * over * 0.05;
	float a = p.x - run * dir;
	float mid = 1.0 - smoothstep(bed_half * 0.75, bed_half + 4.0, d);
	float n = vnoise(vec2(a * 0.30, p.y * 0.42)) - 0.5 + (vnoise(vec2(a * 0.85 + 3.0, p.y * 1.1)) - 0.5) * 0.5;
	L += n * mix(0.05, 1.05, rage) * mid * mix(0.35, 1.0, pass);
	// 물머리 바로 뒤는 등처럼 높다
	L += exp(-pow((s - 7.0) / 6.0, 2.0)) * 1.25 * rage * mid;
	return L;
}
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float y = surf(w.xz);
	float ex = surf(w.xz + vec2(0.5, 0.0)) - surf(w.xz - vec2(0.5, 0.0));
	float ez = surf(w.xz + vec2(0.0, 0.5)) - surf(w.xz - vec2(0.0, 0.5));
	VERTEX.y = y;
	NORMAL = normalize(vec3(-ex, 1.0, -ez));
	wpos = vec3(w.x, y, w.z);
	v_pass = smoothstep(-0.5, 4.0, (front - w.x) * dir);
}
float grad(vec2 p) {
	// 기울기 잡음(-0.7~0.7): 값 잡음은 길게 늘이면 네모난 얼룩이 된다
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	vec4 a = vec4(hash(i), hash(i + vec2(1, 0)), hash(i + vec2(0, 1)), hash(i + vec2(1, 1))) * 6.2831853;
	return mix(mix(dot(vec2(cos(a.x), sin(a.x)), f), dot(vec2(cos(a.y), sin(a.y)), f - vec2(1, 0)), u.x),
		mix(dot(vec2(cos(a.z), sin(a.z)), f - vec2(0, 1)), dot(vec2(cos(a.w), sin(a.w)), f - vec2(1, 1)), u.x), u.y);
}
// 붓으로 그은 물결 한 겹: 흐름을 따라 누운 가는 줄. 군데군데 끊기고, 가운데가 굵고 끝이 가늘다
float stroke(vec2 q, float gap, float thick, float seed) {
	float u = q.y / gap + grad(vec2(q.x * 0.16, q.y * 0.22 + seed)) * 1.5 + grad(vec2(q.x * 0.55 + seed, q.y * 0.5)) * 0.42;
	float row = floor(u);
	float press = smoothstep(0.02, 0.42, grad(vec2(q.x * 0.21 + row * 7.31, row * 3.7 + seed)));
	float d = abs(fract(u) - 0.5) * gap;
	float w = thick * press;
	float fw = max(fwidth(q.y) * 0.75, 0.004);
	return (1.0 - smoothstep(w - fw * 0.5, w + fw, d)) * step(0.001, press) * clamp(thick / fw, 0.0, 1.0);
}
vec3 calm(float depth, vec3 view_w, float far) {
	vec2 q = vec2(wpos.x - run * dir, off(wpos.xz));
	// 바닥이 비치는 물가 → 쪽빛 먹이 고인 가운데
	float murk = clamp(depth / 0.34 + grad(q * vec2(0.11, 0.30)) * 0.34, 0.0, 1.0);
	float peb = grad(wpos.xz * vec2(3.1, 4.2)) * 0.5 + grad(wpos.xz * 9.0) * 0.35;
	vec3 bed = vec3(0.250, 0.205, 0.140) * (1.0 + peb * 0.55 * (1.0 - smoothstep(14.0, 40.0, far)));
	vec3 c = mix(bed, vec3(0.105, 0.170, 0.172), smoothstep(0.0, 0.42, murk));
	c = mix(c, vec3(0.028, 0.082, 0.112), smoothstep(0.36, 1.0, murk));
	// 하늘빛이 어린 물낯: 낮게 볼수록 종이빛이 짙다. 잔물결이 그 빛을 가로로 흩는다
	float rip = grad(q * vec2(0.9, 5.5) + vec2(TIME * 0.35, 0.0)) + 0.6 * grad(q * vec2(2.3, 11.0) - vec2(TIME * 0.5, 4.0));
	float graze = 1.0 - clamp(view_w.y, 0.0, 1.0);
	float sky = clamp(pow(graze, 3.0) * 0.92 + rip * 0.17 * (1.0 - smoothstep(12.0, 45.0, far)), 0.0, 0.80);
	c = mix(c, vec3(0.560, 0.520, 0.430), sky);
	// 붓으로 그은 물결: 먹 줄 두 겹과 그 등에 얹힌 흰 줄
	float ink = max(stroke(q, 1.10, 0.050, 3.0), stroke(q * vec2(1.35, 1.0), 0.62, 0.024, 21.0) * 0.7);
	float lit = stroke(q + vec2(0.6, 0.075), 1.10, 0.034, 3.0);
	c = mix(c, vec3(0.018, 0.030, 0.038), ink * 0.62 * smoothstep(0.05, 0.4, murk));
	c = mix(c, vec3(0.80, 0.78, 0.70), lit * 0.55);
	// 물가: 숨 쉬듯 드나드는 흰 줄과, 한 뼘 안쪽의 옅은 줄
	float lap = depth + grad(vec2(wpos.x * 0.7, wpos.z * 0.7)) * 0.035 + sin(TIME * 0.9 + wpos.x * 0.35) * 0.012;
	float dw = max(fwidth(depth), 0.003);
	float rim = (1.0 - smoothstep(0.018, 0.018 + dw * 1.5, abs(lap - 0.040))) * smoothstep(-0.25, 0.10, grad(q * vec2(0.8, 0.4) + 9.0));
	float rim2 = (1.0 - smoothstep(0.008, 0.008 + dw * 1.5, abs(lap - 0.125))) * smoothstep(-0.05, 0.25, grad(q * vec2(0.5, 0.4) + 31.0));
	c = mix(c, vec3(0.86, 0.84, 0.77), clamp(rim * 0.75 + rim2 * 0.40, 0.0, 1.0));
	return c;
}
void fragment() {
	float deep_k = clamp((wpos.y - ground(wpos.xz)) / 1.35, 0.0, 1.0);
	float wild = rage * v_pass;
	float a = wpos.x - run * dir;
	// 결이 휘어 감기게 자리를 비튼다
	vec2 q = vec2(a, wpos.z);
	q += (vec2(vnoise(q * vec2(0.13, 0.35)), vnoise(q * vec2(0.13, 0.35) + 17.0)) - 0.5) * mix(2.0, 9.0, wild);
	float n1 = vnoise(q * vec2(0.16, 1.15));
	float n2 = vnoise(q * vec2(0.42, 2.4) + 5.0);
	float n3 = vnoise(q * vec2(1.3, 3.1) + 11.0);
	vec3 pale = vec3(0.46, 0.43, 0.35);
	vec3 blue = vec3(0.090, 0.150, 0.215);
	vec3 deep = vec3(0.030, 0.052, 0.085);
	vec3 c = mix(pale, blue, smoothstep(0.04, 0.55, deep_k + (n1 - 0.5) * 0.3));
	c = mix(c, deep, smoothstep(0.52, 0.70, n1) * mix(0.45, 0.85, wild));
	c = mix(c, blue * 1.9, smoothstep(0.60, 0.74, n2) * 0.45);
	// 흰 거품: 둑 가장자리 · 소용돌이 줄기
	float edge = (1.0 - smoothstep(0.015, 0.07, deep_k + (n3 - 0.5) * 0.06)) * smoothstep(0.35, 0.60, n2);
	float ridge = 1.0 - abs(n1 * 0.62 + n2 * 0.38 - 0.5) * 2.0 + (n3 - 0.5) * 0.16;
	float fw = fwidth(ridge);                       // 멀어서 실낱보다 가는 줄기는 점선이 되지 않게 옅게
	float foam = smoothstep(0.90 - fw, 0.965 + fw, ridge) * clamp(0.13 / max(fw, 0.001), 0.0, 1.0) * mix(0.25, 1.0, wild);
	foam = max(foam, smoothstep(0.66, 0.86, n3 * 0.55 + n2 * 0.55) * wild * 0.85);
	foam = max(foam, edge * mix(0.35, 0.9, wild));
	// 물머리 바로 뒤는 온통 거품: 물머리의 등과 이어진다
	float s = (front - wpos.x) * dir;
	float churn = (1.0 - smoothstep(8.0, 19.0, s + (n2 - 0.5) * 11.0)) * rage * step(-6.0, s);
	foam = max(foam, churn * mix(smoothstep(0.18, 0.46, n3 * 0.6 + n2 * 0.4 + churn * 0.16), 1.0, 1.0 - smoothstep(5.0, 9.0, s)));
	c = mix(c, vec3(0.90, 0.905, 0.88), clamp(foam, 0.0, 1.0));
	if (wild < 0.98) {
		vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		c = mix(calm(wpos.y - ground(wpos.xz), vw, length(VERTEX)), c, smoothstep(0.05, 0.75, wild));
	}
	ALBEDO = c;
	ROUGHNESS = 0.25;
	// 둑을 넘쳐 얇게 번진 물은 젖은 땅 위에서 사라진다
	if (wpos.y < ground(wpos.xz) + 0.01) { discard; }
}
"""
	return s


# ---------- 물머리 ----------
## 앞으로 말려 덮치는 물의 벽. UV.x = 강을 가로지르는 자리(0~1), UV.y = 옆모습을 따라가는 자리(0 등 → 0.6 마루 → 1 발치)
func _build_wave() -> void:
	if _wave != null:              # 유수: 둑이 터지는 장면에서 한 번, 싸움터에 닿을 때 다시 한 번 놓는다
		_wave.visible = true
		return
	var across := 60
	var along := 26
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in across + 1:
		for j in along + 1:
			v.append(Vector3(0, 0, 0))
			uv.append(Vector2(float(i) / across, float(j) / along))
	for i in across:
		for j in along:
			var a := i * (along + 1) + j
			idx.append_array([a, a + 1, a + along + 1, a + along + 1, a + 1, a + along + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.custom_aabb = AABB(Vector3(-200, -3, -80), Vector3(400, 14, 120))
	_wave = MeshInstance3D.new()
	_wave.mesh = m
	_wmat = ShaderMaterial.new()
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;
uniform vec4 bed_c;
uniform float bed_half = 8.5;
uniform float bed_deep = 1.0;
uniform float front = 0.0;
uniform float dir = 1.0;
uniform float size = 4.4;
uniform float grow = 1.0;
uniform float glow = 0.55;
varying vec2 v_uv;
varying float v_h;
varying float v_lobe;
""" + NOISE + """
// 옆모습(앞으로, 위로): 긴 등 → 마루 → 말린 입술 → 안으로 팬 배 → 발치
const vec2 P[11] = vec2[11](vec2(-11.0, 0.02), vec2(-7.2, 0.26), vec2(-4.2, 0.55), vec2(-2.0, 0.82), vec2(-0.5, 0.985), vec2(0.65, 1.0), vec2(1.55, 0.90), vec2(1.75, 0.72), vec2(0.75, 0.50), vec2(0.65, 0.22), vec2(1.7, 0.0));
vec2 prof(float t) {
	float f = clamp(t, 0.0, 1.0) * 10.0;
	int i = int(min(floor(f), 9.0));
	float u = f - float(i);
	vec2 p0 = P[max(i - 1, 0)]; vec2 p1 = P[i]; vec2 p2 = P[i + 1]; vec2 p3 = P[min(i + 2, 10)];
	return 0.5 * ((2.0 * p1) + (p2 - p0) * u + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u * u + (3.0 * p1 - p0 - 3.0 * p2 + p3) * u * u * u);
}
float lobe(float v) { return vnoise(vec2(v * 6.0, TIME * 1.3)) * 0.62 + vnoise(vec2(v * 17.0 + 4.0, TIME * 2.6)) * 0.38; }
vec3 at(float v, float t) {
	float half_w = bed_half + 3.4;
	float d = (v * 2.0 - 1.0) * half_w;
	float side = abs(v * 2.0 - 1.0);
	float lb = lobe(v);
	vec2 p = prof(t);
	// 가운데가 앞서고 둑 쪽은 낮게 끌리다 땅에 붙는다
	float h = size * grow * (1.0 - pow(side, 3.2)) * (0.72 + 0.56 * lb);
	float x = p.x * (0.8 + 0.4 * lb) * grow * (1.0 - 0.55 * side * side) - 5.0 * side * side + (lb - 0.5) * 2.4 * smoothstep(0.2, 0.6, t);
	// 갈퀴: 말린 입술 끝이 손가락처럼 갈라져 내린다
	float lip = smoothstep(0.44, 0.60, t) * (1.0 - smoothstep(0.68, 0.80, t));
	float claw = vnoise(vec2(v * 21.0, TIME * 1.7)) * 0.65 + vnoise(vec2(v * 47.0, TIME * 2.9)) * 0.5 - 0.42;
	x += lip * claw * 1.9 * grow * (1.0 - side);
	p.y -= lip * max(0.0, claw) * 0.34;
	// 마루의 들쭉날쭉한 물마루
	p.y += smoothstep(0.26, 0.48, t) * (1.0 - smoothstep(0.52, 0.64, t)) * (vnoise(vec2(v * 38.0 + 7.0, TIME * 3.3)) - 0.4) * 0.26;
	// 등의 끝은 물속으로 잠겨 든다(강물과 만나는 금이 보이지 않게)
	p.y -= (1.0 - smoothstep(0.0, 0.20, t)) * 0.24;
	float base = -bed_deep * (1.0 - smoothstep(bed_half * 0.4, bed_half, abs(d)));
	float wx = front + x * dir;
	float cz = bed_c.x + bed_c.y * sin(wx * bed_c.z + bed_c.w);
	return vec3(wx, base - 0.15 + p.y * h * 1.12 + 0.15 * p.y, cz + d);
}
void vertex() {
	vec3 p = at(UV.x, UV.y);
	vec3 a = at(UV.x + 0.012, UV.y) - at(UV.x - 0.012, UV.y);
	vec3 b = at(UV.x, UV.y + 0.03) - at(UV.x, UV.y - 0.03);
	vec3 n = normalize(cross(b, a)) * dir;
	VERTEX = p;
	NORMAL = n;
	v_uv = UV;
	v_h = p.y;
	v_lobe = lobe(UV.x);
}
void fragment() {
	float t = v_uv.y;
	float v = v_uv.x * 24.0;
	// 마루로 치솟는 물결: 배에서 입술로 올라가는 줄
	float st = vnoise(vec2(v * 1.7, t * 7.0 + TIME * 5.0));
	float fine = vnoise(vec2(v * 4.3, t * 11.0 + TIME * 7.0));
	vec3 blue = vec3(0.085, 0.150, 0.225);
	vec3 deep = vec3(0.022, 0.040, 0.070);
	vec3 c = mix(blue, deep, smoothstep(0.42, 0.62, st));
	c = mix(c, vec3(0.30, 0.40, 0.46), smoothstep(0.66, 0.78, fine) * 0.65);
	if (!FRONT_FACING) { c *= 0.75; }
	// 거품: 마루와 입술, 거기서 손가락처럼 흘러내리는 갈래, 발치의 물보라
	float crest = smoothstep(0.40, 0.50, t + (fine - 0.5) * 0.22) * (1.0 - smoothstep(0.58, 0.66, t + (fine - 0.5) * 0.10));
	// 길고 짧은 거품 손가락
	float fing = vnoise(vec2(v * 3.4, TIME * 1.1)) * 0.60 + vnoise(vec2(v * 9.5 + 2.0, TIME * 1.6)) * 0.52;
	float reach_k = 0.62 + 0.30 * smoothstep(0.42, 0.86, fing);
	float drip = step(0.56, t) * (1.0 - smoothstep(reach_k - 0.02, reach_k + 0.01, t + (fine - 0.5) * 0.05)) * smoothstep(0.40, 0.50, fing);
	float foot = smoothstep(0.93, 0.985, t + (vnoise(vec2(v * 5.0, TIME * 3.0)) - 0.5) * 0.16);
	float back = smoothstep(0.62, 0.74, vnoise(vec2(v * 1.1, t * 9.0 - TIME * 2.0))) * (1.0 - smoothstep(0.30, 0.42, t));
	// 등은 온통 거품이다가 마루로 갈수록 푸른 줄기가 드러난다
	float tail = 1.0 - smoothstep(0.24, 0.40, t + (vnoise(vec2(v * 1.3, t * 9.0 - TIME * 1.2)) - 0.5) * 0.26);
	float foam = clamp(max(max(crest, drip), max(foot, max(back * 0.8, tail))), 0.0, 1.0);
	// 물살을 따라 흐르는 가는 먹선
	float ink = 1.0 - smoothstep(0.0, 0.10, abs(fract(v * 1.45 + (st - 0.5) * 1.4 + t * 0.8) - 0.5));
	c = mix(c, vec3(0.012, 0.02, 0.04), ink * 0.75);
	c = mix(c, vec3(0.95, 0.945, 0.91), foam);
	// 거품 안의 옅은 그늘과 가장자리의 먹선
	c = mix(c, vec3(0.42, 0.50, 0.54), foam * smoothstep(0.50, 0.60, vnoise(vec2(v * 6.0, t * 26.0 + TIME * 4.0))) * 0.60);
	float line = smoothstep(0.10, 0.35, foam) * (1.0 - smoothstep(0.45, 0.80, foam));
	c = mix(c, vec3(0.03, 0.035, 0.05), line * 0.75);
	// 해를 등져도 거품은 희다: 빛을 반쯤만 받는다
	ALBEDO = c * 0.42;
	EMISSION = c * glow;
	ROUGHNESS = 0.25;
}
"""
	_wmat.shader = s
	_wmat.set_shader_parameter("bed_c", Battlefield.bed_c)
	_wmat.set_shader_parameter("bed_half", Battlefield.BED_HALF)
	_wmat.set_shader_parameter("bed_deep", Battlefield.BED_DEEP)
	_wmat.set_shader_parameter("size", WAVE_H * (0.62 + 0.38 * power))
	_wave.material_override = _wmat
	_wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_wave)
	_drops = _spray(340, 1.25, Vector2(0.05, 0.36), 10.5, false)
	_mist = _spray(64, 1.7, Vector2(1.4, 3.4), 5.4, true)
	_build_logs()


## 물머리에서 튀는 물: 방울(흰 점과 남빛 점)과 자욱한 물보라
func _spray(n: int, life: float, size: Vector2, push: float, soft: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.8, 0.7, Battlefield.BED_HALF + 1.0)
	p.direction = Vector3(dir * 0.75, 1.0, 0.0)
	p.spread = 34.0
	p.initial_velocity_min = push * 0.45
	p.initial_velocity_max = push
	p.gravity = Vector3(0, -13.0 if not soft else -1.6, 0)
	p.scale_amount_min = size.x
	p.scale_amount_max = size.y
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	p.mesh = q
	var m := ShaderMaterial.new()
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
varying float sd;
varying float v_a;
""" + NOISE + """
void vertex() {
	sd = float(INSTANCE_ID) * 1.37;
	v_a = COLOR.a;
	float r = INSTANCE_CUSTOM.x + sd;
	mat4 b = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	vec2 v = VERTEX.xy * length(MODEL_MATRIX[0].xyz) * vec2(1.0, """ + ("1.0" if soft else "0.42 + 0.5 * fract(sd * 3.7)") + """);
	v = mat2(vec2(cos(r), sin(r)), vec2(-sin(r), cos(r))) * v;
	MODELVIEW_MATRIX = VIEW_MATRIX * b;
	VERTEX = vec3(v, 0.0);
}
void fragment() {
	vec2 u = UV - 0.5;
	float d = length(u) * 2.0;
""" + ("""
	float n = vnoise(u * 5.0 + sd) * 0.6 + vnoise(u * 12.0 + sd * 2.0) * 0.4;
	float a = smoothstep(0.95, 0.25, d + (n - 0.5) * 0.75);
	ALBEDO = mix(vec3(0.74, 0.76, 0.75), vec3(0.95, 0.94, 0.90), smoothstep(0.30, 0.55, n));
	ALPHA = a * 0.42 * v_a;
""" if soft else """
	// 붓이 튄 자국처럼 가장자리가 고르지 않은 방울
	float wob = vnoise(normalize(u + 0.0001) * 2.2 + sd * 5.0);
	float a = smoothstep(1.0, 0.86, d / (0.62 + 0.5 * wob));
	ALBEDO = fract(sd) < 0.72 ? vec3(0.95, 0.945, 0.91) : vec3(0.10, 0.16, 0.24);
	ALPHA = a * v_a;
""") + "}\n"
	m.shader = s
	m.render_priority = 12
	p.material_override = m
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = g
	p.emitting = false
	add_child(p)
	return p


## 떠내려가는 것: 상류를 막았던 통나무와 뿌리째 뽑힌 나무토막
func _build_logs() -> void:
	_logs = MultiMesh.new()
	_logs.transform_format = MultiMesh.TRANSFORM_3D
	var cm := CylinderMesh.new()
	cm.top_radius = 0.16
	cm.bottom_radius = 0.21
	cm.height = 3.4
	cm.radial_segments = 7
	_logs.mesh = cm
	_logs.instance_count = 22
	for i in 22:
		_log.append({"x": -randf_range(1.0, 46.0), "d": randf_range(-0.8, 0.8) * Battlefield.BED_HALF, "a": randf() * TAU, "spin": randf_range(-1.6, 1.6), "s": randf_range(0.55, 1.25), "v": randf_range(8.0, 12.5)})
		_logs.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _logs
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#4b3a29")
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3(-200, -3, -80), Vector3(400, 14, 120))
	add_child(mi)


# ---------- 흐름 ----------
## 상류를 막았다: 강이 말라 한 줄기만 흐른다
func dam(snap: bool = true) -> void:
	stage = DRY
	if snap:
		level = LEVEL_DRY
		low = LEVEL_DRY
	_push()


## 눈에 보이는 둑(유수): d 쪽으로 흐르던 물이 x에서 막혀 위로는 차오르고 아래는 말랐다
func dam_at(x: float, d: float) -> void:
	held = x
	dir = d
	dam()


## 둑을 텄다: d 쪽으로 물머리가 달려온다
func release(d: float, k: float) -> void:
	dir = d
	power = clampf(k, 0.35, 1.0)
	if stage != SURGE:
		low = level
	stage = SURGE
	level = LEVEL_HIGH - 0.25 * (1.0 - power)
	front = -dir * FAR
	speed = 16.0 + 2.5 * power
	rage = 1.0
	_build_wave()
	_drops.emitting = true
	_mist.emitting = true
	_push()


## 물머리가 다 지나갔는가
func passed() -> bool:
	return stage != SURGE


## 이 자리에 물머리가 닿았는가(지나간 거리 m, 아직이면 음수)
func behind(x: float) -> float:
	return (front - x) * dir


## 이 자리 수면의 높이(떠내려가는 병사를 띄울 때). 결은 셰이더와 똑같지 않고 어림이다
func surface(p: Vector2) -> float:
	var s := behind(p.x)
	var L := lerpf(low, level, smoothstep(-0.5, 4.0, s)) if stage == SURGE else level
	L += sin(p.x * 0.7 + _run * 0.4) * 0.16 * rage
	if stage != SURGE:
		return L
	L += exp(-pow((s - 7.0) / 6.0, 2.0)) * 1.25 * rage
	if s < -1.7 or s > 11.0:
		return L
	# 물머리의 등: 셰이더의 옆모습과 같은 꼴
	var h := 0.0
	for k in RIDGE.size() - 1:
		if s <= RIDGE[k + 1].x:
			h = lerpf(RIDGE[k].y, RIDGE[k + 1].y, (s - RIDGE[k].x) / (RIDGE[k + 1].x - RIDGE[k].x))
			break
	var side := minf(1.0, absf(p.y - Battlefield.bed_z(p.x)) / (Battlefield.BED_HALF + 3.4))
	var top := WAVE_H * (0.62 + 0.38 * power) * _grow * (1.0 - pow(side, 3.2))
	return maxf(L, Battlefield.ground_at(p.x, p.y) + h * top)


## 물머리의 옆모습(지나간 거리, 높이 몫)
const RIDGE: Array[Vector2] = [Vector2(-1.75, 0.55), Vector2(-1.4, 0.92), Vector2(-0.6, 1.0), Vector2(0.5, 0.985), Vector2(2.0, 0.82), Vector2(4.2, 0.55), Vector2(7.2, 0.26), Vector2(11.0, 0.02)]


## 휩쓸린 몸이 떠내려가는 빠르기: 처음에는 물머리에 실려 구르다가 저마다 다르게 뒤처지고, 강 너비로 흩어진다
func flow(p: Vector2, r: float) -> Vector2:
	var s := behind(p.x)
	var v := 0.0
	if stage == SURGE:
		v = speed * (lerpf(0.45, 0.94, r) if s < 5.0 else lerpf(0.42, 0.26, clampf((s - 5.0) / 16.0, 0.0, 1.0)) * lerpf(0.8, 1.2, r))
		if s < -1.0:
			v = speed * 0.8
	else:
		v = 5.6 * clampf(rage + 0.2, 0.15, 1.0)
	var off := p.y - Battlefield.bed_z(p.x)
	var slope := Battlefield.bed_c.y * Battlefield.bed_c.z * cos(p.x * Battlefield.bed_c.z + Battlefield.bed_c.w)
	var lane := (fposmod(r * 7.13, 1.0) - 0.5) * Battlefield.BED_HALF * 1.45
	return Vector2(dir * v, dir * v * slope + clampf((lane - off) * 0.7, -4.0, 4.0))


func tick(delta: float) -> void:
	match stage:
		SURGE:
			front += dir * speed * delta
			_run += delta * lerpf(1.0, 9.0, rage)
			if absf(front) > FAR + 34.0 and front * dir > 0.0:
				stage = HIGH
				low = level
				_wave.visible = false
				_drops.emitting = false
				_mist.emitting = false
		HIGH:
			_run += delta * lerpf(1.0, 9.0, rage)
			rage = move_toward(rage, 0.62, delta * 0.06)
		FALL:
			_run += delta * lerpf(0.8, 9.0, rage)
			rage = move_toward(rage, 0.0, delta * 0.11)
			level = move_toward(level, LEVEL_FORD, delta * 0.12)
			low = level
			if level <= LEVEL_FORD + 0.001 and rage <= 0.0:
				stage = FORD
		_:
			_run += delta * 0.9
	if stage != FORD and stage != DRY:
		_move_wave()
		_move_logs(delta)
	_push()


## 물이 빠지기 시작한다
func ebb() -> void:
	if stage == HIGH:
		stage = FALL


func _move_wave() -> void:
	if _wave == null or not _wave.visible:
		return
	# 멀리서는 낮게 일어나 다가오며 자란다
	var k := smoothstep(-FAR, -FAR * 0.35, front * dir) * 0.55 + 0.45
	_grow = k * (1.0 - smoothstep(FAR * 0.7, FAR + 30.0, front * dir) * 0.7)
	_wmat.set_shader_parameter("grow", _grow)
	var cz := Battlefield.bed_z(front)
	var h: float = WAVE_H * k * 0.75
	_drops.global_position = Vector3(front + dir * 0.6, h, cz)
	_mist.global_position = Vector3(front + dir * 1.2, h * 0.45, cz)


func _move_logs(delta: float) -> void:
	if _logs == null:
		return
	for i in _log.size():
		var q: Dictionary = _log[i]
		q.x += float(q.v) * delta * clampf(rage + 0.25, 0.0, 1.0)
		q.a += float(q.spin) * delta * rage
		var x: float = -dir * FAR + dir * float(q.x)
		if q.x < 0.0 or absf(x) > 150.0 or stage == FALL and level < -0.3:
			if q.x > 0.0:
				_logs.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
			continue
		var p := Vector2(x, Battlefield.bed_z(x) + float(q.d))
		var b := Basis(Vector3.UP, float(q.a)) * Basis(Vector3(0, 0, 1), PI * 0.5 + sin(_run * 0.35 + i) * 0.22)
		_logs.set_instance_transform(i, Transform3D(b.scaled_local(Vector3.ONE * float(q.s)), Vector3(p.x, surface(p) - 0.05, p.y)))


func _push() -> void:
	var up := stage == DRY and held < INF
	_mat.set_shader_parameter("level", level if not up else 0.12)
	_mat.set_shader_parameter("low", low)
	_mat.set_shader_parameter("front", front if stage == SURGE else (held if up else dir * 1000.0))
	_mat.set_shader_parameter("dir", dir)
	_mat.set_shader_parameter("rage", rage)
	_mat.set_shader_parameter("run", _run)
	# 발목의 물무늬(contact.gdshader)와 물보라(battle.gd)가 쓸 물 높이. 사나운 물에는 없다
	var calm := stage in [FORD, FALL] and rage < 0.4
	RenderingServer.global_shader_parameter_set("ford_line", Battlefield.bed_c)
	RenderingServer.global_shader_parameter_set("ford", Vector4(level if calm else -9.0, Battlefield.BED_HALF, Battlefield.BED_DEEP, 0.0))

	if _wmat != null:
		_wmat.set_shader_parameter("front", front)
		_wmat.set_shader_parameter("dir", dir)


## 이 자리에 선 사람의 물 깊이(m). 물이 없거나 사나우면 0
func depth_at(p: Vector2) -> float:
	if not stage in [FORD, FALL] or rage >= 0.4:
		return 0.0
	return maxf(0.0, level - Battlefield.ground_at(p.x, p.y))
