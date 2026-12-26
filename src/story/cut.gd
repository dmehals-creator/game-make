extends RefCounted
## 그림자극 소품을 오려 내는 가위: 납작한 도형(획·원·다각형)을 모아 한 장의 면으로 만든다. 단위는 m, 앞(+Z)을 본다.

var _st := SurfaceTool.new()
var _rng := RandomNumberGenerator.new()


func _init(sd: int = 1) -> void:
	_rng.seed = sd
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


func rnd(a: float, b: float) -> float:
	return _rng.randf_range(a, b)


func tri(a: Vector2, b: Vector2, c: Vector2, z: float = 0.0) -> void:
	for p in [a, b, c]:
		_st.set_normal(Vector3(0, 0, 1))
		_st.add_vertex(Vector3(p.x, p.y, z))


func quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, z: float = 0.0) -> void:
	tri(a, b, c, z)
	tri(a, c, d, z)


func rect(x: float, y: float, w: float, h: float, z: float = 0.0) -> void:
	quad(Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h), z)


func disc(c: Vector2, rx: float, ry: float, z: float = 0.0, rot: float = 0.0, seg: int = 22) -> void:
	var last := c + Vector2(rx, 0).rotated(rot)
	for i in range(1, seg + 1):
		var a := TAU * i / seg
		var p := c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot)
		tri(c, last, p, z)
		last = p


## 붓 한 획: 점들을 부드럽게 잇고 굵기를 w0 → w1로
func stroke(pts: Array, w0: float, w1: float, z: float = 0.0, fine: int = 5) -> void:
	var line: Array[Vector2] = []
	for i in pts.size() - 1:
		var p0: Vector2 = pts[maxi(0, i - 1)]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[i + 1]
		var p3: Vector2 = pts[mini(pts.size() - 1, i + 2)]
		for k in fine:
			line.append(p1.cubic_interpolate(p2, p0, p3, float(k) / fine))
	line.append(pts[pts.size() - 1])
	var n := line.size()
	var la := Vector2.ZERO
	var lb := Vector2.ZERO
	for i in n:
		var dir: Vector2 = (line[mini(n - 1, i + 1)] - line[maxi(0, i - 1)]).normalized()
		var side := Vector2(-dir.y, dir.x) * lerpf(w0, w1, float(i) / maxf(1.0, n - 1)) * 0.5
		var a: Vector2 = line[i] + side
		var b: Vector2 = line[i] - side
		if i > 0:
			quad(la, a, b, lb, z)
		la = a
		lb = b
	disc(line[0], w0 * 0.5, w0 * 0.5, z, 0.0, 10)
	disc(line[n - 1], w1 * 0.5, w1 * 0.5, z, 0.0, 10)


func ring(c: Vector2, r: float, w: float, z: float = 0.0, seg: int = 36) -> void:
	for i in seg:
		var a := Vector2.RIGHT.rotated(TAU * i / seg)
		var b := Vector2.RIGHT.rotated(TAU * (i + 1) / seg)
		quad(c + a * (r - w), c + a * r, c + b * r, c + b * (r - w), z)


func poly(pts: PackedVector2Array, z: float = 0.0) -> void:
	var idx := Geometry2D.triangulate_polygon(pts)
	for i in range(0, idx.size(), 3):
		tri(pts[idx[i]], pts[idx[i + 1]], pts[idx[i + 2]], z)


## 울퉁불퉁한 땅과 풀잎. x0~x1, 높이 y0에서 y1로 기울고 아래로 6m 채운다
func ground(x0: float, x1: float, y0: float, y1: float, amp: float, grass: float = 1.0) -> void:
	var nz := FastNoiseLite.new()
	nz.seed = _rng.randi() % 9999
	nz.frequency = 0.55
	var n := int((x1 - x0) / 0.16)
	var last := Vector2.ZERO
	for i in n + 1:
		var t := float(i) / n
		var p := Vector2(lerpf(x0, x1, t), lerpf(y0, y1, t) + nz.get_noise_1d(lerpf(x0, x1, t)) * amp)
		if i > 0:
			quad(Vector2(last.x, -6), Vector2(p.x, -6), p, last)
		last = p
		if _rng.randf() < 0.75 * grass:
			for k in 2:
				var h := rnd(0.05, 0.2)
				var lean := rnd(-0.09, 0.09)
				var bx := p.x + rnd(-0.08, 0.08)
				tri(Vector2(bx - 0.011, p.y - 0.03), Vector2(bx + 0.011, p.y - 0.03), Vector2(bx + lean, p.y + h))


## 갈대 한 무더기
func reeds(c: Vector2, w: float, n: int, hmin: float, hmax: float, lean: float = 0.25) -> void:
	for i in n:
		var b := c + Vector2(rnd(-w, w), 0)
		var h := rnd(hmin, hmax)
		var l := lean * h * rnd(0.6, 1.3)
		var tip := b + Vector2(l, h)
		stroke([b, b + Vector2(l * 0.28, h * 0.55), tip], 0.026, 0.009, 0.0, 4)
		if _rng.randf() < 0.62:
			disc(tip + Vector2(0.05, 0.02), 0.16, 0.035, 0.0, -0.5 + rnd(-0.2, 0.2), 10)
		if _rng.randf() < 0.8:
			var m := b + Vector2(l * 0.25, h * rnd(0.3, 0.6))
			tri(m, m + Vector2(0.012, 0.03), m + Vector2(rnd(0.2, 0.5) * signf(rnd(-1, 1)), rnd(0.05, 0.28)))


func willow(c: Vector2, h: float, dir: float = 1.0) -> void:
	var top := c + Vector2(0.55 * dir, h)
	stroke([c, c + Vector2(-0.12 * dir, h * 0.35), c + Vector2(0.16 * dir, h * 0.7), top], 0.46, 0.15)
	for i in 9:
		var a := c + Vector2(lerpf(-0.05, 0.5, i / 8.0) * dir, lerpf(h * 0.66, h, i / 8.0))
		var side := 1.0 if i % 3 != 0 else -0.8
		var e := a + Vector2(rnd(0.7, 1.9) * dir * side, rnd(0.25, 0.7))
		stroke([a, a.lerp(e, 0.5) + Vector2(0, 0.18), e], 0.1, 0.03, 0.0, 4)
		for k in 9:
			var s := a.lerp(e, rnd(0.2, 1.05)) + Vector2(0, 0.08)
			var ln := rnd(0.7, 1.9)
			var sw := rnd(0.02, 0.22) * dir
			stroke([s, s + Vector2(sw * 0.7, -ln * 0.5), s + Vector2(sw, -ln)], 0.017, 0.006, 0.0, 3)
			for q in int(ln * 8.0):
				var m := s + Vector2(sw * 0.8 * q / (ln * 8.0), -ln * q / (ln * 8.0))
				tri(m, m + Vector2(0.012, 0.022), m + Vector2(rnd(-0.07, 0.07), -0.10))


## 왼쪽(-X)을 보는 말
func horse(c: Vector2, step: float = 0.0) -> void:
	disc(c + Vector2(0.02, 1.16), 0.74, 0.33)
	disc(c + Vector2(-0.55, 1.2), 0.32, 0.36)
	disc(c + Vector2(0.55, 1.2), 0.36, 0.37)
	stroke([c + Vector2(-0.62, 1.22), c + Vector2(-0.95, 1.66), c + Vector2(-1.1, 2.0)], 0.5, 0.24)
	stroke([c + Vector2(-1.08, 2.02), c + Vector2(-1.3, 1.88), c + Vector2(-1.52, 1.64)], 0.26, 0.14)
	tri(c + Vector2(-1.06, 2.08), c + Vector2(-0.96, 2.08), c + Vector2(-1.03, 2.27))
	for i in 7:
		var m := c + Vector2(lerpf(-1.0, -0.55, i / 6.0), lerpf(2.06, 1.5, i / 6.0))
		tri(m + Vector2(-0.05, 0.03), m + Vector2(0.02, -0.08), m + Vector2(0.2, 0.0))
	for lg in [[-0.68, -0.14 + step], [-0.48, 0.1 - step], [0.52, 0.12 + step], [0.76, -0.08 - step]]:
		var x: float = lg[0]
		var f: float = lg[1]
		stroke([c + Vector2(x, 1.05), c + Vector2(x + f * 0.4 + 0.03, 0.56), c + Vector2(x + f, 0.05)], 0.2, 0.08)
		rect(c.x + x + f - 0.07, c.y, 0.13, 0.08)
	stroke([c + Vector2(0.86, 1.36), c + Vector2(1.08, 1.12), c + Vector2(1.1, 0.62)], 0.13, 0.04)


## 일산을 세운 수레(말은 왼쪽에)
func chariot(c: Vector2) -> void:
	wheel(c + Vector2(0, 0.62), 0.62)
	poly(PackedVector2Array([c + Vector2(-0.72, 0.72), c + Vector2(0.62, 0.72), c + Vector2(0.7, 1.28), c + Vector2(0.58, 1.3), c + Vector2(0.5, 0.95),
		c + Vector2(-0.6, 0.95), c + Vector2(-0.66, 1.42), c + Vector2(-0.8, 1.42)]))
	stroke([c + Vector2(-0.6, 0.78), c + Vector2(-1.5, 0.86), c + Vector2(-2.5, 1.2)], 0.09, 0.06)
	stroke([c + Vector2(0.42, 0.9), c + Vector2(0.4, 3.0)], 0.045, 0.045, 0.0, 1)
	poly(PackedVector2Array([c + Vector2(-0.85, 2.72), c + Vector2(-0.45, 2.98), c + Vector2(0.4, 3.12), c + Vector2(1.2, 2.98), c + Vector2(1.6, 2.72), c + Vector2(0.4, 2.86)]))


## 살 열둘의 바퀴. c는 굴대
func wheel(c: Vector2, r: float) -> void:
	ring(c, r, r * 0.12)
	for i in 12:
		var a := Vector2.RIGHT.rotated(TAU * i / 12.0)
		stroke([c, c + a * r * 0.935], 0.03, 0.03, 0.0, 1)
	disc(c, 0.1, 0.1)


## 바퀴를 뺀 긴 수레(난간만 있고 일산이 없다). c는 바퀴가 땅에 닿는 자리, 끌채는 왼쪽
func wagon(c: Vector2) -> void:
	rect(c.x - 1.15, c.y + 0.72, 2.25, 0.10)
	stroke([c + Vector2(-1.1, 0.78), c + Vector2(-1.8, 0.84), c + Vector2(-2.7, 1.18)], 0.09, 0.06)
	for x in [-1.12, -0.72, -0.3, 0.16, 0.6]:
		rect(c.x + x, c.y + 0.8, 0.045, 0.42)
	rect(c.x - 1.14, c.y + 1.18, 1.82, 0.055)
	stroke([c + Vector2(-1.12, 1.2), c + Vector2(-1.26, 1.44)], 0.06, 0.04, 0.0, 1)


## 왼쪽으로 내닫는 말. f = 네 박자(0 활짝 뻗음 · 1 앞발 디딤 · 2 모음 · 3 뒷발로 참)
func gallop(c: Vector2, f: int) -> void:
	var up: float = [0.10, 0.0, 0.06, -0.02][f]
	var b := c + Vector2(0, up)
	disc(b + Vector2(0.02, 1.15), 0.80, 0.30)
	disc(b + Vector2(-0.58, 1.19), 0.33, 0.33)
	disc(b + Vector2(0.58, 1.19), 0.36, 0.35)
	stroke([b + Vector2(-0.68, 1.22), b + Vector2(-1.10, 1.52), b + Vector2(-1.38, 1.76)], 0.48, 0.24)
	stroke([b + Vector2(-1.32, 1.80), b + Vector2(-1.58, 1.62), b + Vector2(-1.82, 1.42)], 0.25, 0.13)
	tri(b + Vector2(-1.32, 1.84), b + Vector2(-1.22, 1.84), b + Vector2(-1.24, 2.03))
	for i in 8:
		var m := b + Vector2(lerpf(-1.26, -0.6, i / 7.0), lerpf(1.88, 1.46, i / 7.0))
		tri(m + Vector2(-0.06, 0.02), m + Vector2(0.02, -0.08), m + Vector2(0.34, 0.10 - 0.05 * (i % 2)))
	stroke([b + Vector2(0.90, 1.34), b + Vector2(1.26, 1.40), b + Vector2(1.72, 1.22 + 0.06 * (f % 2))], 0.15, 0.03)
	# 다리: 넙다리 → 무릎 → 발
	var legs: Array = [
		[[-0.66, -0.52, -0.22, -1.08, -0.34], [-0.52, -0.36, -0.30, -0.86, -0.56], [0.62, 0.40, -0.26, 0.98, -0.44], [0.78, 0.44, -0.20, 1.12, -0.30]],
		[[-0.66, -0.30, -0.42, -0.42, -1.08], [-0.52, 0.02, -0.46, 0.18, -0.86], [0.62, 0.06, -0.46, 0.46, -0.72], [0.78, 0.20, -0.40, 0.66, -0.56]],
		[[-0.66, -0.20, -0.44, 0.20, -0.66], [-0.52, -0.06, -0.48, 0.36, -0.74], [0.62, -0.30, -0.40, -0.52, -0.86], [0.78, -0.22, -0.44, -0.34, -0.96]],
		[[-0.66, -0.44, -0.26, -0.30, -0.70], [-0.52, -0.36, -0.36, -0.14, -0.78], [0.62, -0.12, -0.48, -0.02, -1.06], [0.78, 0.0, -0.48, 0.24, -1.04]],
	][f]
	for q in legs:
		var h := b + Vector2(q[0], 1.12)
		stroke([h, h + Vector2(q[1], q[2]), h + Vector2(q[3], q[4])], 0.21, 0.075, 0.0, 4)
		disc(h + Vector2(q[3], q[4]), 0.07, 0.055)


## 말 위에 엎드린 병사(왼쪽으로 달림). spear가 참이면 창, 아니면 깃발
func rider(c: Vector2, spear: bool = true) -> void:
	stroke([c + Vector2(0.16, 1.44), c + Vector2(0.02, 1.80), c + Vector2(-0.16, 2.06)], 0.36, 0.26)
	disc(c + Vector2(-0.26, 2.27), 0.125, 0.145)
	tri(c + Vector2(-0.20, 2.34), c + Vector2(-0.10, 2.42), c + Vector2(0.14, 2.30))
	stroke([c + Vector2(0.12, 1.50), c + Vector2(-0.22, 1.28), c + Vector2(-0.10, 0.92)], 0.20, 0.11)
	stroke([c + Vector2(-0.10, 1.96), c + Vector2(-0.42, 1.84), c + Vector2(-0.66, 1.80)], 0.12, 0.08)
	if spear:
		stroke([c + Vector2(0.70, 1.62), c + Vector2(-1.95, 1.98)], 0.045, 0.035, 0.0, 1)
		tri(c + Vector2(-1.90, 1.92), c + Vector2(-1.90, 2.04), c + Vector2(-2.28, 2.02))
	else:
		stroke([c + Vector2(-0.52, 1.30), c + Vector2(-0.44, 3.30)], 0.05, 0.04, 0.0, 1)
		poly(PackedVector2Array([c + Vector2(-0.44, 3.26), c + Vector2(0.10, 3.34), c + Vector2(0.66, 3.16), c + Vector2(1.02, 3.22), c + Vector2(0.78, 2.92), c + Vector2(0.98, 2.64), c + Vector2(0.36, 2.62), c + Vector2(-0.44, 2.52)]))


## 아이. c는 발, 왼쪽을 보는 납작한 인형. girl이면 머리를 뒤로 땋아 내렸고, 아니면 정수리에 한 줌 묶었다
func child(c: Vector2, h: float, girl: bool = false) -> void:
	poly(PackedVector2Array([c + Vector2(-0.22 * h, 0.03), c + Vector2(0.24 * h, 0.03), c + Vector2(0.13 * h, 0.62 * h), c + Vector2(-0.12 * h, 0.62 * h)]))
	rect(c.x - 0.13 * h, c.y, 0.08 * h, 0.08)
	rect(c.x + 0.05 * h, c.y, 0.08 * h, 0.08)
	disc(c + Vector2(0, 0.78 * h), 0.165 * h, 0.175 * h)
	disc(c + Vector2(-0.16 * h, 0.75 * h), 0.03 * h, 0.03 * h)
	if girl:
		stroke([c + Vector2(0.10 * h, 0.86 * h), c + Vector2(0.24 * h, 0.72 * h), c + Vector2(0.22 * h, 0.46 * h)], 0.11 * h, 0.05 * h)
	else:
		stroke([c + Vector2(0.02 * h, 0.92 * h), c + Vector2(0.03 * h, 1.02 * h)], 0.05 * h, 0.05 * h, 0.0, 1)
		stroke([c + Vector2(0.03 * h, 1.02 * h), c + Vector2(0.12 * h, 1.05 * h)], 0.07 * h, 0.03 * h, 0.0, 2)
	stroke([c + Vector2(-0.10 * h, 0.55 * h), c + Vector2(-0.26 * h, 0.40 * h)], 0.13 * h, 0.09 * h, 0.0, 1)
	stroke([c + Vector2(0.10 * h, 0.55 * h), c + Vector2(0.27 * h, 0.42 * h)], 0.13 * h, 0.09 * h, 0.0, 1)


## 군막 하나
func tent(c: Vector2, w: float, h: float) -> void:
	poly(PackedVector2Array([c + Vector2(-w, 0), c + Vector2(w, 0), c + Vector2(w * 0.62, h * 0.58), c + Vector2(0.10, h), c + Vector2(-0.10, h), c + Vector2(-w * 0.62, h * 0.58)]))
	rect(c.x - 0.02, c.y + h - 0.05, 0.04, 0.3)


## 옛집 한 채의 옆모습: 휜 처마와 용마루, 문·창은 뚫어 둔다. x는 왼쪽 끝, w 벽 너비, h 벽 높이
func house(x: float, w: float, h: float, rh: float, over: float = 0.45) -> void:
	var post := 0.12
	rect(x, 0, post, h)
	rect(x + w - post, 0, post, h)
	rect(x, h - 0.32, w, 0.32)
	rect(x, 0, w, 0.16)
	var dw := minf(0.9, w * 0.3)
	var dx := x + w * 0.5 - dw * 0.5
	rect(x, 0, dx - x, h * 0.52)
	rect(dx + dw, 0, x + w - dx - dw, h * 0.52)
	rect(dx - 0.06, 0, 0.1, h)
	rect(dx + dw - 0.04, 0, 0.1, h)
	# 창살
	for s in [[x + post, dx], [dx + dw, x + w - post]]:
		var a: float = s[0]
		var b: float = s[1]
		var n := maxi(1, int((b - a) / 0.2))
		for i in n + 1:
			rect(lerpf(a, b, float(i) / n) - 0.012, h * 0.5, 0.024, h * 0.5)
		rect(a, h * 0.72, b - a, 0.025)
	# 지붕: 처마 끝이 살짝 들린 곡선
	var l := x - over
	var r := x + w + over
	var top := h + rh
	var pts := PackedVector2Array()
	for i in 9:
		var t := i / 8.0
		pts.append(Vector2(lerpf(l, x + w * 0.2, t), h - 0.05 + 0.16 * pow(1.0 - t, 3.0) + rh * pow(t, 1.35)))
	for i in 9:
		var t := 1.0 - i / 8.0
		pts.append(Vector2(lerpf(r, x + w * 0.8, t), h - 0.05 + 0.16 * pow(1.0 - t, 3.0) + rh * pow(t, 1.35)))
	pts.append(Vector2(r - 0.1, h - 0.12))
	pts.append(Vector2(l + 0.1, h - 0.12))
	poly(pts)
	rect(x + w * 0.17, top - 0.08, w * 0.66, 0.13)
	for sx in [x + w * 0.17, x + w * 0.83]:
		disc(Vector2(sx, top + 0.08), 0.10, 0.13)


## 성문 다락: 흙 성벽 위의 두 겹 지붕
func gate_tower(x: float, w: float, h: float) -> void:
	poly(PackedVector2Array([Vector2(x - w, 0), Vector2(x - w * 0.34, 0), Vector2(x - w * 0.30, h * 0.36), Vector2(x - w * 0.16, h * 0.46), Vector2(x + w * 0.16, h * 0.46),
		Vector2(x + w * 0.30, h * 0.36), Vector2(x + w * 0.34, 0), Vector2(x + w, 0), Vector2(x + w * 0.92, h * 0.62), Vector2(x - w * 0.92, h * 0.62)]))
	for k in 9:
		rect(x - w * 0.92 + k * w * 0.215, h * 0.62, w * 0.11, h * 0.055)
	for lv in [[0.62, 0.52, 0.17], [0.86, 0.38, 0.14]]:
		var y: float = h * float(lv[0])
		var ww: float = w * float(lv[1])
		for i in 6:
			rect(x - ww * 0.8 + i * ww * 0.32 - 0.03, y, 0.06, h * 0.13)
		var ry := y + h * 0.12
		var rh: float = h * float(lv[2])
		poly(PackedVector2Array([Vector2(x - ww * 1.25, ry + 0.10), Vector2(x - ww * 0.95, ry + 0.01), Vector2(x + ww * 0.95, ry + 0.01), Vector2(x + ww * 1.25, ry + 0.10),
			Vector2(x + ww * 0.85, ry + rh * 0.42), Vector2(x + ww * 0.6, ry + rh), Vector2(x - ww * 0.6, ry + rh), Vector2(x - ww * 0.85, ry + rh * 0.42)]))


func mesh() -> ArrayMesh:
	return _st.commit()
