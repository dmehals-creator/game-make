extends Node3D
## 흙으로 하는 꾀(1/1 M4-11, design.md 0-17절): 토산을 쌓고 그 밑을 파 무너뜨리고, 땅굴을 파고 항아리로 엿듣고, 문 안쪽을 흙으로 막는다.
## 토산과 땅굴은 사람이 있어야 나아간다(crew.gd): 일꾼이 쓰러지면 멎고, 곁의 보병이 와서 붙는다.
## 토산의 높이는 Bulwark.heap에 있어 사람이 저절로 그 비탈을 오른다.

const Army = preload("res://src/battle/army.gd")
const Crowd = preload("res://src/battle/crowd.gd")
const Crew = preload("res://src/battle/crew.gd")
const Bulwark = preload("res://src/battle/bulwark.gd")
const Works = preload("res://src/render/works.gd")

const MOUND := Vector2(46.0, -71.2)           # 성벽에 붙여 쌓는다(1/1 운영자: "성벽과 가까워져서 바로 성으로 올라 갈 수 있어야")
const TOP_SPOT := Vector2(43.2, -68.6)        # 널다리가 걸린 뒤 쇠뇌대가 비켜서는 자리(꼭대기의 서쪽 뒤)
const SPAN_HP := 4
const SHAFT := Vector2(-46.0, -50.0)
const EXIT: Vector2 = Bulwark.DIGS[1]          # 땅굴이 뚫리는 마당의 자리
const PIT: Vector2 = Bulwark.DIGS[0]            # 지키는 쪽이 토산 밑으로 파 들어가는 자리
const BAR := Vector2(0.0, -97.2)
const RAISE_SEC := [13.0, 30.0]               # 일꾼이 다 찼을 때 토산을 다 쌓는 때(우리가 · 적이). 우리 것이 느리면 사다리가 먼저 걸려 쓸 데가 없었다
const DIG_SEC := 40.0
const SAP_SEC := 30.0
const MINERS := 18                            # 땅굴로 드는 사람
const SEATS := [Vector2(-0.9, -8.2), Vector2(0.9, -8.2), Vector2(-2.8, -7.9), Vector2(2.8, -7.9), Vector2(-4.7, -7.2), Vector2(4.7, -7.2), Vector2(-6.4, -6.0), Vector2(6.4, -6.0)]
const PIT_SEATS := [Vector2(-1.0, -2.1), Vector2(1.0, -2.1), Vector2(-2.2, -1.2), Vector2(2.2, -1.2), Vector2(-2.4, 0.4), Vector2(2.4, 0.4)]

var sg = null                     # siege.gd
var crowd = null
var army = null
var battle = null
var by := 0                       # 치는 편
var mound := {}                   # {z, k 쌓인 만큼, crew, dead, done, node, fall}
var tunnel := {}                  # {z, k 판 만큼, crew, dead, done, node, men, t}
var sap := {}                     # {k, crew}
var manned := false               # 토산 위에 쇠뇌가 올라 있다
var _bar_t := 0.0
var _t := 0.0
var _rain := 0.0
var _earth: Node3D = null
var span := {"on": false, "node": null, "wait": 0.0, "hp": SPAN_HP, "t": 0.0, "lone": 0.0, "n": 0}          # 토산에서 벽으로 건너지른 널다리
var _base := [0.5, 1.0]           # 토산이 없을 때의 성가퀴


func setup(s) -> void:
	sg = s
	crowd = s.crowd
	army = s.army
	battle = s.battle
	by = 1 if s.mine else 0
	Bulwark.heap = Vector4.ZERO
	_base = [army.cover, army.parapet]
	if "mound" in s.att:
		mound = {"z": s._home_z(-7.0), "k": 0.0, "dead": false, "done": false, "fall": -1.0, "node": Works.alone(self, _hill()), "crew": _gang(SEATS, 3, Vector2(MOUND.x, s._home_z(-7.0)), by)}
		mound.node.position = Vector3(MOUND.x, 0.0, MOUND.y)
		mound.node.visible = false
	if "tunnel" in s.att:
		tunnel = {"z": s._home_z(-7.0), "k": 0.0, "dead": false, "done": false, "node": Works.alone(self, _shaft()), "men": [], "t": 0.0, "crew": _gang(PIT_SEATS, 2, Vector2(SHAFT.x, s._home_z(-7.0)), by)}
		tunnel.node.position = battle.gpos(SHAFT, 0.0)
		tunnel.node.visible = false
	if "sap" in s.def and not mound.is_empty():
		sap = {"k": 0.0, "crew": _gang(PIT_SEATS, 2, PIT, 1 - by)}
		Works.alone(self, _shaft(), Transform3D(Basis(Vector3.UP, PI), Vector3(PIT.x, 0.0, PIT.y)))
	_dress()


func _gang(seats: Array, least: int, at: Vector2, team: int):
	var c = Crew.new(crowd, team, seats, least, seats.size())
	c.muster(at, PI, seats.size(), 5.0)
	return c


# ---------- 모양 ----------
func _hill() -> ArrayMesh:
	var w := Works.new()
	w.ink(Works.MUD, Works.SOIL)
	var h: float = Bulwark.HEAP_H
	w.lathe(Vector3.ZERO, [Vector2(Bulwark.HEAP_R, -0.1), Vector2(7.4, h * 0.404), Vector2(5.6, h * 0.75), Vector2(Bulwark.HEAP_TOP, h), Vector2(0.0, h + 0.02)], 22)
	# 흙이 흘러내리지 않게 박은 말뚝과 가로댄 통나무
	w.ink(Works.LOG, Works.BARK)
	for ring in [[7.5, 0.385], [5.7, 0.73]]:
		for i in 16:
			var a: float = TAU * i / 16.0 + ring[1]
			var b: float = a + TAU / 16.0
			var y: float = h * ring[1]
			w.pole(Vector3(cos(a) * ring[0], y - 0.5, sin(a) * ring[0]), Vector3(cos(a) * ring[0], y + 0.75, sin(a) * ring[0]), 0.10, 0.08, 6)
			w.pole(Vector3(cos(a) * ring[0], y + 0.35, sin(a) * ring[0]), Vector3(cos(b) * ring[0], y + 0.35, sin(b) * ring[0]), 0.11, 0.11, 6)
	# 꼭대기의 성벽 쪽에 흙 자루를 쌓아 가슴까지 가린다
	w.ink(Works.HEMP_D, Works.SACK)
	for i in 9:
		var a := PI * 1.5 + (i - 4) * 0.21
		for lay in 2:
			w.sack(Vector3(cos(a + lay * 0.1) * 3.9, h + lay * 0.34, sin(a + lay * 0.1) * 3.9), -a, 1.15)
	return w.mesh()


func _shaft() -> ArrayMesh:
	var w := Works.new()
	w.ink(Works.BLACK, Works.DARK)
	w.disc(Vector3(0, 0.07, 0), 1.25)
	w.ink(Works.MUD_D, Works.SOIL)
	for i in 9:
		var a := PI * 0.95 + i * 0.27
		w.lathe(Vector3(cos(a) * 2.0, -0.05, -sin(a) * 2.0 * 0.9), [Vector2(0.95, 0.0), Vector2(0.55, 0.45 + 0.1 * sin(i * 2.0)), Vector2(0.0, 0.75)], 8)
	w.ink(Works.LOG, Works.BARK)
	for s in [-1.0, 1.0]:
		w.pole(Vector3(s * 1.35, 0, -0.9), Vector3(s * 1.35, 2.1, -0.9), 0.13, 0.11)
		w.pole(Vector3(s * 1.35, 0, 0.9), Vector3(s * 1.35, 2.1, 0.9), 0.13, 0.11)
		w.pole(Vector3(s * 1.35, 2.1, -1.2), Vector3(s * 1.35, 2.1, 1.2), 0.12, 0.12)
	for i in 6:
		w.pole(Vector3(-1.7, 2.3, -1.1 + i * 0.44), Vector3(1.7, 2.3, -1.1 + i * 0.44), 0.10, 0.10)
	return w.mesh()


## 벽 위의 솥과 통나무, 마당의 항아리, 문 안쪽의 흙: 고른 것이 눈에 보인다
func _dress() -> void:
	var w := Works.new()
	for s in [-1.0, 1.0]:
		if "water" in sg.def:
			for x in [25.0, 34.0]:
				w.ink(Works.BRONZE.darkened(0.45), Works.STONE)
				w.lathe(Vector3(s * x, Bulwark.TOP + 0.45, -89.9), [Vector2(0.22, 0.0), Vector2(0.62, 0.25), Vector2(0.72, 0.7), Vector2(0.60, 0.72), Vector2(0.0, 0.62)], 12)
				w.ink(Works.ROCK, Works.STONE)
				for q in 3:
					w.box(Vector3(s * x + cos(q * 2.1) * 0.5, Bulwark.TOP + 0.22, -89.9 + sin(q * 2.1) * 0.5), Vector3(0.3, 0.5, 0.3))
				battle.fx.fire(Vector3(s * x, Bulwark.TOP + 0.05, -89.9), 0.42, 400.0, 0.5)
		if "log" in sg.def:
			w.ink(Works.LOG, Works.BARK)
			for q in 6:
				var lay := 0 if q < 3 else (1 if q < 5 else 2)
				var k := q if q < 3 else (q - 3 if q < 5 else 0)
				w.pole(Vector3(s * 38.5 - 1.5, Bulwark.TOP + 0.22 + lay * 0.36, -90.0 + (k + lay * 0.5) * 0.42), Vector3(s * 38.5 + 1.5, Bulwark.TOP + 0.22 + lay * 0.36, -90.0 + (k + lay * 0.5) * 0.42), 0.2, 0.19)
	if "jar" in sg.def:
		for q in 5:
			w.jar(Vector3(-32.0 + q * 2.2, -0.35, -96.2), 1.25)          # 벽 안쪽을 따라 묻고 사람이 귀를 댄다
	if w.tris() > 0:
		Works.alone(self, w.mesh())
	if "earth" in sg.def:
		var e := Works.new()
		e.ink(Works.MUD_D, Works.SOIL)
		for q in 11:
			e.lathe(Vector3(-3.4 + 0.68 * q, -0.1, -91.5 - 1.3 * (q % 2)), [Vector2(2.1, 0.0), Vector2(1.5, 1.7), Vector2(0.8, 3.0 + 0.5 * sin(q * 1.9)), Vector2(0.0, 3.7)], 9)
		e.ink(Works.HEMP_D, Works.SACK)
		for q in 10:
			e.sack(Vector3(-3.2 + 0.7 * q, 0.0, -94.9), 0.1 * sin(q), 1.3)
		_earth = Works.alone(self, e.mesh())


# ---------- 매 프레임(siege.tick) ----------
func tick(delta: float) -> void:
	_t += delta
	if not mound.is_empty():
		_mound_tick(delta)
	if not tunnel.is_empty():
		_tunnel_tick(delta)


## 전세가 끝난 뒤에도 무너지던 토산은 마저 무너진다
func after(delta: float) -> void:
	if not mound.is_empty() and mound.fall >= 0.0:
		_sink(delta)


## 일터로 걸어가는 동안은 병기처럼 나아가고, 닿으면 흙을 다진다: 앞뒤로 오가며 밀어 올린다
func _work(e: Dictionary, site: Vector2, delta: float, sec: float) -> bool:
	var c = e.crew
	if c == null:
		return false
	if e.z > site.y:
		var at := Vector2(site.x, e.z)
		var go: bool = sg.clock > (4.0 if not sg.mine else 9.0) and sg._behind(e.z) and not sg._barred(at)
		var v: float = c.pace(3.0 if sg.mine else 5.0 * (sg.RUN if sg._clear else 1.0)) if go else 0.0          # 우리 일꾼은 삽만 들어 병기보다 빠르다
		e.z = maxf(site.y, float(e.z) - v * delta)
		c.tick(delta, Vector2(site.x, e.z), PI, v)
		return false
	_toil(c, site, delta)
	if c.hands < c.least:
		return false
	e.k = minf(1.0, float(e.k) + delta / sec * lerpf(0.55, 1.0, float(c.hands - c.least) / maxf(1.0, c.seats.size() - c.least)))
	return true


func _toil(c, site: Vector2, delta: float) -> void:
	var s := _t * 1.7
	c.tick(delta, site + Vector2(0.0, 0.45 * sin(s)), PI, -0.77 * cos(s))


func _mound_tick(delta: float) -> void:
	if mound.fall >= 0.0:
		_sink(delta)
		return
	if mound.dead:
		return
	if not mound.done:
		var was: float = mound.k
		if _work(mound, MOUND, delta, RAISE_SEC[1 if sg.mine else 0]):
			if was <= 0.0:
				battle.hud.banner("토산을 쌓기 시작한다", "흙을 져 나르는 일꾼을 지켜라" if not sg.mine else "벽보다 높아지면 화살이 내리꽂힌다", not sg.mine, 2.4)
			if fmod(_t, 0.8) < delta:
				var a := randf() * TAU
				battle.fx.dust(Vector3(MOUND.x + cos(a) * 5.5, Bulwark.HEAP_H * 0.5 * mound.k + 0.4, MOUND.y + sin(a) * 5.5), 1.0, 5, 1.0)
			if fmod(_t, 2.4) < delta:
				Game.sfx("fall", -16.0, 1.3)
		if mound.k >= 1.0:
			mound.done = true
			let_go(mound, by)
			span.wait = 2.6
			battle.hud.banner("토산이 성벽보다 높다", "널다리를 걸면 그대로 성벽으로 건너간다" if not sg.mine else "적이 널다리를 걸려 한다 — 벽의 오른쪽 끝을 막아라", not sg.mine, 2.8)
			Game.sfx("drum", 0.0, 0.8)
			army.add_tide(8.0 if not sg.mine else -8.0)
	Bulwark.heap = Vector4(MOUND.x, MOUND.y, 1.0, mound.k)
	mound.node.visible = mound.k > 0.01
	mound.node.scale = Vector3(1.0, maxf(0.02, mound.k), 1.0)
	_post(delta)
	_span_tick(delta)
	if not sap.is_empty() and mound.k > 0.45:
		_sap_tick(delta)
	elif not sap.is_empty():
		_toil_still(sap.crew, PIT, delta)


## 다 쌓은 토산에서 성벽으로 널다리를 건넨다. 밀려 떨어지면 얼마 뒤 새것을 건다
func _span_tick(delta: float) -> void:
	if not mound.done or mound.dead or sg.opened != "" and not span.on:
		return
	if not span.on:
		span.wait -= delta
		if span.wait > 0.0:
			return
		span.on = true
		span.hp = SPAN_HP
		span.t = 0.0
		span.lone = 0.0
		span.n += 1
		if span.node == null:
			span.node = Works.alone(self, _planks())
		span.node.visible = true
		span.node.position = Vector3(MOUND.x, Bulwark.HEAP_H, Bulwark.SPAN_A)
		span.node.rotation = Vector3(1.35, 0, 0)
		var tw := create_tween()
		tw.tween_property(span.node, "rotation:x", 0.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			if not span.on or mound.dead:
				return
			Bulwark.dock(Bulwark.SPAN, true)
			Game.sfx("fall", -1.0, 0.8)
			Game.add_shake(0.35)
			battle.fx.dust(Vector3(MOUND.x, Bulwark.TOP + 1.0, -84.4), 2.0, 16, 1.4)
			battle.hud.banner("널다리가 걸렸다", "토산을 올라 성벽으로" if not sg.mine else "적이 벽으로 건너온다 — 다리 끝을 세게 쳐서 밀어내라", not sg.mine, 2.6)
			army.add_tide(6.0 if not sg.mine else -6.0))
		return
	if not Bulwark.ladder[Bulwark.SPAN]:
		return
	span.t += delta
	# 지키는 군사가 다리 끝을 차지하고 건너는 이가 없으면 밀어 떨어뜨린다
	if sg.mine or sg.opened != "":
		return
	var head := Vector2(MOUND.x, -86.0)
	var ours: int = crowd.query(Vector2(MOUND.x, -83.0), 7.0, 0).size()
	if ours > 0 or battle.hero.pos2().distance_to(head) < 9.0 or crowd.query(head, 4.5, 1).size() < 5:
		span.lone = 0.0
		return
	span.lone += delta
	if span.t > 12.0 and span.lone > 6.0:
		drop_span()


## 널다리를 쳤다(지키는 영웅의 센 공격). 참이면 맞았다
func hit_span(p: Vector2, rng: float) -> bool:
	if not span.on or not Bulwark.ladder[Bulwark.SPAN] or p.distance_to(Vector2(MOUND.x, -85.4)) > rng + 1.8:
		return false
	span.hp -= 1
	Game.sfx("clang", -2.0, 0.5)
	Game.add_shake(0.35)
	if span.hp > 0:
		battle.hud.pop("널다리가 들린다 — %d번 더" % span.hp, true)
	else:
		sg.stats.tip += 1
		drop_span()
	return true


func drop_span(quiet := false) -> void:
	if not span.on:
		return
	span.on = false
	span.wait = 17.0
	var was: bool = Bulwark.ladder[Bulwark.SPAN]
	if was:
		crowd.killer = "떨어진 널다리"
		for i in crowd.query(Vector2(MOUND.x, -80.0), 5.6, by):
			if Bulwark.on_span(crowd.pos[i]):
				crowd.damage(i, 30.0, Vector2(0, 1), 6.0, 5.0, sg.mine and not quiet)
	Bulwark.dock(Bulwark.SPAN, false)
	sg.cut_climb(Bulwark.SPAN)
	if span.node != null:
		var tw := create_tween()
		tw.tween_property(span.node, "rotation:x", -1.5, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(span.node, "position:y", 2.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(span.node.hide)
	if quiet:
		return
	battle.hud.banner("널다리가 떨어졌다", "" if sg.mine else "새 널을 메고 온다", sg.mine, 2.0)
	Game.sfx("fall", 0.0, 0.7)
	army.add_tide(8.0 if sg.mine else -4.0)


## 통나무 넷에 널을 깔고 낮은 난간을 댄 다리(원점 = 토산 끝, −z로 뻗는다)
func _planks() -> ArrayMesh:
	var w := Works.new()
	var far := Bulwark.SPAN_A + 85.0
	var dy: float = Bulwark.TOP + Bulwark.SPAN_H - Bulwark.HEAP_H
	w.ink(Works.LOG, Works.BARK)
	for x in [-1.45, -0.5, 0.5, 1.45]:
		w.pole(Vector3(x, -0.24, 1.4), Vector3(x, dy - 0.24, -far), 0.16, 0.14)
	for s in [-1.0, 1.0]:
		for q in 5:
			var k: float = 0.06 + q * 0.22
			w.pole(Vector3(s * 1.72, dy * k - 0.2, -far * k), Vector3(s * 1.72, dy * k + 0.72, -far * k), 0.06, 0.05, 6)
		w.pole(Vector3(s * 1.72, 0.62, 0.0), Vector3(s * 1.72, dy + 0.62, -far * 0.96), 0.05, 0.05, 6)
	w.ink(Works.HEMP_D, Works.BARK)
	var n := 27
	for i in n:
		var k := (i + 0.5) / n
		w.box(Vector3(0.04 * sin(i * 2.3), dy * k - 0.05, -far * k), Vector3(3.4 + 0.12 * sin(i * 1.7), 0.09, far / n * 0.90))
	# 벽 안쪽으로 내려서는 디딤널
	for i in 3:
		w.box(Vector3(0, dy - 0.10 - 0.38 * (i + 0.5), -far - 0.3 - 0.55 * i), Vector3(3.0, 0.12, 0.5))
	return w.mesh()


func _toil_still(c, site: Vector2, delta: float) -> void:
	if c != null:
		c.tick(delta, site, PI, 0.0)


## 다 쌓인 토산에 쇠뇌대가 오른다. 올라 있는 동안 성가퀴는 가려 주지 못하고, 벽을 지키는 군사가 쓰러지고 겁먹는다
func _post(delta: float) -> void:
	manned = false
	if sg.opened != "":
		for u in army.units:
			u.spur = 1.0
		_shade(false)
		return
	if mound.k < 0.82:          # 벽 높이에 이르기 전. 쌓는 동안에도 흙더미 뒤에서 쏘아 성가퀴가 조금씩 덜 가려 준다
		army.cover = lerpf(_base[0], 1.0, 0.4 * clampf((float(mound.k) - 0.4) / 0.6, 0.0, 1.0))
		if mound.k > 0.25 or not sg.mine and mound.z < -14.0:          # 쇠뇌대는 일꾼과 함께 떠나 흙더미와 함께 올라간다
			_call_bows(MOUND)
		return
	for u in army.alive_units(by):
		if u.kind != Army.BOW:
			continue
		if u.pos.distance_to(MOUND) < 7.0:
			manned = true
			u.spur = 1.0
			if span.on and u.order == Army.MOVE and u.goal.distance_to(MOUND) < 1.0:
				army.order(u, Army.MOVE, TOP_SPOT, null, "mind")          # 다리 어귀를 비운다
	if not manned:
		_call_bows(MOUND if not span.on else TOP_SPOT)
	_shade(manned)
	if not manned:
		return
	_rain -= delta
	if _rain > 0.0:
		return
	_rain = 5.0
	var prey: Array = army.alive_units(1 - by).filter(func(u): return Bulwark.zone(u.pos) == 1)
	if prey.is_empty():
		return
	prey.sort_custom(func(a, b): return a.pos.distance_squared_to(MOUND) < b.pos.distance_squared_to(MOUND))
	var v = prey[0]
	var from := PackedVector2Array()
	for i in crowd.query(MOUND, 7.0, by):
		if crowd.kind[i] == 1 and from.size() < 18:
			from.append(crowd.pos[i])
	if from.is_empty():
		return
	battle.fx.volley(from, v.pos, 3.2, 0.9, battle.ground_y)
	Game.sfx("bow", -5.0, 1.0)
	crowd.killer = "토산의 쇠뇌"
	var n := 0
	for i in crowd.query(v.pos, 9.0, 1 - by):
		if n < 3 and Bulwark.zone(crowd.pos[i]) == 1:
			crowd.damage(i, 9.0, (v.pos - MOUND).normalized(), 1.5, 0.0, false)
			n += 1
	army.shock(v, 2.5, 20.0, "토산의 쇠뇌")


## 쇠뇌대 하나를 부른다. 사람이 막 시킨 부대는 그 일을 마칠 때까지 건드리지 않는다
func _call_bows(to: Vector2) -> void:
	var bows: Array = army.alive_units(by).filter(func(u): return u.kind == Army.BOW)
	for u in bows:
		u.spur = 1.7 if sg._clear and not sg.mine and u.goal.distance_to(to) < 2.0 and u.pos.distance_to(to) > 7.0 else 1.0
	if bows.any(func(u): return u.order == Army.MOVE and u.goal.distance_to(to) < 2.0):
		return
	bows.sort_custom(func(a, b): return a.pos.distance_squared_to(to) < b.pos.distance_squared_to(to))
	for u in bows:
		if u.engaged < 0.3 and (sg.mine or u.by != "player" or u.idle_t > 4.0):
			army.order(u, Army.MOVE, to, null, "mind")
			return


func _shade(up: bool) -> void:
	army.cover = lerpf(_base[0], 1.0, 0.85) if up else _base[0]
	army.parapet = _base[1] * (0.7 if up else 1.0)


## 지키는 쪽이 벽 안에서 토산 밑으로 굴을 판다
func _sap_tick(delta: float) -> void:
	var c = sap.crew
	if c == null:
		return
	_toil(c, PIT, delta)
	if c.hands < c.least:
		return
	var was: float = sap.k
	sap.k = minf(1.0, was + delta / SAP_SEC * lerpf(0.6, 1.0, float(c.hands - c.least) / 4.0))
	if was < 0.5 and sap.k >= 0.5:
		if sg.mine:
			battle.hud.note("토산 밑으로 굴이 들어갔다 — 기둥에 불을 놓으면 무너진다", true)
		else:
			battle.hud.note("토산의 흙이 갈라진다 — 적이 밑을 파고 있다", true)
	if sap.k >= 1.0 and (mound.done or mound.k > 0.9):
		_collapse()


func _collapse() -> void:
	drop_span(true)
	mound.fall = 0.0
	mound.dead = true
	let_go(mound, by)
	let_go(sap, 1 - by)
	_shade(false)
	manned = false
	sg.stats["sap"] = 1
	battle.hud.banner("토산이 무너진다", "밑을 판 굴에 불을 놓았다" if sg.mine else "적이 밑을 파고 불을 놓았다", sg.mine, 3.0)
	Game.sfx("quake", 2.0, 0.7)
	Game.sfx("fall", 0.0, 0.5)
	Game.add_shake(0.9)
	Game.slowmo(0.4, 0.6)
	battle.fx.fire(Vector3(MOUND.x, 0.6, MOUND.y - 7.5), 1.8, 9.0, 1.2)
	for q in 5:
		battle.fx.dust(Vector3(MOUND.x + cos(q * 1.26) * 6.0, 2.0, MOUND.y + sin(q * 1.26) * 6.0), 4.5, 26, 2.8)
	crowd.killer = "무너진 토산"
	var n := 0
	for i in crowd.query(MOUND, Bulwark.HEAP_R, by):
		if n < 16 and randf() < 0.6:
			crowd.damage(i, 60.0, (crowd.pos[i] - MOUND).normalized(), 5.0, 3.0, false)
			n += 1
	army.add_tide(14.0 if sg.mine else -12.0)
	for u in army.alive_units(by):
		army.shock(u, 7.0, 10.0, "무너진 토산")
	sg.lost("mound")


func _sink(delta: float) -> void:
	mound.fall += delta
	var u := clampf(mound.fall / 1.7, 0.0, 1.0)
	var k: float = lerpf(mound.k, 0.18, u * u)
	Bulwark.heap = Vector4(MOUND.x, MOUND.y, 1.0, k)
	mound.node.scale = Vector3(1.0 + 0.12 * u, k, 1.0 + 0.12 * u)
	if u >= 1.0:
		mound.k = 0.18
		mound.fall = -1.0


# ---------- 땅굴 ----------
func _tunnel_tick(delta: float) -> void:
	if tunnel.dead:
		return
	if sg.opened != "":
		_free()
		tunnel.dead = true
		return
	if tunnel.done:
		_pass(delta)
		return
	var was: float = tunnel.k
	if not _work(tunnel, SHAFT, delta, DIG_SEC):
		return
	tunnel.node.visible = true
	if was <= 0.0:
		if not sg.mine:
			battle.hud.banner("땅굴을 파기 시작한다", "성안 마당까지 — 파는 일꾼을 지켜라", true, 2.4)
		elif "jar" in sg.def:
			battle.hud.banner("항아리가 낮게 운다", "적이 땅굴을 판다 — 가까워지면 연기를 불어 넣는다", true, 2.8)
	if fmod(_t, 1.3) < delta:
		battle.fx.dust(battle.gpos(SHAFT + Vector2(randf_range(-2.0, 2.0), -1.8), 0.6), 0.9, 5, 1.0)
	if "jar" in sg.def and tunnel.k >= 0.78:
		_smoke()
		return
	if was < 0.8 and tunnel.k >= 0.8 and sg.mine:
		battle.hud.banner("마당이 울린다", "왼쪽 계단 아래 — 땅굴이 뚫리려 한다", false, 3.0)
		Game.sfx("quake", -4.0, 1.1)
	if tunnel.k >= 1.0:
		_break_out()


func _break_out() -> void:
	tunnel.done = true
	let_go(tunnel, by)
	Works.alone(self, _shaft(), Transform3D(Basis().scaled(Vector3(1.0, 0.45, 1.0)), Vector3(EXIT.x, 0.0, EXIT.y)))
	battle.fx.dust(Vector3(EXIT.x, 0.6, EXIT.y), 3.0, 30, 2.2)
	Game.sfx("fall", 0.0, 0.6)
	Game.add_shake(0.4)
	battle.hud.banner("땅굴이 뚫렸다", "병사들이 성안 마당으로 솟아난다 — 문으로" if not sg.mine else "마당의 적을 베어라 — 빗장을 들면 문이 열린다", not sg.mine, 3.0)
	# 굴에 드는 사람: 굴 가까이의 보병부터
	var pool := []
	for i in crowd.count:
		if crowd.team[i] == by and crowd.alive(i) and crowd.kind[i] == 0 and crowd.job[i] == Crowd.J_NONE and crowd.state[i] != Crowd.S_ROUT and Bulwark.zone(crowd.pos[i]) == 0:
			pool.append(i)
	pool.sort_custom(func(a, b): return crowd.pos[a].distance_squared_to(SHAFT) < crowd.pos[b].distance_squared_to(SHAFT))
	for i in pool.slice(0, MINERS):
		tunnel.men.append({"i": i, "leg": 0, "t": 0.0})


## 굴로 들어가(0) 마당에서 나와(1) 빗장으로 간다(2)
func _pass(delta: float) -> void:
	tunnel.t += delta
	var n := 0
	var left := 0
	for m in tunnel.men:
		var i: int = m.i
		if not crowd.alive(i) or crowd.state[i] == Crowd.S_ROUT:
			continue
		left += 1
		m.t += delta
		crowd.job[i] = Crowd.J_FILE
		crowd.job_v[i] = 3.6
		crowd.job_yaw[i] = PI
		match int(m.leg):
			0:
				crowd.job_at[i] = SHAFT
				if crowd.pos[i].distance_to(SHAFT) < 1.9 or m.t > 7.0:
					if tunnel.t > 0.0:
						tunnel.t = -0.28          # 한 사람씩 솟아난다
						crowd.pos[i] = EXIT + Vector2(randf_range(-0.9, 0.9), randf_range(-0.7, 0.7))
						m.leg = 1
						m.t = 0.0
			1:
				crowd.job_at[i] = Vector2(-13.0, -106.5)
				if crowd.pos[i].distance_to(crowd.job_at[i]) < 2.0 or Bulwark.zone(crowd.pos[i]) == 2 and crowd.pos[i].x > -15.0:
					m.leg = 2
			2:
				var q: int = tunnel.men.find(m)
				crowd.job_at[i] = BAR + Vector2((q % 5 - 2) * 0.9, -0.6 - 0.9 * int(q / 5))
				if crowd.pos[i].distance_to(BAR) < 4.2:
					n += 1
	var hold: bool = not crowd.query(BAR, 3.2, 1 - by).is_empty() or sg.mine and battle.hero.pos2().distance_to(BAR) < 3.6
	_bar_t = _bar_t + delta if n >= 4 and not hold else maxf(0.0, _bar_t - delta)
	if _bar_t > (2.0 if not "earth" in sg.def else 6.0):
		sg.open("dig")
	elif left == 0 or tunnel.men.size() > 0 and _t > 0.0 and sg.clock > 400.0:
		tunnel.dead = true
		battle.hud.banner("땅굴로 든 사람을 모두 잃었다" if not sg.mine else "땅굴로 든 적을 모두 베었다", "", sg.mine, 2.4)
		army.add_tide(10.0 if sg.mine else -8.0)
		sg.lost("tunnel")


func _free() -> void:
	let_go(tunnel, by)
	for m in tunnel.men:
		if crowd.alive(m.i) and crowd.job[m.i] == Crowd.J_FILE:
			crowd.job[m.i] = Crowd.J_NONE


## 묻은 항아리로 자리를 알아내 맞굴을 뚫고 풀무로 연기를 불어 넣는다
func _smoke() -> void:
	tunnel.dead = true
	sg.stats["jar"] = 1
	var at: Vector3 = battle.gpos(SHAFT, 0.8)
	for q in 4:
		battle.fx.dust(at + Vector3(0, q * 0.9, 0), 2.2, 24, 3.6, Color(0.25, 0.24, 0.23))
	battle.hud.banner("땅굴을 막았다" if sg.mine else "땅굴이 들켰다", "항아리로 소리를 듣고 연기를 불어 넣었다", sg.mine, 3.0)
	Game.sfx("gale", -4.0, 1.2)
	crowd.killer = "땅굴의 연기"
	for i in tunnel.crew.men:
		if i >= 0 and crowd.alive(i) and randf() < 0.75:
			crowd.damage(i, 60.0, Vector2(0, 1), 1.0, 0.0, false)
	let_go(tunnel, by)
	army.add_tide(12.0 if sg.mine else -10.0)
	for u in army.alive_units(by):
		army.shock(u, 5.0, 8.0, "막힌 땅굴")
	sg.lost("tunnel")


## 일꾼이 손을 놓고 가까운 보병 부대에 든다
func let_go(e: Dictionary, team: int) -> void:
	if e.is_empty() or e.crew == null:
		return
	e.crew.release()
	var best = null
	for u in army.alive_units(team):
		if u.kind == Army.INF and not u in sg.guards and (best == null or u.men < best.men):
			best = u
	if best != null:
		e.crew.enlist(best)
	e.crew = null


## 문이 열렸다 · 전세가 끝났다: 일을 놓고 싸운다
func finish(broke := false) -> void:
	for e in [[mound, by], [tunnel, by], [sap, 1 - by]]:
		if not e[0].is_empty():
			if e[0] == tunnel:
				_free()
			let_go(e[0], e[1])
	_shade(false)
	if not mound.is_empty() and not mound.done:
		mound.dead = true
	if _earth != null and _earth.visible:
		var n := _earth
		battle.fx.dust(Vector3(0, 1.2, -91.5), 3.4, 24 if broke else 14, 2.0)
		var tw := create_tween()
		tw.tween_property(n, "scale:y", 0.04, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void: n.visible = false)


## 아직 쓸 데가 있는가(지키는 싸움: 적의 병기가 다 부서졌나)
func live() -> bool:
	# 다 쌓은 토산은 아래에서 굴을 파는 동안에도 아직 겨루는 중이다
	return not mound.is_empty() and not mound.dead and (not mound.done or not sap.is_empty()) or not tunnel.is_empty() and not tunnel.dead


## 나간 기병이 토산과 땅굴의 일꾼을 흩는다
func raid(u) -> void:
	for e in [[mound, MOUND], [tunnel, SHAFT]]:
		if e[0].is_empty() or e[0].crew == null:
			continue
		if u.pos.distance_to(Vector2(e[1].x, e[0].z)) < 10.0:
			crowd.killer = "기병"
			for i in e[0].crew.men:
				if i >= 0 and crowd.alive(i):
					crowd.damage(i, 30.0, Vector2(0, 1), 3.0, 1.0, false)
			e[0].k = maxf(0.0, float(e[0].k) - 0.35)
			battle.hud.pop("일꾼을 흩었다", true)


## 화면의 형편 [[이름, 0~1, 말]…]
func rows() -> Array:
	var out := []
	if not mound.is_empty():
		out.append(["토산", mound.k, ("무너졌다" if mound.fall >= 0.0 or mound.done or sg.stats.get("sap", 0) == 1 else "멈췄다") if mound.dead else ("다 쌓았다" if mound.done else ("쌓는다" if mound.crew.hands >= mound.crew.least else "일꾼이 없다"))])
	if not tunnel.is_empty() and (not sg.mine or tunnel.dead or tunnel.done or "jar" in sg.def or tunnel.k > 0.8):
		out.append(["땅굴", tunnel.k, "뚫렸다" if tunnel.done else ("막혔다" if tunnel.dead else ("판다" if tunnel.crew.hands >= tunnel.crew.least else "일꾼이 없다"))])
	return out
