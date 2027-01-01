## 플레이어 명령. 한 달에 할 일(orders_left)을 하나씩 쓰고 바로 결과가 난다. 태수 바꾸기·시설 짓기·상 주기·곡식 사고팔기는 할 일을 쓰지 않는다(돈만).
## 모든 명령은 {ok, msg, ...}를 돌려준다. can_*()는 못 하는 까닭(빈 글자면 할 수 있음)을 돌려 화면이 단추를 끄게 한다.
class_name Orders
extends RefCounted

const SEARCH_GOLD := Vector2i(80, 220)
const TRADE_STEP := 1000


static func _fail(msg: String) -> Dictionary:
	return {"ok": false, "msg": msg}


static func _ready_char(w: World, cid: String) -> String:
	if not w.active(cid) or w.chars[cid].faction != w.player:
		return "우리 장수가 아님"
	if w.chars[cid].acted:
		return "%s 이번 달에 이미 움직였다" % World.eun(w.cname(cid))
	return ""


static func _use(w: World, cids: Array) -> void:
	w.orders_left -= 1
	for cid in cids:
		if w.chars.has(cid):
			w.chars[cid].acted = true


# ---------- 내정: 시설(돈만 들고 할 일은 쓰지 않는다) ----------
static func can_build(w: World, pid: String, kind: String) -> String:
	if not w.is_mine(pid):
		return "우리 땅이 아님"
	var f := Rules.fac(w, kind)
	if f.is_empty():
		return "없는 시설"
	var p: Dictionary = w.provs[pid]
	if not p.project.is_empty():
		return "이미 %s 하는 중" % World.eul(Rules.fac(w, p.project.kind).get("name", ""))
	if kind.begins_with("work_"):
		if Rules.style(w, pid) != kind.substr(5):
			return "먼저 그 결을 이루어야 한다"
		if Rules.work_at(w, kind.substr(5)) != "":
			return "이미 %s에 있다" % w.pname(Rules.work_at(w, kind.substr(5)))
		if w.provs.values().any(func(x): return x.owner == w.player and x.project.get("kind", "") == kind):
			return "이미 짓는 중"
		if w.grain() < int(f.grain):
			return "곡식이 모자란다(%s)" % Rules.fmt(int(f.grain))
	elif kind == "expand":
		if int(p.slots) >= Rules.SLOTS_MAX:
			return "더 넓힐 수 없다(%d칸)" % Rules.SLOTS_MAX
	elif Rules.free_slots(p) <= 0:
		return "빈 칸이 없다(시설을 헐거나 땅을 넓히면 칸이 생긴다)"
	var cost := Rules.build_cost(w, pid, kind)
	if w.gold() < cost:
		return "돈이 모자란다(%d금)" % cost
	return ""


static func build(w: World, pid: String, kind: String) -> Dictionary:
	var why := can_build(w, pid, kind)
	if why != "":
		return _fail(why)
	var f := Rules.fac(w, kind)
	var cost := Rules.build_cost(w, pid, kind)
	w.factions[w.player].gold = w.gold() - cost
	w.factions[w.player].grain = w.grain() - int(f.get("grain", 0))
	var months := Rules.build_months(w, pid, kind)
	w.provs[pid].project = {"kind": kind, "left": months, "cost": cost, "since": w.now()}
	var when := "다음 달" if months <= 1 else "%d달 뒤" % months
	return {"ok": true, "msg": "%s에서 %s 시작 — %s 끝남" % [w.pname(pid), f.name, when]}


## 짓던 것을 그만둔다: 이번 달에 시작했으면 돈을 다, 아니면 절반 돌려받는다
static func cancel_build(w: World, pid: String) -> Dictionary:
	if not w.is_mine(pid) or w.provs[pid].project.is_empty():
		return _fail("짓는 것이 없다")
	var pr: Dictionary = w.provs[pid].project
	var back := int(pr.get("cost", 0))
	if int(pr.get("since", -1)) != w.now():
		back /= 2
	w.factions[w.player].gold = w.gold() + back
	if int(pr.get("since", -1)) == w.now():
		w.factions[w.player].grain = w.grain() + int(Rules.fac(w, pr.kind).get("grain", 0))
	w.provs[pid].project = {}
	return {"ok": true, "msg": "짓기를 그만두었다(돈 %d금 돌려받음)" % back}


## 시설 하나를 헐어 칸을 비운다(돈은 돌려받지 못한다)
static func demolish(w: World, pid: String, idx: int) -> Dictionary:
	if not w.is_mine(pid):
		return _fail("우리 땅이 아님")
	var p: Dictionary = w.provs[pid]
	if idx < 0 or idx >= p.builds.size():
		return _fail("없는 시설")
	var kind: String = p.builds[idx]
	p.builds.remove_at(idx)
	if kind == "wall":
		p.wall = maxf(0.0, float(p.wall) - Rules.WALL_ADD)
	var nm: String = Rules.fac(w, kind).get("name", kind)
	w.say("%s의 %s 헐었다." % [w.pname(pid), World.eul(nm)], "")
	return {"ok": true, "msg": "%s 헐었다" % World.eul(nm)}


# ---------- 징병: 할 일 하나 ----------
const DRAFT_HEART := 20.0         # 민심이 이보다 낮은 땅에서는 모으지 못한다


static func can_draft(w: World, pid: String) -> String:
	if w.orders_left <= 0:
		return "이번 달 할 일을 다 썼다"
	if not w.is_mine(pid):
		return "우리 땅이 아님"
	var p: Dictionary = w.provs[pid]
	if int(p.get("drafted", -1)) == w.now():
		return "이번 달에 이미 징병했다"
	if float(p.support) < DRAFT_HEART:
		return "민심 %d — %d부터 된다" % [int(p.support), int(DRAFT_HEART)]
	var n := Rules.draft_amount(w, pid)
	if n <= 0:
		return "모을 사람이 없다"
	if w.gold() < Rules.draft_price(n):
		return "돈이 모자란다(%d금)" % Rules.draft_price(n)
	return ""


static func draft(w: World, pid: String) -> Dictionary:
	var why := can_draft(w, pid)
	if why != "":
		return _fail(why)
	var n := Rules.do_draft(w, pid)
	w.provs[pid].drafted = w.now()
	w.orders_left -= 1
	w.say("%s에서 병사 %s명을 모았다. (민심 −%d)" % [w.pname(pid), Rules.fmt(n), int(Rules.DRAFT_SUPPORT)], "")
	return {"ok": true, "msg": "병사 %s명" % Rules.fmt(n), "troops": n}


## 곡식을 푼다: 할 일 하나, 한 땅에 한 달에 한 번
static func can_relief(w: World, pid: String) -> String:
	if w.orders_left <= 0:
		return "이번 달 할 일을 다 썼다"
	if not w.is_mine(pid):
		return "우리 땅이 아님"
	var p: Dictionary = w.provs[pid]
	if int(p.get("fed", -1)) == w.now():
		return "이번 달에 이미 풀었다"
	if float(p.support) >= Rules.RELIEF_TOP:
		return "민심이 이미 높다"
	if w.grain() < Rules.relief_cost(w, pid):
		return "곡식이 모자란다(%s)" % Rules.fmt(Rules.relief_cost(w, pid))
	return ""


static func relief(w: World, pid: String) -> Dictionary:
	var why := can_relief(w, pid)
	if why != "":
		return _fail(why)
	var cost := Rules.relief_cost(w, pid)
	var up := Rules.do_relief(w, pid)
	w.orders_left -= 1
	w.say("%s의 창고를 열어 백성을 먹였다. (곡식 −%s · 민심 +%d)" % [w.pname(pid), Rules.fmt(cost), up], "good")
	return {"ok": true, "msg": "민심 +%d" % up}


static func set_governor(w: World, pid: String, cid: String) -> Dictionary:
	if not w.is_mine(pid):
		return _fail("우리 땅이 아님")
	if cid != "" and (not w.active(cid) or w.chars[cid].faction != w.player or w.chars[cid].at != pid):
		return _fail("그 땅에 있는 우리 장수만 태수가 될 수 있다")
	if cid != "" and w.is_lord(cid):
		return _fail("왕은 태수를 맡지 않는다")
	w.provs[pid].governor = cid
	return {"ok": true, "msg": "%s 태수: %s" % [w.pname(pid), w.cname(cid) if cid != "" else "없음"]}


# ---------- 출병 ----------
static func can_attack(w: World, from: String, to: String) -> String:
	if w.orders_left <= 0:
		return "이번 달 할 일을 다 썼다"
	if not w.is_mine(from):
		return "우리 땅에서만 군사를 낼 수 있다"
	if w.is_mine(to):
		return "이미 우리 땅"
	if not (to in w.neighbors(from)):
		var r := w.road(from, to)
		if not r.is_empty() and r.state == "burned":
			return "길이 끊겼다(잔도)"
		return "길이 이어지지 않는다"
	if w.provs[to].offmap:
		return "너무 멀다"
	if w.provs[to].owner == "chu" and Acts.on(w) and w.act < 3 and not Acts.once_ours(w, to):
		return "초나라와 맞설 때가 아니다 — 관중이 먼저다" if w.act < 2 else "초나라 땅으로는 제후들과 한꺼번에 간다(목표 칸의 「동벌초」)"
	if int(w.provs[from].troops) < 1000:
		return "병사가 모자란다"
	return ""


## 공격 준비: 출발 땅·대상·대장·부장·병사 수 → 공격 정보(직접 싸우기에도 씀)
static func make_attack(w: World, from: String, to: String, leader: String, lieuts: Array, troops: int) -> Dictionary:
	var r := w.road(from, to)
	# 기습은 장한이 속아서 진창의 군사를 폐구로 옮긴 뒤에만(명수잔도 → 다음 달)
	var surprise: bool = to == "chencang" and r.get("kind", "") == "old" and w.flags.has("plank_ruse") and w.flags.has("ruse_moved")
	# 사건으로 열린 틈(안읍의 나무통, 정형의 배수진, 역하의 풀어진 방비 …)
	surprise = surprise or int(w.flags.get("open_" + to, Plots.NEVER)) >= w.now()
	return {"faction": w.player, "from": from, "to": to, "troops": troops, "train": float(w.provs[from].train),
		"leader": leader, "lieuts": lieuts.slice(0, BattleCalc.MAX_LIEUTS), "road": r.get("kind", ""), "surprise": surprise,
		"forge": Rules.count(w.provs[from], "forge") > 0, "drill": Rules.style_v(w, from, "power")}


## 출병. mode "auto"면 맡겨서 바로 끝나고, "direct"면 전장 설정(setup)을 돌려준다(전투가 끝나면 finish_direct).
static func attack(w: World, from: String, to: String, leader: String, lieuts: Array, troops: int, mode: String = "auto") -> Dictionary:
	var why := can_attack(w, from, to)
	if why != "":
		return _fail(why)
	troops = clampi(troops, 0, int(w.provs[from].troops))
	if troops < 1000:
		return _fail("병사를 1,000명 넘게 보내야 한다")
	for cid in [leader] + lieuts:
		if cid == "":
			continue
		var e := _ready_char(w, cid)
		if e != "":
			return _fail(e)
		if w.chars[cid].at != from:
			return _fail("%s %s에 없다" % [World.eun(w.cname(cid)), w.pname(from)])
	if leader == "":
		return _fail("대장을 정해야 한다")
	if not w.can_lead(leader):
		return _fail("%s 아직 대장이 될 수 없다(대장군에 오르기 전)" % World.eun(w.cname(leader)))
	var food := int(troops * Rules.GRAIN_PER_TROOP)
	if w.grain() < food:
		return _fail("곡식이 모자란다(출병에 %s석)" % Rules.fmt(food))
	var a := make_attack(w, from, to, leader, lieuts, troops)
	var dfid: String = w.provs[to].owner
	Lords.break_truce(w, dfid)
	if not w.at_war(w.player, dfid):
		w.declare_war(w.player, dfid)
		w.chu = clampi(w.chu + 5, 0, 100)
		w.say("%s에 싸움을 걸었다." % w.fname(dfid), "warn")
	w.factions[w.player].grain = w.grain() - food
	w.provs[from].troops = int(w.provs[from].troops) - troops
	_use(w, [leader] + lieuts)
	if mode == "direct":
		return {"ok": true, "msg": "직접 싸운다", "attack": a, "setup": BattleCalc.prepare_direct(w, a)}
	var r := BattleCalc.resolve(w, a)
	Events.check(w)
	return {"ok": true, "msg": "이겼다" if r.win else "졌다", "battle": r}


static func finish_direct(w: World, a: Dictionary, result: Dictionary) -> Dictionary:
	BattleCalc.pay(w, result)
	var r := BattleCalc.apply_direct(w, a, result)
	Events.check(w)
	return {"ok": true, "msg": "이겼다" if r.win else "졌다", "battle": r}


# ---------- 이동 ----------
## 장수가 그 땅까지 가는 데 걸리는 달: 이웃은 바로(0) · 둘셋 건너 한 달 · 넷다섯 두 달 · 그 너머 석 달. 갈 수 없으면 -1.
## 군사 없이 가는 장수는 이름을 감추고 남의 땅도 지나간다(그만큼 한 달 더)
const ROAD_MONTHS := [0, 0, 1, 1, 2, 2, 3]

static func trip_months(w: World, from: String, to: String) -> int:
	if from == to or not w.is_mine(to):
		return -1
	var own := _steps(w, from, to, true)
	if own >= 0:
		return ROAD_MONTHS[mini(own, ROAD_MONTHS.size() - 1)]
	var any := _steps(w, from, to, false)
	return -1 if any < 0 else mini(3, ROAD_MONTHS[mini(any, ROAD_MONTHS.size() - 1)] + 1)


static func _steps(w: World, from: String, to: String, own: bool) -> int:
	var far := {from: 0}
	var q := [from]
	while not q.is_empty():
		var cur: String = q.pop_front()
		if cur == to:
			return far[cur]
		for n in w.neighbors(cur):
			if not far.has(n) and (w.is_mine(n) or not own):
				far[n] = int(far[cur]) + 1
				q.append(n)
	return -1


## 길 떠난 우리 장수들 [cid …]
static func travelers(w: World) -> Array:
	return w.chars.keys().filter(func(c): return w.chars[c].status == "away" and w.chars[c].faction == w.player and w.chars[c].get("dest", "") != "")


## 장수만 먼 땅으로 한 번에 보낸다
static func travel(w: World, from: String, to: String, cids: Array) -> Dictionary:
	var n := trip_months(w, from, to)
	if n < 0:
		return _fail("갈 수 없는 땅이다")
	if n == 0:
		return move(w, from, to, cids, 0)
	if w.orders_left <= 0:
		return _fail("이번 달 할 일을 다 썼다")
	if cids.is_empty():
		return _fail("보낼 장수를 골라야 한다")
	for cid in cids:
		var e := _ready_char(w, cid)
		if e != "":
			return _fail(e)
		if w.is_lord(cid):
			return _fail("임금은 나라를 비우지 못한다 — 이웃 땅으로만 옮긴다")
		if w.chars[cid].at != from:
			return _fail("%s %s에 없다" % [World.eun(w.cname(cid)), w.pname(from)])
	_use(w, cids)
	for cid in cids:
		if w.provs[from].governor == cid:
			w.provs[from].governor = ""
	for cid in cids:
		w.chars[cid].status = "away"
		w.chars[cid]["away"] = w.now() + n
		w.chars[cid]["dest"] = to
	w.say("%s %s 길을 떠났다. %d달 뒤에 닿는다." % [World.i_ga(", ".join(PackedStringArray(cids.map(func(c): return w.cname(c))))), World.ro(w.pname(to)), n], "")
	return {"ok": true, "msg": "%s 떠났다 — %d달 뒤에 닿는다" % [World.ro(w.pname(to)), n], "months": n}


## 군사는 한 번에 이웃 땅까지만. 장수만이면 travel로 먼 땅까지
static func move(w: World, from: String, to: String, cids: Array, troops: int) -> Dictionary:
	var rush := Raids.rush(w, to) if troops > 0 else {}
	if w.orders_left <= 0 and rush.is_empty():
		return _fail("이번 달 할 일을 다 썼다")
	if not w.is_mine(from) or not w.is_mine(to):
		return _fail("우리 땅끼리만 옮길 수 있다")
	if not (to in w.neighbors(from)):
		return _fail("길이 이어지지 않는다")
	troops = clampi(troops, 0, int(w.provs[from].troops))
	for cid in cids:
		var e := _ready_char(w, cid)
		if e != "":
			return _fail(e)
		if w.chars[cid].at != from:
			return _fail("%s %s에 없다" % [World.eun(w.cname(cid)), w.pname(from)])
	if troops <= 0 and cids.is_empty():
		return _fail("옮길 것이 없다")
	var pf: Dictionary = w.provs[from]
	var pt: Dictionary = w.provs[to]
	if troops > 0:
		var t0 := int(pt.troops)
		pt.train = (t0 * float(pt.train) + troops * float(pf.train)) / float(t0 + troops)
		pt.troops = t0 + troops
		pf.troops = int(pf.troops) - troops
	for cid in cids:
		w.chars[cid].at = to
		if pf.governor == cid:
			pf.governor = ""
	if pt.governor == "" and not cids.is_empty():
		pt.governor = BattleCalc.best_governor(w, to, w.player)
	_use(w, cids)
	if not rush.is_empty():
		w.orders_left += 1             # 낌새가 뜬 땅으로 달려가는 첫 군사
		rush["rushed"] = true
	return {"ok": true, "msg": "%s %s 옮겼다" % [World.ro(w.pname(to)), "병사 %s명을" % Rules.fmt(troops) if troops > 0 else "장수를"]}


# ---------- 인재 ----------
## 떠돌던 인재 중 지금 나타날 수 있는 사람(때가 된 사람)
static func wanderers(w: World) -> Array:
	var out := []
	for cid in w.chars:
		var c: Dictionary = w.chars[cid]
		if c.status != "wander":
			continue
		var fr: Array = c.get("from", [])
		if fr.size() == 2 and w.now() < w.day(fr):
			continue
		out.append(cid)
	return out


static func search_chance(w: World, cid: String, pid: String) -> float:
	var c: Dictionary = w.chars[cid]
	var p := 0.35 + float(int(c["int"]) + int(c.cha)) / 400.0
	if w.provs.has(pid) and Rules.count(w.provs[pid], "inn") > 0:
		p += Rules.INN_SEARCH
	return clampf(p, 0.05, 0.95)


## 인재 찾기: 장수 한 명을 우리 땅으로 보내 숨은 사람(과 재물)을 찾는다. 장수는 그 땅에 머문다.
## 그 땅에 숨은 사람이 없으면 떠돌던 인재를 만나기도 한다(객사가 있으면 더 잘 된다).
static func search(w: World, cid: String, pid: String) -> Dictionary:
	if w.orders_left <= 0:
		return _fail("이번 달 할 일을 다 썼다")
	var e := _ready_char(w, cid)
	if e != "":
		return _fail(e)
	if not w.is_mine(pid):
		return _fail("우리 땅에서만 찾을 수 있다")
	if w.is_lord(cid):
		return _fail("왕이 직접 다니지는 않는다")
	var c: Dictionary = w.chars[cid]
	if c.at != pid:
		var old: String = c.at
		if w.provs[old].governor == cid:
			w.provs[old].governor = ""
		c.at = pid
		if w.provs[pid].governor == "":
			w.provs[pid].governor = cid
	_use(w, [cid])
	var hidden := []
	for hid in w.chars:
		if w.chars[hid].status == "hidden" and w.chars[hid].at == pid:
			hidden.append(hid)
	var p := search_chance(w, cid, pid)
	if not hidden.is_empty() and w.roll(p):
		var hid: String = w.pick(hidden)
		w.chars[hid].status = "free"
		var txt: String = w.scen.chars[hid].get("found", "")
		w.say("%s %s에서 %s 찾았다. %s" % [World.i_ga(c.name), w.pname(pid), World.eul(w.cname(hid)), txt], "good")
		return {"ok": true, "msg": "%s 찾았다" % World.eul(w.cname(hid)), "found": hid}
	var wd := wanderers(w)
	if hidden.is_empty() and not wd.is_empty() and w.roll(p * 0.8):
		var hid: String = w.pick(wd)
		w.chars[hid].status = "free"
		w.chars[hid].at = pid
		w.say("%s %s에서 떠돌던 %s 만났다." % [World.i_ga(c.name), w.pname(pid), World.eul(w.cname(hid))], "good")
		return {"ok": true, "msg": "%s 만났다" % World.eul(w.cname(hid)), "found": hid}
	if w.roll(0.3):
		var g := w.rand_i(SEARCH_GOLD.x, SEARCH_GOLD.y)
		w.factions[w.player].gold = w.gold() + g
		w.say("%s %s에서 숨은 재물 %d금을 찾았다." % [World.i_ga(c.name), w.pname(pid), g], "good")
		return {"ok": true, "msg": "재물 %d금" % g, "gold": g}
	w.say("%s %s 뒤졌으나 찾은 것이 없다." % [World.i_ga(c.name), World.eul(w.pname(pid))], "")
	return {"ok": true, "msg": "찾은 것이 없다"}


## 등용할 수 있는 사람: 우리 땅에 있는 재야(free)와 우리가 잡은 포로
static func recruitable(w: World) -> Array:
	var out := []
	for cid in w.chars:
		var c: Dictionary = w.chars[cid]
		if c.status == "free" and w.provs.has(c.at) and w.is_mine(c.at):
			out.append(cid)
		elif c.status == "captive" and c.captor == w.player:
			out.append(cid)
	return out


## 벗이 가면 가장 잘 통한다: 한신과 종리매, 장량과 항백, 이필과 낙갑(근거는 docs/history.md 16절).
## 매력 98인 유방이 가는 것(한신보다 36%p 높음)보다도 벗이 나아야 보내는 보람이 있다.
const BONDS := {"zhonglimei": "hanxin", "xiangbo": "zhangliang", "luojia": "libi", "libi": "luojia"}
const BOND_RECRUIT := 0.40


static func is_bond(cid: String, target: String) -> bool:
	return cid != "" and BONDS.get(target, "") == cid


## 재야의 무장 · 문관은 겨루어 얻는다(contest.gd): "duel" · "debate" · "". 벗이 가면 겨루지 않는다
static func contest(w: World, cid: String, target: String) -> String:
	return "" if is_bond(cid, target) else Contest.kind(w, target, "free")


static func recruit_chance(w: World, cid: String, target: String) -> float:
	var k := contest(w, cid, target)
	if k != "":
		return 0.02 if w.is_lord(cid) and w.chars_of(w.player).size() > 1 else Contest.odds(w, cid, target, k, Contest.read(w, target))
	var c: Dictionary = w.chars[cid]
	var t: Dictionary = w.chars[target]
	var lord: Dictionary = w.chars[w.lord(w.player)]
	var p := 0.40 + (float(c.cha) - 50.0) / 100.0 + (float(lord.cha) - 70.0) / 200.0
	if c.skill == "persuade":
		p += 0.15
	if w.flags.has("mourning"):
		p += 0.10
	# 의리가 아주 높은 적 장수는 옛 주군을 버리지 않는다(장한·계포)
	if t.orig != "" and t.orig != w.player and int(t.gi) >= 90:
		p -= 0.5
	if t.status == "captive":
		p += float(t.get("awed", 0.0))      # 크게 져서 잡힌 장수는 이긴 쪽을 다시 본다(battle_calc.gd의 FEATS)
		p -= maxf(0.0, float(t.gi) - 50.0) / 100.0
		if w.factions.has(t.orig) and w.factions[t.orig].lord == target:
			p -= 0.5
	else:
		p -= maxf(0.0, float(t.gi) - 70.0) / 200.0
		# 숨어 있다 찾아낸 사람·떠돌다 찾아온 사람은 쉽게 마음을 연다
		if w.scen.chars[target].has("found") or w.scen.chars[target].has("from"):
			p += 0.25
		if w.provs.has(t.at) and Rules.count(w.provs[t.at], "inn") > 0:
			p += Rules.INN_RECRUIT
	if c.at != t.at:
		p -= 0.10
	if is_bond(cid, target):
		p += BOND_RECRUIT
	p += Rules.sight_sum(w, "recruit")
	if w.provs.has(t.at) and w.is_mine(t.at):
		p += Rules.style_v(w, t.at, "recruit") + (0.08 if Rules.gov_way(w, t.at) == "호탕" else 0.0)
		p += 0.10 if t.status == "captive" and Rules.skill_at(w, t.at, "gentle") else 0.0
	if not w.old:
		p += 0.10 if Rules.has_skill_in(w, w.player, "seer") else 0.0
		p += 0.15 if t.orig != "" and w.chars_of(w.player).any(func(x): return w.chars[x].skill == "lineage" and w.chars[x].orig == t.orig) else 0.0
	return clampf(p, 0.02, 0.95)


## bout = 화면에서 이미 겨룬 끝(없으면 여기서 셈한다)
static func recruit(w: World, cid: String, target: String, bout := {}) -> Dictionary:
	if w.orders_left <= 0:
		return _fail("이번 달 할 일을 다 썼다")
	var e := _ready_char(w, cid)
	if e != "":
		return _fail(e)
	if not (target in recruitable(w)):
		return _fail("등용할 수 있는 사람이 아님")
	var p := recruit_chance(w, cid, target)
	var k := contest(w, cid, target)
	_use(w, [cid])
	var t: Dictionary = w.chars[target]
	if k != "":
		if bout.is_empty():
			bout = {"kind": k, "by": cid, "way": Contest.read(w, target), "win": w.roll(p)}
		Contest.settle(w, target, bout)
	if bout.win if k != "" else w.roll(p):
		var was_captive: bool = t.status == "captive"
		t.faction = w.player
		t.status = "active"
		t.captor = ""
		t.loyalty = clampi(55 + int(w.chars[w.lord(w.player)].cha) / 5 - (15 if was_captive else 0), 30, 90)
		if not w.is_mine(t.at):
			t.at = w.chars[cid].at
		w.stats.recruited += 1
		w.say("%s %s %s에 들었다." % [Contest.line(w, target, bout), World.i_ga(t.name), w.us()] if k != "" else
			"%s %s 설득했다. %s %s에 들었다." % [World.i_ga(w.cname(cid)), World.eul(t.name), World.i_ga(t.name), w.us()], "good")
		w.on_join(target)
		return {"ok": true, "msg": "등용했다", "joined": target}
	w.say(Contest.line(w, target, bout) + (" %s." % Contest.after(w, target, true) if int(t.get("tries", 0)) >= Contest.LAST else "") if k != "" else "%s %s 설득했으나 거절당했다." % [World.i_ga(w.cname(cid)), World.eul(t.name)], "")
	return {"ok": true, "msg": "거절당했다"}


## 포로: 풀어 주기·베기는 공짜(등용은 recruit)
static func release(w: World, target: String) -> Dictionary:
	var t: Dictionary = w.chars[target]
	if t.status != "captive" or t.captor != w.player:
		return _fail("우리가 잡은 포로가 아님")
	t.captor = ""
	Guests.note(w, "mercy")
	var home := Events.capital(w, t.faction) if t.faction != "" and w.alive(t.faction) else ""
	if home != "":
		t.status = "active"
		t.at = home
		t.loyalty = maxi(0, int(t.loyalty) - 10)
	else:
		t.status = "free"
		t.faction = ""
	for pid in w.provs_of(w.player):
		w.provs[pid].support = minf(100.0, float(w.provs[pid].support) + 1.0)
	w.say("%s 풀어 주었다. 사람들이 %s의 너그러움을 말한다." % [World.eul(t.name), Lords.title(w) if Lords.on(w) else "한왕"], "")
	return {"ok": true, "msg": "풀어 주었다"}


static func execute(w: World, target: String) -> Dictionary:
	var t: Dictionary = w.chars[target]
	if t.status != "captive" or t.captor != w.player:
		return _fail("우리가 잡은 포로가 아님")
	t.status = "dead"
	t.captor = ""
	Gifts.keepsake(w, target)
	for cid in w.chars_of(w.player):
		if int(w.chars[cid].gi) >= 90:
			w.chars[cid].loyalty = maxi(0, int(w.chars[cid].loyalty) - 1)
	w.say("%s 베었다." % World.eul(t.name), "")
	if w.factions.has(t.faction) and w.factions[t.faction].lord == target:
		BattleCalc.check_faction(w, t.faction)
	return {"ok": true, "msg": "베었다"}


## 상 주기: 한 사람에 100금, 한 달에 한 번. 할 일을 쓰지 않는다(12/23 운영자: 포상으로 턴을 낭비하는 것은 합리적이지 않다).
static func can_reward(w: World, target: String) -> String:
	if not w.active(target) or w.chars[target].faction != w.player or w.is_lord(target):
		return "상을 줄 수 없는 사람"
	if int(w.chars[target].get("rewarded", 0)) == w.now():
		return "이번 달에 이미 받았다"
	if int(w.chars[target].loyalty) >= 100:
		return "충성이 가득하다"
	if w.gold() < Rules.REWARD_GOLD:
		return "돈이 모자란다(%d금)" % Rules.REWARD_GOLD
	return ""


static func reward_gain(w: World, target: String) -> int:
	var l := int(w.chars[target].loyalty)
	return mini(100 - l, int(round(15.0 * (1.0 - float(l) / 110.0))) + 2)


## 여러 사람에게 한꺼번에. 돈이 모자라면 앞사람부터 준다.
static func reward(w: World, targets: Array) -> Dictionary:
	var got := []
	var sum := 0
	for t in targets:
		if can_reward(w, t) != "":
			continue
		var c: Dictionary = w.chars[t]
		var add := reward_gain(w, t)
		w.factions[w.player].gold = w.gold() - Rules.REWARD_GOLD
		c.loyalty = int(c.loyalty) + add
		c.rewarded = w.now()
		sum += add
		got.append(t)
	if got.is_empty():
		return _fail(can_reward(w, targets[0]) if not targets.is_empty() else "받을 사람을 골라야 한다")
	var names := got.slice(0, 3).map(func(x): return w.cname(x))
	var who := "·".join(PackedStringArray(names)) + (" 등 %d명" % got.size() if got.size() > 3 else "")
	w.say("%s에게 상을 내렸다. (돈 −%d · 충성 +%d%s)" % [who, Rules.REWARD_GOLD * got.size(), sum if got.size() == 1 else int(round(float(sum) / got.size())), "" if got.size() == 1 else "쯤"], "")
	return {"ok": true, "msg": "%d명에게 상을 내렸다" % got.size() if got.size() > 1 else "%s 충성 +%d" % [w.cname(got[0]), sum], "got": got}


# ---------- 곡식 사고팔기: 할 일을 쓰지 않는다 ----------
## n > 0이면 n석을 사고, n < 0이면 판다(1,000석 단위)
static func can_trade(w: World, n: int) -> String:
	if n == 0:
		return "얼마나 할지 골라야 한다"
	if absi(n) > Rules.trade_left(w):
		return "이번 달에 사고팔 수 있는 양을 넘는다(남은 양 %s석)" % Rules.fmt(Rules.trade_left(w))
	if n > 0 and w.gold() < Rules.grain_cost(w, n):
		return "돈이 모자란다(%d금)" % Rules.grain_cost(w, n)
	if n < 0 and w.grain() < -n:
		return "곡식이 모자란다"
	return ""


static func trade_grain(w: World, n: int) -> Dictionary:
	var why := can_trade(w, n)
	if why != "":
		return _fail(why)
	var f: Dictionary = w.factions[w.player]
	var used := int(w.trade.n) if int(w.trade.t) == w.now() else 0
	var gold := 0
	if n > 0:
		gold = Rules.grain_cost(w, n)
		f.gold = w.gold() - gold
		f.grain = w.grain() + n
		w.say("곡식 %s석을 샀다. (돈 −%d)" % [Rules.fmt(n), gold], "")
	else:
		gold = Rules.grain_worth(w, -n)
		f.gold = w.gold() + gold
		f.grain = w.grain() + n
		w.say("곡식 %s석을 팔았다. (돈 +%d)" % [Rules.fmt(-n), gold], "")
	w.trade = {"t": w.now(), "n": used + absi(n)}
	return {"ok": true, "msg": "곡식 %s석을 %s (돈 %s%d)" % [Rules.fmt(absi(n)), "샀다" if n > 0 else "팔았다", "−" if n > 0 else "+", gold]}


# ---------- 계략 ----------
static func scheme_cost(w: World, kind: String, target: String = "") -> int:
	if kind == "envoy" and target != "":
		return Lords.envoy_cost(w, target)
	var n := int(w.scen.get("schemes", {}).get(kind, {}).get("cost", 100))
	if kind == "counter" and target != "" and Plots.agent(w, Plots.faction_of_target(w, target)):
		n /= 2
	return n


## 그 계략에서 보는 능력
static func scheme_stat(kind: String) -> String:
	return {"supply": "str", "song": "cha", "lure": "cha", "envoy": "cha"}.get(kind, "int")


## 그 계략에 도움이 되는 특기
static func scheme_skill(kind: String, sk: String) -> bool:
	return sk in {"discord": ["divine", "discord"], "lure": ["persuade"], "counter": ["divine", "discord"], "rumor": ["divine"], "supply": ["cavalry", "raider"],
		"beacon": ["divine", "persuade"], "envoy": ["persuade"],
		"north": ["divine", "persuade"], "plank": ["divine"], "flood": ["divine"]}.get(kind, [])


## 계략의 성공 가능성(화면 표시와 판정에 같이 씀). 하비의 이교를 쥐면 어느 계략이나 조금 더 잘 통한다
static func scheme_chance(w: World, kind: String, cid: String, target: String) -> float:
	var p := _scheme_base(w, kind, cid, target)
	var more := Rules.sight_sum(w, "scheme") + Court.boon(w, w.player, "advisor")
	if not w.old:
		more += 0.06 if Rules.has_skill_in(w, w.player, "omen") else 0.0
		more -= 0.10 if Rules.gov_way(w, w.chars[cid].at) == "곧음" else 0.0
		more += 0.20 if kind == "song" and Rules.has_skill_in(w, w.player, "music") else 0.0
	return clampf(p + more, 0.02, maxf(p, 0.97)) if p > 0.0 and not is_zero_approx(more) and p < 1.0 else p


static func _scheme_base(w: World, kind: String, cid: String, target: String) -> float:
	var c: Dictionary = w.chars[cid]
	var ci := float(c["int"])
	var bonus := 0.2 if c.skill == "divine" else 0.0
	if kind in ["discord", "rumor", "lure"] and Plots.agent(w, Plots.faction_of_target(w, target)):
		bonus += Plots.AGENT_BONUS
	if kind in ["discord", "rumor"] and w.flags.has("qin_ghosts") and Plots.faction_of_target(w, target) == "yong":
		bonus += 0.1
	match kind:
		"counter", "supply", "song", "bait", "north", "beacon":
			return Plots.chance(w, kind, c, target)
		"envoy":
			return Lords.envoy_chance(w, cid, target)
		"discord":
			var t: Dictionary = w.chars[target]
			bonus += 0.3 if c.skill == "discord" else 0.0
			return clampf(0.35 + (ci - float(t["int"])) / 150.0 + bonus, 0.05, 0.95)
		"rumor":
			var gid: String = w.provs[target].governor
			var gi := float(w.chars[gid]["int"]) if gid != "" and w.chars.has(gid) else 40.0
			return clampf(0.5 + (ci - gi) / 150.0 + bonus * 0.75, 0.05, 0.95)
		"lure":
			var t: Dictionary = w.chars[target]
			var p := (70.0 - float(t.loyalty)) / 70.0 * (0.6 + (float(c.cha) - 50.0) / 100.0)
			p += 0.15 if c.skill == "persuade" else 0.0
			p += 0.10 if w.flags.has("mourning") else 0.0
			p += Plots.AGENT_BONUS * 0.6 if Plots.agent(w, t.faction) else 0.0
			return clampf(p, 0.02, 0.9)
		"plank":
			return clampf(0.75 + (ci - 80.0) / 100.0 + bonus, 0.3, 0.97)
		"bluff":
			return 1.0
		"flood":
			return clampf(0.7 + (ci - 70.0) / 100.0 + bonus * 0.5, 0.3, 0.97)
	return 0.0


## 그 계략을 지금 쓸 수 있는가(대상 확인 포함)
static func can_scheme(w: World, kind: String, cid: String, target: String) -> String:
	if not w.scen.get("schemes", {}).has(kind):
		return "이 시나리오에는 없는 계략"
	if w.orders_left <= 0:
		return "이번 달 할 일을 다 썼다"
	var e := _ready_char(w, cid)
	if e != "":
		return e
	if w.gold() < scheme_cost(w, kind, target):
		return "돈이 모자란다(%d금)" % scheme_cost(w, kind, target)
	match kind:
		"counter", "supply", "song", "bait", "north", "beacon":
			return Plots.can(w, kind, target)
		"envoy":
			return Lords.envoy_why(w, target)
		"discord", "lure":
			if not w.active(target) or w.chars[target].faction == w.player or w.chars[target].faction == "":
				return "적 장수를 골라야 한다"
			if w.is_lord(target):
				return "군주에게는 쓸 수 없다"
			if kind == "lure" and int(w.chars[target].loyalty) >= 70:
				return "충성이 높아 넘어오지 않는다(70 아래만)"
			if not _near_me(w, w.chars[target].at) and w.chars[target].faction != "chu":
				return "우리 땅에 닿은 곳의 장수만"
		"rumor":
			if not w.provs.has(target) or w.is_mine(target) or w.provs[target].offmap:
				return "적 땅을 골라야 한다"
			if not _near_me(w, target):
				return "우리 땅에 닿은 곳만"
		"plank":
			if not w.flags.has("plank_burned"):
				return "잔도가 끊기지 않았다"
			if not w.flags.has("plan_chencang"):
				return "아직 계책이 없다(대장군의 계책 뒤)"
			if w.flags.has("plank_ruse"):
				return "이미 하는 중"
			if not w.provs.has("chencang") or w.is_mine("chencang"):
				return "진창을 이미 얻었다"
		"bluff":
			if not w.is_mine(target):
				return "우리 땅을 골라야 한다"
			if Plots.baited(w, target):
				return "군사를 숨기고 기다리는 중이다"
		"flood":
			if not w.provs.has(target) or w.is_mine(target) or not w.provs[target].riverside:
				return "강가의 적 성만"
			if w.flags.has("flooded_" + target):
				return "이미 한 번 물에 잠겼다"
			if not _near_by_land(w, target):
				return "그 성 곁의 들판%s을 먼저 얻어야 한다" % ("(호치·함양 같은 곳)" if target == "feiqiu" else "")
			for s in w.schemes:
				if s.kind == "flood" and s.target == target:
					return "이미 둑을 쌓는 중"
	return ""


## 들길·강길로 닿은 우리 땅이 있는가(잔도·옛길·산길 너머에서는 둑을 쌓을 수 없다)
static func _near_by_land(w: World, pid: String) -> bool:
	for q in w.neighbors(pid):
		if w.is_mine(q) and w.road(pid, q).get("kind", "") in ["plain", "river", "ford"]:
			return true
	return false


static func _near_me(w: World, pid: String) -> bool:
	if not w.provs.has(pid):
		return false
	for q in w.neighbors(pid):
		if w.is_mine(q):
			return true
	return false


static func scheme(w: World, kind: String, cid: String, target: String = "") -> Dictionary:
	var why := can_scheme(w, kind, cid, target)
	if why != "":
		return _fail(why)
	var p := scheme_chance(w, kind, cid, target)
	w.factions[w.player].gold = w.gold() - scheme_cost(w, kind, target)
	_use(w, [cid])
	var c: Dictionary = w.chars[cid]
	var name: String = w.scen.schemes[kind].name
	w.stats["s_" + kind] = int(w.stats.get("s_" + kind, 0)) + 1
	if not w.roll(p):
		w.stats.schemes_fail += 1
		w.say("%s 빈손으로 돌아왔다. %s 화친을 받아들이지 않았다." % [World.i_ga(c.name), World.eun(w.fname(target))] if kind == "envoy" else "계략 「%s」 — %s 꾀가 들통났다." % [name, c.name + "의"], "lose")
		if kind in ["discord", "lure"]:
			var t: Dictionary = w.chars[target]
			t.loyalty = mini(100, int(t.loyalty) + 5)
		Plots.fail(w, kind, cid, target)
		return {"ok": true, "msg": "실패", "success": false}
	w.stats.schemes_ok += 1
	match kind:
		"counter", "supply", "song", "bait", "north", "beacon":
			Plots.succeed(w, kind, cid, target, name)
		"envoy":
			Lords.envoy(w, cid, target)
		"discord":
			var t: Dictionary = w.chars[target]
			var d := w.rand_i(10, 25)
			t.loyalty = maxi(0, int(t.loyalty) - d)
			w.say("계략 「이간」 — %s 주군을 의심하기 시작했다. (충성 −%d → %d)" % [World.i_ga(t.name), d, int(t.loyalty)], "good")
		"rumor":
			var pr: Dictionary = w.provs[target]
			var d := float(w.rand_i(10, 20))
			if w.flags.has("sanqin_hatred") and Rules.is_sanqin(target):
				d *= 1.5
			pr.support = maxf(0.0, float(pr.support) - d)
			var msg := "계략 「유언비어」 — %s 민심이 흔들린다. (민심 −%d)" % [w.pname(target) + "의", int(d)]
			# 민심이 바닥이면 들고일어난다(한 땅에 석 달에 한 번)
			if float(pr.support) < 10.0 and w.now() - int(pr.get("revolt", -9999)) >= 3:
				pr.revolt = w.now()
				var lost := int(int(pr.troops) * 0.10)
				pr.troops = int(pr.troops) - lost
				pr.train = maxf(0.0, float(pr.train) - 8.0)
				msg += " 백성이 들고일어나 병사 %s명이 흩어졌다!" % Rules.fmt(lost)
			w.say(msg, "good")
		"lure":
			_lure(w, cid, target)
		"plank":
			w.flags["plank_ruse"] = true
			w.schemes.append({"kind": "plank_ruse", "target": "feiqiu", "left": 2, "by": cid})
			w.say("계략 「명수잔도」 — 군사들이 요란하게 잔도를 고친다. 장한의 눈이 잔도 쪽으로 쏠린다. 두 달 안에 옛길로 진창을 치면 기습이 된다.", "good")
		"bluff":
			w.schemes.append({"kind": "bluff", "target": target, "left": 3, "by": cid})
			w.say("계략 「허장성세」 — %s에 깃발과 북을 늘어놓았다. 석 달 동안 적이 쉽게 덤비지 못한다." % w.pname(target), "good")
		"flood":
			var months := 2 if int(c["int"]) >= 90 else 3
			w.schemes.append({"kind": "flood", "target": target, "left": months, "by": cid})
			w.say("계략 「수공」 — %s 곁의 강을 막아 둑을 쌓기 시작했다. %d달 뒤 터뜨린다." % [w.pname(target), months], "good")
	return {"ok": true, "msg": "성공", "success": true}


## 회유 성공: 장수가 넘어온다. 마음이 다 떠난 태수라야 땅째로 넘어오기도 한다.
const CITY_LOYAL := 35
const CITY_ODDS := 0.25

static func _lure(w: World, cid: String, target: String) -> void:
	var t: Dictionary = w.chars[target]
	var pid: String = t.at
	var old: String = t.faction
	var p: Dictionary = w.provs[pid]
	if p.governor == target and p.owner == old and w.chars_at(pid, old).size() <= 2 and int(t.loyalty) < CITY_LOYAL and w.roll(CITY_ODDS):
		for other in w.chars_at(pid, old):
			if other != target:
				var back := BattleCalc.retreat_target(w, pid, old)
				if back != "":
					w.chars[other].at = back
				else:
					w.chars[other].status = "free"
					w.chars[other].faction = ""
		BattleCalc.change_owner(w, pid, w.player)
		t.faction = w.player
		t.loyalty = 55
		w.chu = clampi(w.chu + BattleCalc.chu_gain(pid), 0, 100)
		if old == "yong":
			w.flags["yong_beaten"] = true
			w.flags["_at_yong_beaten"] = w.now()
		w.say("계략 「회유」 — %s %s 들고 넘어왔다!" % [World.i_ga(t.name), World.eul(w.pname(pid))], "win")
		BattleCalc.check_faction(w, old)
	else:
		t.faction = w.player
		t.loyalty = 55
		var near := ""
		for q in w.neighbors(pid):
			if w.is_mine(q):
				near = q
				break
		t.at = near if near != "" else Events.capital(w, w.player)
		if p.governor == target:
			p.governor = BattleCalc.best_governor(w, pid, old)
		w.say("계략 「회유」 — %s 몰래 빠져나와 %s에 들었다." % [World.i_ga(t.name), w.us()], "good")
	w.stats.recruited += 1
	w.on_join(target)
