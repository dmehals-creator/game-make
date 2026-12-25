extends RefCounted
## 영웅마다 타고난 것 한 가지(부대 싸움에서 싸움 내내 걸린다). heroes.gd의 trait 이름으로 고른다.
## command 한신 — 부대 곁을 떠나 홀로 싸우면 약해진다. 곁에서는 숨을 고른다
## wanren  항우 만인적(萬人敵) — 에워싸일수록 세지고 덜 다친다. 곁의 부대도 그를 따라 힘을 낸다
## deren   유방 득인(得人) — 스스로는 세지 않지만 곁의 군사가 흔들리지 않고, 동료의 필살기가 곱절로 빨리 찬다
## jianwu  우희 검무(劍舞) — 맞지 않고 이어 벨수록 춤이 깊어진다(세 단계): 빨라지고, 넓어지고, 가벼워진다
## 새 영웅의 타고난 것은 여기에 한 갈래를 더한다.

const Crowd = preload("res://src/battle/crowd.gd")
const Heroes = preload("res://src/hero/heroes.gd")
const LEAD_R := 14.0
const PEOPLE_R := 16.0
const DANCE := ["맞지 않고 이어 베라", "첫째 춤", "둘째 춤", "셋째 춤 — 마지막 춤"]

var battle = null
var war = null
var kind := ""
var k := 0.0                   # 찬 정도(0~1). 화면의 띠
var near := 0                  # 유방: 곁의 부대 수
var _calm := 0.0
var _lv := 0
var _cd := 0.0


func setup(b, w) -> void:
	battle = b
	war = w
	kind = String(Heroes.info(b.hero_id).trait)


func tick(delta: float) -> void:
	var h: Vector2 = battle.hero.pos2()
	match kind:
		"wanren":
			_ten_thousand(delta, h)
		"deren":
			_people(delta, h)
		"jianwu":
			_dance(delta)
			war.alone_tick(delta, h)
		_:
			war.alone_tick(delta, h)


## 항우: 에워싼 적이 많을수록 세지고 덜 다친다
func _ten_thousand(delta: float, h: Vector2) -> void:
	var n: int = battle.crowd.query(h, 7.5, 1).size()
	var want := clampf((n - 5) / 13.0, 0.0, 1.0)
	k = move_toward(k, want, delta * (0.9 if want > k else 0.35))
	if k > 0.85:
		war.tip("fury", "만인적(萬人敵) — 에워싸일수록 항우는 세진다")
	for u in war.army.alive_units(0):
		if u.pos.distance_to(h) < LEAD_R and u.pow_t < 0.4:
			u.pow = maxf(u.pow if u.pow_t > 0.0 else 1.0, 1.22)
			u.pow_t = 0.5


## 유방: 곁의 부대가 사기를 되찾고 힘을 낸다. 홀로 떨어지면 한신처럼 약해진다
func _people(delta: float, h: Vector2) -> void:
	war.alone_tick(delta, h)
	near = 0
	for u in war.army.alive_units(0):
		if u.pos.distance_to(h) < PEOPLE_R:
			near += 1
			if u.pow_t < 0.4:
				u.pow = maxf(u.pow if u.pow_t > 0.0 else 1.0, 1.12)
				u.pow_t = 0.5
			for s in u.squads:
				if battle.crowd.sq_mode[s] != Crowd.M_ROUT:
					battle.crowd.sq_morale[s] = minf(92.0, battle.crowd.sq_morale[s] + 2.4 * delta)
					battle.crowd.sq_coh[s] = minf(100.0, battle.crowd.sq_coh[s] + 4.0 * delta)
	k = move_toward(k, clampf(near / 3.0, 0.0, 1.0), delta * 1.5)
	if near >= 2:
		war.tip("people", "득인(得人) — 유방 곁의 군사는 흔들리지 않는다. 밀리는 부대에게 달려가라")


## 우희: 벨 때마다 춤이 깊어지고, 오래 쉬면 가라앉는다
func _dance(delta: float) -> void:
	_calm += delta
	_cd = maxf(0.0, _cd - delta)
	if _calm > 3.2:
		k = maxf(0.0, k - delta * 0.09)
	var n := level()
	if n > _lv and _cd <= 0.0:
		_cd = 1.0
		battle.hud.pop(DANCE[n], true)
		Game.sfx("ui_move", -2.0, 0.8 + 0.2 * n)
	_lv = n
	battle.hero.tempo = 1.0 + 0.11 * n
	battle.hero.reach_k = 1.0 + 0.09 * n
	battle.hero.gait = 1.0 + 0.05 * n


func level() -> int:
	return 3 if k >= 0.99 else int(k * 3.0)


## 한 번 휘둘러 벤 수
func swung(n: int, heavy: bool) -> void:
	if kind != "jianwu" or n <= 0:
		return
	_calm = 0.0
	k = minf(1.0, k + 0.012 * minf(n, 6.0) + (0.02 if heavy else 0.008))


## 맞았다(light = 잔 칼질에 스쳤을 뿐 휘청이지 않았다: 춤이 조금만 얕아진다)
func struck(light: bool = false) -> void:
	if kind == "jianwu":
		if light:
			k = maxf(0.0, k - 0.07)
			return
		if level() > 0:
			battle.hud.pop("춤이 끊겼다", false)
		k = maxf(0.0, k - 0.34)
		_lv = level()


## 받아쳤다: 춤은 상대의 칼을 흘리며 이어진다
func parried() -> void:
	if kind == "jianwu":
		_calm = 0.0
		k = minf(1.0, k + 0.12)


## 대기술을 썼다
func on_ult() -> void:
	match kind:
		"deren":
			# 「대풍가」: 노래를 듣는 군사가 힘을 얻고, 동료들이 기운을 되찾는다
			for u in war.army.alive_units(0):
				war.army.cheer(u, 16.0)
				u.pow = maxf(u.pow if u.pow_t > 0.0 else 1.0, 1.3)
				u.pow_t = maxf(u.pow_t, 9.0)
			for a in battle.allies:
				a.gauge = minf(100.0, a.gauge + 40.0)
				if a.up():
					a.hp = minf(a.max_hp, a.hp + a.max_hp * 0.3)
			battle.crowd.gale(battle.hero.pos2(), 17.0, 9.0, 1.6)
			battle.fx.gust(battle.gpos(battle.hero.pos2(), 0.0), 17.0)
		"jianwu":
			k = minf(1.0, k + 0.34)


## 맞는 아픔의 곱
func hurt() -> float:
	match kind:
		"wanren":
			return 1.0 - 0.42 * k
		"jianwu":
			# 춤이 깊을수록 홀로 있어도 덜 다친다
			return 0.92 - 0.1 * level()
		"deren":
			return 0.92
	return 1.0


## 기세가 차는 빠르기의 곱
func zeal() -> float:
	match kind:
		"wanren":
			return 1.0 + 0.5 * k
		"jianwu":
			return 1.0 + 0.35 * k
	return 1.0


## 동료의 기운이 차는 빠르기의 곱
func ally_fill() -> float:
	return 1.9 if kind == "deren" else 1.0


## 화면의 띠: {"title", "k", "say"} 또는 빈 것
func bar() -> Dictionary:
	match kind:
		"wanren":
			if k > 0.12:
				return {"text": "만인적 萬人敵 — 에워쌀수록 세진다", "k": k, "hot": true}
		"deren":
			if near > 0:
				return {"text": "득인 得人 — 곁의 %d부대를 붙든다" % near, "k": k, "hot": false}
		"jianwu":
			return {"text": "검무 劍舞 — " + DANCE[level()], "k": k, "hot": level() >= 3}
	return {}
