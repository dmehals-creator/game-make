extends SceneTree
## 저장이 깨지지 않는지: 쓰다가 멈춘 저장(정전 · 꺼짐)이 있어도 먼저 있던 판이 열리는지.
##   godot --headless --path . --script tests/save_check.gd      문제가 없으면 종료 코드 0

var bad := 0


func _init() -> void:
	for id in World.SCENARIOS:
		_check(id)
	print("[저장] 시대 %d곳 · 문제 %d" % [World.SCENARIOS.size(), bad])
	quit(1 if bad > 0 else 0)


func _ok(cond: bool, what: String) -> void:
	if not cond:
		bad += 1
		print("[저장] 문제: ", what)


func _check(id: String) -> void:
	var slot := "check_" + id
	var path := World.SAVE_DIR + slot + ".sav"
	for p in [path, path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	var w := World.new_game(id, 7)
	Turn.start(w)
	_ok(w.save(slot), id + ": 저장하지 못함")
	_ok(not FileAccess.file_exists(path + ".tmp"), id + ": 쓰던 파일이 남음")
	_ok(_same(World.load_slot(slot), w), id + ": 불러온 판이 다름")
	var whole := FileAccess.get_file_as_bytes(path)
	# 저장 위에 다시 저장
	w.month = w.month % 12 + 1
	_ok(w.save(slot) and _same(World.load_slot(slot), w), id + ": 덮어쓴 판이 다름")
	# 쓰다가 꺼짐: 반쪽짜리 새 파일이 있어도 먼저 있던 판이 열린다
	_put(path + ".tmp", whole.slice(0, whole.size() / 2))
	_ok(_same(World.load_slot(slot), w), id + ": 반쪽 파일에 먼저 있던 판을 잃음")
	# 자리를 바꾸던 그때 꺼짐: 새 파일만 온전히 남았으면 그것을 연다
	_put(path + ".tmp", whole)
	DirAccess.remove_absolute(path)
	var o := World.load_slot(slot)
	_ok(o != null and o.now() != w.now(), id + ": 새 파일만 남은 판을 열지 못함")
	DirAccess.remove_absolute(path + ".tmp")
	_ok(World.load_slot(slot) == null, id + ": 없는 저장이 열림")


func _put(path: String, b: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(b)
	f.close()


func _same(a: World, b: World) -> bool:
	return a != null and var_to_str(a.to_dict()) == var_to_str(b.to_dict())
