## 막의 화면(규칙은 acts.gd): 목표 칸 위의 막 띠 · 1막과 2막의 목표 · 「동벌초」 창과 다녀온 뒤의 창 · 막이 바뀔 때의 큰 글씨.
## 글과 단추를 만드는 도구는 천하 지도 화면(map_screen.gd)의 것을 빌려 쓴다.
class_name ActsView
extends RefCounted

const Story = preload("res://src/battle/story.gd")
const RED := "#B3261E"
const GRAY := "#6B645B"
const GREEN := "#2F6F62"
const CHU_MEN := 30000           # 돌아온 항우의 군사(『사기』 항우본기의 삼만)
const TELL := ["", "삼진의 도읍 셋을 얻어 관중을 거둔다", "제후를 모아 봄에 팽성으로 간다", "형양에서 버티며 패왕을 지치게 한다", "모든 길의 군사를 해하에 모아 끝낸다"]
const NUM := ["", "一", "二", "三", "四"]

var m                            # 천하 지도 화면


func _init(screen) -> void:
	m = screen


func w() -> World:
	return m.w


# ---------- 옆 칸(아무 땅도 고르지 않았을 때) ----------
## 이야기의 네 막: 지난 막은 옅게, 지금 막은 붉은 도장으로
func ribbon(side: Control) -> void:
	var now := w().act
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	side.add_child(row)
	for n in range(1, 5):
		var on: bool = n == now
		var pc := PanelContainer.new()
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pc.add_theme_stylebox_override("panel", m._flat(Game.HAN if on else Color(Game.INK, 0.05), Game.HAN if on else Color(Game.INK, 0.25), 1, 4, 2))
		pc.tooltip_text = "%d막 「%s」 %s\n%s" % [n, Acts.NAMES[n], Acts.SEALS[n], TELL[n]]
		row.add_child(pc)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -6)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.add_child(v)
		var col: Color = Game.PAPER if on else (Game.INK3 if n < now else Game.INK4)
		v.add_child(m._lbl(NUM[n], 18, col, Game.font_title, 0.0, HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(m._lbl(Acts.NAMES[n], 21, col, Game.font_bold, 0.0, HORIZONTAL_ALIGNMENT_CENTER))


func _row(v: Control, ok: bool, text: String, now: String = "") -> void:
	v.add_child(m._rich("[color=%s]%s[/color] %s  [color=%s]%s[/color]" % [RED if ok else GRAY, "■" if ok else "□", text, GREEN if ok else GRAY, now], 23))


## 1막과 2막의 목표
func goals(side: Control) -> void:
	var wd := w()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	side.add_child(v)
	if wd.act == 1:
		v.add_child(m._lbl("목표 — 관중의 세 도읍을 얻는다", 25, Game.INK, Game.font_bold))
		for pid in wd.rule("goal", {}).get("owns", []):
			var o: String = wd.owner(pid)
			var ok: bool = wd.is_mine(pid)
			_row(v, ok, wd.pname(pid), "얻음" if ok else "%s · 병 %s" % [wd.fname(o), Rules.fmt(int(wd.provs[pid].troops))])
		var two: int = wd.day([-205, 1])
		_foot(v, "둘만 얻어도 %s이면 남은 성을 에워싸 둔 채 동쪽으로 나아간다" % World.key_text(two) if wd.now() < two else "두 곳을 얻으면 남은 성을 에워싸 둔 채 동쪽으로 나아간다")
		_foot(v, "기한 %s · %s" % [World.key_text(wd.deadline()), wd.word("lose")])
		return
	v.add_child(m._lbl("목표 — 제후를 모아 팽성으로", 25, Game.INK, Game.font_bold))
	var lo: bool = wd.is_mine("luoyang")
	_row(v, lo, "낙양을 얻는다", "얻음" if lo else wd.fname(wd.owner("luoyang")))
	var spring: bool = wd.now() >= wd.day([-205, 3])
	_row(v, spring, "항우가 제나라에 묶이는 봄", "왔다" if spring else "%d달 남음" % (wd.day([-205, 3]) - wd.now()))
	var gs := Acts.guests(wd)
	_row(v, not gs.is_empty(), "함께 갈 제후 [b]%d[/b]" % gs.size(), "하나마다 군사 +%s" % Rules.fmt(Acts.GUEST))
	if not gs.is_empty():
		_foot(v, " · ".join(PackedStringArray(gs)), Color(GREEN))
	var why := Acts.march_why(wd)
	var b: Button = m._btn("동벌초 東伐楚 — 팽성으로 간다", func() -> void: dlg_march(), m.SIDE_W - 60, why)
	b.add_theme_stylebox_override("normal", m._flat(Game.HAN, Game.INK, 2, 16, 9))
	b.add_theme_color_override("font_color", Game.PAPER)
	b.add_theme_color_override("font_focus_color", Game.PAPER)
	v.add_child(b)
	if why != "":
		_foot(v, why)
	_foot(v, "팽성에 가지 않으면 %s · %s" % ["항우가 이번 달에 온다" if Acts.months_left(wd) <= 0 else "%d달 뒤 항우가 스스로 온다" % Acts.months_left(wd), wd.word("lose")])


func _foot(v: Control, t: String, col: Color = Game.INK3) -> void:
	v.add_child(m._lbl(t, 20, col, null, m.SIDE_W - 60))


## 위 띠의 오른쪽: 남은 달(막마다 다른 뜻). [글, 풀이, 얼마 안 남았는가]
func left() -> Array:
	var wd := w()
	if Lords.on(wd):
		return m.realm.left()
	if wd.deadline() != 0:
		var n := wd.deadline() - wd.now()
		return ["남은 %d달" % n, "한 턴은 한 달. 기한 %s까지 %d달 남았다." % [World.key_text(wd.deadline()), n], n <= 6]
	var k := Acts.months_left(wd)
	if k >= 0:
		return ["항우가 오기까지 %d달" % k, "한 턴은 한 달. 팽성으로 가지 않으면 %d달 뒤 항우가 제나라를 누르고 스스로 온다." % k, k <= 3]
	return ["", "한 턴은 한 달.", false]


# ---------- 동벌초 ----------
func dlg_march() -> void:
	var wd := w()
	var h := Acts.host(wd)
	var root: VBoxContainer = m._dialog("", 1640, m._close_dialog)
	var row: HBoxContainer = m._hbox(root, 26)
	row.add_child(m._versus_side("liubang", true, true, wd.player))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.custom_minimum_size = Vector2(980, 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	row.add_child(m._versus_side("xiangyu", false, true, "chu"))
	v.add_child(m._lbl("동벌초", 64, Game.HAN, Game.font_brush))
	v.add_child(m._lbl("항우는 제나라 성양에 묶여 있고, 팽성에는 지키는 군사가 거의 없다. 제후들과 함께 그 도읍으로 들어간다.", 24, Game.INK2, null, 960))
	m._hline(v)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 40)
	v.add_child(g)
	var a := VBoxContainer.new()
	a.custom_minimum_size = Vector2(460, 0)
	a.add_theme_constant_override("separation", 3)
	g.add_child(a)
	a.add_child(m._rich("[color=%s][b]한 %s명[/b][/color]" % [RED, Rules.fmt(int(h.n))], 30))
	a.add_child(m._rich("[color=%s]땅마다 열에 여섯이 떠난다 · 군량 %s석[/color]" % [GRAY, Rules.fmt(int(h.n * Acts.FOOD))], 22))
	var gs: Array = h.guests
	a.add_child(m._rich("함께 가는 제후 [b]%d[/b]" % gs.size(), 24))
	a.add_child(m._lbl(" · ".join(PackedStringArray(gs)) if not gs.is_empty() else "아직 아무도 따라나서지 않았다", 22, Color(GREEN) if not gs.is_empty() else Game.INK3, null, 460))
	var b := VBoxContainer.new()
	b.custom_minimum_size = Vector2(460, 0)
	b.add_theme_constant_override("separation", 3)
	g.add_child(b)
	b.add_child(m._rich("[color=%s][b]돌아올 항우의 군사 %s명[/b][/color]" % [GREEN, Rules.fmt(CHU_MEN)], 30))
	b.add_child(m._lbl("역사의 유방은 오십육만으로 팽성에 들어갔다가, 새벽에 돌아온 삼만에게 하루 만에 무너졌다.", 22, Game.INK3, null, 460))
	m._hline(v, 0.2)
	v.add_child(m._rich("[b]이기러 가는 싸움이 아니라, 몇이나 데리고 돌아오느냐의 싸움입니다.[/b]", 26, 960))
	var s := Acts.auto_saved(wd)
	v.add_child(m._rich("맡기면 [b]약 %s명[/b]이 살아 돌아온다 [color=%s](열에 %d)[/color]  ·  직접 싸우면 열에 둘에서 여덟까지, 손에 달렸다" % [Rules.fmt(int(h.n * s)), GRAY, roundi(s * 10.0)], 24, 960))
	v.add_child(m._rich("[color=%s]살아온 군사와 제후들의 군사(한 사람마다 %s명)가 형양에 서고, 팽성의 보물도 얼마간 실어 낸다. 다녀오면 3막 「형양」이 열린다.[/color]" % [GRAY, Rules.fmt(Acts.GUEST)], 22, 960))
	var hb: HBoxContainer = m._hbox(v, 14)
	var no := Acts.march_why(wd)
	hb.add_child(m._btn("직접 싸운다 (유방)", func() -> void: _go("direct"), 300, no))
	hb.add_child(m._btn("맡긴다", func() -> void: _go("auto"), 200, no))
	hb.add_child(m._btn("아직은", m._close_dialog, 180))
	m._focus_first(hb)
	Game.sfx("gong", -10.0)


func _go(mode: String) -> void:
	var wd := w()
	if Acts.march_why(wd) != "":
		m._do({"ok": false, "msg": Acts.march_why(wd)})
		return
	m._close_dialog()
	if mode == "direct":
		var s := march_setup()
		if m.quiet:
			m.direct_battle.emit(s, {"kind": "march"})
		else:
			m.interlude.emit("march", s, {"kind": "march"})
		return
	home(Acts.march(wd, Acts.auto_saved(wd)))


## 전투 장면에 넘길 설정: 열전의 팽성을 이 판의 사람들로
func march_setup() -> Dictionary:
	var wd := w()
	var h := Acts.host(wd)
	var s := Story.cfg_of("pengcheng")
	# 곁에 설 세 사람: 그날 곁에 있던 사람부터, 없으면 이름 높은 장수
	var with := []
	for cid in ["xiahouying", "zhangliang", "guanying", "fankuai", "zhoubo", "caoshen", "chenping", "lujia"]:
		if with.size() < 3 and wd.chars.has(cid) and wd.active(cid) and wd.chars[cid].faction == wd.player:
			with.append(cid)
	var relics := {}
	for cid in ["liubang"] + with:
		var rs := Encounters.relics_of(wd, cid)
		if not rs.is_empty():
			relics["hero" if cid == "liubang" else cid] = rs.duplicate()
	s.merge({"us_troops": int(h.n), "us_train": float(h.train), "them_troops": CHU_MEN, "allies": with, "relics": relics, "close": Talks.close(wd, with + ["liubang"]),
		"guests": h.guests, "campaign": true, "when": "기원전 %d년 %d월" % [-wd.year, wd.month]}, true)
	return s


## 싸움에서 돌아왔다(result가 비었으면 그만두고 나온 것 — 맡긴 셈)
func back(result: Dictionary) -> void:
	var wd := w()
	if result.is_empty():
		var r := Acts.march(wd, Acts.auto_saved(wd))
		wd.flags["act_show"] = "act3"
		home(r)
		return
	home(Acts.march(wd, float(result.get("saved", 0.5 if result.get("win", false) else 0.2)), String(result.get("grade", "병"))))


## 다녀온 뒤의 창: 몇이 돌아왔는가
func home(r: Dictionary) -> void:
	if not r.get("ok", false):
		m._do(r)
		m._pump()
		return
	if not m.quiet:
		w().save_month()          # 큰 싸움을 치르고 왔으니 바로 적어 둔다
	m.refresh()
	var v: VBoxContainer = m._dialog("형양까지 물러났다", 1120)
	var row: HBoxContainer = m._hbox(v, 28)
	var ld := VBoxContainer.new()
	ld.custom_minimum_size = Vector2(660, 0)
	ld.add_theme_constant_override("separation", 8)
	row.add_child(ld)
	var live := int(r.n) - int(r.lost)
	ld.add_child(m._rich("팽성에 들어간 %s명 가운데 [b][color=%s]%s명[/color][/b]이 살아 돌아왔다." % [Rules.fmt(int(r.n)), GREEN, Rules.fmt(live)], 27, 660))
	if not r.guests.is_empty():
		ld.add_child(m._rich("함께 갔던 제후들의 군사 [b]%s명[/b]이 우리 깃발 아래 섰다.\n[color=%s]%s[/color]" % [Rules.fmt(int(r.back) - live), GRAY, " · ".join(PackedStringArray(r.guests))], 24, 660))
	ld.add_child(m._rich("팽성에서 실어 낸 보물 [b]%s금[/b]" % Rules.fmt(int(r.gold)), 24, 660))
	m._hline(ld, 0.2)
	if String(r.get("grade", "")) == "정":
		ld.add_child(m._lbl("유방은 정신을 잃은 채 하후영의 수레에 실려 간신히 빠져나왔다.", 23, Game.INK2, null, 660))
	ld.add_child(m._lbl("따라나섰던 왕들은 하나둘 초의 편으로 돌아섰다. 군사를 거두어 멈춘 곳이 형양이다.", 23, Game.INK3, null, 660))
	row.add_child(m._bust_named("liubang", 330, 430, true))
	var go: Button = m._btn("형양으로", func() -> void:
		m._close_dialog()
		m._pump(), 300)
	var hb: HBoxContainer = m._hbox(v, 14)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(go)
	m._focus_first(hb)


## 사진·시험용: 이 판을 n막의 처음으로 데려간다(2막 = 관중과 낙양을 얻은 기원전 205년 봄, 3막 = 팽성에 맡기고 다녀온 뒤)
func demo(n: int) -> void:
	var wd := w()
	if wd.act == 1 and n >= 2:
		for pid in ["chencang", "haozhi", "feiqiu", "xianyang", "yueyang", "gaonu", "luoyang"]:
			if wd.is_mine(pid):
				continue
			var was := wd.owner(pid)
			Events._evict(wd, pid, was)
			BattleCalc.change_owner(wd, pid, wd.player)
			BattleCalc.check_faction(wd, was)
			wd.provs[pid].troops = 9000
			wd.provs[pid].support = 52.0
		for f in ["henan_joined", "zhanger_here", "wei_ally"]:
			wd.flags[f] = true
		if wd.now() < World.key(-205, 3):
			wd.year = -205
			wd.month = 3
		for _i in 3:
			Events.check(wd)
			m._auto_events()
	if wd.act == 2 and n >= 3:
		Acts.march(wd, 0.5)
		m._auto_events()


# ---------- 막이 바뀔 때 ----------
## 아직 보여 주지 않은 막이 있으면 보여 준다. 화면을 넘겨주었으면 true(지도는 그림자극 뒤에 새로 열린다)
func turn() -> bool:
	var wd := w()
	if not wd.flags.has("act_show"):
		return false
	var id: String = String(wd.flags["act_show"])
	wd.flags.erase("act_show")
	if wd.act >= 2 and wd.start_id == "hanzhong":
		var names := Album.close_act(wd)
		if not names.is_empty() and not m.quiet:
			var said := names.map(func(x): return "「%s」" % Album.name_info(x).get("name", x))
			m._toast("기록첩에 적힌 이 판의 이름 — %s" % " ".join(PackedStringArray(said)))
	if m.quiet:
		return false
	wd.flags["act_card"] = wd.act
	if id == "act4":
		card()
		return false
	m.interlude.emit(id, {}, {})
	return true


## 큰 글씨: "삼막 · 형양" — 저절로 사라지고 누를 것이 없다. 보여 주었으면 true
func card() -> bool:
	var wd := w()
	if not wd.flags.has("act_card") or m.quiet or Lords.on(wd):
		return false
	var n := clampi(int(wd.flags["act_card"]), 1, 4)
	wd.flags.erase("act_card")
	letters([["%s막  %s" % [["", "일", "이", "삼", "사"][n], Acts.SEALS[n]], 40, Game.HAN, Game.font_title], [Acts.NAMES[n], 150, Game.INK, Game.font_brush], [TELL[n], 30, Game.INK, Game.font_bold]])
	return true


## 지도 위에 저절로 떴다가 사라지는 큰 글씨: 줄마다 [글, 크기, 색, 글꼴]
func letters(lines: Array) -> void:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.anchor_right = 1.0
	box.offset_right = -m.SIDE_W
	box.offset_top = 250.0
	box.add_theme_constant_override("separation", -8)
	m.add_child(box)
	m.move_child(box, m.dlg_layer.get_index())
	for q in lines:
		var l: Label = m._lbl(q[0], q[1], q[2], q[3], 0.0, HORIZONTAL_ALIGNMENT_CENTER)
		l.add_theme_constant_override("outline_size", 22 if int(q[1]) > 100 else 12)
		l.add_theme_color_override("font_outline_color", Color(Game.PAPER, 0.92))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(l)
	box.modulate.a = 0.0
	var tw := box.create_tween()
	tw.tween_property(box, "modulate:a", 1.0, 0.6)
	tw.tween_interval(2.6)
	tw.tween_property(box, "modulate:a", 0.0, 0.9)
	tw.tween_callback(box.queue_free)
	Game.sfx("drum", -7.0, 0.8)
