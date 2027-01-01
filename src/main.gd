extends Node
## 화면 흐름: 처음 화면 → 천하 지도(한중) ⇄ 직접 싸우는 전투, 또는 전장 연습(정형) → 결과. 멈춤(Esc·Start).
## 시험 옵션: --jump title|settings|album|select|battle|pause|results|map|prologue, --shot 경로, --autotest
##   서장: --jump prologue [--era xingyang] [--beat 말번호] — 끝나면 지도로
##   지도: --seed N(새 게임 주사위), --map-sel 땅id(그 땅을 골라 둠), --map-dlg attack|scheme|recruit|event|defend|end(그 창을 열어 둠)
##   지도 싸움 본보기: --campaign field|siege|ambush|defend (--autotest나 --jump battle과 함께)
##   열전의 싸움: --story julu (항우 · 거록)

const BattleScene = preload("res://src/battle/battle.gd")
const Story = preload("res://src/battle/story.gd")
const Battlefield = preload("res://src/battle/battlefield.gd")
const Screens = preload("res://src/ui/screens.gd")
const Heroes = preload("res://src/hero/heroes.gd")
const Autotest = preload("res://tests/autotest.gd")
const DialogCheck = preload("res://tests/dialog_check.gd")
const MapScreen = preload("res://src/strategy/map_screen.gd")
const Prologue = preload("res://src/story/prologue.gd")
const ProlXy = preload("res://src/story/xingyang.gd")
const ProlEnd = preload("res://src/story/bigwind.gd")
const ProlToe = preload("res://src/story/tiptoe.gd")
const Between = preload("res://src/story/between.gd")
## 어느 시대에서 시작하나(시험 옵션 --scenario)
var SCENARIO: String:
	get:
		return Game.arg_value("--scenario", "hanzhong")

var current: Node
var screens: CanvasLayer
var bot = null
var _again := 0          # 시험: 다시 싸울 판 수
var mode := ""
var _back_t := 0.0
var map_ui = null
## 지도에서 들어온 싸움(비어 있으면 전장 연습): {kind: attack|defend, attack|i}
var _battle_ctx: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	screens = Screens.new()
	add_child(screens)
	screens.start_pressed.connect(func() -> void: show_select())
	screens.hero_chosen.connect(_on_hero_chosen)
	screens.retry.connect(func() -> void: start_battle())
	screens.to_select.connect(func() -> void: show_select())
	screens.to_title.connect(func() -> void: show_title())
	screens.resume.connect(func() -> void: _set_paused(false))
	screens.quit_game.connect(func() -> void: Game.quit(0))
	screens.campaign_new.connect(_new_story)
	screens.prologue.connect(func(id: String) -> void: show_prologue(show_eras, 0, id))
	screens.campaign_continue.connect(func(id: String) -> void: start_campaign(true, id))
	screens.to_eras.connect(func() -> void: show_eras())
	screens.load_slot.connect(func(slot: String) -> void:
		var w := World.load_slot(slot)
		if w != null:
			if Saves.kind_of(slot) != "auto":
				Saves.keep_auto(w.slot_id())          # 같은 임금으로 하던 판이 저절로 한 저장에 있으면 덮이기 전에 남긴다
			open_save(w))
	screens.to_map.connect(_back_to_map)
	# 소리 시험(--write-movie로 섞인 소리를 녹음할 때): 입체 그림을 끄면 훨씬 빠르다
	if Game.has_arg("--no3d"):
		get_viewport().disable_3d = true
	# 시험: --campaign field|siege|ambush|defend 이면 지도 싸움의 본보기 설정으로 전투를 연다
	var camp := Game.arg_value("--campaign", "")
	if camp != "":
		Game.battle_setup = sample_setup(camp)
	if Game.arg_value("--story", "") != "":
		Game.battle_setup = Story.cfg_of(Game.arg_value("--story", ""))
	if Game.has_arg("--autotest"):
		_again = int(Game.arg_value("--again", "0"))
		bot = Autotest.new()
		bot.main = self
		add_child(bot)
		if Game.has_arg("--prologue"):
			# 서장 시험: 처음부터 끝까지 저절로 흘러가는지(장면마다 한 번씩은 그려 봄)
			bot.queue_free()
			bot = null
			# 내보낸 실행 파일에서도 돌려, 얼굴과 목소리가 빠짐없이 들어 있는지 함께 본다
			var t0 := Time.get_ticks_msec()
			var lost := _lost_files()
			var pid := Game.arg_value("--era", "hanzhong")
			show_prologue(func() -> void:
				print("[서장] 끝까지 흘렀음 · 게임 시간 %.0f초 · 실제 %.0f초 · 빠진 얼굴·목소리 %d" % [get_tree().get_frame() / 60.0, (Time.get_ticks_msec() - t0) / 1000.0, lost])
				Game.quit(0 if lost == 0 else 1), 0, pid)
		elif Game.has_arg("--dialogs"):
			var dc := DialogCheck.new()
			dc.main = self
			add_child(dc)
			dc.run()
		elif Game.has_arg("--trip"):
			# 왕복 시험: 지도 → 직접 싸움(봇) → 지도
			start_campaign(false)
			# --merit N: 한신의 공을 N으로 두고 간다(성장 효과 시험)
			var mt := int(Game.arg_value("--merit", "-1"))
			if mt >= 0:
				for cid in Game.world.chars:
					var c: Dictionary = Game.world.chars[cid]
					if c.get("hero", false) and c.faction == Game.world.player:
						c.merit = mt
			var sp := Game.arg_value("--special", "")
			var guest := Game.arg_value("--trial", "")
			var why: String = map_ui.trip_trial(guest) if guest != "" else map_ui.trip_special(sp) if sp != "" else (map_ui.trip_finale() if Game.has_arg("--finale") else (map_ui.trip_march() if Game.has_arg("--march") else map_ui.trip_direct()))
			if why != "":
				print("[왕복] 실패: " + why)
				Game.quit(1)
		else:
			start_battle()
	else:
		var jump := Game.arg_value("--jump", "title")
		match jump:
			"battle":
				start_battle()
			"pause":
				start_battle()
				_set_paused.call_deferred(true)
			"eras":
				show_eras()
				if Game.has_arg("--lords"):
					screens.show_lords(Game.arg_value("--era", SCENARIO), Game.arg_value("--lord", ""))
				elif Game.arg_value("--era", "") != "":
					screens.ask_era(Game.arg_value("--era", ""), Eras.saved(Game.arg_value("--era", "")))
			"select":
				show_select()
				if Game.arg_value("--who", "") != "":
					screens.show_battles(Game.arg_value("--who", ""))
			"settings":
				show_title()
				screens.show_settings()
			"saves":
				show_title()
				screens.show_saves()
			"album":
				show_title()
				Album.demo(World.new_game(SCENARIO, 1))
				screens.show_album(Game.arg_value("--era", ""))
			"map":
				start_campaign(false)
			"trial":
				# 찾아온 무장과 겨루는 자리의 사진: --jump trial --join 사람 [--hero 나설 사람]
				start_campaign(false)
				map_ui.trip_trial(Game.arg_value("--join", "jinxi"))
			"special":
				# 이름난 싸움 사진: --jump special --special 이름 [--phase …]
				start_campaign(false)
				map_ui.trip_special(Game.arg_value("--special", ""))
			"prologue":
				var pe := Game.arg_value("--era", SCENARIO)
				show_prologue(func() -> void:
					if pe.ends_with("_end"):
						show_eras()
					else:
						start_campaign(false, pe), int(Game.arg_value("--beat", "0")), pe)
			"results":
				var named := Game.arg_value("--special", "")
				if named != "":
					# 지도에서 들어간 이름난 싸움(finale = 해하)의 결과 화면
					start_campaign(false)
					if named == "finale":
						map_ui.trip_finale()
					else:
						map_ui.trip_special(named)
					var tale := String(Game.battle_setup.get("story", ""))
					var fake := sample_result(tale, "" if tale != "" or Game.battle_setup.get("classic", false) else "field", Game.has_arg("--lose"))
					fake.erase("story")
					fake.erase("prev_tale")
					if Game.battle_setup.get("classic", false):
						fake["grade_at"] = [Game.GRADE_A, Game.GRADE_B]
						fake["score_how"] = "처치(동료 몫까지) · 받아치기 · 살아남은 우리 군사 · 덜 맞기"
					_on_battle_finished(fake)
				else:
					show_title()
					screens.show_results(sample_result(Game.arg_value("--story", ""), camp, Game.has_arg("--lose")))
			_:
				show_title()
	var shot := Game.arg_value("--shot", "")
	if shot != "":
		_shot_later(shot, Game.arg_value("--shot-frames", "12"))


## 화면 사진과 창 크기 시험에 쓰는 가짜 결과(기록은 저장하지 않음). tale 열전 이름 · camp 지도 싸움의 전장("" 이면 정형) · lose 진 판
func sample_result(tale: String, camp: String, lose: bool) -> Dictionary:
	var r := {"win": not lose, "time": 214.0, "kills": 612, "parries": 7, "damage": 96, "han_alive": 160, "streak": 87,
		"grade": "을", "score": 300, "prev_best": 286, "difficulty": 1, "ally_left": 0.62, "enemy_left": 0.2,
		"allies": [{"id": "zhanger", "name": "장이", "kills": 161, "skills": 5, "skill": "문경지교", "downs": 0}]}
	if tale == "" and camp == "":
		return r
	r["campaign"] = true
	r["cfg"] = Story.cfg_of(tale) if tale != "" else sample_setup(camp)
	r["allies"] = [{"id": "fankuai", "name": "번쾌", "kills": 169, "skills": 3, "skill": "두주불사", "downs": 0},
		{"id": "zhangliang", "name": "장량", "kills": 0, "skills": 3, "skill": "운주유악", "downs": 0, "wise": true, "undone": 47, "broke": 3,
			"deeds": "운주유악 1번 · 이간 1번 · 간파 1번"}]
	var who: String = Heroes.info(String(r.cfg.get("hero_id", "hanxin"))).name
	r["honors"] = {"score": 60, "grade": "을", "at": [70, 45], "rows": [["살린 군사", "62%", 25, 35], ["읽은 수", "3번 가운데 2", 13, 20], ["부린 꾀", "5번", 20, 30], ["빠르기", "2분 28초", 8, 15], ["쓰러짐", "1번", -6, 0]]}
	if lose:
		r["review"] = {"rows": [{"seal": "騎", "text": "적 기병에게 옆과 뒤를 3번 찔렸다", "share": 0.41}, {"seal": "弩", "text": "적의 쇠뇌에 33명을 잃었다", "share": 0.27},
			{"seal": "將", "text": "%s 2번 쓰러졌다" % World.i_ga(who), "share": 0.18}], "sum": "적의 작전 4번 가운데 1번 막음 · 알아본 틈 6번 가운데 1번 침 · 무너진 부대 우리 4 · 적 2",
			"tip": "보병에게 「지켜라」(2)를 내리면 창을 세워 기병을 막는다"}
	else:
		r["review"] = {"rows": [{"seal": "將", "text": "%s 앞장서 222명을 베었다" % World.i_ga(who), "share": 0.46}, {"seal": "騎", "text": "기병이 옆과 뒤를 3번 찔렀다", "share": 0.21},
			{"seal": "計", "text": "비책 「거짓 후퇴」에 적이 흔들렸다", "share": 0.12}], "sum": "적의 작전 3번 가운데 2번 막음 · 알아본 틈 5번 가운데 4번 침 · 무너진 부대 우리 1 · 적 7",
			"tip": "동료의 필살기 바로 뒤에 Q — 둘이 함께 치는 협공"}
	if tale != "":
		var st = Story.make(tale)
		r["story"] = true
		r["head"] = st.result_head(r.win)
		var at: Array = st.grade_at()
		r["grade_at"] = at
		r["score"] = (int(at[0]) + int(at[1])) / 2
		r["score_how"] = st.score_how()
		r["prev_tale"] = [int(r.score) - 14, "을"]
		r["end"] = st.result_end(r.win)
		st.free()
	return r


## 시험: 대사표와 초상표에 적힌 파일 가운데 없는 것의 수
func _lost_files() -> int:
	var n := 0
	var lost := 0
	for who in Game.voice_table():
		for key in Game.voice_table()[who].get("lines", {}):
			n += 1
			if not ResourceLoader.exists("res://assets/voice/%s/%s.ogg" % [who, key]):
				lost += 1
	for id in Portrait.table():
		n += 1
		if not Portrait.has_pic(id) or Portrait.table()[id].has("alt") and not ResourceLoader.exists(Portrait.DIR + id + "_t.webp"):
			lost += 1
	print("[서장] 얼굴·목소리 파일 %d개 가운데 없는 것 %d" % [n, lost])
	return lost


## 지도 싸움 본보기(시험·사진용): 진창 싸움. --at 땅id를 주면 그 땅의 이름과 명물로, 지키던 나라와 싸운다(--jump battle --campaign siege --at pengcheng --leader 항우)
static func sample_setup(kind: String) -> Dictionary:
	var d := _sample(kind)
	var at := Game.arg_value("--at", "")
	for scen in World.SCENARIOS:
		var w := World.new_game(scen, 1)
		if at == "" or not w.provs.has(at):
			continue
		var own: String = w.provs[at].owner if not w.is_mine(at) else "chu"
		var lead: String = String(w.chars.get(d.them_id, {}).get("faction", ""))
		if lead != "" and lead != w.player and Game.has_arg("--leader"):
			own = lead                      # 적장을 골랐으면 그 사람의 나라
		var f: Dictionary = w.factions.get(Game.arg_value("--foe", own), w.factions["chu"])
		d.merge({"place": w.pname(at), "hanja": w.phanja(at), "prov": at, "them_name": f.name, "them_color": f.color, "them_seal": f.seal, "sight": Sight.model_of(w, at),
			"sight_name": String(Rules.sight(w, at).get("name", ""))}, true)
		if not w.is_mine(at):
			break
	var us := Game.arg_value("--us", "")          # 우리 나라(--us jiujiang): 이름 · 글자 · 색
	if us != "":
		var mine: Dictionary = World.new_game(World.SCENARIOS[0], 1).factions[us]
		d.merge({"us_name": mine.name, "us_seal": mine.seal, "us_color": mine.color}, true)
	return d


static func _sample(kind: String) -> Dictionary:
	var d := _sample_of(kind)
	var two := Game.arg_value("--with", "").split(":")          # 다른 길로 온 적(--with "초의 수양 군사:6,000")
	if two.size() == 2:
		d["with"] = {"name": two[0], "troops": two[1]}
	return d


static func _sample_of(kind: String) -> Dictionary:
	return {"place": "진창", "hanja": "陳倉", "prov": "chencang", "kind": "ambush" if kind == "ambush" else ("siege" if kind == "siege" else "field"),
		"terrain": "pass", "defending": kind == "defend", "us_troops": 15000, "them_troops": 12000, "us_train": 50.0,
		"them_train": 55.0, "wall": float(Game.arg_value("--wall", "60" if kind == "siege" else "45")), "inside": Game.has_arg("--inside"), "ratio": float(Game.arg_value("--ratio", "1.0")), "surprise": kind == "ambush", "them_name": "옹", "them_color": "#2b2927",
		"foe_vigor": float(Game.arg_value("--foe-vigor", "1.0")), "sung": Game.has_arg("--sung"), "trapped": Game.has_arg("--trapped"), "relics": _test_relics(), "river": Game.has_arg("--bed"),
		"them_seal": "雍", "them_leader": Game.arg_value("--leader", "조분"), "them_id": _id_of(Game.arg_value("--leader", "조분")), "odds": 0.5,
		"hero_id": Game.arg_value("--hero", "hanxin"), "hero": String(World.sample_char(Game.arg_value("--hero", "hanxin")).get("name", "한신")),
		"them_wit": _wit_of(Game.arg_value("--leader", "조분")), "them_wit_id": _id_of(Game.arg_value("--leader", "조분")), "them_wit_name": Game.arg_value("--leader", "조분"),
		"allies": Array(Game.arg_value("--allies", "fankuai,zhangliang").split(",", false))}


## 이름 → 지략(시험용. --foe-wit 수로 바꿀 수 있다)
static func _wit_of(name: String) -> float:
	if Game.arg_value("--foe-wit", "") != "":
		return float(Game.arg_value("--foe-wit", "0"))
	return float(World.sample_char(_id_of(name)).get("int", 0))


## 이름 → 인물 id(시험용)
static func _id_of(name: String) -> String:
	for scen in World.SCENARIOS:
		var w := World.new_game(scen, 1)
		for cid in w.chars:
			if w.chars[cid].name == name:
				return cid
	return ""


## 시험: --relics hero:night_sword,zhangliang:strategy_book
static func _test_relics() -> Dictionary:
	var out := {}
	for r in Game.arg_value("--relics", "").split(",", false):
		var kv := String(r).split(":")
		if kv.size() == 2:
			if not out.has(kv[0]):
				out[kv[0]] = []
			out[kv[0]].append(kv[1])
	return out


func _swap(n: Node) -> void:
	get_tree().paused = false
	if current != null:
		current.queue_free()
	current = n
	if n != null:
		n.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(n)


## 처음 화면과 영웅 고르기 뒤에 천천히 도는 전장
func _backdrop() -> void:
	if mode == "title" or mode == "select":
		return
	var n := Node3D.new()
	Battlefield.layout = ""
	var field := Battlefield.new()
	n.add_child(field)
	var cam := Camera3D.new()
	cam.fov = 52.0
	cam.far = 700.0
	n.add_child(cam)
	cam.current = true
	BattleScene.add_post(cam)
	_swap(n)
	# 산수화 구도: 높은 곳에서 강과 들, 조나라 진, 먼 산과 붉은 해를 함께
	var look_at_pt := Vector3(-10, 6, -90)
	cam.position = Vector3(30, 16, 18)
	cam.look_at(look_at_pt)
	var tw := n.create_tween().set_loops()
	tw.tween_property(cam, "position", Vector3(18, 15, 14), 30.0).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_method(func(_v: float) -> void: cam.look_at(look_at_pt), 0.0, 1.0, 30.0)
	tw.tween_property(cam, "position", Vector3(30, 16, 18), 30.0).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_method(func(_v: float) -> void: cam.look_at(look_at_pt), 0.0, 1.0, 30.0)


func show_title() -> void:
	_battle_ctx = {}
	Game.retold = {}
	Game.battle_setup = {}
	_backdrop()
	mode = "title"
	screens.show_title()
	Game.music("title", -6.5)


# ---------- 서장 ----------
const PROLOGUES := {"hanzhong": Prologue, "hanzhong_end": ProlToe, "xingyang": ProlXy, "xingyang_end": ProlEnd}          # _end = 이긴 판의 끝맺음
const TUNES := {"xingyang": "xingyang", "xingyang_end": "bigwind", "hanzhong_end": "xingyang", "march": "xingyang", "act3": "xingyang", "act3_all": "xingyang", "act3_wait": "xingyang"}          # 시나리오 → 지도의 곡(없으면 「천하」). 한중의 끝은 다음 시대의 곡을 먼저 듣는다


static func tune_of(id: String) -> String:
	return String(TUNES.get(id, "map"))



## 그 시대의 서장을 본 적이 있는지 적어 두는 설정의 이름(한중은 예전 이름 그대로)
static func seen_key(id: String) -> String:
	return "seen_prologue" if id == "hanzhong" else "seen_prologue_" + id


## 그림자극을 본 적이 있는가. 막과 막 사이의 것은 설정의 seen 묶음에 이름으로 적는다
static func seen_play(id: String) -> bool:
	return bool(Game.settings.seen.get(id, false)) if Between.PLAYS.has(id) else bool(Game.settings.get(seen_key(id), false))


static func mark_play(id: String) -> void:
	if Between.PLAYS.has(id):
		Game.settings.seen[id] = true
	else:
		Game.settings[seen_key(id)] = true
	Game.save_settings()


## 「새 이야기」: 처음 한 번은 서장을 보여 주고 지도로. 본 적이 있으면 바로 지도(처음 화면의 「서장 다시 보기」로 다시 볼 수 있음)
func _new_story(id: String) -> void:
	if not PROLOGUES.has(id) or seen_play(id):
		start_campaign(false, id)
		return
	show_prologue(func() -> void: start_campaign(false, id), 0, id)


## 천하: 어느 해에서 시작할 것인가
func show_eras() -> void:
	_battle_ctx = {}
	Game.battle_setup = {}
	if mode != "title":
		_backdrop()
	mode = "eras"
	screens.show_eras()
	Game.music("title", -6.5)


func show_prologue(then: Callable, from: int = 0, id: String = "hanzhong") -> void:
	mode = "prologue"
	screens.clear()
	map_ui = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var p: Node3D = Between.new(id) if Between.PLAYS.has(id) else PROLOGUES.get(id, Prologue).new()
	p.start_beat = from
	p.done.connect(func() -> void:
		mark_play(id)
		then.call(), CONNECT_ONE_SHOT)
	_swap(p)
	Game.music(tune_of(id), -13.0)


# ---------- 천하 지도 ----------
func start_campaign(cont: bool, id: String = "") -> void:
	if id == "":
		id = Lords.slot(SCENARIO, Game.arg_value("--lord", "han"))          # --lord 세력: 시험 · 사진에서 다른 임금으로
	var w: World = null
	if cont:
		w = World.load_slot(World.auto_slot(id))
	if Game.arg_value("--from-save", "") != "":          # 시험·사진: 이 저장 파일에서(--from-save res://tests/saves/이름.sav)
		w = World.load_file(Game.arg_value("--from-save", ""))
		Game.args.remove_at(Game.args.find("--from-save"))          # 처음 한 번만(이어지는 이야기는 새 판으로)
	if w == null:
		var sd := int(Game.arg_value("--seed", "0"))
		if sd == 0:
			sd = randi()
		var part := Lords.of_slot(id)          # 저장 자리의 이름 = 해와 임금(hanzhong · hanzhong_chu …)
		Saves.keep_auto(id)                    # 그 임금으로 하던 판이 있으면 「밀려난 판」으로 남긴다
		w = World.new_game(part[0], sd, part[1])
		Turn.start(w)
		var bag: Dictionary = Game.settings.bags.get(id, {})          # 앞 시대를 이긴 판의 보물(지도 화면의 기록 창이 적어 둠)
		if not bag.is_empty():
			Encounters.unpack(w, bag)
			w.say("앞 이야기에서 지니고 온 보물 — %s" % Encounters.pack_text(w, Encounters.pack(w)), "meet")
		w.save_month()
	Game.world = w
	show_map()


## 저장 목록에서 고른 판으로(지도의 메뉴 · 처음 화면). 그 판이 이제 「이어 하기」의 판이 된다
func open_save(w: World) -> void:
	_battle_ctx = {}
	Game.world = w
	if w.ended == "":
		w.save(World.auto_slot(w.slot_id()))
	show_map()
	map_ui.say_loaded()


## 지도 화면을 연다. ctx가 있으면 방금 끝난 싸움(result)을 넣고 이어 간다.
func show_map(ctx: Dictionary = {}, result: Dictionary = {}) -> void:
	mode = "map"
	screens.clear()
	Game.battle_setup = {}
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var layer := CanvasLayer.new()
	layer.layer = 5
	var m := MapScreen.new()
	m.setup(Game.world)
	layer.add_child(m)
	_swap(layer)
	map_ui = m
	m.direct_battle.connect(_on_direct_battle)
	m.to_title.connect(func() -> void: show_title())
	m.restart.connect(func() -> void: start_campaign(false, Game.world.slot_id()))
	# 진 판: 몇 달 전으로 되돌아가 그때의 땅과 사람 그대로 다시 한다
	m.back_to.connect(func(nw: World) -> void:
		Game.world = nw
		nw.save_month()
		show_map()
		map_ui.say_back())
	m.load_save.connect(open_save)
	# 이긴 판: 끝맺음 그림자극을 보여 준 뒤 지도로 돌아와 기록 창을 연다
	m.epilogue.connect(func(id: String) -> void: show_prologue(func() -> void: show_map(), 0, id))
	# 막과 막 사이: 그림자극을 보여 주고 지도로 돌아온다(본 적이 있으면 바로)
	m.interlude.connect(_on_interlude)
	# 이어지는 이야기: 하던 판이 있으면 이어 할지 먼저 묻는다
	m.to_next.connect(func(id: String) -> void:
		var kept := Eras.saved(id)
		if kept.is_empty():
			_new_story(id)
		else:
			show_eras()
			screens.ask_era(id, kept))
	m.to_album.connect(func() -> void:
		show_title()
		screens.show_album())
	# 끝맺음을 보고 돌아왔으면 그 곡을 그대로 이어 기록 창까지 간다
	var fin: bool = Game.world.ended != "" and Game.world.flags.get("epilogue", false)
	Game.music(tune_of(String(Game.world.scen.get("epilogue", ""))) if fin else tune_of(Game.world.scen_id), -6.5)
	if not ctx.is_empty():
		m.resume_battle(ctx, result)
		return
	var dlg := Game.arg_value("--map-dlg", "")
	if dlg != "":
		m.demo(dlg, Game.arg_value("--map-sel", ""))
	else:
		m.begin()
		var ps := Game.arg_value("--map-sel", "")
		if ps != "":
			m.quiet_select(ps)


## 막과 막 사이의 그림자극(src/story/between.gd). 예전 판에서 이미 본 것은 건너뛴다
func _on_interlude(id: String, setup: Dictionary, ctx: Dictionary) -> void:
	var then := func() -> void: show_map()
	if not setup.is_empty():
		then = func() -> void: _on_direct_battle(setup, ctx)
	if seen_play(id) or not Between.PLAYS.has(id):
		then.call_deferred()
		return
	show_prologue(then, 0, id)


func _on_direct_battle(setup: Dictionary, ctx: Dictionary) -> void:
	_battle_ctx = ctx
	Game.battle_setup = setup
	start_battle()


## 싸움이 끝나고 지도로. auto면 싸움을 맡긴다(멈춤 메뉴에서 그만둘 때).
func _back_to_map(auto: bool) -> void:
	var ctx := _battle_ctx
	_battle_ctx = {}
	if ctx.is_empty():
		show_title()
		return
	var r: Dictionary = {} if auto else Game.last_result
	var res := {}
	if not r.is_empty():
		res = {"win": r.get("win", false), "ally_left": r.get("ally_left", 0.5), "enemy_left": r.get("enemy_left", 0.5), "grade": r.get("grade", "")}
		for k in ["saved", "king", "duel", "opened", "spent"]:          # 팽성에서 데리고 나온 몫 · 지쳐 물러난 항우 · 일기토의 끝 · 성을 연 길
			if r.has(k):
				res[k] = r[k]
		# 이름난 싸움을 직접 이긴 것은 기록첩이 본다(판의 이름)
		var sp := String(Game.battle_setup.get("special", ""))
		if sp != "" and res.win and Game.world != null:
			Game.world.stats["sp_" + sp] = int(Game.world.stats.get("sp_" + sp, 0)) + 1
	show_map(ctx, res)


## 열전: 고른 영웅의 싸움으로. 한신은 정형(tale이 빈 것)이나 유수, 다른 영웅은 story.gd의 싸움
func _on_hero_chosen(id: String, tale: String) -> void:
	_battle_ctx = {}
	Game.battle_setup = {}
	if tale != "":
		Game.battle_setup = Story.cfg_of(tale)
	elif id != "hanxin":
		for k in Story.CFG:
			if String(Story.CFG[k].hero_id) == id:
				Game.battle_setup = Story.cfg_of(k)
	start_battle()


func show_select() -> void:
	Game.battle_setup = {}
	_backdrop()
	mode = "select"
	screens.show_select()


func start_battle() -> void:
	mode = "battle"
	screens.clear()
	var b := BattleScene.new()
	b.finished.connect(_on_battle_finished)
	_swap(b)
	Game.music(String(Game.battle_setup.get("music", "battle")), -11.0)      # 해하의 밤은 노래로 시작한다
	if bot != null:
		bot.battle = b


## 왕복 시험: 싸움 결과를 지도에 넣고, 땅 주인·병사 수가 결과와 맞는지 본다
func _trip_back(result: Dictionary) -> void:
	if _battle_ctx.get("kind", "") == "finale":
		_trip_finale(result)
		return
	if _battle_ctx.get("kind", "") == "defend":
		_trip_defend(result)
		return
	if _battle_ctx.get("kind", "") == "march":
		_trip_march(result)
		return
	var a: Dictionary = _battle_ctx.get("attack", {})
	var to: String = a.get("to", "")
	var w: World = Game.world
	var sent := int(a.get("troops", 0))
	print("[왕복] 싸움 끝: 이김 %s · 아군 남음 %.2f · 적 남음 %.2f · %d초" % [str(result.get("win", false)),
		float(result.get("ally_left", 0.0)), float(result.get("enemy_left", 0.0)), int(result.get("time", 0))])
	var hero := String(Game.battle_setup.get("hero_id", ""))
	if not w.chars.has(hero) or not (hero == a.get("leader", "") or hero in Array(a.get("lieuts", []))):
		hero = ""
	var merit := int(w.chars[hero].merit) if hero != "" else 0
	var wall0 := float(w.provs[to].wall)
	_back_to_map(false)
	var mine := w.is_mine(to)
	var left := int(w.provs[to].troops) if mine else -1
	var last: String = str(w.chronicle.back().get("text", "")) if not w.chronicle.is_empty() else ""
	print("[왕복] 지도로 돌아옴: %s 주인 %s · 그 땅 병사 %d(보낸 %d) · 연대기: %s" % [w.pname(to), w.fname(w.provs[to].owner), left, sent, last])
	var ok := mine == bool(result.get("win", false))
	if mine:
		ok = ok and absi(left - int(sent * clampf(float(result.get("ally_left", 0.5)), 0.0, 1.0))) <= 1
	if mine and hero != "":
		# 이긴 공 6 + 직접 싸운 공 4 + 전공의 공
		var feat: Dictionary = BattleCalc.FEATS.get(result.get("grade", ""), {})
		print("[왕복] 전공 「%s」 · %s의 공 %d → %d" % [result.get("grade", ""), w.cname(hero), merit, int(w.chars[hero].merit)])
		ok = ok and int(w.chars[hero].merit) - merit == 10 + int(feat.get("merit", 0))
	if mine and String(result.get("opened", "")) != "":
		# 성을 연 길에 따라 성벽이 덜 다친다(그 달에 태수가 고친 만큼은 더 높을 수 있다)
		var cost := float(BattleCalc.OPEN_COST[result.opened])
		print("[왕복] 성을 연 길 「%s」 · 성벽 %.0f → %.0f" % [result.opened, wall0, float(w.provs[to].wall)])
		ok = ok and float(w.provs[to].wall) >= maxf(0.0, wall0 - cost) - 0.01
	# 함께 떠난 부장은 하나도 빠짐없이 싸움터에 선다
	var went := ([a.get("leader", "")] + Array(a.get("lieuts", []))).filter(func(x): return x != "" and x != hero)
	var stood := Array(result.get("allies", [])).map(func(x): return x.id)
	print("[왕복] 함께 떠난 사람 %s · 싸움터에 선 사람 %s" % [str(went), str(stood)])
	ok = ok and (hero == "" or went.all(func(x): return x in stood))
	if result.has("duel"):
		var felled := String(result.duel.get("id", ""))
		var fate := String(result.duel.get("fate", ""))
		var now := String(w.chars[felled].status) if w.chars.has(felled) else ""
		print("[왕복] 일기토에서 꺾은 %s 「%s」 → %s" % [w.cname(felled) if now != "" else "적장", fate, now])
		ok = ok and (not mine or now == "" or fate != "caught" or now != "active" or w.chars[felled].faction == w.player)
	ok = ok and map_ui != null and is_instance_valid(map_ui)
	print("[왕복] %s" % ("통과" if ok else "어긋남"))
	Game.quit(0 if ok else 1)


## 왕복 시험(--trip --trial 사람): 찾아온 무장과 말 위에서 겨루고 돌아오면, 이긴 만큼 우리 사람이 된다
func _trip_trial(result: Dictionary) -> void:
	var w: World = Game.world
	var cid := String(_battle_ctx.cid)
	var by := String(_battle_ctx.by)
	var win := bool(result.get("win", false))
	var merit := int(w.chars[by].merit)
	print("[왕복] 겨루기 끝: %s 對 %s · 이김 %s · %d초" % [w.cname(by), w.cname(cid), str(win), int(result.get("time", 0))])
	_back_to_map(false)
	for i in 10:
		await get_tree().process_frame
	var c: Dictionary = w.chars[cid]
	print("[왕복] 지도로 돌아옴: %s %s(%s) · 공 %d → %d · 연대기: %s" % [w.cname(cid), c.status, w.fname(c.faction) if c.faction != "" else "-", merit, int(w.chars[by].merit), str(w.chronicle.back().get("text", ""))])
	var ok: bool = (c.status == "active" and c.faction == w.player) == win and map_ui != null and is_instance_valid(map_ui)
	ok = ok and int(w.chars[by].merit) == merit + (Contest.MERIT if win else 0) and (win or int(c.get("back", 0)) == w.now() + Guests.AGAIN and int(c.get("tries", 0)) == 1)
	print("[왕복] %s" % ("통과" if ok else "어긋남"))
	Game.quit(0 if ok else 1)


## 왕복 시험(지키는 이름난 싸움): 이겼으면 우리 땅, 졌으면 빼앗긴 땅
func _trip_defend(result: Dictionary) -> void:
	var w: World = Game.world
	var to: String = w.incoming[int(_battle_ctx.get("i", 0))].to
	var win := bool(result.get("win", false))
	print("[왕복] 싸움 끝: 이김 %s · 아군 남음 %.2f · 적 남음 %.2f · %d초 · 등급 %s" % [str(win), float(result.get("ally_left", 0.0)), float(result.get("enemy_left", 0.0)), int(result.get("time", 0)), result.get("grade", "")])
	_back_to_map(false)
	for i in 10:
		await get_tree().process_frame
	var ok: bool = w.is_mine(to) == win and map_ui != null
	print("[왕복] 지도로 돌아옴: %s 주인 %s · 병사 %d" % [w.pname(to), w.fname(w.provs[to].owner), int(w.provs[to].troops)])
	print("[왕복] %s" % ("통과" if ok else "어긋남"))
	Game.quit(0 if ok else 1)


## 왕복 시험(동벌초): 팽성에서 데리고 나온 만큼이 그대로 형양에 서고, 판은 끊기지 않고 3막이 된다
func _trip_march(result: Dictionary) -> void:
	var w: World = Game.world
	var h := Acts.host(w)
	var before := w.troops_of(w.player)
	var start := w.start_id
	var lands := w.provs_of(w.player).size()
	var when := w.now()
	print("[왕복] 팽성 끝: 이김 %s · %d초 · 등급 %s · 데리고 나온 몫 %.2f" % [str(result.get("win", false)), int(result.get("time", 0)), result.get("grade", ""), float(result.get("saved", -1.0))])
	_back_to_map(false)
	for i in 30:
		await get_tree().process_frame
	var back := roundi(float(w.stats.get("pengcheng", 0)))
	print("[왕복] 지도로 돌아옴: %s · %d막 「%s」 · 땅 %d → %d · 군사 %d → %d(떠난 %d) · 형양 병사 %d · 패왕 %d · 목표 「%s」 · 창 %s" % [w.date_text(), w.act, Acts.name_of(w), lands, w.provs_of(w.player).size(),
		before, w.troops_of(w.player), int(h.n), int(w.provs.xingyang.troops), int(w.chu_army.get("troops", 0)), w.word("goal"), str(map_ui != null and map_ui._dlg != null)])
	var ok := w.act == 3 and w.start_id == start and w.scen_id == "xingyang" and w.now() == when and w.is_mine("xingyang") and w.flags.has("marched") and not w.chu_army.is_empty()
	ok = ok and back == roundi(clampf(float(result.get("saved", -1.0)), 0.15, 0.8) * 100.0) and map_ui != null and is_instance_valid(map_ui)
	# 다시 읽어도 같은 판인가
	var d: Dictionary = JSON.parse_string(JSON.stringify(w.to_dict()))
	var w2 := World.from_dict(d)
	ok = ok and w2 != null and w2.act == 3 and w2.start_id == start and w2.now() == when and w2.troops_of(w2.player) == w.troops_of(w.player)
	print("[왕복] %s" % ("통과" if ok else "어긋남"))
	Game.quit(0 if ok else 1)


## 왕복 시험(해하): 이겼으면 판이 끝나고, 졌으면 우리 땅의 병사가 줄고 패왕이 남는다
func _trip_finale(result: Dictionary) -> void:
	var f: Dictionary = _battle_ctx.finale
	var w: World = Game.world
	var win := bool(result.get("win", false))
	var before := {}
	for x in f.from:
		before[x[0]] = int(w.provs[x[0]].troops)
	print("[왕복] 해하 끝: %s 이김 %s · 아군 남음 %.2f · 적 남음 %.2f · %d초 · 등급 %s" % [String(Game.battle_setup.get("hero", "")), str(win),
		float(result.get("ally_left", 0.0)), float(result.get("enemy_left", 0.0)), int(result.get("time", 0)), result.get("grade", "")])
	_back_to_map(false)
	for i in 30:
		await get_tree().process_frame
	# 이긴 판이면 소식 한 장을 넘긴 뒤 끝맺음 그림자극이 흐르고, 기록 창이 열린다
	for i in 6:
		if w.ended == "" or mode == "prologue" or map_ui == null or map_ui._dlg == null:
			break
		for bt in map_ui._dlg.find_children("*", "Button", true, false):
			if bt.is_visible_in_tree() and not bt.disabled:
				print("[왕복] 창의 단추 「%s」" % bt.text)
				bt.pressed.emit()
				break
		for k in 40:
			await get_tree().process_frame
	var shown := mode == "prologue"
	var fr := 0
	while mode == "prologue" and fr < 9000:
		await get_tree().process_frame
		fr += 1
	for i in 30:
		await get_tree().process_frame
	if shown:
		print("[왕복] 끝맺음: %.0f초 흐른 뒤 기록 창 %s" % [fr / 60.0, "열림" if map_ui != null and map_ui._dlg != null else "안 열림"])
	var ok := map_ui != null and is_instance_valid(map_ui) and shown == win and (not win or map_ui._dlg != null)
	ok = ok and bool(w.flags.get("gaixia_won", false)) == win and bool(w.flags.get("gaixia_failed", false)) == not win
	ok = ok and (w.ended == "victory") == win
	for x in f.from:
		var lost: int = before[x[0]] - int(w.provs[x[0]].troops)
		ok = ok and lost >= 0 and lost <= int(x[1]) + 1
	print("[왕복] 지도로 돌아옴: 끝 「%s」 · 패왕의 군사 %d · 연대기: %s" % [w.ended, int(w.chu_army.get("troops", 0)), str(w.chronicle.back().get("text", "")) if not w.chronicle.is_empty() else ""])
	print("[왕복] %s" % ("통과" if ok else "어긋남"))
	Game.quit(0 if ok else 1)


## 시험(--again N): 결과 화면을 띄우고 '다시 하기'로 N번 더 싸운다(사이에 멈춤도 한 번)
func _play_again(result: Dictionary) -> void:
	_again -= 1
	print("[다시] 첫 판 이김 %s · %d초 · 처치 %d → 다시 하기" % [str(result.get("win", false)), int(result.get("time", 0)), int(result.get("kills", 0))])
	screens.show_results(result)
	for i in 40:
		await get_tree().process_frame
	bot.queue_free()
	bot = Autotest.new()
	bot.main = self
	add_child(bot)
	screens.retry.emit()
	for i in 60:
		await get_tree().process_frame
	_set_paused(true)
	for i in 20:
		await get_tree().process_frame
	_set_paused(false)


func _on_battle_finished(result: Dictionary) -> void:
	Game.last_result = result
	if result.get("trial", false):          # 찾아온 무장과 겨루고 돌아왔다: 결과 화면 없이 지도로
		if bot != null and Game.has_arg("--trip"):
			_trip_trial(result)
		else:
			_back_to_map(false)
		return
	if bot != null:
		if Game.has_arg("--trip") and not _battle_ctx.is_empty():
			_trip_back(result)
			return
		if _again > 0:
			_play_again(result)
			return
		bot.on_finished(result)
		return
	if not _battle_ctx.is_empty():
		mode = "results"
		result["campaign"] = true
		result["cfg"] = Game.battle_setup
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		Game.music("victory" if result.get("win", false) else tune_of(Game.world.scen_id if Game.world != null else ""), -9.5, not result.get("win", false))
		screens.show_results(result)
		return
	mode = "results"
	if String(Game.battle_setup.get("story", "")) != "":
		# 열전의 싸움: 지도로 돌아가지 않고 다시 하기·영웅 고르기로
		result["campaign"] = true
		result["story"] = true
		result["cfg"] = Game.battle_setup
		if result.get("win", false):
			result["prev_tale"] = Game.submit_tale(String(Game.battle_setup.get("story", "")), int(result.get("difficulty", 1)), int(result.get("score", 0)), String(result.get("grade", "병")))
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		var tune := String(Game.battle_setup.get("win_music", "victory"))
		Game.music(tune if result.get("win", false) else "title", -9.5, tune != "victory" and result.get("win", false))
		screens.show_results(result)
		return
	if result.get("win", false):
		result["prev_best"] = Game.submit_score(int(result.get("score", 0)), int(result.get("difficulty", 1)))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Game.music("victory" if result.get("win", false) else "title", -9.5, false)
	screens.show_results(result)


func _unhandled_input(event: InputEvent) -> void:
	if mode == "battle" and event.is_action_pressed("pause"):
		_set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()
	elif mode == "select" and screens.in_battles and event.is_action_pressed("ui_cancel"):
		screens.show_select()
	elif mode == "eras" and event.is_action_pressed("ui_cancel"):
		if screens.in_battles:
			screens.show_eras()
		else:
			show_title()
	elif (mode == "select" or mode == "title" and screens.in_settings) and event.is_action_pressed("ui_cancel"):
		show_title()


func _set_paused(on: bool) -> void:
	if mode != "battle":
		return
	get_tree().paused = on
	if on:
		Engine.time_scale = 1.0
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		screens.show_pause(not _battle_ctx.is_empty() or Game.has_arg("--campaign"), current is BattleScene and current.war != null)
	else:
		screens.clear()
		if not Game.has_arg("--autotest"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## at: 몇 번째 그림을 찍을지. "20,34,50"처럼 여럿이면 이름 뒤에 번호를 붙여 한 번에 찍는다
func _shot_later(path: String, at: String) -> void:
	var list := at.split(",")
	var n := 0
	if Game.has_arg("--no3d"):              # 지도의 입체 그림도(작은 화면) 멈춘다: 창만 볼 때 스무 배 빠르다
		await get_tree().process_frame
		for sv in get_tree().root.find_children("*", "SubViewport", true, false):
			sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for q in list:
		while n < int(q):
			# 찍기 직전까지는 입체를 그리지 않고 셈만 흘려 보낸다(그림 한 장에 몇 초씩 걸리는 곳에서 빨리 찍으려고)
			get_viewport().disable_3d = n < int(q) - 4 or Game.has_arg("--no3d")
			RenderingServer.render_loop_enabled = n >= int(q) - 5
			await get_tree().process_frame
			n += 1
		get_viewport().disable_3d = Game.has_arg("--no3d")
		RenderingServer.render_loop_enabled = true
		if Game.has_arg("--bare"):              # 화면 글씨를 뺀 그림만
			for cl in get_tree().root.find_children("*", "CanvasLayer", true, false):
				cl.visible = false
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(path if list.size() == 1 else path.get_basename() + "_" + q + ".png")
	# 그리는 양(실제 화면 속도는 여기서 못 재므로 이것으로 어림한다)
	print("그리기: 물체 %d · 부름 %d · 삼각형 %d · 그림 기억 %dMB" % [
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
	print("사진 저장: ", path)
	Game.quit(0)
