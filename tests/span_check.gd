extends SceneTree
## 토산의 널다리(M4-12): 다 쌓이면 다리가 걸리고, 병사가 그리로 벽에 오르고, 장수도 걸어서 건넌다.
## 지키는 쪽이면(--campaign defend) 적이 건너오고, 영웅이 쳐서 떨어뜨릴 수 있다.
##   godot --headless --path . --fixed-fps 60 --script tests/span_check.gd -- --autotest --fast --campaign siege --prep ladder,mound --way wall --no-foe-prep --ratio 0.65 --duel never --seed 1
const Bulwark = preload("res://src/battle/bulwark.gd")
var main
var bad := 0
var on_it := {}
var over := {}
var at := -1.0
var hero_step := 0
var hero_ok := false
var worst := 0.0
var last_y := 0.0
var drops := 0
var was := false
var hit := false


func _initialize() -> void:
	main = load("res://src/main.tscn").instantiate() if ResourceLoader.exists("res://src/main.tscn") else load("res://main.tscn").instantiate()
	root.add_child(main)


func _say(ok: bool, what: String) -> void:
	print("[널다리] %s %s" % ["맞음" if ok else "어긋남", what])
	bad += 0 if ok else 1


func _process(_d: float) -> bool:
	var b = main.current if "current" in main else null
	if b == null or not "war" in b or b.war == null or b.war.siege == null:
		return false
	var sg = b.war.siege
	var w = sg.works
	if w == null or w.mound.is_empty():
		return false
	var laid: bool = Bulwark.ladder[Bulwark.SPAN]
	if laid and at < 0.0:
		at = sg.clock
		print("[널다리] %d초에 걸림" % int(at))
	drops += 1 if was and not laid else 0
	was = laid
	for i in b.crowd.count:
		if b.crowd.team[i] != w.by or not b.crowd.alive(i):
			continue
		var p: Vector2 = b.crowd.pos[i]
		if Bulwark.on_span(p):
			on_it[i] = true
		elif on_it.has(i) and Bulwark.zone(p) == 1 and p.y < -85.0:
			over[i] = true
	var h = b.hero
	if sg.mine and at >= 0.0 and laid and not hit and over.size() >= 3:
		hit = true
		for q in 4:
			w.hit_span(Vector2(46, -86), 3.0)
		_say(not Bulwark.ladder[Bulwark.SPAN], "네 번 치면 널다리가 떨어진다")
	# 장수: 토산 밑에서 벽까지 걸어서
	if not sg.mine and laid and hero_step == 0 and sg.clock > at + 1.0:
		hero_step = 1
		h.position = b.gpos(Vector2(46, -58), 0.0)
		last_y = 0.0
	elif hero_step == 1 and laid:
		h.hp = h.max_hp
		var p: Vector2 = h.pos2()
		var q: Vector2 = b.clamp_hero(p + (Bulwark.way(p, Vector2(42, -87.4), true) - p).normalized() * 0.13, p)
		h.position = b.gpos(q, 0.0)
		worst = maxf(worst, absf(b.ground_y(q) - last_y)) if p.distance_to(q) < 1.0 else worst
		last_y = b.ground_y(q)
		if Bulwark.zone(q) == 1 and q.y < -86.0:
			hero_step = 2
			hero_ok = true
	if b.phase in ["victory", "defeat"] or sg.clock > 200.0 or sg.mine and hit and sg.clock > at + 40.0 or hero_step == 2 and over.size() > 12 and sg.clock > at + 20.0:
		_say(at > 0.0, "널다리가 걸렸다")
		_say(over.size() >= 3, "병사가 건너 벽에 올랐다(%d명)" % over.size())
		if not sg.mine:
			_say(hero_ok and worst < 1.2, "장수가 걸어서 건넌다(가장 큰 턱 %.2f)" % worst)
		print("[널다리] 떨어진 번 %d · 열린 길 「%s」 · %d초 · 어긋남 %d" % [drops, sg.opened, int(sg.clock), bad])
		quit(1 if bad > 0 else 0)
	return false
