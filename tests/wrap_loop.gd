extends Node
## 글자 상자가 끝없이 다시 그려지는 글을 찾는다(12/26: 어떤 글은 줄바꿈이 끝나지 않아 게임이 멈췄다).
##   godot --headless --path . res://tests/wrap_loop.tscn [-- --text "볼 글"]     (있으면 종료 코드 1)
## 지도 창과 같은 틀(가운데 상자 → 종이 → 세로 칸)에 글을 하나씩 넣고, 한 프레임에 몇 번 다시 그려지는지 센다.

const WIDTHS := [[25, 760.0], [25, 1030.0], [25, 700.0], [22, 600.0]]
var n := 0
var host: Control


func _ready() -> void:
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var texts := []
	var one := Game.arg_value("--text", "")
	if one != "":
		texts.append([one.replace("\\n", "\n"), "글"])
	else:
		for s in ["hanzhong", "xingyang"]:
			for e in World.read_scenario(s).get("events", []):
				texts.append([e.get("text", ""), "%s %s" % [s, e.id]])
				for a in e.get("alt", []):
					texts.append([a.get("text", ""), "%s %s 다른 글" % [s, e.id]])
				for c in e.get("choices", []):
					texts.append([c.get("hint", ""), "%s %s 귀띔" % [s, e.id]])
		for m in Encounters.data().get("meets", []):
			texts.append([m.get("text", ""), "기연 " + m.id])
			for c in m.choices:
				for k in ["win", "lose", "done"]:
					if c.has(k) and c[k] is Dictionary:
						texts.append([c[k].get("text", ""), "기연 %s %s" % [m.id, k]])
	var bad := []
	for t in texts:
		if t[0] == "":
			continue
		for q in WIDTHS:
			var many: int = await _try(t[0], int(q[0]), float(q[1]))
			if many > 60:
				bad.append("%s (%d · %d)" % [t[1], q[0], int(q[1])])
	print("[글 돌이] 글 %d · 끝없이 다시 그리는 것 %d%s" % [texts.size(), bad.size(), "" if bad.is_empty() else " — " + ", ".join(PackedStringArray(bad))])
	Game.quit(1 if not bad.is_empty() else 0)


func _try(t: String, sz: int, wd: float) -> int:
	if host != null:
		host.queue_free()
	host = Control.new()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(host)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(cc)
	var pc := PanelContainer.new()
	cc.add_child(pc)
	var v := VBoxContainer.new()
	pc.add_child(v)
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", sz)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(wd, 0)
	var c := [0, 0]
	l.draw.connect(func() -> void:
		c[0] += 1
		if c[0] > 200:
			l.hide())
	v.add_child(l)
	for i in 2:
		await get_tree().process_frame
		c[1] = maxi(c[1], c[0])
		c[0] = 0
	return c[1]
