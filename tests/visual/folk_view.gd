extends SceneTree
## 백성을 싸움터와 같은 빛 · 먹 후처리로 찍는다(그래픽 확인용).
## 실행: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 --script tests/visual/folk_view.gd -- --out 파일.png --who "0:idle:0,1:hold:2,2:walk:1,3:run:0"
##        사람 하나 = 갈래(0 남정네 · 1 아낙 · 2 노인 · 3 아이):동작:들고 가는 것[:무작위 0~1[:때 0~1]]   [--gap 1.6] [--cam x,y,z,tx,ty,tz] [--turn 도] [--far 1] [--rows N]
const Folk = preload("res://src/render/folk.gd")

var out := "user://folk.png"
var who: Array = []
var gap := 1.6
var view: Array = []
var turn := 0.0
var far := false
var rows := 1
var frames := 0
var cam: Camera3D


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size() - 1:
		match a[i]:
			"--out":
				out = a[i + 1]
			"--who":
				who = Array(a[i + 1].split(","))
			"--gap":
				gap = float(a[i + 1])
			"--cam":
				view = Array(a[i + 1].split(",")).map(func(x): return float(x))
			"--turn":
				turn = deg_to_rad(float(a[i + 1]))
			"--far":
				far = a[i + 1] == "1"
			"--rows":
				rows = int(a[i + 1])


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
	e.background_color = Color(0.937, 0.902, 0.824)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.92, 0.885, 0.85)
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
	sun.light_energy = 1.36
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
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
	cam.fov = 40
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
	var t0 := Time.get_ticks_usec()
	var an: Dictionary = Folk.anim()
	print("동작 %d가지 · %d줄 · %.0fms · 걸음 %s" % [Folk.MOVES.size(), an["rows"], (Time.get_ticks_usec() - t0) / 1000.0, an["stride"]])
	for k in 4:
		t0 = Time.get_ticks_usec()
		var m: ArrayMesh = Folk.mesh(k, false)
		var m2: ArrayMesh = Folk.mesh(k, true)
		print("갈래 %d 삼각형 %d / 먼 것 %d · %.0fms" % [k, m.surface_get_array_index_len(0) / 3, m2.surface_get_array_index_len(0) / 3, (Time.get_ticks_usec() - t0) / 1000.0])
	var n := who.size()
	var per := ceili(float(n) / rows)
	for i in n:
		var q := String(who[i]).split(":")
		var kind := int(q[0])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = Folk.mesh(kind, far)
		mm.instance_count = 1
		var col := i % per
		var row := i / per
		mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, turn), Vector3((col - (per - 1) * 0.5) * gap, 0, -row * 2.4)))
		mm.set_instance_custom_data(0, Color(Folk.act(q[1]), float(q[4]) if q.size() > 4 else 0.12, float(q[3]) if q.size() > 3 else fposmod(0.13 + i * 0.618, 1.0), float(q[2])))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = Folk.material(kind)
		root3.add_child(mi)
	if view.size() == 6:
		cam.look_at_from_position(Vector3(view[0], view[1], view[2]), Vector3(view[3], view[4], view[5]))
	else:
		cam.look_at_from_position(Vector3(0.0, 1.7, 1.6 + gap * per * 0.80), Vector3(0, 0.92, 0))
