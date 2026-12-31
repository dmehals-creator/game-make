extends RefCounted
## 움직임의 결(12/29 M4-4, design.md 0-11절 라): 디즈니 12법칙 가운데 몸 하나로 되는 것.
## 자세 표(hero.gd · heroes.gd)는 그대로 두고, 그 위에 덧붙이기만 한다 — 싸움의 셈(맞는 때 · 닿는 거리)은 건드리지 않는다.
##   · warp     예비 동작에서 머물다가 맞는 순간에 가장 빠르게, 벤 뒤에는 잠깐 머문다(2 예비 동작 · 4 자세 잡기 · 6 느려짐과 빨라짐)
##   · swell    큰 기술의 자세를 부풀린다(10 과장)
##   · LAG      몸통이 먼저, 팔 · 손 · 머리는 늦게(5 따라오는 동작)
##   · carry    달리다 서면 몸이 앞으로 쏠렸다 돌아오고(5), 숨 · 무게 옮기기 · 고개(8), 사람마다 쉬는 자세(12)
##   · bump     맞거나 치는 순간 몸이 눌렸다 늘어난다 — 부피는 그대로(1 찌그러짐과 늘어남)

const Arms = preload("res://src/render/arms.gd")

static var on := true            # 시험용(tests/visual/motion_view.gd의 앞 · 뒤 견주기)

const LAG := {"hips": 1.25, "torso": 1.12, "head": 0.62, "elbow_r": 0.92, "wrist_r": 0.80, "arm_l": 0.85, "elbow_l": 0.66, "wrist_l": 0.6, "knee_r": 0.95, "knee_l": 0.95}
const SWELL := ["hips", "torso", "arm_r", "arm_l", "head"]

const BELT := {"arm_l": Vector3(0.10, 0.0, 0.18), "elbow_l": Vector3(-1.35, -0.55, 0.0)}      # 왼손을 띠에 얹는다
const LOW := {"arm_r": Vector3(0.06, 0.0, -0.20), "elbow_r": Vector3(-0.22, 0.0, 0.0), "wrist_r": Vector3(0.95, 0.0, 0.0)}      # 칼끝을 내린다
## 둘레에 적이 없을 때 서는 자세: 두 발에 똑같이 서지 않는다(11 입체로 그리기). heave 숨의 크기 · sway 무게를 옮기는 크기 · look 고개를 돌리는 폭 · walk 걸을 때 몸통에 더하는 값
const EASE := {
	"sword": {"hips": Vector3(0, -0.22, 0.03), "hips_y": -0.02, "torso": Vector3(-0.02, 0.12, -0.03), "leg_r": Vector3(-0.16, 0, -0.10), "knee_r": Vector3(0.20, 0, 0), "leg_l": Vector3(0.06, 0, 0.05), "knee_l": Vector3(0.04, 0, 0)},
	"ji": {"hips": Vector3(0, -0.15, 0.03), "hips_y": -0.02, "torso": Vector3(-0.03, 0.08, -0.03), "grip": Vector3(-0.36, -0.24, 0.24), "aim": Vector3(1.50, 0, 0), "lh": 0.0,
		"leg_r": Vector3(-0.14, 0, -0.12), "knee_r": Vector3(0.18, 0, 0), "leg_l": Vector3(0.05, 0, 0.08), "knee_l": Vector3(0.04, 0, 0)},
}
const MANNER := {
	"xiangyu": {"heave": 1.7, "sway": 0.8, "look": 0.7, "walk": Vector3(-0.10, 0, 0), "pose": {"torso": Vector3(-0.14, 0.10, 0), "head": Vector3(0.10, 0.10, 0),
		"grip": Vector3(-0.27, -0.10, 0.20), "aim": Vector3(2.25, 0.10, 0), "leg_r": Vector3(-0.18, 0, -0.20), "leg_l": Vector3(0.08, 0, 0.18)}},
	"liubang": {"heave": 1.0, "sway": 2.2, "look": 1.7, "walk": Vector3(-0.08, 0, 0), "pose": {"hips": Vector3(0, -0.30, 0.09), "torso": Vector3(-0.09, 0.22, -0.10), "head": Vector3(0.02, 0.10, 0.12),
		"leg_r": Vector3(-0.30, 0, -0.18), "knee_r": Vector3(0.34, 0, 0), "leg_l": Vector3(0.08, 0, 0.0)}},
	"hanxin": {"heave": 0.9, "sway": 0.8, "look": 1.0},
	"fankuai": {"heave": 2.8, "sway": 1.3, "look": 0.8, "walk": Vector3(0.06, 0, 0), "pose": {"torso": Vector3(0.08, 0.10, 0), "leg_r": Vector3(-0.16, 0, -0.24), "leg_l": Vector3(0.10, 0, 0.22), "knee_l": Vector3(0.14, 0, 0)}},
	"zhangliang": {"heave": 0.6, "sway": 0.5, "look": 0.6, "pose": {"torso": Vector3(0.05, 0.05, 0), "head": Vector3(0.06, 0, 0), "arm_l": Vector3(-0.42, -0.30, 0.10), "elbow_l": Vector3(-1.45, -0.60, 0)}},
	"yuji": {"heave": 0.6, "sway": 1.3, "look": 1.1, "pose": {"torso": Vector3(-0.03, 0.18, 0.05), "head": Vector3(0.04, 0.12, -0.08), "arm_l": Vector3(0.05, 0, 0.18), "elbow_l": Vector3(-0.30, 0, 0)}},
}

var manner := {}
var at_ease := false             # 둘레에 적이 없다: 저마다의 쉬는 자세로 선다(부르는 쪽이 매 순간 적는다)
var squash := 1.0
var _sq_v := 0.0
var _lean := Vector2.ZERO        # 옆 · 앞으로 쏠린 만큼(라디안)
var _lean_v := Vector2.ZERO
var _last := Vector3.INF
var _vel := Vector2.ZERO
var _yaw := 0.0
var _hy := 0.0
var _t := 0.0
var _calm := 0.0
var _ease := 0.0
var _look := 0.0
var _look_to := 0.0
var _look_t := 0.0
var _rest := {}


func setup(who: String, weapon: String) -> void:
	manner = MANNER.get(who, {})
	_t = float(who.hash() % 628) * 0.01
	if weapon == "flag" or weapon == "none":
		return
	var long: bool = Arms.long(weapon)
	_rest = (EASE["ji"] if long else EASE["sword"]).duplicate()
	_rest.merge(BELT, true)
	if not long:
		_rest.merge(LOW, true)
	_rest.merge(manner.get("pose", {}), true)


## 진행 k(0~1)를 고른 빠르기에서 살아 있는 빠르기로. 맞는 때(hits)에서는 값이 그대로다
static func warp(k: float, hits: Array, heavy: bool) -> float:
	if not on or hits.is_empty() or k <= 0.0 or k >= 1.0:
		return k
	var a := 0.0
	for i in hits.size():
		var h: float = hits[i][0]
		if k < h:
			var u := (k - a) / maxf(h - a, 0.001)
			u = pow(u, 1.75 if heavy else 1.45) if i == 0 else lerpf(u, u * u * (3.0 - 2.0 * u), 0.5)
			return lerpf(a, h, u)
		a = h
	var v := (k - a) / maxf(1.0 - a, 0.001)
	return lerpf(a, 1.0, lerpf(v, v * v * (3.0 - 2.0 * v), 0.7))


## 자세 p를 바탕 자세 g에서 f배 멀어지게
static func swell(p: Dictionary, g: Dictionary, f: float) -> Dictionary:
	if not on or absf(f - 1.0) < 0.01:
		return p
	var out := p.duplicate()
	for jn in SWELL:
		if p.has(jn) or g.has(jn):
			var b: Vector3 = g.get(jn, Vector3.ZERO)
			out[jn] = b + ((p.get(jn, Vector3.ZERO) as Vector3) - b) * f
	if p.has("hips_y"):
		out["hips_y"] = float(p["hips_y"]) * f
	return out


## 눌림(-)과 늘어남(+). 1이면 몸 높이의 5% 안팎
func bump(k: float) -> void:
	_sq_v = clampf(_sq_v + k * 1.7, -3.4, 3.4)


func carry(doll: Node3D, pose: Dictionary, hips_y: float, delta: float) -> Dictionary:
	if not on or not doll.is_inside_tree():
		return pose
	delta = minf(delta, 0.04)
	_t += delta
	var gp := doll.global_position
	var yaw := doll.global_rotation.y
	if _last == Vector3.INF or gp.distance_to(_last) > 2.5:
		_last = gp
		_vel = Vector2.ZERO
		_hy = hips_y
	var v := Vector2(gp.x - _last.x, gp.z - _last.z) / delta
	var rise := clampf((gp.y - _last.y + hips_y - _hy) / delta, -9.0, 9.0)
	_last = gp
	_hy = hips_y
	var nv := _vel.lerp(v, 1.0 - exp(-26.0 * delta))
	var acc := (nv - _vel) / delta
	_vel = nv
	var turning := absf(angle_difference(_yaw, yaw)) / delta > 9.0      # 휘돌아 베는 중에는 쏠림을 재지 않는다
	_yaw = yaw
	var c := cos(yaw)
	var s := sin(yaw)
	var loc := Vector2(acc.x * c - acc.y * s, acc.x * s + acc.y * c).limit_length(70.0) if not turning else Vector2.ZERO
	# 용수철 둘: 쏠림(한 번 더 흔들리고 멎는다)과 눌림. 잘게 나누어 센다(느린 컴퓨터에서 터지지 않게)
	var n := maxi(1, ceili(delta / 0.009))
	var h := delta / n
	var want := 1.0 + clampf((absf(rise) - 1.2) * 0.016, 0.0, 0.07)
	for i in n:
		_lean_v += (-_lean * 135.0 - _lean_v * 6.4 - loc * 0.62) * h
		_lean += _lean_v * h
		_sq_v += (-(squash - want) * 520.0 - _sq_v * 17.0) * h
		squash += _sq_v * h
	_lean = _lean.limit_length(0.20)
	squash = clampf(squash, 0.88, 1.09)
	# 가만히 선 만큼 숨과 무게가 드러난다
	var still := _vel.length() < 0.5
	_calm = move_toward(_calm, 1.0 if still else 0.0, delta * (1.4 if still else 6.0))
	_ease = move_toward(_ease, 1.0 if at_ease and still and _calm > 0.9 and not _rest.is_empty() else 0.0, delta * (1.6 if at_ease and still else 9.0))
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = randf_range(1.6, 4.2)
		_look_to = randf_range(-0.34, 0.34) * float(manner.get("look", 1.0)) if randf() < 0.7 else 0.0
	_look = lerpf(_look, _look_to, 1.0 - exp(-4.5 * delta))
	var out := pose.duplicate()
	if _ease > 0.0:
		var e := _ease * _ease * (3.0 - 2.0 * _ease)
		for jn in _rest:
			if _rest[jn] is Vector3:
				out[jn] = (pose.get(jn, Vector3.ZERO) as Vector3).lerp(_rest[jn], e)
			else:
				out[jn] = lerpf(float(pose.get(jn, 1.0 if jn == "lh" else 0.0)), _rest[jn], e)
	var br := sin(_t * 1.9) * 0.017 * float(manner.get("heave", 1.0)) * _calm
	var sw := sin(_t * 0.62) * 0.022 * float(manner.get("sway", 1.0)) * _calm
	var step: Vector3 = manner.get("walk", Vector3.ZERO) * (1.0 - _calm)
	_add(out, "hips", Vector3(0, 0, sw))
	_add(out, "torso", Vector3(_lean.y - br, 0, -sw * 1.5 - _lean.x * 0.7) + step)
	_add(out, "head", Vector3(_lean.y * 0.8 + br * 0.7, _look * _calm * (0.4 + 0.6 * _ease), sw * 0.6 - _lean.x * 0.5) - step * 0.6)
	_add(out, "arm_r", Vector3(-_lean.y * 0.5 + br, 0, -absf(br) * 0.8))
	_add(out, "arm_l", Vector3(-_lean.y * 1.5 + br, 0, absf(br) * 0.8))
	_add(out, "elbow_l", Vector3(-absf(_lean.y) * 0.8, 0, 0))
	_add(out, "leg_r", Vector3(0, 0, -sw))
	_add(out, "leg_l", Vector3(0, 0, -sw))
	return out


static func _add(o: Dictionary, jn: String, v: Vector3) -> void:
	o[jn] = (o.get(jn, Vector3.ZERO) as Vector3) + v
