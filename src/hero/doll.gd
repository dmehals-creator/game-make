extends Node3D
## 사람 인형: 관절(Node3D) 자세를 코드로 바꾸고, 그 자세를 사람 모델(UAL 마네킹, CC0) 뼈대에 옮겨 그린다.
## 관절 노드는 보이지 않는 '움직임 틀'이고, 보이는 몸은 Skeleton3D + 옷 입힌 스킨 메시(src/render/mannequin.gd).
## 앞이 +Z, 인물의 오른쪽이 -X. 회전 규칙: 팔다리 x+ = 뒤로, 몸통 x+ = 앞으로 숙임,
## 오른쪽 팔다리 z- = 바깥으로, 왼쪽 z+ = 바깥으로, y+ = 인물의 왼쪽으로 돌림.

const Mannequin = preload("res://src/render/mannequin.gd")

const JOINTS := ["hips", "torso", "head", "arm_r", "elbow_r", "wrist_r", "arm_l", "elbow_l", "leg_r", "knee_r", "leg_l", "knee_l"]

var j := {}
var hips_base := 0.95
var hips_y := 0.0
var cape: MeshInstance3D
var cape_mat: ShaderMaterial
var sword_tip: Node3D
var sword_base: Node3D
var body_mats: Array = []
var body_mat: ShaderMaterial
var skel: Skeleton3D
var _cur := {}
var _flash := 0.0
var _b := {}    # 뼈 이름 → 번호
var _g0 := {}   # 뼈 번호 → 인형이 차렷 자세(관절 회전 0)일 때의 전역 회전
var _hips_rest := Vector3.ZERO
var _root_basis := Basis()   # 맨 아래 'root' 뼈의 쉬는 회전(눕혀져 있음 — 엉덩이 높이를 더할 때 이 축으로 바꿔야 함)


## look: {"cloth": 색, "armor": 색, "trim": 색, "cape": 색 또는 null, "cap": true/false, "weapon": "sword"|"ji"}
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
		if side == "r":
			_joint("wrist_r", elbow, Vector3(0, -0.3, 0))
	for side in ["r", "l"]:
		var sx := -1.0 if side == "r" else 1.0
		var leg := _joint("leg_" + side, hips, Vector3(sx * 0.12, -0.04, 0))
		_joint("knee_" + side, leg, Vector3(0, -0.43, 0))
	_make_body(cloth, armor, trim, look)
	var cape_col = look.get("cape", cloth)
	if cape_col != null:
		_make_cape(torso, cape_col)
	for jn in JOINTS:
		_cur[jn] = Vector3.ZERO
	_drive()


func _joint(name: String, parent: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.position = at
	parent.add_child(n)
	j[name] = n
	return n


func _make_body(cloth: Color, armor: Color, trim: Color, look: Dictionary) -> void:
	skel = Mannequin.make_skeleton()
	add_child(skel)
	var mi := MeshInstance3D.new()
	# "mesh": 이미 만든 몸을 같이 쓰기(그림자극처럼 색이 필요 없을 때)
	if look.has("mesh"):
		mi.mesh = look["mesh"]
	else:
		mi.mesh = Mannequin.body_mesh({"cloth": cloth, "armor": armor, "trim": trim, "tint": 0.0, "armored": look.get("armored", true),
			"head": look.get("head", "crest" if look.get("cap", true) else "bun"), "robe": look.get("robe", 1.0)})
	mi.skin = Mannequin.skin()
	skel.add_child(mi)
	mi.skeleton = NodePath("..")
	body_mat = ShaderMaterial.new()
	body_mat.shader = load("res://src/render/body.gdshader")
	body_mat.set_shader_parameter("team_col", cloth)
	mi.material_override = body_mat
	var grest: Array = Mannequin.data()["grest"]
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
	_hips_rest = skel.get_bone_rest(_b["DEF-hips"]).origin
	_root_basis = (grest[_b["root"]] as Transform3D).basis
	_make_fists()
	# 무기는 오른손 뼈에 붙인다. 붙인 자리의 회전은 '팔을 내린 손'의 역회전이라 칼날 방향이 예전 손목 관절과 같다.
	var ba := BoneAttachment3D.new()
	ba.bone_name = "DEF-hand.R"
	skel.add_child(ba)
	var grip := Node3D.new()
	grip.transform = Transform3D((_g0[_b["DEF-hand.R"]] as Basis).inverse(), Vector3(-0.022, 0.07, 0.0))
	ba.add_child(grip)
	_weapon(grip, look.get("weapon", "sword"), trim)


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
	else:
		# 한나라 환수도·검 느낌: 손잡이, 코등이(청동), 곧은 날
		_box(sword_base, Vector3(0, 0, -0.02), Vector3(0.035, 0.035, 0.2), wood)
		_box(sword_base, Vector3(0, 0, -0.13), Vector3(0.05, 0.05, 0.04), trim)
		_box(sword_base, Vector3(0, 0, 0.1), Vector3(0.13, 0.04, 0.05), trim)
		_box(sword_base, Vector3(0, 0, 0.62), Vector3(0.025, 0.06, 0.98), steel)
		sword_tip = Node3D.new()
		sword_base.add_child(sword_tip)
		sword_tip.position = Vector3(0, 0, 1.1)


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
	var hy: float = pose.get("hips_y", 0.0)
	hips_y = lerpf(hips_y, hy, k)
	(j["hips"] as Node3D).position.y = hips_base + hips_y
	_drive()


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
	_pose_bone(g, "DEF-hand.L", qel)
	for side in ["r", "l"]:
		var up := "R" if side == "r" else "L"
		var ql := qh * (j["leg_" + side] as Node3D).basis
		var qk := ql * (j["knee_" + side] as Node3D).basis
		_pose_bone(g, "DEF-thigh." + up, ql)
		_pose_bone(g, "DEF-shin." + up, qk)
		_pose_bone(g, "DEF-foot." + up, qk)
	skel.set_bone_pose_position(_b["DEF-hips"], _hips_rest + _root_basis.inverse() * Vector3(0, hips_y, 0))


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
	return out


## 열쇠 자세들 [[시각 0~1, 자세], ...] 사이를 부드럽게
static func sample(keys: Array, k: float) -> Dictionary:
	if keys.is_empty():
		return {}
	if k <= keys[0][0]:
		return keys[0][1]
	for i in range(keys.size() - 1):
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if k <= b[0]:
			var t := (k - float(a[0])) / maxf(0.0001, float(b[0]) - float(a[0]))
			t = t * t * (3.0 - 2.0 * t)
			return mix_pose(a[1], b[1], t)
	return keys[keys.size() - 1][1]
