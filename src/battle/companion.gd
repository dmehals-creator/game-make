extends Node3D
## 함께 나온 동료 장수: 한신 둘레에서 스스로 싸우고, 기운(gauge)이 차면 필살기를 쓴다(data/skills.json).
## 쓰러지면 무릎을 꿇고 상처를 싸맨 뒤 다시 일어선다(죽지 않는다).
## 필살기 여섯 종류: break 뛰어들어 휩쓸기 · charge 병사들과 돌격 · arrow 화살 비 · plan 적의 마음 흔들기 · rally 북돋우기 · decoy 유인

const Doll = preload("res://src/hero/doll.gd")
const Hero = preload("res://src/hero/hero.gd")
const Crowd = preload("res://src/battle/crowd.gd")

const SPEED := 6.8
const LEASH := 13.0        # 한신에게서 이보다 멀리는 쫓지 않는다
const SIGHT := 8.5
const DOWN_SEC := 16.0
const FILL := 3.1          # 기운이 차는 빠르기(초당). 약 20~28초마다 한 번
const TAUNT_SEC := 7.0

const SCHOLAR := ["zhangliang", "xiaohe", "liyiji", "chenping", "lujia", "shusuntong", "fanzeng"]
const SPEAR := ["guanying", "fengjing", "libi", "luojia", "zhanghan", "zhonglimei", "xiahouying", "jibu"]
## 한군은 모두 붉은 옷이라, 망토 빛으로 누구인지 알아보게 한다
const CAPES := [Color(0.20, 0.29, 0.40), Color(0.55, 0.40, 0.13), Color(0.24, 0.35, 0.25)]

static var _table: Dictionary = {}

var battle = null
var doll: Node3D
var cid := ""
var title := ""
var skill: Dictionary = {}
var slot := 0
var power := 0.8
var wit := 0.8
var hp := 240.0
var max_hp := 240.0
var speed_k := 1.0
var gauge := 35.0
var yaw := PI
var state := "idle"        # idle · attack · skill · taunt · down
var t := 0.0
var kills := 0
var skills_used := 0
var downs := 0
var told := false          # '기운이 찼다'를 한 번만 알린다
var _cd := 0.4
var _st := {}                  # 무기에 맞는 몸짓 묶음(Hero.stance)
var _hits: Array = []
var _act: Dictionary = {}
var _done: Array = []
var _combo := 0
var _tgt := -1
var _retgt := 0.0
var _calm := 0.0
var hurt_sum := 0.0
var _ph := 0.0
var _vel := Vector2.ZERO
var _from := Vector2.ZERO
var _aim := Vector2.ZERO
var _dir := Vector2(0, -1)
var _beat := 0.0


## 필살기 표(사람 → {type, name, hanja}, "_종류" → 종류 이름과 풀이)
static func table() -> Dictionary:
	if _table.is_empty():
		var f := FileAccess.open("res://data/skills.json", FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_table = d
	return _table


static func info(id: String) -> Dictionary:
	return table().get(id, {})


## 필살기가 하는 일 한 줄: "적 한가운데로 뛰어들어 둘레를 휩쓴다"
static func kind_text(id: String) -> String:
	var k: Dictionary = table().get("_종류", {}).get(String(info(id).get("type", "")), {})
	return String(k.get("desc", ""))


func setup(id: String, k: int) -> void:
	cid = id
	slot = k
	skill = info(id)
	var st := 70.0
	var it := 60.0
	title = id
	# 지도에서 들어왔으면 지금 능력, 아니면(정형 전장 연습) 시나리오에 적힌 능력
	var c: Dictionary = {}
	if Game.world != null and Game.world.chars.has(id):
		c = Game.world.chars[id]
	else:
		c = World.new_game("hanzhong", 1).chars.get(id, {})
	if not c.is_empty():
		title = String(c.name)
		st = float(c["str"])
		it = float(c["int"])
	power = 0.45 + st / 200.0
	wit = 0.5 + it / 200.0
	max_hp = 190.0 + st * 1.3
	hp = max_hp


func _ready() -> void:
	doll = Doll.new()
	add_child(doll)
	var scholar := cid in SCHOLAR
	doll.build({"cloth": Game.ours.darkened(0.12), "armor": Color(0.16, 0.13, 0.11), "trim": Color(0.55, 0.45, 0.25),
		"cape": CAPES[slot % CAPES.size()], "cap": true, "armored": not scholar, "head": "cap" if scholar else "crest",
		"weapon": "ji" if cid in SPEAR else "sword"})
	doll.scale = Vector3.ONE * (1.14 if power > 0.9 else 1.05)
	_st = Hero.stance("ji" if cid in SPEAR else "sword")
	doll.apply(_st.guard, 0.0, 0.0)


func place(p: Vector2, face: float) -> void:
	yaw = face
	global_position = Vector3(p.x, battle.ground_y(p), p.y)
	doll.rotation.y = yaw


func pos2() -> Vector2:
	return Vector2(global_position.x, global_position.z)


func forward2() -> Vector2:
	return Vector2(sin(yaw), cos(yaw))


func up() -> bool:
	return state != "down"


func can_skill() -> bool:
	return gauge >= 100.0 and not state in ["down", "skill", "taunt"]


# ---------- 매 프레임 ----------
func tick(delta: float, hero) -> void:
	t += delta
	_cd = maxf(0.0, _cd - delta)
	var live: bool = battle.phase in ["hold", "signal_ready", "chase"]
	if live and up() and state != "skill":
		gauge = minf(100.0, gauge + FILL * (1.0 if battle.war == null else 0.62 * battle.war.gift.ally_fill()) * delta)
	var p := pos2()
	var o := {"p": p, "pose": _st.guard, "rate": 24.0, "spin": 0.0, "lift": 0.0}
	match state:
		"down":
			_vel = Vector2.ZERO
			o.pose = _st.acts["h3"]["keys"][3][1]
			if t >= DOWN_SEC:
				state = "idle"
				hp = max_hp * 0.6
				if battle.hud.letterbox_target < 0.5:          # 볼거리가 흐르는 동안에는 끼어들지 않는다
					battle.hud.pop("%s 다시 일어섰다" % World.i_ga(title), true)
		"skill":
			_skill_tick(delta, o)
		"attack":
			_attack_tick(delta, o, live)
		"taunt":
			o.pose = _st.block
			if t >= TAUNT_SEC or not live:
				state = "idle"
		_:
			_think(delta, o, hero, live)
	p = battle.clamp_hero(o.p, pos2())
	global_position = Vector3(p.x, battle.ground_y(p) + float(o.lift), p.y)
	doll.rotation.y = yaw + float(o.spin)
	doll.apply(o.pose, float(o.rate), delta)
	doll.set_cape(-sin(float(o.spin)) * 0.5, clampf(_vel.length() / SPEED, 0.0, 1.5))
	doll.set_flash((0.35 if fmod(t, 0.4) < 0.1 else 0.0) if state == "taunt" else 0.0)
	# 맞지 않고 몇 초가 지나면 천천히 숨을 고른다
	_calm += delta
	if live and up() and _calm > 4.0:
		hp = minf(max_hp, hp + 4.0 * delta)


func hurt(dmg: float) -> void:
	if state in ["down", "skill"]:
		return
	_calm = 0.0
	hurt_sum += dmg
	hp -= dmg * (0.4 if state == "taunt" else 1.0) * Game.damage_taken_mult()
	if hp <= 0.0:
		hp = 0.0
		state = "down"
		t = 0.0
		downs += 1
		battle.hud.pop("%s 상처를 싸맨다" % World.i_ga(title), false)


# ---------- 스스로 싸우기 ----------
func _think(delta: float, o: Dictionary, hero, live: bool) -> void:
	var p := pos2()
	var hp2: Vector2 = hero.pos2()
	_retgt -= delta
	if _retgt <= 0.0:
		_retgt = 0.25
		_tgt = _find(hp2) if live else -1
	# 자리: 카메라가 보는 쪽을 앞으로 한신의 왼쪽·오른쪽·더 오른쪽(등 뒤에 서면 화면을 가린다)
	var f := Vector2(-sin(battle.cam_yaw), -cos(battle.cam_yaw))
	var r := Vector2(-f.y, f.x)
	var goal: Vector2 = hp2 + [-r * 2.9 - f * 0.6, r * 2.9 - f * 0.6, r * 5.4 + f * 0.4][slot % 3]
	var stop := 0.5
	var foe := false
	if _tgt >= 0 and battle.crowd.alive(_tgt):
		goal = battle.crowd.pos[_tgt]
		stop = 1.9
		foe = true
	elif live and battle.officer != null and not battle.officer.dead and battle.officer.pos2().distance_to(p) < 10.0:
		goal = battle.officer.pos2()
		stop = 2.5
		foe = true
	var to := goal - p
	var d := to.length()
	if foe and d <= stop + 0.4 and _cd <= 0.0:
		_combo = 0
		_begin("l1", to)
		return
	var sp := 0.0
	if d > stop:
		sp = SPEED * speed_k * clampf((d - stop) / 1.5 + 0.35, 0.0, 1.0) * (1.35 if not foe and d > 8.0 else 1.0)
	# 한신과 겹치지 않게
	var push := Vector2.ZERO
	for q in [hp2] + battle.allies_at(self):
		var a: Vector2 = p - q
		if a.length() < 1.3 and a.length() > 0.01:
			push += a.normalized() * (1.3 - a.length()) * 4.0
	_vel = _vel.lerp((to / d * sp if d > 0.01 else Vector2.ZERO) + push, 1.0 - exp(-12.0 * delta))
	var v := _vel.length()
	if v > 0.6:
		yaw = lerp_angle(yaw, atan2(_vel.x, _vel.y), 1.0 - exp(-12.0 * delta))
	elif foe:
		yaw = lerp_angle(yaw, atan2(to.x, to.y), 1.0 - exp(-10.0 * delta))
	else:
		yaw = lerp_angle(yaw, hero.yaw, 1.0 - exp(-4.0 * delta))
	_ph = fmod(_ph + delta * (1.4 + v / SPEED * 1.6), 1.0)
	o.p = p + _vel * delta
	o.pose = Hero.run_in(_st, _ph, v / SPEED)


## 칠 병사: 나와 가까운 적 가운데 한신에게서 너무 멀지 않은 것
func _find(hp2: Vector2) -> int:
	var c = battle.crowd
	var p := pos2()
	var best := -1
	var bd := 99.0
	var chase: bool = battle.phase == "chase"
	for j in c.query(p, SIGHT, Crowd.ZHAO):
		if c.state[j] == Crowd.S_FLY or (c.state[j] == Crowd.S_ROUT and not chase):
			continue
		var q: Vector2 = c.pos[j]
		if q.distance_to(hp2) > LEASH:
			continue
		# 두 동료가 한 병사에게 몰리지 않게 조금 흩뜨린다
		var d := q.distance_to(p) + float((j * 7 + slot * 13) % 5) * 0.25
		if d < bd:
			bd = d
			best = j
	return best


func _begin(name: String, to: Vector2) -> void:
	_act = _st.acts[name]
	# 몸짓은 무기를 따르고, 세기와 닿는 거리는 누구나 같은 표를 쓴다
	_hits = []
	var base: Array = Hero.ACTIONS[name]["hits"]
	for i in base.size():
		var h: Array = base[i].duplicate()
		h[0] = _act["hits"][mini(i, _act["hits"].size() - 1)][0]
		_hits.append(h)
	_done = []
	t = 0.0
	state = "attack"
	if to.length() > 0.05:
		yaw = atan2(to.x, to.y)
	Game.sfx("swing", -14.0, 0.9)


func _attack_tick(delta: float, o: Dictionary, live: bool) -> void:
	var dur: float = float(_act["dur"]) * 1.25
	var k := t / dur
	var lf: float = _act.get("lunge_from", 0.05)
	var lt: float = _act.get("lunge_to", 0.45)
	var lunge: float = _act.get("lunge", 0.0)
	_vel = forward2() * (lunge / ((lt - lf) * dur)) if k >= lf and k <= lt else _vel.lerp(Vector2.ZERO, 1.0 - exp(-18.0 * delta))
	o.p = pos2() + _vel * delta
	o.pose = Doll.sample(_act["keys"], clampf(k, 0.0, 1.0))
	o.rate = 36.0
	if _act.has("spin"):
		o.spin = float(_act["spin"]) * TAU * smoothstep(0.1, 0.8, k)
	for hi in _hits.size():
		var h: Array = _hits[hi]
		if k >= float(h[0]) and not (hi in _done):
			_done.append(hi)
			battle.ally_strike(self, String(h[1]), float(h[2]), float(h[3]), float(h[4]) * power * 0.45, float(h[5]), float(h[6]), false)
	# 평소 칼질은 약하게: 벨 적을 한신에게서 빼앗지 않고, 큰 몫은 필살기가 한다
	if k >= 0.9:
		var next: String = ["l2", "l3", "h2" if power > 0.88 else ""][mini(_combo, 2)]
		var again: bool = live and next != "" and _tgt >= 0 and battle.crowd.alive(_tgt) and battle.crowd.pos[_tgt].distance_to(pos2()) < 3.6
		if not again and live and next != "":
			_tgt = _find(battle.hero.pos2())
			again = _tgt >= 0 and battle.crowd.pos[_tgt].distance_to(pos2()) < 3.6
		if again:
			_combo += 1
			_begin(next, battle.crowd.pos[_tgt] - pos2())
		elif k >= 1.0:
			state = "idle"
			_cd = randf_range(0.2, 0.55)


# ---------- 필살기 ----------
func start_skill(hero) -> void:
	gauge = 0.0
	told = false
	skills_used += 1
	state = "skill"
	t = 0.0
	_beat = 0.0
	_done = []
	_from = pos2()
	_dir = hero.forward2()
	var h2: Vector2 = hero.pos2()
	var of = battle.officer
	if of != null and not of.dead and of.pos2().distance_to(h2) < 13.0:
		_dir = (of.pos2() - h2).normalized()
		_aim = of.pos2() - _dir * 1.4
	else:
		# 한신 앞 부채꼴에서 적이 가장 많이 모인 곳
		var best := -1
		for a in [0.0, 0.45, -0.45, 0.9, -0.9]:
			for dist in [5.0, 8.0]:
				var dd := _dir.rotated(a)
				var q: Vector2 = battle.clamp_hero(h2 + dd * dist, h2)
				var n: int = battle.crowd.query(q, 5.0, Crowd.ZHAO).size() * 3 - int(absf(a) * 6.0)
				if n > best:
					best = n
					_aim = q
		if (_aim - h2).length() > 0.5:
			_dir = (_aim - h2).normalized()
	yaw = atan2(_dir.x, _dir.y)


func _at(key: String, when: float) -> bool:
	if t >= when and not (key in _done):
		_done.append(key)
		return true
	return false


func _skill_tick(delta: float, o: Dictionary) -> void:
	var raise: Dictionary = _st.acts["order"]["keys"][1][1]
	o.rate = 30.0
	_vel = Vector2.ZERO
	match String(skill.get("type", "break")):
		"charge":
			var side := Vector2(-_dir.y, _dir.x) * (1.7 if slot % 2 == 1 else -1.7)
			if _at("horn", 0.0):
				battle.ally_charge(self, _dir)
			if t < 0.24:
				o.p = _from.lerp(battle.hero.pos2() + side, t / 0.24)
				o.pose = raise
			elif t < 1.45:
				_vel = _dir * 15.0
				o.p = pos2() + _vel * delta
				_ph = fmod(_ph + delta * 3.4, 1.0)
				o.pose = Doll.mix_pose(Hero.run_in(_st, _ph, 1.0), _st.acts["h1"]["keys"][2][1], 0.45)
				_beat -= delta
				if _beat <= 0.0:
					_beat = 0.07
					battle.ally_strike(self, "ring", 3.0, 180.0, 12.0 * power, 9.0, 5.5, true, true)
			if t >= 1.6:
				_end_skill()
		"arrow":
			o.pose = raise
			if _at("one", 0.05):
				battle.ally_arrows(self, _aim, 6.8, 0.8)
			if _at("two", 0.6):
				battle.ally_arrows(self, battle.clamp_hero(_aim + _dir * 5.0, _aim), 6.8, 0.8)
			if t >= 1.2:
				_end_skill()
		"plan":
			o.pose = raise
			if _at("go", 0.32):
				battle.ally_plan(self, 11.0 + 5.0 * wit)
			if t >= 1.1:
				_end_skill()
		"rally":
			o.pose = raise
			if _at("go", 0.32):
				battle.ally_rally(self)
			if t >= 1.1:
				_end_skill()
		"decoy":
			if t < 0.5:
				_leap(o, t / 0.5, 1.6)
			else:
				o.p = _aim
				o.pose = raise
			if _at("go", 0.5):
				battle.ally_decoy(self)
			if t >= 0.9:
				_end_skill()
				state = "taunt"
		_:
			if t < 0.48:
				_leap(o, t / 0.48, 3.2)
			elif t < 0.9:
				o.p = _aim
				o.pose = Doll.sample(_st.acts["h3"]["keys"], 0.48 + (t - 0.48) * 0.7)
				o.rate = 60.0
			else:
				o.p = pos2()
				o.pose = _st.acts["h2"]["keys"][1][1]
				o.spin = TAU * 2.0 * smoothstep(0.9, 1.5, t)
			if _at("land", 0.48):
				battle.ally_slam(self, 6.4, 24.0 * power, 9.0, 8.0, true)
			if _at("spin", 1.15):
				battle.ally_slam(self, 5.0, 14.0 * power, 9.0, 5.0, false)
			if t >= 1.6:
				_end_skill()


func _leap(o: Dictionary, k: float, h: float) -> void:
	o.p = _from.lerp(_aim, k)
	o.lift = sin(PI * k) * h
	o.pose = Doll.sample(_st.acts["h3"]["keys"], k * 0.46)


func _end_skill() -> void:
	state = "idle"
	t = 0.0
	_cd = 0.3
	_tgt = -1
