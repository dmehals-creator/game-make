## 책사의 귀띔(12/29 운영자: "책사가 지정되면 내가 하는 행동에 대한 조언을 해줘"). 책사 자리(court.gd)가 차 있을 때만 말한다.
## - plan: 이번 달에 할 만한 일 셋(누르면 그대로 하거나, 알맞게 채운 창이 열린다 — 누르는 수가 는다가 아니라 준다)
## - on: 지금 연 창 · 고른 땅에 대한 한마디
## 지략이 밝을수록 깊이 본다: 누구나 뻔한 것 → KEEN 더 나은 수를 셈해서 → DEEP 보이지 않는 것(적의 대계 · 떠날 마음 · 숨은 사람).
## 게임의 주사위(w.rng)는 건드리지 않는다. 화면을 부르지 않는다(시험이 --script로 돌린다).
class_name Advice
extends RefCounted

const KEEN := 72
const DEEP := 88

## 말머리: 사람마다 하나씩 골라 쓴다. 원전의 말버릇에서(장량이 젓가락으로 셈한 일, 이좌거의 "천 번에 한 번" …)
const OPEN := {
	"zhangliang": ["젓가락을 빌려 셈해 보겠습니다.", "급히 정하실 일이 아닙니다.", "형세가 이러합니다."],
	"chenping": ["다른 길도 있습니다.", "드러내 놓고 할 말은 아닙니다만.", "사람의 마음부터 보시지요."],
	"liyiji": ["이 늙은이가 한마디 하겠소.", "술 한 잔 드시며 들으시지요.", "미친 선비의 말이라 여기셔도 좋습니다."],
	"xiaohe": ["장부를 펴 보니 이렇습니다.", "살림을 먼저 보아야 합니다.", "창고의 셈은 속이지 못합니다."],
	"lujia": ["말 위에서만 다스릴 수는 없습니다.", "옛일에 비추어 보면 이렇습니다."],
	"suihe": ["제가 다녀와 본 바로는 이렇습니다.", "말 한마디가 군사 오만과 같습니다."],
	"shusuntong": ["나아갈 때와 지킬 때가 다릅니다.", "차례를 세워 말씀드리겠습니다."],
	"kuaitong": ["천하의 형세를 말씀드리겠습니다.", "때는 얻기 어렵고 잃기 쉽습니다."],
	"lizuoche": ["지혜로운 이도 천 번에 한 번은 잘못 봅니다만.", "싸움에 진 장수의 말이라도 들어 주신다면."],
	"hanxin": ["병법으로 보면 이렇습니다.", "지형과 군사를 먼저 보았습니다."],
	"zhanger": ["조나라에서 겪은 바로는 이렇습니다."],
	"caoshen": ["제가 본 대로 말씀드리지요."],
	"fankuai": ["머리 쓰는 일은 모르겠습니다만.", "어려운 말은 빼고 하겠습니다."],
}
const OPEN_WISE := ["제 생각은 이렇습니다.", "한 말씀 올리겠습니다."]
const OPEN_ARMS := ["저는 본 대로만 말합니다.", "칼 쓰는 사람의 셈입니다만."]

static var _key := 0
static var _memo: Array = []


static func who(w: World) -> String:
	return Court.holder(w, "advisor")


static func wit(w: World) -> int:
	var cid := who(w)
	return int(w.chars[cid]["int"]) if cid != "" else 0


static func opening(w: World, salt: String) -> String:
	var cid := who(w)
	if cid == "":
		return ""
	var list: Array = OPEN.get(cid, OPEN_WISE if int(w.chars[cid]["int"]) >= 60 else OPEN_ARMS)
	return list[absi(hash([w.now(), salt])) % list.size()]


## 책사가 목소리로 하는 첫마디: 맨 위의 귀띔이 어떤 갈래인가로 고른다. [사람, 대사 이름](녹음이 없는 책사면 [])
static func word(w: World) -> Array:
	var cid := who(w)
	if cid == "" or w.ended != "":
		return []
	var list := plan(w)
	var key := "a_calm" if list.is_empty() else String({"aim": "a_strike"}.get(list[0].kind, "a_" + String(list[0].kind)))
	return [cid, key] if Game.voice_text(cid, key) != "" else []


static func _pc(p: float) -> String:
	return "%d%%" % roundi(p * 100.0)


# ---------- 이번 달에 할 만한 일 ----------
## [{s 점수, text 할 일, why 까닭, label 단추, do 할 것}, ...] 점수가 높은 셋. 할 것(do)은 run()이 하거나 화면이 창을 연다
static func plan(w: World) -> Array:
	if who(w) == "" or w.ended != "":
		return []
	var k := _hash(w)
	if k == _key:
		return _memo
	var out: Array = []
	_aim(w, out)
	_guard(w, out)
	_people(w, out)
	_hearts(w, out)
	_house(w, out)
	_strike(w, out)
	_ploy(w, out)
	_look(w, out)
	var free := w.orders_left <= 0
	out = out.filter(func(x): return not free or not x.get("cost", true))
	# 책사마다 먼저 보는 것이 다르다
	var lean: String = {"divine": "", "discord": "ploy", "persuade": "people", "supply": "house", "scholar": "house", "lord": "", "many": "strike", "charge": "strike", "cavalry": "strike"}.get(w.chars[who(w)].skill, "")
	for x in out:
		if x.kind == lean:
			x.s += 12.0
	out.sort_custom(func(a, b): return a.s > b.s)
	# 같은 갈래가 셋을 다 차지하지 않게 둘까지만
	var top: Array = []
	for x in out:
		if top.size() < 3 and top.filter(func(y): return y.kind == x.kind).size() < 2:
			top.append(x)
	_key = k
	_memo = top
	return top


static func _hash(w: World) -> int:
	var t := [w.rng.seed, w.start_id, w.now(), w.orders_left, w.gold(), w.grain(), w.posts, w.schemes.size(), w.queue.size(), w.act, w.player, w.omens.size()]
	for pid in w.provs:
		var p: Dictionary = w.provs[pid]
		t.append_array([p.owner, p.troops, int(p.support), p.builds.size(), p.project.size(), p.get("auto", false)])
	for cid in w.chars:
		var c: Dictionary = w.chars[cid]
		t.append_array([c.status, c.faction, c.at, c.acted, c.loyalty])
	return hash(t)


static func _add(out: Array, kind: String, s: float, text: String, why: String, label: String, act: Dictionary, cost: bool = true) -> void:
	out.append({"kind": kind, "s": s, "text": text, "why": why, "label": label, "do": act, "cost": cost})


## 잃으면 이야기가 끝나는 땅인가(남정 · 역양 · 낙양 …)
static func vital(w: World, pid: String) -> bool:
	return pid in w.rule("lose", {}).get("not_owns", [])


## 이 땅에 남겨 두어야 할 군사: 지킬 만큼 + 이웃한 적을 막을 만큼. 잃으면 끝나는 땅과 패왕이 노리는 땅은 넉넉히
static func must_keep(w: World, pid: String) -> int:
	var n := Rules.garrison(w, pid)
	var th := AI.threat(w, pid, w.player)
	var hard := 0.5
	if vital(w, pid):
		hard = 1.0
	if Hegemon.on(w) and w.alive(Hegemon.CHU):
		var pl := Hegemon.plan(w)
		if pl.act in ["attack", "move"] and (pl.to == pid or pl.goal == pid):
			th = maxf(th, float(w.chu_army.troops))
			hard = 1.0
		elif vital(w, pid):
			th = maxf(th, float(w.chu_army.troops) * 0.9)       # 잠깐 돌아선 패왕은 빈 성을 보면 다시 온다
	var o := Raids.eye(w, pid)
	if not o.is_empty():
		n = maxi(n, Raids.enough(w, o))          # 노리는(막히면 이리로 틀) 적에게 보여 줄 군사는 빼지 않는다
	return maxi(n, int(th * hard / (1.0 + float(w.provs[pid].wall) / 120.0)))


## 노리는 적이 있는 땅에서 군사를 빼면 어떻게 되는가("" = 걱정 없다). to = 치러 가는 땅: 노리는 적의 성을 치는 것이면 말리지 않는다
static func _bare(w: World, from: String, left: int, to: String = "") -> String:
	var o := Raids.eye(w, from)
	if o.is_empty() or o.from == to:
		return ""
	var need := Raids.enough(w, o)
	if left >= need:
		return ""
	return ("%s군이 %s 치러 옵니다. %s명은 남겨야 막습니다" if o.get("bent", false) else "%s군이 %s 노리고 있습니다. %s명은 남겨야 돌아섭니다") % [w.fname(o.by), World.eul(w.pname(from)), Rules.fmt(need)] if not o.has("beside") \
		else "%s 막히면 %s군이 이리로 틉니다. %s명은 남겨야 막습니다" % [World.i_ga(w.pname(o.beside)), w.fname(o.by), Rules.fmt(need)]


## 우리 땅에서 이 땅으로 보낼 수 있는 이웃: [어디서, 몇 명]. 그 땅에 남겨 두어야 할 만큼은 남긴다(급하면 지킬 만큼만)
static func helper(w: World, pid: String, urgent: bool = false) -> Array:
	var best := ""
	var bn := 0
	for q in w.neighbors(pid):
		if not w.is_mine(q):
			continue
		var keep := Rules.garrison(w, q) if urgent and not vital(w, q) and Raids.eye(w, q).is_empty() else must_keep(w, q)
		var n := int((int(w.provs[q].troops) - keep) / 500.0) * 500
		if n > bn:
			bn = n
			best = q
	return [best, bn]


## 그 땅을 칠 수 있는 이웃 가운데 가장 센 곳과, 그가 이길 가능성(ai.gd _attack과 같은 몫의 군사로). plus = 더 보태질 우리 군사
static func menace(w: World, pid: String, plus: int = 0) -> Array:
	var foe := ""
	var most := 0
	if AI._bluffed(w, pid):
		return ["", 0.0]
	for q in w.neighbors(pid):
		var p: Dictionary = w.provs[q]
		if p.owner != w.player and not p.offmap and w.at_war(w.player, p.owner) and int(p.troops) > most and not Plots.cut_off(w, q) and not Plots.fooled(w, p.owner):
			most = int(p.troops)
			foe = q
	if foe == "" or most < 4000:
		return ["", 0.0]
	var own: Array = w.chu_army.get("chars", []) if Hegemon.on(w) else []
	var cs := w.chars_at(foe, w.provs[foe].owner).filter(func(x): return not Plots.shut(w, x) and not x in own)
	cs.sort_custom(func(a, b): return BattleCalc.lead(w.chars[a]) > BattleCalc.lead(w.chars[b]))
	var a := {"faction": w.provs[foe].owner, "from": foe, "to": pid, "troops": int(most * 0.7), "train": float(w.provs[foe].train),
		"leader": cs[0] if not cs.is_empty() else "", "lieuts": cs.slice(1, 1 + BattleCalc.MAX_LIEUTS), "road": w.road(foe, pid).get("kind", ""), "surprise": false}
	return [foe, _if_more(w, pid, plus, func() -> float: return BattleCalc.odds(w, a, 24))]


## 우리 군사가 plus명 더 있다고 치고 셈한다(셈이 끝나면 그대로 되돌린다)
static func _if_more(w: World, pid: String, plus: int, f: Callable) -> float:
	var p: Dictionary = w.provs[pid]
	var t: int = int(p.troops)
	p.troops = t + plus
	var v: float = f.call()
	p.troops = t
	return v


# --- 이야기의 목표: 제후에게 줄 땅 · 패왕의 발길 돌리기 · 해하 · 동벌초
static func _aim(w: World, out: Array) -> void:
	if Hegemon.on(w):
		var tired := Hegemon.tired(w)
		var late := w.deadline() != 0 and w.deadline() - w.now() <= 14
		var need := int(Hegemon.cfg(w).get("win", {}).get("hearts", 0)) - Hegemon.hearts(w).size()
		var lack := ""
		for cid in Hegemon.cfg(w).get("lords", []):
			var no := Hegemon.can_promise(w, cid)
			# 영포는 땅을 주면 제 나라로 떠난다. 항우가 지치거나 끝이 다가올 때까지 곁에 둔다
			if no == "" and need > 0 and (cid != "yingbu" or tired >= 65 or late):
				_add(out, "aim", 82.0, "%s에게 땅을 약속하십시오" % w.cname(cid), "해하에 군사를 이끌고 올 제후가 아직 %d명 모자랍니다" % need, "땅을 약속한다", {"do": "promise", "who": cid}, false)
			elif no != "" and lack == "" and not w.flags.has("promised_" + String(cid)) and not Hegemon.cfg(w).get("fiefs", {}).get(cid, {}).is_empty():
				lack = "%s의 마음을 얻으려면 — %s" % [w.cname(cid), no]
		if Hegemon.can_finale(w) == "":
			var p := Hegemon.finale_odds(w, 40)
			if p >= 0.6 or late:
				_add(out, "aim", 130.0, "해하로 가십시오. 끝을 볼 때입니다", "세 가지가 다 갖추어졌습니다. 이길 가능성이 %s입니다" % _pc(p), "해하 결전을 청한다", {"do": "finale"})
			else:
				_add(out, "aim", 60.0, "해하는 조금만 더 기다리십시오", "지금 가면 가능성이 %s입니다. 군사를 더 모으고 항우를 더 지치게 하십시오" % _pc(p), "", {}, false)
		elif need > 0 and lack != "" and wit(w) >= KEEN:
			_add(out, "aim", 41.0, "제후의 마음을 모으십시오", lack, "", {}, false)
		var pl := Hegemon.plan(w)
		# 팽월은 함께 싸운 횟수를 본다. 패왕이 우리를 노리지 않는 달에 미리 채워 둔다
		var ask := int(Hegemon.cfg(w).get("fiefs", {}).get("pengyue", {}).get("raids", 0))
		var did: int = w.chu_army.get("raids", []).size()
		if need > 0 and did < ask and not w.flags.has("promised_pengyue") and not (pl.act in ["attack", "move"] and w.is_mine(pl.goal)):
			var most := ""
			for pid in Hegemon.cfg(w).get("raid", {}):
				if Hegemon.can_raid(w, pid) == "" and (most == "" or int(w.provs[pid].troops) > int(w.provs[most].troops)):
					most = pid
			if most != "":
				_add(out, "aim", 57.0, "팽월과 함께 초의 뒤를 치십시오", "%d번 함께 치면 양왕 자리로 마음을 얻습니다(지금 %d번)" % [ask, did], "%s 친다" % World.eul(w.pname(most)), {"do": "raid", "pid": most}, false)
		if pl.act in ["attack", "move"] and w.is_mine(pl.goal):
			for pid in Hegemon.cfg(w).get("raid", {}):
				if Hegemon.can_raid(w, pid) == "" and Hegemon.preview_raid(w, pid).turns:
					_add(out, "aim", 112.0, "팽월에게 %s 치게 하십시오" % World.eul(w.pname(pid)), "%s 쪽으로 오던 %s 발길을 돌립니다" % [w.pname(pl.goal), World.i_ga(Hegemon.lord_name(w))], "팽월에게 부탁한다", {"do": "raid", "pid": pid}, false)
					return
			for pid in Hegemon.cfg(w).get("raid", {}):
				var b := best_plotter(w, "beacon", pid)
				if b[0] != "" and float(b[1]) >= 0.45 and Hegemon.preview_lie(w, pid).turns:
					_add(out, "aim", 96.0, "%s에 거짓 봉화를 올리십시오" % w.pname(pid), "%s 쪽으로 오던 %s 발길을 돌립니다" % [w.pname(pl.goal), World.i_ga(Hegemon.lord_name(w))],
						"%s 맡긴다 (%s · %d금)" % [World.i_ga(w.cname(b[0])), _pc(b[1]), Orders.scheme_cost(w, "beacon", pid)], {"do": "scheme", "kind": "beacon", "by": b[0], "target": pid})
					return
	elif Acts.on(w) and w.act == 2 and Acts.march_why(w) == "":
		var h := Acts.host(w)
		_add(out, "aim", 74.0 + 4.0 * h.guests.size(), "팽성으로 가는 길이 열렸습니다", "함께 갈 제후가 %d명, 떠날 군사가 %s명입니다. 항우가 스스로 오기까지 %d달 남았습니다" % [h.guests.size(), Rules.fmt(int(h.n)), Acts.months_left(w)],
			"「동벌초」를 살핀다", {"do": "march"})


# --- 지킬 곳
static func _guard(w: World, out: Array) -> void:
	var seen := ""
	if Hegemon.on(w) and w.alive(Hegemon.CHU):
		var pl := Hegemon.plan(w)
		if pl.act == "attack" and w.is_mine(pl.to):
			seen = pl.to
			var hold := Hegemon.hold_odds(w, pl.to)
			if hold < 0.8:
				_shore(w, out, pl.to, "", 100.0 + (0.8 - hold) * 30.0, "다음 달 %s 옵니다" % World.i_ga(Hegemon.lord_name(w)), hold,
					func(n: int) -> float: return _if_more(w, pl.to, n, func() -> float: return Hegemon.hold_odds(w, pl.to)))
	# 낌새가 뜬 땅: 군사가 차면 적이 오지 않는다(마음을 굳힌 적은 오되 막기 쉽다, raids.gd)
	for o in w.omens:
		if o.to != seen and w.is_mine(o.to):
			_ward(w, out, o)
			var b := Raids.turning(w, o)          # 막힌 적이 길을 틀 곳도
			if not b.is_empty():
				_ward(w, out, b)
	for pid in w.provs_of(w.player):
		if pid == seen or not Rules.is_front(w, pid) or not Raids.omen_at(w, pid).is_empty():
			continue
		# 어림으로 먼저 거른다(싸움을 굴려 보는 셈은 아껴서)
		if AI.threat(w, pid, w.player) < float(w.provs[pid].troops) * (0.8 + float(w.provs[pid].wall) / 100.0):
			continue
		var m := menace(w, pid)
		if m[0] != "" and float(m[1]) >= (0.3 if vital(w, pid) else 0.45):
			_shore(w, out, pid, m[0], 62.0 + float(m[1]) * 20.0, "%s의 군사 %s명이 오면 위태롭습니다" % [w.pname(m[0]), Rules.fmt(int(w.provs[m[0]].troops))], 1.0 - float(m[1]),
				func(n: int) -> float: return 1.0 - float(menace(w, pid, n)[1]))


## 적이 노리는 땅: 군사를 채워 발길을 돌리게 한다. 채울 수 없으면 다른 길(깃발 · 양식 · 징병)
static func _ward(w: World, out: Array, o: Dictionary) -> void:
	var have := int(w.provs[o.to].troops)
	var lack := Raids.enough(w, o) - have
	if lack <= 0:
		return
	var name := w.pname(o.to)
	var why := "%s군이 다음 달 끝에 노립니다" % w.fname(o.by) if int(o.made) >= w.now() else "%s군이 이번 달 끝에 옵니다" % w.fname(o.by)
	if o.has("beside"):
		why = "%s 막힌 %s군이 이리로 길을 틉니다" % [World.i_ga(w.pname(o.beside)), w.fname(o.by)]
	var s := 88.0 + (30.0 if vital(w, o.to) else 0.0)
	var then := "넉넉히 막습니다" if o.get("bent", false) else "발길을 돌립니다"
	var h := helper(w, o.to, true)
	if h[0] != "" and int(h[1]) >= lack:
		var n := mini(int(h[1]), int(ceilf(float(lack) / 500.0)) * 500)
		_add(out, "guard", s, "%s에 군사를 채우십시오" % name, "%s. %s명이면 %s" % [why, Rules.fmt(have + n), then],
			"%s에서 %s명을 보낸다" % [w.pname(h[0]), Rules.fmt(n)], {"do": "move", "from": h[0], "to": o.to, "troops": n}, Raids.rush(w, o.to).is_empty())
		return
	if Orders.can_draft(w, o.to) == "" and Rules.draft_amount(w, o.to) >= lack:
		_add(out, "guard", s - 2.0, "%s에서 군사를 뽑으십시오" % name, "%s. %s명만 더 있으면 %s" % [why, Rules.fmt(lack), then],
			"%s 징병 +%s" % [name, Rules.fmt(Rules.draft_amount(w, o.to))], {"do": "draft", "pid": o.to})
		return
	if Lords.on(w):
		var b := best_plotter(w, "envoy", o.by)
		if b[0] != "" and float(b[1]) >= 0.4:
			_add(out, "guard", s - 4.0, "%s에 사신을 보내십시오" % w.fname(o.by), "%s. 화친하면 여섯 달은 오지 않습니다" % why,
				"%s 보낸다 (%s · %d금)" % [World.eul(w.cname(b[0])), _pc(b[1]), Orders.scheme_cost(w, "envoy", o.by)], {"do": "scheme", "kind": "envoy", "by": b[0], "target": o.by})
			return
	var hold := 1.0 - BattleCalc.odds(w, Raids.force(w, o.by, o.from, o.to, Raids.other(w, o)), 24) if Raids.able(w, o.by, o.from, o.to) else 1.0
	_shore(w, out, o.to, o.from, s - 10.0, why, hold, func(n: int) -> float: return _if_more(w, o.to, n, func() -> float: return 1.0 - BattleCalc.odds(w, Raids.force(w, o.by, o.from, o.to, Raids.other(w, o)), 24)))


## 위태로운 땅을 막는 길: 이웃의 군사 → 깃발을 늘어놓기(허장성세) → 적의 양식 끊기 → 징병. after(n) = 군사가 n명 늘면 버틸 가망
static func _shore(w: World, out: Array, pid: String, foe: String, s: float, why: String, hold: float, after: Callable) -> void:
	if vital(w, pid):
		s += 40.0
		why += ". 이 땅을 잃으면 모든 것이 끝납니다"
	var name := w.pname(pid)
	var h := helper(w, pid, vital(w, pid) or foe == "")
	var then := hold
	if h[0] != "" and int(h[1]) >= 1500:
		then = after.call(int(h[1]))
		if then >= hold + 0.08 or then >= 0.5:
			_add(out, "guard", s + (then - hold) * 10.0, "%s에 군사를 모으십시오" % name, "%s. 버틸 가망 %s → %s" % [why, _pc(hold), _pc(then)],
				"%s에서 %s명을 보낸다" % [w.pname(h[0]), Rules.fmt(int(h[1]))], {"do": "move", "from": h[0], "to": pid, "troops": int(h[1])}, Raids.rush(w, pid).is_empty())
	if then >= 0.7 or wit(w) < 60:
		return
	if foe != "":
		var b := best_plotter(w, "bluff", pid)
		if b[0] != "" and float(b[1]) >= 0.4:
			_add(out, "guard", s - 3.0, "%s에 깃발을 늘어놓으십시오" % name, "%s. 허장성세가 통하면 석 달은 덤비지 못합니다" % why,
				"%s 맡긴다 (%s · %d금)" % [World.i_ga(w.cname(b[0])), _pc(b[1]), Orders.scheme_cost(w, "bluff", pid)], {"do": "scheme", "kind": "bluff", "by": b[0], "target": pid})
			return
		b = best_plotter(w, "supply", foe)
		if b[0] != "" and float(b[1]) >= 0.4:
			_add(out, "guard", s - 4.0, "%s의 양식 길을 끊으십시오" % w.pname(foe), "%s. 굶은 군사는 쳐들어오지 못합니다" % why,
				"%s 맡긴다 (%s · %d금)" % [World.i_ga(w.cname(b[0])), _pc(b[1]), Orders.scheme_cost(w, "supply", foe)], {"do": "scheme", "kind": "supply", "by": b[0], "target": foe})
			return
	if Orders.can_draft(w, pid) == "" and float(w.provs[pid].support) >= 40.0:
		_add(out, "guard", s - 8.0, "%s에서 군사를 더 뽑으십시오" % name, "%s. 버틸 가망이 %s입니다" % [why, _pc(hold)], "%s 징병 +%s" % [name, Rules.fmt(Rules.draft_amount(w, pid))], {"do": "draft", "pid": pid})


# --- 사람
static func _people(w: World, out: Array) -> void:
	for t in Orders.recruitable(w):
		var b := best_recruiter(w, t)
		if b[0] == "" or float(b[1]) < 0.3:
			continue
		var c: Dictionary = w.chars[t]
		var top := maxi(maxi(int(c["str"]), int(c["int"])), int(c.pol))
		_add(out, "people", 40.0 + float(b[1]) * 44.0 + (top - 70.0) * 0.5, "%s 우리 사람으로 만드십시오" % World.eul(c.name),
			"%s 나서면 %s" % [World.i_ga(w.cname(b[0])), Contest.weigh_said(w, b[0], t, Orders.contest(w, b[0], t))] if Orders.contest(w, b[0], t) != "" else
				"%s 가면 가능성이 %s입니다%s" % [World.i_ga(w.cname(b[0])), _pc(b[1]), " · 벗의 말은 통합니다" if Orders.is_bond(b[0], t) else ""],
			"%s 보내 %s 등용한다" % [World.eul(w.cname(b[0])), World.eul(c.name)], {"do": "recruit", "by": b[0], "who": t})
	var gaps := Court.empty_seats(w)
	var idle := w.chars_of(w.player).filter(func(x): return Court.seat_of(w, x) == "" and gaps.any(func(s): return Court.can_sit(w, s, x) == "" and Court.gain(w.chars[x], s) > 0.0))
	if gaps.size() >= 2 and not idle.is_empty():
		_add(out, "people", 62.0, "비어 있는 벼슬이 %d자리입니다" % gaps.size(), "자리마다 나라에 힘이 됩니다. 할 일을 쓰지 않습니다", "알맞은 사람을 앉힌다", {"do": "fill"}, false)


## 이 사람을 부르러 갈 가장 알맞은 사람: [사람, 가능성]
static func best_recruiter(w: World, target: String) -> Array:
	var best := ""
	var bp := 0.0
	for cid in w.chars_of(w.player):
		if w.chars[cid].acted:
			continue
		var p := Orders.recruit_chance(w, cid, target)
		if p > bp:
			bp = p
			best = cid
	return [best, bp]


# --- 마음(충성 · 민심)
static func _hearts(w: World, out: Array) -> void:
	var weak := w.chars_of(w.player).filter(func(x): return not w.is_lord(x) and Orders.can_reward(w, x) == "" and int(w.chars[x].loyalty) < 60)
	weak.sort_custom(func(a, b): return int(w.chars[a].loyalty) < int(w.chars[b].loyalty))
	if not weak.is_empty() and w.gold() >= Rules.REWARD_GOLD + 100:
		var give := weak.slice(0, mini(3, int((w.gold() - 100) / float(Rules.REWARD_GOLD))))
		var c: Dictionary = w.chars[give[0]]
		var risk := Turn.betray_chance(c)
		var why := "%s의 충성이 %d입니다" % [c.name, int(c.loyalty)]
		if risk > 0.0 and wit(w) >= DEEP:
			why = "%s의 마음이 떠나 있습니다. 이대로 두면 다음 달 떠날 가능성이 %s입니다" % [c.name, _pc(risk)]
		_add(out, "hearts", 52.0 + (60.0 - int(c.loyalty)) * 0.8 + risk * 60.0, "%s에게 상을 내리십시오" % "·".join(PackedStringArray(give.map(func(x): return w.cname(x)))), why,
			"상 %d금" % (Rules.REWARD_GOLD * give.size()), {"do": "reward", "who": give}, false)
	# 곳간에 잠든 보물: 알맞은 사람에게
	if not w.vault.is_empty():
		var rid: String = w.vault[0]
		var to := Gifts.ranked(w, rid)
		if not to.is_empty() and not w.is_lord(to[0]):
			var x: String = to[0]
			var up := Gifts.loyal(w, x, rid)
			var gain := ("충성 +%d" % up if up > 0 else "") + (" · " if up > 0 else "") + Gifts.stats_text(Gifts.stats(w, x, rid))
			_add(out, "hearts", 56.0 + up * 0.6 + (8.0 if Gifts.suits(w, x, rid) else 0.0), "%s %s에게 내리십시오" % [Gifts._it(rid), w.cname(x)],
				"인연이 있는 물건입니다" if Gifts.own(x, rid) else ("보물도 알맞은 손에 가야 빛이 납니다" if Gifts.suits(w, x, rid) else "곳간에 잠든 보물은 아무 힘이 없습니다"),
				"보물을 건넨다 (%s)" % gain, {"do": "gift", "who": x, "what": rid}, false)
	var low := ""
	for pid in w.provs_of(w.player):
		if Orders.can_relief(w, pid) == "" and float(w.provs[pid].support) < 45.0 and (low == "" or float(w.provs[pid].support) < float(w.provs[low].support)):
			low = pid
	if low != "" and w.grain() > Rules.relief_cost(w, low) + Rules.grain_use(w, w.player) * 2:
		_add(out, "hearts", 50.0 + (45.0 - float(w.provs[low].support)), "%s의 창고를 여십시오" % w.pname(low), "민심이 %d입니다. 20 아래로 떨어지면 병영도 쉽니다" % int(w.provs[low].support),
			"곡식 %s석을 푼다" % Rules.fmt(Rules.relief_cost(w, low)), {"do": "relief", "pid": low})


# --- 살림
static func months_of_grain(w: World) -> float:
	var net := Rules.grain_income_of(w, w.player) - Rules.grain_use(w, w.player)
	return 99.0 if net >= 0 else float(w.grain()) / float(-net)


static func _house(w: World, out: Array) -> void:
	var m := months_of_grain(w)
	if m < 4.0 and w.month != Rules.HARVEST_MONTH:
		var n := mini(Rules.trade_left(w), int(w.gold() * 0.7 / maxf(0.01, float(Rules.grain_cost(w, 1000)))) * 1000)
		if n >= 1000:
			_add(out, "house", 88.0 - m * 6.0, "곡식부터 채우십시오", "이대로면 %d달 안에 곡식이 떨어집니다" % maxi(1, ceili(m)), "%s석을 산다 (%d금)" % [Rules.fmt(n), Rules.grain_cost(w, n)], {"do": "trade", "n": n}, false)
	# 지을 곳: 태수에게 맡기지 않은 땅의 빈 칸
	var best := []
	for pid in w.provs_of(w.player):
		if Rules.is_auto(w, pid):
			continue
		var kind := Rules.auto_pick(w, pid)
		if kind == "" or Orders.can_build(w, pid, kind) != "" or w.gold() < Rules.build_cost(w, pid, kind) + 150:
			continue
		var s := 40.0 + (18.0 if kind == "wall" else 0.0) + (16.0 if kind == "farm" and m < 8.0 else 0.0) + float(w.provs[pid].pop) * 0.05
		if best.is_empty() or s > float(best[0]):
			best = [s, pid, kind]
	if not best.is_empty():
		var kind: String = best[2]
		_add(out, "house", best[0], "%s에 %s 지으십시오" % [w.pname(best[1]), World.eul(Rules.fac(w, kind).name)], build_why(w, best[1], kind),
			"%s 짓는다 (%d금)" % [World.eul(Rules.fac(w, kind).name), Rules.build_cost(w, best[1], kind)], {"do": "build", "pid": best[1], "kind": kind}, false)


static func build_why(w: World, pid: String, kind: String) -> String:
	match kind:
		"wall":
			return "적과 닿은 땅인데 성벽이 %d뿐입니다" % int(w.provs[pid].wall)
		"farm":
			return "군사가 먹는 곡식이 들어오는 곡식보다 많습니다" if months_of_grain(w) < 99.0 else "곡식이 넉넉해야 군사를 늘립니다"
		"market":
			return "돈이 돌아야 상도 주고 꾀도 냅니다"
		"barracks":
			return "앞줄에 병사가 저절로 모입니다"
		"forge":
			return "여기서 나서는 군사가 %d%% 강해집니다" % roundi(Rules.FORGE_POWER * 100.0)
		"inn":
			return "떠도는 인재가 찾아옵니다"
	return ""


# --- 칠 곳
## 이 땅에서 저 땅을 칠 가장 나은 차림: {from, to, leader, lieuts, troops, odds}. 나설 사람이 없으면 {}. spare면 이 땅에 남겨 둘 군사를 뺀 만큼만
static func best_attack(w: World, from: String, to: String, tries: int = 24, spare: bool = false) -> Dictionary:
	if Orders.can_attack(w, from, to) != "" and w.orders_left > 0:
		return {}
	var ready := w.chars_at(from, w.player).filter(func(x): return not w.chars[x].acted)
	var heads := ready.filter(func(x): return w.can_lead(x))
	if heads.is_empty():
		return {}
	heads.sort_custom(func(a, b): return BattleCalc.lead(w.chars[a]) > BattleCalc.lead(w.chars[b]))
	var room := mini(int(w.provs[from].troops), int(float(w.grain()) / Rules.GRAIN_PER_TROOP))
	var n := int(room * 0.8 / 500.0) * 500
	if spare:
		n = mini(n, int((int(w.provs[from].troops) - must_keep(w, from) + _taken(w, from, to)) / 500.0) * 500)
	if n < 1000:
		return {}
	var rest := ready.filter(func(x): return x != heads[0] and not w.is_lord(x))
	rest.sort_custom(func(a, b): return BattleCalc.might(w.chars[a]) > BattleCalc.might(w.chars[b]))
	var a := Orders.make_attack(w, from, to, heads[0], rest.slice(0, BattleCalc.MAX_LIEUTS), n)
	return {"from": from, "to": to, "leader": heads[0], "lieuts": rest.slice(0, BattleCalc.MAX_LIEUTS), "troops": n, "odds": BattleCalc.odds(w, a, tries)}


## 저 땅을 얻으면 이 땅을 노리던 군사도 그만큼 사라진다
static func _taken(w: World, from: String, to: String) -> int:
	if vital(w, from) or w.neighbors(from).filter(func(q): return not w.is_mine(q) and not w.provs[q].offmap and w.at_war(w.player, w.owner(q))).size() > 1:
		return int(int(w.provs[to].troops) * 0.5 / (1.0 + float(w.provs[from].wall) / 120.0))
	return maxi(0, must_keep(w, from) - Rules.garrison(w, from))


## 목표 땅과 그리로 가는 길목(목표에 아직 닿지 못했으면 그 곁의 남의 땅)
static func _way(w: World, goal: Array) -> Array:
	var out := []
	for g in goal:
		if w.is_mine(g) or w.provs[g].offmap:
			continue
		out.append(g)
		if not w.neighbors(g).any(func(q): return w.is_mine(q)):
			out.append_array(w.neighbors(g).filter(func(q): return not w.is_mine(q) and not w.provs[q].offmap and w.neighbors(q).any(func(r): return w.is_mine(r))))
	return out


## 아직 싸우지 않는 나라와 싸움을 열어도 될 때인가: 형양에서는 패왕이 지친 뒤, 다른 임금의 판에서는 곁에 다른 큰 적이 없을 때
static func _may_open(w: World, f: String) -> bool:
	if w.old or Lords.truce(w, f):
		return false
	if Hegemon.on(w):
		return Hegemon.tired(w) >= 50
	if not Lords.on(w):
		return false
	var us := float(w.troops_of(w.player))
	return float(w.troops_of(f)) < us * 1.5 and not w.factions.keys().any(func(g): return g != f and g != w.player and w.alive(g) and w.at_war(g, w.player) and Lords.touching(w, g) and float(w.troops_of(g)) > us * 0.8)


static func _strike(w: World, out: Array) -> void:
	if w.orders_left <= 0:
		return
	var goal: Array = Hegemon.cfg(w).get("win", {}).get("owns", []) if Hegemon.on(w) else w.rule("goal", {}).get("owns", [])
	var way := _way(w, goal)
	var best := {}
	var bs := 0.0
	for from in w.provs_of(w.player):
		for to in w.neighbors(from):
			var p: Dictionary = w.provs[to]
			if p.owner == w.player or p.offmap or Orders.can_attack(w, from, to) != "":
				continue
			var fresh := not w.at_war(w.player, p.owner)          # 치면 싸움이 새로 열린다: 목표로 가는 길일 때만 권한다
			if fresh and (not to in way or not _may_open(w, p.owner)):
				continue
			# 어림: 군사가 반도 안 되면 굴려 보지 않는다
			if float(w.provs[from].troops) < float(p.troops) * 0.7:
				continue
			var a := best_attack(w, from, to, 24, true)
			if a.is_empty():
				continue
			var need := 0.62 if not Hegemon.here(w, to) and not fresh else 0.8 if not fresh else 0.72
			if float(a.odds) < need:
				continue
			var s := 44.0 + (float(a.odds) - 0.6) * 50.0 + (18.0 if to in goal else 8.0 if to in way else 0.0) + (6.0 if p.capital else 0.0)
			if s > bs:
				bs = s
				best = a
	_toward(w, out, (goal if not Lords.on(w) and not Hegemon.on(w) else way).filter(func(x): return not w.is_mine(x) and x != best.get("to", "")))
	if best.is_empty():
		return
	var def: Dictionary = w.provs[best.to]
	var why := "이길 가능성이 %s입니다" % _pc(best.odds)
	if wit(w) >= KEEN:
		why += " · 지키는 군사 %s명, 성벽 %d" % [Rules.fmt(int(def.troops)), int(def.wall)]
	if not w.at_war(w.player, def.owner):
		why += ". %s 새로 싸움이 열립니다" % World.wa(w.fname(def.owner))
	_add(out, "strike", bs, "%s 치십시오" % World.eul(w.pname(best.to)), why, "%s 대장으로 %s에서 나선다" % [World.eul(w.cname(best.leader)), w.pname(best.from)],
		{"do": "attack", "from": best.from, "to": best.to, "leader": best.leader, "lieuts": best.lieuts, "troops": best.troops})


## 목표 땅 곁에 나설 장수나 군사가 모자라면, 가장 나은 장수를 한 길씩 그쪽으로 보내게 한다
static func _toward(w: World, out: Array, goals: Array) -> void:
	if wit(w) < 60:
		return
	for goal in goals:
		if w.provs[goal].offmap or (not w.at_war(w.player, w.owner(goal)) and not _may_open(w, w.owner(goal))):
			continue
		var need := float(w.provs[goal].troops) * (1.0 + float(w.provs[goal].wall) / 150.0)
		# 그 땅에 닿은 우리 땅(군사가 많은 곳), 없으면 넘어간다: 길목은 _strike가 하나씩 연다
		var gate := ""
		for q in w.neighbors(goal):
			if w.is_mine(q) and w.road(q, goal).get("state", "") != "burned" and (gate == "" or int(w.provs[q].troops) > int(w.provs[gate].troops)):
				gate = q
		if gate == "":
			continue
		var next := Rules.roads_to(w, gate)
		var short := need * 1.2 - float(w.provs[gate].troops)
		var head := _head(w, gate)
		var pick := []
		for from in [gate] + next.keys():
			if from == gate:
				continue
			var spare := int((int(w.provs[from].troops) - must_keep(w, from)) / 500.0) * 500
			var men := w.chars_at(from, w.player).filter(func(x): return not w.chars[x].acted and w.can_lead(x) and not w.is_lord(x) and w.provs[from].governor != x)
			men.sort_custom(func(a, b): return BattleCalc.lead(w.chars[a]) > BattleCalc.lead(w.chars[b]))
			var lead := BattleCalc.lead(w.chars[men[0]]) if not men.is_empty() else 0.0
			var gain := (maxf(0.0, lead - head) * 0.6) + (clampf(float(spare) / maxf(1000.0, short), 0.0, 1.0) * 30.0 if short > 0.0 and spare >= 2000 else 0.0)
			if gain >= 8.0 and (pick.is_empty() or gain > float(pick[0])):
				pick = [gain, from, men.slice(0, 2) if lead > head else [], maxi(0, spare) if short > 0.0 else 0]
		if pick.is_empty() or (pick[2].is_empty() and int(pick[3]) < 2000):
			continue
		var names := "·".join(PackedStringArray(pick[2].map(func(x): return w.cname(x))))
		var what := (World.wa(names) + " " if names != "" and int(pick[3]) > 0 else names) + ("군사 %s명" % Rules.fmt(int(pick[3])) if int(pick[3]) > 0 else "")
		_add(out, "strike", 52.0 + float(pick[0]) * 0.3, "%s 칠 채비를 하십시오" % World.eul(w.pname(goal)), "%s에 나설 장수나 군사가 모자랍니다" % w.pname(gate),
			"%s에서 %s 쪽으로 %s 보낸다" % [w.pname(pick[1]), w.pname(gate), World.eul(what)], {"do": "move", "from": pick[1], "to": next[pick[1]], "cids": pick[2], "troops": int(pick[3])})
		return


## 그 땅에 있는 가장 나은 대장의 통솔
static func _head(w: World, pid: String) -> float:
	var v := 0.0
	for x in w.chars_at(pid, w.player):
		if w.can_lead(x):
			v = maxf(v, BattleCalc.lead(w.chars[x]))
	return v


# --- 꾀
static func best_plotter(w: World, kind: String, target: String) -> Array:
	var best := ""
	var bp := 0.0
	for cid in w.chars_of(w.player):
		if w.chars[cid].acted or Orders.can_scheme(w, kind, cid, target) != "":
			continue
		var p := Orders.scheme_chance(w, kind, cid, target)
		if p > bp:
			bp = p
			best = cid
	return [best, bp]


const PLOY_WHY := {
	"song": "고향 노래가 들리면 지키는 군사의 마음이 꺾입니다", "supply": "굶은 군사는 쳐들어오지도, 버티지도 못합니다",
	"counter": "그를 묶어 두면 성을 이끌 사람이 없습니다", "discord": "임금과 신하의 사이를 벌려 두십시오", "lure": "이미 마음이 떠 있는 사람입니다",
	"rumor": "백성이 등을 돌리면 그 땅은 안에서 무너집니다", "plank": "장한의 눈을 잔도에 묶어 두고 옛길로 갑니다", "bluff": "깃발을 늘어놓으면 적이 덤비지 못합니다",
	"flood": "물길을 돌리면 성벽이 무너집니다", "bait": "골짜기로 끌어들이면 싸우기 전에 이깁니다", "north": "항왕의 눈을 북쪽으로 돌려야 합니다", "beacon": "거짓 봉화 하나로 패왕의 발걸음을 돌립니다",
	"envoy": "싸울 상대는 하나면 넉넉합니다"}


static func _ploy(w: World, out: Array) -> void:
	if w.orders_left <= 0 or wit(w) < 60:
		return
	if Lords.on(w):
		# 우리보다 훨씬 큰 나라와 싸우고 있으면 먼저 화친을 권한다
		for f in Lords.courts(w):
			if w.at_war(f, w.player) and w.troops_of(f) > w.troops_of(w.player) * 1.3 and Raids.omens_by(w, f).is_empty():
				var b := best_plotter(w, "envoy", f)
				if b[0] != "" and float(b[1]) >= 0.4:
					_add(out, "ploy", 70.0, "%s에 사신을 보내십시오" % w.fname(f), "그 군사가 %s명입니다. %s" % [Rules.fmt(w.troops_of(f)), PLOY_WHY.envoy],
						"%s 보낸다 (%s · %d금)" % [World.eul(w.cname(b[0])), _pc(b[1]), Orders.scheme_cost(w, "envoy", f)], {"do": "scheme", "kind": "envoy", "by": b[0], "target": f})
				break
	if w.flags.has("plan_chencang") and not w.flags.has("plank_ruse"):
		var b := best_plotter(w, "plank", "")
		if b[0] != "" and float(b[1]) >= 0.4:
			_add(out, "ploy", 84.0, "잔도를 고치는 척하십시오", PLOY_WHY.plank, "명수잔도 (%s)" % _pc(b[1]), {"do": "scheme", "kind": "plank", "by": b[0], "target": ""})
	var best := []
	for to in w.provs:
		var p: Dictionary = w.provs[to]
		if p.owner == w.player or p.offmap or not w.at_war(w.player, p.owner) or not w.neighbors(to).any(func(q): return w.is_mine(q)):
			continue
		var tries := [["song", to], ["supply", to]]
		if p.governor != "" and w.chars.has(p.governor):
			tries.append(["counter", p.governor])
		for cid in w.chars_at(to, p.owner):
			if not w.is_lord(cid) and int(w.chars[cid].loyalty) < 45:
				tries.append(["lure", cid])
		for t in tries:
			var name: String = w.scen.get("schemes", {}).get(t[0], {}).get("name", "")
			if name == "":
				continue
			var b := best_plotter(w, t[0], t[1])
			if b[0] == "" or float(b[1]) < 0.45:
				continue
			var s := 30.0 + float(b[1]) * 22.0 + (14.0 if t[0] == "lure" else 0.0) + (4.0 if t[0] == "counter" else 0.0)
			if best.is_empty() or s > float(best[0]):
				best = [s, t[0], t[1], b[0], b[1], name]
	if not best.is_empty() and w.gold() >= Orders.scheme_cost(w, best[1], best[2]) + 200:
		var tn: String = w.cname(best[2]) if w.chars.has(best[2]) else w.pname(best[2])
		_add(out, "ploy", best[0], "%s에게 %s 쓰십시오" % [tn, World.eul(best[5])] if w.chars.has(best[2]) else "%s에 %s 쓰십시오" % [tn, World.eul(best[5])], PLOY_WHY.get(best[1], ""),
			"%s 맡긴다 (%s · %d금)" % [World.i_ga(w.cname(best[3])), _pc(best[4]), Orders.scheme_cost(w, best[1], best[2])], {"do": "scheme", "kind": best[1], "by": best[3], "target": best[2]})


# --- 찾을 사람
static func _look(w: World, out: Array) -> void:
	if Guests.on(w):
		_call(w, out)
		return
	if w.orders_left <= 0:
		return
	var spot := ""
	if wit(w) >= DEEP:
		for cid in w.chars:
			if w.chars[cid].status == "hidden" and w.provs.has(w.chars[cid].at) and w.is_mine(w.chars[cid].at):
				spot = w.chars[cid].at
				break
	var roam := Orders.wanderers(w).size()
	if spot == "" and roam == 0:
		return
	var by := ""
	var bp := 0.0
	for cid in w.chars_of(w.player):
		if w.chars[cid].acted or w.is_lord(cid) or w.provs.has(w.chars[cid].at) and w.provs[w.chars[cid].at].governor == cid:
			continue
		var p := Orders.search_chance(w, cid, spot if spot != "" else w.chars[cid].at)
		if p > bp:
			bp = p
			by = cid
	if by == "":
		return
	var pid: String = spot if spot != "" else w.chars[by].at
	if not w.is_mine(pid):
		return
	_add(out, "people", 46.0 if spot != "" else 34.0, "%s에서 사람을 찾으십시오" % w.pname(pid), "쓸 만한 사람이 숨어 산다고 합니다" if spot != "" else "떠도는 인재가 %d명입니다" % roam,
		"%s 보낸다 (%s)" % [World.eul(w.cname(by)), _pc(bp)], {"do": "search", "by": by, "pid": pid})


## 누구를 부를까(12/30): 시설 하나만 지으면 올 사람, 뵙기만 하면 올 이름난 사람
static func _call(w: World, out: Array) -> void:
	var r := Guests.rumors(w)
	var best := []                       # [점수, 땅, 시설, 사람]
	var see := []                        # [점수, 땅, 사람]
	for pid in r:
		for x in Guests.heard(w, pid, r):
			if int(x.lack) <= 0 or int(x.lack) > (2 if wit(w) >= KEEN else 1):
				continue
			var s := 36.0 + (8.0 if Guests.star(x.cid) else 0.0) - 9.0 * (int(x.lack) - 1)
			if int(x.lack) == 1:
				for wish in Guests.wishes(w, x.cid):
					if not wish.has("fac") or Guests.met(w, wish, pid):
						continue
					var left := mini(int(wish.get("n", 1)), int(w.provs[pid].slots)) - Guests.fac_n(w.provs[pid], wish.fac)
					if left == 1 and Orders.can_build(w, pid, wish.fac) == "" and (best.is_empty() or s > float(best[0])):
						best = [s, pid, wish.fac, x.cid]
			if w.orders_left > 0 and int(x.lack) == 1 and Guests.star(x.cid) and Guests.can_visit(w, x.cid) == "" and w.gold() >= Guests.GIFT + 200 and (see.is_empty() or s > float(see[0])):
				see = [s, pid, x.cid]
	if not best.is_empty():
		var pid: String = best[1]
		var who_ := Guests.shown_name(w, best[3])
		_add(out, "people", float(best[0]), "%s에 %s 하나만 더 지으십시오" % [w.pname(pid), Rules.fac(w, best[2]).name], "%s 그것을 보고 찾아올 것입니다" % World.i_ga(who_),
			"짓는 창을 연다", {"do": "call", "pid": pid, "kind": best[2]})
	elif not see.is_empty():
		var who_ := Guests.shown_name(w, see[2])
		_add(out, "people", float(see[0]), "%s에 사는 %s 찾아가 뵈십시오" % [w.pname(see[1]), World.eul(who_)], "뵙기만 하면 다음 달에 옵니다. 이름난 사람입니다",
			"찾아가 뵙는다 (할 일 1 · 돈 %d)" % Guests.gift(w, see[1]), {"do": "visit", "who": see[2]})


## 귀띔대로 한다(창을 거치지 않고). 봇과, 바로 되는 일의 단추가 쓴다
static func run(w: World, d: Dictionary) -> Dictionary:
	match d.do:
		"move":
			return Orders.move(w, d.from, d.to, d.get("cids", []), d.troops)
		"draft":
			return Orders.draft(w, d.pid)
		"relief":
			return Orders.relief(w, d.pid)
		"build", "call":
			return Orders.build(w, d.pid, d.kind)
		"visit":
			return Guests.visit(w, d.who)
		"reward":
			return Orders.reward(w, d.who)
		"gift":
			return Gifts.give(w, d.who, d.what)
		"trade":
			return Orders.trade_grain(w, d.n)
		"fill":
			var n := Court.fill(w)
			return {"ok": n > 0, "msg": "벼슬 %d자리를 채웠다" % n}
		"recruit":
			return Orders.recruit(w, d.by, d.who)
		"search":
			return Orders.search(w, d.by, d.pid)
		"scheme":
			return Orders.scheme(w, d.kind, d.by, d.target)
		"attack":
			return Orders.attack(w, d.from, d.to, d.leader, d.lieuts, d.troops)
		"promise":
			return Hegemon.promise(w, d.who)
		"raid":
			return Hegemon.raid(w, d.pid)
		"finale":
			return Hegemon.go_finale(w)
		"march":
			return Acts.march(w, Acts.auto_saved(w))
	return {"ok": false, "msg": "모르는 일"}


# ---------- 지금 하려는 일에 대한 한마디 ----------
static func _say(text: String, why: String = "", mood: String = "") -> Dictionary:
	return {"text": text, "why": why, "mood": mood}


## 출병 창: 고른 대장 · 부장 · 병사를 보고
static func on_attack(w: World, from: String, to: String, st: Dictionary, odds: float) -> Dictionary:
	if who(w) == "":
		return {}
	var brain := wit(w)
	if String(st.get("leader", "")) == "" or int(st.get("troops", 0)) < 1000:
		return _say("대장과 군사를 먼저 정하십시오.")
	var head := "치셔도 좋습니다." if odds >= 0.8 else ("해볼 만한 싸움입니다." if odds >= 0.6 else ("서두를 싸움이 아닙니다." if odds >= 0.35 else "치지 마십시오."))
	var mood := "good" if odds >= 0.7 else ("" if odds >= 0.5 else "warn")
	if brain < KEEN:
		return _say(head, "", mood)
	var notes: Array = []
	var ready := w.chars_at(from, w.player).filter(func(x): return not w.chars[x].acted)
	if odds < 0.8:
		# 더 나은 대장 · 더 많은 군사
		var alt := best_attack(w, from, to, 40)
		if not alt.is_empty() and float(alt.odds) >= odds + 0.07:
			if alt.leader != st.leader:
				notes.append("%s 대장으로 세우면 %s입니다" % [World.eul(w.cname(alt.leader)), _pc(alt.odds)])
			elif int(alt.troops) > int(st.troops) * 1.1:
				notes.append("군사를 %s명으로 늘리면 %s입니다" % [Rules.fmt(int(alt.troops)), _pc(alt.odds)])
			else:
				notes.append("부장을 %s 바꾸면 %s입니다" % [World.ro("·".join(PackedStringArray((alt.lieuts as Array).map(func(x): return w.cname(x))))), _pc(alt.odds)])
		if notes.is_empty() and odds < 0.25:
			var men := enough(w, from, to, st)
			if men > 0:
				notes.append("적어도 %s명은 있어야 해볼 만합니다" % Rules.fmt(men))
		if notes.is_empty() and w.orders_left >= 2 and not Plots.sung(w, to):
			var b := best_plotter(w, "song", to)
			if b[0] != "" and float(b[1]) >= 0.45:
				notes.append("먼저 %s 시켜 고향 노래를 부르게 하십시오(%s)" % [World.eul(w.cname(b[0])), _pc(b[1])])
		if notes.is_empty() and odds < 0.6:
			var h := helper(w, from)
			if h[0] != "" and int(h[1]) >= 2000:
				notes.append("%s에서 %s명을 먼저 데려오십시오" % [w.pname(h[0]), Rules.fmt(int(h[1]))])
	elif int(st.troops) >= 4000:
		# 넉넉하면 군사를 아낀다
		var few := int(int(st.troops) * 0.7 / 500.0) * 500
		var a := Orders.make_attack(w, from, to, st.leader, st.lieuts, few)
		if few >= 1000 and BattleCalc.odds(w, a, 40) >= 0.82:
			notes.append("%s명만 보내도 넉넉합니다. 남는 군사로 %s 지키십시오" % [Rules.fmt(few), World.eul(w.pname(from))])
	if brain >= DEEP:
		# 보이지 않는 것: 적장이 품은 대계, 떠난 뒤의 빈 땅
		var def := BattleCalc.defender_side(w, to)
		var g := BattleCalc.foe_grand(w, to, def.leader, World.level)
		if g == "flood":
			notes.append("강을 끼고 싸우게 됩니다. %s 둑을 막아 두었습니다 — 물이 줄거든 물러서십시오" % World.i_ga(w.cname(def.leader)))
		elif g == "blaze":
			notes.append("갈대밭입니다. %s 불을 준비해 두었습니다 — 바람을 등지고 싸우십시오" % World.i_ga(w.cname(def.leader)))
	var left := int(w.provs[from].troops) - int(st.troops)
	var th := AI.threat(w, from, w.player) - float(w.provs[to].troops)
	if vital(w, from) and left < must_keep(w, from) - _taken(w, from, to) and th > 3000.0:
		notes.push_front("%s 잃으면 모든 것이 끝납니다. 남는 군사가 %s명뿐입니다" % [World.eul(w.pname(from)), Rules.fmt(left)])
		mood = "warn"
	elif _bare(w, from, left, to) != "":
		notes.push_front(_bare(w, from, left, to))
		mood = "warn"
	elif notes.size() < 2 and th > float(left) * (1.2 + float(w.provs[from].wall) / 100.0) and th > 3000.0:
		notes.append("떠난 뒤 %s에는 %s명뿐입니다. 이웃한 적이 노릴 만합니다" % [w.pname(from), Rules.fmt(left)])
		if mood == "good":
			mood = ""
	if notes.is_empty() and float(w.provs[to].wall) >= 50.0:
		notes.append("성벽이 %d입니다. 몸소 나서신다면 성문 · 성벽 · 말 · 꾀 가운데 여는 길을 고르십시오" % int(w.provs[to].wall))
	return _say(head, " · ".join(PackedStringArray(notes.slice(0, 2))), mood)


## 이 대장과 부장이면 몇 명은 있어야 해볼 만한가(열에 여섯). 네 배로도 모자라면 0
static func enough(w: World, from: String, to: String, st: Dictionary) -> int:
	for k in [1.25, 1.5, 1.75, 2.0, 2.5, 3.0, 4.0]:
		var n := ceili(int(st.troops) * float(k) / 1000.0) * 1000
		if BattleCalc.odds(w, Orders.make_attack(w, from, to, st.leader, st.lieuts, n), 24) >= 0.6:
			return n
	return 0


## 땅을 골랐을 때(우리 땅 · 남의 땅)
static func on_land(w: World, pid: String) -> Dictionary:
	if who(w) == "" or w.provs[pid].offmap:
		return {}
	return _on_mine(w, pid) if w.is_mine(pid) else _on_foe(w, pid)


static func _on_mine(w: World, pid: String) -> Dictionary:
	var p: Dictionary = w.provs[pid]
	if Hegemon.on(w) and w.alive(Hegemon.CHU):
		var pl := Hegemon.plan(w)
		if pl.act == "attack" and pl.to == pid:
			var hold := Hegemon.hold_odds(w, pid)
			return _say("%s 다음 달 이리로 옵니다." % World.i_ga(Hegemon.lord_name(w)), "버틸 가망 %s%s" % [_pc(hold), _bring(w, pid) if hold < 0.8 else " · 이만하면 막아 냅니다"], "warn" if hold < 0.7 else "good")
	# 노리는 적이 있는 땅: 얼마면 돌아서는가가 전부다(바로 위의 쪽지와 같은 셈)
	var o := Raids.eye(w, pid)
	if not o.is_empty() and (not o.has("beside") or not Raids.turning(w, Raids.omen_at(w, o.beside)).is_empty()):
		var need := Raids.enough(w, o)
		if int(p.troops) < need:
			return _say("이 땅에 군사를 채우십시오.", "%s명만 더 있으면 발길을 돌립니다%s" % [Rules.fmt(need - int(p.troops)), _bring(w, pid)], "warn")
		return _say("이만하면 보고 돌아섭니다.", "%s명 아래로 줄이지만 마십시오" % Rules.fmt(need) if need > 0 else "", "good")
	if Rules.is_front(w, pid) and wit(w) >= 60:
		var m := menace(w, pid)
		if m[0] != "" and float(m[1]) >= 0.4:
			return _say("이 땅이 허술합니다.", "%s의 군사 %s명이 오면 뺏길 가능성이 %s입니다%s" % [w.pname(m[0]), Rules.fmt(int(w.provs[m[0]].troops)), _pc(m[1]), _bring(w, pid)], "warn")
	if float(p.support) < 40.0:
		return _say("백성의 마음부터 얻으십시오.", "민심이 %d입니다. 곡식을 풀면 %d 오르고, 정치 높은 태수를 두면 덜 떨어집니다" % [int(p.support), int(Rules.RELIEF_GAIN)], "warn")
	if wit(w) >= KEEN and p.governor != "":
		var g := BattleCalc.best_governor(w, pid, w.player)
		if g != "" and g != p.governor and int(w.chars[g].pol) >= int(w.chars[p.governor].pol) + 12:
			return _say("태수를 %s 바꾸십시오." % World.ro(w.cname(g)), "정치 %d입니다. 지금 태수 %s %d입니다" % [int(w.chars[g].pol), World.eun(w.cname(p.governor)), int(w.chars[p.governor].pol)])
	var best := {}
	if w.orders_left > 0 and wit(w) >= 60:
		for to in w.neighbors(pid):
			if w.provs[to].owner != w.player and not w.provs[to].offmap and w.at_war(w.player, w.provs[to].owner) and Orders.can_attack(w, pid, to) == "":
				var a := best_attack(w, pid, to)
				if not a.is_empty() and (best.is_empty() or float(a.odds) > float(best.odds)):
					best = a
	if not best.is_empty() and float(best.odds) >= 0.6:
		return _say("여기서 %s 칠 수 있습니다." % World.eul(w.pname(best.to)), "%s 대장이면 가능성 %s입니다" % [World.i_ga(w.cname(best.leader)), _pc(best.odds)], "good")
	var kind := Rules.auto_pick(w, pid)
	if kind != "" and not Rules.is_auto(w, pid):
		return _say("%s 지으십시오." % World.eul(Rules.fac(w, kind).name), build_why(w, pid, kind))
	if not best.is_empty():
		return _say("아직 나설 때가 아닙니다.", "가장 가까운 %s도 가능성이 %s뿐입니다. 군사를 더 모으십시오" % [w.pname(best.to), _pc(best.odds)])
	return _say("이 땅은 든든합니다.", "후방입니다. 태수에게 맡기고 군사는 앞줄로 보내십시오" if not Rules.is_front(w, pid) and not Rules.is_auto(w, pid) else "", "good")


static func _bring(w: World, pid: String) -> String:
	var h := helper(w, pid)
	if h[0] != "" and int(h[1]) >= 1500:
		return " · %s에서 %s명을 데려올 수 있습니다" % [w.pname(h[0]), Rules.fmt(int(h[1]))]
	return " · 군사를 더 뽑으십시오" if Orders.can_draft(w, pid) == "" else ""


static func _on_foe(w: World, pid: String) -> Dictionary:
	var p: Dictionary = w.provs[pid]
	if not w.at_war(w.player, p.owner):
		return _say("아직 싸우는 사이가 아닙니다.", "먼저 치면 초의 경계가 오릅니다. 말로 얻을 길이 있는지 기다려 보십시오")
	var best := {}
	for from in w.neighbors(pid):
		if w.is_mine(from):
			var a := best_attack(w, from, pid)
			if not a.is_empty() and (best.is_empty() or float(a.odds) > float(best.odds)):
				best = a
	var soft := ""
	if wit(w) >= DEEP:
		for cid in w.chars_at(pid, p.owner):
			var c: Dictionary = w.chars[cid]
			if not w.is_lord(cid) and int(c.loyalty) < 50 and not World.steadfast(c) and (soft == "" or int(c.loyalty) < int(w.chars[soft].loyalty)):
				soft = cid
	var hint := "%s 마음이 떠 있습니다 — 불러 보십시오" % World.eun(w.cname(soft)) if soft != "" else ""
	if best.is_empty():
		return _say("지금은 손이 닿지 않습니다.", hint if hint != "" else "이웃한 우리 땅에 장수와 군사를 먼저 모으십시오")
	var o := float(best.odds)
	var line := "%s에서 %s 이끌면 %s입니다" % [w.pname(best.from), World.i_ga(w.cname(best.leader)), _pc(o)]
	if hint != "":
		line += " · " + hint
	if o >= 0.7:
		return _say("칠 때입니다.", line, "good")
	if o >= 0.45:
		return _say("꾀를 먼저 쓰고 치십시오.", line)
	return _say("힘으로는 아직 이르겠습니다.", line, "warn")


## 짓기 창
static func on_build(w: World, pid: String) -> Dictionary:
	if who(w) == "":
		return {}
	var kind := Rules.auto_pick(w, pid)
	if kind == "":
		return _say("지금은 더 지을 것이 없습니다.")
	var f := Rules.fac(w, kind)
	if w.gold() < Rules.build_cost(w, pid, kind):
		return _say("돈부터 모으십시오.", "%s 지으려면 %d금이 듭니다" % [World.eul(f.name), Rules.build_cost(w, pid, kind)], "warn")
	return _say("%s 지으십시오." % World.eul(f.name), build_why(w, pid, kind), "good")


## 등용 창: 고른 사람이 가장 알맞은가
static func on_recruit(w: World, by: String) -> Dictionary:
	if who(w) == "":
		return {}
	var best := []
	for t in Orders.recruitable(w):
		var b := best_recruiter(w, t)
		if b[0] != "" and (best.is_empty() or float(b[1]) > float(best[2])):
			best = [t, b[0], b[1]]
	if best.is_empty():
		return _say("지금은 부를 사람이 없습니다.")
	var t: String = best[0]
	if wit(w) < KEEN:
		return _say("%s 불러 보시지요." % World.eul(w.cname(t)))
	# 겨루어 얻는 사람: 숫자 대신 두 사람을 견준 말로
	var k := Orders.contest(w, best[1], t)
	if k != "":
		return _say("%s에게는 %s 보내십시오." % [w.cname(t), World.eul(w.cname(best[1]))], "%s 겨루어 얻을 사람입니다. %s" % ["말로" if k == "debate" else "창으로", Contest.weigh_said(w, best[1], t, k)])
	if by != "" and best[1] != by and w.chars.has(by) and not w.chars[by].acted and Orders.recruit_chance(w, by, t) + 0.05 < float(best[2]):
		return _say("%s 보내십시오." % World.eul(w.cname(best[1])), "%s 마음을 열 가능성이 %s입니다%s" % [World.i_ga(w.cname(t)), _pc(best[2]), " · 둘은 벗입니다" if Orders.is_bond(best[1], t) else ""])
	var c: Dictionary = w.chars[t]
	if float(best[2]) < 0.3:
		return _say("쉽게 굽힐 사람이 아닙니다.", "%s 의리가 %d입니다. 억지로 붙들지 말고 놓아주어 이름을 얻는 길도 있습니다" % [World.eun(w.cname(t)), int(c.gi)] if c.status == "captive" else "", "warn")
	return _say("%s 놓치지 마십시오." % World.eul(w.cname(t)), "가능성 %s · %s" % [_pc(best[2]), "벼슬로는 %s에 어울립니다" % Court.SEATS[best_seat(w, t)].name], "good")


## 이 사람에게 가장 어울리는 벼슬
static func best_seat(w: World, cid: String) -> String:
	var best := "advisor"
	var bv := -1.0
	for s in Court.ORDER:
		var v := Court.worth(w.chars[cid], s)
		if v > bv:
			bv = v
			best = s
	return best


## 계략 창
static func on_scheme(w: World, kind: String, plotter: String, targets: Array) -> Dictionary:
	if who(w) == "":
		return {}
	if targets.is_empty():
		return _say("지금 이 꾀를 쓸 곳이 없습니다.")
	var best := []
	for t in targets.slice(0, 12):
		var b := best_plotter(w, kind, t)
		if b[0] != "" and (best.is_empty() or float(b[1]) > float(best[2])):
			best = [t, b[0], b[1]]
	if best.is_empty():
		return _say("돈이나 사람이 모자랍니다.", "", "warn")
	var tn: String = w.cname(best[0]) if w.chars.has(best[0]) else (w.pname(best[0]) if w.provs.has(best[0]) else "")
	if wit(w) < KEEN:
		return _say("해볼 만합니다." if float(best[2]) >= 0.5 else "잘 통할지 모르겠습니다.")
	var why: String = PLOY_WHY.get(kind, "")
	if best[1] != plotter and plotter != "":
		why = "%s 내면 가능성이 %s입니다" % [World.i_ga(w.cname(best[1])), _pc(best[2])]
	elif tn != "":
		why = "가장 잘 통할 곳은 %s입니다(%s)" % [tn, _pc(best[2])] + (" · " + why if why != "" else "")
	return _say("쓸 만한 꾀입니다." if float(best[2]) >= 0.55 else "반은 하늘에 맡기는 꾀입니다.", why, "good" if float(best[2]) >= 0.55 else "")


## 상 주기 창
static func on_reward(w: World) -> Dictionary:
	if who(w) == "":
		return {}
	var weak := w.chars_of(w.player).filter(func(x): return not w.is_lord(x) and int(w.chars[x].loyalty) < 70)
	weak.sort_custom(func(a, b): return int(w.chars[a].loyalty) < int(w.chars[b].loyalty))
	if weak.is_empty():
		return _say("모두 마음이 든든합니다.", "상보다 시설에 돈을 쓰십시오", "good")
	var c: Dictionary = w.chars[weak[0]]
	var risk := Turn.betray_chance(c)
	if wit(w) >= DEEP and risk > 0.0:
		return _say("%s 먼저 챙기십시오." % World.eul(c.name), "다음 달 떠날 가능성이 %s입니다. 야심이 큰 사람(%d)은 충성 %d 아래에서 흔들립니다" % [_pc(risk), int(c.amb), Turn.BETRAY_LOYALTY], "warn")
	return _say("%s 먼저 챙기십시오." % World.eul(c.name), "충성 %d로 가장 낮습니다" % int(c.loyalty))


## 곡식 사고팔기 창
static func on_trade(w: World) -> Dictionary:
	if who(w) == "":
		return {}
	var now := Rules.grain_price(w)
	var m := months_of_grain(w)
	var next := Rules.grain_price(w, w.now() + 1)
	var low := now
	var at := 0
	for i in range(1, 7):
		var p := Rules.grain_price(w, w.now() + i)
		if p < low:
			low = p
			at = i
	if m < 3.0:
		return _say("비싸도 사 두십시오.", "%d달 안에 곡식이 떨어집니다" % maxi(1, ceili(m)), "warn")
	if wit(w) < KEEN:
		return _say("지금은 비싼 때입니다." if now > Rules.GRAIN_PRICE * 1.15 else "값이 헐한 때입니다.")
	if at > 0 and low < now * 0.85:
		var mon := posmod(w.month - 1 + at, 12) + 1
		return _say("남거든 지금 파십시오.", "%d월이면 값이 %d금까지 내립니다" % [mon, roundi(low)])
	return _say("사 두기 좋은 때입니다." if next > now * 1.02 else "값이 바닥에 가깝습니다.", "다음 달에는 %d금입니다" % roundi(next), "good")


## 이동 창
static func on_move(w: World, from: String, to: String, troops: int) -> Dictionary:
	if who(w) == "" or wit(w) < 60:
		return {}
	var left := int(w.provs[from].troops) - troops
	var th := AI.threat(w, from, w.player)
	var bare := _bare(w, from, left) if troops > 0 else ""
	if bare != "":
		return _say("%s 지금 군사를 빼지 마십시오." % World.eun(w.pname(from)), bare, "warn")
	if th > float(left) * (1.0 + float(w.provs[from].wall) / 100.0) and th > 3000.0:
		return _say("%s 비게 됩니다." % World.i_ga(w.pname(from)), "이웃한 적이 %s명인데 남는 군사는 %s명입니다" % [Rules.fmt(int(th)), Rules.fmt(left)], "warn")
	var tt := AI.threat(w, to, w.player)
	var after := int(w.provs[to].troops) + troops
	var o := Raids.omen_at(w, to)
	if not o.is_empty() and troops > 0:
		var need := Raids.enough(w, o)
		if after >= need:
			return _say("이만하면 보고 돌아섭니다.", "%s의 군사가 %s명이 됩니다" % [w.pname(to), Rules.fmt(after)], "good")
		return _say("조금 더 보내십시오.", "%s에 %s명은 있어야 %s군이 돌아섭니다. 아직 %s명이 모자랍니다" % [w.pname(to), Rules.fmt(need), w.fname(o.by), Rules.fmt(need - after)], "warn")
	if tt > 0.0:
		return _say("앞줄을 두텁게 하는 일입니다.", "%s의 군사가 %s명이 되고, 이웃한 적은 %s명입니다" % [w.pname(to), Rules.fmt(after), Rules.fmt(int(tt))], "good" if float(after) > tt * 0.7 else "")
	return _say("옮겨도 탈이 없습니다." if th <= 0.0 else "남는 군사로도 막아 냅니다. 옮기셔도 됩니다.")


## 적이 쳐들어온 날: 맡길까, 몸소 막을까
static func on_defend(w: World, a: Dictionary, hold: float) -> Dictionary:
	if who(w) == "":
		return {}
	var walled := float(w.provs[a.to].wall) >= 50.0
	if hold >= 0.75:
		return _say("맡겨 두셔도 됩니다.", "이길 가능성이 %s입니다" % _pc(hold), "good")
	if hold >= 0.45:
		return _say("몸소 막으시는 편이 낫습니다.", "성벽 위에서 싸우면 적은 군사로도 버팁니다" if walled and wit(w) >= KEEN else "이길 가능성이 %s입니다" % _pc(hold))
	return _say("맡기면 잃습니다. 몸소 나서십시오.", "성문이 버티는 동안 사다리부터 밀어내십시오" if walled and wit(w) >= KEEN else "가능성은 %s뿐입니다" % _pc(hold), "warn")
