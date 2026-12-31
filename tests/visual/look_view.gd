extends SceneTree
## 병사와 장수의 모습을 싸움터와 같은 빛 · 먹 후처리로 찍는다(그래픽 확인용).
## 실행: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 --script tests/visual/look_view.gd -- --out 폴더 [--views 이름,이름…] [--kinds 0,1,2,3,4] [--heroes hanxin,xiangyu] [--name 앞글자]
## 찍는 곳(--views): close 코앞 앞 · closeback 코앞 뒤 · play 싸움 때 카메라(뒤에서) · foe 마주 본 쪽 · mid 10m · far 40m · head 머리 · ride 기병 · hero 영웅 앞 · heroback 영웅 뒤 · herohead
const M = preload("res://src/render/mannequin.gd")
const Doll = preload("res://src/hero/doll.gd")
const Dye = preload("res://tools/blender/dye.gd")
var Heroes: GDScript = null          # 자동 적재(Game)를 부르는 글이라 미리 읽으면 깨진다: 판을 차릴 때 읽는다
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
var sheet := false          # --sheet: 한지 바탕의 캐릭터 시트(한 사람을 앞 · 비낀 앞 · 옆 · 뒤로)
var dye := ""             # --dye 폴더: 빛깔만 바꾼 몸으로(그 폴더의 dye.json과 이름.res)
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
			"--sheet":
				sheet = true
			"--dye":
				dye = a[i + 1]
			"--flash":
				flashes = Array(a[i + 1].split(",")).map(func(x): return float(x))


func _stage() -> void:
	built = true
	Heroes = load("res://src/hero/heroes.gd")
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
	if sheet:
		fm.albedo_color = Color(0.937, 0.902, 0.824)
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sun.shadow_enabled = false
		e.ssao_enabled = false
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
	if sheet:
		for k in ["vignette", "grain", "sepia"]:
			pmat.set_shader_parameter(k, 0.0)          # 바탕을 한 빛깔로: 시트에서 한 사람씩 오려 내기 쉽게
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


# 시트의 자세: 몸은 정면, 오른손의 무기는 몸에서 떼어 곧게 세우고(네 쪽에서 똑같은 기울기), 왼손은 느슨한 주먹으로 옆에 내린다
const STAND := {"arm_r": Vector3(-0.50, -0.46, -0.30), "elbow_r": Vector3(-1.10, 0.0, 0.0), "arm_l": Vector3(0.06, 0.0, 0.30), "elbow_l": Vector3(-0.30, 0.0, 0.0),
	"leg_r": Vector3(-0.03, 0.0, -0.10), "knee_r": Vector3(0.05, 0.0, 0.0), "leg_l": Vector3(0.03, 0.0, 0.10), "knee_l": Vector3(0.05, 0.0, 0.0),
	"grip": Vector3(-0.53, -0.24, 0.32), "aim": Vector3(PI * 0.5, 0.0, 0.0), "lh": 0.0}


## 캐릭터 시트: 한 사람을 네 쪽에서(앞 · 비낀 앞 · 옆 · 뒤). 여러 사람이면 40m씩 뒤로
func _sheet() -> void:
	for k in heroes.size():
		for q in 5:          # 다섯째는 흉상: 두 팔을 내리고 무기 없이
			var d := Doll.new()
			root3.add_child(d)
			var l := _look(heroes[k])
			l["curl"] = Vector2(1.0, 0.95)
			if q == 4:
				l["weapon"] = "none"
			if dye != "":
				var dyes: Dictionary = Dye.table(dye + "/dye.json")
				if dyes.has(heroes[k]):
					Dye.put(l, dyes[heroes[k]])
			d.build(l)
			if dye != "":
				var at := "%s/%s.res" % [dye, heroes[k]]          # 빛깔만 바꾼 몸(tools/blender/redye.py)
				if FileAccess.file_exists(at):
					for mi in d.skel.get_children():
						if mi is MeshInstance3D and mi.material_override == d.body_mat:
							mi.mesh = ResourceLoader.load(at, "", ResourceLoader.CACHE_MODE_REUSE)
			for c in d.get_children(true):
				if c is MeshInstance3D and c.mesh is PlaneMesh and c != d.flag:
					c.visible = false          # 발밑의 그늘도 거둔다
			d.scale = Vector3.ONE * float(Heroes.TABLE[heroes[k]].scale) if Heroes.TABLE.has(heroes[k]) else Vector3.ONE
			d.position = Vector3((q - 1.5) * 3.0, 0, 12.0 - k * 40.0)
			d.rotation.y = [0.0, -0.66, -PI * 0.5, PI, 0.0][q]
			var p := STAND.duplicate()
			if q == 4:
				d.apply({"arm_r": Vector3(0.06, 0.0, -0.24), "elbow_r": Vector3(-0.20, 0.0, 0.0), "arm_l": Vector3(0.06, 0.0, 0.24), "elbow_l": Vector3(-0.20, 0.0, 0.0)}, 0.0, 0.0)
				dolls.append(d)
				continue
			d._left = 0.0
			d.apply(p, 0.0, 0.0)
			if not d.two_hand:
				# 한 손 무기: 날이 똑바로 위를 향하게 손목을 맞춘다
				var e: Basis = (d.j["hips"] as Node3D).basis * (d.j["torso"] as Node3D).basis * (d.j["arm_r"] as Node3D).basis * (d.j["elbow_r"] as Node3D).basis
				p["wrist_r"] = (e.inverse() * Basis(Quaternion((e * Vector3(0, 0, 1)).normalized(), Vector3.UP)) * e).orthonormalized().get_euler(EULER_ORDER_YXZ)
				d.apply(p, 0.0, 0.0)
			else:
				# 긴 무기: 물미가 땅에 닿게 자루를 손안에서 미끄러뜨린다
				var low := INF
				var mesh: Mesh = (d.sword_base.get_child(1) as MeshInstance3D).mesh
				low = mesh.get_aabb().position.z
				var hand: Vector3 = d.sword_base.global_position
				d.sword_base.position.z -= (hand.y / d.scale.y + low) - 0.004
			d.sword_base.rotation.z = -0.36          # 날의 너비가 네 쪽 모두에서 보이게 비스듬히
			dolls.append(d)


func _heroes() -> void:
	if sheet:
		_sheet()
		return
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
	if v.begins_with("hero_"):
		# 시트(--sheet): hero_sheet:몇째 사람 · hero_bust:몇째 · hero_head:몇째:어느 쪽(0 앞 · 1 비낀 앞 · 2 옆 · 3 뒤)
		var p := v.split(":")
		var k := int(p[1]) if p.size() > 1 else 0
		var q := int(p[2]) if p.size() > 2 else 0
		var z := 12.0 - k * 40.0
		var x := (q - 1.5) * 3.0
		var up: float = dolls[k * 5].scale.y
		match p[0]:
			"hero_full":          # 한 쪽의 전신: 화면 높이가 3.8m(땅 밑 0.1m부터 — 항우의 극은 3.5m)
				cam.fov = 2.0 * rad_to_deg(atan(1.9 / 16.0))
				cam.look_at_from_position(Vector3(x, 1.80, z + 16.0), Vector3(x, 1.80, z))
			"hero_bust":          # 화면 높이가 1.62m(어깨가 가장 넓은 항우도 양끝이 다 들어오게)
				cam.fov = 2.0 * rad_to_deg(atan(0.81 * up / 9.0))
				cam.look_at_from_position(Vector3(x, 1.46 * up, z + 9.0), Vector3(x, 1.46 * up, z))
			"hero_head":
				cam.fov = 4.6
				cam.look_at_from_position(Vector3(x, 1.76 * up, z + 6.2), Vector3(x, 1.70 * up, z))
		cam.far = 30.0
		return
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
	RenderingServer.render_loop_enabled = (frames - 2) % 4 >= 2          # 찍을 때만 그린다(--fixed-fps와 함께 — 그래픽 카드 없는 곳에서 빠르게)
	if (frames - 2) % 4 == 3:
		get_root().get_texture().get_image().save_png("%s/%s_%s.png" % [out, tag, views[k]])
	return false
