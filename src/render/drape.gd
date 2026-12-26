extends RefCounted
## 늘어진 옷자락: 책사와 우희의 긴 치마 · 넓은 소매. 무늬 번호에 garb.gd의 HANG(치마) · DROOP(소매)를 더한 점만 움직인다.
## 여기서는 장마다 두 다리의 자리, 몸이 옮겨 가고 도는 것을 늦게 따라오는 밑단의 흔들림, 땅 쪽으로 늘어지는 소매의 각을 셈해 넘기고
## 점의 자리는 셰이더(drape.gdshaderinc)가 정한다.

const Mannequin = preload("res://src/render/mannequin.gd")

const LAG := 0.085         # 1초에 1미터를 가면 밑단이 이만큼(미터) 뒤처진다
const TWIST := 0.075       # 1초에 1라디안을 돌면 이만큼 늦게 감긴다
const FLARE := 0.0052      # 돌면 자락이 퍼진다(빠르기의 제곱에)
const INSTEP := Vector3(0, 0.055, 0)      # 발목 뼈에서 발등까지

var mat: ShaderMaterial
var _skel: Skeleton3D
var _b := {}
var _inv := {}
var _waist := Vector3.ZERO
var _thick: Array = []
var _sw := Vector4.ZERO
var _sv := Vector4.ZERO
var _was := Vector3.ZERO
var _yaw := 0.0
var _live := false
var _hang := Transform3D()
var _legs := PackedVector4Array()
var _cut := PackedVector3Array()
var _droop := [0.0, 0.0]
var _dv := [0.0, 0.0]


## cut: 치마의 본 아홉 줄 [높이, 앞뒤 자리, 옆, 앞, 뒤] · thick: 엉덩이 · 무릎 · 발목의 굵기
func setup(skel: Skeleton3D, m: ShaderMaterial, cut: Array, thick: Array) -> void:
	_skel = skel
	mat = m
	_thick = thick
	var grest: Array = Mannequin.data()["grest"]
	for bn in ["DEF-hips", "DEF-thigh.L", "DEF-shin.L", "DEF-foot.L", "DEF-thigh.R", "DEF-shin.R", "DEF-foot.R", "DEF-forearm.L", "DEF-hand.L", "DEF-forearm.R", "DEF-hand.R"]:
		_b[bn] = Mannequin.bone(bn)
		_inv[bn] = (grest[_b[bn]] as Transform3D).affine_inverse()
	var rows := PackedVector3Array()
	for e in cut:
		rows.append(Vector3(e[0], e[2], (float(e[3]) + float(e[4])) * 0.5))
	_cut = rows
	_waist = Vector3(0, float(cut[0][0]), 0)
	mat.set_shader_parameter("cut", rows)
	mat.set_shader_parameter("draped", true)


func tick(dt: float) -> void:
	if not _skel.is_visible_in_tree():
		_live = false
		return
	var hips := _skel.get_bone_global_pose(_b["DEF-hips"]) * (_inv["DEF-hips"] as Transform3D)
	var o := hips * _waist
	var at := []
	var low := Vector3.ZERO
	for bn in ["DEF-thigh.L", "DEF-shin.L", "DEF-foot.L", "DEF-thigh.R", "DEF-shin.R", "DEF-foot.R"]:
		var pose := _skel.get_bone_global_pose(_b[bn])
		at.append(pose.origin)
		if at.size() % 4 == 3:
			at.append(pose * INSTEP)
	low = ((at[1] as Vector3) + at[2] + at[5] + at[6]) * 0.25
	# 두 다리의 가운데로, 조금은 땅 쪽으로 늘어진다
	var d := ((low - o).normalized() + Vector3.DOWN * 0.35).normalized()
	var z := hips.basis.z
	z = (z - d * z.dot(d)).normalized()
	var x := hips.basis.x
	x = (x - d * x.dot(d) - z * x.dot(z)).normalized()
	var legs := PackedVector4Array()
	for i in 8:
		var q: Vector3 = (at[i] as Vector3) - o
		legs.append(Vector4(q.dot(x), q.dot(d), q.dot(z), _thick[mini(2, i % 4)]))
	_swing(dt, o, x, z)
	_hang = Transform3D(Basis(x, d, z), o)
	_legs = legs
	mat.set_shader_parameter("hang", _hang)
	mat.set_shader_parameter("leg", legs)
	mat.set_shader_parameter("swing", _sw)
	mat.set_shader_parameter("arm", _sleeves(dt))


## 치마 안으로 들어온 점을 밖으로 민다(허리띠 자락이 천을 뚫지 않게). p는 세상의 자리
func push(p: Vector3) -> Vector3:
	var to := (_skel.global_transform * _hang).affine_inverse()
	var q := to * p
	var deep: float = _cut[0].x - _cut[-1].x
	if _legs.is_empty() or q.y < 0.0 or q.y > deep * 1.1:
		return p
	var k := q.y / deep
	var lean := Vector2(_sw.x, _sw.y) * k * k
	var v := Vector2(q.x, q.z) - lean
	var far := v.length()
	if far < 0.001:
		return p
	v /= far
	var i := 0
	while i < _cut.size() - 2 and _cut[0].x - q.y < _cut[i + 1].x:
		i += 1
	var c := _cut[i].lerp(_cut[i + 1], clampf((_cut[i].x - (_cut[0].x - q.y)) / (_cut[i].x - _cut[i + 1].x), 0.0, 1.0))
	var rim := (1.0 + _sw.w * k * k) / Vector2(v.x / c.y, v.y / c.z).length()
	for m in 12:
		var j := _legs[m] if m < 8 else Vector4.ZERO
		if m >= 8:
			var a := _legs[[0, 1, 4, 5][m - 8]]
			var b := _legs[[1, 2, 5, 6][m - 8]]
			var span := b.y - a.y
			j = a.lerp(b, clampf((q.y - a.y) / (0.02 if absf(span) < 0.02 else span), 0.0, 1.0))
			j.w *= sqrt(1.0 + minf(4.8, (Vector2(b.x - a.x, b.z - a.z) / maxf(0.02, absf(span))).length_squared()))
		var w := 1.0 - smoothstep(j.w * 0.8, j.w + 0.30, absf(q.y - j.y))
		var at := Vector2(j.x, j.z) * w
		var r := j.w * w * 1.5
		var off := absf(at.cross(v))
		if off < r:
			rim = maxf(rim, at.dot(v) + sqrt(r * r - off * off) / 1.5)
	rim += 0.012 + 0.026 * k
	if far >= rim:
		return p
	v = v * rim + lean
	return _skel.global_transform * _hang * Vector3(v.x, q.y, v.y)


## 밑단: 끌려오고, 멈추면 앞으로 넘어갔다 돌아온다(용수철)
func _swing(dt: float, o: Vector3, x: Vector3, z: Vector3) -> void:
	var g := _skel.global_transform
	var here := g * o
	var f := g.basis * z
	var yaw := atan2(f.x, f.z)
	if not _live or here.distance_to(_was) > 2.5:
		_live = true
		_sw = Vector4.ZERO
		_sv = Vector4.ZERO
	elif dt > 0.0001:
		var v := g.basis.inverse() * ((here - _was) / dt)
		var om := clampf(wrapf(yaw - _yaw, -PI, PI) / dt, -13.0, 13.0)
		var lag := Vector2(-v.dot(x), -v.dot(z)) * LAG
		lag = lag.limit_length(0.24)
		# 도는 쪽의 반대로 감긴다. 셰이더의 각은 x에서 z 쪽이 +이므로 yaw와 부호가 반대다
		var want := Vector4(lag.x, lag.y, clampf(om * TWIST, -0.85, 0.85), minf(0.42, om * om * FLARE + v.length() * 0.012))
		var left := minf(dt, 0.12)
		while left > 0.0001:
			var h := minf(left, 0.02)
			left -= h
			_sv += Vector4((want.x - _sw.x) * 95.0 - _sv.x * 8.5, (want.y - _sw.y) * 95.0 - _sv.y * 8.5, (want.z - _sw.z) * 105.0 - _sv.z * 8.0, (want.w - _sw.w) * 60.0 - _sv.w * 11.0) * h
			_sw += _sv * h
	_was = here
	_yaw = yaw


## 소매: 아래팔을 축으로 돌려, 처지는 쪽이 늘 땅을 보게 한다
func _sleeves(dt: float) -> PackedVector4Array:
	var res := PackedVector4Array()
	for i in 2:
		var sd := "L" if i == 0 else "R"
		var fore := _skel.get_bone_global_pose(_b["DEF-forearm." + sd])
		var e := fore.origin
		var ax := (_skel.get_bone_global_pose(_b["DEF-hand." + sd]).origin - e).normalized()
		var drop := (fore * (_inv["DEF-forearm." + sd] as Transform3D)).basis * Vector3(0, 0, -1)
		drop = (drop - ax * drop.dot(ax)).normalized()
		var down := Vector3.DOWN - ax * ax.dot(Vector3.DOWN)
		var firm := down.length()
		var want := atan2(ax.dot(drop.cross(down)), drop.dot(down))
		var left := minf(dt, 0.12)
		while left > 0.0001:
			var h := minf(left, 0.02)
			left -= h
			_dv[i] += (wrapf(want - _droop[i], -PI, PI) * 110.0 * firm - _dv[i] * 11.0) * h
			_droop[i] = wrapf(_droop[i] + _dv[i] * h, -PI, PI)
		if dt <= 0.0001:
			_droop[i] = want * firm
		res.append(Vector4(e.x, e.y, e.z, _droop[i]))
		res.append(Vector4(ax.x, ax.y, ax.z, 0.0))
	return res
