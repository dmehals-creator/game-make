## 태수의 사연(guests.json의 tales, 버릇마다 넷). 기연(encounters.gd)과 같은 꼴 · 같은 셈이다. 설계는 docs/design.md 0-12절 마.
## 숙제가 되지 않게: 한 달에 많아야 하나, 처음 두 달은 없고, 큰 이야기 · 기연 · 손님이 있는 달에는 없다. 단추로만 알리고(緣), 그냥 달을 넘기면 태수가 스스로 정한다.
class_name Tales
extends RefCounted

const CHANCE := 0.75
const REST := 1                   # 한 번 있으면 이만큼은 쉰다


static func find(id: String) -> Dictionary:
	for t in Guests.data().tales:
		if t.id == id:
			return t
	return {}


static func month(w: World) -> void:
	w.tale = {}
	if w.old or w.ended != "" or w.played() < 2:
		return
	if not w.guests.here.is_empty() or w.meets.any(func(m): return int(m.get("since", 0)) == w.now()):
		return
	if w.now() - int(w.told.get("_at", Plots.NEVER)) <= REST or not w.roll(CHANCE):
		return
	var cands := []
	for pid in w.provs_of(w.player):
		var g := Rules.valid_governor(w, pid)
		if g == "" or w.is_lord(g):
			continue
		var way := Guests.way(g)
		for t in Guests.data().tales:
			if t.way == way and not w.told.has(t.id) and fits(w, pid, t.when):
				cands.append({"id": t.id, "at": pid, "cid": g})
	if cands.is_empty():
		return
	w.tale = w.pick(cands)
	w.told["_at"] = w.now()
	w.told[w.tale.id] = w.now()


static func fits(w: World, pid: String, when: Dictionary) -> bool:
	var p: Dictionary = w.provs[pid]
	for k in when:
		var ok := true
		match k:
			"fac":
				for f in when.fac:
					ok = ok and Rules.count(p, f) >= int(when.fac[f])
			"support_gt":
				ok = float(p.support) > float(when[k])
			"support_lt":
				ok = float(p.support) < float(when[k])
			"grain_gt":
				ok = w.grain() > int(when[k])
			"month":
				ok = when.month.any(func(m): return int(m) == w.month)
			"front":
				ok = Rules.is_front(w, pid)
			"after_battle":
				ok = int(w.stats.won) + int(w.stats.lost) > 0 and w.now() - int(p.taken) <= 6 and int(p.taken) != 0
		if not ok:
			return false
	return true


## 고를 수 없는 까닭("" = 된다)
static func can(w: World, ch: Dictionary) -> String:
	if w.gold() < int(ch.get("cost", 0)):
		return "돈이 모자란다(%d금)" % int(ch.cost)
	if w.grain() < int(ch.get("cost_grain", 0)):
		return "곡식이 모자란다(%s석)" % Rules.fmt(int(ch.cost_grain))
	return ""


## 고른 것을 한다. {text, got}
static func choose(w: World, idx: int, own := false) -> Dictionary:
	if w.tale.is_empty():
		return {}
	var x: Dictionary = w.tale
	var t := find(x.id)
	w.tale = {}
	if t.is_empty() or not w.chars.has(x.cid):
		return {}
	var ch: Dictionary = t.choices[clampi(idx, 0, t.choices.size() - 1)]
	if can(w, ch) != "":
		return {}
	var f: Dictionary = w.factions[w.player]
	f.gold = w.gold() - int(ch.get("cost", 0))
	f.grain = w.grain() - int(ch.get("cost_grain", 0))
	var end: Dictionary = ch.ok
	if ch.has("stat") and int(w.chars[x.cid][ch.stat]) < int(ch.get("need", 0)) and ch.has("no"):
		end = ch.no
	var effects: Array = end.get("effects", []).duplicate(true)
	for e in effects:
		if e.has("later"):
			e.later.text = Encounters.fill(w, e.later.text, x.at, x.cid)
	var got := Encounters.apply(w, x.at, x.cid, effects)
	var label := Encounters.fill(w, ch.label, x.at, x.cid)
	w.say("%s의 사연 「%s」 — %s" % [w.pname(x.at), t.title, label] + ("(태수가 정했다)" if own else ""), "econ" if own else "meet")
	w.stats["tales"] = int(w.stats.get("tales", 0)) + 1
	return {"text": Encounters.fill(w, end.text, x.at, x.cid), "got": got, "label": label}


## 창을 닫거나 봇이 넘기면 태수가 스스로 정한다: 값이 되는 첫째 것
static func settle(w: World) -> Dictionary:
	if w.tale.is_empty():
		return {}
	var t := find(w.tale.id)
	for i in t.get("choices", []).size():
		if can(w, t.choices[i]) == "":
			return choose(w, i, true)
	w.tale = {}
	return {}
