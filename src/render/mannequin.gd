extends RefCounted
## 사람 몸: Quaternius의 Universal Animation Library 마네킹(CC0)에 옷·갑옷·머리를 입힌다.
## - body_mesh(look): 영웅·장수용. Skeleton3D와 스킨으로 움직인다(doll.gd가 관절 자세를 뼈에 옮김).
## - crowd_mesh(kind): 병사 무리용. 다각형을 줄이고 무기를 붙인 뒤, 뼈 번호·무게를 CUSTOM0·1에 넣는다.
##   움직임은 soldier.gdshader가 bake()로 구운 뼈 행렬 그림을 읽어 직접 계산한다(MultiMesh 한 번에 수백 명).
## 정점 속성: COLOR = (바탕색, a = 편 색으로 바꿀 정도), 영웅 메시 CUSTOM0 = (쉬는 자세 위치, 부위 번호)
## 부위 번호(무늬): 0 민무늬, 1 찰갑, 2 각반(감은 천), 3 얼굴, 4 옷자락(밑단 띠), 5 금속, 6 병사 머리

const Wardrobe = preload("res://src/render/wardrobe.gd")
const SRC := "res://assets/models/ual/UAL1_Standard.glb"
const SRC2 := "res://assets/models/ual/UAL2_Standard.glb"
## 말: Quaternius의 Farm Animals 묶음(CC0). 기병은 말 뼈와 사람 뼈를 그림 한 장에 이어 굽는다.
const HORSE_SRC := "res://assets/models/horse/horse.fbx"
const HORSE_SCALE := 0.31
const K_BOW := 3
const K_CAV := 4

const P_PLAIN := 0.0
const P_LAMELLAR := 1.0
const P_WRAP := 2.0
const P_FACE := 3.0
const P_HEM := 4.0
const P_METAL := 5.0
const P_COAT := 7.0  # 말 털: 마리마다 빛깔이 다르다
const P_GOWN := 8.0  # 여인의 윗옷: 가슴 앞에서 엇갈리는 흰 깃(오른섶)
const P_LAPEL := 8.3  # 목과 가슴 위: 엇갈린 옷깃과 목의 살빛을 화면에서 점마다 가른다
const P_HERO := 3.8  # 입체 얼굴을 붙이는 영웅의 머리: 머리선을 점마다 가르고 얼굴은 그리지 않는다(face3d.gd)
const P_HEAD := 6.0  # 병사 머리: 얼굴·머리카락(두건) 경계를 화면에서 점마다 가른다(다각형이 적어도 또렷하게)

const SKIN := Color(0.70, 0.56, 0.42)
const HAIR := Color(0.07, 0.06, 0.06)
const SHOE := Color(0.08, 0.07, 0.07)
const WRAP := Color(0.30, 0.27, 0.23)
const WOOD := Color(0.36, 0.26, 0.17)
const STEEL := Color(0.52, 0.53, 0.52)
const BRONZE := Color(0.60, 0.46, 0.26)

## 쉬는 자세(T자)에서 팔을 아래로 내리는 회전: 오른팔(-X)은 Z축으로 +90°, 왼팔은 -90°
static var ARM_DOWN_R := Basis(Vector3(0, 0, 1), PI * 0.5)
static var ARM_DOWN_L := Basis(Vector3(0, 0, 1), -PI * 0.5)

static var _d: Dictionary = {}


## 원본 자료(뼈 이름·부모·쉬는 자세, 메시 배열, 스킨, 동작)를 한 번만 읽어 둔다. 노드는 곧바로 지운다.
static func data() -> Dictionary:
	if not _d.is_empty():
		return _d
	var root: Node = (load(SRC) as PackedScene).instantiate()
	var mi: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
	var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
	var names := PackedStringArray()
	var parents := PackedInt32Array()
	var rest: Array[Transform3D] = []
	var grest: Array[Transform3D] = []
	for i in sk.get_bone_count():
		names.append(sk.get_bone_name(i))
		parents.append(sk.get_bone_parent(i))
		rest.append(sk.get_bone_rest(i))
		grest.append(sk.get_bone_global_rest(i))
	var anims := {}
	for a in ap.get_animation_list():
		anims[String(a)] = {"anim": ap.get_animation(a), "prefix": "Rig/Skeleton3D:", "map": {}}
	var mesh: ArrayMesh = mi.mesh
	var surfs := []
	for s in mesh.get_surface_count():
		surfs.append(mesh.surface_get_arrays(s))
	var skin: Skin = mi.skin
	root.free()
	# 두 번째 묶음(UAL2)은 같은 마네킹이고 쉬는 자세가 같다(12/16 확인). 뼈 이름만 다르므로 위치로 짝을 맞춘다.
	var root2: Node = (load(SRC2) as PackedScene).instantiate()
	var sk2: Skeleton3D = root2.find_children("*", "Skeleton3D", true, false)[0]
	var ap2: AnimationPlayer = root2.find_children("*", "AnimationPlayer", true, false)[0]
	var map2 := {}
	for i in sk2.get_bone_count():
		var n2 := sk2.get_bone_name(i)
		if n2.contains("leaf"):
			continue
		var o2 := sk2.get_bone_global_rest(i).origin
		for k in grest.size():
			if grest[k].origin.distance_to(o2) < 0.002 and not map2.values().has(names[k]):
				map2[n2] = names[k]
				break
	for a in ap2.get_animation_list():
		if not anims.has(String(a)):
			anims[String(a)] = {"anim": ap2.get_animation(a), "prefix": "Armature/Skeleton3D:", "map": map2}
	root2.free()
	var bind_of := {}
	var bind_bone := PackedInt32Array()
	for b in skin.get_bind_count():
		var bn := String(skin.get_bind_name(b))
		var bi := skin.get_bind_bone(b)
		if bi < 0:
			bi = names.find(bn)
		bind_bone.append(bi)
		bind_of[names[bi]] = b
	_d = {"names": names, "parents": parents, "rest": rest, "grest": grest, "anims": anims,
		"surfs": surfs, "skin": skin, "bind_of": bind_of, "bind_bone": bind_bone}
	return _d


## 끝낼 때 정적 캐시를 비워 '쓰던 자원이 남음' 경고가 나오지 않게 한다.
static func clear() -> void:
	_d = {}
	_crowd = {}
	_h = {}
	_rider = {}


static func bone(name: String) -> int:
	return (data()["names"] as PackedStringArray).find(name)


## 영웅·장수용 뼈대(쉬는 자세)
static func make_skeleton() -> Skeleton3D:
	var d := data()
	var sk := Skeleton3D.new()
	var names: PackedStringArray = d["names"]
	for i in names.size():
		sk.add_bone(names[i])
	for i in names.size():
		sk.set_bone_parent(i, d["parents"][i])
		sk.set_bone_rest(i, d["rest"][i])
	sk.reset_bone_poses()
	return sk


# ------------------------------------------------------------------ 옷 입히기
## look: cloth(옷), armor(갑옷), trim(테두리), tint(편 색 비율: 병사 1, 영웅 0), armored(찰갑),
##       head("scarf" 두건 | "cap" 관 | "crest" 깃 달린 갈관 | "bun" 상투만), robe(옷자락 길이 0~1),
##       band(이마에 두른 띠의 색), beard(수염 0 없음 · 1 다듬은 수염)
##       lady(가는 몸매 · 긴 치마 · 넓은 소매 · 옆으로 묶어 내린 머리), sash(허리띠 색), inner(속치마와 깃의 색)
static func _look_defaults(look: Dictionary) -> Dictionary:
	var l := {"inner": Color("#d8d1c2"), "sash": look.get("trim", Color(0.6, 0.15, 0.12)), "cloth": Color(0.55, 0.2, 0.15), "armor": Color(0.11, 0.10, 0.09), "trim": Color(0.6, 0.15, 0.12),
		"tint": 0.0, "armored": true, "head": "bun", "robe": 1.0, "skin": SKIN, "hair": HAIR}
	for k in look:
		l[k] = look[k]
	return l


## 몸 정점을 부위별로 칠하고 옷·갑옷 두께만큼 부풀린다. lod >= 0이면 줄인 삼각형 목록을 쓴다.
## 돌려줌: {"v","n","c","p"(무늬),"b"(뼈 4개),"w"(무게 4개),"i"}
static func _body_parts(look: Dictionary, lod_body: int, lod_joint: int) -> Dictionary:
	var d := data()
	var names: PackedStringArray = d["names"]
	var bind_bone: PackedInt32Array = d["bind_bone"]
	# 모으는 동안은 참조형 Array(사전 안의 Packed 배열은 append가 제자리에 반영되지 않을 수 있음)
	var out := {"v": [], "n": [], "c": [], "p": [], "b": [], "w": [], "i": []}
	var cloth: Color = look["cloth"]
	var armor: Color = look["armor"]
	var trim: Color = look["trim"]
	var tint: float = look["tint"]
	var armored: bool = look["armored"]
	var lady: bool = look.get("lady", false)
	var wear: bool = look.has("wear") and not lady       # 초상대로 갖춰 입은 사람(wardrobe.gd)
	for si in (d["surfs"] as Array).size():
		var arr: Array = d["surfs"][si]
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var bs: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var ws: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var lod := lod_body if si == 0 else lod_joint
		if lod >= 0:
			idx = _lod_indices(arr, lod)
		# 쓰는 정점만 남긴다
		var remap := {}
		var base: int = (out["v"] as Array).size()
		for k in idx:
			if remap.has(k):
				continue
			remap[k] = base + remap.size()
			var p: Vector3 = vs[k]
			var n: Vector3 = ns[k]
			var best := 0
			for q in 4:
				if ws[k * 4 + q] > ws[k * 4 + best]:
					best = q
			var bn: String = names[bind_bone[bs[k * 4 + best]]]
			var col := cloth
			var tt := tint
			var pat := P_PLAIN
			var puff := 0.0
			if bn.contains("head") and look.get("head_frag", false):
				col = look["skin"]
				tt = 0.0
				pat = P_HEAD
			elif bn.contains("head") and look.get("face3d", false) and not lady:
				col = look["skin"]
				tt = 0.0
				pat = P_HERO
				p.z -= _face_back(p)
			elif bn.contains("head"):
				var hair_line := p.y > 1.735 or (p.z < 0.0 and p.y > 1.6) or (p.y > 1.69 and absf(p.x) > 0.07)
				if hair_line:
					col = look["hair"]
					tt = 0.0
					if look["head"] == "scarf" and p.y > 1.70:
						col = cloth
						tt = tint
						puff = 0.01
				else:
					col = look["skin"]
					tt = 0.0
					pat = P_FACE + (0.4 if lady else (0.2 if look.get("beard", 0) > 0 else 0.0))
			elif bn.contains("neck"):
				col = cloth.darkened(0.15)
				puff = 0.012
				if wear:
					pat = P_LAPEL
					puff = 0.004
			elif wear and (bn.contains("spine") or bn.contains("shoulder")):
				# 옷깃 · 옷 · 갑옷의 경계는 화면에서 점마다 가른다(body.gdshader의 lapel)
				pat = P_LAPEL
				puff = lerpf(0.024, 0.010, smoothstep(1.450, 1.490, p.y)) if armored else 0.012
			elif bn.contains("spine") or bn.contains("shoulder"):
				if armored and p.y < 1.47:
					col = armor
					tt = 0.0
					pat = P_LAMELLAR
					puff = 0.024
				else:
					puff = 0.012
			elif bn.contains("hips"):
				if armored and p.y > 0.86:
					col = armor
					tt = 0.0
					pat = P_LAMELLAR
					puff = 0.024
				else:
					puff = -0.012 if look.get("long", false) and wear else 0.014
			elif wear and armored and bn.contains("upper_arm"):
				# 어깨 갑옷도 점마다 그린다(갑옷 밑으로 팔이 비어져 나오지 않게)
				pat = P_LAPEL
				puff = lerpf(0.026, 0.010, smoothstep(0.322, 0.334, absf(p.x)))
			elif bn.contains("upper_arm"):
				puff = 0.012
			elif wear and bn.contains("forearm"):
				pat = P_LAPEL
				puff = lerpf(0.008, 0.014, smoothstep(0.594, 0.606, absf(p.x)))
			elif bn.contains("forearm"):
				puff = 0.008
				if absf(p.x) > 0.6:
					col = armor if armored else cloth.darkened(0.25)
					tt = 0.0 if armored else tint
					puff = 0.012
			elif bn.contains("hand") or bn.contains("f_") or bn.contains("thumb"):
				col = look["skin"]
				tt = 0.0
			elif bn.contains("thigh"):
				col = cloth.darkened(0.1)
				puff = 0.014
				if wear:
					puff = lerpf(0.012, -0.020, smoothstep(0.66, 0.84, p.y))      # 옷자락과 갑옷 치마 밖으로 비어져 나오지 않게
			elif bn.contains("shin"):
				col = WRAP
				tt = 0.0
				pat = P_WRAP
				puff = 0.01
				if p.y > 0.47:
					col = cloth.darkened(0.1)
					tt = tint
					pat = P_PLAIN
			elif bn.contains("foot") or bn.contains("toe"):
				col = SHOE
				tt = 0.0
				puff = 0.006
			if lady:
				# 머리선과 깃의 경계는 화면에서 점마다 가른다(body_pattern의 lady_head · gown_front)
				if bn.contains("head"):
					puff = 0.009 if col == look["hair"] else 0.0
					col = look["skin"]
					pat = P_FACE + 0.4
					if look.get("face3d", false):
						pat = P_FACE + 0.6
						p.z -= _face_back(p)
				elif bn.contains("neck") or bn.contains("spine") or bn.contains("shoulder"):
					col = cloth
					pat = P_GOWN
					puff = 0.004 if not bn.contains("neck") else -0.004
				elif bn.contains("shin") or bn.contains("thigh"):
					col = (look["inner"] as Color).darkened(0.22)     # 치마 밖으로 비쳐도 속치마로 보이게
					pat = P_PLAIN
					puff = -0.008
				elif bn.contains("hips"):
					puff = 0.004
				else:
					puff = -0.006
				var core := 0.0
				var limb := 0.0
				for q in 4:
					var wn: String = names[bind_bone[bs[k * 4 + q]]]
					if wn.contains("spine") or wn.contains("shoulder") or wn.contains("hips") or wn.contains("neck"):
						core += ws[k * 4 + q]
					elif wn.contains("arm"):
						limb += ws[k * 4 + q]
				p = _slim(p + n * puff, core)
				puff = 0.0
				# 팔은 가늘게(축은 어깨 높이), 치마 속의 다리는 더 가늘게
				p.y = lerpf(p.y, 1.441 + (p.y - 1.441) * 0.78, limb)
				p.z = lerpf(p.z, -0.067 + (p.z + 0.067) * 0.78, limb)
				if bn.contains("thigh") or bn.contains("shin"):
					var cx := 0.088 * signf(p.x)
					var kk := 0.62 if bn.contains("thigh") else 0.70
					p.x = cx + (p.x - cx) * kk
					p.z = -0.02 + (p.z + 0.02) * kk
			out["v"].append(p + n * puff)
			out["n"].append(n)
			out["c"].append(Color(col.r, col.g, col.b, tt))
			out["p"].append(pat)
			for q in 4:
				out["b"].append(bs[k * 4 + q])
				out["w"].append(ws[k * 4 + q])
		for k in idx:
			out["i"].append(remap[k])
	if look.get("crisp", false) or lady or wear:
		_crisp(out)
	if lady:
		_add_gown(out, look)
		_add_sleeves(out, look)
		_add_lady_head(out, look)
		return out
	if look.get("long", false) and wear:
		_add_gown(out, look, 1.20)
		_add_sleeves(out, look, 1.14)
		Wardrobe.add_head(new(), out, look)
		return out
	_add_robe(out, look)
	if armored:
		_add_armor_skirt(out, look)
		if not wear:
			_add_pauldrons(out, look)
	if wear:
		# 몸통 조각 사이의 틈으로 등 뒤가 비치지 않게 속을 채운다
		var sw := [["DEF-spine.003", 1.0], ["DEF-spine.003", 0.6], ["DEF-spine.002", 0.7], ["DEF-spine.001", 0.7], ["DEF-hips", 0.8]]
		_tube(out, [[1.440, 0.118, 0.098, -0.030], [1.330, 0.134, 0.126, -0.018], [1.220, 0.122, 0.112, -0.008], [1.120, 0.114, 0.100, 0.006], [1.000, 0.126, 0.108, -0.006]], 14,
			armor.darkened(0.55) if armored else cloth.darkened(0.2), 0.0, 6.6, func(r, _a): return [sw[r], ["DEF-spine.002", 1.0 - float(sw[r][1])]], false)
	_add_belt(out, look)
	if look.get("face3d", false) and look.has("wear"):
		Wardrobe.add_head(new(), out, look)
	else:
		_add_head(out, look)
	return out


## 입체 얼굴이 놓일 앞면은 뒤로 물린다(얼굴 뒤로 비치지 않게)
static func _face_back(p: Vector3) -> float:
	return 0.034 * smoothstep(0.015, 0.065, p.z) * smoothstep(1.545, 1.556, p.y) * (1.0 - smoothstep(1.742, 1.758, p.y))


## 다각형을 줄인 몸: 색·무늬가 다른 정점이 섞인 삼각형은 많은 쪽(모두 다르면 첫 정점)으로 통일한다.
## 그러지 않으면 큰 삼각형 위로 갑옷·옷 색이 번져 얼룩져 보인다. 경계는 삼각형 모서리를 따라 또렷해진다.
static func _crisp(out: Dictionary) -> void:
	var idx: Array = out["i"]
	var cols: Array = out["c"]
	var pats: Array = out["p"]
	var dup := {}
	for t in range(0, idx.size(), 3):
		var v0: int = idx[t]
		var v1: int = idx[t + 1]
		var v2: int = idx[t + 2]
		var s01: bool = cols[v0] == cols[v1] and pats[v0] == pats[v1]
		var s12: bool = cols[v1] == cols[v2] and pats[v1] == pats[v2]
		var s02: bool = cols[v0] == cols[v2] and pats[v0] == pats[v2]
		if s01 and s12:
			continue
		var src := v1 if (s12 and not s01) else v0
		var sc: Color = cols[src]
		var sp: float = pats[src]
		for q in 3:
			var v: int = idx[t + q]
			if cols[v] == sc and pats[v] == sp:
				continue
			var key := "%d|%s|%s" % [v, sc, sp]
			if not dup.has(key):
				dup[key] = (out["v"] as Array).size()
				out["v"].append(out["v"][v])
				out["n"].append(out["n"][v])
				out["c"].append(sc)
				out["p"].append(sp)
				for j in 4:
					out["b"].append(out["b"][v * 4 + j])
					out["w"].append(out["w"][v * 4 + j])
			idx[t + q] = dup[key]


static func _lod_indices(arr: Array, lod: int) -> PackedInt32Array:
	var im := ImporterMesh.new()
	var a2 := []
	a2.resize(Mesh.ARRAY_MAX)
	a2[Mesh.ARRAY_VERTEX] = arr[Mesh.ARRAY_VERTEX]
	a2[Mesh.ARRAY_NORMAL] = arr[Mesh.ARRAY_NORMAL]
	a2[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a2)
	im.generate_lods(25.0, 60.0, [])
	var n := im.get_surface_lod_count(0)
	if n == 0:
		return arr[Mesh.ARRAY_INDEX]
	return im.get_surface_lod_indices(0, mini(lod, n - 1))


static func _bind(name: String) -> int:
	return int(data()["bind_of"][name])


## 정점 하나(뼈 4개까지: [[이름, 무게], ...])
static func _vert(out: Dictionary, p: Vector3, n: Vector3, col: Color, tint: float, pat: float, bw: Array) -> int:
	out["v"].append(p)
	out["n"].append(n.normalized())
	out["c"].append(Color(col.r, col.g, col.b, tint))
	out["p"].append(pat)
	var tot := 0.0
	for e in bw:
		tot += float(e[1])
	for q in 4:
		if q < bw.size():
			out["b"].append(_bind(bw[q][0]))
			out["w"].append(float(bw[q][1]) / maxf(tot, 0.0001))
		else:
			out["b"].append(0)
			out["w"].append(0.0)
	return out["v"].size() - 1


## 고리를 쌓아 만든 관(치마·띠). rings: [[y, rx, rz, cz(, 색)], ...], wfn(고리 번호, 각도) → 뼈 무게
static func _tube(out: Dictionary, rings: Array, seg: int, col: Color, tint: float, pat: float, wfn: Callable, two_sided: bool, cx: float = 0.0) -> void:
	var start: int = (out["v"] as Array).size()
	for r in rings.size():
		var y: float = rings[r][0]
		var rx: float = rings[r][1]
		var rz: float = rings[r][2]
		var cz: float = rings[r][3]
		var rc: Color = rings[r][4] if (rings[r] as Array).size() > 4 else col
		var rt := 0.0 if (rings[r] as Array).size() > 4 else tint  # 따로 색을 준 고리(밑단 띠)는 편 색으로 바꾸지 않음
		for s in seg + 1:
			var a := TAU * float(s) / float(seg)
			var p := Vector3(cx + sin(a) * rx, y, cz + cos(a) * rz)
			var slope := 0.0
			if r + 1 < rings.size():
				slope = (float(rings[r + 1][1]) - rx) / maxf(0.01, y - float(rings[r + 1][0]))
			var n := Vector3(sin(a), slope * 0.6, cos(a))
			_vert(out, p, n, rc, rt, pat, wfn.call(r, a))
	var row := seg + 1
	for r in rings.size() - 1:
		for s in seg:
			var a0 := start + r * row + s
			var b0 := a0 + row
			out["i"].append_array([a0, a0 + 1, b0, a0 + 1, b0 + 1, b0])
	if two_sided:
		# 안쪽 면: 같은 자리, 법선 반대
		var inner: int = (out["v"] as Array).size()
		for r in rings.size():
			for s in seg + 1:
				var k := start + r * row + s
				var col2: Color = out["c"][k]
				out["v"].append(out["v"][k])
				out["n"].append(-(out["n"][k] as Vector3))
				out["c"].append(Color(col2.r * 0.6, col2.g * 0.6, col2.b * 0.6, col2.a))
				out["p"].append(out["p"][k])
				for q in 4:
					out["b"].append(out["b"][k * 4 + q])
					out["w"].append(out["w"][k * 4 + q])
		for r in rings.size() - 1:
			for s in seg:
				var a0 := inner + r * row + s
				var b0 := a0 + row
				out["i"].append_array([a0, b0, a0 + 1, a0 + 1, b0, b0 + 1])


## 다리 쪽 무게: 몸 앞뒤 가운데는 두 다리에 반씩, 옆은 그쪽 다리에. 아래로 갈수록 다리를 많이 따른다.
static func _skirt_weights(r: int, a: float, nring: int, follow: float) -> Array:
	var k := float(r) / float(maxi(1, nring - 1))
	var leg := k * k * follow
	var side := clampf(0.5 + sin(a) * 0.9, 0.0, 1.0)  # sin>0 → +X(인물의 왼쪽)
	var bw := [["DEF-hips", 1.0 - leg]]
	if leg > 0.0:
		bw.append(["DEF-thigh.L", leg * side])
		bw.append(["DEF-thigh.R", leg * (1.0 - side)])
	return bw


static func _add_robe(out: Dictionary, look: Dictionary) -> void:
	var seg: int = look.get("seg", 20)
	var two: bool = look.get("two_sided", true)
	var len: float = look["robe"]
	if len <= 0.0:
		return
	var hem := lerpf(0.78, 0.47, len)
	var cloth: Color = look["cloth"]
	var trim: Color = look["trim"]
	# 밑단 띠: 같은 높이에 고리를 두 번 두어 색 경계를 또렷하게
	var rings := [
		[0.99, 0.165, 0.130, -0.025],
		[0.90, 0.180, 0.145, -0.02],
		[lerpf(0.99, hem, 0.55), 0.205, 0.170, -0.01],
		[hem + 0.045, 0.244, 0.206, 0.003],
		[hem + 0.045, 0.244, 0.206, 0.003, trim],
		[hem, 0.250, 0.212, 0.005, trim],
	]
	_tube(out, rings, seg, cloth, look["tint"], P_PLAIN, func(r, a): return _skirt_weights(mini(r, 4), a, 5, 0.9), two)


# ---------- 여인의 몸(우희) ----------
## 높이마다 [y, 너비의 곱, 두께의 곱]
const SLIM := [[0.80, 0.95, 0.97], [0.95, 0.92, 0.94], [1.08, 0.75, 0.82], [1.14, 0.73, 0.82], [1.28, 0.81, 0.95], [1.42, 0.84, 0.90], [1.50, 0.80, 0.84], [1.57, 0.84, 0.86], [1.64, 1.0, 1.0]]
## 어깨가 좁아진 만큼 위팔 뼈를 안으로 들인다(doll.gd)
const SLIM_ARM := 0.027


## core = 몸통 · 목 · 엉덩이 뼈를 따르는 무게(팔은 뼈 자리를 옮기므로 건드리지 않는다)
static func _slim(p: Vector3, core: float) -> Vector3:
	if core <= 0.0:
		return p
	var kx: float = SLIM[0][1]
	var kz: float = SLIM[0][2]
	for i in SLIM.size() - 1:
		var a: Array = SLIM[i]
		var b: Array = SLIM[i + 1]
		if p.y >= float(a[0]):
			var t := clampf((p.y - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0)
			kx = lerpf(a[1], b[1], t)
			kz = lerpf(a[2], b[2], t)
	return Vector3(p.x * (1.0 + (kx - 1.0) * core), p.y, -0.03 + (p.z + 0.03) * (1.0 + (kz - 1.0) * core))


## 긴 치마: 종아리까지 오는 겉자락과 발등을 덮는 속치마, 넓은 허리띠
static func _add_gown(out: Dictionary, look: Dictionary, kk := 1.0) -> void:
	var cloth: Color = look["cloth"]
	var trim: Color = look["trim"]
	var inner: Color = look["inner"]
	var sash: Color = look["sash"]
	# 남자의 몸에는 조금 크게(kk): 고리의 두 반지름만 키운다
	var fit := func(rings: Array) -> Array:
		return rings.map(func(r): return [r[0], float(r[1]) * kk, float(r[2]) * kk, r[3]] + (r as Array).slice(4))
	var leg := func(y: float, a: float) -> Array:
		var k := clampf((0.97 - y) / 0.85, 0.0, 1.0)
		var f := pow(k, 1.15)
		# 뒤쪽 자락은 무릎 바로 밑에서부터 종아리에 밀리고, 앞쪽은 무릎에 걸려 늘어진다
		var rear := 0.5 - cos(a) * 0.5
		var low := clampf((0.58 - y) / lerpf(0.44, 0.17, rear), 0.0, 1.0) * lerpf(0.55, 1.0, rear)
		var s := clampf(0.5 + sin(a) * 0.9, 0.0, 1.0)
		var bw := [["DEF-hips", 1.0 - f]]
		if f > 0.0:
			for q in [["L", s], ["R", 1.0 - s]]:
				if float(q[1]) > 0.001:
					bw.append(["DEF-thigh." + q[0], f * q[1] * (1.0 - low)])
					if low > 0.0:
						bw.append(["DEF-shin." + q[0], f * q[1] * low])
		# 뼈는 넷까지: 가장 가벼운 것을 버리고 다시 1로 맞춘다
		if bw.size() > 4:
			bw.sort_custom(func(x, z): return float(x[1]) > float(z[1]))
			bw = bw.slice(0, 4)
			var sum := 0.0
			for q in bw:
				sum += float(q[1])
			for q in bw:
				q[1] = float(q[1]) / sum
		return bw
	var ys := [0.70, 0.52, 0.34, 0.20, 0.20, 0.15]
	_tube(out, fit.call([[0.70, 0.190, 0.165, -0.012], [0.52, 0.215, 0.196, -0.004], [0.34, 0.243, 0.228, 0.004], [0.20, 0.268, 0.256, 0.010],
		[0.20, 0.268, 0.256, 0.010, inner.darkened(0.22)], [0.15, 0.274, 0.262, 0.012, inner.darkened(0.22)]]), 24, inner, 0.0, P_PLAIN,
		func(r, a): return leg.call(ys[r], a), true)
	var yo := [1.06, 0.98, 0.88, 0.72, 0.56, 0.43, 0.43, 0.385]
	_tube(out, fit.call([[1.06, 0.136, 0.116, -0.028], [0.98, 0.158, 0.132, -0.025], [0.88, 0.181, 0.152, -0.020], [0.72, 0.209, 0.184, -0.010],
		[0.56, 0.235, 0.214, -0.002], [0.43, 0.256, 0.238, 0.004], [0.43, 0.256, 0.238, 0.004, trim], [0.385, 0.262, 0.245, 0.006, trim]]), 24, cloth, look["tint"], P_PLAIN,
		func(r, a): return leg.call(yo[r], a), true)
	# 허리띠: 넓게 감고 가는 끈을 한 번 더
	var hip := func(_r, _a): return [["DEF-spine.001", 0.6], ["DEF-hips", 0.4]]
	_tube(out, fit.call([[1.165, 0.134, 0.138, -0.014], [1.11, 0.132, 0.137, -0.015], [1.045, 0.143, 0.146, -0.016]]), 24, sash, 0.0, P_PLAIN, hip, false)
	_tube(out, fit.call([[1.118, 0.137, 0.142, -0.015], [1.098, 0.137, 0.142, -0.015]]), 24, trim.lightened(0.1), 0.0, P_PLAIN, hip, false)
	# 등 뒤의 매듭
	_box(out, Vector3(0, 1.105, -0.152), Vector3(0.10, 0.075, 0.045), Basis(), sash.darkened(0.1), 0.0, P_PLAIN, [["DEF-spine.001", 1.0]])


## 팔꿈치부터 벌어지는 넓은 소매. 처지는 쪽은 -Z: 팔을 앞으로 들면 아래로 늘어진다
static func _add_sleeves(out: Dictionary, look: Dictionary, kk := 1.0) -> void:
	var cloth: Color = look["cloth"]
	var trim: Color = look["trim"]
	var seg := 14
	# [어깨에서 나간 자리 x, 세로 반지름, 앞뒤 반지름, 처짐]
	var rings := [[0.36, 0.047, 0.050, 0.0], [0.45, 0.056, 0.062, 0.008], [0.54, 0.070, 0.092, 0.030], [0.625, 0.086, 0.132, 0.066], [0.665, 0.093, 0.150, 0.082],
		[0.665, 0.093, 0.150, 0.082, trim], [0.690, 0.096, 0.158, 0.090, trim]]
	for side in [1.0, -1.0]:
		var sd := "L" if side > 0.0 else "R"
		var start: int = (out["v"] as Array).size()
		for r in rings.size():
			var q: Array = rings[r]
			var c: Color = q[4] if q.size() > 4 else cloth
			var bend := clampf((float(q[0]) - 0.40) / 0.10, 0.0, 1.0)
			for s in seg + 1:
				var a := TAU * float(s) / float(seg)
				var nn := Vector3(0.0, cos(a), sin(a))
				_vert(out, Vector3(side * float(q[0]), 1.441 + cos(a) * float(q[1]) * kk, -0.067 - float(q[3]) + sin(a) * float(q[2]) * kk), nn, c,
					look["tint"] if q.size() <= 4 else 0.0, P_PLAIN, [["DEF-forearm." + sd, bend], ["DEF-upper_arm." + sd, 1.0 - bend]])
		var row := seg + 1
		for r in rings.size() - 1:
			for s in seg:
				var a0 := start + r * row + s
				var b0 := a0 + row
				if side > 0.0:
					out["i"].append_array([a0, b0, a0 + 1, a0 + 1, b0, b0 + 1])
				else:
					out["i"].append_array([a0, a0 + 1, b0, a0 + 1, b0 + 1, b0])


## 가르마를 타서 목덜미에서 묶어 한쪽 어깨 뒤로 내린 머리, 옥 귀걸이
static func _add_lady_head(out: Dictionary, look: Dictionary) -> void:
	var hw := [["DEF-head", 1.0]]
	var hair: Color = look["hair"]
	# 뒤통수의 부피와 낮은 쪽
	_sphere(out, Vector3(0.0, 1.725, -0.052), 0.082, hair, 0.0, hw)
	_sphere(out, Vector3(0.012, 1.640, -0.094), 0.046, hair, 0.0, hw)
	# 묶은 끈
	_tube(out, [[1.612, 0.030, 0.028, -0.108], [1.590, 0.030, 0.028, -0.110]], 10, look["ribbon"], 0.0, P_PLAIN, func(_r, _a): return hw, false, 0.018)
	# 늘어진 머리: 위는 머리를, 아래는 등을 따른다
	var ys := [[1.625, 0.030, 0.026, -0.104, 0.014], [1.56, 0.036, 0.030, -0.120, 0.024], [1.46, 0.043, 0.032, -0.138, 0.038], [1.34, 0.040, 0.029, -0.146, 0.048], [1.22, 0.030, 0.022, -0.146, 0.054], [1.12, 0.010, 0.009, -0.142, 0.056]]
	var start: int = (out["v"] as Array).size()
	var seg := 10
	for r in ys.size():
		var q: Array = ys[r]
		var k := clampf(float(r) / 3.0, 0.0, 1.0)
		for s in seg + 1:
			var a := TAU * float(s) / float(seg)
			_vert(out, Vector3(float(q[4]) + sin(a) * float(q[1]), q[0], float(q[3]) + cos(a) * float(q[2])), Vector3(sin(a), 0.1, cos(a)), hair, 0.0, P_PLAIN,
				[["DEF-head", 1.0 - k], ["DEF-spine.003", k]])
	for r in ys.size() - 1:
		for s in seg:
			var a0 := start + r * (seg + 1) + s
			var b0 := a0 + seg + 1
			out["i"].append_array([a0, a0 + 1, b0, a0 + 1, b0 + 1, b0])
	# 귀 앞으로 흘러내린 머리와 옥 귀걸이, 뒤에 꽂은 비녀
	for sx in [-1.0, 1.0]:
		if look.get("face3d", false):
			# 초상 얼굴: 흘러내린 머리는 얼굴 그림에 있으니 귀를 내놓는다
			Wardrobe._ear(new(), out, sx, look["skin"], 0.84)
			_sphere(out, Vector3(sx * 0.0945, 1.632, 0.003), 0.0075, look["jade"], 0.0, hw)
			continue
		_box(out, Vector3(sx * 0.076, 1.672, 0.018), Vector3(0.010, 0.115, 0.028), Basis(Vector3.FORWARD, sx * 0.05), hair, 0.0, P_PLAIN, hw)
		_sphere(out, Vector3(sx * 0.080, 1.612, -0.004), 0.0105, look["jade"], 0.0, hw)
	_box(out, Vector3(-0.010, 1.665, -0.128), Vector3(0.200, 0.009, 0.009), Basis(Vector3.FORWARD, -0.30), look["jade"], 0.0, P_PLAIN, hw)
	_sphere(out, Vector3(-0.108, 1.696, -0.128), 0.013, look["jade"], 0.0, hw)


static func _add_armor_skirt(out: Dictionary, look: Dictionary) -> void:
	var seg: int = look.get("seg", 20)
	var two: bool = look.get("two_sided", true)
	var rings := [
		[1.01, 0.178, 0.142, -0.025],
		[0.93, 0.192, 0.158, -0.02],
		[0.84, 0.212, 0.176, -0.012],
		[0.78, 0.226, 0.190, -0.006],
	]
	var armor: Color = look["armor"]
	_tube(out, rings, seg, armor, 0.0, P_LAMELLAR, func(r, a): return _skirt_weights(r, a, 4, 0.35), two)


## 어깨 갑옷(披膊): 위팔 윗면을 덮는 반원통 껍질
static func _add_pauldrons(out: Dictionary, look: Dictionary) -> void:
	var armor: Color = look["armor"]
	for side in [1.0, -1.0]:
		var bn := "DEF-upper_arm.L" if side > 0.0 else "DEF-upper_arm.R"
		var sh := "DEF-shoulder.L" if side > 0.0 else "DEF-shoulder.R"
		var start: int = (out["v"] as Array).size()
		var cols := 5
		var arcs := 7
		for c in cols:
			var x: float = side * lerpf(0.16, 0.33, float(c) / float(cols - 1))
			var rad := lerpf(0.082, 0.07, float(c) / float(cols - 1))
			for s in arcs:
				# 위(+Y)를 가운데로 앞뒤 120°씩
				var a := lerpf(-2.1, 2.1, float(s) / float(arcs - 1))
				var p := Vector3(x, 1.441 + cos(a) * rad, -0.067 + sin(a) * rad)
				var n := Vector3(0, cos(a), sin(a))
				var w_sh := 0.35 * (1.0 - float(c) / float(cols - 1))
				_vert(out, p, n, armor, 0.0, P_LAMELLAR, [[bn, 1.0 - w_sh], [sh, w_sh]])
		for c in cols - 1:
			for s in arcs - 1:
				var a0 := start + c * arcs + s
				var b0 := a0 + arcs
				if side > 0.0:
					out["i"].append_array([a0, b0, a0 + 1, a0 + 1, b0, b0 + 1])
				else:
					out["i"].append_array([a0, a0 + 1, b0, a0 + 1, b0 + 1, b0])


static func _add_belt(out: Dictionary, look: Dictionary) -> void:
	var y0 := 1.02 if look["armored"] else 0.985
	var rings := [[y0 + 0.022, 0.186, 0.150, -0.026], [y0 - 0.022, 0.188, 0.152, -0.026]]
	var buckle := 0.135
	if look.has("wear"):
		rings = [[y0 + 0.024, 0.196, 0.180, -0.012], [y0 - 0.024, 0.200, 0.184, -0.012]]
		buckle = 0.170
	var col: Color = (look["trim"] as Color).darkened(0.35)
	_tube(out, rings, look.get("seg", 20), col, 0.0, P_PLAIN, func(_r, _a): return [["DEF-hips", 1.0]], false)
	# 띠고리(청동)
	_box(out, Vector3(0, y0, buckle), Vector3(0.05, 0.035, 0.02), Basis(), BRONZE, 0.0, P_METAL, [["DEF-hips", 1.0]])


## 머리: 상투, 두건·관·깃
static func _add_head(out: Dictionary, look: Dictionary) -> void:
	var hw := [["DEF-head", 1.0]]
	var hair: Color = look["hair"]
	var kind: String = look["head"]
	# 상투: 머리 위 오른쪽 조금 뒤(병마용처럼)
	if kind != "cap" and kind != "crest":
		_sphere(out, Vector3(-0.035, 1.835, -0.035), 0.05, hair if kind != "scarf" else (look["cloth"] as Color), look["tint"] if kind == "scarf" else 0.0, hw)
	if look.has("band"):
		var bc: Color = look["band"]
		_tube(out, [[1.758, 0.092, 0.112, -0.012], [1.728, 0.094, 0.114, -0.012]], 18, bc, 0.0, P_PLAIN, func(_r, _a): return hw, true)
		# 상투를 묶은 끈과 비녀, 뒤로 늘어진 띠 끝
		_box(out, Vector3(-0.035, 1.80, -0.035), Vector3(0.082, 0.026, 0.082), Basis(), bc, 0.0, P_PLAIN, hw)
		_box(out, Vector3(-0.035, 1.835, -0.035), Vector3(0.19, 0.012, 0.012), Basis(Vector3.UP, 0.35), Color(0.86, 0.84, 0.78), 0.0, P_PLAIN, hw)
		for sx in [-1.0, 1.0]:
			_box(out, Vector3(sx * 0.03, 1.655, -0.135), Vector3(0.03, 0.19, 0.006), Basis(Vector3.FORWARD, sx * 0.12) * Basis(Vector3.RIGHT, 0.12), bc, 0.0, P_PLAIN, hw)
	if look.get("beard", 0) > 0:
		_sphere(out, Vector3(0, 1.578, 0.070), 0.032, hair, 0.0, hw)
		_sphere(out, Vector3(0, 1.552, 0.072), 0.026, hair, 0.0, hw)
		_sphere(out, Vector3(0, 1.528, 0.070), 0.018, hair, 0.0, hw)
	if kind == "cap" or kind == "crest":
		# 관: 정수리에 얹은 검은 판(앞이 낮고 뒤가 높게)
		_sphere(out, Vector3(0, 1.80, -0.02), 0.045, hair, 0.0, hw)
		_box(out, Vector3(0, 1.865, -0.015), Vector3(0.06, 0.05, 0.16), Basis(Vector3.RIGHT, -0.35), Color(0.06, 0.06, 0.06), 0.0, P_PLAIN, hw)
		# 갓끈
		_box(out, Vector3(0.075, 1.70, 0.02), Vector3(0.008, 0.13, 0.008), Basis(Vector3.FORWARD, 0.15), Color(0.06, 0.06, 0.06), 0.0, P_PLAIN, hw)
		_box(out, Vector3(-0.075, 1.70, 0.02), Vector3(0.008, 0.13, 0.008), Basis(Vector3.FORWARD, -0.15), Color(0.06, 0.06, 0.06), 0.0, P_PLAIN, hw)
	if kind == "crest":
		# 갈관: 뒤로 휘는 꿩 깃 두 개(밑은 검고 끝은 밝게)
		for sx in [-1.0, 1.0]:
			var p := Vector3(sx * 0.042, 1.875, -0.06)
			var ang := -0.12
			for k in 5:
				var ln := 0.11
				var b := Basis(Vector3.FORWARD, sx * 0.1) * Basis(Vector3.RIGHT, ang)
				var dir := b * Vector3.UP
				var t := float(k) / 4.0
				var col := Color(0.09, 0.07, 0.05).lerp(Color(0.78, 0.66, 0.42), t * t)
				_box(out, p + dir * ln * 0.5, Vector3(0.03 - k * 0.004, ln, 0.012), b, col, 0.0, P_PLAIN, hw)
				p += dir * ln * 0.96
				ang -= 0.2 + k * 0.06


static func _sphere(out: Dictionary, c: Vector3, r: float, col: Color, tint: float, bw: Array) -> void:
	var start: int = (out["v"] as Array).size()
	var rows := 5
	var seg := 8
	for i in rows + 1:
		var th := PI * float(i) / float(rows)
		for s in seg + 1:
			var ph := TAU * float(s) / float(seg)
			var n := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			_vert(out, c + n * r, n, col, tint, P_PLAIN, bw)
	for i in rows:
		for s in seg:
			var a0 := start + i * (seg + 1) + s
			var b0 := a0 + seg + 1
			out["i"].append_array([a0, b0, a0 + 1, a0 + 1, b0, b0 + 1])


## 돌린 상자(면마다 법선 따로)
static func _box(out: Dictionary, c: Vector3, s: Vector3, b: Basis, col: Color, tint: float, pat: float, bw: Array) -> void:
	var h := s * 0.5
	var faces := [
		[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)],
	]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var ctr := n * h
		var uu := u * h
		var vv := v * h
		var quad := [ctr - uu - vv, ctr + uu - vv, ctr + uu + vv, ctr - uu + vv]
		var base: int = (out["v"] as Array).size()
		for q in quad:
			_vert(out, c + b * (q as Vector3), b * n, col, tint, pat, bw)
		# 바깥을 보게 감기
		var tri_n := ((quad[1] as Vector3) - (quad[0] as Vector3)).cross((quad[2] as Vector3) - (quad[0] as Vector3))
		if tri_n.dot(n) > 0.0:
			out["i"].append_array([base, base + 2, base + 1, base, base + 3, base + 2])
		else:
			out["i"].append_array([base, base + 1, base + 2, base, base + 2, base + 3])


## 영웅·장수용 메시(Godot 스킨)
static func body_mesh(look: Dictionary) -> ArrayMesh:
	var l := _look_defaults(look)
	var o := _body_parts(l, -1, -1)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(o["v"])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(o["n"])
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray(o["c"])
	var custom := PackedFloat32Array()
	custom.resize(o["v"].size() * 4)
	for k in o["v"].size():
		var p: Vector3 = o["v"][k]
		custom[k * 4] = p.x
		custom[k * 4 + 1] = p.y
		custom[k * 4 + 2] = p.z
		custom[k * 4 + 3] = o["p"][k]
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	arrays[Mesh.ARRAY_BONES] = PackedInt32Array(o["b"])
	arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(o["w"])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(o["i"])
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return am


static func skin() -> Skin:
	return data()["skin"]


# ------------------------------------------------------------------ 병사 무리(GPU 스킨)
## 병사 종류: 0 극병(찰갑·극), 1 검방패병(갑옷 없이 옷·방패), 2 장수(갈관·망토·긴 칼, 더 큼), 3 쇠뇌병(옷·쇠뇌), 4 기병(말 탄 극병)
## 동작표(종류마다): 게임 동작 번호 0 서기 · 1 걷기 · 2 공격 · 3 맞음 · 4 쓰러짐 · 5 달아남 · 6 날아감
## 한 칸 = [동작 이름("A+B"는 이어 붙임), 방식(0 스스로 되풀이 · 1 시간값으로 되풀이 · 2 한 번), 끝(동작 비율), 타격(동작 비율), 타격(게임 비율)]
## 공격은 게임에서 무기가 닿는 때(0.62)에 동작에서 무기가 가장 빠른 때가 오게 늘이고 줄인다. 쓰러짐은 바닥에 눕는 데(0.56)까지만.
## 극병·검방패병은 선 자세에서 시작하고 끝나는 동작끼리 묶어 바뀔 때 튀지 않게 했다. 장수는 낮게 웅크린 칼 자세.
const _SLASH := "Sword_Regular_A+Sword_Regular_A_Rec"
const CROWD_CLIPS := [
	[["Idle", 0, 1.0, 0.0, 0.0], ["Jog_Fwd", 1, 1.0, 0.0, 0.0], [_SLASH, 2, 1.0, 0.18, 0.62], ["Hit_Chest", 2, 1.0, 0.0, 0.0],
		["Death01", 2, 0.56, 0.0, 0.0], ["Jog_Fwd", 1, 1.0, 0.0, 0.0], ["Hit_Knockback", 2, 1.0, 0.0, 0.0]],
	[["Idle_Shield", 0, 1.0, 0.0, 0.0], ["Jog_Fwd", 1, 1.0, 0.0, 0.0], [_SLASH, 2, 1.0, 0.18, 0.62], ["Hit_Chest", 2, 1.0, 0.0, 0.0],
		["Death01", 2, 0.56, 0.0, 0.0], ["Jog_Fwd", 1, 1.0, 0.0, 0.0], ["Hit_Knockback", 2, 1.0, 0.0, 0.0]],
	[["Sword_Idle", 0, 1.0, 0.0, 0.0], ["Jog_Fwd", 1, 1.0, 0.0, 0.0], ["Sword_Attack", 2, 0.85, 0.26, 0.62], ["Hit_Chest", 2, 1.0, 0.0, 0.0],
		["Death01", 2, 0.56, 0.0, 0.0], ["Jog_Fwd", 1, 1.0, 0.0, 0.0], ["Hit_Knockback", 2, 1.0, 0.0, 0.0]],
	[["Pistol_Idle", 0, 1.0, 0.0, 0.0], ["Jog_Fwd", 1, 1.0, 0.0, 0.0], ["Pistol_Shoot", 2, 1.0, 0.12, 0.62], ["Hit_Chest", 2, 1.0, 0.0, 0.0],
		["Death01", 2, 0.56, 0.0, 0.0], ["Jog_Fwd", 1, 1.0, 0.0, 0.0], ["Hit_Knockback", 2, 1.0, 0.0, 0.0], ["Pistol_Reload", 2, 1.0, 0.0, 0.0]],
]
static var _crowd: Dictionary = {}


## 병사 동작을 한 번만 굽는다(세 종류가 그림 한 장을 같이 씀)
static func crowd_anim() -> Dictionary:
	if _crowd.is_empty():
		var names := []
		for table in CROWD_CLIPS:
			for c in table:
				if not names.has(c[0]):
					names.append(c[0])
		_crowd = bake(names, 30.0, ["Sword_Idle"])
	return _crowd


## 걷기·달아나기 동작이 1초에 몇 바퀴 돌아야 발이 덜 미끄러지는가(너무 느려 보이지 않게 원래 빠르기의 60%는 지킴)
static func crowd_cycle_rate(speed: float) -> float:
	var b := crowd_anim()
	var v: Vector4 = b["clips"]["Jog_Fwd"]
	var st: float = b["stride"]["Jog_Fwd"]
	return maxf(speed / maxf(st, 0.1), 0.6 / maxf(v.z, 0.1))


static func crowd_material(kind: int) -> ShaderMaterial:
	if kind == K_CAV:
		return _rider_material()
	var b := crowd_anim()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://src/render/soldier.gdshader")
	mat.set_shader_parameter("anim_tex", b["tex"])
	var clip := PackedVector4Array()
	var clip2 := PackedVector4Array()
	for c in CROWD_CLIPS[kind]:
		var v: Vector4 = b["clips"][c[0]]
		clip.append(Vector4(v.x, v.y, v.z, float(c[1])))
		clip2.append(Vector4(float(c[2]), float(c[3]), float(c[4]), 0.0))
	while clip.size() < 8:
		clip.append(Vector4(0, 1, 1, 0))
		clip2.append(Vector4(1, 0, 0, 0))
	mat.set_shader_parameter("clip", clip)
	mat.set_shader_parameter("clip2", clip2)
	mat.set_shader_parameter("plate_scale", 1.5 if kind != 2 else 1.2)
	mat.set_shader_parameter("head_style", 0.0 if kind == 2 else 1.0)
	return mat


## 오른손 주먹 가운데(쉬는 T자 자세에서): 손뼈에서 손가락 쪽으로 7.5cm, 손바닥 쪽으로 2cm
const GRIP_R := Vector3(-0.814, 1.419, -0.065)

static func crowd_look(kind: int, far: bool = false) -> Dictionary:
	var l := {"cloth": Color(0.6, 0.6, 0.6), "armor": Color(0.12, 0.11, 0.10), "trim": Color(0.16, 0.13, 0.11),
		"tint": 1.0, "armored": true, "head": "scarf", "robe": 1.0, "seg": 8 if far else 14, "two_sided": false, "head_frag": true, "crisp": true}
	if kind == 1:
		l["armored"] = false
		l["robe"] = 0.85
	elif kind == 2:
		l["head"] = "crest"
		l["trim"] = Color(0.62, 0.48, 0.22)
	elif kind == K_BOW:
		l["armored"] = false
		l["robe"] = 0.7
		l["trim"] = Color(0.34, 0.27, 0.18)
	elif kind == K_CAV:
		l["robe"] = 0.0
	return _look_defaults(l)


## far = 멀리 있는 병사용(다각형을 더 줄임). 가까운 병사는 얼굴·손이 보일 만큼 남긴다.
static func crowd_mesh(kind: int, far: bool = false) -> ArrayMesh:
	var l := crowd_look(kind, far)
	var o := _body_parts(l, 2 if far else 1, 4 if far else 2)
	var w0: int = (o["v"] as Array).size()
	_add_weapon(o, kind)
	var w1: int = (o["v"] as Array).size()
	if kind == 2:
		_add_back_cape(o)
	elif kind == K_CAV:
		_add_horse(o, far)
	# 움직이는 몸이라 그림자·가림 계산용 상자를 넉넉히
	return _skinned(o, w0, w1, AABB(Vector3(-2.5, -0.5, -2.5), Vector3(5.0, 3.5, 5.0)) if kind != K_CAV else AABB(Vector3(-3.0, -0.5, -3.0), Vector3(6.0, 4.5, 6.0)))


## 사람이 타지 않은 말(crowd_material(K_CAV)로 그린다. 털빛은 난수 칸이 정한다: 0.45~0.7이면 검은 말)
static func horse_mesh() -> ArrayMesh:
	var o := {"v": [], "n": [], "c": [], "p": [], "b": [], "w": [], "i": []}
	_add_horse(o, false)
	return _skinned(o, 0, 0, AABB(Vector3(-3.0, -0.5, -3.0), Vector3(6.0, 4.5, 6.0)))


## 뼈 번호와 무게를 CUSTOM 칸에 담은 메시(soldier.gdshader가 움직인다). w0~w1 = 무기
static func _skinned(o: Dictionary, w0: int, w1: int, box: AABB) -> ArrayMesh:
	var nv: int = (o["v"] as Array).size()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(o["v"])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(o["n"])
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray(o["c"])
	var uv := PackedVector2Array()
	uv.resize(nv)
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	c0.resize(nv * 4)
	c1.resize(nv * 4)
	for k in nv:
		uv[k] = Vector2(o["p"][k], 1.0 if k >= w0 and k < w1 else 0.0)  # y = 무기(달아날 때 버림)
		for q in 4:
			c0[k * 4 + q] = float(o["b"][k * 4 + q])
			c1[k * 4 + q] = float(o["w"][k * 4 + q])
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_CUSTOM0] = c0
	arrays[Mesh.ARRAY_CUSTOM1] = c1
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(o["i"])
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	am.custom_aabb = box
	return am


## 무기는 쉬는 자세의 주먹 자리에 놓고 손뼈에 단단히 묶는다(칼날은 엄지 쪽 = 앞 +Z)
static func _add_weapon(o: Dictionary, kind: int) -> void:
	var hand := [["DEF-hand.R", 1.0]]
	var g := GRIP_R
	if kind == K_BOW:
		# 쇠뇌: 팔을 따라 뻗은 몸통(-X), 가로로 누운 활(±Y), 청동 방아틀, 시위
		var stock := g + Vector3(-0.16, 0.0, 0.05)
		_box(o, stock, Vector3(0.74, 0.045, 0.05), Basis(), WOOD.darkened(0.15), 0.0, P_PLAIN, hand)
		_box(o, g + Vector3(0.06, 0, 0.045), Vector3(0.09, 0.055, 0.07), Basis(), BRONZE, 0.0, P_METAL, hand)
		for sy in [1.0, -1.0]:
			_box(o, g + Vector3(-0.47, sy * 0.17, 0.06), Vector3(0.035, 0.36, 0.05), Basis(Vector3(0, 0, 1), sy * -0.28), Color(0.2, 0.13, 0.09), 0.0, P_PLAIN, hand)
			_box(o, g + Vector3(-0.27, sy * 0.165, 0.065), Vector3(0.012, 0.37, 0.012), Basis(Vector3(0, 0, 1), sy * 0.52), Color(0.75, 0.7, 0.6), 0.0, P_PLAIN, hand)
		_box(o, g + Vector3(-0.3, 0, 0.085), Vector3(0.5, 0.014, 0.014), Basis(), Color(0.6, 0.55, 0.45), 0.0, P_PLAIN, hand)
		# 등에 멘 살통
		var bk := [["DEF-spine.003", 1.0]]
		_box(o, Vector3(0.08, 1.3, -0.23), Vector3(0.12, 0.42, 0.1), Basis(Vector3(0, 0, 1), -0.35), Color(0.32, 0.2, 0.12), 0.0, P_PLAIN, bk)
		_box(o, Vector3(0.16, 1.52, -0.23), Vector3(0.09, 0.1, 0.07), Basis(Vector3(0, 0, 1), -0.35), Color(0.82, 0.78, 0.7), 0.0, P_PLAIN, bk)
	elif kind == 0 or kind == K_CAV:
		_box(o, g + Vector3(0, 0, 0.42), Vector3(0.035, 0.035, 2.6), Basis(), WOOD, 0.0, P_PLAIN, hand)
		_box(o, g + Vector3(0, 0, 1.86), Vector3(0.02, 0.06, 0.3), Basis(), STEEL, 0.0, P_METAL, hand)
		_box(o, g + Vector3(0, 0.1, 1.68), Vector3(0.016, 0.22, 0.05), Basis(), STEEL, 0.0, P_METAL, hand)
		_box(o, g + Vector3(0, 0, 1.56), Vector3(0.06, 0.06, 0.1), Basis(), Color(0.55, 0.1, 0.08), 0.0, P_PLAIN, hand)
	else:
		var blade := 0.82 if kind == 1 else 1.0
		_box(o, g + Vector3(0, 0, -0.02), Vector3(0.032, 0.032, 0.17), Basis(), WOOD, 0.0, P_PLAIN, hand)
		_box(o, g + Vector3(0, 0, 0.08), Vector3(0.1, 0.03, 0.035), Basis(), BRONZE, 0.0, P_METAL, hand)
		_box(o, g + Vector3(0, 0, 0.1 + blade * 0.5), Vector3(0.02, 0.05, blade), Basis(), STEEL, 0.0, P_METAL, hand)
	if kind == 1:
		# 방패: 왼팔뚝 바깥(쉬는 자세에서 손등 쪽 +Y)에 묶음. 세로(긴 쪽)는 쉬는 자세의 앞(+Z) 방향
		var fa := [["DEF-forearm.L", 1.0]]
		var c := Vector3(0.6, 1.5, -0.07)
		_box(o, c, Vector3(0.44, 0.03, 0.78), Basis(), Color(0.34, 0.22, 0.13), 0.0, P_PLAIN, fa)  # 나무 틀(뒷면도 나무빛)
		_box(o, c + Vector3(0, 0.02, 0), Vector3(0.36, 0.012, 0.66), Basis(), Color(0.45, 0.12, 0.08), 1.0, P_PLAIN, fa)
		_box(o, c + Vector3(0, 0.035, 0), Vector3(0.1, 0.03, 0.1), Basis(), BRONZE, 0.0, P_METAL, fa)


## 장수 망토: 등 뒤 판 하나(위는 가슴뼈, 아래로 갈수록 엉덩이를 따름)
static func _add_back_cape(o: Dictionary) -> void:
	var start: int = (o["v"] as Array).size()
	var cols := 4
	var rows := 5
	for r in rows:
		var t := float(r) / float(rows - 1)
		var y := lerpf(1.46, 0.6, t)
		var bw := [["DEF-spine.003", 1.0 - t], ["DEF-hips", t]]
		for c in cols:
			var u := float(c) / float(cols - 1)
			var x := lerpf(-0.2, 0.2, u) * (1.0 + t * 0.4)
			var z := -0.17 - t * 0.12
			_vert(o, Vector3(x, y, z), Vector3(0, 0, -1), Color(0.6, 0.6, 0.6), 1.0, P_PLAIN, bw)
	for r in rows - 1:
		for c in cols - 1:
			var a0 := start + r * cols + c
			var b0 := a0 + cols
			o["i"].append_array([a0, b0, a0 + 1, a0 + 1, b0, b0 + 1])


## 동작 굽기: 이름 목록 → 뼈 행렬 그림(가로 = 묶음 뼈 수×3, 세로 = 장면)과 동작표.
## "A+B"는 A 다음에 B를 이어 한 동작으로 굽는다. 뿌리 뼈(제자리 이동)는 쉬는 자세로 둔다.
## 돌려줌: {"tex": ImageTexture, "clips": {이름: Vector4(첫 줄, 장면 수, 길이 초, 되풀이 1/0)}, "stride": {이름: 한 바퀴에 나아가는 거리}, "rows"}
static func bake(clip_names: Array, fps: float = 30.0, force_loop: Array = []) -> Dictionary:
	var d := data()
	var names: PackedStringArray = d["names"]
	var anims: Dictionary = d["anims"]
	var skin_: Skin = d["skin"]
	var bind_bone: PackedInt32Array = d["bind_bone"]
	var nb := skin_.get_bind_count()
	var toe_l := names.find("DEF-toe.L")
	var all := PackedFloat32Array()
	var nrows := 0
	var clips := {}
	var stride := {}
	for cn in clip_names:
		var parts := String(cn).split("+")
		var ok := true
		for pn in parts:
			if not anims.has(pn):
				push_warning("동작 없음: " + pn)
				ok = false
		if not ok:
			continue
		var a0: Animation = anims[parts[0]]["anim"]
		var loop := parts.size() == 1 and (a0.loop_mode != Animation.LOOP_NONE or force_loop.has(cn))
		var first := nrows
		var total := 0.0
		var foot := PackedVector3Array()
		for pi in parts.size():
			var a: Dictionary = anims[parts[pi]]
			var anim: Animation = a["anim"]
			var tracks := _bone_tracks(a)
			var length := anim.length
			var n := maxi(2, int(round(length * fps)))
			var count := n + 1 if (not loop and pi == parts.size() - 1) else n
			for k in count:
				var glob := _pose_globals(anim, tracks, length * float(k) / float(n))
				foot.append(glob[toe_l].origin)
				for b in nb:
					var m: Transform3D = glob[bind_bone[b]] * skin_.get_bind_pose(b)
					all.append_array([m.basis.x.x, m.basis.y.x, m.basis.z.x, m.origin.x,
						m.basis.x.y, m.basis.y.y, m.basis.z.y, m.origin.y,
						m.basis.x.z, m.basis.y.z, m.basis.z.z, m.origin.z])
				nrows += 1
			total += length
		var nf := nrows - first
		clips[cn] = Vector4(first, nf, total, 1.0 if loop else 0.0)
		if loop:
			# 발끝이 땅에 닿아 있는 동안 뒤로 미끄러지는 빠르기 = 걷는 빠르기(가운데값으로 튀는 값 무시)
			var ymin := INF
			for f in foot:
				ymin = minf(ymin, f.y)
			var sp: Array[float] = []
			for k in nf:
				var f0: Vector3 = foot[k]
				var f1: Vector3 = foot[(k + 1) % nf]
				if f0.y < ymin + 0.05 and f1.y < ymin + 0.05:
					sp.append((f0.z - f1.z) / (total / float(nf)))
			sp.sort()
			stride[cn] = (sp[sp.size() / 2] if sp.size() > 0 else 0.0) * total
	var img := Image.create_from_data(nb * 3, nrows, false, Image.FORMAT_RGBAF, all.to_byte_array())
	return {"tex": ImageTexture.create_from_image(img), "clips": clips, "stride": stride, "rows": nrows}


## 동작의 뼈별 트랙 번호: [위치, 회전, 크기] 각각 뼈 수만큼(-1 = 없음)
static func _bone_tracks(a: Dictionary) -> Array:
	var names: PackedStringArray = data()["names"]
	var anim: Animation = a["anim"]
	var prefix: String = a["prefix"]
	var amap: Dictionary = a["map"]
	var tp := PackedInt32Array()
	var tr := PackedInt32Array()
	var ts := PackedInt32Array()
	tp.resize(names.size())
	tr.resize(names.size())
	ts.resize(names.size())
	tp.fill(-1)
	tr.fill(-1)
	ts.fill(-1)
	for t in anim.get_track_count():
		var path := String(anim.track_get_path(t))
		if not path.begins_with(prefix):
			continue
		var bn := path.substr(prefix.length())
		if not amap.is_empty():
			bn = amap.get(bn, "")
		var bi := names.find(bn)
		if bi < 0:
			continue
		match anim.track_get_type(t):
			Animation.TYPE_POSITION_3D:
				tp[bi] = t
			Animation.TYPE_ROTATION_3D:
				tr[bi] = t
			Animation.TYPE_SCALE_3D:
				ts[bi] = t
	return [tp, tr, ts]


## tm초의 뼈 전역 자세(뿌리 뼈는 쉬는 자세 그대로)
static func _pose_globals(anim: Animation, tracks: Array, tm: float) -> Array[Transform3D]:
	var d := data()
	var names: PackedStringArray = d["names"]
	var parents: PackedInt32Array = d["parents"]
	var rest: Array = d["rest"]
	var root_i := names.find("root")
	var tp: PackedInt32Array = tracks[0]
	var tr: PackedInt32Array = tracks[1]
	var ts: PackedInt32Array = tracks[2]
	var glob: Array[Transform3D] = []
	glob.resize(names.size())
	for bi in names.size():
		var lt: Transform3D = rest[bi]
		var pos := lt.origin
		var rot := lt.basis.get_rotation_quaternion()
		var scl := lt.basis.get_scale()
		if bi != root_i:
			if tp[bi] >= 0:
				pos = anim.position_track_interpolate(tp[bi], tm)
			if tr[bi] >= 0:
				rot = anim.rotation_track_interpolate(tr[bi], tm)
			if ts[bi] >= 0:
				scl = anim.scale_track_interpolate(ts[bi], tm)
		var l := Transform3D(Basis(rot) * Basis.from_scale(scl), pos)
		var p := parents[bi]
		glob[bi] = l if p < 0 else glob[p] * l
	return glob


# ------------------------------------------------------------------ 기병
## 말 원본 자료(뼈·동작·메시)를 한 번만 읽는다
static var _h: Dictionary = {}


static func horse_data() -> Dictionary:
	if not _h.is_empty():
		return _h
	var root: Node = (load(HORSE_SRC) as PackedScene).instantiate()
	var mi: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
	var sk: Skeleton3D = root.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
	var arm: Node3D = sk.get_parent()
	var names := PackedStringArray()
	var parents := PackedInt32Array()
	var rest: Array[Transform3D] = []
	var grest: Array[Transform3D] = []
	for i in sk.get_bone_count():
		names.append(sk.get_bone_name(i))
		parents.append(sk.get_bone_parent(i))
		rest.append(sk.get_bone_rest(i))
		grest.append(sk.get_bone_global_rest(i))
	var skin_: Skin = mi.skin
	var bind_bone := PackedInt32Array()
	for b in skin_.get_bind_count():
		var bi := skin_.get_bind_bone(b)
		if bi < 0:
			bi = names.find(String(skin_.get_bind_name(b)))
		bind_bone.append(bi)
	var anims := {}
	for a in ap.get_animation_list():
		var an: Animation = ap.get_animation(a)
		var tr := {}
		for t in an.get_track_count():
			var bn := String(an.track_get_path(t).get_concatenated_subnames())
			var bi := names.find(bn)
			if bi < 0:
				continue
			if not tr.has(bi):
				tr[bi] = [-1, -1, -1]
			match an.track_get_type(t):
				Animation.TYPE_POSITION_3D:
					tr[bi][0] = t
				Animation.TYPE_ROTATION_3D:
					tr[bi][1] = t
				Animation.TYPE_SCALE_3D:
					tr[bi][2] = t
		anims[String(a).get_slice("|", 1)] = {"anim": an, "tracks": tr}
	var surfs := []
	for q in mi.mesh.get_surface_count():
		surfs.append(mi.mesh.surface_get_arrays(q))
	_h = {"names": names, "parents": parents, "rest": rest, "grest": grest, "skin": skin_, "bind_bone": bind_bone, "anims": anims, "surfs": surfs,
		"world": Transform3D(Basis().scaled(Vector3.ONE * HORSE_SCALE), Vector3.ZERO) * arm.transform * sk.transform}
	root.free()
	return _h


## 말의 뼈 전역 자세(뼈대 공간)
static func _horse_pose(clip: String, tm: float) -> Array[Transform3D]:
	var h := horse_data()
	var a: Dictionary = h["anims"][clip]
	var an: Animation = a["anim"]
	var glob: Array[Transform3D] = []
	var n: int = (h["names"] as PackedStringArray).size()
	glob.resize(n)
	for bi in n:
		var lt: Transform3D = h["rest"][bi]
		var pos := lt.origin
		var rot := lt.basis.get_rotation_quaternion()
		var scl := lt.basis.get_scale()
		if a["tracks"].has(bi):
			var t: Array = a["tracks"][bi]
			if t[0] >= 0:
				pos = an.position_track_interpolate(t[0], tm)
			if t[1] >= 0:
				rot = an.rotation_track_interpolate(t[1], tm)
			if t[2] >= 0:
				scl = an.scale_track_interpolate(t[2], tm)
		var l := Transform3D(Basis(rot) * Basis.from_scale(scl), pos)
		var p: int = h["parents"][bi]
		glob[bi] = l if p < 0 else glob[p] * l
	return glob


static func _rx(a: float) -> Basis:
	return Basis(Vector3.RIGHT, a)


static func _to_dir(d: Vector3) -> Basis:
	return Basis(Quaternion(Vector3.DOWN, d.normalized()))


## 탄 사람의 뼈 전역 자세. seat = 안장(엉덩이 자리), arm = [위팔, 아래팔, 손] 각도(앞으로 든 만큼 -), lean = 몸 숙이기
static func _rider_pose(seat: Transform3D, arm: Vector3, lean: float) -> Array[Transform3D]:
	var d := data()
	var names: PackedStringArray = d["names"]
	var over := {
		"DEF-hips": Basis(),
		"DEF-spine.001": _rx(lean * 0.4), "DEF-spine.002": _rx(lean * 0.8), "DEF-spine.003": _rx(lean),
		"DEF-neck": _rx(lean * 0.4), "DEF-head": _rx(lean * 0.1),
		"DEF-thigh.L": _to_dir(Vector3(0.62, -0.62, 0.62)), "DEF-shin.L": _to_dir(Vector3(0.08, -1.0, -0.32)), "DEF-foot.L": _rx(-0.12),
		"DEF-thigh.R": _to_dir(Vector3(-0.62, -0.62, 0.62)), "DEF-shin.R": _to_dir(Vector3(-0.08, -1.0, -0.32)), "DEF-foot.R": _rx(-0.12),
		"DEF-upper_arm.R": Basis(Vector3(0, 0, 1), -0.22) * _rx(arm.x) * ARM_DOWN_R, "DEF-forearm.R": _rx(arm.y) * ARM_DOWN_R, "DEF-hand.R": _rx(arm.z) * ARM_DOWN_R,
		"DEF-upper_arm.L": Basis(Vector3(0, 0, 1), 0.16) * _rx(-0.45) * ARM_DOWN_L, "DEF-forearm.L": Basis(Vector3.UP, -0.5) * _rx(-1.35) * ARM_DOWN_L, "DEF-hand.L": Basis(Vector3.UP, -0.5) * _rx(-1.35) * ARM_DOWN_L,
	}
	var glob: Array[Transform3D] = []
	glob.resize(names.size())
	var hips := names.find("DEF-hips")
	var hips0: Transform3D = d["grest"][hips]
	for bi in names.size():
		var p: int = d["parents"][bi]
		if bi == hips:
			glob[bi] = Transform3D(seat.basis * hips0.basis, seat.origin)
			continue
		glob[bi] = d["rest"][bi] if p < 0 else glob[p] * (d["rest"][bi] as Transform3D)
		if over.has(names[bi]):
			glob[bi].basis = seat.basis * (over[names[bi]] as Basis) * (d["grest"][bi] as Transform3D).basis
	return glob


const _RIDE := Vector3(0.32, -0.95, -0.22)
static var _rider: Dictionary = {}


## 기병 동작 일곱 가지를 굽는다(말 뼈 + 사람 뼈). 돌려줌은 bake와 같다.
static func rider_anim() -> Dictionary:
	if not _rider.is_empty():
		return _rider
	var d := data()
	var h := horse_data()
	var rskin: Skin = d["skin"]
	var hskin: Skin = h["skin"]
	var world: Transform3D = h["world"]
	var back := (h["names"] as PackedStringArray).find("Torso")
	var back0: Transform3D = world * (h["grest"][back] as Transform3D)
	var seat0 := Vector3(0.0, 1.5, 0.02)
	# [이름, 말 동작, 줄 수, 길이(초)]
	var plan := [["idle", "Idle", 40, 6.25], ["run", "Run", 24, 0.8333], ["attack", "Run", 24, 0.8333], ["hit", "Walk", 10, 0.35],
		["fall", "Death", 30, 1.0833], ["fly", "Death", 30, 1.0833]]
	var all := PackedFloat32Array()
	var rows := 0
	var clips := {}
	for c in plan:
		var n: int = c[2]
		clips[c[0]] = Vector4(rows, n, c[3], 1.0 if c[0] in ["idle", "run"] else 0.0)
		var loops: bool = c[0] in ["idle", "run", "attack"]
		var hl: float = ((h["anims"][c[1]] as Dictionary)["anim"] as Animation).length
		for k in n:
			var u := float(k) / float(n if loops else n - 1)
			var hg := _horse_pose(c[1], hl * u if c[0] != "hit" else hl * 0.1)
			var bm: Transform3D = world * hg[back] * back0.affine_inverse()
			var seat := Transform3D(bm.basis.orthonormalized(), bm * seat0)
			var arm := _RIDE
			var lean := 0.08
			match String(c[0]):
				"run":
					lean = 0.3 + sin(u * TAU) * 0.05
					arm = _RIDE + Vector3(sin(u * TAU) * 0.08, 0, 0)
				"attack":
					# 극을 들어 올렸다가(0~0.35) 앞아래로 내지르고(0.62) 거둔다
					var up := Vector3(-2.3, -2.75, 0.45)
					var out := Vector3(-1.05, -1.0, 0.42)
					if u < 0.35:
						arm = _RIDE.lerp(up, smoothstep(0.0, 0.35, u))
					elif u < 0.62:
						arm = up.lerp(out, smoothstep(0.35, 0.62, u))
					else:
						arm = out.lerp(_RIDE, smoothstep(0.7, 1.0, u))
					lean = 0.2 + smoothstep(0.35, 0.62, u) * 0.3 * (1.0 - smoothstep(0.7, 1.0, u))
				"hit":
					lean = -0.35 * sin(u * PI)
				"fall", "fly":
					# 사람은 앞쪽 옆으로 굴러떨어진다
					var f := smoothstep(0.05, 0.75, u)
					var side := 1.15 * f
					seat.origin += Vector3(side, 0.35 * sin(f * PI) - (seat.origin.y - 0.22) * f * f, 0.9 * f)
					seat.basis = Basis(Vector3(0, 0, 1), -1.45 * f) * Basis(Vector3.RIGHT, 0.5 * f) * Basis()
					arm = _RIDE.lerp(Vector3(-2.2, -2.4, -1.0), f)
			var rg := _rider_pose(seat, arm, lean)
			for b in rskin.get_bind_count():
				_push_mat(all, rg[(d["bind_bone"] as PackedInt32Array)[b]] * rskin.get_bind_pose(b))
			for b in hskin.get_bind_count():
				_push_mat(all, world * hg[(h["bind_bone"] as PackedInt32Array)[b]] * hskin.get_bind_pose(b))
		rows += n
	var nb := rskin.get_bind_count() + hskin.get_bind_count()
	var img := Image.create_from_data(nb * 3, rows, false, Image.FORMAT_RGBAF, all.to_byte_array())
	_rider = {"tex": ImageTexture.create_from_image(img), "clips": clips, "rows": rows}
	return _rider


static func _push_mat(all: PackedFloat32Array, m: Transform3D) -> void:
	all.append_array([m.basis.x.x, m.basis.y.x, m.basis.z.x, m.origin.x,
		m.basis.x.y, m.basis.y.y, m.basis.z.y, m.origin.y,
		m.basis.x.z, m.basis.y.z, m.basis.z.z, m.origin.z])


static func _rider_material() -> ShaderMaterial:
	var b := rider_anim()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://src/render/soldier.gdshader")
	mat.set_shader_parameter("anim_tex", b["tex"])
	# 서기 · 달리기 · 찌르기 · 맞음 · 쓰러짐 · 달아남 · 날아감(말은 돌지 않고 사람만 떨어진다)
	var order := [["idle", 0.0], ["run", 1.0], ["attack", 2.0], ["hit", 2.0], ["fall", 2.0], ["run", 1.0], ["fly", 2.0], ["idle", 0.0]]
	var clip := PackedVector4Array()
	var clip2 := PackedVector4Array()
	for e in order:
		var v: Vector4 = b["clips"][e[0]]
		clip.append(Vector4(v.x, v.y, v.z, e[1]))
		clip2.append(Vector4(1.0, 0.0, 0.0, 0.0))
	mat.set_shader_parameter("clip", clip)
	mat.set_shader_parameter("clip2", clip2)
	mat.set_shader_parameter("plate_scale", 1.5)
	mat.set_shader_parameter("head_style", 1.0)
	mat.set_shader_parameter("no_flip", 1.0)
	return mat


## 말 한 마리와 안장·천을 사람 메시 뒤에 붙인다. 뼈 번호는 사람 뼈 다음부터.
static func _add_horse(o: Dictionary, far: bool) -> void:
	var h := horse_data()
	var nr: int = (data()["skin"] as Skin).get_bind_count()
	var hskin: Skin = h["skin"]
	for si in (h["surfs"] as Array).size():
		var arr: Array = h["surfs"][si]
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var bs: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var ws: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		if far:
			idx = _lod_indices(arr, 1)
		var per := bs.size() / vs.size()  # 정점마다 뼈 4개 또는 8개
		# 모난 면이 두드러지지 않게 같은 자리의 법선을 고르게 한다
		var soft := {}
		for k in vs.size():
			var key := vs[k].snapped(Vector3.ONE * 0.0001)
			soft[key] = (soft.get(key, Vector3.ZERO) as Vector3) + ns[k]
		var remap := {}
		for k in idx:
			if not remap.has(k):
				remap[k] = (o["v"] as Array).size()
				o["v"].append(vs[k])
				o["n"].append((soft[vs[k].snapped(Vector3.ONE * 0.0001)] as Vector3).normalized())
				o["c"].append(Color(0.36, 0.22, 0.14, 0.0) if si == 0 else Color(0.09, 0.075, 0.065, 0.0))
				o["p"].append(P_COAT if si == 0 else P_PLAIN)
				# 무거운 것 넷만 남겨 다시 고르게 한다
				var bw := []
				for q in per:
					bw.append([ws[k * per + q], bs[k * per + q]])
				bw.sort_custom(func(x, y): return x[0] > y[0])
				var tot := 0.0001
				for q in 4:
					tot += float(bw[q][0])
				for q in 4:
					o["b"].append(nr + int(bw[q][1]))
					o["w"].append(float(bw[q][0]) / tot)
			o["i"].append(remap[k])
	# 안장 천: 등뼈(Torso)에 묶은 판. 말 원본 공간(뼈대)으로 되돌려 넣는다
	var tb := -1
	for b in hskin.get_bind_count():
		if (h["names"] as PackedStringArray)[(h["bind_bone"] as PackedInt32Array)[b]] == "Torso":
			tb = b
	if tb < 0:
		return
	var inv: Transform3D = (h["world"] as Transform3D).affine_inverse()
	var seg := 9
	var start: int = (o["v"] as Array).size()
	for r in 2:
		for s in seg:
			var a := lerpf(-1.75, 1.75, float(s) / float(seg - 1))
			var p := Vector3(sin(a) * 0.37, 1.13 + cos(a) * 0.39, -0.34 + r * 0.72)
			o["v"].append(inv * p)
			o["n"].append((inv.basis * Vector3(sin(a), cos(a), 0)).normalized())
			o["c"].append(Color(0.55, 0.15, 0.1, 1.0))
			o["p"].append(P_PLAIN)
			for q in 4:
				o["b"].append(nr + tb if q == 0 else 0)
				o["w"].append(1.0 if q == 0 else 0.0)
	for s in seg - 1:
		var a0 := start + s
		var b0 := a0 + seg
		o["i"].append_array([a0, a0 + 1, b0, a0 + 1, b0 + 1, b0])
