extends Node3D
## 조각 이음 인형: 관절(Node3D)에 상자 조각을 붙이고, 자세(관절 회전)를 코드로 바꿔 움직인다.
## 앞이 +Z, 인물의 오른쪽이 -X. 회전 규칙: 팔다리 x+ = 뒤로, 몸통 x+ = 앞으로 숙임,
## 오른쪽 팔다리 z- = 바깥으로, 왼쪽 z+ = 바깥으로, y+ = 인물의 왼쪽으로 돌림.

const SoldierMesh = preload("res://src/battle/soldier_mesh.gd")

const JOINTS := ["hips", "torso", "head", "arm_r", "elbow_r", "wrist_r", "arm_l", "elbow_l", "leg_r", "knee_r", "leg_l", "knee_l"]

var j := {}
var hips_base := 0.95
var hips_y := 0.0
var cape: MeshInstance3D
var cape_mat: ShaderMaterial
var sword_tip: Node3D
var sword_base: Node3D
var body_mats: Array = []
var _cur := {}
var _flash := 0.0


## look: {"cloth": 색, "armor": 색, "trim": 색, "cape": 색 또는 null, "cap": true/false, "weapon": "sword"|"ji"}
func build(look: Dictionary) -> void:
	var cloth: Color = look.get("cloth", Game.HAN)
	var armor: Color = look.get("armor", Color(0.1, 0.09, 0.08))
	var trim: Color = look.get("trim", Game.GOLD)
	var skin := Color(0.66, 0.55, 0.42)
	var hair := Color(0.08, 0.07, 0.06)
	var dark := Color(0.16, 0.14, 0.12)
	var hips := _joint("hips", self, Vector3(0, hips_base, 0))
	_box(hips, Vector3(0, -0.1, 0), Vector3(0.44, 0.28, 0.3), cloth)
	for k in 3:
		_box(hips, Vector3(0, -0.02 - k * 0.09, 0.0), Vector3(0.46, 0.04, 0.32), armor)
	var torso := _joint("torso", hips, Vector3(0, 0.04, 0))
	_box(torso, Vector3(0, 0.3, 0), Vector3(0.5, 0.56, 0.31), armor)
	for k in 4:
		_box(torso, Vector3(0, 0.1 + k * 0.12, 0), Vector3(0.52, 0.03, 0.33), Color(0.2, 0.18, 0.15))
	_box(torso, Vector3(0, 0.36, 0.165), Vector3(0.08, 0.4, 0.02), trim)
	_box(torso, Vector3(0, 0.6, 0.0), Vector3(0.34, 0.08, 0.28), cloth)
	for sx in [-1.0, 1.0]:
		_box(torso, Vector3(sx * 0.31, 0.52, 0), Vector3(0.22, 0.12, 0.26), armor)
		_box(torso, Vector3(sx * 0.31, 0.46, 0), Vector3(0.23, 0.03, 0.27), trim)
	var head := _joint("head", torso, Vector3(0, 0.64, 0))
	_box(head, Vector3(0, 0.13, 0), Vector3(0.22, 0.25, 0.22), skin)
	_box(head, Vector3(0, 0.27, -0.01), Vector3(0.235, 0.07, 0.235), hair)
	_box(head, Vector3(0, 0.1, 0.112), Vector3(0.16, 0.02, 0.01), dark)
	if look.get("cap", true):
		_box(head, Vector3(0, 0.36, -0.01), Vector3(0.17, 0.13, 0.17), armor)
		for sx in [-1.0, 1.0]:
			var f := _box(head, Vector3(sx * 0.06, 0.62, -0.1), Vector3(0.025, 0.5, 0.03), hair)
			f.rotation = Vector3(-0.35, 0, sx * 0.12)
	else:
		_box(head, Vector3(0, 0.34, -0.05), Vector3(0.1, 0.1, 0.1), hair)
	# 팔: 오른쪽(-X)이 무기 팔
	for side in ["r", "l"]:
		var sx := -1.0 if side == "r" else 1.0
		var arm := _joint("arm_" + side, torso, Vector3(sx * 0.31, 0.5, 0))
		_box(arm, Vector3(0, -0.16, 0), Vector3(0.13, 0.3, 0.14), cloth)
		var elbow := _joint("elbow_" + side, arm, Vector3(0, -0.31, 0))
		_box(elbow, Vector3(0, -0.13, 0), Vector3(0.12, 0.27, 0.13), armor)
		_box(elbow, Vector3(0, -0.23, 0), Vector3(0.135, 0.05, 0.145), trim)
		if side == "r":
			var wrist := _joint("wrist_r", elbow, Vector3(0, -0.3, 0))
			_box(wrist, Vector3(0, -0.03, 0.02), Vector3(0.11, 0.1, 0.11), skin)
			_weapon(wrist, look.get("weapon", "sword"), trim)
		else:
			_box(elbow, Vector3(0, -0.32, 0.02), Vector3(0.11, 0.1, 0.11), skin)
	for side in ["r", "l"]:
		var sx := -1.0 if side == "r" else 1.0
		var leg := _joint("leg_" + side, hips, Vector3(sx * 0.12, -0.04, 0))
		_box(leg, Vector3(0, -0.21, 0), Vector3(0.17, 0.42, 0.19), dark)
		var knee := _joint("knee_" + side, leg, Vector3(0, -0.43, 0))
		_box(knee, Vector3(0, -0.2, 0), Vector3(0.15, 0.4, 0.17), dark)
		_box(knee, Vector3(0, -0.12, 0.0), Vector3(0.16, 0.2, 0.18), armor)
		_box(knee, Vector3(0, -0.44, 0.05), Vector3(0.16, 0.1, 0.28), hair)
	var cape_col = look.get("cape", cloth)
	if cape_col != null:
		_make_cape(torso, cape_col)
	for jn in JOINTS:
		_cur[jn] = Vector3.ZERO


func _joint(name: String, parent: Node3D, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.position = at
	parent.add_child(n)
	j[name] = n
	return n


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


func _weapon(wrist: Node3D, kind: String, trim: Color) -> void:
	sword_base = Node3D.new()
	wrist.add_child(sword_base)
	sword_base.position = Vector3(0, -0.05, 0.02)
	var steel := Color(0.78, 0.78, 0.76)
	var wood := Color(0.3, 0.22, 0.15)
	if kind == "ji":
		_box(sword_base, Vector3(0, 0, 0.5), Vector3(0.05, 0.05, 2.6), wood)
		_box(sword_base, Vector3(0, 0, 1.85), Vector3(0.03, 0.08, 0.4), steel)
		_box(sword_base, Vector3(0, 0.12, 1.72), Vector3(0.025, 0.26, 0.07), steel)
		_box(sword_base, Vector3(0, 0, 1.6), Vector3(0.09, 0.09, 0.12), Game.HAN)
		sword_tip = Node3D.new()
		sword_base.add_child(sword_tip)
		sword_tip.position = Vector3(0, 0, 2.05)
	else:
		_box(sword_base, Vector3(0, 0, 0.02), Vector3(0.045, 0.045, 0.2), wood)
		_box(sword_base, Vector3(0, 0, 0.13), Vector3(0.2, 0.045, 0.07), trim)
		_box(sword_base, Vector3(0, 0, 0.66), Vector3(0.035, 0.075, 1.0), steel)
		sword_tip = Node3D.new()
		sword_base.add_child(sword_tip)
		sword_tip.position = Vector3(0, 0, 1.16)


func _make_cape(torso: Node3D, c: Color) -> void:
	cape = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.62, 1.15)
	pm.subdivide_width = 3
	pm.subdivide_depth = 8
	pm.orientation = PlaneMesh.FACE_Z
	pm.center_offset = Vector3(0, -0.575, 0)
	cape.mesh = pm
	cape_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_disabled;
uniform vec4 col : source_color = vec4(0.7, 0.15, 0.12, 1.0);
uniform float swing = 0.0;
uniform float speed = 0.0;
void vertex() {
	float d = clamp(-VERTEX.y / 1.15, 0.0, 1.0);
	VERTEX.z -= d * d * (0.25 + speed * 0.5) + sin(TIME * 6.0 + d * 4.0) * 0.05 * d * (0.3 + speed);
	VERTEX.x += sin(TIME * 4.3 + d * 3.0) * 0.03 * d + swing * d * d * 0.4;
}
void fragment() { ALBEDO = col.rgb * (0.85 + 0.15 * UV.y); ROUGHNESS = 1.0; }
"""
	cape_mat.shader = sh
	cape_mat.set_shader_parameter("col", c)
	cape.material_override = cape_mat
	torso.add_child(cape)
	cape.position = Vector3(0, 0.6, -0.18)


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


func set_flash(v: float) -> void:
	if absf(v - _flash) < 0.01:
		return
	_flash = v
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
