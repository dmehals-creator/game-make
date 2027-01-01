## 싸움 계산(맡기기). 병력 × 훈련 × 장수 × 성벽으로 힘을 견주고, 여러 합에 걸쳐 피해와 사기를 깎아 먼저 무너진 쪽이 진다.
## 직접 싸우기는 prepare_direct()로 전장 설정을 만들고, 전투 장면이 끝나면 apply_direct()로 결과를 넣는다.
class_name BattleCalc
extends RefCounted

const ROUNDS := 8
const LOSS := 0.10       # 한 합에 잃는 병사 비율의 바탕
const ROUT := 25.0       # 사기가 이 아래면 무너진다
const MAX_LIEUTS := 2
## 치는 쪽이 지나온 길: 험한 길은 지쳐서 힘이 준다(기습이면 그대로)
const ROAD_ATTACK := {"old": 0.85, "plank": 0.85, "mountain": 0.9, "ford": 0.9, "pass": 0.8}
## 지키는 쪽의 땅: 길목·산성은 지키기 좋다(기습이면 그대로)
const TERRAIN_DEF := {"pass": 1.2, "mountain": 1.1}
## 싸움마다 한 번 굴리는 운(바람·사기·우연). 힘이 비슷하면 결과가 갈리고, 크게 앞서면 거의 이긴다.
const FORTUNE := 0.12
## 영웅(한신)이 공을 쌓으면 직접 싸울 때 세진다: [필요한 공, 열쇠, 알림]
const HERO_PERKS := [[8, "hp", "체력 +15%"], [18, "momentum", "기세가 더 빨리 찬다"], [30, "heavy", "강공격이 더 아프다(+20%)"],
	[44, "volley", "쇠뇌 일제사격을 더 자주 쏜다"], [60, "hp2", "체력 +15% 더"]]


## 이 공으로 얻은 힘들: [[필요한 공, 열쇠, 알림], ...]
static func hero_perks(merit: int) -> Array:
	return HERO_PERKS.filter(func(p): return merit >= int(p[0]))


## 장수가 군사를 부리는 솜씨(통솔): 무력보다 지략을 조금 더 본다
static func lead(c: Dictionary) -> float:
	return 0.4 * float(c["str"]) + 0.6 * float(c["int"])


## 부장으로서의 힘: 칼을 쓰는 사람은 무력, 꾀를 쓰는 사람은 지략(높은 쪽)
static func might(c: Dictionary) -> float:
	return maxf(float(c["str"]), float(c["int"]))


## "무95" 또는 "지99"
static func might_text(c: Dictionary) -> String:
	return "무%d" % int(c["str"]) if int(c["str"]) >= int(c["int"]) else "지%d" % int(c["int"])


## 그 편에서 꾀가 가장 밝은 사람: {id, name, wit}. 아무도 없으면 wit 0
static func sharpest(w: World, side: Dictionary) -> Dictionary:
	var out := {"id": "", "name": "", "wit": 0.0}
	for x in [side.get("leader", "")] + Array(side.get("lieuts", [])):
		if x != "" and w.chars.has(x) and float(w.chars[x]["int"]) > float(out.wit):
			out = {"id": x, "name": w.cname(x), "wit": float(w.chars[x]["int"])}
	return out


static func _skills(w: World, side: Dictionary) -> Array:
	var out := []
	var l: String = side.get("leader", "")
	if l != "" and w.chars.has(l):
		out.append(w.chars[l].skill)
	for x in side.get("lieuts", []):
		if w.chars.has(x):
			out.append(w.chars[x].skill)
	return out


static func _leader_skill(w: World, side: Dictionary) -> String:
	var l: String = side.get("leader", "")
	return w.chars[l].skill if l != "" and w.chars.has(l) else ""


## 한 편의 힘. side = {troops, train, leader, lieuts, attacking, terrain, road, wall, surprise}
static func power(w: World, side: Dictionary, troops: float) -> float:
	var p := troops * (0.6 + float(side.train) / 100.0)
	var m := 1.0
	var l: String = side.get("leader", "")
	if l != "" and w.chars.has(l):
		m += (lead(w.chars[l]) - 50.0) / 120.0
	var lb := 0.0
	for x in side.get("lieuts", []):
		if w.chars.has(x):
			lb += maxf(0.0, (might(w.chars[x]) - 50.0) / 400.0)
	m += minf(lb, 0.25)
	var sk := _skills(w, side)
	var ls := _leader_skill(w, side)
	var attacking: bool = side.get("attacking", false)
	var terrain: String = side.get("terrain", "plain")
	if attacking and "charge" in sk:
		m *= 1.10
	if not attacking and ls == "defend":
		m *= 1.15
	if "cavalry" in sk and terrain in ["plain", "city"]:
		m *= 1.10
	if side.get("faction", "") == w.player and not w.old:
		if not side.has("folk"):
			side["folk"] = _folk(w, side, sk)          # 한 싸움에 한 번만 센다
		m *= float(side.folk)
	if "baiyue" in sk and terrain in ["river", "forest"]:
		m *= 1.10
	if attacking and "raider" in sk:
		m *= 1.05
	if ls == "overlord":
		m *= 1.30
	if "bayu" in sk and (side.get("road", "") in ["mountain", "old", "plank"] or terrain == "mountain"):
		m *= 1.10
	if ls == "many":
		m *= 1.0 + clampf((troops - 10000.0) / 10000.0 * 0.05, 0.0, 0.25)
	if "crossbow" in sk:
		m *= 1.05
	if side.get("forge", false):
		m *= 1.0 + Rules.FORGE_POWER
	if not attacking:
		if side.get("surprise", false):
			m *= 0.7
		else:
			m *= 1.0 + float(side.get("wall", 0.0)) / 100.0
			m *= 1.0 + float(side.get("sight", 0.0))        # 험한 명물(성고의 벼랑 …)
			m *= float(TERRAIN_DEF.get(terrain, 1.0))
	elif not side.get("surprise", false):
		m *= float(ROAD_ATTACK.get(side.get("road", ""), 1.0))
	if side.get("trapped", false):
		m *= Plots.TRAP_POWER
	m *= float(side.get("blunt", 1.0))                 # 관문 · 요새 앞에서 무뎌진 적
	m *= 1.0 + Court.boon(w, side.get("faction", ""), "general")        # 대장군(court.gd)
	return p * m * float(side.get("vigor", 1.0))       # 지친 군대(hegemon.gd의 지침)


## 사람과 고을에서 오는 힘(guests.json의 재주 · 결 · 큰 공사)
static func _folk(w: World, side: Dictionary, sk: Array) -> float:
	var m := 1.0 + float(side.get("drill", 0.0))
	if Rules.work_at(w, "武") != "":
		m *= 1.05
	if side.get("forge", false) and Rules.has_skill_in(w, w.player, "iron"):
		m *= 1.0 + Rules.FORGE_POWER * 0.5
	if side.get("attacking", false) and "cavalry" in sk and Rules.has_skill_in(w, w.player, "herds"):
		m *= 1.05
	if "guard" in sk and w.lord(w.player) in [side.get("leader", "")] + Array(side.get("lieuts", [])):
		m *= 1.08
	return m


static func morale0(w: World, side: Dictionary) -> float:
	var m := 45.0 + float(side.train) / 2.0
	var l: String = side.get("leader", "")
	if l != "" and w.chars.has(l):
		m += (float(w.chars[l].cha) - 50.0) / 5.0
	m = clampf(m, 30.0, 95.0)
	if side.get("sung", false):
		m -= Plots.SUNG_MORALE
	if side.get("trapped", false):
		m -= Plots.TRAP_MORALE
	return m


## 싸움 한 번. 이긴 쪽("att"/"def")과 남은 병사를 돌려준다. rng를 따로 주면 미리 굴려 보기에 쓴다.
static func fight(w: World, att: Dictionary, def: Dictionary, rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = w.rng
	var at := float(att.troops)
	var dt := float(def.troops)
	if dt < 1.0:
		return {"win": true, "att_left": int(at), "def_left": 0, "rounds": 0, "routed": "def", "att_start": int(at), "def_start": 0}
	var am := morale0(w, att)
	var dm := morale0(w, def)
	var a_sk := _skills(w, att)
	var d_sk := _skills(w, def)
	if "climber" in a_sk and float(def.get("wall", 0.0)) >= 50.0:
		def = def.duplicate()
		def.wall = float(def.wall) * 0.8            # 등성: 성벽의 힘을 다섯에 하나 덜어 낸다
	var heal := 1.0
	if not w.old and w.player in [att.get("faction", ""), def.get("faction", "")]:
		if not att.has("heal"):
			att["heal"] = 0.94 if Rules.has_skill_in(w, w.player, "healer") else 1.0
		heal = float(att.heal)
	var a_overlord := _leader_skill(w, att) == "overlord"
	var d_overlord := _leader_skill(w, def) == "overlord"
	var fa := exp(rng.randfn(0.0, FORTUNE))
	var fd := exp(rng.randfn(0.0, FORTUNE))
	var rounds := 0
	var winner := ""
	var routed := ""
	while rounds < ROUNDS:
		rounds += 1
		var A := power(w, att, at) * fa
		var D := power(w, def, dt) * fd
		var share := A / maxf(A + D, 1.0)
		var j := rng.randf_range(0.85, 1.15)
		var al := at * LOSS * (1.0 - share) * j * (0.9 if "veteran" in a_sk else 1.0) * (heal if att.get("faction", "") == w.player else 1.0)
		var dl := dt * LOSS * share * (2.0 - j) * (0.9 if "veteran" in d_sk else 1.0) * (heal if def.get("faction", "") == w.player else 1.0)
		at = maxf(0.0, at - al)
		dt = maxf(0.0, dt - dl)
		am -= al / maxf(at + al, 1.0) * 150.0 + maxf(0.0, 0.5 - share) * 24.0 + (3.0 if d_overlord else 0.0)
		dm -= dl / maxf(dt + dl, 1.0) * 150.0 + maxf(0.0, share - 0.5) * 24.0 + (3.0 if a_overlord else 0.0)
		if dm < ROUT or dt < 1.0:
			winner = "att"
			routed = "def"
			break
		if am < ROUT or at < 1.0:
			winner = "def"
			routed = "att"
			break
	if winner == "":
		winner = "def"  # 성을 끝내 지켜 냄: 치던 쪽이 물러난다
	if routed == "def":
		dt *= 1.0 - (0.25 if "cavalry" in a_sk else 0.15)
	elif routed == "att":
		at *= 1.0 - (0.2 if "cavalry" in d_sk else 0.1) - (0.2 if att.get("trapped", false) else 0.0)
	return {"win": winner == "att", "att_left": int(at), "def_left": int(dt), "rounds": rounds, "routed": routed,
		"att_start": int(att.troops), "def_start": int(def.troops)}


## 땅을 지키는 편: 그 땅의 병사와 장수(가장 잘 부리는 장수가 대장, 무력이나 지략이 높은 둘이 부장)
static func defender_side(w: World, pid: String, surprise: bool = false) -> Dictionary:
	var p: Dictionary = w.provs[pid]
	var cs := w.chars_at(pid, p.owner).filter(func(x): return not Plots.shut(w, x))
	var leader := ""
	var best := -1.0
	for cid in cs:
		var v := lead(w.chars[cid])
		if v > best:
			best = v
			leader = cid
	var rest := cs.filter(func(x): return x != leader)
	rest.sort_custom(func(a, b): return might(w.chars[a]) > might(w.chars[b]))
	var side := {"faction": p.owner, "troops": int(p.troops), "train": float(p.train), "leader": leader,
		"lieuts": rest.slice(0, MAX_LIEUTS), "attacking": false, "terrain": p.terrain, "wall": float(p.wall),
		"surprise": surprise, "forge": Rules.count(p, "forge") > 0, "sight": Rules.sight_v(w, pid, "defend"), "sung": p.owner != w.player and Plots.sung(w, pid)}
	if p.owner == w.player:
		side["drill"] = Rules.style_v(w, pid, "power")
	if Hegemon.here(w, pid):
		# 항우의 본군이 머무는 성: 지키던 군사에 본군이 더해지고, 패왕이 몸소 이끈다
		var k := Hegemon.share(w, pid)
		side.troops = int(p.troops) + int(w.chu_army.troops)
		side.train = float(p.train) * (1.0 - k) + float(w.chu_army.train) * k
		side.vigor = 1.0 - k * (1.0 - Hegemon.vigor(w))
		var lord := w.lord(p.owner)
		if lord in cs:
			side.leader = lord
			var others := cs.filter(func(x): return x != lord)
			others.sort_custom(func(a, b): return might(w.chars[a]) > might(w.chars[b]))
			side.lieuts = others.slice(0, MAX_LIEUTS)
	return side


static func attacker_side(w: World, a: Dictionary) -> Dictionary:
	var p: Dictionary = w.provs[a.to]
	return {"faction": a.faction, "troops": int(a.troops), "train": float(a.train), "leader": a.get("leader", ""),
		"lieuts": a.get("lieuts", []), "attacking": true, "terrain": p.terrain, "road": a.get("road", ""),
		"surprise": a.get("surprise", false), "forge": a.get("forge", false), "trapped": a.get("trapped", false),
		"vigor": a.get("vigor", 1.0), "drill": a.get("drill", 0.0), "blunt": blunt(w, a)}


## 관문의 결은 쳐들어온 적의 힘을 다섯에 하나 덜고, 요새는 이웃 땅까지 열에 하나 던다
static func blunt(w: World, a: Dictionary) -> float:
	if a.faction == w.player or not w.is_mine(a.to) or w.old:
		return 1.0
	var k := 1.0 + Rules.style_v(w, a.to, "siege")
	var fort := Rules.work_at(w, "關")
	return k * (0.9 if fort != "" and (fort == a.to or a.to in w.neighbors(fort)) else 1.0)


## 미리 굴려 본 이길 가능성(0~1). 게임의 주사위는 건드리지 않는다.
static func odds(w: World, a: Dictionary, tries: int = 40) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([a.to, a.troops, a.get("leader", ""), w.now()])
	var att := attacker_side(w, a)
	var def := defender_side(w, a.to, a.get("surprise", false))
	var wins := 0
	for i in tries:
		if fight(w, att, def, rng).win:
			wins += 1
	return float(wins) / float(tries)


## 공격 하나를 끝까지(맡기기): 싸우고, 땅을 넘기고, 장수를 잡거나 놓친다.
## a = {faction, from, to, troops, train, leader, lieuts, road, surprise} — 병사는 이미 출발한 땅에서 빠져 있다.
static func resolve(w: World, a: Dictionary) -> Dictionary:
	var att := attacker_side(w, a)
	var def := defender_side(w, a.to, a.get("surprise", false))
	var r := fight(w, att, def)
	apply(w, a, r, def)
	r["bout"] = bout(w, a, r, def)
	r["wall0"] = float(def.get("wall", 0.0))
	Guests.after_battle(w, a, r)
	Court.sync(w)                    # 싸움에서 잃은 사람의 벼슬자리를 비운다
	return r


## 일기토에서 무력 a가 무력 b를 이길 몫(특별한 일이 없을 때). 아흔이 넘는 사람은 아흔이 못 되는 사람에게 거의 지지 않는다(12/30 운영자).
## 같은 쪽끼리는 차이 다섯이면 6할, 열이면 8할. 싸움터의 일기토(src/battle/bout.gd)와 맡긴 싸움의 소식이 함께 쓴다.
## la · lb = 상처와 지침으로 깎인 무력. 아흔이 넘는 사람은 깎여도 그 힘이 한꺼번에 사라지지 않는다(열이 깎이면 98%가 84%로)
const SAP := 0.25

static func duel_odds(a: float, b: float, la := 0.0, lb := 0.0) -> float:
	var d := (a - la) - (b - lb)
	var w := minf(0.96, 0.5 + 0.016 * absf(d) + 0.0014 * d * d)
	if d < 0.0:
		w = 1.0 - w
	if a >= 90.0 and b < 90.0:
		w = maxf(w, minf(0.99, 1.0 / (1.0 + exp(-4.184 + SAP * (la - lb)))))
	elif b >= 90.0 and a < 90.0:
		w = minf(w, maxf(0.01, 1.0 / (1.0 + exp(4.184 - SAP * (lb - la)))))
	return w


## 맡긴 싸움에서도 무력이 높은 장수는 적장과 겨룬다: 보고에 한 줄. 셈에는 들지 않고(난수도 쓰지 않는다) 이미 정해진 적장의 끝에 말을 맞춘다
const BRAVE := 84

static func bout(w: World, a: Dictionary, r: Dictionary, def: Dictionary) -> String:
	var att: bool = a.faction == w.player
	if bool(r.win) != att or not att and r.def_faction != w.player:
		return ""
	var foe: String = r.def_leader if att else r.att_leader
	if foe == "" or foe == "xiangyu" or not w.chars.has(foe):
		return ""
	var best := ""
	for cid in r.ours:
		if w.chars.has(cid) and int(w.chars[cid]["str"]) >= BRAVE and (best == "" or int(w.chars[cid]["str"]) > int(w.chars[best]["str"])):
			best = cid
	if best == "":
		return ""
	var odds := roundi(80.0 * duel_odds(float(w.chars[best]["str"]), float(w.chars[foe]["str"])))
	if absi(hash("일기토 %d %d %s" % [w.rng.seed, w.now(), a.to])) % 100 >= odds:
		return ""
	var end := "밀려 말머리를 돌렸다"
	if foe in r.captured:
		end = "져 사로잡혔다"
	elif foe in r.killed:
		end = "져 쓰러졌다"
	elif foe in r.fled:
		end = "져 달아났다"
	return "%s 적장과 일기토를 벌였다 — %s %s" % [World.i_ga(w.cname(best)), World.i_ga(w.cname(foe)), end]


## 철마다의 날씨(백에 몇): 봄 3~5월 · 여름 6~8월 · 가을 9~11월 · 겨울 12~2월. 날씨가 싸움에 하는 일은 src/battle/weather.gd
const SKIES := [
	{"clear": 40, "mist": 22, "rain": 20, "sand": 10, "dusk": 8},
	{"clear": 42, "rain": 40, "mist": 4, "dusk": 14},
	{"clear": 44, "mist": 20, "dusk": 18, "sand": 12, "rain": 6},
	{"clear": 32, "snow": 44, "sand": 14, "dusk": 10},
]


## 그달 그 땅의 날씨. 판(씨앗)·달·땅으로만 정해져서 다시 물어도 같다. 산과 강가는 안개가 잦고 모래바람이 없다.
static func sky(w: World, to: String) -> String:
	# 기원전 205년 4월 팽성: "큰바람이 서북쪽에서 일어 나무를 꺾고 … 모래와 돌을 날려 낮이 어두웠다"(『사기』 항우본기)
	if to == "pengcheng" and w.now() == World.key(-205, 4):
		return "sand"
	var odds_of: Dictionary = SKIES[posmod(w.month - 3, 12) / 3].duplicate()
	if w.provs[to].terrain in ["mountain", "pass", "river"]:
		odds_of["mist"] = int(odds_of.get("mist", 0)) + 14
		odds_of.erase("sand")
	var all := 0
	for k in odds_of:
		all += int(odds_of[k])
	var r := absi(hash("날씨 %d %d %s" % [w.rng.seed, w.now(), to])) % all
	for k in odds_of:
		r -= int(odds_of[k])
		if r < 0:
			return k
	return "clear"


## 대계(수공·화공)를 벌일 수 있는 땅. 강은 늘 흐르고, 갈대는 가을부터 이른 봄까지만 말라 있다.
## 폐구는 실제로 물에 잠겨 떨어진 성이다("물을 끌어 폐구에 대니 폐구가 항복했다" — 『사기』 고조본기)
const GROUND := {"feiqiu": "river", "jiangzhou": "river", "luoyang": "river", "pingyang": "river",
	"haozhi": "reeds", "yueyang": "reeds", "xianyang": "reeds", "chengdu": "reeds", "pengcheng": "reeds",
	# 형양 205: 물은 하수·범수·제수·수수·사수·육수, 갈대는 광무산 아래 강가와 정도·진의 늪가
	"anyi": "river", "chenggao": "river", "lixia": "river", "suiyang": "river", "xiapi": "river", "wan": "river",
	"xingyang": "reeds", "dingtao": "reeds", "chen": "reeds",
	# 온 천하 한 장(12/27): 강릉은 장강, 육은 비수, 수무는 하수 북쪽 기슭, 임치는 치수. 회계는 태호의 갈대밭
	"jiangling": "river", "lu": "river", "xiuwu": "river", "linzi": "river", "kuaiji": "reeds"}

static func ground(w: World, to: String) -> String:
	var g: String = GROUND.get(to, "")
	return "" if g == "reeds" and w.month > 3 and w.month < 8 else g


## 출병 창에 보일 한 줄("" = 없음)
static func ground_line(w: World, to: String) -> String:
	var s := sky(w, to)
	match ground(w, to):
		"river":
			return "강을 끼고 싸운다 — 직접 싸우면 대계 「수공」을 쓸 수 있다" if s != "snow" else "강을 끼고 싸우지만 얼어붙었다 — 수공은 쓸 수 없다"
		"reeds":
			return "마른 갈대밭이 있다 — 직접 싸우면 대계 「화공」을 쓸 수 있다" if not s in ["rain", "snow", "mist"] else "마른 갈대밭이 있지만 젖었다 — 화공은 쓸 수 없다"
	return ""


## 지키는 적장이 몰래 꾸며 둔 대계: 꾀가 밝을수록 잦다. 판·달·땅으로만 정해져 다시 물어도 같다
## lv = 난이도. 여기서 Game을 부르면 화면 없는 모의 시험(tests/strategy_sim.gd)이 통째로 멈추므로 부르는 쪽이 넘긴다
static func foe_grand(w: World, to: String, leader: String, lv: int) -> String:
	if leader == "" or not w.chars.has(leader) or lv == 0:
		return ""
	var odds := clampf((float(w.chars[leader]["int"]) - 40.0) * 0.011, 0.08, 0.5) * (1.3 if lv == 2 else 1.0)
	if absi(hash("대계 %d %d %s" % [w.rng.seed, w.now(), to])) % 1000 >= int(odds * 1000.0):
		return ""
	return {"river": "flood", "reeds": "blaze"}.get(ground(w, to), "")


## 직접 싸울 전장 설정(전투 장면에 넘김). 땅 모양·병력·적장.
## ratio = 지키는 쪽의 힘 ÷ 치는 쪽의 힘(병력·훈련·장수·성벽·길까지, 맡기기와 같은 셈) — 직접 싸울 때 적의 수가 이것을 따른다.
static func prepare_direct(w: World, a: Dictionary, lv: int = 1) -> Dictionary:
	var def := defender_side(w, a.to, a.get("surprise", false))
	var att := attacker_side(w, a)
	var ratio := power(w, def, maxf(1.0, float(def.troops))) / maxf(1.0, power(w, att, maxf(1.0, float(att.troops))))
	var p: Dictionary = w.provs[a.to]
	var kind := "field"
	if not a.get("surprise", false) and float(p.wall) >= 50.0:
		kind = "siege"
	if a.get("surprise", false) or a.get("trapped", false):
		kind = "ambush"
	return {"sung": def.sung, "trapped": a.get("trapped", false), "sky": sky(w, a.to), "kind": kind, "terrain": p.terrain, "prov": a.to, "att_troops": int(a.troops), "def_troops": int(def.troops),
		"att_train": float(a.train), "def_train": float(def.train), "enemy_leader": def.leader, "enemy_lieuts": def.lieuts,
		"att_wit": sharpest(w, att), "def_wit": sharpest(w, def), "att_vigor": float(att.get("vigor", 1.0)), "def_vigor": float(def.get("vigor", 1.0)),
		"ground": ground(w, a.to) if kind != "ambush" else "", "foe_grand": foe_grand(w, a.to, def.leader, lv) if kind != "ambush" else "",
		"ratio": ratio, "odds": odds(w, a)}


## 성을 두고 싸울 때의 준비(src/battle/preps.gd): 같은 달 같은 땅이면 지도의 창과 싸움터가 같은 답을 낸다
static func prep_seed(w: World, a: Dictionary) -> int:
	return hash([a.to, a.get("faction", ""), a.get("from", ""), w.now()]) & 0x7fffffff


## 준비의 값을 치를 주머니. 한 달 더 에워싸면 온 군사가 먹는 곡식이 든다
static func purse(w: World, a: Dictionary) -> Dictionary:
	return {"gold": int(w.factions[w.player].gold), "grain": w.grain(), "month_grain": int(int(a.troops) * Rules.GRAIN_PER_TROOP)}


static func pay(w: World, result: Dictionary) -> void:
	var c: Dictionary = result.get("spent", {})
	var f: Dictionary = w.factions[w.player]
	f.gold = maxi(0, int(f.gold) - int(c.get("gold", 0)))
	f.grain = maxi(0, int(f.grain) - int(c.get("grain", 0)))


## 직접 싸운 결과를 넣는다. result = {win, ally_left(0~1), enemy_left(0~1)}
static func apply_direct(w: World, a: Dictionary, result: Dictionary) -> Dictionary:
	var def := defender_side(w, a.to, a.get("surprise", false))
	var att := attacker_side(w, a)
	var ours: bool = a.get("faction", "") == w.player
	if bool(result.get("win", false)) == ours:
		# 기록첩에 적을 것: 직접 싸워 이긴 횟수, 그 가운데 더 강한 적을 꺾은 횟수
		var pa := power(w, att, maxf(1.0, float(att.troops)))
		var pd := power(w, def, maxf(1.0, float(def.troops)))
		w.stats["direct"] = int(w.stats.get("direct", 0)) + 1
		if (pd / maxf(pa, 1.0) if ours else pa / maxf(pd, 1.0)) >= Album.UPSET:
			w.stats["upset"] = int(w.stats.get("upset", 0)) + 1
	var r := {"win": bool(result.get("win", false)), "att_start": int(a.troops), "def_start": int(def.troops), "rounds": 0,
		"routed": "def" if result.get("win", false) else "att", "direct": true,
		"att_left": int(float(a.troops) * clampf(float(result.get("ally_left", 0.5)), 0.0, 1.0)),
		"def_left": int(float(def.troops) * clampf(float(result.get("enemy_left", 0.5)), 0.0, 1.0))}
	# 일기토의 끝: 사로잡은 적장은 놓치지 않고, 달아난 적장은 붙잡히지 않는다
	if result.has("duel") and bool(r.win) == ours:
		r["duel"] = result.duel
	if r.win and ours and result.has("opened"):
		r["opened"] = result.opened
		if r.opened == "ruse":
			w.agents.erase(w.provs[a.to].owner)          # 문을 연 첩자들은 우리 군사에 섞여 돌아온다
	apply(w, a, r, def)
	# 직접 싸워 이기면 영웅에게 공 +4 더
	if r.win and a.get("faction", "") == w.player:
		for cid in [a.get("leader", "")] + Array(a.get("lieuts", [])):
			if cid != "" and w.chars.has(cid) and w.chars[cid].get("hero", false):
				_merit(w, cid, 4)
			elif cid != "" and w.chars.has(cid):
				_merit(w, cid, 2)        # 한신 곁에서 함께 싸운 동료
	if bool(r.win) == ours:
		_feat(w, a, def if not ours else a, String(result.get("grade", "")), r)
	Guests.after_battle(w, a, r)
	r["king"] = int(result.get("king", 0))
	if r.king > 0 and Hegemon.on(w):
		Hegemon.faced(w)
	Court.sync(w)
	return r


## 전공(직접 싸워 이긴 싸움의 등급 — war.gd의 honors): 잘 부려 이길수록 공이 더 쌓이고, 사로잡은 장수가 마음을 열고,
## 크게 이긴 소문에 이웃 성의 적 장수들이 흔들린다. 병이면 아무것도 더하지 않는다(이긴 것으로 이미 얻은 것이 있다).
const FEATS := {"갑": {"merit": 3, "awe": 0.15, "shake": 6}, "을": {"merit": 1, "awe": 0.07, "shake": 0}}

static func _feat(w: World, a: Dictionary, us: Dictionary, grade: String, r: Dictionary) -> void:
	r["feat"] = grade
	if grade == "갑":
		w.stats["feats"] = int(w.stats.get("feats", 0)) + 1
	if not FEATS.has(grade):
		return
	var f: Dictionary = FEATS[grade]
	var said := []
	for cid in [us.get("leader", "")] + Array(us.get("lieuts", [])):
		if cid != "" and w.chars.has(cid) and w.chars[cid].faction == w.player:
			_merit(w, cid, int(f.merit))
	said.append("함께 싸운 장수의 공 +%d" % int(f.merit))
	var caught := 0
	for cid in r.get("captured", []):
		if w.chars[cid].captor == w.player:
			w.chars[cid]["awed"] = float(f.awe)
			caught += 1
	if caught > 0:
		said.append("사로잡은 장수가 마음을 연다(등용 +%d%%)" % roundi(float(f.awe) * 100.0))
	var foe: String = r.def_faction if String(a.get("faction", "")) == w.player else r.att_faction
	var shaken := 0
	if int(f.shake) > 0:
		for q in w.neighbors(a.to):
			for cid in w.chars_at(q, foe):
				if not w.is_lord(cid) and not World.steadfast(w.chars[cid]):
					w.chars[cid].loyalty = maxi(0, int(w.chars[cid].loyalty) - int(f.shake))
					shaken += 1
	if shaken > 0:
		said.append("이웃 성의 적 장수 %d명이 흔들린다(충성 −%d)" % [shaken, int(f.shake)])
	r["feat_text"] = " · ".join(PackedStringArray(said))
	w.say("전공 「%s」 — %s." % [grade, r.feat_text], "win")


## 성을 연 길마다 성벽이 다치는 만큼(직접 싸웠을 때. 맡기면 10)
const OPEN_COST := {"yield": 4.0, "gate": 10.0, "wall": 6.0, "call": 4.0, "ruse": 0.0, "sortie": 6.0, "dig": 3.0}
const OPEN_SAY := {"yield": "성 밖의 군사를 모두 잃은 성이 문을 열었다", "gate": "충차로 문을 부수고 들어갔다", "wall": "벽을 넘어 빗장을 들었다", "call": "적장을 끌어내 꺾자 문이 열렸다", "ruse": "성안의 우리 사람이 문을 열었다", "sortie": "성 밖으로 나온 적을 깨뜨렸다", "dig": "땅굴로 들어가 문을 열었다"}


## 싸움 결과를 세상에 넣는다
static func apply(w: World, a: Dictionary, r: Dictionary, def: Dictionary) -> void:
	var pid: String = a.to
	Plots.spring(w, pid)
	var p: Dictionary = w.provs[pid]
	var dfid: String = p.owner
	var afid: String = a.faction
	var party: Array = [a.get("leader", "")] + Array(a.get("lieuts", []))
	party = party.filter(func(x): return x != "" and w.chars.has(x))
	r["att_loss"] = int(r.att_start) - int(r.att_left)
	r["def_loss"] = int(r.def_start) - int(r.def_left)
	r["from"] = a.get("from", "")
	r["to"] = pid
	r["att_faction"] = afid
	r["def_faction"] = dfid
	r["att_leader"] = a.get("leader", "")
	r["def_leader"] = def.get("leader", "")
	r["ours"] = party if afid == w.player else [def.get("leader", "")] + Array(def.get("lieuts", []))          # 싸운 우리 장수
	r["captured"] = []
	r["fled"] = []
	r["killed"] = []
	var leader_name := w.cname(a.get("leader", "")) if a.get("leader", "") != "" else w.fname(afid) + "군"
	# 항우의 본군이 머무는 성을 쳤다면, 남은 군사를 성을 지키던 몫과 본군의 몫으로 나눈다
	var core := Hegemon.share(w, pid) if dfid == Hegemon.CHU else 0.0
	if r.win:
		# 지던 쪽: 남은 병사는 가까운 자기 땅으로 물러나고, 장수는 달아나거나 잡힌다
		var back := retreat_target(w, pid, dfid)
		if back != "":
			w.provs[back].troops = int(w.provs[back].troops) + int(int(r.def_left) * (1.0 - core))
		var rescue := "rescue" in _skills(w, def)
		var with_him: Array = w.chu_army.chars if core > 0.0 else []
		for cid in w.chars_at(pid, dfid):
			var c: Dictionary = w.chars[cid]
			var esc := 0.5 + float(c["str"]) / 400.0 + (0.2 if rescue else 0.0)
			var duel: Dictionary = r.get("duel", {})
			if String(duel.get("id", "")) == cid and duel.fate == "fled" and back != "":
				c.at = back
				r.fled.append(cid)
			elif String(duel.get("id", "")) == cid and duel.fate == "caught" and not cid in with_him:
				_catch(c, afid, pid)
				r.captured.append(cid)
			elif cid in with_him:
				r.fled.append(cid)                 # 패왕과 그 곁의 장수는 사로잡히지 않는다(아래 driven_off)
			elif (Hegemon.on(w) or Lords.on(w)) and dfid == w.player and w.is_lord(cid) and _carry_lord(w, cid, pid, back):
				r.fled.append(cid)
			elif back != "" and w.roll(esc):
				c.at = back
				r.fled.append(cid)
			elif w.roll(0.08) and not w.is_lord(cid):
				c.status = "dead"
				r.killed.append(cid)
				if dfid == w.player:
					Gifts.keepsake(w, cid)
			else:
				_catch(c, afid, pid)
				r.captured.append(cid)
		# 이긴 쪽이 땅을 차지
		change_owner(w, pid, afid)
		if core > 0.0:
			Hegemon.driven_off(w, pid, int(int(r.def_left) * core))
			w.say("%s 싸움에서 밀려 %s 물러났다! (지침이 크게 오른다)" % [World.i_ga(w.cname(w.lord(dfid))), World.ro(w.pname(w.chu_army.at))], "win")
		p.troops = Raids.part(w, a, int(r.att_left))
		p.train = float(a.train)
		p.wall = maxf(0.0, float(p.wall) - (5.0 if a.get("surprise", false) else float(OPEN_COST.get(r.get("opened", ""), 10.0))))
		var hated := afid == w.player and w.flags.has("sanqin_hatred") and Rules.is_sanqin(pid)
		p.support = clampf(float(p.support) - (0.0 if hated else 10.0), 0.0, 100.0)
		p.governor = ""
		var home: String = a.get("from", "")
		for cid in party:
			w.chars[cid].at = pid
			if home != "" and w.provs.has(home) and w.provs[home].governor == cid:
				w.provs[home].governor = BattleCalc.best_governor(w, home, afid)
		if party.size() > 0:
			p.governor = best_governor(w, pid, afid)
		if afid == w.player:
			w.stats.won += 1
			w.stats.taken += 1
			if a.get("surprise", false):
				w.stats["surprise"] = int(w.stats.get("surprise", 0)) + 1
			if dfid == "yong":
				w.flags["yong_beaten"] = true
			if not Hegemon.on(w):
				w.chu = clampi(w.chu + chu_gain(pid), 0, 100)
			w.say("%s %s 빼앗았다! (우리 잃음 %s · 적 잃음 %s)" % [World.i_ga(leader_name), World.eul(w.pname(pid)), Rules.fmt(r.att_loss), Rules.fmt(r.def_loss)], "win")
			for cid in party:
				_merit(w, cid, 6)
		elif dfid == w.player:
			w.stats.lost_provs += 1
			for cid in w.chars_of(w.player):
				w.chars[cid].loyalty = maxi(0, int(w.chars[cid].loyalty) - (4 if int(w.chars[cid].amb) > 50 else 2))
			w.say("%s 빼앗겼다! %s군이 쳐들어왔다. (우리 잃음 %s · 적 잃음 %s)" % [World.eul(w.pname(pid)), w.fname(afid), Rules.fmt(r.def_loss), Rules.fmt(r.att_loss)], "lose")
		else:
			w.say("%s %s 빼앗았다." % [World.i_ga(w.fname(afid)), World.eul(w.pname(pid))], "world")
		if afid != w.player:
			_ai_captives(w, r.captured, afid)
		check_faction(w, dfid)
	else:
		# 치던 쪽이 물러난다
		var home: String = a.get("from", "")
		var left := Raids.part(w, a, int(r.att_left))
		if home != "" and w.provs.has(home) and w.provs[home].owner == afid:
			w.provs[home].troops = int(w.provs[home].troops) + left
		p.troops = int(int(r.def_left) * (1.0 - core))
		if core > 0.0:
			w.chu_army.troops = int(int(r.def_left) * core)
			w.chu_army.tired = minf(100.0, float(w.chu_army.tired) + Hegemon.wear(Hegemon.TIRED_WIN))
		if r.routed == "att":
			var rescue := "rescue" in _skills(w, a)
			for cid in party:
				var felled: bool = r.get("duel", {}).get("id", "") == cid
				if felled and r.duel.fate == "caught" or not felled and not rescue and not w.is_lord(cid) and w.roll(0.10):
					_catch(w.chars[cid], dfid, pid)
					r.captured.append(cid)
			if dfid != w.player:
				_ai_captives(w, r.captured, dfid)
		if afid == w.player:
			w.stats.lost += 1
			for cid in w.chars_of(w.player):
				w.chars[cid].loyalty = maxi(0, int(w.chars[cid].loyalty) - (4 if int(w.chars[cid].amb) > 50 else 2))
			w.say("%s 치다가 물러났다. (우리 잃음 %s · 적 잃음 %s)" % [World.eul(w.pname(pid)), Rules.fmt(r.att_loss), Rules.fmt(r.def_loss)], "lose")
		elif dfid == w.player:
			w.stats.won += 1
			if a.get("trapped", false):
				w.say("숨어 있던 군사가 골짜기 양쪽에서 일어났다. %s 군대가 길 위에서 무너졌다!" % w.fname(afid), "win")
			w.say("%s군이 %s 쳤으나 막아 냈다. (우리 잃음 %s · 적 잃음 %s)" % [w.fname(afid), World.eul(w.pname(pid)), Rules.fmt(r.def_loss), Rules.fmt(r.att_loss)], "win")
			for cid in w.chars_at(pid, w.player):
				_merit(w, cid, 4)


static func _catch(c: Dictionary, by: String, pid: String) -> void:
	c.status = "captive"
	c.captor = by
	c.erase("awed")
	c.at = pid


## 성이 떨어질 때 우리 임금은 하후영의 수레로 빠져나온다("한왕은 등공과 둘이서 수레를 타고 성고의 옥문을 나왔다" — 『사기』 항우본기).
## 이웃에 우리 땅이 없으면 가장 가까운 우리 땅까지 간다. 갈 땅이 하나도 없을 때만 사로잡힌다.
static func _carry_lord(w: World, cid: String, pid: String, back: String) -> bool:
	var to := ""
	var far := 999
	for n in w.neighbors(pid):
		if w.is_mine(n):
			var d := _steps(w, n, Events.capital(w, w.player))
			if d < far:
				far = d
				to = n
	if to == "":
		var seen := {pid: true}
		var q := [pid]
		while not q.is_empty() and to == "":
			for n in w.neighbors(q.pop_front()):
				if not seen.has(n):
					seen[n] = true
					q.append(n)
					if to == "" and w.is_mine(n) and n != pid:
						to = n
	if to == "":
		return false
	w.chars[cid].at = to
	w.say("%s 수레를 몰아 %s 빠져나왔다." % [World.i_ga(w.cname(cid)), World.ro(w.pname(to))], "warn")
	return true


## 두 땅 사이가 몇 걸음인가(주인은 따지지 않는다)
static func _steps(w: World, a: String, b: String) -> int:
	var seen := {a: 0}
	var q := [a]
	while not q.is_empty():
		var cur: String = q.pop_front()
		if cur == b:
			return seen[cur]
		for n in w.neighbors(cur):
			if not seen.has(n):
				seen[n] = int(seen[cur]) + 1
				q.append(n)
	return 99


## 땅 주인이 바뀔 때: 그 땅에 잡혀 있던 새 주인 편 장수는 풀려난다
static func change_owner(w: World, pid: String, fid: String) -> void:
	var p: Dictionary = w.provs[pid]
	if p.owner == w.player and fid != w.player:
		p["lost"] = w.now()            # 우리가 빼앗긴 땅(되찾으러 갈 수 있다 — Acts.once_ours)
	p.owner = fid
	p.taken = w.now()
	p.project = {}
	# 새로 얻은 땅은 태수에게 맡긴 채로 시작하는 시나리오가 있다(땅이 많은 형양 — 손이 덜 가게)
	p.auto = fid == w.player and bool(w.rule("auto_new", false))
	if fid == w.player and not Rules.sight(w, pid).is_empty():
		w.say("%s의 명물 「%s」 — %s" % [p.name, Rules.sight(w, pid).name, Rules.sight_line(w, pid)], "good")
	for cid in w.chars:
		var c: Dictionary = w.chars[cid]
		if c.status == "captive" and c.at == pid and c.faction == fid:
			c.status = "active"
			c.captor = ""
			if fid == w.player:
				w.say("%s 풀려나 돌아왔다." % World.i_ga(c.name), "good")


## 지던 쪽이 물러날 곳: 이웃한 자기 땅 중 병사가 가장 많은 곳
static func retreat_target(w: World, pid: String, fid: String) -> String:
	var best := ""
	var bt := -1
	for q in w.neighbors(pid):
		if w.provs[q].owner == fid and int(w.provs[q].troops) > bt and not w.provs[q].offmap:
			bt = int(w.provs[q].troops)
			best = q
	return best


static func best_governor(w: World, pid: String, fid: String) -> String:
	var best := ""
	var bv := -1
	for cid in w.chars_at(pid, fid):
		if w.is_lord(cid) or Plots.shut(w, cid):
			continue
		var v: int = int(w.chars[cid].pol)
		if v > bv:
			bv = v
			best = cid
	return best


## 땅을 빼앗을 때 초의 경계가 오르는 정도: 관중 안은 조금, 팽성으로 가는 길목은 크게(파촉과 남쪽 끝은 오르지 않음)
static func chu_gain(pid: String) -> int:
	if Rules.is_sanqin(pid):
		return 4
	if pid in ["luoyang", "pingyang", "chenggao", "xingyang", "wan", "xiuwu", "anyi"]:
		return 12
	if pid in ["jingxing", "handan", "ji", "lixia", "linzi", "waihuang", "dingtao"]:
		return 8
	return 0


static func _merit(w: World, cid: String, n: int) -> void:
	var c: Dictionary = w.chars[cid]
	var old := int(c.merit)
	c.merit = old + n
	c.loyalty = mini(100, int(c.loyalty) + n / 2 + 2)
	if c.faction != w.player:
		return
	# 공 6마다(싸움에 한 번 이길 때쯤) 잘하는 쪽(무용·지략) 능력이 2 오른다
	if int(c.merit) / 6 > old / 6:
		var key := "str" if int(c["str"]) >= int(c["int"]) else "int"
		if int(c[key]) < 100:
			c[key] = mini(100, int(c[key]) + 2)
			w.say("%s의 %s 올랐다 (+2, 지금 %d)" % [w.cname(cid), "무용이" if key == "str" else "지략이", int(c[key])], "win")
	if c.get("hero", false):
		for p in HERO_PERKS:
			if old < int(p[0]) and int(c.merit) >= int(p[0]):
				w.say("%s 공을 쌓아 더 강해졌다 — 직접 싸울 때 %s" % [World.i_ga(w.cname(cid)), p[2]], "win")


## 적이 사로잡은 우리 장수: 충성이 낮으면 넘어가고, 아니면 붙잡아 둔다(그 땅을 되찾으면 풀려난다)
static func _ai_captives(w: World, caps: Array, captor: String) -> void:
	for cid in caps:
		var c: Dictionary = w.chars[cid]
		if w.is_lord(cid):
			continue
		if int(c.loyalty) < 45 and not World.steadfast(c) and w.roll(0.5):
			c.status = "active"
			c.faction = captor
			c.captor = ""
			c.loyalty = 50
			w.say("사로잡힌 %s %s 편에 붙었다." % [World.i_ga(c.name), w.fname(captor)], "warn")


## 땅을 모두 잃은 세력은 사라진다. 군주가 잡히거나 죽으면 다른 장수가 잇는다.
static func check_faction(w: World, fid: String) -> void:
	if not w.factions.has(fid):
		return
	var f: Dictionary = w.factions[fid]
	if not f.alive or (fid == Hegemon.CHU and Hegemon.on(w) and w.provs_of(fid).is_empty()):
		return      # 패왕은 땅을 다 잃어도 군사를 이끌고 해하에 선다(hegemon.gd의 landless)
	if w.provs_of(fid).is_empty():
		f.alive = false
		for cid in w.chars_of(fid):
			w.chars[cid].status = "free"
		if fid != w.player:
			w.say("%s 무너졌다." % World.i_ga(f.name), "world")
		return
	if fid == w.player:
		return  # 플레이어의 군주가 잡히거나 죽으면 진다(events.gd)
	var lid: String = f.lord
	if lid == "" or not w.active(lid) or w.chars[lid].faction != fid:
		var best := ""
		var bv := -1
		for cid in w.chars_of(fid):
			if int(w.chars[cid].cha) > bv:
				bv = int(w.chars[cid].cha)
				best = cid
		f.lord = best
