## 기연과 보물(data/encounters.json). 우리 땅에 뜻밖의 만남이 찾아와 석 달쯤 머문다.
## 할 일을 쓰지 않고, 놓쳐도 손해가 없다. 간 사람의 능력으로 결과가 갈리고, 얻은 것은 간 사람이 지닌다.
## 보물이 직접 싸움에서 내는 힘(perk)은 battle.gd · companion.gd가 전투 설정의 relics로 읽는다.
class_name Encounters
extends RefCounted

const PATH := "res://data/encounters.json"
const STAY := 3
const MAX_OPEN := 2
const CHANCE := 0.55
const STAT_NAMES := {"str": "무력", "int": "지략", "pol": "정치", "cha": "매력", "gi": "의리"}
const PROV_NAMES := {"support": "민심", "wall": "성벽", "train": "훈련"}

static var _d: Dictionary = {}


static func data() -> Dictionary:
	if _d.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_d = d
	return _d


static func meet(id: String) -> Dictionary:
	for m in data().get("meets", []):
		if m.id == id:
			return m
	return {}


## 그 시대의 기연에서 얻을 수 있는 보물들(기록첩)
static func treasures_in(scen: String) -> Array:
	var got := {}
	for m in data().get("meets", []):
		if m.get("scen", scen) != scen:
			continue
		for ch in m.choices:
			for side in ["ok", "no"]:
				for ef in ch.get(side, {}).get("effects", []):
					if ef.has("treasure"):
						got[ef.treasure] = true
	return data().get("treasures", {}).keys().filter(func(x): return got.has(x))


static func relic(id: String) -> Dictionary:
	return data().get("treasures", {}).get(id, {})


static func relics_of(w: World, cid: String) -> Array:
	if cid == "" or not w.chars.has(cid):
		return []
	return w.chars[cid].get("relics", [])


## 이어지는 이야기로 지니고 갈 보물 {사람: [보물]} — 우리 편이 지닌 것과 곳간의 것("")
static func pack(w: World) -> Dictionary:
	var out := {}
	if not w.vault.is_empty():
		out[""] = w.vault.duplicate()
	for cid in w.chars:
		if w.active(cid) and w.chars[cid].faction == w.player and not relics_of(w, cid).is_empty():
			out[cid] = relics_of(w, cid).duplicate()
	return out


## 새 시대에서 보따리를 푼다: 그 사람이 여기서도 우리 편이면 그대로 지니고, 아니면 곳간에 든다
static func unpack(w: World, bag: Dictionary) -> void:
	for cid in bag:
		for r in bag[cid]:
			if relic(r).is_empty():
				continue
			if cid != "" and w.active(cid) and w.chars[cid].faction == w.player:
				give(w, cid, r)
			elif not r in w.vault:
				w.vault.append(r)


## 지닌 보물을 글로: "한신 「밤에 우는 검」 · 번쾌 「…」 · 그 밖에 2개"
static func pack_text(w: World, bag: Dictionary, most: int = 3) -> String:
	var all := []
	for cid in bag:
		for r in bag[cid]:
			all.append("%s 「%s」" % [w.cname(cid) if w.chars.has(cid) else "곳간의", relic(r).get("name", r)])
	var more := all.size() - most
	return " · ".join(all.slice(0, most)) + (" · 그 밖에 %d개" % more if more > 0 else "")


## 이 기연이 주는 보물을 누군가 벌써 지니고 있는가(앞 시대에서 지니고 온 것)
static func _owned(w: World, m: Dictionary) -> bool:
	for ch in m.get("choices", []):
		for ef in ch.get("ok", {}).get("effects", []):
			if ef.has("treasure") and (ef.treasure in w.vault or w.chars.keys().any(func(c: String) -> bool: return ef.treasure in relics_of(w, c))):
				return true
	return false


## 지금 열려 있는 기연(땅마다 하나까지): [{id, at, until}]
static func open_at(w: World, pid: String) -> Dictionary:
	for m in w.meets:
		if m.at == pid:
			return m
	return {}


static func find_open(w: World, id: String) -> Dictionary:
	for m in w.meets:
		if m.id == id:
			return m
	return {}


# ---------- 달마다 ----------
static func month(w: World) -> void:
	# 약속한 날이 된 것
	for l in w.later.duplicate():
		if int(l.t) > w.now():
			continue
		w.later.erase(l)
		w.say(l.text, "luck")
		apply(w, l.get("at", ""), l.get("cid", ""), l.effects)
	# 떠난 사람들(땅을 잃었거나 때가 지남)
	for m in w.meets.duplicate():
		if int(m.until) < w.now() or not w.is_mine(m.at):
			w.meets.erase(m)
			w.met[m.id] = w.now()
	if w.meets.size() >= MAX_OPEN:
		return
	# 처음 하나는 둘째 달에 꼭 온다
	if not (w.met.is_empty() and w.meets.is_empty()) and not w.roll(CHANCE):
		return
	_arrive(w)


static func _arrive(w: World) -> void:
	var cands := []
	var total := 0.0
	for m in data().get("meets", []):
		if w.met.has(m.id) or not find_open(w, m.id).is_empty():
			continue
		if m.get("scen", w.scen_id) != w.scen_id or _owned(w, m) or m.get("han_only", false) and Lords.on(w):
			continue
		if w.player in m.get("not", []):          # 그 나라에는 맞지 않는 이야기(항우 앞의 홍문)
			continue
		var gone: String = m.get("gone", "")          # 그 나라가 무너진 뒤에만
		if gone != "" and w.factions.has(gone) and w.factions[gone].alive:
			continue
		var fr: Array = m.get("from", [])
		if fr.size() == 2 and w.now() < w.day(fr):
			continue
		var only: String = m.get("only", "")
		if only != "" and (not w.active(only) or w.chars[only].faction != w.player):
			continue
		var spots := _spots(w, m)
		if spots.is_empty():
			continue
		var wt := float(m.get("weight", 1))
		total += wt
		cands.append([m, spots, wt])
	if cands.is_empty():
		return
	var r := w.rng.randf() * total
	var got: Array = cands[cands.size() - 1]
	for c in cands:
		r -= float(c[2])
		if r <= 0.0:
			got = c
			break
	put(w, got[0].id, w.pick(got[1]))


static func _spots(w: World, m: Dictionary) -> Array:
	var out := []
	var at: Array = m.get("at", [])
	for pid in w.provs_of(w.player):
		if w.provs[pid].offmap or not open_at(w, pid).is_empty():
			continue
		if at.is_empty() or pid in at:
			out.append(pid)
	return out


static func put(w: World, id: String, pid: String) -> void:
	w.meets.append({"id": id, "at": pid, "until": w.now() + STAY - 1 + (1 if not w.old and Rules.has_skill_in(w, w.player, "omen") else 0), "since": w.now()})
	w.say("%s: %s" % [w.pname(pid), meet(id).get("sign", "")], "meet")


## 떠나기까지 남은 달(이번 달 포함)
static func left(w: World, m: Dictionary) -> int:
	return maxi(1, int(m.until) - w.now() + 1)


# ---------- 만나러 가기 ----------
## 갈 수 있는 사람: 우리 장수 누구나(왕은 빼고). 정해진 사람이 있으면 그 사람만.
static func goers(w: World, id: String) -> Array:
	var m := meet(id)
	var only: String = m.get("only", "")
	if only != "":
		return [only] if w.active(only) and w.chars[only].faction == w.player else []
	return w.chars_of(w.player).filter(func(x): return not w.is_lord(x))


## 그 사람이 그렇게 했을 때 잘될 가능성(시험이 없는 고르기는 1)
static func chance(w: World, cid: String, ch: Dictionary) -> float:
	if not ch.has("stat"):
		return 1.0
	if cid == "" or not w.chars.has(cid):
		return 0.0
	return clampf(0.5 + (float(w.chars[cid][ch.stat]) - float(ch.need)) / 40.0, 0.08, 0.97)


## 그 고르기에 가장 알맞은 사람
static func best_for(w: World, id: String, ch: Dictionary) -> String:
	var best := ""
	var bv := -1.0
	for cid in goers(w, id):
		var v := chance(w, cid, ch)
		if v > bv or (v == bv and best != "" and ch.has("stat") and int(w.chars[cid][ch.stat]) > int(w.chars[best][ch.stat])):
			bv = v
			best = cid
	return best


static func can_choose(w: World, ch: Dictionary) -> String:
	if int(ch.get("cost", 0)) > w.gold():
		return "돈이 모자란다(%d금)" % int(ch.cost)
	if int(ch.get("cost_grain", 0)) > w.grain():
		return "곡식이 모자란다(%s석)" % Rules.fmt(int(ch.cost_grain))
	return ""


## 잘되면 얻을 만한 것(고르기 아래 작은 글씨). 무엇인지까지는 말하지 않는다.
static func hopes(ch: Dictionary) -> String:
	var out := []
	for ef in ch.get("ok", {}).get("effects", []):
		var t := ""
		if ef.has("treasure"):
			t = "보물"
		elif ef.has("stat"):
			t = STAT_NAMES.get(ef.stat, "")
		elif ef.has("best"):
			t = "숨은 재주"
		elif ef.has("loyalty") or ef.has("all_loyalty") or ef.has("mend"):
			t = "충성"
		elif ef.has("prov"):
			t = PROV_NAMES.get(ef.prov, "") if float(ef.delta) > 0.0 else ""
		elif ef.has("pop"):
			t = "인구"
		elif ef.has("troops"):
			t = "병사"
		elif ef.has("gold") or ef.has("well") or ef.has("later"):
			t = "돈"
		elif ef.has("grain"):
			t = "곡식"
		elif ef.has("chu"):
			t = "초를 흔들기"
		elif ef.has("reveal") or ef.has("reveal_at"):
			t = "숨은 사람"
		elif ef.has("flag"):
			t = {"qin_ghosts": "", "scholars_trust": "인재", "song_master": "계략"}.get(ef.flag, "")
		if t != "" and not (t in out):
			out.append(t)
	return " · ".join(PackedStringArray(out))


## 만난다: {ok, success, text, gains: [글...], relic: 보물 id, title, found: 알게 된 숨은 사람}
static func go(w: World, id: String, cid: String, idx: int) -> Dictionary:
	var o := find_open(w, id)
	var m := meet(id)
	if o.is_empty() or m.is_empty():
		return {"ok": false, "msg": "이미 떠났다"}
	if not (cid in goers(w, id)):
		return {"ok": false, "msg": "갈 수 없는 사람이다"}
	var cs: Array = m.choices
	if idx < 0 or idx >= cs.size():
		return {"ok": false, "msg": "고른 것이 없다"}
	var ch: Dictionary = cs[idx]
	var why := can_choose(w, ch)
	if why != "":
		return {"ok": false, "msg": why}
	var f: Dictionary = w.factions[w.player]
	f.gold = int(f.gold) - int(ch.get("cost", 0))
	f.grain = int(f.grain) - int(ch.get("cost_grain", 0))
	var good := not ch.has("stat") or w.roll(chance(w, cid, ch))
	var res: Dictionary = ch.ok if good else ch.no
	w.meets.erase(o)
	w.met[id] = w.now()
	w.stats["meets"] = int(w.stats.get("meets", 0)) + 1
	var got := {"relic": ""}
	var gains := apply(w, o.at, cid, res.get("effects", []), got)
	w.say("%s — %s. %s" % [m.title, ch.label, "얻은 것이 없다." if gains.is_empty() else " · ".join(PackedStringArray(gains))], "meet")
	return {"ok": true, "success": good, "title": m.title, "text": fill(w, res.text, o.at, cid), "gains": gains, "relic": got.relic, "found": got.get("found", ""), "at": o.at, "cid": cid}


## 글의 {who}·{place}를 채운다. 바로 뒤의 토씨(가·는·를·와)는 이름에 맞게 고친다.
static func fill(w: World, t: String, pid: String, cid: String) -> String:
	var out := t.replace("{place}", w.pname(pid))
	var nm := w.cname(cid) if cid != "" else "누군가"
	for j in [["가 ", World.i_ga(nm)], ["는 ", World.eun(nm)], ["를 ", World.eul(nm)], ["와 ", World.wa(nm)]]:
		out = out.replace("{who}" + String(j[0]), String(j[1]) + " ")
	return Lords.tongue(w, out.replace("{who}", nm))


# ---------- 효과 ----------
## 효과를 넣고, 화면에 보여 줄 글을 돌려준다. got.relic에는 얻은 보물.
static func apply(w: World, pid: String, cid: String, effects: Array, got: Dictionary = {}) -> Array:
	var out := []
	var f: Dictionary = w.factions[w.player]
	var c: Dictionary = w.chars.get(cid, {})
	var p: Dictionary = w.provs.get(pid, {})
	for ef in effects:
		if ef.has("treasure"):
			var id: String = ef.treasure
			if not id in w.vault:
				w.vault.append(id)          # 나라의 곳간으로. 누구에게 줄지는 화면에서(gifts.gd)
			got["relic"] = id
			out.append("보물 「%s」" % relic(id).get("name", id))
		elif ef.has("stat"):
			if not c.is_empty():
				var up := Growth.learn(w, cid, ef.stat, int(ef.n))
				if up != 0:
					out.append("%s의 %s %+d (지금 %d)" % [c.name, STAT_NAMES.get(ef.stat, ""), up, int(c[ef.stat])])
		elif ef.has("best"):
			if not c.is_empty():
				var k := "str"
				for s in ["int", "pol", "cha"]:
					if int(c[s]) > int(c[k]) and int(c[s]) < 100:
						k = s
				var up := Growth.learn(w, cid, k, int(ef.best))
				if up > 0:
					out.append("%s의 %s +%d (지금 %d)" % [c.name, STAT_NAMES[k], up, int(c[k])])
		elif ef.has("loyalty"):
			if not c.is_empty():
				c.loyalty = mini(100, int(c.loyalty) + int(ef.loyalty))
				out.append("%s의 충성 +%d" % [c.name, int(ef.loyalty)])
		elif ef.has("all_loyalty"):
			for x in w.chars_of(w.player):
				w.chars[x].loyalty = mini(100, int(w.chars[x].loyalty) + int(ef.all_loyalty))
			out.append("모든 장수의 충성 +%d" % int(ef.all_loyalty))
		elif ef.has("mend"):
			var low := ""
			for x in w.chars_of(w.player):
				if w.is_lord(x) or World.steadfast(w.chars[x]):
					continue
				if low == "" or int(w.chars[x].loyalty) < int(w.chars[low].loyalty):
					low = x
			if low != "":
				w.chars[low].loyalty = mini(100, int(w.chars[low].loyalty) + int(ef.mend))
				out.append("%s의 충성 +%d (지금 %d)" % [w.cname(low), int(ef.mend), int(w.chars[low].loyalty)])
		elif ef.has("prov"):
			if not p.is_empty():
				p[ef.prov] = clampf(float(p[ef.prov]) + float(ef.delta), 0.0, 100.0)
				out.append("%s의 %s %s%d" % [p.name, PROV_NAMES.get(ef.prov, ""), "+" if float(ef.delta) >= 0.0 else "−", absi(int(ef.delta))])
		elif ef.has("pop"):
			if not p.is_empty():
				p.pop = float(p.pop) + float(ef.pop)
				out.append("%s에 사람이 늘었다" % p.name)
		elif ef.has("well"):
			if not p.is_empty():
				p["well"] = int(p.get("well", 0)) + int(ef.well)
				out.append("%s의 돈 매달 +%d" % [p.name, int(ef.well)])
		elif ef.has("troops"):
			if not p.is_empty():
				var t0 := int(p.troops)
				var n := int(ef.troops)
				p.train = (t0 * float(p.train) + n * 40.0) / float(maxi(1, t0 + n))
				p.troops = t0 + n
				out.append("%s 병사 +%s" % [p.name, Rules.fmt(n)])
		elif ef.has("gold"):
			f.gold = maxi(0, int(f.gold) + int(ef.gold))
			out.append("돈 +%d" % int(ef.gold))
		elif ef.has("grain"):
			f.grain = maxi(0, int(f.grain) + int(ef.grain))
			out.append("곡식 +%s" % Rules.fmt(int(ef.grain)))
		elif ef.has("chu") and Hegemon.on(w):
			# 패왕의 군대가 움직이는 시대(형양)에는 경계가 아니라 지침으로
			var up := absi(int(ef.chu)) / 2
			w.chu_army.tired = clampf(maxf(float(w.chu_army.tired) + up, Hegemon.floor_of(w)), 0.0, 100.0)
			out.append("패왕의 지침 +%d" % up)
		elif ef.has("chu"):
			w.chu = clampi(w.chu + int(ef.chu), 0, 100)
			out.append("초의 경계 %s%d" % ["+" if int(ef.chu) > 0 else "−", absi(int(ef.chu))])
		elif ef.has("flag"):
			w.flags[ef.flag] = true
			match String(ef.flag):
				"song_master":
					out.append("계략 「고향 노래」가 더 잘 된다")
				"qin_ghosts":
					out.append("장한의 부하들을 흔들기 쉬워졌다")
				"scholars_trust":
					out.append("땅마다 소문이 한 사람 더 들린다")
		elif ef.has("reveal"):
			var hid := _reveal(w, "")
			if hid != "":
				out.append("%s에 %s 숨어 있다 — 얼굴을 알게 되었다" % [w.pname(w.chars[hid].at), World.i_ga(w.cname(hid))])
				got["found"] = hid
			else:
				f.gold = int(f.gold) + 200
				out.append("천하의 숨은 사람은 이미 다 나왔다 · 노자 200금")
		elif ef.has("reveal_at"):
			var hid := _reveal(w, ef.reveal_at)
			if hid != "":
				out.append("사냥꾼들의 우두머리 %s 만났다(%s)" % [World.eul(w.cname(hid)), w.pname(w.chars[hid].at)])
				got["found"] = hid
		elif ef.has("wish"):
			var near := Guests.nudge(w, pid)
			if near != "":
				out.append("소문의 %s 한 걸음 가까워졌다" % ("사람이" if not Guests.known(w, near) else World.i_ga(w.cname(near))))
		elif ef.has("nick"):
			if not c.is_empty():
				c["nick"] = ef.nick
				out.append("%s 「%s」라 불리게 되었다" % [World.i_ga(c.name), ef.nick])
		elif ef.has("later"):
			var l: Dictionary = ef.later
			w.later.append({"t": w.now() + int(l.months), "text": l.text, "effects": l.effects, "at": pid, "cid": cid})
			out.append("석 달 뒤를 기다린다")
	return out


## 그 사람이 보물을 지닌다. 붙은 능력을 적어 두었다가(c.gifts) 돌려받을 때 그만큼만 뺀다
static func give(w: World, cid: String, id: String) -> void:
	var c: Dictionary = w.chars[cid]
	if not c.has("relics"):
		c["relics"] = []
	if id in c.relics:
		return
	var st := Gifts.stats(w, cid, id)
	c.relics.append(id)
	if not c.has("gifts"):
		c["gifts"] = {}
	c.gifts[id] = st
	for k in st:
		c[k] = int(c[k]) + int(st[k])


## 숨은 사람 하나의 얼굴을 알게 된다(그 땅의 재야가 됨). 우리 땅에 숨은 사람을 먼저.
static func _reveal(w: World, at: String) -> String:
	var mine := []
	var far := []
	for cid in w.chars:
		var c: Dictionary = w.chars[cid]
		if c.status != "hidden" or (at != "" and c.at != at) or c.get("known", false):
			continue
		if w.is_mine(c.at):
			mine.append(cid)
		else:
			far.append(cid)
	var from: Array = mine if not mine.is_empty() else far
	if from.is_empty():
		return ""
	var hid: String = w.pick(from)
	if not w.old and w.chars[hid].status == "hidden":
		# 얼굴을 알게 되고, 그 자리에서 한 걸음 가까워진다
		w.chars[hid]["known"] = true
		w.chars[hid]["given"] = int(w.chars[hid].get("given", 0)) + 1
		return hid
	w.chars[hid].status = "free"
	return hid
