## 꾀와 첩자: 반간 · 군량 끊기 · 고향 노래 · 유인과 매복 · 북쪽을 가리킨다, 그리고 적이 우리에게 거는 꾀.
## 명령으로서의 계략(값·할 일·성공 판정)은 orders.gd에 있고, 여기서는 새 계략의 가능성·효과와 첩자를 다룬다.
class_name Plots
extends RefCounted

const NEVER := -999999          # 달 번호가 기원전이라 음수다. '없음'은 0이 아니라 아주 먼 옛날로 둔다
const SHUT_MONTHS := 3         # 의심받는 장수가 싸움에 나서지 못하는 달
const AGENT_MONTHS := 6        # 우리 사람이 된 첩자가 머무는 달
const AGENT_BONUS := 0.25
const LIE_MONTHS := 2
const NORTH_CD := 3
const SUPPLY_LOSS := 0.08
const SUNG_MORALE := 16.0      # 고향 노래를 들은 적의 첫 사기
const TRAP_MORALE := 12.0      # 매복에 걸린 적의 첫 사기
const TRAP_POWER := 0.65
const BAIT_PULL := 1.7         # 비어 보이는 땅은 이만큼 만만해 보인다
const ENEMY_CHANCE := [0.28, 0.42, 0.55]     # 한 달에 적이 작은 꾀를 거는 일(쉬움 · 보통 · 어려움). 큰 꾀는 intrigue.gd
const ENEMY_FROM := [-206, 7]
const SPY_GAP := 4             # 잡은 첩자를 어떻게 할지 묻는 것은 이만큼 띄운다(그 사이에 잡은 첩자는 태수가 알아서 벤다)


# ---------- 물어보기 ----------
## 의심을 받아 싸움에 나서지 못하는가
static func shut(w: World, cid: String) -> bool:
	return w.chars.has(cid) and int(w.chars[cid].get("shut", NEVER)) > w.now()


static func agent(w: World, fid: String) -> bool:
	return int(w.agents.get(fid, NEVER)) >= w.now()


static func agent_left(w: World, fid: String) -> int:
	return maxi(0, int(w.agents.get(fid, NEVER)) - w.now() + 1)


static func fooled_left(w: World, fid: String) -> int:
	return maxi(0, int(w.flags.get("_lie_" + fid, NEVER)) - w.now() + 1)


## 거짓 소식을 믿고 군사를 내지 않는 세력
static func fooled(w: World, fid: String) -> bool:
	return int(w.flags.get("_lie_" + fid, NEVER)) >= w.now()


static func running(w: World, kind: String, pid: String) -> Dictionary:
	for s in w.schemes:
		if s.kind == kind and s.target == pid:
			return s
	return {}


static func sung(w: World, pid: String) -> bool:
	return not running(w, "song", pid).is_empty()


static func baited(w: World, pid: String) -> bool:
	return not running(w, "bait", pid).is_empty()


static func cut_off(w: World, pid: String) -> bool:
	return not running(w, "supply", pid).is_empty()


static func faction_of_target(w: World, target: String) -> String:
	if w.chars.has(target):
		return w.chars[target].faction
	return w.owner(target) if w.provs.has(target) else ""


# ---------- 새 계략의 가능성 ----------
static func chance(w: World, kind: String, c: Dictionary, target: String) -> float:
	var ci := float(c["int"])
	var spy := agent(w, faction_of_target(w, target))
	match kind:
		"counter":
			# 그 장수와 주군이 어리석을수록 잘 속는다
			var t: Dictionary = w.chars[target]
			var lord := w.lord(t.faction)
			var li := float(w.chars[lord]["int"]) if w.chars.has(lord) else 50.0
			var p := 0.34 + (ci - (float(t["int"]) + li) * 0.5) / 140.0
			p += 0.2 if c.skill == "divine" else 0.0
			p += 0.25 if c.skill == "discord" else 0.0
			p += AGENT_BONUS if spy else 0.0
			return clampf(p, 0.05, 0.95)
		"supply":
			var g: String = w.provs[target].governor
			var gs := float(w.chars[g]["str"]) if w.chars.has(g) else 45.0
			var p := 0.42 + (float(c["str"]) - gs) / 150.0
			p += 0.2 if c.skill == "cavalry" else (0.3 if c.skill == "raider" else 0.0)
			p += AGENT_BONUS if spy else 0.0
			return clampf(p, 0.05, 0.95)
		"beacon":
			return Hegemon.lie_chance(w, c)
		"song":
			var p := 0.42 + (float(c.cha) - 60.0) / 110.0
			p += 0.25 if w.flags.has("song_master") else 0.0
			p += 0.1 if w.flags.has("sanqin_hatred") and Rules.is_sanqin(target) else 0.0
			p += AGENT_BONUS * 0.6 if spy else 0.0
			return clampf(p, 0.05, 0.95)
		"bait":
			return 1.0
		"north":
			var p := 0.5 + (ci - 75.0) / 100.0
			p += 0.2 if c.skill == "divine" else 0.0
			p += 0.1 if c.skill == "persuade" else 0.0
			return clampf(p, 0.1, 0.95)
	return 0.0


## 쓸 수 없는 까닭(빈 글이면 쓸 수 있다)
static func can(w: World, kind: String, target: String) -> String:
	match kind:
		"counter":
			if not w.active(target) or w.chars[target].faction in ["", w.player]:
				return "적 장수를 골라야 한다"
			if w.is_lord(target):
				return "군주에게는 쓸 수 없다"
			if shut(w, target):
				return "이미 의심을 받고 있다"
			if not Orders._near_me(w, w.chars[target].at) and w.chars[target].faction != "chu":
				return "우리 땅에 닿은 곳의 장수만"
		"supply", "song":
			if not w.provs.has(target) or w.is_mine(target) or w.provs[target].offmap:
				return "적 땅을 골라야 한다"
			if not Orders._near_me(w, target):
				return "우리 땅에 닿은 곳만"
			if not running(w, kind, target).is_empty():
				return "이미 하는 중"
		"bait":
			if not w.is_mine(target):
				return "우리 땅을 골라야 한다"
			if baited(w, target):
				return "이미 군사를 숨겨 두었다"
			for s in w.schemes:
				if s.kind == "bluff" and s.target == target:
					return "허장성세를 펴는 중이다"
			for q in w.neighbors(target):
				if w.at_war(w.player, w.owner(q)) and not w.provs[q].offmap:
					return ""
			return "싸우는 적과 닿은 땅만"
		"beacon":
			return Hegemon.can_lie(w, target)
		"north":
			if not w.alive("chu"):
				return "초가 무너졌다"
			if int(w.flags.get("_north", NEVER)) + NORTH_CD > w.now():
				return "석 달에 한 번만 믿는다"
	return ""


# ---------- 새 계략의 효과 ----------
static func succeed(w: World, kind: String, cid: String, target: String, name: String) -> void:
	match kind:
		"counter":
			var t: Dictionary = w.chars[target]
			var fid: String = t.faction
			var months := SHUT_MONTHS + (2 if agent(w, fid) else 0)
			var d := w.rand_i(20, 32)
			t["shut"] = w.now() + months
			t.loyalty = maxi(0, int(t.loyalty) - d)
			var lord := w.lord(fid)
			var pid: String = t.at
			if w.provs.has(pid) and w.provs[pid].governor == target:
				w.provs[pid].governor = BattleCalc.best_governor(w, pid, fid)
			w.say("계략 「%s」 — %s %s 의심해 군사를 거두었다. %d달 동안 싸움에 나서지 못한다. (충성 −%d → %d)" % [name,
				World.i_ga(w.cname(lord)) if lord != "" else "주군이", World.eul(t.name), months, d, int(t.loyalty)], "good")
			if target == "fanzeng" and Hegemon.on(w):
				w.say("범증의 말이 항왕에게 닿지 않는다. 그동안 패왕은 팽월의 유격과 거짓 봉화에 더 쉽게 돌아선다.", "good")
			elif target == "fanzeng":
				w.chu = clampi(w.chu - 12, 0, 100)
				w.say("범증이 성을 내며 팽성의 문을 닫아걸었다. 초의 눈이 흐려진다. (초의 경계 −12)", "good")
		"supply":
			w.schemes.append({"kind": "supply", "target": target, "left": 2, "by": cid})
			var fid := w.owner(target)
			var got := mini(1500, int(w.factions[fid].grain))
			w.factions[fid].grain = int(w.factions[fid].grain) - got
			w.factions[w.player].grain = w.grain() + got
			w.say("계략 「%s」 — %s %s 가는 곡식 수레를 덮쳤다.%s 두 달 동안 그 땅의 적이 굶주리고, 쳐들어오지 못한다." % [name,
				World.i_ga(w.cname(cid)), World.ro(w.pname(target)), " (곡식 +%s)" % Rules.fmt(got) if got > 0 else ""], "good")
		"song":
			w.schemes.append({"kind": "song", "target": target, "left": 2, "by": cid})
			var p: Dictionary = w.provs[target]
			var gone := int(int(p.troops) * 0.05)
			p.troops = int(p.troops) - gone
			w.say("계략 「%s」 — 밤마다 %s 성 밖에서 어머니들의 노래가 들린다. 적병 %s명이 창을 버리고 떠났다. 두 달 안에 치면 적의 사기가 꺾인 채 싸운다." % [name,
				w.pname(target), Rules.fmt(gone)], "good")
		"bait":
			w.schemes.append({"kind": "bait", "target": target, "left": 3, "by": cid})
			w.say("계략 「%s」 — %s 깃발을 내리고 골짜기에 군사를 숨겼다. 석 달 동안 적이 들어오기를 기다린다." % [name, w.pname(target) + "의"], "good")
		"beacon":
			Hegemon.lie(w, target, name)
		"north":
			var d := w.rand_i(10, 16)
			w.flags["_north"] = w.now()
			w.chu = clampi(w.chu - d, 0, 100)
			w.say("계략 「%s」 — 제와 조가 함께 온다는 글을 읽은 항왕이 북쪽 지도를 펼쳤다. (초의 경계 −%d)" % [name, d], "good")


static func fail(w: World, kind: String, cid: String, target: String) -> void:
	match kind:
		"counter":
			w.chars[target].loyalty = mini(100, int(w.chars[target].loyalty) + 6)
		"supply":
			var at: String = w.chars[cid].at
			if w.provs.has(at):
				var n := mini(300, int(w.provs[at].troops))
				w.provs[at].troops = int(w.provs[at].troops) - n
				w.say("%s 함정에 빠져 기병 %s명을 잃고 돌아왔다." % [World.i_ga(w.cname(cid)), Rules.fmt(n)], "lose")
		"beacon":
			w.flags["_lie_worn"] = w.now()
			if Hegemon.advised(w):
				Hegemon.speak(w, "fanzeng", "xy_advise")
		"north":
			w.flags["_north"] = w.now()
			w.chu = clampi(w.chu + 3, 0, 100)


## 달마다: 굶주리는 땅
static func tick(w: World, s: Dictionary) -> void:
	if s.kind == "supply" and not w.is_mine(s.target):
		var p: Dictionary = w.provs[s.target]
		var n := int(int(p.troops) * SUPPLY_LOSS)
		p.troops = int(p.troops) - n
		p.train = maxf(0.0, float(p.train) - 5.0)
		w.say("%s의 군량이 끊겨 적병 %s명이 흩어졌다." % [w.pname(s.target), Rules.fmt(n)], "luck")


## 매복한 땅에서 싸움이 났다(이겼든 졌든 숨긴 군사는 드러났다)
static func spring(w: World, pid: String) -> void:
	for s in w.schemes.duplicate():
		if s.kind == "bait" and s.target == pid:
			w.schemes.erase(s)


# ---------- 적이 거는 꾀 ----------
static func month(w: World) -> void:
	if w.now() < World.key(ENEMY_FROM[0], ENEMY_FROM[1]) or w.ended != "":
		return
	var first := not w.flags.has("_enemy_plot")
	if not first and not w.roll(ENEMY_CHANCE[clampi(World.level, 0, 2)]):
		return
	var who := []
	for fid in w.factions:
		if fid == w.player or not w.alive(fid) or not w.at_war(fid, w.player):
			continue
		if fid == "chu":
			if w.chu >= 45:
				who.append_array([fid, fid])
		elif not _border(w, fid).is_empty():
			who.append(fid)
			if fid == "yong":
				who.append_array([fid, fid])
	if who.is_empty():
		return
	var fid: String = w.pick(who)
	var lands: Array = w.provs_of(w.player) if fid == "chu" else _border(w, fid)
	var pid: String = w.pick(lands)
	w.flags["_enemy_plot"] = w.now()
	var wit := 40.0
	for cid in w.chars_of(fid):
		if not shut(w, cid):
			wit = maxf(wit, float(w.chars[cid]["int"]))
	# 그 땅에서 가장 눈 밝은 사람이 알아채는가
	var eye := ""
	for cid in w.chars_at(pid, w.player):
		if not w.is_lord(cid) and (eye == "" or int(w.chars[cid]["int"]) > int(w.chars[eye]["int"])):
			eye = cid
	var see := 0.35 + ((float(w.chars[eye]["int"]) if eye != "" else 45.0) - wit) / 120.0
	for cid in w.chars_of(w.player):
		if w.chars[cid].skill == "divine":
			see += 0.25
	if not w.old and Rules.has_skill_in(w, w.player, "law"):
		see += 0.10
	if first or w.roll(clampf(see, 0.15, 0.9)):
		if eye == "":
			eye = _sharpest(w)
		w.spy = {"from": fid, "at": pid, "by": eye}
		if not w.old and w.now() < int(w.flags.get("_spy_asked", NEVER)) + SPY_GAP:
			w.say("%s 성벽을 넘던 %s의 첩자를 %s 잡아 베었다. (꾀 하나를 막았다)" % [w.pname(pid), w.fname(fid), World.i_ga(w.cname(eye) if eye != "" else "파수꾼")], "luck")
			w.spy = {}
			return
		w.flags["_spy_asked"] = w.now()
		Events.fire(w, Events.find(w, "spy_caught"))
		return
	_enemy_works(w, fid, pid)


static func _enemy_works(w: World, fid: String, pid: String) -> void:
	var p: Dictionary = w.provs[pid]
	if not w.old and (Rules.gov_way(w, pid) == "곧음" or Rules.skill_at(w, pid, "chivalry")):
		var g := Rules.valid_governor(w, pid)
		w.say("%s의 첩자가 %s에 들었으나 %s 두려워 그냥 돌아갔다." % [w.fname(fid), w.pname(pid), World.eul(w.cname(g)) if Rules.gov_way(w, pid) == "곧음" else "의협을"], "luck")
		return
	var weak := ""
	for cid in (w.chars_of(w.player) if fid == "chu" else w.chars_at(pid, w.player)):
		var c: Dictionary = w.chars[cid]
		if w.is_lord(cid) or World.steadfast(c) or int(c.loyalty) >= 90:
			continue
		if weak == "" or int(c.loyalty) < int(w.chars[weak].loyalty):
			weak = cid
	var kind: String = w.pick(["rumor", "arson"] + (["discord", "discord"] if weak != "" else []))
	match kind:
		"rumor":
			var d := w.rand_i(6, 12)
			p.support = maxf(0.0, float(p.support) - d)
			w.say("%s의 첩자가 %s에 헛소문을 퍼뜨렸다. (민심 −%d)" % [w.fname(fid), w.pname(pid), d], "omen")
		"arson":
			var n := mini(w.grain(), w.rand_i(8, 20) * 100)
			w.factions[w.player].grain = w.grain() - n
			w.say("%s의 첩자가 %s 곳집에 불을 놓았다. (곡식 −%s)" % [w.fname(fid), w.pname(pid), Rules.fmt(n)], "omen")
		"discord":
			var d := w.rand_i(6, 12)
			w.chars[weak].loyalty = maxi(0, int(w.chars[weak].loyalty) - d)
			w.say("%s의 첩자가 %s 흔들었다. (충성 −%d → %d)" % [w.fname(fid), World.eul(w.cname(weak)), d, int(w.chars[weak].loyalty)], "omen")


static func _border(w: World, fid: String) -> Array:
	var out := []
	for pid in w.provs_of(w.player):
		for q in w.neighbors(pid):
			if w.owner(q) == fid:
				out.append(pid)
				break
	return out


static func _sharpest(w: World) -> String:
	var best := ""
	for cid in w.chars_of(w.player):
		if not w.is_lord(cid) and (best == "" or int(w.chars[cid]["int"]) > int(w.chars[best]["int"])):
			best = cid
	return best


## 잡은 첩자를 어떻게 하는가(사건 「첩자를 잡다」의 고르기)
static func spy_choice(w: World, how: String) -> void:
	var fid: String = w.spy.get("from", "")
	if fid == "":
		return
	var name := w.fname(fid)
	match how:
		"kill":
			for cid in w.chars_of(w.player):
				w.chars[cid].loyalty = mini(100, int(w.chars[cid].loyalty) + 3)
			w.say("첩자의 목을 성문에 걸었다. 군중이 숙연해졌다. (모든 장수의 충성 +3)", "good")
		"lie":
			w.flags["_lie_" + fid] = w.now() + LIE_MONTHS
			w.say("첩자는 거짓 소식을 품고 돌아갔다. %s 두 달 동안 군사를 움직이지 않는다." % World.eun(name), "good")
		"turn":
			w.agents[fid] = w.now() + AGENT_MONTHS
			w.say("첩자에게 상을 주고 우리 사람으로 만들었다. 여섯 달 동안 %s 노리는 계략이 크게 잘 되고, 「반간」의 값이 절반이다." % World.eul(name), "good")
	w.spy = {}
