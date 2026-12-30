extends SceneTree
## 성을 치는 싸움의 안내가 바른말을 하는가(12/30 운영자의 영상에서 찾은 것): 성 밖이 비면 사다리가 곧 걸리나 · 마당에 내려서면 목표가 「성문 안쪽 빗장」인가 ·
## 거기 서면 문이 열리나 · 열린 뒤 충차가 문 앞을 비우나 · 목표가 옛말로 돌아가지 않나 · 갈대밭이 눈과 밟힌 자국을 아나.
##   godot --headless --path . --fixed-fps 60 --script tests/siege_spot.gd -- --jump battle --campaign siege --wall 60 --way wall --sky snow --phase hold --reeds --seed 3
var n := 0
var main
var bad := 0
var t0 := 0
var hooked := -1


func _initialize() -> void:
	main = load("res://src/main.tscn").instantiate() if ResourceLoader.exists("res://src/main.tscn") else load("res://main.tscn").instantiate()
	root.add_child(main)


func check(what: String, ok: bool, more := "") -> void:
	print("[공성 안내] %s %s %s" % ["맞음" if ok else "어긋남", what, more])
	if not ok:
		bad += 1


func _process(_d: float) -> bool:
	var b = main.current if "current" in main else null
	if b == null or not "war" in b or b.war == null or b.war.siege == null or b.phase != "hold":
		return false
	n += 1
	var sg = b.war.siege
	var h = b.hero
	h.hp = h.max_hp
	if n == 30:
		var m: ShaderMaterial = b.war.grand.blaze._rmat
		check("갈대밭이 눈을 안다", m.get_shader_parameter("snow") == 1.0 and m.get_shader_parameter("scar") != null)
		for u in b.war.army.alive_units(1):
			b.war.army.vanish(u)          # 성 밖도 벽 위도 비운다
		h.position = b.gpos(Vector2(0, -40), 0.0)
		t0 = n
	if hooked < 0 and sg.lads.any(func(l): return l.on):
		hooked = n - t0
	if n == 30 + 60 * 21:
		check("성 밖이 비면 사다리가 곧 걸린다(맨 뒤에서 떠나도)", hooked > 0 and hooked < 60 * 21, "%.1f초" % (hooked / 60.0))
		h.position = b.gpos(Vector2(-8, -106), 0.0)
	if n == 60 + 60 * 21:
		check("마당에서의 목표", "성문 안쪽" in b.objective, b.objective)
		check("마당에서의 표시", sg.marks().any(func(q): return q.at.distance_to(Vector2(0, -97.2)) < 1.0))
		check("아직 닫혀 있다", sg.opened == "")
		h.position = b.gpos(Vector2(0.4, -97.4), 0.0)
	if n == 60 + 60 * 24:
		check("성문 안쪽에 서면 열린다", sg.opened == "wall", sg.opened)
	if n == 60 + 60 * 33:
		check("충차가 문 앞을 비운다", sg.ram.z > -60.0, "x %.1f z %.1f" % [sg.ram.x, sg.ram.z])
		check("열린 뒤의 목표", not "사다리" in b.objective and b.objective != "", b.objective)
		print("[공성 안내] 어긋남 %d" % bad)
		quit(1 if bad > 0 else 0)
	return false
