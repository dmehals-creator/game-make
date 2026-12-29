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
