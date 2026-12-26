extends Node
## 적장이 나타나는 띠를 사람마다 한 장씩 찍어 한 그림으로 잇는다(3D 없이 — 스무 명에 10초쯤).
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 --fixed-fps 10 res://tests/visual/band_view.tscn -- --out 폴더 [--who id,id]
const Faces = preload("res://src/ui/battle_faces.gd")

func _ready() -> void:
	var out: String = Game.arg_value("--out", "user://")
	var voices = JSON.parse_string(FileAccess.get_file_as_string("res://data/voices.json"))
	var who: Array = Array(str(Game.arg_value("--who", "")).split(",", false))
	if who.is_empty():
		for id in voices:
			if voices[id] is Dictionary and voices[id].get("lines", {}).has("enter"):
				who.append(id)
	var layer := CanvasLayer.new()
	add_child(layer)
	var back := ColorRect.new()
	back.color = Color("#b9a887")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(back)
	var f := Faces.new()
	layer.add_child(f)
	Portrait.test_mouth = Vector2(0.6, 0.0)          # 말하는 입으로
	await get_tree().process_frame
	var cells := []
	for id in who:
		var w := World.sample_char(id)
		f.officer_cut(id, str(w.get("name", id)), "서초 대장", str(voices.get(id, {}).get("lines", {}).get("enter", "")), "앞을 막고 버틴다 — 옆을 쳐라", "楚", Color("#27564d"), 9.0)
		for i in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var y0 := int(img.get_height() * 0.165)
		var cut := img.get_region(Rect2i(0, y0, img.get_width(), int(img.get_height() * 0.385)))
		cut.resize(960, 960 * cut.get_height() / cut.get_width(), Image.INTERPOLATE_LANCZOS)
		cut.convert(Image.FORMAT_RGB8)
		cells.append(cut)
	var h: int = cells[0].get_height()
	var rows := ceili(cells.size() / 2.0)
	var sheet := Image.create_empty(1920, h * rows, false, Image.FORMAT_RGB8)
	for i in cells.size():
		sheet.blit_rect(cells[i], Rect2i(0, 0, 960, h), Vector2i((i % 2) * 960, (i / 2) * h))
	DirAccess.make_dir_recursive_absolute(out)
	sheet.save_png(out.path_join("bands.png"))
	print("띠 %d장 → %s" % [cells.size(), out.path_join("bands.png")])
	Game.quit(0)
