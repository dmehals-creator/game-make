extends Node3D
## 조나라 부장: 한신과 맞붙는 장수. 예고(먹빛 번쩍임)가 분명한 세 가지 공격.
## 1) 세 번 베기 2) 웅크렸다 달려드는 찌르기 3) 가까이 오래 있으면 한 바퀴 베기

const Doll = preload("res://src/hero/doll.gd")
const Hero = preload("res://src/hero/hero.gd")
const Heroes = preload("res://src/hero/heroes.gd")
const Wardrobe = preload("res://src/render/wardrobe.gd")
const Arms = preload("res://src/render/arms.gd")

var hold_t := 0.0                  # 타격 멈춤(battle.gd의 stop)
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
## 싸움 버릇: "mixed"(정형 부장) · "fierce"(용맹: 빠르고 쉼 없이 몰아침) · "spear"(창술: 멀리서 세 번 찌르기) · "guard"(수비: 막는 자세로 약공격을 받아 내고 되받음)
var style := "mixed"
var weapon := "sword"
## 방금 맞은 공격을 막았는가(전투 쪽이 소리·안내에 씀)
var last_blocked := false
var _guard_cd := 2.0
## 지키는 자리(열전): 한신이 leash보다 멀어지면 이 자리로 돌아간다
var home := Vector2.INF
var leash := 22.0
## 열전의 특별한 장수: 겉모습(look, 비면 이름 없는 장수) · 키 · 걸음 · 힘(1보다 크면 우리 병사도 휩쓴다)
var look := {}
var who := ""                  # 초상이 있는 사람이면 그 얼굴과 머리(wardrobe.gd)
var size := 1.12
var run := 4.2
var might := 1.0
var stay := 0.0                # 이 체력 아래로는 내려가지 않는다(쓰러지지 않는 장수)
var unbeaten := false          # 맞설 수 없는 장수: 크게 다치면 잠시 비틀거릴 뿐이다
var weary := 0.0               # 비틀거리기까지 쌓인 아픔(0~1)
var reeled := 0                # 지쳐서 비틀거린 횟수
var bar_text := "맞서지 말고 달아나라"     # 벨 수 없는 장수의 칸 오른쪽에 적는 말
var leaving := false           # 싸움을 거두고 물러나는 중
var gone := false
var killer := ""               # 이 장수에게 쓰러진 병사의 까닭(복기)
var _exit := Vector2.ZERO
var _leave_t := 0.0
var _st := {}
var _speed := 1.0
var _hits_done := []
var _move := Vector2.ZERO
var _close_t := 0.0
var _pattern := ""
var _ph := 0.0

const PATTERNS := {
	"combo": {"dur": 1.55, "tele": 0.45, "hits": [[0.45, 2.6, 60.0, 14.0], [0.75, 2.6, 60.0, 14.0], [1.05, 2.9, 70.0, 18.0]], "lunge": [[0.4, 0.55, 2.0], [0.7, 0.85, 2.0], [1.0, 1.15, 2.5]]},
	"thrust": {"dur": 1.4, "tele": 0.65, "hits": [[0.8, 3.0, 25.0, 26.0]], "lunge": [[0.65, 0.9, 7.0]]},
	"sweep": {"dur": 1.25, "tele": 0.55, "hits": [[0.7, 3.6, 180.0, 18.0]], "lunge": []},
	"thrust3": {"dur": 1.95, "tele": 0.6, "hits": [[0.78, 3.1, 25.0, 13.0], [1.13, 3.1, 25.0, 13.0], [1.5, 3.4, 25.0, 17.0]], "lunge": [[0.62, 0.82, 3.2], [0.97, 1.17, 3.2], [1.32, 1.55, 3.8]]},
}
const GUARD_T := 1.5


## 버릇에 맞는 무기와 빠르기
func set_style(st: String) -> void:
	style = st
	weapon = Arms.of(who) if who != "" else ("spear" if st == "spear" else ("dao" if st == "fierce" else "shield"))          # 이름 없는 장수는 버릇에 맞게
	_speed = 1.15 if st == "fierce" else 1.0


func _ready() -> void:
	doll = Doll.new()
	add_child(doll)
	var l := {"cloth": cloth, "armor": Color(0.2, 0.2, 0.22), "trim": Color(0.75, 0.75, 0.72), "cape": cloth.lightened(0.15), "cap": true, "weapon": weapon}
	Wardrobe.suit(l, who, Heroes.scholar(who), cloth)
	Heroes.paint(l, who, cloth)
	l.merge(look, true)
	doll.build(l)
	doll.scale = Vector3.ONE * size * (Wardrobe.size(who) if look.is_empty() else 1.0)
	_st = Hero.stance(weapon)
	doll.apply(_st.guard, 0.0, 0.0)


# ---------- 말(들판 싸움, 12/31) ----------
var horse = null               # mount.gd. 걸어서 싸우는 장수면 null
const RIDE := 1.75             # 말은 걸을 때의 몇 배로 달리나
const BY_SEC := 0.9            # 한 차례 치고 나면 이만큼 지나쳐 달렸다가 말머리를 돌린다
var _by := 0.0


## 말에 태운다. coat = 털빛(0.45~0.7이면 검은 말)
func saddle_up(coat: float) -> void:
	horse = load("res://src/battle/mount.gd").new()
	add_child(horse)
	horse.setup(battle, self, 1, coat)
	horse.keep = false          # 한 번 떨어지면 걸어서 싸운다
	horse.settle_on(yaw)


func riding() -> bool:
	return horse != null and horse.rides()


## 말을 탄 만큼 높아진 키(이름표 · 피가 튀는 자리)
func tall() -> float:
	return 0.62 if riding() else 0.0


## 말에서 떨어뜨린다(way = 날아가는 쪽)
func unhorse(way: Vector2) -> void:
	if not riding() or unbeaten:
		return
	horse.throw_off(way)
	yaw = horse._lie
	_move = way * 3.6
	state = "stagger"
	stagger = 1.7
	cd = 1.2
	doll.set_flash(0.0)
	battle.on_unhorsed(self)


## 말 위에서 갈 쪽: 다가가고, 찌르기는 말을 몰아 들이닥치고, 치고 나면 지나쳐 달려간다
func _ride_want(to: Vector2, d: float) -> Vector2:
	var top: float = run * RIDE * battle.officer_pace(self)
	if state == "attack":
		var hits: Array = PATTERNS[_pattern]["hits"]
		if _pattern.begins_with("thrust"):
			return to.normalized() * maxf(top, 10.5) if t < float(hits[0][0]) and d > 1.6 else horse.dir() * top
		return to.normalized() * 4.0 if d > 2.2 else Vector2.ZERO
	if state == "guard":
		return to.normalized() * 2.0 if d > 2.4 else Vector2.ZERO
	if state != "approach":
		return Vector2.ZERO
	if _by > 0.0:
		return horse.dir() * top
	return to.normalized() * top if d > 2.6 else Vector2.ZERO


func pos2() -> Vector2:
	return Vector2(global_position.x, global_position.z)


func forward2() -> Vector2:
	return Vector2(sin(yaw), cos(yaw))


## 물러난다: 더는 맞지도 때리지도 않고 to로 달려가 사라진다
func withdraw(to: Vector2) -> void:
	leaving = true
	dead = true
	_exit = to
	_leave_t = 0.0
	doll.set_flash(0.0)


func _leave(delta: float) -> void:
	_leave_t += delta
	var to := _exit - pos2()
	if riding():
		var g: Vector2 = pos2() + horse.steer(to.normalized() * maxf(run * RIDE, 9.0), delta) * delta
		global_position = Vector3(g.x, battle.ground_y(g), g.y)
		yaw = horse.yaw
		horse.carry(horse.style.guard, 20.0, yaw, 0.0, delta)
		gone = to.length() < 2.4 or _leave_t > 7.0
		return
	yaw = lerp_angle(yaw, atan2(to.x, to.y), 1.0 - exp(-7.0 * delta))
	var np := pos2() + to.normalized() * maxf(run, 5.4) * delta * clampf(_leave_t * 2.0, 0.0, 1.0)
	global_position = Vector3(np.x, battle.ground_y(np), np.y)
	doll.rotation.y = yaw
	_ph = fmod(_ph + delta * 2.7, 1.0)
	doll.apply(Hero.run_in(_st, _ph, 0.85), 30.0, delta)
	doll.set_cape(1.0)
	gone = to.length() < 1.6 or _leave_t > 7.0


func tick(delta: float, hero) -> void:
	if leaving:
		_leave(delta)
		return
	if horse != null and not horse.rides():
		if horse.mode == horse.THROWN:
			# 떨어지는 동안과 일어서는 동안
			_move = _move.lerp(Vector2.ZERO, 1.0 - exp(-3.6 * delta))
			var f: Vector2 = battle.clamp_hero(pos2() + _move * delta, pos2())
			global_position = Vector3(f.x, battle.ground_y(f), f.y)
			horse.tumble(delta, dead)
			return
		horse.tend(delta, false, 0)          # 빈 말은 달아난다
	if dead:
		return
	var ride := riding()
	_by = maxf(0.0, _by - delta)
	t += delta * (_speed if state == "attack" else 1.0)
	cd -= delta
	_guard_cd -= delta
	stagger = maxf(0.0, stagger - delta)
	var hp2: Vector2 = hero.pos2()
	var away: bool = home != Vector2.INF and hp2.distance_to(home) > leash
	var to := hp2 - pos2() if not away else home - pos2()
	if battle.crowd.walls:
		to = battle.Battlefield.Bulwark.way(pos2(), pos2() + to, true) - pos2()
	var d := to.length()
	var pose: Dictionary = _st.guard
	if stagger > 0.0:
		state = "stagger"
		pose = _st.acts["hit"]["keys"][0][1]
		_move = _move.lerp(Vector2.ZERO, 1.0 - exp(-8.0 * delta))
	elif state == "stagger":
		state = "approach"
	if state == "approach":
		yaw = lerp_angle(yaw, atan2(to.x, to.y), 1.0 - exp(-6.0 * delta))
		if d > 2.4:
			_move = to.normalized() * run * battle.officer_pace(self)
		else:
			_move = Vector2.ZERO
		_close_t = _close_t + delta if d < (3.0 if not ride else 3.4) else maxf(0.0, _close_t - delta)
		if cd <= 0.0 and hero.state != "dead" and not away:
			_choose(d)
		if d > 2.4:
			_ph = fmod(_ph + delta * 2.5 * minf(1.25, _move.length() / 4.2 + 0.2), 1.0)
			pose = Hero.run_in(_st, _ph, 0.75 if run < 5.0 else 0.95)
	elif state == "guard":
		# 막는 자세: 한신을 보며 천천히 다가오고, 앞에서 오는 약공격은 받아 낸다. 끝나면 곧바로 되받아친다.
		yaw = lerp_angle(yaw, atan2(to.x, to.y), 1.0 - exp(-7.0 * delta))
		_move = to.normalized() * 1.2 if d > 2.2 else Vector2.ZERO
		pose = _st.block
		doll.set_flash(0.35 if fmod(t, 0.5) < 0.12 else 0.0)
		if t >= GUARD_T:
			doll.set_flash(0.0)
			if d <= 3.4:
				_begin("combo")
			else:
				state = "approach"
				cd = 0.5
	elif state == "attack":
		var p: Dictionary = PATTERNS[_pattern]
		var dur: float = p["dur"]
		var k := t
		var tele: float = p["tele"]
		# 예고: 웅크리며 몸이 번쩍인다
		doll.set_flash(1.0 if k < tele and fmod(k, 0.18) < 0.09 else 0.0)
		if k < tele or ride and k < float(p["hits"][0][0]) - 0.06:
			yaw = lerp_angle(yaw, atan2(to.x, to.y), 1.0 - exp(-(5.0 if not ride else 11.0) * delta))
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
				battle.officer_strike(self, float(h[1]) + (0.6 if ride else 0.0), float(h[2]) + (12.0 if ride else 0.0), float(h[3]))
		pose = _attack_pose(p)
		if k >= dur:
			state = "approach"
			cd = randf_range(0.6, 1.2) * (0.6 if style == "fierce" else 1.0)
			doll.set_flash(0.0)
			if ride and (_pattern.begins_with("thrust") or randf() < 0.55):
				_by = BY_SEC
	if ride:
		_move = horse.steer(_ride_want(to, d), delta, state == "attack" and _pattern.begins_with("thrust"))
	var np := pos2() + _move * delta
	np = battle.clamp_hero(np, pos2())
	global_position = Vector3(np.x, battle.ground_y(np), np.y)
	if ride:
		var up := 0.0
		if state == "attack" and _deed.has("k"):
			up = horse._rise_of(_deed.a, _deed.k)
		horse.carry(horse.style.blocks[0] if state == "guard" else (pose if state in ["attack", "stagger"] else horse.style.guard), 30.0, yaw if _by <= 0.0 else horse.yaw, up, delta)
		horse.trample(delta, false, 0.7)
		return
	doll.rotation.y = yaw + (TAU * clampf((t - 0.55) / 0.35, 0.0, 1.0) if state == "attack" and _pattern == "sweep" else 0.0)
	doll.vigor.at_ease = state == "approach" and d > 16.0
	doll.apply(pose, 30.0, delta)
	doll.set_cape(_move.length() / 6.0)


## 다음 공격 고르기(버릇마다 다르다)
func _choose(d: float) -> void:
	match style:
		"spear":
			if d > 3.4 and d < 9.0:
				_begin("thrust3" if randf() < 0.65 else "thrust")
			elif _close_t > 1.2:
				_begin("sweep")
			elif d <= 3.4:
				_begin("thrust3" if randf() < 0.4 else "combo")
		"guard":
			if d <= 3.6 and _guard_cd <= 0.0 and randf() < 0.6:
				state = "guard"
				t = 0.0
				_guard_cd = randf_range(4.5, 6.5)
				Game.sfx("officer_shout", -6.0, 0.85)
			elif d <= 3.2:
				_begin("combo")
			elif _close_t > 1.6:
				_begin("sweep")
			elif d > 4.5 and d < 9.0:
				_begin("thrust")
		"fierce":
			if _close_t > 1.0:
				_begin("sweep")
			elif d > 3.6 and d < 9.0:
				_begin("thrust")
			elif d <= 3.6:
				_begin("combo")
		_:
			if _close_t > 1.6:
				_begin("sweep")
			elif d > 4.5 and d < 9.0:
				_begin("thrust")
			elif d <= 3.2:
				_begin("combo")


func _begin(name: String) -> void:
	state = "attack"
	_pattern = name
	t = 0.0
	_hits_done = []
	_close_t = 0.0
	Game.sfx("officer_shout", -3.0)


## 때리는 순간(hits의 때)에 몸짓의 가장 빠른 곳이 오게 맞춘다. 그 앞은 크게 치켜든 채 기다리는 예고
const STROKES := {"combo": ["l1", "l2", "l3"], "thrust": ["h1"], "thrust3": ["h1", "h1", "h1"], "sweep": ["h2"]}
var _deed := {}                # 지금 하는 몸짓과 그 진행(말 위에서 일어서는 높이에 쓴다)
const STROKE_RATE := {"combo": 1.7, "thrust": 1.5, "thrust3": 1.35, "sweep": 1.3}

func _attack_pose(p: Dictionary) -> Dictionary:
	var hs: Array = p["hits"]
	var i := 0
	while i < hs.size() - 1 and t > (float(hs[i][0]) + float(hs[i + 1][0])) * 0.5:
		i += 1
	var act: Dictionary = _st.acts[STROKES[_pattern][i]] if not riding() else horse.deed(STROKES[_pattern][i])
	var peak: float = act["hits"][0][0]
	var at := clampf(peak + (t - float(hs[i][0])) * float(STROKE_RATE[_pattern]), 0.0, 1.0)
	_deed = {"a": act, "k": at}
	var s := Doll.sample(act["keys"], at)
	# 예고 동안 조금씩 더 크게 당긴다(활시위처럼). 놓는 순간 제 크기로
	var tele: float = p["tele"]
	return Doll.Vigor.swell(s, _st.guard if not riding() else horse.style.guard, 1.0 + 0.24 * smoothstep(0.05, tele, t) * (1.0 - smoothstep(tele, tele + 0.12, t)) + 0.06)


## 맞음. heavy면 휘청. 돌려줌: 죽었는지
func hurt(dmg: float, heavy: bool, from := Vector2.INF) -> bool:
	last_blocked = false
	if dead:
		return false
	if state == "guard" and from != Vector2.INF:
		var facing := forward2().dot((from - pos2()).normalized()) > 0.2
		if facing and not heavy:
			last_blocked = true
			doll.set_flash(0.6)
			return false
		if heavy:
			# 강공격이 막는 자세를 깨뜨린다: 크게 휘청이고 더 아프다
			state = "stagger"
			stagger = 1.2
			dmg *= 1.3
	doll.set_flash(1.0)
	doll.vigor.bump(-1.6 if heavy else -0.6)
	if unbeaten:
		weary += dmg / max_hp
		if weary >= 1.0:
			weary = 0.0
			reeled += 1
			state = "stagger"
			stagger = 3.0
			cd = 0.6
		return false
	hp = maxf(hp - dmg, stay)
	if heavy and state != "attack":
		stagger = 0.5
	# 말에서 떨어지는 때: 막는 자세가 깨졌거나, 큰 타격이 쌓였거나, 절반 넘게 다친 몸에 강공격을 맞았을 때
	if hp > 0.0 and riding() and from != Vector2.INF:
		var off: bool = horse.jar(dmg * (1.0 if heavy else 0.4))
		if off or heavy and (hp < max_hp * 0.5 or state == "stagger" and stagger > 1.0):
			unhorse((pos2() - from).normalized())
	if hp <= 0.0:
		hp = 0.0
		dead = true
		if riding():
			horse.throw_off((pos2() - from).normalized() if from != Vector2.INF else -forward2())
			_move = -forward2() * 3.0
			return true
		var k := create_tween()
		k.tween_property(doll, "rotation:x", -1.45, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		return true
	return false


func parried() -> void:
	stagger = 1.1 if not unbeaten else 1.6
	if unbeaten:
		weary = minf(0.99, weary + 0.34)
	state = "stagger"
	cd = 1.6
	if riding():
		horse.rear()          # 튕겨 나간 말이 앞발을 든다
