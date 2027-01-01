extends Node3D
## 핵심 전장 5분 — 정형의 클라이맥스를 줄인 판
## 강가에서 버티기(조의 진이 빌 때까지) → 신호 → 붉은 깃발 → 무너지는 조군 추격 → 조나라 부장 → 승리
## 지도에서 들어온 싸움(Game.battle_setup이 있으면): 작전 회의 → 부대 싸움(war.gd·army.gd·mind.gd, 전세가 끝까지 기울 때까지)
##   → 추격 → 적장 → 승리. 결과에 남은 병사 비율(ally_left·enemy_left).

signal finished(result: Dictionary)

const Battlefield = preload("res://src/battle/battlefield.gd")
const Crowd = preload("res://src/battle/crowd.gd")
const Hero = preload("res://src/hero/hero.gd")
const Officer = preload("res://src/battle/officer.gd")
const Ring = preload("res://src/battle/ring.gd")
const Fx = preload("res://src/battle/fx.gd")
const Traces = preload("res://src/battle/traces.gd")
const Hud = preload("res://src/ui/hud.gd")
const Companion = preload("res://src/battle/companion.gd")
const War = preload("res://src/battle/war.gd")
const Duel = preload("res://src/battle/duel.gd")
const Army = preload("res://src/battle/army.gd")
const Weather = preload("res://src/battle/weather.gd")
const Heroes = preload("res://src/hero/heroes.gd")
const Story = preload("res://src/battle/story.gd")
const Duo = preload("res://src/battle/duo.gd")
const Triumph = preload("res://src/battle/triumph.gd")
const Calls = preload("res://src/core/calls.gd")

var field: Node3D
var crowd: Node3D
var hero: Node3D
var officer = null
var ring = null                        # 홀로 남은 적장을 에워싼 군사들(ring.gd)
var fx: Node3D
var traces: Node3D                      # 싸움이 남긴 흔적(눈에 보이는 것뿐)
var hud: CanvasLayer
var cam: Camera3D
var post_mat: ShaderMaterial

var cam_yaw := 0.0
var cam_pitch := -0.4
var cam_dist := 8.0
var _near_k := 1.0               # 맞붙으면 카메라가 조금 다가가고, 빈 들을 달리면 조금 물러난다(거리에 곱함)
var _near_want := 1.0
var _near_t := 0.0
var _lift := 0.0                 # 한신을 화면 가운데보다 조금 아래에 두어 머리 너머가 보이게
var _zoom_save := 0.0            # 휠로 바꾼 거리는 손을 멈추면 한 번 저장한다
var _end_tw: Tween = null          # 싸움이 끝난 뒤 결과 화면까지
var triumph = null                 # 성을 두고 싸워 이긴 뒤의 볼거리(triumph.gd)
var weather: Weather = null      # 날씨
var _kick := Vector3.ZERO        # 칼이 맞으면 카메라가 칼 가는 쪽으로 툭 밀렸다 돌아온다(용수철)
var _kick_v := Vector3.ZERO
var _punch := 0.0                # 세게 맞는 순간 화면이 당겨지는 폭(시야각, 도)
var _shake_t := 0.0
var cam_focus := Vector3.ZERO
var cine_cam := false
var _cut_k := -1.0
var cine_pos := Vector3.ZERO
var cine_look := Vector3.ZERO
var cine_fov := 0.0              # 볼거리의 시야각(0 = CAM_FOV). 일기토가 바짝 당기고 넓게 벌린다
var fixed_cam := PackedFloat64Array()

var phase := ""
var phase_t := 0.0
var time := 0.0
var meter := 0.0
var meter_label := ""
var objective := ""
var hint := ""
var show_hud := true
var waves: Array = []
var result := {}
var flag_order: Array = []
var flags_done := 0
var _ended := false
var _post_flash := 0.0
var volley_cd := 9.0
var foods: Array = []
var hit_stats := {}
var volleys: Array = []
var reinforce_cd := 14.0
## 한군 쇠뇌 일제사격(명령 4): 한신 앞 11m에 화살 비. 다시 쏘려면 18초.
const HAN_VOLLEY_CD := 18.0
const HAN_VOLLEY_R := 5.5
var han_volley_cd := 8.0
var han_volleys: Array = []
var volley_kills := 0
var han_reserve_cd := 20.0
var han_reserves := 6
var assault_done := false
var _cine_snap := false
## 지도에서 들어온 싸움의 설정(비어 있으면 정형 전장 연습)
var cfg: Dictionary = {}
var campaign := false
## 직접 움직이는 영웅(heroes.gd)과 우리 군대의 이름
var hero_id := "hanxin"
var hero_name := "한신"
var our_name := "한"
var our_seal := "漢"
## 열전의 한 싸움(story.gd). 지도 싸움과 정형이면 null
var story = null
var enemy_name := "조"
var enemy_seal := "趙"
var enemy_total := 0
var han_total := 0
## 극병의 긴 찌르기: [{i, t, o(시작 자리), dir, done, mark}]
var thrusts: Array = []
var thrust_cd := 5.0
var _shield_tip := false
## 방패병이 잇달아 막은 횟수: {병사 번호: [횟수, 시각]}. 1.5초 안에 두 번 막으면 다음 한 방은 뚫린다.
var _shield_hits := {}
const SHIELD_BREAK_AFTER := 2
## 영웅이 지도에서 쌓은 공으로 얻은 힘(직접 싸움)
var perk_heavy := 1.0
var perk_momentum := 1.0
var perk_volley := 1.0
var perk_cut := 1.0            # 보물 「밤에 우는 검」
var perk_text := ""
var _guard_tip := false
## 지도 싸움의 적장 버릇(이름으로 정함). 없으면 이름에서 셋 가운데 하나를 고른다.
const LEADER_STYLE := {"장한": "guard", "장평": "guard", "조분": "fierce", "사마흔": "spear", "동예": "spear", "신양": "guard",
	"위표": "fierce", "항우": "fierce", "용저": "fierce", "종리매": "spear", "계포": "guard", "항백": "guard", "범증": "guard",
	"왕리": "guard", "소각": "fierce", "섭간": "spear"}
const THRUST_WIND := 0.75
const THRUST_LEN := 5.0
const THRUST_W := 0.85
const THRUST_DMG := 14.0
## 이름 없는 적장의 목소리 둘 가운데 하나
var foe_voice := "foe_a"
var enter_word := ""             # 다음에 나타나는 적장의 첫마디를 정해 둠(king.gd)
## 적장의 인물 이름(그림·목소리). 이름 없는 장수면 foe_voice
var foe_id := ""
var _low_said := false
var _ult_n := 0
var _ally_used := {}
## 함께 나온 동료 장수(companion.gd, 많아야 셋)와 그들의 필살기가 남긴 것
var allies: Array = []
var decoy_t := 0.0
## 이어 베기: 2.6초 안에 또 베면 이어진다. 스물다섯 명마다 기세 +8. 백·삼백·오백·팔백 명째에는 도장이 찍힌다.
const STREAK_SEC := 2.6
const FEATS := [[100, "百人斬", "백인참"], [300, "三百人斬", "삼백인참"], [500, "五百人斬", "오백인참"], [800, "一騎當千", "일기당천"]]
var streak := 0
var streak_t := 0.0
var best_streak := 0
var _feat := 0
var _ally_volleys: Array = []
## 부대 싸움(지도에서 들어온 싸움): 작전 회의 · 명령 · 전세. 정형이면 null
var war = null
## 일기토(duel.gd)와 그 끝: {id, fate}. 이긴 싸움에서만 채운다
var duel = null
var result_duel := {}
## 협공: 동료의 필살기와 한신의 대기술이 이어지면(DUO_SEC 안) 더 크게 터진다
const DUO_SEC := 2.8
const CAM_FOV := 58.0
var _ult_at := -99.0
var _ally_at := -99.0
var pair: Node3D                        # 협공이 터지는 모습과 하는 일(duo.gd)
var _ally_who := ""
var _charge_back: Array = []
var _charge_t := 0.0
## 같은 외침은 이만큼(초) 지나야 다시 한다
const SAY_AGAIN := 9.0
var _said: Dictionary = {}


func _ready() -> void:
	Game.reset_time()
	cfg = Game.battle_setup
	campaign = not cfg.is_empty() and not cfg.get("classic", false)      # classic = 강을 등진 정형의 싸움(지도에서 들어올 수도 있다)
	our_name = String(cfg.get("us_name", "한"))
	our_seal = String(cfg.get("us_seal", "漢"))
	Game.ours = our_color()
	hero_id = String(cfg.get("hero_id", "hanxin"))
	hero_name = String(Heroes.info(hero_id).name)
	if campaign:
		enemy_name = String(cfg.get("them_name", "적"))
		enemy_seal = String(cfg.get("them_seal", "敵"))
	# 전장 모양: 지도 싸움이면 싸움 종류로(공성·기습·지키기·들판), 아니면 정형
	var lay := ""
	if campaign:
		# 우리가 골짜기에 숨어 기다린 싸움(유인과 매복)은 지키는 싸움이어도 매복 전장에서
		lay = "defend" if cfg.get("defending", false) and not cfg.get("trapped", false) else String(cfg.get("kind", "field"))
		if not lay in ["siege", "ambush", "defend"]:
			lay = "field"
		if cfg.get("story", "") != "":
			story = Story.make(String(cfg.story))
			story.setup(self, String(cfg.story))
			lay = story.layout()
		foe_id = String(cfg.get("them_id", ""))
	else:
		foe_id = "chenyu"
	foe_voice = ["foe_a", "foe_b"][randi() % 2]
	var held := 0 if campaign and cfg.get("defending", false) else 1
	Battlefield.Bulwark.lay(War.Siege.fits(self), held)
	if Battlefield.Bulwark.on:
		lay = "siege"          # 지키는 싸움도 같은 성벽에서: 우리가 벽 위에 선다
	Battlefield.layout = lay
	Battlefield.hill = Vector2.INF
	if campaign:
		var hx := 24.0 if randf() < 0.5 else -24.0
		Battlefield.hill = {"field": Vector2(hx, -17.0), "siege": Vector2(hx, -20.0), "defend": Vector2(hx, -19.0)}.get(lay, Vector2.INF) if story == null else story.hill()
	# 강을 낀 땅: 두 군대 사이로 얕은 강이 가로지른다(등 뒤의 강과 언덕은 없다)
	var river: bool = campaign and lay in ["field", "siege", "defend"] and (bool(cfg.get("river", false)) or Game.has_arg("--bed")) and story == null or story != null and story.river()
	# 마른 갈대밭: 늦가을부터 이른 봄까지, 강이 없는 들
	var reeds: bool = campaign and lay in ["field", "siege", "defend"] and (bool(cfg.get("reeds", false)) or Game.has_arg("--reeds")) and story == null
	Battlefield.lay_bed(String(cfg.get("place", "")), river, reeds)
	if river or reeds or Battlefield.Bulwark.on and held == 0:
		Battlefield.hill = Vector2.INF
	# 싸우는 땅의 모습: 먼 성(또는 성벽 너머의 거리)과 그 땅의 명물. 성의 깃발은 지키는 쪽의 색
	var sight := Game.arg_value("--vista", String(cfg.get("sight", "")))
	Battlefield.scape = {"model": sight, "hanja": String(cfg.get("hanja", "")), "seed": absi(hash(String(cfg.get("place", "")))),
		"flag": our_color() if cfg.get("defending", false) else enemy_color()} if campaign and story == null else {}
	Battlefield.seals = [our_seal, enemy_seal]
	Battlefield.tints = [our_color(), enemy_color() if campaign else Game.ZHAO]
	field = Battlefield.new()
	add_child(field)
	crowd = Crowd.new()
	add_child(crowd)
	crowd.setup([1100, 1100, 8] if not campaign else [760, 760, 40, 330, 240])
	crowd.han_bonus = 1.35
	# 한꺼번에 영웅에게 칼을 드는 병사의 수와 그 사이의 틈: 쉬움 · 보통 · 어려움
	var lv := clampi(int(Game.settings.difficulty), 0, 2)
	crowd.duel_max = [3, 4, 5][lv]
	crowd.duel_gap = [0.34, 0.215, 0.18][lv]
	if campaign:
		var ec := enemy_color()
		crowd.set_team_color(Crowd.ZHAO, ec)
		if field.zhao_flags != null and not (Battlefield.Bulwark.on and held == 0):
			var mm: MultiMesh = field.zhao_flags.multimesh
			for i in mm.instance_count:
				mm.set_instance_color(i, ec)
		if Battlefield.layout == "siege":
			crowd.rout_goal = Vector2(0.0, Battlefield.WALL_Z - 6.0) if held == 1 else Vector2(0.0, 26.0)          # 문길 안쪽: 들어가면 사라진다
	weather = Weather.new()
	weather.choose(Game.arg_value("--sky", String(cfg.get("sky", "clear"))) if campaign else "clear")      # 비책을 권할 때 날씨를 보므로 군대보다 먼저. 정형(classic)은 늘 맑은 날
	_spawn_armies()
	crowd.make_flags()
	crowd.soldier_killed.connect(_on_killed)
	crowd.hero_struck.connect(_on_hero_struck)
	crowd.ally_struck.connect(func(k: int, dmg: float) -> void:
		if k < allies.size() and phase in ["hold", "signal_ready", "chase"]:
			allies[k].hurt(dmg * 1.4))
	hero = Hero.new()
	hero.battle = self
	hero.id = hero_id
	add_child(hero)
	hero.position = Vector3(START.x, 0, START.y)
	hero.yaw = PI
	if war != null and war.siege != null and war.siege.mine:
		var post: Vector2 = war.siege.post()
		hero.position = gpos(post, 0.0)
		_start_at = post
		hero.yaw = 0.0
		cam_yaw = PI
	hero.died.connect(_on_hero_died)
	if not cfg.is_empty():
		_apply_perks()
	crowd.hero = hero
	_spawn_allies()
	line_up()
	_saddle_all()
	if story != null:
		add_child(story)
	fx = Fx.new()
	add_child(fx)
	field.light(fx, {"night": 1.0, "dusk": 0.6}.get(weather.id if weather != null else "", 0.0))
	cam = Camera3D.new()
	cam.fov = CAM_FOV
	cam.near = 0.2
	cam.far = 700.0
	add_child(cam)
	cam.current = true
	post_mat = add_post(cam)
	_fit_quality()
	Game.quality_changed.connect(_fit_quality)
	get_viewport().size_changed.connect(_fit_quality)
	Game.watch_speed(self)
	if weather != null:
		add_child(weather)
		weather.setup(self)
	traces = Traces.new()
	add_child(traces)
	traces.setup(self)
	pair = Duo.new()
	add_child(pair)
	pair.setup(self)
	pair.warm()
	hud = Hud.new()
	hud.battle = self
	add_child(hud)
	if war != null:
		war.grand.build()
		traces.shade_reeds()
		war.add_view()
	_warm()
	cam_focus = hero.position + Vector3(0, 1.6, 0)
	var sd := Game.arg_value("--stand", "").split_floats(",", false)          # 사진용: 영웅과 동료를 이 자리에 세운다
	if sd.size() >= 2:
		var o: Vector3 = hero.position
		for h in allies:
			h.position += Vector3(sd[0], 0.0, sd[1]) - Vector3(o.x, 0.0, o.z)
		hero.position = Vector3(sd[0], 0.0, sd[1])
		cam_focus = hero.position + Vector3(0, 1.6, 0)
	var cv := Game.arg_value("--cam", "")
	if cv != "":
		fixed_cam = cv.split_floats(",")
	_set_phase("intro")
	var jp := Game.arg_value("--phase", "")
	if jp != "" and war != null:
		war.begin()
	if jp == "council":
		_set_phase("council")
		war.view.k = 1.0
	elif jp == "hold":
		_set_phase("hold")
	elif jp == "view" and war != null:
		# 사진용: 지휘 화면(하늘에서 본 싸움터)
		_set_phase("hold")
		get_tree().create_timer(0.5).timeout.connect(func() -> void:
			war.view.open()
			war.view.sel = war.army.alive_units(0)[-1]
			war.view.k = 1.0)
	elif jp == "flags":
		_set_phase("hold")
		meter = 100.0
		_set_phase("flags")
	elif jp == "chase":
		_set_phase("hold")
		for s in crowd.sq_team.size():
			if crowd.sq_team[s] == Crowd.ZHAO:
				crowd.sq_morale[s] = -1.0
		_set_phase("chase")
		phase_t = 5.9
	elif jp == "win":
		# 사진용: 이긴 뒤의 볼거리
		_set_phase("hold")
		_set_phase("victory")
	elif jp == "ally":
		# 사진용: --ally-k 번째 동료의 필살기(--ally-t 초를 싸운 뒤)
		_set_phase("hold")
		hero.position = gpos(Vector2(0, -13.0), 0.0)
		cam_focus = hero.position + Vector3(0, 1.6, 0)
		for a in allies:
			a.place(hero.pos2() + Vector2(-3.0 if a.slot == 0 else 3.0, 0.5), hero.yaw)
		if Game.has_arg("--link"):          # 이을 때의 안내(挾 도장과 「협공할 때」)까지
			hero.momentum = 100.0
		get_tree().create_timer(float(Game.arg_value("--ally-t", "2.5"))).timeout.connect(func() -> void:
			var k := int(Game.arg_value("--ally-k", "0"))
			allies[k].gauge = 100.0
			call_ally(k))
	elif jp == "ult":
		# 사진용: 곧바로 대기술
		_set_phase("hold")
		hero.momentum = 100.0
		get_tree().create_timer(0.3).timeout.connect(func() -> void: hero._start("ult", Vector2.ZERO); on_ultimate(hero))
	if not Game.has_arg("--autotest") and not Game.has_arg("--shot"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if cfg.has("trial") and jp == "":          # 찾아온 무장과 겨루기만 하는 자리(contest_view.gd): 곧바로 일기토
		war.begin()
		phase = "hold"
		show_hud = true
		hud.letterbox_target = 0.0
		line_up()
		duel.begin(null)


## 겨루기만 하는 자리의 끝: 결과 화면 없이 바로 지도로
func end_trial(win: bool) -> void:
	if _ended:
		return
	_ended = true
	finished.emit({"win": win, "trial": true, "time": time})


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if not _ended:
		Game.voice_stop()
	Game.din(0.0)
	Game.reset_time()


# ---------- 말과 목소리 ----------
## 말 한마디: 목소리(녹음이 있으면)와 자막. rank가 낮은 말은 높은 말에 끼어들지 못한다. wait는 실제 시간(초).
func say(who: String, key: String, rank: int = 1, wait: float = 0.0) -> void:
	if wait > 0.0:
		get_tree().create_timer(wait, false, false, true).timeout.connect(func() -> void:
			if is_inside_tree():
				say(who, key, rank))
		return
	# 명령을 잇달아 내려도 같은 외침을 되풀이하지 않는다
	if rank <= 2 and time - float(_said.get(who + key, -99.0)) < SAY_AGAIN:
		return
	_said[who + key] = time
	# 이름을 부르는 말은 그 사람이 앞장설 때만(calls.gd)
	var c := Calls.fit(who, key, [hero_id] + Calls.nations(our_name, enemy_name))
	who = c.who
	key = c.key
	var t: String = c.text if c.text != "" else Game.voice(who, key, rank)
	if t == "" and who == hero_id:
		t = _plain_word(who, key, rank)
	if t == "":
		return
	var sec := clampf(1.1 + t.length() * 0.085, 1.5, 4.5)
	if Game.voice_who == who:
		sec = Game.voice_len() + 0.35
	hud.faces.speak(who, _who_name(who), t, sec, rank)


## 이름난 영웅이 아닌 장수가 앞장설 때의 외침(data/lords.json의 front — 녹음 없이 글로). 대기술에는 그 사람의 필살기 말을 쓴다
func _plain_word(who: String, key: String, rank: int) -> String:
	if Heroes.TABLE.has(who) or story != null:
		return ""
	if key == "b_ult" and Game.voice_text(who, "skill") != "":
		return Game.voice(who, "skill", rank)
	return String(Lords.data().front.get(key, ""))


func _who_name(who: String) -> String:
	match who:
		hero_id:
			return hero_name
		"chenyu":
			return "진여"
		"foe_a", "foe_b":
			return "%s군 장수" % enemy_name
	for a in allies:
		if a.cid == who:
			return a.title
	if Game.world != null and Game.world.chars.has(who):
		return Game.world.cname(who)
	if Heroes.TABLE.has(who):
		return Heroes.TABLE[who].name
	return String(cfg.get("them_leader", "적장"))


## 적장의 목소리 이름: 대사가 있는 인물이면 그 사람, 아니면 이름 없는 장수
func _foe_who(key: String) -> String:
	if foe_id != "" and Game.voice_text(foe_id, key) != "":
		return foe_id
	return foe_voice


## 싸움을 시작하는 한마디
func _start_key() -> String:
	if story != null:
		return story.start_key()
	if not campaign:
		return "b_start_jx"
	if cfg.get("surprise", false) or cfg.get("trapped", false):
		return "b_start_ambush"
	if cfg.get("defending", false):
		return "b_start_defend"
	if cfg.get("kind", "") == "siege":
		return "b_start_siege"
	return "b_start"


## 한군: 강을 등진 선봉(배수진, 사기가 30 밑으로 떨어지지 않음).
## 조군: 정해진 때 크게 밀려오고, 강가가 비면 조금씩 더 나오고, 게이지가 차면 진을 비우고 총공격.
func _spawn_armies() -> void:
	if campaign:
		_spawn_campaign()
		return
	for k in 8:
		var x := -28.0 + k * 8.0
		var s: int = crowd.add_squad(Crowd.HAN, k % 2, Vector2(x, 12.5), PI, 5, 5, 55.0, 4.0)
		crowd.sq_floor[s] = 30.0
	waves = [
		{"t": 0.0, "z": -26.0, "n": 6},
		{"t": 35.0, "z": -58.0, "n": 6},
		{"t": 70.0, "z": -58.0, "n": 6},
		{"t": 105.0, "z": -58.0, "n": 6},
	]
	for w in waves:
		w["done"] = false
	_spawn_wave(waves[0])


## 조군 분대 n개를 z 줄에 세워 강가로 보낸다. 서쪽(진 바깥)에서 나와 강가 전체로 퍼진다.
func _spawn_zhao(n: int, z0: float, morale: float) -> int:
	var made := 0
	for k in n:
		var x := -40.0 + k * (52.0 / maxf(1.0, n - 1)) + randf_range(-2.0, 2.0)
		var z := z0 - randf_range(0.0, 6.0)
		var s: int = crowd.add_squad(Crowd.ZHAO, (k + made) % 2, Vector2(x, z), 0.0, 5, 5, morale, 4.0)
		if s < 0:
			continue
		made += 1
		crowd.sq_mode[s] = Crowd.M_ADVANCE
		var gx := -26.0 + k * (52.0 / maxf(1.0, n - 1)) + randf_range(-3.0, 3.0)
		crowd.sq_goal[s] = Vector2(gx, 10.0)
	if made > 0 and crowd.flag_cloth != null:
		_rebuild_flags()
	return made


func _spawn_wave(w: Dictionary) -> void:
	w["done"] = true
	_spawn_zhao(int(w["n"]), float(w["z"]), 68.0)
	if phase == "hold" and float(w["t"]) > 0.0:
		hud.banner("조군이 또 밀려온다", "", false, 2.2)
		Game.sfx("drum", 0.0, 0.8)
		meter = minf(100.0, meter + 6.0)


## 적 세력의 색(깃발·옷): 아주 어두운 색도 먹빛 땅에서 보이게 조금 밝힌다
func enemy_color() -> Color:
	return Color(String(cfg.get("them_color", "#f4f1e8"))).lerp(Game.ZHAO, 0.25)


## 우리 군대의 색: 한은 붉은색, 항우의 초는 푸른빛, 다른 임금의 나라는 지도에서의 그 색
func our_color() -> Color:
	if cfg.has("us_color"):
		var c := Color(String(cfg.us_color))
		c.v = clampf(c.v, 0.34, 0.72)          # 먹빛에 가까운 색도 옷과 깃발에서 알아보게
		return c
	return Color("#2c6a62") if our_name == "초" else Game.HAN


# ---------- 보물(기연에서 얻은 것) ----------
## 그 사람이 지닌 보물이 그 힘을 내는가(who = "hero" 또는 동료 id)
func relic_perk(who: String, perk: String) -> bool:
	for id in Array(cfg.get("relics", {}).get(who, [])):
		if Encounters.relic(String(id)).get("perk", "") == perk:
			return true
	return false


## 무기가 되는 보물(칼 · 창 · 철퇴)의 베는 힘. 둘을 지녀도 센 것 하나만
const ARM_CUT := {"sword": 1.15, "spear": 1.15, "hammer": 1.18}

func arm_cut(who: String) -> float:
	var k := 1.0
	for perk in ARM_CUT:
		if relic_perk(who, perk):
			k = maxf(k, ARM_CUT[perk])
	return k


## 함께 나온 사람 가운데 누구든 그런 보물을 지녔는가
func any_perk(perk: String) -> bool:
	for who in cfg.get("relics", {}):
		if relic_perk(String(who), perk):
			return true
	return false


func _relic_names() -> Array:
	var out := []
	for who in cfg.get("relics", {}):
		for id in cfg.relics[who]:
			if Encounters.relic(String(id)).get("perk", "") != "":
				out.append(String(Encounters.relic(String(id)).get("name", "")))
	return out


## 지도에서 쌓은 공과 지닌 보물에 따라 영웅이 세진다(BattleCalc.HERO_PERKS · data/encounters.json)
func _apply_perks() -> void:
	perk_momentum = float(hero.info.momentum)
	perk_cut = arm_cut("hero")
	if relic_perk("hero", "horse"):
		hero.speed_k = 1.12
	if relic_perk("hero", "salve"):
		hero.max_hp *= 1.15
	if relic_perk("hero", "shield"):
		hero.max_hp *= 1.15
	if any_perk("volley"):
		perk_volley *= 0.75
	if any_perk("arrow") and war != null:
		for u in war.army.units:
			if u.team == 0 and u.kind == Army.BOW:
				u.pow *= 1.15
	hero.hp = hero.max_hp
	var treasures := _relic_names()
	if not treasures.is_empty():
		perk_text = "보물 — " + " · ".join(PackedStringArray(treasures))
		print("[보물] %s · 체력 %d" % [perk_text, int(hero.max_hp)])
	var w: World = Game.world
	if w == null:
		return
	var names := []
	if cfg.get("crossbow", false):
		perk_volley *= 0.8
		names.append("쇠뇌 부장 — 일제사격이 잦다")
	# 이 싸움을 이끄는 사람의 공(한신과 유방이 함께 있는 판에서는 저마다 따로 쌓는다)
	var merit := int(w.chars[hero_id].merit) if w.chars.has(hero_id) else 0
	for p in BattleCalc.hero_perks(merit):
		match String(p[1]):
			"hp", "hp2":
				hero.max_hp *= 1.15
			"momentum":
				perk_momentum *= 1.3
			"heavy":
				perk_heavy = 1.2
			"volley":
				perk_volley *= 0.75
		names.append(String(p[2]))
	hero.hp = hero.max_hp
	if not names.is_empty():
		var grown := "공 %d — %s" % [merit, " · ".join(PackedStringArray(names))]
		print("[성장] %s · 체력 %d" % [grown, int(hero.max_hp)])
		perk_text = grown if perk_text == "" else grown + "   ·   " + perk_text


## 지도에서 들어온 싸움: 두 군대를 부대로 세운다(war.gd)
func _spawn_campaign() -> void:
	war = War.new()
	add_child(war)
	war.setup(self)
	duel = Duel.new()
	add_child(duel)
	duel.setup(self)
	war.spawn()
	han_total = war.han0
	enemy_total = war.foe0


## 아직 달아나지 않고 싸우는 적 병사 수(달아나는 무리는 힘으로 치지 않는다)
func _enemy_fighting() -> int:
	var n := 0
	for s in crowd.sq_team.size():
		if crowd.sq_team[s] == Crowd.ZHAO and crowd.sq_mode[s] != Crowd.M_ROUT:
			n += crowd.sq_alive[s]
	return n


func _campaign_rout() -> void:
	for s in crowd.sq_team.size():
		if crowd.sq_team[s] == Crowd.ZHAO:
			crowd.sq_morale[s] = -1.0
	if story != null and story.no_chase():
		story.on_rout()
		return
	crowd.set_mode(Crowd.HAN, Crowd.M_CHARGE, Vector2(0, -30) if not crowd.walls else Vector2.ZERO)
	hud.banner("%s군이 무너진다" % enemy_name, "「달아나라!」", true, 2.4)
	Game.sfx("roar", 0.0)
	Game.music("chase", -8.0)
	Game.add_shake(0.6)
	if war != null and war.siege != null:
		war.siege.on_rout()
	_set_phase("chase")
	if story != null:
		story.on_rout()


## 성벽과 문루의 몸 속으로 카메라가 들어가지 않게: 문길에서는 가까이 붙고, 벽에 막히면 위로 뜬다
func _off_wall(pos: Vector3) -> Vector3:
	var B := Battlefield.Bulwark
	var h := cam_focus
	var z := B.zone(hero.pos2())
	if absf(h.x) < 4.6 and h.z < -79.0 and h.z > -95.5:
		var k := 1.0
		for i in 8:
			k = 1.0 - i * 0.1
			var q := h.lerp(pos, k)
			if absf(q.x) < 3.9 and q.y < 5.4 or q.z > -78.6 or q.z < -96.0:
				break
		var r := h.lerp(pos, k)
		if r.z < -79.4 and r.z > -95.0:
			r.y = minf(r.y, 5.2)
		return r
	if z == 1:
		return pos
	var tall := 0.0
	for i in 8:
		var q := h.lerp(pos, (i + 1) / 8.0)
		if q.z < -81.0 and q.z > -92.5:
			tall = maxf(tall, (18.5 if absf(q.x) < 15.0 else 11.0) - q.y)
	if tall <= 0.0:
		return pos
	# 벽 앞에서 벽을 등지고 볼 때 · 마당에서 벽을 등질 때: 벽에 닿기 전까지 당긴다
	var edge := -80.4 if h.z > -84.0 else -94.4
	var t := clampf((edge - h.z) / (pos.z - h.z), 0.25, 1.0) if absf(pos.z - h.z) > 0.1 else 1.0
	var out := h.lerp(pos, t)
	# 벽에 막혀 가까워진 만큼 높이 올라 거리를 지킨다: 그냥 당기면 정수리만 보이고 둘레가 사라졌다
	var flat := Vector2(out.x - h.x, out.z - h.z).length()
	var want := cam_dist * lerpf(0.88, 1.0, t)
	out.y = maxf(out.y + (1.0 - t) * 2.2, h.y + minf(sqrt(maxf(0.0, want * want - flat * flat)), flat * 3.2 + 2.6))
	return out


# ---------- 부대 싸움이 부르는 것(army.gd · mind.gd) ----------
func army_volley(u, v, from: PackedVector2Array, fly: float) -> void:
	fx.volley(from, v.pos, 5.0 if v.kind != Army.CAV else 7.0, fly, ground_y)
	Game.sfx("bow", -7.0 if u.team == 0 else -5.0, randf_range(0.9, 1.05))


func army_volley_land(_u, v, hits: int) -> void:
	var d: float = v.pos.distance_to(hero.pos2())
	if v.team == 0 and v.kind == 0 and v.order != 0 and hits >= 5:
		war.tip("shield", "화살비다 — 「지켜라」를 명하면 방패를 들어 반만 맞는다", false)
	if d < 40.0:
		Game.sfx("arrows", -6.0 - d * 0.25)
	if hits > 0 and d < 25.0:
		for k in mini(4, hits):
			fx.splash(gpos(v.pos + Vector2(randf_range(-4, 4), randf_range(-3, 3)), 1.1), Vector3.UP, true)


func army_charge(u, t) -> void:
	var d: float = u.pos.distance_to(hero.pos2())
	if d < 60.0:
		Game.sfx("gallop", -2.0 - d * 0.12)
	fx.dust(gpos(u.pos, 0.0), 6.0, 26, 1.8)
	if u.team == 1 and t != null and t.team == 0:
		hud.note("적 기병이 우리 %s 덮친다" % World.eul(t.name), false)


## 돌아 들어온 기병이 옆이나 등을 찔렀다
func army_surprise(u, t) -> void:
	if t.team == 0:
		hud.banner("옆을 찔렸다", "우리 %s의 대열이 무너진다" % t.name, false, 1.8)
		Game.sfx("drum", 0.0, 0.7)
	else:
		hud.note("%s 적 %s의 옆을 찔렀다" % [World.i_ga(u.name), t.name], true)
	fx.dust(gpos(t.pos, 0.0), 6.0, 24, 1.6)


## 붙잡힌 보병의 옆을 기병이 들이쳤다
func army_hammer(u, t) -> void:
	fx.dust(gpos(t.pos, 0.0), 6.5, 30, 1.8)
	if u.team == 0:
		hud.banner("망치와 모루", "보병이 붙잡고 기병이 옆을 쳤다 — 적 %s의 대열이 무너진다" % t.name, true, 1.9)
		Game.sfx("drum", 0.0, 1.15)
		Game.add_shake(0.25)
	else:
		hud.note("적 기병이 우리 %s의 옆을 쳤다" % t.name, false)
		Game.sfx("drum", -4.0, 0.7)


## 우리 기병이 세운 창에 걸려 물러난다
func army_spiked(u, t) -> void:
	fx.dust(gpos(u.pos, 0.0), 5.0, 22, 1.5)
	var round_: bool = not t.squads.is_empty() and crowd.sq_round[t.squads[0]] == 1
	hud.note("%s 세운 창에 걸려 물러난다 — %s" % [World.i_ga(u.name), "둥근진에는 옆이 없다. 쇠뇌로 두들겨라" if round_ else "보병이 붙잡은 적의 옆을 쳐라"], false)
	Game.sfx("clang", -4.0, 0.8)


## 노린 적이 창 뒤에 있어 우리 기병이 들어갈 길을 못 찾았다
func army_no_way(u, t) -> void:
	hud.note("적 %s 창 뒤에 숨었다 — %s 들어갈 길이 없다" % [World.i_ga(t.name), World.i_ga(u.name)], false)


## 보병이 맞붙은 적의 옆으로 붙었다
func army_flank(u, t) -> void:
	if u.team == 0:
		hud.note("%s 적 %s의 옆을 쳤다 — 대열이 흔들린다" % [World.i_ga(u.name), t.name], true)
	elif t.pos.distance_to(hero.pos2()) < 45.0:
		hud.note("적 %s 우리 %s의 옆에 붙었다" % [World.i_ga(u.name), t.name], false)


## 송곳진의 보병이 달려들어 적의 줄을 꿰뚫었다(k: 기러기진이면 1, 다른 진형이면 절반)
func army_pierce(u, t, k: float) -> void:
	var at: Vector2 = (u.pos + t.pos) * 0.5
	fx.dust(gpos(at, 0.3), 2.6 * k + 1.0, 9, 1.3, Color("#9b8b72"))
	if at.distance_to(hero.pos2()) < 40.0:
		Game.sfx("hit_heavy", -3.0, 0.7)
		Game.add_shake(0.35 * k)
	if u.team == 0:
		if k > 0.9:
			hud.note("%s 적 %s의 줄을 꿰뚫었다" % [World.i_ga(u.name), t.name], true)
	elif at.distance_to(hero.pos2()) < 45.0:
		hud.note("적 %s 우리 %s의 줄을 꿰뚫었다" % [World.i_ga(u.name), t.name], false)


## 나아가던 보병이 기병을 보고 멈춰 창을 세웠다
func army_brace(u, _r) -> void:
	hud.note("%s 멈춰 창을 세운다" % World.i_ga(u.name), true)


func army_hill(own: int) -> void:
	if own == 0:
		hud.note("언덕을 차지했다 — 쇠뇌가 멀리 나가고 전세가 기운다", true)
		Game.sfx("drum", -2.0, 1.2)
	elif own == 1:
		hud.note("적이 언덕을 차지했다", false)
		Game.sfx("drum", -2.0, 0.7)


func mind_warn(p: Dictionary) -> void:
	war.warn(p)


func mind_go(_p: Dictionary) -> void:
	Game.sfx("officer_shout", -9.0, 0.95)


func mind_sprung(p: Dictionary, v) -> void:
	war.sprung(p, v)


func mind_end(p: Dictionary, worked: bool) -> void:
	war.plan_over(p, worked)


func battle_unit_broken(_u) -> void:
	hud.unit_flash = 1.0


func foe_say(key: String) -> void:
	var who := _foe_who(key)
	say(who, _to_hero(who, key), 3, 0.1)


## 맞서는 영웅에게 따로 하는 말(<말>_<영웅 id>)이 있으면 그 말 이름을, 없으면 늘 하는 말을
func _to_hero(who: String, key: String) -> String:
	var k := key + "_" + hero_id
	return k if Game.voice_text(who, k) != "" else key


## 의병(疑兵): 우리 뒤쪽 멀리에 깃발 숲이 솟았다가 몇 초 뒤 내려간다
func fake_banners(m: float) -> void:
	var pts := []
	for k in 46:
		pts.append(Vector3(randf_range(-70, 70), 0.0, randf_range(12.0, 15.5)))
	var fl: MultiMeshInstance3D = field.make_flags(pts, Game.ours, 6.5)
	if fl != null:
		if fl.get_parent() == null:
			add_child(fl)
		fl.position.y = -7.0
		var tw := fl.create_tween()
		tw.tween_property(fl, "position:y", 0.0, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(8.0 * m)
		tw.tween_property(fl, "position:y", -7.0, 1.2)
		tw.tween_callback(fl.queue_free)
	Game.sfx("roar", -3.0, 0.8)


## 이름난 싸움의 앞 장면(cfg.cards). 다 끝나면 false를 돌려주고 여느 앞 장면으로 넘어간다
const CARD_SEC := 3.5
var _card := -1
func _intro_cards() -> bool:
	var cards: Array = cfg.get("cards", [])
	if cards.is_empty() or _card >= cards.size():
		return false
	if phase_t > 0.5 and skip_pressed():
		phase_t = maxf(phase_t, (_card + 1) * CARD_SEC)
	var k := int(phase_t / CARD_SEC)
	if k >= cards.size():
		_card = cards.size()
		phase_t = 0.0
		_cine_snap = true
		hud.banners.clear()
		hud.banner(String(cfg.get("place", "")) + " 싸움", _campaign_intro_sub(), true, 3.0)
		return true
	if k != _card:
		_card = k
		_cine_snap = true
		hud.banners.clear()
		hud.banner(String(cards[k][0]), String(cards[k][1]), k == cards.size() - 1, CARD_SEC - 0.4)
		Game.sfx("drum" if k == cards.size() - 1 else "drum_2", -7.0, 0.8 + k * 0.15)
	var u := phase_t / CARD_SEC - k
	var z := -34.0
	if war != null and not war.army.alive_units(1).is_empty():
		z = war.army.alive_units(1)[0].pos.y
	if cfg.get("half", false) and k == cards.size() - 1:
		# 강을 따라 물속의 군사를 스친다
		cine_pos = Vector3(-30.0 + u * 8.0, 4.2, z + 13.0)
		cine_look = Vector3(2.0 + u * 5.0, 0.6, z)
	elif k % 2 == 0:
		cine_pos = Vector3(16.0 - u * 6.0, 6.5 - u * 1.2, z - 17.0)      # 적의 등 뒤에서
		cine_look = Vector3(-3.0, 1.0, z + 4.0)
	else:
		cine_pos = Vector3(-9.0 + u * 5.0, 2.7 + u * 0.8, 20.0 - u * 3.0)      # 우리 줄 사이로
		cine_look = Vector3(3.0, 1.0, z + 6.0)
	return true


func _campaign_intro_sub() -> String:
	var lead := String(cfg.get("them_leader", ""))
	var who := "%s군 %s명" % [enemy_name, Rules.fmt(int(cfg.get("them_troops", 0)))]
	var tail := (" · " + ("대장 " if foe_id != "" else "") + lead) if lead != "" else ""
	if war != null and war.weary >= war.WEARY_SEEN:
		tail += " · 먼 길에 지쳐 있다"
	if String(cfg.get("sight_name", "")) != "":
		tail += " · 저 너머로 %s 보인다" % World.i_ga(String(cfg.sight_name))
	if cfg.get("trapped", false):
		return "매복 — %s 골짜기에 들어섰다%s" % [World.i_ga(who), tail]
	if cfg.get("defending", false):
		return "%s 쳐들어왔다%s" % [World.i_ga(who), tail]
	if cfg.get("sung", false):
		return "%s%s · 고향 노래에 적의 사기가 꺾였다" % [who, tail]
	if cfg.get("surprise", false):
		return "기습 — %s%s · 적이 채비하지 못했다" % [who, tail]
	if cfg.get("kind", "") == "siege":
		return "%s%s · 성벽 %d" % [who, tail, int(cfg.get("wall", 0.0))]
	return who + tail


## 강가의 조군이 줄면 진에서 조금씩 더 나온다(쉬는 틈이 너무 길지 않게)
func _reinforce_tick(delta: float) -> void:
	reinforce_cd -= delta
	if reinforce_cd > 0.0:
		return
	if crowd.alive_count(Crowd.ZHAO) < 75:
		reinforce_cd = 12.0
		if _spawn_zhao(3, -34.0, 62.0) > 0:
			Game.sfx("drum", -6.0, 0.9)
	else:
		reinforce_cd = 2.0


## 강가 진(배수진)의 남은 병사들이 줄어든 전열을 메운다. 모두 여섯 번까지.
func _han_reserve_tick(delta: float) -> void:
	han_reserve_cd -= delta
	if han_reserve_cd > 0.0 or han_reserves <= 0:
		return
	han_reserve_cd = 3.0
	if crowd.alive_count(Crowd.HAN) >= 120:
		return
	han_reserve_cd = 16.0
	han_reserves -= 1
	for k in 2:
		var x := randf_range(-24.0, 24.0)
		var s: int = crowd.add_squad(Crowd.HAN, k, Vector2(x, 15.2), PI, 5, 5, 60.0, 4.0)
		if s < 0:
			continue
		crowd.sq_floor[s] = 30.0
		crowd.sq_mode[s] = Crowd.M_ADVANCE
		crowd.sq_goal[s] = Vector2(x, 11.0)
	_rebuild_flags()
	hud.pop("강가 진의 병사들이 전열을 메운다", false)
	Game.sfx("drum", -4.0, 1.1)


## 게이지가 거의 차면 조가 진을 비우고 쏟아져 나온다(정형에서 진이 빈 순간)
func _assault() -> void:
	assault_done = true
	_spawn_zhao(9, -46.0, 74.0)
	hud.banner("조군이 진을 비우고 쏟아져 나온다", "", false, 2.8)
	say("chenyu", "sally", 3, 0.2)
	Game.sfx("drum", 0.0, 0.7)
	Game.sfx("officer_shout", -4.0, 0.9)
	Game.add_shake(0.4)


func rebuild_flags() -> void:
	_rebuild_flags()


## 볼거리에서 a와 b 사이(폭 half의 두 배)에 선 군사를 옆으로 비켜 세운다: 렌즈와 사람 사이를 지나가지 않게
func part(a: Vector2, b: Vector2, half: float) -> void:
	var dir := (b - a).normalized()
	var right := Vector2(-dir.y, dir.x)
	var len := a.distance_to(b)
	for i in crowd.query((a + b) * 0.5, len * 0.5 + half, -1):
		var d: Vector2 = crowd.pos[i] - a
		var along: float = d.dot(dir)
		var off: float = d.dot(right)
		if along > -half * 0.4 and along < len + half * 0.5 and absf(off) < half:
			crowd.pos[i] += right * ((half if off >= 0.0 else -half) - off)


## 볼거리에서 땅 위의 점 p를 dist만큼 떨어져 비출 때, 깃대·병사·말이 가리지 않는 쪽(단위 벡터). face는 되도록 고를 쪽(그 사람이 보는 쪽)
func clear_side(p: Vector2, dist: float, face: Vector2) -> Vector2:
	var best := face
	var bs := 1e9
	for k in 24:
		var d := face.rotated((k - 11.5) * TAU / 24.0)
		var cam_at := p + d * dist
		var c := absf(angle_difference(face.angle(), d.angle())) * 0.9
		for i in crowd.query(p + d * dist * 0.55, dist * 0.62 + 0.8, -1):
			var q := Geometry2D.get_closest_point_to_segment(crowd.pos[i], p + d * 0.9, cam_at)
			if q.distance_to(crowd.pos[i]) < 0.75:
				c += 1.2
		if crowd.flag_poles != null:
			var mm: MultiMesh = crowd.flag_poles.multimesh
			for s in mm.instance_count:
				var o := mm.get_instance_transform(s).origin
				var f := Vector2(o.x, o.z)
				if Geometry2D.get_closest_point_to_segment(f, p, cam_at + d * 0.6).distance_to(f) < 0.9:
					c += 4.0
		if c < bs:
			bs = c
			best = d
	return best


func _rebuild_flags() -> void:
	crowd.flag_cloth.queue_free()
	crowd.flag_poles.queue_free()
	crowd.make_flags()


# ---------- 단계 ----------
func _set_phase(p: String) -> void:
	phase = p
	phase_t = 0.0
	hint = ""
	if story != null:
		story.on_phase(p)
	if p in ["victory", "defeat"]:
		_save_hitch()
	match p:
		"intro":
			show_hud = false
			hud.letterbox_target = 1.0
			if story != null:
				pass                # 앞 이야기 자막은 story.gd가 차례로 띄운다
			elif campaign and not Array(cfg.get("cards", [])).is_empty():
				_card = -1                # 앞 장면은 _intro_cards가 차례로 띄운다
			elif campaign:
				hud.banner(String(cfg.get("place", "")) + " 싸움", _campaign_intro_sub(), true, 3.0)
			else:
				hud.banner("배수진", "면만수 강가 · 물러날 곳이 없다", true, 3.0)
			if not campaign:
				say(hero_id, _start_key(), 3, 0.7)
			cine_cam = true
		"council":
			show_hud = false
			hud.letterbox_target = 0.0
			cine_cam = false
			war.view.open(true)
		"hold":
			show_hud = true
			hud.letterbox_target = 0.0
			cine_cam = false
			line_up()
			if Battlefield.layout == "defend" and field.folk != null:
				field.folk.hide_away()          # 아낙과 아이는 성안으로 피한다
			hero.control = true
			objective = "강가에서 버텨라"
			meter_label = "조의 진이 빈 정도"
			if campaign:
				var place := String(cfg.get("place", ""))
				objective = ("%s 지켜라" % World.eul(place)) if cfg.get("defending", false) else "%s군을 무너뜨려라" % enemy_name
				if story != null:
					objective = story.objective()
				if perk_text != "":
					hud.pop(perk_text, true)
				meter_label = ""
				say(hero_id, _start_key(), 3, 0.25)
			Game.sfx("drum", 0.0)
		"signal_ready":
			objective = "조의 진이 비었다!"
			meter = 100.0
			hud.banner("조의 진이 비었다", "숨은 기병에게 신호를 보내라", true, 2.6)
			say(hero_id, "b_signal", 3, 0.5)
			Game.sfx("gong", -2.0)
		"flags":
			show_hud = false
			hud.letterbox_target = 1.0
			cine_cam = true
			hero.control = false
			flag_order = range(field.zhao_flags.multimesh.instance_count)
			flag_order.shuffle()
			flags_done = 0
			_spawn_raiders()
			Game.music_fade(0.8)
		"chase":
			show_hud = true
			hud.letterbox_target = 0.0
			cine_cam = false
			hero.control = true
			objective = ("무너지는 %s군을 쫓아라" % enemy_name) if campaign else "무너지는 조군을 쫓아라"
			meter_label = ""
			say(hero_id, "b_chase", 2, 0.9)
		"victory":
			objective = "승리"
			hud.banners.clear()          # 앞의 알림이 남아 있어도 이긴 글씨가 바로 나오게
			Game.slowmo(0.25, 1.2)
			if story != null:
				var end: Array = story.on_win()
				hud.banner(String(end[0]), String(end[1]), true, 4.5)
			elif campaign:
				var place := String(cfg.get("place", ""))
				# 성문 앞의 볼거리로 넘어가면 문 위의 이름판이 보이게 그 전에 걷는다
				hud.banner(("%s 지켜 냈다" if cfg.get("defending", false) else "%s 얻었다") % World.eul(place), "", true, Triumph.CUT + 0.5 if Triumph.due(self) else 3.5)
			else:
				hud.banner("오늘 조를 깨뜨렸다", "모여서 밥을 먹자", true, 3.5)
			# 적장의 마지막 말이 끝난 뒤에 이긴 말. 지도 싸움에서 적장을 벴으면 둘 가운데 하나
			var won := "b_win" if campaign else "b_win_jx"
			if story != null:
				won = story.win_key()
			elif campaign and officer != null and officer.dead and randi() % 2 == 0 and Game.voice_text(hero_id, "b_felled") != "":
				won = "b_felled"
			say(hero_id, won, 4, 2.6 if story == null else story.win_say_wait())
			Game.sfx("gong", 0.0)
			_finish(true)
		"defeat":
			var fell: Array = ["무너졌다", "남은 병사를 이끌고 물러난다" if campaign else "다시 하기로 이어 갈 수 있다"] if story == null else story.on_lose()
			hud.banner(String(fell[0]), String(fell[1]), false, 3.0)
			_finish(false)


func _phase_tick(delta: float) -> void:
	phase_t += delta
	_thrust_tick(delta)
	if war != null and phase in ["intro", "council", "chase", "victory", "defeat"]:
		war.grand.tick(delta)          # 싸우는 동안(hold)에는 war.tick이 부른다
	match phase:
		"intro" when story != null:
			var shot: Array = story.intro_cam(phase_t)
			cine_pos = shot[0]
			cine_look = shot[1]
			if phase_t > 0.6 and skip_pressed():
				phase_t = story.next_card(phase_t)          # 한 장면씩 넘긴다
			if phase_t > story.intro_len():
				_set_phase("council")
		"intro" when campaign and _intro_cards():
			pass
		"intro":
			var seen: Array = field.opening()
			if phase_t - delta <= 0.0 and Battlefield.layout == "siege" and field.folk != null and not cfg.get("defending", false):
				field.folk.flight()          # 성 밖의 백성이 성문으로 뛰어든다
			# 앞의 그림들(성문의 백성 · 그 땅의 명물): 머물고, 다음 자리로 옮겨 간다
			var t0 := 0.0
			for i in seen.size() - 1:
				t0 += float(seen[i][2]) + 1.2
			var it := phase_t if seen.is_empty() else maxf(0.0, phase_t - t0 - float(seen[-1][2]) - 1.3)
			cine_pos = Vector3((-10.0 + it * 2.5) * (1.0 if field.home.is_empty() else -1.0), 12.0 - it * 1.6, 30.0 - it * 3.0)
			cine_look = Vector3(4.0, 1.0, -20.0 + it * 6.0)
			if not seen.is_empty():
				if phase_t < t0:
					var at := 0.0
					for i in seen.size() - 1:
						var stay: float = seen[i][2]
						if phase_t < at + stay + 1.2 or i == seen.size() - 2:
							var go := smoothstep(at + stay, at + stay + 1.2, phase_t)
							cine_pos = (seen[i][0] as Vector3).lerp(seen[i + 1][0], go) + Vector3(0.45 * phase_t * (1.0 - go), 4.0 * sin(go * PI), 0)
							cine_look = (seen[i][1] as Vector3).lerp(seen[i + 1][1], smoothstep(at + stay - 0.2, at + stay + 1.0, phase_t))
							break
						at += stay + 1.2
				else:
					# 싸움터를 가로질러 우리 군대 뒤로 날아온다(보는 곳이 카메라보다 늦게 따라와야 발밑을 내려다보지 않는다)
					var u := phase_t - t0 - float(seen[-1][2])
					var fly := smoothstep(0.0, 2.1, u)
					cine_pos = (seen[-1][0] as Vector3).lerp(cine_pos, fly) + Vector3((phase_t - t0) * 0.8, 6.0 * sin(fly * PI), 0)
					cine_look = (seen[-1][1] as Vector3).lerp(cine_look, smoothstep(0.5, 2.5, u))
			var all := 3.4 if war == null else 2.6
			if not seen.is_empty():
				all = t0 + float(seen[-1][2]) + 3.2
			if phase_t > all or (phase_t > 0.6 and skip_pressed()):
				_set_phase("hold" if war == null else "council")
		"hold":
			if war != null:
				war.tick(delta)
				field.tend(phase_t, war.army.tide)
				if phase == "hold" and war.foe_bows_near():
					_volley_tick(delta)
				return
			for w in waves:
				if not w["done"] and phase_t >= float(w["t"]):
					_spawn_wave(w)
			_reinforce_tick(delta)
			_han_reserve_tick(delta)
			meter = minf(100.0, meter + delta * (0.85 if assault_done else 0.42))
			if not assault_done and meter >= 76.0:
				_assault()
			_volley_tick(delta)
			if meter >= 100.0:
				_set_phase("signal_ready")
			elif crowd.alive_count(Crowd.HAN) == 0:
				_set_phase("defeat")
		"signal_ready":
			_reinforce_tick(delta)
			_han_reserve_tick(delta)
			_volley_tick(delta)
			var blink := fmod(phase_t, 1.0) < 0.6
			hint = ("▶ %s  신호를 보내라!" % Game.button_name("interact")) if blink else " "
			if crowd.alive_count(Crowd.HAN) == 0:
				_set_phase("defeat")
		"flags":
			var c: Vector3 = field.ZHAO_CAMP
			var a := phase_t * 0.12
			cine_pos = c + Vector3(-26.0 + sin(a) * 4.0, 14.0, 34.0)
			cine_look = c + Vector3(0, 3.0, 0)
			var due := int(clampf((phase_t - 0.9) / 3.4, 0.0, 1.0) * flag_order.size())
			while flags_done < due:
				var fi: int = flag_order[flags_done]
				Battlefield.turn_flag(field.zhao_flags.multimesh, fi, Game.ours, Battlefield.Banner.OURS)
				flags_done += 1
				if flags_done % 6 == 0:
					Game.sfx("drum", -4.0, randf_range(0.9, 1.1))
			if phase_t >= 4.4 and phase_t - delta < 4.4:
				hud.banner("조의 진에 붉은 깃발이 섰다!", "", true, 3.2)
				say(hero_id, "b_flags", 3, 0.3)
				Game.sfx("gong", 0.0)
				_post_flash = 0.6
			# 강가로 장면을 돌린다: 싸우던 모두가 멈추고 진을 돌아본다
			if phase_t >= 4.8 and phase_t - delta < 4.8:
				crowd.freeze_t = 1.7
				crowd.freeze_pt = Vector2(c.x, c.z)
				_cine_snap = true
				Game.sfx("drum", -2.0, 0.6)
			if phase_t >= 4.8:
				var hp3: Vector3 = hero.global_position
				var to_camp := (Vector3(c.x, 0, c.z) - hp3).normalized()
				var side := Vector3(-to_camp.z, 0, to_camp.x)
				cine_pos = hp3 - to_camp * 15.0 + side * 5.0 + Vector3(0, 7.5, 0) + to_camp * (phase_t - 4.8) * 2.0
				cine_look = Vector3(c.x, 4.0, c.z).lerp(hp3, 0.45)
			if phase_t >= 6.5 and phase_t - delta < 6.5:
				for s in crowd.sq_team.size():
					if crowd.sq_team[s] == Crowd.ZHAO:
						crowd.sq_morale[s] = -1.0
				crowd.set_mode(Crowd.HAN, Crowd.M_CHARGE, Vector2(0, -30))
				hud.banner("조군이 무너진다", "「진이 떨어졌다! 달아나라!」", false, 2.2)
				Game.sfx("roar", 0.0)
				Game.music("chase", -8.0)
				Game.add_shake(0.6)
			if phase_t > 8.0:
				_set_phase("chase")
		"chase":
			if story != null and officer != null and officer == story.champ:
				officer = null
			if war != null and war.siege != null:
				war.siege.after(delta)
			if ring == null:
				ring = Ring.new(self)
			if officer != null and is_instance_valid(officer) and phase_t > 0.5:
				ring.tick(delta, officer)          # 홀로 남은 적장을 에워싼다
			if war != null and war.king != null:
				war.king.chase(delta)          # 벨 수 없는 항우: 뒤를 막다가 군사를 물린다
			else:
				if war != null and war.siege != null and war.siege.mine:
					if phase_t > 7.0:
						_set_phase("victory")          # 성을 지켜 냈다: 적은 제 진으로 물러난다
				elif not result_duel.is_empty():
					if phase_t > 5.5:
						_set_phase("victory")          # 대장은 이미 일기토에서 꺾였다
				elif officer == null and phase_t > (6.0 if story == null else 4.0):
					_spawn_officer()
				if officer != null and officer.dead:
					_set_phase("victory")
				elif officer != null and war != null and war.siege != null:
					war.siege.meet(officer, hero, delta)
		"victory" when ring != null and ring.on:
			ring.rest()
		"victory" when story != null or triumph != null:
			if phase_t > (3.0 if story != null else 0.9) and _end_tw != null and _end_tw.is_valid() and skip_pressed():
				_end_tw.set_speed_scale(60.0)
			var last: Array = story.win_cam(phase_t) if story != null else triumph.tick(phase_t)
			if not last.is_empty():
				if not cine_cam:
					cine_cam = true
					_cine_snap = true
					hud.letterbox_target = 1.0
				cine_pos = last[0]
				cine_look = last[1]


func _spawn_raiders() -> void:
	var c: Vector3 = field.ZHAO_CAMP
	for k in 2:
		var s: int = crowd.add_squad(Crowd.HAN, 1, Vector2(c.x - 6.0 + k * 12.0, c.z + 4.0), 0.4, 4, 3, 90.0, 4.0)
		crowd.sq_mode[s] = Crowd.M_HOLD
	_rebuild_flags()


## 열전: 싸움 가운데 자리를 지키는 장수가 나선다(대장은 끝에 따로 나온다)
## more: 겉모습·무기·키·걸음·힘처럼 이 사람에게만 있는 것(officer.gd의 변수 이름 그대로). face면 적장의 얼굴로, tip은 나타날 때의 한마디
func spawn_champion(name: String, side: String, st: String, at: Vector2, hp: float, home: Vector2, more := {}) -> void:
	officer = Officer.new()
	officer.battle = self
	officer.cloth = enemy_color().lerp(Game.ZHAO, 0.3)
	if more.get("face", false):
		officer.who = foe_id
	officer.set_style(st)
	officer.max_hp = hp
	officer.hp = hp
	officer.home = home
	for k in more:
		if not k in ["face", "tip"]:
			officer.set(k, more[k])
	add_child(officer)
	officer.position = gpos(at, 0.0)
	officer.yaw = atan2(hero.pos2().x - at.x, hero.pos2().y - at.y)
	if mounts() and not crowd.walls:
		officer.saddle_up(coat_of(foe_id if more.get("face", false) else "", -1))
	officer.title = "%s %s" % [enemy_name, name]
	var keep := foe_id
	if not more.get("face", false):
		foe_id = ""
	_officer_enter(name, side, String(more.get("tip", OFFICER_TIP.get(st, ""))))
	foe_id = keep


const OFFICER_TIP := {"fierce": "쉼 없이 몰아친다", "spear": "세 번 이어 찌른다", "guard": "막는 자세 — 강공격으로 깨뜨려라"}


func _spawn_officer() -> void:
	officer = Officer.new()
	officer.battle = self
	officer.who = foe_id if campaign else "chenyu"
	if campaign:
		officer.cloth = enemy_color().lerp(Game.ZHAO, 0.3)
		var ln0 := String(cfg.get("them_leader", ""))
		var st: String = LEADER_STYLE.get(ln0, ["fierce", "spear", "guard"][absi(ln0.hash()) % 3])
		officer.set_style(st)
	add_child(officer)
	var p: Vector2 = hero.pos2() + hero.forward2() * 13.0
	p = clamp_hero(p, hero.pos2() if crowd.walls else Vector2(0, 10))
	if war != null and war.siege != null:
		p = war.siege.stand_of(hero.pos2(), p)
		if Battlefield.Bulwark.zone(p) == 2:
			officer.home = p          # 마당 한가운데를 지킨다: 구석의 계단 밑으로 끌려가면 둘레도 카메라도 막힌다
			officer.leash = 12.5
	officer.position = gpos(p, 0.0)
	officer.yaw = atan2(hero.pos2().x - p.x, hero.pos2().y - p.y)
	if mounts() and not crowd.walls:
		officer.saddle_up(coat_of(foe_id, -1))
	var s: int = crowd.add_squad(Crowd.ZHAO, 1, p + Vector2(0, -3.0), officer.yaw, 4, 3, 80.0, 5.0)
	crowd.sq_mode[s] = Crowd.M_ADVANCE
	crowd.sq_goal[s] = hero.pos2()
	crowd.sq_floor[s] = 25.0
	_rebuild_flags()
	if campaign:
		var ln := String(cfg.get("them_leader", ""))
		officer.title = (("%s 대장 %s" if foe_id != "" else "%s %s") % [enemy_name, ln]) if ln != "" else "%s군 부장" % enemy_name
		objective = "%s 베어라" % World.eul(ln if ln != "" else "적장")
		var tip: String = OFFICER_TIP.get(officer.style, "")
		_officer_enter(ln if ln != "" else "%s군 부장" % enemy_name, "%s의 대장" % enemy_name if ln != "" else "적장이 나타났다", tip)
	else:
		officer.title = "성안군 진여"
		objective = "성안군 진여를 베어라"
		_officer_enter("진여", "조의 성안군", "")


## 적장이 나타나는 장면: 종이 띠에 큰 얼굴과 한마디, 그동안 싸움은 아주 느리게 흐른다
func _officer_enter(name: String, side: String, tip: String) -> void:
	# 첫마디: 정해 둔 말(enter_word) → 맞서는 영웅에게 따로 하는 말 → 늘 하는 말
	var who := _foe_who("enter" if enter_word == "" else enter_word)
	var key := _to_hero(who, "enter")
	if enter_word != "" and Game.voice_text(who, enter_word) != "":
		key = enter_word
	enter_word = ""
	hud.foe_face.set_who(foe_id if Portrait.has_pic(foe_id) else "")
	var c := Calls.fit(who, key, [hero_id] + Calls.nations(our_name, enemy_name))
	var line: String = c.text if c.text != "" else Game.voice(c.who, c.key, 5)
	var sec := maxf(2.6, Game.voice_len() + 0.5 if Game.voice_who == who else 0.0)
	# 싸움 한가운데에서는 띠가 눈앞을 오래 가리지 않게 짧게, 그동안 싸움은 거의 멈춘다(말은 이어서 들린다)
	var mid: bool = phase == "hold"
	var band := minf(sec, 3.6) if mid else sec
	hud.faces.hide_speech()
	hud.faces.officer_cut(foe_id, name, side, line, tip, enemy_seal, enemy_color().darkened(0.25) if campaign else Game.INK3, band)
	busy("적장이 나타날 때", 4.0)
	Game.slowmo(0.12, minf(band - 0.4, 3.2 if mid else 2.2))
	Game.add_shake(0.5)
	if Game.voice_who != who:
		Game.sfx("officer_shout", 0.0)
	Game.sfx("gong", -6.0, 0.8)
	# 맞설 수 없는 적장 앞에서는 큰소리치지 않는다. 지치게 해서 물리칠 수 있는 항우라면 그 길을 말한다
	var back := "b_duel"
	if officer != null and officer.unbeaten:
		back = "b_duel_xy" if officer.bar_text.begins_with("벨 수 없다") and Game.voice_text(hero_id, "b_duel_xy") != "" else "c_hunt"
	say(hero_id, back, 3, sec + 0.3)


func _finish(win: bool) -> void:
	if _ended:
		return
	_ended = true
	var han_alive: int = crowd.alive_count(Crowd.HAN)
	if story != null:
		han_alive = maxi(0, han_alive + story.saved())
	# 점수: 벤 수 · 받아치기 · 살린 병사 · 덜 맞기. 등급 기준은 Game.GRADE_A·GRADE_B(결과 화면에도 보임).
	var with_kills: int = hero.kills
	for a in allies:
		with_kills += a.kills
	var score: float = maxf(0.0, with_kills * 0.3 + hero.parries * 8.0 + han_alive * 0.5 - hero.damage_taken * 0.2)
	if story != null:
		score = maxf(0.0, story.score(score))
	var grade := Game.grade_for(score, win) if story == null else Game.grade_by(score, win, story.grade_at())
	result = {"win": win, "time": time, "kills": hero.kills, "parries": hero.parries, "damage": int(hero.damage_taken), "streak": best_streak,
		"han_alive": han_alive, "zhao_killed": crowd.kills[0], "grade": grade, "score": int(score),
		"volley_kills": volley_kills, "difficulty": int(Game.settings.difficulty)}
	var ar := []
	for a in allies:
		ar.append({"id": a.cid, "name": a.title, "kills": a.kills, "skills": a.skills_used, "skill": String(a.skill.get("name", "")), "downs": a.downs, "hurt": a.hurt_sum,
			"deeds": war.wits.deeds_text(a) if war != null and war.wits.on(a) else "", "undone": int(war.wits.undone.get(a.cid, 0)) if war != null else 0, "broke": int(war.wits.broke.get(a.cid, 0)) if war != null else 0, "wise": war != null and war.wits.on(a)})
	result["allies"] = ar
	if campaign:
		# 화면의 병사는 군대의 앞줄: 남은 비율을 지도 병력에 옮길 때 잘 싸운 만큼 덜 잃는다
		var us_frac := float(han_alive) / maxf(1.0, float(han_total))
		var en_frac := float(_enemy_fighting() + war.men_to_come()) / maxf(1.0, float(enemy_total))
		result["orders"] = war.stats
		result["tide"] = war.army.tide
		result["broken"] = war.army.log.broken
		result["review"] = war.review(win)
		if war.king != null and war.king.gone:
			result["king"] = war.king.reeled          # 몸소 나온 항우를 물러나게 했다(지도에서도 그만큼 지친다)
		if not result_duel.is_empty():
			result["duel"] = result_duel
		if war.siege != null and not war.siege.purse.is_empty():
			result["spent"] = war.siege.spent()          # 준비에 든 금과 곡식
		if war.siege != null and not war.siege.mine and war.siege.opened != "":
			result["opened"] = war.siege.opened          # 성을 연 길: 지도의 성벽이 덜 다친다
		if story == null and win:
			result["honors"] = war.honors()
			result["grade"] = result.honors.grade
			result["score"] = result.honors.score
		if story != null:
			result["grade_at"] = story.grade_at()
			result["score_how"] = story.score_how()
			result["head"] = story.result_head(win)
			result["end"] = story.result_end(win)
			if story.brought(win) >= 0.0:
				result["saved"] = story.brought(win)
		if win:
			# 화면에서 잃은 만큼 + 행군·부상 4%(이겨도 공짜는 아니다)
			result["ally_left"] = clampf(us_frac - 0.04, 0.35, 0.97)
			result["enemy_left"] = clampf(en_frac * 0.5, 0.0, 1.0)
		else:
			result["ally_left"] = clampf(us_frac * 0.6 + 0.1, 0.1, 0.7)
			result["enemy_left"] = clampf(0.5 + en_frac * 0.5, 0.3, 1.0)
	elif not cfg.is_empty():
		# 지도에서 들어온 정형: 강가의 선봉이 남은 만큼. 이기면 조의 대군은 흩어진다
		var kept := float(han_alive) / 220.0
		result["ally_left"] = clampf(0.55 + kept * 0.4, 0.55, 0.95) if win else clampf(0.2 + kept * 0.3, 0.2, 0.5)
		result["enemy_left"] = 0.0 if win else 0.8
		result["grade_at"] = [Game.GRADE_A, Game.GRADE_B]
		result["score_how"] = "처치(동료 몫까지) · 받아치기 · 살아남은 우리 군사 · 덜 맞기"
	var tw := create_tween()
	if win and Triumph.due(self):
		triumph = Triumph.new(self)          # 성을 두고 싸워 이겼다: 성문 앞에서 백성이 맞는다
	tw.tween_interval((story.win_sec() if story != null else (Triumph.LEN if triumph != null else 3.6)) if win else 2.6)
	_end_tw = tw
	tw.tween_callback(func() -> void: finished.emit(result))


## 볼거리나 앞 이야기를 넘기는 단추(약공격 · 구르기 · Enter, 게임패드 X · A)
func skip_pressed() -> bool:
	return Input.is_action_just_pressed("light") or Input.is_action_just_pressed("ui_ok") or Input.is_action_just_pressed("dodge")


# ---------- 매 프레임 ----------
func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	if war != null and war.view.freezes():
		# 지휘 화면을 여는 동안 싸움은 멈춘다
		Game.din(0.12)
		_update_camera(delta)
		return
	if duel != null and duel.on:
		# 일기토: 두 군대는 멈추어 서서 지켜본다
		Game.din(0.3)
		time += delta
		duel.tick(delta)
		_update_camera(delta)
		_trails(delta)
		return
	time += delta
	_din_tick(delta)
	hero.cam_yaw = cam_yaw
	if phase in ["intro", "flags"]:
		hero.control = false
	hero.tick(held(hero, delta))
	crowd.hero_pos = hero.pos2()
	crowd.hero_ride = hero.riding()
	_part_riders(delta)
	if crowd.hero_ride:
		crowd.hero_dir = hero.horse.dir()
		if phase in ["hold", "signal_ready", "chase"]:
			for i in hero.horse.trample(delta, true):
				_hero_kill()
			if hero.horse.trod >= 6:
				Game.learned("ride")
	crowd.hero_alive = hero.state != "dead" and decoy_t <= 0.0
	for k in allies.size():
		crowd.ally_pos[k] = allies[k].pos2()
		crowd.ally_up[k] = 1 if allies[k].up() else 0
	crowd.tick(delta)
	_allies_tick(delta)
	pair.tick(delta)
	streak_t -= delta
	if streak_t <= 0.0:
		streak = 0
	if officer != null:
		officer.tick(held(officer, delta), hero)
		if officer.gone:
			officer.queue_free()
			officer = null
	_food_tick(delta)
	_wade_tick(delta)
	_han_volley_tick(delta)
	_phase_tick(delta)
	if duel != null:
		duel.field_tick(delta)
	_update_camera(delta)
	_trails(delta)


func _trails(delta: float) -> void:
	var tip: Vector3 = hero.doll.sword_tip.global_position
	var base: Vector3 = hero.doll.sword_base.global_position
	var swinging: bool = hero.state == "action" and not String(hero.act.get("name", "")) in ["dodge", "hit", "order"]
	var hits: Array = hero.act.get("hits", []) if swinging else []
	# 획의 길이는 그 기술이 실제로 베는 거리만큼(발차기는 칼이 안 나간다)
	var reach := 0.1 if hits.is_empty() or String(hero.act.get("name", "")) == "h0" else clampf(float(hits[0][2]) - 2.1, 0.3, 1.8)
	fx.trail(0, base, tip, swinging, delta, bool(hero.act.get("heavy", false)) or String(hero.act.get("name", "")).begins_with("ult"), reach)
	if hero.doll.left_tip != null:
		fx.trail(20, hero.doll.left_base.global_position, hero.doll.left_tip.global_position, swinging, delta, bool(hero.act.get("heavy", false)), reach)
	for k in allies.size():
		var ad = allies[k].doll
		fx.trail(1 + k, ad.sword_base.global_position, ad.sword_tip.global_position, allies[k].state in ["attack", "skill"], delta, allies[k].state == "skill", 1.5 if allies[k].state == "skill" else 0.5)
	if officer != null:
		fx.trail(9, officer.doll.sword_base.global_position, officer.doll.sword_tip.global_position, officer.state == "attack" and not (duel != null and duel.on), delta, false, 0.5)
	_post_flash = maxf(0.0, _post_flash - delta * 1.5)
	post_mat.set_shader_parameter("flash", _post_flash)


func _unhandled_input(event: InputEvent) -> void:
	if war != null and cine_cam and (event.is_action_pressed("cmd_view") or event.is_action_pressed("stratagem")):
		return          # 볼거리(대계가 터지는 동안 · 큰 바람)가 도는 동안에는 하늘 시점과 비책을 받지 않는다
	if war != null and event.is_action_pressed("cmd_view") and phase == "hold" and not war.view.on:
		war.view.open()
		get_viewport().set_input_as_handled()
		return
	if war != null and event.is_action_pressed("stratagem") and phase == "hold" and not war.view.on:
		war.use_plot()
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_yaw -= event.relative.x * 0.0032 * Game.look_mult()
		cam_pitch = clampf(cam_pitch - event.relative.y * 0.0022 * Game.look_mult(), -0.95, -0.12)
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if war == null or not war.view.on:
			Game.zoom_by(-0.7 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.7)
			_zoom_save = 1.0


## 카메라 거리: 고른 거리 × 싸움의 빽빽함. 다가갈 때는 재빨리, 물러날 때는 천천히(들락날락하지 않게)
func _zoom_tick(real: float) -> void:
	_near_t -= real
	if _near_t <= 0.0:
		_near_t = 0.2
		var p: Vector2 = hero.pos2()
		var foes: int = crowd.query(p, 4.5, Crowd.ZHAO).size()
		if officer != null and not officer.dead and officer.pos2().distance_to(p) < 6.0:
			foes += 3
		_near_want = 0.86 if foes >= 3 else 1.0
		if foes == 0 and hero.vel.length() > 5.0:
			_near_want = 1.08
	_near_k = move_toward(_near_k, _near_want, real * (0.3 if _near_want < _near_k else 0.12))
	cam_dist = lerpf(cam_dist, float(Game.settings.zoom) * _near_k, 1.0 - exp(-9.0 * real))
	if _zoom_save > 0.0:
		_zoom_save -= real
		if _zoom_save <= 0.0:
			Game.save_settings()


# ---------- 타격 멈춤: 때린 몸과 맞은 몸만 ----------
const STOP_GAP := 0.35                  # 큰 한 방끼리의 사이
const STOP_GAP_SMALL := 1.2             # 잔 칼질은 어쩌다 한 번만
var _stop_at := -9.0
var stop_log := {"n": 0, "sec": 0.0}


## who = 멈출 몸들(hold_t를 가진 것) · hits = 맞은 병사들. 카메라와 다른 병사는 계속 움직인다
func stop(sec: float, who: Array, hits := PackedInt32Array(), big := false) -> void:
	var k := Game.stop_k()
	if k <= 0.0 or time - _stop_at < (STOP_GAP if big else STOP_GAP_SMALL):
		return
	_stop_at = time
	sec = minf(sec * k, 0.085)
	for b in who:
		if b != null and is_instance_valid(b) and "hold_t" in b:
			b.hold_t = maxf(b.hold_t, sec)
	crowd.stop(hits, sec)
	stop_log.n += 1
	stop_log.sec += sec


## 멈춘 몸에는 시간이 거의 흐르지 않는다(누른 단추는 그대로 받는다)
func held(b, delta: float) -> float:
	if b.hold_t <= 0.0:
		return delta
	b.hold_t -= delta
	return delta * 0.05


# ---------- 끊김 재기: 50밀리초를 넘긴 장과 그때 하던 일 ----------
const HITCH := 0.05
var _hitch_at := 0
var _hitch_warm := 0.0
var _busy := ""
var _busy_t := 0.0
var hitch := {"n": 0, "max": 0.0, "why": "", "by": {}}
var _hitch_saved := false


## 지금 하는 큰 일(끊겼을 때 무엇을 하던 중인지 적으려고)
func busy(what: String, sec: float) -> void:
	_busy = what
	_busy_t = sec


## 얕은 강을 건널 때: 발치의 물보라(영웅과 동료는 걸음마다, 병사는 눈앞의 몇만)
var _wade := {}
var _wade_cd := 0.0
var _wade_rng := RandomNumberGenerator.new()          # 제 주사위: 온 게임의 randf를 쓰면 싸움의 우연이 달라진다
func _wade_tick(delta: float) -> void:
	var w = crowd.water
	if w == null or not Battlefield.bed_on:
		return
	for h in [hero] + allies:
		var p := Vector2(h.position.x, h.position.z)
		var was: Array = _wade.get(h, [p, 0.0])
		var go: Vector2 = p - was[0]
		var left: float = was[1] - go.length()
		if left <= 0.0:
			left = 0.0
			if go.length() > 0.012 and w.depth_at(p) > 0.08 and not Battlefield.in_bed(p, 0.0):
				fx.spray(Vector3(p.x, w.level + 0.06, p.y), Vector3(go.x, 0.0, go.y).normalized(), go.length() > 0.09)
				left = 0.85
		_wade[h] = [p, left]
	_wade_cd -= delta
	if _wade_cd > 0.0 or crowd.count == 0:
		return
	_wade_cd = 0.09
	var here: Vector2 = hero.pos2()
	for t in 14:
		var i: int = _wade_rng.randi() % int(crowd.count)
		if crowd.state[i] in [1, 5] and crowd.pos[i].distance_squared_to(here) < 480.0 and w.depth_at(crowd.pos[i]) > 0.10:
			fx.spray(Vector3(crowd.pos[i].x, w.level + 0.06, crowd.pos[i].y), Vector3(crowd.vel[i].x, 0.0, crowd.vel[i].y).normalized())
			return


## 가려진 영웅의 금빛 테두리: 직접 싸울 때만(볼거리와 일기토에서는 끈다)
var _veil := 0.0
var _veil_own := 0.75
func _veil_tick(delta: float) -> void:
	if hero == null or hero.doll == null:
		return
	var on: bool = phase in ["hold", "signal_ready", "chase"] and not cine_cam and hero.state != "dead" and (duel == null or not duel.on) and (war == null or war.view == null or war.view.k < 0.2)
	var was := _veil
	_veil = move_toward(_veil, 1.0 if on else 0.0, delta * 4.0)
	var own := 2.0 if hero.riding() else 0.75          # 안장에 앉으면 무릎과 말머리가 등에서 멀다: 제 말에 가린 것까지 비치지 않게
	if was != _veil or own != _veil_own or _veil > 0.0 and hero.doll._xray == null:
		_veil_own = own
		hero.doll.xray(_veil, own)


func _process(_delta: float) -> void:
	_veil_tick(_delta)
	var now := Time.get_ticks_usec()
	var sec := float(now - _hitch_at) / 1e6
	_hitch_at = now
	_hitch_warm += minf(sec, 0.1)
	_busy_t -= sec
	if _hitch_warm < 2.0 or get_tree().paused or not get_window().has_focus() or phase in ["victory", "defeat"]:
		return
	if sec > HITCH:
		var why: String = _busy if _busy_t > 0.0 else ("병사가 몰렸을 때" if hero.crowded >= 8 else "싸우는 중")
		hitch.n += 1
		hitch.by[why] = int(hitch.by.get(why, 0)) + 1
		if sec > float(hitch.max):
			hitch.max = sec
			hitch.why = why


## 싸움이 끝나면 설정 화면에 보일 한 줄로 적어 둔다
func _save_hitch() -> void:
	if _hitch_saved:
		return
	_hitch_saved = true
	Game.settings.hitch = "끊김 없음" if int(hitch.n) == 0 else "끊김 %d번, 가장 길게 %.2f초 — %s" % [hitch.n, hitch.max, hitch.why]
	Game.save_settings()


var _ride_k := 0.0
func _update_camera(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.0001)
	var stick := Input.get_axis("cam_left", "cam_right")
	cam_yaw -= stick * 2.6 * Game.look_mult() * real
	var stick_y := Input.get_axis("cam_up", "cam_down")
	cam_pitch = clampf(cam_pitch + stick_y * 1.4 * Game.look_mult() * real, -0.95, -0.12)
	_zoom_tick(real)
	_ride_k = move_toward(_ride_k, 1.0 if hero.riding() else 0.0, real * 1.6)
	var up := 1.6 + 0.62 * smoothstep(0.0, 1.0, _ride_k)          # 말을 타면 머리가 그만큼 높다
	var far := cam_dist * (1.0 + 0.16 * smoothstep(0.0, 1.0, _ride_k))
	var goal := hero.global_position + Vector3(0, up, 0)
	cam_focus = cam_focus.lerp(goal, 1.0 - exp(-10.0 * real))
	var back := Vector3(sin(cam_yaw), 0, cos(cam_yaw))
	var pos := cam_focus + back * cos(cam_pitch) * far + Vector3(0, -sin(cam_pitch) * far, 0)
	if Battlefield.Bulwark.on:
		pos = _off_wall(pos)
	pos.y = maxf(pos.y, Battlefield.ground_at(pos.x, pos.z) + 0.8)      # 언덕 속으로 들어가지 않게
	# 카메라에 바짝 붙은 깃발과 막사는 싸울 때만 성기게 비운다(볼거리 장면에서는 앞을 채우는 그림이 된다)
	var nk := 0.12 if cine_cam and not (duel != null and duel.on) or fixed_cam.size() >= 6 else 1.0          # 일기토에서도 앞을 가리는 깃발을 비운다
	if not is_equal_approx(nk, _cut_k):
		_cut_k = nk
		RenderingServer.global_shader_parameter_set("near_k", nk)
	if fixed_cam.size() >= 6:
		cam.global_position = Vector3(fixed_cam[0], fixed_cam[1], fixed_cam[2])
		cam.look_at(Vector3(fixed_cam[3], fixed_cam[4], fixed_cam[5]))
		return
	if cine_cam:
		pos = cam.global_position.lerp(cine_pos, 1.0 - exp(-3.0 * real)) if phase_t > 0.05 and not _cine_snap else cine_pos
		_cine_snap = false
		cam.global_position = pos
		cam.look_at(cine_look)
	else:
		cam.global_position = pos
		cam.look_at(cam_focus)
	_lift = move_toward(_lift, 0.0 if cine_cam else 0.075 * cam_dist, real * 1.6)
	cam.v_offset = _lift
	if war != null and war.view.k > 0.0:
		var sk := smoothstep(0.0, 1.0, war.view.k)
		cam.global_transform = cam.global_transform.interpolate_with(war.view.sky(), sk)
		weather.rise(sk)
		cam.h_offset = lerpf(0.0, -war.view.shift() * war.view._dist, sk)          # 왼쪽 판을 뺀 나머지의 가운데로
		cam.v_offset = _lift * (1.0 - sk)
	_kick_tick(real)
	if Game.shake > 0.02:
		# 프레임마다 아무 데나 튀지 않고 물결처럼 이어지는 떨림(초당 열두 번쯤) + 아주 조금 기울기
		_shake_t += real
		var q := _shake_t * 75.0
		cam.global_position += Vector3(sin(q) + 0.5 * sin(q * 2.3 + 1.7), sin(q * 1.31 + 4.0) + 0.5 * sin(q * 2.71), sin(q * 0.87 + 2.0)) * Game.shake * 0.085
		cam.rotate_object_local(Vector3.BACK, sin(q * 1.13 + 0.6) * Game.shake * 0.006)
		Game.shake *= pow(0.02, real)
	else:
		Game.shake = 0.0


## 칼이 맞은 느낌: 칼 가는 쪽(dir)으로 power만큼 세게 밀고, 화면을 zoom도 당긴다
func cam_hit(dir: Vector2, power: float, zoom: float = 0.0) -> void:
	if Game.settings.shake:
		_kick_v += Vector3(dir.x, -0.15, dir.y) * power
		_punch = maxf(_punch, zoom)


func _kick_tick(real: float) -> void:
	var left := minf(real, 0.1)
	while left > 0.0:
		var h := minf(left, 0.008)
		_kick_v += (_kick * -900.0 - _kick_v * 42.0) * h
		_kick += _kick_v * h
		left -= h
	_kick = _kick.limit_length(0.7)
	cam.global_position += _kick
	_punch = 0.0 if _punch < 0.02 else _punch * pow(0.0002, real)
	cam.fov = (cine_fov if cine_cam and cine_fov > 0.0 else CAM_FOV) - _punch


## 그림 품질(멈춤 화면·'알아서')이 바뀌거나 창 크기가 바뀔 때
func _fit_quality() -> void:
	Game.fit_view(get_viewport(), float(get_window().size.y), field.env, field.grass)
	crowd.near_dist = float(Game.QUALITY[Game.quality_level()].near)
	field.ground_material().set_shader_parameter("detail", [1.0, 0.75, 0.0][Game.quality_level()])          # 땅의 자국과 잔돌
	field.sun_light.directional_shadow_max_distance = float(Game.QUALITY[Game.quality_level()].sun)


## 뒤를 흐리는 눈(일기토): far = 이 거리부터 흐려진다(0 = 끔). 그림 품질 '낮음'에서는 쓰지 않는다
var _lens: CameraAttributesPractical

func lens(far: float, soft := 9.0, k := 0.075) -> void:
	if far <= 0.0 or Game.quality_level() > 1:
		cam.attributes = null
		return
	if _lens == null:
		_lens = CameraAttributesPractical.new()
		_lens.dof_blur_far_enabled = true
	_lens.dof_blur_far_distance = far
	_lens.dof_blur_far_transition = soft
	_lens.dof_blur_amount = k
	cam.attributes = _lens


## 화면 전체를 덮는 수묵 후처리 사각형을 카메라에 붙인다
static func add_post(camera: Camera3D) -> ShaderMaterial:
	var post := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)
	post.mesh = qm
	var pm := ShaderMaterial.new()
	pm.shader = load("res://src/render/ink_post.gdshader")
	pm.render_priority = 0
	post.material_override = pm
	post.extra_cull_margin = 16384.0
	post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(post)
	post.position = Vector3(0, 0, -1.0)
	return pm


# ---------- 영웅이 부르는 것 ----------
func clamp_hero(p: Vector2, prev: Vector2 = Vector2(0, 10)) -> Vector2:
	p = Vector2(clampf(p.x, -62.0, 62.0), clampf(p.y, -100.0 if not crowd.walls else -109.0, 15.6))
	if story != null:
		p = story.fence(p, prev)
	# 집과 수레(열전의 전장): 둥근 자리마다 밀려난다
	for b in Battlefield.blocks:
		var d := p - Vector2(b.x, b.y)
		if d.length_squared() < b.z * b.z and d.length_squared() > 0.0001:
			p = Vector2(b.x, b.y) + d.normalized() * b.z
	if war != null and war.siege != null:
		p = war.siege.bump(p)          # 충차와 사다리 수레의 몸을 뚫고 지나지 않는다
	return Battlefield.camp_wall(p, prev, 0.9)


## 장수의 걸음: 우리 병사에게 붙들리면 느려진다(열전의 맞설 수 없는 장수를 부대로 막는 길)
func officer_pace(o) -> float:
	if o.might <= 1.0 or (story != null and story.unstoppable()) or crowd.query(o.pos2(), 4.2, Crowd.HAN).size() < 6:
		return 1.0
	return 0.3


func ground_y(p: Vector2) -> float:
	return Battlefield.ground_at(p.x, p.y)


## 땅 위 높이 y인 점
func gpos(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y + ground_y(p), p.y)


func auto_target(p: Vector2, f: Vector2):
	if officer != null and not officer.dead and officer.pos2().distance_to(p) < 7.0:
		return officer.pos2()
	var best = null
	var bd := 5.0
	for j in crowd.query(p, 5.0, Crowd.ZHAO):
		if crowd.walls and Battlefield.Bulwark.sheer(p, crowd.pos[j]):
			continue
		var d: Vector2 = crowd.pos[j] - p
		var score := d.length() - f.dot(d.normalized()) * 1.5
		if score < bd:
			bd = score
			best = crowd.pos[j]
	return best


## 부대 싸움에서 한 명을 벨 때 차는 기세: 벽처럼 선 앞줄은 두드려도 조금, 옆·뒤와 흐트러진 대열은 크게
const SWEEP := ["ult", "burst"]          # 대열이 선 병사도 몇 명까지만 베고 마는 규칙을 받지 않는 것
const FURY := 1.35                      # 떨쳐 내거나 받아친 뒤 몇 숨 동안 칼이 세진다
const MOMENTUM_HIT := {"front": 0.12, "side": 0.35, "back": 0.45, "open": 0.75, "ult": 0.0}


func strike(src, shape: String, rng: float, half: float, dmg: float, knock: float, lift: float, heavy: bool, name: String) -> int:
	if duel != null and duel.on:
		return 0          # 일기토의 칼은 duel.gd가 셈한다
	if heavy and war != null and war.siege != null:
		war.siege.heavy_at(src.pos2(), src.forward2(), rng)
	var p: Vector2 = src.pos2()
	var f: Vector2 = src.forward2()
	var center := p - f * rng * 0.5 if shape == "line" else p
	var cands: PackedInt32Array = crowd.query(center, rng + 1.2, Crowd.ZHAO)
	var n := 0
	var cos_half := cos(deg_to_rad(half))
	var blocked := 0
	var firm := 0                  # 대열이 선 병사 몇에게 닿았나
	var swept := {}                # 부대 싸움: 분대 → [맞은 쪽, 몇 명]
	var struck := PackedInt32Array()
	for j in cands:
		if crowd.walls and Battlefield.Bulwark.sheer(p, crowd.pos[j]):
			continue
		var d: Vector2 = crowd.pos[j] - p
		if _in_shape(shape, d, f, rng, half, cos_half, 0.4):
			var kdir := d.normalized() if d.length() > 0.05 else f
			var sq: int = crowd.squad[j]
			if war != null and not name in SWEEP and crowd.sq_open[sq] <= 0.0 and crowd.sq_mode[sq] != Crowd.M_ROUT:
				if firm >= int(hero.info.get("cleave", Crowd.CLEAVE)[1 if heavy else 0]) + (3 if hero.fury_t > 0.0 else 0):
					continue
				firm += 1
			var walled: bool = war != null and not heavy and name != "ult" and crowd.wall(j, -kdir)
			if name == "burst":
				pass                      # 방패째 밀어낸다
			elif (randf() < float(hero.info.get("wall", Crowd.WALL_BLOCK)) * (0.5 if hero.fury_t > 0.0 else 1.0)) if walled else _shield_blocks(j, d, heavy, name):
				crowd.block(j, kdir)
				if walled:
					swept[sq] = [0, int(swept.get(sq, [0, 0])[1]) + 1]
				blocked += 1
				hero.momentum = minf(100.0, hero.momentum + 0.15 * perk_momentum)
				if blocked <= 2:
					fx.splash(gpos(crowd.pos[j] - kdir * 0.35, 1.35), Vector3(-kdir.x, 0.4, -kdir.y), false)
				continue
			# 한신은 대열의 앞이 단단해도 강공격이면 뚫고, 대기술이면 대열을 통째로 흩는다
			var killed: bool
			if war != null and name == "ult":
				killed = crowd.blast(j, dmg, -kdir, kdir, knock, lift, true)
			elif name == "burst":
				# 떨쳐 내기: 셋에 하나쯤은 쓰러지고 나머지는 나동그라져 몇 숨 동안 덤비지 못한다
				killed = crowd.blast(j, dmg * 3.0 if randf() < 0.36 else 0.6, -kdir, kdir, knock, lift, true, 1.0)
				crowd.cd[j] = maxf(crowd.cd[j], randf_range(1.2, 2.2))
			else:
				killed = crowd.smite(j, dmg * perk_cut * (perk_heavy if heavy else 1.0) * (FURY if hero.fury_t > 0.0 else 1.0), -kdir, kdir, knock, lift, true, 0.2 if heavy else 0.0)
			if war != null:
				var side: int = crowd.side_of(sq, -kdir)
				var how: String = "ult" if name in SWEEP else ("open" if crowd.sq_open[sq] > 0.0 else ["front", "side", "back"][side])
				hit_stats["w_" + how] = int(hit_stats.get("w_" + how, 0)) + 1
				if killed:
					hit_stats["k_" + how] = int(hit_stats.get("k_" + how, 0)) + 1
				swept[sq] = [maxi(side, int(swept.get(sq, [0, 0])[0])), int(swept.get(sq, [0, 0])[1]) + 1]
				hero.momentum = minf(100.0, hero.momentum + float(MOMENTUM_HIT[how]) * perk_momentum * war.zeal())
			n += 1
			struck.append(j)
			if killed:
				_hero_kill()
				hero.momentum = minf(100.0, hero.momentum + (0.65 if war == null else 0.45 * war.zeal()) * perk_momentum)
				if phase == "hold":
					meter = minf(100.0, meter + 0.015)
			if n <= 6:
				fx.splash(gpos(crowd.pos[j], 1.2), Vector3(kdir.x, 0, kdir.y), killed, heavy)
	if not swept.is_empty():
		war.hero_swing(swept, heavy, name)
	if officer != null and not officer.dead:
		var d2: Vector2 = officer.pos2() - p
		if _in_shape(shape, d2, f, rng, half, cos_half, 0.7):
			var mult := 1.0 if heavy else 0.8
			var died: bool = officer.hurt(dmg * 3.0 * mult, heavy, p)
			if story != null and not died and not officer.last_blocked:
				story.officer_hurt(officer)
			if officer.last_blocked:
				blocked += 1
				fx.splash(officer.global_position + Vector3(0, 1.5 + officer.tall(), 0) - Vector3(f.x, 0, f.y) * 0.5, Vector3(-f.x, 0.5, -f.y), false)
				if not _guard_tip:
					_guard_tip = true
					hud.pop("막는 자세 — 강공격으로 깨뜨려라!", false)
			else:
				n += 1
				fx.splash(officer.global_position + Vector3(0, 1.4 + officer.tall(), 0), Vector3(f.x, 0, f.y), true, true)
			if died:
				_hero_kill()
				Game.slowmo(0.2, 1.0)
				var fell: Array = ["적장을 베었다", officer.title] if story == null else story.officer_fell(officer)
				hud.banner(String(fell[0]), String(fell[1]), true, 2.4)
				say(_foe_who("fall"), _to_hero(_foe_who("fall"), "fall"), 5, 0.15)
	if shape == "ring":
		fx.ring(src.global_position, rng, name == "ult")
		if name == "h3" or name == "ult":
			fx.stain(src.global_position, rng * 0.6, false)
	if story != null and src == hero:
		n += story.hero_swung(func(q: Vector2) -> bool: return _in_shape(shape, q - p, f, rng, half, cos_half, 0.5), f, heavy)
	if war != null and src == hero:
		war.gift.swung(n, heavy)
	if n > 0:
		# 여러 번 때리는 기술은 마지막 한 방만 걸린다
		if src != hero or hero.last_blow():
			stop(0.05 if heavy else 0.03, [src], struck, heavy or name == "l4")
		Game.add_shake(0.8 if heavy else 0.3)
		cam_hit(f, 20.0 if heavy else (9.0 if name == "l4" else 5.0), 2.2 if heavy else 0.0)
		Game.sfx("hit_heavy" if heavy else "hit", -1.0)
	if name == "burst" and officer != null and not officer.dead and officer.pos2().distance_to(p) < rng + 1.0:
		officer.parried()
	if name == "ult" and n > 0:
		# 필살기가 맞는 순간: 날아가는 적을 느리게 보여 준다
		if _ult_n <= 1:
			Game.slowmo(0.3, 0.6)
		Game.add_shake(1.6)
		cam_hit(f, 30.0, 6.0)
	if blocked > 0:
		hit_stats["shield_block"] = int(hit_stats.get("shield_block", 0)) + blocked
		Game.sfx("block", -5.0 if n > 0 else -1.0)
		if n == 0:
			stop(0.03, [src])
		if not _shield_tip:
			_shield_tip = true
			hud.pop("방패에 막혔다 — 거듭 치거나 강공격·옆·뒤로!", false)
	return n


## 던진 것이 떨어진 자리(베는 셈 strike가 묻는 것만 갖는다)
class Spot:
	var at := Vector2.ZERO
	var dir := Vector2.UP
	var global_position := Vector3.ZERO

	func pos2() -> Vector2:
		return at

	func forward2() -> Vector2:
		return dir


## 유방의 술독처럼 던지는 몸짓: how = {"dist": 거리, "sec": 날아가는 시간}. 떨어진 둘레의 적이 비틀거린다
func hurl(src, h: Array, how: Dictionary) -> void:
	if duel != null and duel.on:
		return
	var f: Vector2 = src.forward2()
	var to: Vector2 = src.pos2() + f * float(how.dist)
	var near = auto_target(src.pos2(), f)
	if near != null and (near - src.pos2()).normalized().dot(f) > 0.6:
		to = src.pos2() + f * clampf(src.pos2().distance_to(near), 2.5, float(how.dist) + 1.5)
	var from: Vector3 = gpos(src.pos2() + f * 0.5, 1.7)
	Game.sfx("swing", -1.0, 0.8)
	fx.jar(from, gpos(to, 0.25), float(how.sec), func() -> void:
		var s := Spot.new()
		s.at = to
		s.dir = f
		s.global_position = gpos(to, 0.0)
		strike(s, String(h[1]), float(h[2]), float(h[3]), float(h[4]), float(h[5]), float(h[6]), true, "throw")
		Game.sfx("jar", 0.0)
		for i in crowd.query(to, float(h[2]) + 0.6, Crowd.ZHAO):
			if crowd.alive(i):
				crowd.stun(i, 1.5))


## 검방패병은 앞에서 오는 약공격을 방패로 막는다(강공격·대기술·연타 마무리·옆·뒤에서는 못 막음).
## 잇달아 두 번 막은 방패병은 밀려서, 세 번째 약공격에는 뚫린다.
func _shield_blocks(j: int, d: Vector2, heavy: bool, name: String) -> bool:
	if heavy or name == "ult" or name == "l4" or crowd.kind[j] != 1 or crowd.team[j] != Crowd.ZHAO:
		return false
	var st: int = crowd.state[j]
	if st in [Crowd.S_HIT, Crowd.S_ROUT, Crowd.S_FLY, Crowd.S_DEAD, Crowd.S_SWEPT]:
		return false
	if d.length() < 0.05:
		return false
	var fwd := Vector2(sin(crowd.face[j]), cos(crowd.face[j]))
	if fwd.dot(-d.normalized()) <= 0.35:
		return false
	var rec: Array = _shield_hits.get(j, [0, -9.0])
	if time - float(rec[1]) > 1.5:
		rec = [0, time]
	if int(rec[0]) >= SHIELD_BREAK_AFTER:
		_shield_hits.erase(j)
		hit_stats["shield_break"] = int(hit_stats.get("shield_break", 0)) + 1
		return false
	_shield_hits[j] = [int(rec[0]) + 1, time]
	return true


# ---------- 극병의 긴 찌르기 ----------
## 한신 가까이(2.2~6m)에서 한신 쪽을 보는 극병이 0.75초 동안 번쩍이며 땅에 붉은 띠를 그리고,
## 띠를 따라 5m를 찌른다. 피하기(무적)·옆으로 비키기·막기·받아치기로 대응한다. 받아치면 그 병사는 쓰러진다.
func _thrust_tick(delta: float) -> void:
	var live := phase in ["hold", "signal_ready", "chase"]
	for k in range(thrusts.size() - 1, -1, -1):
		var th: Dictionary = thrusts[k]
		var i: int = th.i
		th.t = float(th.t) + delta
		var st: int = crowd.state[i]
		var broken: bool = not crowd.alive(i) or st == Crowd.S_HIT or st == Crowd.S_ROUT or st == Crowd.S_FLY or not live
		if broken and not th.done:
			crowd.lock_t[i] = 0.0
			if is_instance_valid(th.mark):
				th.mark.queue_free()
			thrusts.remove_at(k)
			continue
		if not th.done:
			if th.t < THRUST_WIND:
				crowd.hold_pose(i, th.dir, 0.14, fmod(th.t, 0.16) < 0.08)
			else:
				th.done = true
				crowd.release_thrust(i, th.dir)
				Game.sfx("swing_0", -3.0, 0.8)
				var rel: Vector2 = hero.pos2() - th.o
				var along := rel.dot(th.dir)
				var side := absf(rel.x * th.dir.y - rel.y * th.dir.x)
				if along > -0.6 and along < THRUST_LEN + 0.4 and side < THRUST_W + 0.35 and hero.state != "dead":
					var r := _resolve_hero_hit(THRUST_DMG, crowd.pos[i], null)
					hit_stats["thrust_" + r] = int(hit_stats.get("thrust_" + r, 0)) + 1
					if r == "parry":
						crowd.damage(i, 99.0, th.dir * -1.0, 3.0, 0.0, true)
						_hero_kill()
				else:
					hit_stats["thrust_miss"] = int(hit_stats.get("thrust_miss", 0)) + 1
		elif th.t > THRUST_WIND + 0.5:
			if is_instance_valid(th.mark):
				th.mark.queue_free()
			thrusts.remove_at(k)
	thrust_cd -= delta
	if not live or thrust_cd > 0.0 or thrusts.size() >= 2 or hero.state == "dead":
		return
	thrust_cd = randf_range(2.0, 3.6) / [0.75, 1.0, 1.25][clampi(int(Game.settings.difficulty), 0, 2)]
	var hp2: Vector2 = hero.pos2()
	var best := -1
	var bd := 99.0
	for j in crowd.query(hp2, 6.0, Crowd.ZHAO):
		if crowd.kind[j] != 0 or crowd.lock_t[j] > 0.0:
			continue
		var stj: int = crowd.state[j]
		if stj != Crowd.S_IDLE and stj != Crowd.S_WALK:
			continue
		var to: Vector2 = hp2 - crowd.pos[j]
		var d := to.length()
		if d < 2.2 or d > 6.0:
			continue
		var fwd := Vector2(sin(crowd.face[j]), cos(crowd.face[j]))
		if fwd.dot(to / d) < 0.2:
			continue
		if d < bd:
			bd = d
			best = j
	if best < 0:
		return
	var o: Vector2 = crowd.pos[best]
	var dir: Vector2 = (hp2 - o).normalized()
	crowd.lock_t[best] = THRUST_WIND + 0.5
	var mark: Node3D = fx.line_mark(gpos(o, 0.0), Vector3(dir.x, 0, dir.y), THRUST_LEN, THRUST_W, THRUST_WIND)
	thrusts.append({"i": best, "t": 0.0, "o": o, "dir": dir, "done": false, "mark": mark})
	hit_stats["thrust_start"] = int(hit_stats.get("thrust_start", 0)) + 1


func _in_shape(shape: String, d: Vector2, f: Vector2, rng: float, half: float, cos_half: float, rad: float) -> bool:
	var dist := d.length()
	match shape:
		"arc":
			return dist <= rng + rad and (dist < 0.9 or f.dot(d / dist) >= cos_half)
		"ring":
			return dist <= rng + rad
		"line":
			var along := d.dot(f)
			var perp := absf(d.cross(f))
			return along >= -rng and along <= 1.6 and perp <= half + rad
	return false


func officer_strike(o, rng: float, half: float, dmg: float) -> void:
	for a in allies:
		var ad: Vector2 = a.pos2() - o.pos2()
		if ad.length() < rng + 0.4 and (half > 179.0 or o.forward2().dot(ad.normalized()) > cos(deg_to_rad(half))):
			a.hurt(dmg * 0.7)
	if o.might > 1.0:
		_sweep_ours(o, rng + 0.8, half)
		dmg *= o.might
	elif ring != null:
		ring.swept(o, rng + 0.5, half)
	var d: Vector2 = hero.pos2() - o.pos2()
	var dist := d.length()
	if dist > rng + 0.5 or crowd.walls and Battlefield.Bulwark.sheer(hero.pos2(), o.pos2()):
		return
	if half < 179.0 and dist > 0.8 and o.forward2().dot(d / dist) < cos(deg_to_rad(half)):
		return
	_resolve_hero_hit(dmg, o.pos2(), o)


## 한 사람이 만 명을 당하는 장수: 휘두를 때마다 우리 병사 여럿이 나가떨어진다
func _sweep_ours(o, rng: float, half: float) -> void:
	var n := 0
	crowd.killer = o.killer
	for j in crowd.query(o.pos2(), rng, Crowd.HAN):
		var v: Vector2 = crowd.pos[j] - o.pos2()
		var l := v.length()
		if half < 179.0 and l > 0.8 and o.forward2().dot(v / l) < cos(deg_to_rad(half + 12.0)):
			continue
		var dir := v / maxf(l, 0.2)
		if crowd.damage(j, 5.0, dir, 6.0, 5.5 if randf() < 0.5 else 0.0, false) and n < 4:
			fx.splash(gpos(crowd.pos[j], 1.2), Vector3(dir.x, 0.2, dir.y), true, true)
		n += 1
		if n >= 9:
			break
	if n > 2:
		Game.sfx("hit_heavy", -5.0, 0.85)
		Game.add_shake(0.35)


func _on_hero_struck(dmg: float, from: Vector2) -> void:
	if phase in ["intro", "flags", "victory"]:
		return
	_resolve_hero_hit(dmg * (war.hurt_mult() if war != null else 1.0), from, null, dmg < 10.0)


## small = 병사의 잔 칼질(말에 치이거나 긴 창에 찔린 것, 장수의 칼은 아니다)
func _resolve_hero_hit(dmg: float, from: Vector2, attacker, small := false) -> String:
	var r: String = hero.take_hit(dmg, from, small)
	var key := ("officer_" if attacker != null else "crowd_") + r
	hit_stats[key] = int(hit_stats.get(key, 0)) + 1
	if war != null and r == "hit":
		war.gift.struck()
		if story != null and attacker != null:
			story.hero_hurt()
	elif war != null and r == "nick":
		war.gift.struck(true)
	elif war != null and r == "parry":
		war.gift.parried()
	match r:
		"parry":
			hud.pop("받아치기!", true)
			stop(0.05, [hero, attacker], PackedInt32Array(), true)
			Game.slowmo(0.35, 0.35)
			Game.sfx("clang", 0.0)
			var dir := Vector3(from.x - hero.pos2().x, 0, from.y - hero.pos2().y).normalized()
			Game.add_shake(0.6)
			cam_hit(Vector2(dir.x, dir.z), 16.0, 4.0)
			fx.splash(hero.global_position + Vector3(0, 1.4 + hero.tall(), 0) + dir * 0.8, Vector3.UP, false)
			if attacker != null:
				attacker.parried()
			elif small:
				_riposte(Vector2(dir.x, dir.z))
		"guard":
			Game.sfx("clang", -6.0, 1.2)
			Game.add_shake(0.2)
			cam_hit((hero.pos2() - from).normalized(), 6.0)
		"nick":
			# 버틴다: 피가 튀고 살짝 흔들릴 뿐 몸은 굳지 않는다
			hud.hurt_flash = maxf(hud.hurt_flash, 0.45)
			Game.add_shake(0.16)
			Game.sfx("hurt", -11.0, 1.1)
			var nd := Vector3(from.x - hero.pos2().x, 0, from.y - hero.pos2().y).normalized()
			fx.splash(hero.global_position + Vector3(0, 1.25 + hero.tall(), 0) + nd * 0.3, Vector3(-nd.x, 0.5, -nd.z), false)
			if not _low_said and hero.hp > 0.0 and hero.hp < hero.max_hp * 0.3:
				_low_said = true
				say(hero_id, "b_low", 2, 0.35)
		"hit":
			if not _low_said and hero.hp > 0.0 and hero.hp < hero.max_hp * 0.3:
				_low_said = true
				say(hero_id, "b_low", 2, 0.35)
			hud.hurt_flash = 1.0
			Game.add_shake(0.5)
			cam_hit((hero.pos2() - from).normalized(), 12.0)
			Game.sfx("hurt", -2.0)
			fx.splash(hero.global_position + Vector3(0, 1.3 + hero.tall(), 0), Vector3.UP, true)
	return r


## 병사의 칼을 받아쳤다: 앞에서 덤비던 적들이 나동그라진다
func _riposte(dir: Vector2) -> void:
	var p: Vector2 = hero.pos2()
	var n := 0
	for j in crowd.query(p, 3.6, Crowd.ZHAO):
		var d: Vector2 = crowd.pos[j] - p
		var l := d.length()
		if l > 0.6 and d.dot(dir) / l < 0.1:
			continue
		var kd: Vector2 = d / maxf(l, 0.2)
		if crowd.blast(j, 2.6 if n < 3 else 0.5, -kd, kd, 8.0, 3.4 if n < 5 else 0.0, true, 1.0):
			_hero_kill()
		crowd.cd[j] = maxf(crowd.cd[j], randf_range(1.0, 1.8))
		if war != null:
			crowd.shake_ranks(crowd.squad[j], 2.5)
		n += 1
	fx.ring(gpos(p + dir * 1.2, 0.0), 2.6, false, 0.35)
	Game.learned("parry")
	hit_stats["riposte"] = int(hit_stats.get("riposte", 0)) + 1


## 떨쳐 내기를 시작했다: 가까운 동료가 등을 맞대러 뛰어든다
var _back_cd := 0.0
func on_burst(_h) -> void:
	hit_stats["burst"] = int(hit_stats.get("burst", 0)) + 1
	Game.learned("burst")
	Game.slowmo(0.35, 0.3)
	Game.sfx("roar", -3.0, 0.92)
	Game.add_shake(0.7)
	cam_hit(hero.forward2(), 0.0, 5.0)
	fx.ring(gpos(hero.pos2(), 0.0), 4.6, true, 0.5)
	fx.dust(gpos(hero.pos2(), 0.0), 3.2, 22, 1.8)
	var how: Array = hero.info.get("burst", ["奮", "떨쳐 내기"])
	hud.stamp_feat(how[0], how[1])
	say(hero_id, "b_burst", 4)
	var fear := 0.0
	match hero_id:
		"xiangyu":
			# 『사기』 항우본기: 눈을 부릅뜨고 꾸짖자 쫓던 장수의 사람과 말이 함께 놀라 물러났다
			fear = 14.0
			fx.gust(gpos(hero.pos2(), 0.0), 11.0)
			crowd.gale(hero.pos2(), 9.5, 6.0, 1.3)
		"yuji":
			if war != null:
				war.gift.k = minf(1.0, war.gift.k + 0.34)
	if war != null:
		for s in _squads_near(hero.pos2(), 9.0 if fear > 0.0 else 4.6):
			crowd.shake_ranks(s, 34.0)
			if fear > 0.0:
				crowd.lower(s, fear, "항우의 꾸짖음")
	if time < _back_cd:
		return
	var far := 30.0 if hero_id == "liubang" else 17.0          # 유방이 부르면 멀리서도 달려온다
	var who = null
	for a in allies:
		if a.can_assist() and a.pos2().distance_to(hero.pos2()) < far and (who == null or a.pos2().distance_to(hero.pos2()) < who.pos2().distance_to(hero.pos2())):
			who = a
	if who != null:
		_back_cd = time + (6.0 if hero_id == "liubang" else 12.0)
		who.assist(hero)
		hud.pop("등을 맞대고 — %s" % who.title, true)
		hit_stats["back"] = int(hit_stats.get("back", 0)) + 1


func _squads_near(p: Vector2, r: float) -> Array:
	var out := {}
	for j in crowd.query(p, r, Crowd.ZHAO):
		out[crowd.squad[j]] = true
	return out.keys()


func command(name: String) -> void:
	if duel != null and duel.on or not phase in ["hold", "signal_ready", "chase"]:
		return
	if hero.state in ["idle", "move"]:
		hero._start("order", Vector2.ZERO)
	if name == "charge" and war != null and phase == "hold" and war.siege != null and war.siege.sally():
		say(hero_id, "b_charge", 2)
		return
	if war != null and phase == "hold" and name in ["charge", "hold", "follow"]:
		war.command(name)
		hud.pop({"charge": "모두 돌격", "hold": "모두 지켜라", "follow": "나를 따르라"}[name], name == "charge")
		say(hero_id, {"charge": "b_charge", "hold": "b_hold", "follow": "o_follow"}[name], 2)
		Game.sfx("roar" if name == "charge" else "drum", -3.0)
		return
	match name:
		"charge":
			crowd.set_mode(Crowd.HAN, Crowd.M_CHARGE, Vector2(0, -12.0))
			hud.pop("돌격", true)
			say(hero_id, "b_charge", 2)
			Game.sfx("roar", -3.0)
			crowd.add_morale(Crowd.HAN, 6.0)
		"hold":
			crowd.set_mode(Crowd.HAN, Crowd.M_HOLD)
			hud.pop("지켜라", false)
			say(hero_id, "b_hold", 2)
			Game.sfx("drum", -2.0)
		"volley" when war != null and war.siege != null and war.siege.burn():
			pass
		"volley":
			if han_volley_cd > 0.0:
				hud.pop("쇠뇌를 다시 메기는 중 · %d초" % ceili(han_volley_cd), false)
				return
			if war != null and not war.has_bows():
				hud.pop("쇠뇌대가 무너져 쏠 수 없다", false)
				return
			han_volley_cd = HAN_VOLLEY_CD * perk_volley
			var aim: Vector2 = clamp_hero(hero.pos2() + hero.forward2() * 11.0)
			fx.volley_mark(gpos(aim, 0.0), HAN_VOLLEY_R, 1.0, Color(0.12, 0.11, 0.1))
			han_volleys.append({"pos": aim, "t": 1.0})
			hud.pop("쇠뇌", true)
			say(hero_id, "b_volley", 2)
			Game.sfx("bow", 0.0, 0.85)


## 지키는 성벽 위에서 E · RT: 돌과 끓는 물(패드의 LB는 지휘 화면이라 겹치지 않게 「틈」과 같은 단추를 쓴다)
func pour() -> void:
	if war != null and war.siege != null and phase == "hold" and not (duel != null and duel.on):
		war.siege.boil()


func interact() -> void:
	if phase == "signal_ready":
		hero._start("order", Vector2.ZERO)
		_set_phase("flags")


func on_ultimate(_h) -> void:
	hud.faces.ult_cut(hero_id, String(hero.info.ult), String(hero.info.ult_hanja))
	_ult_n += 1
	busy("필살기", 3.0)
	say(hero_id, "b_ult" if _ult_n % 2 == 1 else "b_ult2", 4)
	# 필살기의 느린 화면은 한 싸움에서 처음 쓸 때만 길게
	if _ult_n == 1:
		Game.slowmo(0.3, 0.7)
	else:
		Game.slowmo(0.55, 0.25)
	_post_flash = 0.45
	crowd.add_morale(Crowd.HAN, 15.0)
	hero.hp = minf(hero.max_hp, hero.hp + hero.max_hp * 0.15)
	Game.sfx("ult", 0.0)
	if war != null:
		war.gift.on_ult()
	_ult_at = time
	if time - _ally_at < DUO_SEC:
		_duo.call_deferred()


## 협공: 두 얼굴이 함께 스치고, 칼이 내려앉는 순간 둘레의 적 부대가 통째로 흔들린다(그 뒤는 동료마다 다르다: duo.gd)
func _duo() -> void:
	Game.learned("duo")
	Album.mark("duos", _ally_who)
	_ult_at = -99.0
	_ally_at = -99.0
	# 벗이나 은인이면 고사에서 온 이름이 따로 있다(data/skills.json의 duo)
	var d2: Dictionary = Companion.info(_ally_who).get("duo", {})
	hud.faces.duo_cut(hero_id, _ally_who, String(d2.get("name", "협공")), String(d2.get("hanja", "挾 攻")), String(d2.get("mean", "")))
	say(_ally_who, _to_hero(_ally_who, "duo"), 5, 1.15)
	hit_stats["duo"] = int(hit_stats.get("duo", 0)) + 1
	busy("협공", 4.0)
	Game.slowmo(0.22, 1.0)
	Game.add_shake(0.8)
	Game.sfx("gong", 0.0, 1.1)
	_post_flash = 0.5
	pair.go(_ally_who)


## 협공이 쓰러뜨린 한 명(영웅의 것으로 센다)
func duo_kill() -> void:
	_hero_kill()


func ally_kill(a) -> void:
	_ally_kill(a)


## 화면이 한 번 번쩍인다
func flash_post(k: float) -> void:
	_post_flash = maxf(_post_flash, k)


func sky_name() -> String:
	return weather.id if weather != null else "clear"


## 지금 잇달아 누르면 협공이 되는가: ["ultimate"] 또는 ["ally_2"]와 남은 몫(1 → 0). 아니면 []
func duo_cue() -> Array:
	if not phase in ["hold", "signal_ready", "chase"]:
		return []
	var k := 1.0 - (time - _ally_at) / DUO_SEC
	if k > 0.0 and hero.momentum >= 100.0:
		return ["ultimate", k]
	k = 1.0 - (time - _ult_at) / DUO_SEC
	if k > 0.0:
		for i in allies.size():
			if ally_ready(i):
				return ["ally_%d" % (i + 1), k]
	return []


## 이 동료를 지금 부를 수 있는가(책사는 쓸 꾀가 있어야)
func ally_ready(i: int) -> bool:
	var a = allies[i]
	return a.can_skill() and (war == null or not war.wits.on(a) or war.wits.ready(a))


func slowmo(scale: float, sec: float) -> void:
	Game.slowmo(scale, sec)


## 무거운 무기가 땅을 치는 순간: 흙이 튀고 땅이 갈라진다(k = 세기)
func quake(at: Vector2, k: float) -> void:
	at = clamp_hero(at, at)
	fx.dust(gpos(at, 0.0), 1.6 + 2.2 * k, int(10 + 16 * k), 1.1)
	fx.crack(gpos(at, 0.0), 1.6 + 2.0 * k)
	Game.add_shake(0.5 * k)
	if duel != null and duel.on:
		return
	Game.sfx("quake", -7.0 + 4.0 * minf(k, 1.5), randf_range(0.92, 1.05))


var _din_cd := 0.0
var _cry_at := -9.0


## 지금 맞붙어 싸우는 병사가 많고 가까울수록 전장 소음을 크게
func _din_tick(delta: float) -> void:
	_din_cd -= delta
	if _din_cd > 0.0:
		return
	_din_cd = 0.2
	var n := 0.0
	var at: Vector2 = hero.pos2()
	for s in crowd.sq_team.size():
		if crowd.sq_engaged[s] > 0:
			n += float(crowd.sq_engaged[s]) * clampf(1.25 - crowd.sq_anchor[s].distance_to(at) / 90.0, 0.25, 1.0)
	Game.din(0.0 if _ended or phase in ["intro", "flags", "victory", "defeat"] else clampf(n / 90.0, 0.0, 1.0))


## 쓰러지는 병사의 짧은 신음: 한신이 벤 적은 자주, 둘레의 다른 병사는 드물게
func _cry(at: Vector2, by_hero: bool) -> void:
	if time - _cry_at < (0.26 if by_hero else 0.7):
		return
	if by_hero and randf() < 0.55:
		_cry_at = time
		Game.sfx("fall", -4.0)
	elif not by_hero and randf() < 0.12 and at.distance_to(hero.pos2()) < 16.0:
		_cry_at = time
		Game.sfx("fall", -12.0, 0.96)


func _on_killed(idx: int, team: int, by_hero: bool) -> void:
	_cry(crowd.pos[idx], by_hero)
	if by_hero and team == Crowd.ZHAO:
		# 영웅 둘레 조군이 겁을 먹는다
		var s: int = crowd.squad[idx]
		if war == null:
			crowd.sq_morale[s] -= 1.2
		if randf() < (0.022 if war == null else 0.008):
			_drop_food(crowd.pos[idx])


func _on_hero_died() -> void:
	if war != null and phase == "hold" and war.rescues > 0:
		_rescue()
		return
	hud.banner("%s 쓰러졌다" % World.i_ga(hero_name), "", false, 2.5)
	say(hero_id, "b_lose", 5, 0.5)
	if hero.riding():
		hero.horse.throw_off(-hero.forward2())
	else:
		create_tween().tween_property(hero.doll, "rotation:x", -1.4, 0.6)
	_set_phase("defeat")


## 부대 싸움에서 영웅이 쓰러지면 호위병이 우리 부대 뒤로 끌어낸다. 대신 전세가 크게 기울고, 거듭될수록 더 크게 기운다.
## 구해 낼 호위병이 다하면 그다음에는 진다(횟수는 war.gd의 rescues) — 그때는 미리 알린다
func _rescue() -> void:
	war.rescues -= 1
	var again := int(war.stats.get("fallen", 0))
	war.stats["fallen"] = again + 1
	hud.banner("%s 쓰러졌다" % World.i_ga(hero_name), "호위병이 끌어낸다 — 전세가 크게 기운다" if story == null else story.carry_say(), false, 2.6)
	if war.rescues == 0:
		hud.note("남은 호위병이 없다 — 다음에 쓰러지면 진다", false)
	say(hero_id, "b_low", 5, 0.4)
	Game.slowmo(0.3, 0.7)
	Game.sfx("drum", 0.0, 0.55)
	war.army.add_tide(-26.0 - 8.0 * again)
	for u in war.army.alive_units(0):
		war.army.shock(u, 7.0 + 3.0 * again, 10.0, "%s 쓰러짐" % World.i_ga(hero_name))
	var tw := create_tween()
	if hero.riding():
		hero.horse.throw_off(-hero.forward2())
		tw.tween_interval(0.5)
	else:
		tw.tween_property(hero.doll, "rotation:x", -1.4, 0.5)
	tw.tween_interval(0.7)
	tw.tween_callback(func() -> void: hud.ink_wipe(0.9))
	tw.tween_interval(0.45)
	tw.tween_callback(_carry_back)


func _carry_back() -> void:
	if phase != "hold":
		return
	var at := Vector2(0, 10.0)
	var bd := 1e9
	for u in war.army.alive_units(0):
		# 싸우지 않는 부대, 뒤쪽에 있는 부대가 먼저
		var d: float = u.pos.distance_to(hero.pos2()) + (30.0 if u.engaged > 0.1 else 0.0) - u.pos.y
		if d < bd:
			bd = d
			at = u.pos + Vector2(0, 6.0)
	if story != null and story.carry_to() != Vector2.INF:
		at = story.carry_to()
	at = clamp_hero(at, at)
	hero.position = Vector3(at.x, Battlefield.ground_at(at.x, at.y), at.y)
	hero.doll.rotation.x = 0.0
	hero.hp = hero.max_hp * 0.55
	hero.momentum *= 0.5
	hero.vel = Vector2.ZERO
	hero.state = "idle"
	hero.inv_t = 3.0
	hero.yaw = PI
	if hero.horse != null:
		hero.horse.settle_on(PI)
	_low_said = false
	cam_focus = hero.position + Vector3(0, 1.6, 0)


# ---------- 조나라 쇠뇌 일제사격: 땅에 붉은 원으로 예고 → 화살 비 ----------
func _volley_tick(delta: float) -> void:
	volley_cd -= delta
	if volley_cd <= 0.0 and hero.state != "dead":
		volley_cd = randf_range(8.0, 12.0) * [1.35, 1.0, 0.75][int(Game.settings.difficulty)]
		var aim: Vector2 = hero.pos2() + hero.vel * 0.5
		aim = clamp_hero(aim)
		var mark: Node3D = fx.volley_mark(gpos(aim, 0.0), 4.2, 1.35)
		volleys.append({"pos": aim, "t": 1.35, "mark": mark})
		Game.sfx("bow", -2.0)
	for v in volleys.duplicate():
		v["t"] -= delta
		if v["t"] <= 0.0:
			volleys.erase(v)
			_volley_hit(v["pos"])


func _volley_hit(at: Vector2) -> void:
	fx.arrows(gpos(at, 0.0), 4.2)
	Game.sfx("arrows", 0.0)
	Game.add_shake(0.25)
	if hero.pos2().distance_to(at) < 4.4:
		_resolve_hero_hit(26.0, at + Vector2(0.01, -0.01), null)
	for a in allies:
		if a.pos2().distance_to(at) < 4.4:
			a.hurt(16.0)
	crowd.killer = "화살 비"
	for j in crowd.query(at, 4.2, -1):
		if randf() < 0.45:
			crowd.damage(j, 2.5 / crowd.sq_guard[crowd.squad[j]], Vector2.ZERO, 0.0, 0.0, false)


# ---------- 한군 쇠뇌: 한신이 고른 곳(앞 11m)에 먹색 원으로 예고 → 화살 비 ----------
func _han_volley_tick(delta: float) -> void:
	han_volley_cd = maxf(0.0, han_volley_cd - delta)
	for v in han_volleys.duplicate():
		v["t"] -= delta
		if v["t"] <= 0.0:
			han_volleys.erase(v)
			_han_volley_hit(v["pos"])


func _han_volley_hit(at: Vector2) -> void:
	fx.arrows(gpos(at, 0.0), HAN_VOLLEY_R, 72)
	Game.sfx("arrows", 0.0, 0.9)
	Game.add_shake(0.3)
	var n := 0
	var shaken := {}
	crowd.killer = "화살 비"
	for j in crowd.query(at, HAN_VOLLEY_R, Crowd.ZHAO):
		if randf() < 0.8:
			var dir: Vector2 = (crowd.pos[j] - at).normalized()
			# 지도 싸움: 위에서 쏟아지니 방패 벽에도 조금은 통하고, 흐트러진 부대에는 크게 통한다
			var fell: bool = crowd.blast(j, randf_range(2.5, 5.0), hero.pos2(), dir, 1.0, 0.0, false, 0.34) if war != null else crowd.damage(j, randf_range(2.5, 5.0), dir, 1.0, 0.0, false)
			if fell:
				n += 1
			shaken[crowd.squad[j]] = true
	# 화살 비를 맞은 분대는 겁을 먹는다
	for s in shaken:
		crowd.lower(s, 8.0, "화살 비")
	if officer != null and not officer.dead and officer.pos2().distance_to(at) < HAN_VOLLEY_R:
		officer.hurt(40.0, false)
	if n > 0:
		_hero_kill(n)
		volley_kills += n
		hud.pop("쇠뇌로 %d명을 쓰러뜨렸다" % n, true)


## 한신이 벤 수를 올린다(이어 베기와 도장까지)
func _hero_kill(n: int = 1) -> void:
	if n <= 0:
		return
	hero.kills += n
	var old := streak
	streak += n
	streak_t = STREAK_SEC
	best_streak = maxi(best_streak, streak)
	if streak / 25 > old / 25:
		hero.momentum = minf(100.0, hero.momentum + 8.0)
		hud.streak_flash = 1.0
		Game.sfx("drum", -7.0, 1.35)
	if _feat < FEATS.size() and hero.kills >= int(FEATS[_feat][0]):
		hud.stamp_feat(FEATS[_feat][1], FEATS[_feat][2])
		_feat += 1
		hero.momentum = minf(100.0, hero.momentum + 20.0)
		Game.sfx("gong", -5.0, 1.25)
		Game.add_shake(0.3)


# ---------- 함께 나온 동료와 필살기 ----------
const START := Vector2(0.0, 8.0)                                                  # 싸움을 시작하는 자리
const BESIDE := [Vector2(-3.0, 1.2), Vector2(3.0, 1.2), Vector2(6.0, 2.4)]        # 곁에 서는 동료의 자리
var _start_at := START

## 처음 설 자리: 제 병사들의 줄 속에 묻히지 않게 한다(진형을 바꿀 때마다 다시 본다). 열전이 따로 세운 영웅은 옮기지 않는다
func line_up() -> void:
	if war == null or hero == null:
		return
	if hero.pos2().distance_to(_start_at) < 0.6 and not (war.siege != null and war.siege.mine):
		var to: Vector2 = war.front_spot(START)
		if to.distance_to(_start_at) > 0.1:
			_start_at = to
			hero.position = gpos(to, 0.0)
			for i in allies.size():
				allies[i].place(to + BESIDE[i] * (1.35 if hero.riding() else 1.0), hero.yaw)
				crowd.ally_pos[i] = allies[i].pos2()
	war.clear_view(hero.pos2())


## 말을 타고 나서는 싸움인가: 들판에서는 영웅 · 부장 · 적장이 모두 탄다. 성을 칠 때는 성 밖까지만, 성을 지킬 때와 장막 둘레의 싸움은 걸어서
func mounts() -> bool:
	return not Game.has_arg("--on-foot") and (story == null or story.rides())


## 이 자리에서 말을 타도 되나. on = 지금 타고 있다(내리는 금과 다시 타는 금을 벌려 두어 오락가락하지 않게)
func may_ride(p: Vector2, on: bool) -> bool:
	if not crowd.walls:
		return true
	if war != null and war.siege != null and war.siege.mine:
		# 지키는 성: 마당에서 타고 문길로 나가 성 밖을 달린다. 계단과 벽 위에서는 내린다
		var B := Battlefield.Bulwark
		if B.zone(p) == 1 or B.on_ladder(p):
			return false
		if B.zone(p) == 2 or p.y < -79.0:
			return absf(p.x) < 4.8 or p.y < (-97.5 if on else -99.0)
		return on or p.y > B.Z + 5.0
	return Battlefield.Bulwark.zone(p) == 0 and p.y > Battlefield.Bulwark.Z + (17.0 if on else 27.0)


const COATS := [0.12, 0.93, 0.80, 0.30]          # 털빛(난수 칸): 우리 쪽 넷
const RAVEN := 0.58                              # 검은 말: 항우의 추(騅)와 먹빛 말 보물


## 이 사람이 타는 말의 털빛. 들판과 일기토가 같은 말을 쓴다. k = 우리 쪽 몇째(0 영웅 · 1부터 부장) · -1 적장. 먹빛 말 보물은 saddle.gd가 덮어쓴다
func coat_of(who: String, k: int) -> float:
	if who == "xiangyu":
		return RAVEN
	if k >= 0:
		return COATS[0 if k == 0 else 1 + (k - 1) % 3]
	return 0.30 if hero_id == "xiangyu" or "black_horse" in Array(cfg.get("relics", {}).get("hero", [])) else 0.62          # 적장은 우리 영웅과 다른 빛의 말로


func _saddle_all() -> void:
	if not mounts():
		return
	hero.saddle_up(coat_of(hero_id, 0), Array(cfg.get("relics", {}).get("hero", [])))
	for k in allies.size():
		var a = allies[k]
		a.saddle_up(coat_of(a.cid, k + 1), Array(cfg.get("relics", {}).get(a.cid, [])))
		a.place(hero.pos2() + BESIDE[k] * 1.35, hero.yaw)
		crowd.ally_pos[k] = a.pos2()
	# 지키는 성: 말은 마당에 매여 있다가, 마당으로 내려오면 달려온다
	if war != null and war.siege != null and war.siege.mine:
		hero.horse.tie(Vector2(5.5, -101.5))
		for k in allies.size():
			allies[k].horse.tie(Vector2(-5.5 - 2.6 * k, -102.0))


## 말끼리 겹치지 않게 밀어낸다(말은 앞뒤로 길어 앞 · 가운데 · 뒤 세 곳에서 잰다). 부장이 영웅에게 더 많이 비켜 준다
const HORSE_GAP := 1.25
func _part_riders(delta: float) -> void:
	crowd.riders.clear()
	var on := []
	for w in [hero] + allies + ([officer] if officer != null and not officer.dead and not officer.gone else []):
		if w.riding() and w.visible:
			on.append(w)
			if w != hero:
				crowd.riders.append(w.pos2())
				crowd.riders.append(w.horse.dir())
	for i in on.size():
		for j in range(i + 1, on.size()):
			var a = on[i]
			var b = on[j]
			var gap: Vector2 = b.pos2() - a.pos2()
			if gap.length() > 3.4:
				continue
			var near := 9.0
			var way := Vector2.RIGHT
			for u in [-0.95, 0.0, 0.95]:
				for v in [-0.95, 0.0, 0.95]:
					var d: Vector2 = gap + b.horse.dir() * v - a.horse.dir() * u
					if d.length() < near:
						near = d.length()
						way = d / near if near > 0.02 else Vector2(-a.horse.dir().y, a.horse.dir().x)
			if near >= HORSE_GAP:
				continue
			var push: float = (HORSE_GAP - near) * minf(1.0, delta * 9.0)
			var give := 0.12 if a == hero and b in allies else 0.5
			_shove(a, -way * push * give)
			_shove(b, way * push * (1.0 - give))


func _shove(w, by: Vector2) -> void:
	var p: Vector2 = clamp_hero(w.pos2() + by, w.pos2())
	w.global_position = Vector3(p.x, ground_y(p), p.y)


## 영웅이 말에서 떨어졌다
func on_thrown(_h) -> void:
	hit_stats["thrown"] = int(hit_stats.get("thrown", 0)) + 1
	hud.pop("말에서 떨어졌다 — 버티면 말이 돌아온다", false)
	Game.add_shake(1.0)
	Game.slowmo(0.4, 0.3)
	cam_hit(-hero.forward2(), 18.0, 3.0)


## 적장을 말에서 떨어뜨렸다
func on_unhorsed(o) -> void:
	hit_stats["unhorsed"] = int(hit_stats.get("unhorsed", 0)) + 1
	hud.pop("적장을 말에서 떨어뜨렸다 — 지금 몰아쳐라!", true)
	Game.slowmo(0.3, 0.5)
	Game.add_shake(0.9)
	Game.sfx("roar", -6.0, 1.1)
	fx.splash(o.global_position + Vector3(0, 1.9, 0), Vector3.UP, true, true)


## 세워 둔 창 앞에서 말이 섰다
var _balk_told := 0
func mount_balked(m, j: int) -> void:
	if m.who != hero:
		return
	hit_stats["balked"] = int(hit_stats.get("balked", 0)) + 1
	if _balk_told < 2:
		_balk_told += 1
		hud.pop("세운 창 앞에서 말이 놀랐다 — 옆이나 뒤로 돌아라", false)
	_resolve_hero_hit(9.0, crowd.pos[j], null)


func _spawn_allies() -> void:
	var ids: Array = Array(cfg.get("allies", [])) if not cfg.is_empty() else ["zhanger"]
	if Game.arg_value("--allies", "") != "":
		ids = Array(Game.arg_value("--allies", "").split(",", false))
	for id in ids:
		if allies.size() >= 3 or Companion.info(String(id)).is_empty():
			continue
		var a := Companion.new()
		a.battle = self
		a.setup(String(id), allies.size())
		a.power *= arm_cut(String(id))
		if relic_perk(String(id), "horse"):
			a.speed_k = 1.12
		for x in ["salve", "shield"]:
			if relic_perk(String(id), x):
				a.max_hp *= 1.15
				a.hp = a.max_hp
		if a.wise and any_perk("wit"):
			a.fill_k = 1.2
		add_child(a)
		a.place(hero.pos2() + BESIDE[allies.size()], hero.yaw)
		allies.append(a)
		crowd.ally_pos.append(a.pos2())
		crowd.ally_up.append(1)
		if Dictionary(cfg.get("close", {})).has(String(id)):
			a.gauge = minf(100.0, a.gauge + Talks.WARM)          # 막사에서 말을 나눈 두 사람이 함께 나왔다


## 다른 동료들의 자리(서로 겹치지 않게)
func allies_at(but) -> Array:
	var out := []
	for a in allies:
		if a != but:
			out.append(a.pos2())
	return out


## 처음 쓰는 순간에 멈칫하지 않게: 나올 사람의 초상과 목소리, 모든 효과를 싸움을 여는 화면에서 미리 읽는다
func _warm() -> void:
	if crowd.quick or DisplayServer.get_name() == "headless":
		return
	var who := [hero_id, foe_id, "foe_a", "foe_b", String(cfg.get("them_wit_id", ""))]
	for a in allies:
		who.append(a.cid)
	Portrait.warm(who)
	Game.warm_voices(who)
	for wait in [0.25, 1.2]:                       # 카메라가 자리를 잡은 뒤, 볼거리가 옮겨 간 뒤 한 번 더
		get_tree().create_timer(wait).timeout.connect(func() -> void:
			if not is_inside_tree():
				return
			var f := -cam.global_transform.basis.z
			var at := cam.global_position + Vector3(f.x, 0.0, f.z).normalized() * 18.0
			fx.warm_all(Vector3(at.x, Battlefield.ground_at(at.x, at.z) - 9.0, at.z)))


func _allies_tick(delta: float) -> void:
	decoy_t = maxf(0.0, decoy_t - delta)
	for a in allies:
		a.tick(delta, hero)
		if a.can_skill() and not a.told and phase in ["hold", "signal_ready", "chase"]:
			a.told = true
			var ak := allies.find(a)
			hud.ally_ready(ak)
			Game.sfx("drum", -9.0, 1.5)
			if a.skills_used == 0:
				var nm := String(a.skill.get("name", ""))
				if war != null and war.wits.on(a):
					nm = war.wits.title(a, war.wits.pick(a).id) if war.wits.ready(a) else ""
				if nm != "":
					hud.pop("%s — %s 「%s」" % [Game.button_name("ally_%d" % (ak + 1)), a.title, nm], true)
	for v in _ally_volleys.duplicate():
		v["t"] -= delta
		if v["t"] <= 0.0:
			_ally_volleys.erase(v)
			_ally_arrow_rain(v["who"], v["pos"], float(v["r"]))
	if _charge_t > 0.0:
		_charge_t -= delta
		if _charge_t <= 0.0:
			# 돌격이 끝나면 하던 대로 돌아간다
			for c in _charge_back:
				if crowd.sq_mode[c[0]] == Crowd.M_CHARGE:
					crowd.sq_mode[c[0]] = c[1]
					crowd.sq_goal[c[0]] = crowd.sq_anchor[c[0]]
			_charge_back.clear()


## 동료를 부른다(Z·X·C). 기운이 차지 않았으면 얼마나 찼는지 알려 준다.
func call_ally(k: int) -> void:
	if duel != null and (duel.on or duel.send(k)):
		return
	if k < 0 or k >= allies.size() or not phase in ["hold", "signal_ready", "chase"]:
		return
	var a = allies[k]
	if not a.up():
		hud.pop("%s 상처를 싸매는 중" % World.eun(a.title), false)
		return
	if not a.can_skill():
		if a.gauge < 100.0:
			hud.pop("%s 숨을 고르는 중 · %d%%" % [World.eun(a.title), int(a.gauge)], false)
		return
	var wits = war.wits if war != null and war.wits.on(a) else null
	if wits != null and not wits.ready(a):
		hud.pop("%s 아직 틈을 보고 있다" % World.eun(a.title), false)
		return
	var trick: Dictionary = wits.take(a) if wits != null else {}
	a.start_skill(hero, trick)
	Game.learned("ally" if wits == null else "wit")
	_ally_at = time
	_ally_who = a.cid
	if time - _ult_at < DUO_SEC:
		_duo.call_deferred()
	if wits != null:
		hud.faces.ally_cut(a.cid, a.title, wits.title(a, trick.id), wits.hanja(a, trick.id))
		say(a.cid, wits.voice_key(a, trick.id), 4)
	else:
		hud.faces.ally_cut(a.cid, a.title, String(a.skill.get("name", "")), String(a.skill.get("hanja", "")))
		say(a.cid, "skill", 4)
	busy("동료의 필살기", 3.0)
	var known: bool = _ally_used.has(a.cid)
	_ally_used[a.cid] = true
	Game.slowmo(0.6 if known else 0.3, 0.2 if known else 0.45)
	Game.sfx("officer_shout", -8.0)
	_post_flash = 0.25


## 동료의 공격. 적장은 거의 쓰러질 때까지만 몰아붙이고, 마지막은 한신에게 남긴다.
func ally_strike(a, shape: String, rng: float, half: float, dmg: float, knock: float, lift: float, heavy: bool, quiet: bool = false) -> int:
	var p: Vector2 = a.pos2()
	var f: Vector2 = a.forward2()
	var center := p - f * rng * 0.5 if shape == "line" else p
	var cos_half := cos(deg_to_rad(half))
	var n := 0
	var shaken := {}
	crowd.killer = "동료"
	for j in crowd.query(center, rng + 1.2, Crowd.ZHAO):
		if crowd.walls and Battlefield.Bulwark.sheer(p, crowd.pos[j]):
			continue
		var d: Vector2 = crowd.pos[j] - p
		if not _in_shape(shape, d, f, rng, half, cos_half, 0.4):
			continue
		var kdir := d.normalized() if d.length() > 0.05 else f
		if not heavy and (crowd.wall(j, -kdir) if war != null else crowd.kind[j] == 1) and randf() < 0.6:
			crowd.block(j, kdir)
			continue
		var s: int = crowd.squad[j]
		if crowd.blast(j, dmg, -kdir, kdir, knock, lift, false) if heavy and war != null else crowd.smite(j, dmg, -kdir, kdir, knock, lift, false, 0.2 if heavy else 0.0):
			_ally_kill(a)
			crowd.lower(s, 0.8, "동료가 벰")
		if heavy and war != null:
			shaken[s] = true
		n += 1
		if n <= (6 if heavy else 2):
			fx.splash(gpos(crowd.pos[j], 1.2), Vector3(kdir.x, 0, kdir.y), true, heavy)
	for s in shaken:
		crowd.shake_ranks(s, 45.0)
	if officer != null and not officer.dead:
		var d2: Vector2 = officer.pos2() - p
		if _in_shape(shape, d2, f, rng, half, cos_half, 0.7):
			var od := minf(dmg * (1.6 if heavy else 1.2), officer.hp - 1.0)
			if od > 0.0:
				officer.hurt(od, heavy, p)
				fx.splash(officer.global_position + Vector3(0, 1.4 + officer.tall(), 0), Vector3(f.x, 0, f.y), true, heavy)
				n += 1
	if n > 0 and not quiet:
		Game.sfx("hit_heavy" if heavy else "hit", -2.0 if heavy else -13.0)
	return n


## 동료가 벤 한 명: 동료의 기운이 조금 차고, 한신의 기세도 오른다
func _ally_kill(a) -> void:
	a.kills += 1
	a.gauge = minf(100.0, a.gauge + 0.5)
	hero.momentum = minf(100.0, hero.momentum + 0.35)


## 뛰어내려 휩쓸기
func ally_slam(a, rng: float, dmg: float, knock: float, lift: float, first: bool) -> void:
	var n := ally_strike(a, "ring", rng, 180.0, dmg, knock, lift, true)
	var at := gpos(a.pos2(), 0.0)
	fx.ring(at, rng, first)
	if first:
		fx.stain(at, rng * 0.6, false)
		Game.sfx("ult", -7.0, 1.15)
	Game.add_shake(1.3 if first else 0.7)
	if n > 0:
		stop(0.05, [a], PackedInt32Array(), first)


## 병사들과 함께 돌격
func ally_charge(a, dir: Vector2) -> void:
	if war != null and phase == "hold":
		war.ally_charge(a.pos2())
		Game.sfx("roar", -3.0, 1.05)
		Game.add_shake(0.5)
		return
	_charge_t = 7.0
	for s in crowd.sq_team.size():
		if crowd.sq_team[s] != Crowd.HAN or crowd.sq_mode[s] == Crowd.M_ROUT or crowd.sq_alive[s] == 0:
			continue
		if crowd.sq_anchor[s].distance_to(a.pos2()) > 26.0:
			continue
		if crowd.sq_mode[s] != Crowd.M_CHARGE:
			_charge_back.append([s, crowd.sq_mode[s]])
		crowd.sq_mode[s] = Crowd.M_CHARGE
		crowd.sq_goal[s] = crowd.sq_anchor[s] + dir * 16.0
		crowd.sq_morale[s] += 16.0
	Game.sfx("roar", -3.0, 1.05)
	Game.add_shake(0.5)


func ally_arrows(a, at: Vector2, r: float, wait: float) -> void:
	fx.volley_mark(gpos(at, 0.0), r, wait, Color(0.12, 0.11, 0.1))
	_ally_volleys.append({"who": a, "pos": at, "r": r, "t": wait})
	Game.sfx("bow", -1.0, 0.8)


func _ally_arrow_rain(a, at: Vector2, r: float) -> void:
	fx.arrows(gpos(at, 0.0), r, 90)
	Game.sfx("arrows", 0.0, 0.85)
	Game.add_shake(0.4)
	crowd.killer = "동료"
	for j in crowd.query(at, r, Crowd.ZHAO):
		if randf() < 0.85:
			var s: int = crowd.squad[j]
			var away: Vector2 = (crowd.pos[j] - at).normalized()
			if crowd.smite(j, randf_range(4.0, 8.0) * a.power, -away, away, 1.5, 0.0, false, 0.4):
				_ally_kill(a)
			crowd.lower(s, 0.9, "동료 화살")
	if officer != null and not officer.dead and officer.pos2().distance_to(at) < r:
		officer.hurt(minf(45.0, maxf(0.0, officer.hp - 1.0)), true)


## 계책: 둘레의 적이 얼어붙고 싸울 마음을 잃는다
func ally_plan(a, r: float) -> void:
	var at: Vector2 = hero.pos2()
	fx.ring(gpos(at, 0.0), r, false, 0.8)
	fx.ring(gpos(at, 0.0), r * 0.6, true, 0.7)
	var hit := {}
	var n := 0
	for j in crowd.query(at, r, Crowd.ZHAO):
		if crowd.stun(j, randf_range(3.0, 4.2)):
			n += 1
			hit[crowd.squad[j]] = true
	for s in hit:
		crowd.lower(s, (30.0 if war == null else 15.0) * a.wit, "동료 계책")
		crowd.shake_ranks(s, 90.0)
	for k in range(thrusts.size() - 1, -1, -1):
		var th: Dictionary = thrusts[k]
		if not th.done and at.distance_to(th.o) < r:
			if is_instance_valid(th.mark):
				th.mark.queue_free()
			thrusts.remove_at(k)
	if officer != null and not officer.dead and officer.pos2().distance_to(at) < r:
		officer.parried()
		officer.stagger = 2.6
	hud.pop("적 %d명이 얼어붙었다" % n, true)
	Game.sfx("gong", -5.0, 1.2)


## 북돋우기: 한신의 체력과 기세, 병사들의 사기, 새 분대 둘
func ally_rally(a) -> void:
	hero.hp = minf(hero.max_hp, hero.hp + hero.max_hp * 0.4)
	hero.momentum = minf(100.0, hero.momentum + 25.0)
	crowd.add_morale(Crowd.HAN, 22.0)
	for b in allies:
		if b.up():
			b.hp = minf(b.max_hp, b.hp + b.max_hp * 0.4)
	fx.ring(gpos(hero.pos2(), 0.0), 9.0, true, 0.8)
	if war != null and phase == "hold":
		var u = war.army.refill(0, 40)
		for v in war.army.alive_units(0):
			war.army.cheer(v, 14.0)
		_rebuild_flags()
		hud.pop(hero_name + " 체력 +40% · " + ("%s에 새 병사 마흔" % u.name if u != null else "온 군대의 사기가 오른다"), true)
		Game.sfx("drum", 0.0, 0.8)
		Game.sfx("roar", -6.0, 1.1)
		return
	for k in 2:
		var at: Vector2 = clamp_hero(hero.pos2() - hero.forward2() * 5.0 + Vector2(-5.0 + k * 10.0, 0.0), hero.pos2())
		var s: int = crowd.add_squad(Crowd.HAN, k, at, hero.yaw, 5, 4, 80.0, 4.0)
		if s >= 0:
			crowd.sq_mode[s] = Crowd.M_ADVANCE
			crowd.sq_goal[s] = at + hero.forward2() * 9.0
	_rebuild_flags()
	hud.pop(hero_name + " 체력 +40% · 새 병사 마흔", true)
	Game.sfx("drum", 0.0, 0.8)
	Game.sfx("roar", -6.0, 1.1)


## 유인: 적의 눈이 한신을 떠나 동료에게 쏠린다
func ally_decoy(a) -> void:
	decoy_t = Companion.TAUNT_SEC
	var p: Vector2 = a.pos2()
	fx.ring(gpos(p, 0.0), 12.0, true, 0.8)
	for s in crowd.sq_team.size():
		if crowd.sq_team[s] == Crowd.ZHAO and crowd.sq_mode[s] != Crowd.M_ROUT and crowd.sq_anchor[s].distance_to(p) < 24.0:
			crowd.sq_goal[s] = p
			crowd.lower(s, 8.0, "유인")
	if war != null:
		war.ally_decoy(p)
	if officer != null and not officer.dead:
		officer.parried()
	hud.pop("적의 눈이 %s에게 쏠린다 — 마음껏 쳐라" % a.title, true)
	Game.sfx("officer_shout", 0.0, 0.9)


# ---------- 주먹밥: 가끔 떨어지고, 가까이 가면 체력이 찬다 ----------
func _drop_food(at: Vector2) -> void:
	if foods.size() >= 6:
		return
	var n := Node3D.new()
	add_child(n)
	n.position = gpos(clamp_hero(at, at), 0.0)          # 발이 닿는 자리에: 마당 끝 너머에 떨어져 봇이 그것만 쫓은 판이 있었다(1/1)
	var leaf := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.38
	cm.bottom_radius = 0.38
	cm.height = 0.04
	leaf.mesh = cm
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(0.25, 0.35, 0.22)
	lm.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	leaf.material_override = lm
	n.add_child(leaf)
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.38
	ball.mesh = sm
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.97, 0.95, 0.9)
	bm.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	ball.material_override = bm
	ball.position = Vector3(0, 0.22, 0)
	n.add_child(ball)
	foods.append({"node": n, "t": 0.0})


func _food_tick(delta: float) -> void:
	for f in foods.duplicate():
		f["t"] += delta
		var n: Node3D = f["node"]
		n.get_child(1).position.y = 0.25 + sin(float(f["t"]) * 4.0) * 0.06
		n.rotation.y += delta
		var d := Vector2(n.position.x, n.position.z).distance_to(hero.pos2())
		if d < 1.8 and hero.state != "dead" and float(f["t"]) > 0.4:
			hero.hp = minf(hero.max_hp, hero.hp + hero.max_hp * 0.2)
			hud.pop("주먹밥 · 체력 +20%", false)
			Game.sfx("eat", -2.0)
			foods.erase(f)
			n.queue_free()
		elif float(f["t"]) > 40.0:
			foods.erase(f)
			n.queue_free()
