## 장수의 성장(1/1 운영자: "능력치가 너무 쉽게 올라가"). 공으로 많아야 넷, 겪은 일로 많아야 넷. 나머지는 보물의 몫.
## 항우의 무력만 백을 넘는다(106에서 시작해 110까지). 다른 사람은 보물을 다 지녀도 백이다.
class_name Growth
extends RefCounted

const STEPS := [12, 30, 55, 90]      # 공이 이만큼 쌓일 때마다 잘하는 쪽 능력이 하나 오른다
const TAUGHT := 4                    # 기연과 사건에서 배우는 몫(한 사람이 한평생)
const PEER := {"xiangyu": {"str": 110}}
const TOP := 100
const OWN := 98                      # 보물 없이 제 힘으로 닿는 끝


static func top(cid: String, stat: String) -> int:
	return int(PEER.get(cid, {}).get(stat, TOP))


static func own_top(cid: String, stat: String) -> int:
	return int(PEER.get(cid, {}).get(stat, OWN))


static func best(c: Dictionary) -> String:
	return "str" if int(c["str"]) >= int(c["int"]) else "int"


## 공이 old에서 now로 쌓였다. 오른 만큼을 돌려준다
static func by_merit(w: World, cid: String, old: int, now: int) -> int:
	var n := STEPS.filter(func(x): return old < x and now >= x).size()
	return lift(w, cid, best(w.chars[cid]), n)


## 겪은 일로 배운다: 적힌 수의 절반(올림), 한평생 넷까지
static func learn(w: World, cid: String, stat: String, n: int) -> int:
	if n <= 0:
		return lift(w, cid, stat, n)
	var c: Dictionary = w.chars[cid]
	var got := lift(w, cid, stat, mini(ceili(n / 2.0), TAUGHT - int(c.get("taught", 0))))
	c["taught"] = int(c.get("taught", 0)) + got
	return got


static func lift(w: World, cid: String, stat: String, n: int) -> int:
	var c: Dictionary = w.chars[cid]
	if n <= 0:
		c[stat] = maxi(1, int(c[stat]) + n)
		return n
	var room := maxi(0, own_top(cid, stat) - Gifts.bare(w, cid, stat))
	var got := clampi(mini(n, room), 0, maxi(0, top(cid, stat) - int(c[stat])))
	c[stat] = int(c[stat]) + got
	return got


## 더디게 자라기 전의 저장: 그동안 오른 몫의 셋에 하나만 남긴다
static func settle(w: World) -> void:
	if w.old or w.flags.has("_slow_growth"):
		return
	w.flags["_slow_growth"] = true
	for cid in w.chars:
		var s: Dictionary = w.scen.get("chars", {}).get(cid, {})
		for k in ["str", "int", "pol", "cha"]:
			if not s.has(k):
				continue
			var up := Gifts.bare(w, cid, k) - int(s[k])
			if up > 0:
				w.chars[cid][k] = int(w.chars[cid][k]) - up + mini(ceili(up / 3.0), maxi(0, own_top(cid, k) - int(s[k])))
			elif cid == "xiangyu" and k == "str" and up < 0:
				w.chars[cid][k] = mini(top(cid, k), int(w.chars[cid][k]) - up)
