extends Node3D
## 일기토: 처음부터 끝까지 말 위에서, 저절로 겨룬다(12/30 운영자: "말에 탄채로 계속 싸워야지 … 방향을 설정하면 자동 공격과 방어").
## 사람이 하는 일은 방향(공격 · 방어)과 꾀를 고르는 것뿐이다. 이길 몫은 무력이 정한다 — 셈은 bout.gd, 말 탄 사람의 몸짓은 saddle.gd,
## 여기서는 부르고 받기 · 판의 흐름(스쳐 지나기 pass · 맴돌기 whirl · 쫓으며 나란히 run · 갈라서기 part · 꾀 넷) · 카메라 · 화면을 맡는다.
## 싸움터(crowd · army)는 그동안 멈춘다: battle.gd의 _physics_process가 on이면 tick만 부른다. 설계 design.md 0-13절 「가」, 근거 history.md 30절.
## 흐름: (field_tick: 부른다 · 받는다 · 거절) → ring 군사들이 물러서고 말에 오른다 → fight 마당을 이어 간다 → last 마지막 한 칼 → 끝(_settle)

const Officer = preload("res://src/battle/officer.gd")
const Companion = preload("res://src/battle/companion.gd")
const Crowd = preload("res://src/battle/crowd.gd")
const Army = preload("res://src/battle/army.gd")
const Battlefield = preload("res://src/battle/battlefield.gd")
const Mannequin = preload("res://src/render/mannequin.gd")
const Heroes = preload("res://src/hero/heroes.gd")
const Bout = preload("res://src/battle/bout.gd")
const Saddle = preload("res://src/battle/saddle.gd")

const ASK_SEC := 11.0
const NEAR_CALL := 17.0            # 적장의 부대에 이만큼 다가가면 이름을 부를 수 있다
const LANE := 0.85                 # 스쳐 지나고 나란히 달릴 때 가운데에서 비키는 거리
const LEAD := 0.62                 # 날이 닿기 이만큼 전에 한 합의 끝을 정한다(몸짓이 그에 맞게 시작된다)
const LAST := 4.3                  # 마지막 한 칼부터 끝까지
## 부르면 나오는 몫(성격마다). 신중한 장수는 전세가 크게 기울어야 나온다
const COMES := {"fierce": 1.0, "spear": 0.65, "guard": 0.12}
const TAUNT := {"hanxin": "나와서 겨루자! 군사를 더 죽일 것 없다!", "xiangyu": "나와라! 나와 자웅을 가리자!", "liubang": "거기 숨은 이, 얼굴이나 봅시다!", "yuji": "숨지 말고 나오시지요."}
const MOCK := {"hanxin": "그 칼은 장식이냐! 겁나거든 말에서 내려라!", "xiangyu": "쥐새끼 같은 놈, 어디까지 달아날 셈이냐!", "liubang": "하하, 그 솜씨로 장수라니! 가서 술이나 따르시게!", "yuji": "그 칼로는 꽃 한 송이 못 베겠군요.", "": "겁쟁이가 갑옷만 번쩍이는구나!"}

var battle = null
var war = null
var on := false
var done := false                  # 한 싸움에 한 번
var ask := {}                      # 나설 사람을 고르는 중 {t, ours 우리가 불렀나}
var _call_t := 0.0                 # 부를 수 있게 된 지(처음 얼마 동안 크게 알린다)
var can_call := false              # 화면에 「이름을 부른다」를 띄운다
var calls := 0
var step := ""                     # ring · fight · last
var t := 0.0
var bout = null                    # 셈(bout.gd)
var gauge := 0.0                   # 화면에 보이는 저울(칼이 닿은 뒤에 움직인다)
var foe = null                     # 적장(officer.gd). 몸만 빌리고 움직임은 여기서 정한다
var proxy = null                   # 대신 나간 동료(companion.gd)
var win := false
var cry := {}                      # 마지막 붓글씨 {text, sub, t}
var sad := []                      # 말 탄 두 사람(saddle.gd): 0 우리 · 1 적장
var mv := {}                       # 지금 마당 {name, t, len, blows, i, …}
var wish := ""                     # 부리려는 꾀(다음 틈에)
var log := {"sec": 0.0, "beats": [], "tricks": 0, "gaps": []}          # gaps: 날이 닿을 때마다 [마당, 두 사람 사이](시험)
var _c := Vector2.ZERO             # 겨루는 자리의 가운데
var _r := 17.0                     # 둘러선 군사까지의 거리
var _a := Vector2(0, -1)           # 우리 → 적장
var _from := {}
var _to := {}
var _save := {}
var _asks := false
var _ask_at := 0.0
var _call_cd := 0.0
var _next := []                    # 이어질 마당의 이름
var _was := []                     # 앞 순간에 두 사람이 있어야 했던 자리(빠르기를 재려고)
var _blow := {}                    # 닿기를 기다리는 한 합
var _bolts := []                   # 나는 화살
var _cheers := {}                  # 무기를 들고 외치는 군사 → 지난 초
var _odds := {}                    # 고르는 창의 이길 몫(사람 번호, 영웅은 −1)
var _guess := {}                   # 그 몫을 세는 중인 셈
var _odds_t := 0.0
var _gallop := 0.0
var _hint := {"text": "", "red": false, "t": 9.0}          # 화면 아래의 한 줄
var _press := [0.0, 0.0, 0.0]      # 단추가 눌린 자국
var _spent := 0.0
var _dice := RandomNumberGenerator.new()          # 마당의 차례(셈의 주사위는 bout.rng)
static var _cards := {}


func setup(b) -> void:
	battle = b
	war = b.war
	var lead := String(b.cfg.get("them_leader", ""))
	var mode := Game.arg_value("--duel", "")
	done = lead == "" or b.story != null or mode == "never" or (Game.has_arg("--autotest") and mode == "")
	var p: float = {"fierce": 0.8, "spear": 0.4, "guard": 0.0}.get(war.temper, 0.0)
	if String(b.cfg.get("them_id", "")) == "xiangyu":
		p = 0.55
	_asks = randf() < p and Battlefield.layout != "ambush" or mode == "ask"
	_ask_at = randf_range(9.0, 14.0) if mode != "ask" else 2.0
	if not done and DisplayServer.get_name() != "headless":
		Mannequin.steed_anim()          # 말의 걸음을 미리 굽는다(겨루기 시작할 때 끊기지 않게)


## 이제 부를 수 없나(이미 겨루었거나, 두 번 불러도 나오지 않았다)
func spent() -> bool:
	return not on and ask.is_empty() and (done or calls >= 2 and _call_cd < 18.0)


func foe_name() -> String:
	return String(battle.cfg.get("them_leader", ""))


func our_name() -> String:
	return proxy.title if proxy != null else battle.hero_name


# ---------- 능력 ----------
## 그 사람의 능력(지도에서 왔으면 지금 능력 — 보물이 올린 것까지). 모르는 장수는 평범하게
static func card(id: String) -> Dictionary:
	if id == "":
		return {}
	if Game.world != null and Game.world.chars.has(id):
		return Game.world.chars[id]
	if not _cards.has(id):
		_cards[id] = Companion.char_of(id)
	return _cards[id]


## 다친 만큼 무력이 깎인다(체력이 6할 아래로 내려가면 열까지)
static func tired(b) -> float:
	return roundf(10.0 * clampf((0.6 - float(b.hp) / maxf(1.0, float(b.max_hp))) / 0.6, 0.0, 1.0))


## 우리 쪽에서 나설 사람(null이면 영웅)의 셈
func our_side(who) -> Dictionary:
	var b = who if who != null else battle.hero
	var id: String = who.cid if who != null else battle.hero_id
	var c := card(id)
	var wit := float(c.get("int", 60))
	var can := ["bow", "horse", "taunt"]
	# 매복은 꾀 많은 이가 미리 숨겨 둔다: 지략이 높거나 곁에 책사가 있을 때
	if wit >= 75.0 or battle.allies.any(func(a): return a.wise and a.up()):
		can.append("lure")
	var s := Bout.side(id, who.title if who != null else battle.hero_name, float(c.get("str", 78)), wit, "spear", tired(b), can)
	s["aim"] = 0.15 if battle.relic_perk("hero" if who == null else id, "arrow") else 0.0          # 누번의 뿔활
	return s


func foe_side() -> Dictionary:
	var c := card(battle.foe_id)
	var wit := float(c.get("int", 50))
	var can := ["bow", "horse"]
	if war.temper == "fierce" or wit >= 65.0:
		can.append("taunt")
	if war.temper == "guard" or wit >= 72.0:
		can.append("lure")
	# 한 번 겨루고 다시 온 무장은 조금 누그러져 있다(contest.gd의 SOFT)
	return Bout.side(battle.foe_id, foe_name(), float(c.get("str", 72)), wit, war.temper, float(battle.cfg.get("trial", {}).get("soft", 0.0)), can)


# ---------- 싸움터에서: 부르고 받기 ----------
## 적장이 있는 부대: 마지막에 나온 무리의 앞줄
func lead_unit():
	var best = null
	for u in war.army.alive_units(1):
		if u.kind == Army.INF and (best == null or ("친위대" in u.name) or (u.name == "본대" and not "친위대" in best.name)):
			best = u
	return best


func field_tick(delta: float) -> void:
	can_call = false
	if done and ask.is_empty() or on or war.army.over or battle.phase != "hold" or battle.officer != null or war.king != null and war.king.came or war.grand.showing() or battle.hero.state == "dead":
		ask = {}
		return
	_call_cd -= delta
	_odds_t -= delta
	if _odds_t <= 0.0:
		_weigh()
	_rehearse()
	if not ask.is_empty():
		ask.t += delta
		if Input.is_action_just_pressed("lock") or battle.hero._pressed("lock"):
			begin(null)
		elif ask.t > ASK_SEC:
			if ask.get("ours", false):
				begin(null)          # 우리가 불렀으니 부른 사람이 나간다
			else:
				refuse()
		return
	if _asks and war.clock > _ask_at:
		_asks = false
		ask = {"t": 0.0}
		_weigh()
		Game.sfx("officer_shout", 0.0)
		Game.sfx("drum", -2.0, 0.8)
		speak(battle.foe_id, foe_name(), "여기 장수가 있느냐! 나와서 겨루자!" if battle.foe_id != "xiangyu" else "나와라! 우리 둘이 자웅을 가리자!", 3.0)
		return
	var u = lead_unit()
	can_call = u != null and calls < 2 and _call_cd <= 0.0 and u.pos.distance_to(battle.hero.pos2()) < NEAR_CALL and war.clock > 6.0 and not Battlefield.parted(battle.hero.pos2(), u.pos)
	var gate: float = war.siege.taunt() if war.siege != null and calls < 2 and _call_cd <= 0.0 else -1.0
	can_call = can_call or gate >= 0.0          # 성문 앞에서 벽 위를 보고 부른다
	_call_t = _call_t + delta if can_call else 0.0
	if can_call and battle.hero._pressed("lock"):
		call_out(maxf(gate, 0.0))


static func can_go(a) -> bool:
	return a.up() and not a.wise


## 고르는 창에 보일, 사람마다의 이길 몫. 힘만 본 표는 꾀 많은 적장 앞에서 너무 후하다(98%라 적고 열에 둘을 졌다) →
## 두 사람이 속으로 GUESS판을 겨루어 본 몫을 적는다. 싸움이 열리자마자 한 그림에 몇 판씩 나누어 세고, 다치면 다시 센다
const GUESS := 200
const GUESS_STEP := 3
const TRIAL_GUESS := 100

func _weigh() -> void:
	_odds_t = 0.5
	var f := foe_side()
	var level := clampi(int(Game.settings.difficulty), 0, 2)
	for k in range(-1, battle.allies.size()):
		if k >= 0 and not can_go(battle.allies[k]):
			continue
		var s := our_side(battle.allies[k] if k >= 0 else null)
		var key := [s.id, roundi(s.might), f.id, roundi(f.might), level]
		if not _guess.has(k) or _guess[k].key != key:
			_guess[k] = {"key": key, "us": s, "them": f, "level": level, "q": 0, "w": 0}
			if not _odds.has(k):
				_odds[k] = Bout.Calc.duel_odds(s.base, f.base, s.base - s.might, f.base - f.might)


func _rehearse() -> void:
	for k in _guess:
		var g: Dictionary = _guess[k]
		if g.q >= GUESS:
			continue
		for i in GUESS_STEP:
			g.w += 1 if Bout.rehearse(g.us, g.them, g.level, g.q) else 0
			g.q += 1
		if g.q >= GUESS:
			_odds[k] = clampf(float(g.w) / g.q, 0.01, 0.99)
		return


## 우리가 이름을 부른다. 나올지는 적장의 성격과 전세에 달렸다. more = 성문 앞에서처럼 더 잘 나오는 까닭
func call_out(more := 0.0) -> bool:
	if done or on:
		return false
	calls += 1
	_call_cd = 22.0
	battle.hero._start("order", Vector2.ZERO)
	speak(battle.hero_id, battle.hero_name, TAUNT.get(battle.hero_id, TAUNT["hanxin"]), 2.4)
	var odds: float = COMES.get(war.temper, 0.4) + more + clampf(war.army.tide / 100.0, 0.0, 0.6) + 0.15 * (calls - 1)
	if randf() < odds:
		get_tree().create_timer(1.7).timeout.connect(func() -> void:
			if not on and not done and battle.phase == "hold" and battle.officer == null and not war.army.over:
				# 나왔다: 누가 나설지 고른다(고를 사람이 영웅뿐이면 바로)
				if battle.allies.any(can_go):
					ask = {"t": 0.0, "ours": true}
					_weigh()
					Game.sfx("drum", -2.0, 0.8)
				else:
					begin(null))
		return true
	battle.hud.banner("%s 나오지 않는다" % World.i_ga(foe_name()), "신중한 장수다" if war.temper == "guard" else "못 들은 체한다", false, 2.2)
	for u in war.army.alive_units(1):
		war.army.shock(u, 3.0, 0.0, "일기토")
	return false


func refuse() -> void:
	ask = {}
	done = true
	if battle.hero_id == "liubang":
		# 『사기』 항우본기: "吾寧鬥智 不能鬥力"
		speak("liubang", "유방", "나는 꾀로 싸우지, 힘으로는 싸우지 않소.", 3.2)
		return
	battle.hud.pop("부름에 답하지 않았다 — 군사들이 술렁인다", false)
	for u in war.army.alive_units(0):
		war.army.shock(u, 3.5, 0.0, "일기토를 거절함")
	war.army.add_tide(-5.0)


## 동료의 단추(Z · X · C)를 눌렀을 때. 부름이 와 있으면 필살기 대신 그 동료가 나간다
func send(k: int) -> bool:
	if ask.is_empty() or k >= battle.allies.size():
		return false
	var a = battle.allies[k]
	if not can_go(a):
		battle.hud.pop("%s 칼을 쓰는 사람이 아니다" % World.eun(a.title) if a.wise else "%s 나설 수 없다" % World.eun(a.title), false)
		return true
	begin(a)
	return true


func speak(who: String, name: String, text: String, sec: float) -> void:
	battle.hud.faces.speak(who, name, text, sec, 6)


# ---------- 시작 ----------
func begin(who) -> void:
	ask = {}
	done = true
	on = true
	proxy = who
	gauge = 0.0
	wish = ""
	var h = battle.hero
	_save = {"momentum": h.momentum, "yaw": battle.cam_yaw, "goal": battle.objective, "spot": h.pos2(), "mates": battle.allies.map(func(a): return a.pos2())}
	h.momentum = 0.0
	h.bot = null if h.bot == null else {}
	h.state = "idle"
	h.act = {}
	h.vel = Vector2.ZERO
	h.spin = 0.0
	h.control = true
	_place()
	_make_foe()
	bout = Bout.new(our_side(proxy), foe_side(), clampi(int(Game.settings.difficulty), 0, 2))
	_dice.seed = randi()
	if Game.has_arg("--seed"):          # 시험: 화면이 흐르는 때와 상관없이 같은 씨면 같은 판
		bout.rng.seed = int(Game.arg_value("--seed", "0")) * 7919 + 13
		_dice.seed = bout.rng.seed + 1
	var k: int = battle.allies.find(proxy) if proxy != null else -1
	if battle.cfg.has("trial"):          # 찾아온 무장: 싸움터를 여는 동안 이길 몫을 세어 둔다
		var won := 0
		for q in TRIAL_GUESS:
			won += 1 if Bout.rehearse(our_side(null), foe_side(), bout.hard, q) else 0
		_odds[k] = (won + 1.0) / (TRIAL_GUESS + 2.0)
	if _odds.has(k):
		bout.lean(_odds[k])
	_ring_up()
	for i in 2:
		var s = Saddle.new()
		add_child(s)
		var who2 = us() if i == 0 else foe
		s.setup(battle, who2, i, 0.12 if i == 0 else 0.62)
		s.put(_c + _a * (_r - 6.2) * (-1.0 if i == 0 else 1.0), atan2(_a.x, _a.y) + (0.0 if i == 0 else PI))
		sad.append(s)
	battle.cine_cam = true
	battle.hud.banners.clear()
	battle.hud.faces.hide_speech()
	battle.hud.ink_wipe(0.9)
	Game.music("chase", -6.0)
	Game.sfx("drum", 0.0, 0.7)
	step = "ring"
	t = 0.0
	war.stats["duel"] = 0


## 자리: 영웅의 조금 앞, 막힌 곳 · 강 · 언덕을 비켜서
func _place() -> void:
	var h = battle.hero
	var u = lead_unit()
	_r = 17.0 if war.siege == null else 13.5
	_a = Vector2(0, -1)
	if u != null and u.pos.distance_to(h.pos2()) > 2.0:
		_a = (u.pos - h.pos2()).normalized()
	_c = h.pos2() + _a * 7.0
	_c = Vector2(clampf(_c.x, -36.0, 36.0), clampf(_c.y, -58.0 if not Battlefield.moat else -48.0, -3.0))
	if war.siege != null:
		_c = Vector2(15.0 if h.pos2().x >= 0.0 else -15.0, -56.0 if not Battlefield.moat else -48.0)          # 충차와 운제의 길을 비킨다
	if Battlefield.bed_on:
		var bz: float = Battlefield.bed_z(_c.x)
		if absf(_c.y - bz) < _r - 1.0:
			_c.y = bz + (_r - 1.0) * (1.0 if _c.y > bz else -1.0)
	if Battlefield.hill != Vector2.INF and _c.distance_to(Battlefield.hill) < _r + 8.0:
		_c = Battlefield.hill + (_c - Battlefield.hill).normalized() * (_r + 8.0)
	_a = Vector2(signf(_a.x) if absf(_a.x) > 0.3 else 1.0, _a.y * 0.6).normalized()


func _make_foe() -> void:
	foe = Officer.new()
	foe.battle = battle
	foe.who = battle.foe_id
	foe.cloth = battle.enemy_color().lerp(Game.ZHAO, 0.3)
	foe.set_style(war.temper)
	if battle.foe_id == "xiangyu":
		var look: Dictionary = Heroes.look("xiangyu")
		look["cloth"] = Color("#27564d")
		foe.look = look
		foe.weapon = "ji"
		foe.size = 1.32
	battle.add_child(foe)
	foe.title = foe_name()
	battle.officer = foe             # 막는 쪽 · 화면의 얼굴이 이 사람을 본다(officer.gd의 tick은 부르지 않는다)


## 두 군대가 둥글게 물러난다
func _ring_up() -> void:
	var cr = battle.crowd
	_from = {}
	_to = {}
	_cheers = {}
	for i in cr.count:
		if cr.hgt[i] < -50.0 or cr.state[i] in [Crowd.S_DEAD, Crowd.S_SWEPT]:
			continue
		if cr.state[i] == Crowd.S_FLY:
			cr.state[i] = Crowd.S_DEAD
			cr.hgt[i] = 0.0
			cr.st_t[i] = 0.6
			continue
		cr.state[i] = Crowd.S_IDLE
		cr.st_t[i] = 0.0
		cr.flash[i] = 0.0
		var d: Vector2 = cr.pos[i] - _c
		var l := d.length()
		if l < _r + 10.0:
			var n := d / l if l > 0.1 else Vector2.RIGHT.rotated(cr.rnd[i] * TAU)
			_from[i] = cr.pos[i]
			_to[i] = cr._clamp_field(_c + n * (_r + l * 0.42 + cr.rnd[i] * 0.8), i)
	cr.strikes = PackedInt32Array()
	var from_wall: bool = war.siege != null and war.siege.mine          # 지키는 싸움: 나머지는 벽 위에서 내려다본다
	for k in battle.allies.size():
		var a = battle.allies[k]
		if a != proxy and not from_wall:
			var side := -_a.rotated(0.55 * (k + 1) * (1.0 if k % 2 == 0 else -1.0))
			a.place(battle.clamp_hero(_c + side * (_r - 1.2)), atan2(-side.x, -side.y))
	if proxy != null and not from_wall:
		battle.hero.position = battle.gpos(battle.clamp_hero(_c - _a.rotated(0.4) * (_r - 0.8)), 0.0)
		battle.hero.yaw = atan2(_a.x, _a.y)


func _crowd_tick(delta: float) -> void:
	var cr = battle.crowd
	cr.time += delta
	if step == "ring":
		var k := smoothstep(0.0, 1.0, clampf(t / 1.5, 0.0, 1.0))
		for i in _to:
			cr.pos[i] = (_from[i] as Vector2).lerp(_to[i], k)
			cr.state[i] = Crowd.S_WALK if k < 0.97 else Crowd.S_IDLE
			cr.phase[i] = fmod(cr.phase[i] + delta * 0.9, 1.0)
	# 외침: 무기를 치켜들었다 내린다
	for i in _cheers.keys():
		var u: float = _cheers[i] + delta
		_cheers[i] = u
		if u < 0.0:
			continue
		if u > 1.5 or cr.state[i] == Crowd.S_DEAD:
			_cheers.erase(i)
			if cr.state[i] == Crowd.S_ATTACK:
				cr.state[i] = Crowd.S_IDLE
				cr.st_t[i] = 0.0
			continue
		cr.state[i] = Crowd.S_ATTACK
		cr.st_t[i] = Crowd.ATTACK_T * (0.36 * smoothstep(0.0, 0.3, u) * (1.0 - smoothstep(1.15, 1.5, u)) + 0.035 * sin(u * 17.0) * smoothstep(0.25, 0.4, u) * (1.0 - smoothstep(1.0, 1.2, u)))
	for i in cr.count:
		if cr.state[i] == Crowd.S_IDLE or cr.state[i] == Crowd.S_WALK:
			var d: Vector2 = _c - cr.pos[i]
			if d.length_squared() < 2200.0:
				cr.face[i] = lerp_angle(cr.face[i], atan2(d.x, d.y), 1.0 - exp(-5.0 * delta))
	if not cr.quick:
		cr._write_buffers()
		cr._update_flags()
	for a in battle.allies:
		if a != proxy:
			a.doll.vigor.at_ease = true
			a.doll.apply(a._st.guard, 20.0, delta)
	if proxy != null:
		var h = battle.hero
		h.doll.rotation.y = h.yaw
		h.doll.vigor.at_ease = true
		h.doll.apply(h._stand(), 20.0, delta)


## 둘러선 군사 가운데 그 편의 몇이 무기를 들고 외친다
func _hurrah(team: int, share: float) -> void:
	var cr = battle.crowd
	for i in _to:
		if cr.team[i] == team and not _cheers.has(i) and cr.state[i] == Crowd.S_IDLE and randf() < share:
			_cheers[i] = -randf() * 0.45


func spot() -> Vector2:
	return _c


func us():
	return proxy if proxy != null else battle.hero


func skip() -> bool:
	return Input.is_action_just_pressed("dodge") or battle.hero._pressed("dodge")


# ---------- 매 순간 ----------
func tick(delta: float) -> void:
	t += delta
	log.sec += delta
	_crowd_tick(delta)
	_keys_tick(delta)
	cry["t"] = float(cry.get("t", 0.0)) + delta
	_hint.t = float(_hint.t) + delta
	if sad.size() == 2:
		sad[0].foe = sad[1].at
		sad[1].foe = sad[0].at
	match step:
		"ring":
			_ring_tick(delta)
		"fight":
			_fight(delta)
		"last":
			_last(delta)
	if not on:
		return
	for i in 2:
		sad[i].tick(battle.held(us() if i == 0 else foe, delta))
	_bolt_tick(delta)
	gauge = move_toward(gauge, float(_save.get("gauge", 0.0)), delta * 1.3)
	for i in 2:
		var d = sad[i].doll
		battle.fx.trail(30 + i, d.sword_base.global_position, d.sword_tip.global_position, sad[i].swinging(), delta, sad[i]._act.get("name", "").begins_with("h"), 0.35)
		if d.left_tip != null:
			battle.fx.trail(32 + i, d.left_base.global_position, d.left_tip.global_position, sad[i].swinging(), delta, false, 0.35)
	# 말발굽 소리
	_gallop -= delta
	if _gallop <= 0.0 and maxf(sad[0].v, sad[1].v) > 5.0:
		_gallop = 3.1
		Game.sfx("gallop", -5.0)
	_camera(delta)


func _ring_tick(_delta: float) -> void:
	for i in 2:
		sad[i].quiet = 0.3
	if t >= 1.15 and t - _delta < 1.15:
		sad[1].rear()
		Game.sfx("roar", -5.0)
		speak(battle.foe_id, foe_name(), "간다!", 1.3)
	if t >= 2.5 or t > 0.8 and skip():
		step = "fight"
		t = 0.0
		_open("pass")
		if proxy == null:
			battle.say(battle.hero_id, "b_duel", 5, 0.2)


## 방향과 꾀: 공격 · 방어는 누르는 대로 이어지고, 꾀는 한 번 누르면 다음 틈에 부린다
func _keys_tick(delta: float) -> void:
	for i in 3:
		_press[i] = maxf(0.0, _press[i] - delta * 3.0)
	if bout == null or step == "last":
		return
	var h = battle.hero
	if h._pressed("light") or Input.is_action_just_pressed("cmd_charge"):
		steer(Bout.ATTACK)
	elif h._pressed("guard") or Input.is_action_just_pressed("cmd_hold"):
		steer(Bout.GUARD)
	elif h._pressed("heavy") or Input.is_action_just_pressed("cmd_follow"):
		steer(Bout.TRICK)


func steer(d: int) -> void:
	_press[d] = 1.0
	if d != Bout.TRICK:
		if bout.us.dir != d:
			Game.sfx("ui_move", -4.0)
		bout.us.dir = d
		return
	if wish != "" or bout.us.left <= 0:
		_say_hint("꾀는 한 판에 두 번뿐이다" if bout.us.left <= 0 else "틈을 보고 있다", false)
		return
	var c: Dictionary = bout.best(bout.us, bout.them)
	if c.is_empty():
		return
	wish = c.id
	Game.sfx("ui_ok", -3.0)


## 화면과 봇이 읽는다: 두 사람의 방향과 숨, 지금 쓸 만한 꾀
func tell() -> Dictionary:
	if bout == null or step != "fight":
		return {}
	return {"ours": bout.us.dir, "theirs": bout.them.dir, "breath": bout.us.breath, "their_breath": bout.them.breath, "left": bout.us.left, "wish": wish, "chance": bout.chance()}


# ---------- 마당 ----------
const AFTER := {"pass": "whirl", "whirl": "run", "run": "part", "part": "pass", "bow": "run", "horse": "run", "taunt": "pass", "lure": "run"}


static func _right(d: Vector2) -> Vector2:
	return Vector2(-d.y, d.x)


## 새 마당을 연다. x = 앞서 달리거나 꾀를 부리는 쪽(0 우리 · 1 적장)
func _open(name: String, x := -1) -> void:
	var p: Vector2 = sad[0].at
	var q: Vector2 = sad[1].at
	var gap := q - p
	if x < 0:
		x = int(mv.get("lost", 0))          # 앞 합에서 밀린 쪽이 말머리를 돌려 달아난다
	log.beats.append(name)
	_was = []
	var old := String(mv.get("name", ""))
	mv = {"name": name, "t": 0.0, "len": 3.0, "blows": [], "i": 0, "x": x, "grip": 3.2, "lost": x, "from": old, "cut": true}
	for s in sad:
		s.eye = 1.0
	match name:
		"pass":
			var d := gap.length()
			mv.a = gap / d if d > 0.5 else _a
			mv.m = (p + q) * 0.5
			mv.l = d * 0.5
			mv.hit = maxf(0.95, 1.5 * float(mv.l) / 11.0)
			mv.blows = [mv.hit]
			mv.len = float(mv.hit) + 0.62
			mv.grip = 5.0
			for s in sad:
				s.eye = 0.75
		"whirl":
			mv.m = ((p + q) * 0.5).lerp(_c, 0.4)
			mv.phi = atan2(p.y - q.y, p.x - q.x)
			mv.len = 99.0
			mv.set = false
			mv.n = 3
			mv.grip = 4.6
		"run", "bow", "horse":
			var a: Vector2 = sad[x].at - _c
			var tan: Vector2 = _right(a.normalized()) if a.length() > 0.5 else sad[x].dir()
			mv.way = 1.0 if tan.dot(sad[x].dir()) >= 0.0 else -1.0
			mv.phi = atan2(a.y, a.x)
			mv.rad = maxf(1.6, a.length())
			mv.spd = sad[x].v
			mv.len = 99.0
			mv.set = false                # 나란히 섰나
			mv.n = 4 if name == "run" and old != "horse" else 2
		"part", "taunt":
			var mid := (p + q) * 0.5 - _c
			var f: Vector2 = sad[0].dir()
			var far := _r - 6.2 if name == "part" else minf(8.0, _r - 5.5)
			# 우리는 달리던 쪽으로 돌아 나가고, 적장은 맞은편으로
			var to := (mid * 0.5 + f * 7.0).normalized() if (mid * 0.5 + f * 7.0).length() > 0.5 else -_a
			mv.p0 = [p, q]
			mv.v0 = [sad[0].dir() * maxf(sad[0].v, 4.0), sad[1].dir() * maxf(sad[1].v, 4.0)]
			mv.p1 = [_c + to * far, _c - to * far]
			mv.sec = 1.75
			mv.len = 2.45 if name == "part" else 3.6
			mv.grip = 3.6
		"lure":
			mv.p0 = [p, q]
			mv.v0 = [sad[0].dir() * maxf(sad[0].v, 5.0), sad[1].dir() * maxf(sad[1].v, 5.0)]
			mv.edge = _c + _a * (_r - 4.4) * (-1.0 if x == 0 else 1.0)          # 제 편 군사들 앞
			mv.trail = []
			mv.len = 3.7
			mv.grip = 3.6


func sad_id(i: int) -> String:
	return (proxy.cid if proxy != null else battle.hero_id) if i == 0 else battle.foe_id


func side_name(i: int) -> String:
	return our_name() if i == 0 else foe_name()


## 에르미트 곡선: p0에서 v0의 빠르기로 떠나 sec초 뒤 p1에 v1로 닿는다
static func _curve(p0: Vector2, v0: Vector2, p1: Vector2, v1: Vector2, sec: float, u: float) -> Vector2:
	var s := clampf(u / sec, 0.0, 1.0)
	var s2 := s * s
	var s3 := s2 * s
	return p0 * (2.0 * s3 - 3.0 * s2 + 1.0) + v0 * sec * (s3 - 2.0 * s2 + s) + p1 * (3.0 * s2 - 2.0 * s3) + v1 * sec * (s3 - s2)


## 지금 두 사람이 있어야 할 자리
func _spots(delta: float) -> Array:
	var u: float = mv.t
	match mv.name:
		"pass":
			var h: float = mv.hit
			var l: float = mv.l
			var s := l * pow(clampf(u / h, 0.0, 1.0), 1.5) if u < h else l + (1.5 * l / h) * (1.0 - exp(-(u - h) * 1.1)) / 1.1
			var a: Vector2 = mv.a
			var rt := _right(a) * LANE * smoothstep(0.0, 0.7, u / h)
			return [mv.m - a * (l - s) - rt, mv.m + a * (l - s) + rt]
		"whirl":
			# 서로의 오른쪽을 물고 맴돈다: 저마다 작은 원 위의 조금 앞자리를 쫓는다
			var ax: Vector2 = sad[0].at - sad[1].at
			var half := ax.length() * 0.5
			mv.phi = lerp_angle(mv.phi, atan2(ax.y, ax.x), 1.0 - exp(-14.0 * delta))
			mv.m = (mv.m as Vector2).lerp(_c, 1.0 - exp(-0.4 * delta))
			mv.cap = lerpf(3.1, 11.0, clampf((half - 1.25) / 3.5, 0.0, 1.0))
			var o := Vector2(cos(float(mv.phi) + 0.8), sin(float(mv.phi) + 0.8)) * 1.0
			_meet(2.9, 3.0)
			return [mv.m + o, mv.m - o]
		"run", "bow", "horse":
			return _track(delta)
		"part", "taunt":
			var out := []
			for i in 2:
				out.append(_curve(mv.p0[i], mv.v0[i], mv.p1[i], ((mv.p1[i] as Vector2) - _c).normalized() * 1.5, mv.sec, u))
			return out
		"lure":
			return _flee(delta)
	return [sad[0].at, sad[1].at]


## 달아나는 이는 둥근 길을 돌고, 쫓는 이는 그 곁(run · horse)이나 몇 걸음 뒤(bow)를 노려 가로질러 따라붙는다
func _track(delta: float) -> Array:
	var x: int = mv.x
	var w: float = mv.way
	var rho := _r - 7.4 + LANE
	var back: float = 5.2 if mv.name == "bow" else 0.0
	var gap: float = (sad[0].at as Vector2).distance_to(sad[1].at)
	# 뒤처진 이가 따라올 때까지는 늦추고, 붙으면 함께 달린다
	mv.spd = move_toward(mv.spd, 9.4 if mv.name == "bow" else (5.6 if gap > 3.4 else 8.6), 10.0 * delta)
	mv.rad = lerpf(mv.rad, rho, 1.0 - exp(-1.7 * delta))
	mv.phi = float(mv.phi) + w * float(mv.spd) / maxf(2.2, float(mv.rad)) * delta
	var lead := _c + Vector2(cos(mv.phi), sin(mv.phi)) * float(mv.rad)
	var a := float(mv.phi) - w * back / maxf(2.2, float(mv.rad))
	var chase := _c + Vector2(cos(a), sin(a)) * maxf(0.8, float(mv.rad) - (0.5 if back > 0.0 else 2.0 * LANE))
	if mv.name != "bow":
		if mv.t > 0.9:          # 맴돌다 막 갈라져 나온 때는 아직 붙은 것이 아니다
			_meet(2.45, 3.2)
	return [lead, chase] if x == 0 else [chase, lead]


## 두 사람이 near미터 안으로 붙으면(늦어도 late초에는) 그때부터 칼을 섞는다
func _meet(near: float, late: float) -> void:
	if mv.set or (sad[0].at as Vector2).distance_to(sad[1].at) > near and float(mv.t) < late:
		return
	mv.set = true
	var t0: float = float(mv.t) + LEAD + 0.05
	if mv.name == "horse":
		mv.hit = t0
		mv.len = t0 + 0.9
		return
	for k in int(mv.n):
		mv.blows.append(t0 + k * 1.15)
	mv.len = float(mv.blows[-1]) + 0.35


## 제 편 군사들 앞으로 달아났다가 옆으로 꺾는다. 쫓는 이는 그 자취를 반 박자 뒤에서 밟는다
func _flee(_delta: float) -> Array:
	var x: int = mv.x
	var u: float = mv.t
	var e: Vector2 = mv.edge
	var out := (e - _c).normalized()
	var turn := _right(out) * (1.0 if (mv.v0[x] as Vector2).dot(_right(out)) >= 0.0 else -1.0)
	var lead: Vector2
	if u < 1.7:
		lead = _curve(mv.p0[x], mv.v0[x], e, turn * 8.0, 1.7, u)
	else:
		var a := (u - 1.7) * 8.0 / (_r - 4.4)
		lead = _c + (out * cos(a) + turn * sin(a)) * (_r - 4.4)
	(mv.trail as Array).append([u, lead])
	var back := u - 0.72
	var follow: Vector2 = (mv.p0[1 - x] as Vector2).lerp(mv.p0[x], clampf(u / 0.72, 0.0, 1.0))
	if back > 0.0:
		for e2 in mv.trail:
			if float(e2[0]) >= back:
				follow = e2[1]
				break
	if mv.get("halt", false):
		follow = mv.stop                 # 꾀를 알아채고 말을 세웠다
	return [lead, follow] if x == 0 else [follow, lead]


func _fight(delta: float) -> void:
	mv.t = float(mv.t) + delta
	var g := _spots(delta)
	for i in 2:
		var gv: Vector2 = ((g[i] as Vector2) - (_was[i] as Vector2)) / maxf(delta, 0.0001) if _was.size() == 2 else sad[i].dir() * sad[i].v
		var to: Vector2 = sad[1 - i].at - sad[i].at
		sad[i].ride(g[i], gv, mv.grip, delta, atan2(to.x, to.y), mv.get("cap", Saddle.TOP))
		sad[i].at = _c + (sad[i].at - _c).limit_length(_r - 2.2)
	_was = g
	_script(delta)
	if step != "fight":
		return
	_blow_tick(delta)
	if step != "fight":
		return
	# 꾀를 부릴 틈: 칼이 오가는 사이가 아니고, 마주 달리는 중도 아닐 때
	var free: bool = _blow.is_empty() and not mv.name in Bout.TRICKS and (mv.name != "pass" or mv.t > float(mv.hit) + 0.25) and mv.t > 0.35
	_save["plot_t"] = float(_save.get("plot_t", 0.0)) + delta if bout.them.plot != "" else 0.0
	if free and wish != "":
		var id := wish
		wish = ""
		_open(id, 0)
	elif free and bout.them.plot != "" and float(_save.plot_t) > 1.3:
		_open(bout.them.plot, 1)
	elif mv.t >= float(mv.len) and _blow.is_empty():
		var nx: String = AFTER[mv.name]
		if mv.name == "pass" and _dice.randf() < 0.35:
			nx = "run"
		_open(nx, int(mv.x) if mv.name in ["bow", "lure", "horse"] else -1)
	if t > 0.8 and skip():
		_rush()


## 넘기기: 남은 판을 속으로 겨루고 바로 마지막 한 칼로
func _rush() -> void:
	battle.hud.ink_wipe(0.6)
	_finish(bout.play_out())


# ---------- 한 합 ----------
func _names(s, heavy: bool) -> String:
	var all := ["h1", "l3"] if heavy else ["l1", "l2", "l3"]
	return all[randi() % all.size()]


func _blow_tick(delta: float) -> void:
	if _blow.is_empty():
		if int(mv.i) < (mv.blows as Array).size() and mv.t >= float(mv.blows[mv.i]) - LEAD:
			_cast(float(mv.blows[mv.i]) - mv.t)
			mv.i = int(mv.i) + 1
		return
	_blow.left = float(_blow.left) - delta
	if _blow.clash > 0.0 and _blow.left <= _blow.clash:
		# 먼저 한 번 날이 맞부딪친다
		_blow.clash = -1.0
		_spark(0.5, 0.5)
		Game.sfx("clang", -4.0, randf_range(0.95, 1.2))
		battle.cam_hit(Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized(), 5.0)
	if _blow.left <= 0.0:
		_land()


## 한 합의 끝을 정하고, 그에 맞는 몸짓을 시작한다
func _cast(left: float) -> void:
	var r: Dictionary = bout.strike()
	var w := 0 if r.won else 1
	var a = sad[w]
	var b = sad[1 - w]
	var dw: int = r.dirs[w]
	var dl: int = r.dirs[1 - w]
	var clash := 0.0
	if r.end:
		a.swing(_names(a, true), left, 0.8)
		b.swing(_names(b, false), left - 0.16, 1.1)
		clash = 0.16
	elif dl == Bout.ATTACK and dw != Bout.ATTACK:
		# 막고 되친다
		b.swing(_names(b, false), left - 0.30, 1.0)
		a.block(left - 0.24)
		clash = 0.30
		_blow["riposte"] = true
	elif dl == Bout.ATTACK:
		b.swing(_names(b, false), left - 0.13, 1.0)
		a.swing(_names(a, r.size > 0.2), left, 0.95)
		clash = 0.13
	else:
		b.block(left + 0.1)
		a.swing(_names(a, r.size > 0.2), left, 0.95)
	_blow = {"left": left, "w": w, "end": r.end, "size": r.size, "dirs": r.dirs, "edge": r.edge, "clash": clash, "guarded": dl != Bout.ATTACK, "riposte": dl == Bout.ATTACK and dw != Bout.ATTACK, "swung": false}


func _spark(k: float, y := 0.0) -> void:
	var at: Vector3 = (sad[0].chest() as Vector3).lerp(sad[1].chest(), k) + Vector3(0, 0.1 + y * 0.2, 0)
	battle.fx.splash(at, Vector3.UP, false)
	battle.fx.splash(at, Vector3(randf_range(-1, 1), 0.3, randf_range(-1, 1)), false)


func _land() -> void:
	var b := _blow
	_blow = {}
	var a = sad[b.w]
	var l = sad[1 - int(b.w)]
	mv.lost = 1 - int(b.w)
	_save["gauge"] = bout.gauge
	log.gaps.append([mv.name, snappedf((l.at - a.at).length(), 0.1)])
	var way: Vector2 = (l.at - a.at).normalized()
	if b.end:
		_finish(b.w == 0)
		return
	var big: bool = b.size > 0.2
	battle.cam_hit(way, 9.0 if big else 5.0, 2.0 if big else 0.0)
	Game.add_shake(0.42 if big else 0.22)
	if b.guarded:
		# 막은 칼 위로 밀어붙였다
		_spark(0.72)
		Game.sfx("clang", 0.0 if big else -4.0, 0.9)
		l.flinch(0.18, 0.5)
	else:
		battle.fx.splash(l.chest(), Vector3(way.x, 0.4, way.y), true, big)
		Game.sfx("hit_heavy" if big else "hit", -1.0)
		Game.sfx("swing", -6.0)
		l.flinch(0.34 if big else 0.24, 1.0)
		if big and mv.name == "pass":
			l.stumble()
	if mv.name == "pass":
		Game.slowmo(0.30, 0.45)
		battle.fx.dust(battle.gpos(mv.m, 0.0), 2.6, 12, 1.3)
	battle.stop(0.045, [us(), foe], PackedInt32Array(), big)
	_hurrah(b.w, 0.22 if big else 0.10)
	if big:
		Game.sfx("roar", -11.0, 1.1)


# ---------- 꾀 ----------
func _when(s: float, delta: float) -> bool:
	return mv.t >= s and mv.t - delta < s


func _when_t(s: float, delta: float) -> bool:
	return t >= s and t - delta < s


func _script(delta: float) -> void:
	var x: int = mv.x
	var a = sad[x]
	var b = sad[1 - x]
	match mv.name:
		"part":
			if _when(1.6, delta):
				_hurrah(0, 0.2)
				_hurrah(1, 0.2)
				Game.sfx("roar", -9.0)
		"bow":
			if _when(0.1, delta):
				a.quiet = 1.2
				_say_hint("%s 말머리를 돌려 달아난다" % World.i_ga(side_name(x)), x == 0)
			if _when(1.35, delta):
				a.draw_bow()
			if _when(2.12, delta):
				var r: Dictionary = bout.play("bow", x == 0)
				var from: Vector3 = a.loose()
				Game.sfx("bow", 2.0)
				Game.slowmo(0.35, 0.5)
				_shoot(from, b, r)
				mv.len = 3.35
		"horse":
			if mv.set and _when(float(mv.hit) - 0.55, delta):
				a.swing("l3", 0.55, 0.85)
				_say_hint("%s 말을 노린다" % World.i_ga(side_name(x)), x == 0)
			if mv.set and _when(mv.hit, delta):
				var r: Dictionary = bout.play("horse", x == 0)
				var low: Vector3 = battle.gpos(b.at, 1.0)
				if r.ok:
					battle.fx.splash(low, Vector3.UP, true, true)
					battle.fx.dust(battle.gpos(b.at, 0.0), 2.4, 14, 1.4)
					b.stumble(0.75)
					b.flinch(0.6, 1.2)
					Game.sfx("hit_heavy", 1.0, 0.8)
				else:
					_spark(0.7)
					b.swing("l2", 0.02, 1.0)
					Game.sfx("clang", 0.0, 0.9)
					a.flinch(0.4)
				_result(r)
		"taunt":
			if _when(1.25, delta):
				speak(sad_id(x), side_name(x), MOCK.get(sad_id(x), MOCK[""]), 2.0)
				Game.sfx("officer_shout", -2.0)
				a.raise(true)
			if _when(2.55, delta):
				a.raise(false)
				var r: Dictionary = bout.play("taunt", x == 0)
				if r.ok:
					b.rear()
					Game.sfx("officer_shout", 1.0, 0.8)
				_result(r)
		"lure":
			if _when(0.1, delta):
				a.quiet = 1.8
				_say_hint("%s 제 군사 쪽으로 달아난다" % World.i_ga(side_name(x)), x == 0)
			if _when(1.45, delta):
				var r: Dictionary = bout.play("lure", x == 0)
				mv["res"] = r
				if not r.ok:
					mv["halt"] = true
					mv["stop"] = b.at + b.dir() * 2.2
					b.rear()
				_volley(x, b, r.ok)
			if _when(2.05, delta):
				var r2: Dictionary = mv.res
				if r2.ok:
					b.flinch(0.7, 1.4)
					b.rear()
					battle.fx.splash(b.chest(), Vector3.UP, true, true)
					Game.sfx("hit_heavy", 0.0)
					Game.add_shake(0.5)
				_result(r2)


## 화살 하나. 맞으면 몸에 박히고, 쳐 내면 튕겨 나간다
func _shoot(from: Vector3, b, r: Dictionary) -> void:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.045, 0.045, 0.95)
	m.mesh = bm
	m.material_override = battle.fx.bolt_mat(0.475)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.extra_cull_margin = 30.0
	add_child(m)
	var sec := clampf(from.distance_to(b.chest()) / 34.0, 0.12, 0.4)
	_bolts.append({"m": m, "from": from, "to": b, "t": 0.0, "sec": sec, "r": r, "v": Vector3.INF})
	if not r.ok:
		b.swing("l1", sec, 1.2)


func _bolt_tick(delta: float) -> void:
	for q in _bolts.duplicate():
		q.t = float(q.t) + delta
		var m: MeshInstance3D = q.m
		if not (q.v as Vector3).is_finite():
			var k := clampf(float(q.t) / float(q.sec), 0.0, 1.0)
			var to: Vector3 = q.to.chest()
			var p: Vector3 = (q.from as Vector3).lerp(to, k)
			m.global_transform = Transform3D(Basis.looking_at((to - (q.from as Vector3)).normalized(), Vector3.UP), p)
			if k < 1.0:
				continue
			if q.r.ok:
				q.to.flinch(0.6, 1.3)
				battle.fx.splash(to, Vector3.UP, true, true)
				Game.sfx("hit_heavy", 0.0)
				Game.add_shake(0.45)
				var way := (to - (q.from as Vector3)).normalized()
				var was := m.global_transform
				was.origin = to - way * 0.18
				var pin: Node3D = q.to.doll._pin("DEF-spine.003", Vector3(0.10, 1.40, 0.10))
				m.reparent(pin, false)
				m.global_transform = was
				pin.set_meta("arrow", true)
				_save.get_or_add("pins", []).append(pin)
				_bolts.erase(q)
			else:
				Game.sfx("clang", 0.0, 1.35)
				battle.fx.splash(to, Vector3.UP, false)
				q.v = Vector3(randf_range(-4, 4), 6.0, randf_range(-4, 4))
				q.t = 0.0
			_result(q.r)
		else:
			q.v = (q.v as Vector3) + Vector3(0, -14.0 * delta, 0)
			m.global_position += (q.v as Vector3) * delta
			m.rotate_object_local(Vector3.RIGHT, 16.0 * delta)
			if float(q.t) > 0.9:
				m.queue_free()
				_bolts.erase(q)


## 매복: 달아난 이의 군사들 사이에서 쇠뇌가 쏟아진다
func _volley(x: int, b, ok: bool) -> void:
	var from := PackedVector2Array()
	var cr = battle.crowd
	var near := []
	for i in _to:
		if cr.team[i] == x and cr.state[i] == Crowd.S_IDLE:
			near.append([(cr.pos[i] as Vector2).distance_squared_to(mv.edge), i])
	near.sort_custom(func(p, q): return p[0] < q[0])
	for e in near.slice(0, 16):
		from.append(cr.pos[e[1]])
	if from.is_empty():
		from.append(mv.edge)
	var goal: Vector2 = b.at + b.dir() * (b.v * 0.55 if ok else 5.5)
	battle.fx.volley(from, goal, 1.3, 0.55, battle.ground_y, false, 0.0, 0.3)
	Game.sfx("arrows", 0.0)


const RESULT := {
	"bow": ["맞혔다!", "%s 어깨에 살을 맞았다", "빗나갔다", "%s 살을 쳐 냈다"],
	"horse": ["말이 휘청인다!", "%s 말이 다쳤다", "막혔다", "%s 말을 돌려 막았다"],
	"taunt": ["성이 났다!", "%s 앞뒤 없이 달려든다", "넘어가지 않는다", "%s 코웃음을 친다"],
	"lure": ["매복이다!", "%s 쇠뇌에 다쳤다", "알아챘다", "%s 말을 세웠다"],
}


## 꾀의 끝을 큰 붓글씨로 알린다. 무력이 깎였으면 그 까닭과 함께
func _result(r: Dictionary) -> void:
	_save["gauge"] = bout.gauge
	log.tricks += 1
	var hit: Dictionary = bout.them if r.mine else bout.us
	var s: Array = RESULT[r.id]
	var good: bool = r.ok == r.mine
	var title: String = s[0] if r.ok else s[2]
	var sub: String = (s[1] if r.ok else s[3]) % World.i_ga(side_name(1 if r.mine else 0))
	if not r.mine:
		title = {"bow": "맞았다!", "horse": "말이 휘청인다!", "taunt": "분이 치민다!", "lure": "매복이다!"}[r.id] if r.ok else {"bow": "쳐 냈다!", "horse": "막아 냈다!", "taunt": "넘어가지 않았다", "lure": "알아챘다!"}[r.id]
	if r.ok and r.lost > 0.0:
		sub += " — 무력 %d → %d" % [roundi(hit.might + r.lost), roundi(hit.might)]
	elif r.ok and r.id == "taunt":
		sub += " — 막고 되받아라" if r.mine else " — 몰아치면 빈틈이 생긴다"
	battle.hud.banners.clear()
	battle.hud.banner(title, sub, good, 2.2)
	_hurrah(0 if good else 1, 0.4)
	Game.sfx("roar", -6.0)


func _say_hint(s: String, red: bool) -> void:
	_hint = {"text": s, "red": red, "t": 0.0}


# ---------- 마지막 한 칼 ----------
func _finish(w: bool) -> void:
	win = w
	step = "last"
	t = 0.0
	_blow = {}
	wish = ""
	_save["gauge"] = 1.0 if w else -1.0
	cry = {"t": 0.0, "text": "%s 對 %s" % [our_name(), foe_name()], "sub": ""}
	for q in _bolts:
		q.m.queue_free()
	_bolts = []
	var a = sad[0 if win else 1]
	var b = sad[1 if win else 0]
	var way: Vector2 = (b.at - a.at)
	way = way.normalized() if way.length() > 0.1 else _right(a.dir())
	_save["way"] = way
	_save["pa"] = a.at
	_save["pb"] = b.at
	_save["da"] = a.dir()
	_save["va"] = maxf(a.v, 6.0)
	Game.slowmo(0.16, 1.15)
	Game.sfx("gong", 0.0, 0.8)
	Game.sfx("hit_heavy", 2.0, 0.8)
	Game.sfx("swing_heavy", 0.0, 0.7)
	Game.add_shake(1.0)
	battle.fx.splash(b.chest(), Vector3(way.x, 0.5, way.y), true, true)
	battle.fx.ring(battle.gpos(b.at, 0.0), 3.4, win, 0.5)
	b.doll.vigor.bump(-2.0)
	if win and battle.foe_id == "xiangyu":
		b.flinch(1.0, 1.5)          # 항우는 말에서 떨어지지 않는다: 말머리를 돌린다
		b.stumble(0.8)
	else:
		b.unseat(way + a.dir() * 0.4)


func _last(delta: float) -> void:
	var a = sad[0 if win else 1]
	var b = sad[1 if win else 0]
	var da: Vector2 = _save.da
	# 이긴 쪽은 달리던 대로 지나가 크게 돌아서고, 쓰러진 이를 보며 앞발을 들고 무기를 치켜든다
	var u := t
	var run: Vector2 = (_save.pa as Vector2) + da * 8.5
	run = _c + (run - _c).limit_length(_r - 4.5)
	var fallen: Vector2 = b.at
	if not b.mounted and b._fly.has("pivot"):
		fallen = Vector2(b._fly.pivot.x, b._fly.pivot.z)
	var back := fallen + (run - fallen).normalized() * 5.2
	var goal: Vector2 = _curve(_save.pa, da * float(_save.va), run, _right(da) * 5.0, 1.0, u) if u < 1.0 else (run.lerp(back, smoothstep(1.0, 2.0, u)) if not b.mounted else run)
	var gv: Vector2 = (goal - (_save.get("goal_was", goal) as Vector2)) / maxf(delta, 0.0001)
	_save["goal_was"] = goal
	var see := fallen - (a.at as Vector2)
	a.ride(goal, gv, 3.5, delta, atan2(see.x, see.y))
	a.foe = fallen
	if t >= 1.75 and t - delta < 1.75:
		a.rear()
		a.raise(true)
		Game.sfx("roar", 1.0 if win else -4.0)
		_hurrah(0 if win else 1, 0.85)
	if b.mounted:
		# 항우: 제 군사 쪽으로 말을 몰아 물러난다
		var home := _c + _a * (_r - 3.5)
		b.ride(home, (home - (b.at as Vector2)).normalized() * 7.0, 0.8, delta)
		b.eye = 0.3
	if t >= 1.0 and t - delta < 1.0:
		cry["sub"] = _verdict()
		if win and proxy == null and fate() in ["caught", "fell"]:
			battle.say(battle.hero_id, "b_felled", 6, 0.3)
	if t >= LAST - 0.38 and t - delta < LAST - 0.38 or t > 1.7 and skip() and t < LAST - 0.38:
		t = maxf(t, LAST - 0.38)
		battle.hud.ink_wipe(0.8)
	if t >= LAST:
		_settle()


# ---------- 끝 ----------
## 이긴 뒤 적장이 어찌 되는가: 왕과 의리가 굳은 사람은 달아난다(원전에서 더 살아 할 일이 있다). 그 밖에는 사로잡는다
func fate() -> String:
	if battle.cfg.has("trial"):
		return "yield"
	if battle.foe_id == "xiangyu":
		return "back"
	var c := World.sample_char(battle.foe_id)
	if c.is_empty():
		return "fell"
	if battle.cfg.get("them_lord", false) or World.steadfast(c):
		return "fled"
	return "caught"


func _verdict() -> String:
	if not win:
		return "%s 말에서 떨어졌다" % World.i_ga(our_name())
	match fate():
		"yield":
			return "%s 창을 내려놓는다" % World.i_ga(foe_name())
		"back":
			return "항우가 말머리를 돌린다"
		"fled":
			return "%s 말을 버리고 달아났다" % World.i_ga(foe_name())
		"fell":
			return "%s 말에서 떨어졌다" % World.i_ga(foe_name())
	return "%s 사로잡았다" % World.eul(foe_name())


func _settle() -> void:
	if battle.cfg.has("trial"):
		battle.end_trial(win)          # 화면은 먹으로 덮인 채 지도로 넘어간다
		return
	on = false
	step = ""
	var h = battle.hero
	for s in sad:
		s.free_rider()
		s.queue_free()
	sad = []
	for p in _save.get("pins", []):
		if is_instance_valid(p):
			p.get_parent().queue_free()          # 몸에 박힌 화살
	for i in _cheers:
		if battle.crowd.state[i] == Crowd.S_ATTACK:
			battle.crowd.state[i] = Crowd.S_IDLE
			battle.crowd.st_t[i] = 0.0
	_cheers = {}
	h.momentum = _save.momentum
	h.control = true
	h.state = "idle"
	h.act = {}
	h.spin = 0.0
	h.vel = Vector2.ZERO
	battle.cine_cam = false
	battle.lens(0.0)
	battle.cam_yaw = _save.yaw
	battle.officer = null
	foe.queue_free()
	foe = null
	Game.music("battle", -8.0)
	var army = war.army
	war.stats["duel"] = 1 if win else -1
	if war.siege != null:
		war.siege.on_duel(win)
	if win:
		battle.result_duel = {"id": battle.foe_id, "fate": fate()}
		army.add_tide(18.0)
		for u in army.alive_units(1):
			army.shock(u, 24.0, 50.0, "일기토")
		for u in army.alive_units(0):
			army.cheer(u, 12.0)
		h.momentum = 100.0
		battle.hud.banner("적군이 얼어붙었다", "대장을 잃었다 — 지금 몰아쳐라", true, 2.6)
		if war.king != null:
			war.king.came = true
			war.king.gone = true
			war.king.reeled = war.king.need
			war.stats["king"] = war.king.reeled
	else:
		army.add_tide(-15.0)
		for u in army.alive_units(0):
			army.shock(u, 15.0, 20.0, "일기토에 짐")
		battle.hud.banner("%s 밀렸다" % World.i_ga(our_name()), "군사들의 어깨가 처진다", false, 2.6)
		if proxy == null:
			h.hp = minf(h.hp, h.max_hp * 0.4)
			h.inv_t = 2.0
	var home: bool = war.siege != null and war.siege.mine          # 지키던 성이면 벽 위로 돌아온다
	h.position = battle.gpos(battle.clamp_hero(_c - _a * minf(10.0, _r - 3.0) if proxy == null and not home else _save.spot), 0.0)
	h.yaw = atan2(_a.x, _a.y)
	if home:
		h.yaw = 0.0
		for k in battle.allies.size():
			battle.allies[k].place(_save.mates[k], 0.0)
	elif proxy != null:
		proxy.place(battle.clamp_hero(_c - _a.rotated(-0.5) * (_r - 3.0)), atan2(_a.x, _a.y))
	if proxy != null and not win:
		proxy.hp = 0.0
		proxy.state = "down"
		proxy.t = 0.0
		proxy.downs += 1
	battle.cam_focus = h.position + Vector3(0, 1.6, 0)
	battle._cine_snap = true
	proxy = null


# ---------- 카메라 ----------
## 마당마다 어디서 볼지(방향 · 거리 · 높이 · 겨냥)를 정하고 그 값을 부드럽게 따라간다. 자리는 늘 두 사람을 따라 움직이니 말이 달려도 뒤처지지 않는다
var _cy := 0.0
var _cd := 15.0
var _ch := 4.0
var _lo := Vector2.ZERO                # 두 사람의 가운데에서 비켜 겨누는 만큼
var _lh := 1.5
var _cut := true                       # 다음 순간 바로 옮긴다


## 떨어지는 이를 볼 자리의 방향: 두 말이 달려 나가는 쪽과 이긴 이의 등 뒤를 비키고, 되도록 옆에서, 둘러선 군사들 안에서
func _clear_side(fall: Vector2, way: Vector2, da: Vector2, db: Vector2) -> float:
	var best := 1e9
	var out := 0.0
	for k in 16:
		var o := Vector2.RIGHT.rotated(k * TAU / 16.0)
		var bad := 1.4 * maxf(0.0, o.dot(da)) + 1.6 * maxf(0.0, o.dot(db)) + 0.5 * absf(o.dot(way)) + 0.9 * maxf(0.0, -o.dot(way))
		bad += 0.5 * maxf(0.0, (fall + o * 5.2).distance_to(_c) - (_r - 1.6))
		if bad < best:
			best = bad
			out = atan2(o.x, o.y)
	return out


func _camera(delta: float) -> void:
	var p: Vector2 = sad[0].at
	var q: Vector2 = sad[1].at
	var mid := (p + q) * 0.5
	var sep := p.distance_to(q)
	var yaw := _cy
	var dist := 7.0
	var hi := 2.0
	var look := mid
	var lh := 1.5
	var rate := 3.6
	var name := String(mv.get("name", ""))
	var u := float(mv.get("t", 0.0))
	var x := int(mv.get("x", 0))
	var wide := (sep * 0.5 + 2.2) / 0.98
	match step:
		"ring":
			# 둥글게 물러난 군사들 위에서, 마주 선 두 사람을 한눈에
			_cut = true
			var n := _right(_a)
			yaw = atan2(n.x, n.y) + 0.24 - 0.08 * t
			dist = wide + 3.0 - 0.6 * t
			hi = 4.6 - 0.8 * t
			look = _c
			lh = 1.7
			rate = 30.0
		"fight":
			match name:
				"pass":
					# 우리 장수의 등 뒤 오른쪽: 적장이 마주 달려와 오른쪽을 스친다
					var a: Vector2 = mv.a
					var o := -a * 0.88 + _right(a) * 0.50
					yaw = atan2(o.x, o.y)
					look = (p + a * 2.6).lerp(mv.m, smoothstep(0.55, 1.0, u / float(mv.hit)))
					dist = lerpf(6.6, 5.7, clampf(u / float(mv.hit), 0.0, 1.0))
					hi = 2.35
					lh = 1.75
					rate = 7.0
				"whirl":
					yaw = _cy + 0.30 * delta * 3.6
					dist = maxf(6.2, wide)
					hi = 2.3
					rate = 3.6
				"run", "horse":
					var e: Vector2 = (mid - _c).normalized() if mid.distance_to(_c) > 0.5 else sad[x].dir()
					var o := _right(e) * float(mv.way) * 0.86 - e * 0.52
					yaw = atan2(o.x, o.y)
					dist = maxf(6.0 if name == "run" else 5.4, wide * 1.05)
					hi = 2.0 if name == "run" else 1.35
					lh = 1.75 if name == "run" or not mv.set or u < float(mv.hit) - 0.1 else 2.2
					rate = 4.2
				"bow":
					var a = sad[x]
					var b = sad[1 - x]
					var e: Vector2 = ((a.at as Vector2) - _c).normalized()
					var o := _right(e) * float(mv.way) * 0.94 - e * 0.36
					yaw = atan2(o.x, o.y)
					look = (a.at as Vector2).lerp(b.at, 0.16 if u < 2.12 else 0.55)
					dist = 5.4 if u < 2.12 else 6.4
					hi = 1.9
					lh = 1.8 if u < 2.12 else 2.3
					rate = 4.6
				"part":
					# 벌어지는 동안은 옆에서, 말머리를 돌리면 우리 장수의 등 뒤로
					var ax: Vector2 = ((mv.p1[1] as Vector2) - (mv.p1[0] as Vector2)).normalized()
					var n := _right(ax)
					var o := (n if n.dot(Vector2(sin(_cy), cos(_cy))) >= 0.0 else -n) if u < 1.15 else -ax * 0.88 + n * 0.50
					yaw = atan2(o.x, o.y)
					look = mid if u < 1.15 else p + ax * 2.6
					dist = maxf(6.5, wide) if u < 1.15 else 6.6
					hi = 2.6
					lh = 1.7
					rate = 3.4
					_cd = maxf(_cd, wide) if u < 1.15 else _cd          # 벌어지는 두 사람을 놓치지 않게
					if _when(1.15, delta):
						_cut = true
				"taunt":
					# 욕하는 이의 얼굴 → 성난 이의 말
					var ax: Vector2 = ((sad[1].at as Vector2) - (sad[0].at as Vector2)).normalized()
					if u < 1.15:
						var n := _right(ax)
						yaw = atan2(n.x, n.y)
						dist = maxf(6.5, wide)
						hi = 2.8
						rate = 3.0
					else:
						var i := x if u < 2.45 else 1 - x
						var to: Vector2 = ((sad[1 - i].at as Vector2) - (sad[i].at as Vector2)).normalized()
						var o := to.rotated(0.62 if i == 0 else -0.62)
						yaw = atan2(o.x, o.y)
						look = sad[i].at
						dist = 4.6 if u < 2.45 else 6.4
						hi = 1.7
						lh = 2.0 if u < 2.45 else 2.5
						if _when(1.15, delta) or _when(2.45, delta):
							_cut = true
				"lure":
					var a = sad[x]
					var b = sad[1 - x]
					var way: Vector2 = a.dir()
					var o := way * 0.9 + _right(way) * 0.45 * (1.0 if _right(way).dot(_c - (a.at as Vector2)) > 0.0 else -1.0)
					if u < 1.4:
						yaw = atan2(o.x, o.y)
						look = (a.at as Vector2).lerp(b.at, 0.3)
						dist = 6.4
						hi = 2.0
						rate = 4.0
					else:
						# 살이 쏟아지는 쪽을 옆에서
						var f: Vector2 = ((b.at as Vector2) - (mv.edge as Vector2)).normalized()
						var n := _right(f) * (1.0 if _right(f).dot(_c - (b.at as Vector2)) >= 0.0 else -1.0)
						yaw = atan2(n.x + f.x * 0.35, n.y + f.y * 0.35)
						look = b.at
						dist = 7.0
						hi = 2.2
						lh = 2.4
						rate = 5.0
						if _when(1.4, delta):
							_cut = true
		"last":
			var a = sad[0 if win else 1]
			var b = sad[1 if win else 0]
			var fall: Vector2 = b.at
			if not b.mounted:
				fall = Vector2(b.who.position.x, b.who.position.z) if not b._fly.has("pivot") else Vector2(b._fly.pivot.x, b._fly.pivot.z)
			if t < (1.0 if b.mounted else 1.3):
				# 떨어지는 몸을 낮은 옆자리에서
				if not _save.has("side"):
					_save["side"] = _clear_side(fall, _save.way, _save.da, b.dir())
				yaw = _save.side
				look = fall.lerp(a.at, 0.10)
				dist = 5.2
				hi = 1.15
				lh = 1.25
				rate = 6.0
			elif b.mounted:
				# 말머리를 돌려 가는 항우를, 이긴 사람의 등 뒤에서
				var o: Vector2 = ((a.at as Vector2) - fall).normalized().rotated(0.5)
				yaw = atan2(o.x, o.y)
				look = (a.at as Vector2).lerp(fall, 0.30)
				dist = 6.6
				hi = 2.1
				lh = 2.2
				rate = 4.0
				_cut = _cut or _when_t(1.0, delta)
			else:
				# 쓰러진 이의 곁에서 올려다본, 이긴 사람. 둘러선 군사들 안에 설 수 있는 쪽을 처음에 고른다
				look = fall.lerp(a.at, 0.52)
				dist = maxf(5.4, fall.distance_to(a.at) * 0.5 + 3.6)
				var ax: Vector2 = (fall - (a.at as Vector2)).normalized()
				if not _save.has("turn"):
					var best := 1e9
					for w in [1.2, -1.2, 1.6, -1.6, 0.8, -0.8]:
						var over := maxf(0.0, (look + ax.rotated(w) * dist).distance_to(_c) - (_r - 1.6))
						if over < best - 0.05:
							best = over
							_save["turn"] = w
				var o := ax.rotated(_save.turn)
				yaw = atan2(o.x, o.y)
				hi = 0.95
				lh = 1.9
				rate = 2.6
	if _cut:
		_cy = yaw
		_cd = dist
		_ch = hi
		_lo = look - mid
		_lh = lh
		_cut = false
	else:
		var k := 1.0 - exp(-rate * delta)
		_cy = lerp_angle(_cy, yaw, k)
		_cd = lerpf(_cd, dist, k)
		_ch = lerpf(_ch, hi, k)
		_lo = _lo.lerp(look - mid, k)
		_lh = lerpf(_lh, lh, k)
	var at := mid + _lo
	var pos := at + Vector2(sin(_cy), cos(_cy)) * _cd
	if step != "ring":
		pos = _c + (pos - _c).limit_length(_r - 1.4)          # 둘러선 군사들 안에서
		for s in sad:
			# 말이 화면을 가리지 않게 비켜선다
			var d: Vector2 = pos - (s.at if s.mounted else s._horse_at)
			if d.length() < 3.1:
				pos += d.normalized() * (3.1 - d.length()) if d.length() > 0.05 else Vector2.ZERO
	battle.cine_pos = battle.gpos(pos, _ch)
	battle.cine_look = battle.gpos(at, _lh)
	battle._cine_snap = true
	# 둘러선 군사는 흐리게, 두 사람만 또렷하게
	var far := maxf(pos.distance_to(p), pos.distance_to(q)) + 3.0
	battle.lens(0.0 if step == "ring" or far > 15.0 else far)


# ---------- 화면(hud.gd의 _draw_hud가 부른다) ----------
const GOOD := Color("#2c5e50")
const BAD := Color("#a31f12")


func draw(hud, S: Vector2) -> void:
	var ink := Game.INK
	var cv = hud.canvas
	var into := clampf(t / 0.4, 0.0, 1.0) if step == "ring" else 1.0
	var w := 1040.0
	var x := S.x * 0.5 - w * 0.5
	hud._panel(Rect2(x, 26, w, 116), into)
	hud._t(Vector2(x, 66), "일기토", 34, Color(Game.HAN, into), Game.font_brush, HORIZONTAL_ALIGNMENT_CENTER, w)
	for i in 2:
		var s: Dictionary = bout.us if i == 0 else bout.them
		var col: Color = (battle.our_color() if i == 0 else battle.enemy_color()).darkened(0.12)
		var left := i == 0
		_stamp(hud, Vector2(S.x * 0.5 - 106.0 if left else S.x * 0.5 + 62.0, 34), 44.0, s, left, into)
		# 이름과 무력(다치거나 지쳐 깎이면 지금 것을 붉게)
		var nx := x + 22.0 if left else x + w - 22.0
		var nw := Game.font_bold.get_string_size(s.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
		hud._t(Vector2(nx if left else nx - nw, 66), s.name, 32, Color(col if left else ink, into), Game.font_bold)
		var cutdown: bool = roundi(s.might) < roundi(s.base)
		var txt := "무력 %d" % roundi(s.base)
		var now := "→ %d" % roundi(s.might)
		var tw := Game.font_bold.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var mw := Game.font_bold.get_string_size(now, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var full := tw + (8.0 + mw if cutdown else 0.0)
		var px := nx + nw + 16.0 if left else nx - nw - 16.0 - full
		hud._t(Vector2(px, 65), txt, 22, Color(Game.INK3 if cutdown else ink, into), Game.font_bold)
		if cutdown:
			hud._t(Vector2(px + tw + 8.0, 66), now, 24, Color(BAD, into), Game.font_bold)
		# 숨: 몰아치면 줄고 막으면 는다
		var bw := 330.0
		var bx := x + 22.0 if left else x + w - 22.0 - bw
		var out: bool = Bout.winded(s)
		hud._t(Vector2(bx if left else bx + bw - 22.0, 129), "숨", 20, Color(BAD if out else ink, into), Game.font_bold)
		var br := Rect2(bx + (30.0 if left else 0.0), 115, bw - 30.0, 13)
		cv.draw_rect(br, Color(0.27, 0.25, 0.24, 0.55 * into))
		var fill := br.size.x * float(s.breath)
		var bc := BAD if out else GOOD.lightened(0.12)
		if out:
			bc = bc.lightened(0.25 * (0.5 + 0.5 * sin(log.sec * 9.0)))
		cv.draw_rect(Rect2(br.position + Vector2(0.0 if left else br.size.x - fill, 0), Vector2(fill, br.size.y)), Color(bc, into))
		cv.draw_rect(br, Color(ink, 0.8 * into), false, 1.5)
	# 기세의 저울
	var r := Rect2(x + 22, 82, w - 44, 24)
	cv.draw_rect(r, Color(battle.enemy_color().darkened(0.35), into))
	cv.draw_rect(Rect2(r.position, Vector2(r.size.x * (gauge + 1.0) * 0.5, r.size.y)), Color(battle.our_color(), into))
	cv.draw_rect(Rect2(r.position.x + r.size.x * 0.5 - 1.5, r.position.y - 5, 3, r.size.y + 10), Color(Game.PAPER, into))
	var gx := r.position.x + r.size.x * (gauge + 1.0) * 0.5
	cv.draw_rect(Rect2(gx - 3, r.position.y - 3, 6, r.size.y + 6), Color(Game.PAPER, into))
	cv.draw_rect(r, Color(ink, into), false, 2.0)
	if step == "last":
		var a := clampf(float(cry.t) / 0.15, 0.0, 1.0)
		hud._brush(Vector2(0, S.y * 0.32), cry.text, 120, Color(Game.HAN if win else ink, a), HORIZONTAL_ALIGNMENT_CENTER, S.x, 16)
		if cry.sub != "":
			hud._swash(Vector2(S.x * 0.5, S.y * 0.32 + 66.0), 760.0, 66.0, 1.0, (t - 1.0) / 0.3)
			hud._t(Vector2(0, S.y * 0.32 + 78.0), cry.sub, 36, ink, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, S.x, 8)
		return
	hud._t(Vector2(x, 131), "이길 몫 %d%%" % clampi(roundi(100.0 * bout.chance()), 1, 99), 24, Color(ink, into), Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, w)
	if step == "fight" and hud.banners.is_empty():
		_plates(hud, S)
	_buttons(hud, S, into)


## 방향을 새긴 도장과 그 이름: 공격은 붉게, 방어는 옥빛, 꾀는 먹빛
func _stamp(hud, at: Vector2, size: float, s: Dictionary, left: bool, a: float) -> void:
	var c := _hue(s)
	hud.canvas.draw_rect(Rect2(at, Vector2(size, size)), Color(c, a))
	hud.canvas.draw_rect(Rect2(at + Vector2(3, 3), Vector2(size - 6, size - 6)), Color(Game.PAPER, 0.85 * a), false, 1.5)
	hud._brush(at + Vector2(0, size * 0.80), _glyph(s), int(size * 0.76), Color(Game.PAPER, a), HORIZONTAL_ALIGNMENT_CENTER, size)
	var word: String = "성남" if s.rage > 0 else Bout.WORD[Bout.TRICK if _sly(s) else int(s.dir)]
	hud._t(at + Vector2(-88.0 if left else size + 8.0, 32), word, 24, Color(c, a), Game.font_bold, HORIZONTAL_ALIGNMENT_RIGHT if left else HORIZONTAL_ALIGNMENT_LEFT, 80.0)


## 지금 꾀를 부리고 있거나 부리려 한다
func _sly(s: Dictionary) -> bool:
	return s.plot != "" or s.dir == Bout.TRICK or s == bout.us and wish != "" or mv.get("name", "") in Bout.TRICKS and int(mv.x) == (0 if s == bout.us else 1)


func _hue(s: Dictionary) -> Color:
	if _sly(s):
		return Color("#3a3350")
	return BAD if s.dir == Bout.ATTACK else GOOD


func _glyph(s: Dictionary) -> String:
	if s.rage > 0:
		return "怒"
	return Bout.GLYPH[Bout.TRICK if _sly(s) else int(s.dir)]


## 말 위의 두 사람 머리 위: 이름과 방향, 둥근 획은 남은 숨
func _plates(hud, _S: Vector2) -> void:
	var at := []
	for i in 2:
		var head: Vector3 = sad[i].doll.global_transform * Vector3(0, 2.05, 0)
		if battle.cam.is_position_behind(head):
			return
		at.append(battle.cam.unproject_position(head) + Vector2(0, -34))
	var dx: float = at[1].x - at[0].x
	if absf(dx) < 150.0 and absf(at[1].y - at[0].y) < 70.0:
		var m := (150.0 - absf(dx)) * 0.5 * (1.0 if dx >= 0.0 else -1.0)
		at[0].x -= m
		at[1].x += m
	for i in 2:
		var s: Dictionary = bout.us if i == 0 else bout.them
		var c := _hue(s)
		var o: Vector2 = at[i]
		o.y = maxf(o.y, 214.0)
		hud.canvas.draw_circle(o, 25.0, Color(Game.INK, 0.78))
		hud.canvas.draw_circle(o, 20.0, c)
		hud._brush(o + Vector2(-20, 11), _glyph(s), 30, Game.PAPER, HORIZONTAL_ALIGNMENT_CENTER, 40.0)
		hud.canvas.draw_arc(o, 25.0, -PI * 0.5, -PI * 0.5 + TAU * float(s.breath), 40, Color("#e0644e") if Bout.winded(s) else Color("#8fd0b4"), 5.0, true)
		hud._t(o + Vector2(-100, -32), s.name, 22, battle.our_color().darkened(0.1) if i == 0 else Game.INK, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, 200.0, 7)


## 지금 무엇을 하면 좋은지 한 줄로
func advice() -> Array:
	if float(_hint.t) < 1.9:
		return [_hint.text, Game.INK]
	if mv.get("name", "") in Bout.TRICKS:
		return ["", Game.INK]
	if bout.us.rage > 0:
		return ["분이 치밀었다 — 몰아치면 빈틈이다, 막아라", BAD]
	if bout.them.plot != "" and bout.us.dir != Bout.ATTACK:
		return ["적장이 꾀를 부리려 한다 — 몰아쳐서 틈을 주지 마라", BAD]
	if bout.them.rage > 0:
		return ["적장이 성나 앞뒤를 가리지 않는다 — 막고 되받아라", GOOD]
	if Bout.winded(bout.us) and bout.us.dir == Bout.ATTACK:
		return ["숨이 차다 — 막으며 숨을 골라라", BAD]
	if Bout.winded(bout.them) and float(bout.us.breath) > 0.45 and bout.us.dir != Bout.ATTACK:
		return ["적장의 숨이 찼다 — 지금 몰아쳐라!", BAD]
	if bout.us.dir == Bout.GUARD and float(bout.us.breath) > 0.85:
		return ["숨을 다 골랐다 — 몰아칠 때다", GOOD]
	return ["", Game.INK]


## 아래의 단추 셋: 공격 · 방어 · 꾀. 고른 방향은 붉은 테두리
func _buttons(hud, S: Vector2, into: float) -> void:
	var cv = hud.canvas
	var ink := Game.INK
	var c: Dictionary = bout.best(bout.us, bout.them)
	var none: bool = c.is_empty() or bout.us.left <= 0
	var rows := [
		[Game.button_name("light"), "공격", "크게 몰아친다 · 숨이 찬다", bout.us.dir == Bout.ATTACK],
		[Game.button_name("guard"), "방어", "막으며 숨을 고른다", bout.us.dir == Bout.GUARD],
		[Game.button_name("heavy"), "꾀", "틈을 보고 있다" if wish != "" else ("남은 꾀가 없다" if none else c.name), wish != ""],
	]
	var widths := [330.0, 300.0, 430.0]
	var gap := 14.0
	var x: float = (S.x - widths[0] - widths[1] - widths[2] - gap * 2.0) * 0.5
	var y := S.y - 106.0
	var adv := advice()
	if adv[0] != "" and step == "fight":
		var aw := Game.font_bold.get_string_size(adv[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 90.0
		hud._swash(Vector2(S.x * 0.5, y - 36.0), aw, 50.0, 1.0, 1.0)
		hud._t(Vector2(0, y - 26.0), adv[0], 28, adv[1], Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, S.x, 6)
	for i in 3:
		var e: Array = rows[i]
		var dead := i == 2 and none and wish == ""
		var r := Rect2(x, y, widths[i], 86.0)
		hud._panel(r, into)
		if e[3]:
			cv.draw_rect(r, Color([BAD, GOOD, Color("#3a3350")][i], 0.13 * into))
			cv.draw_rect(r.grow(1.0), Color([BAD, GOOD, Color("#3a3350")][i], into), false, 5.0)
		if _press[i] > 0.0:
			cv.draw_rect(r, Color(Game.PAPER, 0.75 * _press[i]))
		var key := String(e[0])
		var kw := maxf(46.0, Game.font_bold.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 20.0)
		cv.draw_rect(Rect2(x + 14, y + 13, kw, 38), Color(ink if not dead else Game.INK3, into))
		hud._t(Vector2(x + 14, y + 41), key, 24, Color(Game.PAPER, into), Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, kw)
		hud._t(Vector2(x + 26 + kw, y + 43), e[1], 30, Color(ink if not dead else Game.INK3, into), Game.font_bold)
		hud._fit(Vector2(x + 16, y + 74), e[2], 20, Color(ink if not dead else Game.INK3, into), widths[i] - 32.0)
		if i == 2 and not none:
			hud._t(Vector2(x, y + 43), "%d%%" % roundi(100.0 * float(c.odds)), 30, Color(BAD, into), Game.font_bold, HORIZONTAL_ALIGNMENT_RIGHT, widths[i] - 16.0)
			for k in 2:
				var o := Vector2(x + widths[i] - 108.0 - k * 22.0, y + 32.0)
				cv.draw_circle(o, 8.0, Color(ink, into))
				if k >= bout.us.left:
					cv.draw_circle(o, 5.5, Color(Game.PAPER, into))
		x += widths[i] + gap
	hud._panel(Rect2(S.x - 190.0, S.y - 62.0, 160.0, 40.0), into)
	hud._t(Vector2(S.x - 190.0, S.y - 35.0), "%s  넘기기" % Game.button_name("dodge"), 20, Color(ink, into), Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, 160.0)


## 싸움터 위의 안내: 적장이 부른다 / 이름을 부를 수 있다. 나설 사람마다 이길 몫을 보인다
func draw_ask(hud, S: Vector2) -> void:
	if ask.is_empty() and not can_call:
		return
	var key := Game.button_name("lock")
	var rows := []
	if not ask.is_empty():
		rows.append([key, "%s 나선다" % World.i_ga(battle.hero_name), true, _odds.get(-1, 0.5), our_side(null)])
		for k in battle.allies.size():
			var a = battle.allies[k]
			if can_go(a):
				rows.append([Game.button_name("ally_%d" % (k + 1)), "%s 나선다" % World.i_ga(a.title), false, _odds.get(k, 0.5), our_side(a)])
	else:
		rows.append([key, "%s의 이름을 부른다 (일기토)" % foe_name(), true])
	var w := 440.0 if ask.is_empty() else 520.0
	var rh := 46.0 if ask.is_empty() else 58.0
	var hgt := rh * rows.size() + (100.0 if not ask.is_empty() else 44.0)
	var x := S.x - w - 30.0
	var y := S.y * 0.5 - hgt * 0.5 + 60.0
	if ask.is_empty():
		x += (1.0 - minf(1.0, _call_t / 0.25)) * 60.0
	hud._panel(Rect2(x, y, w, hgt))
	hud._panel(Rect2(x, y, w, hgt))          # 뒤의 이름표가 비치지 않게 한 겹 더
	var yy := y + 8.0
	if ask.is_empty():
		# 뜬 뒤 다섯 숨 동안 붉은 테두리가 뛴다
		var beat := (0.5 + 0.5 * sin(_call_t * 7.0)) * clampf(6.0 - _call_t, 0.0, 1.0)
		hud.canvas.draw_rect(Rect2(x - 4, y - 4, w + 8, hgt + 8), Color(Game.HAN, 0.85 * beat), false, 4.0)
		hud._t(Vector2(x + 20, y + 76), "이기면 적 전군의 기세가 꺾인다", 20, BAD, Game.font_bold)
	else:
		var f := card(battle.foe_id)
		hud._t(Vector2(x + 18, yy + 32), "%s %s" % [World.i_ga(foe_name()), "나왔다" if ask.get("ours", false) else "부른다"], 28, BAD, Game.font_bold)
		hud._t(Vector2(x, yy + 32), "무력 %d" % int(f.get("str", 72)), 26, Game.INK, Game.font_bold, HORIZONTAL_ALIGNMENT_RIGHT, w - 18.0)
		hud._t(Vector2(x + 18, yy + 62), "그냥 두면 %s" % ("%s 나선다" % World.i_ga(battle.hero_name) if ask.get("ours", false) else "거절한다"), 20, Game.INK3, Game.font_bold)
		hud._t(Vector2(x, yy + 62), "이길 몫", 20, Game.INK3, Game.font_bold, HORIZONTAL_ALIGNMENT_RIGHT, w - 18.0)
		hud.canvas.draw_rect(Rect2(x + 18, yy + 72, (w - 36.0) * (1.0 - float(ask.t) / ASK_SEC), 4), Game.HAN)
		yy += 82.0
	for r in rows:
		var kw := maxf(40.0, Game.font_bold.get_string_size(r[0], HORIZONTAL_ALIGNMENT_LEFT, -1.0, 22).x + 18.0)
		hud.canvas.draw_rect(Rect2(x + 18, yy + 3, kw, 36), Game.HAN if r[2] else Game.INK)
		hud._t(Vector2(x + 18, yy + 29), r[0], 22, Game.PAPER, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, kw)
		if r.size() < 4:
			hud._t(Vector2(x + 30 + kw, yy + 30), r[1], 24, Game.INK, Game.font_bold)
		else:
			var s: Dictionary = r[4]
			var o := float(r[3])
			hud._t(Vector2(x + 30 + kw, yy + 20), r[1], 24, Game.INK, Game.font_bold)
			var hurt: bool = roundi(s.might) < roundi(s.base)
			hud._t(Vector2(x + 30 + kw, yy + 44), "무력 %d%s" % [roundi(s.base), " → %d (다쳤다)" % roundi(s.might) if hurt else ""], 19, BAD if hurt else Game.INK3, Game.font_bold)
			hud._t(Vector2(x, yy + 38), "%d%%" % roundi(o * 100.0), 36, GOOD if o >= 0.6 else (Game.INK if o >= 0.4 else BAD), Game.font_bold, HORIZONTAL_ALIGNMENT_RIGHT, w - 18.0)
		yy += rh
