extends SceneTree
## 싸움터의 병사들이 제 할 일을 하는가(12/30 운영자의 말). 봇에게 한 판을 맡기고 반 초마다 사람들의 자리를 센다.
##   · 병기는(우리 것도 적의 것도) 곁에서 미는 병사가 있을 때만 나아가고, 충차는 미는 병사가 있을 때만 문을 친다
##   · 문이 부서지거나 빗장이 들리면 40초 안에 보병과 쇠뇌가 거의 다 마당에 든다
##   · 적장이 혼자 남으면 우리 군사가 모여 에워싸고, 멀리서 가만히 선 사람이 거의 없다
##   godot --headless --path . --fixed-fps 60 --script tests/storm_check.gd -- --autotest --fast --campaign siege --ratio 0.65 --way gate --duel never --seed 1
const Bulwark = preload("res://src/battle/bulwark.gd")
const HANDS := 3                  # 곁에 이만큼도 없으면 「병사 없이」
const IN_SEC := 40.0
const IN_LEAST := 0.85
const NEAR := 12.0
const NEAR_LEAST := 0.45
const IDLE_MOST := 0.15

var main
var acc := 0.0
var was := {}                     # 병기마다 앞서 잰 자리
var hp := 1.0
var gone := 0.0
var alone := 0.0
var hits := 0
var hits_alone := 0
var open_at := -1.0
var inside := -1.0
var most_in := 0.0
var near := PackedFloat32Array()
var idle := PackedFloat32Array()
var chase := 0.0
var seen: Array[String] = []          # 적장이 혼자 남은 동안의 자리들(어긋났을 때 까닭을 찾으려고)
var bad := 0
var done := false


func _initialize() -> void:
	main = load("res://src/main.tscn").instantiate() if ResourceLoader.exists("res://src/main.tscn") else load("res://main.tscn").instantiate()
	root.add_child(main)


func _say(ok: bool, what: String) -> void:
	print("[할 일] %s %s" % ["맞음" if ok else "어긋남", what])
	bad += 0 if ok else 1


func _process(d: float) -> bool:
	var b = main.current if "current" in main else null
	if done or b == null or not "war" in b or b.war == null:
		return false
	if b.phase in ["victory", "defeat"]:
		done = true
		_end(b)
		return false
	if not b.phase in ["hold", "chase"] or b.duel != null and b.duel.on:
		return false
	acc += d
	if acc < 0.5:
		return false
	acc = 0.0
	if b.war.siege != null:
		_engines(b, b.war.siege)
	if b.phase == "chase":
		_last_man(b)
	return false


func _by(c, at: Vector2, team: int) -> int:
	var n := 0
	for i in c.count:
		if c.team[i] == team and c.alive(i) and absf(c.pos[i].x - at.x) < 4.2 and c.pos[i].y - at.y > -5.5 and c.pos[i].y - at.y < 6.5:
			n += 1
	return n


func _engines(b, sg) -> void:
	var c = b.crowd
	var ours: int = 1 if sg.mine else 0          # 병기를 미는 편
	if sg.opened == "":
		for e in [["충차", sg.ram], ["왼쪽 사다리", sg.lads[0]], ["오른쪽 사다리", sg.lads[1]]]:
			var at := Vector2(e[1].x, e[1].z)
			var step: float = at.distance_to(was.get(e[0], at))
			was[e[0]] = at
			if step > 0.02 and step < 8.0:          # 그보다 크면 새 병기로 갈아 놓은 것
				gone += step
				if _by(c, at, ours) < HANDS:
					alone += step
		if sg.gate_hp < hp - 0.0001:
			hits += 1
			hits_alone += 1 if _by(c, Vector2(sg.ram.x, sg.ram.z), ours) < HANDS else 0
		hp = sg.gate_hp
	elif not sg.mine:
		if open_at < 0.0:
			open_at = b.time
		var all := 0
		var yard := 0
		for i in c.count:
			if c.team[i] == 0 and c.alive(i) and c.kind[i] != 4 and c.state[i] != c.S_ROUT:
				all += 1
				yard += 1 if Bulwark.zone(c.pos[i]) == 2 else 0
		most_in = maxf(most_in, float(yard) / maxf(1.0, all))
		if inside < 0.0 and b.time - open_at >= IN_SEC:
			inside = most_in


func _last_man(b) -> void:
	chase += 0.5
	if b.officer == null or b.officer.hp <= 0.0 or chase < 3.0:          # 처음 몇 걸음은 다가가는 동안
		return
	var c = b.crowd
	var o: Vector2 = b.officer.pos2()
	var all := 0
	var close := 0
	var still := 0
	var reach := NEAR if not c.walls or Bulwark.zone(o) == 2 else 20.0          # 벽 위와 문길은 좁아 둘레에 다 설 수 없다
	for i in c.count:
		if c.team[i] == 0 and c.alive(i):
			all += 1
			if c.pos[i].distance_to(o) < reach:
				close += 1
			elif c.state[i] == c.S_IDLE:
				still += 1
	if near.size() % 6 == 2:
		var where := {}          # 층(0 밖 · 1 벽 · 2 마당)과 맡은 일마다 몇 사람
		for i in c.count:
			if c.team[i] == 0 and c.alive(i):
				var k := "%d층 일%d" % [Bulwark.zone(c.pos[i]) if c.walls else 0, c.job[i]]
				where[k] = int(where.get(k, 0)) + 1
		seen.append("적장 %.0f,%.0f(%d층 · %s) 영웅 %.0f,%.0f · %s" % [o.x, o.y, Bulwark.zone(o) if c.walls else 0, b.officer.state, b.hero.pos2().x, b.hero.pos2().y, where])
	near.append(float(close) / maxf(1.0, all))
	idle.append(float(still) / maxf(1.0, all))


func _mean(a: PackedFloat32Array) -> float:
	var s := 0.0
	for v in a:
		s += v
	return s / maxf(1.0, a.size())


func _end(b) -> void:
	var sg = b.war.siege
	if sg != null:
		_say(alone < 0.5 and hits_alone == 0, "병기가 간 %.0fm 가운데 병사 없이 %.1fm · 문을 친 %d번 가운데 병사 없이 %d번" % [gone, alone, hits, hits_alone])
		if not sg.mine and sg.opened in ["gate", "wall", "ruse", "call"]:
			var k := inside if inside >= 0.0 else most_in
			_say(k >= IN_LEAST or not sg.opened in ["gate", "wall"] or inside < 0.0, "문이 열린 뒤(%s) %.0f초 만에 마당에 든 보병과 쇠뇌 %d%%" % [sg.opened, minf(IN_SEC, b.time - open_at), roundi(k * 100.0)])
	if near.size() > 8:
		_say(_mean(near) >= NEAR_LEAST and _mean(idle) <= IDLE_MOST, "적장이 혼자 남은 %.0f초 동안 둘레에 모인 군사 %d%% · 멀리서 가만히 선 군사 %d%%" % [near.size() * 0.5, roundi(_mean(near) * 100.0), roundi(_mean(idle) * 100.0)])
	else:
		print("[할 일] 적장은 곧 쓰러졌다(%.0f초)" % (near.size() * 0.5))
	if bad > 0:
		print("[할 일] 살펴볼 것: ", " / ".join(seen))
	print("[할 일] %s · %s · 어긋남 %d" % ["통과" if bad == 0 else "실패", b.phase, bad])
	quit(1 if bad > 0 else 0)
