class_name Kit
extends RefCounted
## 도시 모형의 재료: 면을 하나씩 쌓아 집·성벽·망루·논밭을 만든다(그림 파일 없이 코드로만).
## 색은 정점 색(COLOR)에 담고, COLOR.a는 '지붕' 표시(1 = 눈이 쌓이는 정도를 더함). kit.gdshader가 계절과 눈을 입힌다.
## 단위는 미터(도시 전체를 지도 위에 놓을 때 한꺼번에 줄인다).

# 재료 색(광물 안료처럼 가라앉은 색)
const EARTH := Color(0.70, 0.56, 0.38)       # 다진 흙(성벽)
const EARTH_D := Color(0.56, 0.44, 0.30)
const PLASTER := Color(0.86, 0.80, 0.68)     # 회벽
const TIMBER := Color(0.36, 0.24, 0.16)      # 기둥
const TIMBER_L := Color(0.62, 0.45, 0.28)    # 새 나무(짓는 중)
const RED := Color(0.62, 0.16, 0.11)         # 붉은 기둥(관아)
const TILE := Color(0.24, 0.25, 0.27)        # 기와
const TILE_L := Color(0.34, 0.35, 0.36)
const THATCH := Color(0.72, 0.57, 0.32)      # 이엉
const THATCH_D := Color(0.58, 0.45, 0.26)
const STONE := Color(0.58, 0.56, 0.52)
const INDIGO := Color(0.22, 0.30, 0.42)
const OCHRE := Color(0.76, 0.52, 0.20)
const CLOTH := Color(0.80, 0.72, 0.56)

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var idx := PackedInt32Array()
## 지금 쌓는 자리(집 하나를 돌리거나 옮길 때)
var xf := Transform3D.IDENTITY


func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color, roof: float = 0.0) -> void:
	# a-b-d-e: 바깥에서 볼 때 시계 방향(고도 앞면)
	var pa := xf * a
	var pb := xf * b
	var pd := xf * d
	var pe := xf * e
	var nm := (pd - pa).cross(pb - pa).normalized()
	if nm.length_squared() < 0.5:
		nm = (pe - pa).cross(pd - pa).normalized()
	var i := v.size()
	for p in [pa, pb, pd, pe]:
		v.append(p)
		n.append(nm)
		c.append(Color(col.r, col.g, col.b, roof))
	idx.append_array([i, i + 1, i + 2, i, i + 2, i + 3])


func tri(a: Vector3, b: Vector3, d: Vector3, col: Color, roof: float = 0.0) -> void:
	var pa := xf * a
	var pb := xf * b
	var pd := xf * d
	var nm := (pd - pa).cross(pb - pa).normalized()
	var i := v.size()
	for p in [pa, pb, pd]:
		v.append(p)
		n.append(nm)
		c.append(Color(col.r, col.g, col.b, roof))
	idx.append_array([i, i + 1, i + 2])


## 상자: 바닥 가운데 o, 크기 s(가로·높이·세로). taper = 위로 갈수록 좁아지는 비율(성벽 1보다 작게)
func box(o: Vector3, s: Vector3, col: Color, taper: float = 1.0, top_col: Color = Color(-1, 0, 0), roof: float = 0.0) -> void:
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	var tx := hx * taper
	var tz := hz * taper if taper < 1.0 else hz
	var y0 := o.y
	var y1 := o.y + s.y
	var b0 := Vector3(o.x - hx, y0, o.z + hz)
	var b1 := Vector3(o.x + hx, y0, o.z + hz)
	var b2 := Vector3(o.x + hx, y0, o.z - hz)
	var b3 := Vector3(o.x - hx, y0, o.z - hz)
	var t0 := Vector3(o.x - tx, y1, o.z + tz)
	var t1 := Vector3(o.x + tx, y1, o.z + tz)
	var t2 := Vector3(o.x + tx, y1, o.z - tz)
	var t3 := Vector3(o.x - tx, y1, o.z - tz)
	quad(t0, t1, b1, b0, col, 0.0)
	quad(t1, t2, b2, b1, col.darkened(0.06), 0.0)
	quad(t2, t3, b3, b2, col, 0.0)
	quad(t3, t0, b0, b3, col.darkened(0.06), 0.0)
	quad(t3, t2, t1, t0, top_col if top_col.r >= 0.0 else col.lightened(0.08), roof)


## 우진각 지붕(네 면): 처마가 살짝 들린다. ridge = 용마루 길이 비율(0이면 뾰족한 모임지붕)
func hip_roof(o: Vector3, w: float, d: float, h: float, col: Color, over: float = 0.6, ridge: float = 0.5, trim: bool = true) -> void:
	var hx := w * 0.5 + over
	var hz := d * 0.5 + over
	var up := over * 0.28
	var rx := hx * ridge
	var y := o.y
	var e0 := Vector3(o.x - hx, y + up, o.z + hz)
	var e1 := Vector3(o.x + hx, y + up, o.z + hz)
	var e2 := Vector3(o.x + hx, y + up, o.z - hz)
	var e3 := Vector3(o.x - hx, y + up, o.z - hz)
	var m0 := Vector3(o.x - hx * 0.55, y - 0.02, o.z + hz)
	var m1 := Vector3(o.x + hx * 0.55, y - 0.02, o.z + hz)
	var m2 := Vector3(o.x + hx * 0.55, y - 0.02, o.z - hz)
	var m3 := Vector3(o.x - hx * 0.55, y - 0.02, o.z - hz)
	var r0 := Vector3(o.x - rx, y + h, o.z)
	var r1 := Vector3(o.x + rx, y + h, o.z)
	# 앞·뒤 면: 처마 가운데가 살짝 처진다(세 조각)
	tri(r0, m0, e0, col, 1.0)
	quad(r0, r1, m1, m0, col, 1.0)
	tri(r1, e1, m1, col, 1.0)
	tri(r1, m2, e2, col, 1.0)
	quad(r1, r0, m3, m2, col, 1.0)
	tri(r0, e3, m3, col, 1.0)
	tri(r0, e0, e3, col.darkened(0.10), 1.0)
	tri(r1, e2, e1, col.darkened(0.10), 1.0)
	# 처마 밑
	quad(m0, m1, m2, m3, col.darkened(0.45), 0.0)
	if trim and ridge > 0.02:
		box(Vector3(o.x, y + h - 0.12, o.z), Vector3(rx * 2.0 + 0.5, 0.36, 0.34), col.darkened(0.25), 1.0, Color(-1, 0, 0), 1.0)
	elif trim:
		box(Vector3(o.x, y + h - 0.2, o.z), Vector3(0.4, 0.7, 0.4), col.darkened(0.25), 0.5)


## 맞배지붕(두 면)
func gable_roof(o: Vector3, w: float, d: float, h: float, col: Color, over: float = 0.45, wall: Color = PLASTER) -> void:
	var hx := w * 0.5 + over
	var hz := d * 0.5 + over
	var y := o.y
	var l0 := Vector3(o.x - hx, y, o.z + hz)
	var l1 := Vector3(o.x + hx, y, o.z + hz)
	var l2 := Vector3(o.x + hx, y, o.z - hz)
	var l3 := Vector3(o.x - hx, y, o.z - hz)
	var r0 := Vector3(o.x - hx, y + h, o.z)
	var r1 := Vector3(o.x + hx, y + h, o.z)
	quad(r0, r1, l1, l0, col, 1.0)
	quad(r1, r0, l3, l2, col, 1.0)
	quad(l0, l1, l2, l3, col.darkened(0.45), 0.0)
	# 박공 벽
	var gx := w * 0.5
	var gz := d * 0.5
	var gh := h * (gz / hz)
	tri(Vector3(o.x + gx, y + gh, o.z), Vector3(o.x + gx, y, o.z - gz), Vector3(o.x + gx, y, o.z + gz), wall)
	tri(Vector3(o.x - gx, y + gh, o.z), Vector3(o.x - gx, y, o.z + gz), Vector3(o.x - gx, y, o.z - gz), wall)
	box(Vector3(o.x, y + h - 0.1, o.z), Vector3(hx * 2.0, 0.24, 0.3), col.darkened(0.22), 1.0, Color(-1, 0, 0), 1.0)


## 통(기둥·항아리·곳간). taper = 위 반지름 비율
func cyl(o: Vector3, r: float, h: float, col: Color, seg: int = 8, taper: float = 1.0, roof: float = 0.0) -> void:
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p0 := Vector3(o.x + cos(a0) * r, o.y, o.z + sin(a0) * r)
		var p1 := Vector3(o.x + cos(a1) * r, o.y, o.z + sin(a1) * r)
		var q0 := Vector3(o.x + cos(a0) * r * taper, o.y + h, o.z + sin(a0) * r * taper)
		var q1 := Vector3(o.x + cos(a1) * r * taper, o.y + h, o.z + sin(a1) * r * taper)
		if taper < 0.02:
			tri(q0, p0, p1, col, roof)
		else:
			quad(q0, p0, p1, q1, col, roof)
			tri(Vector3(o.x, o.y + h, o.z), q0, q1, col.lightened(0.08), roof)


## 울퉁불퉁한 덩이(나뭇잎 뭉치): 법선이 바깥을 향해 부드럽게 이어진다. sy = 납작한 정도
func blob(o: Vector3, r: float, sy: float, col: Color, seed_v: int, roof: float = 1.0, seg: int = 8, rings: int = 5) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var rad := []
	for j in rings + 1:
		var row := []
		for i in seg:
			row.append(r * rng.randf_range(0.84, 1.14))
		rad.append(row)
	var base := v.size()
	for j in rings + 1:
		var t := PI * j / rings
		for i in seg:
			var a := TAU * i / seg + (0.5 * TAU / seg if j % 2 == 1 else 0.0)
			var d := Vector3(sin(t) * cos(a), cos(t), sin(t) * sin(a))
			var rr: float = rad[j][i] if j > 0 and j < rings else r
			v.append(xf * (o + Vector3(d.x * rr, d.y * rr * sy, d.z * rr)))
			n.append((xf.basis * Vector3(d.x, d.y / maxf(sy, 0.2), d.z)).normalized())
			# 아래쪽은 그늘
			var sh := 0.72 + 0.28 * clampf(d.y * 0.8 + 0.6, 0.0, 1.0)
			c.append(Color(col.r * sh, col.g * sh, col.b * sh, roof))
	for j in rings:
		for i in seg:
			var i2 := (i + 1) % seg
			var a0 := base + j * seg + i
			var a1 := base + j * seg + i2
			var b0 := base + (j + 1) * seg + i
			var b1 := base + (j + 1) * seg + i2
			idx.append_array([a0, a1, b0, a1, b1, b0])


func size() -> int:
	return idx.size() / 3


## pack = 참이면 색을 UV·UV2에 담는다(소달구지: UV2.y = 움직이는 자리)
func mesh(pack: bool = false) -> ArrayMesh:
	var m := ArrayMesh.new()
	if v.is_empty():
		return m
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	if pack:
		var u1 := PackedVector2Array()
		var u2 := PackedVector2Array()
		for q in c:
			u1.append(Vector2(q.r, q.g))
			u2.append(Vector2(q.b, q.a))
		a[Mesh.ARRAY_TEX_UV] = u1
		a[Mesh.ARRAY_TEX_UV2] = u2
	else:
		a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## 자리를 옮겨(돌려) 쌓기
func at(pos: Vector3, yaw: float = 0.0, s: float = 1.0) -> Kit:
	xf = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s)), pos)
	return self


func home() -> Kit:
	xf = Transform3D.IDENTITY
	return self


# ------------------------------------------------------------------ 집
## 민가. kind 0 초가, 1 기와, 2 큰 기와(사랑채가 붙음)
func house(kind: int, w: float = 5.2, d: float = 4.2, h: float = 2.3) -> void:
	var wall := EARTH.lightened(0.18) if kind == 0 else PLASTER
	box(Vector3(0, 0, 0), Vector3(w, h, d), wall)
	# 문과 창
	box(Vector3(w * 0.12, 0, d * 0.5 + 0.02), Vector3(1.0, 1.7, 0.08), TIMBER)
	box(Vector3(-w * 0.26, 0.9, d * 0.5 + 0.02), Vector3(0.9, 0.7, 0.08), TIMBER)
	if kind == 0:
		gable_roof(Vector3(0, h, 0), w, d, 1.9, THATCH, 0.6, wall)
	else:
		for sx in [-1.0, 1.0]:
			box(Vector3(sx * w * 0.5, 0, d * 0.5), Vector3(0.26, h, 0.26), TIMBER)
		gable_roof(Vector3(0, h, 0), w, d, 1.8, TILE_L, 0.65, wall)
	if kind == 2:
		var keep := xf
		xf = keep * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-w * 0.5 - 1.4, 0, 0.9))
		box(Vector3.ZERO, Vector3(3.6, 2.0, 2.6), PLASTER)
		gable_roof(Vector3(0, 2.0, 0), 3.6, 2.6, 1.3, TILE_L, 0.5, PLASTER)
		xf = keep


## 관아(고을)·궁(도읍): 다진 흙 대 위의 큰 집. grade 0 마을 관아, 1 관아, 2 궁
func hall(grade: int, flag: Color) -> void:
	var w := [9.0, 12.0, 15.0][grade] as float
	var d := [6.0, 7.5, 9.0][grade] as float
	var ph := [0.8, 1.4, 2.2][grade] as float
	box(Vector3(0, 0, 0), Vector3(w + 4.0, ph, d + 4.0), EARTH.lightened(0.10), 0.96, STONE.lightened(0.15))
	# 계단
	for i in 3:
		box(Vector3(0, 0, d * 0.5 + 2.0 + 0.5 * (2 - i) + 0.3), Vector3(3.0, ph * (i + 1) / 3.0, 0.6), STONE)
	var wh := 2.6 + 0.4 * grade
	box(Vector3(0, ph, 0), Vector3(w, wh, d), PLASTER)
	var cols := 4 + grade
	for i in cols:
		var x := -w * 0.5 + w * i / (cols - 1.0)
		box(Vector3(x, ph, d * 0.5 + 0.5), Vector3(0.42, wh, 0.42), RED)
	for i in cols - 1:
		var x2 := -w * 0.5 + w * (i + 0.5) / (cols - 1.0)
		box(Vector3(x2, ph, d * 0.5 + 0.03), Vector3(w / (cols - 1.0) * 0.55, wh * 0.78, 0.1), TIMBER)
	hip_roof(Vector3(0, ph + wh, 0), w, d, 2.4 + 0.3 * grade, TILE, 1.3, 0.55)
	if grade >= 1:
		# 겹처마: 위층
		var y2 := ph + wh + 1.3
		box(Vector3(0, y2, 0), Vector3(w * 0.62, 1.7, d * 0.56), PLASTER)
		for sx in [-1.0, 1.0]:
			box(Vector3(sx * w * 0.31, y2, d * 0.28), Vector3(0.34, 1.7, 0.34), RED)
		hip_roof(Vector3(0, y2 + 1.7, 0), w * 0.62, d * 0.56, 2.1, TILE, 1.1, 0.55)
	if grade >= 2:
		# 양쪽 곁채
		for sx in [-1.0, 1.0]:
			box(Vector3(sx * (w * 0.5 + 4.6), 0, 1.0), Vector3(4.4, 3.0, 6.4), PLASTER)
			hip_roof(Vector3(sx * (w * 0.5 + 4.6), 3.0, 1.0), 4.4, 6.4, 1.8, TILE_L, 0.8, 0.12)
	# 깃대
	for sx in [-1.0, 1.0]:
		pole(Vector3(sx * (w * 0.5 + 1.2), ph, d * 0.5 + 1.3), 7.0 + grade, flag)


func pole(o: Vector3, h: float, flag: Color, fw: float = 1.3, fh: float = 2.2) -> void:
	box(o, Vector3(0.16, h, 0.16), TIMBER)
	var y := o.y + h - 0.15
	quad(Vector3(o.x + 0.08, y, o.z), Vector3(o.x + 0.08 + fw, y, o.z), Vector3(o.x + 0.08 + fw, y - fh, o.z), Vector3(o.x + 0.08, y - fh, o.z), flag)
	quad(Vector3(o.x + 0.08 + fw, y, o.z - 0.02), Vector3(o.x + 0.08, y, o.z - 0.02), Vector3(o.x + 0.08, y - fh, o.z - 0.02), Vector3(o.x + 0.08 + fw, y - fh, o.z - 0.02), flag)


# ------------------------------------------------------------------ 시설(한 터는 대략 14×11m)
## 시장: 가운데 북 다락(시루)과 좌판 줄
func market(rng: RandomNumberGenerator, flag: Color) -> void:
	box(Vector3(0, 0, -2.4), Vector3(4.2, 3.4, 3.6), EARTH.lightened(0.05), 0.88)
	box(Vector3(0, 0, -0.5), Vector3(1.4, 2.0, 0.3), TIMBER.darkened(0.3))
	box(Vector3(0, 3.4, -2.4), Vector3(3.2, 1.9, 2.8), PLASTER)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			box(Vector3(sx * 1.6, 3.4, -2.4 + sz * 1.4), Vector3(0.24, 1.9, 0.24), RED)
	hip_roof(Vector3(0, 5.3, -2.4), 3.2, 2.8, 1.9, TILE, 0.9, 0.35)
	pole(Vector3(2.6, 0, -0.2), 5.2, flag, 0.9, 1.7)
	var cloths := [Color(0.72, 0.26, 0.17), INDIGO, OCHRE, CLOTH, Color(0.36, 0.44, 0.30)]
	for row in 2:
		for i in 4:
			var x := -5.4 + i * 3.6 + (0.4 if row == 1 else 0.0)
			var z := 1.6 + row * 3.1
			if row == 0 and absf(x) < 1.0:
				continue
			var ccol: Color = cloths[rng.randi() % cloths.size()]
			stall(Vector3(x, 0, z), ccol, rng)
	for sx in [-1.0, 1.0]:
		var keep := xf
		xf = keep * Transform3D(Basis(Vector3.UP, 0.0), Vector3(sx * 5.0, 0, -3.0))
		house(1, 3.6, 3.4, 2.1)
		xf = keep


func stall(o: Vector3, cloth: Color, rng: RandomNumberGenerator) -> void:
	for sx in [-1.0, 1.0]:
		box(o + Vector3(sx * 1.1, 0, 0.8), Vector3(0.12, 1.7, 0.12), TIMBER)
		box(o + Vector3(sx * 1.1, 0, -0.8), Vector3(0.12, 2.1, 0.12), TIMBER)
	quad(o + Vector3(-1.35, 2.15, -1.0), o + Vector3(1.35, 2.15, -1.0), o + Vector3(1.35, 1.65, 1.15), o + Vector3(-1.35, 1.65, 1.15), cloth, 1.0)
	quad(o + Vector3(-1.35, 1.63, 1.15), o + Vector3(1.35, 1.63, 1.15), o + Vector3(1.35, 2.13, -1.0), o + Vector3(-1.35, 2.13, -1.0), cloth.darkened(0.4))
	box(o + Vector3(0, 0, 0.1), Vector3(2.0, 0.75, 0.9), TIMBER_L.darkened(0.15))
	for k in 3:
		var gc: Color = [OCHRE, Color(0.62, 0.22, 0.16), Color(0.42, 0.50, 0.30), PLASTER][rng.randi() % 4]
		box(o + Vector3(-0.65 + 0.65 * k, 0.75, 0.1), Vector3(0.45, 0.28, 0.5), gc)


## 병영: 목책을 두른 조련장, 긴 막사 둘, 무기 걸이
func barracks(flag: Color) -> void:
	for i in 2:
		var z := -4.2 + i * 3.2
		box(Vector3(-3.0, 0, z), Vector3(7.2, 1.9, 2.3), EARTH.lightened(0.05))
		gable_roof(Vector3(-3.0, 1.9, z), 7.2, 2.3, 1.3, THATCH_D, 0.45, EARTH)
		for k in 3:
			box(Vector3(-5.2 + k * 2.2, 0, z + 1.17), Vector3(0.7, 1.4, 0.08), TIMBER)
	# 망대
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			box(Vector3(4.6 + sx * 0.9, 0, -4.0 + sz * 0.9), Vector3(0.22, 4.4, 0.22), TIMBER)
	box(Vector3(4.6, 4.4, -4.0), Vector3(2.6, 0.2, 2.6), TIMBER_L)
	box(Vector3(4.6, 4.6, -4.0), Vector3(2.4, 0.7, 2.4), TIMBER)
	hip_roof(Vector3(4.6, 6.4, -4.0), 2.2, 2.2, 1.2, THATCH_D, 0.5, 0.0)
	for sx in [-1.0, 1.0]:
		box(Vector3(4.6 + sx * 1.0, 5.2, -4.0), Vector3(0.14, 1.3, 0.14), TIMBER)
	fence(Vector3(-6.8, 0, 5.4), Vector3(6.8, 0, 5.4), 1.3)
	fence(Vector3(-6.8, 0, -5.6), Vector3(-6.8, 0, 5.4), 1.3)
	fence(Vector3(6.8, 0, -5.6), Vector3(6.8, 0, 5.4), 1.3)
	# 무기 걸이
	for i in 2:
		var x := 2.6 + i * 2.6
		box(Vector3(x, 1.0, 4.4), Vector3(1.9, 0.12, 0.12), TIMBER)
		for k in 5:
			box(Vector3(x - 0.8 + k * 0.4, 0, 4.4), Vector3(0.08, 2.3, 0.08), TIMBER)
			box(Vector3(x - 0.8 + k * 0.4, 2.3, 4.4), Vector3(0.14, 0.4, 0.06), STONE, 0.3)
	pole(Vector3(-0.2, 0, 4.6), 6.0, flag, 1.5, 2.4)
	pole(Vector3(-5.9, 0, 4.6), 5.2, flag, 1.1, 1.8)


func fence(a: Vector3, b: Vector3, h: float, step: float = 0.55) -> void:
	var L := a.distance_to(b)
	var k := int(L / step)
	for i in k + 1:
		var p := a.lerp(b, float(i) / maxf(1.0, k))
		box(p, Vector3(0.2, h + 0.25 * float((i * 7) % 3) * 0.4, 0.2), TIMBER.lightened(0.1), 0.55)
	var m := (a + b) * 0.5
	var along := absf(b.x - a.x) > absf(b.z - a.z)
	box(m + Vector3(0, h * 0.55, 0), Vector3(L if along else 0.1, 0.12, 0.1 if along else L), TIMBER)


## 객사: 마당을 두른 두 층 집과 마구간
func inn(flag: Color) -> void:
	box(Vector3(-0.6, 0, -2.2), Vector3(8.4, 2.6, 4.6), PLASTER)
	for i in 5:
		box(Vector3(-4.8 + i * 2.1, 0, 0.2), Vector3(0.28, 2.6, 0.28), TIMBER)
	hip_roof(Vector3(-0.6, 2.6, -2.2), 8.4, 4.6, 1.0, TILE_L, 0.9, 0.7, false)
	box(Vector3(-0.6, 3.3, -2.2), Vector3(6.8, 2.1, 3.6), PLASTER.lightened(0.04))
	for i in 4:
		box(Vector3(-3.7 + i * 2.05, 3.9, -0.36), Vector3(1.1, 0.9, 0.08), TIMBER)
	hip_roof(Vector3(-0.6, 5.4, -2.2), 6.8, 3.6, 2.0, TILE, 1.0, 0.6)
	# 마구간
	box(Vector3(5.4, 0, 1.4), Vector3(0.2, 1.9, 5.0), TIMBER)
	for k in 3:
		box(Vector3(3.6, 0, -0.8 + k * 2.2), Vector3(0.18, 1.7, 0.18), TIMBER)
	quad(Vector3(3.2, 1.75, -1.4), Vector3(5.8, 2.3, -1.4), Vector3(5.8, 2.3, 4.2), Vector3(3.2, 1.75, 4.2), THATCH, 1.0)
	for k in 2:
		horse(Vector3(4.4, 0, 0.3 + k * 2.2), PI * 0.5, Color(0.40, 0.25, 0.15) if k == 0 else Color(0.22, 0.17, 0.14))
	# 담과 문
	box(Vector3(-4.2, 0, 4.4), Vector3(4.6, 1.3, 0.35), EARTH.lightened(0.15))
	box(Vector3(2.4, 0, 4.4), Vector3(4.6, 1.3, 0.35), EARTH.lightened(0.15))
	for sx in [-1.0, 1.0]:
		box(Vector3(-0.9 + sx * 1.0, 0, 4.4), Vector3(0.3, 2.4, 0.3), RED)
	gable_roof(Vector3(-0.9, 2.4, 4.4), 2.4, 0.9, 0.7, TILE, 0.35, TIMBER)
	pole(Vector3(-5.9, 0, 3.4), 6.4, flag, 1.0, 2.8)


func horse(o: Vector3, yaw: float, col: Color) -> void:
	var keep := xf
	xf = keep * Transform3D(Basis(Vector3.UP, yaw), o)
	box(Vector3(0, 0.75, 0), Vector3(1.5, 0.65, 0.5), col)
	for sx in [-0.6, 0.6]:
		for sz in [-0.16, 0.16]:
			box(Vector3(sx, 0, sz), Vector3(0.16, 0.8, 0.14), col.darkened(0.2))
	box(Vector3(0.85, 1.15, 0), Vector3(0.36, 0.75, 0.3), col)
	box(Vector3(1.12, 1.6, 0), Vector3(0.62, 0.32, 0.26), col.darkened(0.1))
	xf = keep


## 대장간: 가마와 굴뚝(불빛은 도시가 따로 단다), 모루, 숯 더미
func forge(flag: Color) -> void:
	box(Vector3(-2.6, 0, -2.4), Vector3(6.4, 2.6, 4.4), EARTH.darkened(0.08))
	gable_roof(Vector3(-2.6, 2.6, -2.4), 6.4, 4.4, 2.0, TILE_L.darkened(0.1), 0.6, EARTH.darkened(0.08))
	# 불가마
	cyl(Vector3(3.6, 0, -2.2), 1.9, 3.4, EARTH_D, 10, 0.62)
	cyl(Vector3(3.6, 3.4, -2.2), 0.9, 2.6, EARTH_D.darkened(0.15), 8, 0.8)
	box(Vector3(3.6, 0.2, -0.45), Vector3(1.1, 1.1, 0.4), Color(0.95, 0.42, 0.10))
	# 열린 처마 밑 작업장
	for sx in [-1.0, 1.0]:
		box(Vector3(-2.6 + sx * 2.8, 0, 2.6), Vector3(0.24, 2.2, 0.24), TIMBER)
	quad(Vector3(-6.0, 2.65, -0.1), Vector3(0.8, 2.65, -0.1), Vector3(0.8, 2.1, 3.0), Vector3(-6.0, 2.1, 3.0), THATCH_D, 1.0)
	box(Vector3(-2.6, 0, 1.4), Vector3(0.9, 0.7, 0.6), STONE.darkened(0.45))
	box(Vector3(-4.4, 0, 1.4), Vector3(1.3, 0.6, 1.0), TIMBER)
	cyl(Vector3(5.6, 0, 2.6), 1.5, 1.1, Color(0.12, 0.11, 0.11), 8, 0.25)
	cyl(Vector3(2.8, 0, 3.6), 1.1, 0.8, Color(0.12, 0.11, 0.11), 8, 0.25)
	for k in 5:
		box(Vector3(0.6 + 0.35 * k, 0, 4.4), Vector3(0.08, 1.9, 0.08), STONE.darkened(0.2))
	pole(Vector3(-6.0, 0, 4.0), 5.0, flag, 0.9, 1.8)


## 큰 나무(느티나무): 사당과 글방의 그늘
func big_tree(s: float = 1.0) -> void:
	cyl(Vector3.ZERO, 0.75 * s, 3.4 * s, TIMBER.darkened(0.1), 8, 0.7)
	var g := Color(0.33, 0.44, 0.24)
	blob(Vector3(0, 4.6 * s, 0), 2.9 * s, 0.72, g, 3, 0.2)
	blob(Vector3(-1.9 * s, 3.9 * s, 0.7 * s), 1.9 * s, 0.7, g.darkened(0.10), 5, 0.2)
	blob(Vector3(1.9 * s, 4.0 * s, -0.4 * s), 2.0 * s, 0.7, g.lightened(0.07), 9, 0.2)


## 사당(社): 흙으로 쌓은 세 층 단 · 신목 · 붉은 문 · 작은 집
func shrine(flag: Color) -> void:
	box(Vector3(-2.2, 0, -1.4), Vector3(7.4, 0.7, 6.6), EARTH, 0.94, EARTH.lightened(0.12))
	box(Vector3(-2.2, 0.7, -1.4), Vector3(5.2, 0.7, 4.6), EARTH.lightened(0.05), 0.92, EARTH.lightened(0.16))
	box(Vector3(-2.2, 1.4, -2.2), Vector3(3.2, 1.9, 2.2), PLASTER)
	for sx in [-1.0, 1.0]:
		box(Vector3(-2.2 + sx * 1.5, 1.4, -0.7), Vector3(0.24, 1.9, 0.24), RED)
	hip_roof(Vector3(-2.2, 3.3, -1.9), 3.4, 2.9, 1.5, TILE, 0.8, 0.4)
	cyl(Vector3(-2.2, 1.4, 0.7), 0.45, 0.7, Color(0.28, 0.36, 0.30), 8, 1.2)       # 제사 솥
	var keep := xf
	xf = keep * Transform3D(Basis(), Vector3(4.2, 0, -2.4))
	big_tree(1.05)
	xf = keep
	for sx in [-1.0, 1.0]:
		box(Vector3(-2.2 + sx * 1.5, 0, 4.6), Vector3(0.32, 3.0, 0.32), RED)
	box(Vector3(-2.2, 3.0, 4.6), Vector3(4.2, 0.3, 0.4), RED)
	fence(Vector3(-6.6, 0, 4.6), Vector3(-4.0, 0, 4.6), 0.9)
	fence(Vector3(-0.4, 0, 4.6), Vector3(6.6, 0, 4.6), 0.9)
	pole(Vector3(6.0, 0, 3.4), 4.8, flag, 0.7, 2.2)


## 나무 그늘 아래 글방: 벽 없는 정자와 책상
func school() -> void:
	box(Vector3.ZERO, Vector3(6.4, 0.45, 3.6), STONE.lightened(0.05))
	for sx in [-1.0, 0.0, 1.0]:
		for sz in [-1.0, 1.0]:
			box(Vector3(sx * 2.7, 0.45, sz * 1.4), Vector3(0.24, 2.3, 0.24), RED)
	hip_roof(Vector3(0, 2.75, 0), 5.8, 3.2, 1.5, TILE, 0.9, 0.5)
	for i in 3:
		box(Vector3(-1.8 + i * 1.8, 0.45, 0.3), Vector3(1.0, 0.45, 0.5), TIMBER_L)


## 곳간(둥근 곡식 창고): 논밭이 많을수록 관아 곁에 는다
func granary(r: float = 1.7) -> void:
	cyl(Vector3.ZERO, r * 1.05, 0.35, STONE, 10)
	cyl(Vector3(0, 0.35, 0), r, 2.4, EARTH.lightened(0.16), 10, 0.94)
	cyl(Vector3(0, 2.75, 0), r * 1.35, 1.5, THATCH, 10, 0.0, 1.0)


## 봉화대(성벽 시설의 표시): 다진 흙 대 위의 불 피우는 곳
func beacon(flag: Color) -> void:
	box(Vector3(0, 0, -1.0), Vector3(6.4, 4.6, 6.0), EARTH, 0.74, EARTH.lightened(0.12))
	for i in 4:
		for sx in [-1.0, 1.0]:
			box(Vector3(sx * (0.8 + 0.9 * (i % 2)), 4.6, -3.0 if i < 2 else 1.0), Vector3(0.7, 0.7, 0.4), EARTH.lightened(0.05))
	box(Vector3(0, 4.6, -1.0), Vector3(1.5, 0.9, 1.5), STONE.darkened(0.2))
	cyl(Vector3(0, 5.5, -1.0), 0.55, 0.7, TIMBER, 6, 0.4)
	for i in 6:
		box(Vector3(3.9, 0.55 * i, 1.6 - 0.75 * i), Vector3(1.3, 0.55, 0.8), EARTH.lightened(0.15))
	pole(Vector3(1.8, 4.6, -2.4), 4.6, flag, 1.4, 2.1)


## 빈 터: 말뚝과 새끼줄, 쌓아 둔 나무
func empty_lot() -> void:
	var pts := [Vector3(-5.6, 0, 4.2), Vector3(5.6, 0, 4.2), Vector3(5.6, 0, -4.2), Vector3(-5.6, 0, -4.2)]
	for i in 4:
		box(pts[i], Vector3(0.26, 1.2, 0.26), TIMBER_L, 0.6)
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1) % 4]
		var m := (a + b) * 0.5
		var along := absf(b.x - a.x) > 1.0
		box(m + Vector3(0, 0.8, 0), Vector3(11.2 if along else 0.07, 0.07, 0.07 if along else 8.4), CLOTH.darkened(0.1))


## 짓는 중: 기둥 뼈대와 비계, 목재 더미. p = 얼마나 지었나(0~1)
func scaffold(p: float) -> void:
	box(Vector3(0, 0, 0), Vector3(10.0, 0.45, 7.4), EARTH.lightened(0.12))
	var hh := lerpf(1.6, 4.6, p)
	for x in 4:
		for z in 2:
			box(Vector3(-4.2 + x * 2.8, 0.45, -2.8 + z * 5.6), Vector3(0.3, hh, 0.3), TIMBER_L)
	for z in 2:
		box(Vector3(0, 0.45 + hh * 0.55, -2.8 + z * 5.6), Vector3(8.8, 0.18, 0.2), TIMBER_L)
		if p > 0.4:
			box(Vector3(0, 0.45 + hh, -2.8 + z * 5.6), Vector3(8.8, 0.22, 0.24), TIMBER_L)
	if p > 0.4:
		for k in 6:
			var x := -4.0 + k * 1.6
			quad(Vector3(x, 0.6 + hh, 3.2), Vector3(x + 0.2, 0.6 + hh, 3.2), Vector3(x + 0.2, 2.2 + hh, 0), Vector3(x, 2.2 + hh, 0), TIMBER_L)
			quad(Vector3(x, 2.2 + hh, 0), Vector3(x + 0.2, 2.2 + hh, 0), Vector3(x + 0.2, 0.6 + hh, 3.2), Vector3(x, 0.6 + hh, 3.2), TIMBER_L.darkened(0.2))
	# 비계
	for x in 5:
		box(Vector3(-5.6 + x * 2.8, 0, 4.4), Vector3(0.14, 4.4, 0.14), TIMBER)
	for y in 2:
		box(Vector3(0, 1.8 + y * 1.8, 4.4), Vector3(11.6, 0.1, 0.7), TIMBER)
	# 목재·돌 더미
	for i in 4:
		box(Vector3(6.6, 0.32 * (i / 2), -2.0 + 0.4 * (i % 2)), Vector3(0.34, 0.32, 4.4), TIMBER_L.darkened(0.1 * (i % 2)))
	box(Vector3(-6.6, 0, 1.0), Vector3(1.6, 0.8, 1.6), STONE, 0.8)


## 논밭 한 뙈기(가로 13 × 세로 10): 이랑과 두렁. 작물 키는 kit.gdshader가 계절마다 바꾼다(COLOR.a = 0.5 표시)
func field(rng: RandomNumberGenerator) -> void:
	box(Vector3(0, -0.15, 0), Vector3(13.4, 0.35, 10.4), EARTH_D.darkened(0.05), 1.0, EARTH_D.darkened(0.12))
	for px in 3:
		for pz in 2:
			var ox := -4.4 + px * 4.4
			var oz := -2.55 + pz * 5.1
			var rows := 5
			for r in rows:
				var z := oz - 2.0 + r * 1.0
				# 작물 줄: 옆면 넷과 윗면(표시 0.5)
				crop(Vector3(ox, 0.2, z), 3.9, 0.62, 0.62 + rng.randf() * 0.12)


func crop(o: Vector3, w: float, d: float, h: float) -> void:
	var col := Color(0.55, 0.60, 0.28)
	var hx := w * 0.5
	var hz := d * 0.5
	var y0 := o.y
	var y1 := o.y + h
	quad(Vector3(o.x - hx, y1, o.z + hz * 0.6), Vector3(o.x + hx, y1, o.z + hz * 0.6), Vector3(o.x + hx, y0, o.z + hz), Vector3(o.x - hx, y0, o.z + hz), col, 0.5)
	quad(Vector3(o.x + hx, y1, o.z - hz * 0.6), Vector3(o.x - hx, y1, o.z - hz * 0.6), Vector3(o.x - hx, y0, o.z - hz), Vector3(o.x + hx, y0, o.z - hz), col, 0.5)
	quad(Vector3(o.x - hx, y1, o.z - hz * 0.6), Vector3(o.x + hx, y1, o.z - hz * 0.6), Vector3(o.x + hx, y1, o.z + hz * 0.6), Vector3(o.x - hx, y1, o.z + hz * 0.6), col.lightened(0.08), 0.5)


# ------------------------------------------------------------------ 성벽
## 성벽 한 줄(a→b, 바깥은 오른쪽). level 0 목책, 1 낮은 토성, 2 높은 토성과 성가퀴, 3 더 두껍고 높게
func wall_run(a: Vector3, b: Vector3, level: int) -> void:
	if level <= 0:
		fence(a, b, 2.0, 0.7)
		return
	var h := [0.0, 2.6, 4.2, 5.6][level] as float
	var t := [0.0, 1.8, 2.4, 3.0][level] as float
	var L := a.distance_to(b)
	var m := (a + b) * 0.5
	var along := absf(b.x - a.x) > absf(b.z - a.z)
	var keep := xf
	xf = keep * Transform3D(Basis(Vector3.UP, 0.0 if along else PI * 0.5), m)
	box(Vector3.ZERO, Vector3(L, h, t), EARTH, 1.0, EARTH.lightened(0.14))
	# 다진 흙 켜(가로줄)와 아래가 넓은 모양
	box(Vector3.ZERO, Vector3(L, h * 0.35, t + 0.5), EARTH.darkened(0.07))
	if level >= 2:
		var k := int(L / 1.5)
		for i in k:
			var x := -L * 0.5 + (i + 0.5) * L / k
			for sz in [-1.0, 1.0]:
				box(Vector3(x, h, sz * (t * 0.5 - 0.18)), Vector3(0.85, 0.8, 0.36), EARTH.lightened(0.05))
	xf = keep


## 성 모서리 망루
func corner_tower(level: int, flag: Color) -> void:
	if level <= 0:
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				box(Vector3(sx * 0.8, 0, sz * 0.8), Vector3(0.2, 3.4, 0.2), TIMBER)
		box(Vector3(0, 3.4, 0), Vector3(2.2, 0.2, 2.2), TIMBER_L)
		hip_roof(Vector3(0, 4.7, 0), 2.0, 2.0, 0.9, THATCH_D, 0.4, 0.0)
		return
	var h := [0.0, 3.0, 5.0, 6.6][level] as float
	box(Vector3.ZERO, Vector3(4.2, h, 4.2), EARTH, 0.86, EARTH.lightened(0.14))
	if level >= 2:
		box(Vector3(0, h, 0), Vector3(3.0, 2.0, 3.0), PLASTER)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				box(Vector3(sx * 1.5, h, sz * 1.5), Vector3(0.24, 2.0, 0.24), RED)
		hip_roof(Vector3(0, h + 2.0, 0), 3.0, 3.0, 1.7, TILE, 0.85, 0.15)
	else:
		pole(Vector3(0, h, 0), 3.4, flag, 1.0, 1.6)


## 성문. level에 따라 문루가 한 층·두 층
func gate(level: int, flag: Color) -> void:
	if level <= 0:
		for sx in [-1.0, 1.0]:
			box(Vector3(sx * 2.0, 0, 0), Vector3(0.4, 3.4, 0.4), TIMBER)
		box(Vector3(0, 3.2, 0), Vector3(4.8, 0.36, 0.36), TIMBER)
		pole(Vector3(-2.6, 0, 0), 5.0, flag, 1.1, 1.8)
		return
	var h := [0.0, 3.2, 5.0, 6.4][level] as float
	for sx in [-1.0, 1.0]:
		box(Vector3(sx * 3.3, 0, 0), Vector3(3.6, h, 4.4), EARTH, 0.94, EARTH.lightened(0.14))
	box(Vector3(0, h - 1.4, 0), Vector3(3.4, 1.4, 4.2), EARTH.darkened(0.04), 1.0, EARTH.lightened(0.14))
	box(Vector3(0, 0, -1.2), Vector3(3.0, h - 1.4, 0.3), TIMBER.darkened(0.25))
	box(Vector3(0, h, 0), Vector3(7.4, 2.2, 3.4), PLASTER)
	for i in 5:
		box(Vector3(-3.7 + i * 1.85, h, 1.75), Vector3(0.3, 2.2, 0.3), RED)
	hip_roof(Vector3(0, h + 2.2, 0), 7.4, 3.4, 1.9, TILE, 1.1, 0.6)
	if level >= 3:
		box(Vector3(0, h + 3.4, 0), Vector3(4.6, 1.8, 2.2), PLASTER)
		for sx in [-1.0, 1.0]:
			box(Vector3(sx * 2.3, h + 3.4, 1.1), Vector3(0.26, 1.8, 0.26), RED)
		hip_roof(Vector3(0, h + 5.2, 0), 4.6, 2.2, 1.7, TILE, 0.95, 0.55)
	for sx in [-1.0, 1.0]:
		pole(Vector3(sx * 4.6, h, 1.4), 4.0, flag, 1.1, 1.8)


# ------------------------------------------------------------------ 소달구지
## 고리(가운데, 가로 반지름 벡터, 세로 반지름 벡터)를 이어 만든 둥근 몸. roof 칸은 cart.gdshader의 '움직이는 자리'로도 쓴다
func tube(rings: Array, seg: int, col: Color, roof: float = 0.0, dark := []) -> void:
	var base := v.size()
	for r in rings.size():
		var q: Array = rings[r]
		var o: Vector3 = q[0]
		var axis: Vector3 = ((rings[mini(r + 1, rings.size() - 1)][0] as Vector3) - (rings[maxi(r - 1, 0)][0] as Vector3)).normalized()
		var sh: float = dark[r] if r < dark.size() else 1.0
		for i in seg:
			var a := TAU * i / seg
			var d: Vector3 = (q[1] as Vector3) * cos(a) + (q[2] as Vector3) * sin(a)
			v.append(xf * (o + d))
			var nm: Vector3 = (q[1] as Vector3).normalized() * cos(a) + (q[2] as Vector3).normalized() * sin(a)
			n.append((xf.basis * (nm - axis * nm.dot(axis))).normalized())
			c.append(Color(col.r * sh, col.g * sh, col.b * sh, roof))
	for r in rings.size() - 1:
		# 고리가 어느 쪽으로 돌든 바깥이 앞면(시계 방향)이 되게
		var out: bool = (rings[r][1] as Vector3).cross(rings[r][2]).dot((rings[r + 1][0] as Vector3) - (rings[r][0] as Vector3)) >= 0.0
		for i in seg:
			var i2 := (i + 1) % seg
			var a0 := base + r * seg + i
			var a1 := base + r * seg + i2
			idx.append_array([a0, a0 + seg, a1, a1, a0 + seg, a1 + seg] if out else [a0, a1, a0 + seg, a1, a1 + seg, a0 + seg])


## 두 점을 잇는 막대(각진 통)
func bar(a: Vector3, b: Vector3, r: float, col: Color, roof: float = 0.0, seg: int = 5) -> void:
	var d := (b - a).normalized()
	var side := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(d)
	tube([[a, side * r, up * r], [b, side * r, up * r]], seg, col, roof)


## 소달구지: 앞은 +z. 바퀴(1) · 소의 다리(2 · 3) · 소의 목(4)은 cart.gdshader가 움직인다.
## 『사기』 평준서에 "將相或乘牛車"라 했다: 전쟁 끝이라 말이 모자라 장수와 재상도 소가 끄는 수레를 탔다(history.md 29절)
const WHEEL_R := 0.66
const AXLE_Z := -1.65

static func ox_cart() -> ArrayMesh:
	var k := Kit.new()
	var hide := Color(0.47, 0.30, 0.17)
	# 몸통과 목과 머리
	var rings := []
	for q in [[0.30, 1.06, 0.05, 0.07], [0.36, 1.04, 0.22, 0.26], [0.60, 1.00, 0.33, 0.37], [1.00, 0.97, 0.37, 0.41], [1.40, 1.00, 0.35, 0.40], [1.72, 1.09, 0.28, 0.41], [1.95, 1.08, 0.20, 0.30]]:
		rings.append([Vector3(0, q[1], q[0]), Vector3(q[2], 0, 0), Vector3(0, q[3], 0)])
	k.tube(rings, 10, hide, 0.0, [0.7, 0.86, 1.0, 1.0, 1.0, 1.06, 0.95])
	rings = []
	for q in [[1.90, 1.08, 0.20, 0.30], [2.20, 1.10, 0.15, 0.21], [2.38, 1.13, 0.125, 0.15], [2.46, 1.14, 0.145, 0.155], [2.62, 1.06, 0.115, 0.125], [2.80, 0.95, 0.088, 0.088], [2.87, 0.91, 0.06, 0.055], [2.88, 0.905, 0.01, 0.01]]:
		rings.append([Vector3(0, q[1], q[0]), Vector3(q[2], 0, 0), Vector3(0, q[3], 0)])
	k.tube(rings, 9, hide, 4.0, [0.95, 0.96, 1.0, 1.08, 1.0, 0.62, 0.45, 0.4])
	for sx in [-1.0, 1.0]:
		# 뿔과 귀
		k.tube([[Vector3(sx * 0.09, 1.24, 2.45), Vector3(0, 0, 0.040), Vector3(0, 0.040, 0)], [Vector3(sx * 0.23, 1.31, 2.48), Vector3(0, 0, 0.032), Vector3(0, 0.032, 0)], [Vector3(sx * 0.30, 1.45, 2.54), Vector3(0, 0, 0.018), Vector3(sx * -0.018, 0, 0)], [Vector3(sx * 0.27, 1.55, 2.58), Vector3(0, 0, 0.004), Vector3(sx * -0.004, 0, 0)]], 5, Color(0.78, 0.72, 0.58), 4.0)
		k.tube([[Vector3(sx * 0.12, 1.16, 2.40), Vector3(0, 0, 0.03), Vector3(0, 0.03, 0)], [Vector3(sx * 0.22, 1.13, 2.36), Vector3(0, 0, 0.045), Vector3(0, 0.02, 0)], [Vector3(sx * 0.30, 1.09, 2.34), Vector3(0, 0, 0.005), Vector3(0, 0.005, 0)]], 5, hide.darkened(0.2), 4.0)
		# 다리: 엇갈린 두 짝(왼 앞과 오른 뒤가 함께 나간다)
		for z in [1.74, 0.56]:
			var pair := 2.0 if (sx > 0.0) == (z > 1.0) else 3.0
			k.tube([[Vector3(sx * 0.19, 0.92, z), Vector3(0.12, 0, 0), Vector3(0, 0, 0.17)], [Vector3(sx * 0.20, 0.52, z + 0.02), Vector3(0.070, 0, 0), Vector3(0, 0, 0.085)], [Vector3(sx * 0.20, 0.12, z), Vector3(0.050, 0, 0), Vector3(0, 0, 0.055)], [Vector3(sx * 0.20, 0.0, z + 0.02), Vector3(0.070, 0, 0), Vector3(0, 0, 0.080)]], 6, hide.darkened(0.12), pair, [1.0, 0.92, 0.6, 0.35])
	k.tube([[Vector3(0, 1.26, 0.34), Vector3(0.03, 0, 0), Vector3(0, 0, 0.03)], [Vector3(0, 1.02, 0.24), Vector3(0.022, 0, 0), Vector3(0, 0, 0.022)], [Vector3(0, 0.66, 0.25), Vector3(0.040, 0, 0), Vector3(0, 0, 0.040)], [Vector3(0, 0.50, 0.26), Vector3(0.006, 0, 0), Vector3(0, 0, 0.006)]], 5, hide.darkened(0.35))
	# 멍에와 끌채
	k.bar(Vector3(-0.46, 1.42, 2.00), Vector3(0.46, 1.42, 2.00), 0.045, TIMBER)
	for sx in [-1.0, 1.0]:
		k.bar(Vector3(sx * 0.44, 1.40, 2.02), Vector3(sx * 0.48, 0.90, -0.60), 0.034, TIMBER_L.darkened(0.15))
		k.bar(Vector3(sx * 0.40, 1.42, 2.00), Vector3(sx * 0.17, 0.90, 2.02), 0.022, TIMBER)
	# 수레 바닥과 난간
	k.box(Vector3(0, 0.80, -1.62), Vector3(1.16, 0.10, 2.10), TIMBER_L.darkened(0.1))
	for sx in [-1.0, 1.0]:
		k.box(Vector3(sx * 0.57, 0.90, -1.62), Vector3(0.06, 0.26, 2.10), TIMBER)
	# 삿자리 덮개: 둥근 살에 얹은 자리
	var hoops := []
	for z in [-2.62, -2.10, -1.65, -1.20, -0.72]:
		hoops.append(z)
	var arch := func(z: float, r: float, i: int, m: int) -> Vector3:
		var a := PI * i / m
		return Vector3(cos(a) * r, 1.02 + sin(a) * r * 1.42, z)
	for h in hoops.size() - 1:
		for i in 8:
			var za: float = hoops[h]
			var zb: float = hoops[h + 1]
			var mat := THATCH.darkened(0.04 + 0.05 * ((h + i) % 2))
			k.quad(arch.call(zb, 0.56, i, 8), arch.call(za, 0.56, i, 8), arch.call(za, 0.56, i + 1, 8), arch.call(zb, 0.56, i + 1, 8), mat)
	for z in hoops:
		for i in 8:
			k.bar(arch.call(z, 0.575, i, 8), arch.call(z, 0.575, i + 1, 8), 0.020, TIMBER_L.darkened(0.25), 0.0, 4)
	# 덮개 안의 그늘과 가마니
	k.quad(Vector3(-0.54, 0.90, -0.92), Vector3(-0.54, 1.62, -0.92), Vector3(0.54, 1.62, -0.92), Vector3(0.54, 0.90, -0.92), Color(0.13, 0.10, 0.08))
	for q in [[-0.26, 0.98, -2.60], [0.24, 0.98, -2.62], [0.0, 1.22, -2.52]]:
		k.tube([[Vector3(q[0], q[1], q[2] - 0.20), Vector3(0.01, 0, 0), Vector3(0, 0.01, 0)], [Vector3(q[0], q[1], q[2] - 0.14), Vector3(0.18, 0, 0), Vector3(0, 0.12, 0)], [Vector3(q[0], q[1], q[2] + 0.20), Vector3(0.19, 0, 0), Vector3(0, 0.13, 0)]], 8, CLOTH.darkened(0.12))
	# 앞에 걸터앉은 몰이꾼: 베옷 · 무릎 · 삿갓 · 채찍
	k.tube([[Vector3(0, 0.90, -0.62), Vector3(0.23, 0, 0), Vector3(0, 0, 0.17)], [Vector3(0, 1.14, -0.64), Vector3(0.20, 0, 0), Vector3(0, 0, 0.14)], [Vector3(0, 1.42, -0.60), Vector3(0.21, 0, 0), Vector3(0, 0, 0.12)], [Vector3(0, 1.52, -0.58), Vector3(0.07, 0, 0), Vector3(0, 0, 0.07)]], 8, Color(0.52, 0.46, 0.36))
	k.tube([[Vector3(0, 1.50, -0.57), Vector3(0.08, 0, 0), Vector3(0, 0, 0.08)], [Vector3(0, 1.72, -0.56), Vector3(0.09, 0, 0), Vector3(0, 0, 0.10)]], 7, Color(0.72, 0.56, 0.42))
	k.tube([[Vector3(0, 1.66, -0.56), Vector3(0.36, 0, 0), Vector3(0, 0, 0.36)], [Vector3(0, 1.90, -0.56), Vector3(0.02, 0, 0), Vector3(0, 0, 0.02)]], 9, THATCH.lightened(0.08))
	for sx in [-1.0, 1.0]:
		k.bar(Vector3(sx * 0.11, 0.96, -0.56), Vector3(sx * 0.13, 0.98, -0.20), 0.085, Color(0.40, 0.35, 0.28), 0.0, 6)
		k.bar(Vector3(sx * 0.13, 0.98, -0.20), Vector3(sx * 0.13, 0.62, -0.14), 0.060, Color(0.40, 0.35, 0.28), 0.0, 6)
	k.bar(Vector3(0.20, 1.36, -0.58), Vector3(0.24, 1.22, -0.26), 0.055, Color(0.52, 0.46, 0.36))
	k.bar(Vector3(0.24, 1.22, -0.26), Vector3(0.10, 1.96, 0.70), 0.014, TIMBER, 0.0, 4)
	# 바퀴: 테 · 살 · 통
	for sx in [-1.0, 1.0]:
		var x: float = sx * 0.74
		var m := 16
		for i in m:
			var a0 := TAU * i / m
			var a1 := TAU * (i + 1) / m
			var at := func(a: float, r: float, dx: float) -> Vector3:
				return Vector3(x + dx, WHEEL_R + cos(a) * r, AXLE_Z + sin(a) * r)
			for side in [-1.0, 1.0]:
				var e: float = side * 0.045
				var pts := [at.call(a0, WHEEL_R, e), at.call(a1, WHEEL_R, e), at.call(a1, WHEEL_R - 0.10, e), at.call(a0, WHEEL_R - 0.10, e)]
				if side > 0.0:
					pts.reverse()
				k.quad(pts[0], pts[1], pts[2], pts[3], TIMBER, 1.0)
			k.quad(at.call(a0, WHEEL_R, 0.045), at.call(a1, WHEEL_R, 0.045), at.call(a1, WHEEL_R, -0.045), at.call(a0, WHEEL_R, -0.045), TIMBER.darkened(0.2), 1.0)
		for i in 10:
			var a := TAU * i / 10.0
			k.bar(Vector3(x, WHEEL_R, AXLE_Z), Vector3(x, WHEEL_R + cos(a) * (WHEEL_R - 0.08), AXLE_Z + sin(a) * (WHEEL_R - 0.08)), 0.026, TIMBER_L.darkened(0.12), 1.0, 4)
		k.tube([[Vector3(x - 0.11, WHEEL_R, AXLE_Z), Vector3(0, 0, 0.10), Vector3(0, 0.10, 0)], [Vector3(x + 0.11, WHEEL_R, AXLE_Z), Vector3(0, 0, 0.10), Vector3(0, 0.10, 0)]], 8, TIMBER, 1.0)
		k.tube([[Vector3(x + sx * 0.11, WHEEL_R, AXLE_Z), Vector3(0, 0, 0.10), Vector3(0, 0.10, 0)], [Vector3(x + sx * 0.115, WHEEL_R, AXLE_Z), Vector3(0, 0, 0.01), Vector3(0, 0.01, 0)]], 8, TIMBER_L, 1.0)
	return k.mesh(true)
