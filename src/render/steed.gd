extends RefCounted
## 말의 차림: 모델(Quaternius, CC0)의 몸에 갈기 · 꼬리 · 굴레 · 안장 · 가슴걸이를 지어 붙인다(mannequin.gd의 _add_horse가 부름).
## 자리는 서 있는 말(미터, +Z 앞). 끈과 천은 몸으로 선을 쏘아 살갗에 닿은 자리에 놓고, 그 자리의 뼈 무게를 받아 함께 움직인다.
## 본 모습: 진시황릉 기병용의 말 — 굴레, 등자가 없는 납작한 안장, 가슴걸이와 밀치끈, 짧게 깎은 갈기와 묶은 꼬리(history.md 28절).

const Garb = preload("res://src/render/garb.gd")
const STRAP := Color(0.27, 0.125, 0.085)
const MANE := Color(0.085, 0.070, 0.062)
const BRONZE := Color(0.62, 0.47, 0.25)


## 말의 뼈에 묶는 붓: garb.gd가 사람 모델 대신 이것으로 정점을 넣는다. bw = [[묶음 번호, 무게], …]
class Brush:
	var inv := Transform3D()

	func _vert(out: Dictionary, p: Vector3, n: Vector3, col: Color, tint: float, pat: float, bw: Array) -> int:
		out["v"].append(inv * p)
		out["n"].append((inv.basis * n).normalized())
		out["c"].append(Color(col.r, col.g, col.b, tint))
		out["p"].append(pat)
		var tot := 0.0001
		for e in bw:
			tot += float(e[1])
		for q in 4:
			out["b"].append(int(bw[q][0]) if q < bw.size() else 0)
			out["w"].append(float(bw[q][1]) / tot if q < bw.size() else 0.0)
		return (out["v"] as Array).size() - 1

	func _box(out: Dictionary, c: Vector3, s: Vector3, b: Basis, col: Color, tint: float, pat: float, bw: Array) -> void:
		for ax in 3:
			for sg in [1.0, -1.0]:
				var n := Vector3.ZERO
				n[ax] = sg
				var u := Vector3.ZERO
				u[(ax + 1) % 3] = 1.0
				var v := n.cross(u)
				var base: int = (out["v"] as Array).size()
				for e in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
					_vert(out, c + b * ((n + u * e[0] + v * e[1]) * s * 0.5), b * n, col, tint, pat, bw)
				out["i"].append_array([base, base + 2, base + 1, base, base + 3, base + 2])


var o: Dictionary
var g                       # garb.gd
var brush := Brush.new()
var hide := TriangleMesh.new()
var face_w: Array = []      # 삼각형마다 꼭짓점 셋의 [자리, 무게들]
var bones := {}             # 뼈 이름 → 묶음 번호


## tris = [[자리, [[묶음, 무게]…]] × 3 …] (서 있는 말의 겉면), q = 0 멀리 · 1 가까이 · 2 코앞
func _init(out: Dictionary, world: Transform3D, tris: Array, bind: Dictionary, q: int) -> void:
	o = out
	brush.inv = world.affine_inverse()
	bones = bind
	face_w = tris
	var faces := PackedVector3Array()
	for t in tris:
		faces.append(t[0])
	hide.create_from_faces(faces)
	g = Garb.new(brush, o, {}, q)


## 밖(a)에서 안(b)으로 쏜 선이 살갗에 닿은 자리: [자리, 바깥 방향, 무게들]
func skin(a: Vector3, b: Vector3) -> Array:
	var r := hide.intersect_segment(a, b)
	if r.is_empty():
		return [b, (a - b).normalized(), [[bones["Torso"], 1.0]]]
	var f: int = r["face_index"]
	var p: Vector3 = r["position"]
	var n: Vector3 = r["normal"]
	if n.dot(a - b) < 0.0:
		n = -n
	var c := Geometry3D.get_triangle_barycentric_coords(p, face_w[f * 3][0], face_w[f * 3 + 1][0], face_w[f * 3 + 2][0])
	var sum := {}
	for k in 3:
		for e in face_w[f * 3 + k][1]:
			sum[e[0]] = float(sum.get(e[0], 0.0)) + maxf(0.0, c[k]) * float(e[1])
	return [p, n, _top4(sum)]


static func _top4(sum: Dictionary) -> Array:
	var l := []
	for k in sum:
		l.append([k, sum[k]])
	l.sort_custom(func(x, y): return x[1] > y[1])
	return l.slice(0, 4)


static func _mix(a: Array, b: Array, t: float) -> Array:
	var sum := {}
	for e in a:
		sum[e[0]] = float(sum.get(e[0], 0.0)) + float(e[1]) * (1.0 - t)
	for e in b:
		sum[e[0]] = float(sum.get(e[0], 0.0)) + float(e[1]) * t
	return _top4(sum)


## 가죽끈: path = [자리, 바깥, 무게들]의 줄. 징이 박힌다
func strap(path: Array, wide := 0.040, lift := 0.007, col := STRAP, pat := Garb.P_STRAP, tint := 0.0) -> void:
	var rings := []
	for i in path.size():
		var d: Vector3 = (path[mini(i + 1, path.size() - 1)][0] as Vector3) - (path[maxi(i - 1, 0)][0] as Vector3)
		var n: Vector3 = path[i][1]
		var s := n.cross(d).normalized()
		n = d.cross(s).normalized()
		if n.dot(path[i][1]) < 0.0:
			n = -n
		rings.append([(path[i][0] as Vector3) + n * lift, s * wide * 0.5, n * 0.009, n * -0.010, 1.0])
	var wf := func(_p, _a, r): return path[r][2]
	g.loft(rings, 4 if g.q < 2 else 6, {"col": col, "tint": tint, "pat": pat, "w": wf, "us": 1.0})


## 천: 줄 · 칸으로 놓인 자리의 판. rows[r][c] = [자리, 바깥, 무게들], uv = (칸 -1~1, 줄 0~1)
func sheet(rows: Array, col: Color, tint: float, pat: float, lift: Callable) -> void:
	var nr := rows.size()
	var nc: int = (rows[0] as Array).size()
	var start: int = (o["v"] as Array).size()
	var pts := PackedVector3Array()
	for r in nr:
		for c in nc:
			var e: Array = rows[r][c]
			pts.append((e[0] as Vector3) + (e[1] as Vector3) * float(lift.call(r, c)))
	var nrm := PackedVector3Array()
	for r in nr:
		for c in nc:
			var du := pts[r * nc + mini(c + 1, nc - 1)] - pts[r * nc + maxi(c - 1, 0)]
			var dv := pts[mini(r + 1, nr - 1) * nc + c] - pts[maxi(r - 1, 0) * nc + c]
			var n := du.cross(dv).normalized()
			if n.dot(rows[r][c][1]) < 0.0:
				n = -n
			nrm.append(n)
			var i := brush._vert(o, pts[r * nc + c], n, col, tint, pat, rows[r][c][2])
			o["uv"][i] = Vector2(float(c) / float(nc - 1) * 2.0 - 1.0, float(r) / float(nr - 1))
	for r in nr - 1:
		for c in nc - 1:
			var a0 := r * nc + c
			g._tri(pts, nrm, start, a0, a0 + 1, a0 + nc)
			g._tri(pts, nrm, start, a0 + 1, a0 + nc + 1, a0 + nc)


## 몸통을 두른 자리(각도 0 = 등마루)
func _barrel(z: float, a: float, y := 1.19) -> Array:
	var d := Vector3(sin(a), cos(a), 0)
	var c := Vector3(0, y, z)
	return skin(c + d * 0.9, c)


func dress(ours: Color) -> void:
	_saddle(ours)
	_tail(ours)
	if g.q == 0:
		return
	_harness(ours)
	_bridle(ours)
	_mane()


## 안장 천(언치)과 납작한 가죽 안장
func _saddle(ours: Color) -> void:
	var zs := [-0.42, -0.10, 0.31] if g.q == 0 else [-0.430, -0.415, -0.20, 0.06, 0.300, 0.315]
	var aa := [-1.42, -0.7, 0.0, 0.7, 1.42] if g.q == 0 else [-1.45, -1.08, -0.72, -0.36, 0.0, 0.36, 0.72, 1.08, 1.45]
	var rows := []
	for z in zs:
		var row := []
		for a in aa:
			row.append(_barrel(z, a))
		# 가장 넓은 데서 곧게 늘어진다
		var l: Array = row[0]
		var r: Array = row[row.size() - 1]
		for k in (1 if g.q == 0 else 2):
			var dy := -0.20 if g.q == 0 else -0.095 * (k + 1)
			row.push_front([(l[0] as Vector3) + Vector3(-0.012 * (k + 1), dy, 0), Vector3(-1, 0, 0), l[2]])
			row.append([(r[0] as Vector3) + Vector3(0.012 * (k + 1), dy, 0), Vector3(1, 0, 0), r[2]])
		rows.append(row)
	var nr := rows.size()
	var q: int = g.q
	sheet(rows, ours, 1.0, Garb.P_SADDLE, func(r, _c): return 0.022 if q == 0 or (r > 0 and r < nr - 1) else 0.004)
	if g.q == 0:
		return
	var pad := []
	for z in [-0.285, -0.265, -0.20, -0.05, 0.10, 0.175, 0.190]:
		var row := []
		for a in [-0.98, -0.94, -0.55, 0.0, 0.55, 0.94, 0.98]:
			row.append(_barrel(z, a))
		pad.append(row)
	var hi := [0.020, 0.088, 0.066, 0.050, 0.060, 0.086, 0.020]
	sheet(pad, Color(0.30, 0.175, 0.11), 0.0, Garb.P_LEATHER, func(r, c): return hi[r] if c > 0 and c < 6 else 0.020)


## 뱃대끈 · 가슴걸이 · 밀치끈
func _harness(ours: Color) -> void:
	var path := []
	for i in 9:
		path.append(_barrel(0.09, lerpf(1.75, TAU - 1.75, i / 8.0)))
	strap(path, 0.050)
	# 가슴걸이: 언치 앞에서 가슴을 돌아 반대쪽 언치 앞까지
	var breast := func(b: float) -> Array:
		var y := lerpf(1.185, 1.330, clampf(absf(b) / 1.75, 0.0, 1.0))
		var c := Vector3(0, y, 0.45)
		var d := Vector3(sin(b), 0, cos(b))
		return skin(c + d * 0.9, c)
	path = []
	for i in 13:
		path.append(breast.call(lerpf(-1.98, 1.98, i / 12.0)))
	strap(path, 0.046)
	for b in [-1.25, -0.62, 0.0, 0.62, 1.25]:
		_tassel(breast.call(b), ours, 0.13)
	# 밀치끈: 언치 뒤에서 엉덩이를 돌아 꼬리 밑으로
	var rump := func(b: float) -> Array:
		var y := lerpf(1.315, 1.355, clampf(absf(b) / 1.75, 0.0, 1.0))
		var c := Vector3(0, y, -0.52)
		var d := Vector3(sin(b), 0, -cos(b))
		return skin(c + d * 0.9, c)
	path = []
	for i in 13:
		path.append(rump.call(lerpf(-1.80, 1.80, i / 12.0)))
	strap(path, 0.040)
	for b in [-1.25, 1.25]:
		_tassel(rump.call(b), ours, 0.12)
	path = []
	for z in [-0.42, -0.55, -0.68, -0.80]:
		path.append(skin(Vector3(0, 2.2, z), Vector3(0, 1.1, z)))
	strap(path, 0.036)


## 붉은 술
func _tassel(at: Array, col: Color, ln: float) -> void:
	var n: Vector3 = at[1]
	var out_ := Vector3(n.x, 0, n.z).normalized()
	var p: Vector3 = (at[0] as Vector3) + out_ * 0.022
	var wf := func(_p, _a, _r): return at[2]
	g.loft([Garb.hoop(p.y + 0.012, p.z, 0.005, 0.005, 0.005, 0.9, p.x), Garb.hoop(p.y, p.z, 0.017, 0.017, 0.017, 0.9, p.x), Garb.hoop(p.y - ln * 0.30, p.z, 0.019, 0.019, 0.019, 1.0, p.x), Garb.hoop(p.y - ln, p.z, 0.026, 0.026, 0.026, 0.85, p.x), Garb.hoop(p.y - ln * 1.02, p.z, 0.004, 0.004, 0.004, 0.6, p.x)],
		5 if g.q < 2 else 9, {"col": col, "tint": 1.0, "pat": Garb.P_HAIRS, "w": wf, "us": 0.14})


## 굴레 · 고삐와 청동 꾸미개
func _bridle(ours: Color) -> void:
	var top := Vector3(0, 1.98, 1.17)
	var end := Vector3(0, 1.62, 1.50)
	var ax := (end - top).normalized()
	var up := Vector3.RIGHT.cross(ax).normalized()
	if up.z < 0.0:
		up = -up
	var around := func(t: float, a: float) -> Array:
		var c := top.lerp(end, t)
		var d := Vector3.RIGHT * sin(a) + up * cos(a)
		return skin(c + d * 0.45, c)
	for t in [0.70, 0.18]:
		var path := []
		for i in 11:
			path.append(around.call(t, lerpf(-PI, PI, i / 10.0)))
		strap(path, 0.030, 0.006)
	for sx in [-1.0, 1.0]:
		var path := []
		for t in [0.70, 0.52, 0.35, 0.18]:
			path.append(around.call(t, sx * 1.45))
		# 귀 뒤로 넘어가는 끈
		var poll := Vector3(0, 1.93, 1.05)
		for a in [1.05, 0.55, 0.0]:
			var d := Vector3(sin(a) * sx, cos(a), -0.25).normalized()
			path.append(skin(poll + d * 0.5, poll))
		strap(path, 0.028, 0.006)
		for t in [0.70, 0.18]:
			var e: Array = around.call(t, sx * 1.45)
			g.box((e[0] as Vector3) + (e[1] as Vector3) * 0.016, Vector3(0.018, 0.040, 0.040), Basis(Vector3.RIGHT, PI / 4.0), BRONZE, Garb.P_BARE, e[2])
		# 고삐: 재갈에서 목 옆을 지나 안장 앞까지 느슨하게
		var a0: Array = around.call(0.80, sx * 1.70)
		var n1 := skin(Vector3(sx * 0.9, 1.62, 0.80), Vector3(0, 1.62, 0.80))
		var n2 := skin(Vector3(sx * 0.9, 1.60, 0.52), Vector3(0, 1.60, 0.52))
		var n3 := skin(Vector3(sx * 0.10, 2.2, 0.36), Vector3(sx * 0.04, 1.2, 0.36))
		var side := Vector3(sx, 0, 0)
		var reins := [[(a0[0] as Vector3) + side * 0.012, side, a0[2]], [Vector3(sx * 0.165, 1.575, 1.22), side, _mix(a0[2], n1[2], 0.45)], [(n1[0] as Vector3) + side * 0.03, side, n1[2]], [(n2[0] as Vector3) + side * 0.02, side, n2[2]], [(n3[0] as Vector3) + Vector3(0, 0.03, 0), Vector3(sx, 1, 0).normalized(), n3[2]]]
		strap(reins, 0.020, 0.004, STRAP.darkened(0.25), Garb.P_LEATHER)
	# 이마의 꾸미개(當盧)와 술
	var brow: Array = around.call(0.24, 0.0)
	var wb := func(_p, _a, _r): return brow[2]
	var bp: Vector3 = brow[0]
	var bn: Vector3 = brow[1]
	g.loft([[bp - ax * 0.055, Vector3(0.002, 0, 0), bn * 0.012, bn * 0.002, 1.0], [bp - ax * 0.020, Vector3(0.030, 0, 0), bn * 0.020, bn * 0.002, 1.05], [bp + ax * 0.075, Vector3(0.004, 0, 0), bn * 0.012, bn * 0.002, 1.0]], 6, {"col": BRONZE, "pat": Garb.P_BARE, "w": wb})
	_tassel(around.call(0.70, 1.45), ours, 0.09)
	_tassel(around.call(0.70, -1.45), ours, 0.09)


## 짧게 깎아 세운 갈기와 이마 갈기
func _mane() -> void:
	var a := Vector3(0, 1.62, 0.44)
	var b := Vector3(0, 2.03, 1.08)
	var up := Vector3(0, b.z - a.z, a.y - b.y).normalized()
	var n := 9 if g.q < 2 else 17
	var rings := []
	var ws := []
	for i in n + 1:
		var t := float(i) / float(n)
		var p := a.lerp(b, t)
		var e := skin(p + up * 0.5, p - up * 0.1)
		var hi := (0.072 + 0.030 * sin(t * PI)) * (1.0 if i % 2 == 0 else 0.80) * smoothstep(-0.12, 0.14, t)
		rings.append([(e[0] as Vector3) - up * 0.02, Vector3(0.030, 0, 0), up * (hi + 0.02), up * -0.02, 1.0])
		ws.append(e[2])
	g.loft(rings, 6, {"col": MANE, "pat": Garb.P_HAIRS, "w": func(_p, _a, r): return ws[r], "us": 0.14, "n": 1.5})
	var top := skin(Vector3(0, 2.6, 1.13), Vector3(0, 1.8, 1.13))
	var tw := func(_p, _a, _r): return top[2]
	var tp: Vector3 = top[0]
	g.loft([[tp + Vector3(0, 0.030, -0.010), Vector3(0.020, 0, 0), Vector3(0, 0.014, 0.010), Vector3(0, -0.014, -0.010), 1.0], [tp + Vector3(0, 0.030, 0.060), Vector3(0.038, 0, 0), Vector3(0, 0.020, 0.012), Vector3(0, -0.016, -0.010), 1.0],
		[tp + Vector3(0, -0.045, 0.135), Vector3(0.032, 0, 0), Vector3(0, 0.012, 0.016), Vector3(0, -0.012, -0.010), 1.0], [tp + Vector3(0, -0.125, 0.170), Vector3(0.003, 0, 0), Vector3(0, 0.002, 0.003), Vector3(0, -0.002, -0.003), 1.0]], 6, {"col": MANE, "pat": Garb.P_HAIRS, "w": tw, "us": 0.14})


## 꼬리: 가운데를 편 색 끈으로 묶어 늘어뜨린다
func _tail(ours: Color) -> void:
	var pts := [[1.515, -0.900, 0.050, 0.044], [1.468, -0.990, 0.054, 0.046], [1.345, -1.075, 0.064, 0.052], [1.180, -1.115, 0.062, 0.050], [1.080, -1.120, 0.038, 0.034], [1.035, -1.120, 0.040, 0.036], [0.930, -1.115, 0.066, 0.052], [0.760, -1.095, 0.062, 0.050], [0.620, -1.065, 0.034, 0.028], [0.545, -1.050, 0.002, 0.002]]
	var rings := []
	for i in pts.size():
		var e: Array = pts[i]
		var d := Vector3(0, float(pts[mini(i + 1, 9)][0]) - float(pts[maxi(i - 1, 0)][0]), float(pts[mini(i + 1, 9)][1]) - float(pts[maxi(i - 1, 0)][1])).normalized()
		var back := d.cross(Vector3.RIGHT).normalized()
		rings.append([Vector3(0, e[0], e[1]), Vector3(e[2], 0, 0), back * float(e[3]), back * -float(e[3]), 1.0])
	var wf := func(p: Vector3, _a, _r):
		var t := clampf((1.50 - p.y) / 0.30, 0.0, 2.999)
		var k := int(t)
		return [[bones["Tail%d" % (k + 1)], 1.0 - (t - k)], [bones["Tail%d" % (k + 2)], t - k]]
	if g.q == 0:
		rings = [rings[0], rings[2], rings[4], rings[7], rings[9]]
	elif g.q == 2:
		rings = Garb.fine(rings)
	g.loft(rings, g.n3(4, 8, 14), {"col": MANE, "pat": Garb.P_HAIRS, "w": wf, "us": 0.34})
	if g.q > 0:
		var tie := [Garb.hoop(1.088, -1.120, 0.036, 0.032, 0.032, 0.8), Garb.hoop(1.080, -1.120, 0.046, 0.041, 0.041), Garb.hoop(1.036, -1.120, 0.047, 0.042, 0.042), Garb.hoop(1.028, -1.120, 0.036, 0.032, 0.032, 0.7)]
		g.loft(tie, g.n3(4, 8, 14), {"col": ours, "tint": 1.0, "pat": Garb.P_CLOTH, "w": wf, "us": 0.2})
