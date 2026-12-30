class_name CityModel
extends Node3D
## 도시 하나의 모형. 땅의 상태(시설·짓는 일·성벽·민심·인구·주인)를 보고 지어진 만큼 보여 준다.
## 앞(+z)이 성문. 성 안에는 관아와 민가·시설 터, 성 밖에는 논밭. 단위는 미터, 지도에는 SC배로 줄여 놓는다.
## 시설이 새로 생기면 show_build()가 비계에서 집이 솟아오르는 모습을 보여 준다.

const SC := 0.152
const IN_X := 25.0         # 성 안 반너비
const IN_Z := 20.0
## 성 안 시설 터(가운데 자리). 앞쪽부터 눈에 잘 띄는 순서
const LOTS := [Vector3(-15.6, 0, 9.6), Vector3(15.6, 0, 9.6), Vector3(-15.6, 0, -3.6), Vector3(15.6, 0, -3.6),
	Vector3(-16.0, 0, -15.0), Vector3(16.0, 0, -15.0), Vector3(-37.0, 0, -13.0), Vector3(37.0, 0, -13.0)]
## 논밭 터(성 밖)
const FIELDS := [Vector3(-16.0, 0, 30.5), Vector3(16.0, 0, 30.5), Vector3(-36.0, 0, 6.0), Vector3(36.0, 0, 6.0),
	Vector3(-33.0, 0, 21.0), Vector3(33.0, 0, 21.0), Vector3(-30.5, 0, 35.0), Vector3(30.5, 0, 35.0)]
const FIELDS_MORE := [Vector3(-16.0, 0, 42.6), Vector3(16.0, 0, 42.6)]      # 명물이 앞자리를 차지했을 때
## 민가 자리(성 안 골목): 앞뒤 두 줄 골목과 관아 옆, 성 밖 길가
const Folk = preload("res://src/render/folk.gd")
const Mannequin = preload("res://src/render/mannequin.gd")

var w: World
var pid := ""
var near := false                 # 가까이 볼 때만 사람·연기
var _key_base := ""
var _key_lots := {}
var _slots := {}                  # 칸 번호 → {node, kind, pos}
var _base: Node3D
var _folk: Node3D
var _folk_due := true               # 거리의 사람들을 새로 세워야 한다(가까이 볼 때 세운다)
var _fires: Array = []
var _smokes: Array = []
var _site: Node3D
var _houses := 0
var _sight: Node3D                # 명물
var _sight_id := ""
var _sight_at := Vector3.ZERO
var _sight_folk: Array = []          # 명물에 늘 서 있는 사람들(sight.gd의 stood)
var _key_sight := ""
var _blocks: Array = []           # 명물이 차지한 땅
var _fields: Array = FIELDS


func place_of(p: Dictionary, idx: int) -> Vector3:
	## 칸 번호 → 터. 논밭은 성 밖 자리를, 나머지는 성 안 자리를 차례로 쓴다(짓는 중인 것도 같은 규칙)
	var kinds: Array = (p.builds as Array).duplicate()
	if not p.project.is_empty() and p.project.kind != "expand":
		kinds.append(p.project.kind)
	var f := 0
	var l := 0
	for i in kinds.size():
		if kinds[i] == "farm":
			if i == idx:
				return _fields[f % _fields.size()]
			f += 1
		else:
			if i == idx:
				return LOTS[l % LOTS.size()]
			l += 1
	# 빈 칸: 남은 성 안 자리
	return LOTS[(l + maxi(0, idx - kinds.size())) % LOTS.size()]


func setup(world: World, province: String) -> void:
	w = world
	pid = province
	scale = Vector3(SC, SC, SC)
	_sight_id = Sight.model_of(w, pid)
	_sight_at = Sight.spot(w, pid)
	_blocks = Sight.blocks(_sight_id, _sight_at)
	if not _blocks.is_empty():
		_fields = (FIELDS + FIELDS_MORE).filter(func(q): return not Sight.hits(_blocks, q, 5.4, 4.6))
	rebuild()


func prov() -> Dictionary:
	return w.provs[pid]


## 도시 크기 이름(보여 주기용)
static func grade(p: Dictionary) -> int:
	# 시설 둘에 한 단계(도읍은 하나 더 친다): 짓는 만큼 마을에서 도성으로 커진다
	return clampi(int(((p.builds as Array).size() + (1 if p.get("capital", false) else 0)) / 2.0), 0, 4)


static func grade_name(p: Dictionary) -> String:
	return ["작은 마을", "마을", "고을", "큰 고을", "도성"][grade(p)]


static func wall_level(p: Dictionary) -> int:
	var v := float(p.wall)
	var k := 0
	if v >= 28.0:
		k = 1
	if v >= 48.0:
		k = 2
	if v >= 78.0:
		k = 3
	return k


func _flag() -> Color:
	return Color(w.factions[prov().owner].color).lightened(0.06)


func _mi(mesh: Mesh, parent: Node3D, mat: Material = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat if mat != null else MapTerrain.kit_material()
	parent.add_child(m)
	return m


## 상태가 바뀐 곳만 다시 만든다
func rebuild() -> void:
	var p := prov()
	var hc := _house_count(p)
	var key := "%s|%d|%d|%d|%d|%s|%s|%s" % [p.owner, wall_level(p), hc, _fac_count(p, "farm"), grade(p), str(p.get("capital", false)), Rules.style(w, pid), p.get("work", "")]
	if key != _key_base:
		_key_base = key
		if _base != null:
			_base.queue_free()
		_base = Node3D.new()
		add_child(_base)
		_build_base(p, hc)
	if _sight_id != "" and p.owner != _key_sight:
		_key_sight = p.owner
		if _sight != null:
			_sight.queue_free()
		_sight = Node3D.new()
		add_child(_sight)
		Sight.build(_sight_id, _sight, _sight_at, _flag())
		_sight_folk = Sight.stood
	var kinds: Array = p.builds
	var free := maxi(0, Rules.free_slots(p)) if p.owner == w.player else 0
	var want := {}
	for i in kinds.size():
		want[i] = kinds[i]
	var next: int = kinds.size()
	if not p.project.is_empty() and p.project.kind != "expand":
		want[next] = "site:%s:%d" % [p.project.kind, int(p.project.left)]
		next += 1
	for i in free:
		want[next + i] = "empty"
	for i in _slots.keys():
		if not want.has(i) or _slots[i].kind != want[i] or _slots[i].pos != place_of(p, i) or _slots[i].flag != p.owner:
			(_slots[i].node as Node3D).queue_free()
			_slots.erase(i)
	for i in want:
		if not _slots.has(i):
			_slots[i] = _make_slot(p, i, want[i])
	_folk_due = true
	if near:
		_people(p)


func _fac_count(p: Dictionary, kind: String) -> int:
	return (p.builds as Array).count(kind)


## 민가 수: 인구와 시설, 민심이 늘면 는다
static func _house_count(p: Dictionary) -> int:
	var n := 8.0 + float(p.pop) * 0.7 + (p.builds as Array).size() * 4.0 + float(p.support) * 0.08
	return clampi(int(n), 8, 64)


# ------------------------------------------------------------------ 바탕(성벽·관아·민가)
func _build_base(p: Dictionary, hc: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(pid)
	var flag := _flag()
	var lv := wall_level(p)
	# 땅바닥: 다진 흙 터와 길
	_mi(_ground_mesh(p), _base, _ground_mat())
	# 성벽: 앞은 가운데 성문을 비움
	var k := Kit.new()
	var wx := IN_X
	var wz := IN_Z
	var gw := 4.8 if lv > 0 else 2.4
	k.wall_run(Vector3(-wx, 0, wz), Vector3(-gw, 0, wz), lv)
	k.wall_run(Vector3(gw, 0, wz), Vector3(wx, 0, wz), lv)
	k.wall_run(Vector3(-wx, 0, -wz), Vector3(wx, 0, -wz), lv)
	k.wall_run(Vector3(-wx, 0, -wz), Vector3(-wx, 0, wz), lv)
	k.wall_run(Vector3(wx, 0, -wz), Vector3(wx, 0, wz), lv)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.at(Vector3(sx * wx, 0, sz * wz))
			k.corner_tower(lv, flag)
	k.at(Vector3(0, 0, wz))
	k.gate(lv, flag)
	k.home()
	# 해자의 다리 같은 앞길 장승 대신 깃발 두 줄(도읍)
	if p.get("capital", false):
		for i in 3:
			for sx in [-1.0, 1.0]:
				k.pole(Vector3(sx * 3.4, 0, wz + 4.0 + i * 3.4), 5.0, flag, 1.0, 2.0)
	_mi(k.mesh(), _base)
	# 관아
	var h := Kit.new()
	var gr := 2 if p.get("capital", false) or grade(p) >= 4 else (1 if grade(p) >= 2 else 0)
	h.at(Vector3(0, 0, -12.6))
	h.hall(gr, flag)
	for i in mini(4, _fac_count(p, "farm")):
		h.at(Vector3(-5.6 + (i % 2) * 11.2, 0, -3.4 + int(i / 2.0) * -3.8) if gr < 2 else Vector3(-6.4 + (i % 2) * 12.8, 0, -2.0 - int(i / 2.0) * 3.6), 0.0, 0.85)
		h.granary()
	_mi(h.mesh(), _base)
	# 민가
	var spots := _house_spots(rng)
	var tiled := clampf(0.10 + (p.builds as Array).size() * 0.10 + float(p.pop) * 0.006, 0.0, 0.85)
	var hk := Kit.new()
	_houses = mini(hc, spots.size())
	for i in _houses:
		var s: Array = spots[i]
		var kind := 0
		if rng.randf() < tiled:
			kind = 1
		hk.at(s[0], s[1], s[2])
		hk.house(kind, 4.3 + rng.randf() * 1.0, 3.5 + rng.randf() * 0.7, 2.1 + rng.randf() * 0.5)
	_mi(hk.mesh(), _base)
	_smokes = []
	_build_style(p, flag)


## 결을 이룬 고을은 달라 보인다(12/30): 곡창은 곳집의 줄, 저자는 천막의 줄, 무향은 성문 앞 훈련, 글 고을은 큰 나무와 글방, 관문은 겹성벽. 큰 공사는 관아 뒤에 우뚝 선다
const FRONT := 23.0              # 성벽과 논밭 사이의 빈 띠(z)


func _build_style(p: Dictionary, flag: Color) -> void:
	var st := Rules.style(w, pid)
	var k := Kit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(pid) + 11
	var ok := func(at: Vector3, r: float) -> bool: return _blocks.is_empty() or not Sight.hits(_blocks, at, r, r)
	match st:
		"倉":
			for i in 4:
				for sx in [-1.0, 1.0]:
					for at in [Vector3(sx * (10.4 + i * 3.9), 0, -17.2), Vector3(sx * (8.4 + i * 4.4), 0, FRONT)]:
						if ok.call(at, 1.8):
							k.at(at)
							k.granary(1.55)
		"市":
			var cloths := [Color(0.72, 0.26, 0.17), Kit.INDIGO, Kit.OCHRE, Color(0.36, 0.44, 0.30)]
			for i in 5:
				for sx in [-1.0, 1.0]:
					var at := Vector3(sx * (7.6 + i * 3.7), 0, FRONT + 0.4 * (i % 2))
					if ok.call(at, 1.6):
						k.at(at, 0.0, 1.15)
						k.stall(Vector3.ZERO, cloths[(i + (2 if sx > 0.0 else 0)) % 4], rng)
		"武":
			for i in 4:
				for sx in [-1.0, 1.0]:
					var at := Vector3(sx * (8.0 + i * 4.6), 0, FRONT - 1.6)
					if ok.call(at, 1.0):
						k.at(at)
						k.pole(Vector3.ZERO, 6.4, flag, 1.0, 2.6)
						# 창을 세워 둔 걸이와 짚 허수아비
						k.box(Vector3(1.4, 1.0, 0), Vector3(1.8, 0.12, 0.12), Kit.TIMBER)
						for q in 4:
							k.box(Vector3(0.7 + q * 0.45, 0, 0), Vector3(0.09, 2.2, 0.09), Kit.TIMBER)
						k.cyl(Vector3(2.9, 0.5, 0.2), 0.34, 1.3, Kit.THATCH, 7)
		"文":
			for x in [[Vector3(-12.0, 0, FRONT + 0.4), 0], [Vector3(-18.4, 0, FRONT + 0.2), 1], [Vector3(12.4, 0, FRONT + 0.2), 1], [Vector3(19.0, 0, FRONT + 0.4), 0]]:
				if ok.call(x[0], 2.4):
					k.at(x[0])
					if x[1] == 0:
						k.big_tree(1.25)
					else:
						k.school()
		"關":
			for sx in [-1.0, 1.0]:
				k.home()
				k.wall_run(Vector3(minf(sx * 28.4, sx * 5.4), 0, FRONT + 1.0), Vector3(maxf(sx * 28.4, sx * 5.4), 0, FRONT + 1.0), 2)
				k.wall_run(Vector3(sx * 28.4, 0, -14.0), Vector3(sx * 28.4, 0, FRONT + 1.0), 2)
				k.at(Vector3(sx * 28.4, 0, FRONT + 1.0))
				k.corner_tower(2, flag)
	var work := String(p.get("work", ""))
	if work != "":
		var c := Vector3(0, 0, -26.5)
		k.at(c)
		k.box(Vector3.ZERO, Vector3(20.0, 0.9, 9.0), Kit.STONE, 0.97, Kit.STONE.lightened(0.1))
		match work:
			"倉":
				for i in 5:
					k.at(c + Vector3(-7.6 + i * 3.8, 0.9, 0.6 * (i % 2)))
					k.granary(2.1)
			"市":
				k.at(c + Vector3(0, 0.9, 0), 0.0, 1.2)
				k.hall(1, flag)
			"武":
				k.at(c + Vector3(-1.0, 0.9, 0.6), 0.0, 0.95)
				k.barracks(flag)
			"文":
				k.at(c + Vector3(-5.0, 0.9, 0), 0.0, 0.9)
				k.inn(flag)
				k.at(c + Vector3(5.6, 0.9, 0))
				k.school()
			"關":
				for sx in [-1.0, 1.0]:
					k.at(c + Vector3(sx * 5.6, 0.9, 0), 0.0, 1.15)
					k.beacon(flag)
	if k.size() > 0:
		_mi(k.mesh(), _base)


## 결의 사람들: 저자에 흥정하는 사람, 무향에 줄지어 훈련하는 군사, 글방의 스승과 아이
func _style_folk(st: String, rng: RandomNumberGenerator) -> void:
	match st:
		"倉":
			for i in 4:
				_go(rng, Folk.MAN, Folk.SACK, Vector3(rng.randf_range(8.0, 20.0) * (1 if i % 2 == 0 else -1), 0.12, FRONT + 2.0), PI * 0.5, 7.0, 0.9)
		"市":
			for i in 6:
				_pair(rng, Vector3(rng.randf_range(6.0, 22.0) * (1 if i % 2 == 0 else -1), 0.12, FRONT + 1.9))
			for i in 4:
				_walk(rng, Vector3(rng.randf_range(7.0, 20.0) * (1 if i % 2 == 0 else -1), 0.12, FRONT + 2.4), PI * 0.5, rng.randf_range(4.0, 9.0))
		"武":
			for sx in [-1.0, 1.0]:
				for r in 2:
					for q in 9:
						_arms.append([Transform3D(Basis(), Vector3(sx * (7.2 + q * 1.5), 0.12, FRONT + 0.6 + r * 1.4)), Color(2, -1.0 - 0.006 * q, rng.randf(), 0)])
		"文":
			for x in [Vector3(-18.4, 0.6, FRONT), Vector3(12.4, 0.6, FRONT)]:
				_stand(Folk.ELDER, "talk", Folk.BARE, x + Vector3(0, 0, -0.9), 0.0, rng.randf())
				for i in 4:
					_stand(Folk.CHILD if i % 2 == 0 else Folk.MAN, "bow" if i == 1 else "idle", Folk.BARE, x + Vector3(-2.0 + i * 1.3, 0, 1.1), PI, rng.randf())
		"關":
			for i in 8:
				_arms.append([Transform3D(Basis(), Vector3((7.0 + i / 2 * 5.0) * (1 if i % 2 == 0 else -1), 0.12, FRONT + 2.6)), Color(0, 0, rng.randf(), 0)])


func _house_spots(rng: RandomNumberGenerator) -> Array:
	var out := []
	# 큰길 양쪽(가로길 z=3 언저리는 비운다). 지붕이 서로 붙지 않게 사이를 둔다
	for z in [15.8, 10.0, -2.6, -8.0]:
		for sx in [-1.0, 1.0]:
			out.append([Vector3(sx * (5.4 if z > 0.0 else 6.6), 0, z), -sx * PI * 0.5, 0.78])
	# 성벽 안쪽 가장자리
	for i in 4:
		for sx in [-1.0, 1.0]:
			out.append([Vector3(sx * (9.4 + i * 4.9), 0, 17.0), PI, 0.70])
	for sx in [-1.0, 1.0]:
		out.append([Vector3(sx * 22.6, 0, 3.0), -sx * PI * 0.5, 0.72])
		out.append([Vector3(sx * 9.6, 0, 2.7), 0.0, 0.68])
		out.append([Vector3(sx * 14.6, 0, 3.0), 0.0, 0.68])
		out.append([Vector3(sx * 11.0, 0, -9.7), 0.0, 0.68])
		out.append([Vector3(sx * 16.0, 0, -9.4), 0.0, 0.68])
		out.append([Vector3(sx * 21.0, 0, -9.7), 0.0, 0.68])
	# 성 밖 길가: 하나 걸러 박공이 길을 보게
	for i in 4:
		for sx in [-1.0, 1.0]:
			var turn: float = -sx * PI * 0.5 if i % 2 == 0 else 0.0
			out.append([Vector3(sx * (6.6 + rng.randf() * 0.9), 0, 25.4 + i * 5.5), turn, 0.76])
	# 성벽 밖 들머리 마을
	for i in 4:
		for sx in [-1.0, 1.0]:
			out.append([Vector3(sx * (30.5 + (i % 2) * 5.6 + rng.randf()), 0, -21.0 + int(i / 2.0) * -5.2), rng.randf() * 0.7 - 0.35, 0.74])
			out.append([Vector3(sx * (29.0 + (i % 2) * 5.4), 0, -3.0 - i * 4.4), -sx * PI * 0.5 + rng.randf_range(-0.2, 0.2), 0.68])
	for i in out.size():
		out[i][0] = out[i][0] + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
	if not _blocks.is_empty():
		out = out.filter(func(s): return not Sight.hits(_blocks, s[0], 2.4, 2.4))
	return out


static var _gmat: ShaderMaterial = null


static func _ground_mat() -> ShaderMaterial:
	if _gmat == null:
		_gmat = ShaderMaterial.new()
		_gmat.shader = load("res://src/map3d/plaza.gdshader")
	return _gmat


## 땅바닥 한 장(길 무늬는 plaza.gdshader)
func _ground_mesh(_p: Dictionary) -> Mesh:
	var pm := PlaneMesh.new()
	pm.size = Vector2(104, 92)
	pm.subdivide_width = 1
	pm.subdivide_depth = 1
	pm.center_offset = Vector3(0, 0.12, 4.0)
	return pm


# ------------------------------------------------------------------ 시설
func _make_slot(p: Dictionary, i: int, kind: String) -> Dictionary:
	var pos := place_of(p, i)
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(pid) + i * 77
	var flag := _flag()
	var k := Kit.new()
	var out := pos.x < -IN_X or pos.x > IN_X
	if kind == "empty":
		k.empty_lot()
	elif kind.begins_with("site:"):
		var parts := kind.split(":")
		var months := maxi(1, int(Rules.fac(w, parts[1]).get("months", 1)))
		var left := int(parts[2])
		var pr := clampf(1.0 - float(left) / (months + 0.5), 0.15, 0.9)
		if parts[1] == "farm":
			_field_site(k)
		else:
			k.scaffold(pr)
	else:
		match kind:
			"farm":
				k.field(rng)
				k.at(Vector3(5.4 if pos.x < 0 else -5.4, 0.2, -4.0), 0.3, 0.72)
				k.house(0, 4.0, 3.4, 2.0)
				k.home()
			"market":
				k.market(rng, flag)
			"barracks":
				k.barracks(flag)
			"wall":
				k.beacon(flag)
			"inn":
				k.inn(flag)
			"forge":
				k.forge(flag)
			"shrine":
				k.shrine(flag)
	var m := _mi(k.mesh(), n)
	if out and kind != "farm" and kind != "empty":
		m.scale = Vector3(0.95, 0.95, 0.95)
	return {"node": n, "kind": kind, "pos": pos, "flag": p.owner}


func _field_site(k: Kit) -> void:
	k.box(Vector3(0, -0.15, 0), Vector3(13.4, 0.32, 10.4), Kit.EARTH_D, 1.0, Kit.EARTH_D.darkened(0.08))
	for i in 7:
		k.box(Vector3(-5.4 + i * 1.8, 0.15, 0), Vector3(0.5, 0.18, 9.4), Kit.EARTH_D.darkened(0.2))
	k.box(Vector3(6.0, 0, 3.0), Vector3(1.6, 0.8, 1.2), Kit.THATCH, 0.7)


## 칸 하나의 지금 모습 가운데 위(글자표를 띄울 자리, 세계 좌표)
func slot_top(i: int) -> Vector3:
	var pos := place_of(prov(), i)
	return to_global(pos + Vector3(0, 8.2, 0))


func slot_center(i: int) -> Vector3:
	return to_global(place_of(prov(), i))


func has_sight() -> bool:
	return _sight_id != ""


## 명물을 들여다볼 때 바라볼 곳
func sight_eye() -> Vector3:
	return to_global(Sight.eye(_sight_id, _sight_at) if _sight_id != "" else Vector3.ZERO)


## 명물의 이름표를 띄울 자리(없으면 한가운데)
func sight_top() -> Vector3:
	return to_global(Sight.top(_sight_id, _sight_at) if _sight_id != "" else Vector3.ZERO)


# ------------------------------------------------------------------ 완공: 비계가 걷히고 집이 솟는다
func show_build(i: int, delay: float = 0.0) -> void:
	if not _slots.has(i):
		return
	var n: Node3D = _slots[i].node
	if not is_instance_valid(n):
		return
	n.scale = Vector3(1.0, 0.02, 1.0)
	var tw := n.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_callback(func() -> void: _dust(n.position, 14))
	tw.tween_property(n, "scale", Vector3(0.96, 1.18, 0.96), 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "scale", Vector3(1.04, 0.93, 1.04), 0.12)
	tw.tween_property(n, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: _dust(n.position, 10))


## 흙먼지: 작은 반투명 덩이가 퍼지며 사라진다
func _dust(pos: Vector3, count: int) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = count
	p.lifetime = 0.9
	p.explosiveness = 0.95
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(6.0, 0.3, 4.6)
	p.direction = Vector3(0, 1, 0)
	p.spread = 70.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 8.0
	p.gravity = Vector3(0, -3.0, 0)
	p.scale_amount_min = 1.2
	p.scale_amount_max = 3.0
	p.local_coords = true
	var c := Curve.new()
	c.add_point(Vector2(0, 0.4))
	c.add_point(Vector2(0.3, 1.0))
	c.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = c
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 0.9
	sm.radial_segments = 7
	sm.rings = 4
	p.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.86, 0.77, 0.60)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.material_override = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = pos
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.6).timeout.connect(p.queue_free)


# ------------------------------------------------------------------ 사람·연기·불빛
const BIG := 1.28                        # 지도에서는 사람을 조금 크게(작은 그림에서도 누구인지 알아보게)
static var _cart: Mesh = null
static var _cart_mat: ShaderMaterial = null
static var _guards := {}                 # 나라의 색 → 그 색 옷을 입은 군사의 재질
var _who := []                           # 백성: 갈래마다 [자리, 셰이더에 넘길 값]
var _arms := []                          # 군사
var _carts := []                         # 소달구지


## 거리의 사람들(render/folk.gd의 몸 — 싸움터의 백성과 같다). 가까이 볼 때만 세운다
func _people(p: Dictionary) -> void:
	_folk_due = false
	if _folk != null:
		_folk.queue_free()
	_folk = Node3D.new()
	_folk.visible = near
	add_child(_folk)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(pid) + 5
	_who = [[], [], [], []]
	_arms = []
	_carts = []
	var busy := clampf(0.35 + float(p.support) / 120.0, 0.35, 1.1)
	# 큰길을 오가는 백성: 성안 · 성 밖 · 성문을 드나드는 사람. 수레가 다니는 가운데는 비워 둔다
	for i in int((10 + float(p.pop) * 0.5) * busy):
		var side := -1.0 if i % 2 == 0 else 1.0
		var u := rng.randf()
		if u < 0.62:
			var z := rng.randf_range(2.0, 13.0)
			_walk(rng, Vector3(side * rng.randf_range(1.4, 2.3), 0.12, z), 0.0, rng.randf_range(0.7, 1.0) * 2.0 * minf(z + 3.0, 17.0 - z))
		elif u < 0.84:
			_walk(rng, Vector3(side * rng.randf_range(1.4, 2.3), 0.12, rng.randf_range(29.0, 33.0)), 0.0, rng.randf_range(8.0, 12.0))
		else:
			_walk(rng, Vector3(side * rng.randf_range(0.9, 1.25), 0.12, 20.0), 0.0, rng.randf_range(14.0, 24.0))
	for i in int((5 + float(p.pop) * 0.2) * busy):
		_walk(rng, Vector3(rng.randf_range(-12.0, 12.0), 0.12, 3.0 + rng.randf_range(-0.6, 0.6) + (4.6 if rng.randf() < 0.3 else 0.0)), PI * 0.5, rng.randf_range(8.0, 22.0))
	# 소달구지는 고르게 떨어져 저마다 오른쪽으로 비켜 다닌다
	var n := mini(4, 1 + int(p.pop / 18.0))
	for i in n:
		_carts.append([Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.12, 22.0)), Color(36.0, 0.75, (0.13 + float(i) / n) * 72.0 / 40.0, 0.62)])
	var kinds: Array = p.builds
	for i in kinds.size():
		var c := place_of(p, i)
		match String(kinds[i]):
			"farm":
				# 삿갓을 쓰고 김을 매는 사람 셋, 괭이를 멘 사람, 거둔 것을 지고 나르는 사람
				for k in 3:
					_stand(Folk.MAN if k < 2 else Folk.WOMAN, "work", Folk.BARE, c + Vector3(rng.randf_range(-5.6, 5.6), 0.25, rng.randf_range(-4.2, 4.2)), rng.randf() * TAU, Folk.rnd_with(Folk.MAN, 2, rng) if k < 2 else rng.randf())
				_go(rng, Folk.MAN, Folk.HOE, c + Vector3(rng.randf_range(-1.0, 1.0), 0.25, rng.randf_range(-3.0, 3.0)), PI * 0.5, 9.0, 0.9)
				_go(rng, Folk.MAN, Folk.POLE, c + Vector3(6.6, 0.2, 0.0), 0.0, 8.0, 1.0)
			"market":
				for k in 4:
					_walk(rng, c + Vector3(rng.randf_range(-6.0, 6.0), 0.12, rng.randf_range(0.0, 6.0)), rng.randf() * TAU, rng.randf_range(2.0, 5.0))
				for k in 2:
					_pair(rng, c + Vector3(rng.randf_range(-5.0, 5.0), 0.12, rng.randf_range(0.6, 5.6)))
				for k in 2:
					_stand(Folk.MAN, "call", Folk.BARE, c + Vector3(-3.4 + k * 6.6, 0.12, 1.2 + k * 1.6), rng.randf_range(-0.5, 0.5), rng.randf())
			"barracks":
				for r in 3:
					for q in 5:
						_arms.append([Transform3D(Basis(), c + Vector3(1.2 + q * 1.15, 0.12, -1.4 + r * 1.5)), Color(2, -1.0 - 0.006 * q, rng.randf(), 0)])
			"inn":
				_pair(rng, c + Vector3(rng.randf_range(-2.6, 1.4), 0.12, rng.randf_range(1.4, 3.2)))
				_go(rng, Folk.WOMAN, Folk.JAR, c + Vector3(rng.randf_range(-2.0, 1.0), 0.12, 3.4), PI * 0.5, 3.0, 0.7)
			"shrine":
				_stand(Folk.ELDER, "bow", Folk.BARE, c + Vector3(-2.2, 0.12, 3.2), PI, rng.randf())
				_stand(Folk.WOMAN, "bow", Folk.BARE, c + Vector3(-0.8, 0.12, 3.6), PI, rng.randf())
				_go(rng, Folk.CHILD, Folk.BARE, c + Vector3(3.6, 0.12, 2.0), PI * 0.5, 4.0, 1.1)
			"forge":
				_stand(Folk.MAN, "work", Folk.BARE, c + Vector3(-3.4, 0.12, 2.4), 0.4, rng.randf())
				_stand(Folk.MAN, "work", Folk.BARE, c + Vector3(-1.2, 0.12, 2.6), -0.8, rng.randf())
				_go(rng, Folk.MAN, Folk.SACK, c + Vector3(1.0, 0.12, 2.6), PI * 0.5, 4.0, 0.9)
	_style_folk(Rules.style(w, pid), rng)
	if not p.project.is_empty() and p.project.kind != "expand":
		# 짓는 곳: 나르는 사람 셋, 일하는 사람 셋, 소리치는 우두머리
		var c2 := place_of(p, kinds.size())
		for k in 3:
			_go(rng, Folk.MAN, [Folk.SACK, Folk.POLE, Folk.SACK][k], c2 + Vector3(rng.randf_range(-3.0, 3.0), 0.5, rng.randf_range(2.6, 5.4)), PI * 0.5, 5.0, 0.95)
			_stand(Folk.MAN, "work", Folk.BARE, c2 + Vector3(rng.randf_range(-5.0, 5.0), 0.5, rng.randf_range(-3.4, 2.4)), rng.randf() * TAU, rng.randf())
		_stand(Folk.MAN, "call", Folk.BARE, c2 + Vector3(4.6, 0.5, 4.6), -2.4, rng.randf())
	# 명물 곁의 사람들: [0 백성 · 1 일하는 사람 · 2 군사 · 3 달구지, 자리, 방향, 오가는 거리, 빠르기, 0 일하기 / 1 걷기]
	for q in Sight.folk(_sight_id, _sight_at, rng):
		var at: Vector3 = q[1]
		match int(q[0]):
			2:
				_arms.append([Transform3D(Basis(Vector3.UP, q[2]), at), Color(0, 0, rng.randf(), 0)])
			3:
				_carts.append([Transform3D(Basis(Vector3.UP, q[2]), at), Color(q[3], q[4], rng.randf(), 0.0)])
			_:
				if int(q[5]) == 0 or float(q[3]) <= 0.0:
					_stand([Folk.MAN, Folk.MAN, Folk.WOMAN][rng.randi() % 3] if int(q[0]) == 1 else [Folk.MAN, Folk.WOMAN, Folk.ELDER, Folk.CHILD][rng.randi() % 4], "work" if int(q[0]) == 1 or _sight_id == "furnace" else ["talk", "idle", "bow"][rng.randi() % 3], Folk.BARE, at, q[2], rng.randf())
				else:
					_walk(rng, at, q[2], q[3])
	for q in _sight_folk:
		_stand(q[0], q[1], Folk.BARE, _sight_at + q[2], q[3], rng.randf())
	for q in Sight.smokes(_sight_id, _sight_at):
		_smoke(q[0], q[1])
	for q in Sight.lights(_sight_id, _sight_at):
		var sl := OmniLight3D.new()
		sl.light_color = Color(1.0, 0.55, 0.22)
		sl.light_energy = q[1]
		sl.omni_range = 8.0 * SC
		sl.position = q[0]
		_folk.add_child(sl)
	# 성문을 지키는 군사
	for sx in [-1.0, 1.0]:
		_arms.append([Transform3D(Basis(), Vector3(sx * 2.6, 0.12, IN_Z + 2.8)), Color(0, 0, rng.randf(), 0)])
	for k in 4:
		if not _who[k].is_empty():
			_batch(_who[k], Folk.mesh(k, true), Folk.material(k, true), BIG)
	if not _arms.is_empty():
		_batch(_arms, Mannequin.crowd_mesh(0, true), _guard_mat(), BIG)
	if not _carts.is_empty():
		if _cart == null:
			_cart = Kit.ox_cart()
			_cart_mat = ShaderMaterial.new()
			_cart_mat.shader = load("res://src/map3d/cart.gdshader")
		_batch(_carts, _cart, _cart_mat)
	# 연기와 가마 불빛
	for i in kinds.size():
		if kinds[i] == "forge":
			var c3 := place_of(p, i)
			_smoke(c3 + Vector3(3.6, 6.2, -2.2), 1.3)
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.55, 0.22)
			l.light_energy = 1.6
			l.omni_range = 7.0 * SC
			l.position = c3 + Vector3(3.6, 1.4, 1.4)
			_folk.add_child(l)
	_smoke(Vector3(-5.3, 3.4, 5.6), 0.7)
	_smoke(Vector3(20.6, 3.2, -9.6), 0.7)


## 길을 가는 사람을 아무나 하나: 남정네 · 아낙 · 노인 · 아이와 저마다의 짐
func _walk(rng: RandomNumberGenerator, at: Vector3, yaw: float, dist: float) -> void:
	var u := rng.randf()
	var kind: int = Folk.MAN if u < 0.46 else (Folk.WOMAN if u < 0.80 else (Folk.ELDER if u < 0.90 else Folk.CHILD))
	var bag: Array = {Folk.MAN: [Folk.BARE, Folk.BARE, Folk.SACK, Folk.POLE, Folk.POLE, Folk.HOE, Folk.BUNDLE], Folk.WOMAN: [Folk.BASKET, Folk.BASKET, Folk.JAR, Folk.BARE, Folk.BUNDLE, Folk.BABY], Folk.ELDER: [Folk.STICK], Folk.CHILD: [Folk.BARE, Folk.BARE, Folk.BUNDLE]}[kind]
	_go(rng, kind, bag[rng.randi() % bag.size()], at, yaw, dist, rng.randf_range(0.55, 0.8) if kind == Folk.ELDER else (rng.randf_range(2.4, 3.2) if kind == Folk.CHILD and rng.randf() < 0.5 else rng.randf_range(0.8, 1.5)))


func _go(rng: RandomNumberGenerator, kind: int, prop: int, at: Vector3, yaw: float, dist: float, v: float) -> void:
	_who[kind].append([Transform3D(Basis(Vector3.UP, yaw), at), Folk.stroll(Folk.gait(prop, kind, v), prop, rng.randf(), dist, v)])


func _stand(kind: int, act: String, prop: int, at: Vector3, yaw: float, rnd: float) -> void:
	_who[kind].append([Transform3D(Basis(Vector3.UP, yaw), at), Folk.stroll(act, prop, rnd)])


## 마주 서서 이야기하는 두 사람
func _pair(rng: RandomNumberGenerator, at: Vector3) -> void:
	var a := rng.randf() * TAU
	for s in [0.0, PI]:
		var kind: int = [Folk.MAN, Folk.WOMAN, Folk.ELDER, Folk.MAN][rng.randi() % 4]
		var prop: int = Folk.BASKET if kind == Folk.WOMAN and rng.randf() < 0.5 else (Folk.STICK if kind == Folk.ELDER else Folk.BARE)
		_stand(kind, "hold" if prop == Folk.BASKET else "talk", prop, at + Vector3(sin(a + s), 0, cos(a + s)) * 0.5, a + s + PI, rng.randf())


func _guard_mat() -> ShaderMaterial:
	var col := _flag().darkened(0.05)
	var key := col.to_html()
	if not _guards.has(key):
		var m: ShaderMaterial = Mannequin.crowd_material(0)
		m.set_shader_parameter("han_col", col)
		m.set_shader_parameter("rough", 0.07)
		_guards[key] = m
	return _guards[key]


func _batch(list: Array, mesh: Mesh, mat: Material, big := 1.0) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		var at: Transform3D = list[i][0]
		mm.set_instance_transform(i, Transform3D(at.basis.scaled(Vector3.ONE * big), at.origin))
		var q: Color = list[i][1]
		if big != 1.0 and list != _arms:
			q.r /= big          # 오가는 거리와 빠르기도 몸의 크기만큼 늘어난다
			q.g /= big
		mm.set_instance_custom_data(i, q)
	mm.custom_aabb = AABB(Vector3(-60, 0, -50), Vector3(120, 8, 110))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	_folk.add_child(mi)


func _smoke(pos: Vector3, s: float) -> void:
	var p := CPUParticles3D.new()
	p.amount = 14
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.direction = Vector3(0.25, 1, 0)
	p.spread = 6.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 1.5
	p.gravity = Vector3(0.12, 0.05, 0)
	p.scale_amount_min = 0.45 * s
	p.scale_amount_max = 0.8 * s
	var c := Curve.new()
	c.add_point(Vector2(0, 0.3))
	c.add_point(Vector2(1, 1.6))
	p.scale_amount_curve = c
	var g := Gradient.new()
	g.set_color(0, Color(0.72, 0.70, 0.66, 0.0))
	g.add_point(0.15, Color(0.66, 0.64, 0.60, 0.17))
	g.set_color(g.get_point_count() - 1, Color(0.86, 0.83, 0.76, 0.0))
	p.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(2.3, 2.3)
	p.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.albedo_texture = _puff()
	m.render_priority = 10
	p.material_override = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = pos
	_folk.add_child(p)


static var _puff_tex: ImageTexture = null


static func _puff() -> ImageTexture:
	if _puff_tex == null:
		var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
		for y in 48:
			for x in 48:
				var d := Vector2(x - 23.5, y - 23.5).length() / 23.5
				img.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - d, 0.0, 1.0), 1.6)))
		_puff_tex = ImageTexture.create_from_image(img)
	return _puff_tex


func set_near(on: bool) -> void:
	if near == on:
		return
	near = on
	if on and _folk_due:
		_people(prov())
	if _folk != null:
		_folk.visible = on


static func clear() -> void:
	_cart = null
	_cart_mat = null
	_guards = {}
	Folk.clear()
	_gmat = null
	_puff_tex = null
	Sight.clear()
	MapTerrain._kit_mat = null
	MapTerrain.clear()
