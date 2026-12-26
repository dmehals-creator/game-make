extends SceneTree
## 게임 엔진(Godot)과 그 안에 든 부품의 사용 허락 글을 파일 하나로 쓴다. 시험판을 묶을 때 licenses 폴더에 넣는다(.github/workflows/build.yml).
##   godot --headless --path . --script tools/licenses.gd -- --out 폴더
## 글은 엔진이 스스로 지니고 있는 것(Engine.get_license_text · get_copyright_info · get_license_info)이라, 엔진 판을 올려도 늘 맞는다.
## MIT 허락은 "이 글을 함께 줄 것"이 조건이다: https://docs.godotengine.org/en/stable/about/complying_with_licenses.html

const NAME := "LICENSE-GodotEngine.txt"
const LINE := "--------------------------------------------------------------------------------"


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--out")
	if i < 0 or i + 1 >= args.size():
		push_error("쓸 폴더를 주세요: -- --out 폴더")
		quit(1)
		return
	var dir := args[i + 1]
	DirAccess.make_dir_recursive_absolute(dir)
	var text := body()
	# 엔진의 글이 비어 있거나 반쪽이면 묶지 않게 한다
	for must: String in ["Godot Engine contributors", "The FreeType Project", "Mbed TLS", "Apache License", "Permission is hereby granted"]:
		if not text.contains(must):
			push_error("사용 허락 글에 '%s'이 없습니다" % must)
			quit(1)
			return
	var f := FileAccess.open(dir.path_join(NAME), FileAccess.WRITE)
	if f == null:
		push_error("쓸 수 없습니다: " + dir.path_join(NAME))
		quit(1)
		return
	f.store_string(text)
	f.close()
	print("사용 허락: %s · 부품 %d · 허락 %d가지 · %d글자" % [dir.path_join(NAME), Engine.get_copyright_info().size(), Engine.get_license_info().size(), text.length()])
	quit()


func body() -> String:
	var v := Engine.get_version_info()
	var out := PackedStringArray()
	out.append("게임 엔진: Godot Engine %d.%d.%d — https://godotengine.org/license" % [v.major, v.minor, v.patch])
	out.append("This game uses Godot Engine, available under the following license:\n")
	out.append(Engine.get_license_text().strip_edges() + "\n")
	out.append(LINE)
	out.append("엔진 안에 든 부품과 그 사용 허락 / Third-party components in Godot Engine")
	out.append(LINE + "\n")
	for c: Dictionary in Engine.get_copyright_info():
		out.append(str(c.name))
		for p: Dictionary in c.parts:
			for who: String in p.copyright:
				out.append("    Copyright (c) " + who)
			out.append("    License: " + str(p.license))
		out.append("")
	var all := Engine.get_license_info()
	for id: String in all:
		out.append(LINE)
		out.append("License: " + id)
		out.append(LINE + "\n")
		out.append(str(all[id]).strip_edges() + "\n")
	return "\n".join(out).replace("\r\n", "\n") + "\n"
