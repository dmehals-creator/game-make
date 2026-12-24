extends Node3D
## 효과: 먹물·핏빛 튐, 칼 궤적, 충격 고리, 땅에 번지는 먹. 반투명 효과는 수묵 후처리 뒤에 그린다(render_priority 10).

const Battlefield = preload("res://src/battle/battlefield.gd")

const PRIO := 10

var _bursts: Array = []
var _bi := 0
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


func _sh(kind: String, code: String) -> Shader:
	if not _shaders.has(kind):
		var sh := Shader.new()
		sh.code = code
		_shaders[kind] = sh
	return _shaders[kind]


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
## who = 누구의 칼인가(0 한신 · 1~3 동료 · 9 적장)
func trail(who: int, base: Vector3, tip: Vector3, active: bool, delta: float, heavy: bool = false) -> void:
	if not _trails.has(who):
		if not active:
			return
		_trails[who] = Trail.new(self, _trail_mat)
	_trails[who].tick(base, tip, active, delta, heavy)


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

	func tick(base: Vector3, tip: Vector3, active: bool, delta: float, heavy: bool) -> void:
		if not active and pts.is_empty():
			off = true
			return
		for e in pts:
			e[2] -= delta
		while pts.size() > 0 and pts[0][2] <= 0.0:
			pts.pop_front()
		if active:
			var b := base.lerp(tip, 0.15)
			var t := tip + (tip - base) * (0.22 if heavy else 0.1)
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
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.1, 0.09, 0.08)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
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
	tw.tween_callback(func() -> void: splash(at + Vector3(0, 0.3, 0), Vector3.UP, false, true))
	tw.tween_interval(2.2)
	tw.tween_callback(mi.queue_free)


# ---------- 부대 싸움 ----------
## 쇠뇌대의 일제사격: 쏜 사람마다 화살 하나가 하늘로 솟았다가 적 위로 떨어진다
func volley(from: PackedVector2Array, at: Vector2, spread: float, fly: float, height: Callable, fire: bool = false) -> void:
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
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.09, 0.08, 0.07) if not fire else Color(1.0, 0.55, 0.16)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 60.0
	add_child(mi)
	var top: float = 5.0 + a[0].distance_to(b[0]) * 0.22
	var put := func(k: float) -> void:
		for i in n:
			var u := clampf((k - lag[i]) / (1.0 - 0.16), 0.0, 1.0)
			var p0: Vector3 = a[i]
			var p1: Vector3 = b[i]
			var pos: Vector3 = p0.lerp(p1, u) + Vector3.UP * top * 4.0 * u * (1.0 - u)
			var d: Vector3 = (p1 - p0) + Vector3.UP * top * 4.0 * (1.0 - 2.0 * u)
			var bs := Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.98 else Vector3.RIGHT)
			mm.set_instance_transform(i, Transform3D(bs, pos))
	put.call(0.0)
	var tw := mi.create_tween()
	tw.tween_method(put, 0.0, 1.0, fly)
	tw.tween_interval(3.0)
	tw.tween_callback(mi.queue_free)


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
func fire(at: Vector3, radius: float, sec: float) -> void:
	for layer in 2:
		var p := CPUParticles3D.new()
		p.amount = 70 if layer == 0 else 26
		p.lifetime = 0.8 if layer == 0 else 2.2
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = radius
		p.direction = Vector3.UP
		p.spread = 14.0
		p.gravity = Vector3(0.6, 1.6, 0.0)
		p.initial_velocity_min = 1.2 if layer == 0 else 1.6
		p.initial_velocity_max = 3.2 if layer == 0 else 2.6
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.5 if layer == 0 else 2.8
		var sc := Curve.new()
		sc.add_point(Vector2(0.0, 0.5))
		sc.add_point(Vector2(0.3, 1.0))
		sc.add_point(Vector2(1.0, 0.0 if layer == 0 else 1.4))
		p.scale_amount_curve = sc
		var q := QuadMesh.new()
		q.size = Vector2(0.9, 1.3) if layer == 0 else Vector2(1.6, 1.6)
		p.mesh = q
		var g := Gradient.new()
		if layer == 0:
			g.set_color(0, Color(1.0, 0.86, 0.42, 0.95))
			g.add_point(0.45, Color(0.93, 0.36, 0.1, 0.85))
			g.set_color(g.get_point_count() - 1, Color(0.35, 0.06, 0.03, 0.0))
		else:
			g.set_color(0, Color(0.1, 0.09, 0.08, 0.0))
			g.add_point(0.3, Color(0.12, 0.1, 0.09, 0.42))
			g.set_color(g.get_point_count() - 1, Color(0.2, 0.18, 0.16, 0.0))
		p.color_ramp = g
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.albedo_texture = _flame_tex()
		m.render_priority = PRIO + (1 if layer == 0 else 0)
		p.material_override = m
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		p.global_position = at + Vector3(0, 0.4, 0)
		p.emitting = true
		var tw := p.create_tween()
		tw.tween_interval(sec)
		tw.tween_callback(func() -> void: p.emitting = false)
		tw.tween_interval(2.5)
		tw.tween_callback(p.queue_free)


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
func dust(at: Vector3, size: float, n: int, sec: float = 1.6) -> void:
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
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.6
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.3)
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(0.62, 0.54, 0.42, 0.0))
	g.add_point(0.2, Color(0.66, 0.58, 0.46, 0.42))
	g.set_color(g.get_point_count() - 1, Color(0.7, 0.64, 0.53, 0.0))
	p.color_ramp = g
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = _flame_tex()
	m.render_priority = PRIO - 1
	p.material_override = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.global_position = at + Vector3(0, 0.4, 0)
	p.emitting = true
	var tw := p.create_tween()
	tw.tween_interval(sec + 0.6)
	tw.tween_callback(p.queue_free)
