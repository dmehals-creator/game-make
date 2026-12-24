extends Node3D
## 싸움터의 날씨와 때: 보이는 것(빛 · 안개 · 비 · 눈 · 모래)과 싸움에 미치는 것(쇠뇌 · 기병 · 걸음 · 비책)을 한곳에 둔다.
## 셈은 두 군대에 똑같이 걸린다. 지도에서 들어온 싸움에만 쓰고, 정형 연습은 늘 맑다.
## 어느 날씨일지는 지도가 정한다(BattleCalc.sky) — 같은 달 같은 땅의 날씨는 늘 같으므로, 다음 달을 기다리는 것도 수다.

## say = 작전 회의와 출병 창에 보일 한 줄. bow·reach·cav·pace = 쇠뇌의 힘 · 닿는 거리 · 기병의 힘 · 걸음의 곱, plot = 비책의 곱
## bg = 하늘과 먼 안개의 빛, amb·sun = 둘레 빛과 해(색, 세기), rot = 해의 자리, fog = 안개가 시작하는 거리와 다 덮는 거리, paper = 먹그림의 종이빛
const SKY := {
	"clear": {"name": "맑음", "hanja": "晴", "say": "", "plot": {},
		"bg": Color(0.937, 0.902, 0.824), "amb": Color(0.93, 0.89, 0.81), "amb_e": 0.62, "sun": Color(1.0, 0.95, 0.88), "sun_e": 1.15,
		"rot": Vector3(-46.0, -38.0, 0.0), "fog": Vector2(45.0, 300.0), "paper": Color(0.937, 0.902, 0.824), "disc": 1.0},
	"rain": {"name": "비", "hanja": "雨", "say": "불화살이 듣지 않는다 · 쇠뇌가 약하고 말이 미끄러진다", "bow": 0.72, "reach": 0.92, "cav": 0.86, "pace": 0.95,
		"plot": {"fire": 0.35, "ambush": 1.15},
		"bg": Color(0.71, 0.71, 0.69), "amb": Color(0.80, 0.83, 0.86), "amb_e": 0.70, "sun": Color(0.86, 0.90, 0.95), "sun_e": 0.50,
		"rot": Vector3(-62.0, -30.0, 0.0), "fog": Vector2(24.0, 165.0), "paper": Color(0.835, 0.835, 0.805), "disc": 0.0},
	"mist": {"name": "안개", "hanja": "霧", "say": "쇠뇌가 멀리 못 쏜다 · 매복과 의병이 잘 먹힌다", "bow": 0.92, "reach": 0.74,
		"plot": {"ambush": 1.3, "decoy": 1.2},
		"bg": Color(0.905, 0.895, 0.862), "amb": Color(0.92, 0.91, 0.88), "amb_e": 0.76, "sun": Color(1.0, 0.97, 0.92), "sun_e": 0.55,
		"rot": Vector3(-30.0, -48.0, 0.0), "fog": Vector2(13.0, 92.0), "paper": Color(0.925, 0.912, 0.872), "disc": 0.45},
	"snow": {"name": "눈", "hanja": "雪", "say": "걸음이 무겁고 기병이 약하다 · 거짓 후퇴가 어렵다", "bow": 0.95, "cav": 0.84, "pace": 0.88,
		"plot": {"feint": 0.7, "fire": 0.8},
		"bg": Color(0.775, 0.79, 0.81), "amb": Color(0.88, 0.91, 0.97), "amb_e": 0.74, "sun": Color(0.95, 0.97, 1.0), "sun_e": 0.78,
		"rot": Vector3(-38.0, -34.0, 0.0), "fog": Vector2(28.0, 185.0), "paper": Color(0.905, 0.915, 0.92), "disc": 0.0},
	"sand": {"name": "모래바람", "hanja": "風沙", "say": "불이 잘 번진다 · 쇠뇌가 빗나간다", "bow": 0.74, "reach": 0.9,
		"plot": {"fire": 1.35, "decoy": 1.15},
		"bg": Color(0.80, 0.69, 0.52), "amb": Color(0.93, 0.84, 0.68), "amb_e": 0.66, "sun": Color(1.0, 0.88, 0.68), "sun_e": 0.92,
		"rot": Vector3(-40.0, -40.0, 0.0), "fog": Vector2(18.0, 135.0), "paper": Color(0.905, 0.835, 0.70), "disc": 0.6},
	"dusk": {"name": "해 질 녘", "hanja": "暮", "say": "깃발과 먼지에 잘 속는다 — 의병이 잘 먹힌다 · 매복도 잘 먹힌다", "reach": 0.95,
		"plot": {"decoy": 1.3, "ambush": 1.15},
		"bg": Color(0.90, 0.68, 0.47), "amb": Color(0.78, 0.66, 0.66), "amb_e": 0.60, "sun": Color(1.0, 0.66, 0.38), "sun_e": 1.35,
		"rot": Vector3(-17.0, -58.0, 0.0), "fog": Vector2(40.0, 260.0), "paper": Color(0.955, 0.835, 0.665), "disc": 1.0},
}
const ORDER := ["clear", "rain", "mist", "snow", "sand", "dusk"]
var id := "clear"
var s: Dictionary = SKY["clear"]
var battle = null
var _mats: Array[ShaderMaterial] = []


## 작전 회의와 출병 창에 보일 한 줄(맑으면 빈 글)
static func line(k: String) -> String:
	var q: Dictionary = SKY.get(k, SKY["clear"])
	return "" if q.say == "" else "%s(%s) — %s" % [q.name, q.hanja, q.say]


func mul(what: String) -> float:
	return float(s.get(what, 1.0))


func plot(p: String) -> float:
	return float(s.plot.get(p, 1.0))


func choose(k: String) -> void:
	id = k if SKY.has(k) else "clear"
	s = SKY[id]


## 전장의 빛을 바꾸고 하늘에서 내리는 것을 얹는다
func setup(b) -> void:
	battle = b
	if id == "clear":
		return
	var f = b.field
	var e: Environment = f.env
	e.background_color = s.bg
	e.fog_light_color = s.bg
	e.fog_depth_begin = s.fog.x
	e.fog_depth_end = s.fog.y
	e.fog_depth_curve = 1.0 if id == "mist" else 1.25
	e.ambient_light_color = s.amb
	e.ambient_light_energy = s.amb_e
	f.sun_light.light_color = s.sun
	f.sun_light.light_energy = s.sun_e
	f.sun_light.rotation_degrees = s.rot
	f.sun_light.shadow_opacity = {"rain": 0.35, "mist": 0.45, "snow": 0.6, "sand": 0.7}.get(id, 1.0)
	if f.sun_disc != null:
		f.sun_disc.visible = s.disc > 0.0
		if s.disc < 1.0:
			f.sun_disc.material_override.set_shader_parameter("col", Color(0.72, 0.16, 0.12).lerp(s.bg, 1.0 - s.disc))
		if id == "dusk":
			f.sun_disc.position = Vector3(-150.0, 62.0, -420.0)
			f.sun_disc.scale = Vector3.ONE * 1.35
	b.post_mat.set_shader_parameter("paper", s.paper)
	f.ground_material().set_shader_parameter("snow", 1.0 if id == "snow" else 0.0)
	f.ground_material().set_shader_parameter("wet", 1.0 if id == "rain" else 0.0)
	f.set_grass({"rain": 1.5, "sand": 3.4, "snow": 0.7}.get(id, 1.0), 1.0 if id == "snow" else 0.0)
	match id:
		"rain":
			_fall(2300, Vector3(30, 18, 30), Vector3(-4.0, -25.0, 2.0), Vector2(0.021, 1.25), Color(0.13, 0.14, 0.16, 0.50), 0.0, false, Color(0.95, 0.95, 0.92, 0.62))
			_splash(260)
		"snow":
			_fall(1500, Vector3(36, 18, 36), Vector3(-1.3, -1.7, 0.6), Vector2(0.075, 0.075), Color(0.99, 0.99, 0.98, 0.95), 0.55, true)
		"sand":
			_fall(760, Vector3(42, 11, 42), Vector3(17.0, -0.8, 5.0), Vector2(0.026, 2.6), Color(0.50, 0.37, 0.22, 0.42), 0.0, false, Color(0.96, 0.88, 0.72, 0.50))
	var loop: String = {"rain": "rain", "sand": "wind", "snow": "wind"}.get(id, "")
	if loop != "":
		Game.air(loop, {"rain": 1.0, "sand": 1.0, "snow": 0.45}[id])


func _exit_tree() -> void:
	Game.air("", 0.0)


## 하루가 흐르는 빛(열전의 싸움): k = 0 아침 → 1 해 질 녘
var _hour := -1.0

func hour(k: float) -> void:
	if absf(k - _hour) < 0.004:
		return
	_hour = k
	var a: Dictionary = SKY["clear"]
	var b: Dictionary = SKY["dusk"]
	var u := smoothstep(0.42, 0.98, k)
	var f = battle.field
	var e: Environment = f.env
	var bg: Color = a.bg.lerp(b.bg, u)
	e.background_color = bg
	e.fog_light_color = bg
	e.ambient_light_color = a.amb.lerp(b.amb, u)
	e.ambient_light_energy = lerpf(a.amb_e, b.amb_e, u)
	f.sun_light.light_color = a.sun.lerp(b.sun, u)
	f.sun_light.light_energy = lerpf(a.sun_e, b.sun_e, u)
	f.sun_light.rotation_degrees = (a.rot as Vector3).lerp(b.rot, u)
	battle.post_mat.set_shader_parameter("paper", a.paper.lerp(b.paper, u))


## 카메라가 하늘로 올라가면(지휘 화면) 안개를 걷고 내리는 것을 옅게 해 부대가 보이게 한다. k = 0(땅) ~ 1(하늘)
func rise(k: float) -> void:
	var e: Environment = battle.field.env
	e.fog_depth_begin = lerpf(s.fog.x, 120.0, k)
	e.fog_depth_end = lerpf(s.fog.y, 300.0, k)
	for m in _mats:
		m.set_shader_parameter("thin", 1.0 - 0.72 * k)


## 카메라 둘레의 상자 안에서 끝없이 도는 빗줄기·눈송이·모래(자리는 셰이더가 시간으로 셈하므로 멈춘 동안에도 내린다).
## 반은 col, 반은 col2로 그린다: 밝은 하늘 앞에서는 먹빛이, 어두운 땅 앞에서는 흰빛이 보인다
func _fall(n: int, box: Vector3, vel: Vector3, size: Vector2, col: Color, sway: float, dot: bool, col2 := Color.TRANSPARENT) -> void:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 box;
uniform vec3 vel;
uniform vec2 size;
uniform float sway;
uniform float dot_like;
uniform float thin = 1.0;
uniform vec4 col : source_color;
uniform vec4 col2 : source_color;
varying float v_a;
varying vec4 v_col;
void vertex() {
	vec3 r = INSTANCE_CUSTOM.xyz;
	v_col = INSTANCE_CUSTOM.w < 0.5 ? col : col2;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 p = r * box + vel * TIME * (0.85 + 0.3 * INSTANCE_CUSTOM.w);
	p.xz += sway * vec2(sin(TIME * 1.3 + r.x * 40.0), cos(TIME * 1.1 + r.z * 40.0));
	p = mod(p - eye, box) - box * 0.5 + eye;
	vec3 to = p - eye;
	vec3 fall = normalize(vel);
	vec3 side = normalize(cross(fall, to) + vec3(0.0001));
	vec3 up = mix(fall, normalize(cross(side, to)), dot_like);
	float d = length(to);
	vec3 w = p + side * VERTEX.x * size.x * (0.7 + 0.6 * r.y) * (1.0 + d * 0.035) + up * VERTEX.y * size.y * (0.7 + 0.6 * r.z);
	v_a = smoothstep(1.2, 4.0, d) * (1.0 - smoothstep(box.x * 0.36, box.x * 0.5, d)) * step(0.02, p.y);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float a = mix((1.0 - q.x * q.x) * (1.0 - q.y * q.y), 1.0 - smoothstep(0.45, 1.0, length(q)), dot_like);
	ALBEDO = v_col.rgb;
	ALPHA = v_col.a * a * v_a * thin;
}
"""
	for pr in [["box", box], ["vel", vel], ["size", size], ["col", col], ["col2", col if col2.a == 0.0 else col2], ["sway", sway], ["dot_like", 1.0 if dot else 0.0]]:
		m.set_shader_parameter(pr[0], pr[1])
	_scatter(n, m)


## 빗방울이 땅에 튀는 작은 동그라미
func _splash(n: int) -> void:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float thin = 1.0;
varying float v_t;
varying float v_a;
void vertex() {
	vec3 r = INSTANCE_CUSTOM.xyz;
	float c = TIME * (1.6 + INSTANCE_CUSTOM.w) + r.x * 7.0;
	v_t = fract(c);
	vec2 h = fract(vec2(r.x * 13.7, r.z * 27.1) + floor(c) * vec2(0.618, 0.414));
	vec3 eye = CAMERA_POSITION_WORLD;
	vec2 at = mod(h * 40.0 - eye.xz, vec2(40.0)) - 20.0 + eye.xz;
	float d = distance(at, eye.xz);
	vec3 w = vec3(at.x + VERTEX.x * 0.34 * (0.25 + v_t), 0.035, at.y + VERTEX.y * 0.34 * (0.25 + v_t));
	v_a = 1.0 - smoothstep(12.0, 19.0, d);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float a = smoothstep(0.62, 0.8, d) * (1.0 - smoothstep(0.86, 1.0, d));
	ALBEDO = vec3(0.9, 0.9, 0.87);
	ALPHA = a * (1.0 - v_t) * 0.55 * v_a * thin;
}
"""
	_scatter(n, m)


func _scatter(n: int, m: ShaderMaterial) -> void:
	m.render_priority = 9
	_mats.append(m)
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, Transform3D())
		mm.set_instance_custom_data(i, Color(randf(), randf(), randf(), randf()))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3(-400, -50, -400), Vector3(800, 200, 800))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
