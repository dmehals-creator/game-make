extends Node3D
## 싸움터의 백성(몸과 동작은 render/folk.gd): 성문으로 뛰어드는 사람들, 성 앞에서 짐을 나르고 밥을 짓는 사람들, 이긴 뒤 밥과 술을 들고 나오는 사람들.
## 싸움의 셈에는 들어가지 않는다. 군사가 닿지 않는 곳에만 서고, 싸움이 시작되면 성안으로 피한다.
## 사람 하나 = 사전: k 갈래 · a 선 채 하는 동작 · p 들고 가는 것 · r 무작위(옷 · 머리) · at 자리 · yaw 보는 쪽 · ph 동작의 어긋남
##   길을 가는 사람: way 길(자리들) · v 빠르기 · s 온 만큼 · wait 떠나기까지 · end 길 끝에서 할 일("gone" 사라짐 · "loop" 되돌아옴 · "stay" 서서 then을 함)

const Folk = preload("res://src/render/folk.gd")
const NEAR := 18.0                    # 이 안쪽은 고운 몸

var field                              # battlefield.gd: 땅의 높이
var list: Array[Dictionary] = []
var frame := Transform3D.IDENTITY      # 사람들의 틀(성문 앞면의 가운데, +z가 바깥)
var deck := Callable()                 # 땅의 높이를 따로 셀 때(배다리 위)
var busy := false                      # 자리를 밖에서 매 순간 옮긴다(수레를 끄는 사람)
var _mm := {}                          # 갈래 → [가까운 것, 먼 것]
var _rng := RandomNumberGenerator.new()
var _still := 0.0


func setup(f, at := Transform3D.IDENTITY, sd := 1) -> void:
	field = f
	frame = at
	_rng.seed = sd


# ------------------------------------------------------------------ 세우기
## 틀 안의 자리(x, z)에 한 사람. face = 바라보는 곳(틀 안) 또는 각도
func put(kind: int, act: String, prop: int, x: float, z: float, face = 0.0, y := INF) -> Dictionary:
	var p := frame * Vector3(x, 0, z)
	p.y = _floor(p) if y == INF else y
	var d := {"k": kind, "a": act, "p": prop, "r": _rng.randf(), "at": p, "yaw": 0.0, "ph": _rng.randf(), "way": PackedVector3Array(), "v": 0.0, "s": 0.0, "wait": 0.0, "end": "stay", "then": act, "y": y}
	if face is Vector2:
		var q := frame * Vector3(face.x, 0, face.y) - p
		d.yaw = atan2(q.x, q.z)
	else:
		d.yaw = float(face) + frame.basis.get_euler().y
	list.append(d)
	return d


## 길을 가는 사람. pts = 틀 안의 자리들(x, z)
func walk(kind: int, prop: int, pts: Array, v: float, end := "gone", then := "idle", wait := 0.0, from := 0.0) -> Dictionary:
	var first: Vector2 = pts[0]
	var d := put(kind, "idle", prop, first.x, first.y)
	send(d, pts, v, end, then, wait)
	d.s = from
	_step(d, 0.0)
	return d


## 서 있던 사람을 길로 보낸다
func send(d: Dictionary, pts: Array, v: float, end := "gone", then := "idle", wait := 0.0, here := false) -> void:
	var way := PackedVector3Array()
	if here:
		way.append(d.at)
	for q in pts:
		var p := frame * Vector3(q.x, 0, q.y)
		p.y = _floor(p)
		way.append(p)
	d.way = way
	d.v = v
	d.s = 0.0
	d.wait = wait
	d.end = end
	d.then = then


func _floor(p: Vector3) -> float:
	if deck.is_valid():
		return deck.call(p.x, p.z)
	return field.ground_at(p.x, p.z) if field != null else 0.0


## 그 짐을 들고 그 빠르기로 갈 때의 걸음
func gait(d: Dictionary) -> String:
	return "pull" if d.has("pull") else Folk.gait(int(d.p), int(d.k), float(d.v))


## 짐을 든 채 서 있을 때의 동작
func rest(d: Dictionary, a: String) -> String:
	if int(d.p) in [Folk.BASKET, Folk.JAR] and a in ["idle", "talk"]:
		return "hold"
	return "rest" if int(d.p) == Folk.HOE and a in ["idle", "talk"] else a


# ------------------------------------------------------------------ 장면
## 성문으로 뛰어드는 성 밖의 백성(치는 싸움의 첫 그림)
func flight() -> void:
	var crowd_ := [
		[Folk.MAN, Folk.SACK, 1.6, 9.0, 2.7], [Folk.WOMAN, Folk.BABY, -1.3, 12.5, 3.1], [Folk.CHILD, Folk.BARE, -0.2, 13.6, 3.3], [Folk.MAN, Folk.POLE, 2.6, 16.5, 2.5], [Folk.WOMAN, Folk.BUNDLE, -2.6, 17.5, 3.4],
		[Folk.ELDER, Folk.STICK, 0.6, 7.0, 1.5], [Folk.MAN, Folk.BARE, -0.4, 7.4, 1.6], [Folk.CHILD, Folk.BUNDLE, 1.4, 20.0, 3.9], [Folk.MAN, Folk.BUNDLE, 0.3, 22.0, 3.9], [Folk.WOMAN, Folk.JAR, 3.1, 23.0, 2.4],
		[Folk.MAN, Folk.HOE, -3.0, 24.5, 2.6], [Folk.CHILD, Folk.BARE, -1.8, 26.0, 4.0], [Folk.WOMAN, Folk.BARE, -1.0, 27.2, 3.7], [Folk.MAN, Folk.SACK, 1.9, 29.0, 2.9], [Folk.MAN, Folk.BARE, 3.4, 31.5, 4.2],
		[Folk.WOMAN, Folk.BUNDLE, 0.2, 33.0, 3.9], [Folk.MAN, Folk.POLE, -2.3, 36.0, 2.8],
	]
	for q in crowd_:
		var x: float = q[2]
		var z: float = q[3]
		var pts := [Vector2(x * (1.0 + z * 0.022), z), Vector2(x, maxf(5.0, z * 0.45)), Vector2(clampf(x, -2.6, 2.6), 1.0), Vector2(clampf(x, -2.6, 2.6), -13.0)]
		walk(q[0], q[1], pts, q[4])
	for sx in [-1.0, 1.0]:
		var g := put(Folk.MAN, "call", Folk.BARE, sx * 3.7, 4.4, Vector2(sx * 1.2, 30.0))
		send(g, [Vector2(sx * 2.4, 1.0), Vector2(sx * 2.0, -13.0)], 3.4, "gone", "idle", 9.0, true)


## 이긴 뒤: 밥과 술을 들고 성문을 나와 길 양옆에 늘어서서 맞는다. head = 영웅이 선 자리의 z
func welcome(head := 14.0) -> void:
	list.clear()
	# 길 양옆의 두 줄: [갈래, 짐, 쪽, z, 하는 일]
	var rows := [
		[Folk.ELDER, Folk.BASKET, -1.0, head - 4.2, "bow"], [Folk.ELDER, Folk.JAR, 1.0, head - 4.0, "hold"], [Folk.WOMAN, Folk.BASKET, -1.0, head - 2.6, "hold"], [Folk.MAN, Folk.JAR, 1.0, head - 2.2, "hold"],
		[Folk.WOMAN, Folk.BASKET, 1.0, head - 5.6, "hold"], [Folk.MAN, Folk.BARE, -1.0, head - 5.8, "cheer"], [Folk.WOMAN, Folk.BABY, -1.0, head - 7.2, "idle"], [Folk.MAN, Folk.BARE, 1.0, head - 7.2, "bow"],
		[Folk.WOMAN, Folk.JAR, -1.0, head - 8.8, "hold"], [Folk.MAN, Folk.BARE, 1.0, head - 8.6, "cheer"], [Folk.CHILD, Folk.BARE, 1.0, head - 4.9, "cheer"], [Folk.CHILD, Folk.BASKET, -1.0, head - 3.5, "hold"],
	]
	for i in rows.size():
		var q: Array = rows[i]
		var x: float = float(q[2]) * _rng.randf_range(2.5, 3.1)
		var z: float = q[3]
		var d := walk(q[0], q[1], [Vector2(float(q[2]) * 1.4, z - 6.0), Vector2(float(q[2]) * 2.0, z - 2.4), Vector2(x, z)], 1.7 if int(q[0]) != Folk.ELDER else 1.5, "stay", q[4], 0.0, _rng.randf_range(0.6, 2.2))
		d.look = Vector2(0.0, head + 0.6)
	# 뒷줄: 손을 흔들고 껑충껑충 뛰는 사람들
	for i in 14:
		var s := -1.0 if i % 2 == 0 else 1.0
		var kind: int = [Folk.MAN, Folk.WOMAN, Folk.MAN, Folk.CHILD, Folk.WOMAN, Folk.MAN, Folk.ELDER][i % 7]
		var z := head - 2.4 - (i / 2) * 1.55 + _rng.randf_range(-0.4, 0.4)
		var d := walk(kind, Folk.STICK if kind == Folk.ELDER else (Folk.HOE if i == 4 else Folk.BARE), [Vector2(s * 2.4, z - 9.0), Vector2(s * 3.4, z - 3.0), Vector2(s * _rng.randf_range(4.0, 5.2), z)], 2.2, "stay", "idle" if kind == Folk.ELDER or i == 4 else "cheer", 0.0, _rng.randf_range(0.0, 3.0))
		d.look = Vector2(0.0, head + 0.6)
	# 아이 둘은 영웅에게 달려간다
	for s in [-1.0, 1.0]:
		var d := walk(Folk.CHILD, Folk.BARE, [Vector2(s * 1.0, head - 13.0), Vector2(s * 0.7, head - 6.0), Vector2(s * 0.85, head - 1.9)], 3.5, "stay", "cheer" if s > 0.0 else "idle", 0.5 + 0.35 * s)
		d.look = Vector2(0.0, head + 0.6)
	# 아직도 문을 나오는 사람들
	for i in 8:
		var s := -1.0 if i % 2 == 0 else 1.0
		var kind: int = [Folk.WOMAN, Folk.MAN, Folk.MAN, Folk.WOMAN][i % 4]
		var d := walk(kind, [Folk.BASKET, Folk.SACK, Folk.JAR, Folk.BASKET][i % 4], [Vector2(s * _rng.randf_range(0.8, 2.2), -12.0), Vector2(s * _rng.randf_range(1.0, 2.4), 2.0), Vector2(s * _rng.randf_range(1.6, 3.0), head - 10.4 - i * 0.5)], 1.6, "stay", "idle", 0.0, _rng.randf_range(0.0, 9.0))
		d.look = Vector2(0.0, head + 0.6)


## 성가퀴 뒤에서 손을 흔드는 사람들. top = 성벽 위의 높이, gate = 문 돈대 위의 높이
func on_wall(top: float, gate: float, n := 12, act := "cheer") -> void:
	for i in n:
		var s := -1.0 if i % 2 == 0 else 1.0
		var high := i < 4
		var x := s * (_rng.randf_range(1.5, 12.5) if high else _rng.randf_range(18.0, 34.0))
		put([Folk.MAN, Folk.WOMAN, Folk.MAN, Folk.CHILD, Folk.WOMAN][i % 5] if not high else Folk.MAN, act, Folk.BARE, x, 1.15 if high else -1.2, _rng.randf_range(-0.2, 0.2), gate if high else top)


## 지키는 성 앞의 살림: 화덕의 밥, 곳간에서 나르는 곡식과 돌, 구경하는 노인과 아이(자리는 camp.gd의 front와 맞춘다)
func yard() -> void:
	for q in [[17.2, 9.8, 0.6], [-14.0, 11.2, 2.4], [24.6, 10.4, 4.0]]:
		var c := Vector2(q[0], q[1])
		var a: float = q[2]
		for e in [[0.0, 1.25, Folk.WOMAN, "work", Folk.BARE], [2.2, 1.5, Folk.WOMAN, "idle", Folk.BASKET], [4.1, 1.7, [Folk.CHILD, Folk.MAN, Folk.ELDER][int(a) % 3], "talk", Folk.BARE]]:
			var at := c + Vector2(sin(a + float(e[0])), cos(a + float(e[0]))) * float(e[1])
			put(e[2], rest({"p": e[4]}, e[3]), Folk.STICK if e[2] == Folk.ELDER else e[4], at.x, at.y, c)
	for q in [[5.6, 4.6, Folk.ELDER, Folk.STICK, "idle"], [6.5, 5.1, Folk.CHILD, Folk.BARE, "idle"], [-5.6, 4.4, Folk.WOMAN, Folk.BABY, "idle"], [-6.6, 4.9, Folk.ELDER, Folk.STICK, "talk"], [-6.9, 7.6, Folk.CHILD, Folk.BARE, "call"]]:
		put(q[2], q[4], q[3], q[0], q[1], Vector2(q[0] * 0.4, 30.0))
	# 짐꾼: 문을 나와 곳간에 부리고 빈손으로 돌아간다
	for q in [[1.5, 8.0, 5.3, Folk.SACK, 0.0], [2.3, 8.6, 5.0, Folk.POLE, 9.0], [1.2, 7.8, 5.8, Folk.SACK, 17.0], [-1.6, -16.2, 5.2, Folk.SACK, 3.0], [-2.2, -16.8, 4.8, Folk.POLE, 14.0], [-1.3, -15.9, 5.5, Folk.SACK, 25.0]]:
		var d := walk(Folk.MAN, q[3], [Vector2(q[0], -13.0), Vector2(q[0], 3.6), Vector2(q[1], q[2])], 1.45, "loop", "idle", 0.0, q[4])
		d.load = q[3]


## 우리 진영의 살림: 화덕에서 밥을 짓는 사람과 군량을 나르는 사람(자리는 camp.gd의 ours와 맞춘다)
## 『사기』 「항우본기」: "丁壯苦軍旅，老弱罷轉漕" — 장정은 싸움에, 늙고 약한 이는 군량 나르는 일에 지쳤다
func camp(bank: bool) -> void:
	for q in [[-22.4, 5.2, 0.5], [22.6, 5.0, 2.2], [6.4, 4.2, 4.0]]:
		var c := Vector2(q[0], q[1])
		var a: float = q[2]
		for e in [[0.0, 1.2, Folk.MAN, "work"], [2.6, 1.6, [Folk.MAN, Folk.ELDER, Folk.MAN][int(a) % 3], "talk"]]:
			var at := c + Vector2(sin(a + float(e[0])), cos(a + float(e[0]))) * float(e[1])
			put(e[2], e[3], Folk.STICK if e[2] == Folk.ELDER else Folk.BARE, at.x, at.y, c)
	# 짐꾼: 강가의 진이면 배다리를 건너 싸움터 가까운 곳에 부린다(틀 안에서 +z가 싸움터)
	var far := 29.6 if bank else 10.6
	for i in 5:
		var x: float = 15.5 + [-0.7, 0.6, -0.2, 0.9, 0.1][i] if bank else 2.0 + 0.8 * (i % 3)
		var d := walk(Folk.MAN, [Folk.SACK, Folk.POLE, Folk.SACK, Folk.POLE, Folk.SACK][i], [Vector2(12.4, 6.8), Vector2(x, 10.6 if bank else 8.4), Vector2(x, far)], 1.35, "loop", "idle", 0.0, 5.2 * i)
		d.load = d.p


## 숨은 마을 사람들: 싸움터 곁의 집 뒤에 웅크린다. at = [x, z, 보는 쪽, 갈래]
func hide_out(at: Array) -> void:
	for q in at:
		put(q[3], "cower" if int(q[3]) != Folk.ELDER else "idle", Folk.STICK if int(q[3]) == Folk.ELDER else Folk.BARE, q[0], q[1], q[2])


## 싸움이 시작되었다: 아낙 · 아이 · 노인은 성안으로 피하고 짐꾼은 마지막 짐을 나른다
func hide_away() -> void:
	for d in list:
		if d.has("load"):
			d.end = "gone"
			continue
		var p: Vector3 = frame.affine_inverse() * (d.at as Vector3)
		var s := 1.0 if p.x > 0.0 else -1.0
		d.p = Folk.STICK if int(d.k) == Folk.ELDER else (Folk.BUNDLE if _rng.randf() < 0.3 and int(d.k) != Folk.CHILD and int(d.p) != Folk.BABY else (Folk.BABY if int(d.p) == Folk.BABY else Folk.BARE))
		send(d, [Vector2(s * 4.6, 5.2), Vector2(s * _rng.randf_range(1.0, 2.6), 1.0), Vector2(s * 1.6, -13.0)], 1.7 if int(d.k) == Folk.ELDER else _rng.randf_range(3.0, 3.8), "gone", "idle", _rng.randf_range(0.0, 1.6), true)


# ------------------------------------------------------------------ 매 프레임
func _process(delta: float) -> void:
	if list.is_empty():
		visible = false
		return
	visible = true
	var moving := false
	for i in range(list.size() - 1, -1, -1):
		var d := list[i]
		if (d.way as PackedVector3Array).is_empty():
			continue
		moving = true
		if not _step(d, delta):
			list.remove_at(i)
	_still -= delta
	if moving or busy or _still <= 0.0:
		_still = 0.15
		_write()


## 길을 따라간다. 거짓 = 사라졌다
func _step(d: Dictionary, delta: float) -> bool:
	if d.wait > 0.0:
		d.wait -= delta
		d.a = rest(d, "idle") if d.s <= 0.0 and not d.has("keep") else d.a
		return true
	d.s += d.v * delta
	var way: PackedVector3Array = d.way
	var left: float = d.s
	for i in way.size() - 1:
		var a := way[i]
		var b := way[i + 1]
		var ln := Vector2(b.x - a.x, b.z - a.z).length()
		if left <= ln or (i == way.size() - 2 and left < ln + 0.001):
			var p := a.lerp(b, clampf(left / maxf(ln, 0.001), 0.0, 1.0))
			p.y = _floor(p)
			d.at = p
			var yaw := atan2(b.x - a.x, b.z - a.z)
			d.yaw = yaw if delta <= 0.0 else lerp_angle(d.yaw, yaw, 1.0 - exp(-7.0 * delta))
			d.a = gait(d)
			d.ph = fposmod(float(d.ph) + d.v * delta / Folk.stride(d.a, d.k), 1.0)
			return true
		left -= ln
	match String(d.end):
		"gone":
			return false
		"loop":
			# 짐을 부리고 되돌아온다
			way.reverse()
			d.way = way
			d.s = 0.0
			if int(d.p) != Folk.BARE:
				d.p = Folk.BARE
				d.wait = 1.4
			else:
				d.p = d.load
				d.wait = _rng.randf_range(0.0, 4.0)
			return true
	d.way = PackedVector3Array()
	d.a = rest(d, d.then) if d.then != "hold" or int(d.p) in [Folk.BASKET, Folk.JAR] else "idle"
	d.ph = _rng.randf()
	if d.has("look"):
		var q := frame * Vector3(d.look.x, 0, d.look.y) - (d.at as Vector3)
		d.yaw = atan2(q.x, q.z)
	return true


func _batch(kind: int, far: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = Folk.mesh(kind, far)
	mm.instance_count = 64
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = Folk.material(kind)
	add_child(mi, false, Node.INTERNAL_MODE_BACK)
	return mi


func _write() -> void:
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam != null else Vector3.ZERO
	var n := {}
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for d in list:
		var k: int = d.k
		if not _mm.has(k):
			_mm[k] = [_batch(k, false), _batch(k, true)]
			n[k] = [0, 0]
		elif not n.has(k):
			n[k] = [0, 0]
		var at: Vector3 = d.at
		var f := 0 if at.distance_squared_to(eye) < NEAR * NEAR else 1
		var i: int = n[k][f]
		var mm: MultiMesh = _mm[k][f].multimesh
		if i >= mm.instance_count:
			continue
		n[k][f] = i + 1
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, d.yaw).scaled(Vector3.ONE * float(d.get("big", 1.0))), at))
		mm.set_instance_custom_data(i, Color(Folk.act(d.a), d.ph, d.r, d.p))
		lo = lo.min(at)
		hi = hi.max(at)
	var box := AABB(lo - Vector3(2, 1, 2), hi - lo + Vector3(4, 4, 4))
	for k in _mm:
		for f in 2:
			var mi: MultiMeshInstance3D = _mm[k][f]
			var c: int = n[k][f] if n.has(k) else 0
			mi.multimesh.visible_instance_count = c
			mi.visible = c > 0
			mi.custom_aabb = box


## 셀 때: 지금 보이는 사람 수
func count() -> int:
	return list.size()
