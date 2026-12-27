class_name Talks
extends RefCounted
## 막사의 말: 달이 바뀐 뒤 같은 땅에 있는 두 사람이 주고받는 몇 마디. 누를 것도 고를 것도 없다.
## 다 듣고 나면 두 사람의 충성이 조금 오르고, 함께 싸움에 나가면 기운을 조금 채우고 시작한다.
## 자료 data/talks.json은 tools/ai/voices_talks.py에서 만든다(조건: era 시대 · after 몇 달 뒤 · far 멀리 있어도(편지) · foe 아직 적인 사람).
## 들은 말은 w.flags["talk:<이름>"] = 달, 마지막에 말이 나온 달은 w.flags["talk_at"].

const GAP := 2            # 적어도 두 달에 한 번
const FIRST := 1          # 첫 달은 배울 것이 많아 쉰다
const LOYAL := 2
const WARM := 15.0        # 마음이 통하는 두 사람이 함께 나가면 더 채우고 시작하는 기운

static var _all: Array = []


static func all() -> Array:
	if _all.is_empty():
		var f := FileAccess.open("res://data/talks.json", FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			if d is Array:
				_all = d
	return _all


static func find(id: String) -> Dictionary:
	for t in all():
		if t.id == id:
			return t
	return {}


static func _ours(w: World, cid: String) -> bool:
	return w.chars.has(cid) and w.active(cid) and w.chars[cid].faction == w.player


static func months(w: World) -> int:
	return w.since()


## 지금 그 두 사람이 그 말을 나눌 수 있는가
static func can(w: World, t: Dictionary) -> bool:
	if w.flags.has("talk:" + String(t.id)) or String(t.get("era", w.scen_id)) != w.scen_id or months(w) < int(t.get("after", FIRST)):
		return false
	if t.has("no") and w.flags.has(t.no):          # 그 길을 걷지 않은 판에서는 나오지 않는 말
		return false
	for cid in t.who:
		if not _ours(w, cid):
			return false
	if t.has("foe") and (not w.chars.has(t.foe) or not w.active(t.foe) or w.chars[t.foe].faction == w.player):
		return false
	return t.has("far") or w.chars[t.who[0]].at == w.chars[t.who[1]].at


## 이번 달에 나올 말({} = 없음). 새로 든 사람의 말이 먼저, 나머지는 판마다 다른 차례로.
static func pick(w: World) -> Dictionary:
	if w.now() - int(w.flags.get("talk_at", w.now() - GAP)) < GAP:
		return {}
	if not w.flags.has("talk_salt"):
		w.flags["talk_salt"] = randi() % 100000
	var best := {}
	var top := -1.0
	for t in all():
		if not can(w, t):
			continue
		var v := float(hash("%s%d" % [t.id, int(w.flags["talk_salt"])]) % 1000) / 1000.0
		for cid in t.who:
			if w.scen.chars.has(cid) and String(w.scen.chars[cid].get("faction", "")) != w.player:
				v += 1.0
		if v > top:
			top = v
			best = t
	return best


## 말이 시작됨(끊기면 다음 달에 다시 나온다)
static func begin(w: World) -> void:
	w.flags["talk_at"] = w.now()


static func cut(w: World) -> void:
	w.flags["talk_at"] = w.now() - GAP + 1


## 다 들었다. 돌려줌: 아래에 적을 한 줄
static func finish(w: World, t: Dictionary) -> String:
	w.flags["talk:" + String(t.id)] = w.now()
	var up := []
	for cid in t.who:
		if not w.is_lord(cid):
			w.chars[cid].loyalty = mini(100, int(w.chars[cid].loyalty) + LOYAL)
			up.append(w.cname(cid))
	return "%s의 충성 +%d · 두 사람이 함께 싸움에 나가면 기운을 더 채우고 시작합니다" % [" · ".join(PackedStringArray(up)), LOYAL]


## 함께 나가는 사람들 가운데 마음이 통하는 사람: 동료 → 그 짝
static func close(w: World, party: Array) -> Dictionary:
	var out := {}
	for t in all():
		if w.flags.has("talk:" + String(t.id)) and t.who[0] in party and t.who[1] in party:
			for k in 2:
				if not out.has(t.who[k]):
					out[t.who[k]] = t.who[1 - k]
	return out


## 인재 명부에 적을 벗의 이름들
static func friends(w: World, cid: String) -> Array:
	var out := []
	for t in all():
		if cid in t.who and w.flags.has("talk:" + String(t.id)):
			var o: String = t.who[1] if t.who[0] == cid else t.who[0]
			if w.chars.has(o) and not o in out:
				out.append(o)
	return out
