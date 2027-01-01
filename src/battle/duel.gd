extends Node3D
## 일기토: 처음부터 끝까지 말 위에서, 저절로 겨룬다(12/30 운영자: "말에 탄채로 계속 싸워야지 … 방향을 설정하면 자동 공격과 방어").
## 사람이 하는 일은 방향(공격 · 방어)과 꾀를 고르는 것, 그리고 고리가 겹칠 때 한 번 누르는 것뿐이다(누르지 않아도 손해는 없다). 이길 몫은 무력이 정한다.
## 셈은 bout.gd, 말 탄 사람과 무기의 몸짓은 saddle.gd · mounted.gd, 카메라는 duel_cam.gd, 화면은 duel_show.gd. 여기서는 부르고 받기와 판의 흐름을 맡는다.
## 싸움터(crowd · army)는 그동안 멈춘다: battle.gd의 _physics_process가 on이면 tick만 부른다. 설계 design.md 0-13절 「가」 · 0-15절, 근거 history.md 30 · 35절.
## 흐름: (field_tick: 부른다 · 받는다 · 거절) → ring 두 얼굴이 맞선 화면이 갈라져 열리고 적장이 외친다 → fight 마당을 이어 간다 → last 끝맺음 → 끝(_settle)
## 마당: pass 마주 달려 스치기 · whirl 맴돌며 주고받기 · run 쫓으며 나란히 · part 갈라서기 · lock 무기를 맞대고 힘겨루기 · cross 마지막 한 합 · 꾀 넷

const Officer = preload("res://src/battle/officer.gd")
const Companion = preload("res://src/battle/companion.gd")
const Crowd = preload("res://src/battle/crowd.gd")
const Army = preload("res://src/battle/army.gd")
const Battlefield = preload("res://src/battle/battlefield.gd")
const Mannequin = preload("res://src/render/mannequin.gd")
const Heroes = preload("res://src/hero/heroes.gd")
const Bout = preload("res://src/battle/bout.gd")
const Saddle = preload("res://src/battle/saddle.gd")
const Arms = preload("res://src/render/arms.gd")
const Mounted = preload("res://src/battle/mounted.gd")
const Cam = preload("res://src/battle/duel_cam.gd")
const Show = preload("res://src/battle/duel_show.gd")

const ASK_SEC := 11.0
const NEAR_CALL := 17.0            # 적장의 부대에 이만큼 다가가면 이름을 부를 수 있다
const LANE := 0.85                 # 스쳐 지나고 나란히 달릴 때 가운데에서 비키는 거리
const LEAD := 0.60                 # 날이 닿기 이만큼 전에 한 합의 끝을 정한다(몸짓이 그에 맞게 시작된다). 주고받는 칼이 있으면 그만큼 더 일찍
const WIND := 0.28                 # 칼 하나를 휘두르기 시작해 닿기까지
const RING := 3.45                 # 대치 화면부터 달려 나가기까지
const SPLIT := 2.15                # 두 얼굴이 맞선 화면이 갈라져 열리는 때
const HIT_PERFECT := 0.085         # 고리에 딱 맞춘 것으로 치는 틈(초)
const HIT_GOOD := 0.20             # 기합이 실린 것으로 치는 틈
const DROPS := 0.55                # 저울이 이만큼 기울면 밀린 쪽이 긴 무기를 놓친다(한 사람에 한 번, 보물은 놓치지 않는다)
## 주고받을 때 칼 하나에 걸리는 시간 · 날이 부딪는 소리의 높이 · 떨어질 때 날아가는 빠르기(앞 · 위): 무기를 쓰는 법마다 다르다(mounted.gd의 WAY)
const GAP := {"cut": 0.34, "twin": 0.30, "shield": 0.36, "thrust": 0.34, "hook": 0.39, "chop": 0.44}
const FELL := {"cut": [1.9, 1.9], "twin": [1.7, 1.8], "shield": [2.6, 1.7], "thrust": [3.4, 1.6], "hook": [2.4, 1.3], "chop": [2.8, 2.6]}
const TONE := {"sword": 1.0, "dao": 0.95, "twin": 1.25, "shield": 0.80, "spear": 1.10, "pi": 1.08, "ge": 0.95, "ji": 0.92, "axe": 0.76, "hammer": 0.64, "fork": 1.15}
## 앞발을 든 적장의 외침: 쥔 무기마다 다르다
const SHOUT := {"sword": "이 칼을 받아 보아라!", "dao": "고리칼 맛을 보여 주마!", "twin": "두 칼을 다 볼 수 있겠느냐!", "shield": "네 무기로 이 방패를 뚫겠느냐!", "ji": "이 극에 걸리면 말에서 내려야 할 것이다!", "spear": "창끝에서 눈을 떼지 마라!",
	"pi": "이 긴 날이 네 목에 먼저 닿는다!", "ge": "목을 걸어 당겨 주마!", "axe": "쪼개 주마!", "hammer": "머리를 조심해라!", "fork": "물고기처럼 꿰어 주마!", "yuji": "두 칼을 다 볼 수 있겠어요?"}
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
var panel := Rect2()                # 부르는 칸이 놓인 자리(hud.gd가 이름표를 비켜 쓴다)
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
var wish_art := false                # 필살기를 쓰려 한다(다음 틈에)
var wish := ""                     # 부리려는 꾀(다음 틈에)
var log := {"sec": 0.0, "beats": [], "tricks": 0, "gaps": [], "times": [], "n": 0, "clangs": 0, "cues": [], "arts": []}          # gaps: 날이 닿을 때마다 [마당, 두 사람 사이] · n 화면에 닿은 합 · clangs 부딪친 날(시험)
var cam = null                     # 카메라(duel_cam.gd)
var show = null                    # 화면(duel_show.gd)
var sync := {}                     # 고리 {t, at 겹치는 때, how "" → perfect · good · miss · none, done 누른 때}
var locks := 0                     # 힘겨루기를 한 수
var crosses := 0                   # 마지막 한 합을 겨룬 수
var _surge := 1.0                  # 이번 합에 실린 기합
var _told := {}                    # 제 몫을 알린 보물
var _sil := 0.0                    # 먹 그림자 장면(남은 초, 실제 시간)
var _sil_k := 0.0
var _beat_t := 0.0                 # 마지막 한 합을 앞둔 북소리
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
	var rel := our_relics(who)
	return Bout.side(id, who.title if who != null else battle.hero_name, float(c.get("str", 78)), wit, "spear", tired(b), can, Arms.held(id, rel).kind, rel)


## 우리 쪽에서 나선 사람이 지닌 보물
func our_relics(who) -> Array:
	return Array(battle.cfg.get("relics", {}).get("hero" if who == null else who.cid, []))


func foe_side() -> Dictionary:
	var c := card(battle.foe_id)
	var wit := float(c.get("int", 50))
	var can := ["bow", "horse"]
	if war.temper == "fierce" or wit >= 65.0:
		can.append("taunt")
	if war.temper == "guard" or wit >= 72.0:
		can.append("lure")
	# 한 번 겨루고 다시 온 무장은 조금 누그러져 있다(contest.gd의 SOFT)
	return Bout.side(battle.foe_id, foe_name(), float(c.get("str", 72)), wit, war.temper, float(battle.cfg.get("trial", {}).get("soft", 0.0)), can, Arms.of(battle.foe_id))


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
	wish_art = false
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
	_mounted = _field_horses()
	for m in _mounted:
		m.stable(true)          # 들판의 말은 마구간으로: 일기토의 말은 따로 있다
	_make_foe()
	bout = Bout.new(our_side(proxy), foe_side(), clampi(int(Game.settings.difficulty), 0, 2))
	_dice.seed = randi()
	if Game.has_arg("--seed"):          # 시험: 화면이 흐르는 때와 상관없이 같은 씨면 같은 판
		bout.rng.seed = int(Game.arg_value("--seed", "0")) * 7919 + 13
		_dice.seed = bout.rng.seed + 1
	for i in 2:
		[bout.us, bout.them][i].art = art_of(i).type
	var k: int = battle.allies.find(proxy) if proxy != null else -1
	if battle.cfg.has("trial"):          # 찾아온 무장: 싸움터를 여는 동안 이길 몫을 세어 둔다
		var won := 0
		for q in TRIAL_GUESS:
			won += 1 if Bout.rehearse(our_side(null), foe_side(), bout.hard, q) else 0
		_odds[k] = (won + 1.0) / (TRIAL_GUESS + 2.0)
	if _odds.has(k):
		bout.lean(_odds[k])
	_ring_up()
	var rel := our_relics(proxy)
	for i in 2:
		var s = Saddle.new()
		add_child(s)
		var who2 = us() if i == 0 else foe
		# 받은 보물이 무기면 그것을, 아니면 제 무기를 쥔다. 말은 들판에서 타던 말
		s.setup(battle, who2, i, battle.coat_of(sad_id(i), (0 if proxy == null else battle.allies.find(proxy) + 1) if i == 0 else -1), Arms.held(sad_id(i), rel if i == 0 else []), rel if i == 0 else [])
		s.put(_c + _a * (_r - 6.2) * (-1.0 if i == 0 else 1.0), atan2(_a.x, _a.y) + (0.0 if i == 0 else PI))
		sad.append(s)
	battle.cine_cam = true
	battle.hud.banners.clear()
	battle.hud.faces.hide_speech()
	Game.music("chase", -6.0)
	Game.sfx("drum", 0.0, 0.7)
	step = "ring"
	t = 0.0
	war.stats["duel"] = 0
	cam = Cam.new(self)
	show = Show.new()
	show.setup(self)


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


## 들판에서 우리 장수들이 타던 말
var _mounted := []
func _field_horses() -> Array:
	return ([battle.hero] + battle.allies).filter(func(w): return w.horse != null).map(func(w): return w.horse)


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
	_cue_tick(delta)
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
		var big: bool = not sad[i]._act.is_empty() and sad[i]._act.a.get("heavy", false)
		battle.fx.trail(30 + i, d.sword_base.global_position, d.sword_tip.global_position, sad[i].swinging(), delta, big, 0.35)
		if d.left_tip != null:
			battle.fx.trail(32 + i, d.left_base.global_position, d.left_tip.global_position, sad[i].swinging(), delta, false, 0.35)
	# 말발굽 소리
	_gallop -= delta
	if _gallop <= 0.0 and maxf(sad[0].v, sad[1].v) > 5.0:
		_gallop = 3.1
		Game.sfx("gallop", -5.0)
	cam.tick(delta)
	_ink(delta)


## 화면 전체에 얹는 먹: 달릴 때의 속도선 · 엇갈리는 순간의 그림자 · 몰렸을 때의 붉은 기운(ink_post.gdshader)
func _ink(delta: float) -> void:
	var m: ShaderMaterial = battle.post_mat
	if m == null:
		return
	var real := delta / maxf(Engine.time_scale, 0.05)
	var n := String(mv.get("name", "")) if step == "fight" else ""
	var u := float(mv.get("t", 0.0))
	var rush := 0.0
	if n in ["pass", "cross"]:
		rush = smoothstep(0.35, 1.0, u / float(mv.hit)) * (1.0 - smoothstep(0.0, 0.25, u - float(mv.hit))) * (0.95 if n == "cross" else 0.75)
	elif n in ["run", "horse", "bow"]:
		rush = 0.26 * clampf((sad[0].v - 5.0) / 3.0, 0.0, 1.0)
	m.set_shader_parameter("rush", rush)
	m.set_shader_parameter("hot", clampf((-gauge - 0.45) * 1.1, 0.0, 0.5) * (0.75 + 0.25 * sin(log.sec * 6.0)) if step == "fight" else 0.0)
	_sil = maxf(0.0, _sil - real)
	_sil_k = move_toward(_sil_k, 1.0 if _sil > 0.0 else 0.0, real * (30.0 if _sil > 0.0 else 5.5))
	m.set_shader_parameter("sil", _sil_k)
	if _sil_k > 0.0:
		var mid: Vector3 = contact()
		if not battle.cam.is_position_behind(mid):
			var S: Vector2 = battle.cam.get_viewport().get_visible_rect().size
			var c: Vector2 = battle.cam.unproject_position(mid) / S
			m.set_shader_parameter("sil_sun", Vector3(clampf(c.x, 0.3, 0.7), clampf(c.y - 0.03, 0.25, 0.55), 0.27))
		var far := 0.0
		for x in sad:
			far = maxf(far, battle.cam.global_position.distance_to(x.chest()))
		m.set_shader_parameter("sil_far", far + 1.8)


## 화면이 먹 그림자뿐인 동안(글과 표를 걷는다)
func dark() -> bool:
	return _sil_k > 0.05


## 두 사람의 무기가 맞닿는 자리
func contact() -> Vector3:
	return (sad[0].chest() as Vector3).lerp(sad[1].chest(), 0.5) + Vector3(0, 0.12, 0)


func _ring_tick(delta: float) -> void:
	for i in 2:
		sad[i].quiet = 0.3
	if _when_t(SPLIT + 0.06, delta):
		sad[1].rear()
		sad[1].raise(true)
		Game.sfx("roar", -5.0)
		Game.sfx("officer_shout", 0.0)
		speak(battle.foe_id, foe_name(), SHOUT.get(battle.foe_id, SHOUT[sad[1].arm.kind]), 1.7)
	if _when_t(SPLIT + 1.0, delta):
		sad[1].raise(false)
	if t >= RING or t > 0.8 and skip():
		sad[1].raise(false)
		show.brink = -1.0
		step = "fight"
		t = 0.0
		_save["gauge"] = bout.gauge          # 나서기만 해도 기세를 얻는 보물이 있다
		for r in ["tiger_skin", "white_silk"]:
			_gear(r)
		_open("pass")
		if proxy == null:
			battle.say(battle.hero_id, "b_duel", 5, 0.2)


## 방향과 꾀: 공격 · 방어는 누르는 대로 이어지고, 꾀는 한 번 누르면 다음 틈에 부린다. 고리가 떠 있는 동안에는 무엇을 누르든 고리에 맞춘 것이다
func _keys_tick(delta: float) -> void:
	for i in 3:
		_press[i] = maxf(0.0, _press[i] - delta * 3.0)
	if bout == null or step == "last":
		return
	var h = battle.hero
	var at: bool = h._pressed("light") or Input.is_action_just_pressed("cmd_charge")
	var gd: bool = h._pressed("guard") or Input.is_action_just_pressed("cmd_hold")
	var wt: bool = h._pressed("heavy") or Input.is_action_just_pressed("cmd_follow")
	if (h._pressed("ultimate") or Input.is_action_just_pressed("ultimate")) and (sync.is_empty() or sync.how != ""):
		call_art()
		return
	if not sync.is_empty() and sync.how == "":
		if at or gd or wt or skip():
			_cue_press()
		return
	if at:
		steer(Bout.ATTACK)
	elif gd:
		steer(Bout.GUARD)
	elif wt:
		steer(Bout.TRICK)


## 필살기: 기세가 다 찼을 때 한 판에 한 번. 다음 틈에 외치며 갈라섰다가 달려든다
func call_art() -> void:
	if wish_art:
		return
	if not Bout.ready(bout.us):
		_say_hint("필살기는 한 번뿐이다" if bout.us.arted else "기세가 아직 덜 찼다", false)
		return
	wish_art = true
	wish = ""
	Game.sfx("ui_ok", -2.0, 0.8)


## i쪽 사람의 필살기 {name, hanja, type}: 들판의 것과 같은 이름(data/skills.json)
func art_of(i: int) -> Dictionary:
	var id := sad_id(i)
	var k: Dictionary = load("res://src/battle/companion.gd").info(id) if id != "" else {}
	if i == 0 and proxy == null and battle.hero.info.has("ult"):
		return {"name": battle.hero.info.ult, "hanja": battle.hero.info.get("ult_hanja", ""), "type": k.get("type", "break")}
	return {"name": k.get("name", "일기당천"), "hanja": k.get("hanja", "一騎當千"), "type": k.get("type", "break")}


func steer(d: int) -> void:
	_press[d] = 1.0
	if d != Bout.TRICK:
		if bout.us.dir != d:
			Game.sfx("ui_move", -4.0)
		bout.us.dir = d
		return
	if wish != "" or bout.us.left <= 0:
		_say_hint("남은 꾀가 없다" if bout.us.left <= 0 else "틈을 보고 있다", false)
		return
	var c: Dictionary = bout.best(bout.us, bout.them)
	if c.is_empty():
		return
	wish = c.id
	Game.sfx("ui_ok", -3.0)


## 화면과 봇이 읽는다: 두 사람의 방향과 숨, 지금 쓸 만한 꾀, 고리가 겹치기까지 남은 초(고리가 없으면 9)
func tell() -> Dictionary:
	if bout == null or step != "fight":
		return {}
	return {"ours": bout.us.dir, "theirs": bout.them.dir, "breath": bout.us.breath, "their_breath": bout.them.breath, "left": bout.us.left, "wish": wish, "art": Bout.ready(bout.us) and not wish_art, "chance": bout.chance(),
		"sync": float(sync.at) - float(sync.t) if not sync.is_empty() and sync.how == "" else 9.0}


# ---------- 고리: 겹칠 때 누르면 그 한 합에 기합이 실린다 ----------
func _cue(sec: float) -> void:
	sync = {"t": 0.0, "at": sec, "how": ""}
	_surge = 1.0
	_gear("jade_jue")
	Game.sfx("ui_move", -2.0, 0.7)


func _cue_tick(delta: float) -> void:
	if sync.is_empty():
		return
	sync.t = float(sync.t) + delta
	if sync.how == "" and float(sync.t) > float(sync.at) + HIT_GOOD * float(bout.us.wide):
		sync.how = "none"          # 누르지 않았다: 손해는 없다
		log.cues.append("none")
	if sync.how == "none" or float(sync.t) > float(sync.get("done", 1e9)) + 0.9:
		sync = {}


func _cue_press() -> void:
	var off := absf(float(sync.t) - float(sync.at)) / float(bout.us.wide)
	sync.how = "perfect" if off <= HIT_PERFECT else ("good" if off <= HIT_GOOD else "miss")
	sync["done"] = sync.t
	log.cues.append(sync.how)
	_surge = Bout.SURGE.get(sync.how, 1.0)
	if sync.how == "miss":
		Game.sfx("ui_move", -4.0, 0.6)
		return
	Game.sfx("drum", 2.0, 0.8 if sync.how == "perfect" else 1.0)
	Game.sfx("officer_shout", -4.0, 1.1)
	Game.add_shake(0.35)


## 보물이 제 몫을 했다: 한 겨루기에 한 번 알린다
func _gear(id: String) -> void:
	if id in bout.us.relics and not _told.has(id):
		_told[id] = true
		show.pop(id)


# ---------- 마당 ----------
const AFTER := {"pass": "whirl", "whirl": "run", "run": "part", "part": "pass", "lock": "run", "cross": "whirl", "bow": "run", "horse": "run", "taunt": "pass", "lure": "run", "art": "pass"}


## 이어질 마당. 다음 합에 끝날 수 있으면 갈라섰다가 마지막 한 합으로 간다(한 판에 두 번까지)
func _follow() -> String:
	var n := String(mv.name)
	if n == "art":
		return "pass"
	if bout.brink() and crosses < 2:
		return "cross" if n == "taunt" or n == "part" else "part"
	if n == "whirl" and (locks == 0 and bout.n >= 3 or locks == 1 and bout.n >= 9):
		return "lock"
	if n == "pass" and _dice.randf() < 0.35:
		return "run"
	if n == "run" and _dice.randf() < 0.45:
		return "whirl"          # 갈라서지 않고 다시 엉겨 붙는다
	return AFTER[n]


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
	log.times.append(snappedf(log.sec, 0.1))
	_was = []
	var old := String(mv.get("name", ""))
	var was_x := int(mv.get("x", 0))
	mv = {"name": name, "t": 0.0, "len": 3.0, "blows": [], "trade": [], "i": 0, "x": x, "grip": 3.2, "lost": x, "from": old}
	_surge = 1.0
	for s in sad:
		s.eye = 1.0
	match name:
		"pass", "cross":
			var d := gap.length()
			mv.a = gap / d if d > 0.5 else _a
			mv.m = (p + q) * 0.5
			mv.l = d * 0.5
			mv.hit = maxf(0.95, 1.5 * float(mv.l) / 11.0) if name == "pass" else maxf(1.7, 2.1 * float(mv.l) / 11.0)
			if old == "art":
				mv.art = int(was_x)
				mv.hit = maxf(float(mv.hit) * (0.86 if art_of(was_x).type == "charge" else 1.0), 1.25)
			mv.blows = [mv.hit]
			mv.trade = [0]
			mv.len = float(mv.hit) + 0.62
			mv.grip = 5.0
			for s in sad:
				s.eye = 0.75
			if name == "cross":
				crosses += 1
				mv.lead = 0.17          # 두 사람 다 온 힘으로 휘두르고, 어느 쪽인지는 엇갈리는 순간에
				_gear("night_sword")
			elif _gear_far():
				_gear("fuchai_spear")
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
			mv.n = 3 if name == "run" and old != "horse" else 2
			if name == "run":
				_gear("black_horse")
		"lock":
			# 말머리를 반대로 두고 곁에 붙어 무기를 맞댄다
			locks += 1
			mv.ax = gap.normalized() if gap.length() > 0.3 else _right(sad[0].dir())
			mv.turn = 1.0 if _right(mv.ax).dot(sad[0].dir()) >= 0.0 else -1.0
			mv.m = (p + q) * 0.5
			mv.lead = 0.34
			mv.blows = [2.16]
			mv.trade = [0]
			mv.len = 2.85
			mv.press = 0.0
		"part", "taunt", "art":
			var mid := (p + q) * 0.5 - _c
			var f: Vector2 = sad[0].dir()
			var far := _r - 6.2 if name != "taunt" else minf(8.0, _r - 5.5)
			# 우리는 달리던 쪽으로 돌아 나가고, 적장은 맞은편으로
			var to := (mid * 0.5 + f * 7.0).normalized() if (mid * 0.5 + f * 7.0).length() > 0.5 else -_a
			mv.p0 = [p, q]
			mv.v0 = [sad[0].dir() * maxf(sad[0].v, 4.0), sad[1].dir() * maxf(sad[1].v, 4.0)]
			mv.p1 = [_c + to * far, _c - to * far]
			mv.sec = 1.75
			mv.len = 2.45 if name == "part" else (2.15 if name == "art" else 3.6)
			mv.grip = 3.6
			mv.final = name == "part" and bout.brink() and crosses < 2
			if mv.final:
				# 북이 멎고, 두 사람의 눈매
				Game.music_fade(0.5)
				Game.sfx("gong", -3.0, 0.7)
				show.brink = 0.0
				wish = ""
				mv.len = 2.6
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
		"pass", "cross":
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
		"lock":
			mv.ax = (mv.ax as Vector2).rotated(0.20 * float(mv.turn) * delta)
			mv.m = (mv.m as Vector2).lerp(_c, 1.0 - exp(-0.5 * delta))
			var push: Vector2 = (mv.ax as Vector2) * float(mv.press) * 0.22
			return [mv.m - (mv.ax as Vector2) * 0.80 + push, mv.m + (mv.ax as Vector2) * 0.80 + push]
		"run", "bow", "horse":
			return _track(delta)
		"part", "taunt", "art":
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
	if mv.name == "horse":
		mv.hit = float(mv.t) + LEAD + 0.05
		mv.len = float(mv.hit) + 0.9
		return
	# 한 합마다 먼저 주고받는 칼(trade)이 몇 번 있고, 그만큼 일찍 시작한다
	var at := float(mv.t) + 0.05
	for k in int(mv.n):
		var m := (1 + _dice.randi() % 2) if mv.name == "whirl" else _dice.randi() % 2
		if _gap() > 0.42:
			m = mini(m, 1)          # 무거운 무기는 한 번이면 된다
		mv.trade.append(m)
		at += _lead(m) + (0.0 if k == 0 else 0.40)
		mv.blows.append(at)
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
		if mv.name == "lock":
			var side := _right(mv.ax) * float(mv.turn) * (1.0 if i == 0 else -1.0)
			sad[i].brace(g[i], atan2(side.x, side.y), delta)
			continue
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
	# 꾀를 부릴 틈: 칼이 오가는 사이가 아니고, 마주 달리거나 무기를 맞댄 중도 아닐 때
	var free: bool = _blow.is_empty() and not mv.name in Bout.TRICKS and not mv.name in ["lock", "cross"] and not mv.get("final", false) and (mv.name != "pass" or mv.t > float(mv.hit) + 0.25) and mv.t > 0.35
	_save["plot_t"] = float(_save.get("plot_t", 0.0)) + delta if bout.them.plot != "" else 0.0
	var open2: bool = free and mv.name != "art" and not mv.has("art") and bout.over == 0
	if open2 and wish_art:
		wish_art = false
		_open("art", 0)
	elif open2 and Bout.ready(bout.them) and bout.them.plot == "" and mv.t > 0.8 and _dice.randf() < delta * [0.35, 0.8, 1.2][bout.hard]:
		_open("art", 1)
	elif free and mv.name != "art" and wish != "":
		var id := wish
		wish = ""
		for r in ["yellow_stone", "strategy_book"]:
			_gear(r)
		_open(id, 0)
	elif free and mv.name != "art" and bout.them.plot != "" and float(_save.plot_t) > 1.3:
		_open(bout.them.plot, 1)
	elif mv.t >= float(mv.len) and _blow.is_empty():
		_open(_follow(), int(mv.x) if mv.name in ["bow", "lure", "horse"] else -1)
	if t > 0.8 and skip() and sync.is_empty():
		_rush()


## 넘기기: 남은 판을 속으로 겨루고 바로 마지막 한 칼로
func _rush() -> void:
	battle.hud.ink_wipe(0.6)
	log.n = bout.n
	_finish(bout.play_out())


# ---------- 한 합 ----------
## 주고받는 칼 하나에 걸리는 시간: 둘 가운데 느린 무기를 따른다
func _gap() -> float:
	return maxf(GAP[Mounted.way(sad[0].arm.kind)], GAP[Mounted.way(sad[1].arm.kind)])


## 주고받는 칼이 m번 있는 합은 날이 닿기 이만큼 전에 시작한다
func _lead(m: int) -> float:
	return float(mv.get("lead", LEAD + m * _gap()))


## 부딪는 소리의 높이(두 무기의 가운데)
func _tone() -> float:
	return sqrt(float(TONE[sad[0].arm.kind]) * float(TONE[sad[1].arm.kind])) * randf_range(0.94, 1.07)


func _blow_tick(delta: float) -> void:
	if _blow.is_empty():
		if int(mv.i) < (mv.blows as Array).size() and mv.t >= float(mv.blows[mv.i]) - _lead(mv.trade[mv.i]):
			_cast(float(mv.blows[mv.i]) - mv.t, mv.trade[mv.i])
			mv.i = int(mv.i) + 1
		return
	_blow.left = float(_blow.left) - delta
	for s in _blow.plan:
		if not s.go and _blow.left <= float(s.at) + WIND:
			s.go = true
			_stroke(s)
		if not s.hit and _blow.left <= float(s.at):
			s.hit = true
			_clang(s)
	if _blow.left > 0.0:
		return
	if _blow.has("wait"):
		# 마지막 한 합: 날이 부딪고 → 엇갈려 지나친 순간이 먹 그림자로 멎고 → 누가 베였는지는 그다음에 보인다
		for k in [["hit", 0.0], ["dark", 0.10]]:
			if not _blow.has(k[0]) and _blow.left <= -float(k[1]):
				_blow[k[0]] = true
				_crossed(k[0])
		if _blow.left > -float(_blow.wait):
			return
	_land()


## 한 합의 끝을 정하고 몸짓을 짠다: 번갈아 치고 막다가(plan) 이긴 쪽의 날이 마지막에 닿는다. m = 먼저 주고받는 칼의 수
func _cast(left: float, m: int) -> void:
	var r: Dictionary = bout.strike("art" if mv.has("art") else String(mv.name), _surge, int(mv.get("art", -1)))
	_surge = 1.0
	var w := 0 if r.won else 1
	var a = sad[w]
	var b = sad[1 - w]
	var aw: bool = r.dirs[w] == Bout.ATTACK
	var al: bool = r.dirs[1 - w] == Bout.ATTACK
	_blow = {"left": left, "w": w, "end": r.end, "size": r.size, "dirs": r.dirs, "edge": r.edge, "guarded": not al, "rose": r.rose, "plan": [], "art": r.art}
	if mv.name == "cross":
		_blow["wait"] = 0.30          # 두 사람 다 이미 휘두르고 있다
		return
	if mv.name == "lock":
		for s in sad:
			s.lock(false)
		a.swing(a.pick(true) if r.end else a.pick(false), left, 0.95)
		return
	var gap := _gap()
	var base := 0.14
	if r.end:
		a.swing(a.style.last, left, 0.9)
		b.swing(b.pick(false), left - 0.18, 1.1)
		_blow.plan.append({"at": 0.18, "by": 1 - w, "go": true, "hit": false, "meet": true})
		base = 0.30
	elif al and not aw:
		# 막고 되친다
		_blow.plan.append({"at": 0.32, "by": 1 - w, "go": false, "hit": false})
		_blow.plan.append({"at": 0.0, "by": w, "go": false, "hit": true, "last": true, "heavy": false})
		base = 0.32
	elif al:
		# 서로 몰아친다: 한 뼘 먼저 닿은 날이 상대의 날을 젖힌다
		b.swing(b.pick(false), left - 0.13, 1.0)
		_blow.plan.append({"at": 0.13, "by": 1 - w, "go": true, "hit": false, "meet": true})
		_blow.plan.append({"at": 0.0, "by": w, "go": false, "hit": true, "last": true, "heavy": r.size > 0.2 and m == 0})
	else:
		# 막은 무기 위로 밀어붙인다
		_blow.plan.append({"at": 0.0, "by": w, "go": false, "hit": true, "last": true, "heavy": r.size > 0.2 and m == 0})
	for k in range(1, m + 1):
		# 몰아치는 쪽만 치고, 둘 다 몰아치면 번갈아 친다
		var by := (1 - w if k % 2 == 1 else w) if aw == al else (w if aw else 1 - w)
		_blow.plan.append({"at": base + k * gap, "by": by, "go": false, "hit": false})


## 주고받는 칼 하나: 치는 쪽이 휘두르고 받는 쪽이 막는다
func _stroke(s: Dictionary) -> void:
	var a = sad[s.by]
	var b = sad[1 - int(s.by)]
	var left: float = float(_blow.left) - float(s.at)
	if s.get("last", false):
		if s.heavy:
			a.swing(a.pick(true), maxf(left, 0.10), 1.25)
		else:
			a.swing(a.pick(false), maxf(left, 0.10), 1.0)
		if _blow.guarded:
			b.block(left + 0.12)
		return
	a.swing(a.pick(false), maxf(left, 0.10), 1.15)
	if not s.get("meet", false):
		b.block(left + 0.14)


## 날이 부딪쳤다(아직 아무도 밀리지 않았다)
func _clang(s: Dictionary) -> void:
	log.clangs += 1
	_spark(0.42 if s.by == 0 else 0.58, randf())
	Game.sfx("clang" if randf() < 0.75 else "block", -3.0, _tone())
	Game.sfx(Mounted.SWING[Mounted.way(sad[s.by].arm.kind)], -10.0)
	for x in sad:
		x.jolt(1.0)
	battle.cam_hit(Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized(), 5.5, 0.8)
	Game.add_shake(0.16)


func _spark(k: float, y := 0.0) -> void:
	var at: Vector3 = (sad[0].chest() as Vector3).lerp(sad[1].chest(), k) + Vector3(0, 0.1 + y * 0.25, 0)
	battle.fx.splash(at, Vector3.UP, false)
	battle.fx.splash(at, Vector3(randf_range(-1, 1), 0.3, randf_range(-1, 1)), false)


## 마지막 한 합의 엇갈림. dark = 두 사람이 서로를 지나친 순간: 온 화면이 먹 그림자와 붉은 해뿐이다
func _crossed(what: String) -> void:
	if what == "hit":
		Game.sfx("swing_heavy", 1.0, 0.8)
		Game.sfx("clang", 2.0, _tone() * 0.8)
		_spark(0.5)
		_spark(0.5, 0.6)
		Game.add_shake(0.5)
		return
	_sil = 0.70
	Game.slowmo(0.035, 0.70)
	Game.sfx("gong", -1.0, 0.75)


func _land() -> void:
	var b := _blow
	_blow = {}
	var a = sad[b.w]
	var l = sad[1 - int(b.w)]
	mv.lost = 1 - int(b.w)
	_save["gauge"] = bout.gauge
	log.n = bout.n
	if mv.name != "cross":
		log.gaps.append([mv.name, snappedf((l.at - a.at).length(), 0.1)])
	var way: Vector2 = (l.at - a.at).normalized()
	show.hurt[1 - int(b.w)] = 0.4
	if b.end:
		_finish(b.w == 0)
		return
	var big: bool = b.size > 0.2
	battle.cam_hit(way, 9.0 if big else 6.0, 2.4 if big else 1.0)
	Game.add_shake(0.45 if big else 0.24)
	if b.guarded:
		# 막은 무기 위로 밀어붙였다
		_spark(0.72)
		Game.sfx("clang", 0.0 if big else -3.0, _tone() * 0.9)
		l.jolt(1.4)
		l.flinch(0.18, 0.5)
	else:
		battle.fx.splash(l.chest(), Vector3(way.x, 0.4, way.y), true, big)
		Game.sfx("hit_heavy" if big else "hit", -1.0, float(TONE[a.arm.kind]))
		Game.sfx("swing", -6.0)
		l.flinch(0.34 if big else 0.24, 1.0)
		if big and mv.name in ["pass", "cross", "lock"]:
			l.stumble()
	match String(mv.name):
		"pass":
			Game.slowmo(0.30, 0.45)
			battle.fx.dust(battle.gpos(mv.m, 0.0), 2.6, 12, 1.3)
		"lock":
			l.stumble(0.7)
			Game.sfx("roar", -9.0, 1.05)
		"cross":
			# 끝나지 않았다: 버텨 냈다
			Game.music("chase", -6.0)
			battle.hud.banners.clear()
			if l == sad[0]:
				battle.hud.banner("버텨 냈다!", "%s 안장에서 떨어지지 않았다" % World.i_ga(our_name()), true, 1.9)
			else:
				battle.hud.banner("베었다!", "그러나 %s 아직 말 위에 있다" % World.i_ga(foe_name()), true, 1.9)
			_hurrah(b.w, 0.5)
			Game.sfx("roar", -5.0)
	if int(b.art) >= 0:
		_art_land(b)
	battle.stop(0.045, [us(), foe], PackedInt32Array(), big)
	_hurrah(b.w, 0.22 if big else 0.10)
	if big:
		Game.sfx("roar", -11.0, 1.1)
	if b.w == 0:
		_gear("bolang_hammer")
	elif bout.us.dir == Bout.GUARD or b.dirs[0] == Bout.GUARD:
		_gear("ba_shield")
	if bout.us.dir == Bout.GUARD and float(bout.us.breath) < 0.9:
		_gear("rice_ball")
	if b.rose:
		_gear("salve")
	_drop(l, way)
	if bout.brink() and crosses < 2 and mv.name != "cross":
		# 다음 합에 끝날 수 있다: 이 마당은 여기까지
		(mv.blows as Array).resize(mv.i)
		mv.len = minf(float(mv.len), float(mv.t) + 0.55)


## 크게 밀린 쪽이 쥔 것을 놓친다: 긴 무기나 방패가 돌며 날아가 땅에 꽂히고, 허리의 검을 뽑는다(이길 몫은 그대로 — 이미 저울에 담겼다)
func _drop(l, way: Vector2) -> void:
	var i := 0 if l == sad[0] else 1
	if absf(bout.gauge) < DROPS or (bout.gauge > 0.0) == (i == 0):
		return
	var nm := String(l.arm.name) if l.arm.kind != "shield" else "방패"
	if not l.disarm((way + _right(way) * 0.8).normalized()):
		return
	Game.slowmo(0.30, 0.7)
	Game.sfx("clang", 3.0, 1.35)
	_hurrah(1 - i, 0.5)
	Game.sfx("roar", -5.0)
	battle.hud.banners.clear()
	battle.hud.banner("%s 날아갔다!" % World.i_ga(nm), ("%s 허리의 검을 뽑는다" if nm != "방패" else "%s 칼 한 자루로 버틴다") % World.i_ga(side_name(i)), i == 1, 1.9)


## 부차의 창처럼 마주 달릴 때 먼저 닿는 보물
func _gear_far() -> bool:
	return float(bout.us.far) > 0.0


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
		"art":
			_art_script(a, b, x, delta)
		"pass":
			if mv.has("art"):
				_art_charge(float(mv.hit), delta)
		"lock":
			_lock_script(delta)
		"cross":
			var h := float(mv.hit)
			if _when(h - 1.22, delta):
				_cue(0.86)
			if _when(h - 0.42, delta):
				# 두 사람 다 온 힘을 실어 휘두른다
				for s in sad:
					s.swing(s.style.last if s.style.acts[s.style.last].get("heavy", false) else s.pick(true), 0.42, 1.0)
			_drums(delta)
		"part":
			if mv.final:
				_drums(delta)
			elif _when(1.6, delta):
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
				if x == 0:
					_gear("horn_bow")
				var from: Vector3 = a.loose()
				Game.sfx("bow", 2.0)
				Game.slowmo(0.35, 0.5)
				_shoot(from, b, r)
				mv.len = 3.35
		"horse":
			if mv.set and _when(float(mv.hit) - 0.55, delta):
				a.swing(a.pick(false), 0.55, 0.85)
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
					b.swing(b.pick(false), 0.10, 1.0)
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
				elif x == 1:
					_gear("handan_shoes")
				_result(r)
		"lure":
			if _when(0.1, delta):
				a.quiet = 1.8
				_say_hint("%s 제 군사 쪽으로 달아난다" % World.i_ga(side_name(x)), x == 0)
			if _when(1.45, delta):
				var r: Dictionary = bout.play("lure", x == 0)
				if x == 0:
					_gear("mohist_plan")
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


# ---------- 필살기 ----------
## 외침: 갈라서며 이름을 부르고(눈매 띠와 큰 붓글씨 — duel_show.gd), 갈래마다 다른 기세가 인다
func _art_script(a, b, x: int, delta: float) -> void:
	var k := art_of(x)
	if _when(0.05, delta):
		log.arts.append(x)
		a.quiet = 1.6
		show.art = {"x": x, "t": 0.0, "name": k.name, "hanja": k.hanja}
		Game.sfx("gong", -2.0, 0.85)
		Game.sfx("drum", 0.0, 0.7)
		Game.slowmo(0.35, 0.5)
		var id := sad_id(x)
		var said: String = Game.voice_text(id, "skill") if id != "" else ""
		if said != "":
			speak(id, side_name(x), said, maxf(2.4, Game.voice_len() + 0.3) if Game.voice(id, "skill", 3) != "" else 2.4)
		else:
			Game.sfx("officer_shout", 0.0, 0.9)
	if _when(0.55, delta):
		if k.type != "arrow":
			a.raise(true)
		battle.fx.ring(battle.gpos(a.at, 0.15), 5.0, true, 0.6)
		battle.fx.dust(battle.gpos(a.at, 0.0), 2.2, 12, 1.2)
		Game.add_shake(0.3)
		_hurrah(x, 0.9 if k.type == "rally" else 0.4)
		match String(k.type):
			"plan":
				battle.fx.gust(battle.gpos(b.at, 0.3), 4.5)
				b.rear()
			"decoy":
				battle.fx.dust(battle.gpos(a.at, 0.0), 4.0, 26, 1.8)
			"rally":
				Game.sfx("drum", 2.0, 0.9)
				Game.sfx("roar", -4.0)
			"arrow":
				a.draw_bow()
			"charge":
				a.rear()
	if _when(1.35, delta) and k.type == "arrow":
		Game.sfx("bow", 2.0)
		_shoot(a.loose(), b, {"ok": true, "mute": true})
	if _when(1.75, delta) and k.type != "arrow":
		a.raise(false)


## 달려드는 한 합: 고리가 뜨고, 쓰는 이의 말 뒤로 흙먼지가 길게 인다
func _art_charge(h: float, delta: float) -> void:
	if _when(h - 1.10, delta):
		_cue(0.86)
	var a = sad[int(mv.art)]
	if float(mv.t) < h and fposmod(float(mv.t), 0.09) < delta:
		battle.fx.dust(battle.gpos(a.at - a.dir() * 1.2, 0.0), 1.5, 4, 0.9)


## 필살기가 닿은 순간
func _art_land(b: Dictionary) -> void:
	var x := int(b.art)
	var k := art_of(x)
	var l = sad[1 - x]
	battle.hud.banners.clear()
	if int(b.w) != x:
		battle.hud.banner("받아 냈다!", "%s 필살기를 비껴 냈다" % World.i_ga(side_name(1 - x)), x == 1, 2.0)
		Game.sfx("clang", 2.0, 0.8)
		return
	var g: Vector3 = battle.gpos(l.at, 0.1)
	battle.fx.ring(g, 7.0, true, 0.5)
	battle.fx.dust(g, 3.4, 22, 1.6)
	if k.type in ["break", "charge"]:
		battle.fx.crack(g, 3.6)
	Game.sfx("hit_heavy", 2.0, 0.7)
	Game.sfx("roar", -3.0)
	Game.add_shake(0.9)
	Game.slowmo(0.22, 0.7)
	l.stumble(0.9)
	l.jolt(2.2)
	_hurrah(x, 0.8)
	battle.hud.banner("「%s」" % k.name, "%s 크게 밀렸다" % World.i_ga(side_name(1 - x)), x == 0, 2.0)


## 힘겨루기: 무기가 맞물려 부르르 떨고, 고리가 겹칠 때 누르면 밀어붙인다
func _lock_script(delta: float) -> void:
	var u := float(mv.t)
	if _when(0.14, delta):
		for s in sad:
			s.swing(s.pick(false), 0.32, 1.0)
	if _when(0.46, delta):
		for s in sad:
			s.lock(true)
		log.clangs += 1
		_spark(0.5, 0.4)
		_spark(0.5, 0.8)
		Game.sfx("clang", 2.0, _tone() * 0.9)
		Game.sfx("officer_shout", -6.0, 0.95)
		Game.add_shake(0.5)
		_cue(0.90)
	if u > 0.46 and not _blow.has("w"):
		var sway := sin((u - 0.46) * 5.6) * 0.42
		var shove: float = {"perfect": 0.85, "good": 0.45}.get(sync.get("how", ""), 0.0)
		mv.press = lerpf(mv.press, clampf(sway + shove, -1.0, 1.0), 1.0 - exp(-9.0 * delta))
		sad[0].press = mv.press
		sad[1].press = -float(mv.press)
		if fposmod(u, 0.13) < delta:
			battle.fx.splash(contact() + Vector3(0, 0.1, 0), Vector3(randf_range(-1, 1), 0.6, randf_range(-1, 1)), false)
			Game.sfx("clang", -17.0, randf_range(1.5, 1.8))
		Game.add_shake(0.05)


## 마지막 한 합을 앞둔 북: 점점 빨라진다
func _drums(delta: float) -> void:
	_beat_t -= delta
	if _beat_t > 0.0:
		return
	var k := clampf(float(mv.t) / float(mv.len), 0.0, 1.0)
	_beat_t = 0.72 if mv.name == "part" else lerpf(0.52, 0.17, k)
	Game.sfx("drum", -4.0 if mv.name == "part" else -2.0, 0.62)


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
		b.swing(b.pick(false), sec, 1.2)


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
			if not q.r.has("mute"):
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
	sync = {}
	show.brink = -1.0
	var crossed: bool = mv.get("name", "") == "cross" and mv.t > float(mv.hit)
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
	if crossed:
		Game.music("chase", -6.0)
	else:
		_sil = 0.30          # 그림자는 마지막 한 합에서 이미 보았다
	Game.slowmo(0.16, 1.15)
	Game.sfx("gong", 0.0, 0.8)
	Game.sfx("hit_heavy", 2.0, 0.8 * float(TONE[a.arm.kind]))
	Game.sfx("swing_heavy", 0.0, 0.7)
	Game.add_shake(1.0)
	battle.fx.splash(b.chest(), Vector3(way.x, 0.5, way.y), true, true)
	battle.fx.ring(battle.gpos(b.at, 0.0), 3.4, win, 0.5)
	b.doll.vigor.bump(-2.0)
	if win and battle.foe_id == "xiangyu":
		b.flinch(1.0, 1.5)          # 항우는 말에서 떨어지지 않는다: 말머리를 돌린다
		b.stumble(0.8)
	else:
		# 무기마다 떨어지는 꼴이 다르다: 창은 꿰어 뒤로 날리고, 극은 걸어 제 쪽으로 끌어내리고, 도끼는 높이 튕긴다
		var w2 := Mounted.way(a.arm.kind)
		b.unseat(-way * 0.6 + a.dir() * 0.9 if w2 == "hook" else way + a.dir() * 0.4, FELL[w2][0], FELL[w2][1])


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
			if fate() == "caught" and Game.voice_text(battle.hero_id, "b_felled").contains("베었"):
				speak(battle.hero_id, our_name(), "적장을 잡았다!", 2.0)          # 한신의 녹음은 「적장을 베었다!」: 사로잡은 때에는 글로만
			else:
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
	show.queue_free()
	show = null
	cam = null
	battle.cine_fov = 0.0
	for k in ["rush", "hot", "sil"]:
		battle.post_mat.set_shader_parameter(k, 0.0)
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
	for m in _mounted:
		if is_instance_valid(m):
			m.stable(false, not win and m.who == (h if proxy == null else proxy))          # 진 사람은 걸어서 돌아온다
	_mounted = []
	battle.cam_focus = h.position + Vector3(0, 1.6, 0)
	battle._cine_snap = true
	proxy = null


# ---------- 화면(hud.gd의 _draw_hud가 부른다. 그리는 것은 duel_show.gd) ----------
const GOOD := Color("#2c5e50")
const BAD := Color("#a31f12")


func draw(_hud, S: Vector2) -> void:
	if show != null and is_instance_valid(show):
		show.draw_fight(S)


## 지금 무엇을 하면 좋은지 한 줄로
func advice() -> Array:
	if float(_hint.t) < 1.9:
		return [_hint.text, Game.INK]
	if mv.get("name", "") in Bout.TRICKS:
		return ["", Game.INK]
	var hers := int(mv.get("art", mv.x if mv.get("name", "") == "art" else -1))
	if hers == 1:
		return ["적장의 필살기다 — 막아서 버텨라!", BAD]
	if hers == 0:
		return ["고리가 겹칠 때 눌러 힘을 실어라", GOOD]
	if Bout.ready(bout.us) and not wish_art:
		return ["기세가 찼다 — %s 필살기!" % Game.button_name("ultimate"), BAD]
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


## 싸움터 위의 안내: 적장이 부른다 / 이름을 부를 수 있다. 나설 사람마다 형세를 말로 보인다(숫자는 보이지 않는다)
func draw_ask(hud, S: Vector2) -> void:
	panel = Rect2()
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
	panel = Rect2(x, y, w, hgt)
	hud._panel(panel)
	hud._panel(panel)          # 뒤의 이름표가 비치지 않게 한 겹 더
	var yy := y + 8.0
	if ask.is_empty():
		# 뜬 뒤 다섯 숨 동안 붉은 테두리가 뛴다
		var beat := (0.5 + 0.5 * sin(_call_t * 7.0)) * clampf(6.0 - _call_t, 0.0, 1.0)
		hud.canvas.draw_rect(Rect2(x - 4, y - 4, w + 8, hgt + 8), Color(Game.HAN, 0.85 * beat), false, 4.0)
		hud._t(Vector2(x + 20, y + 76), "이기면 적 전군의 기세가 꺾인다", 20, BAD, Game.font_bold)
	else:
		var f := card(battle.foe_id)
		hud._t(Vector2(x + 18, yy + 32), "%s %s" % [World.i_ga(foe_name()), "나왔다" if ask.get("ours", false) else "부른다"], 28, BAD, Game.font_bold)
		hud._t(Vector2(x, yy + 32), "무력 %d · %s" % [int(f.get("str", 72)), Arms.kind_name(Arms.of(battle.foe_id))], 24, Game.INK, Game.font_bold, HORIZONTAL_ALIGNMENT_RIGHT, w - 18.0)
		hud._t(Vector2(x + 18, yy + 62), "그냥 두면 %s" % ("%s 나선다" % World.i_ga(battle.hero_name) if ask.get("ours", false) else "거절한다"), 20, Game.INK3, Game.font_bold)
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
			hud._t(Vector2(x + 30 + kw, yy + 44), "무력 %d%s · %s" % [roundi(s.base), " → %d (다쳤다)" % roundi(s.might) if hurt else "", Arms.kind_name(s.arm)], 19, BAD if hurt else Game.INK3, Game.font_bold)
			hud._t(Vector2(x, yy + 34), Show.hope(o), 25, Show.shade(o), Game.font_bold, HORIZONTAL_ALIGNMENT_RIGHT, w - 18.0)
		yy += rh
