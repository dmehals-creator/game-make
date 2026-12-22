extends Node
## 자동 시험 봇: 한신을 조작해 핵심 전장 5분을 끝까지 한다.
## 실행: godot --headless --path . --fixed-fps 60 -- --autotest [--seed N] [--shots 폴더]
## 승리하면 종료 코드 0, 지거나 시간이 넘으면 1. 단계마다 기록을 찍는다.

const LIMIT := 600.0

var main: Node
var battle = null
var t := 0.0
var _press_cd := 0.0
var _plan: Array = []
var _last_phase := ""
var _phase_log := {}
var _shots_dir := ""
var _shot_marks := {}
var _ult_used := 0
var _parry_try := 0
var _decisions := {}
var _dodged := {}
var _serial := 0
var _last_pat_t := 99.0


## 부장이 새 공격을 시작할 때마다 번호가 하나씩 늘어난다
func _attack_serial(o) -> int:
	if o.t < _last_pat_t:
		_serial += 1
	_last_pat_t = o.t
	return _serial


func _ready() -> void:
	process_physics_priority = -100
	var sd := Game.arg_value("--seed", "")
	if sd != "":
		seed(int(sd))
	_shots_dir = Game.arg_value("--shots", "")
	if _shots_dir != "":
		DirAccess.make_dir_recursive_absolute(_shots_dir)
	print("[봇] 시작")


func note(s: String) -> void:
	print("[봇 %6.1f초] %s" % [t, s])


func _physics_process(delta: float) -> void:
	t += delta
	if t > LIMIT:
		note("실패: 시간 초과 (단계 %s)" % (battle.phase if battle != null else "?"))
		Game.quit(1)
		set_physics_process(false)
		return
	if battle == null or not is_instance_valid(battle):
		return
	var h = battle.hero
	if battle.phase != _last_phase:
		_last_phase = battle.phase
		_phase_log[_last_phase] = t
		note("단계 → %s · 처치 %d · 체력 %d · 한군 %d · 조군 %d" % [_last_phase, h.kills, int(h.hp), battle.crowd.alive_count(0), battle.crowd.alive_count(1)])
	_shots()
	var press := []
	var hold := []
	var move := Vector2.ZERO
	_press_cd = maxf(0.0, _press_cd - delta)
	match battle.phase:
		"signal_ready":
			press.append("interact")
		"hold", "chase":
			var r := _fight(h, delta)
			move = r[0]
			press = r[1]
			hold = r[2]
	h.bot = {"move": move, "press": press, "hold": hold}


## 돌려줌: [이동(화면 기준 입력), 누른 버튼들, 누르고 있는 버튼들]
func _fight(h, delta: float) -> Array:
	var press := []
	var hold := []
	var p: Vector2 = h.pos2()
	var target = null
	# 쇠뇌 예고 원 안이면 밖으로 빠져나간다
	for v in battle.volleys:
		var vp: Vector2 = v["pos"]
		var vd := p.distance_to(vp)
		if vd < 5.0:
			var out := (p - vp).normalized() if vd > 0.1 else Vector2(1, 0)
			if float(v["t"]) < 0.3:
				return [_to_input(out, h.cam_yaw), ["dodge"], []]
			return [_to_input(out, h.cam_yaw), [], []]
	# 극병 찌르기 띠 안이면, 내지르기 직전에 옆으로 피하거나(셋) 막는다(하나)
	for th in battle.thrusts:
		if th["done"]:
			continue
		var rel: Vector2 = p - th["o"]
		var dir: Vector2 = th["dir"]
		var along := rel.dot(dir)
		var side := rel.x * dir.y - rel.y * dir.x
		if along > -0.6 and along < battle.THRUST_LEN + 0.4 and absf(side) < battle.THRUST_W + 0.4:
			var left: float = battle.THRUST_WIND - float(th["t"])
			var key := "thrust_%d_%d" % [int(th["i"]), int(float(th["o"].x) * 10.0)]
			if not _decisions.has(key):
				_parry_try += 1
				_decisions[key] = "guard" if _parry_try % 4 == 0 else "dodge"
			var out := Vector2(dir.y, -dir.x) * (1.0 if side >= 0.0 else -1.0)
			if _decisions[key] == "guard":
				if left < 0.2:
					return [Vector2.ZERO, [], ["guard"]]
			elif left < 0.22 and not _dodged.has(key):
				_dodged[key] = true
				return [_to_input(out, h.cam_yaw), ["dodge"], []]
	# 체력이 낮으면 가까운 주먹밥
	if h.hp < h.max_hp * 0.55 and battle.foods.size() > 0:
		var bf = null
		var bfd := 30.0
		for f in battle.foods:
			var fp := Vector2(f["node"].position.x, f["node"].position.z)
			if fp.distance_to(p) < bfd:
				bfd = fp.distance_to(p)
				bf = fp
		if bf != null:
			return [_to_input((bf - p).normalized(), h.cam_yaw), [], []]
	var o = battle.officer
	var officer_busy := false
	if o != null and not o.dead:
		target = o.pos2()
		# 부장의 예고를 보면 공격을 멈추고, 맞는 순간에 막아 받아치거나 피한다
		if o.state == "attack":
			var pat: Dictionary = o.PATTERNS[o._pattern]
			for hit in pat["hits"]:
				var dt: float = float(hit[0]) - o.t
				if dt > -0.05 and dt < 0.45 and p.distance_to(o.pos2()) < 5.0:
					officer_busy = true
				if dt > 0.0 and dt < 0.14 and p.distance_to(o.pos2()) < 4.5:
					# 공격 한 번마다 한 가지만: 네 번 중 세 번은 막아 받아치기, 한 번은 피하기
					var key := "%s_%d_%d" % [o._pattern, int(o.t * 0.0), int(float(hit[0]) * 100.0)]
					key += "_" + str(_attack_serial(o))
					if not _decisions.has(key):
						_parry_try += 1
						_decisions[key] = "dodge" if _parry_try % 4 == 0 else "guard"
					if _decisions[key] == "dodge":
						if not _dodged.has(key):
							_dodged[key] = true
							press.append("dodge")
					else:
						hold.append("guard")
			if officer_busy and hold.is_empty() and press.is_empty():
				hold.append("guard_wait")
				return [Vector2.ZERO, press, hold]
	if target == null:
		var best = null
		var bd := 1e9
		for j in battle.crowd.query(p, 40.0, 1):
			if battle.crowd.state[j] == battle.crowd.S_ROUT and battle.phase == "hold":
				continue
			var d: float = battle.crowd.pos[j].distance_squared_to(p)
			if d < bd:
				bd = d
				best = battle.crowd.pos[j]
		target = best
	if target == null:
		return [Vector2.ZERO, press, hold]
	var to: Vector2 = target - p
	var dist := to.length()
	var move := Vector2.ZERO
	if dist > 2.3:
		move = _to_input(to.normalized(), h.cam_yaw)
	if dist < 3.2 and _press_cd <= 0.0 and hold.is_empty():
		if h.momentum >= 100.0 and battle.crowd.query(p, 8.0, 1).size() >= 6:
			press.append("ultimate")
			_ult_used += 1
			_press_cd = 0.6
		elif _plan.is_empty():
			var plans := [["light", "light", "light", "light"], ["light", "light", "heavy"], ["light", "heavy"], ["light", "light", "light", "heavy"], ["heavy"], ["light", "light", "light", "light", "heavy"]]
			_plan = plans[randi() % plans.size()].duplicate()
		if not _plan.is_empty() and not "ultimate" in press:
			press.append(_plan.pop_front())
			_press_cd = 0.16
	if battle.phase == "hold" and randf() < 0.002:
		press.append("cmd_charge")
	# 동료의 필살기: 기운이 차고 둘레에 적이 몰려 있거나 적장이 가까우면 부른다
	for k in battle.allies.size():
		var a = battle.allies[k]
		if a.can_skill() and (battle.crowd.query(p, 9.0, 1).size() >= 9 or (o != null and not o.dead and dist < 8.0)):
			press.append("ally_%d" % (k + 1))
			break
	# 한군 쇠뇌: 앞쪽에 조군이 몰려 있으면 쏜다
	if battle.han_volley_cd <= 0.0 and battle.crowd.query(p + h.forward2() * 11.0, 5.5, 1).size() >= 8:
		press.append("cmd_volley")
	return [move, press, hold]


## 세계 방향 → 왼쪽 스틱 입력(카메라 기준). hero._world_dir의 거꾸로.
func _to_input(w: Vector2, cam_yaw: float) -> Vector2:
	var f := Vector2(-sin(cam_yaw), -cos(cam_yaw))
	var r := Vector2(-f.y, f.x)
	return Vector2(w.dot(r), -w.dot(f))


func _shots() -> void:
	if _shots_dir == "":
		return
	var ph: String = battle.phase
	var pt: float = battle.phase_t
	var h = battle.hero
	var act_name := String(h.act.get("name", "")) if h.state == "action" else ""
	# 사진마다 조건을 따로 본다(앞 조건이 계속 참이어도 뒤 사진을 놓치지 않게)
	var conds := {
		"01_intro": ph == "intro" and pt > 1.6,
		"02_hold": ph == "hold" and pt > 14.0,
		"03_heavy": ph == "hold" and pt > 20.0 and act_name in ["h1", "h2", "h3", "h4", "ult"] and float(h.act_t) > 0.12,
		"03b_assault": ph == "hold" and battle.assault_done and battle.crowd.alive_count(1) > 200,
		"04_flags": ph == "flags" and pt > 3.6 and pt < 4.6,
		"04b_turn": ph == "flags" and pt > 5.9 and pt < 6.4,
		"04c_rout": ph == "flags" and pt > 7.3,
		"05_officer": ph == "chase" and battle.officer != null and pt > 9.0,
		"03c_thrust": ph == "hold" and _thrust_showing(),
		"07_melee": _in_the_thick(),
	}
	# --shots-want 이름: 그 사진 한 장만 찍고 끝낸다
	var only := Game.arg_value("--shots-want", "")
	for want in conds:
		if only != "" and want != only:
			continue
		if conds[want] and not _shot_marks.has(want):
			_shot_marks[want] = true
			await _take(want)
			if only != "":
				Game.quit(0)
			return


## 한창 싸우는 순간: 한신의 큰 기술이 막 들어갔고 둘레에 적이 많다. --shots-after 초 뒤부터 본다.
## --no3d를 함께 주면 그 시간 직전까지는 입체 그림 없이 빨리 흘려 보낸다
func _in_the_thick() -> bool:
	var after := float(Game.arg_value("--shots-after", "20"))
	if get_viewport().disable_3d and battle.time > after - 1.5:
		get_viewport().disable_3d = false
	if not battle.phase in ["hold", "chase"] or battle.time < after:
		return false
	var h = battle.hero
	var near := 0
	for i in battle.crowd.count:
		if battle.crowd.team[i] == 1 and battle.crowd.hp[i] > 0.0 and battle.crowd.pos[i].distance_to(h.pos2()) < 7.0:
			near += 1
	var act_name := String(h.act.get("name", "")) if h.state == "action" else ""
	return near >= 14 and act_name in ["h2", "h3", "h4", "ult"] and float(h.act_t) > 0.2


## 극병 찌르기 예고가 한신 가까이에서 반쯤 차올랐는가
func _thrust_showing() -> bool:
	for th in battle.thrusts:
		if not th["done"] and float(th["t"]) > 0.45 and battle.hero.pos2().distance_to(th["o"]) < 5.0:
			return true
	return false


func _take(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_shots_dir.path_join(name + ".png"))
	note("사진: " + name)


func on_finished(result: Dictionary) -> void:
	note("끝: %s" % str(result))
	print("---- 결과 ----")
	print("승리 %s · 등급 %s · 시간 %d초 · 처치 %d · 받아치기 %d · 받은 피해 %d · 한군 생존 %d · 대기술 %d번" % [
		str(result.win), result.grade, int(result.time), result.kills, result.parries, result.damage, result.han_alive, _ult_used])
	print("단계 시각: %s · 가장 긴 이어 베기 %d" % [str(_phase_log), int(result.get("streak", 0))])
	for a in result.get("allies", []):
		print("동료 %s · 처치 %d · 필살기 「%s」 %d번 · 쓰러짐 %d번 · 맞은 것 %d" % [a.name, a.kills, a.skill, a.skills, a.downs, int(a.hurt)])
	print("맞은 기록: %s · 받아치기 시도 %d · 쇠뇌로 쓰러뜨림 %d" % [str(battle.hit_stats), _parry_try, int(result.get("volley_kills", 0))])
	if _shots_dir != "":
		await _take("06_result")
	Game.quit(0 if result.win else 1)
