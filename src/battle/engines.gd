extends Node3D
## 성을 치는 것: 성벽으로 다가가는 운제(높은 사다리 수레), 줄을 당겨 돌을 던지는 발석거, 문을 칠 때를 기다리는 충차와 그것을 부리는 사람들.
## 싸움이 벌어지는 자리(x ±62) 바깥 양옆에만 서고, 싸움의 셈에는 들어가지 않는다.
## 치는 싸움에서는 우리 진영의 앞줄 곁에서 떠난다(12/30 운영자: "공성병기들이 적진에 있는것은 맞지 않아").
## 운제는 성을 치는 쪽으로 전세가 기운 만큼 다가간다(물러나지는 않는다). 근거와 그때의 모습인지 모르는 것은 history.md 29절.
## 틀 = 치는 성의 문(rampart.gd와 같음): 원점은 성문 앞면, +z가 성 밖. 병기의 앞은 저마다 +z라 돌려 세운다.

const Works := preload("res://src/render/works.gd")
const Rampart := preload("res://src/battle/rampart.gd")
const People := preload("res://src/battle/people.gd")
const Folk := preload("res://src/render/folk.gd")

const PIV := Vector3(0, 4.05, 0)                             # 발석거의 굴대
const ARM := Vector3(0, -0.5174, -0.8557)                    # 잰 자세에서 긴 팔이 뻗은 쪽
const SWING := 2.62                                          # 팔이 도는 폭(라디안)
const REST := [9.0, 13.5]                                    # 다시 던지기까지(초)

var field
var fx = null
var folk: People
var frame := Transform3D.IDENTITY
var _cars := []                # 운제 [{x, from, to, men}]
var _car_mm: MultiMesh
var _guns := []                # 발석거 [{at 틀 속의 자리, t 다음에 던질 때까지, u 팔(0 잰 자세 … 1), aim, stone, men}]
var _arm_mm: MultiMesh
var _rope_mm: MultiMesh
var _k := 0.0
var _goal := 0.0
var _rng := RandomNumberGenerator.new()
var _wall_top := 8.0


## 병기가 설 자리(나무와 바위가 비켜 설 곳): [Rect2(x, z, 너비, 깊이)…]
static func plots(lay: String, sides: Array) -> Array:
	var z := Vector2(-86.0, 12.0) if lay == "siege" else Vector2(-66.0, 34.0)
	return sides.map(func(s: float) -> Rect2: return Rect2(63.0 if s > 0.0 else -84.0, z.x, 21.0, z.y - z.x))


## sides = 쓸 수 있는 쪽(싸움터의 x: 1.0 오른쪽 · -1.0 왼쪽), near = 성벽까지 갈 수 있나(해자가 있으면 못 간다)
func build(f, at: Transform3D, team: Color, lay: String, sides: Array, near: bool, sd: int) -> void:
	field = f
	frame = at
	_rng.seed = sd
	folk = People.new()
	add_child(folk, false, Node.INTERNAL_MODE_BACK)
	folk.setup(f, at, sd)
	folk.busy = true
	var siege := lay == "siege"
	var cars := []
	var guns := []
	var rams := []
	for s in sides:
		var x: float = s * (1.0 if siege else -1.0)          # 지키는 싸움의 틀은 돌아서 있다
		for i in 2:
			var from := (77.0 + 3.5 * i) if siege else (86.0 + 4.0 * i)
			_cars.append({"x": x * (69.6 + 8.6 * i), "from": from, "to": (5.0 if near else 14.5) if siege else 34.0, "men": []})
		guns.append(Vector3(x * 67.4, 0, 87.5 if siege else 76.0))
		if s > 0.0 or sides.size() == 1:
			guns.append(Vector3(x * 76.0, 0, 90.0 if siege else 78.0))
		rams.append(_spot(x * (66.0 if siege else 66.6), 79.0 if siege else 62.0))
	for c in _cars:
		cars.append(Transform3D.IDENTITY)
		for q in [Vector2(-1.75, 1.2), Vector2(1.75, 1.3), Vector2(-0.55, 3.55), Vector2(0.6, 3.6)]:
			c.men.append([folk.put(Folk.MAN, "idle", Folk.BARE, c.x + q.x, c.from + q.y, PI), q])
	_car_mm = Works.many(self, Rampart.piece("ladder"), cars, team, 5).multimesh
	Works.many(self, Rampart.piece("ram"), rams, team, 6)
	for t in rams:
		var p: Vector3 = frame.affine_inverse() * (t as Transform3D).origin
		folk.put(Folk.MAN, "talk", Folk.BARE, p.x + 2.2, p.z + 1.6, Vector2(p.x + 3.0, p.z + 0.4))
		folk.put(Folk.MAN, "talk", Folk.BARE, p.x + 3.0, p.z + 0.5, Vector2(p.x + 2.2, p.z + 1.6))
	var stand := []
	var blank := []
	for g in guns:
		stand.append(_spot(g.x, g.z))
		blank.append(Transform3D.IDENTITY)
		var men := []
		for i in 4:
			men.append(folk.put(Folk.MAN, "idle", Folk.BARE, g.x + (i - 1.5) * 0.72, g.z - 3.25 - 0.45 * (i % 2), 0.0))
		folk.put(Folk.MAN, "load", Folk.BARE, g.x + 1.5, g.z + 1.3, Vector2(g.x + 1.7, g.z + 2.6))
		var stone := Works.alone(self, Rampart.piece("stone"))
		_guns.append({"at": g, "t": _rng.randf_range(2.0, REST[0]), "u": 0.0, "go": false, "men": men, "stone": stone, "fly": -1.0, "a": Vector3.ZERO, "b": Vector3.ZERO, "sec": 1.0})
	Works.many(self, Rampart.piece("thrower"), stand, team, 7)
	_arm_mm = Works.many(self, Rampart.piece("arm"), blank, team, 8).multimesh
	_rope_mm = Works.many(self, Rampart.piece("pulls"), blank, team, 9).multimesh
	for m in [_car_mm, _arm_mm, _rope_mm]:
		m.custom_aabb = AABB(Vector3(-110, -2, -110), Vector3(220, 40, 220))
	_place_cars(0.0)
	for i in _guns.size():
		_pose(i)


## 틀 속의 자리에 성벽을 바라보고 선다
func _spot(x: float, z: float, s := 1.0) -> Transform3D:
	var t := frame * Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * s), Vector3(x, 0, z))
	t.origin.y = field.ground_at(t.origin.x, t.origin.z)
	return t


## 싸움이 흐른 초와, 성을 치는 쪽으로 기운 전세(-100~100)
func advance(sec: float, tide: float) -> void:
	_goal = maxf(_goal, clampf(0.10 + sec * 0.0011 + maxf(0.0, tide) * 0.0085, 0.0, 1.0))


func _process(delta: float) -> void:
	if _goal > _k + 0.004 or (_k > 0.0 and _k < _goal):
		_k = move_toward(_k, _goal, delta * 0.021)
		_place_cars(delta)
	elif not _cars.is_empty() and _cars[0].has("go"):
		for c in _cars:
			c.erase("go")
			for m in c.men:
				m[0].a = "idle"
	for i in _guns.size():
		_fire_tick(i, delta)


func _place_cars(delta: float) -> void:
	for i in _cars.size():
		var c: Dictionary = _cars[i]
		c.go = true
		var z: float = lerpf(c.from, c.to, _k)
		_car_mm.set_instance_transform(i, _spot(c.x, z, 0.88))
		for m in c.men:
			var d: Dictionary = m[0]
			var q: Vector2 = m[1]
			var p := frame * Vector3(c.x + q.x, 0, z + q.y)
			p.y = field.ground_at(p.x, p.z)
			d.at = p
			d.a = "push" if delta > 0.0 else "idle"
			d.ph = fposmod(float(d.ph) + absf(c.from - c.to) * 0.021 * delta / Folk.stride("push", Folk.MAN), 1.0)


# ---------- 발석거 ----------
func _fire_tick(i: int, delta: float) -> void:
	var g: Dictionary = _guns[i]
	g.t -= delta
	if g.fly >= 0.0:
		g.fly += delta / float(g.sec)
		var u: float = minf(g.fly, 1.0)
		var a: Vector3 = g.a
		var b: Vector3 = g.b
		var s: MeshInstance3D = g.stone
		s.position = a.lerp(b, u) + Vector3(0, float(g.sec) * 4.4 * u * (1.0 - u) * 1.6, 0)
		s.rotation = Vector3(u * 11.0, 0.7, u * 5.0)
		if u >= 1.0:
			g.fly = -1.0
			s.visible = false
			if fx != null:
				fx.dust(b, 1.8, 16, 2.0)
				Game.sfx("fall", -19.0, 0.55)
	if g.go:
		var was: float = g.u
		g.u = minf(1.0, was + delta / 0.46)
		if was < 0.84 and g.u >= 0.84:
			_loose(i)
		if g.u >= 1.0:
			g.go = false
			g.t = _rng.randf_range(REST[0], REST[1])
			for m in g.men:
				m.a = "idle"
		_pose(i)
	elif g.u > 0.0:
		g.u = maxf(0.0, g.u - delta / 3.2)
		if g.u <= 0.0:
			g.stone.visible = true
		_pose(i)
	elif g.t <= 0.0:
		g.go = true
		for m in g.men:
			m.a = "bow"
	elif g.t < 1.3 and g.men[0].a == "idle":
		for m in g.men:
			m.a = "cheer"          # 줄을 높이 잡는다


## 팔과 줄과 돌의 자리
func _pose(i: int) -> void:
	var g: Dictionary = _guns[i]
	var t := _spot(g.at.x, g.at.z)
	var u: float = g.u
	var b := Basis(Vector3.RIGHT, SWING * (u * u if g.go else smoothstep(0.0, 1.0, u)))
	_arm_mm.set_instance_transform(i, t * Transform3D(b, PIV))
	# 줄: 짧은 팔의 끝에서 당기는 사람들의 손까지
	var a := t * (PIV + b * (-ARM * 1.85))
	var e := t * Vector3(0, lerpf(1.75, 0.75, u), 3.35)
	var x := t.basis.x
	_rope_mm.set_instance_transform(i, Transform3D(Basis(x, a - e, x.cross(a - e).normalized()), a))
	if g.fly < 0.0 and g.stone.visible:
		g.stone.position = t * (PIV + b * (ARM * 4.5)) + Vector3(0, -0.80, 0)


## 돌이 주머니를 떠난다: 성벽의 낯이나 성가퀴로
func _loose(i: int) -> void:
	var g: Dictionary = _guns[i]
	g.a = g.stone.position
	var x: float = g.at.x + _rng.randf_range(-7.0, 7.0)
	var y := _rng.randf_range(4.6, _wall_top + 1.6)
	g.b = frame * Vector3(x, y, 1.35 * (1.0 - minf(y, 9.0) / 9.0) + 0.25)
	g.sec = g.a.distance_to(g.b) / 24.0 + 0.6
	g.fly = 0.0
