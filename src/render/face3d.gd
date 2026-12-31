extends RefCounted
## 영웅·동료·적장의 입체 얼굴: 초상에서 만든 얼굴 모양과 그림(tools/ai/face3d.py)을 머리뼈에 붙인다. 병사에게는 쓰지 않는다.
## 자리는 사람 몸의 쉬는 자세(T자) 기준이라 머리뼈의 쉬는 자세를 거꾸로 돌려 붙이면 제자리에 온다.

## 종이에 그린 살빛을 들판의 햇빛에 맞게 눅인다(귀와 목의 살도 같은 값을 써야 얼굴만 뜨지 않는다)
const TONE := Color(0.88, 0.82, 0.74)
## 흰 종이 그대로인 초상은 핏기를 더한다
const TONES := {"yuji": Color(0.93, 0.825, 0.755)}
const TONE_LADY := Color(0.92, 0.82, 0.75)

## 가르마를 타 이마가 드러난 사람: 얼굴의 위 테두리에서 머리 선까지 살을 이어 짓는다(머리채는 lady.gd)
const Wardrobe = preload("res://src/render/wardrobe.gd")


static func bare(id: String) -> bool:
	return id == "yuji" or Wardrobe.lady(id)


static var _data := {}
static var _mesh := {}


static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open("res://data/faces3d.json", FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_data = d
	return _data


static func has(id: String) -> bool:
	return id != "" and data().get("people", {}).has(id) and ResourceLoader.exists("res://assets/faces/%s.webp" % id)


static func tone(id: String) -> Color:
	return TONES.get(id, TONE_LADY if bare(id) else TONE)


## 귀 · 목 · 손의 살빛
static func skin(id: String) -> Color:
	return Color(String(data().people[id].skin)) * tone(id)


## 정면 붓그림(assets/faces/이름_front.webp)의 살빛
static func front_skin(id: String) -> Color:
	return Color(String((data().people[id] as Dictionary).get("front", data().people[id].skin)))


## 정면 붓그림 속 귀의 자리 [귀밑머리의 x 왼쪽 · 오른쪽, 바깥 x, 아래 y, 위 y, 귀밑머리의 기울기, 귀밑머리가 끝나는 높이]. 없으면 빈 배열
static func ear(id: String) -> Array:
	return (data().get("people", {}).get(id, {}) as Dictionary).get("ear", [])


## 틀에서 벗어난 턱 끝의 자리(수염을 턱에 맞춘다)
static func chin(id: String) -> Vector3:
	var off: PackedByteArray = Marshalls.base64_to_raw(String(data().people[id].off))
	return Vector3(0.0, off.decode_s16(152 * 6 + 2), off.decode_s16(152 * 6 + 4)) * 0.0001


static func mesh(id: String) -> ArrayMesh:
	if _mesh.has(id):
		return _mesh[id]
	var d := data()
	var off: PackedByteArray = Marshalls.base64_to_raw(String(d.people[id].off))
	var base: Array = d["base"]
	var uv: Array = d["uv"]
	var v := PackedVector3Array()
	var t := PackedVector2Array()
	for i in base.size() / 3:
		v.append(Vector3(float(base[i * 3]), float(base[i * 3 + 1]), float(base[i * 3 + 2]))
			+ Vector3(off.decode_s16(i * 6), off.decode_s16(i * 6 + 2), off.decode_s16(i * 6 + 4)) * 0.0001)
		t.append(Vector2(float(uv[i * 2]), float(uv[i * 2 + 1])))
	var ix := PackedInt32Array()
	for q in d["tri"]:
		ix.append(int(q))
	if bare(id):
		_brow(v, t, ix, d["rim"], base)
	else:
		var top := String((Wardrobe.T.get(id, {}) as Dictionary).get("top", "bun"))
		_mesh[id] = _melted(v, t, ix, d["rim"], top in ["cap", "guan", "helm", "band", "diadem", "drum", "kingcap", "furhat", "straw"], top in ["bun", "band", "pony", "crown", "diadem"])
		return _mesh[id]
	var front := ix.size()
	# 테두리를 머리 속으로 접어 넣는다(옆에서 봐도 틈이 없게)
	var edge := {}
	for k in range(0, ix.size(), 3):
		for e in 3:
			var a := ix[k + e]
			var b := ix[k + (e + 1) % 3]
			var key := Vector2i(mini(a, b), maxi(a, b))
			if edge.has(key):
				edge.erase(key)
			else:
				edge[key] = Vector2i(a, b)
	var inner := {}
	for key in edge:
		for a in [edge[key].x, edge[key].y]:
			if not inner.has(a):
				inner[a] = v.size()
				var p := v[a]
				v.append(Vector3(p.x * 0.86, 1.66 + (p.y - 1.66) * 0.93, p.z - 0.045))
				t.append(t[a])
		var q: Vector2i = edge[key]
		ix.append_array([q.x, inner[q.x], q.y, q.y, inner[q.x], inner[q.y]])
	var n := PackedVector3Array()
	n.resize(v.size())
	for k in range(0, front, 3):
		var c := (v[ix[k + 1]] - v[ix[k]]).cross(v[ix[k + 2]] - v[ix[k]])
		for e in 3:
			n[ix[k + e]] += c
	var flip := -1.0 if n[1].z < 0.0 else 1.0
	for i in n.size():
		n[i] = n[i].normalized() * flip if n[i].length_squared() > 0.0 else Vector3.ZERO
	for a in inner:
		n[inner[a]] = n[a]
	_outward(ix, flip)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = t
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_mesh[id] = m
	return m


## 도는 방향을 바깥이 앞이 되게(고도는 시계 방향이 앞). 뒤집혀 있으면 셰이더가 면의 방향을 거꾸로 돌려 얼굴이 해를 등진 빛을 받는다(12/30에 찾음)
static func _outward(ix: PackedInt32Array, flip: float) -> void:
	if flip > 0.0:
		for k in range(0, ix.size(), 3):
			var a := ix[k + 1]
			ix[k + 1] = ix[k + 2]
			ix[k + 2] = a


## 머리와 목의 겉면(body.gdshader의 무늬 3.8이 그리는 것과 같은 자리)
static var _skull := {}

static func _head() -> Dictionary:
	if _skull.is_empty():
		var M = load("res://src/render/mannequin.gd")
		var o := {"v": [], "n": [], "c": [], "p": [], "b": [], "w": [], "i": []}
		M._flesh(o, 0, -1, {"head": [Color.WHITE, 0.0], "neck": [Color.WHITE, 0.0]}, func(p: Vector3, _n: Vector3, part: String) -> Vector3: return p - Vector3(0, 0, M._face_back(p)) if part == "head" else M._neck_in(p))
		_skull = {"v": PackedVector3Array(o["v"]), "n": PackedVector3Array(o["n"]), "i": PackedInt32Array(o["i"])}
	return _skull


## 겉면에서 p에 가장 가까운 자리와 그 바깥쪽
static func _land(p: Vector3) -> Array:
	var h := _head()
	var hv: PackedVector3Array = h.v
	var hn: PackedVector3Array = h.n
	var hi: PackedInt32Array = h.i
	var best := 1e9
	var at := p
	var up := Vector3.UP
	for k in range(0, hi.size(), 3):
		var a := hv[hi[k]]
		if absf(a.y - p.y) > 0.05 or absf(a.x - p.x) > 0.05 or absf(a.z - p.z) > 0.05:
			continue
		var b := hv[hi[k + 1]]
		var c := hv[hi[k + 2]]
		# 세모 안에서 가장 가까운 자리: 면에 내린 발이 밖이면 세 변에서 찾는다
		var u := b - a
		var w := c - a
		var fn := u.cross(w)
		var area := fn.length_squared()
		if area < 1e-14:
			continue
		var r := p - a
		var g := u.cross(r).dot(fn) / area
		var e := r.cross(w).dot(fn) / area
		var q: Vector3
		if e >= 0.0 and g >= 0.0 and e + g <= 1.0:
			q = a + u * e + w * g
		else:
			q = Geometry3D.get_closest_point_to_segment(p, a, b)
			for s in [[b, c], [c, a]]:
				var q2 := Geometry3D.get_closest_point_to_segment(p, s[0], s[1])
				if q2.distance_squared_to(p) < q.distance_squared_to(p):
					q = q2
		var dd := q.distance_squared_to(p)
		if dd < best:
			best = dd
			at = q
			var wa := 1.0 / (q.distance_to(a) + 0.0005)
			var wb := 1.0 / (q.distance_to(b) + 0.0005)
			var wc := 1.0 / (q.distance_to(c) + 0.0005)
			up = (hn[hi[k]] * wa + hn[hi[k + 1]] * wb + hn[hi[k + 2]] * wc).normalized()
	return [at, up]


## 얼굴의 둘레를 머리뼈까지 살로 이어 짓는다(오려 붙인 티가 나지 않게, 12/30). UV2 = (테두리까지의 거리 cm, 이은 띠의 진행)
static func _melted(v: PackedVector3Array, t: PackedVector2Array, ix: PackedInt32Array, rim: Array, hat: bool, swept := false) -> ArrayMesh:          # swept = 머리채(regalia.gd의 combed)가 위를 덮는 사람
	const ROWS := 8
	var u2 := PackedVector2Array()
	for p in v:
		var dd := 1e9
		for r in rim:
			dd = minf(dd, p.distance_squared_to(v[int(r)]))
		u2.append(Vector2(sqrt(dd) * 100.0, 0.0))
	# 테두리의 변(앞면의 도는 방향 그대로)
	var edge := {}
	for k in range(0, ix.size(), 3):
		for e in 3:
			var a := ix[k + e]
			var b := ix[k + (e + 1) % 3]
			var key := Vector2i(mini(a, b), maxi(a, b))
			if edge.has(key):
				edge.erase(key)
			else:
				edge[key] = [a, b, ix[k + (e + 2) % 3]]
	var out := {}          # 테두리 점 → 바깥으로 나가는 쪽
	for key in edge:
		var e: Array = edge[key]
		var m := (v[e[0]] + v[e[1]]) * 0.5
		var ed := (v[e[1]] - v[e[0]]).normalized()
		var o := m - v[e[2]]
		o = (o - ed * o.dot(ed)).normalized()
		for q in [e[0], e[1]]:
			out[q] = (out.get(q, Vector3.ZERO) as Vector3) + o
	var rows := {}
	var ends := {}
	for a in out:
		var p := v[a]
		var o: Vector3 = (out[a] as Vector3).normalized()
		var low := 1.0 - smoothstep(1.575, 1.625, p.y)          # 턱 밑은 목 쪽으로 말아 넣는다
		var reach := lerpf(lerpf(0.026, 0.060, smoothstep(1.700, 1.738, p.y)), 0.006, low)          # 이마 위는 길게 넘겨 턱이 지지 않게
		var to := _land(p + o * reach + Vector3(0, 0.3, -1.0) * reach * 0.35 * smoothstep(1.700, 1.738, p.y) + Vector3(-p.x * 0.10, -0.002, -0.030) * low)
		var goal: Vector3 = to[0] + (to[1] as Vector3) * 0.0012
		var bend := p + o * p.distance_to(goal) * 0.45
		var list := [a]
		for r in range(1, ROWS + 1):
			var k := float(r) / float(ROWS)
			list.append(v.size())
			var at := p.lerp(bend, k).lerp(bend.lerp(goal, k), k) + (to[1] as Vector3) * 0.0045 * sin(PI * k) * (1.0 - low)
			if swept and p.y > 1.700:
				at = at.lerp(p.lerp(goal, k) - (to[1] as Vector3) * 0.003 * sin(PI * k), smoothstep(1.700, 1.725, p.y))          # 머리채 밑으로 숨는다
			if hat and at.y > 1.728:          # 머리띠 · 두건 · 투구 안으로 눌러 담는다
				var over := sqrt(pow(at.x / 0.0890, 2.0) + pow((at.z + 0.002) / 0.1140, 2.0))
				if over > 1.0:
					at = at.lerp(Vector3(at.x / over, at.y, (at.z + 0.002) / over - 0.002), smoothstep(1.728, 1.740, at.y))
			v.append(at)
			t.append(t[a])
			u2.append(Vector2(0.0, k))
		rows[a] = list
		ends[list[ROWS]] = to[1]
	for key in edge:
		var e: Array = edge[key]
		var p: Array = rows[e[0]]
		var q: Array = rows[e[1]]
		for r in ROWS:
			ix.append_array([p[r], p[r + 1], q[r], q[r], p[r + 1], q[r + 1]])
	var n := PackedVector3Array()
	n.resize(v.size())
	for k in range(0, ix.size(), 3):
		var c := (v[ix[k + 1]] - v[ix[k]]).cross(v[ix[k + 2]] - v[ix[k]])
		for e in 3:
			n[ix[k + e]] += c
	var flip := -1.0 if n[1].z < 0.0 else 1.0
	for i in n.size():
		n[i] = n[i].normalized() * flip
	for i in ends:
		n[i] = ends[i]
	for a in rows:          # 띠의 끝 쪽은 머리의 결을 따라 부드럽게 넘어간다
		var last: Vector3 = ends[rows[a][ROWS]]
		for r in range(1, ROWS):
			var i: int = rows[a][r]
			n[i] = n[i].lerp(last, float(r) / float(ROWS)).normalized()
	_outward(ix, flip)
	# 목: 머리와 옷깃 사이의 빈 데를 메운다
	var ring := [[1.652, 0.048, 0.038, -0.050], [1.626, 0.052, 0.046, -0.052], [1.590, 0.053, 0.052, -0.050], [1.550, 0.056, 0.054, -0.048], [1.500, 0.058, 0.055, -0.046]]
	var from := v.size()
	for r in ring:
		for s in 17:
			var a := TAU * s / 16.0
			v.append(Vector3(sin(a) * float(r[1]), r[0], float(r[3]) + cos(a) * float(r[2])))
			n.append(Vector3(sin(a), 0.0, cos(a)))
			t.append(Vector2(0.5, 0.5))
			u2.append(Vector2(0.0, 1.0))
	for r in ring.size() - 1:
		for s in 16:
			var a := from + r * 17 + s
			ix.append_array([a, a + 1, a + 17, a + 1, a + 18, a + 17])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = t
	arr[Mesh.ARRAY_TEX_UV2] = u2
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## 이마: 위 테두리의 점들을 머리통을 따라 정수리 쪽으로 다섯 줄 넘긴다
static func _brow(v: PackedVector3Array, t: PackedVector2Array, ix: PackedInt32Array, rim: Array, base: Array) -> void:
	var mid := Vector3(0.0, 1.712, -0.022)
	var line := []
	for r in rim:
		if float(base[int(r) * 3 + 1]) > 1.72:
			line.append(int(r))
	line.sort_custom(func(a, b): return v[a].x < v[b].x)
	var way := signf((v[ix[1]] - v[ix[0]]).cross(v[ix[2]] - v[ix[0]]).z)
	var last := line
	for k in range(1, 6):
		var row := []
		var up := deg_to_rad(5.5 * k)
		for i in line:
			var q := v[i] - mid
			row.append(v.size())
			v.append(mid + q.rotated(Vector3(-q.z, 0, q.x).normalized(), up) * (1.0 - 0.6 * up * up))
			t.append(t[i] + Vector2(0.0, 0.05))
		for s in line.size() - 1:
			for q in [[last[s], last[s + 1], row[s]], [last[s + 1], row[s + 1], row[s]]]:
				var c := (v[q[1]] - v[q[0]]).cross(v[q[2]] - v[q[0]])
				var same := c.dot(v[q[0]] - mid) * way > 0.0
				ix.append_array([q[0], q[1], q[2]] if same else [q[0], q[2], q[1]])
		last = row


## 뼈대(skel)의 머리뼈에 얼굴을 붙이고 재질을 돌려준다
static func attach(skel: Skeleton3D, id: String, rest: Transform3D, hair := Color(0.10, 0.095, 0.09), jaw := false) -> ShaderMaterial:
	var ba := BoneAttachment3D.new()
	ba.bone_name = "DEF-head"
	skel.add_child(ba)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(id)
	mi.transform = rest.affine_inverse()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://src/render/face3d.gdshader")
	mat.set_shader_parameter("tex", load("res://assets/faces/%s.webp" % id))
	mat.set_shader_parameter("tone", tone(id))
	mat.set_shader_parameter("skin_col", skin(id))
	mat.set_shader_parameter("hair_col", hair)
	mat.set_shader_parameter("jaw", 1.0 if jaw else 0.0)
	mat.set_shader_parameter("swept", 1.0 if String((Wardrobe.T.get(id, {}) as Dictionary).get("top", "bun")) in ["bun", "crown", "pony"] else 0.0)
	mat.set_shader_parameter("melt", 0.0 if bare(id) else 1.0)
	mi.material_override = mat
	ba.add_child(mi)
	return mat
