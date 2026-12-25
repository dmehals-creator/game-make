extends Node
## 책사의 꾀: 지략 높은 동료는 칼 대신 깃발을 들고 싸움터를 읽는다. 늘 지금 가장 알맞은 꾀 하나를 쥐고 있다가
## (동료 카드와 노리는 부대 위의 도장) 부르면(Z · X · C) 쓴다. 이름과 저마다의 책은 data/skills.json(_꾀 · book · own).
## 적에게도 지략 높은 장수가 있으면 우리 부대에 꾀를 걸어 온다: 곁의 책사가 알아채면 헛수고가 되고,
## 못 알아채도 그 부대에 다시 명령하면(또는 영웅이 달려가면) 풀린다.

const Army = preload("res://src/battle/army.gd")
const Crowd = preload("res://src/battle/crowd.gd")
const Mind = preload("res://src/battle/mind.gd")
const Companion = preload("res://src/battle/companion.gd")
const Battlefield = preload("res://src/battle/battlefield.gd")

const FAR := 45.0              # 꾀가 닿는 거리(영웅에게서)
const TALK_FAR := 34.0
const FEUD_GAP := 30.0         # 이만큼 안에 나란히 있는 두 부대라야 이간이 먹힌다
const STAY := 0.4              # 쥔 꾀는 이만큼 더 나아야 바꾼다(카드가 깜박거리지 않게)
const AGAIN := 0.9             # 방금 쓴 꾀는 한동안 덜 고른다(같은 꾀에 두 번 속지 않는다)
const AGAIN_SEC := 70.0
const DRILL_SEC := 14.0
const FOE_WIT := 70.0          # 적장의 지략이 이만은 되어야 꾀를 걸어 온다
const FOE_EVERY := [64.0, 48.0, 38.0]
const FOE_SEC := {"order": 8.0, "word": 7.0}

var war = null
var battle = null
var crowd = null
var army = null
var now := {}                  # 책사 → 쥐고 있는 꾀 {id, u, v, score, officer}
var used := {}                 # 책사 → {꾀: 마지막으로 쓴 때}
var deeds := {}                # 책사 → {꾀: 몇 번}
var undone := {}               # 책사 → 꾀로 없앤 적의 수(저희끼리 쓰러짐 + 우리 편이 됨)
var broke := {}                # 책사 → 꾀에 걸린 채(또는 풀린 바로 뒤에) 무너진 적 부대의 수
var _prey: Array = []          # 꾀에 걸었던 부대 [{u, who, t}]
var pressed := 0               # 협공으로 흔든, 꾀에 걸린 부대의 수(시험용)
var feuds: Array = []          # [{u, v, t, who, base}]
var forged: Array = []         # 거짓 명령에 속은 적 부대 [{u, t, wit}]
var hushed: Array = []         # 말에 발이 묶인 적 부대 [{u}]
var drill_t := 0.0
var foe_id := ""
var foe_name := ""
var foe_wit := 0.0
var foe_t := 34.0
var tricked: Array = []        # 적의 꾀에 걸린 우리 부대 [{u, kind, t}]
var _look := 0.0
var log: Array = []            # 이루어진 꾀 [{id, who, t}] — 시험과 사진이 본다
var foe_log: Array = []        # 적이 건 꾀 [{kind, t, ok}]


func setup(w) -> void:
	war = w
	battle = w.battle
	crowd = w.crowd
	army = w.army
	army.unit_broken.connect(_on_broken)
	var cfg: Dictionary = battle.cfg
	if battle.story == null and float(cfg.get("them_wit", 0.0)) >= FOE_WIT:
		foe_id = String(cfg.get("them_wit_id", ""))
		foe_name = String(cfg.get("them_wit_name", ""))
		foe_wit = float(cfg.them_wit)


## 책사가 여기서 꾀를 쓰는가(부대 싸움에서만. 정형의 연습 싸움은 옛 필살기 그대로)
func on(a) -> bool:
	return not Array(a.skill.get("book", [])).is_empty()


static func info(id: String) -> Dictionary:
	return Companion.table().get("_꾀", {}).get(id, {})


## 카드와 붓글씨에 쓰는 이름: 그 사람의 간판 꾀는 고사에서 온 이름으로 부른다(장량의 운주유악, 진평의 반간계 …)
static func title(a, id: String) -> String:
	return String(a.skill.get("name", "")) if id == String(a.skill.get("own", "")) else String(info(id).get("name", ""))


static func hanja(a, id: String) -> String:
	return String(a.skill.get("hanja", "")) if id == String(a.skill.get("own", "")) else String(info(id).get("hanja", ""))


func voice_key(a, id: String) -> String:
	return "skill" if id == String(a.skill.get("own", "")) else "w_" + id


# ---------- 매 프레임 ----------
func tick(delta: float) -> void:
	_feud_tick(delta)
	_forge_tick(delta)
	_hush_tick()
	if drill_t > 0.0:
		drill_t -= delta
		if drill_t <= 0.0:
			army.drilled = 1.0
	if army.over:
		now.clear()
		return
	_trick_tick(delta)
	_foe_tick(delta)
	_look -= delta
	if _look <= 0.0:
		_look = 0.3
		for a in battle.allies:
			if on(a):
				now[a.cid] = _best(a) if a.up() else {}


func pick(a) -> Dictionary:
	return now.get(a.cid, {})


## 지금 부를 수 있는가
func ready(a) -> bool:
	return not pick(a).is_empty()


## 카드 아래 한 줄: 무엇을 노리는가
func aim_text(a) -> String:
	var w := pick(a)
	if w.is_empty():
		return "싸움터를 살피는 중"
	match String(w.id):
		"see":
			return "적의 작전을 꿰뚫었다"
		"cut":
			return "뒤에 올 적 — %s" % String(w.name)
		"feud":
			return "%s ↔ %s" % [w.u.name, w.v.name]
		"strike":
			return "적장 %s" % battle.cfg.get("them_leader", "") if w.get("officer", false) else "%s의 장수" % w.u.name
		"supply":
			return "체력과 새 병사 마흔"
		"drill":
			return "온 군대의 줄을 세운다"
		"freeze":
			return "둘레의 적 %d명" % int(w.get("n", 0))
	return String(w.u.name)


## 이 책사가 쓴 꾀: "이간 2번 · 간파 1번"
func deeds_text(a) -> String:
	var d: Dictionary = deeds.get(a.cid, {})
	var ks: Array = d.keys()
	ks.sort_custom(func(x, y): return d[x] > d[y])
	return " · ".join(PackedStringArray(ks.map(func(x): return "%s %d번" % [title(a, x), d[x]])))


## 꾀에 걸린 부대가 곧 무너지면 그 책사의 공이다
const CREDIT_SEC := 26.0

func _on_broken(u) -> void:
	for k in _prey:
		if k.u == u and war.clock - float(k.t) < CREDIT_SEC:
			broke[k.who] = int(broke.get(k.who, 0)) + 1
			break
	_prey = _prey.filter(func(x): return x.u != u)


## 이 부대가 이미 꾀에 걸려 있나(깃발이 오르기 직전인 것도: 두 책사가 같은 부대에 겹쳐 쓰지 않게)
func caught(u) -> bool:
	return u.feud != null or u.frozen > 0.0 or forged.any(func(f): return f.u == u) or _prey.any(func(k): return k.u == u and war.clock - float(k.t) < 1.6)


# ---------- 알맞은 꾀 고르기 ----------
func _foes(least: int) -> Array:
	var list: Array = army.alive_units(1).filter(func(u): return u.men >= least and not caught(u))
	if battle.story != null:
		for u in battle.story.posts():
			list.erase(u)
	return list


func _best(a) -> Dictionary:
	var cur := pick(a)
	var best := {}
	for id in a.skill.get("book", []):
		var s := _weigh(String(id), a)
		if s.is_empty():
			continue
		if id == String(a.skill.get("own", "")):
			s.score += 0.15
		if not cur.is_empty() and cur.id == id and cur.get("u") == s.get("u"):
			s.score += STAY
		var last := float(used.get(a.cid, {}).get(id, -999.0))
		if war.clock - last < AGAIN_SEC:
			s.score -= AGAIN
		var off := _taken(a, s)
		if off > 5.0:
			continue
		s.score -= off
		if best.is_empty() or s.score > best.score:
			best = s
	return best


## 책사가 둘이면 서로 다른 꾀를 쥔다: 앞사람이 쥔 것과 같은 꾀나 같은 부대는 덜 고른다
func _taken(a, s: Dictionary) -> float:
	var off := 0.0
	# 간파는 한 사람이면 넉넉하다: 기운이 찬 사람이, 둘 다 같으면 앞사람이 맡는다
	if s.id == "see":
		var who: Array = battle.allies.filter(func(b): return on(b) and b.up() and "see" in b.skill.get("book", []))
		var full: Array = who.filter(func(b): return b.can_skill())
		return 0.0 if (full if not full.is_empty() else who)[0] == a else 9.0
	for b in battle.allies:
		if b == a:
			break
		if not on(b) or not b.up():
			continue
		var w := pick(b)
		if w.is_empty():
			continue
		if w.id == s.id:
			off += 1.3
		for k in ["u", "v"]:
			if w.has(k) and (w[k] == s.get("u") or w[k] == s.get("v")):
				off += 0.5
	return off


## 이 꾀를 지금 쓰면 얼마나 좋은가. 쓸 데가 없으면 {}
func _weigh(id: String, a) -> Dictionary:
	var h: Vector2 = battle.hero.pos2()
	match id:
		"see":
			var p: Dictionary = war.mind.plan
			if p.is_empty() or (p.go and float(p.t) > Mind.WARN + 4.0) or p.has("sprung") or war.clock - float(p.get("seen", -99.0)) < 2.5:
				return {}
			for u in p.units:
				if not u.broken:
					return {"id": id, "score": 3.0, "u": u}
			return {}
		"cut":
			# 아직 먼지도 일지 않은 뒷물결이 있어야 한다. 곧 올수록, 많이 올수록 급하다
			if war.waves.is_empty() or war.waves[0].warned or war.waves[0].has("cut"):
				return {}
			var men := 0
			for q in war.waves[0].units:
				men += int(q[2])
			return {"id": id, "score": 1.1 + men / 110.0 + clampf((40.0 - float(war.waves[0].t)) / 40.0, 0.0, 0.8), "name": war.waves[0].name}
		"forge":
			return _top(id, _foes(12).filter(func(u): return u.kind != Army.CAV and u.order != Army.BACK), h, FAR)
		"feud":
			var list := _foes(14).filter(func(u): return u.kind != Army.CAV)
			var best := {}
			for i in list.size():
				for k in range(i + 1, list.size()):
					var u = list[i]
					var v = list[k]
					var gap: float = u.pos.distance_to(v.pos)
					var d: float = minf(u.pos.distance_to(h), v.pos.distance_to(h))
					if gap > FEUD_GAP or d > FAR or Battlefield.parted(u.pos, v.pos):
						continue
					# 성한 부대끼리일수록, 아직 우리와 뒤엉키지 않았을수록 저희끼리 크게 다친다
					var s: float = 1.7 - gap / FEUD_GAP + minf(u.men, v.men) / 60.0 + minf(u.morale, v.morale) / 160.0 - d / 90.0 - 0.5 * maxf(u.engaged, v.engaged)
					if best.is_empty() or s > best.score:
						best = {"id": id, "score": s, "u": u, "v": v}
			return best
		"yield":
			return _top(id, _foes(8).filter(func(u): return _weak(u) > 0.0), h, FAR)
		"talk":
			return _top(id, _foes(10), h, TALK_FAR)
		"strike":
			var of = battle.officer
			if of != null and not of.dead and of.pos2().distance_to(h) < FAR and of.hp > 8.0:
				return {"id": id, "score": 1.6 + (0.6 if of.pos2().distance_to(h) < 20.0 else 0.0), "officer": true}
			return _top(id, _foes(10), h, FAR)
		"supply":
			return {"id": id, "score": 1.0}
		"drill":
			return {"id": id, "score": 1.0}
		"freeze":
			var n: int = crowd.query(h, 11.0 + 5.0 * a.wit, 1).size()
			return {"id": id, "score": 0.9 + n / 30.0, "n": n} if n >= 8 else {}
	return {}


func _top(id: String, list: Array, h: Vector2, far: float) -> Dictionary:
	var best := {}
	for u in list:
		if u.pos.distance_to(h) > far:
			continue
		var s := _worth(id, u, u.pos.distance_to(h))
		if best.is_empty() or s > best.score:
			best = {"id": id, "score": s, "u": u}
	return best


## 이 꾀를 이 부대에 걸면 얼마나 좋은가(d = 영웅에게서의 거리)
func _worth(id: String, u, d: float) -> float:
	match id:
		"forge":
			# 우리와 맞붙은 부대 · 언덕을 쥔 부대 · 쇠뇌대가 등을 보이면 가장 아프다
			return 1.0 + (0.7 if u.engaged > 0.15 else 0.0) + (0.5 if army.on_hill(u.pos) else 0.0) + (0.4 if u.kind == Army.BOW else 0.0) + u.men / 120.0 - d / 60.0
		"yield":
			return 1.5 + _weak(u) * 1.2 + u.men / 60.0
		"talk":
			return 1.0 + (0.3 if u.order in [Army.ATTACK, Army.CHARGE, Army.HUNT] else 0.0) + (0.3 if u.kind == Army.CAV else 0.0) + u.men / 100.0 - d / 60.0
		"strike":
			return 1.0 + (0.5 if u.captain >= 0 else 0.0) + u.men / 100.0 - d / 70.0
	return 1.0


## 항복할 만큼 흔들렸나(0 아래면 아직 아니다)
func _weak(u) -> float:
	var w := maxf((0.64 - float(u.men) / maxf(1.0, u.men0)) / 0.4, (46.0 - u.morale) / 30.0)
	return maxf(w, 0.35) if u.open > 0.0 and u.morale < 62.0 else w


# ---------- 지휘 화면에서 골라 쓰기 ----------
const AT_UNIT := ["forge", "feud", "yield", "talk", "strike"]        # 노릴 적 부대를 고르는 꾀. 나머지는 고를 것이 없다


## 이 꾀를 이 부대에 쓸 수 있는가(u가 없으면 가장 알맞은 곳). 쓸 수 있으면 pick과 같은 꼴, 없으면 {"no": 까닭}
func on_unit(a, id: String, u = null) -> Dictionary:
	if u == null or not id in AT_UNIT:
		var w := _weigh(id, a)
		if not w.is_empty():
			return w
		return {"no": {"see": "적이 벌이려는 작전이 없다", "freeze": "둘레에 적이 적다 — 적진 가까이에서 쓴다", "yield": "아직 흔들린 부대가 없다",
			"feud": "가까이 나란히 선 두 부대가 없다"}.get(id, "가까운 적 부대가 없다")}
	if u.broken:
		return {"no": "이미 무너진 부대다"}
	if caught(u):
		return {"no": "이미 꾀에 걸려 있다"}
	if battle.story != null and u in battle.story.posts():
		return {"no": "제자리를 지키는 부대라 속지 않는다"}
	var h: Vector2 = battle.hero.pos2()
	var d: float = u.pos.distance_to(h)
	var far := {"no": "너무 멀다 — %s 더 다가가야 한다" % World.i_ga(battle.hero.info.name)}
	if d > (TALK_FAR if id == "talk" else (FAR + FEUD_GAP if id == "feud" else FAR)):
		return far
	match id:
		"forge":
			if u.kind == Army.CAV:
				return {"no": "기병은 전령보다 빠르다 — 보병이나 쇠뇌에"}
			if u.order == Army.BACK:
				return {"no": "이미 물러나고 있다"}
			if u.men < 12:
				return {"no": "남은 병사가 너무 적다"}
		"feud":
			if u.kind == Army.CAV:
				return {"no": "말 위에서는 귀엣말이 닿지 않는다 — 보병이나 쇠뇌에"}
			var best := {}
			var out := false          # 짝은 있는데 둘 다 멀다
			for v in _foes(14):
				if v == u or v.kind == Army.CAV or v.pos.distance_to(u.pos) > FEUD_GAP or Battlefield.parted(u.pos, v.pos):
					continue
				if minf(d, v.pos.distance_to(h)) > FAR:
					out = true
					continue
				var s: float = 1.7 - v.pos.distance_to(u.pos) / FEUD_GAP + v.men / 60.0
				if best.is_empty() or s > best.score:
					best = {"id": id, "score": s, "u": u, "v": v}
			return best if not best.is_empty() else (far if out else {"no": "곁에 의심할 만한 다른 부대가 없다"})
		"yield":
			if _weak(u) <= 0.0:
				return {"no": "아직 싸울 마음이 단단하다 — 더 흔들어야 한다"}
	return {"id": id, "score": _worth(id, u, d), "u": u}


## 쓰면 어떻게 되는가: 지휘 화면의 한마디
func foretell(a, w: Dictionary) -> String:
	match String(w.id):
		"see":
			return "벌이려던 작전이 깨지고, 나선 부대가 얼어붙는다"
		"cut":
			return "적의 %s %d초 늦게, 줄어든 채 온다" % [World.i_ga(String(w.name)), int(CUT_SEC * a.wit)]
		"forge":
			var tail := " — 언덕을 비운다" if army.on_hill(w.u.pos) else (" — 맞붙은 우리 부대에 등을 보인다" if w.u.engaged > 0.15 else " — 그 등을 친다")
			return "%d초 동안 등을 보이고 물러난다%s" % [int(9.0 + 2.0 * a.wit), tail]
		"feud":
			return "%s %d초 동안 서로 싸운다" % [World.wa(w.v.name), int(9.0 + 3.0 * a.wit)]
		"yield":
			return "병사 %d명이 우리 편이 된다" % w.u.men
		"talk":
			return "%d초 동안 발이 묶인다" % int(7.0 + 3.0 * a.wit)
		"strike":
			return "적장 %s 크게 다친다" % World.i_ga(battle.cfg.get("them_leader", "")) if w.get("officer", false) else "부대장을 잃고 흔들린다"
		"supply":
			return "영웅의 체력이 차고 새 병사 마흔이 온다"
		"drill":
			return "흐트러진 줄이 모두 서고 %d초 동안 덜 다친다" % int(DRILL_SEC)
		"freeze":
			return "둘레의 적 %d명이 얼어붙는다" % int(w.get("n", 0))
	return ""


## 고른 꾀를 쥐여 준다(이어서 battle.call_ally가 부른다)
func grasp(a, w: Dictionary) -> void:
	now[a.cid] = w


# ---------- 꾀 쓰기 ----------
## 동료가 필살기 단추에 답했다: 이 순간의 꾀를 굳힌다(battle.call_ally)
func take(a) -> Dictionary:
	var w := pick(a).duplicate()
	if w.is_empty():
		return w
	if _press_on == a.cid:
		_press_on = ""
	if not used.has(a.cid):
		used[a.cid] = {}
		deeds[a.cid] = {}
	used[a.cid][w.id] = war.clock
	if w.id == "see" and not war.mind.plan.is_empty():
		war.mind.plan["seen"] = war.clock
	for k in ["u", "v"]:
		if w.has(k):
			_prey.append({"u": w[k], "who": a.cid, "t": war.clock})
	deeds[a.cid][w.id] = int(deeds[a.cid].get(w.id, 0)) + 1
	war.stats["wits"] = int(war.stats.get("wits", 0)) + 1
	now[a.cid] = {}
	return w


## 깃발을 쳐드는 순간: 꾀가 이루어진다
func land(a, w: Dictionary) -> void:
	if w.is_empty():
		return
	# 부르는 사이에 노리던 부대가 무너졌으면 같은 꾀를 다른 부대에게
	if (w.has("u") and w.u.broken) or (w.has("v") and w.v.broken) or (w.get("officer", false) and (battle.officer == null or battle.officer.dead)):
		var again := _weigh(String(w.id), a)
		if again.is_empty():
			battle.hud.pop("꾀를 쓸 새도 없이 무너졌다", true)
			a.gauge = 60.0
			return
		w = again
	log.append({"id": String(w.id), "who": a.cid, "t": battle.time})
	war.chance_cd = minf(war.chance_cd, 0.8)      # 꾀가 연 틈은 곧바로 짚어 준다
	match String(w.id):
		"see":
			_see(a)
		"cut":
			_cut(a)
		"forge":
			_forge(a, w.u)
		"feud":
			_feud(a, w.u, w.v)
		"yield":
			_yield(a, w.u)
		"talk":
			_talk(a, w.u)
		"strike":
			_strike(a, w)
		"supply":
			battle.ally_rally(a)
		"drill":
			_drill(a)
		"freeze":
			battle.ally_plan(a, 11.0 + 5.0 * a.wit)
	if _press_on == a.cid:
		_press(a.cid)


# ---------- 협공 ----------
## 책사의 꾀에 영웅의 필살기를 이으면(battle._duo) 꾀에 걸린 부대가 어디에 있든 통째로 흔들린다
const PRESS_SEC := 5.0          # 꾀에 건 지 이만큼 안
const PRESS := 26.0             # 꺾이는 사기. 영웅 곁이면 협공 자체로도 흔들리니 반만
var _press_on := ""             # 깃발이 아직 오르지 않았다(영웅이 먼저였다): 꾀가 이루어지는 순간에

func press(who: String) -> void:
	for a in battle.allies:
		if a.cid == who and on(a):
			Game.learned("duo_wit")
			if a.state == "skill" and not "go" in a._done:
				_press_on = who
			else:
				_press(who)
			return


func _press(who: String) -> void:
	_press_on = ""
	var hit: Array = []
	for k in _prey:
		if k.who != who or war.clock - float(k.t) > PRESS_SEC or k.u.broken or k.u.team != 1 or k.u in hit:
			continue
		hit.append(k.u)
	for u in hit:
		battle.pair.tug(u, PRESS * (0.5 if u.pos.distance_to(battle.hero.pos2()) < 21.0 else 1.0))
	if hit.is_empty():
		# 부대를 노리는 꾀가 아니었으면(적장 찌르기 · 발 묶기) 가까운 적 하나
		for u in battle.pair.near_foes(1):
			battle.pair.tug(u, PRESS * 0.5)
		return
	pressed += hit.size()
	battle.hud.mark_unit(hit[0])
	battle.hud.note("협공 — 꾀에 걸린 적 %s 통째로 흔들린다" % World.i_ga("·".join(PackedStringArray(hit.map(func(u): return u.name)))), true)


func _mark(u, r: float, red := true) -> void:
	battle.fx.ring(battle.gpos(u.pos, 0.0), r, red, 0.9)


func _see(a) -> void:
	var us: Array = war.mind.foil()
	for u in us:
		_mark(u, 7.0)
		_prey.append({"u": u, "who": a.cid, "t": war.clock})
		u.frozen = maxf(u.frozen, 3.0 + 1.5 * a.wit)
		army.shock(u, 10.0 * a.wit, 110.0, "간파")
	war.drop_plan()
	battle.hero.momentum = minf(100.0, battle.hero.momentum + 20.0)
	battle.hud.stamp_feat("看破", "적의 작전을 꿰뚫었다")
	Game.sfx("gong", -4.0, 1.2)


## 샛길 끊기: 이좌거가 진여에게 바쳤으나 쓰이지 않은 꾀 — "기병 삼만을 빌려 주시면 샛길로 가서 그 짐수레를 끊겠습니다"
const CUT_SEC := 17.0
const CUT_MEN := 0.78
const CUT_MORALE := 16.0
func _cut(a) -> void:
	if war.waves.is_empty() or war.waves[0].has("cut"):
		battle.hud.pop("뒤에 올 적이 없다", false)
		a.gauge = 60.0
		return
	var v: Dictionary = war.waves[0]
	v["cut"] = true
	v.t += CUT_SEC * a.wit
	for q in v.units:
		var keep := int(round(float(q[2]) * CUT_MEN))
		undone[a.cid] = int(undone.get(a.cid, 0)) + int(q[2]) - keep      # 끝내 오지 못한 적도 이 사람의 공
		q[2] = keep
		q[3] = float(q[3]) - CUT_MORALE * a.wit
	for k in 2:
		var at: Vector2 = war._wave_spot(v, k)
		battle.fx.dust(battle.gpos(at.lerp(Vector2.ZERO, 0.12), 0.0), 9.0, 30, 3.0)
	army.add_tide(5.0)
	for u in army.alive_units(1):
		army.shock(u, 3.5 * a.wit, 6.0, "끊긴 뒷길")
	battle.hud.stamp_feat("絶", "샛길을 끊었다 — 적의 %s 늦어진다" % World.i_ga(String(v.name)))
	Game.sfx("roar", -13.0, 0.8)
	Game.sfx("gong", -6.0, 0.9)


func _forge(a, u) -> void:
	var away: Vector2 = (u.pos - battle.hero.pos2()).normalized()
	army.order(u, Army.BACK, u.pos + (away + Vector2(0, -0.8)).normalized() * 26.0, null, "wit")
	war.mind.hold_out(u, true)
	forged.append({"u": u, "t": 9.0 + 2.0 * a.wit, "wit": a.wit})
	_mark(u, 7.0)
	battle.hud.pop("%s 거짓 명령에 물러난다 — 등을 쳐라" % World.i_ga("적 " + u.name), true)
	battle.hud.mark_unit(u)
	Game.sfx("gong", -5.0, 0.95)


func _forge_tick(delta: float) -> void:
	for f in forged.duplicate():
		f.t -= delta
		if f.t > 0.0 and not f.u.broken:
			continue
		forged.erase(f)
		war.mind.hold_out(f.u, false)
		if not f.u.broken:
			army.order(f.u, Army.HOLD, f.u.pos, null, "mind")
			army.shock(f.u, 6.0, 30.0 + 30.0 * f.wit, "가짜 명령")


func _feud(a, u, v) -> void:
	for p in [[u, v], [v, u]]:
		p[0].feud = p[1]
		army.order(p[0], Army.HOLD, p[0].pos, null, "wit")
		war.mind.hold_out(p[0], true)
		for s in p[0].squads:
			crowd.sq_feud[s] = p[1].id
	crowd.feuding += 1
	feuds.append({"u": u, "v": v, "t": 9.0 + 3.0 * a.wit, "a": a, "base": int(crowd.kill_log[1].get("이간", 0))})
	_mark(u, 7.0)
	_mark(v, 7.0)
	battle.hud.pop("적 %s %s 서로 칼을 겨눈다" % [World.wa(u.name), World.i_ga(v.name)], true)
	Game.sfx("officer_shout", -6.0, 0.85)
	Game.sfx("roar", -9.0, 0.9)


func _feud_tick(delta: float) -> void:
	for f in feuds.duplicate():
		f.t -= delta
		if f.t > 0.0 and not f.u.broken and not f.v.broken:
			continue
		feuds.erase(f)
		crowd.feuding -= 1
		for u in [f.u, f.v]:
			u.feud = null
			for s in u.squads:
				crowd.sq_feud[s] = -1
			war.mind.hold_out(u, false)
			if not u.broken:
				army.order(u, Army.HOLD, u.pos, null, "mind")
				army.shock(u, 10.0, 70.0, "이간")
		var n: int = int(crowd.kill_log[1].get("이간", 0)) - int(f.base)
		f.a.kills += n
		undone[f.a.cid] = int(undone.get(f.a.cid, 0)) + n
		if n > 0:
			battle.hud.note("이간 — 적 %d명이 저희끼리 쓰러졌다" % n, true)


func _yield(a, u) -> void:
	var n: int = u.men
	_mark(u, 8.0)
	war.mind.forget(u)
	army.turn_coat(u)
	u.name = "항복한 " + u.name
	undone[a.cid] = int(undone.get(a.cid, 0)) + n
	war.stats["turned"] = int(war.stats.get("turned", 0)) + n
	battle.rebuild_flags()
	battle.hud.stamp_feat("降", "적 %d명이 우리 편이 되었다" % n)
	Game.sfx("roar", -4.0, 1.1)
	Game.sfx("drum", 0.0, 0.8)


func _talk(a, u) -> void:
	u.frozen = 7.0 + 3.0 * a.wit
	for s in u.squads:
		crowd.sq_quiet[s] = 1
	hushed.append({"u": u})
	army.shock(u, 14.0 * a.wit, 0.0, "유세")
	_mark(u, 7.0, false)
	battle.hud.pop("%s 창을 내리고 귀를 기울인다" % World.i_ga("적 " + u.name), true)
	Game.sfx("gong", -6.0, 1.3)


func _hush_tick() -> void:
	for h in hushed.duplicate():
		if h.u.frozen <= 0.0 or h.u.broken:
			hushed.erase(h)
			for s in h.u.squads:
				crowd.sq_quiet[s] = 0


## 옥결을 세 번 들면 칼춤꾼이 뛰어든다: 적장이 앞에 있으면 적장을, 아니면 그 부대의 장수를 찌른다
func _strike(a, w: Dictionary) -> void:
	Game.sfx("swing", -4.0, 1.3)
	if w.get("officer", false):
		var of = battle.officer
		of.hurt(minf(34.0 + 14.0 * a.wit, maxf(0.0, of.hp - 1.0)), true)
		of.stagger = maxf(of.stagger, 2.6)
		battle.fx.ring(battle.gpos(of.pos2(), 0.0), 5.0, true, 0.8)
		battle.hud.pop("칼춤꾼이 적장을 찔렀다 — 지금 몰아쳐라", true)
		Game.sfx("hit_heavy", -2.0)
		return
	var u = w.u
	_mark(u, 6.0)
	if u.captain >= 0 and crowd.alive(u.captain):
		crowd.killer = "동료"
		a.kills += 1
		crowd.damage(u.captain, 9999.0, Vector2(0, -1), 2.0, 0.0, false)
	army.shock(u, 10.0, 70.0, "옥결의 신호")
	battle.hud.pop("%s 장수를 잃고 흔들린다" % World.i_ga("적 " + u.name), true)
	Game.sfx("hit_heavy", -4.0)


func _drill(a) -> void:
	drill_t = DRILL_SEC
	army.drilled = 1.0 + 0.27 * a.wit
	for u in army.alive_units(0):
		for s in u.squads:
			if crowd.sq_mode[s] != Crowd.M_ROUT:
				crowd.sq_open[s] = 0.0
				crowd.sq_coh[s] = 100.0
		army.cheer(u, 16.0)
		_mark(u, 5.0, false)
	battle.hud.pop("흐트러진 줄이 모두 반듯이 섰다", true)
	Game.sfx("drum", 0.0, 0.9)
	Game.sfx("roar", -7.0, 1.05)


# ---------- 적의 꾀 ----------
func our_wit() -> float:
	var best := 0.0
	for a in battle.allies:
		if on(a) and a.up():
			best = maxf(best, a.brain)
	return best


func our_wise():
	var best = null
	for a in battle.allies:
		if on(a) and a.up() and (best == null or a.brain > best.brain):
			best = a
	return best


## 곁의 책사가 적의 꾀를 알아챌 확률
func guard_odds() -> float:
	var us := our_wit()
	return clampf(0.35 + (us - foe_wit) / 60.0, 0.15, 0.9) if us > 0.0 else 0.0


func _foe_tick(delta: float) -> void:
	if foe_id == "" or battle.phase != "hold":
		return
	foe_t -= delta
	if foe_t > 0.0:
		return
	if not war.mind.plan.is_empty() or not war.plan_now.is_empty() or battle.cine_cam or not tricked.is_empty() or war.grand.showing() or war.grand.foe_waits():
		foe_t = 4.0
		return
	var list: Array = army.alive_units(0).filter(func(u): return u.men >= 12 and u.order_t > 6.0 and u.open <= 0.0 and u.frozen <= 0.0 and u.order != Army.BACK and u.kind != Army.CAV)
	if list.size() < 2:
		foe_t = 6.0
		return
	var lv := clampi(int(Game.settings.difficulty), 0, 2)
	foe_t = float(FOE_EVERY[lv]) * randf_range(0.85, 1.2) * (1.15 - (foe_wit - FOE_WIT) / 90.0)
	# 맞붙어 싸우는 부대를 고른다: 물러나면 가장 아픈 곳
	list.sort_custom(func(x, y): return x.engaged > y.engaged)
	var u = list[0] if randf() < 0.65 else list[randi() % list.size()]
	var kind := "order" if u.engaged > 0.1 or randf() < 0.5 else "word"
	war.stats["foe_wits"] = int(war.stats.get("foe_wits", 0)) + 1
	var wise = our_wise()
	if wise != null and randf() < guard_odds():
		war.stats["guarded"] = int(war.stats.get("guarded", 0)) + 1
		foe_log.append({"kind": kind, "t": battle.time, "ok": false})
		wise.gauge = minf(100.0, wise.gauge + 20.0)
		battle.say(wise.cid, "w_guard", 4)
		war.show_plan("%s 거짓 명령을 알아챘다" % World.i_ga(wise.title) if kind == "order" else "%s 헛소문을 가라앉혔다" % World.i_ga(wise.title),
			"%s 흔들리지 않는다" % World.eun("우리 " + u.name), 4.5, wise.cid)
		Game.sfx("gong", -8.0, 1.35)
		return
	foe_log.append({"kind": kind, "t": battle.time, "ok": true})
	tricked.append({"u": u, "kind": kind, "t": float(FOE_SEC[kind])})
	if kind == "order":
		army.order(u, Army.BACK, u.pos + Vector2(0, 22.0), null, "trick")
		war.show_plan("%s의 거짓 전령 — 우리 %s 물러난다" % [foe_name, World.i_ga(u.name)], "%s에게 다시 명령하면 바로잡는다" % u.name, float(FOE_SEC[kind]), foe_id)
	else:
		u.frozen = float(FOE_SEC[kind])
		army.shock(u, 9.0, 0.0, "헛소문")
		war.show_plan("%s의 헛소문 — 우리 %s 머뭇거린다" % [foe_name, World.i_ga(u.name)], "다시 명령하거나 곁으로 달려가라", float(FOE_SEC[kind]), foe_id)
	battle.hud.mark_unit(u)
	Game.sfx("drum", -3.0, 0.7)
	Game.sfx("officer_shout", -10.0, 0.8)


## 걸린 꾀를 푸는 길: 다시 명령하기(E로 틈을 치게 하는 것도), 헛소문은 영웅이 곁에 가기만 해도
func _trick_tick(delta: float) -> void:
	for k in tricked.duplicate():
		var u = k.u
		k.t -= delta
		if u.broken:
			tricked.erase(k)
			continue
		var told: bool = u.by != "trick" if k.kind == "order" else (u.by == "player" and u.order_t < 0.4)
		if not told and k.kind == "word":
			told = battle.hero.pos2().distance_to(u.pos) < 12.0 and float(FOE_SEC.word) - k.t > 0.8
		if told:
			tricked.erase(k)
			u.frozen = 0.0
			army.cheer(u, 6.0)
			war.stats["righted"] = int(war.stats.get("righted", 0)) + 1
			Game.learned("trick")
			war.plan_now = {}
			battle.hud.note("%s 바로잡았다" % World.eul("우리 " + u.name), true)
			Game.sfx("drum", -4.0, 1.3)
		elif k.t <= 0.0:
			tricked.erase(k)
			if k.kind == "order":
				army.order(u, Army.HOLD, u.pos, null, "auto")
