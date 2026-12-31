## 손님의 규칙 시험(docs/design.md 0-12절): godot --headless --path . --script tests/guests_test.gd
## 사람마다 뜻을 채운 세상을 만들어 정말 오는지, 있을 수 없는 뜻이 없는지, 206년 첫 달의 고르는 맛, 결 · 큰 공사 · 물음 · 사연 · 옛 저장을 본다.
extends SceneTree

var bad := 0


func _err(t: String) -> void:
	bad += 1
	print("  !! ", t)


func _want(ok: bool, t: String) -> void:
	if not ok:
		_err(t)


func _init() -> void:
	_data()
	for s in World.SCENARIOS:
		_everyone(s)
	_first_month()
	_styles()
	_asks()
	_tales()
	_saves()
	print("==== 손님 시험: 잘못 %d" % bad)
	quit(1 if bad > 0 else 0)


## 자료: 땅 · 사람 · 시설 이름이 모두 있는 것인가, 칸보다 많은 시설을 바라지 않는가
func _data() -> void:
	var g := Guests.data()
	var r := World.realm()
	var all: Dictionary = g.people.merged(g.old)
	for cid in all:
		var p: Dictionary = all[cid]
		_want(g.ways.has(p.way), "%s 버릇 %s" % [cid, p.way])
		_want(g.kinds.has(p.kind), "%s 갈래 %s" % [cid, p.kind])
		for pid in p.get("at", []):
			_want(r.provinces.has(pid), "%s 없는 땅 %s" % [cid, pid])
		var need := 0
		for x in p.get("wish", []):
			if x.has("fac"):
				need += int(x.n)
				_want(Guests.FAC_WISH.has(x.fac), "%s 없는 시설 %s" % [cid, x.fac])
			if x.has("with"):
				_want(all.has(x["with"]), "%s 없는 벗 %s" % [cid, x["with"]])
			if x.has("own"):
				_want(r.provinces.has(x.own), "%s 없는 땅 %s" % [cid, x.own])
		for pid in p.get("at", []):
			_want(need <= Rules.SLOTS_MAX, "%s 칸보다 많은 시설 %d" % [cid, need])
	for cid in g.people:
		_want(r.skills.has(g.people[cid].skill) or g.skills.has(g.people[cid].skill), "%s 없는 재주 %s" % [cid, g.people[cid].skill])


## 뜻을 하나씩 채워 준다(그 사람이 바라는 세상)
func _grant(w: World, cid: String, deep := 0) -> void:
	var at := Guests.places(w, cid)
	var home: String = at[0] if not at.is_empty() else Events.capital(w, w.player)
	if not w.is_mine(home):
		BattleCalc.change_owner(w, home, w.player)
	var p: Dictionary = w.provs[home]
	p.slots = Rules.SLOTS_MAX
	var need := []
	for x in Guests.wishes(w, cid):
		if x.has("fac"):
			for i in int(x.n):
				need.append(x.fac)
		elif x.has("with"):
			_join(w, x["with"], deep + 1)
		elif x.has("own"):
			BattleCalc.change_owner(w, x.own, w.player)
		elif x.has("own_n"):
			for pid in w.provs.keys().slice(0, int(x.own_n)):
				BattleCalc.change_owner(w, pid, w.player)
		elif x.has("won"):
			w.stats.won = int(x.won)
		elif x.has("feat"):
			w.stats["f_" + String(x.feat)] = int(x.n)
		elif x.has("support"):
			p.support = 95.0
		elif x.has("post"):
			Court.appoint(w, "chancellor", "xiaohe")
		elif x.has("grain"):
			w.factions[w.player].grain = 500000
		elif x.has("style"):
			p["style"] = x.style
			for f in Rules.style_need(w, home, x.style):
				for i in int(Rules.style_need(w, home, x.style)[f]):
					need.append(f)
	if not need.is_empty():
		p.builds = need


func _join(w: World, cid: String, deep: int) -> void:
	if Guests.ours(w, cid) or deep > 6:
		return
	var c: Dictionary = w.chars[cid]
	if c.status in Guests.HOPE + ["army"]:
		_grant(w, cid, deep)
	Events.join(w, cid, 90)


func _everyone(scen: String) -> void:
	var n := 0
	var met := 0
	var lost := 0
	var base := World.new_game(scen, 3)
	for cid in base.chars:
		if base.chars[cid].status == "active" and base.chars[cid].faction != "chu":
			_want(base.provs[base.chars[cid].at].owner == base.chars[cid].faction, "%s %s: 처음부터 남의 땅에 있음" % [scen, cid])
		var st: String = base.chars[cid].status
		if not st in Guests.HOPE + ["army", "with"]:
			continue
		n += 1
		var w := World.new_game(scen, 3)
		w.chars[cid].from = []
		if st == "with":
			_join(w, Guests.wishes(w, cid)[0]["with"], 0)
			if Guests.due(w).any(func(x): return x.cid == cid):
				met += 1
			else:
				_err("%s %s: 벗이 와도 따라오지 않음" % [scen, cid])
			continue
		_grant(w, cid)
		# 다른 사람이 먼저 와도 이 사람까지는 몇 달 안에 온다
		var came := false
		for m in 40:
			if w.chars[cid].faction == w.player:
				came = true
				break
			Guests.lock(w)
			Guests.month(w)
			Guests.welcome_all(w)
			w.month = w.month % 12 + 1
			if w.month == 1:
				w.year += 1
		if came:
			met += 1
		elif int(w.chars[cid].get("tries", 0)) >= Contest.LAST:
			lost += 1          # 뜻은 채웠으나 맡긴 겨루기에서 세 번 모두 져 다른 임금에게 갔다(contest.gd)
		else:
			_err("%s %s(%s): 뜻을 채워도 오지 않음 — %s" % [scen, cid, w.cname(cid), str(Guests.dots(w, cid, Guests.spot(w, cid)))])
	_want(lost <= n / 5, "%s: 겨루기에 져서 놓치는 사람이 너무 많음 %d명" % [scen, lost])
	print("[%s] 소문 · 군중 · 벗으로 올 사람 %d명 가운데 %d명이 옴 · 세 번 져서 놓침 %d명 · 모두 %d명" % [scen, n, met, lost, base.chars.size()])


## 206년 첫 달: 무엇을 짓느냐로 다음 달 손님이 달라지고, 주창은 손을 쓰지 않아도 첫 손님으로 온다
func _first_month() -> void:
	var w := World.new_game("hanzhong", 1)
	Turn.start(w)
	_want(Guests.due(w).map(func(x): return x.cid) == ["zhouchang"], "첫 손님이 주창이 아님 " + str(Guests.due(w)))
	var who := {}
	for k in ["farm", "barracks", "inn", "shrine", "market", "forge"]:
		var d := Guests.draws(w, "nanzheng", k)
		who[k] = d.slice(0, 3).map(func(x): return w.cname(x.cid) + ("!" if x.left <= 0 else ""))
	print("[남정의 첫 칸] ", who)
	_want("장창!" in who.farm, "논밭 → 장창")
	_want("한왕 신!" in who.barracks, "병영 → 한왕 신")
	_want("여수!" in who.inn, "객사 → 여수")
	_want(who.shrine.size() >= 2, "사당 → 둘")
	var c := {}
	for k in ["farm", "market", "forge"]:
		c[k] = Guests.draws(w, "chengdu", k).slice(0, 3).map(func(x): return w.cname(x.cid) + ("!" if x.left <= 0 else ""))
	print("[성도의 첫 칸] ", c)
	_want("탁씨!" in c.forge and "왕온!" in c.market and "장창!" in c.farm, "성도의 고르는 맛")
	# 알린 손님은 꼭 온다(그 달에 다른 일이 있어도)
	Orders.build(w, "nanzheng", "farm")
	Turn.next_month(w)
	_want(Guests.ours(w, "zhouchang"), "주창이 오지 않음")
	_want(Guests.due(w).any(func(x): return x.cid == "zhangcang"), "장창이 이어 오지 않음 " + str(Guests.due(w)))
	# 뵙기: 하나 모자란 사람은 반드시 다음 달에
	var near := ""
	for pid in Guests.rumors(w):
		for x in Guests.rumors(w)[pid]:
			if x.lack == 1:
				near = x.cid
	var g0 := w.gold()
	_want(Guests.visit(w, near).get("left", 9) == 0 and w.gold() == g0 - Guests.GIFT, "뵙기")
	_want(Guests.due(w)[0].cid == near, "뵌 사람이 먼저 오지 않음")
	Turn.next_month(w)
	_want(Guests.ours(w, near), "뵌 사람이 오지 않음")
	_want(Guests.can_feast(w, "nanzheng") == "" or w.grain() < Guests.FEAST_GRAIN or w.gold() < Guests.FEAST_GOLD, "잔치 " + Guests.can_feast(w, "nanzheng"))


func _styles() -> void:
	for st in Rules.STYLES:
		var w := World.new_game("hanzhong", 1)
		w.factions.han.gold = 9000
		w.factions.han.grain = 300000
		Rules.set_style(w, "nanzheng", st)
		var use := Rules.grain_income(w, "nanzheng")
		for m in 8:
			Turn.next_month(w)
			w.queue.clear()
		_want(Rules.style(w, "nanzheng") == st, "%s 여덟 달에도 이루지 못함 %s" % [st, str(w.provs.nanzheng.builds)])
		var why := Orders.can_build(w, "nanzheng", "work_" + st)
		if w.provs.nanzheng.project.is_empty():
			_want(why == "", "%s 큰 공사: %s" % [st, why])
			Orders.build(w, "nanzheng", "work_" + st)
			for m in 4:
				Turn.next_month(w)
				w.queue.clear()
			_want(Rules.work_at(w, st) == "nanzheng", st + " 큰 공사가 서지 않음")
		print("[결 %s] %s · 곡식 %d → %d" % [st, str(w.provs.nanzheng.builds), use, Rules.grain_income(w, "nanzheng")])
	var w2 := World.new_game("xingyang", 1)
	BattleCalc.change_owner(w2, "jingxing", w2.player)
	var n := 0
	for v in Rules.style_need(w2, "jingxing", "倉").values():
		n += v
	_want(n == int(w2.provs.jingxing.slots), "칸이 모자란 땅의 결")


func _asks() -> void:
	for cid in Guests.data().asks:
		var q := Guests.ask(cid)
		_want(q.a.filter(func(x): return x.get("good", false)).size() in range(1, q.a.size()), "%s 맞는 답이 없거나 모두 맞음" % cid)
		var w := World.new_game("xingyang", 1)
		w.chars[cid].status = "guest"
		w.chars[cid].faction = ""
		w.guests.here = [{"cid": cid, "at": "luoyang", "how": "guest", "by": ""}]
		var wrong := 0
		for i in q.a.size():
			if not q.a[i].get("good", false):
				wrong = i
		_want(not Guests.welcome(w, cid, wrong).joined and not Guests.hoping(w, cid), "%s 틀렸는데 들어옴" % cid)


func _tales() -> void:
	var n := 0
	for t in Guests.data().tales:
		for i in t.choices.size():
			var w := World.new_game("xingyang", 1)
			w.factions.han.gold = 9999
			w.factions.han.grain = 99999
			w.tale = {"id": t.id, "at": "luoyang", "cid": "caoshen"}
			var r := Tales.choose(w, i)
			_want(not r.is_empty() and not String(r.text).contains("{"), "사연 %s %d" % [t.id, i])
			_want(not r.got.is_empty(), "사연 %s %d: 얻는 것이 없음" % [t.id, i])
			n += 1
	print("[사연] 고르기 %d가지" % n)


## 옛 저장: 새 사람이 없는 판을 열면 보태진다
func _saves() -> void:
	for s in World.SCENARIOS:
		var w := World.new_game(s, 1)
		var d := w.to_dict().duplicate(true)
		for cid in Guests.data().people:
			d.chars.erase(cid)
		d.erase("guests")
		var o := World.from_dict(d)
		_want(o.chars.size() == w.chars.size(), "옛 저장에 새 사람이 보태지지 않음")
		_want(not Guests.due(o).is_empty() or s != "hanzhong", "옛 저장에 손님이 오지 않음")
		Turn.next_month(o)
