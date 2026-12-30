extends Node3D
## 말 탄 장수 하나(일기토 duel.gd가 둘을 부린다). 말은 기병의 메시에서 탄 사람을 뺀 것(mannequin.gd의 steed), 사람은 장수 인형 그대로.
## duel.gd가 「어디로 얼마나 빨리」와 「무슨 몸짓을 언제」를 정하면, 여기서 말을 몰고(ride) 걸음 · 기울기 · 안장 위의 자세를 맞춘다(tick).
## 윗몸은 늘 상대 쪽으로 튼다: 서서 싸우는 몸짓(hero.gd · heroes.gd)을 그대로 쓰되 다리는 말을 조이고 허리만 돌린다.

const Doll = preload("res://src/hero/doll.gd")
const Mannequin = preload("res://src/render/mannequin.gd")
const Gear = preload("res://src/render/gear.gd")
const Garb = preload("res://src/render/garb.gd")

const SIZE := 1.08                     # 말의 크기
const TOP := 13.0                      # 가장 빠른 걸음(m/s)
const STRIDE := 7.2                    # 달릴 때 한 바퀴에 나아가는 거리(crowd.gd의 기병과 같다)
const PACE := 1.9                      # 걸을 때
const FALL_G := 13.0
const REAR := 1.2                      # 앞발을 들었다 내리는 시간
## 말을 조인 다리
const LEGS := {"leg_r": Vector3(-1.12, 0.0, -0.50), "knee_r": Vector3(1.18, 0, 0), "leg_l": Vector3(-1.12, 0.0, 0.50), "knee_l": Vector3(1.18, 0, 0)}
## 고삐를 쥔 왼손
const REIN := {"arm_l": Vector3(-0.42, 0.10, 0.20), "elbow_l": Vector3(-1.05, -0.35, 0.0)}
## 활을 당긴 자세: 왼팔을 과녁으로 곧게, 오른손은 턱 밑. 가슴은 과녁의 오른쪽을 본다(그래서 허리를 과녁에서 80도쯤 덜 튼다)
const DRAWN := {"arm_l": Vector3(0.0, 0.0, 1.52), "elbow_l": Vector3.ZERO, "wrist_l": Vector3.ZERO, "arm_r": Vector3(-0.35, 0.35, -1.42), "elbow_r": Vector3(-2.45, 0.0, 0.0), "wrist_r": Vector3(-0.3, 0, 0), "head": Vector3(0.0, 1.05, 0.0)}
const REACH := {"arm_l": Vector3(-0.5, 0.0, 0.75), "elbow_l": Vector3(-0.5, 0, 0), "arm_r": Vector3(-0.7, 0.3, -0.5), "elbow_r": Vector3(-1.6, 0.0, 0.0), "wrist_r": Vector3.ZERO, "head": Vector3(0.0, 0.6, 0.0)}

var battle = null
var who = null                         # 장수(hero · companion · officer)
var doll: Node3D
var team := 0
var coat := 0.12                       # 털빛(난수 칸: 0.45~0.7이면 검은 말)
var at := Vector2.ZERO
var yaw := 0.0
var v := 0.0
var gait := "idle"
var ph := 0.0
var foe := Vector2.ZERO                # 상대의 자리(윗몸이 향하는 곳)
var eye := 1.0                         # 상대 쪽으로 윗몸을 트는 만큼(0이면 앞을 본다)
var mounted := true
var lost := false                      # 말이 사라졌다
var bow: Node3D = null
var quiet := 0.0                       # 남은 동안 고삐를 잡고 쉰다
var _w := 0.0                          # 도는 빠르기
var _bank := 0.0
var _dip := 0.0                        # 앞으로 고꾸라질 듯 휘청임(남은 초)
var _rear := -1.0                      # 앞발 들기가 시작된 뒤(초)
var _act := {}                         # {name, a 몸짓, p 맞는 때(비율), left 맞기까지 남은 초, rate}
var _guard := 0.0                      # 막는 자세(남은 초)
var _hit := 0.0                        # 맞아 젖혀진 자세(남은 초)
var _hit_dir := 1.0
var _shot := -1.0                      # 활: 당기기 시작한 뒤(초)
var _cheer := false                    # 무기를 치켜든다
var _mi: MultiMeshInstance3D
var _acts := {}
var _st := {}
var _s := 1.0                          # 인형의 크기
var _fly := {}                         # 떨어지는 중
var _dust := 0.0
var _horse_at := Vector2.ZERO          # 주인을 잃은 말
var _horse_yaw := 0.0
var _horse_v := 0.0


func setup(b, w, side: int, hide: float) -> void:
	battle = b
	who = w
	doll = w.doll
	team = side
	coat = hide
	_s = doll.scale.y
	_st = w._st if w != b.hero else {"guard": w._stand(), "acts": w.moves, "block": w._block()}
	_acts = _st.acts
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = Mannequin.crowd_mesh(Mannequin.K_CAV, false)
	mm.instance_count = 1
	_mi = MultiMeshInstance3D.new()
	_mi.multimesh = mm
	var m := Mannequin.steed_material()
	m.set_shader_parameter("han_col", b.our_color())
	m.set_shader_parameter("zhao_col", b.enemy_color())
	_mi.material_override = m
	_mi.extra_cull_margin = 4.0
	add_child(_mi)
	bow = _make_bow()
	bow.visible = false


## 끝났다: 인형을 다시 땅에 세운다
func free_rider() -> void:
	if doll != null and is_instance_valid(doll):
		_arm(false)
		doll.transform = Transform3D(Basis().scaled(Vector3.ONE * _s), Vector3.ZERO)
	if is_instance_valid(bow):
		bow.get_parent().queue_free()


func put(p: Vector2, face: float) -> void:
	at = p
	yaw = face
	v = 0.0
	_w = 0.0


func dir() -> Vector2:
	return Vector2(sin(yaw), cos(yaw))


## 가슴의 자리(불꽃과 화살이 닿는 곳)
func chest() -> Vector3:
	return doll.global_transform * Vector3(0, 1.34, 0)


# ---------- 말 몰기 ----------
## goal로 간다. gv = 그 자리가 움직이는 빠르기 · grip = 제자리로 당기는 힘(1/초) · face = 멈춰 섰을 때 볼 쪽(NAN이면 그대로) · cap = 가장 빠른 걸음
func ride(goal: Vector2, gv: Vector2, grip: float, delta: float, face := NAN, cap := TOP) -> void:
	if not mounted:
		return
	var off := goal - at
	var far := off.length()
	# 멈출 수 있을 만큼만 빨리 다가간다(지나치고 되돌아오지 않게)
	var want := gv + off.normalized() * minf(far * grip, sqrt(18.0 * far))
	var sp := minf(want.length(), cap)
	var to := yaw
	var stand := sp < 0.9 and v < 1.6
	if not stand:
		to = atan2(want.x, want.y)
	elif not is_nan(face):
		to = face
	var d := angle_difference(yaw, to)
	var most := lerpf(3.9, 2.5, clampf(v / 11.0, 0.0, 1.0))
	_w = lerpf(_w, clampf(d * 6.0, -most, most), 1.0 - exp(-10.0 * delta))
	yaw = wrapf(yaw + _w * delta, -PI, PI)
	var go := 0.0 if stand else sp * maxf(0.22, cos(d))
	if _rear >= 0.0:
		go = 0.0
	v = move_toward(v, go, (15.0 if go > v else 13.0) * delta)
	at += dir() * v * delta
	# 자리를 옆으로 조금 밀어 맞춘다(말이 게걸음치지 않을 만큼만)
	var side := Vector2(-dir().y, dir().x)
	at += side * clampf(off.dot(side) * 1.7, -1.5, 1.5) * clampf(v / 5.0, 0.0, 1.0) * delta


## 앞발을 들고 일어선다
func rear() -> void:
	if mounted and _rear < 0.0:
		_rear = 0.0


## 말이 비틀거린다
func stumble(sec := 0.55) -> void:
	_dip = maxf(_dip, sec)


# ---------- 몸짓 ----------
## left초 뒤에 날이 닿게 휘두른다
func swing(name: String, left: float, rate := 1.0) -> void:
	var a: Dictionary = _acts.get(name, _acts["l1"])
	if (a.get("hits", []) as Array).is_empty():
		a = _acts["l1"]
	_act = {"name": name, "a": a, "p": float(a["hits"][0][0]), "left": left, "len": float(a["dur"]) / rate}
	_guard = 0.0
	quiet = 0.0


func block(sec: float) -> void:
	_guard = maxf(_guard, sec)


## 맞았다: 몸이 젖혀진다. k = 세기
func flinch(sec: float, k := 1.0) -> void:
	_hit = maxf(_hit, sec)
	_hit_dir = 1.0 if randf() < 0.5 else -1.0
	_act = {}
	_guard = 0.0
	doll.vigor.bump(-1.6 * k)


func swinging() -> bool:
	return not _act.is_empty() and float(_act.left) < 0.12 and float(_act.left) > -0.30


## 활을 꺼내 당긴다(0.75초 뒤가 놓는 때)
func draw_bow() -> void:
	_shot = 0.0
	_act = {}
	_guard = 0.0


func loose() -> Vector3:
	_shot = maxf(_shot, 10.0)          # 놓은 뒤: 손이 뒤로 튄다
	return bow.global_position


func raise(on: bool) -> void:
	_cheer = on


# ---------- 매 순간 ----------
func tick(delta: float) -> void:
	_dip = maxf(0.0, _dip - delta)
	if _rear >= 0.0:
		_rear += delta
		if _rear > REAR:
			_rear = -1.0
	if not mounted:
		_fall_tick(delta)
		return
	# 걸음: 서 있으면 멈추고, 느리면 걷고, 빠르면 달린다
	var g := "rear" if _rear >= 0.0 else ("idle" if v < 0.35 and absf(_w) < 0.5 else ("walk" if v < 2.6 else "run"))
	if g != gait:
		gait = g
	match gait:
		"run": ph = fposmod(ph + delta * maxf(v / STRIDE, 0.85), 1.0)
		"walk": ph = fposmod(ph + delta * maxf(v / PACE, 0.55), 1.0)
		"rear": ph = clampf(_rear / REAR, 0.0, 1.0)
	_bank = lerpf(_bank, clampf(_w * v * 0.030, -0.26, 0.26), 1.0 - exp(-7.0 * delta))
	var frame := _frame(at, yaw)
	_draw_horse(frame, gait, ph)
	_pose(delta, frame * Mannequin.seat("idle" if gait == "idle" else gait, ph))
	_dust -= delta
	if gait == "run" and _dust <= 0.0 and battle.fx != null and not battle.crowd.quick:
		_dust = 0.16
		battle.fx.dust(battle.gpos(at - dir() * 0.9, 0.05), 0.75 + v * 0.05, 3, 0.9)


## 말이 선 자리의 틀: 땅의 기울기와 도는 쪽으로 눕고, 휘청이면 앞이 꺼진다
func _frame(p: Vector2, face: float) -> Transform3D:
	var f := Vector2(sin(face), cos(face))
	var y: float = battle.ground_y(p)
	var up: float = battle.ground_y(p + f * 1.1) - battle.ground_y(p - f * 1.1)
	var dip := sin(clampf(_dip / 0.55, 0.0, 1.0) * PI) * 0.24
	var b := Basis(Vector3.UP, face) * Basis(Vector3.RIGHT, -atan2(up, 2.2) + dip) * Basis(Vector3.BACK, -_bank)
	return Transform3D(b.scaled(Vector3.ONE * SIZE), Vector3(p.x, y - dip * 0.35, p.y))


func _draw_horse(frame: Transform3D, g: String, u: float) -> void:
	_mi.multimesh.set_instance_transform(0, frame)
	_mi.multimesh.set_instance_custom_data(0, Color({"idle": 0.0, "run": 1.0, "rear": 2.0, "walk": 7.0}[g], u, coat, float(team)))


## 활을 들면 무기는 거둔다
func _arm(shoot: bool) -> void:
	bow.visible = shoot
	for w in [doll.sword_base, doll.left_base]:
		if w != null:
			w.visible = not shoot


## 안장 위의 자세
func _pose(delta: float, seat: Transform3D) -> void:
	var to := foe - at
	var rel := angle_difference(yaw, atan2(to.x, to.y)) if to.length() > 0.2 else 0.0
	rel = clampf(rel, -2.5, 2.5)
	var ready: Dictionary = _st.guard
	var pose: Dictionary
	var rate := 22.0
	var twist := rel * eye
	if _shot >= 0.0:
		_shot += delta
		var k := clampf(_shot / 0.55, 0.0, 1.0)
		var full := smoothstep(0.35, 1.0, k)
		pose = Doll.mix_pose(REACH, DRAWN, full if _shot < 10.0 else 1.0)
		pose["lh"] = 0.0          # 긴 자루를 쥐는 장수도 왼손을 놓는다
		if _shot >= 10.0:
			pose["arm_r"] = Vector3(-0.2, 0.0, -1.75)
			pose["elbow_r"] = Vector3(-1.3, 0.0, 0.0)
		twist = rel - 1.40 * full - 0.5 * (1.0 - full)
		if rel < 0.0:
			twist = rel + TAU - 1.40 if rel < -2.0 else rel - 1.2
		twist = clampf(twist, -2.0, 1.95)
		rate = 18.0
		_arm(k > 0.25 and _shot < 10.75)
		if _shot > 11.0:
			_shot = -1.0
			_arm(false)
	elif _hit > 0.0:
		_hit -= delta
		pose = (_acts["hit"]["keys"][0][1] as Dictionary).duplicate() if _acts.has("hit") else ready.duplicate()
		pose["torso"] = Vector3(-0.42, 0.25 * _hit_dir, 0.22 * _hit_dir)
		rate = 30.0
	elif not _act.is_empty():
		_act.left = float(_act.left) - delta
		var a: Dictionary = _act.a
		var k := float(_act.p) - float(_act.left) / float(_act.len)
		if k >= 1.0:
			_act = {}
			pose = ready.duplicate()
		else:
			pose = Doll.act_pose(a, clampf(k, 0.0, 1.0), ready)
			rate = 40.0
	elif _guard > 0.0:
		_guard -= delta
		pose = (_st.block as Dictionary).duplicate()
		rate = 26.0
	elif _cheer:
		pose = _acts["order"]["keys"][1][1].duplicate() if _acts.has("order") and not _st.guard.has("aim") else ready.duplicate()
		if _st.guard.has("aim"):
			pose["grip"] = Vector3(-0.22, 0.16, 0.10)
			pose["aim"] = Vector3(1.35, 0.1, 0.0)
			pose["torso"] = Vector3(-0.08, 0.0, 0)
		pose.merge(REIN, true)
		pose["lh"] = 0.0
		rate = 10.0
	else:
		pose = ready.duplicate()
		if quiet > 0.0:
			quiet -= delta
			twist *= 0.45
		if not _st.guard.has("aim"):
			pose.merge(REIN, true)
			pose["arm_r"] = Vector3(-0.35, 0.25, -0.30)
			pose["elbow_r"] = Vector3(-0.75, 0.0, 0.0)
			pose["wrist_r"] = Vector3(0.35, 0.0, 0.0)
	# 다리는 말을 조이고, 허리는 상대 쪽으로(어깨가 모자란 만큼은 고개가 마저 돈다)
	var out := pose.duplicate()
	out.merge(LEGS, true)
	out["hips"] = Vector3.ZERO
	out["hips_y"] = 0.0
	var tw := clampf(twist, -1.95, 1.95)
	var t: Vector3 = pose.get("torso", Vector3.ZERO)
	# 빨리 달릴수록 숙이고, 말이 앞발을 들면 그만큼 목 쪽으로 붙는다. 몸을 튼 채여도 숙임은 말의 앞쪽으로
	var tip := asin(clampf(-(seat.basis.orthonormalized().y).dot(Vector3(dir().x, 0.0, dir().y)), -1.0, 1.0))
	var lean := 0.10 + 0.13 * clampf(v / 11.0, 0.0, 1.0) + maxf(0.0, tip) * 0.85
	out["torso"] = (Basis(Vector3.RIGHT, lean) * Basis.from_euler(Vector3(t.x, t.y + tw, t.z))).get_euler()
	out["head"] = (pose.get("head", Vector3.ZERO) as Vector3) + Vector3(-lean * 0.5, clampf(rel * eye - tw, -0.9, 0.9) * (0.0 if _shot >= 0.0 else 1.0), 0.0)
	_sit(seat)
	doll.vigor.at_ease = false
	doll.apply(out, rate, delta)
	doll.set_cape(clampf(v / 8.0, 0.0, 1.5))


## 인형의 엉덩이를 안장에 얹는다
func _sit(seat: Transform3D) -> void:
	var b := seat.basis.orthonormalized()
	var o := seat.origin - b * Vector3(0, doll.hips_base * _s - 0.02, 0)
	_place(Transform3D(b, o))


func _place(t: Transform3D) -> void:
	who.position = t.origin
	who.yaw = yaw
	doll.transform = Transform3D(t.basis.scaled(Vector3.ONE * _s), Vector3.ZERO)


# ---------- 떨어지기 ----------
## 말에서 떨어진다. way = 맞은 쪽(땅의 방향). 말은 주인 없이 달아난다
func unseat(way: Vector2) -> void:
	if not mounted:
		return
	mounted = false
	_act = {}
	_shot = -1.0
	_arm(false)
	_horse_at = at
	_horse_yaw = yaw
	_horse_v = maxf(v, 6.0)
	var go := way.normalized() * 1.9 + dir() * v * 0.30
	_fly = {"t": 0.0, "p": who.position, "v": Vector3(go.x, 1.9, go.y), "yaw": atan2(way.x, way.y) + PI, "from": doll.transform.basis.orthonormalized(), "land": -1.0}


const SPRAWL := {"lh": 0.0, "torso": Vector3(-0.25, 0.25, 0.0), "head": Vector3(-0.35, 0.3, 0), "arm_r": Vector3(-0.5, 0.0, -1.25), "elbow_r": Vector3(-0.5, 0, 0), "wrist_r": Vector3(0.9, 0, 0), "arm_l": Vector3(-0.35, 0.0, 1.05), "elbow_l": Vector3(-0.9, 0, 0),
	"leg_r": Vector3(-0.75, 0.0, -0.30), "knee_r": Vector3(1.15, 0, 0), "leg_l": Vector3(-0.15, 0.0, 0.28), "knee_l": Vector3(0.35, 0, 0)}
const FLAIL := {"lh": 0.0, "torso": Vector3(-0.35, 0.2, 0.0), "head": Vector3(-0.3, 0, 0), "arm_r": Vector3(-2.0, 0.0, -0.8), "elbow_r": Vector3(-0.4, 0, 0), "wrist_r": Vector3(0.6, 0, 0), "arm_l": Vector3(-1.6, 0.0, 1.0), "elbow_l": Vector3(-0.5, 0, 0),
	"leg_r": Vector3(-1.2, 0.0, -0.35), "knee_r": Vector3(0.9, 0, 0), "leg_l": Vector3(-0.8, 0.0, 0.40), "knee_l": Vector3(0.6, 0, 0)}
## 땅에서 팔을 짚고 윗몸만 일으킨다(더는 싸우지 못한다)
const PROPPED := {"lh": 0.0, "torso": Vector3(0.62, 0.35, 0.0), "head": Vector3(0.25, -0.2, 0), "arm_r": Vector3(0.75, 0.0, -0.45), "elbow_r": Vector3(-0.15, 0, 0), "wrist_r": Vector3(0.9, 0, 0), "arm_l": Vector3(-0.2, 0.3, 0.15), "elbow_l": Vector3(-1.3, 0, 0),
	"leg_r": Vector3(-0.55, 0.0, -0.22), "knee_r": Vector3(0.95, 0, 0), "leg_l": Vector3(-0.10, 0.0, 0.20), "knee_l": Vector3(0.20, 0, 0)}


func _fall_tick(delta: float) -> void:
	# 주인을 잃은 말은 달리던 쪽으로 가며 차츰 느려진다
	if not lost:
		_horse_v = move_toward(_horse_v, 7.5, 3.0 * delta)
		_horse_at += Vector2(sin(_horse_yaw), cos(_horse_yaw)) * _horse_v * delta
		ph = fposmod(ph + delta * maxf(_horse_v / STRIDE, 0.85), 1.0)
		_bank = lerpf(_bank, 0.0, 1.0 - exp(-4.0 * delta))
		_draw_horse(_frame(_horse_at, _horse_yaw), "run", ph)
	_fly.t = float(_fly.t) + delta
	var p: Vector3 = _fly.p
	var vel: Vector3 = _fly.v
	var floor_y: float = battle.ground_y(Vector2(p.x, p.z))
	var down := Basis(Vector3.UP, _fly.yaw) * Basis(Vector3.RIGHT, -PI * 0.5)          # 등을 대고 누운 몸
	if float(_fly.land) < 0.0:
		vel.y -= FALL_G * delta
		p += vel * delta
		var u := clampf(float(_fly.t) / 0.62, 0.0, 1.0)
		var b := Basis((_fly.from as Basis).get_rotation_quaternion().slerp(down.get_rotation_quaternion(), smoothstep(0.0, 1.0, u)))
		# 엉덩이를 축으로 돈다: 몸이 눕는 만큼 원점(발밑)이 뒤로 간다
		_fly.p = p
		var hip := Vector3(0, doll.hips_base * _s, 0)
		var pivot: Vector3 = p + (_fly.from as Basis) * hip
		_place(Transform3D(b, pivot - b * hip))
		doll.apply(FLAIL, 16.0, delta)
		if pivot.y < floor_y + 0.30 * _s and vel.y < 0.0:
			_fly.land = 0.0
			_fly.pivot = Vector3(pivot.x, 0.0, pivot.z)
			doll.vigor.bump(-3.0)
			Game.sfx("fall", 1.0, 0.8)
			Game.add_shake(0.5)
			battle.fx.dust(battle.gpos(Vector2(pivot.x, pivot.z), 0.1), 2.2, 16, 1.5)
	else:
		_fly.land = float(_fly.land) + delta
		var l: float = _fly.land
		# 미끄러지다 멈추고, 한참 뒤 팔을 짚고 윗몸을 일으킨다
		var slide := Vector3(vel.x, 0, vel.z) * exp(-5.0 * l)
		_fly.pivot = (_fly.pivot as Vector3) + slide * delta
		var up := smoothstep(1.15, 1.9, l)
		var b := Basis(down.get_rotation_quaternion())
		var piv: Vector3 = _fly.pivot
		var y: float = battle.ground_y(Vector2(piv.x, piv.z)) + (0.17 + 0.16 * exp(-9.0 * l) * absf(sin(l * 13.0))) * _s
		_place(Transform3D(b, Vector3(piv.x, y, piv.z) - b * Vector3(0, doll.hips_base * _s, 0)))
		var lay := Doll.mix_pose(SPRAWL, PROPPED, up)
		lay["lh"] = 0.0
		doll.apply(lay, 9.0, delta)
	_fly.v = vel
	doll.set_cape(0.4)


# ---------- 활 ----------
## 뿔을 덧댄 짧은 활(왼손). 손아귀가 원점, 화살은 손바닥 바깥(+X, 쉬는 자세에서 팔이 뻗은 쪽)으로 난다
func _make_bow() -> Node3D:
	var at_hand: Node3D = doll._pin("DEF-hand.L", Vector3(0.790, 1.419, -0.050))
	var o := {"v": [], "n": [], "c": [], "p": [], "b": [], "w": [], "i": []}
	var g := Garb.new(Mannequin.new(), o, {}, 2)
	var none := [["root", 1.0]]
	var k := Gear.new(g, Transform3D(), none)
	var horn := Color(0.115, 0.070, 0.045)
	for sy in [1.0, -1.0]:
		var pts := [[0.0, 0.0, 0.017, 0.013], [0.10, 0.020, 0.018, 0.011], [0.26, 0.010, 0.017, 0.010], [0.42, -0.075, 0.013, 0.008], [0.53, -0.130, 0.009, 0.007], [0.59, -0.110, 0.007, 0.006]]
		var rs := []
		for e in pts:
			rs.append([Vector3(e[1], sy * float(e[0]), 0.0), Vector3(0, 0, e[2]), Vector3(e[3], 0, 0), Vector3(-float(e[3]), 0, 0), 1.0])
		k.put(rs, 6, horn, Garb.P_WOOD, {"us": 0.06})
		# 시위: 활 끝에서 당긴 손까지
		var p0 := Vector3(-0.110, sy * 0.585, 0.0)
		var p1 := Vector3(-0.52, 0.0, 0.0)
		var u := (p1 - p0).normalized().cross(Vector3.BACK).normalized() * 0.004
		k.put([[p0, Vector3(0, 0, 0.004), u, -u, 1.0], [p1, Vector3(0, 0, 0.004), u, -u, 1.0]], 3, Color(0.72, 0.66, 0.54), Garb.P_BARE)
	var mi := MeshInstance3D.new()
	mi.mesh = Mannequin.solid(o)
	mi.material_override = doll.arms_mat
	mi.scale = Vector3.ONE * 1.12
	at_hand.add_child(mi)
	return at_hand
