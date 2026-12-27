extends RefCounted
## 마을의 물건: 이엉을 얹은 흙집 · 바자울 · 우물 · 볏가리 · 장독 · 닭장 · 절구 · 부서진 달구지.
## camp.gd와 같은 목수(render/works.gd)로 짓는다. 앞은 +z, 바닥은 y = 0.
## 지붕(thatch)은 집(hut)과 따로다: 팽성의 큰 바람이 뜯어 간다("折木發屋").

const Works = preload("res://src/render/works.gd")

const EAVE := 2.1          # 처마 도리의 높이

static var _made := {}


static func piece(id: String) -> ArrayMesh:
	if not _made.has(id):
		var w := Works.new()
		match id:
			"hut0", "hut1":
				_hut(w, int(id[3]))
			"thatch0", "thatch1":
				_thatch(w, int(id[6]))
			"tuft":
				_tuft(w)
			"well":
				_well(w)
			"hay":
				_hay(w)
			"wattle":
				_wattle(w)
			"jars":
				_jars(w)
			"coop":
				_coop(w)
			"mortar":
				_mortar(w)
			"wreck":
				_wreck(w)
			"fallen":
				_fallen(w)
		_made[id] = w.mesh()
	return _made[id]


## 흙집: 나무 뼈대에 외를 엮고 흙을 발랐다. x로 4.6m, z로 3.4m
static func _hut(w: Works, kind: int) -> void:
	var mud := Works.MUD.lightened(0.10) if kind == 0 else Works.MUD.darkened(0.02)
	var hx := 2.25
	var hz := 1.65
	w.ink(Works.ROCK, Works.STONE)
	w.box(Vector3(0, -0.05, 0), Vector3(4.95, 0.23, 3.75), Basis(), 0.97)
	# 벽: 앞은 문과 창 사이로 나눈다
	w.ink(mud, Works.PLASTER)
	var t := 0.16
	for q in [[Vector3(0, 0.18, -hz), Vector3(4.5, EAVE - 0.18, t)], [Vector3(-hx, 0.18, 0), Vector3(t, EAVE - 0.18, 3.3)], [Vector3(hx, 0.18, 0), Vector3(t, EAVE - 0.18, 3.3)],
			[Vector3(-1.62, 0.18, hz), Vector3(1.28, EAVE - 0.18, t)], [Vector3(-0.52, 1.80, hz), Vector3(0.94, 0.30, t)], [Vector3(0.50, 0.18, hz), Vector3(1.10, EAVE - 0.18, t)],
			[Vector3(1.40, 0.18, hz), Vector3(0.72, 0.84, t)], [Vector3(1.40, 1.62, hz), Vector3(0.72, 0.48, t)], [Vector3(2.0, 0.18, hz), Vector3(0.5, EAVE - 0.18, t)]]:
		w.box(q[0], q[1])
	# 흙이 떨어져 외가 드러난 자리
	w.ink(Works.REEDY.darkened(0.16), Works.WICKER)
	w.box(Vector3(hx + 0.02, 0.32, -0.7 if kind == 0 else 0.6), Vector3(0.15, 0.62, 0.72))
	w.box(Vector3(-1.7, 0.28, hz + 0.015), Vector3(0.62, 0.42, 0.15))
	# 문 안과 창
	w.ink(Works.BLACK, Works.GLOW)
	w.panel(Vector3(-0.99, 0.18, hz - 0.05), Vector3(-0.05, 0.18, hz - 0.05), 1.62)
	w.ink(Works.SAWN.darkened(0.30), Works.LATTICE)
	w.panel(Vector3(1.04, 1.02, hz + 0.03), Vector3(1.76, 1.02, hz + 0.03), 0.60)
	# 뼈대
	w.ink(Works.LOG, Works.BARK)
	for x in [-hx, -1.02, -0.02, hx]:
		w.pole(Vector3(x, 0.1, hz + 0.05), Vector3(x, EAVE + 0.02, hz + 0.05), 0.085, 0.075, 6)
	for x in [-hx, 0.2, hx]:
		w.pole(Vector3(x, 0.1, -hz - 0.05), Vector3(x, EAVE + 0.02, -hz - 0.05), 0.085, 0.075, 6)
	w.ink(Works.LOG_D, Works.WOOD)
	for z in [-hz, hz]:
		w.beam(Vector3(-2.7, EAVE + 0.05, z), Vector3(2.7, EAVE + 0.05, z), 0.13, 0.13)
	w.beam(Vector3(-1.02, 1.80, hz + 0.08), Vector3(-0.02, 1.80, hz + 0.08), 0.10, 0.11)
	w.beam(Vector3(0.98, 1.0, hz + 0.09), Vector3(1.82, 1.0, hz + 0.09), 0.10, 0.07)
	# 들보와 대공 · 마룻대 · 서까래(지붕이 날아가면 드러난다)
	for x in [-2.0, 0.0, 2.0]:
		w.beam(Vector3(x, EAVE + 0.16, -1.8), Vector3(x, EAVE + 0.16, 1.8), 0.13, 0.14)
		w.pole(Vector3(x, EAVE + 0.2, 0), Vector3(x, EAVE + 1.46, 0), 0.06, 0.05, 5)
	w.beam(Vector3(-2.6, EAVE + 1.50, 0), Vector3(2.6, EAVE + 1.50, 0), 0.10, 0.11)
	w.ink(Works.LOG, Works.BARK)
	for i in 6:
		var x := -2.35 + i * 0.94
		for s in [-1.0, 1.0]:
			w.pole(Vector3(x, EAVE + 1.50, 0), Vector3(x + 0.03 * sin(i * 3.0), EAVE + 0.04, s * 2.05), 0.038, 0.032, 5)
	# 널문 한 짝은 열려 있다
	w.ink(Works.SAWN.darkened(0.22), Works.BOARDS)
	w.box(Vector3(-1.02 - 0.30, 0.2, hz + 0.45), Vector3(0.05, 1.56, 0.84), Basis(Vector3.UP, -0.55 - 0.5 * kind))
	# 말아 올린 거적 · 툇마루 · 벽에 건 것
	w.ink(Works.REEDY.lightened(0.04), Works.STRAW)
	w.pole(Vector3(-1.0, 1.94, hz + 0.22), Vector3(0.0, 1.94, hz + 0.22), 0.10, 0.10, 7)
	w.ink(Works.SAWN.darkened(0.10), Works.BOARDS)
	w.box(Vector3(1.15, 0.36, hz + 0.46), Vector3(1.75, 0.07, 0.62))
	w.ink(Works.LOG_D, Works.WOOD)
	for x in [0.42, 1.88]:
		w.box(Vector3(x, 0.0, hz + 0.62), Vector3(0.10, 0.37, 0.10))
	if kind == 0:
		w.ink(Works.REEDY, Works.WICKER)
		w.lathe(Vector3(hx + 0.12, 1.42, 0.35), [Vector2(0.0, 0.0), Vector2(0.33, 0.03), Vector2(0.36, 0.10), Vector2(0.30, 0.08)], 10, Basis(Vector3.BACK, -PI * 0.5))
	else:
		# 처마 밑에 엮어 매단 곡식 이삭
		w.ink(Works.REEDY.lightened(0.10), Works.STRAW)
		for i in 5:
			w.pole(Vector3(0.30 + i * 0.17, 1.98, hz + 0.20), Vector3(0.30 + i * 0.17, 1.50 - 0.05 * (i % 2), hz + 0.18), 0.03, 0.085, 5)
	w.jar(Vector3(2.62, 0, hz + 0.05), 0.72)
	w.jar(Vector3(2.55, 0, hz - 0.72), 0.55, Works.CLAY.darkened(0.12))


## 이엉: 원점은 처마 도리의 높이
static func _thatch(w: Works, kind: int) -> void:
	var straw := Color(0.70, 0.575, 0.335) if kind == 0 else Color(0.60, 0.505, 0.33)
	w.gable(Vector3.ZERO, 4.62, 3.46, 1.80, {"pat": Works.THATCH, "color": straw, "over": 0.72, "side": 0.46, "eave": 0.24, "bow": 1.10, "rough": 0.10,
		"wall": Works.MUD.lightened(0.05), "wall_pat": Works.PLASTER, "barge": Works.LOG_D})
	# 새끼로 얽어 누른 이엉
	w.ink(Works.CORD.darkened(0.12), Works.ROPE)
	for s in [-1.0, 1.0]:
		for t in [0.34, 0.68, 0.96]:
			var z: float = s * 2.45 * t
			var y := 1.80 * Works._slope(t, 1.10) + 0.05
			w.rope([Vector3(-2.76, y + 0.08, z), Vector3(-1.2, y - 0.02, z), Vector3(1.2, y, z), Vector3(2.76, y + 0.08, z)], 0.024, 3)
		for i in 5:
			var x := -2.2 + i * 1.1
			var line := []
			for j in 5:
				var t := j / 4.0
				line.append(Vector3(x + 0.06 * sin(i * 2.0 + j), 1.80 * Works._slope(t, 1.10) + 0.07, s * 2.47 * t))
			line.append(Vector3(x, -0.26, s * 2.50))
			w.rope(line, 0.022, 3)


## 바람에 뜯겨 날아가는 이엉 한 움큼
static func _tuft(w: Works) -> void:
	w.ink(Color(0.68, 0.56, 0.33), Works.THATCH)
	w.box(Vector3(0, -0.10, 0), Vector3(1.25, 0.16, 0.72), Basis(Vector3.RIGHT, 0.12), 0.86)
	w.ink(Works.REEDY.lightened(0.06), Works.STRAW)
	for i in 9:
		var x := -0.62 + i * 0.155
		w.pole(Vector3(x, 0.02, 0.30), Vector3(x + 0.12 * sin(i * 2.7), 0.05 * sin(i * 4.1), 0.72 + 0.18 * sin(i * 1.7)), 0.05, 0.012, 4)
		w.pole(Vector3(x, 0.0, -0.30), Vector3(x + 0.1 * sin(i * 1.9), 0.04 * sin(i * 3.1), -0.64 - 0.14 * sin(i * 2.3)), 0.05, 0.012, 4)


## 우물: 둥근 돌 두름과 두레박틀
static func _well(w: Works) -> void:
	w.ink(Works.ROCK, Works.STONE)
	w.lathe(Vector3.ZERO, [Vector2(0.95, 0.0), Vector2(0.92, 0.62), Vector2(0.86, 0.70), Vector2(0.66, 0.70), Vector2(0.62, 0.20)], 14)
	w.ink(Works.BLACK, Works.DARK)
	w.disc(Vector3(0, 0.22, 0), 0.64)
	w.ink(Works.LOG, Works.BARK)
	for s in [-1.0, 1.0]:
		w.pole(Vector3(s * 1.0, 0, 0), Vector3(s * 0.92, 2.15, 0), 0.085, 0.07, 6)
	w.pole(Vector3(-1.16, 1.98, 0), Vector3(1.16, 2.02, 0), 0.07, 0.065, 6)
	w.ink(Works.CORD, Works.ROPE)
	w.pole(Vector3(-0.2, 1.99, 0), Vector3(0.2, 2.0, 0), 0.115, 0.115, 7)
	w.rope([Vector3(0.1, 1.9, 0.05), Vector3(0.12, 1.1, 0.1)], 0.02, 3)
	w.ink(Works.SAWN.darkened(0.15), Works.BOARDS)
	w.lathe(Vector3(0.12, 0.78, 0.1), [Vector2(0.14, 0.0), Vector2(0.19, 0.30), Vector2(0.16, 0.30), Vector2(0.13, 0.1)], 8)
	w.lathe(Vector3(1.35, 0, 0.7), [Vector2(0.22, 0.0), Vector2(0.27, 0.34), Vector2(0.24, 0.34), Vector2(0.2, 0.1)], 9)


## 볏가리
static func _hay(w: Works) -> void:
	w.ink(Color(0.72, 0.59, 0.34), Works.THATCH)
	w.lathe(Vector3.ZERO, [Vector2(1.05, 0.0), Vector2(1.22, 0.55), Vector2(1.18, 1.15), Vector2(0.80, 1.75), Vector2(0.30, 2.25), Vector2(0.0, 2.40)], 12)
	w.ink(Works.REEDY.lightened(0.08), Works.STRAW)
	w.pole(Vector3(0, 2.2, 0), Vector3(0.05, 2.85, 0.02), 0.13, 0.03, 6)
	w.ink(Works.CORD, Works.ROPE)
	var ring := []
	for i in 13:
		var a := TAU * i / 12.0
		ring.append(Vector3(cos(a) * 0.84, 1.74, sin(a) * 0.84))
	w.rope(ring, 0.03, 3)


## 바자울 한 토막(x로 2.4m)
static func _wattle(w: Works) -> void:
	w.ink(Works.REEDY.darkened(0.10), Works.WICKER)
	w.panel(Vector3(-1.2, 0.02, 0.012), Vector3(1.2, 0.02, 0.012), 1.02)
	w.panel(Vector3(1.2, 0.02, -0.012), Vector3(-1.2, 0.02, -0.012), 1.02)
	w.ink(Works.LOG, Works.BARK)
	for i in 5:
		var x := -1.12 + i * 0.56
		w.pole(Vector3(x, -0.1, 0), Vector3(x + 0.03 * sin(i * 3.0), 1.22 + 0.09 * sin(i * 2.1), 0.02), 0.035, 0.022, 5, 0.06)
	w.ink(Works.LOG.lightened(0.06), Works.BARK)
	w.pole(Vector3(-1.22, 0.92, 0.03), Vector3(1.22, 0.95, 0.03), 0.028, 0.026, 4)


## 장독 다섯과 덮개
static func _jars(w: Works) -> void:
	for q in [[0.0, 0.0, 1.15, 0.0], [0.86, 0.15, 0.95, 0.06], [-0.80, 0.22, 0.9, -0.06], [0.42, 0.85, 0.66, -0.10], [-0.36, 0.88, 0.6, 0.08]]:
		var c: Color = Works.CLAY.lightened(q[3]) if q[3] >= 0.0 else Works.CLAY.darkened(-q[3])
		w.jar(Vector3(q[0], 0, q[1]), q[2], c)
		w.ink(Works.REEDY, Works.WICKER)
		w.lathe(Vector3(q[0], 0.80 * q[2], q[1]), [Vector2(0.30 * q[2], 0.0), Vector2(0.20 * q[2], 0.08), Vector2(0.0, 0.13)], 8)


## 닭장
static func _coop(w: Works) -> void:
	w.ink(Works.LOG, Works.BARK)
	for x in [-0.6, 0.6]:
		for z in [-0.4, 0.4]:
			w.pole(Vector3(x, 0, z), Vector3(x, 1.05, z), 0.045, 0.04, 5)
	w.ink(Works.REEDY.darkened(0.05), Works.WICKER)
	for q in [[Vector3(-0.6, 0.38, 0.4), Vector3(0.6, 0.38, 0.4)], [Vector3(0.6, 0.38, 0.4), Vector3(0.6, 0.38, -0.4)], [Vector3(0.6, 0.38, -0.4), Vector3(-0.6, 0.38, -0.4)], [Vector3(-0.6, 0.38, -0.4), Vector3(-0.6, 0.38, 0.4)]]:
		w.panel(q[0], q[1], 0.62)
	w.gable(Vector3(0, 1.0, 0), 1.3, 0.9, 0.42, {"pat": Works.THATCH, "color": Color(0.64, 0.53, 0.32), "over": 0.2, "side": 0.15, "eave": 0.09, "ny": 2, "wall": Works.MUD, "ribs": false})


## 절구와 공이, 키
static func _mortar(w: Works) -> void:
	w.ink(Works.LOG_D, Works.BARK)
	w.lathe(Vector3.ZERO, [Vector2(0.24, 0.0), Vector2(0.20, 0.22), Vector2(0.29, 0.62), Vector2(0.24, 0.62), Vector2(0.10, 0.36)], 10)
	w.ink(Works.SAWN, Works.WOOD)
	w.pole(Vector3(0.02, 0.42, 0.0), Vector3(0.42, 1.55, 0.12), 0.065, 0.05, 6)
	w.ink(Works.REEDY, Works.WICKER)
	w.lathe(Vector3(-0.75, 0.0, 0.2), [Vector2(0.02, 0.02), Vector2(0.40, 0.06), Vector2(0.44, 0.13), Vector2(0.38, 0.11)], 10)
	w.ink(Works.HEMP.lightened(0.12), Works.SACK)
	w.lathe(Vector3(-0.75, 0.06, 0.2), [Vector2(0.34, 0.0), Vector2(0.16, 0.11), Vector2(0.0, 0.14)], 8)


## 부서진 달구지: 한쪽 바퀴가 빠져 기울었다. 기운 쪽은 +x
static func _wreck(w: Works) -> void:
	var Camp = load("res://src/battle/camp.gd")
	Camp._wheel(w, Vector3(-0.92, 0.72, 0.1), 0.72, Basis(Vector3.BACK, 0.10))
	Camp._wheel(w, Vector3(2.05, 0.07, -0.75), 0.72, Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.RIGHT, 0.4))
	w.xf = Transform3D(Basis(Vector3.BACK, -0.36), Vector3(0, 0.50, 0))
	w.ink(Works.LOG_D, Works.WOOD)
	w.pole(Vector3(-1.0, 0.0, 0.1), Vector3(1.0, 0.0, 0.1), 0.055, 0.055, 6)
	w.ink(Works.SAWN.darkened(0.22), Works.BOARDS)
	for i in 5:
		if i != 3:                    # 널 하나는 빠졌다
			w.box(Vector3(-0.60 + i * 0.30, 0.06, -0.1 + 0.06 * sin(i * 2.0)), Vector3(0.28, 0.06, 2.35))
	w.ink(Works.LOG, Works.WOOD)
	for sx in [-1.0, 1.0]:
		w.beam(Vector3(sx * 0.68, 0.02, -1.35), Vector3(sx * 0.56, 0.0, 2.95 if sx < 0.0 else 1.75), 0.085, 0.10)
		for z in [-1.15, -0.4, 0.35, 1.0]:
			if sx > 0.0 and z > 0.0:
				continue
			w.beam(Vector3(sx * 0.70, 0.12, z), Vector3(sx * 0.77, 0.62, z), 0.05, 0.05)
	w.beam(Vector3(-0.76, 0.60, -1.24), Vector3(-0.76, 0.60, 1.08), 0.055, 0.06)
	w.beam(Vector3(0.76, 0.60, -1.24), Vector3(0.74, 0.40, 0.15), 0.055, 0.06)
	w.home()
	w.ink(Works.HEMP_D, Works.SACK)
	w.sack(Vector3(1.55, 0.0, 0.75), 0.7, 1.1)
	w.ink(Works.HEMP, Works.SACK)
	w.sack(Vector3(1.05, 0.0, 1.45), 1.9, 1.0)
	w.ink(Works.HEMP.lightened(0.16), Works.SACK)
	w.lathe(Vector3(1.75, -0.01, 1.35), [Vector2(0.55, 0.0), Vector2(0.25, 0.10), Vector2(0.0, 0.13)], 8)


## 쓰러진 깃발(편 색)
static func _fallen(w: Works) -> void:
	w.ink(Works.LOG_D, Works.WOOD)
	w.pole(Vector3(0, 0.10, 2.3), Vector3(0, 0.06, -2.3), 0.045, 0.03, 5)
	w.ink(Works.TEAM, Works.CLOTH, 1.0)
	var g := []
	for j in 5:
		var row := []
		for i in 5:
			row.append(Vector3(0.04 + 0.34 * i + 0.05 * sin(j * 2.0), 0.05 + 0.07 * absf(sin(i * 1.7 + j * 1.1)), -2.15 + 0.32 * j))
		g.append(row)
	w.sheet(g, "unit")


## 울타리: 점들을 이어 바자울을 두른다. 빈자리는 null
static func fence(to: Node, pts: Array) -> void:
	var list := []
	for i in pts.size() - 1:
		if pts[i] == null or pts[i + 1] == null:
			continue
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var n := maxi(1, roundi(a.distance_to(b) / 2.4))
		var d := (b - a) / n
		for k in n:
			var x := d / 2.4
			list.append(Transform3D(Basis(x, Vector3.UP, Vector3(-d.z, 0, d.x).normalized()), a + d * (k + 0.5)))
	if not list.is_empty():
		Works.many(to, piece("wattle"), list)
