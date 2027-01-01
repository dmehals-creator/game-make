## 천하 지도 자동 시험: 화면 없이 시나리오를 처음부터 끝까지 돌리고, 판마다 결과와 규칙 위반을 센다.
##   godot --headless --path . --script tests/strategy_sim.gd -- --bot history --seeds 1-20 [--verbose] [--save-test]
##   ... -- --bot smart --scenario xingyang --level 0      난이도(0 쉬움 · 1 보통 · 2 어려움)마다 재기
##   ... -- --bot smart --saves res://tests/saves/     지난 시험판에서 저장한 판을 불러와 이어 한다(운영자의 '이어 하기'가 끊기지 않는지)
##   ... -- --bot smart --big      막으라고 묻는 큰 침입이 온 달(--saves와 함께 쓰면 하던 저장을 이어 할 때)
## 봇: history(역사대로 고르고 역사처럼 싸움) · smart(사건은 아무거나, 싸움은 영리하게) · random(아무 명령이나 — 규칙이 깨지는지)
## 끝나면 종료 코드 0(위반 없음) 또는 1.
extends SceneTree

var bot := "history"
var seeds: Array = [1]
var verbose := false
var need := 0
var save_test := false
var saves := ""
var scenario := "hanzhong"
var keep := -1                     # --keep N: N달째의 판을 user://saves/keep_<씨앗>.sav로 남긴다(tests/saves/에 넣을 본보기)
var econ := false
var watch_all := false             # --watch-all: 우리 땅마다의 군사와 장수 수, 군사가 모이는 곳도 함께
var watch := ""                    # --watch 땅id: 그 땅의 군사와 우리 쪽 승산을 달마다 적는다(왜 얻지 못하는지 볼 때)
var errors := 0
var ahead_n := 0
var ahead_months := 0
var meet_log: Dictionary = {}
var meet_empty := 0
var relics_got := 0                # 얻은 보물
var relics_given := 0              # 건넨 보물
var spy_log: Dictionary = {}
var plots_n := 0
var lured_n := 0
var scheme_log: Dictionary = {}
var lord_log: Dictionary = {}      # 패왕이 한 일: 걸음·싸움·쉼·유격에 돌아섬
var event_log: Dictionary = {}     # 사건마다 몇 판에서 일어났는가(--events)
var show_events := false
var counsel_log: Dictionary = {}   # 책사가 하자고 한 일(--bot counsel)
var march := ""                    # --march never: 팽성에 가지 않는다 · always: 갈 수 있으면 간다
var march_log: Array = []          # [달, 떠난 수, 우리 군사 전, 뒤, 패왕의 군사, 제후, 살아온 몫]
var thin := 1.0                    # 지킬 군사를 얼마나 얇게 남길까(1 = 넉넉히)
var style := ""
var guest_log: Array = []          # 판마다 얻은 사람들
var guest_months: Array = []       # 판마다 손님이 온 달(시작부터 몇 달째)
var hoards: Array = []
var more_n := 0                    # 기한을 늘린 횟수
var act_log: Dictionary = {2: [], 3: [], 4: []}      # 막이 열린 달들(시작부터 몇 달째)
var lord := "han"                  # --lord 세력: 유방이 아닌 임금으로(lords.gd). all이면 그 해의 모두를 차례로
var big_log: Array = []            # 판마다 큰 침입이 온 달들
var most := 84                     # --months N: 많아야 이만큼의 달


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
			"--need":          # 이긴 판이 이보다 적으면 실패(원전대로 두는 봇: 쉰 판에 한 판쯤은 낙양을 비워 두었다가 진다)
				need = int(a[i + 1])
			"--save-test":
				save_test = true
			"--econ":
				econ = true
			"--events":
				show_events = true
			"--saves":
				saves = a[i + 1]
			"--scenario":
				scenario = a[i + 1]
			"--march":
				march = a[i + 1]
			"--style":
				style = a[i + 1]
			"--keep":
				keep = int(a[i + 1])
			"--watch":
				watch = a[i + 1]
			"--watch-all":
				watch_all = true
			"--level":
				World.level = int(a[i + 1])
			"--lord":
				lord = a[i + 1]
			"--months":
				most = int(a[i + 1])
	# 규칙 파일 하나라도 읽히지 않으면 그 규칙 없이 판이 흘러가 '위반 0'으로 끝나 버린다(12/24에 실제로 있었던 일)
	for f in ["world", "rules", "battle_calc", "orders", "plots", "encounters", "events", "ai", "turn", "hegemon", "acts", "special", "talks", "lessons", "court", "advice", "lords", "raids"]:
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
	if lord == "all" or lord.contains(","):
		var table := []
		for f in (Lords.list(scenario).filter(func(x): return x != "han") if lord == "all" else Array(lord.split(","))):
			lord = f
			var rs := []
			for s in seeds:
				rs.append(_play(int(s)))
			var won := rs.filter(func(r): return r.ended == "victory")
			var ms: Array = won.map(func(r): return int(r.months))
			ms.sort()
			var why := {}
			for r in rs:
				why[r.ended] = int(why.get(r.ended, 0)) + 1
			table.append("     %-9s 이김 %d/%d · 이긴 달 %s · %s · 땅 %s · 침입 %s" % [f, won.size(), rs.size(), str(ms), str(why), str(rs.map(func(r): return r.provs)), str(rs.map(func(r): return r.raids))])
			rows.append_array(rs)
		print("     ── 임금마다(%s)" % scenario)
		for t in table:
			print(t)
	else:
		for s in seeds:
			rows.append(_play(int(s)))
	_summary(rows)
	var won := rows.filter(func(r): return r.ended == "victory").size()
	if won < need:
		print("이긴 판이 모자람: %d판(적어도 %d판)" % [won, need])
	quit(1 if errors > 0 or won < need else 0)


## 책사가 하자는 대로만 두는 사람(12/29): 벼슬을 알맞게 채우고, 달마다 귀띔 셋 가운데 맨 위의 것부터 그대로 한다
func _heed(w: World) -> void:
	Court.fill(w)
	for q in w.provs_of(w.player):
		w.provs[q]["auto"] = true
	var no := {}
	for i in 24:
		var did := false
		for x in Advice.plan(w):
			var id := str(x.do)
			if no.has(id) or x.do.is_empty():
				continue
			no[id] = true
			var r := Advice.run(w, x.do)
			counsel_log[x.do.do] = int(counsel_log.get(x.do.do, 0)) + 1
			if not r.get("ok", false):
				_err(int(w.rng.seed), "책사의 말이 되지 않음: %s — %s" % [x.text, r.get("msg", "")])
			if verbose:
				print("    책사: %s (%s) → %s" % [x.text, x.why, r.get("msg", "")])
			did = true
			break
		if not did or w.ended != "" or not w.incoming.is_empty() or not w.queue.is_empty():
			return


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
		w = World.new_game(scenario, seed_value, lord)
		Turn.start(w)
	var months := 0
	var max_chu := w.chu
	var came := []
	var hoard := 0.0          # 쌓인 곡식이 군사가 먹는 몇 달 치인가(가장 클 때)
	var invaded := false
	var raids := []           # 우리 땅이 쳐들어온 달(약탈까지)
	var big := []             # 막으라고 묻는 큰 침입이 온 달(--big이면 판마다 적는다)
	while w.ended == "" and months < most:
		_resolve(w, brain_rng)
		if w.ended != "":
			break
		match bot:
			"history":
				_think(w, brain_rng, true)
			"smart":
				_think(w, brain_rng, false)
			"counsel":
				_heed(w)
			"random":
				_random(w, brain_rng)
		_march(w, seed_value, brain_rng)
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
			if a[0] == "build" and not String(w.provs[a[2]].project.kind).begins_with("work_"):
				works[a[2]] = [w.provs[a[2]].project.kind, Rules.count(w.provs[a[2]], w.provs[a[2]].project.kind), int(w.provs[a[2]].slots)]
		var step := Hegemon.plan(w) if Hegemon.on(w) else {}
		var line0 := w.chronicle.size()
		if watch != "" and not w.is_mine(watch):
			_watch(w)
		if econ and not step.is_empty():
			print("  %s 지침 %d(밑 %d) 본군 %s @%s · %s · 끌림 %s" % [w.date_text(), Hegemon.tired(w), int(Hegemon.floor_of(w)), Rules.fmt(int(w.chu_army.troops)), w.chu_army.at,
				Hegemon.line(w, step), " ".join(PackedStringArray(step.list.slice(0, 3).map(func(x): return "%s %d" % [x.to, int(x.n)])))])
		var was_in := int(w.stats.get("inroads", 0))
		Turn.next_month(w)
		if int(w.stats.get("inroads", 0)) > was_in:
			big.append(months + 1)
		_check_ahead(w, seed_value, ahead, works)
		for i in range(line0, w.chronicle.size()):
			var t: String = w.chronicle[i].text
			if (t.contains("쳤으나 막아 냈다") or t.contains("쳐들어왔다.") or t.contains("들판")) and not months in raids:
				raids.append(months)
		while int(w.stats.get("guests", 0)) > came.size():
			came.append(months)
		if months > 6:
			hoard = maxf(hoard, float(w.grain()) / maxf(1.0, Rules.grain_use(w, w.player)))
		_check_lord(w, seed_value, step)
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
	guest_months.append(came)
	guest_log.append(w.chars_of(w.player))
	hoards.append(hoard)
	if verbose:
		for e in w.chronicle:
			print("  ", World.key_text(int(e.t)), " ", e.text)
	var mine := w.provs_of(w.player)
	plots_n += int(w.stats.get("intrigue", 0))
	lured_n += int(w.stats.get("lured", 0))
	var row := {"seed": seed_value, "ended": w.ended if w.ended != "" else "none", "date": w.date_text(), "months": months,
		"provs": mine.size(), "troops": w.troops_of(w.player), "gold": w.gold(), "chu": w.chu, "max_chu": max_chu,
		"invaded": invaded, "betrayals": int(w.stats.betrayals), "won": int(w.stats.won), "lost": int(w.stats.lost),
		"recruited": int(w.stats.recruited), "raids": raids.size(), "lord": w.player, "lost_provs": int(w.stats.lost_provs), "flags": w.flags.keys().filter(func(k): return not String(k).begins_with("_"))}
	for k in act_log:
		if w.flags.has("act%d" % k):
			act_log[k].append(int(w.flags["act%d" % k]) - w.began)
	for e in w.fired:
		event_log[e] = int(event_log.get(e, 0)) + 1
	if show_events:
		var t0 := w.began
		var tk := []
		for pid in w.provs:
			if w.is_mine(pid) and String(w.scen.provinces[pid].owner) != w.player:
				tk.append("%s %d" % [pid, int(w.provs[pid].taken) - t0])
		print("     얻은 땅(몇 달째): ", ", ".join(PackedStringArray(tk)))
	if Hegemon.on(w):
		row["tired"] = Hegemon.tired(w)
		row["hearts"] = Hegemon.hearts(w).size()
		print("     지침 %d · 제후 %s · 유격 %d번 · 본군 %s · 목표 %s" % [Hegemon.tired(w), str(Hegemon.hearts(w)), w.chu_army.raids.size(), Rules.fmt(int(w.chu_army.troops)),
			"".join(PackedStringArray(Hegemon.goals(w).map(func(x): return "O" if x.ok else "X")))])
	print("[%s %2d] %-8s %s (%d달) 땅 %d 병사 %s 돈 %d 경계 %d(최고 %d)%s 배신 %d 이김 %d 짐 %d 잃은 땅 %d 등용 %d · 침입 %d달(큰 %d · 막아 돌려보냄 %d · 약탈 %d/%d)" % [(bot if w.player == "han" else w.player), seed_value, row.ended, row.date, months,
		row.provs, Rules.fmt(row.troops), row.gold, row.chu, max_chu, " 항우침공" if invaded else "", row.betrayals, row.won, row.lost, row.lost_provs, row.recruited, raids.size(),
		int(w.stats.get("inroads", 0)), int(w.stats.get("warded", 0)), int(w.stats.get("raids_off", 0)), int(w.stats.get("raids", 0))])
	big_log.append({"at": big, "months": months})
	if OS.get_cmdline_user_args().has("--big"):
		print("       큰 침입이 온 달 %s" % str(big))
	if Lords.on(w):
		var cnt := {}
		for pid in w.provs:
			cnt[w.fname(w.owner(pid))] = int(cnt.get(w.fname(w.owner(pid)), 0)) + 1
		print("       걸음 %d(%s) · %s" % [w.act, ", ".join(PackedStringArray([2, 3].filter(func(k): return w.flags.has("act%d" % k)).map(func(k): return "%d달" % (int(w.flags["act%d" % k]) - w.began)))), str(cnt)])
	return row


func _watch(w: World) -> void:
	var p: Dictionary = w.provs[watch]
	var near := PackedStringArray()
	var top := 0.0
	for q in w.neighbors(watch):
		if not w.is_mine(q):
			continue
		var cs: Array = w.chars_at(q, w.player).filter(func(x): return not w.is_lord(x) and w.can_lead(x))
		cs.sort_custom(func(a, b): return BattleCalc.lead(w.chars[a]) > BattleCalc.lead(w.chars[b]))
		var o := 0.0
		if not cs.is_empty():
			o = BattleCalc.odds(w, Orders.make_attack(w, q, watch, cs[0], cs.slice(1, 3), int(w.provs[q].troops)))
		top = maxf(top, o)
		near.append("%s %s(%s) %.2f" % [q, Rules.fmt(int(w.provs[q].troops)), cs[0] if not cs.is_empty() else "-", o])
	if watch_all:
		print("    모이는 곳 %s · " % Rules.rally(w), " ".join(PackedStringArray(w.provs_of(w.player).map(func(x): return "%s%s %s(%d)" % [x, "*" if Rules.is_front(w, x) else "", Rules.fmt(int(w.provs[x].troops)), w.chars_at(x, w.player).size()]))))
	print("  %s %s %s · 훈련 %d · 성벽 %d · %s · 민심 %d | %s | 승산 %.2f" % [w.date_text(), watch, Rules.fmt(int(p.troops)), int(p.train), int(p.wall), p.governor, int(p.support), " · ".join(near), top])


## 2막: 팽성으로 갈 것인가. 역사 봇은 봄이 되면 가고, 꾀 봇은 셋에 하나는 가지 않고 기다린다
func _march(w: World, seed_value: int, rng: RandomNumberGenerator) -> void:
	if w.act != 2 or Acts.march_why(w) != "":
		return
	if march == "never" or (march == "" and bot != "history" and seed_value % 3 == 0):
		return
	if w.chu < 70 and Acts.guests(w).size() < 5 and w.now() < Acts.opened(w) + 4:
		return
	var h := Acts.host(w)
	var before := w.troops_of(w.player)
	var saved := Acts.auto_saved(w) if bot != "smart" else rng.randf_range(0.35, 0.7)
	var r := Acts.march(w, saved)
	march_log.append([w.now(), int(h.n), before, w.troops_of(w.player), int(w.chu_army.troops), h.guests.size(), saved])
	if verbose or econ:
		print("  동벌초: %s 떠남 → %s · 살아온 몫 %.2f · 우리 군사 %s → %s · 패왕 %s" % [Rules.fmt(int(h.n)), str(h.guests), saved, Rules.fmt(before), Rules.fmt(w.troops_of(w.player)), Rules.fmt(int(w.chu_army.troops))])
	if not r.ok:
		_err(seed_value, "동벌초가 안 됨: " + r.msg)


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
			for i in cs.size():
				if bot == "history" and cs[i].get("history", false) or bot != "random" and cs[i].get("go", false):
					idx = i           # go: 기한이 되어도 한 해 더(이야기가 어디까지 이어지는지 보려고)
					if cs[i].get("go", false):
						more_n += 1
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
	_gifts(w)
	_governors(w)
	_builds(w)
	_rally(w)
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


## 적이 노리는 땅에 군사를 채운다(사람이라면 낌새를 보고 한 번은 그렇게 한다)
func _ward(w: World) -> bool:
	for o in w.omens:
		var key := "_bot_ward_%s_%d" % [o.to, w.now()]
		var lack := Raids.enough(w, o) - int(w.provs[o.to].troops)
		if lack <= 0 or w.flags.has(key):
			continue
		w.flags[key] = true
		var h := Advice.helper(w, o.to, true)
		if h[0] != "" and int(h[1]) >= lack:
			Orders.move(w, h[0], o.to, [], lack)
			return true
		if Orders.can_draft(w, o.to) == "" and Rules.draft_amount(w, o.to) >= lack:
			Orders.draft(w, o.to)
			return true
	return false


## 임금의 판: 우리보다 큰 적에게는 먼저 화친을 청한다(목표가 그 나라 땅이고 힘이 비슷하면 그대로 싸운다)
func _envoy(w: World) -> bool:
	if not Lords.on(w):
		return false
	var aim := Lords.goals(w).filter(func(g): return g.pid != "" and not g.ok).map(func(g): return w.owner(g.pid))
	var foes := Lords.courts(w).filter(func(f): return w.at_war(f, w.player) and Lords.touching(w, f))
	for f in foes:
		var big := float(w.troops_of(f)) / maxf(1.0, float(w.troops_of(w.player)))
		# 싸울 상대 하나는 남겨 둔다: 하나뿐인 적과는 우리가 아주 작을 때만, 천하를 기울이는 나라와는 도무지 안 될 때만
		if foes.size() < 2 and (big < 2.0 or w.provs_of(w.player).size() >= 5):
			continue
		if big < (1.6 if f in aim or w.provs_of(f).size() >= 13 else 0.8) or w.gold() < Orders.scheme_cost(w, "envoy", f) + 100:
			continue
		var b := Advice.best_plotter(w, "envoy", f)
		if b[0] != "" and float(b[1]) >= 0.35:
			_log_scheme("envoy", Orders.scheme(w, "envoy", b[0], f))
			return true
	return false


func _one_order(w: World, rng: RandomNumberGenerator, history: bool) -> bool:
	if _ward(w) or _envoy(w):
		return true
	if Hegemon.on(w):
		if _against_lord(w):
			return true
		var r := _xingyang_order(w)
		if r != "":
			if verbose:
				print("    · ", r)
			return true
	# 1) 명수잔도: 계책이 서면 바로
	if Orders.can_scheme(w, "plank", _best(w, "int"), "") == "":
		Orders.scheme(w, "plank", _best(w, "int"), "")
		return true
	# 2) 진창 기습(속임수가 먹혔을 때) 또는 이길 만한 싸움. 틀림없이 이길 자리가 있으면 뒤를 얇게 남기고라도 친다
	var atk := _best_attack(w, 0.72 if history else 0.65, history)
	if atk.is_empty():
		thin = 0.3
		atk = _best_attack(w, 0.9, history)
		thin = 1.0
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
	#    → 12/30부터는 찾아가 뵙기: 하나만 모자란 사람 가운데 이름난 사람부터(한 달에 한 번)
	if not w.flags.has("_bot_visit_%d" % w.now()):
		w.flags["_bot_visit_%d" % w.now()] = true
		var near := _near_guest(w)
		if near != "" and Guests.visit(w, near).get("ok", false):
			return true
	# 6) 앞쪽 땅에서 징병(곡식과 민심이 넉넉할 때)
	for pid in w.provs_of(w.player):
		if _is_front(w, pid) and float(w.provs[pid].support) > 45.0 and w.gold() > 400 and w.grain() > w.troops_of(w.player) * 2 \
				and Orders.can_draft(w, pid) == "":
			Orders.draft(w, pid)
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


## 형양: 버티면서 북쪽을 거둔다(생각하는 사람이 할 법한 순서)
const NORTH := ["anyi", "pingyang", "jingxing", "handan", "lixia", "linzi"]
const CORE := {"xingyang": 26000, "chenggao": 8000, "luoyang": 5000}

## 뒤의 군사를 어디로 모을 것인가: 형양이 든든하면 한신이 있는 곳으로(옆 창의 「군사를 이 땅으로 모은다」)
func _rally(w: World) -> void:
	w.flags.erase("rally")
	if w.act < 3 or not w.is_mine("xingyang") or int(w.provs.xingyang.troops) < 40000 or not w.active("hanxin") or w.chars.hanxin.faction != w.player:
		return
	var at: String = w.chars.hanxin.at
	if w.is_mine(at) and NORTH.any(func(q): return not w.is_mine(q)):
		w.flags["rally"] = at


func _xingyang_order(w: World) -> String:
	# 1) 다음 달 패왕이 치는데 버티기 어려우면: 이웃의 군사를 모으고, 징병하고, 깃발을 늘어놓는다
	var pl := Hegemon.plan(w)
	var hot: String = pl.goal if w.is_mine(pl.goal) else ""
	if hot != "" and Hegemon.hold_odds(w, hot) < 0.75:
		for q in w.neighbors(hot):
			if w.is_mine(q) and int(w.provs[q].troops) - int(CORE.get(q, 2000)) > 3000 and q != w.chars["hanxin"].at:
				var r := Orders.move(w, q, hot, [], int(w.provs[q].troops) - int(CORE.get(q, 2000)))
				if r.ok:
					return "%s에서 %s로 군사를 보냄" % [w.pname(q), w.pname(hot)]
		if w.gold() > 300 and w.grain() > 30000 and Orders.can_draft(w, hot) == "":
			Orders.draft(w, hot)
			return "%s 징병" % w.pname(hot)
		var who := _best_free(w, "int")
		if who != "" and Orders.can_scheme(w, "bluff", who, hot) == "":
			Orders.scheme(w, "bluff", who, hot)
			return "%s 허장성세" % w.pname(hot)
	# 2) 북벌: 한신이 다음 땅으로
	if w.active("hanxin") and w.chars["hanxin"].faction == w.player and not w.chars["hanxin"].acted:
		var next := ""
		for q in NORTH:
			if not w.is_mine(q):
				next = q
				break
		if next != "" and (next != "lixia" or w.now() >= World.key(-204, 9)):
			var at: String = w.chars["hanxin"].at
			var keep := int(CORE.get(at, 2000))
			var send := int(w.provs[at].troops) - keep
			var with: Array = w.chars_at(at, w.player).filter(func(x): return x != "hanxin" and not w.chars[x].acted and not w.is_lord(x) and w.provs[at].governor != x)
			with.sort_custom(func(a, b): return BattleCalc.might(w.chars[a]) > BattleCalc.might(w.chars[b]))
			if next in w.neighbors(at):
				if send >= 3000 and w.grain() > int(send * Rules.GRAIN_PER_TROOP):
					var a := Orders.make_attack(w, at, next, "hanxin", with.slice(0, 2), send)
					if BattleCalc.odds(w, a) >= 0.62:
						var r := Orders.attack(w, at, next, "hanxin", with.slice(0, 2), send)
						return "한신이 %s를 침: %s" % [w.pname(next), r.msg]
				if w.gold() > 250 and Orders.can_draft(w, at) == "":
					Orders.draft(w, at)
					return "%s 징병" % w.pname(at)
				for q in w.neighbors(at):
					if w.is_mine(q) and int(w.provs[q].troops) - int(CORE.get(q, 2000)) > 3000:
						var r := Orders.move(w, q, at, [], int(w.provs[q].troops) - int(CORE.get(q, 2000)))
						if r.ok:
							return "%s의 군사를 한신에게" % w.pname(q)
			else:
				var step := _toward(w, at, next)
				if step != "":
					var r := Orders.move(w, at, step, ["hanxin"] + with.slice(0, 3), maxi(0, send))
					if r.ok:
						return "한신이 %s로" % w.pname(step)
	# 3) 잃은 중원의 성을 되찾는다(패왕이 거기 없을 때)
	for q in ["luoyang", "chenggao", "xingyang"]:
		if w.is_mine(q) or Hegemon.here(w, q):
			continue
		var atk := _attack_to(w, q)
		if not atk.is_empty():
			Orders.attack(w, atk.from, atk.to, atk.leader, atk.lieuts, atk.troops)
			return "%s 되찾으러" % w.pname(q)
	# 4) 패왕이 지치기 전에는 초나라 땅을 건드리지 않는다. 뒤쪽 군사를 형양으로 모은다
	if Hegemon.tired(w) < 55:
		for ab in [["luoyang", "chenggao"], ["chenggao", "xingyang"]]:
			if w.is_mine(ab[0]) and w.is_mine(ab[1]) and int(w.provs[ab[0]].troops) - int(CORE[ab[0]]) > 6000 and w.chars["hanxin"].at != ab[0]:
				var r := Orders.move(w, ab[0], ab[1], [], int(w.provs[ab[0]].troops) - int(CORE[ab[0]]))
				if r.ok:
					return "%s의 군사를 앞으로" % w.pname(ab[0])
		for t in Orders.recruitable(w):
			if w.chars[t].status == "free":
				var who := _best_free(w, "cha")
				if who != "":
					Orders.recruit(w, who, t)
					return "%s 등용" % w.cname(t)
		if w.gold() > 500 and w.grain() > 40000 and w.is_mine("xingyang") and Orders.can_draft(w, "xingyang") == "":
			Orders.draft(w, "xingyang")
			return "형양 징병"
		w.orders_left = 0
		return "기다림"
	return ""


## 그 땅으로 가는 우리 땅 길의 첫걸음
func _toward(w: World, from: String, to: String) -> String:
	var prev := {from: ""}
	var q := [from]
	while not q.is_empty():
		var cur: String = q.pop_front()
		if to in w.neighbors(cur):
			while prev[cur] != "" and prev[cur] != from:
				cur = prev[cur]
			return cur if cur != from else ""
		for n in w.neighbors(cur):
			if w.is_mine(n) and not prev.has(n):
				prev[n] = cur
				q.append(n)
	return ""


func _attack_to(w: World, to: String) -> Dictionary:
	for from in w.neighbors(to):
		if not w.is_mine(from):
			continue
		var cs: Array = w.chars_at(from, w.player).filter(func(x): return not w.chars[x].acted and not w.is_lord(x))
		cs.sort_custom(func(a, b): return BattleCalc.lead(w.chars[a]) > BattleCalc.lead(w.chars[b]))
		var send := int(w.provs[from].troops) - int(CORE.get(from, 2000))
		if cs.is_empty() or send < 3000:
			continue
		var a := Orders.make_attack(w, from, to, cs[0], cs.slice(1, 3), send)
		if BattleCalc.odds(w, a) >= 0.65:
			return a
	return {}


## 형양: 패왕을 다루는 일. 할 일을 쓴 것이 있으면 true
func _against_lord(w: World) -> bool:
	# 제후에게 땅을 약속한다(공짜)
	for cid in Hegemon.cfg(w).get("lords", []):
		if cid == "yingbu" and w.now() < World.key(-203, 7) and Hegemon.tired(w) < 65:
			continue      # 떠나보내기 아까운 앞장이다. 때가 될 때까지 곁에 둔다
		if Hegemon.can_promise(w, cid) == "":
			Hegemon.promise(w, cid)
	# 때가 되면 해하로
	if Hegemon.can_finale(w) == "":
		var left := w.deadline() - w.now() if w.deadline() != 0 else 99
		if Hegemon.finale_odds(w) >= (0.75 if left > 6 else (0.5 if left > 2 else 0.0)):
			_log_lord("해하")
			Hegemon.go_finale(w)
			return true
	# 패왕이 우리 땅을 노리면 뒤를 쳐서 돌려세운다: 팽월(공짜) → 거짓 봉화
	var pl := Hegemon.plan(w)
	if pl.act in ["attack", "move"] and w.is_mine(pl.goal):
		var best := ""
		for pid in Hegemon.cfg(w).get("raid", {}):
			if Hegemon.can_raid(w, pid) == "" and Hegemon.preview_raid(w, pid).turns:
				best = pid
		if best != "":
			_log_lord("유격")
			Hegemon.raid(w, best)
			return false
		if w.gold() > 350:
			var who := _best_free(w, "int")
			for pid in Hegemon.cfg(w).get("raid", {}):
				if who != "" and Orders.can_scheme(w, "beacon", who, pid) == "" and Hegemon.preview_lie(w, pid).turns and Orders.scheme_chance(w, "beacon", who, pid) >= 0.4:
					_log_scheme("beacon", Orders.scheme(w, "beacon", who, pid))
					return true
	# 돌려세우지 못했으면 이웃 땅의 군사를 노리는 땅에 모은다(다음 걸음은 화면에 늘 보인다)
	if not w.old and pl.act == "attack" and w.is_mine(pl.to) and w.orders_left > 0 and int(w.provs[pl.to].troops) < int(w.chu_army.troops) * 0.7:
		var from := ""
		var much := 6000
		for q in w.neighbors(pl.to):
			var spare := int(w.provs[q].troops) - 8000
			if w.is_mine(q) and spare > much:
				much = spare
				from = q
		if from != "" and Orders.move(w, from, pl.to, [], much).get("ok", false):
			_log_lord("모아 막음")
			return true
	return false


func _log_lord(what: String) -> void:
	lord_log[what] = int(lord_log.get(what, 0)) + 1


## '패왕의 다음 걸음'이 그대로 일어났는가(주사위가 없으니 늘 같아야 한다)
func _check_lord(w: World, seed_value: int, step: Dictionary) -> void:
	if step.is_empty() or w.ended != "" or not Hegemon.on(w):
		return
	var h := w.chu_army
	_log_lord("%s" % step.act)
	if String(h.did) != String(step.act):
		_err(seed_value, "패왕의 걸음이 다름: 보여 준 것 %s(%s) · 한 것 %s" % [step.act, step.to, h.did])
	elif step.act == "attack" and (String(h.last.get("to", "")) != String(step.to) or int(h.last.get("t", 0)) != w.now() - 1):
		_err(seed_value, "패왕이 %s 치지 않았다" % step.to)
	elif step.act in ["move", "home"] and String(h.at) != String(step.to):
		_err(seed_value, "패왕이 %s 아니라 %s에 있다" % [step.to, h.at])
	if float(h.tired) < Hegemon.floor_of(w) - 0.01 and step.act != "":
		_err(seed_value, "지침이 밑지침보다 낮다 %.1f < %.1f" % [float(h.tired), Hegemon.floor_of(w)])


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
		if r.get("ok", false) and String(r.relic) != "":
			relics_got += 1
		if r.get("ok", false):
			var key := "%s/%d/%s" % [m.id, idx, "잘됨" if r.success else "안 됨"]
			meet_log[key] = int(meet_log.get(key, 0)) + 1
			if String(r.text).contains("{"):
				_err(0, "기연 글에 빈칸이 남음: " + r.text)
			if r.gains.is_empty():
				meet_empty += 1


## 곳간의 보물: 알맞은 사람에게 건넨다(아무렇게나 두는 봇은 주었다 빼앗았다 한다)
func _gifts(w: World, rng: RandomNumberGenerator = null) -> void:
	var before := int(w.stats.get("gifts", 0))
	if rng != null:
		for rid in w.vault.duplicate():
			var ours := w.chars_of(w.player)
			if rng.randf() < 0.6 and not ours.is_empty():
				Gifts.give(w, ours[rng.randi_range(0, ours.size() - 1)], rid)
		var held := Gifts.held(w)
		if not held.is_empty() and rng.randf() < 0.3:
			var x: Array = held[rng.randi_range(0, held.size() - 1)]
			Gifts.take(w, x[1], x[0])
	else:
		Gifts.auto(w)
	relics_given += int(w.stats.get("gifts", 0)) - before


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
	_styles(w)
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


## --style 고르기: 땅마다의 결을 차례로 고른다(예: --style 倉市 는 첫 땅 곡창, 다음 땅 저자 …)
func _styles(w: World) -> void:
	if style == "":
		return
	var i := 0
	for pid in w.provs_of(w.player):
		if String(w.provs[pid].get("style", "")) == "":
			Rules.set_style(w, pid, style[i % style.length()])
		i += 1
		var st := Rules.style(w, pid)
		if st != "" and w.grain() > 60000 and Orders.can_build(w, pid, "work_" + st) == "":
			Orders.build(w, pid, "work_" + st)


func _want_build(w: World, pid: String) -> String:
	var p: Dictionary = w.provs[pid]
	if Hegemon.on(w) and pid in ["xingyang", "chenggao"] and Rules.count(p, "wall") == 0:
		return "wall"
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


func _near_guest(w: World) -> String:
	var best := ""
	var all := Guests.rumors(w)
	for pid in all:
		for x in all[pid]:
			if int(x.lack) == 1 and Guests.can_visit(w, x.cid) == "" and (best == "" or Guests.star(x.cid) and not Guests.star(best)):
				best = x.cid
	return best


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


func _garrison(w: World, pid: String, going: String = "") -> int:
	var t := 2000.0
	for q in w.neighbors(pid):
		var o: String = w.provs[q].owner
		if q == going:
			continue      # 치러 가는 그 땅에서는 쳐들어올 사람이 없다
		if o != w.player and w.at_war(w.player, o):
			t = maxf(t, float(w.provs[q].troops) * 0.6)
	if w.provs[pid].capital:
		t = maxf(t, 3000.0)
	return int(t * thin)


func _best_attack(w: World, need: float, history: bool) -> Dictionary:
	var best := {}
	var bo := need
	var aim := {}                 # 임금의 판: 지금 걸음의 땅을 먼저
	if Lords.on(w):
		for g in Lords.goals(w):
			if g.pid != "" and not g.ok:
				aim[g.pid] = true
	for pid in w.provs_of(w.player):
		var p: Dictionary = w.provs[pid]
		var cs: Array = w.chars_at(pid, w.player).filter(func(x): return not w.chars[x].acted and (Lords.on(w) or not w.is_lord(x)))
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
			if Orders.can_attack(w, pid, q) != "":
				continue
			var o: String = w.provs[q].owner
			if history and not w.at_war(w.player, o) and not (scenario == "xingyang" and q in ["lixia", "linzi"] and w.now() >= World.key(-204, 10)):
				continue
			if Lords.on(w):
				# 약속은 지키고, 큰 나라 둘과 한꺼번에 싸우지 않는다. 처음 몇 달은 훨씬 큰 나라를 건드리지 않는다
				if Lords.truce(w, o):
					continue
				if not w.at_war(w.player, o) and w.troops_of(o) > w.troops_of(w.player):
					if w.played() < 8 and float(w.troops_of(o)) > float(w.troops_of(w.player)) * 1.5:
						continue
					if w.factions.keys().any(func(f): return f != o and f != w.player and w.alive(f) and w.at_war(f, w.player) and Lords.touching(w, f) and w.troops_of(f) > w.troops_of(w.player) * 0.8):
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
			var send := int(p.troops) - _garrison(w, pid, q)
			if send < 3000:
				continue
			if w.grain() < int(send * Rules.GRAIN_PER_TROOP):
				continue
			var a := Orders.make_attack(w, pid, q, leader, lieuts, send)
			var od := BattleCalc.odds(w, a)
			if od > need and od + (0.3 if aim.has(q) else 0.0) > bo:
				bo = od + (0.3 if aim.has(q) else 0.0)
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
	_gifts(w, rng)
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
			5:
				Orders.relief(w, pid)
		var cs := w.chars_at(pid, w.player)
		if not cs.is_empty() and rng.randf() < 0.3:
			Orders.set_governor(w, pid, cs[rng.randi_range(0, cs.size() - 1)])
	if Hegemon.on(w):
		if rng.randf() < 0.4:
			var rs: Array = w.provs.keys()
			Hegemon.raid(w, rs[rng.randi_range(0, rs.size() - 1)])
		if rng.randf() < 0.2:
			var ls: Array = w.chars.keys()
			Hegemon.promise(w, ls[rng.randi_range(0, ls.size() - 1)])
		if rng.randf() < 0.3:
			Hegemon.go_finale(w)
	# 벼슬: 아무에게나 내리고 아무 자리나 거둔다. 책사가 있으면 그 말도 아무 때나 묻는다
	if rng.randf() < 0.4:
		var all: Array = w.chars.keys()
		Court.appoint(w, Court.ORDER[rng.randi_range(0, 5)], all[rng.randi_range(0, all.size() - 1)])
	if rng.randf() < 0.15:
		Court.dismiss(w, Court.ORDER[rng.randi_range(0, 5)])
	for x in Advice.plan(w):
		if String(x.text) == "" or String(x.why) == "" or (String(x.label) == "") != x.do.is_empty():
			_err(int(w.rng.seed), "책사의 말이 비었음: %s" % str(x))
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
				Guests.visit(w, t)
				if rng.randf() < 0.2:
					Guests.feast(w, pid)
				if rng.randf() < 0.2:
					Rules.set_style(w, pid, (Rules.STYLES + [""])[rng.randi_range(0, 5)])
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
				if not works.has(a[2]):
					continue
				var k: Array = works[a[2]]
				var p: Dictionary = w.provs[a[2]]
				if w.is_mine(a[2]) and int(p.get("taken", -99999)) < w.now() - 1 and (int(p.slots) != int(k[2]) + 1 if k[0] == "expand" else not w.report.done.any(func(x): return x[0] == a[2] and x[1] == k[0])):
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
			"guest":
				# 왔다가 겨루어 지고 돌아간 사람(석 달 뒤에 다시)도, 세 번째로 져서 다른 임금에게 간 사람도 온 것이다
				var gone := int(w.chars[a[3]].get("tries", 0)) >= Contest.LAST
				if not gone and w.chars[a[3]].faction != w.player and int(w.chars[a[3]].get("back", Plots.NEVER)) <= w.now() and not w.guests.here.any(func(x): return x.cid == a[3]):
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
		if not (c.status in ["active", "hidden", "free", "away", "captive", "dead", "offmap", "wander", "guest", "army", "with"]):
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
	for s in w.posts:
		var who: String = w.posts[s]
		if Court.holder(w, s) != who:
			_err(seed_value, "벼슬 %s에 곁에 없는 %s" % [s, who])
		if w.posts.values().count(who) > 1 or w.is_lord(who):
			_err(seed_value, "벼슬이 겹치거나 임금이 앉음 %s" % str(w.posts))
	if w.orders_left < 0:
		_err(seed_value, "할 일 수 음수")
	if w.meets.size() > Encounters.MAX_OPEN:
		_err(seed_value, "열린 기연이 너무 많음")
	for m in w.meets:
		if Encounters.meet(m.id).is_empty() or not w.provs.has(m.at) or w.met.has(m.id):
			_err(seed_value, "기연 이상 %s" % str(m))
	var kept := w.vault.duplicate()
	for cid in w.chars:
		for r in Encounters.relics_of(w, cid):
			kept.append(r)
			if w.chars[cid].status == "dead" and w.chars[cid].faction == w.player:
				_err(seed_value, "떠난 %s 보물을 지님 %s" % [cid, r])
		if Encounters.relics_of(w, cid).size() > Gifts.MOST:
			_err(seed_value, "%s 보물이 너무 많음" % cid)
	for r in kept:
		if Encounters.relic(r).is_empty() or kept.count(r) > 1:
			_err(seed_value, "없는 보물이나 겹친 보물 %s" % r)
	for cid in w.chars:
		for k in ["str", "int", "pol", "cha"]:
			if int(w.chars[cid][k]) > Growth.top(cid, k):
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
	print("     기연 %s · 빈손 %d · 보물 %d(건넴 %d)" % [str(meet_log), meet_empty, relics_got, relics_given])
	print("     첩자 %s · 큰 꾀 %d번 · 빼앗긴 우리 장수 %d명" % [str(spy_log), plots_n, lured_n])
	print("     계략 %s" % str(scheme_log))
	if not lord_log.is_empty():
		print("     패왕 %s" % str(lord_log))
	if show_events:
		var es: Array = []
		for s in ([scenario] if scenario == "xingyang" else ["hanzhong", "xingyang"]):
			es.append("[%s]" % s)
			for e in World.read_scenario(s).events:
				es.append("%s %d" % [e.id, int(event_log.get(e.id, 0))])
		print("     사건 ", " · ".join(PackedStringArray(es)))
	for k in act_log:
		if not act_log[k].is_empty():
			var a: Array = act_log[k]
			a.sort()
			print("     %d막 「%s」 %d판에서 열림 · 시작부터 가운데 %d달째(%d~%d)" % [k, Acts.NAMES[k], a.size(), a[a.size() / 2], a[0], a[-1]])
	if not march_log.is_empty():
		var t := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		for m in march_log:
			for i in 7:
				t[i] += float(m[i]) / march_log.size()
		print("     동벌초 %d판: 평균 %s · 떠난 군사 %d · 우리 군사 %d → %d · 패왕 %d · 제후 %.1f · 살아온 몫 %.2f" % [march_log.size(), World.key_text(roundi(t[0])), t[1], t[2], t[3], t[4], t[5], t[6]])
	var early := 0.0
	var all_big := 0.0
	var gap := 0.0
	for b in big_log:
		var at0 := 0
		var g := 0
		for m in b.at + [b.months]:
			g = maxi(g, int(m) - at0)
			at0 = int(m)
		gap += float(g) / big_log.size()
		early += float(b.at.filter(func(m): return m <= 10).size()) / big_log.size()
		all_big += float(b.at.size()) * 12.0 / maxf(1.0, b.months) / big_log.size()
	print("     큰 침입: 첫 열 달 평균 %.1f번 · 한 해에 %.1f번 · 가장 길게 조용한 동안 평균 %.1f달" % [early, all_big, gap])
	print("     '다음 달' 줄: 달마다 평균 %.1f가지 · 기한을 늘린 횟수 %d" % [float(ahead_n) / maxf(1.0, ahead_months), more_n])
	if scenario != "" and not guest_months.is_empty():
		var first := 0.0
		var rate := 0.0
		var least := 99
		for g in guest_months.size():
			var c4: int = guest_months[g].filter(func(m): return m < 4).size()
			first += c4
			least = mini(least, c4)
			rate += float(guest_months[g].size() - c4) / maxf(1.0, float(rows[g].months) - 4.0)
		var last := guest_log.map(func(x): return x.size())
		var ids := {}
		for x in guest_log:
			for c in x:
				ids[c] = int(ids.get(c, 0)) + 1
		print("     손님: 첫 넉 달 평균 %.1f명(가장 적은 판 %d) · 그 뒤 한 달 %.2f명 · 끝에 우리 사람 평균 %.0f명 · 가장 많이 쌓인 곡식 평균 %.1f달 치(최고 %.1f)" % [first / guest_months.size(), least, rate / guest_months.size(),
			last.reduce(func(a, b): return a + b, 0.0) / last.size(), hoards.reduce(func(a, b): return a + b, 0.0) / hoards.size(), hoards.max()])
		print("     손님표 ", ",".join(PackedStringArray(ids.keys().filter(func(k): return ids[k] * 2 > guest_log.size()))))
	print("==== %s 봇 %d판: %s · 이긴 판 평균 %.1f달(가장 빠름 %s, 가장 늦음 %s) · 항우 침공 %d판 · 배신 %d번 · 규칙 위반 %d" % [bot, n, str(tally), avg,
		str(months_win[0]) if not months_win.is_empty() else "-", str(months_win[-1]) if not months_win.is_empty() else "-", inv, bet, errors])
