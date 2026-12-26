extends MeshInstance3D
## 흩날리는 비단 띠(허리띠 자락 · 칼에 맨 술 · 머리끈)와 묶어 내린 머리: 매단 자리를 따라 끌려오는 점들의 자리를 셈한다.
## 그 사이의 부드러운 곡선과 천의 결은 셰이더(ribbon.gdshader)가 그린다. 영웅 한 사람에게만 쓴다.

const MOST := 12               # 점의 수(셰이더의 배열 크기)

var anchor: Node3D = null      # 매단 자리
var off := Vector3.ZERO        # 매단 자리에서 어긋난 만큼(anchor의 방향으로)
var length := 1.4
var width := 0.12
var taper := 0.55              # 끝의 너비 비율
var fall := 5.0                # 떨어지는 힘(비단은 가볍다)
var airy := 1.0                # 바람에 나부끼는 정도
var wall = null                # 치마(drape.gd): 천 안으로 들어가지 않는다
var back: Node3D = null        # 몸통 관절: 머리채와 머리끈은 늘 등 뒤에 놓인다
var hug := 0.0                 # 등에서 띄우는 만큼
var hair := false              # 머리채(둥글다)
var tie := Color.BLACK         # 머리채를 한 번 더 묶은 끈
var n := 12
var mat: ShaderMaterial
var _p := PackedVector3Array()
var _q := PackedVector3Array()
var _t := 0.0
var _live := false

static var _sheets := {}


func setup(at: Node3D, col: Color, len_m: float, width_m: float, more := {}) -> void:
	anchor = at
	length = len_m
	width = width_m
	for k in more:
		set(k, more[k])
	mesh = _sheet(9 if hair else 6, 30)
	top_level = true
	var r := length + 0.4
	custom_aabb = AABB(Vector3(-r, -r, -r), Vector3(r, r, r) * 2.0)
	_t = randf() * 10.0
	mat = ShaderMaterial.new()
	mat.shader = load("res://src/render/ribbon.gdshader")
	for e in [["col", col], ["count", n], ["width", width], ["taper", taper], ["len_m", length], ["hair", hair], ["tie", tie]]:
		mat.set_shader_parameter(e[0], e[1])
	material_override = mat
	if DisplayServer.get_name() == "headless":
		set_process(false)


## 너비 · 길이로 나눈 빈 천(자리는 셰이더가 정한다)
static func _sheet(nu: int, nv: int) -> ArrayMesh:
	if not _sheets.has(nu):
		var v := PackedVector3Array()
		var m := PackedVector3Array()
		var uv := PackedVector2Array()
		var ix := PackedInt32Array()
		for r in nv + 1:
			for s in nu + 1:
				uv.append(Vector2(float(s) / nu, float(r) / nv))
				v.append(Vector3(uv[-1].x, -uv[-1].y, 0))
				m.append(Vector3.BACK)
		for r in nv:
			for s in nu:
				var a := r * (nu + 1) + s
				var b := a + nu + 1
				ix.append_array([a, a + 1, b, a + 1, b + 1, b])
		var ar := []
		ar.resize(Mesh.ARRAY_MAX)
		ar[Mesh.ARRAY_VERTEX] = v
		ar[Mesh.ARRAY_NORMAL] = m
		ar[Mesh.ARRAY_TEX_UV] = uv
		ar[Mesh.ARRAY_INDEX] = ix
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
		_sheets[nu] = am
	return _sheets[nu]


static func clear() -> void:
	_sheets.clear()


func _reset(a: Vector3) -> void:
	_p.resize(n)
	_q.resize(n)
	for i in n:
		_p[i] = a + Vector3.DOWN * (length * i / float(n - 1))
		_q[i] = _p[i]
	_live = true


func _process(delta: float) -> void:
	if anchor == null or not is_instance_valid(anchor) or not anchor.is_inside_tree() or not anchor.is_visible_in_tree():
		visible = false
		_live = false
		return
	visible = true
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
	if wall != null:
		for i in range(1, n):
			_p[i] = wall.push(_p[i])
	if back != null:
		var bt := back.global_transform.orthonormalized()
		var bi := bt.affine_inverse()
		for i in range(1, n):
			var q := bi * _p[i]
			var z := -(lerpf(0.128, 0.156, clampf(q.y / 0.40, 0.0, 1.0)) - 0.05 * smoothstep(0.44, 0.56, q.y)) - hug
			if q.y > -0.15 and q.z > z:
				_p[i] = bt * Vector3(q.x, q.y, z)
	for i in n:
		if _p[i].y < 0.06:
			_p[i].y = 0.06
	_show(a, g.basis.x.normalized())


func _show(a: Vector3, side0: Vector3) -> void:
	global_transform = Transform3D(Basis(), a)
	var pts := PackedVector3Array()
	var sides := PackedVector3Array()
	var side := side0
	for i in MOST:
		var k := mini(i, n - 1)
		var d := (_p[mini(k + 1, n - 1)] - _p[maxi(k - 1, 0)]).normalized()
		var s := side - d * side.dot(d)
		side = s.normalized() if s.length() > 0.05 else side
		pts.append(_p[k] - a)
		# 끝으로 갈수록 살짝 비틀린다
		var t := float(k) / float(n - 1)
		sides.append(side.rotated(d, 0.5 * sin(_t * 1.7 + t * 4.0) * t * airy) if d.length() > 0.5 and not hair else side)
	mat.set_shader_parameter("pt", pts)
	mat.set_shader_parameter("side", sides)
