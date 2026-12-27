extends SceneTree
## 병사와 장수의 모습을 싸움터와 같은 빛 · 먹 후처리로 찍는다(그래픽 확인용).
## 실행: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 --script tests/visual/look_view.gd -- --out 폴더 [--views 이름,이름…] [--kinds 0,1,2,3,4] [--heroes hanxin,xiangyu] [--name 앞글자]
## 찍는 곳(--views): close 코앞 앞 · closeback 코앞 뒤 · play 싸움 때 카메라(뒤에서) · foe 마주 본 쪽 · mid 10m · far 40m · head 머리 · ride 기병 · hero 영웅 앞 · heroback 영웅 뒤 · herohead
const M = preload("res://src/render/mannequin.gd")
const Doll = preload("res://src/hero/doll.gd")
const Heroes = preload("res://src/hero/heroes.gd")
const Wardrobe = preload("res://src/render/wardrobe.gd")

var frames := 0
var out := "user://"
var tag := "look"
var cam: Camera3D
var kinds: Array = [0, 1, 3, 2]
var heroes: Array = ["hanxin", "xiangyu", "liubang", "fankuai"]
var views: Array = ["close", "closeback", "play", "mid"]
var root3: Node3D
var built := false
var anim_i := 0.0
var anim_t := 0.0
var lod := 1
var team := 0
var dolls := []
var pose_id := "guard"
var flashes: Array = []  # --flash 0,0.3,1 : 영웅마다 번쩍이는 세기(맞을 때의 모습)
var warm := 0            # 찍기 전에 흘려보내는 장 수(띠와 망토가 가라앉게)


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		match a[i]:
			"--out":
				out = a[i + 1]
			"--name":
				tag = a[i + 1]
			"--views":
				views = Array(a[i + 1].split(","))
			"--kinds":
				kinds = Array(a[i + 1].split(",")).map(func(x): return int(x))
			"--heroes":
				heroes = Array(a[i + 1].split(","))
			"--anim":
				anim_i = float(a[i + 1])
			"--t":
				anim_t = float(a[i + 1])
			"--lod":
				lod = int(a[i + 1])
			"--team":
				team = int(a[i + 1])
			"--pose":
				pose_id = a[i + 1]
			"--warm":
				warm = int(a[i + 1])
			"--flash":
				flashes = Array(a[i + 1].split(",")).map(func(x): return float(x))


func _stage() -> void:
	built = true
	root3 = Node3D.new()
	get_root().add_child(root3)
	get_root().screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	# 맑은 날의 빛(battlefield.gd와 같은 값)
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
	sun.directional_shadow_max_distance = 60.0
	sun.rotation_degrees = Vector3(-37.0, -68.0, 0.0)
	root3.add_child(sun)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(160, 160)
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
	var only_heroes := true
	for v in views:
		if not String(v).begins_with("hero"):
			only_heroes = false
	if not only_heroes:
		_crowd()
	var any_hero := false
	for v in views:
		if String(v).begins_with("hero"):
			any_hero = true
	if any_hero:
		_heroes()


## 종류마다 세 줄 다섯 칸: 종류 k의 부대는 x = (k 번째 - 가운데) × 6m, 앞(+Z)을 본다
func _crowd() -> void:
	for q in kinds.size():
		var k: int = kinds[q]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _mesh(k)
		mm.instance_count = 20
		var gap := 1.15 if k != M.K_CAV else 2.0
		for i in 20:
			var col := i % 5
			var row := i / 5
			var x := (q - (kinds.size() - 1) * 0.5) * 6.4 + (col - 2) * gap
			var z := -row * gap * 1.2
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, 0.0), Vector3(x, 0, z)))
			var rnd := fposmod(0.137 + i * 0.618034 + q * 0.23, 1.0)
			mm.set_instance_custom_data(i, Color(anim_i, anim_t, rnd, float(team)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = M.crowd_material(k)
		root3.add_child(mi)
	print("tris ", kinds.map(func(k): return _mesh(k).surface_get_array_index_len(0) / 3), " verts ", kinds.map(func(k): return _mesh(k).surface_get_array_len(0)))


func _mesh(k: int) -> ArrayMesh:
	return M.crowd_mesh(k, lod == 0)


func _look(id: String) -> Dictionary:
	if Heroes.TABLE.has(id):
		return Heroes.look(id)
	if id == "kid":
		return {"cloth": Color("#7d8c5a"), "armored": false, "robe": true, "cap": false, "head": "bun", "cape": null, "weapon": "none"}
	if id.begins_with("foe_"):
		# 이름 없는 적장: foe_cap · foe_crest · foe_scarf · foe_bun
		var c := Color("#2f6d62")
		return {"cloth": c, "armor": Color(0.2, 0.2, 0.22), "trim": Color(0.75, 0.75, 0.72), "cape": c.lightened(0.15), "cap": true, "weapon": "ji", "head": id.trim_prefix("foe_")}
	var l := {"cloth": Color("#B3261E").darkened(0.12), "armor": Color(0.16, 0.13, 0.11), "trim": Color(0.55, 0.45, 0.25), "cape": Color("#24415f"), "cap": true, "armored": true, "head": "crest", "weapon": "sword"}
	l.merge(Wardrobe.of(id), true)
	if (Wardrobe.T.get(id, {}) as Dictionary).has("robe"):
		l.merge({"cloth": Color(Wardrobe.T[id].robe), "long": true, "armored": false, "cape": null, "trim": Color("#B3261E")}, true)
	return l


func _heroes() -> void:
	for k in heroes.size():
		var d := Doll.new()
		root3.add_child(d)
		d.build(_look(heroes[k]))
		d.position = Vector3((k - (heroes.size() - 1) * 0.5) * 1.05, 0, 12.0)
		var pose := {}
		if pose_id == "guard":
			pose = {"hips": Vector3(0.0, -0.3, 0.0), "hips_y": -0.06, "torso": Vector3(0.06, 0.18, 0.0), "head": Vector3(0.0, 0.12, 0.0),
				"arm_r": Vector3(-0.9, 0.0, -0.25), "elbow_r": Vector3(-0.9, 0.0, 0.0), "wrist_r": Vector3(-0.6, 0.0, 0.0),
				"arm_l": Vector3(-0.3, 0.0, 0.25), "elbow_l": Vector3(-0.8, 0.0, 0.0),
				"leg_r": Vector3(-0.35, 0.0, -0.1), "knee_r": Vector3(0.4, 0.0, 0.0), "leg_l": Vector3(0.25, 0.0, 0.1), "knee_l": Vector3(0.3, 0.0, 0.0),
				"grip": Vector3(-0.2, -0.42, 0.12), "aim": Vector3(0.24, 0.66, 0)}
		elif pose_id == "run":
			pose = {"hips": Vector3(0.1, 0.1, 0.0), "torso": Vector3(0.3, -0.2, 0.0), "arm_r": Vector3(0.6, 0.0, -0.2), "elbow_r": Vector3(-0.9, 0.0, 0.0),
				"arm_l": Vector3(-0.7, 0.0, 0.2), "elbow_l": Vector3(-1.1, 0.0, 0.0), "leg_r": Vector3(-0.95, 0.0, 0.0), "knee_r": Vector3(0.9, 0.0, 0.0), "leg_l": Vector3(0.6, 0.0, 0.0), "knee_l": Vector3(0.9, 0.0, 0.0),
				"grip": Vector3(-0.24, -0.4, 0.04), "aim": Vector3(0.04, 0.28, 0)}
		d.apply(pose, 0.0, 0.0)
		if k < flashes.size():
			d.set_flash(flashes[k])
		dolls.append(d)


func _place(v: String) -> void:
	var w: float = (heroes.size() - 1) * 0.525
	match v:
		"close":
			cam.look_at_from_position(Vector3(-0.35, 1.85, 3.1), Vector3(0, 1.15, 0))
		"closeback":
			cam.look_at_from_position(Vector3(0.6, 2.2, -8.0), Vector3(0, 1.15, -4.0))
		"play":
			cam.look_at_from_position(Vector3(0, 3.9, -12.5), Vector3(0, 1.0, -2.0))
		"foe":
			cam.look_at_from_position(Vector3(0, 3.4, 8.0), Vector3(0, 0.9, -1.0))
		"mid":
			cam.look_at_from_position(Vector3(1.0, 3.2, 10.0), Vector3(0, 1.0, 0))
		"far":
			cam.look_at_from_position(Vector3(4.0, 6.0, 34.0), Vector3(0, 1.0, 0))
		"head":
			cam.look_at_from_position(Vector3(0.5, 1.9, 1.35), Vector3(0.0, 1.62, 0))
		"ride":
			cam.look_at_from_position(Vector3(3.4, 2.0, 5.2), Vector3(0, 1.3, 0))
		"rideback":
			cam.look_at_from_position(Vector3(-2.8, 2.9, -12.5), Vector3(0, 1.2, -6.5))
		"rump":
			cam.look_at_from_position(Vector3(0.7, 1.9, -9.6), Vector3(0, 1.25, -7.6))
		"horsehead":
			cam.look_at_from_position(Vector3(1.3, 2.0, 2.9), Vector3(0, 1.75, 0.9))
		"hero":
			cam.look_at_from_position(Vector3(w * 0.3 + 0.4, 1.7, 12.0 + 2.4 + w), Vector3(0, 1.05, 12.0))
		"heroback":
			cam.look_at_from_position(Vector3(-0.5, 2.0, 12.0 - 2.4 - w), Vector3(0, 1.1, 12.0))
		"heroplay":
			cam.look_at_from_position(Vector3(0, 3.0, 12.0 - 5.6), Vector3(0, 1.3, 13.0))
		"herohead":
			cam.look_at_from_position(Vector3(0.5, 1.85, 12.0 + 1.2 + w * 0.8), Vector3(0, 1.55, 12.0))
		"heroface":
			cam.look_at_from_position(Vector3(0.0, 1.62, 12.0 + 1.0 + w * 0.7), Vector3(0, 1.60, 12.0))
		"heronape":
			cam.look_at_from_position(Vector3(-0.55, 1.75, 12.0 - 0.95 - w * 0.7), Vector3(0, 1.58, 12.0))
		"heroside":
			cam.look_at_from_position(Vector3(2.6 + w, 1.8, 12.0 + 0.6), Vector3(0, 1.1, 12.0))


func _process(_d: float) -> bool:
	frames += 1
	if not built:
		_stage()
		return false
	if warm > 0:
		warm -= 1
		frames -= 1
		RenderingServer.render_loop_enabled = warm == 0
		return false
	var k := (frames - 2) / 4
	if k >= views.size():
		M.clear()
		return true
	_place(views[k])
	if (frames - 2) % 4 == 3:
		get_root().get_texture().get_image().save_png("%s/%s_%s.png" % [out, tag, views[k]])
	return false
