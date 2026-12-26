class_name Sight
extends RefCounted
## 도시의 명물: 원전에 이름이 남은 곳을 도시 곁에 하나씩 세운다(오창 · 염지 · 희마대 …).
## 어느 땅에 무엇이 있는지, 무슨 덕을 보는지는 시나리오 자료 provinces.<땅>.sight에 있고(규칙은 rules.gd의 sight_*),
## 여기는 그 모습만 만든다. 집과 같은 재료(Kit)로 쌓고, 물은 강물과 같은 셰이더를 쓴다. 단위는 미터.

## 모형마다: 자리(성 한가운데에서, 앞이 +z), 차지하는 반너비·반깊이, 이름표를 띄울 높이
const SPOTS := {
	"ochang": [Vector3(-41.0, 0, 3.0), 13.0, 13.0, 8.0],
	"cliff": [Vector3(0, 0, 0), 0.0, 0.0, 17.0],
	"palace": [Vector3(36.0, 0, 25.0), 15.0, 11.0, 12.0],
	"furnace": [Vector3(35.0, 0, 25.0), 13.0, 10.0, 10.0],
	"saltlake": [Vector3(37.0, 0, 26.0), 15.0, 12.0, 6.0],
	"rampart": [Vector3(35.0, 0, 26.0), 12.0, 11.0, 15.0],
	"terraces": [Vector3(36.0, 0, 25.0), 15.0, 11.0, 14.0],
	"springs": [Vector3(35.0, 0, 26.0), 13.0, 11.0, 8.0],
	"bazaar": [Vector3(36.0, 0, 26.0), 15.0, 12.0, 14.0],
	"moat": [Vector3(0, 0, 0), 0.0, 0.0, 9.0],
	"wharf": [Vector3(36.0, 0, 25.0), 15.0, 12.0, 9.0],
	"barns": [Vector3(35.0, 0, 25.0), 14.0, 11.0, 9.0],
	"altar": [Vector3(34.0, 0, 25.0), 12.0, 11.0, 13.0],
	"racetower": [Vector3(35.0, 0, 25.0), 14.0, 12.0, 17.0],
	"bridge": [Vector3(36.0, 0, 25.0), 15.0, 12.0, 8.0],
}

const WATER := Color(0.40, 0.58, 0.64)
const SALT := Color(0.94, 0.93, 0.90)
const BRINE := [Color(0.66, 0.80, 0.82), Color(0.80, 0.72, 0.70), Color(0.78, 0.86, 0.86), Color(0.86, 0.82, 0.78), Color(0.58, 0.74, 0.76)]
const ROCK := Color(0.52, 0.47, 0.40)
const ROCK_D := Color(0.38, 0.34, 0.30)
const COAL := Color(0.12, 0.11, 0.11)
const GLOW := Color(0.97, 0.45, 0.12)


## 그 땅의 명물 모형 이름(없으면 빈 글자)
static func model_of(w: World, pid: String) -> String:
	var id := String(Rules.sight(w, pid).get("model", ""))
	return id if SPOTS.has(id) else ""


## 그 땅에서 명물이 서는 자리: 강이나 산이 있으면 자료의 at [x, z]로 옮긴다
static func spot(w: World, pid: String) -> Vector3:
	var id := model_of(w, pid)
	if id == "":
		return Vector3.ZERO
	var at: Array = Rules.sight(w, pid).get("at", [])
	if at.size() == 2:
		return Vector3(float(at[0]), 0, float(at[1]))
	return SPOTS[id][0]


## 이름표를 띄울 자리(성 한가운데에서)
static func top(id: String, c: Vector3) -> Vector3:
	match id:
		"cliff":
			return Vector3(39.0, SPOTS[id][3], -14.0)
		"moat":
			return Vector3(30.0, SPOTS[id][3], 24.0)
	return c + Vector3(0, SPOTS[id][3], 0)


## 명물을 들여다볼 때 바라볼 곳(성 한가운데에서)
static func eye(id: String, c: Vector3) -> Vector3:
	match id:
		"cliff":
			return Vector3(38.0, 4.0, -10.0)
		"moat":
			return Vector3(14.0, 1.0, 24.0)
	return c + Vector3(0, minf(4.0, SPOTS[id][3] * 0.3), 0)


## 명물이 차지한 땅(집과 논밭, 나무는 여기를 비킨다). 벼랑과 해자는 여러 조각
static func blocks(id: String, c: Vector3) -> Array:
	match id:
		"":
			return []
		"cliff":
			return [Rect2(27, -34, 27, 36), Rect2(-54, 6, 24, 26)]
		"moat":
			return [Rect2(-34.5, -28, 8, 57), Rect2(26.5, -28, 8, 57), Rect2(-34, -29, 68, 7)]
	var hx: float = SPOTS[id][1]
	var hz: float = SPOTS[id][2]
	return [Rect2(c.x - hx, c.z - hz, hx * 2.0, hz * 2.0)]


## 가운데가 p이고 반너비가 hx, 반깊이가 hz인 것이 명물과 겹치는가
static func hits(list: Array, p: Vector3, hx: float, hz: float) -> bool:
	for r in list:
		if (r as Rect2).intersects(Rect2(p.x - hx, p.z - hz, hx * 2.0, hz * 2.0)):
			return true
	return false


# ------------------------------------------------------------------ 만들기
static func build(id: String, parent: Node3D, at: Vector3, flag: Color) -> void:
	var k := Kit.new()
	var o := Node3D.new()
	o.position = at
	parent.add_child(o)
	match id:
		"ochang":
			_ochang(k, o, flag)
		"cliff":
			_cliff(k, o, flag)
		"palace":
			_palace(k, o, flag)
		"furnace":
			_furnace(k, o, flag)
		"saltlake":
			_saltlake(k, o)
		"rampart":
			_rampart(k, o, flag)
		"terraces":
			_terraces(k, o, flag)
		"springs":
			_springs(k, o)
		"bazaar":
			_bazaar(k, o, flag)
		"moat":
			_moat(k, o, flag)
		"wharf":
			_wharf(k, o, flag)
		"barns":
			_barns(k, o, flag)
		"altar":
			_altar(k, o, flag)
		"racetower":
			_racetower(k, o, flag)
		"bridge":
			_bridge(k, o)
	if k.size() > 0:
		_put(k.mesh(), o)


static func _put(mesh: Mesh, parent: Node3D, mat: Material = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat if mat != null else MapTerrain.kit_material()
	parent.add_child(m)
	return m


# ---------- 물 ----------
static var _wmat: ShaderMaterial = null
static var _tmat: ShaderMaterial = null
static var _willow: ArrayMesh = null


static func _water_mat() -> ShaderMaterial:
	if _wmat == null:
		_wmat = ShaderMaterial.new()
		_wmat.shader = load("res://src/map3d/water.gdshader")
	return _wmat


## 물길 한 줄: 점을 따라 흐르는 띠와 양쪽 흙 둑
static func _stream(k: Kit, parent: Node3D, pts: Array, hw: float, bank := true, y := 0.34) -> void:
	var vs := PackedVector3Array()
	var uv := PackedVector2Array()
	var ns := PackedVector3Array()
	var ix := PackedInt32Array()
	var run := 0.0
	var n := pts.size()
	for i in n:
		var a: Vector2 = pts[maxi(0, i - 1)]
		var b: Vector2 = pts[mini(n - 1, i + 1)]
		var p: Vector2 = pts[i]
		var nn := (b - a).normalized().orthogonal()
		if i > 0:
			run += p.distance_to(pts[i - 1])
		vs.append(Vector3(p.x + nn.x * hw, y, p.y + nn.y * hw))
		vs.append(Vector3(p.x - nn.x * hw, y, p.y - nn.y * hw))
		uv.append(Vector2(0.17, run * 0.26))
		uv.append(Vector2(0.83, run * 0.26))
		ns.append(Vector3.UP)
		ns.append(Vector3.UP)
		if i > 0:
			var q := i * 2
			ix.append_array([q - 2, q - 1, q, q - 1, q + 1, q])
	_put(_surface(vs, uv, ns, ix), parent, _water_mat())
	if not bank:
		return
	for i in n - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var d := (b - a).normalized()
		var nn := d.orthogonal()
		var yaw := atan2(-d.y, d.x)
		for s in [-1.0, 1.0]:
			var m: Vector2 = (a + b) * 0.5 + nn * (hw + 0.35) * s
			k.at(Vector3(m.x, 0.0, m.y), yaw)
			k.box(Vector3.ZERO, Vector3(a.distance_to(b) + 0.5, 0.62, 1.0), Kit.EARTH_D, 0.98, Kit.EARTH.darkened(0.06))
	k.home()


static func _surface(vs: PackedVector3Array, uv: PackedVector2Array, ns: PackedVector3Array, ix: PackedInt32Array) -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## 둥근 못
static func _pond(k: Kit, parent: Node3D, c: Vector3, rx: float, rz: float, rim: Color) -> void:
	var vs := PackedVector3Array([c + Vector3(0, 0.36, 0)])
	var uv := PackedVector2Array([Vector2(0.5, 0.0)])
	var ns := PackedVector3Array([Vector3.UP])
	var ix := PackedInt32Array()
	var seg := 26
	for i in seg + 1:
		var a := TAU * i / seg
		var wob := 1.0 + 0.07 * sin(a * 3.0 + 1.0) + 0.04 * sin(a * 5.0)
		vs.append(c + Vector3(cos(a) * rx * wob, 0.36, sin(a) * rz * wob))
		uv.append(Vector2(0.17, a * 1.1))
		ns.append(Vector3.UP)
		if i > 0:
			ix.append_array([0, i, i + 1])
		if i < seg:
			# 못가의 돌
			var r := 0.62 + 0.30 * absf(sin(i * 2.7))
			k.at(c + Vector3(cos(a) * (rx * wob + 0.35), 0.0, sin(a) * (rz * wob + 0.35)), a * 1.7)
			k.box(Vector3.ZERO, Vector3(r * 2.1, r * 1.1, r * 1.6), rim.lightened(0.10 * sin(i * 1.9)), 0.72)
	k.home()
	_put(_surface(vs, uv, ns, ix), parent, _water_mat())


# ---------- 나무 ----------
static func _tree_mat() -> ShaderMaterial:
	if _tmat == null:
		_tmat = ShaderMaterial.new()
		_tmat.shader = load("res://src/map3d/tree.gdshader")
		_tmat.set_shader_parameter("deciduous", 1.0)
	return _tmat


## 버드나무: 둥근 머리에서 가지가 늘어진다
static func _willow_mesh() -> ArrayMesh:
	if _willow != null:
		return _willow
	var k := Kit.new()
	k.cyl(Vector3.ZERO, 0.075, 0.42, Kit.TIMBER, 6, 0.8)
	k.cyl(Vector3(0.03, 0.40, 0), 0.058, 0.42, Kit.TIMBER, 6, 0.7)
	k.blob(Vector3(0, 0.98, 0), 0.34, 0.58, Color(0.40, 0.48, 0.26), 21)
	for i in 17:
		var a := TAU * i / 17.0
		var r := 0.29 + 0.05 * (i % 3)
		var p := Vector3(cos(a) * r, 1.02 - 0.05 * (i % 2), sin(a) * r)
		var q := p + Vector3(cos(a) * 0.11, -0.56 - 0.13 * (i % 3), sin(a) * 0.11)
		var s := Vector3(-sin(a), 0, cos(a)) * 0.062
		var col := Color(0.42, 0.51, 0.27).lightened(0.06 * (i % 3))
		k.quad(p - s, p + s, q + s * 0.45, q - s * 0.45, col, 1.0)
		k.quad(p + s, p - s, q - s * 0.45, q + s * 0.45, col, 1.0)
	_willow = k.mesh()
	return _willow


static func _willow_at(parent: Node3D, pos: Vector3, s: float) -> void:
	var m := _put(_willow_mesh(), parent, _tree_mat())
	m.position = pos
	m.scale = Vector3(s, s, s)
	m.rotation.y = pos.x * 1.7 + pos.z


static func _leaf_at(parent: Node3D, pos: Vector3, s: float) -> void:
	var m := _put(MapTerrain._leaf_mesh(), parent, _tree_mat())
	m.position = pos
	m.scale = Vector3(s, s * 0.92, s)
	m.rotation.y = pos.x * 2.3 + pos.z


# ---------- 자주 쓰는 조각 ----------
## 바위 벼랑 한 덩이: 층이 진 바위를 어긋나게 쌓는다
static func _crag(k: Kit, c: Vector3, r: float, h: float, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var y := 0.0
	var rr := r
	var steps := maxi(3, int(h / 2.6))
	for i in steps:
		var sh := h / steps * rng.randf_range(0.85, 1.2)
		var off := Vector3(rng.randf_range(-0.10, 0.10) * r, 0, rng.randf_range(-0.10, 0.10) * r)
		k.at(c + off + Vector3(0, y, 0), rng.randf() * TAU)
		var col := ROCK.lerp(ROCK_D, 0.25 + 0.5 * rng.randf())
		k.cyl(Vector3.ZERO, rr, sh + 0.35, col, 7, rng.randf_range(0.80, 0.90), 0.0)
		# 켜마다 튀어나온 바위
		for j in 3:
			var a := rng.randf() * TAU
			k.box(Vector3(cos(a) * rr * 0.86, 0, sin(a) * rr * 0.86), Vector3(rr * 0.5, sh * rng.randf_range(0.5, 0.95), rr * 0.42), col.lightened(0.08 * rng.randf()), 0.7)
		y += sh
		rr *= rng.randf_range(0.80, 0.90)
	k.home()


## 네 기둥 정자
static func _pavilion(k: Kit, o: Vector3, w: float, d: float, h: float, roof: Color = Kit.TILE) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.box(o + Vector3(sx * w * 0.5, 0, sz * d * 0.5), Vector3(0.34, h, 0.34), Kit.RED)
	k.box(o + Vector3(0, h - 0.4, 0), Vector3(w + 0.4, 0.4, d + 0.4), Kit.TIMBER)
	k.hip_roof(o + Vector3(0, h, 0), w, d, maxf(1.4, minf(w, d) * 0.42), roof, 1.0, 0.3 if absf(w - d) > 1.0 else 0.0)


## 벽 있는 다락
static func _loft(k: Kit, o: Vector3, w: float, d: float, h: float, roof_h: float, ridge := 0.5, roof: Color = Kit.TILE) -> void:
	k.box(o, Vector3(w, h, d), Kit.PLASTER)
	var n := maxi(2, int(w / 2.2) + 1)
	for i in n:
		k.box(o + Vector3(-w * 0.5 + w * i / (n - 1.0), 0, d * 0.5 + 0.06), Vector3(0.3, h, 0.3), Kit.RED)
	for i in n - 1:
		k.box(o + Vector3(-w * 0.5 + w * (i + 0.5) / (n - 1.0), 0.35, d * 0.5 + 0.03), Vector3(w / (n - 1.0) * 0.5, h * 0.6, 0.1), Kit.TIMBER)
	k.hip_roof(o + Vector3(0, h, 0), w, d, roof_h, roof, 1.0, ridge)


## 다진 흙 대: 켜 줄무늬가 보이고 위가 좁다
static func _mound(k: Kit, o: Vector3, w: float, h: float, d: float, taper := 0.86) -> void:
	k.box(o, Vector3(w, h, d), Kit.EARTH, taper, Kit.EARTH.lightened(0.16))
	var n := maxi(1, int(h / 1.7))
	for i in n:
		var t := (i + 0.55) / float(n)
		var s := 1.0 - (1.0 - taper) * t
		k.box(o + Vector3(0, h * t, 0), Vector3(w * s + 0.12, 0.16, d * s + 0.12), Kit.EARTH.darkened(0.16))


## 앞(+z)에서 오르는 계단
static func _stairs(k: Kit, o: Vector3, w: float, h: float, run: float) -> void:
	var n := maxi(3, int(h / 0.55))
	for i in n:
		k.box(o + Vector3(0, 0, run * (1.0 - (i + 0.5) / n)), Vector3(w, h * (i + 1) / n, run / n + 0.04), Kit.STONE.lightened(0.06 if i % 2 == 0 else -0.02))
	for sx in [-1.0, 1.0]:
		k.box(o + Vector3(sx * (w * 0.5 + 0.2), 0, run * 0.5), Vector3(0.4, h * 0.55, run), Kit.EARTH.darkened(0.08))


static func _sacks(k: Kit, o: Vector3, n: int, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for i in n:
		var lay := int(i / 4.0)
		k.at(o + Vector3((i % 4) * 0.95 - 1.4 + 0.2 * lay, lay * 0.55, rng.randf_range(-0.12, 0.12)), rng.randf_range(-0.2, 0.2))
		k.box(Vector3.ZERO, Vector3(0.85, 0.58, 0.72), Kit.CLOTH.darkened(0.06 + 0.10 * rng.randf()), 0.8)
	k.home()


static func _jars(k: Kit, o: Vector3, n: int) -> void:
	for i in n:
		var p := o + Vector3((i % 4) * 0.95, 0, int(i / 4.0) * 0.95)
		k.cyl(p, 0.34, 0.45, Kit.EARTH_D.darkened(0.18), 7, 1.25)
		k.cyl(p + Vector3(0, 0.45, 0), 0.42, 0.35, Kit.EARTH_D.darkened(0.12), 7, 0.5)


static func _boat(k: Kit, o: Vector3, yaw: float, s: float, sail: Color, up := true) -> void:
	k.at(o, yaw, s)
	k.box(Vector3(0, -0.2, 0), Vector3(6.4, 1.0, 2.0), Kit.TIMBER, 1.0, Kit.TIMBER_L.darkened(0.22))
	k.box(Vector3(3.7, 0.0, 0), Vector3(1.5, 1.05, 1.4), Kit.TIMBER, 0.8)
	k.box(Vector3(-3.7, 0.0, 0), Vector3(1.5, 1.15, 1.4), Kit.TIMBER, 0.8)
	k.box(Vector3(-1.2, 0.8, 0), Vector3(2.6, 1.3, 1.7), Kit.THATCH_D, 0.72)
	if up:
		k.box(Vector3(1.5, 0.6, 0), Vector3(0.18, 6.0, 0.18), Kit.TIMBER)
		for i in 4:
			var y1 := 6.2 - i * 1.15
			var c := sail.darkened(0.05 * (i % 2))
			k.quad(Vector3(1.6, y1, 0.1), Vector3(4.0, y1 - 0.15, 0.5), Vector3(4.0, y1 - 1.25, 0.5), Vector3(1.6, y1 - 1.1, 0.1), c)
			k.quad(Vector3(4.0, y1 - 0.15, 0.48), Vector3(1.6, y1, 0.08), Vector3(1.6, y1 - 1.1, 0.08), Vector3(4.0, y1 - 1.25, 0.48), c.darkened(0.08))
	k.home()


# ------------------------------------------------------------------ 하나하나
## 형양 — 오창과 용도: 둥근 곳간 떼와, 곳간에서 성까지 양쪽에 담을 친 길
static func _ochang(k: Kit, _o: Node3D, flag: Color) -> void:
	k.box(Vector3(-1.5, 0, -1.0), Vector3(21.0, 0.5, 21.0), Kit.EARTH.lightened(0.05), 0.98)
	k.fence(Vector3(-12.0, 0.5, -11.5), Vector3(9.0, 0.5, -11.5), 1.7, 0.8)
	k.fence(Vector3(-12.0, 0.5, 9.5), Vector3(9.0, 0.5, 9.5), 1.7, 0.8)
	k.fence(Vector3(-12.0, 0.5, -11.5), Vector3(-12.0, 0.5, 9.5), 1.7, 0.8)
	for i in 3:
		for j in 3:
			if i == 2 and j == 1:
				continue
			k.at(Vector3(-8.4 + i * 6.6, 0.5, -7.6 + j * 6.4), 0.0, 1.26)
			k.granary()
	k.home()
	# 망루와 깃발
	k.at(Vector3(6.4, 0.5, -9.4))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.box(Vector3(sx * 1.0, 0, sz * 1.0), Vector3(0.24, 5.2, 0.24), Kit.TIMBER)
	k.box(Vector3(0, 5.2, 0), Vector3(2.9, 0.24, 2.9), Kit.TIMBER_L)
	k.hip_roof(Vector3(0, 6.9, 0), 2.6, 2.6, 1.1, Kit.THATCH_D, 0.5, 0.0)
	k.pole(Vector3(1.2, 5.3, 1.2), 4.2, flag, 1.2, 1.9)
	k.home()
	# 용도: 담과 담 사이의 길(동쪽 성벽까지)
	for sz in [-1.0, 1.0]:
		k.box(Vector3(9.4, 0, 0.2 + sz * 2.5), Vector3(12.4, 2.3, 0.9), Kit.EARTH, 0.99, Kit.EARTH.lightened(0.14))
		for i in 8:
			k.box(Vector3(3.9 + i * 1.55, 2.3, 0.2 + sz * 2.5), Vector3(0.8, 0.55, 0.42), Kit.EARTH.lightened(0.04))
	k.box(Vector3(9.4, 0.02, 0.2), Vector3(12.4, 0.2, 4.2), Color(0.84, 0.75, 0.58))
	_sacks(k, Vector3(1.4, 0.5, 6.0), 9, 4)
	_sacks(k, Vector3(5.6, 0.5, 6.6), 6, 9)


## 성고 — 벼랑: 성 양옆으로 솟은 바위 벼랑과 그 위의 망대
static func _cliff(k: Kit, o: Node3D, flag: Color) -> void:
	# [가운데, 반지름, 높이, 씨앗]
	for q in [[Vector3(40.0, 0, -18.0), 10.0, 14.0, 17], [Vector3(47.0, 0, -6.0), 7.0, 9.0, 29], [Vector3(34.0, 0, -5.0), 5.0, 6.0, 37],
			[Vector3(-42.0, 0, 19.0), 9.0, 11.5, 11], [Vector3(-35.0, 0, 26.0), 5.0, 5.6, 31]]:
		_crag(k, q[0], q[1], q[2], q[3])
	# 벼랑 위 망대와 봉수
	for t in [Vector3(40.0, 13.6, -18.0), Vector3(-42.0, 11.2, 19.0)]:
		k.box(t, Vector3(6.4, 0.7, 5.6), Kit.STONE.darkened(0.12))
		_loft(k, t + Vector3(0, 0.7, 0), 3.8, 3.2, 2.2, 1.6, 0.3)
		k.pole(t + Vector3(2.5, 0.7, 1.8), 5.0, flag, 1.5, 2.3)
	# 벼랑과 성벽을 잇는 낮은 담
	k.wall_run(Vector3(26.4, 0, -14.0), Vector3(33.0, 0, -14.0), 1)
	k.wall_run(Vector3(-34.0, 0, 16.0), Vector3(-26.4, 0, 16.0), 1)
	for p in [Vector3(45.6, 8.2, -5.0), Vector3(34.4, 5.4, -4.4), Vector3(-35.4, 5.0, 26.4)]:
		var m := _put(MapTerrain._pine_mesh(), o, _pine_mat())
		m.position = p
		m.scale = Vector3(4.2, 4.2, 4.2)


static var _pmat: ShaderMaterial = null


static func _pine_mat() -> ShaderMaterial:
	if _pmat == null:
		_pmat = ShaderMaterial.new()
		_pmat.shader = load("res://src/map3d/tree.gdshader")
		_pmat.set_shader_parameter("deciduous", 0.0)
	return _pmat


## 낙양 — 남궁: 높은 대 위의 큰 집과, 두 층 복도로 이은 다락
static func _palace(k: Kit, o: Node3D, flag: Color) -> void:
	k.box(Vector3(0, 0, 0), Vector3(28.0, 0.9, 20.0), Kit.EARTH.lightened(0.10), 0.98, Kit.STONE.lightened(0.18))
	# 뒤쪽 큰 집(두 겹 지붕)
	k.at(Vector3(-5.4, 0.9, -4.4), 0.0, 0.92)
	k.hall(1, flag)
	k.home()
	# 앞 오른쪽 다락: 세 층
	_mound(k, Vector3(9.4, 0.9, -3.0), 7.4, 2.6, 7.0)
	_loft(k, Vector3(9.4, 3.5, -3.0), 5.4, 5.0, 2.4, 1.5)
	k.box(Vector3(9.4, 6.7, -3.0), Vector3(3.8, 1.9, 3.4), Kit.PLASTER)
	for sx in [-1.0, 1.0]:
		k.box(Vector3(9.4 + sx * 1.9, 6.7, -1.25), Vector3(0.26, 1.9, 0.26), Kit.RED)
	k.hip_roof(Vector3(9.4, 8.6, -3.0), 3.8, 3.4, 1.8, Kit.TILE, 0.9, 0.2)
	# 두 층 복도(複道): 붉은 기둥 위의 지붕 덮인 다리
	for i in 5:
		var x := 0.6 + i * 1.45
		for sz in [-0.8, 0.8]:
			k.box(Vector3(x, 0.9, -3.0 + sz), Vector3(0.28, 3.2, 0.28), Kit.RED)
	k.box(Vector3(3.5, 4.0, -3.0), Vector3(7.2, 0.3, 2.3), Kit.TIMBER_L)
	for sz in [-1.05, 1.05]:
		k.box(Vector3(3.5, 4.3, -3.0 + sz), Vector3(7.2, 0.6, 0.12), Kit.RED)
	for i in 5:
		for sz in [-1.0, 1.0]:
			k.box(Vector3(0.4 + i * 1.55, 4.3, -3.0 + sz), Vector3(0.18, 1.7, 0.18), Kit.TIMBER)
	k.gable_roof(Vector3(3.5, 6.0, -3.0), 7.0, 2.2, 0.95, Kit.TILE, 0.4, Kit.PLASTER)
	# 앞마당: 문루와 담, 쌍궐
	for sx in [-1.0, 1.0]:
		k.box(Vector3(sx * 9.0, 0.9, 8.9), Vector3(9.0, 1.7, 0.6), Kit.PLASTER)
		k.gable_roof(Vector3(sx * 9.0, 2.6, 8.9), 9.0, 0.7, 0.5, Kit.TILE_L, 0.25)
		k.box(Vector3(sx * 3.4, 0.9, 8.9), Vector3(1.9, 4.2, 1.9), Kit.EARTH.lightened(0.12), 0.88)
		k.hip_roof(Vector3(sx * 3.4, 5.1, 8.9), 1.8, 1.8, 1.0, Kit.TILE, 0.7, 0.0)
	_leaf_at(o, Vector3(-11.0, 0.9, 5.4), 4.0)
	_leaf_at(o, Vector3(11.6, 0.9, 5.2), 3.6)


## 완 — 공씨의 쇠터: 높은 가마 셋과 풀무간, 광석 더미와 벼린 창
static func _furnace(k: Kit, _o: Node3D, flag: Color) -> void:
	k.box(Vector3(0, 0, 0), Vector3(25.0, 0.4, 18.0), Kit.EARTH_D, 0.98, Kit.EARTH_D.darkened(0.06))
	for i in 3:
		var c := Vector3(-7.6 + i * 6.4, 0.4, -4.6)
		k.box(c, Vector3(5.0, 1.6, 5.0), Kit.EARTH, 0.92)
		k.cyl(c + Vector3(0, 1.4, 0), 2.1, 4.2, Kit.EARTH_D, 10, 0.72)
		k.cyl(c + Vector3(0, 5.5, 0), 1.55, 0.7, COAL, 10, 0.95)
		k.box(c + Vector3(0, 0.1, 2.35), Vector3(1.5, 1.5, 0.6), GLOW)
		k.box(c + Vector3(0, 1.6, 2.36), Vector3(2.0, 0.35, 0.6), Kit.STONE.darkened(0.3))
		# 쇳물이 흐르는 고랑
		k.box(c + Vector3(0, 0.02, 4.2), Vector3(0.6, 0.12, 3.2), Color(0.98, 0.62, 0.22))
		k.box(c + Vector3(0, 0.02, 6.0), Vector3(2.0, 0.14, 1.0), GLOW.darkened(0.12))
		# 가마에 오르는 비탈
		k.box(c + Vector3(-2.7, 0, -0.4), Vector3(0.9, 3.4, 3.4), Kit.TIMBER, 0.6)
	# 풀무간
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.box(Vector3(9.2 + sx * 1.9, 0.4, -4.0 + sz * 3.0), Vector3(0.26, 2.7, 0.26), Kit.TIMBER)
	k.gable_roof(Vector3(9.2, 3.1, -4.0), 4.2, 6.4, 1.8, Kit.THATCH_D, 0.7, Kit.TIMBER)
	k.box(Vector3(9.2, 0.4, -4.0), Vector3(2.0, 1.3, 2.6), Kit.CLOTH.darkened(0.3), 0.8)
	# 광석·숯·쇳덩이
	for q in [[Vector3(-9.0, 0.4, 5.6), 2.2, Color(0.50, 0.27, 0.18)], [Vector3(-5.6, 0.4, 6.8), 1.5, Color(0.46, 0.25, 0.17)], [Vector3(9.6, 0.4, 3.0), 1.9, COAL]]:
		k.cyl(q[0], q[1], q[1] * 0.75, q[2], 9, 0.2)
	for i in 12:
		k.box(Vector3(1.6 + (i % 4) * 0.55, 0.4 + int(i / 4.0) * 0.3, 7.4), Vector3(0.44, 0.28, 1.6), Kit.STONE.darkened(0.42))
	for i in 9:
		k.box(Vector3(5.0 + i * 0.42, 0.4, 7.6), Vector3(0.09, 3.0, 0.09), Kit.TIMBER)
		k.box(Vector3(5.0 + i * 0.42, 3.4, 7.6), Vector3(0.16, 0.6, 0.07), Kit.STONE.lightened(0.25), 0.2)
	k.box(Vector3(6.7, 1.7, 7.7), Vector3(4.0, 0.14, 0.14), Kit.TIMBER)
	k.pole(Vector3(-11.4, 0.4, 7.6), 5.4, flag, 1.1, 1.9)


## 안읍 — 염지: 소금못을 두렁으로 나눠 볕에 말린다. 하얀 소금 더미
static func _saltlake(k: Kit, o: Node3D) -> void:
	var nx := 5
	var nz := 4
	var cw := 5.4
	var cd := 5.0
	for i in nx:
		for j in nz:
			var c := Vector3((i - (nx - 1) * 0.5) * cw, 0.0, (j - (nz - 1) * 0.5) * cd)
			var col: Color = BRINE[(i * 2 + j * 3) % BRINE.size()]
			k.box(c, Vector3(cw - 0.7, 0.30, cd - 0.7), col, 1.0, col)
			# 앉은 소금의 테
			if (i + j) % 2 == 0:
				k.box(c + Vector3(0.6, 0.02, 0.4), Vector3(cw * 0.42, 0.34, cd * 0.36), SALT, 0.9)
	for i in nx + 1:
		k.box(Vector3((i - nx * 0.5) * cw, 0, 0), Vector3(0.7, 0.55, nz * cd + 0.7), Kit.EARTH, 0.9, Kit.EARTH.lightened(0.12))
	for j in nz + 1:
		k.box(Vector3(0, 0, (j - nz * 0.5) * cd), Vector3(nx * cw + 0.7, 0.55, 0.7), Kit.EARTH, 1.0, Kit.EARTH.lightened(0.12))
	for q in [Vector3(-11.6, 0.4, 7.0), Vector3(-9.0, 0.4, 8.4), Vector3(-7.0, 0.4, 6.8), Vector3(3.0, 0.4, -8.2), Vector3(5.6, 0.4, -7.2), Vector3(11.0, 0.4, 2.4)]:
		var r: float = 1.5 + 0.35 * sin(q.x * 3.1)
		k.cyl(q, r, r * 1.05, SALT.darkened(0.05), 9, 0.10)
	# 소금막
	k.at(Vector3(9.8, 0.4, 8.2), -0.4, 0.95)
	k.house(0, 4.6, 3.6, 2.0)
	k.home()
	_sacks(k, Vector3(5.2, 0.4, 8.6), 7, 3)
	_leaf_at(o, Vector3(-13.4, 0.1, -9.0), 3.6)      # 안읍의 대추나무("安邑千樹棗")
	_leaf_at(o, Vector3(-10.0, 0.1, -10.6), 3.2)
	_leaf_at(o, Vector3(13.6, 0.1, -9.6), 3.8)


## 정형 — 조나라의 벽루: 길목을 내려다보는 바위 언덕 위의 보루
static func _rampart(k: Kit, o: Node3D, flag: Color) -> void:
	_crag(k, Vector3(0, 0, 0), 11.0, 6.6, 41)
	_crag(k, Vector3(-8.0, 0, 5.0), 5.0, 3.6, 43)
	_crag(k, Vector3(8.0, 0, 5.4), 4.6, 3.0, 47)
	var y := 6.2
	k.box(Vector3(0, y, 0), Vector3(15.0, 0.6, 12.0), Kit.EARTH.darkened(0.05))
	k.at(Vector3(0, y + 0.5, 0))
	k.wall_run(Vector3(-6.8, 0, 5.2), Vector3(-1.6, 0, 5.2), 1)
	k.at(Vector3(0, y + 0.5, 0))
	k.wall_run(Vector3(1.6, 0, 5.2), Vector3(6.8, 0, 5.2), 1)
	k.at(Vector3(0, y + 0.5, 0))
	k.wall_run(Vector3(-6.8, 0, -5.2), Vector3(6.8, 0, -5.2), 1)
	k.at(Vector3(0, y + 0.5, 0))
	k.wall_run(Vector3(-6.8, 0, -5.2), Vector3(-6.8, 0, 5.2), 1)
	k.at(Vector3(0, y + 0.5, 0))
	k.wall_run(Vector3(6.8, 0, -5.2), Vector3(6.8, 0, 5.2), 1)
	k.home()
	_loft(k, Vector3(0, y + 0.6, -1.6), 5.6, 4.0, 3.0, 1.9)
	# 벽 위에 줄지어 꽂힌 깃발
	for i in 7:
		k.pole(Vector3(-6.6 + i * 2.2, y + 3.0, 5.2 if i % 6 != 0 else 5.0), 3.4, flag, 0.95, 1.5)
	for i in 4:
		k.pole(Vector3(-6.0 + i * 4.0, y + 3.0, -5.2), 3.6, flag, 0.95, 1.5)
	# 언덕을 오르는 나무 사다리길
	for i in 9:
		k.box(Vector3(-2.0 + i * 0.35, 0.2 + i * 0.72, 11.6 - i * 0.72), Vector3(2.2, 0.24, 0.8), Kit.TIMBER_L)
		k.box(Vector3(-3.0 + i * 0.35, 0.0, 11.6 - i * 0.72), Vector3(0.2, 1.4 + i * 0.72, 0.2), Kit.TIMBER)
	for p in [Vector3(-9.6, 3.0, 4.0), Vector3(9.4, 2.4, 6.0), Vector3(-10.4, 0.6, -5.0)]:
		var m := _put(MapTerrain._pine_mesh(), o, _pine_mat())
		m.position = p
		m.scale = Vector3(3.6, 3.6, 3.6)


## 한단 — 총대: 높이가 다른 대 셋을 구름다리로 잇고, 아래에서 말 위의 활을 익힌다
static func _terraces(k: Kit, _o: Node3D, flag: Color) -> void:
	_mound(k, Vector3(-8.4, 0, -4.4), 8.6, 5.0, 8.0)
	_pavilion(k, Vector3(-8.4, 5.0, -4.4), 4.6, 4.2, 2.6)
	_mound(k, Vector3(1.6, 0, -4.8), 9.0, 7.6, 8.4)
	_loft(k, Vector3(1.6, 7.6, -4.8), 5.6, 4.6, 2.6, 1.4)
	k.box(Vector3(1.6, 11.0, -4.8), Vector3(3.6, 1.6, 3.0), Kit.PLASTER)
	k.hip_roof(Vector3(1.6, 12.6, -4.8), 3.6, 3.0, 1.6, Kit.TILE, 0.9, 0.3)
	_mound(k, Vector3(11.0, 0, -4.4), 7.0, 4.2, 7.0)
	_pavilion(k, Vector3(11.0, 4.2, -4.4), 3.8, 3.8, 2.4, Kit.TILE_L)
	# 구름다리
	for b in [[Vector3(-4.6, 5.0, -4.4), Vector3(-2.2, 7.6, -4.6)], [Vector3(5.4, 7.6, -4.6), Vector3(8.2, 4.2, -4.4)]]:
		var a: Vector3 = b[0]
		var c: Vector3 = b[1]
		var n := 6
		for i in n:
			var p := a.lerp(c, (i + 0.5) / n)
			k.box(p + Vector3(0, -0.22, 0), Vector3(absf(c.x - a.x) / n + 0.1, 0.26, 2.0), Kit.TIMBER_L)
			for sz in [-0.95, 0.95]:
				k.box(p + Vector3(0, 0.0, sz), Vector3(absf(c.x - a.x) / n + 0.1, 0.55, 0.1), Kit.RED)
	_stairs(k, Vector3(1.6, 0, -0.9), 2.6, 7.4, 5.4)
	for sx in [-4.0, 7.2]:
		k.pole(Vector3(sx, 0, 1.4), 7.5, flag, 1.3, 2.3)
	# 말 달리는 마당과 과녁
	k.box(Vector3(0, 0, 7.6), Vector3(28.0, 0.2, 6.6), Color(0.80, 0.70, 0.52))
	for i in 3:
		var tx := -9.0 + i * 9.4
		k.box(Vector3(tx, 0.2, 4.9), Vector3(0.2, 1.6, 0.2), Kit.TIMBER)
		k.box(Vector3(tx, 1.2, 5.0), Vector3(1.3, 1.3, 0.16), Kit.CLOTH)
		k.box(Vector3(tx, 1.62, 5.1), Vector3(0.48, 0.48, 0.1), Kit.RED)
	var coats := [Color(0.40, 0.25, 0.15), Color(0.22, 0.18, 0.16), Color(0.62, 0.50, 0.36)]
	for i in 4:
		var hp := Vector3(-11.0 + i * 6.6, 0.2, 8.4 + 0.9 * sin(i * 2.1))
		k.horse(hp, 0.15 * sin(i * 1.7), coats[i % 3])
		k.box(hp + Vector3(0.0, 1.35, 0), Vector3(0.5, 0.95, 0.5), Kit.INDIGO if i % 2 == 0 else Kit.OCHRE, 0.8)
		k.box(hp + Vector3(0.0, 2.3, 0), Vector3(0.36, 0.4, 0.36), Color(0.80, 0.62, 0.46))


## 역하 — 샘: 솟는 물기둥 셋과 못, 버드나무와 정자
static func _springs(k: Kit, o: Node3D) -> void:
	_pond(k, o, Vector3(0, 0, 0.6), 9.4, 6.6, Kit.STONE)
	for i in 3:
		var c := Vector3(-4.2 + i * 4.2, 0.36, -0.4 + 0.9 * sin(i * 2.0))
		# 바퀴처럼 솟는 물("水湧若輪")
		k.cyl(c, 1.05, 0.35, Color(0.80, 0.89, 0.90), 10, 0.80)
		k.cyl(c + Vector3(0, 0.3, 0), 0.62, 0.95, Color(0.90, 0.95, 0.95), 9, 0.72)
		k.cyl(c + Vector3(0, 1.2, 0), 0.62, 0.34, Color(0.97, 0.98, 0.98), 9, 0.35)
	# 못에서 흘러 나가는 도랑
	_stream(k, o, [Vector2(6.4, 5.0), Vector2(9.0, 7.4), Vector2(10.4, 10.2), Vector2(11.0, 12.6)], 0.9)
	# 물가 정자와 돌다리
	k.box(Vector3(-7.6, 0, -6.6), Vector3(6.4, 0.9, 5.6), Kit.STONE.lightened(0.10), 0.95)
	_pavilion(k, Vector3(-7.6, 0.9, -6.6), 4.4, 3.8, 2.7)
	for i in 5:
		k.box(Vector3(-3.4 + i * 1.5, 0.2, -5.3 + 0.12 * i), Vector3(1.1, 0.5, 0.95), Kit.STONE.lightened(0.05 * (i % 2)))
	for q in [[Vector3(8.8, 0.1, -5.8), 5.0], [Vector3(-10.6, 0.1, 5.2), 4.6], [Vector3(3.6, 0.1, -8.6), 4.2], [Vector3(3.2, 0.1, 9.6), 3.8]]:
		_willow_at(o, q[0], q[1])


## 임치 — 큰 저자: 세 층 시루와 좌판 거리("수레 바퀴가 부딪고 어깨가 스친다")
static func _bazaar(k: Kit, _o: Node3D, flag: Color) -> void:
	k.box(Vector3(0, 0, 0.6), Vector3(28.0, 0.22, 21.0), Color(0.82, 0.73, 0.56))
	# 시루(市樓): 다진 흙 대 위에 다락 두 층, 북과 깃발
	_mound(k, Vector3(0, 0, -5.4), 8.4, 3.6, 7.4)
	_loft(k, Vector3(0, 3.6, -5.4), 6.2, 5.2, 2.6, 1.5)
	k.box(Vector3(0, 7.2, -5.4), Vector3(4.2, 2.1, 3.6), Kit.PLASTER)
	for sx in [-1.0, 1.0]:
		k.box(Vector3(sx * 2.1, 7.2, -3.5), Vector3(0.28, 2.1, 0.28), Kit.RED)
	k.box(Vector3(0, 7.7, -3.5), Vector3(1.2, 1.2, 0.5), Kit.RED.lightened(0.1))
	k.hip_roof(Vector3(0, 9.3, -5.4), 4.2, 3.6, 1.8, Kit.TILE, 1.0, 0.3)
	k.pole(Vector3(0, 11.0, -5.4), 3.0, flag, 1.4, 1.6)
	# 좌판 네 줄: 물들인 천막(제나라의 비단과 삼베), 소금과 물고기
	var cloths := [Color(0.62, 0.20, 0.16), Kit.INDIGO, Kit.OCHRE, Color(0.36, 0.44, 0.30), Kit.CLOTH, Color(0.52, 0.32, 0.42)]
	var n := 0
	for row in [[-10.4, -6.6, 3], [10.4, -6.6, 3], [-9.6, 2.4, 4], [9.6, 2.4, 4], [-9.6, 7.8, 4], [9.6, 7.8, 4]]:
		for i in int(row[2]):
			var x: float = row[0] + (i - (row[2] - 1) * 0.5) * 3.3
			var z: float = row[1] + (0.0 if row[1] > -5.0 else (i - 1) * 0.2)
			var col: Color = cloths[n % cloths.size()]
			n += 1
			for sx in [-1.3, 1.3]:
				k.box(Vector3(x + sx, 0.2, z + 1.0), Vector3(0.14, 1.9, 0.14), Kit.TIMBER)
				k.box(Vector3(x + sx, 0.2, z - 1.0), Vector3(0.14, 2.4, 0.14), Kit.TIMBER)
			k.quad(Vector3(x - 1.6, 2.65, z - 1.2), Vector3(x + 1.6, 2.65, z - 1.2), Vector3(x + 1.6, 2.0, z + 1.5), Vector3(x - 1.6, 2.0, z + 1.5), col, 1.0)
			k.quad(Vector3(x + 1.6, 2.62, z - 1.2), Vector3(x - 1.6, 2.62, z - 1.2), Vector3(x - 1.6, 1.97, z + 1.5), Vector3(x + 1.6, 1.97, z + 1.5), col.darkened(0.3))
			k.box(Vector3(x, 0.2, z + 0.5), Vector3(2.7, 0.8, 0.9), Kit.TIMBER_L)
			var goods: Color = [Color(0.90, 0.88, 0.82), Color(0.62, 0.68, 0.70), Color(0.72, 0.30, 0.22), Color(0.78, 0.60, 0.30)][n % 4]
			for g in 3:
				k.box(Vector3(x - 0.85 + g * 0.85, 1.0, z + 0.5), Vector3(0.62, 0.34, 0.6), goods.darkened(0.08 * g), 0.8)
	_jars(k, Vector3(-2.6, 0.2, 9.6), 4)
	_sacks(k, Vector3(2.6, 0.2, 9.8), 6, 5)


## 외황 — 해자: 성을 두른 물과 성문 앞 다리, 물가의 녹채
static func _moat(k: Kit, o: Node3D, flag: Color) -> void:
	var x := 29.6
	var z0 := -25.0
	var z1 := 25.6
	var loop := [Vector2(-3.6, z1), Vector2(-x + 2.0, z1), Vector2(-x, z1 - 2.0), Vector2(-x, 0), Vector2(-x, z0 + 2.0), Vector2(-x + 2.0, z0), Vector2(0, z0),
		Vector2(x - 2.0, z0), Vector2(x, z0 + 2.0), Vector2(x, 0), Vector2(x, z1 - 2.0), Vector2(x - 2.0, z1), Vector2(3.6, z1)]
	_stream(k, o, loop, 2.2, false)
	# 다리 아래 물
	_stream(k, o, [Vector2(-3.8, z1), Vector2(0, z1), Vector2(3.8, z1)], 2.2, false, 0.30)
	# 바깥 둑
	for s in [-1.0, 1.0]:
		k.box(Vector3(s * (x + 2.7), 0, 0.3), Vector3(1.0, 0.8, z1 - z0 + 5.4), Kit.EARTH_D, 0.9, Kit.EARTH)
		k.box(Vector3(s * (x - 2.6), 0, 0.3), Vector3(0.7, 0.55, z1 - z0 - 4.4), Kit.EARTH_D, 0.9, Kit.EARTH)
		k.box(Vector3(s * 18.0, 0, z1 + 2.7), Vector3(28.8, 0.8, 1.0), Kit.EARTH_D, 1.0, Kit.EARTH)
		k.box(Vector3(s * 15.6, 0, z1 - 2.6), Vector3(23.2, 0.55, 0.7), Kit.EARTH_D, 1.0, Kit.EARTH)
	k.box(Vector3(0, 0, z0 - 2.7), Vector3(x * 2.0 + 6.0, 0.8, 1.0), Kit.EARTH_D, 1.0, Kit.EARTH)
	# 다리: 널다리와 난간, 끌어올리는 줄기둥
	k.box(Vector3(0, 0.55, z1), Vector3(4.6, 0.3, 6.6), Kit.TIMBER_L, 1.0, Kit.TIMBER_L.lightened(0.05))
	for i in 6:
		k.box(Vector3(0, 0.86, z1 - 2.8 + i * 1.12), Vector3(4.6, 0.05, 0.12), Kit.TIMBER)
	for s in [-1.0, 1.0]:
		k.box(Vector3(s * 2.3, 0.8, z1), Vector3(0.16, 0.7, 6.6), Kit.TIMBER)
		k.box(Vector3(s * 2.5, 0, z1 - 3.2), Vector3(0.36, 5.0, 0.36), Kit.TIMBER)
		k.pole(Vector3(s * 4.2, 0.8, z1 + 3.2), 4.6, flag, 1.0, 1.7)
	k.box(Vector3(0, 4.7, z1 - 3.2), Vector3(5.8, 0.3, 0.3), Kit.TIMBER)
	# 녹채: 바깥 둑에 비스듬히 박은 뾰족한 말뚝
	for i in 14:
		for s in [-1.0, 1.0]:
			k.at(Vector3(s * (x + 3.6), 0.3, -21.0 + i * 3.3), 0.0)
			k.quad(Vector3(0, 0, -0.14), Vector3(0, 0, 0.14), Vector3(s * 1.5, 1.7, 0.02), Vector3(s * 1.5, 1.7, -0.02), Kit.TIMBER)
			k.quad(Vector3(0, 0, 0.14), Vector3(0, 0, -0.14), Vector3(s * 1.5, 1.7, -0.02), Vector3(s * 1.5, 1.7, 0.02), Kit.TIMBER)
			k.quad(Vector3(0, 0, 0.14), Vector3(0, 0.3, 0.0), Vector3(s * 1.5, 1.75, 0.0), Vector3(s * 1.5, 1.6, 0.02), Kit.TIMBER_L)
	k.home()


## 정도 — 나루 저자: 물길에 닿은 부두와 짐배, 곳간("천하의 가운데")
static func _wharf(k: Kit, o: Node3D, flag: Color) -> void:
	_stream(k, o, [Vector2(-14.5, 9.6), Vector2(-7.0, 8.4), Vector2(0.0, 8.0), Vector2(7.5, 8.2), Vector2(14.5, 6.8)], 3.8)
	k.box(Vector3(0, 0, -2.6), Vector3(28.0, 0.5, 13.0), Kit.EARTH.lightened(0.06), 0.99)
	# 부두 셋
	for i in 3:
		var x := -8.6 + i * 8.6
		k.box(Vector3(x, 0.75, 5.2), Vector3(2.6, 0.26, 5.4), Kit.TIMBER_L)
		for sz in [3.4, 5.4, 7.4]:
			for sx in [-1.1, 1.1]:
				k.box(Vector3(x + sx, 0, sz), Vector3(0.26, 1.5, 0.26), Kit.TIMBER)
	_boat(k, Vector3(-4.4, 0.5, 8.2), 0.08, 1.0, Kit.CLOTH)
	_boat(k, Vector3(4.6, 0.5, 8.6), -0.06, 1.05, Color(0.62, 0.30, 0.22))
	_boat(k, Vector3(12.4, 0.5, 7.2), 0.24, 0.82, Kit.CLOTH, false)
	# 곳간 세 채와 객주집
	for i in 3:
		k.at(Vector3(-10.0 + i * 7.0, 0.5, -5.4))
		k.box(Vector3.ZERO, Vector3(5.8, 2.7, 4.6), Kit.PLASTER)
		k.box(Vector3(0, 0, 2.33), Vector3(1.9, 2.1, 0.1), Kit.TIMBER)
		k.gable_roof(Vector3(0, 2.7, 0), 5.8, 4.6, 1.9, Kit.TILE_L if i != 1 else Kit.TILE, 0.7)
	k.home()
	_loft(k, Vector3(10.6, 0.5, -5.2), 5.0, 4.6, 2.5, 1.2)
	k.box(Vector3(10.6, 3.9, -5.2), Vector3(3.6, 1.8, 3.2), Kit.PLASTER)
	k.hip_roof(Vector3(10.6, 5.7, -5.2), 3.6, 3.2, 1.5, Kit.TILE, 0.8, 0.3)
	k.pole(Vector3(13.6, 0.5, -2.2), 6.0, flag, 1.2, 2.0)
	_sacks(k, Vector3(-10.4, 0.5, 0.6), 10, 6)
	_sacks(k, Vector3(-1.2, 0.5, 0.4), 7, 8)
	_jars(k, Vector3(4.2, 0.5, -0.4), 8)
	for i in 5:
		k.box(Vector3(8.6 + (i % 3) * 1.25, 0.5 + int(i / 3.0) * 0.95, 0.8), Vector3(1.1, 0.95, 1.1), Kit.TIMBER_L.darkened(0.05 * (i % 2)))
	_willow_at(o, Vector3(-13.0, 0.4, 2.6), 4.4)


## 수양 — 양·송의 들: 큰 곳간과 타작마당, 볏가리
static func _barns(k: Kit, o: Node3D, flag: Color) -> void:
	for i in 4:
		k.at(Vector3(-9.6 + i * 6.4, 0, -6.4 + 0.6 * sin(i * 2.0)), 0.0, 1.45)
		k.granary()
	k.home()
	# 네모 곳간: 땅에서 띄운 마루
	for sx in [-1.0, 1.0]:
		for i in 3:
			k.box(Vector3(9.4 + (i - 1) * 2.4, 0, 1.6 + sx * 1.5), Vector3(0.36, 1.0, 0.36), Kit.TIMBER)
	k.box(Vector3(9.4, 1.0, 1.6), Vector3(6.4, 2.5, 4.4), Kit.TIMBER_L)
	k.gable_roof(Vector3(9.4, 3.5, 1.6), 6.4, 4.4, 2.0, Kit.THATCH, 0.8, Kit.TIMBER_L)
	for i in 4:
		k.box(Vector3(9.4, 0.25 * i, 4.6 - 0.35 * i), Vector3(1.4, 0.25, 0.4), Kit.TIMBER)
	# 타작마당
	k.cyl(Vector3(-3.6, 0, 2.4), 6.0, 0.2, Color(0.84, 0.75, 0.56), 20, 0.98)
	for i in 5:
		var a := 0.7 + i * 1.1
		var p := Vector3(-3.6 + cos(a) * 4.2, 0.2, 2.4 + sin(a) * 3.4)
		k.cyl(p, 0.95, 1.5, Kit.THATCH, 8, 0.75)
		k.cyl(p + Vector3(0, 1.5, 0), 0.85, 0.9, Kit.THATCH.darkened(0.08), 8, 0.05, 1.0)
	k.cyl(Vector3(-3.2, 0.2, 2.2), 1.9, 0.9, Color(0.88, 0.70, 0.28), 12, 0.15)
	# 이삭밭 두 뙈기(철 따라 자란다)
	for q in [Vector3(-9.6, 0, 9.0), Vector3(3.2, 0, 9.4)]:
		k.box(q, Vector3(10.6, 0.25, 3.8), Kit.EARTH_D)
		for j in 4:
			k.crop(q + Vector3(0, 0.25, -1.4 + j * 0.94), 9.8, 0.62, 0.72)
	k.pole(Vector3(13.0, 0, -4.0), 6.4, flag, 1.2, 2.0)
	_leaf_at(o, Vector3(13.4, 0, 9.0), 4.2)


## 진 — 장초의 단: 진승이 왕을 일컬은 곳. 세 층 단과 큰 깃발
static func _altar(k: Kit, o: Node3D, flag: Color) -> void:
	for i in 3:
		k.cyl(Vector3(0, i * 1.5, 0), 10.0 - i * 2.8, 1.5, Kit.EARTH.lightened(0.04 * i), 26, 0.95)
		k.cyl(Vector3(0, i * 1.5 + 1.36, 0), 9.62 - i * 2.8, 0.18, Kit.STONE.lightened(0.12), 26, 0.99)
	_stairs(k, Vector3(0, 0, 3.2), 3.0, 4.5, 7.6)
	# 단 위: 제상과 큰 북 둘
	k.box(Vector3(0, 4.5, -0.8), Vector3(3.2, 1.0, 1.3), Kit.TIMBER, 1.0, Kit.RED)
	k.cyl(Vector3(0, 5.5, -0.8), 0.45, 0.8, Kit.OCHRE.darkened(0.15), 8, 1.2)
	for sx in [-1.0, 1.0]:
		k.box(Vector3(sx * 2.9, 4.5, 0.8), Vector3(0.9, 0.8, 0.9), Kit.TIMBER)
		k.cyl(Vector3(sx * 2.9, 5.3, 0.8), 0.95, 1.1, Kit.RED, 12, 1.0)
		k.cyl(Vector3(sx * 2.9, 6.4, 0.8), 0.9, 0.06, Kit.CLOTH, 12, 1.0)
	# 장초의 큰 깃발 둘(검붉은 천) — 여섯 해 전 왕을 일컫던 날처럼
	for sx in [-1.0, 1.0]:
		k.pole(Vector3(sx * 4.6, 3.0, -3.4), 9.6, Color(0.50, 0.12, 0.10), 2.2, 4.4)
	for i in 6:
		var a := PI * 0.12 + i * PI * 0.152
		k.pole(Vector3(cos(a) * 8.9, 1.5, -absf(sin(a)) * 8.9 + 1.0), 4.4, flag, 0.9, 1.6)
	_leaf_at(o, Vector3(-11.4, 0, 6.8), 4.2)
	_leaf_at(o, Vector3(11.6, 0, 7.4), 3.8)


## 팽성 — 희마대: 말 달리는 것을 내려다보던 높은 대
static func _racetower(k: Kit, _o: Node3D, flag: Color) -> void:
	_mound(k, Vector3(0, 0, -4.6), 17.0, 5.4, 11.0, 0.90)
	_mound(k, Vector3(0, 5.4, -4.6), 12.6, 3.8, 8.0, 0.90)
	_loft(k, Vector3(0, 9.2, -4.6), 7.6, 4.8, 2.8, 1.5)
	k.box(Vector3(0, 13.0, -4.6), Vector3(5.0, 1.8, 3.2), Kit.PLASTER)
	for i in 4:
		k.box(Vector3(-2.5 + i * 1.67, 13.0, -2.95), Vector3(0.26, 1.8, 0.26), Kit.RED)
	k.hip_roof(Vector3(0, 14.8, -4.6), 5.0, 3.2, 1.9, Kit.TILE, 1.0, 0.45)
	_stairs(k, Vector3(0, 0, 0.6), 3.0, 5.4, 4.4)
	_stairs(k, Vector3(0, 5.4, -0.9), 2.4, 3.8, 1.9)
	for sx in [-1.0, 1.0]:
		k.pole(Vector3(sx * 7.4, 5.4, 0.2), 6.6, flag, 1.5, 2.6)
		k.pole(Vector3(sx * 5.4, 9.2, -1.4), 5.4, flag, 1.2, 2.0)
	# 말 달리는 마당: 울타리와 달리는 말
	k.box(Vector3(0, 0, 7.6), Vector3(28.0, 0.2, 8.0), Color(0.80, 0.70, 0.52))
	k.fence(Vector3(-14.0, 0.2, 11.6), Vector3(14.0, 0.2, 11.6), 1.2, 1.2)
	var coats := [Color(0.16, 0.14, 0.14), Color(0.42, 0.26, 0.15), Color(0.66, 0.60, 0.52), Color(0.36, 0.20, 0.12)]
	for i in 6:
		k.horse(Vector3(-11.8 + i * 4.4, 0.2, 7.4 + 1.5 * sin(i * 2.3)), 0.12 * sin(i * 1.3), coats[i % 4])


## 하비 — 이교(圯): 장량이 노인의 신을 주워 신긴 흙다리
static func _bridge(k: Kit, o: Node3D) -> void:
	_stream(k, o, [Vector2(-15.0, 3.4), Vector2(-8.0, 2.0), Vector2(0.0, 1.6), Vector2(8.0, 2.4), Vector2(15.0, 0.6)], 3.4)
	# 가운데가 솟은 흙다리: 나무 기둥 위에 널을 깔고 흙을 덮었다
	var n := 13
	for i in n:
		var t := (i + 0.5) / n
		var z := lerpf(-5.8, 9.0, t)
		var y := 0.6 + 2.5 * sin(PI * t)
		k.box(Vector3(0, y - 0.42, z), Vector3(4.4, 0.62, 14.8 / n + 0.08), Kit.EARTH, 1.0, Color(0.84, 0.75, 0.58))
		for sx in [-1.0, 1.0]:
			k.box(Vector3(sx * 2.2, y + 0.16, z), Vector3(0.24, 0.42, 14.8 / n + 0.08), Kit.TIMBER)
			if i % 3 == 1:
				k.box(Vector3(sx * 2.2, y + 0.16, z), Vector3(0.3, 1.1, 0.3), Kit.TIMBER)
	for z in [-0.6, 1.8, 4.2]:
		for sx in [-1.5, 1.5]:
			k.box(Vector3(sx, 0, z), Vector3(0.42, 2.7, 0.42), Kit.TIMBER.darkened(0.1))
	# 다리 위의 노인과 무릎 꿇은 젊은이
	k.cyl(Vector3(-0.7, 3.12, 1.2), 0.44, 1.2, Color(0.60, 0.50, 0.34), 7, 0.55)
	k.cyl(Vector3(-0.7, 4.3, 1.2), 0.24, 0.42, Color(0.88, 0.84, 0.78), 7, 0.8)
	k.cyl(Vector3(0.6, 3.12, 1.5), 0.42, 0.8, Color(0.26, 0.34, 0.44), 7, 0.55)
	k.cyl(Vector3(0.6, 3.9, 1.5), 0.21, 0.36, Color(0.80, 0.62, 0.46), 7, 0.8)
	# 물가 마을 두 채와 버드나무
	k.at(Vector3(-9.6, 0, -6.0), 0.3)
	k.house(0, 4.8, 3.8, 2.2)
	k.at(Vector3(9.4, 0, -6.6), -0.35)
	k.house(1, 5.0, 3.8, 2.2)
	k.home()
	for q in [[Vector3(-5.4, 0.1, -3.6), 5.0], [Vector3(6.2, 0.1, 7.6), 5.2], [Vector3(-10.4, 0.1, 8.2), 4.4], [Vector3(13.2, 0.1, -4.2), 4.2]]:
		_willow_at(o, q[0], q[1])
	_boat(k, Vector3(9.6, 0.5, 2.0), 0.1, 0.62, Kit.CLOTH, false)


# ------------------------------------------------------------------ 가까이서 볼 때의 사람·연기·불빛
## [사람 갈래(0 백성 1 농부 2 병사 3 달구지), 자리, 방향, 오가는 거리, 빠르기, 하는 일(0 일 1 걷기 2 조련)]
static func folk(id: String, c: Vector3, rng: RandomNumberGenerator) -> Array:
	var out := []
	match id:
		"ochang":
			for i in 3:
				out.append([3, c + Vector3(9.4, 0.25, 0.2 + rng.randf_range(-0.7, 0.7)), PI * 0.5, 13.0, rng.randf_range(0.6, 0.9), 1])
			for i in 7:
				out.append([0, c + Vector3(rng.randf_range(-7.0, 8.0), 0.55, rng.randf_range(3.4, 8.0)), rng.randf() * TAU, 3.0, 0.8, i % 2])
			for sz in [-1.4, 1.8]:
				out.append([2, c + Vector3(3.2, 0.5, sz), PI, 0.0, 0.0, 1])
		"cliff":
			for i in 2:
				out.append([2, Vector3(38.4 + i * 3.2, 14.3, -15.8), 0.0, 0.0, 0.0, 1])
				out.append([2, Vector3(-43.6 + i * 3.2, 11.9, 21.2), 0.0, 0.0, 0.0, 1])
		"palace":
			for i in 4:
				out.append([2, c + Vector3(-9.0 + i * 1.1, 0.95, 3.6), 0.0, 0.0, 0.0, 1])
			for i in 5:
				out.append([0, c + Vector3(rng.randf_range(-4.0, 6.0), 0.95, rng.randf_range(2.0, 7.0)), rng.randf() * TAU, 5.0, 0.8, 1])
		"furnace":
			for i in 3:
				for j in 2:
					out.append([0, c + Vector3(-8.6 + i * 6.4 + j * 2.0, 0.45, 0.8 + j * 1.2), rng.randf() * TAU, 0.0, 1.0, 0])
			for i in 4:
				out.append([0, c + Vector3(rng.randf_range(-10.0, 10.0), 0.45, rng.randf_range(3.6, 8.0)), rng.randf() * TAU, 6.0, 0.9, 1])
		"saltlake":
			for i in 11:
				out.append([1, c + Vector3(rng.randf_range(-12.0, 12.0), 0.35, rng.randf_range(-9.0, 9.0)), rng.randf() * TAU, 0.0, 1.0, 0])
		"rampart":
			for i in 5:
				out.append([2, c + Vector3(-4.4 + i * 2.2, 6.9, 2.6), 0.0, 0.0, 0.0, 1])
		"terraces":
			for i in 3:
				out.append([2, c + Vector3(-12.4 + i * 12.0, 0.2, 10.4), 0.0, 0.0, 0.0, 1])
			for i in 5:
				out.append([0, c + Vector3(rng.randf_range(-12.0, 12.0), 0.2, rng.randf_range(1.0, 3.6)), PI * 0.5, 9.0, 0.9, 1])
		"springs":
			for i in 6:
				out.append([0, c + Vector3(cos(i * 1.05) * 11.4, 0.15, sin(i * 1.05) * 8.8 + 0.6), rng.randf() * TAU, 3.0, 0.7, i % 2])
		"bazaar":
			for i in 34:
				var z: float = [0.0, 5.2, 10.2, -1.4][i % 4]
				out.append([0, c + Vector3(rng.randf_range(-12.5, 12.5), 0.25, z + rng.randf_range(-0.5, 0.5)), PI * 0.5, rng.randf_range(4.0, 14.0), rng.randf_range(0.7, 1.3), 1])
			for i in 3:
				out.append([3, c + Vector3(rng.randf_range(-3.0, 3.0), 0.25, 0.2 + i * 5.0), PI * 0.5, 18.0, 0.7, 1])
		"moat":
			for s in [-1.0, 1.0]:
				out.append([2, Vector3(s * 3.4, 0.8, 29.4), 0.0, 0.0, 0.0, 1])
		"wharf":
			for i in 3:
				for j in 3:
					out.append([0, c + Vector3(-8.6 + i * 8.6 + rng.randf_range(-0.8, 0.8), 1.0, 2.6 + j * 1.4), 0.0, 5.0, rng.randf_range(0.6, 1.0), 1])
			for i in 7:
				out.append([0, c + Vector3(rng.randf_range(-12.0, 12.0), 0.55, rng.randf_range(-1.6, 1.8)), PI * 0.5, 7.0, 0.8, 1])
			out.append([3, c + Vector3(0, 0.55, -1.2), PI * 0.5, 20.0, 0.7, 1])
		"barns":
			for i in 7:
				out.append([1, c + Vector3(-3.6 + rng.randf_range(-4.0, 4.0), 0.25, 2.4 + rng.randf_range(-3.0, 3.0)), rng.randf() * TAU, 0.0, 1.0, 0])
			out.append([3, c + Vector3(-1.0, 0.2, -2.6), PI * 0.5, 16.0, 0.7, 1])
		"altar":
			for i in 5:
				out.append([0, c + Vector3(rng.randf_range(-9.0, 9.0), 0.15, rng.randf_range(10.2, 12.0)), rng.randf() * TAU, 3.0, 0.7, i % 2])
			for sx in [-1.0, 1.0]:
				out.append([2, c + Vector3(sx * 2.6, 0.15, 11.4), 0.0, 0.0, 0.0, 1])
		"racetower":
			for i in 5:
				out.append([2, c + Vector3(-6.0 + i * 3.0, 5.5, 0.0), 0.0, 0.0, 0.0, 1])
		"bridge":
			for i in 4:
				out.append([0, c + Vector3(rng.randf_range(-11.0, 11.0), 0.15, -6.6 + rng.randf_range(-1.0, 2.0)), PI * 0.5, 7.0, 0.8, 1])
	return out


## 연기 나는 자리 [자리, 크기]
static func smokes(id: String, c: Vector3) -> Array:
	match id:
		"furnace":
			return [[c + Vector3(-7.6, 6.6, -4.6), 1.6], [c + Vector3(-1.2, 6.6, -4.6), 1.7], [c + Vector3(5.2, 6.6, -4.6), 1.5]]
		"altar":
			return [[c + Vector3(0, 6.6, -0.8), 0.6]]
		"cliff":
			return [[Vector3(40.0, 17.4, -20.0), 0.7]]
	return []


## 불빛 [자리, 세기]
static func lights(id: String, c: Vector3) -> Array:
	if id == "furnace":
		return [[c + Vector3(-7.6, 1.6, -0.6), 1.5], [c + Vector3(-1.2, 1.6, -0.6), 1.7], [c + Vector3(5.2, 1.6, -0.6), 1.5]]
	return []


static func clear() -> void:
	_wmat = null
	_tmat = null
	_pmat = null
	_willow = null
