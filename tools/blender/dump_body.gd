extends SceneTree
## 영웅의 몸을 블렌더로 넘길 자료(json)로 내보낸다: 겉면마다의 격자와 정점의 자리 · 무늬 · 겉면 좌표 · 빛깔 · 뼈 무게.
## 실행: godot --headless --path . --script tools/blender/dump_body.gd -- --hero hanxin --out 폴더/hanxin.json


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var id := "hanxin"
	var out := "user://body.json"
	var dyes := {}          # --dye 표.json: 빛깔만 바꾸어(dye.gd)
	for i in a.size():
		if a[i] == "--hero":
			id = a[i + 1]
		elif a[i] == "--out":
			out = a[i + 1]
		elif a[i] == "--dye":
			dyes = load("res://tools/blender/dye.gd").table(a[i + 1])
	await process_frame
	var M = load("res://src/render/mannequin.gd")
	var doll = load("res://src/hero/doll.gd").new()
	var worn: Dictionary = load("res://src/hero/heroes.gd").look(id)
	if dyes.has(id):
		load("res://tools/blender/dye.gd").put(worn, dyes[id])
	var l: Dictionary = doll.body_look(worn)
	doll.free()
	l["dump"] = true
	l = M._look_defaults(l)
	var o: Dictionary = load("res://src/render/regalia.gd").dress(M.new(), l)
	var d := {"net": bool((l.get("wear", {}) as Dictionary).get("net", false)), "mail": String((l.get("wear", {}) as Dictionary).get("lace", "")), "rim": String((l.get("wear", {}) as Dictionary).get("rim", "")), "parts": o["parts"], "i": o["i"], "p": o["p"], "b": o["b"], "w": o["w"], "v": [], "n": [], "c": [], "uv": []}
	for k in (o["v"] as Array).size():
		var v: Vector3 = o["v"][k]
		var n: Vector3 = o["n"][k]
		var c: Color = o["c"][k]
		var u: Vector2 = (o["uv"] as Dictionary).get(k, Vector2.ZERO)
		d["v"].append([v.x, v.y, v.z])
		d["n"].append([n.x, n.y, n.z])
		d["c"].append([c.r, c.g, c.b, c.a])
		d["uv"].append([u.x, u.y])
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "", true, true))
	f.close()
	print("정점 ", d["v"].size(), " 삼각형 ", d["i"].size() / 3, " 겉면 ", d["parts"].size())
	M.clear()
	quit()
