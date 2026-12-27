extends SceneTree
## 막사 · 성벽 · 살림살이를 싸움터와 같은 빛 · 먹 후처리로 찍는다(그래픽 확인용).
## 실행: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 --script tests/visual/works_view.gd -- --out 파일.png --set camp --pieces tent0,officer [--gap 8] [--cam x,y,z,tx,ty,tz] [--team "#B3261E"] [--turn 도] [--lamp 1] [--snow 1]
const Works = preload("res://src/render/works.gd")

var out := "user://works.png"
var sets := "camp"
var pieces: Array = ["tent0"]
var gap := 8.0
var view: Array = []
var team := Color("#B3261E")
var turn := 0.0
var lamp := 0.0
var snow := 0.0
var frames := 0
var cam: Camera3D


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size() - 1:
		match a[i]:
			"--out":
				out = a[i + 1]
			"--set":
				sets = a[i + 1]
			"--pieces":
				pieces = Array(a[i + 1].split(","))
			"--gap":
				gap = float(a[i + 1])
			"--cam":
				view = Array(a[i + 1].split(",")).map(func(x): return float(x))
			"--team":
				team = Color(a[i + 1])
			"--turn":
				turn = deg_to_rad(float(a[i + 1]))
			"--lamp":
				lamp = float(a[i + 1])
			"--snow":
				snow = float(a[i + 1])


func _process(_d: float) -> bool:
	frames += 1
	if frames == 1:
		_stage()
	elif frames == 5:
		get_root().get_texture().get_image().save_png(out)
		return true
	return false


func _stage() -> void:
	var root3 := Node3D.new()
	get_root().add_child(root3)
	get_root().screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.937, 0.902, 0.824) if lamp < 0.5 else Color(0.10, 0.12, 0.17)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.92, 0.885, 0.85) if lamp < 0.5 else Color(0.30, 0.36, 0.50)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.ssao_enabled = true
	e.ssao_radius = 1.6
	e.ssao_intensity = 2.2
	var we := WorldEnvironment.new()
	we.environment = e
	root3.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.94, 0.85)
	sun.light_energy = 1.36 if lamp < 0.5 else 0.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	sun.rotation_degrees = Vector3(-37.0, -68.0, 0.0)
	root3.add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(300, 300)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.66, 0.56, 0.42)
	fm.roughness = 1.0
	floor_mi.material_override = fm
	root3.add_child(floor_mi)
	cam = Camera3D.new()
	cam.fov = 52
	root3.add_child(cam)
	var post := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)
	post.mesh = qm
	var pmat := ShaderMaterial.new()
	pmat.shader = load("res://src/render/ink_post.gdshader")
	post.material_override = pmat
	post.extra_cull_margin = 16384.0
	post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cam.add_child(post)
	post.position = Vector3(0, 0, -1.0)
	Works.material().set_shader_parameter("lamp", lamp)
	Works.material().set_shader_parameter("snow", snow)
	var src: GDScript = load("res://src/battle/%s.gd" % sets)
	var n := pieces.size()
	for i in n:
		# "hut0+thatch0@2.1" = 한자리에 겹쳐 놓기(@ 뒤는 높이)
		for part in String(pieces[i]).split("+"):
			var q := part.split("@")
			var t0 := Time.get_ticks_usec()
			var m: ArrayMesh = src.piece(q[0])
			var ms := (Time.get_ticks_usec() - t0) / 1000.0
			Works.many(root3, m, [Transform3D(Basis(Vector3.UP, turn), Vector3((i - (n - 1) * 0.5) * gap, float(q[1]) if q.size() > 1 else 0.0, 0))], team, i + 1)
			print("%s 삼각형 %d · 꼭짓점 %d · %.1fms · %s" % [q[0], m.surface_get_array_index_len(0) / 3, m.surface_get_array_len(0), ms, m.get_aabb()])
	if view.size() == 6:
		cam.look_at_from_position(Vector3(view[0], view[1], view[2]), Vector3(view[3], view[4], view[5]))
	else:
		cam.look_at_from_position(Vector3(2.0, 3.6, 5.5 + gap * n * 0.75), Vector3(0, 1.4, 0))
