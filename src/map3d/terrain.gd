class_name MapTerrain
extends Node3D
## 천하 지도의 땅: 지도 자료(map.ridges·rivers·lakes·coast·wall, 땅 자리, 길)로 높낮이를 만들고 강·바다·길·숲을 얹는다.
## 좌표: 자료의 pos(0~1) → 세계 (x, z). 가로 W, 세로 H(map.size — 없으면 옛 지도의 160×116). 땅 높이는 height(x, z).

const CELL := 0.8         # 격자 한 칸
const CITY_R := 7.8       # 도시 터(평평한 곳) 반지름
const WATER_Y := -0.28
const SEA_R := 14.0       # 바닷가에서 이만큼까지 셈한다
const OLD := Vector2(160.0, 116.0)

## 지금 펼친 판의 크기와 격자 수(fit이 정한다)
static var W := 160.0
static var H := 116.0
static var GX := 201
static var GZ := 146

var w: World
var hmap := PackedFloat32Array()
var mount := PackedFloat32Array()   # 산 정도(0~1)
var wet := PackedFloat32Array()     # 강가(0~1)
var mat: ShaderMaterial
var water_mat: ShaderMaterial
var sea_mat: ShaderMaterial
var road_nodes := {}                # 길 번호 → 마디(잔도처럼 바뀌는 길)
var _rivers: Array = []             # [{pts: PackedVector2Array, w}]
var _roads_px: Array = []           # [{a, b, kind, pts}]
var _coast := PackedVector2Array()  # 해안선(북 → 남, 동쪽이 바다)
var _lakes: Array = []              # [{pts, w, name}]
var _shore_tex: ImageTexture        # 물가까지의 거리 그림(바다와 강물 셰이더가 함께 본다)
var _shore := PackedFloat32Array()  # 성긴 격자(반 칸)마다 물가까지(뭍이 양수, 물이 음수)
static var _cache := {}


## 땅 자리는 저장 파일이 아니라 시나리오에서 읽는다(지도를 고쳐도 예전 저장이 맞게 보이도록)
static func prov_pos(world: World, pid: String) -> Array:
	return world.scen.get("provinces", {}).get(pid, {}).get("pos", world.provs[pid].pos)


## 이 판의 크기에 맞춘다(지도를 그리기 전에 한 번)
static func fit(world: World) -> void:
	var sz: Array = world.scen.get("map", {}).get("size", [OLD.x, OLD.y])
	W = float(sz[0])
	H = float(sz[1])
	GX = int(round(W / CELL)) + 1
	GZ = int(round(H / CELL)) + 1
	if GX % 2 == 0:
		GX += 1
	if GZ % 2 == 0:
		GZ += 1
	if W == OLD.x:
		GX = 201
		GZ = 146


static func big() -> bool:
	return W > OLD.x


static func pos3(p) -> Vector3:
	return Vector3((float(p[0]) - 0.5) * W, 0.0, (float(p[1]) - 0.5) * H)


func build(world: World) -> void:
	w = world
	fit(w)
	_prepare_lines()
	var key := "%s %d" % [w.scen.get("id", "") if w.old else "realm", int(W)]
	if _cache.get("key", "") == key:
		hmap = _cache.h
		mount = _cache.m
		wet = _cache.w
		_shore = _cache.s
	else:
		_make_height()
		_cache = {"key": key, "h": hmap, "m": mount, "w": wet, "s": _shore}
	_make_mesh()
	_make_sea()
	_make_water()
	_make_roads()
	_make_long_wall()
	_make_trees()


static func clear() -> void:
	_cache = {}


# ---------- 줄 자료(강·산줄기·길) ----------
static func _smooth(pts: Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in pts.size() - 1:
		var p0: Vector2 = pts[maxi(0, i - 1)]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[i + 1]
		var p3: Vector2 = pts[mini(pts.size() - 1, i + 2)]
		var k := maxi(2, int(p1.distance_to(p2) / step))
		for j in k:
			out.append(p1.cubic_interpolate(p2, p0, p3, float(j) / k))
	out.append(pts[-1])
	return out


static func _xz(p) -> Vector2:
	var q := pos3(p)
	return Vector2(q.x, q.z)


func _prepare_lines() -> void:
	_coast = PackedVector2Array()
	_lakes.clear()
	var md: Dictionary = w.scen.get("map", {})
	if md.has("coast"):
		_coast = _smooth((md.coast as Array).map(func(p): return _xz(p)), 3.0)
	for l in md.get("lakes", []):
		_lakes.append({"pts": _smooth((l.pts as Array).map(func(p): return _xz(p)), 1.5), "w": float(l.w), "name": l.get("name", "")})
	_rivers.clear()
	for r in w.scen.get("map", {}).get("rivers", []):
		var pts := []
		for p in r.pts:
			pts.append(_xz(p))
		_rivers.append({"pts": _smooth(pts, 2.0), "w": float(r.get("w", 1.0)), "name": r.get("name", "")})
	for r in _rivers:
		_into_water(r)
	for r in _rivers:
		r["ws"] = _widths(r)
	_roads_px.clear()
	for i in w.roads.size():
		var r: Dictionary = w.roads[i]
		var a := _xz(prov_pos(w, r.a))
		var b := _xz(prov_pos(w, r.b))
		var pts := [a]
		var src: Array = w.scen.get("roads", [])
		var via: Array = src[i].get("via", []) if i < src.size() else []
		if via.is_empty():
			# 살짝 굽은 길: 가운데를 옆으로 민다
			var nrm := (b - a).orthogonal().normalized()
			var bend := a.distance_to(b) * (0.05 if i % 2 == 0 else -0.05)
			pts.append(a.lerp(b, 0.5) + nrm * bend)
		for q in via:
			pts.append(_xz(q))
		pts.append(b)
		_roads_px.append({"i": i, "kind": r.kind, "pts": _smooth(pts, 1.0), "gate": float(src[i].get("gate", 0.52)) if i < src.size() else 0.52})


## 바다나 호수로 드는 강의 끝을 물속까지 늘인다(강물 띠가 물가에서 뚝 끊겨 보이지 않게)
func _into_water(r: Dictionary) -> void:
	if _coast.is_empty() and _lakes.is_empty():
		return
	var pts: PackedVector2Array = r.pts
	for tail in [false, true]:
		var e := pts[-1] if tail else pts[0]
		var d := (e - pts[-3]).normalized() if tail else (e - pts[2]).normalized()
		var goal := Vector2.INF
		for l in _lakes:
			if _dist_line(e, l.pts) < float(l.w) + 3.0:
				# 호수 한가운데로
				goal = l.pts[l.pts.size() / 2] if e.distance_to(l.pts[l.pts.size() / 2]) > 1.0 else e + d * 2.0
		if goal == Vector2.INF and not _coast.is_empty() and _dist_line(e, _coast) < 9.0:
			goal = e + d * 13.0
		if goal == Vector2.INF:
			continue
		var n := maxi(1, int(e.distance_to(goal) / 2.0))
		for i in n:
			var q := e.lerp(goal, (i + 1.0) / n)
			if tail:
				pts.append(q)
			else:
				pts.insert(0, q)
	r.pts = pts


## 강의 점마다의 너비: 샘에서 시작하는 강은 가늘게 태어나 넓어지고, 들에서 끝나는 강은 가늘어지며 스러진다.
## 다른 강에서 갈라지거나 다른 강으로 드는 끝, 지도 밖으로 나가는 끝은 그대로 둔다.
func _widths(r: Dictionary) -> PackedFloat32Array:
	var pts: PackedVector2Array = r.pts
	var out := PackedFloat32Array()
	var len := 0.0
	var at := PackedFloat32Array()
	for i in pts.size():
		if i > 0:
			len += pts[i].distance_to(pts[i - 1])
		at.append(len)
	var head := not _river_open(r, pts[0])
	var tail := not _river_open(r, pts[-1])
	for i in pts.size():
		var k := 1.0
		if head:
			k = minf(k, lerpf(0.0, 1.0, smoothstep(0.0, 13.0, at[i])))
		if tail:
			k = minf(k, lerpf(0.0, 1.0, smoothstep(0.0, 9.0, len - at[i])))
		# 너비 0에서는 강바닥(w)도 물도 없다: −0.9이면 _make_height의 파는 깊이가 0
		out.append(lerpf(-1.0, r.w, k))
	return out


func _river_open(r: Dictionary, p: Vector2) -> bool:
	if absf(p.x) > W * 0.5 - 5.0 or absf(p.y) > H * 0.5 - 5.0:
		return true
	# 바다나 호수로 드는 끝
	if not _coast.is_empty() and _dist_line(p, _coast) < 6.0:
		return true
	for l in _lakes:
		if _dist_line(p, l.pts) < float(l.w) + 2.0:
			return true
	for o in _rivers:
		if o != r and _dist_line(p, o.pts) < float(o.w) + 1.6:
			return true
	return false


## 점에서 강가까지(강 안이면 음수)
static func _gap_river(p: Vector2, pts: PackedVector2Array, ws: PackedFloat32Array) -> float:
	var best := 1e9
	for i in pts.size() - 1:
		var a := pts[i]
		var ab := pts[i + 1] - a
		var t := clampf((p - a).dot(ab) / maxf(0.0001, ab.length_squared()), 0.0, 1.0)
		var d := p.distance_to(a + ab * t) - lerpf(ws[i], ws[i + 1], t)
		if d < best:
			best = d
	return best


static func _dist_line(p: Vector2, pts: PackedVector2Array) -> float:
	var best := 1e9
	for i in pts.size() - 1:
		var a := pts[i]
		var ab := pts[i + 1] - a
		var t := clampf((p - a).dot(ab) / maxf(0.0001, ab.length_squared()), 0.0, 1.0)
		var d := p.distance_squared_to(a + ab * t)
		if d < best:
			best = d
	return sqrt(best)


# ---------- 높낮이 ----------
## 성긴 격자에서 산줄기·강·길·도시·바다까지의 거리로 틀을 잡고, 고운 격자에서 잡음으로 산을 세운다.
## 줄(강·길·산)은 칸마다 모든 줄을 재지 않고, 줄의 마디마다 둘레의 칸에만 칠해 나간다(넓은 지도에서도 빠르게).
func _make_height() -> void:
	var n := FastNoiseLite.new()
	n.seed = 4
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n.fractal_octaves = 4
	n.fractal_gain = 0.42
	n.frequency = 0.052
	var soft := FastNoiseLite.new()
	soft.seed = 9
	soft.frequency = 0.03
	soft.fractal_octaves = 3
	# 성긴 틀(1/2 간격)
	var cx := (GX + 1) / 2
	var cz := (GZ + 1) / 2
	var amp := PackedFloat32Array()
	var flat := PackedFloat32Array()
	var rv := PackedFloat32Array()
	for a in [amp, flat, rv, _shore]:
		a.resize(cx * cz)
	amp.fill(0.0)
	flat.fill(1.0)
	rv.fill(1e9)
	var ux := W / (GX - 1.0) * 2.0            # 성긴 칸 하나의 크기
	var uz := H / (GZ - 1.0) * 2.0
	var ox := -W * 0.5
	var oz := -H * 0.5
	# 산줄기: 마루에서 멀어질수록 낮아진다
	for r in w.scen.get("map", {}).get("ridges", []):
		var pts := _smooth((r.pts as Array).map(func(p): return _xz(p)), 5.0)
		var rw := float(r.w)
		var rh := float(r.h)
		var R := 2.4 * rw
		for i in pts.size() - 1:
			var a := pts[i]
			var ab := pts[i + 1] - a
			var ll := maxf(0.0001, ab.length_squared())
			for j in range(maxi(0, int((minf(a.y, a.y + ab.y) - R - oz) / uz)), mini(cz, int((maxf(a.y, a.y + ab.y) + R - oz) / uz) + 2)):
				for k in range(maxi(0, int((minf(a.x, a.x + ab.x) - R - ox) / ux)), mini(cx, int((maxf(a.x, a.x + ab.x) + R - ox) / ux) + 2)):
					var p := Vector2(ox + k * ux, oz + j * uz)
					var t := clampf((p - a).dot(ab) / ll, 0.0, 1.0)
					var d := p.distance_to(a + ab * t) / rw
					if d < 2.4:
						var id := j * cx + k
						amp[id] = maxf(amp[id], rh * exp(-d * d))
	# 길은 평평하게
	for r in _roads_px:
		var pts: PackedVector2Array = _smooth(Array(r.pts), 4.0) if r.pts.size() < 6 else _thin(r.pts, 4)
		for i in pts.size() - 1:
			var a := pts[i]
			var ab := pts[i + 1] - a
			var ll := maxf(0.0001, ab.length_squared())
			for j in range(maxi(0, int((minf(a.y, a.y + ab.y) - 4.3 - oz) / uz)), mini(cz, int((maxf(a.y, a.y + ab.y) + 4.3 - oz) / uz) + 2)):
				for k in range(maxi(0, int((minf(a.x, a.x + ab.x) - 4.3 - ox) / ux)), mini(cx, int((maxf(a.x, a.x + ab.x) + 4.3 - ox) / ux) + 2)):
					var p := Vector2(ox + k * ux, oz + j * uz)
					var t := clampf((p - a).dot(ab) / ll, 0.0, 1.0)
					var id := j * cx + k
					flat[id] = minf(flat[id], 0.30 + 0.70 * smoothstep(0.4, 4.2, p.distance_to(a + ab * t)))
	# 도시 터
	for pid in w.provs:
		var c := _xz(prov_pos(w, pid))
		var R := CITY_R + 5.6
		for j in range(maxi(0, int((c.y - R - oz) / uz)), mini(cz, int((c.y + R - oz) / uz) + 2)):
			for k in range(maxi(0, int((c.x - R - ox) / ux)), mini(cx, int((c.x + R - ox) / ux) + 2)):
				var id := j * cx + k
				flat[id] = minf(flat[id], smoothstep(CITY_R, CITY_R + 5.5, Vector2(ox + k * ux, oz + j * uz).distance_to(c)))
	# 강: 넓게는 성긴 격자에, 물가는 고운 격자에 제대로 잰다(가는 강이 성긴 틀 사이로 빠져 끊겨 보이지 않게)
	var fine := PackedFloat32Array()
	fine.resize(GX * GZ)
	fine.fill(1e9)
	var fx1 := W / (GX - 1.0)
	var fz1 := H / (GZ - 1.0)
	for r in _rivers:
		var ws := PackedFloat32Array()
		for i in range(0, r.ws.size(), 2):
			ws.append(r.ws[i])
		if (r.ws.size() - 1) % 2 != 0:
			ws.append(r.ws[-1])
		var pts := _thin(r.pts, 2)
		for i in pts.size() - 1:
			var a := pts[i]
			var ab := pts[i + 1] - a
			var ll := maxf(0.0001, ab.length_squared())
			var w0 := ws[i]
			var w1 := ws[i + 1]
			var R := 6.6 + maxf(0.0, maxf(w0, w1))
			for j in range(maxi(0, int((minf(a.y, a.y + ab.y) - R - oz) / uz)), mini(cz, int((maxf(a.y, a.y + ab.y) + R - oz) / uz) + 2)):
				for k in range(maxi(0, int((minf(a.x, a.x + ab.x) - R - ox) / ux)), mini(cx, int((maxf(a.x, a.x + ab.x) + R - ox) / ux) + 2)):
					var p := Vector2(ox + k * ux, oz + j * uz)
					var t := clampf((p - a).dot(ab) / ll, 0.0, 1.0)
					var id := j * cx + k
					rv[id] = minf(rv[id], p.distance_to(a + ab * t) - lerpf(w0, w1, t))
			R = 3.0 + maxf(0.0, maxf(w0, w1))
			for j in range(maxi(0, int((minf(a.y, a.y + ab.y) - R - oz) / fz1)), mini(GZ, int((maxf(a.y, a.y + ab.y) + R - oz) / fz1) + 2)):
				for k in range(maxi(0, int((minf(a.x, a.x + ab.x) - R - ox) / fx1)), mini(GX, int((maxf(a.x, a.x + ab.x) + R - ox) / fx1) + 2)):
					var p := Vector2(ox + k * fx1, oz + j * fz1)
					var t := clampf((p - a).dot(ab) / ll, 0.0, 1.0)
					var id := j * GX + k
					fine[id] = minf(fine[id], p.distance_to(a + ab * t) - lerpf(w0, w1, t))
	_find_shore(cx, cz, ux, uz)
	hmap.resize(GX * GZ)
	mount.resize(GX * GZ)
	wet.resize(GX * GZ)
	var wavy := FastNoiseLite.new()                  # 물가의 들쭉날쭉
	wavy.seed = 12
	wavy.frequency = 0.16
	wavy.fractal_octaves = 3
	var sea := not _coast.is_empty() or not _lakes.is_empty()
	for j in GZ:
		for i in GX:
			var i0 := mini(i / 2, cx - 2)
			var j0 := mini(j / 2, cz - 2)
			var fx := i * 0.5 - i0
			var fz := j * 0.5 - j0
			var q := j0 * cx + i0
			var a := lerpf(lerpf(amp[q], amp[q + 1], fx), lerpf(amp[q + cx], amp[q + cx + 1], fx), fz)
			var f := lerpf(lerpf(flat[q], flat[q + 1], fx), lerpf(flat[q + cx], flat[q + cx + 1], fx), fz)
			var dr := lerpf(lerpf(rv[q], rv[q + 1], fx), lerpf(rv[q + cx], rv[q + cx + 1], fx), fz)
			var x := ox + W * i / (GX - 1.0)
			var z := oz + H * j / (GZ - 1.0)
			var id := j * GX + i
			if fine[id] < 1e8:
				dr = fine[id]
			f = minf(f, smoothstep(0.6, 6.0, dr))
			var ds := SEA_R
			if sea:
				ds = lerpf(lerpf(_shore[q], _shore[q + 1], fx), lerpf(_shore[q + cx], _shore[q + cx + 1], fx), fz)
				if absf(ds) < 6.0:
					ds += wavy.get_noise_2d(x, z) * 1.7
				f = minf(f, smoothstep(0.5, 7.0, ds))
			var rd := clampf(0.5 + 0.5 * n.get_noise_2d(x, z), 0.0, 1.0)
			var m := a * f * (0.18 + 0.95 * pow(rd, 1.7))
			var h := 0.32 + 0.30 * f * (0.5 + 0.5 * soft.get_noise_2d(x, z)) + m
			# 강바닥
			if dr < 1.2:
				h = lerpf(-0.95, h, smoothstep(-0.55, 1.2, dr))
			# 바다와 호수
			if ds < 1.6:
				h = lerpf(-1.5, h, smoothstep(-3.6, 1.6, ds))
			if big():
				# 판의 끝은 종이와 같은 높이로 가라앉는다(끝줄이 먹선으로 드러나지 않게)
				var rim := minf(minf(x - ox, -ox - x), minf(z - oz, -oz - z))
				var rk := smoothstep(0.0, 4.5, rim)
				h *= rk
				m *= rk
			hmap[id] = h
			mount[id] = clampf(m / 4.5, 0.0, 1.0)
			wet[id] = 1.0 - smoothstep(0.2, 3.0, minf(dr, ds))


## 성긴 격자마다 바다와 호수의 물가까지(뭍이 양수, 물이 음수)
func _find_shore(cx: int, cz: int, ux: float, uz: float) -> void:
	_shore.fill(SEA_R)
	var ox := -W * 0.5
	var oz := -H * 0.5
	if not _coast.is_empty():
		var sea := _coast.duplicate()
		sea.append(Vector2(W * 0.5 + 60.0, _coast[-1].y))
		sea.append(Vector2(W * 0.5 + 60.0, _coast[0].y))
		var far := PackedFloat32Array()
		far.resize(cx * cz)
		far.fill(SEA_R)
		for i in _coast.size() - 1:
			var a := _coast[i]
			var ab := _coast[i + 1] - a
			var ll := maxf(0.0001, ab.length_squared())
			for j in range(maxi(0, int((minf(a.y, a.y + ab.y) - SEA_R - oz) / uz)), mini(cz, int((maxf(a.y, a.y + ab.y) + SEA_R - oz) / uz) + 2)):
				for k in range(maxi(0, int((minf(a.x, a.x + ab.x) - SEA_R - ox) / ux)), mini(cx, int((maxf(a.x, a.x + ab.x) + SEA_R - ox) / ux) + 2)):
					var p := Vector2(ox + k * ux, oz + j * uz)
					var t := clampf((p - a).dot(ab) / ll, 0.0, 1.0)
					var id := j * cx + k
					far[id] = minf(far[id], p.distance_to(a + ab * t))
		var west := 1e9
		for p in _coast:
			west = minf(west, p.x)
		for j in cz:
			for k in cx:
				var p := Vector2(ox + k * ux, oz + j * uz)
				var id := j * cx + k
				_shore[id] = -far[id] if p.x > west and Geometry2D.is_point_in_polygon(p, sea) else far[id]
	for l in _lakes:
		for i in l.pts.size() - 1:
			var a: Vector2 = l.pts[i]
			var ab: Vector2 = l.pts[i + 1] - a
			var ll := maxf(0.0001, ab.length_squared())
			var R := SEA_R * 0.6 + float(l.w)
			for j in range(maxi(0, int((minf(a.y, a.y + ab.y) - R - oz) / uz)), mini(cz, int((maxf(a.y, a.y + ab.y) + R - oz) / uz) + 2)):
				for k in range(maxi(0, int((minf(a.x, a.x + ab.x) - R - ox) / ux)), mini(cx, int((maxf(a.x, a.x + ab.x) + R - ox) / ux) + 2)):
					var p := Vector2(ox + k * ux, oz + j * uz)
					var t := clampf((p - a).dot(ab) / ll, 0.0, 1.0)
					var id := j * cx + k
					_shore[id] = minf(_shore[id], p.distance_to(a + ab * t) - float(l.w))


## 물가까지(뭍이 양수, 물이 음수, 멀면 ±SEA_R). 바다도 호수도 없는 지도에서는 늘 SEA_R
func shore(x: float, z: float) -> float:
	if _shore.is_empty() or _coast.is_empty() and _lakes.is_empty():
		return SEA_R
	var cx := (GX + 1) / 2
	var cz := (GZ + 1) / 2
	var u := clampf((x / W + 0.5) * (cx - 1.0), 0.0, cx - 1.001)
	var v := clampf((z / H + 0.5) * (cz - 1.0), 0.0, cz - 1.001)
	var q := int(v) * cx + int(u)
	return lerpf(lerpf(_shore[q], _shore[q + 1], u - int(u)), lerpf(_shore[q + cx], _shore[q + cx + 1], u - int(u)), v - int(v))


static func _thin(pts: PackedVector2Array, k: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, pts.size(), k):
		out.append(pts[i])
	if out[-1] != pts[-1]:
		out.append(pts[-1])
	return out


func _sample(a: PackedFloat32Array, x: float, z: float) -> float:
	var u := clampf((x / W + 0.5) * (GX - 1.0), 0.0, GX - 1.001)
	var v := clampf((z / H + 0.5) * (GZ - 1.0), 0.0, GZ - 1.001)
	var i := int(u)
	var j := int(v)
	var q := j * GX + i
	return lerpf(lerpf(a[q], a[q + 1], u - i), lerpf(a[q + GX], a[q + GX + 1], u - i), v - j)


func height(x: float, z: float) -> float:
	return _sample(hmap, x, z)


# ---------- 땅 그물 ----------
func _make_mesh() -> void:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	vs.resize(GX * GZ)
	ns.resize(GX * GZ)
	cs.resize(GX * GZ)
	uv.resize(GX * GZ)
	var sx := W / (GX - 1.0)
	var sz := H / (GZ - 1.0)
	for j in GZ:
		for i in GX:
			var q := j * GX + i
			var hl := hmap[q - 1] if i > 0 else hmap[q]
			var hr := hmap[q + 1] if i < GX - 1 else hmap[q]
			var hu := hmap[q - GX] if j > 0 else hmap[q]
			var hd := hmap[q + GX] if j < GZ - 1 else hmap[q]
			vs[q] = Vector3(-W * 0.5 + i * sx, hmap[q], -H * 0.5 + j * sz)
			ns[q] = Vector3((hl - hr) / (2.0 * sx), 1.0, (hu - hd) / (2.0 * sz)).normalized()
			# 등성이 정도(둘레보다 얼마나 솟았나)
			var bump := (hmap[q] - (hl + hr + hu + hd) * 0.25) * 2.6
			cs[q] = Color(mount[q], wet[q], clampf(bump, 0.0, 1.0), _clime(i / (GX - 1.0), j / (GZ - 1.0)))
			uv[q] = Vector2(i / (GX - 1.0), j / (GZ - 1.0))
	ix.resize((GX - 1) * (GZ - 1) * 6)
	var k := 0
	for j in GZ - 1:
		for i in GX - 1:
			var q := j * GX + i
			ix[k] = q
			ix[k + 1] = q + 1
			ix[k + 2] = q + GX
			ix[k + 3] = q + 1
			ix[k + 4] = q + GX + 1
			ix[k + 5] = q + GX
			k += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mat = ShaderMaterial.new()
	mat.shader = load("res://src/map3d/terrain.gdshader")
	mat.set_shader_parameter("board", Vector2(W, H))
	mi.material_override = mat
	add_child(mi)
	if big():
		_paper_rim()


## 판 둘레의 빈 종이: 지도를 끝까지 끌어도 허공이 아니라 두루마리의 여백이 보인다
func _paper_rim() -> void:
	var far := 340.0
	var hw := W * 0.5
	var hh := H * 0.5
	var pm := ShaderMaterial.new()
	pm.shader = load("res://src/map3d/rim.gdshader")
	pm.set_shader_parameter("half_board", Vector2(hw, hh))
	for q in [Rect2(-hw - far, -hh - far, W + far * 2.0, far), Rect2(-hw - far, hh, W + far * 2.0, far), Rect2(-hw - far, -hh, far, H), Rect2(hw, -hh, far, H)]:
		var pl := PlaneMesh.new()
		pl.size = q.size
		var mi := MeshInstance3D.new()
		mi.mesh = pl
		mi.position = Vector3(q.get_center().x, 0.0, q.get_center().y)
		mi.material_override = pm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## 땅의 결: 0 서북의 누런 흙 · 0.5 가운데 들 · 1 물 많은 남쪽(옛 지도는 모두 0.5)
static func _clime(u: float, v: float) -> float:
	if not big():
		return 0.5
	var loess := (1.0 - smoothstep(0.10, 0.42, v)) * (1.0 - smoothstep(0.30, 0.52, u))
	var south := smoothstep(0.58, 0.80, v + (u - 0.5) * 0.10)
	return clampf(0.5 - 0.5 * loess + 0.5 * south, 0.0, 1.0)


## 바다와 호수: 물이 있는 칸만 덮는 넓은 물낯. 물가까지의 거리 그림을 셰이더에 넘겨 물결이 뭍을 따라 돌게 한다
func _make_sea() -> void:
	if _coast.is_empty() and _lakes.is_empty():
		return
	var cx := (GX + 1) / 2
	var cz := (GZ + 1) / 2
	var bytes := PackedByteArray()
	bytes.resize(cx * cz * 2)
	for i in cx * cz:
		bytes[i * 2] = int(clampf(0.5 + 0.5 * _shore[i] / SEA_R, 0.0, 1.0) * 255.0)
		bytes[i * 2 + 1] = 0
	for l in _lakes:
		# 호수 둘레의 칸
		for q in l.pts:
			var R := float(l.w) + 5.0
			for j in range(maxi(0, int((q.y - R + H * 0.5) / H * (cz - 1))), mini(cz, int((q.y + R + H * 0.5) / H * (cz - 1)) + 2)):
				for k in range(maxi(0, int((q.x - R + W * 0.5) / W * (cx - 1))), mini(cx, int((q.x + R + W * 0.5) / W * (cx - 1)) + 2)):
					bytes[(j * cx + k) * 2 + 1] = 255
	var tex := ImageTexture.create_from_image(Image.create_from_data(cx, cz, false, Image.FORMAT_RG8, bytes))
	_shore_tex = tex
	var step := 3
	var vs := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for j in range(0, cz - 1, step):
		for i in range(0, cx - 1, step):
			var i1 := mini(i + step, cx - 1)
			var j1 := mini(j + step, cz - 1)
			var low := 1e9
			for q in [j * cx + i, j * cx + i1, j1 * cx + i, j1 * cx + i1, (j + j1) / 2 * cx + (i + i1) / 2]:
				low = minf(low, _shore[q])
			if low > 3.2:
				continue
			var b := vs.size()
			for e in [[i, j], [i1, j], [i1, j1], [i, j1]]:
				var q := Vector2(e[0] / (cx - 1.0), e[1] / (cz - 1.0))
				vs.append(Vector3((q.x - 0.5) * W, WATER_Y - 0.17, (q.y - 0.5) * H))
				uv.append(q)
			ix.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
	if vs.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	sea_mat = ShaderMaterial.new()
	sea_mat.shader = load("res://src/map3d/sea.gdshader")
	sea_mat.set_shader_parameter("shore_tex", tex)
	sea_mat.set_shader_parameter("shore_r", SEA_R)
	sea_mat.set_shader_parameter("board", Vector2(W, H))
	mi.material_override = sea_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_sails()


## 바다와 큰 호수에 뜬 돛배 몇 척
func _sails() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var at := []
	var tries := 0
	while at.size() < 11 and tries < 4000:
		tries += 1
		var p := Vector2(rng.randf_range(-W * 0.5 + 12.0, W * 0.5 - 12.0), rng.randf_range(-H * 0.5 + 12.0, H * 0.5 - 12.0))
		var d := shore(p.x, p.y)
		if d > -2.2 or d < -13.5:
			continue
		var ok := true
		for q in at:
			if (q as Vector2).distance_to(p) < 15.0:
				ok = false
		if ok:
			at.append(p)
	var mesh := _boat_mesh()
	for p in at:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = kit_material()
		mi.position = Vector3(p.x, WATER_Y, p.y)
		mi.rotation.y = rng.randf_range(-0.5, 0.5) + (PI if rng.randf() < 0.5 else 0.0)
		mi.scale = Vector3.ONE * 1.35
		add_child(mi)


## 옛 진나라의 긴 성(長城): 산등을 타고 가는 낮은 흙벽과 봉화대
func _make_long_wall() -> void:
	for l in w.scen.get("map", {}).get("wall", []):
		var pts := _smooth((l as Array).map(func(p): return _xz(p)), 1.5)
		var k := Kit.new()
		var run := 0.0
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var d := b - a
			var mid := (a + b) * 0.5
			var y := height(mid.x, mid.y)
			if y < 0.1:
				continue
			run += d.length()
			k.at(Vector3(mid.x, minf(height(a.x, a.y), height(b.x, b.y)) - 0.12, mid.y), atan2(-d.y, d.x))
			k.box(Vector3.ZERO, Vector3(d.length() + 0.12, 0.62, 0.34), Kit.EARTH.darkened(0.04), 1.0, Kit.EARTH.lightened(0.16))
			for sd in [-1.0, 1.0]:
				k.box(Vector3(0, 0.62, sd * 0.14), Vector3(d.length() * 0.42, 0.13, 0.07), Kit.EARTH.lightened(0.05))
			if run >= 7.0:
				run = 0.0
				k.box(Vector3.ZERO, Vector3(0.9, 1.25, 0.9), Kit.EARTH, 0.80, Kit.EARTH.lightened(0.16))
				k.box(Vector3(0, 1.25, 0), Vector3(0.5, 0.34, 0.5), Kit.PLASTER)
				k.hip_roof(Vector3(0, 1.59, 0), 0.5, 0.5, 0.30, Kit.TILE, 0.16, 0.02, false)
		k.home()
		if k.v.is_empty():
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = k.mesh()
		mi.material_override = kit_material()
		add_child(mi)


## 강마다 풀린 황토(1 = 누런 강). 황토 고원을 지나온 물일수록 누렇다
const SILT := {"황하": 0.92, "위수": 0.66, "낙수(관중)": 0.60, "분수": 0.50, "장수": 0.46, "호타수": 0.34, "제수": 0.30, "홍구": 0.42, "역수": 0.18, "회수": 0.14, "한수": 0.06, "장강": 0.10}

## 강물: 줄기를 따라 놓은 띠(UV.y = 흐르는 방향 거리)
func _make_water() -> void:
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://src/map3d/water.gdshader")
	water_mat.set_shader_parameter("half_board", Vector2(W, H) * 0.5)
	water_mat.set_shader_parameter("south_room", 0.0 if big() else 6.5)
	if _shore_tex != null:
		water_mat.set_shader_parameter("shore_tex", _shore_tex)
		water_mat.set_shader_parameter("shore_r", SEA_R)
		water_mat.set_shader_parameter("board", Vector2(W, H))
		water_mat.set_shader_parameter("sea_k", 1.0)
	var level := WATER_Y
	# 물길이 만나는 곳에서 두 물이 같은 높이로 겹치면 가로줄이 번쩍인다: 큰 강이 위로 가게 조금씩 낮춘다
	var order := _rivers.duplicate()
	if big():
		order.sort_custom(func(a, b): return float(a.w) > float(b.w))
	for r in order:
		level -= 0.006
		var pts: PackedVector2Array = r.pts
		var into := _mouths(r) if big() else []
		var vs := PackedVector3Array()
		var uv := PackedVector2Array()
		var open := PackedVector2Array()          # 물길이 드나드는 물가(왼쪽·오른쪽): 먹선을 긋지 않는다
		var ix := PackedInt32Array()
		var mud := PackedColorArray()             # water.gdshader의 mud: 황토 · 굽이 · 너비
		var silt: float = SILT.get(r.name, 0.08)
		var run := 0.0
		for i in pts.size():
			var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
			var nn := d.orthogonal()
			if i > 0:
				run += pts[i].distance_to(pts[i - 1])
			var hw: float = r.ws[i] + 1.0
			if big() and float(r.ws[i]) < float(r.w) - 0.02:
				var full := clampf((float(r.ws[i]) + 0.35) / (float(r.w) + 0.35), 0.0, 1.0)
				hw = lerpf(maxf(0.0, float(r.ws[i])) * 1.15, hw, smoothstep(0.55, 1.0, full))
			vs.append(Vector3(pts[i].x + nn.x * hw, level, pts[i].y + nn.y * hw))
			vs.append(Vector3(pts[i].x - nn.x * hw, level, pts[i].y - nn.y * hw))
			var gate := Vector2(_mouth_at(pts[i] + nn * r.ws[i], into), _mouth_at(pts[i] - nn * r.ws[i], into))
			open.append(gate)
			open.append(gate)
			uv.append(Vector2(0.0, run))
			uv.append(Vector2(1.0, run))
			# 굽이: 몇 걸음 앞뒤의 방향이 얼마나 도는가. nn 쪽(a = 0)으로 돌면 그쪽이 안쪽이다
			var q := maxi(1, int(4.0 / maxf(0.5, pts[0].distance_to(pts[1]))))
			var a0 := pts[i] - pts[maxi(i - q, 0)]
			var a1 := pts[mini(i + q, pts.size() - 1)] - pts[i]
			var bend := a0.angle_to(a1) if a0.length() > 0.1 and a1.length() > 0.1 else 0.0
			var c := Color(silt, clampf(0.5 + (0.5 if nn.dot(a1.normalized() - a0.normalized()) > 0.0 else -0.5) * minf(absf(bend) * 1.5, 1.0), 0.0, 1.0), smoothstep(0.45, 1.1, float(r.w)))
			mud.append(c)
			mud.append(c)
			if i > 0:
				var b := i * 2
				ix.append_array([b - 2, b - 1, b, b - 1, b + 1, b])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = vs
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = open
		arr[Mesh.ARRAY_COLOR] = mud
		arr[Mesh.ARRAY_INDEX] = ix
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = water_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## 이 강으로 드나드는 다른 물길의 끝: [끝점, 그 물길, 너비]
func _mouths(r: Dictionary) -> Array:
	var out := []
	for o in _rivers:
		if o == r or float(o.w) > float(r.w):
			continue
		for e in [o.pts[0], o.pts[-1]]:
			if _dist_line(e, r.pts) < float(r.w) + 1.6:
				out.append([e, o.pts, float(o.w)])
	return out


func _mouth_at(p: Vector2, into: Array) -> float:
	var k := 0.0
	for m in into:
		if p.distance_to(m[0]) < 9.0:
			k = maxf(k, 1.0 - smoothstep(float(m[2]) * 0.9 + 0.3, float(m[2]) + 1.7, _dist_line(p, m[1])))
	return k


# ---------- 길 ----------
func _make_roads() -> void:
	for r in _roads_px:
		var n := Node3D.new()
		add_child(n)
		road_nodes[r.i] = n
		_fill_road(r, n)


## 잔도처럼 모습이 바뀌는 길을 다시 만든다
func refresh_road(i: int) -> void:
	var n: Node3D = road_nodes.get(i)
	if n == null:
		return
	for c in n.get_children():
		c.queue_free()
	for r in _roads_px:
		if r.i == i:
			_fill_road(r, n)


## 도시 안으로 파고드는 앞뒤를 잘라 낸 길
func _town_ends(pts: PackedVector2Array, a: Vector2, b: Vector2) -> PackedVector2Array:
	var mid := []
	for p in pts:
		if not _in_town(p - a) and not _in_town(p - b):
			mid.append(p)
	if mid.size() < 2:
		return pts
	for e in [[a, 0], [b, 1]]:
		var c: Vector2 = e[0]
		var first: Vector2 = mid[0] if e[1] == 0 else mid[-1]
		if first.y - c.y > 2.0:
			# 남쪽으로 나가는 길: 성문 앞 큰길 끝(0, 6.7)에서 시작
			var gate := c + Vector2(0.0, 6.7)
			var q := []
			for p in mid:
				if (p as Vector2).distance_to(gate) > 2.2 and (p as Vector2).y > gate.y - 1.0 or (p as Vector2).distance_to(c) > 9.0:
					q.append(p)
			if q.size() >= 2:
				mid = ([gate] + q) if e[1] == 0 else (q + [gate])
	return _smooth(_thin_any(mid, 3), 0.8)


static func _in_town(d: Vector2) -> bool:
	if absf(d.x) < 4.5 and d.y > -4.0 and d.y < 4.2:
		return true
	return absf(d.x) < 6.6 and d.y >= 0.0 and d.y < 6.4


static func _thin_any(a: Array, k: int) -> Array:
	var out := []
	for i in range(0, a.size(), k):
		out.append(a[i])
	if out[-1] != a[-1]:
		out.append(a[-1])
	return out


func _fill_road(r0: Dictionary, n: Node3D) -> void:
	var st: String = w.roads[r0.i].get("state", "open")
	var ra := _xz(prov_pos(w, w.roads[r0.i].a))
	var rb := _xz(prov_pos(w, w.roads[r0.i].b))
	var r := {"i": r0.i, "kind": r0.kind, "pts": _town_ends(r0.pts, ra, rb), "gate": r0.get("gate", 0.52)}
	match String(r.kind):
		"plank":
			_plank_road(r.pts, n, st == "open")
		"river":
			_boats(r.pts, n, 3)
		_:
			var wd := 0.62
			var dash := 0.0
			if r.kind == "mountain" or r.kind == "old":
				wd = 0.40
				dash = 1.0 if r.kind == "old" else 0.0
			elif r.kind == "long":
				wd = 0.7
			var ferry: bool = r.kind == "ford" or _widest(r.pts) > 0.85
			_ribbon(r.pts, n, wd, dash, ferry)
			if ferry:
				_boats(r.pts, n, 1)
			if r.kind == "pass":
				_pass_gate(r.pts, n, float(r.gate))


## 이 길이 건너는 가장 큰 강의 너비(황하·장강·회수는 다리를 놓지 못해 배로 건넌다)
func _widest(pts: PackedVector2Array) -> float:
	var best := 0.0
	if not big():
		return best
	for r in _rivers:
		if float(r.w) <= best:
			continue
		for i in range(0, r.pts.size(), 2):
			var p: Vector2 = r.pts[i]
			if _dist_line(p, pts) < 1.1 and height(p.x, p.y) < WATER_Y:
				best = float(r.w)
				break
	return best


## 관문(함곡관): 길을 가로막은 성벽과 문루
func _pass_gate(pts: PackedVector2Array, n: Node3D, at: float) -> void:
	var i := int(pts.size() * at)
	var c := pts[i]
	var d := (pts[mini(i + 2, pts.size() - 1)] - pts[maxi(i - 2, 0)]).normalized()
	var k := Kit.new()
	k.wall_run(Vector3(-15.0, 0, 0), Vector3(-4.8, 0, 0), 3)
	k.wall_run(Vector3(4.8, 0, 0), Vector3(15.0, 0, 0), 3)
	k.gate(3, Color(0.36, 0.33, 0.30))
	var mi := MeshInstance3D.new()
	mi.mesh = k.mesh()
	mi.material_override = kit_material()
	mi.position = Vector3(c.x, height(c.x, c.y) + 0.02, c.y)
	mi.scale = Vector3.ONE * 0.17
	mi.rotation.y = atan2(d.x, d.y)
	n.add_child(mi)


## 나무다리: 통나무 기둥을 두 줄로 박고 널을 깐다(위수의 다리처럼 — 진·한의 다리는 나무 들보였다)
func _bridges(fine: PackedVector2Array, over: PackedFloat32Array, n: Node3D, wd: float) -> void:
	var k := Kit.new()
	var any := false
	var i := 0
	while i < fine.size():
		if over[i] < 0.39:
			i += 1
			continue
		var a := i
		while i < fine.size() and over[i] >= 0.39:
			i += 1
		var b := i - 1
		if b - a < 3:
			continue
		any = true
		var pts := _smooth(Array(fine.slice(a, b + 1)), 0.34)
		var ya := maxf(height(fine[a].x, fine[a].y), WATER_Y) + 0.10
		var yb := maxf(height(fine[b].x, fine[b].y), WATER_Y) + 0.10
		var m := pts.size()
		for j in m - 1:
			var t := float(j) / (m - 1)
			var p := pts[j]
			var d := (pts[j + 1] - p).normalized()
			# 가운데가 조금 솟은 다리
			var y := lerpf(ya, yb, t) + sin(PI * t) * 0.30
			y = maxf(y, WATER_Y + 0.42 * clampf(sin(PI * t) * 2.2, 0.0, 1.0))
			k.at(Vector3(p.x, y, p.y), atan2(-d.y, d.x))
			k.box(Vector3.ZERO, Vector3(0.30, 0.07, wd + 0.30), Kit.TIMBER_L.darkened(0.05 + 0.10 * (j % 3)))
			if j % 4 == 2:
				for s in [-1.0, 1.0]:
					k.box(Vector3(0, -1.15, s * (wd * 0.5 + 0.10)), Vector3(0.10, 1.62, 0.10), Kit.TIMBER)
				k.box(Vector3(0, -0.12, 0), Vector3(0.10, 0.10, wd + 0.42), Kit.TIMBER)
			for s in [-1.0, 1.0]:
				k.box(Vector3(0, 0.36, s * (wd * 0.5 + 0.10)), Vector3(0.36, 0.05, 0.05), Kit.TIMBER)
	k.home()
	if any:
		var mi := MeshInstance3D.new()
		mi.mesh = k.mesh()
		mi.material_override = kit_material()
		n.add_child(mi)


## 나루: 길이 물가에서 끝나고, 널을 깐 선착장이 물로 조금 나온다
func _landings(fine: PackedVector2Array, over: PackedFloat32Array, n: Node3D, wd: float) -> void:
	var k := Kit.new()
	var any := false
	for i in range(1, fine.size() - 1):
		var into := 0
		if over[i] >= 0.99 and over[i - 1] < 0.99:
			into = 1
		elif over[i] >= 0.99 and over[i + 1] < 0.99:
			into = -1
		if into == 0:
			continue
		any = true
		var p := fine[i - into]
		var d := (fine[i + into] - fine[i - into]).normalized() if i - into >= 0 and i + into < fine.size() else Vector2.RIGHT
		var y := maxf(height(p.x, p.y), WATER_Y + 0.12) + 0.10
		k.at(Vector3(p.x, y, p.y), atan2(-d.y, d.x))
		for j in 7:
			k.box(Vector3(j * 0.30, 0, 0), Vector3(0.27, 0.07, wd + 0.35), Kit.TIMBER_L.darkened(0.05 + 0.10 * (j % 3)))
		for s in [-1.0, 1.0]:
			for q in [0.5, 1.8]:
				k.box(Vector3(q, -1.0, s * (wd * 0.5 + 0.14)), Vector3(0.11, 1.45, 0.11), Kit.TIMBER)
	k.home()
	if any:
		var mi := MeshInstance3D.new()
		mi.mesh = k.mesh()
		mi.material_override = kit_material()
		n.add_child(mi)


func _ribbon(pts: PackedVector2Array, n: Node3D, wd: float, dash: float, ferry := false) -> void:
	var fine := _smooth(Array(pts), 0.8) if pts.size() < 200 else pts
	var vs := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	var run := 0.0
	var L := fine.size()
	# 물을 건너는 마디: 나루(ferry)면 길을 끊고, 작은 강이면 나무다리를 놓는다
	var over := PackedFloat32Array()
	over.resize(L)
	over.fill(0.0)
	if big():
		for i in L:
			if height(fine[i].x, fine[i].y) < WATER_Y + 0.14 and shore(fine[i].x, fine[i].y) > 2.0:
				for q in range(maxi(0, i - 2), mini(L, i + 3)):
					over[q] = maxf(over[q], 1.0 - 0.3 * absf(q - i))
	var wet := false
	for i in fine.size():
		var d := (fine[mini(i + 1, fine.size() - 1)] - fine[maxi(i - 1, 0)]).normalized()
		var nn := d.orthogonal() * wd * 0.5
		if over[i] >= 0.99:
			if i > 0:
				run += fine[i].distance_to(fine[i - 1])
			wet = true
			continue
		if i > 0:
			run += fine[i].distance_to(fine[i - 1])
		var a := fine[i] + nn
		var b := fine[i] - nn
		var y := maxf(height(fine[i].x, fine[i].y), WATER_Y - 0.4) + 0.10
		vs.append(Vector3(a.x, maxf(y, height(a.x, a.y) + 0.05), a.y))
		vs.append(Vector3(b.x, maxf(y, height(b.x, b.y) + 0.05), b.y))
		uv.append(Vector2(0.0, run))
		uv.append(Vector2(1.0, run))
		if vs.size() > 2 and not wet:
			var q := vs.size() - 2
			ix.append_array([q - 2, q - 1, q, q - 1, q + 1, q])
		wet = false
	if ferry:
		_landings(fine, over, n, wd)
	else:
		_bridges(fine, over, n, wd)
	if ix.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	var rm := ShaderMaterial.new()
	rm.shader = load("res://src/map3d/road.gdshader")
	rm.set_shader_parameter("dash", dash)
	mi.material_override = rm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)


static var _kit_mat: ShaderMaterial = null


static func kit_material() -> ShaderMaterial:
	if _kit_mat == null:
		_kit_mat = ShaderMaterial.new()
		_kit_mat.shader = load("res://src/map3d/kit.gdshader")
	return _kit_mat


## 잔도: 벼랑에 기둥을 박고 널을 얹은 길. 불타면 가운데가 끊기고 그은 기둥만 남는다.
func _plank_road(pts: PackedVector2Array, n: Node3D, open: bool) -> void:
	var k := Kit.new()
	var fine := _smooth(Array(pts), 0.55) if pts.size() < 60 else pts
	var L := fine.size()
	for i in L - 1:
		var t := float(i) / L
		var p := fine[i]
		var d := (fine[i + 1] - p).normalized()
		var yaw := atan2(-d.y, d.x)
		var y := maxf(height(p.x, p.y), 0.2) + 0.55
		var gap := not open and t > 0.28 and t < 0.74
		k.at(Vector3(p.x, y, p.y), yaw)
		if gap:
			if i % 5 == 0:
				k.box(Vector3(0, -0.8, 0.22), Vector3(0.10, 0.75 + 0.15 * (i % 3), 0.10), Color(0.10, 0.09, 0.08))
			continue
		k.box(Vector3(0, 0, 0), Vector3(0.36, 0.07, 0.66), Kit.TIMBER_L.darkened(0.12 * (i % 3)))
		if i % 3 == 0:
			for s in [-0.3, 0.3]:
				k.box(Vector3(0, -0.8, s), Vector3(0.08, 1.15, 0.08), Kit.TIMBER)
			k.box(Vector3(0, 0.3, 0.32), Vector3(1.7, 0.05, 0.05), Kit.TIMBER)
	k.home()
	var mi := MeshInstance3D.new()
	mi.mesh = k.mesh()
	mi.material_override = kit_material()
	n.add_child(mi)


## 나룻배: 길이 강을 건너는 곳(물이 가장 가까운 곳)에
func _boats(pts: PackedVector2Array, n: Node3D, count: int) -> void:
	var spots := []
	for r in _rivers:
		for p in r.pts:
			var d: float = _dist_line(p, pts)
			if d < 2.5:
				spots.append([d, p, r])
	spots.sort_custom(func(a, b): return a[0] < b[0])
	var used := []
	for s in spots:
		if used.size() >= count:
			break
		var ok := true
		for u in used:
			if u.distance_to(s[1]) < 5.0:
				ok = false
		if not ok:
			continue
		used.append(s[1])
		var mi := MeshInstance3D.new()
		mi.mesh = _boat_mesh()
		mi.material_override = kit_material()
		mi.position = Vector3(s[1].x, WATER_Y, s[1].y)
		mi.rotation.y = used.size() * 1.3
		n.add_child(mi)


static func _boat_mesh() -> ArrayMesh:
	var k := Kit.new()
	k.box(Vector3(0, -0.05, 0), Vector3(1.5, 0.22, 0.5), Kit.TIMBER, 1.0, Kit.TIMBER_L.darkened(0.2))
	k.box(Vector3(0.85, 0.02, 0), Vector3(0.4, 0.26, 0.34), Kit.TIMBER)
	k.box(Vector3(-0.85, 0.02, 0), Vector3(0.4, 0.26, 0.34), Kit.TIMBER)
	k.box(Vector3(-0.1, 0.15, 0), Vector3(0.6, 0.32, 0.42), Kit.THATCH_D, 0.7)
	k.box(Vector3(0.4, 0.1, 0), Vector3(0.04, 1.3, 0.04), Kit.TIMBER)
	k.quad(Vector3(0.42, 1.35, 0), Vector3(1.0, 1.3, 0.1), Vector3(1.0, 0.55, 0.1), Vector3(0.42, 0.5, 0), Kit.CLOTH)
	k.quad(Vector3(1.0, 1.3, 0.09), Vector3(0.42, 1.35, -0.01), Vector3(0.42, 0.5, -0.01), Vector3(1.0, 0.55, 0.09), Kit.CLOTH.darkened(0.1))
	return k.mesh()


# ---------- 숲 ----------
## 숲은 바둑판처럼 나눈 묶음(TILE)으로 심는다: 화면 밖의 묶음은 그리지 않고, 멀리서는 덩이 하나짜리 나무로 바뀐다
const TILE := 54.0
const TREE_FAR := 175.0


func _make_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var dens := FastNoiseLite.new()
	dens.seed = 31
	dens.frequency = 0.075 if not big() else 0.050
	dens.fractal_octaves = 5 if not big() else 4
	var pine := {}                  # 묶음 → [Transform3D…]
	var leaf := {}
	var count := 0
	var cities := []
	var sights := []                # 명물이 선 땅(지도 자리로)
	for pid in w.provs:
		var c0 := _xz(prov_pos(w, pid))
		cities.append(c0)
		for r in Sight.blocks(Sight.model_of(w, pid), Sight.spot(w, pid)):
			# 앞쪽(보는 쪽)은 나무가 명물을 가리지 않게 더 비운다
			sights.append(Rect2(c0 + r.position * CityModel.SC, r.size * CityModel.SC + Vector2(0, 2.0)).grow(0.8))
	var area := W * H / (OLD.x * OLD.y)
	var want := int(3400 * area) if not big() else 9600
	var tries := 0
	while count < want and tries < 26000 * area:
		tries += 1
		var x := rng.randf_range(-W * 0.5 + 6.0, W * 0.5 - 6.0)
		var z := rng.randf_range(-H * 0.5 + 6.0, H * 0.5 - 6.0)
		var m := _sample(mount, x, z)
		var h := height(x, z)
		if h < 0.15 or m > 0.92:
			continue
		var dd := 0.5 + 0.5 * dens.get_noise_2d(x, z)
		# 숲은 뭉쳐서 — 산기슭에 빽빽하고 들에는 드문드문
		var clump := smoothstep(0.52, 0.66, dd) if not big() else smoothstep(0.57, 0.68, dd)
		var p := clump * (0.35 + 0.65 * smoothstep(0.02, 0.18, m)) + 0.10 * m
		if big():
			# 산기슭의 숲은 짙게, 들의 홀로 선 나무는 드물게
			p = clump * (0.45 + 0.55 * smoothstep(0.02, 0.18, m)) + 0.30 * smoothstep(0.06, 0.22, m) * smoothstep(0.42, 0.60, dd) + 0.004
		var cl := _clime(x / W + 0.5, z / H + 0.5)
		if cl != 0.5:
			# 서북의 누런 언덕은 성글고, 강남은 우거졌다
			p *= lerpf(0.28, 1.0, cl * 2.0) if cl < 0.5 else 1.0 + 0.5 * (cl - 0.5)
		if rng.randf() > p:
			continue
		var ok := true
		for c in cities:
			if c.distance_squared_to(Vector2(x, z)) < 62.0:
				ok = false
				break
		if ok:
			for r in sights:
				if (r as Rect2).has_point(Vector2(x, z)):
					ok = false
					break
		if not ok or _sample(wet, x, z) > 0.75:
			continue
		if _road_near(Vector2(x, z), 0.9):
			continue
		var s := rng.randf_range(0.62, 1.15)
		var tr := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.85, 1.2), s)), Vector3(x, h - 0.05, z))
		var into: Dictionary = pine if m > 0.12 or rng.randf() < 0.3 else leaf
		var key := Vector2i(int((x + W * 0.5) / TILE), int((z + H * 0.5) / TILE)) if big() else Vector2i.ZERO
		if not into.has(key):
			into[key] = []
		into[key].append(tr)
		count += 1
	for key in pine:
		_tree_batch(pine[key], _pine_mesh(), 0.0, _pine_far())
	for key in leaf:
		_tree_batch(leaf[key], _leaf_mesh(), 1.0, _leaf_far())


var _lanes: Dictionary = {}          # 길의 마디를 5칸 눈금에 나눠 담은 것


func _road_near(p: Vector2, r: float) -> bool:
	if _lanes.is_empty():
		for l in _roads_px:
			var t := _thin(l.pts, 3)
			for i in t.size() - 1:
				var a := t[i].min(t[i + 1]) - Vector2(1.5, 1.5)
				var b := t[i].max(t[i + 1]) + Vector2(1.5, 1.5)
				for gx in range(int(floorf(a.x / 5.0)), int(floorf(b.x / 5.0)) + 1):
					for gz in range(int(floorf(a.y / 5.0)), int(floorf(b.y / 5.0)) + 1):
						var key := Vector2i(gx, gz)
						if not _lanes.has(key):
							_lanes[key] = []
						_lanes[key].append([t[i], t[i + 1]])
	for e in _lanes.get(Vector2i(int(floorf(p.x / 5.0)), int(floorf(p.y / 5.0))), []):
		if Geometry2D.get_closest_point_to_segment(p, e[0], e[1]).distance_to(p) < r:
			return true
	return false


func _tree_batch(list: Array, mesh: Mesh, deciduous: float, far_mesh: Mesh) -> void:
	var mid := Vector3.ZERO
	for t in list:
		mid += t.origin / list.size()
	mid.y = 0.0
	var tm := ShaderMaterial.new()
	tm.shader = load("res://src/map3d/tree.gdshader")
	tm.set_shader_parameter("deciduous", deciduous)
	for k in (2 if big() else 1):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh if k == 0 else far_mesh
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, (list[i] as Transform3D).translated(-mid))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = tm
		mi.position = mid
		if big():
			if k == 0:
				mi.visibility_range_end = TREE_FAR
			else:
				mi.visibility_range_begin = TREE_FAR
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## 먼 나무: 소나무는 층이 진 뿔 둘, 넓은잎나무는 덩이 하나(둘 다 세모 스물 남짓)
static func _pine_far() -> ArrayMesh:
	var k := Kit.new()
	for e in [[0.20, 0.56, 0.62, 0.0], [0.62, 0.40, 0.66, 0.6]]:
		var n := 6
		for i in n:
			var a0 := TAU * i / n + float(e[3])
			var a1 := TAU * (i + 1) / n + float(e[3])
			var y0: float = e[0]
			var r: float = e[1]
			k.tri(Vector3(0, y0 + float(e[2]), 0), Vector3(cos(a0) * r, y0, sin(a0) * r), Vector3(cos(a1) * r, y0, sin(a1) * r), Color(0.20, 0.29, 0.23).lightened(0.05 * (i % 2)), 1.0)
	return k.mesh()


static func _leaf_far() -> ArrayMesh:
	var k := Kit.new()
	k.blob(Vector3(0.0, 0.76, 0.0), 0.50, 0.92, Color(0.38, 0.46, 0.25), 11, 1.0, 5, 3)
	return k.mesh()


## 소나무: 굽은 줄기에 납작한 솔잎 덩이를 층층이(옛 산수화의 소나무)
static func _pine_mesh() -> ArrayMesh:
	var k := Kit.new()
	k.cyl(Vector3.ZERO, 0.075, 0.55, Kit.TIMBER.darkened(0.2), 5, 0.8)
	k.cyl(Vector3(0.05, 0.5, 0.02), 0.055, 0.6, Kit.TIMBER.darkened(0.2), 5, 0.6)
	k.blob(Vector3(-0.10, 0.62, 0.05), 0.50, 0.42, Color(0.18, 0.27, 0.22), 3)
	k.blob(Vector3(0.14, 0.92, -0.05), 0.42, 0.44, Color(0.20, 0.30, 0.24), 5)
	k.blob(Vector3(0.0, 1.20, 0.02), 0.28, 0.55, Color(0.23, 0.33, 0.26), 7)
	return k.mesh()


## 넓은잎나무: 잎 덩이 셋
static func _leaf_mesh() -> ArrayMesh:
	var k := Kit.new()
	k.cyl(Vector3.ZERO, 0.07, 0.6, Kit.TIMBER, 5, 0.8)
	k.blob(Vector3(-0.14, 0.66, 0.06), 0.36, 0.86, Color(0.36, 0.44, 0.24), 11)
	k.blob(Vector3(0.18, 0.74, -0.06), 0.33, 0.88, Color(0.38, 0.46, 0.25), 13)
	k.blob(Vector3(0.02, 0.98, 0.04), 0.31, 0.84, Color(0.41, 0.49, 0.27), 17)
	return k.mesh()
