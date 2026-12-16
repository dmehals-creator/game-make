extends Node3D
## 핵심 전장 5분 — 정형의 클라이맥스를 줄인 판
## 강가에서 버티기(조의 진이 빌 때까지) → 신호 → 붉은 깃발 → 무너지는 조군 추격 → 조나라 부장 → 승리

signal finished(result: Dictionary)

const Battlefield = preload("res://src/battle/battlefield.gd")
const Crowd = preload("res://src/battle/crowd.gd")
const Hero = preload("res://src/hero/hero.gd")
const Officer = preload("res://src/battle/officer.gd")
const Fx = preload("res://src/battle/fx.gd")
const Hud = preload("res://src/ui/hud.gd")

var field: Node3D
var crowd: Node3D
var hero: Node3D
var officer = null
var fx: Node3D
var hud: CanvasLayer
var cam: Camera3D
var post_mat: ShaderMaterial

var cam_yaw := 0.0
var cam_pitch := -0.4
var cam_dist := 9.5
var cam_focus := Vector3.ZERO
var cine_cam := false
var cine_pos := Vector3.ZERO
var cine_look := Vector3.ZERO
var fixed_cam := PackedFloat64Array()

var phase := ""
var phase_t := 0.0
var time := 0.0
var meter := 0.0
var meter_label := ""
var objective := ""
var hint := ""
var show_hud := true
var waves: Array = []
var result := {}
var flag_order: Array = []
var flags_done := 0
var _ended := false
var _post_flash := 0.0
var volley_cd := 9.0
var foods: Array = []
var hit_stats := {}
var volleys: Array = []


func _ready() -> void:
	Game.reset_time()
	field = Battlefield.new()
	add_child(field)
	crowd = Crowd.new()
	add_child(crowd)
	crowd.setup([760, 760, 8])
	crowd.han_bonus = 1.35
	_spawn_armies()
	crowd.make_flags()
	crowd.soldier_killed.connect(_on_killed)
	crowd.hero_struck.connect(_on_hero_struck)
	hero = Hero.new()
	hero.battle = self
	add_child(hero)
	hero.position = Vector3(0, 0, 8.0)
	hero.yaw = PI
	hero.died.connect(_on_hero_died)
	crowd.hero = hero
	fx = Fx.new()
	add_child(fx)
	cam = Camera3D.new()
	cam.fov = 58.0
	cam.near = 0.2
	cam.far = 700.0
	add_child(cam)
	cam.current = true
	post_mat = add_post(cam)
	hud = Hud.new()
	hud.battle = self
	add_child(hud)
	cam_focus = hero.position + Vector3(0, 1.6, 0)
	var cv := Game.arg_value("--cam", "")
	if cv != "":
		fixed_cam = cv.split_floats(",")
	_set_phase("intro")
	var jp := Game.arg_value("--phase", "")
	if jp == "hold":
		_set_phase("hold")
	elif jp == "flags":
		_set_phase("hold")
		meter = 100.0
		_set_phase("flags")
	elif jp == "chase":
		_set_phase("hold")
		for s in crowd.sq_team.size():
			if crowd.sq_team[s] == Crowd.ZHAO:
				crowd.sq_morale[s] = -1.0
		_set_phase("chase")
		phase_t = 5.9
	if not Game.has_arg("--autotest") and not Game.has_arg("--shot"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.reset_time()


## 한군: 강을 등진 선봉(배수진, 사기가 30 밑으로 떨어지지 않음). 조군: 세 차례로 밀려옴.
func _spawn_armies() -> void:
	for k in 8:
		var x := -28.0 + k * 8.0
		var s: int = crowd.add_squad(Crowd.HAN, k % 2, Vector2(x, 12.5), PI, 5, 5, 55.0, 4.0)
		crowd.sq_floor[s] = 30.0
	waves = [
		{"t": 0.0, "z": -26.0, "n": 6, "done": false},
		{"t": 40.0, "z": -62.0, "n": 6, "done": false},
		{"t": 80.0, "z": -62.0, "n": 6, "done": false},
		{"t": 120.0, "z": -62.0, "n": 6, "done": false},
	]
	_spawn_wave(waves[0])


func _spawn_wave(w: Dictionary) -> void:
	w["done"] = true
	var n: int = w["n"]
	for k in n:
		var x := -30.0 + k * (60.0 / maxf(1.0, n - 1)) + randf_range(-2.0, 2.0)
		var z: float = float(w["z"]) - randf_range(0.0, 6.0)
		var s: int = crowd.add_squad(Crowd.ZHAO, k % 2, Vector2(x, z), 0.0, 5, 5, 68.0, 4.0)
		crowd.sq_mode[s] = Crowd.M_ADVANCE
		crowd.sq_goal[s] = Vector2(x * 0.85, 10.0)
	if crowd.flag_cloth != null:
		_rebuild_flags()
	if phase == "hold" and float(w["t"]) > 0.0:
		hud.banner("조군이 또 밀려온다", "", false, 2.2)
		Game.sfx("drum", 0.0, 0.8)
		meter = minf(100.0, meter + 6.0)


func _rebuild_flags() -> void:
	crowd.flag_cloth.queue_free()
	crowd.flag_poles.queue_free()
	crowd.make_flags()


# ---------- 단계 ----------
func _set_phase(p: String) -> void:
	phase = p
	phase_t = 0.0
	hint = ""
	match p:
		"intro":
			show_hud = false
			hud.letterbox_target = 1.0
			hud.banner("배수진", "면만수 강가 · 물러날 곳이 없다", true, 3.0)
			cine_cam = true
		"hold":
			show_hud = true
			hud.letterbox_target = 0.0
			cine_cam = false
			hero.control = true
			objective = "강가에서 버텨라"
			meter_label = "조의 진이 빈 정도"
			Game.sfx("drum", 0.0)
		"signal_ready":
			objective = "조의 진이 비었다!"
			meter = 100.0
			hud.banner("조의 진이 비었다", "숨은 기병에게 신호를 보내라", true, 2.6)
			Game.sfx("gong", -2.0)
		"flags":
			show_hud = false
			hud.letterbox_target = 1.0
			cine_cam = true
			hero.control = false
			flag_order = range(field.zhao_flags.multimesh.instance_count)
			flag_order.shuffle()
			flags_done = 0
			_spawn_raiders()
		"chase":
			show_hud = true
			hud.letterbox_target = 0.0
			cine_cam = false
			hero.control = true
			objective = "무너지는 조군을 쫓아라"
			meter_label = ""
		"victory":
			objective = "승리"
			Game.slowmo(0.25, 1.2)
			hud.banner("오늘 조를 깨뜨렸다", "모여서 밥을 먹자", true, 3.5)
			Game.sfx("gong", 0.0)
			_finish(true)
		"defeat":
			hud.banner("무너졌다", "다시 하기로 이어 갈 수 있다", false, 3.0)
			_finish(false)


func _phase_tick(delta: float) -> void:
	phase_t += delta
	match phase:
		"intro":
			cine_pos = Vector3(-10.0 + phase_t * 2.5, 12.0 - phase_t * 1.6, 30.0 - phase_t * 3.0)
			cine_look = Vector3(4.0, 1.0, -20.0 + phase_t * 6.0)
			var skip := Input.is_action_just_pressed("light") or Input.is_action_just_pressed("ui_ok")
			if phase_t > 3.4 or (phase_t > 0.6 and skip):
				_set_phase("hold")
		"hold":
			for w in waves:
				if not w["done"] and phase_t >= float(w["t"]):
					_spawn_wave(w)
			meter = minf(100.0, meter + delta * 0.42)
			_volley_tick(delta)
			if meter >= 100.0:
				_set_phase("signal_ready")
			elif crowd.alive_count(Crowd.HAN) == 0:
				_set_phase("defeat")
		"signal_ready":
			_volley_tick(delta)
			var blink := fmod(phase_t, 1.0) < 0.6
			hint = ("▶ %s  신호를 보내라!" % Game.button_name("interact")) if blink else " "
			if crowd.alive_count(Crowd.HAN) == 0:
				_set_phase("defeat")
		"flags":
			var c: Vector3 = field.ZHAO_CAMP
			var a := phase_t * 0.12
			cine_pos = c + Vector3(-26.0 + sin(a) * 4.0, 14.0, 34.0)
			cine_look = c + Vector3(0, 3.0, 0)
			var due := int(clampf((phase_t - 0.9) / 3.4, 0.0, 1.0) * flag_order.size())
			while flags_done < due:
				var fi: int = flag_order[flags_done]
				field.zhao_flags.multimesh.set_instance_color(fi, Game.HAN)
				flags_done += 1
				if flags_done % 6 == 0:
					Game.sfx("drum", -4.0, randf_range(0.9, 1.1))
			if phase_t >= 4.5 and phase_t - delta < 4.5:
				hud.banner("조의 진에 붉은 깃발이 섰다!", "「한이 이미 조왕과 장수들을 사로잡았다!」", true, 3.0)
				Game.sfx("gong", 0.0)
				_post_flash = 0.6
			if phase_t >= 6.0 and phase_t - delta < 6.0:
				for s in crowd.sq_team.size():
					if crowd.sq_team[s] == Crowd.ZHAO:
						crowd.sq_morale[s] = -1.0
				crowd.set_mode(Crowd.HAN, Crowd.M_CHARGE, Vector2(0, -30))
				Game.sfx("roar", 0.0)
			if phase_t >= 6.0:
				cine_pos = hero.global_position + Vector3(0, 6.0, 10.0)
				cine_look = hero.global_position + Vector3(0, 1.5, -6.0)
			if phase_t > 7.2:
				_set_phase("chase")
		"chase":
			if officer == null and phase_t > 6.0:
				_spawn_officer()
			if officer != null and officer.dead:
				_set_phase("victory")


func _spawn_raiders() -> void:
	var c: Vector3 = field.ZHAO_CAMP
	for k in 2:
		var s: int = crowd.add_squad(Crowd.HAN, 1, Vector2(c.x - 6.0 + k * 12.0, c.z + 4.0), 0.4, 4, 3, 90.0, 4.0)
		crowd.sq_mode[s] = Crowd.M_HOLD
	_rebuild_flags()


func _spawn_officer() -> void:
	officer = Officer.new()
	officer.battle = self
	add_child(officer)
	var p: Vector2 = hero.pos2() + hero.forward2() * 13.0
	p = clamp_hero(p)
	officer.position = Vector3(p.x, 0, p.y)
	officer.yaw = atan2(hero.pos2().x - p.x, hero.pos2().y - p.y)
	var s: int = crowd.add_squad(Crowd.ZHAO, 1, p + Vector2(0, -3.0), officer.yaw, 4, 3, 80.0, 5.0)
	crowd.sq_mode[s] = Crowd.M_ADVANCE
	crowd.sq_goal[s] = hero.pos2()
	crowd.sq_floor[s] = 25.0
	_rebuild_flags()
	objective = "조나라 부장을 베어라"
	hud.banner("조나라 부장", "「한나라 졸개가 감히!」", false, 2.4)
	Game.sfx("officer_shout", 0.0)


func _finish(win: bool) -> void:
	if _ended:
		return
	_ended = true
	var han_alive: int = crowd.alive_count(Crowd.HAN)
	var score: float = hero.kills * 1.0 + hero.parries * 12.0 + han_alive * 0.8 - hero.damage_taken * 0.15 - time * 0.12
	var grade := "정"
	if win:
		grade = "병"
		if score > 120.0:
			grade = "을"
		if score > 220.0:
			grade = "갑"
	result = {"win": win, "time": time, "kills": hero.kills, "parries": hero.parries, "damage": int(hero.damage_taken),
		"han_alive": han_alive, "zhao_killed": crowd.kills[0], "grade": grade}
	var tw := create_tween()
	tw.tween_interval(3.0 if win else 2.6)
	tw.tween_callback(func() -> void: finished.emit(result))


# ---------- 매 프레임 ----------
func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	time += delta
	hero.cam_yaw = cam_yaw
	if phase in ["intro", "flags"]:
		hero.control = false
	hero.tick(delta)
	crowd.hero_pos = hero.pos2()
	crowd.hero_alive = hero.state != "dead"
	crowd.tick(delta)
	if officer != null:
		officer.tick(delta, hero)
	_food_tick(delta)
	_phase_tick(delta)
	_update_camera(delta)
	var tip: Vector3 = hero.doll.sword_tip.global_position
	var base: Vector3 = hero.doll.sword_base.global_position
	var swinging: bool = hero.state == "action" and not String(hero.act.get("name", "")) in ["dodge", "hit", "order"]
	fx.trail(base, tip, swinging, delta)
	_post_flash = maxf(0.0, _post_flash - delta * 1.5)
	post_mat.set_shader_parameter("flash", _post_flash)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_yaw -= event.relative.x * 0.0032
		cam_pitch = clampf(cam_pitch - event.relative.y * 0.0022, -0.95, -0.12)


func _update_camera(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.0001)
	var stick := Input.get_axis("cam_left", "cam_right")
	cam_yaw -= stick * 2.6 * real
	var stick_y := Input.get_axis("cam_up", "cam_down")
	cam_pitch = clampf(cam_pitch + stick_y * 1.4 * real, -0.95, -0.12)
	var goal := hero.global_position + Vector3(0, 1.6, 0)
	cam_focus = cam_focus.lerp(goal, 1.0 - exp(-10.0 * real))
	var back := Vector3(sin(cam_yaw), 0, cos(cam_yaw))
	var pos := cam_focus + back * cos(cam_pitch) * cam_dist + Vector3(0, -sin(cam_pitch) * cam_dist, 0)
	if fixed_cam.size() >= 6:
		cam.global_position = Vector3(fixed_cam[0], fixed_cam[1], fixed_cam[2])
		cam.look_at(Vector3(fixed_cam[3], fixed_cam[4], fixed_cam[5]))
		return
	if cine_cam:
		pos = cam.global_position.lerp(cine_pos, 1.0 - exp(-3.0 * real)) if phase_t > 0.05 else cine_pos
		cam.global_position = pos
		cam.look_at(cine_look)
	else:
		cam.global_position = pos
		cam.look_at(cam_focus)
	if Game.shake > 0.02:
		cam.global_position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * Game.shake * 0.12
		Game.shake *= pow(0.02, real)
	else:
		Game.shake = 0.0


## 화면 전체를 덮는 수묵 후처리 사각형을 카메라에 붙인다
static func add_post(camera: Camera3D) -> ShaderMaterial:
	var post := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)
	post.mesh = qm
	var pm := ShaderMaterial.new()
	pm.shader = load("res://src/render/ink_post.gdshader")
	pm.render_priority = 0
	post.material_override = pm
	post.extra_cull_margin = 16384.0
	post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(post)
	post.position = Vector3(0, 0, -1.0)
	return pm


# ---------- 영웅이 부르는 것 ----------
func clamp_hero(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, -62.0, 62.0), clampf(p.y, -100.0, 15.6))


func auto_target(p: Vector2, f: Vector2):
	if officer != null and not officer.dead and officer.pos2().distance_to(p) < 7.0:
		return officer.pos2()
	var best = null
	var bd := 5.0
	for j in crowd.query(p, 5.0, Crowd.ZHAO):
		var d: Vector2 = crowd.pos[j] - p
		var score := d.length() - f.dot(d.normalized()) * 1.5
		if score < bd:
			bd = score
			best = crowd.pos[j]
	return best


func strike(src, shape: String, rng: float, half: float, dmg: float, knock: float, lift: float, heavy: bool, name: String) -> int:
	var p: Vector2 = src.pos2()
	var f: Vector2 = src.forward2()
	var center := p - f * rng * 0.5 if shape == "line" else p
	var cands: PackedInt32Array = crowd.query(center, rng + 1.2, Crowd.ZHAO)
	var n := 0
	var cos_half := cos(deg_to_rad(half))
	for j in cands:
		var d: Vector2 = crowd.pos[j] - p
		if _in_shape(shape, d, f, rng, half, cos_half, 0.4):
			var kdir := d.normalized() if d.length() > 0.05 else f
			var killed: bool = crowd.damage(j, dmg, kdir, knock, lift, true)
			n += 1
			if killed:
				hero.kills += 1
				hero.momentum = minf(100.0, hero.momentum + 1.0)
				if phase == "hold":
					meter = minf(100.0, meter + 0.04)
			if n <= 6:
				fx.splash(Vector3(crowd.pos[j].x, 1.2, crowd.pos[j].y), Vector3(kdir.x, 0, kdir.y), killed, heavy)
	if officer != null and not officer.dead:
		var d2: Vector2 = officer.pos2() - p
		if _in_shape(shape, d2, f, rng, half, cos_half, 0.7):
			var mult := 1.0 if heavy else 0.8
			var died: bool = officer.hurt(dmg * 3.0 * mult, heavy)
			n += 1
			fx.splash(officer.global_position + Vector3(0, 1.4, 0), Vector3(f.x, 0, f.y), true, true)
			if died:
				hero.kills += 1
				Game.slowmo(0.2, 1.0)
				hud.banner("부장을 베었다", "", true, 2.0)
	if shape == "ring":
		fx.ring(src.global_position, rng, name == "ult")
		if name == "h3" or name == "ult":
			fx.stain(src.global_position, rng * 0.6, false)
	if n > 0:
		Game.hitstop(0.075 if heavy else 0.04)
		Game.add_shake(0.8 if heavy else 0.3)
		Game.sfx("hit_heavy" if heavy else "hit", -1.0)
	return n


func _in_shape(shape: String, d: Vector2, f: Vector2, rng: float, half: float, cos_half: float, rad: float) -> bool:
	var dist := d.length()
	match shape:
		"arc":
			return dist <= rng + rad and (dist < 0.9 or f.dot(d / dist) >= cos_half)
		"ring":
			return dist <= rng + rad
		"line":
			var along := d.dot(f)
			var perp := absf(d.cross(f))
			return along >= -rng and along <= 1.6 and perp <= half + rad
	return false


func officer_strike(o, rng: float, half: float, dmg: float) -> void:
	var d: Vector2 = hero.pos2() - o.pos2()
	var dist := d.length()
	if dist > rng + 0.5:
		return
	if half < 179.0 and dist > 0.8 and o.forward2().dot(d / dist) < cos(deg_to_rad(half)):
		return
	_resolve_hero_hit(dmg, o.pos2(), o)


func _on_hero_struck(dmg: float, from: Vector2) -> void:
	if phase in ["intro", "flags", "victory"]:
		return
	_resolve_hero_hit(dmg, from, null)


func _resolve_hero_hit(dmg: float, from: Vector2, attacker) -> void:
	var r: String = hero.take_hit(dmg, from)
	var key := ("officer_" if attacker != null else "crowd_") + r
	hit_stats[key] = int(hit_stats.get(key, 0)) + 1
	match r:
		"parry":
			hud.pop("받아치기!", true)
			Game.hitstop(0.12)
			Game.slowmo(0.35, 0.35)
			Game.sfx("clang", 0.0)
			var dir := Vector3(from.x - hero.pos2().x, 0, from.y - hero.pos2().y).normalized()
			fx.splash(hero.global_position + Vector3(0, 1.4, 0) + dir * 0.8, Vector3.UP, false)
			if attacker != null:
				attacker.parried()
		"guard":
			Game.sfx("clang", -6.0, 1.2)
			Game.add_shake(0.2)
		"hit":
			hud.hurt_flash = 1.0
			Game.add_shake(0.5)
			Game.sfx("hurt", -2.0)
			fx.splash(hero.global_position + Vector3(0, 1.3, 0), Vector3.UP, true)


func command(name: String) -> void:
	if not phase in ["hold", "signal_ready", "chase"]:
		return
	if hero.state in ["idle", "move"]:
		hero._start("order", Vector2.ZERO)
	match name:
		"charge":
			crowd.set_mode(Crowd.HAN, Crowd.M_CHARGE, Vector2(0, -12.0))
			hud.pop("돌격하라!", true)
			Game.sfx("roar", -3.0)
			crowd.add_morale(Crowd.HAN, 6.0)
		"hold":
			crowd.set_mode(Crowd.HAN, Crowd.M_HOLD)
			hud.pop("물러서지 마라, 지켜라!", false)
			Game.sfx("drum", -2.0)


func interact() -> void:
	if phase == "signal_ready":
		hero._start("order", Vector2.ZERO)
		_set_phase("flags")


func on_ultimate(_h) -> void:
	hud.banner("배수일격", "背水一擊", true, 1.6)
	Game.slowmo(0.3, 0.7)
	_post_flash = 0.45
	crowd.add_morale(Crowd.HAN, 15.0)
	hero.hp = minf(hero.max_hp, hero.hp + hero.max_hp * 0.15)
	Game.sfx("ult", 0.0)


func slowmo(scale: float, sec: float) -> void:
	Game.slowmo(scale, sec)


func _on_killed(idx: int, team: int, by_hero: bool) -> void:
	if by_hero and team == Crowd.ZHAO:
		# 영웅 둘레 조군이 겁을 먹는다
		var s: int = crowd.squad[idx]
		crowd.sq_morale[s] -= 1.2
		if randf() < 0.022:
			_drop_food(crowd.pos[idx])


func _on_hero_died() -> void:
	hud.banner("한신이 쓰러졌다", "", false, 2.5)
	var tw := create_tween()
	tw.tween_property(hero.doll, "rotation:x", -1.4, 0.6)
	_set_phase("defeat")


# ---------- 조나라 쇠뇌 일제사격: 땅에 붉은 원으로 예고 → 화살 비 ----------
func _volley_tick(delta: float) -> void:
	volley_cd -= delta
	if volley_cd <= 0.0 and hero.state != "dead":
		volley_cd = randf_range(8.0, 12.0)
		var aim: Vector2 = hero.pos2() + hero.vel * 0.5
		aim = clamp_hero(aim)
		var mark: Node3D = fx.volley_mark(Vector3(aim.x, 0, aim.y), 4.2, 1.35)
		volleys.append({"pos": aim, "t": 1.35, "mark": mark})
		Game.sfx("bow", -2.0)
	for v in volleys.duplicate():
		v["t"] -= delta
		if v["t"] <= 0.0:
			volleys.erase(v)
			_volley_hit(v["pos"])


func _volley_hit(at: Vector2) -> void:
	fx.arrows(Vector3(at.x, 0, at.y), 4.2)
	Game.sfx("arrows", 0.0)
	Game.add_shake(0.25)
	if hero.pos2().distance_to(at) < 4.4:
		_resolve_hero_hit(26.0, at + Vector2(0.01, -0.01), null)
	for j in crowd.query(at, 4.2, -1):
		if randf() < 0.45:
			crowd.damage(j, 2.5, Vector2.ZERO, 0.0, 0.0, false)


# ---------- 주먹밥: 가끔 떨어지고, 가까이 가면 체력이 찬다 ----------
func _drop_food(at: Vector2) -> void:
	if foods.size() >= 6:
		return
	var n := Node3D.new()
	add_child(n)
	n.position = Vector3(at.x, 0.0, at.y)
	var leaf := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.38
	cm.bottom_radius = 0.38
	cm.height = 0.04
	leaf.mesh = cm
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(0.25, 0.35, 0.22)
	lm.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	leaf.material_override = lm
	n.add_child(leaf)
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.38
	ball.mesh = sm
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.97, 0.95, 0.9)
	bm.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	ball.material_override = bm
	ball.position = Vector3(0, 0.22, 0)
	n.add_child(ball)
	foods.append({"node": n, "t": 0.0})


func _food_tick(delta: float) -> void:
	for f in foods.duplicate():
		f["t"] += delta
		var n: Node3D = f["node"]
		n.get_child(1).position.y = 0.25 + sin(float(f["t"]) * 4.0) * 0.06
		n.rotation.y += delta
		var d := Vector2(n.position.x, n.position.z).distance_to(hero.pos2())
		if d < 1.8 and hero.state != "dead" and float(f["t"]) > 0.4:
			hero.hp = minf(hero.max_hp, hero.hp + hero.max_hp * 0.2)
			hud.pop("주먹밥 · 체력 +20%", false)
			Game.sfx("eat", -2.0)
			foods.erase(f)
			n.queue_free()
		elif float(f["t"]) > 40.0:
			foods.erase(f)
			n.queue_free()
