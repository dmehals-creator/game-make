## 한 달의 흐름: 플레이어 명령(orders.gd) → 달 넘기기
##   end_month: 적의 차례(우리 땅을 치러 오면 w.incoming에 쌓임)
##   defend: 쳐들어온 싸움을 하나씩(직접 싸우거나 맡김)
##   finish_month: 살림(시설) → 공사 → 객사 손님 → 충성 → 배신 → 계략 시간 → 날짜 → 사건
class_name Turn
extends RefCounted

const BETRAY_LOYALTY := 30


static func start(w: World) -> void:
	Events.check(w)


static func end_month(w: World) -> void:
	if w.ended != "":
		return
	AI.run_all(w)


## 쳐들어온 싸움의 전장 설정(직접 싸우기 화면에 넘김): 우리가 지키는 쪽
static func defend_setup(w: World, i: int = 0) -> Dictionary:
	var a: Dictionary = w.incoming[i]
	var s := BattleCalc.prepare_direct(w, a)
	s["defending"] = true
	return s


## 쳐들어온 싸움 하나를 끝낸다. result가 비면 맡김, 있으면 직접 싸운 결과({win: 우리가 지켰나, ally_left, enemy_left}).
static func defend(w: World, i: int = 0, result: Dictionary = {}) -> Dictionary:
	if i < 0 or i >= w.incoming.size():
		return {}
	var a: Dictionary = w.incoming.pop_at(i)
	if w.provs[a.to].owner != w.player:
		# 그새 주인이 바뀌었으면 그냥 돌아간다
		if a.from != "" and w.provs[a.from].owner == a.faction:
			w.provs[a.from].troops = int(w.provs[a.from].troops) + int(a.troops)
		return {}
	var r: Dictionary
	if result.is_empty():
		r = BattleCalc.resolve(w, a)
	else:
		# 직접 싸운 결과는 지킨 쪽(우리) 기준 → 치는 쪽 기준으로 바꿔 넣는다
		r = BattleCalc.apply_direct(w, a, {"win": not bool(result.get("win", false)),
			"ally_left": result.get("enemy_left", 0.5), "enemy_left": result.get("ally_left", 0.5)})
	if a.get("chu_army", false) and not w.chu_army.is_empty():
		if r.win:
			var keep := int(int(r.att_left) * 0.2)
			w.provs[a.to].troops = keep
			w.chu_army.troops = int(r.att_left) - keep
			w.chu_army.at = a.to
		else:
			w.chu_army.troops = int(r.att_left)
	Events.check(w)
	return r


static func finish_month(w: World) -> void:
	while not w.incoming.is_empty():
		defend(w, 0)
	if w.ended != "":
		return
	Rules.month_economy(w)
	Rules.month_builds(w)
	Rules.month_visits(w)
	_loyalty(w)
	_betrayals(w)
	_timers(w)
	_advance(w)
	Events.check(w)


## 봇·시험용: 적의 차례부터 다음 달 사건까지 한 번에(쳐들어온 싸움은 모두 맡김)
static func next_month(w: World) -> void:
	end_month(w)
	finish_month(w)


# ---------- 충성과 배신 ----------
## 충성은 '그 군주 밑에서 있을 만한 자리'(군주 인덕·의리)로 한 달에 조금씩 다가간다.
## 야심 큰 장수는 놀면 줄고, 초의 경계가 높으면 첩자 때문에 준다.
static func _loyalty(w: World) -> void:
	for cid in w.chars:
		var c: Dictionary = w.chars[cid]
		if c.status != "active" or c.faction == "" or w.is_lord(cid):
			continue
		var lord := w.lord(c.faction)
		var lcha := float(w.chars[lord].cha) if lord != "" and w.chars.has(lord) else 50.0
		var target := 50.0 + lcha / 4.0 + float(c.gi) / 5.0
		var l := float(c.loyalty)
		var step := (target - l) * 0.04
		if absf(step) < 1.0 and absf(target - l) >= 1.0:
			step = signf(target - l)
		l += step
		if int(c.amb) > 50 and int(c.idle) >= 3:
			l -= 1.5
		if c.faction == w.player and w.chu >= 60 and int(c.amb) > 60:
			l -= 1.0
		if World.steadfast(c):
			l = maxf(l, 90.0)
		c.loyalty = clampi(int(round(l)), 0, 100)


static func betray_chance(c: Dictionary) -> float:
	var l := int(c.loyalty)
	var amb := int(c.amb)
	if l >= BETRAY_LOYALTY or amb <= 50 or World.steadfast(c):
		return 0.0
	return float(BETRAY_LOYALTY - l) * float(amb) / 1500.0


static func _betrayals(w: World) -> void:
	for cid in w.chars.keys():
		var c: Dictionary = w.chars[cid]
		if c.status != "active" or c.faction == "" or w.is_lord(cid) or World.steadfast(c):
			continue
		if c.faction == w.player:
			if w.roll(betray_chance(c)):
				_betray(w, cid)
		elif int(c.loyalty) < 25 and int(c.amb) > 40 and w.roll(float(25 - int(c.loyalty)) * float(c.amb) / 1500.0):
			_defect(w, cid)


## 우리 장수의 배신: 태수라면 땅을 들고 옛 세력으로, 아니면 초로 달아난다
static func _betray(w: World, cid: String) -> void:
	var c: Dictionary = w.chars[cid]
	var pid: String = c.at
	var orig: String = c.orig
	w.stats.betrayals += 1
	var gov: bool = w.provs.has(pid) and w.is_mine(pid) and w.provs[pid].governor == cid
	if gov and orig != "" and orig != w.player and w.factions.has(orig) and orig != "chu":
		var f: Dictionary = w.factions[orig]
		if not f.alive:
			f.alive = true
			f.war = []
		var old_lord: String = f.lord
		if old_lord == "" or old_lord == cid or not w.active(old_lord) or w.chars[old_lord].faction != orig:
			f.lord = cid
		for other in w.chars_at(pid, w.player):
			if other == cid:
				continue
			var back := BattleCalc.retreat_target(w, pid, w.player)
			if back != "":
				w.chars[other].at = back
			else:
				w.chars[other].status = "captive"
				w.chars[other].captor = orig
		c.faction = orig
		c.loyalty = 60
		BattleCalc.change_owner(w, pid, orig)
		w.provs[pid].governor = cid
		w.declare_war(orig, w.player)
		w.say("배신! %s %s 들고 돌아섰다. %s 다시 일어난다." % [World.i_ga(c.name), World.eul(w.pname(pid)), World.i_ga(f.name)], "betray")
	else:
		if w.provs.has(pid) and w.provs[pid].governor == cid:
			w.provs[pid].governor = ""
		if w.alive("chu"):
			c.faction = "chu"
			c.at = "pengcheng"
			c.loyalty = 60
			w.say("배신! %s 몰래 달아나 초로 갔다." % World.i_ga(c.name), "betray")
		else:
			c.faction = ""
			c.status = "free"
			w.say("%s 한을 떠났다." % World.i_ga(c.name), "betray")


## 적 장수가 주군을 버린다: 한과 싸우는 세력이면 반쯤은 한으로 넘어온다
static func _defect(w: World, cid: String) -> void:
	var c: Dictionary = w.chars[cid]
	var pid: String = c.at
	var old: String = c.faction
	if w.provs.has(pid) and w.provs[pid].governor == cid:
		w.provs[pid].governor = ""
	if w.at_war(old, w.player) and w.roll(0.5):
		c.faction = w.player
		c.loyalty = 50
		var near := ""
		var around: Array = w.neighbors(pid) if w.provs.has(pid) else []
		for q in around:
			if w.is_mine(q):
				near = q
				break
		c.at = near if near != "" else Events.capital(w, w.player)
		w.stats.recruited += 1
		w.say("%s %s 버리고 한으로 넘어왔다!" % [World.i_ga(c.name), World.eul(w.fname(old))], "good")
		w.on_join(cid)
	else:
		c.faction = ""
		c.status = "free"
		w.say("%s %s 버리고 떠났다. (%s의 재야)" % [World.i_ga(c.name), World.eul(w.fname(old)), w.pname(pid)], "world")


# ---------- 시간이 걸리는 것 ----------
static func _timers(w: World) -> void:
	for s in w.schemes.duplicate():
		s.left = int(s.left) - 1
		if int(s.left) > 0:
			continue
		w.schemes.erase(s)
		match s.kind:
			"plank_ruse":
				w.flags.erase("plank_ruse")
				w.flags.erase("ruse_moved")
				w.say("잔도를 고치는 시늉을 그만두었다. 장한도 속임수였음을 알아챘다.", "")
			"flood":
				_flood(w, s.target)
	if w.now() >= World.key(-205, 1):
		w.chu = mini(100, w.chu + 2)


static func _flood(w: World, pid: String) -> void:
	if w.is_mine(pid):
		return
	var p: Dictionary = w.provs[pid]
	var lost := int(int(p.troops) * 0.3)
	p.troops = int(p.troops) - lost
	p.wall = maxf(0.0, float(p.wall) - 50.0)
	p.support = maxf(0.0, float(p.support) - 20.0)
	p.train = maxf(0.0, float(p.train) - 10.0)
	w.flags["flooded_" + pid] = true
	w.say("수공! 둑을 터뜨리자 물이 %s 덮쳤다. 성벽이 무너지고 병사 %s명이 쓸려 갔다." % [World.eul(w.pname(pid)), Rules.fmt(lost)], "win")


static func _advance(w: World) -> void:
	w.month += 1
	if w.month > 12:
		w.month = 1
		w.year += 1
	w.orders_left = Rules.ORDERS_BASE + w.orders_bonus
	for cid in w.chars:
		var c: Dictionary = w.chars[cid]
		if c.status != "active":
			continue
		c.idle = 0 if c.acted else int(c.idle) + 1
		c.acted = false
