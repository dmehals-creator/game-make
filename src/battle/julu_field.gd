extends Node3D
## 거록의 전장에만 있는 것: 가라앉힌 배와 태운 움막(강가), 벽을 쌓은 군량길 용도(동쪽), 벽 위에서 구경하는 제후의 진(서쪽), 에워싸인 거록성(먼 북쪽).
## 『사기』 「항우본기」: "皆沉船，破釜甑，燒廬舍，持三日糧" · "諸將皆從壁上觀" · 「장이진여열전」: "築甬道屬河，餉王離"

## 용도: 서쪽 벽 x0, 동쪽 벽 x1, 북쪽 끝 z0(진의 목책), 남쪽 끝 z1(강 나루), 문이 열린 곳 gate(z)
const Banner = preload("res://src/render/banner.gd")
const Camp = preload("res://src/battle/camp.gd")
const Works = preload("res://src/render/works.gd")
const People = preload("res://src/battle/people.gd")
const Folk = preload("res://src/render/folk.gd")
const Mannequin = preload("res://src/render/mannequin.gd")
const ROAD := {"x0": 38.0, "x1": 45.0, "z0": -51.5, "z1": 16.0, "gate": Vector2(-24.5, -15.5)}
const WALL_H := 2.5
const CARTS := 7
const CART_V := 1.35
const LORDS := [["#35506b", -46.0], ["#8a6a2e", -21.0], ["#6b6f72", 4.0]]      # 제나라 · 위나라 · 연나라의 깃발

var field = null
var carts: Array = []
var folk: People = null        # 수레를 끄는 사람과 미는 사람
var _pull: Array = []          # 수레마다 [끄는 사람, 미는 사람]
var _stop := false             # 문을 빼앗겨 수레꾼들이 달아났다
var burnt := false
var _t := 0.0
var _watch: Array = []         # 구경하는 제후의 군사(MultiMesh)
var _bow := -1.0
var _by_gate: Array = []       # 문 옆의 벽(불타면 무너진다)


func build(f) -> void:
	field = f
	_boats()
	_huts()
	_road()
	_forts()
	_city()


# ---------- 강가 ----------
## 부러지거나 기운 돛대와 찢긴 돛
func _mast(tall: float, sail: bool) -> ArrayMesh:
	var w := Works.new()
	w.ink(Works.LOG, Works.BARK)
	w.pole(Vector3(0.3, 0.2, 0), Vector3(0.42, tall, 0.06), 0.095, 0.06, 6, 0.0 if sail else 0.35)
	if sail:
		w.pole(Vector3(-0.7, tall - 0.5, 0.12), Vector3(1.9, tall - 0.22, 0.12), 0.045, 0.04, 5)
		w.ink(Works.HEMP_D.darkened(0.12), Works.CANVAS, 0.0, 0.10)
		var g := []
		for j in 5:
			var row := []
			for i in 7:
				var u := i / 6.0
				# 밑단은 찢겨 들쭉날쭉하다
				var low := 2.1 + 0.9 * sin(i * 2.3) * (1.0 if j > 2 else 0.4)
				row.append(Vector3(-0.6 + 2.4 * u, tall - 0.5 + 0.28 * u - low * j / 4.0, 0.16 + 0.16 * sin(PI * j / 4.0) + 0.05 * sin(i * 2.0)))
			g.append(row)
		w.sheet(g, "height", 0.0, [0.0, 0.3, 0.6, 1.0, 1.0])
		w.ink(Works.CORD, Works.ROPE)
		for q in [Vector3(-3.0, 0.7, 0), Vector3(3.0, 0.7, 0)]:
			w.rope(Works.hang(Vector3(0.4, tall - 0.1, 0.05), q, 0.12, 5), 0.02, 3)
	return w.mesh()


func _boats() -> void:
	var char_wood := Works.charred()
	var rng := RandomNumberGenerator.new()
	rng.seed = 207
	for i in 7:
		var x: float = [-31.0, -17.0, -3.0, 11.0, 25.0, -44.0, 36.0][i]
		var at := Vector3(x, [-0.35, -0.75, -0.2, -0.6, -0.4, -0.9, -0.8][i], 21.5 + rng.randf_range(-1.6, 1.8))
		var turn := Basis.from_euler(Vector3(rng.randf_range(-0.28, 0.28), rng.randf_range(-0.6, 0.6), rng.randf_range(-0.2, 0.2)))
		var mat: Material = char_wood if i < 5 else null
		Works.alone(self, Camp.piece("boat"), Transform3D(turn.scaled(Vector3(1.25, 1.35, 1.3)), at), mat)
		Works.alone(self, _mast(5.4 if i % 2 == 0 else 2.6, i % 2 == 0), Transform3D(turn * Basis(Vector3.RIGHT, rng.randf_range(-0.12, 0.12)), at + Vector3(0, 0.2, 0)), mat)


## 태운 움막과 깬 솥
func _huts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for x in [-34.0, -24.0, 19.0, 29.0]:
		# 뼈대만 남은 움막: 그은 기둥과 도리, 무너진 이엉
		var w := Works.new()
		w.ink(Works.LOG_D, Works.CHAR)
		var tops := []
		for k in 6:
			var c := Vector3([-1.7, 0.0, 1.7][k % 3], 0, -1.2 if k < 3 else 1.2)
			var top := c + Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(1.1, 2.2), rng.randf_range(-0.2, 0.2))
			w.pole(c - Vector3(0, 0.1, 0), top, 0.10, 0.06, 6, 0.12)
			tops.append(top)
		w.pole(tops[0] + Vector3(-0.3, 0, 0), tops[1] + Vector3(0.2, 0, 0), 0.07, 0.05, 5)
		w.pole(tops[4], Vector3(1.9, 0.05, 1.7), 0.07, 0.05, 5)
		w.pole(tops[3], tops[1], 0.065, 0.05, 5)
		for k in 7:
			var a := rng.randf() * TAU
			var r := rng.randf_range(0.2, 1.7)
			w.pole(Vector3(cos(a) * r, 0.08, sin(a) * r * 0.7), Vector3(cos(a) * r + rng.randf_range(-1.2, 1.2), rng.randf_range(0.1, 0.45), sin(a) * r * 0.7 + rng.randf_range(-0.8, 0.8)), 0.06, 0.045, 5)
		w.ink(Works.MUD_D.darkened(0.45), Works.SOIL)
		w.lathe(Vector3(0.2, -0.05, 0), [Vector2(2.3, 0.0), Vector2(1.5, 0.20), Vector2(0.7, 0.42), Vector2(0.0, 0.46)], 11, Basis().scaled(Vector3(1.0, 1.0, 0.72)))
		Works.alone(self, w.mesh(), Transform3D(Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)), Vector3(x, 0, 15.6)))
	var pots := []
	for k in 11:
		# 엎어지고 깨진 솥(세 발 솥)
		var t := Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6) + (PI if k % 3 == 0 else 1.2), rng.randf() * TAU, rng.randf_range(-0.7, 0.7)))
		pots.append(Transform3D(t.scaled(Vector3.ONE * 1.1), Vector3(rng.randf_range(-14.0, 14.0), 0.30, 14.4 + rng.randf_range(-0.6, 1.4))))
	Works.many(self, Camp.piece("pot"), pots)


# ---------- 용도 ----------
func _wall_seg(x: float, za: float, zb: float) -> Node3D:
	var l := absf(zb - za)
	var w := Works.new()
	w.ink(Works.MUD, Works.EARTH)
	# 밑이 넓고 위가 좁은 다진 흙벽, 위에는 낮은 여장
	for sx in [1.0, -1.0]:
		var n := maxi(1, int(l / 6.0))
		for i in n:
			var z0 := -l * 0.5 + l * i / n
			var z1 := -l * 0.5 + l * (i + 1) / n
			var b0 := Vector3(sx * 0.82, 0.0, z1 if sx > 0.0 else z0)
			var b1 := Vector3(sx * 0.82, 0.0, z0 if sx > 0.0 else z1)
			var t0 := Vector3(sx * 0.55, WALL_H, b0.z)
			var t1 := Vector3(sx * 0.55, WALL_H, b1.z)
			w.quad(t0, t1, b1, b0, Vector2(z0 * sx, -WALL_H))
	w.ink(Works.MUD_D, Works.SOIL)
	w.quad(Vector3(-0.55, WALL_H, -l * 0.5), Vector3(0.55, WALL_H, -l * 0.5), Vector3(0.55, WALL_H, l * 0.5), Vector3(-0.55, WALL_H, l * 0.5))
	w.ink(Works.MUD.lightened(0.04), Works.EARTH)
	for sz in [-1.0, 1.0]:
		w.panel(Vector3(-0.55 * sz, 0, sz * l * 0.5), Vector3(0.55 * sz, 0, sz * l * 0.5), WALL_H)
	for sx in [-1.0, 1.0]:
		var k := int(l / 1.9)
		for i in k:
			w.box(Vector3(sx * 0.42, WALL_H - 0.02, -l * 0.5 + (i + 0.5) * l / k), Vector3(0.24, 0.42, 1.25), Basis(), 0.92)
	return Works.alone(self, w.mesh(), Transform3D(Basis(), Vector3(x, 0, (za + zb) * 0.5)))


func _road() -> void:
	var g: Vector2 = ROAD.gate
	for x in [ROAD.x0, ROAD.x1]:
		# 문 옆의 한 토막은 따로 세워 불탈 때 무너지게 한다
		_wall_seg(x, ROAD.z0, g.x - 9.0)
		_wall_seg(x, g.y + 9.0, ROAD.z1)
		if x == ROAD.x0:
			_by_gate.append(_wall_seg(x, g.x - 9.0, g.x))
			_by_gate.append(_wall_seg(x, g.y, g.y + 9.0))
		else:
			_wall_seg(x, g.x - 9.0, g.y + 9.0)
	# 문: 통나무 기둥 둘과 들보, 그 위 망보는 자리
	var w := Works.new()
	w.ink(Works.LOG, Works.BARK)
	for z in [g.x, g.y]:
		for sx in [-0.7, 0.7]:
			w.pole(Vector3(ROAD.x0 + sx, -0.1, z), Vector3(ROAD.x0 + sx * 0.8, 5.0, z), 0.27, 0.22, 9)
		w.ink(Works.CORD, Works.ROPE)
		for sx in [-0.7, 0.7]:
			w.pole(Vector3(ROAD.x0 + sx * 0.82, 4.35, z), Vector3(ROAD.x0 + sx * 0.82, 4.75, z), 0.29, 0.29, 9)
		w.ink(Works.LOG, Works.BARK)
	for sx in [-0.62, 0.62]:
		w.pole(Vector3(ROAD.x0 + sx, 4.55, g.x - 0.9), Vector3(ROAD.x0 + sx, 4.6, g.y + 0.9), 0.20, 0.18, 8)
	w.ink(Works.SAWN.darkened(0.14), Works.BOARDS)
	w.box(Vector3(ROAD.x0, 4.74, (g.x + g.y) * 0.5), Vector3(1.9, 0.10, g.y - g.x + 1.6))
	for sx in [-1.0, 1.0]:
		w.ink(Works.REEDY.darkened(0.12), Works.WICKER)
		var a0 := Vector3(ROAD.x0 + sx * 0.92, 4.84, g.y + 0.7 if sx > 0.0 else g.x - 0.7)
		var a1 := Vector3(ROAD.x0 + sx * 0.92, 4.84, g.x - 0.7 if sx > 0.0 else g.y + 0.7)
		w.panel(a0, a1, 0.8)
		w.ink(Works.LOG_D, Works.WOOD)
		w.beam(a0 + Vector3(0, 0.82, 0), a1 + Vector3(0, 0.82, 0), 0.10, 0.09)
	w.place(self)
	# 벽 위의 작은 깃발
	var pts := []
	var z2: float = ROAD.z0 + 3.0
	while z2 < ROAD.z1:
		if z2 < g.x - 0.5 or z2 > g.y + 0.5:
			pts.append(Vector3(ROAD.x0, WALL_H - 0.4, z2))
		z2 += 7.5
	pts.append(Vector3(ROAD.x0, 4.5, g.x + 0.3))
	pts.append(Vector3(ROAD.x0, 4.5, g.y - 0.3))
	field.make_flags(pts, Color("#24211f"), 3.4)
	# 다져진 길바닥
	var fl := MeshInstance3D.new()
	var fm := PlaneMesh.new()
	fm.size = Vector2(ROAD.x1 - ROAD.x0, ROAD.z1 - ROAD.z0)
	fl.mesh = fm
	fl.material_override = field.toon(Color("#a08a68"))
	fl.position = Vector3((ROAD.x0 + ROAD.x1) * 0.5, 0.03, (ROAD.z0 + ROAD.z1) * 0.5)
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fl)
	folk = People.new()
	add_child(folk, false, Node.INTERNAL_MODE_BACK)
	folk.setup(field, Transform3D.IDENTITY, 207)
	folk.busy = true
	for i in CARTS:
		var c := _cart()
		add_child(c)
		carts.append(c)
		var two := []
		for k in 2:
			var d := folk.put(Folk.MAN, "pull" if k == 0 else "push", Folk.BARE, 0.0, 0.0, PI)
			d.yaw = PI
			two.append(d)
		_pull.append(two)
	_place_carts(0.0, 0.0)


## 군량 수레(앞은 북쪽). 끄는 사람은 끌채 사이에, 미는 사람은 뒤에 선다
func _cart() -> Node3D:
	var c := Node3D.new()
	Works.alone(c, Camp.piece("cart_go"), Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 0.6)))
	return c


## 수레는 나루에서 진으로(북쪽으로) 줄지어 간다
func _place_carts(t: float, delta: float) -> void:
	var l: float = ROAD.z1 - ROAD.z0 - 4.0
	for i in carts.size():
		var s := fposmod(t * CART_V + float(i) * l / CARTS, l)
		var c: Node3D = carts[i]
		c.position = Vector3((ROAD.x0 + ROAD.x1) * 0.5 + sin(float(i) * 2.1) * 0.7, 0.02 + absf(sin(t * 6.0 + i)) * 0.03, ROAD.z1 - 2.0 - s)
		for k in 2:
			var d: Dictionary = _pull[i][k]
			d.at = Vector3(c.position.x + 0.05 * (i % 3 - 1), 0.02, c.position.z + (-1.92 if k == 0 else 2.46))
			d.ph = fposmod(float(d.ph) + CART_V * delta / Folk.stride(d.a, Folk.MAN), 1.0)


## 문을 빼앗겼다: 수레꾼들은 수레를 버리고 길을 따라 양쪽으로 달아난다(불이 번지기 전에)
func scatter() -> void:
	if _stop:
		return
	_stop = true
	var mid: float = (ROAD.gate.x + ROAD.gate.y) * 0.5
	for i in _pull.size():
		for k in 2:
			var d: Dictionary = _pull[i][k]
			var p: Vector3 = d.at
			var up := p.z < mid
			var x: float = lerpf(ROAD.x0, ROAD.x1, 0.17 if (i + k) % 2 == 0 else 0.83)
			folk.send(d, [Vector2(x, p.z + (-2.2 if up else 2.2)), Vector2(x, ROAD.z0 + 1.5 if up else ROAD.z1 - 1.5)], 4.4 + 0.5 * k + 0.13 * i, "gone", "idle", 0.12 * i + 0.3 * k, true)


func _process(delta: float) -> void:
	if not burnt and not _stop:
		_t += delta
		_place_carts(_t, delta)
	if _bow >= 0.0 and _bow < 1.0:
		_bow = minf(1.0, _bow + delta * 0.72)
		_pose_watch(smoothstep(0.0, 1.0, _bow))


## 군량길이 불탄다: 문 옆 벽이 무너지고, 불길이 수레를 타고 양쪽으로 번진다
func burn(fx) -> void:
	if burnt:
		return
	burnt = true
	folk.list.clear()
	var mid: float = (ROAD.gate.x + ROAD.gate.y) * 0.5
	var x: float = (ROAD.x0 + ROAD.x1) * 0.5
	for w in _by_gate:
		var tw := create_tween()
		tw.tween_property(w, "rotation:z", 0.75 * (1.0 if w == _by_gate[0] else 0.85), 0.9).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(w, "position:y", -0.9, 0.9)
	fx.dust(Vector3(ROAD.x0, 0.0, mid), 7.0, 40, 2.6)
	var zs := []
	var z: float = mid
	while z > float(ROAD.z0) + 3.0:
		zs.append(z)
		z -= 7.0
	z = mid + 7.0
	while z < float(ROAD.z1) - 2.0:
		zs.append(z)
		z += 7.0
	for q in zs:
		var wait: float = absf(float(q) - mid) / 30.0          # 화면이 느려져도 불은 제 빠르기로 번진다
		get_tree().create_timer(0.1 + wait, false, false, true).timeout.connect(func() -> void:
			if is_inside_tree():
				fx.fire(Vector3(x, 0.4, q), 2.8, 70.0)
				fx.dust(Vector3(x, 0.0, q), 3.0, 8, 1.6))
	var black := Works.charred()
	for c in carts:
		var wait2: float = absf(c.position.z - mid) / 30.0
		get_tree().create_timer(0.5 + wait2, false, false, true).timeout.connect(func() -> void:
			if is_inside_tree():
				for m in c.get_children():
					(m as MeshInstance3D).material_override = black
				c.rotation.z = randf_range(-0.35, 0.35))


## 적 진이 불탄다: 막사마다 차례로
func burn_camp(fx) -> void:
	var at: Array = field.foe_camp.tents if field.foe_camp != null else []
	for k in mini(at.size(), 8):
		var p: Vector3 = at[k] + Vector3(0, 1.0, 0)
		get_tree().create_timer(0.3 * k, false).timeout.connect(func() -> void:
			if is_inside_tree():
				fx.fire(p, 2.2, 60.0))


## 싸움이 시작될 때 이미 타고 있는 것: 강의 배와 움막
func light(fx) -> void:
	for q in [[-31.0, 1.2, 21.5], [-17.0, 0.5, 21.8], [-3.0, 1.3, 21.2], [11.0, 0.7, 21.8], [25.0, 0.9, 21.4]]:
		fx.fire(Vector3(q[0], q[1], q[2]), 1.5, 900.0)
	for x in [-34.0, -24.0, 19.0, 29.0]:
		fx.fire(Vector3(x, 0.5, 15.6), 1.0, 900.0)


# ---------- 제후의 진 ----------
## 흙벽 위에 나와 구경하는 군사들. 싸움이 끝나면 모두 무릎을 꿇는다
func _forts() -> void:
	for L in LORDS:
		var z: float = L[1]
		var col := Color(String(L[0]))
		# 다진 흙으로 높인 대: 앞은 비스듬하고, 가장자리에 여장을 둘렀다
		var w := Works.new()
		w.ink(Works.MUD.darkened(0.04), Works.EARTH)
		var hz := 9.5
		var front := -67.5
		w.quad(Vector3(front, 4.2, z + hz), Vector3(front, 4.2, z - hz), Vector3(front + 1.0, 0, z - hz - 0.8), Vector3(front + 1.0, 0, z + hz + 0.8), Vector2(0, -4.2))
		w.quad(Vector3(-84.0, 4.2, z + hz), Vector3(front, 4.2, z + hz), Vector3(front + 1.0, 0, z + hz + 0.8), Vector3(-84.0, 0, z + hz + 0.8), Vector2(0, -4.2))
		w.quad(Vector3(front, 4.2, z - hz), Vector3(-84.0, 4.2, z - hz), Vector3(-84.0, 0, z - hz - 0.8), Vector3(front + 1.0, 0, z - hz - 0.8), Vector2(0, -4.2))
		w.ink(Works.MUD_D.lightened(0.06), Works.SOIL)
		w.quad(Vector3(-84.0, 4.2, z - hz), Vector3(front, 4.2, z - hz), Vector3(front, 4.2, z + hz), Vector3(-84.0, 4.2, z + hz))
		w.ink(Works.MUD, Works.EARTH)
		for i in 11:
			w.box(Vector3(front - 0.25, 4.18, z - hz + 0.9 + i * 1.73), Vector3(0.45, 0.62, 1.15), Basis(), 0.92)
		w.box(Vector3(front - 0.25, 4.18, z), Vector3(0.42, 0.30, 19.0), Basis(), 0.96)
		w.place(self)
		var y = Camp.new(self, col, Transform3D(Basis(), Vector3(0, 0, z)), func(_x: float, _z: float) -> float: return 4.2)
		y.house("officer", -79.5, 0.0, PI * 0.5, 0.96)
		y.house("tent0", -78.8, -6.4, PI * 0.5, 0.95)
		y.house("tent1", -78.8, 6.4, PI * 0.5, 0.95)
		y.put("rack", -74.2, 3.2, PI * 0.5)
		y.put("drum", -73.0, -3.4, PI * 0.5, 0.9, false)
		y.raise()
		var pts := []
		for k in 7:
			pts.append(Vector3(-69.6 - (k % 2) * 1.5, 4.2, z - 8.4 + k * 2.8))
		field.make_flags(pts, col, 5.4, Banner.PLAIN)
		_watchers(z, col)
	_pose_watch(0.0)


## 병사의 몸에 백성의 동작 그림을 물려 쓴다: 서서 보다가(idle) 무릎을 꿇고 엎드린다(kneel)
func _watchers(z: float, col: Color) -> void:
	var at := []
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(z) * 10.0) + 3
	for i in 30:
		at.append(Vector3(-69.3 - float(i / 15) * 1.7 + rng.randf_range(-0.25, 0.25), 4.2, z - 8.6 + (i % 15) * 1.22 + rng.randf_range(-0.3, 0.3)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = Mannequin.crowd_mesh(0, true)
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.35 * sin(float(i) * 2.4)), at[i]))
	var m: ShaderMaterial = Mannequin.crowd_material(0)
	var a := Folk.anim()
	var idle: Vector4 = a.clips["idle"]
	var kneel: Vector4 = a.clips["kneel"]
	m.set_shader_parameter("anim_tex", a.tex)
	var clip := PackedVector4Array()
	var clip2 := PackedVector4Array()
	for k in 8:
		clip.append(Vector4(kneel.x, kneel.y, kneel.z, 2.0) if k == 5 else         # 5 = 무기를 버리는 동작(soldier.gdshader)
			 Vector4(idle.x, idle.y, idle.z, 0.0))
		clip2.append(Vector4(1, 0, 0, 0))
	m.set_shader_parameter("clip", clip)
	m.set_shader_parameter("clip2", clip2)
	m.set_shader_parameter("han_col", col)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	add_child(mi)
	_watch.append(mm)


func _pose_watch(k: float) -> void:
	for mm in _watch:
		for i in mm.instance_count:
			var late := clampf(k * 1.5 - 0.5 * float((i * 7) % 15) / 15.0, 0.0, 1.0)
			mm.set_instance_custom_data(i, Color(5 if late > 0.0 else 0, late, fposmod(0.21 + i * 0.618, 1.0), 0))


func bow() -> void:
	if _bow < 0.0:
		_bow = 0.0


# ---------- 거록성 ----------
## 공성전과 같은 성을 먼 북쪽에 세운다: 에워싸인 조나라의 거록
func _city() -> void:
	field._build_city_wall(Transform3D(Basis(), Vector3(0, 0, field.WALL_Z - 64.0)), Game.ZHAO, "鉅鹿", {"men": 40})
