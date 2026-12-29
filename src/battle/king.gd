extends RefCounted
## 패왕의 군대와 직접 싸울 때: 항우가 마지막 물결과 함께 몸소 나온다(지도의 싸움만 — 열전과 해하는 저마다의 이야기가 부린다).
## 벨 수 없는 사람이다(다음 달에도 지도 위를 걷는다). 곁에 붙들어 때리고 받아칠수록 지치고, 몇 번 비틀거리면 군사를 물린다.
## 영웅이 곁에 없으면 우리 부대를 하나씩 짓밟는다. 지도에서 끌려다녀 지친 만큼(war.weary) 빨리 물러난다.

const Army = preload("res://src/battle/army.gd")
const Battlefield = preload("res://src/battle/battlefield.gd")
const Heroes = preload("res://src/hero/heroes.gd")

const BOOK := {                       # [쉬움, 보통, 어려움]
	"hp": [240.0, 320.0, 380.0],      # 한 번 비틀거리기까지 드는 아픔
	"times": [2, 3, 3],               # 몇 번 비틀거리면 군사를 물리나
	"run": [4.3, 4.7, 5.1], "might": [1.1, 1.25, 1.4],
}
const LATE := 80.0                    # 뒤의 물결이 더디 와도 이때에는 나온다
const AURA := 24.0                    # 그의 곁에서 초군은 이만큼(m) 기운을 되찾는다
const COVER := 24.0                   # 무너진 군대의 뒤를 막는 동안(아무도 덤비지 않으면 그 뒤에는 간다)
const COUNT := ["", "한 번 더", "두 번 더", "세 번 더"]

var war
var battle
var man = null                        # 싸움터의 항우(officer.gd)
var came := false
var gone := false                     # 군사를 물렸다
var reeled := 0
var need := 2
var _prey = null
var _prey_cd := 0.0
var _lift_t := 0.0
var _cover := false
var _end_t := -1.0
var _goal := ""


func _init(w) -> void:
	war = w
	battle = w.battle


func here() -> bool:
	return man != null and is_instance_valid(man) and not man.dead


## 싸우는 동안(war.tick이 부른다)
func tick(delta: float) -> void:
	if gone or war.army.over or war.grand.showing():
		return
	if not came:
		if (war.siege == null or war.siege.opened != "") and (war.waves.is_empty() and war.clock - war._came > 3.0 or war.clock > LATE) and battle.officer == null and battle.hero.state != "dead":
			_enter()
		return
	if here():
		_hunt(delta)
		_lift_t -= delta
		if _lift_t <= 0.0 and man.stagger <= 0.0:
			_lift_t = 1.0
			for u in war.army.alive_units(1):
				if u.pos.distance_to(man.pos2()) < AURA:
					war.army.cheer(u, 1.4)
		_count()


func _enter(cover := false) -> void:
	came = true
	var lv := clampi(int(Game.settings.difficulty), 0, 2)
	need = 1 if cover else int(BOOK.times[lv])
	var h: Vector2 = battle.hero.pos2()
	var at := Vector2(clampf(h.x + 5.0, -30.0, 30.0), minf(h.y - 17.0, -38.0))
	if war.siege != null:
		at = Vector2(0, -105.0) if not war.siege.mine else Vector2(0, -72.0)
	if cover:
		at = battle.clamp_hero(h + battle.hero.forward2() * 13.0)
	var look: Dictionary = Heroes.look("xiangyu")
	look["cloth"] = Color("#27564d")
	if cover:
		battle.enter_word = "xy_rear"
	battle.spawn_champion("항우", "서초패왕 — 벨 수 없다", "fierce", at, float(BOOK.hp[lv]) * (1.0 - war.weary), at,
		{"look": look, "weapon": "ji", "size": 1.32, "run": float(BOOK.run[lv]) * (1.0 - war.weary * 0.4), "might": float(BOOK.might[lv]), "unbeaten": true, "killer": "항우", "face": true,
		"bar_text": "벨 수 없다 — 지치면 군사를 물린다",
		"tip": "먼 길에 지쳐 있다 — 오래 버티지 못한다" if war.weary >= 0.2 else "붙들어 치고, 받아쳐라 — 지치면 군사를 물린다"})
	man = battle.officer
	_goal = battle.objective
	battle.objective = "항우를 붙들어 지치게 하라"
	if cover:
		_cover_up()
	else:
		for u in war.army.alive_units(1):
			war.army.cheer(u, 9.0)          # 패왕의 깃발을 보고 초군이 기운을 차린다


## 영웅이 곁에 없으면 가까운 우리 부대를 골라 짓밟는다. 영웅이 다가서면 영웅과 싸운다
func _hunt(delta: float) -> void:
	_prey_cd -= delta
	if _prey == null or _prey.broken or _prey_cd <= 0.0:
		_prey_cd = 8.0
		_prey = null
		var bd := 1e9
		for u in war.army.units:
			if u.team == 0 and not u.broken and u.kind != Army.CAV and u.pos.distance_to(man.pos2()) < bd and not Battlefield.parted(man.pos2(), u.pos):
				bd = u.pos.distance_to(man.pos2())
				_prey = u
	if _prey == null:
		man.home = Vector2.INF
		return
	man.home = _prey.pos
	man.leash = 14.0
	if man.state != "approach" or man.cd > 0.0 or battle.hero.pos2().distance_to(man.home) <= man.leash:
		return
	var n: int = war.crowd.query(man.pos2(), 3.4, 0).size()
	if n >= 2:
		man._begin("sweep" if n >= 6 and randf() < 0.5 else "combo")
		man.cd = 2.6


## 물머리나 불길에 든 패왕(grand.gd): 제 쪽으로 밀려나 크게 비틀거린다(셈은 볼거리가 끝난 뒤 _count가 한다)
func swept(at: Vector2, text: String) -> void:
	man.position = battle.gpos(at, 0.0)
	man.hurt(man.max_hp, true)
	battle.hud.note(text, false)


func _count() -> void:
	if man.reeled <= reeled:
		return
	reeled = man.reeled
	if reeled >= need:
		_go_home()
		return
	battle.hud.banner("항우가 비틀거린다", "%s — 군사를 물릴 것이다" % COUNT[clampi(need - reeled, 0, 3)], true, 2.4)
	battle.say("xiangyu", "b_low" if reeled == 1 else "xy_stag", 6, 0.2)
	Game.sfx("gong", -4.0, 0.9)
	war.army.add_tide(8.0)
	for u in war.army.alive_units(1):
		war.army.shock(u, 7.0, 9.0, "패왕이 비틀거림")


func _go_home() -> void:
	gone = true
	war.stats["king"] = reeled
	var p: Vector2 = man.pos2()
	man.withdraw(Vector2(p.x * 0.4, p.y - 46.0))
	battle.objective = _goal
	battle.hud.banner("항우가 군사를 물린다", "벨 수는 없었다 — 그러나 물러났다", true, 3.4)
	battle.say("xiangyu", "xy_home", 7, 0.15)
	Game.sfx("gong", 0.0, 0.8)
	Game.sfx("roar", -2.0)
	Game.slowmo(0.3, 0.9)
	Game.add_shake(0.5)
	if battle.phase == "chase":
		_end_t = 3.8
		return
	war.army.add_tide(18.0)
	for u in war.army.alive_units(1):
		war.army.shock(u, 15.0, 20.0, "패왕이 물러남")


## 군대가 무너진 뒤: 이미 물러났으면 조금 쫓고 끝, 아직 있으면 홀로 뒤를 막는다
func chase(delta: float) -> void:
	if _end_t >= 0.0:
		_end_t -= delta
		if _end_t < 0.0:
			battle._set_phase("victory")
		return
	if gone:
		if battle.phase_t > 5.5:
			battle._set_phase("victory")
		return
	if not came:
		if battle.phase_t > 4.0:
			_enter(true)
		return
	if not here():
		battle._set_phase("victory")
		return
	if not _cover:
		_cover_up()
		battle.hud.banner("항우가 홀로 뒤를 막는다", "한 번 더 비틀거리면 물러난다", false, 2.6)
		battle.say("xiangyu", "xy_rear", 6, 0.3)
	_count()
	if gone:
		return
	var far: bool = man.pos2().distance_to(battle.hero.pos2()) > 9.0
	if battle.phase_t > COVER and far or battle.phase_t > COVER * 2.0:
		_go_home()


func _cover_up() -> void:
	_cover = true
	need = reeled + 1
	man.home = Vector2.INF
	battle.objective = "항우를 물러나게 하라"


## 복기의 셈 한 줄
func sum_text() -> String:
	if gone:
		return "항우를 물러나게 함(비틀거림 %d번)" % reeled
	return "항우를 물리지 못함(비틀거림 %d번)" % reeled if came else ""
