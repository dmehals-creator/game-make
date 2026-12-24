extends Node3D
## 팽성 서쪽 수수(睢水) 가의 전장에만 있는 것: 세 겹으로 에워싼 초군, 북동쪽 멀리 연기 나는 팽성, 서북쪽 마을과 나무,
## 부서진 수레와 술독, 그리고 이 모두를 쓸어 가는 큰 바람.
## 『사기』 「항우본기」: "圍漢王三匝。於是大風從西北而起，折木發屋，揚沙石，窈冥晝晦，逢迎楚軍。楚軍大亂，壞散"

const Battlefield = preload("res://src/battle/battlefield.gd")
## 에워싼 가운데와 세 겹의 반지름
const C := Vector2(0.0, -10.0)
const RINGS := [51.0, 55.5, 60.0]
## 바람이 부는 쪽(서북 → 동남)
const WIND := Vector2(0.5521, 0.8338)
## 달아날 곳
const EXIT := Vector2(-48.0, -88.0)
const HUTS := [[-51.0, -55.0, 0.35], [-46.5, -63.5, -0.5], [-57.0, -64.5, 1.2], [-59.0, -52.0, 0.1], [-20.0, -79.0, 0.7]]
const TREES := [[-40.0, -34.0, 0, 1.0], [-36.0, -27.0, 1, 0.9], [-28.0, -63.0, 2, 1.1], [-47.0, -44.0, 1, 1.15], [-55.0, -36.0, 0, 1.2],
	[-14.0, -72.0, 0, 1.2], [-62.0, -72.0, 1, 1.25], [-33.0, -86.0, 2, 1.2], [6.0, -78.0, 1, 1.1], [-64.0, -20.0, 0, 1.2], [30.0, -72.0, 2, 1.0]]
## 두 아이를 태운 부서진 수레
const CART := Vector2(-31.0, -41.0)

const DUST := Color(0.40, 0.30, 0.18)

var field = null
var _mms: Array = []           # 병사 종류마다의 MultiMesh
var _p := PackedVector2Array()
var _yaw := PackedFloat32Array()
var _k := PackedInt32Array()
var _i := PackedInt32Array()
var _r := PackedFloat32Array()
var _t := PackedFloat32Array() # 바람을 맞은 뒤 흐른 때(-1이면 아직)
var _way := PackedInt32Array() # 0 넘어짐 · 1 날아감 · 2 달아남
var _flag_p: Array = []
var _flag_t := PackedFloat32Array()
var _cloth: MultiMesh
var _poles: MultiMesh
var _huts: Array = []          # [{roof, at, t}]
var _trees: Array = []         # [{node, at, t, deg}]
var _wall: Node3D = null       # 밀려오는 모래의 벽
var _wall_mat: ShaderMaterial
var _live := false
var _puff := 0.0
var kids: Node3D = null


func build(f) -> void:
	field = f
	_city()
	_hamlet()
	_grove()
	_camp()
	_sand()


## 싸움이 시작될 때 이미 있는 것: 팽성의 연기
func light(fx) -> void:
	for q in [[38.0, 8.0, -176.0, 4.5], [74.0, 9.0, -182.0, 6.0], [102.0, 7.0, -172.0, 4.0]]:
		fx.fire(Vector3(q[0], q[1], q[2]), q[3], 900.0)


# ---------- 팽성 ----------
func _city() -> void:
	var n0: int = field.get_child_count()
	field._build_city_wall()
	for i in range(n0, field.get_child_count()):
		var c = field.get_child(i)
		if c != self:
			c.position += Vector3(66.0, 0.0, -88.0)
	var mm: MultiMesh = field.zhao_flags.multimesh
	for i in mm.instance_count:
		mm.set_instance_color(i, Game.CHU)
	field.zhao_flags = null


# ---------- 세 겹으로 에워싼 초군 ----------
## 전장의 병사와 같은 모델을 멀리서 보는 가벼운 모습으로 세운다(싸우지는 않는다)
func ring(crowd) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 205
	var n := [0, 0]
	for q in RINGS.size():
		var r: float = RINGS[q]
		var a := 0.0
		while a < TAU:
			a += 1.55 / r
			var p := C + Vector2(cos(a), sin(a)) * (r + rng.randf_range(-0.35, 0.35))
			if p.y > 16.0 or _hut_near(p, 4.4):
				continue
			var kd := (int(a * r / 14.0) + q) % 2
			_p.append(p)
			_yaw.append(atan2(C.x - p.x, C.y - p.y) + rng.randf_range(-0.14, 0.14))
			_k.append(kd)
			_i.append(n[kd])
			_r.append(rng.randf())
			_t.append(-1.0)
			var windward := (p - C).dot(WIND) < 6.0
			var u := rng.randf()
			_way.append((1 if u < 0.6 else 0) if windward else (0 if u < 0.5 else 2))
			n[kd] += 1
	for k in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = crowd.mm_nodes[k][1].multimesh.mesh
		mm.instance_count = n[k]
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = crowd.mm_nodes[k][1].material_override
		mi.custom_aabb = AABB(Vector3(-90, -3, -110), Vector3(180, 16, 150))
		add_child(mi)
		_mms.append(mm)
	for j in _p.size():
		_put(j, _p[j], 0.0, _yaw[j], 0.0, 0.0)
	# 깃발: 겹마다 드문드문
	var pts := []
	for q in RINGS.size():
		var m := 15
		for i in m:
			var a := TAU * (float(i) + 0.33 * q) / m
			var p := C + Vector2(cos(a), sin(a)) * (float(RINGS[q]) + 1.4)
			if p.y > 15.0 or _hut_near(p, 4.0):
				continue
			pts.append(Vector3(p.x, 0.0, p.y))
			_flag_p.append(p)
			_flag_t.append(-1.0)
	var at: int = field.get_child_count()
	var cloth: MultiMeshInstance3D = field.make_flags(pts, Game.CHU, 5.6)
	_cloth = cloth.multimesh
	_poles = (field.get_child(at) as MultiMeshInstance3D).multimesh


func _hut_near(p: Vector2, r: float) -> bool:
	for h in HUTS:
		if p.distance_to(Vector2(h[0], h[1])) < r:
			return true
	return false


func _put(j: int, p: Vector2, y: float, yaw: float, anim: float, at: float) -> void:
	var mm: MultiMesh = _mms[_k[j]]
	mm.set_instance_transform(_i[j], Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, y + Battlefield.ground_at(p.x, p.y), p.y)))
	mm.set_instance_custom_data(_i[j], Color(anim, at, _r[j], 1.0))


# ---------- 마을과 나무 ----------
func _hamlet() -> void:
	var mud: Material = field.toon(Color("#a58d68"))
	var dark: Material = field.toon(Color("#2c241d"))
	var thatch: Material = field.toon(Color("#a88f58"))
	var beam: Material = field.toon(Color("#5a4632"))
	for h in HUTS:
		var hut := Node3D.new()
		add_child(hut)
		hut.position = Vector3(h[0], 0.0, h[1])
		hut.rotation.y = h[2]
		_box(hut, Vector3(4.6, 2.1, 3.4), Vector3(0, 1.05, 0), mud)
		_box(hut, Vector3(0.95, 1.6, 0.1), Vector3(-0.5, 0.82, 1.71), dark)
		_box(hut, Vector3(0.7, 0.5, 0.1), Vector3(1.3, 1.35, 1.71), dark)
		# 지붕이 날아간 뒤에 드러나는 들보
		for k in 4:
			_box(hut, Vector3(0.12, 0.12, 3.6), Vector3(-1.8 + 1.2 * k, 2.16, 0), beam)
		var chunks := []
		for k in 8:
			# 뜯겨 날아가는 짚단(지붕이 날아가기 전에는 보이지 않는다)
			var c := _box(self, Vector3(1.4 + 0.35 * (k % 3), 0.36, 0.9 + 0.3 * (k % 2)), Vector3(h[0], 1.0, h[1]), thatch)
			c.visible = false
			chunks.append(c)
		var roof := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(4.5, 1.75, 5.6)
		roof.mesh = pm
		roof.material_override = thatch
		roof.rotation.y = PI * 0.5
		roof.position.y = 2.1 + 0.87
		hut.add_child(roof)
		_huts.append({"roof": roof, "at": Vector2(h[0], h[1]), "t": -1.0, "y": roof.position.y, "bits": chunks})
		Battlefield.blocks.append(Vector3(h[0], h[1], 3.6))


func _box(to: Node3D, size: Vector3, at: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = m
	mi.position = at
	mi.rotation = rot
	to.add_child(mi)
	return mi


func _grove() -> void:
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.24, 0.20, 0.17)
	bark.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	bark.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var leaf: StandardMaterial3D = bark.duplicate()
	leaf.albedo_color = Color.WHITE
	leaf.vertex_color_use_as_albedo = true
	var kinds := [field._tree_meshes(0), field._tree_meshes(1), field._tree_meshes(2)]
	for i in TREES.size():
		var q: Array = TREES[i]
		var n := Node3D.new()
		add_child(n)
		n.position = Vector3(q[0], 0.0, q[1])
		n.scale = Vector3.ONE * float(q[3])
		for k in 2:
			var mi := MeshInstance3D.new()
			mi.mesh = kinds[int(q[2])][k]
			mi.material_override = bark if k == 0 else leaf
			mi.rotation.y = float(i) * 1.7
			n.add_child(mi)
		# 두 그루에 한 그루는 꺾이고, 나머지는 누웠다 되일어난다
		_trees.append({"node": n, "at": Vector2(q[0], q[1]), "t": -1.0, "deg": 82.0 if i % 3 != 2 else 24.0})


# ---------- 우리 쪽: 강가의 부서진 수레와 술독 ----------
func _camp() -> void:
	var wood: Material = field.toon(Color("#5a4632"))
	var clay: Material = field.toon(Color("#6e4a34"))
	var red: Material = field.toon(Color("#8a2f22"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 56
	for q in [[-19.0, 15.4, 0.4], [14.0, 16.2, 2.2], [27.0, 14.6, -0.7], [-33.0, 14.8, 1.3]]:
		_wagon(self, Vector3(q[0], 0.0, q[1]), float(q[2]), rng.randf_range(0.2, 0.5), wood)
	for k in 13:
		# 잔치에 쓰던 술독: 서 있는 것, 엎어진 것
		var jar := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.42
		sp.height = 1.02
		sp.radial_segments = 10
		sp.rings = 6
		jar.mesh = sp
		jar.material_override = clay
		var at := Vector3(rng.randf_range(-26.0, 24.0), 0.44, rng.randf_range(13.6, 16.8))
		jar.position = at
		if k % 3 != 0:
			jar.rotation = Vector3(PI * 0.5, rng.randf() * TAU, 0)
			jar.position.y = 0.34
		add_child(jar)
	# 쓰러진 붉은 깃발
	for k in 5:
		var x := -22.0 + 11.0 * k
		_box(self, Vector3(0.09, 0.09, 4.4), Vector3(x, 0.12, 14.2 + (k % 2) * 1.4), wood, Vector3(0, 0.5 + 0.7 * k, 0))
		_box(self, Vector3(1.0, 0.03, 1.7), Vector3(x + 0.7, 0.09, 13.6 + (k % 2) * 1.4), red, Vector3(0, 0.5 + 0.7 * k, 0.04))


func _wagon(to: Node3D, at: Vector3, yaw: float, tilt: float, wood: Material) -> Node3D:
	var c := Node3D.new()
	to.add_child(c)
	c.position = at
	c.rotation.y = yaw
	var bed := Node3D.new()
	c.add_child(bed)
	bed.position.y = 0.62
	bed.rotation.z = tilt
	_box(bed, Vector3(1.6, 0.14, 2.8), Vector3.ZERO, wood)
	for sx in [-0.78, 0.78]:
		_box(bed, Vector3(0.08, 0.42, 2.8), Vector3(sx, 0.26, 0), wood)
	_box(bed, Vector3(0.1, 0.1, 2.6), Vector3(-0.5, -0.02, 2.3), wood)
	_box(bed, Vector3(0.1, 0.1, 2.6), Vector3(0.5, -0.02, 2.3), wood)
	var wh := CylinderMesh.new()
	wh.top_radius = 0.72
	wh.bottom_radius = 0.72
	wh.height = 0.1
	wh.radial_segments = 14
	for k in 2:
		var w := MeshInstance3D.new()
		w.mesh = wh
		w.material_override = wood
		# 하나는 달려 있고 하나는 빠져 옆에 누웠다
		w.position = Vector3(-0.9, 0.72, 0.1) if k == 0 else Vector3(1.9, 0.08, -0.7)
		w.rotation.z = PI * 0.5 if k == 0 else 0.0
		c.add_child(w)
	return c


## 수레 곁에 웅크린 두 아이(뒷날의 혜제와 노원공주)
func put_kids() -> void:
	kids = Node3D.new()
	add_child(kids)
	kids.position = Vector3(CART.x, 0.0, CART.y)
	_wagon(kids, Vector3(0.0, 0.0, -1.4), 0.7, 0.42, field.toon(Color("#5a4632")))
	var Doll = load("res://src/hero/doll.gd")
	for k in 2:
		var d = Doll.new()
		kids.add_child(d)
		d.build({"cloth": [Color("#7d8c5a"), Color("#a8654a")][k], "armored": false, "robe": true, "cap": false, "head": "bun", "cape": null, "weapon": "none"})
		d.scale = Vector3.ONE * [0.62, 0.7][k]
		d.position = Vector3(-0.55 + 0.95 * k, 0.0, 0.35 + 0.2 * k)
		d.rotation.y = 0.5 - 0.7 * k
		d.apply({"hips_y": -0.52, "torso": Vector3(0.55, 0.0, 0.0), "head": Vector3(-0.5, 0.2 - 0.4 * k, 0.0),
			"leg_r": Vector3(-1.9, 0, -0.1), "knee_r": Vector3(2.2, 0, 0), "leg_l": Vector3(-1.8, 0, 0.1), "knee_l": Vector3(2.2, 0, 0),
			"arm_r": Vector3(-1.1, 0.5, 0), "elbow_r": Vector3(-1.5, 0, 0), "arm_l": Vector3(-1.1, -0.5, 0), "elbow_l": Vector3(-1.5, 0, 0)}, 0.0, 0.0)
	Battlefield.blocks.append(Vector3(CART.x, CART.y - 1.4, 1.7))


## 아이들이 떠난 자리에는 수레만 남는다
func take_kids() -> void:
	if kids == null:
		return
	for c in kids.get_children():
		if c.get_script() != null:
			c.queue_free()


# ---------- 큰 바람 ----------
## 땅에서 하늘까지 선 모래의 벽(세 겹)
func _sand() -> void:
	_wall = Node3D.new()
	add_child(_wall)
	_wall.rotation.y = atan2(WIND.x, WIND.y)
	_wall_mat = ShaderMaterial.new()
	_wall_mat.shader = Shader.new()
	_wall_mat.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float t = 0.0;
instance uniform float layer = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { return n(p) * 0.5 + n(p * 2.1 + 7.0) * 0.27 + n(p * 4.3 + 3.0) * 0.15 + n(p * 8.9) * 0.08; }
void fragment() {
	float y = 1.0 - UV.y;
	// 뭉게뭉게 말려 오르는 흙구름: 큰 덩이를 작은 덩이로 비틀어 겹친다
	vec2 q = vec2(UV.x * 13.0 + layer * 5.3, y * (2.1 + 0.5 * layer));
	vec2 warp = vec2(fbm(q * 1.3 + vec2(t * 0.25, -t * 0.7)), fbm(q * 1.3 + vec2(5.2 - t * 0.3, 1.3 - t * 0.8)));
	float roll = fbm(q * 1.5 + warp * 1.6 + vec2(0.0, -t * 0.55));
	float fine = fbm(q * 4.5 + warp * 2.4 + vec2(-t * 0.6, -t * 1.6));
	float top = 0.66 + 0.24 * (fbm(vec2(UV.x * 9.0 + layer * 3.1 + t * 0.12, 2.0 + layer)) - 0.5) * 2.0 * 0.8;
	float edge = y + (roll - 0.5) * 0.30 + (fine - 0.5) * 0.10;
	float body = 1.0 - smoothstep(top - 0.045, top + 0.02, edge);
	float side = smoothstep(0.0, 0.1, UV.x) * smoothstep(1.0, 0.9, UV.x);
	// 먹그림처럼 세 톤으로 나눈다: 골은 어둡고 마루는 누렇게 빛을 받는다
	float tone = 0.5 * smoothstep(0.44, 0.50, roll + 0.18 * (fine - 0.5)) + 0.5 * smoothstep(0.60, 0.66, roll + 0.22 * (fine - 0.5));
	float rim = smoothstep(top - 0.20, top - 0.02, edge);
	vec3 dark = vec3(0.085, 0.055, 0.030);
	vec3 mid = vec3(0.165, 0.110, 0.060);
	vec3 lit = vec3(0.300, 0.205, 0.112);
	vec3 col = tone < 0.5 ? mix(dark, mid, tone * 2.0) : mix(mid, lit, tone * 2.0 - 1.0);
	col = mix(col, lit * 1.25, rim * 0.6) * mix(0.66, 1.0, smoothstep(0.0, 0.55, y));
	ALBEDO = mix(col, vec3(0.50, 0.39, 0.25) * 0.6, 0.14 * layer);
	ALPHA = body * side * (0.985 - 0.05 * layer);
}
"""
	_wall_mat.render_priority = 11
	for k in 3:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(330.0, 34.0 + 17.0 * k)
		mi.mesh = q
		mi.material_override = _wall_mat
		mi.position = Vector3(6.0 * k, 15.5 + 8.0 * k, -9.0 * k)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_instance_shader_parameter("layer", float(k))
		_wall.add_child(mi)
	_wall.visible = false


## 바람이 모래의 벽보다 이만큼 앞서 닿는다(병사들이 벽 앞으로 날아 나오는 것이 보이게)
const AHEAD := 13.0

## 모래의 벽이 WIND 쪽으로 wall(미터)까지 왔다. rdt는 느린 화면과 상관없는 진짜 시간
func storm(wall: float, rdt: float, fx, show_wall: bool) -> void:
	_live = true
	_wall.visible = show_wall
	_wall.position = Vector3(WIND.x * wall, 0.0, WIND.y * wall)
	var f := wall + AHEAD
	_wall_mat.set_shader_parameter("t", Time.get_ticks_msec() * 0.001)
	for j in _p.size():
		if _t[j] < 0.0 and _p[j].dot(WIND) < f:
			_t[j] = 0.0
	for j in _flag_t.size():
		if _flag_t[j] < 0.0 and (_flag_p[j] as Vector2).dot(WIND) < f:
			_flag_t[j] = 0.0
	for h in _huts:
		if h.t < 0.0 and (h.at as Vector2).dot(WIND) < f:
			h.t = 0.0
			fx.dust(Vector3(h.at.x, 2.0, h.at.y), 3.0, 16, 1.8, DUST)
			h.roof.visible = false
			for c in h.bits:
				c.visible = true
			Game.sfx("crack", -5.0, randf_range(0.75, 1.0))
	for q in _trees:
		if q.t < 0.0 and (q.at as Vector2).dot(WIND) < f:
			q.t = 0.0
			if q.deg > 60.0:
				Game.sfx("crack", -3.0, randf_range(0.85, 1.15))
	_puff -= rdt
	if _puff <= 0.0 and wall < 24.0 and wall > -80.0:
		_puff = 0.1
		var side := Vector2(-WIND.y, WIND.x)
		for k in 2:
			var a := WIND * (wall + 4.0) + side * randf_range(-40.0, 40.0)
			fx.dust(Vector3(a.x, 0.0, a.y), 5.0, 14, 1.5, DUST)


func _process(delta: float) -> void:
	if not _live:
		return
	var rdt := delta / maxf(Engine.time_scale, 0.0001)
	var busy := false
	for j in _p.size():
		var t := _t[j]
		if t < 0.0 or t > 8.0:
			continue
		busy = true
		t += rdt
		_t[j] = t
		var p := _p[j]
		var r := _r[j]
		match _way[j]:
			1:
				var u := clampf(t / (1.1 + 0.6 * r), 0.0, 1.0)
				var at := p + WIND * (12.0 + 17.0 * r) * u
				_put(j, at, 4.0 * (2.0 + 5.0 * r * r) * u * (1.0 - u), _yaw[j] + r * 2.0 + u * (r - 0.5) * 5.0, 6.0, u)
				if u >= 1.0:
					_p[j] = at
					_t[j] = 9.0
			0:
				var u := clampf(t / 0.8, 0.0, 1.0)
				var at := p + WIND * (1.5 + 2.5 * r) * (1.0 - (1.0 - u) * (1.0 - u))
				_put(j, at, 0.0, atan2(-WIND.x, -WIND.y) + (r - 0.5), 4.0, u)
				if u >= 1.0:
					_p[j] = at
					_t[j] = 9.0
			_:
				# 흩어져 바깥으로 달아난다
				var away := (p - C).normalized()
				var wait := 0.5 + r
				var go := maxf(0.0, t - wait)
				var at := p + away * go * (5.0 + r)
				_put(j, at, 0.0 if t < 7.6 else -90.0, atan2(away.x, away.y), 3.0 if go <= 0.0 else 5.0, 0.5 if go <= 0.0 else fmod(r + go * 1.35, 1.0))
	for j in _flag_t.size():
		var t := _flag_t[j]
		if t < 0.0 or t > 2.0:
			continue
		busy = true
		t += rdt
		_flag_t[j] = t
		var u := clampf(t / 0.55, 0.0, 1.0)
		var fall := Basis(Vector3(WIND.y, 0.0, -WIND.x), 1.5 * u * u)
		var o := Vector3(_flag_p[j].x, 0.0, _flag_p[j].y)
		_poles.set_instance_transform(j, Transform3D(fall, o + fall * Vector3(0, 2.8, 0)))
		_cloth.set_instance_transform(j, Transform3D(fall * Basis(Vector3.UP, 0.4), o + fall * Vector3(0, 5.0, 0)))
	for h in _huts:
		if h.t < 0.0 or h.t > 3.0:
			continue
		busy = true
		h.t += rdt
		for k in h.bits.size():
			var c: MeshInstance3D = h.bits[k]
			var s := float((k * 37 + 11) % 17) / 17.0
			var u := clampf((h.t - 0.05 * (k % 4)) / (1.7 + s), 0.0, 1.0)
			var from := Vector3(h.at.x + (k % 4) * 1.2 - 1.8, float(h.y) + 0.3 * (k % 2), h.at.y + (k / 4) * 1.8 - 0.9)
			c.position = from + Vector3(WIND.x, 0.0, WIND.y) * (38.0 + 22.0 * s) * u + Vector3(s - 0.5, 0.0, 0.5 - s) * 9.0 * u + Vector3.UP * (5.0 + 9.0 * s) * sin(u * PI * 0.86)
			c.rotation = Vector3(u * (7.0 + 5.0 * s), s * 6.0 + u * 4.0, u * 6.0 * (s - 0.4))
			c.visible = u < 0.99
	for q in _trees:
		if q.t < 0.0 or q.t > 2.4:
			continue
		busy = true
		q.t += rdt
		var u := clampf(q.t / 0.75, 0.0, 1.0)
		var a: float = deg_to_rad(q.deg) * (u * u if q.deg > 60.0 else sin(minf(1.0, q.t / 1.1) * PI * 0.62))
		var s: float = (q.node as Node3D).scale.x
		q.node.transform = Transform3D(Basis(Vector3(WIND.y, 0.0, -WIND.x), a).scaled(Vector3.ONE * s), q.node.position)
	if not busy and not _wall.visible:
		_live = false


## 에워싼 겹에서 바람에 날아가거나 넘어진 병사 수
func fallen() -> int:
	var n := 0
	for w in _way:
		n += 1 if w == 0 or w == 1 else 0
	return n


## 바람이 지나간 뒤: 달아날 길에 누운 병사와 깃발을 걷는다(가까이서 보지 않게)
func clear_path(from: Vector2) -> void:
	_wall.visible = false
	var dir := (EXIT - from).normalized()
	for j in _p.size():
		var v := _p[j] - from
		var along := v.dot(dir)
		if (along > -6.0 and absf(v.cross(dir)) < 17.0) or _p[j].distance_to(EXIT) < 19.0:
			_t[j] = 9.0
			_put(j, _p[j], -90.0, 0.0, 4.0, 1.0)
	for j in _flag_t.size():
		var v: Vector2 = _flag_p[j] - from
		if absf(v.cross(dir)) < 17.0 and v.dot(dir) > -6.0:
			_poles.set_instance_transform(j, Transform3D(Basis(), Vector3(0, -90, 0)))
			_cloth.set_instance_transform(j, Transform3D(Basis(), Vector3(0, -90, 0)))
			_flag_t[j] = 9.0
