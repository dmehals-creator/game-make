## 지키는 사람을 나누기(M4-9, docs/design.md 0-15절). 적의 장수가 도읍 하나에 몰리고 나머지 성은 비던 것을, 성마다 한 사람은 서게 나눈다.
##   몫(wants)     앞줄(우리 땅이나 싸우는 나라와 맞닿은 성)에 많이, 도읍에 그다음, 뒤의 성에는 한 사람씩
##   처음(open)    판을 열 때 다 나누어 세운다. 그 뒤로는 달마다 몇 사람씩 옮긴다(month): 새로 얻은 성에도 곧 사람이 간다
##   이름 없는 사람  사람이 성보다 적은 나라의 남는 성은 수비대장이 지킨다(warden). 직접 싸우면 그 이름으로 나오고 일기토도 받는다(무력 72쯤)
## 우리 나라의 사람은 건드리지 않는다. 규칙 파일이므로 Game을 부르지 않고, 주사위도 쓰지 않는다.
class_name Garrison
extends RefCounted

const FRONT := 3.0
const SEAT := 1.0
const REAR := 0.35
const MOST := 7                  # 한 성에 이보다 많이 모이지 않는다(갈 다른 성이 있을 때)
const SAGE := 85                 # 지략이 이만한 책사는 임금 곁을 떠나지 않는다


## 이 나라의 성에 있는 사람 모두(패왕의 본군 · 묶인 사람은 빼고)
static func here(w: World, fid: String) -> Array:
	var own: Array = w.chu_army.get("chars", []) if fid == "chu" else []
	return w.chars_of(fid).filter(func(x): return not x in own and not Plots.shut(w, x) and w.provs.has(w.chars[x].at) and w.owner(w.chars[x].at) == fid)


## 자리를 옮기지 않는 사람: 임금과, 그 곁의 책사
static func stays(w: World, cid: String) -> bool:
	var c: Dictionary = w.chars[cid]
	return w.is_lord(cid) or int(c["int"]) >= SAGE and int(c["str"]) < 46 and c.at == w.chars.get(w.lord(c.faction), {}).get("at", "")


## 앞줄인가: 우리 땅이나 싸우는 나라와 맞닿은 성
static func front(w: World, pid: String, fid: String) -> bool:
	return w.neighbors(pid).any(func(q): return w.owner(q) != fid and not w.provs[q].offmap and (w.is_mine(q) or w.at_war(fid, w.owner(q))))


## 성마다 몇 사람이 서면 좋은가
static func wants(w: World, fid: String, n: int) -> Dictionary:
	var out := {}
	var ps := w.provs_of(fid).filter(func(p): return not w.provs[p].offmap)
	if ps.is_empty():
		return out
	var home := Events.capital(w, fid)
	var sum := 0.0
	var v := {}
	var calm: bool = not ps.any(func(p): return front(w, p, fid))          # 싸울 데가 없는 나라는 고르게
	for p in ps:
		v[p] = (1.0 if calm else FRONT if front(w, p, fid) else REAR) + (SEAT if p == home else 0.0)
		sum += v[p]
	# 한 사람씩 먼저(모자라면 앞줄과 도읍부터), 나머지는 무게대로
	ps.sort_custom(func(a, b): return v[a] > v[b] if v[a] != v[b] else a < b)
	var left := n
	for p in ps:
		out[p] = 1 if left > 0 else 0
		left -= int(out[p])
	var rest := left
	for p in ps:
		var k := mini(left, mini(MOST - int(out[p]), roundi(rest * float(v[p]) / sum)))
		out[p] += maxi(0, k)
		left -= maxi(0, k)
	var i := 0
	while left > 0 and i < 400:
		var p: String = ps[i % ps.size()]
		if out[p] < MOST or i >= ps.size() * MOST:
			out[p] += 1
			left -= 1
		i += 1
	return out


## 한 사람을 옮긴다: 가장 남는 성에서 가장 모자란 성으로. 옮길 것이 없으면 ""
static func step(w: World, fid: String) -> String:
	var cs := here(w, fid)
	var ps := w.provs_of(fid).filter(func(p): return not w.provs[p].offmap)
	if cs.is_empty() or ps.size() < 2:
		return ""
	var at := {}
	for p in ps:
		at[p] = []
	for c in cs:
		if at.has(w.chars[c].at):
			at[w.chars[c].at].append(c)
	var want := wants(w, fid, cs.size())
	var to := ""
	var lack := 0.0
	for p in ps:
		var d := float(int(want[p]) - at[p].size()) + (5.0 if at[p].is_empty() and int(want[p]) > 0 else 0.0)          # 빈 성부터
		if d > lack:
			lack = d
			to = p
	if to == "":
		return ""
	var near := steps(w, fid, to)
	var from := ""
	var best := 0.0
	for p in ps:
		var over := float(at[p].size() - int(want[p]))
		if p == to or over <= 0.0 or at[p].all(func(x): return stays(w, x)):
			continue
		var s := over - 0.25 * float(near.get(p, 9))          # 많이 남는 곳에서, 되도록 가까운 곳에서
		if from == "" or s > best:
			best = s
			from = p
	if from == "":
		return ""
	var pool: Array = at[from].filter(func(x): return not stays(w, x))
	# 앞줄에는 군사를 잘 부리는 사람이, 뒤의 성에는 덜 이름난 사람이 간다
	var lead_first := front(w, to, fid)
	pool.sort_custom(func(a, b): return _worth(w, a, lead_first) > _worth(w, b, lead_first))
	var who: String = pool[0]
	# 떠나는 성에 앞장설 사람 하나는 남긴다
	if pool.size() > 1 and front(w, from, fid) and not lead_first and fights(w, who) and pool.filter(func(x): return fights(w, x)).size() < 2:
		who = pool[1]
	w.chars[who].at = to
	if w.provs[from].governor == who:
		w.provs[from].governor = BattleCalc.best_governor(w, from, fid)
	if w.provs[to].governor == "" or not w.active(w.provs[to].governor) or w.chars[w.provs[to].governor].at != to:
		w.provs[to].governor = BattleCalc.best_governor(w, to, fid)
	return who


static func fights(w: World, cid: String) -> bool:
	return int(w.chars[cid]["str"]) >= 60


static func _worth(w: World, cid: String, at_front: bool) -> float:
	var c: Dictionary = w.chars[cid]
	if at_front:
		return BattleCalc.lead(c) + (12.0 if fights(w, cid) else 0.0)
	return 0.4 * float(c.pol) - BattleCalc.might(c) + (6.0 if fights(w, cid) else 0.0)


## 제 땅만 밟고 가는 걸음 수
static func steps(w: World, fid: String, from: String) -> Dictionary:
	var out := {from: 0}
	var q := [from]
	while not q.is_empty():
		var cur: String = q.pop_front()
		for n in w.neighbors(cur):
			if not out.has(n) and w.owner(n) == fid:
				out[n] = int(out[cur]) + 1
				q.append(n)
	return out


## 판을 열 때: 우리 나라를 뺀 모든 나라가 사람을 나누어 세운다
static func open(w: World) -> void:
	if w.old:
		return
	for fid in w.factions:
		if fid == w.player or not w.alive(fid):
			continue
		var guard := 0
		while step(w, fid) != "" and guard < 60:
			guard += 1


## 달마다: 큰 나라는 몇 사람씩
static func month(w: World, fid: String) -> void:
	if w.old:
		return
	for i in 1 + w.provs_of(fid).size() / 4:
		if step(w, fid) == "":
			return


## 이름난 장수가 없는 적의 성을 지키는 사람의 이름("" = 지키는 사람이 있거나 우리 땅)
static func warden(w: World, pid: String) -> String:
	if w.old or w.is_mine(pid) or w.owner(pid) == "" or not w.chars_at(pid, w.owner(pid)).is_empty():
		return ""
	return "%s 수비대장" % w.pname(pid)


## 이름난 장수 없이 쳐들어온 군사를 이끄는 사람의 이름
static func vanguard(w: World, fid: String) -> String:
	return "" if w.old else "%s군 선봉장" % w.fname(fid)
