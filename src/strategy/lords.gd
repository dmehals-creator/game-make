## 유방이 아닌 임금으로 하는 판(M4-8, docs/design.md 0-14절). 자료는 data/lords.json, 근거는 docs/history.md 33절.
## 지도 · 사람 · 싸움 · 손님 · 벼슬의 규칙은 유방의 판과 같고, 이 파일이 이야기만 바꾸어 단다:
##   세 걸음의 뜻(시나리오의 acts 칸) · 그 임금만의 갈림길(events) · 원전의 물결(tides — 한이 역사대로 커진다) · 제후의 이반(항우로 할 때).
## 물결은 「그 땅이 아직 역사 속 임자의 것이고 치는 나라가 살아 곁에 있을 때」만 일어난다. 우리 땅이면 한 달 앞서 낌새를 알리고 쳐들어온다.
## 규칙 파일이므로 Game을 부르지 않는다. 주사위는 w.rng만.
class_name Lords
extends RefCounted

const PATH := "res://data/lords.json"
const HAN := "han"
const CHU := "chu"
const TILT := 22                 # 다른 한 나라가 이만큼 차지하고
const TILT_HOLD := 6             # 이만큼 지나도록 끌어내리지 못하면 천하가 기울었다(진다)
const TILT_WARN := [16, 19]
const GRUDGE_FROM := 5           # 판을 시작하고 이만큼 지나야 큰 나라가 싸움을 걸어온다
const GRUDGE_GAP := 5            # 그 뒤로는 이만큼 사이를 두고
const CALM_FROM := 3             # 둘레에 싸우는 나라가 하나도 없으면 이만큼만 조용하다(M4-9: 항우의 판에 아홉 달 동안 아무도 오지 않던 것)
const CALM_V := [0.12, 1.6]      # 그때 걸어오는 나라: 우리 군사의 이만큼에서 이만큼 사이, 엇비슷한 쪽부터
const ALONE := 0.5               # 이보다 약하면 혼자 걸지 않고 다른 이웃과 손을 잡는다
const OFFER_GAP := 4             # 약한 이웃이 고개를 숙여 오는 사이
const RIFT := [60, 85]           # 제후의 이반: 하나씩 등을 돌린다 · 모두 손을 잡는다
const STEP_NAMES := ["", "첫 걸음", "둘째 걸음", "천하"]
const CAST := [-205, 5]          # 206년에 시작한 판에도 이 달이 되면 205년의 새 사람들이 이야기에 든다

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = World._json(PATH)
	return _data


## 유방이 아닌 임금으로 하는 판인가
static func on(w: World) -> bool:
	return w.player != HAN and not w.old


## 그 임금으로 시작할 때부터 그의 사람이었는가(임금 자신도)
static func own(w: World, cid: String) -> bool:
	return on(w) and String(w.scen.chars.get(cid, {}).get("faction", "")) == w.player


## 그런 사람을 대표하는 한마디의 차례. 적지 않은 사람은 hello → skill → enter
const OWN_WORDS := {"fanzeng": ["enter"], "zhonglimei": ["enter"]}


## 그 해에 고를 수 있는 임금들(유방이 맨 앞)
static func list(era: String) -> Array:
	return [HAN] + Array(data().get(era, {}).get("order", []))


static func info(era: String, fid: String) -> Dictionary:
	return data().get(era, {}).get("lords", {}).get(fid, {})


## 저장 자리의 이름: 유방의 판은 옛 이름 그대로
static func slot(era: String, fid: String) -> String:
	return era if fid == HAN or fid == "" else era + "_" + fid


static func of_slot(id: String) -> Array:
	for era in World.SCENARIOS:
		if id == era:
			return [era, HAN]
		if id.begins_with(era + "_"):
			return [era, id.trim_prefix(era + "_")]
	return [id, HAN]


static var _scenes := {}


## 고르는 화면이 읽는 그 임금의 처음 모습(한 번 읽으면 적어 둔다)
static func scene(era: String, fid: String) -> Dictionary:
	var k := slot(era, fid)
	if not _scenes.has(k):
		_scenes[k] = World.read_scenario(era, false, fid)
	return _scenes[k]


## 고르는 화면의 한 사람: 이름 · 나라의 글자와 색 · 땅과 군사와 사람의 수 · 어려움 · 좋은 점과 어려운 점 · 걸음들
static func brief(era: String, fid: String) -> Dictionary:
	var d := scene(era, fid)
	var L: Dictionary = info(era, fid) if fid != HAN else data().get("han", {}).get(era, {})
	var ld: String = d.factions[fid].lord
	var out := {"lord": ld, "name": d.chars[ld].name, "hanja": d.chars[ld].get("hanja", ""), "seal": d.factions[fid].get("seal", ""), "color": Color(d.factions[fid].color),
		"tag": L.get("tag", ""), "line": L.get("line", ""), "good": L.get("good", ""), "bad": L.get("bad", ""), "hard": int(L.get("hard", 2)), "act0": int(d.get("act", 1)),
		"steps": L.get("steps", []).map(func(s): return s.words if s is Dictionary else s), "lands": 0, "troops": 0, "people": 0}
	for pid in d.provinces:
		if d.provinces[pid].owner == fid:
			out.lands += 1
			out.troops += int(d.provinces[pid].get("troops", 0))
	for cid in d.chars:
		if d.chars[cid].get("faction", "") == fid and d.chars[cid].get("status", "active") == "active":
			out.people += 1
	return out


# ---------- 이야기를 바꾸어 단다 ----------
## 한 해의 자료(World.read_scenario) d를 그 임금의 것으로. 땅과 사람은 그대로, 유방만의 이야기를 걷고 그 임금의 것을 단다
static func dress(d: Dictionary, era: String, fid: String) -> void:
	var a: Dictionary = data().get(era, {})
	var L := info(era, fid)
	if L.is_empty():
		return
	d.player = fid
	for k in ["hegemon", "rear", "special", "epilogue", "next", "rally", "deadline", "goal", "guide"]:
		d.erase(k)
	d.posts = L.get("posts", {})
	d.chu_alert = int(L.get("chu", a.get("chu", 30)))
	d.auto_new = true
	d.lose = {}
	d.words = data().words.duplicate(true)
	d.words.merge(L.get("words", {}), true)
	d.act = 1
	d.acts = []
	for i in L.steps.size():
		var s: Dictionary = L.steps[i]
		d.acts.append({"n": i + 1, "goal": s.goal, "words": {"goal": s.words}})
	d.schemes = d.schemes.duplicate(true)
	for k in ["plank", "beacon"] + (["north"] if fid == CHU else []):
		d.schemes.erase(k)
	d.schemes["envoy"] = data().envoy
	_factions(d, a, L, fid)
	_people(d, a, L, era, fid)
	_lands(d, a, L)
	d.events = _events(a, L, fid)


static func _factions(d: Dictionary, a: Dictionary, L: Dictionary, fid: String) -> void:
	for f in d.factions:
		var x: Dictionary = d.factions[f]
		if x.get("ai", "") in ["player", "chu"]:
			x["ai"] = "strong"
		x["war"] = []
	d.factions[fid]["ai"] = "player"
	for x in Array(a.get("war", [])) + Array(L.get("war", [])):
		if not x[1] in d.factions[x[0]].war:
			d.factions[x[0]].war.append(x[1])
	for f in a.get("kings", {}):
		d.factions[f]["lord"] = a.kings[f]
		d.factions[f]["lord_name"] = ""
	for f in a.get("purse", {}):
		(d.factions[f] as Dictionary).merge(a.purse[f], true)
	(d.factions[fid] as Dictionary).merge(L.get("purse", {}), true)


static func _people(d: Dictionary, a: Dictionary, L: Dictionary, era: String, fid: String) -> void:
	# 한의 군중에 숨은 사람들은 한의 장수로 선다
	for cid in d.chars:
		var c: Dictionary = d.chars[cid]
		if c.get("status", "") == "army":
			c["status"] = "active"
			c["faction"] = HAN
			c["at"] = _seat(d, HAN)
			c["loyalty"] = 80
	for x in Array(a.get("people", [])) + Array(L.get("with", [])):
		var c: Dictionary = d.chars[x[0]]
		var f: String = x[3] if x.size() > 3 else fid
		if f == "":
			c.erase("faction")
			c["status"] = x[4] if x.size() > 4 else "guest"
			c["at"] = x[1]
			continue
		c["status"] = "active"
		c["faction"] = f
		c["at"] = x[1]
		c["loyalty"] = int(x[2])
		c.erase("away")
		c.erase("from")
	# 우리 사람에게 붙은 유방의 판만의 조건을 걷는다(대장군이 되기 전의 한신 …)
	for cid in d.chars:
		d.chars[cid].erase("lead_after")
		if d.chars[cid].get("hero", false):
			d.chars[cid].hero = cid == String(d.factions[fid].get("lord", ""))
	d.chars[d.factions[fid].lord]["hero"] = true
	for x in L.get("title", []):
		d.chars[x[0]]["title"] = x[1]


static func _lands(d: Dictionary, a: Dictionary, L: Dictionary) -> void:
	for src in [a.get("lands", {}), L.get("lands", {})]:
		for pid in src:
			(d.provinces[pid] as Dictionary).merge(src[pid], true)


static func _seat(d: Dictionary, fid: String) -> String:
	var any := ""
	for pid in d.provinces:
		if d.provinces[pid].owner == fid:
			if d.provinces[pid].get("capital", false):
				return pid
			if any == "":
				any = pid
	return any


## 이 판의 사건: 첫머리 · 그 임금의 갈림길 · 누구에게나 오는 것 · 걸음을 이룬 날 · 끝맺음
static func _events(a: Dictionary, L: Dictionary, fid: String) -> Array:
	var out := []
	var first := []
	for x in a.get("roads", []):
		first.append({"road": [x[0], x[1]], "state": x[2]})
	out.append({"id": "intro", "cond": {"from": a.start}, "order": 0, "title": L.intro[0], "speaker": L.get("speaker", ""), "text": L.intro[1], "effects": first})
	for i in L.steps.size():
		var s: Dictionary = L.steps[i]
		var last: bool = i == L.steps.size() - 1
		var e := {"id": "victory" if last else "step%d" % (i + 1), "cond": {"goal": true, "act": i + 1}, "order": 3, "title": s.won[0], "speaker": L.get("speaker", ""), "text": s.won[1]}
		e["effects"] = [{"end": "victory"}] if last else [{"act": i + 2}, {"orders_bonus": 1}] if i == 0 else [{"act": i + 2}]
		out.append(e)
	out.append_array(L.get("events", []))
	for e in Array(data().get("events", [])) + Array(a.get("events", [])):
		if fid in e.get("not_for", []) or (e.has("only") and not fid in e.only):
			continue
		out.append(e)
	return out


# ---------- 물어보기 ----------
static func step_name(w: World) -> String:
	return STEP_NAMES[clampi(w.act, 0, 3)]


## n번째 걸음의 뜻 한 줄
static func step_words(w: World, n: int) -> String:
	var a: Array = w.scen.get("acts", [])
	return String(a[n - 1].words.goal) if n >= 1 and n <= a.size() else ""


## 끝맺음 창의 말: [제목, 말할 사람, 그 사람의 말, 역사에서는 …]
static func bye(w: World) -> Array:
	var L := info(w.start_id, w.player)
	var won: bool = w.ended == "victory"
	return ["천하를 얻다" if won else "끝내 스러지다" if w.ended == "defeat" else "천하가 기울다", w.lord(w.player),
		String(L.get("last", {}).get("victory" if won else "defeat", "")), String(L.get("truth", ""))]


## 그 임금을 부르는 이름(한왕 · 서초패왕 · 구강왕 · 왕 장군 …): 자료의 call이 먼저
static func title(w: World) -> String:
	var ld := w.lord(w.player)
	var own := info(w.start_id, w.player)
	if own.has("call") and ld == String(scene(w.start_id, w.player).factions[w.player].lord):
		return own.call
	var t := String(w.chars[ld].get("title", "")) if w.chars.has(ld) else ""
	return t if t.ends_with("왕") else w.fname(w.player) + "왕"


## 유방의 판에 맞추어 쓴 글을 우리 임금의 말로(한왕 · 유방 · 한나라 · 한의 · 한에 …). 『사기』의 한왕(韓王) 신은 이름이므로 그대로
static func tongue(w: World, t: String) -> String:
	if not on(w) or t == "":
		return t
	var ld := w.cname(w.lord(w.player))
	var us := w.fname(w.player)
	var out := t.replace("한왕 신", "\u0001").replace("한왕", title(w)).replace("한나라", us)
	for x in [["유방은", World.eun(ld)], ["유방이", World.i_ga(ld)], ["유방을", World.eul(ld)], ["유방과", World.wa(ld)], ["유방", ld]]:
		out = out.replace(x[0], x[1])
	if _alone == null:
		_alone = RegEx.create_from_string("(?<![가-힣])한(은|이|을|과|으로|에서|에|의)(?![가-힣])")
	var hits := _alone.search_all(out)
	hits.reverse()                        # 뒤에서부터 자리로 바꾼다(장한 · 또한 … 의 '한'은 건드리지 않는다)
	for m in hits:
		var j := m.get_string(1)
		var to: String = {"은": World.eun(us), "이": World.i_ga(us), "을": World.eul(us), "과": World.wa(us), "으로": World.ro(us)}.get(j, us + j)
		out = out.substr(0, m.get_start()) + to + out.substr(m.get_end())
	return out.replace("\u0001", "한왕 신")


static var _alone: RegEx


## 유방의 판에 맞추어 녹음한 말을 이 임금의 판에서 바꾸어 다는 표: "사람/말 이름" → 글(Game.retold — 여기 든 말은 녹음을 틀지 않는다)
static func retell(w: World, voices: Dictionary) -> Dictionary:
	var out := {}
	if not on(w):
		return out
	var own: Dictionary = data().retell
	for cid in voices:
		for key in voices[cid].get("lines", {}):
			var t: String = voices[cid].lines[key]
			var k: String = cid + "/" + key
			var x = own.get(k, "")
			var n: String = (x.get(w.player, "") if x is Dictionary else x).replace("{title}", title(w))
			if n == "":
				n = tongue(w, t)
			if n != t:
				out[k] = n
	return out


## 목표의 줄들: [{text, now, ok}…]
static func goals(w: World) -> Array:
	var g: Dictionary = w.rule("goal", {})
	var out := []
	for pid in g.get("owns", []):
		out.append({"text": "%s 얻는다" % World.eul(w.pname(pid)), "now": w.fname(w.owner(pid)), "ok": w.is_mine(pid), "pid": pid})
	if g.has("n"):
		var n := w.provs_of(w.player).size()
		out.append({"text": "땅 %d곳" % int(g.n), "now": "%d곳" % n, "ok": n >= int(g.n), "pid": ""})
	for f in g.get("fallen", []):
		out.append({"text": "%s 무너뜨린다" % World.eul(w.fname(f)), "now": "땅 %d곳" % w.provs_of(f).size() if w.alive(f) else "무너짐", "ok": not w.alive(f), "pid": ""})
	return out


## 다른 나라 가운데 땅이 가장 많은 나라
static func biggest(w: World) -> String:
	var best := ""
	var bn := 0
	for f in w.factions:
		if f == w.player or not w.alive(f):
			continue
		var n := w.provs_of(f).size()
		if n > bn:
			bn = n
			best = f
	return best


# ---------- 다달이 ----------
## 날짜가 바뀐 바로 뒤(사건을 살피기 전)
static func month(w: World) -> void:
	if not on(w) or w.ended != "":
		return
	if w.now() == World.key(CAST[0], CAST[1]) and w.began < w.now():
		_cast(w)
	_tides(w)
	if w.player == CHU:
		_rift(w)
	_grudge(w)
	_offer(w)
	_tilt(w)


## 한 나라가 천하를 기울인다: 열여섯 · 열아홉에서 미리 알리고, 스물둘이면 여섯 달을 센다. 그 안에 끌어내리지 못하면 끝
static func _tilt(w: World) -> void:
	var f := biggest(w)
	if f == "":
		return
	var n := w.provs_of(f).size()
	if n >= TILT:
		w.flags["tilt_name"] = w.fname(f)
		if not w.flags.has("tilt_from"):
			w.flags["tilt_from"] = w.now()
			w.say("%s 땅 %d곳을 차지했다. 여섯 달 안에 끌어내리지 못하면 천하가 기운다." % [World.i_ga(w.fname(f)), n], "warn")
		elif tilt_left(w) <= 0:
			w.flags["tilted"] = f
		return
	if w.flags.has("tilt_from"):
		w.flags.erase("tilt_from")
		w.say("%s 땅이 %d곳으로 줄었다. 천하가 다시 팽팽하다." % [w.fname(f) + "의", n], "good")
	for t in TILT_WARN:
		if n >= t and not w.flags.has("tilt_%d" % t):
			w.flags["tilt_%d" % t] = true
			w.say("%s 땅 %d곳을 차지했다. %d곳에 이르면 천하가 기운다." % [World.i_ga(w.fname(f)), n, TILT], "warn")
			break


## 천하가 기울기까지 남은 달(-1 = 세고 있지 않다)
static func tilt_left(w: World) -> int:
	return int(w.flags.tilt_from) + TILT_HOLD - w.now() if on(w) and w.flags.has("tilt_from") else -1


# ---------- 원전의 물결 ----------
static func tides(w: World) -> Array:
	return data().tides


static func _tide_key(t: Dictionary) -> String:
	return "tide_" + String(t.id)


static func _tides(w: World) -> void:
	for t in tides(w):
		var at := World.key(int(t.when[0]), int(t.when[1]))
		if w.flags.has(_tide_key(t)) or w.player in t.get("not_for", []) or w.now() < at or at < w.began or w.now() > at + int(t.get("span", 0)):
			continue
		if not _tide_ok(w, t):
			continue
		w.flags[_tide_key(t)] = w.now()
		_flow(w, t)


## 물결의 글: 이름이 적힌 사람들이 그 자리에 없으면(그사이 우리 사람이 된 장수 …) 이름 없는 글로
static func _word(w: World, t: Dictionary) -> String:
	for cid in t.get("named", {}):
		if not w.active(cid) or w.chars[cid].faction != t.named[cid]:
			if t.has("to"):
				return "%s %s 빼앗았다." % [World.i_ga(w.fname(t.by)), World.eul(w.pname(t.to))]
			if t.has("join"):
				return "%s %s에 들었다." % [World.i_ga(w.fname(t.join)), w.fname(t.by)]
			return ""
	return String(t.get("text", ""))          # 이 글의 「한」은 진짜 한나라다: 우리말로 바꾸지 않는다(tongue는 유방의 판에 맞춘 글에만)


## 때가 온 물결이 지금 일어날 수 있는가
static func _tide_ok(w: World, t: Dictionary) -> bool:
	var by := String(t.get("by", ""))
	if by != "" and (not w.alive(by) or w.provs_of(by).is_empty() or by == w.player):
		return false
	for f in t.get("alive", []):
		if not w.alive(f):
			return false
	for f in t.get("flags", []):
		if not w.flags.has(f):
			return false
	for f in t.get("no_flags", []):
		if w.flags.has(f):
			return false
	for pid in t.get("owner", {}):
		if w.owner(pid) != t.owner[pid]:
			return false
	for cid in t.get("who", {}):
		if not w.active(cid) or w.chars[cid].faction != t.who[cid]:
			return false
	if t.has("to"):
		var o := w.owner(t.to)
		if o == by:
			return false
		if o != w.player and not o in t.get("was", []):
			return false
		if o == w.player and truce(w, by):
			return false                    # 싸우지 않기로 한 동안은 미룬다
		var near: bool = w.neighbors(t.to).any(func(q): return w.owner(q) == by) or bool(t.get("far", false))
		if not near:
			return false
	if t.has("join") and (not w.alive(t.join) or t.join == w.player or w.provs_of(t.join).is_empty()):
		return false
	return true


static func _flow(w: World, t: Dictionary) -> void:
	var by := String(t.get("by", ""))
	if t.has("to"):
		if w.is_mine(t.to):
			# 우리 땅이면 저절로 바뀌지 않는다: 이번 달 끝에 군사가 온다
			var k := {"faction": by, "to": t.to, "troops": int(t.get("troops", 14000)), "train": float(t.get("train", 62)), "leader": t.get("leader", ""),
				"lieuts": t.get("lieuts", []), "road": _road_to(w, by, t.to), "story": t.get("omen", ""), "tide": t.id}
			w.say(String(t.get("omen", "%s군이 %s 노린다." % [w.fname(by), World.eul(w.pname(t.to))])), "warn")
			_muster(w, by, t.to, int(k.troops))
			Events.strike(w, k)
			return
	var line := _word(w, t)
	if t.has("to"):
		take(w, t.to, by, int(t.get("troops", 12000)))
	if t.has("join"):
		merge(w, t.join, by, String(t.get("lord_to", "")))
	for ef in t.get("effects", []):
		if _touches_us(w, ef):
			continue
		Events.apply_effects(w, [ef])
	if line != "":
		w.say(line, "world")


## 물결의 효과가 우리 사람 · 우리 나라를 건드리는가(그러면 일어나지 않는다)
static func _touches_us(w: World, ef: Dictionary) -> bool:
	for k in ["char_status", "char_enter", "char_move", "loyalty"]:
		if ef.has(k) and w.chars.has(ef[k]) and w.chars[ef[k]].faction == w.player:
			return true
	for k in ["lord", "war", "peace"]:
		if ef.has(k) and (w.player in ef[k] or (k == "lord" and w.chars.has(ef.lord[1]) and w.chars[ef.lord[1]].faction == w.player)):
			return true
	return ef.has("prov") and w.is_mine(ef.prov)


static func _road_to(w: World, by: String, to: String) -> String:
	for q in w.neighbors(to):
		if w.owner(q) == by:
			return w.road(q, to).get("kind", "plain")
	return "plain"


## 떠나온 땅에서 그만큼 군사를 던다(쳐들어온 군사는 어디선가 나온 것이다)
static func _muster(w: World, by: String, to: String, n: int) -> void:
	for q in w.neighbors(to) + w.provs_of(by):
		if w.owner(q) != by or n <= 0:
			continue
		var p: Dictionary = w.provs[q]
		var k := mini(n, int(int(p.troops) * 0.4))
		p.troops = int(p.troops) - k
		n -= k


## 원전대로 땅의 임자가 바뀐다: 지던 쪽은 곁의 제 땅으로 물러나고, 없으면 흩어진다
static func take(w: World, pid: String, by: String, troops: int) -> void:
	var was := w.owner(pid)
	var p: Dictionary = w.provs[pid]
	var back := BattleCalc.retreat_target(w, pid, was)
	if back != "":
		w.provs[back].troops = int(w.provs[back].troops) + int(int(p.troops) * 0.35)
	_muster(w, by, pid, int(troops * 0.6))
	Events._evict(w, pid, was)
	BattleCalc.change_owner(w, pid, by)
	p.troops = maxi(4000, int(troops * 0.8))
	p.train = 58.0
	p.wall = maxf(20.0, float(p.wall) - 10.0)
	for q in w.neighbors(pid):
		if w.owner(q) == by and int(w.provs[q].troops) > 3000:
			var cs := w.chars_at(q, by).filter(func(x): return not w.is_lord(x))
			if cs.size() > 1:
				w.chars[cs[-1]].at = pid
				break
	p.governor = BattleCalc.best_governor(w, pid, by)
	BattleCalc.check_faction(w, was)


## 한 나라가 땅과 사람을 들고 다른 나라에 든다. lord_to = 그 임금이 가는 나라(빈 글이면 함께)
static func merge(w: World, fid: String, by: String, lord_to := "") -> void:
	if fid == w.player or not w.alive(fid) or not w.alive(by):
		return
	var ld := w.lord(fid)
	for pid in w.provs_of(fid):
		BattleCalc.change_owner(w, pid, by)
	for cid in w.chars_of(fid):
		w.chars[cid].faction = by
		w.chars[cid].loyalty = 60
	if lord_to != "" and ld != "" and w.active(ld) and w.alive(lord_to):
		w.chars[ld].faction = lord_to
		w.chars[ld].at = Events.capital(w, lord_to)
	w.factions[by].gold = w.gold(by) + w.gold(fid)
	w.factions[by].grain = w.grain(by) + w.grain(fid)
	w.factions[fid].gold = 0
	w.factions[fid].grain = 0
	w.factions[fid].alive = false
	for pid in w.provs_of(by):
		if w.provs[pid].governor == "":
			w.provs[pid].governor = BattleCalc.best_governor(w, pid, by)
	w.fix_governors()


## 205년의 새 사람들이 이야기에 든다: 한의 사람은 한으로, 숨은 사람은 제 고을로
static func _cast(w: World) -> void:
	var d := World.read_scenario("xingyang")
	for cid in d.chars:
		var s: Dictionary = d.chars[cid]
		if not w.chars.has(cid) or w.chars[cid].status != "offmap" or s.get("status", "") == "offmap":
			continue
		var f: String = s.get("faction", "")
		if s.get("status", "") == "army":
			f = HAN
		if f != "" and (f == w.player or not w.alive(f) or w.provs_of(f).is_empty()):
			f = ""
		w.chars[cid] = w._person(cid, s)
		var c: Dictionary = w.chars[cid]
		c.hero = false
		c.lead_after = ""
		c.faction = f
		c.orig = f
		if f != "":
			c.status = "active"
			c.at = s.at if w.provs.has(s.get("at", "")) and w.owner(s.at) == f else Events.capital(w, f)
		elif not c.status in Guests.HOPE:
			c.status = "guest" if Guests.info(cid).has("wish") else "free"
			if not w.provs.has(c.at):
				c.at = Events.capital(w, w.player)
	for x in [["pengyue", "dingtao"], ["kuaitong", "linzi"]]:
		if w.chars[x[0]].status == "offmap":
			w.chars[x[0]].status = "hidden"
			w.chars[x[0]].at = x[1]


# ---------- 사건의 효과 가운데 이 판들만의 것 ----------
## levy(우리 군사: 도읍에 들거나, 가장 많은 땅에서 나감) · truce([나라, 달]) · yield · stat(능력) · thin([나라, 배]) · revive([나라, 임금, 땅들]) · bait(유인과 매복)
static func effect(w: World, ef: Dictionary) -> void:
	if ef.has("levy"):
		levy(w, int(ef.levy), float(ef.get("train", 50)))
	elif ef.has("truce"):
		make_truce(w, ef.truce[0], int(ef.truce[1]))
	elif ef.has("yield"):
		answer(w, ef["yield"])
	elif ef.has("stat"):
		var c: Dictionary = w.chars[ef.stat]
		c[ef.key] = clampi(int(c[ef.key]) + int(ef.delta), 1, 100)
	elif ef.has("thin"):
		for pid in w.provs_of(ef.thin[0]):
			w.provs[pid].troops = int(int(w.provs[pid].troops) * float(ef.thin[1]))
	elif ef.has("revive"):
		revive(w, ef.revive[0], ef.revive[1], ef.revive[2])
	elif ef.has("bait") and w.is_mine(ef.bait) and not Plots.baited(w, ef.bait):
		w.schemes.append({"kind": "bait", "target": ef.bait, "left": 3, "by": ""})


static func levy(w: World, n: int, tr := 50.0) -> void:
	var pid := Events.capital(w, w.player)
	if n < 0:
		for q in w.provs_of(w.player):
			if int(w.provs[q].troops) > int(w.provs[pid].troops):
				pid = q
	if pid == "":
		return
	var p: Dictionary = w.provs[pid]
	var t0 := int(p.troops)
	if n > 0:
		p.train = (t0 * float(p.train) + n * tr) / float(t0 + n)
	p.troops = maxi(500, t0 + n)


static func make_truce(w: World, f: String, months: int) -> void:
	if not w.factions.has(f) or f == w.player:
		return
	w.factions[f].war.erase(w.player)
	w.factions[w.player].war.erase(f)
	w.flags["truce_" + f] = w.now() + months


## 무너졌거나 남의 것이 된 나라가 새 임금 아래 다시 선다
static func revive(w: World, f: String, ld: String, lands: Array) -> void:
	var was := {}
	for pid in lands:
		if w.is_mine(pid):
			continue
		was[w.owner(pid)] = true
		Events._evict(w, pid, w.owner(pid))
		w.factions[f].alive = true
		BattleCalc.change_owner(w, pid, f)
		w.provs[pid].troops = maxi(9000, int(w.provs[pid].troops))
	if was.is_empty() or not w.chars.has(ld):
		return
	w.factions[f].war = []
	for g in w.factions:
		w.factions[g].war.erase(f)
	w.factions[f].ai = "defensive"
	w.factions[f].lord = ld
	w.factions[f].gold = maxi(800, w.gold(f))
	w.factions[f].grain = maxi(20000, w.grain(f))
	w.chars[ld].faction = f
	w.chars[ld].at = Events.capital(w, f)
	for g in was:
		w.declare_war(f, g)
		BattleCalc.check_faction(w, g)
	w.fix_governors()


# ---------- 큰 나라가 싸움을 걸어온다 · 약한 이웃이 고개를 숙인다 ----------
static func touching(w: World, fid: String) -> bool:
	for pid in w.provs_of(w.player):
		for q in w.neighbors(pid):
			if w.owner(q) == fid:
				return true
	return false


static func truce(w: World, fid: String) -> bool:
	return int(w.flags.get("truce_" + fid, Plots.NEVER)) > w.now()


## 곁의 큰 나라가 우리를 넘본다: 한 번에 한 나라씩, 사이를 두고. 싸움을 건 달에는 군사를 모으느라 치지 못한다(ai.gd의 gathering)
static func _grudge(w: World) -> void:
	if _pick_fight(w) or w.played() < GRUDGE_FROM or w.now() < int(w.flags.get("_grudge", Plots.NEVER)) + GRUDGE_GAP:
		return
	var best := ""
	var bv := 0.0
	for f in w.factions:
		if f == w.player or not w.alive(f) or w.at_war(f, w.player) or truce(w, f) or not touching(w, f):
			continue
		var strong: bool = w.factions[f].ai == "strong"
		var v := float(w.troops_of(f)) / maxf(1.0, float(w.troops_of(w.player)))
		# 큰 나라는 비슷하기만 해도, 작은 나라는 우리가 아주 약해 보일 때만
		if v < (0.8 if strong else 1.6):
			continue
		if v > bv:
			bv = v
			best = f
	if best == "":
		return
	w.flags["_grudge"] = w.now()
	w.declare_war(best, w.player)
	w.say("%s 우리에게 싸움을 걸어왔다. 한 달이면 군사를 모은다." % World.i_ga(w.fname(best)), "warn")


## 맞닿은 나라 가운데 싸우는 나라가 하나도 없는가
static func calm(w: World) -> bool:
	return not w.factions.keys().any(func(f): return f != w.player and w.alive(f) and w.at_war(f, w.player) and touching(w, f))


## 둘레가 모두 조용하면 누군가는 걸어온다: 우리와 가장 엇비슷한 이웃이, 약한 이웃이면 둘이 손을 잡고. 걸었으면 true
static func _pick_fight(w: World) -> bool:
	if w.played() < CALM_FROM or w.now() < int(w.flags.get("_grudge", Plots.NEVER)) + CALM_FROM or not calm(w):
		return false
	var fs := []
	for f in w.factions:
		if f == w.player or not w.alive(f) or w.factions[f].ai in ["still", "chu"] or truce(w, f) or not touching(w, f):
			continue
		var v := float(w.troops_of(f)) / maxf(1.0, float(w.troops_of(w.player)))
		if v >= CALM_V[0] and v <= CALM_V[1]:
			fs.append([absf(log(v)) - (0.3 if w.factions[f].ai == "strong" else 0.0), f, v])
	if fs.is_empty():
		return false
	fs.sort_custom(func(a, b): return a[0] < b[0])
	var us: Array = [fs[0][1]]
	if float(fs[0][2]) < ALONE and fs.size() > 1:
		us.append(fs[1][1])
	w.flags["_grudge"] = w.now()
	for f in us:
		w.declare_war(f, w.player)
		w.flags["war_" + f] = w.now() - 1          # 걸어온 쪽은 한 달만 군사를 모은다
	w.say("%s 우리에게 싸움을 걸어왔다. 한 달이면 군사를 모은다." % (World.i_ga(w.fname(us[0])) if us.size() == 1 else "%s %s 손을 잡고" % [World.wa(w.fname(us[0])), World.i_ga(w.fname(us[1]))]), "warn")
	return true


## 땅 하나 남은 이웃이 우리 군사가 세 배가 넘는 것을 보고 고개를 숙인다
static func _offer(w: World) -> void:
	if w.flags.has("yield_to") or w.now() < int(w.flags.get("_offer", w.began)) + OFFER_GAP or w.provs_of(w.player).size() < 4:
		return
	for f in w.factions:
		if f == w.player or not w.alive(f) or w.factions[f].ai in ["strong", "still"] or w.provs_of(f).size() != 1 or not touching(w, f):
			continue
		if w.flags.has("spurned_" + f) or float(w.troops_of(w.player)) < 3.0 * float(w.troops_of(f)):
			continue
		w.flags["yield_to"] = f
		w.flags["_offer"] = w.now()
		Events.fire(w, Events.find(w, "yield"))
		return


## 고개 숙인 이웃의 답(사건의 effects에 적힌 yield)
static func answer(w: World, how: String) -> void:
	var f := String(w.flags.get("yield_to", ""))
	w.flags.erase("yield_to")
	if f == "" or not w.alive(f):
		return
	if how == "take":
		Events.faction_join(w, f, 60)
	else:
		w.flags["spurned_" + f] = true


# ---------- 화친의 사신(임금들의 판에만 있는 꾀 — orders.gd의 계략 「화친」) ----------
const PEACE := 6                 # 화친은 이만큼 이어진다


## 사신을 보낼 만한 나라들: 싸우는 나라가 먼저, 다음은 맞닿은 나라. 군사가 많은 쪽부터
static func courts(w: World) -> Array:
	var out := w.factions.keys().filter(func(f): return f != w.player and w.alive(f) and not w.provs_of(f).is_empty() and (w.at_war(f, w.player) or touching(w, f)))
	out.sort_custom(func(a, b): return w.troops_of(a) + (1000000 if w.at_war(a, w.player) else 0) > w.troops_of(b) + (1000000 if w.at_war(b, w.player) else 0))
	return out


static func envoy_cost(w: World, f: String) -> int:
	var n := 500 if w.factions.has(f) and w.factions[f].ai == "strong" else 300
	return n + 150 * int(w.flags.get("envoys_" + f, 0))


static func envoy_why(w: World, f: String) -> String:
	if not on(w) or not w.factions.has(f) or f == w.player or not w.alive(f):
		return "사신을 보낼 나라가 아니다"
	if truce(w, f):
		return "이미 화친했다(%d달 남음)" % (int(w.flags["truce_" + f]) - w.now())
	if w.player == CHU and w.flags.has("rift_all"):
		return "제후들이 손을 잡았다. 초의 사신을 만나 주지 않는다"
	for a in w.incoming:
		if a.faction == f:
			return "그 나라의 군사가 이미 길에 올랐다"
	# 원전의 물결이 우리 땅으로 밀려오는 때에는 듣지 않는다(두 달 앞까지는 듣는다 — 그만큼 늦출 수 있다)
	for t in tides(w):
		if t.get("by", "") == f and t.has("to") and w.is_mine(t.to) and not w.flags.has(_tide_key(t)) and not w.player in t.get("not_for", []):
			var at := World.key(int(t.when[0]), int(t.when[1]))
			if at >= w.began and w.now() >= at - 2 and w.now() <= at + int(t.get("span", 0)):
				return "%s %s 얻기로 이미 마음을 굳혔다" % [World.eun(w.fname(f)), World.eul(w.pname(t.to))]
	return ""


## 화친이 이루어질 가망: 매력과 지략, 그 나라가 다른 곳에서 싸우고 있는가, 우리와의 힘의 차이
static func envoy_chance(w: World, cid: String, f: String) -> float:
	var c: Dictionary = w.chars[cid]
	var p := 0.42 + ((float(c.cha) + float(c["int"])) / 2.0 - 65.0) / 90.0 + (0.15 if c.skill == "persuade" else 0.0)
	var fronts := w.factions.keys().filter(func(g): return g != f and g != w.player and w.alive(g) and w.at_war(f, g)).size()
	p += minf(0.2, fronts * 0.1) + (0.0 if w.at_war(f, w.player) else 0.15) + (0.1 if Plots.agent(w, f) else 0.0)
	p -= clampf((float(w.troops_of(f)) / maxf(1.0, float(w.troops_of(w.player))) - 1.0) * 0.12, -0.10, 0.25)
	p -= 0.2 if w.flags.has("oathless") else 0.0
	return clampf(p, 0.05, 0.95)


static func envoy(w: World, cid: String, f: String) -> void:
	w.flags["envoys_" + f] = int(w.flags.get("envoys_" + f, 0)) + 1
	w.stats["pacts"] = int(w.stats.get("pacts", 0)) + 1
	make_truce(w, f, PEACE)
	w.omens = w.omens.filter(func(o): return o.by != f)
	w.say("%s %s의 임금에게서 약속을 받아 왔다. 여섯 달 동안 서로 치지 않는다." % [World.i_ga(w.cname(cid)), w.fname(f)], "good")


## 약속을 먼저 깨고 친다: 장수들이 실망하고, 다음 사신의 말이 가벼워진다
static func break_truce(w: World, f: String) -> void:
	if not on(w) or not truce(w, f):
		return
	w.flags.erase("truce_" + f)
	w.flags["oathless"] = true
	for cid in w.chars_of(w.player):
		if not w.is_lord(cid):
			w.chars[cid].loyalty = maxi(0, int(w.chars[cid].loyalty) - 4)
	w.say("%s 맺은 약속을 먼저 깼다. (모든 장수 충성 −4 · 다음 화친이 어려워진다)" % World.wa(w.fname(f)), "warn")


# ---------- 제후의 이반(항우로 할 때 초의 경계가 뒤집힌 것) ----------
static func _rift(w: World) -> void:
	if w.chu >= RIFT[1] and not w.flags.has("rift_all"):
		w.flags["rift_all"] = w.now()
		for f in w.factions:
			if f != CHU and w.alive(f) and not truce(w, f):
				w.declare_war(f, CHU)
				for g in w.factions:
					if g != CHU and g != f and w.alive(g):
						Events.apply_effects(w, [{"peace": [f, g]}])
		return
	if w.chu >= RIFT[0] and w.now() >= int(w.flags.get("_rift", Plots.NEVER)) + 4:
		var fs := w.factions.keys().filter(func(f): return f != CHU and w.alive(f) and not w.at_war(f, CHU) and not truce(w, f))
		var f = w.pick(fs)
		if f == null:
			return
		w.flags["_rift"] = w.now()
		w.declare_war(f, CHU)
		w.say("%s 초를 등졌다. (제후의 이반 %d)" % [World.i_ga(w.fname(f)), w.chu], "warn")
