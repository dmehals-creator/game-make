extends Node
## 대계(大計): 판을 통째로 뒤엎는 큰 계략. 한 싸움에 하나 — 작전 회의에서 비책 자리에 고르고, 비책 단추(R)로 때를 알린다.
## 수공 水攻: 상류를 막아 강을 말려 두고, 적이 강바닥에 몰렸을 때 둑을 튼다. 그림은 flood.gd.
## 화공 火攻: 마른 갈대밭으로 꾀어 들인 뒤 바람을 보아 불을 놓는다. 그림은 blaze.gd.
## 적도 같은 꾀를 쓴다(foe): 낌새를 보고 피하거나, 휩쓸린다.
## 다섯 걸음: 준비 → 꾀기 → 때 맞추기 → 터짐 → 뒤.

const Army = preload("res://src/battle/army.gd")
const Crowd = preload("res://src/battle/crowd.gd")
const Battlefield = preload("res://src/battle/battlefield.gd")
const Flood = preload("res://src/battle/flood.gd")
const Blaze = preload("res://src/battle/blaze.gd")

const PLANS := {
	"flood": {"name": "수공", "hanja": "水攻", "do": "상류를 막아 두었다가, 적이 강바닥에 몰렸을 때 둑을 튼다", "risk": "우군이 상류에 가 있다"},
	"blaze": {"name": "화공", "hanja": "火攻", "do": "갈대밭으로 꾀어 들인 뒤, 바람을 보아 불을 놓는다", "risk": "바람이 돌면 우리가 탄다"},
	# 열전 「해하」에만(story_hanxia.gd가 부린다). 고르는 대계(ORDER)에는 없다
	"wings": {"name": "두 날개", "hanja": "兩翼", "do": "가운데가 물러나며 항우를 불러들이고, 양옆의 날개를 놓아 덮는다", "risk": "오래 물러날수록 가운데가 닳는다"},
}
const ORDER := ["flood", "blaze"]

enum { NONE, FILL, SURGE, AFTER, DONE }

const FILL_SEC := 60.0            # 35%에서 가득 차기까지
const HOLD_SEC := 24.0            # 가득 찬 둑이 버티는 시간
const HIGH_SEC := 24.0            # 불어난 물이 길을 막는 시간
const MANY := 40                  # 이만큼 들어섰으면 때가 됐다
const CINE := 6.6                 # 볼거리의 길이(진짜 시간)
const CUT := 1.9                  # 강바닥에서 올려다보는 첫 장면
const CINE_FIRE := 8.4
const CUT_FIRE := 1.5             # 불화살이 날아가는 첫 장면
const CUT_WALL := 4.5             # 적의 등 뒤에서 불의 벽이 다가오는 둘째 장면
const EMBER := Color(0.90, 0.68, 0.47)      # 불이 하늘을 물들인 빛
## 적이 꾸민 대계
const SNARE := 28                 # 우리 병사가 이만큼 들어서면 터뜨린다
const WARN_SEC := [4.8, 4.0, 3.4]           # 낌새를 알아챈 뒤 터지기까지(난이도마다)
const DROWN := [0.40, 0.52, 0.64]            # 적의 물에 떠내려가는 몫(나머지는 강둑으로 기어 나온다)
const PATIENCE := 40.0            # 적이 제 쪽에서 꼼짝 않고 기다리는 시간
const BAIT_AT := 5.0              # 미끼 부대가 건너오기 시작하는 때
const TURN := 46.0                # 바람이 한 바퀴 도는 시간
## 싸움이 시작될 때 바람이 도는 자리: 적이 갈대밭에 들어설 즈음 바람이 적에게 돌게 한다(전장마다 적이 닿는 때가 다르다)
const WIND0 := {"siege": 0.50, "defend": 0.53}
const FAIR := 0.30                # 바람이 이만큼 적에게 불면 좋은 때

var war = null
var battle = null
var crowd = null
var army = null
var id := ""                      # 고른 대계("" = 비책을 골랐다)
var foe := false                  # 적이 쓰는 대계인가
var foe_plan := ""                # 적이 몰래 꾸며 둔 대계(낌새로만 알 수 있다)
var seized := false               # 적의 둑(매복)을 먼저 빼앗았다
var warn_t := -1.0                # 0 이상 = 낌새를 알아챘다. 터지기까지 남은 시간
var _in_t := 0.0
var _wait_t := 0.0
var _spring_t := 0.0
var _pulled := false
var _bait = null                  # 건너와 싸우다 달아나는 척하는 부대
var _bait_st := 0                 # 0 아직 · 1 건너온다 · 2 달아난다 · 3 끝
var _bait_t := 0.0
var _bait_e := 0.0
var stage := NONE
var store := 0.35                 # 상류에 모인 물
var over := 0.0                   # 가득 찬 뒤 지난 시간
var in_foe := 0                   # 강바닥의 적
var in_us := 0
var lured := false                # 거짓 후퇴로 꾀었다
var took := [0, 0]                # 휩쓸린 사람 [우리, 적]
var high := 0.0                   # 물이 잦아들기까지
var flood = null
var blaze = null
var wind := Vector2(0, -1)        # 바람(m/s)
var wind_k := 0.0                 # 적에게 부는 정도(-1 우리에게 ~ 1 적에게)
var _wt := 0.0
var _fuse := []                   # 불화살이 떨어질 자리 [자리, 때]
var _count_t := 0.0
var _cine_t := -1.0
var _at := Vector2.ZERO           # 볼거리의 가운데(적이 가장 몰린 곳)
var _seen := {}                   # 물머리가 이미 지나간 병사
var _told := false
var _said := {}
var _away := {}                   # 상류에 가 있는 부대 {name, men, morale, hp}
var _hero_hit := false
var _king_hit := false           # 몸소 나온 항우(war.king)도 물과 불에 한 번 휩쓸린다
var _lure_t := -1.0
## 열전의 싸움이 고쳐 쓰는 것: 둑이 버티는 초 · 물이 길을 막는 초 · 흐르는 쪽(0이면 적이 몰린 곳을 보고 정한다)
var hold_sec := HOLD_SEC
var high_sec := HIGH_SEC
var flow := 0.0


func setup(w) -> void:
	war = w
	battle = w.battle
	crowd = w.crowd
	army = w.army


## 싸움이 시작되기 앞: 전장에 강이 있으면 물을 놓는다
func build() -> void:
	if Battlefield.bed_on:
		flood = Flood.new()
		battle.add_child(flood)
		crowd.water = flood
	if Battlefield.reeds_on:
		blaze = Blaze.new()
		battle.add_child(blaze)
		Battlefield.fire = blaze
		_wt = TURN * float(WIND0.get(Battlefield.layout, 0.93))
		_wind_tick(0.0)
	var p := Game.arg_value("--foe-grand", String(battle.cfg.get("foe_grand", "")))
	if p != "" and Battlefield.trap_on() and why_not(p) == "" and (p == "flood" or army.alive_units(1).any(func(u): return u.kind == Army.BOW)):
		foe_plan = p
		if p == "flood":
			flood.dam()               # 물이 줄어 강바닥이 드러났다
		else:
			blaze.flock(true)         # 새 떼가 내려앉지 못하고 맴돈다


## 이 대계를 쓸 수 없는 까닭("" = 쓸 수 있다)
func why_not(p: String) -> String:
	var sky: String = battle.weather.id if battle.weather != null else "clear"
	match p:
		"flood":
			if not Battlefield.bed_on:
				return "강이 없는 땅이다"
			if sky == "snow":
				return "강이 얼어붙었다"
		"blaze":
			if not Battlefield.reeds_on:
				return "마른 갈대밭이 없다"
			if sky in ["rain", "snow", "mist"]:
				return {"rain": "갈대가 비에 젖었다", "snow": "갈대밭이 눈에 덮였다", "mist": "갈대가 안개에 젖었다"}[sky]
			if not war.has_bows():
				return "불화살을 쏠 쇠뇌대가 없다"
	return ""


## 이 대계를 벌일 땅인가(날씨는 따지지 않는다)
func has_land(p: String) -> bool:
	return Battlefield.bed_on if p == "flood" else Battlefield.reeds_on


## 작전 회의에서 고른다("" = 그만둔다)
func pick(p: String) -> void:
	if p != "" and why_not(p) != "":
		return
	id = p
	if flood != null:
		if p == "flood" or foe_plan == "flood":
			flood.dam()
		else:
			flood.stage = Flood.FORD
			flood.level = Flood.LEVEL_FORD
			flood.low = Flood.LEVEL_FORD
			flood._push()


## 회의를 마쳤다
func begin() -> void:
	if foe_plan != "":
		if id == foe_plan:
			# 낌새를 읽고 먼저 손을 썼다: 적이 모아 둔 물(마른 섶)을 우리가 쓴다
			seized = true
			foe_plan = ""
			war.stats["seized"] = true
			if id == "flood":
				store = 0.70
				battle.hud.note("적이 막아 둔 둑을 빼앗았다 — 물이 벌써 많이 차 있다", true)
			else:
				blaze.flock(false)
				battle.hud.note("갈대밭에 숨은 적을 밤새 몰아냈다", true)
		elif id == "":
			id = foe_plan
			foe = true
			stage = FILL
			return
	if id == "":
		return
	stage = FILL
	if id != "flood":
		return
	# 우군은 밤새 상류로 갔다
	for u in army.alive_units(0):
		if u.name == "우군":
			_away = {"men": int(u.men0 * (0.8 if seized else 1.0)), "morale": u.morale}
			army.vanish(u)
			u.hidden = true
			break


func active() -> bool:
	return stage in [FILL, SURGE, AFTER]


## 싸움을 멈춰 세우고 볼거리가 흐르는 중인가
func showing() -> bool:
	return _cine_t >= 0.0


## 비책 단추가 대계의 것인가(적의 대계는 낌새를 알아챈 동안만)
func takes_key() -> bool:
	return id != "" and (not foe or warn_t >= 0.0)


## 적이 제 쪽에서 꼼짝 않고 우리가 들어서기를 기다리는가
func foe_waits() -> bool:
	return foe and stage == FILL and _wait_t < PATIENCE


## 아직 터지지 않은 적의 덫이 있는가
func armed() -> bool:
	return foe and stage == FILL


## 화면이 짚어 주는 틈을 이리로 이끌면 안 되는가: 적의 덫 너머, 물머리·불길이 오는 동안, 강이나 불에 끊긴 길
func bars(from: Vector2, to: Vector2) -> bool:
	if stage == SURGE or warn_t >= 0.0 and stage == FILL:
		return true
	if armed() and to.y < Battlefield.trap_z(to.x) + Battlefield.trap_half() + 2.0:
		return true
	return Battlefield.parted(from, to)


## 회의에서 알아챌 낌새
func omen() -> String:
	return {"flood": "강물이 유난히 얕습니다. 적이 상류를 막았는지도 모릅니다.", "blaze": "갈대밭 위로 새 떼가 내려앉지 못하고 맴돕니다. 적이 숨었는지도 모릅니다."}.get(foe_plan, "")


## 단추를 누르면 무엇을 하나
func label() -> String:
	if foe:
		return ("강에서 나와라" if id == "flood" else "갈대밭에서 나와라") if warn_t >= 0.0 else ""
	if battle.story != null and battle.story.grand_label() != "":
		return battle.story.grand_label()
	if stage == FILL and _to_lure():
		return "물러나는 척 꾄다"
	if id == "flood":
		return "둑을 터라" if stage == FILL else ("둑을 텄다" if stage != NONE else "수공")
	if id == "blaze":
		return "불을 놓아라" if stage == FILL else ("불을 놓았다" if stage != NONE else "화공")
	return ""


## 때가 됐는가(단추를 붉게 띄운다)
func ripe() -> bool:
	return not foe and stage == FILL and in_foe >= MANY and (store > 0.45 if id == "flood" else wind_k > FAIR)


func _to_lure() -> bool:
	return not foe and not lured and in_foe < 20 and over < hold_sec * 0.5


## 불을 놓을 수 있는가: 쇠뇌대가 남아 있어야 한다
func _archers(team: int = 0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for u in army.alive_units(team):
		if u.kind == Army.BOW:
			for s in u.squads:
				var b: int = crowd.sq_first[s]
				for q in crowd.sq_size[s]:
					var i: int = b + q
					if i < crowd.count and crowd.squad[i] == s and crowd.alive(i):
						out.append(crowd.pos[i])
	return out


## 바람은 천천히 돈다. 돌려줌 없음 — wind와 wind_k를 바꾼다
func _wind_tick(delta: float) -> void:
	_wt += delta
	var a := TAU * _wt / TURN
	wind_k = sin(a)
	wind = Vector2(cos(a) * 0.75, -wind_k).normalized() * lerpf(3.2, 7.0, absf(wind_k))
	if blaze != null:
		blaze.blow(wind, delta)
		battle.field.set_wind(wind)


## 바람이 적에게 돌기까지 몇 초
func wind_wait() -> float:
	var a := fposmod(_wt / TURN, 1.0)
	var from := asin(FAIR) / TAU
	return 0.0 if wind_k > FAIR else fposmod(from - a, 1.0) * TURN


## 비책 단추(R)
func use() -> void:
	if stage != FILL or battle.phase != "hold" or army.over:
		return
	if foe:
		_pull_out()
		return
	if battle.story != null and battle.story.grand_use():
		return
	Game.learned("plot")
	if _to_lure():
		_lure()
	elif id == "blaze" and _archers().is_empty():
		battle.hud.pop("불화살을 쏠 쇠뇌대가 없다", false)
	else:
		_release()


# ---------- 준비 · 꾀기 ----------
func tick(delta: float) -> void:
	if flood != null and stage != SURGE:
		flood.tick(delta)
	if blaze != null:
		if stage != SURGE:
			_wind_tick(delta)          # 불길이 번지는 동안에는 바람이 돌지 않는다
		blaze.tick(delta)
		blaze.part(battle.hero.position if not battle.cine_cam else Vector3(0, -100, 0))
		if Battlefield.ablaze:
			_scorch(delta)
	if stage == NONE or stage == DONE:
		return
	match stage:
		FILL:
			if foe:
				_watch(delta)
			else:
				_fill_tick(delta)
		SURGE:
			if foe:
				_spring_tick(delta)
			else:
				_surge_tick(delta)
		AFTER:
			_after_tick(delta)


func _fill_tick(delta: float) -> void:
	if id == "flood":
		store = minf(1.0, store + delta * 0.65 / FILL_SEC)
	_count_t -= delta
	if _count_t <= 0.0:
		_count_t = 0.2
		_count()
	if store >= 1.0:
		over += delta
		if not _said.has("full"):
			_said["full"] = true
			var who: String = war.advisor if war.advisor != "" and Game.voice_text(war.advisor, "g_ready") != "" else ""
			if who != "":
				battle.say(who, "g_ready", 4)
			battle.hud.note("상류에 물이 가득 찼다 — 둑이 오래 버티지 못한다", true)
		if over > hold_sec:
			battle.hud.pop("둑이 저절로 터졌다", false)
			if battle.story != null and battle.story.grand_full():
				return
			_release()
			return
	if ripe() and not _said.has("ripe"):
		_said["ripe"] = true
		Game.sfx("drum", -2.0, 1.2)
	# 꾀기: 잠깐 뒤에 적이 쫓아 나온다
	if _lure_t >= 0.0:
		_lure_t += delta
		if _lure_t > 0.7:
			_lure_t = -1.0
			var foes: Array = army.alive_units(1).filter(func(u): return u.kind == Army.INF)
			# 성급한 장수는 모두, 신중한 장수는 절반쯤만 쫓는다
			foes.sort_custom(func(a, b): return a.pos.y > b.pos.y)
			var n := int(ceil(foes.size() * {"fierce": 1.0, "spear": 0.75, "guard": 0.6}[war.temper]))
			for u in foes.slice(0, n):
				army.order(u, Army.CHARGE, Vector2.INF, null, "mind")
				u.frozen = 0.0
			battle.foe_say("chase" if Game.voice_text(battle.foe_id, "x_chase") == "" else "x_chase")
			battle.hud.note("적이 쫓아온다 — %s 들어설 때를 기다려라" % ("강바닥에" if id == "flood" else "갈대밭에"), true)


## 강바닥에 든 사람 수와 적이 가장 몰린 곳
func _count() -> void:
	in_foe = 0
	in_us = 0
	var sum := 0.0
	for i in crowd.count:
		if not crowd.alive(i) or not Battlefield.in_trap(crowd.pos[i]):
			continue
		if crowd.team[i] == 1:
			in_foe += 1
			sum += crowd.pos[i].x
		else:
			in_us += 1
	if in_foe > 0:
		_at = Vector2(sum / in_foe, 0.0)


## 거짓 후퇴(佯不勝還走): 강둑에서 물러나 적이 강바닥으로 들어서게 한다
func _lure() -> void:
	lured = true
	_lure_t = 0.0
	battle.say(battle.hero_id, "s_lure", 5)
	battle.hud.banner("거짓 후퇴", "겁먹은 듯이 등을 보여라", true, 1.8)
	Game.sfx("drum", 0.0, 1.3)
	for u in army.alive_units(0):
		if u.kind == Army.CAV:
			army.order(u, Army.MOVE, Army.clamp_field(Vector2(signf(u.pos.x + 0.1) * 40.0, maxf(u.pos.y, 2.0))), null, "player")
		else:
			var c := Battlefield.trap_z(u.pos.x) + Battlefield.trap_half()
			army.order(u, Army.BACK, Vector2(u.pos.x * 0.92, clampf(maxf(u.pos.y + 7.0, c + 11.0), -4.0, 12.0)), null, "player")


# ---------- 터짐 ----------
func _release() -> void:
	stage = SURGE
	_count()
	if in_foe == 0:
		_at = Vector2(battle.hero.pos2().x, 0.0)
	war.stats["grand"] = id
	_cine_t = 0.0
	_told = false
	_hero_hit = false
	_king_hit = false
	_seen.clear()
	battle.hero.inv_t = 9.0
	battle.hero.control = false
	battle.cine_cam = true
	battle._cine_snap = true
	battle.hud.letterbox_target = 1.0
	battle.hud.pops.clear()
	battle.hud.banners.clear()
	if id == "blaze":
		_kindle()
		return
	var d := flow if flow != 0.0 else (1.0 if _at.x > -4.0 else -1.0)
	flood.release(d, store)
	flood.front = clampf(_at.x, -24.0, 24.0) - d * 66.0
	Battlefield.surge = Vector2(flood.front, d)
	Battlefield.torrent = true
	battle.hud.banner(PLANS[id].name, PLANS[id].hanja + " — 상류의 둑을 텄다", true, 1.7)
	battle.say(battle.hero_id, "s_flood", 6)
	Game.sfx("horn", 0.0)
	Game.sfx("quake", 0.0, 0.7)
	Game.sfx("flood", -3.0)


func _surge_tick(delta: float) -> void:
	if id == "blaze":
		_burn_tick(delta)
		return
	var rdt := delta / maxf(Engine.time_scale, 0.0001)
	var c := _cine_t
	_cine_t += rdt
	var d: float = flood.dir
	var s: float = (_at.x - flood.front) * d        # 몰린 곳까지 남은 거리
	# 멀리서는 빠르게, 적을 덮칠 때는 눈으로 따라갈 만큼
	flood.speed = 27.0 if c < CUT else (15.5 if s > -34.0 else 26.0)
	flood.tick(delta)
	Battlefield.surge = Vector2(flood.front if not flood.passed() else d * 1000.0, d)
	_sweep()
	Game.shake = maxf(Game.shake, 0.55 * smoothstep(0.3, 1.8, c) * (1.0 - smoothstep(CINE - 1.4, CINE, c)))
	if c < CUT:
		# 강바닥 한가운데, 적의 눈높이에서 상류를 본다
		var x: float = clampf(_at.x, -24.0, 24.0) + d * 9.0
		battle.cine_pos = Vector3(x, 1.7 + c * 0.25, Battlefield.bed_z(x) + 3.4)
		battle.cine_look = Vector3(x - d * 40.0, 2.3, Battlefield.bed_z(x - d * 40.0))
	else:
		if c - rdt < CUT:
			battle._cine_snap = true
			battle.say(battle.hero_id, "s_flood2", 6, 0.5)
			Game.sfx("roar", -2.0, 0.8)
			Game.slowmo(0.6, 1.4)
		var u := clampf((c - CUT) / (CINE - CUT), 0.0, 1.0)
		var ax: float = clampf(_at.x, -24.0, 24.0)
		# 떠내려가는 적을 따라 하류로 미끄러지며 높아진다
		battle.cine_pos = Vector3(ax + d * (13.0 + u * 21.0), 6.4 + u * 6.0, Battlefield.bed_z(ax) + 17.0 + u * 3.0)
		battle.cine_look = Vector3(ax + d * (u * 25.0 - 3.0), 0.4, Battlefield.bed_z(ax) - 1.0)
	if not _told and (s < -26.0 or c > CINE - 2.2):
		_told = true
		battle.hud.banners.clear()
		battle.hud.banner("물에 쓸려 간 적 %d" % took[1], "" if took[0] < 4 else "우리 병사 %d명도 휩쓸렸다" % took[0], true, 2.4)
	if _cine_t > CINE:
		_cut_back()
		_after()


## 볼거리가 끝나고 싸움으로 돌아온다
func _cut_back() -> void:
	_cine_t = -1.0
	battle.cine_cam = false
	battle.hud.letterbox_target = 0.0
	battle.hero.control = battle.hero.state != "dead"
	battle.hero.inv_t = 1.2
	battle.hero.momentum = minf(100.0, battle.hero.momentum + took[1] * 0.35)          # 꾀가 크게 통할수록 기세가 오른다


# ---------- 화공 ----------
## 불화살이 바람을 등진 갈대밭 가장자리를 따라 떨어진다
func _kindle() -> void:
	battle.hud.banner(PLANS[id].name, PLANS[id].hanja + " — %s갈대밭에 불을 놓았다" % ("적이 " if foe else ""), not foe, 1.5)
	if not foe:
		battle.say(battle.hero_id, "s_blaze", 6)
	Game.sfx("horn", 0.0)
	Game.sfx("bow", 1.0, 0.8)
	var men := _archers(1 if foe else 0)
	var spots: Array = blaze.fuse(10)
	_fuse.clear()
	for k in spots.size():
		var from := PackedVector2Array()
		for q in 4:
			from.append(men[randi() % men.size()] if not men.is_empty() else battle.hero.pos2())
		var fly := 1.15 + randf() * 0.35
		battle.fx.volley(from, spots[k], 1.3, fly, battle.ground_y, true)
		_fuse.append([spots[k], fly])
	Battlefield.ablaze = true


func _burn_tick(delta: float) -> void:
	var rdt := delta / maxf(Engine.time_scale, 0.0001)
	var c := _cine_t
	_cine_t += rdt
	_fuse_tick(delta)
	var ax: float = clampf(_at.x, -20.0, 20.0)
	var near := Battlefield.REED_C + Battlefield.REED_HALF
	if c < CUT_FIRE:
		# 우리 쇠뇌대의 머리 위: 불화살이 갈대밭 너머 적에게로 날아간다
		battle.cine_pos = Vector3(ax * 0.4 + 5.0, 3.4 + c * 0.7, near + 15.0)
		battle.cine_look = Vector3(ax * 0.7, 4.6 - c * 1.6, near - 16.0)
	elif c < CUT_WALL and wind_k > 0.0:
		if c - rdt < CUT_FIRE:
			battle._cine_snap = true
			Game.sfx("blaze", -3.0)
			Game.slowmo(0.75, 1.4)
		# 적의 등 뒤, 사람 키 높이: 갈대 너머에서 불의 벽이 일어나 밀려온다
		var w := (c - CUT_FIRE) / (CUT_WALL - CUT_FIRE)
		var far := Battlefield.REED_C - Battlefield.REED_HALF
		battle.cine_pos = Vector3(ax + 6.0 - w * 2.5, 2.5 + w * 0.5, far - 5.5 - w * 1.5)
		battle.cine_look = Vector3(ax - 1.5, 3.3 + w * 0.6, near)
	else:
		if c - rdt < CUT_WALL and wind_k > 0.0 or c - rdt < CUT_FIRE:
			battle._cine_snap = true
			battle.say(battle.hero_id, "s_blaze2", 6, 0.3)
			if wind_k <= 0.0:
				Game.sfx("blaze", -3.0)
		# 옆에서: 불길이 바람을 타고 달린다. 차츰 높아져 온 들판이 탄다
		var from := CUT_WALL if wind_k > 0.0 else CUT_FIRE
		var u := clampf((c - from) / (CINE_FIRE - from), 0.0, 1.0)
		var sd := -1.0 if ax > 0.0 else 1.0
		battle.cine_pos = Vector3(ax + sd * (30.0 + u * 7.0), 6.0 + u * 11.0, near + 7.0 + u * 7.0)
		battle.cine_look = Vector3(ax - sd * (2.0 + u * 5.0), 1.0, Battlefield.REED_C - 1.0 + u * 2.0)
	_glow(smoothstep(CUT_FIRE, CUT_FIRE + 2.4, c))
	Game.shake = maxf(Game.shake, 0.22 * smoothstep(1.6, 2.6, c) * (1.0 - smoothstep(CINE_FIRE - 1.2, CINE_FIRE, c)))
	if _told and not battle.hud.banners.is_empty():
		battle.hud.banners[0].title = "불길에 쓰러진 적 %d" % took[1]          # 불이 번지는 동안 수가 오른다
	if not _told and c > CINE_FIRE - 3.0:
		_told = true
		battle.hud.banners.clear()
		battle.hud.banner("불길에 쓰러진 적 %d" % took[1], "" if took[0] == 0 else "우리 병사 %d명도 불길에 휩싸였다" % took[0], true, 2.4)
		Game.sfx("roar", -2.0, 0.8)
	if _cine_t > CINE_FIRE:
		_cut_back()
		_after_fire()


func _fuse_tick(delta: float) -> void:
	for f in _fuse:
		if f[1] > 0.0:
			f[1] -= delta
			if f[1] <= 0.0:
				blaze.ignite(f[0])
				Game.sfx("jar", -8.0, randf_range(0.8, 1.1))


# ---------- 적의 대계 ----------
## 우리 병사가 덫에 들어서기를 지켜본다
func _watch(delta: float) -> void:
	_count_t -= delta
	if _count_t <= 0.0:
		_count_t = 0.2
		_count()
	if warn_t >= 0.0:
		warn_t -= delta
		if warn_t < 0.0:
			_spring()
		return
	if battle.phase != "hold":
		_in_t = 0.0                # 적이 이미 달아나고 있다: 둑을 틀 사람도 없다
		return
	_wait_t += delta
	_bait_tick(delta)
	var full := in_us >= SNARE and in_foe < in_us * 0.6
	if id == "blaze":
		full = full and wind_k < -0.12          # 바람이 우리에게 불 때만
	_in_t = _in_t + delta if full else maxf(0.0, _in_t - delta)
	if _in_t > 1.0:
		_warn()


## 미끼: 보병 한 부대가 건너와 붙었다가, 못 견디는 척 등을 보이고 제 쪽으로 달아난다
func _bait_tick(delta: float) -> void:
	_bait_t += delta
	match _bait_st:
		0:
			if _wait_t < BAIT_AT:
				return
			_bait_st = 3
			var c: Array = army.alive_units(1).filter(func(u): return u.kind == Army.INF)
			if c.size() < 2:
				return
			c.sort_custom(func(a, b): return absf(a.pos.x) < absf(b.pos.x))
			_bait = c[0]
			_bait_st = 1
			_bait_t = 0.0
			war.mind._busy[_bait.id] = true
			army.order(_bait, Army.CHARGE, Vector2.INF, null, "mind")
			battle.hud.note("적 %s 홀로 건너온다" % World.i_ga(_bait.name), true)
		1:
			if _bait.broken:
				_bait_st = 3
				return
			if _bait.engaged > 0.15:
				_bait_e += delta
			if _bait_e > 3.2 or _bait.men < _bait.men0 * 0.82 or _bait_t > 26.0:
				_bait_st = 2
				_bait_t = 0.0
				var c := Battlefield.trap_z(_bait.pos.x)
				army.order(_bait, Army.BACK, Vector2(_bait.pos.x, c - Battlefield.trap_half() - 12.0), null, "mind")
				battle.hud.note("적 %s 등을 보이고 달아난다" % World.i_ga(_bait.name), true)
				Game.sfx("roar", -6.0, 1.1)
		2:
			if _bait.broken or _bait_t > 16.0 or _bait.pos.y < Battlefield.trap_z(_bait.pos.x) - Battlefield.trap_half() - 9.0:
				_bait_st = 3
				war.mind._busy.erase(_bait.id)
				if not _bait.broken:
					army.order(_bait, Army.HOLD, _bait.pos, null, "mind")


## 낌새: 한신이 알아챈다. 비책 단추 하나로 모두 물린다
func _warn() -> void:
	warn_t = WARN_SEC[clampi(int(Game.settings.difficulty), 0, 2)]
	_pulled = false
	war._drop_chance()
	battle.hud.banners.clear()
	battle.hud.banner("강물 소리가 이상하다" if id == "flood" else "새 떼가 날아오른다", "", false, 1.6)
	battle.say(battle.hero_id, "c_" + id, 6)
	Game.sfx("quake", -5.0, 0.6)
	Game.sfx("drum", 0.0, 1.35)
	if id == "blaze":
		blaze.flock(false)


## 덫에 든 부대를 모두 물린다. 이미 거의 건넜으면 앞으로 빠진다
func _pull_out() -> void:
	if _pulled:
		return
	_pulled = true
	war.stats["pulled"] = true
	var h := Battlefield.trap_half()
	for u in army.alive_units(0):
		var c := Battlefield.trap_z(u.pos.x)
		if absf(u.pos.y - c) > h + 5.0:
			if u.pos.y > c and u.order in [Army.CHARGE, Army.ATTACK, Army.FOLLOW]:
				army.order(u, Army.HOLD, u.pos, null, "player")       # 뒤따르던 부대는 멈춘다
			continue
		var on: bool = u.pos.y < c - h * 0.35
		army.order(u, Army.MOVE if on else Army.BACK, Vector2(u.pos.x, c - h - 9.0 if on else c + h + 9.0), null, "player")
	battle.hud.pop("모두 나와라!", true)
	Game.sfx("gong", 0.0, 1.2)


## 적이 터뜨린다. 우리 손은 묶이지 않는다: 그 자리에서 물(불)이 달려온다
func _spring() -> void:
	stage = SURGE
	_spring_t = 0.0
	_seen.clear()
	_hero_hit = false
	_king_hit = false
	battle.hud.banners.clear()
	Game.sfx("horn", -2.0, 0.85)
	if id == "blaze":
		_kindle()
		Game.sfx("blaze", -3.0)
		return
	var x: float = battle.hero.pos2().x
	var d := 1.0 if x > -4.0 else -1.0
	flood.release(d, 0.85)
	flood.front = clampf(x, -24.0, 24.0) - d * 74.0
	Battlefield.surge = Vector2(flood.front, d)
	Battlefield.torrent = true
	battle.hud.banner(PLANS[id].name, PLANS[id].hanja + " — 적이 상류의 둑을 텄다", false, 1.8)
	Game.sfx("quake", 0.0, 0.7)
	Game.sfx("flood", -3.0)


func _spring_tick(delta: float) -> void:
	_spring_t += delta
	if id == "flood":
		flood.speed = 23.0
		flood.tick(delta)
		Battlefield.surge = Vector2(flood.front if not flood.passed() else flood.dir * 1000.0, flood.dir)
		_sweep()
		Game.shake = maxf(Game.shake, 0.42 * smoothstep(0.4, 2.4, _spring_t) * (1.0 - smoothstep(4.6, 6.0, _spring_t)))
		if _spring_t > 6.4:
			_after_spring()
	else:
		_fuse_tick(delta)
		_glow(smoothstep(1.2, 4.0, _spring_t))
		if _spring_t > 6.8:
			_after_spring()


## 적의 대계가 지나간 뒤: 피했으면 우리 기세가 오르고, 휩쓸렸으면 크게 흔들린다
func _after_spring() -> void:
	stage = AFTER
	high = 18.0 if id == "flood" else 8.0
	Game.air("torrent" if id == "flood" else "burning", 0.9)
	var why := "강물" if id == "flood" else "불바다"
	var n: int = took[0]
	war.stats["foe_grand"] = n
	war.mind.next_t += 5.0
	if n <= 6:
		war.stats["dodged"] = true
		battle.hud.banner("적의 계책을 피했다", "헛물을 켠 적의 기세가 꺾였다", true, 2.4)
		Game.sfx("roar", 0.0)
		for u in army.alive_units(0):
			army.cheer(u, 10.0)
		for u in army.alive_units(1):
			army.shock(u, 7.0, 15.0, why)
		army.add_tide(10.0)
	else:
		battle.hud.banner("%s 우리 병사 %d" % ["물에 쓸려 간" if id == "flood" else "불길에 쓰러진", n], "강둑에서 줄을 다시 세워라" if id == "flood" else "불길에서 떨어져 줄을 다시 세워라", false, 2.6)
		for u in army.alive_units(0):
			if absf(u.pos.y - Battlefield.trap_z(u.pos.x)) < Battlefield.trap_half() + 8.0:
				army.shock(u, 12.0, 70.0, why)
		army.add_tide(-7.0)
	for u in army.alive_units(0):
		if u.pos.y < Battlefield.trap_z(u.pos.x) - Battlefield.trap_half():
			battle.hud.note("%s 건너편에 갇혔다 — %s 때까지 홀로 버텨야 한다" % [World.i_ga(u.name), "물이 빠질" if id == "flood" else "불이 꺼질"], false)
			break


## 불빛이 하늘을 물들인다(0 = 본디 빛)
func _glow(k: float) -> void:
	var p: Color = battle.weather.s.paper
	battle.post_mat.set_shader_parameter("paper", p.lerp(EMBER, 0.62 * k))


## 불길에 든 사람: 처음 닿을 때 절반 넘게 쓰러지고, 버티면 조금씩 더 탄다
func _scorch(delta: float) -> void:
	for i in crowd.count:
		if not crowd.alive(i):
			continue
		var p: Vector2 = crowd.pos[i]
		if absf(p.y - Battlefield.REED_C) > 17.0 or blaze.hot(p) != 1:
			continue
		var first := not _seen.has(i)
		_seen[i] = true
		if randf() < (0.60 if first else 0.42 * delta):
			crowd.killer = "불바다"
			crowd.damage(i, 99.0, Vector2(wind.x, wind.y).normalized(), 2.0, 0.0, false)
			took[crowd.team[i]] += 1
		elif first:
			crowd.blow(i, (wind.normalized() + Vector2(randf_range(-0.6, 0.6), 0.0)).normalized(), 5.0, 0.9)
			crowd.shake_ranks(crowd.squad[i], 6.0)
	var h = battle.hero
	if h.state != "dead" and blaze.hot(h.pos2()) == 1:
		if showing() and not _hero_hit:
			_hero_hit = true
			h.position = battle.gpos(Vector2(h.pos2().x, Battlefield.REED_C + Battlefield.REED_HALF + 2.5), 0.0)
			h.hp = maxf(1.0, h.hp - h.max_hp * 0.3)
			battle.hud.note("%s 불길을 뚫고 빠져나왔다" % World.i_ga(battle.hero_name), false)
		elif not showing():
			h.hp = maxf(1.0, h.hp - 26.0 * delta)
	if not _king_hit and war.king != null and war.king.here() and blaze.hot(war.king.man.pos2()) == 1:
		_king_hit = true
		war.king.swept(Vector2(war.king.man.pos2().x, Battlefield.REED_C - Battlefield.REED_HALF - 3.0), "항우가 불길에 그을려 물러섰다")
	for a in battle.allies:
		if a.up() and blaze.hot(a.pos2()) == 1:
			a.position = battle.gpos(Vector2(a.pos2().x, Battlefield.REED_C + Battlefield.REED_HALF + 3.0), 0.0)
			a.hurt(a.max_hp * 0.2)


## 불이 지나간 뒤: 갈대밭에 들었던 부대는 무너지고, 바람을 맞은 쪽은 연기와 불티에 흔들린다
func _after_fire() -> void:
	stage = AFTER
	Game.air("burning", 1.0)
	high = 11.0
	var lee := 0 if wind_k < 0.0 else 1         # 연기가 몰려가는 쪽
	for t in 2:
		for u in army.alive_units(t):
			var off: float = u.pos.y - Battlefield.REED_C
			if absf(off) < Battlefield.REED_HALF + 1.0:
				army.shock(u, 24.0, 90.0, "불바다")
			elif t == lee and absf(off) < Battlefield.REED_HALF + 16.0:
				army.shock(u, 16.0 * absf(wind_k), 45.0, "불바다")
				if t == 0:
					battle.hud.note("연기가 우리에게 몰려온다 — %s 흔들린다" % World.i_ga(u.name), false)
	army.add_tide(6.0 if wind_k > 0.0 else -4.0)
	war.mind.next_t += 10.0
	if not war.mind.plan.is_empty() and not war.mind.plan.go:
		war.mind._end()
		war.plan_now = {}
	battle.hud.note("불길이 길을 막았다 — 꺼질 때까지 아무도 지나지 못한다", true)


## 물머리가 닿은 사람마다: 강바닥에 든 이는 떠내려가고, 둑에 선 이는 물벼락에 나동그라진다
func _sweep() -> void:
	var half := Battlefield.BED_HALF
	var die := 0.62 + 0.38 * store if not foe else float(DROWN[clampi(int(Game.settings.difficulty), 0, 2)])
	var d: float = flood.dir
	for i in crowd.count:
		if not crowd.alive(i) or _seen.has(i):
			continue
		var p: Vector2 = crowd.pos[i]
		if (flood.front - p.x) * d < -1.3:
			continue
		_seen[i] = true
		var off := absf(p.y - Battlefield.bed_z(p.x))
		if off > half + 3.5:
			continue
		if off < half * 0.96 and randf() < die:
			crowd.sweep(i)
			took[crowd.team[i]] += 1
			if took[crowd.team[i]] % 9 == 0:
				battle.fx.splash(battle.gpos(p, 1.2), Vector3(d, 0.6, 0.0), false, true)
		else:
			var out := signf(p.y - Battlefield.bed_z(p.x))
			if foe and off < half * 0.6 and randf() < 0.7:
				out = 1.0 if crowd.team[i] == 0 else -1.0       # 헤엄쳐 제 편 둑으로
				var x := p.x + d * randf_range(1.0, 5.0)
				crowd.pos[i] = Vector2(x, Battlefield.bed_z(x) + out * half * randf_range(0.70, 0.95))
			crowd.blow(i, Vector2(d * 0.5, out).normalized(), 7.5, 1.3)
			crowd.shake_ranks(crowd.squad[i], 5.0)
	var h: Vector2 = battle.hero.pos2()
	if not _hero_hit and (flood.front - h.x) * d > -1.0:
		_hero_hit = true
		if Battlefield.in_bed(h, 0.95) and battle.hero.state != "dead":
			_wash_out(battle.hero)
			battle.hero.hp = maxf(1.0, battle.hero.hp - battle.hero.max_hp * 0.4)
			battle.hud.note("%s 물살에 휩쓸려 강둑으로 밀려났다" % World.i_ga(battle.hero_name), false)
	if not _king_hit and war.king != null and war.king.here():
		var kp: Vector2 = war.king.man.pos2()
		if Battlefield.in_bed(kp, 0.95) and (flood.front - kp.x) * d > -1.0:
			_king_hit = true
			var kx := kp.x + d * 5.0
			war.king.swept(Vector2(kx, Battlefield.bed_z(kx) - Battlefield.BED_HALF - 2.4), "항우가 물살에 휩쓸려 건너편 둑으로 밀려났다")
	for a in battle.allies:
		if a.up() and Battlefield.in_bed(a.pos2(), 0.95) and (flood.front - a.pos2().x) * d > -1.0:
			_wash_out(a)
			a.hurt(a.max_hp * 0.35)


## 사람 하나를 가까운(우리 쪽) 둑으로 밀어낸다
func _wash_out(who) -> void:
	var p: Vector2 = who.pos2()
	var to := Vector2(p.x + flood.dir * 5.0, Battlefield.bed_z(p.x + flood.dir * 5.0) + Battlefield.BED_HALF + 2.2)
	who.position = battle.gpos(to, 0.0)


# ---------- 뒤 ----------
func _after() -> void:
	stage = AFTER
	Game.air("torrent", 0.9)
	high = high_sec * (0.6 + 0.4 * store)
	var cut := 0
	for u in army.alive_units(1):
		if u.pos.y > Battlefield.bed_z(u.pos.x):
			army.shock(u, 14.0, 80.0, "강물")
			cut += 1
		else:
			army.shock(u, 7.0, 20.0, "강물")
	army.add_tide(8.0 * store)
	war.mind.next_t += 12.0
	if not war.mind.plan.is_empty() and not war.mind.plan.go:
		war.mind._end()
		war.plan_now = {}
	battle.hud.note("강이 길을 끊었다 — %s" % ("건너온 적은 돌아갈 곳이 없다" if cut > 0 else "물이 잦아들 때까지 적은 건너오지 못한다"), true)
	Game.sfx("roar", -2.0)


func _after_tick(delta: float) -> void:
	high -= delta
	if id == "blaze":
		_glow(clampf((high + 5.0) / 14.0, 0.0, 1.0))
		if high < 6.0 and blaze.lit < 12 or high < -6.0:
			Battlefield.ablaze = false
			stage = DONE
			_glow(0.0)
			battle.weather.air_back()
			battle.hud.note("불이 잦아든다 — 갈대밭은 재가 되었다", false)
		return
	if not _away.is_empty() and high < high_sec * (0.6 + 0.4 * store) - 5.0:
		_come_back()
	if high <= 0.0 and flood.stage == Flood.HIGH:
		flood.ebb()
		battle.weather.air_back()
		battle.hud.note("물이 빠진다 — 곧 다시 건널 수 있다", false)
	if flood.stage in [Flood.FALL, Flood.FORD] and flood.level < -0.34:
		Battlefield.torrent = false
		stage = DONE


## 둑을 튼 우군이 상류 쪽 옆에서 돌아온다
func _come_back() -> void:
	var d: float = flood.dir
	var at := Vector2(-d * 54.0, Battlefield.bed_z(-d * 54.0) + Battlefield.BED_HALF + 9.0)
	var u = army.join_unit(0, Army.INF, "우군", at, Crowd.yaw_of(Vector2(d, 0.0)), int(_away.men), 88.0, 1.1, 26.0)
	_away = {}
	if u == null:
		return
	u.pow = 1.35
	u.pow_t = 22.0
	var t = null
	for v in army.alive_units(1):
		if v.pos.y > Battlefield.bed_z(v.pos.x) and (t == null or v.pos.distance_to(at) < t.pos.distance_to(at)):
			t = v
	if t != null:
		army.order(u, Army.ATTACK, Vector2.INF, t)
	else:
		army.order(u, Army.MOVE, Vector2(-d * 24.0, at.y + 2.0))
	battle.fx.dust(battle.gpos(at, 0.0), 8.0, 30, 2.2)
	battle._rebuild_flags()
	battle.hud.mark_unit(u)
	battle.hud.note("둑을 튼 우군이 돌아왔다", true)
	Game.sfx("horn", -4.0, 1.1)


# ---------- 화면에 보일 것 ----------
## 때가 왔을 때 아래 가운데에 크게 띄울 것 {title, say, col}
func call_out() -> Dictionary:
	if battle.story != null:
		var own = battle.story.grand_call()
		if own != null:
			return own
	if foe:
		if warn_t < 0.0 or _pulled:
			return {}
		return {"title": label() + "!", "say": "%s — %.0f초 남았다" % ["상류에서 물소리가 난다" if id == "flood" else "갈대밭에 불씨가 숨어 있다", ceilf(warn_t)], "col": Color("#8a2f10")}
	if id == "blaze":
		if stage != FILL or in_foe < MANY:
			return {}
		if not ripe():
			return {"wait": true, "title": "바람을 기다려라", "say": "갈대밭의 적 %d명 — 바람이 적에게 돌기까지 %d초" % [in_foe, ceili(wind_wait())]}
		var fsay := "갈대밭의 적 %d명 · 바람이 적에게 분다" % in_foe
		if in_us > 5:
			return {"title": "불을 놓아라", "say": fsay + " — 우리 병사 %d명도 안에 있다" % in_us, "col": Color("#8a2f10")}
		return {"title": "불을 놓아라", "say": fsay}
	if not ripe():
		return {}
	var say := "강바닥의 적 %d명 · 물 %d%%" % [in_foe, int(store * 100.0)]
	if in_us > 5:
		return {"title": "둑을 터라", "say": say + " — 우리 병사 %d명도 강바닥에 있다" % in_us, "col": Color("#8a2f10")}
	return {"title": "둑을 터라", "say": say}


## 전세 띠 왼쪽 칸 {title, k(0~1), col, say, say_col, wind}
func panel() -> Dictionary:
	if id == "wings":
		return {}                     # 싸움이 제 칸을 따로 그린다(story_hanxia.gd의 left)
	if foe and stage == FILL:
		var k := clampf(float(in_us) / SNARE, 0.0, 1.0)
		var red := in_us >= SNARE * 0.6
		if id == "flood":
			return {"title": "강물이 유난히 얕다", "k": k, "col": Game.HAN if red else Game.INK3, "say": "강바닥의 우리 %d" % in_us, "say_col": Game.HAN if red else Game.INK2}
		return {"title": "새 떼가 맴돈다", "k": k, "col": Game.HAN if red else Game.INK3, "say": "갈대밭의 우리 %d" % in_us, "say_col": Game.HAN if red else Game.INK2, "wind": wind}
	if id == "blaze":
		match stage:
			FILL:
				var way := "바람 — 적에게 분다" if wind_k > FAIR else ("바람 — 우리에게 분다" if wind_k < -FAIR else "바람 — 옆으로 분다")
				var fsay := "갈대밭의 적 %d" % in_foe
				if in_us > 0:
					fsay += " · 우리 %d" % in_us
				return {"title": way, "k": clampf(wind_k * 0.5 + 0.5, 0.0, 1.0), "col": Color("#b4441c") if wind_k > FAIR else Game.INK3, "say": fsay, "say_col": Game.HAN if in_foe >= MANY else Game.INK2, "wind": wind}
			AFTER:
				return {"title": "불타는 갈대밭", "k": clampf(high / 11.0, 0.0, 1.0), "col": Color("#b4441c"), "say": "불길이 길을 막고 있다"}
		return {}
	match stage:
		FILL:
			var full := store >= 1.0
			var say := "강바닥의 적 %d" % in_foe
			if in_us > 0:
				say += " · 우리 %d" % in_us
			return {"title": "상류의 물 %d%%" % int(store * 100.0) if not full else "둑이 버틴다 %d초" % ceili(hold_sec - over), "k": store if not full else 1.0 - over / hold_sec,
				"col": Color("#23435c") if not full else Game.HAN, "say": say, "say_col": Game.HAN if in_foe >= MANY else Game.INK2}
		AFTER:
			return {"title": "불어난 강", "k": clampf(high / (high_sec if not foe else 18.0), 0.0, 1.0), "col": Color("#23435c"), "say": "잦아들기까지 %d초" % ceili(maxf(high, 0.0)) if high > 0.0 else "물이 빠지고 있다"}
	return {}
