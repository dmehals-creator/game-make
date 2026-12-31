extends SceneTree
## 저장이 깨지지 않는지: 쓰다가 멈춘 저장(정전 · 꺼짐)이 있어도 먼저 있던 판이 열리는지.
##   godot --headless --path . --script tests/save_check.gd      문제가 없으면 종료 코드 0

var bad := 0


func _init() -> void:
	for id in World.SCENARIOS:
		_check(id)
	_many()
	print("[저장] 시대 %d곳 · 문제 %d" % [World.SCENARIOS.size(), bad])
	quit(1 if bad > 0 else 0)


## 저장 여러 개(saves.gd): 목록에 적힌 것이 그 판과 같은지 · 옛 저장도 보이는지 · 새 자리 · 지우기 · 밀려난 판
func _many() -> void:
	var dir := World.SAVE_DIR
	DirAccess.make_dir_recursive_absolute(dir)
	var stay := {}          # 이 컴퓨터에 있던 저장은 건드리지 않는다
	for f in DirAccess.get_files_at(dir):
		stay[f] = true
	var olds := Array(DirAccess.get_files_at("res://tests/saves/")).filter(func(f): return f.ends_with(".sav"))
	var t0 := Time.get_ticks_msec()
	for f in olds:
		var slot := Saves.fresh()
		_ok(slot != "" and not Saves.has(slot), f + ": 새 자리가 비어 있지 않음")
		_put(dir + slot + ".sav", FileAccess.get_file_as_bytes("res://tests/saves/" + f))
		var x := Saves.peek(slot)
		var w := World.load_slot(slot)
		_ok(w != null and not x.is_empty(), f + ": 목록에 보이지 않음")
		if w != null and not x.is_empty():
			var ps := w.provs_of(w.player).filter(func(p): return not w.provs[p].offmap)
			_ok(x.kind == "hand" and x.fid == w.player and x.era == w.start_id and x.now == w.now() and x.old == w.old and x.lord == w.lord(w.player) and x.who == w.cname(x.lord) and x.lands == ps.size(), "%s: 목록의 글이 다름 %s" % [f, x])
			_ok(Eras.info(x.era).has("name"), f + ": 시작한 해의 이름이 없음")
	var ms := Time.get_ticks_msec() - t0
	var a := Saves.list()
	_ok(a.size() >= olds.size(), "목록이 모자람 %d" % a.size())
	for i in range(1, a.size()):
		_ok(int(a[i - 1].at) >= int(a[i].at), "늦게 한 저장이 위에 오지 않음")
	# 갈래: 지금까지의 한 자리(save1)도 손으로 한 저장으로 보이고, 지난 달들은 보이지 않는다
	for q in [["save1", "hand"], ["save1_xingyang_chu", "hand"], ["hand_12", "hand"], ["auto", "auto"], ["auto_hanzhong_qi", "auto"], ["kept_hanzhong", "kept"], ["past_hanzhong_2470", ""], ["check_hanzhong", ""]]:
		_ok(Saves.kind_of(q[0]) == q[1], "%s의 갈래가 %s" % q)
	# 밀려난 판: 새로 시작하기 전에 옮겨 두고, 하던 판도 남긴다
	var w1 := World.new_game("xingyang", 5, "zhao")
	Turn.start(w1)
	var id := w1.slot_id()
	if not Saves.has("auto_" + id) and not Saves.has("kept_" + id):
		w1.save_month()
		Saves.keep_auto(id)
		_ok(not Saves.has("kept_" + id), "첫 달뿐인 판을 밀려난 판으로 남김")
		w1.month += 1
		w1.save_month()
		Saves.keep_auto(id)
		_ok(Saves.peek("kept_" + id).get("kind", "") == "kept" and _same(World.load_slot("kept_" + id), w1), "저절로 한 저장이 밀려난 판으로 남지 않음")
		w1.month += 1
		Saves.keep(w1)
		_ok(int(Saves.peek("kept_" + id).now) == w1.now(), "하던 판이 밀려난 판으로 남지 않음")
		w1.ended = "defeat"
		w1.month += 1
		Saves.keep(w1)
		_ok(int(Saves.peek("kept_" + id).now) == w1.now() - 1, "끝난 판이 밀려난 판을 덮음")
	_ok(not Saves.erase("past_hanzhong_1") and not Saves.erase("hand_none"), "없는 저장을 지움")
	# 깨진 파일은 목록에 나오지 않고, 목록을 멈추지도 않는다
	_put(dir + "hand_40.sav", PackedByteArray([1, 2, 3]))
	_ok(Saves.peek("hand_40").is_empty() and Saves.list().size() == a.size() + (1 if Saves.has("kept_" + id) and not stay.has("kept_%s.sav" % id) else 0) + (1 if Saves.has("auto_" + id) and not stay.has("auto_%s.sav" % id) else 0), "깨진 파일이 목록에 나옴")
	for f in DirAccess.get_files_at(dir):
		if not stay.has(f):
			DirAccess.remove_absolute(dir + f)
	print("[저장] 옛 저장 %d개를 목록으로 읽는 데 하나에 %.1fms(여는 것까지)" % [olds.size(), float(ms) / maxi(1, olds.size())])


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
