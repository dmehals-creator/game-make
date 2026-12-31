extends RefCounted
## 직접 움직이는 영웅 표: 모습·무기·몸짓·타고난 것. 새 영웅은 여기에 한 칸과 몸짓 표를 더한다.
## 한신의 몸짓은 hero.gd의 ACTIONS(검), 항우의 몸짓은 아래(극 — 두 손으로 쥐는 긴 자루).

const Wardrobe = preload("res://src/render/wardrobe.gd")
const Arms = preload("res://src/render/arms.gd")

## 자루 무기의 몸짓은 두 손 자리로 적는다(doll.gd의 grip·aim: 가슴 기준, 미터와 라디안)
static func _p(hips_yaw: float, torso: Vector3, grip: Vector3, pitch: float, yaw: float, hy: float, legs: Array, more := {}) -> Dictionary:
	var d := {
		"hips": Vector3(0, hips_yaw, 0), "hips_y": hy, "torso": torso, "head": Vector3(-torso.x * 0.6, -(torso.y + hips_yaw) * 0.55, 0),
		"grip": grip, "aim": Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0),
		"leg_r": Vector3(legs[0], 0, -0.12), "knee_r": Vector3(legs[1], 0, 0), "leg_l": Vector3(legs[2], 0, 0.12), "knee_l": Vector3(legs[3], 0, 0),
	}
	for k in more:
		d[k] = more[k]
	return d


# ---------- 항우: 극 ----------
static var _ji := {}


static func ji_guard() -> Dictionary:
	return _p(-0.3, Vector3(0.08, -0.4, 0), Vector3(-0.2, -0.42, 0.12), 14.0, 38.0, -0.08, [0.32, 0.35, -0.38, 0.35])


static func ji_block() -> Dictionary:
	return _p(-0.15, Vector3(0.06, 0.0, 0), Vector3(-0.3, -0.08, 0.36), 12.0, 88.0, -0.14, [0.35, 0.45, -0.4, 0.45], {"off": 0.6})


## 달릴 때: 극을 앞으로 겨눈 채
static func ji_run() -> Dictionary:
	return {"grip": Vector3(-0.24, -0.4, 0.04), "aim": Vector3(deg_to_rad(2.0), deg_to_rad(16.0), 0), "off": 0.42}


# ---------- 책사: 명령 깃발 ----------
## 자루를 곁에 세우고 왼손은 띠에 얹는다
static func flag_guard() -> Dictionary:
	return _p(-0.12, Vector3(0.02, -0.06, 0), Vector3(-0.36, -0.30, 0.26), 86.0, 0.0, -0.01, [0.05, 0.06, -0.10, 0.10],
		{"lh": 0.0, "arm_l": Vector3(0.10, 0.0, 0.16), "elbow_l": Vector3(-1.35, -0.55, 0.0)})


## 깃발을 하늘 높이 쳐든다
static func flag_raise() -> Dictionary:
	return _p(-0.3, Vector3(-0.10, -0.24, 0), Vector3(-0.24, 0.20, 0.34), 78.0, 14.0, 0.0, [0.28, 0.12, -0.34, 0.16], {"off": -0.42})


static func flag_run() -> Dictionary:
	return {"grip": Vector3(-0.32, -0.34, 0.16), "aim": Vector3(deg_to_rad(62.0), deg_to_rad(6.0), 0), "lh": 0.0}


## 다가온 적을 자루로 후려 떨친다(오른쪽에서 왼쪽으로)
static func flag_sweep(k: float) -> Dictionary:
	var yaw := lerpf(-104.0, 112.0, smoothstep(0.22, 0.72, k))
	return _p(deg_to_rad(yaw) * 0.32, Vector3(0.16, deg_to_rad(yaw) * 0.34, 0), Vector3(-0.10, -0.26, 0.36), 6.0, yaw * 0.40, -0.10, [-0.40, 0.42, 0.34, 0.42], {"off": -0.46})


static func _ji_moves() -> Dictionary:
	if not _ji.is_empty():
		return _ji
	var G := ji_guard()
	var step_r := [-0.55, 0.25, 0.45, 0.6]
	var step_l := [0.45, 0.6, -0.55, 0.25]
	var wide := [-0.35, 0.45, 0.35, 0.45]
	_ji = {
		# 오른쪽에서 왼쪽으로 크게 쓸기
		"l1": {"dur": 0.56, "lunge": 1.9, "cancel": 0.62, "swing": "swing_heavy", "hits": [[0.42, "arc", 4.1, 88.0, 4.8, 5.5, 0.8]], "keys": [
			[0.0, _p(-0.45, Vector3(0.05, -0.95, 0), Vector3(-0.2, -0.22, 0.18), 8.0, -28.0, -0.1, step_l)],
			[0.14, _p(-0.45, Vector3(0.05, -1.0, 0), Vector3(-0.2, -0.22, 0.16), 6.0, -34.0, -0.13, step_l)],
			[0.42, _p(0.1, Vector3(0.18, 0.1, 0), Vector3(-0.1, -0.26, 0.34), -4.0, 4.0, -0.18, step_r)],
			[0.68, _p(0.4, Vector3(0.15, 0.9, 0), Vector3(-0.12, -0.24, 0.32), 0.0, 48.0, -0.14, step_r)],
			[1.0, G]]},
		# 되받아 왼쪽에서 오른쪽으로
		"l2": {"dur": 0.56, "lunge": 1.9, "cancel": 0.62, "swing": "swing_heavy", "hits": [[0.42, "arc", 4.1, 88.0, 4.8, 5.5, 0.8]], "keys": [
			[0.0, _p(0.4, Vector3(0.1, 0.95, 0), Vector3(-0.14, -0.22, 0.3), 4.0, 52.0, -0.12, step_r)],
			[0.12, _p(0.42, Vector3(0.1, 1.0, 0), Vector3(-0.14, -0.22, 0.3), 5.0, 56.0, -0.14, step_r)],
			[0.42, _p(-0.05, Vector3(0.18, -0.1, 0), Vector3(-0.12, -0.26, 0.34), -4.0, 8.0, -0.18, step_l)],
			[0.7, _p(-0.45, Vector3(0.12, -1.0, 0), Vector3(-0.2, -0.22, 0.2), 2.0, -30.0, -0.14, step_l)],
			[1.0, G]]},
		# 머리 위에서 내리찍기
		"l3": {"dur": 0.68, "lunge": 2.6, "cancel": 0.66, "swing": "swing_heavy", "quake": 0.5, "hits": [[0.46, "arc", 4.5, 40.0, 7.5, 6.0, 3.0]], "keys": [
			[0.0, _p(-0.1, Vector3(-0.1, -0.2, 0), Vector3(-0.16, 0.12, 0.2), 95.0, 6.0, 0.0, [0.3, 0.3, -0.3, 0.3])],
			[0.2, _p(-0.1, Vector3(-0.28, -0.15, 0), Vector3(-0.14, 0.3, 0.05), 128.0, 4.0, 0.05, [0.35, 0.3, -0.5, 0.7])],
			[0.46, _p(0.05, Vector3(0.45, 0.1, 0), Vector3(-0.1, -0.22, 0.4), 2.0, 0.0, -0.22, step_l)],
			[0.74, _p(0.05, Vector3(0.52, 0.1, 0), Vector3(-0.1, -0.3, 0.36), -4.0, 0.0, -0.24, step_l)],
			[1.0, G]]},
		# 한 바퀴
		"l4": {"dur": 0.72, "lunge": 1.4, "cancel": 0.78, "spin": 1.0, "swing": "swing_heavy", "hits": [[0.45, "ring", 4.8, 180.0, 6.8, 8.0, 2.0]], "keys": [
			[0.0, _p(0.0, Vector3(0.12, -0.35, 0), Vector3(-0.16, -0.26, 0.3), 0.0, 10.0, -0.18, wide)],
			[0.5, _p(0.0, Vector3(0.16, 0.25, 0), Vector3(-0.12, -0.26, 0.34), -2.0, 26.0, -0.22, wide)],
			[0.8, _p(0.0, Vector3(0.14, 0.2, 0), Vector3(-0.14, -0.28, 0.3), 2.0, 26.0, -0.2, wide)],
			[1.0, G]]},
		# 어깨로 들이받기
		"h0": {"dur": 0.7, "lunge": 5.6, "lunge_from": 0.16, "lunge_to": 0.5, "cancel": 0.76, "heavy": true, "hits": [[0.28, "arc", 2.9, 75.0, 3.4, 12.0, 2.0], [0.48, "arc", 3.1, 75.0, 3.4, 13.0, 4.0]], "keys": [
			[0.0, _p(0.1, Vector3(0.2, 0.3, 0), Vector3(-0.26, -0.3, 0.1), 70.0, 40.0, -0.22, wide)],
			[0.24, _p(0.25, Vector3(0.45, 0.85, 0), Vector3(-0.24, -0.3, 0.14), 82.0, 30.0, -0.3, step_r)],
			[0.52, _p(0.25, Vector3(0.5, 0.9, 0), Vector3(-0.24, -0.3, 0.14), 84.0, 30.0, -0.3, [-0.9, 0.4, 0.7, 0.7])],
			[1.0, G]]},
		# 꿰뚫어 밀고 가기
		"h1": {"dur": 0.8, "lunge": 7.0, "lunge_from": 0.24, "lunge_to": 0.52, "cancel": 0.78, "heavy": true, "hits": [[0.42, "line", 5.8, 1.25, 9.5, 9.0, 1.0]], "keys": [
			[0.0, _p(-0.3, Vector3(0.05, -0.8, 0), Vector3(-0.26, -0.3, -0.05), 0.0, 58.0, -0.16, [0.4, 0.6, -0.4, 0.5])],
			[0.24, _p(-0.35, Vector3(0.12, -1.0, 0), Vector3(-0.28, -0.28, -0.16), -2.0, 72.0, -0.28, [0.5, 0.9, -0.5, 0.7])],
			[0.42, _p(0.1, Vector3(0.38, 0.1, 0), Vector3(-0.1, -0.2, 0.46), 14.0, -6.0, -0.28, [0.75, 0.4, -0.95, 0.35], {"off": 0.3})],
			[0.72, _p(0.1, Vector3(0.36, 0.1, 0), Vector3(-0.1, -0.2, 0.44), 14.0, -6.0, -0.26, [0.7, 0.4, -0.9, 0.35], {"off": 0.3})],
			[1.0, G]]},
		# 세 바퀴 돌며 나아가기
		"h2": {"dur": 1.2, "lunge": 5.2, "lunge_from": 0.08, "lunge_to": 0.84, "cancel": 0.88, "spin": 3.0, "heavy": true, "hits": [[0.24, "ring", 4.7, 180.0, 4.6, 7.0, 0.8], [0.46, "ring", 4.7, 180.0, 4.6, 7.0, 0.8], [0.7, "ring", 5.0, 180.0, 5.6, 10.0, 4.0]], "keys": [
			[0.0, _p(0.0, Vector3(0.1, -0.3, 0), Vector3(-0.18, -0.28, 0.26), 0.0, 8.0, -0.18, wide)],
			[0.2, _p(0.0, Vector3(0.18, 0.2, 0), Vector3(-0.1, -0.24, 0.36), -3.0, 28.0, -0.26, wide)],
			[0.82, _p(0.0, Vector3(0.16, 0.25, 0), Vector3(-0.1, -0.24, 0.36), 4.0, 28.0, -0.24, wide)],
			[1.0, G]]},
		# 뛰어올라 땅을 쪼개기
		"h3": {"dur": 1.0, "lunge": 5.8, "lunge_from": 0.08, "lunge_to": 0.48, "cancel": 0.88, "heavy": true, "quake": 1.0, "hits": [[0.52, "ring", 6.0, 180.0, 10.0, 9.0, 8.0]], "keys": [
			[0.0, _p(-0.1, Vector3(0.3, -0.2, 0), Vector3(-0.2, -0.4, 0.15), 30.0, 20.0, -0.35, [-0.6, 1.1, -0.6, 1.1])],
			[0.3, _p(0.0, Vector3(-0.3, 0, 0), Vector3(-0.14, 0.32, 0.0), 135.0, 0.0, 1.5, [-0.5, 1.3, -1.0, 1.6])],
			[0.4, _p(0.0, Vector3(-0.2, 0, 0), Vector3(-0.14, 0.3, 0.08), 120.0, 0.0, 1.1, [-0.4, 1.0, -0.9, 1.3])],
			[0.52, _p(0.0, Vector3(0.7, 0, 0), Vector3(-0.1, -0.24, 0.4), 18.0, 0.0, -0.42, [0.6, 1.2, -0.95, 0.7])],
			[0.8, _p(0.0, Vector3(0.66, 0, 0), Vector3(-0.1, -0.28, 0.38), 14.0, 0.0, -0.4, [0.6, 1.2, -0.95, 0.7])],
			[1.0, G]]},
		# 천 명을 쓸어 넘기기
		"h4": {"dur": 1.2, "lunge": 5.0, "lunge_from": 0.34, "lunge_to": 0.5, "cancel": 0.92, "heavy": true, "slowmo": true, "hits": [[0.48, "arc", 7.6, 105.0, 13.0, 12.0, 5.0]], "keys": [
			[0.0, _p(-0.4, Vector3(0.1, -0.8, 0), Vector3(-0.2, -0.24, 0.16), 4.0, -20.0, -0.2, step_l)],
			[0.34, _p(-0.55, Vector3(0.25, -1.2, 0), Vector3(-0.2, -0.24, 0.12), 2.0, -46.0, -0.34, [0.5, 0.9, -0.55, 0.7])],
			[0.48, _p(0.1, Vector3(0.3, 0.1, 0), Vector3(-0.08, -0.24, 0.38), -4.0, 4.0, -0.36, [-0.85, 0.6, 0.65, 0.7])],
			[0.64, _p(0.5, Vector3(0.22, 1.1, 0), Vector3(-0.12, -0.22, 0.32), 2.0, 56.0, -0.32, [-0.85, 0.6, 0.65, 0.7])],
			[0.86, _p(0.5, Vector3(0.2, 1.1, 0), Vector3(-0.12, -0.22, 0.32), 4.0, 58.0, -0.3, [-0.8, 0.6, 0.6, 0.7])],
			[1.0, G]]},
		# 힘은 산을 뽑고
		"ult": {"dur": 1.6, "lunge": 0.0, "cancel": 1.0, "heavy": true, "quake": 1.6, "hits": [[0.56, "ring", 12.0, 180.0, 46.0, 15.0, 10.0]], "keys": [
			[0.0, G],
			[0.16, _p(0.0, Vector3(0.35, 0, 0), Vector3(-0.28, -0.42, 0.24), 6.0, 86.0, -0.4, [-0.5, 0.9, -0.3, 0.9], {"off": 0.6})],
			[0.4, _p(0.0, Vector3(-0.35, 0, 0), Vector3(-0.3, 0.42, 0.12), 6.0, 88.0, 0.1, [-0.15, 0.15, 0.15, 0.15], {"off": 0.6})],
			[0.48, _p(0.0, Vector3(-0.38, 0, 0), Vector3(-0.2, 0.44, 0.02), 90.0, 40.0, 0.35, [-0.3, 0.8, -0.5, 1.0], {"off": 0.4})],
			[0.56, _p(0.0, Vector3(0.78, 0, 0), Vector3(-0.1, -0.26, 0.4), 20.0, 0.0, -0.48, [0.6, 1.3, -0.95, 0.75])],
			[0.88, _p(0.0, Vector3(0.74, 0, 0), Vector3(-0.1, -0.3, 0.38), 16.0, 0.0, -0.46, [0.6, 1.3, -0.95, 0.75])],
			[1.0, G]]},
		"dodge": {"dur": 0.42, "lunge": 4.4, "lunge_from": 0.0, "lunge_to": 0.7, "cancel": 0.72, "dodge": true, "hits": [], "keys": [
			[0.0, _p(0.0, Vector3(0.55, -0.2, 0), Vector3(-0.24, -0.34, 0.1), 30.0, 20.0, -0.34, [-0.9, 1.0, 0.5, 1.2])],
			[0.6, _p(0.0, Vector3(0.5, -0.2, 0), Vector3(-0.24, -0.34, 0.1), 30.0, 20.0, -0.3, [0.5, 1.1, -0.8, 0.9])],
			[1.0, G]]},
		"hit": {"dur": 0.3, "lunge": -0.8, "cancel": 1.0, "hits": [], "keys": [
			[0.0, _p(-0.1, Vector3(-0.35, -0.1, 0.12), Vector3(-0.28, -0.3, 0.16), 40.0, 45.0, -0.08, [0.3, 0.2, -0.2, 0.2])],
			[1.0, G]]},
		"order": {"dur": 0.75, "lunge": 0.0, "cancel": 0.5, "hits": [], "keys": [
			[0.0, G],
			[0.3, _p(-0.2, Vector3(-0.1, -0.1, 0), Vector3(-0.3, 0.16, 0.3), 66.0, 8.0, -0.05, [0.3, 0.3, -0.35, 0.3], {"lh": 0.0})],
			[0.8, _p(-0.2, Vector3(-0.1, -0.1, 0), Vector3(-0.3, 0.16, 0.3), 62.0, 8.0, -0.05, [0.3, 0.3, -0.35, 0.3], {"lh": 0.0})],
			[1.0, G]]},
	}
	return _ji


# ---------- 유방: 검과 발과 술독 ----------
static var _liu := {}


## 배운 칼이 아니라 저잣거리의 칼이다: 올려 베고, 내려찍고, 걷어차고, 술독을 던진다.
## h3는 젊은 날 술김에 길을 막은 흰 뱀을 벤 일(「고조본기」 "拔劍擊斬蛇"), 대기술은 뒷날 고향에서 부른 노래 「대풍가」
static func _liu_moves() -> Dictionary:
	if not _liu.is_empty():
		return _liu
	var G := {
		"hips": Vector3(0.0, -0.2, 0.0), "hips_y": -0.03, "torso": Vector3(-0.02, 0.1, 0.0), "head": Vector3(0.02, 0.08, 0.0),
		"arm_r": Vector3(-0.35, 0.2, -0.32), "elbow_r": Vector3(-0.5, 0.0, 0.0), "wrist_r": Vector3(0.35, 0.0, 0.0),
		"arm_l": Vector3(-0.1, 0.0, 0.5), "elbow_l": Vector3(-1.0, 0.0, 0.0),
		"leg_r": Vector3(-0.24, 0.0, -0.12), "knee_r": Vector3(0.22, 0.0, 0.0), "leg_l": Vector3(0.22, 0.0, 0.14), "knee_l": Vector3(0.2, 0.0, 0.0),
	}
	_liu = {
		"l1": {"dur": 0.37, "lunge": 1.5, "cancel": 0.56, "hits": [[0.38, "arc", 2.8, 70.0, 2.9, 3.5, 0.4]], "keys": [
			[0.0, {"torso": Vector3(0.25, -0.75, 0), "arm_r": Vector3(-0.15, -0.6, -0.5), "elbow_r": Vector3(-0.3, 0, 0), "wrist_r": Vector3(1.0, 0, 0), "arm_l": Vector3(-0.6, 0, 0.4), "hips": Vector3(0, -0.3, 0), "hips_y": -0.18, "leg_r": Vector3(-0.35, 0, -0.1), "knee_r": Vector3(0.6, 0, 0), "leg_l": Vector3(0.35, 0, 0.1), "knee_l": Vector3(0.6, 0, 0)}],
			[0.38, {"torso": Vector3(-0.05, 0.35, 0), "arm_r": Vector3(-1.85, 0.4, 0), "elbow_r": Vector3(-0.1, 0, 0), "wrist_r": Vector3(1.35, 0, 0), "arm_l": Vector3(0.3, 0, 0.6), "hips": Vector3(0, 0.2, 0), "hips_y": -0.06, "leg_r": Vector3(-0.6, 0, -0.05), "knee_r": Vector3(0.3, 0, 0), "leg_l": Vector3(0.45, 0, 0.05), "knee_l": Vector3(0.4, 0, 0)}],
			[0.66, {"torso": Vector3(-0.18, 0.75, 0), "arm_r": Vector3(-2.5, 0.9, 0.1), "elbow_r": Vector3(-0.3, 0, 0), "wrist_r": Vector3(0.9, 0, 0), "arm_l": Vector3(0.35, 0, 0.6), "hips": Vector3(0, 0.3, 0), "hips_y": -0.04, "leg_r": Vector3(-0.55, 0, -0.05), "knee_r": Vector3(0.3, 0, 0), "leg_l": Vector3(0.45, 0, 0.05), "knee_l": Vector3(0.35, 0, 0)}],
			[1.0, G]]},
		"l2": {"dur": 0.37, "lunge": 1.4, "cancel": 0.56, "hits": [[0.38, "arc", 2.8, 60.0, 3.0, 3.5, 0.0]], "keys": [
			[0.0, {"torso": Vector3(-0.2, 0.8, 0), "arm_r": Vector3(-2.7, 0.9, 0.1), "elbow_r": Vector3(-0.6, 0, 0), "wrist_r": Vector3(0.5, 0, 0), "arm_l": Vector3(-0.5, 0, 0.5), "hips_y": 0.0, "leg_r": Vector3(-0.4, 0, 0), "leg_l": Vector3(0.35, 0, 0)}],
			[0.38, {"torso": Vector3(0.35, -0.15, 0), "arm_r": Vector3(-1.2, -0.2, 0), "elbow_r": Vector3(-0.1, 0, 0), "wrist_r": Vector3(1.3, 0, 0), "arm_l": Vector3(0.2, 0, 0.6), "hips_y": -0.18, "leg_r": Vector3(0.35, 0, 0), "knee_r": Vector3(0.6, 0, 0), "leg_l": Vector3(-0.6, 0, 0), "knee_l": Vector3(0.35, 0, 0)}],
			[0.66, {"torso": Vector3(0.42, -0.6, 0), "arm_r": Vector3(-0.55, -0.65, -0.25), "elbow_r": Vector3(-0.1, 0, 0), "wrist_r": Vector3(1.05, 0, 0), "arm_l": Vector3(0.2, 0, 0.6), "hips_y": -0.18, "leg_r": Vector3(0.35, 0, 0), "knee_r": Vector3(0.6, 0, 0), "leg_l": Vector3(-0.6, 0, 0), "knee_l": Vector3(0.35, 0, 0)}],
			[1.0, G]]},
		# 앞발로 걷어차기: 방패도 밀린다
		"l3": {"dur": 0.42, "lunge": 1.7, "cancel": 0.6, "hits": [[0.42, "arc", 2.7, 48.0, 2.8, 8.5, 0.6]], "keys": [
			[0.0, {"torso": Vector3(-0.1, -0.35, 0), "leg_l": Vector3(0.4, 0, 0), "knee_l": Vector3(1.3, 0, 0), "arm_r": Vector3(-0.2, 0, -0.6), "wrist_r": Vector3(0.5, 0, 0), "arm_l": Vector3(-0.8, 0, 0.6), "hips_y": 0.0}],
			[0.42, {"torso": Vector3(-0.38, 0.15, 0), "leg_l": Vector3(-1.6, 0, 0.04), "knee_l": Vector3(0.05, 0, 0), "leg_r": Vector3(0.1, 0, 0), "knee_r": Vector3(0.25, 0, 0), "arm_l": Vector3(-0.2, 0, 1.0), "elbow_l": Vector3(-0.5, 0, 0), "arm_r": Vector3(0.5, 0, -0.7), "wrist_r": Vector3(0.6, 0, 0), "hips_y": 0.0}],
			[0.68, {"torso": Vector3(-0.2, 0.15, 0), "leg_l": Vector3(-1.1, 0, 0.04), "knee_l": Vector3(0.7, 0, 0), "arm_l": Vector3(-0.3, 0, 0.8), "arm_r": Vector3(0.3, 0, -0.6), "wrist_r": Vector3(0.5, 0, 0)}],
			[1.0, G]]},
		# 술독 던지기: 떨어진 자리의 적이 비틀거린다
		"h0": {"dur": 0.6, "lunge": 0.0, "cancel": 0.72, "heavy": true, "throw": {"dist": 7.0, "sec": 0.42}, "hits": [[0.44, "ring", 3.3, 180.0, 3.2, 5.0, 0.6]], "keys": [
			[0.0, {"torso": Vector3(0.1, 0.5, 0), "arm_l": Vector3(0.5, 0, 0.4), "elbow_l": Vector3(-1.2, 0, 0), "arm_r": Vector3(-0.2, 0, -0.4), "wrist_r": Vector3(0.4, 0, 0), "hips_y": -0.12, "leg_r": Vector3(-0.4, 0, 0), "leg_l": Vector3(0.4, 0, 0), "knee_l": Vector3(0.5, 0, 0)}],
			[0.26, {"torso": Vector3(-0.25, 0.75, 0), "arm_l": Vector3(-2.6, 0, 0.5), "elbow_l": Vector3(-1.1, 0, 0), "arm_r": Vector3(-0.4, 0, -0.5), "wrist_r": Vector3(0.4, 0, 0), "hips_y": -0.05, "leg_r": Vector3(-0.5, 0, 0), "knee_r": Vector3(0.3, 0, 0), "leg_l": Vector3(0.4, 0, 0), "knee_l": Vector3(0.6, 0, 0)}],
			[0.46, {"torso": Vector3(0.35, -0.45, 0), "arm_l": Vector3(-1.5, 0, 0.1), "elbow_l": Vector3(0, 0, 0), "arm_r": Vector3(0.4, 0, -0.5), "wrist_r": Vector3(0.5, 0, 0), "hips_y": -0.12, "leg_r": Vector3(0.4, 0, 0), "knee_r": Vector3(0.4, 0, 0), "leg_l": Vector3(-0.6, 0, 0), "knee_l": Vector3(0.3, 0, 0)}],
			[1.0, G]]},
		# 길을 막은 흰 뱀을 베다: 뛰어올라 앞으로 길게 가른다
		"h3": {"dur": 0.92, "lunge": 4.2, "lunge_from": 0.05, "lunge_to": 0.46, "cancel": 0.9, "heavy": true, "quake": 0.7, "hits": [[0.5, "line", 7.4, 1.5, 8.6, 6.0, 5.5]], "keys": [
			[0.0, {"torso": Vector3(0.2, 0, 0), "hips_y": -0.28, "arm_r": Vector3(-0.3, 0, -0.3), "wrist_r": Vector3(0.6, 0, 0), "knee_r": Vector3(0.9, 0, 0), "knee_l": Vector3(0.9, 0, 0), "leg_r": Vector3(-0.55, 0, 0), "leg_l": Vector3(-0.55, 0, 0)}],
			[0.3, {"torso": Vector3(-0.38, 0, 0), "hips_y": 1.15, "arm_r": Vector3(-3.0, 0, -0.1), "elbow_r": Vector3(-0.5, 0, 0), "wrist_r": Vector3(-0.3, 0, 0), "arm_l": Vector3(-2.9, 0, 0.1), "elbow_l": Vector3(-0.5, 0, 0), "leg_r": Vector3(-1.0, 0, 0), "knee_r": Vector3(1.7, 0, 0), "leg_l": Vector3(0.2, 0, 0), "knee_l": Vector3(1.1, 0, 0)}],
			[0.5, {"torso": Vector3(0.75, 0, 0), "hips_y": -0.4, "arm_r": Vector3(-0.75, 0, 0), "elbow_r": Vector3(0, 0, 0), "wrist_r": Vector3(0.75, 0, 0), "arm_l": Vector3(-0.75, 0.3, 0), "leg_r": Vector3(-0.95, 0, 0), "knee_r": Vector3(0.7, 0, 0), "leg_l": Vector3(0.65, 0, 0), "knee_l": Vector3(1.2, 0, 0)}],
			[0.82, {"torso": Vector3(0.7, 0, 0), "hips_y": -0.37, "arm_r": Vector3(-0.7, 0, 0), "elbow_r": Vector3(0, 0, 0), "wrist_r": Vector3(0.75, 0, 0), "arm_l": Vector3(-0.6, 0.3, 0), "leg_r": Vector3(-0.95, 0, 0), "knee_r": Vector3(0.7, 0, 0), "leg_l": Vector3(0.65, 0, 0), "knee_l": Vector3(1.2, 0, 0)}],
			[1.0, G]]},
		# 「대풍가」: 두 팔을 벌려 하늘을 부른다
		"ult": {"dur": 1.5, "lunge": 0.0, "cancel": 1.0, "heavy": true, "hits": [[0.52, "ring", 11.0, 180.0, 26.0, 13.0, 8.0]], "keys": [
			[0.0, G],
			[0.24, {"torso": Vector3(0.3, 0, 0), "head": Vector3(0.35, 0, 0), "hips_y": -0.22, "arm_r": Vector3(-0.7, 0.6, 0), "elbow_r": Vector3(-1.4, 0, 0), "wrist_r": Vector3(0.2, 0, 0), "arm_l": Vector3(-0.7, -0.6, 0), "elbow_l": Vector3(-1.4, 0, 0), "leg_r": Vector3(-0.5, 0, -0.1), "knee_r": Vector3(0.8, 0, 0), "leg_l": Vector3(0.2, 0, 0.1), "knee_l": Vector3(0.7, 0, 0)}],
			[0.52, {"torso": Vector3(-0.38, 0, 0), "head": Vector3(-0.35, 0, 0), "hips_y": 0.06, "arm_r": Vector3(-2.0, 0, -0.95), "elbow_r": Vector3(-0.05, 0, 0), "wrist_r": Vector3(0.9, 0, 0), "arm_l": Vector3(-2.0, 0, 0.95), "elbow_l": Vector3(-0.05, 0, 0), "leg_r": Vector3(-0.1, 0, -0.28), "leg_l": Vector3(0.1, 0, 0.28)}],
			[0.88, {"torso": Vector3(-0.34, 0, 0), "head": Vector3(-0.3, 0, 0), "hips_y": 0.03, "arm_r": Vector3(-1.9, 0, -1.05), "elbow_r": Vector3(-0.05, 0, 0), "wrist_r": Vector3(0.9, 0, 0), "arm_l": Vector3(-1.9, 0, 1.05), "elbow_l": Vector3(-0.05, 0, 0), "leg_r": Vector3(-0.1, 0, -0.28), "leg_l": Vector3(0.1, 0, 0.28)}],
			[1.0, G]]},
	}
	return _liu


# ---------- 우희: 쌍검 ----------
static var _yu := {}


## 두 팔을 따로 적는다: r·l = [위팔, 팔꿈치 x, 손목 x]. 왼팔은 오른팔과 거울(y·z의 부호가 반대)
static func _w(hips_yaw: float, torso: Vector3, r: Array, l: Array, hy: float, legs: Array, more := {}) -> Dictionary:
	var d := {
		"hips": Vector3(0, hips_yaw, 0), "hips_y": hy, "torso": torso, "head": Vector3(-torso.x * 0.6, -(torso.y + hips_yaw) * 0.5, 0),
		"arm_r": r[0], "elbow_r": Vector3(r[1], 0, 0), "wrist_r": Vector3(r[2], 0, 0),
		"arm_l": l[0], "elbow_l": Vector3(l[1], 0, 0), "wrist_l": Vector3(l[2], 0, 0),
		"leg_r": Vector3(legs[0], 0, -0.08), "knee_r": Vector3(legs[1], 0, 0), "leg_l": Vector3(legs[2], 0, 0.08), "knee_l": Vector3(legs[3], 0, 0),
	}
	for k in more:
		d[k] = more[k]
	return d


## 한 칼은 앞을 겨누고 한 칼은 하늘을 가리킨다
static func twin_guard() -> Dictionary:
	return _w(-0.32, Vector3(-0.04, 0.12, 0), [Vector3(-0.55, 0.15, -0.30), -0.40, 0.75], [Vector3(-1.95, 0.0, 0.62), -0.35, 1.35], -0.05, [-0.32, 0.18, 0.34, 0.42])


## 두 칼을 가슴 앞에서 엇갈려 막는다
static func twin_block() -> Dictionary:
	return _w(-0.1, Vector3(0.06, 0.05, 0), [Vector3(-1.05, 0.55, 0.10), -0.85, 0.35], [Vector3(-1.05, -0.55, -0.10), -0.85, 0.35], -0.14, [-0.35, 0.45, 0.36, 0.5])


## 두 칼을 날개처럼 뒤로 뉘고 달린다
static func twin_run(base: Dictionary, sp: float) -> Dictionary:
	base["arm_r"] = Vector3(0.62, 0.0, -0.52)
	base["elbow_r"] = Vector3(-0.25, 0, 0)
	base["wrist_r"] = Vector3(1.75, 0, 0)
	base["arm_l"] = Vector3(0.62, 0.0, 0.52)
	base["elbow_l"] = Vector3(-0.25, 0, 0)
	base["wrist_l"] = Vector3(1.75, 0, 0)
	for k in ["leg_r", "leg_l"]:
		base[k] = (base[k] as Vector3) * 0.82
	base["torso"] = (base["torso"] as Vector3) + Vector3(0.14, 0, 0) * sp
	return base


## 검무: 멈추지 않고 도는 두 칼. 한 번은 가볍지만 자주 닿고, 맞지 않고 이어 갈수록 빠르고 넓어진다(gift.gd)
static func _yu_moves() -> Dictionary:
	if not _yu.is_empty():
		return _yu
	var G := twin_guard()
	var sr := [-0.55, 0.2, 0.45, 0.55]
	var sl := [0.45, 0.55, -0.55, 0.2]
	var open := [-0.30, 0.35, 0.30, 0.35]
	var ST := 1.42                 # 칼날이 팔을 곧게 이어 뻗는 손목
	_yu = {
		# 벌린 두 칼이 가위처럼 앞에서 엇갈린다
		"l1": {"dur": 0.34, "lunge": 1.5, "cancel": 0.55, "hits": [[0.32, "arc", 2.7, 80.0, 1.7, 2.4, 0.0], [0.50, "arc", 2.7, 80.0, 1.6, 2.6, 0.0]], "keys": [
			[0.0, _w(-0.2, Vector3(-0.08, -0.35, 0), [Vector3(-1.25, -1.15, -0.25), -0.1, ST], [Vector3(-1.45, 1.05, 0.25), -0.1, ST], -0.05, [-0.3, 0.3, 0.3, 0.3])],
			[0.36, _w(0.15, Vector3(0.12, 0.25, 0), [Vector3(-1.42, 0.35, 0), 0.0, ST], [Vector3(-1.62, 0.15, 0), 0.0, ST], -0.13, sr)],
			[0.62, _w(0.2, Vector3(0.14, 0.45, 0), [Vector3(-1.30, 0.95, 0.1), -0.05, 1.3], [Vector3(-1.55, -0.90, -0.1), -0.05, 1.3], -0.13, sr)],
			[1.0, G]]},
		# 엇갈린 칼을 되돌려 양옆으로 연다
		"l2": {"dur": 0.34, "lunge": 1.4, "cancel": 0.55, "hits": [[0.34, "arc", 2.8, 95.0, 2.9, 3.4, 0.0]], "keys": [
			[0.0, _w(0.2, Vector3(0.16, 0.2, 0), [Vector3(-1.30, 1.0, 0.1), -0.1, 1.3], [Vector3(-1.50, -0.95, -0.1), -0.1, 1.3], -0.14, sr)],
			[0.36, _w(-0.1, Vector3(-0.02, 0.0, 0), [Vector3(-1.45, -0.45, -0.1), 0.0, ST], [Vector3(-1.45, 0.45, 0.1), 0.0, ST], -0.10, sl)],
			[0.64, _w(-0.15, Vector3(-0.16, 0.0, 0), [Vector3(-1.35, -1.25, -0.2), 0.0, 1.3], [Vector3(-1.35, 1.25, 0.2), 0.0, 1.3], -0.08, sl)],
			[1.0, G]]},
		# 한 바퀴 돌며 두 칼을 나란히 쓸어 간다
		"l3": {"dur": 0.44, "lunge": 1.6, "cancel": 0.62, "spin": 1.0, "hits": [[0.46, "ring", 2.9, 180.0, 3.2, 3.6, 0.0]], "keys": [
			[0.0, _w(-0.2, Vector3(0.05, -0.5, 0), [Vector3(-1.45, -0.9, -0.1), 0.0, ST], [Vector3(-1.50, -0.35, 0), -0.25, ST], -0.10, open)],
			[0.5, _w(0.0, Vector3(0.10, 0.15, 0), [Vector3(-1.50, -0.55, -0.3), 0.0, ST], [Vector3(-1.62, 0.95, 0.35), 0.0, ST], -0.16, open)],
			[0.84, _w(0.0, Vector3(0.06, 0.25, 0), [Vector3(-1.45, -0.35, -0.3), -0.05, 1.3], [Vector3(-1.62, 1.05, 0.35), 0.0, 1.35], -0.13, open)],
			[1.0, G]]},
		# 뛰어 두 칼을 함께 내리긋는다
		"l4": {"dur": 0.5, "lunge": 2.2, "cancel": 0.70, "hits": [[0.46, "arc", 3.2, 55.0, 4.6, 4.5, 2.2]], "keys": [
			[0.0, _w(0.0, Vector3(-0.2, 0, 0), [Vector3(-2.6, 0, -0.35), -0.3, 0.9], [Vector3(-2.6, 0, 0.35), -0.3, 0.9], 0.10, [-0.5, 0.9, 0.2, 0.7])],
			[0.24, _w(0.0, Vector3(-0.3, 0, 0), [Vector3(-3.0, 0, -0.35), -0.4, 0.5], [Vector3(-3.0, 0, 0.35), -0.4, 0.5], 0.46, [-0.9, 1.4, 0.2, 1.2])],
			[0.48, _w(0.0, Vector3(0.5, 0, 0), [Vector3(-1.15, 0.05, -0.12), 0.0, 1.2], [Vector3(-1.15, -0.05, 0.12), 0.0, 1.2], -0.28, [-0.9, 0.7, 0.55, 1.1])],
			[0.72, _w(0.0, Vector3(0.52, 0, 0), [Vector3(-0.65, 0, -0.30), 0.0, 1.1], [Vector3(-0.65, 0, 0.30), 0.0, 1.1], -0.28, [-0.9, 0.7, 0.55, 1.1])],
			[1.0, G]]},
		# 사뿐히 물러나며 아래에서 위로 가른다
		"h0": {"dur": 0.52, "lunge": -2.8, "lunge_from": 0.10, "lunge_to": 0.56, "cancel": 0.70, "heavy": true, "hits": [[0.30, "arc", 3.2, 75.0, 3.6, 6.5, 2.6]], "keys": [
			[0.0, _w(0.0, Vector3(0.38, 0, 0), [Vector3(-0.35, 0.35, -0.25), 0.0, 1.1], [Vector3(-0.35, -0.35, 0.25), 0.0, 1.1], -0.24, [-0.5, 0.8, 0.4, 0.7])],
			[0.32, _w(0.0, Vector3(-0.15, 0, 0), [Vector3(-1.85, 0, -0.30), 0.0, ST], [Vector3(-1.85, 0, 0.30), 0.0, ST], 0.12, [-0.5, 0.7, 0.3, 0.8])],
			[0.60, _w(0.0, Vector3(-0.32, 0, 0), [Vector3(-2.55, 0, -0.70), 0.0, 1.1], [Vector3(-2.55, 0, 0.70), 0.0, 1.1], 0.02, [-0.45, 0.35, 0.45, 0.35])],
			[1.0, G]]},
		# 두 칼을 나란히 내지르며 꿰뚫는다
		"h1": {"dur": 0.6, "lunge": 6.4, "lunge_from": 0.20, "lunge_to": 0.48, "cancel": 0.74, "heavy": true, "hits": [[0.40, "line", 3.9, 1.0, 5.4, 6.0, 0.6]], "keys": [
			[0.0, _w(-0.1, Vector3(0.05, -0.2, 0), [Vector3(-0.3, 0, -0.25), -1.7, 0.4], [Vector3(-0.3, 0, 0.25), -1.7, 0.4], -0.14, [0.3, 0.5, -0.3, 0.4])],
			[0.24, _w(-0.1, Vector3(0.15, -0.25, 0), [Vector3(-0.1, 0, -0.25), -1.95, 0.3], [Vector3(-0.1, 0, 0.25), -1.95, 0.3], -0.26, [0.45, 0.8, -0.45, 0.6])],
			[0.42, _w(0.0, Vector3(0.45, 0, 0), [Vector3(-1.75, 0.10, 0), 0.0, 1.45], [Vector3(-1.75, -0.10, 0), 0.0, 1.45], -0.28, [-0.95, 0.35, 0.75, 0.4])],
			[0.74, _w(0.0, Vector3(0.42, 0, 0), [Vector3(-1.72, 0.10, 0), 0.0, 1.45], [Vector3(-1.72, -0.10, 0), 0.0, 1.45], -0.26, [-0.9, 0.35, 0.7, 0.4])],
			[1.0, G]]},
		# 돌고 돌며 나아가는 춤
		"h2": {"dur": 1.0, "lunge": 5.0, "lunge_from": 0.06, "lunge_to": 0.86, "cancel": 0.86, "spin": 3.0, "heavy": true,
			"hits": [[0.20, "ring", 3.3, 180.0, 2.5, 3.2, 0.0], [0.38, "ring", 3.4, 180.0, 2.5, 3.2, 0.0], [0.56, "ring", 3.5, 180.0, 2.6, 3.4, 0.6], [0.76, "ring", 3.8, 180.0, 4.0, 7.0, 2.6]], "keys": [
			[0.0, _w(-0.2, Vector3(0.1, -0.3, 0), [Vector3(-1.40, -0.8, -0.2), -0.1, ST], [Vector3(-1.40, 0.4, 0.2), -0.3, ST], -0.12, open)],
			[0.22, _w(0.0, Vector3(0.14, 0.1, 0), [Vector3(-1.50, -1.10, -0.15), 0.0, ST], [Vector3(-1.62, 1.10, 0.25), 0.0, ST], -0.18, [-0.35, 0.5, 0.3, 0.45])],
			[0.52, _w(0.0, Vector3(-0.05, 0.1, 0), [Vector3(-1.75, -1.10, -0.35), 0.0, ST], [Vector3(-1.35, 1.10, 0.05), 0.0, ST], -0.05, [-0.2, 0.25, 0.35, 0.8])],
			[0.82, _w(0.0, Vector3(0.18, 0.1, 0), [Vector3(-1.40, -1.10, -0.05), 0.0, ST], [Vector3(-1.75, 1.10, 0.35), 0.0, ST], -0.20, [-0.4, 0.5, 0.35, 0.5])],
			[1.0, G]]},
		# 하늘로 솟아 돌며 내려앉는다
		"h3": {"dur": 0.94, "lunge": 3.8, "lunge_from": 0.06, "lunge_to": 0.48, "cancel": 0.88, "spin": 2.0, "heavy": true, "hits": [[0.52, "ring", 4.7, 180.0, 6.4, 7.0, 6.0]], "keys": [
			[0.0, _w(0.0, Vector3(0.3, 0, 0), [Vector3(0.3, 0, -0.4), -0.2, 1.0], [Vector3(0.3, 0, 0.4), -0.2, 1.0], -0.30, [-0.6, 1.1, -0.6, 1.1])],
			[0.30, _w(0.0, Vector3(-0.2, 0, 0), [Vector3(-2.2, 0, -0.9), 0.0, ST], [Vector3(-2.2, 0, 0.9), 0.0, ST], 1.45, [-0.35, 0.7, 0.25, 1.2])],
			[0.42, _w(0.0, Vector3(0.0, 0, 0), [Vector3(-1.7, 0, -1.0), 0.0, ST], [Vector3(-1.7, 0, 1.0), 0.0, ST], 1.0, [-0.5, 0.8, 0.3, 1.0])],
			[0.52, _w(0.0, Vector3(0.45, 0, 0), [Vector3(-0.95, -0.6, -0.5), 0.0, 1.2], [Vector3(-0.95, 0.6, 0.5), 0.0, 1.2], -0.34, [-0.95, 0.9, 0.7, 1.3])],
			[0.80, _w(0.0, Vector3(0.42, 0, 0), [Vector3(-0.65, -0.8, -0.6), 0.0, 1.1], [Vector3(-0.65, 0.8, 0.6), 0.0, 1.1], -0.33, [-0.95, 0.9, 0.7, 1.3])],
			[1.0, G]]},
		# 꽃잎처럼 흩뿌리는 다섯 칼
		"h4": {"dur": 1.18, "lunge": 6.0, "lunge_from": 0.62, "lunge_to": 0.76, "cancel": 0.92, "heavy": true,
			"hits": [[0.14, "arc", 3.3, 75.0, 2.4, 1.6, 0.0], [0.26, "arc", 3.3, 75.0, 2.4, 1.6, 0.0], [0.38, "arc", 3.3, 75.0, 2.4, 1.6, 0.0], [0.50, "arc", 3.4, 75.0, 2.8, 2.0, 0.8], [0.72, "line", 7.2, 1.7, 8.6, 6.0, 3.0]], "keys": [
			[0.0, _w(-0.2, Vector3(0.05, -0.5, 0), [Vector3(-1.3, -1.1, -0.2), 0.0, ST], [Vector3(-0.9, 0.4, 0.3), -0.8, 1.0], -0.12, sr)],
			[0.14, _w(0.15, Vector3(0.12, 0.5, 0), [Vector3(-1.45, 0.8, 0), 0.0, ST], [Vector3(-1.2, 0.9, 0.3), -0.2, ST], -0.14, sr)],
			[0.26, _w(-0.1, Vector3(0.12, -0.5, 0), [Vector3(-1.5, -0.9, -0.3), -0.1, 1.3], [Vector3(-1.45, -0.8, 0), 0.0, ST], -0.15, sr)],
			[0.38, _w(0.15, Vector3(0.12, 0.45, 0), [Vector3(-1.6, 0.8, 0.1), 0.0, ST], [Vector3(-1.4, 1.0, 0.3), 0.0, ST], -0.15, sl)],
			[0.50, _w(0.0, Vector3(-0.1, 0, 0), [Vector3(-1.8, -0.9, -0.4), 0.0, ST], [Vector3(-1.8, 0.9, 0.4), 0.0, ST], -0.05, sl)],
			[0.62, _w(-0.1, Vector3(0.2, -0.3, 0), [Vector3(-0.2, 0, -0.4), -1.6, 0.4], [Vector3(-0.2, 0, 0.4), -1.6, 0.4], -0.28, [0.5, 0.9, -0.5, 0.7])],
			[0.74, _w(0.0, Vector3(0.40, 0.0, 0), [Vector3(-1.55, -0.75, -0.2), 0.0, ST], [Vector3(-1.55, 0.75, 0.2), 0.0, ST], -0.32, [-0.95, 0.35, 0.8, 0.5])],
			[0.90, _w(0.0, Vector3(0.36, 0.0, 0), [Vector3(-1.45, -1.05, -0.3), 0.0, ST], [Vector3(-1.45, 1.05, 0.3), 0.0, ST], -0.30, [-0.9, 0.35, 0.75, 0.5])],
			[1.0, G]]},
		# 우미인무: 사방의 노래를 베는 춤
		"ult": {"dur": 2.0, "lunge": 0.0, "cancel": 1.0, "spin": 5.0, "heavy": true,
			"hits": [[0.22, "ring", 5.0, 180.0, 7.0, 3.0, 0.8], [0.38, "ring", 7.0, 180.0, 8.0, 3.0, 0.8], [0.54, "ring", 9.0, 180.0, 9.0, 3.5, 1.2], [0.76, "ring", 11.5, 180.0, 18.0, 13.0, 8.0]], "keys": [
			[0.0, G],
			[0.14, _w(0.0, Vector3(0.25, 0, 0), [Vector3(-0.9, 0.7, 0), -0.8, 1.0], [Vector3(-0.9, -0.7, 0), -0.8, 1.0], -0.25, [-0.35, 0.6, 0.3, 0.6])],
			[0.34, _w(0.0, Vector3(0.05, 0, 0), [Vector3(-1.45, -1.20, -0.1), 0.0, ST], [Vector3(-1.70, 1.20, 0.3), 0.0, ST], -0.10, [-0.25, 0.3, 0.25, 0.5])],
			[0.56, _w(0.0, Vector3(-0.15, 0, 0), [Vector3(-2.0, -0.9, -0.6), 0.0, ST], [Vector3(-1.35, 1.2, 0.1), 0.0, ST], 0.10, [-0.15, 0.2, 0.45, 1.1])],
			[0.72, _w(0.0, Vector3(-0.32, 0, 0), [Vector3(-2.7, 0, -0.5), 0.0, 1.2], [Vector3(-2.7, 0, 0.5), 0.0, 1.2], 0.30, [-0.1, 0.1, 0.35, 0.9])],
			[0.80, _w(0.0, Vector3(0.30, 0, 0), [Vector3(-1.2, -1.0, -0.4), 0.0, ST], [Vector3(-1.2, 1.0, 0.4), 0.0, ST], -0.32, [-0.95, 0.8, 0.7, 1.2])],
			[0.94, _w(0.0, Vector3(0.26, 0, 0), [Vector3(-1.1, -1.1, -0.5), 0.0, 1.3], [Vector3(-1.1, 1.1, 0.5), 0.0, 1.3], -0.30, [-0.95, 0.8, 0.7, 1.2])],
			[1.0, G]]},
		"dodge": {"dur": 0.42, "lunge": 4.9, "lunge_from": 0.0, "lunge_to": 0.72, "cancel": 0.70, "spin": 1.0, "dodge": true, "hits": [], "keys": [
			[0.0, _w(0.0, Vector3(0.3, 0, 0), [Vector3(0.4, 0, -0.6), -0.1, 1.5], [Vector3(0.4, 0, 0.6), -0.1, 1.5], -0.18, [-0.5, 0.7, 0.4, 0.8])],
			[0.5, _w(0.0, Vector3(0.1, 0, 0), [Vector3(-0.3, 0, -1.1), 0.0, ST], [Vector3(-0.3, 0, 1.1), 0.0, ST], -0.05, [0.2, 0.6, -0.3, 0.5])],
			[1.0, G]]},
		"hit": {"dur": 0.32, "lunge": -1.2, "cancel": 1.0, "hits": [], "keys": [
			[0.0, _w(0.0, Vector3(-0.42, 0.2, 0.15), [Vector3(0.3, 0, -0.7), -0.2, 0.8], [Vector3(0.2, 0, 0.8), -0.3, 0.8], -0.08, [0.3, 0.2, -0.2, 0.2])],
			[1.0, G]]},
		"order": {"dur": 0.7, "lunge": 0.0, "cancel": 0.5, "hits": [], "keys": [
			[0.0, G],
			[0.3, _w(-0.1, Vector3(-0.12, 0.1, 0), [Vector3(-2.55, 0, -0.2), 0.0, 1.3], [Vector3(-0.5, 0, 0.9), -0.2, 1.4], -0.02, [-0.3, 0.1, 0.3, 0.3])],
			[0.8, _w(-0.1, Vector3(-0.12, 0.1, 0), [Vector3(-2.50, 0, -0.2), 0.0, 1.3], [Vector3(-0.5, 0, 0.9), -0.2, 1.4], -0.02, [-0.3, 0.1, 0.3, 0.3])],
			[1.0, G]]},
	}
	return _yu


## 방패를 든 왼팔: 가슴 앞에 비스듬히 세운다(검의 자세에 얹는다)
const SHIELD_ARM := {"arm_l": Vector3(-0.62, 0.10, 0.30), "elbow_l": Vector3(-1.30, -0.55, 0.0), "wrist_l": Vector3.ZERO}
const SHIELD_UP := {"arm_l": Vector3(-1.15, -0.25, 0.20), "elbow_l": Vector3(-1.25, -0.60, 0.0), "wrist_l": Vector3.ZERO, "torso": Vector3(0.16, -0.35, 0.0)}


## 영웅의 몸짓 표(여기 없는 몸짓은 hero.gd가 검의 몸짓을 쓴다). kind = 지금 쥔 무기의 종류
static func moves(id: String, kind := "") -> Dictionary:
	match id:
		"yuji":
			return _yu_moves()
		"xiangyu":
			return _ji_moves()
		"liubang":
			return _liu_moves()
	return _ji_moves() if Arms.long(kind if kind != "" else Arms.of(id)) else {}


# ---------- 영웅 표 ----------
## traits: "command" 한신 — 떨어져 홀로 싸우면 약해지고 부대 곁에서 숨을 고른다
##         "wanren" 항우 만인적(萬人敵) — 에워싸일수록 세지고, 곁의 부대가 그를 따라 힘을 낸다
##         "deren" 유방 득인(得人) — 곁의 군사가 흔들리지 않고, 동료의 필살기가 곱절로 빨리 찬다
##         "jianwu" 우희 검무(劍舞) — 맞지 않고 이어 갈수록 칼이 빨라지고 넓어진다
const TABLE := {
	"hanxin": {"name": "한신", "hanja": "韓信", "weapon": "sword", "scale": 1.08, "hp": 320.0, "speed": 6.6, "trait": "command",
		"ult": "배수일격", "ult_hanja": "背水一擊", "shake": 1.0, "momentum": 1.0, "burst": ["奮", "떨쳐 내기"]},
	"xiangyu": {"name": "항우", "hanja": "項羽", "weapon": "ji", "scale": 1.24, "hp": 420.0, "speed": 6.0, "trait": "wanren",
		"ult": "역발산기개세", "ult_hanja": "力拔山兮氣蓋世", "shake": 1.7, "momentum": 0.62,
		"cleave": [8, 15], "wall": 0.3, "burst": ["叱", "꾸짖어 물리치다"]},
	"liubang": {"name": "유방", "hanja": "劉邦", "weapon": "sword", "scale": 1.1, "hp": 300.0, "speed": 6.5, "trait": "deren",
		"ult": "대풍가", "ult_hanja": "大風歌", "shake": 1.1, "momentum": 1.0, "cleave": [5, 9], "wall": 0.55,
		"burst": ["呼", "사람을 부르다"]},
	"yuji": {"name": "우희", "hanja": "虞姬", "weapon": "twin", "scale": 1.0, "hp": 250.0, "speed": 7.2, "trait": "jianwu",
		"ult": "우미인무", "ult_hanja": "虞美人舞", "shake": 0.75, "momentum": 1.0, "cleave": [5, 10], "wall": 0.6,
		"burst": ["旋", "소매를 떨치다"]},
}


## 칼 대신 말과 붓으로 싸우는 사람들: 몸소 앞장서지 않는다
const SCHOLAR := ["zhangliang", "xiaohe", "liyiji", "chenping", "lujia", "shusuntong", "fanzeng", "suihe", "kuaitong", "lizuoche"]
const FRONT_STR := 60           # 무력이 이만하면 대장으로 나가 몸소 싸운다
const ROBE_STR := 46            # 무력이 이에 못 미치면 갑옷 없이 긴 옷으로 선다


## 긴 옷을 입고 서는 사람인가(책사 · 선비 · 장사꾼 · 의원 …)
static func scholar(id: String) -> bool:
	return id in SCHOLAR or not TABLE.has(id) and int(char_of(id).get("str", 60)) < ROBE_STR


static func info(id: String) -> Dictionary:
	if TABLE.has(id):
		return TABLE[id]
	return _made(id)


## 표에 없는 장수가 몸소 앞장설 때: 무력으로 몸과 체력을, 필살기 표(data/skills.json)로 대기술의 이름을 정한다
static func _made(id: String) -> Dictionary:
	var c := char_of(id)
	if c.is_empty():
		return TABLE["hanxin"]
	var k := clampf((float(c["str"]) - FRONT_STR) / 40.0, 0.0, 1.0)
	var kind := Arms.of(id)
	var ji := Arms.long(kind)
	var sk: Dictionary = load("res://src/battle/companion.gd").info(id)
	return {"name": String(c.name), "hanja": String(c.get("hanja", "")), "weapon": kind, "scale": lerpf(1.05, 1.17, k), "hp": roundf(lerpf(250.0, 350.0, k)),
		"speed": 6.2 if ji else 6.6, "trait": "command", "ult": String(sk.get("name", "일기당천")), "ult_hanja": String(sk.get("hanja", "一騎當千")), "shake": 1.2 if ji else 1.0,
		"momentum": 0.85 if ji else 1.0, "cleave": [6, 11] if ji else [5, 9], "wall": 0.45 if ji else 0.55, "burst": ["奮", "떨쳐 내기"]}


static func char_of(id: String) -> Dictionary:
	if Game.world != null and Game.world.chars.has(id):
		return Game.world.chars[id]
	return World.sample_char(id)


## 대장으로 나가면 몸소 싸울 수 있는 사람인가
static func can_front(id: String) -> bool:
	return TABLE.has(id) or not id in SCHOLAR and int(char_of(id).get("str", 0)) >= FRONT_STR


static func look(id: String) -> Dictionary:
	var l := _look(id)
	l.merge(Wardrobe.of(id), true)          # 초상의 얼굴과 머리
	l["main"] = true                        # 망토를 가장 곱게
	return l


## 몸을 따로 빚어 붓으로 칠한 사람(유방 · 항우 · 한신)은 부장으로 서든 적으로 나오든 그 몸 그대로다(12/31, M4-10).
## l = 그 자리의 차림(무기와 깃발은 그대로 둔다) · side = 그 편의 빛. 몸의 색은 구워져 있으므로, 제 나라가 아닌 편에 섰으면 망토만 그 편의 빛으로 물들인다
static func paint(l: Dictionary, id: String, side: Color) -> void:
	if id == "" or not ResourceLoader.exists("res://assets/bodies/%s.res" % id):
		return
	var own := look(id)
	var off := 1.0 if side.s < 0.34 else absf(fposmod((own["hem"] as Color).h - side.h + 0.5, 1.0) - 0.5)          # 먹빛 · 잿빛 나라는 늘 다른 편으로 본다
	if off > 0.07:
		own["cape"] = side.darkened(0.12)
		own.erase("lining")
	for k in ["weapon", "arts", "glyph", "flag"]:
		if l.has(k):
			own[k] = l[k]
	l.merge(own, true)


static func _look(id: String) -> Dictionary:
	if id == "xiangyu":
		return {"cloth": Color("#1f4c57"), "armor": Color(0.150, 0.145, 0.146), "trim": Color("#a57c3a"), "cape": Color("#1d1a1b"), "lining": Color("#1c4450"), "torn": 1.0, "cap": true, "weapon": "ji",
			"hem": Color("#245a63")}          # hem: 쇳조각을 엮은 끈과 테두리 비단의 바탕. 초나라의 쪽빛(12/31, M4-10 — 한나라의 붉은빛과 갈린다)
	if id == "liubang":
		return {"cloth": Color("#701d1c"), "armor": Color(0.235, 0.225, 0.222), "trim": Color("#c0953c"), "cape": Color("#851f23"), "torn": 0.45, "head": "bun", "hem": Color("#ad241f"),
			"band": Color("#a3211b"), "beard": 1, "weapon": "sword"}
	if id == "yuji":
		return {"cloth": Color("#7c1836"), "trim": Color("#b5914c"), "cape": null, "armored": false, "lady": true, "hem": Color("#2b2830"), "hair": Color("#1a1719"),
			"inner": Color("#d8d1c2"), "sash": Color("#6f9c88"), "ribbon": Color("#b8312c"), "jade": Color("#7fb493"), "skin": Color("#e6cbb4"), "weapon": "twin"}
	if not TABLE.has(id) and id != "":
		# 다른 장수들: 갑옷 아래의 옷과 망토는 우리 군사의 색
		return {"cloth": Game.ours.darkened(0.14), "armor": Color(0.160, 0.138, 0.122), "trim": Color("#a98a45"), "cape": Game.ours.darkened(0.06), "hem": Game.ours.darkened(0.3), "torn": 0.5, "cap": true, "head": "crest",
			"weapon": Arms.of(id)}
	return {"cloth": Color("#8c211d"), "armor": Color(0.155, 0.130, 0.116), "trim": Game.GOLD, "cape": Color("#92221f"), "hem": Color("#6d1c22"), "torn": 0.65, "cap": true, "weapon": "sword"}
