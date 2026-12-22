extends Node3D
## 군중: 병사 수백 명을 노드 없이 배열로 다루고, 병종마다 MultiMesh 두 개(가까운·먼 모델)로 그린다.
## 분대(대열) 단위로 움직이고, 가까운 적과 싸우고, 사기가 무너지면 달아난다.
## 병사 모양과 동작은 mannequin.gd(사람 모델·동작 굽기)와 soldier.gdshader(셰이더에서 뼈대로 움직임)

const Mannequin = preload("res://src/render/mannequin.gd")
const Battlefield = preload("res://src/battle/battlefield.gd")
## 카메라에서 이 거리 안의 병사는 얼굴·손까지 보이는 모델로 그린다
const NEAR_DIST := 26.0

enum { S_IDLE, S_WALK, S_ATTACK, S_HIT, S_DEAD, S_ROUT, S_FLY }
enum { M_HOLD, M_ADVANCE, M_CHARGE, M_ROUT, M_FOLLOW }
const HAN := 0
const ZHAO := 1
const CELL := 2.5
const GW := 64
const GH := 56
const ORIGIN := Vector2(-80.0, -112.0)
const REACH := 1.75
const SEP := 0.8
const ATTACK_T := 0.85
const RIVER_Z := 22.0

signal soldier_killed(idx: int, team: int, by_hero: bool)
signal hero_struck(dmg: float, from: Vector2)
## 한군의 동료 장수가 맞음(k = 몇째 동료)
signal ally_struck(k: int, dmg: float)
## 동료 장수의 자리와, 싸울 수 있는가. 병사의 과녁 번호는 -2 한신 · -3 첫째 동료 · -4 둘째 …
var ally_pos := PackedVector2Array()
var ally_up := PackedByteArray()

var hero = null
var hero_pos := Vector2(1e6, 1e6)
var hero_alive := true
var han_bonus := 1.0
## 모두가 한곳을 돌아보며 멈추는 시간(붉은 깃발을 본 순간)
var freeze_t := 0.0
var freeze_pt := Vector2.ZERO
var time := 0.0
var count := 0

var pos := PackedVector2Array()
var face := PackedFloat32Array()
var team := PackedByteArray()
var kind := PackedByteArray()
## 극병 찌르기 준비처럼 전투 쪽이 자세를 정하는 동안(초). 0보다 크면 스스로 움직이지 않는다.
var lock_t := PackedFloat32Array()
var hp := PackedFloat32Array()
var state := PackedByteArray()
var st_t := PackedFloat32Array()
var cd := PackedFloat32Array()
var tgt := PackedInt32Array()
var squad := PackedInt32Array()
var slot := PackedVector2Array()
var phase := PackedFloat32Array()
var hgt := PackedFloat32Array()
var vy := PackedFloat32Array()
var kb := PackedVector2Array()
var flash := PackedFloat32Array()
var retarget := PackedFloat32Array()
var rnd := PackedFloat32Array()
var fly_t := PackedFloat32Array()

var sq_team := PackedByteArray()
var sq_anchor := PackedVector2Array()
var sq_goal := PackedVector2Array()
var sq_face := PackedFloat32Array()
var sq_mode := PackedByteArray()
var sq_morale := PackedFloat32Array()
var sq_floor := PackedFloat32Array()
var sq_alive := PackedInt32Array()
var sq_size := PackedInt32Array()
var sq_bearer := PackedInt32Array()
var sq_engaged := PackedInt32Array()
var sq_rout_dir := PackedVector2Array()
var sq_fallen := PackedVector3Array()

var cell_start := PackedInt32Array()
var cell_items := PackedInt32Array()
var cell_of := PackedInt32Array()

var kills := [0, 0]
var mm_nodes: Array = []      # 병종마다 [가까운 MultiMeshInstance3D, 먼 것]
var mm_bufs: Array = []       # 병종마다 쓰기용 배열(가까운 칸 다음에 먼 칸)
var mm_counts := PackedInt32Array()
var mm_caps := PackedInt32Array()
## 달리기 동작 한 바퀴에 나아가는 거리와 가장 느린 바퀴 빠르기(발이 덜 미끄러지게)
var run_stride := 5.5
var run_min_rate := 0.64
var kind_members: Array = []
var flag_cloth: MultiMeshInstance3D
## 적 깃발 색(지도에서 들어온 싸움은 그 세력 색)
var zhao_flag_col := Color("#F4F1E8")
## 무너진 조군이 달아나는 곳(공성: 성문). INF면 북서쪽 전장 밖으로.
var rout_goal := Vector2.INF
var flag_poles: MultiMeshInstance3D


# ---------- 만들기 ----------
func setup(max_per_kind: Array) -> void:
	var b := Mannequin.crowd_anim()
	run_stride = maxf(0.5, float(b["stride"]["Jog_Fwd"]))
	run_min_rate = Mannequin.crowd_cycle_rate(0.0)
	for k in max_per_kind.size():
		var cap := int(max_per_kind[k])
		var mat := Mannequin.crowd_material(k)
		mat.set_shader_parameter("han_col", Game.HAN)
		mat.set_shader_parameter("zhao_col", Game.ZHAO.darkened(0.06))
		var pair := []
		for far in [false, true]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = Mannequin.crowd_mesh(k, far)
			mm.instance_count = cap
			mm.visible_instance_count = 0
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = mat
			add_child(mi)
			pair.append(mi)
		mm_nodes.append(pair)
		var buf := PackedFloat32Array()
		buf.resize(cap * 32)
		mm_bufs.append(buf)
		mm_counts.append(0)
		mm_caps.append(cap)
		kind_members.append(PackedInt32Array())
	cell_start.resize(GW * GH + 1)


## 자리가 모자라면 -1
func add_squad(t: int, k: int, center: Vector2, facing: float, cols: int, rows: int, morale: float, hp_each: float) -> int:
	if mm_counts[k] + cols * rows > mm_caps[k]:
		return -1
	var s := sq_team.size()
	sq_team.append(t)
	sq_anchor.append(center)
	sq_goal.append(center)
	sq_face.append(facing)
	sq_mode.append(M_HOLD)
	sq_morale.append(morale)
	sq_floor.append(0.0)
	sq_alive.append(cols * rows)
	sq_size.append(cols * rows)
	sq_bearer.append(-1)
	sq_engaged.append(0)
	sq_rout_dir.append(Vector2.ZERO)
	sq_fallen.append(Vector3(0, 0, -1))
	for r in rows:
		for c in cols:
			var local := Vector2((c - (cols - 1) * 0.5) * 1.35, -r * 1.35)
			var i := _add_soldier(t, k, center + _rot(local, facing), facing, s, local, hp_each)
			if r == rows - 1 and c == cols / 2:
				sq_bearer[s] = i
	return s


func _add_soldier(t: int, k: int, p: Vector2, f: float, s: int, local: Vector2, h: float) -> int:
	var i := count
	count += 1
	pos.append(p)
	face.append(f)
	team.append(t)
	kind.append(k)
	lock_t.append(0.0)
	hp.append(h)
	state.append(S_IDLE)
	st_t.append(0.0)
	cd.append(randf_range(0.2, 1.4))
	tgt.append(-1)
	squad.append(s)
	slot.append(local)
	phase.append(randf())
	hgt.append(0.0)
	vy.append(0.0)
	kb.append(Vector2.ZERO)
	flash.append(0.0)
	retarget.append(randf() * 0.5)
	rnd.append(randf())
	fly_t.append(0.0)
	mm_counts[k] += 1
	var km: PackedInt32Array = kind_members[k]
	km.append(i)
	kind_members[k] = km
	cell_of.append(-1)
	cell_items.append(0)
	return i


func make_flags() -> void:
	var n := sq_team.size()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.035
	cm.bottom_radius = 0.045
	cm.height = 3.6
	cm.radial_segments = 5
	var poles := MultiMesh.new()
	poles.transform_format = MultiMesh.TRANSFORM_3D
	poles.mesh = cm
	poles.instance_count = n
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.3, 0.85)
	pm.subdivide_width = 8
	pm.orientation = PlaneMesh.FACE_Z
	pm.center_offset = Vector3(0.65, 0, 0)
	var cloth := MultiMesh.new()
	cloth.transform_format = MultiMesh.TRANSFORM_3D
	cloth.use_colors = true
	cloth.use_custom_data = true
	cloth.mesh = pm
	cloth.instance_count = n
	for s in n:
		cloth.set_instance_color(s, Game.HAN if sq_team[s] == HAN else zhao_flag_col)
		cloth.set_instance_custom_data(s, Color(randf(), randf_range(-0.3, 0.3), 0, 0))
	flag_poles = MultiMeshInstance3D.new()
	flag_poles.multimesh = poles
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color("#4a3a2a")
	wm.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	flag_poles.material_override = wm
	add_child(flag_poles)
	flag_cloth = MultiMeshInstance3D.new()
	flag_cloth.multimesh = cloth
	var fm := ShaderMaterial.new()
	fm.shader = load("res://src/render/flag.gdshader")
	flag_cloth.material_override = fm
	add_child(flag_cloth)


# ---------- 도우미 ----------
static func _rot(v: Vector2, yaw: float) -> Vector2:
	var c := cos(yaw)
	var s := sin(yaw)
	return Vector2(c * v.x + s * v.y, -s * v.x + c * v.y)


static func yaw_of(d: Vector2) -> float:
	return atan2(d.x, d.y)


func alive(i: int) -> bool:
	return state[i] != S_DEAD and state[i] != S_FLY


func _cell(p: Vector2) -> int:
	var cx := int((p.x - ORIGIN.x) / CELL)
	var cz := int((p.y - ORIGIN.y) / CELL)
	if cx < 0 or cz < 0 or cx >= GW or cz >= GH:
		return -1
	return cz * GW + cx


func _rebuild_hash() -> void:
	cell_start.fill(0)
	for i in count:
		var c := -1
		if alive(i):
			c = _cell(pos[i])
		cell_of[i] = c
		if c >= 0:
			cell_start[c + 1] += 1
	for c in GW * GH:
		cell_start[c + 1] += cell_start[c]
	var fill := cell_start.duplicate()
	for i in count:
		var c := cell_of[i]
		if c >= 0:
			cell_items[fill[c]] = i
			fill[c] += 1


## 반지름 r 안의 산 병사들(편 조건: -1 아무나)
func query(p: Vector2, r: float, want_team: int = -1) -> PackedInt32Array:
	var out := PackedInt32Array()
	var x0 := int((p.x - r - ORIGIN.x) / CELL)
	var x1 := int((p.x + r - ORIGIN.x) / CELL)
	var z0 := int((p.y - r - ORIGIN.y) / CELL)
	var z1 := int((p.y + r - ORIGIN.y) / CELL)
	x0 = clampi(x0, 0, GW - 1)
	x1 = clampi(x1, 0, GW - 1)
	z0 = clampi(z0, 0, GH - 1)
	z1 = clampi(z1, 0, GH - 1)
	var r2 := r * r
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			var c := cz * GW + cx
			for k in range(cell_start[c], cell_start[c + 1]):
				var j := cell_items[k]
				if want_team >= 0 and team[j] != want_team:
					continue
				if pos[j].distance_squared_to(p) <= r2:
					out.append(j)
	return out


func nearest_enemy(i: int, r: float) -> int:
	var p := pos[i]
	var enemy := 1 - team[i]
	var best := -1
	var bd := r * r
	var x0 := clampi(int((p.x - r - ORIGIN.x) / CELL), 0, GW - 1)
	var x1 := clampi(int((p.x + r - ORIGIN.x) / CELL), 0, GW - 1)
	var z0 := clampi(int((p.y - r - ORIGIN.y) / CELL), 0, GH - 1)
	var z1 := clampi(int((p.y + r - ORIGIN.y) / CELL), 0, GH - 1)
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			var c := cz * GW + cx
			for k in range(cell_start[c], cell_start[c + 1]):
				var j := cell_items[k]
				if team[j] != enemy or state[j] == S_ROUT:
					continue
				var d := pos[j].distance_squared_to(p)
				if d < bd:
					bd = d
					best = j
	return best


# ---------- 매 프레임 ----------
func tick(delta: float) -> void:
	time += delta
	freeze_t = maxf(0.0, freeze_t - delta)
	_rebuild_hash()
	_update_squads(delta)
	for i in count:
		_update_soldier(i, delta)
	_write_buffers()
	_update_flags()


func _update_squads(delta: float) -> void:
	for s in sq_team.size():
		sq_engaged[s] = 0
		sq_alive[s] = 0
	for i in count:
		if alive(i):
			var s := squad[i]
			sq_alive[s] += 1
			if state[i] == S_ATTACK or tgt[i] != -1:
				sq_engaged[s] += 1
	for s in sq_team.size():
		if sq_alive[s] == 0:
			continue
		if sq_morale[s] <= 0.0 and sq_mode[s] != M_ROUT:
			rout_squad(s)
		var mode := sq_mode[s]
		if mode == M_ROUT:
			continue
		var speed := 0.0
		if mode == M_ADVANCE:
			speed = 2.3
		elif mode == M_CHARGE:
			speed = 4.0
		elif mode == M_FOLLOW:
			speed = 4.6
			sq_goal[s] = hero_pos + _rot(Vector2(0, -4.0), sq_face[s])
		var eng := float(sq_engaged[s]) / float(maxi(1, sq_alive[s]))
		speed *= clampf(1.0 - eng * 1.6, 0.0, 1.0)
		var to := sq_goal[s] - sq_anchor[s]
		var d := to.length()
		if d > 0.3 and speed > 0.0:
			sq_anchor[s] += to / d * minf(d, speed * delta)
			if mode != M_FOLLOW:
				sq_face[s] = lerp_angle(sq_face[s], yaw_of(to), 1.0 - exp(-2.0 * delta))
		elif mode == M_ADVANCE or mode == M_CHARGE:
			pass
		sq_morale[s] = maxf(sq_morale[s], sq_floor[s])


func rout_squad(s: int) -> void:
	sq_mode[s] = M_ROUT
	# 조군은 진(북동)을 피해 북서쪽으로 달아난다
	var away := Vector2(-0.45, -1.0).normalized() if sq_team[s] == ZHAO else Vector2(0, 1)
	sq_rout_dir[s] = away
	for i in count:
		if squad[i] == s and alive(i):
			state[i] = S_ROUT
			st_t[i] = randf() * 0.4


func _update_soldier(i: int, delta: float) -> void:
	var stt := state[i]
	if stt == S_DEAD:
		st_t[i] = minf(1.0, st_t[i] + delta * 1.3)
		flash[i] = maxf(0.0, flash[i] - delta * 4.0)
		return
	flash[i] = maxf(0.0, flash[i] - delta * 4.0)
	st_t[i] += delta
	var p := pos[i]
	# 밀려남
	var k := kb[i]
	if k.length_squared() > 0.01:
		p += k * delta
		kb[i] = k * pow(0.02, delta)
	if stt == S_FLY:
		vy[i] -= 22.0 * delta
		hgt[i] += vy[i] * delta
		fly_t[i] += delta
		if hgt[i] <= 0.0 and vy[i] < 0.0:
			hgt[i] = 0.0
			state[i] = S_DEAD
			st_t[i] = 0.6
			Game.add_shake(0.6)
		pos[i] = _clamp_field(p, i)
		return
	if stt == S_HIT:
		if st_t[i] > 0.35:
			state[i] = S_IDLE
			st_t[i] = 0.0
		pos[i] = _clamp_field(p, i)
		return
	if lock_t[i] > 0.0:
		lock_t[i] -= delta
		pos[i] = _clamp_field(_separate(i, p, delta), i)
		return
	var s := squad[i]
	if freeze_t > 0.0 and stt != S_ROUT:
		face[i] = lerp_angle(face[i], yaw_of(freeze_pt - p), 1.0 - exp(-(3.0 + rnd[i] * 4.0) * delta))
		state[i] = S_IDLE
		st_t[i] = 0.0
		tgt[i] = -1
		pos[i] = _clamp_field(p, i)
		return
	if stt == S_ROUT:
		var away := sq_rout_dir[s]
		if team[i] == ZHAO and rout_goal != Vector2.INF:
			var tg := rout_goal - p
			if tg.length() < 5.5:
				# 성문 안으로 들어가면 사라진다(처치 수에 넣지 않음)
				state[i] = S_DEAD
				st_t[i] = 1.0
				hgt[i] = -100.0
				return
			away = tg.normalized()
		if hero_alive and hero_pos.distance_squared_to(p) < 64.0:
			away = (away + (p - hero_pos).normalized()).normalized()
		var v := away * (4.4 + rnd[i])
		p += v * delta
		face[i] = yaw_of(v)
		phase[i] = fmod(phase[i] + delta * maxf((4.4 + rnd[i]) / run_stride, run_min_rate), 1.0)
		p = _separate(i, p, delta)
		pos[i] = _clamp_field(p, i)
		# 전장 밖으로 달아난 병사는 사라진다(처치 수에 넣지 않음)
		if p.y < ORIGIN.y + 4.0 or p.x < ORIGIN.x + 4.0 or p.x > ORIGIN.x + GW * CELL - 4.0:
			state[i] = S_DEAD
			st_t[i] = 1.0
			hgt[i] = -100.0
		return
	cd[i] = maxf(0.0, cd[i] - delta)
	retarget[i] -= delta
	var mode := sq_mode[s]
	var engage_r := 2.6 if mode == M_HOLD else 7.0
	if retarget[i] <= 0.0:
		retarget[i] = 0.35 + rnd[i] * 0.3
		tgt[i] = nearest_enemy(i, engage_r)
		if team[i] == ZHAO and hero_alive:
			var dh := hero_pos.distance_to(p)
			if dh < engage_r and (tgt[i] < 0 or dh < pos[tgt[i]].distance_to(p) * 0.8 or rnd[i] < 0.45):
				tgt[i] = -2
		if team[i] == ZHAO and tgt[i] != -2:
			for q in ally_pos.size():
				if ally_up[q] == 0:
					continue
				var da := ally_pos[q].distance_to(p)
				if da < engage_r and (tgt[i] == -1 or (tgt[i] >= 0 and (da < pos[tgt[i]].distance_to(p) * 0.8 or rnd[i] > 0.72))):
					tgt[i] = -3 - q
					break
	var t := tgt[i]
	var tp := Vector2.ZERO
	var has_t := false
	if t == -2:
		if hero_alive:
			tp = hero_pos
			has_t = true
		else:
			tgt[i] = -1
	elif t <= -3:
		var ak := -3 - t
		if ak < ally_pos.size() and ally_up[ak] == 1:
			tp = ally_pos[ak]
			has_t = true
		else:
			tgt[i] = -1
	elif t >= 0:
		if alive(t) and state[t] != S_ROUT:
			tp = pos[t]
			has_t = true
		else:
			tgt[i] = -1
	if stt == S_ATTACK:
		var a := st_t[i] / ATTACK_T
		if a >= 0.62 and a - delta / ATTACK_T < 0.62:
			_resolve_attack(i, t, tp, has_t)
		if a >= 1.0:
			state[i] = S_IDLE
			st_t[i] = 0.0
			cd[i] = randf_range(0.7, 1.6)
		if has_t:
			face[i] = lerp_angle(face[i], yaw_of(tp - p), 1.0 - exp(-8.0 * delta))
		pos[i] = _clamp_field(_separate(i, p, delta), i)
		return
	var want := Vector2.ZERO
	var speed := 2.3
	if mode == M_CHARGE or mode == M_FOLLOW:
		speed = 4.2
	var reach := REACH + (0.5 if t <= -2 else 0.0)
	if has_t:
		var to := tp - p
		var d := to.length()
		face[i] = lerp_angle(face[i], yaw_of(to), 1.0 - exp(-8.0 * delta))
		if d <= reach:
			if cd[i] <= 0.0:
				state[i] = S_ATTACK
				st_t[i] = 0.0
				pos[i] = _clamp_field(_separate(i, p, delta), i)
				return
		else:
			want = to / d * speed
	else:
		var sp := sq_anchor[s] + _rot(slot[i], sq_face[s])
		var to2 := sp - p
		var d2 := to2.length()
		if d2 > 0.25:
			want = to2 / d2 * minf(speed, d2 * 2.5 + 0.5)
			face[i] = lerp_angle(face[i], yaw_of(to2) if d2 > 1.5 else sq_face[s], 1.0 - exp(-6.0 * delta))
		else:
			face[i] = lerp_angle(face[i], sq_face[s], 1.0 - exp(-4.0 * delta))
	if want.length_squared() > 0.01:
		p += want * delta
		state[i] = S_WALK
		phase[i] = fmod(phase[i] + delta * maxf(want.length() / run_stride, run_min_rate), 1.0)
	else:
		state[i] = S_IDLE
	p = _separate(i, p, delta)
	pos[i] = _clamp_field(p, i)


func _separate(i: int, p: Vector2, delta: float) -> Vector2:
	var push := Vector2.ZERO
	var c := cell_of[i]
	if c < 0:
		return p
	var cx := c % GW
	var cz := c / GW
	for dz in range(-1, 2):
		var zz := cz + dz
		if zz < 0 or zz >= GH:
			continue
		for dx in range(-1, 2):
			var xx := cx + dx
			if xx < 0 or xx >= GW:
				continue
			var cc := zz * GW + xx
			for k in range(cell_start[cc], cell_start[cc + 1]):
				var j := cell_items[k]
				if j == i:
					continue
				var d := p - pos[j]
				var l2 := d.length_squared()
				if l2 < SEP * SEP and l2 > 0.0001:
					var l := sqrt(l2)
					push += d / l * (SEP - l)
	if hero_alive:
		var dh := p - hero_pos
		var lh := dh.length()
		if lh < 1.1 and lh > 0.001:
			push += dh / lh * (1.1 - lh) * 2.0
	return p + push * minf(1.0, delta * 10.0)


func _clamp_field(p: Vector2, i: int) -> Vector2:
	p.x = clampf(p.x, ORIGIN.x + 2.0, ORIGIN.x + GW * CELL - 2.0)
	p.y = clampf(p.y, ORIGIN.y + 2.0, RIVER_Z - 6.2)
	return Battlefield.camp_wall(p, pos[i], 0.6)


func _resolve_attack(i: int, t: int, tp: Vector2, has_t: bool) -> void:
	if not has_t:
		return
	if pos[i].distance_to(tp) > REACH + 0.7:
		return
	if t == -2:
		hero_struck.emit(5.0 if kind[i] != 2 else 12.0, pos[i])
		return
	if t <= -3:
		ally_struck.emit(-3 - t, 5.0 if kind[i] != 2 else 12.0)
		return
	var chance := 0.4
	var dmg := 1.0
	if team[i] == HAN:
		dmg *= han_bonus
	if randf() < chance:
		damage(t, dmg, (tp - pos[i]).normalized(), 2.0, 0.0, false)


## 방패로 막음: 조금 밀리고 번쩍일 뿐 다치지 않는다
func block(j: int, dir: Vector2) -> void:
	kb[j] += dir * 1.4
	flash[j] = 0.45
	cd[j] = maxf(cd[j], 0.25)


## 극병 찌르기 준비 자세: 공격 동작의 앞부분(prog)에 멈춰 한 방향을 보고, blink면 번쩍인다
func hold_pose(i: int, dir: Vector2, prog: float, blink: bool) -> void:
	state[i] = S_ATTACK
	st_t[i] = prog * ATTACK_T
	face[i] = yaw_of(dir)
	flash[i] = 0.8 if blink else 0.0


## 얼어붙는다(계책): 하던 것을 멈추고 두리번거린다
func stun(i: int, sec: float) -> bool:
	if not alive(i) or state[i] == S_ROUT or state[i] == S_FLY:
		return false
	state[i] = S_IDLE
	st_t[i] = 0.0
	lock_t[i] = sec
	face[i] += randf_range(-1.6, 1.6)
	flash[i] = 0.8
	tgt[i] = -1
	return true


## 찌르기를 내지른다: 앞으로 뛰어들며 공격 동작의 뒷부분을 마저 한다(평소 공격 판정은 건너뜀)
func release_thrust(i: int, dir: Vector2) -> void:
	lock_t[i] = 0.0
	state[i] = S_ATTACK
	st_t[i] = 0.64 * ATTACK_T
	face[i] = yaw_of(dir)
	flash[i] = 0.0
	kb[i] += dir * 7.0
	tgt[i] = -1
	retarget[i] = 0.9


## 병사 하나에게 피해. lift > 0 이면 쓰러질 때 날아간다.
func damage(j: int, amount: float, dir: Vector2, knock: float, lift: float, by_hero: bool) -> bool:
	if not alive(j):
		return false
	hp[j] -= amount
	flash[j] = 0.9
	kb[j] += dir * knock
	if hp[j] <= 0.0:
		lock_t[j] = 0.0
		_kill(j, dir, lift, by_hero)
		return true
	# 찌르기를 준비하는 극병은 움찔하지 않는다(쓰러뜨려야 멈춘다)
	if state[j] != S_ROUT and lock_t[j] <= 0.0:
		state[j] = S_HIT
		st_t[j] = 0.0
	return false


func _kill(j: int, dir: Vector2, lift: float, by_hero: bool) -> void:
	var s := squad[j]
	if lift > 0.0:
		state[j] = S_FLY
		vy[j] = lift
		hgt[j] = 0.05
		fly_t[j] = 0.0
	else:
		state[j] = S_DEAD
		st_t[j] = 0.0
	face[j] = yaw_of(-dir) if dir.length_squared() > 0.001 else face[j]
	kills[1 - team[j]] += 1
	sq_morale[s] -= 2.2 if not by_hero else 3.0
	if sq_bearer[s] == j:
		sq_morale[s] -= 10.0
		sq_fallen[s] = Vector3(pos[j].x, pos[j].y, face[j])
		sq_bearer[s] = -2
	soldier_killed.emit(j, team[j], by_hero)


## 한 편의 옷·깃발 색을 바꾼다(가까운·먼 모델이 같은 재질을 쓴다)
func set_team_color(t: int, c: Color) -> void:
	for pair in mm_nodes:
		var mat: ShaderMaterial = pair[0].material_override
		mat.set_shader_parameter("han_col" if t == HAN else "zhao_col", c if t == HAN else c.darkened(0.06))
	if t == ZHAO:
		zhao_flag_col = c


## 편 전체 사기 바꾸기
func add_morale(t: int, amount: float) -> void:
	for s in sq_team.size():
		if sq_team[s] == t and sq_mode[s] != M_ROUT:
			sq_morale[s] += amount


func army_morale(t: int) -> float:
	var sum := 0.0
	var n := 0
	for s in sq_team.size():
		if sq_team[s] == t and sq_alive[s] > 0:
			var m := 0.0 if sq_mode[s] == M_ROUT else sq_morale[s]
			sum += clampf(m, 0.0, 100.0) * sq_alive[s]
			n += sq_alive[s]
	return sum / float(n) if n > 0 else 0.0


func alive_count(t: int) -> int:
	var n := 0
	for s in sq_team.size():
		if sq_team[s] == t:
			n += sq_alive[s]
	return n


func set_mode(t: int, mode: int, goal_offset: Vector2 = Vector2.ZERO) -> void:
	for s in sq_team.size():
		if sq_team[s] == t and sq_mode[s] != M_ROUT:
			sq_mode[s] = mode
			if mode == M_HOLD:
				sq_goal[s] = sq_anchor[s]
			elif goal_offset != Vector2.ZERO:
				sq_goal[s] = sq_anchor[s] + goal_offset


# ---------- 그리기 ----------
func _write_buffers() -> void:
	# 카메라 가까이는 자세한 모델, 멀리는 가벼운 모델. 카메라 한참 뒤와 전장 밖으로 사라진 병사는 그리지 않는다.
	var cam := get_viewport().get_camera_3d()
	var cp := Vector2(1e6, 1e6)
	var cf := Vector2.ZERO
	if cam != null:
		var g := cam.global_transform
		cp = Vector2(g.origin.x, g.origin.z)
		var f2 := Vector2(-g.basis.z.x, -g.basis.z.z)
		if f2.length_squared() > 0.0001:
			cf = f2.normalized()
	var near2 := NEAR_DIST * NEAR_DIST
	for k in mm_nodes.size():
		if mm_counts[k] == 0:
			continue
		# 배열이 하나만 참조되게 해서 쓰기마다 통째로 복사되지 않게 한다
		var buf: PackedFloat32Array = mm_bufs[k]
		mm_bufs[k] = PackedFloat32Array()
		var cap: int = mm_caps[k]
		var nn := 0
		var nf := 0
		var members: PackedInt32Array = kind_members[k]
		var sc := 1.12 if k == 2 else 1.0
		for i in members:
			if hgt[i] < -50.0:
				continue
			var p := pos[i]
			var rel := p - cp
			if rel.dot(cf) < -8.0:
				continue
			var o: int
			if rel.length_squared() < near2:
				o = nn * 16
				nn += 1
			else:
				o = (cap + nf) * 16
				nf += 1
			var yaw := face[i]
			var c := cos(yaw)
			var s := sin(yaw)
			buf[o] = c * sc
			buf[o + 1] = 0.0
			buf[o + 2] = s * sc
			buf[o + 3] = p.x
			buf[o + 4] = 0.0
			buf[o + 5] = sc
			buf[o + 6] = 0.0
			buf[o + 7] = hgt[i] + Battlefield.ground_at(p.x, p.y)
			buf[o + 8] = -s * sc
			buf[o + 9] = 0.0
			buf[o + 10] = c * sc
			buf[o + 11] = p.y
			# 동작 번호와 시간값(soldier.gdshader): 0 서기 · 1 걷기 · 2 공격 · 3 맞음 · 4 쓰러짐 · 5 달아남 · 6 날아감
			var anim := 0.0
			var at := 0.0
			match state[i]:
				S_WALK:
					anim = 1.0
					at = phase[i]
				S_ATTACK:
					anim = 2.0
					at = st_t[i] / ATTACK_T
				S_HIT:
					anim = 3.0
					at = st_t[i] / 0.35
				S_DEAD:
					if fly_t[i] > 0.0:
						# 날아갔다 떨어진 병사는 날아간 동작의 마지막(누운) 자세
						anim = 6.0
						at = 1.0
					else:
						anim = 4.0
						at = st_t[i]
				S_ROUT:
					anim = 5.0
					at = phase[i]
				S_FLY:
					anim = 6.0
					# 남은 체공 시간으로 0~1 진행도(땅에 닿을 때 한 바퀴가 끝남)
					var left := (vy[i] + sqrt(maxf(0.0, vy[i] * vy[i] + 44.0 * maxf(hgt[i], 0.0)))) / 22.0
					at = fly_t[i] / maxf(0.05, fly_t[i] + left)
			buf[o + 12] = anim
			buf[o + 13] = at
			buf[o + 14] = rnd[i]
			buf[o + 15] = float(team[i]) + minf(flash[i], 0.95)
		var near_mm: MultiMesh = mm_nodes[k][0].multimesh
		var far_mm: MultiMesh = mm_nodes[k][1].multimesh
		near_mm.buffer = buf.slice(0, cap * 16)
		near_mm.visible_instance_count = nn
		far_mm.buffer = buf.slice(cap * 16)
		far_mm.visible_instance_count = nf
		mm_bufs[k] = buf


func _update_flags() -> void:
	if flag_cloth == null:
		return
	var cloth := flag_cloth.multimesh
	var poles := flag_poles.multimesh
	for s in sq_team.size():
		var b := sq_bearer[s]
		var t: Transform3D
		var tp: Transform3D
		if b >= 0 and alive(b):
			var p := pos[b]
			var yaw := face[b] + PI * 0.5
			var gy := hgt[b] + Battlefield.ground_at(p.x, p.y)
			t = Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, gy + 3.2, p.y))
			tp = Transform3D(Basis(), Vector3(p.x - 0.05, gy + 1.8, p.y))
		elif b == -2:
			var f := sq_fallen[s]
			var lay := Basis(Vector3.UP, f.z) * Basis(Vector3.RIGHT, -1.35)
			var fy := Battlefield.ground_at(f.x, f.y)
			t = Transform3D(lay, Vector3(f.x, fy + 0.15, f.y) + lay * Vector3(0, 1.4, 0))
			tp = Transform3D(lay, Vector3(f.x, fy + 0.12, f.y) + lay * Vector3(0, 1.8, 0) * 0.5)
		else:
			t = Transform3D(Basis().scaled(Vector3(0.001, 0.001, 0.001)), Vector3(0, -50, 0))
			tp = t
		cloth.set_instance_transform(s, t)
		poles.set_instance_transform(s, tp)
