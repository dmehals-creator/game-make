extends "res://src/battle/story.gd"
## 열전 — 항우 「거록」(기원전 207년 겨울). 적의 군량길 용도를 끊으면 적이 굶기 시작한다.
## 다투는 자리(요충지), 그것을 빼앗겼을 때 적에게 일어나는 큰일, 우리에게 남은 사흘 치 양식.

## 이 싸움만의 것. spot = 다투는 자리(있는 곳, 반지름, 붙들어야 하는 초), days = 남은 양식(날), day = 하루의 길이(초, 쉬움·보통·어려움)
const BOOK := {
	"spot": {"name": "용도(甬道)", "what": "적의 군량길", "at": Vector2(34.0, -20.0), "r": 10.5, "sec": 24.0, "guard": "소각의 부대", "bows": "용도의 쇠뇌"},
	# 다투는 자리를 지키는 장수: 살아 있는 동안에는 길을 다 끊지 못한다
	"champ": {"name": "소각", "side": "용도를 지키는 진의 장수", "style": "fierce", "hp": 330.0, "cap": 0.6},
	"days": 3, "day": [120.0, 100.0, 84.0], "every": [50.0, 42.0, 36.0], "waves": 9, "vigor": [1.45, 1.25, 1.12],
}

var book := BOOK
## 요충지: 붙든 정도 0~1, 끊었는가
var hold_k := 0.0
var cut := false
var foes_near := 0
var ours_near := 0
var guard = null               # 요충지를 지키는 적 부대
var bows = null                # 그 곁의 쇠뇌
var _champ_said := false
var champ_down := false
var _helped := false
var _knelt := 0                 # 이긴 뒤의 그림: 0 아직 · 1 제후의 군사들 · 2 다시 영웅
var _sent := 0
## 남은 양식: 며칠째인지, 오늘이 얼마나 갔는지(0~1)
var day := 1
var day_k := 0.0
var hungry := false
var _leak := 0.0
var _hunger := 0.0


func hill() -> Vector2:
	return Vector2(-24.0, -17.0)


# ---------- 앞 이야기 ----------
func cards() -> Array:
	return [["거록 — 기원전 207년 겨울", "진의 왕리가 조나라 성을 에워쌌다"],
		["벽 위에서 구경만 하였다", "구하러 온 제후의 진이 열 남짓, 나서는 군대는 없었다"],
		["항우가 강을 건넜다", "솥을 깨고 배를 가라앉히고, 사흘 치 양식만 남겼다"]]


func shot(n: int, u: float) -> Array:
	match n:
		0:
			return [Vector3(6.0 + u * 7.0, 15.0 - u * 1.5, -18.0), Vector3(33.0, 3.0, -62.0)]
		1:
			return [Vector3(-34.0 - u * 5.0, 6.5, 4.0 - u * 6.0), Vector3(-74.0, 7.0, -24.0)]
	return [Vector3(-16.0 + u * 5.0, 5.5 + u * 1.0, 1.0 - u * 3.0), Vector3(-3.0, 1.8, 22.0)]


# ---------- 군대 ----------
## war.spawn()이 두 군대를 세운 다음 부른다
func muster(w) -> void:
	super(w)
	var army = w.army
	# 요충지를 지키는 부대: 용도의 문 앞에서 떠나지 않는다
	var m: float = 74.0 + [-6.0, 0.0, 6.0][lv()]
	guard = army.add_unit(1, Army.INF, String(book.spot.guard), book.spot.at, -PI * 0.5, 60, m + 12.0, 2.0, 70.0)
	army.place(guard, book.spot.at + Vector2(-1.5, 0.0), -PI * 0.5)
	bows = army.add_unit(1, Army.BOW, String(book.spot.bows), book.spot.at, -PI * 0.5, 30, m, 1.4, 26.0)
	army.place(bows, book.spot.at + Vector2(-1.0, -13.0), -PI * 0.4)
	w.foe0 += guard.men0 + bows.men0
	# 군량이 들어가는 동안에는 새 부대가 끝없이 온다(많아야 waves번)
	w.waves = []
	_next_wave(0.9)
	# "초의 군사는 하나가 열을 당하지 않는 이가 없었다" — 솥을 깬 군대는 억세고, 양식이 남은 동안 잘 달아나지 않는다
	army.vigor[0] = float(army.vigor[0]) * float(Game.arg_value("--us-vigor", str(book.vigor[lv()])))
	for u in army.units:
		if u.team == 0:
			for s in u.squads:
				w.crowd.sq_floor[s] = 24.0


## 적의 줄은 서쪽(왼쪽)으로 치우쳐 선다: 동쪽 끝에는 용도와 그것을 지키는 부대가 있다
func arrange(inf: Array, bow: Array, cav: Array, z: float) -> void:
	for u in inf + bow:
		war.army.place(u, u.pos + Vector2(-11.0, 0.0), 0.0)
	for i in cav.size():
		war.army.place(cav[i], Vector2(-46.0 + i * 6.0, z + 2.0 - i * 13.0), 0.0)


func _next_wave(early: float = 1.0) -> void:
	if cut or _sent >= int(book.waves):
		return
	_sent += 1
	var m: float = 84.0 + [-6.0, 0.0, 6.0][lv()]
	var hp: float = 1.7 * [0.88, 1.0, 1.1][lv()]
	var units := [[Army.INF, "왕리의 보병", 60, m, hp, 36.0]]
	match _sent % 3:
		1:
			units.append([Army.CAV, "왕리의 기병", 30, m, hp, 40.0])
		2:
			units.append([Army.INF, "장성군 보병", 60, m, hp, 36.0])
		0:
			units.append([Army.BOW, "장성군 쇠뇌", 45, m, hp, 26.0])
	war.waves.append({"name": "장성군" if _sent > 1 else "왕리의 군사", "t": float(book.every[lv()]) * early, "units": units, "side": "", "warned": false})


# ---------- 싸우는 동안 ----------
func tick(delta: float) -> void:
	super(delta)
	if not cut and war.waves.is_empty() and war.army.alive_units(1).size() < 9:
		_next_wave()
	# 군량길이 살아 있는 동안 적은 무너지지 않는다
	if not cut:
		war.army.tide = minf(war.army.tide, 82.0)
	_guard_tick()
	_spot_tick(delta)
	_day_tick(delta)
	if cut:
		_starve(delta)
		# 굶은 군대가 얼마 남지 않으면 남은 것도 흩어진다
		if not war.army.over and war.waves.is_empty():
			var rest := 0
			for u in war.army.alive_units(1):
				rest += u.men
			if rest < 38:
				war.army.over = true
				war._on_tide_full(true)
	if _cine_t >= 0.0:
		battle.cine_pos = Vector3(16.0 - _cine_t * 1.2, 15.0 + _cine_t * 1.6, 6.0 + _cine_t * 1.5)
		battle.cine_look = Vector3(40.0, 1.0, -22.0 - _cine_t * 3.0)
		cine_step(delta, 3.6)


func _champ_tick() -> void:
	if cut:
		return
	var at: Vector2 = book.spot.at
	if champ == null and battle.officer == null and battle.hero.state != "dead" and battle.hero.pos2().distance_to(at) < 15.0:
		var c: Dictionary = book.champ
		battle.spawn_champion(String(c.name), String(c.side), String(c.style), at + Vector2(1.5, 0.0), float(c.hp) * [0.8, 1.0, 1.2][lv()], at)
		champ = battle.officer


## 적장이 쓰러졌을 때 큰 글씨 [제목, 풀이]
func officer_fell(o) -> Array:
	if o != champ:
		return ["왕리를 사로잡았다", "진의 장성군이 우두머리를 잃었다"]
	champ_down = true
	hold_k = minf(1.0, hold_k + 0.2)
	if guard != null and not guard.broken:
		war.army.shock(guard, 34.0, 90.0, "장수를 잃음")
	if bows != null and not bows.broken:
		war.army.shock(bows, 26.0, 60.0, "장수를 잃음")
	war.army.add_tide(8.0)
	return ["소각을 베었다", "용도의 문을 지킬 장수가 없다"]


## 지키는 부대는 문 앞을 떠나지 않고, 가까이 온 부대에게만 덤빈다
func _guard_tick() -> void:
	_champ_tick()
	if bows != null and not bows.broken and not cut and bows.order != Army.HOLD and bows.engaged < 0.1:
		war.army.order(bows, Army.HOLD, book.spot.at + Vector2(-1.0, -13.0), null, "story")
	if guard == null or guard.broken or cut:
		return
	var at: Vector2 = book.spot.at
	var near = war.army.nearest_foe(guard)
	if near != null and near.pos.distance_to(at) < 16.0:
		if guard.order != Army.ATTACK or guard.target != near:
			war.army.order(guard, Army.ATTACK, Vector2.INF, near, "story")
	elif guard.order != Army.HOLD and guard.pos.distance_to(at) < 5.0:
		war.army.order(guard, Army.HOLD, at, null, "story")
	elif guard.pos.distance_to(at) >= 5.0 and guard.order != Army.MOVE:
		war.army.order(guard, Army.MOVE, at + Vector2(-1.5, 0.0), null, "story")


func _spot_tick(delta: float) -> void:
	if cut:
		return
	var s: Dictionary = book.spot
	var pr := press_on(s.at, s.r)
	var w: float = pr[0]
	foes_near = pr[1]
	ours_near = war.crowd.query(s.at, s.r, 0).size()
	var was := hold_k
	if w >= 10.0 and w > foes_near * 1.25:
		var top := 1.0
		if champ == null or not champ.dead:
			top = float(book.champ.cap)
			if hold_k >= top - 0.01 and not _champ_said:
				_champ_said = true
				battle.hud.note("%s 살아 있는 한 길을 다 끊지 못한다" % World.i_ga(String(book.champ.name)), false)
		hold_k = maxf(hold_k, minf(top, hold_k + delta / float(s.sec) * clampf(w / 34.0, 0.55, 1.5)))
	elif foes_near > w:
		hold_k = maxf(0.0, hold_k - delta / 40.0)
	if was < 0.02 and hold_k >= 0.02:
		battle.field.extra.scatter()
		battle.hud.note("%s 끊고 있다 — 자리를 지켜라" % World.eul(String(s.name)), true)
		Game.sfx("drum", -2.0, 1.1)
	if hold_k > 0.12 and not _helped:
		_helped = true
		_rescue_spot()
	if hold_k >= 1.0:
		_cut_road()


## 적이 군량길을 구하러 가까운 부대 하나를 돌린다
func _rescue_spot() -> void:
	var best = null
	var bd := 1e9
	for u in war.army.alive_units(1):
		if u in [guard, bows] or u.kind == Army.BOW or u.frozen > 0.0:
			continue
		var d: float = u.pos.distance_to(book.spot.at) + (30.0 if u.engaged > 0.25 else 0.0)
		if d < bd:
			bd = d
			best = u
	if best == null:
		return
	var near = war.army.nearest_foe(best)
	for v in war.army.alive_units(0):
		if near == null or v.pos.distance_to(book.spot.at) < near.pos.distance_to(book.spot.at):
			near = v
	if near != null:
		war.army.order(best, Army.ATTACK, Vector2.INF, near, "story")
	battle.hud.banner("적이 군량길을 구하러 온다", "적 %s 돌아선다 — 버텨라" % World.i_ga(best.name), false, 2.2)
	Game.sfx("drum", -1.0, 0.75)


## 요충지를 빼앗았다: 불길이 길을 타고 번지고, 더 올 군대가 없어지고, 남은 적이 굶기 시작한다
func _cut_road() -> void:
	cut = true
	war.stats["cut"] = int(war.clock)
	war.waves = []
	battle.field.extra.burn(battle.fx)
	battle.hud.banner("용도가 끊겼다", "군량이 불탄다 — 진군 이십만이 굶는다", true, 3.4)
	battle.say(battle.hero_id, "j_cut", 5, 0.7)
	Game.sfx("gong", 0.0)
	Game.sfx("roar", -1.0)
	Game.add_shake(1.0)
	battle.hero.momentum = 100.0
	war.army.add_tide(26.0)
	war.army.vigor[1] = float(war.army.vigor[1]) * 0.76
	for u in war.army.alive_units(1):
		war.army.shock(u, 15.0, 46.0, "군량이 끊김")
	for u in war.army.alive_units(0):
		war.army.cheer(u, 12.0)
	if guard != null and not guard.broken:
		war.army.shock(guard, 90.0, 200.0, "군량이 끊김")
	# 카메라가 떠올라 길을 따라 타오르는 불을 보여 준다
	cine(0.35, 3.2)


func _starve(delta: float) -> void:
	_leak += delta
	if _leak < 1.0:
		return
	_leak = 0.0
	war.crowd.killer = "굶주림"
	for u in war.army.alive_units(1):
		for s in u.squads:
			war.crowd.lower(s, 0.75, "군량이 끊김")


# ---------- 사흘 치 양식 ----------
## 해가 기울었다가 새날이 밝는다. 사흘이 지나면 우리도 굶는다
func _day_tick(delta: float) -> void:
	if hungry:
		_leak_us(delta)
		return
	day_k += delta / float(book.day[lv()])
	battle.weather.hour(day_k)
	if day_k < 1.0:
		return
	day_k = 0.0
	day += 1
	battle.hud.ink_wipe(0.7)
	Game.sfx("gong", -6.0, 0.8)
	if day > int(book.days):
		hungry = true
		war.army.vigor[0] = float(war.army.vigor[0]) * 0.86
		for u in war.army.alive_units(0):
			for s in u.squads:
				war.crowd.sq_floor[s] = 0.0
		battle.hud.banner("양식이 떨어졌다", "우리 군사도 굶는다 — 어서 끝내야 한다", false, 3.0)
	else:
		battle.hud.banner(["", "첫날", "둘째 날", "셋째 날"][mini(day, 3)], "%s 치 양식이 남았다" % ["", "하루", "이틀", "사흘"][clampi(int(book.days) - day + 1, 1, 3)], day < int(book.days), 2.4)


func _leak_us(delta: float) -> void:
	_hunger += delta
	if _hunger < 1.0:
		return
	_hunger = 0.0
	for u in war.army.alive_units(0):
		for s in u.squads:
			war.crowd.lower(s, 0.55, "양식이 떨어짐")


## 남은 양식(날) — 화면의 셈
func food() -> float:
	return maxf(0.0, float(book.days) - float(day - 1) - day_k)


# ---------- 끝 ----------
## 적이 무너지는 순간(추격이 시작될 때)
func on_rout() -> void:
	# 섭간은 항복하지 않고 스스로 불타 죽었다(『사기』 「항우본기」)
	battle.field.extra.burn_camp(battle.fx)
	battle.hud.note("섭간이 항복하지 않고 제 진에 불을 질렀다", true)


func on_win() -> Array:
	return ["거록을 구했다", "제후의 장수들이 무릎으로 걸어 들어와, 감히 올려다보지 못했다"]


## 이긴 뒤: 벽 위에서 구경하던 제후의 군사들이 차례로 무릎을 꿇는다
func win_cam(t: float) -> Array:
	if t < 1.4 or t > 5.0:
		if t > 5.0 and _knelt == 1:
			_knelt = 2
			battle._cine_snap = true
		return []
	if _knelt == 0:
		_knelt = 1
		battle._cine_snap = true
		battle.field.extra.bow()
	var u := (t - 1.4) / 3.6
	return [Vector3(-62.4 + 0.9 * u, 7.9 - 0.5 * u, -35.0 + 4.2 * u), Vector3(-70.2, 4.6, -24.5 + 3.0 * u)]


func win_sec() -> float:
	return 7.4


func start_key() -> String:
	return "j_road"


func objective() -> String:
	if cut:
		return "굶은 진군을 무너뜨려라"
	return "용도를 끊어라 — 적의 군량길"


func tip() -> String:
	return "적의 목줄은 저 군량길입니다. 장군께서 기병과 한 부대를 이끌고 끊으십시오."


## 양식을 많이 남기고, 덜 잃고 끝낼수록 높다
func score(_base: float) -> float:
	var h = battle.hero
	return 80.0 + battle.crowd.alive_count(0) * 0.6 + food() * 40.0 + (30.0 if champ_down else 0.0) \
		+ h.kills * 0.3 + h.parries * 5.0 - h.damage_taken * 0.1


func grade_at() -> Array:
	return [350, 270]


func score_how() -> String:
	return "살린 군사 · 남은 양식 · 쓰러뜨린 적장 · 처치 · 받아치기 · 덜 맞기"


func result_head(win: bool) -> String:
	return "거록을 구했다" if win else "강을 등지고 쓰러졌다"


func result_end(win: bool) -> String:
	return "여러 장수는 모두 벽 위에서 구경만 하였다. 초의 군사는 하나가 열을 당하지 않는 이가 없었고, 초군의 함성이 하늘을 흔들었다. — 『사기』 「항우본기」" if win else ""


func cause_text(g: String, _n: int, win: bool) -> String:
	if g != "food":
		return ""
	return "용도를 끊어 적을 굶겼다 (싸운 지 %d초)" % int(war.stats.get("cut", 0)) if win else "사흘 치 양식이 떨어졌다"


func next_tip(_win: bool) -> String:
	return "" if cut else "용도를 먼저 끊어야 새 군대가 그친다 — 기병과 한 부대를 데리고 장수가 함께 간다"


func posts() -> Array:
	return [] if cut else [guard, bows]


## 군량길이 살아 있는 동안은 적이 또 온다
func locked() -> bool:
	return not cut


# ---------- 화면 ----------
func left() -> Dictionary:
	var say: String = "끊겼다 — 적이 굶는다" if cut else ("%d명이 막고 있다" % foes_near if foes_near > ours_near else ("끊는 중 %d%%" % int(hold_k * 100.0) if hold_k > 0.01 else "가서 붙들어라"))
	return {"title": String(book.spot.name), "k": 1.0 if cut else hold_k, "col": Color("#c2410c"), "say": say, "say_col": Color("#a63a10") if cut or hold_k > 0.01 else Game.INK2}


func right() -> Dictionary:
	var f := food()
	var pots := []
	for i in int(book.days):
		pots.append(clampf(f - float(i), 0.0, 1.0))
	return {"title": "양식", "value": "떨어졌다" if f <= 0.0 else ["", "하루 치", "이틀 치", "사흘 치"][clampi(ceili(f), 1, 3)],
		"value_col": Color("#a63a10") if f <= 1.0 else Game.INK2, "pots": pots, "pot_col": Color("#c8921f") if f > 1.0 else Color("#c2410c")}


func marks() -> Array:
	return [] if cut else [{"at": book.spot.at, "glyph": "糧", "k": hold_k, "text": String(book.spot.what)}]


func rings() -> Array:
	return [] if cut else [{"at": book.spot.at, "r": book.spot.r, "col": Color("#c2410c"), "text": "%s — %s. 붙들면 끊긴다" % [book.spot.name, book.spot.what]}]


func bot_goal() -> Dictionary:
	return {} if cut else {"at": book.spot.at, "r": 7.0, "units": 2, "foe": guard}


func bot_note() -> String:
	return "용도 %d%%%s (우리 %d · 적 %d) · 양식 %.1f" % [int(hold_k * 100.0), " 끊음" if cut else "", ours_near, foes_near, food()]
