extends SceneTree
## 알갱이 효과 시험: 흙먼지·돌풍·불·깨진 술독을 차례로 띄워 사진을 찍고, 새까만 점을 센다.
## 아직 태어나지 않은 알갱이는 엔진이 크기 0으로 숨기는데, 재질이 크기를 무시하면(billboard_keep_scale을 끄면)
## 효과가 이는 순간 한가운데에 새까만 조각이 보인다. 하나라도 있으면 종료 코드 1.
## 실행: xvfb-run godot --path . --resolution 1280x720 --fixed-fps 30 --script tests/visual/puff_view.gd -- --out 폴더

const SHOTS := [2, 6, 12, 24, 40]
var frames := 0
var out := ""
var fx: Node3D
var turn := -1
var bad := 0
var kinds := ["dust", "gust", "fire", "jar", "horse"]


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
	cam.look_at_from_position(Vector3(0, 5.0, 14), Vector3(0, 1.0, 0))


func _start(kind: String) -> void:
	match kind:
		"dust":
			fx.dust(Vector3(-4, 0, 0), 2.4, 18, 1.6)
			fx.dust(Vector3(5, 0, 0), 1.0, 30, 1.6)
		"gust":
			fx.gust(Vector3.ZERO, 7.0)
		"fire":
			fx.fire(Vector3(-3, 0, 0), 1.4, 3.0)
			fx.fire(Vector3(5, 0, 2), 0.25, 3.0)
		"jar":
			fx.jar(Vector3(-3, 1.6, 4), Vector3(2, 0, 2), 0.2, func() -> void: pass)
		"horse":
			# 달리는 말의 흙먼지(traces.gd)와 같은 것: 멈춰 있다가 막 달리기 시작한 때
			var tr = load("res://src/battle/traces.gd").new()
			tr.battle = {"fx": fx}
			fx.add_child(tr)
			tr.set_process(false)
			for k in 2:
				var p: CPUParticles3D = tr._puff(k == 0, "clear")
				p.position = Vector3(-4 + k * 9, 0.35, 0)
				p.emitting = true


func _process(_d: float) -> bool:
	frames += 1
	if frames == 1:
		_build()
		return false
	var k := (frames - 2) % 70
	if k == 0:
		turn += 1
		for c in fx.get_children():
			if c is CPUParticles3D and c.emitting == false and not c in fx._bursts:
				c.queue_free()
		if turn >= kinds.size():
			print("알갱이 시험: ", "새까만 점 없음" if bad == 0 else "새까만 점이 보인 때 %d번" % bad)
			call_deferred("quit", 1 if bad > 0 else 0)
			return false
		_start(kinds[turn])
	if (k - 1) in SHOTS and turn < kinds.size():
		var img := get_root().get_texture().get_image()
		var n := 0
		for y in range(0, img.get_height(), 2):
			for x in range(0, img.get_width(), 2):
				var c := img.get_pixel(x, y)
				if c.r + c.g + c.b < 0.02:
					n += 1
		if n > 0:
			bad += 1
		print("%s %d번째 화면: 새까만 점 %d" % [kinds[turn], k - 1, n])
		if out != "":
			img.save_png("%s/puff_%s_%02d.png" % [out, kinds[turn], k - 1])
	return false
