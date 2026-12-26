extends RefCounted
## 영웅·동료·적장의 입체 얼굴: 초상에서 만든 얼굴 모양과 그림(tools/ai/face3d.py)을 머리뼈에 붙인다. 병사에게는 쓰지 않는다.
## 자리는 사람 몸의 쉬는 자세(T자) 기준이라 머리뼈의 쉬는 자세를 거꾸로 돌려 붙이면 제자리에 온다.

## 종이에 그린 살빛을 들판의 햇빛에 맞게 눅인다(귀와 목의 살도 같은 값을 써야 얼굴만 뜨지 않는다)
const TONE := Color(0.88, 0.82, 0.74)
## 흰 종이 그대로인 초상은 핏기를 더한다
const TONES := {"yuji": Color(0.97, 0.845, 0.765)}

## 가르마를 타 이마가 드러난 사람: 얼굴의 위 테두리에서 머리 선까지 살을 이어 짓는다(머리채는 lady.gd)
const BARE := ["yuji"]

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
	return TONES.get(id, TONE)


## 귀 · 목 · 손의 살빛
static func skin(id: String) -> Color:
	return Color(String(data().people[id].skin)) * tone(id)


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
	if id in BARE:
		_brow(v, t, ix, d["rim"], base)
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
static func attach(skel: Skeleton3D, id: String, rest: Transform3D) -> ShaderMaterial:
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
	mi.material_override = mat
	ba.add_child(mi)
	return mat
