extends SceneTree
## 일기토의 셈(src/battle/bout.gd)이 약속대로인가. 그림 없이 많이 돌려 이길 몫을 잰다.
##   godot --headless --path . --script tests/duel_check.gd
## 약속(design.md 0-13절 「가」): 아흔이 넘으면 아흔이 못 되는 이에게 특별한 일(꾀) 없이는 98%쯤 이긴다 · 차이 5면 6할, 10이면 8할 ·
## 숨을 보고 방향을 바꾸면 조금 낫다 · 뒤집히는 것은 꾀가 들어맞았을 때뿐 · 한 판은 알맞은 길이

const Bout = preload("res://src/battle/bout.gd")
const Calc = preload("res://src/strategy/battle_calc.gd")
const ALL := ["bow", "horse", "taunt", "lure"]
const TIMES := 1200
var bad := 0


func _ok(c: bool, what: String) -> void:
	print(("[일기토 셈] " if c else "[일기토 셈] 어긋남: ") + what)
	bad += 0 if c else 1


## how: fixed 늘 공격 · guard 늘 방어 · read 숨을 보고 바꾼다 · 뒤에 "+꾀"가 붙으면 권하는 꾀를 두 번 쓴다
## more: arms 두 사람의 무기 · relics 우리가 지닌 보물 · surge 힘겨루기와 마지막 한 합마다 고리에 맞춰 누른 기합
func _run(a: Array, b: Array, how: String, foe_tricks: bool, times := TIMES, level := 1, more := {}) -> Dictionary:
	var out := {"win": 0, "n": 0, "clean_loss": 0, "loss": 0, "foe_hit": 0, "ours": 0}
	var arms: Array = more.get("arms", ["sword", "sword"])
	var surge: float = Bout.SURGE.get(more.get("surge", ""), 1.0)
	for q in times:
		var bt = Bout.new(Bout.side(a[3], "우리", a[0], a[1], "spear", 0.0, ALL if "꾀" in how else [], arms[0], more.get("relics", [])), Bout.side(b[3], "적장", b[0], b[1], b[2], 0.0, ALL if foe_tricks else [], arms[1]), level)
		bt.rng.seed = q * 7919 + 13
		if not foe_tricks:
			bt.them.left = 0
		var hit := false
		while bt.over == 0 and bt.n < 400:
			if how.begins_with("read"):
				# 사람이 할 만한 만큼: 숨이 차면 막고, 고르면 치고, 꾀를 부리려 하면 몰아친다
				if bt.us.dir == Bout.ATTACK and Bout.winded(bt.us):
					bt.us.dir = Bout.GUARD
				elif bt.us.dir == Bout.GUARD and (bt.us.breath > 0.85 or bt.them.dir == Bout.TRICK or Bout.winded(bt.them) and bt.us.breath > 0.55):
					bt.us.dir = Bout.ATTACK
			elif how.begins_with("guard"):
				bt.us.dir = Bout.GUARD
			else:
				bt.us.dir = Bout.ATTACK
			if bt.them.plot != "":
				hit = bt.play(bt.them.plot, false).ok or hit
			elif "꾀" in how and bt.us.left > 0 and bt.n >= 1 and (bt.n % 3 == 1 or bt.gauge < -0.4):
				var c: Dictionary = bt.best(bt.us, bt.them)
				if not c.is_empty():
					out.ours += 1 if bt.play(c.id, true).ok else 0
			if more.get("art", 0) & 1 and Bout.ready(bt.us):
				bt.strike("art", surge, 0)
			elif more.get("art", 0) & 2 and Bout.ready(bt.them):
				bt.strike("art", 1.0, 1)
			elif bt.brink():
				bt.strike("cross", surge)
			elif bt.n in [3, 9]:
				bt.strike("lock", surge)
			else:
				bt.strike()
		out.n += bt.n
		if bt.over > 0:
			out.win += 1
		else:
			out.loss += 1
			out.clean_loss += 0 if hit else 1
		out.foe_hit += 1 if hit else 0
	out["w"] = float(out.win) / times
	out["len"] = float(out.n) / times
	return out


## 고르는 창에 보이는 이길 몫(duel.gd _rehearse와 같은 셈)
func _hope(a: Array, b: Array) -> float:
	var w := 0
	for q in TIMES:
		w += 1 if Bout.rehearse(Bout.side(a[3], "", a[0], a[1], a[2], 0.0, ALL), Bout.side(b[3], "", b[0], b[1], b[2], 0.0, ALL), 1, q) else 0
	return float(w) / TIMES


func _initialize() -> void:
	# 셈의 뼈대: 꾀 없이 겨루면 표와 같다(상대가 우리 방향을 읽는 몫은 빼고)
	for c in [[93, 74, 0.985], [100, 80, 0.985], [80, 90, 0.015], [85, 80, 0.60], [84, 74, 0.80], [80, 80, 0.5], [74, 84, 0.20]]:
		_ok(absf(Calc.duel_odds(c[0], c[1]) - float(c[2])) < 0.03, "표 %d 대 %d = %.3f" % [c[0], c[1], Calc.duel_odds(c[0], c[1])])
	var r := _run([93, 32, "fierce", ""], [74, 48, "fierce", ""], "fixed", false)
	_ok(r.w > 0.965, "아흔 넘는 이(93 대 74), 꾀 없이: 이김 %.3f · %.1f합" % [r.w, r.len])
	r = _run([93, 32, "fierce", ""], [74, 58, "spear", ""], "fixed", true)
	_ok(r.w > 0.90 and r.clean_loss < 0.035 * TIMES, "아흔 넘는 이(93 대 74), 상대가 꾀를 씀: 이김 %.3f · 까닭 없이 진 몫 %.3f" % [r.w, r.clean_loss / float(TIMES)])
	r = _run([80, 98, "guard", ""], [93, 32, "fierce", ""], "read", false)
	_ok(r.w < 0.05, "아흔 못 되는 이(80 대 93), 꾀 없이: 이김 %.3f" % r.w)
	# 아흔이 넘으면 상대가 꾀를 부려도 거의 지지 않는다(꾀에 한 번 걸려도 힘이 한꺼번에 사라지지 않는다). 화면의 이길 몫이 바로 이 셈
	var h := _hope([93, 32, "spear", "fankuai"], [84, 70, "spear", "caoshen"])
	_ok(h > 0.92, "아흔 넘는 이(번쾌 93 대 조참 84), 서로 꾀를 씀: 이김 %.3f" % h)
	h = _hope([93, 32, "spear", "fankuai"], [86, 86, "guard", "zhanghan"])
	_ok(h > 0.78, "아흔 넘는 이(번쾌 93 대 꾀 많은 장한 86), 서로 꾀를 씀: 이김 %.3f" % h)
	var bt := Bout.new(Bout.side("fankuai", "", 93, 32, "spear", 0.0, ALL), Bout.side("zhanghan", "", 86, 86, "guard", 0.0, ALL), 1, 7)
	bt.lean(h)
	_ok(absf(bt.chance() - h) < 0.01, "고르는 창의 몫 %.3f = 겨루는 첫머리의 몫 %.3f" % [h, bt.chance()])
	r = _run([80, 98, "guard", "hanxin"], [90, 50, "fierce", "longju"], "read+꾀", true)
	_ok(r.w > 0.20 and r.w < 0.45, "꾀로 뒤집기(한신 80 대 용저 90): 이김 %.3f · 맞은 꾀 %.2f번 · %.1f합" % [r.w, r.ours / float(TIMES), r.len])
	r = _run([80, 98, "guard", "hanxin"], [100, 72, "fierce", "xiangyu"], "read+꾀", true)
	_ok(r.w < 0.22, "꾀로 뒤집기(한신 80 대 항우 100): 이김 %.3f" % r.w)
	r = _run([80, 60, "spear", ""], [80, 60, "spear", ""], "fixed", false)
	var even: float = r.w
	_ok(r.len > 8.0 and r.len < 24.0, "맞수(80 대 80), 늘 공격: 이김 %.3f · %.1f합" % [r.w, r.len])
	r = _run([80, 60, "spear", ""], [80, 60, "spear", ""], "read", false)
	var good: float = r.w
	_ok(good > even + 0.05 and good < 0.70, "맞수, 숨을 보고 바꿈: 이김 %.3f · %.1f합" % [r.w, r.len])
	r = _run([80, 60, "spear", ""], [80, 60, "spear", ""], "read+꾀", true)
	_ok(r.w > good + 0.04 and r.w < 0.85, "맞수, 숨도 보고 꾀도 씀(상대도 꾀): 이김 %.3f · %.1f합" % [r.w, r.len])
	# 무기의 맛: 무엇을 쥐든 온 판의 이길 몫은 거의 그대로다(맛은 마당마다 다르고, 한 바퀴를 돌면 비긴다)
	for w in [["spear", "sword"], ["sword", "spear"], ["ji", "dao"], ["axe", "sword"], ["shield", "spear"]]:
		r = _run([80, 60, "spear", ""], [80, 60, "spear", ""], "fixed", false, TIMES, 1, {"arms": w})
		_ok(absf(r.w - even) < 0.06, "맞수, 무기 %s 대 %s: 이김 %.3f(칼 대 칼 %.3f) · %.1f합" % [w[0], w[1], r.w, even, r.len])
	# 기합: 고리에 늘 딱 맞춰 누르면 맞수를 조금 더 이기지만, 힘의 차이를 뒤집지는 못한다
	r = _run([80, 60, "spear", ""], [80, 60, "spear", ""], "read", false, TIMES, 1, {"surge": "perfect"})
	_ok(r.w > good + 0.04 and r.w < good + 0.24, "맞수, 고리에 늘 딱 맞춤: 이김 %.3f(누르지 않으면 %.3f)" % [r.w, good])
	r = _run([80, 98, "guard", ""], [93, 32, "fierce", ""], "read", false, TIMES, 1, {"surge": "perfect"})
	_ok(r.w < 0.09, "아흔 못 되는 이(80 대 93), 고리에 늘 딱 맞춤: 이김 %.3f" % r.w)
	# 필살기(M4-12): 둘 다 쓰면 그대로, 우리만 쓰면 꽤 거들지만 힘의 차이를 뒤집지는 못한다
	var both: Dictionary = _run([80, 60, "spear", ""], [80, 60, "spear", ""], "read", false, TIMES, 1, {"art": 3})
	_ok(absf(both.w - good) < 0.06, "맞수, 둘 다 필살기: 이김 %.3f(없으면 %.3f) · %.1f합" % [both.w, good, both.len])
	var solo: Dictionary = _run([80, 60, "spear", ""], [80, 60, "spear", ""], "read", false, TIMES, 1, {"art": 1})
	_ok(solo.w > good + 0.05 and solo.w < good + 0.24, "맞수, 우리만 필살기: 이김 %.3f" % solo.w)
	r = _run([80, 98, "guard", ""], [93, 32, "fierce", ""], "read", false, TIMES, 1, {"art": 1})
	_ok(r.w < 0.08, "아흔 못 되는 이(80 대 93), 우리만 필살기: 이김 %.3f" % r.w)
	# 보물: 저마다 조금씩 거든다
	var top := 0.0
	for id in Bout.GEAR:
		var g: Dictionary = _run([80, 60, "spear", ""], [80, 60, "spear", ""], "read+꾀", true, TIMES, 1, {"relics": [id], "arms": [{"night_sword": "sword", "fuchai_spear": "spear", "bolang_hammer": "hammer", "ba_shield": "shield"}.get(id, "sword"), "sword"]})
		top = maxf(top, g.w)
		print("[일기토 셈]   보물 %s: 이김 %.3f" % [id, g.w])
	_ok(top < 0.80, "보물 하나로 맞수를 이기는 몫의 꼭대기 %.3f" % top)
	r = _run([80, 98, "guard", ""], [93, 32, "fierce", ""], "read", false, TIMES, 1, {"surge": "perfect", "relics": ["salve", "tiger_skin"]})
	_ok(r.w < 0.12, "아흔 못 되는 이(80 대 93), 보물 둘에 고리까지: 이김 %.3f" % r.w)
	r = _run([80, 60, "spear", ""], [74, 46, "fierce", ""], "fixed", true)
	for t in ["fierce", "spear", "guard"]:
		print("[일기토 셈] 맞수 %s: 늘 공격 %.3f · 늘 방어 %.3f · 숨을 봄 %.3f" % [t, _run([80, 60, "spear", ""], [80, 60, t, ""], "fixed", false).w, _run([80, 60, "spear", ""], [80, 60, t, ""], "guard", false).w, _run([80, 60, "spear", ""], [80, 60, t, ""], "read", false).w])
	print("[일기토 셈] 한신 또래(80 대 74), 늘 공격만: 이김 %.3f · %.1f합 · 어려움 %.3f" % [r.w, r.len, _run([80, 60, "spear", ""], [74, 46, "fierce", ""], "fixed", true, TIMES, 2).w])
	print("[일기토 셈] %s" % ("통과" if bad == 0 else "어긋남 %d" % bad))
	quit(1 if bad > 0 else 0)
