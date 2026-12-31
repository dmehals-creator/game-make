extends RefCounted
## 사람 몸: Quaternius의 Universal Animation Library 마네킹(CC0)에 옷·갑옷·머리를 입힌다.
## - body_mesh(look): 영웅·장수용. Skeleton3D와 스킨으로 움직인다(doll.gd가 관절 자세를 뼈에 옮김).
## - crowd_mesh(kind): 병사 무리용. 다각형을 줄이고 무기를 붙인 뒤, 뼈 번호·무게를 CUSTOM0·1에 넣는다.
##   움직임은 soldier.gdshader가 bake()로 구운 뼈 행렬 그림을 읽어 직접 계산한다(MultiMesh 한 번에 수백 명).
## 정점 속성: COLOR = (바탕색, a = 편 색으로 바꿀 정도), 영웅 메시 CUSTOM0 = (쉬는 자세 위치, 부위 번호)
## 옷·갑옷·머리쓰개는 garb.gd, 장수와 문사의 차림은 regalia.gd, 우희는 lady.gd, 무기는 gear.gd, 말의 마구는 steed.gd가 짓는다.
## 부위 번호(무늬): 0 민무늬, 3.6 · 3.8 입체 얼굴을 붙인 머리(여인 · 남자), 6 병사 머리, 7 말 털, 20부터는 옷감과 갑옷(garb.gd의 P_…)

const Wardrobe = preload("res://src/render/wardrobe.gd")
const Garb = preload("res://src/render/garb.gd")
const Gear = preload("res://src/render/gear.gd")
const Steed = preload("res://src/render/steed.gd")
const Regalia = preload("res://src/render/regalia.gd")
const Lady = preload("res://src/render/lady.gd")
const SRC := "res://assets/models/ual/UAL1_Standard.glb"
const SRC2 := "res://assets/models/ual/UAL2_Standard.glb"
## 말: Quaternius의 Farm Animals 묶음(CC0). 기병은 말 뼈와 사람 뼈를 그림 한 장에 이어 굽는다.
const HORSE_SRC := "res://assets/models/horse/horse.fbx"
const HORSE_SCALE := 0.31
const K_BOW := 3
const K_CAV := 4

const P_PLAIN := 0.0
const P_COAT := 7.0  # 말 털: 마리마다 빛깔이 다르다
const P_HEAD := 6.0  # 병사 머리: 얼굴·머리카락(두건) 경계를 화면에서 점마다 가른다(다각형이 적어도 또렷하게)

const SKIN := Color(0.70, 0.56, 0.42)
const HAIR := Color(0.07, 0.06, 0.06)
const SHOE := Color(0.08, 0.07, 0.07)
const WRAP := Color(0.30, 0.27, 0.23)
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
	_steed = {}
	_ink_shader = null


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
##       lady(우희: lady.gd), sash(허리띠 색), inner(속치마와 깃의 색), hem(옷단의 색)
static func _look_defaults(look: Dictionary) -> Dictionary:
	var l := {"inner": Color("#d8d1c2"), "sash": look.get("trim", Color(0.6, 0.15, 0.12)), "cloth": Color(0.55, 0.2, 0.15), "armor": Color(0.11, 0.10, 0.09), "trim": Color(0.6, 0.15, 0.12),
		"tint": 0.0, "armored": true, "head": "bun", "robe": 1.0, "skin": SKIN, "hair": HAIR}
	for k in look:
		l[k] = look[k]
	return l


## 입체 얼굴이 놓일 앞면은 뒤로 물린다(얼굴 뒤로 비치지 않게)
static func _face_back(p: Vector3) -> float:
	return 0.034 * smoothstep(0.015, 0.065, p.z) * smoothstep(1.545, 1.556, p.y) * (1.0 - smoothstep(1.742, 1.758, p.y))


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
	return solid(Lady.attire(new(), l) if l.get("lady", false) else Regalia.dress(new(), l), true)


## body.gdshader가 그리는 메시. boned = 뼈를 따라 움직이는 몸(아니면 손에 붙이는 무기)
static func solid(o: Dictionary, boned := false) -> ArrayMesh:
	var nv: int = (o["v"] as Array).size()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(o["v"])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(o["n"])
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray(o["c"])
	var face: Dictionary = o.get("uv", {})
	var uv2 := PackedVector2Array()
	uv2.resize(nv)
	var custom := PackedFloat32Array()
	custom.resize(nv * 4)
	for k in nv:
		var p: Vector3 = o["v"][k]
		custom[k * 4] = p.x
		custom[k * 4 + 1] = p.y
		custom[k * 4 + 2] = p.z
		custom[k * 4 + 3] = o["p"][k]
		uv2[k] = face.get(k, Vector2.ZERO)
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	if boned:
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
## 동작표(종류마다): 게임 동작 번호 0 서기 · 1 걷기 · 2 공격 · 3 맞음 · 4 쓰러짐 · 5 달아남 · 6 날아감 · 7 병기를 민다("@"는 folk.gd가 지은 자세)
## 한 칸 = [동작 이름("A+B"는 이어 붙임), 방식(0 스스로 되풀이 · 1 시간값으로 되풀이 · 2 한 번), 끝(동작 비율), 타격(동작 비율), 타격(게임 비율)]
## 공격은 게임에서 무기가 닿는 때(0.62)에 동작에서 무기가 가장 빠른 때가 오게 늘이고 줄인다. 쓰러짐은 바닥에 눕는 데(0.56)까지만.
## 극병·검방패병은 선 자세에서 시작하고 끝나는 동작끼리 묶어 바뀔 때 튀지 않게 했다. 장수는 낮게 웅크린 칼 자세.
const _SLASH := "Sword_Regular_A+Sword_Regular_A_Rec"
const CROWD_CLIPS := [
	[["Idle", 0, 1.0, 0.0, 0.0], ["Jog_Fwd", 1, 1.0, 0.0, 0.0], [_SLASH, 2, 1.0, 0.18, 0.62], ["Hit_Chest", 2, 1.0, 0.0, 0.0],
		["Death01", 2, 0.56, 0.0, 0.0], ["Jog_Fwd", 1, 1.0, 0.0, 0.0], ["Hit_Knockback", 2, 1.0, 0.0, 0.0], ["@shove", 1, 1.0, 0.0, 0.0]],
	[["Idle_Shield", 0, 1.0, 0.0, 0.0], ["Jog_Fwd", 1, 1.0, 0.0, 0.0], [_SLASH, 2, 1.0, 0.18, 0.62], ["Hit_Chest", 2, 1.0, 0.0, 0.0],
		["Death01", 2, 0.56, 0.0, 0.0], ["Jog_Fwd", 1, 1.0, 0.0, 0.0], ["Hit_Knockback", 2, 1.0, 0.0, 0.0], ["@shove", 1, 1.0, 0.0, 0.0]],
	[["Sword_Idle", 0, 1.0, 0.0, 0.0], ["Jog_Fwd", 1, 1.0, 0.0, 0.0], ["Sword_Attack", 2, 0.85, 0.26, 0.62], ["Hit_Chest", 2, 1.0, 0.0, 0.0],
		["Death01", 2, 0.56, 0.0, 0.0], ["Jog_Fwd", 1, 1.0, 0.0, 0.0], ["Hit_Knockback", 2, 1.0, 0.0, 0.0], ["@shove", 1, 1.0, 0.0, 0.0]],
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
	mat.set_shader_parameter("stow", 1.0 if kind != K_BOW else 0.0)
	return mat


## 오른손 주먹 가운데(쉬는 T자 자세에서): 손뼈에서 손가락 쪽으로 7.5cm, 손바닥 쪽으로 2cm
const GRIP_R := Vector3(-0.814, 1.419, -0.065)

## 마네킹에서 머리 · 목 · 발(장수는 손)만 가져온다. want = 뼈 이름의 일부 → [색, 무늬]. 세 꼭짓점이 모두 그 부위인 삼각형만.
## top보다 높은 꼭짓점이 있는 삼각형은 뺀다(발목: 정강이의 아래 끝까지만).
static func _flesh(out: Dictionary, surf: int, lod: int, want: Dictionary, shape := Callable(), top := 9.0) -> void:
	var d := data()
	var names: PackedStringArray = d["names"]
	var bind_bone: PackedInt32Array = d["bind_bone"]
	var arr: Array = d["surfs"][surf]
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var bs: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var ws: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if lod < 0 else _lod_indices(arr, lod)
	var kind := {}
	var remap := {}
	for t in range(0, idx.size(), 3):
		var ok := true
		for c in 3:
			var k := idx[t + c]
			if not kind.has(k):
				var best := 0
				for q in 4:
					if ws[k * 4 + q] > ws[k * 4 + best]:
						best = q
				var bn: String = names[bind_bone[bs[k * 4 + best]]]
				kind[k] = ""
				for w in want:
					if bn.contains(w):
						kind[k] = w
						break
			if kind[k] == "" or vs[k].y > top:
				ok = false
		if not ok:
			continue
		for c in 3:
			var k := idx[t + c]
			if not remap.has(k):
				remap[k] = (out["v"] as Array).size()
				var e: Array = want[kind[k]]
				var p := vs[k]
				if shape.is_valid():
					p = shape.call(p, ns[k], kind[k])
				var col: Color = e[0]
				out["v"].append(p)
				out["n"].append(ns[k])
				out["c"].append(Color(col.r, col.g, col.b, 0.0))
				out["p"].append(e[1])
				for q in 4:
					out["b"].append(bs[k * 4 + q])
					out["w"].append(ws[k * 4 + q])
			out["i"].append(remap[k])


## 목의 아래쪽은 옷깃 안으로 모은다(깃 사이로 살이 비치지 않게)
static func _neck_in(p: Vector3) -> Vector3:
	var k := lerpf(0.42, 1.0, smoothstep(1.505, 1.566, p.y)) * lerpf(1.0, 0.90, smoothstep(-0.05, -0.10, p.z) * smoothstep(1.62, 1.58, p.y))
	return Vector3(p.x * k, p.y, -0.045 + (p.z + 0.045) * k)


## 머리카락이 덮인 자리를 조금 부풀린다(맨머리에 칠한 것처럼 보이지 않게)
static func _hair_puff(p: Vector3, n: Vector3, part: String) -> Vector3:
	if part != "head":
		return _neck_in(p)
	var m := maxf(smoothstep(1.735, 1.775, p.y), smoothstep(0.02, -0.03, p.z) * smoothstep(1.600, 1.635, p.y))
	return p + n * 0.0085 * m


## 병사 한 명. far = 멀리 있는 병사용(다각형을 더 줄임)
static func crowd_mesh(kind: int, far: bool = false) -> ArrayMesh:
	var o := {"v": [], "n": [], "c": [], "p": [], "b": [], "w": [], "i": []}
	var ours := Color(0.6, 0.6, 0.6)            # 편 색을 받는 천(밝기 1)
	var dark := Color(0.10, 0.085, 0.075)
	var l := {"cloth": ours, "tint": 1.0, "armor": ours, "trim": dark, "edge": ours, "edge_tint": 1.0, "hair": HAIR}
	var q := 0 if far else 1
	var g := Garb.new(new(), o, l, q)
	_flesh(o, 0, 1 if far else 0, {"head": [SKIN, P_HEAD], "neck": [SKIN, P_HEAD]}, _hair_puff)
	_flesh(o, 0, 2 if far else 1, {"foot": [SHOE, Garb.P_BARE], "toe": [SHOE, Garb.P_BARE], "shin": [SHOE, Garb.P_BARE]}, Callable(), 0.20)
	g.legs(ours, WRAP)
	g.sleeves(1.0)
	g.fists(SKIN)
	var hand := [["DEF-hand.R", 1.0]]
	var grip := Transform3D(Basis(), GRIP_R)
	match kind:
		0:
			g.collar()
			g.skirt(0.53)
			g.vest()
			g.guards()
			g.belt(dark, true)
			g.bracers(Color(0.17, 0.12, 0.09), Garb.P_LEATHER)
			g.scarf(ours, 1.0)
			_heads(g, ["helmet", "hood", "knot"])
			g.grp = 1.0
			Gear.new(g, grip, hand).halberd(ours)
		1:
			g.collar()
			g.skirt(0.55)
			g.vest(0.965)
			g.armholes()
			g.belt(Color(0.16, 0.10, 0.07), true)
			g.bracers(Color(0.36, 0.31, 0.24))
			g.scarf(Color(0.42, 0.36, 0.28))
			_heads(g, ["knot", "hood", "helmet"])
			Gear.new(g, Transform3D(), [["DEF-hips", 1.0]]).scabbard(Vector3(0.205, 1.045, 0.070), Vector3(0.262, 0.560, -0.300))
			g.grp = 1.0
			Gear.new(g, grip, hand).sword(0.78)
			Gear.new(g, Transform3D(Basis(), Vector3(0.60, 1.500, -0.07)), [["DEF-forearm.L", 1.0]]).shield(ours)
		K_BOW:
			g.tunic(1.04)
			for i in range((o["v"] as Array).size()):
				if o["p"][i] == Garb.P_TUNIC:
					o["p"][i] = Garb.P_TUNIC + 0.3      # 살통을 멘 끈이 가슴을 가로지른다
			g.skirt(0.56, 1.03)
			g.belt(Color(0.16, 0.10, 0.07), false)
			g.bracers(Color(0.20, 0.13, 0.09), Garb.P_LEATHER)
			g.scarf(Color(0.46, 0.40, 0.31))
			_heads(g, ["hood", "knot", "hood"])
			g.grp = 1.0
			Gear.new(g, Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), GRIP_R + Vector3(0.0, 0.0, 0.045)), hand).crossbow()
			Gear.new(g, Transform3D(), [["DEF-spine.003", 1.0]]).quiver(ours)
		2:
			g.collar()
			l["trim"] = Color(0.42, 0.30, 0.13)
			g.skirt(0.46, 1.04)
			g.vest(0.840, Garb.P_SCALE, 22.0, 26.0)
			g.guards(0.372, Garb.P_SCALE, 13.0, 30.0)
			g.belt(Color(0.30, 0.09, 0.07), true)
			g.bracers(ours, Garb.P_PLATE)
			g.scarf(ours, 1.0, 1.25)
			g.helmet(Color(0.27, 0.25, 0.235), ours)
			Gear.new(g, Transform3D(), [["DEF-hips", 1.0]]).scabbard(Vector3(0.215, 1.045, 0.080), Vector3(0.285, 0.480, -0.360))
			g.back_cape(ours, 1.0)
			g.grp = 1.0
			Gear.new(g, grip, hand).sword(0.98, 0.026)
		K_CAV:
			g.collar()
			g.vest(0.955)
			g.armholes()
			g.belt(dark, true)
			g.bracers(Color(0.17, 0.12, 0.09), Garb.P_LEATHER)
			g.scarf(ours, 1.0)
			_heads(g, ["leather", "helmet", "leather"])
			g.grp = 1.0
			Gear.new(g, grip, hand).halberd(ours)
			g.grp = 0.0
			_add_horse(o, q)
	# 움직이는 몸이라 그림자·가림 계산용 상자를 넉넉히
	return _skinned(o, AABB(Vector3(-2.5, -0.5, -2.5), Vector3(5.0, 3.5, 5.0)) if kind != K_CAV else AABB(Vector3(-3.0, -0.5, -3.0), Vector3(6.0, 4.5, 6.0)))


## 머리쓰개 세 갈래: 메시에 모두 넣고 병사마다 하나만 남긴다(soldier.gdshader의 head_mix)
static func _heads(g, which: Array) -> void:
	var done := {}
	for i in 3:
		g.grp = 2.0 + i
		var ours := Color(0.6, 0.6, 0.6)
		match String(which[i]):
			"helmet":
				g.helmet(Color(0.25, 0.235, 0.22), ours)
			"hood":
				if done.has("hood"):
					g.hood(Color(0.075, 0.066, 0.062), 0.0, ours, 1.0)      # 검은 두건에 편 색 띠
				else:
					g.hood(ours, 1.0, Color(0.085, 0.070, 0.062))
			"knot":
				g.topknot(HAIR, ours)
			"leather":
				g.leather_cap(Color(0.33, 0.205, 0.125) if not done.has("leather") else Color(0.15, 0.105, 0.085))
		done[which[i]] = true
	g.grp = 0.0


## 사람이 타지 않은 말(crowd_material(K_CAV)로 그린다. 털빛은 난수 칸이 정한다: 0.45~0.7이면 검은 말)
static func horse_mesh() -> ArrayMesh:
	var o := {"v": [], "n": [], "c": [], "p": [], "b": [], "w": [], "i": []}
	_add_horse(o, 1)
	return _skinned(o, AABB(Vector3(-3.0, -0.5, -3.0), Vector3(6.0, 4.5, 6.0)))


## 뼈 번호와 무게를 CUSTOM 칸에 담은 메시(soldier.gdshader가 움직인다). o.grp = 묶음(1 무기 · 2~4 머리쓰개), o.uv = 겉면 좌표
static func _skinned(o: Dictionary, box: AABB) -> ArrayMesh:
	var nv: int = (o["v"] as Array).size()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array(o["v"])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array(o["n"])
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray(o["c"])
	var uv := PackedVector2Array()
	uv.resize(nv)
	var uv2 := PackedVector2Array()
	uv2.resize(nv)
	var face: Dictionary = o.get("uv", {})
	var grp: Dictionary = o.get("grp", {})
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	c0.resize(nv * 4)
	c1.resize(nv * 4)
	for k in nv:
		uv[k] = Vector2(o["p"][k], grp.get(k, 0.0))
		uv2[k] = face.get(k, Vector2.ZERO)
		for q in 4:
			c0[k * 4 + q] = float(o["b"][k * 4 + q])
			c1[k * 4 + q] = float(o["w"][k * 4 + q])
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_CUSTOM0] = c0
	arrays[Mesh.ARRAY_CUSTOM1] = c1
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(o["i"])
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	am.custom_aabb = box
	return am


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
		if String(cn).begins_with("@"):
			nrows = _bake_made(String(cn), fps, all, nrows, clips, stride)
			continue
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


## folk.gd가 뼈를 굽히고 손을 뻗어 지은 자세(MOVES)를 병사의 동작으로 굽는다. 돌려줌: 다음 줄
static func _bake_made(cn: String, fps: float, all: PackedFloat32Array, first: int, clips: Dictionary, stride: Dictionary) -> int:
	var Folk = load("res://src/render/folk.gd")
	var d := data()
	var skin_: Skin = d["skin"]
	var bind_bone: PackedInt32Array = d["bind_bone"]
	var toe: int = (d["names"] as PackedStringArray).find("DEF-toe.L")
	var m: Dictionary = Folk._move(cn.substr(1), false)
	var length: float = (d["anims"][m["clip"]]["anim"] as Animation).length
	var n := maxi(2, int(round(length * fps)))
	var foot := PackedVector3Array()
	for k in n:
		var glob: Array[Transform3D] = Folk.pose(m, float(k) / float(n))
		foot.append(glob[toe].origin)
		for b in skin_.get_bind_count():
			_push_mat(all, glob[bind_bone[b]] * skin_.get_bind_pose(b))
	clips[cn] = Vector4(first, n, length, 1.0)
	stride[cn] = Folk._pace(foot, length)
	return first + n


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


## 앞발을 들고 일어선 말(원본에 없는 동작): 엉덩이를 축으로 몸을 들고, 뒷다리는 땅에 남기고, 앞다리는 접어 허공을 긁는다. u 0~1 한 번
static func _rear_pose(u: float) -> Array[Transform3D]:
	var h := horse_data()
	var names: PackedStringArray = h["names"]
	var world: Transform3D = h["world"]
	var e := smoothstep(0.0, 0.34, u) * (1.0 - smoothstep(0.62, 1.0, u))
	var g: Array[Transform3D] = []
	for t in h["grest"]:
		g.append(world * (t as Transform3D))
	var about := func(p: Vector3, a: float) -> Transform3D:
		return Transform3D(Basis(), p) * Transform3D(_rx(a), Vector3.ZERO) * Transform3D(Basis(), -p)
	var o := func(b: String) -> Vector3:
		return g[names.find(b)].origin
	var hip: Vector3 = (o.call("BackLeg.L") + o.call("BackLeg.R")) * 0.5
	var lift := -deg_to_rad(44.0) * e
	var body: Transform3D = Transform3D(Basis(), Vector3(0, -0.05 * e, 0.0)) * about.call(hip, lift)
	var by := {"Body": body}
	by["Neck"] = body * (about.call(o.call("Neck"), deg_to_rad(20.0) * e) as Transform3D)
	by["Tail1"] = body * (about.call(o.call("Tail1"), -lift * 0.8) as Transform3D)
	for q in ["L", "R"]:
		var paw := sin(u * 19.0 + (0.0 if q == "L" else 2.2)) * 0.30 * e
		var up: Transform3D = body * (about.call(o.call("FrontLeg." + q), (-deg_to_rad(38.0) + paw) * e) as Transform3D)
		by["FrontLeg." + q] = up
		var low: Transform3D = up * (about.call(o.call("FrontLowLeg." + q), (deg_to_rad(88.0) - paw * 1.4) * e) as Transform3D)
		by["FrontLowLeg." + q] = low
		by["FrontFoot." + q] = low
		var hind: Transform3D = body * (about.call(o.call("BackLeg." + q), -lift * 0.86) as Transform3D)
		by["BackLeg." + q] = hind
		by["BackFoot." + q] = hind
	var inv := world.affine_inverse()
	var out: Array[Transform3D] = []
	for i in names.size():
		var b := i
		while b >= 0 and not by.has(names[b]):
			b = h["parents"][b]
		out.append(inv * (by[names[b]] as Transform3D if b >= 0 else Transform3D()) * g[i])
	return out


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


# ------------------------------------------------------------------ 일기토의 말
## 장수 인형이 타는 말(탄 사람은 그리지 않는다): 서기 · 달리기 · 걷기 · 앞발 들기 · 휘청임. 말의 뼈만 굽는다(뼈 칸은 기병과 같은 자리)
const STEED := [["idle", "Idle", 2, 1.0], ["run", "Run", 24, 0.8333], ["walk", "Walk", 24, 1.3333], ["rear", "", 36, 1.5]]
static var _steed: Dictionary = {}


static func steed_anim() -> Dictionary:
	if not _steed.is_empty():
		return _steed
	var h := horse_data()
	var hskin: Skin = h["skin"]
	var world: Transform3D = h["world"]
	var nr: int = (data()["skin"] as Skin).get_bind_count()
	var back := (h["names"] as PackedStringArray).find("Torso")
	var back0 := (world * (h["grest"][back] as Transform3D)).affine_inverse()
	var none := PackedFloat32Array()
	none.resize(nr * 12)
	var all := PackedFloat32Array()
	var clips := {}
	var seats := {}
	var rows := 0
	for c in STEED:
		var n: int = c[2]
		clips[c[0]] = Vector4(rows, n, c[3], 2.0 if c[0] == "rear" else 1.0)
		seats[c[0]] = []
		var hl: float = ((h["anims"][c[1]] as Dictionary)["anim"] as Animation).length if c[1] != "" else 0.0
		for k in n:
			# 걷기는 원본의 앞쪽 절반이 한 바퀴이고 나머지는 멈춰 서 있다
			var hg := _rear_pose(float(k) / (n - 1)) if c[0] == "rear" else _horse_pose(c[1], hl * k / n * (0.5 if c[0] == "walk" else 1.0))
			var bm: Transform3D = world * hg[back] * back0
			(seats[c[0]] as Array).append(Transform3D(bm.basis.orthonormalized(), bm * Vector3(0.0, 1.5, 0.02)))
			all.append_array(none)
			for b in hskin.get_bind_count():
				_push_mat(all, world * hg[(h["bind_bone"] as PackedInt32Array)[b]] * hskin.get_bind_pose(b))
		rows += n
	var img := Image.create_from_data((nr + hskin.get_bind_count()) * 3, rows, false, Image.FORMAT_RGBAF, all.to_byte_array())
	_steed = {"tex": ImageTexture.create_from_image(img), "clips": clips, "seats": seats}
	return _steed


static func steed_material() -> ShaderMaterial:
	var b := steed_anim()
	var m := ShaderMaterial.new()
	m.shader = load("res://src/render/soldier.gdshader")
	m.set_shader_parameter("anim_tex", b["tex"])
	var clip := PackedVector4Array()
	var clip2 := PackedVector4Array()
	for e in ["idle", "run", "rear", "idle", "idle", "run", "idle", "walk"]:          # soldier.gdshader의 동작 번호 차례(둘째가 앞발 들기, 일곱째가 걷기)
		clip.append(b["clips"][e])
		clip2.append(Vector4(1.0, 0.0, 0.0, 0.0))
	m.set_shader_parameter("clip", clip)
	m.set_shader_parameter("clip2", clip2)
	m.set_shader_parameter("no_flip", 1.0)
	m.set_shader_parameter("horse_from", float((data()["skin"] as Skin).get_bind_count()))
	m.set_shader_parameter("riderless", 1.0)
	m.next_pass = _steed_ink(m)
	return m


## 말의 바깥 붓선(12/31): 같은 셰이더를 INK_HULL로 한 번 더 — 움직임의 셈이 하나라 선이 몸에서 떨어지지 않는다
static var _ink_shader: Shader = null
static func _steed_ink(of: ShaderMaterial) -> ShaderMaterial:
	if _ink_shader == null:
		_ink_shader = Shader.new()
		_ink_shader.code = (load("res://src/render/soldier.gdshader") as Shader).code.replace(
			"render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;", "render_mode unshaded, cull_front, shadows_disabled, fog_disabled;\n#define INK_HULL")
	var m := of.duplicate() as ShaderMaterial
	m.shader = _ink_shader
	return m


## 그 걸음의 그 때(u 0~1)에 안장이 있는 자리와 기울기(말의 자리 기준, 말의 크기 1): 장수 인형을 태운다(saddle.gd)
static func seat(clip: String, u: float) -> Transform3D:
	var a: Array = steed_anim()["seats"][clip]
	var loops := clip != "rear"
	var f := (fposmod(u, 1.0) if loops else clampf(u, 0.0, 1.0)) * float(a.size() if loops else a.size() - 1)
	var i := mini(int(f), a.size() - 1)
	return (a[i] as Transform3D).interpolate_with(a[(i + 1) % a.size() if loops else mini(i + 1, a.size() - 1)], f - floorf(f))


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
	mat.set_shader_parameter("no_flip", 1.0)
	mat.set_shader_parameter("horse_from", float((data()["skin"] as Skin).get_bind_count()))
	return mat


## 말 한 마리와 그 차림을 사람 메시 뒤에 붙인다. 뼈 번호는 사람 뼈 다음부터.
static func _add_horse(o: Dictionary, q: int) -> void:
	var h := horse_data()
	var nr: int = (data()["skin"] as Skin).get_bind_count()
	var hskin: Skin = h["skin"]
	var world: Transform3D = h["world"]
	var bind := {}
	for b in hskin.get_bind_count():
		bind[(h["names"] as PackedStringArray)[(h["bind_bone"] as PackedInt32Array)[b]]] = nr + b
	var hide := []      # 끈과 천을 얹을 살갗: 꼭짓점마다 [자리, 무게들]
	for si in (h["surfs"] as Array).size():
		var arr: Array = h["surfs"][si]
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var bs: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var ws: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var per := bs.size() / vs.size()  # 정점마다 뼈 4개 또는 8개
		# 모난 면이 두드러지지 않게 같은 자리의 법선을 고르게 한다
		var soft := {}
		for k in vs.size():
			var key := vs[k].snapped(Vector3.ONE * 0.0001)
			soft[key] = (soft.get(key, Vector3.ZERO) as Vector3) + ns[k]
		var wv := {}
		var weigh := func(k: int) -> Array:
			if wv.has(k):
				return wv[k]
			# 무거운 것 넷만 남겨 다시 고르게 한다
			var bw := []
			for j in per:
				bw.append([nr + bs[k * per + j], ws[k * per + j]])
			bw.sort_custom(func(x, y): return x[1] > y[1])
			bw = bw.slice(0, 4)
			var tot := 0.0001
			for e in bw:
				tot += float(e[1])
			for e in bw:
				e[1] = float(e[1]) / tot
			wv[k] = bw
			return bw
		var tail := func(k: int) -> bool:
			var p := world * vs[k]
			return si == 1 and p.z < -0.75 and p.y > 0.4 and (p.y < 1.40 or p.z < -1.0)
		for t in range(0, idx.size(), 3):
			if not (tail.call(idx[t]) or tail.call(idx[t + 1]) or tail.call(idx[t + 2])):
				for c in 3:
					hide.append([world * vs[idx[t + c]], weigh.call(idx[t + c])])
		var use := _lod_indices(arr, 1) if q == 0 else idx
		var remap := {}
		for t in range(0, use.size(), 3):
			# 모델의 꼬리는 뿌리만 남긴다(steed.gd가 새로 짓는다)
			if tail.call(use[t]) or tail.call(use[t + 1]) or tail.call(use[t + 2]):
				continue
			for c in 3:
				var k := use[t + c]
				if not remap.has(k):
					remap[k] = (o["v"] as Array).size()
					var p := world * vs[k]
					if si == 1 and p.z < -0.85 and p.y > 1.2:
						p = Vector3(p.x * 0.45, lerpf(1.49, p.y, 0.45), p.z)
					o["v"].append(world.affine_inverse() * p)
					o["n"].append((soft[vs[k].snapped(Vector3.ONE * 0.0001)] as Vector3).normalized())
					o["c"].append(Color(0.36, 0.22, 0.14, 0.0) if si == 0 else Color(0.085, 0.070, 0.062, 0.0))
					o["p"].append(P_COAT if si == 0 else Garb.P_BARE)
					var bw: Array = weigh.call(k)
					for j in 4:
						o["b"].append(int(bw[j][0]) if j < bw.size() else 0)
						o["w"].append(float(bw[j][1]) if j < bw.size() else 0.0)
				o["i"].append(remap[k])
	if not o.has("uv"):
		o["uv"] = {}
		o["grp"] = {}
	Steed.new(o, world, hide, bind, q).dress(Color(0.6, 0.6, 0.6))
