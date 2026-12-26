## 패왕의 군대: 항우가 몸소 이끄는 초의 본군이 지도 위를 돌아다니는 규칙(시나리오 자료에 "hegemon"이 있을 때만).
## - 끌림: 땅마다 항우를 부르는 힘. 빼앗고 싶은 땅 · 유방이 있는 곳 · 빼앗긴 초나라 땅 · 뒤를 친 팽월 — 가장 센 곳으로 간다.
##   주사위를 쓰지 않는다. 화면이 보여 준 '패왕의 다음 걸음'은 달을 넘기면 그대로 일어난다(tests/strategy_sim.gd가 확인).
## - 지침(0~100): 걷고 싸우고 양식이 끊길수록 쌓인다. 높을수록 힘이 빠지고(vigor) 병사가 흩어진다.
##   쉬면 풀리지만 밑지침(floor_of) 아래로는 내려가지 않는다 — 범증이 떠나고 조와 제를 잃을수록 밑지침이 오른다.
## - 유격(raid): 팽월이 항우의 뒤를 친다. 할 일을 쓰지 않고, 그 땅의 끌림이 크게 솟는다. 자주 쓰면 덜 속는다.
## 근거는 docs/history.md 23절, 숫자의 뜻은 docs/design.md 0-5절. 상태는 w.chu_army 한 벌에 들어 저장된다:
##   {at, troops, train, chars, months, home, max, tired, stay, did, pulls:[{to, n, left, why, kind}], last:{to, win, t}, raids:[달…], cut}
class_name Hegemon
extends RefCounted

const CHU := "chu"
const MOVE := 2                 # 한 달에 싸우지 않는 땅을 지나는 걸음
const NEED := 30.0              # 끌림이 이만큼은 되어야 몸소 나선다
const FAR := 5.0                # 한 걸음 멀 때마다 끌림이 준다
const BREAK := 1.5              # 싸우는 땅을 뚫고 지나야 하면 그만큼 더 멀게 친다
const SET_OUT := 6.0            # 이미 나선 길은 쉽게 바꾸지 않는다
const LOST := 50.0              # 빼앗긴 초나라 땅
const LOST_HOME := 75.0         # 빼앗긴 도읍
const BEATEN := 14.0            # 방금 물러난 성은 석 달에 걸쳐 다시 만만해진다
const RAID := 60.0              # 팽월이 뒤를 친 땅
const RAID_FADE := 10.0         # 한 달 지날 때마다 식는다
const RAID_WORN := 9.0          # 한 해 안에 거듭 쓸 때마다 덜 속는다
const RAID_CD := 3              # 팽월이 군사를 다시 모으는 달
const RAID_STRONG := 0.08       # 노관이 데려간 군사가 있으면 적병을 더 흩뜨린다
const FAN_DAMP := 8.0           # 범증이 곁에서 말리는 만큼 덜 돌아선다
const LIE := 56.0               # 거짓 봉화를 믿었을 때 그 땅의 끌림
const LIE_WORN := 0.35          # 한 번 헛걸음한 뒤 여섯 달은 덜 속는다
const LIE_MEMORY := 6
const EDGE := 14.0              # 우리 성이 얼마나 단단해 보이는가(힘의 배수에서)
const EDGE_MIN := -26.0
const EDGE_MAX := 14.0
const BLUFF := 14.0             # 허장성세를 편 성은 단단해 보인다
const BAIT := 16.0              # 유인과 매복: 비어 보인다(범증이 곁에 있으면 속지 않는다)
const RAID_TROOPS := 0.12
const RAID_GRAIN := 3000
const TIRED_STEP := 4.0
const TIRED_WIN := 5.0
const TIRED_LOSS := 10.0
const TIRED_FACE := 5.0              # 직접 싸움에 몸소 나섰다가 물러났을 때(이기고 지는 것과 따로)
const TIRED_CUT := 8.0
const TIRED_WINTER := 2.0
const WEAR := [1.4, 1.0, 0.85]  # 난이도마다 지침이 쌓이는 빠르기(쉬움 · 보통 · 어려움)
const REST_HOME := 7.0
const REST_CITY := 4.0
const HOME_FROM := 40.0         # 지침이 이보다 높아지면 도읍 생각이 난다
const HOME_TIRED := 1.2
const HOME_THIN := 40.0
const VIGOR := 0.45             # 지침 100이면 힘이 이만큼 빠진다
const REFILL := 620             # 쉬는 달에 초나라 땅 하나마다 돌아오는 병사
const RALLY := 0.35             # 싸움에서 흩어진 병사 가운데 다시 모이는 몫
const CAP_TIRED := 0.35         # 지친 만큼 모을 수 있는 군사도 준다(지침 100이면 이만큼)
const DROP := [[80.0, 0.05], [60.0, 0.02]]     # 지침이 이보다 높으면 달마다 흩어지는 병사
const REFILL_FIELD := 0.4       # 싸움터에서 추스르는 달에는 그 가운데 이만큼(양식 길이 이어져 있을 때)
const GARRISON := 0.12          # 빼앗은 성에 남겨 두는 몫
const MIN_TROOPS := 6000        # 이보다 적으면 싸우러 나서지 않고 도읍에서 군사를 모은다


# ---------- 물어보기 ----------
static func on(w: World) -> bool:
	return w.scen.has("hegemon") and not w.chu_army.is_empty()


static func cfg(w: World) -> Dictionary:
	return w.scen.get("hegemon", {})


## 항우의 본군이 그 땅에 있는가
static func here(w: World, pid: String) -> bool:
	return on(w) and String(w.chu_army.at) == pid and w.owner(pid) == CHU


static func lord_name(w: World) -> String:
	return w.cname(w.lord(CHU))


static func tired(w: World) -> int:
	return int(round(float(w.chu_army.get("tired", 0.0)))) if on(w) else 0


## 쌓이는 지침에 난이도를 곱한다
static func wear(n: float) -> float:
	return n * float(WEAR[clampi(World.level, 0, 2)])


## 땅을 다 잃었는가(그래도 패왕의 군대는 남아 해하에서 끝을 본다)
static func landless(w: World) -> bool:
	return on(w) and w.provs_of(CHU).is_empty()


## 범증이 곁에 있어 패왕이 쉽게 속지 않는가
static func advised(w: World) -> bool:
	return on(w) and "fanzeng" in officers(w)


## 지금 모을 수 있는 군사: 처음의 수에서, 지친 만큼 준다
static func cap(w: World) -> int:
	return int(float(w.chu_army.max) * (1.0 - CAP_TIRED * clampf(float(w.chu_army.tired), 0.0, 100.0) / 100.0))


## 지친 만큼 힘이 빠진다(싸움 셈에 곱한다)
static func vigor(w: World) -> float:
	return 1.0 - VIGOR * clampf(float(w.chu_army.get("tired", 0.0)), 0.0, 100.0) / 100.0 if on(w) else 1.0


## 쉬어도 이 아래로는 풀리지 않는다: [[얼마, 까닭], …]
static func floor_list(w: World) -> Array:
	var out := []
	var f: Dictionary = cfg(w).get("floor", {})
	if f.has("base"):
		out.append([float(f.base[0]), f.base[1]])
	if f.has("since"):
		var n := maxi(0, w.now() - World.key(int(f.since[0]), int(f.since[1])))
		if n > 0:
			out.append([n * float(f.month[0]), f.month[1]])
	for x in f.get("when", []):
		if Events.cond_ok(w, x[2]):
			out.append([float(x[0]), x[1]])
	return out


static func floor_of(w: World) -> float:
	var n := 0.0
	for x in floor_list(w):
		n += float(x[0])
	return minf(n, 95.0)


## 밑지침이 올랐으면(달이 흐르거나 땅을 잃으면) 지침도 그만큼은 된다
static func settle(w: World) -> void:
	if on(w):
		w.chu_army.tired = clampf(maxf(float(w.chu_army.tired), floor_of(w)), 0.0, 100.0)


## 보급: 도읍에서 본군이 있는 땅까지 초나라 땅으로 이어져 있는가(팽월이 치는 땅은 그달 끊긴 것으로 친다)
static func supplied(w: World) -> bool:
	var h := w.chu_army
	var root := home(w)
	if Plots.cut_off(w, h.at):
		return false                # 계략 「군량 끊기」
	if String(h.at) == root:
		return true
	if root == "":
		return false
	var hit := {}
	for p in h.pulls:
		if p.get("kind", "") == "raid" and int(p.left) >= RAID_CD:
			hit[p.to] = true
	var seen := {root: true}
	var q := [root]
	while not q.is_empty():
		var cur: String = q.pop_front()
		for n in w.neighbors(cur):
			if seen.has(n) or (w.owner(n) != CHU and n != h.at):
				continue
			if n == h.at:
				return true
			if hit.has(n):
				continue
			seen[n] = true
			q.append(n)
	return false


## 지금 있는 곳에서 다른 땅까지: {땅: {cost, walk, path:[…]}}. 싸우지 않는 땅은 한 걸음, 싸우는 땅은 뚫고 지나야 해서 더 멀다.
static func ways(w: World, from: String) -> Dictionary:
	var best := {from: {"cost": 0.0, "path": []}}
	var open := [from]
	while not open.is_empty():
		var k := 0
		for i in open.size():
			if float(best[open[i]].cost) < float(best[open[k]].cost):
				k = i
		var cur: String = open.pop_at(k)
		# 싸우는 땅을 지나서 가려면 그 땅부터 빼앗아야 한다
		var through := BREAK if cur != from and w.at_war(CHU, w.owner(cur)) else 0.0
		for q in w.neighbors(cur):
			if w.provs[q].offmap:
				continue
			var c := float(best[cur].cost) + 1.0 + through
			if not best.has(q) or c < float(best[q].cost) - 0.001:
				best[q] = {"cost": c, "path": best[cur].path + [q]}
				if not open.has(q):
					open.append(q)
	return best


## 돌아가 쉬는 곳: 도읍. 도읍을 잃으면 남은 초나라 땅 가운데 한 곳
static func home(w: World) -> String:
	var h: String = w.chu_army.home
	return h if w.owner(h) == CHU else Events.capital(w, CHU)


## 도읍으로 돌아가 쉬고 싶은 마음
static func home_pull(w: World) -> Dictionary:
	var h := w.chu_army
	var why := []
	var t := (float(h.tired) - HOME_FROM) * HOME_TIRED
	if t > 0.0:
		why.append([t, "지쳤다"])
	var thin := (1.0 - float(h.troops) / maxf(1.0, float(cap(w)))) * HOME_THIN
	if thin >= 1.0:
		why.append([thin, "군사가 줄었다"])
	if int(h.troops) < MIN_TROOPS:
		why.append([200.0, "싸울 군사가 없다"])
	var n := 0.0
	for x in why:
		n += float(x[0])
	return {"to": home(w), "n": n, "why": why, "home": true}


## 그 땅이 그를 부르는 힘과 까닭. extra = 아직 일어나지 않은 끌림(팽월에게 부탁하기 전에 미리 보기)
static func pulls(w: World, extra: Array = []) -> Array:
	var h := w.chu_army
	var c := cfg(w)
	var way := ways(w, h.at)
	var tmp: Array = h.pulls + extra
	var out := []
	for pid in w.provs:
		var p: Dictionary = w.provs[pid]
		if p.offmap or (pid != h.at and not way.has(pid)):
			continue
		var why := []
		if w.is_mine(pid):
			if String(w.scen.provinces[pid].owner) == CHU:
				why.append([LOST_HOME if pid == h.home else LOST, "빼앗긴 도읍" if pid == h.home else "빼앗긴 초나라 땅"])
			else:
				var b: Array = c.get("pull", {}).get(pid, [20, "한의 땅"])
				why.append([float(b[0]), b[1]])
			for cid in c.get("who", {}):
				if w.active(cid) and w.chars[cid].faction == w.player and w.chars[cid].at == pid:
					why.append([float(c.who[cid][0]), c.who[cid][1]])
			var r := edge(w, pid)
			var e := clampf((r - 1.2) * EDGE, EDGE_MIN, EDGE_MAX)      # 단단하면 비켜 가고, 비었으면 달려든다
			if absf(e) >= 1.0:
				why.append([e, "만만해 보인다" if e > 0.0 else "단단해 보인다"])
			if not Plots.running(w, "bluff", pid).is_empty():
				why.append([-BLUFF, "깃발과 북이 가득하다"])
			if Plots.baited(w, pid) and not advised(w):
				why.append([BAIT, "비어 보인다"])
		for x in tmp:
			if x.to == pid and int(x.left) > 0:
				why.append([float(x.n), x.why])
		if why.is_empty():
			continue
		var path: Array = way[pid].path if way.has(pid) else []
		var d := maxf(0.0, (float(way[pid].cost) - 1.0) * FAR) if way.has(pid) else 0.0
		if d >= 1.0:
			why.append([-d, "멀다"])
		var last: Dictionary = h.get("last", {})
		if last.get("to", "") == pid and not last.get("win", false):
			var cool := BEATEN - 4.0 * float(w.now() - int(last.t))
			if cool > 0.0:
				why.append([-cool, "방금 물러난 성"])
		if String(h.get("goal", "")) == pid and pid != h.at:
			why.append([SET_OUT, "이미 나선 길"])
		var n := 0.0
		for x in why:
			n += float(x[0])
		out.append({"to": pid, "n": n, "why": why, "path": path})
	out.sort_custom(func(a, b): return float(a.n) > float(b.n) or (float(a.n) == float(b.n) and String(a.to) < String(b.to)))
	return out


## 그가 그 땅을 치면 힘이 몇 배인가(지침까지)
static func edge(w: World, pid: String) -> float:
	var a := attack_on(w, pid)
	var att := BattleCalc.attacker_side(w, a)
	var def := BattleCalc.defender_side(w, pid)
	return BattleCalc.power(w, att, maxf(1.0, float(att.troops))) / maxf(1.0, BattleCalc.power(w, def, maxf(1.0, float(def.troops))))


static func officers(w: World) -> Array:
	var cs: Array = w.chu_army.chars.filter(func(x): return w.active(x) and w.chars[x].faction == CHU and not Plots.shut(w, x))
	var lord := w.lord(CHU)
	cs.sort_custom(func(a, b): return a == lord or (b != lord and BattleCalc.lead(w.chars[a]) > BattleCalc.lead(w.chars[b])))
	return cs


static func attack_on(w: World, pid: String) -> Dictionary:
	var h := w.chu_army
	var cs := officers(w)
	return {"faction": CHU, "from": "", "to": pid, "troops": int(h.troops), "train": float(h.train),
		"leader": cs[0] if not cs.is_empty() else "", "lieuts": cs.slice(1, 1 + BattleCalc.MAX_LIEUTS),
		"road": w.road(h.at, pid).get("kind", ""), "surprise": false, "chu_army": true, "vigor": vigor(w),
		"trapped": Plots.baited(w, pid) and not "fanzeng" in cs}      # 범증이 있으면 골짜기의 매복을 알아챈다


## 다음 걸음. act: hold(군사를 추스름) · rest(도읍에서 쉼) · home(도읍으로) · move(가는 중) · attack(친다)
## {act, goal: 이번 달에 향하는 땅, mind: 마음이 가장 쏠린 땅(추스르는 달에도), path: 이번 달에 밟는 땅들, to: 치거나 닿는 땅, why: 까닭 목록, list: 끌림 목록}
static func plan(w: World, extra: Array = []) -> Dictionary:
	var h := w.chu_army
	if landless(w):
		return {"act": "hold", "goal": h.at, "mind": h.at, "path": [], "to": h.at, "why": [[0.0, "돌아갈 땅을 모두 잃었다"]], "list": [], "n": 0.0}
	var list := pulls(w, extra)
	var hp := home_pull(w)
	var hm: String = hp.to
	var going: bool = not waiting(w, list) and not list.is_empty() and float(list[0].n) >= maxf(NEED, float(hp.n))
	var out := {"act": "rest", "goal": hm, "mind": list[0].to if going else hm, "path": [], "to": h.at, "why": hp.why, "list": list, "n": hp.n}
	if int(h.get("stay", 0)) > 0:
		out.act = "hold"
		out.goal = h.at
		out.why = [[0.0, String(h.get("stay_why", "군사를 추스른다"))]]
		return out
	if not going:
		if waiting(w, list):
			out.why = [[0.0, String(cfg(w).get("wait_why", "군사를 추스른다"))]]
		return out if h.at == hm else _walk(w, out, "home", hm)
	var top: Dictionary = list[0]
	out.goal = top.to
	out.why = top.why
	out.n = top.n
	if top.to == h.at:
		out.act = "hold"
		return out
	return _walk(w, out, "move", top.to)


## 초의 다른 장수들도 그때까지는 우리 땅을 넘보지 않는가(ai.gd)
static func quiet(w: World) -> bool:
	return on(w) and waiting(w, pulls(w))


## 때가 되기 전에는 도읍에서 쉰다. 초나라 땅을 빼앗기거나 팽월이 뒤를 치면 바로 일어난다.
static func waiting(w: World, list: Array) -> bool:
	var u: Array = cfg(w).get("wait_until", [])
	if u.size() != 2 or w.now() >= World.key(int(u[0]), int(u[1])):
		return false
	for x in list:
		if String(w.scen.provinces[x.to].owner) == CHU:
			return false
	return true


static func _walk(w: World, out: Dictionary, act: String, goal: String) -> Dictionary:
	var h := w.chu_army
	var way := ways(w, h.at)
	out.act = act
	out.goal = goal
	if not way.has(goal):
		out.act = "hold"
		return out
	var path: Array = way[goal].path
	for i in mini(MOVE, path.size()):
		var q: String = path[i]
		if w.at_war(CHU, w.owner(q)):
			# 옆에 와서야 친다: 이달에 이미 걸었으면 그 앞에서 진을 친다(다음 달에 친다는 것을 플레이어가 볼 수 있게)
			if i == 0:
				out.act = "attack"
				out.to = q
			break
		out.path.append(q)
		out.to = q
	return out


# ---------- 달을 넘길 때 ----------
static func start(w: World) -> void:
	var c := cfg(w)
	if c.is_empty():
		return
	w.chu_army = {"at": c.home, "home": c.home, "troops": int(c.troops), "max": int(c.troops), "train": float(c.train),
		"chars": (c.chars as Array).duplicate(), "months": 0, "tired": float(c.get("tired", 0)), "stay": 0, "did": "rest",
		"pulls": [], "last": {}, "raids": [], "goal": "", "cut": false}


## 그쪽 사람의 한마디: 다음 '이번 달 소식'에 얼굴과 함께 나온다. 같은 말은 넉 달에 한 번까지
static func speak(w: World, who: String, key: String) -> void:
	var said: Dictionary = w.chu_army.get("said", {})
	if w.now() - int(said.get(key, Plots.NEVER)) < 4 or not w.active(who):
		return
	said[key] = w.now()
	w.chu_army["said"] = said
	w.chu_army["word"] = [who, key]


## 그의 차례(적 가운데 가장 먼저 움직인다 — 그래야 보여 준 걸음이 그대로 된다)
static func act(w: World) -> void:
	var h := w.chu_army
	if landless(w):
		h["did"] = "hold"
		return
	var pl := plan(w)
	h["did"] = pl.act
	h["goal"] = pl.goal if pl.act in ["move", "attack"] else ""
	if pl.act == "attack":
		var a := attack_on(w, pl.to)
		if w.is_mine(pl.to):
			w.incoming.append(a)
			w.say("%s 몸소 %s명을 이끌고 %s 친다!" % [World.i_ga(lord_name(w)), Rules.fmt(int(h.troops)), World.eul(w.pname(pl.to))], "warn")
		else:
			after_battle(w, a, BattleCalc.resolve(w, a))
		return
	for q in pl.path:
		h.at = q
		h.tired = minf(100.0, float(h.tired) + wear(TIRED_STEP))
		for cid in h.chars:
			if w.active(cid) and w.chars[cid].faction == CHU:
				w.chars[cid].at = q
	if not pl.path.is_empty():
		_arrive(w, pl)


static func _arrive(w: World, pl: Dictionary) -> void:
	var h := w.chu_army
	var at: String = h.at
	for x in h.pulls.duplicate():
		if x.to == at and x.get("kind", "") in ["raid", "lie"]:
			h.pulls.erase(x)
			h.stay = 1
			speak(w, w.lord(CHU), "xy_fooled")
			if x.kind == "raid":
				h["stay_why"] = "양 땅을 되찾는다"
				w.say("%s 군사를 돌려 %s에 닿았다. 팽월은 벌써 물가로 사라지고 없다." % [World.i_ga(lord_name(w)), w.pname(at)], "good")
			else:
				h["stay_why"] = "헛걸음을 했다"
				w.say("%s %s까지 달려왔으나 아무도 없다. 거짓 봉화였다." % [World.i_ga(lord_name(w)), w.pname(at)], "good")
			return
	if at == home(w):
		speak(w, w.lord(CHU), "xy_home")
		w.say("%s %s 돌아가 군사를 쉬게 한다." % [World.i_ga(lord_name(w)), World.ro(w.pname(at))], "good")
	else:
		w.say("%s의 군대 %s명이 %s에 이르렀다." % [lord_name(w), Rules.fmt(int(h.troops)), w.pname(at)], "warn")


## 싸움이 끝난 뒤(치러 왔든, 있던 땅을 우리가 쳤든). won = 항우 쪽이 이겼는가
static func after_battle(w: World, a: Dictionary, r: Dictionary) -> void:
	if not on(w):
		return
	var h := w.chu_army
	h.last = {"to": a.to, "win": bool(r.win), "t": w.now()}
	h.stay = 1
	h["stay_why"] = "싸움 뒤 군사를 추스른다"
	var back := int(maxf(0.0, float(a.troops) - float(r.att_left)) * RALLY)
	h.troops = int(r.att_left) + back
	if r.win:
		var keep := int(int(h.troops) * GARRISON)
		w.provs[a.to].troops = keep
		h.troops = int(h.troops) - keep
		h.at = a.to
		h.goal = ""
	elif back >= 1000:
		w.say("%s 흩어진 군사 %s명을 다시 거두었다." % [World.i_ga(lord_name(w)), Rules.fmt(back)], "")
	for cid in h.chars:
		if w.active(cid) and w.chars[cid].faction == CHU:
			w.chars[cid].at = h.at
	h.tired = minf(100.0, float(h.tired) + wear(TIRED_WIN if r.win else TIRED_LOSS))


## 그가 머무는 땅을 우리가 쳤을 때 본군의 몫(성을 지키던 군사와 나눈다)
static func share(w: World, pid: String) -> float:
	if not here(w, pid):
		return 0.0
	return float(w.chu_army.troops) / maxf(1.0, float(w.chu_army.troops) + float(w.provs[pid].troops))


## 우리에게 져서 물러난다: 패왕은 사로잡히지도 죽지도 않는다(해하 전까지)
static func driven_off(w: World, pid: String, left: int) -> void:
	var h := w.chu_army
	var back := BattleCalc.retreat_target(w, pid, CHU)
	if back == "":
		back = Events.capital(w, CHU)
	h.troops = maxi(1000, left)
	h.at = back if back != "" else String(h.home)
	h.stay = 1
	h["stay_why"] = "싸움 뒤 군사를 추스른다"
	h.goal = ""
	h.tired = minf(100.0, float(h.tired) + wear(TIRED_LOSS + 6.0))
	h.last = {"to": pid, "win": false, "t": w.now()}
	for cid in h.chars:
		if w.chars.has(cid) and w.chars[cid].faction == CHU and w.chars[cid].status in ["active", "captive"]:
			w.chars[cid].status = "active"
			w.chars[cid].captor = ""
			w.chars[cid].at = h.at


## 직접 싸움에서 몸소 나온 패왕을 물러나게 했다(king.gd): 싸움에 졌더라도 그는 지쳤다
static func faced(w: World) -> void:
	if w.chu_army.is_empty():
		return
	w.chu_army.tired = minf(100.0, float(w.chu_army.tired) + wear(TIRED_FACE))
	w.say("몸소 나섰던 %s 싸움터에서 말머리를 돌렸다. (지침 +%d)" % [World.i_ga(lord_name(w)), roundi(wear(TIRED_FACE))], "good")


## 달이 끝날 때: 쉰 만큼 풀리고, 굶은 만큼 쌓이고, 지친 병사가 흩어진다
static func month(w: World) -> void:
	var h := w.chu_army
	h.months = int(h.months) + 1
	var cut := not supplied(w)
	h.cut = cut
	var t := float(h.tired)
	if cut:
		t += wear(TIRED_CUT)
		w.say("초군의 양식 길이 끊겼다. %s의 군사가 굶주린다. (지침 +%d)" % [lord_name(w), roundi(wear(TIRED_CUT))], "good")
	elif h.did == "rest":
		t -= REST_HOME
	elif h.did == "hold":
		t -= REST_CITY
	if w.month in [12, 1, 2] and h.at != home(w):
		t += wear(TIRED_WINTER)
	h.tired = clampf(maxf(t, floor_of(w)), 0.0, 100.0)
	if h.did in ["rest", "hold"] and not cut:
		var add := int(REFILL * w.provs_of(CHU).size() * (1.0 if h.did == "rest" else REFILL_FIELD))
		h.troops = maxi(int(h.troops), mini(cap(w), int(h.troops) + add))
		h.train = minf(float(cfg(w).train), float(h.train) + 2.0)
	for d in DROP:
		if float(h.tired) >= float(d[0]):
			var n := int(int(h.troops) * float(d[1]))
			h.troops = int(h.troops) - n
			w.say("지친 초나라 병사 %s명이 밤새 고향으로 달아났다." % Rules.fmt(n), "good")
			break
	h.stay = maxi(0, int(h.stay) - 1) if h.did == "hold" else int(h.stay)
	for x in h.pulls.duplicate():
		x.left = int(x.left) - 1
		if x.get("kind", "") in ["raid", "lie"]:
			x.n = float(x.n) - RAID_FADE
		if int(x.left) <= 0 or float(x.n) <= 0.0:
			h.pulls.erase(x)


# ---------- 팽월의 유격 · 거짓 봉화 ----------
static func can_raid(w: World, pid: String) -> String:
	if not on(w) or not w.flags.has("pengyue_ally"):
		return "아직 팽월과 손을 잡지 않았다"
	var left := raid_wait(w)
	if left > 0:
		return "팽월이 군사를 다시 모으는 중이다(%d달 뒤)" % left
	if not cfg(w).get("raid", {}).has(pid):
		return "팽월의 군사가 닿지 않는 땅이다"
	if w.owner(pid) != CHU:
		return "초나라 땅만 칠 수 있다"
	if here(w, pid):
		return "그 땅에는 %s 있다" % World.i_ga(lord_name(w))
	return ""


static func raid_wait(w: World) -> int:
	var rs: Array = w.chu_army.get("raids", [])
	return 0 if rs.is_empty() else maxi(0, int(rs[-1]) + RAID_CD - w.now())


## 팽월에게 부탁했을 때 생기는 끌림
static func raid_pull(w: World, pid: String) -> Dictionary:
	var worn := 0
	for t in w.chu_army.get("raids", []):
		if w.now() - int(t) < 12:
			worn += 1
	var n := RAID + float(cfg(w).get("raid", {}).get(pid, 0)) - RAID_WORN * worn - (FAN_DAMP if advised(w) else 0.0)
	return {"to": pid, "n": n, "left": 4, "why": "팽월이 뒤를 쳤다", "kind": "raid"}


static func raid(w: World, pid: String) -> Dictionary:
	var no := can_raid(w, pid)
	if no != "":
		return {"ok": false, "msg": no}
	var h := w.chu_army
	h.pulls.append(raid_pull(w, pid))
	h.raids.append(w.now())
	h["raided"] = pid
	var p: Dictionary = w.provs[pid]
	var gone := int(int(p.troops) * (RAID_TROOPS + (RAID_STRONG if w.flags.has("pengyue_strong") else 0.0)))
	p.troops = int(p.troops) - gone
	p.support = maxf(0.0, float(p.support) - 10.0)
	var f: Dictionary = w.factions[CHU]
	f.grain = maxi(0, int(f.grain) - RAID_GRAIN * 3)
	w.factions[w.player].grain = w.grain() + RAID_GRAIN
	w.stats["raids"] = int(w.stats.get("raids", 0)) + 1
	w.say("팽월이 %s의 초군을 치고 양식 창고를 태웠다. (적병 −%s · 우리 곡식 +%s)" % [w.pname(pid), Rules.fmt(gone), Rules.fmt(RAID_GRAIN)], "good")
	return {"ok": true, "msg": "팽월이 %s 쳤다" % World.eul(w.pname(pid)), "gone": gone}


## 부탁하기 전에 보여 줄 것: 이 땅을 치면 패왕이 돌아서는가
static func preview_raid(w: World, pid: String) -> Dictionary:
	var now := plan(w)
	var then := plan(w, [raid_pull(w, pid)])
	return {"now": now, "then": then, "turns": then.mind == pid}


## 거짓 봉화를 올릴 수 있는가(계략 「거짓 봉화」)
static func can_lie(w: World, pid: String) -> String:
	if not on(w) or landless(w):
		return "속일 패왕이 없다"
	if w.owner(pid) != CHU:
		return "초나라 땅만"
	if here(w, pid):
		return "그 땅에는 %s 있다" % World.i_ga(lord_name(w))
	for x in w.chu_army.pulls:
		if x.get("kind", "") == "lie":
			return "이미 봉화가 올랐다"
	return ""


static func lie_chance(w: World, c: Dictionary) -> float:
	var p := 0.62 + (float(c["int"]) - 80.0) / 110.0
	p += 0.12 if c.skill in ["divine", "persuade"] else 0.0
	p -= 0.18 if advised(w) else 0.0
	p -= LIE_WORN if w.now() - int(w.flags.get("_lie_worn", Plots.NEVER)) < LIE_MEMORY else 0.0
	return clampf(p, 0.05, 0.95)


static func lie_pull(w: World, pid: String) -> Dictionary:
	return {"to": pid, "n": LIE + float(cfg(w).get("raid", {}).get(pid, 0)), "left": 3, "why": "팽월이 나타났다는 봉화", "kind": "lie"}


static func lie(w: World, pid: String, title: String) -> void:
	w.chu_army.pulls.append(lie_pull(w, pid))
	w.flags["_lie_worn"] = w.now()
	w.say("계략 「%s」 — %s 쪽 하늘에 봉화 세 줄기가 올랐다. 팽월이 나타났다는 소문이 초의 진영을 흔든다." % [title, w.pname(pid)], "good")


static func preview_lie(w: World, pid: String) -> Dictionary:
	var then := plan(w, [lie_pull(w, pid)])
	return {"now": plan(w), "then": then, "turns": then.mind == pid}


# ---------- 땅을 약속한다(封): 한신·팽월·영포 ----------
## 그 제후에게 약속한 땅: 돈과 곡식을 절반만 보낸다
static func fief_of(w: World, pid: String) -> String:
	for cid in cfg(w).get("fiefs", {}):
		if pid in cfg(w).fiefs[cid].lands and w.flags.has("promised_" + String(cid)):
			return cid
	return ""


static func tax(w: World, pid: String) -> float:
	return 0.5 if w.scen.has("hegemon") and w.is_mine(pid) and fief_of(w, pid) != "" else 1.0


## 아직 약속할 수 없는 까닭(빈 글이면 할 수 있다)
static func can_promise(w: World, cid: String) -> String:
	var f: Dictionary = cfg(w).get("fiefs", {}).get(cid, {})
	if f.is_empty():
		return "약속할 땅이 없다"
	if w.flags.has("promised_" + cid):
		return "이미 마음을 얻었다"
	if f.has("cond") and not Events.cond_ok(w, f.cond):
		return f.need
	if f.has("raids") and w.chu_army.get("raids", []).size() < int(f.raids):
		return "%s (지금 %d번)" % [f.need, w.chu_army.get("raids", []).size()]
	return ""


static func promise(w: World, cid: String) -> Dictionary:
	var no := can_promise(w, cid)
	if no != "":
		return {"ok": false, "msg": no}
	give(w, cid)
	# 땅을 바라고 따라온 다른 장수들이 서운해한다
	for x in w.chars_of(w.player):
		if x != cid and not w.is_lord(x) and not x in cfg(w).lords:
			w.chars[x].loyalty = maxi(0, int(w.chars[x].loyalty) - 2)
	return {"ok": true, "msg": "%s 마음을 얻었다" % (w.cname(cid) + "의")}


static func give(w: World, cid: String) -> void:
	w.flags["promised_" + cid] = true
	var f: Dictionary = cfg(w).get("fiefs", {}).get(cid, {})
	var c: Dictionary = w.chars[cid]
	c.loyalty = maxi(int(c.loyalty), 95)
	if f.has("title"):
		c.title = f.title
	w.say("%s %s 세우기로 약속했다. 해하에 군사를 이끌고 올 것이다." % [World.eul(c.name), World.ro(f.get("title", "왕"))], "good")
	if f.has("effects"):
		Events.apply_effects(w, f.effects)


# ---------- 해하: 마지막 싸움 ----------
## 두 편. 우리: 땅마다 병사의 절반 + 마음을 얻은 제후가 이끌고 오는 군사. 초: 패왕의 본군 + 남은 성의 군사 일부
static func finale(w: World) -> Dictionary:
	var g: Dictionary = cfg(w).get("finale", {})
	var ours := []
	var n := 0
	var tr := 0.0
	for pid in w.provs_of(w.player):
		var k := int(int(w.provs[pid].troops) * float(g.get("ours", 0.5)))
		if k < 100:
			continue
		ours.append([pid, k])
		n += k
		tr += k * float(w.provs[pid].train)
	var mine := n
	var guests := []
	for cid in hearts(w):
		var b: Array = g.get("bring", {}).get(cid, [])
		if b.size() == 2 and w.chars[cid].status != "dead":
			guests.append([cid, int(b[0])])
			n += int(b[0])
			tr += float(b[0]) * float(b[1])
	var lead := w.lord(w.player)
	if w.active("hanxin") and w.chars["hanxin"].faction == w.player:
		lead = "hanxin"
	var party := []
	for cid in hearts(w):
		if cid != lead and w.chars[cid].status != "dead":
			party.append(cid)
	for cid in w.chars_of(w.player):
		if not cid in party and cid != lead and not w.is_lord(cid) and w.active(cid):
			party.append(cid)
	var lords := hearts(w)
	party.sort_custom(func(a, b): return [a in lords, BattleCalc.might(w.chars[a])] > [b in lords, BattleCalc.might(w.chars[b])])
	var h := w.chu_army
	var m := int(h.troops)
	var mt := float(h.troops) * float(h.train)
	for pid in w.provs_of(CHU):
		var k := int(int(w.provs[pid].troops) * float(g.get("theirs", 0.35)))
		m += k
		mt += k * float(w.provs[pid].train)
	var them := []
	for cid in w.chars_of(CHU):
		if cid != w.lord(CHU) and w.active(cid) and not Plots.shut(w, cid):
			them.append(cid)
	them.sort_custom(func(a, b): return BattleCalc.might(w.chars[a]) > BattleCalc.might(w.chars[b]))
	var att := {"faction": w.player, "troops": n, "train": tr / maxf(1.0, n), "leader": lead, "lieuts": party.slice(0, BattleCalc.MAX_LIEUTS),
		"attacking": true, "terrain": "plain", "road": "plain", "surprise": false, "forge": false}
	var def := {"faction": CHU, "troops": m, "train": mt / maxf(1.0, m), "leader": w.lord(CHU), "lieuts": them.slice(0, BattleCalc.MAX_LIEUTS),
		"attacking": false, "terrain": "plain", "wall": 0.0, "surprise": false, "vigor": vigor(w), "sung": Plots.sung(w, h.at)}
	return {"att": att, "def": def, "from": ours, "guests": guests, "mine": mine, "food": int(n * Rules.GRAIN_PER_TROOP * (0.5 if w.flags.has("promised_pengyue") else 1.0))}


static func finale_odds(w: World, tries: int = 60) -> float:
	var f := finale(w)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["해하", w.now(), f.att.troops, f.def.troops])
	var k := 0
	for i in tries:
		if BattleCalc.fight(w, f.att, f.def, rng).win:
			k += 1
	return float(k) / float(tries)


static func can_finale(w: World) -> String:
	if not ready(w):
		return "아직 때가 아니다"
	if w.orders_left <= 0:
		return "이번 달 할 일을 다 썼다"
	var f := finale(w)
	if w.grain() < int(f.food):
		return "곡식이 모자란다(%s석)" % Rules.fmt(int(f.food))
	return ""


## 해하로. 맡기면 바로 끝나고, 직접 싸우면 전투가 끝난 뒤 finish_finale을 부른다(result = {win, ally_left, enemy_left})
static func go_finale(w: World, mode: String = "auto") -> Dictionary:
	var no := can_finale(w)
	if no != "":
		return {"ok": false, "msg": no}
	var f := finale(w)
	w.orders_left -= 1
	w.factions[w.player].grain = w.grain() - int(f.food)
	if mode == "direct":
		return {"ok": true, "msg": "해하로", "finale": f}
	var r := BattleCalc.fight(w, f.att, f.def)
	return finish_finale(w, f, {"win": r.win, "ally_left": float(r.att_left) / maxf(1.0, float(r.att_start)), "enemy_left": float(r.def_left) / maxf(1.0, float(r.def_start))})


static func finish_finale(w: World, f: Dictionary, result: Dictionary) -> Dictionary:
	var left := clampf(float(result.get("ally_left", 0.6)), 0.05, 1.0)
	for x in f.from:
		if w.is_mine(x[0]):
			var p: Dictionary = w.provs[x[0]]
			p.troops = maxi(500, int(p.troops) - int(int(x[1]) * (1.0 - left)))
	if result.get("win", false):
		w.flags["gaixia_won"] = true
		w.stats.won += 1
		w.stats["tired_at"] = tired(w)
		if String(result.get("grade", "")) != "":
			w.stats["direct"] = int(w.stats.get("direct", 0)) + 1
		w.say("해하에서 초를 꺾었다. 여덟 해의 싸움이 끝났다.", "win")
	else:
		var h := w.chu_army
		h.troops = maxi(2000, int(int(h.troops) * clampf(float(result.get("enemy_left", 0.5)), 0.05, 1.0)))
		h.tired = clampf(maxf(float(h.tired) - 15.0, floor_of(w)), 0.0, 100.0)
		h.stay = 1
		h["stay_why"] = "해하의 에움을 뚫고 군사를 추스른다"
		w.flags["gaixia_failed"] = true
		w.stats.lost += 1
		w.stats["gaixia_lost"] = int(w.stats.get("gaixia_lost", 0)) + 1
		w.say("해하의 에움이 무너졌다. %s 길을 열고 빠져나갔다." % World.i_ga(lord_name(w)), "lose")
	Events.check(w)
	return {"ok": true, "msg": "이겼다" if result.get("win", false) else "졌다", "win": result.get("win", false)}


# ---------- 화면에 보일 글 ----------
## '패왕의 다음 걸음' 한 줄
static func line(w: World, pl: Dictionary = {}) -> String:
	if pl.is_empty():
		pl = plan(w)
	var who := lord_name(w)
	match pl.act:
		"attack":
			return "%s %s 친다" % [World.i_ga(who), World.eul(w.pname(pl.to))] if pl.to == pl.goal \
				else "%s %s 가는 길에 %s 친다" % [World.i_ga(who), World.ro(w.pname(pl.goal)), World.eul(w.pname(pl.to))]
		"move":
			return "%s %s 온다" % [World.i_ga(who), World.ro(w.pname(pl.to))] if pl.to == pl.goal \
				else "%s %s 지나 %s 간다" % [World.i_ga(who), World.eul(w.pname(pl.to)), World.ro(w.pname(pl.goal))]
		"home":
			return "%s %s 돌아간다" % [World.i_ga(who), World.ro(w.pname(pl.goal))]
		"rest":
			return "%s %s에서 쉰다" % [World.i_ga(who), w.pname(w.chu_army.at)]
	if landless(w):
		return "%s 돌아갈 땅이 없어 해하에 진을 쳤다" % World.i_ga(who)
	return "%s %s에 머문다" % [World.i_ga(who), w.pname(w.chu_army.at)]


## 치러 올 때 우리가 버틸 가망(0~1)
static func hold_odds(w: World, pid: String) -> float:
	return 1.0 - BattleCalc.odds(w, attack_on(w, pid))


## 끝을 볼 때가 되었는가: [{text, ok, now}] — 목표 칸의 세 줄
static func goals(w: World) -> Array:
	var g: Dictionary = cfg(w).get("win", {})
	var out := []
	if g.has("tired"):
		out.append({"text": "%s의 지침 %d 이상" % [lord_name(w), int(g.tired)], "ok": tired(w) >= int(g.tired), "now": "지금 %d" % tired(w)})
	if g.has("owns"):
		var left: Array = (g.owns as Array).filter(func(x): return not w.is_mine(x))
		out.append({"text": "%s 얻는다" % World.eul("·".join(PackedStringArray((g.owns as Array).map(func(x): return w.pname(x))))), "ok": left.is_empty(),
			"now": "얻었다" if left.is_empty() else "남은 곳 %s" % "·".join(PackedStringArray(left.map(func(x): return w.pname(x))))})
	if g.has("hearts"):
		var n := hearts(w)
		out.append({"text": "제후 셋 가운데 %d명의 마음" % int(g.hearts), "ok": n.size() >= int(g.hearts),
			"now": "·".join(PackedStringArray(n.map(func(x): return w.cname(x)))) if not n.is_empty() else "아직 없음"})
	return out


## 땅을 약속받아 해하에 군사를 이끌고 올 제후들
static func hearts(w: World) -> Array:
	return (cfg(w).get("lords", []) as Array).filter(func(x): return w.flags.has("promised_" + String(x)) and w.chars.has(x) \
		and not w.chars[x].status in ["dead", "captive", "free", "hidden"])


static func ready(w: World) -> bool:
	if landless(w):
		return true
	var g := goals(w)
	return on(w) and not g.is_empty() and g.all(func(x): return x.ok)
