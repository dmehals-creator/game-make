## 상대가 우리에게 거는 큰 꾀(M4-12, design.md 0-18절): 등용(woo) · 내응(gate) · 반간(doubt) · 달아나게 하기(song).
## 하나하나에 낌새가 먼저 있고 한두 달의 틈이 있다. 그 사이 상을 주거나, 사람을 옮기거나, 민심을 돌보면 막힌다.
## 작은 꾀(헛소문 · 불 · 이간)는 plots.gd의 month가 그대로 맡는다. 난수는 판의 것(w.roll)만 쓴다.
class_name Intrigue
extends RefCounted

const START := [0.22, 0.42, 0.60]     # 한 달에 새 꾀가 시작될 몫(쉬움 · 보통 · 어려움)
const MOST := [1, 2, 3]               # 함께 벌어지는 꾀
const FROM := 3                       # 판이 열리고 이만큼 지나서부터
const CALM := 90                      # 충성이 이만하면 편지를 제 손으로 바친다
const WOO_MONTHS := 2
const GAP := 6                        # 같은 사람 · 같은 땅은 이만큼 쉰다


static func open(w: World) -> Array:
	if not w.flags.has("_intrigue"):
		w.flags["_intrigue"] = []
	return w.flags["_intrigue"]


static func lv() -> int:
	return clampi(World.level, 0, 2)


static func _rest(w: World, key: String) -> bool:
	return w.now() < int(w.flags.get("_intr_" + key, -999999)) + GAP


# ---------- 꾀를 거는 나라와 그 나라의 말 잘하는 사람 ----------
static func _foes(w: World) -> Array:
	var out := []
	for f in w.factions:
		if f == w.player or not w.alive(f) or not w.at_war(f, w.player) or Plots.fooled(w, f):
			continue
		if f == "chu" and (w.chu >= 30 or Hegemon.on(w)) or not Plots._border(w, f).is_empty():
			out.append(f)
			if f == "chu":
				out.append(f)
	return out


static func tongue(w: World, f: String) -> String:
	var best := ""
	for cid in w.chars_of(f):
		if Plots.shut(w, cid):
			continue
		if best == "" or _tongue(w.chars[cid]) > _tongue(w.chars[best]):
			best = cid
	return best


static func _tongue(c: Dictionary) -> float:
	return float(c["int"]) * 0.6 + float(c.cha) * 0.4


# ---------- 등용: 누구에게 편지가 가나 ----------
static func targets(w: World) -> Array:
	return w.chars_of(w.player).filter(func(c): return not w.is_lord(c) and not w.chars[c].get("hero", false) and not World.steadfast(w.chars[c]) and int(w.chars[c].loyalty) < CALM and not _rest(w, c) and w.chars[c].at != "")


## 그 사람이 넘어갈 몫
static func odds(w: World, x: Dictionary) -> float:
	if not w.chars.has(x.cid):
		return 0.0
	var c: Dictionary = w.chars[x.cid]
	if int(c.loyalty) >= CALM:
		return 0.0
	var by: float = _tongue(w.chars[x.by]) if w.chars.has(x.by) else 60.0
	var p := (86.0 - float(c.loyalty)) / 58.0 + (by - 75.0) / 160.0 + (float(c.amb) - 50.0) / 300.0
	# 곁에 꾀 밝은 우리 사람이 있으면 눈치를 본다
	for q in w.chars_at(c.at, w.player):
		if q != x.cid and int(w.chars[q]["int"]) >= 85:
			p -= 0.12
			break
	return clampf(p * [0.75, 1.0, 1.2][lv()], 0.03, 0.9)


# ---------- 한 달 ----------
static func month(w: World) -> void:
	if w.old or w.ended != "" or w.now() < w.began + FROM:
		return
	for x in open(w).duplicate():
		if w.now() + 1 >= int(x.due):
			open(w).erase(x)
			_finish(w, x)
			if w.ended != "":
				return
	_strays(w)
	if open(w).size() >= MOST[lv()] or not w.roll(START[lv()]):
		return
	var foes := _foes(w)
	if foes.is_empty():
		return
	var f: String = w.pick(foes)
	var by := tongue(w, f)
	var kinds := []
	var who := targets(w)
	if not who.is_empty() and not open(w).any(func(x): return x.kind == "woo"):
		kinds.append_array(["woo", "woo", "woo"])
	var gates: Array = w.omens.filter(func(o): return o.by == f and not _rest(w, o.to) and w.is_mine(o.to)) if not w.omens.is_empty() and w.omens[0].has("by") else []
	if not gates.is_empty():
		kinds.append_array(["gate", "gate"])
	var near: Array = Plots._border(w, f).filter(func(p): return not _rest(w, p) and int(w.provs[p].troops) >= 3000)
	if not near.is_empty():
		kinds.append("song")
	var brave := w.chars_of(w.player).filter(func(c): return not w.is_lord(c) and not w.chars[c].get("hero", false) and not Plots.shut(w, c) and not _rest(w, "d_" + c) and BattleCalc.might(w.chars[c]) >= 80.0 and int(w.chars[c].loyalty) < CALM)
	if not brave.is_empty() and by != "" and int(w.chars[by]["int"]) >= 80:
		kinds.append("doubt")
	if kinds.is_empty():
		return
	var kind: String = w.pick(kinds)
	var x := {"kind": kind, "from": f, "by": by, "cid": "", "pid": "", "due": w.now() + WOO_MONTHS + 1, "seen": false}
	match kind:
		"woo":
			# 마음이 떠 있고 쓸 만한 사람일수록
			who.sort_custom(func(a, b): return _tempt(w, a) > _tempt(w, b))
			x.cid = w.pick(who.slice(0, 4))
			x.pid = w.chars[x.cid].at
			w.flags["_intr_" + x.cid] = w.now()
		"doubt":
			x.cid = w.pick(brave)
			x.pid = w.chars[x.cid].at
			w.flags["_intr_d_" + x.cid] = w.now()
		"gate":
			x.pid = w.pick(gates).to
			w.flags["_intr_" + x.pid] = w.now()
		"song":
			x.pid = w.pick(near)
			w.flags["_intr_" + x.pid] = w.now()
	x.seen = w.roll(see(w, x))
	open(w).append(x)
	w.stats["intrigue"] = int(w.stats.get("intrigue", 0)) + 1
	_sign(w, x)


static func _tempt(w: World, cid: String) -> float:
	var c: Dictionary = w.chars[cid]
	return (100.0 - float(c.loyalty)) * 1.4 + BattleCalc.might(c) * 0.6 + float(c.amb) * 0.3


static func _eye(w: World, x: Dictionary) -> String:
	var best := ""
	for cid in w.chars_at(x.pid, w.player):
		if cid != x.cid and not w.is_lord(cid) and (best == "" or int(w.chars[cid]["int"]) > int(w.chars[best]["int"])):
			best = cid
	return best


## 누구의 꾀인지 알아채는 몫: 그 땅의 눈 밝은 사람과 온 나라에서 가장 밝은 사람
static func see(w: World, x: Dictionary) -> float:
	var eye := _eye(w, x)
	var mine: float = float(w.chars[eye]["int"]) if eye != "" else 40.0
	var top := Plots._sharpest(w)
	var wise: float = float(w.chars[top]["int"]) if top != "" else 50.0
	var wit: float = float(w.chars[x.by]["int"]) if w.chars.has(x.by) else 60.0
	return clampf([0.70, 0.55, 0.42][lv()] + (maxf(mine, wise - 15.0) - wit) / 120.0 + (0.15 if Plots.agent(w, x.from) else 0.0), 0.15, 0.95)


static func _sign(w: World, x: Dictionary) -> void:
	var f := w.fname(x.from)
	var at := w.pname(x.pid)
	match x.kind:
		"woo":
			if x.seen and not w.spy.is_empty():
				w.say("%s의 사람이 %s 몰래 만났다는 소문이 돈다. (충성 %d)" % [f, World.eul(w.cname(x.cid)), int(w.chars[x.cid].loyalty)], "betray")
			elif x.seen:
				var eye := _eye(w, x)
				w.spy = {"from": x.from, "at": x.pid, "by": eye if eye != "" else Plots._sharpest(w), "who": x.cid}
				if w.spy.by == x.cid or w.spy.by == "":
					w.spy = {}
					w.say("%s의 사람이 %s 몰래 만났다는 소문이 돈다. (충성 %d)" % [f, World.eul(w.cname(x.cid)), int(w.chars[x.cid].loyalty)], "betray")
				else:
					Events.fire(w, Events.find(w, "woo_seen"))
			else:
				w.say("%s에 낯선 사람이 밤마다 드나든다. 누구를 만나는지는 아직 모른다." % at, "warn")
		"gate":
			w.say("%s의 금이 %s 성안에 뿌려졌다. 적이 오는 날 문을 열 사람을 찾는다." % [f, at] if x.seen else "%s의 저잣거리에 못 보던 금붙이가 돈다." % at, "warn")
		"song":
			w.say("%s의 노래꾼들이 %s 성 밖에서 군사들의 고향 노래를 부른다." % [f, at], "warn")
		"doubt":
			w.say("%s 적과 편지를 주고받는다는 말이 %s에 퍼진다.%s" % [World.i_ga(w.cname(x.cid)), at, " %s의 솜씨다." % w.cname(x.by) if x.seen else ""], "warn")


## 지도 아래 「다음 달」 줄
static func lines(w: World) -> Array:
	var out := []
	if w.old:
		return out
	for x in open(w):
		var left := int(x.due) - w.now()
		match x.kind:
			"woo":
				if x.seen and w.chars.has(x.cid):
					var p := odds(w, x)
					out.append(["betray", "%s %s 빼 가려 한다 — %s" % [World.i_ga(w.fname(x.from)), World.eul(w.cname(x.cid)), "충성 %d, 넘어갈 몫 %d%%" % [int(w.chars[x.cid].loyalty), roundi(p * 100.0)] if p > 0.0 else "마음이 굳다"], x.cid])
				else:
					out.append(["betray", "%s에서 누군가 적의 편지를 받고 있다" % w.pname(x.pid), x.pid])
			"gate":
				out.append(["betray", "%s에 문을 열 사람을 찾는 금이 돈다(민심 60이면 막힌다, 지금 %d)" % [w.pname(x.pid), int(w.provs[x.pid].support)], x.pid])
			"song":
				out.append(["betray", "%s의 군사들이 고향 노래에 흔들린다(훈련 70이면 막힌다, 지금 %d)" % [w.pname(x.pid), int(w.provs[x.pid].train)], x.pid])
			"doubt":
				if left > 0 and w.chars.has(x.cid):
					out.append(["betray", "%s 의심하는 말이 돈다(충성 85면 막힌다, 지금 %d)" % [World.eul(w.cname(x.cid)), int(w.chars[x.cid].loyalty)], x.cid])
	return out


# ---------- 끝맺음 ----------
static func _finish(w: World, x: Dictionary) -> void:
	var f := w.fname(x.from)
	if not w.alive(x.from):
		return
	match x.kind:
		"woo":
			_woo(w, x)
		"gate":
			if not w.is_mine(x.pid):
				return
			var p: Dictionary = w.provs[x.pid]
			if float(p.support) >= 60.0:
				w.say("%s의 백성이 %s의 금을 받은 자를 끌고 왔다. 문을 열 사람은 없다." % [w.pname(x.pid), f], "luck")
				return
			p.wall = maxi(0, int(p.wall) - 18)
			var n := int(int(p.troops) * 0.06)
			p.troops = int(p.troops) - n
			w.say("밤에 %s의 성벽 한쪽이 헐렸다. %s의 금을 받은 자들이 달아났다. (성벽 −18 · 병사 −%s)" % [w.pname(x.pid), f, Rules.fmt(n)], "betray")
		"song":
			if not w.is_mine(x.pid):
				return
			var p: Dictionary = w.provs[x.pid]
			if float(p.train) >= 70.0:
				w.say("%s의 군사들은 노래를 듣고도 줄을 흩뜨리지 않았다." % w.pname(x.pid), "luck")
				return
			var n := int(int(p.troops) * [0.06, 0.09, 0.12][lv()])
			p.troops = int(p.troops) - n
			p.train = maxf(0.0, float(p.train) - 5.0)
			w.say("%s에서 병사 %s명이 고향으로 달아났다. (훈련 −5)" % [w.pname(x.pid), Rules.fmt(n)], "betray")
		"doubt":
			if not w.active(x.cid) or w.chars[x.cid].faction != w.player:
				return
			var c: Dictionary = w.chars[x.cid]
			if int(c.loyalty) >= 85:
				w.say("%s 둘러싼 말을 아무도 믿지 않았다." % World.eul(c.name), "luck")
				return
			c["shut"] = w.now() + 2
			c.loyalty = maxi(0, int(c.loyalty) - 8)
			w.say("%s의 반간 — 군중이 %s 의심한다. 한 달 동안 싸움에 나서지 못한다. (충성 −8 → %d)" % [f, World.eul(c.name), int(c.loyalty)], "betray")


static func _woo(w: World, x: Dictionary) -> void:
	var f := w.fname(x.from)
	if not w.active(x.cid) or w.chars[x.cid].faction != w.player:
		return
	var c: Dictionary = w.chars[x.cid]
	if c.at != x.pid:
		w.say("%s 자리를 옮기자 %s의 발길이 끊겼다." % [World.i_ga(c.name), f], "luck")
		return
	var p := odds(w, x)
	if p <= 0.0:
		c.loyalty = mini(100, int(c.loyalty) + 3)
		w.say("%s %s의 편지를 뜯지도 않고 바쳤다. (충성 +3)" % [World.i_ga(c.name), f], "good")
		return
	if not w.roll(p):
		w.say("%s의 사람이 %s에서 빈손으로 돌아갔다.%s" % [f, w.pname(x.pid), " %s 끝내 고개를 저었다." % World.i_ga(c.name) if x.seen else ""], "luck")
		return
	leave(w, x.cid, x.from)


## 우리 장수가 적에게 간다. 마음이 다 떠난 태수는 땅까지 들고 간다(우리의 「회유」와 같은 잣대 — orders.gd)
static func leave(w: World, cid: String, f: String) -> void:
	var c: Dictionary = w.chars[cid]
	var pid: String = c.at
	var p: Dictionary = w.provs[pid]
	w.stats["lured"] = int(w.stats.get("lured", 0)) + 1
	var others := w.chars_at(pid, w.player).filter(func(q): return q != cid)
	var gov: bool = p.governor == cid
	if gov and int(c.loyalty) < Orders.CITY_LOYAL and others.is_empty() and w.neighbors(pid).any(func(q): return w.owner(q) == f) and w.roll(Orders.CITY_ODDS):
		c.faction = f
		c.loyalty = 60
		BattleCalc.change_owner(w, pid, f)
		p.governor = cid
		w.say("%s %s 들고 %s 갔다!" % [World.i_ga(c.name), World.eul(w.pname(pid)), World.ro(w.fname(f))], "betray")
		return
	if gov:
		p.governor = ""
	var n := mini(int(int(p.troops) * 0.10), 1500)
	p.troops = int(p.troops) - n
	c.faction = f
	c.loyalty = 62
	c.at = Events.capital(w, f)
	for q in w.neighbors(pid):
		if w.owner(q) == f:
			c.at = q
			break
	if w.provs.has(c.at):
		w.provs[c.at].troops = int(w.provs[c.at].troops) + n
	if gov:
		p.governor = BattleCalc.best_governor(w, pid, w.player)
	w.say("%s %s의 부름에 넘어갔다. 병사 %s명이 따라갔다." % [World.i_ga(c.name), w.fname(f), Rules.fmt(n)], "betray")


## 묻혀 지내는 사람을 적도 데려간다(제 땅에 있는 재야의 사람)
static func _strays(w: World) -> void:
	for cid in w.chars:
		var c: Dictionary = w.chars[cid]
		if c.status != "free" or not w.provs.has(c.at) or c.get("faction", "") != "":
			continue
		var f := w.owner(c.at)
		if f == "" or f == w.player or not w.factions.has(f) or not w.alive(f) or not w.roll([0.08, 0.16, 0.24][lv()]):
			continue
		c.status = "active"
		c.faction = f
		c.loyalty = 65
		w.say("%s %s의 사람이 되었다." % [World.i_ga(c.name), w.fname(f)], "world")
		return


# ---------- 「밤에 온 편지」의 고르기 ----------
static func choice(w: World, how: String) -> void:
	var at := -1
	for i in open(w).size():
		if open(w)[i].kind == "woo" and open(w)[i].cid == w.spy.get("who", ""):
			at = i
	w.spy = {}
	if at < 0:
		return
	var x: Dictionary = open(w)[at]
	var c: Dictionary = w.chars[x.cid]
	match how:
		"wine":
			w.factions[w.player].gold = maxi(0, w.gold() - 200)
			c.loyalty = mini(100, int(c.loyalty) + 14)
			open(w).remove_at(at)
			w.say("%s 밤새 술잔을 비웠다. 새벽에 편지를 꺼내 스스로 불에 넣었다. (돈 −200 · 충성 +14 → %d)" % [World.i_ga(c.name), int(c.loyalty)], "good")
		"reply":
			var s := Plots._sharpest(w)
			var wit: float = float(w.chars[s]["int"]) if s != "" else 50.0
			var foe: float = float(w.chars[x.by]["int"]) if w.chars.has(x.by) else 60.0
			if w.roll(clampf(0.5 + (wit - foe) / 90.0, 0.1, 0.9)):
				open(w).remove_at(at)
				w.flags["_lie_" + x.from] = w.now() + Plots.LIE_MONTHS
				w.say("%s의 답장을 %s 믿었다. 두 달 동안 군사를 내지 않고 %s 기다린다." % [w.cname(s) if s != "" else "대신 쓴", World.i_ga(w.fname(x.from)), World.eul(c.name)], "good")
			else:
				c.loyalty = maxi(0, int(c.loyalty) - 4)
				w.say("%s 글씨를 알아보았다. 꾀는 이어지고, %s 제 편지를 남이 뜯은 것을 안다. (충성 −4)" % [World.i_ga(w.fname(x.from)), World.eun(c.name)], "lose")
		"burn":
			for cid in w.chars_of(w.player):
				w.chars[cid].loyalty = mini(100, int(w.chars[cid].loyalty) + 2)
			w.say("편지는 읽지 않은 채 재가 되었다. 군중이 그 일을 오래 이야기했다. (모든 장수의 충성 +2)", "good")
