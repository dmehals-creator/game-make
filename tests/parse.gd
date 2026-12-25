extends Node
## 스크립트를 모두 읽어 본다: 글자 하나 틀린 것도 게임을 켜기 전에 안다(약 5초).
##   godot --headless --path . res://tests/parse.tscn
## 못 읽는 것이 있으면 종료 코드 1

func _ready() -> void:
	var n := 0
	var bad := 0
	var todo := ["res://src", "res://tests"]
	while not todo.is_empty():
		var dir: String = todo.pop_back()
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				n += 1
				var s = load(dir.path_join(f))
				if s == null or not s.can_instantiate():
					bad += 1
					print("못 읽음: ", dir.path_join(f))
		for d in DirAccess.get_directories_at(dir):
			todo.append(dir.path_join(d))
	print("[읽기] 스크립트 %d개 · 못 읽음 %d" % [n, bad])
	Game.quit(0 if bad == 0 else 1)
