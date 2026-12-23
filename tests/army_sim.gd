extends SceneTree
## 부대 싸움만 화면 없이 빠르게 돌려 본다: 상성·옆구리·언덕·명령이 뜻대로 먹는지.
##   godot --headless --path . --script tests/army_sim.gd -- [--case 이름] [--n 판수]

# Game(오토로드)이 등록된 뒤에 읽어야 하므로 preload를 쓰지 않는다
var Crowd: GDScript
var Army: GDScript
var arg := {}


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for k in a.size():
		if a[k].begins_with("--"):
			arg[a[k].trim_prefix("--")] = a[k + 1] if k + 1 < a.size() and not a[k + 1].begins_with("--") else "1"
	_go.call_deferred()


func _go() -> void:
	Crowd = load("res://src/battle/crowd.gd")
	Army = load("res://src/battle/army.gd")
	if Crowd == null or Army == null or not Army.can_instantiate():
		quit(1)
		return
	var n := int(arg.get("n", "4"))
	var want: String = arg.get("case", "")
	for c in ["inf_inf", "cav_bow", "cav_inf_front", "cav_inf_flank", "cav_inf_walk", "bow_inf", "bow_cav", "cav_cav", "hammer", "pinned_only", "bow_line"]:
		if want != "" and want != c:
			continue
		var win := [0, 0]
		var sec := 0.0
		var left := [0.0, 0.0]
		var brk := 0.0
		for s in n:
			seed(100 + s)
			var r := await _duel(c)
			win[0 if r.win else 1] += 1
			sec += r.sec
			left[0] += r.left[0]
			left[1] += r.left[1]
			brk += r.first
		print("%-15s 이김 %d/%d · %.0f초 · 남은 병사 우리 %.0f%% 적 %.0f%%" % [c, win[0], n, sec / n, left[0] / n * 100.0, left[1] / n * 100.0])
	quit()


## 한 부대(또는 몇 부대)끼리 붙여 본다
func _duel(c: String) -> Dictionary:
	var crowd = Crowd.new()
	crowd.quick = true
	get_root().add_child(crowd)
	crowd.setup([700, 700, 40, 300, 160])
	crowd.hero_alive = false
	var army = Army.new()
	get_root().add_child(army)
	army.setup(crowd)
	var I: int = Army.INF
	var B: int = Army.BOW
	var V: int = Army.CAV
	var ours: Array = []
	var foes: Array = []
	var up := PI   # 우리 앞쪽(-z)
	match c:
		"inf_inf":
			ours = [[I, Vector2(0, 0), 50]]
			foes = [[I, Vector2(0, -30), 50]]
		"cav_bow":
			ours = [[V, Vector2(0, 5), 30]]
			foes = [[B, Vector2(0, -35), 45]]
		"cav_inf_front":
			ours = [[V, Vector2(0, 5), 30]]
			foes = [[I, Vector2(0, -35), 50]]
		"cav_inf_flank":
			ours = [[V, Vector2(38, -35), 30]]
			foes = [[I, Vector2(0, -35), 50]]
		"cav_inf_walk":
			ours = [[V, Vector2(0, 5), 30]]
			foes = [[I, Vector2(0, -35), 50]]
		"bow_inf":
			ours = [[B, Vector2(0, 0), 45]]
			foes = [[I, Vector2(0, -36), 50]]
		"bow_cav":
			ours = [[B, Vector2(0, 0), 45]]
			foes = [[V, Vector2(0, -40), 30]]
		"cav_cav":
			ours = [[V, Vector2(0, 5), 30]]
			foes = [[V, Vector2(0, -35), 30]]
		"hammer":
			# 보병이 붙잡고 기병이 옆을 친다
			ours = [[I, Vector2(0, 0), 50], [V, Vector2(28, 0), 30]]
			foes = [[I, Vector2(0, -30), 50], [I, Vector2(-20, -30), 50]]
		"pinned_only":
			ours = [[I, Vector2(0, 0), 50], [I, Vector2(20, 0), 50]]
			foes = [[I, Vector2(0, -30), 50], [I, Vector2(-20, -30), 50]]
		"bow_line":
			# 앞줄 보병이 막고 뒤에서 쇠뇌가 쏜다(적은 보병 둘)
			ours = [[I, Vector2(0, 0), 50], [B, Vector2(0, 12), 45]]
			foes = [[I, Vector2(0, -30), 50], [I, Vector2(-20, -30), 50]]
	for o in ours:
		army.add_unit(0, o[0], "우리", o[1], up, o[2], 70.0)
	for o in foes:
		army.add_unit(1, o[0], "적", o[1], 0.0, o[2], 70.0)
	var mine: Array = army.alive_units(0)
	var them: Array = army.alive_units(1)
	match c:
		"cav_inf_flank":
			army.order(mine[0], Army.ATTACK, Vector2.INF, them[0])
		"hammer":
			army.order(mine[0], Army.ATTACK, Vector2.INF, them[0])
			army.order(them[0], Army.ATTACK, Vector2.INF, mine[0])
			army.order(them[1], Army.HOLD)
		"bow_inf", "bow_cav":
			army.order(mine[0], Army.HOLD)
			army.order(them[0], Army.ATTACK, Vector2.INF, mine[0])
		"bow_line":
			army.order(mine[0], Army.HOLD)
			army.order(mine[1], Army.HOLD)
			army.order(them[0], Army.ATTACK, Vector2.INF, mine[0])
			army.order(them[1], Army.ATTACK, Vector2.INF, mine[0])
		"cav_inf_front", "cav_bow":
			army.order(mine[0], Army.ATTACK, Vector2.INF, them[0])
		_:
			for k in mine.size():
				army.order(mine[k], Army.ATTACK, Vector2.INF, them[k % them.size()])
			for k in them.size():
				army.order(them[k], Army.ATTACK, Vector2.INF, mine[k % mine.size()])
	var t := 0.0
	var dt := 1.0 / 30.0
	var hammer_t := 0.0
	while t < 180.0:
		crowd.tick(dt)
		army.tick(dt)
		t += dt
		if c == "hammer" and them[0].broken:
			break
		if c == "hammer" and hammer_t == 0.0 and them[0].engaged > 0.25:
			hammer_t = t
			army.order(mine[1], Army.ATTACK, Vector2.INF, them[0])
		if army.alive_units(0).is_empty() or army.alive_units(1).is_empty():
			break
	var men := [0.0, 0.0]
	var all := [0.0, 0.0]
	for u in army.units:
		men[u.team] += 0 if u.broken else u.men
		all[u.team] += u.men0
	var r := {"win": (army.alive_units(1).is_empty() or (c == "hammer" and them[0].broken)) and not army.alive_units(0).is_empty(), "sec": t, "left": [men[0] / all[0], men[1] / all[1]], "first": 0.0}
	if arg.has("log"):
		print("   ", c, " t=%.0f " % t, army.log, " 전세 %.0f" % army.tide)
	army.queue_free()
	crowd.queue_free()
	await process_frame
	return r
