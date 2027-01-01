## 천하 지도의 숫자 규칙: 돈·곡식·병사·시설·민심. 숫자의 뜻과 근거는 docs/design.md '시설과 살림' 절.
## 땅마다 칸(slots)이 있고, 칸에 시설(논밭·시장·병영·성벽·객사·대장간)을 지으면 매달 그만큼 들어온다.
class_name Rules
extends RefCounted

const ORDERS_BASE := 3
const HARVEST_MONTH := 9
const HARVEST_X := 3              # 가을걷이: 논밭마다 석 달 치를 더 거둔다
const GRAIN_PER_TROOP := 0.2      # 병사 한 명이 한 달에 먹는 곡식
const BASE_GOLD := 2.0            # 시설 없이 인구(만)마다 한 달 돈
const BASE_GRAIN := 40.0          # 시설 없이 인구(만)마다 한 달 곡식
const FARM_GRAIN := 1000.0        # 논밭 하나 한 달 곡식(태수·민심 배율 전)
const MARKET_GOLD := 80.0         # 시장 하나 한 달 돈
const BARRACKS_TROOPS := 800.0    # 병영 하나 한 달 병사
const BARRACKS_TRAIN := 2.0       # 병영 하나 한 달 훈련
const FORGE_TRAIN := 2.0          # 대장간 하나 한 달 훈련
const FORGE_POWER := 0.10         # 대장간이 있는 땅에서 나가는 군대 힘
const TRAIN_SELF := 1.0           # 시설 없이도 한 달에 오르는 훈련(TRAIN_SELF_CAP까지)
const TRAIN_SELF_CAP := 50.0
const TRAIN_CAP := 90.0
const WALL_ADD := 30.0            # 성벽을 다 지으면
const WALL_FIX := 3.0             # 성벽이 있으면 매달 고친다
const INN_SEARCH := 0.20          # 객사: 인재 찾기 +
const INN_RECRUIT := 0.10         # 객사: 등용 +
const INN_VISIT := 0.20           # 객사 하나가 한 달에 떠도는 인재를 부를 확률(합쳐 최대 0.6)
const RECRUIT_TRAIN := 20.0       # 새로 뽑은 병사의 훈련
const DRAFT_PER_POP := 150.0      # 징병: 인구(만)마다 병사(태수 매력 배율 전)
const DRAFT_GOLD := 30            # 징병: 병사 1000명당 돈
const DRAFT_SUPPORT := 6.0        # 징병: 민심이 깎임
const NO_GOV := 0.6               # 태수가 없을 때 솜씨 배율
const GRAIN_PRICE := 60.0         # 곡식 1,000석의 보통 값(금). 논밭과 시장이 한 해에 내는 값이 엇비슷해지는 자리
const GRAIN_BUY := 1.12           # 살 때는 조금 비싸게
const GRAIN_SELL := 0.88          # 팔 때는 조금 싸게
const GRAIN_HAGGLE := 0.08        # 장사하던 사람(관영·신양)이 우리 편이면 그만큼 잘 쳐준다
const TRADE_BASE := 4000          # 한 달에 사고팔 수 있는 곡식(시장이 없어도)
const TRADE_MARKET := 3000        # 시장 하나마다 더
## 1월~12월 곡식값: 가을걷이 뒤가 싸고, 묵은 곡식이 떨어지는 초여름이 비싸다
const GRAIN_SEASON := [0.95, 1.05, 1.15, 1.25, 1.35, 1.35, 1.2, 1.05, 0.75, 0.7, 0.8, 0.9]
const HOST_PER_POP := 900.0       # 인구(만)마다 받쳐 줄 수 있는 군사(온 천하 지도에서만)
const HOST_PER_POP_AI := 1400.0   # 다른 나라는 제 땅에서 싸우니 조금 더
const GARRISON_POP := 100.0       # 뒤의 땅에 남겨 두는 군사: 인구(만)마다 이만큼(적어도 GARRISON_MIN)
const GARRISON_MIN := 1000
const KEY_KEEP := 15000          # 잃으면 판이 끝나는 땅(형양의 막의 낙양)은 군사가 앞으로 지나가도 이만큼은 늘 남긴다
const SHRINE_SUPPORT := 1.0       # 사당 하나가 한 달에 올리는 민심
const REWARD_GOLD := 100          # 상 한 번(한 사람, 한 달에 한 번)
## 시설·일마다 태수의 어느 능력을 쓰는가
const FAC_STAT := {"shrine": "pol", "farm": "pol", "market": "pol", "barracks": "cha", "wall": "pol", "inn": "cha", "forge": "str", "draft": "cha"}
const FAC_ORDER := ["farm", "market", "barracks", "wall", "inn", "forge", "shrine"]
const SLOTS_MAX := 8


static func support_factor(p: Dictionary) -> float:
	return 0.5 + float(p.support) / 200.0


static func valid_governor(w: World, pid: String) -> String:
	var p: Dictionary = w.provs[pid]
	var gid: String = p.governor
	if gid == "" or not w.active(gid) or w.chars[gid].at != pid or w.chars[gid].faction != p.owner:
		return ""
	return gid


## 태수 솜씨 배율(태수 없음 0.6, 능력 50이면 0.95, 100이면 1.2): 시설에 맞는 능력으로
static func gov_mult(w: World, pid: String, kind: String) -> float:
	var gid := valid_governor(w, pid)
	if gid == "":
		return NO_GOV
	var stat: String = FAC_STAT.get(kind, "pol")
	return 0.7 + float(w.chars[gid][stat]) / 200.0


static func gov_has(w: World, pid: String, skill: String) -> bool:
	var gid := valid_governor(w, pid)
	return gid != "" and w.chars[gid].skill == skill


static func has_skill_in(w: World, fid: String, skill: String, pid: String = "") -> bool:
	for c in w.chars.values():          # 재주부터 견준다(셈이 잦은 곳이라 목록을 만들지 않는다)
		if c.skill == skill and c.faction == fid and c.status == "active" and (pid == "" or c.at == pid):
			return true
	return false


## 그 땅에 이 재주를 가진 우리 사람이 있는가(태수가 아니어도)
static func skill_at(w: World, pid: String, skill: String) -> bool:
	return w.is_mine(pid) and has_skill_in(w, w.player, skill, pid)


## 태수의 버릇(우리 땅에서만. guests.json의 ways)
static func gov_way(w: World, pid: String) -> String:
	if w.old or not w.is_mine(pid):
		return ""
	var g := valid_governor(w, pid)
	return Guests.way(g) if g != "" else ""


# ---------- 고을의 결(12/30, guests.json의 styles) ----------
const STYLES := ["倉", "市", "武", "文", "關"]


## 이 결에 드는 시설: 칸이 모자란 땅은 칸만큼만(많은 것부터 던다)
static func style_need(w: World, pid: String, st: String) -> Dictionary:
	var need: Dictionary = Guests.data().styles[st].need.duplicate()
	var sum := 0
	for k in need:
		sum += int(need[k])
	while sum > int(w.provs[pid].slots):
		var big := ""
		for k in need:
			if big == "" or int(need[k]) > int(need[big]):
				big = k
		need[big] = int(need[big]) - 1
		sum -= 1
	return need


## 결에 아직 모자란 시설: {시설: 몇}
static func style_lack(w: World, pid: String, st: String) -> Dictionary:
	var need := style_need(w, pid, st)
	var out := {}
	for k in need:
		var n := int(need[k]) - count(w.provs[pid], k)
		if n > 0:
			out[k] = n
	return out


## 이룬 결("" = 아직). 우리 땅에서만 힘이 된다
static func style(w: World, pid: String) -> String:
	var st := String(w.provs[pid].get("style", ""))
	return st if st != "" and not w.old and w.is_mine(pid) and style_lack(w, pid, st).is_empty() else ""


static func style_v(w: World, pid: String, key: String) -> float:
	var st := style(w, pid)
	if st == "":
		return 0.0
	var v := float(Guests.data().styles[st].effect.get(key, 0.0))
	return v * 2.0 if st == "文" and key != "rumor" and skill_at(w, pid, "books") else v


## 그 큰 공사가 선 우리 땅("" = 없음)
static func work_at(w: World, st: String) -> String:
	if w.old:
		return ""
	var pid := String(w.guests.get("works", {}).get(st, ""))
	return pid if pid != "" and w.is_mine(pid) else ""


## 결을 고른다(""은 맡김). 맡긴 땅이 되고, 태수가 모자란 것부터 바로 짓는다
static func set_style(w: World, pid: String, st: String) -> Dictionary:
	if not w.is_mine(pid):
		return {"ok": false, "msg": "우리 땅이 아님"}
	var p: Dictionary = w.provs[pid]
	p["style"] = st
	p.auto = true
	if st == "":
		return {"ok": true, "msg": "태수에게 맡겼다"}
	var got := style_step(w, pid, 0)
	return {"ok": true, "msg": "%s — %s" % [Guests.data().styles[st].name, got if got != "" else ("이미 이루었다" if style(w, pid) != "" else "돈이 모이는 대로 태수가 짓는다")]}


## 결에 드는 것 하나를 짓기 시작한다. 빈 칸이 없으면 결에 들지 않는 것 하나를 헐고 짓는다. 한 일의 글을 돌려준다
static func style_step(w: World, pid: String, spare: int) -> String:
	var p: Dictionary = w.provs[pid]
	var st := String(p.get("style", ""))
	if st == "" or not p.project.is_empty():
		return ""
	var lack := style_lack(w, pid, st)
	if lack.is_empty():
		return ""
	var k: String = lack.keys()[0]
	if w.gold() - build_cost(w, pid, k) < spare:
		return ""
	var gone := ""
	if free_slots(p) <= 0:
		var i := style_spare(w, pid, st)
		if i < 0:
			return ""
		gone = fac(w, p.builds[i]).get("name", "")
		Orders.demolish(w, pid, i)
	Orders.build(w, pid, k)
	var nm: String = fac(w, k).get("name", k)
	return "%s 헐고 %s" % [World.eul(gone), nm] if gone != "" else nm


## 헐어도 되는 시설의 자리(결에 들지 않고 가장 많은 것). 성벽은 앞줄에서 헐지 않는다
static func style_spare(w: World, pid: String, st: String) -> int:
	var p: Dictionary = w.provs[pid]
	var need := style_need(w, pid, st)
	var best := -1
	var bn := -1
	for i in p.builds.size():
		var b: String = p.builds[i]
		var over := count(p, b) - int(need.get(b, 0))
		if over <= 0 or b == "wall" and is_front(w, pid):
			continue
		if over > bn:
			bn = over
			best = i
	return best


# ---------- 시설 ----------
static func fac(w: World, kind: String) -> Dictionary:
	return w.scen.get("facilities", {}).get(kind, {})


static func count(p: Dictionary, kind: String) -> int:
	var n := 0
	for b in p.builds:
		if b == kind:
			n += 1
	return n


## 빈 칸 수(짓는 중인 시설도 칸을 차지한다. 땅 넓히기는 칸을 차지하지 않는다)
static func free_slots(p: Dictionary) -> int:
	var busy := 0 if p.project.is_empty() or p.project.kind == "expand" or String(p.project.kind).begins_with("work_") else 1
	return int(p.slots) - p.builds.size() - busy


## 짓는 값: 시설은 표대로, 땅 넓히기는 칸이 많을수록 비싸다
static func build_cost(w: World, pid: String, kind: String) -> int:
	if kind == "expand":
		return 200 + 100 * maxi(0, int(w.provs[pid].slots) - 3)
	var cost := float(fac(w, kind).get("cost", 0))
	if gov_way(w, pid) == "법":
		cost *= 0.85
	if kind == "farm" and gov_has(w, pid, "farmer"):
		cost *= 0.5
	return int(cost)


static func build_months(w: World, pid: String, kind: String) -> int:
	return int(fac(w, kind).get("months", 1)) + (1 if gov_way(w, pid) == "고요" else 0)


# ---------- 나라의 크기와 전쟁의 해 ----------
## 우리 인구가 받쳐 줄 수 있는 군사. 군사가 여기에 가까울수록 병영에 들어올 사람이 준다(절반까지는 넉넉하다)
static func host_cap(w: World, fid: String) -> int:
	var n := 0.0
	for pid in w.provs_of(fid):
		n += float(w.provs[pid].pop)
	return int(n * (HOST_PER_POP if fid == w.player else HOST_PER_POP_AI))


## 병영에 들어올 사람이 남은 만큼(1 = 넉넉함 · 0 = 더 없음)
static func manpower(w: World, fid: String) -> float:
	if w.old or fid == "":
		return 1.0
	return clampf(2.0 * (1.0 - float(w.troops_of(fid)) / maxf(1.0, float(host_cap(w, fid)))), 0.0, 1.0)


## 두 나라가 맞서는 해에는 밭을 갈 손도 장사 길도 모자란다(시나리오 자료의 war_years: farm · market · barracks · price)
static func war_year(w: World, what: String) -> float:
	return float(w.scen.get("war_years", {}).get(what, 1.0))


## 시설 하나가 한 달에 내는 양(태수·민심 반영)
static func farm_unit(w: World, pid: String) -> float:
	var p: Dictionary = w.provs[pid]
	return FARM_GRAIN * gov_mult(w, pid, "farm") * support_factor(p) * (1.25 if gov_has(w, pid, "supply") else (1.2 if gov_has(w, pid, "farmer") else 1.0)) * (1.0 + sight_v(w, pid, "farm")) * war_year(w, "farm")


static func market_unit(w: World, pid: String) -> float:
	return MARKET_GOLD * (1.3 if gov_has(w, pid, "trader") else 1.0) * gov_mult(w, pid, "market") * support_factor(w.provs[pid]) * war_year(w, "market")


static func barracks_unit(w: World, pid: String) -> float:
	return BARRACKS_TROOPS * (1.0 + style_v(w, pid, "troops")) * gov_mult(w, pid, "barracks") * support_factor(w.provs[pid]) * war_year(w, "barracks")


## 시설 하나의 효과를 한 줄로(옆 창·짓기 창·연대기)
static func fac_effect(w: World, pid: String, kind: String) -> String:
	match kind:
		"farm":
			return "곡식 +%s/달" % fmt(int(farm_unit(w, pid)))
		"market":
			return "돈 +%d/달" % int(market_unit(w, pid))
		"barracks":
			return "병사 +%s/달 · 훈련 +%d/달" % [fmt(int(round(barracks_unit(w, pid) / 100.0) * 100)), int(BARRACKS_TRAIN)]
		"wall":
			return "성벽 +%d · 매달 +%d 고침" % [int(WALL_ADD), int(WALL_FIX)]
		"inn":
			if w.old:
				return "떠돌던 인재가 찾아옴 · 찾기 +%d%% · 등용 +%d%%" % [int(INN_SEARCH * 100), int(INN_RECRUIT * 100)]
			return "사람을 재운다 · 등용 +%d%%" % int(INN_RECRUIT * 100)
		"shrine":
			return "민심 +%d/달 · 글 하는 사람이 찾아옴" % int(SHRINE_SUPPORT)
		"forge":
			return "이 땅 군대 힘 +%d%% · 훈련 +%d/달" % [int(FORGE_POWER * 100), int(FORGE_TRAIN)]
	return ""


# ---------- 명물(도시마다 하나: 시나리오 자료 provinces.<땅>.sight) ----------
## {name, seal, model, text, quote, effect{…}, line}. 명물이 없는 땅은 빈 사전
static func sight(w: World, pid: String) -> Dictionary:
	return w.scen.get("provinces", {}).get(pid, {}).get("sight", {})


## 그 땅의 명물에서 우리가 보는 덕. 우리 땅일 때만 센다(적의 살림은 그대로)
static func sight_v(w: World, pid: String, key: String) -> float:
	if not w.is_mine(pid):
		return 0.0
	return float(sight(w, pid).get("effect", {}).get(key, 0.0))


## 우리가 쥔 명물 모두에서 그 덕을 더한 것(온 나라에 미치는 것들)
static func sight_sum(w: World, key: String) -> float:
	var v := 0.0
	for pid in w.provs_of(w.player):
		v += sight_v(w, pid, key)
	return v


## 명물의 덕을 한 줄로
static func sight_line(w: World, pid: String) -> String:
	var s := sight(w, pid)
	if s.is_empty():
		return ""
	if s.has("line"):
		return s.line
	var e: Dictionary = s.get("effect", {})
	var out := PackedStringArray()
	for k in e:
		var v := float(e[k])
		match k:
			"gold":
				out.append("돈 +%d/달" % int(v))
			"grain":
				out.append("곡식 +%s/달" % fmt(int(v)))
			"troops":
				out.append("병사 +%s/달" % fmt(int(v)))
			"farm":
				out.append("이 땅 논밭의 곡식 +%d%%" % roundi(v * 100.0))
			"train":
				out.append("이 땅의 훈련 +%d/달" % int(v))
			"train_all":
				out.append("우리 모든 땅의 훈련 +%d/달" % int(v))
			"loyalty":
				out.append("우리 장수 모두 충성 +%d/달" % int(v))
			"draft":
				out.append("어디서나 징병 +%d%%" % roundi(v * 100.0))
			"scheme":
				out.append("계략이 통할 가능성 +%d%%" % roundi(v * 100.0))
			"defend":
				out.append("지킬 때 우리 힘 +%d%%" % roundi(v * 100.0))
			"trade":
				out.append("곡식 거래 +%s석/달" % fmt(int(v)))
			"haggle":
				out.append("값 %d%% 좋게" % roundi(v * 100.0))
			"recruit":
				out.append("어디서나 등용 +%d%%" % roundi(v * 100.0))
			"support_all":
				out.append("우리 모든 땅의 민심 +%s/달" % ("%.1f" % v if v != roundf(v) else str(int(v))))
	return " · ".join(out)


# ---------- 한 달 들어오는 것 ----------
static func gold_income(w: World, pid: String) -> int:
	var p: Dictionary = w.provs[pid]
	var more := 1.0 + Court.boon(w, p.owner, "chancellor")
	var plus := int(p.get("well", 0)) + int(sight_v(w, pid, "gold"))
	if w.is_mine(pid) and not w.old:
		var wy := gov_way(w, pid)
		more *= (1.0 + style_v(w, pid, "gold")) * {"셈": 1.15, "어짐": 0.95}.get(wy, 1.0)
		more *= 1.0 + (0.08 if work_at(w, "市") != "" else 0.0) + (0.06 if has_skill_in(w, w.player, "ledger") else 0.0)
		plus += (-20 if wy == "호탕" else 0) + (100 if gov_has(w, pid, "iron") else 0) + (40 if gov_has(w, pid, "herds") else 0)
	return maxi(0, int((float(p.pop) * BASE_GOLD * support_factor(p) + count(p, "market") * market_unit(w, pid)) * Hegemon.tax(w, pid) * more) + plus)


static func grain_income(w: World, pid: String, harvest: bool = false) -> int:
	var p: Dictionary = w.provs[pid]
	var farms := count(p, "farm") * farm_unit(w, pid)
	var g := float(p.pop) * BASE_GRAIN * support_factor(p) + farms
	if harvest:
		g += farms * (HARVEST_X + (1 if work_at(w, "倉") != "" and w.is_mine(pid) else 0) + (1 if gov_has(w, pid, "granary") and w.is_mine(pid) else 0))
	g *= 1.0 + style_v(w, pid, "grain") + (0.1 if gov_has(w, pid, "herds") else 0.0)
	return int(g * Hegemon.tax(w, pid) * (1.0 + Court.boon(w, p.owner, "chancellor"))) + int(sight_v(w, pid, "grain"))


static func troop_income(w: World, pid: String) -> int:
	var p: Dictionary = w.provs[pid]
	if float(p.support) < 20.0 or float(p.pop) <= 1.0:
		return 0
	return int(round(count(p, "barracks") * barracks_unit(w, pid) * manpower(w, p.owner) / 100.0) * 100) + int(sight_v(w, pid, "troops"))


static func grain_use(w: World, fid: String) -> int:
	var t := float(w.troops_of(fid))
	if has_skill_in(w, fid, "supply"):
		t *= 0.9
	return int(t * GRAIN_PER_TROOP * (1.0 - Court.boon(w, fid, "granary"))) + (Guests.pay(w) if fid == w.player else 0)


## 한 달 동안 들어오는 돈 합계(화면 표시용)
static func income_of(w: World, fid: String) -> int:
	var g := 0
	for pid in w.provs_of(fid):
		g += gold_income(w, pid)
	return g


static func grain_income_of(w: World, fid: String, harvest: bool = false) -> int:
	var g := 0
	for pid in w.provs_of(fid):
		g += grain_income(w, pid, harvest)
	return g


static func troop_income_of(w: World, fid: String) -> int:
	var g := 0
	for pid in w.provs_of(fid):
		g += troop_income(w, pid)
	return g


## 징병 한 번에 모이는 병사(100 단위)와 값
static func draft_amount(w: World, pid: String) -> int:
	var p: Dictionary = w.provs[pid]
	var more := 1.0 + (sight_sum(w, "draft") if p.owner == w.player else 0.0)
	return int(round(float(p.pop) * DRAFT_PER_POP * gov_mult(w, pid, "draft") * more / 100.0) * 100)


static func draft_price(n: int) -> int:
	return int(ceil(n / 1000.0)) * DRAFT_GOLD


## 징병을 넣는다(플레이어 명령과 적 AI가 같이 쓴다)
static func do_draft(w: World, pid: String) -> int:
	var p: Dictionary = w.provs[pid]
	var f: Dictionary = w.factions[p.owner]
	var add := draft_amount(w, pid)
	var price := draft_price(add)
	if add <= 0 or float(p.support) < 20.0 or int(f.gold) < price:
		return 0
	f.gold = int(f.gold) - price
	var t0 := int(p.troops)
	p.troops = t0 + add
	p.train = (t0 * float(p.train) + add * fresh_train(w, p.owner)) / float(t0 + add)
	p.pop = maxf(1.0, float(p.pop) - add / 20000.0)
	p.support = maxf(0.0, float(p.support) - DRAFT_SUPPORT * (0.5 if gov_way(w, pid) == "어짐" else 1.0))
	return add


static func fresh_train(w: World, fid: String) -> float:
	return 40.0 if fid == w.player and work_at(w, "武") != "" else RECRUIT_TRAIN


# ---------- 곡식 사고팔기(할 일을 쓰지 않는다) ----------
## 그달의 곡식 시세(1,000석에 몇 금). 같은 판 같은 달이면 늘 같다 — 다시 불러와도 바뀌지 않는다.
static func grain_price(w: World, at: int = 0) -> float:
	var t := at if at != 0 else w.now()
	var wob := 0.9 + 0.2 * float(posmod(hash([w.rng.seed, t, "grain"]), 1000)) / 1000.0
	return GRAIN_PRICE * float(GRAIN_SEASON[posmod(t - 1, 12)]) * wob * war_year(w, "price")


## 흥정을 잘하는 우리 사람(없으면 빈 글자)
static func trader(w: World) -> String:
	for cid in w.chars_of(w.player):
		if w.scen.chars.get(cid, {}).get("trade", false):
			return cid
	return ""


## 장사하는 사람(둘까지) · 저자의 결에서 얻는 흥정
static func haggle(w: World) -> float:
	if w.old:
		return 0.0
	var n := 0
	for cid in w.chars_of(w.player):
		if w.chars[cid].skill == "trader":
			n += 1
	var st := 0.0
	for pid in w.provs_of(w.player):
		st = maxf(st, style_v(w, pid, "trade"))
	return 0.05 * mini(n, 2) + st


## n석(1,000 단위)을 살 때 내는 돈·팔 때 받는 돈
static func grain_cost(w: World, n: int) -> int:
	return int(ceil(grain_price(w) * maxf(0.75, GRAIN_BUY - (GRAIN_HAGGLE if trader(w) != "" else 0.0) - sight_sum(w, "haggle") - haggle(w)) * (0.9 if has_skill_in(w, w.player, "granary") else 1.0) * n / 1000.0))


static func grain_worth(w: World, n: int) -> int:
	# 사서 곧바로 되파는 것이 남지 않게 살 때의 값을 넘지 않는다
	return mini(int(grain_price(w) * (GRAIN_SELL + (GRAIN_HAGGLE if trader(w) != "" else 0.0) + sight_sum(w, "haggle") + haggle(w)) * n / 1000.0), grain_cost(w, n))


## 한 달에 사고팔 수 있는 양: 시장이 많을수록 많다
static func trade_cap(w: World) -> int:
	var n := 0
	for pid in w.provs_of(w.player):
		n += count(w.provs[pid], "market")
	return (TRADE_BASE + TRADE_MARKET * n + int(sight_sum(w, "trade"))) * (2 if work_at(w, "市") != "" else 1)


static func trade_left(w: World) -> int:
	return maxi(0, trade_cap(w) - (int(w.trade.n) if int(w.trade.t) == w.now() else 0))


# ---------- 달이 끝날 때 ----------
## 살림: 돈·곡식이 들어오고(9월은 가을걷이), 병사가 먹고, 시설이 병사·훈련·성벽을 더한다. 민심·인구도 조금씩.
## 플레이어 땅에서 바뀐 것은 w.report에 남겨 지도 위 숫자와 '이번 달 소식'에 쓴다.
static func month_economy(w: World) -> void:
	var harvest := w.month == HARVEST_MONTH
	var rep := {"gold": {}, "grain": {}, "troops": {}, "harvest": harvest, "done": [], "visits": [], "use": 0, "starve": false, "rear": [],
		"date": w.now()}
	for fid in w.factions:
		var f: Dictionary = w.factions[fid]
		if not f.alive:
			continue
		var mine := w.provs_of(fid)
		if mine.is_empty():
			continue
		var use := grain_use(w, fid)
		for pid in mine:
			var gi := gold_income(w, pid)
			var gr := grain_income(w, pid, harvest)
			f.gold = int(f.gold) + gi
			f.grain = int(f.grain) + gr
			if fid == w.player:
				rep.gold[pid] = gi
				rep.grain[pid] = gr
		if harvest and fid == w.player:
			w.say("가을걷이: 논밭에서 석 달 치 곡식을 더 거두었다.", "econ")
		if fid == w.player:
			rep.use = use
			rep["pay"] = Guests.pay(w)
		if int(f.grain) >= use:
			f.grain = int(f.grain) - use
		else:
			f.grain = 0
			for pid in mine:
				var p: Dictionary = w.provs[pid]
				p.train = maxf(0.0, float(p.train) - 10.0)
				p.support = maxf(0.0, float(p.support) - 10.0)
				p.troops = int(int(p.troops) * 0.95)
			if fid == w.player:
				rep.starve = true
				w.stats["starve"] = int(w.stats.get("starve", 0)) + 1
				w.say("곡식이 떨어졌다! 병사들이 굶주려 훈련과 민심이 떨어지고 도망치는 자가 나온다. 논밭을 늘려라.", "omen" if w.now() - int(w.flags.get("_starved", Plots.NEVER)) <= 4 else "warn")          # 잇달아 굶는 달은 쪽지로만
				w.flags["_starved"] = w.now()
	var drill := sight_sum(w, "train_all") + Court.boon(w, w.player, "coach")
	var calm := sight_sum(w, "support_all")
	for pid in w.provs:
		var p: Dictionary = w.provs[pid]
		if p.offmap:
			continue
		var tr := troop_income(w, pid)
		if tr > 0:
			var t0 := int(p.troops)
			p.troops = t0 + tr
			p.train = (t0 * float(p.train) + tr * fresh_train(w, p.owner)) / float(t0 + tr)
			p.pop = maxf(1.0, float(p.pop) - tr / 40000.0)
			if p.owner == w.player:
				rep.troops[pid] = tr
		var tg := count(p, "barracks") * BARRACKS_TRAIN + count(p, "forge") * FORGE_TRAIN
		if float(p.train) < TRAIN_SELF_CAP:
			tg += TRAIN_SELF
		if p.owner == w.player:
			tg += drill + sight_v(w, pid, "train") + (1.0 if gov_way(w, pid) == "엄함" else 0.0) + (1.0 if skill_at(w, pid, "music") else 0.0)
		var cap := maxf(TRAIN_CAP, style_v(w, pid, "train_cap"))
		if tg > 0.0 and float(p.train) < cap:
			p.train = minf(cap, float(p.train) + tg)
		var fix := WALL_FIX * count(p, "wall") + (2.0 if gov_way(w, pid) == "엄함" else 0.0) + (5.0 if p.get("work", "") == "關" and w.is_mine(pid) else 0.0)
		if fix > 0.0:
			p.wall = minf(100.0, float(p.wall) + fix)
		# 민심은 천천히 제자리로 돌아가고, 예법 태수는 끌어올린다. 사람은 민심이 좋으면 조금씩 는다.
		var base := support_base(w, pid)
		p.support = clampf(float(p.support) + (base - float(p.support)) * 0.04 + (calm if p.owner == w.player else 0.0), 0.0, 100.0)
		if gov_has(w, pid, "scholar"):
			p.support = minf(100.0, float(p.support) + 3.0)
		_hearts(w, pid)
		if float(p.support) > 50.0:
			p.pop = minf(float(p.pop) * 1.004, float(p.pop) + 0.2)
	w.report = rep


## 사당 · 결 · 태수의 버릇과 재주가 민심과 인구에 하는 일. 버릇마다 민심이 넘지 않는 자리가 있다
const WAY_TOP := {"법": 75.0, "셈": 80.0, "엄함": 70.0}


static func hearts_up(w: World, pid: String) -> float:
	var up := count(w.provs[pid], "shrine") * SHRINE_SUPPORT + style_v(w, pid, "support")
	if not w.is_mine(pid) or w.old:
		return up
	up += 1.0 if gov_way(w, pid) in ["고요", "어짐"] else 0.0
	up += 2.0 if gov_has(w, pid, "quiet") or gov_has(w, pid, "gentle") else 0.0
	up += 1.0 if skill_at(w, pid, "healer") else 0.0
	var g := valid_governor(w, pid)
	if g != "" and w.chars[g].skill == "lineage" and w.chars[g].orig == String(w.scen.provinces[pid].get("owner", "")):
		up += 2.0
	return up


static func _hearts(w: World, pid: String) -> void:
	var p: Dictionary = w.provs[pid]
	var up := hearts_up(w, pid)
	var top := float(WAY_TOP.get(gov_way(w, pid), 100.0))
	if float(p.support) + up <= top:
		p.support = float(p.support) + up
	else:
		p.support = maxf(minf(float(p.support), top), float(p.support) - 1.0)
	if gov_has(w, pid, "law") and w.is_mine(pid):
		p.support = maxf(50.0, float(p.support))
	if gov_way(w, pid) == "고요" or gov_has(w, pid, "quiet") and w.is_mine(pid):
		p.pop = minf(float(p.pop) * 1.004, float(p.pop) + 0.2)


## 뒤에서 대는 것(시나리오 자료의 "rear"): 관중의 소하가 달마다 군사와 곡식을 보낸다.
## "소하는 관중을 지키며 … 배로 곡식을 날라 군사를 먹였고, 한왕이 여러 번 군사를 잃고 달아나도 늘 관중의 병졸을 일으켜 빈 곳을 채웠다"(『사기』 소상국세가)
static func month_rear(w: World) -> void:
	forward(w)
	for r in w.scen.get("rear", []):
		if not Events.cond_ok(w, r.get("cond", {})):
			continue
		var pid: String = r.get("to", "")
		if pid != "" and not w.is_mine(pid):
			continue
		var n := int(r.get("troops", 0))
		if n > 0:
			var p: Dictionary = w.provs[pid]
			var t0 := int(p.troops)
			p.train = (t0 * float(p.train) + n * float(r.get("train", 35))) / float(t0 + n)
			p.troops = t0 + n
		w.factions[w.player].grain = w.grain() + int(r.get("grain", 0))
		if w.report.has("rear"):
			w.report.rear.append([r.get("by", ""), pid, n, int(r.get("grain", 0)), r.get("text", "")])


# ---------- 앞줄과 뒤 ----------
## 적과 길로 이어진 우리 땅인가(끊긴 길은 빼고)
static func is_front(w: World, pid: String) -> bool:
	for q in w.neighbors(pid):
		var o: String = w.provs[q].owner
		if o != w.player and not w.provs[q].offmap and w.at_war(w.player, o):
			return true
	return false


## 뒤의 군사가 모이는 땅: 우리가 고른 곳(w.flags.rally) → 이야기가 정한 곳(rally) → 도읍에서 가까운 앞줄
static func rally(w: World) -> String:
	for pid in [String(w.flags.get("rally", "")), String(w.rule("rally", ""))]:
		if pid != "" and w.is_mine(pid):
			return pid
	var from := Events.capital(w, w.player)
	var seen := {from: true}
	var q := [from]
	while not q.is_empty():
		var cur: String = q.pop_front()
		if is_front(w, cur):
			return cur
		for n in w.neighbors(cur):
			if w.is_mine(n) and not seen.has(n):
				seen[n] = true
				q.append(n)
	return ""


## 모이는 땅으로 가는 길: {땅: 다음 땅}(가까운 땅부터). 우리 땅으로만 이어진 곳만 든다
static func roads_to(w: World, goal: String) -> Dictionary:
	var next := {}
	if goal == "":
		return next
	var q := [goal]
	while not q.is_empty():
		var cur: String = q.pop_front()
		for n in w.neighbors(cur):
			if w.is_mine(n) and n != goal and not next.has(n):
				next[n] = cur
				q.append(n)
	return next


## 지킬 만큼
static func garrison(w: World, pid: String) -> int:
	var n := maxi(GARRISON_MIN, int(float(w.provs[pid].pop) * GARRISON_POP))
	return maxi(n, KEY_KEEP) if w.act >= 3 and pid in w.rule("lose", {}).get("not_owns", []) else n


## 이 땅이 다음 달에 앞으로 보낼 군사(0 = 보내지 않는다): 태수에게 맡긴 땅만. 적과 닿은 곳은 막을 만큼을 더 남긴다.
## 임금·한신이 있거나 장수가 셋 넘게 모인 땅은 군사를 모으는 중으로 본다
static func to_forward(w: World, pid: String) -> int:
	if w.old or not is_auto(w, pid):
		return 0
	var here := w.chars_at(pid, w.player)
	if here.size() > 3:
		return 0
	for cid in here:
		if w.is_lord(cid) or w.chars[cid].hero:
			return 0
	var keep := garrison(w, pid)
	if is_front(w, pid):
		keep = maxi(keep, int(AI.threat(w, pid, w.player) * 1.1) + 2000)
	var n := int(w.provs[pid].troops) - keep
	return n if n >= 300 else 0


## 뒤의 땅들이 남는 군사를 한 달에 한 길씩 모이는 땅으로 보낸다(할 일도 손도 쓰지 않는다)
static func forward(w: World) -> void:
	if w.old:
		return
	var goal := rally(w)
	var next := roads_to(w, goal)
	for pid in next:
		var n := to_forward(w, pid)
		if n <= 0 or pid == goal:
			continue
		var to: String = next[pid]
		var a: Dictionary = w.provs[pid]
		var b: Dictionary = w.provs[to]
		var t0 := int(b.troops)
		b.train = (t0 * float(b.train) + n * float(a.train)) / float(t0 + n)
		b.troops = t0 + n
		a.troops = int(a.troops) - n
		if (to == goal or is_front(w, to)) and w.report.has("rear"):
			w.report.rear.append(["", to, n, 0, "%s에서 온 군사" % w.pname(pid)])


## 공사: 한 달씩 줄고, 끝나면 칸에 선다
static func month_builds(w: World) -> void:
	for pid in w.provs:
		var p: Dictionary = w.provs[pid]
		if p.project.is_empty():
			continue
		p.project.left = int(p.project.left) - 1
		if int(p.project.left) > 0:
			continue
		var kind: String = p.project.kind
		p.project = {}
		if kind == "expand":
			p.slots = mini(SLOTS_MAX, int(p.slots) + 1)
			if p.owner == w.player:
				if w.report.has("done"):
					w.report.done.append([pid, kind])
				w.say("%s: %s (지금 %d칸)" % [w.pname(pid), fac(w, kind).get("done", ""), int(p.slots)], "build")
			continue
		if kind.begins_with("work_"):
			p["work"] = kind.substr(5)
			if not w.guests.has("works"):
				w.guests["works"] = {}
			w.guests.works[kind.substr(5)] = pid
			if p.owner == w.player:
				if w.report.has("done"):
					w.report.done.append([pid, kind])
				w.say("%s: %s — %s" % [w.pname(pid), fac(w, kind).get("done", ""), fac(w, kind).get("desc", "")], "build")
			continue
		if p.builds.size() >= int(p.slots):
			continue
		var was := style(w, pid)
		p.builds.append(kind)
		if p.owner == w.player and not w.old:
			if String(p.get("style", "")) == "":
				# 손으로 지어 이룬 결도 결이다
				for st in STYLES:
					if style_lack(w, pid, st).is_empty() and style_need(w, pid, st).get(kind, 0) > 0:
						p["style"] = st
						break
			if was == "" and style(w, pid) != "":
				var sd: Dictionary = Guests.data().styles[style(w, pid)]
				w.say("%s 「%s」의 고을이 되었다 — %s." % [World.i_ga(w.pname(pid)), sd.name, sd.text], "luck")
		if kind == "wall":
			p.wall = minf(100.0, float(p.wall) + WALL_ADD)
			if p.owner == w.player:
				w.stats["b_wall"] = int(w.stats.get("b_wall", 0)) + 1
		if p.owner == w.player:
			if w.report.has("done"):
				w.report.done.append([pid, kind])
			w.say("%s: %s — %s" % [w.pname(pid), fac(w, kind).get("done", fac(w, kind).get("name", kind)), fac_effect(w, pid, kind)], "build")


## 태수에게 맡긴 땅(p.auto)은 돈이 넉넉할 때 태수가 알아서 하나씩 짓는다. 이만큼은 늘 남겨 둔다(상·계략·급한 성벽 몫).
const AUTO_SPARE := 500
const STYLE_SPARE := 150           # 고른 결을 이루는 데는 돈을 덜 아낀다
## 이만큼은 있어야 곡식 걱정이 없다고 본다(몇 달 치)
const AUTO_GRAIN_MONTHS := 5.0


## 곡식을 풀어 백성을 먹인다(12/29 운영자: 민심이 떨어졌을 때 올리는 방법). 근거는 history.md 30절.
const RELIEF_GAIN := 15.0          # 민심이 오르는 만큼
const RELIEF_TOP := 80.0           # 이만큼 높으면 더 풀지 않는다
const RELIEF_PER_POP := 110.0      # 인구 1만 명에 드는 곡식
const RELIEF_AUTO := 40.0          # 맡긴 땅의 태수는 민심이 이보다 낮으면 스스로 창고를 연다


static func relief_cost(w: World, pid: String) -> int:
	var n := clampf(roundf(float(w.provs[pid].pop) * RELIEF_PER_POP / 100.0) * 100.0, 1000.0, 6000.0)
	return int(n * (0.5 if work_at(w, "倉") != "" else 1.0))


static func do_relief(w: World, pid: String) -> int:
	var p: Dictionary = w.provs[pid]
	var was := int(p.support)
	w.factions[p.owner].grain = int(w.factions[p.owner].grain) - relief_cost(w, pid)
	p.support = minf(100.0, float(p.support) + RELIEF_GAIN)
	p.fed = w.now()
	return int(p.support) - was


## 맡긴 땅의 태수가 스스로: 곡식이 석 달 치 넘게 남을 때만, 두 달에 한 번, 한 달에 세 곳까지. 소식은 한 줄
static func auto_relief(w: World) -> void:
	var low := w.provs_of(w.player).filter(func(x): return is_auto(w, x) and float(w.provs[x].support) < RELIEF_AUTO and w.now() - int(w.provs[x].get("fed", Plots.NEVER)) >= 2)          # 기원전의 달 수는 음수라 「없음」은 아주 먼 옛날로
	low.sort_custom(func(a, b): return float(w.provs[a].support) < float(w.provs[b].support))
	var done := []
	for pid in low.slice(0, 3):
		if w.grain() - relief_cost(w, pid) < grain_use(w, w.player) * 3:
			break
		do_relief(w, pid)
		done.append(w.pname(pid))
	if not done.is_empty():
		w.say("태수가 창고를 열어 백성을 먹였다: %s (민심 +%d)" % [" · ".join(done), int(RELIEF_GAIN)], "econ")


static func is_auto(w: World, pid: String) -> bool:
	return bool(w.provs[pid].get("auto", false))


## 태수가 지금 이 땅에 무엇을 지으려 하는가("" = 지을 것이 없다): 싸움터 옆이면 성벽부터, 곡식이 모자라면 논밭, 돈이 모자라면 시장,
## 그다음은 태수가 가장 잘 다스리는 것으로. 같은 시설만 늘어놓지는 않는다.
static func auto_pick(w: World, pid: String) -> String:
	var p: Dictionary = w.provs[pid]
	if not p.project.is_empty() or free_slots(p) <= 0:
		return ""
	var front := false
	for q in w.neighbors(pid):
		if not w.provs[q].offmap and w.provs[q].owner != w.player and (w.at_war(w.player, w.provs[q].owner) or Hegemon.on(w)):
			front = true
	if front and count(p, "wall") == 0 and float(p.wall) < 70.0:
		return "wall"
	var net := 0.0
	var gold := 0.0
	for q in w.provs_of(w.player):
		net += grain_income(w, q)
		gold += gold_income(w, q)
		# 짓고 있는 것까지 셈에 넣는다(여러 태수가 한꺼번에 논밭만 짓지 않게)
		var pr: Dictionary = w.provs[q].project
		if pr.get("kind", "") == "farm":
			net += farm_unit(w, q)
		elif pr.get("kind", "") == "market":
			gold += market_unit(w, q)
	net -= grain_use(w, w.player)
	var months := 99.0 if net >= 0.0 else float(w.grain()) / -net
	var score := {
		"farm": 1.0 * gov_mult(w, pid, "farm") + (1.4 if months < AUTO_GRAIN_MONTHS else (0.5 if net < 0.0 else 0.0)) - 0.35 * count(p, "farm"),
		"market": 1.05 * gov_mult(w, pid, "market") + (0.7 if gold < 600.0 else 0.25) - 0.35 * count(p, "market"),
		"barracks": 0.9 * gov_mult(w, pid, "barracks") + (0.35 if front else -0.3) - (0.5 if months < AUTO_GRAIN_MONTHS else 0.0) - 0.5 * count(p, "barracks") - 1.5 * (1.0 - manpower(w, p.owner)),          # 들어올 사람이 없으면 짓지 않는다
		"forge": (0.75 * gov_mult(w, pid, "forge") + 0.1 if front else 0.2) - 1.0 * count(p, "forge"),
	}
	var best := ""
	var bv := -9.0
	for k in FAC_ORDER:
		if score.has(k) and not fac(w, k).is_empty() and float(score[k]) > bv:
			bv = float(score[k])
			best = k
	return best


## 맡긴 땅의 공사를 시작한다. 한 달에 여러 곳에서 지어도 소식은 한 줄로.
static func month_auto(w: World) -> void:
	auto_relief(w)
	var done := []
	var mine := w.provs_of(w.player)
	# 싸움터 옆부터(성벽이 먼저 서게)
	mine.sort_custom(func(a, b): return AI.threat(w, a, w.player) > AI.threat(w, b, w.player))
	for pid in mine:
		if not is_auto(w, pid):
			continue
		# 고른 결에 모자란 것부터
		var st := String(w.provs[pid].get("style", ""))
		if st != "" and not style_lack(w, pid, st).is_empty():
			var did := style_step(w, pid, STYLE_SPARE)
			if did != "":
				done.append("%s %s" % [w.pname(pid), did])
			continue
		var kind := auto_pick(w, pid)
		if kind == "" or w.gold() - build_cost(w, pid, kind) < AUTO_SPARE:
			continue
		if Orders.build(w, pid, kind).get("ok", false):
			done.append("%s %s" % [w.pname(pid), fac(w, kind).get("name", kind)])
	if not done.is_empty():
		w.say("태수들이 알아서 짓기 시작했다: %s." % " · ".join(PackedStringArray(done)), "build")


## 객사가 있으면 떠돌던 인재가 찾아와 묵는다(한 달에 한 명까지)
static func month_visits(w: World) -> void:
	var inns := []
	var n := 0
	for pid in w.provs_of(w.player):
		var k := count(w.provs[pid], "inn")
		if k > 0:
			inns.append(pid)
			n += k
	if inns.is_empty():
		return
	var chance := minf(0.6, INN_VISIT * n)
	if has_skill_in(w, w.player, "scholar"):
		chance = minf(0.8, chance * 1.5)
	if w.flags.has("scholars_trust"):
		chance = minf(0.8, chance * 1.3)
	for cid in w.chars:
		var c: Dictionary = w.chars[cid]
		if c.status != "wander":
			continue
		var fr: Array = c.get("from", [])
		if fr.size() == 2 and w.now() < w.day(fr):
			continue
		if not w.roll(chance):
			continue
		var at: String = w.pick(inns)
		c.status = "free"
		c.at = at
		if w.report.has("visits"):
			w.report.visits.append([cid, at])
		w.say("%s 객사에 %s 찾아와 묵고 있다 — 등용해 보라." % [w.pname(at), World.i_ga(c.name)], "good")
		return


## 민심이 돌아가려는 자리: 다스리는 군주의 인덕, 삼진에서는 '진의 원수' 세 왕보다 한을 반김
static func support_base(w: World, pid: String) -> float:
	var p: Dictionary = w.provs[pid]
	var lord := w.lord(p.owner)
	var base := 35.0
	if lord != "" and w.chars.has(lord):
		base += float(w.chars[lord].cha) / 4.0
	if p.owner == w.player and w.flags.has("sanqin_hatred") and is_sanqin(pid):
		base += 10.0
	if p.owner == w.player and w.flags.has("mourning"):
		base += 5.0
	return base


static func is_sanqin(pid: String) -> bool:
	return pid in ["chencang", "haozhi", "feiqiu", "xianyang", "yueyang", "gaonu"]


static func fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
