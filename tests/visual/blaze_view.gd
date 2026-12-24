extends SceneTree
## 불타는 갈대밭 시험: 갈대밭 · 갓 붙은 불 · 번지는 불의 벽 · 적 쪽에서 본 불길 · 재를 차례로 찍는다(그래픽 확인용).
## 실행: xvfb-run godot --path . --resolution 1280x720 --fixed-fps 10 --script tests/visual/blaze_view.gd -- --out 폴더 [--only 이름,이름]

var frames := 0
var out := "user://"
var only := PackedStringArray()
var blaze = null
var field = null
var cam: Camera3D
var post = null
var _i := -1
var _t := 0.0
## [이름, 카메라, 보는 곳, 불을 놓은 뒤 초]
const SHOTS := [
	["reeds", Vector3(8, 3.6, 4), Vector3(0, 0.8, -26), 0.0],
	["ears", Vector3(2.0, 2.6, -14.0), Vector3(-1.0, 1.5, -19.0), 0.0],
	["lane", Vector3(2.0, 3.4, -15.0), Vector3(-0.4, 1.2, -21.5), 0.0],
	["spark", Vector3(30, 6, -2), Vector3(-4, 1, -22), 1.2],
	["wall", Vector3(31, 7.5, 0), Vector3(-4, 1.5, -22), 2.8],
	["lee", Vector3(5, 2.3, -40), Vector3(-2, 3.4, -14), 3.4],
	["wide", Vector3(36, 15, 3), Vector3(-6, 1, -20), 5.0],
	["after", Vector3(34, 13, 3), Vector3(-6, 0, -20), 12.0],
]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		match args[i]:
			"--out":
				out = args[i + 1]
			"--only":
				only = args[i + 1].split(",")


func _build() -> void:
	var B = load("res://src/battle/battlefield.gd")
	B.layout = "field"
	B.hill = Vector2.INF
	B.lay_bed("시험", false, true)
	var root3 := Node3D.new()
	get_root().add_child(root3)
	field = B.new()
	root3.add_child(field)
	blaze = load("res://src/battle/blaze.gd").new()
	root3.add_child(blaze)
	blaze.blow(Vector2(1.6, -6.4))
	cam = Camera3D.new()
	cam.fov = 58
	cam.near = 0.2
	cam.far = 700.0
	root3.add_child(cam)
	post = load("res://src/battle/battle.gd").add_post(cam)


func _process(_d: float) -> bool:
	frames += 1
	if frames == 4:
		_build()
	if frames < 6:
		return false
	if _i >= 0 and _i < SHOTS.size():
		var want: float = SHOTS[_i][3]
		if _t < want:
			if _t == 0.0:
				for p in blaze.fuse(10):
					blaze.ignite(p)
			_t += 0.1
			blaze.tick(0.1)
			get_root().disable_3d = _t < want - 0.05
			return false
		get_root().get_texture().get_image().save_png("%s/blaze_%s.png" % [out, SHOTS[_i][0]])
		print("찍음 %s · 타는 칸 %d · 탄 칸 %d" % [SHOTS[_i][0], blaze.lit, blaze.burnt])
	_i += 1
	while _i < SHOTS.size() and not only.is_empty() and not SHOTS[_i][0] in only:
		_i += 1
	if _i >= SHOTS.size():
		return true
	cam.look_at_from_position(SHOTS[_i][1], SHOTS[_i][2])
	blaze.part(SHOTS[_i][2] * Vector3(1, 0, 1) if SHOTS[_i][0] == "lane" else Vector3(0, -100, 0))
	return false
