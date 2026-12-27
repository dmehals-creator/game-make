class_name Sight
extends RefCounted
## 도시의 명물: 원전에 이름이 남은 곳을 도시 곁에 하나씩 세운다(오창 · 염지 · 희마대 · 대장의 단 · 열두 금인 …).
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
	# 한중 206
	"dais": [Vector3(35.0, 0, 26.0), 13.0, 12.0, 16.0],
	"weir": [Vector3(36.0, 0, 25.0), 16.0, 12.0, 7.0],
	"stilts": [Vector3(36.0, 0, 25.0), 15.5, 12.5, 13.5],
	"cockshrine": [Vector3(35.0, 0, 26.0), 13.0, 11.5, 12.0],
	"hillpalace": [Vector3(36.0, 0, 25.0), 14.5, 12.5, 17.0],
	"dike": [Vector3(36.0, 0, 25.0), 15.5, 12.0, 8.0],
	"giants": [Vector3(35.0, 0, 26.0), 15.0, 11.5, 9.0],
	"canal": [Vector3(36.0, 0, 25.0), 15.5, 12.0, 7.0],
	"oilseep": [Vector3(35.0, 0, 25.0), 13.0, 11.0, 9.0],
	"stargazer": [Vector3(35.0, 0, 26.0), 12.5, 12.0, 11.0],
	# 온 천하 한 장에 새로 들어온 다섯 도시
	"ruinterrace": [Vector3(35.0, 0, 25.0), 14.0, 12.0, 12.5],
	"goldterrace": [Vector3(36.0, 0, 25.0), 14.5, 12.5, 14.5],
	"judgetomb": [Vector3(35.0, 0, 26.0), 13.0, 12.0, 10.5],
	"bells": [Vector3(35.0, 0, 25.0), 13.5, 11.5, 10.5],
	"swordpool": [Vector3(35.0, 0, 25.0), 13.5, 12.0, 13.0],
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
		"dais":
			_dais(k, flag)
		"weir":
			_weir(k, o)
		"stilts":
			_stilts(k, o, flag)
		"cockshrine":
			_cockshrine(k, o, flag)
		"hillpalace":
			_hillpalace(k, o, flag)
		"dike":
			_dike(k, o, flag)
		"giants":
			_giants(k)
		"canal":
			_canal(k, o)
		"oilseep":
			_oilseep(k, o, flag)
		"stargazer":
			_stargazer(k, o)
		"ruinterrace":
			_ruinterrace(k, o)
		"goldterrace":
			_goldterrace(k, o, flag)
		"judgetomb":
			_judgetomb(k, o)
		"bells":
			_bells(k, o, flag)
		"swordpool":
			_swordpool(k, o)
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
		# 못과 물길은 도시 곁에 붙어 있다: 강처럼 지도 끝에서 사라지면 안 된다
		_wmat.set_shader_parameter("on_map", false)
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


# ------------------------------------------------------------------ 한중 206
## 물길 곁의 둑 한 줄(off: + 는 물길 뒤쪽, − 는 앞쪽)
static func _bank(k: Kit, pts: Array, off: float, h := 0.62, wide := 1.0) -> void:
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var d := (b - a).normalized()
		var m: Vector2 = (a + b) * 0.5 + d.orthogonal() * off
		k.at(Vector3(m.x, 0.0, m.y), atan2(-d.y, d.x))
		k.box(Vector3.ZERO, Vector3(a.distance_to(b) + 0.5, h, wide), Kit.EARTH_D, 0.98, Kit.EARTH.darkened(0.06))
	k.home()


## 왼쪽에서 오른쪽으로 흐르는 물길이 x에서 지나는 z
static func _zat(pts: Array, x: float) -> float:
	for i in pts.size() - 1:
		if x <= pts[i + 1].x:
			return lerpf(pts[i].y, pts[i + 1].y, clampf((x - pts[i].x) / maxf(0.01, pts[i + 1].x - pts[i].x), 0.0, 1.0))
	return pts[-1].y


## 비스듬한 나무 한 토막
static func _beam(k: Kit, a: Vector3, b: Vector3, r: float, col: Color) -> void:
	var d := (b - a).normalized()
	var s := (Vector3.RIGHT if absf(d.y) > 0.98 else d.cross(Vector3.UP).normalized()) * r
	var u := s.cross(d).normalized() * r
	for q in [[u, s], [-u, -s], [s, -u], [-s, u]]:
		var c: Vector3 = q[0]
		var e: Vector3 = q[1]
		k.quad(a + c - e, a + c + e, b + c + e, b + c - e, col)
		k.quad(a + c + e, a + c - e, b + c - e, b + c + e, col)


static func _pines(o: Node3D, list: Array, s: float) -> void:
	for p in list:
		var m := _put(MapTerrain._pine_mesh(), o, _pine_mat())
		m.position = p
		m.scale = Vector3(s, s, s)


## 남정 — 대장의 단: 네모진 세 층 단에 대장기와 북, 아래에는 줄지어 꽂은 창
static func _dais(k: Kit, flag: Color) -> void:
	k.box(Vector3(0, 0, 1.0), Vector3(25.0, 0.2, 21.0), Color(0.82, 0.73, 0.56))
	for i in 3:
		var y := i * 1.6
		_mound(k, Vector3(0, y, -2.8), 17.0 - i * 4.6, 1.6, 14.0 - i * 4.0, 0.96)
		k.box(Vector3(0, y + 1.52, -2.8), Vector3(16.5 - i * 4.6, 0.2, 13.6 - i * 4.0), Kit.STONE.lightened(0.16), 0.99)
	_stairs(k, Vector3(0, 0, 0.2), 3.2, 4.8, 8.2)
	# 단 위: 인(印)을 올린 상, 대장기, 북 둘
	k.box(Vector3(0, 4.9, -2.6), Vector3(2.8, 1.0, 1.2), Kit.TIMBER, 1.0, Kit.RED)
	k.box(Vector3(0, 5.9, -2.6), Vector3(0.62, 0.55, 0.62), Kit.OCHRE.lightened(0.2), 0.8)
	k.pole(Vector3(0, 4.8, -4.8), 10.6, flag, 2.8, 5.2)
	for sx in [-1.0, 1.0]:
		k.box(Vector3(sx * 4.6, 3.3, 0.4), Vector3(1.0, 0.8, 1.0), Kit.TIMBER)
		k.cyl(Vector3(sx * 4.6, 4.1, 0.4), 1.05, 1.2, Kit.RED, 12, 1.0)
		k.cyl(Vector3(sx * 4.6, 5.3, 0.4), 1.0, 0.06, Kit.CLOTH, 12, 1.0)
		for i in 3:
			k.pole(Vector3(sx * (7.9 - i * 2.3), i * 1.6 + 0.2, -8.6 + i * 2.0), 6.4, flag, 1.2, 2.2)
			k.pole(Vector3(sx * (7.9 - i * 2.3), i * 1.6 + 0.2, 3.2 - i * 2.0), 4.6, flag, 1.0, 1.8)
		# 창 꽂은 틀
		k.box(Vector3(sx * 7.2, 1.3, 8.6), Vector3(6.4, 0.14, 0.14), Kit.TIMBER)
		for i in 10:
			k.box(Vector3(sx * (4.3 + i * 0.64), 0.2, 8.6), Vector3(0.09, 3.0, 0.09), Kit.TIMBER)
			k.box(Vector3(sx * (4.3 + i * 0.64), 3.2, 8.6), Vector3(0.17, 0.62, 0.07), Kit.STONE.lightened(0.28), 0.2)


## 성도 — 이빙의 둑: 물고기 주둥이처럼 뾰족한 둑이 강을 둘로 가르고, 돌사람 셋이 물속에 서서 깊이를 잰다
static func _weir(k: Kit, o: Node3D) -> void:
	var river := [Vector2(-16.0, -3.4), Vector2(-11.0, -2.4), Vector2(-5.0, -1.4)]
	var far := [Vector2(-6.6, -2.8), Vector2(-1.0, -5.2), Vector2(6.0, -7.0), Vector2(16.0, -7.4)]
	var near := [Vector2(-6.6, 0.2), Vector2(-1.0, 3.0), Vector2(6.0, 4.8), Vector2(16.0, 5.8)]
	_stream(k, o, river, 4.6, false)
	_stream(k, o, far, 3.0, false, 0.33)
	_stream(k, o, near, 2.6, false, 0.35)
	_bank(k, river, 5.2)
	_bank(k, river, -5.2)
	_bank(k, far, 3.6)
	_bank(k, near, -3.2)
	# 가운데 둑: 물가에는 돌을 채운 대바구니
	var n := 13
	for i in n:
		var x := lerpf(-4.4, 15.6, (i + 0.5) / n)
		var z0 := _zat(far, x) + 3.0
		var z1 := _zat(near, x) - 2.6
		if z1 - z0 < 0.6:
			continue
		k.box(Vector3(x, 0, (z0 + z1) * 0.5), Vector3(20.0 / n + 0.06, 1.5, z1 - z0), Kit.EARTH, 1.0, Kit.EARTH.lightened(0.14))
		for z in [z0, z1]:
			k.at(Vector3(x, 0.0, z), 0.25 * sin(i * 2.1))
			k.box(Vector3.ZERO, Vector3(1.6, 1.05, 1.1), Kit.THATCH_D if i % 2 == 0 else Kit.STONE, 0.86)
			k.home()
	k.cyl(Vector3(-3.6, 0, -0.5), 1.5, 1.35, Kit.STONE.darkened(0.06), 9, 0.7)
	# 돌사람 셋
	for q in [Vector3(-12.0, 0.1, -4.6), Vector3(-9.0, 0.1, -1.0), Vector3(-7.4, 0.1, -4.4)]:
		k.cyl(q, 0.78, 2.1, Kit.STONE, 9, 0.74)
		k.cyl(q + Vector3(0, 2.1, 0), 0.50, 0.72, Kit.STONE.lightened(0.08), 9, 0.92)
		k.box(q + Vector3(0, 2.76, 0), Vector3(0.95, 0.26, 0.8), Kit.STONE.darkened(0.16))
		k.box(q + Vector3(0, 1.25, 0.56), Vector3(0.9, 0.34, 0.3), Kit.STONE.darkened(0.06))
	_pavilion(k, Vector3(9.4, 1.5, -1.0), 3.8, 3.4, 2.5)
	# 물을 받는 논
	for x in [-8.4, 2.2, 12.0]:
		k.box(Vector3(x, 0, 10.4), Vector3(8.6, 0.24, 3.0), Kit.EARTH_D)
		for j in 3:
			k.crop(Vector3(x, 0.24, 9.5 + j * 0.92), 7.9, 0.6, 0.6)
	for q in [[Vector3(-13.4, 0.1, 6.2), 4.6], [Vector3(-5.6, 0.1, 6.4), 4.0], [Vector3(-9.6, 0.1, -10.0), 4.4], [Vector3(4.6, 1.5, -1.4), 3.6]]:
		_willow_at(o, q[0], q[1])


## 강주 — 파의 벼랑 마을: 강가 바위에 기둥을 세워 지은 다락집, 꼭대기의 싸움 북
static func _stilts(k: Kit, o: Node3D, flag: Color) -> void:
	_crag(k, Vector3(-3.0, 0, -6.0), 9.6, 7.6, 53)
	_crag(k, Vector3(8.6, 0, -5.4), 6.4, 5.0, 59)
	_crag(k, Vector3(-12.0, 0, -4.0), 4.0, 3.6, 61)
	_stream(k, o, [Vector2(-15.5, 9.6), Vector2(-7.0, 8.6), Vector2(1.0, 9.0), Vector2(8.0, 8.0), Vector2(15.5, 9.2)], 3.2)
	for q in [[Vector3(-10.4, 2.8, 1.6), 0.10, 4.6], [Vector3(-4.4, 4.0, 2.8), -0.06, 5.2], [Vector3(2.4, 3.0, 2.8), 0.05, 4.8], [Vector3(9.0, 3.4, 1.8), -0.12, 5.0]]:
		var p: Vector3 = q[0]
		var w: float = q[2]
		k.at(Vector3(p.x, 0, p.z), q[1])
		for sx in [-1.0, 0.0, 1.0]:
			for z in [1.6, -1.3]:
				k.box(Vector3(sx * w * 0.44, 0, z), Vector3(0.24, p.y, 0.24), Kit.TIMBER)
		k.box(Vector3(0, p.y, 0.1), Vector3(w + 0.7, 0.24, 4.0), Kit.TIMBER_L)
		k.box(Vector3(0, p.y + 0.24, -0.4), Vector3(w - 0.4, 2.0, 2.6), Kit.TIMBER_L.darkened(0.14))
		k.box(Vector3(0, p.y + 0.3, 0.93), Vector3(1.0, 1.5, 0.1), Kit.TIMBER)
		k.box(Vector3(0, p.y + 0.72, 1.98), Vector3(w + 0.6, 0.12, 0.12), Kit.TIMBER)
		for i in 5:
			k.box(Vector3((i / 4.0 - 0.5) * (w + 0.4), p.y + 0.24, 1.98), Vector3(0.1, 0.5, 0.1), Kit.TIMBER)
		k.gable_roof(Vector3(0, p.y + 2.24, -0.2), w, 3.4, 1.8, Kit.THATCH, 0.7, Kit.TIMBER_L)
	k.home()
	# 물에서 오르는 사다리
	for i in 8:
		k.box(Vector3(-0.9 + i * 0.05, 0.3 + i * 0.44, 6.2 - i * 0.24), Vector3(1.2, 0.12, 0.26), Kit.TIMBER_L)
	# 꼭대기의 싸움 북("巴渝舞"의 북)
	var t := Vector3(-3.0, 7.3, -6.0)
	k.box(t, Vector3(6.4, 0.5, 5.4), Kit.STONE.darkened(0.12))
	k.box(t + Vector3(0, 0.5, 0), Vector3(2.0, 0.6, 2.0), Kit.TIMBER)
	k.cyl(t + Vector3(0, 1.1, 0), 1.35, 1.4, Kit.RED, 14, 1.0)
	k.cyl(t + Vector3(0, 2.5, 0), 1.3, 0.08, Kit.CLOTH, 14, 1.0)
	_pavilion(k, t + Vector3(0, 0.5, 0), 4.8, 4.2, 3.5, Kit.THATCH_D)
	k.pole(t + Vector3(2.9, 0.3, 2.2), 6.0, flag, 1.4, 2.4)
	_boat(k, Vector3(-6.4, 0.5, 8.8), 0.08, 0.72, Kit.CLOTH, false)
	_boat(k, Vector3(6.4, 0.5, 8.4), -0.1, 0.66, Kit.CLOTH, false)
	_pines(o, [Vector3(5.6, 4.4, -6.0), Vector3(11.0, 4.2, -7.0), Vector3(-12.6, 3.0, -4.6)], 3.8)


## 진창 — 돌 닭의 사당: 언덕 위의 사당과, 밤이면 별처럼 날아와 닭처럼 운다는 돌
static func _cockshrine(k: Kit, o: Node3D, flag: Color) -> void:
	_mound(k, Vector3(0, 0, -3.8), 22.0, 2.4, 13.4, 0.92)
	_mound(k, Vector3(0, 2.4, -5.0), 14.6, 2.0, 8.6, 0.92)
	_stairs(k, Vector3(0, 0, 2.6), 2.8, 2.4, 3.6)
	_stairs(k, Vector3(0, 2.4, -0.9), 2.6, 2.0, 2.2)
	_loft(k, Vector3(0, 4.4, -6.0), 7.6, 4.4, 3.0, 2.2, 0.5)
	for sx in [-1.0, 1.0]:
		k.pole(Vector3(sx * 6.0, 4.4, -2.4), 5.6, flag, 1.0, 2.0)
		# 화로
		k.cyl(Vector3(sx * 3.0, 2.4, 0.9), 0.42, 1.2, Kit.STONE.darkened(0.2), 8, 0.8)
		k.cyl(Vector3(sx * 3.0, 3.6, 0.9), 0.62, 0.35, COAL, 8, 1.15)
		k.cyl(Vector3(sx * 3.0, 3.9, 0.9), 0.34, 0.75, GLOW, 7, 0.1)
	# 받침 위의 돌 닭: 별빛이 스민 듯 누렇게 빛난다
	k.box(Vector3(8.4, 0, 6.2), Vector3(5.0, 0.8, 4.4), Kit.STONE.darkened(0.12), 0.94)
	k.box(Vector3(8.4, 0.8, 6.2), Vector3(3.2, 1.3, 2.8), Kit.STONE.lightened(0.10), 0.9)
	_cock(k, Vector3(8.2, 2.1, 6.2), PI + 0.35, 1.9, Color(0.86, 0.70, 0.36))
	# 밤마다 대답하는 꿩들
	for q in [[Vector3(-7.4, 0.0, 6.0), 0.4], [Vector3(-9.6, 0.0, 7.4), -0.7], [Vector3(-5.4, 0.0, 8.0), 1.6]]:
		_cock(k, q[0], q[1], 0.42, Color(0.58, 0.36, 0.18))
	_pines(o, [Vector3(-9.4, 2.2, -6.4), Vector3(9.4, 2.2, -7.4), Vector3(-10.6, 0.2, 2.6)], 4.0)


## 닭 한 마리(+x를 보고 선다). s = 크기
static func _cock(k: Kit, p: Vector3, yaw: float, s: float, col := Color(0.66, 0.62, 0.54)) -> void:
	k.at(p, yaw, s)
	for z in [-0.18, 0.18]:
		k.box(Vector3(0.05, 0, z), Vector3(0.12, 0.7, 0.12), col.darkened(0.2))
	k.blob(Vector3(0, 1.05, 0), 0.62, 0.80, col, 5, 0.0)
	k.at(p, yaw, s)
	_beam(k, Vector3(0.36, 1.2, 0), Vector3(0.72, 2.0, 0), 0.22, col.lightened(0.06))
	k.blob(Vector3(0.76, 2.1, 0), 0.27, 1.0, col.lightened(0.10), 6, 0.0)
	_beam(k, Vector3(0.98, 2.1, 0), Vector3(1.30, 2.04, 0), 0.07, Kit.OCHRE)
	for i in 3:
		k.box(Vector3(0.62 + i * 0.14, 2.30 + 0.06 * (1 - absi(i - 1)), 0), Vector3(0.12, 0.26, 0.08), Kit.RED, 0.6)
	k.box(Vector3(0.92, 1.72, 0), Vector3(0.12, 0.26, 0.10), Kit.RED)
	for i in 5:
		var a := 0.55 + i * 0.26
		_beam(k, Vector3(-0.40, 1.15, 0), Vector3(-0.40 - cos(a) * 1.25, 1.15 + sin(a) * 1.25, 0.05 * (i - 2)), 0.09, col.darkened(0.08 * (i % 2)))
	k.home()


## 호치 — 양산궁: 바위산 위의 궁. 시황제가 여기서 아래 길을 내려다보았다
static func _hillpalace(k: Kit, o: Node3D, flag: Color) -> void:
	_crag(k, Vector3(1.0, 0, -5.0), 10.6, 7.0, 61)
	_crag(k, Vector3(-9.6, 0, -0.6), 5.2, 3.6, 67)
	_crag(k, Vector3(10.6, 0, 0.6), 4.6, 3.0, 71)
	var y := 6.7
	k.box(Vector3(1.0, y, -5.0), Vector3(15.4, 0.7, 11.4), Kit.STONE.darkened(0.05))
	_loft(k, Vector3(1.0, y + 0.7, -6.0), 9.0, 5.6, 2.8, 1.6)
	k.box(Vector3(1.0, y + 4.4, -6.0), Vector3(6.0, 2.1, 3.6), Kit.PLASTER)
	for i in 4:
		k.box(Vector3(1.0 - 3.0 + i * 2.0, y + 4.4, -4.15), Vector3(0.26, 2.1, 0.26), Kit.RED)
	k.hip_roof(Vector3(1.0, y + 6.5, -6.0), 6.0, 3.6, 2.0, Kit.TILE, 1.0, 0.45)
	for sx in [-1.0, 1.0]:
		k.pole(Vector3(1.0 + sx * 6.8, y + 0.7, -1.0), 5.4, flag, 1.2, 2.2)
	for i in 8:
		k.box(Vector3(-5.6 + i * 1.9, y + 0.7, 0.4), Vector3(0.18, 0.9, 0.18), Kit.RED)
	k.box(Vector3(1.0, y + 1.5, 0.4), Vector3(13.6, 0.14, 0.14), Kit.RED)
	# 정자가 선 작은 봉우리와, 거기서 궁으로 오르는 지붕 덮인 길
	_pavilion(k, Vector3(-9.6, 3.6, -0.6), 3.6, 3.4, 2.4, Kit.TILE_L)
	for i in 7:
		var p := Vector3(-8.0, 3.6, -1.6).lerp(Vector3(-4.6, y + 0.6, -4.0), (i + 0.5) / 7.0)
		k.box(p + Vector3(0, -0.4, 0), Vector3(0.95, 0.5, 1.9), Kit.TIMBER_L)
		for z in [-0.85, 0.85]:
			k.box(p + Vector3(0, 0.1, z), Vector3(0.16, 1.5, 0.16), Kit.RED)
		k.box(p + Vector3(0, 1.6, 0), Vector3(1.0, 0.24, 2.4), Kit.TILE)
	# 산 아래로 난 큰길
	k.box(Vector3(0, 0, 9.4), Vector3(28.6, 0.2, 4.4), Color(0.82, 0.73, 0.56))
	_pines(o, [Vector3(-12.0, 2.6, 0.6), Vector3(12.4, 2.0, 1.4), Vector3(8.6, 4.8, -3.4), Vector3(-6.0, 0.1, 5.0)], 3.8)


## 폐구 — 위수의 둑: 성 곁을 도는 강, 높은 둑과 물문, 성으로 드는 물길
static func _dike(k: Kit, o: Node3D, flag: Color) -> void:
	var river := [Vector2(-15.5, 7.6), Vector2(-7.0, 6.6), Vector2(1.0, 7.2), Vector2(8.0, 5.8), Vector2(15.5, 6.6)]
	_stream(k, o, river, 3.9, false)
	_bank(k, river, -4.5)
	# 높은 둑(물문 자리는 비운다)
	for i in 15:
		var x := -14.4 + i * 2.06
		if absf(x - 2.4) < 2.6:
			continue
		var z := _zat(river, x) - 5.4
		k.box(Vector3(x, 0, z), Vector3(2.16, 2.7, 3.8), Kit.EARTH, 1.0, Kit.EARTH.lightened(0.14))
		k.box(Vector3(x, 0, z + 2.2), Vector3(2.16, 1.5, 0.9), Kit.STONE.darkened(0.06 + 0.08 * (i % 2)))
	# 물문: 돌기둥 둘과 들어 올린 널문, 감아올리는 틀
	for sx in [-1.0, 1.0]:
		k.box(Vector3(2.4 + sx * 2.3, 0, 1.4), Vector3(1.5, 4.0, 4.6), Kit.STONE.lightened(0.04), 0.92)
		k.box(Vector3(2.4 + sx * 1.9, 4.0, 1.4), Vector3(0.36, 2.6, 0.36), Kit.TIMBER)
	k.box(Vector3(2.4, 6.4, 1.4), Vector3(4.8, 0.4, 0.5), Kit.TIMBER)
	k.box(Vector3(2.4, 1.9, 1.8), Vector3(3.2, 3.4, 0.3), Kit.TIMBER_L)
	for i in 3:
		k.box(Vector3(2.4, 2.3 + i * 1.1, 1.98), Vector3(3.2, 0.2, 0.12), Kit.TIMBER)
	k.hip_roof(Vector3(2.4, 6.8, 1.4), 4.6, 2.2, 1.1, Kit.TILE_L, 0.7, 0.4)
	_stream(k, o, [Vector2(2.4, 4.4), Vector2(2.4, -1.0), Vector2(0.6, -5.4), Vector2(-3.4, -8.6), Vector2(-6.0, -12.0)], 1.2)
	# 둑 위의 막과 모래 자루, 버드나무
	k.at(Vector3(9.6, 2.7, 0.8), 0.1, 0.8)
	k.house(0, 4.4, 3.4, 2.0)
	k.home()
	_sacks(k, Vector3(-3.4, 2.7, 1.6), 10, 11)
	_sacks(k, Vector3(6.6, 0.0, -2.6), 9, 12)
	k.pole(Vector3(-1.4, 2.7, 1.2), 5.2, flag, 1.2, 2.0)
	for q in [[Vector3(-11.6, 2.7, 1.0), 4.4], [Vector3(-7.4, 2.7, 0.8), 4.0], [Vector3(13.2, 2.7, 0.4), 4.4], [Vector3(-11.0, 0.1, -6.4), 5.0]]:
		_willow_at(o, q[0], q[1])


## 함양 — 열두 금인: 천하의 병기를 녹여 세운 거인들과, 그 뒤의 불탄 궁
static func _giants(k: Kit) -> void:
	k.box(Vector3(0, 0, 4.0), Vector3(29.0, 0.3, 14.6), Kit.STONE.lightened(0.08), 0.99)
	_mound(k, Vector3(0, 0, -7.2), 27.0, 2.8, 7.6, 0.96)
	# 타다 남은 기둥과 무너진 벽
	for i in 8:
		for j in 2:
			var h := 0.7 + 2.9 * absf(sin(i * 2.3 + j * 1.7))
			k.cyl(Vector3(-11.6 + i * 3.3, 2.8, -9.4 + j * 4.2), 0.42, h, COAL.lightened(0.05 * (i % 3)), 7, 0.86)
	for q in [[Vector3(-8.0, 0, -7.2), 5.0, 2.2], [Vector3(6.6, 0, -8.6), 6.4, 3.0]]:
		k.box(Vector3(q[0].x, 2.8, q[0].z), Vector3(q[1], q[2], 0.5), Kit.PLASTER.darkened(0.42), 0.8)
	_beam(k, Vector3(-3.6, 2.9, -5.6), Vector3(1.4, 5.0, -8.6), 0.30, COAL)
	_beam(k, Vector3(9.8, 2.9, -5.4), Vector3(12.4, 4.6, -8.8), 0.28, COAL.lightened(0.06))
	_beam(k, Vector3(-12.0, 2.95, -5.0), Vector3(-6.4, 3.1, -4.6), 0.30, COAL)
	for i in 9:
		k.at(Vector3(-11.0 + i * 2.8, 2.8, -5.2 + 0.8 * sin(i * 2.7)), i * 0.9)
		k.box(Vector3.ZERO, Vector3(1.0, 0.4, 0.8), Kit.TILE.lightened(0.06 * (i % 3)), 0.8)
	k.home()
	# 열두 거인: 여섯씩 두 줄
	for j in 2:
		for i in 6:
			_bronze(k, Vector3(-12.0 + i * 4.8, 0.3, 0.2 + j * 6.6), 1.16 if j == 0 else 1.0, i + j * 6)


static func _bronze(k: Kit, p: Vector3, s: float, n: int) -> void:
	var c := Color(0.34, 0.45, 0.39).lerp(Color(0.46, 0.42, 0.30), 0.25 + 0.2 * sin(n * 1.9))
	var gold := Color(0.70, 0.55, 0.28)
	k.at(p, 0.0, s)
	k.box(Vector3.ZERO, Vector3(2.5, 0.8, 2.1), Kit.STONE, 0.94)
	k.cyl(Vector3(0, 0.8, 0), 1.02, 2.5, c, 11, 0.74)
	k.cyl(Vector3(0, 3.1, 0), 0.82, 0.26, gold, 11, 1.0)
	k.cyl(Vector3(0, 3.3, 0), 0.78, 1.35, c.lightened(0.05), 11, 1.10)
	k.cyl(Vector3(0, 4.65, 0), 0.84, 0.28, c.lightened(0.02), 11, 0.5)
	# 두 손을 앞에 모아 홀을 쥔다
	for sx in [-1.0, 1.0]:
		_beam(k, Vector3(sx * 0.92, 4.45, 0.0), Vector3(sx * 0.80, 3.65, 0.40), 0.22, c)
		_beam(k, Vector3(sx * 0.80, 3.65, 0.40), Vector3(sx * 0.12, 3.75, 0.92), 0.19, c.lightened(0.03))
	k.box(Vector3(0, 3.45, 0.98), Vector3(0.20, 1.7, 0.14), gold)
	k.cyl(Vector3(0, 4.86, 0.04), 0.40, 0.78, c.lightened(0.12), 10, 0.94)
	k.box(Vector3(0, 5.12, 0.42), Vector3(0.44, 0.10, 0.10), c.darkened(0.35))
	k.box(Vector3(0, 5.62, 0), Vector3(0.96, 0.22, 0.84), c.darkened(0.18))
	k.box(Vector3(0, 5.84, -0.1), Vector3(0.42, 0.42, 0.42), c.darkened(0.10), 0.7)
	k.home()


## 역양 — 정국거: 들을 가로지르는 큰 물길, 물문과 두레, 물이 닿는 논밭
static func _canal(k: Kit, o: Node3D) -> void:
	var main := [Vector2(-15.5, -3.0), Vector2(-7.0, -2.2), Vector2(2.0, -2.8), Vector2(9.0, -1.8), Vector2(15.5, -2.4)]
	_stream(k, o, main, 2.5)
	for i in 3:
		var x := -9.4 + i * 9.4
		_stream(k, o, [Vector2(x, 0.8), Vector2(x + 0.2, 5.0), Vector2(x, 11.6)], 0.62)
		# 물문
		for sx in [-1.0, 1.0]:
			k.box(Vector3(x + sx * 1.0, 0, 1.0), Vector3(0.5, 2.0, 0.7), Kit.STONE)
		k.box(Vector3(x, 1.0, 1.0), Vector3(1.5, 1.1, 0.16), Kit.TIMBER_L)
		k.box(Vector3(x, 2.0, 1.0), Vector3(2.6, 0.24, 0.4), Kit.TIMBER)
	for x in [-13.2, -4.7, 4.7, 13.0]:
		var w := 6.2 if absf(x) < 10.0 else 4.0
		for z in [4.0, 9.0]:
			k.box(Vector3(x, 0, z), Vector3(w, 0.26, 4.2), Kit.EARTH_D)
			for j in 4:
				k.crop(Vector3(x, 0.26, z - 1.55 + j * 1.02), w - 0.7, 0.66, 0.78)
	for x in [-9.6, 1.4]:
		k.box(Vector3(x, 0, -9.0), Vector3(9.6, 0.26, 4.4), Kit.EARTH_D)
		for j in 4:
			k.crop(Vector3(x, 0.26, -10.6 + j * 1.06), 8.9, 0.68, 0.78)
	# 두레(桔槔): 기둥에 긴 막대를 걸어 물을 푼다
	for q in [[Vector3(-5.6, 0, -6.0), 1.0], [Vector3(5.4, 0, -6.0), -1.0]]:
		var p: Vector3 = q[0]
		var s: float = q[1]
		k.box(p, Vector3(0.3, 3.4, 0.3), Kit.TIMBER)
		_beam(k, p + Vector3(-1.8 * s, 2.5, -0.9), p + Vector3(2.6 * s, 4.5, 1.6), 0.11, Kit.TIMBER_L)
		k.box(p + Vector3(-1.8 * s, 1.9, -0.9), Vector3(0.7, 0.6, 0.6), Kit.STONE)
		_beam(k, p + Vector3(2.6 * s, 4.5, 1.6), p + Vector3(2.6 * s, 1.0, 1.7), 0.04, Kit.CLOTH)
		k.cyl(p + Vector3(2.6 * s, 0.45, 1.7), 0.36, 0.55, Kit.TIMBER, 8, 1.15)
	# 널다리와 곳간
	k.box(Vector3(9.6, 0.62, -2.0), Vector3(2.2, 0.24, 7.4), Kit.TIMBER_L)
	for sx in [-1.0, 1.0]:
		k.box(Vector3(9.6 + sx * 1.1, 0.86, -2.0), Vector3(0.12, 0.6, 7.4), Kit.TIMBER)
	k.at(Vector3(11.4, 0, -8.6), 0.0, 1.35)
	k.granary()
	k.home()
	for q in [[Vector3(-14.0, 0.1, -7.0), 4.6], [Vector3(14.6, 0.1, -6.0), 4.2]]:
		_willow_at(o, q[0], q[1])


## 고노 — 불타는 물: 검은 기름이 뜬 못 위에서 불길이 일고, 사람들이 기름을 떠 단지에 담는다
static func _oilseep(k: Kit, o: Node3D, flag: Color) -> void:
	_crag(k, Vector3(-7.0, 0, -7.0), 5.6, 4.6, 83)
	_crag(k, Vector3(4.0, 0, -8.0), 6.4, 5.6, 89)
	_pond(k, o, Vector3(-0.6, 0, 1.6), 8.6, 5.6, ROCK_D)
	for q in [[Vector3(-1.4, 0.32, 1.0), 4.6], [Vector3(3.2, 0.31, 3.0), 2.8], [Vector3(-5.0, 0.31, 3.0), 2.2]]:
		k.cyl(q[0], q[1], 0.10, COAL, 22, 0.96)
	for q in [[Vector3(-3.0, 0.4, 0.2), 1.3], [Vector3(-1.2, 0.4, 1.6), 1.0], [Vector3(0.8, 0.4, -0.4), 1.5], [Vector3(2.4, 0.4, 2.6), 0.8], [Vector3(-4.6, 0.4, 2.8), 0.7], [Vector3(3.8, 0.4, 0.6), 0.9]]:
		_flame(k, q[0], q[1])
	# 기름 단지와 떠내는 막, 길가의 등불
	_jars(k, Vector3(7.6, 0, 6.6), 12)
	_jars(k, Vector3(-10.8, 0, 6.8), 8)
	k.at(Vector3(10.0, 0, -1.6), -0.5, 0.95)
	k.house(0, 4.8, 3.6, 2.1)
	k.home()
	for q in [Vector3(-7.4, 0, 8.6), Vector3(-0.6, 0, 9.4), Vector3(6.0, 0, 9.0)]:
		k.box(q, Vector3(0.22, 2.3, 0.22), Kit.TIMBER)
		k.cyl(q + Vector3(0, 2.3, 0), 0.40, 0.28, COAL, 8, 1.2)
		_flame(k, q + Vector3(0, 2.5, 0), 0.42)
	k.pole(Vector3(11.6, 0, 3.4), 6.2, flag, 1.2, 2.1)


static func _flame(k: Kit, p: Vector3, s: float) -> void:
	k.cyl(p, 0.62 * s, 1.1 * s, GLOW, 7, 0.55)
	k.cyl(p + Vector3(0, 1.1 * s, 0), 0.34 * s, 1.0 * s, Color(1.0, 0.62, 0.20), 7, 0.0)
	k.cyl(p + Vector3(0.36 * s, 0, 0.30 * s), 0.34 * s, 1.3 * s, Color(1.0, 0.72, 0.30), 6, 0.0)


## 평양 — 요임금의 관상대: 반달로 늘어선 흙기둥 열셋. 어느 틈으로 해가 뜨는지 보아 씨 뿌릴 날을 안다
static func _stargazer(k: Kit, o: Node3D) -> void:
	k.cyl(Vector3(0, 0, -0.8), 11.4, 1.3, Kit.EARTH, 32, 0.97)
	k.cyl(Vector3(0, 1.3, -0.8), 8.9, 1.0, Kit.EARTH.lightened(0.06), 32, 0.97)
	k.cyl(Vector3(0, 2.24, -0.8), 8.6, 0.14, Kit.STONE.lightened(0.16), 32, 1.0)
	for i in 13:
		var a := lerpf(0.07, 0.93, i / 12.0) * PI
		k.at(Vector3(cos(a) * 7.3, 2.3, -0.8 - sin(a) * 7.3), a - PI * 0.5)
		var h := 5.0 + 0.5 * sin(i * 1.7)
		k.box(Vector3.ZERO, Vector3(1.05, h, 1.5), Kit.EARTH.darkened(0.08), 0.94, Kit.EARTH.lightened(0.16))
		k.box(Vector3(0, h * 0.72, 0), Vector3(1.10, 0.22, 1.55), Kit.RED.darkened(0.1))
	k.home()
	# 가운데: 해를 보는 둥근 돌과 그림자를 재는 기둥
	k.cyl(Vector3(0, 2.3, 1.0), 1.5, 0.4, Kit.STONE.lightened(0.10), 16, 0.94)
	for i in 6:
		k.box(Vector3(0, 2.3 + i * 0.85, -2.6), Vector3(0.24, 0.85, 0.24), Kit.RED if i % 2 == 0 else COAL)
	k.box(Vector3(0, 2.3, -1.0), Vector3(0.5, 0.30, 3.2), Kit.STONE.lightened(0.24))
	_stairs(k, Vector3(0, 0, 8.0), 2.8, 2.3, 3.4)
	# 해를 기다리는 늙은 벼슬아치
	k.cyl(Vector3(0, 2.7, 1.0), 0.46, 1.25, Color(0.86, 0.82, 0.74), 8, 0.6)
	k.cyl(Vector3(0, 3.95, 1.0), 0.24, 0.42, Color(0.80, 0.64, 0.50), 8, 0.85)
	k.box(Vector3(0, 4.35, 1.0), Vector3(0.44, 0.22, 0.36), COAL)
	_leaf_at(o, Vector3(-11.6, 0, 7.6), 4.4)
	_leaf_at(o, Vector3(11.8, 0, 8.0), 4.0)


# ------------------------------------------------------------------ 온 천하 한 장에 새로 들어온 다섯
## 서 있는 사람 하나(옷자락·머리·상투)
static func _figure(k: Kit, p: Vector3, robe: Color, s := 1.0, bow := false) -> void:
	k.cyl(p, 0.44 * s, (0.85 if bow else 1.25) * s, robe, 8, 0.55)
	var y := (0.85 if bow else 1.25) * s
	var f := 0.30 * s if bow else 0.0
	k.cyl(p + Vector3(0, y, f), 0.23 * s, 0.40 * s, Color(0.82, 0.65, 0.50), 8, 0.88)
	k.box(p + Vector3(0, y + 0.38 * s, f), Vector3(0.30, 0.18, 0.28) * s, COAL, 0.8)


## 수무 — 녹대의 터: 층층이 쌓았던 대가 불에 타 검게 무너지고, 숯기둥 사이로 풀과 마른 나무가 자랐다
static func _ruinterrace(k: Kit, o: Node3D) -> void:
	var burnt := Kit.EARTH.lerp(COAL, 0.42)
	k.box(Vector3(0, 0, -2.4), Vector3(26.0, 3.0, 17.0), burnt.lightened(0.05), 0.90, burnt.lightened(0.16))
	k.box(Vector3(-0.8, 3.0, -3.2), Vector3(18.6, 2.8, 11.6), burnt, 0.88, burnt.lightened(0.10))
	k.box(Vector3(-2.0, 5.8, -3.8), Vector3(11.0, 2.2, 7.0), burnt.darkened(0.10), 0.84, burnt.lightened(0.06))
	# 다진 켜와 갈라져 흘러내린 자리
	for i in 5:
		var t := i / 5.0
		k.box(Vector3(0, 0.5 + t * 2.4, -2.4), Vector3(26.0 * (1.0 - 0.09 * t) + 0.1, 0.13, 17.0 * (1.0 - 0.09 * t) + 0.1), burnt.darkened(0.22))
	for q in [[Vector3(8.6, 0, 6.0), 4.6, 2.6], [Vector3(-9.8, 0, 6.2), 3.8, 2.0], [Vector3(11.6, 0, -4.0), 4.0, 2.4], [Vector3(5.8, 3.0, 2.0), 3.4, 1.8]]:
		k.cyl(q[0], q[1], q[2], burnt.lightened(0.10), 9, 0.22)
	_stairs(k, Vector3(-1.6, 0, 5.6), 3.4, 3.0, 5.0)
	_stairs(k, Vector3(-1.6, 3.0, 2.2), 2.8, 2.6, 2.4)
	# 숯이 된 기둥: 서 있는 것, 부러진 것, 누운 것
	for i in 7:
		for j in 2:
			var h := 1.0 + 3.0 * absf(sin(i * 1.9 + j * 2.6))
			k.cyl(Vector3(-6.4 + i * 1.5, 8.0, -6.2 + j * 4.8), 0.30, h, COAL.lightened(0.05 * (i % 3)), 7, 0.78)
	_beam(k, Vector3(-5.6, 8.2, -1.2), Vector3(0.4, 11.0, -5.8), 0.26, COAL)
	_beam(k, Vector3(2.6, 8.1, -1.6), Vector3(6.8, 5.9, 1.4), 0.28, COAL.lightened(0.05))
	_beam(k, Vector3(-9.8, 5.9, 0.8), Vector3(-5.4, 6.1, 1.6), 0.28, COAL.lightened(0.03))
	_beam(k, Vector3(5.6, 3.2, 4.4), Vector3(10.4, 1.4, 7.4), 0.28, COAL)
	k.box(Vector3(-2.0, 8.0, -6.6), Vector3(5.2, 2.4, 0.5), Kit.PLASTER.darkened(0.48), 0.72)
	k.box(Vector3(-6.8, 5.8, -4.6), Vector3(0.5, 1.9, 4.4), Kit.PLASTER.darkened(0.42), 0.76)
	# 깨진 기와와 그을린 청동 솥
	for i in 13:
		k.at(Vector3(-8.0 + i * 1.5, 3.02 if i % 2 == 0 else 0.0, (1.9 if i % 2 == 0 else 7.4) + 0.7 * sin(i * 2.7)), i * 0.9)
		k.box(Vector3.ZERO, Vector3(0.9, 0.32, 0.7), Kit.TILE.lightened(0.05 * (i % 3)), 0.8)
	k.home()
	var bronze := Color(0.36, 0.45, 0.38)
	for sx in [-1.0, 1.0]:
		var c := Vector3(-1.6 + sx * 5.2, 0.2, 9.0)
		for q in [Vector3(-0.5, 0, -0.4), Vector3(0.5, 0, -0.4), Vector3(0, 0, 0.55)]:
			k.cyl(c + q, 0.16, 0.9, bronze.darkened(0.12), 6, 1.1)
		k.cyl(c + Vector3(0, 0.8, 0), 0.82, 0.95, bronze, 11, 1.14)
		k.cyl(c + Vector3(0, 1.72, 0), 0.98, 0.14, bronze.lightened(0.10), 11, 1.0)
	# 돌 틈의 풀과 마른 나무, 어린 소나무
	for i in 24:
		var p := Vector3(-12.0 + i * 1.04, [0.0, 3.0, 0.0, 5.8][i % 4], [7.2, 1.7, 9.6, -0.6][i % 4] + 0.6 * sin(i * 3.1))
		k.blob(p, 0.42 + 0.14 * (i % 3), 0.62, Color(0.47, 0.50, 0.30).lightened(0.05 * (i % 3)), i + 5, 0.4, 6, 3)
	for q in [Vector3(7.6, 3.0, -5.4), Vector3(-11.0, 0, 8.6)]:
		_beam(k, q, q + Vector3(0.4, 3.2, 0.2), 0.20, Color(0.30, 0.25, 0.21))
		for b in [Vector3(1.6, 1.7, 0.3), Vector3(-1.3, 2.0, 0.5), Vector3(0.5, 2.4, -1.1), Vector3(-0.5, 1.2, 1.2)]:
			_beam(k, q + Vector3(0.25, 2.1, 0.12), q + Vector3(0.25, 2.1, 0.12) + b, 0.08, Color(0.30, 0.25, 0.21))
	_pines(o, [Vector3(10.8, 0.0, 9.0), Vector3(-12.2, 0.0, 1.0)], 3.4)


## 계 — 곽외의 궁: 스승을 모신 궁과 책 읽는 정자, 문 앞에 수레를 대고 줄지어 찾아온 선비들
static func _goldterrace(k: Kit, o: Node3D, flag: Color) -> void:
	k.box(Vector3(0, 0, 0), Vector3(28.0, 0.22, 23.0), Color(0.82, 0.75, 0.60))
	_mound(k, Vector3(0, 0, -5.4), 20.0, 2.6, 11.0, 0.95)
	k.box(Vector3(0, 2.52, -5.4), Vector3(19.4, 0.2, 10.6), Kit.STONE.lightened(0.20), 0.99)
	_mound(k, Vector3(0, 2.6, -6.2), 13.4, 2.0, 7.4, 0.96)
	_loft(k, Vector3(0, 4.6, -6.2), 11.0, 5.6, 3.2, 2.0, 0.55)
	k.box(Vector3(0, 9.0, -6.2), Vector3(5.6, 1.7, 3.2), Kit.PLASTER)
	for i in 4:
		k.box(Vector3(-2.5 + i * 1.67, 9.0, -4.55), Vector3(0.24, 1.7, 0.24), Kit.RED)
	k.hip_roof(Vector3(0, 10.7, -6.2), 5.6, 3.2, 1.8, Kit.TILE, 1.0, 0.45)
	_stairs(k, Vector3(0, 0, 0.0), 4.4, 2.6, 3.8)
	_stairs(k, Vector3(0, 2.6, -2.6), 3.4, 2.0, 2.0)
	# 양옆의 책 정자
	for sx in [-1.0, 1.0]:
		_pavilion(k, Vector3(sx * 8.0, 2.7, -5.2), 3.4, 3.8, 2.5, Kit.TILE_L)
		k.box(Vector3(sx * 8.0, 2.7, -6.2), Vector3(2.4, 1.5, 0.5), Kit.TIMBER)
		for i in 9:                                      # 시렁에 쌓은 대쪽 책
			k.cyl(Vector3(sx * 8.0 - 0.95 + (i % 5) * 0.46, 3.0 + 0.62 * int(i / 5.0), -5.9), 0.17, 0.44, Color(0.80, 0.68, 0.42).darkened(0.05 * (i % 3)), 7, 1.0)
		k.pole(Vector3(sx * 5.4, 2.7, -0.9), 6.4, flag, 1.2, 2.2)
	# 단 위의 스승과, 자리를 내려 절하는 임금
	k.box(Vector3(0, 4.72, -2.9), Vector3(4.6, 0.10, 1.5), Color(0.72, 0.60, 0.34))
	_figure(k, Vector3(0, 4.8, -3.2), Color(0.74, 0.72, 0.66), 1.05)
	k.box(Vector3(0, 2.76, 0.2), Vector3(2.4, 0.08, 1.4), Color(0.72, 0.60, 0.34))
	_figure(k, Vector3(0, 2.80, 0.4), Color(0.50, 0.13, 0.11), 1.05, true)
	# 앞마당: 담과 대문, 기다리는 선비들, 매어 둔 말과 수레
	for sx in [-1.0, 1.0]:
		k.box(Vector3(sx * 8.8, 0, 10.4), Vector3(10.4, 1.9, 0.7), Kit.PLASTER)
		k.gable_roof(Vector3(sx * 8.8, 1.9, 10.4), 10.4, 0.8, 0.5, Kit.TILE, 0.3, Kit.PLASTER)
		k.box(Vector3(sx * 13.7, 0, 4.0), Vector3(0.7, 1.7, 12.4), Kit.PLASTER)
		k.box(Vector3(sx * 13.7, 1.7, 4.0), Vector3(1.1, 0.34, 12.6), Kit.TILE, 0.7)
		k.box(Vector3(sx * 2.9, 0, 10.4), Vector3(0.62, 3.6, 0.62), Kit.RED)
	k.box(Vector3(0, 3.3, 10.4), Vector3(7.0, 0.5, 0.7), Kit.TIMBER)
	k.hip_roof(Vector3(0, 3.7, 10.4), 6.6, 1.6, 1.2, Kit.TILE, 0.8, 0.7)
	var robes := [Kit.INDIGO, Color(0.55, 0.47, 0.34), Color(0.36, 0.42, 0.34), Color(0.62, 0.55, 0.46), Color(0.44, 0.30, 0.24)]
	for i in 5:
		_figure(k, Vector3(-3.4 + (i % 2) * 1.5, 0.22, 4.4 + i * 1.1), robes[i], 0.96, i == 0)
	for i in 2:
		var c := Vector3(6.4 + i * 3.8, 0.22, 6.6 - i * 1.4)
		k.horse(c, PI * 0.5, [Color(0.42, 0.27, 0.16), Color(0.24, 0.20, 0.18)][i])
	k.box(Vector3(-8.8, 0.9, 6.0), Vector3(3.0, 0.3, 2.0), Kit.TIMBER)
	k.box(Vector3(-8.8, 1.2, 6.0), Vector3(1.8, 1.4, 1.7), Kit.INDIGO.darkened(0.1), 0.9)
	k.hip_roof(Vector3(-8.8, 2.6, 6.0), 1.9, 1.8, 0.7, Kit.TIMBER, 0.4, 0.0)
	for sz in [-1.15, 1.15]:
		k.at(Vector3(-8.8, 0.95, 6.0 + sz), 0.0)
		for i in 10:
			var a := TAU * i / 10.0
			k.box(Vector3(cos(a) * 0.86, sin(a) * 0.86 - 0.12, 0), Vector3(0.36, 0.24, 0.16), Kit.TIMBER.darkened(0.12))
		k.box(Vector3(0, -0.05, 0), Vector3(1.6, 0.10, 0.10), Kit.TIMBER_L)
		k.box(Vector3(0, -0.80, 0), Vector3(0.10, 1.6, 0.10), Kit.TIMBER_L)
	k.home()
	_leaf_at(o, Vector3(-11.8, 0.2, 1.4), 4.0)
	_leaf_at(o, Vector3(11.9, 0.2, 1.0), 4.4)


## 육 — 고요의 무덤: 풀 덮인 둥근 무덤과 소나무, 길 양옆에 선 외뿔 짐승 돌상(잘못한 사람을 들이받는다는 짐승)
static func _judgetomb(k: Kit, o: Node3D) -> void:
	var turf := Color(0.50, 0.53, 0.33)
	k.cyl(Vector3(0, 0, -3.6), 9.6, 0.7, Kit.STONE.darkened(0.04), 28, 0.98)
	k.cyl(Vector3(0, 0.7, -3.6), 9.0, 2.2, turf.darkened(0.06), 28, 0.86, 0.3)
	k.cyl(Vector3(0, 2.9, -3.6), 7.74, 1.9, turf, 28, 0.74, 0.5)
	k.cyl(Vector3(0, 4.8, -3.6), 5.73, 1.2, turf.lightened(0.05), 28, 0.42, 0.8)
	k.cyl(Vector3(0, 6.0, -3.6), 2.4, 0.4, turf.lightened(0.08), 20, 0.2, 1.0)
	# 앞의 돌길과 제상, 작은 사당
	for i in 9:
		k.box(Vector3(0.10 * sin(i * 2.3), 0, 4.8 + i * 0.86), Vector3(2.6 - 0.2 * (i % 2), 0.20, 0.74), Kit.STONE.lightened(0.10 + 0.05 * (i % 3)), 0.96)
	k.box(Vector3(0, 0, 5.4), Vector3(3.4, 0.9, 1.3), Kit.STONE.lightened(0.05), 0.96)
	k.box(Vector3(0, 0.9, 5.4), Vector3(3.8, 0.24, 1.6), Kit.STONE.lightened(0.18))
	k.cyl(Vector3(0, 1.14, 5.4), 0.34, 0.5, Color(0.36, 0.45, 0.38), 9, 1.25)
	for sx in [-0.9, 0.9]:
		k.cyl(Vector3(sx, 1.14, 5.4), 0.26, 0.16, Kit.OCHRE.darkened(0.1), 8, 1.2)
	# 외뿔 짐승: 앉은 돌상 한 쌍(가까이)과 엎드린 돌상 한 쌍(멀리)
	for sx in [-1.0, 1.0]:
		_onehorn(k, Vector3(sx * 3.6, 0, 8.0), -sx * 0.35, 1.25)
		_onehorn(k, Vector3(sx * 4.4, 0, 11.0), -sx * 0.2, 1.0)
		# 돌 난간
		for i in 6:
			var a := lerpf(0.30, 1.18, i / 5.0)
			k.box(Vector3(sx * cos(a) * 11.0, 0, -3.6 + sin(a) * 11.0), Vector3(0.44, 1.2, 0.44), Kit.STONE.lightened(0.08), 0.9)
	# 사당(왼쪽)과 재판 이야기를 새긴 나무 현판
	k.at(Vector3(-9.6, 0, 6.2), 0.45)
	k.box(Vector3.ZERO, Vector3(5.0, 0.5, 4.0), Kit.STONE)
	_loft(k, Vector3(0, 0.5, 0), 4.0, 3.0, 2.3, 1.4, 0.45)
	k.box(Vector3(0, 2.3, 1.62), Vector3(1.5, 0.5, 0.12), Kit.TIMBER, 1.0, Kit.OCHRE)
	k.home()
	_pines(o, [Vector3(-8.8, 0, -9.6), Vector3(8.6, 0, -10.0), Vector3(11.4, 0, -3.4), Vector3(-11.6, 0, -2.8), Vector3(10.6, 0, 5.8)], 4.2)
	_leaf_at(o, Vector3(0.6, 0, -12.6), 4.2)


## 앉은 외뿔 짐승 돌상
static func _onehorn(k: Kit, p: Vector3, yaw: float, s: float) -> void:
	var c := Kit.STONE.lightened(0.06)
	k.at(p, yaw, s)
	k.box(Vector3.ZERO, Vector3(1.7, 0.5, 2.3), Kit.STONE.darkened(0.08), 0.96)
	k.box(Vector3(0, 0.5, -0.45), Vector3(1.15, 1.0, 1.1), c, 0.78)            # 엉덩이
	k.box(Vector3(0, 0.9, 0.05), Vector3(0.95, 1.15, 1.0), c.lightened(0.04), 0.82)   # 가슴
	for sx in [-0.32, 0.32]:
		k.box(Vector3(sx, 0.5, 0.62), Vector3(0.30, 1.2, 0.34), c.darkened(0.04), 0.9)
		k.box(Vector3(sx * 1.25, 0.5, 0.05), Vector3(0.34, 0.42, 1.1), c.darkened(0.05), 0.9)
		k.box(Vector3(sx * 0.95, 2.72, 0.28), Vector3(0.16, 0.34, 0.14), c, 0.4)
	k.box(Vector3(0, 1.95, 0.42), Vector3(0.78, 0.80, 0.86), c.lightened(0.06), 0.86)     # 머리
	k.box(Vector3(0, 1.98, 0.92), Vector3(0.50, 0.40, 0.40), c.darkened(0.03), 0.9)       # 주둥이
	_beam(k, Vector3(0, 2.70, 0.62), Vector3(0, 3.55, 1.02), 0.085, c.lightened(0.16))    # 외뿔
	_beam(k, Vector3(0, 0.9, -1.0), Vector3(0, 2.0, -1.12), 0.12, c.darkened(0.06))       # 말아 올린 꼬리
	k.home()


## 강릉 — 영도의 편종: 전각 앞 너른 단에 세 층으로 건 청동 종, 큰 북과 비파 자리
static func _bells(k: Kit, o: Node3D, flag: Color) -> void:
	k.box(Vector3(0, 0, 0), Vector3(26.0, 0.9, 20.0), Kit.EARTH_D, 0.98, Kit.STONE.lightened(0.16))
	k.box(Vector3(0, 0.9, 1.6), Vector3(22.0, 0.5, 13.0), Kit.TIMBER, 1.0, Kit.TIMBER_L.darkened(0.06))
	# 뒤의 전각: 붉은 기둥이 늘어선 긴 집
	_mound(k, Vector3(0, 0.9, -7.0), 21.0, 1.1, 5.4, 0.98)
	k.box(Vector3(0, 2.0, -8.0), Vector3(18.0, 3.4, 3.0), Kit.PLASTER)
	for i in 8:
		k.cyl(Vector3(-9.1 + i * 2.6, 2.0, -5.2), 0.24, 3.4, Kit.RED, 9, 0.95)
	k.box(Vector3(0, 5.2, -7.0), Vector3(19.4, 0.36, 5.0), Kit.TIMBER)
	k.hip_roof(Vector3(0, 5.5, -7.0), 18.8, 4.6, 2.5, Kit.TILE, 1.2, 0.72)
	_stairs(k, Vector3(0, 0.9, -4.4), 3.4, 1.1, 1.3)
	# 종틀: 세 층, 오른쪽에서 앞으로 꺾인다
	var bronze := Color(0.72, 0.58, 0.28)
	var wood := Color(0.52, 0.13, 0.10)
	for q in [[Vector3(-8.2, 1.4, -1.2), Vector3(7.6, 1.4, -1.2)], [Vector3(8.4, 1.4, -0.8), Vector3(8.4, 1.4, 6.8)]]:
		var a: Vector3 = q[0]
		var b: Vector3 = q[1]
		var along := (b - a).normalized()
		var len := a.distance_to(b)
		for tier in 3:
			var y: float = [2.05, 3.85, 5.15][tier]
			var mid := (a + b) * 0.5 + Vector3(0, y, 0)
			k.box(mid, Vector3(maxf(0.30, absf(along.x) * len), 0.28, maxf(0.30, absf(along.z) * len)), wood)
			for e in [a, b]:                              # 틀 끝의 청동 마구리
				k.box(e + Vector3(0, y - 0.06, 0), Vector3(0.52, 0.42, 0.52), bronze.lightened(0.12))
			var n: int = int(len / [1.62, 1.12, 0.84][tier])
			for i in n:
				var p := a + along * (len * (i + 0.5) / n) + Vector3(0, y, 0)
				var r: float = lerpf([0.72, 0.46, 0.30][tier], [0.48, 0.32, 0.22][tier], float(i) / maxf(1.0, n - 1.0))
				var h := r * 2.05
				k.cyl(p + Vector3(0, -h - 0.10, 0), r, h, bronze.lerp(Color(0.42, 0.54, 0.45), 0.42 * absf(sin(i * 1.7 + tier))), 11, 0.74)
				k.cyl(p + Vector3(0, -h - 0.10, 0), r * 1.04, 0.07, bronze.lightened(0.20), 11, 1.0)
				k.box(p + Vector3(0, -0.12, 0), Vector3(0.11, 0.18, 0.11), wood)
		for e in [a, b]:
			k.box(e, Vector3(0.5, 5.5, 0.5), wood)
			k.box(e, Vector3(1.2, 0.4, 1.2), Kit.STONE.lightened(0.06))
	# 세워 놓은 큰 북
	k.box(Vector3(-9.0, 1.4, 4.4), Vector3(1.6, 0.5, 1.6), Kit.TIMBER)
	k.box(Vector3(-9.0, 1.4, 4.4), Vector3(0.24, 4.8, 0.24), Kit.RED)
	k.cyl(Vector3(-9.0, 2.9, 4.4), 1.25, 1.5, Kit.RED, 14, 1.0)
	k.cyl(Vector3(-9.0, 4.4, 4.4), 1.2, 0.06, Kit.CLOTH, 14, 1.0)
	_figure(k, Vector3(-7.2, 1.4, 4.8), Color(0.72, 0.62, 0.40), 1.0)
	# 종 치는 사람 넷과 비파 자리 셋
	var robes := [Color(0.62, 0.20, 0.14), Color(0.72, 0.62, 0.40), Color(0.30, 0.36, 0.40), Color(0.62, 0.20, 0.14)]
	for i in 4:
		_figure(k, Vector3(-6.2 + i * 3.7, 1.4, 0.7), robes[i], 1.0)
		_beam(k, Vector3(-5.9 + i * 3.7, 2.5, 0.4), Vector3(-5.4 + i * 3.7, 3.1, -0.7), 0.06, Kit.TIMBER_L)
	for i in 3:
		var c := Vector3(-4.0 + i * 3.4, 1.44, 4.6)
		k.box(c, Vector3(2.4, 0.08, 1.8), Color(0.78, 0.66, 0.38))
		_figure(k, c + Vector3(0, 0.05, -0.4), [Color(0.44, 0.50, 0.42), Color(0.70, 0.45, 0.36), Color(0.36, 0.34, 0.46)][i], 1.0, true)
		k.box(c + Vector3(0, 0.42, 0.52), Vector3(2.0, 0.16, 0.5), Kit.TIMBER, 1.0, Kit.TIMBER_L)
	for sx in [-1.0, 1.0]:
		k.pole(Vector3(sx * 11.8, 0.9, 8.6), 7.0, flag, 1.2, 2.4)
	_stairs(k, Vector3(0, 0, 8.4), 5.0, 1.4, 2.6)
	_willow_at(o, Vector3(-12.8, 0.0, 10.4), 4.4)
	_willow_at(o, Vector3(12.6, 0.0, 10.8), 4.8)


## 회계 — 합려의 검못: 갈라진 두 벼랑 사이의 좁고 깊은 물, 바위에 꽂힌 칼, 벼랑을 잇는 돌다리
static func _swordpool(k: Kit, o: Node3D) -> void:
	_stream(k, o, [Vector2(1.4, -10.6), Vector2(0.4, -6.0), Vector2(-0.5, -1.4), Vector2(0.2, 2.6)], 1.5, false, 0.32)
	_pond(k, o, Vector3(0.4, 0, 6.2), 5.6, 3.6, ROCK.lightened(0.08))
	# 두 벼랑: 못 쪽 낯이 칼로 벤 듯 곧다
	for sx in [-1.0, 1.0]:
		var hs := [9.6, 8.2, 6.6, 4.4] if sx < 0.0 else [8.4, 9.8, 7.2, 5.0]
		for i in 4:
			var z := -9.4 + i * 3.7
			var w: float = [8.6, 8.0, 7.0, 5.4][i]
			var h: float = hs[i]
			var col := ROCK.lerp(ROCK_D, 0.28 + 0.13 * ((i * 2 + (1 if sx > 0.0 else 0)) % 4))
			var x: float = sx * (2.3 + w * 0.5) - 0.3 * sin(i * 1.9)
			k.box(Vector3(x, 0, z), Vector3(w, h, 4.1), col, 0.90, Color(0.50, 0.53, 0.36))
			k.box(Vector3(x + sx * w * 0.22, 0, z + 0.6), Vector3(w * 0.78, h * 0.72, 4.4), col.darkened(0.07), 0.88, Color(0.46, 0.49, 0.34))
			# 세로로 갈라진 결과 가로 켜
			for j in 3:
				k.box(Vector3(sx * 2.22 - 0.3 * sin(i * 1.9), h * 0.06, z - 1.4 + j * 1.35), Vector3(0.22, h * (0.62 + 0.1 * j), 0.34), col.darkened(0.22), 0.7)
				k.box(Vector3(x, h * (0.24 + 0.24 * j), z), Vector3(w * (1.0 - 0.025 * j) + 0.10, 0.16, 4.16), col.darkened(0.16))
	# 벼랑을 잇는 돌다리와 두 구멍(물을 긷던 자리)
	k.box(Vector3(0, 8.0, -7.0), Vector3(7.4, 0.55, 1.7), Kit.STONE.lightened(0.04), 1.0, Kit.STONE.lightened(0.14))
	for sz in [-0.8, 0.8]:
		k.box(Vector3(0, 8.55, -7.0 + sz), Vector3(7.0, 0.5, 0.16), Kit.STONE.lightened(0.10))
	# 바위에 꽂힌 칼들과 물가의 부러진 칼
	var steel := Color(0.72, 0.74, 0.74)
	for i in 9:
		var a := 0.35 + i * 0.40
		var p := Vector3(0.4 + cos(a) * 7.2, 0.0, 6.2 + sin(a) * 4.6)
		var tilt := Vector3(0.22 * sin(i * 2.1), 0, 0.16 * cos(i * 1.3))
		var top := p + Vector3(0, 2.2 + 0.4 * sin(i * 1.7), 0) + tilt * 2.0
		k.box(p, Vector3(1.3, 0.7, 1.1), ROCK.lightened(0.04 * (i % 3)), 0.7)
		_beam(k, p + Vector3(0, 0.5, 0), top, 0.085, steel)
		_beam(k, top - Vector3(0.36, 0.0, 0), top + Vector3(0.36, 0.0, 0), 0.075, Kit.OCHRE)
		_beam(k, top, top + Vector3(0, 0.62, 0) + tilt * 0.4, 0.06, Color(0.30, 0.14, 0.10))
	# 못가의 네모진 돌무덤 문
	k.box(Vector3(-8.8, 0, 7.4), Vector3(3.4, 2.7, 2.0), Kit.STONE.darkened(0.04), 0.94)
	k.box(Vector3(-8.8, 0, 8.45), Vector3(1.4, 1.9, 0.12), COAL.lightened(0.05))
	k.box(Vector3(-8.8, 2.7, 7.4), Vector3(4.0, 0.42, 2.6), Kit.STONE.lightened(0.08))
	_pines(o, [Vector3(-7.4, 7.0, -8.4), Vector3(7.8, 8.4, -5.6), Vector3(10.8, 0, 6.6), Vector3(-12.0, 0, 3.8)], 3.4)
	_leaf_at(o, Vector3(9.4, 0, 9.6), 3.8)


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
		"dais":
			for i in 14:
				out.append([2, c + Vector3(-8.4 + (i % 7) * 2.8, 0.2, 10.0 + int(i / 7.0) * 1.5), PI, 0.0, 0.0, 1])
			out.append([2, c + Vector3(0.0, 5.0, -1.2), 0.0, 0.0, 0.0, 1])
		"weir":
			for i in 5:
				out.append([1, c + Vector3(rng.randf_range(-11.0, 14.0), 0.3, rng.randf_range(9.4, 11.4)), rng.randf() * TAU, 0.0, 1.0, 0])
			for i in 3:
				out.append([0, c + Vector3(6.0 + i * 2.6, 1.55, rng.randf_range(-1.2, 0.8)), PI * 0.5, 6.0, 0.8, 1])
		"stilts":
			for i in 4:
				out.append([0, c + Vector3([-10.4, -4.4, 2.4, 9.0][i], [3.05, 4.25, 3.25, 3.65][i], [3.0, 4.2, 4.2, 3.2][i]), PI * 0.5, 1.6, 0.6, 1])
			for sx in [-1.0, 1.0]:
				out.append([2, c + Vector3(-3.0 + sx * 1.8, 7.8, -4.4), 0.0, 0.0, 0.0, 1])
		"cockshrine":
			for i in 6:
				out.append([0, c + Vector3(rng.randf_range(-6.0, 6.0), 0.1, rng.randf_range(7.0, 10.6)), PI + rng.randf_range(-0.4, 0.4), 2.4, 0.6, i % 2])
		"hillpalace":
			for i in 4:
				out.append([3, c + Vector3(-9.0 + i * 5.4, 0.25, 9.4), PI * 0.5, 24.0, 0.7, 1])
			for i in 4:
				out.append([2, c + Vector3(-3.4 + i * 3.0, 7.4, -1.0), 0.0, 0.0, 0.0, 1])
		"dike":
			for i in 5:
				out.append([0, c + Vector3(-9.0 + i * 1.6, 2.75, 1.0 + 0.5 * sin(i * 2.0)), PI * 0.5, 4.0, 0.7, i % 2])
			for sx in [-1.0, 1.0]:
				out.append([2, c + Vector3(2.4 + sx * 2.3, 4.05, 2.8), 0.0, 0.0, 0.0, 1])
		"giants":
			for i in 9:
				out.append([0, c + Vector3(rng.randf_range(-12.0, 12.0), 0.35, rng.randf_range(2.8, 5.0) + (6.4 if i % 3 == 0 else 0.0)), rng.randf() * TAU, 5.0, 0.7, 1])
		"canal":
			for i in 8:
				out.append([1, c + Vector3([-13.2, -4.7, 4.7, 13.0][i % 4] + rng.randf_range(-1.6, 1.6), 0.3, [4.0, 9.0][int(i / 4.0)] + rng.randf_range(-1.6, 1.6)), rng.randf() * TAU, 0.0, 1.0, 0])
			for x in [-3.4, 3.2]:
				out.append([1, c + Vector3(x, 0.1, -5.2), 0.0, 0.0, 1.0, 0])
		"oilseep":
			for i in 7:
				var a := 0.2 + i * 0.44
				out.append([1, c + Vector3(-0.6 + cos(a) * 10.0, 0.1, 1.6 + sin(a) * 6.8), rng.randf() * TAU, 0.0, 1.0, 0])
		"stargazer":
			for i in 5:
				out.append([0, c + Vector3(rng.randf_range(-5.0, 5.0), 2.4, rng.randf_range(2.6, 5.4)), PI, 1.6, 0.5, i % 2])
		"ruinterrace":
			for i in 3:
				out.append([0, c + Vector3(-7.0 + i * 5.6, 0.1, rng.randf_range(9.6, 11.4)), rng.randf() * TAU, 4.0, 0.6, 1])
			out.append([1, c + Vector3(4.0, 3.05, 2.2), 0.6, 0.0, 1.0, 0])
		"goldterrace":
			for i in 8:
				out.append([0, c + Vector3(rng.randf_range(-6.0, 6.0), 0.25, rng.randf_range(3.6, 9.2)), PI + rng.randf_range(-0.5, 0.5), 3.0, 0.7, i % 2])
			for sx in [-1.0, 1.0]:
				out.append([2, c + Vector3(sx * 4.4, 0.2, 11.6), 0.0, 0.0, 0.0, 1])
				out.append([3, c + Vector3(sx * 6.0, 0.05, 12.2), PI * 0.5, 14.0, 0.7, 1])
		"judgetomb":
			for i in 5:
				out.append([0, c + Vector3(rng.randf_range(-2.2, 2.2), 0.2, 7.0 + i * 1.0), PI + rng.randf_range(-0.3, 0.3), 1.8, 0.5, i % 2])
		"bells":
			for i in 7:
				out.append([0, c + Vector3(rng.randf_range(-8.0, 8.0), 0.1, rng.randf_range(11.2, 12.6)), PI + rng.randf_range(-0.5, 0.5), 2.0, 0.6, i % 2])
		"swordpool":
			for i in 4:
				out.append([0, c + Vector3(-6.0 + i * 3.6, 0.1, rng.randf_range(10.4, 11.6)), PI + rng.randf_range(-0.4, 0.4), 2.4, 0.6, 1])
			out.append([2, c + Vector3(-6.6, 0.1, 9.6), 0.3, 0.0, 0.0, 1])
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
		"oilseep":
			return [[c + Vector3(-3.0, 3.0, 0.2), 1.1], [c + Vector3(0.8, 3.4, -0.4), 1.3]]
		"cockshrine":
			return [[c + Vector3(-3.0, 5.0, 0.9), 0.4], [c + Vector3(3.0, 5.0, 0.9), 0.4]]
		"judgetomb":
			return [[c + Vector3(0, 1.8, 5.4), 0.4]]
	return []


## 불빛 [자리, 세기]
static func lights(id: String, c: Vector3) -> Array:
	if id == "furnace":
		return [[c + Vector3(-7.6, 1.6, -0.6), 1.5], [c + Vector3(-1.2, 1.6, -0.6), 1.7], [c + Vector3(5.2, 1.6, -0.6), 1.5]]
	if id == "oilseep":
		return [[c + Vector3(-2.6, 2.4, 1.0), 1.8], [c + Vector3(1.6, 2.4, 1.4), 1.8]]
	if id == "cockshrine":
		return [[c + Vector3(-3.0, 4.8, 1.4), 1.0], [c + Vector3(3.0, 4.8, 1.4), 1.0], [c + Vector3(7.6, 4.6, 9.0), 0.9]]
	return []


static func clear() -> void:
	_wmat = null
	_tmat = null
	_pmat = null
	_willow = null
