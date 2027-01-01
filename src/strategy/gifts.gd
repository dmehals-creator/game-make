class_name Gifts
extends RefCounted
## 보물 선물(12/30 운영자: "얻은 보물들은 개인적으로 선물 할 수 있게 해"). 설계는 design.md 0-14절 「다」.
## 기연에서 얻은 보물은 나라의 곳간(w.vault)에 들고, 할 일 없이 누구에게나 건넨다. 받은 사람은 충성이 오르고 보물의 능력이 붙는다.
## 어울리는 사람(칼은 무장, 책은 문관)이나 인연이 있는 사람이면 더. 돌려받으면 마음이 크게 상한다. 글은 data/encounters.json(treasures · gifts).

const PLAIN := 12                      # 받은 사람의 충성
const FIT := 20                        # 어울리는 사람이면
const KNOW := 30                       # 그 물건을 알아보는(인연이 있는) 사람이면
const TAKEN := 25                      # 돌려받으면 잃는 충성
const MOST := 2                        # 한 사람이 지니는 수
const SUIT := 75                       # 보물이 부르는 능력(fit)이 이만하면 어울린다
const MORE := 1.5                      # 어울리는 사람에게 붙는 능력의 곱


## 우리 사람이 지닌 보물 [[보물, 사람]…]
static func held(w: World) -> Array:
	var out := []
	for cid in w.chars_of(w.player):
		for rid in Encounters.relics_of(w, cid):
			out.append([rid, cid])
	return out


## 보물이 올려 준 만큼을 뺀 제 능력
static func bare(w: World, cid: String, k: String) -> int:
	var c: Dictionary = w.chars[cid]
	var n := int(c.get(k, 0))
	for rid in c.get("gifts", {}):
		n -= int(c.gifts[rid].get(k, 0))
	return n


## 이 보물과 인연이 있는 사람인가(병서와 장량, 빨래터의 밥과 한신, 비단과 관영 …)
static func own(cid: String, rid: String) -> bool:
	return Encounters.relic(rid).get("own", {}).has(cid)


static func suits(w: World, cid: String, rid: String) -> bool:
	return own(cid, rid) or bare(w, cid, String(Encounters.relic(rid).get("fit", "cha"))) >= SUIT


## 지니면 붙는 능력 {이름: 수}. 백을 넘는 몫은 붙지 않는다(항우의 무력만 110까지 — growth.gd)
static func stats(w: World, cid: String, rid: String) -> Dictionary:
	var k := MORE if suits(w, cid, rid) else 1.0
	var st: Dictionary = Encounters.relic(rid).get("stats", {})
	var out := {}
	for s in st:
		var n := mini(Growth.top(cid, s) - int(w.chars[cid].get(s, 0)), roundi(float(st[s]) * k))
		if n > 0:
			out[s] = n
	return out


static func stats_text(st: Dictionary) -> String:
	var out := []
	for k in st:
		out.append("%s +%d" % [Encounters.STAT_NAMES.get(k, k), int(st[k])])
	return " · ".join(PackedStringArray(out))


static func loyal(w: World, cid: String, rid: String) -> int:
	return 0 if w.is_lord(cid) else mini(100 - int(w.chars[cid].loyalty), KNOW if own(cid, rid) else (FIT if suits(w, cid, rid) else PLAIN))


## 이 사람이 더 지닐 수 있나("" 또는 까닭)
static func can_hold(w: World, cid: String) -> String:
	if not w.active(cid) or w.chars[cid].faction != w.player:
		return "곁에 없는 사람"
	return "이미 %s 지녔다" % ["", "하나를", "둘을"][mini(MOST, 2)] if Encounters.relics_of(w, cid).size() >= MOST else ""


## 곳간의 보물을 건넨다. 할 일을 쓰지 않는다
static func give(w: World, cid: String, rid: String) -> Dictionary:
	if not rid in w.vault:
		return {"ok": false, "msg": "곳간에 없는 보물이다"}
	var why := can_hold(w, cid)
	if why != "":
		return {"ok": false, "msg": why}
	var up := loyal(w, cid, rid)
	var word := line(w, cid, rid)
	w.vault.erase(rid)
	Encounters.give(w, cid, rid)
	w.chars[cid].loyalty = mini(100, int(w.chars[cid].loyalty) + up)
	w.stats["gifts"] = int(w.stats.get("gifts", 0)) + 1
	var bits := []
	if up > 0:
		bits.append("충성 +%d" % up)
	var st := stats_text(w.chars[cid].gifts[rid])
	if st != "":
		bits.append(st)
	var gain := " · ".join(PackedStringArray(bits))
	w.say("%s %s %s.%s" % [World.i_ga(w.cname(cid)) if w.is_lord(cid) else w.cname(cid) + "에게", _it(rid), "지녔다" if w.is_lord(cid) else "건넸다", " (%s)" % gain if gain != "" else ""], "good")
	return {"ok": true, "msg": "%s — %s" % [w.cname(cid), gain] if gain != "" else "건넸다", "say": word, "gain": gain}


static func name_of(rid: String) -> String:
	return String(Encounters.relic(rid).get("name", rid))


## 「밤에 우는 검」을 · 「벽 속의 책」을 …
static func _it(rid: String, subject := false) -> String:
	var n := name_of(rid)
	return "「%s」%s" % [n, (World.i_ga(n) if subject else World.eul(n)).trim_prefix(n)]


## 돌려받는다: 곳간으로. 마음이 상한다
static func take(w: World, cid: String, rid: String) -> Dictionary:
	if not rid in Encounters.relics_of(w, cid):
		return {"ok": false, "msg": "지니지 않은 보물이다"}
	if not w.active(cid) or w.chars[cid].faction != w.player:
		return {"ok": false, "msg": "곁에 없는 사람"}
	strip(w, cid, rid)
	var pool: Array = Encounters.data().gifts.back
	if w.is_lord(cid):
		return {"ok": true, "msg": "곳간에 넣었다", "say": "", "gain": ""}
	w.chars[cid].loyalty = maxi(0, int(w.chars[cid].loyalty) - TAKEN)
	w.say("%s에게서 %s 돌려받았다. (충성 −%d)" % [w.cname(cid), _it(rid), TAKEN], "warn")
	return {"ok": true, "msg": "%s 충성 −%d" % [w.cname(cid), TAKEN], "say": pool[absi(hash(cid + rid)) % pool.size()], "gain": "충성 −%d" % TAKEN}


## 몸에서 떼어 곳간에 넣는다(붙었던 능력도 함께 빠진다)
static func strip(w: World, cid: String, rid: String) -> void:
	var c: Dictionary = w.chars[cid]
	var st: Dictionary = c.get("gifts", {}).get(rid, Encounters.relic(rid).get("stats", {}))          # 옛 저장에는 붙은 수가 적혀 있지 않다
	for k in st:
		c[k] = maxi(1, int(c[k]) - int(st[k]))
	c.relics.erase(rid)
	if c.has("gifts"):
		c.gifts.erase(rid)
	if not rid in w.vault:
		w.vault.append(rid)


## 세상을 떠난 우리 사람과 우리가 벤 포로가 지니던 것은 곳간으로 돌아온다
static func keepsake(w: World, cid: String) -> void:
	for rid in Encounters.relics_of(w, cid).duplicate():
		strip(w, cid, rid)
		w.say("%s 지니던 %s 곳간에 들었다." % [World.i_ga(w.cname(cid)), _it(rid, true)], "")


## 받은 사람의 한마디
static func line(w: World, cid: String, rid: String) -> String:
	var r := Encounters.relic(rid)
	if own(cid, rid):
		return r.own[cid]
	var g: Dictionary = Encounters.data().gifts
	if w.is_lord(cid):                  # 임금이 스스로 지닐 때는 받는 사람의 말이 아니다
		return g.king[absi(hash(cid + rid)) % g.king.size()]
	if suits(w, cid, rid):
		return r.get("glad", "")
	var pool: Array = g.sharp if int(w.chars[cid].amb) >= 55 else g.plain
	return pool[absi(hash(cid + rid)) % pool.size()]


## 이 보물을 줄 만한 사람들, 나은 차례로. 마음이 흔들리는 사람과 어울리는 사람이 앞에 선다. 임금은 맨 뒤
static func ranked(w: World, rid: String) -> Array:
	var v := {}
	for cid in w.chars_of(w.player):
		if can_hold(w, cid) != "":
			continue
		var s := float(loyal(w, cid, rid)) + (30.0 if own(cid, rid) else 0.0)
		for n in stats(w, cid, rid).values():
			s += 2.0 * n
		if Court.seat_of(w, cid) != "" or w.provs_of(w.player).any(func(p): return w.provs[p].governor == cid):
			s += 4.0
		v[cid] = s - (100.0 if w.is_lord(cid) else 0.0)
	var out: Array = v.keys()
	out.sort_custom(func(a, b): return v[a] > v[b] if v[a] != v[b] else a < b)
	return out


## 봇을 위해: 곳간의 것을 모두 알맞은 사람에게
static func auto(w: World) -> int:
	var n := 0
	for rid in w.vault.duplicate():
		var who := ranked(w, rid)
		if not who.is_empty() and give(w, who[0], rid).ok:
			n += 1
	return n
