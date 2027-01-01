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
	Guests.lock(w)
	AI.run_all(w)


## 쳐들어온 싸움 하나를 끝낸다. result가 비면 맡김, 있으면 직접 싸운 결과({win: 우리가 지켰나, ally_left, enemy_left}).
static func defend(w: World, i: int = 0, result: Dictionary = {}) -> Dictionary:
	if i < 0 or i >= w.incoming.size():
		return {}
	var a: Dictionary = w.incoming.pop_at(i)
	if w.provs[a.to].owner != w.player:
		# 그새 주인이 바뀌었으면 그냥 돌아간다
		var n := Raids.part(w, a, int(a.troops))
		if a.from != "" and w.provs[a.from].owner == a.faction:
			w.provs[a.from].troops = int(w.provs[a.from].troops) + n
		return {}
	w.stats["inroads"] = int(w.stats.get("inroads", 0)) + 1
	Raids.struck(w)
	var r: Dictionary
	if result.is_empty():
		r = BattleCalc.resolve(w, a)
	else:
		# 직접 싸운 결과는 지킨 쪽(우리) 기준 → 치는 쪽 기준으로 바꿔 넣는다
		var turned := {"win": not bool(result.get("win", false)),
			"ally_left": result.get("enemy_left", 0.5), "enemy_left": result.get("ally_left", 0.5), "grade": result.get("grade", ""), "king": result.get("king", 0)}
		if result.has("duel"):
			turned["duel"] = result.duel
		BattleCalc.pay(w, result)
		r = BattleCalc.apply_direct(w, a, turned)
	if a.get("chu_army", false) and Hegemon.on(w):
		Hegemon.after_battle(w, a, r)
	elif a.get("chu_army", false) and not w.chu_army.is_empty():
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
	Tales.settle(w)                # 들어 보지 않은 사연은 태수가 스스로 정한 것으로
	Guests.welcome_all(w)          # 창을 넘긴 손님이 있으면 맞이한 것으로
	Rules.month_economy(w)
	Rules.month_rear(w)
	Rules.month_builds(w)
	Rules.month_auto(w)
	if w.old:
		Rules.month_visits(w)
	_loyalty(w)
	_betrayals(w)
	_timers(w)
	if Hegemon.on(w) and w.alive(Hegemon.CHU):
		Hegemon.month(w)
	Plots.month(w)
	Intrigue.month(w)              # 상대가 우리 사람을 빼 가고, 성문을 사고, 의심을 심는다
	_advance(w)
	Lords.month(w)                 # 유방이 아닌 임금의 판: 원전의 물결 · 큰 나라의 싸움 · 제후의 이반
	Raids.month(w)                 # 약탈
	Guests.month(w)
	Encounters.month(w)
	Tales.month(w)
	Events.check(w)
	Guests.reseat(w)
	_returns(w)
	Court.sync(w)
	Raids.pledge(w)


## 자리를 비운 사람이 약속한 달에 돌아온다. 돌아오는 장면(away_done 사건)이 따로 있으면 그 사건이 맡는다
static func _returns(w: World) -> void:
	if w.ended != "":
		return
	for cid in w.chars:
		var c: Dictionary = w.chars[cid]
		if c.status != "away" or int(c.away) > w.now():
			continue
		var dest := String(c.get("dest", ""))
		if dest != "":
			c.erase("dest")
			c.away = 0
			if c.faction == w.player and w.alive(w.player):
				var lost: bool = not w.is_mine(dest)
				c.status = "active"
				c.at = Events.capital(w, w.player) if lost else dest
				if not lost and w.provs[dest].governor == "":
					w.provs[dest].governor = BattleCalc.best_governor(w, dest, w.player)
				w.say("%s %s에 닿았다.%s" % [World.i_ga(c.name), w.pname(c.at), " 가려던 %s 그사이 적의 손에 들어갔다." % World.i_ga(w.pname(dest)) if lost else ""], "warn" if lost else "luck")
				continue
		if (w.scen.get("events", []) as Array).any(func(e): return e.get("cond", {}).get("away_done", "") == cid and not w.fired.has(e.id)):
			continue
		c.away = 0
		var home := Events.capital(w, c.faction) if c.faction != "" and w.alive(c.faction) else ""
		if home == "":
			c.status = "free"
			c.faction = ""
			continue
		c.status = "active"
		c.at = home
		if c.faction == w.player:
			w.say("%s 돌아왔다." % World.i_ga(c.name), "luck")


## 봇·시험용: 적의 차례부터 다음 달 사건까지 한 번에(쳐들어온 싸움은 모두 맡김)
static func next_month(w: World) -> void:
	end_month(w)
	finish_month(w)
	Guests.welcome_all(w)
	Tales.settle(w)


# ---------- 다음 달 ----------
## 이번 달을 넘기면 일어날 일 가운데 미리 알 수 있는 것: [[종류, 글, 자리], ...]. 지도 아래 '다음 달' 줄에 쓴다.
## 종류: betray(조심) · build · harvest · back · scheme · meet(기연) · lord(패왕의 다음 걸음) · chu · soon(머지않아)
static func ahead(w: World) -> Array:
	var out := []
	# 패왕의 걸음이 늘 맨 앞에
	if Hegemon.on(w) and w.alive(Hegemon.CHU):
		var pl := Hegemon.plan(w)
		var line := Hegemon.line(w, pl)
		if pl.act == "attack":
			line += " — 버틸 가망 %d%%" % roundi(Hegemon.hold_odds(w, pl.to) * 100.0)
		out.append(["lord", line, pl.to])
	# 우리 땅으로 오는 적이 그다음(칸이 모자라면 뒤의 것은 「외 N」으로 묻힌다). 군사가 찬 땅은 아래에서 한마디로
	for o in w.omens:
		if int(w.provs[o.to].troops) < Raids.enough(w, o):
			out.append(["omen", Raids.line(w, o), o.to])
		else:
			var b := Raids.turning(w, o)
			if not b.is_empty():
				out.append(["omen", Raids.alt_line(w, b), b.to])
	# 이번 달 끝에 닿을 것으로 이미 정해진 군사(사건 · 원전의 물결)
	for a in w.incoming:
		out.append(["lord", "이번 달 끝, %s군 %s명이 %s 친다" % [w.fname(a.faction), Rules.fmt(int(a.troops)), World.eul(w.pname(a.to))], a.to])
	out.append_array(Intrigue.lines(w))
	for x in Guests.due(w):
		out.append(["guest", "%s에 손님이 온다 — %s" % [w.pname(x.at), Guests.shown_name(w, x.cid)], x.at, x.cid])
	for cid in Guests.leaving(w):
		out.append(["betray", "%s의 민심이 %d에 못 미치면 %s 떠난다" % [w.pname(w.chars[cid].at), int(Guests.LEAVE_AT), World.i_ga(w.cname(cid))], cid])
	for cid in w.chars_of(w.player):
		if betray_chance(w.chars[cid]) > 0.0 and not w.is_lord(cid):
			out.append(["betray", "%s 떠날지 모른다(충성 %d)" % [World.i_ga(w.cname(cid)), int(w.chars[cid].loyalty)], cid])
	if w.month == Rules.HARVEST_MONTH:
		out.append(["harvest", "가을걷이 — 곡식 +%s" % Rules.fmt(Rules.grain_income_of(w, w.player, true)), ""])
	for cid in w.chars:
		if w.chars[cid].status == "away" and int(w.chars[cid].away) == w.now() + 1:
			var d := String(w.chars[cid].get("dest", ""))
			out.append(["back", "%s %s" % [World.i_ga(w.cname(cid)), "돌아온다" if d == "" else "%s에 닿는다" % w.pname(d)], cid])
	for s in w.schemes:
		if int(s.left) == 1 and s.kind == "flood":
			out.append(["scheme", "%s의 둑이 터진다" % w.pname(s.target), s.target])
		elif int(s.left) == 1 and s.kind == "plank_ruse":
			out.append(["scheme", "장한이 잔도가 속임수임을 알아챈다", ""])
		elif int(s.left) == 1 and s.kind == "song":
			out.append(["scheme", "%s에 부르는 고향 노래가 이번 달로 끝난다" % w.pname(s.target), s.target])
	for m in w.meets:
		if Encounters.left(w, m) == 1:
			out.append(["meet", "%s의 기연 「%s」 — 이번 달까지" % [w.pname(m.at), Encounters.meet(m.id).get("title", "")], m.at])
	if not Hegemon.on(w) and w.now() >= World.key(-205, 1) and w.alive("chu"):
		for t in [60, 85]:
			if w.chu < t and w.chu + 2 >= t:
				out.append(["chu", "%s %d에 이른다" % ["제후의 이반이" if w.player == "chu" else "초의 경계가", t], ""])
	var tl := Lords.tilt_left(w)
	if tl > 0:
		out.append(["chu", "%d달 안에 %s 땅을 %d곳 아래로 — 천하가 기운다" % [tl, w.flags.tilt_name + "의", Lords.TILT], ""])
	for o in w.omens:
		if int(w.provs[o.to].troops) >= Raids.enough(w, o) and Raids.turning(w, o).is_empty():
			out.append(["ward", Raids.line(w, o), o.to])
	for pid in w.provs_of(w.player):
		var pr: Dictionary = w.provs[pid].project
		if not pr.is_empty() and int(pr.left) == 1:
			var fname: String = Rules.fac(w, pr.kind).get("name", "")
			out.append(["build", "%s 땅이 넓어진다" % w.pname(pid) if pr.kind == "expand" else "%s에 %s 선다" % [w.pname(pid), World.i_ga(fname)], pid])
	var left := Rules.HARVEST_MONTH - w.month
	if left >= 1 and left <= 3:
		out.append(["soon", "%d월 가을걷이에 곡식 +%s쯤" % [Rules.HARVEST_MONTH, Rules.fmt(Rules.grain_income_of(w, w.player, true))], ""])
	for cid in w.chars:
		if w.chars[cid].hero and w.active(cid) and w.chars[cid].faction == w.player:
			for p in BattleCalc.HERO_PERKS:
				var need := int(p[0]) - int(w.chars[cid].merit)
				if need > 0:
					if need <= 6:
						out.append(["soon", "%s 공 %d만 더 쌓으면 %s" % [w.cname(cid), need, p[2]], cid])
					break
	return out


# ---------- 충성과 배신 ----------
## 충성은 '그 군주 밑에서 있을 만한 자리'(군주 인덕·의리)로 한 달에 조금씩 다가간다.
## 야심 큰 장수는 놀면 줄고, 초의 경계가 높으면 첩자 때문에 준다.
static func _loyalty(w: World) -> void:
	var cheer := Rules.sight_sum(w, "loyalty")
	for cid in w.chars:
		var c: Dictionary = w.chars[cid]
		if c.status != "active" or c.faction == "" or w.is_lord(cid):
			continue
		var lord := w.lord(c.faction)
		var lcha := float(w.chars[lord].cha) if lord != "" and w.chars.has(lord) else 50.0
		var target := 50.0 + lcha / 4.0 + float(c.gi) / 5.0 + Court.boon(w, c.faction, "censor")
		var l := float(c.loyalty)
		var step := (target - l) * 0.04
		if absf(step) < 1.0 and absf(target - l) >= 1.0:
			step = signf(target - l)
		l += step
		if int(c.amb) > 50 and int(c.idle) >= 3:
			l -= 1.5
		if c.faction == w.player and w.chu >= 60 and int(c.amb) > 60:
			l -= 1.0
		if c.faction == w.player:
			l += cheer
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


## 등을 돌린 장수가 달아나는 나라: 초, 우리가 초이거나 초가 없으면 한("" = 갈 곳이 없다)
static func refuge(w: World) -> String:
	for f in ["chu", "han"]:
		if f != w.player and w.alive(f) and not w.provs_of(f).is_empty():
			return f
	return ""


## 우리 장수의 배신: 태수라면 땅을 들고 옛 세력으로, 아니면 초로 달아난다
static func _betray(w: World, cid: String) -> void:
	var c: Dictionary = w.chars[cid]
	var pid: String = c.at
	var orig: String = c.orig
	w.stats.betrayals += 1
	var gov: bool = w.provs.has(pid) and w.is_mine(pid) and w.provs[pid].governor == cid
	var haven := refuge(w)
	if gov and orig != "" and orig != w.player and w.factions.has(orig) and orig != haven:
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
		if haven != "":
			c.faction = haven
			c.at = Events.capital(w, haven)
			c.loyalty = 60
			w.say("배신! %s 몰래 달아나 %s 갔다." % [World.i_ga(c.name), World.ro(w.fname(haven))], "betray")
		else:
			c.faction = ""
			c.status = "free"
			w.say("%s 우리를 떠났다." % World.i_ga(c.name), "betray")


## 적 장수가 주군을 버린다: 우리와 싸우는 세력이면 반쯤은 우리에게 넘어온다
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
		w.say("%s %s 버리고 %s 넘어왔다!" % [World.i_ga(c.name), World.eul(w.fname(old)), World.ro(w.fname(w.player))], "good")
		w.on_join(cid)
	else:
		c.faction = ""
		c.status = "free"
		w.say("%s %s 버리고 떠났다. (%s의 재야)" % [World.i_ga(c.name), World.eul(w.fname(old)), w.pname(pid)], "world")


# ---------- 시간이 걸리는 것 ----------
static func _timers(w: World) -> void:
	for s in w.schemes.duplicate():
		Plots.tick(w, s)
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
			"bait":
				w.say("%s 골짜기에 숨겼던 군사를 거두었다. 적이 미끼를 물지 않았다." % w.pname(s.target), "")
	if w.now() >= World.key(-205, 1) and not Hegemon.on(w):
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
