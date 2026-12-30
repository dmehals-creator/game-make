extends Node3D
## 싸움터의 날씨와 때: 보이는 것(빛 · 안개 · 비 · 눈 · 모래)과 싸움에 미치는 것(쇠뇌 · 기병 · 걸음 · 비책)을 한곳에 둔다.
## 셈은 두 군대에 똑같이 걸린다. 지도에서 들어온 싸움에만 쓰고, 정형 연습은 늘 맑다.
## 어느 날씨일지는 지도가 정한다(BattleCalc.sky) — 같은 달 같은 땅의 날씨는 늘 같으므로, 다음 달을 기다리는 것도 수다.

const Works = preload("res://src/render/works.gd")

## say = 작전 회의와 출병 창에 보일 한 줄. bow·reach·cav·pace = 쇠뇌의 힘 · 닿는 거리 · 기병의 힘 · 걸음의 곱, plot = 비책의 곱
## bg = 하늘과 먼 안개의 빛, amb·sun = 둘레 빛과 해(색, 세기), rot = 해의 자리, fog = 안개가 시작하는 거리와 다 덮는 거리, paper = 먹그림의 종이빛
const SKY := {
	"clear": {"name": "맑음", "hanja": "晴", "say": "", "plot": {},
		"bg": Color(0.937, 0.902, 0.824), "amb": Color(0.80, 0.85, 0.93), "amb_e": 0.46, "sun": Color(1.0, 0.905, 0.755), "sun_e": 1.95,
		"rot": Vector3(-31.0, -68.0, 0.0), "fog": Vector2(45.0, 300.0), "paper": Color(0.937, 0.902, 0.824), "disc": 1.0},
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
	"night": {"name": "밤", "hanja": "夜", "say": "쇠뇌가 멀리 못 쏜다 · 매복과 의병이 잘 먹힌다", "reach": 0.82, "bow": 0.9,
		"plot": {"ambush": 1.3, "decoy": 1.25, "fire": 1.15},
		"bg": Color(0.135, 0.165, 0.235), "amb": Color(0.44, 0.54, 0.74), "sky": Color(0.33, 0.385, 0.505), "amb_e": 0.60, "sun": Color(0.68, 0.79, 1.0), "sun_e": 0.98,
		"rot": Vector3(-44.0, -142.0, 0.0), "fog": Vector2(34.0, 230.0), "paper": Color(0.66, 0.72, 0.82), "disc": 1.0},
}
## 지도에서 쓰는 날씨(밤은 열전의 싸움에만)
const ORDER := ["clear", "rain", "mist", "snow", "sand", "dusk"]
## 큰 바람(열전 팽성): 한낮이 어두컴컴해진다 — "窈冥晝晦"(『사기』 「항우본기」)
const STORM := {"bg": Color(0.50, 0.39, 0.25), "amb": Color(0.86, 0.74, 0.57), "amb_e": 0.70, "sun": Color(1.0, 0.78, 0.52), "sun_e": 0.55,
	"fog": Vector2(16.0, 105.0), "paper": Color(0.83, 0.72, 0.54)}
## 동틀 녘(열전 해하의 밤이 끝날 때): 붉은 해가 산 위로 올라온다
const DAWN := {"name": "동틀 녘", "hanja": "曉", "say": "", "plot": {}, "disc": 1.0,
	"bg": Color(0.915, 0.790, 0.715), "sky": Color(0.955, 0.885, 0.845), "amb": Color(0.76, 0.79, 0.93), "amb_e": 0.74, "sun": Color(1.0, 0.80, 0.62), "sun_e": 1.18,
	"rot": Vector3(-17.0, 28.0, 0.0), "fog": Vector2(32.0, 215.0), "paper": Color(0.950, 0.895, 0.835)}
var id := "clear"
var dark := false                      # 밤이라 화면 글씨를 밝게 써야 하나
var s: Dictionary = SKY["clear"]
var battle = null
var _mats: Array[ShaderMaterial] = []
var _fog := Vector2.ZERO       # 지금 안개가 시작하는 거리와 다 덮는 거리(하늘로 올라갈 때 여기서부터 걷는다)
var _gale := -1.0              # 큰 바람의 세기(음수면 그런 싸움이 아니다)
var _gale_mats: Array[ShaderMaterial] = []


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


## 전장의 공기(ink_post): 땅에 깔린 안개 · 구름의 그늘 · 해 곁의 빛무리 · 몸의 테두리에 도는 하늘빛의 세기
const AIR := {"clear": Vector4(1.15, 0.55, 1.05, 0.46), "rain": Vector4(0.95, 0.0, 0.0, 0.30), "mist": Vector4(1.25, 0.0, 0.25, 0.30), "snow": Vector4(0.80, 0.25, 0.15, 0.36),
	"sand": Vector4(0.90, 0.35, 0.60, 0.30), "dusk": Vector4(0.95, 0.45, 1.25, 0.46), "night": Vector4(0.80, 0.30, 0.45, 0.42)}


## 황토빛의 정도와 대치선에 깔린 흙먼지의 짙기(ink_post의 sepia · dust)
const GRADE := {"clear": Vector2(0.20, 0.62), "rain": Vector2(0.05, 0.0), "mist": Vector2(0.10, 0.12), "snow": Vector2(0.0, 0.0), "sand": Vector2(0.22, 0.80), "dusk": Vector2(0.12, 0.50), "night": Vector2(0.0, 0.10)}
const DUST := Color(0.735, 0.600, 0.410)
const SUN_R := 36.0                      # 붉은 해의 반지름(420미터 밖)


## 하늘 꼭대기의 빛깔(지평선은 SKY의 bg): 한낮은 옅은 옥빛, 해 질 녘은 보랏빛으로 넘어간다. a = 세기
const ZENITH := {"clear": Color(0.760, 0.795, 0.785, 0.80), "rain": Color(0.500, 0.520, 0.540, 0.75), "mist": Color(0.835, 0.840, 0.830, 0.60), "snow": Color(0.640, 0.675, 0.725, 0.75),
	"sand": Color(0.690, 0.565, 0.400, 0.70), "dusk": Color(0.420, 0.350, 0.455, 0.88), "night": Color(0.065, 0.085, 0.150, 0.75), "dawn": Color(0.560, 0.625, 0.745, 0.80), "storm": Color(0.400, 0.315, 0.205, 0.75)}
var _top := Color(0, 0, 0, -1.0)          # 하루가 흐르거나 큰 바람이 불어 정해 둔 것이 있으면(a >= 0) ZENITH 대신


## 지금의 해와 하늘빛을 후처리와 몸의 테두리 빛에 옮긴다. up = 카메라가 하늘에 있는 만큼(지휘 화면에서는 안개를 걷는다)
func _air(up := 0.0) -> void:
	if battle == null or battle.post_mat == null:
		return
	var f = battle.field
	var a: Vector4 = AIR.get(id, AIR["clear"])
	var p: ShaderMaterial = battle.post_mat
	p.set_shader_parameter("air", Vector3(a.x * (1.0 - up), a.y * (1.0 - 0.5 * up), a.z * (1.0 - up)))
	p.set_shader_parameter("air_col", (f.env as Environment).fog_light_color)
	p.set_shader_parameter("sun_dir", (f.sun_light as DirectionalLight3D).basis.z.normalized())
	p.set_shader_parameter("sun_col", f.sun_light.light_color)
	p.set_shader_parameter("zenith", _top if _top.a >= 0.0 else ZENITH.get(id, ZENITH["clear"]))
	# 해: 판때기 대신 후처리가 하늘에 그린다. 밤의 달은 판 그대로
	var shown: bool = f.sun_disc != null and f.sun_disc.visible and id != "night"
	if f.sun_disc != null:
		f.sun_disc.layers = 0 if shown else 1
	p.set_shader_parameter("sun_r", SUN_R * f.sun_disc.scale.x if shown else 0.0)
	if shown:
		var red = f.sun_disc.material_override.get_shader_parameter("col")
		p.set_shader_parameter("sun_at", f.sun_disc.position)
		p.set_shader_parameter("sun_ink", red if red != null else Color(0.72, 0.16, 0.12))
		p.set_shader_parameter("halo_k", float(SKY[id].disc) if SKY.has(id) else 1.0)
	var g: Vector2 = GRADE.get(id, GRADE["clear"])
	p.set_shader_parameter("sepia", g.x)
	p.set_shader_parameter("dust", Color(DUST, g.y * (1.0 - up)))
	var to: Vector3 = f.sun_light.basis.z.normalized()
	f.haze(1.0 - clampf((_fog.y - 90.0) / 210.0, 0.0, 1.0))
	f.ground_material().set_shader_parameter("sun_xz", Vector2(to.x, to.z).normalized())
	for h in f.hills:
		h.set_shader_parameter("sun_xz", Vector2(to.x, to.z))
	var sky: Color = (f.env as Environment).ambient_light_color.lerp(f.sun_light.light_color, 0.35)
	RenderingServer.global_shader_parameter_set("rim_sky", Color(sky.r, sky.g, sky.b, a.w))


## 전장의 빛을 바꾸고 하늘에서 내리는 것을 얹는다
func setup(b) -> void:
	battle = b
	_fog = s.fog
	_top.a = -1.0
	load("res://src/battle/fx.gd").smoke_shade(Color(0.20, 0.215, 0.27) if id == "night" else Color.WHITE)
	if id in ["clear", "dusk"]:
		# 볕 속에 떠도는 먼지와 마른 풀씨
		_fall(110, Vector3(26, 9, 26), Vector3(1.5, -0.22, 0.6), Vector2(0.034, 0.034), Color(1.0, 0.965, 0.87, 0.62), 0.55, true, Color(0.50, 0.40, 0.24, 0.55))
	if id == "clear":
		_air()
		return
	var f = b.field
	var e: Environment = f.env
	e.background_color = s.get("sky", s.bg)
	e.fog_light_color = s.bg
	f.set_mist(s.bg)
	dark = id == "night"
	e.fog_depth_begin = s.fog.x
	e.fog_depth_end = s.fog.y
	e.fog_depth_curve = 1.0 if id == "mist" else 1.25
	e.ambient_light_color = s.amb
	e.ambient_light_energy = s.amb_e
	f.sun_light.light_color = s.sun
	f.sun_light.light_energy = s.sun_e
	f.sun_light.rotation_degrees = s.rot
	f.sun_light.shadow_opacity = {"rain": 0.35, "mist": 0.45, "snow": 0.30, "sand": 0.7}.get(id, 1.0)
	f.sun_light.shadow_blur = {"rain": 2.0, "mist": 2.4, "snow": 2.6}.get(id, 1.0)          # 구름 낀 날의 그림자는 번진다(눈밭에 각진 잿빛 조각으로 남지 않게)
	if f.sun_disc != null:
		f.sun_disc.visible = s.disc > 0.0
		if s.disc < 1.0:
			f.sun_disc.material_override.set_shader_parameter("col", Color(0.72, 0.16, 0.12).lerp(s.bg, 1.0 - s.disc))
		if id == "dusk":
			f.sun_disc.position = Vector3(-150.0, 62.0, -420.0)
			f.sun_disc.scale = Vector3.ONE * 1.35
		elif id == "night":
			_moon(f.sun_disc)
	b.post_mat.set_shader_parameter("paper", s.paper)
	Works.mood("lamp", {"night": 1.0, "dusk": 0.45}.get(id, 0.0))
	f.set_ground("snow", 1.0 if id == "snow" else 0.0)
	f.set_ground("wet", 1.0 if id == "rain" else 0.0)
	f.set_grass({"rain": 1.5, "sand": 3.4, "snow": 0.7}.get(id, 1.0), 1.0 if id == "snow" else 0.0)
	match id:
		"rain":
			_fall(2300, Vector3(30, 18, 30), Vector3(-4.0, -25.0, 2.0), Vector2(0.021, 1.25), Color(0.13, 0.14, 0.16, 0.50), 0.0, false, Color(0.95, 0.95, 0.92, 0.62))
			_splash(260)
		"snow":
			_fall(1500, Vector3(36, 18, 36), Vector3(-1.3, -1.7, 0.6), Vector2(0.075, 0.075), Color(0.99, 0.99, 0.98, 0.95), 0.55, true)
		"sand":
			_fall(760, Vector3(42, 11, 42), Vector3(17.0, -0.8, 5.0), Vector2(0.026, 2.6), Color(0.50, 0.37, 0.22, 0.42), 0.0, false, Color(0.96, 0.88, 0.72, 0.50))
	air_back()
	_air()


## 날씨의 소리(비·바람). 대계의 물소리·불소리가 끝나면 다시 부른다
func air_back() -> void:
	var loop: String = {"rain": "rain", "sand": "wind", "snow": "wind"}.get(id, "")
	Game.air(loop, {"rain": 1.0, "sand": 1.0, "snow": 0.45}.get(id, 0.0))


func _exit_tree() -> void:
	Game.air("", 0.0)


## 붉은 해 자리에 뜨는 달: 옅은 얼룩과 달무리
func _moon(disc: MeshInstance3D) -> void:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); }
void fragment() {
	vec2 c = (UV - 0.5) * 2.0;
	float d = length(c) * 3.4;
	float stain = n(c * 7.0 + 3.0) * 0.6 + n(c * 15.0) * 0.4;
	vec3 face = mix(vec3(0.98, 0.95, 0.85), vec3(0.80, 0.80, 0.78), smoothstep(0.42, 0.78, stain));
	float disc = 1.0 - smoothstep(0.96, 1.02, d);
	float halo = exp(-max(0.0, d - 1.0) * 1.5) * 0.42 * (1.0 - smoothstep(2.6, 3.4, d));
	ALBEDO = mix(vec3(0.80, 0.84, 0.92), face, disc);
	ALPHA = max(disc, halo);
}
"""
	m.render_priority = 10
	disc.material_override = m
	disc.scale = Vector3.ONE * 2.7
	disc.position = Vector3(-150.0, 178.0, -430.0)


## 밤이 새고 해가 뜬다. at = 해가 뜨는 자리
func dawn(at: Vector3) -> void:
	var f = battle.field
	var e: Environment = f.env
	f.set_mist(DAWN.bg)
	dark = false
	s = DAWN                # 밤이 주던 것(짧은 쇠뇌·매복)도 여기서 끝난다
	load("res://src/battle/fx.gd").smoke_shade(Color(0.95, 0.82, 0.76))
	e.background_color = DAWN.sky
	e.fog_light_color = DAWN.bg
	e.ambient_light_color = DAWN.amb
	e.ambient_light_energy = DAWN.amb_e
	f.sun_light.light_color = DAWN.sun
	f.sun_light.light_energy = DAWN.sun_e
	f.sun_light.rotation_degrees = DAWN.rot
	battle.post_mat.set_shader_parameter("paper", DAWN.paper)
	Works.mood("lamp", 0.35)
	_fog = DAWN.fog
	_top = ZENITH.dawn
	rise(0.0)
	var m := ShaderMaterial.new()
	m.shader = f._sun_shader()
	f.sun_disc.material_override = m
	f.sun_disc.scale = Vector3.ONE * 1.25
	f.sun_disc.position = at


## 해가 지고 밤이 된다(열전 「해하」의 끝). 화면이 먹으로 덮인 사이에 부른다
func nightfall() -> void:
	choose("night")
	setup(battle)
	rise(0.0)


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
	f.set_mist(bg)
	e.background_color = bg
	e.fog_light_color = bg
	e.ambient_light_color = a.amb.lerp(b.amb, u)
	e.ambient_light_energy = lerpf(a.amb_e, b.amb_e, u)
	f.sun_light.light_color = a.sun.lerp(b.sun, u)
	f.sun_light.light_energy = lerpf(a.sun_e, b.sun_e, u)
	f.sun_light.rotation_degrees = (a.rot as Vector3).lerp(b.rot, u)
	battle.post_mat.set_shader_parameter("paper", a.paper.lerp(b.paper, u))
	Works.mood("lamp", 0.45 * u)
	_top = (ZENITH.clear as Color).lerp(ZENITH.dusk, u)
	_air()


## 카메라가 하늘로 올라가면(지휘 화면) 안개를 걷고 내리는 것을 옅게 해 부대가 보이게 한다. k = 0(땅) ~ 1(하늘)
func rise(k: float) -> void:
	var e: Environment = battle.field.env
	e.fog_depth_begin = lerpf(_fog.x, 120.0, k)
	e.fog_depth_end = lerpf(_fog.y, 300.0, k)
	_air(k)
	for m in _mats:
		m.set_shader_parameter("thin", (1.0 - 0.72 * k) * (maxf(0.0, _gale) if m in _gale_mats else 1.0))


## 큰 바람을 미리 마련한다(처음엔 보이지 않는다)
func gale_ready() -> void:
	var n0 := _mats.size()
	_fall(1100, Vector3(46, 12, 46), Vector3(14.0, -0.7, 21.0), Vector2(0.03, 2.9), Color(0.42, 0.30, 0.17, 0.5), 0.0, false, Color(0.95, 0.84, 0.63, 0.5))
	for k in range(n0, _mats.size()):
		_gale_mats.append(_mats[k])
	_gale = 0.0
	rise(0.0)


## 바람의 세기 k(0 고요 ~ 1 큰 바람): 빛 · 안개 · 모래 · 풀 · 소리
func gust(k: float) -> void:
	k = clampf(k, 0.0, 1.0)
	if _gale < 0.0:
		gale_ready()
	if absf(k - _gale) < 0.004 and k > 0.0 and k < 1.0:
		return
	_gale = k
	var f = battle.field
	var e: Environment = f.env
	var bg: Color = s.bg.lerp(STORM.bg, k)
	f.set_mist(bg)
	e.background_color = bg
	e.fog_light_color = bg
	e.ambient_light_color = s.amb.lerp(STORM.amb, k)
	e.ambient_light_energy = lerpf(s.amb_e, STORM.amb_e, k)
	f.sun_light.light_color = s.sun.lerp(STORM.sun, k)
	f.sun_light.light_energy = lerpf(s.sun_e, STORM.sun_e, k)
	f.sun_light.shadow_opacity = lerpf(1.0, 0.45, k)
	if f.sun_disc != null:
		f.sun_disc.visible = k < 0.72
	battle.post_mat.set_shader_parameter("paper", s.paper.lerp(STORM.paper, k))
	_fog = (s.fog as Vector2).lerp(STORM.fog, pow(k, 0.6))
	f.set_grass(1.0 + 3.4 * k, 0.0)
	_top = (ZENITH.get(id, ZENITH["clear"]) as Color).lerp(ZENITH.storm, k)
	Game.air("wind" if k > 0.03 else "", k)
	rise(0.0 if battle.war == null or battle.war.view == null else smoothstep(0.0, 1.0, float(battle.war.view.k)))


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
