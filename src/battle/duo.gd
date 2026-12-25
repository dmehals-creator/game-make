extends Node3D
## 협공: 동료의 필살기와 영웅의 대기술이 이어질 때(battle.gd의 _duo) 함께 터지는 것.
## 영웅의 칼이 내려앉는 순간에 맞춰 둘레가 날아가고, 그 뒤는 동료가 무엇을 잘하느냐에 따라 모습과 하는 일이 다르다
## (data/skills.json의 type. 풀이 글은 같은 파일의 _종류 · duo):
##   break 땅 가르기 · charge 말 떼 · arrow 세 겹 화살 · plan 꾀의 끈 · rally 세 번 북 · decoy 등 돌리기

const Crowd = preload("res://src/battle/crowd.gd")
const Companion = preload("res://src/battle/companion.gd")
const Mannequin = preload("res://src/render/mannequin.gd")

const R := 12.0                 # 둘레가 함께 날아가는 거리(대기술의 10m보다 조금 넓게). 부대는 여기서 7m 더까지 흔들린다
# 땅 가르기
const SPLIT_N := 12
const SPLIT_GAP := 2.5
const SPLIT_SEC := 0.05
const ROCKS := 5                # 한 걸음마다 솟는 바위
const ROCK_SEC := 2.4
# 말 떼
const RIDERS := 18
const RIDE_V := 19.0
const RIDE_FAR := 44.0
# 세 겹 화살
const RAIN_GAP := 0.3
const RAIN_FLY := 0.62
const RAIN_R := 6.4
# 꾀의 끈: 먹줄이 닿기까지
const TUG_SEC := 0.42

var battle = null
var crowd = null
var seen := {}                  # 종류 → 몇 번(시험용)
var felled := 0                 # 협공으로 쓰러뜨린 수(시험용)
var log: Array = []             # 언제 누구와 [{t, who, kind}] — 시험과 사진이 본다
var _acts: Array = []
var _rocks: Array = []          # 솟은 바위들 [{mm, mi, at: [Transform3D], born: PackedFloat32Array, t}]
var _tugs: Array = []           # 뻗는 먹줄 [{u, morale, t}]
var _rider_mat: ShaderMaterial
var _rock_mesh: ArrayMesh
var _rock_mat: StandardMaterial3D


func setup(b) -> void:
	battle = b
	crowd = b.crowd


## 첫 협공에서 말 떼의 그림을 옮겨 적느라 멈칫하지 않게, 싸움을 시작할 때 먼 곳에 한 번 그려 둔다
func warm() -> void:
	for a in battle.allies:
		if String(Companion.info(a.cid).get("type", "")) == "charge":
			var e := {"at": Vector2(0, 900), "f": Vector2(0, -1)}
			_muster(e)
			e.mm.set_instance_transform(0, Transform3D(Basis(), Vector3(0, 0, 900)))
			e.mm.set_instance_custom_data(0, Color(1.0, 0.0, 0.5, 0.0))
			var mi: Node = e.mi
			get_tree().create_timer(0.6).timeout.connect(mi.queue_free)
			return


## who와 함께 친다: 영웅이 대기술의 칼을 내리는 때에 맞춰 터진다
func go(who: String) -> void:
	var hero = battle.hero
	var wait := 0.34
	if String(hero.act.get("name", "")) == "ult" and hero.state == "action" and not (0 in hero.act.get("done", [])):
		wait = clampf((float(hero.act["hits"][0][0]) * float(hero.act["dur"]) - hero.act_t) / maxf(hero.tempo, 0.1), 0.1, 1.0)
	var mate = null
	for a in battle.allies:
		if a.cid == who:
			mate = a
	var kind := String(Companion.info(who).get("type", "break"))
	var e := {"kind": kind, "who": who, "a": mate, "t": -wait, "n": 0, "m": 0, "hit": false, "at": hero.pos2(), "f": _aim(), "kills": 0, "told": false}
	if kind == "charge":
		_muster(e)
		Game.sfx("gallop", 1.0, 1.05)
		Game.sfx("roar", -2.0, 1.1)
	_acts.append(e)
	log.append({"t": battle.time, "who": who, "kind": kind})
	seen[kind] = int(seen.get(kind, 0)) + 1


func busy() -> bool:
	return not _acts.is_empty()


## 카메라가 보는 쪽에서 좌우 55도 안, 적이 가장 길게 늘어선 쪽
func _aim() -> Vector2:
	var f := Vector2(-sin(battle.cam_yaw), -cos(battle.cam_yaw))
	var at: Vector2 = battle.hero.pos2()
	var best := f
	var bn := -99.0
	for k in [0.0, 0.3, -0.3, 0.6, -0.6, 0.95, -0.95]:
		var d := f.rotated(k)
		var n := -absf(k) * 8.0
		for q in [5.0, 10.0, 15.0, 20.0, 25.0]:
			n += crowd.query(at + d * q, 3.6, Crowd.ZHAO).size()
		if n > bn:
			bn = n
			best = d
	return best


func tick(delta: float) -> void:
	for e in _acts.duplicate():
		e.t += delta
		if not e.hit and e.t >= 0.0:
			e.hit = true
			_land(e)
		var over := true
		match e.kind:
			"break":
				over = _split(e)
			"charge":
				over = _ride(e, delta)
			"arrow":
				over = _rain(e)
			"rally":
				over = _drums(e)
			"decoy":
				over = _turn(e)
		if e.hit and not e.told and e.t > 1.5:
			e.told = true
			_tell(e)
		if over and e.told:
			_acts.erase(e)
	for r in _rocks.duplicate():
		_rock_tick(r, delta)
	for g in _tugs.duplicate():
		g.t += delta
		if g.t >= TUG_SEC:
			_tugs.erase(g)
			_tug_land(g)


# ---------- 함께 내려앉는 순간(누구와 치든 같다) ----------
func _land(e: Dictionary) -> void:
	var at: Vector2 = battle.hero.pos2()
	e.at = at
	Game.add_shake(1.8)
	battle.cam_hit(e.f, 34.0, 7.0)
	battle.flash_post(0.34)
	battle.fx.ring(battle.gpos(at, 0.0), 14.0, true, 0.9)
	battle.fx.ring(battle.gpos(at, 0.0), 10.5, false, 0.7)
	for j in crowd.query(at, R, Crowd.ZHAO):
		var d: Vector2 = (crowd.pos[j] - at).normalized()
		_strike(e, j, randf_range(5.0, 11.0), d, 11.0, randf_range(3.0, 7.0), 0.5)
	var of = battle.officer
	if of != null and not of.dead and of.pos2().distance_to(at) < R:
		of.hurt(minf(90.0, maxf(0.0, of.hp - 1.0)), true)
	if battle.war != null:
		battle.war.duo(at, R + 2.0)
	else:
		for s in crowd.sq_team.size():
			if crowd.sq_team[s] == Crowd.ZHAO and crowd.sq_anchor[s].distance_to(at) < R + 4.0:
				crowd.lower(s, 25.0, "협공")
	if e.kind == "plan":
		_pull(e)


func _strike(e: Dictionary, j: int, dmg: float, dir: Vector2, knock: float, lift: float, odds: float) -> void:
	if crowd.blast(j, dmg, -dir, dir, knock, lift, true, odds):
		battle.duo_kill()
		e.kills += 1
		felled += 1


## 다 끝나면 몇을 쓰러뜨렸는지 한 줄
func _tell(e: Dictionary) -> void:
	if int(e.kills) < 5:
		return
	var nm := String(Companion.info(e.who).get("duo", {}).get("name", ""))
	battle.hud.note("협공%s — %d명을 쓰러뜨렸다" % [" 「%s」" % nm if nm != "" else "", int(e.kills)], true)


# ---------- 땅 가르기: 둘이 함께 내리찍은 힘이 앞으로 달린다 ----------
func _split(e: Dictionary) -> bool:
	if e.t < 0.0:
		return false
	var f: Vector2 = e.f
	var side := Vector2(-f.y, f.x)
	while e.n < SPLIT_N and e.t >= e.n * SPLIT_SEC:
		var p: Vector2 = e.at + f * (3.0 + e.n * SPLIT_GAP)
		if battle.clamp_hero(p, p).distance_to(p) > 0.5:
			e.n = SPLIT_N                # 성벽 · 강 · 벼랑에 닿으면 거기서 멈춘다
			break
		if e.n == 0:
			_rocks.append(_slabs())
			e["rock"] = _rocks[-1]
		_raise(e.rock, e.n, p, side)
		battle.fx.dust(battle.gpos(p, 0.0), 1.1, 9, 1.2)
		if e.n % 2 == 0:
			battle.fx.crack(battle.gpos(p, 0.0), 3.0)
		if e.n % 3 == 0:
			Game.sfx("quake", -3.0, 0.92 + 0.03 * e.n)
			Game.add_shake(0.7)
		for j in crowd.query(p, 3.2, Crowd.ZHAO):
			if crowd.state[j] == Crowd.S_FLY:
				continue
			var s := signf((crowd.pos[j] - p).dot(side))
			var dir := (side * (s if s != 0.0 else 1.0) + f * 0.4).normalized()
			_strike(e, j, randf_range(6.0, 12.0), dir, 7.5, randf_range(4.5, 8.0), 0.62)
		e.n += 1
	return e.n >= SPLIT_N


## 솟아오른 바위: 한 걸음에 다섯, 가운데가 높고 바깥으로 기운다
func _slabs() -> Dictionary:
	if _rock_mesh == null:
		_rock_mesh = _slab_mesh()
		_rock_mat = StandardMaterial3D.new()
		_rock_mat.albedo_color = Color(0.62, 0.63, 0.67) if battle.sky_name() == "snow" else Color(0.40, 0.33, 0.25)
		_rock_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		_rock_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_rock_mat.roughness = 0.9
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _rock_mesh
	mm.instance_count = SPLIT_N * ROCKS
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _rock_mat
	add_child(mi)
	return {"mm": mm, "mi": mi, "at": [], "born": PackedFloat32Array(), "t": 0.0}


func _raise(r: Dictionary, n: int, p: Vector2, side: Vector2) -> void:
	for k in ROCKS:
		var x := (k - (ROCKS - 1) * 0.5) * 0.62 + randf_range(-0.18, 0.18)
		var q := p + side * x + Vector2(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5))
		var tall := lerpf(1.9, 0.8, clampf(absf(x) / 1.5, 0.0, 1.0)) * randf_range(0.75, 1.25) * (1.0 + 0.03 * n)
		var lean := Basis(Vector3(side.x, 0, side.y).cross(Vector3.UP).normalized(), -x * 0.32 + randf_range(-0.12, 0.12))
		var b := lean * Basis(Vector3.UP, randf() * TAU) * Basis().scaled(Vector3(randf_range(0.7, 1.15), tall, randf_range(0.7, 1.1)))
		r.at.append(Transform3D(b, battle.gpos(q, -0.12)))
		r.born.append(r.t)


func _rock_tick(r: Dictionary, delta: float) -> void:
	r.t += delta
	var mm: MultiMesh = r.mm
	mm.visible_instance_count = r.at.size()
	var last := 0.0
	for i in r.at.size():
		var age: float = r.t - r.born[i]
		last = age
		# 확 솟았다가(조금 넘쳤다 가라앉음) 한참 뒤 땅속으로
		var h := minf(age / 0.07, 1.0) * (1.0 + 0.22 * exp(-age * 12.0)) if age < ROCK_SEC - 0.6 else clampf((ROCK_SEC - age) / 0.6, 0.001, 1.0)
		var t: Transform3D = r.at[i]
		var up := t.basis.y
		mm.set_instance_transform(i, Transform3D(t.basis, t.origin - up * (1.0 - clampf(h, 0.0, 1.3)) * 1.02))
	if r.at.is_empty() and r.t > 1.0 or last > ROCK_SEC:
		r.mi.queue_free()
		_rocks.erase(r)


static func _slab_mesh() -> ArrayMesh:
	var lo := [Vector3(-0.42, 0, -0.27), Vector3(0.4, 0, -0.3), Vector3(0.46, 0, 0.24), Vector3(-0.36, 0, 0.3)]
	var hi := [Vector3(-0.17, 0.92, -0.08), Vector3(0.12, 1.0, -0.12), Vector3(0.2, 0.74, 0.08), Vector3(-0.1, 0.83, 0.11)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		var n := (c - a).cross(b - a).normalized()
		for v in [a, b, c]:
			st.set_normal(n)
			st.add_vertex(v)
	for k in 4:
		var q := (k + 1) % 4
		tri.call(lo[k], hi[k], hi[q])
		tri.call(lo[k], hi[q], lo[q])
	tri.call(hi[0], hi[3], hi[2])
	tri.call(hi[0], hi[2], hi[1])
	return st.commit()


# ---------- 말 떼: 영웅의 양옆을 스쳐 적진을 꿰뚫는다 ----------
func _muster(e: Dictionary) -> void:
	if _rider_mat == null:
		_rider_mat = _melting()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = Mannequin.crowd_mesh(Mannequin.K_CAV, false)
	mm.instance_count = RIDERS
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _rider_mat
	mi.extra_cull_margin = 80.0
	add_child(mi)
	e["mm"] = mm
	e["mi"] = mi
	e["x"] = PackedFloat32Array()
	e["z"] = PackedFloat32Array()
	e["ph"] = PackedFloat32Array()
	e["rnd"] = PackedFloat32Array()
	e["melt"] = PackedFloat32Array()
	for i in RIDERS:
		# 왼쪽·오른쪽 번갈아, 안쪽 줄이 앞선 쐐기 꼴. 내리치는 순간에 앞머리가 영웅의 곁을 지난다
		var side := -1.0 if i % 2 == 0 else 1.0
		var col := (i / 2) % 3
		var row := i / 6
		e.x.append(side * (2.3 + col * 1.9 + randf_range(-0.25, 0.25)))
		e.z.append(1.5 - row * 4.4 - col * 1.7 - randf() * 1.1)
		e.ph.append(randf())
		e.rnd.append(randf())
		e.melt.append(0.0)
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -50, 0)))


func _ride(e: Dictionary, delta: float) -> bool:
	var f: Vector2 = e.f
	var side := Vector2(-f.y, f.x)
	var mm: MultiMesh = e.mm
	var turn := Basis(Vector3.UP, crowd.yaw_of(f))
	var live := 0
	for i in RIDERS:
		var z: float = e.z[i] + RIDE_V * e.t
		var p: Vector2 = e.at + side * e.x[i] + f * z
		var melt: float = e.melt[i]
		if melt <= 0.0 and z > 2.0 and (z > RIDE_FAR + e.rnd[i] * 5.0 or battle.clamp_hero(p, p).distance_to(p) > 0.9):
			melt = 0.01
			battle.fx.dust(battle.gpos(p, 0.4), 0.9, 7, 1.2)
		if melt > 0.0:
			melt += delta * 2.2
			e.melt[i] = melt
		if melt >= 1.0:
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
			continue
		live += 1
		e.ph[i] = fmod(e.ph[i] + delta * RIDE_V / 7.2, 1.0)
		mm.set_instance_transform(i, Transform3D(turn, battle.gpos(p, 0.0)))
		mm.set_instance_custom_data(i, Color(1.0, e.ph[i], e.rnd[i], clampf(melt, 0.0, 0.98)))
		if melt > 0.0 or z < -1.5:
			continue
		for j in crowd.query(p + f * 0.8, 1.35, Crowd.ZHAO):
			if crowd.state[j] == Crowd.S_FLY:
				continue
			var s := signf((crowd.pos[j] - p).dot(side))
			var dir := (side * (s if s != 0.0 else 1.0) * 0.8 + f).normalized()
			_strike(e, j, randf_range(5.0, 10.0), dir, 8.0, randf_range(3.5, 6.5), 0.36)
	# 흙먼지는 몇 마리 뒤에만
	e.n += 1
	if e.n % 5 == 0 and live > 0:
		var i2 := randi() % RIDERS
		if e.melt[i2] <= 0.0:
			battle.fx.dust(battle.gpos(e.at + side * e.x[i2] + f * (e.z[i2] + RIDE_V * e.t - 1.5), 0.0), 0.8, 6, 1.1)
		Game.add_shake(0.12)
	if live == 0:
		e.mi.queue_free()
		return true
	return false


## 말 탄 병사의 옷을 그대로 쓰되, 다 달리고 나면 먹이 번지듯 흩어진다(칸 하나 = 번쩍임 자리를 흩어진 만큼으로 씀)
func _melting() -> ShaderMaterial:
	var m := Mannequin.crowd_material(Mannequin.K_CAV)
	var sh := Shader.new()
	sh.code = m.shader.code.replace("void fragment() {", """
float mh(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float mn(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(mh(i), mh(i + vec3(1, 0, 0)), f.x), mix(mh(i + vec3(0, 1, 0)), mh(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(mh(i + vec3(0, 0, 1)), mh(i + vec3(1, 0, 1)), f.x), mix(mh(i + vec3(0, 1, 1)), mh(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void fragment() {
	if (v_flash > 0.0 && mn(v_rest * 7.0) * 0.7 + mn(v_rest * 23.0) * 0.3 < v_flash * 1.1) { discard; }
""").replace("v_flash * v_flash * 0.85)", "0.0) * (1.0 - smoothstep(0.0, 0.3, v_flash))")
	m.shader = sh
	m.set_shader_parameter("han_col", Game.ours)
	m.set_shader_parameter("zhao_col", Game.ZHAO)
	return m


# ---------- 세 겹 화살: 머리 위로 넘어가 갈수록 멀리 ----------
func _rain(e: Dictionary) -> bool:
	var f: Vector2 = e.f
	var side := Vector2(-f.y, f.x)
	while e.n < 3 and e.t >= e.n * RAIN_GAP + 0.1 - RAIN_FLY:
		var from := PackedVector2Array()
		for k in 60:
			from.append(e.at - f * randf_range(7.0, 13.0) + side * randf_range(-9.0, 9.0))
		battle.fx.volley(from, _rain_at(e, e.n), RAIN_R, RAIN_FLY, battle.ground_y, false, 5.5, 0.62)
		Game.sfx("bow", 0.0, 0.8 + 0.08 * e.n)
		e.n += 1
	while e.m < 3 and e.t >= e.m * RAIN_GAP + 0.1:
		var at := _rain_at(e, e.m)
		e.m += 1
		Game.sfx("arrows", 0.0, 0.9 + 0.05 * e.m)
		Game.add_shake(0.5)
		battle.fx.dust(battle.gpos(at, 0.0), 3.6, 14, 1.2)
		crowd.killer = "동료"
		for j in crowd.query(at, RAIN_R, Crowd.ZHAO):
			if randf() > 0.72:
				continue
			var s: int = crowd.squad[j]
			var away: Vector2 = (crowd.pos[j] - at).normalized()
			if crowd.smite(j, randf_range(5.0, 9.0) * (e.a.power if e.a != null else 0.8), -f, away, 2.0, 0.0, false, 0.45):
				e.kills += 1
				felled += 1
				if e.a != null:
					battle.ally_kill(e.a)
			crowd.lower(s, 0.6, "협공")
	return e.m >= 3


func _rain_at(e: Dictionary, k: int) -> Vector2:
	return battle.clamp_hero(e.at + e.f * (8.0 + 7.0 * k), e.at)


# ---------- 꾀의 끈: 꾀에 걸린 부대에게 먹줄이 뻗어 통째로 휘청이게 한다 ----------
func _pull(e: Dictionary) -> void:
	var war = battle.war
	if war != null and e.a != null and war.wits.on(e.a):
		war.wits.press(e.who)
		return
	# 꾀의 책이 없는 말솜씨(약법삼장 · 감언이설)나 정형: 가까운 적 둘
	if war != null:
		for u in near_foes(2):
			tug(u, 14.0)
		return
	var near := []
	for s in crowd.sq_team.size():
		if crowd.sq_team[s] == Crowd.ZHAO and crowd.sq_mode[s] != Crowd.M_ROUT and crowd.sq_alive[s] > 0 and crowd.sq_anchor[s].distance_to(e.at) < 30.0:
			near.append(s)
	near.sort_custom(func(a, b): return crowd.sq_anchor[a].distance_squared_to(e.at) < crowd.sq_anchor[b].distance_squared_to(e.at))
	for s in near.slice(0, 4):
		battle.fx.ring(battle.gpos(crowd.sq_anchor[s], 0.0), 5.0, true, 0.9)
		crowd.lower(s, 14.0, "협공")
		_stagger(s, 1.6)


## 영웅에게서 가까운 적 부대 n개
func near_foes(n: int, far: float = 34.0) -> Array:
	var at: Vector2 = battle.hero.pos2()
	var us: Array = battle.war.army.alive_units(1).filter(func(u): return u.pos.distance_to(at) < far)
	us.sort_custom(func(a, b): return a.pos.distance_squared_to(at) < b.pos.distance_squared_to(at))
	return us.slice(0, n)


## 영웅의 발밑에서 부대까지 먹줄이 달린다. 닿으면 그 부대가 통째로 휘청인다
func tug(u, morale: float) -> void:
	var at: Vector2 = battle.hero.pos2()
	var way: Vector2 = u.pos - at
	if way.length() > 5.0:
		var bow := Vector2(-way.y, way.x).normalized() * way.length() * 0.12 * (1.0 if _tugs.size() % 2 == 0 else -1.0)
		battle.fx.path_arrow([at + way.normalized() * 2.0, at + way * 0.5 + bow, u.pos], Color(Game.HAN, 1.0), 2.6, battle.ground_y, 1.7)
	_tugs.append({"u": u, "morale": morale, "t": 0.0})


func _tug_land(g: Dictionary) -> void:
	var u = g.u
	if u.gone or u.broken:
		return
	battle.war.army.shock(u, g.morale, 130.0, "협공")
	battle.fx.ring(battle.gpos(u.pos, 0.0), 11.0, true, 1.0)
	battle.fx.ring(battle.gpos(u.pos, 0.0), 7.0, false, 0.8)
	battle.fx.stain(battle.gpos(u.pos, 0.0), 4.5, true)
	for s in u.squads:
		_stagger(s, 1.7)
	Game.sfx("gong", -6.0, 0.9)
	Game.add_shake(0.5)


## 이 분대가 창끝을 떨구고 비틀거린다
func _stagger(s: int, sec: float) -> void:
	if crowd.sq_mode[s] == Crowd.M_ROUT:
		return
	for i in crowd.count:
		if crowd.squad[i] == s and randf() < 0.85:
			crowd.stun(i, sec * randf_range(0.75, 1.25))


# ---------- 세 번 북: 온 부대가 힘을 내어 민다 ----------
func _drums(e: Dictionary) -> bool:
	while e.n < 3 and e.t >= e.n * 0.34:
		Game.sfx("drum", 1.0, [0.8, 0.88, 1.0][e.n])
		Game.add_shake(0.5)
		battle.fx.ring(battle.gpos(e.at, 0.0), [12.0, 19.0, 27.0][e.n], true, 0.9)
		if battle.war != null:
			for u in battle.war.army.alive_units(0):
				battle.war.army.cheer(u, 6.0)
				battle.fx.ring(battle.gpos(u.pos, 0.0), 3.5 + 1.6 * e.n, true, 0.8)
				if e.n == 2:
					u.pow = maxf(1.35, u.pow if u.pow_t > 0.0 else 0.0)
					u.pow_t = maxf(8.0, u.pow_t)
		else:
			crowd.add_morale(Crowd.HAN, 8.0)
		if e.n == 2:
			Game.sfx("roar", 0.0, 1.0)
			battle.hud.pop("북소리에 온 부대가 힘을 내어 민다", true)
		e.n += 1
	return e.n >= 3


# ---------- 등 돌리기: 둘레의 적이 모두 동료를 돌아본다 ----------
func _turn(e: Dictionary) -> bool:
	if not e.hit:
		return false
	if e.n == 0:
		e.n = 1
		var p: Vector2 = e.a.pos2() if e.a != null else e.at
		var hit := {}
		for j in crowd.query(p, 19.0, Crowd.ZHAO):
			if crowd.stun(j, randf_range(2.2, 3.2)):
				crowd.face[j] = crowd.yaw_of(p - crowd.pos[j])
				hit[crowd.squad[j]] = true
		for s in hit:
			crowd.shake_ranks(s, 200.0)
			crowd.lower(s, 8.0, "협공")
		battle.fx.ring(battle.gpos(p, 0.0), 19.0, true, 0.9)
		Game.sfx("officer_shout", 0.0, 0.95)
		if e.a != null:
			battle.hud.pop("적이 모두 %s 돌아본다 — 등이 비었다" % World.eul(e.a.title), true)
	return true
