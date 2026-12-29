extends RefCounted
## 군영(軍營): 졸병의 막사 · 장수의 장막 · 대장의 장막 · 목책과 원문(轅門) · 망루 · 건고 · 병장기 · 화덕 · 수레.
## 모두 works.gd로 짓는다(그림 파일 없음). 물건마다 앞은 +z, 바닥은 y = 0. 한 번 지은 모양은 되쓴다(piece).
## 『사기』 「항우본기」: "項羽召見諸侯將，入轅門，無不膝行而前" · "項王則夜起，飲帳中"

const Works = preload("res://src/render/works.gd")
const Mannequin = preload("res://src/render/mannequin.gd")

## 진 하나를 벌여 놓는다: Camp.new(싸움터, 편 색, 틀) → put(…) · fence(…) → raise()
var field
var team := Color.WHITE
var base := Transform3D.IDENTITY         # 진의 가운데와 앞(+z)
var height := Callable()                 # 땅 높이(x, z)
var lots := {}                           # 모양 → [자리…]
var tents: Array = []                    # 막사와 장막의 자리(불태울 때 · 깃발이 비켜 설 때) [Vector3]
var hearths: Array = []                  # 불을 피울 화덕
var lamps: Array = []                    # 밤에 불을 붙일 횃대
var posts: Array = []                    # 파수꾼 [Transform3D]
var horses: Array = []                   # 매어 둔 말 [Transform3D]

## 막사 한 채의 길이 · 너비의 반 · 용마루 높이
const TL := 4.4
const TW := 1.9
const TH := 2.4

static var _made := {}


## 모양 하나(한 번만 짓는다)
static func piece(id: String) -> ArrayMesh:
	if not _made.has(id):
		var w := Works.new()
		match id:
			"tent0", "tent1", "tent2":
				_tent(w, int(id.right(1)), true)
			"tent_far":
				_tent(w, 0, false)
			"officer":
				_officer(w)
			"pavilion":
				_pavilion(w)
			"drum":
				_drum(w)
			"rack":
				_rack(w)
			"fire":
				_hearth(w)
			"cart":
				_cart(w, 0.0, true)
			"cart_up":
				_cart(w, -0.95, false)
			"cart_go":
				_cart(w, 0.015, true)          # 사람이 끌채를 들고 끄는 수레
			"stores":
				_stores(w)
			"wood":
				_firewood(w)
			"stakes0", "stakes1", "stakes2":
				_stakes(w, int(id.right(1)))
			"gate":
				_gate(w)
			"cheval":
				_cheval(w)
			"tower":
				_tower(w)
			"torch":
				_torch(w)
			"pot":
				_pot(w)
			"jar":
				w.jar(Vector3.ZERO, 1.05)
			"wheel":
				_wheel(w, Vector3.ZERO, 0.72, Basis(Vector3.BACK, PI * 0.5))
			"logs":
				_bonfire(w)
			"hitch":
				_hitch(w)
			"stage":
				_stage(w)
			"boat":
				_boat(w)
			"bridge":
				_bridge(w)
		_made[id] = w.mesh()
	return _made[id]


# ---------- 막사 ----------
## 천의 자리: f 0 오른쪽(+x) · 1 왼쪽, s 0 앞 … 1 뒤, t 0 용마루 … 1 밑단. lift = 천 위로 띄운 만큼, up = 옆을 들어 올린 막사
static func _skin(f: int, s: float, t: float, lift := 0.0, up := false) -> Vector3:
	var sg := 1.0 if f == 0 else -1.0
	var z := lerpf(TL * 0.5 + 0.32, -TL * 0.5 - 0.14, s)
	var ridge := TH - 0.13 * sin(PI * s)
	var pegs := 0.5 - 0.5 * cos(TAU * s * 4.0)
	var x := 0.02 + (TW - 0.02) * pow(t, 0.92)
	var y := lerpf(ridge, 0.03, t) - 0.15 * sin(PI * t) * (0.5 + 0.5 * sin(PI * s))
	if up and f == 0:
		# 볕이 드는 쪽 자락을 장대 둘로 받쳐 올렸다
		x = 0.02 + 2.75 * t
		y = lerpf(ridge, 1.42 - 0.10 * sin(PI * s), t) - 0.17 * sin(PI * t)
	else:
		x -= 0.13 * pegs * t * t * t
		y += 0.12 * pegs * t * t * t
	y -= 0.022 * sin(s * 29.0 + t * 6.0 + f * 2.0) * sin(PI * t)
	return Vector3(sg * (x + lift * 0.76), y + lift * 0.64, z)


static func _tent(w: Works, kind: int, fine: bool) -> void:
	var up := kind == 2
	var nj := 6 if fine else 3
	var ni := 12 if fine else 4
	for f in 2:
		var g := []
		for j in nj + 1:
			var row := []
			for i in ni + 1:
				var s := float(i) / ni
				row.append(_skin(f, s if f == 0 else 1.0 - s, float(j) / nj, 0.0, up))
			g.append(row)
		w.ink(Works.HEMP if f == 0 else Works.HEMP.darkened(0.04), Works.CANVAS, 0.0, 0.015)
		w.sheet(g, "height", 0.0, [0.0, 0.5, 1.0, 1.0, 1.0, 0.7, 0.0] if fine else [])
		# 용마루를 덮은 편 색의 띠와 가장자리
		var b := []
		for j in 3:
			var row := []
			for i in ni + 1:
				var s := float(i) / ni
				var t := 0.115 * j + (0.022 * (0.5 - 0.5 * cos(TAU * s * 9.0)) if j == 2 and fine else 0.0)
				row.append(_skin(f, s if f == 0 else 1.0 - s, t, 0.02, up))
			b.append(row)
		w.ink(Works.TEAM.darkened(0.05), Works.CLOTH, 1.0)
		w.sheet(b, "down")
	# 앞뒤의 막음천
	var s0 := 0.32 / (TL + 0.46)
	var s1 := 1.0 - 0.14 / (TL + 0.46)
	var edge := func(t: float, f: int, s: float) -> Vector3:
		var q := _skin(f, s, t, -0.03, false)
		return Vector3(q.x, q.y, TL * 0.5 if s < 0.5 else -TL * 0.5)
	w.ink(Works.HEMP.darkened(0.10), Works.CANVAS, 0.0, 0.02)
	_flap(w, edge.bind(0, s1), edge.bind(1, s1), Vector3.FORWARD, nj, 8 if fine else 3, 0.05, 3.0)
	var mid := func(t: float) -> Vector3:
		return Vector3(0.03, lerpf(TH - 0.12, 0.03, t), TL * 0.5 + 0.02)
	if kind == 1:
		_flap(w, edge.bind(1, s0), mid, Vector3.BACK, nj, 5, 0.05, 2.0)
		_flap(w, func(t: float) -> Vector3: return Vector3(-0.06, lerpf(TH - 0.12, 0.03, t), TL * 0.5 - 0.01), edge.bind(0, s0), Vector3.BACK, nj, 5, 0.05, 2.0)
		# 여민 끈 셋
		w.ink(Works.CORD.darkened(0.25), Works.ROPE)
		for y in [0.55, 1.05, 1.5]:
			w.rope([Vector3(-0.11, y, TL * 0.5 + 0.06), Vector3(0.0, y - 0.03, TL * 0.5 + 0.09), Vector3(0.10, y, TL * 0.5 + 0.06)], 0.016, 3)
	else:
		# 한 자락은 치고 한 자락은 걷어 묶었다
		_flap(w, edge.bind(1, s0), mid, Vector3.BACK, nj, 6 if fine else 2, 0.05, 2.0)
		var inner := func(t: float) -> Vector3:
			var q: Vector3 = edge.call(t, 0, s0)
			var k := smoothstep(0.03, 0.62, t)
			return Vector3(lerpf(0.05, q.x * (0.90 - 0.10 * smoothstep(0.62, 1.0, t)), k), q.y, q.z + 0.03 + 0.05 * k)
		_flap(w, inner, edge.bind(0, s0), Vector3.BACK, nj, 6 if fine else 2, 0.07, 3.0)
	# 기둥 · 용마루 대 · 편 색의 오리
	w.ink(Works.LOG, Works.BARK)
	w.pole(Vector3(0, 0, TL * 0.5 - 0.02), Vector3(0, TH + 0.34, TL * 0.5 - 0.02), 0.052, 0.04, 6 if fine else 4)
	w.pole(Vector3(0, 0, -TL * 0.5 + 0.02), Vector3(0, TH + 0.22, -TL * 0.5 + 0.02), 0.052, 0.04, 5 if fine else 4)
	w.pole(Vector3(0, TH - 0.10, -TL * 0.5 - 0.32), Vector3(0, TH - 0.04, TL * 0.5 + 0.52), 0.045, 0.04, 5 if fine else 4)
	w.ink(Works.TEAM, Works.CLOTH, 1.0, 0.07)
	var a := Vector3(0.0, TH + 0.32, TL * 0.5 - 0.02)
	w.sheet([[a, a + Vector3(0.28, -0.02, 0.05), a + Vector3(0.62, -0.11, 0.02)], [a - Vector3(0, 0.17, 0), a + Vector3(0.28, -0.17, 0.05), a + Vector3(0.62, -0.16, 0.02)]], "unit", 0.0, [1.0, 1.0])
	if not fine:
		return
	# 줄과 말뚝
	for f in 2:
		if up and f == 0:
			continue
		for i in 5:
			var q := _skin(f, float(i) / 4.0, 1.0, 0.0, up)
			var out := Vector3(signf(q.x) * 0.24, 0, 0)
			w.ink(Works.CORD, Works.ROPE)
			w.rope([q + Vector3(0, 0.03, 0), q + out + Vector3(0, 0.02, 0)], 0.013, 3)
			w.ink(Works.SAWN, Works.WOOD)
			w.pole(q + out - Vector3(0, 0.1, 0), q + out * 1.25 + Vector3(0, 0.15, 0), 0.028, 0.022, 4)
	for sz in [1.0, -1.0]:
		for sx in [-1.0, 1.0]:
			var p0 := Vector3(0, TH - 0.02, sz * (TL * 0.5 + 0.1))
			var p1 := Vector3(sx * 1.25, 0.04, sz * (TL * 0.5 + 1.75))
			w.ink(Works.CORD, Works.ROPE)
			w.rope(Works.hang(p0, p1, 0.05, 3), 0.014, 3)
			w.ink(Works.SAWN, Works.WOOD)
			w.pole(p1 - Vector3(0, 0.1, 0), p1 + Vector3(sx * 0.04, 0.16, sz * 0.05), 0.03, 0.024, 4)
	# 안: 짚자리와 이부자리
	w.ink(Works.REEDY.darkened(0.12), Works.STRAW)
	w.box(Vector3(0.0, 0.0, 0.0), Vector3(TW * 1.72, 0.07, TL * 0.94))
	for k in 3:
		var x := -1.05 + 0.78 * k
		w.ink([Works.HEMP_D, Works.MUD_D, Works.HEMP_D.darkened(0.2)][k], Works.CANVAS)
		w.pole(Vector3(x - 0.28, 0.21, -1.35 + 0.1 * k), Vector3(x + 0.28, 0.21, -1.38 + 0.1 * k), 0.15, 0.15, 7)
	if up:
		w.ink(Works.LOG, Works.BARK)
		for s in [0.14, 0.86]:
			var q := _skin(0, s, 1.0, 0.0, true)
			w.pole(Vector3(q.x - 0.03, 0, q.z), q + Vector3(0, 0.18, 0), 0.04, 0.032, 5)
			var peg := Vector3(q.x + 1.15, 0.03, q.z + (0.5 if s < 0.5 else -0.5))
			w.ink(Works.CORD, Works.ROPE)
			w.rope([q + Vector3(0, 0.05, 0), peg], 0.013, 3)
			w.ink(Works.SAWN, Works.WOOD)
			w.pole(peg - Vector3(0, 0.1, 0), peg + Vector3(0.06, 0.15, 0), 0.03, 0.022, 4)
			w.ink(Works.LOG, Works.BARK)
		# 그늘 밑의 살림
		w.jar(Vector3(1.75, 0, -1.45), 0.72)
		w.jar(Vector3(2.15, 0, -0.95), 0.56, Works.CLAY.lightened(0.08))
		w.ink(Works.SAWN.darkened(0.1), Works.BOARDS)
		w.box(Vector3(1.85, 0, 0.75), Vector3(0.75, 0.42, 0.5))
		w.ink(Works.HEMP_D, Works.SACK)
		w.sack(Vector3(1.6, 0, 1.55), 0.4, 0.9)


## 막음천 한 폭: left · right = 위에서 아래로(t 0…1) 왼쪽과 오른쪽 가장자리(바깥에서 볼 때). 주름이 nm 쪽으로 접힌다
static func _flap(w: Works, left: Callable, right: Callable, nm: Vector3, rows: int, cols: int, amp: float, folds: float) -> void:
	var g := []
	for j in rows + 1:
		var t := float(j) / rows
		var a: Vector3 = left.call(t)
		var b: Vector3 = right.call(t)
		var row := []
		for i in cols + 1:
			var s := float(i) / cols
			row.append(a.lerp(b, s) + nm * amp * (0.25 + 0.75 * t) * sin(s * TAU * folds + 0.6))
		g.append(row)
	w.sheet(g, "height")


## 주름진 휘장: 바깥에서 볼 때 왼쪽 아래 a에서 오른쪽 아래 b까지, 높이 h
static func _curtain(w: Works, a: Vector3, b: Vector3, h: float, folds: int, amp := 0.05) -> void:
	var nm := (b - a).cross(Vector3.UP).normalized()
	var g := []
	var cols := folds * 4
	for t in [0.0, 0.5, 1.0]:
		var row := []
		for i in cols + 1:
			var s := float(i) / cols
			row.append(a.lerp(b, s) + Vector3(0, h * (1.0 - t), 0) + nm * amp * (0.45 + 0.55 * t) * sin(s * TAU * folds))
		g.append(row)
	w.sheet(g, "height", 0.0, [0.0, 0.4, 1.0])


## 양쪽으로 걷어 묶은 문의 휘장. x0 = 문설주(바깥), x1 = 문 가운데 쪽, 허리께에서 묶는다
static func _drape(w: Works, x0: float, x1: float, y0: float, h: float, z: float) -> void:
	var out := func(t: float) -> Vector3:
		return Vector3(x0, y0 + h * (1.0 - t), z)
	var into := func(t: float) -> Vector3:
		var k := smoothstep(0.0, 0.58, t)
		var x := lerpf(x1, lerpf(x1, x0, 0.80), k)
		return Vector3(lerpf(x, lerpf(x1, x0, 0.62), smoothstep(0.60, 1.0, t)), y0 + h * (1.0 - t), z)
	if x0 < x1:
		_flap(w, out, into, Vector3.BACK, 6, 9, 0.07, 3.0)
	else:
		_flap(w, into, out, Vector3.BACK, 6, 9, 0.07, 3.0)


# ---------- 장수의 장막 ----------
## 네모난 장막: 삼베 벽에 편 색의 지붕
static func _officer(w: Works) -> void:
	var W := 4.8
	var D := 4.2
	var H := 1.95
	var roof := {"over": 0.42, "lift": 0.10, "bow": 1.16, "pat": Works.CANVAS, "color": Works.HEMP, "eave": 0.0, "ribs": false, "nx": 10, "ny": 5, "wave": 0.02, "ridge": 0.0}
	w.ink(Works.HEMP.darkened(0.08), Works.CANVAS, 0.0, 0.02)
	_curtain(w, Vector3(W * 0.5, 0.02, D * 0.5), Vector3(W * 0.5, 0.02, -D * 0.5), H, 5)
	_curtain(w, Vector3(W * 0.5, 0.02, -D * 0.5), Vector3(-W * 0.5, 0.02, -D * 0.5), H, 5)
	_curtain(w, Vector3(-W * 0.5, 0.02, -D * 0.5), Vector3(-W * 0.5, 0.02, D * 0.5), H, 5)
	_curtain(w, Vector3(-W * 0.5, 0.02, D * 0.5), Vector3(-1.15, 0.02, D * 0.5), H, 2)
	_curtain(w, Vector3(1.15, 0.02, D * 0.5), Vector3(W * 0.5, 0.02, D * 0.5), H, 2)
	w.ink(Works.TEAM.darkened(0.12), Works.DRAPE, 1.0, 0.02)
	_drape(w, -1.18, 0.0, 0.02, H, D * 0.5 + 0.03)
	_drape(w, 1.18, 0.0, 0.02, H, D * 0.5 + 0.03)
	w.hip(Vector3(0, H, 0), W, D, 1.75, roof)
	w.valance(Vector3(0, H, 0), W, D, 0.52, roof)
	# 지붕 위의 편 색 덮개
	var cap := roof.duplicate()
	cap.merge({"color": Works.TEAM, "tint": 1.0, "over": 0.0, "pat": Works.CLOTH, "lift": 0.0}, true)
	w.hip(Vector3(0, H + 1.07, 0), 1.95, 1.72, 0.72, cap)
	_finial(w, Vector3(0, H + 1.72, 0), 0.8)
	w.ink(Works.LOG, Works.BARK)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var c := Vector3(sx * W * 0.5, 0, sz * D * 0.5)
			w.ink(Works.LOG, Works.BARK)
			w.pole(c, c + Vector3(0, H + 0.12, 0), 0.055, 0.045, 5)
			var e := Vector3(sx * (W * 0.5 + 0.42), H + 0.10, sz * (D * 0.5 + 0.42))
			var g := Vector3(sx * (W * 0.5 + 1.55), 0.03, sz * (D * 0.5 + 1.45))
			w.ink(Works.CORD, Works.ROPE)
			w.rope(Works.hang(e, g, 0.04, 3), 0.015, 3)
			w.ink(Works.SAWN, Works.WOOD)
			w.pole(g - Vector3(0, 0.1, 0), g + Vector3(sx * 0.05, 0.17, sz * 0.05), 0.032, 0.024, 4)
	_inside(w, D * 0.5 - 0.65, 2.3, H)


## 장막 안: 밤이면 등불이 비치는 바탕, 그 앞의 병풍 · 평상 · 상
static func _inside(w: Works, z: float, wide: float, h: float) -> void:
	w.ink(Works.BLACK, Works.GLOW)
	w.panel(Vector3(-wide * 0.5, 0.0, z), Vector3(wide * 0.5, 0.0, z), h)
	w.ink(Works.RED.darkened(0.25), Works.LACQUER)
	w.box(Vector3(0, 0.02, z + 0.24), Vector3(1.2, 0.36, 0.30))
	w.ink(Works.BLACK, Works.WOOD)
	for sx in [-1.0, 1.0]:
		w.pole(Vector3(sx * wide * 0.36, 0, z + 0.2), Vector3(sx * wide * 0.36, 1.05, z + 0.2), 0.022, 0.018, 4)
		w.ink(Works.BRONZE, Works.GILT)
		w.lathe(Vector3(sx * wide * 0.36, 1.05, z + 0.2), [Vector2(0.02, 0.0), Vector2(0.12, 0.05), Vector2(0.11, 0.08)], 6)
		w.ink(Works.BLACK, Works.WOOD)


## 꼭지: 청동 구슬 셋과 편 색의 술
static func _finial(w: Works, o: Vector3, s := 1.0) -> void:
	w.ink(Works.BRONZE, Works.GILT)
	var pr := []
	for q in [Vector2(0.09, 0.0), Vector2(0.15, 0.05), Vector2(0.07, 0.11), Vector2(0.13, 0.17), Vector2(0.165, 0.27), Vector2(0.13, 0.37), Vector2(0.05, 0.43), Vector2(0.0, 0.45)]:
		pr.append(q * s)
	w.lathe(o, pr, 7)


## 대장의 장막: 널마루 위 옻칠 기둥, 두 겹 지붕, 편 색의 드림과 술, 앞으로 친 차양
static func _pavilion(w: Works) -> void:
	var W := 7.4
	var D := 5.6
	var F := 0.30                    # 마루
	var H := 2.75
	var y := F + H
	w.ink(Works.SAWN.darkened(0.12), Works.BOARDS)
	w.box(Vector3.ZERO, Vector3(W + 1.3, F, D + 1.3))
	w.ink(Works.SAWN.darkened(0.22), Works.BOARDS)
	w.box(Vector3(0, 0, D * 0.5 + 0.86), Vector3(2.7, F * 0.5, 0.45))
	# 벽: 옆과 뒤는 삼베, 앞은 편 색의 휘장
	w.ink(Works.HEMP.darkened(0.10), Works.CANVAS, 0.0, 0.02)
	_curtain(w, Vector3(W * 0.5, F, D * 0.5), Vector3(W * 0.5, F, -D * 0.5), H, 8, 0.045)
	_curtain(w, Vector3(W * 0.5, F, -D * 0.5), Vector3(-W * 0.5, F, -D * 0.5), H, 10, 0.045)
	_curtain(w, Vector3(-W * 0.5, F, -D * 0.5), Vector3(-W * 0.5, F, D * 0.5), H, 8, 0.045)
	w.ink(Works.TEAM.darkened(0.14), Works.DRAPE, 1.0, 0.02)
	_curtain(w, Vector3(-W * 0.5, F, D * 0.5), Vector3(-1.45, F, D * 0.5), H, 5, 0.07)
	_curtain(w, Vector3(1.45, F, D * 0.5), Vector3(W * 0.5, F, D * 0.5), H, 5, 0.07)
	w.ink(Works.TEAM, Works.DRAPE, 1.0, 0.02)
	_drape(w, -1.45, 0.0, F, H, D * 0.5 + 0.05)
	_drape(w, 1.45, 0.0, F, H, D * 0.5 + 0.05)
	# 옻칠 기둥과 도리
	for x in [-W * 0.5, -1.48, 1.48, W * 0.5]:
		w.ink(Works.RED, Works.LACQUER)
		w.pole(Vector3(x, F, D * 0.5 + 0.10), Vector3(x, y, D * 0.5 + 0.10), 0.115, 0.10, 8)
		w.ink(Works.ROCK, Works.STONE)
		w.pole(Vector3(x, F - 0.02, D * 0.5 + 0.10), Vector3(x, F + 0.12, D * 0.5 + 0.10), 0.19, 0.15, 8)
	w.ink(Works.RED, Works.LACQUER)
	for x in [-W * 0.5, W * 0.5]:
		w.pole(Vector3(x, F, -D * 0.5 - 0.08), Vector3(x, y, -D * 0.5 - 0.08), 0.115, 0.10, 6)
	w.beam(Vector3(-W * 0.5 - 0.35, y - 0.06, D * 0.5 + 0.10), Vector3(W * 0.5 + 0.35, y - 0.06, D * 0.5 + 0.10), 0.16, 0.24)
	# 아래 지붕(삼베)과 드림
	var low := {"over": 1.0, "lift": 0.26, "bow": 1.22, "pat": Works.CANVAS, "color": Works.HEMP, "eave": 0.0, "ribs": false, "top": Vector2(4.5, 3.0), "nx": 14, "ny": 4, "wave": 0.015}
	w.hip(Vector3(0, y, 0), W, D, 1.25, low)
	w.valance(Vector3(0, y, 0), W, D, 0.62, low)
	_hip_cords(w, Vector3(0, y, 0), W, D, 1.25, low)
	# 위층: 살창과 편 색의 지붕
	var y2 := y + 1.22
	w.ink(Works.RED.darkened(0.1), Works.LATTICE)
	w.box(Vector3(0, y2, 0), Vector3(4.5, 0.55, 3.0))
	var up := {"over": 0.72, "lift": 0.26, "bow": 1.30, "pat": Works.CANVAS, "color": Works.TEAM, "tint": 1.0, "eave": 0.0, "ribs": false, "nx": 12, "ny": 5, "wave": 0.015}
	w.hip(Vector3(0, y2 + 0.55, 0), 4.5, 3.0, 1.55, up)
	w.valance(Vector3(0, y2 + 0.55, 0), 4.5, 3.0, 0.50, up)
	_hip_cords(w, Vector3(0, y2 + 0.55, 0), 4.5, 3.0, 1.55, up)
	var ry := y2 + 0.55 + 1.55
	var rx := 4.5 * 0.5 + 0.72 - (1.5 + 0.72) * 0.92
	w.ink(Works.RED.darkened(0.2), Works.LACQUER)
	w.pole(Vector3(-rx - 0.12, ry + 0.02, 0), Vector3(rx + 0.12, ry + 0.02, 0), 0.075, 0.075, 6)
	for sx in [-1.0, 1.0]:
		_finial(w, Vector3(sx * rx, ry, 0), 1.0)
	# 술
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			w.tassel(Vector3(sx * (W * 0.5 + 1.0), y + 0.24, sz * (D * 0.5 + 1.0)), 0.95, 0.09)
			w.tassel(Vector3(sx * (2.25 + 0.72), y2 + 0.80, sz * (1.5 + 0.72)), 0.75, 0.075)
	# 차양: 앞으로 친 편 색의 천과 장대 둘
	var z0 := D * 0.5 + 0.95
	var z1 := D * 0.5 + 3.5
	var g := []
	for j in 6:
		var t := j / 5.0
		var row := []
		for i in 9:
			var s := -1.0 + i / 4.0
			row.append(Vector3(s * lerpf(1.75, 2.05, t), lerpf(y - 0.05, 2.62, t) - 0.20 * sin(PI * t) - 0.10 * (1.0 - s * s) * t, lerpf(z0, z1, t)))
		g.append(row)
	w.ink(Works.TEAM.darkened(0.04), Works.CANVAS, 1.0, 0.03)
	w.sheet(g, "down", 0.0, [0.0, 0.6, 1.0, 1.0, 0.7, 0.3])
	var r0 := []
	var r1 := []
	for q in g[5]:
		r0.append(q)
		r1.append(q - Vector3(0, 0.50, 0))
	w.ink(Works.TEAM, Works.VALANCE, 1.0, 0.04)
	w.sheet([r0, r1], "unit", 0.0, [0.0, 1.0])
	for sx in [-1.0, 1.0]:
		var p := Vector3(sx * 2.05, 0, z1)
		w.ink(Works.RED, Works.LACQUER)
		w.pole(p, p + Vector3(0, 2.95, 0), 0.06, 0.05, 6)
		_finial(w, p + Vector3(0, 2.93, 0), 0.55)
		var peg := Vector3(sx * 3.3, 0.04, z1 + 1.35)
		w.ink(Works.CORD, Works.ROPE)
		w.rope(Works.hang(p + Vector3(0, 2.72, 0), peg, 0.05, 4), 0.016, 3)
		w.ink(Works.SAWN, Works.WOOD)
		w.pole(peg - Vector3(0, 0.1, 0), peg + Vector3(sx * 0.05, 0.18, 0.05), 0.034, 0.026, 4)
	# 네 귀를 당긴 줄
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var e := Vector3(sx * (W * 0.5 + 1.0), y + 0.24, sz * (D * 0.5 + 1.0))
			var peg := Vector3(sx * (W * 0.5 + 2.7), 0.04, sz * (D * 0.5 + 2.1))
			w.ink(Works.CORD, Works.ROPE)
			w.rope(Works.hang(e, peg, 0.05, 4), 0.017, 3)
			w.ink(Works.SAWN, Works.WOOD)
			w.pole(peg - Vector3(0, 0.1, 0), peg + Vector3(sx * 0.05, 0.18, sz * 0.05), 0.034, 0.026, 4)
	var keep: Transform3D = w.xf
	w.xf = keep * Transform3D(Basis(), Vector3(0, F, 0))
	_inside(w, D * 0.5 - 0.75, 2.9, H)
	w.xf = keep


## 천 지붕의 내림마루: 귀로 내려오는 굵은 끈
static func _hip_cords(w: Works, o: Vector3, W: float, D: float, h: float, opt: Dictionary) -> void:
	var over: float = opt.over
	var top: Vector2 = opt.get("top", Vector2.ZERO)
	var hx := W * 0.5 + over
	var hz := D * 0.5 + over
	var rx := top.x * 0.5 if top != Vector2.ZERO else maxf(hx - hz * 0.92, 0.0)
	var rz := top.y * 0.5
	w.ink(Works.TEAM.darkened(0.25), Works.CLOTH, 1.0)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var pts := []
			for j in 6:
				var t := j / 5.0
				pts.append(o + Vector3(sx * lerpf(rx, hx, t), h * pow(1.0 - t, float(opt.bow)) + float(opt.lift) * t * t + 0.02, sz * lerpf(rz, hz, t)))
			w.rope(pts, 0.045, 5)


# ---------- 북과 병장기 ----------
## 건고(建鼓): 기둥이 북통을 꿰고 섰다. 위에는 우산 같은 덮개와 술
static func _drum(w: Works) -> void:
	w.ink(Works.LOG_D, Works.WOOD)
	w.beam(Vector3(-0.95, 0.10, 0), Vector3(0.95, 0.10, 0), 0.20, 0.20)
	w.beam(Vector3(0, 0.12, -0.95), Vector3(0, 0.12, 0.95), 0.20, 0.20)
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		w.beam(d * 0.72 + Vector3(0, 0.18, 0), d * 0.05 + Vector3(0, 0.92, 0), 0.10, 0.10)
	w.ink(Works.RED, Works.LACQUER)
	w.pole(Vector3(0, 0.1, 0), Vector3(0, 3.62, 0), 0.075, 0.055, 7)
	var turn := Basis(Vector3.RIGHT, PI * 0.5)
	var o := Vector3(0, 1.78, 0)
	w.ink(Works.RED, Works.LACQUER)
	w.lathe(o, [Vector2(0.63, -0.52), Vector2(0.72, -0.34), Vector2(0.77, 0.0), Vector2(0.72, 0.34), Vector2(0.63, 0.52)], 18, turn)
	w.ink(Works.BLACK, Works.WOOD)
	for s in [-1.0, 1.0]:
		w.lathe(o, [Vector2(0.635, s * 0.53 - 0.06), Vector2(0.665, s * 0.53 - 0.03), Vector2(0.665, s * 0.53 + 0.03), Vector2(0.635, s * 0.53 + 0.05)], 18, turn)
		w.ink(Color(0.80, 0.70, 0.53), Works.HIDE)
		w.disc(o + Vector3(0, 0, s * 0.565), 0.62, Basis(Vector3.RIGHT, s * PI * 0.5), 18)
		w.ink(Works.BLACK, Works.WOOD)
	# 옆구리의 고리
	w.ink(Works.BRONZE, Works.GILT)
	for s in [-1.0, 1.0]:
		w.lathe(o + Vector3(s * 0.76, 0, 0), [Vector2(0.10, -0.03), Vector2(0.13, 0.0), Vector2(0.10, 0.03)], 8, Basis(Vector3.BACK, PI * 0.5))
	# 덮개
	w.ink(Works.TEAM, Works.CLOTH, 1.0, 0.0)
	w.lathe(Vector3(0, 2.98, 0), [Vector2(0.86, 0.0), Vector2(0.60, 0.17), Vector2(0.30, 0.34), Vector2(0.05, 0.50)], 14)
	var a0 := []
	var a1 := []
	for i in 15:
		var g := TAU * i / 14.0
		var q := Vector3(cos(g) * 0.87, 2.99, -sin(g) * 0.87)
		a0.append(q)
		a1.append(q - Vector3(0, 0.40, 0))
	w.ink(Works.TEAM.darkened(0.06), Works.VALANCE, 1.0, 0.03)
	w.sheet([a0, a1], "unit", 0.0, [0.0, 1.0])
	for i in 4:
		var g := TAU * (i + 0.5) / 4.0
		w.tassel(Vector3(cos(g) * 0.86, 2.98, sin(g) * 0.86), 0.62, 0.055)
	_finial(w, Vector3(0, 3.46, 0), 0.7)
	# 꼭대기의 꿩 깃
	w.ink(Works.HEMP.darkened(0.15), Works.WOOD, 0.0, 0.06)
	for i in 5:
		var g := -0.6 + 0.3 * i
		var tip := Vector3(sin(g) * 0.78, 4.70 - absf(g) * 0.42, 0.18 - 0.09 * i)
		w.sheet([[tip, tip + Vector3(0.05, -0.02, 0)], [Vector3(sin(g) * 0.34 - 0.03, 4.18, 0.06), Vector3(sin(g) * 0.34 + 0.06, 4.18, 0.06)], [Vector3(-0.02, 3.72, 0), Vector3(0.02, 3.72, 0)]], "unit", 0.0, [1.0, 0.6, 0.0])


## 병장기 시렁: 창 다섯과 방패 둘
static func _rack(w: Works) -> void:
	w.ink(Works.LOG, Works.BARK)
	for sx in [-1.0, 1.0]:
		w.pole(Vector3(sx * 1.25, 0, -0.42), Vector3(sx * 1.25, 1.50, 0.02), 0.05, 0.045, 6)
		w.pole(Vector3(sx * 1.25, 0, 0.46), Vector3(sx * 1.25, 1.50, 0.0), 0.05, 0.045, 6)
	w.pole(Vector3(-1.5, 1.42, 0.02), Vector3(1.5, 1.42, 0.02), 0.045, 0.045, 6)
	w.pole(Vector3(-1.42, 0.48, 0.30), Vector3(1.42, 0.48, 0.30), 0.04, 0.04, 5)
	for i in 6:
		var x := -1.02 + 0.41 * i
		var foot := Vector3(x + 0.05 * sin(i * 2.0), 0.0, 0.62)
		var head := Vector3(x - 0.04 * sin(i * 3.1), 2.72 + 0.12 * sin(i * 1.7), -0.36)
		w.ink(Works.LOG_D.lightened(0.05 * (i % 2)), Works.WOOD)
		w.pole(foot, head, 0.022, 0.018, 5)
		var d := (head - foot).normalized()
		# 버들잎 창날과 붉은 술
		w.ink(Works.BRONZE.lightened(0.08), Works.GILT)
		var side := Vector3.RIGHT
		var n := v_quad(head, d, side, 0.05, 0.30)
		w.sheet(n, "unit")
		w.ink(Works.TEAM, Works.CLOTH, 1.0, 0.02)
		w.lathe(head - d * 0.10, [Vector2(0.075, -0.05), Vector2(0.05, 0.05), Vector2(0.02, 0.10)], 5)
	for sx in [-0.62, 0.55]:
		w.ink(Works.TEAM.darkened(0.05), Works.SHIELD, 1.0)
		_shield(w, Vector3(sx, 0.52, 0.66), -0.42, 0.10 * signf(sx))
	return


static func v_quad(o: Vector3, d: Vector3, side: Vector3, hw: float, l: float) -> Array:
	return [[o + d * l - side * 0.004, o + d * l + side * 0.004], [o + d * l * 0.42 - side * hw, o + d * l * 0.42 + side * hw], [o - side * hw * 0.35, o + side * hw * 0.35]]


## 세워 둔 방패(한의 방패: 위아래가 두 번 굽은 모양)
static func _shield(w: Works, o: Vector3, lean: float, roll: float) -> void:
	var b := Basis(Vector3.RIGHT, lean) * Basis(Vector3.BACK, roll)
	var i0 := w.v.size()
	var nm := b * Vector3.BACK
	w.dot(o + b * Vector3(0, 0, 0.05), nm, Vector2.ZERO)
	var pts := []
	for q in [Vector2(0.0, 0.43), Vector2(0.07, 0.40), Vector2(0.16, 0.41), Vector2(0.25, 0.31), Vector2(0.23, 0.12), Vector2(0.255, -0.05), Vector2(0.27, -0.24), Vector2(0.22, -0.40), Vector2(0.0, -0.43)]:
		pts.append(q)
	for k in range(pts.size() - 2, 0, -1):
		pts.append(Vector2(-pts[k].x, pts[k].y))
	for q in pts:
		w.dot(o + b * Vector3(q.x, q.y, 0), nm, q)
	for k in pts.size():
		w.idx.append_array([i0, i0 + 1 + k, i0 + 1 + (k + 1) % pts.size()])


# ---------- 화덕 · 수레 · 짐 ----------
## 화덕: 돌을 두르고 장작을 엇걸고 세 발 장대에 초두(솥)를 매달았다. 둘레에 앉는 통나무
static func _hearth(w: Works) -> void:
	for i in 9:
		var g := TAU * i / 9.0
		w.ink(Works.ROCK.darkened(0.12 + 0.05 * (i % 3)), Works.SOIL)
		w.lathe(Vector3(cos(g) * 0.62, -0.04, sin(g) * 0.62), [Vector2(0.15, 0.0), Vector2(0.17, 0.10), Vector2(0.09, 0.21), Vector2(0.0, 0.24)], 6, Basis(Vector3.UP, g * 2.0).scaled(Vector3(1.0, 0.85 + 0.1 * (i % 3), 1.25)))
	w.ink(Works.BLACK, Works.CHAR)
	w.disc(Vector3(0, 0.03, 0), 0.60, Basis(), 9)
	for i in 6:
		var g := TAU * i / 6.0 + 0.3
		w.pole(Vector3(cos(g) * 0.55, 0.06, sin(g) * 0.55), Vector3(-cos(g) * 0.10, 0.32, -sin(g) * 0.10), 0.055, 0.04, 5)
	w.ink(Works.LOG, Works.BARK)
	for i in 3:
		var g := TAU * i / 3.0 + 0.5
		w.pole(Vector3(cos(g) * 1.02, 0, sin(g) * 1.02), Vector3(-cos(g) * 0.10, 2.05, -sin(g) * 0.10), 0.042, 0.032, 5)
	w.ink(Works.CORD.darkened(0.35), Works.ROPE)
	w.rope([Vector3(0, 1.88, 0), Vector3(0, 1.12, 0)], 0.018, 4)
	w.ink(Works.BLACK.lightened(0.05), Works.SACK)
	w.lathe(Vector3(0, 0.62, 0), [Vector2(0.0, 0.0), Vector2(0.20, 0.04), Vector2(0.31, 0.19), Vector2(0.30, 0.34), Vector2(0.25, 0.41), Vector2(0.29, 0.46)], 10)
	w.ink(Works.HEMP_D.darkened(0.15), Works.SACK)
	w.disc(Vector3(0, 1.02, 0), 0.25, Basis(), 9)
	w.ink(Works.BLACK, Works.ROPE)
	w.rope([Vector3(-0.27, 1.04, 0), Vector3(-0.17, 1.20, 0), Vector3(0, 1.26, 0), Vector3(0.17, 1.20, 0), Vector3(0.27, 1.04, 0)], 0.016, 4)
	# 앉는 통나무 둘
	w.ink(Works.LOG, Works.BARK)
	w.pole(Vector3(-1.75, 0.17, -0.75), Vector3(-1.55, 0.17, 0.85), 0.17, 0.16, 7)
	w.pole(Vector3(0.7, 0.16, -1.75), Vector3(-0.75, 0.16, -1.60), 0.16, 0.15, 7)
	w.jar(Vector3(1.55, 0, 0.75), 0.58)


## 수레바퀴: 테와 살 열둘
static func _wheel(w: Works, o: Vector3, r: float, turn := Basis()) -> void:
	var rim := []
	for i in 17:
		var g := TAU * i / 16.0
		rim.append(o + turn * Vector3(0, cos(g) * r, sin(g) * r))
	w.ink(Works.LOG_D, Works.WOOD)
	w.rope(rim, 0.055, 4)
	w.ink(Works.LOG, Works.WOOD)
	for i in 10:
		var g := TAU * i / 10.0
		w.beam(o + turn * Vector3(0, cos(g) * 0.10, sin(g) * 0.10), o + turn * Vector3(0, cos(g) * r * 0.97, sin(g) * r * 0.97), 0.034, 0.05)
	w.ink(Works.LOG_D.darkened(0.2), Works.WOOD)
	w.lathe(o, [Vector2(0.05, -0.18), Vector2(0.10, -0.15), Vector2(0.13, 0.0), Vector2(0.10, 0.15), Vector2(0.05, 0.18)], 8, turn * Basis(Vector3.BACK, PI * 0.5))


## 소 수레: 바퀴 둘, 널 바닥과 난간, 끌채 둘. tip = 끌채가 들린 각(라디안, 음수면 하늘로), load = 곡식 자루
static func _cart(w: Works, tip: float, load: bool) -> void:
	var keep: Transform3D = w.xf
	var ax := Vector3(0, 0.74, 0)
	for sx in [-1.0, 1.0]:
		_wheel(w, Vector3(sx * 0.93, 0.74, 0), 0.72)
	w.ink(Works.LOG_D, Works.WOOD)
	w.pole(Vector3(-1.06, 0.74, 0), Vector3(1.06, 0.74, 0), 0.055, 0.055, 6)
	var lean := tip if tip != 0.0 else 0.13
	w.xf = keep * Transform3D(Basis(Vector3.RIGHT, lean), ax)
	w.ink(Works.SAWN.darkened(0.18), Works.BOARDS)
	w.box(Vector3(0, 0.10, -0.1), Vector3(1.45, 0.08, 2.3))
	w.ink(Works.LOG, Works.WOOD)
	for sx in [-1.0, 1.0]:
		w.beam(Vector3(sx * 0.66, 0.06, -1.3), Vector3(sx * 0.52, 0.02, 3.05), 0.085, 0.10)
		for z in [-1.18, -0.42, 0.34, 0.98]:
			w.beam(Vector3(sx * 0.70, 0.16, z), Vector3(sx * 0.76, 0.66, z), 0.05, 0.05)
		w.beam(Vector3(sx * 0.75, 0.62, -1.24), Vector3(sx * 0.75, 0.62, 1.04), 0.055, 0.06)
		w.beam(Vector3(sx * 0.73, 0.40, -1.24), Vector3(sx * 0.73, 0.40, 1.04), 0.04, 0.05)
	# 멍에
	w.beam(Vector3(-0.72, 0.09, 2.95), Vector3(0.72, 0.09, 2.95), 0.08, 0.08)
	if load:
		for k in 3:
			for q in 2:
				w.ink([Works.HEMP_D, Works.HEMP, Works.HEMP_D.darkened(0.08)][(k + q) % 3], Works.SACK)
				w.sack(Vector3(-0.04 + 0.05 * q, 0.14 + 0.32 * q, -0.85 + 0.62 * k + 0.28 * q), 0.06 * (k - 1), 1.12)
		w.ink(Works.CORD, Works.ROPE)
		for z in [-0.6, 0.45]:
			w.rope([Vector3(-0.76, 0.6, z), Vector3(-0.45, 0.86, z), Vector3(0, 0.90, z), Vector3(0.45, 0.86, z), Vector3(0.76, 0.6, z)], 0.02, 4)
	w.xf = keep


## 쌓아 둔 짐: 곡식 자루 · 항아리 · 광주리 · 궤짝
static func _stores(w: Works) -> void:
	for k in 9:
		var lay := 0 if k < 4 else (1 if k < 7 else 2)
		var n: int = k if lay == 0 else (k - 4 if lay == 1 else k - 7)
		w.ink([Works.HEMP_D, Works.HEMP.darkened(0.05), Works.HEMP_D.darkened(0.10)][k % 3], Works.SACK)
		w.sack(Vector3(-0.9 + 0.56 * n + 0.28 * lay, 0.31 * lay, -0.35 + 0.05 * sin(k * 2.3)), PI * 0.5 + 0.10 * sin(k * 1.9), 1.0)
	w.jar(Vector3(1.75, 0, -0.35), 1.0)
	w.jar(Vector3(2.35, 0, 0.12), 0.82, Works.CLAY.lightened(0.07))
	w.jar(Vector3(1.62, 0, 0.42), 0.66, Works.CLAY.darkened(0.12))
	w.ink(Works.REEDY, Works.WICKER)
	w.lathe(Vector3(-0.75, 0, 0.78), [Vector2(0.26, 0.0), Vector2(0.36, 0.20), Vector2(0.38, 0.40), Vector2(0.35, 0.40), Vector2(0.32, 0.30)], 10)
	w.ink(Works.HEMP.lightened(0.15), Works.SACK)
	w.lathe(Vector3(-0.75, 0.26, 0.78), [Vector2(0.34, 0.0), Vector2(0.20, 0.17), Vector2(0.0, 0.22)], 9)
	w.ink(Works.SAWN.darkened(0.1), Works.BOARDS)
	w.box(Vector3(0.45, 0, 0.72), Vector3(0.95, 0.5, 0.58), Basis(Vector3.UP, 0.15))
	w.ink(Works.LOG_D, Works.WOOD)
	w.box(Vector3(0.45, 0.5, 0.72), Vector3(1.02, 0.07, 0.65), Basis(Vector3.UP, 0.15))


static func _firewood(w: Works) -> void:
	var k := 0
	for lay in 5:
		var n := 7 - lay
		for i in n:
			var x := (i - (n - 1) * 0.5) * 0.235
			var y := 0.11 + lay * 0.20
			w.ink([Works.LOG, Works.LOG_D, Works.LOG.lightened(0.06)][k % 3], Works.BARK)
			var o := 0.06 * sin(k * 2.7)
			w.pole(Vector3(x, y, 0.62 + o), Vector3(x + 0.02 * sin(k * 1.3), y, -0.62 + o), 0.115, 0.105, 6)
			w.ink(Works.SAWN, Works.RINGS)
			w.disc(Vector3(x, y, 0.625 + o), 0.112, Basis(Vector3.RIGHT, PI * 0.5), 6)
			k += 1
	w.ink(Works.LOG, Works.BARK)
	for sx in [-1.0, 1.0]:
		w.pole(Vector3(sx * 0.98, 0, 0.0), Vector3(sx * 0.98, 1.15, 0.0), 0.05, 0.045, 5)


# ---------- 목책 ----------
## 목책 한 토막(x로 2.4m): 끝을 깎은 통나무를 묶고, 밑에 흙을 돋우고 밖(+z)으로 얕은 도랑
const SEG := 2.4

static func _stakes(w: Works, kind: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 51 + kind * 7
	var n := 8
	for i in n:
		var x := -SEG * 0.5 + SEG * (i + 0.5) / n + rng.randf_range(-0.02, 0.02)
		var h := rng.randf_range(2.35, 2.78)
		var r := rng.randf_range(0.128, 0.150)
		var shade := rng.randf_range(-0.05, 0.09)
		w.ink(Works.LOG.lightened(shade) if shade > 0.0 else Works.LOG.darkened(-shade), Works.BARK)
		w.pole(Vector3(x, -0.25, rng.randf_range(-0.03, 0.03)), Vector3(x + rng.randf_range(-0.05, 0.05), h, rng.randf_range(-0.05, 0.05)), r, r * 0.90, 7, 0.42)
	# 띠장 둘과 칡끈
	w.ink(Works.LOG_D, Works.BARK)
	for y in [0.95, 1.92]:
		w.pole(Vector3(-SEG * 0.5 - 0.06, y + 0.02, -0.20), Vector3(SEG * 0.5 + 0.06, y - 0.02, -0.20), 0.062, 0.058, 5)
	w.ink(Works.CORD.darkened(0.12), Works.ROPE)
	for i in range(0, n, 2):
		var x := -SEG * 0.5 + SEG * (i + 0.5) / n
		for y in [0.95, 1.92]:
			var l := []
			for k in 6:
				var g := TAU * k / 5.0
				l.append(Vector3(x + 0.06 * sin(g * 0.5), y + 0.02 * cos(g), -0.06) + Vector3(0, 0.075 * cos(g), 0.0) + Vector3(0, 0, 0.235 * sin(g)))
			w.rope(l, 0.022, 3)
	# 흙 둔덕
	w.ink(Works.MUD_D, Works.SOIL)
	var g := []
	for q in [[-0.95, -0.05], [-0.50, 0.30], [-0.12, 0.44], [0.16, 0.42], [0.62, 0.20], [1.15, -0.06]]:
		var row := []
		for i in 5:
			var x := -SEG * 0.5 + SEG * i / 4.0
			var k := 0.0 if i == 0 or i == 4 else 0.05 * sin(i * 2.3 + kind * 1.7 + q[0] * 3.0)
			row.append(Vector3(x, float(q[1]) + (k if q[1] > 0.0 else 0.0), float(q[0]) + k))
		g.append(row)
	w.sheet(g, "down")


## 원문(轅門): 높은 기둥 둘과 들보, 끌채를 하늘로 세운 수레 둘이 문설주가 된다
static func _gate(w: Works) -> void:
	for sx in [-1.0, 1.0]:
		w.ink(Works.LOG_D, Works.BARK)
		w.pole(Vector3(sx * 3.15, -0.2, 0), Vector3(sx * 3.10, 5.9, 0), 0.24, 0.19, 9)
		w.ink(Works.TEAM, Works.CLOTH, 1.0)
		w.pole(Vector3(sx * 3.145, 4.35, 0), Vector3(sx * 3.12, 4.75, 0), 0.235, 0.232, 9)
		w.ink(Works.CORD.darkened(0.1), Works.ROPE)
		for y in [4.95, 5.05, 5.15, 5.25]:
			w.pole(Vector3(sx * 3.11, y, 0), Vector3(sx * 3.11, y + 0.075, 0), 0.245, 0.245, 8)
		# 버팀목
		w.ink(Works.LOG, Works.BARK)
		w.pole(Vector3(sx * 3.15, -0.1, -1.75), Vector3(sx * 3.12, 3.6, -0.12), 0.11, 0.09, 6)
		w.pole(Vector3(sx * 4.9, -0.1, -0.1), Vector3(sx * 3.2, 3.2, 0), 0.10, 0.085, 6)
		_finial(w, Vector3(sx * 3.10, 5.88, 0), 0.9)
	w.ink(Works.LOG_D, Works.BARK)
	w.pole(Vector3(-4.15, 5.10, 0.0), Vector3(4.15, 5.14, 0.0), 0.17, 0.16, 8)
	w.pole(Vector3(-3.6, 4.52, 0.0), Vector3(3.6, 4.50, 0.0), 0.10, 0.10, 7)
	w.ink(Works.LOG, Works.WOOD)
	for x in [-2.1, -1.05, 0.0, 1.05, 2.1]:
		w.beam(Vector3(x, 4.52, 0), Vector3(x, 5.10, 0), 0.10, 0.08)
	# 들보에 드리운 편 색의 천
	for q in [[-2.6, -1.5], [1.5, 2.6]]:
		var r := []
		for t in [0.0, 0.35, 0.7, 1.0]:
			var row := []
			for i in 5:
				var x := lerpf(q[0], q[1], i / 4.0)
				row.append(Vector3(x, 4.44 - 1.35 * t - (0.14 * absf(i - 2.0) / 2.0 if t == 1.0 else 0.0), 0.13 + 0.05 * sin(i * 1.9 + t * 3.0)))
			r.append(row)
		w.ink(Works.TEAM, Works.BANNER, 1.0, 0.09)
		w.sheet(r, "frame", 0.0, [0.0, 0.4, 0.8, 1.0])
	# 끌채를 세워 맞댄 수레 둘
	var keep: Transform3D = w.xf
	for sx in [-1.0, 1.0]:
		w.xf = keep * Transform3D(Basis(Vector3.UP, -sx * PI * 0.5), Vector3(sx * 5.0, 0.0, 0.85))
		_cart(w, -1.02, false)
	w.xf = keep
	# 문 위의 뿔 달린 소머리뼈 대신 청동 원판(방패꼴)
	w.ink(Works.BRONZE, Works.GILT)
	w.lathe(Vector3(0, 5.12, 0.17), [Vector2(0.34, 0.0), Vector2(0.36, 0.04), Vector2(0.30, 0.08), Vector2(0.12, 0.10), Vector2(0.10, 0.15), Vector2(0.0, 0.17)], 14, Basis(Vector3.RIGHT, PI * 0.5))


## 거마(拒馬): 통나무에 뾰족한 말뚝을 엇걸어 꿰었다(x로 2.8m)
static func _cheval(w: Works) -> void:
	w.ink(Works.LOG_D, Works.BARK)
	w.pole(Vector3(-1.45, 0.78, 0), Vector3(1.45, 0.78, 0), 0.115, 0.105, 7)
	for i in 6:
		var x := -1.2 + 0.48 * i
		w.ink(Works.LOG if i % 2 == 0 else Works.LOG.lightened(0.05), Works.BARK)
		var sg := 1.0 if i % 2 == 0 else -1.0
		w.pole(Vector3(x, -0.05, -sg * 0.72), Vector3(x + 0.03, 1.55, sg * 0.70), 0.062, 0.052, 6, 0.24)


# ---------- 망루 ----------
## 네 다리를 벌려 세우고 가새를 지른 망루. 널마루에 난간, 이엉 지붕, 사다리
static func _tower(w: Works) -> void:
	var H := 6.4
	var lo := 1.75
	var hi := 1.12
	var leg := func(sx: float, sz: float, y: float) -> Vector3:
		var k := lerpf(lo, hi, y / H)
		return Vector3(sx * k, y, sz * k)
	w.ink(Works.LOG, Works.BARK)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			w.pole(leg.call(sx, sz, -0.2), leg.call(sx, sz, H), 0.15, 0.115, 7)
	# 띳장과 가새
	var cs := [[-1.0, 1.0], [1.0, 1.0], [1.0, -1.0], [-1.0, -1.0]]
	for k in 4:
		var a: Array = cs[k]
		var b: Array = cs[(k + 1) % 4]
		for y in [0.55, 3.0, 5.5]:
			w.ink(Works.LOG_D, Works.BARK)
			w.pole(leg.call(a[0], a[1], y), leg.call(b[0], b[1], y), 0.075, 0.07, 5)
		w.ink(Works.LOG.lightened(0.04), Works.BARK)
		for q in [[0.6, 2.95], [3.05, 5.45]]:
			w.pole(leg.call(a[0], a[1], q[0]), leg.call(b[0], b[1], q[1]), 0.058, 0.055, 5)
			w.pole(leg.call(b[0], b[1], q[0]), leg.call(a[0], a[1], q[1]), 0.058, 0.055, 5)
	w.ink(Works.CORD, Works.ROPE)
	for c in cs:
		for y in [3.0, 5.5]:
			var q: Vector3 = leg.call(c[0], c[1], y)
			w.pole(q - Vector3(0, 0.12, 0), q + Vector3(0, 0.12, 0), 0.165, 0.165, 7)
	# 마루
	w.ink(Works.LOG_D, Works.BARK)
	for z in [-1.25, -0.42, 0.42, 1.25]:
		w.pole(Vector3(-1.85, H + 0.02, z), Vector3(1.85, H + 0.02, z), 0.085, 0.085, 5)
	w.ink(Works.SAWN.darkened(0.12), Works.BOARDS)
	w.box(Vector3(0, H + 0.10, 0), Vector3(3.5, 0.09, 3.5))
	# 난간: 기둥과 널벽(앞은 방패를 걸었다)
	for c in cs:
		w.ink(Works.LOG, Works.BARK)
		w.pole(Vector3(c[0] * 1.62, H + 0.1, c[1] * 1.62), Vector3(c[0] * 1.62, H + 2.75, c[1] * 1.62), 0.085, 0.075, 6)
	for k in 4:
		var a := Vector3(cs[k][0] * 1.62, H + 0.19, cs[k][1] * 1.62)
		var b := Vector3(cs[(k + 1) % 4][0] * 1.62, H + 0.19, cs[(k + 1) % 4][1] * 1.62)
		w.ink(Works.REEDY.darkened(0.10), Works.WICKER)
		w.panel(a, b, 0.92)
		w.ink(Works.LOG_D, Works.WOOD)
		w.beam(a + Vector3(0, 0.95, 0), b + Vector3(0, 0.95, 0), 0.10, 0.09)
	w.ink(Works.TEAM.darkened(0.05), Works.SHIELD, 1.0)
	for x in [-0.95, 0.0, 0.95]:
		_shield(w, Vector3(x, H + 0.62, 1.70), 0.0, 0.0)
	# 지붕
	w.hip(Vector3(0, H + 2.72, 0), 3.4, 3.4, 1.35, {"over": 0.55, "lift": 0.0, "bow": 1.06, "pat": Works.THATCH, "color": Works.REEDY, "ribs": false, "eave": 0.20, "ridge": 0.0, "nx": 8, "ny": 4})
	w.ink(Works.LOG_D, Works.BARK)
	w.pole(Vector3(0, H + 3.9, 0), Vector3(0, H + 4.75, 0), 0.06, 0.03, 5)
	w.ink(Works.TEAM, Works.CLOTH, 1.0, 0.10)
	var o := Vector3(0.02, H + 4.70, 0)
	w.sheet([[o, o + Vector3(0.5, -0.03, 0.06), o + Vector3(1.15, -0.16, 0.0)], [o - Vector3(0, 0.34, 0), o + Vector3(0.5, -0.33, 0.06), o + Vector3(1.15, -0.26, 0.0)]], "unit", 0.0, [1.0, 1.0])
	# 처마에 매단 북
	w.ink(Works.CORD, Works.ROPE)
	for q in [-0.2, 0.2]:
		w.rope([Vector3(1.0, H + 2.18, -0.9 + q), Vector3(1.0, H + 2.95, -0.9 + q * 0.4)], 0.022, 3)
	w.ink(Works.RED, Works.LACQUER)
	w.lathe(Vector3(1.0, H + 1.9, -0.9), [Vector2(0.27, -0.26), Vector2(0.34, 0.0), Vector2(0.27, 0.26)], 10, Basis(Vector3.RIGHT, PI * 0.5))
	w.ink(Color(0.80, 0.70, 0.53), Works.HIDE)
	w.disc(Vector3(1.0, H + 1.9, -0.63), 0.27, Basis(Vector3.RIGHT, PI * 0.5), 10, 2.2)
	# 사다리
	w.ink(Works.LOG, Works.BARK)
	var f0 := Vector3(0, 0, -2.75)
	var f1 := Vector3(0, H + 0.75, -1.55)
	for sx in [-0.27, 0.27]:
		w.pole(f0 + Vector3(sx, 0, 0), f1 + Vector3(sx, 0, 0), 0.05, 0.045, 5)
	for i in 15:
		var t := (i + 0.7) / 15.6
		var q := f0.lerp(f1, t)
		w.pole(q - Vector3(0.31, 0, 0), q + Vector3(0.31, 0, 0), 0.028, 0.028, 4)


## 횃대: 쇠바구니를 얹은 장대
static func _torch(w: Works) -> void:
	w.ink(Works.LOG_D, Works.BARK)
	w.pole(Vector3(0, -0.1, 0), Vector3(0, 1.9, 0), 0.05, 0.045, 6)
	for i in 3:
		var g := TAU * i / 3.0
		w.pole(Vector3(cos(g) * 0.42, 0, sin(g) * 0.42), Vector3(0, 0.85, 0), 0.03, 0.028, 4)
	w.ink(Works.BLACK, Works.CHAR)
	w.lathe(Vector3(0, 1.86, 0), [Vector2(0.05, 0.0), Vector2(0.16, 0.06), Vector2(0.22, 0.24), Vector2(0.20, 0.24), Vector2(0.14, 0.12)], 8)


## 세 발 솥(엎어 놓거나 굴릴 때)
static func _pot(w: Works) -> void:
	w.ink(Works.BLACK.lightened(0.05), Works.SACK)
	w.lathe(Vector3.ZERO, [Vector2(0.02, 0.0), Vector2(0.27, 0.05), Vector2(0.39, 0.20), Vector2(0.36, 0.36), Vector2(0.40, 0.42), Vector2(0.34, 0.41), Vector2(0.31, 0.30), Vector2(0.02, 0.10)], 10)
	for k in 3:
		var a := TAU * k / 3.0 + 0.4
		w.pole(Vector3(cos(a) * 0.24, 0.05, sin(a) * 0.24), Vector3(cos(a) * 0.34, -0.17, sin(a) * 0.34), 0.05, 0.035, 5)


## 화톳불 장작: 기대어 세운 통나무와 불 곁의 돌
static func _bonfire(w: Works) -> void:
	for k in 9:
		var a := TAU * k / 9.0 + 0.07 * sin(k * 5.0)
		w.ink(Works.LOG_D, Works.CHAR if k % 3 == 0 else Works.BARK)
		w.pole(Vector3(cos(a) * 1.15, -0.05, sin(a) * 1.15), Vector3(cos(a + 2.7) * 0.16, 1.55 + 0.22 * sin(k * 2.0), sin(a + 2.7) * 0.16), 0.13, 0.085, 6)
	w.ink(Works.ROCK, Works.STONE)
	for k in 12:
		var a := TAU * k / 12.0
		w.lathe(Vector3(cos(a) * 1.6, -0.03, sin(a) * 1.6), [Vector2(0.21, 0.0), Vector2(0.24, 0.10), Vector2(0.13, 0.22), Vector2(0.0, 0.25)], 6, Basis(Vector3.UP, k * 1.3).scaled(Vector3(1.0, 0.8 + 0.3 * sin(k * 3.0), 1.2)))


## 말 매는 가로대(x로 7m)와 구유
static func _hitch(w: Works) -> void:
	w.ink(Works.LOG, Works.BARK)
	for x in [-3.3, 0.0, 3.3]:
		w.pole(Vector3(x, -0.1, 0), Vector3(x, 1.25, 0), 0.07, 0.06, 6)
	w.pole(Vector3(-3.55, 1.08, 0), Vector3(3.55, 1.10, 0), 0.055, 0.05, 6)
	for x in [-1.7, 1.7]:
		w.ink(Works.SAWN.darkened(0.2), Works.BOARDS)
		w.box(Vector3(x, 0.22, -0.32), Vector3(2.3, 0.30, 0.44))
		w.ink(Works.REEDY.lightened(0.05), Works.STRAW)
		w.box(Vector3(x, 0.50, -0.32), Vector3(2.1, 0.09, 0.34))
		w.ink(Works.LOG_D, Works.BARK)
		for q in [-0.9, 0.9]:
			w.pole(Vector3(x + q, 0, -0.32), Vector3(x + q, 0.24, -0.32), 0.05, 0.05, 5)


# ---------- 강가 ----------
## 잔교: 물가에서 강 쪽(+z)으로 내민 널다리(너비 3m · 길이 5m, 마루 높이 0.55)
static func _stage(w: Works) -> void:
	w.ink(Works.LOG, Works.BARK)
	for z in [0.5, 2.6, 4.6]:
		for sx in [-1.0, 1.0]:
			w.pole(Vector3(sx * 1.38, -0.9, z), Vector3(sx * 1.38, 0.86 if z > 1.0 else 0.62, z), 0.11, 0.10, 6)
		w.pole(Vector3(-1.62, 0.36, z), Vector3(1.62, 0.36, z), 0.09, 0.09, 5)
	w.ink(Works.SAWN.darkened(0.16), Works.BOARDS)
	var i := 0
	for z in range(0, 12):
		var y := 0.45 + 0.012 * sin(z * 2.3)
		w.ink(Works.SAWN.darkened(0.10 + 0.05 * (z % 3)), Works.WOOD)
		w.box(Vector3(0.03 * sin(z * 1.7), y, 0.22 + z * 0.415), Vector3(3.1, 0.075, 0.385), Basis(Vector3.UP, 0.012 * sin(z * 3.1)))
		i += 1
	w.ink(Works.CORD, Works.ROPE)
	for sx in [-1.0, 1.0]:
		w.rope(Works.hang(Vector3(sx * 1.38, 0.78, 2.6), Vector3(sx * 1.38, 0.78, 4.6), 0.10, 5), 0.022, 4)


## 배다리: 나룻배 다섯을 물길 따라 나란히 매고 그 위에 널을 깔았다(z로 16m, 가운데가 강 한가운데)
static func _bridge(w: Works) -> void:
	var keep: Transform3D = w.xf
	for i in 5:
		w.xf = keep * Transform3D(Basis(Vector3.UP, 0.03 * sin(i * 2.3)), Vector3(0.15 * sin(i * 1.9), -0.14, -5.6 + i * 2.8))
		_boat(w)
	w.xf = keep
	w.ink(Works.LOG_D, Works.BARK)
	for x in [-0.95, 0.95]:
		w.pole(Vector3(x, 0.60, -7.9), Vector3(x, 0.60, 7.9), 0.085, 0.085, 5)
	for i in 38:
		w.ink(Works.SAWN.darkened(0.10 + 0.05 * (i % 3)), Works.WOOD)
		w.box(Vector3(0.03 * sin(i * 1.7), 0.68, -7.75 + i * 0.419), Vector3(2.75, 0.07, 0.385), Basis(Vector3.UP, 0.014 * sin(i * 3.1)))
	# 양 끝의 비스듬한 널과 난간 줄
	for sz in [-1.0, 1.0]:
		w.ink(Works.SAWN.darkened(0.16), Works.BOARDS)
		w.box(Vector3(0, 0.30, sz * 8.7), Vector3(2.75, 0.08, 2.1), Basis(Vector3.RIGHT, sz * 0.34))
	for sx in [-1.0, 1.0]:
		w.ink(Works.LOG, Works.BARK)
		var tops := []
		for i in 6:
			var q := Vector3(sx * 1.32, 0.6, -7.7 + i * 3.08)
			w.pole(q, q + Vector3(0, 0.95, 0), 0.042, 0.036, 5)
			tops.append(q + Vector3(0, 0.86, 0))
		w.ink(Works.CORD, Works.ROPE)
		for i in 5:
			w.rope(Works.hang(tops[i], tops[i + 1], 0.13, 5), 0.02, 3)


## 나룻배: 뱃머리와 고물이 들린 거룻배(x로 7m). 삿대 하나와 짐
static func _boat(w: Works) -> void:
	var L := 7.2
	var secs := 13
	var hull := func(u: float, k: float) -> Vector3:
		# u -1 … 1 배의 길이, k -1 … 1 한쪽 뱃전에서 바닥을 지나 다른 뱃전까지
		var fat := sqrt(maxf(0.0, 1.0 - pow(absf(u), 3.2)))
		var rise := 0.42 * pow(absf(u), 2.6)
		var a := absf(k)
		var y := rise + 0.62 * smoothstep(0.45, 1.0, a)
		return Vector3(u * L * 0.5, y, signf(k) * (0.22 + 0.62 * minf(a * 1.35, 1.0)) * fat * 1.12)
	for out in [true, false]:
		var g := []
		for j in 9:
			var k := -1.0 + j / 4.0
			var row := []
			for i in secs:
				var u := -1.0 + 2.0 * i / (secs - 1)
				var q: Vector3 = hull.call(u, k)
				if not out:
					q = q * Vector3(0.975, 1.0, 0.90) + Vector3(0, 0.07, 0)
				row.append(q)
			g.append(row)
		if not out:
			g.reverse()
		w.ink(Works.LOG if out else Works.SAWN.darkened(0.2), Works.BOARDS)
		w.sheet(g, "down")
	w.ink(Works.LOG_D, Works.WOOD)
	for sz in [-1.0, 1.0]:
		var pts := []
		for i in secs:
			pts.append((hull.call(-1.0 + 2.0 * i / (secs - 1), sz) as Vector3) + Vector3(0, 0.02, 0))
		w.rope(pts, 0.05, 4)
	w.ink(Works.SAWN, Works.WOOD)
	for x in [-1.9, 0.0, 1.9]:
		w.box(Vector3(x, 0.46, 0), Vector3(0.28, 0.06, 1.70))
	w.ink(Works.LOG, Works.BARK)
	w.pole(Vector3(-3.0, 0.62, 0.35), Vector3(2.7, 0.78, -0.42), 0.035, 0.03, 5)


# ---------- 벌여 놓기 ----------
func _init(f = null, color := Color.WHITE, at := Transform3D.IDENTITY, tall := Callable()) -> void:
	field = f
	team = color
	base = at
	height = tall


func _h(p: Vector3) -> float:
	return height.call(p.x, p.z) if height.is_valid() else (field.ground_at(p.x, p.z) if field != null else 0.0)


## 틀 안의 (x, z)에 하나를 놓는다. lie = 비탈을 따라 눕힌다(막사 · 짐). 돌려줌: 땅 위의 자리
func put(id: String, x: float, z: float, yaw := 0.0, s := 1.0, lie := true) -> Vector3:
	var t := spot(x, z, yaw, s, lie)
	if not lots.has(id):
		lots[id] = []
	lots[id].append(t)
	return t.origin


func spot(x: float, z: float, yaw := 0.0, s := 1.0, lie := false) -> Transform3D:
	var p := base * Vector3(x, 0, z)
	var b := (base.basis * Basis(Vector3.UP, yaw)).orthonormalized()
	p.y = _h(p)
	if lie:
		var d := 1.6
		var n := Vector3(_h(p - Vector3(d, 0, 0)) - _h(p + Vector3(d, 0, 0)), 2.0 * d, _h(p - Vector3(0, 0, d)) - _h(p + Vector3(0, 0, d))).normalized()
		if n.y < 0.9999:
			b = Basis(Quaternion(Vector3.UP, n)) * b
	return Transform3D(b.scaled(Vector3.ONE * s), p)


## 막사 · 장막
func house(id: String, x: float, z: float, yaw := 0.0, s := 1.0) -> void:
	tents.append(put(id, x, z, yaw, s, true))


## 목책: 틀 안의 점들을 잇는다. 도랑이 있는 바깥은 가는 쪽의 왼쪽(점들을 시계 반대로 돌면 바깥)
func fence(pts: Array) -> void:
	for k in pts.size() - 1:
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		var n := maxi(1, roundi(a.distance_to(b) / SEG))
		for i in n:
			var p0 := base * Vector3(lerpf(a.x, b.x, float(i) / n), 0, lerpf(a.y, b.y, float(i) / n))
			var p1 := base * Vector3(lerpf(a.x, b.x, float(i + 1) / n), 0, lerpf(a.y, b.y, float(i + 1) / n))
			p0.y = _h(p0)
			p1.y = _h(p1)
			var x := (p1 - p0) / SEG
			var out := Vector3(x.x, 0, x.z).cross(Vector3.UP).normalized()
			var id := "stakes%d" % ((k * 7 + i) % 3)
			if not lots.has(id):
				lots[id] = []
			lots[id].append(Transform3D(Basis(x, Vector3.UP, out), (p0 + p1) * 0.5))


## 모은 것을 한꺼번에 세운다
func raise() -> void:
	var k := 1
	for id in lots:
		Works.many(field, piece(id), lots[id], team, k)
		k += 1
	if not horses.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = Mannequin.horse_mesh()
		mm.instance_count = horses.size()
		for i in horses.size():
			mm.set_instance_transform(i, horses[i])
			mm.set_instance_custom_data(i, Color(0, 0, fposmod(0.13 + i * 0.618, 1.0), 0))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var m: ShaderMaterial = Mannequin.crowd_material(Mannequin.K_CAV)
		m.set_shader_parameter("han_col", team)
		mi.material_override = m
		field.add_child(mi)


	var by := {}
	for q in posts:
		if not by.has(q[1]):
			by[q[1]] = []
		by[q[1]].append(q[0])
	for kind in by:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = Mannequin.crowd_mesh(kind, true)
		mm.instance_count = by[kind].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, by[kind][i])
			mm.set_instance_custom_data(i, Color(0, 0, fposmod(0.21 + i * 0.618, 1.0), 0))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var m: ShaderMaterial = Mannequin.crowd_material(kind)
		m.set_shader_parameter("han_col", team)
		mi.material_override = m
		field.add_child(mi)


## 파수꾼(싸우지 않는다). kind = 병종
func guard(x: float, z: float, yaw := 0.0, kind := 0) -> void:
	posts.append([spot(x, z, yaw), kind])


## 화덕과 횃불에 불을 붙인다. dark = 어두운 만큼(0 낮 … 1 밤)
func light(fx, dark: float) -> void:
	for p in hearths:
		fx.fire(p + Vector3(0, 0.16, 0), 0.24, 900.0, 0.35 + 0.9 * dark)
	if dark > 0.3:
		for p in lamps:
			fx.fire(p + Vector3(0, 2.0, 0), 0.16, 900.0, 1.4 * dark)


## 지키는 성의 문 앞: 군량을 부리고, 물을 끓이고, 병장기를 쌓아 둔 자리. 틀은 성문이 원점이고 +z가 싸움터
func front() -> void:
	for sx in [-1.0, 1.0]:
		put("drum", sx * 8.6, 13.4, 0.0, 1.0, false)
		lamps.append(put("torch", sx * 6.2, 6.4, 0.0, 1.0, false))
		put("rack", sx * 12.6, 8.4, sx * 0.1)
		house("tent%d" % (0 if sx > 0.0 else 1), sx * 31.0, 8.6, -sx * 0.12)
		house("tent%d" % (2 if sx > 0.0 else 0), sx * 37.0, 8.0, -sx * 0.05)
		for i in 4:
			put("cheval", sx * (19.0 + i * 6.2), 15.0 + 0.5 * sin(i * 2.0), 0.08 * sin(i * 3.0 + sx))
	put("stores", 9.4, 6.9, 0.2)
	put("stores", -17.6, 6.6, -0.15)
	put("cart", 13.8, 11.6, 0.9)
	put("cart", -9.6, 9.8, -0.6)
	put("wood", 20.6, 7.4, 0.2)
	put("wood", -23.0, 7.2, -0.3)
	for q in [[17.2, 9.8], [-14.0, 11.2], [24.6, 10.4]]:
		hearths.append(put("fire", q[0], q[1]))
	put("jar", 19.0, 9.2, 0.0)
	put("jar", 19.7, 10.0, 1.0, 0.9)
	put("jar", -15.9, 10.2, 2.0, 1.05)
	for q in [[3.6, 5.6, 0.1], [-3.6, 5.6, -0.1]]:
		guard(q[0], q[1], q[2], 1)
	for q in [[29.4, 12.0, 0.3], [-29.0, 11.6, -0.2]]:
		guard(q[0], q[1], q[2])


## 말 매는 줄: 말뚝 둘에 가로대, 말 n마리(틀 안에서 x로 늘어선다)
func stable(x: float, z: float, yaw: float, n: int) -> void:
	put("hitch", x, z, yaw, 1.0, false)
	var t := spot(x, z, yaw)
	for i in n:
		var q := t * Vector3((i - (n - 1) * 0.5) * 1.35, 0, -1.55 - 0.12 * sin(i * 2.1))
		q.y = _h(q)
		horses.append(Transform3D(t.basis * Basis(Vector3.UP, 0.12 * sin(i * 3.3)), q))


## 언덕 위의 적진: 둥근 목책(반지름 r, 문은 앞), 길 양쪽의 막사, 안쪽에 대장의 장막
static func foe(f, color: Color, c: Vector3, face: Vector2, r: float, half: float):
	var y = load("res://src/battle/camp.gd").new(f, color, Transform3D(Basis(Vector3.UP, atan2(face.x, face.y)), Vector3(c.x, 0, c.z)))
	var ring := []
	var n := 44
	for i in n + 1:
		# 문의 오른쪽에서 뒤로 돌아 왼쪽으로(바깥이 도랑)
		var a := PI * 0.5 - half - (TAU - 2.0 * half) * i / n
		ring.append(Vector2(cos(a), sin(a)) * r)
	y.fence(ring)
	y.put("gate", 0.0, r * cos(half) + 0.25, 0.0, 1.0, false)
	y.house("pavilion", 0.0, -5.4)
	y.house("officer", -9.0, -5.6, 0.55)
	y.house("officer", 9.0, -5.6, -0.55)
	for q in [[6.3, 0.5, -1.0, 0], [6.3, 4.9, -1.0, 1], [-6.3, 0.4, 1.0, 1], [-6.3, 4.9, 1.0, 0], [11.3, 2.6, -1.0, 2], [-11.3, 2.7, 1.0, 1], [-3.3, -12.6, 0.0, 1], [3.4, -12.6, 0.0, 1]]:
		y.house("tent%d" % q[3], q[0], q[1], PI * 0.5 * q[2] + 0.05 * sin(q[0] * 3.0 + q[1]), 0.98)
	for sx in [-1.0, 1.0]:
		y.put("tower", sx * 6.0, 11.4, 0.0, 1.0, false)
		y.put("rack", sx * 3.1, 8.3, -sx * PI * 0.5)
		y.put("drum", sx * 2.9, 2.7, 0.0, 0.86, false)
		y.put("cheval", sx * 6.2, r + 1.9, sx * 0.34)
		y.put("cheval", sx * 9.4, r + 0.5, sx * 0.56)
		y.lamps.append(y.put("torch", sx * 2.5, 13.2, 0.0, 1.0, false))
	y.hearths.append(y.put("fire", 9.6, 7.8))
	y.hearths.append(y.put("fire", -10.2, 7.4))
	y.put("stores", 12.2, -1.6, -1.2)
	y.put("stores", -12.6, -1.7, 1.3)
	y.put("wood", 7.7, 8.9, 0.4)
	y.put("cart", -7.4, 8.9, 2.4)
	y.stable(0.0, -10.0, 0.0, 4)
	return y


## 성을 에우러 온 적의 진: 앞에 목책을 두른 긴 진이 싸움터 너머에 가로로 선다
static func siege(f, color: Color, at: Vector3):
	var y = load("res://src/battle/camp.gd").new(f, color, Transform3D(Basis(), at))
	y.fence([Vector2(3.7, 13.0), Vector2(26.0, 12.2), Vector2(52.0, 8.0), Vector2(57.0, -16.0)])
	y.fence([Vector2(-57.0, -16.0), Vector2(-52.0, 8.0), Vector2(-26.0, 12.2), Vector2(-3.7, 13.0)])
	y.put("gate", 0.0, 13.2, 0.0, 1.0, false)
	y.house("pavilion", 0.0, -8.0, 0.0, 1.15)
	y.house("officer", -13.0, -6.0, 0.2)
	y.house("officer", 13.0, -6.0, -0.2)
	var k := 0
	for row in 4:
		for i in 7:
			for sx in [-1.0, 1.0]:
				var x: float = sx * (9.4 + i * 6.4 + 1.6 * (row % 2))
				var z := 6.0 - row * 6.6
				if row in [1, 2] and i == 0:
					continue
				y.house("tent%d" % [0, 1, 0, 2, 1][k % 5] if row < 2 else "tent_far", x, z, 0.08 * sin(k * 2.7), 0.98 + 0.06 * sin(k * 1.9))
				k += 1
	for sx in [-1.0, 1.0]:
		y.put("tower", sx * 7.4, 10.0, 0.0, 1.0, false)
		y.put("tower", sx * 49.0, 3.6, 0.0, 1.0, false)
		y.put("drum", sx * 4.4, 4.0, 0.0, 1.0, false)
		y.put("rack", sx * 5.4, 9.0, 0.0)
		y.lamps.append(y.put("torch", sx * 3.4, 15.4, 0.0, 1.0, false))
		for i in 3:
			y.put("cheval", sx * (8.5 + i * 7.0), 16.0 + 0.6 * sin(i * 2.0), sx * 0.1)
		y.guard(sx * 2.6, 15.6, 0.0, 1)
		y.guard(sx * 20.0, 14.6, 0.0)
	for q in [[-20.5, 9.6], [18.6, 9.4], [38.0, 7.0]]:
		y.hearths.append(y.put("fire", q[0], q[1]))
	y.put("stores", 27.0, 9.0, 0.2)
	y.put("cart", -29.0, 9.2, 0.7)
	y.put("wood", -14.6, 9.8, 0.2)
	y.stable(-40.0, 14.4, 0.05, 5)
	return y


## 우리 진의 틀(+z가 싸움터 쪽)
static func base_of(way: String) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 41.0 if way == "bank" else 38.0))


## 우리 진. way: "bank" 강 건너의 진과 배다리 · "land" 등 뒤의 진(앞에 목책과 원문) · "water" 물가에 북만(배수진)
static func ours(f, color: Color, way: String):
	var y = load("res://src/battle/camp.gd").new(f, color)
	if way == "water":
		for x in [-6.0, 6.0]:
			y.put("drum", x, 15.5, PI, 1.0, false)
		return y
	if way == "bank":
		y.height = func(_x: float, z: float) -> float: return 0.10 if z > 29.0 and z < 59.0 else 0.0
		for x in [-6.5, 6.5]:
			y.put("stage", x, 14.5, 0.0, 1.0, false)
			var t: Transform3D = y.spot(x, 17.4, PI)
			t.origin.y = 0.52
			y._lay("drum", t)
	y.base = base_of(way)
	# 틀: +z가 싸움터 쪽, +x가 서쪽(화면을 돌려 보면 오른쪽)
	y.house("pavilion", 0.0, -3.4)
	y.house("officer", -10.8, -2.6, 0.12)
	y.house("officer", 10.8, -2.6, -0.12)
	var k := 0
	for row in 3:
		for i in 4:
			for sx in [-1.0, 1.0]:
				var x: float = sx * (17.0 + i * 5.3 + 1.3 * (row % 2))
				var z := 4.6 - row * 6.3
				if row == 0 and i == 1:
					continue                     # 화덕 자리
				y.house("tent%d" % [0, 1, 0, 2, 1, 0, 1][k % 7], x, z, 0.06 * sin(k * 2.7), 0.96 + 0.05 * sin(k * 1.9))
				k += 1
	for q in [[-22.4, 5.2], [22.6, 5.0], [6.4, 4.2]]:
		y.hearths.append(y.put("fire", q[0], q[1]))
	y.put("wood", -19.6, 6.4, 0.3)
	y.put("stores", -7.6, 5.4, 0.1)
	y.put("stores", 13.6, 5.2, -0.2)
	y.put("rack", 4.2, 6.6, 0.0)
	y.put("rack", -4.2, 6.6, 0.0)
	y.put("rack", 26.4, 8.0, 0.15)
	y.put("cart", -12.6, 5.6, 0.5)
	y.put("cart", 17.4, 8.0, -0.4)
	y.stable(38.5, 1.0, -0.25, 5)
	y.stable(-38.5, 1.0, 0.25, 4)
	for sx in [-1.0, 1.0]:
		y.lamps.append(y.put("torch", sx * 3.0, 5.2, 0.0, 1.0, false))
	for q in [[-2.4, 1.9, 0.0], [2.4, 1.9, 0.0], [-9.3, 1.4, 0.2], [9.4, 1.5, -0.2], [-21.0, 7.0, 0.5], [21.4, 6.9, -0.4], [30.5, 7.4, 0.1], [-33.0, 7.2, -0.2]]:
		y.guard(q[0], q[1], q[2])
	if way == "bank":
		y.guard(1.9, 10.4, 0.0, 1)
		y.guard(-1.9, 10.4, 0.0, 1)
		y.fence([Vector2(46, 8.5), Vector2(45, -13.0), Vector2(-45, -13.0), Vector2(-46, 8.5)])
		for sx in [-1.0, 1.0]:
			y.put("tower", sx * 42.0, 6.4, 0.0, 1.0, false)
		# 배다리: 배를 나란히 매고 널을 깔았다
		y.base = Transform3D.IDENTITY
		y.put("bridge", -15.5, 22.0, 0.0, 1.0, false)
		for q in [[17.5, 17.3, 0.25], [24.5, 18.6, -0.12], [-28.0, 17.4, 0.1]]:
			var t: Transform3D = y.spot(q[0], q[1], q[2])
			t.origin.y = -0.12
			y._lay("boat", t)
	else:
		# 앞의 목책은 물결처럼 휘고, 가운데가 원문
		var l := [Vector2(-46.0, -13.0), Vector2(-74.0, 11.0)]
		var r := [Vector2(3.7, 13.4)]
		for i in 12:
			var x := 74.0 - i * 5.86
			l.append(Vector2(-x, 13.6 + 1.4 * sin(-x * 0.06)))
			r.insert(1, Vector2(x, 13.6 + 1.4 * sin(x * 0.06)))
		l.append(Vector2(-3.7, 13.4))
		r.append(Vector2(74.0, 11.0))
		r.append(Vector2(46.0, -13.0))
		y.fence(l)
		y.fence(r)
		y.put("gate", 0.0, 13.5, 0.0, 1.0, false)
		y.guard(2.1, 14.6, 0.0, 1)
		y.guard(-2.1, 14.6, 0.0, 1)
		for sx in [-1.0, 1.0]:
			y.put("tower", sx * 7.6, 10.6, 0.0, 1.0, false)
			y.put("drum", sx * 4.6, 15.9, 0.0, 1.0, false)
	return y


func _lay(id: String, t: Transform3D) -> void:
	if not lots.has(id):
		lots[id] = []
	lots[id].append(t)


## 나무와 바위가 비켜 설 우리 진의 자리
static func held(way: String, p: Vector3) -> bool:
	if way == "city":
		return p.z > 17.0 and absf(p.x) < 114.0
	if way == "bank":
		return absf(p.x) < 50.0 and p.z > 28.0 and p.z < 60.0
	return way == "land" and p.z > 20.0 and p.z < 58.0 and absf(p.x) < 78.0
