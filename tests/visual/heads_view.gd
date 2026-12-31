extends SceneTree
## 초상이 있는 사람들의 머리를 한 장에 늘어놓는다(초상과 견주어 보는 그림). 싸움터에서 입는 차림 그대로(Wardrobe.suit).
## 실행: xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 --script tests/visual/heads_view.gd -- --out 그림.png --who id,id,… [--cols 7] [--turn -0.5] [--body]
const Doll = preload("res://src/hero/doll.gd")
const Wardrobe = preload("res://src/render/wardrobe.gd")

var frames := 0
var out := "user://heads.png"
var who := ["hanxin", "xiangyu", "liubang", "yuji"]
var cols := 7
var turn := 0.0
var body := false
var cam: Camera3D
var rows := 1
var sheet: Image


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		match a[i]:
			"--out":
				out = a[i + 1]
			"--who":
				who = Array(a[i + 1].split(","))
			"--cols":
				cols = int(a[i + 1])
			"--turn":
				turn = float(a[i + 1])
			"--body":
				body = true


func _build() -> void:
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
	r.add_child(sun)
	var Heroes = load("res://src/hero/heroes.gd")          # Game의 변수를 부르므로 돌기 시작한 뒤에 읽는다
	var w := 1.15 if body else 0.46
	var h := 2.25 if body else 0.52
	rows = ceili(float(who.size()) / cols)
	for k in who.size():
		var id: String = who[k]
		var d := Doll.new()
		r.add_child(d)
		var l := {"cloth": Color("#8c211d"), "armor": Color(0.16, 0.13, 0.11), "trim": Color(0.55, 0.45, 0.25), "cape": Color("#7c1f1c"), "cap": true, "weapon": "sword"}
		Wardrobe.suit(l, id, Heroes.scholar(id), Color("#8c211d"))
		d.build(l)
		d.position = Vector3((k % cols - (cols - 1) * 0.5) * w + (k / cols) * 60.0, 0, 0)
		d.rotation.y = turn
		d.apply({}, 0.0, 0.0)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var size := get_root().size
	cam.size = cols * w * size.y / size.x          # 줄의 너비에 맞춘다
	cam.far = 60.0
	r.add_child(cam)
	cam.position = Vector3(0, 1.00 if body else 1.745, 12.0)
	tall = int(h / (cols * w) * size.x)


var tall := 270

func _process(_d: float) -> bool:
	frames += 1
	if frames == 1:
		_build()
	if frames > 5 and frames % 4 == 0:
		var row := frames / 4 - 2
		var im := get_root().get_texture().get_image()
		if sheet == null:
			sheet = Image.create(im.get_width(), tall * rows, false, im.get_format())
		sheet.blit_rect(im, Rect2i(0, (im.get_height() - tall) / 2, im.get_width(), tall), Vector2i(0, tall * row))
		if row + 1 >= rows:
			sheet.save_png(out)
			return true
		cam.position.x = (row + 1) * 60.0
	return false
