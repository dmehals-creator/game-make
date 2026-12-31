## 사람이 찾아오는 고을(12/30 운영자: "내정을 좀 더 재밋게", 가장 짜릿했던 순간 "인재등용"). 설계는 docs/design.md 0-12절, 자료는 data/guests.json.
## 소문(그림자) → 뜻이 다 참 → 다음 달 손님 → 맞이한다 → 우리 사람. **주사위가 없다**: 화면이 "다음 달 손님"이라 한 것은 꼭 온다.
##   만나지 못한 사람의 status: guest(소문) · hidden · wander(본디 있던 숨은 · 떠도는 사람) · army(군중) · with(벗을 따라옴)
##   사람에 더하는 칸: given(채운 것으로 친 뜻) · known(그림자가 걷힘) · called(찾아가 뵌 달) · back(다시 올 달) · came(스스로 온 사람 — 배신하지 않음)
##   w.guests: here(맞이하기를 기다리는 사람 [{cid, at, how, by}]) · due(이번 달 끝에 올 것으로 못 박은 사람) · fed(잔치한 달 {땅: 달})
class_name Guests
extends RefCounted

const PATH := "res://data/guests.json"
const RUMORS := 3                 # 한 땅에서 들리는 소문
const RUMORS_MAX := 5
const GIFT := 100                 # 찾아가 뵙는 예물
const FEAST_GRAIN := 10000
const FEAST_GOLD := 200
const FEAST_GAP := 6
const AGAIN := 3                  # 물음에 틀리면 이만큼 뒤에 다시 온다
const TABLE := 12                 # 이만큼은 군주의 밥상에서 함께 먹는다
const PAY := 250
const PAY_STAR := 400
const HOPE := ["guest", "hidden", "wander"]
const LEAVE_AT := 40.0            # 민심을 보고 온 사람이 떠나는 자리
const LEAVERS := ["chenying", "yangqing", "gaigong", "liangsheng", "shangshan"]
const POSTS := {"chengxiang": "chancellor"}
const FAC_WISH := {"farm": "논밭", "market": "시장", "barracks": "병영", "wall": "성벽", "inn": "객사", "forge": "대장간", "shrine": "사당"}
const FEAT_WISH := {"gate": "성문을 깨고 이김", "wall": "성벽을 넘어 이김", "duel": "일기토에서 이김", "cavalry": "기병으로 이김", "mercy": "포로를 놓아줌", "hold": "성을 지켜 냄", "lord": "군주가 나선 싸움에서 이김"}

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = World._json(PATH)
	return _data


static func on(w: World) -> bool:
	return not w.old


## 새로 더한 사람의 자료(이미 있던 사람이면 old의 것)
static func info(cid: String) -> Dictionary:
	var d := data()
	return d.people[cid] if d.people.has(cid) else d.old.get(cid, {})


static func way(cid: String) -> String:
	return String(info(cid).get("way", ""))


static func kind(cid: String) -> String:
	return String(info(cid).get("kind", "장수"))


static func star(cid: String) -> bool:
	return bool(info(cid).get("star", data().old.has(cid)))


# ---------- 자료를 이야기에 보탠다 ----------
## 시나리오 자료 d에 새 사람 · 새 재주 · 새 시설을 더한다(World.read_scenario가 부름)
static func dress(d: Dictionary, id: String) -> void:
	var g := data()
	var yr := "206" if id == "hanzhong" else "205"
	d.skills = d.skills.duplicate()
	d.skills.merge(g.skills)
	d.facilities = d.facilities.duplicate()
	d.facilities.merge(g.facilities)
	for k in g.styles:
		var wk: Dictionary = g.styles[k].work
		d.facilities["work_" + k] = {"name": wk.name, "done": "%s 다 지었다" % World.eul(wk.name), "seal": "倉市武文關"["倉市武文關".find(k)],
			"cost": int(wk.gold), "grain": int(wk.grain), "months": int(wk.months), "desc": wk.text}
	for cid in g.people:
		var m: Dictionary = {}
		for x in ["name", "hanja", "str", "int", "pol", "cha", "gi", "amb", "skill", "intro", "portrait"]:
			if g.people[cid].has(x):
				m[x] = g.people[cid][x]
		var s = g.people[cid].start.get(yr)
		var st: Dictionary = s if s is Dictionary else {"status": "offmap"}
		var fid := String(st.get("faction", ""))
		if fid != "" and not d.factions.has(fid):
			st = {"status": "offmap"}
		elif bool(st.get("lord", false)):
			d.factions[fid]["lord"] = cid
		if st.get("status", "") == "captive":
			st = {"status": "army"}
		m.merge(st, true)
		m.erase("lord")
		d.chars[cid] = m


## 옛 저장(M4-4까지)을 열면 없는 사람을 보탠다. 이미 땅을 잃은 나라의 사람은 소문으로
static func mend(w: World) -> void:
	if w.old:
		return
	for cid in w.scen.get("chars", {}):
		if w.chars.has(cid):
			continue
		var s: Dictionary = w.scen.chars[cid]
		w.chars[cid] = w._person(cid, s)
		var c: Dictionary = w.chars[cid]
		if c.status == "active":
			_seat(w, cid)
	for fid in w.factions:
		var lord := String(w.scen.factions.get(fid, {}).get("lord", ""))
		if w.factions[fid].lord == "" and lord != "" and w.active(lord) and w.chars[lord].faction == fid:
			w.factions[fid].lord = lord


## 표의 자리에 설 수 없는 사람을 옮긴다: 우리 사람이면 손님으로, 땅을 잃은 나라면 떠도는 사람으로
static func _seat(w: World, cid: String) -> void:
	var c: Dictionary = w.chars[cid]
	if c.faction == w.player:
		c.faction = ""
		c.orig = ""
		c.status = "guest"
		c["given"] = 9
		return
	if w.provs_of(c.faction).is_empty() or not w.alive(c.faction):
		c.faction = ""
		c.status = "free"
	elif w.provs[c.at].owner != c.faction:
		c.at = Events.capital(w, c.faction)


## 206년의 판이 형양의 자료로 넘어갈 때(acts.gd): 아직 이야기 밖이던 새 사람이 든다
static func enter(w: World, cid: String, s: Dictionary) -> void:
	w.chars[cid] = w._person(cid, s)
	if w.chars[cid].status == "active":
		_seat(w, cid)


# ---------- 뜻 ----------
static func wishes(w: World, cid: String) -> Array:
	var i := info(cid)
	if i.has("wish"):
		return i.wish
	# 자료에 뜻이 없는 숨은 사람(이야기에서 떠나 숨은 한신 · 괴통 …)
	return [{"own": w.chars[cid].at}, {"fac": "inn", "n": 1}] if w.provs.has(w.chars[cid].at) else []


## 그 사람이 있는 곳들. 빈 목록 = 어디든(군중의 사람)
static func places(w: World, cid: String) -> Array:
	var i := info(cid)
	if i.has("wish"):
		return i.get("at", [])
	return [w.chars[cid].at] if w.provs.has(w.chars[cid].at) else []


## 그 땅의 시설 수: 이번 달에 끝나는 공사까지 친다(짓자마자 "다음 달 손님"이 보이게)
static func fac_n(p: Dictionary, k: String) -> int:
	var n := Rules.count(p, k)
	if not p.project.is_empty() and p.project.kind == k and int(p.project.left) <= 1 and p.builds.size() < int(p.slots):
		n += 1
	return n


static func ours(w: World, cid: String) -> bool:
	return w.chars.has(cid) and w.chars[cid].faction == w.player and w.chars[cid].status in ["active", "away"]


## 이 뜻이 그 땅에서 찼는가
static func met(w: World, wish: Dictionary, pid: String) -> bool:
	if wish.has("fac"):
		return pid != "" and fac_n(w.provs[pid], wish.fac) >= mini(int(wish.get("n", 1)), int(w.provs[pid].slots))
	if wish.has("with"):
		return ours(w, wish["with"])
	if wish.has("own"):
		return w.is_mine(wish.own)
	if wish.has("own_n"):
		return w.provs_of(w.player).size() >= int(wish.own_n)
	if wish.has("won"):
		return int(w.stats.won) >= int(wish.won)
	if wish.has("feat"):
		return int(w.stats.get("f_" + String(wish.feat), 0)) >= int(wish.get("n", 1))
	if wish.has("support"):
		return pid != "" and float(w.provs[pid].support) >= float(wish.support)
	if wish.has("post"):
		return Court.holder(w, POSTS.get(wish.post, wish.post)) != ""
	if wish.has("style"):
		return pid != "" and Rules.style(w, pid) == wish.style
	if wish.has("grain"):
		return w.grain() >= int(wish.grain)
	return false


## 뜻의 짧은 말("논밭 셋" · "장량의 벗")
static func wish_text(w: World, wish: Dictionary) -> String:
	const N := ["", "하나", "둘", "셋", "넷", "다섯", "여섯", "일곱", "여덟"]
	if wish.has("fac"):
		return "%s %s" % [FAC_WISH.get(wish.fac, wish.fac), N[mini(int(wish.get("n", 1)), 8)]]
	if wish.has("with"):
		return "%s의 벗" % w.cname(wish["with"])
	if wish.has("own"):
		return "%s 얻음" % World.eul(w.pname(wish.own))
	if wish.has("own_n"):
		return "땅 %d곳" % int(wish.own_n)
	if wish.has("won"):
		return "이긴 싸움 %d" % int(wish.won)
	if wish.has("feat"):
		var n := int(wish.get("n", 1))
		return String(FEAT_WISH.get(wish.feat, "")) + (" %d번" % n if n > 1 else "")
	if wish.has("support"):
		return "민심 %d" % int(wish.support)
	if wish.has("post"):
		return "%s이 있음" % Court.SEATS[POSTS.get(wish.post, wish.post)].name
	if wish.has("style"):
		return "%s의 결" % data().styles[wish.style].name
	if wish.has("grain"):
		return "곡식 %s석" % Rules.fmt(int(wish.grain))
	return ""


## [찬 뜻의 수, 모든 뜻의 수, [[글, 찼나]…]]
static func dots(w: World, cid: String, pid: String) -> Array:
	var out := []
	var n := 0
	for x in wishes(w, cid):
		var ok := met(w, x, pid)
		out.append([wish_text(w, x), ok])
		n += 1 if ok else 0
	return [mini(out.size(), n + int(w.chars[cid].get("given", 0))), out.size(), out]


static func lack(w: World, cid: String, pid: String) -> int:
	var d := dots(w, cid, pid)
	return int(d[1]) - int(d[0])


## 아직 만나지 못했고 소문이 돌 수 있는 사람인가
static func hoping(w: World, cid: String) -> bool:
	var c: Dictionary = w.chars[cid]
	if not c.status in HOPE or w.now() < int(c.get("back", -99999)):
		return false
	var fr: Array = c.get("from", [])
	return not (fr.size() == 2 and w.now() < w.day(fr))


## 이 사람의 소문이 들리는 우리 땅("" = 없음): 남은 뜻이 가장 적은 곳. 제 땅이 모두 남의 것이면 글 고을로 온다
static func spot(w: World, cid: String) -> String:
	var at := places(w, cid)
	var cands := at.filter(func(p): return w.is_mine(p))
	if at.is_empty():
		return Events.capital(w, w.player)
	if cands.is_empty():
		for pid in w.provs_of(w.player):
			if Rules.style(w, pid) == "文":
				cands.append(pid)
	var best := ""
	var bl := 99
	for pid in cands:
		var l := lack(w, cid, pid)
		if l < bl:
			bl = l
			best = pid
	return best


## 땅마다의 소문: {땅: [{cid, lack}…]} — 남은 뜻이 적은 사람부터, 이름난 사람부터
static func rumors(w: World) -> Dictionary:
	var out := {}
	if not on(w):
		return out
	for cid in w.chars:
		if not hoping(w, cid):
			continue
		var pid := spot(w, cid)
		if pid == "":
			continue
		if not out.has(pid):
			out[pid] = []
		out[pid].append({"cid": cid, "lack": lack(w, cid, pid)})
	for pid in out:
		out[pid].sort_custom(func(a, b): return a.lack < b.lack if a.lack != b.lack else (star(a.cid) and not star(b.cid)))
	return out


## 그 땅에서 들리는 소문의 수
static func ears(w: World, pid: String) -> int:
	var n := RUMORS
	if Rules.style(w, pid) == "文":
		n += 2 if Rules.skill_at(w, pid, "books") else 1
	if Rules.gov_way(w, pid) == "호탕":
		n += 1
	if Rules.skill_at(w, pid, "books"):
		n += 1
	if w.flags.has("scholars_trust"):
		n += 1
	return mini(n, RUMORS_MAX)


static func heard(w: World, pid: String, all := {}) -> Array:
	var r: Dictionary = rumors(w) if all.is_empty() else all
	return r.get(pid, []).slice(0, ears(w, pid))


## 그림자가 걷혔는가(이름과 얼굴을 안다)
static func known(w: World, cid: String) -> bool:
	return bool(w.chars[cid].get("known", false)) or Rules.has_skill_in(w, w.player, "seer")


static func shown_name(w: World, cid: String) -> String:
	return w.cname(cid) if known(w, cid) else "이름 모를 사람"


## 이것을 지으면 한 걸음 가까워지는 사람들(짓는 창의 「누구를 부를까」): [{cid, left(짓고 나서 남는 뜻)}…]
static func draws(w: World, pid: String, fac: String) -> Array:
	var out := []
	if not on(w):
		return out
	var p: Dictionary = w.provs[pid]
	for cid in w.chars:
		if not hoping(w, cid) or (not pid in places(w, cid) and spot(w, cid) != pid):
			continue
		for wish in wishes(w, cid):
			if wish.get("fac", "") == fac and not met(w, wish, pid):
				var need := mini(int(wish.get("n", 1)), int(p.slots)) - fac_n(p, fac)
				out.append({"cid": cid, "left": lack(w, cid, pid) - (1 if need <= 1 else 0), "more": maxi(0, need - 1)})
				break
	out.sort_custom(func(a, b): return a.left + a.more < b.left + b.more if a.left + a.more != b.left + b.more else (star(a.cid) and not star(b.cid)))
	return out


## 남의 땅에서 만날 사람들
static func waiting_at(w: World, pid: String) -> Array:
	var out := []
	for cid in w.chars:
		if hoping(w, cid) and pid in places(w, cid):
			out.append(cid)
	out.sort_custom(func(a, b): return star(a) and not star(b))
	return out


# ---------- 다음 달 손님 ----------
static func most(w: World) -> int:
	return 2 if Rules.work_at(w, "文") != "" else 1


## 이번 달을 넘기면 오는 사람: [{cid, at}…]. 지금 상태만으로 정해진다(달을 넘길 때 그대로 못 박는다)
static func due(w: World) -> Array:
	if not on(w) or w.ended != "":
		return []
	if w.guests.get("locked", false):
		return w.guests.due
	var ready := []
	for cid in w.chars:
		var c: Dictionary = w.chars[cid]
		if hoping(w, cid) or c.status == "army":
			var pid := spot(w, cid) if c.status != "army" else Events.capital(w, w.player)
			if pid != "" and lack(w, cid, pid) <= 0:
				ready.append({"cid": cid, "at": pid, "called": int(c.get("called", 0)), "how": "army" if c.status == "army" else "guest"})
		elif c.has("coming") and c.status == "with":
			ready.append({"cid": cid, "at": c.coming if w.is_mine(c.coming) else Events.capital(w, w.player), "called": 1, "how": "with"})
	# 뵙고 온 사람(벗이 부른 사람) → 이름난 사람 → 먼저 이야기된 사람
	ready.sort_custom(func(a, b):
		if (a.called != 0) != (b.called != 0):
			return a.called != 0
		return star(a.cid) and not star(b.cid))
	return ready.slice(0, most(w))


## 달을 넘기는 첫머리에: 화면에 보인 그대로 못 박는다
static func lock(w: World) -> void:
	if on(w):
		w.guests.due = due(w)
		w.guests["locked"] = true


## 달이 바뀐 뒤: 손님이 문 앞에 선다. 그사이 땅을 잃었으면 도읍으로 온다
static func month(w: World) -> void:
	if not on(w):
		return
	for x in w.guests.get("due", []):
		if w.chars[x.cid].status in HOPE + ["army", "with"]:
			_stand(w, x.cid, x.at, x.how)
	w.guests.due = []
	w.guests["locked"] = false
	_moods(w)
	_young(w)


static func _stand(w: World, cid: String, pid: String, how: String, by := "") -> void:
	if w.guests.here.any(func(x): return x.cid == cid):
		return
	if not w.is_mine(pid):
		pid = Events.capital(w, w.player)
	if pid != "":
		w.guests.here.append({"cid": cid, "at": pid, "how": how, "by": by})


## 이야기가 땅을 옮겨 놓은 뒤(3막이 열리며 팽성을 잃는 때처럼): 기다리던 손님도 우리 땅으로 온다
static func reseat(w: World) -> void:
	for x in w.guests.here:
		if not w.is_mine(x.at):
			x.at = Events.capital(w, w.player)


## 손님의 물음(없으면 빈 사전)
static func ask(cid: String) -> Dictionary:
	return data().asks.get(cid, {})


## 맞이한다. ans = 물음의 답(차례) · bout = 겨룬 끝(contest.gd의 result {kind, by, way, win}). {joined, say}
static func welcome(w: World, cid: String, ans := -1, bout := {}) -> Dictionary:
	var x := {}
	for h in w.guests.here:
		if h.cid == cid:
			x = h
	if x.is_empty():
		return {}
	w.guests.here.erase(x)
	if not w.is_mine(x.at):
		x.at = Events.capital(w, w.player)
	var c: Dictionary = w.chars[cid]
	var said := ""
	var q := ask(cid)
	if not q.is_empty() and ans >= 0:
		said = q.a[ans].say
		if not q.a[ans].get("good", false):
			c["back"] = w.now() + AGAIN
			c["known"] = true
			c.erase("called")
			w.say("%s 고개를 젓고 돌아갔다. 석 달 뒤에 다시 온다고 한다." % World.i_ga(c.name), "")
			return {"joined": false, "say": said}
	if not bout.is_empty():
		Contest.settle(w, cid, bout)
		w.say(Contest.line(w, cid, bout) + ("" if bout.win else " %s." % Contest.after(w, cid)), "good" if bout.win else "")
		said = Contest.word(cid, bout.kind, bout.win)
		if not bout.win:
			if c.status != "active":          # 세 번째에도 못 얻었으면 다른 임금에게 갔다
				c["back"] = w.now() + AGAIN
				c["known"] = true
				c.erase("called")
			return {"joined": false, "say": said}
	c.faction = w.player
	c.status = "active"
	c.captor = ""
	c.at = x.at
	c["came"] = true
	c.erase("coming")
	c.loyalty = 100 if Rules.skill_at(w, x.at, "courtesy") else 90
	c.idle = 0
	w.stats.recruited += 1
	w.stats["guests"] = int(w.stats.get("guests", 0)) + 1
	w.say("%s에 %s 찾아왔다. “%s”" % [w.pname(x.at), World.i_ga(c.name), _hello(cid)] if x.how == "guest" and bout.is_empty() else "%s %s에 들었다." % [World.i_ga(c.name), w.us()], "good")
	w.on_join(cid)
	w.joined.erase(cid)              # 이 장면이 곧 합류 장면이다
	settle(w, cid)
	Court.sync(w)
	return {"joined": true, "say": said}


static func _hello(cid: String) -> String:
	return String(info(cid).get("greet", "이 고을에 머물고 싶습니다.")).get_slice("\n", 0)


## 봇과 넘어간 창을 위해: 기다리는 사람을 모두 맞이한다(물음에는 맞는 답을, 겨룰 사람에게는 가장 나은 사람을 내보낸다)
static func welcome_all(w: World) -> Array:
	var out := []
	while not w.guests.here.is_empty():
		var cid: String = w.guests.here[0].cid
		var q := ask(cid)
		var ans := -1
		if not q.is_empty():
			for i in q.a.size():
				if q.a[i].get("good", false):
					ans = i
		welcome(w, cid, ans, Contest.auto(w, cid, String(w.guests.here[0].how)))
		out.append(cid)
	return out


## 새로 온 사람은 그 땅에 머문다. 맡긴 땅에 태수가 없거나 그 땅의 결에 훨씬 잘 맞으면 묻지 않고 태수가 된다
static func settle(w: World, cid: String) -> void:
	var c: Dictionary = w.chars[cid]
	var pid: String = c.at
	if not w.is_mine(pid) or w.is_lord(cid):
		return
	var p: Dictionary = w.provs[pid]
	var g := Rules.valid_governor(w, pid)
	if g == "":
		p.governor = cid
		return
	if not Rules.is_auto(w, pid) or w.is_lord(g):
		return
	if fit(w, cid, pid) >= fit(w, g, pid) + 22.0:
		p.governor = cid
		w.say("%s 태수를 %s 맡았다(%s 곁에서 돕는다)." % [w.pname(pid) + "의", World.i_ga(c.name), World.eun(w.cname(g))], "good")


const FIT := {"倉": "pol", "市": "pol", "武": "cha", "文": "cha", "關": "str"}
const FIT_SKILL := {"倉": ["farmer", "granary", "supply", "herds"], "市": ["trader", "iron"], "武": ["iron", "veteran"], "文": ["books", "scholar", "quiet"], "關": ["defend"]}


static func fit(w: World, cid: String, pid: String) -> float:
	var c: Dictionary = w.chars[cid]
	var st := String(w.provs[pid].get("style", ""))
	return float(c[FIT.get(st, "pol")]) + (25.0 if c.skill in FIT_SKILL.get(st, []) else 0.0)


# ---------- 찾아가 뵙기 · 잔치 ----------
static func gift(w: World, pid: String) -> int:
	return 0 if Rules.skill_at(w, pid, "chivalry") else GIFT


static func can_visit(w: World, cid: String) -> String:
	if w.orders_left <= 0:
		return "이번 달 할 일을 다 썼다"
	if not hoping(w, cid):
		return "만날 수 없는 사람"
	var pid := spot(w, cid)
	if pid == "":
		return "우리 땅에 없는 사람"
	if lack(w, cid, pid) <= 0:
		return "이미 오는 길이다"
	if int(w.chars[cid].get("called", 0)) == w.now():
		return "이번 달에 이미 뵈었다"
	if w.gold() < gift(w, pid):
		return "예물이 모자란다(%d금)" % gift(w, pid)
	return ""


## 헛걸음이 없다: 뜻 하나를 채운 것으로 친다. 하나 모자라던 사람은 다음 달에 꼭 온다
static func visit(w: World, cid: String) -> Dictionary:
	var why := can_visit(w, cid)
	if why != "":
		return {"ok": false, "msg": why}
	var pid := spot(w, cid)
	var c: Dictionary = w.chars[cid]
	w.factions[w.player].gold = w.gold() - gift(w, pid)
	w.orders_left -= 1
	c["given"] = int(c.get("given", 0)) + 1
	c["called"] = w.now()
	c["known"] = true
	w.stats["visits"] = int(w.stats.get("visits", 0)) + 1
	var left := lack(w, cid, pid)
	w.say("%s에 사는 %s 찾아가 뵈었다. %s" % [w.pname(pid), World.eul(c.name), "다음 달에 오겠다고 한다." if left <= 0 else "마음이 한 걸음 가까워졌다."], "good")
	return {"ok": true, "msg": "%s 다음 달에 온다" % World.i_ga(c.name) if left <= 0 else "%s 한 걸음 가까워졌다" % World.i_ga(c.name), "visited": cid, "left": left}


static func feast_cost(w: World, pid: String) -> Array:
	var half := Rules.skill_at(w, pid, "music") or Rules.skill_at(w, pid, "courtesy")
	return [FEAST_GRAIN / 2 if half else FEAST_GRAIN, FEAST_GOLD / 2 if half else FEAST_GOLD]


static func can_feast(w: World, pid: String) -> String:
	if w.orders_left <= 0:
		return "이번 달 할 일을 다 썼다"
	if not w.is_mine(pid):
		return "우리 땅이 아님"
	var since := w.now() - int(w.guests.fed.get(pid, Plots.NEVER))
	if since < FEAST_GAP:
		return "여섯 달에 한 번 — %d달 뒤" % (FEAST_GAP - since)
	var c := feast_cost(w, pid)
	if w.grain() < int(c[0]):
		return "곡식이 모자란다(%s)" % Rules.fmt(int(c[0]))
	if w.gold() < int(c[1]):
		return "돈이 모자란다(%d금)" % int(c[1])
	return ""


static func feast(w: World, pid: String) -> Dictionary:
	var why := can_feast(w, pid)
	if why != "":
		return {"ok": false, "msg": why}
	var cost := feast_cost(w, pid)
	var f: Dictionary = w.factions[w.player]
	f.grain = w.grain() - int(cost[0])
	f.gold = w.gold() - int(cost[1])
	w.orders_left -= 1
	w.guests.fed[pid] = w.now()
	w.stats["feasts"] = int(w.stats.get("feasts", 0)) + 1
	var who := []
	for x in heard(w, pid):
		w.chars[x.cid]["given"] = int(w.chars[x.cid].get("given", 0)) + 1
		who.append(x.cid)
	for cid in w.chars_of(w.player):
		w.chars[cid].loyalty = mini(100, int(w.chars[cid].loyalty) + 3)
	w.say("%s에서 술자리를 크게 열었다(置酒). 소문의 사람 %d명이 한 걸음 가까워지고, 장수들의 충성 +3." % [w.pname(pid), who.size()], "good")
	return {"ok": true, "msg": "%d명이 한 걸음 가까워졌다 · 모두 충성 +3" % who.size(), "who": who}


## 그 땅의 소문 하나가 한 걸음 가까워짐(사연의 효과). 가까워진 사람을 돌려준다
static func nudge(w: World, pid: String) -> String:
	for x in heard(w, pid):
		if int(x.lack) > 0:
			w.chars[x.cid]["given"] = int(w.chars[x.cid].get("given", 0)) + 1
			return x.cid
	return ""


# ---------- 군중에서 솟는 사람 · 벗을 따라오는 사람 ----------
static func note(w: World, feat: String) -> void:
	w.stats["f_" + feat] = int(w.stats.get("f_" + feat, 0)) + 1


## 우리가 이긴 싸움이 끝난 뒤(battle_calc.gd): 이긴 방법을 적고, 눈에 띈 사람을 세운다
static func after_battle(w: World, a: Dictionary, r: Dictionary) -> void:
	if not on(w) or w.ended != "":
		return
	var att: bool = a.faction == w.player
	if bool(r.win) != att or (not att and r.get("def_faction", "") != w.player):
		return
	var party: Array = r.get("ours", []).filter(func(x): return x != "" and w.chars.has(x))
	var way_in := String(r.get("opened", ""))
	if att and way_in == "" and not r.get("direct", false) and float(r.get("wall0", 0.0)) >= 50.0:
		# 맡긴 공성전: 등성에 밝은 사람이 있으면 벽을 넘고, 아니면 문을 깬다
		way_in = "wall" if party.any(func(x): return w.chars[x].skill == "climber" or int(w.chars[x]["str"]) >= 90) else "gate"
	if way_in in ["gate", "wall"]:
		note(w, way_in)
	if int(r.get("duel", {}).get("win", 0) if r.get("duel") is Dictionary else (1 if r.has("duel") else 0)) > 0 or String(r.get("bout", "")) != "":
		note(w, "duel")
	if party.any(func(x): return w.chars[x].skill == "cavalry"):
		note(w, "cavalry")
	if party.any(func(x): return w.is_lord(x)):
		note(w, "lord")
	if not att:
		note(w, "hold")
	var best := ""
	for cid in w.chars:
		if w.chars[cid].status == "army" and lack(w, cid, "") <= 0 and (best == "" or star(cid) and not star(best)):
			best = cid
	if best != "":
		_stand(w, best, a.to if w.is_mine(a.to) else Events.capital(w, w.player), "army")


## 누가 우리 편에 들면(world.gd의 on_join): 그 벗의 그림자가 걷히고, 함께 따르던 사람은 같이 온다
static func on_join(w: World, cid: String) -> void:
	if not on(w):
		return
	for x in w.chars:
		var c: Dictionary = w.chars[x]
		if not c.status in HOPE + ["army", "with"]:
			continue
		if wishes(w, x).any(func(i): return i.get("with", "") == cid):
			c["known"] = true
			if c.status == "with":
				c["coming"] = w.chars[cid].at      # 짐을 꾸려 다음 달에 벗을 따라온다


## 이 사람을 부르는 벗들(손님이 온 창의 한마디: "이 사람이 있으면 ○○도 온다")
static func friends(w: World, cid: String) -> Array:
	var out := []
	for x in w.chars:
		if w.chars[x].status in HOPE + ["army", "with"] and wishes(w, x).any(func(i): return i.get("with", "") == cid):
			out.append(x)
	return out


# ---------- 녹 · 떠남 · 자람 ----------
static func pay(w: World) -> int:
	if not on(w):
		return 0
	var n := 0
	var sum := 0
	for cid in w.chars_of(w.player):
		if w.is_lord(cid):
			continue
		n += 1
		if n > TABLE:
			sum += PAY_STAR if star(cid) else PAY
	return int(sum * (0.8 if Rules.has_skill_in(w, w.player, "ledger") else 1.0))


## 민심을 보고 온 사람: 그 땅의 민심이 석 달 이어 40 아래면 한 달 전에 말하고 떠난다
static func _moods(w: World) -> void:
	for cid in LEAVERS:
		if not w.chars.has(cid):
			continue
		var c: Dictionary = w.chars[cid]
		if c.status != "active" or c.faction != w.player or not c.get("came", false) or not w.is_mine(c.at):
			continue
		if float(w.provs[c.at].support) >= LEAVE_AT:
			c["sad"] = 0
			continue
		c["sad"] = int(c.get("sad", 0)) + 1
		if int(c.sad) <= 3:
			continue
		var pid: String = c.at
		if w.provs[pid].governor == cid:
			w.provs[pid].governor = ""
		c.status = "guest"
		c.faction = ""
		c["sad"] = 0
		c["given"] = 0
		c["came"] = false
		c.erase("called")
		c["back"] = w.now() + AGAIN
		w.say("%s 배고픈 고을에는 앉아 있을 수 없다며 떠났다. 민심이 돌아오면 다시 올지도 모른다." % World.i_ga(c.name), "warn")


static func leaving(w: World) -> Array:
	return LEAVERS.filter(func(x): return w.chars.has(x) and w.chars[x].status == "active" and w.chars[x].faction == w.player and int(w.chars[x].get("sad", 0)) == 3)


## 글집이 있는 땅에 머무는 사람은 여섯 달마다 정치가 자란다(80까지)
static func _young(w: World) -> void:
	var pid := Rules.work_at(w, "文")
	if pid == "" or posmod(w.now(), 6) != 0:
		return
	for cid in w.chars_at(pid, w.player):
		if int(w.chars[cid].pol) < 80:
			w.chars[cid].pol = int(w.chars[cid].pol) + 1


# ---------- 천하의 사람(명부) ----------
## 이 사람을 만난 적이 있는가(우리 사람이거나 적으로라도 이름을 아는 사람)
static func seen(w: World, cid: String) -> bool:
	return known(w, cid) or not w.chars[cid].status in HOPE + ["army", "with", "offmap"]


## [모은 사람, 모두]
static func tally(w: World) -> Array:
	var n := 0
	for cid in w.chars:
		if w.chars[cid].faction == w.player and w.chars[cid].status in ["active", "away"]:
			n += 1
	return [n, w.chars.size()]
