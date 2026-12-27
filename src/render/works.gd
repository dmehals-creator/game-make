extends RefCounted
## 목수: 싸움터의 건물과 살림살이를 면으로 쌓는다 — 통나무 · 널 · 천 · 밧줄 · 기와지붕 · 다진 흙 · 항아리(그림 파일 없이 코드로만).
## 무늬는 works.gdshader가 번호를 보고 그린다. 막사는 camp.gd, 성벽과 문루는 rampart.gd가 이것으로 짓는다.
## 쓰는 법: var w := Works.new(); w.ink(색, 무늬).box(…).pole(…); var m := w.mesh()
## 자리는 xf를 거친다(집 하나를 통째로 옮기거나 돌릴 때 at()).

const EARTH := 1.0        # 다진 흙: uv = (벽을 따라, 높이)
const BARK := 2.0         # 통나무: uv = (둘레, 길이)
const CANVAS := 3.0       # 삼베: uv = (솔기를 가로질러, 높이)
const TILE := 4.0         # 기와: uv = (처마를 따라, 내려온 거리)
const EAVE := 5.0         # 막새: uv = (처마를 따라, 0~1)
const THATCH := 6.0
const PLASTER := 7.0
const LATTICE := 8.0
const LACQUER := 9.0
const STONE := 10.0
const BOARDS := 11.0      # 널판: uv = (널을 가로질러, 널을 따라)
const WOOD := 12.0        # 켠 나무: uv = (둘레, 길이)
const RINGS := 13.0       # 나이테: uv = 가운데에서 잰 자리
const WICKER := 14.0
const SACK := 15.0
const STRAW := 16.0
const SOIL := 17.0
const DARK := 18.0        # 빛이 닿지 않는 안쪽
const GLOW := 19.0        # 밤이면 불빛이 새는 안쪽
const GILT := 20.0
const ROPE := 21.0
const HIDE := 22.0        # 북 가죽: uv = 가운데에서 잰 자리(반지름 0.62)
const VALANCE := 23.0     # 휘장의 드림: uv = (처마를 따라, 0~1)
const SHIELD := 24.0
const DOOR := 25.0
const CHAR := 26.0
const CLOTH := 27.0
const SILK := 28.0
const DRAPE := 29.0       # 드리운 휘장: uv.y가 높이(밑단에 두 줄)
const BANNER := 30.0      # 내건 천: sheet(…, "frame")으로 지은 것. 두 줄 테두리

# 물감(광물 안료처럼 가라앉은 색)
const MUD := Color(0.70, 0.585, 0.43)
const MUD_D := Color(0.55, 0.445, 0.32)
const LOG := Color(0.40, 0.295, 0.205)
const LOG_D := Color(0.29, 0.21, 0.15)
const SAWN := Color(0.58, 0.435, 0.285)
const HEMP := Color(0.89, 0.82, 0.68)
const HEMP_D := Color(0.72, 0.63, 0.48)
const CORD := Color(0.62, 0.52, 0.36)
const RED := Color(0.55, 0.13, 0.095)
const BLACK := Color(0.12, 0.10, 0.09)
const ROOF := Color(0.285, 0.29, 0.30)
const LIME := Color(0.86, 0.81, 0.71)
const REEDY := Color(0.70, 0.565, 0.335)
const BRONZE := Color(0.80, 0.62, 0.32)
const CLAY := Color(0.44, 0.295, 0.215)
const ROCK := Color(0.56, 0.54, 0.50)
const TEAM := Color(0.73, 0.73, 0.73)   # 편 색을 받는 자리(밝기의 곱 1)

static var _mat: ShaderMaterial

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var u := PackedVector2Array()
var p := PackedVector2Array()
var idx := PackedInt32Array()
var xf := Transform3D.IDENTITY
var col := Color.WHITE
var pat := WOOD
var sway := 0.0


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://src/render/works.gdshader")
	return _mat


## 날씨와 밤불을 처음 상태로(새 싸움마다)
static func fresh() -> void:
	for k in ["snow", "wet", "lamp"]:
		material().set_shader_parameter(k, 0.0)
	material().set_shader_parameter("wind", 1.0)
	material().set_shader_parameter("near_cut", 6.0)


## 눈(snow) · 비(wet) · 바람(wind) · 밤불(lamp)
static func mood(key: String, v: float) -> void:
	material().set_shader_parameter(key, v)


## 타 버린 것의 재질
static func charred() -> ShaderMaterial:
	var m: ShaderMaterial = material().duplicate()
	m.set_shader_parameter("burn", 1.0)
	return m


## 다음에 쌓을 것의 색과 무늬. tint = 편 색을 받는 만큼, wave = 바람에 흔들리는 폭(미터)
func ink(color: Color, pattern: float, tint := 0.0, wave := 0.0) -> RefCounted:
	col = Color(color.r, color.g, color.b, tint)
	pat = pattern
	sway = wave
	return self


func at(pos: Vector3, yaw := 0.0, s := 1.0) -> RefCounted:
	xf = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), pos)
	return self


func home() -> RefCounted:
	xf = Transform3D.IDENTITY
	return self


func tris() -> int:
	return idx.size() / 3


func dot(pos: Vector3, nrm: Vector3, uv: Vector2, wave := -1.0) -> int:
	v.append(xf * pos)
	n.append((xf.basis * nrm).normalized())
	c.append(col)
	u.append(uv)
	p.append(Vector2(pat, sway if wave < 0.0 else wave))
	return v.size() - 1


## 네모난 면 a-b-d-e(바깥에서 볼 때 왼쪽 위부터 시계 방향). uv는 (a에서 b 쪽, a에서 e 쪽) 미터에 o를 더한 것
func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, o := Vector2.ZERO, along := false) -> void:
	var nm := (d - a).cross(b - a)
	if nm.length_squared() < 0.0000001:
		nm = (e - a).cross(d - a)
	nm = nm.normalized()
	var ax := (b - a).normalized() if a.distance_squared_to(b) > 0.000001 else (d - e).normalized()
	var ay := nm.cross(ax)
	if ay.dot(e - a) < 0.0:
		ay = -ay
	var i := v.size()
	for q in [a, b, d, e]:
		var t := Vector2((q - a).dot(ax), (q - a).dot(ay))
		dot(q, nm, (Vector2(t.y, t.x) if along else t) + o)
	idx.append_array([i, i + 1, i + 2, i, i + 2, i + 3])


## 세운 벽의 면: 왼쪽 아래 a, 오른쪽 아래 b(바깥에서 볼 때), 높이 h. uv = (벽을 따라, 높이)
func panel(a: Vector3, b: Vector3, h: float, u0 := 0.0) -> void:
	var up := Vector3(0, h, 0)
	var nm := (b - a).cross(up).normalized()
	var L := a.distance_to(b)
	var i := v.size()
	dot(a + up, nm, Vector2(u0, a.y + h))
	dot(b + up, nm, Vector2(u0 + L, b.y + h))
	dot(b, nm, Vector2(u0 + L, b.y))
	dot(a, nm, Vector2(u0, a.y))
	idx.append_array([i, i + 1, i + 2, i, i + 2, i + 3])


## 상자: 바닥 가운데 o, 크기 s. taper = 위가 좁아지는 비율, turn = 돌림. 옆면의 uv = (둘레, 높이), 윗면 = (x, z)
func box(o: Vector3, s: Vector3, turn := Basis(), taper := 1.0) -> RefCounted:
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	var b := [Vector3(-hx, 0, hz), Vector3(hx, 0, hz), Vector3(hx, 0, -hz), Vector3(-hx, 0, -hz)]
	var t := []
	for q in b:
		t.append(Vector3(q.x * taper, s.y, q.z * taper))
	var uu := 0.0
	for k in 4:
		var a0: Vector3 = b[k]
		var a1: Vector3 = b[(k + 1) % 4]
		var t0: Vector3 = t[k]
		var t1: Vector3 = t[(k + 1) % 4]
		var nm := (turn * (a1 - a0).cross(t0 - a0)).normalized()
		var L := a0.distance_to(a1)
		var i := v.size()
		dot(o + turn * t0, nm, Vector2(uu, o.y + s.y))
		dot(o + turn * t1, nm, Vector2(uu + L, o.y + s.y))
		dot(o + turn * a1, nm, Vector2(uu + L, o.y))
		dot(o + turn * a0, nm, Vector2(uu, o.y))
		idx.append_array([i, i + 1, i + 2, i, i + 2, i + 3])
		uu += L
	for side in [1.0, -1.0]:
		var i := v.size()
		var f: Array = t if side > 0.0 else b
		for q in ([3, 2, 1, 0] if side > 0.0 else [0, 1, 2, 3]):
			dot(o + turn * f[q], turn * Vector3(0, side, 0), Vector2(f[q].x + o.x, f[q].z + o.z))
		idx.append_array([i, i + 1, i + 2, i, i + 2, i + 3])
	return self


## 각재: a에서 b까지, 너비 w × 두께 t. uv = (둘레, 길이)
func beam(a: Vector3, b: Vector3, w: float, t := -1.0, up := Vector3.UP) -> RefCounted:
	if t < 0.0:
		t = w
	var d := (b - a).normalized()
	if absf(d.dot(up)) > 0.98:
		up = Vector3.BACK
	var x := up.cross(d).normalized()
	var y := d.cross(x)
	var L := a.distance_to(b)
	var cs := [x * w * 0.5 + y * t * 0.5, -x * w * 0.5 + y * t * 0.5, -x * w * 0.5 - y * t * 0.5, x * w * 0.5 - y * t * 0.5]
	var uu := 0.0
	var shift := fposmod(a.x * 1.7 + a.z * 2.3 + a.y * 3.1, 7.0)
	for k in 4:
		var q0: Vector3 = cs[k]
		var q1: Vector3 = cs[(k + 1) % 4]
		var nm := (q0 + q1).normalized()
		var wd := q0.distance_to(q1)
		var i := v.size()
		dot(a + q0, nm, Vector2(uu + shift, 0))
		dot(a + q1, nm, Vector2(uu + wd + shift, 0))
		dot(b + q1, nm, Vector2(uu + wd + shift, L))
		dot(b + q0, nm, Vector2(uu + shift, L))
		idx.append_array([i, i + 2, i + 1, i, i + 3, i + 2])
		uu += wd
	for e in [[a, -d, [0, 3, 2, 1]], [b, d, [0, 1, 2, 3]]]:
		var i := v.size()
		var keep := pat
		if pat == WOOD or pat == BARK:
			pat = RINGS
		for q in e[2]:
			var o: Vector3 = cs[q]
			dot(e[0] + o, e[1], Vector2(o.dot(x) + 0.03, o.dot(y) + 0.05))
		pat = keep
		idx.append_array([i, i + 2, i + 1, i, i + 3, i + 2])
	return self


## 통나무: a(아래)에서 b(위)까지. tip = 끝을 깎아 뾰족하게 한 길이(0이면 자른 면), sides = 모서리 수
func pole(a: Vector3, b: Vector3, r0: float, r1 := -1.0, sides := 7, tip := 0.0) -> RefCounted:
	if r1 < 0.0:
		r1 = r0
	var d := (b - a).normalized()
	var x := (Vector3.RIGHT if absf(d.x) < 0.9 else Vector3.BACK).cross(d).normalized()
	var y := d.cross(x)
	var L := a.distance_to(b)
	var shift := fposmod(a.x * 1.7 + a.z * 2.3, 5.0)
	var i0 := v.size()
	for k in sides + 1:
		var g := TAU * k / sides
		var o := x * cos(g) + y * sin(g)
		dot(a + o * r0, o, Vector2(r0 * g + shift, 0))
		dot(b + o * r1, o, Vector2(r0 * g + shift, L))
	for k in sides:
		var q := i0 + k * 2
		idx.append_array([q, q + 1, q + 3, q, q + 3, q + 2])
	var kc := col
	var kp := pat
	if tip > 0.0:
		col = Color(SAWN.r, SAWN.g, SAWN.b, 0.0) if pat == BARK else col
		pat = WOOD
		var i1 := v.size()
		for k in sides:
			var g0 := TAU * k / sides
			var g1 := TAU * (k + 1) / sides
			var o0 := x * cos(g0) + y * sin(g0)
			var o1 := x * cos(g1) + y * sin(g1)
			var nm := ((o0 + o1) * tip + d * r1).normalized()
			dot(b + o0 * r1, nm, Vector2(r1 * g0, 0))
			dot(b + d * tip, nm, Vector2(r1 * (g0 + g1) * 0.5, tip))
			dot(b + o1 * r1, nm, Vector2(r1 * g1, 0))
			idx.append_array([i1, i1 + 1, i1 + 2])
			i1 += 3
	else:
		pat = RINGS if pat == BARK or pat == WOOD else pat
		var i2 := v.size()
		dot(b, d, Vector2(0.01, 0.015))
		for k in sides + 1:
			var g := TAU * k / sides
			dot(b + (x * cos(g) + y * sin(g)) * r1, d, Vector2(cos(g), sin(g)) * r1)
		for k in sides:
			idx.append_array([i2, i2 + 2 + k, i2 + 1 + k])
	col = kc
	pat = kp
	return self


## 밧줄(또는 휜 가지): 점들을 잇는 가는 대롱
func rope(pts: Array, r: float, sides := 4) -> RefCounted:
	var L := 0.0
	var i0 := v.size()
	var side := Vector3.ZERO
	for k in pts.size():
		var d: Vector3 = (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = (Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).cross(d).normalized()
		else:
			side = (side - d * side.dot(d)).normalized()
		var y := d.cross(side)
		if k > 0:
			L += (pts[k] as Vector3).distance_to(pts[k - 1])
		for q in sides + 1:
			var g := TAU * q / sides
			var o := side * cos(g) + y * sin(g)
			dot(pts[k] + o * r, o, Vector2(g / TAU, L))
	for k in pts.size() - 1:
		for q in sides:
			var a := i0 + k * (sides + 1) + q
			var b := a + sides + 1
			idx.append_array([a, b, b + 1, a, b + 1, a + 1])
	return self


## 두 점 사이에 늘어진 줄의 점들
static func hang(a: Vector3, b: Vector3, sag: float, k := 6) -> Array:
	var out := []
	for i in k + 1:
		var t := float(i) / k
		out.append(a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0))
	return out


## 휜 면: g[j][i] = 위에서 아래로 j, 바깥에서 볼 때 왼쪽에서 오른쪽으로 i. 부드러운 법선.
## by = "height" 이면 uv.y가 높이, "down" 이면 위에서 내려온 거리, "unit" 이면 0~1
func sheet(g: Array, by := "height", u0 := 0.0, waves: Array = []) -> RefCounted:
	var J := g.size()
	var I: int = (g[0] as Array).size()
	var i0 := v.size()
	var down := PackedFloat32Array()
	down.resize(I)
	# "frame"(BANNER 무늬): 가로 0~1에 천의 길이 ÷ 너비를 열 배 한 정수의 두 배를 얹어 넘긴다
	var tall := 2.0 * roundf(10.0 * (g[J - 1][0] as Vector3).distance_to(g[0][0]) / maxf((g[0][I - 1] as Vector3).distance_to(g[0][0]), 0.01))
	for j in J:
		var uu := u0
		# 가운데 줄을 기준으로 가로 거리를 잰다(세모난 면에서 솔기가 한 점으로 모이지 않게)
		for i in I:
			var q: Vector3 = g[j][i]
			if i > 0:
				uu += q.distance_to(g[j][i - 1])
			if j > 0:
				down[i] += q.distance_to(g[j - 1][i])
			var rt: Vector3 = g[j][mini(i + 1, I - 1)] - g[j][maxi(i - 1, 0)]
			var dn: Vector3 = g[mini(j + 1, J - 1)][i] - g[maxi(j - 1, 0)][i]
			if rt.length_squared() < 0.0000001:
				var jj := mini(j + 1, J - 1)
				rt = g[jj][mini(i + 1, I - 1)] - g[jj][maxi(i - 1, 0)]
			var nm := dn.cross(rt)
			var w := sway
			if not waves.is_empty():
				w = sway * float(waves[j])
			dot(q, nm if nm.length_squared() > 0.0000001 else Vector3.UP, Vector2(uu if by != "frame" else float(i) / (I - 1) + tall, q.y if by == "height" else (down[i] if by == "down" else float(j) / (J - 1))), w)
	for j in J - 1:
		for i in I - 1:
			var a := i0 + j * I + i
			idx.append_array([a, a + 1, a + I + 1, a, a + I + 1, a + I])
	return self


## 돌려 깎은 것(항아리 · 북 · 꼭지): prof = 아래에서 위로 Vector2(반지름, 높이). turn = 세운 방향
func lathe(o: Vector3, prof: Array, sides := 10, turn := Basis()) -> RefCounted:
	var i0 := v.size()
	var L := 0.0
	for k in prof.size():
		var q: Vector2 = prof[k]
		if k > 0:
			L += q.distance_to(prof[k - 1])
		var d: Vector2 = (prof[mini(k + 1, prof.size() - 1)] - prof[maxi(k - 1, 0)]).normalized()
		for s in sides + 1:
			var g := TAU * s / sides
			var r := Vector3(cos(g), 0, sin(g))
			dot(o + turn * (r * q.x + Vector3(0, q.y, 0)), turn * (r * d.y - Vector3(0, d.x, 0)), Vector2(g * maxf(q.x, 0.05), L))
	for k in prof.size() - 1:
		for s in sides:
			var a := i0 + k * (sides + 1) + s
			var b := a + sides + 1
			idx.append_array([a, b + 1, b, a, a + 1, b + 1])
	return self


## 둥근 판(북 가죽 · 바퀴 뚜껑). uv = 가운데에서 잰 자리에 k를 곱한 것
func disc(o: Vector3, r: float, turn := Basis(), sides := 14, k := 1.0) -> RefCounted:
	var i0 := v.size()
	dot(o, turn * Vector3.UP, Vector2.ZERO)
	for s in sides + 1:
		var g := TAU * s / sides
		dot(o + turn * Vector3(cos(g) * r, 0, sin(g) * r), turn * Vector3.UP, Vector2(cos(g), sin(g)) * r * k)
	for s in sides:
		idx.append_array([i0, i0 + 1 + s, i0 + 2 + s])
	return self


## 지붕 면의 자리: t = 0 용마루 … 1 처마, s = -1 … 1 처마를 따라. 처마는 귀로 갈수록 들리고 비탈은 오목하다
static func _slope(t: float, bow: float) -> float:
	return pow(1.0 - t, bow)


## 우진각 지붕(네 면): 바닥(처마 높이) 가운데 o, 벽 너비 w × d, 높이 h. 앞은 +z.
## opt: over 처마 내밀기 · ridge 용마루 길이 비율 · top 위가 잘린 네모 Vector2(아래층 지붕) · lift 귀의 들림 · bow 오목함(1 = 곧음)
##      pat · color · tint 편 색 · trim 용마루 색 · eave 처마 두께(0 = 천) · nx, ny 나눔
func hip(o: Vector3, w: float, d: float, h: float, opt := {}) -> RefCounted:
	var over: float = opt.get("over", 1.2)
	var hx := w * 0.5 + over
	var hz := d * 0.5 + over
	var top: Vector2 = opt.get("top", Vector2.ZERO)
	var rx: float = maxf(hx - hz * float(opt.get("hipcut", 0.92)), 0.0) if not opt.has("ridge") else hx * float(opt.ridge)
	var rz := top.y * 0.5
	if top != Vector2.ZERO:
		rx = top.x * 0.5
	var lift: float = opt.get("lift", 0.42)
	var bow: float = opt.get("bow", 1.32)
	var skin: float = opt.get("pat", TILE)
	var base: Color = opt.get("color", ROOF)
	var tint: float = opt.get("tint", 0.0)
	var edge: float = opt.get("eave", 0.22)
	var nx: int = opt.get("nx", 12)
	var ny: int = opt.get("ny", 6)
	var wave: float = opt.get("wave", 0.0)
	var spot := func(t: float, s: float, face: int) -> Vector3:
		var y := h * _slope(t, bow) + lift * pow(absf(s), 3.4) * t * t
		var a := lerpf(rx, hx, t)
		var b := lerpf(rz, hz, t)
		match face:
			0:
				return o + Vector3(s * a, y, b)
			1:
				return o + Vector3(a, y, -s * b)
			2:
				return o + Vector3(-s * a, y, -b)
		return o + Vector3(-a, y, s * b)
	for f in 4:
		var cols: int = nx if f % 2 == 0 else maxi(6, nx * 2 / 3)
		var g := []
		for j in ny + 1:
			var row := []
			for i in cols + 1:
				row.append(spot.call(float(j) / ny, -1.0 + 2.0 * i / cols, f))
			g.append(row)
		ink(base if f % 2 == 0 else base.darkened(0.05), skin, tint, wave)
		sheet(g, "down" if skin != CANVAS else "height")
		# 처마 두께와 밑면
		var e0 := []
		var e1 := []
		var e2 := []
		for i in cols + 1:
			var q: Vector3 = g[ny][i]
			e0.append(q)
			var low := q - Vector3(0, edge, 0)
			e1.append(low)
			e2.append(Vector3(lerpf(o.x, low.x, 0.72), o.y - 0.02 + lift * 0.1, lerpf(o.z, low.z, 0.72)))
		if edge > 0.0:
			ink(base.lightened(0.05) if skin == TILE else base.darkened(0.18), EAVE if skin == TILE else skin, tint)
			sheet([e0, e1], "unit" if skin == TILE else "down")
			ink(opt.get("under", LOG_D), BOARDS)
			sheet([e1, e2], "down")
	# 용마루와 내림마루
	var trim: Color = opt.get("trim", base.darkened(0.20))
	if opt.get("ribs", true):
		var fat: float = opt.get("rib", 0.17)
		ink(trim, opt.get("rib_pat", STONE), opt.get("rib_tint", 0.0))
		for sx in [-1.0, 1.0]:
			for f in [0, 2]:
				var pts := []
				for j in range(0, ny + 1):
					var q: Vector3 = spot.call(float(j) / ny, sx * (1.0 if f == 0 else -1.0), f)
					pts.append(q + Vector3(0, fat * 0.35, 0))
				var tipp: Vector3 = pts[-1] + (pts[-1] - pts[-2]).normalized() * fat * 1.6 + Vector3(0, fat * 1.1, 0)
				pts.append(tipp)
				rope(pts, fat * 0.72, 5)
		if rx > 0.05 and top == Vector2.ZERO:
			var y := o.y + h
			beam(Vector3(o.x - rx - 0.1, y + fat * 0.7, o.z), Vector3(o.x + rx + 0.1, y + fat * 0.7, o.z), fat * 1.6, fat * 2.6)
			for sx in [-1.0, 1.0]:
				rope([Vector3(o.x + sx * (rx - 0.25), y + fat * 1.6, o.z), Vector3(o.x + sx * (rx + 0.12), y + fat * 2.0, o.z), Vector3(o.x + sx * (rx + 0.34), y + fat * 3.2, o.z), Vector3(o.x + sx * (rx + 0.30), y + fat * 4.6, o.z)], fat * 0.72, 5)
	return self


## 처마를 따라 드리운 휘장의 드림(편 색). w · d · opt는 그 지붕(hip)과 같게
func valance(o: Vector3, w: float, d: float, tall: float, opt := {}) -> RefCounted:
	var over: float = opt.get("over", 1.2)
	var lift: float = opt.get("lift", 0.42)
	var hx := w * 0.5 + over
	var hz := d * 0.5 + over
	ink(opt.get("val", TEAM), VALANCE, 1.0, 0.03)
	for f in 4:
		var half := hx if f % 2 == 0 else hz
		var k := maxi(4, int(half * 2.0 / 0.7))
		var r0 := []
		var r1 := []
		for i in k + 1:
			var q := -1.0 + 2.0 * i / k
			var y := lift * pow(absf(q), 3.4)
			var g: Vector3 = [Vector3(q * hx, y, hz), Vector3(hx, y, -q * hz), Vector3(-q * hx, y, -hz), Vector3(-hx, y, q * hz)][f]
			r0.append(o + g)
			r1.append(o + g - Vector3(0, tall, 0))
		sheet([r0, r1], "unit", 0.0, [0.0, 1.0])
	return self


## 술(유소): 처마 끝에 매단 편 색의 실타래
func tassel(o: Vector3, l := 0.7, r := 0.07) -> RefCounted:
	ink(CORD, ROPE)
	rope([o, o - Vector3(0, l * 0.3, 0)], 0.012, 3)
	ink(BRONZE, GILT)
	lathe(o - Vector3(0, l * 0.42, 0), [Vector2(0.01, 0.0), Vector2(r * 0.62, 0.03), Vector2(r * 0.62, 0.07), Vector2(0.01, 0.10)], 5)
	ink(TEAM, CLOTH, 1.0, 0.03)
	return lathe(o - Vector3(0, l, 0), [Vector2(r, 0.0), Vector2(r * 0.8, l * 0.3), Vector2(r * 0.42, l * 0.58)], 6)


## 맞배지붕: 용마루가 x축. opt는 hip과 같다
func gable(o: Vector3, w: float, d: float, h: float, opt := {}) -> RefCounted:
	var over: float = opt.get("over", 0.7)
	var hx := w * 0.5 + float(opt.get("side", 0.5))
	var hz := d * 0.5 + over
	var bow: float = opt.get("bow", 1.18)
	var skin: float = opt.get("pat", TILE)
	var base: Color = opt.get("color", ROOF)
	var edge: float = opt.get("eave", 0.18)
	var ny: int = opt.get("ny", 4)
	var rough: float = opt.get("rough", 0.0)
	for f in 2:
		var sg := 1.0 if f == 0 else -1.0
		var g := []
		for j in ny + 1:
			var t := float(j) / ny
			var row := []
			for i in 7:
				var s := -1.0 + i / 3.0
				var y := h * _slope(t, bow) + 0.10 * pow(absf(s), 3.0) - rough * 0.5 * (1.0 + sin(i * 2.4 + j * 1.9 + f * 3.0))
				row.append(o + Vector3(sg * s * hx, y, sg * hz * t))
			g.append(row)
		ink(base if f == 0 else base.darkened(0.05), skin)
		sheet(g, "down")
		var e0 := []
		var e1 := []
		var e2 := []
		for q in g[ny]:
			e0.append(q)
			e1.append(q - Vector3(0, edge, 0))
			e2.append(Vector3(q.x, o.y - 0.02, o.z + (q.z - o.z) * 0.60))
		ink(base.lightened(0.05) if skin == TILE else base.darkened(0.22), EAVE if skin == TILE else skin)
		sheet([e0, e1], "unit" if skin == TILE else "down")
		ink(LOG_D, BOARDS)
		sheet([e1, e2], "down")
	# 박공: 벽과 널
	var wall: Color = opt.get("wall", LIME)
	for sx in [-1.0, 1.0]:
		var gx := w * 0.5
		ink(wall, opt.get("wall_pat", PLASTER))
		var i := v.size()
		var nm := Vector3(sx, 0, 0)
		dot(o + Vector3(sx * gx, h * 0.93, 0), nm, Vector2(0, o.y + h))
		dot(o + Vector3(sx * gx, 0, -sx * d * 0.5), nm, Vector2(d * 0.5, o.y))
		dot(o + Vector3(sx * gx, 0, sx * d * 0.5), nm, Vector2(-d * 0.5, o.y))
		idx.append_array([i, i + 1, i + 2])
		ink(opt.get("barge", LOG_D), WOOD)
		for f in [-1.0, 1.0]:
			var pts := []
			for j in ny + 1:
				var t := float(j) / ny
				pts.append(o + Vector3(sx * hx, h * _slope(t, bow) + 0.06, f * hz * t))
			for j in ny:
				beam(pts[j], pts[j + 1], 0.09, 0.22)
	if opt.get("ribs", true):
		ink(opt.get("trim", base.darkened(0.20)), opt.get("rib_pat", STONE if skin == TILE else skin))
		if skin == TILE:
			beam(o + Vector3(-hx, h + 0.10, 0), o + Vector3(hx, h + 0.10, 0), 0.26, 0.34)
		else:
			rope([o + Vector3(-hx - 0.05, h + 0.02, 0), o + Vector3(-hx * 0.4, h - 0.02, 0), o + Vector3(hx * 0.4, h, 0), o + Vector3(hx + 0.05, h + 0.02, 0)], 0.20, 6)
	return self


## 통자루 더미의 한 자루(눕힌 곡식 자루)
func sack(o: Vector3, yaw: float, s := 1.0) -> RefCounted:
	var t := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, PI * 0.5)
	var pr := []
	for q in [Vector2(0.03, -0.46), Vector2(0.13, -0.42), Vector2(0.215, -0.27), Vector2(0.235, 0.0), Vector2(0.215, 0.27), Vector2(0.12, 0.42), Vector2(0.05, 0.47), Vector2(0.085, 0.54)]:
		pr.append(q * s)
	return lathe(o + Vector3(0, 0.17 * s, 0), pr, 8, t.scaled(Vector3(1, 0.78, 1)))


func jar(o: Vector3, s := 1.0, color := CLAY) -> RefCounted:
	ink(color, SACK)
	var pr := []
	for q in [Vector2(0.17, 0.0), Vector2(0.27, 0.16), Vector2(0.33, 0.40), Vector2(0.29, 0.62), Vector2(0.16, 0.76), Vector2(0.15, 0.84), Vector2(0.21, 0.90)]:
		pr.append(q * s)
	lathe(o, pr, 9)
	ink(BLACK, DARK)
	return disc(o + Vector3(0, 0.86 * s, 0), 0.17 * s, Basis(), 9)


func mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	if v.is_empty():
		return m
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = u
	a[Mesh.ARRAY_TEX_UV2] = p
	a[Mesh.ARRAY_INDEX] = idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## 하나만 세운다(편 색 = team)
func place(to: Node, team := Color.WHITE) -> MultiMeshInstance3D:
	return many(to, mesh(), [Transform3D.IDENTITY], team)


## 따로 움직이거나 불타는 것 하나(편 색은 재질의 것: 붉은빛)
static func alone(to: Node, m: Mesh, at := Transform3D.IDENTITY, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat if mat != null else material()
	mi.transform = at
	to.add_child(mi)
	return mi


## 같은 것을 여러 곳에. 편 색은 하나 또는 자리마다(Array). 그림자를 드리운다
static func many(to: Node, m: Mesh, list: Array, team: Variant = Color.WHITE, seed_v := 1) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = m
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
		var t: Color = team[i] if team is Array else team
		mm.set_instance_custom_data(i, Color(t.r, t.g, t.b, 0.02 + 0.98 * fposmod(i * 0.61803 + seed_v * 0.379, 1.0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = material()
	to.add_child(mi)
	return mi
