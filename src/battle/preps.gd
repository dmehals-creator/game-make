extends RefCounted
## 공성과 수성의 준비(1/1 M4-11, design.md 0-17절). 치는 쪽은 둘, 지키는 쪽은 셋을 골라 온다. 서로 물고 물린다:
##   토산 ↔ 토산 밑 파기 · 땅굴 ↔ 묻은 항아리 · 충차 ↔ 불화살과 문 뒤 흙 · 운제 ↔ 끓는 물과 통나무
## 여기에는 고르는 규칙만 있다(화면도 자동 적재 Game도 부르지 않는다: 지도의 창과 싸움터가 같은 답을 내야 하므로).
## 싸움터에서의 움직임은 siege.gd(충차 · 운제 · 물 · 불)와 earthwork.gd(토산 · 땅굴 · 밑 파기 · 항아리 · 문 뒤 흙).

const ATT := ["ram", "ladder", "mound", "tunnel"]
const DEF := ["water", "log", "fire", "earth", "sap", "jar"]
const N_ATT := 2
const N_DEF := 3
## month = 이만큼(달) 더 에워싸고 있어야 한다: 군사가 그만큼 곡식을 더 먹고, 성안도 하나를 더 갖춘다
const INFO := {
	"ram": {"name": "충차", "do": "성문을 들이받아 부순다", "gold": 0, "month": 0, "way": "gate"},
	"ladder": {"name": "운제", "do": "사다리 둘로 벽에 올라 빗장을 든다", "gold": 0, "month": 0, "way": "wall"},
	"mound": {"name": "토산", "do": "벽보다 높이 쌓아 쇠뇌로 쓸고, 널다리로 벽에 오른다", "gold": 20, "month": 1, "way": ""},
	"tunnel": {"name": "땅굴", "do": "성안 마당으로 파고들어 문을 연다", "gold": 60, "month": 1, "way": "dig"},
	"water": {"name": "끓는 물", "do": "사다리에 오른 적과 문 앞에 쏟는다", "gold": 0, "month": 0, "foe": ["ladder"]},
	"log": {"name": "돌과 통나무", "do": "굴려서 사다리를 쓸어 내린다", "gold": 0, "month": 0, "foe": ["ladder"]},
	"fire": {"name": "불화살", "do": "쇠뇌대가 다가오는 충차를 태운다", "gold": 30, "month": 0, "foe": ["ram"]},
	"earth": {"name": "문 뒤 흙", "do": "문이 더디 열린다. 기병도 못 나간다", "gold": 10, "month": 0, "foe": ["ram"]},
	"sap": {"name": "토산 밑 파기", "do": "쌓은 토산을 무너뜨린다", "gold": 30, "month": 0, "foe": ["mound"]},
	"jar": {"name": "묻은 항아리", "do": "땅굴 소리를 듣고 연기를 불어 넣는다", "gold": 10, "month": 0, "foe": ["tunnel"]},
}


static func title(id: String) -> String:
	return String(INFO[id].name)


static func names(ids: Array) -> String:
	return " · ".join(PackedStringArray(ids.map(func(x): return title(x))))


static func month(ids: Array) -> int:
	return 1 if ids.any(func(x): return int(INFO[x].month) > 0) else 0


## {gold, grain}. month_grain = 온 군사가 한 달 먹는 곡식
static func cost(ids: Array, month_grain: int) -> Dictionary:
	var g := 0
	for x in ids:
		g += int(INFO[x].gold)
	return {"gold": g, "grain": month(ids) * month_grain}


## purse = {gold, grain, month_grain}. 비어 있으면(본보기 싸움) 값을 묻지 않는다
static func can_pay(ids: Array, purse: Dictionary) -> bool:
	if purse.is_empty():
		return true
	var c := cost(ids, int(purse.get("month_grain", 0)))
	return (int(c.gold) == 0 or int(c.gold) <= int(purse.get("gold", 0))) and (int(c.grain) == 0 or int(c.grain) <= int(purse.get("grain", 0)))


## 성을 지키는 적이 갖춘 것, 눈에 띄는 차례로. 마지막 하나는 우리가 오래 에워쌌을 때만 쓴다(def_list)
static func foe_def(sd: int, wall: float, wit: float, lv: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var pool := DEF.duplicate()
	var out := []
	var n := 1 + (1 if wit >= 70.0 or wall >= 75.0 else 0) + (1 if lv >= 2 else 0)
	while out.size() < mini(n, N_DEF) + 1:
		out.append(pool.pop_at(rng.randi() % pool.size()))
	return out


## 우리가 att를 골랐을 때 성안에 실제로 갖추어진 것
static func def_list(full: Array, att: Array) -> Array:
	return full.slice(0, full.size() - 1 + month(att))


## 성을 치러 온 적이 갖추어 온 둘: 벽에서 할 일이 없는 싸움이 되지 않게 운제는 늘 오고, 다른 하나가 달라진다
static func foe_att(sd: int, moat: bool) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	if moat:
		return ["ram", "mound"]
	var bag := [["ladder", "ram"], ["ladder", "ram"], ["ladder", "ram"], ["ladder", "mound"], ["ladder", "mound"], ["ladder", "tunnel"], ["ladder", "tunnel"]]
	return bag[rng.randi() % bag.size()]


## 그 가운데 우리가 아는 것: 첩자가 있으면 모두, 우리 책사가 더 밝으면 하나만 빼고, 아니면 절반
static func known(ids: Array, spy: bool, ours: float, theirs: float) -> Array:
	if spy:
		return ids
	return ids.slice(0, maxi(1, ids.size() - 1) if ours >= theirs else ids.size() / 2)


## 상대의 what이 막는 것 가운데 ids에 든 것
static func foiled_by(id: String, defs: Array) -> Array:
	return defs.filter(func(d): return id in INFO[d].foe)


## 치는 쪽의 추천 둘. seen = 아는 적의 준비, no = 못 쓰는 것
static func best_att(seen: Array, wall: float, no: Array, purse: Dictionary) -> Array:
	var score := {"ram": 3.0 if wall < 75.0 else 2.2, "ladder": 2.6, "mound": 1.6 + (0.6 if wall >= 75.0 else 0.0), "tunnel": 1.7}
	for id in score:
		score[id] -= 0.9 * foiled_by(id, seen).size() * (2.0 if id in ["mound", "tunnel"] else 1.0)
	var best := ["ram", "ladder"]
	var bs := -99.0
	for i in ATT.size():
		for j in range(i + 1, ATT.size()):
			var q := [ATT[i], ATT[j]]
			if q.any(func(x): return x in no) or not can_pay(q, purse):
				continue
			var s: float = score[q[0]] + score[q[1]] - 0.3 * month(q)
			if s > bs:
				bs = s
				best = q
	return best


## 지키는 쪽의 추천 셋: 아는 병기마다 그것을 막는 것부터, 남는 자리는 두루 쓰이는 것으로
static func best_def(seen: Array, purse: Dictionary) -> Array:
	var out := []
	for turn in 2:
		for a in seen:
			var c := DEF.filter(func(d): return a in INFO[d].foe)
			if turn < c.size() and out.size() < N_DEF and can_pay(out + [c[turn]], purse):
				out.append(c[turn])
	for d in ["water", "fire", "log", "earth", "jar", "sap"]:
		if out.size() < N_DEF and not d in out and can_pay(out + [d], purse):
			out.append(d)
	return out
