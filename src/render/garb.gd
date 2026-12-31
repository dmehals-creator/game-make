extends RefCounted
## 옷 · 갑옷 · 머리쓰개: 병사 무리와 장수가 함께 쓰는 몸의 겉면(mannequin.gd가 부름).
## 사람 모델(UAL 마네킹)에서는 머리 · 발(장수는 손도)만 가져오고, 나머지는 고리를 이은 겉면(loft)으로 짓는다:
## 헐렁한 옷 위에 갑옷이 떠 있고, 그 위로 어깨 갑옷과 띠가 겹친다. 층마다 두께와 테두리가 있어 겹친 자리가 저절로 갈린다.
## 자리는 쉬는 자세(T자): +Z 앞, +X 인물의 왼쪽, 팔은 X축을 따라 높이 1.441 · 앞뒤 -0.066.
## 무늬는 정점의 무늬 번호와 겉면 좌표(uv)를 보고 셰이더가 점마다 그린다(garb_pattern.gdshaderinc).
## 본 모습: 진시황릉 병마용 · 양가만 한묘 병마용의 옷차림(history.md 28절) — 엇갈린 깃, 목도리, 찰갑과 어깨 갑옷, 행전, 상투와 두건.

# 무늬 번호(20부터): 셰이더와 같은 값
const P_TUNIC := 20.0      # 웃옷 몸통: 앞에서 엇갈린 깃
const P_CLOTH := 21.0      # 천: uv = (둘레, 길이) 미터. 길이 쪽으로 주름이 흐른다
const P_PANTS := 22.0      # 바지: 병사마다 빛깔이 다르다
const P_PLATE := 23.0      # 찰갑: uv = (칸, 줄)
const P_SCALE := 24.0      # 어린갑(비늘): uv = (칸, 줄)
const P_BRAID := 25.0      # 갑옷 테두리의 엮은 띠: uv = (매듭 수, 0~1 너비)
const P_SHIELD := 26.0     # 방패의 옻칠 그림: uv = (가운데 0 … 테두리 1, 편)
const P_LEATHER := 27.0
const P_WOOD := 28.0       # uv = (둘레, 길이)
const P_BARE := 29.0       # 무늬 없음(살 · 쇠)
const P_WRAPS := 30.0      # 감은 천: uv.y = 길이(미터)
const P_IRON := 31.0       # 투구의 쇳조각: uv = (칸, 줄)
const P_HAIRS := 32.0      # 머리카락: uv = (둘레, 길이)
const P_CAP := 33.0        # 두건: 편 색 또는 검은 천(병사마다)
const P_BLADE := 34.0      # 날: uv.x = 둘레
const P_STRAP := 35.0      # 말의 가죽끈: 청동 징. uv = (둘레, 길이)
const P_SADDLE := 36.0     # 언치: uv = (칸 -1~1, 줄 0~1)
const P_ROBE := 37.0       # 문사의 긴 옷자락: 몸을 감아 도는 넓은 깃(곡거)
const P_SILK := 38.0       # 마름모무늬를 짠 비단: uv = 미터
const P_GILT := 39.0       # 금 · 청동 장식(빛나는 쇠)
const P_LINEN := 40.0      # 고운 천: 잔잔한 긴 주름
# 무늬 번호에 더하면 뼈가 아니라 drape.gd가 자리를 정한다(책사와 우희의 긴 옷)
const HANG := 0.25         # 긴 치마와 거기 얹힌 것
const DROOP := 0.125       # 넓은 소매

const HW := [["DEF-head", 1.0]]
const AY := 1.441          # 팔의 높이
const AZ := -0.066         # 팔의 앞뒤 자리

var M                      # mannequin.gd (정점 넣기 · 뼈 번호)
var o: Dictionary          # 모으는 그릇
var look: Dictionary
var q := 1                 # 0 멀리 · 1 가까이 · 2 장수와 코앞
var grp := 0.0             # 병사마다 골라 쓰는 묶음(0 모두 · 2~ 머리쓰개 갈래)


func _init(m, out: Dictionary, l: Dictionary, detail: int) -> void:
	M = m
	o = out
	look = l
	q = detail
	if not o.has("uv"):
		o["uv"] = {}
		o["grp"] = {}


# ------------------------------------------------------------------ 겉면 짓기
## 고리 하나: [가운데, 옆 반지름, 앞 반지름, 뒤 반지름, 밝기]. 몸통처럼 서 있는 고리
static func hoop(y: float, cz: float, rx: float, zf: float, zb: float, k := 1.0, cx := 0.0) -> Array:
	return [Vector3(cx, y, cz), Vector3(rx, 0, 0), Vector3(0, 0, zf), Vector3(0, 0, -zb), k]


## 팔을 두른 고리: 각도 0 = 위(팔을 내리면 바깥쪽). sx = 왼팔 1 · 오른팔 -1
static func cuff(sx: float, x: float, top: float, bot: float, side: float, k := 1.0, dy := 0.0, dz := 0.0) -> Array:
	return [Vector3(sx * x, AY + dy, AZ + dz), Vector3(0, 0, side), Vector3(0, top, 0), Vector3(0, -bot, 0), k]


## 고리를 이은 겉면. opt: col tint pat w(무게 함수: 자리, 각도, 고리) · arc(열린 겉면의 각도 범위) · n(네모진 정도, 2 = 타원)
## fold([주름 수, 고리마다 깊이…]) · mod(자리를 바꾸는 함수) · us/vs(겉면 좌표의 전체 폭 · 길이의 곱) · v0
func loft(rings: Array, seg: int, opt: Dictionary) -> int:
	var nr := rings.size()
	var closed: bool = not opt.has("arc")
	var arc: Vector2 = opt.get("arc", Vector2(-PI, PI))
	var ex: float = opt.get("n", 2.0)
	var fold: Array = opt.get("fold", [])
	var mod: Callable = opt.get("mod", Callable())
	var row := seg + 1
	var pts := PackedVector3Array()
	pts.resize(nr * row)
	for r in nr:
		var g: Array = rings[r]
		for s in row:
			var a := lerpf(arc.x, arc.y, float(s) / float(seg))
			var sa := sin(a)
			var ca := cos(a)
			var k := 1.0
			if ex != 2.0:
				k = pow(pow(absf(sa), ex) + pow(absf(ca), ex), -1.0 / ex)
			if not fold.is_empty():
				k *= 1.0 + float(fold[mini(r + 1, fold.size() - 1)]) * (cos(a * float(fold[0]) + 0.6) * 0.6 + cos(a * (float(fold[0]) + 5.0) + 2.1 + r * 0.25) * 0.4)
			var p: Vector3 = (g[0] as Vector3) + (g[1] as Vector3) * sa * k + ((g[2] as Vector3) * ca if ca >= 0.0 else (g[3] as Vector3) * -ca) * k
			if mod.is_valid():
				p = mod.call(p, a, r)
			pts[r * row + s] = p
	var start: int = (o["v"] as Array).size()
	if o.has("parts"):
		(o["parts"] as Array).append([start, nr, row, closed, opt.get("tag", "loft")])          # 블렌더로 빚을 때 겉면마다의 격자(tools/blender/dump_body.gd)
	var col: Color = opt.get("col", Color.WHITE)
	var tint: float = opt.get("tint", 0.0)
	var pat: float = opt.get("pat", P_BARE)
	var wf: Callable = opt["w"]
	var us: float = opt.get("us", 1.0)
	var vs: float = opt.get("vs", 1.0)
	var vv: float = opt.get("v0", 0.0)
	var flip: float = opt.get("flip", 1.0)
	var nrm := PackedVector3Array()
	nrm.resize(nr * row)
	for r in nr:
		var g: Array = rings[r]
		var c: Vector3 = g[0]
		if r > 0:
			var pc: Vector3 = rings[r - 1][0]
			vv += ((c + (g[2] as Vector3)) - (pc + (rings[r - 1][2] as Vector3))).length() * vs
		var kk: float = g[4] if g.size() > 4 else 1.0
		var axis: Vector3 = (rings[mini(nr - 1, r + 1)][0] as Vector3) - (rings[maxi(0, r - 1)][0] as Vector3)
		for s in row:
			var p := pts[r * row + s]
			var s0 := s - 1
			var s1 := s + 1
			if closed:
				s0 = seg - 1 if s == 0 else s0
				s1 = 1 if s == seg else s1
			else:
				s0 = maxi(0, s0)
				s1 = mini(seg, s1)
			var du := pts[r * row + s1] - pts[r * row + s0]
			var dv := pts[mini(nr - 1, r + 1) * row + s] - pts[maxi(0, r - 1) * row + s]
			var n := du.cross(dv)
			if n.length_squared() < 1e-14:
				# 한 점으로 모인 끝: 축을 따라 바깥
				n = axis * (1.0 if r > 0 else -1.0) if axis.length_squared() > 1e-10 else p - c
			var outw := p - c
			if outw.length_squared() > 1e-8 and n.dot(outw) < 0.0 and absf(n.normalized().dot(outw.normalized())) > 0.02:
				n = -n
			n = n.normalized() * flip
			nrm[r * row + s] = n
			var a := lerpf(arc.x, arc.y, float(s) / float(seg))
			var i: int = M._vert(o, p, n, Color(col.r * kk, col.g * kk, col.b * kk), tint, pat, wf.call(p, a, r))
			o["uv"][i] = Vector2((a / TAU + 0.5) * us, vv)
			if grp != 0.0:
				o["grp"][i] = grp
	for r in nr - 1:
		for s in seg:
			var a0 := r * row + s
			var b0 := a0 + row
			_tri(pts, nrm, start, a0, a0 + 1, b0)
			_tri(pts, nrm, start, a0 + 1, b0 + 1, b0)
	return start


## 점의 자리를 하나하나 정한 겉면(머리채 · 깃까지 올라온 몸판). grid: 줄마다 점들(PackedVector3Array) · opt.out: 점 → 바깥쪽 · opt.uv: (줄, 칸, 점) → 겉면 좌표
func sheet(grid: Array, opt: Dictionary) -> void:
	var nr := grid.size()
	var row := (grid[0] as PackedVector3Array).size()
	var out: Callable = opt["out"]
	var wf: Callable = opt["w"]
	var uv: Callable = opt.get("uv", Callable())
	var col: Color = opt.get("col", Color.WHITE)
	var pts := PackedVector3Array()
	for r in grid:
		pts.append_array(r)
	var nrm := PackedVector3Array()
	var start: int = (o["v"] as Array).size()
	if o.has("parts") and not opt.get("raw", false):          # raw = 블렌더로 굽지 않고 그대로 두는 겉면(머리채)
		(o["parts"] as Array).append([start, nr, row, opt.get("closed", false), opt.get("tag", "sheet")])
	for r in nr:
		for s in row:
			var p := pts[r * row + s]
			var du := pts[r * row + mini(row - 1, s + 1)] - pts[r * row + maxi(0, s - 1)]
			if opt.get("closed", false) and (s == 0 or s == row - 1):
				du = pts[r * row + 1] - pts[r * row + row - 2]
			var n := du.cross(pts[mini(nr - 1, r + 1) * row + s] - pts[maxi(0, r - 1) * row + s])
			var away: Vector3 = out.call(p)
			n = away if n.length_squared() < 1e-14 else (n if n.dot(away) >= 0.0 else -n)
			nrm.append(n.normalized())
			var i: int = M._vert(o, p, n, col, opt.get("tint", 0.0), opt.get("pat", P_BARE), wf.call(p, 0.0, r))
			o["uv"][i] = uv.call(r, s, p) if uv.is_valid() else Vector2(float(s) / float(row - 1), float(r) / float(nr - 1))
	for r in nr - 1:
		for s in row - 1:
			var a0 := r * row + s
			_tri(pts, nrm, start, a0, a0 + 1, a0 + row)
			_tri(pts, nrm, start, a0 + 1, a0 + row + 1, a0 + row)


## 앞면이 법선 쪽을 보게 감아 넣는다(Godot는 시계 방향이 앞)
func _tri(pts: PackedVector3Array, nrm: PackedVector3Array, base: int, i0: int, i1: int, i2: int) -> void:
	var c := (pts[i1] - pts[i0]).cross(pts[i2] - pts[i0])
	if c.length_squared() < 1e-16:
		return
	if c.dot(nrm[i0] + nrm[i1] + nrm[i2]) > 0.0:
		(o["i"] as Array).append_array([base + i0, base + i2, base + i1])
	else:
		(o["i"] as Array).append_array([base + i0, base + i1, base + i2])


## 고리 사이를 부드러운 곡선으로 한 번 더 나눈다(장수와 코앞의 병사)
static func fine(rings: Array) -> Array:
	var res := []
	var n := rings.size()
	for r in n - 1:
		res.append(rings[r])
		var g := []
		for j in (rings[r] as Array).size():
			var a = rings[maxi(0, r - 1)][j]
			var b = rings[r][j]
			var c = rings[r + 1][j]
			var d = rings[mini(n - 1, r + 2)][j]
			g.append((b + c) * 0.5625 - (a + d) * 0.0625)
		res.append(g)
	res.append(rings[n - 1])
	return res


## 멀리 있는 병사: 고리를 하나씩 건너뛴다
static func few(rings: Array) -> Array:
	var res := []
	for r in rings.size():
		if r % 2 == 0 or r == rings.size() - 1:
			res.append(rings[r])
	return res


## 고리들이 이루는 겉면에서 높이 y, 각도 a의 자리(고리는 위에서 아래로, 각도 0 = 앞)
static func skin_at(rings: Array, y: float, a: float, ex := 2.35) -> Vector3:
	var i := 0
	while i < rings.size() - 2 and y < (rings[i + 1][0] as Vector3).y:
		i += 1
	var u: Array = rings[i]
	var v: Array = rings[i + 1]
	var y0: float = (u[0] as Vector3).y
	var t := clampf((y0 - y) / maxf(0.0001, y0 - (v[0] as Vector3).y), 0.0, 1.0)
	var sa := sin(a)
	var ca := cos(a)
	var k := pow(pow(absf(sa), ex) + pow(absf(ca), ex), -1.0 / ex)
	var side := 2 if ca >= 0.0 else 3
	var c := (u[0] as Vector3).lerp(v[0], t) + ((u[1] as Vector3).lerp(v[1], t) * sa + (u[side] as Vector3).lerp(v[side], t) * absf(ca)) * k
	return Vector3(c.x, y, c.z)


func fit(rings: Array) -> Array:
	return few(rings) if q == 0 else (fine(rings) if q >= 2 else rings)


func n3(far: int, near: int, close: int) -> int:
	return [far, near, close][clampi(q, 0, 2)]


func box(c: Vector3, s: Vector3, b: Basis, col: Color, pat: float, bw: Array, tint := 0.0) -> void:
	var st: int = (o["v"] as Array).size()
	M._box(o, c, s, b, col, tint, pat, bw)
	for i in range(st, (o["v"] as Array).size()):
		o["uv"][i] = Vector2(0, (o["v"][i] as Vector3).y)
		if grp != 0.0:
			o["grp"][i] = grp


# ------------------------------------------------------------------ 뼈 무게
const SPINE := [["DEF-hips", 0.95], ["DEF-spine.001", 1.11], ["DEF-spine.002", 1.24], ["DEF-spine.003", 1.39], ["DEF-neck", 1.535], ["DEF-head", 1.62]]


## 등뼈를 따라: 마디 가운데끼리 부드럽게 섞는다
static func w_spine(y: float, top := 5) -> Array:
	if y <= float(SPINE[0][1]):
		return [[SPINE[0][0], 1.0]]
	for i in top:
		var b: float = SPINE[i + 1][1]
		if y < b:
			var a: float = SPINE[i][1]
			var t := smoothstep(a, b, y)
			return [[SPINE[i][0], 1.0 - t], [SPINE[i + 1][0], t]]
	return [[SPINE[top][0], 1.0]]


## 몸통: 어깨 끝은 어깨뼈와 위팔을 조금 따라간다
static func w_torso(p: Vector3, _a := 0.0, _r := 0) -> Array:
	var w := w_spine(p.y, 4)
	var s := smoothstep(0.09, 0.19, absf(p.x)) * smoothstep(1.34, 1.43, p.y)
	if s <= 0.01:
		return w
	var side := "L" if p.x > 0.0 else "R"
	var res := []
	for e in w:
		res.append([e[0], float(e[1]) * (1.0 - s * 0.62)])
	res.append(["DEF-shoulder." + side, s * 0.40])
	res.append(["DEF-upper_arm." + side, s * 0.22])
	return res


## 팔: 어깨 → 위팔 → 아래팔 → 손
static func w_arm(p: Vector3, _a := 0.0, _r := 0) -> Array:
	var x := absf(p.x)
	var side := "L" if p.x > 0.0 else "R"
	var u := smoothstep(0.115, 0.275, x)
	if u < 1.0:
		return [["DEF-upper_arm." + side, u], ["DEF-shoulder." + side, (1.0 - u) * 0.6], ["DEF-spine.003", (1.0 - u) * 0.4]]
	var e := smoothstep(0.410, 0.522, x)
	if e < 1.0:
		return [["DEF-upper_arm." + side, 1.0 - e], ["DEF-forearm." + side, e]]
	var h := smoothstep(0.705, 0.765, x)
	return [["DEF-forearm." + side, 1.0 - h], ["DEF-hand." + side, h]]


## 어깨 갑옷: 팔을 따르되 뿌리는 몸에 남는다
static func w_guard(p: Vector3, _a := 0.0, _r := 0) -> Array:
	var side := "L" if p.x > 0.0 else "R"
	var u := smoothstep(0.105, 0.265, absf(p.x))
	return [["DEF-upper_arm." + side, u], ["DEF-shoulder." + side, (1.0 - u) * 0.55], ["DEF-spine.003", (1.0 - u) * 0.45]]


## 치마: 아래로 갈수록 다리를 따른다. 앞뒤 가운데는 두 다리에 반씩
static func w_skirt(p: Vector3, follow := 0.9, y0 := 1.03, y1 := 0.50) -> Array:
	var k := clampf((y0 - p.y) / (y0 - y1), 0.0, 1.0)
	var leg := pow(k, 1.15) * follow
	if leg <= 0.0:
		return [["DEF-hips", 1.0]]
	var side := smoothstep(-0.13, 0.13, p.x)
	return [["DEF-hips", 1.0 - leg], ["DEF-thigh.L", leg * side], ["DEF-thigh.R", leg * (1.0 - side)]]


static func w_leg(p: Vector3, _a := 0.0, _r := 0) -> Array:
	var side := "L" if p.x > 0.0 else "R"
	var k := smoothstep(0.62, 0.45, p.y)
	if k < 1.0:
		return [["DEF-thigh." + side, 1.0 - k], ["DEF-shin." + side, k]]
	var f := smoothstep(0.15, 0.085, p.y)
	return [["DEF-shin." + side, 1.0 - f], ["DEF-foot." + side, f]]


## 갑옷 몸통: 가슴은 등뼈, 허리 아래는 엉덩이와 다리를 조금
static func w_vest(p: Vector3, _a := 0.0, _r := 0) -> Array:
	if p.y > 1.02:
		var w := w_spine(p.y, 3)
		var s := smoothstep(0.10, 0.19, absf(p.x)) * smoothstep(1.38, 1.46, p.y)
		if s > 0.01:
			var side := "L" if p.x > 0.0 else "R"
			w = [["DEF-spine.003", 1.0 - s * 0.45], ["DEF-shoulder." + side, s * 0.45]]
		return w
	return w_skirt(p, 0.42, 1.02, 0.84)


# ------------------------------------------------------------------ 옷
## 웃옷의 몸통(목에서 띠까지). fat = 품, pat = 앞깃을 그릴지(P_TUNIC) 민무늬 천인지(P_CLOTH — 깃을 입체로 다는 장수)
func tunic(fat := 1.0, pat := P_TUNIC) -> void:
	var rings := [
		hoop(1.545, -0.045, 0.074, 0.084, 0.084, 0.62), hoop(1.516, -0.045, 0.098, 0.098, 0.096, 0.80), hoop(1.492, -0.040, 0.136, 0.112, 0.112),
		hoop(1.464, -0.034, 0.168, 0.130, 0.126), hoop(1.420, -0.026, 0.180, 0.140, 0.136), hoop(1.350, -0.018, 0.178 * fat, 0.144 * fat, 0.140),
		hoop(1.260, -0.006, 0.172 * fat, 0.140 * fat, 0.134 * fat), hoop(1.170, 0.002, 0.170 * fat, 0.134 * fat, 0.130 * fat), hoop(1.104, 0.002, 0.180 * fat, 0.142 * fat, 0.140 * fat, 0.96),
		hoop(1.070, -0.002, 0.176 * fat, 0.138 * fat, 0.138 * fat, 0.74), hoop(1.040, -0.006, 0.152, 0.122, 0.120, 0.55)]
	loft(fit(rings), n3(8, 16, 28), {"col": look["cloth"], "tint": look["tint"], "pat": pat, "w": w_torso, "n": 2.35, "us": 1.0,
		"fold": [5.0, 0.0, 0.0, 0.0, 0.0, 0.006, 0.010, 0.014, 0.022, 0.030, 0.030, 0.0]})


## 갑옷 속의 웃옷: 목둘레에 드러나는 깃만(나머지는 갑옷에 가린다)
func collar() -> void:
	var rings := [hoop(1.545, -0.045, 0.074, 0.084, 0.084, 0.62), hoop(1.522, -0.045, 0.092, 0.096, 0.094, 0.85), hoop(1.500, -0.043, 0.106, 0.104, 0.102, 0.90), hoop(1.470, -0.040, 0.112, 0.108, 0.106, 0.60)]
	loft([rings[0], rings[3]] if q == 0 else fit(rings), n3(7, 14, 26), {"col": look["cloth"], "tint": look["tint"], "pat": P_TUNIC, "w": w_torso, "n": 2.2, "us": 1.0})


## 띠 아래 옷자락. hem = 밑단 높이
func skirt(hem := 0.52, wide := 1.0) -> void:
	var y := func(t: float): return lerpf(1.040, hem, t)
	var rings := [
		hoop(y.call(0.0), -0.006, 0.150, 0.120, 0.120, 0.60), hoop(y.call(0.08), -0.008, 0.170, 0.142, 0.144, 0.86), hoop(y.call(0.24), -0.008, 0.190 * wide, 0.166 * wide, 0.166 * wide),
		hoop(y.call(0.46), -0.004, 0.212 * wide, 0.188 * wide, 0.188 * wide), hoop(y.call(0.70), 0.0, 0.230 * wide, 0.206 * wide, 0.206 * wide), hoop(y.call(0.93), 0.003, 0.246 * wide, 0.222 * wide, 0.222 * wide)]
	var deep := [9.0, 0.0, 0.010, 0.022, 0.038, 0.052, 0.062, 0.064, 0.066]
	var wf := func(p: Vector3, _a, _r): return w_skirt(p, 0.9, 1.03, hem)
	var seg := n3(9, 20, 40)
	loft(fit(rings), seg, {"col": look["cloth"], "tint": look["tint"], "pat": P_CLOTH, "w": wf, "n": 2.1, "us": 1.35, "fold": deep if q > 0 else []})
	# 밑단 띠
	var band := [hoop(y.call(0.93), 0.003, 0.2465 * wide, 0.2225 * wide, 0.2225 * wide), hoop(hem, 0.004, 0.252 * wide, 0.228 * wide, 0.228 * wide, 0.92)]
	loft(band, seg, {"col": look["trim"], "tint": look.get("trim_tint", 0.0), "pat": P_CLOTH, "w": wf, "n": 2.1, "us": 1.35, "fold": [9.0, 0.062, 0.066] if q > 0 else []})


## 소매: 어깨에서 손목까지. 아래팔에서 부풀었다가 손목 감개에 모인다
func sleeves(fat := 1.0) -> void:
	for sx in [1.0, -1.0]:
		var rings := [
			cuff(sx, 0.095, 0.042, 0.050, 0.052, 0.72), cuff(sx, 0.140, 0.062, 0.080, 0.076, 0.86), cuff(sx, 0.185, 0.070, 0.088, 0.083), cuff(sx, 0.235, 0.073 * fat, 0.084 * fat, 0.082 * fat),
			cuff(sx, 0.305, 0.070 * fat, 0.078 * fat, 0.077 * fat), cuff(sx, 0.385, 0.066 * fat, 0.073 * fat, 0.072 * fat), cuff(sx, 0.455, 0.063 * fat, 0.066 * fat, 0.068 * fat, 0.92),
			cuff(sx, 0.515, 0.063 * fat, 0.069 * fat, 0.067 * fat), cuff(sx, 0.568, 0.061 * fat, 0.070 * fat, 0.067 * fat, 0.96), cuff(sx, 0.598, 0.054, 0.060, 0.058, 0.74), cuff(sx, 0.614, 0.045, 0.047, 0.047, 0.52)]
		loft(fit(rings), n3(6, 9, 16), {"col": look.get("sleeve", look["cloth"]), "tint": look["tint"], "pat": P_CLOTH, "w": w_arm, "us": 0.46,
			"fold": [3.0, 0.0, 0.0, 0.0, 0.0, 0.025, 0.035, 0.045, 0.035, 0.030, 0.0] if q > 0 else []})


## 손목 감개(가죽 또는 천)
func bracers(col: Color, pat := P_WRAPS) -> void:
	for sx in [1.0, -1.0]:
		var rings := [cuff(sx, 0.592, 0.0475, 0.0495, 0.0495), cuff(sx, 0.660, 0.0445, 0.0455, 0.0475), cuff(sx, 0.742, 0.036, 0.038, 0.042, 0.9)]
		loft(rings if q > 0 else [rings[0], rings[2]], n3(5, 8, 14), {"col": col, "pat": pat, "w": w_arm, "us": 7.0 if pat == P_PLATE else 0.29, "vs": 1.0 if pat != P_PLATE else 28.0})


## 주먹: 손가락 마디를 살짝 접은 네모진 덩이
func fists(skin: Color) -> void:
	for sx in [1.0, -1.0]:
		var hb := [["DEF-hand." + ("L" if sx > 0.0 else "R"), 1.0]]
		var wf := func(_p, _a, _r): return hb
		var rings := [cuff(sx, 0.730, 0.022, 0.024, 0.032, 0.9, -0.012), cuff(sx, 0.762, 0.026, 0.030, 0.043, 1.0, -0.014), cuff(sx, 0.800, 0.030, 0.043, 0.049, 1.0, -0.016),
			cuff(sx, 0.842, 0.028, 0.045, 0.047, 0.95, -0.020), cuff(sx, 0.866, 0.016, 0.034, 0.038, 0.80, -0.026), cuff(sx, 0.868, 0.001, 0.001, 0.001, 0.75, -0.026)]
		loft(few(rings) if q == 0 else rings, n3(5, 8, 12), {"col": skin, "pat": P_BARE, "w": wf, "n": 3.0})
		if q > 0:
			# 엄지
			box(Vector3(sx * 0.800, AY - 0.030, AZ + 0.052), Vector3(0.062, 0.024, 0.022), Basis(Vector3.UP, sx * 0.30), skin.darkened(0.06), P_BARE, hb)


## 목도리: 병마용처럼 목을 두른 두툼한 천(목과 옷의 이음매를 덮는다)
func scarf(col: Color, tint := 0.0, thick := 1.0) -> void:
	var t := 0.017 * thick
	var rings := [hoop(1.566, -0.043, 0.070, 0.074, 0.078, 0.70), hoop(1.562, -0.043, 0.080 + t * 0.4, 0.086 + t * 0.4, 0.088 + t * 0.4), hoop(1.546, -0.043, 0.084 + t, 0.092 + t, 0.092 + t),
		hoop(1.524, -0.043, 0.088 + t, 0.096 + t, 0.096 + t, 0.94), hoop(1.508, -0.043, 0.090 + t * 0.2, 0.098 + t * 0.2, 0.098 + t * 0.2, 0.62)]
	var wf := func(p: Vector3, _a, _r): return w_spine(p.y - 0.02, 4)
	loft(rings if q > 0 else [rings[1], rings[2], rings[4]], n3(7, 14, 26), {"col": col, "tint": tint, "pat": P_CLOTH, "w": wf, "us": 0.55,
		"mod": func(p: Vector3, a: float, _r): return p - Vector3(0, 0.020 * maxf(0.0, cos(a)), 0)})


## 바지와 행전(정강이에 감은 천)
func legs(pants: Color, wraps: Color) -> void:
	for sx in [1.0, -1.0]:
		var cx: float = sx * 0.092
		var top := [hoop(0.860, -0.010, 0.050, 0.050, 0.060, 0.55, cx), hoop(0.700, -0.004, 0.064, 0.064, 0.070, 0.80, cx), hoop(0.570, 0.004, 0.075, 0.076, 0.080, 1.0, cx),
			hoop(0.490, -0.008, 0.079, 0.080, 0.084, 1.0, cx), hoop(0.452, -0.016, 0.070, 0.072, 0.076, 0.70, cx), hoop(0.436, -0.020, 0.054, 0.056, 0.060, 0.45, cx)]
		loft(few(top) if q == 0 else (fine(top) if q == 2 else top), n3(5, 8, 14), {"col": pants, "pat": P_PANTS, "w": w_leg, "us": 0.5, "fold": [3.0, 0.0, 0.02, 0.04, 0.05, 0.03, 0.0] if q > 0 else []})
		var low := [hoop(0.462, -0.020, 0.056, 0.058, 0.064, 1.0, cx), hoop(0.370, -0.044, 0.057, 0.060, 0.066, 1.0, cx), hoop(0.270, -0.046, 0.048, 0.052, 0.058, 1.0, cx),
			hoop(0.170, -0.044, 0.038, 0.044, 0.046, 1.0, cx), hoop(0.095, -0.040, 0.037, 0.046, 0.046, 0.85, cx)]
		loft([low[0], low[2], low[4]] if q == 0 else (fine(low) if q == 2 else low), n3(5, 8, 14), {"col": wraps, "pat": P_WRAPS, "w": w_leg, "us": 0.33})


## 허리띠와 청동 띠고리
func belt(col: Color, over_armor: bool, hook := true, fat := 0.0) -> void:
	var e := (0.0 if over_armor else -0.014) + fat
	var rings := [hoop(1.062, -0.002, 0.186 + e, 0.152 + e, 0.150 + e, 0.7), hoop(1.058, -0.002, 0.193 + e, 0.160 + e, 0.158 + e), hoop(1.016, -0.004, 0.195 + e, 0.162 + e, 0.160 + e), hoop(1.012, -0.004, 0.186 + e, 0.152 + e, 0.150 + e, 0.6)]
	var wf := func(p: Vector3, _a, _r): return w_spine(p.y, 1)
	loft(rings if q > 0 else [rings[1], rings[2]], n3(8, 16, 28), {"col": col, "pat": P_LEATHER, "w": wf, "n": 2.35, "us": 1.0})
	if hook and q > 0:
		box(Vector3(0.0, 1.037, 0.166 + e), Vector3(0.056, 0.034, 0.016), Basis(), M.BRONZE, P_BARE, [["DEF-hips", 1.0]])
		box(Vector3(0.040, 1.037, 0.166 + e), Vector3(0.040, 0.016, 0.020), Basis(Vector3.UP, 0.25), (M.BRONZE as Color).lightened(0.12), P_BARE, [["DEF-hips", 1.0]])


# ------------------------------------------------------------------ 갑옷
## 몸통 갑옷(앞뒤 한 벌): 목둘레에서 엉덩이까지. low = 밑단 높이, pat = 찰갑 또는 비늘, dip = 목 앞을 판 깊이(옷깃이 드러난다)
## 조끼의 겉면(위에서 아래로)
static func vest_rings(low := 0.875) -> Array:
	var e := maxf(0.0, 0.875 - low) * 0.24            # 길게 내려온 자락은 옷 위로 더 벌어진다
	return [
		hoop(1.506, -0.042, 0.108, 0.104, 0.106, 0.80), hoop(1.488, -0.040, 0.142, 0.122, 0.124), hoop(1.460, -0.034, 0.176, 0.146, 0.144), hoop(1.415, -0.026, 0.195, 0.158, 0.155),
		hoop(1.340, -0.017, 0.198, 0.165, 0.159), hoop(1.250, -0.005, 0.191, 0.157, 0.151), hoop(1.160, 0.002, 0.185, 0.151, 0.147), hoop(1.080, 0.001, 0.184, 0.151, 0.149, 0.92),
		hoop(1.030, -0.004, 0.182, 0.149, 0.147, 0.62), hoop(0.975, -0.006, 0.199, 0.170, 0.168, 0.84), hoop(low, -0.004, 0.220 + e, 0.194 + e, 0.190 + e)]


func vest(low := 0.875, pat := P_PLATE, cols := 24.0, rows := 14.5, dip := 0.0) -> void:
	var e := maxf(0.0, 0.875 - low) * 0.24
	var rings := vest_rings(low)
	var neck := func(y: float, a: float) -> float:
		return y - dip * pow(maxf(0.0, cos(a)), 1.6) * smoothstep(1.40, 1.500, y)
	var hem := func(p: Vector3, a: float, _r: int):
		if dip > 0.0 and p.y > 1.40:
			return skin_at(rings, neck.call(p.y, a), a)
		# 앞뒤는 둥글게 내려오고 옆은 다리가 움직이게 터 있다
		var k := clampf((1.0 - p.y) / 0.12, 0.0, 1.0)
		return p + Vector3(0, 0.055 * k * sin(a) * sin(a), 0)
	var seg := n3(8, 18, 32)
	loft(fit(rings), seg, {"col": look["armor"], "tint": 0.0, "pat": pat, "w": w_vest, "n": 2.35, "us": cols, "vs": rows, "mod": hem})
	if q == 0:
		return
	# 밑단 · 목둘레의 엮은 띠(두께)
	var edge: Color = look["edge"]
	var et: float = look.get("edge_tint", 0.0)
	loft([hoop(low + 0.020, -0.004, 0.2190 + e, 0.1925 + e, 0.1885 + e), hoop(low + 0.018, -0.004, 0.2250 + e, 0.1985 + e, 0.1945 + e), hoop(low - 0.006, -0.004, 0.2275 + e, 0.2010 + e, 0.1970 + e), hoop(low - 0.008, -0.004, 0.212 + e, 0.186 + e, 0.182 + e, 0.5)], seg,
		{"col": edge, "tint": et, "pat": P_BRAID, "w": w_vest, "n": 2.35, "us": 34.0, "vs": 1.0 / 0.027, "v0": -0.25, "mod": hem})
	loft([hoop(1.498, -0.042, 0.108, 0.106, 0.106, 0.5), hoop(1.514, -0.042, 0.114, 0.112, 0.112), hoop(1.512, -0.042, 0.126, 0.121, 0.121), hoop(1.499, -0.041, 0.138, 0.127, 0.127, 0.85)], seg,
		{"col": edge, "tint": et, "pat": P_BRAID, "w": w_vest, "n": 2.3, "us": 20.0, "vs": 1.0 / 0.030,
		"mod": func(p: Vector3, a: float, _r: int): return p + skin_at(rings, neck.call(1.504, a), a) - skin_at(rings, 1.504, a)})


## 소매 구멍의 테(어깨 갑옷이 없는 조끼)
func armholes() -> void:
	for sx in [1.0, -1.0]:
		var rings := [cuff(sx, 0.150, 0.068, 0.092, 0.092, 0.55), cuff(sx, 0.160, 0.080, 0.104, 0.103), cuff(sx, 0.178, 0.083, 0.106, 0.105), cuff(sx, 0.190, 0.072, 0.094, 0.092, 0.55)]
		var wf := func(_p, _a, _r): return [["DEF-spine.003", 0.55], ["DEF-shoulder." + ("L" if sx > 0.0 else "R"), 0.45]]
		loft(rings, n3(6, 10, 18), {"col": look["edge"], "tint": look.get("edge_tint", 0.0), "pat": P_BRAID, "w": wf, "us": 14.0, "vs": 1.0 / 0.030})


## 어깨 갑옷(披膊): 위팔을 지붕처럼 덮는다. far_x = 끝나는 자리, fat = 품(겹쳐 입는 윗겹), root = 시작하는 자리
func guards(far_x := 0.352, pat := P_PLATE, cols := 9.0, rows := 18.0, fat := 0.0, root := 0.130) -> void:
	var f := fat
	for sx in [1.0, -1.0]:
		var arc := Vector2(-2.25, 2.25)
		var at := func(t: float): return lerpf(root, far_x, t)
		var rings := [cuff(sx, at.call(0.0), 0.068 + f * 0.5, 0.070 + f * 0.5, 0.078 + f * 0.5, 0.80), cuff(sx, at.call(0.18), 0.083 + f, 0.088 + f, 0.094 + f), cuff(sx, at.call(0.42), 0.090 + f, 0.094 + f, 0.099 + f), cuff(sx, at.call(0.70), 0.092 + f, 0.096 + f, 0.100 + f), cuff(sx, at.call(1.0), 0.100 + f, 0.104 + f, 0.108 + f)]
		loft(fit(rings), n3(5, 9, 18), {"col": look["armor"], "pat": pat, "w": w_guard, "arc": arc, "us": cols * TAU / 4.5, "vs": rows})
		if q == 0:
			continue
		var tip: float = at.call(1.0)
		loft([cuff(sx, tip - 0.018, 0.0995 + f, 0.1035 + f, 0.1075 + f, 0.9), cuff(sx, tip - 0.016, 0.1050 + f, 0.1090 + f, 0.1130 + f), cuff(sx, tip + 0.008, 0.1080 + f, 0.1120 + f, 0.1160 + f), cuff(sx, tip + 0.009, 0.0920 + f, 0.0960 + f, 0.1000 + f, 0.5)], n3(5, 9, 18),
			{"col": look["edge"], "tint": look.get("edge_tint", 0.0), "pat": P_BRAID, "w": w_guard, "arc": arc, "us": 22.0, "vs": 1.0 / 0.027, "v0": -0.2})


# ------------------------------------------------------------------ 머리쓰개(병사)
## 상투와 이마띠: 머리끈의 끝이 뒤로 늘어진다
func topknot(hair: Color, band: Color, tint := 1.0) -> void:
	var hf := func(_p, _a, _r): return HW
	var c := Vector3(-0.018, 1.842, -0.026)
	var rings := [hoop(1.808, c.z, 0.030, 0.030, 0.030, 0.7, c.x), hoop(1.826, c.z, 0.036, 0.036, 0.036, 1.0, c.x), hoop(1.848, c.z - 0.004, 0.044, 0.042, 0.044, 1.1, c.x), hoop(1.870, c.z - 0.008, 0.038, 0.036, 0.038, 1.0, c.x), hoop(1.884, c.z - 0.010, 0.016, 0.016, 0.016, 0.9, c.x), hoop(1.886, c.z - 0.010, 0.001, 0.001, 0.001, 0.9, c.x)]
	loft([rings[1], rings[2], rings[5]] if q == 0 else rings, n3(5, 8, 14), {"col": hair, "pat": P_HAIRS, "w": hf, "us": 0.24})
	if q > 0:
		loft([hoop(1.834, c.z, 0.036, 0.036, 0.036, 1.0, c.x), hoop(1.830, c.z, 0.042, 0.042, 0.042, 1.0, c.x), hoop(1.814, c.z, 0.041, 0.041, 0.041, 0.8, c.x)], n3(5, 8, 14), {"col": band, "tint": tint, "pat": P_CLOTH, "w": hf, "us": 0.24})
	headband(band, tint)


## 무리 속 군관의 망토: 목두리 밑에 모아 단 한 폭이 등을 덮고, 깊은 주름이 세로로 흐른다(장수의 망토는 cape.gd)
func back_cape(col: Color, tint: float) -> void:
	var rings := []
	for e in [[1.480, -0.030, 0.132, 0.135, 0.8], [1.410, -0.018, 0.222, 0.214, 1.0], [1.230, -0.008, 0.268, 0.250, 1.0], [0.990, -0.005, 0.312, 0.296, 1.0], [0.750, -0.005, 0.352, 0.340, 1.0], [0.560, -0.005, 0.380, 0.372, 0.9]]:
		rings.append(hoop(e[0], e[1], e[2], 0.1, e[3], e[4]))
	var wf := func(p: Vector3, _a, _r):
		if p.y > 0.95:
			var t := smoothstep(0.98, 1.36, p.y)
			return [["DEF-spine.003", t], ["DEF-hips", 1.0 - t]]
		return w_skirt(p, 0.45, 0.95, 0.40)
	loft(fit(rings), n3(8, 26, 34), {"col": col, "tint": tint, "pat": P_CLOTH, "arc": Vector2(PI - 1.12, PI + 1.12), "w": wf, "us": 1.9,
		"fold": [21.0, 0.05, 0.045, 0.045, 0.050, 0.055, 0.060] if q > 0 else []})


func headband(col: Color, tint := 1.0) -> void:
	var hf := func(_p, _a, _r): return HW
	var tilt := func(p: Vector3, a: float, _r): return p - Vector3(0, 0.012 * cos(a + PI), 0)
	loft([hoop(1.7665, -0.002, 0.0880, 0.1130, 0.1125, 0.85), hoop(1.7640, -0.002, 0.0925, 0.1185, 0.1175), hoop(1.7370, -0.002, 0.0940, 0.1220, 0.1190), hoop(1.7345, -0.002, 0.0890, 0.1170, 0.1130, 0.7)] if q > 0 else
		[hoop(1.768, -0.002, 0.092, 0.118, 0.117), hoop(1.735, -0.002, 0.094, 0.122, 0.119)], n3(7, 14, 26), {"col": col, "tint": tint, "pat": P_CLOTH, "w": hf, "us": 0.66, "mod": tilt})
	if q > 0:
		tails(col, tint, 1.742, 0.17)


## 뒤통수에서 늘어진 끈 두 가닥
func tails(col: Color, tint: float, y: float, ln: float) -> void:
	for sx in [-1.0, 1.0]:
		var pts := [[Vector3(sx * 0.004, y, -0.124), 0.010], [Vector3(sx * 0.018, y - ln * 0.32, -0.150), 0.017], [Vector3(sx * 0.032, y - ln * 0.72, -0.166), 0.019], [Vector3(sx * 0.040, y - ln * (1.0 + 0.10 * sx), -0.172), 0.015]]
		var rings := []
		for e in pts:
			rings.append([e[0], Vector3(e[1], 0, 0), Vector3(0, 0, 0.0035), Vector3(0, 0, -0.0035), 1.0])
		var wf := func(p: Vector3, _a, _r): return [["DEF-head", 1.0 - clampf((1.70 - p.y) * 2.5, 0.0, 0.5)], ["DEF-spine.003", clampf((1.70 - p.y) * 2.5, 0.0, 0.5)]]
		loft(rings, 4 if q < 2 else 6, {"col": col, "tint": tint, "pat": P_CLOTH, "w": wf, "us": 0.08})


## 두건(幘): 머리를 감싼 천. 앞이 낮고 뒤가 솟는다
func hood(col: Color, tint: float, band: Color, band_tint := 0.0) -> void:
	var hf := func(_p, _a, _r): return HW
	var lift := func(p: Vector3, a: float, _r: int): return p - Vector3(0, 0.012 * cos(a + PI), 0)
	var rings := [hoop(1.738, -0.002, 0.0925, 0.1200, 0.1180, 0.85), hoop(1.776, -0.004, 0.0955, 0.1190, 0.1235), hoop(1.814, -0.012, 0.0915, 0.1030, 0.1200), hoop(1.841, -0.026, 0.0770, 0.0780, 0.1050, 0.96), hoop(1.856, -0.044, 0.0580, 0.0520, 0.0800, 0.94),
		hoop(1.868, -0.060, 0.0430, 0.0400, 0.0540, 1.04), hoop(1.876, -0.066, 0.0240, 0.0240, 0.0300, 1.02), hoop(1.879, -0.068, 0.001, 0.001, 0.001, 1.0)]
	loft([rings[0], rings[2], rings[5], rings[7]] if q == 0 else (fine(rings) if q == 2 else rings), n3(7, 13, 24), {"col": col, "tint": tint, "pat": P_CAP, "w": hf, "us": 0.66, "mod": lift, "fold": [5.0, 0.0, 0.0, 0.03, 0.06, 0.03, 0.0]})
	if q == 0:
		return
	loft([hoop(1.766, -0.003, 0.0940, 0.1190, 0.1200, 0.7), hoop(1.764, -0.003, 0.0975, 0.1230, 0.1245), hoop(1.738, -0.002, 0.0970, 0.1245, 0.1235), hoop(1.735, -0.002, 0.0915, 0.1190, 0.1170, 0.6)], n3(7, 13, 24), {"col": band, "tint": band_tint, "pat": P_CLOTH, "w": hf, "us": 0.66, "mod": lift})
	# 뒤에서 묶은 매듭과 자락
	var kn := Vector3(0, 1.748, -0.134)
	loft([hoop(kn.y + 0.020, kn.z, 0.004, 0.004, 0.004, 0.9), hoop(kn.y + 0.012, kn.z, 0.020, 0.014, 0.014), hoop(kn.y - 0.010, kn.z, 0.022, 0.015, 0.015), hoop(kn.y - 0.022, kn.z, 0.004, 0.004, 0.004, 0.7)], 6, {"col": col, "tint": tint, "pat": P_CAP, "w": hf, "us": 0.1})
	tails(col, tint, 1.742, 0.13)


## 쇠투구: 쇳조각을 엮은 바가지와 목을 덮는 드림, 꼭대기의 붉은 술
func helmet(iron: Color, plume: Color, plume_tint := 1.0) -> void:
	var hf := func(_p, _a, _r): return HW
	var rings := [hoop(1.742, -0.001, 0.1010, 0.1270, 0.1250, 0.9), hoop(1.780, -0.003, 0.1015, 0.1240, 0.1260), hoop(1.824, -0.008, 0.0935, 0.1110, 0.1170), hoop(1.862, -0.014, 0.0720, 0.0840, 0.0900, 1.05), hoop(1.890, -0.018, 0.0400, 0.0460, 0.0500, 1.1), hoop(1.904, -0.020, 0.0140, 0.0150, 0.0160, 1.1), hoop(1.920, -0.020, 0.0090, 0.0090, 0.0090, 1.0)]
	loft([rings[0], rings[2], rings[4], rings[6]] if q == 0 else (fine(rings) if q == 2 else rings), n3(7, 14, 26), {"col": iron, "pat": P_IRON, "w": hf, "us": 14.0, "vs": 21.0})
	if q > 0:
		loft([hoop(1.756, -0.001, 0.1015, 0.1275, 0.1255, 0.7), hoop(1.754, -0.001, 0.1055, 0.1315, 0.1295), hoop(1.736, -0.001, 0.1050, 0.1315, 0.1290), hoop(1.733, -0.001, 0.0980, 0.1240, 0.1220, 0.5)], n3(7, 14, 26), {"col": iron.darkened(0.35), "pat": P_BARE, "w": hf})
	# 목덜미와 볼을 덮는 드림(앞은 트임)
	var nf := func(p: Vector3, _a, _r):
		var k := clampf((1.68 - p.y) * 3.0, 0.0, 0.35)
		return [["DEF-head", 1.0 - k], ["DEF-spine.003", k]]
	var arc := Vector2(1.02, TAU - 1.02)
	var drop := [hoop(1.746, -0.002, 0.1000, 0.1260, 0.1240, 0.7), hoop(1.690, -0.006, 0.1080, 0.1280, 0.1330), hoop(1.630, -0.012, 0.1230, 0.1340, 0.1480), hoop(1.590, -0.016, 0.1360, 0.1400, 0.1620, 0.95)]
	loft([drop[0], drop[3]] if q == 0 else drop, n3(5, 11, 22), {"col": iron.darkened(0.12), "pat": P_IRON, "w": nf, "arc": arc, "us": 13.0 * TAU / 4.24, "vs": 21.0})
	# 술
	var pl := [[Vector3(0, 1.912, -0.020), 0.006], [Vector3(0, 1.940, -0.024), 0.022], [Vector3(0, 1.962, -0.044), 0.030], [Vector3(0, 1.952, -0.084), 0.027], [Vector3(0, 1.905, -0.118), 0.020], [Vector3(0, 1.850, -0.134), 0.004]]
	var pr := []
	for e in pl:
		pr.append([e[0], Vector3(e[1], 0, 0), Vector3(0, float(e[1]) * 0.7, float(e[1]) * 0.7), Vector3(0, -float(e[1]) * 0.7, -float(e[1]) * 0.7), 1.0])
	loft([pr[0], pr[2], pr[5]] if q == 0 else pr, n3(4, 7, 12), {"col": plume, "tint": plume_tint, "pat": P_HAIRS, "w": hf, "us": 0.20})


## 가죽 모자(皮弁): 기병. 턱끈으로 묶는다
func leather_cap(col: Color) -> void:
	var hf := func(_p, _a, _r): return HW
	var lift := func(p: Vector3, a: float, _r): return p - Vector3(0, 0.016 * cos(a + PI), 0)
	var rings := [hoop(1.764, -0.004, 0.0900, 0.1140, 0.1140, 0.6), hoop(1.762, -0.004, 0.0960, 0.1200, 0.1200, 0.8), hoop(1.782, -0.006, 0.0965, 0.1170, 0.1215, 0.92), hoop(1.814, -0.012, 0.0900, 0.1020, 0.1150), hoop(1.842, -0.020, 0.0700, 0.0760, 0.0920, 1.04), hoop(1.860, -0.026, 0.0400, 0.0420, 0.0540, 1.05), hoop(1.867, -0.028, 0.001, 0.001, 0.001)]
	loft([rings[1], rings[3], rings[6]] if q == 0 else (fine(rings) if q == 2 else rings), n3(7, 13, 24), {"col": col, "pat": P_LEATHER, "w": hf, "us": 0.66, "mod": lift})
	if q == 0:
		return
	for sx in [-1.0, 1.0]:
		var pts := [Vector3(sx * 0.090, 1.752, 0.010), Vector3(sx * 0.085, 1.690, 0.026), Vector3(sx * 0.070, 1.620, 0.052), Vector3(sx * 0.020, 1.556, 0.100)]
		var rs := []
		for p in pts:
			rs.append([p, Vector3(0, 0, 0.007), Vector3(sx * 0.004, 0.0, 0), Vector3(-sx * 0.004, 0, 0), 1.0])
		loft(rs, 4, {"col": Color(0.07, 0.055, 0.05), "pat": P_BARE, "w": hf})
