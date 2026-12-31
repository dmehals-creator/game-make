extends RefCounted
## 무기와 방패와 살통: 병사 무리와 장수가 함께 쓴다(겉면은 garb.gd의 loft로 짓는다).
## 무기의 자리: +Z 날이 향하는 쪽, Y 날의 너비, X 두께. 손아귀가 원점. at = 붙일 자리.

const Garb = preload("res://src/render/garb.gd")
const LACQUER := Color(0.20, 0.115, 0.085)      # 옻칠한 자루
const IRON := Color(0.56, 0.57, 0.57)
const BRONZE := Color(0.62, 0.47, 0.25)
const THREAD := Color(0.085, 0.070, 0.065)

var g                       # garb.gd (겉면 짓기)
var at := Transform3D()
var bw := []                # 묶을 뼈


func _init(garb, place: Transform3D, bones: Array) -> void:
	g = garb
	at = place
	bw = bones


func _w(_p, _a, _r) -> Array:
	return bw


## 자루를 따라 선 고리: 가운데 (x, y, z), 두께 rx, 너비 앞(+Y) yf · 뒤(-Y) yb
func ring(z: float, rx: float, yf: float, yb := -1.0, k := 1.0, x := 0.0, y := 0.0) -> Array:
	var b := at.basis
	return [at * Vector3(x, y, z), b * Vector3(rx, 0, 0), b * Vector3(0, yf, 0), b * Vector3(0, -(yf if yb < 0.0 else yb), 0), k]


## 옆으로(+Y) 뻗은 날의 고리: 가운데 (0, y, z), 두께 rx, 너비 앞(+Z) · 뒤(-Z)
func side(y: float, z: float, rx: float, zf: float, zb: float, k := 1.0) -> Array:
	var b := at.basis
	return [at * Vector3(0, y, z), b * Vector3(rx, 0, 0), b * Vector3(0, 0, zf), b * Vector3(0, 0, -zb), k]


func put(rings: Array, seg: int, col: Color, pat: float, more := {}) -> void:
	var opt := {"col": col, "pat": pat, "w": _w}
	opt.merge(more, true)
	g.loft(rings, seg, opt)


func bar(c: Vector3, s: Vector3, col: Color, pat := Garb.P_BARE, turn := Basis()) -> void:
	g.box(at * c, s, at.basis * turn, col, pat, bw)


## 극(戟): 찌르는 창끝과 옆으로 뻗은 날. ln = 자루 앞 길이, back = 뒤 길이
func halberd(tassel: Color, tint := 1.0, ln := 1.62, back := 0.90, wood := LACQUER) -> void:
	var n: int = g.n3(3, 6, 10)
	put([ring(-back, 0.0165, 0.0165), ring(ln + 0.10, 0.0150, 0.0150)], n, wood, Garb.P_WOOD, {"us": 0.10})
	if g.q > 0:
		put([ring(-back - 0.055, 0.004, 0.004), ring(-back - 0.02, 0.0185, 0.0185), ring(-back + 0.09, 0.0195, 0.0195), ring(-back + 0.092, 0.015, 0.015)], n, BRONZE, Garb.P_BARE)
		put([ring(ln - 0.34, 0.0185, 0.0185), ring(ln - 0.14, 0.0190, 0.0190)], n, THREAD, Garb.P_WRAPS, {"us": 0.1, "vs": 4.0})
		put([ring(-0.12, 0.0190, 0.0190), ring(0.16, 0.0190, 0.0190)], n, THREAD.lightened(0.05), Garb.P_WRAPS, {"us": 0.1, "vs": 3.0})
	# 창끝: 마름모 단면
	var tip := [ring(ln + 0.02, 0.010, 0.018), ring(ln + 0.12, 0.0085, 0.017), ring(ln + 0.15, 0.0080, 0.028), ring(ln + 0.24, 0.0070, 0.026), ring(ln + 0.42, 0.0010, 0.001)]
	put([tip[0], tip[2], tip[4]] if g.q == 0 else tip, 4, IRON, Garb.P_BLADE)
	# 옆 날(援): 끝이 조금 숙은 낫 모양
	var arm := [side(-0.030, ln + 0.045, 0.0075, 0.018, 0.020), side(0.040, ln + 0.050, 0.0075, 0.021, 0.024), side(0.130, ln + 0.054, 0.0065, 0.020, 0.021), side(0.215, ln + 0.046, 0.0050, 0.015, 0.014), side(0.285, ln + 0.022, 0.0010, 0.001, 0.001)]
	put([arm[0], arm[2], arm[4]] if g.q == 0 else arm, 4, IRON, Garb.P_BLADE)
	if g.q > 0:
		# 자루에 댄 날(胡)과 동여맨 끈
		put([ring(ln + 0.045, 0.0060, 0.016, 0.016, 1.0, 0.0, 0.024), ring(ln - 0.06, 0.0055, 0.013, 0.013, 1.0, 0.0, 0.024), ring(ln - 0.155, 0.0010, 0.004, 0.004, 1.0, 0.0, 0.020)], 4, IRON, Garb.P_BLADE)
	# 술
	var tz := ln - 0.10
	var ts := [ring(tz + 0.02, 0.014, 0.014, -1.0, 0.8), ring(tz - 0.01, 0.030, 0.030), ring(tz - 0.07, 0.037, 0.037), ring(tz - 0.145, 0.028, 0.028, -1.0, 0.85), ring(tz - 0.150, 0.010, 0.010, -1.0, 0.6)]
	put([ts[0], ts[2], ts[4]] if g.q == 0 else ts, g.n3(4, 7, 12), tassel, Garb.P_HAIRS, {"tint": tint, "us": 0.20})


## 명령 깃발의 자루: 옻칠한 긴 자루, 청동 창끝과 붉은 술, 물미
func pole(fit_col := BRONZE, tassel := Color(0.55, 0.12, 0.10)) -> void:
	var n: int = g.n3(4, 7, 12)
	put([ring(-1.00, 0.0185, 0.0185), ring(2.06, 0.0165, 0.0165)], n, LACQUER, Garb.P_WOOD, {"us": 0.12})
	put([ring(-1.08, 0.004, 0.004), ring(-1.02, 0.022, 0.022), ring(-0.90, 0.024, 0.024), ring(-0.898, 0.018, 0.018)], n, fit_col, Garb.P_GILT)
	for z in [1.22, 2.00]:
		put([ring(z - 0.012, 0.018, 0.018), ring(z - 0.010, 0.026, 0.026), ring(z + 0.012, 0.026, 0.026), ring(z + 0.014, 0.018, 0.018)], n, fit_col, Garb.P_GILT)
	put([ring(2.02, 0.020, 0.020), ring(2.07, 0.024, 0.024), ring(2.09, 0.013, 0.017), ring(2.13, 0.010, 0.036), ring(2.18, 0.009, 0.032), ring(2.27, 0.001, 0.001)], 6, fit_col, Garb.P_GILT)
	put([ring(2.075, 0.016, 0.016, -1.0, 0.8), ring(2.04, 0.036, 0.036), ring(1.97, 0.044, 0.044), ring(1.89, 0.034, 0.034, -1.0, 0.85), ring(1.885, 0.010, 0.010, -1.0, 0.6)], n, tassel, Garb.P_HAIRS, {"us": 0.22})


## 군기의 깃대: 밑이 원점, 길이 h. 끝에는 붉은 술과 청동 창끝
func mast(h: float) -> void:
	put([ring(0.0, 0.040, 0.040), ring(h, 0.029, 0.029)], 7, Color(0.23, 0.15, 0.10), Garb.P_WOOD, {"us": 0.2})
	put([ring(h - 0.02, 0.030, 0.030), ring(h, 0.046, 0.046), ring(h + 0.05, 0.040, 0.040), ring(h + 0.08, 0.020, 0.030), ring(h + 0.14, 0.013, 0.058), ring(h + 0.21, 0.012, 0.050), ring(h + 0.36, 0.001, 0.001)], 6, BRONZE, Garb.P_BARE)
	put([ring(h + 0.01, 0.020, 0.020, -1.0, 0.8), ring(h - 0.03, 0.058, 0.058), ring(h - 0.12, 0.070, 0.070), ring(h - 0.24, 0.050, 0.050, -1.0, 0.8), ring(h - 0.245, 0.012, 0.012, -1.0, 0.5)], 7, Color(0.55, 0.12, 0.10), Garb.P_HAIRS, {"us": 0.22})


## 고리칼(環首刀) · 검: 날의 길이 ln
func sword(ln := 0.80, wide := 0.023, fit_col := BRONZE, wrap := THREAD, pommel := Color(0, 0, 0, 0)) -> void:
	var n: int = g.n3(4, 6, 10)
	put([ring(-0.115, 0.0130, 0.0165), ring(0.0, 0.0140, 0.0180), ring(0.075, 0.0130, 0.0165)], n, wrap, Garb.P_WRAPS, {"us": 0.1, "vs": 3.4})
	put([ring(0.070, 0.006, 0.012), ring(0.074, 0.018, 0.044), ring(0.092, 0.019, 0.046), ring(0.100, 0.008, 0.020)], n, fit_col, Garb.P_GILT if g.q == 2 else Garb.P_BARE, {"n": 3.0})
	var bl := [ring(0.090, 0.0070, wide), ring(0.090 + ln * 0.62, 0.0060, wide * 0.92), ring(0.090 + ln * 0.93, 0.0045, wide * 0.80), ring(0.090 + ln, 0.0008, 0.0010)]
	put([bl[0], bl[3]] if g.q == 0 else bl, 4, IRON, Garb.P_BLADE)
	if g.q > 0:
		# 고리
		var c := Vector3(0, 0, -0.143)
		var rs := []
		var m: int = g.n3(5, 7, 12)
		for i in m + 1:
			var a := TAU * float(i) / float(m)
			var d := Vector3(0, sin(a), cos(a))
			rs.append([at * (c + d * 0.024), at.basis * Vector3(0.0065, 0, 0), at.basis * (d * 0.0065), at.basis * (d * -0.0065), 1.0])
		put(rs, 4 if g.q < 2 else 8, pommel if pommel.a > 0.0 else fit_col, Garb.P_GILT if g.q == 2 else Garb.P_BARE)


# ---------- 장수들의 무기(12/31 M4-9). 누가 무엇을 쥐는지는 arms.gd ----------
## 날이 한쪽에만 있는 것(과 · 도끼 · 고리칼)은 -Y가 날 쪽이다: 내리칠 때는 아래, 오른쪽에서 왼쪽으로 쓸 때는 앞이 된다(doll.gd의 _solve_arm)

## 긴 자루: 옻칠한 나무에 물미 · 감은 끈 · 마디쇠. ln = 앞 길이, back = 뒤 길이
func shaft(ln: float, back: float, wood := LACQUER, fit := BRONZE, r := 0.0165) -> void:
	var n: int = g.n3(3, 6, 10)
	put([ring(-back, r, r), ring(ln, r * 0.92, r * 0.92)], n, wood, Garb.P_WOOD, {"us": 0.10})
	put([ring(-back - 0.070, 0.004, 0.004), ring(-back - 0.025, r * 1.18, r * 1.18), ring(-back + 0.10, r * 1.24, r * 1.24), ring(-back + 0.102, r * 0.9, r * 0.9)], n, fit, Garb.P_GILT)
	put([ring(-0.13, r * 1.18, r * 1.18), ring(0.17, r * 1.18, r * 1.18)], n, THREAD.lightened(0.05), Garb.P_WRAPS, {"us": 0.1, "vs": 3.0})
	for z in [0.38, ln - 0.40]:
		put([ring(z - 0.014, r, r), ring(z - 0.011, r * 1.36, r * 1.36), ring(z + 0.011, r * 1.36, r * 1.36), ring(z + 0.014, r, r)], n, fit, Garb.P_GILT)


## 술: 자루 z에 맨 말총
func tassel(z: float, col: Color, k := 1.0, tint := 1.0) -> void:
	put([ring(z + 0.02, 0.014, 0.014, -1.0, 0.8), ring(z - 0.01, 0.032 * k, 0.032 * k), ring(z - 0.07, 0.041 * k, 0.041 * k), ring(z - 0.150, 0.032 * k, 0.032 * k, -1.0, 0.85), ring(z - 0.156, 0.010, 0.010, -1.0, 0.6)], 12, col, Garb.P_HAIRS, {"tint": tint, "us": 0.20})


## 창(矛): 청동 통에 꽂은 잎 모양의 쇠날. 끝까지의 길이를 돌려준다
func lance(red: Color, ln := 1.60, back := 0.88, wood := LACQUER, blade := IRON, fit := BRONZE, k := 1.0) -> float:
	shaft(ln, back, wood, fit)
	tassel(ln - 0.13, red)
	put([ring(ln - 0.10, 0.0165, 0.0165), ring(ln - 0.095, 0.0215, 0.0215), ring(ln + 0.02, 0.0190, 0.0205), ring(ln + 0.07, 0.0120, 0.0190)], 10, fit, Garb.P_GILT)
	put([ring(ln + 0.045, 0.0110, 0.015), ring(ln + 0.085, 0.0110, 0.030 * k), ring(ln + 0.150, 0.0100, 0.041 * k), ring(ln + 0.215, 0.0090, 0.039 * k), ring(ln + 0.340, 0.0065, 0.024 * k), ring(ln + 0.470, 0.0010, 0.001)], 4, blade, Garb.P_BLADE)
	return ln + 0.47


## 긴 피(長鈹): 자루 끝에 단 짧은 검. 칼막이가 그대로 있다
func glaive(red: Color, ln := 1.42, back := 0.92, wood := LACQUER) -> float:
	shaft(ln, back, wood)
	put([ring(ln - 0.22, 0.0195, 0.0195), ring(ln - 0.02, 0.0200, 0.0200)], 10, THREAD, Garb.P_WRAPS, {"us": 0.1, "vs": 4.0})
	tassel(ln - 0.24, red, 0.8)
	put([ring(ln - 0.02, 0.010, 0.020), ring(ln - 0.012, 0.0190, 0.052), ring(ln + 0.010, 0.0200, 0.056), ring(ln + 0.022, 0.0090, 0.030)], 10, BRONZE, Garb.P_GILT, {"n": 3.0})
	put([ring(ln + 0.015, 0.0090, 0.0290), ring(ln + 0.24, 0.0080, 0.0280), ring(ln + 0.42, 0.0070, 0.0240), ring(ln + 0.53, 0.0055, 0.0210), ring(ln + 0.64, 0.0010, 0.001)], 4, IRON, Garb.P_BLADE)
	return ln + 0.64


## 과(戈): 옆으로 뻗어 끝이 숙은 날(援), 자루를 따라 내려온 날(胡), 뒤로 나온 슴베(內). 자루 끝에는 새 모양 청동 마개
func dagger_axe(red: Color, ln := 1.66, back := 0.88, wood := LACQUER) -> float:
	shaft(ln, back, wood)
	tassel(ln - 0.30, red, 0.8)
	put([side(0.030, ln - 0.075, 0.0085, 0.021, 0.022), side(-0.060, ln - 0.070, 0.0085, 0.025, 0.026), side(-0.170, ln - 0.068, 0.0075, 0.023, 0.023), side(-0.270, ln - 0.085, 0.0060, 0.020, 0.018), side(-0.360, ln - 0.125, 0.0010, 0.001, 0.001)], 4, IRON, Garb.P_BLADE)
	put([ring(ln - 0.085, 0.0070, 0.014, 0.022, 1.0, 0.0, -0.026), ring(ln - 0.20, 0.0065, 0.010, 0.018, 1.0, 0.0, -0.026), ring(ln - 0.31, 0.0010, 0.004, 0.004, 1.0, 0.0, -0.018)], 4, IRON, Garb.P_BLADE)
	put([side(0.020, ln - 0.072, 0.0070, 0.018, 0.018), side(0.110, ln - 0.066, 0.0065, 0.021, 0.019), side(0.150, ln - 0.050, 0.0015, 0.010, 0.012)], 4, IRON.darkened(0.12), Garb.P_BLADE)
	put([ring(ln - 0.21, 0.0195, 0.0195), ring(ln - 0.12, 0.0200, 0.0200)], 10, THREAD, Garb.P_WRAPS, {"us": 0.1, "vs": 4.0})
	# 마개: 고개를 돌린 새
	put([ring(ln - 0.03, 0.018, 0.018), ring(ln, 0.023, 0.025), ring(ln + 0.045, 0.021, 0.034), ring(ln + 0.080, 0.014, 0.030, 0.018), ring(ln + 0.110, 0.010, 0.012, 0.028), ring(ln + 0.130, 0.003, 0.002, 0.036)], 10, BRONZE, Garb.P_GILT)
	return ln + 0.13


## 큰 도끼: 부채꼴 날과 뒤의 쇠못, 끝의 짧은 창날
func great_axe(red: Color, ln := 1.34, back := 0.80, wood := LACQUER) -> float:
	shaft(ln, back, wood, BRONZE, 0.0185)
	tassel(ln - 0.33, red, 0.9)
	var z := ln - 0.13
	put([ring(z - 0.115, 0.0215, 0.0215), ring(z - 0.110, 0.0290, 0.0320), ring(z + 0.110, 0.0290, 0.0320), ring(z + 0.115, 0.0215, 0.0215)], 10, BRONZE, Garb.P_GILT)
	put([side(-0.020, z, 0.0210, 0.062, 0.062), side(-0.085, z, 0.0170, 0.056, 0.058), side(-0.150, z - 0.004, 0.0120, 0.094, 0.102), side(-0.200, z - 0.010, 0.0080, 0.150, 0.165), side(-0.236, z - 0.014, 0.0040, 0.185, 0.205), side(-0.262, z - 0.016, 0.0008, 0.178, 0.198)], 6, IRON, Garb.P_BLADE)
	# 날에 돋운 금빛 띠와 뒤의 못
	put([side(-0.142, z - 0.004, 0.0165, 0.080, 0.086), side(-0.158, z - 0.005, 0.0155, 0.092, 0.100)], 6, BRONZE, Garb.P_GILT)
	put([side(0.020, z, 0.0180, 0.036, 0.036), side(0.090, z, 0.0120, 0.022, 0.022), side(0.170, z - 0.012, 0.0010, 0.001, 0.001)], 6, IRON, Garb.P_BLADE)
	put([ring(ln - 0.02, 0.0110, 0.018), ring(ln + 0.05, 0.0095, 0.026), ring(ln + 0.18, 0.0010, 0.001)], 4, IRON, Garb.P_BLADE)
	return ln + 0.18


## 철퇴: 여덟 골이 진 쇳덩이에 쇠테 셋과 청동 못(보물 그림 bolang_hammer와 같은 짜임). big = 박랑사의 것
func maul(ln := 0.98, back := 0.36, wood := LACQUER, big := false) -> float:
	var k := 1.18 if big else 1.0
	shaft(ln - 0.10, back, wood, BRONZE if big else IRON.darkened(0.25), 0.0190)
	var dark := IRON.darkened(0.42)
	var body := []
	for i in 13:
		var v := float(i) / 12.0
		var r := (0.058 + 0.056 * pow(sin(PI * v), 0.62)) * (0.20 if i == 0 or i == 12 else 1.0) * k
		body.append(ring(ln - 0.16 * k + 0.30 * k * v, r, r))
	put(body, 16, dark, Garb.P_BLADE)
	for i in 8:
		# 골 사이로 솟은 쇳등
		var a := TAU * i / 8.0
		var d := Vector2(cos(a), sin(a))
		var rib := []
		for q in 7:
			var v := 0.08 + 0.84 * q / 6.0
			var r := (0.058 + 0.056 * pow(sin(PI * v), 0.62)) * k
			rib.append(ring(ln - 0.16 * k + 0.30 * k * v, 0.013 * k, 0.013 * k, -1.0, 1.0, d.x * r, d.y * r))
		put(rib, 5, dark.lightened(0.10), Garb.P_BLADE)
	for e in [[0.13, 0.086], [0.50, 0.128], [0.87, 0.086]]:
		var z: float = ln - 0.16 * k + 0.30 * k * float(e[0])
		var r: float = float(e[1]) * k
		put([ring(z - 0.017, r * 0.9, r * 0.9), ring(z - 0.014, r, r), ring(z + 0.014, r, r), ring(z + 0.017, r * 0.9, r * 0.9)], 18, IRON.darkened(0.28), Garb.P_BLADE)
	for i in 10:
		var a := TAU * i / 10.0
		var c := Vector3(cos(a) * 0.131 * k, sin(a) * 0.131 * k, ln - 0.01 * k)
		bar(c, Vector3(0.022, 0.022, 0.022) * k, BRONZE, Garb.P_GILT, Basis(Vector3.BACK, a))
	put([ring(ln + 0.13 * k, 0.040, 0.040), ring(ln + 0.155 * k, 0.034, 0.034), ring(ln + 0.20 * k, 0.003, 0.003)], 10, dark, Garb.P_BLADE)
	return ln + 0.16 * k


## 작살창: 미늘이 돋은 세 갈래 날(고기잡이의 작살에서 온 꾸밈)
func trident(red: Color, ln := 1.52, back := 0.88, wood := LACQUER) -> float:
	shaft(ln, back, wood)
	tassel(ln - 0.12, red, 0.85)
	put([ring(ln - 0.09, 0.0165, 0.0165), ring(ln - 0.085, 0.0220, 0.0220), ring(ln + 0.05, 0.0190, 0.0230), ring(ln + 0.10, 0.0110, 0.0150)], 10, IRON.darkened(0.2), Garb.P_BLADE)
	for e in [[0.0, 0.56], [1.0, 0.44], [-1.0, 0.44]]:
		var s: float = e[0]
		var top: float = e[1]
		var y := 0.105 * s
		var rs := [ring(ln + 0.03, 0.0095, 0.0105, -1.0, 1.0, 0.0, 0.0)]
		if s != 0.0:
			rs = [ring(ln + 0.02, 0.0095, 0.0120, -1.0, 1.0, 0.0, 0.008 * s), ring(ln + 0.07, 0.0095, 0.0110, -1.0, 1.0, 0.0, 0.070 * s), ring(ln + 0.13, 0.0092, 0.0100, -1.0, 1.0, 0.0, y)]
		rs.append_array([ring(ln + top - 0.15, 0.0085, 0.0095, -1.0, 1.0, 0.0, y), ring(ln + top - 0.135, 0.0080, 0.0290, -1.0, 1.0, 0.0, y), ring(ln + top - 0.06, 0.0060, 0.0150, -1.0, 1.0, 0.0, y), ring(ln + top, 0.0010, 0.001, -1.0, 1.0, 0.0, y)])
		put(rs, 6, IRON, Garb.P_BLADE)
	return ln + 0.56


## 고리칼(環刀): 곧은 외날에 도톰한 칼등, 큰 고리
func ring_blade(ln := 0.98, fit_col := BRONZE, red := Color(0.55, 0.12, 0.10)) -> float:
	put([ring(-0.135, 0.0135, 0.0170), ring(0.0, 0.0145, 0.0185), ring(0.085, 0.0135, 0.0170)], 10, THREAD, Garb.P_WRAPS, {"us": 0.1, "vs": 3.4})
	put([ring(0.080, 0.008, 0.016), ring(0.084, 0.0175, 0.028), ring(0.104, 0.0175, 0.028), ring(0.110, 0.009, 0.020)], 10, fit_col, Garb.P_GILT, {"n": 3.0})
	put([ring(0.100, 0.0080, 0.018, 0.026), ring(0.100 + ln * 0.55, 0.0072, 0.017, 0.026), ring(0.100 + ln * 0.86, 0.0060, 0.016, 0.024), ring(0.100 + ln * 0.95, 0.0045, 0.013, 0.012), ring(0.100 + ln, 0.0008, 0.010, 0.001)], 5, IRON, Garb.P_BLADE)
	var c := Vector3(0, 0, -0.172)
	var rs := []
	for i in 15:
		var a := TAU * float(i) / 14.0
		var d := Vector3(0, sin(a), cos(a))
		rs.append([at * (c + d * 0.034), at.basis * Vector3(0.0085, 0, 0), at.basis * (d * 0.0085), at.basis * (d * -0.0085), 1.0])
	put(rs, 8, fit_col, Garb.P_GILT)
	put([ring(-0.165, 0.007, 0.007, -1.0, 1.0, 0.0, 0.012), ring(-0.23, 0.020, 0.020, -1.0, 1.0, 0.0, 0.030), ring(-0.33, 0.017, 0.017, -1.0, 0.8, 0.0, 0.052), ring(-0.335, 0.004, 0.004, -1.0, 0.6, 0.0, 0.054)], 8, red, Garb.P_HAIRS, {"us": 0.2})
	return 0.10 + ln


## 옥으로 꾸민 칼(玉具劍, 보물 night_sword): 달빛 도는 쇠날, 옥 칼막이와 옥 칼머리
func jade_sword(ln := 1.08) -> float:
	var jade := Color(0.80, 0.86, 0.78)
	put([ring(-0.125, 0.0130, 0.0165), ring(-0.02, 0.0140, 0.0185), ring(0.070, 0.0130, 0.0165)], 10, Color(0.10, 0.085, 0.080), Garb.P_WRAPS, {"us": 0.1, "vs": 3.4})
	for z in [-0.085, 0.020]:
		put([ring(z - 0.009, 0.014, 0.018), ring(z - 0.006, 0.0185, 0.0225), ring(z + 0.006, 0.0185, 0.0225), ring(z + 0.009, 0.014, 0.018)], 10, Color(0.78, 0.60, 0.28), Garb.P_GILT)
	put([ring(0.062, 0.008, 0.020), ring(0.070, 0.0205, 0.058), ring(0.086, 0.0230, 0.052), ring(0.104, 0.0190, 0.030), ring(0.118, 0.0070, 0.012)], 8, jade, Garb.P_BARE, {"n": 2.6})
	put([ring(0.085, 0.0085, 0.0300), ring(0.085 + ln * 0.60, 0.0070, 0.0280), ring(0.085 + ln * 0.92, 0.0050, 0.0230), ring(0.085 + ln, 0.0008, 0.0010)], 4, Color(0.80, 0.88, 0.98), Garb.P_BLADE)
	put([ring(-0.122, 0.013, 0.013), ring(-0.128, 0.030, 0.030), ring(-0.146, 0.033, 0.033), ring(-0.158, 0.024, 0.024), ring(-0.160, 0.004, 0.004)], 14, jade, Garb.P_BARE)
	return 0.085 + ln


## 오왕 부차의 창(보물 fuchai_spear): 붉은 자루에 넓은 청동 날. 마름모 그물무늬는 따로 붙인 금선
func king_lance(ln := 1.46, back := 0.86) -> float:
	var gold := Color(0.80, 0.60, 0.27)
	var bronze := Color(0.60, 0.45, 0.22)
	shaft(ln, back, Color(0.42, 0.075, 0.055), gold)
	tassel(ln - 0.15, Color(0.66, 0.10, 0.08), 1.15)
	put([ring(ln - 0.12, 0.0180, 0.0180), ring(ln - 0.115, 0.0245, 0.0260), ring(ln + 0.01, 0.0220, 0.0240), ring(ln + 0.06, 0.0120, 0.0200)], 12, bronze, Garb.P_GILT)
	for s in [1.0, -1.0]:
		put([ring(ln - 0.06, 0.0060, 0.0070, -1.0, 1.0, 0.0, 0.024 * s), ring(ln - 0.045, 0.0060, 0.0070, -1.0, 1.0, 0.0, 0.046 * s), ring(ln - 0.020, 0.0055, 0.0060, -1.0, 1.0, 0.0, 0.052 * s), ring(ln + 0.000, 0.0050, 0.0050, -1.0, 1.0, 0.0, 0.040 * s)], 6, gold, Garb.P_GILT)
	var w := func(v: float) -> float:
		return 0.062 * (1.0 - 0.10 * sin(PI * minf(1.0, v / 0.62))) if v < 0.62 else 0.062 * (1.0 - pow((v - 0.62) / 0.38, 1.7)) + 0.0006
	var bl := []
	for i in 12:
		var v := float(i) / 11.0
		bl.append(ring(ln + 0.02 + 0.50 * v, 0.0125 * (1.0 - 0.8 * v * v), w.call(v)))
	put(bl, 4, bronze.lightened(0.10), Garb.P_BLADE)
	# 등줄기와 마름모 그물
	for s in [1.0, -1.0]:
		put([ring(ln + 0.03, 0.0022, 0.0040, -1.0, 1.0, 0.0125 * s), ring(ln + 0.40, 0.0014, 0.0022, -1.0, 1.0, 0.0072 * s)], 4, gold, Garb.P_GILT)
		for i in 6:
			var z0 := ln + 0.055 + i * 0.060
			var half: float = w.call((z0 + 0.03 - ln - 0.02) / 0.50) * 0.80
			for t in [1.0, -1.0]:
				var x0: float = 0.0120 * s * (1.0 - 0.45 * i / 6.0)
				var x1: float = 0.0038 * s
				var pts := [Vector3(x0, 0.0, z0), Vector3(x1, half * t, z0 + 0.030), Vector3(x0, 0.0, z0 + 0.060)]
				for q in 2:
					var a: Vector3 = pts[q]
					var b: Vector3 = pts[q + 1]
					var d := (b - a).normalized()
					var u := d.cross(Vector3.RIGHT).normalized() * 0.0020
					put([[at * a, at.basis * Vector3(0.0016, 0, 0), at.basis * u, at.basis * -u, 1.0], [at * b, at.basis * Vector3(0.0016, 0, 0), at.basis * u, at.basis * -u, 1.0]], 3, gold, Garb.P_GILT)
	return ln + 0.52


## 널방패(板楯)의 뼈대: 위가 두 번 솟은 긴 널. 겉의 그림은 arms.gd가 따로 붙인다. at의 X = 옆, Z = 위, Y = 바깥
const PLANK := Vector2(0.270, 0.460)          # 반너비 · 반높이

static func plank_top(x: float) -> float:
	return PLANK.y - 0.050 + 0.050 * pow(absf(sin(x / PLANK.x * PI)), 0.8)


static func plank_bottom(x: float) -> float:
	return -PLANK.y + 0.050 * pow(absf(x / PLANK.x), 3.0)


static func plank_at(u: float, v: float) -> Vector3:
	var x := (u - 0.5) * 2.0 * PLANK.x * (1.0 - 0.05 * absf(v - 0.5) * 2.0)
	return Vector3(x, 0.045 * (1.0 - pow(x / PLANK.x, 2.0)), lerpf(plank_bottom(x), plank_top(x), v))


func plank(wood := Color(0.19, 0.115, 0.085), rim := Color(0.09, 0.065, 0.055)) -> void:
	var pts := []
	for i in 25:
		pts.append(plank_at(i / 24.0, 1.0))
	for i in range(1, 13):
		pts.append(plank_at(1.0, 1.0 - i / 12.0))
	for i in range(1, 25):
		pts.append(plank_at(1.0 - i / 24.0, 0.0))
	for i in range(1, 13):
		pts.append(plank_at(0.0, i / 12.0))
	var rs := []
	for e: Vector3 in pts:
		var d := Vector3(e.x, 0, e.z).normalized()
		rs.append([at * (e + Vector3(0, -0.010, 0)), at.basis * Vector3(0, 0.0165, 0), at.basis * (d * 0.0120), at.basis * (d * -0.0120), 1.0])
	put(rs, 6, rim, Garb.P_LEATHER, {"us": 0.05})
	for i in range(0, pts.size() - 1, 4):
		bar((pts[i] as Vector3) * 0.985 + Vector3(0, 0.010, 0), Vector3(0.013, 0.009, 0.013), BRONZE, Garb.P_GILT)
	bar(Vector3(0, 0.012, 0.0), Vector3(0.030, 0.020, 0.72), wood)
	bar(Vector3(0, -0.012, 0.0), Vector3(0.24, 0.022, 0.036), wood.lightened(0.05))


## 허리에 찬 칼집: a 위 → b 아래
func scabbard(a: Vector3, b: Vector3, col := Color(0.075, 0.060, 0.055), fit_col := BRONZE) -> void:
	var d := b - a
	var u := d.cross(Vector3.RIGHT).normalized()
	var v := d.cross(u).normalized()
	var mk := func(t: float, r1: float, r2: float, k: float) -> Array:
		return [a + d * t, v * r1, u * r2, u * -r2, k]
	put([mk.call(0.0, 0.013, 0.027, 0.8), mk.call(0.01, 0.014, 0.029, 1.0), mk.call(0.96, 0.012, 0.024, 1.0), mk.call(1.0, 0.002, 0.004, 0.8)], g.n3(4, 6, 10), col, Garb.P_LEATHER, {"n": 2.6, "us": 0.12})
	if g.q > 0:
		for t in [0.015, 0.30, 0.90]:
			put([mk.call(t, 0.0155, 0.0305, 1.0), mk.call(t + (0.045 if t != 0.30 else 0.030), 0.0155, 0.0305, 0.9)], g.n3(4, 6, 10), fit_col, Garb.P_BARE, {"n": 2.6})


## 방패의 윤곽(오른쪽 반, 위에서 아래로): 가운데가 솟고 양 어깨가 둥근 옛 방패
const SHIELD := [Vector2(0.0, 0.410), Vector2(0.046, 0.406), Vector2(0.080, 0.386), Vector2(0.098, 0.352), Vector2(0.128, 0.330), Vector2(0.172, 0.322), Vector2(0.206, 0.298), Vector2(0.216, 0.250),
	Vector2(0.203, 0.195), Vector2(0.198, 0.130), Vector2(0.205, 0.050), Vector2(0.211, -0.040), Vector2(0.210, -0.140), Vector2(0.200, -0.240), Vector2(0.182, -0.325), Vector2(0.150, -0.380), Vector2(0.090, -0.398), Vector2(0.0, -0.402)]


## at의 X = 방패의 옆, Z = 방패의 위, Y = 바깥
func shield(col: Color, tint := 1.0, rim := Color(0.10, 0.075, 0.06)) -> void:
	var pts: Array = SHIELD if g.q > 0 else [SHIELD[0], SHIELD[2], SHIELD[6], SHIELD[9], SHIELD[13], SHIELD[15], SHIELD[17]]
	var o: Dictionary = g.o
	var b := at.basis
	var hgt := func(x: float) -> float:
		return 0.046 * (1.0 - pow(absf(x) / 0.216, 2.0)) + (0.010 if x == 0.0 else 0.0)
	var cols := [-1.0, -0.5, 0.0, 0.5, 1.0] if g.q > 0 else [-1.0, 0.0, 1.0]
	var start: int = (o["v"] as Array).size()
	for e: Vector2 in pts:
		for c in cols:
			var x: float = e.x * c
			var n := Vector3(2.0 * 0.046 * x / (0.216 * 0.216), 1.0, 0.0).normalized()
			var i: int = g.M._vert(o, at * Vector3(x, hgt.call(x), e.y), b * n, col, tint, Garb.P_SHIELD, bw)
			o["uv"][i] = Vector2(maxf(absf(c), absf(e.y) / 0.406), 0.0)
			if g.grp != 0.0:
				o["grp"][i] = g.grp
	var row := cols.size()
	for r in pts.size() - 1:
		for c in row - 1:
			var a0: int = start + r * row + c
			for t in [[a0, a0 + 1, a0 + row], [a0 + 1, a0 + row + 1, a0 + row]]:
				var p0: Vector3 = o["v"][t[0]]
				var cr := ((o["v"][t[1]] as Vector3) - p0).cross((o["v"][t[2]] as Vector3) - p0)
				if cr.length_squared() < 1e-14:
					continue
				o["i"].append_array([t[0], t[2], t[1]] if cr.dot(o["n"][t[0]]) > 0.0 else t)
	if g.q == 0:
		return
	# 테두리: 옻칠한 두꺼운 둘레
	var rs := []
	var loop := []
	for e: Vector2 in pts:
		loop.append(e)
	for k in range(pts.size() - 2, 0, -1):
		loop.append(Vector2(-(pts[k] as Vector2).x, (pts[k] as Vector2).y))
	loop.append(pts[0])
	for e: Vector2 in loop:
		var d := Vector3(e.x, 0, e.y).normalized()
		rs.append([at * Vector3(e.x, float(hgt.call(e.x)) - 0.004, e.y), b * Vector3(0, 0.0125, 0), b * (d * 0.0085), b * (d * -0.0085), 1.0])
	put(rs, 4, rim, Garb.P_LEATHER, {"us": 0.05})
	# 뒤의 손잡이
	bar(Vector3(0, 0.020, 0.0), Vector3(0.026, 0.018, 0.56), Color(0.24, 0.16, 0.10))
	bar(Vector3(0, -0.004, 0.0), Vector3(0.21, 0.020, 0.034), Color(0.24, 0.16, 0.10))


## 쇠뇌: at의 Z = 쏘는 쪽, Y = 옆(활의 두 끝), X = 위
func crossbow() -> void:
	var n: int = g.n3(4, 6, 10)
	var wood := Color(0.27, 0.165, 0.105)
	put([ring(-0.270, 0.020, 0.016, -1.0, 0.9), ring(-0.250, 0.030, 0.021), ring(-0.060, 0.027, 0.023), ring(0.080, 0.026, 0.024), ring(0.300, 0.020, 0.019), ring(0.560, 0.017, 0.018), ring(0.565, 0.008, 0.010, -1.0, 0.7)] if g.q > 0 else
		[ring(-0.270, 0.028, 0.022), ring(0.560, 0.018, 0.018)], n, wood, Garb.P_WOOD, {"n": 3.4, "us": 0.16})
	var dark := Color(0.135, 0.085, 0.065)
	for sy in [1.0, -1.0]:
		var pts := [[0.0, 0.525, 0.021, 0.013], [0.090, 0.532, 0.019, 0.012], [0.200, 0.505, 0.016, 0.010], [0.300, 0.440, 0.012, 0.008], [0.372, 0.362, 0.007, 0.006]]
		var rs := []
		for e in pts:
			rs.append([at * Vector3(0.012, sy * float(e[0]), e[1]), at.basis * Vector3(e[2], 0, 0), at.basis * Vector3(0, 0, e[3]), at.basis * Vector3(0, 0, -float(e[3])), 1.0])
		put([rs[0], rs[2], rs[4]] if g.q == 0 else rs, 4, dark, Garb.P_WOOD, {"us": 0.06})
		if g.q > 0:
			# 시위: 활 끝에서 방아틀까지
			var p0 := Vector3(0.014, sy * 0.372, 0.362)
			var p1 := Vector3(0.030, 0.0, 0.085)
			var d := (p1 - p0).normalized()
			var u := d.cross(Vector3.RIGHT).normalized() * 0.0035
			put([[at * p0, at.basis * Vector3(0.0035, 0, 0), at.basis * u, at.basis * -u, 1.0], [at * p1, at.basis * Vector3(0.0035, 0, 0), at.basis * u, at.basis * -u, 1.0]], 3, Color(0.70, 0.63, 0.50), Garb.P_BARE)
	if g.q == 0:
		return
	# 청동 방아틀과 방아쇠, 살
	bar(Vector3(0.022, 0, 0.045), Vector3(0.036, 0.034, 0.085), BRONZE)
	bar(Vector3(0.046, 0, 0.070), Vector3(0.026, 0.012, 0.016), BRONZE)
	bar(Vector3(-0.044, 0, 0.030), Vector3(0.046, 0.010, 0.014), BRONZE, Garb.P_BARE, Basis(Vector3.UP, 0.35))
	put([ring(0.085, 0.0045, 0.0045, -1.0, 1.0, 0.031), ring(0.600, 0.0045, 0.0045, -1.0, 1.0, 0.024)], 4, Color(0.50, 0.41, 0.28), Garb.P_BARE)
	put([ring(0.595, 0.008, 0.010, -1.0, 1.0, 0.024), ring(0.655, 0.001, 0.001, -1.0, 1.0, 0.023)], 4, IRON, Garb.P_BLADE)


## 등에 멘 살통: 옻칠한 통과 깃이 달린 살 여섯
func quiver(band: Color, tint := 1.0) -> void:
	var a := Vector3(-0.055, 1.105, -0.205)
	var b := Vector3(0.105, 1.485, -0.232)
	var d := b - a
	var u := d.cross(Vector3.FORWARD).normalized()
	var v := u.cross(d).normalized()
	if v.z > 0.0:
		v = -v
	var mk := func(t: float, r1: float, r2: float, k: float) -> Array:
		return [a + d * t, u * r1, v * r2, v * -r2, k]
	var col := Color(0.165, 0.095, 0.070)
	put([mk.call(0.0, 0.044, 0.030, 0.7), mk.call(0.03, 0.050, 0.035, 1.0), mk.call(1.0, 0.060, 0.041, 1.0), mk.call(1.0, 0.052, 0.034, 0.25)], g.n3(4, 8, 14), col, Garb.P_LEATHER, {"n": 3.2, "us": 0.34})
	if g.q > 0:
		for t in [0.10, 0.86]:
			put([mk.call(t, 0.0585 - (1.0 - t) * 0.008, 0.0405 - (1.0 - t) * 0.005, 1.0), mk.call(t + 0.09, 0.0600 - (1.0 - t) * 0.008, 0.0415 - (1.0 - t) * 0.005, 0.9)], g.n3(4, 8, 14), band, Garb.P_CLOTH, {"n": 3.2, "tint": tint, "us": 0.34})
	var o: Dictionary = g.o
	var k := 0
	for i in (3 if g.q == 0 else 6):
		var du := (float(i % 3) - 1.0) * 0.030
		var dv := (float(i / 3) - 0.5) * 0.030
		var root := b + u * du + v * dv
		var lean := (d.normalized() + u * du * 1.2 + v * dv * 0.8).normalized()
		var hi := 0.115 + 0.018 * sin(i * 2.4)
		for ax in ([u, v] if g.q > 0 else [u]):
			var st: int = (o["v"] as Array).size()
			var nn: Vector3 = lean.cross(ax).normalized()
			for e in [[-1.0, 0.020], [1.0, 0.020], [1.0, 1.0], [-1.0, 1.0]]:
				var p: Vector3 = root + lean * (hi * float(e[1]) - 0.01) + (ax as Vector3) * 0.0125 * float(e[0]) * (0.75 if float(e[1]) > 0.5 else 1.0)
				var j: int = g.M._vert(o, p, nn, Color(0.80, 0.76, 0.68) if i % 3 != 1 else Color(0.26, 0.20, 0.16), 0.0, Garb.P_HAIRS, bw)
				o["uv"][j] = Vector2(float(e[0]) * 0.02, float(e[1]) * hi)
				if g.grp != 0.0:
					o["grp"][j] = g.grp
			o["i"].append_array([st, st + 1, st + 2, st, st + 2, st + 3])
		k += 1
