extends SceneTree
## 공성과 수성의 준비(M4-11)가 제대로 도는가. 봇에게 한 판을 맡기고 본다.
##   · 토산 · 땅굴 · 밑 파기는 일꾼이 붙어 있을 때만 나아간다
##   · 막는 것이 없으면 토산에 쇠뇌가 오르고, 땅굴로 든 병사가 문을 연다 / 막는 것이 있으면 토산이 무너지고 땅굴이 막힌다
##   · 고르는 규칙: 값을 못 치를 것을 권하지 않고, 아는 적의 준비를 피하거나 맞선다
##   godot --headless --path . --fixed-fps 60 --script tests/prep_check.gd -- --autotest --fast --campaign siege --prep mound,tunnel --way dig --no-foe-prep --ratio 0.65 --duel never --seed 1
const Preps = preload("res://src/battle/preps.gd")
const Bulwark = preload("res://src/battle/bulwark.gd")

var main
var bad := 0
var was := {}
var alone := 0
var worked := 0
var up := false          # 쇠뇌가 벽보다 높이 섰다
var inside := 0
var opened := ""
var fell := false
var smoked := false
var done := false


func _initialize() -> void:
	_rules()
	main = load("res://src/main.tscn").instantiate() if ResourceLoader.exists("res://src/main.tscn") else load("res://main.tscn").instantiate()
	root.add_child(main)


func _say(ok: bool, what: String) -> void:
	print("[준비 시험] %s %s" % ["맞음" if ok else "어긋남", what])
	bad += 0 if ok else 1


func _rules() -> void:
	var poor := {"gold": 0, "grain": 0, "month_grain": 2000}
	var ok := true
	var any := {}
	for sd in 400:
		var d := Preps.foe_def(sd, 60.0, 50.0 + sd % 50, sd % 3)
		var a := Preps.foe_att(sd, false)
		any[Preps.names(a)] = true
		for x in d:
			any[x] = true
			ok = ok and d.count(x) == 1
		ok = ok and d == Preps.foe_def(sd, 60.0, 50.0 + sd % 50, sd % 3) and a.size() == Preps.N_ATT
		for purse in [poor, {}, {"gold": 500, "grain": 9000, "month_grain": 2000}]:
			var x := Preps.best_att(d, 60.0, [], purse)
			var y := Preps.best_def(a, purse)
			ok = ok and x.size() == 2 and Preps.can_pay(x, purse) and Preps.can_pay(y, purse) and (y.size() == Preps.N_DEF or purse == poor)
	_say(ok, "같은 씨는 같은 답 · 값을 치를 수 있는 것만 권함")
	_say(any.size() == 9, "적이 여러 가지로 갖추어 온다(%d)" % any.size())
	_say(not "ram" in Preps.best_att(["fire", "earth"], 60.0, [], {}), "충차를 막는 성에는 다른 것을 권함")
	_say("sap" in Preps.best_def(["ram", "mound"], {}) and "jar" in Preps.best_def(["tunnel"], {}), "아는 병기를 막는 것을 권함")


func _process(_d: float) -> bool:
	var b = main.current if "current" in main else null
	if done or b == null or not "war" in b or b.war == null or b.war.siege == null:
		return false
	var sg = b.war.siege
	var w = sg.works
	if w != null and b.phase == "hold":
		for e in [["토산", w.mound], ["땅굴", w.tunnel], ["밑 파기", w.sap]]:
			if e[1].is_empty():
				continue
			if float(e[1].k) > float(was.get(e[0], 0.0)) and e[1].crew != null:
				worked += 1
				if e[1].crew.hands < e[1].crew.least:
					alone += 1
			was[e[0]] = e[1].k
		if w.manned:
			for i in b.crowd.query(w.MOUND, 4.0, w.by):
				if b.ground_y(b.crowd.pos[i]) > Bulwark.TOP:
					up = true
		for m in w.tunnel.get("men", []):
			if Bulwark.zone(b.crowd.pos[m.i]) == 2 and sg.opened == "":
				inside = maxi(inside, 1 + int(m.leg))
		smoked = smoked or int(sg.stats.get("jar", 0)) > 0
		opened = sg.opened
	if w != null:          # 무너지는 그 순간에 싸움이 끝나기도 한다
		fell = fell or not w.mound.is_empty() and w.mound.dead and int(sg.stats.get("sap", 0)) > 0
	if b.phase in ["victory", "defeat"] or sg.clock > 260.0:
		done = true
		_say(worked > 200 and alone == 0, "일꾼이 있을 때만 나아감(%d번 가운데 사람 없이 %d)" % [worked, alone])
		if sg.mine:
			_say(fell, "토산이 무너졌다")
			_say(smoked, "땅굴이 막혔다")
			_say(b.ground_y(w.MOUND) < 3.0, "무너진 자리가 낮아졌다(%.1f)" % b.ground_y(w.MOUND))
		else:
			if not w.mound.is_empty():
				_say(up, "쇠뇌가 벽보다 높은 곳에 섰다")
			if not w.tunnel.is_empty():
				_say(inside >= 2, "땅굴로 마당에 들었다")
				_say(opened == "dig", "땅굴로 든 병사가 문을 열었다 「%s」" % opened)
		print("[준비 시험] %s" % ("통과" if bad == 0 else "어긋남 %d" % bad))
		quit(1 if bad > 0 else 0)
	return false
