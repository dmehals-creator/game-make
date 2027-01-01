extends Node3D
## 말 탄 장수 하나(일기토 duel.gd가 둘을 부린다). 말은 기병의 메시에서 탄 사람을 뺀 것(mannequin.gd의 steed), 사람은 장수 인형 그대로.
## duel.gd가 「어디로 얼마나 빨리」와 「무슨 몸짓을 언제」를 정하면, 여기서 말을 몰고(ride) 걸음 · 기울기 · 안장 위의 자세를 맞춘다(tick).
## 윗몸은 늘 상대 쪽으로 튼다: 몸짓은 무기마다의 표(mounted.gd)에서 오고, 여기서는 다리로 말을 조이고 허리만 돌린다.

const Doll = preload("res://src/hero/doll.gd")
const Mannequin = preload("res://src/render/mannequin.gd")
const Gear = preload("res://src/render/gear.gd")
const Garb = preload("res://src/render/garb.gd")
const Arms = preload("res://src/render/arms.gd")
const Mounted = preload("res://src/battle/mounted.gd")
const Crowd = preload("res://src/battle/crowd.gd")

const SIZE := 1.08                     # 말의 크기
const TOP := 13.0                      # 가장 빠른 걸음(m/s)
const STRIDE := 7.2                    # 달릴 때 한 바퀴에 나아가는 거리(crowd.gd의 기병과 같다)
const PACE := 1.9                      # 걸을 때
const FALL_G := 13.0
const REAR := 1.2                      # 앞발을 들었다 내리는 시간
const SILK := {"col": Color(0.88, 0.86, 0.80), "line": Color(0.66, 0.62, 0.52), "lining": Color(0.50, 0.47, 0.41)}          # 직실의 흰 비단(cape.gdshader의 색)
## 말을 조인 다리
const LEGS := {"leg_r": Vector3(-1.12, 0.0, -0.50), "knee_r": Vector3(1.18, 0, 0), "leg_l": Vector3(-1.12, 0.0, 0.50), "knee_l": Vector3(1.18, 0, 0)}
## 고삐를 쥔 왼손
const REIN := {"arm_l": Mounted.REIN_L, "elbow_l": Mounted.REIN_E}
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
var arm := {}                          # 쥔 무기 {kind, art, name, hanja}(arms.gd)
var style := {}                        # 그 무기의 몸짓 묶음(mounted.gd)
var press := 0.0                       # 무기를 맞댄 채 밀고 밀리는 만큼(−1 … +1)
var bare := false                      # 무기를 놓치고 허리의 검을 뽑았다
var _own := []                         # 싸움터에서 쥐던 것(끝나면 되돌린다)
var _acts := {}
var _block_i := 0                      # 막는 자세 가운데 지금 것
var _jolt := 0.0                       # 날이 부딪친 울림(남은 초)
var _lock := false                     # 무기를 맞대고 있다
var _rise := 0.0                       # 등자를 딛고 일어선 높이
var _flung := []                       # 손에서 튕겨 날아간 것들 {n, v, w, down}
var _spot: MeshInstance3D              # 말의 접지 그늘
var _pelt: MeshInstance3D = null       # 안장에 깐 호랑이 가죽(보물 tiger_skin)
var _silk := {}                        # 흰 비단을 두르기 앞의 제 망토 색(보물 white_silk)
var _t := 0.0
var _s := 1.0                          # 인형의 크기
var _fly := {}                         # 떨어지는 중
var _dust := 0.0
# 살아 있는 몸(M4-12): 말이 서고 달리고 도는 힘에 윗몸이 늦게 따라가며 흔들린다(x 앞뒤 · y 비틀림 · z 옆)
var _sway := Vector3.ZERO
var _sway_v := Vector3.ZERO
var _was_v := 0.0
var _heave := 0.0                      # 안장이 오르내리는 빠르기
var _was_y := NAN
var _soft := 0.0                       # 몸짓이 끝난 뒤 천천히 제자세로 돌아가는 동안(남은 초)
var _vary := Vector3.ZERO              # 이번 몸짓만의 버릇: 허리 · 숙임 · 팔의 크기(같은 칼이 두 번 똑같지 않게)
var _horse_at := Vector2.ZERO          # 주인을 잃은 말
var _horse_yaw := 0.0
var _horse_v := 0.0


## a = 이 겨루기에서 쥘 무기(arms.gd의 held). 비면 쥐던 것 · relics = 지닌 보물(말 · 활 · 안장에 쓰인다)
func setup(b, w, side: int, hide: float, a := {}, relics: Array = []) -> void:
	battle = b
	who = w
	doll = w.doll
	team = side
	coat = hide
	_s = doll.scale.y
	_own = [doll.arm_kind, doll.arm_art.duplicate()]
	arm = a if not a.is_empty() else {"kind": doll.arm_kind, "art": doll.arm_art, "name": "", "hanja": ""}
	if arm.kind != doll.arm_kind or arm.art != doll.arm_art:
		doll.rearm(arm.kind, arm.art)
	_take(arm.kind)
	if "black_horse" in relics:
		coat = 0.58                    # 먹빛 말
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
	_spot = MeshInstance3D.new()
	_spot.mesh = Crowd.contact_mesh(Vector2(1.3, 3.0))
	_spot.material_override = Crowd.contact_mat(0.0)
	_spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_spot)
	_ground(true)
	bow = _make_bow("horn_bow" in relics)
	bow.visible = false
	if "white_silk" in relics and doll.cape is Doll.Cape:
		_silk = {}                     # 직실의 흰 비단을 두르고 나선다(끝나면 제 망토로)
		for k in SILK:
			_silk[k] = doll.cape.mat.get_shader_parameter(k)
			doll.cape.mat.set_shader_parameter(k, SILK[k])
	if "tiger_skin" in relics:
		_pelt = _make_pelt()
		add_child(_pelt)


func _take(kind: String) -> void:
	style = Mounted.of(kind)
	_acts = style.acts
	_act = {}


## 발밑의 접지 그늘: 말을 타면 사람의 것은 감추고 말의 것만(사람을 따라 공중에 뜨지 않게)
func _ground(on: bool) -> void:
	if doll.spot != null:
		doll.spot.visible = not on


## 끝났다: 인형을 다시 땅에 세운다
func free_rider() -> void:
	if doll != null and is_instance_valid(doll):
		_ground(false)
		_arm(false)
		doll.transform = Transform3D(Basis().scaled(Vector3.ONE * _s), Vector3.ZERO)
		if doll.arm_kind != _own[0] or doll.arm_art != _own[1]:
			doll.rearm(_own[0], _own[1])
		if doll.cape is Doll.Cape:
			for k in _silk:
				doll.cape.mat.set_shader_parameter(k, _silk[k])
	for f in _flung:
		if is_instance_valid(f.n):
			f.n.queue_free()
	_flung = []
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


## 말을 세워 상대 곁에 붙인다(힘겨루기): 게걸음으로 다가서며 face 쪽으로 머리를 돌린다
func brace(goal: Vector2, face: float, delta: float) -> void:
	if not mounted:
		return
	v = move_toward(v, 0.0, 16.0 * delta)
	at += dir() * v * delta
	at = at.lerp(goal, 1.0 - exp(-6.0 * delta))
	_w = lerpf(_w, clampf(angle_difference(yaw, face) * 6.0, -3.4, 3.4), 1.0 - exp(-10.0 * delta))
	yaw = wrapf(yaw + _w * delta, -PI, PI)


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
	var a: Dictionary = _acts.get(name, _acts[style.light[0]])
	if (a.get("hits", []) as Array).is_empty():
		a = _acts[style.light[0]]
	_act = {"name": name, "a": a, "p": float(a["hits"][0][0]), "left": left, "len": float(a["dur"]) / rate * randf_range(0.94, 1.10)}
	_vary = Vector3(randf_range(-0.10, 0.10), randf_range(-0.06, 0.08), randf_range(-0.09, 0.09))
	_guard = 0.0
	quiet = 0.0


func block(sec: float) -> void:
	if not _act.is_empty() and float(_act.left) < -0.06:
		_act = {}                      # 이미 휘두른 칼은 거두고 막는다
		doll.unwind()
	if _guard <= 0.0:
		_block_i = randi() % (style.blocks as Array).size()
	_guard = maxf(_guard, sec)


## 가벼운 칼 · 무거운 칼 하나의 이름
func pick(heavy: bool) -> String:
	var all: Array = style.heavy if heavy else style.light
	return all[randi() % all.size()]


## 날이 부딪친 울림: 팔과 윗몸이 한 번 튕긴다
func jolt(k := 1.0) -> void:
	_jolt = maxf(_jolt, 0.16 * k)
	push(Vector3(-2.6, randf_range(1.2, 2.4) * (1.0 if randf() < 0.5 else -1.0), randf_range(-1.1, 1.1)) * k)


## 몸을 떠민다(흔들림의 빠르기를 더한다)
func push(k: Vector3) -> void:
	_sway_v += k


## 흔들림 한 장: 말이 갑자기 서면 앞으로 쏠리고, 튀어 나가면 젖혀지고, 돌면 바깥으로 기운다
func _sway_tick(delta: float, seat: Transform3D) -> void:
	if delta <= 0.0:
		return
	var y := seat.origin.y
	var rise := clampf((y - _was_y) / delta, -3.0, 3.0) if not is_nan(_was_y) else 0.0
	_was_y = y
	var bump := clampf(rise - _heave, -1.2, 1.2)
	_heave = lerpf(_heave, rise, 1.0 - exp(-16.0 * delta))
	var acc := clampf((v - _was_v) / delta, -16.0, 16.0)
	_was_v = v
	var pull := Vector3(-acc * 0.55 + bump * 5.0, -_w * 1.6, _w * v * 0.34)
	# 작은 걸음으로 나누어 푼다(장이 늦어도 튀지 않게)
	var n := ceili(delta / 0.009)
	var h := delta / n
	for i in n:
		_sway_v += (pull - _sway * 92.0 - _sway_v * 11.5) * h
		_sway += _sway_v * h
	_sway = _sway.clamp(Vector3(-0.34, -0.30, -0.26), Vector3(0.34, 0.30, 0.26))


## 무기를 맞대고 민다(힘겨루기)
func lock(on: bool) -> void:
	_lock = on
	press = 0.0
	if on:
		_act = {}
		_guard = 0.0


## 무기를 놓친다: 쥐던 것(방패를 든 이는 방패)이 돌며 날아가 땅에 꽂히고, 허리의 검을 뽑는다. 보물은 놓치지 않는다
func disarm(to: Vector2) -> bool:
	if bare or not (arm.art as Array).is_empty() or not (Arms.long(arm.kind) or arm.kind == "shield"):
		return false
	bare = true
	var part: MeshInstance3D = null
	if arm.kind == "shield":
		part = doll.buckler
	else:
		for c in doll.sword_base.get_children():
			if c is MeshInstance3D:
				part = c
	var was := part.global_transform
	part.get_parent().remove_child(part)
	battle.add_child(part)
	part.global_transform = was
	if arm.kind == "shield":
		doll.buckler = null
	_flung.append({"n": part, "v": Vector3(to.x * 5.6, 7.6, to.y * 5.6), "w": Vector3(randf_range(-2.0, 2.0), 0.0, randf_range(9.0, 13.0)), "down": false, "flat": arm.kind == "shield"})
	doll.rearm("sword")
	arm = {"kind": "sword", "art": [], "name": "허리의 검", "hanja": "劍"}
	_take("sword")
	return true


func _flung_tick(delta: float) -> void:
	for f in _flung:
		if f.down or not is_instance_valid(f.n):
			continue
		var n: MeshInstance3D = f.n
		f.v = (f.v as Vector3) + Vector3(0, -15.0 * delta, 0)
		var mid := n.global_transform * n.get_aabb().get_center()
		var turn := Basis(Vector3.UP.cross(Vector3((f.v as Vector3).x, 0, (f.v as Vector3).z)).normalized(), float((f.w as Vector3).z) * delta)
		n.global_transform = Transform3D(turn, mid - turn * mid) * n.global_transform
		n.global_position += (f.v as Vector3) * delta
		mid += (f.v as Vector3) * delta
		var y: float = battle.ground_y(Vector2(mid.x, mid.z))
		if mid.y < y + (0.08 if f.flat else 0.75) and (f.v as Vector3).y < 0.0:
			# 긴 무기는 땅에 비스듬히 꽂히고, 방패는 바닥에 눕는다(가장 얇은 쪽이 위로)
			f.down = true
			var z := n.global_basis.z.normalized()
			var want := Vector3((f.v as Vector3).x * 0.08, -1.0, (f.v as Vector3).z * 0.08).normalized()
			if f.flat:
				var box := n.get_aabb().size
				z = n.global_basis[box.min_axis_index()].normalized()
				want = Vector3(0.06, 1.0 if z.y >= 0.0 else -1.0, 0.04).normalized()
			var q := Basis(Quaternion(z, want))
			n.global_transform = Transform3D(q, mid - q * mid) * n.global_transform
			battle.fx.dust(battle.gpos(Vector2(mid.x, mid.z), 0.0), 0.9, 6, 0.8)
			Game.sfx("fall", -8.0, 1.5)


## 맞았다: 몸이 젖혀진다. k = 세기
func flinch(sec: float, k := 1.0) -> void:
	_hit = maxf(_hit, sec)
	_hit_dir = 1.0 if randf() < 0.5 else -1.0
	_act = {}
	_guard = 0.0
	doll.vigor.bump(-1.6 * k)
	push(Vector3(-3.4, 2.2 * _hit_dir, 2.0 * _hit_dir) * k)
	_soft = 0.5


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
	_t += delta
	_dip = maxf(0.0, _dip - delta)
	_jolt = maxf(0.0, _jolt - delta)
	if not _flung.is_empty():
		_flung_tick(delta)
	if _rear >= 0.0:
		_rear += delta
		if _rear > REAR:
			_rear = -1.0
	if not mounted:
		_fall_tick(delta)
		return
	_pose(delta, _step(delta))


## 말을 한 장 움직여 그린다. 돌려줌: 안장의 자리
func _step(delta: float) -> Transform3D:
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
	var seat := frame * Mannequin.seat("idle" if gait == "idle" else gait, ph)
	if _pelt != null:
		_pelt.transform = seat
	_dust -= delta
	if gait == "run" and _dust <= 0.0 and battle.fx != null and not battle.crowd.quick:
		_dust = 0.16
		battle.fx.dust(battle.gpos(at - dir() * 0.9, 0.05), 0.75 + v * 0.05, 3, 0.9)
	return seat


## 말이 선 자리의 틀: 땅의 기울기와 도는 쪽으로 눕고, 휘청이면 앞이 꺼진다
func _frame(p: Vector2, face: float) -> Transform3D:
	var f := Vector2(sin(face), cos(face))
	var y: float = battle.ground_y(p)
	var up: float = battle.ground_y(p + f * 1.1) - battle.ground_y(p - f * 1.1)
	var dip := sin(clampf(_dip / 0.55, 0.0, 1.0) * PI) * 0.24
	var b := Basis(Vector3.UP, face) * Basis(Vector3.RIGHT, -atan2(up, 2.2) + dip) * Basis(Vector3.BACK, -_bank)
	return Transform3D(b.scaled(Vector3.ONE * SIZE), Vector3(p.x, y - dip * 0.35, p.y))


## 이 노드가 놓인 높이(들판의 말은 탄 사람의 자식이라 그만큼 뺀다 — mount.gd)
func _base() -> Vector3:
	return Vector3.ZERO


func _draw_horse(frame: Transform3D, g: String, u: float) -> void:
	_mi.multimesh.set_instance_transform(0, frame)
	var under := frame.basis.orthonormalized()
	under = Basis(Vector3.UP, atan2(under.z.x, under.z.z))
	var on := frame.origin + _base()
	_spot.transform = Transform3D(under, Vector3(on.x, battle.ground_y(Vector2(on.x, on.z)), on.z) - _base())
	_mi.multimesh.set_instance_custom_data(0, Color({"idle": 0.0, "run": 1.0, "rear": 2.0, "walk": 7.0}[g], u, coat, float(team)))


## 활을 들면 무기는 거둔다
func _arm(shoot: bool) -> void:
	bow.visible = shoot
	for w in [doll.sword_base, doll.left_base, doll.buckler]:
		if w != null:
			w.visible = not shoot


## 안장 위의 자세
func _pose(delta: float, seat: Transform3D) -> void:
	var to := foe - at
	var rel := angle_difference(yaw, atan2(to.x, to.y)) if to.length() > 0.2 else 0.0
	rel = clampf(rel, -2.5, 2.5)
	var ready: Dictionary = style.guard
	var up := 0.0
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
			doll.unwind()          # 머리 위로 돌린 무기가 거꾸로 풀리지 않게
			pose = ready.duplicate()
			_soft = 0.45
		else:
			pose = Doll.act_pose(a, clampf(k, 0.0, 1.0), ready)
			up = _rise_of(a, clampf(k, 0.0, 1.0))
			rate = 40.0
			# 힘은 허리에서 나와 팔로 간다: 윗몸이 팔보다 조금 먼저 돌고, 닿은 뒤에는 조금 더 따라 나간다
			var ahead := Doll.act_pose(a, clampf(k + 0.055 * smoothstep(0.0, 0.2, k), 0.0, 1.0), ready)
			var reach := sin(clampf(k, 0.0, 1.0) * PI)
			pose["torso"] = (ahead.get("torso", Vector3.ZERO) as Vector3) + Vector3(_vary.y, _vary.x, _vary.z * 0.5) * reach
			if pose.has("grip"):
				pose["grip"] = (pose["grip"] as Vector3) + Vector3(_vary.x * 0.25, _vary.z * 0.5, _vary.y * 0.3) * reach
			elif pose.has("arm_r"):
				pose["arm_r"] = (pose["arm_r"] as Vector3) + Vector3(_vary.z, _vary.x, 0.0) * reach
	elif _lock:
		# 맞댄 무기가 부르르 떤다. 밀리는 쪽은 젖혀지고 미는 쪽은 덮는다
		pose = (style.lock as Dictionary).duplicate()
		var shake := 0.016 * sin(_t * 47.0) + 0.012 * sin(_t * 31.0 + 1.3)
		pose["torso"] = (pose["torso"] as Vector3) + Vector3(0.24 * press + shake, shake * 0.6, 0)
		if pose.has("grip"):
			pose["grip"] = (pose["grip"] as Vector3) + Vector3(shake * 0.5, 0.05 * press + shake * 0.6, 0.07 * press)
		else:
			pose["elbow_r"] = (pose["elbow_r"] as Vector3) + Vector3(0.30 * press + shake * 2.0, 0, 0)
		up = 0.05 + 0.07 * maxf(0.0, press)
		rate = 24.0
	elif _guard > 0.0:
		_guard -= delta
		pose = (style.blocks[_block_i] as Dictionary).duplicate()
		rate = 26.0
	elif _cheer:
		pose = _acts["order"]["keys"][1][1].duplicate() if _acts.has("order") and not style.guard.has("aim") else ready.duplicate()
		if style.guard.has("aim"):
			pose["grip"] = Vector3(-0.22, 0.16, 0.10)
			pose["aim"] = Vector3(1.35, 0.1, 0.0)
			pose["torso"] = Vector3(-0.08, 0.0, 0)
		pose.merge(REIN, true)
		pose["lh"] = 0.0
		rate = 10.0
	else:
		pose = ready.duplicate()
		# 몸짓 뒤에는 무기의 무게를 거두며 천천히 겨눔으로
		if _soft > 0.0:
			_soft -= delta
			rate = lerpf(20.0, 7.5, clampf(_soft / 0.4, 0.0, 1.0))
		# 가만히 겨눌 때도 숨을 쉬고 날끝이 상대를 따라 논다
		var calm := sin(_t * 2.1 + coat * 9.0)
		var idle := sin(_t * 1.3 + coat * 21.0)
		pose["torso"] = (pose.get("torso", Vector3.ZERO) as Vector3) + Vector3(0.022 * calm, 0.05 * idle, 0.0)
		if pose.has("aim"):
			pose["aim"] = (pose["aim"] as Vector3) + Vector3(0.05 * calm, 0.07 * idle, 0.0)
		elif pose.has("elbow_r"):
			pose["elbow_r"] = (pose["elbow_r"] as Vector3) + Vector3(0.06 * calm, 0.0, 0.0)
		if quiet > 0.0:
			quiet -= delta
			twist *= 0.45
	if _jolt > 0.0:
		var j := _jolt / 0.16
		pose["torso"] = (pose.get("torso", Vector3.ZERO) as Vector3) + Vector3(-0.14, 0.05, 0.05) * j
		if pose.has("aim"):
			pose["aim"] = (pose["aim"] as Vector3) + Vector3(0.20, 0.06, 0.0) * j
		else:
			pose["arm_r"] = (pose.get("arm_r", Vector3.ZERO) as Vector3) + Vector3(-0.22, 0.0, -0.10) * j
	_wear(pose, rate, twist, clampf(rel * eye, -2.5, 2.5) if _shot < 0.0 else twist, up, seat, delta)


## 윗몸의 자세를 안장 위의 몸에 입힌다: 다리는 말을 조이고, 허리는 twist만큼 튼다(어깨가 모자란 만큼은 고개가 look까지 마저 돈다). up = 등자를 딛고 일어선 높이
func _wear(pose: Dictionary, rate: float, twist: float, look: float, up: float, seat: Transform3D, delta: float) -> void:
	_sway_tick(delta, seat)
	_rise = lerpf(_rise, up, 1.0 - exp(-20.0 * delta))
	var out := pose.duplicate()
	out.merge(LEGS, true)
	out["hips"] = Vector3.ZERO
	out["hips_y"] = 0.0
	if _rise > 0.004:
		# 등자를 딛고 일어선 만큼 무릎이 펴진다
		for s in ["r", "l"]:
			out["leg_" + s] = (LEGS["leg_" + s] as Vector3) + Vector3(_rise * 1.9, 0, 0)
			out["knee_" + s] = (LEGS["knee_" + s] as Vector3) - Vector3(_rise * 3.0, 0, 0)
	var tw := clampf(twist, -1.95, 1.95)
	var t: Vector3 = pose.get("torso", Vector3.ZERO)
	# 빨리 달릴수록 숙이고, 말이 앞발을 들면 그만큼 목 쪽으로 붙는다. 몸을 튼 채여도 숙임은 말의 앞쪽으로
	var tip := asin(clampf(-(seat.basis.orthonormalized().y).dot(Vector3(dir().x, 0.0, dir().y)), -1.0, 1.0))
	var lean := 0.10 + 0.13 * clampf(v / 11.0, 0.0, 1.0) + maxf(0.0, tip) * 1.12
	out["torso"] = (Basis(Vector3.RIGHT, lean) * Basis.from_euler(Vector3(t.x, t.y + tw + _sway.y, t.z))).get_euler()
	out["torso"] = (Basis.from_euler(Vector3(_sway.x, 0.0, _sway.z)) * Basis.from_euler(out["torso"])).get_euler()
	out["head"] = (pose.get("head", Vector3.ZERO) as Vector3) + Vector3(-lean * 0.5 - _sway.x * 0.7, clampf(look - tw - _sway.y, -0.9, 0.9), -_sway.z * 0.6)
	_sit(seat)
	doll.vigor.at_ease = false
	doll.apply(out, rate, delta)
	doll.set_cape(clampf(v / 8.0, 0.0, 1.5))


## 인형의 엉덩이를 안장에 얹는다
func _sit(seat: Transform3D) -> void:
	var b := seat.basis.orthonormalized()
	var o := seat.origin - b * Vector3(0, doll.hips_base * _s - 0.02 - _rise, 0)
	_place(Transform3D(b, o))


func _place(t: Transform3D) -> void:
	who.position = t.origin
	who.yaw = yaw
	doll.transform = Transform3D(t.basis.scaled(Vector3.ONE * _s), Vector3.ZERO)


# ---------- 떨어지기 ----------
## 몸짓 a의 진행 k에서 안장에서 일어선 높이
static func _rise_of(a: Dictionary, k: float) -> float:
	var keys: Array = a["keys"]
	k = Doll.Vigor.warp(k, a["hits"], a.get("heavy", false))
	for i in range(1, keys.size()):
		if k <= float(keys[i][0]):
			var u := inverse_lerp(float(keys[i - 1][0]), float(keys[i][0]), k)
			return lerpf(float(keys[i - 1][1].get("rise", 0.0)), float(keys[i][1].get("rise", 0.0)), smoothstep(0.0, 1.0, u))
	return 0.0


## 말에서 떨어진다. way = 맞은 쪽(땅의 방향). 말은 주인 없이 달아난다. far · high = 날아가는 빠르기(무기마다 다르다: duel.gd의 FELL)
func unseat(way: Vector2, far := 1.9, high := 1.9) -> void:
	if not mounted:
		return
	mounted = false
	_ground(false)
	_act = {}
	_shot = -1.0
	_arm(false)
	_horse_at = at
	_horse_yaw = yaw
	_horse_v = maxf(v, 6.0)
	var go := way.normalized() * far + dir() * v * 0.30
	_lock = false
	_fly = {"t": 0.0, "p": who.position, "v": Vector3(go.x, high, go.y), "yaw": atan2(way.x, way.y) + PI, "from": doll.transform.basis.orthonormalized(), "land": -1.0}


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
		var f := _frame(_horse_at, _horse_yaw)
		_draw_horse(f, "run", ph)
		if _pelt != null:
			_pelt.transform = f * Mannequin.seat("run", ph)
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
## 뿔을 덧댄 짧은 활(왼손). 손아귀가 원점, 화살은 손바닥 바깥(+X, 쉬는 자세에서 팔이 뻗은 쪽)으로 난다. grand = 보물(누번의 뿔활): 더 크고 붉은 비단을 감았다
func _make_bow(grand := false) -> Node3D:
	var at_hand: Node3D = doll._pin("DEF-hand.L", Vector3(0.790, 1.419, -0.050))
	var o := {"v": [], "n": [], "c": [], "p": [], "b": [], "w": [], "i": []}
	var g := Garb.new(Mannequin.new(), o, {}, 2)
	var none := [["root", 1.0]]
	var k := Gear.new(g, Transform3D(), none)
	var horn := Color(0.115, 0.070, 0.045) if not grand else Color(0.30, 0.165, 0.075)
	if grand:
		for z in [-0.42, -0.26, 0.26, 0.42]:
			var x: float = {0.26: 0.010, 0.42: -0.075}[absf(z)]
			k.bar(Vector3(x, z, 0.0), Vector3(0.030, 0.034, 0.040), Color(0.66, 0.10, 0.08), Garb.P_WRAPS)
		for z in [-0.575, 0.575]:
			k.bar(Vector3(-0.118, z, 0.0), Vector3(0.018, 0.060, 0.020), Color(0.86, 0.80, 0.66))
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
	mi.scale = Vector3.ONE * (1.12 if not grand else 1.34)
	at_hand.add_child(mi)
	return at_hand


## 안장 밑에 깐 흰 호랑이 가죽: 말의 등을 덮고 양옆으로 늘어진다(원점 = 안장 위)
func _make_pelt() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 28
	var nv := 26
	var gold := Color(0.70, 0.68, 0.62)              # 흰 호랑이: 뼛빛 바탕에 먹 줄무늬
	var pale := Color(0.78, 0.76, 0.71)
	for j in nv + 1:
		for i in nu + 1:
			var u := (float(i) / nu - 0.5) * 2.0          # 옆(-1 … 1)
			var v := float(j) / nv                        # 뒤 0 … 앞 1
			var ragged := 1.0 + 0.10 * sin(v * 19.0) + 0.05 * sin(v * 43.0 + 1.0)
			var a := u * 1.52 * ragged
			var drop := maxf(0.0, absf(a) - 0.95)
			var p := Vector3(sin(clampf(a, -1.35, 1.35)) * 0.335 + signf(a) * drop * 0.05, cos(clampf(a, -1.35, 1.35)) * 0.300 - 0.335 - drop * 0.42, lerpf(-0.44, 0.40, v))
			var n := Vector3(sin(a), maxf(0.12, cos(a)), 0.0).normalized()
			# 등줄기에서 갈라져 내려오는 검은 줄무늬
			var s := sin(v * 34.0 + absf(u) * 3.2 + 0.8 * sin(absf(u) * 7.0 + v * 9.0))
			var c := gold.lerp(pale, smoothstep(0.55, 1.0, absf(u)))
			c = c.lerp(Color(0.07, 0.05, 0.045), smoothstep(0.28, 0.62, s) * smoothstep(1.02, 0.80, absf(u)))
			if absf(u) < 0.045:
				c = Color(0.09, 0.06, 0.05)
			st.set_color(c)
			st.set_normal(n)
			st.add_vertex(p)
	for j in nv:
		for i in nu:
			var a := j * (nu + 1) + i
			for t in [a, a + 1, a + nu + 1, a + 1, a + nu + 2, a + nu + 1]:
				st.add_index(t)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.80
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	return mi
