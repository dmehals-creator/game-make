class_name MapTerrain
extends Node3D
## 천하 지도의 땅: 시나리오 자료(map.ridges·rivers, 땅 자리, 길)로 높낮이를 만들고 강·길·숲을 얹는다.
## 좌표: 시나리오의 pos(0~1) → 세계 (x, z). 가로 W, 세로 H. 땅 높이는 height(x, z).

const W := 160.0
const H := 116.0
const GX := 201
const GZ := 146
const CITY_R := 7.8       # 도시 터(평평한 곳) 반지름
const WATER_Y := -0.28

var w: World
var hmap := PackedFloat32Array()
var mount := PackedFloat32Array()   # 산 정도(0~1)
var wet := PackedFloat32Array()     # 강가(0~1)
var mat: ShaderMaterial
var water_mat: ShaderMaterial
var road_nodes := {}                # 길 번호 → 마디(잔도처럼 바뀌는 길)
var _rivers: Array = []             # [{pts: PackedVector2Array, w}]
var _roads_px: Array = []           # [{a, b, kind, pts}]
static var _cache := {}


## 땅 자리는 저장 파일이 아니라 시나리오에서 읽는다(지도를 고쳐도 예전 저장이 맞게 보이도록)
static func prov_pos(world: World, pid: String) -> Array:
	return world.scen.get("provinces", {}).get(pid, {}).get("pos", world.provs[pid].pos)


static func pos3(p) -> Vector3:
	return Vector3((float(p[0]) - 0.5) * W, 0.0, (float(p[1]) - 0.5) * H)


func build(world: World) -> void:
	w = world
	_prepare_lines()
	var key: String = w.scen.get("id", "")
	if _cache.get("key", "") == key:
		hmap = _cache.h
		mount = _cache.m
		wet = _cache.w
	else:
		_make_height()
		_cache = {"key": key, "h": hmap, "m": mount, "w": wet}
	_make_mesh()
	_make_water()
	_make_roads()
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
	_rivers.clear()
	for r in w.scen.get("map", {}).get("rivers", []):
		var pts := []
		for p in r.pts:
			pts.append(_xz(p))
		_rivers.append({"pts": _smooth(pts, 2.0), "w": float(r.get("w", 1.0)), "name": r.get("name", "")})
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
		_roads_px.append({"i": i, "kind": r.kind, "pts": _smooth(pts, 1.0)})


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
## 성긴 격자에서 산줄기·강·길·도시까지의 거리로 틀을 잡고, 고운 격자에서 잡음으로 산을 세운다.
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
	var cities := []
	for pid in w.provs:
		cities.append(_xz(prov_pos(w, pid)))
	var ridges := []
	for r in w.scen.get("map", {}).get("ridges", []):
		var pts := []
		for p in r.pts:
			pts.append(_xz(p))
		ridges.append({"pts": _smooth(pts, 5.0), "w": float(r.w), "h": float(r.h), "rough": float(r.get("rough", 1.0))})
	var lanes := []
	for r in _roads_px:
		lanes.append(_smooth(Array(r.pts), 4.0) if r.pts.size() < 6 else _thin(r.pts, 4))
	var rivers := []
	for r in _rivers:
		var tw := PackedFloat32Array()
		for i in range(0, r.ws.size(), 2):
			tw.append(r.ws[i])
		if (r.ws.size() - 1) % 2 != 0:
			tw.append(r.ws[-1])
		rivers.append({"pts": _thin(r.pts, 2), "ws": tw})
	# 성긴 틀(1/2 간격)
	var cx := (GX + 1) / 2
	var cz := (GZ + 1) / 2
	var amp := PackedFloat32Array()
	var flat := PackedFloat32Array()
	var rv := PackedFloat32Array()
	var rgh := PackedFloat32Array()
	var near := PackedInt32Array()          # 가장 가까운 강의 번호
	for a in [amp, flat, rv, rgh]:
		a.resize(cx * cz)
	near.resize(cx * cz)
	for j in cz:
		for i in cx:
			var p := Vector2(-W * 0.5 + W * (i * 2) / (GX - 1.0), -H * 0.5 + H * (j * 2) / (GZ - 1.0))
			var a := 0.0
			var ro := 0.0
			for r in ridges:
				var d: float = _dist_line(p, r.pts) / float(r.w)
				if d < 2.4:
					var k: float = exp(-d * d)
					a = maxf(a, r.h * k)
					ro = maxf(ro, r.rough * k)
			# 도시 터와 길, 강가는 평평하게
			var f := 1.0
			for c in cities:
				f = minf(f, smoothstep(CITY_R, CITY_R + 5.5, p.distance_to(c)))
			for l in lanes:
				f = minf(f, 0.30 + 0.70 * smoothstep(0.4, 4.2, _dist_line(p, l)))
			var dr := 1e9
			var who := 0
			for q in rivers.size():
				var dq := _gap_river(p, rivers[q].pts, rivers[q].ws)
				if dq < dr:
					dr = dq
					who = q
			near[j * cx + i] = who
			f = minf(f, smoothstep(0.6, 6.0, dr))
			var id := j * cx + i
			amp[id] = a
			flat[id] = f
			rv[id] = dr
			rgh[id] = ro
	hmap.resize(GX * GZ)
	mount.resize(GX * GZ)
	wet.resize(GX * GZ)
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
			var x := -W * 0.5 + W * i / (GX - 1.0)
			var z := -H * 0.5 + H * j / (GZ - 1.0)
			# 가는 강은 성긴 틀 사이로 빠져 끊겨 보인다: 강가의 점은 가까운 강까지 제대로 잰다
			if dr < 2.6 and not rivers.is_empty():
				dr = 1e9
				var done := -1
				for e in [q, q + 1, q + cx, q + cx + 1]:
					var who: int = near[e]
					if who != done:
						done = who
						dr = minf(dr, _gap_river(Vector2(x, z), rivers[who].pts, rivers[who].ws))
			var rd := clampf(0.5 + 0.5 * n.get_noise_2d(x, z), 0.0, 1.0)
			var m := a * f * (0.18 + 0.95 * pow(rd, 1.7))
			var h := 0.32 + 0.30 * f * (0.5 + 0.5 * soft.get_noise_2d(x, z)) + m
			# 강바닥
			if dr < 1.2:
				h = lerpf(-0.95, h, smoothstep(-0.55, 1.2, dr))
			var id := j * GX + i
			hmap[id] = h
			mount[id] = clampf(m / 4.5, 0.0, 1.0)
			wet[id] = 1.0 - smoothstep(0.2, 3.0, dr)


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
			cs[q] = Color(mount[q], wet[q], clampf(bump, 0.0, 1.0), 1.0)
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
	mi.material_override = mat
	add_child(mi)


## 강물: 줄기를 따라 놓은 띠(UV.y = 흐르는 방향 거리)
func _make_water() -> void:
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://src/map3d/water.gdshader")
	var level := WATER_Y
	for r in _rivers:
		# 물길이 만나는 곳에서 두 물이 같은 높이로 겹치면 가로줄이 번쩍인다: 자료에 먼저 적힌 큰 강이 위로 가게 조금씩 낮춘다
		level -= 0.006
		var pts: PackedVector2Array = r.pts
		var vs := PackedVector3Array()
		var uv := PackedVector2Array()
		var ix := PackedInt32Array()
		var run := 0.0
		for i in pts.size():
			var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
			var nn := d.orthogonal()
			if i > 0:
				run += pts[i].distance_to(pts[i - 1])
			var hw: float = r.ws[i] + 1.0
			vs.append(Vector3(pts[i].x + nn.x * hw, level, pts[i].y + nn.y * hw))
			vs.append(Vector3(pts[i].x - nn.x * hw, level, pts[i].y - nn.y * hw))
			uv.append(Vector2(0.0, run))
			uv.append(Vector2(1.0, run))
			if i > 0:
				var b := i * 2
				ix.append_array([b - 2, b - 1, b, b - 1, b + 1, b])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = vs
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_INDEX] = ix
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = water_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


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
	var r := {"i": r0.i, "kind": r0.kind, "pts": _town_ends(r0.pts, ra, rb)}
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
			_ribbon(r.pts, n, wd, dash)
			if r.kind == "ford":
				_boats(r.pts, n, 1)
			elif r.kind == "pass":
				_pass_gate(r.pts, n)


## 관문(함곡관): 길을 가로막은 성벽과 문루
func _pass_gate(pts: PackedVector2Array, n: Node3D) -> void:
	var i := int(pts.size() * 0.52)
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


func _ribbon(pts: PackedVector2Array, n: Node3D, wd: float, dash: float) -> void:
	var fine := _smooth(Array(pts), 0.8) if pts.size() < 200 else pts
	var vs := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	var run := 0.0
	for i in fine.size():
		var d := (fine[mini(i + 1, fine.size() - 1)] - fine[maxi(i - 1, 0)]).normalized()
		var nn := d.orthogonal() * wd * 0.5
		if i > 0:
			run += fine[i].distance_to(fine[i - 1])
		var a := fine[i] + nn
		var b := fine[i] - nn
		var y := maxf(height(fine[i].x, fine[i].y), WATER_Y - 0.4) + 0.10
		vs.append(Vector3(a.x, maxf(y, height(a.x, a.y) + 0.05), a.y))
		vs.append(Vector3(b.x, maxf(y, height(b.x, b.y) + 0.05), b.y))
		uv.append(Vector2(0.0, run))
		uv.append(Vector2(1.0, run))
		if i > 0:
			var q := i * 2
			ix.append_array([q - 2, q - 1, q, q - 1, q + 1, q])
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
func _make_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var dens := FastNoiseLite.new()
	dens.seed = 31
	dens.frequency = 0.075
	var pine := []
	var leaf := []
	var cities := []
	var sights := []                # 명물이 선 땅(지도 자리로)
	for pid in w.provs:
		var c0 := _xz(prov_pos(w, pid))
		cities.append(c0)
		for r in Sight.blocks(Sight.model_of(w, pid), Sight.spot(w, pid)):
			# 앞쪽(보는 쪽)은 나무가 명물을 가리지 않게 더 비운다
			sights.append(Rect2(c0 + r.position * CityModel.SC, r.size * CityModel.SC + Vector2(0, 2.0)).grow(0.8))
	var tries := 0
	while pine.size() + leaf.size() < 3400 and tries < 26000:
		tries += 1
		var x := rng.randf_range(-W * 0.5 + 6.0, W * 0.5 - 6.0)
		var z := rng.randf_range(-H * 0.5 + 6.0, H * 0.5 - 6.0)
		var m := _sample(mount, x, z)
		var h := height(x, z)
		if h < 0.15 or m > 0.92:
			continue
		var dd := 0.5 + 0.5 * dens.get_noise_2d(x, z)
		# 숲은 뭉쳐서 — 산기슭에 빽빽하고 들에는 드문드문
		var clump := smoothstep(0.52, 0.66, dd)
		var p := clump * (0.35 + 0.65 * smoothstep(0.02, 0.18, m)) + 0.10 * m
		if rng.randf() > p:
			continue
		var ok := true
		for c in cities:
			if c.distance_squared_to(Vector2(x, z)) < 62.0:
				ok = false
				break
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
		if m > 0.12 or rng.randf() < 0.3:
			pine.append(tr)
		else:
			leaf.append(tr)
	_tree_batch(pine, _pine_mesh(), 0.0)
	_tree_batch(leaf, _leaf_mesh(), 1.0)


var _lane_cache: Array = []


func _road_near(p: Vector2, r: float) -> bool:
	if _lane_cache.is_empty():
		for l in _roads_px:
			_lane_cache.append(_thin(l.pts, 3))
	for l in _lane_cache:
		if _dist_line(p, l) < r:
			return true
	return false


func _tree_batch(list: Array, mesh: Mesh, deciduous: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var tm := ShaderMaterial.new()
	tm.shader = load("res://src/map3d/tree.gdshader")
	tm.set_shader_parameter("deciduous", deciduous)
	mi.material_override = tm
	add_child(mi)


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
