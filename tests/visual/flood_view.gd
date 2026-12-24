extends SceneTree
## 강물 시험: 마른 강바닥 · 여울 · 밀려오는 물머리 · 불어난 강을 차례로 찍는다(그래픽 확인용).
## 실행: xvfb-run godot --path . --resolution 1280x720 --fixed-fps 10 --script tests/visual/flood_view.gd -- --out 폴더 [--only 이름,이름] [--sky night]

var frames := 0
var out := "user://"
var only := PackedStringArray()
var sky := "clear"
var flood = null
var field = null
var cam: Camera3D
var _i := -1
var _wait := 0
## [이름, 카메라, 보는 곳, 강의 모습, 물머리 x]
const SHOTS := [
	["dry", Vector3(6, 3.4, 2), Vector3(-6, 0, -30), "dry", 0.0],
	["ford", Vector3(6, 3.4, 2), Vector3(-6, 0, -30), "ford", 0.0],
	["wave_far", Vector3(16, 2.4, -12.5), Vector3(-30, 1.4, -27), "surge", -46.0],
	["wave_near", Vector3(16, 2.6, -12.0), Vector3(-30, 1.8, -28), "surge", -8.0],
	["wave_side", Vector3(-2, 7.5, 6), Vector3(-6, 0.5, -26), "surge", -2.0],
	["wave_low", Vector3(13, 1.5, -20.0), Vector3(-6, 2.6, -25), "surge", 2.0],
	["high", Vector3(6, 4.4, 4), Vector3(-6, 0, -30), "high", 0.0],
	["sky", Vector3(0, 62, 10), Vector3(0, 0, -26), "surge", 6.0],
]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		match args[i]:
			"--out":
				out = args[i + 1]
			"--only":
				only = args[i + 1].split(",")
			"--sky":
				sky = args[i + 1]


func _build() -> void:
	var B = load("res://src/battle/battlefield.gd")
	B.layout = "field"
	B.hill = Vector2.INF
	B.bed_on = true
	var root3 := Node3D.new()
	get_root().add_child(root3)
	field = B.new()
	root3.add_child(field)
	flood = load("res://src/battle/flood.gd").new()
	root3.add_child(flood)
	cam = Camera3D.new()
	cam.fov = 58
	cam.near = 0.2
	cam.far = 700.0
	root3.add_child(cam)
	load("res://src/battle/battle.gd").add_post(cam)


func _process(_d: float) -> bool:
	frames += 1
	if frames == 4:
		_build()
	if frames < 6:
		return false
	if _wait > 0:
		_wait -= 1
		get_root().disable_3d = _wait > 2      # 찍기 직전만 그린다
		if SHOTS[_i][3] == "surge":
			flood.front = float(SHOTS[_i][4]) - 0.9 * _wait
		flood.tick(0.05)
		if SHOTS[_i][3] == "surge":
			flood.front = float(SHOTS[_i][4]) - 0.9 * _wait
			flood._move_wave()
			flood._push()
		if _wait == 0:
			get_root().get_texture().get_image().save_png("%s/flood_%s.png" % [out, SHOTS[_i][0]])
		return false
	_i += 1
	while _i < SHOTS.size() and not only.is_empty() and not SHOTS[_i][0] in only:
		_i += 1
	if _i >= SHOTS.size():
		return true
	var s: Array = SHOTS[_i]
	cam.look_at_from_position(s[1], s[2])
	match s[3]:
		"dry":
			flood.dam()
		"ford":
			flood.stage = flood.FORD
			flood.level = flood.LEVEL_FORD
			flood.low = flood.LEVEL_FORD
		"surge":
			if flood._wave == null:
				flood.dam()
				flood.release(1.0, 1.0)
			flood.stage = flood.SURGE
			flood._wave.visible = true
			flood.low = flood.LEVEL_DRY
			flood.level = flood.LEVEL_HIGH
			for q in flood._log:
				q.x = 60.0 + randf_range(-30.0, 34.0) + float(s[4])
		"high":
			flood.stage = flood.HIGH
			flood.level = flood.LEVEL_HIGH
			flood.low = flood.LEVEL_HIGH
			flood.rage = 0.8
			if flood._wave != null:
				flood._wave.visible = false
				flood._drops.emitting = false
				flood._mist.emitting = false
	_wait = 9
	return false
