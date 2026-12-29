extends SceneTree
## 움직임 장: 움직임 하나를 여덟 칸으로 늘어놓아 윗줄(옛 움직임)과 아랫줄(지금)을 견준다.
## 실행: xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --resolution 1600x900 --script tests/visual/motion_view.gd -- --out 파일.png --what hanxin:l1 [--span 0,1] [--turn 55]
##   --what 사람:몸짓(hero.gd의 ACTIONS 이름) · 사람:stop(달리다 서기) · 사람:rest(쉬는 자세) · soldier:병종:동작(0 서기 … 6 날아감)
const M = preload("res://src/render/mannequin.gd")
const Doll = preload("res://src/hero/doll.gd")
var Hero = null            # 자동 로드(Game)를 쓰는 글이라 켜진 뒤에 읽는다
const Heroes = preload("res://src/hero/heroes.gd")
const Wardrobe = preload("res://src/render/wardrobe.gd")
const Vigor = preload("res://src/hero/vigor.gd")
const N := 8

var out := "/tmp/motion.png"
var what := "hanxin:l1"
var span := Vector2(0.0, 1.0)
var turn := 55.0
var frames := 0
var stage: Node3D
var jobs := []


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		match a[i]:
			"--out": out = a[i + 1]
			"--what": what = a[i + 1]
			"--turn": turn = float(a[i + 1])
			"--span":
				var p := a[i + 1].split(",")
				span = Vector2(float(p[0]), float(p[1]))


func _build() -> void:
	Hero = load("res://src/hero/hero.gd")
	stage = Node3D.new()
	get_root().add_child(stage)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.937, 0.902, 0.824)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.92, 0.885, 0.85)
	e.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = e
	stage.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.3
	sun.rotation_degrees = Vector3(-37.0, -20.0, 0.0)
	stage.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 7.4
	stage.add_child(cam)
	cam.look_at_from_position(Vector3(0, 0.9, 20.0), Vector3(0, 0.9, 0))
	var w := what.split(":")
	for row in 2:
		for c in N:
			var k := lerpf(span.x, span.y, float(c) / float(N - 1))
			var at := Vector3((c - (N - 1) * 0.5) * 1.62, 1.35 if row == 0 else -2.0, 0)
			if w[0] == "soldier":
				_soldier(int(w[1]), int(w[2]), k, at, row == 1)
			else:
				_doll(w[0], w[1], k, at, row == 1)


func _soldier(kind: int, anim: int, k: float, at: Vector3, new: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = M.crowd_mesh(kind, false)
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), at))
	mm.set_instance_custom_data(0, Color(anim, k, 0.37, 0.0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var mat: ShaderMaterial = M.crowd_material(kind).duplicate()
	mat.set_shader_parameter("lively", 1.0 if new else 0.0)
	mi.material_override = mat
	stage.add_child(mi)


func _doll(who: String, move: String, k: float, at: Vector3, new: bool) -> void:
	var l: Dictionary
	if Heroes.TABLE.has(who):
		l = Heroes.look(who)
	else:
		l = {"cloth": Color("#B3261E").darkened(0.12), "armor": Color(0.16, 0.13, 0.11), "trim": Color(0.55, 0.45, 0.25), "cape": Color("#24415f"), "cap": true, "weapon": "sword"}
		l.merge(Wardrobe.of(who), true)
	var d := Doll.new()
	stage.add_child(d)
	d.build(l)
	d.position = at
	d.rotation.y = deg_to_rad(turn)
	var ji: bool = l.weapon == "ji"
	var st: Dictionary = Hero.stance("ji" if ji else "sword")
	var acts: Dictionary = Hero.ACTIONS.duplicate()
	acts.merge(Heroes.moves(who), true)
	jobs.append({"d": d, "k": k, "new": new, "st": st, "act": acts.get(move, {}), "move": move, "at": at})


func _run(j: Dictionary) -> void:
	var d = j.d
	Vigor.on = j.new
	seed(5)
	var dt := 1.0 / 60.0
	var f := Vector3(sin(d.rotation.y), 0, cos(d.rotation.y))
	d.apply(j.st.guard, 0.0, 0.0)
	match j.move:
		"rest":
			for i in int(60 * (1.0 + j.k * 6.0)):
				d.vigor.at_ease = true
				d.apply(j.st.guard, 22.0, dt)
		"stop":
			# 달리다가 선다: 칸마다 선 뒤 0.1초씩
			var v := 6.6
			var dist := 0.0
			var ph := 0.0
			for i in 40 + int(j.k * 48):
				if i >= 40:
					v = lerpf(v, 0.0, 1.0 - exp(-12.0 * dt))
				dist += v * dt
				ph = fmod(ph + dt * (1.4 + v / 6.6 * 1.6), 1.0)
				d.position = j.at + f * dist
				d.apply(Hero.run_in(j.st, ph, v / 6.6), 22.0, dt)
			d.position = j.at
		_:
			for i in 30:
				d.apply(j.st.guard, 22.0, dt)
			var dur: float = j.act.dur
			var hit := false
			for i in int(round(j.k * dur * 60.0)) + 1:
				var u := clampf(i * dt / dur, 0.0, 1.0)
				var pose: Dictionary = Doll.act_pose(j.act, u, j.st.guard)
				if not hit and not j.act.hits.is_empty() and u >= float(j.act.hits[0][0]):
					hit = true
					d.vigor.bump(1.1 if j.act.get("heavy", false) else 0.55)
				if j.move == "hit" and i == 0:
					d.vigor.bump(-1.4)
				d.apply(pose, 40.0, dt)
	Vigor.on = true


func _process(_d: float) -> bool:
	frames += 1
	if frames == 1:
		_build()
	elif frames == 2:
		for j in jobs:
			_run(j)
	elif frames == 5:
		get_root().get_texture().get_image().save_png(out)
		M.clear()
		return true
	return false
