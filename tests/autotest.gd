extends Node
## 자동 시험 봇: 한신을 조작해 핵심 전장 5분을 끝까지 한다.
## 실행: godot --headless --path . --fixed-fps 60 -- --autotest [--seed N] [--shots 폴더]
## 승리하면 종료 코드 0, 지거나 시간이 넘으면 1. 단계마다 기록을 찍는다.
## 지도 싸움(부대 싸움)의 지휘: --bot plan(기본. 몇 초마다 부대에 명령하고 적의 작전을 받아친다) · solo(명령 없이 혼자 벤다) · hint(solo처럼 싸우며 화면이 짚어 주는 틈만 버튼으로 친다) · idle(한신은 막고 서 있기만).

const LIMIT := 600.0

var _raid: Array = []          # 열전: 다투는 자리로 보낸 부대
var _part := -1                        # 열전 싸움의 지금 마디
var _rear: Array = []          # 열전: 뒤에 남겨 적장을 붙든 부대
var main: Node
var battle = null
var t := 0.0
var _press_cd := 0.0
var _plan: Array = []
var _last_phase := ""
var _last_lesson := ""
var _phase_log := {}
var _shots_dir := ""
var _seen_ev := {}
var _awake := false
var _duo_n := 0
var _duo_t := -1.0
var _rescue_n := 0
var _rescue_t := -1.0
var _shot_marks := {}
var _ult_used := 0
var _parry_try := 0
var _decisions := {}
var _dodged := {}
var _serial := 0
var _last_pat_t := 99.0
const Army = preload("res://src/battle/army.gd")
const SiegeBot = preload("res://tests/siege_bot.gd")
var _style := "plan"
var _cmd_cd := 1.0
var _seen_plan := ""
var _council_t := 0.0
var _hooked := false
var _resting := false
var _alone_sec := 0.0
var _rush_cd := 7.0
var _men_was := []
var _still_n := 0
var _plan_log := {}
var _cav_was := {}
var _cav_t := {}
var _first_eng := {}
var _line := {}                # 부대 번호 → 작전 회의에서 선 자리
var _pulled := {}              # 부대 번호 → 뒤로 뺀 때
var _log_cd := 10.0


## 부장이 새 공격을 시작할 때마다 번호가 하나씩 늘어난다
func _attack_serial(o) -> int:
	if o.t < _last_pat_t:
		_serial += 1
	_last_pat_t = o.t
	return _serial


func _ready() -> void:
	process_physics_priority = -100
	var sd := Game.arg_value("--seed", "")
	if sd != "":
		seed(int(sd))
	_style = Game.arg_value("--bot", "plan")
	_shots_dir = Game.arg_value("--shots", "")
	if _shots_dir != "":
		DirAccess.make_dir_recursive_absolute(_shots_dir)
	print("[봇] 시작")


var _king_said := ""


func note(s: String) -> void:
	print("[봇 %6.1f초] %s" % [t, s])


func _physics_process(delta: float) -> void:
	t += delta
	if t > LIMIT:
		note("실패: 시간 초과 (단계 %s)" % (battle.phase if battle != null else "?"))
		Game.quit(1)
		set_physics_process(false)
		return
	if battle == null or not is_instance_valid(battle):
		return
	var h = battle.hero
	if _shots_dir != "" and (Game.has_arg("--duel-only") or Game.has_arg("--siege-shots")):
		if _taking:
			return
		RenderingServer.render_loop_enabled = false          # 사진 사이의 그림은 건너뛴다(_duel이 찍을 때만 켠다)
		get_viewport().disable_3d = true
		if Game.has_arg("--siege-shots"):
			_siege_shots()
	if battle.duel != null and (battle.duel.on or not battle.duel.ask.is_empty()):
		_duel(h, delta)
		return
	if _duel_on:
		_duel_on = false
		var far := 0.0
		for g in battle.duel.log.gaps:
			far = maxf(far, g[1])
		note("일기토 끝: %s · %d합 · %.1f초 · 부딪친 날 %d번 · 고리 %s · 꾀 %d번 · 칼이 닿은 거리 %.1fm까지%s · 전세 %d · 체력 %d · 마당 %s" % ["이김" if battle.duel.win else "짐", battle.duel.bout.n, battle.duel.log.sec, battle.duel.log.clangs, "/".join(battle.duel.log.cues), battle.duel.log.tricks, far, "" if far < 3.0 else "(멀다)", int(battle.war.army.tide), int(h.hp), " ".join(battle.duel.log.beats)])
		if Game.has_arg("--duel-log"):
			print(battle.duel.log.gaps)
			print(battle.duel.log.times)
		if Game.has_arg("--duel-only"):
			Game.quit(0)
			set_physics_process(false)
			return
	if battle.phase != _last_phase:
		_last_phase = battle.phase
		_phase_log[_last_phase] = t
		note("단계 → %s · 처치 %d · 체력 %d · 한군 %d · 조군 %d" % [_last_phase, h.kills, int(h.hp), battle.crowd.alive_count(0), battle.crowd.alive_count(1)])
	if battle.war != null and String(battle.war.lesson.get("id", "")) != _last_lesson:
		_last_lesson = String(battle.war.lesson.get("id", ""))
		if _last_lesson != "":
			note("귀띔 「%s」 %s" % [_last_lesson, battle.war.lesson.text])
	if battle.war != null and battle.war.king != null:
		var kg = battle.war.king
		var ks := "나옴" if kg.came and kg.reeled == 0 and not kg.gone else ("물러남" if kg.gone else ("비틀거림 %d번" % kg.reeled if kg.came else ""))
		if ks != _king_said:
			_king_said = ks
			note("패왕: %s · 짓밟힌 우리 병사 %d · 체력 %d · 단계 %s" % [ks, int(battle.crowd.kill_log[0].get("항우", 0)), int(h.hp), battle.phase])
	_shots()
	var press := []
	var hold := []
	var move := Vector2.ZERO
	_press_cd = maxf(0.0, _press_cd - delta)
	if battle.war != null:
		_general(h, delta)
		if Game.has_arg("--fast"):
			battle.crowd.quick = true      # 난이도를 맞출 때: 병사 그림은 건너뛰고 셈만
	match battle.phase:
		"signal_ready":
			press.append("interact")
		"hold", "chase":
			var r := _fight(h, delta) if _style != "idle" or battle.phase == "chase" else [Vector2.ZERO, [], ["guard"]]
			if _style == "mash" and battle.phase == "hold":
				r = _mash(h, delta)
			move = r[0]
			press = r[1]
			hold = r[2]
	h.bot = {"move": move, "press": press, "hold": hold}
	if battle.war != null and _style != "idle":
		_tale_key(delta)


# ---------- 일기토 ----------
## --duel-bot read: 숨을 보고 방향을 바꾸고 꾀를 부린다(--duel-skill 만큼 제때) · mash: 아무것도 누르지 않는다 · ally: 첫 동료를 내보낸다 · refuse: 받지 않는다
var _duel_on := false
var _duel_n := -1                      # 마지막으로 마음을 정한 합(한 합에 한 번: 화면이 흐르는 때와 상관없이 같은 판이 되게)
var _duel_rng := RandomNumberGenerator.new()
var _taking := false


## 싸움을 멈추고 한 장 찍는다(사진 사이에는 입체 그림을 그리지 않아 빨리 흐른다)
func _snap(w: String) -> void:
	_taking = true
	battle.crowd.quick = false
	battle.crowd._write_buffers()
	battle.process_mode = Node.PROCESS_MODE_DISABLED
	RenderingServer.render_loop_enabled = true
	get_viewport().disable_3d = false
	for _f in 3:
		await RenderingServer.frame_post_draw
	await _take(w)
	battle.process_mode = Node.PROCESS_MODE_INHERIT
	_taking = false
	battle.crowd.quick = true


## 공성 사진(--siege-shots, --shots-n 장을 찍으면 끝)
func _siege_shots() -> void:
	var sg = battle.war.siege if battle.war != null else null
	if sg == null or _taking:
		return
	var at: Dictionary = _siege_bot().shots(sg, battle)
	var only := Game.arg_value("--shots-of", "")          # 이 이름들만(쉼표로)
	for w in at:
		if at[w] and not _shot_marks.has(w) and (only == "" or w in only.split(",")):
			_shot_marks[w] = true
			await _snap(w)
			if _shot_marks.size() >= int(Game.arg_value("--shots-n", "3")):
				Game.quit(0)
			return

func _duel(h, _delta: float) -> void:
	var d = battle.duel
	var how := Game.arg_value("--duel-bot", "read")
	var press := []
	if _shots_dir != "":
		var u := float(d.mv.get("t", 0.0))
		var m := String(d.mv.get("name", "")) if d.step == "fight" else ""
		var hit := float(d.mv.get("hit", 0.0))
		var plan: Array = d._blow.get("plan", [])
		var at := {"d0_ask": not d.on and d.ask.get("t", 0.0) > 0.5, "d1_ring": d.step == "ring" and d.t > 1.5, "d1_shout": d.step == "ring" and d.t > d.SPLIT + 0.75, "d2_pass": m == "pass" and u > hit, "d2_past": m == "pass" and u > hit + 0.42,
			"d3_run": m == "run" and d.mv.set and u > float(d.mv.blows[mini(1, d.mv.blows.size() - 1)]), "d4_trade": m == "whirl" and plan.any(func(s): return s.hit and not s.get("last", false)) and d._blow.left > 0.2, "d4_whirl": m == "whirl" and int(d.mv.i) > 1 and d._blow.is_empty(),
			"da_cry": m == "art" and u > 0.5, "da_cry2": m == "art" and u > 1.2, "da_rush": d.mv.has("art") and m == "pass" and u > hit - 0.5, "da_hit": d.mv.has("art") and m == "pass" and u > hit + 0.12, "d5_trick": m in ["bow", "horse", "taunt", "lure"] and u > 2.2, "d7_lock": m == "lock" and not d.sync.is_empty() and float(d.sync.t) > 0.62, "d7_locked": m == "lock" and u > 1.75, "d7_proxy": d.proxy != null and d.step == "fight" and d.t > 2.0,
			"d8_eyes": d.on and d.show != null and d.show.brink > 1.1, "d9_c1": m == "cross" and u > hit * 0.18, "d9_c2": m == "cross" and u > hit * 0.47, "d9_c3": m == "cross" and u > hit - 0.14, "d9_sil": d.on and d._sil > 0.0 and d._sil < 0.45 and m == "cross", "d9_drop": d.on and (d.sad[0]._flung + d.sad[1]._flung).size() > 0,
			"dz_fall": d.step == "last" and d.t > 0.45, "dz_last": d.step == "last" and d.t > 2.4}
		var only := Game.arg_value("--shots-of", "")          # 이 이름들만(쉼표로), 다 찍으면 끝
		for w in at:
			if at[w] and not _shot_marks.has(w) and (only == "" or w in only.split(",")):
				_shot_marks[w] = true
				await _snap(w)
				if only != "" and _shot_marks.size() >= only.split(",").size():
					Game.quit(0)
				return
	if not d.on:
		if d.ask.t > 0.8:
			if how == "refuse":
				pass
			elif how == "ally":
				press = ["ally_1"]
			else:
				press = ["lock"]
		h.bot = {"move": Vector2.ZERO, "press": press, "hold": []}
		return
	if not _duel_on:
		_duel_on = true
		_duel_n = -1
		_duel_rng.seed = int(Game.arg_value("--seed", "1"))
		note("일기토: %s 대 %s(%s) · 이길 몫 %d%%" % [d.our_name(), d.foe_name(), battle.foe_id, roundi(100.0 * d.bout.chance())])
	if h.bot == null:
		return
	var tl: Dictionary = d.tell()
	if not tl.is_empty() and tl.sync < 8.0:
		# 고리가 겹칠 때 누른다: --duel-sync perfect(기본, 봇의 솜씨만큼) · none
		if how != "mash" and tl.sync <= 0.02 and Game.arg_value("--duel-sync", "perfect") == "perfect" and _duel_rng.randf() < float(Game.arg_value("--duel-skill", "0.8")):
			press = ["light"]
	elif not tl.is_empty() and how != "mash" and tl.art and Game.arg_value("--duel-art", "yes") == "yes":
		press = ["ultimate"]
	elif not tl.is_empty() and how != "mash" and d.bout.n != _duel_n:
		_duel_n = d.bout.n
		if _duel_rng.randf() < float(Game.arg_value("--duel-skill", "0.8")):
			# 숨이 차면 막고, 고르면 몰아친다. 틈이 보이면 꾀를 부린다
			var want := int(tl.ours)
			if tl.breath < 0.30:
				want = 1
			elif tl.breath > 0.75 or tl.their_breath < 0.42 and tl.breath > 0.45:
				want = 0
			if want != int(tl.ours):
				press = [["light", "guard"][want]]
			elif tl.left > 0 and tl.wish == "" and d.bout.n >= 2 and _duel_rng.randf() < 0.45:
				press = ["heavy"]
	h.bot = {"move": Vector2.ZERO, "press": press, "hold": []}


# ---------- 지휘(부대 싸움) ----------
## 작전 회의는 추천대로 시작하고, 싸우는 동안 몇 초마다 명령을 한두 개 내린다(사람이 할 만한 만큼만).
func _general(h, delta: float) -> void:
	var war = battle.war
	if battle.phase == "council":
		_council_t += delta
		if _council_t > (0.8 if not Game.has_arg("--siege-shots") else 3.0) and war.view.on:
			var f := Game.arg_value("--form", "")
			if f != "":
				war.set_form(f)
			war.grand.pick(Game.arg_value("--grand", ""))
			note("작전 회의: %s(적 %s, %s) · 비책 %s · 대계 「%s」 · 적장 %s" % [war.form, war.foe_form, war.form_note, war.plot, war.grand.id, war.temper])
			war.view.close()
		return
	if battle.phase == "chase" and battle.officer != null and war.siege != null:
		_log_cd -= delta
		if _log_cd <= 0.0:
			_log_cd = 15.0
			var hp0: Vector2 = battle.hero.pos2()
			var op0: Vector2 = battle.officer.pos2()
			note("추격: 나 (%.0f, %.0f) 층 %d %s · 적장 (%.0f, %.0f) 층 %d 체력 %d · 문 %s" % [hp0.x, hp0.y, battle.Battlefield.Bulwark.zone(hp0), battle.hero.state, op0.x, op0.y, battle.Battlefield.Bulwark.zone(op0), int(battle.officer.hp), war.siege.opened])
	if battle.phase != "hold":
		return
	var a = war.army
	_big_plan(war)
	_log_cd -= delta
	_alone_sec += delta * war.alone
	if _log_cd <= 0.0:
		_log_cd = float(Game.arg_value("--log-sec", "15"))
		var men := [0, 0]
		for u in a.units:
			men[u.team] += u.men if not u.broken else 0
		note("전세 %d · 병사 %d:%d · 무너진 부대 %s · 체력 %d · 처치 %d" % [int(a.tide), men[0], men[1], str(a.log.broken), int(h.hp), h.kills])
		if battle.story != null:
			note("  %s · 타고난 것 %.2f" % [battle.story.bot_note(), war.gift.k])
		if Game.has_arg("--log-units"):
			note("  영웅 (%d,%d) %s · 체력 %d · 처치 %d · 에워쌈 %d · 투지 %d" % [int(h.pos2().x), int(h.pos2().y), h.state, int(h.hp), int(h.kills), int(h.crowded), int(h.grit)])
			for team in 2:
				note("  %s " % ["우리", "적"][team] + " | ".join(a.units.filter(func(u): return u.team == team and not u.broken).map(func(u): return "%s %d 사%d 맞%.1f 명%d (%d,%d)" % [u.name, u.men, int(u.morale), u.engaged, u.order, int(u.pos.x), int(u.pos.y)])))
		# 한참 아무 일도 없으면 부대마다 어디서 무엇을 하는지 적는다
		if men == _men_was:
			_still_n += 1
			if _still_n in [2, 6]:
				for u in a.units:
					if u.men > 0 and not u.broken:
						note("  멈춤: %s %s %d명 · 명령 %d(%s) · 자리 %.0f,%.0f → %.0f,%.0f · 맞붙음 %.2f" % [["우리", "적"][u.team], u.name, u.men, u.order, u.by, u.pos.x, u.pos.y, u.goal.x, u.goal.y, u.engaged])
				note("  멈춤: 한신 %.0f,%.0f · 전선 %.0f · 작전까지 %.1f" % [h.pos2().x, h.pos2().y, war.mind.line_z, war.mind.next_t])
		else:
			_still_n = 0
		_men_was = men
	if war.log_rally.size() > _rally_n:
		note("돌아온 병사: %d명" % war.log_rally[_rally_n][1])
		_rally_n += 1
	if not _hooked:
		_hooked = true
		a.unit_broken.connect(func(u):
			note("무너짐: %s %s · 남은 %d/%d · 사기 %d · 처음 맞붙은 지 %.0f초" % [["우리", "적"][u.team], u.name, u.men, u.men0, int(u.morale), t - float(_first_eng.get(u.id, t))]))
	var pl: Dictionary = war.mind.plan
	if pl.is_empty() != _plan_log.is_empty() or (not pl.is_empty() and pl.id != _plan_log.id):
		if not _plan_log.is_empty():
			note("적 작전 끝: %s · 나선 부대 %s · 노린 부대 %s" % [_plan_log.id, _men(_plan_log.units), _men([_plan_log.target] if _plan_log.target != null else [])])
		_plan_log = {} if pl.is_empty() else {"id": pl.id, "units": pl.units.duplicate(), "target": pl.get("target")}
		if not pl.is_empty():
			note("적 작전 시작: %s · 나선 부대 %s · 노린 부대 %s" % [pl.id, _men(pl.units), _men([pl.target] if pl.get("target") != null else [])])
	for u in a.units:
		if u.engaged > 0.1 and not _first_eng.has(u.id):
			_first_eng[u.id] = t
		# --log-cav: 기병이 한꺼번에 줄면 어디서 무엇에 당했는지 적는다
		if u.kind == Army.CAV and Game.has_arg("--log-cav"):
			if not _cav_was.has(u.id):
				_cav_was[u.id] = u.men
			if u.team == 0 and fmod(t, 1.0) + delta >= 1.0:
				note("  말 자리: %d명 %.0f,%.0f %s 돌아갈 곳 %s · 과녁 %s · 적 보병 %s" % [u.men, u.pos.x, u.pos.y, u.ride, str(u.via), "" if u.target == null else "%.0f,%.0f" % [u.target.pos.x, u.target.pos.y],
					"  ".join(a.alive_units(1).filter(func(v): return v.kind == Army.INF).map(func(v): return "%.0f,%.0f" % [v.pos.x, v.pos.y]))])
			var was: int = _cav_was[u.id]
			if was - u.men >= 3:
				note("  말이 쓰러짐: %s %s %d → %d · 명령 %d %s · 자리 %.0f,%.0f · 마지막 까닭 %s · 과녁 %s" % [["우리", "적"][u.team], u.name, was, u.men, u.order, u.ride, u.pos.x, u.pos.y, battle.crowd.killer, _men([u.target] if u.target != null else [])])
			if was != u.men and (was - u.men >= 3 or t - float(_cav_t.get(u.id, 0.0)) > 1.0):
				_cav_was[u.id] = u.men
				_cav_t[u.id] = t
	# 책사의 꾀: 쓰인 것마다 적고, 적의 꾀에 걸린 부대는 사람처럼 조금 뒤에 바로잡는다
	var wn := int(war.stats.get("wits", 0))
	if wn != _wit_n:
		_wit_n = wn
		note("꾀: %s" % " / ".join(battle.allies.filter(func(x): return x.wise).map(func(x): return "%s %s(없앤 적 %d)" % [x.title, war.wits.deeds_text(x), int(war.wits.undone.get(x.cid, 0))])))
	if Game.has_arg("--link") and battle._ally_at > _link_at:      # 협공 보기: 동료를 부를 때마다 기세를 채워 필살기를 잇게 한다
		_link_at = battle._ally_at
		battle.hero.momentum = 100.0
	var dn: int = int(battle.hit_stats.get("duo", 0)) + war.wits.pressed * 100
	if dn != _duo_was:
		_duo_was = dn
		note("협공 %d번 %s · 쓰러뜨림 %d · 꾀에 걸린 부대 %d · 적 부대 사기 %s" % [dn % 100, str(battle.pair.seen), battle.pair.felled, war.wits.pressed, " ".join(war.army.alive_units(1).map(func(u): return "%s %d" % [u.name, u.morale]))])
	for k in war.wits.tricked:
		if not k.has("noted"):
			k["noted"] = true
			note("적의 꾀에 걸림: %s · %s" % [k.u.name, k.kind])
		if _style in ["plan", "hint"] and float(war.wits.FOE_SEC[k.kind]) - float(k.t) > 1.8:
			a.order(k.u, Army.HOLD, k.u.pos)
	if _siege_bot().mine(war):
		_sb.command(war, delta)
		return
	if _style == "hint" and not battle.war.chance.is_empty() and float(battle.war.chance.t) > 1.0:
		battle.war.take_chance()
	if _style in ["solo", "idle", "hint"]:
		return
	if _style == "rush":           # 무턱대고 모두 들이친다(적의 덫에 걸리는 사람)
		_rush_cd -= delta
		if _rush_cd <= 0.0 and battle.phase == "hold" and not (war.grand.foe and (war.grand.warn_t >= 0.0 or war.grand.stage in [war.grand.SURGE, war.grand.AFTER])):
			_rush_cd = 9.0
			a.order_all(0, Army.CHARGE, "player")
		return
	_cmd_cd -= delta
	if _cmd_cd > 0.0:
		return
	_cmd_cd = float(Game.arg_value("--cmd-sec", "6"))      # 사람은 몇 초에 한 번쯤 명령한다
	var ours: Array = a.alive_units(0).filter(func(u): return not u.tied)
	var foes: Array = a.alive_units(1)
	if ours.is_empty() or foes.is_empty():
		return
	# 열전의 싸움은 마디가 바뀌면 자리도 새로 잡는다: 옛 줄로 돌려보내지 않는다
	var part: int = battle.story.stage if battle.story != null and "stage" in battle.story else 0
	if part != _part:
		_part = part
		_line.clear()
		_raid.clear()
	for u in ours:
		if not _line.has(u.id):
			_line[u.id] = u.goal
	var left := 2
	var goal: Dictionary = battle.story.bot_goal() if battle.story != null else {}
	if goal.get("go", false):
		_rearguard(h)
		return
	if goal.get("run", false):
		return                  # 꾀어내는 동안에는 물러난 부대를 다시 강바닥으로 보내지 않는다
	if not goal.is_empty() and _style == "plan":
		left -= _take_spot(ours)
	# 적의 작전을 받아친다
	var p: Dictionary = war.mind.plan
	var pid: String = "" if p.is_empty() else "%s%d" % [p.id, int(war.mind.time - float(p.t))]
	if pid != "" and pid != _seen_plan:
		_seen_plan = pid
		match String(p.id):
			"flank":
				# 그쪽에 가까운 보병을 길목에 세운다
				var spot: Vector2 = p.target.pos + (p.via[1] - p.target.pos).limit_length(13.0)
				var g = _pick(ours, spot, [Army.INF])
				if g != null:
					a.order(g, Army.MOVE, spot)
					left -= 1
			"assault":
				for u in ours:
					if u.kind == Army.INF:
						a.order(u, Army.HOLD)
				left -= 1
			"hill":
				var c = _pick(ours, a.hill, [Army.CAV, Army.INF])
				if c != null:
					a.order(c, Army.ATTACK, Vector2.INF, p.units[0])
					left -= 1
			"feint":
				for u in ours:
					if u.target == p.bait:
						a.order(u, Army.HOLD)
				left -= 1
	left -= _by_form(ours, foes)
	# 비책: 적 보병 둘이 맞붙었을 때, 또는 밀릴 때
	var locked: Array = foes.filter(func(u): return u.kind == Army.INF and u.engaged > 0.15)
	var tale: bool = battle.story != null and battle.story.grand_plan() != ""      # 그 싸움의 단추는 _tale_key가 누른다
	if not tale and war.plot_ready() and (locked.size() >= 2 or a.tide < -15.0) and battle.phase_t > 14.0:
		war.use_plot()
		left -= 1
	# 지친 부대는 무너지기 전에 뒤로 뺀다(부대가 무너지면 전세가 크게 기운다)
	for u in ours:
		if left <= 0:
			break
		if u.kind != Army.CAV and ours.size() > 2 and t - float(_pulled.get(u.id, -99.0)) > 30.0 and u.engaged > 0.08 and (u.morale < 18.0 or u.men < u.men0 * 0.42):
			# 대신 맞설 벗이 곁에 있을 때만 뺀다: 등을 보이면 그대로 무너진다
			if not ours.any(func(v): return v != u and v.kind == Army.INF and v.order != Army.BACK and v.men > 24 and v.pos.distance_to(u.pos) < 16.0):
				continue
			_pulled[u.id] = t
			a.order(u, Army.BACK, u.pos + Vector2(0, 20.0))
			note("뒤로 뺌: %s 남은 %d · 사기 %d" % [u.name, u.men, int(u.morale)])
			left -= 1
	# 기병: 우리 보병이 붙잡은 적의 옆, 아니면 드러난 쇠뇌. 할 일이 없으면 보병 뒤에서 기다린다
	for u in ours:
		if left <= 0:
			break
		if u.kind != Army.CAV or u.ride in ["run", "past"]:
			continue
		var near_rider: bool = foes.any(func(v): return v.kind == Army.CAV and v.engaged < 0.2 and v.men > u.men * 0.7 and v.pos.distance_to(u.pos) < 34.0)
		if near_rider and u.engaged < 0.15 and not (u.order == Army.ATTACK and u.target != null and u.target.pos.distance_to(u.pos) < 26.0):
			var wall = _pick(ours, u.pos, [Army.INF])
			if wall != null and wall.pos.distance_to(u.pos) > 13.0:
				a.order(u, Army.MOVE, wall.pos + Vector2(0, 11.0))
				left -= 1
			continue
		if u.order == Army.ATTACK and u.target != null and not u.target.broken:
			continue
		var best = null
		var bs := 62.0
		for v in foes:
			var s: float = v.pos.distance_to(u.pos)
			if v.kind == Army.INF:
				if war.foe_form == "circle" and v.open <= 0.0:
					continue             # 둥근진에는 옆이 없다: 창에 걸린다
				s += -25.0 if v.engaged > 0.2 else 80.0
			elif v.kind == Army.BOW:
				s += -8.0 if v.engaged < 0.2 else -15.0
				if foes.any(func(w): return w.kind == Army.INF and w.engaged < 0.15 and w.pos.distance_to(v.pos) < 18.0):
					s += 60.0
				s += 45.0 * a._spears_on(u, v, u.pos, v.pos)
			else:
				s += 0.0 if v.engaged > 0.2 else 40.0
			if s < bs:
				bs = s
				best = v
		if best != null:
			a.order(u, Army.ATTACK, Vector2.INF, best)
			note("기병을 보냄: %s → %s(맞붙음 %.1f · 거리 %.0f)" % [_men([u]), _men([best]), best.engaged, best.pos.distance_to(u.pos)])
			left -= 1
		elif u.pos.distance_to(_line[u.id]) > 16.0:
			a.order(u, Army.MOVE, _line[u.id])
			left -= 1
	# 보병: 벗이 붙잡은 적의 옆을 친다. 맞붙은 부대는 거듭 북돋고, 적이 멀면 처음 자리로 돌아와 줄을 다시 세운다
	for u in ours:
		if left <= 0:
			break
		if u.kind != Army.INF or u.engaged > 0.1 or u.order in [Army.ATTACK, Army.CHARGE, Army.MOVE, Army.BACK]:
			continue
		var t = null
		var bs := 24.0
		for v in foes:
			if v.kind == Army.CAV or (v.engaged < 0.2 and v.open <= 0.0):
				continue
			# 쏘고 있는 쇠뇌는 붙잡힌 적이 아니다: 앞의 보병을 두고 홀로 뛰어들지 않는다
			if v.kind == Army.BOW and foes.any(func(w): return w.kind == Army.INF and w.pos.distance_to(v.pos) < 24.0):
				continue
			var s: float = v.pos.distance_to(u.pos) - (6.0 if v.open > 0.0 else 0.0)
			if s < bs:
				bs = s
				t = v
		if t != null:
			a.order(u, Army.ATTACK, Vector2.INF, t)
			left -= 1
		elif u.pos.distance_to(_line[u.id]) > 9.0 and not foes.any(func(v): return v.pos.distance_to(u.pos) < 26.0):
			a.order(u, Army.MOVE, _line[u.id])
			left -= 1
	for u in ours:
		if left <= 0:
			break
		if u.kind == Army.INF and u.urged <= 0.0 and u.engaged > 0.12:
			a.order(u, Army.HOLD)
			left -= 1
	if left > 0 and a.tide > 45.0 and war.waves.is_empty():
		press_all(ours)


## 진형에 맞는 움직임: 송곳진이면 다가온 적의 가운데 한 부대를 셋이 함께 뚫고, 옆에서 새 물결이 온다는 말이 나오면
## 보병을 그쪽으로 돌려 세운다. 돌려줌: 쓴 명령 수
var _turned := false
var _rally_n := 0
func _by_form(ours: Array, foes: Array) -> int:
	if battle.story != null:
		return 0
	var war = battle.war
	var a = war.army
	var inf: Array = ours.filter(func(u): return u.kind == Army.INF)
	if inf.is_empty():
		return 0
	if not war.waves.is_empty() and war.waves[0].warned and String(war.waves[0].side) != "" and not _turned and not inf.any(func(u): return u.engaged > 0.15):
		_turned = true
		var sx := -1.0 if war.waves[0].side == "왼쪽" else 1.0
		inf.sort_custom(func(p, q): return p.pos.y < q.pos.y)
		for i in inf.size():
			var at := Vector2(sx * (15.0 - i * 2.0), -13.0 + i * 15.0)
			_line[inf[i].id] = at
			a.order(inf[i], Army.MOVE, at)
		note("줄을 %s으로 돌린다" % war.waves[0].side)
		return 1
	if war.form == "wedge":
		var front = null
		# 기러기진은 쇠뇌가 세다: 서서 맞지 말고 먼저 달려든다. 지키는 싸움에서는 쇠뇌 곁에서 기다렸다가 다가온 적을 뚫는다
		var bd := 70.0 if war.foe_form == "geese" and not bool(battle.cfg.get("defending", false)) else 30.0
		for v in foes:
			if v.kind == Army.INF:
				for u in inf:
					if u.pos.distance_to(v.pos) < bd:
						bd = u.pos.distance_to(v.pos)
						front = v
		if front != null and inf.filter(func(u): return u.engaged < 0.1 and u.order == Army.HOLD).size() >= 2 and a.tide > -40.0:
			for u in inf:
				if u.engaged < 0.1 and u.pos.distance_to(front.pos) < bd + 14.0:
					a.order(u, Army.ATTACK, Vector2.INF, front)
			note("송곳처럼 뚫는다: %s" % _men([front]))
			return 1
	return 0


## 달아나는 싸움: 맞설 수 없는 적장이 다가오면 가장 가까운 부대를 뒤에 남겨 붙든다
func _rearguard(h) -> void:
	var o = battle.officer
	if o == null or o.dead or not o.unbeaten or o.pos2().distance_to(h.pos2()) > 24.0:
		return
	_rear = _rear.filter(func(u): return not u.broken)
	if not _rear.is_empty():
		return
	var best = null
	var bd := 34.0
	for u in battle.war.army.alive_units(0):
		var d: float = u.pos.distance_to(o.pos2()) + (12.0 if u.kind == Army.BOW else 0.0)
		if d < bd:
			bd = d
			best = u
	if best != null:
		_rear.append(best)
		battle.war.army.order(best, Army.HOLD)
		note("뒤를 맡김: %s" % _men(_rear))


## 달아나는 싸움에서 봇이 하는 일: 길을 막는 장수는 베고, 맞설 수 없는 적장에게서는 달아난다.
## 지휘하는 봇은 부대와 걸음을 맞추고, 칼만 쓰는 봇은 혼자 달린다
func _go(h, p: Vector2, to: Vector2, o, press: Array, hold: Array) -> Array:
	var c = battle.crowd
	var way := (to - p).normalized()
	var king = o if o != null and not o.dead and o.unbeaten else null
	var block = o if o != null and not o.dead and not o.unbeaten else null
	if block != null and block.pos2().distance_to(p) < 15.0:
		var d: Vector2 = block.pos2() - p
		if d.length() > 2.3:
			return [_to_input(d.normalized(), h.cam_yaw), press, hold]
		if _press_cd <= 0.0 and hold.is_empty():
			_press_cd = 0.17
			press.append("light" if randf() < 0.72 else "heavy")
		return [Vector2.ZERO, press, hold]
	var near := 0
	for j in c.query(p, 2.6, 1):
		if c.alive(j) and c.state[j] != c.S_ROUT and (c.pos[j] - p).normalized().dot(way) > -0.2:
			near += 1
	if near >= 2 and _press_cd <= 0.0 and hold.is_empty() and (king == null or king.pos2().distance_to(p) > 6.0):
		_press_cd = 0.17
		press.append("ultimate" if h.momentum >= 100.0 else ("light" if randf() < 0.7 else "heavy"))
		return [_to_input(way, h.cam_yaw), press, hold]
	for k in battle.allies.size():
		if battle.allies[k].can_skill() and (near >= 3 or king != null):
			press.append("ally_%d" % (k + 1))
			break
	if _style == "plan" and p.distance_to(to) < 12.0 and king != null and king.pos2().distance_to(p) > 11.0:
		# 살길 옆에서 뒤따르는 부대를 먼저 내보낸다
		if battle.war.army.alive_units(0).any(func(u): return not u in _rear and u.pos.distance_to(to) > 17.0 and u.pos.distance_to(to) < 45.0):
			return [Vector2.ZERO, press, hold]
	if _style == "plan" and (king == null or king.pos2().distance_to(p) > 15.0):
		var late: Array = battle.war.army.alive_units(0).filter(func(u): return not u in _rear and u.pos.distance_to(to) > p.distance_to(to) + 13.0)
		if late.size() >= 2:
			return [Vector2.ZERO, press, hold]
	return [_to_input(way, h.cam_yaw), press, hold]


## 적장을 꾀어 달아난다(유수): 너무 가까우면 뛰고, 너무 멀면 기다린다. 강둑에 닿으면 그 둘레를 돈다
func _bait_run(h, p: Vector2, goal: Dictionary) -> Array:
	var foe: Vector2 = goal.bait
	var to: Vector2 = goal.at
	var d := p.distance_to(foe)
	if d > 13.0:
		return [Vector2.ZERO, [], ["guard"] if not battle.crowd.query(p, 3.2, 1).is_empty() else []]
	var way := to - p
	if way.length() < 4.0 or p.y > to.y - 1.0:
		# 다 왔다: 적장을 마주 보지 않고 옆으로 돈다
		var side := Vector2(-(foe - p).y, (foe - p).x).normalized()
		way = side * (1.0 if fmod(t, 9.0) < 4.5 else -1.0) - (foe - p).normalized() * (0.8 if d < 6.0 else 0.0)
	var o = battle.officer
	var busy: bool = o != null and not o.dead and o.state == "attack" and d < 5.5
	return [_to_input(way.normalized(), h.cam_yaw), ["dodge"] if busy and randf() < 0.12 else [], []]


## 열전의 싸움에서 R로 넘어가는 마디: 화면이 큰 단추를 띄우면 사람처럼 조금 늦게 누른다
var _key_t := 0.0
func _tale_key(delta: float) -> void:
	var st = battle.story
	if st == null or st.grand_plan() == "" or battle.phase != "hold" or battle.war.grand.showing():
		return
	var g = battle.war.grand
	var c: Dictionary = g.call_out()
	if c.is_empty() or c.get("wait", false):
		_key_t = 0.0
		return
	_key_t += delta
	if st.has_method("bot_hold") and st.bot_hold():
		return               # 사람처럼 때를 고른다
	var need := int(Game.arg_value("--grand-men", "110"))
	if g.id in g.ORDER and g.lured and g.in_foe < need and g.in_foe > int(st.peak * 0.85) and g.over < 40.0:
		return               # 아직 더 들어온다
	if _key_t > 1.1:
		_key_t = 0.0
		note("R — %s (강바닥의 적 %d · 우리 %d)" % [g.label(), g.in_foe, g.in_us])
		battle.war.use_plot()


## 대계(--grand flood): 둑에 서서 기다리다가, 적이 오지 않으면 꾀고, 강바닥에 몰리면 둑을 튼다
var _big_log := 0.0
func _big_plan(war) -> void:
	var g = war.grand
	if battle.story != null and battle.story.grand_plan() != "":
		return
	if g.id == "" or battle.phase != "hold":
		return
	if t - _big_log > 4.0 and g.active():
		_big_log = t
		note(("  적의 대계(기다림 %.0f초 · 미끼 %d): " % [g._wait_t, g._bait_st] if g.foe else "  대계: ") + "단계 %d · 물 %d%% · 바람 %.2f · 그 자리의 적 %d 우리 %d · 휩쓸림 %s · 꾐 %s%s" % [g.stage, int(g.store * 100.0), g.wind_k, g.in_foe, g.in_us, str(g.took), str(g.lured), " · 타는 칸 %d 탄 칸 %d" % [g.blaze.lit, g.blaze.burnt] if g.blaze != null else ""])
	if g.stage != g.FILL:
		return
	if g.foe:
		# 적의 대계: 사람처럼 1초쯤 늦게 물린다
		if g.warn_t >= 0.0 and not g._pulled and g.warn_t < g.WARN_SEC[clampi(int(Game.settings.difficulty), 0, 2)] - 1.0 and not Game.has_arg("--deaf"):
			war.use_plot()
			note("대계: 낌새를 알아채고 물린다(우리 %d · 적 %d · 남은 %.1f초)" % [g.in_us, g.in_foe, g.warn_t])
		return
	var foes: int = battle.crowd.alive_count(1)
	if g.label().begins_with("물러나는"):
		if battle.phase_t > float(Game.arg_value("--grand-at", "14")):
			war.use_plot()
			note("대계: 물러나는 척 꾄다(그 자리의 적 %d · 물 %d%%)" % [g.in_foe, int(g.store * 100.0)])
	elif g.id == "blaze" and g.wind_k < 0.35:
		pass
	elif g.in_foe >= maxi(g.MANY, int(foes * 0.42)) and g.in_us < g.in_foe * 0.25 or g.over > 15.0:
		note("대계: 터뜨린다(그 자리의 적 %d / 산 적 %d · 우리 %d · 물 %d%% · 바람 %.2f)" % [g.in_foe, foes, g.in_us, int(g.store * 100.0), g.wind_k])
		war.use_plot()


## 열전의 싸움: 다투는 자리로 기병과 가까운 보병 하나를 보낸다. 돌려줌: 쓴 명령 수
func _take_spot(ours: Array) -> int:
	var goal: Dictionary = battle.story.bot_goal()
	var a = battle.war.army
	var at: Vector2 = goal.at
	if int(goal.units) == 0:
		return 0
	if _raid.is_empty():
		if battle.phase_t < 9.0:
			return 0
		var inf = _pick(ours, at, [Army.INF])
		if inf != null:
			_raid.append(inf)
		for u in ours:
			if u.kind == Army.CAV and _raid.size() < int(goal.units):
				_raid.append(u)
		note("그 자리로 간다: %s" % _men(_raid))
	_raid = _raid.filter(func(u): return not u.broken)
	var n := 0
	for u in _raid:
		_line[u.id] = at
		var g = goal.foe
		if g != null and not g.broken:
			# 창을 세운 보병에게 말로 먼저 부딪치지 않는다: 우리 보병이 붙들 때까지 그 뒤에서 기다린다
			var wall = null
			for v in _raid:
				if v.kind == Army.INF:
					wall = v
			if u.kind == Army.CAV and g.kind == Army.INF and g.engaged < 0.2 and wall != null:
				var wait: Vector2 = wall.pos + (wall.pos - g.pos).normalized() * 12.0
				if u.pos.distance_to(wait) > 7.0 and u.order != Army.MOVE and u.engaged < 0.2:
					a.order(u, Army.MOVE, wait)
					n += 1
				continue
			if u.target != g and u.engaged < 0.3:
				a.order(u, Army.ATTACK, Vector2.INF, g)
				n += 1
		elif u.pos.distance_to(at) > 6.0 and u.order != Army.MOVE and u.engaged < 0.2:
			a.order(u, Army.MOVE, at + Vector2(randf_range(-3, 3), 0))
			n += 1
	return n


func _men(list: Array) -> String:
	return " ".join(PackedStringArray(list.map(func(u): return "%s %d/%d%s" % [u.name, u.men, u.men0, "(무너짐)" if u.broken else ""])))


func press_all(ours: Array) -> void:
	for u in ours:
		if u.order == Army.HOLD and u.engaged < 0.1:
			battle.war.army.order(u, Army.CHARGE)


func _pick(list: Array, at: Vector2, kinds: Array):
	var best = null
	var bd := 1e9
	for u in list:
		if u.kind in kinds and u.engaged < 0.2:
			var d: float = u.pos.distance_to(at) + kinds.find(u.kind) * 6.0
			if d < bd:
				bd = d
				best = u
	return best


## 돌려줌: [이동(화면 기준 입력), 누른 버튼들, 누르고 있는 버튼들]
var _sb = null


func _siege_bot():
	if _sb == null:
		_sb = SiegeBot.new()
		_sb.bot = self
	return _sb


func _fight(h, delta: float) -> Array:
	if _siege_bot().mine(battle.war):
		return _sb.act(h, delta)
	var press := []
	var hold := []
	var p: Vector2 = h.pos2()
	var target = null
	if Game.has_arg("--link") and h.momentum >= 100.0 and _press_cd <= 0.0 and battle.time - battle._ally_at < 2.2:
		_press_cd = 0.3
		_ult_used += 1
		return [Vector2.ZERO, ["ultimate"], []]
	# 쇠뇌 예고 원 안이면 밖으로 빠져나간다
	for v in battle.volleys:
		var vp: Vector2 = v["pos"]
		var vd := p.distance_to(vp)
		if vd < 5.0:
			var out := (p - vp).normalized() if vd > 0.1 else Vector2(1, 0)
			if float(v["t"]) < 0.3:
				return [_to_input(out, h.cam_yaw), ["dodge"], []]
			return [_to_input(out, h.cam_yaw), [], []]
	# 극병 찌르기 띠 안이면, 내지르기 직전에 옆으로 피하거나(셋) 막는다(하나)
	for th in battle.thrusts:
		if th["done"]:
			continue
		var rel: Vector2 = p - th["o"]
		var dir: Vector2 = th["dir"]
		var along := rel.dot(dir)
		var side := rel.x * dir.y - rel.y * dir.x
		if along > -0.6 and along < battle.THRUST_LEN + 0.4 and absf(side) < battle.THRUST_W + 0.4:
			var left: float = battle.THRUST_WIND - float(th["t"])
			var key := "thrust_%d_%d" % [int(th["i"]), int(float(th["o"].x) * 10.0)]
			if not _decisions.has(key):
				_parry_try += 1
				_decisions[key] = "guard" if _parry_try % 4 == 0 else "dodge"
			var out := Vector2(dir.y, -dir.x) * (1.0 if side >= 0.0 else -1.0)
			if _decisions[key] == "guard":
				if left < 0.2:
					return [Vector2.ZERO, [], ["guard"]]
			elif left < 0.22 and not _dodged.has(key):
				_dodged[key] = true
				return [_to_input(out, h.cam_yaw), ["dodge"], []]
	# 체력이 낮으면 가까운 주먹밥
	if h.hp < h.max_hp * 0.55 and battle.foods.size() > 0:
		var bf = null
		var bfd := 30.0
		for f in battle.foods:
			var fp := Vector2(f["node"].position.x, f["node"].position.z)
			if fp.distance_to(p) < bfd:
				bfd = fp.distance_to(p)
				bf = fp
		if bf != null:
			return [_to_input((bf - p).normalized(), h.cam_yaw), [], []]
	var o = battle.officer
	var officer_busy := false
	if o != null and not o.dead:
		target = o.pos2()
		# 부장의 예고를 보면 공격을 멈추고, 맞는 순간에 막아 받아치거나 피한다
		if o.state == "attack":
			var pat: Dictionary = o.PATTERNS[o._pattern]
			for hit in pat["hits"]:
				var dt: float = float(hit[0]) - o.t
				if dt > -0.05 and dt < 0.45 and p.distance_to(o.pos2()) < 5.0:
					officer_busy = true
				if dt > 0.0 and dt < 0.14 and p.distance_to(o.pos2()) < 4.5:
					# 공격 한 번마다 한 가지만: 네 번 중 세 번은 막아 받아치기, 한 번은 피하기
					var key := "%s_%d_%d" % [o._pattern, int(o.t * 0.0), int(float(hit[0]) * 100.0)]
					key += "_" + str(_attack_serial(o))
					if not _decisions.has(key):
						_parry_try += 1
						_decisions[key] = "dodge" if _parry_try % 4 == 0 else "guard"
					if _decisions[key] == "dodge":
						if not _dodged.has(key):
							_dodged[key] = true
							press.append("dodge")
					else:
						hold.append("guard")
			if officer_busy and hold.is_empty() and press.is_empty():
				hold.append("guard_wait")
				return [Vector2.ZERO, press, hold]
	var goal: Dictionary = battle.story.bot_goal() if battle.story != null else {}
	if goal.get("still", false):
		return [Vector2.ZERO, [], []]
	if goal.get("go", false):
		return _go(h, p, goal.at, o, press, hold)
	if goal.get("run", false):
		return _bait_run(h, p, goal)
	var free: bool = target == null and not goal.is_empty()
	if free:
		for j in battle.crowd.query(p, 4.5, 1):
			free = free and battle.crowd.state[j] == battle.crowd.S_ROUT
	if free:
		if goal.has("cut") and p.distance_to(goal.cut) < 14.0:
			# 군중에 들지 않는 사람들(해하에서 노래하는 군사)을 벤다
			target = goal.cut
		elif (_style in ["solo", "hint"] or goal.get("lead", false)) and p.distance_to(goal.at) > 8.0:
			# 명령하지 않는 봇도 화면이 가리키는 자리로는 간다(lead = 앞장서야 하는 싸움)
			return [_to_input((Vector2(goal.at) - p).normalized(), h.cam_yaw), press, hold]
	# 지휘하는 봇은 우리 부대 곁에서 싸운다: 벗과 맞붙은 적을 먼저, 너무 깊이 들어갔으면 돌아온다
	var with_us: bool = battle.war != null and not _style in ["solo", "hint"] and battle.phase == "hold"
	if with_us:
		# 지치면 싸우지 않는 우리 부대 뒤로 물러나 숨을 고른다
		if h.hp < h.max_hp * 0.38:
			_resting = true
		elif h.hp > h.max_hp * 0.66:
			_resting = false
		if _resting:
			var safe = null
			var sd := 1e9
			for u in battle.war.army.alive_units(0):
				var dd: float = u.pos.distance_to(p) + (25.0 if u.engaged > 0.1 else 0.0) - u.pos.y
				if dd < sd:
					sd = dd
					safe = u.pos + Vector2(0, 6.0)
			if safe != null:
				var way: Vector2 = safe - p
				if way.length() > 2.0:
					return [_to_input(way.normalized(), h.cam_yaw), ["dodge"] if randf() < 0.02 else [], []]
				return [Vector2.ZERO, [], ["guard"] if not battle.crowd.query(p, 3.5, 1).is_empty() else []]
	# 열전의 싸움: 보낸 부대와 함께 다투는 자리로 간다
	if target == null and with_us and not goal.is_empty() and not _raid.is_empty():
		var spot: Vector2 = goal.at
		var lead: bool = _raid.any(func(u): return u.pos.distance_to(spot) < p.distance_to(spot) + 7.0)
		if p.distance_to(spot) > 7.0 and battle.crowd.query(p, 2.6, 1).size() < 2:
			return [_to_input((spot - p).normalized(), h.cam_yaw) if lead else Vector2.ZERO, press, hold]
	if target == null and with_us:
		var mate = null
		var md := 1e9
		for u in battle.war.army.alive_units(0):
			var dd: float = u.pos.distance_to(p) - (0.0 if u.engaged <= 0.15 else (40.0 if u.kind == Army.INF else 14.0))      # 멀리 나아가 싸우는 보병 곁으로 간다
			if dd < md:
				md = dd
				mate = u
		var c = battle.crowd
		var close := false
		for j in c.query(p, 2.9, 1):
			close = close or c.state[j] != c.S_ROUT
		# 둘레에 벨 적이 없으면, 지키는 보병이 없는 쇠뇌를 베러 간다(서서 화살만 맞지 않게)
		if not close and h.hp > h.max_hp * 0.45:
			var prey = null
			var pd := 44.0
			for v in battle.war.army.alive_units(1):
				if v.kind != Army.BOW or v.pos.distance_to(p) > pd:
					continue
				if battle.war.army.alive_units(1).any(func(w): return w.kind == Army.INF and w.engaged < 0.15 and w.pos.distance_to(v.pos) < 16.0):
					continue
				pd = v.pos.distance_to(p)
				prey = v
			if prey != null and not battle.war.army.alive_units(1).any(func(w): return w.kind == Army.INF and w.pos.distance_to(p) < 14.0):
				if prey.pos.distance_to(p) > 7.0:
					return [_to_input((prey.pos - p).normalized(), h.cam_yaw), press, hold]
				mate = null
		if mate != null and not close and mate.pos.distance_to(p) > 9.0:
			return [_to_input((mate.pos - p).normalized(), h.cam_yaw), press, hold]
		# 우리 부대가 붙잡은 적의 옆과 뒤, 흐트러진 대열부터 벤다(앞은 벽이다). 칼이 닿는 적이 있으면 그 가운데서,
		# 없으면 우리 부대 곁까지 온 적만 — 홀로 앞에 나가 맞지 않는다
		var bs := 1e9
		for j in c.query(p, 3.1 if close else 17.0, 1):
			if c.state[j] == c.S_ROUT or (not close and mate != null and c.pos[j].distance_to(mate.pos) > 13.0):
				continue
			var q: int = c.squad[j]
			var d: float = c.pos[j].distance_to(p)
			if c.sq_open[q] > 0.0:
				d -= 7.0
			elif c.side_of(q, (p - c.pos[j]).normalized()) == 0:
				d += 4.0
			if c.sq_engaged[q] > 3:
				d -= 3.0
			if d < bs:
				bs = d
				target = c.pos[j]
		if target == null and mate != null:
			return [Vector2.ZERO, press, hold]
	if target == null:
		var best = null
		var bd := 1e9
		for j in battle.crowd.query(p, 40.0, 1):
			if battle.crowd.state[j] == battle.crowd.S_ROUT and battle.phase == "hold":
				continue
			var d: float = battle.crowd.pos[j].distance_squared_to(p)
			if d < bd:
				bd = d
				best = battle.crowd.pos[j]
		target = best
	if target == null:
		return [Vector2.ZERO, press, hold]
	var to: Vector2 = target - p
	var dist := to.length()
	var move := Vector2.ZERO
	if dist > 2.3:
		if battle.crowd.walls:          # 성안: 계단 옆면에 대고 걷지 않고 발치로 돌아간다(12/31 적장을 15m 앞에 두고 끝나지 않던 판)
			to = battle.Battlefield.Bulwark.way(p, target, true) - p
		move = _to_input(to.normalized(), h.cam_yaw)
	# 동료의 필살기나 책사의 꾀 바로 뒤라면 가까이에 적이 없어도 이어 쓴다(협공)
	var link: bool = battle.war != null and h.momentum >= 100.0 and battle.time - battle._ally_at < 2.2 and battle.time - battle._ally_at > 0.5
	if (dist < 3.2 or link) and _press_cd <= 0.0 and hold.is_empty():
		if h.momentum >= 100.0 and (link or battle.crowd.query(p, 8.0, 1).size() >= 6):
			press.append("ultimate")
			_ult_used += 1
			_press_cd = 0.6
		elif _plan.is_empty():
			var plans := [["light", "light", "light", "light"], ["light", "light", "heavy"], ["light", "heavy"], ["light", "light", "light", "heavy"], ["heavy"], ["light", "light", "light", "light", "heavy"]]
			_plan = plans[randi() % plans.size()].duplicate()
		if not _plan.is_empty() and not "ultimate" in press:
			press.append(_plan.pop_front())
			_press_cd = 0.16
	if battle.war == null and battle.phase == "hold" and randf() < 0.002:
		press.append("cmd_charge")
	# 동료의 필살기: 기운이 차고 둘레에 적이 몰려 있거나 적장이 가까우면 부른다. 책사는 꾀가 서면 1초쯤 뒤에
	for k in battle.allies.size():
		var a = battle.allies[k]
		if a.wise:
			_wit_wait[k] = float(_wit_wait.get(k, 0.0)) + get_physics_process_delta_time() if a.can_skill() and battle.war.wits.ready(a) else 0.0
			if float(_wit_wait[k]) > 1.0 and not Game.has_arg("--no-wits"):
				press.append("ally_%d" % (k + 1))
				_wit_wait[k] = 0.0
				break
			continue
		if a.can_skill() and (battle.crowd.query(p, 9.0, 1).size() >= 9 or (o != null and not o.dead and dist < 8.0)):
			press.append("ally_%d" % (k + 1))
			break
	# 한군 쇠뇌: 앞쪽에 조군이 몰려 있으면 쏜다
	if battle.han_volley_cd <= 0.0 and battle.crowd.query(p + h.forward2() * 11.0, 5.5, 1).size() >= 8:
		press.append("cmd_volley")
	return [move, press, hold]


## 세계 방향 → 왼쪽 스틱 입력(카메라 기준). hero._world_dir의 거꾸로.
## 적 한가운데에 들어가 버튼을 막 두드리는 사람(--bot mash): 둘러싸인 동안 얼마나 굳어 있고, 얼마나 맞고, 얼마나 베는지 잰다.
## --mash light(베기만) · guard(맞을 것 같으면 막기) · burst(떨쳐 내기를 쓸 수 있으면 쓴다) · dodge(가끔 구른다), --mash-sec 초
var _ms := {"t": 0.0, "lock": 0.0, "hits": 0, "chain": 0.0, "worst": 0.0, "hp": 0.0, "kills": 0, "cuts": 0, "near": 0.0, "dmg0": -1.0, "k0": 0, "n0": 0, "burst": 0, "was": ""}
var _ms_i := 0
var _wit_n := 0
var _duo_was := 0
var _link_at := 0.0
var _wit_wait := {}
var _ms_hold := 0.0
func _mash(h, delta: float) -> Array:
	var how := Game.arg_value("--mash", "light")
	var p: Vector2 = h.pos2()
	h.hp = maxf(h.hp, 90.0)                 # 재는 동안 쓰러지지 않게
	battle.war.rescues = 9
	var near: int = battle.crowd.query(p, 4.0, 1).size()
	var locked: bool = h.state == "action" and h.act.get("name", "") == "hit"
	if near < 6:
		# 적 보병 부대 한가운데로
		var best = null
		var bd := 1e9
		for u in battle.war.army.alive_units(1):
			var d: float = u.pos.distance_to(p) + (30.0 if u.kind != Army.INF else 0.0) - u.men * 0.2
			if u.men >= 18 and d < bd:
				bd = d
				best = u
		if best != null and best.pos.distance_to(p) > 1.5:
			return [_to_input((best.pos - p).normalized(), h.cam_yaw), ["dodge"] if randf() < 0.03 else [], []]
		return [Vector2.ZERO, [], []]
	if _ms.dmg0 < 0.0:
		_ms.dmg0 = h.damage_taken
		_ms.k0 = h.kills
		_ms.n0 = h.hits_landed
		note("둘러싸였다: 둘레 4m에 적 %d명" % near)
	_ms.t += delta
	_ms.near += near * delta
	if locked:
		_ms.lock += delta
		_ms.chain += delta
		_ms.worst = maxf(_ms.worst, _ms.chain)
	elif h.state == "action" and h.act_t > 0.12:
		_ms.chain = 0.0
	var nm: String = String(h.act.get("name", "")) if h.state == "action" else h.state
	if nm == "hit" and (_ms.was != "hit" or h.act_t < 0.02):
		_ms.hits += 1
	if nm == "burst" and _ms.was != "burst":
		_ms.burst += 1
	_ms.was = nm
	if _ms.t >= float(Game.arg_value("--mash-sec", "25")):
		var T: float = _ms.t
		print("---- 둘러싸임(%s) ----" % how)
		print("%.0f초 · 둘레 적 평균 %.1f명 · 굳어 있던 시간 %.0f%% · 굳음 %d번 · 가장 길게 이어진 굳음 %.2f초 · 받은 피해 초당 %.1f · 벤 수 분당 %.0f · 닿은 칼 분당 %.0f · 떨쳐 내기 %d번" % [
			T, _ms.near / T, _ms.lock / T * 100.0, _ms.hits, _ms.worst, (h.damage_taken - _ms.dmg0) / T, (h.kills - _ms.k0) * 60.0 / T, (h.hits_landed - _ms.n0) * 60.0 / T, _ms.burst])
		print("맞은 기록: %s" % str(battle.hit_stats))
		Game.quit(0)
		set_physics_process(false)
	var press := []
	var hold := []
	if how == "burst" and h.has_method("can_burst") and h.can_burst():
		press.append("burst")
	elif how == "guard":
		# 0.9초 베고 0.5초 막는 사람
		_ms_hold = fmod(_ms_hold + delta, 1.4)
		if _ms_hold > 0.9:
			hold.append("guard")
	if hold.is_empty() and press.is_empty() and _press_cd <= 0.0:
		_press_cd = 0.17
		_ms_i += 1
		press.append("heavy" if _ms_i % 6 == 5 else ("dodge" if how == "dodge" and _ms_i % 14 == 0 else "light"))
	return [Vector2.ZERO, press, hold]


func _to_input(w: Vector2, cam_yaw: float) -> Vector2:
	var f := Vector2(-sin(cam_yaw), -cos(cam_yaw))
	var r := Vector2(-f.y, f.x)
	return Vector2(w.dot(r), -w.dot(f))


func _shots() -> void:
	if _shots_dir == "" or Game.has_arg("--siege-shots"):
		return
	var ph: String = battle.phase
	var pt: float = battle.phase_t
	var h = battle.hero
	var act_name := String(h.act.get("name", "")) if h.state == "action" else ""
	# 사진마다 조건을 따로 본다(앞 조건이 계속 참이어도 뒤 사진을 놓치지 않게)
	var conds := {
		"01_intro": ph == "intro" and pt > 1.6,
		"02_hold": ph == "hold" and pt > 14.0,
		"03_heavy": ph == "hold" and pt > 20.0 and act_name in ["h1", "h2", "h3", "h4", "ult"] and float(h.act_t) > 0.12,
		"03b_assault": ph == "hold" and battle.assault_done and battle.crowd.alive_count(1) > 200,
		"04_flags": ph == "flags" and pt > 3.6 and pt < 4.6,
		"04b_turn": ph == "flags" and pt > 5.9 and pt < 6.4,
		"04c_rout": ph == "flags" and pt > 7.3,
		"05_officer": ph == "chase" and battle.officer != null and pt > 9.0,
		"03c_thrust": ph == "hold" and _thrust_showing(),
		"07_melee": _in_the_thick(),
		"21_later": ph in ["hold", "chase"] and battle.time > float(Game.arg_value("--shots-after", "0")),
	}
	if battle.war != null:
		conds.merge(_war_conds())
	if Game.has_arg("--shots-list"):
		await _listed()
		return
	# --shots-want 이름: 그 사진 한 장만 찍고 끝낸다
	var only := Game.arg_value("--shots-want", "")
	for want in conds:
		if only != "" and want != only:
			continue
		if conds[want] and not _shot_marks.has(want):
			_shot_marks[want] = true
			await _take(want)
			if only != "":
				Game.quit(0)
			return


## 부대 싸움의 볼거리: 하늘에서 본 지휘 화면 · 적장의 작전 알림 · 망치와 모루 · 협공 · 구해 냄 · 홀로 싸움.
## 먼저 --no3d로 한 판을 돌리면 "볼거리:" 줄에 때가 찍힌다 → 그 때로 --shots-after를 주고 다시 돌린다(같은 씨앗이면 같은 싸움).
func _war_conds() -> Dictionary:
	var after := float(Game.arg_value("--shots-after", "0"))
	if _shots_dir != "" and after > 0.0:
		_wake(after - 1.0)
	var top := ""
	if not battle.hud.banners.is_empty():
		var b: Dictionary = battle.hud.banners[0]
		if float(b.t) > 0.5 and float(b.t) < 1.2:
			top = String(b.title)
	var v = battle.war.view
	if Game.arg_value("--shots-want", "") == "11_view" and battle.phase == "hold" and battle.time > after and not v.on and not _shot_marks.has("11_view"):
		v.open()
		# --view-wit 동료번호[:꾀] = 책사의 꾀를 고르는 모습
		var vw := Game.arg_value("--view-wit", "").split(":")
		if vw[0] == "":
			v.sel = battle.war.army.alive_units(0)[-1]
		elif vw.size() > 1:
			v._take_wit(int(vw[0]), vw[1])
		else:
			v._wit_key(int(vw[0]))
	var now := {
		"11_view": v.on and not v.council and v.k > 0.99,
		"12_plan": not battle.war.plan_now.is_empty() and float(battle.war.plan_now.t) > 1.2 and float(battle.war.plan_now.t) < 2.2,
		"13_hammer": top == "망치와 모루",
		"14_duo": _duo_t > 0.0 and battle.time - _duo_t < 1.0 and battle.time - _duo_t > 0.25,
		"15_rescue": _rescue_t > 0.0 and battle.time - _rescue_t < 2.4 and battle.time - _rescue_t > 1.0,
		"16_alone": battle.war.alone > 0.95,
	}
	if battle.story != null:
		var st = battle.story
		var o = battle.officer
		var act := String(battle.hero.act.get("name", "")) if battle.hero.state == "action" else ""
		now["17_duel"] = o != null and o == st.champ and not o.dead and battle.hud.faces.cut == null and o.state == "attack" and o.t > 0.3 and o.pos2().distance_to(battle.hero.pos2()) < 4.5
		now["18_burn"] = st._cine_t > 2.2
		now["19_fury"] = battle.war.gift.k > 0.7 and act in ["h2", "h3", "h4", "ult", "l3"] and float(battle.hero.act_t) > 0.25
		now["20_end"] = battle.phase == "victory" and battle.phase_t > 1.4
	if int(battle.hit_stats.get("duo", 0)) > _duo_n:
		_duo_n = int(battle.hit_stats.duo)
		_duo_t = battle.time
	if battle.war.rescues < _rescue_n:
		_rescue_t = battle.time
	_rescue_n = battle.war.rescues
	for n in now:
		if now[n] and not _seen_ev.has(n):
			_seen_ev[n] = battle.time
			note("볼거리: %s %.1f초" % [n, battle.time])
		if battle.time < after:
			now[n] = false
	return now


## w = 우리 책사의 꾀가 이루어진 뒤 몇 초(앞의 사진보다 작은 수를 주면 그다음 꾀를 기다린다), x = 적의 꾀가 걸어 온 뒤 몇 초
## b = 「떨쳐 내기」를 쓸 수 있게 된 뒤 몇 초(다음 것은 앞의 수보다 작게), f = 떨쳐 낸 뒤 몇 초, s = 둘 넘는 병사가 영웅에게 칼을 든 뒤 몇 초
## --shots-list g0.9,g3.2,a2,t45: 차례로 여러 장. g = 대계(우리 것이든 적의 덫이든)가 터진 뒤 몇 초, a = 볼거리가 끝난 뒤 몇 초, t = 싸움이 시작된 뒤 몇 초, v = 이긴 뒤 몇 초, p = 협공이 불린 뒤 몇 초, c = 동료를 부른 뒤 몇 초
var _list_n := 0
var _list_busy := false
var _shown_t := -1.0
## 말: r = 영웅이 말을 달리기 시작한 뒤 · k = 말 위에서 칠 것이 있는 몸짓을 시작한 뒤 · d = 말에서 떨어진 뒤 · m = 말이 다시 데리러 온 뒤 · n = 다시 올라타기 시작한 뒤 · l = 성벽 밑에서 내리기 시작한 뒤 · y = 말 탄 적장이 치기 시작한 뒤 · o = 적장을 떨어뜨린 뒤
var _nth := {"w": 0, "x": 0, "b": 0, "f": 0, "s": 0, "p": 0, "r": 0, "k": 0, "d": 0, "m": 0, "y": 0, "o": 0, "l": 0, "n": 0}
var _prev := {"w": -1.0, "x": -1.0, "b": -1.0, "f": -1.0, "s": -1.0, "p": -1.0, "r": -1.0, "k": -1.0, "d": -1.0, "m": -1.0, "y": -1.0, "o": -1.0, "l": -1.0, "n": -1.0}
var _bursts := {"b": [], "f": [], "s": [], "r": [], "k": [], "d": [], "m": [], "y": [], "o": [], "l": [], "n": []}
var _was_b := {"b": false, "f": false, "s": false}
func _listed() -> void:
	if _list_busy or battle.war == null:
		return
	var all := Game.arg_value("--shots-list", "").split(",")
	var g = battle.war.grand
	if g.stage > g.SURGE and _shown_t < 0.0:
		_shown_t = battle.time
	if _list_n >= all.size():
		Game.quit(0)
		return
	var q: String = all[_list_n]
	var at := float(q.substr(1))
	var burst: float = g._cine_t if g.showing() else (g._spring_t if g.foe and g.stage == g.SURGE else -1.0)   # 적의 덫이 터질 때는 볼거리 없이 그 자리에서
	if _nth.has(q[0]) and at < float(_prev[q[0]]):
		_nth[q[0]] += 1
		_prev[q[0]] = at
	var hr = battle.hero
	var hs = hr.horse
	var of = battle.officer
	var on: bool = hr.riding()
	var is_b := {"r": on and hr.vel.length() > 7.0, "k": on and hr.state == "action" and not (hr.act.get("hits", []) as Array).is_empty(), "d": hs != null and hs.mode == hs.THROWN, "m": hs != null and hs.mode == hs.COMING, "l": hs != null and hs.mode == hs.OFF, "n": hs != null and hs.mode == hs.LEAP,
		"y": of != null and of.riding() and of.state == "attack", "o": of != null and of.horse != null and of.horse.mode == of.horse.THROWN, "b": hr.can_burst(), "f": hr.state == "action" and String(hr.act.get("name", "")) == "burst", "s": battle.crowd.strikes.size() >= 2}
	for k in is_b:
		if is_b[k] and not _was_b.get(k, false):
			_bursts[k].append({"t": battle.time, "near": hr.crowded})
		_was_b[k] = is_b[k]
	var logs := {"w": battle.war.wits.log, "x": battle.war.wits.foe_log, "p": battle.pair.log}
	logs.merge(_bursts)
	var since := {}
	for k in logs:
		since[k] = battle.time - float(logs[k][_nth[k]].t) if logs[k].size() > int(_nth[k]) else -1.0
	var story_t: Dictionary = battle.story.shot_times() if battle.story != null else {}
	var now: float = float(story_t.get(q[0], -1.0)) if story_t.has(q[0]) else {"w": since.w, "x": since.x, "b": since.b, "f": since.f, "s": since.s, "p": since.p, "r": since.r, "k": since.k, "d": since.d, "m": since.m, "y": since.y, "o": since.o, "l": since.l, "n": since.n, "g": burst, "a": battle.time - _shown_t if _shown_t >= 0.0 else -1.0, "t": battle.time, "c": battle.time - battle._ally_at if battle._ally_at > 0.0 else -1.0, "v": battle.phase_t if battle.phase == "victory" else -1.0}[q[0]]
	# 때가 가까워질 때까지는 그리지 않는다(처음 몇 장은 버려지므로 조금 앞서 켠다)
	var soon: bool = now >= at - (0.5 if q[0] == "g" else 0.3) and (now >= 0.0 or not story_t.has(q[0])) or (q[0] == "g" and now >= 0.0 and at < 1.0)
	RenderingServer.render_loop_enabled = soon
	get_viewport().disable_3d = not soon
	if now < at:
		return
	_list_busy = true
	_list_n += 1
	if _nth.has(q[0]):
		_prev[q[0]] = at
		note("꾀 사진 %s: %s" % [q, str(logs[q[0]][_nth[q[0]]])])
	await _take(q.replace(".", "_"))
	_list_busy = false


## --no3d와 함께 사진을 찍을 때: 때가 될 때까지는 그리지 않고 셈만 빨리 흘려 보낸다
func _wake(at: float) -> void:
	if not Game.has_arg("--no3d") or _awake:
		return
	if battle.time < at:
		RenderingServer.render_loop_enabled = false
		return
	_awake = true
	RenderingServer.render_loop_enabled = true
	get_viewport().disable_3d = false


## 한창 싸우는 순간: 한신의 큰 기술이 막 들어갔고 둘레에 적이 많다. --shots-after 초 뒤부터 본다.
## --no3d를 함께 주면 그 시간 직전까지는 입체 그림 없이 빨리 흘려 보낸다
func _in_the_thick() -> bool:
	var after := float(Game.arg_value("--shots-after", "20"))
	if Game.arg_value("--shots-want", "") == "07_melee":
		_wake(after - 1.5)
	if not battle.phase in ["hold", "chase"] or battle.time < after:
		return false
	var h = battle.hero
	var near := 0
	for i in battle.crowd.count:
		if battle.crowd.team[i] == 1 and battle.crowd.hp[i] > 0.0 and battle.crowd.pos[i].distance_to(h.pos2()) < 7.0:
			near += 1
	var act_name := String(h.act.get("name", "")) if h.state == "action" else ""
	return near >= 14 and act_name in ["h2", "h3", "h4", "ult"] and float(h.act_t) > 0.2


## 극병 찌르기 예고가 한신 가까이에서 반쯤 차올랐는가
func _thrust_showing() -> bool:
	for th in battle.thrusts:
		if not th["done"] and float(th["t"]) > 0.45 and battle.hero.pos2().distance_to(th["o"]) < 5.0:
			return true
	return false


func _take(name: String) -> void:
	if battle.crowd.quick:
		battle.crowd._write_buffers()          # --fast에서는 병사를 그리지 않으므로 찍을 때만 채운다
		battle.crowd._update_flags()
		await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_shots_dir.path_join(name + ".png"))
	note("사진: " + name)


func on_finished(result: Dictionary) -> void:
	note("끝: %s" % str(result))
	print("---- 결과 ----")
	print("승리 %s · 등급 %s · 시간 %d초 · 처치 %d · 받아치기 %d · 받은 피해 %d · 한군 생존 %d · 대기술 %d번" % [
		str(result.win), result.grade, int(result.time), result.kills, result.parries, result.damage, result.han_alive, _ult_used])
	if result.has("honors"):
		print("전공 「%s」 %d점: %s" % [result.honors.grade, int(result.honors.score), " · ".join(PackedStringArray(result.honors.rows.map(func(x): return "%s %s(%d/%d)" % [x[0], x[1], int(x[2]), int(x[3])])))])
		print("부린 것: 명령 %d · 망치와 모루 %d · 친 틈 %d · 책사의 꾀 %d · 협공 %d(꾀에 걸린 부대 %d · 쓰러뜨림 %d) · 비책 %d" % [int(battle.war.stats.orders), int(battle.war.army.log.hammer[0]),
			int(battle.war.stats.get("taken", 0)), int(battle.war.stats.get("wits", 0)), int(battle.war.stats.duo), battle.war.wits.pressed, battle.pair.felled, int(battle.war.stats.has("plot"))])
	print("단계 시각: %s · 가장 긴 이어 베기 %d" % [str(_phase_log), int(result.get("streak", 0))])
	for a in result.get("allies", []):
		print("동료 %s · 처치 %d · 필살기 「%s」 %d번 · 쓰러짐 %d번 · 맞은 것 %d" % [a.name, a.kills, a.skill, a.skills, a.downs, int(a.hurt)])
	print("[멈춤] 몸만 멈춤 %d번, 모두 %.2f초 = 싸움의 %.1f%%" % [battle.stop_log.n, battle.stop_log.sec, 100.0 * float(battle.stop_log.sec) / maxf(battle.time, 1.0)])
	print("맞은 기록: %s · 받아치기 시도 %d · 쇠뇌로 쓰러뜨림 %d" % [str(battle.hit_stats), _parry_try, int(result.get("volley_kills", 0))])
	if battle.war != null:
		print("홀로 싸운 시간 %.0f초 · 보인 틈 %d · 친 틈 %d" % [_alone_sec, int(battle.war.stats.get("seen", 0)), int(battle.war.stats.get("taken", 0))])
		var q: Dictionary = result.get("review", {})
		for x in q.get("rows", []):
			print("복기: %s %s %d%%" % [x.seal, x.text, int(round(float(x.share) * 100.0))])
		print("복기: %s / 다음에는 %s" % [q.get("sum", ""), q.get("tip", "")])
		for k in 2:
			var d: Dictionary = battle.crowd.morale_log[k]
			var keys := d.keys()
			keys.sort_custom(func(x, y): return d[x] > d[y])
			print("%s 병사를 쓰러뜨린 것: %s" % [["우리", "적"][k], str(battle.crowd.kill_log[k])])
			print("%s 사기가 꺾인 까닭: %s" % [["우리", "적"][k], " · ".join(PackedStringArray(keys.map(func(x): return "%s %d" % [x, int(d[x])])))])
	if _shots_dir != "":
		await _take("06_result")
	# 성을 두고 싸우는 시험은 「고른 길로 열리고 끝까지 가는가」를 잰다. 이기고 지는 것은 판마다 운이 달라 여러 판을 합쳐 본다(run_jobs.sh)
	var either := OS.get_cmdline_user_args().has("--either")
	if either and battle.war != null and battle.war.siege != null and not battle.war.siege.mine:
		var sg = battle.war.siege
		either = sg.opened == sg.way
		print("[성] %s: 고른 길 %s · 열린 길 %s" % ["고른 길로 열림" if either else "다른 길로 열림", sg.way, sg.opened])
	Game.quit(0 if result.win or either else 1)
