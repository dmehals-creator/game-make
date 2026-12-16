extends Node3D
## 효과: 먹물·핏빛 튐, 칼 궤적, 충격 고리, 땅에 번지는 먹. 반투명 효과는 수묵 후처리 뒤에 그린다(render_priority 10).

const PRIO := 10

var _bursts: Array = []
var _bi := 0
var _trail: MeshInstance3D
var _trail_mesh: ImmediateMesh
var _trail_pts: Array = []
var _trail_mat: StandardMaterial3D
var _rings: Array = []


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
	_trail_mesh = ImmediateMesh.new()
	_trail = MeshInstance3D.new()
	_trail.mesh = _trail_mesh
	_trail_mat = StandardMaterial3D.new()
	_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_trail_mat.vertex_color_use_as_albedo = true
	_trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_trail_mat.render_priority = PRIO
	_trail.material_override = _trail_mat
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail)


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


## 칼끝 궤적: 매 프레임 칼 밑동과 끝을 넣는다. active가 거짓이면 사라져 간다.
func trail(base: Vector3, tip: Vector3, active: bool, delta: float) -> void:
	for e in _trail_pts:
		e[2] -= delta
	while _trail_pts.size() > 0 and _trail_pts[0][2] <= 0.0:
		_trail_pts.pop_front()
	if active:
		_trail_pts.append([base, tip, 0.14])
	_trail_mesh.clear_surfaces()
	if _trail_pts.size() < 2:
		return
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for e in _trail_pts:
		var a: float = clampf(e[2] / 0.14, 0.0, 1.0)
		_trail_mesh.surface_set_color(Color(0.08, 0.07, 0.06, 0.0))
		_trail_mesh.surface_add_vertex(e[0])
		_trail_mesh.surface_set_color(Color(0.08, 0.07, 0.06, 0.75 * a))
		_trail_mesh.surface_add_vertex(e[1])
	_trail_mesh.surface_end()


## 땅 위로 퍼지는 먹 고리
func ring(at: Vector3, radius: float, red: bool = false, dur: float = 0.45) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.86
	tm.outer_radius = 1.0
	tm.rings = 48
	mi.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.render_priority = PRIO
	var c := Game.HAN if red else Game.INK
	m.albedo_color = Color(c.r, c.g, c.b, 0.8)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = Vector3(at.x, 0.12, at.z)
	mi.scale = Vector3(0.3, 0.6, 0.3)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 0.6, radius), dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, dur * 1.3)
	tw.chain().tween_callback(mi.queue_free)


## 땅에 번진 먹 얼룩(몇 초 뒤 사라짐)
func stain(at: Vector3, radius: float, red: bool = false) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(radius * 2.0, radius * 2.0)
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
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
"""
	m.shader = sh
	var c := Game.BLOOD if red and Game.settings.blood else Game.INK
	m.set_shader_parameter("col", c)
	m.set_shader_parameter("seed", randf() * 100.0)
	m.render_priority = PRIO - 1
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = Vector3(at.x, 0.07, at.z)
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
	var sh := Shader.new()
	sh.code = """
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
"""
	m.shader = sh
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
	var sh := Shader.new()
	sh.code = """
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
"""
	m.shader = sh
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
