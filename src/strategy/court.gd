## 벼슬(12/29 운영자: "책사를 지정하거나 벼슬을 내리는 기능이 없어"): 책사 · 승상 · 대장군 · 어사대부 · 태복 · 치속내사.
## 한 사람이 한 자리만 맡고, 앉아 있는 동안 나라 전체에 힘이 된다. 내리고 거두는 데 할 일도 돈도 들지 않고(누르는 수를 늘리지 않게),
## 한 번 정하면 그 사람이 떠날 때까지 그대로다. 임금의 나라(w.player)에만 있다. 고증은 docs/history.md 31절, 책사의 귀띔은 advice.gd.
class_name Court
extends RefCounted

const ORDER := ["advisor", "chancellor", "general", "censor", "coach", "granary"]
const SEATS := {
	"advisor": {"name": "책사", "seal": "謀", "stat": "지략", "does": "하려는 일마다 귀띔을 하고, 계략이 잘 통한다"},
	"chancellor": {"name": "승상", "seal": "相", "stat": "정치", "does": "땅마다 돈과 곡식이 더 들어온다"},
	"general": {"name": "대장군", "seal": "將", "stat": "통솔", "does": "어디서 싸우든 우리 군사가 강해진다"},
	"censor": {"name": "어사대부", "seal": "法", "stat": "지략 · 정치", "does": "장수들의 충성이 높은 데 머문다"},
	"coach": {"name": "태복", "seal": "馬", "stat": "무력", "does": "우리 땅 모두 달마다 훈련이 오른다"},
	"granary": {"name": "치속내사", "seal": "粟", "stat": "정치", "does": "군사가 먹는 곡식이 준다"},
}
const FIRST := 8               # 처음 벼슬을 받는 사람의 충성
const STRIP := 5               # 벼슬을 거두면 잃는 충성


## 이 자리에 앉은 사람(""이면 빈자리). 떠났거나 죽었거나 잡힌 사람은 없는 것으로 본다
static func holder(w: World, seat: String) -> String:
	var cid: String = w.posts.get(seat, "")
	return cid if cid != "" and w.active(cid) and w.chars[cid].faction == w.player else ""


static func seat_of(w: World, cid: String) -> String:
	for s in ORDER:
		if w.posts.get(s, "") == cid and holder(w, s) == cid:
			return s
	return ""


## 그 자리에서 보는 능력 하나로 잰 값(0~100)
static func worth(c: Dictionary, seat: String) -> float:
	match seat:
		"advisor":
			return float(c["int"])
		"chancellor", "granary":
			return float(c.pol)
		"general":
			return BattleCalc.lead(c)
		"censor":
			return (float(c["int"]) + float(c.pol)) * 0.5
		"coach":
			return float(c["str"])
	return 0.0


## 이 사람이 앉으면 얻는 것(자리마다 뜻이 다르다. 글은 gain_text)
static func gain(c: Dictionary, seat: String) -> float:
	var v := worth(c, seat)
	match seat:
		"advisor":
			return maxf(0.0, v - 60.0) / 400.0
		"chancellor", "general":
			return maxf(0.0, v - 60.0) / 500.0
		"granary":
			return maxf(0.0, v - 50.0) / 500.0
		"censor":
			return maxf(0.0, v - 50.0) / 5.0
		"coach":
			return maxf(0.0, v - 50.0) / 25.0
	return 0.0


static func gain_text(seat: String, v: float) -> String:
	match seat:
		"advisor":
			return "계략이 통할 가능성 +%d%%" % roundi(v * 100.0)
		"chancellor":
			return "돈과 곡식 +%d%%" % roundi(v * 100.0)
		"general":
			return "우리 군사의 힘 +%d%%" % roundi(v * 100.0)
		"granary":
			return "군사가 먹는 곡식 −%d%%" % roundi(v * 100.0)
		"censor":
			return "장수들의 충성이 %d 높은 데서 머문다" % roundi(v)
		"coach":
			return "우리 땅 모두 훈련 +%.1f/달" % v
	return ""


## 그 세력이 이 자리에서 얻고 있는 것. 벼슬은 플레이어의 나라에만 있다
static func boon(w: World, fid: String, seat: String) -> float:
	if fid != w.player:
		return 0.0
	var cid := holder(w, seat)
	return gain(w.chars[cid], seat) if cid != "" else 0.0


## 앉힐 수 없는 까닭(""이면 앉힐 수 있다)
static func can_sit(w: World, seat: String, cid: String) -> String:
	if not SEATS.has(seat):
		return "없는 자리"
	if not w.active(cid) or w.chars[cid].faction != w.player:
		return "곁에 없는 사람"
	if w.is_lord(cid):
		return "임금은 벼슬을 받지 않는다"
	var need: String = w.chars[cid].get("lead_after", "")
	if need != "" and not w.flags.has(need):
		return "아직 이름 없는 벼슬아치다(소하가 천거한 뒤에)"
	if seat == "general" and shut_general(w):
		return "단을 쌓아 대장을 모시는 날까지 비워 둔다"
	return ""


## 206년 한중: 대장의 단을 쌓기 전에는 대장군 자리를 비워 둔다
static func shut_general(w: World) -> bool:
	return w.chars.has("hanxin") and w.chars.hanxin.get("lead_after", "") != "" and not w.flags.has(w.chars.hanxin.lead_after) \
		and w.chars.hanxin.status == "active" and w.chars.hanxin.faction == w.player


## 이 자리에 앉힐 수 있는 사람을 알맞은 차례로
static func fit(w: World, seat: String) -> Array:
	var out := w.chars_of(w.player).filter(func(x): return can_sit(w, seat, x) == "")
	out.sort_custom(func(a, b): return worth(w.chars[a], seat) > worth(w.chars[b], seat))
	return out


static func appoint(w: World, seat: String, cid: String) -> Dictionary:
	var why := can_sit(w, seat, cid)
	if why != "":
		return {"ok": false, "msg": why}
	if holder(w, seat) == cid:
		return {"ok": false, "msg": "이미 %s 자리에 있다" % SEATS[seat].name}
	var was := seat_of(w, cid)
	if was != "":
		_untitle(w, cid)
		w.posts.erase(was)
	var old := holder(w, seat)
	if old != "":
		_leave(w, old)
	_sit(w, seat, cid)
	var c: Dictionary = w.chars[cid]
	var more := ""
	if not c.get("posted", false):
		c["posted"] = true
		var add := mini(FIRST, 100 - int(c.loyalty))
		if add > 0:
			c.loyalty = int(c.loyalty) + add
			more = " · 충성 +%d" % add
	w.say("%s %s 삼았다. (%s%s)" % [World.eul(w.cname(cid)), World.ro(SEATS[seat].name), gain_text(seat, gain(c, seat)), more], "good")
	return {"ok": true, "msg": "%s %s" % [SEATS[seat].name, w.cname(cid)], "old": old}


static func dismiss(w: World, seat: String) -> Dictionary:
	var cid := holder(w, seat)
	if cid == "":
		return {"ok": false, "msg": "빈자리다"}
	_leave(w, cid)
	w.posts.erase(seat)
	w.say("%s에게서 %s 벼슬을 거두었다. (충성 −%d)" % [w.cname(cid), SEATS[seat].name, STRIP], "")
	return {"ok": true, "msg": "%s 자리가 비었다" % SEATS[seat].name}


## 빈자리를 알맞은 사람으로 한꺼번에(벼슬이 없는 사람 가운데서). 앉힌 자리 수
static func fill(w: World) -> int:
	var n := 0
	while true:
		var best := []
		var bv := 0.0
		for seat in ORDER:
			if holder(w, seat) != "":
				continue
			for cid in fit(w, seat).slice(0, 8):
				if seat_of(w, cid) != "":
					continue
				# 자리마다 잣대가 다르니 가장 잘할 때(능력 100)에 견준 몫으로. 책사와 대장군을 먼저 앉힌다
				var top := gain({"str": 100, "int": 100, "pol": 100, "cha": 100}, seat)
				var v := gain(w.chars[cid], seat) / top * (1.25 if seat in ["advisor", "general"] else 1.0)
				if v > bv:
					bv = v
					best = [seat, cid]
		if best.is_empty():
			return n
		appoint(w, best[0], best[1])
		n += 1
	return n


static func empty_seats(w: World) -> Array:
	return ORDER.filter(func(s): return holder(w, s) == "" and not (s == "general" and shut_general(w)))


## 떠난 사람의 자리를 비우고, 이야기에서 정해진 벼슬을 내린다(사건이 끝날 때 · 달이 바뀔 때). 지난 저장(posts가 없음)에는 처음 벼슬을 채운다
static func sync(w: World) -> void:
	for seat in w.posts.keys():
		var cid: String = w.posts[seat]
		if holder(w, seat) == "":
			w.posts.erase(seat)
			if w.chars.has(cid):
				_untitle(w, cid)
				w.say("%s 자리가 비었다 — %s 곁에 없다." % [SEATS[seat].name, World.i_ga(w.cname(cid))], "warn")
	# 단에 오른 한신은 대장군이다
	if w.flags.has("general_named") and not w.flags.has("court_general"):
		w.flags["court_general"] = w.now()
		if can_sit(w, "general", "hanxin") == "" and holder(w, "general") == "":
			_sit(w, "general", "hanxin")
	# 돌아온 장량은 빈 책사 자리에 앉는다(누가 앉아 있으면 그대로 두고 알리기만)
	if w.start_id == "hanzhong" and w.active("zhangliang") and w.chars.zhangliang.faction == w.player and not w.flags.has("court_zhangliang"):
		w.flags["court_zhangliang"] = w.now()
		if holder(w, "advisor") == "":
			_sit(w, "advisor", "zhangliang")
			w.say("장량을 책사로 삼았다. (%s)" % gain_text("advisor", gain(w.chars.zhangliang, "advisor")), "good")
		else:
			w.say("장량이 왔다. 벼슬 창에서 책사로 모실 수 있다.", "good")


## 처음 벼슬: 자료(scenario)의 posts
static func start(w: World) -> void:
	var d: Dictionary = w.scen.get("posts", {})
	for seat in d:
		if SEATS.has(seat) and can_sit(w, seat, d[seat]) == "" and holder(w, seat) == "" and seat_of(w, d[seat]) == "":
			_sit(w, seat, d[seat])
			w.chars[d[seat]]["posted"] = true


## 곁에서 말하는 사람: 책사 → 가장 지혜로운 사람 → 임금. 말할 사람이 곁에 없는 사건에 대신 선다
static func mouth(w: World) -> String:
	var a := holder(w, "advisor")
	if a != "":
		return a
	var best := w.lord(w.player)
	var bv := 60.0
	for cid in w.chars_of(w.player):
		if not w.is_lord(cid) and w.chars[cid].get("lead_after", "") == "" and float(w.chars[cid]["int"]) > bv:
			bv = float(w.chars[cid]["int"])
			best = cid
	return best


## 이 사람이 지금 곁에서 말할 수 없는 우리 사람인가(떠났거나 · 자리를 비웠거나 · 잡혔거나 · 죽었거나)
static func absent(w: World, cid: String) -> bool:
	if not w.chars.has(cid):
		return false
	var c: Dictionary = w.chars[cid]
	var ours: bool = c.get("orig", "") == w.player or c.faction == w.player
	return ours and not (c.status == "active" and c.faction == w.player)


# ---------- 안에서 쓰는 것 ----------
static func _sit(w: World, seat: String, cid: String) -> void:
	var gone: String = w.posts.get(seat, "")
	if gone != "" and gone != cid and holder(w, seat) == "" and w.chars.has(gone):
		_untitle(w, gone)            # 붙잡히거나 떠난 사람의 이름표도 뗀다
	w.posts[seat] = cid
	var c: Dictionary = w.chars[cid]
	if c.get("title", "") != "" and not _is_seat(c.title):
		c["title0"] = c.title
	c.title = SEATS[seat].name


static func _leave(w: World, cid: String) -> void:
	_untitle(w, cid)
	w.chars[cid].loyalty = maxi(0, int(w.chars[cid].loyalty) - STRIP)


static func _untitle(w: World, cid: String) -> void:
	w.chars[cid].title = w.chars[cid].get("title0", "")


static func _is_seat(t: String) -> bool:
	return ORDER.any(func(s): return SEATS[s].name == t)
