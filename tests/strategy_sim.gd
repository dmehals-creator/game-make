## 천하 지도 자동 시험: 화면 없이 시나리오를 처음부터 끝까지 돌리고, 판마다 결과와 규칙 위반을 센다.
##   godot --headless --path . --script tests/strategy_sim.gd -- --bot history --seeds 1-20 [--verbose] [--save-test]
##   ... -- --bot smart --saves res://tests/saves/     지난 시험판에서 저장한 판을 불러와 이어 한다(운영자의 '이어 하기'가 끊기지 않는지)
## 봇: history(역사대로 고르고 역사처럼 싸움) · smart(사건은 아무거나, 싸움은 영리하게) · random(아무 명령이나 — 규칙이 깨지는지)
## 끝나면 종료 코드 0(위반 없음) 또는 1.
extends SceneTree

var bot := "history"
var seeds: Array = [1]
var verbose := false
var save_test := false
var saves := ""
var scenario := "hanzhong"
var keep := -1                     # --keep N: N달째의 판을 user://saves/keep_<씨앗>.sav로 남긴다(tests/saves/에 넣을 본보기)
var econ := false
var errors := 0
var ahead_n := 0
var ahead_months := 0
var meet_log: Dictionary = {}
var meet_empty := 0
var spy_log: Dictionary = {}
var scheme_log: Dictionary = {}


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		match a[i]:
			"--bot":
				bot = a[i + 1]
			"--seeds":
				seeds = _parse_seeds(a[i + 1])
			"--verbose":
				verbose = true
			"--save-test":
				save_test = true
			"--econ":
				econ = true
			"--saves":
				saves = a[i + 1]
			"--scenario":
				scenario = a[i + 1]
			"--keep":
				keep = int(a[i + 1])
	# 규칙 파일 하나라도 읽히지 않으면 그 규칙 없이 판이 흘러가 '위반 0'으로 끝나 버린다(12/24에 실제로 있었던 일)
	for f in ["world", "rules", "battle_calc", "orders", "plots", "encounters", "events", "ai", "turn"]:
		var code: GDScript = load("res://src/strategy/%s.gd" % f)
		if code == null or not code.can_instantiate():
			print("%s.gd를 읽지 못함 — 규칙 파일에서는 Game(자동 적재)을 부르지 말고 값을 넘겨받을 것" % f)
			quit(1)
			return
	var rows := []
	if saves != "":
		var files := Array(DirAccess.get_files_at(saves)).filter(func(x): return x.ends_with(".sav"))
		if files.is_empty():
			_err(0, "저장이 없음: " + saves)
		for i in files.size():
			var w := World.load_file(saves.path_join(files[i]))
			if w == null:
				_err(i + 1, "불러오지 못함: " + files[i])
				continue
			_invariants(w, i + 1)
			rows.append(_play(i + 1, w))
		seeds = []
	for s in seeds:
		rows.append(_play(int(s)))
	_summary(rows)
	quit(1 if errors > 0 else 0)


func _parse_seeds(t: String) -> Array:
	var out := []
	for part in t.split(","):
		if "-" in part:
			var ab := part.split("-")
			for k in range(int(ab[0]), int(ab[1]) + 1):
				out.append(k)
		else:
			out.append(int(part))
	return out


func _play(seed_value: int, w: World = null) -> Dictionary:
	var brain_rng := RandomNumberGenerator.new()
	brain_rng.seed = seed_value * 7919 + 13
	if w == null:
		w = World.new_game(scenario, seed_value)
		Turn.start(w)
	var months := 0
	var max_chu := w.chu
	var invaded := false
	while w.ended == "" and months < 60:
		_resolve(w, brain_rng)
		if w.ended != "":
			break
		match bot:
			"history":
				_think(w, brain_rng, true)
			"smart":
				_think(w, brain_rng, false)
			"random":
				_random(w, brain_rng)
		_resolve(w, brain_rng)
		_invariants(w, seed_value)
		if w.ended != "":
			break
		if months == keep:
			w.save("keep_%d" % seed_value)
		if save_test and months == 6:
			w = _roundtrip(w, seed_value)
		var ahead := Turn.ahead(w)
		var works := {}
		for a in ahead:
			if a[0] == "build":
				works[a[2]] = [w.provs[a[2]].project.kind, Rules.count(w.provs[a[2]], w.provs[a[2]].project.kind), int(w.provs[a[2]].slots)]
		Turn.next_month(w)
		_check_ahead(w, seed_value, ahead, works)
		_invariants(w, seed_value)
		if econ:
			var fb := 0
			var nb := 0
			for pid in w.provs_of(w.player):
				fb += w.provs[pid].builds.size()
				nb += int(w.provs[pid].slots)
			print("  %s 땅 %d 돈 %d(+%d) 곡식 %s(+%s −%s) 병사 %s(+%s/달) 시설 %d/%d 장수 %d" % [w.date_text(), w.provs_of(w.player).size(), w.gold(),
				Rules.income_of(w, w.player), Rules.fmt(w.grain()), Rules.fmt(Rules.grain_income_of(w, w.player)), Rules.fmt(Rules.grain_use(w, w.player)),
				Rules.fmt(w.troops_of(w.player)), Rules.fmt(Rules.troop_income_of(w, w.player)), fb, nb, w.chars_of(w.player).size()])
		max_chu = maxi(max_chu, w.chu)
		invaded = invaded or not w.chu_army.is_empty()
		months += 1
	if verbose:
		for e in w.chronicle:
			print("  ", World.key_text(int(e.t)), " ", e.text)
	var mine := w.provs_of(w.player)
	var row := {"seed": seed_value, "ended": w.ended if w.ended != "" else "none", "date": w.date_text(), "months": months,
		"provs": mine.size(), "troops": w.troops_of(w.player), "gold": w.gold(), "chu": w.chu, "max_chu": max_chu,
		"invaded": invaded, "betrayals": int(w.stats.betrayals), "won": int(w.stats.won), "lost": int(w.stats.lost),
		"recruited": int(w.stats.recruited), "lost_provs": int(w.stats.lost_provs), "flags": w.flags.keys().filter(func(k): return not String(k).begins_with("_"))}
	print("[%s %2d] %-8s %s (%d달) 땅 %d 병사 %s 돈 %d 경계 %d(최고 %d)%s 배신 %d 이김 %d 짐 %d 잃은 땅 %d 등용 %d" % [bot, seed_value, row.ended, row.date, months,
		row.provs, Rules.fmt(row.troops), row.gold, row.chu, max_chu, " 항우침공" if invaded else "", row.betrayals, row.won, row.lost, row.lost_provs, row.recruited])
	return row


func _roundtrip(w: World, seed_value: int) -> World:
	var slot := "sim_%d" % seed_value
	if not w.save(slot):
		_err(seed_value, "저장 실패")
		return w
	var w2 := World.load_slot(slot)
	if w2 == null:
		_err(seed_value, "불러오기 실패")
		return w
	if var_to_str(w2.to_dict()) != var_to_str(w.to_dict()):
		_err(seed_value, "저장 전후가 다름")
	DirAccess.remove_absolute(World.SAVE_DIR + slot + ".sav")
	return w2


# ---------- 사건·포로 ----------
func _resolve(w: World, rng: RandomNumberGenerator) -> void:
	var guard := 0
	while not w.queue.is_empty() and guard < 40:
		guard += 1
		var q: Dictionary = w.queue[0]
		if q.choose:
			var e := Events.find(w, q.id)
			var cs: Array = e.choices
			var idx := rng.randi_range(0, cs.size() - 1)
			if bot == "history":
				for i in cs.size():
					if cs[i].get("history", false):
						idx = i
			if q.id == "spy_caught":
				var t: String = Events.fill(w, e.text) + Events.fill(w, cs[idx].hint)
				if t.contains("{") or w.spy.is_empty():
					_err(0, "첩자 사건 글에 빈칸이 남음")
				var sk := "%s/%s" % [w.spy.get("from", ""), ["우리 사람", "거짓 소식", "목"][idx]]
				spy_log[sk] = int(spy_log.get(sk, 0)) + 1
			Events.choose(w, q.id, idx)
		else:
			Events.ack(w, q.id)
	for cid in w.chars.keys():
		var c: Dictionary = w.chars[cid]
		if c.status == "captive" and c.captor == w.player:
			var is_lord: bool = w.factions.has(c.orig) and w.factions[c.orig].lord == cid
			if is_lord:
				if bot == "random" and rng.randf() < 0.5:
					Orders.execute(w, cid)
				else:
					Orders.release(w, cid)
			elif w.orders_left > 0 and int(c["str"]) + int(c["int"]) > 110:
				var r := _free_char(w, "")
				if r != "":
					Orders.recruit(w, r, cid)
			if w.chars[cid].status == "captive" and rng.randf() < 0.3:
				Orders.release(w, cid)


# ---------- 생각하는 봇 ----------
func _think(w: World, rng: RandomNumberGenerator, history: bool) -> void:
	_meets(w, rng)
	_governors(w)
	_builds(w)
	# 충성이 낮은 장수에게 상(할 일을 쓰지 않는다), 곡식이 모자라면 사고 남으면 판다
	var low := w.chars_of(w.player).filter(func(x): return int(w.chars[x].loyalty) < 55)
	if not low.is_empty() and w.gold() > 400:
		Orders.reward(w, low.slice(0, (w.gold() - 300) / Rules.REWARD_GOLD))
	var need := Rules.grain_use(w, w.player) * 3
	if w.grain() < need and w.gold() > 500:
		Orders.trade_grain(w, mini(Rules.trade_left(w) / 1000, 4) * 1000)
	var guard := 0
	while w.orders_left > 0 and guard < 12 and w.ended == "":
		guard += 1
		if not _one_order(w, rng, history):
			break


func _one_order(w: World, rng: RandomNumberGenerator, history: bool) -> bool:
	# 1) 명수잔도: 계책이 서면 바로
	if Orders.can_scheme(w, "plank", _best(w, "int"), "") == "":
		Orders.scheme(w, "plank", _best(w, "int"), "")
		return true
	# 2) 진창 기습(속임수가 먹혔을 때) 또는 이길 만한 싸움
	var atk := _best_attack(w, 0.72 if history else 0.65, history)
	if not atk.is_empty():
		Orders.attack(w, atk.from, atk.to, atk.leader, atk.lieuts, atk.troops)
		return true
	# 3) 강가의 적 성에 수공
	for pid in w.provs:
		if w.provs[pid].riverside and not w.is_mine(pid):
			var who := _best(w, "int")
			if Orders.can_scheme(w, "flood", who, pid) == "" and int(w.provs[pid].troops) > 6000:
				Orders.scheme(w, "flood", who, pid)
				return true
	# 4) 찾은 인재 등용
	for t in Orders.recruitable(w):
		if w.chars[t].status == "free":
			var who := _best_free(w, "cha")
			if who != "":
				Orders.recruit(w, who, t)
				return true
	# 5) 숨은 인재가 있을 만한 곳 뒤지기(강주·함양)
	for pid in ["jiangzhou", "xianyang", "chengdu"]:
		if w.is_mine(pid) and _has_hidden(w, pid):
			var who := _searcher(w)
			if who != "":
				Orders.search(w, who, pid)
				return true
	# 6) 앞쪽 땅에서 징병(곡식과 민심이 넉넉할 때)
	for pid in w.provs_of(w.player):
		if _is_front(w, pid) and float(w.provs[pid].support) > 45.0 and w.gold() > 400 and w.grain() > w.troops_of(w.player) * 2 \
				and Orders.can_draft(w, pid) == "":
			Orders.draft(w, pid)
			return true
	# 7) 떠도는 인재 찾기(숨은 사람이 없는 땅에서)
	if not Orders.wanderers(w).is_empty() and not w.flags.has("_bot_wander_%d" % w.now()):
		w.flags["_bot_wander_%d" % w.now()] = true
		var who := _searcher(w)
		if who != "" and w.chars[who].at in w.provs_of(w.player) and not _has_hidden(w, w.chars[who].at):
			Orders.search(w, who, w.chars[who].at)
			return true
	# 8) 앞으로 병사 모으기
	if _push_front(w):
		return true
	# 8) 칠 땅에 미리 고향 노래, 이길 수 없는 땅은 군량을 끊고, 태수를 반간으로 묶는다
	if w.gold() > 500 and not w.flags.has("_bot_new_%d" % w.now()):
		w.flags["_bot_new_%d" % w.now()] = true
		for pid in w.provs:
			if w.is_mine(pid) or w.provs[pid].offmap or not w.at_war(w.player, w.owner(pid)) or not Orders._near_me(w, pid):
				continue
			for kind in ["song", "supply"]:
				var stat: String = {"song": "cha", "supply": "str"}[kind]
				var who := _best_free(w, stat)
				if who != "" and Orders.can_scheme(w, kind, who, pid) == "" and Orders.scheme_chance(w, kind, who, pid) >= 0.5:
					_log_scheme(kind, Orders.scheme(w, kind, who, pid))
					return true
			var g: String = w.provs[pid].governor
			var who2 := _best_free(w, "int")
			if g != "" and who2 != "" and Orders.can_scheme(w, "counter", who2, g) == "" and Orders.scheme_chance(w, "counter", who2, g) >= 0.45:
				_log_scheme("counter", Orders.scheme(w, "counter", who2, g))
				return true
	if w.gold() > 600 and w.chu >= 55:
		var who := _best_free(w, "int")
		if who != "" and Orders.can_scheme(w, "north", who, "") == "":
			_log_scheme("north", Orders.scheme(w, "north", who, ""))
			return true
	# 9) 이웃 적 장수 이간·회유, 적 땅에 유언비어
	if w.gold() > 600:
		var tgt := _discord_target(w)
		var who := _best_free(w, "int")
		if tgt != "" and who != "":
			if int(w.chars[tgt].loyalty) < 50 and Orders.can_scheme(w, "lure", who, tgt) == "" and Orders.scheme_chance(w, "lure", who, tgt) >= 0.35:
				Orders.scheme(w, "lure", who, tgt)
				return true
			if Orders.can_scheme(w, "discord", who, tgt) == "" and Orders.scheme_chance(w, "discord", who, tgt) >= 0.5:
				Orders.scheme(w, "discord", who, tgt)
				return true
	if w.gold() > 800 and not w.flags.has("_bot_rumor_%d" % w.now()):
		w.flags["_bot_rumor_%d" % w.now()] = true
		for pid in w.provs:
			var who := _best_free(w, "int")
			if who != "" and Orders.can_scheme(w, "rumor", who, pid) == "" and Rules.is_sanqin(pid):
				Orders.scheme(w, "rumor", who, pid)
				return true
	return false


## 기연: 고르기마다 가장 알맞은 사람을 보고, 가장 잘될 것을 고른다(아무 봇은 아무거나)
func _meets(w: World, rng: RandomNumberGenerator) -> void:
	for m in w.meets.duplicate():
		var d := Encounters.meet(m.id)
		var gs := Encounters.goers(w, m.id)
		if d.is_empty() or gs.is_empty():
			continue
		var idx := 0
		var who: String = gs[rng.randi_range(0, gs.size() - 1)]
		if bot == "random":
			idx = rng.randi_range(0, d.choices.size() - 1)
		else:
			var bv := -1.0
			for i in d.choices.size():
				var ch: Dictionary = d.choices[i]
				if Encounters.can_choose(w, ch) != "" or not ch.has("stat"):
					continue
				var b := Encounters.best_for(w, m.id, ch)
				var v := Encounters.chance(w, b, ch)
				if v > bv:
					bv = v
					idx = i
					who = b
		var r := Encounters.go(w, m.id, who, idx)
		if r.get("ok", false):
			var key := "%s/%d/%s" % [m.id, idx, "잘됨" if r.success else "안 됨"]
			meet_log[key] = int(meet_log.get(key, 0)) + 1
			if String(r.text).contains("{"):
				_err(0, "기연 글에 빈칸이 남음: " + r.text)
			if r.gains.is_empty():
				meet_empty += 1


func _governors(w: World) -> void:
	for pid in w.provs_of(w.player):
		var p: Dictionary = w.provs[pid]
		var g: String = p.governor
		if g == "" or not w.active(g) or w.chars[g].at != pid:
			var best := BattleCalc.best_governor(w, pid, w.player)
			if best != "":
				Orders.set_governor(w, pid, best)


## 시설: 앞쪽 땅은 병영·대장간, 객사 하나, 나머지는 곡식이 모자라지 않게 논밭과 시장
func _builds(w: World) -> void:
	for pid in w.provs_of(w.player):
		var p: Dictionary = w.provs[pid]
		if not p.project.is_empty():
			continue
		if Rules.free_slots(p) <= 0:
			if w.gold() > Rules.build_cost(w, pid, "expand") + 1200:
				Orders.build(w, pid, "expand")
			continue
		var want := _want_build(w, pid)
		if want == "" or w.gold() - int(Rules.fac(w, want).cost) < 350:
			continue
		Orders.build(w, pid, want)


func _want_build(w: World, pid: String) -> String:
	var p: Dictionary = w.provs[pid]
	if _is_front(w, pid):
		if Rules.count(p, "barracks") == 0:
			return "barracks"
		if Rules.count(p, "forge") == 0:
			return "forge"
	var inn := false
	for q in w.provs_of(w.player):
		inn = inn or Rules.count(w.provs[q], "inn") > 0 or (not w.provs[q].project.is_empty() and w.provs[q].project.kind == "inn")
	if not inn and not _is_front(w, pid):
		return "inn"
	if Rules.grain_income_of(w, w.player) < Rules.grain_use(w, w.player) * 1.2 or Rules.count(p, "farm") <= Rules.count(p, "market"):
		return "farm"
	return "market"


func _log_scheme(kind: String, r: Dictionary) -> void:
	var key := "%s/%s" % [kind, "성공" if r.get("success", false) else "실패"]
	scheme_log[key] = int(scheme_log.get(key, 0)) + 1


func _is_front(w: World, pid: String) -> bool:
	for q in w.neighbors(pid):
		if not w.is_mine(q) and not w.provs[q].offmap:
			return true
	# 끊긴 잔도 너머도 앞쪽으로 친다(남정)
	return pid == "nanzheng" and not w.is_mine("chencang")


func _has_hidden(w: World, pid: String) -> bool:
	for cid in w.chars:
		if w.chars[cid].status == "hidden" and w.chars[cid].at == pid:
			return true
	return false


func _best(w: World, stat: String) -> String:
	var best := ""
	var bv := -1
	for cid in w.chars_of(w.player):
		if w.chars[cid].acted or w.is_lord(cid):
			continue
		if int(w.chars[cid][stat]) > bv:
			bv = int(w.chars[cid][stat])
			best = cid
	return best


## 싸움에 나가지 않을 장수 중 그 능력이 가장 좋은 사람(대장감은 아껴 둔다)
func _best_free(w: World, stat: String) -> String:
	var best := ""
	var bv := -1
	for cid in w.chars_of(w.player):
		var c: Dictionary = w.chars[cid]
		if c.acted or w.is_lord(cid) or c.hero or int(c["str"]) >= 80:
			continue
		if int(c[stat]) > bv:
			bv = int(c[stat])
			best = cid
	return best


func _free_char(w: World, _why: String) -> String:
	return _best_free(w, "cha")


func _searcher(w: World) -> String:
	var best := ""
	var bv := -1
	for cid in w.chars_of(w.player):
		var c: Dictionary = w.chars[cid]
		if c.acted or w.is_lord(cid) or c.hero or int(c["str"]) >= 80 or c.skill == "supply":
			continue
		var v := int(c["int"]) + int(c.cha)
		if v > bv:
			bv = v
			best = cid
	return best


func _garrison(w: World, pid: String) -> int:
	var t := 2000.0
	for q in w.neighbors(pid):
		var o: String = w.provs[q].owner
		if o != w.player and w.at_war(w.player, o):
			t = maxf(t, float(w.provs[q].troops) * 0.6)
	if w.provs[pid].capital:
		t = maxf(t, 3000.0)
	return int(t)


func _best_attack(w: World, need: float, history: bool) -> Dictionary:
	var best := {}
	var bo := need
	for pid in w.provs_of(w.player):
		var p: Dictionary = w.provs[pid]
		var cs: Array = w.chars_at(pid, w.player).filter(func(x): return not w.chars[x].acted and not w.is_lord(x))
		if cs.is_empty():
			continue
		cs.sort_custom(func(a, b): return BattleCalc.lead(w.chars[a]) > BattleCalc.lead(w.chars[b]))
		var leaders: Array = cs.filter(func(x): return w.can_lead(x))
		if leaders.is_empty():
			continue
		var leader: String = leaders[0]
		var rest: Array = cs.filter(func(x): return x != leader)
		rest.sort_custom(func(a, b): return int(w.chars[a]["str"]) > int(w.chars[b]["str"]))
		var lieuts := rest.slice(0, 2)
		for q in w.neighbors(pid):
			if w.is_mine(q) or w.provs[q].offmap:
				continue
			var o: String = w.provs[q].owner
			if history and not w.at_war(w.player, o):
				continue
			# 기다리면 좋아지는 싸움은 미룬다: 진창은 명수잔도가 먹힌 뒤, 물을 막는 중인 성은 둑을 터뜨린 뒤
			if history and q == "chencang" and not w.flags.has("plank_ruse") and w.flags.has("plan_chencang") and w.now() < World.key(-206, 10):
				continue
			var flooding := false
			for s in w.schemes:
				if s.kind == "flood" and s.target == q:
					flooding = true
			if flooding:
				continue
			var send := int(p.troops) - _garrison(w, pid)
			if send < 3000:
				continue
			if w.grain() < int(send * Rules.GRAIN_PER_TROOP):
				continue
			var a := Orders.make_attack(w, pid, q, leader, lieuts, send)
			var od := BattleCalc.odds(w, a)
			if od > bo:
				bo = od
				best = a
	return best


## 싸울 곳이 없는 뒤쪽 땅의 병사와 장수를 앞쪽 이웃으로
func _push_front(w: World) -> bool:
	for pid in w.provs_of(w.player):
		if _is_front(w, pid):
			continue
		var p: Dictionary = w.provs[pid]
		var spare := int(p.troops) - _garrison(w, pid)
		var movers: Array = w.chars_at(pid, w.player).filter(func(x): return not w.chars[x].acted and not w.is_lord(x) and int(w.chars[x]["str"]) >= 70 and w.provs[pid].governor != x)
		if spare < 3000 and movers.is_empty():
			continue
		var best := ""
		var bd := 99
		for q in w.neighbors(pid):
			if not w.is_mine(q):
				continue
			var d := _front_dist(w, q)
			if d < bd:
				bd = d
				best = q
		if best != "" and bd < _front_dist(w, pid):
			var r := Orders.move(w, pid, best, movers.slice(0, 3), maxi(0, spare))
			if r.ok:
				return true
	return false


func _front_dist(w: World, pid: String) -> int:
	var seen := {pid: 0}
	var q := [pid]
	while not q.is_empty():
		var cur: String = q.pop_front()
		if _is_front(w, cur):
			return seen[cur]
		for n in w.neighbors(cur):
			if w.is_mine(n) and not seen.has(n):
				seen[n] = seen[cur] + 1
				q.append(n)
	return 99


func _discord_target(w: World) -> String:
	var best := ""
	var bv := 999
	for cid in w.chars:
		var c: Dictionary = w.chars[cid]
		if c.status != "active" or c.faction == w.player or c.faction == "" or w.is_lord(cid):
			continue
		if not w.at_war(w.player, c.faction) or not w.provs.has(c.at):
			continue
		var near := false
		for q in w.neighbors(c.at):
			if w.is_mine(q):
				near = true
		if near and int(c.loyalty) < bv:
			bv = int(c.loyalty)
			best = cid
	return best


# ---------- 아무렇게나 하는 봇 ----------
func _random(w: World, rng: RandomNumberGenerator) -> void:
	if rng.randf() < 0.6:
		_meets(w, rng)
	var facs: Array = Rules.FAC_ORDER
	for pid in w.provs_of(w.player):
		match rng.randi_range(0, 5):
			0, 1:
				Orders.build(w, pid, facs[rng.randi_range(0, facs.size() - 1)] if rng.randf() < 0.85 else "expand")
			2:
				Orders.demolish(w, pid, rng.randi_range(-1, 5))
			3:
				Orders.cancel_build(w, pid)
			4:
				Orders.draft(w, pid)
		var cs := w.chars_at(pid, w.player)
		if not cs.is_empty() and rng.randf() < 0.3:
			Orders.set_governor(w, pid, cs[rng.randi_range(0, cs.size() - 1)])
	var tries := 0
	while w.orders_left > 0 and tries < 30:
		tries += 1
		var mine := w.provs_of(w.player)
		var pid: String = mine[rng.randi_range(0, mine.size() - 1)]
		var cs := w.chars_at(pid, w.player)
		var cid: String = cs[rng.randi_range(0, cs.size() - 1)] if not cs.is_empty() else ""
		var nb := w.neighbors(pid)
		var q: String = nb[rng.randi_range(0, nb.size() - 1)] if not nb.is_empty() else ""
		var any_c: Array = w.chars.keys()
		var t: String = any_c[rng.randi_range(0, any_c.size() - 1)]
		var any_p: Array = w.provs.keys()
		var tp: String = any_p[rng.randi_range(0, any_p.size() - 1)]
		match rng.randi_range(0, 7):
			0:
				Orders.attack(w, pid, q, cid, [], rng.randi_range(0, int(w.provs[pid].troops)))
			1:
				Orders.move(w, pid, q, [cid] if cid != "" else [], rng.randi_range(0, int(w.provs[pid].troops)))
			2:
				Orders.search(w, cid, tp)
			3:
				Orders.recruit(w, cid, t)
			4:
				Orders.reward(w, [t, cid])
				Orders.trade_grain(w, rng.randi_range(-12, 12) * 1000)
			5:
				var kinds: Array = w.scen.schemes.keys()
				var k: String = kinds[rng.randi_range(0, kinds.size() - 1)]
				var sr := Orders.scheme(w, k, cid, t if k in ["discord", "lure", "counter"] else tp)
				if sr.get("ok", false):
					_log_scheme(k, sr)
			6:
				if rng.randf() < 0.2:
					Orders.execute(w, t)
				else:
					Orders.release(w, t)
			7:
				pass


# ---------- 규칙 위반 ----------
func _err(seed_value: int, msg: String) -> void:
	errors += 1
	if errors <= 30:
		print("  !! [%d] %s" % [seed_value, msg])


## 지도 아래 '다음 달' 줄에 적은 일이 정말 일어났는지(그새 잃은 땅과 끝난 판은 뺀다)
func _check_ahead(w: World, seed_value: int, list: Array, works: Dictionary) -> void:
	if w.ended != "":
		return
	for a in list:
		match a[0]:
			"build":
				var k: Array = works[a[2]]
				var p: Dictionary = w.provs[a[2]]
				if w.is_mine(a[2]) and (int(p.slots) != int(k[2]) + 1 if k[0] == "expand" else Rules.count(p, k[0]) != int(k[1]) + 1):
					_err(seed_value, "'다음 달'과 다름: %s" % a[1])
			"harvest":
				if not w.report.get("harvest", false):
					_err(seed_value, "'다음 달'과 다름: %s" % a[1])
			"back":
				if w.chars[a[2]].status == "away":
					_err(seed_value, "'다음 달'과 다름: %s" % a[1])
			"scheme":
				if String(a[1]).contains("고향 노래"):
					# 노래가 끝나는지(그달에 다시 건 것은 left가 2라 여기 오지 않는다)
					if Plots.sung(w, a[2]):
						_err(seed_value, "'다음 달'과 다름: %s" % a[1])
				elif a[2] != "" and not w.is_mine(a[2]) and not w.flags.has("flooded_" + a[2]):
					_err(seed_value, "'다음 달'과 다름: %s" % a[1])
			"meet":
				for m in w.meets:
					if m.at == a[2] and String(a[1]).contains("「%s」" % Encounters.meet(m.id).title):
						_err(seed_value, "'다음 달'과 다름: %s" % a[1])
	ahead_n += list.size()
	ahead_months += 1
	if verbose and not list.is_empty():
		print("  (다음 달) ", " · ".join(PackedStringArray(list.map(func(a): return a[1]))))


func _invariants(w: World, seed_value: int) -> void:
	for pid in w.provs:
		var p: Dictionary = w.provs[pid]
		if int(p.troops) < 0:
			_err(seed_value, "%s 병사가 음수 %d" % [pid, int(p.troops)])
		if not w.factions.has(p.owner):
			_err(seed_value, "%s 주인이 없는 세력 %s" % [pid, p.owner])
		for k in ["wall", "train", "support"]:
			if float(p[k]) < 0.0 or float(p[k]) > 100.0:
				_err(seed_value, "%s %s 범위 밖 %s" % [pid, k, str(p[k])])
		if p.builds.size() > int(p.slots) or Rules.free_slots(p) < 0 or int(p.slots) > Rules.SLOTS_MAX:
			_err(seed_value, "%s 시설이 칸보다 많음 %s" % [pid, str(p.builds)])
		for b in p.builds:
			if Rules.fac(w, b).is_empty():
				_err(seed_value, "%s 없는 시설 %s" % [pid, b])
		if not p.project.is_empty() and (Rules.fac(w, p.project.kind).is_empty() or int(p.project.left) < 1):
			_err(seed_value, "%s 공사 이상 %s" % [pid, str(p.project)])
		if float(p.pop) <= 0.0:
			_err(seed_value, "%s 인구 0" % pid)
		var g: String = p.governor
		if g != "" and (not w.active(g) or w.chars[g].at != pid or w.chars[g].faction != p.owner) and p.owner == w.player:
			_err(seed_value, "%s 태수 %s가 그 땅에 없음" % [pid, g])
	for fid in w.factions:
		if int(w.factions[fid].gold) < 0 or int(w.factions[fid].grain) < 0:
			_err(seed_value, "%s 돈·곡식 음수" % fid)
	for cid in w.chars:
		var c: Dictionary = w.chars[cid]
		if not (c.status in ["active", "hidden", "free", "away", "captive", "dead", "offmap", "wander"]):
			_err(seed_value, "%s 상태 이상 %s" % [cid, c.status])
		if int(c.loyalty) < 0 or int(c.loyalty) > 100:
			_err(seed_value, "%s 충성 범위 밖" % cid)
		if c.status == "active":
			if not w.factions.has(c.faction):
				_err(seed_value, "%s 세력 없음 %s" % [cid, c.faction])
			elif c.faction != "chu" and (not w.provs.has(c.at) or w.provs[c.at].owner != c.faction):
				_err(seed_value, "%s(%s)가 남의 땅 %s에 있음" % [cid, c.faction, c.at])
		if c.status == "captive" and not w.factions.has(c.captor):
			_err(seed_value, "%s 포로인데 잡은 세력 없음" % cid)
	if w.orders_left < 0:
		_err(seed_value, "할 일 수 음수")
	if w.meets.size() > Encounters.MAX_OPEN:
		_err(seed_value, "열린 기연이 너무 많음")
	for m in w.meets:
		if Encounters.meet(m.id).is_empty() or not w.provs.has(m.at) or w.met.has(m.id):
			_err(seed_value, "기연 이상 %s" % str(m))
	for cid in w.chars:
		for r in Encounters.relics_of(w, cid):
			if Encounters.relic(r).is_empty():
				_err(seed_value, "없는 보물 %s" % r)
		for k in ["str", "int", "pol", "cha"]:
			if int(w.chars[cid][k]) > 100:
				_err(seed_value, "%s 능력이 100을 넘음" % cid)
	for q in w.queue:
		if Events.find(w, q.id).is_empty():
			_err(seed_value, "대기열에 없는 사건 %s" % q.id)


func _summary(rows: Array) -> void:
	var n := rows.size()
	var tally := {}
	var months_win := []
	var inv := 0
	var bet := 0
	for r in rows:
		tally[r.ended] = int(tally.get(r.ended, 0)) + 1
		if r.ended == "victory":
			months_win.append(int(r.months))
		if r.invaded:
			inv += 1
		bet += int(r.betrayals)
	var avg := 0.0
	for m in months_win:
		avg += float(m)
	if not months_win.is_empty():
		avg /= float(months_win.size())
	months_win.sort()
	print("     기연 %s · 빈손 %d" % [str(meet_log), meet_empty])
	print("     첩자 %s" % str(spy_log))
	print("     계략 %s" % str(scheme_log))
	print("     '다음 달' 줄: 달마다 평균 %.1f가지" % (float(ahead_n) / maxf(1.0, ahead_months)))
	print("==== %s 봇 %d판: %s · 이긴 판 평균 %.1f달(가장 빠름 %s, 가장 늦음 %s) · 항우 침공 %d판 · 배신 %d번 · 규칙 위반 %d" % [bot, n, str(tally), avg,
		str(months_win[0]) if not months_win.is_empty() else "-", str(months_win[-1]) if not months_win.is_empty() else "-", inv, bet, errors])
