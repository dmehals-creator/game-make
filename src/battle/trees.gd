extends RefCounted
## 싸움터의 나무 세 가지를 면으로 짓는다: 0 굽은 소나무 · 1 잎 진 나무 · 2 마른 잎이 남은 나무.
## 줄기와 가지는 가늘어지는 관을 이어 붙이고, 솔잎은 먹으로 찍은 구름처럼 납작한 덩이와 삐죽한 잎으로 만든다.

static var _cache := {}


## [줄기, 잎] 메시. 잎 진 나무의 잎은 잔가지 끝의 실가지다
static func build(v: int) -> Array:
	if not _cache.has(v):
		var rng := RandomNumberGenerator.new()
		rng.seed = [91, 407, 1203][v]
		_cache[v] = [_pine, _bare, _autumn][v].call(rng)
	return _cache[v]


static func bark_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


## 잎: 양면, 바람에 살짝 흔들림, 먹선을 긋지 않음(ink_post가 ROUGHNESS 0.25를 보고 건너뜀)
static func leaf_material() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_disabled;
uniform float gale = 1.0;
varying vec3 v_col;
void vertex() {
	v_col = COLOR.rgb;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = UV.y * gale;
	VERTEX.x += sin(TIME * 1.3 + wp.x * 0.35 + wp.z * 0.2) * 0.05 * k;
	VERTEX.y += sin(TIME * 2.1 + wp.x * 0.9 + wp.y * 1.3) * 0.025 * k;
}
void fragment() {
	ALBEDO = v_col;
	ROUGHNESS = 0.25;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


# ---------- 가지 ----------
## 휘어진 관: pts 가운데 점들, r 반지름들
static func _tube(st: SurfaceTool, pts: Array, r: Array, seg: int, col: Color) -> void:
	var rings := []
	for i in pts.size():
		var d: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var s := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.BACK).normalized()
		var t := s.cross(d)
		var ring := []
		for k in seg:
			var a := TAU * k / seg
			ring.append([pts[i] + (s * cos(a) + t * sin(a)) * r[i], s * cos(a) + t * sin(a)])
		rings.append(ring)
	for i in pts.size() - 1:
		var shade := 0.88 + 0.24 * fmod(i * 0.618, 1.0)
		for k in seg:
			var k2 := (k + 1) % seg
			for q in [rings[i][k], rings[i + 1][k], rings[i][k2], rings[i][k2], rings[i + 1][k], rings[i + 1][k2]]:
				st.set_color(Color(col.r * shade, col.g * shade, col.b * shade))
				st.set_normal(q[1])
				st.add_vertex(q[0])


## 구불구불한 길: 처음 자리에서 dir로 len만큼, 마디마다 조금씩 꺾인다
static func _path(rng: RandomNumberGenerator, from: Vector3, dir: Vector3, length: float, n: int, bend: float, lift: float) -> Array:
	var pts := [from]
	var d := dir.normalized()
	for i in n:
		d = (d + Vector3(rng.randf_range(-bend, bend), rng.randf_range(-bend, bend) * 0.5 + lift, rng.randf_range(-bend, bend))).normalized()
		pts.append(pts[-1] + d * length / n)
	return pts


static func _taper(n: int, r0: float, r1: float) -> Array:
	var r := []
	for i in n:
		r.append(lerpf(r0, r1, pow(float(i) / (n - 1), 0.8)))
	return r


# ---------- 0 소나무 ----------
static func _pine(rng: RandomNumberGenerator) -> Array:
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf := SurfaceTool.new()
	leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := Color(0.27, 0.19, 0.15)
	# 줄기: 아래에서 한 번, 위에서 한 번 크게 휜다
	var trunk := [Vector3(0, -0.3, 0), Vector3(0.10, 1.2, 0.05), Vector3(0.55, 2.6, 0.12), Vector3(0.72, 3.9, -0.10), Vector3(0.35, 5.1, -0.30), Vector3(-0.15, 6.2, -0.25), Vector3(-0.10, 7.3, 0.0), Vector3(0.25, 8.2, 0.10)]
	_tube(bark, trunk, [0.36, 0.27, 0.235, 0.205, 0.17, 0.135, 0.095, 0.05], 7, col)
	var pads := [[Vector3(0.25, 8.55, 0.10), 1.25]]
	for q in [[2, 0.3, 2.5, 1.25], [3, 2.9, 2.9, 1.5], [4, 4.9, 2.5, 1.4], [4, 1.3, 2.2, 1.2], [5, 3.6, 2.1, 1.25], [5, 0.2, 1.8, 1.15], [6, 5.3, 1.5, 1.05], [6, 2.2, 1.35, 1.0]]:
		var a: float = q[1] + rng.randf_range(-0.2, 0.2)
		var from: Vector3 = trunk[q[0]]
		var pts := _path(rng, from, Vector3(cos(a), 0.12, sin(a)), q[2], 4, 0.30, 0.03)
		_tube(bark, pts, _taper(5, 0.105, 0.035), 5, col)
		pads.append([pts[-1] + Vector3(0, 0.22, 0), q[3]])
		if q[2] > 2.0:
			pads.append([(pts[2] as Vector3) + Vector3(rng.randf_range(-0.3, 0.3), 0.42, rng.randf_range(-0.3, 0.3)), float(q[3]) * 0.68])
	for p in pads:
		_pad(leaf, rng, p[0], p[1])
	return [bark.commit(), leaf.commit()]


## 솔잎 덩이: 납작한 지붕(위는 밝고 밑은 먹빛)과 둘레에 삐죽한 잎
static func _pad(st: SurfaceTool, rng: RandomNumberGenerator, c: Vector3, r: float) -> void:
	var top := Color(0.255, 0.315, 0.215)
	var low := Color(0.085, 0.105, 0.085)
	var seg := 13
	var rim := []
	var mid := []
	var ph := rng.randf() * TAU
	for k in seg:
		var a := TAU * k / seg
		var w := 1.0 + 0.20 * sin(a * 3.0 + ph) + rng.randf_range(-0.10, 0.10)
		rim.append(c + Vector3(cos(a) * r * w, rng.randf_range(-0.10, 0.02) * r, sin(a) * r * w * 0.82))
		mid.append(c + Vector3(cos(a + 0.2) * r * w * 0.58, r * rng.randf_range(0.20, 0.30), sin(a + 0.2) * r * w * 0.48))
	var peak := c + Vector3(rng.randf_range(-0.1, 0.1), r * 0.40, rng.randf_range(-0.1, 0.1))
	var tri := func(pp: Array, cc: Array, nn: Vector3) -> void:
		for i in 3:
			st.set_color(cc[i])
			st.set_normal(nn)
			st.set_uv(Vector2(0, 0.6))
			st.add_vertex(pp[i])
	for k in seg:
		var k2 := (k + 1) % seg
		var out: Vector3 = ((rim[k] - c) as Vector3).normalized()
		var shade := rng.randf_range(0.86, 1.14)
		var tc := Color(top.r * shade, top.g * shade, top.b * shade)
		var ec := tc.lerp(low, 0.52)
		tri.call([mid[k], mid[k2], peak], [tc, tc, tc.lightened(0.10)], Vector3(out.x * 0.25, 0.95, out.z * 0.25).normalized())
		tri.call([rim[k], mid[k2], mid[k]], [ec, tc, tc], Vector3(out.x * 0.55, 0.8, out.z * 0.55).normalized())
		tri.call([rim[k], rim[k2], mid[k2]], [ec, ec, tc], Vector3(out.x * 0.55, 0.8, out.z * 0.55).normalized())
		tri.call([rim[k2], rim[k], c + Vector3(0, r * 0.05, 0)], [low, low, low.darkened(0.3)], Vector3(0, -1, 0))
	# 잎 갈래: 둘레와 위로 부챗살처럼
	for i in int(34.0 * r):
		var a := rng.randf() * TAU
		var e := sqrt(rng.randf_range(0.25, 1.0))
		var at := c + Vector3(cos(a) * r * e, r * (0.36 * (1.0 - e * e) + 0.02), sin(a) * r * e * 0.82)
		var out := Vector3(cos(a) * e, rng.randf_range(0.35, 1.0), sin(a) * e).normalized()
		var side := out.cross(Vector3.UP).normalized()
		if side.length_squared() < 0.5:
			side = Vector3.RIGHT
		var s := rng.randf_range(0.8, 1.2)
		var nc := (top if rng.randf() < 0.6 else low.lightened(0.12)) * s
		nc.a = 1.0
		for j in 3:
			var sp := (j - 1) * 0.5
			var tip := at + (out + side * sp).normalized() * r * rng.randf_range(0.20, 0.34)
			for q in [[at - side * 0.03, 0.5], [at + side * 0.03, 0.5], [tip, 1.0]]:
				st.set_color(nc.darkened(0.25) if q[1] < 0.9 else nc)
				st.set_normal(Vector3(out.x * 0.4, 0.9, out.z * 0.4).normalized())
				st.set_uv(Vector2(0, q[1]))
				st.add_vertex(q[0])


# ---------- 1 잎 진 나무 ----------
static func _grow(rng: RandomNumberGenerator, bark: SurfaceTool, tips: Array, from: Vector3, dir: Vector3, length: float, r: float, deep: int, col: Color) -> void:
	var n := 4 if deep >= 3 else (3 if deep >= 1 else 2)
	var pts := _path(rng, from, dir, length, n, 0.26, 0.05)
	_tube(bark, pts, _taper(n + 1, r, r * 0.58), 6 if deep >= 3 else (4 if deep >= 2 else 3), col)
	if deep == 0:
		tips.append([pts[-1], (pts[-1] - pts[-2]).normalized()])
		return
	var kids := 3 if deep >= 2 else 2
	var turn := rng.randf() * TAU
	var last: Vector3 = (pts[-1] - pts[-2]).normalized()
	for k in kids:
		var a := turn + TAU * k / kids + rng.randf_range(-0.35, 0.35)
		var side := last.cross(Vector3.RIGHT if absf(last.x) < 0.8 else Vector3.BACK).normalized()
		var out := side.rotated(last, a)
		var spread := rng.randf_range(0.45, 0.85)
		var at: Vector3 = pts[-1] if k < 2 else pts[-2]
		_grow(rng, bark, tips, at, (last + out * spread).normalized(), length * rng.randf_range(0.62, 0.80), r * 0.56, deep - 1, col)


static func _bare(rng: RandomNumberGenerator) -> Array:
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var twig := SurfaceTool.new()
	twig.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := Color(0.20, 0.165, 0.145)
	var tips := []
	_grow(rng, bark, tips, Vector3(0, -0.3, 0), Vector3(0.10, 1, 0.04), 2.7, 0.27, 4, col)
	# 실가지: 끝마다 가는 획 셋
	for t in tips:
		for j in 3:
			var d: Vector3 = ((t[1] as Vector3) + Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.1, 0.7), rng.randf_range(-0.8, 0.8))).normalized()
			_stroke(twig, t[0], d, rng.randf_range(0.35, 0.75), 0.017, Color(0.17, 0.145, 0.13))
	return [bark.commit(), twig.commit()]


static func _stroke(st: SurfaceTool, at: Vector3, d: Vector3, l: float, w: float, col: Color) -> void:
	var s := d.cross(Vector3.UP)
	s = Vector3.RIGHT if s.length_squared() < 0.01 else s.normalized()
	for q in [[at - s * w, 0.3], [at + s * w, 0.3], [at + d * l, 1.0], [at - s.cross(d) * w, 0.3], [at + s.cross(d) * w, 0.3], [at + d * l, 1.0]]:
		st.set_color(col)
		st.set_normal(Vector3(d.x, 0.6, d.z).normalized())
		st.set_uv(Vector2(0, q[1]))
		st.add_vertex(q[0])


# ---------- 2 마른 잎이 남은 나무 ----------
static func _autumn(rng: RandomNumberGenerator) -> Array:
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf := SurfaceTool.new()
	leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tips := []
	_grow(rng, bark, tips, Vector3(0, -0.3, 0), Vector3(-0.08, 1, 0.05), 1.75, 0.22, 3, Color(0.23, 0.18, 0.145))
	var pal := [Color(0.52, 0.38, 0.19), Color(0.44, 0.30, 0.17), Color(0.58, 0.45, 0.25), Color(0.38, 0.22, 0.14)]
	for t in tips:
		var c: Vector3 = (t[0] as Vector3) + (t[1] as Vector3) * 0.25
		for j in 11:
			var o := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.7, 0.8), rng.randf_range(-1, 1)) * 0.62
			var at := c + o
			var a := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.5, 0.5), rng.randf_range(-1, 1)).normalized() * rng.randf_range(0.13, 0.24)
			var b := a.cross(Vector3(rng.randf_range(-1, 1), 1, rng.randf_range(-1, 1))).normalized() * rng.randf_range(0.07, 0.12)
			var cc: Color = pal[rng.randi() % 4]
			cc = cc.darkened(clampf(0.25 - o.y * 0.35, 0.0, 0.45))
			for q in [at - a, at + b, at + a, at - a, at + a, at - b]:
				leaf.set_color(cc)
				leaf.set_normal((o.normalized() * 0.5 + Vector3.UP * 0.8).normalized())
				leaf.set_uv(Vector2(0, 0.9))
				leaf.add_vertex(q)
	return [bark.commit(), leaf.commit()]
