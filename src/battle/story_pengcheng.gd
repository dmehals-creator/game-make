extends "res://src/battle/story.gd"
## 열전 — 유방 「팽성 · 큰 바람」(기원전 205년 4월).
## 세 겹으로 에워싸인 채 큰 바람이 불 때까지 버티고, 바람이 적을 쓰러뜨리면 서북쪽으로 달아난다.
## 달아나는 길에 둘이 막아선다: 말로 돌려보낼 수 있는 정공, 맞설 수 없는 항우. 많이 살려 나갈수록 잘한 싸움이다.

const Field = preload("res://src/battle/pengcheng_field.gd")
const Heroes = preload("res://src/hero/heroes.gd")

enum { RING, GALE, RUN }
## [쉬움, 보통, 어려움]. wind = 큰 바람이 불 때까지(초), every = 새 부대가 조여 오는 사이, vigor = 우리 힘의 곱, hold·ward = 버틸 때·달아날 때 덜 다치는 곱
const BOOK := {
	"wind": [74.0, 88.0, 100.0], "every": [27.0, 23.0, 20.0], "vigor": [1.5, 1.28, 1.12],
	"hold": [1.3, 1.15, 1.0], "ward": [2.0, 1.6, 1.3], "knight_hp": [190.0, 230.0, 270.0], "king_hp": [170.0, 210.0, 250.0], "king_run": [5.5, 5.9, 6.2], "king_might": [1.2, 1.45, 1.7],
}
const DIRS := [["서쪽", Vector2(-1.0, -0.1)], ["동쪽", Vector2(1.0, -0.1)], ["북쪽", Vector2(0.0, -1.0)], ["북서쪽", Vector2(-0.72, -0.7)], ["북동쪽", Vector2(0.72, -0.7)]]
const CINE := 6.0              # 바람의 볼거리(초)와 화면을 바꾸는 때
const CUT := 1.9
const OUT_R := 6.0             # 빠져나갈 곳에 다 왔다고 볼 거리
const LEAVE_R := 16.0
const LEAVE_SEC := 2.2         # 살길에 이만큼 서 있으면 떠난다. 비켜서 있으면 군사를 먼저 내보낼 수 있다
const WAIT_K := 0.24           # 뒤따라 달려오는 부대가 있으면 그만큼 더디게 떠난다(9초쯤 기다려 준다)
const COME_R := 64.0
const NEAR_R := 30.0           # 떠날 때 이 안에 있는 부대는 뒤따라 나온 것으로 본다

var stage := RING
var wind_k := 0.0              # 바람이 모인 정도(0~1)
var out := 0                   # 빠져나간 군사
var kids := false
var plead := false
var run_t := 0.0
var _front := -999.0           # 바람의 앞머리(pengcheng_field.gd의 WIND 쪽으로)
var _hit := {}                 # 바람을 맞은 병사
var _blown := 0                # 그 가운데 쓰러진 병사
var _told := false
var _arrows: Array = []
var _sent := 0
var _dir := -1
var _said := 0
var _fence_cd := 0.0
var _cmd := 0.0
var _knight = null             # 정공의 부대
var _knight_t := 0.0
var _king = null
var _king_t := -1.0
var _start := Vector2.ZERO
var _leave := 0.0
var _chased := 0


# ---------- 앞 이야기 ----------
func cards() -> Array:
	return [["팽성 — 기원전 205년 4월", "한왕 유방이 오십육만을 모아 항우의 도읍을 빼앗고, 날마다 잔치를 열었다"],
		["새벽에 항우가 돌아왔다", "정병 삼만. 한낮이 되자 한의 군대는 크게 무너졌다"],
		["세 겹으로 에워싸였다", "수수(睢水)를 등진 강가, 유방 곁에 남은 것은 몇 부대뿐"]]


func shot(n: int, u: float) -> Array:
	match n:
		0:
			return [Vector3(16.0 + u * 8.0, 13.0 - u * 1.0, -84.0), Vector3(62.0, 9.0, -176.0)]
		1:
			return [Vector3(-26.0 + u * 14.0, 3.4, -42.0 - u * 3.0), Vector3(-30.0 + u * 30.0, 2.6, -66.0)]
	return [Vector3(3.0 - u * 3.0, 30.0 + u * 13.0, 37.0 + u * 4.0), Vector3(0.0, 0.0, -16.0)]


# ---------- 군대 ----------
func muster(w) -> void:
	super(w)
	var army = w.army
	# 성급하게 몰아치는 군대다(송곳진) — 둥글게 뭉치면 버틴다
	w.foe_form = "wedge"
	army.formation[1] = "wedge"
	army.tide_hi = 45.0
	army.vigor[0] = float(army.vigor[0]) * float(Game.arg_value("--us-vigor", str(BOOK.vigor[lv()])))
	army.ward[0] = float(BOOK.hold[lv()])
	w.waves = []
	_next_wave(1.25)
	# 달아날 곳이 없는 군대는 쉽게 흩어지지 않는다
	for u in army.units:
		if u.team == 0:
			for s in u.squads:
				w.crowd.sq_floor[s] = 20.0
	battle.field.extra.ring(w.crowd)
	# 시험용: 바람이 불기 몇 초 앞에서 시작
	if Game.has_arg("--story-at"):
		t = float(BOOK.wind[lv()]) - float(Game.arg_value("--story-at", "1"))


## 적은 강을 뺀 세 쪽에서 조여 온다
func arrange(inf: Array, bow: Array, cav: Array, _z: float) -> void:
	var at := [Vector2(-3, -38), Vector2(-31, -29), Vector2(30, -29), Vector2(-40, -8), Vector2(40, -8)]
	for i in inf.size():
		var p: Vector2 = at[mini(i, 4)]
		war.army.place(inf[i], p, Crowd.yaw_of(Field.C - p))
	for i in bow.size():
		var p := Vector2(-14.0 + 30.0 * i, -46.0)
		war.army.place(bow[i], p, Crowd.yaw_of(Field.C - p))
	for i in cav.size():
		var p := Vector2(43.0 if i % 2 == 0 else -43.0, 2.0)
		war.army.place(cav[i], p, Crowd.yaw_of(Field.C - p))


## 둥근진이면 세 쪽을 보고 선다: 좌군은 서쪽, 중군은 북쪽, 우군은 동쪽, 쇠뇌와 기병은 안에
func arrange_ours(ours: Array) -> void:
	if war.form != "circle":
		return
	var inf: Array = ours.filter(func(u): return u.kind == Army.INF)
	inf.sort_custom(func(a, b): return a.pos.x < b.pos.x)
	var spots := [[Vector2(-15.5, -4.0), -PI * 0.5 - 0.35], [Vector2(0.0, -14.0), PI], [Vector2(15.5, -4.0), PI * 0.5 + 0.35], [Vector2(0.0, 6.0), PI]]
	for i in inf.size():
		var q: Array = spots[mini(i, 3)]
		war.army.place(inf[i], q[0], q[1])
	for u in ours:
		if u.kind == Army.BOW:
			war.army.place(u, Vector2(0.0, -4.5), PI)
		elif u.kind == Army.CAV:
			# 대장 둘레를 비운다(말들이 화면을 가리지 않게)
			war.army.place(u, Vector2(-19.0, 13.0), -PI * 0.5 - 0.7)


func _next_wave(early: float = 1.0) -> void:
	_sent += 1
	var pick := randi() % DIRS.size()
	while pick == _dir:
		pick = randi() % DIRS.size()
	_dir = pick
	var d: Vector2 = (DIRS[pick][1] as Vector2).normalized()
	var side := Vector2(-d.y, d.x)
	var m: float = 86.0 + [-6.0, 0.0, 6.0][lv()]
	var hp: float = 1.75 * [0.88, 1.0, 1.1][lv()]
	var units := []
	match _sent % 3:
		1:
			units = [[Army.INF, "초의 보병", 60, m, hp, 36.0]]
		2:
			units = [[Army.CAV, "초의 기병", 24, m, hp, 40.0]]
		0:
			units = [[Army.INF, "강동의 보병", 60, m, hp, 38.0], [Army.CAV, "강동의 기병", 16, m, hp, 40.0]]
	var at := Field.C + d * 45.0
	war.waves.append({"name": "초군", "t": float(BOOK.every[lv()]) * early, "units": units, "side": "", "where": DIRS[pick][0], "warned": false,
		"spots": [at + side * 6.0, at - side * 11.0], "to": Vector2(0.0, -4.0)})


# ---------- 싸우는 동안 ----------
func tick(delta: float) -> void:
	super(delta)
	_fence_cd = maxf(0.0, _fence_cd - delta)
	match stage:
		RING:
			_ring_tick()
		GALE:
			_gale_tick(delta)
		RUN:
			_run_tick(delta)


func _ring_tick() -> void:
	wind_k = clampf(t / float(BOOK.wind[lv()]), 0.0, 1.0)
	# 하늘이 누렇게 어두워지고 바람이 일기 시작한다
	battle.weather.gust(0.30 * smoothstep(0.45, 1.0, wind_k))
	if war.waves.is_empty() and wind_k < 0.74:
		_next_wave()
	if wind_k > 0.80 and _said < 2:
		_said = 2
		_close_in()
	if wind_k > 0.5 and _said < 1:
		_said = 1
		battle.hud.banner("서북쪽 하늘이 누렇다", "바람이 모인다 — 조금만 더 버텨라", true, 2.6)
		Game.sfx("gale", -9.0)
	if wind_k > 0.92 and _said < 3:
		_said = 3
		battle.hud.note("깃발이 뒤집힌다 — 곧 큰 바람이 온다", true)
		Game.sfx("gale", -6.0)
	for u in war.army.alive_units(0):
		var v: Vector2 = u.goal - Field.C
		if v.length() > 42.0:
			u.goal = Field.C + v.normalized() * 42.0
	if wind_k >= 1.0 and battle.hero.state != "dead":
		_gale()


## 바람이 오기 바로 앞: 세 겹이 한꺼번에 조여 온다
func _close_in() -> void:
	war.waves = []
	battle.hud.banner("세 겹이 한꺼번에 조여 온다", "둥글게 뭉쳐라 — 바람이 바로 저기 있다", false, 3.0)
	battle.foe_say("m_assault")
	Game.sfx("horn", -1.0)
	Game.sfx("drum", 0.0, 0.7)
	var m: float = 90.0 + [-6.0, 0.0, 6.0][lv()]
	var hp: float = 1.75 * [0.88, 1.0, 1.1][lv()]
	for q in [[Army.INF, "서쪽 겹", Vector2(-1.0, 0.05), 60], [Army.INF, "동쪽 겹", Vector2(1.0, 0.05), 60], [Army.CAV, "북쪽 기병", Vector2(0.15, -1.0), 24], [Army.INF, "북서쪽 겹", Vector2(-0.7, -0.72), 60]].slice(0, 3 + (1 if lv() > 0 else 0)):
		var at: Vector2 = Field.C + (q[2] as Vector2).normalized() * 45.0
		var u = war.army.join_unit(1, q[0], q[1], at, Crowd.yaw_of(-(q[2] as Vector2)), q[3], m, hp, 38.0)
		if u != null:
			war.army.order(u, Army.HUNT if q[0] == Army.CAV else Army.MOVE, Vector2(at.x * 0.25, -6.0), null, "mind")
			battle.fx.dust(battle.gpos(at, 0.0), 7.0, 26, 2.4)
			_arrows.append(battle.fx.path_arrow([at, at.lerp(Vector2(0, -5), 0.6)], Color(0.72, 0.14, 0.1), 7.0, battle.ground_y, 7.0))
	battle._rebuild_flags()


# ---------- 큰 바람 ----------
func _gale() -> void:
	stage = GALE
	war.waves = []
	_front = -124.0
	_start = battle.hero.pos2()
	battle.hero.control = false
	battle.hero.inv_t = 9.0
	battle.hero.yaw = atan2(-Field.WIND.x, -Field.WIND.y)
	if battle.hero.riding():
		battle.hero.horse.yaw = battle.hero.yaw
	battle.hud.banners.clear()
	for a in _arrows:
		if is_instance_valid(a):
			a.queue_free()
	_arrows.clear()
	battle.hud.banner("큰 바람이 분다", "나무가 꺾이고 지붕이 날아가, 한낮이 어두컴컴해졌다", true, 3.4)
	Game.sfx("gale", 1.0)
	Game.sfx("quake", -4.0, 0.7)
	battle.say(battle.hero_id, "k_wind", 6, 0.7)
	cine(0.55, CINE)


func _gale_tick(delta: float) -> void:
	var rdt := delta / maxf(Engine.time_scale, 0.0001)
	var c := _cine_t
	# 멀리서 다가올 때는 빠르게, 세 겹을 쓸 때는 눈으로 따라갈 만큼, 우리를 덮친 뒤에는 단숨에
	_front += rdt * (34.0 if c < CUT else (28.0 if _front < 12.0 else 120.0))
	battle.weather.gust(lerpf(0.30, 0.62, smoothstep(0.4, CUT, c)) + 0.38 * smoothstep(CUT + 1.6, CINE - 1.2, c))
	if _front > 60.0 and not _told:
		# 바람이 지나간 자리: 얼마나 쓰러졌는지
		_told = true
		battle.hud.banners.clear()
		battle.hud.banner("쓰러진 초군 %s" % str(_blown + battle.field.extra.fallen()), "세 겹이 무너졌다 — 서북으로 빠져나가라", true, 2.6)
		Game.sfx("roar", -6.0, 0.8)
	battle.field.extra.storm(_front, rdt, battle.fx, _front < 34.0)
	_blow_foes()
	Game.shake = maxf(Game.shake, 0.5 * smoothstep(0.6, 2.4, c) * (1.0 - smoothstep(CINE - 1.0, CINE, c)))
	if c < CUT:
		# 에워싼 초군의 등 뒤로 모래의 벽이 솟는다. 그들은 우리를 보느라 아직 모른다
		var at := Field.C - Field.WIND * (33.0 - c * 1.6)
		battle.cine_pos = Vector3(at.x + 3.0, 3.1 + c * 0.3, at.y - 2.0)
		battle.cine_look = Vector3(at.x - Field.WIND.x * 30.0, 6.4 + c * 1.3, at.y - Field.WIND.y * 30.0)
	else:
		# 강 쪽 높은 데서: 벽 앞으로 병사와 깃발과 지붕이 날아 나온다. 끝에는 벽이 화면까지 덮친다
		if c - rdt < CUT:
			battle._cine_snap = true
		var u := (c - CUT) / (CINE - CUT)
		battle.cine_pos = Vector3(15.0 - u * 2.0, 12.5 + u * 2.5, 13.0 + u * 1.0)
		battle.cine_look = Vector3(-17.0, 3.0 - u * 1.0, -34.0)
	if cine_step(delta, CINE):
		_flee()


## 바람이 닿은 적마다: 넷에 하나는 날아가 쓰러지고, 나머지는 떠밀려 몸을 가누지 못한다
func _blow_foes() -> void:
	var crowd = war.crowd
	crowd.killer = "큰 바람"
	var die: float = [0.32, 0.26, 0.21][lv()]
	for i in crowd.count:
		if _hit.has(i) or not crowd.alive(i) or (crowd.pos[i] as Vector2).dot(Field.WIND) > _front + Field.AHEAD:
			continue
		_hit[i] = true
		if crowd.team[i] == 0:
			crowd.kb[i] += Field.WIND * 2.2
			continue
		if randf() < die:
			_blown += 1
			crowd.damage(i, 99.0, Field.WIND, 12.0 + randf() * 7.0, 6.0 + randf() * 6.0, false)
		else:
			crowd.blow(i, Field.WIND, 10.0, 6.0)


func _flee() -> void:
	stage = RUN
	run_t = 0.0
	war.stats["wind"] = int(war.clock)
	battle.hero.control = true
	battle.hero.inv_t = 0.6
	battle.hero.momentum = maxf(battle.hero.momentum, 70.0)
	battle.weather.gust(1.0)
	battle.field.extra.clear_path(Vector2(minf(_start.x, 6.0), maxf(_start.y, -20.0)))
	battle.field.extra.put_kids()
	var army = war.army
	army.tide_lo = -92.0
	army.tide_hi = 70.0
	army.add_tide(28.0)
	# 바람이 초군의 얼굴로 분다("逢迎楚軍"): 걸음도 힘도 떨어진다
	army.vigor[1] = float(army.vigor[1]) * 0.74
	army.haste = [1.24, 0.84]
	army.flee[0] = true
	army.ward[0] = float(BOOK.ward[lv()])
	army.brittle[0] = 0.3
	if war.plot_state.get("id", "") == "feint":
		war.plot_state = {}          # 거짓 후퇴를 하던 중이라도 돌아서지 않는다
	for u in army.alive_units(1):
		army.shock(u, 24.0, 130.0, "큰 바람")
		u.frozen = 6.0
	for u in army.alive_units(0):
		army.cheer(u, 14.0)
		army.order(u, Army.FOLLOW, Vector2.INF, null, "story")
	battle.objective = objective()
	battle.hud.banner("서북쪽으로 달아나라", "적이 정신을 차리기 전에 — 군사를 되도록 많이 데리고", true, 3.2)
	Game.sfx("drum", 0.0, 1.15)
	Game.sfx("roar", -2.0)


# ---------- 달아나기 ----------
func _run_tick(delta: float) -> void:
	run_t += delta
	var h: Vector2 = battle.hero.pos2()
	_lead(delta, h)
	_kids_tick(h)
	_block_tick(delta, h)
	_chase_tick(h)
	# 살길에 서면 떠난다. 뒤따라 달려오는 부대가 있으면 그들이 들어올 동안 조금 더 버틴다(비켜서면 얼마든지 기다린다)
	if h.distance_to(Field.EXIT) < OUT_R and battle.hero.state != "dead":
		var coming := _coming()
		if _leave <= 0.0 and coming > 0:
			battle.hud.note("뒤따라오는 부대를 기다린다 — 비켜서면 더 기다릴 수 있다", true)
		_leave += delta * (WAIT_K if coming > 0 else 1.0)
		if _leave >= LEAVE_SEC or _late() == 0:
			war.army.over = true
			battle._set_phase("victory")
	else:
		_leave = maxf(0.0, _leave - delta * 0.6)


## 아직 빠져나가지 못한 부대 가운데 살길에서 먼 것
func _late() -> int:
	return war.army.alive_units(0).filter(func(u): return u.pos.distance_to(Field.EXIT) > NEAR_R).size()


## 살길로 달려오고 있는 부대(적에게 붙들린 부대는 빼고)
func _coming() -> int:
	return war.army.alive_units(0).filter(func(u):
		var d: float = u.pos.distance_to(Field.EXIT)
		return d > LEAVE_R and d < COME_R and u.engaged < 0.35).size()


## 정신을 차린 초군이 뒤를 쫓는다
func _chase_tick(h: Vector2) -> void:
	if _chased > 1 or run_t < [9.0, 27.0][_chased]:
		return
	_chased += 1
	var m: float = 82.0 + [-6.0, 0.0, 6.0][lv()]
	var hp: float = 1.6 * [0.88, 1.0, 1.1][lv()]
	var back := (h - Field.EXIT).normalized()
	var list := [[Army.CAV, "초의 추격 기병", 24, 40.0], [Army.INF, "초의 추격대", 60, 34.0]] if _chased == 1 else [[Army.CAV, "강동의 추격 기병", 24, 40.0]]
	for i in list.size():
		var q: Array = list[i]
		var at: Vector2 = h + back.rotated([0.75, -0.35][i] if _chased == 1 else -0.9) * 34.0
		at = Vector2(clampf(at.x, -56.0, 56.0), clampf(at.y, -86.0, 11.0))
		var u = war.army.join_unit(1, q[0], q[1], at, Crowd.yaw_of(h - at), q[2], m, hp, q[3])
		if u != null:
			war.army.order(u, Army.HUNT, Vector2.INF, null, "mind")
			battle.fx.dust(battle.gpos(at, 0.0), 6.0, 20, 2.0)
	battle.hud.note("초군이 뒤를 쫓는다", false)
	battle._rebuild_flags()


## 부대는 유방을 따라 달아나고, 빠져나갈 곳에 이르면 먼저 나간다. 장수가 막 내린 명령은 지킨다(뒤를 맡은 부대)
func _lead(delta: float, h: Vector2) -> void:
	_cmd -= delta
	if _cmd > 0.0:
		return
	_cmd = 0.7
	var army = war.army
	for u in army.alive_units(0):
		if u.pos.distance_to(Field.EXIT) < LEAVE_R:
			var n: int = army.leave(u, Field.EXIT - u.pos + Vector2(-0.5, -1.0) * 20.0)
			out += n
			battle.hud.note("%s 빠져나갔다 — %d명" % [World.i_ga(u.name), n], true)
			continue
		if u.by == "player" and u.order != Army.FOLLOW and u.idle_t < 14.0:
			continue
		if u.order != Army.FOLLOW:
			army.order(u, Army.FOLLOW, Vector2.INF, null, "story")


func _kids_tick(h: Vector2) -> void:
	if kids or h.distance_to(Field.CART) > 3.4:
		return
	kids = true
	battle.field.extra.take_kids()
	battle.hud.banner("두 아이를 태웠다", "하후영이 끌어안고 달린다 — 길에서 만난 유방의 아들과 딸이다", true, 3.0)
	Game.sfx("ui_ok", 0.0)
	for a in battle.allies:
		a.gauge = minf(100.0, a.gauge + 30.0)


## 길을 막는 두 사람: 정공, 그다음 항우
func _block_tick(delta: float, h: Vector2) -> void:
	var gone := _start.distance_to(Field.EXIT) - h.distance_to(Field.EXIT)
	if _knight == null and _king_t < 0.0:
		if run_t > 2.6 and (gone > 9.0 or run_t > 11.0):
			_knight_in(h)
		return
	if champ != null:
		_knight_t += delta
		# 오래 막히거나 비켜 지나갔으면 그대로 돌아간다(항우가 온다)
		if not plead and (_knight_t > 24.0 or h.distance_to(Field.EXIT) + 11.0 < champ.pos2().distance_to(Field.EXIT)):
			_knight_out()
		return
	if _king_t >= 0.0 and _king == null:
		_king_t -= delta
		if _king_t < 0.0:
			_king_t = 0.0
		if _king_t <= 0.0 and battle.officer == null and h.distance_to(Field.EXIT) > 17.0:
			_king_in(h)


func _knight_in(h: Vector2) -> void:
	var dir := (Field.EXIT - h).normalized()
	var at: Vector2 = h + dir * minf(19.0, h.distance_to(Field.EXIT) * 0.55)
	var m: float = 74.0 + [-6.0, 0.0, 6.0][lv()]
	_knight = war.army.join_unit(1, Army.INF, "정공의 부대", at + dir * 4.0, Crowd.yaw_of(-dir), 40, m, 1.4, 34.0)
	if _knight != null:
		war.army.order(_knight, Army.HOLD, at + dir * 3.0, null, "story")
	else:
		_knight = false
	battle.spawn_champion("정공", "초의 장수 — 짧은 칼로 맞붙어 온다", "guard", at, float(BOOK.knight_hp[lv()]), at)
	champ = battle.officer
	champ.stay = 1.0
	champ.leash = 40.0


## 정공이 크게 다치면 유방이 말을 건다: "두 어진 사내가 어찌 서로를 괴롭히는가"
func officer_hurt(o) -> void:
	if o != champ or plead or o.hp > o.max_hp * 0.42:
		return
	plead = true
	war.stats["plea"] = 1
	Game.slowmo(0.25, 1.4)
	battle.say(battle.hero_id, "k_plea", 7, 0.1)
	battle.hud.banner("정공이 군사를 돌린다", "유방의 말에 부끄러워 칼을 거두었다", true, 3.4)
	Game.sfx("gong", -4.0, 1.1)
	_knight_out()


func _knight_out() -> void:
	var far := Vector2(24.0, -66.0)
	if champ != null and not champ.dead:
		champ.withdraw(far)
	champ = null
	if _knight is Object and not _knight.broken:
		war.army.leave(_knight, far - _knight.pos)
	_king_t = 4.5 if plead else 1.5


func _king_in(h: Vector2) -> void:
	var back := (h - Field.EXIT).normalized()
	var at := h + back * 25.0 + Vector2(6.0, 0.0)
	at = Vector2(clampf(at.x, -56.0, 56.0), clampf(at.y, -80.0, 11.0))
	var look: Dictionary = Heroes.look("xiangyu")
	look["cloth"] = Color("#27564d")
	battle.spawn_champion("항우", "서초패왕", "fierce", at, float(BOOK.king_hp[lv()]), Vector2.INF,
		{"look": look, "weapon": "ji", "size": 1.32, "run": float(BOOK.king_run[lv()]), "might": float(BOOK.king_might[lv()]), "unbeaten": true, "killer": "항우",
		"face": true, "tip": "맞설 수 없다 — 달아나라"})
	_king = battle.officer
	var m: float = 90.0
	var u = war.army.join_unit(1, Army.CAV, "항우의 기병", at + back * 8.0 + Vector2(9.0, 0.0), Crowd.yaw_of(-back), 30, m, 1.8, 46.0)
	if u != null:
		war.army.order(u, Army.HUNT, Vector2.INF, null, "mind")
	battle._rebuild_flags()
	battle.get_tree().create_timer(3.4, false).timeout.connect(func() -> void:
		if is_inside_tree() and stage == RUN:
			battle.hud.note("뒤에 부대를 남겨 「지켜라」 하면 항우를 붙든다", true))


# ---------- 끝 ----------
func saved() -> int:
	if stage != RUN or battle.phase != "victory":
		return 0
	var near := 0
	for u in war.army.alive_units(0):
		if u.pos.distance_to(Field.EXIT) < NEAR_R:
			near += u.men
	return out + near - war.crowd.alive_count(0)


## 이 싸움은 많이 베는 싸움이 아니라 많이 살리는 싸움이다
func score(_base: float) -> float:
	var h = battle.hero
	var alive := with_us()
	return 60.0 + alive * 2.0 + (40.0 if kids else 0.0) + (30.0 if plead else 0.0) + h.kills * 0.2 + h.parries * 5.0 - h.damage_taken * 0.12


func on_win() -> Array:
	return ["팽성을 벗어났다", "바람이 길을 열었다 — 살아남은 자가 천하를 다툰다"]


func on_lose() -> Array:
	return ["에워싸여 쓰러졌다", "바람은 끝내 불지 않았다"] if stage == RING else ["따라잡혔다", "항우의 극이 닿았다"]


func grade_at() -> Array:
	return [360, 270]


func score_how() -> String:
	return "함께 빠져나간 군사 · 태워 간 아이들 · 말로 돌려세운 추격 · 받아치기 · 덜 맞기"


func result_head(win: bool) -> String:
	if not win:
		return "수수 가에서 쓰러졌다"
	return "%d명을 데리고 팽성을 벗어났다%s" % [with_us(), " · 두 아이도 함께" if kids or battle == null else ""]


## 데리고 나온 군사(battle이 없으면 결과 화면 사진용)
func with_us() -> int:
	return 132 if battle == null else maxi(0, battle.crowd.alive_count(0) + saved())


## 천하 지도의 「동벌초」에서 들어왔을 때: 화면에서 데리고 나온 사람의 몫만큼 군사가 살아 돌아온다.
## 백 명쯤이면 절반, 두 아이를 태웠으면 조금 더(흩어진 군사들이 그 수레를 보고 모인다).
func brought(win: bool) -> float:
	if battle == null:
		return 0.5
	var part := float(with_us()) / maxf(1.0, float(battle.han_total))
	return clampf(part * 1.12 + (0.05 if kids else 0.0), 0.2, 0.8) if win else 0.2


func result_end(win: bool) -> String:
	if not win:
		return ""
	var s := "큰 바람이 서북에서 일어 나무를 꺾고 집을 날렸다. 한낮이 캄캄해지고 초군이 크게 어지러워 흩어지니, 한왕은 수십 기와 함께 달아날 수 있었다. — 『사기』 「항우본기」"
	if plead:
		s += "\n뒷날 정공이 찾아오자 유방은 그를 베었다. “뒷날 남의 신하 된 자가 정공을 본받지 못하게 하려는 것이다.” — 「계포난포열전」"
	return s


func carry_to() -> Vector2:
	if stage != RUN:
		return Vector2.INF
	var h: Vector2 = battle.hero.pos2()
	return h + (Field.EXIT - h).normalized() * minf(11.0, h.distance_to(Field.EXIT) - 7.5)


func carry_say() -> String:
	return "하후영이 수레에 싣고 달린다" if stage == RUN else super()


func start_key() -> String:
	return ""


func objective() -> String:
	return "바람이 불 때까지 버텨라" if stage != RUN else "서북쪽으로 달아나라"


func mute_foe() -> bool:
	return stage != RING


func tide_say() -> String:
	return "초의 본대가 뒤를 쫓는다 — 맞서지 말고 내달려라" if stage == RUN else ""


func tip() -> String:
	return "서북쪽 하늘이 누렇습니다. 곧 큰 바람이 붑니다. 둥글게 뭉쳐, 그때까지만 버티십시오."


func next_tip(win: bool) -> String:
	if win:
		return "부서진 수레 곁에 두 아이가 있었다 — 달아나는 길 왼쪽" if not kids else ""
	if stage == RING:
		return "에워싸인 동안은 둥글게 뭉쳐 「지켜라」(%s)로 버틴다. 유방은 밀리는 부대 곁으로" % Game.button_name("cmd_hold")
	return "항우와 맞서지 마라 — 뒤에 부대 하나를 남겨 「지켜라」(%s) 하면 그를 붙든다" % Game.button_name("cmd_hold")


func cause_text(g: String, n: int, win: bool) -> String:
	match g:
		"wind":
			return "큰 바람이 적 %d명을 쓰러뜨렸다" % n if win else ""
		"king":
			return "항우의 극에 %d명을 잃었다" % n
	return ""


func locked() -> bool:
	return true


func alone_ok() -> bool:
	return stage != RING


func fence(p: Vector2, prev: Vector2) -> Vector2:
	if stage == RUN:
		return p
	var v := p - Field.C
	if v.length() < 45.0 or (prev - Field.C).length() > 47.0:
		return p
	if _fence_cd <= 0.0 and prev.distance_to(battle.hero.pos2()) < 0.2:
		_fence_cd = 9.0
		battle.hud.note("초군이 세 겹이다 — 아직은 뚫을 수 없다", false)
	return Field.C + v.normalized() * 45.0


# ---------- 화면 ----------
func left() -> Dictionary:
	if stage != RUN:
		return {"title": "서북 하늘", "k": wind_k, "col": Color("#b07a2c"), "say": ["바람 한 점 없다", "구름이 인다", "하늘이 누렇다", "큰 바람이 온다"][mini(3, int(wind_k * 3.4))],
			"say_col": Color("#8a5a1c") if wind_k > 0.5 else Game.INK2}
	var d: float = battle.hero.pos2().distance_to(Field.EXIT)
	return {"title": "달아날 길", "k": clampf(1.0 - d / maxf(1.0, _start.distance_to(Field.EXIT)), 0.0, 1.0), "col": Color("#b07a2c"), "say": "서북쪽으로 %dm" % int(maxf(0.0, d - OUT_R)), "say_col": Color("#8a5a1c")}


func right() -> Dictionary:
	if stage != RUN:
		return {"title": "에워싼 초군", "value": "세 겹", "say": "바람까지 %d초" % ceili(maxf(0.0, float(BOOK.wind[lv()]) - t)), "value_col": Game.CHU.darkened(0.2)}
	var q := {"title": "살린 군사", "value": "%d명" % out, "say": "부대를 데리고 나가라"}
	if _king != null and is_instance_valid(_king) and not _king.dead:
		q.say = "항우가 %dm 뒤에" % int(_king.pos2().distance_to(battle.hero.pos2()))
	return q


func marks() -> Array:
	if stage != RUN:
		return []
	var m := [{"at": Field.EXIT, "glyph": "生", "k": clampf(_leave / LEAVE_SEC, 0.0, 1.0), "text": "살길", "col": Color("#b07a2c")}]
	if not kids:
		m.append({"at": Field.CART, "glyph": "子", "k": 0.0, "text": "두 아이", "col": Color("#2f6f62")})
	return m


func rings() -> Array:
	if stage == RUN:
		return [{"at": Field.EXIT, "r": LEAVE_R, "col": Color("#b07a2c"), "text": "살길 — 여기까지 데려온 부대는 빠져나간다"}]
	return [{"at": Field.C, "r": 45.0, "col": Color("#2f6f62"), "text": "초군이 세 겹으로 에워쌌다 — 바람이 불 때까지 버텨라"}]


func bot_goal() -> Dictionary:
	match stage:
		GALE:
			return {"at": Field.C, "units": 0, "foe": null, "still": true}
		RUN:
			return {"at": Field.CART if not kids and run_t < 16.0 else Field.EXIT, "units": 0, "foe": null, "go": true}
	return {}


func bot_note() -> String:
	if stage != RUN:
		return "바람 %d%%" % int(wind_k * 100.0)
	var men: Array = war.army.alive_units(0).map(func(u): return "%s %d@%dm%s" % [["보", "노", "기"][u.kind], u.men, int(u.pos.distance_to(Field.EXIT)), "!" if u.engaged > 0.2 else ""])
	return "달아남 %d초 · 남은 길 %dm · 살린 %d명%s%s%s · %s" % [int(run_t), int(battle.hero.pos2().distance_to(Field.EXIT)), out, " · 아이" if kids else "", " · 정공 돌아감" if plead else "", " · 항우" if _king != null else "", " / ".join(men)]
