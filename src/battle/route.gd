extends RefCounted
## 좁은 길(성문 · 사다리 · 계단)을 줄지어 지나는 병사들(12/30 운영자: "일사분란하게 침략이 되어야 되는데 … 우와좌왕").
## 길에는 몇 줄(side)이 있고 병사는 저마다 앞사람과 gap만큼 떨어져 나아간다. 길 앞에 다 늘어설 수 없는 사람은 그 뒤에 네모반듯하게 모여
## 차례를 기다리고, 앞이 비는 대로 줄에 든다. 앞사람이 적을 만나 멈추면 뒷사람도 선다. 다 지난 사람은 done에 넘긴다.
## 병사 쪽의 움직임은 crowd.gd의 _toil(J_FILE · J_WAIT).

const Crowd = preload("res://src/battle/crowd.gd")

var crowd = null
var path := PackedVector2Array()
var cum := PackedFloat32Array()
var total := 0.0
var side := PackedFloat32Array()       # 줄마다 길 가운데에서 비킨 만큼(왼쪽 -, 나아가는 쪽에서 보아)
var gap := 1.3
var pace := 4.2
var line := 10.0                       # 길 앞에 늘어서는 길이
var wide := 7                          # 기다리는 사람들이 한 줄에 몇 명
var tail := true                       # 거짓이면 길 앞에 늘어설 자리가 없다(벽 위의 계단 어귀): 선 자리에서 기다렸다가 어귀로 바로 간다
var rows: Array = []                   # 줄마다 병사 번호(앞에서부터)
var par := {}                          # 병사 → 길에서의 자리(음수면 아직 길 앞)
var done: Callable
var passed := 0                        # 지나간 사람
var _wait: Array[int] = []             # 줄에 들 차례를 기다리는 사람
var _stuck := {}


func _init(c, pts: PackedVector2Array, lanes: PackedFloat32Array, apart: float, speed: float, then: Callable) -> void:
	crowd = c
	path = pts
	side = lanes
	gap = apart
	pace = speed
	done = then
	cum.append(0.0)
	for k in range(1, pts.size()):
		total += pts[k].distance_to(pts[k - 1])
		cum.append(total)
	for k in lanes.size():
		rows.append([])


## 길을 따라 s만큼 간 곳의 q째 줄
func at(s: float, off: float) -> Vector2:
	var k := 0
	while k < path.size() - 2 and s > cum[k + 1]:
		k += 1
	var d := (path[k + 1] - path[k]).normalized()
	return path[k] + d * (s - cum[k]) + Vector2(-d.y, d.x) * off


func yaw_at(s: float) -> float:
	var k := 0
	while k < path.size() - 2 and s > cum[k + 1]:
		k += 1
	return Crowd.yaw_of(path[k + 1] - path[k])


## 지금 길의 어디쯤인가
func where(p: Vector2) -> float:
	var d0 := (path[1] - path[0]).normalized()
	if (p - path[0]).dot(d0) < 0.0:
		return -p.distance_to(path[0])
	var best := 0.0
	var bd := 1e9
	for k in path.size() - 1:
		var a := path[k]
		var len := cum[k + 1] - cum[k]
		var t := clampf((p - a).dot((path[k + 1] - a) / len), 0.0, len)
		var d := p.distance_squared_to(a + (path[k + 1] - a) / len * t)
		if d < bd - 0.01:
			bd = d
			best = cum[k] + t
	return best


func has(i: int) -> bool:
	return par.has(i) or _wait.has(i)


func waiting() -> int:
	var n := _wait.size()
	for r in rows:
		n += r.size()
	return n


## 이 사람들이 길에 든다. 가까운 사람부터
func add(ids: Array) -> void:
	var list := []
	for i in ids:
		if not par.has(i) and not _wait.has(i) and crowd.alive(i) and crowd.state[i] != Crowd.S_ROUT:
			list.append([where(crowd.pos[i]), i])
	list.sort_custom(func(a, b): return a[0] > b[0])
	for e in list:
		_wait.append(e[1])
		crowd.job[e[1]] = Crowd.J_WAIT
		crowd.job_at[e[1]] = crowd.pos[e[1]]
		crowd.job_v[e[1]] = pace


func _ok(i: int) -> bool:
	return crowd.alive(i) and crowd.state[i] != Crowd.S_ROUT and (crowd.job[i] == Crowd.J_FILE or crowd.job[i] == Crowd.J_WAIT)


func _drop(i: int) -> void:
	par.erase(i)
	_stuck.erase(i)
	if crowd.job[i] == Crowd.J_FILE or crowd.job[i] == Crowd.J_WAIT:
		crowd.job[i] = Crowd.J_NONE


func tick(delta: float) -> void:
	for q in rows.size():
		var row: Array = rows[q]
		var ahead := 1e9
		var k := 0
		while k < row.size():
			var i: int = row[k]
			if not _ok(i):
				row.remove_at(k)
				_drop(i)
				continue
			var real := where(crowd.pos[i])
			if real >= total - 0.6:
				row.remove_at(k)
				_drop(i)
				passed += 1
				done.call(i)
				continue
			var cap := ahead - gap
			var s := minf(minf(float(par[i]) + pace * delta, real + 2.6), cap)
			# 앞이 비었는데도 나아가지 못하면(무엇엔가 막힘) 줄에서 빼 뒷사람을 보낸다
			if crowd.tgt[i] == -1 and s - real > 1.9:
				_stuck[i] = float(_stuck.get(i, 0.0)) + delta
				if _stuck[i] > 3.5:
					row.remove_at(k)
					_drop(i)
					continue
			else:
				_stuck.erase(i)
			par[i] = s
			crowd.job[i] = Crowd.J_FILE
			crowd.job_at[i] = at(s if tail else maxf(s, 0.0), side[q])
			crowd.job_yaw[i] = yaw_at(s)
			crowd.job_v[i] = pace
			ahead = s
			k += 1
	_feed()
	_stand()


## 기다리던 사람을 줄에 넣는다: 가장 앞이 빈 줄부터
func _feed() -> void:
	for turn in rows.size() * 2:
		if _wait.is_empty():
			return
		var best := -1
		var room := -line + 0.01
		for q in rows.size():
			var last: float = float(par[rows[q].back()]) - gap if not rows[q].is_empty() else 1e9
			if last > room:
				room = last
				best = q
		if best < 0:
			return
		# 앞의 몇 사람 가운데 그 줄에 가장 가까운 사람
		var spot := at(clampf(room, -line, 0.0), side[best])
		var pick := 0
		var bd := 1e9
		for w in mini(rows.size() * 2, _wait.size()):
			var d: float = crowd.pos[_wait[w]].distance_squared_to(spot)
			if d < bd:
				bd = d
				pick = w
		var i := _wait[pick]
		_wait.remove_at(pick)
		if not _ok(i):
			_drop(i)
			continue
		par[i] = minf(room, maxf(where(crowd.pos[i]), -line * 1.6))
		crowd.job[i] = Crowd.J_FILE
		rows[best].append(i)


## 차례를 기다리는 사람들: 늘어선 줄의 뒤에 네모반듯하게
func _stand() -> void:
	var n := 0
	var y := yaw_at(-1.0)
	for k in range(_wait.size() - 1, -1, -1):
		if not _ok(_wait[k]):
			_drop(_wait[k])
			_wait.remove_at(k)
	if not tail:
		return
	for i in _wait:
		var want := at(-line - 1.8 - gap * 1.05 * (n / wide), (n % wide - (wide - 1) * 0.5) * 1.3)
		crowd.job_at[i] = want
		crowd.job_yaw[i] = y
		n += 1


## 아직 s만큼 가지 못한 사람을 놓아준다(문이 먼저 열렸다: 사다리 앞에서 기다리던 사람은 문으로 간다)
func cut(s: float) -> void:
	for r in rows:
		for k in range(r.size() - 1, -1, -1):
			if where(crowd.pos[r[k]]) < s:
				_drop(r[k])
				r.remove_at(k)
	for i in _wait:
		_drop(i)
	_wait.clear()


## 모두 놓아준다
func clear() -> void:
	for r in rows:
		for i in r:
			_drop(i)
		r.clear()
	for i in _wait:
		_drop(i)
	_wait.clear()
	par.clear()
