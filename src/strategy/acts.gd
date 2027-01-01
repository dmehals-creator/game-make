## 막(幕): 206년 한중에서 시작한 판이 끊기지 않고 해하까지 이어지게 하는 규칙. 설계는 docs/design.md 0-10절, 근거는 docs/history.md 29절.
##   1 관중으로(還定三秦) → 2 동쪽으로(東伐楚) → 3 형양(滎陽) → 4 해하(垓下). 205년에 시작하면 3에서 시작한다.
## - 2막에서는 제후들이 하나씩 붙고, 초의 경계가 차오른다. 봄이 되면 「동벌초」로 팽성에 갈 수 있다(가지 않으면 항우가 온다).
## - 팽성에 가면 군사의 많은 몫을 잃는다. 직접 싸워 많이 빠져나올수록, 함께 간 제후가 많을수록 많이 건진다.
## - enter()가 이야기의 자료를 형양으로 바꾸어 단다: 땅과 사람은 지금 것 그대로 두고, 초와 새 적들을 제자리에 세운다.
## 규칙 파일이므로 Game을 부르지 않는다.
class_name Acts
extends RefCounted

const NAMES := ["", "관중으로", "동쪽으로", "형양", "해하"]
const SEALS := ["", "還定三秦", "東伐楚", "滎陽", "垓下"]
const GO := 0.6                  # 팽성으로 떠나는 몫(땅마다)
const HOME_KEEP := 1200          # 떠나는 땅에 적어도 이만큼은 남긴다
const GUEST := 900               # 함께 간 제후 한 사람마다 살아 돌아와 우리 깃발 아래 서는 군사
const FOOD := 1.0                # 떠나는 군사 한 명마다 드는 군량
const LOOT := 900                # 팽성의 보물(함께 간 제후가 많을수록 나눌 것도 많다)
const SAVED_AUTO := [0.34, 0.5]  # 맡겼을 때 살아 돌아오는 몫(장수들의 솜씨에 따라)
const FILL := 0.92               # 소하가 늙은이와 어린이까지 모아 채워 주는 만큼(형양의 자료에 적힌 수의)
const WAIT_MONTHS := 9           # 2막이 열린 뒤 이만큼 지나면 항우가 제를 누르고 스스로 온다
const HEAVY := 1.6               # 우리 군사가 많을수록 항우도 많이 끌고 온다(많아야 이 배)
## 팽성에 함께 갈 수 있는 제후: [깃발, 이름, 그 사람(살아서 우리 편이어야 셈)]
const GUESTS := [["surrender_accepted", "새왕 사마흔", "simaxin"], ["", "적왕 동예", "dongyi"], ["henan_joined", "하남왕 신양", "shenyang"],
	["wei_ally", "서위왕 위표", ""], ["", "은왕 사마앙", "simaang"], ["zhanger_here", "상산왕 장이", "zhanger"], ["wangling_joined", "왕릉", "wangling"], ["zhao_ally", "조나라 군사", ""]]


# ---------- 물어보기 ----------
## 이 판이 막을 지나는 판인가(옛 지도의 판과, 유방이 아닌 임금의 판은 아니다 — lords.gd)
static func on(w: World) -> bool:
	return not w.old and not Lords.on(w)


## 우리 땅이었던 곳인가. 초나라와 맞설 수 없는 막에서도 빼앗긴 우리 땅은 되찾으러 갈 수 있다
static func once_ours(w: World, pid: String) -> bool:
	return w.provs[pid].has("lost") or String(w.scen.provinces.get(pid, {}).get("owner", "")) == w.player


static func name_of(w: World) -> String:
	return NAMES[clampi(w.act, 0, 4)] if on(w) else Lords.step_name(w) if Lords.on(w) else ""


## 2막이 열린 달(열리지 않았으면 0)
static func opened(w: World) -> int:
	return int(w.flags.get("act2", 0))


## 항우가 스스로 오기까지 남은 달(2막에서만, 아니면 -1)
static func months_left(w: World) -> int:
	if not on(w) or w.act != 2:
		return -1
	return maxi(0, opened(w) + WAIT_MONTHS - w.now())


## 「동벌초」를 아직 할 수 없는 까닭("" = 할 수 있다)
static func march_why(w: World) -> String:
	if not on(w) or w.act != 2:
		return "아직 때가 아니다"
	if w.flags.has("act_due"):
		return "항우가 이미 서쪽으로 오고 있다"
	if not w.is_mine("luoyang"):
		return "낙양을 얻은 뒤에"
	if not w.flags.has("march_open"):
		return "항우가 제나라에 발이 묶이는 봄을 기다린다(기원전 205년 3월부터)"
	if w.orders_left <= 0:
		return "이번 달 할 일을 다 썼다"
	return ""


## 함께 갈 제후의 이름들
static func guests(w: World) -> Array:
	var out := []
	for g in GUESTS:
		if (g[0] == "" or w.flags.has(g[0])) and (g[2] == "" or (w.active(g[2]) and w.chars[g[2]].faction == w.player)):
			out.append(g[1])
	return out


## 팽성으로 떠나면: {n 떠나는 우리 군사, from [[땅, 수]…], guests 제후들, tr 훈련}
static func host(w: World) -> Dictionary:
	var from := []
	var n := 0
	var tr := 0.0
	for pid in w.provs_of(w.player):
		var p: Dictionary = w.provs[pid]
		var k := mini(int(int(p.troops) * GO), int(p.troops) - HOME_KEEP)
		if k < 300:
			continue
		from.append([pid, k])
		n += k
		tr += k * float(p.train)
	return {"n": n, "from": from, "guests": guests(w), "train": tr / maxf(1.0, n)}


## 맡겼을 때 살아 돌아오는 몫: 앞장선 장수들이 밝고 용맹할수록
static func auto_saved(w: World) -> float:
	var best := []
	for cid in w.chars_of(w.player):
		if not w.is_lord(cid):
			best.append(BattleCalc.might(w.chars[cid]))
	best.sort()
	best.reverse()
	var s := 0.0
	for i in mini(5, best.size()):
		s += float(best[i]) / 5.0
	return lerpf(SAVED_AUTO[0], SAVED_AUTO[1], clampf((s - 70.0) / 25.0, 0.0, 1.0))


# ---------- 막을 연다 ----------
static func begin(w: World, n: int) -> void:
	if Lords.on(w) and w.act < n:
		w.act = n
		w.flags["act%d" % n] = w.now()
		w.flags["act_card"] = n                # 화면에 큰 글씨로(realm_view.gd)
		w.say("― %s: %s ―" % [Lords.step_name(w), w.word("goal")], "act")
		return
	if not on(w) or w.act >= n:
		return
	w.act = n
	if n < 4:
		w.flags.erase("more")                  # 늘려 둔 기한은 그 막에서만(형양과 해하는 한 기한을 함께 쓴다)
	w.flags["act%d" % n] = w.now()
	w.flags["act_show"] = "act%d" % n          # 화면이 아직 보여 주지 않은 막(그림자극과 큰 글씨 — acts_view.gd)
	w.say("― %d막 「%s」 %s ―" % [n, NAMES[n], SEALS[n]], "act")


## 팽성에 갔다 왔다. saved = 살아 돌아온 몫(0~1)
static func march(w: World, saved: float, grade: String = "") -> Dictionary:
	var why := march_why(w)
	if why != "":
		return {"ok": false, "msg": why}
	saved = clampf(saved, 0.15, 0.8)
	w.orders_left -= 1
	var h := host(w)
	for x in h.from:
		w.provs[x[0]].troops = int(w.provs[x[0]].troops) - int(x[1])
	w.factions[w.player].grain = maxi(0, w.grain() - int(h.n * FOOD))
	var gs: Array = h.guests
	var back := int(h.n * saved) + GUEST * gs.size()
	var gold := LOOT + 60 * gs.size()
	w.factions[w.player].gold = w.gold() + gold
	w.stats["pengcheng"] = roundi(saved * 100.0)
	w.flags["marched"] = w.now()
	w.say("동벌초 — 제후 %d과 함께 %s명이 팽성에 들어갔다가, 항우의 삼만에게 하루 만에 무너졌다." % [gs.size(), Rules.fmt(int(h.n))], "lose")
	w.say("%s명이 살아서 형양에 닿았다. 팽성에서 실어 낸 보물 %d금이 남았다." % [Rules.fmt(back), gold], "")
	if grade != "":
		w.stats["direct"] = int(w.stats.get("direct", 0)) + 1
	enter(w, "xingyang", {"back": back, "train": float(h.train), "marched": true, "guests": gs.size()})
	w.flags["act_show"] = "act3" if grade != "" else "act3_all"
	Events.check(w)
	return {"ok": true, "n": int(h.n), "saved": saved, "grade": grade, "msg": "형양까지 물러났다", "back": back, "lost": int(h.n) - int(h.n * saved), "gold": gold, "guests": gs}


## 팽성에 가지 않았다: 제를 누른 항우가 더 많은 군사를 이끌고 온다
static func waited(w: World) -> void:
	w.flags["waited"] = w.now()
	enter(w, "xingyang", {"back": 0, "train": 40.0, "marched": false, "guests": 0})
	w.flags["act_show"] = "act3_wait"
	Events.check(w)


## 항우가 온다는 소식(사건의 effects에 적힌 waited)은 먼저 읽히고, 창이 다 치워진 뒤에 막이 넘어간다. 넘겼으면 true
static func due(w: World) -> bool:
	if not w.flags.has("act_due") or not w.queue.is_empty() or w.ended != "":
		return false
	w.flags.erase("act_due")
	waited(w)
	return true


# ---------- 형양의 자료로 ----------
## 이야기의 자료를 바꾸어 단다. 우리 땅·군사·사람·시설은 그대로 두고, 초와 새 적들을 자료의 자리에 세운다.
static func enter(w: World, id: String, how: Dictionary) -> void:
	var d := World.read_scenario(id)
	if d.is_empty():
		return
	var was: Dictionary = w.scen
	w.scen_id = id
	w.scen = d
	w.shift = w.now() - World.key(int(d.start[0]), int(d.start[1]))
	w.act = int(d.get("act", 3))
	w.flags.erase("more")
	w.flags["act%d" % w.act] = w.now()
	# 두 자료에 같은 이름의 사건(머리글·승패)이 있다: 새 자료의 것이 다시 일어날 수 있게
	for e in d.get("events", []):
		if w.fired.has(e.id) and not e.get("repeat", false):
			w.fired.erase(e.id)
	w.queue.clear()
	w.chu = int(d.get("chu_alert", 60))
	w.schemes = w.schemes.filter(func(s): return d.get("schemes", {}).has(s.kind))
	_factions(w, d)
	_people(w, d)
	_lands(w, d)
	_front(w, d, how)
	_places(w, d)
	Hegemon.start(w)
	_weigh(w, d, how)
	# 「그 땅을 얻었다」는 사건(taken)은 막이 열릴 때 이미 우리 땅이면 지나간 일로 친다
	for e in d.get("events", []):
		if e.get("taken", false) and Events.cond_ok(w, e.get("cond", {}), e.id):
			w.fired[e.id] = w.now()
	w.fix_governors()
	for pid in w.provs:
		if w.provs[pid].governor == "":
			w.provs[pid].governor = BattleCalc.best_governor(w, pid, w.owner(pid))
	w.say("― %d막 「%s」 %s ―" % [w.act, NAMES[w.act], SEALS[w.act]], "act")
	if was.has("words"):
		w.say("이제부터의 목표: %s." % w.word("goal"), "")


static func _factions(w: World, d: Dictionary) -> void:
	for fid in d.factions:
		var s: Dictionary = d.factions[fid]
		if not w.factions.has(fid):
			w.factions[fid] = World._faction(s)
			continue
		var f: Dictionary = w.factions[fid]
		if fid == w.player or not f.alive:
			continue
		f.ai = s.get("ai", f.ai)
		f.gold = maxi(int(f.gold), int(s.get("gold", 0)))
		f.grain = maxi(int(f.grain), int(s.get("grain", 0)))
		if s.get("lord", "") != "" and w.chars[s.lord].status in ["active", "offmap", "wander", "hidden"] and w.chars[s.lord].faction in ["", fid]:
			f.lord = s.lord
			f.lord_name = ""
		for x in s.get("war", []):
			w.declare_war(fid, x)
	# 두 편 사이에 남은 작은 왕들: 새 자료에 없는 나라는 한에 붙는다(하남·은·남양) — 팽성으로 가는 길에 모두 따라나섰다
	for fid in w.factions.keys():
		if fid == w.player or d.factions.has(fid) or not w.alive(fid):
			continue
		if w.at_war(fid, w.player):
			continue                    # 끝까지 싸우던 나라는 그대로 적으로 남는다
		w.flags["%s_joined" % fid] = true
		Events.faction_join(w, fid, 55, true)


## 새로 이야기에 드는 사람(수하·팽월·진여·이좌거 …)과, 그사이 우리에게 왔어야 할 사람(장이·장량·진평)
static func _people(w: World, d: Dictionary) -> void:
	for cid in d.chars:
		var s: Dictionary = d.chars[cid]
		var c: Dictionary = w.chars[cid]
		if c.status == "offmap" and s.get("status", "") != "offmap":
			var fid: String = s.get("faction", "")
			if fid != "" and not Guests.data().people.has(cid) and (not w.alive(fid) or w.provs_of(fid).is_empty()):
				continue
			if Guests.data().people.has(cid):
				Guests.enter(w, cid, s)
				continue
			w.chars[cid] = w._person(cid, s)
			if fid == w.player:
				w.chars[cid].at = Events.capital(w, w.player)
		elif s.get("faction", "") == w.player and c.status in ["away", "free", "wander", "hidden"] and cid in ["zhangliang", "chenping", "zhanger"]:
			Events.join(w, cid, int(s.get("loyalty", 80)))
		elif s.get("faction", "") == w.player and c.status == "active" and c.faction == "chu" and cid == "chenping":
			Events.join(w, cid, int(s.get("loyalty", 74)))
		# 자리(벼슬)는 우리 사람이 아니면 새 자료를 따른다
		if c.faction != w.player and s.get("title", "") != "":
			c.title = s.title
	# 형세가 기울자 두 왕은 초로 달아난다(마음을 얻어 둔 사람은 남는다)
	for cid in ["simaxin", "dongyi"]:
		var c: Dictionary = w.chars[cid]
		if c.status == "active" and c.faction == w.player and int(c.loyalty) < 75:
			c.faction = "chu"
			c.loyalty = 60
			w.say("%s 형세가 기운 것을 보고 초로 달아났다." % World.i_ga(c.name), "warn")


## 초와 다른 나라의 땅: 주인은 지금 그대로 두고, 군사와 성은 적어도 새 자료만큼
static func _lands(w: World, d: Dictionary) -> void:
	for pid in d.provinces:
		var s: Dictionary = d.provinces[pid]
		var p: Dictionary = w.provs[pid]
		if p.owner == w.player or p.owner != s.owner:
			continue
		p.troops = maxi(int(p.troops), int(s.troops)) if p.owner != "chu" else int(s.troops)
		p.train = maxf(float(p.train), float(s.train))
		p.wall = maxf(float(p.wall), float(s.wall))


## 앞줄(형양·성고·낙양·완)에 군사를 세운다: 살아 돌아온 군사를 나누고, 모자란 만큼은 소하가 관중에서 모아 보낸다
static func _front(w: World, d: Dictionary, how: Dictionary) -> void:
	var front := ["xingyang", "chenggao", "luoyang", "wan"]
	var back := int(how.back)
	var share := {"xingyang": 0.55, "chenggao": 0.15, "luoyang": 0.3, "wan": 0.0}
	var sent := 0
	for pid in front:
		if not w.is_mine(pid):
			var was := w.owner(pid)
			Events._evict(w, pid, was)
			BattleCalc.change_owner(w, pid, w.player)
			BattleCalc.check_faction(w, was)
		var p: Dictionary = w.provs[pid]
		var s: Dictionary = d.provinces[pid]
		var add := int(back * float(share[pid]))
		var t0 := int(p.troops)
		p.train = (t0 * float(p.train) + add * float(how.train)) / maxf(1.0, float(t0 + add))
		p.troops = t0 + add
		var need := int(int(s.troops) * FILL) - int(p.troops)
		if need > 0:
			p.train = (float(p.troops) * float(p.train) + need * 40.0) / float(int(p.troops) + need)
			p.troops = int(p.troops) + need
			sent += need
		p.wall = maxf(float(p.wall), float(s.wall))
		p.support = maxf(float(p.support), 40.0)
	if sent > 0:
		w.say("소하가 관중의 늙은이와 어린이까지 모아 군사 %s명을 보내 앞줄을 채웠다." % Rules.fmt(sent), "good")
	# 뒤에 남은 땅은 태수들이 알아서 돌본다(손이 덜 가게)
	for pid in w.provs_of(w.player):
		if not pid in front:
			w.provs[pid].auto = true


## 사람들을 새 자료의 자리로: 초의 장수들, 그리고 팽성에 갔던(뒤의 땅을 맡지 않은) 우리 장수들
static func _places(w: World, d: Dictionary) -> void:
	for cid in d.chars:
		var s: Dictionary = d.chars[cid]
		var c: Dictionary = w.chars[cid]
		if c.status != "active" or s.get("faction", "") != c.faction or not w.provs.has(s.get("at", "")):
			continue
		var home: String = c.at
		var guard: bool = c.faction == w.player and w.provs.has(home) and w.is_mine(home) and w.provs[home].governor == cid \
			and not home in ["xingyang", "chenggao", "luoyang", "wan"] and cid != "hanxin"
		if guard or w.owner(s.at) != c.faction:
			continue
		if w.provs.has(home) and w.provs[home].governor == cid:
			w.provs[home].governor = ""
		c.at = s.at
	for pid in d.provinces:
		var g: String = d.provinces[pid].get("governor", "")
		if g != "" and w.active(g) and w.chars[g].at == pid and w.chars[g].faction == w.owner(pid):
			w.provs[pid].governor = g
	# 도읍은 관중 동쪽의 역양이 되고, 앞줄의 도읍은 낙양이다(잡혀도 이 두 곳이 버틴다)


## 항우의 무게: 우리 군사가 자료보다 많으면 그만큼 많이 끌고 온다. 팽성에 가지 않았으면 덜 지쳐 있다
static func _weigh(w: World, d: Dictionary, how: Dictionary) -> void:
	if w.chu_army.is_empty():
		return
	var base := 0
	for pid in d.provinces:
		if d.provinces[pid].owner == w.player:
			base += int(d.provinces[pid].troops)
	var k := clampf(float(w.troops_of(w.player)) / maxf(1.0, float(base)), 1.0, HEAVY)
	if not how.marched:
		k = maxf(k, 1.25)
		w.chu_army.tired = maxf(0.0, float(w.chu_army.tired) - 6.0)
	w.chu_army.troops = int(int(w.chu_army.troops) * k / 100.0) * 100
	w.chu_army.max = int(w.chu_army.troops)
	w.chu_army.tired = float(w.chu_army.tired) + 0.8 * int(how.guests)
