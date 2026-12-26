extends "res://src/battle/story.gd"
## 해하 결전 「두 날개」 — 천하 지도 「형양」의 마지막 싸움이자 한신의 셋째 열전(기원전 202년 12월 — 한 5년. 양력으로는 기원전 203년 말~202년 초).
## 『사기』 「고조본기」: "淮陰侯將三十萬自當之，孔將軍居左，費將軍居右，皇帝在後 … 淮陰先合，不利，卻。孔將軍、費將軍縱，楚兵不利，淮陰侯復乘之，大敗垓下"
##   CLASH  먼저 맞붙는다. 항우는 벨 수 없다 — 붙들어 두는 것이 영웅의 몫이다
##   DRAW   못 이기는 척 가운데를 두 번 물린다. 초군이 자루 속으로 쫓아 들어온다
##   SHUT   두 날개와 제후의 군사를 놓는다(볼거리)
##   CRUSH  갇힌 초군을 깨뜨린다. 항우는 가장 먼 자리에 길을 뚫으려 한다
##   OVER   항우가 영채로 물러나고, 해가 지면 사방에서 초의 노래가 들려온다(우희의 「해하의 밤」으로 이어진다)
## 천하 지도에서 오면 이끄는 사람(한신·유방), 온 제후(guests), 초군에 남은 기운(vigor)이 그때마다 다르다.

const Field = preload("res://src/battle/hanxia_field.gd")
const Heroes = preload("res://src/hero/heroes.gd")

enum { CLASH, DRAW, SHUT, CRUSH, OVER }
## [쉬움, 보통, 어려움]. vigor = 우리 힘의 곱, hurt = 가운데가 이만큼 쓰러지면 물러날 때, gap = 항우가 길 하나를 뚫는 데 걸리는 초, hp·run·might = 항우
const BOOK := {
	"vigor": [1.46, 1.28, 1.12], "hurt": [10, 14, 18], "gap": [18.0, 14.0, 11.0],
	"hp": [190.0, 230.0, 270.0], "run": [4.9, 5.3, 5.6], "might": [1.15, 1.3, 1.45],
}
const LINES := [-22.0, -8.0, 4.0]       # 가운데가 서는 줄: 처음 · 한 번 물러난 뒤 · 두 번 물러난 뒤
const BAG := Rect2(-41.0, -36.0, 82.0, 58.0)
const ENOUGH := 90                      # 자루에 이만큼은 들어야 날개를 놓는다
const STEP_SEC := 8.0                   # 한 번 물러난 뒤 다시 물러나기까지
const SHUT_SEC := 7.2                   # 날개가 덮는 볼거리(진짜 시간)
const HIT_AT := 4.7                     # 그 가운데 부딪치는 때
const REST := 8.0                       # 항우가 길을 뚫거나 쫓겨난 뒤 다시 나서기까지
const GRIP := [22.0, 10.0]              # 갇힌 초군이 항우를 믿고 버티는 초: 처음 · 그 뒤 한 부대씩 마음이 꺾이기까지
const FAITH := 28.0                     # 그동안 사기가 이 아래로는 내려가지 않는다
const RALLY := [1.9, 2.2, 2.5]          # 항우를 둘러 뭉친 초군의 버팀. 길을 막을 때마다 줄어든다
const MOST := 3                         # 길이 이만큼 뚫리면 항우를 놓친다
const GAPS := [["왼쪽", Vector2(-37.0, -14.0), Vector2(-1.0, -0.1)], ["오른쪽", Vector2(37.0, -14.0), Vector2(1.0, -0.1)], ["뒤쪽", Vector2(0.0, -39.0), Vector2(0.0, -1.0)]]
## 제후의 군사는 저마다의 빛으로 온다
const LORD := {"hanxin": Color("#3d5f8a"), "pengyue": Color("#a07a30"), "yingbu": Color("#6b3a5a")}
const LORD_NAME := {"hanxin": "제왕 한신", "pengyue": "팽월", "yingbu": "영포"}

var stage := CLASH
var step := 0                           # 몇 번 물러났나
var bag := 0                            # 지금 자루에 든 초군
var out := 0                            # 자루 밖에 있는 초군
var caught := 0                         # 날개를 놓은 때 자루에 든 초군
var missed := 0                         # 그때 밖에 있다 달아난 초군
var fled := 0                           # 항우가 뚫은 길로 빠져나간 초군
var breaches := 0
var foiled := 0                         # 길을 뚫으려는 항우를 막아 낸 횟수
var gauge := 0.0                        # 길이 뚫린 정도(0~1)
var _gap := -1
var _rest := 0.0
var _centre := []
var _wings := []                        # [{u, at, face}]
var _seat := {}                         # 부대 번호 → 가운데 줄에서의 자리
var _front := []
var _main := []
var _bows := []
var _horse := []
var _men0 := 0
var _open := false
var _draw_t := 0.0
var _push_cd := 0.0
var _bag_cd := 0.0
var _sun_cd := 0.0
var _began := false
var _set_up := false
var _said := {}
var _prey = null
var _prey_cd := 0.0
var _stag := false
var _hit := false
var _over_t := -1.0
var _ended := false
var _side := Vector2.ZERO                # 항우를 비추는 쪽
var _night := 0                         # 0 낮 · 1 먹이 덮는 중 · 2 밤
var _songs := []
var _sing_t := 0.0
var _slot_t := 0.0
var _grip := 0.0


func layout() -> String:
	return "hanxia"


func hill() -> Vector2:
	return Vector2.INF


func grand_plan() -> String:
	return "wings"


func guests() -> Array:
	return Array(battle.cfg.get("guests", [])) if battle != null else []


func _hero_is_hanxin() -> bool:
	return battle == null or battle.hero_id == "hanxin"


# ---------- 앞 이야기 ----------
func cards() -> Array:
	var foe := int(battle.cfg.get("them_troops", 100000)) if battle != null else 100000
	var us := int(battle.cfg.get("us_troops", 300000)) if battle != null else 300000
	var who: Array = guests().map(func(g): return LORD_NAME.get(g, ""))
	var mid := "한신이 가운데에 선다" if _hero_is_hanxin() else "유방이 가운데에 선다"
	var rear := "왼쪽 날개는 공장군, 오른쪽 날개는 비장군. 한왕은 그 뒤에 있다" if _hero_is_hanxin() else "왼쪽 날개는 공장군, 오른쪽 날개는 비장군. 두 날개는 때를 기다린다"
	if not who.is_empty():
		rear += " — %s도 왔다" % " · ".join(who)
	return [["해하 — " + when("기원전 202년 12월"), "항우의 군사 %s명이 벼랑 아래에 섰다. 한과 제후의 군사 %s명이 마주 섰다" % [Rules.fmt(foe), Rules.fmt(us)], 4.4],
		[mid, rear, 4.4],
		["먼저 맞붙고, 못 이기는 척 물러난다", "쫓아 들어온 초군을 두 날개가 덮는다", 5.0]]


func shot(n: int, u: float) -> Array:
	match n:
		0:
			# 벼랑 위 초의 영채 너머로 본 싸움터: 멀리 붉은 깃발의 바다
			return [Vector3(15.0 - u * 7.0, 17.5 - u * 1.5, -119.0 + u * 5.0), Vector3(-4.0 + u * 3.0, 1.0, -34.0)]
		1:
			# 왼쪽 날개의 줄을 따라 훑는다
			return [Vector3(-74.0 + u * 13.0, 4.6 + u * 1.2, 24.0 - u * 9.0), Vector3(-54.0 + u * 22.0, 1.6, -12.0 - u * 6.0)]
	var h: Vector2 = battle.hero.pos2()
	if u < 0.45:
		return [Vector3(h.x + 6.0 - u * 3.0, 5.2, h.y + 13.0 - u * 2.0), Vector3(h.x - 2.0, 2.0, h.y - 30.0)]
	return [Vector3(h.x + 0.95 - u * 0.4, 1.74, h.y - 1.95 + u * 0.1), Vector3(h.x - 0.2, 1.62, h.y)]


## 영웅과 동료는 가운데 줄 바로 뒤에서 시작한다(전투가 만든 처음 자리는 싸움터의 남쪽 끝이다)
func on_phase(p: String) -> void:
	if _set_up or not p in ["intro", "council", "hold"]:
		return
	_set_up = true
	var h = battle.hero
	var at := Vector2(0.0, LINES[0] - 9.0)          # 군대 맨 앞에 선다
	h.position = battle.gpos(at, 0.0)
	h.yaw = PI
	h.cam_yaw = PI
	for i in battle.allies.size():
		battle.allies[i].place(at + [Vector2(-2.6, 1.6), Vector2(2.8, 1.8), Vector2(5.4, 2.6)][mini(i, 2)], PI)


# ---------- 군대 ----------
func muster(w) -> void:
	super(w)
	var army = w.army
	army.vigor[0] = float(army.vigor[0]) * float(Game.arg_value("--us-vigor", str(BOOK.vigor[lv()])))
	army.tide_lo = -70.0
	army.tide_hi = 70.0
	w.waves = []
	var c = w.crowd
	_centre = army.units.filter(func(u): return u.team == 0)
	for u in _centre:
		for s in u.squads:
			c.sq_floor[s] = maxf(c.sq_floor[s], 24.0)       # 물러나도 흩어지지 않는다(거짓으로 물러나는 것이니)
	# 초의 본대 셋이 뒤에 서 있다
	var k: float = [0.88, 1.0, 1.1][lv()]
	var m: float = 80.0 + [-6.0, 0.0, 6.0][lv()]
	for i in 3:
		var u = army.add_unit(1, Army.INF, ["초의 본대", "왼쪽 본대", "오른쪽 본대"][i], Vector2(0, -78), 0.0, 60, m, 1.55 * k, 36.0)
		w.foe0 += u.men0
	# 지친 초군(천하 지도의 지침)은 사기가 낮다
	var worn := (1.0 - clampf(float(battle.cfg.get("vigor", 1.0)), 0.4, 1.0)) * 26.0
	for u in army.units:
		if u.team == 1:
			for s in u.squads:
				c.sq_morale[s] = maxf(30.0, c.sq_morale[s] - worn)
	# 두 날개: 때가 올 때까지 움직이지 않고, 장수의 명령도 듣지 않는다
	var g := guests()
	_wing(w, Army.INF, "왼쪽 날개", Vector2(-50.0, 3.0), 40, "")
	_wing(w, Army.CAV, "왼쪽 기병", Vector2(-54.0, -11.0), 20, "")
	_wing(w, Army.INF, "오른쪽 날개", Vector2(50.0, 3.0), 40, "")
	_wing(w, Army.CAV, "오른쪽 기병", Vector2(54.0, -11.0), 20, "")
	for i in 2:
		var id: String = ["yingbu", "pengyue"][i]
		if id in g:
			var sx := -1.0 if i == 0 else 1.0
			_wing(w, Army.INF, "%s의 군사" % LORD_NAME[id], Vector2(sx * 56.0, 11.0), 40, id)
			_wing(w, Army.CAV, "%s의 기병" % LORD_NAME[id], Vector2(sx * 57.0, -22.0), 20, id)
	if "hanxin" in g:
		# 제왕 한신의 군사는 가운데를 두텁게 한다
		var u = army.add_unit(0, Army.INF, "제나라 군사", Vector2(0, LINES[0]), PI, 50, 74.0, 1.15, 30.0)
		w.han0 += u.men0
		for s in u.squads:
			c.sq_flag[s] = LORD.hanxin
			c.sq_floor[s] = 24.0
		_centre.append(u)
	army.weight[0] = float(w.han0)
	army.weight[1] = float(w.foe0)
	_men0 = _men(_centre)
	battle.field.extra.host(c, g, LORD)


func _wing(w, kind: int, name: String, at: Vector2, men: int, lord: String) -> void:
	var face := Crowd.yaw_of(Vector2(-signf(at.x), -0.35))
	var u = w.army.add_unit(0, kind, name, at, face, men, 78.0, 1.15, 28.0)
	w.han0 += u.men0
	u.tied = true
	u.hidden = true
	for s in u.squads:
		w.crowd.sq_floor[s] = 30.0
		if lord != "":
			w.crowd.sq_flag[s] = LORD[lord]
	_wings.append({"u": u, "at": at, "face": face})


static func _men(list: Array) -> int:
	return list.reduce(func(a, u): return a + (0 if u.broken else u.men), 0)


func arrange(inf: Array, bow: Array, cav: Array, _z: float) -> void:
	_main = inf.filter(func(u): return "본대" in u.name)
	_front = inf.filter(func(u): return not "본대" in u.name)
	_bows = bow
	_horse = cav
	for i in _front.size():
		var sx: float = [0.0, -19.0, 19.0, -36.0, 36.0][i % 5]
		war.army.place(_front[i], Vector2(sx, -52.0 - absf(sx) * 0.10), 0.0)
	for i in _main.size():
		war.army.place(_main[i], Vector2([0.0, -21.0, 21.0][i % 3], -77.0), 0.0)
	for i in bow.size():
		war.army.place(bow[i], Vector2((i - (bow.size() - 1) * 0.5) * 24.0 + 9.0, -63.0), 0.0)
	for i in cav.size():
		war.army.place(cav[i], Vector2(-45.0 if i % 2 == 0 else 45.0, -60.0), 0.0)


## 가운데는 고른 진형대로, 두 날개는 늘 제자리에
func arrange_ours(_ours: Array) -> void:
	var inf: Array = _centre.filter(func(u): return u.kind == Army.INF)
	inf.sort_custom(func(a, b): return war._rank_of(a) < war._rank_of(b))
	var bow: Array = _centre.filter(func(u): return u.kind == Army.BOW)
	var cav: Array = _centre.filter(func(u): return u.kind == Army.CAV)
	var sp: Dictionary = war._form_spots(war.form, inf.size(), bow.size(), cav.size())
	for i in inf.size():
		_sit(inf[i], Vector2(sp.inf[i].x, -sp.inf[i].y))
	for i in bow.size():
		_sit(bow[i], Vector2(sp.bow[i].x, minf(-sp.bow[i].y, 10.0)))
	for i in cav.size():
		_sit(cav[i], Vector2(clampf(sp.cav[i].x, -38.0, 38.0), -sp.cav[i].y))
	for q in _wings:
		war.army.place(q.u, q.at, q.face)


func _sit(u, off: Vector2) -> void:
	_seat[u.id] = off
	war.army.place(u, Vector2(off.x, LINES[0] + off.y), PI)


## 물러난 줄에서 그 부대가 설 자리. 물러날수록 조금씩 좁게, 가운데가 더 깊게
func _spot(u, k: int) -> Vector2:
	var off: Vector2 = _seat.get(u.id, Vector2.ZERO)
	return Vector2(off.x * [1.0, 0.95, 0.9][k], minf(LINES[k] + off.y * 0.85 - absf(off.x) * 0.10 * k, 12.0))


func mindless() -> bool:
	return true


func no_chase() -> bool:
	return true


func mute() -> bool:
	return stage == SHUT


func fleeing() -> bool:
	return stage in [DRAW, SHUT]


func locked() -> bool:
	return not _ended


func unstoppable() -> bool:
	return stage == CRUSH and _gap >= 0


# ---------- 싸우는 동안 ----------
func tick(delta: float) -> void:
	super(delta)
	if _ended:
		return
	if not _began:
		_begin()
	_count(delta)
	_sun_cd -= delta
	if _sun_cd <= 0.0:
		_sun_cd = 0.5
		battle.weather.hour(clampf(war.clock / 170.0, 0.0, 0.94))
	match stage:
		CLASH:
			_clash_tick(delta)
		DRAW:
			_draw_tick(delta)
		SHUT:
			_shut_tick(delta)
		CRUSH:
			_crush_tick(delta)
		OVER:
			_over_t -= delta
			if _over_t < 0.0:
				_ended = true
				war.army.over = true
				war.waves = []
				battle._set_phase("victory")
	if stage in [CLASH, DRAW] and _centre.all(func(u): return u.broken):
		_ended = true
		war.army.over = true
		battle._set_phase("defeat")


func _begin() -> void:
	_began = true
	war.grand.stage = war.grand.FILL
	_push(true)
	battle.hud.note("초의 앞줄이 온다 — 가운데에서 받아 내라", true)


## 자루에 든 초군을 센다(달아나는 병사는 빼고)
func _count(delta: float) -> void:
	_bag_cd -= delta
	if _bag_cd > 0.0:
		return
	_bag_cd = 0.25
	if stage in [SHUT, CRUSH] and Game.has_arg("--hx-log"):
		print("HX %.1f 단계%d 적 %s | 우리 %d 항우 %s 길%d %.2f 쉼%.1f" % [war.clock, stage, " ".join(PackedStringArray(war.army.units.filter(func(u): return u.team == 1).map(func(u): return "%s%d%s" % [u.name.left(4), u.men, "x" if u.broken else ("m%d" % int(u.morale))]))), war.crowd.alive_count(0), str(champ.pos2().round()) if _king_ok() else "-", _gap, gauge, _rest])
	var c = war.crowd
	bag = 0
	out = 0
	for i in c.count:
		if c.team[i] == 1 and c.alive(i) and c.state[i] != Crowd.S_ROUT:
			if BAG.has_point(c.pos[i]):
				bag += 1
			else:
				out += 1


func _lost() -> int:
	return maxi(0, _men0 - _men(_centre))


## 초의 부대는 늘 가운데만 노린다(양옆의 날개는 멀리 있는 깃발쯤으로 여긴다)
func _push(first := false) -> void:
	var mid: Array = _centre.filter(func(u): return not u.broken)
	if mid.is_empty():
		return
	var go: Array = _front + _horse
	if stage == DRAW:
		if step >= 2 or _draw_t > 3.0:
			go = go + _main.slice(0, 1 if step < 2 else 3)
	for u in go:
		if u.broken or u.frozen > 0.0:
			continue
		if not first and u.target != null and not u.target.broken and u.order == Army.ATTACK:
			continue
		var best = null
		var bd := 1e9
		for v in mid:
			var d: float = v.pos.distance_to(u.pos)
			# 기병은 쇠뇌를, 보병은 앞의 보병을 먼저 노린다. 한 부대에 몰리지 않게 비켜 맡는다
			if u.kind == Army.CAV:
				d += [22.0, 0.0, 12.0][v.kind]
			elif v.kind == Army.CAV:
				d += 26.0
			for w in go:
				if w != u and w.target == v and w.order == Army.ATTACK:
					d += 9.0
			if d < bd:
				bd = d
				best = v
		war.army.order(u, Army.ATTACK, Vector2.INF, best, "story")
	for u in _bows:
		if u.broken:
			continue
		var near = war.army.nearest_foe(u, [1.0, 1.0, 1.3])
		if near == null or near.tied:
			near = mid[0]
		if u.target != near or u.order != Army.ATTACK:
			war.army.order(u, Army.ATTACK, Vector2.INF, near, "story")


func _clash_tick(delta: float) -> void:
	_push_cd -= delta
	if _push_cd <= 0.0:
		_push_cd = 0.8
		_push()
	if war.clock > 4.0 and champ == null and battle.officer == null and battle.hero.state != "dead":
		_king_in()
	_hunt_tick(delta)
	if not _open and champ != null and (war.clock > 15.0 and _lost() >= int(BOOK.hurt[lv()]) or war.clock > 23.0):
		_open = true
		battle.hud.note("항우의 기세가 세다 — 이제 못 이기는 척 물러날 때다", false)


func _king_in() -> void:
	var h: Vector2 = battle.hero.pos2()
	var look: Dictionary = Heroes.look("xiangyu")
	look["cloth"] = Color("#27564d")
	var at := Vector2(clampf(h.x + 5.0, -30.0, 30.0), minf(h.y - 17.0, -38.0))
	battle.spawn_champion("항우", "서초패왕 — 벨 수 없다", "fierce", at, float(BOOK.hp[lv()]), at,
		{"look": look, "weapon": "ji", "size": 1.32, "run": float(BOOK.run[lv()]), "might": float(BOOK.might[lv()]), "unbeaten": true, "killer": "항우", "bar_text": "벨 수 없다 — 몸으로 붙들어라",
		"face": true, "tip": "붙들어 두고, 부대를 물려 꾀어 들여라"})
	champ = battle.officer
	_prey_cd = 0.0


func _king_ok() -> bool:
	return champ != null and is_instance_valid(champ) and not champ.dead


## 영웅이 곁에 없으면 항우는 우리 부대 하나를 골라 짓밟는다. 영웅이 다가서면 영웅과 싸운다
func _hunt_tick(delta: float) -> void:
	if not _king_ok():
		return
	_prey_cd -= delta
	if _prey == null or _prey.broken or _prey_cd <= 0.0:
		_prey_cd = 8.0
		_prey = null
		var bd := 1e9
		for u in _centre:
			if not u.broken and u.kind != Army.CAV and u.pos.distance_to(champ.pos2()) < bd:
				bd = u.pos.distance_to(champ.pos2())
				_prey = u
	if _prey == null:
		champ.home = Vector2.INF
		return
	champ.home = _prey.pos
	champ.leash = 14.0
	_swing_at_men(2.6)


## 병사들 사이에서 극을 휘두른다(영웅이 멀 때)
func _swing_at_men(rest: float) -> void:
	if champ.state != "approach" or champ.cd > 0.0 or battle.hero.pos2().distance_to(champ.home) <= champ.leash:
		return
	var n: int = war.crowd.query(champ.pos2(), 3.4, 0).size()
	if n >= 2:
		champ._begin("sweep" if n >= 6 and randf() < 0.5 else "combo")
		champ.cd = rest


# ---------- 물러난다 ----------
func grand_use() -> bool:
	match stage:
		CLASH:
			if _open:
				_draw()
			else:
				battle.hud.pop("아직이다 — 조금 더 맞붙어라", false)
		DRAW:
			if step < 2:
				if _draw_t >= STEP_SEC:
					_draw()
				else:
					battle.hud.pop("아직이다 — 초군이 따라붙기를 기다려라", false)
			elif bag >= _need() and _draw_t > 3.0:
				_shut()
			else:
				battle.hud.pop("아직이다 — 자루에 든 초군이 적다", false)
	return true


func grand_label() -> String:
	match stage:
		CLASH:
			return "물러난다" if _open else "때를 기다린다"
		DRAW:
			return "한 번 더 물러난다" if step < 2 else "두 날개를 놓는다"
	return "두 날개를 놓았다"


## 살아 있는 초군이 적으면 그만큼만 들어와도 된다
func _need() -> int:
	return mini(ENOUGH, int((bag + out) * 0.62))


func grand_call():
	match stage:
		CLASH:
			if _open:
				return {"title": "물러나라", "say": "못 이기는 척 가운데를 물린다 — 항우를 자루 속으로 꾀어 들인다"}
		DRAW:
			if step < 2:
				if _draw_t < STEP_SEC:
					return {"wait": true, "title": "", "say": "초군이 쫓아 들어온다 — 부대와 함께 물러나라"}
				return {"title": "한 번 더 물러나라", "say": "초의 본대까지 따라 나오게 한다"}
			var say := "자루에 든 초군 %d명 · 밖에 %d명" % [bag, out]
			if bag < _need() or _draw_t <= 3.0:
				return {"wait": true, "title": "", "say": say}
			if out > 40:
				say += " — 아직 들어오는 중이다"
			elif _lost() > _men0 * 0.45:
				say += " — 가운데가 버티기 어렵다"
			return {"title": "두 날개를 놓아라", "say": say, "col": Game.HAN if out <= 40 else Color("#8a5a10")}
	return {}


func _draw() -> void:
	stage = DRAW
	step += 1
	_open = false
	_draw_t = 0.0
	_push_cd = 1.3 + (4.0 if battle.cfg.get("fanzeng", false) and step == 1 else 0.0)
	war.stats["lured"] = 1
	war.army.haste[1] = 1.22
	war.army.ward[0] = 1.45                 # 줄을 맞춰 물러난다: 등을 보여도 쉽게 쓰러지지 않는다
	for u in _centre:
		if not u.broken:
			war.army.order(u, Army.BACK, _spot(u, step), null, "story")
			u.idle_t = 0.0
	battle.hud.banners.clear()
	if step == 1:
		battle.say(battle.hero_id, "s_feint", 5)
		battle.hud.banner("거짓 후퇴", "부대와 함께 물러나라 — 뒤에 남으면 홀로 에워싸인다", true, 2.4)
		if battle.cfg.get("fanzeng", false):
			battle.hud.note("초군이 머뭇거린다 — 범증이 뒤에서 무어라 외친다", false)
	else:
		battle.say(battle.hero_id, "s_draw2", 5)
		battle.hud.banner("한 번 더", "초의 본대가 모두 따라 나온다", true, 2.0)
		Game.sfx("roar", 0.0, 0.85)
	Game.sfx("drum", 0.0, 1.3)
	Game.learned("plot")
	battle.objective = objective()
	_prey_cd = 0.0


func _draw_tick(delta: float) -> void:
	_draw_t += delta
	_push_cd -= delta
	if _push_cd <= 0.0:
		_push_cd = 0.8
		_push()
	_hunt_tick(delta)
	if step == 1 and _draw_t > 2.4 and not _said.has("chase"):
		_said["chase"] = true
		battle.foe_say("m_assault")
		Game.sfx("roar", -2.0, 0.9)
	# 물러나 닿은 부대는 돌아서서 버틴다
	if _draw_t > 6.0 and war.army.ward[0] > 1.2:
		war.army.ward[0] = 1.2
	if step == 2 and bag >= _need() and _draw_t > 3.0 and not _said.has("full"):
		_said["full"] = true
		battle.hud.note("자루가 찼다 — 두 날개를 놓을 때를 골라라", true)
		Game.sfx("gong", -6.0, 1.2)


# ---------- 두 날개를 놓는다 ----------
func _shut() -> void:
	stage = SHUT
	_hit = false
	caught = bag
	missed = out
	war.grand.stage = war.grand.DONE
	war.stats["grand"] = 1
	var h = battle.hero
	h.inv_t = 12.0
	h.control = false
	battle.hud.banners.clear()
	battle.hud.banner("두 날개를 놓아라", "", true, 1.7)
	battle.say(battle.hero_id, "s_wings", 6)
	Game.sfx("horn", 0.0)
	Game.sfx("drum", 0.0, 0.8)
	battle.field.extra.release()
	battle._cine_snap = true
	cine(0.5, 1.2)
	war.army.haste[0] = 1.5
	war.army.ward[0] = 1.6
	war.army.ward[1] = 3.2                  # 볼거리가 흐르는 동안 싸움이 저 혼자 끝나 버리지 않게
	for q in _wings:
		var u = q.u
		u.tied = false
		if u.broken:
			continue
		u.pow = 1.25
		u.pow_t = 12.0
		var best = _wing_prey(u)
		if u.kind == Army.CAV:
			war.army.order(u, Army.CHARGE, Vector2.INF, null, "story")
		elif best != null:
			war.army.order(u, Army.ATTACK, Vector2.INF, best, "story")


## 날개마다 제 앞의 초군을 맡는다(한 부대에 몰리지 않게)
func _wing_prey(u):
	var best = null
	var bd := 1e9
	for v in war.army.alive_units(1):
		var d: float = v.pos.distance_to(u.pos)
		for q in _wings:
			if q.u != u and q.u.target == v:
				d += 12.0
		if d < bd:
			bd = d
			best = v
	return best


func _shut_tick(delta: float) -> void:
	var rdt := delta / maxf(Engine.time_scale, 0.0001)
	var was := _cine_t
	battle.field.extra.close_step(rdt)
	var end := cine_step(delta, SHUT_SEC)
	var s := _cine_t if not end else SHUT_SEC
	if was < 1.9 and s >= 1.9 or was < 5.4 and s >= 5.4:
		battle._cine_snap = true
	if was < 0.8 and s >= 0.8:
		Game.sfx("roar", 0.0, 1.05)
		_guest_say()
	if was < 2.6 and s >= 2.6:
		Game.sfx("horse", -2.0)
	# 첫 장면: 왼쪽 날개의 등 뒤, 낮은 자리에서 함께 내달린다 → 하늘에서 자루가 닫히는 것 → 돌아보는 항우
	if s < 1.9:
		var u := s / 1.9
		battle.cine_pos = Vector3(-72.0 + u * 13.0, 3.0 + u * 0.8, 15.0 - u * 5.0)
		battle.cine_look = Vector3(-34.0 + u * 8.0, 1.4, -10.0)
	elif s < 5.4:
		var u := (s - 1.9) / 3.5
		battle.cine_pos = Vector3(0.0, 58.0 - u * 6.0, 46.0 - u * 5.0)
		battle.cine_look = Vector3(0.0, 0.0, -19.0)
	elif _king_ok():
		var k: Vector2 = champ.pos2()
		var u := (s - 5.4) / 1.8
		if was < 5.4 or _side == Vector2.ZERO:
			# 얼굴이 보이는 쪽에서, 깃대와 병사가 가리지 않는 자리를 고른다. 그가 그쪽으로 돌아본다
			_side = battle.clear_side(k, 4.6, Vector2(sin(champ.yaw), cos(champ.yaw)))
		champ.yaw = atan2(_side.x, _side.y) + lerpf(0.9, 0.25, minf(1.0, u * 2.2))          # 돌아본다
		var c := k + _side * (4.5 - u * 0.7)
		battle.part(k + _side * 0.7, c + _side * 0.8, 1.5)              # 렌즈 앞에 선 군사는 비켜선다
		battle.cine_pos = Vector3(c.x, 1.55, c.y)
		battle.cine_look = Vector3(k.x, 1.75, k.y) + Vector3(_side.y, 0.0, -_side.x) * 0.25
	if not _hit and s >= HIT_AT:
		_hit = true
		_impact()
	if was < 5.5 and s >= 5.5:
		battle.foe_say("x_hanxia_shut")
	if end:
		_after_shut()


## 온 제후 가운데 한 사람이 제 이름을 외친다
func _guest_say() -> void:
	for id in guests():
		if id != battle.hero_id:
			battle.say(id, "x_hanxia", 5)
			return


## 날개가 초군의 옆에 부딪친다
func _impact() -> void:
	var total := maxf(1.0, float(caught + missed))
	var k := clampf(caught / total, 0.0, 1.0)
	Game.sfx("hit_heavy", 0.0, 0.6)
	Game.sfx("gong", -2.0, 0.8)
	Game.add_shake(0.9)
	missed = 0
	for u in war.army.alive_units(1):
		var inside := 0
		var men: int = 0
		for s in u.squads:
			for i in war.army._men_of(s):
				men += 1
				if BAG.grow(4.0).has_point(war.crowd.pos[i]):
					inside += 1
		if men > 0 and float(inside) / men < 0.25:
			# 자루에 들지 않은 부대는 벼랑 쪽으로 달아난다
			missed += war.army.leave(u, Vector2(u.pos.x * 0.01, -1.0))
			continue
		war.army.shock(u, 16.0 * k, 140.0, "두 날개")
		for s in u.squads:
			war.crowd.sq_floor[s] = FAITH
			war.crowd.sq_round[s] = 1            # 항우를 둘러 둥글게 뭉친다: 옆이 없다
		u.frozen = 1.6
		_stand(u)
	war.army.vigor[1] = float(war.army.vigor[1]) * lerpf(1.0, 0.74, k)
	war.army.add_tide(24.0 * k)
	war.army.haste[1] = 1.0
	for u in war.army.alive_units(0):
		war.army.cheer(u, 12.0)
		if u in _centre:
			u.pow = 1.2
			u.pow_t = 14.0
			war.army.order(u, Army.CHARGE if u.kind != Army.BOW else Army.ATTACK, Vector2.INF, war.army.nearest_foe(u) if u.kind == Army.BOW else null, "story")
	for x in [-34.0, -28.0, 28.0, 34.0]:
		battle.fx.dust(battle.gpos(Vector2(x, -12.0 + randf_range(-8, 8)), 0.3), 5.0, 22, 1.8)


func _after_shut() -> void:
	stage = CRUSH
	battle.field.extra.shut_now()
	battle.hero.control = true
	battle.hero.inv_t = 1.2
	if battle.hero.state != "dead":
		battle.hero.hp = maxf(battle.hero.hp, battle.hero.max_hp * 0.55)      # 날개가 덮는 사이 숨을 고른다
	battle._cine_snap = true
	war.army.haste[0] = 1.0
	war.army.ward[0] = 1.12
	_rest = 3.0
	war.army.ward[1] = float(RALLY[lv()])
	_grip = GRIP[0]
	gauge = 0.0
	_gap = -1
	if _king_ok():
		champ.home = Vector2.INF
	_lid()
	battle.objective = objective()
	var tail := "" if missed <= 0 else " · %d명은 벼랑 위로 달아났다" % missed
	battle.hud.banner("에워쌌다", "초군 %d명이 자루에 갇혔다%s" % [caught, tail], true, 3.2)


## 날개의 기병은 한 번 들이친 뒤 자루의 입(북쪽)을 막고 선다. 보병은 옆에서 계속 죄어든다
func _lid() -> void:
	var n := [0, 0]
	for q in _wings:
		var u = q.u
		if u.broken:
			continue
		var side := 0 if q.at.x < 0.0 else 1
		var sx := -1.0 if side == 0 else 1.0
		if u.kind == Army.CAV:
			war.army.order(u, Army.HOLD, Vector2(sx * (24.0 - n[side] * 15.0), -41.0 - n[side] * 2.0), null, "story")
			u.face = 0.0
			n[side] += 1
		else:
			war.army.order(u, Army.CHARGE, Vector2.INF, null, "story")


# ---------- 갇힌 초군 ----------
func _crush_tick(delta: float) -> void:
	_ring()
	_grip -= delta
	if _grip <= 0.0:
		_grip = GRIP[1]
		_let_go(1)
	_gap_tick(delta)
	if war.army.alive_units(1).is_empty():
		_done()


## 갇힌 부대는 그 자리에서 창을 세우고 버틴다(쇠뇌는 쏘고, 기병은 내달린다)
func _stand(u) -> void:
	if u.kind == Army.INF:
		war.army.order(u, Army.HOLD, u.pos, null, "story")
	else:
		war.army.order(u, Army.CHARGE if u.kind == Army.CAV else Army.ATTACK, Vector2.INF, war.army.nearest_foe(u), "story")


## 항우가 길을 고르면 가까운 두 부대가 그 뒤를 따라 밀고 간다
func _follow_king(at: Vector2) -> void:
	var list: Array = war.army.alive_units(1).filter(func(u): return u.kind == Army.INF)
	list.sort_custom(func(a, b): return a.pos.distance_to(at) < b.pos.distance_to(at))
	for i in list.size():
		if i < 2:
			war.army.order(list[i], Army.MOVE, at * 0.86 + Vector2(0.0, (i - 0.5) * 9.0), null, "story")
		elif list[i].order != Army.HOLD:
			_stand(list[i])


## 가장 많이 줄어든 부대부터 마음이 꺾인다: 이제 여느 군사처럼 무너질 수 있다
func _let_go(n: int) -> void:
	war.army.ward[1] = maxf(1.0, float(war.army.ward[1]) - 0.2 * n)
	var c = war.crowd
	var list: Array = war.army.alive_units(1).filter(func(u): return u.squads.any(func(s): return c.sq_floor[s] > 0.0))
	list.sort_custom(func(a, b): return float(a.men) / a.men0 < float(b.men) / b.men0)
	for u in list.slice(0, n):
		for s in u.squads:
			c.sq_floor[s] = 0.0
			c.sq_round[s] = 0
		war.army.shock(u, 14.0, 60.0, "막힌 길")


## 달아나던 초군은 에워싼 줄에 닿으면 쓰러진다(항우가 뚫은 길로 빠져나가는 부대는 빼고)
func _ring() -> void:
	var c = war.crowd
	for u in war.army.units:
		if u.team != 1 or u.gone:
			continue
		for s in u.squads:
			for i in war.army._men_of(s):
				if c.state[i] == Crowd.S_ROUT:
					var p: Vector2 = c.pos[i]
					if absf(p.x) > 42.5 or p.y < -44.5:
						c.killer = "두 날개"
						c.damage(i, 99.0, -p.normalized(), 3.0, 2.0, false)


func _gap_tick(delta: float) -> void:
	if not _king_ok():
		return
	if _rest > 0.0:
		_rest -= delta
		champ.home = Vector2.INF
		champ.run = float(BOOK.run[lv()])
		return
	if war.army.alive_units(1).size() < 2:
		champ.home = Vector2.INF
		return
	if _gap < 0:
		# 영웅에게서 가장 먼 자리를 뚫는다
		var h: Vector2 = battle.hero.pos2()
		var bd := -1.0
		for i in GAPS.size():
			var d: float = h.distance_to(GAPS[i][1]) - champ.pos2().distance_to(GAPS[i][1]) * 0.7
			if d > bd:
				bd = d
				_gap = i
		gauge = 0.0
		_stag = false
		battle.hud.note("항우가 %s에 길을 뚫으려 한다 — 가서 막아라" % GAPS[_gap][0], false)
		Game.sfx("horn", -5.0, 0.7)
		_follow_king(GAPS[_gap][1])
		if not _said.has("break"):
			_said["break"] = true
			battle.foe_say("x_hanxia_break")
	var at: Vector2 = GAPS[_gap][1]
	champ.home = at
	champ.leash = 9.0
	var dk: float = champ.pos2().distance_to(at)
	champ.run = float(BOOK.run[lv()]) * (1.35 if dk > 7.0 else 1.0)
	var dh: float = battle.hero.pos2().distance_to(champ.pos2())
	if champ.state == "stagger":
		if not _stag and dk < 9.0:
			_stag = true
			gauge = maxf(0.0, gauge - 0.35)
	else:
		_stag = false
	if dk < 6.0 and champ.state != "stagger":
		if dh > 8.0 or battle.hero.state == "dead":
			gauge += delta / float(BOOK.gap[lv()])
			_hew(delta)
		else:
			gauge = maxf(0.0, gauge - delta * 0.06)
	if gauge >= 1.0:
		_breach()
	elif dh < 8.0 and dk < 9.0:
		_slot_t += delta
		# 한동안 붙들어 두거나 비틀거리게 하면 물러선다
		if _slot_t > 9.0 or (_stag and _slot_t > 2.5):
			foiled += 1
			_slot_t = 0.0
			_rest = REST
			_gap = -1
			gauge = 0.0
			_let_go(2)
			war.army.ward[1] = maxf(1.0, float(war.army.ward[1]) - 0.4)
			for u in war.army.alive_units(1):
				war.army.shock(u, 7.0, 20.0, "막힌 길")
			battle.hud.note("길을 막았다 — 갇힌 초군의 마음이 꺾인다", true)
			Game.sfx("drum", -2.0, 1.2)
	else:
		_slot_t = maxf(0.0, _slot_t - delta * 0.5)


## 항우가 에워싼 줄을 벤다: 그림으로만 선 군사가 쓰러진다
func _hew(delta: float) -> void:
	_sing_t -= delta
	if _sing_t > 0.0:
		return
	_sing_t = 1.35
	if champ.state == "approach":
		champ._begin("sweep")
		champ.cd = 0.5
	var g: Array = GAPS[_gap]
	var n: int = battle.field.extra.hew(battle.field.extra.nearest(champ.pos2()), 3.2, 3)
	if n > 0:
		Game.sfx("hit_heavy", -6.0, 0.8)
		battle.fx.dust(battle.gpos(champ.pos2() + g[2] * 4.0, 0.3), 2.6, 9, 1.2)


func _breach() -> void:
	var g: Array = GAPS[_gap]
	var best = null
	var bd := 1e9
	for u in war.army.alive_units(1):
		if u.pos.distance_to(g[1]) < bd:
			bd = u.pos.distance_to(g[1])
			best = u
	gauge = 0.0
	_gap = -1
	_rest = REST
	_slot_t = 0.0
	breaches += 1
	if best == null:
		return
	var n: int = war.army.leave(best, (Vector2(g[1]) + g[2] * 40.0 - best.pos).normalized())
	fled += n
	if breaches >= MOST:
		_ended = true
		war.army.over = true
		champ.withdraw(Vector2(g[1]) + g[2] * 30.0)
		battle._set_phase("defeat")
		return
	battle.hud.banner("길이 뚫렸다", "초군 %d명이 %s으로 빠져나간다 — %s" % [n, g[0], "한 번 더 뚫리면 항우를 놓친다" if breaches == MOST - 1 else "항우가 다시 틈을 노린다"], false, 2.8)
	battle.foe_say("o_follow")
	Game.sfx("roar", -2.0, 0.8)


func _done() -> void:
	stage = OVER
	_over_t = 2.6
	battle.objective = objective()
	if Game.has_arg("--autotest"):
		print("해하 끝: ", bot_note())
	if _king_ok():
		battle.foe_say("x_hanxia_back")
		champ.withdraw(Vector2(0.0, -93.0))
	battle.hud.banner("초군이 무너졌다", "항우가 남은 군사를 거두어 벼랑 위로 물러난다", true, 2.6)
	Game.sfx("roar", 0.0)


# ---------- 끝: 그날 밤 ----------
func on_win() -> Array:
	return ["해하에서 크게 깨뜨렸다", "초군 %d명이 자루에 갇혔고, %s" % [caught, "한 명도 빠져나가지 못했다" if fled <= 0 else "%d명이 빠져나갔다" % fled]]


func win_sec() -> float:
	return 13.4


func win_say_wait() -> float:
	return 1.4


func win_cam(sec: float) -> Array:
	if _night == 0 and sec > 3.3:
		_night = 1
		battle.hud.ink_wipe(1.4)
	if _night == 1 and sec > 3.95:
		_night = 2
		battle.weather.nightfall()
		battle.field.extra.night()
		battle._cine_snap = true
		battle.show_hud = false
		_start_songs()
		battle.hud.banners.clear()
		battle.hud.banner("그날 밤", "사방에서 초의 노래가 들려왔다", true, 6.0)
	if _night < 2:
		var k := Vector2(0.0, -60.0)
		if champ != null and is_instance_valid(champ):
			k = champ.pos2()
		var u := clampf(sec / 3.6, 0.0, 1.0)
		return [Vector3(k.x * 0.6 + 7.0 - u * 3.0, 5.6 + u * 2.0, maxf(k.y + 19.0, -70.0)), Vector3(k.x * 0.8, 4.0 + u * 2.0, minf(k.y - 16.0, -96.0))]
	var n := clampf((sec - 3.95) / 9.4, 0.0, 1.0)
	_sing(sec - 3.95)
	# 어둠에 잠긴 영채 하나와, 그것을 두른 불의 바다
	return [Vector3(-19.0 + n * 13.0, 21.0 + n * 15.0, -66.0 + n * 10.0), Vector3(-6.0 + n * 3.0, 9.0 + n * 1.0, -132.0)]


const SONG := ["집을 떠나온 지 몇 해던가", "밭은 묵어 풀이 자랐겠구나", "늙으신 어머니는 문에 기대어"]

func _sing(at: float) -> void:
	for i in SONG.size():
		if not _said.has("song%d" % i) and at > 1.7 + i * 2.1:
			_said["song%d" % i] = true
			battle.field.extra.sing(SONG[i], [Vector3(-44, 12, -104), Vector3(34, 14, -108), Vector3(-10, 20, -150)][i])


func _start_songs() -> void:
	Game.music_fade(0.8)
	for n in ["song_w", "song_e", "song_n"]:
		var st = load("res://assets/audio/music/%s.ogg" % n)
		if st == null:
			continue
		if st is AudioStreamOggVorbis:
			st.loop = true
		var p := AudioStreamPlayer.new()
		p.stream = st
		p.bus = "Music"
		p.volume_db = -40.0
		add_child(p)
		p.play()
		_songs.append(p)
		var tw := create_tween()
		tw.tween_interval(_songs.size() * 0.9 - 0.6)
		tw.tween_property(p, "volume_db", [-9.0, -11.0, -13.0][_songs.size() - 1], 2.2)


func on_lose() -> Array:
	if battle.hero.state == "dead":
		return ["항우의 극에 쓰러졌다", "가운데가 비었다"]
	return ["가운데가 무너졌다", "두 날개를 놓기 전에 항우가 뚫고 나갔다"] if stage in [CLASH, DRAW] else ["에워싼 줄이 끊겼다", "항우가 길을 열고 나갔다"]


# ---------- 점수와 글 ----------
func _kept() -> int:
	return 150 if battle == null else battle.crowd.alive_count(0)


func score(_base: float) -> float:
	var h = battle.hero
	return 40.0 + caught * 0.5 - fled * 0.6 - missed * 0.3 + _kept() * 0.3 + foiled * 12.0 + h.kills * 0.2 + h.parries * 5.0 - h.damage_taken * 0.12


func grade_at() -> Array:
	return [300, 235]


func score_how() -> String:
	return "자루에 든 초군 · 막아 낸 길 · 살린 군사 · 처치 · 받아치기 · 덜 맞기"


func result_head(win: bool) -> String:
	if not win:
		return "해하에서 물러났다"
	return "초군 %d명을 해하에 가두었다" % (caught if battle != null else 312)


func result_end(win: bool) -> String:
	if not win:
		return ""
	return "회음후가 먼저 맞붙어 이롭지 못하자 물러났다. 공장군과 비장군이 양옆에서 놓아 치니 초의 군사가 이롭지 못하였고, 회음후가 다시 올라타 해하에서 크게 깨뜨렸다. — 『사기』 「고조본기」\n그날 밤 항우가 들은 노래는 열전 「해하의 밤」에서 이어진다."


func open_key() -> String:
	return "b_start_hanxia"


func start_key() -> String:
	return ""


func win_key() -> String:
	return "b_win_hanxia"


func objective() -> String:
	match stage:
		CLASH:
			return "초의 앞줄과 맞붙어라"
		DRAW:
			return "부대와 함께 물러나라"
		SHUT:
			return ""
		CRUSH:
			return "갇힌 초군을 깨뜨려라"
	return "항우가 물러난다"


func tide_say() -> String:
	match stage:
		CLASH:
			return "벨 수 없는 사람이다 — 이기려 하지 말고 버텨라" if champ != null else ""
		DRAW:
			return "깊이 들어올수록 많이 갇힌다 — 그동안 가운데가 닳는다"
	return ""


func tip() -> String:
	return "항우의 기세는 정면으로 막을 수 없습니다. 가운데를 물려 깊이 끌어들인 뒤, 두 날개를 놓으십시오."


func next_tip(win: bool) -> String:
	var r: String = Game.button_name("plot")
	if win:
		return "항우가 길을 뚫는 자리(破)로 먼저 가서 붙들면 한 명도 놓치지 않는다" if fled > 0 else ("초의 본대까지 자루에 든 뒤에 날개를 놓으면 더 많이 가둔다" if missed > 30 else "")
	if stage == CLASH:
		return "항우는 벨 수 없다 — 「물러나라」가 뜨면 바로 %s" % World.eul(r)
	if stage == DRAW:
		return "가운데가 닳기 전에 두 날개를 놓아라(%s). 영웅이 항우를 붙들면 부대가 오래 버틴다" % r
	return "갇힌 초군은 약하다 — 우리 부대 곁에서 싸우고, 항우가 길을 뚫는 자리를 막아라"


func cause_text(g: String, n: int, win: bool) -> String:
	if g == "king" and not win:
		return "항우의 극에 우리 군사 %d명이 쓰러졌다" % n
	return super(g, n, win)


# ---------- 화면 ----------
func left() -> Dictionary:
	match stage:
		CLASH, DRAW:
			var k := clampf(float(_men(_centre)) / maxf(1.0, _men0), 0.0, 1.0)
			return {"title": "가운데의 버팀", "k": k, "col": Game.ours if k > 0.5 else Color("#c2410c"),
				"say": "우리 군사 %d명" % _men(_centre), "say_col": Game.INK2 if k > 0.5 else Color("#a3330a")}
		CRUSH:
			if _gap >= 0:
				return {"title": "%s 길" % GAPS[_gap][0], "k": gauge, "col": Color("#c2410c"), "say": "항우가 뚫고 있다" if gauge > 0.02 else "항우가 다가간다", "say_col": Color("#a3330a")}
			return {"title": "에워싼 줄", "k": 1.0 - float(breaches) / MOST, "col": Game.ours if breaches < MOST - 1 else Color("#c2410c"), "say": "항우가 틈을 노린다"}
	return {}


func right() -> Dictionary:
	match stage:
		CLASH:
			var v := int(round(float(battle.cfg.get("vigor", 1.0)) * 100.0))
			return {"title": "초군의 기운", "value": "%d%%" % v, "say": "아직 날카롭다" if v > 75 else ("지쳤다" if v > 55 else "굶주리고 지쳤다")}
		DRAW:
			return {"title": "자루에 든 초군", "value": "%d" % bag, "value_col": Game.HAN if bag >= _need() else Game.INK, "say": "밖에 %d명" % out}
		CRUSH:
			return {"title": "갇힌 초군", "value": "%d" % war.crowd.alive_count(1), "say": "뚫린 길 %d / %d" % [breaches, MOST]}
	return {}


func marks() -> Array:
	var list := []
	if stage in [CLASH, DRAW] and _king_ok():
		var hits: bool = _prey != null and battle.hero.pos2().distance_to(champ.home) > champ.leash
		list.append({"at": champ.pos2(), "glyph": "項", "k": 1.0 - champ.weary, "text": ("항우 — %s 친다" % World.eul(_prey.name)) if hits else "항우", "col": Color("#1f4d45")})
	if stage == CRUSH and _gap >= 0:
		list.append({"at": GAPS[_gap][1], "glyph": "破", "k": gauge, "text": "뚫리는 길"})
	return list


func rings() -> Array:
	if stage == DRAW and _draw_t < 6.0 and battle.hero.pos2().y < LINES[step] - 5.0:
		return [{"at": Vector2(0.0, LINES[step] + 3.0), "r": 6.0, "col": Game.ours, "text": "여기까지 물러난다"}]
	if stage == CRUSH and _gap >= 0:
		return [{"at": GAPS[_gap][1], "r": 6.0, "col": Color("#c2410c"), "text": "길을 막아라"}]
	return []


# ---------- 시험 ----------
func bot_goal() -> Dictionary:
	var h: Vector2 = battle.hero.pos2()
	match stage:
		CLASH:
			if _king_ok() and champ.pos2().distance_to(h) < 30.0:
				return {"at": champ.pos2(), "r": 3.0, "units": 0, "foe": null, "lead": true}
			return {"at": Vector2(h.x, LINES[0] - 2.0), "r": 5.0, "units": 0, "foe": null}
		DRAW:
			var to := Vector2(clampf(h.x, -14.0, 14.0), LINES[step] + 5.0)
			if h.y < LINES[step]:
				return {"at": to, "r": 4.0, "units": 0, "foe": null, "go": true}
			return {"at": to, "r": 6.0, "units": 0, "foe": null}
		SHUT, OVER:
			return {"still": true, "at": h, "r": 1.0, "units": 0, "foe": null}
	if _gap >= 0 and gauge > 0.12 and _king_ok():
		return {"at": champ.pos2(), "r": 3.0, "units": 0, "foe": null, "lead": true, "go": h.distance_to(champ.pos2()) > 9.0}
	return {}


## 사람처럼: 본대가 들어오는 동안은 날개를 놓지 않고 조금 더 버틴다
func bot_hold() -> bool:
	return stage == DRAW and step == 2 and out > 45 and _draw_t < 15.0 and _lost() < _men0 * 0.55


## h = 두 날개를 놓은 뒤(진짜 시간), d = 처음 물러난 뒤, e = 두 번째 물러난 뒤, k = 항우가 길을 셋에 하나쯤 뚫은 뒤, o = 초군이 무너진 뒤
func shot_times() -> Dictionary:
	var dug: bool = _gap >= 0 and gauge > 0.33
	return {"h": _cine_t if stage == SHUT else -1.0, "d": _draw_t if stage == DRAW and step == 1 else -1.0, "e": _draw_t if stage == DRAW and step == 2 else -1.0,
		"k": (gauge - 0.33) * float(BOOK.gap[lv()]) if dug else -1.0, "o": 2.6 - _over_t if stage == OVER else -1.0}


func bot_note() -> String:
	return "단계 %d·%d · 자루 %d(밖 %d) · 가둔 %d · 달아난 %d+%d · 뚫린 길 %d 막은 길 %d · 가운데 %d/%d" % [stage, step, bag, out, caught, missed, fled, breaches, foiled, _men(_centre), _men0]
