## 잦은 침입(M4-8, docs/design.md 0-14절 「라」). 적은 우리 땅을 치기 한 달 앞서 낌새를 보이고, 오래 조용하면 더 대담해진다.
##   노림(omen)   앞줄이 얇으면 이웃한 적이 그 땅을 노린다. 다음 달 끝에 다시 재어 여전히 만만하면 쳐들어오고, 군사가 차 있으면 돌아선다.
##   함께 치기     혼자서는 모자라는 적이 그 땅에 닿는 다른 길의 군사(같은 나라의 다른 성, 함께 싸우는 나라)를 부른다. 한쪽이 빠지면 깨진다.
##   모으기        앞줄 한 성으로 모자라면, 제 땅만 밟고 두 걸음 안의 성에서 남는 군사와 가장 나은 장수를 불러 모은다(M4-9).
##   길 틀기       노린 땅이 차 있으면 그냥 돌아서지 않고, 그 성에서 닿는 다른 얇은 땅으로 튼다. 어디로 틀 수 있는지도 미리 알린다.
##   큰 임금        우리가 훨씬 크면 이길 게 뻔한 곳만 고르지 않고 얇은 데를 찌른다(그러지 않으면 항우의 판에는 아무도 오지 않는다).
##   굳은 마음(bent) 큰 싸움 없이 pace(w)달이 지나면 적이 마음을 굳힌다: 모자라도 모을 만큼 모아서 오고, 군사를 채워도 돌아서지 않는다(1/1, M4-11).
##                 채운 만큼 막기 쉬워질 뿐. 발을 묶는 것은 계략(허장성세 · 거짓 소식 · 군량 끊기)과 화친, 그리고 떠날 성을 먼저 치는 것.
##                 이것이 없던 때는 책사의 말대로 채우기만 하면 적이 번번이 돌아서, 206년의 유방에게 스물아홉 달 동안 큰 군사가 오지 않았다.
##   약탈          작은 기병이 곡식을 노린다. 태수가 스스로 막고, 쪽지로만 알린다(아무것도 누르지 않는다).
## 패왕의 본군(hegemon.gd · ai.gd의 _chu)과 이야기가 부르는 싸움(events.gd의 strike)은 제 길대로 온다. 여기서는 그 뒤로 숨을 고르게만 한다.
## 규칙 파일이므로 Game을 부르지 않는다. 주사위는 w.rng만(낌새를 재는 셈에는 쓰지 않는다).
class_name Raids
extends RefCounted

const NEAR := 0.7                # 떠나는 성의 군사 가운데 데리고 오는 몫
const FAR := 0.5                 # 둘째 길의 군사는 이만큼
const FAR_MIN := 5000
const BOLD := [1.0, 0.85, 0.75, 0.65]      # 조용한 달이 길어질수록 적이 보는 문턱이 낮아진다
const RAID_GAP := 3              # 약탈은 많아야 이만큼에 한 번
const RAID_CHANCE := 0.6
const JUST := 1.6                # 임금의 판: 이길 만큼만 데리고 온다(문턱의 이만큼 배까지)
const STEPS := 2                 # 이만큼 떨어진 성까지 군사를 모은다
const KEEP_MIN := 3000           # 모으러 보내고도 남겨 두는 군사
const KEEP_THREAT := 0.6
const AMPLE := 1.25              # 문턱의 이만큼 배까지 모으면 넉넉하다고 본다
const BIG := 0.5                 # 우리가 훨씬 크면(2.5배) 문턱이 여기까지 낮아진다
const DARE := [1.0, 0.9, 0.8]    # 그래도 이만큼은 앞서야 온다(조용한 달이 길수록 조금 더 무릅쓴다)
const WIDE := 10                 # 우리 땅이 이만큼 넓으면 두 군데를 함께 노린다
const BENT_FLOOR := 0.3          # 굳은 마음으로도 이만큼은 되어야 온다(맞서면 짓밟힐 군사는 오지 않는다)
const MUSTER := 3000             # 마음을 굳히고도 모자라면 한 달에 이만큼씩 모은다 · 드는 금
const MUSTER_GOLD := 150
const BENT_SAFE := 0.8           # 굳은 마음: 적의 힘이 우리의 이만큼 아래면 「넉넉히 막는다」고 알린다
const SMALL := 3                 # 우리 땅이 이만큼 좁으면 큰 침입 뒤 한 달을 더 쉰다
## 가을에 말이 살찌면 장성 아래로 내려오는 사람들(묵돌이 "마침내 연과 대를 침노했다" — 『사기』 흉노열전)
const NORTH := ["gaonu", "pingyang", "jingxing", "ji"]
const NORTH_MONTHS := [9, 10, 11, 12, 1, 2]


# ---------- 얼마나 자주 ----------
## 몇 달에 한 번쯤 올 때인가(0 = 이 규칙을 쓰지 않는다). 206년은 둘째 막부터 두세 달, 205년은 한두 달
static func pace(w: World) -> int:
	if w.old:
		return 0
	if Lords.on(w):
		return 0 if w.played() < 3 else 3 if w.now() < World.key(-205, 5) else 2
	if w.scen_id == "hanzhong":
		return 0 if w.played() < 2 else 3 if w.act < 3 else 2
	return 2


## 큰 군사가 정말 온 지 몇 달인가(돌려보낸 것은 치지 않는다)
static func lull(w: World) -> int:
	return w.now() - int(w.flags.get("_came", w.began))


## 적이 마음을 굳힐 때가 되었나. 쉬움이면 두 달, 작은 임금에게는 한 달 더 늦다
static func due(w: World) -> bool:
	var p := pace(w)
	if p == 0:
		return false
	return lull(w) >= p + (2 if World.level == 0 else 0) + (1 if Lords.on(w) and w.provs_of(w.player).size() <= SMALL else 0)


## 큰 군사가 우리 땅에 온 뒤로(또는 낌새를 막아 낸 뒤로) 몇 달
static func quiet(w: World) -> int:
	return w.now() - int(w.flags.get("_struck", w.began))


## 적이 보는 문턱의 배수: 막 싸운 뒤에는 그대로, 오래 조용하면 낮아진다
static func bold(w: World) -> float:
	var p := pace(w)
	if p == 0:
		return 1.0
	return BOLD[clampi(quiet(w) - p + 1, 0, BOLD.size() - 1)]


## 새로 노려도 되는 달인가: 한 번에 하나(어려움이거나 우리 땅이 넓으면 둘), 206년에는 싸운 다음 달을 쉰다
static func open(w: World) -> bool:
	var p := pace(w)
	if p > 2 and quiet(w) < 1:
		return false
	if Lords.on(w) and quiet(w) < 2 and w.provs_of(w.player).size() <= SMALL:
		return false                    # 작은 임금에게는 한 번 막은 뒤 숨 돌릴 틈을 준다
	return w.omens.size() < (2 if World.level == 2 and p <= 2 or Lords.on(w) and World.level > 0 and w.provs_of(w.player).size() >= WIDE else 1)


## 그 나라가 앞서야 하는 힘. 우리가 훨씬 큰 임금이면 낮아진다: 이길 만한 곳이 하나도 없다고 손 놓고 기다리지 않는다
static func brave(w: World, by: String, need: float) -> float:
	var k := need * bold(w)
	if not Lords.on(w) or need > 10.0:
		return k
	var big := clampf((float(w.troops_of(w.player)) / maxf(1.0, float(w.troops_of(by))) - 1.0) / 1.5, 0.0, 1.0)
	return clampf(k * lerpf(1.0, BIG, big), float(DARE[clampi(quiet(w) - pace(w), 0, DARE.size() - 1)]), maxf(k, 1.0))


static func struck(w: World) -> void:
	w.flags["_struck"] = w.now()
	w.flags["_came"] = w.now()


# ---------- 노림 ----------
static func omen_of(w: World, by: String, to: String) -> Dictionary:
	for o in w.omens:
		if o.by == by and o.to == to:
			return o
	return {}


static func omens_by(w: World, by: String) -> Array:
	return w.omens.filter(func(o): return o.by == by)


static func omen_at(w: World, to: String) -> Dictionary:
	for o in w.omens:
		if o.to == to:
			return o
	return {}


## 낌새가 뜬 땅으로 달려가는 첫 군사는 할 일을 쓰지 않는다(그 낌새에 한 번). 그럴 수 있는 낌새를 돌려준다
static func rush(w: World, to: String) -> Dictionary:
	var o := omen_at(w, to)
	return o if not o.get("rushed", false) else {}


## 우리보다 큰 나라는 작은 이웃 하나를 치자고 뒤의 군사까지 모으지 않는다(모으면 작은 임금은 한 해를 버티지 못한다: 205년의 조)
static func behind(w: World, by: String) -> bool:
	return float(w.troops_of(by)) <= float(w.troops_of(w.player)) * 1.1


## 제 땅만 밟고 STEPS 걸음 안의 성에서 이쪽으로 보낼 수 있는 군사: [[땅, 군사], …] 가까운 곳부터
static func spares(w: World, by: String, from: String, skip := "") -> Array:
	var out := []
	if not (due(w) or Lords.on(w) and behind(w, by)):
		return out
	var seen := {from: 0}
	var q := [from]
	while not q.is_empty():
		var cur: String = q.pop_front()
		if int(seen[cur]) >= STEPS:
			continue
		for n in w.neighbors(cur):
			if seen.has(n) or w.owner(n) != by or w.provs[n].offmap:
				continue
			seen[n] = int(seen[cur]) + 1
			q.append(n)
			if n == skip or Plots.cut_off(w, n):
				continue
			var spare := int(w.provs[n].troops) - maxi(KEEP_MIN, int(AI.threat(w, n, by) * KEEP_THREAT))
			if spare >= 1000:
				out.append([n, spare / 100 * 100])
	return out


static func _sum(call: Array) -> int:
	return call.reduce(func(n, x): return n + int(x[1]), 0)


## 부를 사람: 두 걸음 안에서 지금 그 성을 이끄는 이보다 나은 장수(임금은 빼고). "" = 없다
static func captain(w: World, by: String, from: String) -> String:
	if not Lords.on(w) or not behind(w, by):
		return ""
	var now := 0.0
	for c in w.chars_at(from, by):
		if not Plots.shut(w, c):
			now = maxf(now, BattleCalc.lead(w.chars[c]))
	var near := Garrison.steps(w, by, from)
	var best := ""
	for c in Garrison.here(w, by):
		var at: String = w.chars[c].at
		if at == from or int(near.get(at, 9)) > STEPS or Garrison.stays(w, c) or not Garrison.fights(w, c) or w.chars_at(at, by).size() < 2:
			continue
		if BattleCalc.lead(w.chars[c]) > now:
			now = BattleCalc.lead(w.chars[c])
			best = c
	return best


## 한 나라가 한 성에서 우리 땅 하나를 친다고 치고 군사를 꾸린다. with = 둘째 길 [나라, 땅] 또는 [], more = 모아 올 군사, chief = 불러올 장수
static func force(w: World, by: String, from: String, to: String, with: Array = [], more := 0, chief0 := "") -> Dictionary:
	var p: Dictionary = w.provs[from]
	var own: Array = w.chu_army.chars if Hegemon.on(w) and by == Hegemon.CHU else []
	var cs := w.chars_at(from, by).filter(func(x): return not Plots.shut(w, x) and not x in own)
	if chief0 != "" and not chief0 in cs:
		cs.append(chief0)
	cs.sort_custom(func(a, b): return BattleCalc.lead(w.chars[a]) > BattleCalc.lead(w.chars[b]))
	var n := int((int(p.troops) + more) * NEAR)
	var a := {"faction": by, "from": from, "to": to, "troops": n, "train": float(p.train), "leader": cs[0] if not cs.is_empty() else "",
		"lieuts": cs.slice(1, 1 + BattleCalc.MAX_LIEUTS), "road": w.road(from, to).get("kind", ""), "surprise": false}
	if Plots.baited(w, to):
		a["trapped"] = true
	if not with.is_empty():
		var q: Dictionary = w.provs[with[1]]
		var m := int(int(q.troops) * FAR)
		a.train = (float(p.train) * n + float(q.train) * m) / maxf(1.0, float(n + m))
		a.troops = n + m
		var chief := ""
		for cid in w.chars_at(with[1], with[0]):
			if not cid in own and not Plots.shut(w, cid) and (chief == "" or BattleCalc.lead(w.chars[cid]) > BattleCalc.lead(w.chars[chief])):
				chief = cid
		a["with"] = {"by": with[0], "from": with[1], "troops": m, "leader": chief}
	return a


## 치는 힘 ÷ 지키는 힘(맡긴 싸움과 같은 셈). 골짜기에 군사를 숨긴 땅은 만만해 보인다
static func ratio(w: World, a: Dictionary) -> float:
	var att := BattleCalc.attacker_side(w, a)
	att["trapped"] = false
	var def := BattleCalc.defender_side(w, a.to)
	var r := BattleCalc.power(w, att, float(a.troops)) / maxf(BattleCalc.power(w, def, float(def.troops)), 1.0)
	return r * (Plots.BAIT_PULL if a.get("trapped", false) else 1.0)


## 그 성에서 그 땅으로 지금 군사를 낼 수 있는가
static func able(w: World, by: String, from: String, to: String, least := 4000) -> bool:
	return w.provs.has(from) and w.owner(from) == by and w.is_mine(to) and w.at_war(by, w.player) and int(w.provs[from].troops) >= least and not w.provs[from].offmap \
		and to in w.neighbors(from) and not Plots.cut_off(w, from) and not Plots.fooled(w, by) and not (by == Hegemon.CHU and Hegemon.quiet(w)) and not AI._bluffed(w, to)


## 낌새의 둘째 길이 아직 열려 있으면 [나라, 땅]. 그 성을 우리가 빼앗았거나 군사가 빠졌으면 []
static func other(w: World, o: Dictionary) -> Array:
	return o.with if not o.with.is_empty() and able(w, o.with[0], o.with[1], o.to, FAR_MIN) else []


## 둘째 길: 그 땅에 닿는 다른 성 가운데 군사가 가장 많은 곳. [나라, 땅] 또는 []
static func second(w: World, by: String, from: String, to: String) -> Array:
	var best := []
	var bn := 0
	for q in w.neighbors(to):
		var o := w.owner(q)
		if q == from or o == w.player or not able(w, o, q, to, FAR_MIN) or AI.gathering(w, o):
			continue
		if int(w.provs[q].troops) > bn:
			bn = int(w.provs[q].troops)
			best = [o, q]
	return best


## 굳은 마음의 문턱: 더 오래 조용하면 조금 더 무릅쓴다
static func floor_of(w: World) -> float:
	return BENT_FLOOR - 0.04 * clampi(lull(w) - pace(w), 0, 2)


## 마음은 굳혔는데 모자란 나라: 우리와 맞닿은 가장 큰 성에서 금을 풀어 군사를 모은다(지도에서 불어나는 것이 보인다)
static func muster(w: World, by: String) -> void:
	if not due(w) or Plots.fooled(w, by) or AI.gathering(w, by) or not w.omens.is_empty():
		return
	var at := ""
	for from in w.provs_of(by):
		if w.neighbors(from).any(func(t): return able(w, by, from, t, 1000)) and (at == "" or int(w.provs[from].troops) > int(w.provs[at].troops)):
			at = from
	var f: Dictionary = w.factions[by]
	if at == "" or int(f.gold) < MUSTER_GOLD:
		return
	f.gold = int(f.gold) - MUSTER_GOLD
	w.provs[at].troops = int(w.provs[at].troops) + MUSTER
	w.say("%s군이 %s에 군사를 모은다. 곧 쳐들어올 것이다." % [w.fname(by), w.pname(at)], "omen")


## 이 나라가 우리 땅 가운데 노릴 만한 곳(ai.gd의 _attack이 부른다). need = 그 나라가 앞서야 하는 힘
static func scout(w: World, by: String, need: float) -> Dictionary:
	if Plots.fooled(w, by) or (by == Hegemon.CHU and Hegemon.quiet(w)) or AI.gathering(w, by):
		return {}
	var k := brave(w, by, need)
	var best := {}
	var bent := due(w)
	for from in w.provs_of(by):
		var near := w.neighbors(from).filter(func(t): return w.is_mine(t) and omen_at(w, t).is_empty())
		if near.is_empty():
			continue
		var sp := spares(w, by, from)
		var chief := captain(w, by, from)
		for to in near:
			if not able(w, by, from, to, 4000 - mini(3000, _sum(sp))):
				continue
			var with := []
			var call := []
			var who := ""
			var r := ratio(w, force(w, by, from, to))
			if r <= k and not (sp.is_empty() and chief == ""):
				# 한 성으로 모자라면 뒤의 성에서 모은다. 넉넉해질 만큼만
				who = chief
				var left := sp.duplicate()
				while r <= k * AMPLE and not left.is_empty():
					call.append(left.pop_front())
					r = ratio(w, force(w, by, from, to, [], _sum(call), who))
				if call.is_empty():
					r = ratio(w, force(w, by, from, to, [], 0, who))
			if r <= k and pace(w) > 0 and quiet(w) >= pace(w) - 1:
				with = second(w, by, from, to)
				call = call.filter(func(x): return with.is_empty() or x[0] != with[1])
				if not with.is_empty():
					r = ratio(w, force(w, by, from, to, with, _sum(call), who))
			if r > (minf(k, floor_of(w)) if bent else k) and r / need > float(best.get("v", 0.0)):
				best = {"by": by, "from": from, "to": to, "with": with, "need": k, "v": r / need, "made": w.now()}
				if bent:
					best["bent"] = true
					best["need"] = BENT_SAFE
				if not call.is_empty():
					best["call"] = call
				if who != "":
					best["who"] = who
	return best


## 낌새를 보인 달에 군사와 장수가 떠날 성으로 정말 모인다(지도에서 그 성의 군사가 불어난다)
static func gather(w: World, o: Dictionary) -> void:
	var p: Dictionary = w.provs[o.from]
	for x in o.get("call", []):
		if w.owner(x[0]) != o.by:
			continue
		var q: Dictionary = w.provs[x[0]]
		var n := mini(int(x[1]), maxi(0, int(q.troops) - 1000))
		var t := int(p.troops)
		p.train = (t * float(p.train) + n * float(q.train)) / maxf(1.0, float(t + n))
		p.troops = t + n
		q.troops = int(q.troops) - n
	var who: String = o.get("who", "")
	if who != "" and w.active(who) and w.chars[who].faction == o.by:
		var was: String = w.chars[who].at
		w.chars[who].at = o.from
		if w.provs.has(was) and w.provs[was].governor == who:
			w.provs[was].governor = BattleCalc.best_governor(w, was, o.by)
	o["mass"] = _sum(o.get("call", []))
	o.erase("call")


## 적의 차례가 끝날 때: 노린 나라들 가운데 가장 유리한 하나만 낌새를 보인다
static func settle(w: World, seen: Array) -> void:
	if seen.is_empty() or not open(w):
		return
	seen.sort_custom(func(a, b): return a.v > b.v)
	for o in seen:
		if not open(w):
			return
		if w.owner(o.from) != o.by or not w.is_mine(o.to) or not omen_at(w, o.to).is_empty():
			continue
		o.erase("v")
		gather(w, o)
		w.omens.append(o)
		w.say(say(w, o), "omen")


## 때가 된 노림: 다시 재어 치거나 돌아선다. 쳐들어오면 그 공격을, 아니면 빈 것을 돌려준다
static func ripen(w: World, by: String) -> Dictionary:
	for o in w.omens.duplicate():
		if o.by != by or int(o.made) >= w.now():
			continue
		w.omens.erase(o)
		if not w.is_mine(o.to):
			continue
		var from: String = o.from
		if not able(w, by, from, o.to):
			# 떠나려던 성이 흔들렸으면 그 땅에 닿는 제 나라의 다른 성에서
			from = ""
			for q in w.neighbors(o.to):
				if w.owner(q) == by and able(w, by, q, o.to) and (from == "" or int(w.provs[q].troops) > int(w.provs[from].troops)):
					from = q
		if from == "":
			w.say("%s 노리던 %s군이 움직이지 못했다." % [World.eul(w.pname(o.to)), w.fname(by)], "luck")
			w.flags["_struck"] = w.now() - 1
			continue
		var with := other(w, o)
		if not with.is_empty() and with[1] == from:
			with = []
		var a := force(w, by, from, o.to, with)
		if o.get("bent", false):
			return trim(w, a, maxf(float(o.need), 1.0))
		if int(w.provs[o.to].troops) >= int(o.get("ask", 1 << 30)) or ratio(w, a) <= float(o.need):
			var b := swerve(w, o, from)
			if not b.is_empty():
				w.say("%s군이 %s 단단한 것을 보고 %s 쪽으로 길을 틀었다." % [w.fname(by), World.i_ga(w.pname(o.to)), w.pname(b.to)], "omen")
				return trim(w, b, float(o.need))
			w.say("%s 노리던 %s군이 우리 군사를 보고 돌아섰다." % [World.eul(w.pname(o.to)), w.fname(by)], "luck")
			w.stats["warded"] = int(w.stats.get("warded", 0)) + 1
			w.flags["_struck"] = w.now() - 1
			continue
		return trim(w, a, float(o.need))
	return {}


## 노린 땅이 차 있을 때 틀 곳: 떠나는 성에서 바로 닿는 우리 땅 가운데 가장 얇은 하나. [땅, 막는 군사] 또는 []
static func aside(w: World, o: Dictionary) -> Array:
	if not Lords.on(w) or o.get("bent", false) or not w.provs.has(o.from) or w.owner(o.from) != o.by:
		return []
	var best := []
	var bv := 0.0
	for to in w.neighbors(o.from):
		if to == o.to or not w.is_mine(to) or not omen_at(w, to).is_empty() or not able(w, o.by, o.from, to):
			continue
		var r := ratio(w, force(w, o.by, o.from, to))
		if r > bv:
			bv = r
			best = [to, _reckon(w, {"by": o.by, "from": o.from, "to": to, "with": [], "need": o.need})]
	return best if not best.is_empty() and int(best[1]) > 0 else []


## 길을 튼다: 달이 열릴 때 알려 준 그 땅(alt)으로만, 알려 준 수를 채우지 못했을 때만
static func swerve(w: World, o: Dictionary, from: String) -> Dictionary:
	var alt: Array = o.get("alt", [])
	if alt.is_empty() or from != o.from or not able(w, o.by, from, alt[0]) or int(w.provs[alt[0]].troops) >= int(alt[1]):
		return {}
	var a := force(w, o.by, from, alt[0])
	return a if ratio(w, a) > float(o.need) else {}


## 튼 길의 낌새: 책사의 조언과 옆 칸이 여느 낌새처럼 다룬다(beside = 처음 노린 땅). 틀 곳이 없으면 빈 것
static func alt_omen(w: World, o: Dictionary) -> Dictionary:
	var alt: Array = o.get("alt", [])
	if alt.is_empty() or not w.is_mine(alt[0]) or not able(w, o.by, o.from, alt[0]) or not omen_at(w, alt[0]).is_empty():
		return {}
	return {"by": o.by, "from": o.from, "to": alt[0], "with": [], "need": o.need, "made": o.made, "ask": int(alt[1]), "beside": o.to}


## 노린 땅이 찼는데 틀 곳은 비어 있는 낌새(이대로 두면 그리로 온다). 아니면 빈 것
static func turning(w: World, o: Dictionary) -> Dictionary:
	if int(w.provs[o.to].troops) < enough(w, o):
		return {}
	var b := alt_omen(w, o)
	return b if not b.is_empty() and int(w.provs[b.to].troops) < int(b.ask) else {}


## 그 땅에 걸린 낌새: 바로 노리는 것, 없으면 막힌 뒤 길을 틀어 올 수 있는 것
static func eye(w: World, pid: String) -> Dictionary:
	var o := omen_at(w, pid)
	if not o.is_empty():
		return o
	for x in w.omens:
		var b := alt_omen(w, x)
		if not b.is_empty() and b.to == pid:
			return b
	return {}


## 임금의 판에서는 이길 만큼만 데리고 온다(제 땅을 비우지 않는다): 작은 나라에도 막을 틈이 있다
static func trim(w: World, a: Dictionary, need: float) -> Dictionary:
	if not (Lords.on(w) or due(w)) or a.has("with"):
		return a
	var r := ratio(w, a)
	if r > need * JUST:
		a.troops = maxi(mini(int(a.troops), 5000), int(float(a.troops) * need * JUST / r))
	return a


## 떠난 군사를 그 성(들)에서 던다
static func depart(w: World, a: Dictionary) -> void:
	var m := int(a.get("with", {}).get("troops", 0))
	w.provs[a.from].troops = maxi(0, int(w.provs[a.from].troops) - (int(a.troops) - m))
	if m > 0:
		w.provs[a.with.from].troops = maxi(0, int(w.provs[a.with.from].troops) - m)
	struck(w)


## 둘이 함께 온 군사 가운데 남은 사람들이 저마다 돌아간다: n명 가운데 둘째 길의 몫을 돌려보내고, 첫째 길의 몫을 돌려준다
static func part(w: World, a: Dictionary, n: int) -> int:
	if not a.has("with"):
		return n
	var m := int(float(n) * float(a.with.troops) / maxf(1.0, float(a.troops)))
	if w.owner(a.with.from) == a.with.by:
		w.provs[a.with.from].troops = int(w.provs[a.with.from].troops) + m
	return n - m


## 이만큼 군사가 있으면 오지 않는다. 한 번 알려 준 수(ask)는 지킨다: 채운 뒤에 적이 불어나도 더 부르지 않고, 줄면 줄여 준다
static func enough(w: World, o: Dictionary) -> int:
	if o.get("bent", false):
		if not o.has("ask"):
			o["ask"] = _safe(w, o)
		return int(o.ask)
	var n := _reckon(w, o)
	if n < int(o.get("ask", n + 1)):
		o["ask"] = n
	return int(o.ask)


## 달이 열릴 때: 우리에게 알려 줄 수와, 막히면 틀 곳을 지금의 천하로 새로 센다
static func pledge(w: World) -> void:
	for o in w.omens:
		o.erase("ask")
		enough(w, o)
		o["alt"] = aside(w, o)


## 굳은 마음으로 오는 적을 정말 막아 내는 군사: 힘의 셈으로 어림잡고, 싸움을 굴려 보아 모자라면 늘린다(정형처럼 꾀가 걸린 땅은 힘만으로 모른다)
static func _safe(w: World, o: Dictionary) -> int:
	var n := _reckon(w, o)
	if n <= 0:
		return n
	var a := trim(w, force(w, o.by, o.from, o.to, other(w, o)), 1.0)
	var p: Dictionary = w.provs[o.to]
	var t: int = int(p.troops)
	for i in 6:
		p.troops = n
		if BattleCalc.odds(w, a, 40) <= 0.3:
			break
		n = int(ceilf(n * 1.3 / 500.0)) * 500
	p.troops = t
	return n


## 그 땅의 지금 장수와 성벽으로 센 수. 셈이 끝나면 그대로 되돌린다
static func _reckon(w: World, o: Dictionary) -> int:
	if not able(w, o.by, o.from, o.to):
		return 0
	var a := force(w, o.by, o.from, o.to, other(w, o))
	var p: Dictionary = w.provs[o.to]
	var t: int = int(p.troops)
	var lo := 0
	var hi := 400          # 백 명 단위
	while lo < hi:
		var mid := (lo + hi) / 2
		p.troops = mid * 100
		if ratio(w, a) <= float(o.need):
			hi = mid
		else:
			lo = mid + 1
	p.troops = t
	return int(ceilf(lo / 5.0)) * 500


## 낌새 한 줄
static func say(w: World, o: Dictionary) -> String:
	# 달 끝에 적히고 달이 바뀐 뒤에 읽힌다. 「다음 달 끝」이라 하면 한 달 늦게 알아듣는다
	var when := "%d월 끝에 온다" % (posmod(int(o.made), 12) + 1)
	if o.get("bent", false):
		when = "군사를 채워도 %d월 끝에는 온다" % (posmod(int(o.made), 12) + 1)
	if not o.with.is_empty():
		var who := "%s의 %s 군사와 %s 군사가 두 길로" % [w.fname(o.by), w.pname(o.from), w.pname(o.with[1])] if o.with[0] == o.by \
			else "%s %s 손을 잡고" % [World.wa(w.fname(o.by)), World.i_ga(w.fname(o.with[0]))]
		return "%s %s 노린다. %s." % [who, World.eul(w.pname(o.to)), when]
	return "%s의 %s 군사가 %s 노린다. %s." % [w.fname(o.by), w.pname(o.from), World.eul(w.pname(o.to)), when]


## 「다음 달」 줄에 쓸 짧은 글: 얼마를 채우면 오지 않는가
static func line(w: World, o: Dictionary) -> String:
	var n := enough(w, o)
	var with := other(w, o)
	var who := w.fname(o.by) if with.is_empty() or with[0] == o.by else "%s·%s" % [w.fname(o.by), w.fname(with[0])]
	var head := "%s군이 %s %s" % [who, World.eul(w.pname(o.to)), "두 길로 노린다" if not with.is_empty() else "노린다"]
	if o.get("bent", false):
		return head + (" — 꼭 온다. 이만한 군사면 넉넉히 막는다" if n <= int(w.provs[o.to].troops) else " — 꼭 온다. 군사 %s이면 넉넉히 막는다" % Rules.fmt(n))
	if n <= int(w.provs[o.to].troops):
		return head + " — 이만한 군사면 오지 못한다"
	return head + " — 군사 %s이면 오지 않는다" % Rules.fmt(n)


## 「다음 달」 줄의 둘째 글: 막히면 어디로 트는가
static func alt_line(w: World, b: Dictionary) -> String:
	return "%s 막히면 %s군이 %s 틀 수 있다 — 군사 %s이면 막는다" % [World.i_ga(w.pname(b.beside)), w.fname(b.by), World.ro(w.pname(b.to)), Rules.fmt(int(b.ask))]


# ---------- 약탈 ----------
## 달이 바뀐 뒤: 큰 군사가 오지 않는 사이를 작은 기병이 메운다
static func month(w: World) -> void:
	w.omens = w.omens.filter(func(o): return w.is_mine(o.to) and w.alive(o.by) and w.at_war(o.by, w.player))
	if pace(w) == 0 or w.ended != "" or quiet(w) < 1 or w.now() - int(w.flags.get("_raided", w.began - 1)) < RAID_GAP:
		return
	var spots := []
	for pid in w.provs_of(w.player):
		var by := raider(w, pid)
		if by != "" and omen_at(w, pid).is_empty():
			spots.append([pid, by])
	if spots.is_empty() or not w.roll(RAID_CHANCE):
		return
	var x: Array = w.pick(spots)
	w.flags["_raided"] = w.now()
	raid(w, x[0], x[1])


## 그 땅을 약탈하러 올 사람들: 맞닿은 적, 가을과 겨울의 북쪽 땅이면 흉노. "" = 없다
static func raider(w: World, pid: String) -> String:
	var by := ""
	var most := 4000
	for q in w.neighbors(pid):
		var o := w.owner(q)
		if o != w.player and w.at_war(o, w.player) and not w.provs[q].offmap and int(w.provs[q].troops) > most and not (o == Hegemon.CHU and Hegemon.quiet(w)) and not Lords.truce(w, o):
			most = int(w.provs[q].troops)
			by = o
	return "hu" if by == "" and pid in NORTH and w.month in NORTH_MONTHS else by


## 태수가 약탈을 막을 가망: 그 사람의 무력이나 지략, 성에 남은 군사, 관문의 결
static func ward(w: World, pid: String) -> float:
	var p: Dictionary = w.provs[pid]
	var g: String = Rules.valid_governor(w, pid)
	var v := 0.18 if g == "" else 0.3 + (BattleCalc.might(w.chars[g]) - 55.0) / 90.0
	v += clampf(float(p.troops) / 30000.0, 0.0, 0.3) + (0.1 if Rules.style(w, pid) == "關" else 0.0) + (0.05 if Rules.count(p, "wall") > 0 else 0.0)
	return clampf(v, 0.08, 0.95)


static func raid(w: World, pid: String, by: String) -> void:
	var p: Dictionary = w.provs[pid]
	var g: String = Rules.valid_governor(w, pid)
	var band := "흉노의 말 탄 무리" if by == "hu" else "%s의 기병" % w.fname(by)
	w.stats["raids"] = int(w.stats.get("raids", 0)) + 1
	if w.roll(ward(w, pid)):
		w.stats["raids_off"] = int(w.stats.get("raids_off", 0)) + 1
		p.train = minf(Rules.TRAIN_CAP, float(p.train) + 1.0)
		if g != "":
			w.chars[g].merit = int(w.chars[g].merit) + 1
		w.say("%s %s 들판에 내려왔으나 %s 쫓아냈다. (훈련 +1%s)" % [World.i_ga(band), w.pname(pid), World.i_ga(w.cname(g)) if g != "" else "지키던 군사가", " · 공 +1" if g != "" else ""], "luck")
		return
	var lost := mini(3000, int(w.grain() * 0.07) + 300)
	lost = mini(lost, w.grain())
	w.factions[w.player].grain = w.grain() - lost
	p.support = maxf(0.0, float(p.support) - 3.0)
	w.say("%s %s 들판을 털어 갔다. (곡식 −%s · 민심 −3)%s" % [World.i_ga(band), w.pname(pid), Rules.fmt(lost), "" if g != "" else " 막을 태수가 없었다."], "omen")
