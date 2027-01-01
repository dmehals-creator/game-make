extends SceneTree
## 임금마다의 판(lords.gd · data/lords.json)과 잦은 침입(raids.gd)이 적힌 대로인지 하나씩.
##   자리: 스물세 임금이 모두 제 땅 · 제 사람으로 서고, 걸음마다의 땅 · 글 · 저장 자리가 있는지
##   글: 고르는 글의 숫자(금 · 곡식 · 군사 · 충성 · 민심 · 훈련 · 달)가 실제로 하는 일과 같은지, 채우지 않은 빈칸이 없는지
##   물결: 원전대로 흐르는 일들의 땅 · 사람 · 나라가 이야기에 있는지, 가만히 두면 정말 흐르는지
##   화친 · 천하가 기욺 · 제후의 이반 · 낌새(「군사 얼마면 오지 않는다」가 참말인지) · 약탈
##   지키는 사람: 적의 장수가 성마다 나뉘어 서는지 · 잦음: 가만히 두어도 적이 정말 오는지(M4-9)
##   godot --headless --path . --script tests/lords_check.gd [-- --part seat|raid]      문제가 없으면 종료 코드 0

const MONTHS := {"두": 2, "석": 3, "세": 3, "넉": 4, "네": 4, "다섯": 5, "여섯": 6, "일곱": 7, "여덟": 8, "아홉": 9, "열": 10, "열두": 12}

var bad := 0
var seen := 0
var keys := {}                    # 규칙이 아는 효과의 이름(코드에서 읽는다)
var omen_n := 0
var bent_n := 0
var held_n := 0
var came_n := 0
var word_n := 0
var turn_n := 0


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var part := String(args[args.find("--part") + 1]) if "--part" in args else ""
	if part != "raid":
		_seats()
	if part != "seat":
		for era in World.SCENARIOS:
			_omens(era)
			_raids(era)
			_spread(era)
		_often()
		_ok(omen_n >= 12 and held_n >= 8 and came_n >= 8 and turn_n >= 3 and bent_n >= 8, "낌새를 너무 적게 살핌 %d · 막음 %d · 옴 %d · 길을 틂 %d · 굳은 마음 %d" % [omen_n, held_n, came_n, turn_n, bent_n])
	print("[임금] 살핀 것 %d · 낌새 %d(채우니 돌아섬 %d · 두니 옴 %d · 막으니 길을 틂 %d · 책사가 말림 %d) · 문제 %d" % [seen, omen_n, held_n, came_n, turn_n, word_n, bad])
	quit(1 if bad > 0 else 0)


func _seats() -> void:
	for f in ["events", "lords"]:
		var rx := RegEx.create_from_string("ef\\.has\\(\"(\\w+)\"\\)")
		for x in rx.search_all(FileAccess.get_file_as_string("res://src/strategy/%s.gd" % f)):
			keys[x.get_string(1)] = true
	var slots := {}
	for era in World.SCENARIOS:
		for f in Lords.list(era):
			var s := Lords.slot(era, f)
			_ok(not slots.has(s) and Lords.of_slot(s) == [era, f], "%s/%s: 저장 자리 %s" % [era, f, s])
			slots[s] = true
			if f != "han":
				_seat(era, f)
				_tales(era, f)
		_flow(era)
		_peace(era)
		_tilt(era)
	_tide_data()
	_rift()
	_ok(slots.size() == 23, "고를 수 있는 임금이 스물셋이 아니라 %d" % slots.size())


func _ok(cond: bool, what: String) -> void:
	seen += 1
	if not cond:
		bad += 1
		print("[임금] 문제: ", what)


func _new(era: String, f: String, n := 5) -> World:
	var w := World.new_game(era, n, f)
	Turn.start(w)
	return w


## 글에 채우지 않은 빈칸이 남았는가
func _whole(w: World, t: String, what: String) -> void:
	var s := Lords.tongue(w, Events.fill(w, t))
	_ok(s != "" and not s.contains("{") and not s.contains("%s") and not s.contains("%d"), "%s: 빈칸 「%s」" % [what, s.left(60)])


func _sound(w: World, what: String) -> void:
	var ok := true
	for pid in w.provs:
		var p: Dictionary = w.provs[pid]
		if not w.factions.has(p.owner) or int(p.troops) < 0 or is_nan(float(p.train)) or is_nan(float(p.wall)):
			ok = false
	for cid in w.chars:
		var c: Dictionary = w.chars[cid]
		if c.status == "active" and (not w.factions.has(c.faction) or not w.provs.has(c.at)):
			ok = false
	_ok(ok and w.gold() >= 0 and w.grain() >= 0, what + ": 그 뒤의 천하가 어긋남")


# ---------- 자리 ----------
func _seat(era: String, f: String) -> void:
	var w := _new(era, f)
	var tag := "%s/%s" % [era, f]
	var L := Lords.info(era, f)
	_ok(w.player == f and Lords.on(w) and w.is_lord(w.lord(f)) and w.active(w.lord(f)), tag + ": 임금이 서지 않음")
	_ok(not w.provs_of(f).is_empty() and w.is_mine(w.chars[w.lord(f)].at), tag + ": 임금이 제 땅에 있지 않음")
	_ok(w.chars_of(f).size() >= 2, "%s: 곁의 사람이 %d" % [tag, w.chars_of(f).size()])
	for k in ["tag", "line", "good", "bad", "truth"]:
		_whole(w, String(L.get(k, "")), "%s %s" % [tag, k])
	for t in L.get("intro", []):
		_whole(w, t, tag + " 첫 글")
	_ok(L.intro.size() == 2 and L.last.has("victory") and L.last.has("defeat"), tag + ": 첫 글이나 마지막 말이 모자람")
	for cid in L.get("posts", {}).values() + L.get("with", []).map(func(x): return x[0]):
		_ok(w.active(cid) and w.chars[cid].faction == f, "%s: %s 곁에 없음" % [tag, cid])
	# 세 걸음: 두 번은 땅을 얻고, 끝은 천하. 얻으면 다음 걸음으로
	_ok(L.steps.size() == 3 and L.steps[2].goal.has("n"), "%s: 걸음이 %d" % [tag, L.steps.size()])
	for s in L.steps:
		_whole(w, s.words, tag + " 걸음")
		for t in s.get("won", []):
			_whole(w, t, tag + " 이룬 걸음")
		_ok(s.goal.get("owns", []).all(func(p): return w.provs.has(p)) and s.goal.get("fallen", []).all(func(g): return w.factions.has(g)), tag + ": 걸음의 땅이나 나라가 이야기에 없음")
	for n in [1, 2, 3]:
		_ok(Lords.step_words(w, n) != "" and not Lords.goals(w).is_empty(), "%s: %d번째 걸음의 말" % [tag, n])
	for pid in L.steps[0].goal.owns:
		if not w.is_mine(pid):
			BattleCalc.change_owner(w, pid, f)
	Turn.next_month(w)
	_ok(w.act >= 2 or w.ended != "", "%s: 첫 걸음의 땅을 다 얻었는데 다음 걸음이 아님(%d)" % [tag, w.act])
	# 저장하고 불러와도 그 임금
	var v := World.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	_ok(v != null and v.player == f and v.act == w.act and v.omens.size() == w.omens.size() and Lords.title(v) == Lords.title(w), tag + ": 저장 뒤에 다름")


# ---------- 고르는 글과 하는 일 ----------
func _tales(era: String, f: String) -> void:
	var D := Lords.data()
	var told: Array = Lords.info(era, f).get("events", []).map(func(x): return x.id)
	var mine := _new(era, f)
	for x in Lords.info(era, f).get("events", []) + D[era].get("events", []) + D.events:
		var got: Array = mine.scen.events.filter(func(y): return y.id == x.id)
		var e: Dictionary = got[0] if not got.is_empty() else {}
		_ok(not e.is_empty() or not x.id in told, "%s/%s: 제 사건 %s 없음" % [era, f, x.id])
		if e.is_empty():
			continue                    # 다른 임금의 이야기
		var w := _new(era, f)
		var tag := "%s/%s 「%s」" % [era, f, e.id]
		if e.id == "spy_caught":
			w.spy = {"from": Lords.biggest(w), "at": w.provs_of(f)[0], "by": w.lord(f)}
		if e.id == "yield":
			w.flags["yield_to"] = Lords.biggest(w)
			w.flags["yield_name"] = w.fname(Lords.biggest(w))
		if e.id in ["tilting", "tilted"]:
			w.flags["tilt_name"] = w.fname(Lords.biggest(w))
		_whole(w, String(e.title), tag)
		_whole(w, String(e.text), tag)
		for i in e.get("choices", []).size():
			var ch: Dictionary = e.choices[i]
			_whole(w, String(ch.label), tag)
			_whole(w, String(ch.hint), tag)
			for ef in ch.get("effects", []):
				_ok(ef.keys().any(func(k): return keys.has(k)), "%s: 모르는 효과 %s" % [tag, ef.keys()])
				_known(w, ef, tag)
			_same(w, ch, tag)
			var v := World.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
			Events.apply_effects(v, ch.get("effects", []))
			_sound(v, tag + " " + String(ch.label))


## 효과에 적힌 땅 · 사람 · 나라가 이야기에 있는가
func _known(w: World, ef: Dictionary, tag: String) -> void:
	for k in ["prov", "open", "own", "bait"]:
		if ef.has(k):
			_ok(w.provs.has(ef[k]), "%s: 없는 땅 %s" % [tag, ef[k]])
	for k in ["char_join", "char_status", "char_enter", "char_move", "stat"]:
		if ef.has(k):
			_ok(w.chars.has(ef[k]), "%s: 없는 사람 %s" % [tag, ef[k]])
	if ef.has("loyalty") and ef.has("delta"):
		_ok(str(ef.loyalty) == "all" or w.chars.has(ef.loyalty), "%s: 없는 사람 %s" % [tag, ef.loyalty])
	for k in ["war", "peace"]:
		if ef.has(k):
			_ok(ef[k].all(func(g): return w.factions.has(g)), "%s: 없는 나라 %s" % [tag, ef[k]])
	for k in ["truce", "revive", "lord", "thin"]:
		if ef.has(k):
			_ok(w.factions.has(ef[k][0]), "%s: 없는 나라 %s" % [tag, ef[k]])
	if ef.has("strike"):
		_ok(w.provs.has(ef.strike.to) and w.factions.has(ef.strike.get("by", ef.strike.get("faction", ""))) and w.chars.has(ef.strike.leader), "%s: 치는 군사 %s" % [tag, ef.strike])


## 힌트의 숫자 = 효과의 숫자
func _same(w: World, ch: Dictionary, tag: String) -> void:
	var hint := String(ch.hint)
	var got := {}
	for ef in ch.get("effects", []):
		if ef.has("gold"):
			got["금"] = int(got.get("금", 0)) + int(ef.gold)
		elif ef.has("grain"):
			got["곡식"] = int(got.get("곡식", 0)) + int(ef.grain)
		elif ef.has("chu"):
			got["제후의 이반" if w.player == "chu" else "초의 경계"] = int(ef.chu)
		elif ef.has("levy"):
			got["군사"] = int(ef.levy)
		elif ef.has("prov_all"):
			got["모든 땅 " + {"support": "민심", "train": "훈련"}.get(ef.prov_all, "?")] = int(ef.delta)
		elif ef.has("loyalty") and str(ef.loyalty) == "all":
			got["모든 장수 충성"] = int(ef.delta)
		elif ef.has("truce"):
			got["달"] = int(ef.truce[1])
	for k in got:
		var n: int = got[k]
		if k == "달":
			var word: String = MONTHS.find_key(n)
			_ok(hint.contains(word + " 달 동안"), "%s: 「%s」에 %d달이 없음" % [tag, hint, n])
		else:
			var want := "%s %s%s" % [k, "+" if n >= 0 else "−", Rules.fmt(absi(n))]
			_ok(hint.contains(want), "%s: 「%s」에 「%s」 없음" % [tag, hint, want])
	# 거꾸로: 적어 놓고 하지 않는 것
	var rx := RegEx.create_from_string("(?:^|· )(금|곡식|초의 경계|제후의 이반|모든 장수 충성|모든 땅 민심|모든 땅 훈련) ([+−])([0-9,]+)")
	for x in rx.search_all(hint):
		var n := int(x.get_string(3).replace(",", "")) * (1 if x.get_string(2) == "+" else -1)
		_ok(int(got.get(x.get_string(1), 0)) == n, "%s: 적힌 「%s」 하지 않음" % [tag, x.get_string(0)])


# ---------- 원전의 물결 ----------
func _tide_data() -> void:
	var w := _new("hanzhong", "yan")
	var v := _new("xingyang", "yan")
	var ids := {}
	var last := World.key(-206, 1)
	for t in Lords.tides(w):
		var tag := "물결 %s" % t.id
		_ok(not ids.has(t.id), tag + ": 이름이 겹침")
		ids[t.id] = true
		var at := World.key(int(t.when[0]), int(t.when[1]))
		_ok(at >= last, tag + ": 때가 거꾸로 감")
		last = at
		for k in ["by", "join"]:
			_ok(not t.has(k) or w.factions.has(t[k]), "%s: 없는 나라 %s" % [tag, t.get(k, "")])
		_ok(not t.has("to") or (w.provs.has(t.to) and not w.neighbors(t.to).is_empty()), tag + ": 없는 땅")
		for cid in [t.get("leader", "")] + t.get("lieuts", []) + t.get("named", {}).keys() + t.get("who", {}).keys():
			_ok(cid == "" or w.chars.has(cid) or v.chars.has(cid), "%s: 없는 사람 %s" % [tag, cid])
		_whole(w, String(t.get("text", "")), tag)
		var told := Lords._word(w, t)
		_ok(told == String(t.get("text", "")) or t.has("named"), "%s: 글이 바뀜 「%s」" % [tag, told.left(50)])
		if t.has("omen"):
			_whole(w, String(t.omen), tag)
		for ef in t.get("effects", []):
			_ok(ef.keys().any(func(k): return keys.has(k)), "%s: 모르는 효과 %s" % [tag, ef.keys()])


## 멀찍이 앉아 가만히 있으면(연왕) 원전의 큰 줄기가 흐른다
func _flow(era: String) -> void:
	for f in ["yan", "linjiang"]:
		var w := _new(era, f)
		var n := 0
		for _i in 40:
			_clear(w)
			if w.ended != "":
				break
			Turn.next_month(w)
			_sound(w, "%s/%s %s" % [era, f, w.date_text()])
		for t in Lords.tides(w):
			n += 1 if w.flags.has("tide_" + String(t.id)) else 0
		_ok(n >= (12 if era == "hanzhong" else 6), "%s/%s: 흐른 물결이 %d뿐" % [era, f, n])


func _clear(w: World) -> void:
	var g := 0
	while not w.queue.is_empty() and g < 30:
		g += 1
		if w.queue[0].choose:
			Events.choose(w, w.queue[0].id, 0)
		else:
			Events.ack(w, w.queue[0].id)


# ---------- 화친 · 기욺 · 이반 ----------
func _peace(era: String) -> void:
	var w := _new(era, "wei" if era == "hanzhong" else "yan")
	for f in Lords.courts(w):
		var c0 := Lords.envoy_cost(w, f)
		w.declare_war(f, w.player)
		if Lords.envoy_why(w, f) != "":
			continue
		Lords.envoy(w, w.lord(w.player), f)
		_ok(Lords.truce(w, f) and not w.at_war(f, w.player) and not w.at_war(w.player, f), "%s 화친 뒤에도 %s와 싸움" % [era, f])
		_ok(Lords.envoy_cost(w, f) > c0 and Lords.envoy_why(w, f) != "", "%s 화친한 나라에 또 사신" % f)
		var l0: int = 0
		for cid in w.chars_of(w.player):
			l0 += int(w.chars[cid].loyalty)
		Lords.break_truce(w, f)
		var l1 := 0
		for cid in w.chars_of(w.player):
			l1 += int(w.chars[cid].loyalty)
		_ok(not Lords.truce(w, f) and w.flags.has("oathless") and l1 < l0, "%s 약속을 깨도 아무 일이 없음" % f)
		w.flags.erase("oathless")


func _tilt(era: String) -> void:
	var w := _new(era, "yan")
	var big := "chu"
	for pid in w.provs:
		if not w.is_mine(pid) and w.provs_of(big).size() < Lords.TILT:
			BattleCalc.change_owner(w, pid, big)
	Lords._tilt(w)
	_ok(Lords.tilt_left(w) == Lords.TILT_HOLD and not w.flags.has("tilted"), era + ": 기울기를 세지 않음")
	w.flags["tilt_from"] = w.now() - Lords.TILT_HOLD
	Lords._tilt(w)
	_ok(w.flags.has("tilted"), era + ": 여섯 달이 지나도 기울지 않음")
	w.flags.erase("tilted")
	BattleCalc.change_owner(w, w.provs_of(big)[0], w.player)
	Lords._tilt(w)
	_ok(not w.flags.has("tilt_from") and Lords.tilt_left(w) == -1, era + ": 끌어내려도 계속 셈")


func _rift() -> void:
	var w := _new("hanzhong", "chu")
	w.chu = Lords.RIFT[0]
	var n0 := w.factions.keys().filter(func(f): return f != "chu" and w.at_war(f, "chu")).size()
	Lords._rift(w)
	var n1 := w.factions.keys().filter(func(f): return f != "chu" and w.at_war(f, "chu")).size()
	_ok(n1 == n0 + 1, "이반 60: 등진 나라 %d → %d" % [n0, n1])
	w.chu = Lords.RIFT[1]
	Lords._rift(w)
	_ok(w.factions.keys().all(func(f): return f == "chu" or not w.alive(f) or w.provs_of(f).is_empty() or w.at_war(f, "chu")), "이반 85: 아직 초와 싸우지 않는 나라가 있음")


# ---------- 침입 ----------
## 낌새가 뜨면 두 갈래로: 군사를 적힌 만큼 채운 천하에서는 오지 않고, 그대로 둔 천하에서는 온다(그 나라가 그사이 묶이지 않았다면)
func _omens(era: String) -> void:
	for f in ["han", "wei", "chu", "zhao"]:
		for n in [3, 4]:
			var w := _new(era, f, n)
			for _i in 26:
				_clear(w)
				if w.ended != "":
					break
				for o in w.omens:
					if int(o.made) == w.now() - 1 and w.is_mine(o.to):
						_fork(w, o, "%s/%s 씨앗 %d %s %s→%s" % [era, f, n, w.date_text(), o.by, o.to])
				Turn.next_month(w)


func _fork(w: World, o: Dictionary, tag: String) -> void:
	omen_n += 1
	var need := Raids.enough(w, o)
	_ok(need >= 0 and need <= 40000, "%s: 군사 %d이면 오지 않는다니" % [tag, need])
	var line := Raids.line(w, o)
	if o.get("bent", false):
		_bent(w, o, need, line, tag)
		return
	_ok(line.contains("오지 못한다") == (int(w.provs[o.to].troops) >= need), "%s: 「%s」 · 필요한 군사 %d · 지금 %d" % [tag, line, need, int(w.provs[o.to].troops)])
	for fill in [true, true, false]:
		var v := World.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
		if fill:
			v.provs[o.to].troops = maxi(int(v.provs[o.to].troops), need)
			if held_n % 2 == 1:          # 채운 뒤에 적이 세 배로 불어나도, 한 번 알려 준 수는 지킨다
				v.provs[o.from].troops = int(v.provs[o.from].troops) * 3
				_ok(Raids.enough(v, v.omens.filter(func(x): return x.by == o.by and x.to == o.to)[0]) <= need, tag + ": 알려 준 수가 그달에 늘었음")
		elif int(v.provs[o.to].troops) >= need:
			continue
		_words(v, o, tag)
		v.incoming.clear()
		var twin: Dictionary = v.omens.filter(func(x): return x.by == o.by and x.to == o.to)[0]
		twin.made = v.now() - 1
		var a := Raids.ripen(v, o.by)
		if fill:
			_ok(a.is_empty() or a.to != o.to, "%s: %d명을 채웠는데도 옴" % [tag, need])
			_turn(w, o, need, a, tag)
			held_n += 1
		elif need > 0 and int(v.provs[o.to].troops) < need - 500:          # 적힌 수는 500명 위로 맞춘 것
			_ok(not a.is_empty() and a.to == o.to and int(a.troops) > 0, "%s: 모자란데 오지 않음(%d < %d)" % [tag, int(v.provs[o.to].troops), need])
			came_n += 1


## 마음을 굳힌 적(M4-11): 채워도 꼭 온다고 말하고, 정말 온다. 거짓 소식과 화친으로는 묶인다. 채운 만큼은 막을 만해야 한다
func _bent(w: World, o: Dictionary, need: int, line: String, tag: String) -> void:
	_ok(line.contains("꼭 온다"), "%s: 마음을 굳혔는데 「%s」" % [tag, line])
	for how in ["full", "lie"]:
		var v := World.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
		v.provs[o.to].troops = maxi(int(v.provs[o.to].troops), need)
		v.incoming.clear()
		if how == "lie":
			v.flags["_lie_" + o.by] = v.now() + 1
		v.omens.filter(func(x): return x.by == o.by and x.to == o.to)[0].made = v.now() - 1
		var able := Raids.able(v, o.by, o.from, o.to)
		var a := Raids.ripen(v, o.by)
		if how == "lie":
			_ok(a.is_empty(), tag + ": 거짓 소식을 믿고도 옴")
		elif able:
			_ok(not a.is_empty() and a.to == o.to, tag + ": 마음을 굳혔다더니 오지 않음")
			if not a.is_empty():
				var hold := 1.0 - BattleCalc.odds(v, a, 60)
				_ok(hold >= 0.5, "%s: 넉넉히 막는다던 %d명으로 지킬 가망 %.2f(적 %d명 · 힘의 비 %.2f · 처음 %d명)" % [tag, need, hold, int(a.troops), Raids.ratio(v, a), int(w.provs[o.to].troops)])
				bent_n += 1


## 막힌 적은 알려 준 곳으로만 길을 튼다: 그곳도 채우면 오지 않고, 비워 두면 그리로 온다. 「다음 달」 줄에도 그렇게 적힌다
func _turn(w: World, o: Dictionary, need: int, a: Dictionary, tag: String) -> void:
	var alt: Array = o.get("alt", [])
	_ok(a.is_empty() or (alt.size() == 2 and a.to == alt[0]), "%s: 알려 주지 않은 %s로 길을 틂" % [tag, a.get("to", "")])
	if alt.is_empty():
		return
	for full in [true, false]:
		var v := World.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
		v.provs[o.to].troops = maxi(int(v.provs[o.to].troops), need)
		var twin: Dictionary = v.omens.filter(func(x): return x.by == o.by and x.to == o.to)[0]
		twin.made = v.now() - 1
		if full:
			v.provs[alt[0]].troops = maxi(int(v.provs[alt[0]].troops), int(alt[1]))
		elif int(v.provs[alt[0]].troops) >= int(alt[1]) - 500:
			continue
		var b := Raids.turning(v, twin)
		if not full and b.is_empty():
			continue          # 그 땅도 따로 노림을 받는 중이거나 길이 막혔다
		var said := Turn.ahead(v).any(func(x): return x[0] == "omen" and x[2] == alt[0] and String(x[1]).contains("틀 수 있다"))
		_ok(said != full, "%s: 「다음 달」 줄에 길 트는 말이 %s" % [tag, "남음" if full else "없음"])
		if not full:
			_ok(Advice.must_keep(v, alt[0]) >= int(alt[1]) - 500, tag + ": 길을 틀 땅의 군사를 빼도 된다고 함")
		var c := Raids.ripen(v, o.by)
		if full:
			_ok(c.is_empty(), "%s: 두 곳을 다 채웠는데 %s로 옴" % [tag, c.get("to", "")])
		else:
			_ok(not c.is_empty() and c.to == alt[0], "%s: %s가 비었는데 길을 틀지 않음" % [tag, alt[0]])
			turn_n += 1


## 도시를 지키는 적의 장수: 사람이 성보다 적지 않은 나라에는 장수 없는 성이 없고, 도읍 하나에 몰리지 않는다(운영자의 말, M4-9)
func _spread(era: String) -> void:
	for f in ["chu", "han", "qi"]:
		var w := _new(era, f, 6)
		for m in 13:
			_clear(w)
			if w.ended != "":
				break
			if m in [0, 6, 12]:
				for g in w.factions:
					if g == f or not w.alive(g):
						continue
					var ps := w.provs_of(g).filter(func(p): return not w.provs[p].offmap)
					var n := Garrison.here(w, g).size()
					var bare := ps.filter(func(p): return w.chars_at(p, g).is_empty())
					var most: int = ps.map(func(p): return w.chars_at(p, g).size()).max() if not ps.is_empty() else 0
					_ok(bare.size() <= maxi(0, ps.size() - n) + (2 if m > 0 else 0), "%s/%s %s: %s의 사람 %d명이 성 %d곳에 있는데 빈 성 %s" % [era, f, w.date_text(), w.fname(g), n, ps.size(), bare])
					_ok(most <= maxi(Garrison.MOST + 2, ceili(float(n) / maxf(1.0, ps.size())) + 5), "%s/%s %s: %s의 장수 %d명이 한 성에 몰림" % [era, f, w.date_text(), w.fname(g), most])
			Turn.next_month(w)


## 가만히 두어도 적이 정말 온다(운영자의 말: 항우로 하는 동안 한 번도 쳐들어오지 않았다)
func _often() -> void:
	for x in [["hanzhong", "chu", 3, 6], ["xingyang", "chu", 2, 5], ["xingyang", "han", 3, 5], ["hanzhong", "yong", 3, 6]]:
		for n in [3, 7]:
			var w := _new(x[0], x[1], n)
			var came := []
			for _m in 12:
				_clear(w)
				if w.ended != "":
					break
				Turn.end_month(w)
				if not w.incoming.is_empty():
					came.append(w.played() + 1)
				Turn.finish_month(w)
			_ok(came.size() >= x[2] and came[0] <= x[3], "%s/%s 씨앗 %d: 한 해 동안 큰 군사가 온 달 %s(적어도 %d번 · 첫 번째는 %d달 안)" % [x[0], x[1], n, came, x[2], x[3]])


## 책사의 말이 낌새의 쪽지와 같은 셈인가: 찼으면 돌아선다고, 모자라면 채우라고, 빼려 하면 말린다
func _words(v: World, o: Dictionary, tag: String) -> void:
	var need := Raids.enough(v, Raids.omen_at(v, o.to))          # 저장을 거친 천하의 셈으로(반올림 한 칸, 500명쯤 다를 수 있다)
	if Advice.who(v) == "" or Advice.wit(v) < 60 or (Hegemon.on(v) and Hegemon.plan(v).to == o.to) or need <= 0:
		return
	var have := int(v.provs[o.to].troops)
	var say := Advice.on_land(v, o.to)
	_ok(say.mood == ("good" if have >= need else "warn") and not String(say.why).contains("뺏길"), "%s: 책사의 말이 다름 「%s — %s」(%d / %d)" % [tag, say.text, say.why, have, need])
	_ok(Advice.must_keep(v, o.to) >= need, tag + ": 노리는 땅의 군사를 빼도 된다고 함")
	for q in v.neighbors(o.to):
		if v.is_mine(q) and have >= need:
			_ok(String(Advice.on_move(v, o.to, q, have - need + 500).text).contains("빼지 마십시오"), tag + ": 군사를 빼도 말리지 않음")
			word_n += 1
			break


## 약탈: 땅의 임자와 군사는 그대로, 잃는 곡식은 많아야 3,000, 민심은 3
func _raids(era: String) -> void:
	for n in 12:
		var w := _new(era, "han", 40 + n)
		var pid: String = w.provs_of("han")[n % w.provs_of("han").size()]
		var g0 := w.grain()
		var p0: Dictionary = w.provs[pid].duplicate(true)
		Raids.raid(w, pid, "hu" if n % 3 == 0 else "chu")
		var p: Dictionary = w.provs[pid]
		_ok(w.is_mine(pid) and int(p.troops) == int(p0.troops) and g0 - w.grain() <= 3000 and w.grain() <= g0 and float(p0.support) - float(p.support) <= 3.01, "%s 약탈이 지나침" % pid)
		_ok(int(w.stats.raids) == 1 and w.incoming.is_empty() and w.queue.all(func(q): return q.id != "raid"), "약탈이 창을 엶")
