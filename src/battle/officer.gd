extends Node3D
## 조나라 부장: 한신과 맞붙는 장수. 예고(먹빛 번쩍임)가 분명한 세 가지 공격.
## 1) 세 번 베기 2) 웅크렸다 달려드는 찌르기 3) 가까이 오래 있으면 한 바퀴 베기

const Doll = preload("res://src/hero/doll.gd")
const Hero = preload("res://src/hero/hero.gd")

var battle = null
var doll: Node3D
var hp := 420.0
var max_hp := 420.0
var yaw := 0.0
var state := "approach"
var t := 0.0
var cd := 1.5
var stagger := 0.0
var dead := false
var title := "조나라 부장"
## 옷 색(지도에서 들어온 싸움은 그 세력 색)
var cloth := Color(0.86, 0.84, 0.78)
var _hits_done := []
var _move := Vector2.ZERO
var _close_t := 0.0
var _pattern := ""

const PATTERNS := {
	"combo": {"dur": 1.55, "tele": 0.45, "hits": [[0.45, 2.6, 60.0, 14.0], [0.75, 2.6, 60.0, 14.0], [1.05, 2.9, 70.0, 18.0]], "lunge": [[0.4, 0.55, 2.0], [0.7, 0.85, 2.0], [1.0, 1.15, 2.5]]},
	"thrust": {"dur": 1.4, "tele": 0.65, "hits": [[0.8, 3.0, 25.0, 26.0]], "lunge": [[0.65, 0.9, 7.0]]},
	"sweep": {"dur": 1.25, "tele": 0.55, "hits": [[0.7, 3.6, 180.0, 18.0]], "lunge": []},
}


func _ready() -> void:
	doll = Doll.new()
	add_child(doll)
	doll.build({"cloth": cloth, "armor": Color(0.2, 0.2, 0.22), "trim": Color(0.75, 0.75, 0.72), "cape": cloth.lightened(0.15), "cap": true, "weapon": "sword"})
	doll.scale = Vector3.ONE * 1.12
	doll.apply(Hero.GUARD, 0.0, 0.0)


func pos2() -> Vector2:
	return Vector2(global_position.x, global_position.z)


func forward2() -> Vector2:
	return Vector2(sin(yaw), cos(yaw))


func tick(delta: float, hero) -> void:
	if dead:
		return
	t += delta
	cd -= delta
	stagger = maxf(0.0, stagger - delta)
	var hp2: Vector2 = hero.pos2()
	var to := hp2 - pos2()
	var d := to.length()
	var pose: Dictionary = Hero.GUARD
	if stagger > 0.0:
		state = "stagger"
		pose = Hero.ACTIONS["hit"]["keys"][0][1]
		_move = _move.lerp(Vector2.ZERO, 1.0 - exp(-8.0 * delta))
	elif state == "stagger":
		state = "approach"
	if state == "approach":
		yaw = lerp_angle(yaw, atan2(to.x, to.y), 1.0 - exp(-6.0 * delta))
		if d > 2.4:
			_move = to.normalized() * 4.2
		else:
			_move = Vector2.ZERO
		_close_t = _close_t + delta if d < 3.0 else maxf(0.0, _close_t - delta)
		if cd <= 0.0 and hero.state != "dead":
			if _close_t > 1.6:
				_begin("sweep")
			elif d > 4.5 and d < 9.0:
				_begin("thrust")
			elif d <= 3.2:
				_begin("combo")
		if d > 2.4:
			var run := Hero.ACTIONS["dodge"]["keys"][1][1]
			pose = Doll.mix_pose(Hero.GUARD, run, 0.35)
	elif state == "attack":
		var p: Dictionary = PATTERNS[_pattern]
		var dur: float = p["dur"]
		var k := t
		var tele: float = p["tele"]
		# 예고: 웅크리며 몸이 번쩍인다
		doll.set_flash(1.0 if k < tele and fmod(k, 0.18) < 0.09 else 0.0)
		if k < tele:
			yaw = lerp_angle(yaw, atan2(to.x, to.y), 1.0 - exp(-5.0 * delta))
		_move = Vector2.ZERO
		for L in p["lunge"]:
			if k >= L[0] and k <= L[1]:
				_move = forward2() * (float(L[2]) / (float(L[1]) - float(L[0])))
		for hi in p["hits"].size():
			if hi in _hits_done:
				continue
			var h: Array = p["hits"][hi]
			if k >= float(h[0]):
				_hits_done.append(hi)
				battle.officer_strike(self, float(h[1]), float(h[2]), float(h[3]))
		pose = _attack_pose(_pattern, k / dur, tele / dur)
		if k >= dur:
			state = "approach"
			cd = randf_range(0.6, 1.2)
			doll.set_flash(0.0)
	var np := pos2() + _move * delta
	np = battle.clamp_hero(np, pos2())
	global_position = Vector3(np.x, battle.ground_y(np), np.y)
	doll.rotation.y = yaw + (TAU * clampf((t - 0.55) / 0.35, 0.0, 1.0) if state == "attack" and _pattern == "sweep" else 0.0)
	doll.apply(pose, 30.0, delta)
	doll.set_cape(0.0, _move.length() / 6.0)


func _begin(name: String) -> void:
	state = "attack"
	_pattern = name
	t = 0.0
	_hits_done = []
	_close_t = 0.0
	Game.sfx("officer_shout", -3.0)


func _attack_pose(name: String, k: float, tele: float) -> Dictionary:
	if name == "thrust":
		return Doll.sample(Hero.ACTIONS["h1"]["keys"], clampf((k - tele * 0.3) / (1.0 - tele * 0.3), 0.0, 1.0) * 0.8)
	if name == "sweep":
		return Doll.sample(Hero.ACTIONS["h2"]["keys"], clampf((k - tele) / (1.0 - tele), 0.0, 1.0))
	var seg := clampf((k - tele * 0.6) * 3.0, 0.0, 2.99)
	var which := int(seg)
	var nm: String = ["l1", "l2", "l3"][which]
	return Doll.sample(Hero.ACTIONS[nm]["keys"], seg - which)


## 맞음. heavy면 휘청. 돌려줌: 죽었는지
func hurt(dmg: float, heavy: bool) -> bool:
	if dead:
		return false
	hp -= dmg
	doll.set_flash(1.0)
	if heavy and state != "attack":
		stagger = 0.5
	if hp <= 0.0:
		hp = 0.0
		dead = true
		var k := create_tween()
		k.tween_property(doll, "rotation:x", -1.45, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		return true
	return false


func parried() -> void:
	stagger = 1.1
	state = "stagger"
	cd = 1.6
