extends SceneTree
## 무기를 쥔 모습을 늘어놓고 찍는다(무기의 모양 src/render/arms.gd · 말 위의 몸짓 src/battle/mounted.gd를 고칠 때).
## 실행: xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 --fixed-fps 60 --script tests/visual/arms_view.gd -- --out 파일.png
##   --hold                          땅에 서서 쥔 모습: 열한 가지와 보물 네 가지
##   --ride spear,ji,axe …           말 위의 몸짓: 줄 = 무기, 칸 = 겨눔 · 맞댐 · 막음 · 몸짓마다 뒤로 뺀 때와 닿는 때(붉은 토막 = 상대의 가슴)
##   --near 2.0                      상대까지의 거리(미터)
const Doll = preload("res://src/hero/doll.gd")

class Stub:
	extends Node3D
	class Quiet:
		var quick := true
	var fx = null
	var crowd := Quiet.new()
	func our_color() -> Color:
		return Color("#c0281c")
	func enemy_color() -> Color:
		return Color("#0e7d72")
	func ground_y(_p: Vector2) -> float:
		return 0.0
	func gpos(p: Vector2, y: float) -> Vector3:
		return Vector3(p.x, y, p.y)

class Man:
	extends Node3D
	var doll: Node3D
	var yaw := 0.0

var out := "user://arms.png"
var ride: Array = []
var near := 2.0
var frames := 0
var cam: Camera3D


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		match a[i]:
			"--out":
				out = a[i + 1]
			"--ride":
				ride = Array(a[i + 1].split(","))
			"--near":
				near = float(a[i + 1])


func _process(_d: float) -> bool:
	frames += 1
	if frames == 1:
		RenderingServer.render_loop_enabled = false          # 다 세운 뒤의 몇 장만 그린다(--fixed-fps가 있어야 한다)
		_stage()
		if ride.is_empty():
			_hold()
		else:
			_ride()
	if frames == 8:
		RenderingServer.render_loop_enabled = true
	if frames == 14:
		var im := get_root().get_texture().get_image()
		im.save_png(out)
		return true
	return false


func _stage() -> void:
	var r := Node3D.new()
	get_root().add_child(r)
	r.name = "Stage"
	get_root().screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.937, 0.902, 0.824)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.92, 0.885, 0.85)
	e.ambient_light_energy = 0.60
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = e
	r.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.94, 0.85)
	sun.light_energy = 1.36
	sun.rotation_degrees = Vector3(-37.0, 28.0, 0.0)
	r.add_child(sun)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.far = 120.0
	r.add_child(cam)


func _label(t: String, at: Vector3, sz := 52) -> void:
	var l := Label3D.new()
	l.text = t
	l.font = load("res://assets/fonts/NotoSerifKR-VF.ttf")
	l.font_size = sz
	l.pixel_size = 0.005
	l.modulate = Color(0.12, 0.09, 0.07)
	l.outline_size = 0
	l.position = at
	get_root().get_node("Stage").add_child(l)


func _man(kind: String, art: Array, col: Color) -> Man:
	var m := Man.new()
	get_root().get_node("Stage").add_child(m)
	m.doll = Doll.new()
	m.add_child(m.doll)
	m.doll.build({"cloth": col, "armor": Color(0.16, 0.13, 0.11), "trim": Color(0.55, 0.45, 0.25), "cape": null, "cap": true, "weapon": kind, "arts": art})
	return m


func _hold() -> void:
	var Hero = load("res://src/hero/hero.gd")
	var Arms = load("res://src/render/arms.gd")
	var all := []
	for k in Arms.book().kinds:
		all.append([k, []])
	for r in Arms.RELIC:
		all.append([Arms.RELIC[r], [r]])
	var n := ceili(all.size() / 2.0)
	for i in all.size():
		var m := _man(all[i][0], all[i][1], Color("#8c211d"))
		var x := (i % n - (n - 1) * 0.5) * 1.75
		m.position = Vector3(x, 0, (i / n) * 40.0)
		m.position.y = -(i / n) * 3.05
		m.rotation.y = 0.55
		m.doll.apply(Hero.stance(all[i][0]).guard, 0.0, 0.0)
		m.position.z = 0.0
		_label(Arms.kind_name(all[i][0]) if (all[i][1] as Array).is_empty() else String(Arms.held("", all[i][1]).name), Vector3(x, m.position.y - 0.22, 1.0), 40)
	cam.size = maxf(6.4, n * 1.75 * 1080.0 / 1920.0)
	cam.position = Vector3(0, -0.42, 40.0)


func _ride() -> void:
	var Saddle = load("res://src/battle/saddle.gd")
	var b := Stub.new()
	get_root().get_node("Stage").add_child(b)
	var fold := 7
	var w := 3.35
	var h := 2.75
	var row := 0
	for r in ride.size():
		var kind: String = ride[r]
		var style: Dictionary = load("res://src/battle/mounted.gd").of(kind)
		var jobs := [["guard", 0.0], ["lock", 0.0]]
		for n in (style.blocks as Array).size():
			jobs.append(["block%d" % n, 0.0])
		var seen := {}
		for a in style.light + style.heavy:
			if not seen.has(a):
				seen[a] = 1
				jobs.append([a, 0.20 if a in style.light else 0.26])
				jobs.append([a, 0.0])
		for i in jobs.size():
			var c := i % fold
			var y := row + i / fold
			var m := _man(kind, [], Color("#8c211d"))
			var s = Saddle.new()
			b.add_child(s)
			s.setup(b, m, 0, 0.3)
			var o := Vector2(c * w, -y * 40.0)
			s.put(o, 0.62)
			s.foe = o + Vector2(near, 0.30)
			var what: String = jobs[i][0]
			if what == "lock":
				s.lock(true)
			elif what.begins_with("block"):
				s.block(9.0)
				s._block_i = int(what.right(1))
			elif what != "guard":
				s.swing(what, 0.46)
			var t := 0.0
			while t < 0.46 - float(jobs[i][1]):
				s.tick(1.0 / 60.0)
				t += 1.0 / 60.0
			s.position = Vector3(0, -y * h, y * 40.0)
			m.position += Vector3(0, -y * h, y * 40.0)
			var bx := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.26, 0.55, 0.26)
			bx.mesh = bm
			var mt := StandardMaterial3D.new()
			mt.albedo_color = Color(0.72, 0.12, 0.08)
			bx.material_override = mt
			bx.position = Vector3(o.x + near, 2.15 - y * h, 0.30)
			get_root().get_node("Stage").add_child(bx)
			_label("%s %s" % [kind if i == 0 else "", what + ("" if float(jobs[i][1]) == 0.0 else " 뒤")], Vector3(o.x - 0.9, 3.0 - y * h, 3.0), 46)
		row += ceili(jobs.size() / float(fold))
	cam.size = maxf(row * h, fold * w * 1080.0 / 1920.0)
	cam.position = Vector3((fold - 1) * w * 0.5 + 0.5, 2.0 - (row - 1) * h * 0.5, 60.0)
	cam.rotation = Vector3.ZERO
