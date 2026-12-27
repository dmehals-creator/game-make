extends Node3D
## 싸우는 땅의 모습: 멀리 보이는 성과 마을, 그 땅의 명물(map3d/sight.gd의 모형을 크게). 셈에는 아무 영향이 없다.
## 지도의 싸움에서만 세운다. 공성이면 성벽 너머로 관아와 명물이 솟고, 들판이면 적진 너머에 성이 서 있다.
## 재료는 지도의 도시와 같은 Kit(정점 색)라 달마다의 작물 색과 지붕의 눈도 그대로 따라온다.

const Kit := preload("res://src/map3d/kit.gd")

## 전장 모양마다: 성이 서는 자리와 크기, 우뚝한 명물(대·다락·궁)이 서는 자리 [자리, 크기, 돌아선 각]
const PLACE := {
	"field": {"town": Vector3(-12.0, 0, -168.0), "ts": 1.55, "high": [Vector3(-74.0, 0, -112.0), 1.9, 0.32]},
	"defend": {"town": Vector3(20.0, 0, -176.0), "ts": 1.45, "high": [Vector3(-78.0, 0, -96.0), 1.9, 0.42]},
	"ambush": {"town": Vector3(0.0, 0, -182.0), "ts": 1.45, "high": [Vector3(-58.0, 0, -128.0), 1.9, 0.25]},
	"siege": {"town": Vector3.INF, "ts": 1.0, "high": [Vector3(-56.0, 0, -132.0), 2.5, 0.2]},
}
## 납작한 명물(못·샘·나루·다리·곳간)은 멀리 두면 안 보이므로 싸움터의 왼쪽 곁에 세운다(병사는 x -62까지만 간다)
const LOW := ["saltlake", "springs", "bridge", "wharf", "barns", "ochang", "weir", "dike", "canal", "oilseep", "stargazer", "giants", "judgetomb", "bells", "swordpool"]
const BESIDE := [Vector3(-84.0, 0, -52.0), 1.42, 0.95]
## 해자(공성): 성벽 앞의 물. 가운데 길로만 건넌다
const MOAT_Z := -78.2
const MOAT_HALF := 2.4

var holds: Array = []          # 나무와 풀과 바위가 비켜 설 자리 [Rect2(x, z, 너비, 깊이)…]
var _shot: Array = []


## 명물이 서는 자리 [자리, 크기, 각]. 없으면 빈 것
static func seat(lay: String, model: String) -> Array:
	if model in ["", "cliff", "moat"] or not PLACE.has(lay):
		return []
	return BESIDE if model in LOW and lay != "ambush" else PLACE[lay].high


## lay = 전장 모양, model = 명물 모형("" = 없음)
static func spots(lay: String, model: String) -> Array:
	if not PLACE.has(lay):
		return []
	var p: Dictionary = PLACE[lay]
	var out := []
	var t: Vector3 = p.town
	if t != Vector3.INF:
		var r: float = 36.0 * float(p.ts)
		out.append(Rect2(t.x - r, t.z - r, r * 2.0, r * 2.0))
	if model == "cliff":
		out.append(Rect2(-112.0, -150.0, 48.0, 190.0))
	elif model == "moat" and lay == "siege":
		out.append(Rect2(-152.0, MOAT_Z - 3.4, 142.0, 6.8))
		out.append(Rect2(10.0, MOAT_Z - 3.4, 142.0, 6.8))
	var a := seat(lay, model)
	if not a.is_empty():
		var q := 18.0 * float(a[1])
		out.append(Rect2(a[0].x - q, a[0].z - q, q * 2.0, q * 2.0))
	return out


static func held(list: Array, p: Vector3) -> bool:
	for r in list:
		if (r as Rect2).has_point(Vector2(p.x, p.z)):
			return true
	return false


## 싸움을 여는 그림이 처음 바라볼 곳 [카메라 자리, 바라보는 곳]. 명물이 없으면 빈 것
func shot() -> Array:
	return _shot


## flag = 그 성의 깃발 색, seed_v = 땅마다 다른 마을
func build(field: Node3D, lay: String, model: String, flag: Color, seed_v: int) -> void:
	if not PLACE.has(lay):
		return
	var p: Dictionary = PLACE[lay]
	holds = spots(lay, model)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var k := Kit.new()
	var a := seat(lay, model)
	if lay == "siege":
		_inside(k, flag, rng, not a.is_empty() and a != BESIDE)
	else:
		_town(k, p.town, float(p.ts), flag, rng)
	match model:
		"moat":
			if lay == "siege":
				_moat(k)
				_shot = [Vector3(-34.0, 8.0, -60.0), Vector3(-2.0, 7.0, -84.0)]
		"cliff":
			_cliffs(field, k, flag)
			_shot = [Vector3(-26.0, 9.0, -8.0), Vector3(-88.0, 21.0, -66.0)]
	if not a.is_empty():
		var o := Node3D.new()
		o.scale = Vector3.ONE * float(a[1])
		o.rotation.y = float(a[2])
		o.position = a[0]
		add_child(o)
		Sight.build(model, o, Vector3.ZERO, flag)
		var h: float = Sight.SPOTS[model][3] * float(a[1])
		if a == BESIDE:
			_shot = [a[0] + Vector3(31.0, 11.0, 19.0), a[0] + Vector3(0, 4.0 + h * 0.3, 0)]
		else:
			_shot = [a[0].lerp(Vector3(4.0, 0, -20.0), 0.62) + Vector3(0, 11.0 + h * 0.3, 0), a[0] + Vector3(0, h * 0.86, 0)]      # 제목 글씨 아래에 오게 조금 위를 본다
	var m := MeshInstance3D.new()
	m.mesh = k.mesh()
	m.material_override = MapTerrain.kit_material()
	add_child(m)
	_wet(self)
	if a != BESIDE:                      # 그림자가 닿지 않는 먼 곳이면 그림자를 셈하지 않는다(그림자는 110m까지)
		for q in find_children("*", "MeshInstance3D", true, false):
			(q as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## 먼 성: 네모난 성벽과 문루, 모서리 망루, 안쪽의 관아와 지붕들
func _town(k: Kit, c: Vector3, s: float, flag: Color, rng: RandomNumberGenerator) -> void:
	var hx := 30.0
	var hz := 21.0
	var base := Transform3D(Basis().scaled(Vector3(s, s, s)), c)
	k.xf = base
	for r in [[Vector3(-hx, 0, hz), Vector3(-4.0, 0, hz)], [Vector3(4.0, 0, hz), Vector3(hx, 0, hz)], [Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz)],
			[Vector3(-hx, 0, -hz), Vector3(-hx, 0, hz)], [Vector3(hx, 0, -hz), Vector3(hx, 0, hz)]]:
		k.wall_run(r[0], r[1], 2)
	for q in [Vector3(-hx, 0, hz), Vector3(hx, 0, hz), Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz)]:
		k.xf = base * Transform3D(Basis(), q)
		k.corner_tower(2, flag)
	k.xf = base * Transform3D(Basis(), Vector3(0, 0, hz))
	k.gate(2, flag)
	k.xf = base * Transform3D(Basis().scaled(Vector3(1.15, 1.25, 1.15)), Vector3(0, 0, -7.0))
	k.hall(2, flag)
	for i in 26:
		var x := rng.randf_range(-hx + 4.0, hx - 4.0)
		var z := rng.randf_range(-hz + 4.0, hz - 4.0)
		if absf(x) < 15.0 and z < 4.0 or absf(x) < 3.5:
			continue
		k.xf = base * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.12, 0.12) + (PI * 0.5 if rng.randf() < 0.3 else 0.0)), Vector3(x, 0, z))
		k.house(0 if rng.randf() < 0.45 else 1, rng.randf_range(4.4, 6.0), 4.0, rng.randf_range(2.2, 2.8))
	k.home()


## 성벽 너머의 거리(공성): 하늘에서 보면 집이 빽빽하고, 땅에서는 관아의 지붕이 성벽 위로 솟는다
func _inside(k: Kit, flag: Color, rng: RandomNumberGenerator, big: bool) -> void:
	k.at(Vector3(26.0, 0, -136.0), 0.0, 1.95)
	k.hall(2, flag)
	for i in 120:
		var x := rng.randf_range(-118.0, 118.0)
		var z := rng.randf_range(-172.0, -98.0)
		if absf(x) < 5.0 or absf(x - 26.0) < 26.0 and absf(z + 134.0) < 18.0:
			continue
		if big and Rect2(-101.0, -168.0, 90.0, 72.0).has_point(Vector2(x, z)):
			continue
		k.at(Vector3(x, 0, z), rng.randf_range(-0.1, 0.1) + (PI * 0.5 if rng.randf() < 0.3 else 0.0), rng.randf_range(1.1, 1.4))
		k.house([0, 1, 1, 2][rng.randi() % 4], rng.randf_range(4.6, 6.4), 4.4, rng.randf_range(2.3, 3.0))
	# 망대 몇 채가 지붕들 위로 선다
	for q in [Vector3(-108.0, 0, -112.0), Vector3(72.0, 0, -118.0), Vector3(106.0, 0, -140.0)]:
		k.at(q, 0.0, 2.0)
		k.beacon(flag)
	k.home()


## 물의 재질을 싸움터 것으로 바꾼다(지도의 물은 지도 끝에서 사라지게 되어 있다)
func _wet(n: Node) -> void:
	for c in n.get_children():
		if c is MeshInstance3D and c.material_override == Sight._water_mat():
			c.material_override = _water()
		_wet(c)


var _pool: ShaderMaterial = null

func _water() -> ShaderMaterial:
	if _pool == null:
		_pool = Sight._water_mat().duplicate()
		_pool.set_shader_parameter("on_map", false)
	return _pool


## 외황의 해자: 성벽 앞을 두른 물과 둑. 가운데 길 양옆에 난간
func _moat(k: Kit) -> void:
	for s in [-1.0, 1.0]:
		Sight._stream(k, self, [Vector2(s * 9.6, MOAT_Z), Vector2(s * 50.0, MOAT_Z), Vector2(s * 100.0, MOAT_Z), Vector2(s * 150.0, MOAT_Z)], MOAT_HALF, true, 0.40)
		k.box(Vector3(s * 9.0, 0, MOAT_Z), Vector3(0.7, 0.75, 6.6), Kit.EARTH_D, 0.96, Kit.EARTH)
		for i in 5:
			k.box(Vector3(s * 8.6, 0.6, MOAT_Z - 2.8 + i * 1.4), Vector3(0.2, 1.1, 0.2), Kit.TIMBER)
		k.box(Vector3(s * 8.6, 1.5, MOAT_Z), Vector3(0.16, 0.16, 6.4), Kit.TIMBER_L)
		# 바깥 둑에 비스듬히 박은 뾰족한 말뚝
		for i in 44:
			k.at(Vector3(s * (12.0 + i * 3.1), 0.2, MOAT_Z + 3.3), 0.0)
			k.quad(Vector3(-0.12, 0, 0), Vector3(0.12, 0, 0), Vector3(0.02, 1.5, 1.2), Vector3(-0.02, 1.5, 1.2), Kit.TIMBER)
			k.quad(Vector3(0.12, 0, 0), Vector3(-0.12, 0, 0), Vector3(-0.02, 1.5, 1.2), Vector3(0.02, 1.5, 1.2), Kit.TIMBER)
	k.home()


## 성고의 벼랑: 왼쪽 옆을 따라 깎아지른 바위가 늘어선다("험한 곳을 막으십시오")
func _cliffs(field: Node3D, k: Kit, flag: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 203
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.80, 0.76, 0.72)
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.roughness = 1.0
	for v in 3:
		var pts := []
		for i in 15:
			var sc := rng.randf_range(9.0, 15.0)
			pts.append([Vector3(-76.0 - sc * 0.8 - rng.randf_range(0.0, 16.0), -2.0, rng.randf_range(-150.0, 34.0)), sc, rng.randf_range(1.5, 2.6)])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = field._rock_mesh(v + 3)
		mm.instance_count = pts.size()
		for i in pts.size():
			var sc: float = pts[i][1]
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc * rng.randf_range(0.9, 1.3), sc * float(pts[i][2]), sc))
			mm.set_instance_transform(i, Transform3D(b, pts[i][0]))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		add_child(mi)
	# 벼랑 위의 봉수대 둘
	for q in [[Vector3(-86.0, 0, -62.0), 9.5, 23.0, 341], [Vector3(-90.0, 0, -104.0), 10.5, 29.0, 377]]:
		Sight._crag(k, q[0], q[1], q[2], q[3])
		k.at(q[0] + Vector3(0, float(q[2]) * 0.96, 0), 0.0, 1.5)
		k.beacon(flag)
		k.home()
