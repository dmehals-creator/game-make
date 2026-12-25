extends Node3D
## 사람 인형: 관절(Node3D) 자세를 코드로 바꾸고, 그 자세를 사람 모델(UAL 마네킹, CC0) 뼈대에 옮겨 그린다.
## 관절 노드는 보이지 않는 '움직임 틀'이고, 보이는 몸은 Skeleton3D + 옷 입힌 스킨 메시(src/render/mannequin.gd).
## 앞이 +Z, 인물의 오른쪽이 -X. 회전 규칙: 팔다리 x+ = 뒤로, 몸통 x+ = 앞으로 숙임,
## 오른쪽 팔다리 z- = 바깥으로, 왼쪽 z+ = 바깥으로, y+ = 인물의 왼쪽으로 돌림.

const Mannequin = preload("res://src/render/mannequin.gd")
const Face3D = preload("res://src/render/face3d.gd")
const Ribbon = preload("res://src/render/ribbon.gd")

const PALM := Vector3(-0.022, 0.07, 0.0)   # 손목에서 주먹 한가운데까지(손 뼈 기준)
const JOINTS := ["hips", "torso", "head", "arm_r", "elbow_r", "wrist_r", "arm_l", "elbow_l", "wrist_l", "leg_r", "knee_r", "leg_l", "knee_l"]

var j := {}
var hips_base := 0.95
var hips_y := 0.0
var cape: MeshInstance3D
var cape_mat: ShaderMaterial
var sword_tip: Node3D
var sword_base: Node3D
var left_tip: Node3D = null    # 쌍검의 왼손 칼
var left_base: Node3D = null
var ribbons: Array = []
var flag: MeshInstance3D = null       # 책사의 명령 깃발(천). 자루가 기울어도 바람 쪽으로 날린다
var body_mats: Array = []
var body_mat: ShaderMaterial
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


## look: {"cloth": 색, "armor": 색, "trim": 색, "cape": 색 또는 null, "cap": true/false, "weapon": "sword"|"ji"|"twin"(쌍검)|"flag"(명령 깃발, "glyph" = 천에 쓴 글자)}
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
	_make_body(cloth, armor, trim, look)
	var cape_col = look.get("cape", cloth)
	if cape_col != null:
		_make_cape(torso, cape_col)
	if look.get("lady", false):
		# 허리띠 자락 둘과 칼에 맨 붉은 술
		for sx in [-1.0, 1.0]:
			_ribbon(hips, look["sash"], 1.25 if sx < 0.0 else 1.05, 0.13, {"off": Vector3(sx * 0.045, 0.17, -0.17), "body": hips})
		for b in [sword_base, left_base]:
			_ribbon(b, Color("#a5202a"), 0.55, 0.045, {"off": Vector3(0, 0, -0.12), "n": 8, "taper": 1.5, "airy": 0.6})
	for jn in JOINTS:
		_cur[jn] = Vector3.ZERO
	_cur["grip"] = Vector3(-0.22, -0.4, 0.1)
	_cur["aim"] = Vector3.ZERO
	two_hand = look.get("weapon", "sword") in ["ji", "flag"]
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


func _make_body(cloth: Color, armor: Color, trim: Color, look: Dictionary) -> void:
	var face_id := String(look.get("face", ""))
	skel = Mannequin.make_skeleton()
	add_child(skel)
	var mi := MeshInstance3D.new()
	# "mesh": 이미 만든 몸을 같이 쓰기(그림자극처럼 색이 필요 없을 때)
	if look.has("mesh"):
		mi.mesh = look["mesh"]
	else:
		var bl := look.duplicate()
		bl.merge({"cloth": cloth, "armor": armor, "trim": trim, "tint": 0.0, "armored": true,
			"head": "crest" if look.get("cap", true) else "bun", "robe": 1.0})
		if Face3D.has(face_id):
			bl["face3d"] = true
			bl["skin"] = Face3D.skin(face_id) * Face3D.TONE
			bl["chin"] = Face3D.chin(face_id)
		mi.mesh = Mannequin.body_mesh(bl)
	mi.skin = Mannequin.skin()
	skel.add_child(mi)
	mi.skeleton = NodePath("..")
	body_mat = ShaderMaterial.new()
	body_mat.shader = load("res://src/render/body.gdshader")
	body_mat.set_shader_parameter("team_col", cloth)
	if look.has("hair"):
		body_mat.set_shader_parameter("hair_col", look["hair"])
	if Face3D.has(face_id):
		body_mat.set_shader_parameter("skin_col", Face3D.skin(face_id) * Face3D.TONE)
	if look.has("wear"):
		if look.get("armored", true):
			body_mat.set_shader_parameter("armor_col", Vector3(armor.srgb_to_linear().r, armor.srgb_to_linear().g, armor.srgb_to_linear().b))
			body_mat.set_shader_parameter("cord_col", trim)
		body_mat.set_shader_parameter("collar_col", Color(String(look["wear"].get("collar", "#7d1f25"))))
	mi.material_override = body_mat
	var grest: Array = Mannequin.data()["grest"]
	if Face3D.has(face_id) and not look.has("mesh"):
		face_mat = Face3D.attach(skel, face_id, grest[Mannequin.bone("DEF-head")])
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
			var inward := Vector3(Mannequin.SLIM_ARM * (1.0 if side == "R" else -1.0), 0, 0)
			skel.set_bone_pose_position(i, skel.get_bone_rest(i).origin + (grest[skel.get_bone_parent(i)] as Transform3D).basis.inverse() * inward)
	_hips_rest = skel.get_bone_rest(_b["DEF-hips"]).origin
	_root_basis = (grest[_b["root"]] as Transform3D).basis
	_make_fists()
	# 무기는 오른손 뼈에 붙인다. 붙인 자리의 회전은 '팔을 내린 손'의 역회전이라 칼날 방향이 예전 손목 관절과 같다.
	var ba := BoneAttachment3D.new()
	ba.bone_name = "DEF-hand.R"
	skel.add_child(ba)
	var grip := Node3D.new()
	grip.transform = Transform3D((_g0[_b["DEF-hand.R"]] as Basis).inverse(), PALM)
	ba.add_child(grip)
	var kind: String = look.get("weapon", "sword")
	_weapon(grip, kind, trim)
	if kind == "twin":
		var bl2 := BoneAttachment3D.new()
		bl2.bone_name = "DEF-hand.L"
		skel.add_child(bl2)
		var g2 := Node3D.new()
		g2.transform = Transform3D((_g0[_b["DEF-hand.L"]] as Basis).inverse(), Vector3(-PALM.x, PALM.y, PALM.z))
		bl2.add_child(g2)
		var rb := sword_base
		var rt := sword_tip
		_weapon(g2, kind, trim)
		left_base = sword_base
		left_tip = sword_tip
		sword_base = rb
		sword_tip = rt


## 비단 띠를 단다: at = 매단 관절
func _ribbon(at: Node3D, col: Color, len_m: float, width_m: float, more := {}) -> void:
	var r := Ribbon.new()
	r.setup(at, col, len_m, width_m, more)
	add_child(r)
	ribbons.append(r)


## 손가락을 말아 주먹을 쥔다(오른손은 무기를 쥐게 더 세게)
func _make_fists() -> void:
	var grest: Array = Mannequin.data()["grest"]
	for side in ["R", "L"]:
		var sgn := 1.0 if side == "R" else -1.0
		for fing in ["f_index", "f_middle", "f_ring", "f_pinky"]:
			for seg in [1, 2, 3]:
				var bn := "DEF-%s.0%d.%s" % [fing, seg, side]
				if not _b.has(bn):
					continue
				var i: int = _b[bn]
				var p := skel.get_bone_parent(i)
				var th := (1.25 if seg < 3 else 0.9) * (1.0 if side == "R" else 0.8)
				var dr := Basis(Vector3(0, 0, 1), th * sgn)
				var local := (grest[p] as Transform3D).basis.inverse() * dr * (grest[i] as Transform3D).basis
				skel.set_bone_pose_rotation(i, local.get_rotation_quaternion())


func _box(parent: Node3D, at: Vector3, size: Vector3, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 1.0
	m.emission_enabled = true
	m.emission = Color(1, 0.95, 0.85)
	m.emission_energy_multiplier = 0.0
	mi.material_override = m
	mi.position = at
	parent.add_child(mi)
	body_mats.append(m)
	return mi


func _weapon(grip: Node3D, kind: String, trim: Color) -> void:
	sword_base = Node3D.new()
	grip.add_child(sword_base)
	var steel := Color(0.78, 0.78, 0.76)
	var wood := Color(0.3, 0.22, 0.15)
	if kind == "ji":
		_box(sword_base, Vector3(0, 0, 0.5), Vector3(0.04, 0.04, 2.6), wood)
		_box(sword_base, Vector3(0, 0, 1.85), Vector3(0.025, 0.07, 0.4), steel)
		_box(sword_base, Vector3(0, 0.12, 1.72), Vector3(0.02, 0.24, 0.06), steel)
		_box(sword_base, Vector3(0, 0, 1.6), Vector3(0.08, 0.08, 0.12), Game.HAN)
		sword_tip = Node3D.new()
		sword_base.add_child(sword_tip)
		sword_tip.position = Vector3(0, 0, 2.05)
	elif kind == "flag":
		# 명령 깃발: 옻칠한 자루, 청동 창끝, 붉은 술
		_box(sword_base, Vector3(0, 0, 0.55), Vector3(0.036, 0.036, 3.1), Color("#33241a"))
		_box(sword_base, Vector3(0, 0, 2.17), Vector3(0.03, 0.075, 0.2), trim.lerp(Game.GOLD, 0.6))
		_box(sword_base, Vector3(0, 0, 2.05), Vector3(0.085, 0.085, 0.07), Color("#8c1f1a"))
		_box(sword_base, Vector3(0, 0, -0.98), Vector3(0.05, 0.05, 0.1), trim.lerp(Game.GOLD, 0.6))
		sword_tip = Node3D.new()
		sword_base.add_child(sword_tip)
		sword_tip.position = Vector3(0, 0, 2.2)
	elif kind == "twin":
		# 가늘고 가벼운 쌍검: 옥으로 마감한 손잡이와 붉은 술
		_box(sword_base, Vector3(0, 0, 0.0), Vector3(0.026, 0.030, 0.17), Color(0.13, 0.10, 0.11))
		_box(sword_base, Vector3(0, 0, -0.10), Vector3(0.040, 0.040, 0.032), Color("#6fa287"))
		_box(sword_base, Vector3(0, 0, 0.095), Vector3(0.024, 0.105, 0.026), trim)
		_box(sword_base, Vector3(0, 0, 0.50), Vector3(0.014, 0.034, 0.80), steel)
		_box(sword_base, Vector3(0, 0, 0.925), Vector3(0.010, 0.020, 0.07), steel)
		sword_tip = Node3D.new()
		sword_base.add_child(sword_tip)
		sword_tip.position = Vector3(0, 0, 0.95)
	else:
		# 한나라 환수도·검 느낌: 손잡이, 코등이(청동), 곧은 날
		_box(sword_base, Vector3(0, 0, -0.02), Vector3(0.035, 0.035, 0.2), wood)
		_box(sword_base, Vector3(0, 0, -0.13), Vector3(0.05, 0.05, 0.04), trim)
		_box(sword_base, Vector3(0, 0, 0.1), Vector3(0.13, 0.04, 0.05), trim)
		_box(sword_base, Vector3(0, 0, 0.62), Vector3(0.025, 0.06, 0.98), steel)
		sword_tip = Node3D.new()
		sword_base.add_child(sword_tip)
		sword_tip.position = Vector3(0, 0, 1.1)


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
	# 글자는 한 번만 그려 천에 물들인다
	var vp := SubViewport.new()
	vp.size = Vector2i(160, 160)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var l := Label.new()
	l.text = glyph
	l.size = Vector2(160, 160)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# 화면 없는 그림 시험(--script)에는 Game이 없으므로 이름으로 찾아본다
	var g: Node = Engine.get_main_loop().root.get_node_or_null("Game")
	l.add_theme_font_override("font", g.font_title if g != null else load("res://assets/fonts/NotoSerifKR-VF.ttf"))
	l.add_theme_font_size_override("font_size", 122)
	l.add_theme_color_override("font_color", Color.WHITE)
	vp.add_child(l)
	add_child(vp)
	m.set_shader_parameter("glyph", vp.get_texture())
	flag.material_override = m
	flag.top_level = true
	add_child(flag)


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


func _make_cape(torso: Node3D, c: Color) -> void:
	cape = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.56, 1.1)
	pm.subdivide_width = 11
	pm.subdivide_depth = 12
	pm.orientation = PlaneMesh.FACE_Z
	pm.center_offset = Vector3(0, -0.55, 0)
	cape.mesh = pm
	cape_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform vec4 col : source_color = vec4(0.7, 0.15, 0.12, 1.0);
uniform float swing = 0.0;
uniform float speed = 0.0;
varying float fold;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	float d = clamp(-VERTEX.y / 1.1, 0.0, 1.0);
	// 세로 주름: 아래로 갈수록 깊다
	float ph = VERTEX.x * 24.0 + sin(d * 2.4 + TIME * 1.7) * 0.9;
	fold = sin(ph);
	VERTEX.z += fold * 0.030 * (0.25 + d);
	NORMAL = normalize(vec3(-cos(ph) * 0.62 * (0.25 + d), 0.0, 1.0));
	VERTEX.z -= d * d * (0.25 + speed * 0.5) + sin(TIME * 6.0 + d * 4.0) * 0.05 * d * (0.3 + speed);
	VERTEX.x += sin(TIME * 4.3 + d * 3.0) * 0.03 * d + swing * d * d * 0.4;
	VERTEX.x *= 1.0 + d * 0.35;
	// 아래 끝은 고르지 않게
	VERTEX.y += (h(vec2(floor(VERTEX.x * 9.0), 1.0)) - 0.5) * 0.05 * step(0.96, d);
}
void fragment() {
	float wash = vn(vec2(UV.x * 7.0, UV.y * 3.0)) * 0.6 + vn(vec2(UV.x * 19.0, UV.y * 9.0)) * 0.4;
	vec3 c = col.rgb * mix(0.55, 1.06, smoothstep(-0.9, 0.7, fold)) * mix(0.82, 1.08, wash);
	c *= mix(1.0, 0.72, smoothstep(0.55, 1.0, UV.y));
	// 끝단: 짙은 띠와 금실 한 줄
	c = mix(c, col.rgb * 0.30, smoothstep(0.925, 0.935, UV.y));
	c = mix(c, vec3(0.62, 0.43, 0.12), smoothstep(0.006, 0.002, abs(UV.y - 0.925)));
	ALBEDO = c;
	ROUGHNESS = 0.8;
}
"""
	cape_mat.shader = sh
	cape_mat.set_shader_parameter("col", c)
	cape.material_override = cape_mat
	torso.add_child(cape)
	cape.position = Vector3(0, 0.56, -0.2)


## 자세 적용: pose는 관절 이름 → Vector3(라디안), "hips_y"는 높이. rate가 0이면 바로.
func apply(pose: Dictionary, rate: float, delta: float) -> void:
	var k := 1.0 if rate <= 0.0 else 1.0 - exp(-rate * delta)
	for jn in JOINTS:
		var target: Vector3 = pose.get(jn, Vector3.ZERO)
		var cur: Vector3 = _cur[jn]
		cur = cur.lerp(target, k)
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
	_flag_tick()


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


func set_flash(v: float) -> void:
	if absf(v - _flash) < 0.01:
		return
	_flash = v
	if body_mat != null:
		body_mat.set_shader_parameter("flash", v)
	if face_mat != null:
		face_mat.set_shader_parameter("flash", v)
	for m in body_mats:
		(m as StandardMaterial3D).emission_energy_multiplier = v * 1.5


func set_cape(swing: float, speed: float) -> void:
	if cape_mat != null:
		cape_mat.set_shader_parameter("swing", swing)
		cape_mat.set_shader_parameter("speed", speed)


# ---------- 자세 모음 ----------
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
