extends "res://src/battle/story.gd"
## 열전 — 한신 「유수 — 모래주머니 만 개」(기원전 203년 11월 — 한 4년. 양력으로는 기원전 204년 말).
## 절반을 이끌고 강을 건너 용저를 친 뒤, 못 이기는 척 돌아서 달아난다. 용저가 우쭐해 쫓아올수록 많은 적이 마른 강바닥에 들어서고,
## 때를 맞추어 상류의 둑을 터뜨리면 적은 둘로 끊긴다. 물이 빠지기 전에, 건너온 용저를 벤다.
## 수공 자체(물머리·휩쓸림·불어난 강)는 대계(grand.gd · flood.gd)를 그대로 쓴다.

const Field = preload("res://src/battle/weishui_field.gd")

enum { CROSS, FEIGN, FLED, SURGE, HALF }
## [쉬움, 보통, 어려움]. hurt = 건너가 이만큼 쓰러뜨리면 용저가 나온다, pride = 우쭐해지는 데 걸리는 초, hold = 가득 찬 둑이 버티는 초,
## high = 불어난 물이 잦아들기까지, hp·run = 용저, vigor = 우리 힘의 곱
const BOOK := {
	"hurt": [14, 20, 26], "pride": [10.0, 12.5, 15.0], "hold": [110.0, 90.0, 74.0], "high": [64.0, 52.0, 44.0],
	"hp": [290.0, 370.0, 450.0], "run": [4.5, 4.9, 5.2], "vigor": [1.5, 1.3, 1.14],
}
const FULL := 40                       # 강바닥에 이만큼은 들어서야 둑을 튼다
## 우쭐해진 만큼 차례로 건너온다: 선봉 · 본대 · 쇠뇌와 기병
const STEPS := [0.22, 0.42, 0.72]
const NEAR := 17.0                     # 이만큼 안에 있어야 용저가 신이 나서 쫓는다
const LOST := 25.0                     # 이보다 멀어지면 걸음을 늦춘다
const CUT := 2.3                       # 둑이 터지는 장면(진짜 시간, 초)
const FLOW := -1.0                     # 강이 흐르는 쪽(+x가 상류)

var stage := CROSS
var pride := 0.0
var hurt0 := 0
var step := 0                          # 몇째 줄까지 쫓아 나왔나
var fled_t := 0.0
var swept := 0
var slain := false
var peak := 0                          # 강바닥에 든 적이 가장 많았을 때
var _line := [[], [], []]              # 선봉 · 본대 · 나머지
var _dawned := false
var _began := false
var _said := {}
var _washed := false
var _over_there := false               # 물이 갈라놓았을 때 용저가 강 건너에 남았나
var _hp_seen := 0.0
var _slow_cd := 0.0
var _doubt_cd := 0.0
var _end_t := -1.0
var _enter_t := -1.0
var _back := false                     # 물이 빠졌다


func river() -> bool:
	return true


func grand_plan() -> String:
	return "flood"


# ---------- 앞 이야기 ----------
func cards() -> Array:
	return [["유수 — " + when("기원전 203년 11월"), "제를 구하러 온 용저의 군사는 이십만이라 하였다. 두 군대가 강을 끼고 진을 쳤다", 4.0],
		["밤새 주머니 만여 개를 만들었다", "모래를 가득 채워 상류의 물을 막았다", 4.6],
		["날이 밝았다", "절반만 건너가 친다. 그리고 못 이기는 척 돌아선다", 5.0]]


func on_card(n: int) -> void:
	if n == 1:
		war.grand.flood.dam_at(Field.DAM_X, FLOW)
		Game.sfx("drum", -9.0, 0.7)
	if n == 2:
		battle.hud.ink_wipe(0.5)
		_dawn()


func shot(n: int, u: float) -> Array:
	match n:
		0:
			# 우리 쪽 언덕에서 마주 본 적진의 모닥불
			return [Vector3(17.0 - u * 5.0, 9.0 + u * 1.5, 6.0), Vector3(-6.0, 3.0, -78.0)]
		1:
			# 둑 아래 마른 강바닥에서 올려다본다: 모래를 멘 군사들이 줄지어 온다
			var c := Battlefield.bed_z(Field.DAM_X)
			return [Vector3(Field.DAM_X - 14.5 + u * 1.6, 1.5 + u * 0.7, c + 5.6 - u * 1.6), Vector3(Field.DAM_X - 0.5, 1.0, c + 3.2 + u * 2.0)]
	if u < 0.46:
		# 마른 강 너머, 해를 등진 이십만
		return [Vector3(5.4 - u * 2.0, 3.4 + u * 0.8, 15.5 - u * 2.0), Vector3(-3.0, 1.9, -30.0)]
	return [Vector3(2.7 - u * 0.5, 1.72, 6.1 + u * 0.3), Vector3(-0.25, 1.6, 8.1)]


func _dawn() -> void:
	if _dawned:
		return
	_dawned = true
	war.grand.flood.dam_at(Field.DAM_X, FLOW)
	# 해는 동쪽, 곧 적의 등 뒤에서 뜬다
	battle.weather.dawn(Vector3(-118.0, 78.0, -420.0))
	battle.field.extra.rest(battle.fx)


## 앞 이야기를 넘겨도 아침부터 싸운다
func on_phase(p: String) -> void:
	if p in ["council", "hold"]:
		_dawn()


# ---------- 군대 ----------
func muster(w) -> void:
	super(w)
	var army = w.army
	army.vigor[0] = float(army.vigor[0]) * float(Game.arg_value("--us-vigor", str(BOOK.vigor[lv()])))
	army.tide_hi = 60.0
	w.waves = []
	# 뒤에 선 본대 셋: 용저가 부르면 한꺼번에 쏟아져 나온다
	var m: float = 78.0 + [-6.0, 0.0, 6.0][lv()]
	var hp: float = 1.55 * [0.88, 1.0, 1.1][lv()]
	for i in 3:
		var u = army.add_unit(1, Army.INF, ["본대", "왼쪽 본대", "오른쪽 본대"][i], Vector2(0, -62), 0.0, 60, m, hp, 34.0)
		w.foe0 += u.men0
	army.weight[1] = float(w.foe0)
	battle.field.extra.host(w.crowd)
	battle.field.extra.crew(w.crowd)


func arrange(inf: Array, bow: Array, cav: Array, _z: float) -> void:
	_line = [[], [], []]
	var front := inf.filter(func(u): return not "본대" in u.name)
	var main := inf.filter(func(u): return "본대" in u.name)
	for i in front.size():
		var sx: float = [0.0, -19.0, 19.0, -38.0, 38.0][i]
		war.army.place(front[i], Vector2(sx, -43.0 - absf(sx) * 0.08), 0.0)
		_line[0].append(front[i])
	for i in main.size():
		war.army.place(main[i], Vector2([0.0, -20.0, 20.0][i % 3], -60.0), 0.0)
		_line[1].append(main[i])
	for i in bow.size():
		war.army.place(bow[i], Vector2(-10.0 + 20.0 * i, -52.0), 0.0)
		_line[2].append(bow[i])
	for i in cav.size():
		war.army.place(cav[i], Vector2(-48.0 if i % 2 == 0 else 48.0, -54.0), 0.0)
		_line[2].append(cav[i])


func mindless() -> bool:
	return stage != HALF


func mute() -> bool:
	return stage == SURGE


func fleeing() -> bool:
	return stage in [FEIGN, FLED, SURGE]


func locked() -> bool:
	return not slain


# ---------- 싸우는 동안 ----------
func tick(delta: float) -> void:
	super(delta)
	var g = war.grand
	if not _began:
		_began = true
		g.store = 0.60
		g.hold_sec = float(BOOK.hold[lv()])
		g.high_sec = float(BOOK.high[lv()])
		g.flow = FLOW
		_cross()
	_slow_cd = maxf(0.0, _slow_cd - delta)
	_doubt_cd = maxf(0.0, _doubt_cd - delta)
	peak = maxi(peak, g.in_foe)
	match stage:
		CROSS:
			_cross_tick(delta)
		FEIGN:
			_doubt_tick()
			if _enter_t >= 0.0:
				_enter_t -= delta
			# 물러나지 않고 버티면 둑이 먼저 말한다
			if g.store >= 1.0 and g.over > g.hold_sec * 0.4 and not _said.has("hurry"):
				_said["hurry"] = true
				battle.hud.note("둑이 오래 버티지 못한다 — 어서 못 이기는 척 물러나라", false)
		FLED:
			_doubt_tick()
			_chase_tick(delta)
		SURGE:
			_surge_step(delta)
		HALF:
			_half_tick(delta)
	if _end_t >= 0.0:
		_end_t -= delta
		if _end_t < 0.0:
			# 강이 막고 있으니 쫓지 않는다: 건너온 적은 흩어지고, 강 건너의 이십만도 달아난다
			war.army.over = true
			war.waves = []
			for s in battle.crowd.sq_team.size():
				if battle.crowd.sq_team[s] == 1:
					battle.crowd.sq_morale[s] = -1.0
			Game.sfx("roar", 0.0)
			battle.field.extra.scatter()
			battle._set_phase("victory")


## 중군과 좌군이 먼저 강을 건넌다. 장수는 함께 가면 된다. 새벽에 들이쳐, 적의 앞줄은 아직 채비가 덜 되었다
func _cross() -> void:
	for u in _line[0]:
		u.pow = 0.62
		u.pow_t = 80.0
	hurt0 = war.army.alive_units(1).reduce(func(a, u): return a + u.men, 0)
	var to: Array = _line[0].duplicate()
	for u in war.army.alive_units(0):
		if u.kind != Army.INF or to.is_empty() or u.name == "예비대":
			continue
		var t = to[0]
		for v in to:
			if absf(v.pos.x - u.pos.x) < absf(t.pos.x - u.pos.x):
				t = v
		to.erase(t)
		war.army.order(u, Army.ATTACK, Vector2.INF, t, "story")
	battle.hud.note("절반이 강을 건넌다 — 함께 가서 용저의 앞줄을 쳐라", true)


func _lost_foes() -> int:
	return maxi(0, hurt0 - war.army.alive_units(1).reduce(func(a, u): return a + u.men, 0))


func _cross_tick(_delta: float) -> void:
	var need: int = BOOK.hurt[lv()]
	var there: bool = battle.hero.pos2().y < Battlefield.bed_z(battle.hero.pos2().x) - Battlefield.BED_HALF
	if (_lost_foes() >= need or war.clock > 55.0) and there and battle.hero.state != "dead" and battle.officer == null:
		_long_ju()


func _long_ju() -> void:
	stage = FEIGN
	var h: Vector2 = battle.hero.pos2()
	_ride_out(Vector2(clampf(h.x + 3.0, -40.0, 40.0), minf(h.y - 13.0, -46.0)), "세게 치지 말고, 못 이기는 척 물러나라")
	champ.stay = champ.max_hp * 0.6            # 아직은 벨 때가 아니다
	champ.leash = 30.0
	for u in _line[0]:
		u.pow_t = 0.0                          # 장수가 나오자 앞줄도 기운을 되찾는다
	_enter_t = 2.2
	battle.objective = objective()


func _ride_out(at: Vector2, say: String) -> void:
	var look := {"cloth": Color("#2a5a50"), "armor": Color(0.13, 0.12, 0.12), "trim": Color("#c8a24a"), "cape": Color("#6d1f1a"), "cap": true, "weapon": "ji"}
	battle.spawn_champion("용저", "초의 맹장 — 한신을 겁쟁이라 비웃는다", "fierce", at, float(BOOK.hp[lv()]), at,
		{"look": look, "weapon": "ji", "size": 1.26, "run": float(BOOK.run[lv()]), "might": 1.15, "killer": "용저", "face": true, "tip": say})
	champ = battle.officer
	_hp_seen = champ.hp


## 너무 잘 싸우면 용저가 의심한다. 맞아 주면 더 우쭐해진다
func _doubt_tick() -> void:
	if champ == null or champ.dead:
		return
	if champ.hp < _hp_seen - 0.5:
		var k: float = (_hp_seen - champ.hp) / champ.max_hp
		pride = maxf(0.0, pride - k * 0.9)
		if _doubt_cd <= 0.0 and stage == FLED and k > 0.02:
			_doubt_cd = 6.0
			battle.hud.pop("용저가 의심한다 — 져 주어라", false)
	_hp_seen = champ.hp


func officer_hurt(_o) -> void:
	pass


## 영웅이 용저에게 맞았다
func hero_hurt() -> void:
	if stage == FLED:
		pride = minf(1.0, pride + 0.06)


# ---------- 단추(R) ----------
## 대계의 단추를 이 싸움의 차례에 맞게 쓴다. 참이면 여기서 다 했다
func grand_use() -> bool:
	match stage:
		CROSS:
			battle.hud.pop("아직이다 — 건너가 용저를 쳐라", false)
		FEIGN:
			if _enter_t < 0.0:
				_flee()
		FLED:
			if war.grand.in_foe < FULL:
				battle.hud.pop("아직이다 — 적이 강바닥에 들어서지 않았다", false)
			else:
				_burst()
	return true


func grand_label() -> String:
	match stage:
		CROSS:
			return "때를 기다린다"
		FEIGN:
			return "못 이기는 척 물러난다"
		FLED:
			return "둑을 터라"
	return "둑을 텄다"


## 가득 찬 둑이 버티지 못하고 저절로 터진다
func grand_full() -> bool:
	if stage in [CROSS, FEIGN, FLED]:
		_burst()
	return true


## 아래 가운데에 크게 뜨는 단추. null이면 대계의 것을 그대로 쓴다
func grand_call():
	var g = war.grand
	match stage:
		FEIGN:
			if _enter_t >= 0.0:
				return {}
			return {"title": "못 이기는 척 물러나라", "say": "겁먹은 듯이 등을 보여, 용저를 강바닥으로 꾄다"}
		FLED:
			if g.in_foe < FULL:
				return {"wait": true, "title": "", "say": _bait_say()}
			var say := "강바닥의 적 %d명 · 물 %d%%" % [g.in_foe, int(g.store * 100.0)]
			if step < 2:
				say += " — 본대는 아직 저쪽에 있다"
			if g.in_us > 5:
				return {"title": "둑을 터라", "say": say + " — 우리 병사 %d명도 안에 있다" % g.in_us, "col": Color("#8a2f10")}
			return {"title": "둑을 터라", "say": say}
	return {}


func _bait_say() -> String:
	if champ == null or champ.dead:
		return ""
	var d: float = champ.pos2().distance_to(battle.hero.pos2())
	if d > LOST:
		return "너무 멀다 — 용저가 걸음을 늦춘다. 조금만 가까이"
	return "용저와 떨어지지 말고 우리 쪽 강둑으로 달아나라"


## 거짓 후퇴(佯不勝 還走)
func _flee() -> void:
	stage = FLED
	fled_t = 0.0
	pride = maxf(pride, 0.05)
	war.grand.lured = true
	war.stats["lured"] = 1
	battle.say(battle.hero_id, "s_lure", 5)
	battle.hud.banners.clear()
	battle.hud.banner("거짓 후퇴", "겁먹은 듯이 등을 보여라", true, 1.8)
	Game.sfx("drum", 0.0, 1.3)
	Game.learned("plot")
	for u in war.army.alive_units(0):
		var bank := Battlefield.bed_z(u.pos.x) + Battlefield.BED_HALF
		if u.kind == Army.CAV:
			war.army.order(u, Army.MOVE, Vector2(signf(u.pos.x + 0.1) * 42.0, bank + 12.0), null, "player")
		elif u.pos.y < bank + 5.0:
			war.army.order(u, Army.BACK, Vector2(u.pos.x * 0.92, bank + 10.0), null, "player")
	champ.home = Vector2.INF
	battle.objective = objective()


## 용저가 쫓는 동안: 가까이 두고 달아날수록 우쭐해진다
func _chase_tick(delta: float) -> void:
	fled_t += delta
	var h: Vector2 = battle.hero.pos2()
	if champ != null and not champ.dead:
		var d: float = champ.pos2().distance_to(h)
		if battle.hero.state != "dead":
			if d < NEAR:
				pride = minf(1.0, pride + delta / float(BOOK.pride[lv()]))
			elif d > LOST:
				pride = maxf(0.0, pride - delta / 16.0)
				if _slow_cd <= 0.0:
					_slow_cd = 9.0
					battle.hud.pop("용저가 걸음을 늦춘다 — 너무 멀리 달아났다", false)
		champ.run = float(BOOK.run[lv()]) * (1.0 if d < LOST else 0.45)
	while step < 3 and pride >= float(STEPS[step]):
		_call_line(step)
		step += 1
	# 쫓아 나온 부대는 눈앞의 우리에게 덤빈다
	for k in step:
		for u in _line[k]:
			if not u.broken and u.kind != Army.BOW and u.order != Army.CHARGE and u.engaged < 0.1:
				war.army.order(u, Army.CHARGE, Vector2.INF, null, "story")


func _call_line(k: int) -> void:
	for u in _line[k]:
		if u.broken:
			continue
		u.frozen = 0.0
		if u.kind == Army.BOW:
			war.army.order(u, Army.MOVE, Vector2(u.pos.x, Battlefield.bed_z(u.pos.x) - 2.0), null, "story")
		else:
			war.army.order(u, Army.CHARGE, Vector2.INF, null, "story")
	match k:
		0:
			battle.foe_say("x_chase")
			battle.hud.note("용저의 선봉이 쫓아온다", true)
			Game.sfx("roar", -3.0, 0.9)
		1:
			battle.hud.note("용저의 본대가 모두 강으로 쏟아진다 — 강바닥이 찰 때를 기다려라", true)
			Game.sfx("horn", -3.0, 0.8)
			Game.sfx("roar", 0.0, 0.85)
		2:
			battle.hud.note("용저가 남은 군사까지 불러들인다", true)


# ---------- 둑이 터진다 ----------
func _burst() -> void:
	stage = SURGE
	_part_done = false
	var h = battle.hero
	h.inv_t = 14.0
	h.control = false
	battle._cine_snap = true
	battle.hud.banners.clear()
	battle.hud.banner("둑을 터라", "", true, 1.6)
	Game.sfx("horn", 0.0)
	Game.sfx("quake", -2.0, 0.7)
	battle.field.extra.burst()
	var f = war.grand.flood
	f.release(FLOW, war.grand.store)
	f.front = Field.DAM_X + 7.0
	# 둑이 터지는 동안 싸움터의 시간은 거의 멈춘다: 강바닥의 적이 빠져나가지 못한다
	cine(0.06, 60.0)


var _part_done := false

func _surge_step(delta: float) -> void:
	var g = war.grand
	if not _part_done:
		var rdt := delta / maxf(Engine.time_scale, 0.0001)
		var was := _cine_t
		_cine_t += rdt
		var c := Battlefield.bed_z(Field.DAM_X)
		battle.field.extra.blow(rdt)
		g.flood.speed = 15.0
		g.flood.tick(rdt)
		var u := clampf(_cine_t / CUT, 0.0, 1.0)
		battle.cine_pos = Vector3(Field.DAM_X - 17.0 - u * 7.0, 2.6 + u * 1.9, c + 7.5 + u * 3.0)
		battle.cine_look = Vector3(Field.DAM_X - 1.0 - u * 6.0, 1.3, c - 0.5)
		Game.shake = maxf(Game.shake, 0.5 * smoothstep(0.1, 0.7, _cine_t))
		if was < 0.25 and _cine_t >= 0.25:
			Game.sfx("crack", 0.0, 0.7)
			Game.sfx("flood", -5.0)
			for i in 9:
				battle.fx.splash(Vector3(Field.DAM_X - 1.5, 0.4 + (i % 3) * 0.5, c - 6.0 + i * 1.5), Vector3(-1.0, 0.8, 0.0), false, true)
		if _cine_t >= CUT:
			_part_done = true
			_cine_t = -1.0
			Game.reset_time()
			g._release()
		return
	# 물머리가 용저를 덮치면 우리 쪽 둑으로 밀려 올라온다
	if champ != null and not champ.dead and not _washed:
		var p: Vector2 = champ.pos2()
		if (g.flood.front - p.x) * FLOW > -1.0 and Battlefield.in_bed(p, 1.0):
			_washed = true
			var x: float = p.x + FLOW * 4.0
			champ.position = battle.gpos(Vector2(x, Battlefield.bed_z(x) + Battlefield.BED_HALF + 2.6), 0.0)
			champ.stagger = 3.0
	if g._cine_t > 4.2 and not _said.has("flood"):
		_said["flood"] = true
		battle.foe_say("x_flood")
	if g.stage in [g.AFTER, g.DONE]:
		_cut_off()


## 강이 적을 둘로 갈랐다
func _cut_off() -> void:
	stage = HALF
	swept = war.grand.took[1]
	war.army.tide_hi = 100.0
	battle.objective = objective()
	if battle.hero.state != "dead":
		battle.hero.hp = maxf(battle.hero.hp, battle.hero.max_hp * 0.45)          # 물이 적을 끊어 준 사이 숨을 고른다
	if champ != null and not champ.dead:
		var p: Vector2 = champ.pos2()
		_over_there = p.y < Battlefield.bed_z(p.x)
		champ.stay = 0.0
		champ.hp = maxf(champ.hp, champ.max_hp * 0.78)      # 돌아갈 길이 끊긴 맹장은 다시 이를 악문다
		champ.might = 1.35
		_hp_seen = champ.hp
		if _over_there:
			champ.home = Vector2(p.x, minf(p.y, Battlefield.bed_z(p.x) - Battlefield.BED_HALF - 5.0))
			champ.leash = 9.0
			battle.hud.note("용저는 건너오지 않았다 — 물이 빠지면 남은 군사를 이끌고 온다", false)
		else:
			battle.hud.banner("용저가 끊겼다", "건너온 적은 절반이 못 된다 — 물이 빠지기 전에 용저를 베어라", true, 3.2)
			battle.say(battle.hero_id, "b_duel", 4, 1.4)
	else:
		_over_there = true
	# 강 건너에 남은 부대는 물가에서 발만 구른다
	for u in war.army.alive_units(1):
		if u.pos.y < Battlefield.bed_z(u.pos.x):
			war.army.order(u, Army.HOLD, Vector2(u.pos.x, minf(u.pos.y, Battlefield.bed_z(u.pos.x) - Battlefield.BED_HALF - 5.0)), null, "story")
			u.frozen = 9999.0


func _half_tick(_delta: float) -> void:
	if _back or war.grand.stage != war.grand.DONE or slain:
		return
	_back = true
	if champ == null and battle.officer == null:
		_ride_out(Vector2(clampf(battle.hero.pos2().x, -30.0, 30.0), Battlefield.bed_z(0.0) - Battlefield.BED_HALF - 6.0), "쉼 없이 몰아친다")
	if champ != null and not champ.dead:
		champ.home = Vector2.INF
		_over_there = false
	var n := 0
	for u in war.army.alive_units(1):
		if u.frozen > 100.0:
			u.frozen = 0.0
			war.army.order(u, Army.CHARGE, Vector2.INF, null, "story")
			n += u.men
	if n > 0:
		battle.hud.banner("물이 빠졌다", "강 건너에 남았던 적 %d명이 건너온다" % n, false, 2.8)
		Game.sfx("drum", 0.0, 0.8)


func officer_fell(o) -> Array:
	if o != champ:
		return ["적장을 베었다", o.title]
	slain = true
	war.stats["slain"] = 1
	_end_t = 2.6
	war.army.add_tide(40.0)
	for u in war.army.alive_units(1):
		war.army.shock(u, 40.0, 120.0, "장수를 잃음")
	return ["용저를 베었다", "강 건너의 군사가 흩어져 달아난다"]


# ---------- 끝 ----------
func no_chase() -> bool:
	return slain


func on_rout() -> void:
	battle.field.extra.scatter()


func on_win() -> Array:
	battle.field.extra.scatter()
	return ["용저를 깨뜨렸다", "강 동쪽의 군사는 흩어져 달아났다"]


func win_cam(u: float) -> Array:
	return [Vector3(10.0 - u * 6.0, 7.5 + u * 2.5, -7.0 + u * 2.0), Vector3(-6.0, 2.0, -74.0)]


func win_sec() -> float:
	return 6.0


func start_key() -> String:
	return ""


func objective() -> String:
	match stage:
		CROSS:
			return "강을 건너 용저의 앞줄을 쳐라"
		FEIGN:
			return "못 이기는 척 물러나라"
		FLED:
			return "용저를 달고 우리 쪽 강둑으로 달아나라"
		HALF:
			return "물이 빠지기 전에 용저를 베어라" if not _over_there else "건너온 적을 치고 용저를 기다려라"
	return "둑을 터라"


func tip() -> String:
	return "용저는 장군을 가랑이 밑을 긴 겁쟁이로 압니다. 져 주는 척하면, 앞뒤 없이 쫓아올 것입니다."


## 많이 쓸어 보내고, 물이 빠지기 전에 용저를 베고, 덜 잃을수록 높다
func score(_base: float) -> float:
	var h = battle.hero
	return 60.0 + swept * 0.55 + battle.crowd.alive_count(0) * 0.6 + (45.0 if slain and not _back else 0.0) \
		+ h.kills * 0.2 + h.parries * 5.0 - h.damage_taken * 0.12


func grade_at() -> Array:
	return [315, 265]


func score_how() -> String:
	return "물에 휩쓸린 적 · 살린 군사 · 물이 빠지기 전에 벤 용저 · 처치 · 받아치기 · 덜 맞기"


func result_head(win: bool) -> String:
	return "용저를 깨뜨렸다" if win else "용저를 이기지 못했다"


func result_end(win: bool) -> String:
	return "용저가 과연 기뻐하며 말하였다. “내 진작 한신이 겁쟁이인 줄 알았다.” … 물이 크게 이르니, 용저의 군사는 태반이 건너지 못하였다. — 『사기』 「회음후열전」" if win else ""


func next_tip(_win: bool) -> String:
	if swept > 0:
		return ""
	return "용저가 나오면 못 이기는 척 물러나고(R), 강바닥에 적이 몰렸을 때 둑을 튼다(R)"


# ---------- 화면 ----------
func right() -> Dictionary:
	match stage:
		FLED:
			return {"title": "용저의 자만", "value": "%d%%" % int(pride * 100.0), "value_col": Color("#8a1c12") if pride > 0.4 else Game.INK2,
				"say": "모두 쫓아온다" if step >= 2 else ("선봉이 쫓아온다" if step == 1 else "아직 의심한다")}
		HALF:
			return {"title": "물에 쓸려 간 적", "value": str(swept), "value_col": Color("#23435c"), "say": "물이 빠졌다" if _back else "강이 길을 막고 있다"}
	return {}


func marks() -> Array:
	match stage:
		CROSS:
			var u = _front()
			if u == null:
				return []
			return [{"at": u.pos, "glyph": "敵", "k": clampf(float(_lost_foes()) / float(BOOK.hurt[lv()]), 0.0, 1.0), "text": "용저의 앞줄", "col": Game.CHU}]
		FLED:
			var x: float = clampf(battle.hero.pos2().x, -30.0, 30.0)
			return [{"at": Vector2(x, Battlefield.bed_z(x) + Battlefield.BED_HALF + 8.0), "glyph": "岸", "k": pride, "text": "우리 쪽 강둑", "col": Color("#c2410c")}]
		HALF:
			if champ != null and not champ.dead and not _over_there:
				return [{"at": champ.pos2(), "glyph": "龍", "k": champ.hp / champ.max_hp, "text": "용저", "col": Color("#8a1c12")}]
	return []


func _front():
	var h: Vector2 = battle.hero.pos2()
	var best = null
	for u in _line[0]:
		if not u.broken and (best == null or u.pos.distance_to(h) < best.pos.distance_to(h)):
			best = u
	return best


func bot_goal() -> Dictionary:
	match stage:
		CROSS:
			var u = _front()
			return {} if u == null else {"at": u.pos, "r": 7.0, "units": 0, "foe": u, "lead": true}
		FEIGN, FLED:
			var x: float = clampf(battle.hero.pos2().x, -26.0, 26.0)
			return {"at": Vector2(x, Battlefield.bed_z(x) + Battlefield.BED_HALF + 8.0), "r": 4.0, "units": 0, "foe": null, "bait": champ.pos2() if champ != null else Vector2.INF, "run": stage == FLED}
		SURGE:
			return {"at": Vector2.ZERO, "r": 4.0, "units": 0, "foe": null, "still": true}
	return {}


func bot_note() -> String:
	var g = war.grand
	return "마디 %d · 자만 %d%% · 줄 %d · 물 %d%% · 강바닥의 적 %d(가장 많았을 때 %d) 우리 %d · 쓸림 %d · 용저 %s%s" % [stage, int(pride * 100.0), step, int(g.store * 100.0), g.in_foe, peak, g.in_us, swept,
		"-" if champ == null else ("쓰러짐" if slain else "%d/%d (%dm)" % [int(champ.hp), int(champ.max_hp), int(champ.pos2().distance_to(battle.hero.pos2()))]), " · 물 빠짐" if _back else ""]
