extends RefCounted
## 성을 두고 싸울 때의 땅: 어디를 걸을 수 있고, 얼마나 높고, 저리로 가려면 어디를 거쳐야 하는가.
## 벽은 z −84에서 북쪽으로. 바깥(0) · 벽 위(1) · 성안 마당(2) 세 층이고, 층은 자리만으로 정해진다(crowd.gd의 평면 셈을 그대로 쓴다).
## 바깥 ↔ 벽 위는 걸린 운제로, 벽 위 ↔ 마당은 안쪽 계단으로, 바깥 ↔ 마당은 열린 문으로만 지나간다.

const Z := -84.0
const TOP := 9.0
const LAD_X := [-30.0, 30.0, 46.0]      # 왼쪽 · 오른쪽 사다리와, 토산에서 건너지른 널다리(SPAN)
const SPAN := 2
const SPAN_W := 1.75               # 널다리의 반너비
const SPAN_A := -75.4              # 토산 꼭대기의 끝
const SPAN_H := 1.15               # 성가퀴를 타넘는 높이(벽 위에서)
const LAD_A := -76.2               # 사다리의 발치
const LAD_B := -82.7               # 성가퀴에 걸린 끝
const STAIR := 21.0
const STAIR_A := -91.0             # 계단의 위 · 아래
const STAIR_B := -103.0
const END := 61.0                  # 벽 위의 싸움이 미치는 끝
const LATCH := 18.4                # 벽 위에서 빗장을 드는 자리(문루 곁의 끝)
const GATE_TOP := 10.4             # 문루 앞길: 성가퀴와 문루 사이. 장수만 건너다닌다
const DEPTH := -110.8              # 마당의 북쪽 끝
const YARD := 34.0
const DIGS := [Vector2(28.5, -101.0), Vector2(-28.0, -106.0)]      # 마당의 흙일하는 자리(토산 밑 파기 · 땅굴이 뚫리는 곳)
const HEAP_R := 9.5                # 토산의 밑 · 꼭대기 반지름과 높이(성벽보다 높다)
const HEAP_TOP := 4.3
const HEAP_H := 11.0

static var on := false
static var held := 1               # 성을 가진 편
static var gate := false           # 문이 열렸나
static var ladder := [false, false, false]
static var heap := Vector4.ZERO     # 토산(earthwork.gd): x · z · 1이면 있음 · 쌓인 만큼(0~1)
static var _rects := {}


static func lay(yes: bool, team := 1) -> void:
	on = yes
	held = team
	gate = false
	ladder = [false, false, false]
	heap = Vector4.ZERO
	_rects = {}


static func open_gate(yes: bool) -> void:
	gate = yes
	_rects = {}


static func dock(k: int, yes: bool) -> void:
	ladder[k] = yes
	_rects = {}


## 문루 앞길 위인가. 문이 열려 있는 동안은 문길 바로 위(가운데)를 비워 둔다: 높이가 자리만으로 정해지므로
static func on_gate(p: Vector2) -> bool:
	return p.y < -81.9 and p.y > -85.8 and absf(p.x) < 15.6 and (not gate or absf(p.x) > 4.7)


## 0 바깥 · 1 벽 위 · 2 성안
static func zone(p: Vector2) -> int:
	if p.y >= -79.4:
		return 0
	if on_gate(p):
		return 1
	var ax := absf(p.x)
	if ax < 4.6:
		return 0 if p.y > -88.0 else 2
	if p.y > -84.2:
		return 1 if on_ladder(p) else 0
	if p.y > STAIR_A - 0.2:
		return 1
	return 1 if absf(ax - STAIR) < 1.7 and p.y > -97.0 else 2


static func on_span(p: Vector2) -> bool:
	return ladder[SPAN] and p.y < SPAN_A and p.y > -84.8 and absf(p.x - LAD_X[SPAN]) < SPAN_W


## 사다리나 널다리 위인가
static func on_ladder(p: Vector2) -> bool:
	return on_span(p) or p.y < LAD_A and p.y > -84.8 and (ladder[0] and absf(p.x - LAD_X[0]) < 1.3 or ladder[1] and absf(p.x - LAD_X[1]) < 1.3)


static func height(x: float, z: float) -> float:
	if ladder[SPAN] and absf(x - LAD_X[SPAN]) < SPAN_W and z < SPAN_A and z > -86.6:
		if z > -84.8:
			return lerpf(HEAP_H, TOP + SPAN_H, (SPAN_A - z) / (SPAN_A + 84.8))
		return TOP + SPAN_H * (z + 86.6) / 1.8          # 성가퀴 안쪽의 디딤널
	if heap.w > 0.0 and z > -83.0 and z < LAD_A:
		var m := heap_at(x, z)
		if m > 0.0:
			return m          # 성벽 밑까지 흘러내린 토산의 흙
	if z > LAD_A or z < STAIR_B:
		return 0.0
	var ax := absf(x)
	if on_gate(Vector2(x, z)):
		return GATE_TOP + 0.42 * clampf((-83.7 - z) / 0.3, 0.0, 1.0) * clampf((10.7 - ax) / 0.4, 0.0, 1.0)
	if ax < 4.6:
		return 0.0
	if z > -84.2:
		if on_ladder(Vector2(x, z)):
			return (TOP + 0.3) * clampf((LAD_A - z) / (LAD_A - LAD_B), 0.0, 1.0)
		return 0.0
	if z > STAIR_A:
		if z > -85.8 and ax < 17.5:
			return TOP + (GATE_TOP - TOP) * clampf((17.5 - ax) / 1.9, 0.0, 1.0)          # 문루로 오르는 네 단
		return TOP if ax > 15.6 else GATE_TOP
	if absf(ax - STAIR) < 1.8:
		return TOP * clampf((z - STAIR_B) / (STAIR_A - STAIR_B), 0.0, 1.0)
	return 0.0


## 토산의 비탈(없으면 0)
static func heap_at(x: float, z: float) -> float:
	var d := Vector2(x - heap.x, z - heap.y).length()
	return HEAP_H * heap.w * clampf((HEAP_R - d) / (HEAP_R - HEAP_TOP), 0.0, 1.0)


## 높이가 크게 달라 칼이 닿지 않는가
static func sheer(a: Vector2, b: Vector2) -> bool:
	return on and absf(height(a.x, a.y) - height(b.x, b.y) + (heap_at(a.x, a.y) - heap_at(b.x, b.y) if heap.w > 0.0 else 0.0)) > 2.6


## 걸어서 갈 수 없는 곳인가(부대가 과녁을 고를 때)
static func parted(a: Vector2, b: Vector2) -> bool:
	var za := zone(a)
	var zb := zone(b)
	if za == 1 or zb == 1:
		return za != zb or (a.x > 0.0) != (b.x > 0.0)
	return za != zb and not gate


## [x0, x1, z0, z1]
static func _allowed(pad: float) -> Array:
	if _rects.has(pad):
		return _rects[pad]
	var r := [[-200.0, 200.0, -78.6 + pad, 200.0], [-45.8 + pad, 45.8 - pad, -80.1 + pad, -70.0]]
	if gate:
		r.append([-4.4 + pad, 4.4 - pad, -97.0, -76.0])
	for s in [-1.0, 1.0]:
		var a: float = 16.4 + pad * 0.6
		r.append([a, END, -90.5 + pad * 0.4, -84.6 - pad * 0.3] if s > 0.0 else [-END, -a, -90.5 + pad * 0.4, -84.6 - pad * 0.3])
		r.append([s * STAIR - 1.1, s * STAIR + 1.1, STAIR_B - 2.0, -88.0])
		r.append([STAIR + 1.8 + pad, YARD, DEPTH, -94.6 - pad] if s > 0.0 else [-YARD, -STAIR - 1.8 - pad, DEPTH, -94.6 - pad])
	r.append([-STAIR + 1.8 + pad, STAIR - 1.8 - pad, DEPTH, -94.6 - pad])
	r.append([-YARD, YARD, DEPTH, STAIR_B - 0.4])
	if pad > 0.7:
		r.append([9.6, 17.6, -85.4, -84.7])
		r.append([-17.6, -9.6, -85.4, -84.7])
		if gate:
			r.append([5.2, 14.7, -84.9, -82.4])
			r.append([-14.7, -5.2, -84.9, -82.4])
		else:
			r.append([-14.7, 14.7, -84.9, -82.4])
	_rects[pad] = r
	return r


static func walk(p: Vector2, prev: Vector2, pad: float) -> Vector2:
	if p.y > LAD_A + 1.0 and prev.y > LAD_A + 1.0:
		return p
	# 성을 지키는 장수는 적의 사다리를 타고 내려가지 않는다: 사다리가 넘어지면 성 밖에 홀로 남기 때문이다
	var stay := held == 0 and pad > 0.7 and not gate and prev.y < -83.4
	if ladder[SPAN] and p.y < SPAN_A and p.y > -85.0 and not stay:
		var sx: float = LAD_X[SPAN]
		if absf(p.x - sx) < SPAN_W:
			if absf(prev.x - sx) < SPAN_W or prev.y >= SPAN_A:
				return Vector2(clampf(p.x, sx - 1.35, sx + 1.35), p.y)
			p.x = sx + signf(prev.x - sx) * (SPAN_W + 0.02)
		elif on_span(prev) and prev.y > -84.4:
			return Vector2(sx + signf(p.x - sx) * 1.35, p.y)          # 널다리 위에서는 옆으로 떨어지지 않는다
	for k in 2:
		if ladder[k] and p.y < LAD_A and p.y > -85.0 and not stay:
			var lx: float = LAD_X[k]
			if absf(p.x - lx) < 1.45:
				if absf(prev.x - lx) < 1.46:
					# 가로대를 디디고 오르니 땅에서보다 더디고, 좌우로는 비켜설 수 없다
					var w := 0.28 if pad > 0.7 else 0.5
					return Vector2(clampf(p.x, lx - w, lx + w), lerpf(prev.y, p.y, 0.5) if p.y > -83.4 else p.y)
				p.x = lx + signf(prev.x - lx) * 1.46
	if pad > 0.7 and prev.y < -81.9 and prev.y > -90.4 and absf(prev.x) < 18.0 and zone(prev) == 1:
		p = _slip(p, prev)
	var rs := _allowed(pad)
	for r in rs:
		if p.x >= r[0] and p.x <= r[1] and p.y >= r[2] and p.y <= r[3]:
			return p
	var best := p
	var bd := 1e9
	for pass_ in 2:
		for r in rs:
			if pass_ == 0 and (prev.x < r[0] - 0.05 or prev.x > r[1] + 0.05 or prev.y < r[2] - 0.05 or prev.y > r[3] + 0.05):
				continue
			var q := Vector2(clampf(p.x, r[0], r[1]), clampf(p.y, r[2], r[3]))
			var d := q.distance_squared_to(p)
			if d < bd:
				bd = d
				best = q
		if bd < 1e8:
			break
	return best


## 문루의 옆벽과 기둥에 부딪힌 장수는 앞길로 미끄러져 든다(좁은 들머리를 찾아 헤매지 않게)
static func _slip(p: Vector2, prev: Vector2) -> Vector2:
	var dx := absf(p.x - prev.x)
	var ax := absf(p.x)
	var into := ax < absf(prev.x)
	if into and ax < 17.0 and ax > 14.6 and p.y < -85.2:
		p.y = move_toward(p.y, -85.05, dx)          # 벽 위 → 단
	elif into and ax <= 14.6 and p.y < -84.7:
		p.y = move_toward(p.y, -84.4, dx)           # 단 → 앞길
	elif not into and ax > 14.4 and ax < 15.6 and p.y > -84.8:
		p.y = move_toward(p.y, -85.05, dx)          # 앞길 → 단
	return p


## 문루 앞길로 건너가는 길(장수만)
static func _cross(p: Vector2, to: Vector2) -> Vector2:
	var up := on_gate(p)
	if up and on_gate(to):
		return to
	var s := signf(to.x if up else p.x)
	if not up:
		return Vector2(s * 14.0, -84.95) if absf(p.y + 85.05) < 0.35 and absf(p.x) < 18.6 else Vector2(s * 17.9, -85.05)
	if p.x * s < 13.6:
		return Vector2(s * 14.2, -83.6)
	return Vector2(s * 18.2, -85.05) if p.y < -84.7 else Vector2(s * 14.2, -85.05)


## 분대의 닻이 있는 층에서 벗어난 자리를 그 층 안으로 들인다: 벽 위에 선 부대의 뒷줄 자리가 마당에 걸리면 그 병사만 계단을 내려갔다(우왕좌왕의 까닭)
static func snug(sp: Vector2, anchor: Vector2) -> Vector2:
	match zone(anchor):
		0:
			return Vector2(sp.x, maxf(sp.y, -77.6)) if absf(sp.x) > 3.6 or not gate else sp
		1:
			if on_gate(anchor) or on_ladder(anchor):
				return sp
			var s := signf(anchor.x)
			return Vector2(s * clampf(sp.x * s, 17.4, END - 1.0), clampf(sp.y, -89.8, -85.3))
	var q := Vector2(clampf(sp.x, -YARD + 1.0, YARD - 1.0), clampf(sp.y, DEPTH + 0.8, -95.8))
	if q.y > STAIR_B - 1.2 and absf(absf(q.x) - STAIR) < 2.4:
		q.y = STAIR_B - 1.2          # 계단의 몸
	return q


## p에서 to로 가려면 지금 어디를 보고 걸어야 하는가(갈 길이 없으면 to 그대로). lone = 장수(문루 앞길을 건널 수 있다), lane = 문길의 어느 줄로 지날까(0~1, 병사마다)
static func way(p: Vector2, to: Vector2, lone := false, lane := 0.35) -> Vector2:
	var a := zone(p)
	var b := zone(to)
	if lone and a == 1 and b == 1 and not on_ladder(p) and (on_gate(p) or on_gate(to) or not gate and (p.x > 0.0) != (to.x > 0.0)):
		return _cross(p, to)
	# 계단에 선 몸은 옆으로 내려설 수 없다: 그 계단을 다시 오를 것이 아니면 먼저 발치까지 내려간다
	if a == 2 and p.y > STAIR_B and absf(absf(p.x) - STAIR) < 1.5 and (b != 1 or (p.x > 0.0) != (to.x > 0.0)):
		return Vector2(STAIR * signf(p.x), STAIR_B - 1.6)
	if a == b and (a != 1 or (p.x > 0.0) == (to.x > 0.0)):
		return _round(p, to) if a == 2 else (_foot(p, to) if a == 0 else to)
	if a != 1 and b != 1:
		if not gate:
			return to
		var in_ := 3.5 - 2.6 * lane
		var x := clampf(p.x, -in_, in_)
		if a == 0:
			return Vector2(x, -98.0) if absf(p.x) < 3.7 and p.y < -77.6 else _foot(p, Vector2(x, -78.6))
		return Vector2(x, -75.0) if absf(p.x) < 3.7 and p.y > -96.8 else _round(p, Vector2(x, -96.0))
	if a == 0 or a == 1 and b == 0:
		var k := 0 if (p.x if a == 1 else to.x) < 0.0 else 1
		if k == 1 and ladder[SPAN] and (not ladder[1] or absf(p.x - LAD_X[SPAN]) < absf(p.x - LAD_X[1])):
			# 토산을 넘어 널다리로: 꼭대기에 올라 곧게 건넌다
			var c: float = LAD_X[SPAN]
			var near := absf(p.x - c) < 1.3
			var px := clampf(p.x, c - 1.1, c + 1.1)
			if a == 0:
				return Vector2(px, -87.6) if near and p.y < -73.2 else Vector2(px if near else c, -74.0)
			return Vector2(px, -72.5) if near else Vector2(c, -87.0)
		if not ladder[k]:
			return to
		var lx: float = LAD_X[k]
		if a == 0:
			return Vector2(lx, -86.5) if absf(p.x - lx) < 0.8 and p.y < -74.8 else _foot(p, Vector2(lx, -75.2))
		return Vector2(lx, -74.0) if absf(p.x - lx) < 0.8 else Vector2(lx, -85.6)
	var sx := STAIR * signf(p.x if a == 1 else to.x)
	if a == 1:
		return Vector2(sx, STAIR_B - 1.5) if absf(p.x - sx) < 0.9 else Vector2(sx, -88.8)
	return Vector2(sx, -88.5) if absf(p.x - sx) < 0.9 else _round(p, Vector2(sx, STAIR_B - 1.4))


## 성벽 밑에서는 걸린 사다리가 기둥처럼 가로막는다(walk): 매달린 몸은 옆으로 비켜설 수 없고, 옆구리로는 지나갈 수 없다.
## 그래서 내려설 몸은 먼저 발치 앞까지 곧게 내려서고, 지나갈 몸은 발치 앞으로 돌아간다(그대로 두면 문이 열려도 사다리에 붙어 옆으로만 걷는다)
static func _foot(p: Vector2, to: Vector2) -> Vector2:
	if p.y > LAD_A and to.y > LAD_A:
		return to
	for n in 3:
		var k := n if to.x > p.x else 2 - n          # 가는 길에 먼저 만나는 사다리부터
		if not ladder[k]:
			continue
		var c: float = LAD_X[k]
		var at := p.x - c
		if absf(to.x - c) < 1.5:          # 이 사다리의 발치나 아랫도막으로 간다: 앞에서 다가간다
			return to if absf(at) < 0.8 or to.y > LAD_A and absf(at) < 1.5 else Vector2(c, LAD_A + 1.2)
		if absf(at) < 1.5:
			return Vector2(p.x, LAD_A + 2.0) if p.y < LAD_A + 0.5 else Vector2(to.x, maxf(to.y, LAD_A + 0.9))
		if (at > 0.0) == (to.x > c):
			continue
		var side := signf(at) * 1.5
		if minf(lerpf(p.y, to.y, (c + side - p.x) / (to.x - p.x)), lerpf(p.y, to.y, (c - side - p.x) / (to.x - p.x))) < LAD_A + 0.3:
			return Vector2(c, LAD_A + 1.2)
	return to


## 마당에서는 계단이 벽처럼 가로막는다: 사이에 계단이 있으면 발치로 돌아간다(그대로 두면 계단을 사이에 두고 마주 서서 끝나지 않는다)
static func _round(p: Vector2, to: Vector2) -> Vector2:
	var dir := 1.0 if to.x > p.x else -1.0
	for s in [-dir, dir]:
		var c: float = s * STAIR
		var a := 0.0 if absf(p.x - c) < 2.0 else signf(p.x - c)          # 계단의 어느 쪽인가(0 = 발치)
		var b := 0.0 if absf(to.x - c) < 2.0 else signf(to.x - c)
		if a == b:
			continue
		if a == 0.0:
			if to.y < STAIR_B - 0.6:
				continue
			return Vector2(c + b * 3.4, STAIR_B - 1.9)
		# 이 계단을 지나는 동안 가장 벽 쪽에 있을 때의 자리
		var k0 := clampf((c - 2.7 - p.x) / (to.x - p.x), 0.0, 1.0)
		var k1 := clampf((c + 2.7 - p.x) / (to.x - p.x), 0.0, 1.0)
		if maxf(lerpf(p.y, to.y, k0), lerpf(p.y, to.y, k1)) < STAIR_B - 0.6:
			continue
		return Vector2(c + (a if p.y > STAIR_B - 1.0 else b) * 3.4, STAIR_B - 1.9)          # 이쪽 모퉁이 → 건너편 모퉁이
	return to


## 달아날 곳. INF면 늘 하던 대로
static func flee(team: int, p: Vector2) -> Vector2:
	match zone(p):
		1:
			return Vector2(signf(p.x) * (END + 1.0), -87.6)
		2:
			return Vector2(p.x * 0.7, -120.0)
	if team == held:
		return Vector2(0.0, Z + 1.5)
	return Vector2(p.x * 0.9, 17.0) if team == 1 else Vector2.INF


## 벽 위에서 세게 밀린 몸이 모서리를 넘었는가: 떨어질 자리, 아니면 INF
static func over(was: Vector2, p: Vector2) -> Vector2:
	if was.y > -84.2 or was.y < STAIR_A or absf(was.x) < 16.0:
		return Vector2.INF
	if p.y > -84.75 and not on_ladder(p):
		return Vector2(p.x, -79.8)
	if p.y < -90.35 and absf(absf(p.x) - STAIR) > 1.9:
		return Vector2(p.x, -95.8)
	return Vector2.INF
