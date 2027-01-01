## 역사 사건: 시나리오 JSON의 events를 조건(cond)으로 살피고, 효과(effects)를 세상에 넣는다.
## 고를 것이 있는 사건은 플레이어가 고를 때까지 w.queue에 남는다(choose). 알림 사건은 바로 효과가 들어가고 읽으면 치운다(ack).
class_name Events
extends RefCounted


## 사건 글의 빈칸: 잡은 첩자의 {spy_from} · {spy_at} · {spy_by}, 이 막에서 아직 이루지 못한 것 {left}
static func fill(w: World, t: String) -> String:
	if t.contains("{left}"):
		t = t.replace("{left}", left(w))
	if t.contains("_name}"):
		t = t.replace("{yield_name}", w.fname(String(w.flags.get("yield_to", "")))).replace("{tilt_name}", String(w.flags.get("tilt_name", "")))
	# {i:사람} · {i:사람+사람} = 이름과 이/가. 곁에 없는 우리 사람이면 곁에 있는 사람(책사부터)이 대신 말한다
	while t.contains("{i:"):
		var a := t.find("{i:")
		var b := t.find("}", a)
		var ids := Array(t.substr(a + 3, b - a - 3).split("+")).filter(func(x): return not Court.absent(w, x))
		if ids.is_empty():
			ids = [Court.mouth(w)]
		t = t.substr(0, a) + World.i_ga("·".join(PackedStringArray(ids.map(func(x): return w.cname(x))))) + t.substr(b + 1)
	if not t.contains("{spy_"):
		return t
	return t.replace("{spy_from}", w.fname(w.spy.get("from", ""))).replace("{spy_at}", w.pname(w.spy.get("at", ""))).replace("{spy_by}", w.cname(w.spy.get("by", ""))).replace("{spy_who}", w.cname(w.spy.get("who", "")))


## 이 막의 목표에서 남은 것 한 줄(기한이 되었을 때 무엇이 모자랐는지 말해 준다)
static func left(w: World) -> String:
	var out := []
	if Hegemon.on(w):
		for g in Hegemon.goals(w):
			if not g.ok:
				out.append("%s(%s)" % [g.text, g.now])
		if out.is_empty():
			return "채비는 다 되었다. 목표 칸의 「해하로」를 누르면 마지막 싸움이 열린다."
	elif Lords.on(w):
		out = Lords.goals(w).filter(func(g): return not g.ok).map(func(g): return "%s(%s)" % [g.text, g.now])
	else:
		out = (w.rule("goal", {}).get("owns", []) as Array).filter(func(x): return not w.is_mine(x)).map(func(x): return w.pname(x))
		if out.is_empty():
			return ""
	return "아직 남은 것: %s." % " · ".join(PackedStringArray(out))


## 사건의 글. 걸어온 길에 따라 달라지는 글은 자료의 alt([{flags, text}])에 적어 둔다(첫 번째로 맞는 것)
static func text(w: World, e: Dictionary) -> String:
	for a in e.get("alt", []):
		if a.get("flags", []).all(func(f): return w.flags.has(f)):
			return fill(w, a.text)
	return fill(w, e.get("text", ""))


## 지금 막의 사건을 먼저, 없으면 앞 막의 사건까지 찾는다(막이 넘어간 뒤에도 지난 일의 이름을 부를 수 있게)
static func find(w: World, eid: String) -> Dictionary:
	for e in w.scen.get("events", []):
		if e.id == eid:
			return e
	for e in w.all_events():
		if e.id == eid:
			return e
	return {}


## 조건이 맞는 사건을 모두 일으킨다. 날이 바뀔 때와 명령·싸움이 끝날 때마다 부른다.
static func check(w: World) -> void:
	Acts.due(w)
	w.fix_governors()
	Hegemon.settle(w)
	if w.ended != "":
		return
	if not w.active(w.lord(w.player)):
		end_game(w, "defeat", "%s 사로잡혔다." % World.i_ga(Lords.title(w) if Lords.on(w) else "한왕"))
		return
	if Lords.on(w) and w.provs_of(w.player).is_empty():
		end_game(w, "defeat", "마지막 땅을 잃었다.")
		return
	var evs: Array = w.scen.get("events", [])
	for pass_i in 4:
		var cands := []
		for e in evs:
			if e.get("chained", false):
				continue
			if w.fired.has(e.id) and not (e.get("repeat", false) and int(w.fired[e.id]) != w.now()):
				continue
			cands.append(e)
		cands.sort_custom(func(a, b): return int(a.get("order", 50)) < int(b.get("order", 50)))
		var any := false
		for e in cands:
			if w.fired.has(e.id) and (not e.get("repeat", false) or int(w.fired[e.id]) == w.now()):
				continue
			if not cond_ok(w, e.get("cond", {}), e.id):
				continue
			fire(w, e)
			any = true
			if w.ended != "":
				return
		if not any:
			break
	w.fix_governors()


static func fire(w: World, e: Dictionary) -> void:
	if e.is_empty() or (w.fired.has(e.id) and not e.get("repeat", false)):
		return
	w.fired[e.id] = w.now()
	if e.get("silent", false):
		# 대기열에 올리지 않고 기록만 남기는 되풀이 사건(예: 고향 노래)
		apply_effects(w, e.get("effects", []))
		return
	w.say("「%s」" % e.title, "event")
	if e.has("choices"):
		w.queue.append({"id": e.id, "choose": true})
	else:
		w.queue.append({"id": e.id, "choose": false})
		apply_effects(w, e.get("effects", []))


## 고를 것이 있는 사건에서 하나를 고른다
static func choose(w: World, eid: String, idx: int) -> bool:
	for i in w.queue.size():
		var q: Dictionary = w.queue[i]
		if q.id == eid and q.choose:
			var e := find(w, eid)
			var cs: Array = e.get("choices", [])
			if idx < 0 or idx >= cs.size():
				return false
			w.queue.remove_at(i)
			w.say("%s — %s" % [e.title, cs[idx].label], "choice")
			apply_effects(w, cs[idx].get("effects", []))
			check(w)
			return true
	return false


## 알림 사건을 읽고 치운다
static func ack(w: World, eid: String) -> void:
	for i in w.queue.size():
		if w.queue[i].id == eid and not w.queue[i].choose:
			w.queue.remove_at(i)
			Acts.due(w)
			return


static func pending_choice(w: World) -> bool:
	for q in w.queue:
		if q.choose:
			return true
	return false


static func cond_ok(w: World, c: Dictionary, eid: String = "") -> bool:
	if c.has("on") and w.now() != w.day(c.on):
		return false
	if c.has("from") and w.now() < w.day(c.from):
		return false
	if c.has("until") and w.now() > w.day(c.until):
		return false
	for f in c.get("flags", []):
		if not w.flags.has(f):
			return false
	for f in c.get("no_flags", []):
		if w.flags.has(f):
			return false
	for pid in c.get("owns", []):
		if not w.is_mine(pid):
			return false
	if c.has("owns_any"):
		var n := 0
		for pid in c.owns_any.of:
			if w.is_mine(pid):
				n += 1
		if n < int(c.owns_any.n):
			return false
	if c.has("owns_lt") and (c.owns_lt.of as Array).filter(func(x): return w.is_mine(x)).size() >= int(c.owns_lt.n):
		return false
	for pid in c.get("not_owns", []):
		if w.is_mine(pid):
			return false
	for fid in c.get("at_war", []):
		if not w.alive(fid) or not w.at_war(fid, w.player):
			return false
	if c.has("chu_gte") and w.chu < int(c.chu_gte):
		return false
	if c.has("chu_lt") and w.chu >= int(c.chu_lt):
		return false
	for cid in c.get("char_active", []):
		if not w.active(cid) or w.chars[cid].faction != w.player:
			return false
	for cid in c.get("char_not_dead", []):
		if not w.chars.has(cid) or w.chars[cid].status == "dead":
			return false
	if c.has("char_status"):
		for cid in c.char_status:
			if not w.chars.has(cid) or w.chars[cid].status != c.char_status[cid]:
				return false
	if c.has("char_faction"):
		for cid in c.char_faction:
			if not w.active(cid) or w.chars[cid].faction != c.char_faction[cid]:
				return false
	if c.has("away_done"):
		var cid: String = c.away_done
		if not w.chars.has(cid) or int(w.chars[cid].away) > w.now():
			return false
	for fid in c.get("faction_alive", []):
		if not w.alive(fid) or w.provs_of(fid).is_empty():
			return false
	if c.get("goal", false) and not goal_met(w):
		return false
	if c.get("lose", false) and not lose_met(w):
		return false
	if c.has("after_flag") and w.now() < int(w.flags.get("_at_" + String(c.after_flag[0]), -999999)) + int(c.after_flag[1]):
		return false
	if c.get("after_deadline", false):
		if w.deadline() == 0 or w.now() <= w.deadline():
			return false
	# --- 막(acts.gd)
	if c.has("act") and w.act != int(c.act):
		return false
	if c.has("act_months") and w.now() < int(w.flags.get("act%d" % w.act, 0)) + int(c.act_months):
		return false
	if c.has("chu_army") and bool(c.chu_army) != (not w.chu_army.is_empty()):
		return false
	# --- 형양에서 쓰는 것(hegemon.gd): 지침, 패왕이 있는 곳·칠 곳, 앞 사건 뒤로 흐른 달
	for eid2 in c.get("after", {}):
		if not w.fired.has(eid2) or w.now() < int(w.fired[eid2]) + int(c.after[eid2]):
			return false
	if c.has("any_flags") and not (c.any_flags as Array).any(func(f): return w.flags.has(f)):
		return false
	for pid in c.get("owner", {}):
		if w.owner(pid) != c.owner[pid]:
			return false
	for cid in c.get("char_at", {}):
		if not w.active(cid) or not w.chars[cid].at in ([c.char_at[cid]] if c.char_at[cid] is String else c.char_at[cid]):
			return false
	if c.has("tired_gte") and Hegemon.tired(w) < int(c.tired_gte):
		return false
	if c.has("tired_lt") and Hegemon.tired(w) >= int(c.tired_lt):
		return false
	if c.has("hearts_gte") and Hegemon.hearts(w).size() < int(c.hearts_gte):
		return false
	if c.get("ready", false) and not Hegemon.ready(w):
		return false
	if c.has("lord_at") and (not Hegemon.on(w) or not w.chu_army.at in c.lord_at):
		return false
	if c.has("lord_not_at") and (not Hegemon.on(w) or w.chu_army.at in c.lord_not_at):
		return false
	if c.has("raided") and (not Hegemon.on(w) or not String(w.chu_army.get("raided", "")) in c.raided):
		return false
	if c.has("lord_strikes"):
		# 패왕이 다음 달에 그 땅을 친다(hold = 버틸 가망이 이보다 낮을 때만)
		if not Hegemon.on(w):
			return false
		var pl := Hegemon.plan(w)
		if pl.act != "attack" or not pl.to in c.lord_strikes:
			return false
		if c.has("hold_lt") and Hegemon.hold_odds(w, pl.to) >= float(c.hold_lt):
			return false
	if c.has("chance"):
		# 확률 사건은 한 달에 한 번만 굴린다
		var tk := "_try_" + eid
		if int(w.flags.get(tk, 0)) == w.now():
			return false
		w.flags[tk] = w.now()
		if not w.roll(float(c.chance)):
			return false
	return true


static func goal_met(w: World) -> bool:
	for pid in w.rule("goal", {}).get("owns", []):
		if not w.is_mine(pid):
			return false
	for f in w.rule("goal", {}).get("flags", []):
		if not w.flags.has(f):
			return false
	# 유방이 아닌 임금의 걸음(lords.gd): 땅의 수 · 무너뜨릴 나라
	if w.provs_of(w.player).size() < int(w.rule("goal", {}).get("n", 0)):
		return false
	for f in w.rule("goal", {}).get("fallen", []):
		if w.alive(f):
			return false
	return not Lords.on(w) or not (w.rule("goal", {}) as Dictionary).is_empty()


static func lose_met(w: World) -> bool:
	for pid in w.rule("lose", {}).get("not_owns", []):
		if w.is_mine(pid):
			return false
	return true


static func end_game(w: World, how: String, why: String = "") -> void:
	if w.ended != "":
		return
	w.ended = how
	if why != "":
		w.say(why, "end")


static func apply_effects(w: World, effects: Array) -> void:
	var f: Dictionary = w.factions[w.player]
	for ef in effects:
		if ef.has("chu"):
			w.chu = clampi(w.chu + int(ef.chu), 0, 100)
		elif ef.has("gold"):
			f.gold = maxi(0, int(f.gold) + int(ef.gold))
		elif ef.has("grain"):
			f.grain = maxi(0, int(f.grain) + int(ef.grain))
		elif ef.has("flag"):
			w.flags[ef.flag] = true
		elif ef.has("unflag"):
			w.flags.erase(ef.unflag)
		elif ef.has("road"):
			var r := w.road(ef.road[0], ef.road[1])
			if not r.is_empty():
				r.state = ef.get("state", "open")
		elif ef.has("char_join"):
			join(w, ef.char_join, int(ef.get("loyalty", 70)))
		elif ef.has("faction_join"):
			faction_join(w, ef.faction_join, int(ef.get("loyalty", 50)))
		elif ef.has("char_status"):
			var c: Dictionary = w.chars[ef.char_status]
			if ef.status == "dead" and c.status == "dead":
				continue
			c.status = ef.status
			if ef.status == "dead" and c.faction == w.player:
				Gifts.keepsake(w, ef.char_status)
			if ef.has("at"):
				c.at = ef.at
			if ef.has("loyalty"):
				c.loyalty = int(ef.loyalty)
			if ef.has("months"):
				c.away = w.now() + int(ef.months)
			if ef.status in ["hidden", "free"]:
				c.faction = ""
		elif ef.has("char_enter"):
			enter(w, ef)
		elif ef.has("promise"):
			Hegemon.give(w, ef.promise)
		elif ef.has("open"):
			# 몇 달 동안 그 땅을 치면 기습이 된다(orders.gd의 make_attack)
			w.flags["open_" + String(ef.open)] = w.now() + int(ef.get("months", 2))
		elif ef.has("shift"):
			shift(w, ef.shift)
		elif ef.has("loyalty"):
			# "all" = 우리 장수 모두(주군 빼고)
			for cid in (w.chars_of(w.player) if String(ef.loyalty) == "all" else [ef.loyalty]):
				if not w.chars.has(cid) or (String(ef.loyalty) == "all" and w.is_lord(cid)):
					continue
				var c: Dictionary = w.chars[cid]
				c.loyalty = clampi(int(c.loyalty) + int(ef.get("delta", 0)), 0, 100)
		elif ef.has("title"):
			w.chars[ef.title[0]].title = ef.title[1]
		elif ef.has("orders_bonus"):
			w.orders_bonus += int(ef.orders_bonus)
			w.orders_left += int(ef.orders_bonus)
		elif ef.has("orders_now"):
			w.orders_left = maxi(0, w.orders_left + int(ef.orders_now))  # 이번 달만
		elif ef.has("prov"):
			var p: Dictionary = w.provs[ef.prov]
			if ef.has("of") and p.owner != ef.of:
				continue  # 그사이 임자가 바뀐 땅에는 걸리지 않는다
			if ef.has("mul"):
				p[ef.key] = maxi(500, int(int(p[ef.key]) * float(ef.mul))) if ef.key == "troops" else clampf(float(p[ef.key]) * float(ef.mul), 0.0, 100.0)
			elif ef.key == "troops":
				p.troops = maxi(500, int(p.troops) + int(ef.delta))
			else:
				p[ef.key] = clampf(float(p[ef.key]) + float(ef.delta), 0.0, 100.0)
		elif ef.has("prov_all_mul"):
			for pid in w.provs_of(w.player):
				var p: Dictionary = w.provs[pid]
				if ef.prov_all_mul == "troops":
					p.troops = int(int(p.troops) * float(ef.factor))
				else:
					p[ef.prov_all_mul] = clampf(float(p[ef.prov_all_mul]) * float(ef.factor), 0.0, 100.0)
		elif ef.has("prov_all"):
			for pid in w.provs_of(w.player):
				var p: Dictionary = w.provs[pid]
				p[ef.prov_all] = clampf(float(p[ef.prov_all]) + float(ef.delta), 0.0, 100.0)
		elif ef.has("event"):
			fire(w, find(w, ef.event))
		elif ef.has("spawn_chu_army"):
			spawn_chu_army(w, ef.spawn_chu_army)
		elif ef.has("remove_chu_army"):
			w.chu_army = {}
		elif ef.has("end"):
			end_game(w, ef.end)
		elif ef.has("act"):
			Acts.begin(w, int(ef.act))
		elif ef.has("more"):
			w.flags["more"] = int(w.flags.get("more", 0)) + int(ef.more)      # 기한을 이만큼(달) 늘린다
		elif ef.has("waited"):
			w.flags["act_due"] = w.now()          # 이 소식을 다 읽은 뒤에 막이 넘어간다(Acts.due)
		elif ef.has("own"):
			# 땅의 임자를 바꾼다: {own: 땅, to: 세력, of?: 지금 임자가 이 세력일 때만, troops?: 그 땅의 군사}
			if ef.has("of") and w.owner(ef.own) != ef.of or not w.alive(ef.to) or w.owner(ef.own) == ef.to:
				continue
			var was := w.owner(ef.own)
			_evict(w, ef.own, was)
			BattleCalc.change_owner(w, ef.own, ef.to)
			if ef.has("troops"):
				w.provs[ef.own].troops = int(ef.troops)
			w.provs[ef.own].governor = BattleCalc.best_governor(w, ef.own, ef.to)
			BattleCalc.check_faction(w, was)
		elif ef.has("lord"):
			# 임금이 바뀐다: {lord: [세력, 장수 또는 ""], lord_name?: 초상이 없는 임금의 이름}
			w.factions[ef.lord[0]].lord = ef.lord[1]
			w.factions[ef.lord[0]]["lord_name"] = ef.get("lord_name", "")
			for s in w.posts.keys():
				if w.is_lord(w.posts[s]):
					w.posts.erase(s)              # 임금이 된 사람의 벼슬자리는 비운다
		elif ef.has("tired"):
			if Hegemon.on(w):
				w.chu_army.tired = clampf(maxf(float(w.chu_army.tired) + float(ef.tired), Hegemon.floor_of(w)), 0.0, 100.0)
		elif ef.has("pull"):
			if Hegemon.on(w):
				w.chu_army.pulls.append({"to": ef.pull, "n": float(ef.n), "left": int(ef.get("months", 2)), "why": ef.get("why", ""), "kind": ef.get("kind", "lure")})
		elif ef.has("hegemon"):
			if Hegemon.on(w):
				var h := w.chu_army
				h.max = maxi(8000, int(h.max) + int(ef.hegemon.get("max", 0)))
				h.troops = clampi(int(h.troops) + int(ef.hegemon.get("troops", 0)), 1000, int(h.max))
				if ef.hegemon.has("stay"):
					h.stay = maxi(int(h.stay), int(ef.hegemon.stay))
					h["stay_why"] = ef.hegemon.get("why", "군사를 추스른다")
				if ef.hegemon.has("leave"):
					h.chars.erase(ef.hegemon.leave)
		elif ef.has("war"):
			w.declare_war(ef.war[1] if ef.war[0] == w.player else ef.war[0], ef.war[0] if ef.war[0] == w.player else ef.war[1])
		elif ef.has("peace"):
			w.factions[ef.peace[0]].war.erase(ef.peace[1])
			w.factions[ef.peace[1]].war.erase(ef.peace[0])
		elif ef.has("char_move"):
			# 살아서 그 편에 있는 사람만 옮긴다(to가 "home"이면 그 세력의 도읍)
			var c: Dictionary = w.chars[ef.char_move]
			var to: String = capital(w, c.faction) if ef.to == "home" else ef.to
			if c.status == "active" and w.owner(to) == c.faction:
				c.at = to
		elif ef.has("strike"):
			strike(w, ef.strike)
		elif ef.has("levy") or ef.has("truce") or ef.has("yield") or ef.has("stat") or ef.has("thin") or ef.has("revive") or ef.has("bait"):
			Lords.effect(w, ef)
		elif ef.has("intrigue"):
			Intrigue.choice(w, ef.intrigue)
		elif ef.has("spy"):
			Plots.spy_choice(w, ef.spy)
		elif ef.has("log"):
			w.say(ef.log, "event")
	w.fix_governors()                      # 떠난 사람이 그 땅의 태수로 남지 않게
	Court.sync(w)                          # 벼슬자리도


## 사건으로 땅을 잃은 쪽의 장수들은 곁의 제 땅으로, 없으면 재야로
static func _evict(w: World, pid: String, fid: String) -> void:
	for cid in w.chars_at(pid, fid):
		var back := BattleCalc.retreat_target(w, pid, fid)
		if back == "":
			for q in w.provs_of(fid):
				if q != pid:
					back = q
					break
		if back != "":
			w.chars[cid].at = back
		elif not w.is_lord(cid):
			w.chars[cid].status = "free"
			w.chars[cid].faction = ""
	w.provs[pid].governor = ""


## 때가 되어 나타나는 사람(지도 밖에 있던 사람이 어느 세력에 든다): {char_enter, faction, at, governor?, loyalty?, troops?}
static func enter(w: World, ef: Dictionary) -> void:
	var c: Dictionary = w.chars[ef.char_enter]
	if c.status in ["dead", "captive"] or not w.alive(ef.faction):
		return
	var at: String = ef.get("at", "home")
	if at == "home" or not w.provs.has(at) or w.owner(at) != ef.faction:
		at = capital(w, ef.faction)
	if at == "":
		return
	c.faction = ef.faction
	c.orig = ef.faction if c.orig == "" else c.orig
	c.status = "active"
	c.at = at
	c.captor = ""
	c.loyalty = int(ef.get("loyalty", 80))
	w.provs[at].troops = int(w.provs[at].troops) + int(ef.get("troops", 0))
	if ef.get("governor", false):
		w.provs[at].governor = ef.char_enter
	if ef.get("lord", false):
		w.factions[ef.faction].lord = ef.char_enter


## 군사를 한 땅에서 다른 땅으로: {from: 땅 또는 "@장수"(그가 있는 땅), to, n: 많아야 이만큼, part: 그 땅 병사의 이만큼까지}
static func shift(w: World, d: Dictionary) -> void:
	var from: String = d.from
	if from.begins_with("@"):
		var cid := from.substr(1)
		from = w.chars[cid].at if w.active(cid) and w.chars[cid].faction == w.player else ""
	var to: String = d.to if w.is_mine(d.to) else capital(w, w.player)
	if from == "" or not w.provs.has(from) or not w.is_mine(from) or to == "" or to == from:
		return
	var pf: Dictionary = w.provs[from]
	var pt: Dictionary = w.provs[to]
	var n := mini(int(d.n), int(int(pf.troops) * float(d.get("part", 0.5))))
	if n <= 0:
		return
	var t0 := int(pt.troops)
	pt.train = (t0 * float(pt.train) + n * float(pf.train)) / float(t0 + n)
	pt.troops = t0 + n
	pf.troops = int(pf.troops) - n
	w.say("%s의 군사 %s명이 %s 갔다." % [w.pname(from), Rules.fmt(n), World.ro(w.pname(to))], "")


## 사건으로 정해진 침공: 이번 달을 넘길 때 우리 땅을 친다. {faction, to, troops, train, leader, lieuts, road, story?}
static func strike(w: World, d: Dictionary) -> void:
	if not w.is_mine(d.to) or not w.alive(d.faction):
		return
	var ls: Array = ([d.get("leader", "")] + Array(d.get("lieuts", []))).filter(func(x): return x != "" and w.active(x) and w.chars[x].faction == d.faction)
	w.declare_war(d.faction, w.player)
	w.incoming.append({"faction": d.faction, "from": "", "to": d.to, "troops": int(d.troops), "train": float(d.get("train", 60)),
		"leader": ls[0] if not ls.is_empty() else "", "lieuts": ls.slice(1, 1 + BattleCalc.MAX_LIEUTS), "road": d.get("road", "plain"),
		"surprise": bool(d.get("surprise", false)), "trapped": Plots.baited(w, d.to), "story": d.get("story", "")})


## 장수 한 사람이 우리 편에 든다(도읍에 온다)
static func join(w: World, cid: String, loyalty: int) -> void:
	var c: Dictionary = w.chars[cid]
	c.faction = w.player
	c.status = "active"
	c.captor = ""
	c.loyalty = loyalty
	c.away = 0
	var home := capital(w, w.player)
	if not w.is_mine(c.at):
		c.at = home
	w.stats.recruited += 1
	w.say("%s %s에 들었다." % [World.i_ga(c.name), w.fname(w.player)], "good")
	w.on_join(cid)


## 한 세력이 땅·병사·장수를 들고 통째로 들어온다(항복·귀순)
## (1/1 운영자: "너무 쉽게 적이 항복해서 도시를 얻게 되는 것 같으니") 스스로 찾아온 벗(충성 85 이상)과 이야기가 넘어가는 때(whole)가 아니면
## 임금이 앉은 땅 하나만, 군사 절반으로 온다. 다른 땅의 장수들은 따르지 않고 새 머리를 세워 싸운다.
const HALF := 0.5

static func faction_join(w: World, fid: String, loyalty: int, whole := false) -> void:
	if not w.alive(fid):
		return
	var lands := w.provs_of(fid)
	if not whole and not w.old and loyalty < 85:
		var lid: String = w.factions[fid].lord
		var seat: String = w.chars[lid].at if w.chars.has(lid) and w.chars[lid].at in lands else capital(w, fid)
		var stay := lands.filter(func(p): return p != seat and not w.chars_at(p, fid).is_empty())
		for pid in lands:
			if not pid in stay:
				w.provs[pid].troops = int(int(w.provs[pid].troops) * HALF)
				w.provs[pid].support = maxf(0.0, float(w.provs[pid].support) - 8.0)
		if not stay.is_empty():
			_split(w, fid, lands.filter(func(p): return not p in stay), stay, loyalty)
			return
	for pid in lands:
		BattleCalc.change_owner(w, pid, w.player)
	for cid in w.chars_of(fid):
		var c: Dictionary = w.chars[cid]
		c.faction = w.player
		c.loyalty = loyalty if cid == w.factions[fid].lord else mini(100, loyalty + 15)
		w.on_join(cid)
	var f: Dictionary = w.factions[fid]
	var pf: Dictionary = w.factions[w.player]
	pf.gold = int(pf.gold) + int(f.gold)
	pf.grain = int(pf.grain) + int(f.grain)
	f.gold = 0
	f.grain = 0
	f.alive = false
	w.say("%s 땅과 군사를 들고 %s에 들어왔다." % [World.i_ga(w.factions[fid].name), w.fname(w.player)], "good")


## 임금은 오고, 남은 땅은 따르지 않는다
static func _split(w: World, fid: String, come: Array, stay: Array, loyalty: int) -> void:
	var f: Dictionary = w.factions[fid]
	var lid: String = f.lord
	for cid in w.chars_of(fid):
		if cid == lid or w.chars[cid].at in come:
			w.chars[cid].faction = w.player
			w.chars[cid].loyalty = loyalty if cid == lid else mini(100, loyalty + 15)
			if not w.chars[cid].at in come:
				w.chars[cid].at = come[0]
			w.on_join(cid)
	for pid in come:
		BattleCalc.change_owner(w, pid, w.player)
		w.provs[pid].governor = BattleCalc.best_governor(w, pid, w.player)
	var head := ""
	for cid in w.chars_of(fid):
		if head == "" or BattleCalc.lead(w.chars[cid]) > BattleCalc.lead(w.chars[head]):
			head = cid
	f.lord = head
	f.lord_name = ""
	w.declare_war(fid, w.player)
	w.say("%s %s 들고 왔다. 그러나 %s의 %s 따르지 않고 문을 닫았다." % [World.i_ga(w.cname(lid) if lid != "" else f.name), World.eul(" · ".join(PackedStringArray(come.map(func(p): return w.pname(p))))),
		" · ".join(PackedStringArray(stay.map(func(p): return w.pname(p)))), World.i_ga(w.cname(head))], "warn")


static func capital(w: World, fid: String) -> String:
	var mine := w.provs_of(fid)
	for pid in mine:
		if w.provs[pid].capital and w.scen.provinces.has(pid) and w.scen.provinces[pid].owner == fid:
			return pid
	for pid in mine:
		if w.provs[pid].capital:
			return pid
	return mine[0] if not mine.is_empty() else ""


static func spawn_chu_army(w: World, d: Dictionary) -> void:
	var home := "pengcheng" if w.owner("pengcheng") == "chu" else capital(w, "chu")
	if home == "":
		return
	w.chu_army = {"at": home, "troops": int(d.get("troops", 30000)), "train": float(d.get("train", 90)),
		"chars": (d.get("chars", []) as Array).duplicate(), "months": 0}
	w.declare_war("chu", w.player)
