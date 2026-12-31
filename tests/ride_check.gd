extends SceneTree
## 말 탄 싸움(12/31 운영자의 말: 「영웅들은 전장 시작할 때도 거의 다 말에 타 있어야 되지 않아?」). 봇에게 한 판을 맡기고 0.1초마다 본다.
##   · 들판이든 성 밖이든 영웅과 부장이 모두 말을 탄 채 시작한다
##   · 탄 사람의 엉덩이는 안장 높이에, 걸을 때의 몸은 땅에 곧게 선다(떨어지고 · 내리고 · 다시 타는 사이는 빼고)
##   · 떨어지거나 내린 사람은 언제까지나 걷지 않는다: 둘레가 비면 말이 돌아온다
##   · 성벽 밑과 벽 위에서는 아무도 말을 타지 않는다. 말끼리 오래 겹치지 않는다
##   godot --headless --path . --fixed-fps 60 --script tests/ride_check.gd -- --autotest --fast --bot plan --campaign field --duel never --seed 3
const Bulwark = preload("res://src/battle/bulwark.gd")
const BACK_SEC := 26.0             # 말을 탈 수 있는 자리에서 이보다 오래 걷지 않는다
const OVERLAP := 0.55              # 두 말의 몸이 이보다 가까우면 겹쳤다
const OVERLAP_MOST := 0.06

var main
var acc := 0.0
var begun := false
var bad := 0
var done := false
var rode := 0.0
var walked := 0.0
var foot := {}                     # 사람 → 탈 수 있는 자리에서 걸은 시간
var longest := 0.0
var wrong := {}                    # 어긋난 것 → 횟수(처음 것의 자세한 모습)
var pairs := 0
var over := 0
var most := {"throws": 0, "trod": 0}


func _initialize() -> void:
	main = load("res://src/main.tscn").instantiate() if ResourceLoader.exists("res://src/main.tscn") else load("res://main.tscn").instantiate()
	root.add_child(main)


func _say(ok: bool, what: String) -> void:
	print("[말] %s %s" % ["맞음" if ok else "어긋남", what])
	bad += 0 if ok else 1


func _miss(k: String, how: String) -> void:
	if not wrong.has(k):
		wrong[k] = [0, how]
	wrong[k][0] += 1


func _process(d: float) -> bool:
	var b = main.current if "current" in main else null
	if done or b == null or not "war" in b or b.war == null:
		return false
	if b.phase in ["victory", "defeat"]:
		done = true
		_end(b)
		return false
	if not b.phase in ["hold", "chase"] or b.duel != null and b.duel.on or b.cine_cam:
		return false
	var who: Array = [b.hero] + b.allies
	if not begun:
		begun = true
		_say(who.all(func(w): return w.riding()), "모두 말을 탄 채 시작한다(%d명)" % who.size())
	acc += d
	if acc < 0.1:
		return false
	for w in who:
		_look(b, w, acc)
	if b.officer != null and not b.officer.dead and not b.officer.gone:
		_look(b, b.officer, acc)
	_apart(who + ([b.officer] if b.officer != null and not b.officer.dead else []))
	acc = 0.0
	return false


func _look(b, w, dt: float) -> void:
	var name: String = "영웅" if w == b.hero else ("적장" if w == b.officer else String(w.title))
	var h = w.horse
	var p: Vector2 = w.pos2()
	var ground: float = b.ground_y(p)
	var hip: Vector3 = w.doll.global_transform * Vector3(0, w.doll.hips_base, 0)
	if not (is_finite(hip.x) and is_finite(hip.y) and is_finite(hip.z)):
		_miss("셈이 깨졌다", name)
		return
	if h == null:
		return
	var state: String = w.state
	if h.mode == h.ON:
		if w == b.hero:
			rode += dt
		foot[w] = 0.0
		var up: float = hip.y - ground - h.hop
		if up < 1.15 or up > 2.75 or Vector2(hip.x, hip.z).distance_to(p) > 1.0:
			_miss("안장에서 벗어났다", "%s %s 높이 %.2f · 옆 %.2f" % [name, state, up, Vector2(hip.x, hip.z).distance_to(p)])
		if b.crowd.walls and (Bulwark.zone(p) != 0 or p.y < Bulwark.Z + 15.5):
			_miss("성벽에서 말을 탔다", "%s (%.0f, %.0f)" % [name, p.x, p.y])
	elif h.mode in [h.FOOT, h.COMING]:
		if w == b.hero:
			walked += dt
		if not state in ["dead", "down"]:
			var y: Vector3 = w.doll.global_transform.basis.y.normalized()
			if y.y < 0.80 or absf(w.doll.global_position.y - ground) > 1.9 and not state in ["skill", "assist"]:
				_miss("걷는 몸이 기울었다", "%s %s 곧기 %.2f · 높이 %.2f" % [name, state, y.y, w.doll.global_position.y - ground])
		if w != b.officer and b.may_ride(p, false) and not state in ["dead", "down"]:
			foot[w] = float(foot.get(w, 0.0)) + dt
			longest = maxf(longest, foot[w])
	most.throws = maxi(most.throws, h.throws)
	most.trod = maxi(most.trod, h.trod)


func _apart(who: Array) -> void:
	var on := who.filter(func(w): return w.riding())
	for i in on.size():
		for j in range(i + 1, on.size()):
			var gap: Vector2 = on[j].pos2() - on[i].pos2()
			pairs += 1
			var near := 9.0
			for u in [-0.9, 0.0, 0.9]:
				for v in [-0.9, 0.0, 0.9]:
					near = minf(near, (gap + on[j].horse.dir() * v - on[i].horse.dir() * u).length())
			if near < OVERLAP:
				over += 1


func _end(b) -> void:
	for k in wrong:
		_say(false, "%s %d번 — %s" % [k, wrong[k][0], wrong[k][1]])
	_say(rode > 20.0 or b.crowd.walls and rode > 3.0, "영웅이 말을 탄 채 싸웠다(%.0f초, 걸어서 %.0f초)" % [rode, walked])
	_say(longest < BACK_SEC, "떨어지거나 내린 사람에게 말이 돌아온다(가장 오래 걸은 것 %.0f초)" % longest)
	_say(over <= pairs * OVERLAP_MOST, "말끼리 겹치지 않는다(%d번 가운데 %d번)" % [pairs, over])
	if not b.crowd.walls:
		_say(most.trod > 0, "달리는 말이 적을 밀쳤다(가장 많은 사람 %d번 · 떨어짐 %d번)" % [most.trod, most.throws])
	print("[말] %s" % ("통과" if bad == 0 else "실패 %d" % bad))
	quit(0 if bad == 0 else 1)
