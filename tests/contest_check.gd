extends SceneTree
## 겨루어 얻는 사람(contest.gd): 이길 몫이 셈대로 나오는지 · 다섯 합 안에 끝나는지 · 사람마다 말과 듣는 방향이 있는지 ·
## 나설 사람과 한 달에 한 번 · 지고 다시 오기 · 세 번 지면 다른 나라로 · 재야에게 찾아가기 · 저장.
## 직접 하는 설전(Talk · data/debate.json): 말마다 답 셋 · 읽는 만큼 이기는지(잘 읽으면 이기고 아무렇게나 답하면 지는지) · 보물 · 같은 말을 되풀이하지 않는지.
##   godot --headless --path . --script tests/contest_check.gd      문제가 없으면 종료 코드 0

const ROUND := 4000

var bad := 0
var seen := 0


func _init() -> void:
	_lines()
	_asks()
	for id in World.SCENARIOS:
		_match(id)
		_talk(id)
		_door(id)
		_free(id)
	_lords()
	print("[겨루기] 살핀 것 %d · 문제 %d" % [seen, bad])
	quit(1 if bad > 0 else 0)


func _ok(cond: bool, what: String) -> void:
	seen += 1
	if not cond:
		bad += 1
		print("[겨루기] 문제: ", what)


func _new(id: String, n := 7, lord := "") -> World:
	var w := World.new_game(id, n) if lord == "" else World.new_game(id, n, lord)
	Turn.start(w)
	return w


## 손님으로 세운다
func _knock(w: World, cid: String, how := "guest") -> void:
	w.chars[cid].merge({"status": "guest", "faction": "", "known": false}, true)
	w.guests.here = [{"cid": cid, "at": w.provs_of(w.player)[0], "how": how, "by": ""}]


func _guests(w: World, k: String) -> Array:
	return w.chars.keys().filter(func(c): return w.chars[c].faction == "" and Contest.kind(w, c) == k)


## 말: 사람마다 듣는 방향 둘이 다르고, 겨룬 뒤의 한마디가 있고, 맡긴 일기토의 줄에 빈칸이 남지 않는다
func _lines() -> void:
	var d := Contest.data()
	for y in Contest.WAYS:
		_ok(d.ours[y].size() >= Contest.STEPS.size(), "%s의 말이 다섯 줄이 안 됨" % y)
	for k in Guests.data().kinds:
		_ok(d.theirs.get(k, d.theirs["꾀"]).size() >= 4, "%s의 대답이 모자람" % k)
	for k in d.blows:
		_ok(d.blows[k].size() >= (Contest.STEPS.size() if k in ["us", "them"] else 1), "맡긴 일기토의 줄이 모자람: %s" % k)
		for t in d.blows[k]:
			var s := Contest.fill(t, "번쾌", "근흡")
			_ok(not s.contains("{") and not s.contains("}"), "빈칸이 남음: %s" % s)
	for id in World.SCENARIOS:
		var w := _new(id)
		var n := {"duel": 0, "debate": 0}
		for c in w.chars:
			var k := Contest.kind(w, c)
			if k == "":
				continue
			n[k] += 1
			if k == "debate":
				var h := Contest.hear(w, c)
				_ok(h[0] in Contest.WAYS and h[1] in Contest.WAYS and h[0] != h[1], "%s의 듣는 방향이 이상함 %s" % [c, str(h)])
			for win in [true, false]:
				_ok(Contest.word(c, k, win).length() > 3, "%s의 끝말이 없음" % c)
		_ok(n.duel >= 20 and n.debate >= 20, "%s: 겨룰 사람이 적음 %s" % [id, str(n)])
		print("[겨루기] %s: 무장 %d · 문관 %d" % [id, n.duel, n.debate])


## 이길 몫: 온 판을 여러 번 해 본 값이 셈과 같고, 세 합에서 다섯 합 사이에 끝난다
func _match(id: String) -> void:
	var w := _new(id)
	var pairs := []
	for k in ["duel", "debate"]:
		var g := _guests(w, k)
		g.sort_custom(func(a, b): return Contest.might(w, a, k) < Contest.might(w, b, k))
		for c in [g[0], g[g.size() / 2], g[-1]]:
			var s := Contest.seconds(w, c, k)
			pairs.append([c, s[0], k])
			pairs.append([c, s[mini(3, s.size() - 1)], k])
	for x in pairs:
		for way in (Contest.WAYS if x[2] == "debate" else [""]):
			var want := Contest.odds(w, x[1], x[0], x[2], way)
			var won := 0
			var lo := 99
			var hi := 0
			for i in ROUND:
				var m := Contest.Match.new(w, x[0], x[1], x[2], way, i * 7919 + 13)
				while m.over == 0:
					m.strike()
				won += 1 if m.over > 0 else 0
				lo = mini(lo, m.n)
				hi = maxi(hi, m.n)
			_ok(absf(float(won) / ROUND - want) < 0.03, "%s 對 %s(%s): 셈 %.2f · 해 봄 %.2f" % [x[1], x[0], way, want, float(won) / ROUND])
			_ok(lo >= 3 and hi <= 5, "%s 對 %s: 합 %d~%d" % [x[1], x[0], lo, hi])
	# 맡긴 설전은 너무 쉽지 않다(운영자: "이길 확률이 너무 높다"): 가장 나은 사람을 내보내도 반반 안팎, 이름난 상대에게는 그 아래
	var sum := 0.0
	var gs := _guests(w, "debate")
	for c in gs:
		var p := Contest.odds(w, Contest.seconds(w, c, "debate")[0], c, "debate")
		sum += p
		_ok(p < 0.86, "%s: %s에게 맡긴 설전이 너무 쉬움 %.2f" % [id, c, p])
	print("[겨루기] %s: 맡긴 설전 평균 %.2f" % [id, sum / gs.size()])
	_ok(sum / gs.size() > 0.4 and sum / gs.size() < 0.68, "%s: 맡긴 설전의 이길 몫 평균 %.2f" % [id, sum / gs.size()])


## 설전의 말: 갈래마다 넉넉히 · 답 셋이 다 있고 단추에 들어가는 길이 · 이름을 적은 사람이 정말 있는지 · 보물
func _asks() -> void:
	var d := Contest.talk()
	var ids := {}
	var w := _new("hanzhong")
	var x := _new("xingyang")
	for a in d.asks:
		_ok(not ids.has(a.id), "말의 이름이 겹침 %s" % a.id)
		ids[a.id] = true
		_ok(a.way in Contest.WAYS and String(a.say).length() in range(12, 58), "%s: 말이 이상함(%d자)" % [a.id, String(a.say).length()])
		for y in Contest.WAYS:
			_ok(String(a.get(y, "")).length() in range(6, 54), "%s: %s의 답이 없거나 너무 김(%d자)" % [a.id, y, String(a.get(y, "")).length()])
		for c in a.get("who", []):
			_ok(w.chars.has(c) or x.chars.has(c), "%s: 없는 사람의 첫마디 %s" % [a.id, c])
			for v in [w, x]:
				if v.chars.has(c) and Guests.ask(c).is_empty():
					_ok(Contest.kind(v, c) in ["debate", ""] or v.chars[c].faction != "", "%s: %s는 설전을 하지 않는 사람" % [a.id, c])
	for f in ["han", "chu"]:
		for y in Contest.WAYS:
			_ok(d.asks.filter(func(a): return a.way == y and not a.has("who") and not f in a.get("not", [])).size() >= 12, "%s의 말이 모자람" % y)
	for k in Contest.WAYS:
		_ok(d.face[k].size() >= 3 and d.hit[k].size() >= 3 and d.miss[k].size() >= 3, "%s의 낯빛이나 대꾸가 모자람" % k)
		_ok(Contest.ANSWER[k] != k and Contest.ANSWER.values().has(k), "통하는 답이 고리를 이루지 않음")
	for r in d.tools:
		_ok(not Encounters.relic(r).is_empty() and String(d.tools[r].say).length() < 62 and (d.tools[r].get("eye", false) or d.tools[r].way in Contest.WAYS), "보물 %s의 말이 이상함" % r)


## 직접 하는 설전: 속까지 다 읽으면(전지) 거의 이기고, 보이는 것만으로 잘 고르면 대체로, 가끔 잘못 읽으면 반반, 아무렇게나 답하면 진다
func _talk(id: String) -> void:
	var w := _new(id)
	Court.appoint(w, "advisor", "xiaohe")
	var gs := _guests(w, "debate")
	gs.sort_custom(func(a, b): return Contest.might(w, a, "debate") > Contest.might(w, b, "debate"))
	var picks := gs.slice(0, 14)          # 말재주가 높은 상대들: 이름난 사람이 여기에 든다
	var tally := {"all": 0.0, "wise": 0.0, "man": 0.0, "blind": 0.0, "weak": 0.0}
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	const N := 60
	for c in picks:
		var list := Contest.seconds(w, c, "debate")
		for how in tally:
			var by: String = list[0] if how != "weak" else list[mini(6, list.size() - 1)]
			for i in N:
				var tk := Contest.Talk.new(w, c, by, i * 131 + 7)
				while tk.over == 0:
					tk.next()
					if how == "all":
						tk.give(Contest.ANSWER[tk.now.real])
					elif how == "blind" or (how in ["man", "weak"] and dice.randf() < 0.22):
						tk.give(Contest.WAYS[dice.randi() % 3])
					else:
						tk.give(tk.wise())
				_ok(tk.n <= Contest.Talk.SPAN and tk.heart >= 0.0 and tk.heart <= 1.0, "%s: 설전이 여섯 마디를 넘음" % c)
				tally[how] += 1.0 if tk.over > 0 else 0.0
	for how in tally:
		tally[how] /= float(picks.size() * N)
	print("[겨루기] %s: 직접 하는 설전 — 속을 다 앎 %.2f · 보이는 대로 잘 읽음 %.2f · 가끔 잘못 읽음 %.2f · 아무렇게나 %.2f · 말재주가 낮은 사람 %.2f" % [id, tally.all, tally.wise, tally.man, tally.blind, tally.weak])
	_ok(tally.all > 0.9, "%s: 속을 다 알아도 짐 %.2f" % [id, tally.all])
	_ok(tally.wise > 0.6 and tally.wise < 0.95, "%s: 잘 읽었을 때 %.2f" % [id, tally.wise])
	_ok(tally.man > 0.35 and tally.man < 0.8, "%s: 가끔 잘못 읽을 때 %.2f" % [id, tally.man])
	_ok(tally.blind < 0.2, "%s: 아무렇게나 답해도 이김 %.2f" % [id, tally.blind])
	_ok(tally.weak < tally.man - 0.08, "%s: 누가 나서든 같음 %.2f · %.2f" % [id, tally.weak, tally.man])
	# 보물: 한 번씩, 반드시 통한다. 병서는 속을 보여 주고 말을 쓰지 않는다. 말문이 막히면 깎인다
	var c: String = picks[0]
	var by: String = Contest.seconds(w, c, "debate")[0]
	w.chars[by]["relics"] = ["strategy_book", "counting_rods"]
	if Contest.tools(w, by).size() == 2:
		var tk := Contest.Talk.new(w, c, by, 5)
		tk.next()
		var h0 := tk.heart
		_ok(tk.give("tool:strategy_book").how == "open" and tk.n == 0 and tk.now.read and tk.heart == h0, "%s: 병서가 말 한마디를 씀" % id)
		_ok(tk.give("tool:counting_rods").how == "hit" and tk.heart > h0 and tk.n == 1, "%s: 산가지가 통하지 않음" % id)
		for i in 3:
			if tk.over == 0:
				_ok(tk.next().read, "%s: 병서를 폈는데 속이 보이지 않음" % id)
				h0 = tk.heart
				_ok(tk.give("").how == "late" and tk.heart < h0, "%s: 말문이 막혔는데 그대로" % id)
	else:
		_ok(false, "%s: 지닌 보물을 설전에서 꺼내지 못함 %s" % [id, Encounters.relics_of(w, by)])
	# 같은 말을 되풀이하지 않는다(이어지는 다섯 판), 저장해도 남는다
	w.flags.erase("talked")
	var said := []
	for i in 5:
		var tk := Contest.Talk.new(w, picks[i], by, i * 977 + 3)
		while tk.over == 0:
			var a: Dictionary = tk.next()
			_ok(not a.id in said.slice(-9), "%s: 같은 말을 곧 또 함 %s" % [id, a.id])
			said.append(a.id)
			tk.give(tk.wise())
	_ok(World.from_dict(bytes_to_var(var_to_bytes(w.to_dict()))).flags.get("talked", []).size() > 6, "%s: 한 말이 저장되지 않음" % id)


## 문 앞의 손님: 나설 사람 · 한 달에 한 번 · 이기면 공, 지면 석 달 뒤 · 세 번 지면 다른 임금에게 간다
func _door(id: String) -> void:
	for k in ["duel", "debate"]:
		var w := _new(id)
		var c: String = _guests(w, k)[0]
		_knock(w, c)
		var list := Contest.seconds(w, c, k)
		var lord := w.lord(w.player)
		_ok(not lord in list and list.size() > 3, "%s: 나설 사람이 이상함 %s" % [id, str(list)])
		_ok(Contest.kind(w, c, "army") == "" and Contest.kind(w, c, "with") == "", "%s: 싸움 끝에 온 사람과도 겨룸" % id)
		var p := Contest.plan(w, c)
		_ok(p.by == list[0] and p.kind == k, "%s: 맡기면 나서는 사람이 첫째가 아님" % id)
		if k == "debate":
			_ok(Contest.read(w, c) == "", "%s: 책사가 없는데 마음을 읽음" % id)
			Court.appoint(w, "advisor", "xiaohe")
			_ok(Contest.plan(w, c).way == Contest.hear(w, c)[0], "%s: 책사가 읽은 말로 나서지 않음" % id)
			_ok(Contest.weigh(w, list[0], c, k) != "" and Contest.weigh(w, list[-1], c, k) == "말재주가 한 수 아래다", "%s: 견준 말이 이상함" % id)
		# 진다 → 돌아갔다가 석 달 뒤, 조금 누그러져서
		var before := Contest.odds(w, p.by, c, k)
		var r := Guests.welcome(w, c, -1, {"kind": k, "by": p.by, "way": "", "win": false})
		_ok(not r.joined and int(w.chars[c].back) == w.now() + Guests.AGAIN and int(w.chars[c].tries) == 1, "%s: 진 뒤가 이상함" % id)
		_ok(not p.by in Contest.seconds(w, c, k), "%s: 이번 달에 겨룬 사람이 또 나섬" % id)
		_ok(Contest.odds(w, p.by, c, k) > before, "%s: 다시 왔는데 누그러지지 않음" % id)
		# 저장해도 남는다
		var w2 := World.from_dict(bytes_to_var(var_to_bytes(w.to_dict())))
		_ok(int(w2.chars[c].get("tries", 0)) == 1 and int(w2.chars[p.by].get("bout", 0)) == w.now(), "%s: 저장하면 겨룬 자취가 사라짐" % id)
		# 두 번째 · 세 번째도 진다 → 더 기다리지 않고 다른 임금에게 간다
		_knock(w, c)
		Guests.welcome(w, c, -1, {"kind": k, "by": list[1], "way": "", "win": false})
		_ok(Contest.kind(w, c) == k and Contest.after(w, c).contains("석 달"), "%s: 두 번 진 사람이 다시 오지 않음" % id)
		_knock(w, c)
		Guests.welcome(w, c, -1, {"kind": k, "by": list[2], "way": "", "win": false})
		var ch: Dictionary = w.chars[c]
		_ok(ch.status == "active" and ch.faction != w.player and w.alive(ch.faction) and w.owner(ch.at) == ch.faction and not ch.has("back"), "%s: 세 번 진 사람이 다른 나라로 가지 않음 %s" % [id, str([ch.status, ch.faction, ch.at])])
		_ok(Contest.after(w, c).contains("에게 갔다") and w.chronicle.any(func(e): return String(e.text).contains("더 기다리지 않고")), "%s: 다른 임금에게 간 말이 없음" % id)
		# 이긴다 → 공이 쌓이고 우리 사람이 된다
		w = _new(id)
		_knock(w, c)
		var merit := int(w.chars[list[0]].merit)
		r = Guests.welcome(w, c, -1, {"kind": k, "by": list[0], "way": "", "win": true})
		_ok(r.joined and w.chars[c].faction == w.player and int(w.chars[list[0]].merit) == merit + Contest.MERIT, "%s: 이긴 뒤가 이상함" % id)
		# 곁에 임금뿐이면 임금이 나선다
		w = _new(id)
		_knock(w, c)
		for x in w.chars_of(w.player):
			if x != lord:
				w.chars[x]["bout"] = w.now()
		_ok(Contest.seconds(w, c, k) == [lord], "%s: 아무도 없을 때 임금이 나서지 않음" % id)


## 재야의 사람: 우리가 찾아간다. 할 일 하나를 쓰고, 지면 다음 달에 다시
func _free(id: String) -> void:
	for k in ["duel", "debate"]:
		for win in [true, false]:
			var w := _new(id)
			var c: String = _guests(w, k)[0]
			w.chars[c].merge({"status": "free", "at": w.provs_of(w.player)[0]}, true)
			_ok(c in Orders.recruitable(w) and Orders.contest(w, "xiaohe", c) == k, "%s: 재야의 사람을 만날 수 없음" % id)
			var by: String = Contest.seconds(w, c, k, true)[0]
			var left: int = w.orders_left
			var r := Orders.recruit(w, by, c, {"kind": k, "by": by, "way": "", "win": win})
			_ok(r.ok and w.orders_left == left - 1 and (w.chars[c].faction == w.player) == win, "%s: 찾아간 끝이 이상함(%s)" % [id, str(win)])
			_ok(w.chronicle.any(func(e): return String(e.text).contains("겨루었다")), "%s: 연대기에 겨룬 일이 없음" % id)
			_ok(not by in Contest.seconds(w, c, k, true), "%s: 이번 달에 움직인 사람이 또 감" % id)
	# 벗이 가면 겨루지 않고, 포로는 말로 달랜다
	var w := _new(id)
	for c in Orders.BONDS:
		if w.chars.has(c):
			_ok(Orders.contest(w, Orders.BONDS[c], c) == "", "%s: 벗과도 겨룸 %s" % [id, c])
	var foe: String = w.chars.keys().filter(func(c): return w.chars[c].faction != "" and w.chars[c].faction != w.player and int(w.chars[c]["str"]) >= Contest.WAR)[0]
	w.chars[foe].merge({"status": "captive", "captor": w.player}, true)
	_ok(Orders.contest(w, "xiaohe", foe) == "", "%s: 포로와도 겨룸" % id)


## 다른 임금의 판: 문 앞의 무장과 문관에게 내보낼 사람이 있다
func _lords() -> void:
	for id in World.SCENARIOS:
		for x in Lords.list(id):
			var w := _new(id, 3, x)
			for k in ["duel", "debate"]:
				var c: String = _guests(w, k)[0]
				_knock(w, c)
				var p := Contest.plan(w, c)
				_ok(not p.is_empty() and w.chars[p.by].faction == w.player and p.p > 0.0 and p.p < 1.0, "%s %s: 나설 사람이 없음" % [id, x])
				_ok(not Guests.welcome(w, c, -1, Contest.auto(w, c)).is_empty(), "%s %s: 손님을 맞지 못함" % [id, x])
