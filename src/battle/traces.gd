extends Node3D
## 싸움이 남긴 흔적 — 짓밟힌 땅과 번진 먹, 땅에 꽂힌 화살, 주인 잃은 창과 방패, 달리는 말의 흙먼지.
## 눈에 보이는 것뿐이고 싸움의 셈에는 아무 영향이 없다. 땅의 자국은 그림 한 장(scar)에 적고 땅과 풀의 셰이더가 읽는다.

const Battlefield = preload("res://src/battle/battlefield.gd")
const Crowd = preload("res://src/battle/crowd.gd")
const Army = preload("res://src/battle/army.gd")
const Fallen = preload("res://src/render/fallen.gdshader")
const Gear = preload("res://src/render/gear.gd")

const RECT := Rect2(-64.0, -112.0, 128.0, 128.0)       # 자국을 적는 땅(x, z)
const N := 256                                          # 그림 한 변의 점 수(한 점 = 0.5m)
const TREAD := 0                                        # 붉은 채널 밟힘 · 초록 번진 먹 · 파랑 그을음 · 투명도 젖음
const BLOT := 1
const BURN := 2
const WET := 3
const ARROWS := 300
const ARMS := 150
const PART := 6                                         # 병사를 여섯 무리로 나눠 한 번에 한 무리씩 발자국을 적는다

var battle = null
var data := PackedByteArray()
var tex: ImageTexture
var _dirty := true
var _turn := 0
var _t := 0.0
var _up := 0.0
var _arrow_mm: MultiMesh
var _arrow_n := 0
var _spear_mm: MultiMesh
var _spear_n := 0
var _shield_mm: MultiMesh
var _shield_n := 0
var _puffs := {}                                        # 부대 → [먼지, 지난 자리, 빠르기]
var _soft: GradientTexture2D


func setup(b) -> void:
	battle = b
	data.resize(N * N * 4)
	data.fill(0)
	tex = ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, data))
	var rect := Vector4(RECT.position.x, RECT.position.y, RECT.size.x, RECT.size.y)
	var ink := Vector3(0.155, 0.034, 0.024) if Game.settings.blood else Vector3(0.075, 0.068, 0.062)
	for m in [b.field.ground_material(), b.field.grass_material()] + b.field._bed_mats:
		if m == null:
			continue
		m.set_shader_parameter("scar", tex)
		m.set_shader_parameter("scar_rect", rect)
		m.set_shader_parameter("blot_col", ink)
	shade_reeds()
	_arrow_mm = _pool(_arrow_mesh(), ARROWS, false)
	_spear_mm = _pool(_spear_mesh(), ARMS, true)
	_shield_mm = _pool(_shield_mesh(), ARMS, true, 1.0)
	b.crowd.fallen = PackedFloat32Array()
	b.crowd.log_fallen = true
	b.fx.traces = self


## 갈대밭에 눈 · 젖음 · 밟힌 자국을 알린다. 갈대밭은 이 흔적보다 늦게 지어지므로(war.grand.build) battle.gd가 그 뒤에 한 번 더 부른다
func shade_reeds() -> void:
	if battle.war != null and battle.war.grand.blaze != null:
		battle.war.grand.blaze.shade(1.0 if battle.weather.id == "snow" else 0.0, 1.0 if battle.weather.id in ["rain", "mist"] else 0.0, tex)


# ---------- 땅의 자국 ----------
func _process(delta: float) -> void:
	if battle == null:
		return
	_t -= delta
	_up -= delta
	if _t <= 0.0:
		_t = 0.09
		_tread()
	_mourn()
	_ride_dust(delta)
	if _dirty and _up <= 0.0:
		_up = 0.34
		_dirty = false
		tex.update(Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, data))


## 걷고 뛰고 싸우는 발밑이 조금씩 파인다
func _tread() -> void:
	var c = battle.crowd
	_turn = (_turn + 1) % PART
	for i in range(_turn, c.count, PART):
		var st: int = c.state[i]
		if st == Crowd.S_IDLE or st == Crowd.S_DEAD or st >= Crowd.S_FLY:
			continue
		var p: Vector2 = c.pos[i]
		var x := int((p.x - RECT.position.x) * 2.0)
		var y := int((p.y - RECT.position.y) * 2.0)
		if x < 1 or y < 1 or x >= N - 1 or y >= N - 1:
			continue
		var add := 11
		if c.kind[i] == 4:
			add = 30
		elif st == Crowd.S_ATTACK or st == Crowd.S_HIT:
			add = 9
		var o := (y * N + x) * 4
		data[o] = mini(255, data[o] + add)
		# 옆 점에도 조금
		var q := o + (4 if (i & 1) == 0 else N * 4)
		data[q] = mini(255, data[q] + add / 2)
		_dirty = true


## 둥근 자국 하나. ch 채널, r 반지름(m), v 세기(0~1)
func stamp(ch: int, p: Vector2, r: float, v: float) -> void:
	var cx := (p.x - RECT.position.x) * 2.0
	var cy := (p.y - RECT.position.y) * 2.0
	var rp := r * 2.0
	var x0 := maxi(0, int(cx - rp))
	var x1 := mini(N - 1, int(cx + rp) + 1)
	var y0 := maxi(0, int(cy - rp))
	var y1 := mini(N - 1, int(cy + rp) + 1)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length() / maxf(rp, 0.5)
			if d >= 1.0:
				continue
			var o := (y * N + x) * 4 + ch
			data[o] = mini(255, data[o] + int(255.0 * v * (1.0 - d * d)))
	_dirty = true


## 불이 붙었던 자리: 그을음이 남는다
func burn(at: Vector3, r: float) -> void:
	stamp(BURN, Vector2(at.x, at.z), r, 0.85)


# ---------- 쓰러진 병사가 남긴 것 ----------
func _mourn() -> void:
	var f: PackedFloat32Array = battle.crowd.fallen
	if f.is_empty():
		return
	for k in range(0, f.size(), 5):
		var p := Vector2(f[k], f[k + 1])
		var d := Vector2(f[k + 2], f[k + 3])
		var kd := int(f[k + 4]) % 10
		var us := int(f[k + 4]) < 10
		stamp(BLOT, p + d * randf_range(0.2, 0.8), randf_range(0.7, 1.25), randf_range(0.55, 0.95))
		if randf() < 0.5:
			stamp(BLOT, p + d * randf_range(1.2, 2.1), randf_range(0.4, 0.7), randf_range(0.45, 0.8))
		var u := randf()
		var q := p + Vector2(randf_range(-0.9, 0.9), randf_range(-0.9, 0.9)) + d * 0.6
		if kd in [0, 4] and u < 0.30:
			_drop_spear(q, d, u < 0.17, us)
		elif kd in [1, 2] and u < 0.34:
			_drop_shield(q, d, us)
	battle.crowd.fallen = PackedFloat32Array()


func _tint(us: bool) -> Color:
	return (Game.ours if us else battle.enemy_color()).darkened(0.12)


func _drop_spear(p: Vector2, d: Vector2, stuck: bool, us: bool) -> void:
	var y := Battlefield.ground_at(p.x, p.y)
	var b: Basis
	var at := Vector3(p.x, y, p.y)
	if stuck:
		# 비스듬히 꽂힌 창: 날이 땅에, 자루가 하늘로
		var lean := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(0.16, 0.5)
		b = _up_to((Vector3.UP + lean).normalized(), randf() * TAU)
		at.y -= 0.24
	else:
		var a := atan2(d.x, d.y) + randf_range(-0.9, 0.9)
		b = _up_to(Vector3(sin(a), 0.035, cos(a)).normalized(), randf() * TAU)
		at -= Vector3(sin(a), 0, cos(a)) * 1.1
		at.y += 0.05
	_spear_mm.set_instance_transform(_spear_n % ARMS, Transform3D(b, at))
	_spear_mm.set_instance_custom_data(_spear_n % ARMS, _tint(us))
	_spear_n += 1
	_spear_mm.visible_instance_count = mini(_spear_n, ARMS)


func _drop_shield(p: Vector2, d: Vector2, us: bool) -> void:
	var y := Battlefield.ground_at(p.x, p.y)
	var a := atan2(d.x, d.y) + randf_range(-1.2, 1.2)
	var tilt := randf_range(1.28, 1.5) * (-1.0 if randf() < 0.75 else 1.0)          # 넷에 셋은 앞면이 하늘로
	var b := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, tilt) * Basis(Vector3.BACK, randf_range(-0.5, 0.5))
	_shield_mm.set_instance_transform(_shield_n % ARMS, Transform3D(b, Vector3(p.x, y + 0.07, p.y)))
	_shield_mm.set_instance_custom_data(_shield_n % ARMS, _tint(us))
	_shield_n += 1
	_shield_mm.visible_instance_count = mini(_shield_n, ARMS)


## 화살이 떨어진 자리마다 꽂아 둔다. from = 날아온 쪽을 가리키는 벡터
func plant(pts: Array, from: Vector3) -> void:
	var back := from.normalized()
	for q in pts:
		if randf() < 0.25:
			continue
		var y := Battlefield.ground_at(q.x, q.z)
		var u := (back + Vector3(randf_range(-0.16, 0.16), randf_range(-0.1, 0.1), randf_range(-0.16, 0.16))).normalized()
		_arrow_mm.set_instance_transform(_arrow_n % ARROWS, Transform3D(_up_to(u, randf() * TAU), Vector3(q.x, y - 0.1, q.z)))
		_arrow_n += 1
	_arrow_mm.visible_instance_count = mini(_arrow_n, ARROWS)


## y축이 u를 보는 틀
func _up_to(u: Vector3, spin: float) -> Basis:
	var side := u.cross(Vector3.RIGHT if absf(u.x) < 0.9 else Vector3.BACK).normalized()
	return Basis(side, u, side.cross(u)) * Basis(Vector3.UP, spin)


# ---------- 말발굽 먼지 ----------
func _ride_dust(delta: float) -> void:
	if battle.war == null or battle.war.army == null:
		return
	var sky: String = battle.weather.id if battle.weather != null else "clear"
	for u in battle.war.army.units:
		if u.kind == Army.BOW:
			continue
		var q: Array = _puffs.get(u.id, [])
		if q.is_empty():
			if u.broken or u.gone or sky == "rain":
				continue
			q = [_puff(u.kind == Army.CAV, sky), u.pos, 0.0]
			_puffs[u.id] = q
		var v: Vector2 = (u.pos - q[1]) / maxf(delta, 0.001)
		q[1] = u.pos
		q[2] = lerpf(q[2], minf(v.length(), 14.0), 1.0 - exp(-delta * 4.0))
		var p: CPUParticles3D = q[0]
		p.emitting = q[2] > (3.0 if u.kind == Army.CAV else 2.3) and not u.gone and u.men > 0
		if p.emitting:
			var back: Vector2 = u.pos - v.limit_length(1.0) * (3.0 if u.kind == Army.CAV else 1.0)
			p.position = Vector3(back.x, Battlefield.ground_at(back.x, back.y) + 0.35, back.y)
			p.rotation.y = atan2(v.x, v.y)


func _puff(horse: bool, sky: String) -> CPUParticles3D:
	var col := Color(0.90, 0.92, 0.95) if sky == "snow" else Color(0.68, 0.59, 0.46)
	col = battle.fx.dust_shade(col)
	var p := CPUParticles3D.new()
	p.emitting = false
	p.local_coords = false
	p.amount = 34 if horse else 14
	p.lifetime = 1.7 if horse else 1.3
	p.randomness = 0.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(6.5, 0.1, 2.6) if horse else Vector3(6.0, 0.1, 2.0)
	p.direction = Vector3.UP
	p.spread = 55.0
	p.gravity = Vector3(0, 0.25, 0)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.7 if horse else 0.9
	p.damping_min = 0.5
	p.damping_max = 1.0
	p.scale_amount_min = 0.7 if horse else 0.9
	p.scale_amount_max = 1.9 if horse else 1.6
	var c := Curve.new()
	c.add_point(Vector2(0, 0.45))
	c.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = c
	var quad := QuadMesh.new()
	quad.size = Vector2(1.5, 1.15)
	p.mesh = quad
	var g := Gradient.new()
	g.set_color(0, Color(col.darkened(0.08), 0.0))
	g.add_point(0.18, Color(col, 0.30 if horse else 0.17))
	g.set_color(g.get_point_count() - 1, Color(col.lightened(0.10), 0.0))
	p.color_ramp = g
	p.material_override = battle.fx.dust_material()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


# ---------- 물건의 생김새 ----------
func _pool(mesh: Mesh, n: int, tint: bool, shield := 0.0) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = tint          # 편의 빛깔
	mm.mesh = mesh
	mm.instance_count = n
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3(-90, -4, -130), Vector3(180, 24, 170))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if tint else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = Fallen
	m.set_shader_parameter("shield", shield)
	mi.material_override = m
	add_child(mi)
	return mm


## 상자 하나를 면으로. 색의 알파 = 재질(fallen.gdshader): 1 편의 빛깔로 물든다(흰색으로 칠해 둘 것) · 0.75 쇠 · 0.5 나무 · 0.25 깃
static func _box(st: SurfaceTool, at: Vector3, size: Vector3, col: Color, top := 1.0) -> void:
	var h := size * 0.5
	var v := []
	for y in [-1.0, 1.0]:
		var k: float = top if y > 0.0 else 1.0
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			v.append(at + Vector3(q.x * h.x * k, y * h.y, q.y * h.z * k))
	for f in [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7], [3, 2, 1, 0]]:
		var nrm: Vector3 = (v[f[1]] - v[f[0]]).cross(v[f[2]] - v[f[0]])
		if nrm.length_squared() < 1e-9:
			nrm = (v[f[2]] - v[f[0]]).cross(v[f[3]] - v[f[0]])
		nrm = -nrm.normalized()
		for i in [0, 2, 1, 0, 3, 2]:
			st.set_color(col)
			st.set_normal(nrm)
			st.add_vertex(v[f[i]])


func _arrow_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0, 0.40, 0), Vector3(0.022, 0.80, 0.022), Color(0.38, 0.28, 0.19, 0.5))
	for a in 2:
		var s := Vector3(1, 0, 0) if a == 0 else Vector3(0, 0, 1)
		var v := [Vector3(0, 0.62, 0), Vector3(0, 0.79, 0), s * 0.036 + Vector3(0, 0.82, 0), s * 0.036 + Vector3(0, 0.67, 0)]
		for m in [1.0, -1.0]:
			for i in [0, 1, 2, 0, 2, 3]:
				var q: Vector3 = v[i]
				st.set_color(Color(0.74, 0.69, 0.60, 0.25))
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(q.x * m, q.y, q.z * m))
	return st.commit()


## 창: 날(땅에 꽂히는 쪽이 아래) → 붉은 술 → 자루. 술은 편의 색으로 물든다
func _spear_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var iron := Color(0.70, 0.72, 0.74, 0.75)
	# 날: 뾰족한 잎 — 가운데 등이 솟은 마름모꼴
	for m in [1.0, -1.0]:
		for f in [1.0, -1.0]:
			_face(st, [Vector3(0, 0.0, 0), Vector3(0.034 * m, 0.24, 0), Vector3(0, 0.25, 0.011 * f)], iron)
			_face(st, [Vector3(0.034 * m, 0.24, 0), Vector3(0.012 * m, 0.38, 0), Vector3(0, 0.38, 0.014 * f), Vector3(0, 0.25, 0.011 * f)], iron)
	_rod(st, 0.36, 0.47, 0.020, 0.024, iron, 6)
	_rod(st, 0.45, 0.62, 0.030, 0.064, Color(1, 1, 1, 1), 8)
	var wood := Color(0.40, 0.25, 0.16, 0.5)
	_rod(st, 0.45, 2.36, 0.021, 0.019, wood, 6)
	for y in [0.86, 0.92, 1.58, 1.64]:          # 자루를 감은 실
		_rod(st, y, y + 0.035, 0.0245, 0.0245, Color(0.62, 0.17, 0.12, 0.25), 6)
	_rod(st, 2.33, 2.42, 0.024, 0.020, Color(0.66, 0.50, 0.30, 0.75), 6)
	return st.commit()


## 둥근 막대(옆면만). 굽은 면처럼 빛을 받게 정점마다 바깥을 본다
static func _rod(st: SurfaceTool, y0: float, y1: float, r0: float, r1: float, col: Color, seg: int) -> void:
	for i in seg:
		var a := TAU * float(i) / seg
		var b := TAU * float(i + 1) / seg
		var u := Vector3(cos(a), 0, sin(a))
		var v := Vector3(cos(b), 0, sin(b))
		for q in [[u, r0, y0], [v, r0, y0], [v, r1, y1], [u, r0, y0], [v, r1, y1], [u, r1, y1]]:          # 바깥에서 보아 시계 방향 = 앞면
			st.set_color(col)
			st.set_normal(q[0])
			st.add_vertex(q[0] * float(q[1]) + Vector3(0, q[2], 0))


## 납작한 면 하나(점 셋이나 넷). 바깥(축에서 먼 쪽)을 보게
static func _face(st: SurfaceTool, v: Array, col: Color) -> void:
	var nrm: Vector3 = (v[1] - v[0]).cross(v[2] - v[0]).normalized()
	var mid: Vector3 = (v[0] + v[1] + v[2]) / 3.0
	var idx: Array = [0, 1, 2] if v.size() == 3 else [0, 1, 2, 0, 2, 3]
	if nrm.dot(Vector3(mid.x, 0, mid.z)) < 0.0:
		nrm = -nrm
	else:
		idx.reverse()          # 앞면은 시계 방향으로 감긴 쪽
	for i in idx:
		st.set_color(col)
		st.set_normal(nrm)
		st.add_vertex(v[i])


## 방패: 병사가 든 것과 같은 윤곽(gear.gd의 SHIELD)과 굽이, 둘레의 테, 뒤의 손잡이. X = 옆, Y = 위, Z = 바깥
func _shield_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const K := 1.1
	var hgt := func(x: float) -> float: return 0.052 * (1.0 - pow(absf(x) / 0.216, 2.0))
	var pts: Array = Gear.SHIELD
	for r in pts.size() - 1:
		for c in 4:
			var q := []
			for e in [[r, c], [r, c + 1], [r + 1, c + 1], [r + 1, c]]:
				var o: Vector2 = pts[e[0]]
				var x: float = o.x * (-1.0 + 0.5 * float(e[1]))
				q.append([Vector3(x, o.y, hgt.call(x)) * K, Vector3(0.104 * x / (0.216 * 0.216), 0.0, 1.0).normalized()])
			for i in [0, 1, 2, 0, 2, 3]:
				st.set_color(Color(1, 1, 1))
				st.set_normal(q[i][1])
				st.add_vertex(q[i][0])
	# 테: 윤곽을 따라 도는 네모난 띠
	var rim := []
	for e: Vector2 in pts:
		rim.append(e)
	for k in range(pts.size() - 2, 0, -1):
		rim.append(Vector2(-(pts[k] as Vector2).x, (pts[k] as Vector2).y))
	var wood := Color(0.30, 0.20, 0.14, 0.5)
	for k in rim.size():
		var a: Vector2 = rim[k]
		var b: Vector2 = rim[(k + 1) % rim.size()]
		var pa := Vector3(a.x, a.y, hgt.call(a.x)) * K
		var pb := Vector3(b.x, b.y, hgt.call(b.x)) * K
		var da := Vector3(a.x, a.y, 0).normalized()
		var db := Vector3(b.x, b.y, 0).normalized()
		var ring := func(p: Vector3, d: Vector3) -> Array: return [p + Vector3(0, 0, 0.015), p + d * 0.013, p - Vector3(0, 0, 0.015), p - d * 0.011]
		var ra: Array = ring.call(pa, da)
		var rb: Array = ring.call(pb, db)
		for j in 4:
			var i2 := (j + 1) % 4
			var n1: Vector3 = ((ra[j] + ra[i2]) * 0.5 - pa).normalized()
			for v in [ra[j], ra[i2], rb[i2], ra[j], rb[i2], rb[j]]:
				st.set_color(wood)
				st.set_normal(n1)
				st.add_vertex(v)
	_box(st, Vector3(0, 0.0, 0.030), Vector3(0.030, 0.62, 0.020), Color(0.26, 0.17, 0.11, 0.5))
	_box(st, Vector3(0, 0.0, 0.004), Vector3(0.23, 0.036, 0.022), Color(0.26, 0.17, 0.11, 0.5))
	_box(st, Vector3(0, 0.02, 0.066), Vector3(0.085, 0.085, 0.022), Color(0.72, 0.60, 0.36, 0.75), 0.7)
	return st.commit()
