class_name Contest
extends RefCounted
## 겨루어 얻는 사람: 찾아온 무장은 일기토, 문관은 설전(12/30 운영자의 말). 셈만 — 화면은 contest_view.gd, 말은 data/contest.json.
## 설계는 design.md 0-14절 「나」와 0-15절. 맡긴 겨루기의 틀은 일기토(bout.gd)와 같다: 두 사람의 힘이 이길 몫을 정하고, 합마다 저울이 오간다.
## 설전(M4-9, 운영자: "이길 확률이 너무 높다 · 확률 표시 때문인 것 같다 · 더 어렵게"): 이길 몫을 보이지 않고, 상대의 말을 읽어 받아친다(Talk).
##   상대의 말 세 갈래  理 따진다 · 利 잇속을 잰다 · 志 뜻을 세운다. 따지면 뜻(志)으로, 재면 이치(理)로, 세우면 실속(利)으로 답해야 통한다
##   겉말과 속뜻        꾀 많은 사람은 겉말과 속이 다를 때가 있다. 나선 사람이나 책사의 지략이 높으면 낯빛에서 속이 보인다
##   여섯 마디          마음을 끝까지 열어야 이긴다. 말재주(지략 여섯에 매력 넷)가 한 마디의 무게를 정한다
##   지면               석 달 뒤에 조금 누그러져 다시 온다. 세 번째에도 못 얻으면 다른 나라로 간다

const PATH := "res://data/contest.json"
const WAR := 70                        # 무력이 이만하면 무장
const PEN := 70                        # 지략이나 정치가 이만하면 문관
const WAYS := ["理", "利", "志"]
const SOFT := 6.0                      # 한 번 겨룬 사람은 다음에 이만큼 누그러진다
const LAST := 3                        # 세 번 겨루어 못 얻으면 더 기다리지 않고 다른 나라로 간다
const TALK := "res://data/debate.json" # 설전의 말(tools/debate_data.py가 짠다)
const ANSWER := {"理": "志", "利": "理", "志": "利"}          # 통하는 답
const STEPS := [0.30, 0.36, 0.42, 0.50, 2.0]          # 한 합에 저울이 움직이는 폭. 다섯째 합에서는 늘 끝난다
const MERIT := 3                       # 이긴 사람의 공

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = World._json(PATH)
	return _data


## 이 사람을 얻으려면: "duel" 일기토 · "debate" 설전 · "" 그냥 온다.
## 싸움 끝에 눈에 띈 사람(army) · 벗을 따라온 사람(with) · 제 물음이 있는 사람 · 포로는 겨루지 않는다
static func kind(w: World, cid: String, how := "guest") -> String:
	if not Guests.on(w) or how in ["army", "with"] or not Guests.ask(cid).is_empty():
		return ""
	var c: Dictionary = w.chars[cid]
	if c.status == "captive":
		return ""
	if int(c["str"]) >= WAR:
		return "duel"
	return "debate" if int(c["int"]) >= PEN or int(c.pol) >= PEN else ""


static func might(w: World, cid: String, k: String) -> float:
	var c: Dictionary = w.chars[cid]
	return float(c["str"]) if k == "duel" else float(c["int"]) * 0.6 + float(c.cha) * 0.4


## 잘 듣는 말과 싫어하는 말. 표에 없는 사람은 의리와 야심으로
static func hear(w: World, cid: String) -> Array:
	var s := String(data().hear.get(cid, ""))
	if s.length() == 2:
		return [s[0], s[1]]
	var c: Dictionary = w.chars[cid]
	if int(c.amb) >= 40:
		return ["利", "志"]
	return ["志", "利"] if int(c.gi) >= 80 else ["理", "利"]


## 나설 수 있는 사람(이길 몫이 큰 차례로). 임금은 나서지 않는다 — 곁에 아무도 없을 때만. 한 달에 한 번씩.
## go = 재야의 사람에게 찾아가는 길(할 일을 쓰므로 이번 달에 움직인 사람은 못 간다)
static func seconds(w: World, _cid: String, k: String, go := false) -> Array:
	var out := []
	for x in w.chars_of(w.player):
		if not w.is_lord(x) and int(w.chars[x].get("bout", Plots.NEVER)) != w.now() and not (go and w.chars[x].acted):
			out.append(x)
	if out.is_empty() and not (go and w.chars[w.lord(w.player)].acted):
		out.append(w.lord(w.player))
	var v := {}
	for x in out:
		v[x] = might(w, x, k)
	out.sort_custom(func(a, b): return v[a] > v[b] if v[a] != v[b] else a < b)
	return out


## by가 이 사람을 이길 몫. 설전은 맡겼을 때의 몫이다(직접 받아치면 Talk가 정한다). way = 설전의 방향("" = 말재주로만)
static func odds(w: World, by: String, cid: String, k: String, way := "") -> float:
	var soft := SOFT * int(w.chars[cid].get("tries", 0))
	if k == "duel":
		return BattleCalc.duel_odds(might(w, by, k), might(w, cid, k), 0.0, soft)
	var d := might(w, by, k) - might(w, cid, k) + soft - 10.0
	if way != "":
		var h := hear(w, cid)
		d += 4.0 if way == h[0] else (-4.0 if way == h[1] else 0.0)
	return clampf(1.0 / (1.0 + exp(-d / 15.0)), 0.04, 0.8)


## 두 사람을 견준 말(숫자 대신)
static func weigh(w: World, by: String, cid: String, k: String) -> String:
	if k == "duel":
		var p := odds(w, by, cid, k)
		return "승산이 크다" if p >= 0.85 else "앞선다" if p >= 0.62 else "팽팽하다" if p >= 0.4 else "버겁다" if p >= 0.15 else "당해 내기 어렵다"
	var d := might(w, by, k) - might(w, cid, k)
	return "말재주가 한 수 위다" if d >= 12.0 else "말재주가 조금 앞선다" if d >= 4.0 else "말재주가 엇비슷하다" if d > -4.0 else "말재주가 조금 밀린다" if d > -12.0 else "말재주가 한 수 아래다"


## 책사가 읽은 마음(책사 자리가 비었으면 "")
static func read(w: World, cid: String) -> String:
	return String(hear(w, cid)[0]) if Court.holder(w, "advisor") != "" else ""


## 맡기면 나서는 사람과 방향 {kind, by, way, p}. 책사가 있으면 잘 듣는 말로, 없으면 어림으로
static func plan(w: World, cid: String, how := "guest") -> Dictionary:
	var k := kind(w, cid, how)
	if k == "":
		return {}
	var who := seconds(w, cid, k, how == "free")
	if who.is_empty():
		return {}
	var by: String = who[0]
	var way := ""
	if k == "debate":
		way = read(w, cid)
		if way == "":
			way = WAYS[absi(hash(cid + str(w.now()))) % 3]
	return {"kind": k, "by": by, "way": way, "p": odds(w, by, cid, k, way)}


## 맡긴 겨루기의 끝: plan에 win을 더해 돌려준다(겨룰 것이 없으면 빈 것)
static func auto(w: World, cid: String, how := "guest") -> Dictionary:
	var a := plan(w, cid, how)
	if not a.is_empty():
		a["win"] = w.roll(a.p)
	return a


## 겨룬 사람의 뒤: 이번 달에는 다시 나서지 않고, 이기면 공이 쌓인다. 진 뒤에는 상대가 조금 누그러진다
static func settle(w: World, cid: String, b: Dictionary) -> void:
	var by := String(b.get("by", ""))
	if not w.chars.has(by):
		return
	w.chars[by]["bout"] = w.now()
	if b.win:
		BattleCalc._merit(w, by, MERIT)
	else:
		w.chars[cid]["tries"] = int(w.chars[cid].get("tries", 0)) + 1
		if int(w.chars[cid].tries) >= LAST:
			depart(w, cid)
	w.stats["bouts"] = int(w.stats.get("bouts", 0)) + (1 if b.win else 0)


## 책사가 아뢰는 말투로
const POLITE := {"승산이 크다": "승산이 큽니다", "앞선다": "앞섭니다", "팽팽하다": "팽팽합니다", "버겁다": "버겁습니다", "당해 내기 어렵다": "당해 내기 어렵습니다",
	"말재주가 한 수 위다": "말재주가 한 수 위입니다", "말재주가 조금 앞선다": "말재주가 조금 앞섭니다", "말재주가 엇비슷하다": "말재주가 엇비슷합니다",
	"말재주가 조금 밀린다": "말재주가 조금 밀립니다", "말재주가 한 수 아래다": "말재주가 한 수 아래입니다"}


static func weigh_said(w: World, by: String, cid: String, k: String) -> String:
	return POLITE[weigh(w, by, cid, k)]


## 세 번 겨루어 마음을 얻지 못한 사람은 다른 나라로 간다(그 나라의 도읍에서 벼슬한다). 갈 나라가 없으면 숨는다
static func depart(w: World, cid: String) -> void:
	var c: Dictionary = w.chars[cid]
	var to := ""
	for f in w.factions:
		if f != w.player and w.alive(f) and Events.capital(w, f) != "" and not w.provs[Events.capital(w, f)].offmap and (to == "" or absi(hash(cid + f)) < absi(hash(cid + to))):
			to = f
	for k in ["back", "called", "coming"]:
		c.erase(k)
	c["known"] = true
	if to == "":
		c.status = "hidden"
		return
	c.faction = to
	c.orig = to
	c.status = "active"
	c.captor = ""
	c.at = Events.capital(w, to)
	c.loyalty = 80


## 못 얻은 뒤의 한마디: 석 달 뒤에 다시 오는가, 다른 임금에게 갔는가
static func after(w: World, cid: String, free := false) -> String:
	var c: Dictionary = w.chars[cid]
	if int(c.get("tries", 0)) >= LAST:
		return "더 기다리지 않고 %s에게 갔다" % w.cname(w.lord(c.faction)) if c.status == "active" and w.factions.has(c.faction) else "더 기다리지 않고 어디론가 떠났다"
	return "다음 달에 다시 찾아갈 수 있다" if free else "석 달 뒤에 다시 온다"


## 연대기의 한 줄
static func line(w: World, cid: String, b: Dictionary) -> String:
	var a := World.i_ga(w.cname(b.by))
	var what := "말을 몰고 나가 %s 겨루었다" if b.kind == "duel" else "%s 말로 겨루었다"
	return "%s %s. %s" % [a, what % World.wa(w.cname(cid)), "%s 고개를 숙였다." % World.i_ga(w.cname(cid)) if b.win else "%s 돌아섰다." % World.i_ga(w.cname(cid))]


## 겨룬 뒤 그 사람의 한마디(녹음이 있는 사람은 화면이 제 목소리로)
static func word(cid: String, k: String, win: bool) -> String:
	var d := data()
	if win and d["yield"].has(cid):
		return d["yield"][cid]
	var pool: Array = (d.yields if win else d.leave)[k]
	return pool[absi(hash(cid)) % pool.size()]


## 맡긴 겨루기의 줄에 이름을 넣는다: {a이} {a의} {b이} {b의} {b을}
static func fill(t: String, a: String, b: String) -> String:
	for x in [["a", a], ["b", b]]:
		t = t.replace("{%s이}" % x[0], World.i_ga(x[1])).replace("{%s의}" % x[0], x[1] + "의").replace("{%s을}" % x[0], World.eul(x[1]))
	return t


# ---------- 한 판 ----------
## 합마다 저울이 오간다. g −1 … +1, 끝까지 기울면 끝. 도중에 방향을 바꿀 수 있다(way).
## 저울이 어떤 폭으로 오가든 온 판의 이길 몫은 odds와 같다
class Match:
	var w: World
	var cid := ""
	var by := ""
	var kind := ""
	var way := ""
	var g := 0.0
	var n := 0
	var over := 0                      # 1 이김 · −1 짐
	var rng := RandomNumberGenerator.new()

	func _init(world: World, who: String, second: String, k: String, d: String, dice: int) -> void:
		w = world
		cid = who
		by = second
		kind = k
		way = d
		rng.seed = dice

	func _l() -> float:
		var p := Contest.odds(w, by, cid, kind, way)
		return log(p / (1.0 - p))

	## 지금 저울에서 끝내 이길 몫
	func chance() -> float:
		if over != 0:
			return 1.0 if over > 0 else 0.0
		var l := _l()
		if absf(l) < 0.001:
			return (1.0 + g) * 0.5
		return clampf((exp(l) - exp(-l * g)) / (exp(l) - exp(-l)), 0.0, 1.0)

	## 이 말을 듣는 낯빛: hear · mid · shun(일기토면 "")
	func mood() -> String:
		if kind != "debate":
			return ""
		var h := Contest.hear(w, cid)
		return "hear" if way == h[0] else ("shun" if way == h[1] else "mid")

	func strike() -> bool:
		var l := _l()
		var s: float = Contest.STEPS[mini(n, Contest.STEPS.size() - 1)]
		var up := minf(s, 1.0 - g)
		var dn := minf(s, 1.0 + g)
		var p := dn / (up + dn) if absf(l) < 0.001 else (exp(l * dn) - 1.0) / (exp(l * dn) - exp(-l * up))
		var won := rng.randf() < p
		g = clampf(g + (up if won else -dn), -1.0, 1.0)
		n += 1
		over = 1 if g > 0.999 else (-1 if g < -0.999 else 0)
		return won

	func result() -> Dictionary:
		return {"kind": kind, "by": by, "way": way, "win": over > 0}


# ---------- 직접 하는 설전 ----------
static var _talk := {}


static func talk() -> Dictionary:
	if _talk.is_empty():
		_talk = World._json(TALK)
	return _talk


## 설전에서 꺼낼 수 있는, 그 사람이 지닌 보물
static func tools(w: World, by: String) -> Array:
	return Encounters.relics_of(w, by).filter(func(r): return talk().tools.has(r))


## 상대의 말을 읽고 받아치는 한 판. heart = 상대의 마음(0 닫혔다 … 1 다 열렸다)
class Talk extends Match:
	const SPAN := 6                        # 여섯 마디 안에 마음을 다 열어야 한다
	const START := 0.23                    # 처음의 마음. 다시 온 사람은 AGAIN만큼 더 열려 있다
	const AGAIN := 0.07
	const HIT := 0.185                     # 통한 말
	const SAME := 0.03                     # 같은 말
	const MISS := 0.16                     # 빗나간 말
	const END := 1.4                       # 마지막 한마디의 무게
	const TOOL := 1.2                      # 보물을 꺼내 든 말
	const SECS := [30.0, 20.0, 13.0]       # 대답할 틈(난이도마다)

	var heart := START
	var now := {}                          # 지금의 말 {id, say, word 겉말의 갈래, real 속뜻, face 낯빛, read 속이 보였는가, by 읽은 사람}
	var used := []                         # 꺼낸 보물
	var open := false                      # 병서를 폈다: 속이 늘 보인다
	var log := []                          # [{real, gave, how}]
	var level := 1

	func _init(world: World, who: String, second: String, dice: int, lv := 1) -> void:
		super(world, who, second, "debate", "", dice)
		level = clampi(lv, 0, 2)
		heart = START + AGAIN * int(w.chars[cid].get("tries", 0)) + [0.06, 0.0, -0.04][level]
		g = heart * 2.0 - 1.0

	func secs() -> float:
		return SECS[level]

	## 한 마디의 무게: 말재주의 차이
	func skill() -> float:
		return clampf(1.0 + (Contest.might(w, by, "debate") - Contest.might(w, cid, "debate")) / 80.0, 0.65, 1.16)

	## 겉말과 속이 다를 몫: 꾀 많은 사람일수록
	func sly() -> float:
		return clampf(0.16 + (float(w.chars[cid]["int"]) - 60.0) * 0.011, 0.08, 0.5) * [0.6, 1.0, 1.15][level]

	## 속을 읽어 주는 사람: 나선 사람과 책사 가운데 지략이 높은 쪽
	func reader() -> String:
		var a := Court.holder(w, "advisor")
		return a if a != "" and a != by and int(w.chars[a]["int"]) > int(w.chars[by]["int"]) else by

	func sight() -> float:
		return 1.0 if open else clampf(0.4 + (float(w.chars[reader()]["int"]) - float(w.chars[cid]["int"])) / 70.0 + [0.15, 0.0, -0.08][level], 0.1, 0.85)

	## 상대가 입을 연다
	func next() -> Dictionary:
		var d := Contest.talk()
		var h := Contest.hear(w, cid)
		var own: Array = d.asks.filter(func(a): return a.has("who") and cid in a.who and _fits(a)) if n == 0 else []
		var real := ""
		var word := ""
		var a := {}
		if not own.is_empty():
			a = own[0]
			real = a.way
			word = a.way
		else:
			# 좋아하는 말이 통할 물음을 더 자주 한다: 그 사람을 알면 실마리가 된다
			var u := rng.randf()
			var ans: String = h[0] if u < 0.45 else (h[1] if u >= 0.78 else Contest.WAYS.filter(func(x): return not x in h)[0])
			for k in Contest.ANSWER:
				if Contest.ANSWER[k] == ans:
					real = k
			word = real
			if rng.randf() < sly() * (0.5 if n == 0 else 1.0):
				word = Contest.WAYS.filter(func(x): return x != real)[rng.randi() % 2]
			a = _pick(word)
		var read := rng.randf() < sight()
		var pool: Array = d.face["none" if not read else ("same" if word == real else real)]
		now = {"id": a.id, "say": a.say, "a": a, "word": word, "real": real, "read": read, "by": reader(), "face": pool[rng.randi() % pool.size()]}
		return now

	## 그 나라 사람 앞에서 할 수 있는 말인가(not = 그 나라에는 하지 않는다 · for = 그 나라에만 한다)
	func _fits(a: Dictionary) -> bool:
		return not w.player in a.get("not", []) and (not a.has("for") or w.player in a.get("for"))

	## 요즘 하지 않은 말 하나(w.flags.talked에 적어 둔다)
	func _pick(word: String) -> Dictionary:
		var said: Array = w.flags.get("talked", [])
		var all: Array = Contest.talk().asks.filter(func(a): return a.way == word and not a.has("who") and _fits(a))
		var fresh := all.filter(func(a): return not a.id in said)
		if fresh.is_empty():
			fresh = all.filter(func(a): return said.is_empty() or a.id != said[-1])
		var a: Dictionary = fresh[rng.randi() % fresh.size()]
		said = said.filter(func(x): return x != a.id) + [a.id]
		w.flags["talked"] = said.slice(-27)
		return a

	## 받아친다. gave = 理 · 利 · 志 · ""(말문이 막혔다) · "tool:보물". {how: hit · same · miss · late · open, d: 마음이 움직인 폭, say: 우리의 말, back: 상대의 대꾸}
	func give(gave: String) -> Dictionary:
		var d := Contest.talk()
		var real: String = now.real
		var out := {"how": "", "d": 0.0, "say": "", "back": "", "gave": gave}
		if gave.begins_with("tool:"):
			var r := gave.trim_prefix("tool:")
			var t: Dictionary = d.tools[r]
			used.append(r)
			out.say = t.say
			if t.get("eye", false):          # 속이 보이게 되고, 말은 다시 고른다
				open = true
				now.read = true
				var pool: Array = d.face["same" if now.word == real else real]
				now.face = pool[rng.randi() % pool.size()]
				out.how = "open"
				return out
			out.how = "hit"
			out.d = HIT * skill() * TOOL * _taste(t.way)
		elif gave == "":
			out.how = "late"
			out.d = -MISS / skill()
		else:
			out.say = now.a[gave]
			out.how = "hit" if gave == Contest.ANSWER[real] else ("same" if gave == real else "miss")
			out.d = HIT * skill() * _taste(gave) if out.how == "hit" else (SAME if out.how == "same" else -MISS / skill())
		if n == SPAN - 1:
			out.d *= END
		var back: Array = d.late if out.how == "late" else d.same if out.how == "same" else d[out.how][real]
		out.back = back[rng.randi() % back.size()]
		heart = clampf(heart + out.d, 0.0, 1.0)
		if heart > 0.995:
			heart = 1.0
		log.append({"real": real, "gave": gave, "how": out.how})
		n += 1
		g = heart * 2.0 - 1.0
		over = 1 if heart >= 1.0 else (-1 if heart <= 0.0 or n >= SPAN else 0)
		return out

	## 그 사람이 좋아하는 말로 통하면 더 크게, 싫어하는 말이면 작게
	func _taste(way: String) -> float:
		var h := Contest.hear(w, cid)
		return 1.25 if way == h[0] else (0.8 if way == h[1] else 1.0)

	## 사람이 읽을 수 있는 것만으로 고른 가장 나은 답(시험과 「남은 말을 맡긴다」): 속이 보이면 속뜻, 아니면 겉말
	func wise() -> String:
		return Contest.ANSWER[now.real if now.read else now.word]

	func strike() -> bool:
		next()
		return String(give(wise()).how) == "hit"

	func result() -> Dictionary:
		return {"kind": "debate", "by": by, "way": "", "win": over > 0, "good": log.filter(func(x): return x.how == "hit").size(), "n": n}
