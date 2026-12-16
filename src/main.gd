extends Node
## 화면 흐름: 처음 화면 → 영웅 고르기 → 전투 → 결과. 멈춤(Esc·Start).
## 시험 옵션: --jump title|select|battle|pause|results, --shot 경로, --autotest

const BattleScene = preload("res://src/battle/battle.gd")
const Battlefield = preload("res://src/battle/battlefield.gd")
const Screens = preload("res://src/ui/screens.gd")
const Autotest = preload("res://tests/autotest.gd")

var current: Node
var screens: CanvasLayer
var bot = null
var mode := ""
var _back_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	screens = Screens.new()
	add_child(screens)
	screens.start_pressed.connect(func() -> void: show_select())
	screens.hero_chosen.connect(func(_id: String) -> void: start_battle())
	screens.retry.connect(func() -> void: start_battle())
	screens.to_select.connect(func() -> void: show_select())
	screens.to_title.connect(func() -> void: show_title())
	screens.resume.connect(func() -> void: _set_paused(false))
	screens.quit_game.connect(func() -> void: Game.quit(0))
	if Game.has_arg("--autotest"):
		bot = Autotest.new()
		bot.main = self
		add_child(bot)
		start_battle()
	else:
		var jump := Game.arg_value("--jump", "title")
		match jump:
			"battle":
				start_battle()
			"pause":
				start_battle()
				_set_paused.call_deferred(true)
			"select":
				show_select()
			"results":
				show_title()
				# 화면 사진용 가짜 결과(기록은 저장하지 않음)
				screens.show_results({"win": true, "time": 214.0, "kills": 612, "parries": 7, "damage": 96, "han_alive": 160,
					"grade": "을", "score": 300, "prev_best": 286, "difficulty": 1})
			_:
				show_title()
	var shot := Game.arg_value("--shot", "")
	if shot != "":
		_shot_later(shot, int(Game.arg_value("--shot-frames", "12")))


func _swap(n: Node) -> void:
	get_tree().paused = false
	if current != null:
		current.queue_free()
	current = n
	if n != null:
		n.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(n)


## 처음 화면과 영웅 고르기 뒤에 천천히 도는 전장
func _backdrop() -> void:
	if mode == "title" or mode == "select":
		return
	var n := Node3D.new()
	var field := Battlefield.new()
	n.add_child(field)
	var cam := Camera3D.new()
	cam.fov = 52.0
	cam.far = 700.0
	n.add_child(cam)
	cam.current = true
	BattleScene.add_post(cam)
	_swap(n)
	# 산수화 구도: 높은 곳에서 강과 들, 조나라 진, 먼 산과 붉은 해를 함께
	var look_at_pt := Vector3(-10, 6, -90)
	cam.position = Vector3(30, 16, 18)
	cam.look_at(look_at_pt)
	var tw := n.create_tween().set_loops()
	tw.tween_property(cam, "position", Vector3(18, 15, 14), 30.0).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_method(func(_v: float) -> void: cam.look_at(look_at_pt), 0.0, 1.0, 30.0)
	tw.tween_property(cam, "position", Vector3(30, 16, 18), 30.0).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_method(func(_v: float) -> void: cam.look_at(look_at_pt), 0.0, 1.0, 30.0)


func show_title() -> void:
	_backdrop()
	mode = "title"
	screens.show_title()
	Game.music("title", -9.5)


func show_select() -> void:
	_backdrop()
	mode = "select"
	screens.show_select()


func start_battle() -> void:
	mode = "battle"
	screens.clear()
	var b := BattleScene.new()
	b.finished.connect(_on_battle_finished)
	_swap(b)
	Game.music("battle", -11.0)
	if bot != null:
		bot.battle = b


func _on_battle_finished(result: Dictionary) -> void:
	Game.last_result = result
	if bot != null:
		bot.on_finished(result)
		return
	mode = "results"
	if result.get("win", false):
		result["prev_best"] = Game.submit_score(int(result.get("score", 0)), int(result.get("difficulty", 1)))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.music("victory" if result.get("win", false) else "title", -9.5, false)
	screens.show_results(result)


func _unhandled_input(event: InputEvent) -> void:
	if mode == "battle" and event.is_action_pressed("pause"):
		_set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()
	elif mode == "select" and event.is_action_pressed("ui_cancel"):
		show_title()


func _set_paused(on: bool) -> void:
	if mode != "battle":
		return
	get_tree().paused = on
	if on:
		Engine.time_scale = 1.0
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		screens.show_pause()
	else:
		screens.clear()
		if not Game.has_arg("--autotest"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _shot_later(path: String, frames: int) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("사진 저장: ", path)
	Game.quit(0)
