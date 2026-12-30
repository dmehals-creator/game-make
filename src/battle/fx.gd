extends Node3D
## 효과: 먹물·핏빛 튐, 칼 궤적, 충격 고리, 땅에 번지는 먹. 반투명 효과는 수묵 후처리 뒤에 그린다(render_priority 10).

const Battlefield = preload("res://src/battle/battlefield.gd")

const PRIO := 10

var traces = null                      # 싸움이 남긴 흔적(traces.gd)
var _bursts: Array = []
var _bi := 0
var _wets: Array = []                 # 물보라(spray)
var _wi := 0
var _trails := {}
var _trail_mat: ShaderMaterial
const RING_N := 60
# 셰이더는 종류마다 한 번만 만든다: 때릴 때마다 새로 만들면 그때마다 다시 옮겨 적느라 화면이 멈칫할 수 있다
var _shaders := {}


func _ready() -> void:
	for i in 28:
		var p := CPUParticles3D.new()
		p.emitting = false
		p.one_shot = true
		p.amount = 18
		p.lifetime = 0.55
		p.explosiveness = 0.95
		p.direction = Vector3(0, 1, 0)
		p.spread = 70.0
		p.gravity = Vector3(0, -14, 0)
		p.initial_velocity_min = 2.5
		p.initial_velocity_max = 6.5
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.4
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.12
		sm.radial_segments = 6
		sm.rings = 3
		p.mesh = sm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.render_priority = PRIO
		p.material_override = m
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		_bursts.append(p)
	var tm := ShaderMaterial.new()
	tm.shader = _sh("trail", """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec4 ink : source_color = vec4(0.09, 0.08, 0.07, 1.0);
uniform vec4 red : source_color = vec4(0.7, 0.15, 0.12, 1.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	// UV.x 칼을 따라(0 밑동 ~ 1 끝) · UV.y 나이(0 새 획 ~ 1 마름) · UV2.x 끝이 지나온 길이 · UV2.y 큰 기술
	float v = UV.x;
	float hair = n(vec2(v * 22.0, UV2.x * 0.9)) * 0.62 + n(vec2(v * 58.0, UV2.x * 2.6)) * 0.38;
	float body = smoothstep(0.0, 0.5, v) * smoothstep(1.0, 0.95, v);
	float dry = 0.16 + UV.y * 0.72 + (1.0 - v) * 0.4 - UV2.y * 0.1;
	float tipline = smoothstep(0.8, 0.9, v) * UV2.y;
	ALBEDO = mix(ink.rgb, red.rgb, tipline * 0.9);
	ALPHA = body * smoothstep(dry - 0.16, dry + 0.12, hair) * mix(0.8, 0.92, UV2.y) * smoothstep(1.0, 0.7, UV.y);
	// 갓 그은 획의 끝에 서는 칼빛: 가늘고 희게, 번짐이 붙을 만큼 밝다
	float gleam = smoothstep(0.905, 0.945, v) * smoothstep(1.0, 0.965, v) * smoothstep(0.42, 0.0, UV.y);
	ALBEDO = mix(ALBEDO, vec3(1.55, 1.48, 1.30) * mix(1.0, 1.35, UV2.y), gleam);
	ALPHA = max(ALPHA, gleam * 0.95);
}
""")
	tm.render_priority = PRIO
	_trail_mat = tm
	_warm()


## 싸움이 시작될 때 안 보이는 먼 곳에 한 번씩 그려 둔다: 첫 타격에서 셰이더를 옮겨 적느라 멈칫하지 않게
func _warm() -> void:
	var far := Vector3(0, 0, 900)
	ring(far, 3.0, true, 0.2)
	stain(far, 1.0)
	volley_mark(far, 2.0, 0.2)
	var l := line_mark(far, Vector3.FORWARD, 2.0, 0.5, 0.2)
	get_tree().create_timer(0.5).timeout.connect(func() -> void:
		if is_instance_valid(l):
			l.queue_free())


## 모든 효과를 땅속에서 한 번씩: 카메라가 보는 쪽이라 그래픽 카드가 셰이더를 미리 옮겨 적고, 땅에 가려 보이지는 않는다.
## at = 카메라 앞 땅 밑의 한 점(싸움을 여는 화면에서 battle.gd가 부른다)
func warm_all(at: Vector3) -> void:
	var keep = traces
	traces = null                                  # 그을린 자국은 남기지 않는다
	ring(at, 3.0, false, 0.3)
	stain(at, 1.0, true)
	crack(at, 1.0)
	volley_mark(at, 2.0, 0.3)
	var l := line_mark(at, Vector3.FORWARD, 2.0, 0.5, 0.3)
	splash(at, Vector3.DOWN, true, true)
	arrows(at, 2.0, 4)
	var level := func(_p: Vector2) -> float: return at.y          # volley와 path_arrow는 자리(Vector2) 하나로 높이를 묻는다
	volley(PackedVector2Array([Vector2(at.x, at.z)]), Vector2(at.x + 2.0, at.z), 1.0, 0.3, level, false, 0.5, 0.05)
	volley(PackedVector2Array([Vector2(at.x, at.z)]), Vector2(at.x + 2.0, at.z), 1.0, 0.3, level, true, 0.5, 0.05)
	var pa := path_arrow([Vector2(at.x, at.z), Vector2(at.x + 3.0, at.z)], Game.HAN, 0.6, level, 0.4)
	dust(at, 1.0, 6, 0.4)
	_shards(at)
	var f := fire(at, 0.8, 0.4, 0.0)
	get_tree().create_timer(0.6).timeout.connect(func() -> void:
		douse(f, 0.1)
		for n in [l, pa]:
			if n != null and is_instance_valid(n):
				n.queue_free())
	traces = keep


func _sh(kind: String, code: String) -> Shader:
	if not _shaders.has(kind):
		var sh := Shader.new()
		sh.code = code
		_shaders[kind] = sh
	return _shaders[kind]


## 물보라: 얕은 강을 디딘 발치에서 튀는 물방울
func spray(at: Vector3, dir: Vector3, big: bool = false) -> void:
	if _wets.is_empty():
		var g := Gradient.new()
		g.set_color(0, Color(0.90, 0.89, 0.83, 0.92))
		g.set_color(1, Color(0.62, 0.66, 0.64, 0.0))
		for i in 8:
			var q: CPUParticles3D = _bursts[0].duplicate()
			q.material_override = _bursts[0].material_override
			q.color_ramp = g
			q.spread = 42.0
			q.lifetime = 0.5
			q.gravity = Vector3(0, -11, 0)
			q.scale_amount_min = 0.25
			q.scale_amount_max = 0.8
			add_child(q)
			_wets.append(q)
	var p: CPUParticles3D = _wets[_wi]
	_wi = (_wi + 1) % _wets.size()
	p.global_position = at
	p.direction = (dir * 0.7 + Vector3.UP).normalized()
	p.amount = 22 if big else 11
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 4.6 if big else 3.0
	p.restart()
	p.emitting = true


## 튐: 먹(검정) 또는 피(붉은 먹)
func splash(at: Vector3, dir: Vector3, red: bool, big: bool = false) -> void:
	var p: CPUParticles3D = _bursts[_bi]
	_bi = (_bi + 1) % _bursts.size()
	p.global_position = at
	var c := Game.BLOOD if red and Game.settings.blood else Game.INK
	var g := Gradient.new()
	g.set_color(0, Color(c.r, c.g, c.b, 0.95))
	g.set_color(1, Color(c.r, c.g, c.b, 0.0))
	p.color_ramp = g
	p.direction = (dir.normalized() + Vector3(0, 0.8, 0)).normalized()
	p.amount = 30 if big else 16
	p.initial_velocity_max = 9.0 if big else 6.5
	p.restart()
	p.emitting = true


## 칼끝 궤적: 붓으로 그은 획. 매 프레임 칼 밑동과 끝을 넣으면 사이를 둥글게 이어 그린다. active가 거짓이면 마르며 사라져 간다.
## who = 누구의 칼인가(0 한신 · 1~3 동료 · 9 적장) · reach = 칼끝 너머로 획이 뻗는 길이(m, 실제로 베는 거리가 눈에 보이게)
func trail(who: int, base: Vector3, tip: Vector3, active: bool, delta: float, heavy: bool = false, reach: float = 0.2) -> void:
	if not _trails.has(who):
		if not active:
			return
		_trails[who] = Trail.new(self, _trail_mat)
	_trails[who].tick(base, tip, active, delta, heavy, reach)


class Trail:
	const SEC := 0.2        # 획이 마르는 시간
	const CUT := 4          # 두 프레임 사이를 몇으로 나눠 둥글게
	const STEP := 0.12      # 끝이 이만큼(m)은 움직여야 새 점을 놓는다
	var mesh := ImmediateMesh.new()
	var pts: Array = []     # [밑동, 끝, 남은 시간, 끝이 지나온 길이, 큰 기술인가, 획의 시작인가]
	var off := true

	func _init(parent: Node3D, mat: Material) -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.extra_cull_margin = 40.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)

	func tick(base: Vector3, tip: Vector3, active: bool, delta: float, heavy: bool, reach: float) -> void:
		if not active and pts.is_empty():
			off = true
			return
		for e in pts:
			e[2] -= delta
		while pts.size() > 0 and pts[0][2] <= 0.0:
			pts.pop_front()
		if active:
			var t := tip + (tip - base).normalized() * reach
			var b := base.lerp(t, 0.15)
			var fresh := off or pts.is_empty()
			var moved := 0.0 if fresh else t.distance_to(pts[-1][1])
			if not fresh and pts.size() >= 2 and not pts[-1][5] and t.distance_to(pts[-2][1]) < STEP:
				# 칼이 거의 멈췄으면 점을 늘리지 않고 끝점만 옮긴다(먹이 한곳에 뭉치지 않게)
				pts[-1] = [b, t, SEC, float(pts[-1][3]) + moved, pts[-1][4], false]
			else:
				pts.append([b, t, SEC, 0.0 if fresh else float(pts[-1][3]) + moved, 1.0 if heavy else 0.0, fresh])
		off = not active
		mesh.clear_surfaces()
		var at := 0
		while at < pts.size():
			var end := at + 1
			while end < pts.size() and not pts[end][5]:
				end += 1
			if end - at >= 2:
				mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
				for k in range(at, end - 1):
					for q in CUT:
						_put(pts[maxi(at, k - 1)], pts[k], pts[k + 1], pts[mini(end - 1, k + 2)], float(q) / CUT)
				_put(pts[end - 1], pts[end - 1], pts[end - 1], pts[end - 1], 0.0)
				mesh.surface_end()
			at = end

	func _put(p0: Array, p1: Array, p2: Array, p3: Array, u: float) -> void:
		var age := clampf(1.0 - lerpf(p1[2], p2[2], u) / SEC, 0.0, 1.0)
		var run := lerpf(p1[3], p2[3], u)
		for side in 2:
			var a: Vector3 = p1[side]
			mesh.surface_set_uv(Vector2(float(side), age))
			mesh.surface_set_uv2(Vector2(run, lerpf(p1[4], p2[4], u)))
			mesh.surface_add_vertex(a.cubic_interpolate(p2[side], p0[side], p3[side], u))


## 땅 위로 퍼지는 먹 고리: 한 붓에 그은 동그라미. 땅의 높낮이를 따라 눕고, 붓이 마르듯 갈라지며 사라진다
func ring(at: Vector3, radius: float, red: bool = false, dur: float = 0.45) -> void:
	var y0 := Battlefield.ground_at(at.x, at.z)
	var band := clampf(radius * 0.28, 0.4, 1.8) / radius          # 큰 고리라도 붓은 그만큼 굵어지지 않는다
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in RING_N + 1:
		var a := TAU * i / RING_N
		var d := Vector2(cos(a), sin(a)) * radius
		var h := Battlefield.ground_at(at.x + d.x, at.z + d.y) - y0
		for k in 2:
			var r := 1.06 - band * (1 - k)
			st.set_uv(Vector2(float(i) / RING_N, float(k)))
			st.add_vertex(Vector3(d.x * r, h, d.y * r))
	for i in RING_N:
		for k in [0, 1, 2, 2, 1, 3]:
			st.add_index(i * 2 + k)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = _sh("ring", """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec4 col : source_color = vec4(0.1, 0.09, 0.08, 1.0);
uniform float k = 0.3;
uniform float fade = 1.0;
uniform float seed = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233)) + seed) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { VERTEX.xz *= k; VERTEX.y *= k; }
void fragment() {
	float a = fract(UV.x + seed);
	float w = mix(1.0, 0.5, a) * (0.84 + 0.16 * n(vec2(a * 11.0, 3.0)));
	float e = abs(UV.y - 0.52 - 0.06 * (n(vec2(a * 6.0, 9.0)) - 0.5)) / (0.5 * w);
	float body = smoothstep(1.0, 0.8, e) * smoothstep(0.0, 0.01, a) * smoothstep(1.0, 0.95, a);
	float hair = n(vec2(a * 7.0, UV.y * 24.0)) * 0.6 + n(vec2(a * 60.0, UV.y * 38.0)) * 0.4;
	float dry = mix(0.08, 0.5, a * a) + (1.0 - fade) * 0.55;
	ALBEDO = col.rgb;
	ALPHA = body * smoothstep(dry - 0.12, dry + 0.12, hair) * min(1.0, fade * 1.6) * 0.86;
}
""")
	m.render_priority = PRIO
	m.set_shader_parameter("col", Game.HAN if red else Game.INK)
	m.set_shader_parameter("seed", randf())
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = Vector3(at.x, y0 + 0.13, at.z)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("k", v), 0.3, 1.0, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("fade", v), 1.0, 0.0, dur * 1.5)
	tw.chain().tween_callback(mi.queue_free)


## 땅에 번진 먹 얼룩(몇 초 뒤 사라짐)
func stain(at: Vector3, radius: float, red: bool = false) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(radius * 2.0, radius * 2.0)
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = _sh("stain", """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec4 col : source_color = vec4(0.1, 0.09, 0.08, 1.0);
uniform float alpha = 0.8;
uniform float seed = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233)) + seed) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 c = UV - 0.5;
	float d = length(c) * 2.0;
	float edge = 0.55 + n(UV * 7.0) * 0.35 + n(UV * 19.0) * 0.15;
	float a = smoothstep(edge, edge - 0.08, d);
	float drops = step(0.93, n(UV * 23.0)) * smoothstep(1.0, 0.6, d);
	ALBEDO = col.rgb;
	ALPHA = max(a, drops) * alpha;
}
""")
	var c := Game.BLOOD if red and Game.settings.blood else Game.INK
	m.set_shader_parameter("col", c)
	m.set_shader_parameter("seed", randf() * 100.0)
	m.render_priority = PRIO - 1
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = Vector3(at.x, Battlefield.ground_at(at.x, at.z) + 0.07, at.z)
	mi.rotation.y = randf() * TAU
	var tw := mi.create_tween()
	tw.tween_interval(2.5)
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("alpha", v), 0.8, 0.0, 1.5)
	tw.tween_callback(mi.queue_free)


## 땅이 갈라진 자국: 가운데에서 뻗는 먹 금이 순식간에 자랐다가 천천히 스민다
func crack(at: Vector3, radius: float) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(radius * 2.0, radius * 2.0)
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = _sh("crack", """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float grow = 0.2;
uniform float alpha = 0.9;
uniform float seed = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233)) + seed) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 c = (UV - 0.5) * 2.0;
	float d = length(c);
	float a = atan(c.y, c.x) + (n(vec2(d * 5.0, 2.0)) - 0.5) * 0.9 + (n(vec2(d * 15.0, 7.0)) - 0.5) * 0.28;
	float best = 0.0;
	for (int i = 0; i < 11; i++) {
		float t = (float(i) + (h(vec2(float(i), 3.0)) - 0.5) * 0.8) / 11.0 * 6.28318 - 3.14159;
		float len = mix(0.45, 1.0, h(vec2(float(i), 9.0)));
		float da = abs(mod(a - t + 3.14159, 6.28318) - 3.14159) * d;
		float w = 0.045 * (1.0 - d / len) + 0.004;
		best = max(best, smoothstep(w, w * 0.35, da) * step(d, len * grow) * step(0.0, len - d));
	}
	float pit = smoothstep(0.2, 0.05, d + (n(UV * 13.0) - 0.5) * 0.12);
	ALBEDO = vec3(0.075, 0.062, 0.05);
	ALPHA = max(best, pit * 0.75) * alpha;
}
""")
	m.set_shader_parameter("seed", randf() * 100.0)
	m.render_priority = PRIO - 1
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = Vector3(at.x, Battlefield.ground_at(at.x, at.z) + 0.08, at.z)
	mi.rotation.y = randf() * TAU
	var tw := mi.create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("grow", v), 0.25, 1.0, 0.16).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.6)
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("alpha", v), 0.9, 0.0, 1.8)
	tw.tween_callback(mi.queue_free)


## 쇠뇌 예고: 붉은 먹 원이 차오른다
## 땅에 그리는 예고 원. 조군 쇠뇌는 붉은색, 한군 쇠뇌는 먹색.
func volley_mark(at: Vector3, radius: float, dur: float, col := Color(0.7, 0.15, 0.12)) -> Node3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(radius * 2.0, radius * 2.0)
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = _sh("volley", """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float fill = 0.0;
uniform vec4 col : source_color = vec4(0.7, 0.15, 0.12, 1.0);
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float ring = smoothstep(0.86, 0.9, d) * smoothstep(1.0, 0.96, d);
	float inner = step(d, fill) * 0.28;
	float tick = step(0.5, fract(atan(UV.y - 0.5, UV.x - 0.5) * 3.8197)) * smoothstep(0.7, 0.74, d) * smoothstep(0.82, 0.78, d);
	ALBEDO = col.rgb;
	ALPHA = max(max(ring, inner), tick * 0.6) * 0.9;
}
""")
	m.set_shader_parameter("col", col)
	m.render_priority = PRIO
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = Vector3(at.x, at.y + 0.09, at.z)
	var tw := mi.create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("fill", v), 0.0, 1.0, dur)
	tw.tween_callback(mi.queue_free)
	return mi


## 극병 찌르기 예고: 땅에 붉은 띠가 병사 쪽에서 앞으로 차오른다(at = 띠의 시작, dir = 앞)
func line_mark(at: Vector3, dir: Vector3, length: float, width: float, dur: float) -> Node3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(width * 2.0, length)
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = _sh("line", """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float fill = 0.0;
uniform vec4 col : source_color = vec4(0.75, 0.12, 0.1, 1.0);
void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float along = 1.0 - UV.y;
	float edge = smoothstep(0.78, 0.86, x) * smoothstep(1.0, 0.94, x);
	float inner = step(along, fill) * 0.32 * (1.0 - x * 0.5);
	float tip = smoothstep(0.92, 1.0, along) * step(x, 1.0 - (along - 0.92) * 10.0) * 0.6;
	ALBEDO = col.rgb;
	ALPHA = max(max(edge * 0.85, inner), tip) * smoothstep(0.0, 0.04, along);
}
""")
	m.render_priority = PRIO
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var d := Vector3(dir.x, 0, dir.z).normalized()
	mi.global_position = at + d * length * 0.5 + Vector3(0, 0.1, 0)
	mi.rotation.y = atan2(d.x, d.z)
	var tw := mi.create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("fill", v), 0.0, 1.0, dur)
	return mi


## 나는 화살: 멀리서는 눈에 띄게 굵고, 카메라 곁을 스칠 때는 진짜 굵기로 가늘어진다(굵은 막대처럼 보이지 않게).
## 대는 나무, 촉은 쇠, 뒤는 깃. 거칠기 0.25 = 먹선을 긋지 않는다(ink_post). half = 길이의 반(미터)
static var _bolt_sh: Shader = null
static func bolt_mat(half: float, burning := false) -> ShaderMaterial:
	if _bolt_sh == null:
		_bolt_sh = Shader.new()
		_bolt_sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float half_len = 0.575;
uniform float burning = 0.0;
varying float v_l;
void vertex() {
	float far = length((VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	v_l = VERTEX.z / half_len;          // -1 촉 ~ 1 깃
	VERTEX.xy *= clamp(far * 0.042, 0.26, 1.30) * (abs(v_l) > 0.5 && v_l > 0.0 ? 1.7 : 1.0);
}
void fragment() {
	vec3 c = mix(vec3(0.060, 0.034, 0.018), vec3(0.030, 0.031, 0.034), step(v_l, -0.84));
	c = mix(c, vec3(0.50, 0.46, 0.39), step(0.60, v_l));
	ALBEDO = mix(c, vec3(1.0, 0.27, 0.022), burning);
	ROUGHNESS = 0.25;
}
"""
	var m := ShaderMaterial.new()
	m.shader = _bolt_sh
	m.set_shader_parameter("half_len", half)
	m.set_shader_parameter("burning", 1.0 if burning else 0.0)
	return m


## 화살 비: 가는 먹줄이 떨어져 땅에 박히고, 잠시 뒤 사라진다
func arrows(at: Vector3, radius: float, count := 36) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.03, 0.03, 0.9)
	mm.mesh = bm
	mm.instance_count = count
	var ends := []
	for i in count:
		var a := randf() * TAU
		var r := sqrt(randf()) * radius
		ends.append(Vector3(at.x + cos(a) * r, at.y + 0.2, at.z + sin(a) * r))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = bolt_mat(0.45)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(-70.0))
	var setter := func(k: float) -> void:
		for i in count:
			var e: Vector3 = ends[i]
			var h := (1.0 - k) * 14.0
			mm.set_instance_transform(i, Transform3D(tilt, e + Vector3(0, h + 0.3, -h * 0.35)))
	var tw := mi.create_tween()
	tw.tween_method(setter, 0.0, 1.0, 0.22)
	tw.tween_callback(func() -> void:
		splash(at + Vector3(0, 0.3, 0), Vector3.UP, false, true)
		if traces != null:
			traces.plant(ends, Vector3(0, 1.0, -0.36)))
	tw.tween_interval(0.05 if traces != null else 2.2)
	tw.tween_callback(mi.queue_free)


# ---------- 부대 싸움 ----------
## 쇠뇌대의 일제사격: 쏜 사람마다 화살 하나가 하늘로 솟았다가 적 위로 떨어진다
## tail이 있으면 그 길이만큼 붉은 먹 꼬리를 끌고, arch가 작을수록 머리 위로 낮게 난다
func volley(from: PackedVector2Array, at: Vector2, spread: float, fly: float, height: Callable, fire: bool = false, tail: float = 0.0, arch: float = 1.0) -> void:
	var n := from.size()
	if n == 0:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.045, 0.045, 1.15)
	mm.mesh = bm
	mm.instance_count = n
	var a := []
	var b := []
	var lag := PackedFloat32Array()
	for i in n:
		var p := from[i]
		a.append(Vector3(p.x, float(height.call(p)) + 1.5, p.y))
		var an := randf() * TAU
		var q := at + Vector2(cos(an), sin(an)) * sqrt(randf()) * spread
		b.append(Vector3(q.x, float(height.call(q)) + 0.15, q.y))
		lag.append(randf() * 0.16)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = bolt_mat(0.575, fire)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 60.0
	add_child(mi)
	# 불화살은 촉에 단 불덩이가 꼬리를 끌며 난다
	var glow: MultiMesh = null
	if fire:
		glow = MultiMesh.new()
		glow.transform_format = MultiMesh.TRANSFORM_3D
		glow.use_colors = true
		var gq := QuadMesh.new()
		gq.size = Vector2(1.0, 1.0)
		glow.mesh = gq
		glow.instance_count = n * 4
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.vertex_color_use_as_albedo = true
		gm.albedo_texture = _flame_tex()
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		gm.billboard_keep_scale = true
		gm.render_priority = PRIO + 3
		var gi := MultiMeshInstance3D.new()
		gi.multimesh = glow
		gi.material_override = gm
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gi.extra_cull_margin = 60.0
		mi.add_child(gi)
		for i in n:
			for q in 4:
				glow.set_instance_color(i * 4 + q, [Color(1.0, 0.86, 0.45, 1.0), Color(0.98, 0.52, 0.12, 0.85), Color(0.85, 0.24, 0.05, 0.6), Color(0.30, 0.10, 0.06, 0.38)][q])
	var streak: MultiMesh = null
	if tail > 0.0:
		streak = MultiMesh.new()
		streak.transform_format = MultiMesh.TRANSFORM_3D
		streak.mesh = _tail_mesh(tail)
		streak.instance_count = n
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.vertex_color_use_as_albedo = true
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		sm.render_priority = PRIO + 1
		var si := MultiMeshInstance3D.new()
		si.multimesh = streak
		si.material_override = sm
		si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		si.extra_cull_margin = 60.0
		mi.add_child(si)
	var top: float = (5.0 + a[0].distance_to(b[0]) * 0.22) * arch
	var put := func(k: float) -> void:
		for i in n:
			var u := clampf((k - lag[i]) / (1.0 - 0.16), 0.0, 1.0)
			var p0: Vector3 = a[i]
			var p1: Vector3 = b[i]
			var pos: Vector3 = p0.lerp(p1, u) + Vector3.UP * top * 4.0 * u * (1.0 - u)
			var d: Vector3 = (p1 - p0) + Vector3.UP * top * 4.0 * (1.0 - 2.0 * u)
			var bs := Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.98 else Vector3.RIGHT)
			mm.set_instance_transform(i, Transform3D(bs, pos))
			if streak != null:
				# 떠난 만큼만 꼬리가 자라고, 박히면 사라진다
				streak.set_instance_transform(i, Transform3D(bs.scaled_local(Vector3(1.0, 1.0, clampf(u * 4.0, 0.01, 1.0) if u < 1.0 else 0.001)), pos))
			if glow != null:
				for q in 4:
					var r: float = [0.42, 0.50, 0.46, 0.60][q] * (1.0 if u > 0.0 and u < 1.0 else 0.01)
					glow.set_instance_transform(i * 4 + q, Transform3D(Basis().scaled(Vector3.ONE * r), pos + d.normalized() * (0.5 - q * 0.42)))
	put.call(0.0)
	var tw := mi.create_tween()
	tw.tween_method(put, 0.0, 1.0, fly)
	if traces != null and not fire:
		tw.tween_callback(func() -> void:
			var way: Vector3 = a[0] - b[0]
			way.y = Vector2(way.x, way.z).length() * 1.15
			traces.plant(b, way))
	tw.tween_interval(0.05 if traces != null and not fire else 3.0)
	tw.tween_callback(mi.queue_free)


## 화살 뒤에 끌리는 먹 꼬리: 엇갈린 두 면, 촉 쪽은 짙고 끝은 가늘게 사라진다
static func _tail_mesh(long: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ink := Color(Game.HAN.r, Game.HAN.g, Game.HAN.b)
	for ax in [Vector3.RIGHT, Vector3.UP]:
		var cuts := [[-0.4, 0.05, 0.95], [long * 0.35, 0.042, 0.62], [long, 0.008, 0.0]]
		for k in 2:
			var p: Array = cuts[k]
			var q: Array = cuts[k + 1]
			var pts := [
				[ax * p[1] + Vector3.BACK * p[0], p[2]], [ax * -p[1] + Vector3.BACK * p[0], p[2]],
				[ax * -q[1] + Vector3.BACK * q[0], q[2]], [ax * q[1] + Vector3.BACK * q[0], q[2]]]
			for o in [0, 1, 2, 0, 2, 3]:
				st.set_color(Color(ink, float(pts[o][1])))
				st.set_normal(Vector3.UP)
				st.add_vertex(pts[o][0])
	return st.commit()


## 땅에 그리는 굵은 화살표: 적이 어디로 움직이려는지(붉은 먹) · 우리 명령(금빛). 돌려준 마디는 부른 쪽이 지운다.
func path_arrow(pts: Array, col: Color, width: float, height: Callable, dur: float) -> Node3D:
	# 꺾인 길을 부드럽게
	var line := PackedVector2Array()
	for i in range(1, pts.size()):
		var p0: Vector2 = pts[maxi(0, i - 2)]
		var p1: Vector2 = pts[i - 1]
		var p2: Vector2 = pts[i]
		var p3: Vector2 = pts[mini(pts.size() - 1, i + 1)]
		for k in 14:
			line.append(p1.cubic_interpolate(p2, p0, p3, k / 14.0))
	line.append(pts[-1])
	var total := 0.0
	for i in range(1, line.size()):
		total += line[i].distance_to(line[i - 1])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var run := 0.0
	var head := minf(5.5, total * 0.35)
	for i in line.size():
		var d := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		var side := Vector2(-d.y, d.x)
		if i > 0:
			run += line[i].distance_to(line[i - 1])
		var left := total - run
		# 끝은 화살촉처럼 벌어졌다가 뾰족하게
		var w := width * 0.5 * lerpf(0.45, 1.0, run / maxf(total, 0.1))
		if left < head:
			w = width * 1.15 * left / head
		for sgn in [-1.0, 1.0]:
			var q: Vector2 = line[i] + side * w * sgn
			st.set_uv(Vector2(run, 0.5 + 0.5 * sgn))
			st.set_uv2(Vector2(run / maxf(total, 0.1), 0.0))
			st.add_vertex(Vector3(q.x, float(height.call(q)) + 0.22, q.y))
	for i in line.size() - 1:
		for k in [0, 1, 2, 2, 1, 3]:
			st.add_index(i * 2 + k)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = _path_shader()
	m.set_shader_parameter("col", col)
	m.render_priority = PRIO
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if dur > 0.0:
		var tw := mi.create_tween()
		tw.tween_method(func(v: float) -> void: m.set_shader_parameter("fill", v), 0.0, 1.0, minf(0.8, dur * 0.3))
		tw.tween_interval(maxf(0.0, dur - 1.3))
		tw.tween_method(func(v: float) -> void: m.set_shader_parameter("fade", v), 1.0, 0.0, 0.5)
		tw.tween_callback(mi.queue_free)
	else:
		m.set_shader_parameter("fill", 1.0)
	return mi


static var _path_sh: Shader

static func _path_shader() -> Shader:
	if _path_sh == null:
		_path_sh = Shader.new()
		_path_sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec4 col : source_color = vec4(0.7, 0.15, 0.12, 1.0);
uniform float fill = 0.0;
uniform float fade = 1.0;
void fragment() {
	float e = abs(UV.y - 0.5) * 2.0;
	float flow = 0.72 + 0.28 * step(0.5, fract(UV.x * 0.28 - TIME * 1.1));
	float body = smoothstep(1.0, 0.82, e) * step(UV2.x, fill) * smoothstep(0.0, 0.08, UV2.x);
	ALBEDO = col.rgb;
	ALPHA = body * flow * 0.62 * fade;
}
"""
	return _path_sh


## 불: 땅에서 타오르는 자리(불화살). sec초 뒤 사그라든다
func fire(at: Vector3, radius: float, sec: float, glow: float = 1.0) -> Dictionary:
	if traces != null:
		traces.burn(at, radius * 1.25)
	# 불꽃: 붓으로 그린 혀 모양이 일렁이며 솟는다(셰이더가 모양과 색을 그림)
	var fl := CPUParticles3D.new()
	fl.amount = clampi(int(9.0 + radius * 7.0), 10, 26)
	fl.lifetime = 0.95
	fl.preprocess = 1.0
	fl.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fl.emission_box_extents = Vector3(radius * 0.85, 0.08, radius * 0.85)
	fl.direction = Vector3.UP
	fl.spread = 4.0
	fl.gravity = Vector3(0.25, 0.7, 0.0)
	fl.initial_velocity_min = 0.15
	fl.initial_velocity_max = 0.7
	var tiny := 1.0 if radius >= 0.3 else (0.56 if radius >= 0.2 else 0.4)          # 화덕 · 횃불
	fl.scale_amount_min = (0.75 + radius * 0.16) * tiny
	fl.scale_amount_max = (1.25 + radius * 0.34) * tiny
	var q := QuadMesh.new()
	q.size = Vector2(1.25, 2.1)
	q.center_offset = Vector3(0, 0.9, 0)
	fl.mesh = q
	fl.material_override = _fire_mat("flame", PRIO + 1)
	# 연기: 먹이 번지듯 뭉게뭉게 오르며 바람에 쏠린다
	var sm := CPUParticles3D.new()
	sm.amount = clampi(int(10.0 + radius * 7.0), 10, 30)
	sm.lifetime = 5.2
	sm.preprocess = 5.0
	sm.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sm.emission_sphere_radius = radius * 0.6
	sm.direction = Vector3.UP
	sm.spread = 9.0
	sm.gravity = Vector3(0.55, 0.12, 0.1)
	sm.initial_velocity_min = 1.8
	sm.initial_velocity_max = 2.7
	sm.scale_amount_min = (1.2 + radius * 0.34) * tiny
	sm.scale_amount_max = (1.8 + radius * 0.6) * tiny
	if tiny < 0.5:                                      # 횃불의 연기는 가늘게 이어져 오른다(드문드문 떠오르면 공처럼 보임)
		sm.amount = 22
		sm.lifetime = 3.0
		sm.preprocess = 3.0
		sm.spread = 4.0
		sm.initial_velocity_min = 0.95
		sm.initial_velocity_max = 1.15
		sm.gravity = Vector3(0.32, 0.05, 0.05)
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.45))
	sc.add_point(Vector2(1.0, 2.3))
	sm.scale_amount_curve = sc
	var q2 := QuadMesh.new()
	q2.size = Vector2(2.1, 2.1)
	sm.mesh = q2
	sm.material_override = _fire_mat("smoke", PRIO)
	# 불티
	var em := CPUParticles3D.new()
	em.amount = clampi(int(6.0 + radius * 5.0), 6, 18)
	em.lifetime = 1.7
	em.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	em.emission_sphere_radius = radius
	em.direction = Vector3.UP
	em.spread = 26.0
	em.gravity = Vector3(0.8, 0.9, 0.0)
	em.initial_velocity_min = 1.4
	em.initial_velocity_max = 4.2
	em.scale_amount_min = 0.5 * tiny
	em.scale_amount_max = 1.1 * tiny
	var q3 := QuadMesh.new()
	q3.size = Vector2(0.13, 0.13)
	em.mesh = q3
	var g := Gradient.new()
	g.set_color(0, Color(2.4, 1.6, 0.62, 1.0))
	g.set_color(1, Color(1.1, 0.25, 0.05, 0.0))
	em.color_ramp = g
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.render_priority = PRIO + 2
	ember_look(m)
	em.material_override = m
	# 둘레를 비추는 일렁이는 빛
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.58, 0.26)
	lamp.light_energy = (1.1 + radius * 0.35) * glow
	lamp.omni_range = (5.5 + radius * 2.6) * lerpf(1.0, glow, 0.45)
	lamp.omni_attenuation = 1.4 if glow <= 1.0 else 1.15
	lamp.shadow_enabled = false
	add_child(lamp)
	lamp.global_position = at + Vector3(0, 1.4 if glow <= 1.0 else 2.3, 0)
	for p in [sm, fl, em]:
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.position = at + Vector3(0, 0.05 if p != sm else 1.5, 0)        # 나무에 넣기 전에 놓아야 미리 돌린 불꽃·연기가 제자리에 선다
		add_child(p)
		p.emitting = true
		var tw: Tween = p.create_tween()
		tw.tween_interval(sec)
		tw.tween_callback(func() -> void: p.emitting = false)
		tw.tween_interval(4.5)
		tw.tween_callback(p.queue_free)
	var base: float = lamp.light_energy
	var fk := lamp.create_tween().set_loops(maxi(1, int(sec / 0.42)))
	fk.tween_property(lamp, "light_energy", base * 0.72, 0.13)
	fk.tween_property(lamp, "light_energy", base * 1.12, 0.17)
	fk.tween_property(lamp, "light_energy", base * 0.9, 0.12)
	fk.finished.connect(lamp.queue_free)
	return {"parts": [sm, fl, em], "lamp": lamp, "flicker": fk}


## 알갱이 재질은 billboard_keep_scale을 꼭 켤 것: 꺼 두면 아직 태어나지 않은 알갱이(엔진이 크기 0으로 숨긴 것)가
## 제 크기의 새까만 조각으로 보인다(12/24까지 먼지가 일 때마다 한가운데에 검은 점이 있었음)
## 불티의 생김새: 둥글고, 카메라 바로 앞을 지날 때는 옅어진다(네모난 조각이 화면을 가리지 않게)
static func ember_look(m: StandardMaterial3D) -> void:
	m.billboard_keep_scale = true
	m.albedo_texture = _flame_tex()
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 1.5
	m.distance_fade_max_distance = 6.0


## 붙여 둔 불을 끈다(fire가 돌려준 것): 불꽃이 잦아들고 빛이 사라진다
func douse(f: Dictionary, sec: float = 0.5) -> void:
	for p in f.get("parts", []):
		if is_instance_valid(p):
			p.emitting = false
	var fk: Tween = f.get("flicker")
	if fk != null and fk.is_valid():
		fk.kill()
	var lamp = f.get("lamp")
	if lamp != null and is_instance_valid(lamp):
		var tw: Tween = lamp.create_tween()
		tw.tween_property(lamp, "light_energy", 0.0, sec)
		tw.tween_callback(lamp.queue_free)


## 연기의 밝기와 빛깔(밤에는 어둡고 푸르게)
static func smoke_shade(c: Color) -> void:
	_fire_mat("smoke", PRIO).set_shader_parameter("shade", Vector3(c.r, c.g, c.b))
	_dust_shade = Color(lerpf(c.r, 1.0, 0.22), lerpf(c.g, 1.0, 0.22), lerpf(c.b, 1.0, 0.26))


static var _dust_shade := Color.WHITE          # 흙먼지의 밝기(밤에는 어둡게)


static var _fire_mats := {}

## 불꽃과 연기의 재질(한 번만 만든다). 카메라를 향해 서되 위아래는 기울지 않는다
static func _fire_mat(kind: String, prio: int) -> ShaderMaterial:
	if _fire_mats.has(kind):
		return _fire_mats[kind]
	var head := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
varying float v_life;
varying float v_seed;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() {
	v_life = INSTANCE_CUSTOM.y;
	v_seed = fract(float(INSTANCE_ID) * 0.618034 + MODEL_MATRIX[3].x * 0.013);
	vec3 at = MODEL_MATRIX[3].xyz;
	float sc = length(MODEL_MATRIX[1].xyz);
	vec3 to = normalize(vec3(CAMERA_POSITION_WORLD.x - at.x, 0.0001, CAMERA_POSITION_WORLD.z - at.z));
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), to));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side * sc, 0.0), vec4(0.0, sc, 0.0, 0.0), vec4(to * sc, 0.0), vec4(at, 1.0));
}
"""
	var body := """
void fragment() {
	float y = 1.0 - UV.y;
	float x = UV.x * 2.0 - 1.0;
	float t = TIME * 1.7 + v_seed * 23.0;
	float sway = (n(vec2(y * 2.4 - t * 1.2, v_seed * 9.0)) - 0.5) * 1.1 * y;
	float w = mix(0.60, 0.05, pow(y, 0.85)) * smoothstep(-0.06, 0.12, y);
	float e = abs(x + sway) / max(w, 0.02);
	float nz = n(vec2(x * 3.0 + v_seed * 5.0, y * 3.4 - t * 1.9)) * 0.62 + n(vec2(x * 8.5, y * 7.5 - t * 3.0 + v_seed * 11.0)) * 0.38;
	float life = smoothstep(0.0, 0.16, v_life) * smoothstep(1.0, 0.5, v_life);
	float b = (1.0 - e) * 0.85 + (nz - 0.52) * 0.95 - (1.0 - life) * 0.9 - y * 0.12;
	vec3 c = mix(vec3(0.34, 0.055, 0.03), vec3(0.80, 0.22, 0.06), smoothstep(0.04, 0.13, b));
	c = mix(c, vec3(0.96, 0.50, 0.11), smoothstep(0.17, 0.25, b));
	c = mix(c, vec3(1.0, 0.80, 0.34), smoothstep(0.36, 0.46, b));
	c = mix(c, vec3(1.0, 0.955, 0.74), smoothstep(0.62, 0.74, b));
	ALBEDO = c * mix(1.0, 1.75, smoothstep(0.30, 0.80, b));          // 속불은 1을 넘게: 번짐(battlefield.gd의 glow)이 붙는다
	ALPHA = smoothstep(0.0, 0.05, b) * 0.96;
}
""" if kind == "flame" else """
uniform vec3 shade = vec3(1.0);
void fragment() {
	vec2 c = (UV - 0.5) * 2.0;
	float d = length(c);
	vec2 q = UV * 2.6 + vec2(v_seed * 31.0, v_seed * 17.0 + v_life * 0.8);
	float nz = n(q) * 0.5 + n(q * 2.3) * 0.3 + n(q * 5.1) * 0.2;
	float b = 1.0 - d * 1.22 + (nz - 0.5) * 1.35 - v_life * 0.24;
	b -= smoothstep(0.70, 1.0, d) * 0.7;                                 // 네모난 가장자리에서 뚝 잘리지 않게
	float a = smoothstep(0.0, 0.32, b);
	float tone = mix(0.07, 0.36, smoothstep(0.1, 1.0, v_life)) + (nz - 0.5) * 0.14;
	ALBEDO = vec3(tone * 1.02, tone * 0.97, tone * 0.9) * shade;
	ALPHA = a * smoothstep(0.0, 0.08, v_life) * smoothstep(1.0, 0.5, v_life) * 0.74;
}
"""
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = head + body
	m.render_priority = prio
	_fire_mats[kind] = m
	return m


static var _flame: ImageTexture

static func _flame_tex() -> ImageTexture:
	if _flame == null:
		var im := Image.create(48, 48, false, Image.FORMAT_RGBA8)
		for y in 48:
			for x in 48:
				var d := Vector2((x - 23.5) / 23.5, (y - 23.5) / 23.5).length()
				im.set_pixel(x, y, Color(1, 1, 1, smoothstep(1.0, 0.25, d)))
		_flame = ImageTexture.create_from_image(im)
	return _flame


## 흙먼지: 기병이 내달릴 때 · 의병(疑兵)의 먼지 구름
## 한곳에서 사방으로 터져 나가는 바람: 땅을 훑는 고리 둘과 바깥으로 날리는 먼지·풀잎
func gust(at: Vector3, r: float) -> void:
	ring(at, r, false, 0.75)
	ring(at, r * 0.62, false, 0.5)
	for k in 9:
		var a := TAU * (k + randf() * 0.6) / 9.0
		dust(at + Vector3(cos(a), 0.0, sin(a)) * r * 0.45, r * 0.12, 6, 1.3)
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = 90
	p.lifetime = 1.1
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.6
	p.direction = Vector3(1, 0.12, 0)
	p.spread = 180.0
	p.flatness = 0.86
	p.gravity = Vector3(0, -1.2, 0)
	p.initial_velocity_min = r * 0.9
	p.initial_velocity_max = r * 1.7
	p.damping_min = r * 0.5
	p.damping_max = r * 0.9
	p.particle_flag_align_y = true
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	var q := QuadMesh.new()
	q.size = Vector2(0.05, 0.9)
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(0.24, 0.2, 0.15, 0.75))
	g.set_color(g.get_point_count() - 1, Color(0.45, 0.38, 0.27, 0.0))
	p.color_ramp = g
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = PRIO
	p.material_override = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = at + Vector3(0, 0.9, 0)
	add_child(p)
	p.emitting = true
	var tw := p.create_tween()
	tw.tween_interval(2.0)
	tw.tween_callback(p.queue_free)


## 손에서 떠난 술독: from에서 to까지 돌며 날아가 깨진다. 깨질 때 done을 부른다
func jar(from: Vector3, to: Vector3, sec: float, done: Callable) -> void:
	var mi := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.24
	sp.height = 0.6
	sp.radial_segments = 10
	sp.rings = 6
	mi.mesh = sp
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#6e4a34")
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mi.material_override = m
	mi.position = from
	add_child(mi)
	var tw := mi.create_tween()
	tw.tween_method(func(u: float) -> void:
		mi.position = from.lerp(to, u) + Vector3(0, 1.7 * 4.0 * u * (1.0 - u) * 0.6, 0)
		mi.rotation = Vector3(u * 9.0, 0.6, u * 4.0), 0.0, 1.0, sec)
	tw.tween_callback(func() -> void:
		mi.queue_free()
		_shards(to)
		done.call())


## 깨진 술독: 흩어지는 조각과 술
func _shards(at: Vector3) -> void:
	for wet in [false, true]:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.explosiveness = 1.0
		p.amount = 26 if wet else 14
		p.lifetime = 0.7
		p.direction = Vector3.UP
		p.spread = 75.0
		p.gravity = Vector3(0, -13, 0)
		p.initial_velocity_min = 2.0
		p.initial_velocity_max = 6.5
		p.angular_velocity_min = -500.0
		p.angular_velocity_max = 500.0
		var q := QuadMesh.new()
		q.size = Vector2(0.07, 0.07) if wet else Vector2(0.2, 0.16)
		p.mesh = q
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.albedo_color = Color(0.86, 0.80, 0.62) if wet else Color("#5b3a28")
		p.material_override = m
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.position = at + Vector3(0, 0.3, 0)
		add_child(p)
		p.emitting = true
		var tw := p.create_tween()
		tw.tween_interval(1.4)
		tw.tween_callback(p.queue_free)


## 피어오르는 흙먼지(col = 빛깔: 어두운 하늘 아래에서는 짙게)
func dust_shade(col: Color) -> Color:
	return Color(col.r * _dust_shade.r, col.g * _dust_shade.g, col.b * _dust_shade.b)


var _dust_mat: StandardMaterial3D


func dust_material() -> StandardMaterial3D:
	if _dust_mat == null:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.albedo_texture = _flame_tex()
		m.render_priority = PRIO - 1
		_dust_mat = m
	return _dust_mat


func dust(at: Vector3, size: float, n: int, sec: float = 1.6, col := Color(0.66, 0.58, 0.46)) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.7
	p.amount = n
	p.lifetime = sec
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = size
	p.direction = Vector3.UP
	p.spread = 60.0
	p.gravity = Vector3(0, 0.3, 0)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.8
	p.damping_min = 0.6
	p.damping_max = 1.2
	p.scale_amount_min = 0.9
	p.scale_amount_max = 2.1
	var c := Curve.new()                     # 퍼지며 커진다
	c.add_point(Vector2(0, 0.5))
	c.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = c
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.3)
	p.mesh = q
	var g := Gradient.new()
	col = dust_shade(col)
	g.set_color(0, Color(col.darkened(0.06), 0.0))
	g.add_point(0.2, Color(col, 0.42))
	g.set_color(g.get_point_count() - 1, Color(col.lightened(0.12), 0.0))
	p.color_ramp = g
	p.material_override = dust_material()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_position = at + Vector3(0, 0.4, 0)
	p.emitting = true
	var tw := p.create_tween()
	tw.tween_interval(sec + 0.6)
	tw.tween_callback(p.queue_free)
