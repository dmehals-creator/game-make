## 천하 지도의 숫자 규칙: 돈·곡식·내정 방침·민심. 숫자의 뜻과 근거는 docs/design.md '천하 지도 숫자' 절.
class_name Rules
extends RefCounted

const ORDERS_BASE := 3
const GOLD_RATE := 0.12          # 상업 × 인구(만) × 이 값 × 민심 배율 = 한 달 돈
const HARVEST_RATE := 25.0       # 농업 × 인구(만) × 이 값 × 민심 배율 = 가을(9월) 곡식
const HARVEST_MONTH := 9
const GRAIN_PER_TROOP := 0.2     # 병사 한 명이 한 달에 먹는 곡식
const RECRUIT_TRAIN := 20.0      # 새로 뽑은 병사의 훈련
const DRAFT_GOLD := 30           # 병사 1000명당 돈
const NO_GOV := 0.35             # 태수가 없을 때의 솜씨
## 방침마다 태수의 어느 능력을 쓰는가
const POLICY_STAT := {"agri": "pol", "comm": "pol", "draft": "cha", "train": "str", "wall": "pol", "soothe": "cha"}
const POLICY_COST := {"wall": 40, "soothe": 50}


static func support_factor(p: Dictionary) -> float:
	return 0.5 + float(p.support) / 200.0


## 태수의 솜씨(0~1): 방침에 맞는 능력 / 100
static func gov_skill(w: World, pid: String, policy: String = "") -> float:
	var p: Dictionary = w.provs[pid]
	var gid: String = p.governor
	if gid == "" or not w.active(gid) or w.chars[gid].at != pid or w.chars[gid].faction != p.owner:
		return NO_GOV
	var stat: String = POLICY_STAT.get(policy if policy != "" else p.policy, "pol")
	return float(w.chars[gid][stat]) / 100.0


static func has_skill_in(w: World, fid: String, skill: String, pid: String = "") -> bool:
	for cid in w.chars_of(fid):
		if w.chars[cid].skill == skill and (pid == "" or w.chars[cid].at == pid):
			return true
	return false


static func gold_income(w: World, pid: String) -> int:
	var p: Dictionary = w.provs[pid]
	return int(p.comm * p.pop * GOLD_RATE * support_factor(p))


static func harvest(w: World, pid: String) -> int:
	var p: Dictionary = w.provs[pid]
	var h: float = p.agri * p.pop * HARVEST_RATE * support_factor(p)
	var gid: String = p.governor
	if gid != "" and w.active(gid) and w.chars[gid].skill == "supply" and w.chars[gid].at == pid:
		h *= 1.25
	return int(h)


static func grain_use(w: World, fid: String) -> int:
	var t := float(w.troops_of(fid))
	if has_skill_in(w, fid, "supply"):
		t *= 0.9
	return int(t * GRAIN_PER_TROOP)


## 한 달 동안 들어오는 돈 합계(화면 표시용)
static func income_of(w: World, fid: String) -> int:
	var g := 0
	for pid in w.provs_of(fid):
		g += gold_income(w, pid)
	return g


static func harvest_of(w: World, fid: String) -> int:
	var g := 0
	for pid in w.provs_of(fid):
		g += harvest(w, pid)
	return g


## 달이 끝날 때: 돈이 들어오고, 곡식을 먹고, 9월이면 거둔다. 곡식이 모자라면 굶는다.
static func month_economy(w: World) -> void:
	for fid in w.factions:
		var f: Dictionary = w.factions[fid]
		if not f.alive:
			continue
		var mine := w.provs_of(fid)
		if mine.is_empty():
			continue
		f.gold = int(f.gold) + income_of(w, fid)
		if w.month == HARVEST_MONTH:
			var h := harvest_of(w, fid)
			f.grain = int(f.grain) + h
			if fid == w.player:
				w.say("가을걷이: 곡식 %s석이 들어왔다." % fmt(h), "econ")
		var use := grain_use(w, fid)
		if int(f.grain) >= use:
			f.grain = int(f.grain) - use
		else:
			f.grain = 0
			for pid in mine:
				var p: Dictionary = w.provs[pid]
				p.train = maxf(0.0, p.train - 10.0)
				p.support = maxf(0.0, p.support - 10.0)
				p.troops = int(p.troops * 0.95)
			if fid == w.player:
				w.say("곡식이 떨어졌다! 병사들이 굶주려 훈련과 민심이 떨어지고 도망치는 자가 나온다.", "warn")


## 달이 끝날 때 땅마다 방침을 하나씩 실행한다
static func month_policies(w: World) -> void:
	for pid in w.provs:
		var p: Dictionary = w.provs[pid]
		if p.offmap:
			continue
		var fid: String = p.owner
		var f: Dictionary = w.factions[fid]
		var g := gov_skill(w, pid)
		var pol: String = p.policy
		var cost: int = POLICY_COST.get(pol, 0)
		if cost > 0 and int(f.gold) < cost:
			pol = "agri"
		elif cost > 0:
			f.gold = int(f.gold) - cost
		match pol:
			"agri":
				p.agri = minf(100.0, p.agri + (1.0 + 2.0 * g) * (1.0 - p.agri / 120.0))
			"comm":
				p.comm = minf(100.0, p.comm + (1.0 + 2.0 * g) * (1.0 - p.comm / 120.0))
			"draft":
				var add := int(p.pop * (60.0 + 90.0 * g))
				var price := int(ceil(add / 1000.0)) * DRAFT_GOLD
				if p.support < 20.0 or int(f.gold) < price:
					add = 0
				if add > 0:
					f.gold = int(f.gold) - price
					var t0 := int(p.troops)
					p.troops = t0 + add
					p.train = (t0 * p.train + add * RECRUIT_TRAIN) / float(t0 + add)
					p.pop = maxf(1.0, p.pop - add / 20000.0)
					p.support = maxf(0.0, p.support - 3.0)
			"train":
				p.train = minf(100.0, p.train + (2.0 + 5.0 * g) * (1.0 - p.train / 110.0))
			"wall":
				p.wall = minf(100.0, p.wall + (1.0 + 3.0 * g) * (1.0 - p.wall / 110.0))
			"soothe":
				p.support = minf(100.0, p.support + 3.0 + 6.0 * g)
		# 민심은 천천히 제자리로 돌아가고, 사람은 민심이 좋으면 조금씩 는다
		var base := support_base(w, pid)
		p.support = clampf(p.support + (base - p.support) * 0.04, 0.0, 100.0)
		if p.support > 50.0 and pol != "draft":
			p.pop = minf(p.pop * 1.004, p.pop + 0.2)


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
