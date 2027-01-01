extends RefCounted
## 성: 다져 올린 흙벽과 여장(성가퀴), 튀어나온 치(雉)와 망대, 나무로 짠 문길, 두 층 문루와 좌우 각루, 성 위의 등롱 · 쇠뇌틀 · 돌무더기.
## camp.gd와 같은 목수(render/works.gd)로 짓는다. 앞(바깥)은 +z, 바닥은 y = 0, 벽의 윗모서리가 z = 0.
## 한나라의 성문은 아치가 아니라 기둥을 늘어세우고 들보를 얹은 네모난 문길이고, 그 위에 다락집을 올렸다(근거 history.md 29절).

const Works = preload("res://src/render/works.gd")
const Mannequin = preload("res://src/render/mannequin.gd")
const Banner = preload("res://src/render/banner.gd")
const Bulwark = preload("res://src/battle/bulwark.gd")

const H := 9.0                    # 성벽 위 길
const DEEP := 7.0                 # 성벽 위 길의 너비
const SEG := 12.0                 # 성벽 한 토막
const GW := 15.5                  # 문 돈대 너비의 반
const GH := 10.4                  # 돈대의 높이
const MOUTH := 4.4                # 문길 너비의 반
const TALL := 6.2                 # 문길의 높이
const PUSH_Y := 1.16              # 병기를 미는 가로대의 높이(folk.gd "shove"의 손)
const RAM_BARS := [-2.62, -0.78, 1.02]          # 충차의 가로대(뒤 · 가운데 · 앞)
const LAD_BARS := [-3.05, -0.95, 1.15]          # 운제의 가로대
const BAST := [-96.0, -52.0, 52.0, 96.0]          # 치가 서는 자리

static var _made := {}


static func piece(id: String) -> ArrayMesh:
	if not _made.has(id):
		var w := Works.new()
		match id:
			"wall0", "wall1", "wall2":
				_wall(w, int(id[4]))
			"bastion":
				_bastion(w)
			"keep":
				_keep(w)
			"gate":
				_gate(w)
			"gate_bare":
				_gate(w, false)          # 문짝 없이: 여닫는 문은 siege.gd가 단다
			"tower":
				_tower(w)
			"wing":
				_wing(w)
			"road":
				_road(w)
			"lantern":
				_lantern(w)
			"ballista":
				_ballista(w)
			"rocks":
				_rocks(w)
			"ladder":
				_ladder(w)
			"ram":
				_ram(w)
			"thrower":
				_thrower(w)
			"arm":
				_arm(w)
			"pulls":
				_pulls(w)
			"stone":
				w.ink(Works.ROCK, Works.STONE)
				w.lathe(Vector3(0, -0.26, 0), [Vector2(0.10, 0.0), Vector2(0.30, 0.12), Vector2(0.27, 0.38), Vector2(0.0, 0.54)], 7)
			"spikes":
				_spikes(w)
			"home0", "home1", "home2":
				_home(w, int(id[4]))
			"hall":
				_hall(w)
		_made[id] = w.mesh()
	return _made[id]


# ---------- 성벽 ----------
## 비탈진 흙벽의 면: 왼쪽 위 a, 오른쪽 위 b(바깥에서 볼 때)에서 바닥으로 out만큼 벌어진다. sa·sb = 왼쪽·오른쪽 모서리가 옆으로 벌어지는 만큼
static func _face(w: Works, a: Vector3, b: Vector3, out: Vector3, nx := 8, ny := 5, bump := 0.09, u0 := 0.0, sa := 0.0, sb := 0.0) -> void:
	var g := []
	var nm := Vector3(out.x, 0, out.z).normalized()
	var d := (b - a).normalized()
	for j in ny + 1:
		var t := float(j) / ny
		var row := []
		for i in nx + 1:
			var s := float(i) / nx
			var q := a.lerp(b, s) + out * t + d * (sb * s - sa * (1.0 - s)) * t
			q.y = a.y * (1.0 - t)
			if i > 0 and i < nx and j > 0:
				q += nm * bump * (sin(i * 2.7 + j * 1.3 + a.x) + 0.6 * sin(i * 5.1 - j * 3.7 + a.z))
			row.append(q)
		g.append(row)
	w.sheet(g, "height", u0)


## 여장: 바깥 면을 따라 선 낮은 담과 성가퀴. a → b는 바깥에서 볼 때 왼쪽에서 오른쪽
static func _parapet(w: Works, a: Vector3, b: Vector3, skip := -1) -> void:
	var L := a.distance_to(b)
	var d := (b - a) / L
	var into := Vector3(d.z, 0, -d.x)                # 안쪽
	var turn := Basis(d, Vector3.UP, -into)
	var mid := (a + b) * 0.5
	w.ink(Works.MUD.lightened(0.03), Works.EARTH)
	w.box(mid + into * 0.28, Vector3(L, 0.72, 0.56), turn, 1.0)
	var n := maxi(1, roundi(L / 2.35))
	for i in n:
		var x := (i + 0.5) * L / n - L * 0.5
		var o := mid + d * x + into * 0.28 + Vector3(0, 0.70, 0)
		if i == skip:
			# 허물어진 성가퀴
			w.ink(Works.MUD.darkened(0.04), Works.EARTH)
			w.box(o - d * 0.28, Vector3(0.82, 0.42, 0.52), turn * Basis(Vector3.BACK, 0.16), 0.82)
			continue
		w.ink(Works.MUD.lightened(0.03), Works.EARTH)
		w.box(o, Vector3(1.52, 0.98, 0.54), turn, 0.965)
		w.ink(Works.ROCK.darkened(0.10), Works.STONE)
		w.box(o + Vector3(0, 0.97, 0), Vector3(1.62, 0.10, 0.66), turn)
		w.ink(Works.BLACK, Works.DARK)
		var h := o - into * 0.275 + Vector3(0, 0.30, 0)
		w.panel(h - d * 0.09, h + d * 0.09, 0.36)


## 성벽 한 토막(x로 12m). kind: 0 온전한 벽 · 1 무너진 자리를 통나무로 메운 벽 · 2 성가퀴가 헐린 벽
static func _wall(w: Works, kind: int) -> void:
	var hx := SEG * 0.5
	w.ink(Works.MUD, Works.EARTH)
	_face(w, Vector3(-hx, H, 0), Vector3(hx, H, 0), Vector3(0, 0, 1.35))
	_face(w, Vector3(hx, H, -DEEP), Vector3(-hx, H, -DEEP), Vector3(0, 0, -1.1), 4, 2, 0.05)
	_parapet(w, Vector3(-hx, H, 0), Vector3(hx, H, 0), 3 if kind == 2 else -1)
	# 성 위의 길과 안쪽의 낮은 담
	w.ink(Works.MUD_D.lightened(0.07), Works.SOIL)
	w.quad(Vector3(-hx, H, -DEEP), Vector3(hx, H, -DEEP), Vector3(hx, H, -0.5), Vector3(-hx, H, -0.5))
	w.ink(Works.MUD, Works.EARTH)
	w.box(Vector3(0, H, -DEEP + 0.2), Vector3(SEG, 0.55, 0.4))
	# 밑동에 쌓인 흙과 풀
	w.ink(Works.MUD_D, Works.SOIL)
	var g := []
	for j in 3:
		var t := j / 2.0
		var row := []
		for i in 9:
			var x := -hx + SEG * i / 8.0
			var k := 1.0 if i == 0 or i == 8 else 0.75 + 0.45 * absf(sin(i * 2.3 + kind * 1.7))
			row.append(Vector3(x, [0.62 * k, 0.24 * k, -0.06][j], 1.28 + 1.35 * t * k))
		g.append(row)
	w.sheet(g, "down")
	w.ink(Works.REEDY.darkened(0.12), Works.STRAW)
	for i in 7:
		var o := Vector3(-hx + 0.9 + i * 1.72 + 0.4 * sin(i * 3.1 + kind), 0.12, 2.0 + 0.4 * sin(i * 1.7 + kind))
		for k in 4:
			w.pole(o, o + Vector3(0.24 * sin(k * 2.1 + i), 0.52 + 0.16 * sin(k * 1.3), 0.18 * cos(k * 2.6 + i)), 0.028, 0.004, 3)
	# 물길 홈통
	w.ink(Works.LOG_D, Works.WOOD)
	for x in [-3.6, 3.4]:
		w.beam(Vector3(x, H - 0.24, -0.4), Vector3(x, H - 0.36, 0.92), 0.26, 0.10)
		for s in [-1.0, 1.0]:
			w.beam(Vector3(x + s * 0.12, H - 0.16, -0.4), Vector3(x + s * 0.12, H - 0.28, 0.92), 0.05, 0.14)
	# 다질 때 널을 받친 가로대가 남은 것
	w.ink(Works.LOG, Works.BARK)
	for q in [[-4.7, 6.1], [-1.5, 6.3], [1.9, 6.05], [5.0, 6.2], [-3.1, 3.2], [3.4, 3.1]]:
		var z: float = 1.35 * (1.0 - q[1] / H)
		w.pole(Vector3(q[0], q[1], z - 0.2), Vector3(q[0] + 0.02, q[1] - 0.03, z + 0.34), 0.075, 0.07, 6)
	match kind:
		1:
			# 무너진 자리: 통나무를 세워 막고 가로대로 조인 뒤 흙자루를 쌓았다
			w.ink(Works.LOG, Works.BARK)
			for i in 11:
				var x := -2.35 + i * 0.44
				var top := 5.4 + 0.5 * sin(i * 1.9) - 0.09 * absf(i - 5.0)
				w.pole(Vector3(x, 0.1, 1.95), Vector3(x * 0.98, top, 0.86), 0.215, 0.19, 7, 0.38)
			w.ink(Works.LOG_D, Works.WOOD)
			for y in [1.5, 3.7]:
				w.beam(Vector3(-2.8, y, 2.02 - y * 0.2), Vector3(2.45, y + 0.05, 2.02 - y * 0.2), 0.16, 0.22)
			for x in [-2.1, 1.7]:
				w.pole(Vector3(x, -0.1, 4.1), Vector3(x, 3.7, 1.42), 0.13, 0.11, 6)
			for i in 9:
				w.ink([Works.HEMP_D, Works.HEMP.darkened(0.1), Works.HEMP_D.darkened(0.12)][i % 3], Works.SACK)
				var lay := 0 if i < 4 else (1 if i < 7 else 2)
				var n: int = i if lay == 0 else (i - 4 if lay == 1 else i - 7)
				w.sack(Vector3(-1.70 + n * 1.12 + lay * 0.54, 0.30 * lay, 2.66 - 0.10 * lay), 0.12 * sin(i * 2.0), 1.2)
		2:
			# 떨어진 흙덩이와 금이 간 자리에 박힌 화살
			w.ink(Works.MUD.darkened(0.02), Works.EARTH)
			for q in [[1.6, 2.7, 0.62], [2.6, 2.3, 0.42], [0.8, 3.2, 0.34], [2.1, 3.5, 0.26], [3.3, 3.0, 0.30]]:
				w.box(Vector3(q[0], -0.06, q[1]), Vector3(q[2] * 1.5, q[2], q[2] * 1.2), Basis(Vector3(0.3, 1.0, 0.1).normalized(), q[0] * 2.0), 0.72)
			for i in 9:
				var x := -5.0 + i * 1.23
				var y := 2.6 + 2.2 * absf(sin(i * 2.9))
				var z := 1.35 * (1.0 - y / H)
				w.ink(Works.LOG, Works.WOOD)
				var tip := Vector3(x, y, z - 0.05)
				var tail := tip + Vector3(0.10 * sin(i * 1.3), 0.34, 0.72)
				w.pole(tip, tail, 0.012, 0.012, 3)
				w.ink(Works.HEMP.lightened(0.1), Works.CLOTH)
				w.quad(tail + Vector3(-0.05, 0.0, 0.0), tail + Vector3(0.05, 0.0, 0.0), tail.lerp(tip, 0.22) + Vector3(0.05, 0, 0), tail.lerp(tip, 0.22) + Vector3(-0.05, 0, 0))


## 치(雉): 벽에서 앞으로 튀어나온 망대의 몸. x로 9.4m
static func _bastion(w: Works) -> void:
	var hx := 4.7
	var z1 := 4.1
	var top := H + 1.0
	w.ink(Works.MUD.darkened(0.02), Works.EARTH)
	_face(w, Vector3(-hx, top, z1), Vector3(hx, top, z1), Vector3(0, 0, 1.3), 7, 5, 0.08, 0.0, 1.1, 1.1)
	_side(w, Vector3(hx, top, z1), Vector3(hx, top, -DEEP), Vector3(1.1, 0, 0), 1.3)
	_side(w, Vector3(-hx, top, -DEEP), Vector3(-hx, top, z1), Vector3(-1.1, 0, 0), 1.3)
	w.ink(Works.MUD_D.lightened(0.07), Works.SOIL)
	w.quad(Vector3(-hx, top, -DEEP), Vector3(hx, top, -DEEP), Vector3(hx, top, z1), Vector3(-hx, top, z1))
	w.ink(Works.MUD, Works.EARTH)
	w.panel(Vector3(hx, H, -DEEP), Vector3(-hx, H, -DEEP), 1.0)
	_parapet(w, Vector3(-hx, top, z1), Vector3(hx, top, z1))
	_parapet(w, Vector3(hx, top, z1 - 0.56), Vector3(hx, top, -1.2))
	_parapet(w, Vector3(-hx, top, -1.2), Vector3(-hx, top, z1 - 0.56))
	# 모서리에 덧댄 돌
	w.ink(Works.ROCK.darkened(0.05), Works.STONE)
	for s in [-1.0, 1.0]:
		for k in 5:
			var y := k * 0.62
			var t := 1.0 - y / top
			w.box(Vector3(s * (hx + 1.1 * t - 0.30), y, z1 + 1.3 * t - 0.26), Vector3(1.15 if k % 2 == 0 else 0.72, 0.62, 0.72 if k % 2 == 0 else 1.15))
	w.ink(Works.MUD_D, Works.SOIL)
	w.lathe(Vector3(0, -0.05, z1 + 0.9), [Vector2(6.6, 0.0), Vector2(5.6, 0.34), Vector2(4.2, 0.62)], 16, Basis().scaled(Vector3(1.0, 1.0, 0.36)))


## 돈대의 옆면: 앞 모서리는 앞면의 비탈(fz), 뒤 모서리는 뒷면의 비탈(bz)과 맞물린다
static func _side(w: Works, a: Vector3, b: Vector3, out: Vector3, fz: float, bz := 0.0) -> void:
	var g := []
	for j in 6:
		var t := j / 5.0
		var row := []
		for i in 6:
			var s := i / 5.0
			var q := a.lerp(b, s) + out * t
			q.y = a.y * (1.0 - t)
			var front := (1.0 - s) if a.z > b.z else s
			q.z += fz * t * front - bz * t * (1.0 - front)
			row.append(q)
		g.append(row)
	w.sheet(g, "height", a.z)


## 치 위의 망대: 네모난 대청, 붉은 기둥, 방패를 건 난간, 기와지붕. 바닥은 치의 위
static func _keep(w: Works) -> void:
	var W := 6.6
	var D := 4.8
	var F := 0.34
	var T := 2.75
	w.ink(Works.ROCK, Works.STONE)
	w.box(Vector3.ZERO, Vector3(W + 0.9, F, D + 0.9))
	_posts(w, W, D, F, T, [-3.3, -1.1, 1.1, 3.3], [-2.4, 0.0, 2.4], 0.135)
	# 뒤와 옆은 회벽, 앞은 난간
	w.ink(Works.LIME, Works.PLASTER)
	w.box(Vector3(0, F, -D * 0.5), Vector3(W, T, 0.12))
	for s in [-1.0, 1.0]:
		w.box(Vector3(s * W * 0.5, F, -D * 0.25), Vector3(0.12, T, D * 0.5))
	w.ink(Works.BLACK, Works.GLOW)
	w.panel(Vector3(-W * 0.5, F, -D * 0.5 + 0.08), Vector3(W * 0.5, F, -D * 0.5 + 0.08), T)
	_rail(w, [Vector3(-W * 0.5 - 0.1, F, 0.0), Vector3(-W * 0.5 - 0.1, F, D * 0.5 + 0.1), Vector3(W * 0.5 + 0.1, F, D * 0.5 + 0.1), Vector3(W * 0.5 + 0.1, F, 0.0)], 0.95)
	w.ink(Works.TEAM.darkened(0.05), Works.SHIELD, 1.0)
	var Camp = load("res://src/battle/camp.gd")
	for x in [-2.4, -1.2, 0.0, 1.2, 2.4]:
		Camp._shield(w, Vector3(x, F + 0.46, D * 0.5 + 0.20), 0.0, 0.0)
	_beams(w, W, D, F + T)
	w.hip(Vector3(0, F + T + 0.42, 0), W, D, 2.0, {"over": 1.15, "lift": 0.42, "nx": 12, "ny": 5, "rib": 0.15, "under": Works.LOG_D})
	w.ink(Works.TEAM, Works.DRAPE, 1.0, 0.03)
	for x in [-2.2, 2.2]:
		_banner(w, Vector3(x, F + T - 0.02, D * 0.5 + 0.18), 0.95, 1.7)


## 기둥 줄: xs × zs 자리에 붉은 옻칠 기둥과 주춧돌. 안쪽 것은 세우지 않는다
static func _posts(w: Works, W: float, D: float, y: float, t: float, xs: Array, zs: Array, r: float) -> void:
	for x in xs:
		for z in zs:
			if absf(x) < W * 0.5 - 0.05 and absf(z) < D * 0.5 - 0.05:
				continue
			w.ink(Works.RED, Works.LACQUER)
			w.pole(Vector3(x, y, z), Vector3(x, y + t, z), r, r * 0.88, 8)
			w.ink(Works.ROCK, Works.STONE)
			w.pole(Vector3(x, y - 0.02, z), Vector3(x, y + 0.13, z), r * 1.75, r * 1.35, 8)


## 도리와 두공(기둥머리의 됫박과 팔), 단청의 띠
static func _beams(w: Works, W: float, D: float, y: float, xs: Array = [], fat := 1.0) -> void:
	for s in [-1.0, 1.0]:
		w.ink(Works.RED.darkened(0.12), Works.LACQUER)
		w.beam(Vector3(-W * 0.5 - 0.35, y - 0.12, s * D * 0.5), Vector3(W * 0.5 + 0.35, y - 0.12, s * D * 0.5), 0.20 * fat, 0.28 * fat)
		w.beam(Vector3(s * W * 0.5, y - 0.12, -D * 0.5 - 0.35), Vector3(s * W * 0.5, y - 0.12, D * 0.5 + 0.35), 0.20 * fat, 0.28 * fat)
		w.ink(Works.TEAM.darkened(0.15), Works.CLOTH, 1.0)
		w.box(Vector3(0, y - 0.38 * fat - 0.06, s * (D * 0.5 + 0.02)), Vector3(W, 0.12 * fat, 0.17))
	if xs.is_empty():
		xs = [-W * 0.5, -W * 0.5 + W / 3.0, W * 0.5 - W / 3.0, W * 0.5]
	for x in xs:
		for s in [-1.0, 1.0]:
			_bracket(w, Vector3(x, y, s * D * 0.5), s, fat)
	for s in [-1.0, 1.0]:
		w.ink(Works.LOG_D, Works.WOOD)
		w.beam(Vector3(-W * 0.5 - 0.5, y + 0.44 * fat, s * (D * 0.5 + 0.30 * fat)), Vector3(W * 0.5 + 0.5, y + 0.44 * fat, s * (D * 0.5 + 0.30 * fat)), 0.15 * fat, 0.15 * fat)


## 두공 하나: 됫박 · 가로 팔 · 앞으로 내민 팔 · 작은 됫박 셋
static func _bracket(w: Works, o: Vector3, s: float, k := 1.0) -> void:
	w.ink(Works.LOG.lightened(0.05), Works.WOOD)
	w.box(o + Vector3(0, -0.02, 0), Vector3(0.30, 0.15, 0.30) * k, Basis(), 1.25)
	w.box(o + Vector3(0, 0.13 * k, 0), Vector3(1.05, 0.13, 0.15) * k)
	w.box(o + Vector3(0, 0.13 * k, s * 0.18 * k), Vector3(0.15, 0.13, 0.62) * k)
	w.ink(Works.LOG_D.lightened(0.04), Works.WOOD)
	for x in [-0.42, 0.42]:
		w.box(o + Vector3(x, 0.26, 0) * k, Vector3(0.20, 0.13, 0.20) * k, Basis(), 1.2)
	w.box(o + Vector3(0, 0.26 * k, s * 0.38 * k), Vector3(0.20, 0.13, 0.20) * k, Basis(), 1.2)


## 난간: 점들을 잇는 기둥 · 띠 · 살
static func _rail(w: Works, pts: Array, h: float) -> void:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var L := a.distance_to(b)
		var d := (b - a) / L
		var up := Vector3(0, 1, 0)
		w.ink(Works.RED.darkened(0.08), Works.LACQUER)
		var n := maxi(1, roundi(L / 1.5))
		for k in n + 1:
			var q := a + d * (L * k / n)
			w.box(q, Vector3(0.11, h + 0.14, 0.11))
		for y in [h, h * 0.62, 0.10]:
			w.beam(a + up * y, b + up * y, 0.085, 0.085 if y > 0.2 else 0.12)
		w.ink(Works.RED.darkened(0.16), Works.LATTICE)
		w.panel(a + up * 0.12, b + up * 0.12, h * 0.5 - 0.02)


## 처마 밑에 드리운 편 색의 천
static func _banner(w: Works, o: Vector3, wide: float, tall: float) -> void:
	var g := []
	for t in [0.0, 0.3, 0.65, 1.0]:
		var row := []
		for i in 5:
			var s := i / 4.0 - 0.5
			row.append(o + Vector3(s * wide, -tall * t - (0.16 * (1.0 - absf(s) * 2.0) if t == 1.0 else 0.0), 0.04 * sin(i * 1.9 + t * 4.0)))
		g.append(row)
	w.ink(Works.TEAM, Works.BANNER, 1.0, 0.07)
	w.sheet(g, "frame", 0.0, [0.0, 0.35, 0.75, 1.0])
	w.ink(Works.LOG_D, Works.WOOD)
	w.beam(o + Vector3(-wide * 0.56, 0.02, 0.0), o + Vector3(wide * 0.56, 0.02, 0.0), 0.07, 0.07)


# ---------- 문 ----------
## 문 돈대와 문길. 문짝은 안으로 반쯤 열려 있다
static func _gate(w: Works, leaves := true) -> void:
	var zf := 2.6                       # 앞면 위
	var out := 1.25                     # 앞면이 바닥으로 갈수록 나온 만큼
	var zb := -9.8
	var fz := func(y: float) -> float:
		return zf + out * (1.0 - y / GH)
	w.ink(Works.MUD.lightened(0.02), Works.EARTH)
	# 앞면: 문 좌우와 문 위
	for s in [-1.0, 1.0]:
		var x0: float = -GW if s < 0.0 else MOUTH
		var x1: float = -MOUTH if s < 0.0 else GW
		_face(w, Vector3(x0, GH, zf), Vector3(x1, GH, zf), Vector3(0, 0, out), 7, 6, 0.07, x0, 0.9 if s < 0.0 else 0.0, 0.9 if s > 0.0 else 0.0)
		# 옆면
		var a := Vector3(GW, GH, zf) if s > 0.0 else Vector3(-GW, GH, zb)
		var b := Vector3(GW, GH, zb) if s > 0.0 else Vector3(-GW, GH, zf)
		_side(w, a, b, Vector3(s * 0.9, 0, 0), out, 0.9)
		w.ink(Works.MUD.lightened(0.02), Works.EARTH)
	var g := []
	for j in 4:
		var y := lerpf(GH, TALL, j / 3.0)
		g.append([Vector3(-MOUTH, y, fz.call(y)), Vector3(0, y, fz.call(y)), Vector3(MOUTH, y, fz.call(y))])
	w.sheet(g, "height", -MOUTH)
	_face(w, Vector3(GW, GH, zb), Vector3(MOUTH, GH, zb), Vector3(0, 0, -0.9), 4, 2, 0.04, 0.0, 0.9, 0.0)
	_face(w, Vector3(-MOUTH, GH, zb), Vector3(-GW, GH, zb), Vector3(0, 0, -0.9), 4, 2, 0.04, 0.0, 0.0, 0.9)
	w.quad(Vector3(MOUTH, GH, zb), Vector3(-MOUTH, GH, zb), Vector3(-MOUTH, TALL, zb - 0.36), Vector3(MOUTH, TALL, zb - 0.36))
	w.ink(Works.ROCK.darkened(0.08), Works.STONE)
	w.quad(Vector3(-GW, GH, zb), Vector3(GW, GH, zb), Vector3(GW, GH, zf), Vector3(-GW, GH, zf))
	# 문길의 벽과 줄지어 선 기둥, 들보와 천장
	var front: float = fz.call(0.0)
	w.ink(Works.MUD.darkened(0.16), Works.EARTH)
	w.panel(Vector3(-MOUTH, 0, front), Vector3(-MOUTH, 0, zb - 0.9), TALL)
	w.panel(Vector3(MOUTH, 0, zb - 0.9), Vector3(MOUTH, 0, front), TALL)
	var z := front - 0.32
	var k := 0
	while z > zb - 0.7:
		w.ink(Works.LOG.darkened(0.06 * (k % 2)), Works.WOOD)
		for s in [-1.0, 1.0]:
			w.beam(Vector3(s * (MOUTH - 0.20), 0.18, z), Vector3(s * (MOUTH - 0.26), TALL - 0.42, z), 0.42, 0.42)
			w.beam(Vector3(s * (MOUTH - 0.3), TALL - 1.5, z), Vector3(s * (MOUTH - 1.55), TALL - 0.42, z), 0.26, 0.26)
		w.beam(Vector3(-MOUTH, TALL - 0.22, z), Vector3(MOUTH, TALL - 0.22, z), 0.44, 0.44)
		z -= 1.42
		k += 1
	w.ink(Works.ROCK.darkened(0.12), Works.STONE)
	for s in [-1.0, 1.0]:
		w.box(Vector3(s * (MOUTH - 0.24), 0, (front + zb) * 0.5), Vector3(0.62, 0.22, front - zb))
	w.ink(Works.LOG_D, Works.BOARDS)
	w.quad(Vector3(-MOUTH, TALL + 0.02, front - 0.4), Vector3(MOUTH, TALL + 0.02, front - 0.4), Vector3(MOUTH, TALL + 0.02, zb - 0.8), Vector3(-MOUTH, TALL + 0.02, zb - 0.8), Vector2.ZERO, true)
	# 문틀: 굵은 문설주와 두 겹 들보, 청동 못
	w.ink(Works.LOG_D.lightened(0.02), Works.WOOD)
	for s in [-1.0, 1.0]:
		w.beam(Vector3(s * (MOUTH + 0.12), 0, front + 0.06), Vector3(s * (MOUTH + 0.12), TALL + 0.2, front - 0.68), 0.62, 0.52)
	w.beam(Vector3(-MOUTH - 0.95, TALL + 0.24, front - 0.60), Vector3(MOUTH + 0.95, TALL + 0.24, front - 0.60), 0.58, 0.60)
	w.beam(Vector3(-MOUTH - 0.60, TALL + 0.86, front - 0.72), Vector3(MOUTH + 0.60, TALL + 0.86, front - 0.72), 0.50, 0.46)
	w.ink(Works.BRONZE, Works.GILT)
	for i in 9:
		w.lathe(Vector3(-4.0 + i, TALL + 0.24, front - 0.31), [Vector2(0.12, 0.0), Vector2(0.10, 0.06), Vector2(0.0, 0.10)], 7, Basis(Vector3.RIGHT, PI * 0.5))
	# 문짝: 붉은 옻칠 널에 쇠띠와 청동 못. 안으로 열렸다
	for s in ([-1.0, 1.0] if leaves else []):
		var hinge := Vector3(s * (MOUTH - 0.36), 0.12, front - 1.55)
		var d := Vector3(-s * cos(1.18), 0, -sin(1.18))
		var far: Vector3 = hinge + d * 3.92
		w.ink(Works.RED.darkened(0.12), Works.DOOR)
		var th: Vector3 = Vector3(d.z, 0, -d.x) * 0.10 * s
		if s > 0.0:
			w.panel(far + th, hinge + th, 5.6)
			w.panel(hinge - th, far - th, 5.6)
		else:
			w.panel(hinge + th, far + th, 5.6)
			w.panel(far - th, hinge - th, 5.6)
		w.ink(Works.LOG_D, Works.WOOD)
		w.beam(hinge, hinge + Vector3(0, 5.66, 0), 0.26, 0.26)
		w.beam(far, far + Vector3(0, 5.62, 0), 0.10, 0.22)
		w.beam(hinge + Vector3(0, 5.62, 0), far + Vector3(0, 5.62, 0), 0.22, 0.12)
	# 돈대의 여장과 난간
	_parapet(w, Vector3(-GW, GH, zf), Vector3(GW, GH, zf))
	_parapet(w, Vector3(GW, GH, zf - 0.56), Vector3(GW, GH, -0.4))
	_parapet(w, Vector3(-GW, GH, -0.4), Vector3(-GW, GH, zf - 0.56))
	w.ink(Works.MUD, Works.EARTH)
	w.box(Vector3(0, GH, zb + 0.2), Vector3(GW * 2.0, 0.6, 0.4))
	# 문 좌우에 드리운 큰 깃발 천
	for s in [-1.0, 1.0]:
		for x in [6.6, 9.3]:
			var g2 := []
			for t in [0.0, 0.25, 0.5, 0.75, 1.0]:
				var y := lerpf(GH - 0.6, GH - 6.4, t)
				var row := []
				for i in 5:
					var q := i / 4.0 - 0.5
					row.append(Vector3(s * x + q * 1.5, y - (0.55 * (1.0 - absf(q) * 2.0) if t == 1.0 else 0.0), float(fz.call(y)) + 0.16 + 0.05 * sin(i * 1.7 + t * 5.0)))
				g2.append(row)
			w.ink(Works.TEAM, Works.BANNER, 1.0, 0.06)
			w.sheet(g2, "frame", 0.0, [0.0, 0.3, 0.6, 0.9, 1.0])
			w.ink(Works.LOG_D, Works.WOOD)
			w.beam(Vector3(s * x - 0.86, GH - 0.56, float(fz.call(GH - 0.6)) + 0.16), Vector3(s * x + 0.86, GH - 0.56, float(fz.call(GH - 0.6)) + 0.16), 0.10, 0.10)
	# 모서리의 돌과 밑동의 흙
	w.ink(Works.ROCK.darkened(0.05), Works.STONE)
	for s in [-1.0, 1.0]:
		for q in 6:
			var y := q * 0.62
			var t := 1.0 - y / GH
			w.box(Vector3(s * (GW + 0.9 * t - 0.34), y, zf + out * t - 0.3), Vector3(1.25 if q % 2 == 0 else 0.8, 0.62, 0.8 if q % 2 == 0 else 1.25))
			w.box(Vector3(s * (MOUTH + 0.75), y, zf + out * t - 0.28), Vector3(0.75 if q % 2 == 0 else 1.05, 0.62, 0.66))


## 문루: 두 층 다락집. 바닥은 돈대의 위
static func _tower(w: Works) -> void:
	var W := 18.0
	var D := 6.8
	var F := 0.42
	var T := 3.5
	var xs := [-9.0, -6.0, -3.0, 0.0, 3.0, 6.0, 9.0]
	w.ink(Works.ROCK, Works.STONE)
	w.box(Vector3.ZERO, Vector3(W + 2.6, F, D + 2.2))
	_posts(w, W, D, F, T, xs, [-3.4, 0.0, 3.4], 0.21)
	# 칸마다의 벽: 아래는 회벽, 위는 살창, 가운데는 널문
	for f in [1.0, -1.0]:
		for i in 6:
			var a := Vector3(xs[i], F, f * (D * 0.5 - 0.10))
			var b := Vector3(xs[i + 1], F, f * (D * 0.5 - 0.10))
			if f < 0.0:
				var keep := a
				a = b
				b = keep
			if i in [2, 3]:
				w.ink(Works.RED.darkened(0.18), Works.BOARDS)
				w.panel(a, b, T - 0.7)
				w.ink(Works.RED.darkened(0.10), Works.LATTICE)
				w.panel(a + Vector3(0, T - 0.7, 0), b + Vector3(0, T - 0.7, 0), 0.7)
			else:
				w.ink(Works.LIME, Works.PLASTER)
				w.panel(a, b, 1.25)
				w.ink(Works.BLACK, Works.GLOW)
				w.panel(a + Vector3(0, 1.25, -f * 0.04), b + Vector3(0, 1.25, -f * 0.04), 1.55)
				w.ink(Works.RED.darkened(0.12), Works.LATTICE)
				var m := (a + b) * 0.5
				w.panel(a.lerp(m, 0.18) + Vector3(0, 1.25, 0), b.lerp(m, 0.18) + Vector3(0, 1.25, 0), 1.55)
				w.ink(Works.LIME, Works.PLASTER)
				w.panel(a + Vector3(0, 2.8, 0), b + Vector3(0, 2.8, 0), T - 2.8)
				w.ink(Works.LOG_D, Works.WOOD)
				for y in [1.25, 2.80]:
					w.beam(a + Vector3(0, y, f * 0.03), b + Vector3(0, y, f * 0.03), 0.14, 0.12)
	w.ink(Works.LIME, Works.PLASTER)
	w.panel(Vector3(W * 0.5 - 0.1, F, D * 0.5), Vector3(W * 0.5 - 0.1, F, -D * 0.5), T)
	w.panel(Vector3(-W * 0.5 + 0.1, F, -D * 0.5), Vector3(-W * 0.5 + 0.1, F, D * 0.5), T)
	_beams(w, W, D, F + T, xs, 1.25)
	# 처마 밑의 편 색 천과 등롱
	for x in [-7.5, -4.5, 4.5, 7.5]:
		_banner(w, Vector3(x, F + T - 0.55, D * 0.5 + 0.42), 1.5, 2.0)
	for x in [-1.75, 1.75]:
		_lamp(w, Vector3(x, F + T - 0.45, D * 0.5 + 0.75), 1.0)
	var y1 := F + T + 0.62
	w.hip(Vector3(0, y1, 0), W, D, 1.75, {"over": 1.75, "lift": 0.50, "top": Vector2(15.0, 4.7), "nx": 22, "ny": 5, "rib": 0.19, "eave": 0.24})
	# 위층: 난간을 두른 툇마루와 살창
	var y2 := y1 + 1.72
	var W2 := 13.4
	var D2 := 4.0
	w.ink(Works.LOG_D, Works.BOARDS)
	w.box(Vector3(0, y2, 0), Vector3(W2 + 1.9, 0.20, D2 + 1.5))
	_rail(w, [Vector3(-W2 * 0.5 - 0.8, y2 + 0.2, -D2 * 0.5 - 0.6), Vector3(-W2 * 0.5 - 0.8, y2 + 0.2, D2 * 0.5 + 0.6), Vector3(W2 * 0.5 + 0.8, y2 + 0.2, D2 * 0.5 + 0.6), Vector3(W2 * 0.5 + 0.8, y2 + 0.2, -D2 * 0.5 - 0.6)], 0.85)
	var y3 := y2 + 0.2
	var T2 := 2.55
	var xs2 := [-6.7, -4.02, -1.34, 1.34, 4.02, 6.7]
	_posts(w, W2, D2, y3, T2, xs2, [-2.0, 2.0], 0.17)
	for f in [1.0, -1.0]:
		for i in 5:
			var a := Vector3(xs2[i], y3, f * (D2 * 0.5 - 0.08))
			var b := Vector3(xs2[i + 1], y3, f * (D2 * 0.5 - 0.08))
			if f < 0.0:
				var keep := a
				a = b
				b = keep
			w.ink(Works.LIME, Works.PLASTER)
			w.panel(a, b, 0.62)
			w.ink(Works.BLACK, Works.GLOW)
			w.panel(a + Vector3(0, 0.62, -f * 0.04), b + Vector3(0, 0.62, -f * 0.04), 1.5)
			w.ink(Works.RED.darkened(0.12), Works.LATTICE)
			w.panel(a + Vector3(0, 0.62, 0), b + Vector3(0, 0.62, 0), 1.5)
			w.ink(Works.LIME, Works.PLASTER)
			w.panel(a + Vector3(0, 2.12, 0), b + Vector3(0, 2.12, 0), T2 - 2.12)
	w.ink(Works.LIME, Works.PLASTER)
	w.panel(Vector3(W2 * 0.5 - 0.08, y3, D2 * 0.5), Vector3(W2 * 0.5 - 0.08, y3, -D2 * 0.5), T2)
	w.panel(Vector3(-W2 * 0.5 + 0.08, y3, -D2 * 0.5), Vector3(-W2 * 0.5 + 0.08, y3, D2 * 0.5), T2)
	_beams(w, W2, D2, y3 + T2, xs2, 1.1)
	w.hip(Vector3(0, y3 + T2 + 0.55, 0), W2, D2, 2.9, {"over": 1.75, "lift": 0.55, "nx": 20, "ny": 6, "rib": 0.21, "eave": 0.24})
	# 용마루 한가운데의 청동 봉황
	_phoenix(w, Vector3(0, y3 + T2 + 0.55 + 2.9 + 0.42, 0))


## 청동 봉황: 용마루 위에 앞을 보고 섰다. 날개를 치켜들고 꼬리깃 다섯이 뒤로 솟는다
static func _phoenix(w: Works, o: Vector3) -> void:
	w.ink(Works.BRONZE, Works.GILT)
	w.lathe(o, [Vector2(0.24, 0.0), Vector2(0.27, 0.08), Vector2(0.13, 0.18), Vector2(0.10, 0.34)], 8)
	for s in [-1.0, 1.0]:
		w.pole(o + Vector3(s * 0.05, 0.3, 0), o + Vector3(s * 0.09, 0.62, 0.02), 0.03, 0.045, 4)
	var b := o + Vector3(0, 0.80, 0)
	var turn := Basis(Vector3.RIGHT, 0.95)
	w.lathe(b, [Vector2(0.0, -0.44), Vector2(0.12, -0.32), Vector2(0.23, -0.10), Vector2(0.24, 0.08), Vector2(0.15, 0.27), Vector2(0.09, 0.36)], 9, turn)
	# 목과 머리
	var n := [b + turn * Vector3(0, 0.30, 0), b + Vector3(0, 0.40, 0.38), b + Vector3(0, 0.66, 0.36), b + Vector3(0, 0.82, 0.38)]
	w.rope(n, 0.075, 6)
	var hd: Vector3 = n[3] + Vector3(0, 0.03, 0.03)
	w.lathe(hd, [Vector2(0.0, -0.10), Vector2(0.09, -0.04), Vector2(0.10, 0.04), Vector2(0.0, 0.12)], 7)
	w.pole(hd + Vector3(0, 0.0, 0.05), hd + Vector3(0, -0.05, 0.26), 0.045, 0.004, 4)
	for k in 3:
		w.rope([hd + Vector3(0, 0.08, -0.02), hd + Vector3((k - 1) * 0.05, 0.24, -0.10 - 0.05 * k), hd + Vector3((k - 1) * 0.10, 0.32, -0.24 - 0.05 * k)], 0.016, 3)
	# 날개: 깃 넷이 부챗살처럼 벌어진다
	for s in [-1.0, 1.0]:
		for k in 4:
			var t := k / 3.0
			var a := b + Vector3(s * 0.17, 0.10 - 0.05 * k, 0.05 - 0.07 * k)
			var tip := b + Vector3(s * lerpf(0.72, 1.18, t), lerpf(1.22, 0.42, t), lerpf(-0.02, -0.26, t))
			var mid := a.lerp(tip, 0.55) + Vector3(s * 0.12, -0.06, 0)
			var up := Vector3(-s * 0.10, 0.09, 0.02)
			w.sheet([[a + up * 0.8, mid + up * 1.3, tip + up * 0.2], [a - up * 0.8, mid - up * 1.3, tip - up * 0.2]], "unit")
			w.sheet([[tip + up * 0.2, mid + up * 1.3, a + up * 0.8], [tip - up * 0.2, mid - up * 1.3, a - up * 0.8]], "unit")
	# 꼬리
	for k in 5:
		var a := (k - 2) * 0.5
		var p0 := b + turn * Vector3(0, -0.38, 0)
		var p1 := p0 + Vector3(a * 0.22, 0.18, -0.34)
		var p2 := p0 + Vector3(a * 0.62, 0.78 - 0.10 * absf(a), -0.56)
		var p3 := p0 + Vector3(a * 1.02, 1.36 - 0.34 * absf(a), -0.42)
		w.rope([p0, p1, p2, p3], 0.032, 4)
		w.lathe(p3, [Vector2(0.0, -0.10), Vector2(0.085, 0.0), Vector2(0.0, 0.12)], 6)


## 돈대 좌우의 각루: 한 층 네모 집
static func _wing(w: Works) -> void:
	var W := 3.9
	var D := 4.4
	var F := 0.36
	var T := 2.5
	w.ink(Works.ROCK, Works.STONE)
	w.box(Vector3.ZERO, Vector3(W + 0.8, F, D + 0.8))
	_posts(w, W, D, F, T, [-1.95, 1.95], [-2.2, 2.2], 0.15)
	for f in 4:
		var turn := Basis(Vector3.UP, f * PI * 0.5)
		var hw := (W if f % 2 == 0 else D) * 0.5
		var hz := (D if f % 2 == 0 else W) * 0.5 - 0.08
		var a := turn * Vector3(-hw, 0, hz) + Vector3(0, F, 0)
		var b := turn * Vector3(hw, 0, hz) + Vector3(0, F, 0)
		w.ink(Works.LIME, Works.PLASTER)
		w.panel(a, b, T)
		var o := turn * Vector3(0, 0, 0.03)
		w.ink(Works.BLACK, Works.GLOW)
		w.panel(a.lerp(b, 0.24) + o * 0.5 + Vector3(0, 0.85, 0), a.lerp(b, 0.76) + o * 0.5 + Vector3(0, 0.85, 0), 1.05)
		w.ink(Works.RED.darkened(0.12), Works.LATTICE)
		w.panel(a.lerp(b, 0.24) + o + Vector3(0, 0.85, 0), a.lerp(b, 0.76) + o + Vector3(0, 0.85, 0), 1.05)
	_beams(w, W, D, F + T, [-1.95, 1.95], 1.0)
	w.hip(Vector3(0, F + T + 0.44, 0), W, D, 1.9, {"over": 1.05, "lift": 0.45, "ridge": 0.0, "nx": 10, "ny": 5, "rib": 0.15, "ribs": true})
	var Camp = load("res://src/battle/camp.gd")
	Camp._finial(w, Vector3(0, F + T + 0.44 + 1.86, 0), 1.7)


## 등롱: 대나무 살에 비단을 바른 둥근 등
static func _lamp(w: Works, o: Vector3, s: float) -> void:
	w.ink(Works.CORD, Works.ROPE)
	w.rope([o, o - Vector3(0, 0.22 * s, 0)], 0.015, 3)
	w.ink(Works.BLACK, Works.WOOD)
	w.lathe(o - Vector3(0, 0.30 * s, 0), [Vector2(0.17 * s, 0.0), Vector2(0.17 * s, 0.07 * s), Vector2(0.03, 0.09 * s)], 8)
	w.ink(Color(0.80, 0.36, 0.20), Works.GLOW)
	w.lathe(o - Vector3(0, 0.78 * s, 0), [Vector2(0.15 * s, 0.0), Vector2(0.27 * s, 0.12 * s), Vector2(0.30 * s, 0.25 * s), Vector2(0.26 * s, 0.39 * s), Vector2(0.15 * s, 0.49 * s)], 9)
	w.ink(Works.BLACK, Works.WOOD)
	w.lathe(o - Vector3(0, 0.84 * s, 0), [Vector2(0.03, 0.0), Vector2(0.16 * s, 0.02 * s), Vector2(0.16 * s, 0.07 * s)], 8)
	w.tassel(o - Vector3(0, 0.84 * s, 0), 0.42 * s, 0.045 * s)


## 문길로 드는 길: 닳은 돌을 깔았다(z로 -11 … +9)
static func _road(w: Works) -> void:
	w.ink(Works.ROCK.darkened(0.06), Works.STONE)
	var g := []
	for j in 7:
		var z := -11.0 + j * 3.3
		var row := []
		for i in 5:
			var s := -1.0 + i * 0.5
			row.append(Vector3(s * (4.05 + (0.35 * sin(j * 2.1 + s) if j > 3 else 0.0)), 0.075 - 0.045 * absf(s) - (0.05 if j == 6 else 0.0), z))
		g.append(row)
	w.sheet(g, "down")


# ---------- 성 위의 것 ----------
## 횃불 대신 세운 등롱 장대
static func _lantern(w: Works) -> void:
	w.ink(Works.LOG_D, Works.WOOD)
	w.pole(Vector3.ZERO, Vector3(0, 3.1, 0), 0.06, 0.045, 6)
	w.beam(Vector3(0, 2.95, -0.06), Vector3(0, 3.02, 0.72), 0.06, 0.06)
	_lamp(w, Vector3(0, 2.98, 0.62), 1.05)


## 쇠뇌틀(床弩): 받침 위에 활 두 장을 걸고 굵은 화살을 얹었다. 앞은 +z
static func _ballista(w: Works) -> void:
	w.ink(Works.LOG, Works.WOOD)
	for s in [-1.0, 1.0]:
		w.beam(Vector3(s * 0.42, 0.62, -1.3), Vector3(s * 0.42, 0.78, 1.15), 0.14, 0.16)
		for z in [-1.1, 0.9]:
			w.beam(Vector3(s * 0.62, 0.0, z), Vector3(s * 0.42, 0.74, z), 0.12, 0.12)
	for z in [-1.1, -0.2, 0.9]:
		w.beam(Vector3(-0.5, 0.70, z), Vector3(0.5, 0.70, z), 0.11, 0.11)
	w.beam(Vector3(0, 0.84, -1.4), Vector3(0, 0.98, 1.35), 0.16, 0.12)
	for q in [[0.95, 1.55], [0.35, 1.30]]:
		var pts := []
		for i in 9:
			var s := -1.0 + i / 4.0
			pts.append(Vector3(s * q[1], 0.98 + q[0] * 0.05, q[0] - 0.55 * s * s))
		w.ink(Works.RED.darkened(0.2), Works.LACQUER)
		w.rope(pts, 0.06, 5)
		w.ink(Works.CORD, Works.ROPE)
		w.rope([pts[0], Vector3(0, 0.98, -0.75), pts[8]], 0.014, 3)
	w.ink(Works.SAWN, Works.WOOD)
	w.pole(Vector3(0, 1.02, -0.75), Vector3(0, 1.10, 1.75), 0.035, 0.03, 5)
	w.ink(Works.BLACK, Works.WOOD)
	w.pole(Vector3(0, 1.10, 1.70), Vector3(0, 1.115, 2.05), 0.075, 0.005, 4)
	w.ink(Works.LOG_D, Works.WOOD)
	w.pole(Vector3(-0.72, 0.80, -1.2), Vector3(0.72, 0.80, -1.2), 0.09, 0.09, 7)


## 굴릴 돌무더기
static func _rocks(w: Works) -> void:
	w.ink(Works.ROCK, Works.STONE)
	for i in 13:
		var lay := 0 if i < 7 else (1 if i < 11 else 2)
		var a := i * 2.4
		var r: float = [0.62, 0.36, 0.12][lay] * (0.7 + 0.3 * sin(i * 3.0))
		var s := 0.24 + 0.05 * sin(i * 1.7)
		w.lathe(Vector3(cos(a) * r, lay * 0.34, sin(a) * r), [Vector2(s * 0.6, 0.0), Vector2(s, s * 0.55), Vector2(s * 0.85, s * 1.2), Vector2(0.0, s * 1.65)], 6, Basis(Vector3.UP, i * 1.1))


# ---------- 성을 치는 것(우리 편 색) ----------
## 운제(雲梯): 바퀴 달린 틀에 접어 세운 높은 사다리. 앞은 +z
static func _ladder(w: Works) -> void:
	var Camp = load("res://src/battle/camp.gd")
	for s in [-1.0, 1.0]:
		for z in [-2.1, 2.1]:
			Camp._wheel(w, Vector3(s * 1.45, 0.62, z), 0.62)
	w.ink(Works.LOG, Works.WOOD)
	for s in [-1.0, 1.0]:
		w.beam(Vector3(s * 1.15, 0.85, -3.0), Vector3(s * 1.15, 0.85, 3.0), 0.22, 0.24)
		w.beam(Vector3(s * 1.1, 0.9, -2.4), Vector3(s * 0.75, 4.3, 0.55), 0.17, 0.17)
		w.beam(Vector3(s * 1.1, 0.9, 2.4), Vector3(s * 0.75, 4.3, 0.75), 0.17, 0.17)
	for z in [-2.9, -1.0, 1.0, 2.9]:
		w.beam(Vector3(-1.2, 0.85, z), Vector3(1.2, 0.85, z), 0.18, 0.18)
	for z in LAD_BARS:
		w.pole(Vector3(-2.35, PUSH_Y / 0.88, z), Vector3(2.35, PUSH_Y / 0.88, z), 0.066, 0.066, 7)          # 사람들이 미는 가로대(0.88로 줄여 세운다)
	w.beam(Vector3(-0.95, 4.3, 0.65), Vector3(0.95, 4.3, 0.65), 0.17, 0.17)
	# 생가죽을 씌운 앞막이
	w.ink(Works.LOG_D.lightened(0.10), Works.SACK)
	w.quad(Vector3(-1.15, 3.7, 1.15), Vector3(1.15, 3.7, 1.15), Vector3(1.35, 0.7, 2.95), Vector3(-1.35, 0.7, 2.95))
	w.quad(Vector3(1.15, 3.7, 1.10), Vector3(-1.15, 3.7, 1.10), Vector3(-1.35, 0.7, 2.90), Vector3(1.35, 0.7, 2.90))
	var a := Vector3(0, 1.0, -3.4)
	var b := Vector3(0, 9.6, 3.1)
	var c := b + Vector3(0, 2.6, 2.3)
	w.ink(Works.SAWN.darkened(0.12), Works.WOOD)
	for s in [-0.42, 0.42]:
		w.beam(a + Vector3(s, 0, 0), b + Vector3(s, 0, 0), 0.13, 0.17)
		w.beam(b + Vector3(s * 0.8, -0.8, -0.5), c + Vector3(s * 0.8, 0, 0), 0.10, 0.14)
	for i in 21:
		var q := a.lerp(b, (i + 0.5) / 21.0)
		w.pole(q - Vector3(0.44, 0, 0), q + Vector3(0.44, 0, 0), 0.036, 0.036, 5)
	for i in 6:
		var q := b.lerp(c, (i + 0.6) / 6.4)
		w.pole(q - Vector3(0.36, 0, 0), q + Vector3(0.36, 0, 0), 0.032, 0.032, 5)
	w.ink(Works.BLACK, Works.WOOD)
	for s in [-0.34, 0.34]:
		w.rope([c + Vector3(s, 0, 0), c + Vector3(s, 0.28, 0.30), c + Vector3(s, 0.05, 0.62), c + Vector3(s, -0.22, 0.55)], 0.05, 4)
	w.ink(Works.CORD, Works.ROPE)
	for s in [-1.0, 1.0]:
		w.rope(Works.hang(b + Vector3(s * 0.42, 0, 0), Vector3(s * 1.15, 1.0, -2.8), 0.25, 5), 0.03, 3)
	_banner(w, Vector3(0, 4.15, 0.90), 1.35, 1.7)


## 충차(衝車): 가죽 지붕 아래 매단 통나무. 앞은 +z
static func _ram(w: Works) -> void:
	var Camp = load("res://src/battle/camp.gd")
	for s in [-1.0, 1.0]:
		for z in [-1.9, 1.7]:
			Camp._wheel(w, Vector3(s * 1.35, 0.6, z), 0.6)
	w.ink(Works.LOG, Works.WOOD)
	for s in [-1.0, 1.0]:
		w.beam(Vector3(s * 1.05, 0.8, -2.7), Vector3(s * 1.05, 0.8, 2.6), 0.20, 0.22)
		for z in [-2.4, 0.0, 2.3]:
			w.beam(Vector3(s * 1.05, 0.8, z), Vector3(s * 1.05, 2.35, z), 0.15, 0.15)
	for z in [-2.4, 0.0, 2.3]:
		w.beam(Vector3(-1.05, 2.35, z), Vector3(1.05, 2.35, z), 0.15, 0.15)
		w.beam(Vector3(-1.2, 0.8, z), Vector3(1.2, 0.8, z), 0.15, 0.15)
	for z in RAM_BARS:
		w.pole(Vector3(-2.25, PUSH_Y, z), Vector3(2.25, PUSH_Y, z), 0.062, 0.062, 7)          # 사람들이 미는 가로대
	w.gable(Vector3(0, 2.4, 0), 2.6, 2.3, 1.25, {"pat": Works.SACK, "color": Color(0.36, 0.27, 0.19), "over": 0.4, "side": 0.5, "eave": 0.10, "wall": Works.LOG_D, "wall_pat": Works.BOARDS, "ribs": false, "rough": 0.06})
	w.xf = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO) * w.xf
	w.home()
	w.ink(Works.LOG_D, Works.BARK)
	w.pole(Vector3(0, 1.55, -2.9), Vector3(0, 1.62, 3.35), 0.27, 0.30, 10)
	w.ink(Works.BLACK.lightened(0.10), Works.WOOD)
	w.lathe(Vector3(0, 1.62, 3.25), [Vector2(0.34, 0.0), Vector2(0.36, 0.30), Vector2(0.26, 0.55), Vector2(0.0, 0.72)], 10, Basis(Vector3.RIGHT, PI * 0.5))
	w.ink(Works.CORD, Works.ROPE)
	for z in [-1.7, 1.6]:
		for s in [-1.0, 1.0]:
			w.rope([Vector3(s * 0.55, 2.35, z), Vector3(s * 0.28, 1.58, z)], 0.035, 4)


## 발석거(發石車)의 틀: 여러 사람이 줄을 당겨 돌을 던진다. 앞은 +z. 팔(_arm)과 줄(_pulls)은 따로 움직인다(engines.gd)
static func _thrower(w: Works) -> void:
	w.ink(Works.LOG, Works.BARK)
	for s in [-1.0, 1.0]:
		w.pole(Vector3(s * 1.35, -0.1, 1.5), Vector3(s * 0.62, 4.0, 0), 0.13, 0.11, 7)
		w.pole(Vector3(s * 1.35, -0.1, -1.5), Vector3(s * 0.62, 4.0, 0), 0.13, 0.11, 7)
		w.pole(Vector3(s * 1.24, 0.6, 1.3), Vector3(s * 1.24, 0.6, -1.3), 0.085, 0.085, 6)
	for z in [-1.2, 1.2]:
		w.pole(Vector3(-1.2, 0.8, z), Vector3(1.2, 0.8, z), 0.085, 0.085, 6)
	w.pole(Vector3(-0.95, 4.02, 0), Vector3(0.95, 4.02, 0), 0.12, 0.12, 8)
	w.ink(Works.ROCK, Works.STONE)
	for i in 5:
		w.lathe(Vector3(-1.9 + 0.36 * (i % 3), 0.28 * (i / 3), -2.2 - 0.3 * (i % 2)), [Vector2(0.10, 0.0), Vector2(0.23, 0.12), Vector2(0.20, 0.32), Vector2(0.0, 0.42)], 6)


## 발석거의 팔(굴대가 원점, 잰 자세: 긴 팔이 뒤 아래로)과 돌주머니 끈
static func _arm(w: Works) -> void:
	var arm := Vector3(0, -0.5174, -0.8557)
	w.ink(Works.SAWN.darkened(0.16), Works.WOOD)
	w.pole(-arm * 1.9, arm * 4.6, 0.12, 0.07, 7)
	w.ink(Works.LOG_D, Works.WOOD)
	w.beam(-arm * 1.82 - Vector3(0.75, 0, 0), -arm * 1.82 + Vector3(0.75, 0, 0), 0.10, 0.10)
	w.ink(Works.CORD, Works.ROPE)
	for q in [0.5, 1.7, 2.9]:
		w.lathe(arm * (q - 0.10), [Vector2(0.125, 0.0), Vector2(0.135, 0.10), Vector2(0.12, 0.20)], 7, Basis(Vector3.RIGHT, -2.1146))
	for s in [-0.12, 0.12]:
		w.rope([arm * 4.5, arm * 4.5 + Vector3(s, -0.80, 0.0)], 0.022, 3)


## 당기는 줄 한 다발: 원점에서 아래로 1(길이는 놓을 때 늘인다)
static func _pulls(w: Works) -> void:
	w.ink(Works.CORD, Works.ROPE)
	for i in 8:
		var x := -0.72 + i * 0.2057
		w.rope([Vector3(x * 0.85, 0, 0), Vector3(x * 1.15, -0.5, 0.05), Vector3(x * 1.55, -1.0 - 0.05 * sin(i * 2.0), 0)], 0.02, 3)


## 성 밑에 비스듬히 박은 말뚝 줄(x로 4m)
static func _spikes(w: Works) -> void:
	w.ink(Works.MUD_D, Works.SOIL)
	w.sheet([[Vector3(-2.0, 0.24, -0.1), Vector3(0, 0.30, -0.1), Vector3(2.0, 0.24, -0.1)], [Vector3(-2.0, -0.04, 0.95), Vector3(0, -0.04, 1.05), Vector3(2.0, -0.04, 0.95)]], "down")
	for i in 7:
		var x := -1.78 + i * 0.59
		w.ink(Works.LOG if i % 2 == 0 else Works.LOG_D, Works.BARK)
		w.pole(Vector3(x, 0.0, 0.1), Vector3(x + 0.05 * sin(i * 2.0), 1.16 + 0.12 * sin(i * 1.3), 1.45), 0.09, 0.075, 6, 0.30)


# ---------- 성안의 집 ----------
## 먼 거리의 집(가벼운 모형): 0 기와집 · 1 이엉집 · 2 두 층 가게
static func _home(w: Works, kind: int) -> void:
	var W: float = [6.4, 5.2, 5.6][kind]
	var D: float = [4.4, 3.8, 4.4][kind]
	var T: float = [2.6, 2.2, 2.7][kind]
	w.ink([Works.LIME, Works.MUD.lightened(0.10), Works.LIME.darkened(0.06)][kind], Works.PLASTER)
	w.box(Vector3.ZERO, Vector3(W, T, D))
	w.ink(Works.LOG_D, Works.WOOD)
	for s in [-1.0, 1.0]:
		w.box(Vector3(s * (W * 0.5 - 0.06), 0, D * 0.5), Vector3(0.18, T, 0.12))
		w.box(Vector3(s * W * 0.17, 0, D * 0.5), Vector3(0.15, T, 0.12))
	w.ink(Works.BLACK, Works.GLOW)
	w.panel(Vector3(-0.75, 0.05, D * 0.5 + 0.03), Vector3(0.75, 0.05, D * 0.5 + 0.03), 1.8)
	w.ink(Works.LOG, Works.LATTICE)
	for s in [-1.0, 1.0]:
		w.panel(Vector3(s * W * 0.33 - 0.55, 0.95, D * 0.5 + 0.03), Vector3(s * W * 0.33 + 0.55, 0.95, D * 0.5 + 0.03), 0.8)
	match kind:
		0:
			w.gable(Vector3(0, T, 0), W, D, 1.75, {"over": 0.75, "side": 0.55, "ny": 3, "eave": 0.16})
		1:
			w.gable(Vector3(0, T, 0), W, D, 1.85, {"pat": Works.THATCH, "color": Color(0.67, 0.55, 0.33), "over": 0.65, "side": 0.4, "ny": 3, "eave": 0.24, "wall": Works.MUD.lightened(0.05), "rough": 0.08})
		2:
			w.hip(Vector3(0, T, 0), W, D, 0.8, {"over": 0.9, "top": Vector2(4.4, 3.2), "lift": 0.16, "nx": 6, "ny": 2, "rib": 0.12, "eave": 0.15})
			w.ink(Works.LIME, Works.PLASTER)
			w.box(Vector3(0, T + 0.7, 0), Vector3(4.4, 2.1, 3.2))
			w.ink(Works.RED.darkened(0.1), Works.LATTICE)
			w.panel(Vector3(-1.9, T + 1.5, 1.63), Vector3(1.9, T + 1.5, 1.63), 1.0)
			w.gable(Vector3(0, T + 2.8, 0), 4.4, 3.2, 1.35, {"over": 0.7, "side": 0.5, "ny": 3, "eave": 0.15})


## 관아의 큰 집: 성벽 위로 지붕이 솟는다(높은 대 위의 두 겹 지붕)
static func _hall(w: Works) -> void:
	w.ink(Works.MUD, Works.EARTH)
	w.box(Vector3.ZERO, Vector3(30, 3.4, 20), Basis(), 0.92)
	w.ink(Works.ROCK, Works.STONE)
	w.box(Vector3(0, 3.4, 0), Vector3(26, 0.6, 16.6))
	for k in 9:
		w.box(Vector3(0, 0, 14.2 - k * 0.55), Vector3(7.0, 0.42 * (k + 1), 0.62))
	var y := 4.0
	var xs := [-10.5, -7.0, -3.5, 0.0, 3.5, 7.0, 10.5]
	w.ink(Works.LIME, Works.PLASTER)
	w.box(Vector3(0, y, 0), Vector3(20.6, 4.4, 10.6))
	w.ink(Works.RED.darkened(0.12), Works.LATTICE)
	for i in 6:
		w.panel(Vector3(xs[i] + 0.35, y + 0.9, 5.34), Vector3(xs[i + 1] - 0.35, y + 0.9, 5.34), 2.6)
	_posts(w, 21.0, 12.6, y, 4.6, xs, [-6.3, -2.1, 2.1, 6.3], 0.26)
	_beams(w, 21.0, 12.6, y + 4.6, xs, 1.4)
	w.hip(Vector3(0, y + 5.35, 0), 21.0, 12.6, 2.3, {"over": 2.1, "lift": 0.6, "top": Vector2(15.5, 7.6), "nx": 20, "ny": 4, "rib": 0.24, "eave": 0.28})
	w.ink(Works.LIME, Works.PLASTER)
	w.box(Vector3(0, y + 7.6, 0), Vector3(14.6, 2.0, 6.8))
	w.ink(Works.RED.darkened(0.1), Works.LATTICE)
	w.panel(Vector3(-7.0, y + 7.9, 3.43), Vector3(7.0, y + 7.9, 3.43), 1.3)
	w.hip(Vector3(0, y + 9.6, 0), 14.6, 6.8, 3.9, {"over": 2.0, "lift": 0.65, "nx": 18, "ny": 5, "rib": 0.26, "eave": 0.28})


# ---------- 세우기 ----------
## 성 하나를 싸움터(f)의 바로 아래에 세운다. 돌려주는 것: {"men": 성 위의 군사, "flags": 깃발을 꽂을 자리, "lamps": 등불 자리}
## base = 성문 앞면의 가운데(앞은 +z), team = 그 성의 색, name = 현판의 한자, opt: men 성 위의 군사 수 · half 성벽 길이의 반 · props 성 위의 살림
static func raise(f: Node3D, base: Transform3D, team: Color, name := "", opt := {}) -> Dictionary:
	var half: float = opt.get("half", 150.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(opt.get("seed", 7))
	var made := []
	var put := func(id: String, list: Array, sd := 1) -> MultiMeshInstance3D:
		var mi := Works.many(f, piece(id), list.map(func(t: Transform3D) -> Transform3D: return base * t), team, sd)
		mi.set_meta("piece", id)
		made.append(mi)
		return mi
	var spot := func(x: float, y: float, z: float, yaw := 0.0, s := 1.0) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(x, y, z))
	# 벽: 문 돈대에서 끝까지 토막의 수에 맞춰 조금 늘인다. 치 뒤도 벽이 지나간다
	var runs := [[], [], []]
	var n := roundi((half - GW) / SEG)
	var L := (half - GW) / n
	for s in [-1.0, 1.0]:
		var last := 0
		for i in n:
			var u := rng.randf()
			var kind := 0 if u < 0.62 or last == 1 and u < 0.80 else (1 if u < 0.80 else 2)
			var x: float = s * (GW + (i + 0.5) * L)
			for b in BAST:
				if absf(x - b) < 11.0:
					kind = 0
			last = kind
			runs[kind].append(Transform3D(Basis().scaled(Vector3(L / SEG, 1.0, 1.0)), Vector3(x, 0, 0)))
	for k in 3:
		if not runs[k].is_empty():
			put.call("wall%d" % k, runs[k], 3 + k)
	var bs := BAST.filter(func(x: float) -> bool: return absf(x) < half - 6.0)
	var back: float = opt.get("back", 0.0)
	var towers := bs.map(func(x: float) -> Transform3D: return spot.call(x, 0.0, 0.0))
	if back > 0.0:
		# 네모난 성: 옆과 뒤를 두르고 모서리마다 치
		var m := roundi(back / SEG)
		var l2 := back / m
		var side := []
		for i in m:
			for s in [-1.0, 1.0]:
				side.append(Transform3D(Basis(Vector3.UP, s * PI * 0.5).scaled_local(Vector3(l2 / SEG, 1.0, 1.0)), Vector3(s * half, 0, -(i + 0.5) * l2)))
		var n2 := roundi(half * 2.0 / SEG)
		for i in n2:
			side.append(Transform3D(Basis(Vector3.UP, PI).scaled_local(Vector3(half * 2.0 / n2 / SEG, 1.0, 1.0)), Vector3(-half + (i + 0.5) * half * 2.0 / n2, 0, -back)))
		put.call("wall0", side, 8)
		for s in [-1.0, 1.0]:
			towers.append(spot.call(s * (half - 1.5), 0.0, -0.6))
			towers.append(spot.call(s * (half - 1.5), 0.0, -back + 0.6, PI))
	if not towers.is_empty():
		put.call("bastion", towers, 11)
		put.call("keep", towers.map(func(t: Transform3D) -> Transform3D: return t * spot.call(0.0, H + 1.0, -1.1)), 12)
	if opt.get("spikes", false):
		var row := []
		for s in [-1.0, 1.0]:
			var x := GW + 4.6
			while x < minf(half, 110.0) - 4.0:
				if bs.all(func(b: float) -> bool: return absf(s * x - b) > 8.2) and rng.randf() < 0.88:
					row.append(spot.call(s * x + rng.randf_range(-0.2, 0.2), 0.0, 1.75, rng.randf_range(-0.05, 0.05), 0.82))
				x += 4.1
		put.call("spikes", row, 20)
	put.call("gate" if opt.get("leaves", true) else "gate_bare", [spot.call(0.0, 0.0, 0.0)], 13)
	put.call("road", [spot.call(0.0, 0.0, 0.0)], 14)
	put.call("tower", [spot.call(0.0, GH, -4.4)], 15)
	put.call("wing", [spot.call(-12.6, GH, -4.2), spot.call(12.6, GH, -4.2)], 16)
	if name != "":
		_board(f, base, name)
	# 성 위의 살림
	var out := {"men": [], "flags": [], "lamps": [], "works": made}
	if opt.get("props", true):
		var lan := []
		var bow := []
		var rock := []
		for s in [-1.0, 1.0]:
			var x := GW + 5.0
			while x < half - 6.0:
				if bs.all(func(b: float) -> bool: return absf(s * x - b) > 7.5):
					lan.append(spot.call(s * x, H, -0.9))
					if rng.randf() < 0.5:
						bow.append(spot.call(s * (x + 6.0), H, -2.6))
					rock.append(spot.call(s * (x + 3.0), H, -1.5, rng.randf() * TAU, rng.randf_range(0.8, 1.1)))
				x += 13.0
		put.call("lantern", lan, 17)
		if not bow.is_empty():
			put.call("ballista", bow, 18)
		put.call("rocks", rock, 19)
		for t in lan:
			out.lamps.append(base * (t.origin + Vector3(0, 2.4, 0.6)))
	# 깃발 자리: 성가퀴를 따라, 문루의 귀퉁이
	for s in [-1.0, 1.0]:
		var x := GW + (2.0 if opt.get("leaves", true) else 4.4)          # 벽 위에서 싸우는 성은 문루로 오르는 단을 비워 둔다
		while x < half - 2.0:
			out.flags.append(base * Vector3(s * x + rng.randf_range(-0.8, 0.8), H, -1.15))
			x += 9.0
		out.flags.append(base * Vector3(s * 9.4, GH, 1.75))
		out.flags.append(base * Vector3(s * 5.4, GH, 1.75))
	# 군사: 성가퀴 뒤에 드문드문(문 위에는 더 많이)
	var men: int = opt.get("men", 0)
	if men > 0:
		var at := [[], []]
		for i in men:
			var on_gate := i < men / 4
			var x := rng.randf_range(-GW + 1.5, GW - 1.5) if on_gate else rng.randf_range(GW + 1.0, minf(half - 4.0, 74.0)) * (1.0 if i % 2 == 0 else -1.0)
			var y := GH if on_gate else H
			var z := 1.25 if on_gate else -1.25
			for b in bs:
				if absf(x - b) < 5.4:
					y = H + 1.0
					z = 2.9
			at[0 if i % 3 != 0 else 1].append(base * spot.call(x, y, z + rng.randf_range(-0.2, 0.2), rng.randf_range(-0.25, 0.25)))
		for k in 2:
			if not at[k].is_empty():
				out.men.append(crew(f, [3, 0][k], at[k], team, k))
	return out


## 성의 휘장과 문 좌우의 깃발 천을 다른 군대의 색으로 바꾼다(빼앗은 성). city = raise가 돌려준 것
static func hang(city: Dictionary, color: Color) -> void:
	for mi in city.get("works", []):
		var mm: MultiMesh = mi.multimesh
		for i in mm.instance_count:
			mm.set_instance_custom_data(i, Color(color.r, color.g, color.b, mm.get_instance_custom_data(i).a))


## 성안의 거리: 문에서 곧게 뻗은 큰길, 길을 바라보고 늘어선 집, 줄지은 골목, 높은 대 위의 관아.
## in_ = 집이 설 자리(base의 x, z), hall = 관아의 자리, hs = 관아의 크기, hole = 비워 둘 자리(명물)
static func streets(f: Node3D, base: Transform3D, team: Color, rng: RandomNumberGenerator, in_: Rect2, hall: Vector3, hs := 1.0, hole := Rect2()) -> void:
	var lots := [[], [], []]
	# 성을 치고 지키는 싸움터면 흙일하는 자리(earthwork.gd의 PIT · EXIT)에는 집을 짓지 않는다: 일꾼이 지붕 밑에서 파고 있었다(1/1)
	var digs: Array = Bulwark.DIGS if Bulwark.on else []
	var free := func(x: float, z: float, r: float) -> bool:
		var g := base * Vector3(x, 0.0, z)
		for q in digs:
			if Vector2(g.x, g.z).distance_to(q) < 7.5:
				return false
		return in_.grow(-r * 0.5).has_point(Vector2(x, z)) and not (absf(x - hall.x) < 19.0 * hs and absf(z - hall.z - 2.0 * hs) < 15.0 * hs) and not hole.grow(2.0).has_point(Vector2(x, z))
	# 큰길가: 길을 바라보는 집
	var z := in_.end.y - 5.0
	while z > in_.position.y + 4.0:
		for s in [-1.0, 1.0]:
			var x: float = s * rng.randf_range(9.6, 10.6)
			if free.call(x, z, 4.0):
				lots[[0, 2, 0, 1][rng.randi() % 4]].append(base * Transform3D(Basis(Vector3.UP, -s * PI * 0.5 + rng.randf_range(-0.04, 0.04)).scaled(Vector3.ONE * rng.randf_range(1.0, 1.12)), Vector3(x, 0, z)))
		z -= rng.randf_range(7.4, 8.6)
	# 골목: 남쪽을 바라보는 집이 줄지어 섰다
	z = in_.end.y - 4.0
	while z > in_.position.y + 3.0:
		var x := in_.position.x + rng.randf_range(2.0, 6.0)
		while x < in_.end.x - 2.0:
			if absf(x) > 17.0 and rng.randf() < 0.86 and free.call(x, z, 4.0):
				var u := rng.randf()
				lots[0 if u < 0.42 else (1 if u < 0.80 else 2)].append(base * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.07, 0.07) + (PI if rng.randf() < 0.16 else 0.0)).scaled(Vector3.ONE * rng.randf_range(0.95, 1.2)), Vector3(x, 0, z + rng.randf_range(-0.9, 0.9))))
			x += rng.randf_range(7.6, 10.4)
		z -= rng.randf_range(8.4, 10.0)
	for k in 3:
		if not lots[k].is_empty():
			Works.many(f, piece("home%d" % k), lots[k], team, 21 + k).add_to_group("homes")
	Works.many(f, piece("hall"), [base * Transform3D(Basis().scaled(Vector3.ONE * hs), hall)], team, 24)


## 싸우지 않고 서 있는 군사(MultiMesh). kind = 병종
static func crew(f: Node, kind: int, at: Array, team: Color, sd := 0) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = Mannequin.crowd_mesh(kind, true)
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
		mm.set_instance_custom_data(i, Color(0, 0, fposmod(0.17 + sd * 0.29 + i * 0.618, 1.0), 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m: ShaderMaterial = Mannequin.crowd_material(kind)
	m.set_shader_parameter("han_col", team)
	mi.material_override = m
	f.add_child(mi)
	return mi


## 문 위의 현판: 검은 옻칠에 금빛 글자. 옛 법대로 오른쪽에서 왼쪽으로 읽는다
static func _board(f: Node, base: Transform3D, name: String) -> void:
	var n := name.length()
	var wide := 1.72 * n + 0.9
	var y := 7.62
	var z := 2.6 + 1.25 * (1.0 - (y + 0.9) / GH) + 0.10
	var w := Works.new()
	w.ink(Works.BLACK.lightened(0.02), Works.LACQUER)
	w.box(Vector3(0, y, z), Vector3(wide, 1.96, 0.16))
	w.ink(Works.BRONZE, Works.GILT)
	for q in [[Vector3(-wide * 0.5, y + 1.92, z + 0.06), Vector3(wide * 0.5, y + 1.92, z + 0.06)], [Vector3(-wide * 0.5, y + 0.04, z + 0.06), Vector3(wide * 0.5, y + 0.04, z + 0.06)]]:
		w.beam(q[0], q[1], 0.16, 0.14)
	for s in [-1.0, 1.0]:
		w.beam(Vector3(s * wide * 0.5, y, z + 0.06), Vector3(s * wide * 0.5, y + 1.96, z + 0.06), 0.16, 0.14)
	Works.alone(f, w.mesh(), base)
	for i in n:
		var m := StandardMaterial3D.new()
		m.albedo_texture = Banner.glyph(f, name[i])
		m.albedo_color = Color(0.86, 0.68, 0.36)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.42
		m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		m.roughness = 1.0
		var q := QuadMesh.new()
		q.size = Vector2(1.74, 1.74)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = m
		mi.transform = base * Transform3D(Basis(), Vector3(((n - 1) * 0.5 - i) * 1.72, y + 0.98, z + 0.10))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.add_child(mi)
