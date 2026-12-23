extends SceneTree
## 병사 무리(GPU 스킨) 시험: 종류마다 동작 7을 한 줄씩 세워 찍는다(그래픽 확인용).
## 실행: xvfb-run godot --path . --resolution 960x540 --script tests/visual/crowd_view.gd -- --out 폴더 [--kinds 3,4]
## 찍는 것: 동작 순서(서기·걷기·공격·맞음·쓰러짐·달아남·날아감)를 앞(a)·옆(b)에서, 시간값을 바꿔 두 번(1·2)
const M = preload("res://src/render/mannequin.gd")

var frames := 0
var out := "user://"
var cam: Camera3D
var shots := []
var mms: Array[MultiMesh] = []
var set_k := -1
var kinds: Array = [0, 1, 2]
const TIMES := [
	[0.0, 0.25, 0.62, 0.5, 1.0, 0.3, 0.5],
	[0.0, 0.75, 0.3, 0.9, 0.45, 0.8, 0.25],
]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out":
			out = args[i + 1]
		if args[i] == "--kinds":
			kinds = Array(args[i + 1].split(",")).map(func(x): return int(x))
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
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 34)
	floor_mi.mesh = pm
	root3.add_child(floor_mi)
	var b := M.crowd_anim()
	print("rows ", b["rows"], " stride ", b["stride"])
	print("clips ", b["clips"])
	print("cycle rate at 2.3: ", M.crowd_cycle_rate(2.3), " at 4.2: ", M.crowd_cycle_rate(4.2), " at 4.9: ", M.crowd_cycle_rate(4.9))
	for kk in kinds.size() * 2:
		var k: int = kinds[kk % kinds.size()]
		var am := M.crowd_mesh(k, kk >= kinds.size())
		print("kind ", k, " far " if kk >= kinds.size() else " near ", " verts ", am.surface_get_array_len(0), " tris ", am.surface_get_array_index_len(0) / 3)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = am
		mm.instance_count = 7
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var mat := M.crowd_material(k)
		mat.set_shader_parameter("han_col", Color("#B3261E"))
		mat.set_shader_parameter("zhao_col", Color("#E8E2D6"))
		mi.material_override = mat
		root3.add_child(mi)
		mms.append(mm)
	_place(0)
	cam = Camera3D.new()
	cam.fov = 40
	root3.add_child(cam)
	if OS.get_cmdline_user_args().has("--lod"):
		# 먼 모델 줄만 가까이에서
		var z := 2.6 - kinds.size() * 2.6
		shots = [["lod_a", Vector3(-6.0, 1.8, z + 5.0), Vector3(-6.0, 1.0, z), 0], ["lod_b", Vector3(-3.0, 9.0, z + 7.0), Vector3(-3.0, 0.5, z - 4.0), 0]]
		for k in kinds.size():
			mms[k].visible_instance_count = 0
		return
	if kinds != [0, 1, 2]:
		shots = [["1a", Vector3(0, 3.6, 13.0), Vector3(0, 1.1, 0), 0], ["1b", Vector3(-9.0, 2.2, 8.5), Vector3(-5.5, 1.2, 1.5), 0],
			["2a", Vector3(0, 3.6, 13.0), Vector3(0, 1.1, 0), 1], ["2b", Vector3(-2.0, 2.0, 7.0), Vector3(-3.0, 1.2, 1.0), 1],
			["side", Vector3(-15.0, 2.0, 1.4), Vector3(-9.0, 1.2, 1.0), 0]]
		return
	shots = [["1a", Vector3(0, 3.2, 11.5), Vector3(0, 0.9, 0), 0], ["1b", Vector3(-11.0, 2.5, 3.0), Vector3(-1.0, 0.9, 0), 0],
		["1c", Vector3(-5.2, 1.6, 4.2), Vector3(-5.2, 1.0, 0), 0],
		["2a", Vector3(0, 3.2, 11.5), Vector3(0, 0.9, 0), 1], ["2b", Vector3(-11.0, 2.5, 3.0), Vector3(-1.0, 0.9, 0), 1],
		["far", Vector3(0, 9.0, 16.0), Vector3(0, 0.5, -4.0), 0], ["face", Vector3(-8.2, 1.75, 4.4), Vector3(-9.0, 1.5, 2.6), 0],
		["side0", Vector3(-12.5, 1.4, 1.6), Vector3(-9.0, 1.0, 1.3), 0]]


## 줄(z) = 종류, 칸(x) = 동작. 홀수 칸은 조군(흰옷)
func _place(set_i: int) -> void:
	set_k = set_i
	for k in mms.size():
		var mm := mms[k]
		for a in 7:
			var x := -9.0 + a * 3.0
			var z := 2.6 - k * 2.6
			var y := 1.2 if a == 6 else 0.0
			mm.set_instance_transform(a, Transform3D(Basis(Vector3.UP, 0.5), Vector3(x, y, z)))
			var flash := 0.6 if a == 3 else 0.0
			mm.set_instance_custom_data(a, Color(float(a), TIMES[set_i][a], 0.37 * a, float(a % 2) + flash))


func _process(_d: float) -> bool:
	frames += 1
	var k := frames / 8
	if k < shots.size():
		var s: Array = shots[k]
		if int(s[3]) != set_k:
			_place(int(s[3]))
		cam.look_at_from_position(s[1], s[2])
		if frames % 8 == 7:
			var img := get_root().get_texture().get_image()
			img.save_png(out.path_join("crowd_%s.png" % s[0]))
		return false
	M.clear()
	return true
