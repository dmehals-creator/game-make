## 컴퓨터 세력: 시설을 짓고, 위협받는 곳에서 징병하고 병사를 모으고, 이길 만하면 친다.
## 초는 땅을 다스리지 않고 두 가지만 한다: 경계가 60을 넘으면 범증의 첩자, 85를 넘으면 항우의 군대(events.gd가 만듦).
class_name AI
extends RefCounted

## 이만큼 힘이 앞서야 친다(지킬 땅이 있는 세력은 조심스럽다)
const ATTACK_NEED := {"chu": 1.5, "defensive": 1.8, "neutral": 2.2, "strong": 1.35, "still": 99.0}
const CHU_ARMY_MONTHS := 8
## 새로 등을 돌린 나라와, 막 형양에 선 때: 이만큼은 우리 땅을 치지 않는다(앞줄을 다시 세울 틈. 초는 빼고)
const CALM := 2
## 싸우는 나라가 한 달에 모으는 군사: 땅이 받쳐 줄 수의 이만큼 · 이만큼 차면 그만 · 천 명에 드는 금
const LEVY := [0.018, 0.024, 0.030]     # 쉬움 · 보통 · 어려움
const LEVY_TOP := 0.7
const LEVY_GOLD := 60
## 짓고 나서도 이만큼은 남긴다(징병·상 주기 몫)
const AI_KEEP_GOLD := 250


static func run_all(w: World) -> void:
	# 패왕이 가장 먼저 움직인다: 화면에 보여 준 '다음 걸음'이 그대로 일어나도록(hegemon.gd)
	if Hegemon.on(w):
		Hegemon.act(w)
	var seen := []                      # 이번 달에 우리 땅을 노리는 나라들(raids.gd)
	for fid in w.factions.keys():
		if fid == w.player or not w.alive(fid):
			continue
		var kind: String = w.factions[fid].ai
		if w.provs_of(fid).is_empty():
			continue
		if kind == "chu":
			# 유방의 판: 패왕의 본군(hegemon.gd)과 따로 변방의 초나라 장수들도 온다. 본군이 이번 달에 치러 나섰으면 쉰다
			if not w.old and not Lords.on(w) and w.incoming.is_empty():
				_toward_us(w, fid, seen)
			continue
		Garrison.month(w, fid)
		_governors(w, fid)
		_levy(w, fid)
		_build(w, fid)
		if fid == "yong":
			_ruse(w)
		_reinforce(w, fid)
		var need := float(ATTACK_NEED.get(kind, 2.0))
		if w.old:
			_attack(w, fid, need)
		else:
			# 우리 땅은 한 달 앞서 노리고, 때가 되면 친다. 우리를 치러 떠나는 달에는 다른 나라를 치지 않는다
			if not _toward_us(w, fid, seen):
				_attack(w, fid, need)
		_upkeep(w, fid)
	_chu(w)
	Raids.settle(w, seen)


## 우리 땅 쪽의 한 달: 때가 된 노림이면 떠나고(참), 아니면 새로 노릴 데를 살핀다
static func _toward_us(w: World, fid: String, seen: Array) -> bool:
	var a := Raids.ripen(w, fid)
	if not a.is_empty():
		Raids.depart(w, a)
		w.incoming.append(a)
		w.say("%s군 %s명이 %s 쳐들어온다!" % [w.fname(fid), Rules.fmt(int(a.troops)), World.eul(w.pname(a.to))], "warn")
		return true
	var o := Raids.scout(w, fid, float(ATTACK_NEED.get(w.factions[fid].ai, 2.0)))
	if not o.is_empty():
		seen.append(o)
	else:
		Raids.muster(w, fid)
	return false


## 그 땅이 받는 위협: 싸우는 세력의 이웃 땅 병사(옛길은 반만 — 장한은 옛길을 얕본다)
static func threat(w: World, pid: String, fid: String) -> float:
	var t := 0.0
	for q in w.neighbors(pid):
		var o: String = w.provs[q].owner
		if o != fid and w.at_war(fid, o) and not w.provs[q].offmap:
			var k: String = w.road(pid, q).get("kind", "plain")
			t += float(w.provs[q].troops) * (0.5 if k == "old" else 1.0)
	# 명수잔도에 속은 옹은 끊긴 잔도 너머 남정의 군사를 폐구에 대한 위협으로 본다
	if fid == "yong" and pid == "feiqiu" and w.flags.has("plank_ruse") and w.is_mine("nanzheng"):
		t += float(w.provs["nanzheng"].troops) * 1.5
	return t


static func _governors(w: World, fid: String) -> void:
	for pid in w.provs_of(fid):
		var p: Dictionary = w.provs[pid]
		var g: String = p.governor
		if g == "" or not w.active(g) or w.chars[g].at != pid or w.chars[g].faction != fid or Plots.shut(w, g):
			p.governor = BattleCalc.best_governor(w, pid, fid)


## 위협받는 땅은 징병하고(병영이 없는 땅만, 한 달에 한 번), 돈이 남으면 빈 칸에 시설을 짓는다.
## 적은 병영을 새로 짓지 않는다(처음부터 있는 것만) — 병사는 징병으로, 시설은 살림과 성벽으로.
static func _build(w: World, fid: String) -> void:
	var f: Dictionary = w.factions[fid]
	for pid in w.provs_of(fid):
		var p: Dictionary = w.provs[pid]
		if p.offmap:
			continue
		var th := threat(w, pid, fid)
		if th > float(p.troops) * 0.9 and float(p.support) > 30.0 and Rules.count(p, "barracks") == 0 \
				and int(f.gold) > Rules.draft_price(Rules.draft_amount(w, pid)) + 50:
			Rules.do_draft(w, pid)
		if not p.project.is_empty() or Rules.free_slots(p) <= 0:
			continue
		var want := "farm" if Rules.count(p, "farm") <= Rules.count(p, "market") else "market"
		if th > float(p.troops) * 0.5 and Rules.count(p, "wall") == 0 and float(p.wall) < 70.0:
			want = "wall"
		var cost := int(Rules.fac(w, want).get("cost", 9999))
		if int(f.gold) - cost < AI_KEEP_GOLD:
			continue
		f.gold = int(f.gold) - cost
		p.project = {"kind": want, "left": int(Rules.fac(w, want).get("months", 1))}


## 싸우는 나라는 쌓인 금으로 달마다 군사를 모은다(M4-9, 임금들의 판). 우리보다 작은 나라만, 사람이 받쳐 줄 만큼까지만, 가장 위협받는 성에
static func _levy(w: World, fid: String) -> void:
	var f: Dictionary = w.factions[fid]
	if not Lords.on(w) or not Raids.behind(w, fid) or not (f.war as Array).any(func(x): return w.alive(x)):
		return
	var cap := Rules.host_cap(w, fid)
	if w.troops_of(fid) >= cap * LEVY_TOP:
		return
	var n := clampi(int(cap * LEVY[clampi(World.level, 0, 2)]), 300, 1500) / 100 * 100
	var cost := n * LEVY_GOLD / 1000
	if int(f.gold) < cost + AI_KEEP_GOLD:
		return
	var at := ""
	var most := -1.0
	for pid in w.provs_of(fid):
		if w.provs[pid].offmap or float(w.provs[pid].support) < 20.0:
			continue
		var th := threat(w, pid, fid) - float(w.provs[pid].troops) * 0.5
		if at == "" or th > most:
			most = th
			at = pid
	if at == "":
		return
	f.gold = int(f.gold) - cost
	var p: Dictionary = w.provs[at]
	var t := int(p.troops)
	p.train = (t * float(p.train) + n * Rules.RECRUIT_TRAIN) / float(t + n)
	p.troops = t + n


## 명수잔도에 속으면 진창의 군사를 폐구로 옮긴다(한 번)
static func _ruse(w: World) -> void:
	if not w.flags.has("plank_ruse") or w.flags.has("ruse_moved"):
		return
	if w.owner("chencang") != "yong" or w.owner("feiqiu") != "yong":
		return
	var c: Dictionary = w.provs["chencang"]
	var n := int(int(c.troops) * 0.7)
	c.troops = int(c.troops) - n
	w.provs["feiqiu"].troops = int(w.provs["feiqiu"].troops) + n
	w.flags["ruse_moved"] = true
	w.say("첩자의 보고: 장한이 잔도 쪽을 막으려고 진창의 군사 %s명을 폐구로 옮겼다." % Rules.fmt(n), "good")


## 남는 병사를 이웃한 자기 땅 중 가장 모자란 곳으로
static func _reinforce(w: World, fid: String) -> void:
	for pid in w.provs_of(fid):
		var p: Dictionary = w.provs[pid]
		if p.offmap:
			continue
		var keep := int(threat(w, pid, fid) * 1.1) + 2000
		var spare := int(p.troops) - keep
		if spare < 1500:
			continue
		var best := ""
		var bd := 0.0
		for q in w.neighbors(pid):
			if w.provs[q].owner != fid or w.provs[q].offmap:
				continue
			var d := threat(w, q, fid) * 1.1 + 2000.0 - float(w.provs[q].troops)
			if d > bd:
				bd = d
				best = q
		if best == "":
			continue
		var n := mini(int(spare * 0.6), int(bd))
		if n < 1000:
			continue
		var pq: Dictionary = w.provs[best]
		var t0 := int(pq.troops)
		pq.train = (t0 * float(pq.train) + n * float(p.train)) / float(t0 + n)
		pq.troops = t0 + n
		p.troops = int(p.troops) - n


## 아직 군사를 모으는 중인가: 새로 맞선 나라와, 형양의 막이 막 열린 때
static func gathering(w: World, fid: String) -> bool:
	if w.old or (fid == Hegemon.CHU and not Lords.on(w)):
		return false
	return w.now() < maxi(int(w.flags.get("war_" + fid, Plots.NEVER)), int(w.flags.get("act3", Plots.NEVER))) + CALM


static func _bluffed(w: World, pid: String) -> bool:
	for s in w.schemes:
		if s.kind == "bluff" and s.target == pid:
			return true
	return false


## 이길 만한 곳 하나를 친다(한 달에 한 번). 우리 땅은 raids.gd가 맡는다(옛 지도의 판만 여기서 w.incoming에 쌓는다).
static func _attack(w: World, fid: String, need: float) -> void:
	if Plots.fooled(w, fid) or (fid == Hegemon.CHU and Hegemon.quiet(w)):
		return
	var best := {}
	var bscore := 0.0
	var calm := gathering(w, fid)
	for pid in w.provs_of(fid):
		var p: Dictionary = w.provs[pid]
		if int(p.troops) < 4000 or p.offmap or Plots.cut_off(w, pid):
			continue
		# 항우와 그 곁의 장수는 본군만 이끈다(성을 지키던 군사를 데리고 나서지 않는다)
		var own: Array = w.chu_army.chars if Hegemon.on(w) and fid == Hegemon.CHU else []
		var cs := w.chars_at(pid, fid).filter(func(x): return not Plots.shut(w, x) and not x in own)
		cs.sort_custom(func(a, b): return BattleCalc.lead(w.chars[a]) > BattleCalc.lead(w.chars[b]))
		var leader: String = cs[0] if not cs.is_empty() else ""
		var lieuts := cs.slice(1, 1 + BattleCalc.MAX_LIEUTS)
		for q in w.neighbors(pid):
			var o: String = w.provs[q].owner
			if o == fid or not w.at_war(fid, o) or w.provs[q].offmap or _bluffed(w, q) or (o == w.player and (calm or not w.old)):
				continue
			var send := int(int(p.troops) * 0.7)
			var a := {"faction": fid, "from": pid, "to": q, "troops": send, "train": float(p.train), "leader": leader,
				"lieuts": lieuts, "road": w.road(pid, q).get("kind", ""), "surprise": false}
			var att := BattleCalc.attacker_side(w, a)
			var def := BattleCalc.defender_side(w, q)
			var ratio := BattleCalc.power(w, att, float(send)) / maxf(BattleCalc.power(w, def, float(def.troops)), 1.0)
			# 남은 병사로 자기 땅을 지킬 수 있어야
			if float(int(p.troops) - send) < threat(w, pid, fid) * 0.5 and q != w.player:
				ratio *= 0.8
			# 비어 보이는 땅은 만만해 보인다(유인과 매복)
			if Plots.baited(w, q):
				ratio *= Plots.BAIT_PULL
				a["trapped"] = true
			if ratio > need and ratio > bscore:
				bscore = ratio
				best = a
	if best.is_empty():
		return
	w.provs[best.from].troops = int(w.provs[best.from].troops) - int(best.troops)
	if w.provs[best.to].owner == w.player:
		w.incoming.append(best)
		w.say("%s군 %s명이 %s 쳐들어온다!" % [w.fname(fid), Rules.fmt(int(best.troops)), World.eul(w.pname(best.to))], "warn")
	else:
		BattleCalc.resolve(w, best)


## 충성이 낮은 장수에게 상을 준다(한 달에 한 명)
static func _upkeep(w: World, fid: String) -> void:
	var f: Dictionary = w.factions[fid]
	if int(f.gold) < 300:
		return
	var low := ""
	var lv := 50
	for cid in w.chars_of(fid):
		if not w.is_lord(cid) and int(w.chars[cid].loyalty) < lv:
			lv = int(w.chars[cid].loyalty)
			low = cid
	if low != "":
		f.gold = int(f.gold) - 100
		w.chars[low].loyalty = mini(100, int(w.chars[low].loyalty) + 10)


# ---------- 초 ----------
static func _chu(w: World) -> void:
	if not w.alive("chu") or w.player == "chu":
		return
	# 범증의 첩자: 야심 있는 우리 장수의 마음을 흔든다
	if w.chu >= 60 and w.roll(0.5):
		var cands := []
		for cid in w.chars_of(w.player):
			var c: Dictionary = w.chars[cid]
			if not w.is_lord(cid) and not World.steadfast(c) and int(c.loyalty) < 85 and int(c.amb) >= 40:
				cands.append(cid)
		var t = w.pick(cands)
		if t != null:
			var d := w.rand_i(3, 8)
			w.chars[t].loyalty = maxi(0, int(w.chars[t].loyalty) - d)
			w.say("초의 첩자가 %s 곁을 맴돈다는 소문이 돈다." % w.cname(t), "omen")
	if w.chu_army.is_empty() or Hegemon.on(w):
		return
	var army: Dictionary = w.chu_army
	army.months = int(army.months) + 1
	if int(army.months) > CHU_ARMY_MONTHS or int(army.troops) < 8000:
		var home := Events.capital(w, "chu")
		for cid in army.chars:
			if w.active(cid) and w.chars[cid].faction == "chu" and home != "":      # 그사이 우리에게 든 장수는 그대로 둔다
				w.chars[cid].at = home
		w.chu_army = {}
		w.chu = mini(w.chu, 60)
		w.say("항우가 군사를 돌려 동쪽으로 돌아갔다.", "good")
		return
	var step := chu_next(w, army.at)
	if step == "":
		return
	var cs: Array = army.chars.filter(func(x): return w.active(x) and w.chars[x].faction == "chu" and not Plots.shut(w, x))
	if w.is_mine(step):
		var a := {"faction": "chu", "from": "", "to": step, "troops": int(army.troops), "train": float(army.train),
			"leader": cs[0] if not cs.is_empty() else "", "lieuts": cs.slice(1, 1 + BattleCalc.MAX_LIEUTS),
			"road": w.road(army.at, step).get("kind", ""), "surprise": false, "chu_army": true, "trapped": Plots.baited(w, step)}
		w.incoming.append(a)
		w.say("항우의 군대 %s명이 %s 덮친다!" % [Rules.fmt(int(army.troops)), World.eul(w.pname(step))], "warn")
	else:
		army.at = step
		for cid in cs:
			w.chars[cid].at = step
		w.say("항우의 군대가 %s에 이르렀다." % w.pname(step), "omen")


## 초군이 다음에 갈 땅: 가장 가까운 우리 땅으로 가는 길의 첫걸음
static func chu_next(w: World, from: String) -> String:
	var prev := {from: ""}
	var q := [from]
	while not q.is_empty():
		var cur: String = q.pop_front()
		if cur != from and w.is_mine(cur):
			var step := cur
			while prev[step] != from:
				step = prev[step]
			return step
		for n in w.neighbors(cur):
			if not prev.has(n):
				prev[n] = cur
				q.append(n)
	return ""
