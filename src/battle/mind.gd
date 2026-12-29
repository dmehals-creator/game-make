extends RefCounted
## 적장의 생각: 평소 버릇(대열을 맞추고, 쇠뇌를 지키고, 드러난 곳을 친다)과
## 몇십 초마다 벌이는 작전(기병 우회 · 언덕 선점 · 한신 사냥 · 총공격 · 거짓 후퇴).
## 작전은 WARN초 전에 미리 알린다(battle.mind_warn). 받아칠 길이 늘 하나는 있다.

const Army = preload("res://src/battle/army.gd")
const Crowd = preload("res://src/battle/crowd.gd")
const Battlefield = preload("res://src/battle/battlefield.gd")
const WARN := 5.0
## 강 앞에서 머뭇거리는 시간(성격마다): 신중한 장수일수록 건너기를 꺼린다. 우리가 물러나면(꾀면) 곧바로 쫓는다
const SHY := {"fierce": 7.0, "spear": 16.0, "guard": 24.0}
## 성격(대장 버릇에서 옴)마다 좋아하는 작전
const LIKES := {
	"fierce": {"assault": 3.0, "hunt": 2.4, "flank": 1.6, "hill": 0.6, "feint": 0.2},
	"guard": {"hill": 2.6, "feint": 1.2, "flank": 1.4, "assault": 0.8, "hunt": 0.7},
	"spear": {"flank": 2.8, "feint": 2.0, "hill": 1.6, "hunt": 1.2, "assault": 1.0},
}
const TEMPER_NAME := {"fierce": "성급함", "guard": "신중함", "spear": "노련함"}

var army = null
var battle = null
var team := 1
var temper := "guard"
var level := 1                 # 난이도 0 쉬움 · 1 보통 · 2 어려움
var plan := {}
var next_t := 16.0
var time := 0.0
var last := ""
var line_z := -30.0            # 처음 대열을 세우는 줄
var press := 0.0               # 싸움이 무르익을수록 앞으로
var _quiet := 0.0              # 아무도 맞붙지 않은 지 몇 초
var _think := 0.0
var _busy := {}                # 작전에 묶인 부대 번호
var seen := {}


func setup(a, b, t: String, lv: int) -> void:
	army = a
	battle = b
	temper = t if LIKES.has(t) else "guard"
	level = lv
	next_t = [24.0, 17.0, 12.0][lv]


func mine() -> Array:
	if team == 1 and battle.story != null and battle.story.mindless():
		return []
	var list: Array = army.alive_units(team)
	# 열전의 싸움: 요충지를 지키는 부대는 작전에 끌려 나가지 않는다
	if team == 1 and battle.story != null and list.size() > 1:
		for u in battle.story.posts():
			list.erase(u)
	if battle.war != null and battle.war.siege != null and team == 1:
		return list.filter(func(u): return not battle.war.siege.posted(u))
	return list


func theirs() -> Array:
	return army.alive_units(1 - team)


func tick(delta: float) -> void:
	time += delta
	press += delta
	if not plan.is_empty():
		_plan_tick(delta)
	else:
		next_t -= delta
		if next_t <= 0.0:
			_choose()
	_quiet = 0.0 if army.units.any(func(u): return not u.broken and u.engaged > 0.08) else _quiet + delta
	_think -= delta
	if _think <= 0.0:
		_think = [0.9, 0.6, 0.4][level]
		_habits()


## 뒤이어 올 부대도 없는데 서로 기다리기만 한다: 남은 기병이 마지막으로 들이친다
func _last_ride() -> bool:
	return _quiet > 10.0 and battle != null and battle.war.waves.is_empty()


# ---------- 평소 버릇 ----------
func _habits() -> void:
	var us := mine()
	var them := theirs()
	if us.is_empty() or them.is_empty():
		return
	var taken := {}
	for u in us:
		if _busy.has(u.id) or u.frozen > 0.0:
			continue
		match u.kind:
			Army.BOW:
				_bow_habit(u, us, them)
			Army.CAV:
				var near := _this_side(u, them)
				if near.is_empty() or battle.war.grand.foe_waits() and _shy(u):
					_stay(u)
				else:
					_cav_habit(u, us, near)
			_:
				var near := _this_side(u, them)
				if near.is_empty() or _shy(u):
					_stay(u)
				else:
					_inf_habit(u, us, near, taken)


## 불어난 강이나 불길이 갈라놓았으면 이쪽의 상대만 본다
func _this_side(u, them: Array) -> Array:
	if not Battlefield.torrent and not Battlefield.ablaze:
		return them
	return them.filter(func(v): return not Battlefield.parted(u.pos, v.pos))


## 강이나 갈대밭 앞에서 머뭇거리는가: 아직 들어서지 않은 보병이 건너편의 우리를 보며 망설인다
func _shy(u) -> bool:
	if not Battlefield.trap_on() or team != 1 or u.engaged > 0.1 or battle.war.grand.lured:
		return false
	if u.pos.y > Battlefield.trap_z(u.pos.x) - Battlefield.trap_half() * 0.6:
		return false
	if battle.war.grand.foe_waits():
		return true                 # 둑을 막아 두고(불씨를 숨겨 두고) 우리가 들어서기를 기다린다
	return time < float(SHY[temper])


## 둑에서 물러나 줄을 맞추고 기다린다
func _stay(u) -> void:
	if u.engaged > 0.1:
		return
	var side := 1.0 if u.pos.y > Battlefield.trap_z(u.pos.x) else -1.0
	var edge := Battlefield.trap_z(u.pos.x) + side * (Battlefield.trap_half() + 6.0)
	var at := Vector2(u.pos.x, maxf(u.pos.y, edge) if side > 0.0 else minf(u.pos.y, edge))
	if at.distance_to(u.pos) > 3.0:
		if u.order != Army.MOVE:
			army.order(u, Army.MOVE, Army.clamp_field(at), null, "mind")
	elif u.order != Army.HOLD:
		army.order(u, Army.HOLD, u.pos, null, "mind")


func _inf_habit(u, us: Array, them: Array, taken: Dictionary) -> void:
	if u.engaged > 0.15:
		if u.order != Army.ATTACK or u.target == null or u.target.broken:
			army.order(u, Army.ATTACK, Vector2.INF, _nearest(u, them), "mind")
		return
	# 대열이 흐트러졌으면 물러나 추스른다(어려움에서만 잘 한다)
	if u.open > 2.0 and u.engaged < 0.1 and level > 0:
		if u.order != Army.HOLD:
			army.order(u, Army.HOLD, u.pos, null, "mind")
		return
	# 적 기병이 다가오면 창을 세운다
	for v in them:
		if v.kind == Army.CAV and v.pos.distance_to(u.pos) < 24.0 and (v.target == u or v.pos.distance_to(u.pos) < 14.0):
			if u.order != Army.HOLD:
				army.order(u, Army.HOLD, u.pos, null, "mind")
				u.face = Crowd.yaw_of(v.pos - u.pos)
			return
	# 처음에는 줄을 맞추며 쇠뇌를 쏘고, 때가 되면 저마다 앞의 적에게 붙는다
	var wait: float = {"fierce": 7.0, "spear": 13.0, "guard": 19.0}[temper]
	if time < wait:
		return
	if u.order in [Army.ATTACK, Army.CHARGE] and u.target != null and not u.target.broken:
		taken[u.target.id] = int(taken.get(u.target.id, 0)) + 1
		return
	var best = null
	var bs := 1e9
	for v in them:
		var s: float = v.pos.distance_to(u.pos) + 14.0 * int(taken.get(v.id, 0))
		if v.kind == Army.CAV:
			s += 18.0
		elif v.kind == Army.BOW:
			s -= 4.0
		if v.open > 0.0 or v.engaged > 0.25:
			s -= 9.0
		if s < bs:
			bs = s
			best = v
	if best != null:
		taken[best.id] = int(taken.get(best.id, 0)) + 1
		army.order(u, Army.ATTACK, Vector2.INF, best, "mind")


func _bow_habit(u, us: Array, them: Array) -> void:
	# 기병이나 보병이 덮쳐 오면 우리 보병 뒤로 물러난다
	var danger = null
	for v in them:
		var d: float = v.pos.distance_to(u.pos)
		if v.kind != Army.BOW and d < (20.0 if v.kind == Army.CAV else 11.0) and u.engaged < 0.3:
			danger = v
			break
	if danger != null and level > 0:
		if u.order != Army.BACK:
			var guard = _nearest_kind(u, us, Army.INF)
			var away: Vector2 = (u.pos - danger.pos).normalized()
			var at: Vector2 = u.pos + away * 14.0
			if guard != null:
				at = guard.pos + (guard.pos - danger.pos).normalized() * 8.0
			army.order(u, Army.BACK, at, null, "mind")
		return
	if u.order == Army.BACK and u.order_t < 4.0:
		return
	# 닿을 만큼 다가가되, 보병 줄보다 앞서지 않는다
	var foe = _nearest(u, them)
	if foe == null:
		return
	var rng: float = army.reach_of(u)
	var d2: float = foe.pos.distance_to(u.pos)
	if d2 > rng * 0.95:
		var front = _nearest_kind(u, us, Army.INF)
		var to: Vector2 = (foe.pos - u.pos).normalized()
		var at2: Vector2 = u.pos + to * (d2 - rng * 0.85)
		if front != null and (at2 - front.pos).dot(to) > -5.0:
			at2 = front.pos - to * 6.5
		if at2.distance_to(u.pos) > 3.0 and (u.order != Army.MOVE or u.goal.distance_to(at2) > 5.0):
			army.order(u, Army.MOVE, at2, null, "mind")
	elif u.order != Army.HOLD:
		army.order(u, Army.HOLD, u.pos, null, "mind")


func _cav_habit(u, us: Array, them: Array) -> void:
	if u.order in [Army.ATTACK, Army.CHARGE] and u.target != null and not u.target.broken:
		# 헛된 짓은 그만둔다: 창을 세운 보병 정면
		if not _last_ride() and u.target.kind == Army.INF and u.target.engaged < 0.1 and u.target.order == Army.HOLD and u.ride != "run" and level > 0:
			army.order(u, Army.MOVE, _wing(u), null, "mind")
		return
	if time < 12.0:
		return
	# 드러난 쇠뇌 · 다른 부대와 맞붙은 보병의 옆 · 우리 쇠뇌를 노리는 기병
	var best = null
	var bs := 34.0 if level < 2 else 44.0
	if _last_ride():
		bs = 400.0
	for v in them:
		var d: float = v.pos.distance_to(u.pos)
		var s := d
		if v.kind == Army.BOW:
			s -= 16.0 if not _guarded(v, them) else -8.0
		elif v.kind == Army.CAV:
			s -= 4.0 if v.target != null and v.target.kind == Army.BOW else -10.0
		else:
			s -= 12.0 if v.engaged > 0.2 else -60.0
		if v.open > 0.0:
			s -= 10.0
		if s < bs:
			bs = s
			best = v
	if best != null:
		army.order(u, Army.ATTACK, Vector2.INF, best, "mind")
	elif u.order == Army.HOLD and u.pos.distance_to(_wing(u)) > 14.0:
		army.order(u, Army.MOVE, _wing(u), null, "mind")


## 기병이 기다리는 자리: 보병 줄의 바깥 뒤
func _wing(u) -> Vector2:
	var c := Vector2.ZERO
	var n := 0
	for v in mine():
		if v.kind == Army.INF:
			c += v.pos
			n += 1
	if n == 0:
		return u.pos
	c /= n
	var sx := signf(u.pos.x - c.x) if absf(u.pos.x - c.x) > 2.0 else (1.0 if u.id % 2 == 0 else -1.0)
	return Army.clamp_field(c + Vector2(sx * 26.0, -8.0 if team == 1 else 8.0))


## 이 부대 둘레(11m)에 지켜 줄 보병이 있는가
func _guarded(u, side: Array) -> bool:
	for v in side:
		if v != u and v.kind == Army.INF and v.pos.distance_to(u.pos) < 11.0 and v.engaged < 0.2:
			return true
	return false


func _nearest(u, list: Array):
	var best = null
	var bd := 1e9
	for v in list:
		var d: float = v.pos.distance_to(u.pos)
		if d < bd:
			bd = d
			best = v
	return best


func _nearest_kind(u, list: Array, k: int):
	return _nearest(u, list.filter(func(v): return v.kind == k and v != u))


# ---------- 작전 ----------
func _choose() -> void:
	next_t = randf_range(13.0, 20.0) * [1.5, 1.0, 0.75][level]
	if Battlefield.torrent or Battlefield.ablaze or battle.war.grand.foe_waits():
		next_t = 5.0                # 강이나 불길이 길을 끊은 동안, 덫을 놓고 기다리는 동안에는 작전을 벌이지 않는다
		return
	var us := mine()
	var them := theirs()
	if us.size() < 2 or them.is_empty():
		return
	var cav: Array = us.filter(func(u): return u.kind == Army.CAV and u.engaged < 0.3)
	var inf: Array = us.filter(func(u): return u.kind == Army.INF and u.open <= 0.0)
	var free: Array = inf.filter(func(u): return u.engaged < 0.15)
	var can := {}
	if not cav.is_empty():
		can["flank"] = 1.0
		if inf.any(func(u): return u.engaged > 0.1) and not free.is_empty():
			can["feint"] = 1.0
	if army.hill != Vector2.INF and army.hill_owner != team and not free.is_empty():
		can["hill"] = 1.4 if army.hill_owner == 1 - team else 1.0
	if battle != null and battle.hero != null and (not free.is_empty() or not cav.is_empty()):
		# 한신 혼자 깊이 들어와 있을수록 노린다
		var alone := true
		for v in them:
			if v.pos.distance_to(battle.hero.pos2()) < 14.0:
				alone = false
		can["hunt"] = 2.2 if alone else 0.9
	if free.size() >= 2 and time > 22.0:
		can["assault"] = 1.0 + clampf(army.tide / -60.0, 0.0, 1.0)
	var sum := 0.0
	for k in can:
		can[k] *= float(LIKES[temper].get(k, 1.0)) * (0.35 if k == last else 1.0)
		sum += can[k]
	if sum <= 0.0:
		return
	var r := randf() * sum
	for k in can:
		r -= can[k]
		if r <= 0.0:
			_begin(k, cav, inf, free, them)
			return


func _begin(k: String, cav: Array, inf: Array, free: Array, them: Array) -> void:
	last = k
	seen[k] = int(seen.get(k, 0)) + 1
	plan = {"id": k, "t": 0.0, "go": false, "units": []}
	match k:
		"flank":
			var u = cav[0]
			var target = null
			var bs := 1e9
			for v in them:
				var s: float = v.pos.distance_to(u.pos) + [18.0, 0.0, 30.0][v.kind]
				if s < bs:
					bs = s
					target = v
			var sx := signf(u.pos.x - target.pos.x) if absf(u.pos.x - target.pos.x) > 6.0 else (1.0 if randf() < 0.5 else -1.0)
			var side: Vector2 = Army.clamp_field(target.pos + Vector2(sx * 34.0, 3.0))
			plan.units = [u]
			plan["target"] = target
			plan["via"] = [Army.clamp_field(Vector2(side.x, (u.pos.y + side.y) * 0.5)), side]
			plan["side"] = "왼쪽" if sx < 0.0 else "오른쪽"
			plan["path"] = [u.pos, plan.via[0], side, target.pos]
		"hill":
			free.sort_custom(func(a, b): return a.pos.distance_to(army.hill) < b.pos.distance_to(army.hill))
			plan.units = [free[0]]
			for u in mine():
				if u.kind == Army.BOW and u.engaged < 0.1:
					plan.units.append(u)
					break
			plan["path"] = [free[0].pos, army.hill]
		"hunt":
			var h: Vector2 = battle.hero.pos2()
			var pool := cav + free
			pool.sort_custom(func(a, b): return a.pos.distance_to(h) < b.pos.distance_to(h))
			plan.units = pool.slice(0, 2 if level < 2 else 3)
			plan["path"] = [plan.units[0].pos, h]
		"assault":
			plan.units = free
			plan["path"] = [free[0].pos, _nearest(free[0], them).pos]
		"feint":
			var bait: Array = inf.filter(func(u): return u.engaged > 0.1)
			plan.units = [bait[0], cav[0]]
			plan["bait"] = bait[0]
			plan["cav"] = cav[0]
			plan["path"] = [bait[0].pos, bait[0].pos + Vector2(0, -24.0 if team == 1 else 24.0)]
	for u in plan.units:
		_busy[u.id] = true
	if battle != null:
		battle.mind_warn(plan)


func _plan_tick(delta: float) -> void:
	plan.t += delta
	var us: Array = plan.units.filter(func(u): return not u.broken)
	if us.is_empty():
		_end()
		return
	if not plan.go:
		if plan.t < WARN:
			return
		plan.go = true
		plan["mark"] = {"side": army.log.side[team], "broken": army.log.broken[1 - team],
			"hp": battle.hero.hp if battle != null else 0.0, "fallen": int(battle.war.stats.get("fallen", 0)) if battle != null else 0}
		_go(us)
		if battle != null:
			battle.mind_go(plan)
		return
	var run: float = plan.t - WARN
	match String(plan.id):
		"flank":
			if run > 26.0 or us[0].order == Army.HOLD or plan.target.broken:
				_end()
		"hill":
			if run > 30.0 or army.hill_owner == team:
				for u in us:
					army.order(u, Army.HOLD, u.pos, null, "mind")
				_end()
		"hunt":
			if run > 17.0 or battle.hero.state == "dead":
				_end()
		"assault":
			if run > 20.0:
				_end()
		"feint":
			_feint_tick(run)


func _go(us: Array) -> void:
	match String(plan.id):
		"flank":
			army.order(us[0], Army.ATTACK, Vector2.INF, plan.target, "mind", plan.via)
			us[0].pow = 1.3
			us[0].pow_t = 20.0
			us[0].surprise = true
		"hill":
			for k in us.size():
				army.order(us[k], Army.MOVE, army.hill + Vector2(0, -3.0 * k), null, "mind")
		"hunt":
			for u in us:
				army.order(u, Army.HUNT, Vector2.INF, null, "mind")
				u.pow = 1.2
				u.pow_t = 17.0
		"assault":
			for u in mine():
				if u.kind == Army.INF:
					army.order(u, Army.CHARGE, Vector2.INF, null, "mind")
					u.pow = 1.2
					u.pow_t = 14.0
				army.cheer(u, 8.0)
		"feint":
			var b = plan.bait
			if not b.broken:
				army.order(b, Army.BACK, plan.path[1], null, "mind")
			army.order(plan.cav, Army.MOVE, Army.clamp_field(plan.path[1] + Vector2(24.0 * (1.0 if plan.cav.pos.x > b.pos.x else -1.0), 2.0)), null, "mind")


## 거짓 후퇴: 쫓아온 부대가 있으면 돌아서서 기병과 함께 친다. 아무도 쫓지 않으면 헛일이 된다.
func _feint_tick(run: float) -> void:
	var b = plan.bait
	if plan.has("sprung"):
		if run - float(plan.sprung) > 14.0:
			_end()
		return
	if run < 4.0 or b.broken:
		if b.broken:
			_end()
		return
	for v in theirs():
		if v.order in [Army.ATTACK, Army.CHARGE] and v.kind == Army.INF and v.pos.distance_to(b.pos) < 15.0:
			plan["sprung"] = run
			army.order(b, Army.ATTACK, Vector2.INF, v, "mind")
			b.pow = 1.35
			b.pow_t = 14.0
			army.shock(v, 8.0, 45.0, "적의 덫")
			if not plan.cav.broken:
				army.order(plan.cav, Army.ATTACK, Vector2.INF, v, "mind")
			if battle != null:
				battle.mind_sprung(plan, v)
			return
	if run > 10.0:
		_end()


## 작전이 통했나: 시작할 때와 견준다. 통하지 않았으면 우리가 막아 낸 것(결과 화면의 복기에 적는다)
func _worked() -> bool:
	var m: Dictionary = plan.get("mark", {})
	if m.is_empty():
		return false                # 벌이기도 전에 무너졌다
	match String(plan.id):
		"flank":
			return army.log.side[team] > m.side
		"hill":
			return army.hill_owner == team
		"hunt":
			return battle.hero.hp < m.hp - battle.hero.max_hp * 0.35 or int(battle.war.stats.get("fallen", 0)) > m.fallen
		"assault":
			return army.log.broken[1 - team] > m.broken
		"feint":
			return plan.has("sprung")
	return true


## 작전을 간파당했다(wits.gd): 벌이던 부대들이 그 자리에 선다. 돌려줌: 그 부대들
func foil() -> Array:
	if plan.is_empty():
		return []
	var us: Array = plan.units.filter(func(u): return not u.broken and u.team == team)
	for u in us:
		army.order(u, Army.HOLD, u.pos, null, "mind")
		u.pow_t = 0.0
		u.surprise = false
	_end(true)
	next_t = maxf(next_t, 16.0)
	return us


## 이 부대를 한동안 부리지 않는다(이간 · 거짓 명령에 걸려 말을 듣지 않는다)
func hold_out(u, on: bool) -> void:
	if on:
		_busy[u.id] = true
		if not plan.is_empty() and u in plan.units:
			_end(true)
			_busy[u.id] = true
	else:
		_busy.erase(u.id)


## 이 부대는 이제 우리 것이 아니다(항복했다)
func forget(u) -> void:
	if not plan.is_empty() and (u in plan.units or plan.get("target") == u):
		_end(true)
	_busy.erase(u.id)


func _end(foiled := false) -> void:
	if battle != null and not army.over:
		battle.mind_end(plan, not foiled and _worked())
	for u in plan.units:
		_busy.erase(u.id)
	plan = {}
