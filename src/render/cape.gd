extends MeshInstance3D
## 망토: 목두리(regalia.gd의 mantle)에 건 천 한 폭. 세로 가닥 cols × 마디 rows의 점이 몸의 움직임에 끌려오고(이 파일),
## 점 사이의 부드러운 곡면과 깊은 주름은 셰이더(cape.gdshader)가 그린다. 달리면 뒤로 뜨고 돌면 감기며 멈추면 늦게 내려앉는다.

const Mannequin = preload("res://src/render/mannequin.gd")
const Regalia = preload("res://src/render/regalia.gd")
const Banner = preload("res://src/render/banner.gd")

const LEN := 1.17          # 목두리에서 끝단까지(미터, 몸 크기 1일 때)
const AIR := 1.25          # 공기가 천을 붙드는 힘
const FALL := 9.0
const CARRY := 0.30        # 몸이 옮겨 간 만큼 천도 함께 데려간다(급히 뛰어도 멀리 뒤처지지 않게)
const LIFT := 0.46         # 끝단은 적어도 길이의 이만큼은 목보다 아래에 있다(1이면 곧게 늘어진 것)
## 몸의 겉: [높이, 앞뒤 자리, 옆 반지름, 뒤 반지름]. 이 안으로는 천이 들어가지 않는다(갑옷 · 어깨 갑옷 · 옷자락을 모두 덮는다)
const BODY := [[1.60, -0.04, 0.160, 0.140], [1.52, -0.03, 0.215, 0.162], [1.42, -0.02, 0.300, 0.222], [1.30, -0.015, 0.300, 0.222], [1.12, -0.005, 0.268, 0.214], [0.95, -0.005, 0.272, 0.228], [0.80, 0.0, 0.294, 0.258], [0.60, 0.0, 0.304, 0.272], [0.42, 0.0, 0.296, 0.268], [0.36, 0.0, 0.190, 0.190], [0.0, 0.0, 0.150, 0.150]]
const CUT := 0.02          # 겉을 미리 셈해 두는 높이의 간격

static var _bz := PackedFloat32Array()     # 높이마다 앞뒤 자리 · 옆 · 뒤 반지름
static var _bx := PackedFloat32Array()
static var _br := PackedFloat32Array()

var cols := 7
var rows := 9
var turns := 3             # 되돌이 횟수(영웅 3 · 나머지 2)
var gust := 0.0            # 몸이 움직이는 빠르기(doll.set_cape)
var mat: ShaderMaterial
var _skel: Skeleton3D
var _bone := {}            # 이름 → 번호
var _inv := {}             # 이름 → 쉬는 자세의 역
var _p := PackedVector3Array()
var _v := PackedVector3Array()
var _was := PackedVector3Array()
var _rest := PackedVector3Array()     # 처음 모양(쉬는 자세의 자리)
var _span := PackedFloat32Array()     # 줄마다 가닥 사이의 거리
var _drop := PackedFloat32Array()     # 가닥마다 마디 사이의 거리(가장자리는 조금 짧다)
var _live := false
var _last := Vector3.ZERO
var _wait := 0.0
var _clock := 0.0
var _skip := 0


## 처음 모양: 위에서 모아 아래로 갈수록 넓어지는 천. u -1(오른쪽)~1(왼쪽), v 0~1. 쉬는 자세의 자리(미터)
static func drape(u: float, v: float) -> Vector3:
	var top := Regalia.roll_at(u * 0.48)
	top = top - Vector3(0, 0.014, 0) - Vector3(top.x, 0, top.z + 0.03).normalized() * 0.006
	var y := lerpf(top.y - LEN * v, 1.545 - LEN * v * (1.0 - 0.05 * u * u), smoothstep(0.0, 0.3, v))
	var x := lerpf(top.x, wide(v) * u, smoothstep(0.0, 0.30, v))
	var b := body_at(y)
	var hug := b.x - b.z * sqrt(maxf(0.10, 1.0 - pow(minf(1.0, absf(x) / (b.y * 1.25)), 2.0))) - 0.010
	return Vector3(x, y, lerpf(top.z, hug, smoothstep(0.0, 0.14, v)))


static func wide(v: float) -> float:
	return lerpf(0.150, 0.455, pow(v, 0.80))


## 높이 y에서 몸의 겉: (앞뒤 자리, 옆 반지름, 뒤 반지름)
static func body_at(y: float) -> Vector3:
	if _bz.is_empty():
		var i := BODY.size() - 1
		var h := 0.0
		while h <= float(BODY[0][0]) + 0.001:
			while i > 1 and h > float(BODY[i - 1][0]):
				i -= 1
			var lo: Array = BODY[i]
			var hi: Array = BODY[i - 1]
			var t := clampf((h - float(lo[0])) / (float(hi[0]) - float(lo[0])), 0.0, 1.0)
			_bz.append(lerpf(lo[1], hi[1], t))
			_bx.append(lerpf(lo[2], hi[2], t))
			_br.append(lerpf(lo[3], hi[3], t))
			h += CUT
	var k := clampi(int(y / CUT), 0, _bz.size() - 1)
	return Vector3(_bz[k], _bx[k], _br[k])


func setup(skel: Skeleton3D, col: Color, line: Color, main: bool, crest := "", carved := false) -> void:
	_skel = skel
	if not main:
		cols = 5
		rows = 7
		turns = 2
	mesh = _sheet(72, 30) if carved else _sheet(48 if main else 36, 22 if main else 16)
	mat = ShaderMaterial.new()
	mat.shader = load("res://src/render/cape.gdshader")
	if carved:
		mat.set_shader_parameter("baked", true)
		mat.set_shader_parameter("folds", load("res://assets/bodies/cape.png"))
	mat.set_shader_parameter("col", col)
	mat.set_shader_parameter("line", line)
	mat.set_shader_parameter("lining", col.darkened(0.55).lerp(Color(0.10, 0.08, 0.075), 0.35))
	mat.set_shader_parameter("cols", cols)
	mat.set_shader_parameter("rows", rows)
	mat.set_shader_parameter("len", LEN)
	mat.set_shader_parameter("seed", randf() * 6.0)
	if crest != "" and DisplayServer.get_name() != "headless":
		mat.set_shader_parameter("crest", Banner.glyph(self, crest))
		mat.set_shader_parameter("crest_k", 1.0)
	material_override = mat
	top_level = true
	custom_aabb = AABB(Vector3(-2.6, -2.6, -2.6), Vector3(5.2, 5.2, 5.2))
	var grest: Array = Mannequin.data()["grest"]
	for bn in ["DEF-spine.003", "DEF-hips", "DEF-shin.L", "DEF-shin.R", "DEF-foot.L", "DEF-foot.R"]:
		_bone[bn] = Mannequin.bone(bn)
		_inv[bn] = (grest[_bone[bn]] as Transform3D).affine_inverse()
	for r in rows:
		_span.append(2.0 * wide(float(r) / float(rows - 1)) / float(cols - 1))
		for c in cols:
			_rest.append(drape(float(c) / float(cols - 1) * 2.0 - 1.0, float(r) / float(rows - 1)))
	for c in cols:
		var u := float(c) / float(cols - 1) * 2.0 - 1.0
		_drop.append(LEN * (1.0 - 0.05 * u * u) / float(rows - 1))
	if DisplayServer.get_name() == "headless":
		set_process(false)


## 그림자극의 인형이 걸치는, 드리운 모양 그대로의 망토
static func still() -> ArrayMesh:
	return _sheet(44, 14)


## 드리운 모양의 천 한 장(싸움터에서는 셰이더가 점마다 자리를 다시 정한다)
static func _sheet(nu: int, nv: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for r in nv + 1:
		for c in nu + 1:
			var u := float(c) / float(nu)
			var w := float(r) / float(nv)
			var p := drape(u * 2.0 - 1.0, w)
			var f := 2.0 * pow(absf(sin(u * PI * 7.0)), 0.8) - 1.0
			v.append(p + Vector3(0, 0, -1) * lerpf(0.008, 0.032, smoothstep(0.0, 0.75, w)) * f)
			n.append(Vector3(0, 0, -1))
			uv.append(Vector2(u, w))
	for r in nv:
		for c in nu:
			var a := r * (nu + 1) + c
			var b := a + nu + 1
			ix.append_array([a, b, a + 1, a + 1, b, b + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _process(delta: float) -> void:
	if _skel == null or not _skel.is_inside_tree() or not _skel.is_visible_in_tree():
		visible = false
		return
	visible = true
	# 멀리 있는 사람의 망토는 띄엄띄엄 셈한다
	var cam := get_viewport().get_camera_3d()
	if cam != null and _live:
		var far := cam.global_position.distance_to(_skel.global_position)
		_skip += 1
		if far > 22.0 and _skip % (2 if far < 45.0 else 4) != 0:
			_wait += delta
			return
	var dt := minf(delta + _wait, 0.05)
	_wait = 0.0
	var chest := _bone_at("DEF-spine.003")
	var hips := _bone_at("DEF-hips")
	var k := _skel.global_transform.basis.get_scale().x
	if not _live or _p[0].distance_to(chest * _rest[0]) > 2.6 * k:
		_p.resize(_rest.size())
		_v.resize(_rest.size())
		_was.resize(_rest.size())
		for i in _rest.size():
			_p[i] = chest * _rest[i] if _rest[i].y > 1.1 else hips * _rest[i]
			_v[i] = Vector3.ZERO
		_live = true
		_last = chest.origin
		for i in 24:
			_step(1.0 / 40.0, chest, hips, k)
	elif dt > 0.0:
		var n := 2 if dt > 0.024 else 1
		for i in n:
			_step(dt / n, chest, hips, k)
	var o := chest * Vector3(0, 1.0, 0)
	global_transform = Transform3D(Basis(), o)
	var rel := PackedVector3Array()
	rel.resize(_p.size())
	for i in _p.size():
		rel[i] = _p[i] - o
	mat.set_shader_parameter("pts", rel)
	mat.set_shader_parameter("size", k)


## 쉬는 자세의 자리를 지금 그 뼈가 있는 자리로 옮기는 변환
func _bone_at(bn: String) -> Transform3D:
	return _skel.global_transform * _skel.get_bone_global_pose(_bone[bn]) * (_inv[bn] as Transform3D)


func _step(dt: float, chest: Transform3D, hips: Transform3D, k: float) -> void:
	_clock += dt
	var n := cols * rows
	var hold := exp(-AIR * dt)
	var calm := exp(-0.9 * dt)
	var back := chest.basis.z.normalized() * -1.0
	var ride := (chest.origin - _last) * CARRY
	_last = chest.origin
	for i in range(cols, n):
		_p[i] += ride
	for c in cols:
		_was[c] = _p[c]
		_p[c] = chest * _rest[c]
	for i in range(cols, n):
		var r := i / cols
		var c := i % cols
		# 바람과 걸음에 물결친다
		var wave := sin(_clock * 5.1 + r * 0.9 + c * 0.7) * (0.25 + gust * 1.5) + sin(_clock * 2.3 + c * 1.1) * 0.35
		var v := _v[i] * hold + Vector3(0, -FALL * k * dt, 0) + back * (wave * k * dt * (0.6 + 0.5 * r / rows))
		if v.length_squared() < 4.0:
			v *= calm
		_was[i] = _p[i]
		_p[i] += v * dt
	var hi := chest.affine_inverse()
	var li := hips.affine_inverse()
	var knee := [Vector3.ZERO, Vector3.ZERO]
	var bone := [Vector3.ZERO, Vector3.ZERO]
	if rows > 7:
		for s in 2:
			var side := "L" if s == 0 else "R"
			var a := (_skel.global_transform * _skel.get_bone_global_pose(_bone["DEF-shin." + side])).origin
			knee[s] = a
			bone[s] = (_skel.global_transform * _skel.get_bone_global_pose(_bone["DEF-foot." + side])).origin - a
	var ground := _skel.global_position.y + 0.05
	var shin_r := 0.125 * k
	for it in turns:
		# 세로: 위에서 아래로(가닥이 늘어나지 않게)
		for i in range(cols, n):
			var up := i - cols
			var d := _p[i] - _p[up]
			var l := d.length()
			if l < 0.0001:
				continue
			var fix := d * ((l - _drop[i % cols] * k) / l)
			if up < cols:
				_p[i] -= fix
			else:
				_p[i] -= fix * 0.7
				_p[up] += fix * 0.3
		# 가로: 가닥 사이의 너비를 지킨다(모아 단 천이라 옆으로 퍼지려 한다)
		for r in range(1, rows):
			var want := _span[r] * k
			for i in range(r * cols, r * cols + cols - 1):
				var d := _p[i + 1] - _p[i]
				var l := d.length()
				if l < 0.0001:
					continue
				var fix := d * ((l - want) / l * (0.42 if l > want else 0.34))
				_p[i] += fix
				_p[i + 1] -= fix
		# 몸과 종아리와 땅
		for i in range(cols, n):
			var q := hi * _p[i]
			var low := q.y < 1.10
			if low:
				q = li * _p[i]
			var j := clampi(int(q.y / CUT), 0, _bz.size() - 1)
			var bz := _bz[j]
			var z := q.z - bz
			var move := false
			if z > 0.03:
				z = 0.03            # 천은 몸 앞으로 감기지 않는다
				move = true
			var ex := q.x / _bx[j]
			var ez := z / _br[j]
			if ex * ex + ez * ez < 1.0:
				z = -_br[j] * sqrt(1.0 - minf(1.0, ex * ex))      # 등 뒤로 밀어낸다
				move = true
			if move:
				_p[i] = (hips if low else chest) * Vector3(q.x, q.y, bz + z)
			if rows > 7 and i >= cols * 5:
				for s in 2:
					var ab: Vector3 = bone[s]
					var away: Vector3 = _p[i] - (knee[s] as Vector3)
					away -= ab * clampf(away.dot(ab) / ab.length_squared(), 0.0, 1.1)
					var l := away.length()
					if l < shin_r:
						_p[i] += (away * 0.4 + back * 0.06 * k).normalized() * (shin_r - l)
			if _p[i].y < ground:
				_p[i].y = ground
	# 끝단이 목보다 높이 날리지 않게(누운 몸에서는 그대로 둔다)
	var stand := clampf(chest.basis.y.normalized().y * 1.4 - 0.4, 0.0, 1.0) * LIFT * k
	if stand > 0.0:
		for i in range(cols, n):
			var c := i % cols
			var top := _p[c].y - _drop[c] * (i / cols) * stand
			if _p[i].y > top:
				_p[i].y = lerpf(_p[i].y, top, 0.5)
	for i in range(cols, n):
		var v := (_p[i] - _was[i]) / dt
		var l := v.length()
		_v[i] = v if l < 14.0 else v * (14.0 / l)
