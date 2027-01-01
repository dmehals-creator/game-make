extends SceneTree
## 공성과 수성의 준비가 놓인 싸움터를 바깥의 눈으로 본다(M4-11): 토산 · 땅굴 · 솥 · 통나무 · 항아리.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 --fixed-fps 30 --script tests/visual/siege_view.gd -- --autotest --duel never --campaign siege --prep ladder,mound --way wall --out 폴더 --eyes "50:20,24,-40,46,4,-64;70:…"   (때:눈 자리,보는 자리)
var main
var eyes: Array = []
var out := "user://"
var n := 0
var wait := 0
var laid := -1.0
var cam: Camera3D


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[a.find("--out") + 1]
	for e in a[a.find("--eyes") + 1].split(";"):
		var k: PackedStringArray = e.split(":")
		var v := Array(k[1].split(",")).map(func(x): return float(x))
		eyes.append([float(k[0]) if not k[0].begins_with("s") else -float(k[0].substr(1)),          # s3 = 널다리가 걸리고 3초
			 Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5])])
	main = load("res://src/main.tscn").instantiate() if ResourceLoader.exists("res://src/main.tscn") else load("res://main.tscn").instantiate()
	root.add_child(main)


func _process(_d: float) -> bool:
	# 기다리는 동안은 그리지 않는다(--fixed-fps와 함께 쓸 것)
	RenderingServer.render_loop_enabled = false
	root.disable_3d = true
	var b = main.current if "current" in main else null
	if b == null or not "war" in b or b.war == null or b.war.siege == null:
		return false
	if n >= eyes.size() or b.phase in ["victory", "defeat"] and b.phase_t > 3.0:
		quit()
		return false
	var e: Array = eyes[n]
	if b.war.siege.works != null and not b.war.siege.works.mound.is_empty() and b.war.siege.Bulwark.ladder[2] and laid < 0.0:
		laid = b.war.siege.clock
	var near: bool = b.war.siege.clock >= e[0] - 0.4 if e[0] >= 0.0 else laid >= 0.0 and b.war.siege.clock >= laid - e[0]
	if not near:
		return false
	RenderingServer.render_loop_enabled = true
	root.disable_3d = false
	if b.crowd.quick:          # --fast는 병사 그림을 건너뛰므로 찍을 때만 채운다
		b.crowd._write_buffers()
		b.crowd._update_flags()
	if cam == null:
		cam = Camera3D.new()
		cam.far = 400.0
		cam.fov = 50.0
		root.add_child(cam)
	cam.look_at_from_position(e[1], e[2])
	cam.make_current()
	wait += 1
	if wait > 14:
		root.get_texture().get_image().save_png("%s/%02d.png" % [out, n])
		print("사진 %d · %d초" % [n, int(b.war.siege.clock)])
		n += 1
		wait = 0
		cam.queue_free()
		cam = null
	return false
