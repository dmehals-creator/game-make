extends SceneTree
## 지도의 규칙이 적힌 대로 셈되는지 하나씩: 곡식 풀기(손으로 · 태수가 스스로), 성을 연 길에 따른 성벽, 일기토의 끝, 맡긴 싸움의 일기토 한 줄.
##   godot --headless --path . --script tests/rules_check.gd      문제가 없으면 종료 코드 0

var bad := 0
var seen := 0


func _init() -> void:
	for id in World.SCENARIOS:
		_relief(id)
		_auto(id)
		_opened(id)
		_bout(id)
		_court(id)
		_advice(id)
	_absent()
	_named()
	_retake()
	_travel()
	_growth()
	_surrender()
	_intrigue()
	print("[규칙] 살핀 것 %d · 문제 %d" % [seen, bad])
	quit(1 if bad > 0 else 0)


func _ok(cond: bool, what: String) -> void:
	seen += 1
	if not cond:
		bad += 1
		print("[규칙] 문제: ", what)


func _new(id: String, n: int = 7) -> World:
	var w := World.new_game(id, n)
	Turn.start(w)
	w.factions[w.player].grain = 90000
	return w


## 단에 오르지 못한 한신도 3막부터는 대장이 될 수 있다(막이 바뀌면 단에 올릴 사건이 없다)
func _named() -> void:
	var w := _new("hanzhong")
	_ok(not w.can_lead("hanxin") and w.unnamed("hanxin") and Court.can_sit(w, "advisor", "hanxin") != "", "1막: 단에 오르기 전의 한신이 대장이 됨")
	w.act = 3
	_ok(w.can_lead("hanxin") and Court.can_sit(w, "general", "hanxin") == "", "3막: 한신이 대장이 되지 못함")
	w.act = 1
	w.flags["general_named"] = w.now()
	_ok(w.can_lead("hanxin"), "단에 오른 한신이 대장이 되지 못함")


## 초나라와 맞설 수 없는 1막에도, 초나라에 빼앗긴 우리 땅은 되찾으러 갈 수 있다. 본디 초나라 땅은 안 된다
func _retake() -> void:
	var w := _new("hanzhong")
	BattleCalc.change_owner(w, "jiangzhou", "chu")
	_ok(Orders.can_attack(w, "nanzheng", "jiangzhou") == "", "빼앗긴 강주를 되찾으러 갈 수 없음: %s" % Orders.can_attack(w, "nanzheng", "jiangzhou"))
	BattleCalc.change_owner(w, "jiangling", "chu")
	_ok(Orders.can_attack(w, "jiangzhou", "jiangling") != "", "막히지 않음")
	BattleCalc.change_owner(w, "jiangzhou", "han")
	_ok(Orders.can_attack(w, "jiangzhou", "jiangling") != "", "우리 땅이 아니었던 초나라 땅을 1막에 침")
	BattleCalc.change_owner(w, "jiangling", "han")
	BattleCalc.change_owner(w, "jiangling", "chu")
	_ok(Orders.can_attack(w, "jiangzhou", "jiangling") == "", "얻었다가 빼앗긴 강릉을 되찾으러 갈 수 없음")


## 벼슬: 처음 자리 · 한 사람 한 자리 · 힘이 드는 곳 · 거두기 · 떠난 사람의 자리 · 저장
func _court(id: String) -> void:
	var w := _new(id)
	_ok(Court.holder(w, "chancellor") == "xiaohe", id + ": 승상이 소하가 아님")
	_ok(Court.holder(w, "advisor") == "", id + ": 책사 자리가 처음부터 차 있음")
	_ok(w.chars.xiaohe.title == "승상", id + ": 소하의 벼슬 이름이 " + w.chars.xiaohe.title)
	var home: String = w.provs_of(w.player)[0]
	var g0 := Rules.gold_income(w, home)
	var u0 := Rules.grain_use(w, w.player)
	var side := {"faction": w.player, "troops": 10000, "train": 50.0, "leader": "", "lieuts": [], "attacking": true}
	var gen := Court.holder(w, "general")
	var p0 := BattleCalc.power(w, side, 10000.0)
	var others := w.chars_of(w.player).filter(func(x): return Court.can_sit(w, "advisor", x) == "" and Court.seat_of(w, x) == "")
	_ok(others.size() >= 3, id + ": 벼슬을 줄 사람이 모자람")
	var a: String = others[0]
	w.chars[a].loyalty = 60
	_ok(Court.appoint(w, "advisor", a).ok and Court.holder(w, "advisor") == a, id + ": 책사를 앉히지 못함")
	_ok(int(w.chars[a].loyalty) == 60 + Court.FIRST and w.chars[a].title == "책사", "%s: 첫 벼슬의 충성 %d · 이름 %s" % [id, int(w.chars[a].loyalty), w.chars[a].title])
	_ok(Court.appoint(w, "granary", a).ok and Court.holder(w, "advisor") == "" and int(w.chars[a].loyalty) == 60 + Court.FIRST, id + ": 옮긴 뒤에도 앞자리가 남거나 충성이 또 오름")
	var saved := w.grain()
	_ok(Rules.grain_use(w, w.player) <= u0 and w.grain() == saved, id + ": 치속내사가 있는데 곡식을 더 먹음")
	_ok(Court.dismiss(w, "granary").ok and int(w.chars[a].loyalty) == 60 + Court.FIRST - Court.STRIP and w.chars[a].title == w.scen.chars[a].get("title", ""), "%s: 거둔 뒤 충성 %d · 이름 %s" % [id, int(w.chars[a].loyalty), w.chars[a].title])
	_ok(not Court.appoint(w, "advisor", w.lord(w.player)).ok, id + ": 임금이 벼슬을 받음")
	Court.dismiss(w, "chancellor")
	_ok(Rules.gold_income(w, home) < g0, id + ": 승상이 없는데 돈이 그대로임")
	if gen != "":
		Court.dismiss(w, "general")
		_ok(BattleCalc.power(w, side, 10000.0) < p0, id + ": 대장군이 없는데 힘이 그대로임")
	var foe := side.duplicate()
	foe.faction = "chu"
	var f0 := BattleCalc.power(w, foe, 10000.0)
	_ok(Court.fill(w) >= 3 and Court.empty_seats(w).is_empty(), "%s: 알맞게 채운 뒤에도 빈자리 %s" % [id, str(Court.empty_seats(w))])
	_ok(is_equal_approx(BattleCalc.power(w, foe, 10000.0), f0), id + ": 적까지 대장군의 힘을 받음")
	var seen_who := {}
	for s in w.posts:
		_ok(not seen_who.has(w.posts[s]), id + ": 한 사람이 두 자리")
		seen_who[w.posts[s]] = true
	var again := World.from_dict(w.to_dict())
	_ok(again.posts == w.posts, id + ": 저장했다 불러오면 벼슬이 바뀜")
	var d := w.to_dict()
	d.erase("posts")
	_ok(Court.holder(World.from_dict(d), "chancellor") == "xiaohe", id + ": 지난 저장에 처음 벼슬이 없음")
	var adv := Court.holder(w, "advisor")
	w.chars[adv].status = "free"
	w.chars[adv].faction = ""
	_ok(Court.holder(w, "advisor") == "" and Advice.plan(w).is_empty(), id + ": 떠난 책사가 말함")
	Court.sync(w)
	_ok(not w.posts.has("advisor"), id + ": 떠난 사람의 자리가 비지 않음")


## 귀띔: 책사가 없으면 조용하고, 있으면 어느 땅 · 어느 창에서나 짧게 말한다. 말한 숫자는 게임의 주사위를 건드리지 않는다
func _advice(id: String) -> void:
	var w := _new(id)
	w.factions[w.player].gold = 1500
	_ok(Advice.plan(w).is_empty() and Advice.on_land(w, w.provs_of(w.player)[0]).is_empty(), id + ": 책사가 없는데 말함")
	var line := 0
	for cid in Court.fit(w, "advisor").filter(func(x): return Court.seat_of(w, x) in ["", "advisor"]).slice(0, 9):
		Court.appoint(w, "advisor", cid)
		var state := w.rng.state
		var plan := Advice.plan(w)
		_ok(not plan.is_empty(), "%s: 책사 %s 첫 달에 할 말이 없음" % [id, w.cname(cid)])
		var says: Array = plan.map(func(x): return [x.text, x.why, x.label])
		for pid in w.provs:
			var s := Advice.on_land(w, pid)
			_ok(w.provs[pid].offmap or not s.is_empty(), "%s: %s에 할 말이 없음" % [id, w.pname(pid)])
			if not s.is_empty():
				says.append([s.text, s.why])
		for from in w.provs_of(w.player):
			for to in w.neighbors(from):
				if not w.is_mine(to) and not w.provs[to].offmap:
					var b := Advice.best_attack(w, from, to)
					if not b.is_empty():
						for k in [1.0, 0.3]:
							var st := {"leader": b.leader, "lieuts": b.lieuts, "troops": int(b.troops * k)}
							var o := BattleCalc.odds(w, Orders.make_attack(w, from, to, b.leader, b.lieuts, st.troops)) if st.troops >= 1000 else 0.0
							var s := Advice.on_attack(w, from, to, st, o)
							says.append([s.text, s.why])
				elif w.is_mine(to):
					var s := Advice.on_move(w, from, to, 1000)
					if not s.is_empty():
						says.append([s.text, s.why])
		for s in [Advice.on_build(w, w.provs_of(w.player)[0]), Advice.on_recruit(w, cid), Advice.on_reward(w), Advice.on_trade(w), Advice.on_scheme(w, "song", cid, w.provs.keys().filter(func(q): return w.at_war(w.player, w.owner(q)))),
				Advice.on_defend(w, {"to": w.provs_of(w.player)[0]}, 0.2), Advice.on_defend(w, {"to": w.provs_of(w.player)[0]}, 0.6), Advice.on_defend(w, {"to": w.provs_of(w.player)[0]}, 0.9)]:
			says.append([s.text, s.why])
		for t in says:
			for x in t:
				line += 1
				_ok(x.length() <= 96 and not "%" in x.replace("%", "", ) and not "  " in x, "%s: 말이 길거나 어긋남(%d자) — %s" % [id, x.length(), x])
				for hole in ["%s", "%d", "null", "()", "<"]:
					_ok(not hole in x, "%s: 말에 빈틈 — %s" % [id, x])
			_ok(String(t[0]) != "", id + ": 빈 말")
		_ok(w.rng.state == state, id + ": 귀띔이 게임의 주사위를 굴림")
		_ok(Advice.opening(w, "x") != "", id + ": 말머리가 없음")
	print("[규칙] %s: 책사의 말 %d마디" % [id, line])


## 12/29 운영자: 장량이 없는데 장량이 말한다 → 곁에 없는 우리 사람은 사건에서도 말하지 않는다
func _absent() -> void:
	var w := World.new_game("hanzhong", 3)
	_ok(w.chars.zhangliang.status == "away" and int(w.chars.zhangliang.away) == World.key(-206, 11), "206년 4월에 장량이 곁에 있음")
	_ok(Court.absent(w, "zhangliang") and not Court.absent(w, "xiaohe") and not Court.absent(w, "xiangyu"), "곁에 없는 사람을 가리지 못함")
	Turn.start(w)
	for q in w.queue:
		var e := Events.find(w, q.id)
		for c in e.get("cast", []):
			_ok(not Court.absent(w, c[0]), "첫 달 사건 %s에서 곁에 없는 %s 말함" % [q.id, w.cname(c[0])])
	# 글 속의 이름도: 곁에 없으면 대신 말하는 사람의 이름으로, 있으면 그대로. 자료의 모든 글에 빈틈이 남지 않는다
	_ok(Events.fill(w, "{i:zhangliang} 말한다") == World.i_ga(w.cname(Court.mouth(w))) + " 말한다", "글 속의 장량: " + Events.fill(w, "{i:zhangliang} 말한다"))
	_ok(Events.fill(w, "{i:xiaohe} 말한다") == "소하가 말한다", "글 속의 소하: " + Events.fill(w, "{i:xiaohe} 말한다"))
	for id in World.SCENARIOS:
		var x := _new(id)
		for e in x.scen.events:
			var t := Events.text(x, e)
			_ok(not t.contains("{") or t.contains("{spy_"), "%s 사건 %s의 글에 빈틈" % [id, e.id])
	_ok(Court.mouth(w) != "zhangliang" and not w.is_lord(Court.mouth(w)), "대신 말할 사람이 " + w.cname(Court.mouth(w)))


func _relief(id: String) -> void:
	var w := _new(id)
	var pid: String = w.provs_of(w.player)[0]
	var p: Dictionary = w.provs[pid]
	p.support = 34.0
	var left := w.orders_left
	var cost := Rules.relief_cost(w, pid)
	_ok(Orders.can_relief(w, pid) == "", id + ": 민심이 낮은데 곡식을 풀 수 없음 — " + Orders.can_relief(w, pid))
	_ok(Orders.relief(w, pid).get("ok", false), id + ": 곡식 풀기가 되지 않음")
	_ok(int(p.support) == 34 + int(Rules.RELIEF_GAIN), id + ": 민심이 %d" % int(p.support))
	_ok(w.grain() == 90000 - cost and w.orders_left == left - 1, id + ": 곡식 %d · 할 일 %d" % [w.grain(), w.orders_left])
	_ok(Orders.can_relief(w, pid) != "", id + ": 한 달에 두 번 풀림")
	p.erase("fed")
	p.support = Rules.RELIEF_TOP
	_ok(Orders.can_relief(w, pid) != "", id + ": 민심이 높은데 풀림")
	p.support = 20.0
	w.factions[w.player].grain = cost - 1
	_ok(Orders.can_relief(w, pid) != "", id + ": 곡식이 모자란데 풀림")


func _auto(id: String) -> void:
	var w := _new(id)
	var pid: String = w.provs_of(w.player)[0]
	var p: Dictionary = w.provs[pid]
	for q in w.provs_of(w.player):
		w.provs[q]["auto"] = q == pid
		w.provs[q].support = 30.0
	var left := w.orders_left
	Rules.auto_relief(w)
	_ok(int(p.support) == 30 + int(Rules.RELIEF_GAIN), id + ": 태수가 스스로 풀지 않음(민심 %d)" % int(p.support))
	_ok(w.orders_left == left, id + ": 태수가 푸는데 할 일이 듦")
	_ok(w.provs_of(w.player).all(func(q): return q == pid or int(w.provs[q].support) == 30), id + ": 맡기지 않은 땅까지 품")
	Rules.auto_relief(w)
	_ok(int(p.support) == 30 + int(Rules.RELIEF_GAIN), id + ": 태수가 한 달에 두 번 품")
	p.erase("fed")
	p.support = 30.0
	w.factions[w.player].grain = Rules.relief_cost(w, pid) + 10
	Rules.auto_relief(w)
	_ok(int(p.support) == 30, id + ": 곡식이 빠듯한데 태수가 품")


## 우리 땅 옆의 적 땅 하나를 쳐 이긴 것으로 하고 성벽을 본다
func _take(id: String, extra: Dictionary, n: int = 7, auto := false) -> Dictionary:
	var w := _new(id, n)
	var best := func(q): return w.chars_at(q, w.player).reduce(func(m, c): return maxi(m, int(w.chars[c]["str"])), 0)
	var froms := w.provs_of(w.player)
	froms.sort_custom(func(x, y): return best.call(x) > best.call(y))          # 가장 센 장수가 있는 땅부터
	for from in froms:
		for to in w.neighbors(from):
			if w.is_mine(to) or w.provs[to].offmap or w.provs[to].owner == "" or w.road(from, to).is_empty() or w.road(from, to).get("state", "") == "burned":
				continue
			var men := w.chars_at(from, w.player).filter(func(c): return w.can_lead(c))
			if men.is_empty():
				continue
			men.sort_custom(func(x, y): return int(w.chars[x]["str"]) > int(w.chars[y]["str"]))
			w.provs[to].wall = 70.0
			w.provs[from].troops = 60000
			var a := Orders.make_attack(w, from, to, men[0], [], 50000)
			a.surprise = false
			w.provs[from].troops = 10000
			var owner: String = w.provs[to].owner
			w.agents[owner] = 3
			var def := BattleCalc.defender_side(w, to, false)
			var res := {"win": true, "ally_left": 0.8, "enemy_left": 0.2, "grade": "병"}
			res.merge(extra)
			if res.has("duel"):
				res.duel = {"id": def.leader, "fate": extra.duel}
			var r := BattleCalc.resolve(w, a) if auto else BattleCalc.apply_direct(w, a, res)
			return {"w": w, "to": to, "r": r, "wall": float(w.provs[to].wall), "agents": w.agents.has(owner), "leader": def.leader, "win": r.win}
	return {}


func _opened(id: String) -> void:
	for how in BattleCalc.OPEN_COST:
		var t := _take(id, {"opened": how})
		if t.is_empty():
			print("[규칙] %s: 칠 땅이 없어 성을 연 길은 살피지 않음" % id)
			return
		_ok(is_equal_approx(t.wall, 70.0 - float(BattleCalc.OPEN_COST[how])), "%s: %s로 열었는데 성벽이 %.0f" % [id, how, t.wall])
		_ok(t.agents == (how != "ruse"), "%s: %s 뒤의 첩자가 틀림" % [id, how])
	for fate in ["caught", "fled"]:
		var t := _take(id, {"duel": fate})
		if String(t.leader) == "":
			continue
		if fate == "caught":
			_ok(t.leader in t.r.captured or t.leader in t.r.killed, "%s: 일기토에서 사로잡은 %s 없음" % [id, t.w.cname(t.leader)])
		else:
			_ok(not (t.leader in t.r.captured), "%s: 달아난 %s 붙잡힘" % [id, t.w.cname(t.leader)])


func _bout(id: String) -> void:
	var said := 0
	for n in 24:
		var t := _take(id, {}, n + 1, true)
		if t.is_empty():
			return
		var line: String = t.r.get("bout", "")
		if line != "":
			said += 1
			_ok(bool(t.win), id + ": 진 싸움에 일기토를 자랑함")
	print("[규칙] %s: 맡긴 싸움 24번에 일기토 소식 %d번" % [id, said])


## M4-12: 먼 길은 한 번에 떠나 한두 달 뒤에 닿고, 군사는 이웃까지만
func _travel() -> void:
	var w := _new("hanzhong")
	for p in ["chencang", "xianyang", "yueyang"]:
		BattleCalc.change_owner(w, p, "han")
	var lands: Array = w.provs_of("han")
	var from := "nanzheng"
	var far := ""
	for p in lands:
		if Orders.trip_months(w, from, p) >= 1:
			far = p
	_ok(far != "", "먼 땅이 없음: " + str(lands))
	if far == "":
		return
	var n := Orders.trip_months(w, from, far)
	var cid := ""
	for c in w.chars_at(from, "han"):
		if not w.is_lord(c) and not w.chars[c].acted and cid == "":
			cid = c
	var r := Orders.travel(w, from, far, [cid])
	_ok(r.ok and w.chars[cid].status == "away" and Orders.travelers(w).has(cid), "먼 길을 떠나지 못함: " + str(r))
	_ok(not Orders.travel(w, from, far, [w.lord("han")]).ok, "임금이 먼 길을 떠남")
	_ok(not Orders.move(w, from, far, [], 1000).ok, "군사가 먼 땅으로 한 번에 감")
	for i in n:
		Turn.end_month(w)
		w.incoming.clear()
		Turn.finish_month(w)
		w.queue.clear()
	_ok(w.chars[cid].status == "active" and w.chars[cid].at == far, "%d달 뒤에 닿지 않음: %s %s" % [n, w.chars[cid].status, w.chars[cid].at])


## 성장은 더디다: 공으로 많아야 넷, 배워서 많아야 넷. 백을 넘는 것은 항우의 무력뿐
func _growth() -> void:
	var w := _new("xingyang")
	var c: Dictionary = w.chars["guanying"]
	var was := int(c["str"])
	Growth.by_merit(w, "guanying", 0, 500)
	_ok(int(c["str"]) - was <= 4, "공으로 %d 오름" % (int(c["str"]) - was))
	var i0 := int(c["int"])
	for i in 9:
		Growth.learn(w, "guanying", "int", 3)
	_ok(int(c["int"]) - i0 <= Growth.TAUGHT, "배워서 %d 오름" % (int(c["int"]) - i0))
	Growth.lift(w, "xiangyu", "str", 50)
	_ok(int(w.chars.xiangyu["str"]) == 110, "항우의 무력 끝이 %d" % int(w.chars.xiangyu["str"]))
	var over: Array = w.chars.keys().filter(func(q): return q != "xiangyu" and int(w.chars[q]["str"]) > 100)
	_ok(over.is_empty(), "백을 넘은 사람 " + str(over))
	Growth.lift(w, "fankuai", "str", 50)
	_ok(int(w.chars.fankuai["str"]) <= 100, "번쾌가 백을 넘음")


## 임금이 항복해도 다른 성의 장수가 모두 따르지는 않는다
func _surrender() -> void:
	var w := _new("hanzhong")
	var lands: Array = w.provs_of("sai")
	var stay: Array = lands.filter(func(p): return w.chars[w.factions.sai.lord].at != p and not w.chars_at(p, "sai").is_empty())
	var all := 0
	for p in lands:
		all += int(w.provs[p].troops)
	Events.faction_join(w, "sai", 45)
	_ok(w.provs_of("han").size() >= 1 and w.chars.simaxin.faction == "han", "새왕이 오지 않음")
	_ok(w.provs_of("sai").size() == stay.size(), "따르지 않는 성 %d곳이어야 하는데 %d곳" % [stay.size(), w.provs_of("sai").size()])
	var got := 0
	for p in lands:
		if w.is_mine(p):
			got += int(w.provs[p].troops)
	_ok(got <= int(all * 0.62), "항복한 군사가 너무 많음 %d / %d" % [got, all])


## 상대가 우리 사람을 빼 가고 계책을 쓴다: 충성 높은 이는 넘어가지 않고, 낮은 이는 때로 넘어간다
func _intrigue() -> void:
	var tried := 0
	var lost := 0
	var loyal_lost := 0
	for sd in 12:
		var w := _new("xingyang", 100 + sd)
		var who: Array = Intrigue.targets(w)
		if who.is_empty():
			continue
		for c in w.chars_of(w.player):
			if not w.is_lord(c):
				w.chars[c].loyalty = 95
		w.chars[who[0]].loyalty = 30
		for i in 14:
			w.flags["_intr_" + who[0]] = -99999
			Intrigue.month(w)
			w.month = w.month % 12 + 1
			if w.month == 1:
				w.year += 1
		tried += int(w.stats.get("intrigue", 0))
		if w.chars[who[0]].faction != w.player:
			lost += 1
		for c in w.chars:
			if c != who[0] and w.chars[c].faction != w.player and World.new_game("xingyang", 100 + sd).chars[c].faction == w.player:
				loyal_lost += 1
	_ok(tried >= 12, "상대가 꾀를 %d번만 씀(12판 × 14달)" % tried)
	_ok(lost >= 2, "충성 30인 장수가 %d / 12판에서만 넘어감" % lost)
	_ok(loyal_lost == 0, "충성 95인 사람이 %d명 넘어감" % loyal_lost)
