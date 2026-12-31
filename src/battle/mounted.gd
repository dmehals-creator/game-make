extends RefCounted
## 말 위의 몸짓(일기토, 12/31 M4-9): 무기마다 싸우는 법이 다르다. saddle.gd가 이 표를 쓰고, 다리와 엉덩이는 안장이 정한다(여기 적지 않는다).
##   베기 cut 장검 · 고리칼 · 쌍검      어깨 너머에서 내려 베고, 등자를 딛고 일어서서 내려친다
##   방패 shield 검과 방패              방패로 받아 밀치고 그 틈에 벤다
##   찌르기 thrust 창 · 긴 피 · 작살창   팔을 뒤로 뺐다 곧게 꿰찌른다. 자루로 후려치기도 한다
##   걸기 hook 극 · 과                  크게 돌려 걸어 당긴다
##   내려찍기 chop 큰 도끼 · 철퇴        어깨에 메었다가 무겁게 내려찍는다
## 자루 무기의 자세는 doll.gd의 grip(오른손 자리, 가슴 기준 미터) · aim(날이 향하는 쪽, 라디안). rise = 등자를 딛고 일어서는 높이(미터)

const Heroes = preload("res://src/hero/heroes.gd")
const Hero = preload("res://src/hero/hero.gd")

const WAY := {"sword": "cut", "dao": "cut", "twin": "twin", "shield": "shield", "spear": "thrust", "pi": "thrust", "fork": "thrust", "ji": "hook", "ge": "hook", "axe": "chop", "hammer": "chop"}
const SWING := {"cut": "swing", "twin": "swing", "shield": "swing", "thrust": "swing", "hook": "swing_heavy", "chop": "swing_heavy"}

static var _made := {}


static func way(kind: String) -> String:
	return WAY.get(kind, "cut")


## 그 무기의 몸짓 묶음 {guard 겨눈 자세, blocks 막는 자세들, lock 무기를 맞댄 자세, acts, light, heavy, last 끝내는 몸짓}
static func of(kind: String) -> Dictionary:
	var w := way(kind)
	if not _made.has(w):
		match w:
			"thrust":
				_made[w] = _thrust()
			"hook":
				_made[w] = _hook()
			"chop":
				_made[w] = _chop()
			"shield":
				_made[w] = _shield()
			"twin":
				_made[w] = _twin()
			_:
				_made[w] = _cut()
	return _made[w]


## 자루 무기의 자세 하나
static func _s(torso: Vector3, grip: Vector3, pitch: float, yaw: float, more := {}) -> Dictionary:
	var d := {"torso": torso, "head": Vector3(-torso.x * 0.6, -torso.y * 0.5, 0), "grip": grip, "aim": Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0), "off": 0.45, "lh": 1.0}
	d.merge(more, true)
	return d


## 한 손 무기의 자세 하나: 오른팔(어깨 · 팔꿈치 · 손목) · 왼팔(어깨 · 팔꿈치)
static func _a(torso: Vector3, ar: Vector3, er: float, wr: float, al: Vector3, el: Vector3, rise := 0.0) -> Dictionary:
	return {"torso": torso, "head": Vector3(-torso.x * 0.6, -torso.y * 0.5, 0), "arm_r": ar, "elbow_r": Vector3(er, 0, 0), "wrist_r": Vector3(wr, 0, 0), "arm_l": al, "elbow_l": el, "rise": rise}


static func _act(dur: float, hit: float, heavy: bool, keys: Array) -> Dictionary:
	return {"dur": dur, "hits": [[hit]], "heavy": heavy, "keys": keys}


const POLE_LOCK := {"off": 0.62}


static func _pole_set(guard: Dictionary) -> Dictionary:
	var ji: Dictionary = Heroes.moves("xiangyu", "ji")
	return {"guard": guard,
		"blocks": [_s(Vector3(0.02, 0.0, 0), Vector3(-0.30, 0.02, 0.36), 10.0, 88.0, {"off": 0.62}), _s(Vector3(-0.04, 0.10, 0), Vector3(-0.20, -0.20, 0.36), 78.0, 20.0, {"off": 0.50}), _s(Vector3(-0.10, -0.05, 0), Vector3(-0.30, 0.24, 0.30), 6.0, 84.0, {"off": 0.62})],
		"lock": _s(Vector3(0.20, -0.05, 0), Vector3(-0.20, -0.02, 0.38), 40.0, 66.0, POLE_LOCK),
		"acts": {"hit": ji["hit"], "order": ji["order"]}}


## 창 · 긴 피 · 작살창
static func _thrust() -> Dictionary:
	var G := _s(Vector3(0.06, -0.40, 0), Vector3(-0.24, -0.32, 0.02), 7.0, 24.0)
	var o := _pole_set(G)
	(o.acts as Dictionary).merge({
		# 가슴을 곧게
		"t1": _act(0.50, 0.42, false, [
			[0.0, _s(Vector3(0.00, -0.75, 0), Vector3(-0.27, -0.24, -0.20), 3.0, 14.0)],
			[0.20, _s(Vector3(-0.04, -0.92, 0), Vector3(-0.28, -0.22, -0.32), 2.0, 18.0)],
			[0.42, _s(Vector3(0.24, 0.34, 0), Vector3(-0.03, -0.10, 0.38), 17.0, -4.0, {"off": 0.28})],
			[0.60, _s(Vector3(0.20, 0.28, 0), Vector3(-0.05, -0.12, 0.34), 15.0, -2.0, {"off": 0.28})],
			[1.0, G]]),
		# 어깨 위에서 얼굴로 내리찌르기
		"t2": _act(0.54, 0.42, false, [
			[0.0, _s(Vector3(-0.08, -0.70, 0), Vector3(-0.28, 0.16, -0.10), -4.0, 16.0)],
			[0.20, _s(Vector3(-0.14, -0.88, 0), Vector3(-0.30, 0.22, -0.24), -4.0, 20.0, {"rise": 0.05})],
			[0.42, _s(Vector3(0.24, 0.30, 0), Vector3(-0.05, 0.14, 0.38), 8.0, -3.0, {"off": 0.28, "rise": 0.10})],
			[0.60, _s(Vector3(0.24, 0.26, 0), Vector3(-0.07, 0.08, 0.34), 5.0, -2.0, {"off": 0.28, "rise": 0.06})],
			[1.0, G]]),
		# 자루로 후려친다
		"t3": _act(0.56, 0.42, false, [
			[0.0, _s(Vector3(0.04, -0.95, 0), Vector3(-0.20, -0.14, 0.18), 10.0, -34.0)],
			[0.14, _s(Vector3(0.04, -1.02, 0), Vector3(-0.20, -0.12, 0.16), 12.0, -46.0)],
			[0.42, _s(Vector3(0.12, 0.10, 0), Vector3(-0.08, -0.14, 0.36), 12.0, 4.0)],
			[0.66, _s(Vector3(0.10, 0.80, 0), Vector3(-0.10, -0.18, 0.32), 4.0, 46.0)],
			[1.0, G]]),
		# 말의 힘까지 실어 꿰뚫기
		"T1": _act(0.86, 0.46, true, [
			[0.0, _s(Vector3(0.10, -0.80, 0), Vector3(-0.27, -0.26, -0.18), 4.0, 16.0)],
			[0.30, _s(Vector3(0.18, -1.05, 0), Vector3(-0.28, -0.24, -0.36), 2.0, 26.0)],
			[0.46, _s(Vector3(0.44, 0.45, 0), Vector3(0.00, -0.06, 0.44), 27.0, -8.0, {"off": 0.24, "rise": 0.08})],
			[0.74, _s(Vector3(0.42, 0.42, 0), Vector3(0.00, -0.08, 0.42), 26.0, -8.0, {"off": 0.24, "rise": 0.06})],
			[1.0, G]]),
		# 머리 위에서 한 바퀴 돌려 내리찌르기
		"T2": _act(0.92, 0.54, true, [
			[0.0, _s(Vector3(-0.06, -0.30, 0), Vector3(-0.16, 0.24, 0.16), 14.0, 20.0)],
			[0.20, _s(Vector3(-0.10, 0.10, 0), Vector3(-0.12, 0.34, 0.12), 10.0, 130.0, {"rise": 0.06})],
			[0.38, _s(Vector3(-0.16, -0.70, 0), Vector3(-0.24, 0.28, -0.06), 4.0, 330.0, {"rise": 0.12})],
			[0.54, _s(Vector3(0.36, 0.34, 0), Vector3(-0.03, 0.04, 0.42), 14.0, 356.0, {"off": 0.26, "rise": 0.12})],
			[0.76, _s(Vector3(0.36, 0.32, 0), Vector3(-0.04, 0.00, 0.40), 11.0, 357.0, {"off": 0.26, "rise": 0.06})],
			[1.0, _s(Vector3(0.06, -0.40, 0), Vector3(-0.24, -0.32, 0.02), 7.0, 384.0)]]),
	}, true)
	o.merge({"light": ["t1", "t2", "t1", "t3"], "heavy": ["T1", "T2"], "last": "T1"})
	return o


## 극 · 과: 돌려 걸고 당긴다
static func _hook() -> Dictionary:
	var G := _s(Vector3(0.06, -0.40, 0), Vector3(-0.22, -0.36, 0.10), 16.0, 34.0)
	var o := _pole_set(G)
	(o.acts as Dictionary).merge({
		"k1": _act(0.56, 0.42, false, [
			[0.0, _s(Vector3(0.05, -0.95, 0), Vector3(-0.20, -0.16, 0.18), 12.0, -30.0)],
			[0.15, _s(Vector3(0.05, -1.05, 0), Vector3(-0.20, -0.14, 0.14), 14.0, -44.0)],
			[0.42, _s(Vector3(0.16, 0.10, 0), Vector3(-0.08, -0.16, 0.36), 13.0, 2.0)],
			[0.66, _s(Vector3(0.10, 0.90, 0), Vector3(-0.14, -0.20, 0.26), 4.0, 50.0)],
			[1.0, G]]),
		"k2": _act(0.56, 0.42, false, [
			[0.0, _s(Vector3(0.08, 0.95, 0), Vector3(-0.12, -0.14, 0.30), 8.0, 54.0)],
			[0.14, _s(Vector3(0.08, 1.02, 0), Vector3(-0.12, -0.12, 0.28), 10.0, 62.0)],
			[0.42, _s(Vector3(0.16, -0.10, 0), Vector3(-0.10, -0.14, 0.36), 13.0, 6.0)],
			[0.68, _s(Vector3(0.10, -0.95, 0), Vector3(-0.20, -0.18, 0.20), 6.0, -34.0)],
			[1.0, G]]),
		# 위에서 찍어 걸고 바짝 당긴다
		"k3": _act(0.66, 0.44, false, [
			[0.0, _s(Vector3(-0.10, -0.25, 0), Vector3(-0.17, 0.14, 0.18), 92.0, 8.0, {"rise": 0.04})],
			[0.22, _s(Vector3(-0.24, -0.20, 0), Vector3(-0.15, 0.28, 0.06), 122.0, 5.0, {"rise": 0.12})],
			[0.44, _s(Vector3(0.36, 0.10, 0), Vector3(-0.08, -0.06, 0.42), 20.0, -2.0, {"rise": 0.06})],
			[0.66, _s(Vector3(-0.12, -0.45, 0), Vector3(-0.24, -0.20, -0.04), 10.0, 6.0)],
			[1.0, G]]),
		# 머리 위에서 크게 돌려 후려 걸기
		"K1": _act(0.98, 0.56, true, [
			[0.0, _s(Vector3(-0.04, -0.40, 0), Vector3(-0.14, 0.26, 0.16), 12.0, -20.0)],
			[0.20, _s(Vector3(-0.08, 0.30, 0), Vector3(-0.10, 0.36, 0.14), 9.0, 120.0, {"rise": 0.08})],
			[0.40, _s(Vector3(0.00, -1.00, 0), Vector3(-0.18, 0.12, 0.06), 9.0, 304.0, {"rise": 0.12})],
			[0.56, _s(Vector3(0.30, 0.20, 0), Vector3(-0.05, -0.10, 0.42), 18.0, 364.0, {"rise": 0.06})],
			[0.74, _s(Vector3(0.20, 1.05, 0), Vector3(-0.12, -0.18, 0.28), 4.0, 418.0)],
			[1.0, _s(Vector3(0.06, -0.40, 0), Vector3(-0.22, -0.36, 0.10), 16.0, 394.0)]]),
		# 등자를 딛고 서서 내리찍기
		"K2": _act(0.86, 0.50, true, [
			[0.0, _s(Vector3(-0.12, -0.20, 0), Vector3(-0.15, 0.18, 0.18), 96.0, 6.0, {"rise": 0.08})],
			[0.30, _s(Vector3(-0.36, -0.15, 0), Vector3(-0.12, 0.38, 0.00), 140.0, 4.0, {"rise": 0.20})],
			[0.50, _s(Vector3(0.52, 0.10, 0), Vector3(-0.06, -0.12, 0.44), 22.0, 0.0, {"rise": 0.08})],
			[0.74, _s(Vector3(0.50, 0.10, 0), Vector3(-0.08, -0.20, 0.40), 8.0, 0.0)],
			[1.0, G]]),
	}, true)
	o.merge({"light": ["k1", "k2", "k3"], "heavy": ["K1", "K2"], "last": "K1"})
	return o


## 큰 도끼 · 철퇴
static func _chop() -> Dictionary:
	var G := _s(Vector3(0.02, -0.35, 0), Vector3(-0.24, -0.20, 0.20), 74.0, -12.0, {"off": -0.26})
	var o := _pole_set(G)
	for b in o.blocks:
		b["off"] = 0.50
	(o.acts as Dictionary).merge({
		# 오른 어깨 너머에서 비껴 내려찍기
		"c1": _act(0.66, 0.46, false, [
			[0.0, _s(Vector3(-0.10, -0.60, 0), Vector3(-0.24, 0.10, 0.10), 112.0, -20.0, {"off": 0.30, "rise": 0.03})],
			[0.24, _s(Vector3(-0.24, -0.80, 0), Vector3(-0.22, 0.24, -0.02), 142.0, -24.0, {"off": 0.30, "rise": 0.12})],
			[0.46, _s(Vector3(0.38, 0.25, 0), Vector3(-0.03, -0.08, 0.42), 22.0, 6.0, {"off": 0.28, "rise": 0.05})],
			[0.68, _s(Vector3(0.40, 0.60, 0), Vector3(0.00, -0.32, 0.32), -22.0, 38.0, {"off": 0.28})],
			[1.0, G]]),
		# 왼쪽 아래에서 올려치기
		"c2": _act(0.62, 0.44, false, [
			[0.0, _s(Vector3(0.26, 0.75, 0), Vector3(-0.02, -0.38, 0.24), -26.0, 56.0, {"off": 0.30})],
			[0.18, _s(Vector3(0.30, 0.90, 0), Vector3(0.00, -0.40, 0.20), -34.0, 70.0, {"off": 0.30})],
			[0.44, _s(Vector3(0.02, -0.05, 0), Vector3(-0.10, -0.06, 0.42), 12.0, 4.0, {"off": 0.28, "rise": 0.06})],
			[0.68, _s(Vector3(-0.14, -0.60, 0), Vector3(-0.22, 0.18, 0.22), 66.0, -24.0, {"off": 0.30, "rise": 0.08})],
			[1.0, G]]),
		# 옆으로 후려치기
		"c3": _act(0.62, 0.44, false, [
			[0.0, _s(Vector3(0.02, -0.95, 0), Vector3(-0.20, -0.08, 0.16), 18.0, -36.0, {"off": 0.30})],
			[0.20, _s(Vector3(0.00, -1.10, 0), Vector3(-0.20, -0.06, 0.10), 22.0, -56.0, {"off": 0.30})],
			[0.44, _s(Vector3(0.18, 0.12, 0), Vector3(-0.06, -0.12, 0.42), 14.0, 4.0, {"off": 0.28})],
			[0.68, _s(Vector3(0.14, 1.00, 0), Vector3(-0.10, -0.18, 0.28), 6.0, 60.0, {"off": 0.30})],
			[1.0, G]]),
		# 등자를 딛고 서서 쪼개기
		"C1": _act(0.98, 0.52, true, [
			[0.0, _s(Vector3(-0.14, -0.20, 0), Vector3(-0.14, 0.20, 0.14), 110.0, 0.0, {"off": 0.26, "rise": 0.08})],
			[0.34, _s(Vector3(-0.40, -0.15, 0), Vector3(-0.08, 0.42, -0.06), 164.0, 0.0, {"off": 0.24, "rise": 0.24})],
			[0.52, _s(Vector3(0.58, 0.10, 0), Vector3(-0.04, -0.10, 0.46), 26.0, 0.0, {"off": 0.26, "rise": 0.08})],
			[0.76, _s(Vector3(0.60, 0.10, 0), Vector3(-0.05, -0.28, 0.38), -4.0, 2.0, {"off": 0.26})],
			[1.0, G]]),
		# 크게 한 바퀴 돌려 후려치기
		"C2": _act(1.02, 0.56, true, [
			[0.0, _s(Vector3(0.00, -0.40, 0), Vector3(-0.14, 0.20, 0.18), 20.0, -20.0, {"off": 0.28})],
			[0.22, _s(Vector3(-0.04, 0.40, 0), Vector3(-0.10, 0.32, 0.16), 14.0, 130.0, {"off": 0.28, "rise": 0.08})],
			[0.40, _s(Vector3(0.00, -1.10, 0), Vector3(-0.18, 0.06, 0.06), 14.0, 302.0, {"off": 0.28, "rise": 0.12})],
			[0.56, _s(Vector3(0.28, 0.20, 0), Vector3(-0.04, -0.10, 0.44), 18.0, 364.0, {"off": 0.26, "rise": 0.05})],
			[0.76, _s(Vector3(0.22, 1.10, 0), Vector3(-0.10, -0.18, 0.28), 6.0, 424.0, {"off": 0.28})],
			[1.0, _s(Vector3(0.02, -0.35, 0), Vector3(-0.24, -0.20, 0.20), 74.0, 348.0, {"off": -0.26})]]),
	}, true)
	o.merge({"light": ["c1", "c2", "c3"], "heavy": ["C1", "C2"], "last": "C1"})
	return o


const REIN_L := Vector3(-0.42, 0.10, 0.20)
const REIN_E := Vector3(-1.05, -0.35, 0.0)


## 장검 · 고리칼: 왼손은 고삐를 놓지 않는다
static func _cut() -> Dictionary:
	var A: Dictionary = Hero.ACTIONS
	var G := _a(Vector3(0.05, -0.10, 0), Vector3(-0.70, 0.20, -0.25), -0.85, 0.10, REIN_L, REIN_E)
	return {"guard": G,
		"blocks": [Hero.GUARD_POSE, _a(Vector3(-0.10, 0.10, 0), Vector3(-1.95, 0.70, -0.10), -0.95, 1.05, REIN_L, REIN_E), _a(Vector3(0.04, -0.25, 0), Vector3(-0.95, -0.30, -0.30), -1.05, 0.05, REIN_L, REIN_E)],
		"lock": _a(Vector3(0.20, 0.18, 0), Vector3(-1.05, 0.35, 0.0), -1.05, 0.20, Vector3(-0.95, -0.25, 0.10), Vector3(-1.15, -0.45, 0)),
		"acts": {"hit": A["hit"], "order": A["order"], "l1": A["l1"], "l2": A["l2"], "l3": A["l3"],
			# 등자를 딛고 일어서서 내려베기
			"S1": _act(0.80, 0.48, true, [
				[0.0, _a(Vector3(-0.15, -0.20, 0), Vector3(-2.30, 0.10, -0.30), -0.70, -0.20, REIN_L, REIN_E, 0.08)],
				[0.28, _a(Vector3(-0.38, -0.35, 0), Vector3(-2.95, 0.10, -0.35), -0.85, -0.65, REIN_L, REIN_E, 0.22)],
				[0.48, _a(Vector3(0.46, 0.15, 0), Vector3(-1.30, 0.10, 0.0), -0.06, 1.05, REIN_L, REIN_E, 0.10)],
				[0.72, _a(Vector3(0.54, 0.35, 0), Vector3(-0.55, 0.45, 0.05), -0.10, 0.85, REIN_L, REIN_E, 0.02)],
				[1.0, G]]),
			# 스치며 가로로 길게 베기
			"S2": _act(0.78, 0.46, true, [
				[0.0, _a(Vector3(0.05, -0.75, 0), Vector3(-1.30, -1.05, -0.35), -0.40, 1.20, REIN_L, REIN_E)],
				[0.26, _a(Vector3(0.05, -1.15, 0), Vector3(-1.25, -1.45, -0.45), -0.55, 1.05, REIN_L, REIN_E, 0.05)],
				[0.46, _a(Vector3(0.20, 0.35, 0), Vector3(-1.50, 0.35, 0.0), 0.0, 1.45, REIN_L, REIN_E, 0.06)],
				[0.72, _a(Vector3(0.14, 1.20, 0), Vector3(-1.25, 1.30, 0.25), 0.0, 1.20, REIN_L, REIN_E)],
				[1.0, G]]),
			# 팔을 뻗어 찌르기
			"S3": _act(0.72, 0.44, true, [
				[0.0, _a(Vector3(0.02, -0.55, 0), Vector3(-0.45, 0, -0.2), -1.75, 0.20, REIN_L, REIN_E)],
				[0.25, _a(Vector3(0.02, -0.80, 0), Vector3(-0.30, 0, -0.2), -1.95, 0.10, REIN_L, REIN_E)],
				[0.44, _a(Vector3(0.40, 0.40, 0), Vector3(-1.55, 0.05, 0), 0.0, 1.50, REIN_L, REIN_E, 0.08)],
				[0.70, _a(Vector3(0.34, 0.36, 0), Vector3(-1.50, 0.05, 0), 0.0, 1.45, REIN_L, REIN_E, 0.04)],
				[1.0, G]]),
		},
		"light": ["l1", "l2", "l3"], "heavy": ["S1", "S2", "S3"], "last": "S2"}


## 쌍검(우희의 몸짓 표에서)
static func _twin() -> Dictionary:
	var A: Dictionary = Heroes.moves("yuji")
	return {"guard": Heroes.twin_guard(), "blocks": [Heroes.twin_block()], "lock": Heroes.twin_block(), "acts": A, "light": ["l1", "l2", "l3"], "heavy": ["h1", "l3"], "last": "h1"}


## 검과 방패
static func _shield() -> Dictionary:
	var A: Dictionary = Hero.ACTIONS
	var up: Vector3 = Heroes.SHIELD_ARM.arm_l
	var ue: Vector3 = Heroes.SHIELD_ARM.elbow_l
	var G := _a(Vector3(0.05, -0.30, 0), Vector3(-0.55, 0.15, -0.35), -0.95, 0.05, up, ue)
	var c := _cut()
	var acts: Dictionary = {}
	for k in c.acts:
		# 왼팔은 고삐 대신 방패
		var a: Dictionary = (c.acts[k] as Dictionary).duplicate()
		a["keys"] = (a["keys"] as Array).map(func(e): return [e[0], (e[1] as Dictionary).merged({"arm_l": up, "elbow_l": ue}, true)])
		acts[k] = a
	acts.merge({
		# 방패로 밀치고 그 틈에 벤다
		"b1": _act(0.62, 0.52, false, [
			[0.0, _a(Vector3(0.02, 0.35, 0), Vector3(-0.35, 0.10, -0.40), -1.10, 0.05, Vector3(-0.60, 0.15, 0.55), Vector3(-1.60, -0.40, 0))],
			[0.26, _a(Vector3(0.24, -0.65, 0), Vector3(-0.60, -0.60, -0.40), -0.90, 0.60, Vector3(-1.45, -0.15, 0.05), Vector3(-0.55, -0.40, 0))],
			[0.52, _a(Vector3(0.20, 0.50, 0), Vector3(-1.45, 0.50, 0.0), 0.0, 1.40, Vector3(-0.75, 0.15, 0.45), Vector3(-1.30, -0.50, 0))],
			[0.72, _a(Vector3(0.14, 0.95, 0), Vector3(-1.25, 1.10, 0.2), 0.0, 1.20, up, ue)],
			[1.0, G]]),
		# 방패로 쳐올리고 등자를 딛고 내려벤다
		"B1": _act(0.92, 0.56, true, [
			[0.0, _a(Vector3(0.20, 0.30, 0), Vector3(-0.50, 0.10, -0.40), -1.10, 0.05, Vector3(-0.30, 0.10, 0.40), Vector3(-1.60, -0.40, 0))],
			[0.26, _a(Vector3(-0.18, -0.60, 0), Vector3(-1.90, 0.0, -0.40), -0.90, -0.20, Vector3(-2.05, -0.10, 0.05), Vector3(-0.60, -0.30, 0), 0.14)],
			[0.38, _a(Vector3(-0.30, -0.45, 0), Vector3(-2.90, 0.10, -0.30), -0.70, -0.55, Vector3(-1.60, 0.10, 0.30), Vector3(-0.90, -0.40, 0), 0.22)],
			[0.56, _a(Vector3(0.48, 0.20, 0), Vector3(-1.25, 0.15, 0.0), -0.05, 1.05, up, ue, 0.08)],
			[0.78, _a(Vector3(0.50, 0.35, 0), Vector3(-0.55, 0.45, 0.0), -0.10, 0.85, up, ue)],
			[1.0, G]]),
	}, true)
	return {"guard": G,
		"blocks": [_a(Vector3(0.14, -0.55, 0), Vector3(-0.35, 0.10, -0.45), -1.10, 0.10, Heroes.SHIELD_UP.arm_l, Heroes.SHIELD_UP.elbow_l), _a(Vector3(-0.04, -0.60, 0), Vector3(-0.35, 0.10, -0.45), -1.10, 0.10, Vector3(-1.75, -0.20, 0.15), Vector3(-1.05, -0.50, 0))],
		"lock": _a(Vector3(0.24, -0.50, 0), Vector3(-0.60, 0.10, -0.35), -1.00, 0.10, Vector3(-1.25, -0.20, 0.10), Vector3(-1.05, -0.50, 0)),
		"acts": acts, "light": ["b1", "l1", "l3"], "heavy": ["B1", "b1"], "last": "B1"}
