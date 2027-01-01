extends SceneTree
## 지키는 성에서 장수가 몸소 말을 타고 나갔다 돌아온다(M4-12). 실제 단추(E)와 걸음 단추로 몬다.
##   godot --headless --path . --fixed-fps 60 --script tests/sortie_check.gd -- --jump battle --campaign defend --wall 60 --phase hold --ratio 0.65 --duel never --seed 3
const Bulwark = preload("res://src/battle/bulwark.gd")
var main
var n := 0
var bad := 0
var step := 0
var since := 0
var held := ""


func _initialize() -> void:
	main = load("res://src/main.tscn").instantiate() if ResourceLoader.exists("res://src/main.tscn") else load("res://main.tscn").instantiate()
	root.add_child(main)


func check(ok: bool, what: String, more := "") -> void:
	print("[나가기] %s %s %s" % ["맞음" if ok else "어긋남", what, more])
	bad += 0 if ok else 1


func _hold(a: String) -> void:
	if held == a:
		return
	if held != "":
		Input.action_release(held)
	if a != "":
		Input.action_press(a)
	held = a


func _next() -> void:
	step += 1
	since = n


func _process(_d: float) -> bool:
	var b = main.current if "current" in main else null
	if b == null or not "war" in b or b.war == null or b.war.siege == null or b.phase != "hold":
		return false
	n += 1
	var sg = b.war.siege
	var h = b.hero
	h.hp = h.max_hp
	var p: Vector2 = h.pos2()
	var t := (n - since) / 60.0
	match step:
		0:
			if n > 20:
				check(not h.riding(), "벽 위에서는 걸어서 시작")
				h.position = b.gpos(Vector2(0.5, -101.0), 0.0)
				_next()
		1:
			if h.riding() or t > 14.0:
				check(h.riding(), "마당에 내려서면 말이 와서 태운다", "%.1f초" % t)
				_next()
		2:
			if t > 0.5:
				check(sg.keys()[0][1] == "문 열고 나간다", "아래 줄의 단추", sg.keys()[0][1])
				check(not Bulwark.gate, "아직 닫혀 있다")
				b.pour()
				_next()
		3:
			h.yaw = 0.0
			b.cam_yaw = 0.0
			if t > 1.0:
				check(Bulwark.gate, "누르면 문이 열린다") if t < 1.03 else null
				h.vel = Vector2(0, 7)
				h.position = b.gpos(p + Vector2(-p.x * 0.05, 0.11), 0.0)
			if p.y > -66.0 or t > 9.0:
				check(p.y > -66.0 and h.riding(), "말을 탄 채 성 밖으로 나섰다", "(%.0f, %.0f)" % [p.x, p.y])
				_next()
		4:
			if p.y < -52.0:
				h.position = b.gpos(p + Vector2(0, 0.11), 0.0)
			if t > 6.0:
				check(not Bulwark.gate or sg._sally > 0.0, "나간 뒤 문이 닫힌다")
				check(h.riding(), "밖에서도 말 위")
				_next()
		5:
			if p.y > -72.0 and not Bulwark.gate or Bulwark.gate and p.y > -98.5:
				h.position = b.gpos(p + Vector2(-p.x * 0.05, -0.11), 0.0)
			if p.y < -98.0 or t > 12.0:
				check(p.y < -97.0, "문 앞에 서자 다시 열려 돌아왔다", "(%.0f, %.0f) %.1f초" % [p.x, p.y, t])
				_next()
		6:
			if t > 7.0:
				check(not Bulwark.gate, "돌아온 뒤 문이 닫힌다")
				h.position = b.gpos(Vector2(Bulwark.STAIR, -95.0), 0.0)
				_next()
		7:
			if t > 2.0:
				check(not h.riding(), "계단에서는 내린다")
				check(sg.opened == "", "성문은 깨지지 않았다")
				print("[나가기] 어긋남 %d" % bad)
				quit(1 if bad > 0 else 0)
	return false
