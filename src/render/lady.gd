extends "res://src/render/regalia.gd"
## 여인의 차림(우희): 몸을 한 바퀴 감아 도는 긴 옷(곡거심의)과 그 밑에 겹쳐 입은 두 겹, 넓은 소매, 비단 띠.
## 머리는 가르마를 타서 귀 위로 빗어 넘겨 목덜미에서 묶었다(초상과 같게) — 늘어뜨린 머리채와 띠 자락은 doll.gd가 단다.
## 본 모습: 마왕퇴 한묘 비단 그림의 여인과 한나라 무용 도용(history.md 28절).

const P_CROWN := 3.6       # 가르마를 탄 머리(body.gdshader). 앞은 입체 얼굴
const SINK := Vector2(0.885, 0.955)            # 오른쪽 자락의 깃이 왼쪽 자락 밑으로 들어가는 곳(깃을 따라간 비율)
const NAPE := Vector3(0.0, 1.604, -0.150)     # 머리를 묶은 자리(쉬는 자세)
const BACK_KNOT := Vector3(0.0, 1.090, -0.150)      # 허리띠 뒤의 매듭
const SHANKS := [0.074, 0.070, 0.066]           # 치마가 감싸는 다리의 굵기(엉덩이 · 무릎 · 발목)
const SLIM_ARM := 0.027                         # 어깨 관절을 안으로 들인 만큼(doll.gd)
## 치마의 본: 무릎까지는 좁고 밑단이 나팔처럼 퍼진다
const CUT := [[1.060, -0.012, 0.132, 0.112, 0.112], [1.010, -0.012, 0.146, 0.124, 0.128], [0.930, -0.010, 0.168, 0.146, 0.152], [0.820, -0.008, 0.184, 0.164, 0.170], [0.680, -0.004, 0.196, 0.180, 0.186],
	[0.520, 0.0, 0.212, 0.200, 0.206], [0.360, 0.003, 0.242, 0.234, 0.240], [0.220, 0.005, 0.284, 0.278, 0.284], [0.100, 0.006, 0.334, 0.330, 0.336]]


static func attire(M, look: Dictionary) -> Dictionary:
	var out := {"v": [], "n": [], "c": [], "p": [], "b": [], "w": [], "i": []}
	var r = new(Garb.new(M, out, look, 2))
	r.flesh()
	r.shins((look["inner"] as Color).darkened(0.12), 0.80)
	r.robe()
	r.arms()
	r.waist()
	r.head()
	return out


func _init(garb) -> void:
	super(garb)
	# 어깨가 좁고 허리가 가는 몸(어깨 관절은 doll.gd가 안으로 들인다)
	trunk = [Garb.hoop(1.600, -0.046, 0.052, 0.052, 0.058), Garb.hoop(1.565, -0.046, 0.056, 0.060, 0.064), Garb.hoop(1.545, -0.046, 0.062, 0.070, 0.072), Garb.hoop(1.516, -0.045, 0.082, 0.084, 0.084), Garb.hoop(1.496, -0.043, 0.113, 0.096, 0.096),
		Garb.hoop(1.476, -0.040, 0.142, 0.108, 0.104), Garb.hoop(1.456, -0.037, 0.158, 0.117, 0.112), Garb.hoop(1.420, -0.032, 0.163, 0.126, 0.118), Garb.hoop(1.350, -0.024, 0.153, 0.132, 0.120), Garb.hoop(1.290, -0.020, 0.143, 0.126, 0.114), Garb.hoop(1.220, -0.016, 0.132, 0.112, 0.108),
		Garb.hoop(1.150, -0.014, 0.125, 0.105, 0.106), Garb.hoop(1.090, -0.013, 0.127, 0.107, 0.109), Garb.hoop(1.040, -0.012, 0.136, 0.115, 0.118)]
	over = []
	for e in CUT:
		var up := 0.004 + 0.022 * pow(clampf((1.06 - float(e[0])) / 0.96, 0.0, 1.0), 1.1)      # 치마 주름보다 바깥
		over.append(Garb.hoop(e[0], e[1], float(e[2]) + up, float(e[3]) + up, float(e[4]) + up))


# ------------------------------------------------------------------ 머리와 손발
func flesh() -> void:
	var skin: Color = l["skin"]
	var neck := func(p: Vector3, _n: Vector3, part: String):
		if part == "head":
			return p - Vector3(0, 0, g.M._face_back(p))
		var k := lerpf(0.82, 1.0, smoothstep(1.565, 1.630, p.y)) * lerpf(0.30, 1.0, smoothstep(1.500, 1.562, p.y)) * lerpf(1.0, 0.86, smoothstep(-0.05, -0.10, p.z) * smoothstep(1.62, 1.58, p.y))
		return Vector3(p.x * k, p.y, -0.045 + (p.z + 0.045) * k)
	g.M._flesh(g.o, 0, -1, {"head": [skin, P_CROWN], "neck": [skin, P_CROWN]}, neck)
	var small := func(p: Vector3, _n: Vector3, _part: String):
		var c := Vector3(0.739 * signf(p.x), 1.441, -0.066)
		return c + (p - c) * 0.90
	var hand := [skin, P_SKIN]
	for surf in 2:
		g.M._flesh(g.o, surf, -1, {"hand": hand, "f_": hand, "thumb": hand, "palm": hand}, small)
	var shoe := [Color(0.13, 0.06, 0.07), Garb.P_BARE]
	var slim := func(p: Vector3, _n: Vector3, _part: String):
		var c := Vector3(0.089 * signf(p.x), 0.0, -0.030)
		return c + (p - c) * Vector3(0.84, 0.90, 0.86)
	g.M._flesh(g.o, 0, -1, {"foot": shoe, "toe": shoe, "shin": shoe}, slim, 0.20)


## 머리통을 두른 머리채의 품: SKULL에서 d 쪽으로 나간 거리
const SKULL := Vector3(0.0, 1.712, -0.022)
static func puff(d: Vector3) -> float:
	return pow(pow(absf(d.x) / 0.106, 2.4) + pow(absf(d.y) / (0.150 if d.y > 0.0 else 0.120), 2.4) + pow(absf(d.z) / (0.146 if d.z > 0.0 else 0.114), 2.4), -1.0 / 2.4)


## 머리 가닥이 지나는 자리: 이마 선을 따라 도는 맨 앞 · 가운데 · 정수리에서 곧게 내려오는 맨 뒤. 그 사이는 이어서 채운다
const STRANDS := [
	[Vector3(0.0, 1.777, 0.104), Vector3(0.026, 1.768, 0.100), Vector3(0.052, 1.744, 0.087), Vector3(0.0725, 1.714, 0.066), Vector3(0.0865, 1.688, 0.036), Vector3(0.0935, 1.668, -0.006), Vector3(0.087, 1.648, -0.058), Vector3(0.058, 1.627, -0.108), Vector3(0.012, 1.616, -0.146)],
	[Vector3(0.0, 1.836, 0.048), Vector3(0.036, 1.830, 0.034), Vector3(0.066, 1.808, 0.014), Vector3(0.086, 1.775, -0.012), Vector3(0.096, 1.738, -0.042), Vector3(0.093, 1.702, -0.074), Vector3(0.078, 1.668, -0.106), Vector3(0.046, 1.637, -0.130), Vector3(0.010, 1.618, -0.148)],
	[Vector3(0.0, 1.861, -0.020), Vector3(0.0, 1.855, -0.052), Vector3(0.0, 1.836, -0.088), Vector3(0.0, 1.806, -0.114), Vector3(0.0, 1.770, -0.130), Vector3(0.0, 1.732, -0.138), Vector3(0.0, 1.692, -0.143), Vector3(0.0, 1.652, -0.147), Vector3(0.0, 1.620, -0.150)]]


## f: 0 이마 선 … 1 정수리, t: 0 가르마 … 1 목덜미
static func strand(f: float, t: float) -> Vector3:
	var x := t * 8.0
	var k := mini(int(x), 7)
	var at := []
	for line in STRANDS:
		at.append((line[k] as Vector3).cubic_interpolate(line[k + 1], line[maxi(0, k - 1)], line[mini(8, k + 2)], x - k))
	var p: Vector3 = (at[0] as Vector3) * (1.0 - f) * (1.0 - 2.0 * f) + (at[1] as Vector3) * 4.0 * f * (1.0 - f) + (at[2] as Vector3) * f * (2.0 * f - 1.0)
	var d := p - SKULL
	var far := d.length()
	d /= far
	var r := puff(d) * lerpf(0.970, 1.0, smoothstep(0.0, 0.12, f))
	r *= 1.0 + 0.017 * sin(f * 43.0 + 1.0) * smoothstep(0.02, 0.25, t) * (1.0 - smoothstep(0.75, 1.0, t))       # 빗살이 지나간 골
	return SKULL + d * lerpf(r, far, smoothstep(0.62, 0.95, t))


func head() -> void:
	var hair: Color = l["hair"]
	var hf := func(_p, _a, _r): return Garb.HW
	# 머리채 밑의 머리통(틈으로 살이 비치지 않게)
	g.loft(Garb.fine([Garb.hoop(1.846, -0.030, 0.001, 0.001, 0.001), Garb.hoop(1.836, -0.031, 0.040, 0.030, 0.042), Garb.hoop(1.812, -0.033, 0.068, 0.046, 0.070), Garb.hoop(1.775, -0.036, 0.086, 0.046, 0.086),
		Garb.hoop(1.730, -0.038, 0.090, 0.030, 0.094), Garb.hoop(1.690, -0.040, 0.087, 0.012, 0.096), Garb.hoop(1.650, -0.046, 0.074, 0.008, 0.092), Garb.hoop(1.618, -0.056, 0.048, 0.006, 0.080), Garb.hoop(1.604, -0.066, 0.016, 0.004, 0.056, 0.6)]), 26, {"col": hair.darkened(0.3), "pat": Garb.P_HAIRS, "w": hf, "us": 0.5})
	for s in [-1.0, 1.0]:
		# 가르마에서 귀 위를 지나 목덜미로 빗어 넘긴 머리채. 맨 앞 줄은 안으로 말아 넣는다
		var grid := []
		for j in 30:
			var f := maxf(0.0, float(j - 1) / 28.0)
			var row := PackedVector3Array()
			for i in 23:
				var t := float(i) / 22.0
				var p := strand(f, t)
				if j == 0:
					p -= (p - SKULL).normalized() * 0.014
				if i == 0:
					p -= (p - SKULL).normalized() * lerpf(0.006, 0.0008, f)      # 가르마의 골
				p.x = maxf(p.x, 0.0011 if i == 0 else 0.0)
				row.append(Vector3(p.x * s, p.y, p.z))
			grid.append(row)
		g.sheet(grid, {"col": hair, "pat": Garb.P_HAIRS, "w": hf, "out": func(p): return p - SKULL, "uv": func(r, i, _p): return Vector2(float(r) * 0.0068, float(i) * 0.013)})
		Wardrobe._ear(g.M, g.o, s, l["skin"], 0.84, 0.45)
		# 귀걸이: 옥구슬 둘
		for e in [[1.630, 0.0068], [1.613, 0.0092]]:
			var c := Vector3(s * 0.0950, e[0], 0.001)
			g.loft([Garb.hoop(c.y + float(e[1]), c.z, 0.0005, 0.0005, 0.0005, 1.0, c.x), Garb.hoop(c.y + float(e[1]) * 0.6, c.z, float(e[1]) * 0.8, float(e[1]) * 0.8, float(e[1]) * 0.8, 1.15, c.x), Garb.hoop(c.y - float(e[1]) * 0.2, c.z, float(e[1]), float(e[1]), float(e[1]), 1.0, c.x), Garb.hoop(c.y - float(e[1]), c.z, 0.0005, 0.0005, 0.0005, 0.8, c.x)], 8,
				{"col": l["jade"], "pat": Garb.P_GILT, "w": hf})
	# 목덜미의 쪽과 붉은 끈
	var nz := NAPE.z
	g.loft(Garb.fine([Garb.hoop(1.668, nz + 0.024, 0.002, 0.002, 0.002, 1.0), Garb.hoop(1.660, nz + 0.018, 0.026, 0.014, 0.020, 1.0), Garb.hoop(1.640, nz + 0.010, 0.036, 0.018, 0.028, 1.1), Garb.hoop(1.620, nz + 0.006, 0.032, 0.017, 0.027), Garb.hoop(1.606, nz, 0.021, 0.018, 0.019, 0.8)]), 16, {"col": hair, "pat": Garb.P_HAIRS, "w": hf, "us": 0.2})
	g.loft([Garb.hoop(1.614, nz, 0.020, 0.018, 0.018, 0.7), Garb.hoop(1.612, nz, 0.0255, 0.0235, 0.0235), Garb.hoop(1.600, nz, 0.0265, 0.0245, 0.0245), Garb.hoop(1.590, nz, 0.0250, 0.0230, 0.0230), Garb.hoop(1.588, nz, 0.019, 0.017, 0.017, 0.7)], 14, {"col": l["ribbon"], "pat": Garb.P_SILK, "w": hf, "us": 0.2})
	var w: Dictionary = l.get("wear", {})
	if w.get("high", false):          # 정수리에 높이 얹은 머리
		g.loft(Garb.fine([Garb.hoop(1.922, -0.056, 0.002, 0.002, 0.002), Garb.hoop(1.914, -0.056, 0.030, 0.028, 0.028), Garb.hoop(1.890, -0.056, 0.050, 0.044, 0.046, 1.1), Garb.hoop(1.862, -0.054, 0.044, 0.040, 0.040), Garb.hoop(1.842, -0.050, 0.034, 0.030, 0.034, 0.8)]), 18, {"col": hair, "pat": Garb.P_HAIRS, "w": hf, "us": 0.3})
		g.loft([Garb.hoop(1.862, -0.053, 0.040, 0.036, 0.036, 0.8), Garb.hoop(1.858, -0.053, 0.047, 0.043, 0.043), Garb.hoop(1.846, -0.052, 0.045, 0.041, 0.042), Garb.hoop(1.842, -0.051, 0.036, 0.032, 0.034, 0.8)], 16, {"col": l["ribbon"], "pat": Garb.P_SILK, "w": hf, "us": 0.2})
	pins(bool(w.get("plain", false)))


## 쪽에 꽂은 옥비녀와, 걸을 때마다 흔들리는 금장식(보요)
func pins(plain := false) -> void:
	var hf := func(_p, _a, _r): return Garb.HW
	var rod := func(a: Vector3, b: Vector3, r: float, col: Color):
		var t := (b - a).normalized()
		var u := t.cross(Vector3.UP).normalized() if absf(t.y) < 0.9 else Vector3.RIGHT
		var v := u.cross(t)
		g.loft([[a, u * r * 0.5, v * r * 0.5, v * r * -0.5, 1.0], [a.lerp(b, 0.04), u * r, v * r, v * -r, 1.0], [a.lerp(b, 0.96), u * r, v * r, v * -r, 1.0], [b, u * r * 0.5, v * r * 0.5, v * r * -0.5, 1.0]], 7, {"col": col, "pat": Garb.P_GILT, "w": hf})
	rod.call(Vector3(-0.092, 1.668, -0.142), Vector3(0.092, 1.628, -0.142), 0.0046, l["jade"])
	if plain:
		return
	var gold := GOLD.lightened(0.12)
	var c := Vector3(-0.098, 1.670, -0.142)
	g.loft([Garb.hoop(c.y + 0.012, c.z, 0.001, 0.001, 0.001, 1.0, c.x), Garb.hoop(c.y + 0.006, c.z, 0.009, 0.009, 0.009, 1.1, c.x), Garb.hoop(c.y - 0.006, c.z, 0.009, 0.009, 0.009, 1.0, c.x), Garb.hoop(c.y - 0.012, c.z, 0.001, 0.001, 0.001, 0.9, c.x)], 9, {"col": l["jade"], "pat": Garb.P_GILT, "w": hf})
	# 오른쪽 옆머리의 금장식: 잎 다섯과 늘어진 구슬 세 줄
	var out := Vector3(-0.86, 0.46, -0.06).normalized()
	var o := SKULL + out * (puff(out) - 0.004)
	var u := out.cross(Vector3.FORWARD).normalized()
	var v := out.cross(u)
	for i in 5:
		var t := lerpf(-1.25, 1.25, float(i) / 4.0)
		var d := (u * -cos(t) + v * sin(t)).normalized()
		var s := out.cross(d)
		var ln := 0.030 if i == 2 else 0.025
		g.loft([[o + out * 0.010, s * 0.003, out * 0.003, out * -0.003, 0.8], [o + out * 0.014 + d * ln * 0.45, s * 0.0075, out * 0.0030, out * -0.0030, 1.0], [o + out * 0.013 + d * ln * 0.85, s * 0.0055, out * 0.0024, out * -0.0024, 1.1], [o + out * 0.011 + d * ln, s * 0.0008, out * 0.0008, out * -0.0008, 1.0]], 6, {"col": gold, "pat": Garb.P_GILT, "w": hf})
	for i in 3:
		var a := o + out * 0.014 + v * (float(i) - 1.0) * 0.012 - Vector3(0, 0.004, 0)
		var ln := 0.052 if i == 1 else 0.040
		rod.call(a, a - Vector3(0, ln, 0), 0.0012, gold)
		var b := a - Vector3(0, ln + 0.004, 0)
		g.loft([Garb.hoop(b.y + 0.005, b.z, 0.0005, 0.0005, 0.0005, 1.0, b.x), Garb.hoop(b.y, b.z, 0.0050, 0.0050, 0.0050, 1.0, b.x), Garb.hoop(b.y - 0.007, b.z, 0.0005, 0.0005, 0.0005, 0.8, b.x)], 7, {"col": l["jade"] if i == 1 else gold, "pat": Garb.P_GILT, "w": hf})


# ------------------------------------------------------------------ 옷
func robe() -> void:
	var cloth: Color = l["cloth"]
	var inner: Color = l["inner"]
	var hem: Color = l["hem"]
	var wt := func(p: Vector3, _a, _r): return Garb.w_torso(p)
	# 흰 속옷: 깃 사이로 보이는 만큼
	g.loft([Garb.hoop(1.552, -0.046, 0.050, 0.052, 0.054, 0.62), Garb.hoop(1.530, -0.046, 0.060, 0.068, 0.062, 0.8), Garb.hoop(1.500, -0.044, 0.084, 0.082, 0.076, 0.9), Garb.hoop(1.455, -0.037, 0.126, 0.100, 0.096, 0.8), Garb.hoop(1.340, -0.024, 0.122, 0.104, 0.090, 0.8)], 26, {"col": inner, "pat": Garb.P_CLOTH, "w": wt, "n": 2.3})
	# 윗몸: 앞은 깃을 따라 트이고 뒤는 목덜미까지 올라온다
	var path := curve(COLLAR_LONG, 46)
	var grid := []
	for r in 17:
		var t := float(r) / 16.0
		var row := PackedVector3Array()
		for s in 45:
			var a := lerpf(-PI, PI, float(s) / 44.0)
			var top := 0.0
			for q in path.size() - 1:
				if (path[q] as Vector2).x <= absf(a) and (path[q + 1] as Vector2).x >= absf(a):
					top = lerpf(path[q].y, path[q + 1].y, inverse_lerp(path[q].x, path[q + 1].x, absf(a))) - 0.010
					break
			var y := lerpf(top, 1.040, t)
			var p := Garb.skin_at(trunk, y, a, 2.25)
			var c := Vector3(0, y, -0.02)
			row.append(c + (p - c) * (1.0 + 0.030 * smoothstep(1.46, 1.10, y) * (cos(a * 5.0 + 0.6) * 0.6 + cos(a * 10.0 + 2.1 + t * 3.0) * 0.4)))
		grid.append(row)
	g.sheet(grid, {"col": cloth, "pat": Garb.P_LINEN, "w": wt, "closed": true, "out": func(p): return Vector3(p.x, 0.02, p.z + 0.03), "uv": func(_r, s, p): return Vector2(float(s) / 44.0 * 0.95, -p.y)})
	# 깃 세 겹: 옅은 속깃 · 흰 깃 · 겉옷의 검은 단. 오른쪽 자락의 끝은 왼쪽 자락 밑으로 들어간다
	wind(trunk, path, 0.012, 0.0036, 0.0040, {"col": Color("#93a3a6"), "w": wt, "pat": Garb.P_LINEN, "us": 0.05, "sink": SINK}, -0.034, -0.0140)
	wind(trunk, path, 0.017, 0.0044, 0.0068, {"col": inner.lightened(0.18), "w": wt, "pat": Garb.P_LINEN, "us": 0.07, "sink": SINK}, -0.014, -0.0130)
	wind(trunk, path, 0.0125, 0.0050, 0.0090, {"col": hem, "w": wt, "pat": Garb.P_SILK, "us": 0.05, "sink": SINK}, 0.014, -0.0120)
	wind(trunk, path, 0.0020, 0.0024, 0.0145, {"col": l["trim"], "w": wt, "pat": Garb.P_GILT, "us": 0.01, "sink": SINK}, 0.0030, -0.0100)
	# 치마 세 겹
	skirt(CUT, 0.260, 0.040, 0.034, inner, Garb.P_LINEN, [9.0, 0.072])
	skirt(CUT, 0.330, 0.074, 0.017, Color("#93a3a6"), Garb.P_LINEN, [9.0, 0.072])
	skirt(CUT, 1.060, 0.112, 0.0, cloth, Garb.P_ROBE, [9.0, 0.072])


## 소매: 어깨는 몸에 붙고 팔꿈치부터 넓게 벌어진다. 안에 흰 속소매
func arms() -> void:
	var cloth: Color = l["cloth"]
	var inner: Color = l["inner"]
	var wf := func(p: Vector3, a, r): return Garb.w_arm(Vector3(signf(p.x) * minf(0.70, absf(p.x) + SLIM_ARM * smoothstep(0.42, 0.20, absf(p.x))), p.y, p.z), a, r)
	for sx in [1.0, -1.0]:
		var rows := [[0.085, 0.006, 0.050, 0.046, 0.010, 0.90], [0.125, 0.015, 0.060, 0.056, 0.006, 0.96], [0.165, 0.024, 0.064, 0.060, 0.002, 1.0], [0.205, 0.036, 0.062, 0.061, 0.0, 1.0], [0.250, 0.043, 0.060, 0.061, 0.0, 1.0], [0.330, 0.049, 0.058, 0.062, -0.002, 1.0],
			[0.410, 0.053, 0.060, 0.076, -0.012, 0.97], [0.470, 0.061, 0.066, 0.102, -0.034, 1.0], [0.530, 0.068, 0.073, 0.136, -0.066, 1.0], [0.590, 0.075, 0.080, 0.172, -0.102, 1.0], [0.645, 0.081, 0.086, 0.204, -0.134, 1.0], [0.690, 0.085, 0.090, 0.224, -0.154, 1.0]]
		var rings := []
		var under := []
		for e in rows:
			rings.append(Garb.cuff(sx, e[0], e[1], e[2], e[3], e[5], 0.0, e[4]))
			if float(e[0]) > 0.45:
				under.append(Garb.cuff(sx, float(e[0]) + 0.034, float(e[1]) - 0.012, float(e[2]) - 0.012, float(e[3]) - 0.016, 0.8 if float(e[0]) < 0.6 else 1.0, 0.0, e[4]))
		var deep := [4.0]
		for i in 23:
			deep.append(0.060 * smoothstep(10.0, 22.0, float(i)))
		g.loft(under, 22, {"col": inner, "pat": Garb.P_LINEN + Garb.DROOP, "w": wf, "us": 0.7, "fold": [4.0, 0.05]})
		g.loft(Garb.fine(rings), 24, {"col": cloth, "pat": Garb.P_LINEN + Garb.DROOP, "w": wf, "us": 0.7, "fold": deep})
		g.loft([Garb.cuff(sx, 0.644, 0.081, 0.086, 0.205, 0.7, 0.0, -0.134), Garb.cuff(sx, 0.646, 0.0845, 0.0895, 0.2085, 1.0, 0.0, -0.134), Garb.cuff(sx, 0.694, 0.0885, 0.0935, 0.2290, 1.0, 0.0, -0.156), Garb.cuff(sx, 0.696, 0.084, 0.089, 0.2235, 0.7, 0.0, -0.156)], 24,
			{"col": l["hem"], "pat": Garb.P_SILK + Garb.DROOP, "w": wf, "us": 0.7, "fold": [4.0, 0.058, 0.059, 0.060, 0.060]})
		g.loft([Garb.cuff(sx, 0.639, 0.0835, 0.0885, 0.2050, 0.8, 0.0, -0.131), Garb.cuff(sx, 0.6405, 0.0860, 0.0910, 0.2080, 1.0, 0.0, -0.132), Garb.cuff(sx, 0.6435, 0.0862, 0.0912, 0.2085, 1.0, 0.0, -0.133), Garb.cuff(sx, 0.645, 0.0840, 0.0890, 0.2060, 0.8, 0.0, -0.134)], 24,
			{"col": l["trim"], "pat": Garb.P_GILT + Garb.DROOP, "w": wf, "us": 0.7, "fold": [4.0, 0.058]})


## 넓은 비단 띠, 그 위의 가는 끈과 옥고리, 앞에 늘어뜨린 끈, 뒤의 큰 매듭
func waist() -> void:
	var wf := func(p: Vector3, _a, _r): return Garb.w_spine(p.y, 2)
	var sash: Color = l["sash"]
	g.loft([Garb.hoop(1.176, -0.014, 0.122, 0.103, 0.104, 0.6), Garb.hoop(1.172, -0.014, 0.1325, 0.1130, 0.1140), Garb.hoop(1.130, -0.013, 0.1310, 0.1115, 0.1130), Garb.hoop(1.080, -0.012, 0.1345, 0.1145, 0.1165), Garb.hoop(1.030, -0.012, 0.1460, 0.1250, 0.1280), Garb.hoop(1.026, -0.012, 0.136, 0.115, 0.118, 0.55)], 34,
		{"col": sash, "pat": Garb.P_SILK, "w": wf, "n": 2.2, "us": 0.9, "fold": [6.0, 0.0, 0.006, 0.0, 0.008, 0.0]})
	for y in [1.118, 1.086]:
		var f := 0.0025 if y < 1.1 else 0.0
		g.loft([Garb.hoop(y + 0.006, -0.013, 0.131, 0.111, 0.113, 0.7), Garb.hoop(y + 0.004, -0.013, 0.1355 + f, 0.1160 + f, 0.1175 + f), Garb.hoop(y - 0.004, -0.013, 0.1355 + f, 0.1160 + f, 0.1175 + f), Garb.hoop(y - 0.006, -0.013, 0.131, 0.111, 0.113, 0.7)], 34, {"col": l["ribbon"] if y > 1.1 else l["hem"], "pat": Garb.P_BRAID, "w": wf, "n": 2.2, "us": 44.0, "vs": 60.0})
	# 앞의 옥고리
	var c := Vector3(0.0, 1.102, 0.107)
	var ring := []
	for i in 19:
		var t := TAU * float(i) / 18.0
		var d := Vector3(sin(t), cos(t), 0)
		ring.append([c + d * 0.020, Vector3(0, 0, 0.005), d * 0.0085, d * -0.0085, 1.0])
	g.loft(ring, 8, {"col": l["jade"], "pat": Garb.P_GILT, "w": wf, "n": 2.8})
	tails_of_sash(l["sash"], 1.090, 0.60)
	pendant(0.72, l["ribbon"])
	# 뒤의 매듭: 고리 둘과 가운데 묶음
	var bw := [["DEF-spine.001", 0.6], ["DEF-hips", 0.4]]
	var bf := func(_p, _a, _r): return bw
	var b := Vector3(0, 1.104, -0.128)
	for s in [-1.0, 1.0]:
		var pts := []
		for i in 11:
			var t := float(i) / 10.0 * TAU * 0.86 + 0.42
			var p := b + Vector3(s * (0.052 - 0.052 * cos(t)), 0.034 * sin(t) - 0.010 * (1.0 - cos(t)), -0.010 - 0.018 * sin(t * 0.5))
			var out := Vector3(s * -cos(t), sin(t), 0.0).normalized()
			pts.append([p, out, 0.026, 0.0035, 1.0 if i < 6 else 0.8])
		band(pts, {"col": sash, "pat": Garb.P_SILK, "w": bf, "us": 0.1})
	g.loft([Garb.hoop(b.y + 0.024, b.z - 0.008, 0.004, 0.004, 0.004, 0.8, 0.0), Garb.hoop(b.y + 0.016, b.z - 0.008, 0.019, 0.016, 0.020, 1.0, 0.0), Garb.hoop(b.y - 0.016, b.z - 0.008, 0.021, 0.016, 0.021, 1.0, 0.0), Garb.hoop(b.y - 0.026, b.z - 0.008, 0.005, 0.005, 0.005, 0.7, 0.0)], 10, {"col": sash.darkened(0.12), "pat": Garb.P_CLOTH, "w": bf, "us": 0.1})
