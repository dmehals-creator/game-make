extends RefCounted
## 일기토의 눈(12/31 M4-9, design.md 0-15절). 마당마다 어디서 볼지(방향 · 거리 · 높이 · 겨냥 · 시야각)를 정하고 그 값을 부드럽게 따라간다.
## 자리는 늘 두 사람을 따라 움직이니 말이 달려도 뒤처지지 않는다. 옆에서 볼 때는 늘 우리 장수가 왼쪽이다(화면 위의 얼굴과 같은 쪽).
## 앞을 가리는 것: 둘러선 군사는 바깥에 두고(_r), 깃발은 flag.gdshader의 near_k가 비우며, 말과는 3미터를 띄운다.

const ASPECT := 1.778

var _spin := 0.0                       # 맴돌 때 두 사람이 도는 빠르기(라디안/초)
var _ang := 0.0
var d = null                           # duel.gd
var yaw := 0.0
var dist := 7.0
var hi := 2.0
var lo := Vector2.ZERO                 # 두 사람의 가운데에서 비켜 겨누는 만큼
var lh := 1.9
var fov := 52.0
var cut := true                        # 다음 순간 바로 옮긴다
var _keep := {}                        # 한 번 고른 자리(마지막 장면)
var _seen := ""                        # 지금 장면의 이름(바뀌면 cut)


func _init(duel) -> void:
	d = duel


static func _right(v: Vector2) -> Vector2:
	return Vector2(-v.y, v.x)


static func _yaw(o: Vector2) -> float:
	return atan2(o.x, o.y)


## 사이가 sep인 두 사람이 옆에서 다 보이는 거리
static func _wide(sep: float, f: float) -> float:
	return (sep * 0.5 + 1.7) / (tan(deg_to_rad(f * 0.5)) * ASPECT)


## 한 마당 안의 장면: 이름이 바뀌면 끊어 옮긴다
func _scene(id: String) -> void:
	if _seen != id:
		_seen = id
		cut = true


func tick(delta: float) -> void:
	var p: Vector2 = d.sad[0].at
	var q: Vector2 = d.sad[1].at
	var mid := (p + q) * 0.5
	var s := {"yaw": yaw, "dist": 5.0, "hi": 1.7, "look": mid, "lh": 1.95, "fov": 52.0, "rate": 4.0}
	match d.step:
		"ring":
			_ring(s, q)
		"fight":
			_fight(s, p, q, mid, delta)
		"last":
			_last(s)
	if cut:
		yaw = s.yaw
		dist = s.dist
		hi = s.hi
		lo = (s.look as Vector2) - mid
		lh = s.lh
		fov = s.fov
		cut = false
	else:
		var k := 1.0 - exp(-float(s.rate) * delta)
		yaw = lerp_angle(yaw, s.yaw, k)
		dist = lerpf(dist, s.dist, k)
		hi = lerpf(hi, s.hi, k)
		lo = lo.lerp((s.look as Vector2) - mid, 1.0 - exp(-float(s.get("aim", s.rate)) * delta))
		lh = lerpf(lh, s.lh, k)
		fov = lerpf(fov, s.fov, k)
	var b = d.battle
	var at := mid + lo
	var pos := at + Vector2(sin(yaw), cos(yaw)) * dist
	pos = d._c + (pos - d._c).limit_length(d._r - 1.4)          # 둘러선 군사들 안에서
	for x in d.sad:
		# 말이 화면을 가리지 않게 비켜선다
		var off: Vector2 = pos - (x.at if x.mounted else x._horse_at)
		if off.length() < 3.0 and not s.has("near"):
			pos += off.normalized() * (3.0 - off.length()) if off.length() > 0.05 else Vector2.ZERO
	b.cine_pos = b.gpos(pos, hi)
	b.cine_look = b.gpos(at, lh)
	b.cine_fov = fov
	b._cine_snap = true
	# 둘러선 군사는 흐리게, 두 사람만 또렷하게
	var far := maxf(pos.distance_to(p), pos.distance_to(q)) + 3.0
	b.lens(0.0 if far > 15.0 else far)


## 앞발을 든 적장을 낮은 앞자리에서 올려다본다
func _ring(s: Dictionary, q: Vector2) -> void:
	_scene("ring")
	var u: float = maxf(0.0, d.t - d.SPLIT + 0.3)
	s.yaw = _yaw(d.sad[1].dir().rotated(1.12 - 0.16 * u))
	s.look = q
	s.dist = 5.3 - 0.60 * u
	s.hi = 1.25
	s.lh = 2.35
	s.fov = 50.0
	s.rate = 60.0


func _fight(s: Dictionary, p: Vector2, q: Vector2, mid: Vector2, delta: float) -> void:
	var mv: Dictionary = d.mv
	var u := float(mv.t)
	var x := int(mv.x)
	var sep := p.distance_to(q)
	match String(mv.name):
		"pass":
			var a: Vector2 = mv.a
			var h := float(mv.hit)
			if u < h + 0.12:
				# 우리 장수의 등 뒤 왼쪽: 적장이 마주 달려와 우리 장수의 오른쪽을 스친다(서로를 가리지 않는다)
				_scene("pass1")
				var k := clampf(u / h, 0.0, 1.0)
				s.yaw = _yaw(-a * 0.92 - _right(a) * 0.38)
				s.look = (p + a * 2.6).lerp(mv.m, smoothstep(0.55, 1.0, k))
				s.dist = lerpf(5.3, 4.5, k)
				s.hi = 1.85
				s.fov = lerpf(54.0, 64.0, k)
				s.rate = 8.0
			else:
				# 스치고 나면 옆으로 휙 돌아 두 사람의 등을 함께 본다
				s.yaw = _yaw(-_right(a))
				s.dist = maxf(5.0, _wide(sep, 54.0))
				s.hi = 1.5
				s.fov = 54.0
				s.rate = 7.5
		"whirl":
			_scene("whirl")
			# 두 사람은 카메라 앞에서 맴돌고, 칼이 닿을 순간에는 나란히 보인다: 그때의 자리를 미리 짚어 옆으로 돌아가 선다
			var th := (q - p).angle()
			_spin = 0.0 if cut else lerpf(_spin, clampf(angle_difference(_ang, th) / maxf(delta, 0.0005), -4.0, 4.0), 1.0 - exp(-6.0 * delta))
			_ang = th
			var left: float = d._blow.get("left", 0.0)
			var side := _right(Vector2.from_angle(th + _spin * maxf(0.0, left)))
			var to := _yaw(side if side.dot(Vector2(sin(yaw), cos(yaw))) >= 0.0 else -side)
			if cut:
				yaw = to
			elif left > 0.0:
				yaw += clampf(angle_difference(yaw, to) / maxf(left, 0.15), -2.6, 2.6) * delta
			else:
				yaw += signf(_spin) * 0.35 * delta
			s.yaw = yaw
			s.dist = maxf(4.7 if d._blow.is_empty() else 4.25, _wide(sep, 50.0))
			s.hi = 1.6
			s.fov = 50.0
			s.rate = 4.5
		"run", "horse":
			_scene("run")
			var e: Vector2 = (mid - d._c).normalized() if mid.distance_to(d._c) > 0.5 else d.sad[x].dir()
			s.yaw = _yaw(_right(e) * float(mv.way) * 0.86 - e * 0.52)
			s.dist = maxf(4.9, _wide(sep, 52.0) * 1.05)
			s.hi = 1.35
			s.lh = 1.95 if mv.name == "run" or not mv.set or u < float(mv.hit) - 0.1 else 2.1
			s.fov = 52.0
			s.rate = 4.6
		"lock":
			# 맞댄 무기 너머로 두 얼굴: 말의 축에서 조금 비켜, 조금 위에서
			_scene("lock")
			var ax: Vector2 = mv.ax
			s.yaw = _yaw(_right(ax).rotated(0.42 * float(mv.turn)))
			s.dist = 3.55 - 0.25 * smoothstep(0.5, 1.8, u)
			s.hi = 2.45
			s.lh = 2.12
			s.fov = 42.0
			s.rate = 6.0
			s["near"] = true
		"cross":
			var a: Vector2 = mv.a
			var h := float(mv.hit)
			if u < h * 0.24:
				# 달려 나오는 우리 장수
				_scene("cross1")
				s.yaw = _yaw(a.rotated(-0.55))
				s.look = p + a * 0.5
				s.dist = 4.2
				s.hi = 1.35
				s.lh = 2.05
				s.fov = 46.0
				s.rate = 60.0
			elif u < h * 0.45:
				_scene("cross2")
				s.yaw = _yaw((-a).rotated(0.55))
				s.look = q - a * 0.5
				s.dist = 4.2
				s.hi = 1.35
				s.lh = 2.05
				s.fov = 46.0
				s.rate = 60.0
			else:
				# 옆에서: 두 사람이 화면 양 끝에서 달려와 가운데에서 엇갈린다
				_scene("cross3")
				s.yaw = _yaw(_right(a))
				s.look = mv.m
				# 두 사람이 화면의 두 끝에서 마주 달려오는 동안 카메라도 함께 파고든다
				s.dist = clampf(_wide(sep, 48.0) * (0.94 if u < h else 1.0), 6.2, 15.0)
				s.hi = 1.05
				s.lh = 2.0
				s.fov = 48.0
				s.rate = 6.0
				s["aim"] = 60.0
		"bow":
			_scene("bow")
			var a = d.sad[x]
			var b = d.sad[1 - x]
			var e: Vector2 = ((a.at as Vector2) - d._c).normalized()
			s.yaw = _yaw(_right(e) * float(mv.way) * 0.94 - e * 0.36)
			s.look = (a.at as Vector2).lerp(b.at, 0.16 if u < 2.12 else 0.55)
			s.dist = 4.9 if u < 2.12 else 6.0
			s.hi = 1.7
			s.lh = 1.95 if u < 2.12 else 2.2
			s.fov = 52.0 if u < 2.12 else 58.0
			s.rate = 4.6
		"part":
			# 벌어지는 동안은 옆에서, 말머리를 돌리면 우리 장수의 등 뒤로
			var ax: Vector2 = ((mv.p1[1] as Vector2) - (mv.p1[0] as Vector2)).normalized()
			if u < 1.15:
				_scene("part1")
				s.yaw = _yaw(_right(ax))
				s.dist = maxf(6.0, _wide(sep, 56.0))
				s.hi = 2.2
				s.fov = 56.0
				s.rate = 3.4
				dist = maxf(dist, _wide(sep, 56.0))          # 벌어지는 두 사람을 놓치지 않게
			else:
				_scene("part2")
				s.yaw = _yaw(-ax * 0.88 + _right(ax) * 0.50)
				s.look = p + ax * 2.6
				s.dist = 5.6
				s.hi = 2.0
				s.fov = 54.0
				s.rate = 3.4
		"taunt", "art":
			# 욕하는 이의 얼굴 → 성난 이의 말
			var ax: Vector2 = ((d.sad[1].at as Vector2) - (d.sad[0].at as Vector2)).normalized()
			if u < 1.15:
				_scene("taunt1")
				s.yaw = _yaw(_right(ax))
				s.dist = maxf(6.0, _wide(sep, 56.0))
				s.hi = 2.2
				s.fov = 56.0
				s.rate = 3.0
			else:
				var i := x if u < 2.45 else 1 - x
				_scene("taunt2" if u < 2.45 else "taunt3")
				var to: Vector2 = ((d.sad[1 - i].at as Vector2) - (d.sad[i].at as Vector2)).normalized()
				s.yaw = _yaw(to.rotated(0.62 if i == 0 else -0.62))
				s.look = d.sad[i].at
				s.dist = 4.3 if u < 2.45 else 6.0
				s.hi = 1.6
				s.lh = 2.1 if u < 2.45 else 2.4
				s.fov = 48.0 if u < 2.45 else 54.0
		"lure":
			var a = d.sad[x]
			var b = d.sad[1 - x]
			var way: Vector2 = a.dir()
			if u < 1.4:
				_scene("lure1")
				s.yaw = _yaw(way * 0.9 + _right(way) * 0.45 * (1.0 if _right(way).dot(d._c - (a.at as Vector2)) > 0.0 else -1.0))
				s.look = (a.at as Vector2).lerp(b.at, 0.3)
				s.dist = 6.0
				s.hi = 1.9
				s.fov = 54.0
				s.rate = 4.0
			else:
				# 살이 쏟아지는 쪽을 옆에서
				_scene("lure2")
				var f: Vector2 = ((b.at as Vector2) - (mv.edge as Vector2)).normalized()
				var n := _right(f) * (1.0 if _right(f).dot(d._c - (b.at as Vector2)) >= 0.0 else -1.0)
				s.yaw = _yaw(n + f * 0.35)
				s.look = b.at
				s.dist = 6.6
				s.hi = 2.1
				s.lh = 2.3
				s.fov = 56.0
				s.rate = 5.0


## 떨어지는 이를 볼 자리의 방향: 두 말이 달려 나가는 쪽과 이긴 이의 등 뒤를 비키고, 되도록 옆에서, 둘러선 군사들 안에서
func _clear_side(fall: Vector2, way: Vector2, da: Vector2, db: Vector2) -> float:
	var best := 1e9
	var out := 0.0
	for k in 16:
		var o := Vector2.RIGHT.rotated(k * TAU / 16.0)
		var bad := 1.4 * maxf(0.0, o.dot(da)) + 1.6 * maxf(0.0, o.dot(db)) + 0.5 * absf(o.dot(way)) + 0.9 * maxf(0.0, -o.dot(way))
		bad += 0.5 * maxf(0.0, (fall + o * 5.2).distance_to(d._c) - (d._r - 1.6))
		if bad < best:
			best = bad
			out = atan2(o.x, o.y)
	return out


func _last(s: Dictionary) -> void:
	var a = d.sad[0 if d.win else 1]
	var b = d.sad[1 if d.win else 0]
	var fall: Vector2 = b.at
	if not b.mounted:
		var hip: Vector3 = b.doll.to_global(Vector3(0, b.doll.hips_base, 0))          # 발밑이 아니라 몸의 한가운데를 본다
		fall = Vector2(hip.x, hip.z)
	if d.t < (1.0 if b.mounted else 1.3):
		# 떨어지는 몸을 낮은 옆자리에서
		_scene("fall")
		if not _keep.has("side"):
			_keep["side"] = _clear_side(fall, d._save.way, d._save.da, b.dir())
		s.yaw = _keep.side
		s["aim"] = 24.0
		s.look = fall.lerp(a.at, 0.04)
		s.dist = 5.0
		s.hi = 1.1
		s.lh = 1.35
		s.fov = 54.0
		s.rate = 6.0
	elif b.mounted:
		# 말머리를 돌려 가는 항우를, 이긴 사람의 등 뒤에서
		_scene("back")
		s.yaw = _yaw(((a.at as Vector2) - fall).normalized().rotated(0.5))
		s.look = (a.at as Vector2).lerp(fall, 0.30)
		s.dist = 6.4
		s.hi = 2.1
		s.lh = 2.2
		s.fov = 56.0
		s.rate = 4.0
	else:
		# 쓰러진 이의 곁에서 올려다본, 이긴 사람. 둘러선 군사들 안에 설 수 있는 쪽을 처음에 고른다
		s.look = fall.lerp(a.at, 0.52)
		s.dist = maxf(5.2, fall.distance_to(a.at) * 0.5 + 3.5)
		var ax: Vector2 = (fall - (a.at as Vector2)).normalized()
		if not _keep.has("turn"):
			var best := 1e9
			for w in [1.2, -1.2, 1.6, -1.6, 0.8, -0.8]:
				var over := maxf(0.0, ((s.look as Vector2) + ax.rotated(w) * float(s.dist)).distance_to(d._c) - (d._r - 1.6))
				if over < best - 0.05:
					best = over
					_keep["turn"] = w
		s.yaw = _yaw(ax.rotated(_keep.turn))
		s.hi = 0.95
		s.lh = 1.9
		s.fov = 56.0
		s.rate = 2.6
