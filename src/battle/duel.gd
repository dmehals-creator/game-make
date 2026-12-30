extends Node3D
## 일기토(12/29 운영자: "일기토가 빠지면 섭섭하지"). 설계 design.md 0-11절 다, 근거 history.md 30절.
## 체력이 아니라 기세 저울 하나(gauge −1 … +1)를 밀고 당긴다. 적장의 예비 동작을 읽는 싸움:
##   흰 기운 = 막아서 되치기 · 붉은 기운 = 막을 수 없으니 피하기 · 빈틈 = 세게 치기. 빈틈이 아닐 때 휘두르면 막히고 되맞는다.
## 싸움터(crowd · army)는 그동안 멈춘다: battle.gd의 _physics_process가 on이면 tick만 부른다.
## 흐름: (field_tick: 부른다 · 받는다 · 거절) → ring 물러서기 → charge 말 달려 첫 합 → fight → last 마지막 일격 → 끝(_settle)

const Officer = preload("res://src/battle/officer.gd")
const Doll = preload("res://src/hero/doll.gd")
const Crowd = preload("res://src/battle/crowd.gd")
const Army = preload("res://src/battle/army.gd")
const Battlefield = preload("res://src/battle/battlefield.gd")
const Mannequin = preload("res://src/render/mannequin.gd")
const Heroes = preload("res://src/hero/heroes.gd")

const RING := 14.0
const ASK_SEC := 11.0
const NEAR_CALL := 17.0            # 적장의 부대에 이만큼 다가가면 이름을 부를 수 있다
const PARRY := 0.30                # 막기를 누른 뒤 이 안에 맞으면 되치기
const PACE := 0.42                 # 저울이 움직이는 빠르기: 한 판이 60~90초가 되게
const LONG := 62.0                 # 이보다 길어지면 한 수 한 수가 커진다
## 버릇: 붉은 기운의 몫 · 예고(초) · 빈틈(초) · 다음 수까지(초) · 잇달아 치는 수 · 얼마나 아픈가 · 빈틈이 아닐 때 맞고 되받는 몫
## tele 예고(초) · runs 초식의 차례(w 막을 수 · r 피할 수). 같은 장수는 늘 같은 차례를 쓰니 겨룰수록 읽힌다(12/30 「일기토가 읽기 어려움」)
const HARD_TELE := 0.63            # 어려움은 예고가 짧다(M4-4까지의 빠르기)
const LEARN := 3                   # 처음 이만큼의 합은 예고를 1.5초로
const HABIT := {
	"fierce": {"red": 0.42, "tele": 1.05, "gap": 1.15, "wait": [0.25, 0.6], "runs": ["wwr", "rwr", "wrr"], "bite": 1.05, "back": 0.6},
	"spear": {"red": 0.28, "tele": 1.02, "gap": 1.05, "wait": [0.35, 0.7], "runs": ["www", "wrw", "wwr"], "bite": 1.0, "back": 0.7},
	"guard": {"red": 0.22, "tele": 1.18, "gap": 0.88, "wait": [0.5, 1.0], "runs": ["ww", "wwr", "wrw"], "bite": 0.95, "back": 0.9},
	"xiangyu": {"red": 0.60, "tele": 1.00, "gap": 0.98, "wait": [0.2, 0.5], "runs": ["rrw", "wrr", "rwr"], "bite": 1.3, "back": 0.8},
	"jibu": {"red": 0.25, "tele": 1.22, "gap": 0.72, "wait": [0.45, 0.9], "runs": ["wrw", "ww", "wwr"], "bite": 1.0, "back": 1.0},
	"fankuai": {"red": 0.5, "tele": 1.10, "gap": 1.1, "wait": [0.3, 0.6], "runs": ["wrr", "rw", "rwr"], "bite": 1.15, "back": 0.7},
}
## 부르면 나오는 몫(성격마다). 신중한 장수는 전세가 크게 기울어야 나온다
const COMES := {"fierce": 1.0, "spear": 0.65, "guard": 0.12}
const TAUNT := {"hanxin": "나와서 겨루자! 군사를 더 죽일 것 없다!", "xiangyu": "나와라! 나와 자웅을 가리자!", "liubang": "거기 숨은 이, 얼굴이나 봅시다!", "yuji": "숨지 말고 나오시지요."}

var battle = null
var war = null
var on := false
var done := false                  # 한 싸움에 한 번
var ask := {}                      # 적장이 부르는 중 {t}
var _call_t := 0.0                 # 부를 수 있게 된 지(처음 얼마 동안 크게 알린다)
var can_call := false              # 화면에 「이름을 부른다」를 띄운다
var calls := 0
var gauge := 0.0
var step := ""
var t := 0.0
var bouts := 0                     # 합
var parries := 0
var said := {}                     # 처음 몇 번만 단추를 알려 준다
var foe = null                     # 적장(officer.gd). 몸만 빌리고 움직임은 여기서 정한다
var proxy = null                   # 대신 나간 동료(companion.gd)
var st := "wait"                   # 적장: wait · tele · swing · open · reel
var st_t := 0.0
var kind := ""                     # white · red
var act := {}
var win := false
var cry := {}                      # 마지막 붓글씨 {text, sub, t}
var _wait := 1.0
var _tele := 0.7
var _hit := false
var _gap := 1.0
var _run := ""                     # 지금 쓰는 초식의 차례
var _run_i := 0                    # 그 가운데 몇째 수인가
var _run_k := -1
var _quick := false
var _took := 0.0                   # 이번 빈틈에 얻은 것
var _h := {}                       # 이 적장의 버릇
var _bite := 1.0
var _c := Vector2.ZERO             # 겨루는 자리의 가운데
var _a := Vector2(0, -1)           # 우리 → 적장
var _from := {}
var _to := {}
var _save := {}
var _mounts := []
var _light: OmniLight3D
var _asks := false
var _ask_at := 0.0
var _call_cd := 0.0
var _cam_yaw := 0.0
var _circle := 1.0
var _ph := 0.0
var _blocked := 0.0
var _px := {}                      # 동료가 대신 싸울 때의 셈
var log := {"sec": 0.0}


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


## 이제 부를 수 없나(이미 겨루었거나, 두 번 불러도 나오지 않았다)
func spent() -> bool:
	return not on and (done or calls >= 2 and _call_cd < 18.0)


func foe_name() -> String:
	return String(battle.cfg.get("them_leader", ""))


func our_name() -> String:
	return proxy.title if proxy != null else battle.hero_name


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
	if done or on or war.army.over or battle.phase != "hold" or battle.officer != null or war.king != null and war.king.came or war.grand.showing() or battle.hero.state == "dead":
		ask = {}
		return
	_call_cd -= delta
	if not ask.is_empty():
		ask.t += delta
		if Input.is_action_just_pressed("lock") or battle.hero._pressed("lock"):
			begin(null)
		elif ask.t > ASK_SEC:
			refuse()
		return
	if _asks and war.clock > _ask_at:
		_asks = false
		ask = {"t": 0.0}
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
	if not a.up() or a.wise:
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
	bouts = 0
	var h = battle.hero
	_save = {"momentum": h.momentum, "yaw": battle.cam_yaw, "goal": battle.objective, "spot": h.pos2(), "mates": battle.allies.map(func(a): return a.pos2())}
	h.momentum = 0.0
	h.bot = null if h.bot == null else {}
	# 자리: 영웅의 조금 앞, 막힌 곳 · 강 · 언덕을 비켜서
	var u = lead_unit()
	_a = Vector2(0, -1)
	if u != null and u.pos.distance_to(h.pos2()) > 2.0:
		_a = (u.pos - h.pos2()).normalized()
	_c = h.pos2() + _a * 7.0
	_c = Vector2(clampf(_c.x, -36.0, 36.0), clampf(_c.y, -58.0 if not Battlefield.moat else -48.0, 0.0))
	if war.siege != null:
		_c = Vector2(15.0 if h.pos2().x >= 0.0 else -15.0, -56.0 if not Battlefield.moat else -48.0)          # 충차와 운제의 길을 비킨다
	if Battlefield.bed_on:
		var bz: float = Battlefield.bed_z(_c.x)
		if absf(_c.y - bz) < 13.0:
			_c.y = bz + (13.0 if _c.y > bz else -13.0)
	if Battlefield.hill != Vector2.INF and _c.distance_to(Battlefield.hill) < 22.0:
		_c = Battlefield.hill + (_c - Battlefield.hill).normalized() * 22.0
	_a = Vector2(signf(_a.x) if absf(_a.x) > 0.3 else 1.0, _a.y * 0.6).normalized()
	_make_foe()
	_h = (HABIT.get(battle.foe_id, HABIT[foe.style]) as Dictionary).duplicate()
	var lv := clampi(int(Game.settings.difficulty), 0, 2)
	var str_us := _might(proxy.cid if proxy != null else battle.hero_id, 78.0)
	var str_em := _might(battle.foe_id, 72.0)
	_bite = float(_h.bite) * [0.72, 1.0, 1.22][lv] * clampf(1.0 + (str_em - str_us) * 0.006, 0.78, 1.3)
	_h.tele = float(_h.tele) * [1.15, 1.0, HARD_TELE][lv]
	_px = {"odds": clampf(0.5 + (str_us - str_em) / 70.0, 0.12, 0.88), "next": 0.6}
	_ring_up()
	_light = OmniLight3D.new()
	_light.omni_range = 5.0
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	add_child(_light)
	battle.cine_cam = true
	battle.hud.banners.clear()
	battle.hud.faces.hide_speech()
	battle.hud.ink_wipe(0.9)
	Game.music("chase", -6.0)
	Game.sfx("drum", 0.0, 0.7)
	_go("ring")
	war.stats["duel"] = 0


static func _might(id: String, def: float) -> float:
	return float(World.sample_char(id).get("str", def)) if id != "" else def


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
	battle.officer = foe             # 영웅의 겨눔 · 막는 쪽 · 칼 궤적이 이 사람을 본다(officer.gd의 tick은 부르지 않는다)


## 두 군대가 둥글게 물러난다
func _ring_up() -> void:
	var cr = battle.crowd
	_from = {}
	_to = {}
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
		if l < RING + 10.0:
			var n := d / l if l > 0.1 else Vector2.RIGHT.rotated(cr.rnd[i] * TAU)
			_from[i] = cr.pos[i]
			_to[i] = cr._clamp_field(_c + n * (RING + l * 0.42 + cr.rnd[i] * 0.8), i)
	cr.strikes = PackedInt32Array()
	var from_wall: bool = war.siege != null and war.siege.mine          # 지키는 싸움: 나머지는 벽 위에서 내려다본다
	for k in battle.allies.size():
		var a = battle.allies[k]
		if a != proxy and not from_wall:
			var side := -_a.rotated(0.55 * (k + 1) * (1.0 if k % 2 == 0 else -1.0))
			a.place(battle.clamp_hero(_c + side * (RING - 1.5)), atan2(-side.x, -side.y))
	if proxy != null and not from_wall:
		battle.hero.position = battle.gpos(battle.clamp_hero(_c - _a.rotated(0.4) * (RING - 1.0)), 0.0)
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


# ---------- 말 ----------
func _mount(team: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = Mannequin.crowd_mesh(Mannequin.K_CAV, false)
	mm.instance_count = 1
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m: ShaderMaterial = Mannequin.crowd_material(Mannequin.K_CAV).duplicate()
	m.set_shader_parameter("riderless", 1.0)
	m.set_shader_parameter("han_col", battle.our_color())
	m.set_shader_parameter("zhao_col", battle.enemy_color())
	mi.material_override = m
	mi.extra_cull_margin = 4.0
	mi.set_meta("team", team)
	add_child(mi)
	return mi


const SEAT := {"leg_r": Vector3(-1.10, 0.0, -0.52), "knee_r": Vector3(1.20, 0, 0), "leg_l": Vector3(-1.10, 0.0, 0.52), "knee_l": Vector3(1.20, 0, 0)}

func _ride(who, mi: MultiMeshInstance3D, at: Vector2, dir: Vector2, k: float, delta: float) -> void:
	var y: float = battle.ground_y(at)
	var yaw := atan2(dir.x, dir.y)
	_ph = fmod(_ph + delta * 0.75, 1.0)
	var ph := fmod(_ph + (0.4 if who == foe else 0.0), 1.0)
	mi.multimesh.set_instance_transform(0, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * 1.08), Vector3(at.x, y, at.y)))
	mi.multimesh.set_instance_custom_data(0, Color(1.0, ph, 0.62 if who == foe else 0.12, float(mi.get_meta("team"))))
	var d = who.doll
	who.position = Vector3(at.x, y + 1.62 - 0.98 * d.scale.y + 0.07 * sin(ph * TAU), at.y)
	who.yaw = yaw
	d.rotation.y = yaw
	# 칼을 당겼다가 스치는 순간 벤다
	var stance: Dictionary = who._st if who != battle.hero else {"guard": who._stand(), "acts": who.moves}
	var a: Dictionary = stance.acts["l1"]
	var pose: Dictionary = Doll.sample(a["keys"], clampf(k, 0.0, 0.7)).duplicate()
	pose.merge(SEAT, true)
	pose["hips"] = Vector3.ZERO
	pose["hips_y"] = 0.0
	pose["torso"] = (pose.get("torso", Vector3.ZERO) as Vector3) + Vector3(0.18, 0, 0)
	d.apply(pose, 26.0, delta)
	d.set_cape(1.4)


# ---------- 겨루는 동안 ----------
func _go(s: String) -> void:
	step = s
	t = 0.0


func spot() -> Vector2:
	return _c


func us():
	return proxy if proxy != null else battle.hero


func skip() -> bool:
	return battle.skip_pressed()


func tick(delta: float) -> void:
	t += delta
	log.sec += delta
	_crowd_tick(delta)
	cry["t"] = float(cry.get("t", 0.0)) + delta
	match step:
		"ring":
			if t >= 0.42 and _mounts.is_empty():
				_mounts = [_mount(0), _mount(1)]
			if not _mounts.is_empty():
				_ride(us(), _mounts[0], _c - _a * 12.5 + _side() * 0.95, _a, 0.0, 0.0001 if t > 0.6 else delta)
				_ride(foe, _mounts[1], _c + _a * 12.5 - _side() * 0.95, -_a, 0.0, 0.0001 if t > 0.6 else delta)
			if t >= 2.3 or t > 0.8 and skip():
				_go("charge")
				Game.sfx("gallop", 0.0)
				Game.sfx("roar", -4.0)
				speak(battle.foe_id, foe_name(), "간다!", 1.2)
		"charge":
			_charge(delta)
		"fight":
			_fight(delta)
		"last":
			_last(delta)
	if on:
		_camera(delta)


func _side() -> Vector2:
	return Vector2(-_a.y, _a.x)


func _charge(delta: float) -> void:
	const HIT := 1.35
	var s := 12.5 * pow(clampf(t / HIT, 0.0, 1.0), 1.7) if t < HIT else 12.5 + 11.0 * (1.0 - exp(-(t - HIT) * 1.6))
	var k := 0.0 if t < HIT - 0.14 else 0.36 + (t - HIT) * 1.6
	_ride(us(), _mounts[0], _c - _a * (12.5 - s) + _side() * 0.95, _a, k, delta)
	_ride(foe, _mounts[1], _c + _a * (12.5 - s) - _side() * 0.95, -_a, k, delta)
	if t >= HIT and t - delta < HIT:
		var at: Vector3 = battle.gpos(_c, 2.1)
		Game.sfx("clang", 2.0, 0.8)
		Game.sfx("hit_heavy", -3.0)
		Game.slowmo(0.22, 0.55)
		Game.add_shake(0.9)
		battle.fx.splash(at, Vector3.UP, false)
		battle.fx.splash(at, Vector3(_side().x, 0.4, _side().y), false)
		battle.fx.dust(battle.gpos(_c, 0.0), 3.0, 14, 1.4)
	if t >= HIT + 0.9 and t - delta < HIT + 0.9:
		battle.hud.ink_wipe(0.8)
	if t >= HIT + 1.3:
		for m in _mounts:
			m.queue_free()
		_mounts = []
		us().position = battle.gpos(_c - _a * 2.6, 0.0)
		us().yaw = atan2(_a.x, _a.y)
		foe.position = battle.gpos(_c + _a * 2.6, 0.0)
		foe.yaw = atan2(-_a.x, -_a.y)
		battle.hero.state = "idle"
		battle.hero.act = {}
		battle.hero.vel = Vector2.ZERO
		battle.hero.control = proxy == null
		st = "wait"
		st_t = 0.0
		_wait = 1.1
		_go("fight")
		if proxy == null:
			battle.say(battle.hero_id, "b_duel", 5, 0.2)


## 화면과 봇이 읽는다: 지금 적장이 무엇을 하려는가. left = 닿기까지 남은 초
func tell() -> Dictionary:
	if step != "fight" or proxy != null:
		return {}
	if st == "tele":
		return {"kind": kind, "left": maxf(0.0, _tele - st_t), "k": clampf(st_t / _tele, 0.0, 1.0)}
	if st in ["open", "reel"]:
		return {"kind": "open", "left": maxf(0.0, _gap - st_t), "k": clampf(st_t / _gap, 0.0, 1.0)}
	return {}


func _fight(delta: float) -> void:
	if proxy != null:
		_proxy_fight(delta)
		return
	var h = battle.hero
	h.momentum = 0.0
	h.grit = 0.0
	battle.cam_yaw = _cam_yaw
	h.cam_yaw = _cam_yaw
	h.tick(battle.held(h, delta))
	var to: Vector2 = foe.pos2() - h.pos2()
	var d := to.length()
	# 겨루는 동안에는 늘 적장을 마주 본다(구를 때만 빼고)
	if d > 0.3 and (h.state in ["idle", "guard"] or h.state == "action" and not String(h.act.get("name", "")) in ["dodge", "hit"] and h.act_t < 0.16):
		h.yaw = lerp_angle(h.yaw, atan2(to.x, to.y), 1.0 - exp(-20.0 * delta))
	if d < 1.25 and d > 0.05 and h.state != "action":
		var q: Vector2 = battle.clamp_hero(foe.pos2() - to / d * 1.25, h.pos2())
		h.position = battle.gpos(q, 0.0)
	_foe_tick(battle.held(foe, delta), -to, d)
	if absf(gauge) >= 1.0:
		_end(gauge > 0.0)


func _turn(s: String) -> void:
	st = s
	st_t = 0.0


func _foe_tick(delta: float, to: Vector2, d: float) -> void:
	st_t += delta
	_blocked = maxf(0.0, _blocked - delta)
	var move := Vector2.ZERO
	var dir := to / maxf(d, 0.05)
	var pose: Dictionary = foe._st.guard
	var face := 9.0
	var glow := 0.0
	var spin := 0.0
	match st:
		"wait":
			# 사정거리 언저리를 돈다
			if d > 3.1:
				move = dir * (4.6 if d > 5.0 else 3.0)
			elif d < 2.1:
				move = -dir * 2.0
			else:
				move = Vector2(-dir.y, dir.x) * 1.1 * _circle
			_ph = fmod(_ph + delta * (0.5 + move.length() * 0.45), 1.0)
			if move.length() > 2.4:
				pose = battle.hero.run_in(foe._st, _ph, 0.55)
			if _blocked > 0.0:
				pose = foe._st.block
			if st_t >= _wait and d < 4.6:
				_choose()
		"tele":
			var peak: float = act["hits"][0][0]
			var rate := 1.05 / float(act["dur"])
			pose = Doll.Vigor.swell(Doll.sample(act["keys"], clampf(peak + (st_t - _tele) * rate, 0.0, 1.0)), foe._st.guard, 1.0 + 0.32 * smoothstep(0.0, _tele * 0.8, st_t))
			glow = smoothstep(0.0, 0.2, st_t)
			var left := _tele - st_t
			if left < 0.24 and d > 1.7:
				move = foe.forward2() * minf(13.0, (d - 1.6) / maxf(left, 0.03))
				face = 4.0
			if left <= 0.0:
				_strike(d)
		"swing":
			var peak2: float = act["hits"][0][0]
			pose = Doll.sample(act["keys"], clampf(peak2 + st_t * 1.15 / float(act["dur"]), 0.0, 1.0))
			face = 0.5
			if act.has("spin"):
				spin = float(act["spin"]) * TAU * smoothstep(0.0, 0.7, st_t / (float(act["dur"]) * 0.6))
			if st_t > float(act["dur"]) * 0.55:
				if _gap > 0.0:
					_took = 0.0
					_turn("open")
				else:
					_rest(0.5 if _run_i < _run.length() else 1.3)
		"open", "reel":
			# 빈틈: 헛친 몸이 앞으로 쏠리거나, 되치인 몸이 젖혀진다
			pose = foe._st.acts["hit"]["keys"][0][1] if st == "reel" else Doll.mix_pose(foe._st.guard, {"torso": Vector3(0.55, 0.3, 0), "head": Vector3(0.2, 0, 0), "hips_y": -0.18, "leg_r": Vector3(-0.8, 0, -0.1), "knee_r": Vector3(0.8, 0, 0), "leg_l": Vector3(0.5, 0, 0.1), "knee_l": Vector3(0.7, 0, 0)}, 0.85)
			face = 1.0
			if st_t >= _gap:
				_rest(0.6 if _run_i < _run.length() else 1.3)
	_light.light_energy = glow * 3.0
	_light.light_color = Color(1.0, 0.25, 0.12) if kind == "red" else Color(1.0, 0.97, 0.88)
	_light.position = foe.position + Vector3(0, 1.9, 0) + Vector3(foe.forward2().x, 0, foe.forward2().y) * 0.6
	foe.doll.set_flash(glow * (0.30 + 0.25 * sin(st_t * 38.0)) if st == "tele" else 0.0)
	foe.yaw = lerp_angle(foe.yaw, atan2(dir.x, dir.y), 1.0 - exp(-face * delta))
	var np: Vector2 = foe.pos2() + move * delta
	var off := np - _c
	np = _c + off.limit_length(8.6)
	foe.position = battle.gpos(np, 0.0)
	foe.doll.rotation.y = foe.yaw + spin
	foe.doll.apply(pose, 32.0, delta)
	foe.doll.set_cape(move.length() / 6.0)


func _rest(k: float) -> void:
	_wait = randf_range(_h.wait[0], _h.wait[1]) * k * (0.8 if gauge > 0.5 else 1.0)          # 몰리면 더 서두른다
	_circle = 1.0 if randf() < 0.5 else -1.0
	_turn("wait")


func _choose(quick := false) -> void:
	_quick = quick
	if quick:
		kind = "white"          # 되받아치는 수는 차례에 들지 않는다
	else:
		if _run_i >= _run.length():
			# 새 초식: 방금 쓴 것은 피해서 고른다
			var runs: Array = _h.runs
			_run_k = (_run_k + 1 + randi() % (runs.size() - 1)) % runs.size() if _run_k >= 0 else 0
			_run = runs[_run_k]
			_run_i = 0
		kind = "red" if _run[_run_i] == "r" else "white"
		_run_i += 1
	var names: Array = ["h1", "h3", "h2"] if kind == "red" else ["l1", "l2", "l3"]
	act = foe._st.acts[names[randi() % 3]]
	_tele = float(_h.tele) * (0.8 if quick else randf_range(0.96, 1.08)) * (1.12 if kind == "red" else 1.0) * (0.94 if gauge > 0.5 else 1.0)
	if bouts < LEARN and int(Game.settings.difficulty) < 2:
		_tele = maxf(_tele, 1.5)
	_hit = false
	bouts += 1
	Game.sfx("officer_shout", -6.0 if kind == "white" else -1.0, 1.1 if kind == "white" else 0.85)
	_turn("tele")


func swell_k() -> float:
	return 1.0 + clampf((t - LONG) / 14.0, 0.0, 3.0)


func push(v: float) -> void:
	gauge = clampf(gauge + v * swell_k() * (PACE if proxy == null else 1.0), -1.0, 1.0)


## 적장의 칼이 닿는 순간
func _strike(d: float) -> void:
	_turn("swing")
	Game.sfx("swing_heavy" if kind == "red" else "swing", 0.0, 0.85)
	var h = battle.hero
	var mid: Vector3 = (h.global_position + foe.global_position) * 0.5 + Vector3(0, 1.4, 0)
	var way: Vector2 = foe.forward2()
	_gap = 0.0
	if h.inv_t > 0.0 or d > (3.7 if kind == "red" else 3.1):
		# 헛손질: 크게 휘두를수록 크게 빈다
		_gap = float(_h.gap) * (1.0 if kind == "red" else 0.72)
		push(0.035)
		if h.inv_t > 0.0:
			battle.hud.pop("피했다!", true)
			Game.slowmo(0.45, 0.25)
		return
	if h.state == "guard" and kind == "white":
		if h.guard_t <= PARRY:
			parries += 1
			h.parries += 1
			push(0.055)
			battle.hud.pop("되치기!", true)
			battle.stop(0.05, [h, foe], PackedInt32Array(), true)
			Game.slowmo(0.35, 0.32)
			Game.sfx("clang", 1.0)
			Game.add_shake(0.6)
			battle.cam_hit(-way, 16.0, 4.0)
			battle.fx.splash(mid, Vector3.UP, false)
			foe.doll.vigor.bump(-1.5)
			_gap = float(_h.gap)
			_took = 0.0
			_turn("reel")
			return
		Game.sfx("clang", -4.0, 1.15)
		battle.fx.splash(mid, Vector3.UP, false)
		battle.cam_hit(way, 8.0)
		h.vel = way * 5.0
		push(-0.02 * _bite)
		return
	# 맞았다
	push((-0.17 if kind == "red" else -0.115) * _bite)
	Game.sfx("hurt", -1.0)
	Game.sfx("hit_heavy", -2.0)
	battle.stop(0.05, [h, foe], PackedInt32Array(), true)
	Game.add_shake(0.7 if kind == "red" else 0.45)
	battle.cam_hit(way, 14.0, 3.0)
	battle.hud.hurt_flash = 1.0
	battle.fx.splash(h.global_position + Vector3(0, 1.3, 0), Vector3(way.x, 0.4, way.y), true)
	if h.state == "guard" and kind == "red":
		battle.hud.pop("막을 수 없다 — 피하라", false)
	h.combo = 0
	h._start("hit", Vector2.ZERO)
	h.inv_t = 0.35
	h.hit_t = 0.12
	h.hit_glow = 1.0
	h.doll.vigor.bump(-1.7)
	h.vel = way * 6.0


## 영웅의 칼(battle.strike가 넘겨준다)
func hero_hits(rng: float, heavy: bool) -> int:
	if step != "fight" or proxy != null:
		return 0
	var h = battle.hero
	var d: Vector2 = foe.pos2() - h.pos2()
	if d.length() > rng + 0.7:
		return 0
	var dir := d.normalized()
	var at: Vector3 = foe.global_position + Vector3(0, 1.4, 0) - Vector3(dir.x, 0, dir.y) * 0.4
	if st in ["open", "reel"]:
		var v := 0.095 if heavy else 0.032
		v = minf(v, maxf(0.0, 0.15 - _took))
		_took += v
		push(v)
		foe.doll.set_flash(1.0)
		foe.doll.vigor.bump(-1.8 if heavy else -0.8)
		foe.position = battle.gpos(foe.pos2() + dir * (0.9 if heavy else 0.25), 0.0)
		Game.sfx("hit_heavy" if heavy else "hit", 0.0)
		battle.stop(0.05 if heavy else 0.03, [h, foe], PackedInt32Array(), heavy)
		Game.add_shake(0.6 if heavy else 0.25)
		battle.cam_hit(dir, 15.0 if heavy else 7.0, 4.0 if heavy else 0.0)
		battle.fx.splash(at, Vector3(dir.x, 0.4, dir.y), true, heavy)
		if heavy:
			_gap = minf(_gap, st_t + 0.35)          # 크게 맞으면 물러나 다시 자세를 잡는다
		return 1
	if st == "tele":
		battle.fx.splash(at, Vector3.UP, false)
		Game.sfx("clang", -8.0, 1.3)
		return 1
	# 빈틈이 아니다: 막히고, 되받는다
	Game.sfx("clang", -3.0, 0.95)
	battle.fx.splash(at, Vector3.UP, false)
	_blocked = 0.3
	push(-0.022 if heavy else -0.010)
	h.vel = -dir * (5.0 if heavy else 2.0)
	if st == "wait" and randf() < (1.0 if heavy else float(_h.back)):
		_choose(true)
	return 1


## 동료가 대신 나갔을 때: 힘을 견주어 한 합씩
func _proxy_fight(delta: float) -> void:
	_px.next -= delta
	var a = proxy
	var to: Vector2 = foe.pos2() - a.pos2()
	var d := to.length()
	var pose_a: Dictionary = a._st.guard
	var pose_f: Dictionary = foe._st.guard
	var u: float = _px.get("u", 9.0) + delta
	_px["u"] = u
	if _px.next <= 0.0:
		_px.next = 1.35
		_px["u"] = 0.0
		_px["ours"] = randf() < float(_px.odds)
		_px["mv"] = ["l1", "l2", "h1", "h3", "l3"][randi() % 5]
		_px["hit"] = false
		bouts += 1
	if u < 1.1 and _px.has("mv"):
		var ours: bool = _px.ours
		var who = a if ours else foe
		var ac: Dictionary = who._st.acts[_px.mv]
		var peak: float = ac["hits"][0][0]
		var p: Dictionary = Doll.sample(ac["keys"], clampf(peak + (u - 0.5) * 1.1 / float(ac["dur"]), 0.0, 1.0))
		var rec: Dictionary = foe._st.block if ours else a._st.block
		if u > 0.5:
			var o = foe if ours else a
			rec = o._st.acts["hit"]["keys"][0][1]
			if not _px.hit:
				_px.hit = true
				push((0.26 if ours else -0.26) * randf_range(0.8, 1.25))
				o.doll.vigor.bump(-1.5)
				Game.sfx("clang" if randf() < 0.6 else "hit_heavy", -1.0)
				battle.stop(0.05, [a, foe], PackedInt32Array(), true)
				Game.add_shake(0.4)
				battle.fx.splash(o.global_position + Vector3(0, 1.4, 0), Vector3.UP, false)
				var back: Vector2 = (to if ours else -to).normalized()
				o.position = battle.gpos(o.pos2() + back * 0.7, 0.0)
		pose_a = p if ours else rec
		pose_f = rec if ours else p
		if d > 2.0 and u < 0.5:
			who.position = battle.gpos(who.pos2() + (to if ours else -to) / d * minf(d - 1.9, 7.0 * delta), 0.0)
	a.yaw = atan2(to.x, to.y)
	foe.yaw = atan2(-to.x, -to.y)
	a.doll.rotation.y = a.yaw
	foe.doll.rotation.y = foe.yaw
	a.doll.vigor.at_ease = false
	a.doll.apply(pose_a, 32.0, delta)
	foe.doll.apply(pose_f, 32.0, delta)
	if t > 0.8 and skip():
		push(1.0 if randf() < clampf(float(_px.odds) + gauge * 0.4, 0.05, 0.95) else -1.0)
		gauge = signf(gauge) if absf(gauge) > 0.02 else -1.0
	if absf(gauge) >= 1.0:
		_end(gauge > 0.0)


# ---------- 마지막 일격 ----------
func _end(w: bool) -> void:
	win = w
	_light.light_energy = 0.0
	battle.hero.control = false
	cry = {"t": 0.0, "text": "%s 對 %s" % [our_name(), foe_name()], "sub": ""}
	Game.slowmo(0.2, 1.1)
	Game.sfx("gong", 0.0, 0.8)
	var a = us() if win else foe
	var b = foe if win else us()
	_save["dir"] = (b.pos2() - a.pos2()).normalized() if a.pos2().distance_to(b.pos2()) > 0.1 else _a
	_save["pa"] = a.pos2()
	_save["pb"] = b.pos2()
	_go("last")


func _last(delta: float) -> void:
	var a = us() if win else foe
	var b = foe if win else us()
	var dir: Vector2 = _save.dir
	var acts: Dictionary = a.moves if a == battle.hero else a._st.acts
	var base: Dictionary = a._stand() if a == battle.hero else a._st.guard
	var k := clampf(t / 0.30, 0.0, 1.0)
	# 이긴 쪽은 스쳐 지나가 등을 보이고 멈춘다. 진 쪽은 한 박자 뒤에 무너진다
	a.position = battle.gpos((_save.pa as Vector2).lerp((_save.pb as Vector2) + dir * 2.6, 1.0 - pow(1.0 - k, 3.0)), 0.0)
	a.yaw = atan2(dir.x, dir.y)
	a.doll.rotation.y = a.yaw
	var ac: Dictionary = acts["h4"]
	a.doll.apply(Doll.Vigor.swell(Doll.sample(ac["keys"], lerpf(0.26, 0.42, k) if t < 1.7 else 0.42 + (t - 1.7) * 0.6), base, 1.15), 40.0, delta)
	a.doll.set_cape(1.2 * (1.0 - k))
	if t >= 0.12 and t - delta < 0.12:
		Game.sfx("hit_heavy", 2.0, 0.8)
		Game.sfx("swing_heavy", 0.0, 0.7)
		Game.add_shake(1.0)
		battle.fx.splash(b.global_position + Vector3(0, 1.4, 0), Vector3(dir.x, 0.5, dir.y), true, true)
		battle.fx.ring(battle.gpos(b.pos2(), 0.0), 3.4, win, 0.5)
		b.doll.vigor.bump(-2.0)
	var fall := smoothstep(0.7, 1.35, t)
	var bst: Dictionary = b._st if b != battle.hero else {"acts": b.moves}
	b.doll.apply(Doll.mix_pose(bst.acts["hit"]["keys"][0][1], {"torso": Vector3(0.62, 0.1, 0), "head": Vector3(0.45, 0, 0), "hips_y": -0.48, "arm_r": Vector3(-0.35, 0, -0.2), "wrist_r": Vector3(1.1, 0, 0),
		"arm_l": Vector3(-0.5, 0, 0.1), "elbow_l": Vector3(-0.4, 0, 0), "leg_r": Vector3(-1.35, 0, -0.1), "knee_r": Vector3(1.4, 0, 0), "leg_l": Vector3(0.2, 0, 0.1), "knee_l": Vector3(1.75, 0, 0)}, fall), 16.0, delta)
	if t >= 1.0 and t - delta < 1.0:
		cry["sub"] = _verdict()
		Game.sfx("roar", 0.0 if win else -5.0)
		if win and proxy == null and fate() in ["caught", "fell"]:
			battle.say(battle.hero_id, "b_felled", 6, 0.3)
	if t >= 3.0 and t - delta < 3.0:
		battle.hud.ink_wipe(0.8)
	if t >= 3.38:
		_settle()


## 이긴 뒤 적장이 어찌 되는가: 왕과 의리가 굳은 사람은 달아난다(원전에서 더 살아 할 일이 있다). 그 밖에는 사로잡는다
func fate() -> String:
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
		return "%s 다쳐 물러난다" % World.i_ga(our_name())
	match fate():
		"back":
			return "항우가 말머리를 돌린다"
		"fled":
			return "%s 말을 버리고 달아났다" % World.i_ga(foe_name())
		"fell":
			return "%s 쓰러졌다" % World.i_ga(foe_name())
	return "%s 사로잡았다" % World.eul(foe_name())


func _settle() -> void:
	on = false
	step = ""
	var h = battle.hero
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
	_light.queue_free()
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
		else:
			proxy.hp = 0.0
			proxy.state = "down"
			proxy.t = 0.0
			proxy.downs += 1
	var home: bool = war.siege != null and war.siege.mine          # 지키던 성이면 벽 위로 돌아온다
	h.position = battle.gpos(battle.clamp_hero(_c - _a * 10.0 if proxy == null and not home else _save.spot), 0.0)
	h.yaw = atan2(_a.x, _a.y)
	if home:
		h.yaw = 0.0
		for k in battle.allies.size():
			battle.allies[k].place(_save.mates[k], 0.0)
	battle.cam_focus = h.position + Vector3(0, 1.6, 0)
	battle._cine_snap = true
	proxy = null


# ---------- 카메라: 두 사람이 함께 보이는 낮은 옆자리 ----------
func _camera(delta: float) -> void:
	var p: Vector2 = us().pos2()
	var q: Vector2 = foe.pos2()
	var mid := (p + q) * 0.5
	var ax := q - p
	var sep := ax.length()
	ax = ax / sep if sep > 0.3 else _a
	if step in ["ring", "charge"] or step == "last":
		ax = _a if step != "last" else _save.dir * (1.0 if win else -1.0)
	var n := Vector2(-ax.y, ax.x)          # 우리가 왼쪽, 적장이 오른쪽에 서는 쪽
	var want := atan2(n.x, n.y)
	_cam_yaw = want if t < 0.05 and step in ["ring", "fight"] else lerp_angle(_cam_yaw, want, 1.0 - exp(-(2.6 if step == "fight" else 5.0) * delta))
	var back := Vector2(sin(_cam_yaw), cos(_cam_yaw))
	var dist := 4.4 + clampf(sep, 2.0, 9.0) * 0.72
	var hi := 1.75
	var look_y := 1.15
	if step == "ring":
		dist = 19.0 - t * 1.6
		hi = 2.6
		mid = _c
	elif step == "charge":
		dist = lerpf(8.5, 6.0, clampf(t / 1.2, 0.0, 1.0))
		hi = 1.3
		look_y = 1.7
		mid = _c + (p - _c) * (0.0 if t < 1.35 else 0.35)
	elif step == "last":
		dist = 5.0
		hi = 1.0
		mid = (_save.pb as Vector2) + (_save.dir as Vector2) * 0.9
	if step == "fight":
		mid += back.rotated(PI * 0.5) * 0.0
	battle.cine_pos = battle.gpos(mid + back * dist, hi)
	battle.cine_look = battle.gpos(mid, look_y)
	battle.lens(0.0 if step == "ring" else dist + 3.4)          # 둘러선 군사는 흐리게, 두 사람만 또렷하게
	if step == "ring" and t < 0.45 or step == "charge" and t < 0.05 or step == "fight" and t < 0.05 or step == "last" and t < 0.05:
		battle._cine_snap = step != "last"


# ---------- 화면(hud.gd의 _draw_hud가 부른다) ----------
func draw(hud, S: Vector2) -> void:
	var ink := Game.INK
	var into := clampf(t / 0.4, 0.0, 1.0) if step == "ring" else 1.0
	var w := 1040.0
	var x := S.x * 0.5 - w * 0.5
	hud._panel(Rect2(x, 26, w, 92), into)
	hud._t(Vector2(x + 24, 64), our_name(), 32, Color(battle.our_color().darkened(0.1), into), Game.font_bold)
	hud._t(Vector2(x, 64), foe_name(), 32, Color(ink, into), Game.font_bold, HORIZONTAL_ALIGNMENT_RIGHT, w - 24.0)
	hud._t(Vector2(x, 62), "일기토", 28, Color(Game.HAN, into), Game.font_brush, HORIZONTAL_ALIGNMENT_CENTER, w)
	var r := Rect2(x + 24, 78, w - 48, 24)
	hud.canvas.draw_rect(r, Color(0.27, 0.25, 0.24, into))
	hud.canvas.draw_rect(Rect2(r.position, Vector2(r.size.x * (gauge + 1.0) * 0.5, r.size.y)), Color(battle.our_color(), into))
	hud.canvas.draw_rect(Rect2(r.position.x + r.size.x * 0.5 - 1.5, r.position.y - 5, 3, r.size.y + 10), Color(Game.PAPER, into))
	hud.canvas.draw_rect(r, Color(ink, into), false, 2.0)
	if step == "last":
		var a := clampf(float(cry.t) / 0.15, 0.0, 1.0)
		hud._brush(Vector2(0, S.y * 0.30), cry.text, 132, Color(Game.HAN if win else ink, a), HORIZONTAL_ALIGNMENT_CENTER, S.x, 16)
		if cry.sub != "":
			hud._swash(Vector2(S.x * 0.5, S.y * 0.30 + 66.0), 760.0, 66.0, 1.0, (t - 1.0) / 0.3)
			hud._t(Vector2(0, S.y * 0.30 + 78.0), cry.sub, 36, ink, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, S.x, 8)
		return
	if step != "fight":
		return
	if proxy != null:
		_keys(hud, S, "%s  넘기기" % Game.button_name("dodge"))
		return
	_keys(hud, S, "흰 기운 %s 막기   ·   붉은 기운 %s 구르기   ·   빈틈 %s 세게" % [Game.button_name("guard"), Game.button_name("dodge"), Game.button_name("heavy")])
	var tl := tell()
	if tl.is_empty() or battle.cam.is_position_behind(foe.global_position):
		return
	# 적장의 몸을 두르는 고리: 바깥 고리가 조여들어 안쪽 고리에 붙는 순간이 누를 때
	var p: Vector2 = battle.cam.unproject_position(foe.global_position + Vector3(0, 1.25, 0))
	var k: float = tl.k
	var c := Color("#c8321e") if tl.kind == "red" else (Color("#fffaf0") if tl.kind == "white" else Color("#3d7c6b"))
	const IN := 96.0
	var now: bool = tl.kind == "open" or float(tl.left) <= PARRY
	if tl.kind == "open":
		hud.canvas.draw_arc(p, 112.0, 0.0, TAU, 64, Color(ink, 0.85), 15.0, true)
		hud.canvas.draw_arc(p, 112.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - k), 64, c, 9.0, true)
	else:
		var rad := lerpf(250.0, IN, k)
		hud.canvas.draw_arc(p, IN, 0.0, TAU, 64, Color(ink, 0.55), 5.0, true)
		if now:
			hud.canvas.draw_circle(p, IN, Color(c, 0.22))
		hud.canvas.draw_arc(p, rad, 0.0, TAU, 64, Color(ink, 0.85), 22.0 if now else 15.0, true)
		hud.canvas.draw_arc(p, rad, 0.0, TAU, 64, c, 15.0 if now else 9.0, true)
	# 무엇을 할지: 큰 붓글씨 하나와 누를 단추
	var word: Array = {"red": ["避", "피하기"], "white": ["防", "막기"], "open": ["擊", "지금"]}[tl.kind]
	var act_key: String = Game.button_name({"red": "dodge", "white": "guard", "open": "heavy"}[tl.kind])
	var wc := Color("#a31f12") if tl.kind == "red" else (Color("#2c5e50") if tl.kind == "open" else ink)
	var hp: Vector2 = battle.cam.unproject_position(battle.hero.global_position + Vector3(0, 1.25, 0))
	var side := 1.0 if p.x >= hp.x else -1.0          # 우리 장수를 가리지 않게 적장의 바깥쪽에
	if p.x + side * 330.0 > S.x - 150.0 or p.x + side * 330.0 < 150.0:
		side = -side
	var at := Vector2(clampf(p.x + side * 330.0, 190.0, S.x - 190.0), clampf(p.y - 60.0, 250.0, S.y - 210.0))
	var pop := 1.0 + 0.35 * (1.0 - clampf(st_t / 0.14, 0.0, 1.0)) + (0.10 if now else 0.0)
	hud._brush(Vector2(at.x - 200, at.y + 40.0), word[0], int(136 * pop), wc, HORIZONTAL_ALIGNMENT_CENTER, 400.0, 16)
	hud._brush(Vector2(at.x - 200, at.y + 104.0), word[1], 50, wc, HORIZONTAL_ALIGNMENT_CENTER, 400.0, 12)
	hud._t(Vector2(at.x - 200, at.y + 146.0), act_key, 28, ink, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, 400.0, 8)
	# 초식의 차례: 지나온 수는 옅게, 지금 수는 크게(다음 수까지 보이니 외울 수 있다)
	if _run.length() > 1 and tl.kind != "open" and not _quick:
		var x0 := p.x - (_run.length() - 1) * 19.0
		for i in _run.length():
			var o := Vector2(x0 + i * 38.0, p.y - 292.0 if p.y > 420.0 else p.y + 292.0)
			var here := i == _run_i - 1
			hud.canvas.draw_circle(o, 15.0 if here else 10.0, Color(ink, 0.9 if i >= _run_i - 1 else 0.35))
			hud.canvas.draw_circle(o, 11.0 if here else 7.0, Color(Color("#c8321e") if _run[i] == "r" else Color("#fffaf0"), 1.0 if i >= _run_i - 1 else 0.35))


func _keys(hud, S: Vector2, s: String) -> void:
	var w := Game.font_bold.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 24).x + 44.0
	hud._panel(Rect2(S.x * 0.5 - w * 0.5, S.y - 58.0, w, 44.0))
	hud._t(Vector2(0, S.y - 27.0), s, 24, Game.INK, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, S.x)


## 싸움터 위의 안내: 적장이 부른다 / 이름을 부를 수 있다
func draw_ask(hud, S: Vector2) -> void:
	if ask.is_empty() and not can_call:
		return
	var key := Game.button_name("lock")
	var rows := []
	if not ask.is_empty():
		rows.append([key, "일기토를 받는다", true])
		for k in battle.allies.size():
			var a = battle.allies[k]
			if a.up() and not a.wise:
				rows.append([Game.button_name("ally_%d" % (k + 1)), "%s 내보낸다" % World.eul(a.title), false])
	else:
		rows.append([key, "%s의 이름을 부른다 (일기토)" % foe_name(), true])
	var w := 440.0
	var hgt := 46.0 * rows.size() + (66.0 if not ask.is_empty() else 44.0)
	var x := S.x - w - 30.0
	var y := S.y * 0.5 - hgt * 0.5 + 60.0
	if ask.is_empty():
		x += (1.0 - minf(1.0, _call_t / 0.25)) * 60.0
	hud._panel(Rect2(x, y, w, hgt))
	var yy := y + 8.0
	if ask.is_empty():
		# 뜬 뒤 다섯 숨 동안 붉은 테두리가 뛴다
		var beat := (0.5 + 0.5 * sin(_call_t * 7.0)) * clampf(6.0 - _call_t, 0.0, 1.0)
		hud.canvas.draw_rect(Rect2(x - 4, y - 4, w + 8, hgt + 8), Color(Game.HAN, 0.85 * beat), false, 4.0)
		hud._t(Vector2(x + 20, y + 76), "이기면 적 전군의 기세가 꺾인다", 20, Color("#8a1c12"), Game.font_bold)
	if not ask.is_empty():
		hud._t(Vector2(x + 18, yy + 32), "%s 부른다" % World.i_ga(foe_name()), 28, Color("#8a1c12"), Game.font_bold)
		hud._t(Vector2(x, yy + 32), "그냥 두면 거절", 20, Game.INK3, Game.font_bold, HORIZONTAL_ALIGNMENT_RIGHT, w - 18.0)
		hud.canvas.draw_rect(Rect2(x + 18, yy + 42, (w - 36.0) * (1.0 - float(ask.t) / ASK_SEC), 4), Game.HAN)
		yy += 52.0
	for r in rows:
		var kw := maxf(40.0, Game.font_bold.get_string_size(r[0], HORIZONTAL_ALIGNMENT_LEFT, -1.0, 22).x + 18.0)
		hud.canvas.draw_rect(Rect2(x + 18, yy + 3, kw, 36), Game.HAN if r[2] else Game.INK)
		hud._t(Vector2(x + 18, yy + 29), r[0], 22, Game.PAPER, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, kw)
		hud._t(Vector2(x + 30 + kw, yy + 30), r[1], 24, Game.INK, Game.font_bold)
		yy += 46.0
