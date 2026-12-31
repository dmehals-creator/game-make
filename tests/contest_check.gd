extends SceneTree
## 겨루어 얻는 사람(contest.gd): 이길 몫이 셈대로 나오는지 · 다섯 합 안에 끝나는지 · 사람마다 말과 듣는 방향이 있는지 ·
## 나설 사람과 한 달에 한 번 · 지고 다시 오기 · 재야에게 찾아가기 · 저장.
##   godot --headless --path . --script tests/contest_check.gd      문제가 없으면 종료 코드 0

const ROUND := 4000

var bad := 0
var seen := 0


func _init() -> void:
	_lines()
	for id in World.SCENARIOS:
		_match(id)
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
	# 도중에 방향을 바꾸면 그만큼 달라진다: 싫어하는 말로 열었다가 잘 듣는 말로
	var c: String = _guests(w, "debate")[0]
	var h := Contest.hear(w, c)
	var by := ""
	for x in Contest.seconds(w, c, "debate"):          # 싫어하는 말로는 반반에 가장 가까운 사람
		if by == "" or absf(Contest.odds(w, x, c, "debate", h[1]) - 0.4) < absf(Contest.odds(w, by, c, "debate", h[1]) - 0.4):
			by = x
	var rate := [0, 0]
	for i in ROUND:
		for turn in 2:
			var m := Contest.Match.new(w, c, by, "debate", h[1], i)
			while m.over == 0:
				m.strike()
				if turn == 1:
					m.way = h[0]
			rate[turn] += 1 if m.over > 0 else 0
	_ok(rate[1] > rate[0] + ROUND / 10, "%s: 방향을 바꾸어도 나아지지 않음 %s 對 %s %s" % [id, by, c, str(rate)])


## 문 앞의 손님: 나설 사람 · 한 달에 한 번 · 이기면 공, 지면 석 달 뒤 · 두 번 지면 그냥 든다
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
		# 진다 → 돌아갔다가 석 달 뒤, 조금 누그러져서
		var before := Contest.odds(w, p.by, c, k)
		var r := Guests.welcome(w, c, -1, {"kind": k, "by": p.by, "way": "", "win": false})
		_ok(not r.joined and int(w.chars[c].back) == w.now() + Guests.AGAIN and int(w.chars[c].tries) == 1, "%s: 진 뒤가 이상함" % id)
		_ok(not p.by in Contest.seconds(w, c, k), "%s: 이번 달에 겨룬 사람이 또 나섬" % id)
		_ok(Contest.odds(w, p.by, c, k) > before, "%s: 다시 왔는데 누그러지지 않음" % id)
		# 저장해도 남는다
		var w2 := World.from_dict(bytes_to_var(var_to_bytes(w.to_dict())))
		_ok(int(w2.chars[c].get("tries", 0)) == 1 and int(w2.chars[p.by].get("bout", 0)) == w.now(), "%s: 저장하면 겨룬 자취가 사라짐" % id)
		# 두 번째도 진다 → 세 번째는 그냥 든다
		_knock(w, c)
		Guests.welcome(w, c, -1, {"kind": k, "by": list[1], "way": "", "win": false})
		_ok(Contest.kind(w, c) == "", "%s: 두 번 겨루고도 또 겨룸" % id)
		_knock(w, c)
		_ok(Guests.welcome(w, c, -1, Contest.auto(w, c)).joined, "%s: 세 번 찾아온 사람이 들지 않음" % id)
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
