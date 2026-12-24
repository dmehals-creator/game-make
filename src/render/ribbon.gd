extends MeshInstance3D
## 흩날리는 비단 띠(허리띠 자락 · 칼에 맨 술): 매단 자리를 따라 끌려오는 점들을 이어 그린다. 영웅 한 사람에게만 쓴다.

var anchor: Node3D = null      # 매단 자리
var off := Vector3.ZERO        # 매단 자리에서 어긋난 만큼(anchor의 방향으로)
var length := 1.4
var width := 0.12
var taper := 0.55              # 끝의 너비 비율
var fall := 5.0                # 떨어지는 힘(비단은 가볍다)
var airy := 1.0                # 바람에 나부끼는 정도
var body: Node3D = null        # 이 몸(엉덩이 관절)을 뚫고 지나가지 않는다
var n := 12
var _p := PackedVector3Array()
var _q := PackedVector3Array()
var _im := ImmediateMesh.new()
var _t := 0.0
var _live := false


func setup(at: Node3D, col: Color, len_m: float, width_m: float, more := {}) -> void:
	anchor = at
	length = len_m
	width = width_m
	for k in more:
		set(k, more[k])
	mesh = _im
	top_level = true
	extra_cull_margin = 60.0
	_t = randf() * 10.0
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform vec4 col : source_color;
void fragment() {
	float edge = smoothstep(0.80, 0.90, abs(UV.x * 2.0 - 1.0));
	float fold = 0.86 + 0.22 * sin(UV.y * 21.0 + UV.x * 4.0);
	vec3 c = col.rgb * fold;
	ALBEDO = mix(c, c * 0.62, edge);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 0.85;
}
"""
	m.set_shader_parameter("col", col)
	material_override = m


func _reset(a: Vector3) -> void:
	_p.resize(n)
	_q.resize(n)
	for i in n:
		_p[i] = a + Vector3.DOWN * (length * i / float(n - 1))
		_q[i] = _p[i]
	_live = true


func _process(delta: float) -> void:
	if anchor == null or not is_instance_valid(anchor) or not anchor.is_inside_tree() or not anchor.is_visible_in_tree():
		_im.clear_surfaces()
		return
	var g := anchor.global_transform
	var a := g * off
	if not _live or _p[0].distance_to(a) > 3.0:
		_reset(a)
	var dt := minf(delta, 0.04)
	_t += dt
	var seg := length / float(n - 1)
	var drag := pow(0.10, dt)      # 공기: 1초에 열에 아홉을 잃는다
	for i in range(1, n):
		var v := (_p[i] - _q[i]) * drag
		_q[i] = _p[i]
		var wave := Vector3(sin(_t * 2.3 + i * 0.7), 0.35 * sin(_t * 3.1 + i * 1.1), cos(_t * 1.9 + i * 0.6)) * airy * (0.5 + float(i) / n)
		_p[i] += v + (Vector3.DOWN * fall + wave * 2.2) * dt * dt
	_p[0] = a
	_q[0] = a
	for k in 4:
		for i in range(1, n):
			var d := _p[i] - _p[i - 1]
			var l := maxf(0.0001, d.length())
			var fix := d * ((l - seg) / l)
			if i == 1:
				_p[i] -= fix
			else:
				_p[i - 1] += fix * 0.5
				_p[i] -= fix * 0.5
		_p[0] = a
	if body != null:
		var c := body.global_position
		for i in range(1, n):
			var r := lerpf(0.17, 0.31, clampf((c.y - _p[i].y) / 0.8, 0.0, 1.0))
			var h := Vector3(_p[i].x - c.x, 0.0, _p[i].z - c.z)
			var l := h.length()
			if l < r and l > 0.001:
				_p[i] += h * ((r - l) / l)
	for i in n:
		if _p[i].y < 0.06:
			_p[i].y = 0.06
	_draw(g.basis.x.normalized())


func _draw(side0: Vector3) -> void:
	_im.clear_surfaces()
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var side := side0
	for i in n:
		var d := (_p[mini(i + 1, n - 1)] - _p[maxi(i - 1, 0)]).normalized()
		var s := (side - d * side.dot(d))
		side = s.normalized() if s.length() > 0.05 else side
		var k := float(i) / float(n - 1)
		# 끝으로 갈수록 살짝 비틀린다
		var tw := side.rotated(d, 0.5 * sin(_t * 1.7 + k * 4.0) * k * airy) if d.length() > 0.5 else side
		var w := width * lerpf(1.0, taper, k) * 0.5
		var nrm := d.cross(tw).normalized()
		_im.surface_set_normal(nrm)
		_im.surface_set_uv(Vector2(0.0, k))
		_im.surface_add_vertex(_p[i] - tw * w)
		_im.surface_set_normal(nrm)
		_im.surface_set_uv(Vector2(1.0, k))
		_im.surface_add_vertex(_p[i] + tw * w)
	_im.surface_end()
