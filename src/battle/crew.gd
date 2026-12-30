extends RefCounted
## 병기 하나를 미는 사람들(12/30 운영자: "병사가 없는데도 저절로 밀고 나가 … 혼자 성문을 부수고 있어").
## 병기에는 손잡이(가로대)마다 자리가 있고, 손잡이를 잡은 사람(hands)이 least보다 적으면 병기는 움직이지도 치지도 않는다.
## 처음부터 병기에 딸린 공병이 밀고, 쓰러지면 곁의 보병이 저절로 와서 붙는다. 일이 끝나면 가까운 보병 부대에 든다.
## 병사 쪽의 움직임은 crowd.gd의 _toil(J_PUSH), 미는 자세는 folk.gd의 "shove".

const Crowd = preload("res://src/battle/crowd.gd")

var crowd = null
var team := 0
var seats: Array = []             # 병기에서 본 자리 [Vector2(옆, 앞)…]. 먼저 채울 것부터
var men := PackedInt32Array()     # 자리마다 병사 번호(-1 빈 자리)
var least := 4
var want := 8                     # 채우려는 자리의 수
var reach := 22.0                 # 이 안의 보병이 와서 붙는다
var squads: Array[int] = []       # 딸린 공병의 분대
var hands := 0                    # 손잡이를 잡은 사람
var coming := 0                   # 오는 중인 사람
var _t := 0.0


func _init(c, t: int, at_seats: Array, few: int, many: int) -> void:
	crowd = c
	team = t
	seats = at_seats
	least = few
	want = many
	men.resize(seats.size())
	men.fill(-1)


## 딸린 공병 n명을 자리에 세운다. 자리가 없으면(사람 수의 끝) 거짓
func muster(at: Vector2, yaw: float, n: int, hp: float) -> bool:
	n = mini(n, seats.size())
	var s: int = crowd.add_squad(team, 1, at, yaw, n, 1, 90.0, hp)
	if s < 0:
		return false
	crowd.sq_bearer[s] = -1          # 깃발을 들지 않는다
	crowd.sq_floor[s] = 45.0
	squads.append(s)
	var k := 0
	for q in n:
		while k < seats.size() and men[k] >= 0:
			k += 1
		if k >= seats.size():
			break
		var i: int = crowd.sq_first[s] + q
		crowd.pos[i] = at + Crowd._rot(seats[k], yaw)
		_take(k, i)
	return true


## 병기와 함께 단번에 옮긴다(사진과 시험에서 싸움의 앞쪽을 건너뛸 때)
func place(at: Vector2, yaw: float) -> void:
	for k in seats.size():
		if men[k] >= 0:
			crowd.pos[men[k]] = at + Crowd._rot(seats[k], yaw)


func _take(k: int, i: int) -> void:
	men[k] = i
	crowd.job[i] = Crowd.J_PUSH
	crowd.tgt[i] = -1


func _fit(i: int) -> bool:
	return crowd.alive(i) and crowd.team[i] == team and crowd.job[i] == Crowd.J_PUSH and crowd.state[i] != Crowd.S_ROUT


## at · yaw = 병기의 자리와 앞, v = 나아가는 빠르기(뒤로 물러나면 -)
func tick(delta: float, at: Vector2, yaw: float, v: float) -> void:
	hands = 0
	coming = 0
	for k in seats.size():
		var i := men[k]
		if i < 0:
			continue
		if not _fit(i):
			if crowd.job[i] == Crowd.J_PUSH:
				crowd.job[i] = Crowd.J_NONE
			men[k] = -1
			continue
		crowd.job_at[i] = at + Crowd._rot(seats[k], yaw)
		crowd.job_yaw[i] = yaw
		crowd.job_v[i] = v
		if crowd.grip[i] == 1:
			hands += 1
		else:
			coming += 1
	for s in squads:
		crowd.sq_anchor[s] = at
		crowd.sq_goal[s] = at
		crowd.sq_face[s] = yaw
	_t -= delta
	if _t <= 0.0:
		_t = 0.25
		_fill(at, yaw)


## 빈 자리에 곁의 보병을 부른다(한 번에 하나, 아무도 없으면 셋)
func _fill(at: Vector2, yaw: float) -> void:
	var call_ := 3 if hands + coming == 0 else 1
	var pool: PackedInt32Array
	for k in mini(want, seats.size()):
		if men[k] >= 0:
			continue
		if pool.is_empty():
			for i in crowd.query(at, reach, team):
				if crowd.kind[i] <= 1 and crowd.job[i] == Crowd.J_NONE and crowd.tgt[i] == -1 and crowd.state[i] <= Crowd.S_WALK \
						and crowd.sq_mode[crowd.squad[i]] != Crowd.M_ROUT and not (crowd.walls and Crowd.Bulwark.zone(crowd.pos[i]) != 0):
					pool.append(i)
			if pool.is_empty():
				return
		var spot := at + Crowd._rot(seats[k], yaw)
		var best := -1
		var bd := 1e9
		for i in pool:
			var d: float = crowd.pos[i].distance_squared_to(spot)
			if d < bd and crowd.job[i] == Crowd.J_NONE:
				bd = d
				best = i
		if best < 0:
			return
		_take(k, best)
		call_ -= 1
		if call_ <= 0:
			return


## 모자라는 사람 수(0이면 움직일 수 있다)
func short() -> int:
	return maxi(0, least - hands)


## 붙은 사람만큼의 빠르기
func pace(top: float) -> float:
	if hands < least:
		return 0.0
	return top * lerpf(0.5, 1.0, clampf(float(hands - least) / maxf(1.0, seats.size() - least), 0.0, 1.0))


## 일이 끝났다: 손을 놓는다. 돌려줌: 놓은 사람들
func release() -> PackedInt32Array:
	var out := PackedInt32Array()
	for k in seats.size():
		var i := men[k]
		if i >= 0 and _fit(i):
			crowd.job[i] = Crowd.J_NONE
			out.append(i)
		men[k] = -1
	hands = 0
	coming = 0
	return out


## 딸린 공병을 보병 부대 u에 넣는다
func enlist(u) -> void:
	for s in squads:
		var n: int = crowd.sq_alive[s]
		if n <= 0:
			continue
		u.squads.append(s)
		u.men0 += n
		crowd.sq_unit[s] = u.id
		crowd.sq_floor[s] = 0.0
		crowd.sq_morale[s] = maxf(60.0, u.morale)
	squads.clear()
