extends SceneTree
## 사람 인형 하나를 앞·옆에서 찍는 시험(그래픽 확인용).
## 실행: xvfb-run godot --path . --resolution 960x540 --script tests/visual/doll_view.gd -- --out 폴더 [--pose guard|zero]
const Doll = preload("res://src/hero/doll.gd")

var frames := 0
var out := "user://"
var cam: Camera3D
var shots := []

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var pose_name := "zero"
	for i in args.size():
		if args[i] == "--out":
			out = args[i + 1]
		if args[i] == "--pose":
			pose_name = args[i + 1]
	var root3 := Node3D.new()
	get_root().add_child(root3)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.93, 0.9, 0.84)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.82, 0.78)
	e.ambient_light_energy = 0.6
	env.environment = e
	root3.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	root3.add_child(sun)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(8, 8)
	floor.mesh = pm
	root3.add_child(floor)
	var d := Doll.new()
	root3.add_child(d)
	d.build({"cloth": Color("#B3261E"), "armor": Color(0.09, 0.08, 0.07), "trim": Color("#C9A227"), "cape": Color("#B3261E"), "cap": true, "weapon": "sword"})
	var pose := {}
	if pose_name == "guard":
		pose = {"hips": Vector3(0.0, -0.3, 0.0), "hips_y": -0.06, "torso": Vector3(0.06, 0.18, 0.0), "head": Vector3(0.0, 0.12, 0.0),
			"arm_r": Vector3(-0.9, 0.0, -0.25), "elbow_r": Vector3(-0.9, 0.0, 0.0), "wrist_r": Vector3(-0.6, 0.0, 0.0),
			"arm_l": Vector3(-0.3, 0.0, 0.25), "elbow_l": Vector3(-0.8, 0.0, 0.0),
			"leg_r": Vector3(-0.35, 0.0, -0.1), "knee_r": Vector3(0.4, 0.0, 0.0), "leg_l": Vector3(0.25, 0.0, 0.1), "knee_l": Vector3(0.3, 0.0, 0.0)}
	d.apply(pose, 0.0, 0.0)
	cam = Camera3D.new()
	cam.fov = 35
	root3.add_child(cam)
	shots = [["front", Vector3(0, 1.2, 4.2), Vector3(0, 1.0, 0)], ["side", Vector3(4.2, 1.2, 0), Vector3(0, 1.0, 0)],
		["face", Vector3(0.25, 1.75, 1.3), Vector3(0, 1.68, 0)], ["back", Vector3(-1.5, 1.5, -3.5), Vector3(0, 1.0, 0)]]

func _process(_d: float) -> bool:
	frames += 1
	var k := frames / 6
	if k < shots.size():
		var s: Array = shots[k]
		cam.look_at_from_position(s[1], s[2])
		if frames % 6 == 5:
			var img := get_root().get_texture().get_image()
			img.save_png(out + "/doll_" + String(s[0]) + ".png")
		return false
	preload("res://src/render/mannequin.gd").clear()
	return true
