## 말하는 입 모양을 사람마다 늘어놓아 본다: 다문 입 · 조금 · 반쯤 · 아 · 오 · 우 · 이 · 에
## xvfb-run ... godot --path . --resolution 1520x1140 --script tests/visual/mouth_view.gd -- --out 폴더 [--who id,id,…]
extends SceneTree

const SHAPES := [[0.0, 0.0], [0.22, 0.0], [0.5, 0.0], [1.0, 0.0], [0.6, 1.0], [0.3, 0.9], [0.32, -0.9], [0.55, -0.5]]
const CELL := 190.0


func _initialize() -> void:
	var out := "user://"
	var who := PackedStringArray()
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		if a[i] == "--out" and i + 1 < a.size():
			out = a[i + 1]
		elif a[i] == "--who" and i + 1 < a.size():
			who = a[i + 1].split(",")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	await process_frame
	var P = load("res://src/ui/portrait.gd")
	if who.is_empty():
		who = PackedStringArray(P.table().keys())
	var bg := ColorRect.new()
	bg.color = Color("#efe6d2")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var rows := int(root.size.y / CELL)
	var page := 0
	for s in range(0, who.size(), rows):
		var box := Control.new()
		root.add_child(box)
		for r in range(s, mini(s + rows, who.size())):
			var inf: Dictionary = P.table().get(who[r], {})
			var lp: Array = inf.get("lips", [0.42, 0.4, 0.43, 0.04, 0.41])
			for c in SHAPES.size():
				var p = P.make(who[r], Vector2(CELL - 4.0, CELL - 4.0))
				p.position = Vector2(c * CELL, (r - s) * CELL)
				box.add_child(p)
				# 입 언저리를 크게
				var w: float = float(lp[3]) * 2.0 * 3.4
				p._mat.set_shader_parameter("crop", Vector4(float(lp[0]) - w * 0.5, (float(lp[1]) + float(lp[2])) * 0.5 - w * 640.0 / 832.0 * 0.46, w, w * 640.0 / 832.0))
				p._mat.set_shader_parameter("open_", SHAPES[c][0])
				p._mat.set_shader_parameter("round_", SHAPES[c][1] * (p._narrow if SHAPES[c][1] > 0.0 else 1.0))
		for i in 3:
			await process_frame
		root.get_texture().get_image().save_png(out + "/mouth_%d.png" % page)
		page += 1
		box.queue_free()
		await process_frame
	quit()
