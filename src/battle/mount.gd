extends "res://src/battle/saddle.gd"
## 들판 싸움의 말(12/31, M4-10): 영웅 · 부장 · 적장이 말을 탄 채 싸움을 시작한다. 걸음과 안장 위의 몸은 일기토의 saddle.gd를 그대로 쓰고,
## 어디로 갈지는 탄 사람(hero.gd · companion.gd · officer.gd)이 정한다. 여기서는 그 뜻을 말의 걸음으로 바꾸고(steer), 자세를 안장에 얹고(carry),
## 앞을 막은 병사를 짓밟고(trample), 떨어졌다가(throw_off) 다시 타는 것(tend)을 맡는다.
## 탄 사람의 자리(global_position)는 늘 땅 위 그대로다: 인형(doll)만 안장에 얹으므로 칼이 닿는 셈 · 카메라 · 불꽃은 걸을 때와 같은 자리를 쓴다.
## 이 노드는 탄 사람의 자식이다: 볼거리가 사람을 옮기거나 감추면 말도 함께 간다.

const Hero = preload("res://src/hero/hero.gd")

enum { ON, THROWN, FOOT, COMING, LEAP, STABLE, OFF }          # 탔다 · 떨어지는 중 · 걸어서 싸운다 · 말이 온다 · 올라탄다 · 마구간(일기토 동안) · 내리는 중

const RIDE := 1.55                     # 걸을 때의 몇 배로 달리나
const GRIP := 62.0                     # 큰 타격을 이만큼 받으면 떨어진다
const GRIP_BACK := 7.0                 # 맞지 않으면 1초에 이만큼씩 고쳐 앉는다
const FALL_SEC := 1.3
const LEAP_SEC := 0.42
const BACK := [5.0, 11.0]              # 떨어진 뒤 이 초가 지나 둘레가 비면(뒤의 것은 둘레가 차 있어도) 말이 돌아온다
const TRAMPLE_V := 5.0                 # 이보다 빠르면 앞의 병사를 짓밟는다
## 걸을 때의 몸짓 → 말 위의 몸짓(mounted.gd의 묶음에서 몇째)
const MIME := {"l1": ["light", 0], "l2": ["light", 1], "l3": ["light", 2], "l4": ["last", 0], "h0": ["heavy", 0], "h1": ["heavy", 2], "h2": ["last", 0], "h3": ["heavy", 0], "h4": ["heavy", 2], "burst": ["last", 0], "ult": ["heavy", 0]}

var mode := ON
var grip := GRIP                       # 안장 위의 버팀
var hop := 0.0                         # 뛰어오른 높이
var keep := true                       # 떨어져도 말이 돌아온다(적장은 돌아오지 않는다)
var ridden := 0.0                      # 말을 탄 채 싸운 시간(시험이 본다)
var throws := 0
var trod := 0                          # 짓밟은 병사
var _mt := 0.0                         # 지금 mode가 된 뒤의 시간
var _was := ON
var _hurt_ago := 99.0
var _from := Transform3D()             # 떨어지기 앞의 인형
var _lie := 0.0                        # 누운 쪽
var _run := {}                         # 짓밟은 병사 → 다시 짓밟을 수 있는 때
var _tr := 0.0
var _balk_cd := 0.0
var _seat := Transform3D()


func setup(b, w, side: int, hide: float, a := {}, relics: Array = []) -> void:
	super.setup(b, w, side, hide, a, relics)
	at = w.pos2()
	yaw = w.yaw


func rides() -> bool:
	return mode == ON


# ---------- 몰기 ----------
## 탄 사람이 한꺼번에 먼 데로 옮겨졌으면(장면이 바뀜 · 시험) 말도 그 자리로
func keep_up() -> void:
	if mode == ON and at.distance_to(who.pos2()) > 4.0:
		at = who.pos2()


## 말이 실제로 갈 빠르기. want = 가고 싶은 쪽과 빠르기(0이면 선다) · spur = 박차(구르기 단추): 도는 것도 달리는 것도 한순간 빨라진다
func steer(want: Vector2, delta: float, spur := false) -> Vector2:
	var sp := want.length()
	var d := angle_difference(yaw, atan2(want.x, want.y)) if sp > 0.3 else 0.0
	var most := lerpf(7.5, 3.6, clampf(v / 10.0, 0.0, 1.0)) * (2.4 if spur else 1.0)
	_w = lerpf(_w, clampf(d * 9.0, -most, most), 1.0 - exp(-(26.0 if spur else 14.0) * delta))
	yaw = wrapf(yaw + _w * delta, -PI, PI)
	var go := sp * clampf(cos(d) * 1.2, 0.12, 1.0)
	if _rear >= 0.0:
		go = 0.0
	v = move_toward(v, go, ((70.0 if spur else 13.0) if go > v else 17.0) * delta)
	return dir() * v


## 이 장의 자세를 안장에 얹는다. pose = 윗몸 · face = 칼이 향하는 쪽 · up = 등자를 딛고 일어선 높이
func carry(pose: Dictionary, rate: float, face: float, up: float, delta: float) -> void:
	at = who.pos2()
	_t += delta
	ridden += delta
	_dip = maxf(0.0, _dip - delta)
	_hurt_ago += delta
	if _hurt_ago > 3.0:
		grip = minf(GRIP, grip + GRIP_BACK * delta)
	if _rear >= 0.0:
		_rear += delta
		if _rear > REAR:
			_rear = -1.0
	var was := ph
	_seat = _step(delta)
	if ph < was - 0.5 and v > 4.2 and hop < 0.2:          # 한 걸음이 다시 시작될 때마다 말발굽 소리
		var far: float = who.pos2().distance_to(battle.hero.pos2())
		if far < 14.0:
			Game.sfx("hoof", (-11.0 if who == battle.hero else -17.0) - far * 0.8 + minf(v, 10.0) * 0.35, randf_range(0.94, 1.07) + v * 0.008)
	var twist := clampf(angle_difference(yaw, face), -2.5, 2.5)
	_wear(pose, rate, twist, twist, up, _seat, delta)


func _frame(p: Vector2, face: float) -> Transform3D:
	var f := super._frame(p, face)
	f.origin.y += hop
	return f


## 말은 탄 사람의 자식이라 그 자리에서 잰 곳에 그린다
func _draw_horse(frame: Transform3D, g: String, u: float) -> void:
	frame.origin -= who.position
	super._draw_horse(frame, g, u)


func _base() -> Vector3:
	return who.position


func _place(t: Transform3D) -> void:
	doll.transform = Transform3D(t.basis.scaled(Vector3.ONE * _s), t.origin - who.position)


# ---------- 말 위의 몸짓 ----------
## 걸을 때의 몸짓 a(이름 name, 시작한 지 now초)를 말 위의 것으로. 맞는 때는 그대로 지킨다. 돌려줌: [자세, 등자를 딛고 일어선 높이]
func mime(a: Dictionary, name: String, now: float) -> Array:
	var dur := float(a["dur"])
	var hits: Array = a.get("hits", [])
	if hits.is_empty() or not MIME.has(name) or a.has("throw"):
		return [Doll.act_pose(a, clampf(now / dur, 0.0, 1.0), style.guard), 0.0]
	var m := deed(name)
	if (m.get("hits", []) as Array).is_empty():
		return [Doll.act_pose(a, clampf(now / dur, 0.0, 1.0), style.guard), 0.0]
	# 여러 번 때리는 기술은 그 사이의 가운데에서 다음 칼질로 넘어간다
	var i := 0
	while i < hits.size() - 1 and now > (float(hits[i][0]) + float(hits[i + 1][0])) * 0.5 * dur:
		i += 1
	var hit := float(hits[i][0]) * dur
	var from := 0.0 if i == 0 else (float(hits[i - 1][0]) + float(hits[i][0])) * 0.5 * dur
	var till := dur if i == hits.size() - 1 else (float(hits[i][0]) + float(hits[i + 1][0])) * 0.5 * dur
	var p := float(m["hits"][0][0])
	var length := float(m["dur"])
	var k := p
	if now < hit:
		k = p - (hit - now) * maxf(1.0, p * length / maxf(hit - from, 0.08)) / length
	else:
		k = p + (now - hit) * maxf(1.0, (1.0 - p) * length / maxf(till - hit, 0.08)) / length
	k = clampf(k, 0.0, 1.0)
	return [Doll.act_pose(m, k, style.guard), _rise_of(m, k)]


## 걸을 때의 몸짓 name에 맞는 말 위의 몸짓(적장이 제 공격에 쓴다)
func deed(name: String) -> Dictionary:
	var pick: Array = MIME.get(name, ["light", 0])
	var key: String = style.last if pick[0] == "last" else (style[pick[0]] as Array)[int(pick[1]) % (style[pick[0]] as Array).size()]
	return _acts[key]


# ---------- 짓밟기 ----------
## 달리는 말 앞의 적을 밀쳐 쓰러뜨린다. 창을 세운 줄의 앞은 뚫지 못하고 말이 놀라 선다. ours = 우리 편이 탔나 · k = 세기. 돌려줌: 쓰러뜨린 수
func trample(delta: float, ours: bool, k := 1.0) -> int:
	_tr -= delta
	_balk_cd -= delta
	if v < TRAMPLE_V or _tr > 0.0 or hop > 0.5:
		return 0
	_tr = 0.05
	var c = battle.crowd
	var d := dir()
	var n := 0
	var felled := 0
	for j in c.query(at + d * 1.15, 1.2, Crowd.ZHAO if ours else Crowd.HAN):
		if float(_run.get(j, -1.0)) > c.time or c.state[j] in [Crowd.S_FLY, Crowd.S_DEAD]:
			continue
		if c.walls and battle.Battlefield.Bulwark.sheer(at, c.pos[j]):
			continue
		var s: int = c.squad[j]
		if ours and k >= 1.0 and _balk_cd <= 0.0 and c.ranks and c.CLASS[c.kind[j]] == c.C_INF and c.sq_brace[s] == 1 and c.side_of(s, -d) == 0 and c.sq_open[s] <= 0.0:
			_balk(j)
			return felled
		_run[j] = c.time + 0.8
		var off: Vector2 = c.pos[j] - at
		var side := Vector2(-d.y, d.x) * (1.0 if off.dot(Vector2(-d.y, d.x)) >= 0.0 else -1.0)
		var way := (d * 0.75 + side * 0.8).normalized()          # 앞이 아니라 옆으로 밀려나야 다시 밟히지 않는다
		var hard: float = clampf(v / 9.0, 0.6, 1.3) * k
		var dead: bool
		if ours:
			dead = c.smite(j, 1.5 * hard, -d, way, 6.0 * hard, 3.4 if randf() < 0.35 else 0.0, true, 0.12)
		else:
			dead = c.damage(j, 1.1 * hard, way, 5.0 * hard, 3.0 if randf() < 0.3 else 0.0, false)
		v *= 0.90 if c.wall(j, -d) else 0.975
		n += 1
		trod += 1
		if dead:
			felled += 1
			battle.fx.splash(battle.gpos(c.pos[j], 1.0), Vector3(way.x, 0.3, way.y), true, false)
		if n >= 4:
			break
	if n > 0:
		Game.sfx("hit", -9.0, 0.7)
		Game.add_shake(0.10 * n * k)
		if _run.size() > 160:
			for j in _run.keys():
				if float(_run[j]) < c.time:
					_run.erase(j)
	return felled


## 세워 둔 창 앞: 말이 앞발을 들고 물러선다
func _balk(j: int) -> void:
	_balk_cd = 2.4
	rear()
	v = 0.0
	Game.sfx("gallop", -6.0, 1.25)
	battle.fx.dust(battle.gpos(at + dir() * 1.2, 0.05), 1.6, 10, 1.0)
	battle.mount_balked(self, j)


# ---------- 떨어지기 ----------
## 크게 맞았다: 버팀이 다하면 참(떨어질 때)
func jar(dmg: float) -> bool:
	grip -= dmg
	_hurt_ago = 0.0
	stumble(0.4)
	return grip <= 0.0


## 말에서 떨어진다. way = 날아가는 쪽. 말은 달아난다
func throw_off(way: Vector2) -> void:
	if mode != ON:
		return
	throws += 1
	_from = doll.transform
	_lie = atan2(way.x, way.y) + PI
	_horse_at = at
	_horse_yaw = yaw
	_horse_v = maxf(v, 7.0)
	hop = 0.0
	_ground(false)
	_go(THROWN)
	battle.fx.dust(battle.gpos(at, 0.1), 1.6, 10, 1.2)
	Game.sfx("fall", -1.0, 0.85)


## 걸어서 싸울 자리(성벽 밑)에 다 왔다: 말에서 내린다
func hop_off() -> void:
	if mode != ON:
		return
	_from = doll.transform
	_from.origin += who.position
	_horse_at = at
	_horse_yaw = yaw
	_horse_v = v * 0.5
	hop = 0.0
	_ground(false)
	_go(OFF)
	Game.sfx("fall", -9.0, 1.3)


## 내리는 동안(탄 사람이 매 장 부른다): 말의 왼쪽으로 내려선다. 다 내렸으면 참
func climb_down(delta: float) -> bool:
	_mt += delta
	var k := smoothstep(0.0, 1.0, clampf(_mt / LEAP_SEC, 0.0, 1.0))
	var d := dir()
	var p: Vector2 = battle.clamp_hero(at + d * minf(v, 5.0) * 0.12 * k + Vector2(d.y, -d.x) * 1.05 * k, who.pos2())
	who.global_position = Vector3(p.x, battle.ground_y(p), p.y)
	var a := Transform3D(_from.basis.orthonormalized(), _from.origin)
	var t := a.interpolate_with(Transform3D(Basis(Vector3.UP, who.yaw), who.position), k)
	t.origin.y += 0.42 * sin(k * PI)
	doll.transform = Transform3D(t.basis.orthonormalized().scaled(Vector3.ONE * _s), t.origin - who.position)
	var pose := _foot_guard().duplicate()
	pose.merge(LEGS if k < 0.35 else {"leg_r": Vector3(0.35, 0, 0), "knee_r": Vector3(0.7, 0, 0), "leg_l": Vector3(-0.5, 0, 0), "knee_l": Vector3(0.6, 0, 0)}, true)
	doll.apply(pose, 22.0, delta)
	_flee(delta)
	if _mt < LEAP_SEC:
		return false
	_set_down()
	doll.vigor.bump(-1.2)
	_go(FOOT)
	return true


func _go(m: int) -> void:
	mode = m
	_mt = 0.0
	if m == ON:
		_ground(true)


## 떨어지는 동안의 몸(탄 사람이 매 장 부른다). stay = 쓰러진 채 일어나지 않는다. 다 일어섰으면 참
func tumble(delta: float, stay := false) -> bool:
	var was := _mt
	_mt += delta
	var high: float = doll.hips_base * _s
	var u := clampf(_mt / 0.46, 0.0, 1.0)
	var up := 0.0 if stay else smoothstep(0.78, FALL_SEC, _mt)
	var flat := Basis(Vector3.UP, _lie) * Basis(Vector3.RIGHT, -PI * 0.5)          # 등을 대고 누운 몸
	var turn := _from.basis.orthonormalized().get_rotation_quaternion().slerp(flat.get_rotation_quaternion(), smoothstep(0.0, 1.0, u))
	if up > 0.0:
		turn = flat.get_rotation_quaternion().slerp(Basis(Vector3.UP, _lie).get_rotation_quaternion(), up)
	var hip0: Vector3 = _from.origin + _from.basis.orthonormalized() * Vector3(0, high, 0)
	var hip := Vector3(hip0.x * (1.0 - u), lerpf(hip0.y, 0.20 * _s, u * u) + 0.35 * sin(u * PI), hip0.z * (1.0 - u))
	hip.y = lerpf(hip.y, high, up)
	var b := Basis(turn)
	doll.transform = Transform3D(b.scaled(Vector3.ONE * _s), hip - b * Vector3(0, high, 0))
	var pose: Dictionary = FLAIL if u < 1.0 else SPRAWL
	if up > 0.0:
		pose = Doll.mix_pose(PROPPED, _foot_guard(), smoothstep(0.25, 1.0, up))
	doll.apply(pose, 16.0 if u < 1.0 else 12.0, delta)
	if was < 0.46 and _mt >= 0.46:
		doll.vigor.bump(-2.4)
		Game.sfx("fall", 0.0, 0.8)
		battle.fx.dust(battle.gpos(who.pos2(), 0.1), 2.0, 14, 1.4)
	_flee(delta)
	if stay or _mt < FALL_SEC:
		return false
	_set_down()
	_go(FOOT)
	return true


func _foot_guard() -> Dictionary:
	return Hero.stance(doll.arm_kind).guard


## 인형을 다시 땅에 세운다
func _set_down() -> void:
	_ground(false)
	doll.transform = Transform3D(Basis(Vector3.UP, who.yaw).scaled(Vector3.ONE * _s), Vector3.ZERO)
	doll.unwind()


## 주인을 잃은 말: 우리 쪽으로 달려가 기다린다
func _flee(delta: float) -> void:
	var home := Vector2(clampf(_horse_at.x, -40.0, 40.0), 12.0 if team == 0 else -96.0)
	if who.pos2().distance_to(_horse_at) > 24.0 or not keep and _mt > 6.0:
		home = _horse_at
	if post != Vector2.INF:
		home = post if _horse_at.distance_to(post) < 30.0 else _horse_at
	_trot(home, 9.5, delta)


## 빈 말을 goal 쪽으로 몬다. 돌려줌: 남은 거리
func _trot(goal: Vector2, fast: float, delta: float) -> float:
	var to := goal - _horse_at
	var l := to.length()
	var sp := minf(fast, l * 2.2)
	if l > 0.4:
		var d := angle_difference(_horse_yaw, atan2(to.x, to.y))
		_horse_yaw += clampf(d * 6.0, -4.2, 4.2) * delta
		sp *= clampf(cos(d) * 1.2, 0.25, 1.0)
	_horse_v = move_toward(_horse_v, sp if l > 0.4 else 0.0, 14.0 * delta)
	var next := _horse_at + Vector2(sin(_horse_yaw), cos(_horse_yaw)) * _horse_v * delta
	_horse_at = battle.clamp_hero(next, _horse_at)
	var g := "idle" if _horse_v < 0.35 else ("walk" if _horse_v < 2.6 else "run")
	ph = fposmod(ph + delta * (maxf(_horse_v / STRIDE, 0.85) if g == "run" else maxf(_horse_v / PACE, 0.55)), 1.0)
	_bank = lerpf(_bank, 0.0, 1.0 - exp(-4.0 * delta))
	_draw_horse(_frame(_horse_at, _horse_yaw), g, ph)
	return l


## 걸어서 싸우는 동안(탄 사람이 매 장 부른다): 말이 기다리다가 돌아온다. calm = 지금 올라타도 되는 때 · crowded = 둘레의 적.
## 돌려줌: 이 장에 올라타기 시작했으면 참
func tend(delta: float, calm: bool, crowded: int) -> bool:
	_mt += delta
	if mode == FOOT:
		_flee(delta)
		if keep and (_mt > BACK[0] and calm and crowded < 4 or _mt > BACK[1] and calm):
			_go(COMING)
			Game.sfx("gallop", -5.0)
	elif mode == COMING:
		var here: Vector2 = who.pos2()
		var l := _trot(here, 12.5, delta)
		if l < 2.4 or _mt > 7.0:
			if calm:
				at = _horse_at
				yaw = _horse_yaw
				v = _horse_v
				_from = doll.transform
				_go(LEAP)
				return true
			elif _mt > 9.0:
				_go(FOOT)
	return false


## 올라타는 동안(탄 사람이 매 장 부른다). 다 탔으면 참
func mount_up(delta: float) -> bool:
	_mt += delta
	var k := clampf(_mt / LEAP_SEC, 0.0, 1.0)
	at = at.lerp(who.pos2(), 1.0 - exp(-14.0 * delta))
	v = move_toward(v, 3.0, 24.0 * delta)
	_seat = _step(delta)
	var b := _seat.basis.orthonormalized()
	var end := Transform3D(b, _seat.origin - who.position - b * Vector3(0, doll.hips_base * _s - 0.02, 0))
	var a := _from
	a.basis = a.basis.orthonormalized()
	var t := a.interpolate_with(end, smoothstep(0.0, 1.0, k))
	t.origin.y += 0.55 * sin(k * PI)
	doll.transform = Transform3D(t.basis.orthonormalized().scaled(Vector3.ONE * _s), t.origin)
	var pose := _foot_guard().duplicate()
	pose.merge(LEGS if k > 0.45 else {"leg_r": Vector3(-1.0, 0, 0), "knee_r": Vector3(1.3, 0, 0), "leg_l": Vector3(0.3, 0, 0), "knee_l": Vector3(0.6, 0, 0)}, true)
	doll.apply(pose, 22.0, delta)
	if k < 1.0:
		return false
	grip = GRIP
	who.yaw = yaw
	_go(ON)
	return true


## 곧바로 말 위에 앉힌다(싸움을 시작할 때 · 호위병이 끌어낸 뒤)
func settle_on(face: float) -> void:
	at = who.pos2()
	yaw = face
	v = 0.0
	_w = 0.0
	hop = 0.0
	grip = GRIP
	_rear = -1.0
	_go(ON)
	visible = true
	carry(style.guard, 0.0, face, 0.0, 0.0)


## 주인이 벽 위에 있는 동안 말은 이 자리에 서 있다(지키는 성의 마당)
var post := Vector2.INF

func tie(p: Vector2) -> void:
	post = p
	_set_down()
	_horse_at = p
	_horse_yaw = 0.0
	_horse_v = 0.0
	_go(FOOT)
	visible = true


## 일기토 동안에는 들판의 말을 감춘다(그쪽의 말이 따로 있다)
func stable(on: bool, fell := false) -> void:
	if on:
		_was = mode
		_go(STABLE)
		visible = false
		_set_down()
		return
	visible = true
	if fell or who.state == "down":
		_horse_at = who.pos2() + Vector2(4.0, 6.0)
		_horse_yaw = who.yaw
		_horse_v = 0.0
		_go(FOOT)
	else:
		settle_on(who.yaw)
