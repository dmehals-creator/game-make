extends RefCounted
## 백성의 몸: 남정네 · 아낙 · 노인 · 아이. 병사와 같은 뼈대(mannequin.gd)에 옷과 머리와 들고 가는 것을 겹겹이 지어 입힌다(garb.gd).
## 싸움터의 사람들은 battle/people.gd가, 천하 지도의 거리는 map3d/city.gd가 이 몸을 세운다. 싸움의 셈에는 들어가지 않는다.
## 본 모습: 한나라 그림벽돌과 도용의 일하는 사람들 — 짧은 베옷(短褐)과 바지, 검은 머릿수건(진나라 때 백성을 黔首 '검은 머리'라 부른 까닭),
## 저고리와 긴 치마, 두 갈래로 묶은 아이 머리(總角). history.md 29절.
## 색은 사람마다 다르다: 정점의 알파가 물들이는 자리를 정한다(1 저고리 · 0.7 치마와 바지 · 0.4 머릿수건과 띠 · 0 제 빛깔)

const Mannequin = preload("res://src/render/mannequin.gd")
const Garb = preload("res://src/render/garb.gd")

enum { MAN, WOMAN, ELDER, CHILD }
## 들고 가는 것(INSTANCE_CUSTOM.w)
enum { BARE, STICK, BASKET, JAR, SACK, POLE, HOE, BUNDLE, BABY }

const W := Color(0.6, 0.6, 0.6)        # 물들이는 자리의 밝기 1
const TOP := 1.0
const LOW := 0.7
const ACC := 0.4
const STRAW := Color(0.62, 0.50, 0.30)
const HEMP := Color(0.55, 0.47, 0.35)
const WICKER := Color(0.50, 0.37, 0.20)
const CLAY := Color(0.40, 0.255, 0.165)
const WOODY := Color(0.33, 0.225, 0.14)
const RICE := Color(0.90, 0.87, 0.78)

const HW := [["DEF-head", 1.0]]
const BACK := [["DEF-spine.003", 1.0]]

## 키(사람 모델 1.83m에 곱함)와 머리의 크기
const TALL := {MAN: 0.965, WOMAN: 0.905, ELDER: 0.93, CHILD: 0.655}
const BIG_HEAD := {MAN: 1.04, WOMAN: 1.05, ELDER: 1.05, CHILD: 1.36}
## 어깨를 좁힌다(한쪽, 미터) · 손의 크기
const SLIM := {MAN: 0.018, WOMAN: 0.046, ELDER: 0.034, CHILD: 0.040}
const HANDS := {MAN: 0.96, WOMAN: 0.84, ELDER: 0.92, CHILD: 0.94}

## 동작 번호(INSTANCE_CUSTOM.x). 표의 차례가 번호다. step = 걸음에 맞춰 되풀이(아니면 스스로)
## bend = 뼈를 굽힌 각도(도. 수 하나면 앞으로 +, 셋이면 앞 · 돌림 · 옆) · aim = 뼈가 향할 쪽(둘이면 오간다: [가, 나, 한 바퀴에 몇 번])
## reach = 손을 뻗을 자리 {손: [붙은 뼈, 쉬는 자세에서의 자리, 팔꿈치 쪽, 거기서 더 갈 만큼(몸이 기울어도 그대로)]} · from = 다른 동작의 팔을 빌린다
const MOVES := {
	"idle": {"clip": "Idle", "fps": 10.0},
	"walk": {"clip": "Walk", "step": true},
	"run": {"clip": "Jog_Fwd", "step": true},
	"carry": {"clip": "Walk_Carry", "step": true},
	"talk": {"clip": "Idle_Talking", "fps": 12.0},
	"cheer": {"clip": "Idle", "fps": 14.0, "aim": {"DEF-upper_arm.R": [Vector3(-0.42, 0.80, 0.32), Vector3(-0.55, 0.42, 0.50), 4.0], "DEF-forearm.R": [Vector3(-0.10, 1.0, 0.16), Vector3(-0.16, 0.92, 0.42), 4.0],
		"DEF-upper_arm.L": [Vector3(0.42, 0.80, 0.32), Vector3(0.55, 0.42, 0.50), 4.0], "DEF-forearm.L": [Vector3(0.10, 1.0, 0.16), Vector3(0.16, 0.92, 0.42), 4.0]}, "hop": 0.05},
	"cower": {"clip": "Crouch_Idle", "fps": 10.0, "bend": {"DEF-spine.002": 14.0, "DEF-neck": 22.0}, "reach": {"R": ["DEF-head", Vector3(-0.070, 1.862, -0.030), Vector3(-1.0, -0.1, 0.7)], "L": ["DEF-head", Vector3(0.045, 1.868, -0.075), Vector3(1.0, -0.1, 0.7)]}},
	"work": {"clip": "Fixing_Kneeling", "fps": 10.0},
	"bow": {"clip": "Idle", "fps": 6.0, "bend": {"DEF-spine.001": 22.0, "DEF-spine.002": 16.0, "DEF-spine.003": 10.0, "DEF-neck": 8.0}, "reach": {"R": ["DEF-spine.003", Vector3(-0.036, 1.300, 0.400), Vector3(-1.0, -0.5, 0.0)], "L": ["DEF-spine.003", Vector3(0.036, 1.320, 0.385), Vector3(1.0, -0.5, 0.0)]}},
	"push": {"clip": "Push", "step": true},
	"load": {"clip": "Walk", "step": true, "bend": {"DEF-spine.001": 4.0, "DEF-spine.003": Vector3(4.0, 0.0, -3.0), "DEF-neck": -6.0}, "reach": {"R": ["DEF-spine.003", YOKE, Vector3(-0.7, -1.0, 0.0), Vector3(0.0, 0.0, 0.37)]}},
	"call": {"clip": "Idle", "fps": 14.0, "bend": {"DEF-spine.003": Vector3(0.0, 8.0, 0.0)}, "aim": {"DEF-upper_arm.R": [Vector3(-0.62, 0.55, 0.40), Vector3(-0.50, 0.62, 0.46), 2.0], "DEF-forearm.R": [Vector3(-0.42, 0.88, 0.22), Vector3(0.34, 0.86, 0.36), 2.0]}},
	"hold": {"clip": "Idle", "fps": 8.0, "from": "Walk_Carry"},
	"sack": {"clip": "Walk", "step": true, "bend": {"DEF-spine.001": Vector3(7.0, 0.0, -3.0), "DEF-spine.003": Vector3(5.0, 0.0, -4.0), "DEF-neck": Vector3(-6.0, 0.0, -8.0)}, "reach": {"R": ["DEF-spine.003", YOKE, Vector3(-0.9, -0.8, 0.3), Vector3(-0.075, 0.050, 0.400)]}},
	"fold": {"clip": "Idle_FoldArms", "fps": 8.0},
	"pull": {"clip": "Walk", "step": true, "bend": {"DEF-spine.001": 20.0, "DEF-spine.002": 10.0, "DEF-spine.003": 4.0, "DEF-neck": -18.0}, "aim": {"DEF-upper_arm.R": Vector3(-0.30, -0.86, -0.42), "DEF-forearm.R": Vector3(-0.06, -0.92, 0.34),
		"DEF-upper_arm.L": Vector3(0.30, -0.86, -0.42), "DEF-forearm.L": Vector3(0.06, -0.92, 0.34)}},
	"tool": {"clip": "Walk", "step": true, "reach": {"R": ["DEF-spine.003", YOKE, Vector3(-0.8, -1.0, -0.1), Vector3(-0.030, -0.330, 0.300)]}},
	"rest": {"clip": "Idle", "fps": 8.0, "reach": {"R": ["DEF-spine.003", YOKE, Vector3(-0.8, -1.0, -0.1), Vector3(-0.030, -0.330, 0.300)]}},
	"kneel": {"clip": "Fixing_Kneeling", "part": 0.16, "frames": 16, "bend": {"DEF-spine.001": 4.0, "DEF-spine.002": 4.0, "DEF-spine.003": 2.0, "DEF-neck": 24.0}},      # 서 있다가 꿇어 엎드린다(되풀이하지 않음: 병사의 재질로만 씀)
	"play": {"clip": "Fixing_Kneeling", "fps": 10.0, "span": [0.34, 0.60], "bend": {"DEF-neck": 6.0}},      # 앉아서 거문고를 탄다(동작의 가운데만 오간다: 일어서지 않는다)
	"shove": {"clip": "Walk", "step": true, "bend": {"DEF-spine.001": 17.0, "DEF-spine.002": 9.0, "DEF-spine.003": 3.0, "DEF-neck": -16.0},
		"reach": {"R": ["root", Vector3(-0.25, 1.17, 0.66), Vector3(-1.0, -0.7, 0.0)], "L": ["root", Vector3(0.25, 1.17, 0.66), Vector3(1.0, -0.7, 0.0)]}},      # 몸을 기울여 병기의 가로대를 민다(싸움터의 병사, mannequin.gd의 "@shove")
}
## 짐이 얹히는 오른 어깨 위(쉬는 자세)
const YOKE := Vector3(-0.176, 1.522, -0.050)
## 아낙의 걸음은 보폭이 작다(긴 치마): 다리를 젓는 만큼
const LADY := {"walk": 0.60, "carry": 0.60, "run": 0.62}
## 노인은 허리가 굽었고 오른손에 지팡이를 짚는다
const STOOP := {"DEF-spine.001": 13.0, "DEF-spine.002": 9.0, "DEF-spine.003": 9.0, "DEF-neck": -8.0, "DEF-head": -10.0}
const CANE := {"DEF-upper_arm.R": Vector3(-0.24, -0.82, 0.46), "DEF-forearm.R": Vector3(-0.10, -0.42, 0.90)}
const OLD := {"idle": true, "walk": true, "talk": true, "bow": false, "cheer": false, "hold": false, "cower": false}      # 참 = 지팡이를 짚은 채

## 물감: 저고리 · 치마와 바지 · 머릿수건과 띠(사람마다 하나씩 뽑는다)
const DYE := {
	MAN: [["#b9a883", "#a08c68", "#8c7350", "#75654d", "#c4b797", "#6d7570", "#8a6a48", "#a79a80"], ["#7a6a50", "#5f5444", "#8d7b5c", "#535a5c", "#6c5338", "#94866a", "#4f4a42", "#7f7058"], ["#26221f", "#2b2723", "#221f1e", "#3a332b", "#26221f", "#5a4632", "#2b2723", "#6d6453"]],
	WOMAN: [["#b58d74", "#87957f", "#c3b08c", "#687989", "#a8685a", "#b9a070", "#836d86", "#c9bd9f"], ["#7d5648", "#5d6b66", "#8d7a58", "#4d5a6b", "#6f6a5a", "#7a4a42", "#5f5468", "#8a7c62"], ["#8e3b34", "#3f5560", "#c0a260", "#54422f", "#6d2f38", "#33454d", "#b5895a", "#e0d6c0"]],
	ELDER: [["#a59a84", "#8b8576", "#b6aa90", "#7d7a72", "#988a70", "#aca595", "#86806e", "#9a8f7c"], ["#6e6758", "#5b574e", "#7c725d", "#615a4d", "#6e6758", "#57534b", "#756b58", "#625d52"], ["#2b2723", "#3a332b", "#26221f", "#4b4439", "#2b2723", "#5e5444", "#26221f", "#3a332b"]],
	CHILD: [["#c49a68", "#a9594b", "#7f9a8c", "#c9b88c", "#8295a5", "#b98a4a", "#b5716a", "#a7a77e"], ["#7f6a4c", "#66604f", "#8a7450", "#59606a", "#735a40", "#8c7d5f", "#5a5248", "#7a6b4f"], ["#a63a30", "#b8862f", "#3f6470", "#a63a30", "#7f4b2f", "#a63a30", "#57705a", "#b8862f"]],
}
## 머리 세 갈래의 몫(누적) · 수염(앞치마)을 단 사람의 몫 · 머리 빛
const MIX := {MAN: [0.52, 0.80, 0.45], WOMAN: [0.44, 0.74, 0.42], ELDER: [0.45, 0.80, 0.88], CHILD: [0.62, 0.86, 0.0]}

static var _mesh := {}
static var _mat := {}
static var _anim := {}


static func clear() -> void:
	_mesh = {}
	_mat = {}
	_anim = {}


# ------------------------------------------------------------------ 동작
static func act(name: String) -> int:
	return MOVES.keys().find(name)


## 한 걸음 바퀴에 나아가는 거리(미터, 사람 모델 크기). 걷는 사람의 자리와 발을 맞춘다
static func stride(name: String, kind := MAN) -> float:
	return maxf(0.3, float(anim()["stride"].get(_own(name, kind), 1.0))) * float(TALL[kind])


## 그 짐을 들고 그 빠르기로 갈 때의 걸음
static func gait(prop: int, kind := MAN, v := 1.0) -> String:
	match prop:
		SACK:
			return "sack"
		POLE:
			return "load"
		BASKET, JAR:
			return "carry"
		HOE:
			return "tool"
	return "run" if v > 2.3 and kind != ELDER else "walk"


## 갈래마다 따로 구운 동작이 있으면 그 이름
static func _own(name: String, kind: int) -> String:
	return name + "~" if kind == ELDER and OLD.has(name) else (name + "^" if kind == WOMAN and LADY.has(name) else name)


## 동작을 한 번만 굽는다: 뼈 행렬 그림 한 장을 네 갈래의 몸이 함께 쓴다
static func anim() -> Dictionary:
	if not _anim.is_empty():
		return _anim
	var all := PackedFloat32Array()
	var clips := {}
	var steps := {}
	var row := 0
	var d := Mannequin.data()
	var skin_: Skin = d["skin"]
	var bind: PackedInt32Array = d["bind_bone"]
	var nb := skin_.get_bind_count()
	var poses: Array[Transform3D] = []
	for b in nb:
		poses.append(skin_.get_bind_pose(b))
	var toe := (d["names"] as PackedStringArray).find("DEF-toe.L")
	for id in MOVES:
		for way in ["", "~", "^"]:
			if (way == "~" and not OLD.has(id)) or (way == "^" and not LADY.has(id)):
				continue
			var m: Dictionary = _move(id, way == "~")
			if way == "^":
				m["calm"] = LADY[id]
			var src: Animation = d["anims"][m["clip"]]["anim"]
			var n: int = m.get("frames", maxi(2, roundi(src.length * float(m.get("fps", 16.0)))))
			var foot := PackedVector3Array()
			for k in n:
				var g := pose(m, float(k) / float(n - 1 if m.has("part") else n))
				foot.append(g[toe].origin)
				for b in nb:
					Mannequin._push_mat(all, g[bind[b]] * poses[b])
			var key: String = id + way
			clips[key] = Vector4(row, n, src.length, 1.0 if m.get("step", false) else 0.0)
			steps[key] = _pace(foot, src.length)
			row += n
	var img := Image.create_from_data(nb * 3, row, false, Image.FORMAT_RGBAF, all.to_byte_array())
	_anim = {"tex": ImageTexture.create_from_image(img), "clips": clips, "stride": steps, "rows": row}
	return _anim


static func _move(id: String, old: bool) -> Dictionary:
	var m: Dictionary = (MOVES[id] as Dictionary).duplicate(true)
	if old:
		var b: Dictionary = m.get("bend", {})
		for k in STOOP:
			b[k] = (b[k] + Vector3(STOOP[k], 0, 0)) if b.get(k) is Vector3 else float(b.get(k, 0.0)) + float(STOOP[k])
		m["bend"] = b
		if OLD[id]:
			var a: Dictionary = m.get("aim", {})
			a.merge(CANE)
			m["aim"] = a
	return m


## 발끝이 땅에 닿아 있는 동안 뒤로 미끄러지는 빠르기 × 한 바퀴의 길이
static func _pace(foot: PackedVector3Array, length: float) -> float:
	var low := INF
	for f in foot:
		low = minf(low, f.y)
	var v: Array[float] = []
	var n := foot.size()
	for k in n:
		var a := foot[k]
		var b := foot[(k + 1) % n]
		if a.y < low + 0.05 and b.y < low + 0.05:
			v.append((a.z - b.z) / (length / float(n)))
	v.sort()
	return (v[v.size() / 2] if v.size() > 0 else 0.0) * length


## 동작 m의 u(0~1) 때 뼈의 자리(모델 공간)
static func pose(m: Dictionary, u: float) -> Array[Transform3D]:
	var d := Mannequin.data()
	var names: PackedStringArray = d["names"]
	var parents: PackedInt32Array = d["parents"]
	var rest: Array = d["rest"]
	var a: Dictionary = d["anims"][m["clip"]]
	var src: Animation = a["anim"]
	var tr := Mannequin._bone_tracks(a)
	var tm := src.length * u
	var arms := {}
	if m.has("part"):
		tm *= float(m["part"])      # 동작의 앞부분만(서 있다가 꿇기까지)
	if m.has("span"):
		tm = src.length * lerpf(m["span"][0], m["span"][1], 0.5 - 0.5 * cos(u * TAU))
	if m.has("from"):
		var a2: Dictionary = d["anims"][m["from"]]
		arms = {"anim": a2["anim"], "tr": Mannequin._bone_tracks(a2)}
	var bend: Dictionary = m.get("bend", {})
	if m.has("part"):
		bend = bend.duplicate()
		for k in bend:
			bend[k] = bend[k] * u * u * (3.0 - 2.0 * u)
	var aim: Dictionary = (m.get("aim", {}) as Dictionary).duplicate()
	var root_i := names.find("root")
	var hips := names.find("DEF-hips")
	var hop: float = float(m.get("hop", 0.0)) * absf(sin(u * TAU * 2.0))
	var calm: float = m.get("calm", 1.0)
	var drop := 0.0
	var glob: Array[Transform3D] = []
	var local: Array[Transform3D] = []
	glob.resize(names.size())
	local.resize(names.size())
	for bi in names.size():
		var lt: Transform3D = rest[bi]
		var pos := lt.origin
		var rot := lt.basis.get_rotation_quaternion()
		if bi != root_i:
			var an := src
			var tt := tm
			var tk := tr
			var nm := names[bi]
			if not arms.is_empty() and (nm.contains("shoulder") or nm.contains("arm") or nm.contains("hand")):
				an = arms["anim"]
				tt = 0.0
				tk = arms["tr"]
			if (tk[0] as PackedInt32Array)[bi] >= 0:
				pos = an.position_track_interpolate(tk[0][bi], tt)
			if (tk[1] as PackedInt32Array)[bi] >= 0:
				rot = an.rotation_track_interpolate(tk[1][bi], tt)
			if calm < 1.0 and (nm.contains("thigh") or nm.contains("shin") or nm.contains("foot")):
				rot = lt.basis.get_rotation_quaternion().slerp(rot, calm if not nm.contains("shin") else calm * 1.1)
		local[bi] = Transform3D(Basis(rot), pos)
		glob[bi] = _turned(glob, local, parents, names, bi, bend, aim, u, hop if bi == hips else 0.0)
	if calm < 1.0:
		# 보폭을 줄이면 발이 땅에 묻히거나 뜬다: 낮은 발이 땅에 닿게 몸을 올리고 내린다
		var low := INF
		for sd in ["L", "R"]:
			low = minf(low, minf(glob[names.find("DEF-toe." + sd)].origin.y, glob[names.find("DEF-foot." + sd)].origin.y - 0.089))
		drop = 0.015 - low + (0.05 * absf(sin(u * TAU)) if m["clip"] == "Jog_Fwd" else 0.0)
		for bi in names.size():
			glob[bi].origin.y += drop
	var want: Dictionary = m.get("reach", {})
	if want.is_empty():
		return glob
	# 손을 뻗는 팔: 두 마디로 자리를 풀어 다시 센다
	for sd in want:
		var e: Array = want[sd]
		var at_bone := names.find(e[0])
		var to: Vector3 = glob[at_bone] * ((d["grest"][at_bone] as Transform3D).affine_inverse() * (e[1] as Vector3)) + (e[3] if e.size() > 3 else Vector3.ZERO)
		var ua := names.find("DEF-upper_arm." + sd)
		var fa := names.find("DEF-forearm." + sd)
		var ha := names.find("DEF-hand." + sd)
		var from := glob[ua].origin
		var l1 := local[fa].origin.length()
		var l2 := local[ha].origin.length() + 0.075      # 주먹의 가운데까지
		var v := to - from
		var ln := clampf(v.length(), absf(l1 - l2) + 0.02, l1 + l2 - 0.004)
		var n := v.normalized()
		var ca := clampf((l1 * l1 + ln * ln - l2 * l2) / (2.0 * l1 * ln), -1.0, 1.0)
		var side: Vector3 = e[2]
		side = (side - n * side.dot(n)).normalized()
		var elbow := from + n * l1 * ca + side * l1 * sqrt(maxf(0.0, 1.0 - ca * ca))
		aim["DEF-upper_arm." + sd] = elbow - from
		aim["DEF-forearm." + sd] = from + n * ln - elbow
		aim["DEF-hand." + sd] = from + n * ln - elbow
	for bi in names.size():
		var nm := names[bi]
		if nm.contains("arm") or nm.contains("hand") or nm.contains("f_") or nm.contains("thumb"):
			glob[bi] = _turned(glob, local, parents, names, bi, bend, aim, u, 0.0)
	return glob


static func _turned(glob: Array[Transform3D], local: Array[Transform3D], parents: PackedInt32Array, names: PackedStringArray, bi: int, bend: Dictionary, aim: Dictionary, u: float, up: float) -> Transform3D:
	var p := parents[bi]
	var g := local[bi] if p < 0 else glob[p] * local[bi]
	g.origin.y += up
	if bend.has(names[bi]):
		var b = bend[names[bi]]
		if b is Vector3:
			g.basis = Basis(Vector3.UP, deg_to_rad(b.y)) * Basis(Vector3.BACK, deg_to_rad(b.z)) * Basis(Vector3.RIGHT, deg_to_rad(b.x)) * g.basis
		else:
			g.basis = Basis(Vector3.RIGHT, deg_to_rad(b)) * g.basis
	if aim.has(names[bi]):
		var to = aim[names[bi]]
		var dir := Vector3.DOWN
		if to is Array:
			dir = (to[0] as Vector3).normalized().slerp((to[1] as Vector3).normalized(), 0.5 - 0.5 * cos(u * TAU * float(to[2])))
		else:
			dir = (to as Vector3).normalized()
		g.basis = Basis(Quaternion(g.basis.y.normalized(), dir)) * g.basis
	return g


## 그 자세에서 뼈에 붙은 것을 쉬는 자세로 되돌리는 틀: 들고 가는 것을 '들고 있는 모습 그대로' 짓기 위해
static func _unpose(id: String, old: bool, bone: String, u := 0.0) -> Transform3D:
	var d := Mannequin.data()
	var g := pose(_move(id, old), u)
	var b: int = d["bind_of"][bone]
	return (g[(d["bind_bone"] as PackedInt32Array)[b]] * (d["skin"] as Skin).get_bind_pose(b)).affine_inverse()


## 그 자세에서 주먹의 가운데
static func _fist(id: String, old: bool, sx: float, u := 0.0) -> Vector3:
	return _unpose(id, old, "DEF-hand." + ("L" if sx > 0.0 else "R"), u).affine_inverse() * Vector3(sx * 0.812, 1.419, -0.065)


## 그 자세에서 짐이 얹히는 어깨 위의 자리
static func _yoke(id: String) -> Vector3:
	return _unpose(id, false, "DEF-spine.003").affine_inverse() * YOKE


# ------------------------------------------------------------------ 재질
## map = 천하 지도의 거리(자리표 하나로 저절로 오간다). 그때의 INSTANCE_CUSTOM은 stroll()이 만든다
static func material(kind: int, map := false) -> ShaderMaterial:
	var key := kind + (10 if map else 0)
	if _mat.has(key):
		return _mat[key]
	var a := anim()
	var m := ShaderMaterial.new()
	m.shader = load("res://src/render/folk_map.gdshader" if map else "res://src/render/folk.gdshader")
	if map:
		var st := PackedFloat32Array()
		for id in MOVES:
			st.append(stride(id, kind))
		st.resize(24)
		m.set_shader_parameter("stride", st)
	m.set_shader_parameter("anim_tex", a["tex"])
	var clip := PackedVector4Array()
	for id in MOVES:
		clip.append(a["clips"][_own(id, kind)])
	while clip.size() < 24:
		clip.append(clip[0])
	m.set_shader_parameter("clip", clip)
	for i in 3:
		var pal := PackedVector3Array()
		for h in DYE[kind][i]:
			var c := Color(String(h))
			pal.append(Vector3(c.r, c.g, c.b))
		m.set_shader_parameter(["top_dye", "low_dye", "acc_dye"][i], pal)
	m.set_shader_parameter("mix_head", Vector3(MIX[kind][0], MIX[kind][1], MIX[kind][2]))
	m.set_shader_parameter("tall", float(TALL[kind]))
	m.set_shader_parameter("big_head", float(BIG_HEAD[kind]))
	m.set_shader_parameter("head_bone", float(Mannequin.data()["bind_of"]["DEF-head"]))
	m.set_shader_parameter("chest_bone", int(Mannequin.data()["bind_of"]["DEF-spine.003"]))
	m.set_shader_parameter("slim", float(SLIM[kind]))
	m.set_shader_parameter("small_hand", float(HANDS[kind]))
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("hair_col", Color(0.62, 0.60, 0.57) if kind == ELDER else Color(0.075, 0.062, 0.058))
	_mat[key] = m
	return m


## 지도의 사람 하나: 오가는 거리 · 빠르기 · 무작위 · 동작과 짐
static func stroll(name: String, prop: int, rnd: float, dist := 0.0, v := 1.0) -> Color:
	return Color(dist, v, rnd, act(name) + 32 * prop)


## 머리 갈래(0 두건 · 1 상투 · 2 삿갓 …)가 정해진 무작위 값을 고른다(셰이더의 pick과 같은 셈)
static func rnd_with(kind: int, hat: int, rng: RandomNumberGenerator) -> float:
	for i in 60:
		var r := rng.randf()
		var x := fposmod(r * 7.31 + 0.11, 1.0)
		if (0 if x < MIX[kind][0] else (1 if x < MIX[kind][1] else 2)) == hat:
			return r
	return rng.randf()


# ------------------------------------------------------------------ 몸
static func mesh(kind: int, far := false) -> ArrayMesh:
	var key := kind * 2 + int(far)
	if _mesh.has(key):
		return _mesh[key]
	var o := {"v": [], "n": [], "c": [], "p": [], "b": [], "w": [], "i": []}
	var l := {"cloth": W, "tint": TOP, "armor": W, "trim": W.darkened(0.30), "trim_tint": TOP, "edge": W, "hair": Color(0.6, 0.6, 0.6)}
	var b = new(Garb.new(Mannequin.new(), o, l, 0 if far else 1))
	match kind:
		MAN:
			b._man()
		WOMAN:
			b._woman()
		ELDER:
			b._elder()
		CHILD:
			b._child()
	_mesh[key] = Mannequin._skinned(o, AABB(Vector3(-1.6, -0.3, -1.8), Vector3(3.2, 2.9, 3.6)))
	return _mesh[key]


var g                       # garb.gd (겉면 짓기)


func _init(garb) -> void:
	g = garb


func _lod(near: int, far: int) -> int:
	return far if g.q == 0 else near


func _skin_and_feet(shoe: Color, puff: Callable, sock := Color(0, 0, 0, 0)) -> void:
	g.M._flesh(g.o, 0, _lod(0, 1), {"head": [Mannequin.SKIN, Mannequin.P_HEAD], "neck": [Mannequin.SKIN, Mannequin.P_HEAD]}, puff)
	g.M._flesh(g.o, 0, _lod(1, 2), {"foot": [shoe, Garb.P_BARE], "toe": [shoe, Garb.P_BARE], "shin": [sock if sock.a > 0.0 else shoe, Garb.P_BARE]}, Callable(), 0.45 if sock.a > 0.0 else 0.20)


func _man() -> void:
	_skin_and_feet(Color(0.36, 0.28, 0.17), Mannequin._hair_puff)
	g.legs(W, HEMP.darkened(0.10))
	g.tunic(1.05)
	g.skirt(0.665, 0.98)
	_short_sleeves(1.0)
	g.bracers(Mannequin.SKIN, Garb.P_BARE)
	g.fists(Mannequin.SKIN)
	_sash(0.0)
	g.grp = 2.0
	_kerchief()
	g.grp = 3.0
	_topknot()
	g.grp = 4.0
	_straw_hat()
	g.grp = 5.0
	_beard(0.055, 0.024)
	_things(["stick", "basket", "jar", "sack", "pole", "hoe", "bundle"], false)


func _elder() -> void:
	_skin_and_feet(Color(0.10, 0.08, 0.07), Mannequin._hair_puff, Color(0.52, 0.47, 0.39))
	g.tunic(1.05)
	_long_skirt(0.235, 0.62, 1.0, TOP, W, true)
	_wide_sleeves(1.12)
	g.fists(Mannequin.SKIN)
	_sash(0.004)
	g.grp = 2.0
	_topknot()
	g.grp = 3.0
	_kerchief()
	g.grp = 4.0
	_straw_hat()
	g.grp = 5.0
	_beard(0.150, 0.034)
	_things(["stick", "basket", "jar"], true)


func _child() -> void:
	_skin_and_feet(Color(0.38, 0.29, 0.18), Mannequin._hair_puff)
	g.legs(W, HEMP)
	g.tunic(1.10)
	g.skirt(0.60, 1.04)
	_short_sleeves(1.08)
	g.bracers(Mannequin.SKIN, Garb.P_BARE)
	g.fists(Mannequin.SKIN)
	_sash(0.006)
	g.grp = 2.0
	_horns()
	g.grp = 3.0
	_topknot()
	g.grp = 4.0
	g.headband(W, ACC)
	_things(["basket", "bundle"], false)


func _woman() -> void:
	_skin_and_feet(Color(0.16, 0.10, 0.08), _lady_hair)
	_long_skirt(0.105, 0.60, 1.0, LOW, W, false)
	g.tunic(0.94)
	# 저고리 자락
	var y := [[1.046, 0.150, 0.122, 0.60], [1.020, 0.172, 0.146, 0.92], [0.950, 0.200, 0.172, 1.0], [0.880, 0.219, 0.192, 1.0]]
	var rings := []
	for e in y:
		rings.append(Garb.hoop(e[0], -0.008, e[1], e[2], float(e[2]) + 0.004, e[3]))
	var wf := func(p: Vector3, _a, _r): return Garb.w_skirt(p, 0.40, 1.03, 0.50)
	g.loft(rings, g.n3(8, 18, 30), {"col": W, "tint": TOP, "pat": Garb.P_CLOTH, "w": wf, "n": 2.1, "us": 1.2, "fold": [8.0, 0.0, 0.012, 0.030, 0.045] if g.q > 0 else []})
	g.loft([Garb.hoop(0.880, -0.008, 0.2195, 0.1925, 0.1965), Garb.hoop(0.855, -0.008, 0.225, 0.198, 0.202, 0.9)], g.n3(8, 18, 30), {"col": W.darkened(0.12), "tint": ACC, "pat": Garb.P_CLOTH, "w": wf, "n": 2.1, "us": 1.2, "fold": [8.0, 0.045, 0.045] if g.q > 0 else []})
	_wide_sleeves(1.0)
	g.fists(Mannequin.SKIN)
	_sash(-0.004)
	g.grp = 2.0
	_bun(Vector3(0, 1.640, -0.135), 1.0)
	g.grp = 3.0
	_scarfed()
	g.grp = 4.0
	_bun(Vector3(0, 1.868, -0.050), 0.92)
	g.grp = 5.0
	_apron()
	_things(["basket", "jar", "sack", "bundle", "baby"], false)


## 여인의 머리: 가르마를 타 뒤로 빗어 넘긴 머리는 조금 부풀고, 목은 깃 속으로 모인다
static func _lady_hair(p: Vector3, n: Vector3, part: String) -> Vector3:
	if part != "head":
		var k := lerpf(0.42, 1.0, smoothstep(1.505, 1.566, p.y)) * 0.90
		return Vector3(p.x * k, p.y, -0.045 + (p.z + 0.045) * k)
	var top := smoothstep(1.735 - 12.0 * p.x * p.x, 1.768 - 12.0 * p.x * p.x, p.y)
	var back := smoothstep(0.012, -0.030, p.z) * smoothstep(1.600, 1.640, p.y)
	var q := p + n * 0.0125 * maxf(top, back)
	# 턱과 볼은 갸름하게
	var low := smoothstep(1.690, 1.590, p.y) * smoothstep(-0.02, 0.05, p.z)
	q.x *= 1.0 - 0.10 * low
	return q


# ------------------------------------------------------------------ 옷
## 천을 꼬아 두른 띠와 앞에 맨 매듭
func _sash(fat: float) -> void:
	var e := fat - 0.012
	var wf := func(p: Vector3, _a, _r): return Garb.w_spine(p.y, 1)
	var rings := [Garb.hoop(1.066, -0.002, 0.186 + e, 0.150 + e, 0.148 + e, 0.6), Garb.hoop(1.060, -0.002, 0.194 + e, 0.158 + e, 0.156 + e), Garb.hoop(1.040, -0.003, 0.198 + e, 0.162 + e, 0.160 + e), Garb.hoop(1.016, -0.004, 0.195 + e, 0.159 + e, 0.157 + e), Garb.hoop(1.010, -0.004, 0.186 + e, 0.150 + e, 0.148 + e, 0.6)]
	g.loft(rings if g.q > 0 else [rings[1], rings[3]], g.n3(8, 16, 28), {"col": W, "tint": ACC, "pat": Garb.P_WRAPS, "w": wf, "n": 2.35, "us": 1.0})
	if g.q == 0:
		return
	var c := Vector3(0.052, 1.036, 0.150 + e)
	g.loft([Garb.hoop(c.y + 0.026, c.z, 0.004, 0.004, 0.004, 0.8, c.x), Garb.hoop(c.y + 0.016, c.z, 0.024, 0.018, 0.018, 1.0, c.x), Garb.hoop(c.y - 0.014, c.z, 0.026, 0.020, 0.018, 1.0, c.x), Garb.hoop(c.y - 0.026, c.z, 0.004, 0.004, 0.004, 0.7, c.x)], 6, {"col": W.lightened(0.10), "tint": ACC, "pat": Garb.P_CLOTH, "w": wf, "us": 0.1})
	var hang := func(p: Vector3, _a, _r): return Garb.w_skirt(p, 0.55, 1.03, 0.50)
	for q in [[0.034, 0.27], [0.070, 0.22]]:
		var rs := []
		for k in 4:
			var t := float(k) / 3.0
			rs.append([Vector3(float(q[0]) + 0.012 * t, 1.022 - float(q[1]) * t, 0.156 + e + 0.052 * t), Vector3(0.012 + 0.006 * t, 0, 0), Vector3(0, 0, 0.004), Vector3(0, 0, -0.004), 1.0])
		g.loft(rs, 5, {"col": W, "tint": ACC, "pat": Garb.P_CLOTH, "w": hang, "us": 0.06})


## 발목까지 오는 치마(여인)와 긴 옷자락(노인). 다리를 조금만 따라간다: 속은 비어 있고 발만 보인다
func _long_skirt(hem: float, follow: float, wide: float, dye: float, col: Color, robe: bool) -> void:
	var cut := [[1.060, -0.008, 0.142, 0.116, 0.118, 0.6], [1.020, -0.009, 0.164, 0.138, 0.142, 0.9], [0.920, -0.008, 0.186, 0.162, 0.168, 1.0], [0.780, -0.004, 0.203, 0.182, 0.188, 1.0], [0.610, 0.000, 0.218, 0.198, 0.204, 1.0], [0.430, 0.003, 0.232, 0.214, 0.222, 1.0], [0.260, 0.005, 0.248, 0.232, 0.240, 1.0], [0.105, 0.006, 0.264, 0.250, 0.258, 1.0]]
	var wf := func(p: Vector3, _a, _r):
		var k := clampf((1.02 - p.y) / 0.52, 0.0, 1.0)
		var leg := pow(k, 1.15) * follow
		if leg <= 0.0:
			return [["DEF-hips", 1.0]]
		var side := smoothstep(-0.13, 0.13, p.x)
		var sh := smoothstep(0.62, 0.30, p.y) * 0.66 * smoothstep(0.0, 0.11, absf(p.x))
		return [["DEF-hips", 1.0 - leg], ["DEF-thigh.L" if side > 0.5 else "DEF-thigh.R", leg * maxf(side, 1.0 - side) * (1.0 - sh)], ["DEF-shin.L" if side > 0.5 else "DEF-shin.R", leg * maxf(side, 1.0 - side) * sh], ["DEF-thigh.R" if side > 0.5 else "DEF-thigh.L", leg * minf(side, 1.0 - side)]]
	var rings := []
	var deep := [8.0]
	for e in cut:
		if float(e[0]) < hem - 0.001:
			break
		var w := lerpf(1.0, wide, clampf((1.0 - float(e[0])) / 0.7, 0.0, 1.0))
		rings.append(Garb.hoop(e[0], e[1], float(e[2]) * w, float(e[3]) * w, float(e[4]) * w, e[5]))
		deep.append(0.052 * smoothstep(1.02, 0.55, float(e[0])))
	var last: Array = rings[rings.size() - 1]
	var y: float = (last[0] as Vector3).y
	var hx: float = (last[1] as Vector3).x
	var hz: float = (last[2] as Vector3).z
	var hb: float = -(last[3] as Vector3).z
	if y > hem + 0.02:
		var t := (y - hem) * 0.10
		rings.append(Garb.hoop(hem + 0.028, 0.005, hx + t, hz + t, hb + t))
		deep.append(0.054)
		hx += t
		hz += t
		hb += t
	var seg: int = g.n3(9, 22, 40)
	g.loft(g.fit(rings), seg, {"col": col, "tint": dye, "pat": Garb.P_ROBE if robe else Garb.P_LINEN, "w": wf, "n": 2.1, "us": 1.5, "fold": deep if g.q > 0 else []})
	var top := maxf(hem + 0.028, 0.105)
	var fl: Array = [8.0, 0.054, 0.054, 0.054] if g.q > 0 else []
	g.loft([Garb.hoop(top + 0.004, 0.005, hx - 0.002, hz - 0.002, hb - 0.002, 0.8), Garb.hoop(top, 0.005, hx + 0.005, hz + 0.005, hb + 0.005), Garb.hoop(hem - 0.024, 0.005, hx + 0.010, hz + 0.010, hb + 0.010, 0.9)], seg, {"col": W.darkened(0.18), "tint": ACC if not robe else dye, "pat": Garb.P_CLOTH, "w": wf, "n": 2.1, "us": 1.5, "fold": fl})


## 팔뚝까지 걷은 소매
func _short_sleeves(fat: float) -> void:
	for sx in [1.0, -1.0]:
		var rings := []
		for e in [[0.095, 0.036, 0.044, 0.046, 0.72], [0.140, 0.051, 0.067, 0.063, 0.86], [0.185, 0.056, 0.073, 0.068, 1.0], [0.235, 0.060, 0.073, 0.069, 1.0], [0.305, 0.062, 0.071, 0.069, 1.0], [0.385, 0.062, 0.069, 0.068, 1.0], [0.455, 0.060, 0.064, 0.065, 0.94], [0.515, 0.063, 0.071, 0.068, 1.0],
				[0.562, 0.064, 0.074, 0.070, 0.98], [0.582, 0.056, 0.062, 0.060, 0.74], [0.594, 0.045, 0.047, 0.047, 0.5]]:
			var f := lerpf(1.0, fat, smoothstep(0.18, 0.30, float(e[0])))
			rings.append(Garb.cuff(sx, e[0], float(e[1]) * f, float(e[2]) * f, float(e[3]) * f, e[4]))
		g.loft(g.fit(rings), g.n3(6, 10, 16), {"col": W, "tint": TOP, "pat": Garb.P_CLOTH, "w": Garb.w_arm, "us": 0.46, "fold": [3.0, 0.0, 0.0, 0.0, 0.0, 0.025, 0.035, 0.045, 0.035, 0.030, 0.0] if g.q > 0 else []})


## 손목에서 조금 벌어지는 소매
func _wide_sleeves(fat: float) -> void:
	for sx in [1.0, -1.0]:
		var rows := [[0.095, 0.032, 0.042, 0.044, 0.72], [0.140, 0.044, 0.062, 0.058, 0.86], [0.185, 0.049, 0.066, 0.062, 1.0], [0.260, 0.052, 0.067, 0.063, 1.0], [0.360, 0.054, 0.068, 0.064, 1.0], [0.450, 0.056, 0.074, 0.067, 0.96], [0.540, 0.060, 0.090, 0.073, 1.0], [0.625, 0.064, 0.110, 0.080, 1.0], [0.690, 0.066, 0.122, 0.084, 1.0]]
		var rings := []
		for e in rows:
			rings.append(Garb.cuff(sx, e[0], float(e[1]) * fat, float(e[2]) * fat, float(e[3]) * fat, e[4]))
		g.loft(g.fit(rings), g.n3(6, 10, 18), {"col": W, "tint": TOP, "pat": Garb.P_CLOTH, "w": Garb.w_arm, "us": 0.5, "fold": [3.0, 0.0, 0.0, 0.0, 0.0, 0.02, 0.03, 0.04, 0.05, 0.05] if g.q > 0 else []})
		if g.q > 0:
			g.loft([Garb.cuff(sx, 0.688, 0.0665 * fat, 0.1225 * fat, 0.0845 * fat), Garb.cuff(sx, 0.716, 0.0680 * fat, 0.1275 * fat, 0.0865 * fat, 0.95)], 10, {"col": W.darkened(0.12), "tint": ACC, "pat": Garb.P_CLOTH, "w": Garb.w_arm, "us": 0.5, "fold": [3.0, 0.05, 0.05]})
		# 소매 속의 팔뚝
		g.loft([Garb.cuff(sx, 0.60, 0.034, 0.036, 0.038), Garb.cuff(sx, 0.742, 0.029, 0.031, 0.034)], g.n3(4, 6, 10), {"col": Mannequin.SKIN, "pat": Garb.P_BARE, "w": Garb.w_arm})


func _apron() -> void:
	var wf := func(p: Vector3, _a, _r): return Garb.w_skirt(p, 0.55, 1.03, 0.50)
	var rings := [Garb.hoop(1.030, -0.006, 0.190, 0.163, 0.10, 0.9), Garb.hoop(0.930, -0.006, 0.216, 0.193, 0.10), Garb.hoop(0.850, -0.004, 0.236, 0.212, 0.10), Garb.hoop(0.760, -0.002, 0.238, 0.217, 0.10), Garb.hoop(0.600, 0.002, 0.244, 0.230, 0.10), Garb.hoop(0.440, 0.004, 0.254, 0.244, 0.10, 0.95)]
	g.loft(g.fit(rings), g.n3(3, 8, 14), {"col": Color(0.80, 0.755, 0.655), "pat": Garb.P_LINEN, "w": wf, "arc": Vector2(-0.92, 0.92), "n": 2.1, "us": 2.0, "fold": [9.0, 0.0, 0.01, 0.02, 0.03, 0.04, 0.05] if g.q > 0 else []})


# ------------------------------------------------------------------ 머리
## 검은 머릿수건: 이마에서 질끈 묶고 상투 자리가 뒤에 봉긋하다
func _kerchief() -> void:
	var hf := func(_p, _a, _r): return HW
	var lift := func(p: Vector3, a: float, _r): return p + Vector3(0, -0.050 * smoothstep(1.3, 3.0, absf(a)) * smoothstep(1.83, 1.74, p.y), 0)
	var rings := [Garb.hoop(1.752, -0.003, 0.0940, 0.1180, 0.1200, 0.6), Garb.hoop(1.754, -0.003, 0.0985, 0.1235, 0.1255), Garb.hoop(1.784, -0.006, 0.0985, 0.1185, 0.1275), Garb.hoop(1.818, -0.014, 0.0915, 0.1020, 0.1190), Garb.hoop(1.843, -0.026, 0.0745, 0.0760, 0.0985, 0.97),
		Garb.hoop(1.858, -0.040, 0.0520, 0.0480, 0.0680, 0.95), Garb.hoop(1.874, -0.054, 0.0400, 0.0370, 0.0450, 1.05), Garb.hoop(1.889, -0.060, 0.0290, 0.0270, 0.0310, 1.05), Garb.hoop(1.897, -0.062, 0.001, 0.001, 0.001)]
	g.loft([rings[1], rings[3], rings[6], rings[8]] if g.q == 0 else rings, g.n3(7, 13, 24), {"col": W, "tint": ACC, "pat": Garb.P_CLOTH, "w": hf, "us": 0.66, "mod": lift, "fold": [5.0, 0.0, 0.0, 0.0, 0.02, 0.05, 0.05, 0.03, 0.02, 0.0]})
	if g.q == 0:
		return
	_knot(Vector3(0, 1.706, -0.132), 0.13)


func _knot(k: Vector3, ln: float) -> void:
	var hf := func(_p, _a, _r): return HW
	g.loft([Garb.hoop(k.y + 0.022, k.z, 0.004, 0.004, 0.004, 0.9), Garb.hoop(k.y + 0.012, k.z, 0.022, 0.015, 0.015), Garb.hoop(k.y - 0.012, k.z, 0.024, 0.016, 0.016), Garb.hoop(k.y - 0.024, k.z, 0.004, 0.004, 0.004, 0.7)], 6, {"col": W, "tint": ACC, "pat": Garb.P_CLOTH, "w": hf, "us": 0.1})
	g.tails(W, ACC, k.y - 0.006, ln)


## 상투와 이마 띠
func _topknot() -> void:
	var hf := func(_p, _a, _r): return HW
	var c := Vector3(-0.014, 1.846, -0.030)
	var rings := [Garb.hoop(1.808, c.z, 0.030, 0.030, 0.030, 0.7, c.x), Garb.hoop(1.828, c.z, 0.034, 0.034, 0.034, 1.0, c.x), Garb.hoop(1.850, c.z - 0.004, 0.041, 0.039, 0.041, 1.1, c.x), Garb.hoop(1.870, c.z - 0.008, 0.035, 0.033, 0.035, 1.0, c.x), Garb.hoop(1.884, c.z - 0.010, 0.015, 0.015, 0.015, 0.9, c.x), Garb.hoop(1.886, c.z - 0.010, 0.001, 0.001, 0.001, 0.9, c.x)]
	g.loft([rings[1], rings[2], rings[5]] if g.q == 0 else rings, g.n3(5, 8, 14), {"col": W, "tint": 0.15, "pat": Garb.P_HAIRS, "w": hf, "us": 0.24})
	if g.q > 0:
		g.loft([Garb.hoop(1.834, c.z, 0.034, 0.034, 0.034, 1.0, c.x), Garb.hoop(1.830, c.z, 0.040, 0.040, 0.040, 1.0, c.x), Garb.hoop(1.816, c.z, 0.039, 0.039, 0.039, 0.8, c.x)], g.n3(5, 8, 14), {"col": W, "tint": ACC, "pat": Garb.P_CLOTH, "w": hf, "us": 0.24})
	g.headband(W, ACC)


## 볏짚 삿갓: 챙의 겉과 속, 턱끈
func _straw_hat() -> void:
	var hf := func(_p, _a, _r): return HW
	var c := -0.012
	var tilt := func(p: Vector3, a: float, _r): return p - Vector3(0, 0.020 * cos(a) * smoothstep(0.05, 0.28, Vector2(p.x, p.z).length()), 0)
	var up := [Garb.hoop(1.955, c, 0.004, 0.004, 0.004, 0.8), Garb.hoop(1.944, c, 0.026, 0.026, 0.026, 0.95), Garb.hoop(1.892, c, 0.104, 0.104, 0.104), Garb.hoop(1.822, c, 0.198, 0.198, 0.198, 1.04), Garb.hoop(1.752, c, 0.292, 0.292, 0.292, 1.0)]
	g.loft(up if g.q > 0 else [up[0], up[2], up[4]], g.n3(9, 18, 30), {"col": STRAW, "pat": Garb.P_HAIRS, "w": hf, "us": 0.9, "vs": 1.0, "mod": tilt})
	g.loft([Garb.hoop(1.746, c, 0.289, 0.289, 0.289, 0.5), Garb.hoop(1.800, c, 0.190, 0.190, 0.190, 0.42), Garb.hoop(1.842, c, 0.085, 0.085, 0.085, 0.35)], g.n3(9, 18, 30), {"col": STRAW, "pat": Garb.P_HAIRS, "w": hf, "us": 0.9, "mod": tilt, "flip": -1.0})
	if g.q > 0:
		for sx in [-1.0, 1.0]:
			var rs := []
			for p in [Vector3(sx * 0.100, 1.800, 0.006), Vector3(sx * 0.090, 1.690, 0.024), Vector3(sx * 0.072, 1.610, 0.050), Vector3(sx * 0.016, 1.552, 0.098)]:
				rs.append([p, Vector3(0, 0, 0.005), Vector3(sx * 0.004, 0, 0), Vector3(-sx * 0.004, 0, 0), 1.0])
			g.loft(rs, 4, {"col": Color(0.16, 0.12, 0.09), "pat": Garb.P_BARE, "w": hf})


## 턱수염. ln = 길이
func _beard(ln: float, wd: float) -> void:
	var hf := func(_p, _a, _r): return HW
	var z := 0.086
	var rings := [Garb.hoop(1.606, z - 0.012, 0.030, 0.026, 0.02, 0.8), Garb.hoop(1.585, z - 0.004, wd + 0.012, 0.024, 0.03), Garb.hoop(1.560, z + 0.002, wd + 0.006, 0.022, 0.03), Garb.hoop(1.560 - ln * 0.5, z + 0.012, wd, 0.016, 0.022), Garb.hoop(1.560 - ln, z + 0.016, 0.003, 0.003, 0.003, 0.9)]
	g.loft(rings if g.q > 0 else [rings[0], rings[2], rings[4]], g.n3(5, 8, 14), {"col": W, "tint": 0.15, "pat": Garb.P_HAIRS, "w": hf, "us": 0.12})


## 쪽: at = 가운데
func _bun(at: Vector3, s: float) -> void:
	var hf := func(_p, _a, _r): return HW
	var rings := [Garb.hoop(at.y + 0.042 * s, at.z, 0.003, 0.003, 0.003, 0.9, at.x), Garb.hoop(at.y + 0.034 * s, at.z, 0.026 * s, 0.026 * s, 0.024 * s, 1.0, at.x), Garb.hoop(at.y + 0.008 * s, at.z, 0.045 * s, 0.040 * s, 0.040 * s, 1.1, at.x), Garb.hoop(at.y - 0.020 * s, at.z, 0.038 * s, 0.034 * s, 0.034 * s, 1.0, at.x), Garb.hoop(at.y - 0.038 * s, at.z, 0.014 * s, 0.014 * s, 0.014 * s, 0.7, at.x)]
	g.loft(rings if g.q > 0 else [rings[0], rings[2], rings[4]], g.n3(5, 9, 16), {"col": W, "tint": 0.15, "pat": Garb.P_HAIRS, "w": hf, "us": 0.26})
	if g.q == 0:
		return
	# 묶은 끈과 나무 비녀
	var y := at.y - 0.034 * s if at.y < 1.8 else at.y - 0.040 * s
	g.loft([Garb.hoop(y + 0.010, at.z + 0.004, 0.022 * s, 0.022 * s, 0.022 * s, 0.8, at.x), Garb.hoop(y + 0.006, at.z + 0.004, 0.030 * s, 0.028 * s, 0.028 * s, 1.0, at.x), Garb.hoop(y - 0.006, at.z + 0.004, 0.030 * s, 0.028 * s, 0.028 * s, 1.0, at.x), Garb.hoop(y - 0.010, at.z + 0.004, 0.020 * s, 0.020 * s, 0.020 * s, 0.7, at.x)], 9, {"col": W, "tint": ACC, "pat": Garb.P_CLOTH, "w": hf, "us": 0.2})
	var rod := []
	for t in [-1.0, -0.9, 0.9, 1.0]:
		var r := 0.0042 if absf(t) < 0.95 else 0.002
		rod.append([Vector3(at.x + t * 0.074 * s, at.y + 0.010 * s + t * 0.010, at.z), Vector3(0, 0, r), Vector3(0, r, 0), Vector3(0, -r, 0), 1.0])
	g.loft(rod, 5, {"col": Color(0.52, 0.38, 0.22), "pat": Garb.P_BARE, "w": hf})


## 머릿수건을 쓴 아낙: 이마 위에서 뒤통수까지 감싸고 목덜미에서 묶는다
func _scarfed() -> void:
	var hf := func(_p, _a, _r): return HW
	var lift := func(p: Vector3, a: float, _r):
		return p + Vector3(0, -0.080 * smoothstep(1.2, 3.0, absf(a)) * smoothstep(1.86, 1.74, p.y), 0)
	var rings := [Garb.hoop(1.750, -0.004, 0.1010, 0.1200, 0.1310, 0.6), Garb.hoop(1.752, -0.004, 0.1055, 0.1265, 0.1370), Garb.hoop(1.782, -0.007, 0.1070, 0.1235, 0.1400), Garb.hoop(1.812, -0.014, 0.1000, 0.1100, 0.1340), Garb.hoop(1.838, -0.028, 0.0810, 0.0840, 0.1130), Garb.hoop(1.857, -0.044, 0.0560, 0.0530, 0.0780), Garb.hoop(1.868, -0.056, 0.0270, 0.0250, 0.0380), Garb.hoop(1.870, -0.058, 0.001, 0.001, 0.001)]
	g.loft([rings[1], rings[3], rings[5], rings[7]] if g.q == 0 else rings, g.n3(7, 14, 24), {"col": W, "tint": ACC, "pat": Garb.P_CLOTH, "w": hf, "us": 0.66, "mod": lift, "fold": [5.0, 0.0, 0.0, 0.0, 0.02, 0.03, 0.03, 0.02, 0.0] if g.q > 0 else []})
	if g.q > 0:
		_knot(Vector3(0, 1.664, -0.146), 0.14)


## 아이 머리: 정수리 양옆에 뿔처럼 묶은 두 갈래(總角)
func _horns() -> void:
	var hf := func(_p, _a, _r): return HW
	for sx in [-1.0, 1.0]:
		var at := Vector3(sx * 0.060, 1.848, -0.022)
		var up := Vector3(sx * 0.42, 1.0, 0.0).normalized()
		var side := Vector3(1.0, -sx * 0.42, 0.0).normalized()
		var rs := []
		for e in [[-0.014, 0.020, 0.8], [0.006, 0.026, 1.0], [0.030, 0.036, 1.1], [0.054, 0.030, 1.0], [0.068, 0.010, 0.9], [0.070, 0.001, 0.9]]:
			rs.append([at + up * float(e[0]), side * float(e[1]), Vector3(0, 0, e[1]), Vector3(0, 0, -float(e[1])), e[2]])
		g.loft(rs if g.q > 0 else [rs[0], rs[2], rs[5]], g.n3(5, 8, 14), {"col": W, "tint": 0.15, "pat": Garb.P_HAIRS, "w": hf, "us": 0.2})
		if g.q > 0:
			g.loft([[at + up * 0.010, side * 0.025, Vector3(0, 0, 0.025), Vector3(0, 0, -0.025), 0.8], [at + up * 0.006, side * 0.032, Vector3(0, 0, 0.032), Vector3(0, 0, -0.032), 1.0], [at - up * 0.006, side * 0.031, Vector3(0, 0, 0.031), Vector3(0, 0, -0.031), 1.0], [at - up * 0.010, side * 0.022, Vector3(0, 0, 0.022), Vector3(0, 0, -0.022), 0.7]], 8, {"col": W, "tint": ACC, "pat": Garb.P_CLOTH, "w": hf, "us": 0.2})


# ------------------------------------------------------------------ 들고 가는 것
func _things(list: Array, old: bool) -> void:
	for id in list:
		var no: int = ["", "stick", "basket", "jar", "sack", "pole", "hoe", "bundle", "baby"].find(id)
		g.grp = 10.0 + no
		var start: int = (g.o["v"] as Array).size()
		var fix := Transform3D.IDENTITY
		match String(id):
			"stick":
				var at := _fist("walk", old, -1.0) if old else _fist("idle", false, -1.0)
				fix = _unpose("walk" if old else "idle", old, "DEF-hand.R")
				_stick(at)
			"basket", "jar":
				fix = _unpose("hold", old, "DEF-spine.003")
				var mid := (_fist("hold", old, -1.0) + _fist("hold", old, 1.0)) * 0.5
				if id == "basket":
					_basket(mid + Vector3(0, -0.075, 0.045))
				else:
					_jar(mid + Vector3(0, -0.150, 0.060))
			"sack":
				fix = _unpose("sack", false, "DEF-spine.003")
				_sack()
			"pole":
				fix = _unpose("load", false, "DEF-spine.003")
				_pole()
			"hoe":
				fix = _unpose("rest", false, "DEF-spine.003")
				_hoe()
			"bundle":
				_bundle()
			"baby":
				_baby()
		if fix != Transform3D.IDENTITY:
			for i in range(start, (g.o["v"] as Array).size()):
				g.o["v"][i] = fix * (g.o["v"][i] as Vector3)
				g.o["n"][i] = (fix.basis * (g.o["n"][i] as Vector3)).normalized()
	g.grp = 0.0


func _on(bones: Array) -> Callable:
	return func(_p, _a, _r): return bones


func _stick(at: Vector3) -> void:
	var w := _on([["DEF-hand.R", 1.0]])
	var foot := Vector3(at.x - 0.02, 0.0, at.z + 0.06)
	var rs := []
	for e in [[1.22, 0.004], [1.21, 0.017], [1.17, 0.019], [1.12, 0.013], [0.55, 0.012], [0.03, 0.010], [0.0, 0.004]]:
		var p := foot.lerp(at, e[0]) + Vector3(0.006 * sin(float(e[0]) * 9.0), 0, 0.006 * cos(float(e[0]) * 7.0))
		rs.append([p, Vector3(e[1], 0, 0), Vector3(0, 0, e[1]), Vector3(0, 0, -float(e[1])), 1.0])
	g.loft(rs if g.q > 0 else [rs[1], rs[5]], g.n3(4, 6, 10), {"col": WOODY.lightened(0.12), "pat": Garb.P_WOOD, "w": w, "us": 0.08})


## 대그릇에 담은 밥(簞食): at = 바닥의 가운데
func _basket(at: Vector3) -> void:
	var w := _on(BACK)
	var y := at.y
	g.loft([Garb.hoop(y, at.z, 0.120, 0.105, 0.105, 0.7, at.x), Garb.hoop(y + 0.05, at.z, 0.160, 0.140, 0.140, 1.0, at.x), Garb.hoop(y + 0.115, at.z, 0.178, 0.156, 0.156, 1.0, at.x), Garb.hoop(y + 0.130, at.z, 0.186, 0.164, 0.164, 1.1, at.x), Garb.hoop(y + 0.128, at.z, 0.166, 0.144, 0.144, 0.7, at.x), Garb.hoop(y + 0.095, at.z, 0.160, 0.138, 0.138, 0.5, at.x)], g.n3(7, 13, 22), {"col": WICKER, "pat": Garb.P_WRAPS, "w": w, "us": 0.9})
	if g.q == 0:
		g.loft([Garb.hoop(y + 0.170, at.z, 0.02, 0.02, 0.02, 1.0, at.x), Garb.hoop(y + 0.110, at.z, 0.150, 0.130, 0.130, 1.0, at.x)], 6, {"col": RICE, "pat": Garb.P_BARE, "w": w})
		return
	for q in [[0.0, 0.0, 0.0], [0.082, 0.0, 0.030], [-0.080, 0.0, 0.034], [0.044, 0.0, -0.072], [-0.046, 0.0, -0.070], [0.0, 0.052, 0.012], [0.004, 0.0, 0.088]]:
		var c := Vector3(at.x + float(q[0]), y + 0.120 + float(q[1]), at.z + float(q[2]))
		g.loft([Garb.hoop(c.y + 0.034, c.z, 0.001, 0.001, 0.001, 1.0, c.x), Garb.hoop(c.y + 0.026, c.z, 0.028, 0.028, 0.028, 1.0, c.x), Garb.hoop(c.y, c.z, 0.044, 0.044, 0.044, 0.96, c.x), Garb.hoop(c.y - 0.024, c.z, 0.030, 0.030, 0.030, 0.7, c.x)], 7, {"col": RICE, "pat": Garb.P_BARE, "w": w})


## 술과 물을 담은 질항아리(壺漿)
func _jar(at: Vector3) -> void:
	var w := _on(BACK)
	var y := at.y
	var rs := []
	for e in [[0.0, 0.070, 0.7], [0.03, 0.098, 0.9], [0.12, 0.145, 1.0], [0.21, 0.150, 1.08], [0.29, 0.112, 1.05], [0.325, 0.066, 0.9], [0.350, 0.062, 1.0], [0.368, 0.080, 1.1], [0.366, 0.056, 0.4]]:
		rs.append(Garb.hoop(y + float(e[0]), at.z, e[1], e[1], e[1], e[2], at.x))
	g.loft(rs if g.q > 0 else [rs[0], rs[3], rs[5], rs[7]], g.n3(7, 13, 22), {"col": CLAY, "pat": Garb.P_WOOD, "w": w, "us": 0.4})
	if g.q > 0:
		# 아가리를 덮은 천과 끈
		g.loft([Garb.hoop(y + 0.394, at.z, 0.001, 0.001, 0.001, 1.0, at.x), Garb.hoop(y + 0.388, at.z, 0.052, 0.052, 0.052, 1.0, at.x), Garb.hoop(y + 0.366, at.z, 0.084, 0.084, 0.084, 0.95, at.x), Garb.hoop(y + 0.336, at.z, 0.080, 0.080, 0.080, 0.8, at.x), Garb.hoop(y + 0.312, at.z, 0.102, 0.102, 0.102, 0.9, at.x)], 13, {"col": Color(0.72, 0.62, 0.46), "pat": Garb.P_CLOTH, "w": w, "us": 0.5, "fold": [6.0, 0.0, 0.0, 0.05, 0.04, 0.10]})


## 오른 어깨에 멘 곡식 자루(오른손으로 앞자락을 잡는다)
func _sack() -> void:
	var w := _on(BACK)
	var c := _yoke("sack") + Vector3(-0.085, 0.150, -0.02)
	var rs := []
	# 앞에서 뒤로: 어깨에 얹힌 데가 눌리고 양 끝이 처진다
	for e in [[0.400, -0.052, 0.004, 0.004, 0.7], [0.384, -0.050, 0.086, 0.078, 0.85], [0.310, -0.026, 0.146, 0.136, 0.98], [0.160, 0.002, 0.174, 0.162, 1.03], [0.0, 0.010, 0.178, 0.160, 1.0], [-0.170, -0.004, 0.176, 0.166, 1.0], [-0.310, -0.034, 0.148, 0.140, 0.95], [-0.386, -0.056, 0.062, 0.056, 0.85], [-0.412, -0.060, 0.052, 0.046, 1.0], [-0.466, -0.078, 0.084, 0.062, 1.0], [-0.470, -0.078, 0.004, 0.004, 0.5]]:
		rs.append([c + Vector3(0, e[1], e[0]), Vector3(e[2], 0, 0), Vector3(0, e[3], 0), Vector3(0, -float(e[3]) * 0.92, 0), e[4]])
	g.loft(rs if g.q > 0 else [rs[0], rs[2], rs[4], rs[6], rs[10]], g.n3(7, 12, 20), {"col": Color(0.66, 0.56, 0.40), "pat": Garb.P_CLOTH, "w": w, "us": 1.0, "fold": [4.0, 0.0, 0.06, 0.03, 0.02, 0.02, 0.02, 0.04, 0.10, 0.10, 0.10, 0.0] if g.q > 0 else []})
	if g.q > 0:
		g.loft([[c + Vector3(0, -0.057, -0.384), Vector3(0.068, 0, 0), Vector3(0, 0.062, 0), Vector3(0, -0.060, 0), 1.0], [c + Vector3(0, -0.059, -0.410), Vector3(0.066, 0, 0), Vector3(0, 0.060, 0), Vector3(0, -0.058, 0), 1.0]], 8, {"col": Color(0.36, 0.27, 0.16), "pat": Garb.P_BARE, "w": w})


## 어깨에 멘 멜대와 앞뒤의 광주리
func _pole() -> void:
	var w := _on(BACK)
	var at := _yoke("load")
	var y := at.y + 0.012
	var x := at.x
	var rs := []
	for i in 7:
		var t := float(i) / 6.0 * 2.0 - 1.0
		rs.append([Vector3(x, y - 0.085 * t * t, at.z + t * 0.98), Vector3(0.020 - 0.006 * absf(t), 0, 0), Vector3(0, 0.014, 0), Vector3(0, -0.014, 0), 1.0])
	g.loft(rs if g.q > 0 else [rs[0], rs[3], rs[6]], g.n3(4, 6, 10), {"col": Color(0.52, 0.41, 0.24), "pat": Garb.P_WOOD, "w": w, "us": 0.1})
	for sz in [-1.0, 1.0]:
		var top := Vector3(x, y - 0.080, at.z + sz * 0.94)
		var b := Vector3(x, 0.46, top.z)
		var h := 0.30
		for a in 3:
			var d := Vector3(sin(a * TAU / 3.0), 0, cos(a * TAU / 3.0)) * 0.205
			g.loft([[top, Vector3(0.006, 0, 0), Vector3(0, 0, 0.006), Vector3(0, 0, -0.006), 1.0], [b + d + Vector3(0, h, 0), Vector3(0.006, 0, 0), Vector3(0, 0, 0.006), Vector3(0, 0, -0.006), 1.0]], 3 if g.q == 0 else 4, {"col": Color(0.42, 0.33, 0.20), "pat": Garb.P_BARE, "w": w})
		g.loft([Garb.hoop(b.y, b.z, 0.135, 0.135, 0.135, 0.7, b.x), Garb.hoop(b.y + 0.09, b.z, 0.196, 0.196, 0.196, 1.0, b.x), Garb.hoop(b.y + 0.24, b.z, 0.212, 0.212, 0.212, 1.0, b.x), Garb.hoop(b.y + h, b.z, 0.222, 0.222, 0.222, 1.1, b.x), Garb.hoop(b.y + h - 0.02, b.z, 0.196, 0.196, 0.196, 0.5, b.x)], g.n3(7, 13, 22), {"col": WICKER, "pat": Garb.P_WRAPS, "w": w, "us": 1.1})
		# 수북이 담은 것: 앞은 곡식, 뒤는 푸성귀
		g.loft([Garb.hoop(b.y + h + 0.095, b.z, 0.004, 0.004, 0.004, 1.05, b.x), Garb.hoop(b.y + h + 0.070, b.z, 0.095, 0.095, 0.095, 1.0, b.x), Garb.hoop(b.y + h - 0.012, b.z, 0.204, 0.204, 0.204, 0.8, b.x)], g.n3(6, 11, 18), {"col": Color(0.74, 0.60, 0.32) if sz > 0.0 else Color(0.30, 0.38, 0.19), "pat": Garb.P_CLOTH, "w": w, "us": 0.8, "fold": [7.0, 0.0, 0.08, 0.03]})


## 어깨에 멘 괭이: 오른손에서 어깨 너머로
func _hoe() -> void:
	var w := _on(BACK)
	var over := _yoke("rest") + Vector3(0, 0.014, 0)
	var hand := over + Vector3(-0.030, -0.344, 0.300)
	var t := (over - hand).normalized()
	var a := hand - t * 0.36
	var b := over + t * 0.70
	var u := t.cross(Vector3.RIGHT).normalized()
	g.loft([[a, Vector3(0.015, 0, 0), u * 0.015, u * -0.015, 1.0], [b, Vector3(0.014, 0, 0), u * 0.014, u * -0.014, 1.0]], g.n3(4, 6, 10), {"col": WOODY.lightened(0.15), "pat": Garb.P_WOOD, "w": w, "us": 0.09})
	var h := b - t * 0.05
	var dn := -u if u.y > 0.0 else u
	g.loft([[h - dn * 0.035, Vector3(0.032, 0, 0), t * 0.022, t * -0.022, 1.0], [h + dn * 0.02, Vector3(0.050, 0, 0), t * 0.017, t * -0.017, 1.0], [h + dn * 0.17 - t * 0.03, Vector3(0.080, 0, 0), t * 0.008, t * -0.008, 1.15], [h + dn * 0.225 - t * 0.045, Vector3(0.086, 0, 0), t * 0.002, t * -0.002, 1.5]], g.n3(4, 8, 12), {"col": Color(0.24, 0.23, 0.22), "pat": Garb.P_BARE, "w": w})


## 피난 보따리: 등에 비스듬히 메고 가슴에서 묶었다
func _bundle() -> void:
	var w := _on(BACK)
	var c := Vector3(0.0, 1.265, -0.250)
	g.loft([Garb.hoop(c.y + 0.165, c.z + 0.035, 0.004, 0.004, 0.004, 0.9), Garb.hoop(c.y + 0.140, c.z + 0.020, 0.105, 0.070, 0.070), Garb.hoop(c.y + 0.045, c.z, 0.195, 0.125, 0.125, 1.05), Garb.hoop(c.y - 0.075, c.z, 0.200, 0.128, 0.135), Garb.hoop(c.y - 0.160, c.z + 0.020, 0.105, 0.075, 0.080, 0.85), Garb.hoop(c.y - 0.178, c.z + 0.025, 0.004, 0.004, 0.004, 0.7)], g.n3(7, 13, 22), {"col": W, "tint": ACC, "pat": Garb.P_CLOTH, "w": w, "us": 1.0, "fold": [4.0, 0.0, 0.10, 0.04, 0.02, 0.08, 0.0] if g.q > 0 else []})
	_strap(W.darkened(0.10), ACC)


func _strap(col: Color, tint: float) -> void:
	if g.q == 0:
		return
	var w := func(p: Vector3, _a, _r): return Garb.w_torso(p)
	for sx in [-1.0, 1.0]:
		var rs := []
		for p in [Vector3(sx * 0.115, 1.400, -0.175), Vector3(sx * 0.118, 1.492, -0.060), Vector3(sx * 0.105, 1.440, 0.090), Vector3(sx * 0.050, 1.330, 0.146), Vector3(0.0, 1.262, 0.158)]:
			rs.append(p)
		var rings := []
		for i in rs.size():
			var t: Vector3 = (rs[mini(i + 1, rs.size() - 1)] - rs[maxi(0, i - 1)]).normalized()
			var out := Vector3((rs[i] as Vector3).x * 0.4, 0.25 if i < 2 else 0.05, (rs[i] as Vector3).z + 0.02).normalized()
			var side := t.cross(out).normalized()
			rings.append([rs[i], side * 0.026, out * 0.010, out * -0.006, 1.0])
		g.loft(rings, 6, {"col": col, "tint": tint, "pat": Garb.P_CLOTH, "w": w, "us": 0.1})


## 포대기로 업은 아기
func _baby() -> void:
	var w := _on(BACK)
	var c := Vector3(0.0, 1.300, -0.215)
	g.loft([Garb.hoop(c.y + 0.115, c.z - 0.010, 0.060, 0.050, 0.055, 0.8), Garb.hoop(c.y + 0.090, c.z - 0.010, 0.095, 0.078, 0.085), Garb.hoop(c.y - 0.020, c.z, 0.150, 0.110, 0.120, 1.05), Garb.hoop(c.y - 0.130, c.z + 0.010, 0.155, 0.110, 0.120), Garb.hoop(c.y - 0.215, c.z + 0.040, 0.090, 0.070, 0.080, 0.8), Garb.hoop(c.y - 0.228, c.z + 0.045, 0.004, 0.004, 0.004, 0.6)], g.n3(7, 13, 22), {"col": W, "tint": ACC, "pat": Garb.P_CLOTH, "w": w, "us": 0.9, "fold": [5.0, 0.0, 0.03, 0.03, 0.03, 0.06, 0.0] if g.q > 0 else []})
	var h := Vector3(0.018, 1.462, -0.225)
	g.loft([Garb.hoop(h.y + 0.080, h.z, 0.001, 0.001, 0.001, 1.0, h.x), Garb.hoop(h.y + 0.066, h.z, 0.044, 0.046, 0.046, 1.0, h.x), Garb.hoop(h.y + 0.020, h.z, 0.074, 0.076, 0.078, 1.0, h.x), Garb.hoop(h.y - 0.030, h.z, 0.066, 0.068, 0.066, 0.95, h.x), Garb.hoop(h.y - 0.066, h.z, 0.036, 0.040, 0.036, 0.7, h.x)], g.n3(6, 10, 16), {"col": Mannequin.SKIN.lightened(0.05), "pat": Garb.P_BARE, "w": w})
	if g.q > 0:
		g.loft([Garb.hoop(h.y + 0.090, h.z - 0.004, 0.001, 0.001, 0.001, 1.0, h.x), Garb.hoop(h.y + 0.074, h.z - 0.004, 0.047, 0.050, 0.050, 1.0, h.x), Garb.hoop(h.y + 0.030, h.z - 0.006, 0.079, 0.080, 0.084, 1.0, h.x), Garb.hoop(h.y + 0.022, h.z - 0.006, 0.074, 0.074, 0.080, 0.6, h.x)], 10, {"col": W, "tint": 0.15, "pat": Garb.P_HAIRS, "w": w, "us": 0.3})
	_strap(W.darkened(0.06), ACC)
