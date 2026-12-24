extends SceneTree
## 싸움 효과 시험: 먹 고리·얼룩·예고 원·예고 띠와 칼 궤적(왼쪽 보통 베기, 오른쪽 큰 기술)을 한꺼번에 찍는다(그래픽 확인용).
## 실행: xvfb-run godot --path . --resolution 1280x720 --fixed-fps 30 --script tests/visual/fx_view.gd -- --out 폴더
## 찍는 것: 효과를 낸 뒤 4·9·16번째 화면

var frames := 0
var out := "user://"
var fx: Node3D


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out":
			out = args[i + 1]


func _build() -> void:
	var root3 := Node3D.new()
	get_root().add_child(root3)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.93, 0.9, 0.84)
	env.environment = e
	root3.add_child(env)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.74, 0.67, 0.53)
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	floor_mi.material_override = fm
	root3.add_child(floor_mi)
	fx = load("res://src/battle/fx.gd").new()
	root3.add_child(fx)
	var cam := Camera3D.new()
	cam.fov = 55
	root3.add_child(cam)
	cam.look_at_from_position(Vector3(0, 6.0, 15), Vector3(0, 0, 3))


func _process(_d: float) -> bool:
	frames += 1
	if frames == 1:
		_build()
	if frames == 3:
		fx.ring(Vector3(-7, 0, 0), 5.0, true, 0.45)
		fx.ring(Vector3(5, 0, -1), 10.0, true, 0.9)
		fx.ring(Vector3(4, 0, 6), 3.0, false, 0.45)
		fx.stain(Vector3(-2, 0, 7), 1.2, true)
		fx.volley_mark(Vector3(-9, 0, -9), 4.0, 0.8)
		fx.line_mark(Vector3(-11, 0, 7), Vector3(1, 0, 0), 5.0, 0.7, 0.8)
	# 칼 휘두르기: 1초에 60번 도는 게임처럼 한 화면에 두 번
	if frames >= 3:
		for i in 2:
			var t := (frames - 3) * 2.0 + i
			var k := smoothstep(0.0, 1.0, t / 9.0)
			for w in 2:
				var o := Vector3(-5.0 + w * 7.0, 1.2, 9.0)
				var a := lerpf(-1.3, 1.5, k)
				var d := Vector3(sin(a), 0.35 - 0.5 * k, -cos(a)).normalized()
				fx.trail(w, o + d * 0.5, o + d * 1.5, t <= 9.0, 1.0 / 60.0, w == 1, 0.6 if w == 0 else 1.8)
	for n in [4, 9, 16]:
		if frames == 3 + n:
			get_root().get_texture().get_image().save_png("%s/fx_%02d.png" % [out, n])
	return frames > 22
