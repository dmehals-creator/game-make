class_name Contest
extends RefCounted
## 겨루어 얻는 사람: 찾아온 무장은 일기토, 문관은 설전(12/30 운영자의 말). 셈만 — 화면은 contest_view.gd, 말은 data/contest.json.
## 설계는 design.md 0-14절 「나」. 셈의 틀은 일기토(bout.gd)와 같다: 두 사람의 힘이 이길 몫을 정하고, 합마다 저울이 오간다.
## 설전의 힘은 지략 여섯에 매력 넷. 상대마다 잘 듣는 말과 싫어하는 말이 있다(理 이치 · 利 이익 · 志 뜻).

const PATH := "res://data/contest.json"
const WAR := 70                        # 무력이 이만하면 무장
const PEN := 70                        # 지략이나 정치가 이만하면 문관
const WAYS := ["理", "利", "志"]
const HEAR := 10.0                     # 잘 듣는 말이면 상대가 이만큼 누그러지고
const SHUN := 10.0                     # 싫어하는 말이면 우리가 이만큼 밀린다
const SOFT := 6.0                      # 한 번 겨룬 사람은 다음에 이만큼 누그러진다
const LAST := 2                        # 두 번 겨루고도 다시 온 사람은 더 겨루지 않고 든다
const STEPS := [0.30, 0.36, 0.42, 0.50, 2.0]          # 한 합에 저울이 움직이는 폭. 다섯째 합에서는 늘 끝난다
const MERIT := 3                       # 이긴 사람의 공

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = World._json(PATH)
	return _data


## 이 사람을 얻으려면: "duel" 일기토 · "debate" 설전 · "" 그냥 온다.
## 싸움 끝에 눈에 띈 사람(army) · 벗을 따라온 사람(with) · 제 물음이 있는 사람 · 포로 · 두 번 겨룬 사람은 겨루지 않는다
static func kind(w: World, cid: String, how := "guest") -> String:
	if not Guests.on(w) or how in ["army", "with"] or not Guests.ask(cid).is_empty():
		return ""
	var c: Dictionary = w.chars[cid]
	if c.status == "captive" or int(c.get("tries", 0)) >= LAST:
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


## by가 이 사람을 이길 몫. way = 설전의 방향("" = 말재주로만)
static func odds(w: World, by: String, cid: String, k: String, way := "") -> float:
	var la := 0.0
	var lb := SOFT * int(w.chars[cid].get("tries", 0))
	if k == "debate" and way != "":
		var h := hear(w, cid)
		lb += HEAR if way == h[0] else 0.0
		la += SHUN if way == h[1] else 0.0
	return BattleCalc.duel_odds(might(w, by, k), might(w, cid, k), la, lb)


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
	w.stats["bouts"] = int(w.stats.get("bouts", 0)) + (1 if b.win else 0)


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
