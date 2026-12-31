extends Node3D
## 사람 인형: 관절(Node3D) 자세를 코드로 바꾸고, 그 자세를 사람 모델(UAL 마네킹, CC0) 뼈대에 옮겨 그린다.
## 관절 노드는 보이지 않는 '움직임 틀'이고, 보이는 몸은 Skeleton3D + 옷 입힌 스킨 메시(src/render/mannequin.gd).
## 앞이 +Z, 인물의 오른쪽이 -X. 회전 규칙: 팔다리 x+ = 뒤로, 몸통 x+ = 앞으로 숙임,
## 오른쪽 팔다리 z- = 바깥으로, 왼쪽 z+ = 바깥으로, y+ = 인물의 왼쪽으로 돌림.

const Mannequin = preload("res://src/render/mannequin.gd")
const Face3D = preload("res://src/render/face3d.gd")
const Ribbon = preload("res://src/render/ribbon.gd")
const InkLine = preload("res://src/render/inkline.gd")
const Cape = preload("res://src/render/cape.gd")
const Drape = preload("res://src/render/drape.gd")
const Lady = preload("res://src/render/lady.gd")
const Regalia = preload("res://src/render/regalia.gd")
const Garb = preload("res://src/render/garb.gd")
const Gear = preload("res://src/render/gear.gd")
const Wardrobe = preload("res://src/render/wardrobe.gd")
const Banner = preload("res://src/render/banner.gd")
const Vigor = preload("res://src/hero/vigor.gd")
const Arms = preload("res://src/render/arms.gd")

const PALM := Vector3(-0.022, 0.07, 0.0)   # 손목에서 주먹 한가운데까지(손 뼈 기준)
const JOINTS := ["hips", "torso", "head", "arm_r", "elbow_r", "wrist_r", "arm_l", "elbow_l", "wrist_l", "leg_r", "knee_r", "leg_l", "knee_l"]

var j := {}
var vigor := Vigor.new()        # 숨 · 쏠림 · 눌림 · 쉬는 자세(vigor.gd)
var hips_base := 0.95
var hips_y := 0.0
var cape: MeshInstance3D = null       # 망토(cape.gd). 몸을 따라 끌려오며 나부낀다
var sword_tip: Node3D
var sword_base: Node3D
var left_tip: Node3D = null    # 쌍검의 왼손 칼
var left_base: Node3D = null
var ribbons: Array = []
var drape: Drape = null                # 긴 치마와 넓은 소매(책사 · 우희)
var flag: MeshInstance3D = null       # 책사의 명령 깃발(천). 자루가 기울어도 바람 쪽으로 날린다
var body_mat: ShaderMaterial
var _body_mi: MeshInstance3D
var _xray: ShaderMaterial
var spot: MeshInstance3D = null        # 발밑의 접지 그늘. 말을 타면 말의 그늘이 대신한다(saddle.gd)
var arms_mat: ShaderMaterial          # 손에 쥔 무기의 재질
var arm_kind := "sword"               # 쥔 무기의 종류(arms.gd)
var arm_art: Array = []               # 그 가운데 보물
var buckler: Node3D = null            # 왼팔의 방패
var inked := false                    # 수묵담채로 칠한 몸(brushed)
var _grips := {}                      # "R" · "L": 손아귀의 자리
var _trim := Color.WHITE
var _hide := Color("#7d1f25")         # 방패의 바탕(편의 색)
var skel: Skeleton3D
var _cur := {}
var _flash := 0.0
var face_mat: ShaderMaterial          # 입체 얼굴(초상)의 재질. 없으면 null
var _b := {}    # 뼈 이름 → 번호
var _g0 := {}   # 뼈 번호 → 인형이 차렷 자세(관절 회전 0)일 때의 전역 회전
var _hips_rest := Vector3.ZERO
var _root_basis := Basis()   # 맨 아래 'root' 뼈의 쉬는 회전(눕혀져 있음 — 엉덩이 높이를 더할 때 이 축으로 바꿔야 함)
## 두 손으로 쥐는 긴 무기(극). 자세에 "grip"(오른손이 쥐는 곳)·"aim"(날이 향하는 쪽)이 있으면 두 팔이 그 자루를 따라가고,
## 없으면 오른팔은 관절 자세대로 두고 왼손만 자루를 찾아 쥔다. 둘 다 가슴(두 어깨 사이) 기준:
## grip = 미터(x+ 왼쪽, y+ 위, z+ 앞), aim = 라디안(x 위로 든 각, y 왼쪽으로 돌린 각), off = 왼손이 쥐는 곳(날 쪽 +), lh = 왼손으로 쥐는 정도
const POLE_KEYS := ["grip", "aim"]
var two_hand := false
var _pole := 0.0
var _off := 0.45
var _left := 1.0
var _want_off := 0.45
var _want_left := 1.0


## look: {"cloth": 색, "armor": 색, "trim": 색, "cape": 색 또는 null, "cap": true/false, "weapon": 무기의 종류(arms.gd. "flag" = 명령 깃발, "glyph" = 천에 쓴 글자), "arts": 손에 쥔 보물}
func build(look: Dictionary) -> void:
	var cloth: Color = look.get("cloth", Game.HAN)
	var armor: Color = look.get("armor", Color(0.1, 0.09, 0.08))
	var trim: Color = look.get("trim", Game.GOLD)
	var hips := _joint("hips", self, Vector3(0, hips_base, 0))
	var torso := _joint("torso", hips, Vector3(0, 0.04, 0))
	_joint("head", torso, Vector3(0, 0.64, 0))
	for side in ["r", "l"]:
		var sx := -1.0 if side == "r" else 1.0
		var arm := _joint("arm_" + side, torso, Vector3(sx * 0.31, 0.5, 0))
		var elbow := _joint("elbow_" + side, arm, Vector3(0, -0.31, 0))
		_joint("wrist_" + side, elbow, Vector3(0, -0.3, 0))
	for side in ["r", "l"]:
		var sx := -1.0 if side == "r" else 1.0
		var leg := _joint("leg_" + side, hips, Vector3(sx * 0.12, -0.04, 0))
		_joint("knee_" + side, leg, Vector3(0, -0.43, 0))
	vigor.setup(String(look.get("face", "")), String(look.get("weapon", "sword")))
	var cape_col = look.get("cape", cloth)
	_make_body(cloth, armor, trim, look, cape_col)
	if not look.has("mesh"):
		# 발밑의 접지 그늘(contact.gdshader)
		spot = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(1.45, 1.35)
		spot.mesh = pm
		var sm := ShaderMaterial.new()
		sm.shader = load("res://src/render/contact.gdshader")
		sm.set_shader_parameter("crowd", 0.0)
		sm.render_priority = 1
		spot.material_override = sm
		spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(spot, false, Node.INTERNAL_MODE_BACK)
	if cape_col != null and look.has("mesh"):
		# 그림자극의 인형: 드리운 모양 그대로(재질을 통째로 바꿔 칠하므로 나부끼지 않는다)
		cape = MeshInstance3D.new()
		cape.mesh = Cape.still()
		torso.add_child(cape)
		cape.position = Vector3(0, -(hips_base + 0.04), 0)
	elif cape_col != null:
		cape = Cape.new()
		add_child(cape)
		cape.setup(skel, cape_col, trim, look.get("main", false), "" if inked else Wardrobe.crest(String(look.get("face", ""))), carved_body(look) != "")          # 붓으로 칠한 사람은 등에 글자 없이 농담만
		if inked:
			cape.mat.set_shader_parameter("brushed", 1.0)
			cape.mat.set_shader_parameter("cape_ink", load("res://assets/bodies/cape_ink.png"))
		cape.mat.set_shader_parameter("torn", float(look.get("torn", 0.55)))          # 싸움터를 돌아다닌 만큼 끝이 해졌다
		if look.has("lining"):
			cape.mat.set_shader_parameter("lining", look["lining"])
	if not look.has("mesh") and DisplayServer.get_name() != "headless" and (look.get("lady", false) or look.get("long", false)):
		drape = Drape.new()
		if look.get("lady", false):
			drape.setup(skel, body_mat, Lady.CUT, Lady.SHANKS)
		else:
			drape.setup(skel, body_mat, Regalia.GOWN, Regalia.LEGS)
	if look.get("lady", false):
		# 허리 뒤의 띠 자락 둘, 묶어 내린 머리와 머리끈, 칼에 맨 붉은 술
		var waist := _pin("DEF-hips", Lady.BACK_KNOT)
		for sx in [-1.0, 1.0]:
			_ribbon(waist, look["sash"], 0.94 if sx < 0.0 else 0.78, 0.105, {"off": Vector3(sx * 0.020, -0.004, -0.006), "wall": drape})
		var nape := _pin("DEF-head", Lady.NAPE)
		_ribbon(nape, look["hair"], 0.66, 0.040, {"off": Vector3(0, -0.010, -0.004), "back": torso, "hug": 0.020, "n": 10, "hair": true, "fall": 7.5, "airy": 0.35, "tie": look["ribbon"]})
		for sx in [-1.0, 1.0]:
			_ribbon(nape, look["ribbon"], 0.46 if sx < 0.0 else 0.38, 0.030, {"off": Vector3(sx * 0.020, 0.0, -0.030), "back": torso, "hug": 0.074, "n": 8, "taper": 1.3})
		for b in ([sword_base, left_base] if left_base != null else []):
			_ribbon(b, Color("#a5202a"), 0.55, 0.045, {"off": Vector3(0, 0, -0.12), "n": 8, "taper": 1.5, "airy": 0.6})
	for jn in JOINTS:
		_cur[jn] = Vector3.ZERO
	_cur["grip"] = Vector3(-0.22, -0.4, 0.1)
	_cur["aim"] = Vector3.ZERO
	if look.get("weapon", "") == "flag":
		_make_flag(String(look.get("glyph", "令")), look.get("flag", Game.HAN))
	_drive()


func _joint(name: String, parent: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.position = at
	parent.add_child(n)
	j[name] = n
	return n


## 블렌더로 빚어 구운 몸이 있으면 그 자리(assets/bodies/이름), 없으면 "". --old-body: 앞의 몸으로(견주어 볼 때)
func carved_body(look: Dictionary) -> String:
	var at := "res://assets/bodies/" + String(look.get("face", ""))
	return at if bool(look.get("main", false)) and not look.has("mesh") and not "--old-body" in OS.get_cmdline_user_args() and ResourceLoader.exists(at + ".res") else ""


## 수묵담채로 칠하는 몸인가(붓선을 구운 사람 — brush.gdshaderinc). --no-brush: 앞의 빛으로(견주어 볼 때)
func brushed(look: Dictionary) -> bool:
	var at := carved_body(look)
	return at != "" and ResourceLoader.exists(at + "_ink.png") and not "--no-brush" in OS.get_cmdline_user_args()


## 몸을 지을 때 쓰는 모습(look에 갑옷 · 얼굴의 값을 채운 것). 블렌더로 빚는 도구도 같은 것을 씀
func body_look(look: Dictionary) -> Dictionary:
	var face_id := String(look.get("face", ""))
	var cloth: Color = look.get("cloth", Game.HAN)
	var bl := look.duplicate()
	bl.merge({"cloth": cloth, "armor": look.get("armor", Color(0.1, 0.09, 0.08)), "trim": look.get("trim", Game.GOLD), "tint": 0.0, "armored": true, "cape": look.get("cape", cloth),
		"scabbard": not String(look.get("weapon", "sword")) in ["twin", "flag", "none", ""], "head": "crest" if look.get("cap", true) else "bun", "robe": 1.0})
	if Face3D.has(face_id):
		bl["face3d"] = true
		bl["skin"] = Face3D.skin(face_id)
		bl["chin"] = Face3D.chin(face_id)
	return bl


func _make_body(cloth: Color, armor: Color, trim: Color, look: Dictionary, cape_col) -> void:
	var face_id := String(look.get("face", ""))
	var carved := carved_body(look)
	skel = Mannequin.make_skeleton()
	add_child(skel)
	var mi := MeshInstance3D.new()
	# "mesh": 이미 만든 몸을 같이 쓰기(그림자극처럼 색이 필요 없을 때)
	if look.has("mesh"):
		mi.mesh = look["mesh"]
	else:
		var bl := body_look(look)
		mi.mesh = load(carved + ".res") if carved != "" else Mannequin.body_mesh(bl)
	mi.skin = Mannequin.skin()
	skel.add_child(mi)
	_body_mi = mi
	mi.skeleton = NodePath("..")
	body_mat = ShaderMaterial.new()
	body_mat.shader = load("res://src/render/body.gdshader")
	body_mat.set_shader_parameter("team_col", cloth)
	if carved != "":
		body_mat.set_shader_parameter("baked", true)
		body_mat.set_shader_parameter("bake_nrm", load(carved + "_nrm.png"))
		body_mat.set_shader_parameter("bake_mix", load(carved + "_mix.png"))
		if brushed(look):
			body_mat.set_shader_parameter("brushed", 1.0)
			body_mat.set_shader_parameter("bake_ink", load(carved + "_ink.png"))
			body_mat.next_pass = InkLine.brush()
			inked = true
	if look.has("hair"):
		body_mat.set_shader_parameter("hair_col", look["hair"])
	if Face3D.has(face_id):
		body_mat.set_shader_parameter("skin_col", Face3D.skin(face_id))
	body_mat.set_shader_parameter("cord_col", trim)
	body_mat.set_shader_parameter("collar_col", look.get("hem", Color(String((look.get("wear", {}) as Dictionary).get("collar", "#7d1f25")))))
	if look.has("cord"):
		body_mat.set_shader_parameter("cord_dye", look["cord"])          # 쇳조각을 엮은 끈의 물감(붓으로 칠하는 몸)
	if bool(look.get("armored", true)) and look.has("wear"):
		body_mat.set_shader_parameter("sewn", 1.0)          # 옷단과 소맷부리의 금실 구름무늬
	mi.material_override = body_mat
	var grest: Array = Mannequin.data()["grest"]
	if Face3D.has(face_id) and not look.has("mesh"):
		face_mat = Face3D.attach(skel, face_id, grest[Mannequin.bone("DEF-head")],
			look.get("hair", Color(0.10, 0.095, 0.09)), float((look.get("wear", {}) as Dictionary).get("jaw", 0.0)) > 0.0)
		if brushed(look):
			face_mat.set_shader_parameter("brushed", 1.0)
			var plate := "res://assets/faces/%s_front.webp" % face_id
			if ResourceLoader.exists(plate):
				for m in [face_mat, body_mat]:
					m.set_shader_parameter("front_face", load(plate))
					m.set_shader_parameter("front_k", 1.0)
					if not Face3D.ear(face_id).is_empty():
						m.set_shader_parameter("front_side", Vector3(Face3D.ear(face_id)[0], Face3D.ear(face_id)[1], Face3D.ear(face_id)[5]))
						m.set_shader_parameter("front_burn", float(Face3D.ear(face_id)[6]))
					m.set_shader_parameter("skin_col", Face3D.front_skin(face_id))
	for i in skel.get_bone_count():
		_b[skel.get_bone_name(i)] = i
	for bn in _b:
		var i: int = _b[bn]
		var g: Basis = (grest[i] as Transform3D).basis
		if bn.ends_with(".R") and (bn.contains("arm") or bn.contains("hand")):
			g = Mannequin.ARM_DOWN_R * g
		elif bn.ends_with(".L") and (bn.contains("arm") or bn.contains("hand")):
			g = Mannequin.ARM_DOWN_L * g
		_g0[i] = g
	if look.get("lady", false):
		# 어깨가 좁은 만큼 팔을 안으로 들인다
		for side in ["R", "L"]:
			var i: int = _b["DEF-upper_arm." + side]
			var inward := Vector3(Lady.SLIM_ARM * (1.0 if side == "R" else -1.0), 0, 0)
			skel.set_bone_pose_position(i, skel.get_bone_rest(i).origin + (grest[skel.get_bone_parent(i)] as Transform3D).basis.inverse() * inward)
	_hips_rest = skel.get_bone_rest(_b["DEF-hips"]).origin
	_root_basis = (grest[_b["root"]] as Transform3D).basis
	_make_fists(look.get("curl", Vector2(1.0, 0.92)))
	# 무기는 오른손 뼈에 붙인다. 붙인 자리의 회전은 '팔을 내린 손'의 역회전이라 칼날 방향이 예전 손목 관절과 같다.
	for side in ["R", "L"]:
		var ba := BoneAttachment3D.new()
		ba.bone_name = "DEF-hand." + side
		skel.add_child(ba)
		var grip := Node3D.new()
		grip.transform = Transform3D((_g0[_b["DEF-hand." + side]] as Basis).inverse(), PALM if side == "R" else Vector3(-PALM.x, PALM.y, PALM.z))
		ba.add_child(grip)
		_grips[side] = grip
	_trim = trim
	_hide = cloth
	rearm(String(look.get("weapon", "sword")), look.get("arts", []))


## 무기를 바꿔 쥔다(일기토에서 자루를 놓치고 허리의 검을 뽑을 때도). kind = arms.gd의 종류, art = 그 가운데 보물
func rearm(kind: String, art: Array = []) -> void:
	for n in [sword_base, left_base, buckler]:
		if n != null and is_instance_valid(n):
			n.get_parent().remove_child(n)
			n.queue_free()
	left_base = null
	left_tip = null
	buckler = null
	_roll = 0.0
	_tip_was = Vector3.INF
	arm_kind = kind
	arm_art = art.duplicate()
	two_hand = kind == "flag" or Arms.long(kind)
	_weapon(_grips["R"], kind, _trim)
	if kind == "twin":
		var rb := sword_base
		var rt := sword_tip
		_weapon(_grips["L"], kind, _trim, false)
		left_base = sword_base
		left_tip = sword_tip
		sword_base = rb
		sword_tip = rt
	elif kind == "shield":
		buckler = Arms.buckler(arm_art, _hide, SHIELD_AT)
		(buckler as MeshInstance3D).material_override = arms_mat
		_pin_to(buckler, "DEF-forearm.L")


## 방패를 멘 자리: 아래팔의 바깥(팔을 옆으로 뻗은 쉬는 자세의 좌표). X 옆 · Z 위 · Y 바깥
const SHIELD_AT := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)), Vector3(0.600, 1.500, -0.060))


## 쉬는 자세의 좌표로 지은 것을 뼈에 매단다
func _pin_to(what: Node3D, bone: String) -> void:
	var n := _pin(bone, Vector3.ZERO)
	n.add_child(what)


## 뼈를 따라다니는 자리. rest = 쉬는 자세의 자리
func _pin(bone: String, rest: Vector3) -> Node3D:
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	skel.add_child(ba)
	var n := Node3D.new()
	n.transform = (Mannequin.data()["grest"][Mannequin.bone(bone)] as Transform3D).affine_inverse() * Transform3D(Basis(), rest)
	ba.add_child(n)
	return n


## 비단 띠를 단다: at = 매단 관절
func _ribbon(at: Node3D, col: Color, len_m: float, width_m: float, more := {}) -> void:
	var r := Ribbon.new()
	r.setup(at, col, len_m, width_m, more)
	add_child(r)
	if inked:
		(r.material_override as ShaderMaterial).set_shader_parameter("brushed", 1.0)
	ribbons.append(r)


## 말아 쥔 손가락 위로 접히는 엄지의 세 마디가 향하는 쪽(두 팔을 벌린 왼손: x 손끝 · y 손등 · z 앞)
const THUMB := [Vector3(0.72, -0.62, 0.32), Vector3(0.74, -0.66, -0.12), Vector3(0.60, -0.10, -0.79)]
const THUMB_REST := [Vector3(0.80, -0.52, 0.22), Vector3(0.80, -0.60, -0.08), Vector3(0.66, -0.72, -0.20)]          # 힘을 뺀 손: 집게손가락 옆에 붙는다
const LOOSE := [0.74, 0.90, 1.04, 1.18]          # 느슨한 손은 새끼손가락 쪽이 더 말린다


## 손가락을 말아 주먹을 쥔다(오른손은 무기를 쥐게 더 세게). 엄지는 그 위로 접는다
func _make_fists(curl := Vector2(1.0, 0.92)) -> void:
	var grest: Array = Mannequin.data()["grest"]
	for side in ["R", "L"]:
		var sgn := 1.0 if side == "R" else -1.0
		var c := curl.x if side == "R" else curl.y
		for seg in [1, 2, 3]:
			var bn := "DEF-thumb.0%d.%s" % [seg, side]
			if not _b.has(bn):
				continue
			var i: int = _b[bn]
			var p := skel.get_bone_parent(i)
			var turn := func(b: int, s: int) -> Basis:
				if s < 1:
					return (grest[b] as Transform3D).basis
				var was: Vector3 = (grest[b] as Transform3D).basis.y.normalized()
				var to := (THUMB_REST[s - 1] as Vector3).normalized().slerp((THUMB[s - 1] as Vector3).normalized(), smoothstep(0.60, 0.95, c))
				to = was.slerp(Vector3(to.x * -sgn, to.y, to.z), smoothstep(0.15, 0.60, c))
				return Basis(Quaternion(was, to)) * (grest[b] as Transform3D).basis
			skel.set_bone_pose_rotation(i, ((turn.call(p, seg - 1) as Basis).inverse() * (turn.call(i, seg) as Basis)).get_rotation_quaternion())
		for f in 4:
			var fing: String = ["f_index", "f_middle", "f_ring", "f_pinky"][f]
			for seg in [1, 2, 3]:
				var bn := "DEF-%s.0%d.%s" % [fing, seg, side]
				if not _b.has(bn):
					continue
				var i: int = _b[bn]
				var p := skel.get_bone_parent(i)
				var th := (1.25 if seg < 3 else 0.9) * c * lerpf(LOOSE[f], 1.0, smoothstep(0.6, 0.95, c))
				var dr := Basis(Vector3(0, 0, 1), th * sgn)
				var local := (grest[p] as Transform3D).basis.inverse() * dr * (grest[i] as Transform3D).basis
				skel.set_bone_pose_rotation(i, local.get_rotation_quaternion())


## 무기: +Z가 날 쪽, 손아귀가 원점. sword_base · sword_tip은 칼 궤적과 맞는 자리가 읽는다
func _weapon(grip: Node3D, kind: String, trim: Color, relic := true) -> void:
	sword_base = Node3D.new()
	grip.add_child(sword_base)
	sword_tip = Node3D.new()
	sword_base.add_child(sword_tip)
	if kind == "none":
		sword_tip.position = Vector3(0, 0, 0.3)
		return
	var made: Dictionary = Arms.forge(kind, arm_art if relic else [], trim)
	sword_tip.position = Vector3(0, 0, made.tip)
	if arms_mat == null:
		arms_mat = ShaderMaterial.new()
		arms_mat.shader = load("res://src/render/body.gdshader")
		arms_mat.set_shader_parameter("cord_col", trim)
		if inked:
			arms_mat.set_shader_parameter("brushed", 1.0)
	var mi := MeshInstance3D.new()
	mi.mesh = made.mesh
	mi.material_override = arms_mat
	sword_base.add_child(mi)
	if inked:
		InkLine.round_off(mi)


const FLAG_W := 1.02
const FLAG_H := 0.74

func _make_flag(glyph: String, c: Color) -> void:
	flag = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(FLAG_W, FLAG_H)
	pm.subdivide_width = 14
	pm.subdivide_depth = 5
	pm.orientation = PlaneMesh.FACE_Z
	pm.center_offset = Vector3(FLAG_W * 0.5, 0, 0)
	flag.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = load("res://src/render/wit_flag.gdshader")
	m.set_shader_parameter("col", c)
	m.set_shader_parameter("glyph", Banner.glyph(self, glyph))
	flag.material_override = m
	flag.top_level = true
	add_child(flag)


## 한 바퀴 넘게 돌린 자루의 방향을 한 바퀴 안으로 되돌린다(겉모습은 그대로)
func unwind() -> void:
	var a: Vector3 = _cur["aim"]
	_cur["aim"] = Vector3(a.x, wrapf(a.y, -PI, PI), a.z)


## 천은 자루에 매인 채 바람(-X 쪽)으로 날리고, 자루가 눕는 만큼 아래로 처진다
func _flag_tick() -> void:
	if flag == null or not is_inside_tree() or sword_base == null:
		return
	var b := sword_base.global_transform
	var up := b.basis.z.normalized()
	var lean := 1.0 - clampf(absf(up.y), 0.0, 1.0)
	var out := (Vector3(-0.94, 0.02, 0.34) * (1.0 - lean) + Vector3(0, -1, 0) * lean)
	out = (out - up * out.dot(up)).normalized()
	var k := b.basis.get_scale().x
	flag.global_transform = Transform3D(Basis(out, up, out.cross(up)).scaled(Vector3.ONE * k), b * Vector3(0, 0, 1.62))


## 자세 적용: pose는 관절 이름 → Vector3(라디안), "hips_y"는 높이. rate가 0이면 바로.
func apply(pose: Dictionary, rate: float, delta: float) -> void:
	var k := 1.0 if rate <= 0.0 else 1.0 - exp(-rate * delta)
	var live := rate > 0.0 and delta > 0.0 and Vigor.on
	if live:
		pose = vigor.carry(self, pose, hips_y, delta)
		var sq: float = vigor.squash
		skel.scale = Vector3(1.0 / sqrt(sq), sq, 1.0 / sqrt(sq)) if absf(sq - 1.0) > 0.003 else Vector3.ONE
	for jn in JOINTS:
		var target: Vector3 = pose.get(jn, Vector3.ZERO)
		var cur: Vector3 = _cur[jn]
		cur = cur.lerp(target, 1.0 - exp(-rate * float(Vigor.LAG.get(jn, 1.0)) * delta) if live else k)
		_cur[jn] = cur
		(j[jn] as Node3D).rotation = cur
	if two_hand:
		var has: bool = pose.has("aim")
		_pole = lerpf(_pole, 1.0 if has else 0.0, k)
		if has:
			for pk in POLE_KEYS:
				_cur[pk] = (_cur[pk] as Vector3).lerp(pose[pk], k)
		_want_off = lerpf(_want_off, float(pose.get("off", 0.45)), k)
		_want_left = lerpf(_want_left, float(pose.get("lh", 1.0)), k)
	var hy: float = pose.get("hips_y", 0.0)
	hips_y = lerpf(hips_y, hy, k)
	(j["hips"] as Node3D).position.y = hips_base + hips_y
	_drive()
	if live and arm_kind in EDGED:
		_lead_edge(delta)
	if drape != null:
		drape.tick(delta)
	_flag_tick()


## 날이 한쪽인 무기는 휘두르는 쪽으로 날을 돌린다: 자루가 손안에서 돈다. 멈추면 제자리로
const EDGED := ["ji", "ge", "axe", "dao"]
var _roll := 0.0
var _tip_was := Vector3.INF

func _lead_edge(delta: float) -> void:
	var g := skel.transform * skel.get_bone_global_pose(_b["DEF-hand.R"]) * (_grips["R"] as Node3D).transform
	var aim := g.basis.z.normalized()
	var tip := g.origin + aim * sword_tip.position.z
	var want := 0.0
	var rate := 4.0
	if _tip_was != Vector3.INF:
		var go := (tip - _tip_was) / delta
		go -= aim * go.dot(aim)
		if go.length() > 2.6:
			go = go.normalized()
			want = atan2(go.dot(g.basis.x.normalized()), -go.dot(g.basis.y.normalized()))
			rate = 24.0
	_tip_was = tip
	_roll = lerp_angle(_roll, want, 1.0 - exp(-rate * delta))
	sword_base.rotation.z = _roll


## 관절 자세 → 뼈대: 관절마다 '인형 기준 전역 회전'을 구해 대응하는 뼈의 차렷 회전에 곱한다.
## 몸통 회전은 등뼈 셋에, 머리 회전은 목과 머리에 나눠 준다.
func _drive() -> void:
	if skel == null:
		return
	var qh: Basis = (j["hips"] as Node3D).basis
	var lt: Basis = (j["torso"] as Node3D).basis
	var lh: Basis = (j["head"] as Node3D).basis
	var qt := qh * lt
	var qlt := lt.get_rotation_quaternion()
	var qlh := lh.get_rotation_quaternion()
	var g := {}
	g[_b["root"]] = _root_basis
	_pose_bone(g, "DEF-hips", qh)
	_pose_bone(g, "DEF-spine.001", qh * Basis(Quaternion.IDENTITY.slerp(qlt, 0.34)))
	_pose_bone(g, "DEF-spine.002", qh * Basis(Quaternion.IDENTITY.slerp(qlt, 0.67)))
	_pose_bone(g, "DEF-spine.003", qt)
	_pose_bone(g, "DEF-neck", qt * Basis(Quaternion.IDENTITY.slerp(qlh, 0.5)))
	_pose_bone(g, "DEF-head", qt * lh)
	_pose_bone(g, "DEF-shoulder.R", qt)
	_pose_bone(g, "DEF-shoulder.L", qt)
	skel.set_bone_pose_position(_b["DEF-hips"], _hips_rest + _root_basis.inverse() * Vector3(0, hips_y, 0))
	var qar := qt * (j["arm_r"] as Node3D).basis
	var qer := qar * (j["elbow_r"] as Node3D).basis
	var qwr := qer * (j["wrist_r"] as Node3D).basis
	_pose_bone(g, "DEF-upper_arm.R", qar)
	_pose_bone(g, "DEF-forearm.R", qer)
	_pose_bone(g, "DEF-hand.R", qwr)
	var qal := qt * (j["arm_l"] as Node3D).basis
	var qel := qal * (j["elbow_l"] as Node3D).basis
	_pose_bone(g, "DEF-upper_arm.L", qal)
	_pose_bone(g, "DEF-forearm.L", qel)
	_pose_bone(g, "DEF-hand.L", qel * (j["wrist_l"] as Node3D).basis)
	if two_hand:
		_hold_pole(g, qt)
	for side in ["r", "l"]:
		var up := "R" if side == "r" else "L"
		var ql := qh * (j["leg_" + side] as Node3D).basis
		var qk := ql * (j["knee_" + side] as Node3D).basis
		_pose_bone(g, "DEF-thigh." + up, ql)
		_pose_bone(g, "DEF-shin." + up, qk)
		_pose_bone(g, "DEF-foot." + up, qk)


## 두 손으로 자루를 쥔다: 날이 향할 쪽과 오른손 자리를 정하고, 두 팔을 두 마디 관절 풀이로 그 자리에 보낸다
func _hold_pole(g: Dictionary, qt: Basis) -> void:
	var sr := skel.get_bone_global_pose(_b["DEF-upper_arm.R"]).origin
	var sl := skel.get_bone_global_pose(_b["DEF-upper_arm.L"]).origin
	var up := skel.get_bone_rest(_b["DEF-forearm.R"]).origin.length()
	var fo := skel.get_bone_rest(_b["DEF-hand.R"]).origin.length()
	var grip := Vector3.ZERO
	var aim := Vector3(0, 0, 1)
	if _pole < 0.999:
		var hand := skel.get_bone_global_pose(_b["DEF-hand.R"])
		grip = hand * PALM
		aim = (g[_b["DEF-hand.R"]] as Basis) * ((_g0[_b["DEF-hand.R"]] as Basis).inverse() * Vector3(0, 0, 1))
	if _pole > 0.001:
		var c: Vector3 = _cur["grip"]
		var a: Vector3 = _cur["aim"]
		var pg := (sr + sl) * 0.5 + qt * c
		var pa := qt * Vector3(sin(a.y) * cos(a.x), sin(a.x), cos(a.y) * cos(a.x))
		grip = grip.lerp(pg, _pole) if _pole < 0.999 else pg
		aim = aim.slerp(pa, _pole).normalized() if _pole < 0.999 else pa
		var r := _solve_arm(sr, grip, aim, up, fo, qt * Vector3(-0.5, -0.8, -0.35))
		_pose_bone(g, "DEF-upper_arm.R", r[0])
		_pose_bone(g, "DEF-forearm.R", r[1])
		_pose_bone(g, "DEF-hand.R", r[2])
		# 팔이 닿지 않아 손이 덜 간 만큼 왼손 자리도 맞춘다
		grip = skel.get_bone_global_pose(_b["DEF-hand.R"]) * PALM
	# 왼손: 바라는 자리에서 가장 가까운, 팔이 닿는 곳
	var reach := (up + fo) * 0.97 + 0.05
	var mid := (sl - grip).dot(aim)
	var gap := (grip + aim * mid - sl).length()
	var can := 0.0
	if gap < reach:
		var half := sqrt(reach * reach - gap * gap)
		var o := clampf(clampf(_want_off, mid - half, mid + half), -0.72, 1.35)
		if absf(o) < 0.17:
			o = 0.17 if _want_off >= 0.0 else -0.17
		_off = o
		can = 1.0
	_left = lerpf(_left, can * _want_left, 0.35)
	if _left > 0.02:
		var l := _solve_arm(sl, grip + aim * _off, aim, up, fo, qt * Vector3(0.55, -0.8, -0.15))
		var names := ["DEF-upper_arm.L", "DEF-forearm.L", "DEF-hand.L"]
		for i in 3:
			var q: Basis = l[i]
			if _left < 0.98:
				var was: Basis = (g[_b[names[i]]] as Basis) * (_g0[_b[names[i]]] as Basis).inverse()
				q = Basis(was.get_rotation_quaternion().slerp(q.get_rotation_quaternion(), _left))
			_pose_bone(g, names[i], q)


## 어깨 s에서 손바닥이 자루의 p를 쥐도록: [위팔, 아래팔, 손]의 회전(차렷 자세 기준)
func _solve_arm(s: Vector3, p: Vector3, aim: Vector3, up: float, fo: float, pole: Vector3) -> Array:
	var f := (p - s).normalized()
	f = (f - aim * f.dot(aim))
	f = f.normalized() if f.length() > 0.05 else -pole.normalized()
	var d := p - f * PALM.length() - s
	var l := clampf(d.length(), absf(up - fo) + 0.03, up + fo - 0.004)
	var n := d.normalized()
	var ca := clampf((up * up + l * l - fo * fo) / (2.0 * up * l), -1.0, 1.0)
	var pp := pole - n * pole.dot(n)
	pp = pp.normalized() if pp.length() > 0.01 else Vector3(0, 0, -1)
	var d1 := n * ca + pp * sqrt(1.0 - ca * ca)
	var d2 := (n * l - d1 * up).normalized()
	var x := n.cross(pp).normalized()
	var hz := aim
	var hy := -(d2 - aim * d2.dot(aim))
	hy = hy.normalized() if hy.length() > 0.12 else -f
	return [Basis(x, -d1, x.cross(-d1)), Basis(x, -d2, x.cross(-d2)), Basis(hy.cross(hz), hy, hz)]


func _pose_bone(g: Dictionary, bn: String, q: Basis) -> void:
	var i: int = _b[bn]
	var gb: Basis = q * (_g0[i] as Basis)
	g[i] = gb
	var p := skel.get_bone_parent(i)
	var pg: Basis = g.get(p, _g0.get(p, Basis()))
	skel.set_bone_pose_rotation(i, (pg.inverse() * gb).get_rotation_quaternion())


## 병사와 깃발에 가려도 보이게(xray.gdshader). 직접 움직이는 영웅에게만. k = 짙기(0 끔) · own = 이보다 가까이 앞선 것은 제 몸이다(말을 타면 제 말과 망토까지)
func xray(k: float, own := 0.75) -> void:
	if _xray == null:
		if k <= 0.0 or _body_mi == null:
			return
		_xray = ShaderMaterial.new()
		_xray.shader = load("res://src/render/xray.gdshader")
		_xray.render_priority = 9
	_xray.set_shader_parameter("strength", k)
	_xray.set_shader_parameter("own", own)
	var on: Material = _xray if k > 0.01 else null
	if _body_mi.material_overlay != on:
		_body_mi.material_overlay = on


func set_flash(v: float) -> void:
	if absf(v - _flash) < 0.01:
		return
	_flash = v
	if body_mat != null:
		body_mat.set_shader_parameter("flash", v)
	if face_mat != null:
		face_mat.set_shader_parameter("flash", v)
	if arms_mat != null:
		arms_mat.set_shader_parameter("flash", v)
	if cape is Cape:
		cape.mat.set_shader_parameter("flash", v)
	for r in ribbons:
		r.mat.set_shader_parameter("flash", v)


## 망토의 나부낌: speed = 달리는 빠르기(1이 한껏)
func set_cape(speed: float) -> void:
	if cape is Cape:
		cape.gust = speed


# ---------- 자세 모음 ----------
## 몸짓 act의 진행 k(0~1)에서의 자세: 예비 동작에 머물다 빠르게, 큰 기술은 크게(vigor.gd). base = 선 자세
static func act_pose(act: Dictionary, k: float, base: Dictionary) -> Dictionary:
	var heavy: bool = act.get("heavy", false)
	return Vigor.swell(sample(act["keys"], Vigor.warp(k, act["hits"], heavy)), base, 1.13 if heavy else 1.04)


## 섞기: a와 b를 t로
static func mix_pose(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for key in JOINTS:
		var va: Vector3 = a.get(key, Vector3.ZERO)
		var vb: Vector3 = b.get(key, Vector3.ZERO)
		out[key] = va.lerp(vb, t)
	out["hips_y"] = lerpf(a.get("hips_y", 0.0), b.get("hips_y", 0.0), t)
	if a.has("aim") or b.has("aim"):
		for pk in POLE_KEYS:
			out[pk] = (a.get(pk, b.get(pk)) as Vector3).lerp(b.get(pk, a.get(pk)), t)
		out["off"] = lerpf(a.get("off", 0.45), b.get("off", 0.45), t)
		out["lh"] = lerpf(a.get("lh", 1.0), b.get("lh", 1.0), t)
	return out


## 열쇠 자세들 [[시각 0~1, 자세], ...] 사이를 잇는다. 열쇠마다 멈칫거리지 않고 지나가게(단조 3차 곡선):
## 휘두르는 날은 맞는 순간에 가장 빠르고, 되돌아서는 곳에서만 멎는다.
static func sample(keys: Array, k: float) -> Dictionary:
	var n := keys.size()
	if n == 0:
		return {}
	if k <= float(keys[0][0]):
		return keys[0][1]
	if k >= float(keys[n - 1][0]):
		return keys[n - 1][1]
	var i := 0
	while k > float(keys[i + 1][0]):
		i += 1
	var a: Dictionary = keys[i][1]
	var b: Dictionary = keys[i + 1][1]
	var h := maxf(0.0001, float(keys[i + 1][0]) - float(keys[i][0]))
	var s := (k - float(keys[i][0])) / h
	var before: Dictionary = keys[i - 1][1] if i > 0 else {}
	var h0 := maxf(0.0001, float(keys[i][0]) - float(keys[i - 1][0])) if i > 0 else 1.0
	var after: Dictionary = keys[i + 2][1] if i + 2 < n else {}
	var h1 := maxf(0.0001, float(keys[i + 2][0]) - float(keys[i + 1][0])) if i + 2 < n else 1.0
	# 에르미트 곡선의 무게
	var s2 := s * s
	var s3 := s2 * s
	var w1 := 3.0 * s2 - 2.0 * s3
	var t0 := (s3 - 2.0 * s2 + s) * h
	var t1 := (s3 - s2) * h
	var out := {}
	var names := JOINTS
	if a.has("aim") or b.has("aim"):
		names = JOINTS + POLE_KEYS
		out["off"] = lerpf(a.get("off", 0.45), b.get("off", 0.45), w1)
		out["lh"] = lerpf(a.get("lh", 1.0), b.get("lh", 1.0), w1)
	for key in names:
		var va: Vector3 = a.get(key, Vector3.ZERO)
		var vb: Vector3 = b.get(key, Vector3.ZERO)
		var v := va.lerp(vb, w1)
		var d := (vb - va) / h
		if i > 0:
			v += _slope((va - (before.get(key, Vector3.ZERO) as Vector3)) / h0, d) * t0
		if i + 2 < n:
			v += _slope(d, ((after.get(key, Vector3.ZERO) as Vector3) - vb) / h1) * t1
		out[key] = v
	out["hips_y"] = lerpf(a.get("hips_y", 0.0), b.get("hips_y", 0.0), w1)
	return out


## 두 기울기의 조화 평균(방향이 바뀌는 곳은 0 — 지나치지 않는다)
static func _slope(p: Vector3, q: Vector3) -> Vector3:
	return Vector3(2.0 * p.x * q.x / (p.x + q.x) if p.x * q.x > 0.0 else 0.0,
		2.0 * p.y * q.y / (p.y + q.y) if p.y * q.y > 0.0 else 0.0,
		2.0 * p.z * q.z / (p.z + q.z) if p.z * q.z > 0.0 else 0.0)
