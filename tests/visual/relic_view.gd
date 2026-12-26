## 보물 그림(src/ui/relic_art.gd)을 한 장에 늘어놓아 본다.
## xvfb-run ... godot --path . --script tests/visual/relic_view.gd -- --out 폴더
extends SceneTree


func _initialize() -> void:
	var out := "user://"
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		if a[i] == "--out" and i + 1 < a.size():
			out = a[i + 1]
	var bg := ColorRect.new()
	bg.color = Color("#efe6d2")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	await process_frame
	var art = load("res://src/ui/relic_art.gd")
	var g := GridContainer.new()
	g.columns = 5
	g.position = Vector2(20, 20)
	g.add_theme_constant_override("h_separation", 16)
	g.add_theme_constant_override("v_separation", 16)
	root.add_child(g)
	for p in ["sword", "horse", "scroll", "bow", "gourd", "hide", "rice", "shoes", "rods", "horn", "silk", "stone"]:
		g.add_child(art.make(p, 200.0))
	for i in 4:
		await process_frame
	root.get_texture().get_image().save_png(out + "/relics.png")
	quit()
