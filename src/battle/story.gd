extends Node3D
## 열전(列傳)의 한 싸움: 그 영웅만의 전장과 규칙.
## 군대·명령·작전·사기는 지도 싸움과 똑같이 war.gd가 맡고, 여기서는 그 싸움에만 있는 것을 맡는다 —
## 다투는 자리(요충지), 그것을 빼앗겼을 때 적에게 일어나는 큰일, 우리에게 남은 시간, 앞뒤 이야기.
## 새 싸움을 더할 때는 CFG에 싸움 설정을, BOOK에 이 싸움만의 규칙을 적는다.

const Army = preload("res://src/battle/army.gd")
const Battlefield = preload("res://src/battle/battlefield.gd")

## main.gd가 Game.battle_setup에 넣는 싸움 설정(지도 싸움과 같은 꼴)
const CFG := {
	"julu": {"story": "julu", "hero_id": "xiangyu", "hero": "항우", "place": "거록", "prov": "", "kind": "field", "terrain": "plain", "defending": false,
		"us_name": "초", "us_seal": "楚", "us_troops": 50000, "us_train": 82.0, "them_name": "진", "them_seal": "秦", "them_color": "#24211f",
		"them_troops": 200000, "them_train": 66.0, "them_leader": "왕리", "them_id": "wangli", "ratio": 1.2, "wall": 0.0, "surprise": false,
		"allies": ["fanzeng", "longju", "zhonglimei"], "sky": "clear", "odds": 0.5},
}

## 이 싸움만의 것. spot = 다투는 자리(있는 곳, 반지름, 붙들어야 하는 초), days = 남은 양식(날), day = 하루의 길이(초, 쉬움·보통·어려움)
const BOOK := {
	"julu": {
		"layout": "julu", "title": "거록 鉅鹿", "year": "기원전 207년 겨울",
		"cards": [["거록 — 기원전 207년 겨울", "진의 왕리가 조나라 성을 에워쌌다"],
			["벽 위에서 구경만 하였다", "구하러 온 제후의 진이 열 남짓, 나서는 군대는 없었다"],
			["항우가 강을 건넜다", "솥을 깨고 배를 가라앉히고, 사흘 치 양식만 남겼다"]],
		"tip": "적의 목줄은 저 군량길입니다. 장군께서 기병과 한 부대를 이끌고 끊으십시오.",
		"spot": {"name": "용도(甬道)", "what": "적의 군량길", "at": Vector2(34.0, -20.0), "r": 10.5, "sec": 24.0, "guard": "소각의 부대", "bows": "용도의 쇠뇌"},
		# 다투는 자리를 지키는 장수: 살아 있는 동안에는 길을 다 끊지 못한다
		"champ": {"name": "소각", "side": "용도를 지키는 진의 장수", "style": "fierce", "hp": 330.0, "cap": 0.6},
		"days": 3, "day": [120.0, 100.0, 84.0], "every": [50.0, 42.0, 36.0], "waves": 9, "vigor": [1.45, 1.25, 1.12],
	},
}

var battle = null
var war = null
var id := ""
var book := {}
var t := 0.0
## 요충지: 붙든 정도 0~1, 끊었는가
var hold_k := 0.0
var cut := false
var foes_near := 0
var ours_near := 0
var guard = null               # 요충지를 지키는 적 부대
var bows = null                # 그 곁의 쇠뇌
var champ = null               # 요충지를 지키는 적장(officer.gd)
var _champ_said := false
var _helped := false
var _sent := 0
## 남은 양식: 며칠째인지, 오늘이 얼마나 갔는지(0~1)
var day := 1
var day_k := 0.0
var hungry := false
var _leak := 0.0
var _card := -1
var _cine_t := -1.0
var _bowed := false


static func cfg_of(story_id: String) -> Dictionary:
	return (CFG[story_id] as Dictionary).duplicate(true)


func setup(b, story_id: String) -> void:
	battle = b
	id = story_id
	book = BOOK[id]


func layout() -> String:
	return String(book.layout)


# ---------- 앞 이야기: 세 장면을 비추며 자막 세 줄 ----------
func intro_len() -> float:
	return 3.4 * Array(book.cards).size() + 0.6


## 돌려줌: [카메라 자리, 보는 곳]
func intro_cam(pt: float) -> Array:
	var n := mini(int(pt / 3.4), Array(book.cards).size() - 1)
	if n != _card:
		_card = n
		var c: Array = book.cards[n]
		battle.hud.banner(String(c[0]), String(c[1]), n == 2, 3.3)
		battle._cine_snap = true
		if n == 2:
			battle.say(battle.hero_id, "b_start_julu", 4, 0.5)
			Game.sfx("drum", -2.0, 0.8)
	var u := (pt - 3.4 * n) / 3.4
	match n:
		0:
			return [Vector3(6.0 + u * 7.0, 15.0 - u * 1.5, -18.0), Vector3(33.0, 3.0, -62.0)]
		1:
			return [Vector3(-34.0 - u * 5.0, 6.5, 4.0 - u * 6.0), Vector3(-74.0, 7.0, -24.0)]
	return [Vector3(-16.0 + u * 5.0, 5.5 + u * 1.0, 1.0 - u * 3.0), Vector3(-3.0, 1.8, 22.0)]


# ---------- 군대 ----------
## war.spawn()이 두 군대를 세운 다음 부른다
func muster(w) -> void:
	war = w
	var lv := clampi(int(Game.settings.difficulty), 0, 2)
	var army = w.army
	# 요충지를 지키는 부대: 용도의 문 앞에서 떠나지 않는다
	var m: float = 74.0 + [-6.0, 0.0, 6.0][lv]
	guard = army.add_unit(1, Army.INF, String(book.spot.guard), book.spot.at, -PI * 0.5, 60, m + 12.0, 2.0, 70.0)
	army.place(guard, book.spot.at + Vector2(-1.5, 0.0), -PI * 0.5)
	bows = army.add_unit(1, Army.BOW, String(book.spot.bows), book.spot.at, -PI * 0.5, 30, m, 1.4, 26.0)
	army.place(bows, book.spot.at + Vector2(-1.0, -13.0), -PI * 0.4)
	w.foe0 += guard.men0 + bows.men0
	# 군량이 들어가는 동안에는 새 부대가 끝없이 온다(많아야 waves번)
	w.waves = []
	_next_wave(lv, 0.9)
	# "초의 군사는 하나가 열을 당하지 않는 이가 없었다" — 솥을 깬 군대는 억세고, 양식이 남은 동안 잘 달아나지 않는다
	army.vigor[0] = float(army.vigor[0]) * float(Game.arg_value("--us-vigor", str(book.vigor[lv])))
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


func _next_wave(lv: int, early: float = 1.0) -> void:
	if cut or _sent >= int(book.waves):
		return
	_sent += 1
	var m: float = 84.0 + [-6.0, 0.0, 6.0][lv]
	var hp: float = 1.7 * [0.88, 1.0, 1.1][lv]
	var units := [[Army.INF, "왕리의 보병", 60, m, hp, 36.0]]
	match _sent % 3:
		1:
			units.append([Army.CAV, "왕리의 기병", 30, m, hp, 40.0])
		2:
			units.append([Army.INF, "장성군 보병", 60, m, hp, 36.0])
		0:
			units.append([Army.BOW, "장성군 쇠뇌", 45, m, hp, 26.0])
	war.waves.append({"name": "장성군" if _sent > 1 else "왕리의 군사", "t": float(book.every[lv]) * early, "units": units, "side": "", "warned": false})


# ---------- 싸우는 동안 ----------
func tick(delta: float) -> void:
	t += delta
	var lv := clampi(int(Game.settings.difficulty), 0, 2)
	if not cut and war.waves.is_empty() and war.army.alive_units(1).size() < 9:
		_next_wave(lv)
	# 군량길이 살아 있는 동안 적은 무너지지 않는다
	if not cut:
		war.army.tide = minf(war.army.tide, 82.0)
	_guard_tick()
	_spot_tick(delta)
	_day_tick(delta, lv)
	if cut:
		_starve(delta)
		# 굶은 군대가 얼마 남지 않으면 남은 것도 흩어진다
		if not war.army.over and war.waves.is_empty():
			var left := 0
			for u in war.army.alive_units(1):
				left += u.men
			if left < 38:
				war.army.over = true
				war._on_tide_full(true)
	if _cine_t >= 0.0:
		_cine_tick(delta)


func _champ_tick() -> void:
	if cut or not book.has("champ"):
		return
	var at: Vector2 = book.spot.at
	if champ == null and battle.officer == null and battle.hero.state != "dead" and battle.hero.pos2().distance_to(at) < 15.0:
		var c: Dictionary = book.champ
		var lv := clampi(int(Game.settings.difficulty), 0, 2)
		battle.spawn_champion(String(c.name), String(c.side), String(c.style), at + Vector2(1.5, 0.0), float(c.hp) * [0.8, 1.0, 1.2][lv], at)
		champ = battle.officer


## 적장이 쓰러졌을 때 큰 글씨 [제목, 풀이]
func officer_fell(o) -> Array:
	if o != champ:
		return ["왕리를 사로잡았다", "진의 장성군이 우두머리를 잃었다"]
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
	var crowd = war.crowd
	ours_near = crowd.query(s.at, s.r, 0).size()
	foes_near = crowd.query(s.at, s.r, 1).size()
	var w := float(ours_near)
	if battle.hero.state != "dead" and battle.hero.pos2().distance_to(s.at) < s.r:
		w += 24.0
	for a in battle.allies:
		if a.up() and a.pos2().distance_to(s.at) < s.r:
			w += 6.0
	var was := hold_k
	if w >= 10.0 and w > foes_near * 1.25:
		var top := 1.0
		if champ == null or not champ.dead:
			top = float(book.champ.cap) if book.has("champ") else 1.0
			if hold_k >= top - 0.01 and not _champ_said:
				_champ_said = true
				battle.hud.note("%s 살아 있는 한 길을 다 끊지 못한다" % World.i_ga(String(book.champ.name)), false)
		hold_k = maxf(hold_k, minf(top, hold_k + delta / float(s.sec) * clampf(w / 34.0, 0.55, 1.5)))
	elif foes_near > w:
		hold_k = maxf(0.0, hold_k - delta / 40.0)
	if was < 0.02 and hold_k >= 0.02:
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
	battle.field.julu.burn(battle.fx)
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
	_cine_t = 0.0
	battle.cine_cam = true
	battle.hud.letterbox_target = 1.0
	battle.hud.pops.clear()
	Game.slowmo(0.35, 3.2)


func _cine_tick(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.0001)
	_cine_t += real
	battle.cine_pos = Vector3(16.0 - _cine_t * 1.2, 15.0 + _cine_t * 1.6, 6.0 + _cine_t * 1.5)
	battle.cine_look = Vector3(40.0, 1.0, -22.0 - _cine_t * 3.0)
	if _cine_t > 3.6:
		_cine_t = -1.0
		battle.cine_cam = false
		battle.hud.letterbox_target = 0.0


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
func _day_tick(delta: float, lv: int) -> void:
	if hungry:
		_leak_us(delta)
		return
	day_k += delta / float(book.day[lv])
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

var _hunger := 0.0


## 남은 양식(날) — 화면의 셈
func food() -> float:
	return maxf(0.0, float(book.days) - float(day - 1) - day_k)


# ---------- 끝 ----------
## 적이 무너지는 순간(추격이 시작될 때)
func on_rout() -> void:
	# 섭간은 항복하지 않고 스스로 불타 죽었다(『사기』 「항우본기」)
	battle.field.julu.burn_camp(battle.fx)
	battle.hud.note("섭간이 항복하지 않고 제 진에 불을 질렀다", true)


func on_win() -> Array:
	battle.field.julu.bow()
	return ["거록을 구했다", "제후의 장수들이 무릎으로 걸어 들어와, 감히 올려다보지 못했다"]


func win_key() -> String:
	return "b_win_julu"


func start_key() -> String:
	return "j_road"


func objective() -> String:
	if cut:
		return "굶은 진군을 무너뜨려라"
	return "용도를 끊어라 — 적의 군량길"
