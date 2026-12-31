extends RefCounted
## 장수와 문사의 차림: 병사의 옷(garb.gd)에 더하는 것 — 입체로 엇갈린 옷깃, 두 겹 어깨 갑옷, 비단 띠와 옥 노리개, 장화, 망토의 목두리,
## 문사의 긴 옷(몸을 한 바퀴 감아 도는 곡거포)과 넓은 소매. 자리는 garb.gd와 같은 쉬는 자세(T자).
## 본 모습: 진시황릉 장군 병마용의 비늘갑옷과 엮은 띠, 마왕퇴 한묘의 곡거포(history.md 28절).

const Garb = preload("res://src/render/garb.gd")
const Gear = preload("res://src/render/gear.gd")
const Wardrobe = preload("res://src/render/wardrobe.gd")

const P_HERO := 3.8        # 입체 얼굴을 붙일 머리(body.gdshader)
const P_HEAD := 6.0        # 이름 없는 장수의 머리: 병사처럼 얼굴을 그려 넣는다
const P_SKIN := 6.6

const GOLD := Color(0.66, 0.49, 0.22)
const JADE := Color(0.47, 0.66, 0.54)
const CREAM := Color(0.80, 0.76, 0.67)
const BOOT := Color(0.235, 0.165, 0.120)
## 옻칠한 갑옷의 빛: 검정 · 밤빛 · 검붉음 · 쇳빛 · 푸른 검정
const LACQUER := [Color(0.105, 0.095, 0.085), Color(0.190, 0.135, 0.095), Color(0.175, 0.080, 0.065), Color(0.180, 0.185, 0.190), Color(0.095, 0.110, 0.125)]

var g                      # garb.gd
var l: Dictionary
var trunk: Array           # 웃옷의 겉면
var over: Array            # 갑옷 치마와 옷자락을 함께 덮는 겉(띠 자락과 노리개가 늘어지는 자리)


## 머리부터 발까지 한 사람. M = mannequin.gd(new()), l = 모습(mannequin.gd의 _look_defaults)
static func dress(M, l: Dictionary) -> Dictionary:
	var o := {"v": [], "n": [], "c": [], "p": [], "b": [], "w": [], "i": []}
	if l.has("dump"):
		o["parts"] = []
	var w: Dictionary = l.get("wear", {})
	l["collar"] = Color(String(w.get("collar", "#7d1f25")))
	l["sash"] = Color(String(w.get("sash", w.get("collar", "#7d1f25"))))
	l["edge"] = l["trim"]
	if w.has("sleeve"):
		l["sleeve"] = Color(String(w.sleeve))
	if not w.is_empty():
		# 사람마다 갑옷의 짜임과 옻칠이 다르다(정해 두지 않은 사람은 이름으로 정한다)
		var h := absi(hash(String(l.get("face", ""))))
		if not l.has("mail"):
			l["mail"] = String(w.get("mail", "plate" if h % 2 == 0 else "scale"))
		if w.has("tone"):
			l["armor"] = Color(String(w.tone))
		elif not l.get("main", false):
			l["armor"] = LACQUER[(h / 7) % LACQUER.size()]
	var r = new(Garb.new(M, o, l, 2))
	r.flesh()
	if bool(l["armored"]):
		r.warrior()
	elif bool(l.get("long", false)):
		r.scholar()
	else:
		r.plain()
	r.head()
	return o


func _init(garb) -> void:
	g = garb
	l = garb.look
	trunk = [Garb.hoop(1.600, -0.046, 0.062, 0.062, 0.070), Garb.hoop(1.565, -0.046, 0.068, 0.073, 0.077), Garb.hoop(1.545, -0.045, 0.074, 0.084, 0.084), Garb.hoop(1.516, -0.045, 0.098, 0.098, 0.096),
		Garb.hoop(1.492, -0.040, 0.136, 0.112, 0.112), Garb.hoop(1.464, -0.034, 0.168, 0.130, 0.126), Garb.hoop(1.420, -0.026, 0.180, 0.140, 0.136), Garb.hoop(1.350, -0.018, 0.178, 0.144, 0.140),
		Garb.hoop(1.260, -0.006, 0.174, 0.142, 0.136), Garb.hoop(1.170, 0.002, 0.174, 0.138, 0.134), Garb.hoop(1.104, 0.002, 0.184, 0.146, 0.144), Garb.hoop(1.040, -0.006, 0.158, 0.128, 0.126)]
	over = [Garb.hoop(1.085, -0.001, 0.190, 0.157, 0.155), Garb.hoop(1.060, -0.002, 0.200, 0.168, 0.166), Garb.hoop(1.010, -0.004, 0.202, 0.170, 0.168), Garb.hoop(0.960, -0.006, 0.209, 0.181, 0.178),
		Garb.hoop(0.875, -0.005, 0.226, 0.199, 0.195), Garb.hoop(0.790, -0.004, 0.246, 0.221, 0.217), Garb.hoop(0.700, 0.000, 0.252, 0.228, 0.226), Garb.hoop(0.560, 0.003, 0.270, 0.246, 0.246), Garb.hoop(0.440, 0.004, 0.284, 0.260, 0.260)]


# ------------------------------------------------------------------ 머리와 손발
func flesh() -> void:
	var skin: Color = l["skin"]
	var face: bool = l.get("face3d", false)
	var pat := P_HERO if face else P_HEAD
	var shape := func(p: Vector3, n: Vector3, part: String):
		if face:
			return p - Vector3(0, 0, g.M._face_back(p)) if part == "head" else g.M._neck_in(p)
		return g.M._hair_puff(p, n, part)
	g.M._flesh(g.o, 0, -1, {"head": [skin, pat], "neck": [skin, pat]}, shape)
	if face and not (load("res://src/render/face3d.gd").ear(String(l.get("face", ""))) as Array).is_empty():
		# 본의 목 옆살은 등뼈에 매인 세모라 빠져 있어, 옆에서 보면 뒤가 비친다: 안쪽에 목기둥을 세워 메운다
		g.loft([Garb.hoop(1.690, -0.046, 0.058, 0.050, 0.056), Garb.hoop(1.655, -0.046, 0.060, 0.056, 0.062), Garb.hoop(1.625, -0.046, 0.060, 0.059, 0.064), Garb.hoop(1.600, -0.046, 0.0605, 0.060, 0.067),
			Garb.hoop(1.575, -0.046, 0.064, 0.066, 0.072), Garb.hoop(1.550, -0.045, 0.070, 0.078, 0.080), Garb.hoop(1.520, -0.045, 0.086, 0.088, 0.088)], 20, {"col": skin, "pat": pat, "us": 0.24,
			"w": func(p: Vector3, _a, _r): return [["DEF-head", smoothstep(1.560, 1.650, p.y)], ["DEF-neck", 1.0 - smoothstep(1.560, 1.650, p.y)]],
			"mod": func(p: Vector3, _a, _r): return g.M._neck_in(p)})
	var hand := [skin, P_SKIN]
	for surf in 2:
		g.M._flesh(g.o, surf, -1, {"hand": hand, "f_": hand, "thumb": hand, "palm": hand})
	var shoe := [BOOT if not l.get("long", false) else Color(0.10, 0.09, 0.09), Garb.P_BARE]
	g.M._flesh(g.o, 0, -1, {"foot": shoe, "toe": shoe, "shin": shoe}, Callable(), 0.20)


func head() -> void:
	if not (l.get("wear", {}) as Dictionary).is_empty():
		var wr: Dictionary = l["wear"]
		var beast := bool(wr.get("beast", false))
		l["crowned"] = beast or bool(wr.get("knotted", false))
		Wardrobe.add_head(g.M, g.o, l)
		if l.get("face3d", false) and String(wr.get("top", "bun")) in ["bun", "band", "pony", "crown", "diadem"]:
			combed(l["hair"], String(wr.get("top", "bun")) in ["band", "diadem"])
		if beast:
			king_band()
		elif wr.get("knotted", false):
			big_knot(l["hair"], Color(String(wr.get("tie", "#a3211b"))), Color(String(wr.get("pin", "#b9d3b4"))), wr.has("pin"))
		return
	match String(l["head"]):
		"scarf":
			g.hood(l["cloth"], 0.0, l["trim"])
		"cap", "crest":
			Wardrobe.guan(g.M, g.o, l, Color(0.10, 0.09, 0.095), l["trim"])
			if l["head"] == "crest":
				for sx in [-1.0, 1.0]:
					Wardrobe._feather(g.M, g.o, sx)
		_:
			g.topknot(l["hair"], l["trim"], 0.0)


# ------------------------------------------------------------------ 빗어 올린 머리채
## 머리통의 반지름(mm). 가운데 SKULL_AT에서 둘레각 0(이마)~180(뒤통수) 15도마다, 높이각 -60~90도 10도마다. 몸 격자의 머리를 재어 옮긴 값
const SKULL_AT := Vector3(0.0, 1.720, -0.030)
const SKULL_R := [[180, 164, 144, 131, 121, 115, 113, 122, 136, 137, 133, 127, 121, 115, 109, 105], [177, 157, 139, 126, 118, 112, 111, 120, 132, 135, 133, 126, 120, 115, 109, 105], [160, 141, 125, 115, 108, 104, 103, 114, 125, 127, 128, 125, 120, 115, 109, 105],
	[148, 132, 115, 105, 99, 95, 94, 100, 111, 115, 116, 122, 118, 113, 108, 105], [136, 128, 122, 111, 103, 98, 96, 99, 101, 105, 110, 113, 116, 111, 108, 105], [122, 112, 104, 97, 94, 90, 90, 91, 93, 98, 105, 107, 112, 109, 107, 105],
	[110, 102, 94, 88, 85, 83, 83, 85, 88, 92, 98, 104, 108, 106, 105, 105], [106, 96, 89, 85, 82, 80, 81, 83, 87, 92, 97, 101, 104, 104, 104, 105], [128, 100, 88, 84, 81, 79, 80, 82, 87, 91, 94, 98, 99, 102, 102, 105],
	[165, 105, 87, 82, 80, 78, 78, 81, 86, 90, 93, 94, 96, 99, 101, 105], [158, 108, 83, 78, 76, 75, 77, 81, 87, 90, 92, 93, 95, 97, 100, 105], [160, 95, 81, 77, 74, 74, 75, 79, 84, 87, 89, 91, 93, 96, 100, 105], [155, 90, 80, 76, 75, 74, 76, 81, 86, 89, 90, 92, 94, 96, 100, 105]]
## 머리카락이 나기 시작하는 높이각(도)과 거기서의 반지름(mm, 앞은 입체 얼굴의 이마 바로 위 · 0 = 머리통에 붙는다). 둘레각 15도마다
const ROOT_E := [13.5, 16.3, 9.0, -3.0, -8.0, -6.0, -11.0, -27.0, -44.0, -52.0, -55.0, -56.0, -56.0]
const ROOT_R := [147.4, 143.2, 134.6, 121.8, 108.5, 96.0, 88.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]


static func along(t: Array, f: float) -> float:
	var k := clampi(int(f), 0, t.size() - 2)
	return cubic_interpolate(float(t[k]), float(t[k + 1]), float(t[maxi(0, k - 1)]), float(t[mini(t.size() - 1, k + 2)]), clampf(f - k, 0.0, 1.0))


static func skull_r(turn: float, high: float) -> float:
	var f := clampf(turn / 15.0, 0.0, 12.0)
	var k := mini(int(f), 11)
	return lerpf(along(SKULL_R[k], (high + 60.0) / 10.0), along(SKULL_R[k + 1], (high + 60.0) / 10.0), f - k) * 0.001


## 이마 · 귀 위 · 목덜미에서 상투로 모이는 머리채. 두피에 칠한 것처럼 보이지 않게 두께를 주고, 굵은 가닥마다 골을 낸다.
## 잔 가닥과 머리선의 잔털은 셰이더(body.gdshader의 무늬 41, hero_head의 hh_hair)가 그린다. tight = 머리띠를 두른 사람(띠 밑은 눌린다)
func combed(hair: Color, tight: bool) -> void:
	const COLS := 120
	const ROWS := 15
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(l.get("face", "")))
	var cuts := [0.0]          # 굵은 가닥의 너비가 저마다 다르다
	while float(cuts[-1]) < 1.0:
		cuts.append(float(cuts[-1]) + rng.randf_range(0.022, 0.052))
	var wide: float = cuts[-1]
	var tall := []
	for i in cuts.size():
		tall.append(rng.randf_range(0.55, 1.35))
	var net := PackedVector3Array()          # 가닥(세로줄)마다 ROWS개씩
	var far := []
	for s in COLS + 1:
		var f := float(s % COLS) / float(COLS)
		var phi := (f - 0.5) * 360.0
		var turn := absf(phi)
		var k := 0
		while float(cuts[k + 1]) / wide < f:
			k += 1
		var x := (f - float(cuts[k]) / wide) / ((float(cuts[k + 1]) - float(cuts[k])) / wide) * 2.0 - 1.0
		var lock := (pow(maxf(0.0, 1.0 - x * x), 0.6) - 0.55) * float(tall[k])
		var root := along(ROOT_E, turn / 15.0)
		var brow := along(ROOT_R, turn / 15.0) * 0.001
		var front := 1.0 - smoothstep(78.0, 100.0, turn)
		var side := smoothstep(35.0, 75.0, turn) * (1.0 - smoothstep(105.0, 140.0, turn))
		var gone := 0.0
		var last := Vector3.ZERO
		for r in ROWS:
			var t := pow(float(r) / float(ROWS - 1), 1.15)
			var high := lerpf(root, 76.0, t)
			var lift := lerpf(0.0003, lerpf(0.0068, 0.0050, side), smoothstep(0.0, 0.42, t)) * lerpf(1.0, 0.45, smoothstep(0.70, 1.0, t))
			var rad := skull_r(turn, high) + lift
			rad = lerpf(rad, maxf(rad, brow - 0.0004 * (high - root)), front * (1.0 - smoothstep(0.14, 0.50, t)))
			rad += lock * 0.0023 * smoothstep(0.03, 0.30, t) * lerpf(1.0, 0.55, t)
			var a := deg_to_rad(phi)
			var b := deg_to_rad(high)
			var p := SKULL_AT + Vector3(sin(a) * cos(b), sin(b), cos(a) * cos(b)) * rad
			if tight and p.y < 1.796:
				# 머리띠 안쪽에 머문다
				var q := Vector2(p.x / 0.0925, (p.z + 0.0015) / (0.1165 if p.z > 0.0 else 0.1140))
				var over_k := lerpf(maxf(1.0, q.length()), 1.0, smoothstep(1.786, 1.796, p.y)) if p.y > 1.738 else 1.0
				p = Vector3(p.x / over_k, p.y, (p.z + 0.0015) / over_k - 0.0015)
			gone += p.distance_to(last) if r > 0 else 0.0
			last = p
			net.append(p)
			far.append(gone)
	var grid := []
	for r in ROWS:
		var line := PackedVector3Array()
		for s in COLS + 1:
			line.append(net[s * ROWS + r])
		grid.append(line)
	g.sheet(grid, {"col": hair, "pat": 41.0, "raw": true, "closed": true, "w": func(_p, _a, _r): return Garb.HW, "out": func(p: Vector3): return p - SKULL_AT,
		"uv": func(r, s, _p): return Vector2(float(s) / float(COLS), far[s * ROWS + r])})


# ------------------------------------------------------------------ 겉면을 따르는 띠
## 겉면의 자리와 바깥쪽
static func on(rings: Array, y: float, a: float) -> Array:
	var p := Garb.skin_at(rings, y, a)
	var du := Garb.skin_at(rings, y, a + 0.03) - Garb.skin_at(rings, y, a - 0.03)
	var dv := Garb.skin_at(rings, y - 0.008, a) - Garb.skin_at(rings, y + 0.008, a)
	var n := du.cross(dv).normalized()
	return [p, -n if n.dot(Vector3(sin(a), 0.0, cos(a))) < 0.0 else n]


## (각도, 높이) 점들을 부드럽게 이어 n개로
static func curve(pts: Array, n: int) -> Array:
	var res := []
	var m := pts.size() - 1
	for i in n:
		var f := float(i) / float(n - 1) * m
		var k := mini(int(f), m - 1)
		res.append((pts[k] as Vector2).cubic_interpolate(pts[k + 1], pts[maxi(0, k - 1)], pts[mini(m, k + 2)], f - k))
	return res


## 길을 따라 두른 납작한 띠. pts: [자리, 바깥쪽, 너비의 반, 두께의 반, 밝기, 옆으로 민 만큼]
func band(pts: Array, opt: Dictionary) -> void:
	var rings := []
	for i in pts.size():
		var e: Array = pts[i]
		var t := ((pts[mini(pts.size() - 1, i + 1)][0] as Vector3) - (pts[maxi(0, i - 1)][0] as Vector3)).normalized()
		var n: Vector3 = e[1]
		n = (n - t * n.dot(t)).normalized()
		var s := t.cross(n)
		rings.append([(e[0] as Vector3) + s * (float(e[5]) if e.size() > 5 else 0.0), s * float(e[2]), n * float(e[3]), n * -float(e[3]), e[4]])
	var o := {"n": 3.4, "us": 0.1, "pat": Garb.P_CLOTH}
	o.merge(opt, true)
	g.loft(rings, opt.get("seg", 8), o)


## 겉면 위의 (각도, 높이) 길을 따라 띠를 두른다. off = 겉면에서 뜬 만큼, side = 옆으로 민 만큼(+ 바깥 · 아래)
func wind(rings: Array, path: Array, hw: float, ht: float, off: float, opt: Dictionary, side := 0.0, tail_off := INF) -> void:
	var pts := []
	for i in path.size():
		var e: Array = on(rings, (path[i] as Vector2).y, (path[i] as Vector2).x)
		var t := float(i) / float(path.size() - 1)
		var sink: Vector2 = opt.get("sink", Vector2(0.62, 0.86))
		var up := off if is_inf(tail_off) else lerpf(off, tail_off, smoothstep(sink.x, sink.y, t))
		pts.append([(e[0] as Vector3) + (e[1] as Vector3) * up, e[1], hw, ht, 1.0, side])
	band(pts, opt)


# ------------------------------------------------------------------ 옷깃
const COLLAR := [Vector2(-0.34, 1.352), Vector2(-0.12, 1.402), Vector2(0.18, 1.455), Vector2(0.55, 1.506), Vector2(1.05, 1.540), Vector2(1.70, 1.556), Vector2(2.40, 1.566), Vector2(PI, 1.570),
	Vector2(3.883, 1.566), Vector2(4.583, 1.556), Vector2(5.233, 1.540), Vector2(5.733, 1.506), Vector2(6.103, 1.455), Vector2(6.36, 1.405)]
# 갑옷 위로 여민 깃: 두 자락이 명치에서 만나고, 겉자락은 오른쪽 허리띠 밑으로 들어간다
const COLLAR_OVER := [Vector2(-1.02, 1.060), Vector2(-0.74, 1.110), Vector2(-0.40, 1.172), Vector2(-0.10, 1.232), Vector2(0.14, 1.300), Vector2(0.33, 1.375), Vector2(0.48, 1.445), Vector2(0.68, 1.504), Vector2(1.05, 1.540), Vector2(1.70, 1.556), Vector2(2.40, 1.566),
	Vector2(PI, 1.570), Vector2(3.883, 1.566), Vector2(4.583, 1.556), Vector2(5.233, 1.540), Vector2(5.603, 1.504), Vector2(5.803, 1.445), Vector2(5.953, 1.375), Vector2(6.143, 1.300), Vector2(6.32, 1.248)]
const COLLAR_LONG := [Vector2(-1.08, 1.060), Vector2(-0.80, 1.130), Vector2(-0.50, 1.215), Vector2(-0.24, 1.300), Vector2(0.02, 1.385), Vector2(0.27, 1.452), Vector2(0.58, 1.507), Vector2(1.05, 1.540), Vector2(1.70, 1.556), Vector2(2.40, 1.566),
	Vector2(PI, 1.570), Vector2(3.883, 1.566), Vector2(4.583, 1.556), Vector2(5.233, 1.540), Vector2(5.703, 1.507), Vector2(6.013, 1.452), Vector2(6.263, 1.385), Vector2(6.45, 1.330)]


## 목 밑의 속옷(흰 깃 안쪽)
func under_neck(col := CREAM) -> void:
	g.loft([Garb.hoop(1.552, -0.045, 0.064, 0.066, 0.070, 0.62), Garb.hoop(1.530, -0.045, 0.082, 0.086, 0.086, 0.8), Garb.hoop(1.500, -0.042, 0.104, 0.104, 0.092, 0.9), Garb.hoop(1.455, -0.033, 0.132, 0.124, 0.102, 0.8)], 26,
		{"col": col, "pat": Garb.P_CLOTH, "w": Garb.w_torso, "n": 2.3})


## 엇갈린 옷깃(오른섶: 인물의 왼쪽 자락이 위로 온다). 겉깃 안쪽으로 흰 속깃이 한 줄 드러난다
func lapels(col: Color, long: bool) -> void:
	var path := curve(COLLAR_LONG if long else COLLAR, 44 if long else 36)
	var hw := 0.025 if long else 0.0185
	var wf := func(p: Vector3, _a, _r): return Garb.w_torso(p)
	wind(trunk, path, 0.011, 0.0040, 0.0045, {"col": CREAM, "w": wf}, -(hw + 0.006), 0.0005)
	wind(trunk, path, hw, 0.0048, 0.0075, {"col": col, "w": wf, "pat": Garb.P_SILK, "us": hw * 4.0}, 0.0, 0.0025)


## 갑옷 위로 엇갈려 여민 넓은 깃(글과 무예를 겸한 사람 — 한신): 문사의 깃을 쇠 위에 걸친다. 바깥 가장자리에 다른 빛깔의 가는 단을 댄다
func over_lapels(col: Color, hem: Color) -> void:
	var mail := Garb.vest_rings(float((l.get("wear", {}) as Dictionary).get("low", 0.800)))
	var rings := [Garb.hoop(1.600, -0.046, 0.066, 0.066, 0.074), Garb.hoop(1.565, -0.046, 0.074, 0.080, 0.084), Garb.hoop(1.540, -0.045, 0.086, 0.094, 0.094)]
	rings.append_array(mail)
	var wf := func(p: Vector3, _a, _r): return Garb.w_vest(p)
	var path := curve(COLLAR_OVER, 56)
	var hw := 0.030
	wind(rings, path, 0.0080, 0.0058, 0.0115, {"col": hem, "w": wf, "pat": Garb.P_SILK, "us": 0.03}, hw + 0.005, 0.0020)
	wind(rings, path, hw, 0.0062, 0.0135, {"col": col, "w": wf, "pat": Garb.P_SILK, "us": hw * 4.0}, 0.0, 0.0035)


# ------------------------------------------------------------------ 갑옷 입은 장수
func warrior() -> void:
	var pat := Garb.P_PLATE if String(l.get("mail", "scale")) == "plate" else Garb.P_SCALE
	var w: Dictionary = l.get("wear", {})
	var big := float(w.get("bulk", 0.0))          # 어깨 갑옷의 품(항우 · 번쾌는 우람하게)
	var cloth: Color = l["cloth"]
	var trim: Color = l["trim"]
	g.legs(l.get("pants", cloth.darkened(0.45).lerp(Color(0.16, 0.14, 0.12), 0.5)), BOOT)
	boots(BOOT, trim)
	g.sleeves(1.10)
	var hem := float(w.get("hem", lerpf(0.78, 0.47, minf(1.0, float(l.get("robe", 1.0))))))          # 글 하는 사람(한신)은 옷자락이 정강이까지 내려온다
	petticoat(CREAM.darkened(0.12), hem - 0.035, hem)
	g.skirt(hem, 1.06)
	under_neck()
	lapels(l["collar"], false)
	var cols := 27.0 if pat == Garb.P_SCALE else float(w.get("cols", 25.0))
	var ln := float(w.get("long", 1.0))          # 긴 쇳조각(항우): 줄 수를 줄인 만큼 길다
	var rows := 31.0 if pat == Garb.P_SCALE else 16.0 * ln
	g.vest(float(w.get("low", 0.800)), pat, cols, rows, 0.052)
	ln = float(w.get("short", ln))          # 어깨 갑옷의 조각은 길이가 다를 수 있다(한신)
	if w.has("lone"):
		g.guards(float(w.lone), pat, 13.0 if pat == Garb.P_SCALE else 9.5, 33.0 if pat == Garb.P_SCALE else 19.0 * ln, 0.004, 0.108)          # 가벼운 어깨 한 단(한신)
	else:
		g.guards(0.385, pat, 13.0 if pat == Garb.P_SCALE else 9.5, 33.0 if pat == Garb.P_SCALE else 19.0 * ln, big * 0.6)
		g.guards(0.262 + big, pat, 13.0 if pat == Garb.P_SCALE else 9.5, 33.0 if pat == Garb.P_SCALE else 19.0 * ln, 0.016 + big, 0.106)
	if w.has("crossed"):
		over_lapels(Color(String(w.crossed)), Color(String(w.get("piping", w.crossed))))
	if w.get("beast", false):
		beast_shoulders(0.262 + big, 0.016 + big)
	vambraces(pat)
	sash(l["sash"])
	g.belt(Color(0.10, 0.075, 0.065), true, true, 0.010)
	plaques(trim)
	tails_of_sash(l["sash"], 1.020, float(w.get("tails", 0.44)))
	if w.has("jade"):
		pendant(float(w.jade), Color(String(w.get("tassel", "#8a2027"))), 0.014)
	if bool(l.get("scabbard", true)):
		Gear.new(g, Transform3D(), [["DEF-hips", 1.0]]).scabbard(Vector3(0.236, 1.040, 0.075), Vector3(0.300, 0.300, -0.130), Color(0.085, 0.060, 0.055), trim)
	if l.has("wear") and not w.get("dragon", false) and not w.has("crossed"):
		bows((l["collar"] as Color).lightened(0.08))
	if l.get("cape") != null:
		mantle(l["cape"], trim)
	else:
		g.scarf(l["collar"], 0.0, 1.1)


const BRONZE := Color(0.46, 0.345, 0.185)
const OLD_IRON := Color(0.40, 0.345, 0.255)


## 짐승 얼굴의 테두리: 줄(0 정수리 … 1 턱)마다의 너비. 이마가 솟고 볼이 넓고 턱이 좁다
static func beast_wide(t: float) -> float:
	return 0.30 + 0.70 * pow(sin(PI * clampf(0.16 + 0.70 * t, 0.0, 1.0)), 0.8)


## 어깨의 청동 짐승 얼굴(항우): 은 · 주나라 그릇의 짐승무늬를 입체로. 굴곡은 블렌더에서 새긴다(bake_body.py의 beast)
func beast_shoulders(far_x: float, f: float) -> void:
	for sx in [1.0, -1.0]:
		var grid := []
		for r in 11:
			var t := float(r) / 10.0
			var x := lerpf(0.128, far_x - 0.012, t)
			var rad := lerpf(0.086, 0.099, smoothstep(0.0, 1.0, t)) + f
			var row := PackedVector3Array()
			for s in 15:
				var u := float(s) / 14.0 * 2.0 - 1.0
				var a := u * 0.86 * beast_wide(t)
				var up := 0.009 * minf(1.0, 4.0 * minf(1.0 - absf(u), minf(t, 1.0 - t) * 1.6)) + 0.0005
				row.append(Vector3(sx * x, Garb.AY + (rad + up) * cos(a), Garb.AZ + (rad + 0.005 + up) * sin(a)))
			grid.append(row)
		g.sheet(grid, {"col": BRONZE, "pat": Garb.P_GILT, "tag": "beast", "w": Garb.w_guard, "out": func(p: Vector3): return Vector3(0.0, p.y - Garb.AY, p.z - Garb.AZ)})


## 항우의 쇠 머리띠(가운데 짐승 얼굴)와 못 박은 상투관: 초상의 모습
func king_band() -> void:
	var wf := func(_p, _a, _r): return Garb.HW
	g.loft([Garb.hoop(1.7860, -0.0020, 0.0890, 0.1100, 0.1100, 0.6), Garb.hoop(1.7850, -0.0020, 0.0950, 0.1175, 0.1155), Garb.hoop(1.7650, -0.0015, 0.0962, 0.1212, 0.1190), Garb.hoop(1.7420, -0.0010, 0.0972, 0.1240, 0.1215), Garb.hoop(1.7410, -0.0010, 0.0900, 0.1165, 0.1160, 0.6)], 36,
		{"col": OLD_IRON, "pat": Garb.P_GILT, "tag": "studs", "w": wf})
	g.loft([Garb.hoop(1.9020, -0.030, 0.0360, 0.0350, 0.0350, 0.5), Garb.hoop(1.9080, -0.030, 0.0465, 0.0450, 0.0450), Garb.hoop(1.8720, -0.030, 0.0445, 0.0430, 0.0430), Garb.hoop(1.8380, -0.030, 0.0425, 0.0410, 0.0410), Garb.hoop(1.8370, -0.030, 0.0350, 0.0340, 0.0340, 0.5)], 24,
		{"col": OLD_IRON, "pat": Garb.P_GILT, "tag": "studs", "w": wf})
	var grid := []
	for r in 11:
		var t := float(r) / 10.0
		var y := lerpf(1.8030, 1.7370, t)
		var row := PackedVector3Array()
		for s in 15:
			var u := float(s) / 14.0 * 2.0 - 1.0
			var a := u * 0.36 * beast_wide(t)
			var up := 0.0060 * minf(1.0, 4.0 * minf(1.0 - absf(u), minf(t + 0.1, 1.0 - t) * 1.6)) + 0.0006
			var k := (1.785 - y) / 0.043
			row.append(Vector3(sin(a) * (0.0950 + 0.0022 * k + up), y, -0.0015 + cos(a) * (0.1175 + 0.0065 * k + up)))
		grid.append(row)
	g.sheet(grid, {"col": BRONZE, "pat": Garb.P_GILT, "tag": "beast", "w": wf, "out": func(p: Vector3): return Vector3(p.x, 0.0, p.z)})


## 유방의 큰 상투: 틀어 올린 머리, 붉은 비단을 감은 밑동, 옆으로 꽂은 옥비녀(초상의 모습)
func big_knot(hair: Color, tie: Color, pin: Color, rod_on := true) -> void:
	var wf := func(_p, _a, _r): return Garb.HW
	var twist := func(p: Vector3, a: float, r: int) -> Vector3:
		var k := 0.0026 * sin(a * 5.0 + r * 0.9) * sin(PI * clampf(float(r) / 10.0, 0.0, 1.0))
		return p + Vector3(sin(a), 0.0, cos(a)) * k
	g.loft([Garb.hoop(1.834, -0.030, 0.0360, 0.0360, 0.0360, 0.7), Garb.hoop(1.848, -0.030, 0.0440, 0.0430, 0.0440, 0.9), Garb.hoop(1.862, -0.031, 0.0520, 0.0505, 0.0520), Garb.hoop(1.878, -0.032, 0.0560, 0.0545, 0.0560), Garb.hoop(1.894, -0.033, 0.0555, 0.0540, 0.0555),
		Garb.hoop(1.909, -0.034, 0.0505, 0.0490, 0.0505), Garb.hoop(1.921, -0.035, 0.0410, 0.0400, 0.0410), Garb.hoop(1.929, -0.036, 0.0280, 0.0270, 0.0280), Garb.hoop(1.933, -0.036, 0.0130, 0.0130, 0.0130), Garb.hoop(1.934, -0.036, 0.0010, 0.0010, 0.0010)], 24,
		{"col": hair, "pat": Garb.P_HAIRS, "w": wf, "us": 0.36, "mod": twist})
	for i in 3:
		var y := 1.8265 + 0.0095 * i
		var r := 0.0405 + 0.0014 * sin(i * 2.1) + 0.0034 * i
		var tilt := 0.05 * (i - 1.0)
		g.loft([Garb.hoop(y - 0.0055, -0.030, r - 0.0050, r - 0.0050, r - 0.0050, 0.55), Garb.hoop(y - 0.0035, -0.030, r, r, r, 0.9), Garb.hoop(y, -0.030, r + 0.0020, r + 0.0020, r + 0.0020), Garb.hoop(y + 0.0035, -0.030, r, r, r, 1.05), Garb.hoop(y + 0.0055, -0.030, r - 0.0050, r - 0.0050, r - 0.0050, 0.6)], 22,
			{"col": tie, "pat": Garb.P_CLOTH, "w": wf, "us": 0.26, "mod": func(p: Vector3, _a, _r): return p + Vector3(0, p.x * tilt, 0)})
	if not rod_on:
		return
	var ax := Vector3(1.0, 0.10, 0.10).normalized()
	var up := (Vector3.UP - ax * ax.y).normalized()
	var fw := ax.cross(up)
	var rod := []
	for e in [[-0.088, 0.001, 1.1], [-0.086, 0.0062, 1.1], [-0.074, 0.0068, 1.0], [-0.066, 0.0050, 0.9], [0.060, 0.0052, 0.95], [0.092, 0.0066, 1.05], [0.106, 0.0070, 1.1], [0.122, 0.0010, 1.15]]:
		rod.append([Vector3(0, 1.858, -0.032) + ax * float(e[0]), up * float(e[1]), fw * float(e[1]), fw * -float(e[1]), e[2]])
	g.loft(rod, 6, {"col": pin, "pat": Garb.P_BARE, "w": wf, "us": 0.05})


## 유방의 망토를 여민 금빛 용 둘(초상의 모습). 머리가 가슴 가운데를 본다. 자리는 x 바깥 · y 위 · z 앞, 비늘은 블렌더에서 새긴다(bake_body.py의 dragon)
func dragons(col: Color, cf: Callable) -> void:
	const S := 0.043
	for sx in [-1.0, 1.0]:
		var n := Vector3(sx * 0.26, 0.16, 1.0).normalized()
		var u: Vector3 = (Vector3(sx, 0, 0) - n * n.x * sx).normalized()
		var v: Vector3 = n.cross(u) * sx
		var c := roll_at(sx) + Vector3(sx * 0.004, -0.010, 0.0) + n * 0.021
		var worm := func(pts: Array, seg: int, tag: String, flat := 0.7) -> void:
			var way := []
			for e in pts:
				way.append(c + (u * float(e[0]) + v * float(e[1]) + n * float(e[2])) * S)
			var rings := []
			for i in pts.size():
				var t := ((way[mini(pts.size() - 1, i + 1)] as Vector3) - (way[maxi(0, i - 1)] as Vector3)).normalized()
				var f := (n - t * n.dot(t)).normalized()
				var r: float = float(pts[i][3]) * S
				rings.append([way[i], t.cross(f) * r, f * r, f * -r * flat, 1.0])
			g.loft(rings, seg, {"col": col, "pat": Garb.P_GILT, "w": cf, "tag": tag, "us": 1.0})
		# 몸통: S자로 굽이친 몸이 꼬리로 말린다
		var knots := [[-0.10, 0.60, 0.10, 0.15], [0.16, 0.66, 0.08, 0.17], [0.40, 0.50, 0.04, 0.19], [0.40, 0.24, 0.02, 0.21], [0.12, 0.08, 0.06, 0.22], [-0.20, -0.06, 0.04, 0.21], [-0.40, -0.30, 0.02, 0.19], [-0.24, -0.58, 0.02, 0.16], [0.10, -0.66, 0.02, 0.13], [0.40, -0.52, 0.0, 0.10], [0.46, -0.26, 0.0, 0.07], [0.30, -0.16, 0.02, 0.045], [0.20, -0.28, 0.03, 0.008]]
		var body := []
		for i in 37:
			var f := float(i) / 36.0 * float(knots.size() - 1)
			var k := mini(int(f), knots.size() - 2)
			var at := func(q: int) -> Vector4:
				var e: Array = knots[clampi(q, 0, knots.size() - 1)]
				return Vector4(e[0], e[1], e[2], e[3])
			var p: Vector4 = (at.call(k) as Vector4).cubic_interpolate(at.call(k + 1), at.call(k - 1), at.call(k + 2), f - k)
			body.append([p.x, p.y, p.z, maxf(0.006, p.w)])
		worm.call(body, 10, "dragon")
		# 머리: 뒤통수 · 눈두덩 · 주둥이 · 들린 코, 벌어진 아래턱
		worm.call([[0.04, 0.68, 0.16, 0.02], [0.00, 0.68, 0.17, 0.17], [-0.14, 0.70, 0.19, 0.22], [-0.26, 0.70, 0.20, 0.21], [-0.38, 0.66, 0.19, 0.15], [-0.52, 0.64, 0.18, 0.14], [-0.62, 0.68, 0.18, 0.13], [-0.68, 0.69, 0.18, 0.02]], 10, "gilt")
		worm.call([[-0.10, 0.54, 0.16, 0.03], [-0.16, 0.51, 0.16, 0.10], [-0.32, 0.43, 0.16, 0.085], [-0.48, 0.41, 0.16, 0.065], [-0.54, 0.45, 0.17, 0.01]], 7, "gilt")
		worm.call([[-0.23, 0.80, 0.36, 0.01], [-0.25, 0.79, 0.38, 0.055], [-0.28, 0.77, 0.38, 0.055], [-0.31, 0.76, 0.36, 0.01]], 7, "gilt")
		# 뿔 둘 · 갈기 · 수염
		for e in [[[-0.06, 0.84, 0.24, 0.075], [0.06, 0.98, 0.26, 0.065], [0.24, 1.06, 0.24, 0.050], [0.42, 1.04, 0.20, 0.030], [0.50, 0.96, 0.18, 0.006]], [[-0.18, 0.86, 0.16, 0.065], [-0.10, 1.02, 0.14, 0.055], [0.04, 1.14, 0.12, 0.040], [0.18, 1.18, 0.10, 0.006]],
				[[0.02, 0.76, 0.24, 0.085], [0.18, 0.84, 0.24, 0.070], [0.32, 0.84, 0.20, 0.045], [0.44, 0.76, 0.16, 0.006]], [[0.04, 0.62, 0.26, 0.080], [0.20, 0.62, 0.28, 0.065], [0.34, 0.70, 0.26, 0.006]],
				[[-0.56, 0.60, 0.28, 0.035], [-0.72, 0.52, 0.28, 0.030], [-0.78, 0.36, 0.24, 0.024], [-0.68, 0.26, 0.20, 0.006]]]:
			worm.call(e, 6, "gilt")
		# 등지느러미
		for i in [5, 8, 11, 15, 18, 21, 24]:
			var p: Array = body[i]
			var q: Array = body[i + 1]
			var d := Vector2(float(q[0]) - float(p[0]), float(q[1]) - float(p[1])).normalized()
			var o: Vector2 = Vector2(-d.y, d.x) * (1.0 if i < 13 or i > 22 else -1.0) * float(p[3])
			worm.call([[p[0] + o.x * 0.7, p[1] + o.y * 0.7, 0.10, 0.075], [p[0] + o.x * 1.35 + d.x * 0.04, p[1] + o.y * 1.35 + d.y * 0.04, 0.10, 0.045], [p[0] + o.x * 1.8 + d.x * 0.12, p[1] + o.y * 1.8 + d.y * 0.12, 0.08, 0.004]], 5, "gilt")
		# 다리 셋과 발톱
		for e in [[[0.38, 0.36], [0.66, 0.30], [0.74, 0.10], [0.86, 0.02]], [[-0.22, -0.02], [-0.50, 0.10], [-0.66, -0.04], [-0.78, -0.06]], [[-0.22, -0.52], [-0.48, -0.66], [-0.52, -0.84], [-0.62, -0.92]]]:
			var a: Vector2 = Vector2(e[0][0], e[0][1])
			var b: Vector2 = Vector2(e[1][0], e[1][1])
			var h: Vector2 = Vector2(e[2][0], e[2][1])
			var to := (Vector2(e[3][0], e[3][1]) - h).normalized()
			worm.call([[a.x, a.y, 0.10, 0.14], [lerpf(a.x, b.x, 0.6), lerpf(a.y, b.y, 0.6), 0.14, 0.115], [b.x, b.y, 0.12, 0.080], [lerpf(b.x, h.x, 0.7), lerpf(b.y, h.y, 0.7), 0.08, 0.060], [h.x, h.y, 0.08, 0.080], [h.x + to.x * 0.06, h.y + to.y * 0.06, 0.08, 0.01]], 7, "gilt")
			for k in 3:
				var w := to.rotated((k - 1) * 0.75)
				worm.call([[h.x, h.y, 0.10, 0.050], [h.x + w.x * 0.11, h.y + w.y * 0.11, 0.14, 0.040], [h.x + w.x * 0.19, h.y + w.y * 0.19, 0.06, 0.004]], 5, "gilt")


## 가슴의 비단 매듭 둘: 장군 병마용의 갑옷에 달린 채색 띠 매듭(계급의 표시)
func bows(col: Color) -> void:
	var bw := [["DEF-spine.003", 0.6], ["DEF-spine.002", 0.4]]
	var wf := func(_p, _a, _r): return bw
	var mail := [Garb.hoop(1.415, -0.026, 0.195, 0.158, 0.155), Garb.hoop(1.340, -0.017, 0.198, 0.165, 0.159), Garb.hoop(1.250, -0.005, 0.191, 0.157, 0.151)]
	for sx in [-1.0, 1.0]:
		var at := Garb.skin_at(mail, 1.318, sx * 0.44)
		var c := at + Vector3(0, 0, 0.004)
		for e in [[0.030, 0.012, 0.0135, 1.0], [-0.030, 0.012, 0.0135, 1.0], [0.020, -0.048, 0.0085, 0.86], [-0.016, -0.052, 0.0085, 0.86]]:
			var tip := c + Vector3(e[0], e[1], 0.002)
			var d := tip - c
			var u := d.cross(Vector3.BACK).normalized() * float(e[2])
			g.loft([[c, u * 0.30, Vector3(0, 0, 0.006), Vector3(0, 0, -0.004), 0.8], [c + d * 0.45, u * 0.95, Vector3(0, 0, 0.008), Vector3(0, 0, -0.004), e[3]], [c + d * 0.85, u, Vector3(0, 0, 0.007), Vector3(0, 0, -0.004), e[3]], [tip, u * 0.55, Vector3(0, 0, 0.003), Vector3(0, 0, -0.003), 0.8]], 8,
				{"col": col, "pat": Garb.P_CLOTH, "w": wf, "us": 0.05})
		g.loft([[c - Vector3(0, 0, 0.004), Vector3(0.008, 0, 0), Vector3(0, 0.008, 0), Vector3(0, -0.008, 0), 0.8], [c + Vector3(0, 0, 0.007), Vector3(0.0085, 0, 0), Vector3(0, 0.0085, 0), Vector3(0, -0.0085, 0), 1.0], [c + Vector3(0, 0, 0.012), Vector3(0.001, 0, 0), Vector3(0, 0.001, 0), Vector3(0, -0.001, 0), 1.0]], 8,
			{"col": col.darkened(0.2), "pat": Garb.P_CLOTH, "w": wf, "us": 0.05})


## 옷자락 밑으로 한 뼘 보이는 속치마
func petticoat(col: Color, hem: float, from: float) -> void:
	var wf := func(p: Vector3, _a, _r): return Garb.w_skirt(p, 0.9, 1.03, from)
	g.loft([Garb.hoop(from + 0.10, 0.0, 0.222, 0.198, 0.198, 0.55), Garb.hoop(from + 0.02, 0.003, 0.236, 0.212, 0.212, 0.72), Garb.hoop(hem, 0.004, 0.242, 0.218, 0.218, 0.95)], 40,
		{"col": col, "pat": Garb.P_CLOTH, "w": wf, "n": 2.1, "us": 1.35, "fold": [9.0, 0.05, 0.06, 0.064]})


## 장화: 종아리를 덮는 가죽, 목의 비단 띠와 발목을 동인 끈
func boots(col: Color, top: Color) -> void:
	for sx in [1.0, -1.0]:
		var cx: float = sx * 0.093
		g.loft(Garb.fine([Garb.hoop(0.440, -0.028, 0.0680, 0.0710, 0.0790, 0.9, cx), Garb.hoop(0.360, -0.044, 0.0695, 0.0710, 0.0830, 1.0, cx), Garb.hoop(0.270, -0.046, 0.0610, 0.0640, 0.0730, 1.0, cx), Garb.hoop(0.190, -0.045, 0.0520, 0.0570, 0.0620, 0.95, cx),
			Garb.hoop(0.125, -0.041, 0.0500, 0.0610, 0.0600, 0.9, cx), Garb.hoop(0.080, -0.036, 0.0500, 0.0680, 0.0580, 0.70, cx)]), 16, {"col": col, "pat": Garb.P_LEATHER, "w": Garb.w_leg, "us": 0.35, "fold": [3.0, 0.0, 0.0, 0.02, 0.03, 0.04, 0.05, 0.05, 0.04, 0.02, 0.0]})
		g.loft([Garb.hoop(0.470, -0.020, 0.0680, 0.0700, 0.0780, 0.6, cx), Garb.hoop(0.467, -0.020, 0.0750, 0.0770, 0.0855, 1.0, cx), Garb.hoop(0.428, -0.030, 0.0745, 0.0770, 0.0855, 0.95, cx), Garb.hoop(0.425, -0.030, 0.0670, 0.0700, 0.0780, 0.6, cx)], 16,
			{"col": top.darkened(0.15), "pat": Garb.P_SILK, "w": Garb.w_leg, "us": 0.4})
		g.loft([Garb.hoop(0.176, -0.044, 0.0500, 0.0550, 0.0580, 0.6, cx), Garb.hoop(0.174, -0.044, 0.0555, 0.0605, 0.0635, 1.0, cx), Garb.hoop(0.156, -0.043, 0.0550, 0.0610, 0.0635, 1.0, cx), Garb.hoop(0.154, -0.043, 0.0490, 0.0550, 0.0575, 0.6, cx)], 14,
			{"col": col.darkened(0.45), "pat": Garb.P_LEATHER, "w": Garb.w_leg, "us": 0.4})


## 팔뚝 가리개: 갑옷 조각과 두 끝의 띠
func vambraces(pat: float) -> void:
	for sx in [1.0, -1.0]:
		g.loft([Garb.cuff(sx, 0.580, 0.0530, 0.0560, 0.0560), Garb.cuff(sx, 0.660, 0.0485, 0.0500, 0.0520), Garb.cuff(sx, 0.738, 0.0400, 0.0420, 0.0460, 0.92)], 16,
			{"col": l["armor"], "pat": pat, "w": Garb.w_arm, "us": 10.0, "vs": 33.0 if pat == Garb.P_SCALE else 24.0})
		for x in [0.578, 0.728]:
			var r: float = 0.0545 if x < 0.6 else 0.0415
			g.loft([Garb.cuff(sx, x - 0.008, r - 0.003, r, r, 0.6), Garb.cuff(sx, x - 0.006, r + 0.004, r + 0.007, r + 0.007), Garb.cuff(sx, x + 0.010, r + 0.003, r + 0.006, r + 0.006), Garb.cuff(sx, x + 0.012, r - 0.004, r - 0.001, r - 0.001, 0.6)], 16,
				{"col": l["edge"], "pat": Garb.P_GILT, "w": Garb.w_arm, "us": 0.3})


## 허리에 감은 비단 띠(가죽 띠 위아래로 드러난다)
func sash(col: Color) -> void:
	var wf := func(p: Vector3, _a, _r): return Garb.w_spine(p.y, 1)
	g.loft([Garb.hoop(1.106, -0.001, 0.187, 0.154, 0.152, 0.6), Garb.hoop(1.101, -0.001, 0.1955, 0.1625, 0.1605), Garb.hoop(1.050, -0.003, 0.1990, 0.1660, 0.1640), Garb.hoop(0.988, -0.005, 0.2035, 0.1735, 0.1715), Garb.hoop(0.983, -0.005, 0.195, 0.165, 0.163, 0.55)], 32,
		{"col": col, "pat": Garb.P_SILK, "w": wf, "n": 2.35, "us": 1.1, "fold": [7.0, 0.0, 0.010, 0.0, 0.012, 0.0]})


## 띠에 박은 청동 장식
func plaques(col: Color) -> void:
	for a in [0.52, 0.92, -0.52, -0.92, 1.45, -1.45]:
		var e: Array = on(over, 1.037, a)
		var n: Vector3 = e[1]
		n = Vector3(n.x, 0, n.z).normalized()
		var side := Vector3.UP.cross(n)
		g.box((e[0] as Vector3) + n * 0.0035, Vector3(0.030, 0.030, 0.008), Basis(side, Vector3.UP, n), col, Garb.P_GILT, [["DEF-hips", 0.8], ["DEF-spine.001", 0.2]])


## 앞에서 매듭지어 늘어뜨린 띠 자락 둘과 옥 노리개
func tails_of_sash(col: Color, y0 := 1.020, ln := 0.44) -> void:
	var wf := func(p: Vector3, _a, _r): return Garb.w_skirt(p, 0.86, 1.03, 0.47)
	var hang := Garb.HANG if l.get("long", false) else 0.0
	for e in [[-0.30, -0.20, 1.0], [-0.46, -0.56, 0.86]]:
		var pts := []
		for k in 17:
			var t := float(k) / 16.0
			var a: float = lerpf(e[0], e[1], smoothstep(0.0, 1.0, t)) + 0.03 * sin(t * 7.0)
			var q: Array = on(over, y0 - ln * float(e[2]) * t, a)
			pts.append([(q[0] as Vector3) + (q[1] as Vector3) * (0.012 + 0.010 * sin(t * 5.0) * sin(t * 5.0)), q[1], lerpf(0.017, 0.030, smoothstep(0.0, 0.5, t)), 0.0035 if k < 16 else 0.001, 1.0 - 0.15 * sin(t * 9.0) * sin(t * 9.0)])
		band(pts, {"col": col, "w": wf, "pat": Garb.P_SILK + hang, "us": 0.12})
	# 매듭
	var kn: Array = on(over, 1.030, -0.36)
	var c: Vector3 = (kn[0] as Vector3) + (kn[1] as Vector3) * 0.022
	g.loft([Garb.hoop(c.y + 0.030, c.z, 0.004, 0.004, 0.004, 0.8, c.x), Garb.hoop(c.y + 0.020, c.z, 0.026, 0.016, 0.016, 1.0, c.x), Garb.hoop(c.y - 0.012, c.z, 0.030, 0.018, 0.018, 1.0, c.x), Garb.hoop(c.y - 0.030, c.z, 0.006, 0.006, 0.006, 0.7, c.x)], 10,
		{"col": col, "pat": Garb.P_CLOTH, "w": func(_p, _a, _r): return [["DEF-hips", 1.0]], "us": 0.1})


## 옥 노리개: 끈 · 둥근 옥(가운데가 뚫렸다) · 술
func pendant(a: float, tassel: Color, out := 0.0) -> void:
	var hang := Garb.HANG if l.get("long", false) or l.get("lady", false) else 0.0
	var bw := [["DEF-hips", 1.0]]
	var wf := func(_p, _a, _r): return bw
	var e: Array = on(over, 0.880, a)
	var n: Vector3 = Vector3((e[1] as Vector3).x, 0, (e[1] as Vector3).z).normalized()
	var side := Vector3.UP.cross(n)
	var c: Vector3 = (e[0] as Vector3) + n * (0.016 + out)
	var top: Vector3 = (on(over, 1.020, a)[0] as Vector3) + n * (0.014 + out * 0.6)
	g.loft([[top, side * 0.0035, n * 0.0035, n * -0.0035, 1.0], [c + Vector3(0, 0.030, 0), side * 0.0035, n * 0.0035, n * -0.0035, 1.0]], 5, {"col": tassel, "pat": Garb.P_BARE + hang, "w": wf})
	var rs := []
	for i in 17:
		var t := TAU * float(i) / 16.0
		var d := side * sin(t) + Vector3.UP * cos(t)
		rs.append([c + d * 0.021, n * 0.0045, d * 0.0100, d * -0.0100, 1.0])
	g.loft(rs, 8, {"col": JADE, "pat": Garb.P_GILT + hang, "w": wf, "n": 2.8})
	var tz := c - Vector3(0, 0.030, 0)
	g.loft([Garb.hoop(tz.y + 0.004, tz.z, 0.005, 0.005, 0.005, 0.8, tz.x), Garb.hoop(tz.y - 0.012, tz.z, 0.010, 0.010, 0.010, 1.0, tz.x), Garb.hoop(tz.y - 0.110, tz.z + 0.004, 0.015, 0.012, 0.012, 1.0, tz.x), Garb.hoop(tz.y - 0.112, tz.z + 0.004, 0.003, 0.003, 0.003, 0.5, tz.x)], 8,
		{"col": tassel, "pat": Garb.P_HAIRS + hang, "w": wf, "us": 0.08})


# ------------------------------------------------------------------ 망토의 목두리
## 목을 두른 천의 가운데 줄. u: -1 앞 오른쪽 … 0 등 뒤 … 1 앞 왼쪽
static func roll_at(u: float) -> Vector3:
	var s := clampf(absf(u), 0.0, 1.0)
	var p: Vector3
	var way := [Vector3(0.0, 1.553, -0.170), Vector3(0.082, 1.549, -0.158), Vector3(0.142, 1.537, -0.108), Vector3(0.163, 1.522, -0.040), Vector3(0.146, 1.500, 0.036), Vector3(0.104, 1.472, 0.098), Vector3(0.074, 1.446, 0.130)]
	var f := s * float(way.size() - 1)
	var k := mini(int(f), way.size() - 2)
	var pre: Vector3 = way[k - 1] if k > 0 else Vector3(-(way[1] as Vector3).x, (way[1] as Vector3).y, (way[1] as Vector3).z)
	p = (way[k] as Vector3).cubic_interpolate(way[k + 1], pre, way[mini(way.size() - 1, k + 2)], f - k)
	return Vector3(p.x * signf(u) if u != 0.0 else 0.0, p.y, p.z)


## 망토를 거는 목두리: 두 겹으로 만 천과 가슴 앞의 청동 고리 둘, 그 사이의 끈
func mantle(col: Color, clasp: Color) -> void:
	var wf := func(p: Vector3, _a, _r):
		var s := smoothstep(0.10, 0.17, absf(p.x)) * 0.35
		return [["DEF-spine.003", 1.0 - s], ["DEF-shoulder." + ("L" if p.x > 0.0 else "R"), s]]
	for layer in 2:
		var rings := []
		for i in 37:
			var u := -1.0 + 2.0 * float(i) / 36.0
			var p := roll_at(u)
			var fat := lerpf(0.030, 0.015, pow(absf(u), 1.5)) * (1.0 + 0.10 * sin(i * 1.7))
			var ax := (roll_at(minf(1.0, u + 0.03)) - roll_at(maxf(-1.0, u - 0.03))).normalized()
			var out := (Vector3(p.x, 0.0, p.z + 0.030)).normalized()
			out = (out - ax * out.dot(ax)).normalized()
			var up := ax.cross(out)
			if up.y < 0.0:
				up = -up
			if layer == 0:
				rings.append([p - up * 0.010, out * fat, up * fat * 0.80, up * -fat * 0.95, 1.0])
			else:
				rings.append([p + up * fat * 0.62 - out * fat * 0.55, out * fat * 0.72, up * fat * 0.62, up * -fat * 0.62, 0.92])
		g.loft(rings, 12, {"col": col, "pat": Garb.P_CLOTH, "w": wf, "us": 0.18, "fold": [2.0, 0.05, 0.08, 0.02, 0.07, 0.03]})
	var cw := [["DEF-spine.003", 1.0]]
	var cf := func(_p, _a, _r): return cw
	var dragon: bool = (l.get("wear", {}) as Dictionary).get("dragon", false)
	if dragon:
		dragons(clasp, cf)
	for sx in ([] if dragon else [-1.0, 1.0]):
		var c := roll_at(sx) + Vector3(0, -0.002, 0.012)
		var n := Vector3(sx * 0.28, 0.12, 1.0).normalized()
		var u := n.cross(Vector3.UP).normalized()
		var v := u.cross(n)
		g.loft([[c - n * 0.010, u * 0.018, v * 0.018, v * -0.018, 0.7], [c, u * 0.021, v * 0.021, v * -0.021, 1.0], [c + n * 0.005, u * 0.017, v * 0.017, v * -0.017, 1.1], [c + n * 0.007, u * 0.007, v * 0.007, v * -0.007, 0.8], [c + n * 0.010, u * 0.001, v * 0.001, v * -0.001, 1.2]], 14,
			{"col": clasp, "pat": Garb.P_GILT, "w": cf})
	var cord := []
	for i in 11:
		var t := float(i) / 10.0
		var x := lerpf(-0.060, 0.060, t)
		cord.append([Vector3(x, 1.438 - 0.016 * sin(PI * t), 0.142 + 0.010 * sin(PI * t)), Vector3(0, 0.0045, 0), Vector3(0, 0, 0.0045), Vector3(0, 0, -0.0045), 1.0])
	g.loft(cord, 6, {"col": clasp.darkened(0.15), "pat": Garb.P_BRAID, "w": cf, "us": 3.0, "vs": 60.0})


# ------------------------------------------------------------------ 긴 옷의 문사
const GOWN := [[1.060, -0.004, 0.150, 0.122, 0.120], [1.030, -0.006, 0.168, 0.140, 0.140], [0.950, -0.007, 0.192, 0.166, 0.164], [0.840, -0.005, 0.212, 0.188, 0.186], [0.700, 0.0, 0.230, 0.210, 0.210],
	[0.550, 0.004, 0.248, 0.231, 0.233], [0.400, 0.007, 0.267, 0.252, 0.257], [0.260, 0.009, 0.286, 0.273, 0.281], [0.140, 0.011, 0.302, 0.289, 0.300]]


const LEGS := [0.098, 0.080, 0.072]      # 치마가 감싸는 다리의 굵기(엉덩이 · 무릎 · 발목)


## 긴 치맛자락 한 겹. cut = 본(위에서 아래로), hem = 아래 끝, gap = 겉자락보다 안으로 들인 만큼, folds = [주름 수, 밑단의 깊이]. 움직임은 drape.gd
func skirt(cut: Array, from: float, hem: float, gap: float, col: Color, pat: float, folds: Array) -> void:
	var at := func(y: float) -> Array:
		var i := 0
		while i < cut.size() - 2 and y < float(cut[i + 1][0]):
			i += 1
		var t := (float(cut[i][0]) - y) / (float(cut[i][0]) - float(cut[i + 1][0]))      # 본의 끝보다 아래는 그대로 늘여 간다
		var e := []
		for c in 5:
			e.append(lerpf(cut[i][c], cut[i + 1][c], t))
		var in_by := gap + (0.040 * smoothstep(hem + 0.05, from, y) if gap > 0.0 else 0.0)      # 속자락의 위 끝은 깊이 들여, 겉자락이 당겨져도 비치지 않게
		return Garb.hoop(y, e[1], float(e[2]) - in_by, float(e[3]) - in_by, float(e[4]) - in_by, 0.6 if gap > 0.0 and y > hem + 0.10 else 1.0)
	var n := maxi(4, int((from - hem) / 0.055))
	var rings := []
	var deep := [folds[0]]
	for r in n + 1:
		var y := lerpf(from, hem, float(r) / float(n))
		rings.append(at.call(y))
		deep.append(float(folds[1]) * pow(clampf((float(cut[0][0]) - y) / (float(cut[0][0]) - float(cut[-1][0])), 0.0, 1.0), 1.1))
	var wf := func(_p, _a, _r): return [["DEF-hips", 1.0]]
	g.loft(rings, 56, {"col": col, "pat": pat + Garb.HANG, "w": wf, "n": 2.1, "us": 1.6, "fold": deep})


func gown(cloth: Color, inner: Color) -> void:
	skirt(GOWN, 0.300, 0.095, 0.012, inner, Garb.P_LINEN, [11.0, 0.058])
	skirt(GOWN, 1.060, 0.140, 0.0, cloth, Garb.P_ROBE, [11.0, 0.058])


## 넓은 소매: 팔꿈치부터 벌어져 아래로 늘어진다(처지는 쪽은 -Z — 팔을 앞으로 들면 아래)
func wide_sleeves(cloth: Color, cuff_col: Color, inner: Color) -> void:
	var wf := func(p: Vector3, a, r): return Garb.w_arm(Vector3(clampf(p.x, -0.70, 0.70), p.y, p.z), a, r)
	for sx in [1.0, -1.0]:
		g.loft([Garb.cuff(sx, 0.560, 0.050, 0.054, 0.056, 0.6), Garb.cuff(sx, 0.690, 0.046, 0.048, 0.054, 0.9), Garb.cuff(sx, 0.738, 0.044, 0.046, 0.052, 1.0)], 14, {"col": inner, "pat": Garb.P_LINEN, "w": wf, "us": 0.3})
		var rings := [Garb.cuff(sx, 0.095, 0.034, 0.050, 0.052, 0.72), Garb.cuff(sx, 0.140, 0.050, 0.078, 0.074, 0.90), Garb.cuff(sx, 0.185, 0.060, 0.084, 0.080), Garb.cuff(sx, 0.250, 0.068, 0.082, 0.082), Garb.cuff(sx, 0.330, 0.071, 0.080, 0.082, 1.0, 0.0, -0.002),
			Garb.cuff(sx, 0.410, 0.069, 0.076, 0.087, 0.96, 0.0, -0.008), Garb.cuff(sx, 0.480, 0.073, 0.080, 0.104, 1.0, 0.0, -0.022), Garb.cuff(sx, 0.550, 0.081, 0.088, 0.130, 1.0, 0.0, -0.046), Garb.cuff(sx, 0.620, 0.089, 0.096, 0.160, 1.0, 0.0, -0.076), Garb.cuff(sx, 0.672, 0.095, 0.102, 0.180, 1.0, 0.0, -0.096)]
		g.loft(Garb.fine(rings), 22, {"col": cloth, "pat": Garb.P_LINEN + Garb.DROOP, "w": wf, "us": 0.62, "fold": [4.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.01, 0.02, 0.03, 0.035, 0.04, 0.045, 0.05, 0.055, 0.055, 0.055, 0.055, 0.055, 0.055, 0.055, 0.055]})
		g.loft([Garb.cuff(sx, 0.668, 0.096, 0.103, 0.181, 0.7, 0.0, -0.096), Garb.cuff(sx, 0.671, 0.099, 0.106, 0.185, 1.0, 0.0, -0.096), Garb.cuff(sx, 0.712, 0.102, 0.109, 0.193, 1.0, 0.0, -0.104), Garb.cuff(sx, 0.714, 0.097, 0.104, 0.187, 0.7, 0.0, -0.104)], 22,
			{"col": cuff_col, "pat": Garb.P_SILK + Garb.DROOP, "w": wf, "us": 0.62, "fold": [4.0, 0.055]})


## 치마 밑으로 보이는 바지: 무릎 아래만(위는 치마가 덮는다)
func shins(col: Color, fat := 1.0) -> void:
	for sx in [1.0, -1.0]:
		var cx: float = sx * 0.092
		var rings := []
		for e in [[0.560, -0.002, 0.064, 0.066, 0.066], [0.440, -0.012, 0.062, 0.063, 0.063], [0.300, -0.025, 0.058, 0.060, 0.062], [0.180, -0.034, 0.050, 0.056, 0.058], [0.105, -0.040, 0.054, 0.066, 0.062], [0.092, -0.040, 0.044, 0.056, 0.052]]:
			rings.append(Garb.hoop(e[0], e[1], float(e[2]) * fat, float(e[3]) * fat, float(e[4]) * fat, 1.0, cx))
		g.loft(rings, 14, {"col": col, "pat": Garb.P_LINEN, "w": Garb.w_leg, "us": 0.4, "fold": [4.0, 0.0, 0.02, 0.03, 0.03, 0.03, 0.0]})


func scholar() -> void:
	var cloth: Color = l["cloth"]
	var trim: Color = l["trim"]
	var inner := CREAM.darkened(0.10)
	shins(CREAM.darkened(0.25), 0.88)
	g.tunic(1.02, Garb.P_LINEN)
	under_neck()
	gown(cloth, inner)
	lapels(l["collar"], true)
	wide_sleeves(cloth, l["collar"], inner)
	var wf := func(p: Vector3, _a, _r): return Garb.w_spine(p.y, 1)
	# 넓은 비단 띠와 그 위의 가는 끈
	g.loft([Garb.hoop(1.124, 0.001, 0.186, 0.148, 0.146, 0.6), Garb.hoop(1.120, 0.001, 0.1985, 0.1605, 0.1585), Garb.hoop(1.060, -0.002, 0.1965, 0.1610, 0.1590), Garb.hoop(1.000, -0.005, 0.1995, 0.1700, 0.1680), Garb.hoop(0.996, -0.005, 0.186, 0.158, 0.156, 0.55)], 32,
		{"col": trim, "pat": Garb.P_SILK, "w": wf, "n": 2.3, "us": 1.1, "fold": [7.0, 0.0, 0.006, 0.0, 0.008, 0.0]})
	g.loft([Garb.hoop(1.070, -0.002, 0.196, 0.161, 0.159, 0.7), Garb.hoop(1.066, -0.002, 0.2030, 0.1675, 0.1655), Garb.hoop(1.048, -0.002, 0.2030, 0.1675, 0.1655), Garb.hoop(1.044, -0.002, 0.196, 0.161, 0.159, 0.7)], 32, {"col": l["collar"], "pat": Garb.P_BRAID, "w": wf, "n": 2.3, "us": 40.0, "vs": 40.0})
	tails_of_sash(trim, 1.040, 0.62)
	pendant(0.62, l["collar"])


# ------------------------------------------------------------------ 갑옷 없는 사람(아이 · 백성 · 그림자극의 인형)
func plain() -> void:
	var cloth: Color = l["cloth"]
	var robe: float = l.get("robe", 1.0)
	g.legs(cloth.darkened(0.35).lerp(Color(0.24, 0.21, 0.17), 0.5), Color(0.30, 0.27, 0.23))
	g.tunic(1.04, Garb.P_CLOTH)
	under_neck()
	lapels(l["collar"], true)
	g.sleeves(1.06)
	g.bracers(cloth.darkened(0.35))
	if robe > 0.0:
		g.skirt(lerpf(0.78, 0.47, robe), 1.02)
	g.belt((l["trim"] as Color).darkened(0.35), false, false)
