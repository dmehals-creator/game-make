extends SceneTree
## 영웅의 입체 얼굴을 여러 쪽에서 찍는다(그래픽 확인용).
## 실행: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 --script tests/visual/face_view.gd -- --out 폴더 [--who id,id,…] [--old] [--views front,half,side,back,far,headf,headh,heads]
const Doll = preload("res://src/hero/doll.gd")
const Heroes = preload("res://src/hero/heroes.gd")

var frames := 0
var out := "user://"
var cam: Camera3D
var who := ["hanxin", "xiangyu", "liubang", "yuji"]
var views := ["front", "half", "side", "far"]
var dolls := []
var built := false
var old := false


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		match a[i]:
			"--out":
				out = a[i + 1]
			"--who":
				who = Array(a[i + 1].split(","))
			"--views":
				views = Array(a[i + 1].split(","))
			"--old":
				old = true


func _build() -> void:
	built = true
	var r := Node3D.new()
	get_root().add_child(r)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.93, 0.9, 0.84)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.82, 0.78)
	e.ambient_light_energy = 0.6
	env.environment = e
	r.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	r.add_child(sun)
	var Look = load("res://src/render/wardrobe.gd") if ResourceLoader.exists("res://src/render/wardrobe.gd") else null
	for k in who.size():
		var d := Doll.new()
		r.add_child(d)
		var l: Dictionary = {"cloth": Color("#B3261E") if k % 2 == 0 else Color("#5a5a62"), "armor": Color(0.09, 0.08, 0.07), "trim": Color("#C9A227"), "cape": Color("#B3261E"), "cap": true, "weapon": "sword"}
		if Heroes.TABLE.has(who[k]) and who[k] != "hanxin":
			l = Heroes.look(who[k])
		if not old:
			if Look != null:
				l.merge(Look.of(who[k]), true)
				if Look.T.get(who[k], {}).has("robe"):
					l.merge({"cloth": Color(Look.T[who[k]].robe), "long": true, "armored": false, "cape": null, "trim": Color("#B3261E")}, true)
			l["face"] = who[k]
		d.build(l)
		d.position.x = (k - (who.size() - 1) * 0.5) * 0.62
		d.apply({}, 0.0, 0.0)
		dolls.append(d)
	cam = Camera3D.new()
	cam.fov = 24
	r.add_child(cam)


func _process(_d: float) -> bool:
	frames += 1
	if not built:
		_build()
		return false
	var k := (frames - 2) / 5
	if k >= views.size():
		return true
	var v: String = views[k]
	var turn: float = {"front": 0.0, "half": -0.75, "half2": 0.75, "side": -1.45, "back": 2.6, "body": -0.25, "bodyback": 2.7, "far": -0.4, "low": 0.0, "headf": 0.0, "headh": -0.7, "heads": -1.35}.get(v, 0.0)
	for d in dolls:
		d.rotation.y = turn
	var w: float = who.size() * 0.62
	var dist: float = w * 0.5 / tan(deg_to_rad(12.0)) / (16.0 / 9.0)
	var y := 1.70
	if v in ["body", "bodyback"]:
		dist = maxf(1.9, w * 1.25)
		y = 1.22
	if v.begins_with("head"):
		# 머리만 크게: 얼굴과 머리 · 귀 · 목이 만나는 자리
		dist = 1.35
		cam.fov = 24.0 * who.size() * 0.52
		y = 1.70
	if v == "far":
		dist = 7.0
		y = 1.15
	cam.look_at_from_position(Vector3(0, y + (0.25 if v != "low" else -0.35), dist), Vector3(0, y, 0))
	if (frames - 2) % 5 == 4:
		get_root().get_texture().get_image().save_png("%s/face_%s%s.png" % [out, "old_" if old else "", v])
	return false
