extends RefCounted
## 홀로 남은 적장을 우리 군사가 에워싼다(12/30 운영자: "적 장수가 혼자 남았을 때 우리 병사들은 멀뚱멀뚱 그냥 서 있는게 현실감 있지 않아").
## 보병이 앞의 여러 겹, 쇠뇌가 그 뒤, 말이 바깥. 영웅과 카메라 쪽으로는 길을 튼다. 한둘씩 나서서 찌르고 물러나며, 적장은 휘둘러 떨쳐 낸다.
## 병사들이 깎는 것은 적장 체력의 SHARE까지: 마무리는 장수의 몫이다. 병사의 움직임은 crowd.gd의 _toil(J_RING).

const Crowd = preload("res://src/battle/crowd.gd")
const Battlefield = preload("res://src/battle/battlefield.gd")

const FIRST := 5.3                     # 맨 앞 겹까지(m)
const DREAD := 1.5                     # 한 사람이 만 명을 당하는 장수 앞에서는 이만큼 더 물러선다
const STEP := 1.45                     # 겹 사이
const GAP := [1.25, 1.3, 2.6]          # 옆 사람과의 사이: 보병 · 쇠뇌 · 말
const LANE := 2.9                      # 영웅과 카메라 쪽으로 튼 길의 반 너비
const SHARE := 0.26                    # 병사들이 깎을 수 있는 몫
const NIP := 0.012                     # 한 번 찌를 때 깎는 몫
const RUN := 3.7
const PARAPET := 13.5                  # 벽 위는 좁다: 적장에게서 이만큼까지만 올라서고, 나머지는 벽 아래로 몰려든다

var battle
var crowd
var c := Vector2.INF                   # 원의 가운데(적장을 따라간다)
var on := false
var spot := {}                         # 병사 → [반지름, 각, 층]
var dealt := 0.0                       # 병사들이 깎은 몫
var _new_t := 0.0
var _go_t := 1.4
var _go := {}                          # 나선 병사 → [0 다가감 · 1 찌름 · 2 물러남, 지난 시간]
var _swing_t := 3.0
var _lane := Vector2(0, 1)
var _told := false


func _init(b) -> void:
	battle = b
	crowd = b.crowd


## 에워싸는 동안 매 프레임(battle.gd의 chase)
func tick(delta: float, o) -> void:
	if o == null or o.dead or o.leaving:
		rest()
		return
	var p: Vector2 = o.pos2()
	if c == Vector2.INF or c.distance_to(p) > 12.0:
		c = p
	on = true
	c += (p - c).limit_length(4.4 * delta) if c.distance_to(p) > 0.6 else Vector2.ZERO
	var eye := Vector2(battle.cam.global_position.x, battle.cam.global_position.z) - c
	if eye.length() > 1.0:
		_lane = Vector2.from_angle(lerp_angle(_lane.angle(), eye.angle(), 1.0 - exp(-5.0 * delta)))
	_new_t -= delta
	if _new_t <= 0.0:
		_new_t = 1.1
		_gather(FIRST + (DREAD if o.might > 1.0 else 0.0))
	for i in spot.keys():
		if not _fit(i):
			_drop(i)
			continue
		if _go.has(i):
			continue
		var s: Array = spot[i]
		var seat := _make_way(c + Vector2.from_angle(s[1]) * float(s[0]))
		crowd.job_at[i] = seat if not crowd.walls else Battlefield.Bulwark.way(crowd.pos[i], seat, false, crowd.rnd[i])          # 층이 다르면 계단과 문길로
		crowd.job_yaw[i] = Crowd.yaw_of(p - crowd.pos[i])
		crowd.job_v[i] = RUN
	_strike(delta, o, p)


func _fit(i: int) -> bool:
	return crowd.alive(i) and crowd.state[i] != Crowd.S_ROUT and crowd.job[i] == Crowd.J_RING


func _drop(i: int) -> void:
	spot.erase(i)
	_go.erase(i)
	if crowd.job[i] == Crowd.J_RING:
		crowd.job[i] = Crowd.J_NONE


## 영웅과 카메라 쪽 길에 걸리는 자리는 옆으로 비킨다
func _make_way(q: Vector2) -> Vector2:
	var d := q - c
	var along := d.dot(_lane)
	if along < 0.5 or along > 14.0:
		return q
	var off := d.cross(_lane)
	if absf(off) >= LANE:
		return q
	var want := (LANE + absf(off) * 0.25) * (1.0 if off >= 0.0 else -1.0)
	return q + Vector2(_lane.y, -_lane.x) * (want - off)


## 이 자리에 설 수 있나(z = 성에서 설 층: 0 성 밖 · 1 벽 위 · 2 마당). 벽과 집을 비켜
func _free(q: Vector2, z: int) -> bool:
	if crowd.walls:
		var B := Battlefield.Bulwark
		if B.zone(q) != z:
			return false
		if z == 0 and q.y < -78.0:
			return false
		if z == 2 and (absf(q.x) > 33.0 or q.y > -95.6 or q.y < -110.2):
			return false
		if z == 1 and (q.y < -89.9 or q.y > -85.2 or absf(q.x) < 17.6 or (q.x > 0.0) != (c.x > 0.0)):
			return false
	elif absf(q.x) > 60.0 or q.y > 15.0 or q.y < -99.0:
		return false
	for b in Battlefield.blocks:
		if q.distance_squared_to(Vector2(b.x, b.y)) < b.z * b.z:
			return false
	return true


## 누가 몇째 겹의 어디에 설까: 가까운 사람부터 안쪽 겹에, 한 겹 안에서는 각의 차례대로(서로 가로지르지 않고 양쪽으로 감싸 돈다).
## 성에서는 적장이 선 층의 자리부터 채우고(마당의 군사는 계단으로 벽에 오르고, 문이 열렸으면 문길로 드나든다), 자리가 모자란 사람은 제 층에서 가장 가까이.
## 적장이 문길 안에 있으면 층을 넘지 않고 양쪽에서 막는다. (12/31: 같은 층의 군사만 불러, 적장이 벽 위에 있으면 마당의 군사가 모두 서 있기만 했다)
func _gather(first: float) -> void:
	var men: Array[int] = []
	for i in crowd.count:
		if crowd.team[i] != Crowd.HAN or not crowd.alive(i) or crowd.state[i] == Crowd.S_ROUT:
			continue
		if crowd.job[i] != Crowd.J_NONE and crowd.job[i] != Crowd.J_RING or crowd.tgt[i] != -1 and crowd.job[i] == Crowd.J_NONE:
			continue
		men.append(i)
	var was := spot
	spot = {}
	if not crowd.walls:
		_fill(men, first, 0, 34.0, was)
	else:
		var B := Battlefield.Bulwark
		var z: int = B.zone(c)
		if z != 0 or c.y > -78.0:
			_fill(men.filter(func(i): return _can_reach(crowd.pos[i], z)), first, z, PARAPET if z == 1 else 34.0, was)
		for own in 3:
			_fill(men.filter(func(i): return not spot.has(i) and B.zone(crowd.pos[i]) == own), first, own, 34.0, was)
	for i in was:
		if not spot.has(i):
			_drop(i)
	if not _told and spot.size() >= 24:
		_told = true
		battle.hud.note("우리 군사가 적장을 에워쌌다", true)
		Game.sfx("roar", -5.0, 1.05)


## 그 층까지 걸어갈 길이 있나: 마당 ↔ 벽 위는 계단, 성 밖 ↔ 마당은 열린 문(사다리는 route.gd가 줄을 세운다)
func _can_reach(p: Vector2, z: int) -> bool:
	var B := Battlefield.Bulwark
	var a: int = B.zone(p)
	return a == z or a + z == 3 or a + z == 2 and a != 1 and B.gate


## 한 층의 자리를 채운다. was = 앞서 앉은 자리
func _fill(who: Array, first: float, z: int, far: float, was: Dictionary) -> void:
	var men := [[], [], []]
	for i in who:
		# 이미 선 사람은 제 겹을 지키고, 새로 온 사람은 온 거리만큼 뒤에. 다른 층에서 오는 사람은 돌아오는 길만큼 더
		var key: float = maxf(first, crowd.pos[i].distance_to(c))
		if was.has(i) and int(was[i][2]) == z:
			key = float(was[i][0]) - 0.7
		elif crowd.walls and Battlefield.Bulwark.zone(crowd.pos[i]) != z:
			key += 14.0
		men[[0, 0, 0, 1, 2][crowd.kind[i]]].append([key, i])
	var r := first
	for cls in (3 if z != 1 else 2):          # 말은 벽에 오르지 않는다
		var list: Array = men[cls]
		list.sort_custom(func(a, b): return a[0] < b[0])
		var k := 0
		while k < list.size() and r < far:
			var n := int(TAU * r / float(GAP[cls]))
			var seats: Array[float] = []
			for q in n:
				var a := TAU * (q + 0.5 * (int(r / STEP) % 2)) / n
				if _free(c + Vector2.from_angle(a) * r, z):
					seats.append(a)
			var some := list.slice(k, k + seats.size())
			k += seats.size()
			if not some.is_empty():
				_seat(some, seats, r, z)
			r += STEP if cls < 2 else 2.4


func _seat(some: Array, seats: Array[float], r: float, z: int) -> void:
	var mid := Vector2.ZERO
	for e in some:
		mid += (crowd.pos[e[1]] - c).normalized()
	var a0 := mid.angle() if mid.length() > 0.05 else 0.0
	var by := func(a, b): return a[0] < b[0]
	var who := some.map(func(e): return [wrapf((crowd.pos[e[1]] - c).angle() - a0, -PI, PI), e[1]])
	who.sort_custom(by)
	var where := seats.map(func(a): return [wrapf(a - a0, -PI, PI), a])
	where.sort_custom(by)
	# 사람이 자리보다 적으면 사람이 있는 쪽의 자리부터 고르게 채운다
	for k in who.size():
		var i: int = who[k][1]
		var s := k if who.size() == where.size() else roundi(float(k) * (where.size() - 1) / maxi(1, who.size() - 1))
		spot[i] = [r, where[s][1], z]
		crowd.job[i] = Crowd.J_RING


## 한둘씩 나서서 찌르고 물러난다. 여럿이 달라붙으면 적장이 크게 휘둘러 떨쳐 낸다
func _strike(delta: float, o, p: Vector2) -> void:
	_go_t -= delta
	_swing_t -= delta
	if _go_t <= 0.0 and _go.size() < 3:
		_go_t = randf_range(0.55, 1.05) * (1.6 if o.might > 1.0 else 1.0)
		var best := -1
		var bd := 1e9
		for t in 10:
			if spot.is_empty():
				break
			var i: int = spot.keys()[randi() % spot.size()]
			var q: Vector2 = crowd.pos[i]
			if _go.has(i) or crowd.kind[i] >= 3 or crowd.tgt[i] != -1 or crowd.state[i] > Crowd.S_WALK or q.distance_to(p) > 9.0 or Battlefield.Bulwark.sheer(q, p):
				continue
			# 영웅의 맞은편과 옆에서 먼저
			var d: float = q.distance_to(p) + (4.0 if (q - p).normalized().dot(_lane) > 0.55 else 0.0) + randf() * 2.0
			if d < bd:
				bd = d
				best = i
		if best >= 0:
			_go[best] = [0, 0.0]
	var near := 0
	for i in _go.keys():
		if not _fit(i):
			_go.erase(i)
			continue
		var g: Array = _go[i]
		g[1] += delta
		var q: Vector2 = crowd.pos[i]
		var d := q.distance_to(p)
		near += 1 if d < 3.4 else 0
		crowd.job_yaw[i] = Crowd.yaw_of(p - q)
		match int(g[0]):
			0:
				crowd.job_at[i] = p + (q - p).normalized() * 1.8
				crowd.job_v[i] = 3.0
				if d < 2.35 and crowd.state[i] <= Crowd.S_WALK:
					crowd.thrust(i, p)
					g[0] = 1
					g[1] = 0.0
				elif g[1] > 4.0:
					_go.erase(i)
			1:
				if g[1] >= Crowd.ATTACK_T * 0.62:
					_poke(i, o, d, p, q)
					g[0] = 2
					g[1] = 0.0
			2:
				if g[1] > Crowd.ATTACK_T * 0.45:
					_go.erase(i)
	if (near >= 2 or near >= 1 and _swing_t < -3.0) and _swing_t <= 0.0 and o.state == "approach" and o.stagger <= 0.0 and battle.hero.pos2().distance_to(p) > 3.2:
		_swing_t = randf_range(3.4, 5.0)
		o._begin("sweep")
		o.cd = 0.8


func _poke(i: int, o, d: float, p: Vector2, q: Vector2) -> void:
	if d > 3.0:
		return
	var dir := (p - q).normalized()
	if dealt >= SHARE or randf() < 0.45 or o.state == "attack" and randf() < 0.5:
		Game.sfx("clang", -13.0, randf_range(1.1, 1.3))          # 쳐 냈다
		o.doll.vigor.bump(-0.25)
		crowd.kb[i] = -dir * 3.0
		return
	var amount: float = o.max_hp * NIP * (0.5 if o.unbeaten else 1.0)
	dealt += amount / o.max_hp
	if o.unbeaten:
		o.weary = minf(0.95, o.weary + amount / o.max_hp)
	else:
		o.hp = maxf(o.hp - amount, 1.0)
	o.doll.set_flash(0.45)
	o.doll.vigor.bump(-0.5)
	Game.sfx("hit", -11.0, randf_range(0.95, 1.1))
	battle.fx.splash(o.global_position + Vector3(0, 1.3, 0) - Vector3(dir.x, 0, dir.y) * 0.3, Vector3(dir.x, 0.2, dir.y), false)


## 적장이 휘둘렀다(battle.gd의 officer_strike): 달라붙은 병사들이 나가떨어지고 둘러선 앞줄이 물러선다
func swept(o, rng: float, half: float) -> void:
	if not on:
		return
	var n := 0
	var f: Vector2 = o.forward2()
	for j in crowd.query(o.pos2(), rng, Crowd.HAN):
		var v: Vector2 = crowd.pos[j] - o.pos2()
		var l := maxf(v.length(), 0.2)
		if half < 179.0 and f.dot(v / l) < cos(deg_to_rad(half + 8.0)) or Battlefield.Bulwark.sheer(crowd.pos[j], o.pos2()):
			continue
		_go.erase(j)
		crowd.killer = "적장"
		if crowd.damage(j, 2.2, v / l, 7.0, 0.0, false):
			battle.fx.splash(battle.gpos(crowd.pos[j], 1.2), Vector3(v.x / l, 0.2, v.y / l), true, false)
		n += 1
		if n >= 6:
			break
	if n > 0:
		Game.sfx("hit_heavy", -8.0, 0.95)


## 싸움이 끝났다: 둘러선 채 멈춰 장수를 바라본다
func rest() -> void:
	if not on:
		return
	on = false
	_go.clear()
	for i in spot:
		if _fit(i):
			crowd.job[i] = Crowd.J_WAIT
			crowd.job_at[i] = crowd.pos[i]
			crowd.job_yaw[i] = Crowd.yaw_of(battle.hero.pos2() - crowd.pos[i])
			crowd.job_v[i] = 2.0


## 모두 놓아준다(이긴 뒤의 볼거리가 군사를 새로 세울 때)
func clear() -> void:
	on = false
	_go.clear()
	spot.clear()
	for i in crowd.count:
		crowd.job[i] = Crowd.J_NONE
