extends RefCounted
## 시험: 성을 두고 싸우는 봇. 치는 싸움이면 고른 길(--way)로 성을 열고, 지키는 싸움이면 벽 위를 오가며 막는다(autotest.gd가 부른다)

const Army = preload("res://src/battle/army.gd")
const Bulwark = preload("res://src/battle/bulwark.gd")

var bot = null
var _order_t := 0.0
var _cd := 0.0
var _seen := ""
var _look := 0.0
var _sent := false
var _jumped := false
var _told := ""


## 이 봇이 맡을 때인가: 성 밖의 적을 깨뜨린 뒤, 또는 지키는 싸움
func mine(war) -> bool:
	if war == null or war.siege == null or bot.battle.phase != "hold":
		return false
	var sg = war.siege
	return sg.mine or sg.opened != "" or sg.clock > 55.0 or not war.army.alive_units(1).any(func(u): return not u in sg.guards)


func command(war, delta: float) -> void:
	var sg = war.siege
	var now := "%s·%s" % [sg.opened, sg.lads.map(func(l): return l.on)]
	if now != _seen:
		_seen = now
		bot.note("성: %.0f초 문 %s(%.0f%%) 사다리 %s 충차 %.0f" % [sg.clock, sg.opened, sg.gate_hp * 100.0, str(sg.lads.map(func(l): return l.on)), sg.ram.z])
	_look -= delta
	if _look <= 0.0 and Game.has_arg("--log-units"):
		_look = 10.0
		for t in 2:
			bot.note("  %s %s" % [["우리", "적"][t], " | ".join(war.army.alive_units(t).map(func(u): return "%s %d 사%d 맞%.1f 명%d(%s) %d,%d→%d,%d" % [u.name, u.men, u.morale, u.engaged, u.order, u.by, u.pos.x, u.pos.y, u.goal.x, u.goal.y]))])
		bot.note("  영웅 %s 체력 %.0f · 떨어진 %s" % [str(bot.battle.hero.pos2().round()), bot.battle.hero.hp, str(war.crowd.fallen_off)])
	if sg.works != null:
		var told := " · ".join(PackedStringArray(sg.works.rows().map(func(q): return "%s %s" % [q[0], q[2]])))
		if told != _told:
			_told = told
			bot.note("흙일: %.0f초 %s" % [sg.clock, told])
	_order_t -= delta
	if _order_t > 0.0 or sg.mine or bot._style in ["solo", "idle", "hint"]:
		return
	_order_t = 9.0
	war.command("charge")


func act(h, delta: float) -> Array:
	var b = bot.battle
	var war = b.war
	var sg = war.siege
	var c = b.crowd
	var p: Vector2 = h.pos2()
	var press := []
	_cd -= delta
	var aim := Vector2.INF
	var bd := 7.0 if Bulwark.zone(p) != 0 or sg.opened != "" else 5.0
	for j in c.query(p, bd, 1):
		if c.state[j] == c.S_ROUT or c.state[j] == c.S_FLY or Bulwark.sheer(p, c.pos[j]):
			continue
		if c.pos[j].distance_to(p) < bd:
			bd = c.pos[j].distance_to(p)
			aim = c.pos[j]
	var go := p
	if sg.mine:
		if sg.opened != "":
			go = Vector2(0, -97.0)
		else:
			go = Vector2(sg.lad_x(1), -86.4)
			for k in 2:
				if sg.lads[k].on:
					go = Vector2(sg.lad_x(k), -85.6)
					if (p.x > 0.0) == (go.x > 0.0):
						break
			if not sg.lads.any(func(l): return l.on):
				go = Vector2(18.0 * (1.0 if p.x >= 0.0 else -1.0), -86.0)          # 걸린 사다리가 없으면 문루 곁에서 문 앞을 본다
			var lone: bool = bot._style in ["solo", "idle", "hint"]          # 벽의 병기를 쓸 줄 모르고 칼만 휘두른다
			for k in 0 if lone else 2:
				if sg.lads[k].on and p.distance_to(Vector2(sg.lad_x(k), -85.0)) < 2.0:
					if _cd <= 0.0:
						_cd = 0.5
						press.append("heavy")
					return [bot._to_input(Vector2(0, 1), h.cam_yaw), press, []]
			if lone:
				pass
			elif _cd <= 0.0 and sg.boil_cd <= 0.0 and sg._under(p) != Vector2.INF:
				_cd = 0.5
				press.append("chance")
			elif _cd <= 0.0 and not _sent and sg.clock > (45.0 if not Game.has_arg("--siege-jump") else 4.0) and not sg.ram.dead:
				_sent = true
				press.append("cmd_charge")
			elif _cd <= 0.0 and sg.clock > 14.0 and (sg.burn_cd <= 0.0 and not sg.ram.dead and sg.ram.z < -44.0 if "fire" in sg.def else b.han_volley_cd <= 0.0):
				_cd = 1.0
				press.append("cmd_volley")
	elif sg.opened != "":
		go = Vector2(0, -100.0)
	else:
		match sg.way:
			"wall":
				go = Vector2(18.2, -87.4) if sg.lads[1].on else Vector2(30.0, maxf(sg.lads[1].z + 5.0, -73.0))
			"call":
				go = Vector2(0, -66.0)
				if b.duel.can_call and _cd <= 0.0:
					_cd = 1.0
					press.append("lock")
			"ruse":
				go = Vector2(0, -62.0)
			_:
				go = Vector2(4.5, maxf(sg.ram.z + 3.5, -73.0))
	if aim != Vector2.INF and bd < (4.0 if sg.opened == "" else 7.0):
		if bd < 3.0 and _cd <= 0.0:
			_cd = 0.17
			press.append("ultimate" if h.momentum >= 100.0 and c.query(p, 8.0, 1).size() >= 6 else ("heavy" if randf() < 0.25 else "light"))
		return [bot._to_input((aim - p).normalized(), h.cam_yaw) if bd > 1.8 else Vector2.ZERO, press, []]
	var to: Vector2 = Bulwark.way(p, go, true) - p
	return [bot._to_input(to.normalized(), h.cam_yaw) if to.length() > 0.8 else Vector2.ZERO, press, []]


## 사진을 찍을 때(이름 → 지금인가)
func shots(sg, b) -> Dictionary:
	if Game.has_arg("--siege-jump") and not _jumped and sg.clock > 0.6:
		_jump(sg, b)
	var z := Bulwark.zone(b.hero.pos2())
	return {"council": b.phase == "council" and b.war.view.council and b.war.view._t > 0.9, "ram": not sg.mine and sg.ram.on and sg.ram.swing > 0.5 and sg.opened == "" and z == 0,
		"climb": not sg.mine and Bulwark.on_ladder(b.hero.pos2()) and b.hero.pos2().y < -80.0, "top": not sg.mine and z == 1 and b.hero.pos2().y < -86.0 and absf(b.hero.pos2().x) < 27.0,
		"yard": sg.opened != "" and b.hero.pos2().y < -98.0, "home": sg.mine and sg.clock > 26.0, "tip": sg.mine and sg.lads.any(func(l): return l.fall > 0.55),
		"boil": sg.mine and sg.boil_cd > 0.0 and sg.boil_cd < 19.1 and sg.ram.on,
		"torch": sg._torch and sg.opened == "" and sg.clock > sg._torch_at + 1.0, "fall": sg.opened == "gate" and sg._door_t > 0.55,
		"strip": Bulwark.on_gate(b.hero.pos2()) and absf(b.hero.pos2().x) < 7.0 and sg._cut > 0.95, "sally": sg.mine and sg._sally > 0.0 and sg._sally < 23.6,
		"tab": Game.has_arg("--shot-tab") and _tab(sg, b), "mark": sg.clock > 7.0 and sg.clock < 40.0 and b.phase == "hold"}


## 사진용: 지휘 화면을 연다
func _tab(sg, b) -> bool:
	if sg.clock < 3.0:
		return false
	if not b.war.view.on:
		b.war.view.open()
	return b.war.view.k > 0.99


## 사진용: 성 밖의 싸움을 건너뛰고 병기가 성벽에 막 닿는 때로 간다
func _jump(sg, b) -> void:
	_jumped = true
	sg.ram.z = sg.RAM_TO + 0.5
	for l in sg.lads:
		l.z = sg.LAD_TO + 0.5
		l.wait = 0.0
	for e in [sg.ram] + sg.lads:
		if e.crew != null:
			e.crew.place(Vector2(e.x, e.z), PI)          # 미는 사람들도 함께
	if Game.has_arg("--strip"):
		b.hero.position = b.gpos(Vector2(3.0, -83.4), 0.0)
	if sg.mine:
		var n := 0
		for u in b.war.army.alive_units(1):
			if u.kind == Army.INF:
				b.war.army.place(u, Vector2([0.0, -30.0, 30.0][n % 3], -70.0 + 6.0 * int(n / 3)), PI)
				n += 1
		return
	for u in b.war.army.alive_units(1):
		if not u in sg.guards:
			for s in u.squads:
				for i in b.war.army._men_of(s):
					b.crowd.damage(i, 999.0, Vector2(0, 1), 0.0, 0.0, false)
	var k := 0
	for u in b.war.army.alive_units(0):
		b.war.army.place(u, Vector2([-6.0, 30.0, 6.0, 0.0, 24.0][k % 5], [-68.0, -66.0, -68.0, -54.0, -48.0][k % 5]), PI)
		u.by = "mind"
		k += 1
	b.hero.position = b.gpos(Vector2(30.0, -73.0) if sg.way == "wall" else Vector2(7.0, -66.0), 0.0)
	for a in b.allies:
		a.place(b.hero.pos2() + Vector2(-2.0 - a.slot, 2.0), PI)
