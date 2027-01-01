## 벼슬과 책사의 귀띔을 그리는 곳(12/29 운영자). 규칙은 court.gd · advice.gd에 있고, 천하 지도 화면(map_screen.gd)이 부른다.
class_name CourtView
extends RefCounted

const RED := "#B3261E"
const GRAY := "#6B645B"
const GREEN := "#2F6F62"
const AMBER := "#9A6B12"
const MOOD := {"good": GREEN, "warn": RED, "": "#8A7A5C"}
const STAT := {"int": "지략", "pol": "정치", "str": "무력", "cha": "매력"}

var m                            # 천하 지도 화면
var _more := false               # 벼슬 창: 앉힐 수 있는 사람을 모두 펼쳤는가


func _init(screen) -> void:
	m = screen


func w() -> World:
	return m.w


# ---------- 오른쪽 나라 칸 ----------
## 여섯 자리를 한 줄로: 얼굴과 이름. 누르면 벼슬 창
func seats(side: Control) -> void:
	var g := GridContainer.new()
	g.columns = 6
	g.add_theme_constant_override("h_separation", 6)
	side.add_child(g)
	var wide: float = (m.SIDE_W - 60.0 - 30.0) / 6.0
	for seat in Court.ORDER:
		g.add_child(_cell(seat, wide))
	if Court.holder(w(), "advisor") == "":
		var b: Button = m._btn("책사 자리가 비었다 — 눌러서 모시기", func() -> void: dlg("advisor"), m.SIDE_W - 60.0)
		b.add_theme_color_override("font_color", Game.HAN)
		side.add_child(b)


func _cell(seat: String, wide: float) -> Button:
	var wd := w()
	var cid := Court.holder(wd, seat)
	var d: Dictionary = Court.SEATS[seat]
	var b := Button.new()
	b.custom_minimum_size = Vector2(wide, 96)
	b.tooltip_text = ("%s %s — %s" % [d.name, wd.cname(cid), Court.gain_text(seat, Court.gain(wd.chars[cid], seat))]) if cid != "" else "%s 자리가 비었다 — %s" % [d.name, d.does]
	for st in [["normal", Color(Game.INK4, 0.5)], ["hover", Game.GOLD], ["pressed", Game.GOLD], ["focus", Game.GOLD]]:
		b.add_theme_stylebox_override(st[0], m._flat(Color(Game.PAPER, 0.55 if cid != "" else 0.2), st[1], 1 if st[0] == "normal" else 3, 2, 2))
	b.pressed.connect(func() -> void: dlg(seat))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var c := CenterContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(0, 60)
	v.add_child(c)
	if cid != "":
		c.add_child(m._face(cid, 58.0))
	else:
		var s: Label = m._lbl(d.seal, 40, Color(Game.HAN if seat == "advisor" else Game.INK4, 0.75), Game.font_title)
		c.add_child(s)
	var n: Label = m._lbl(d.name, 18, Game.INK2 if cid != "" else Game.INK3)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(n)
	return b


## 책사가 이번 달에 권하는 일 셋. 누르면 그대로 하거나, 알맞게 채운 창이 열린다
func counsel(side: Control) -> void:
	var wd := w()
	var who := Advice.who(wd)
	if who == "":
		return
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", m._flat(Color("#F3E4C6", 0.75), Color(GREEN), 4, 12, 10, [4, 0, 0, 0]))
	side.add_child(pc)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	pc.add_child(box)
	var row: HBoxContainer = m._hbox(box, 12)
	row.add_child(m._face(who, 72.0, Color(GREEN), 3.0))
	var list := Advice.plan(wd)
	var open := Advice.opening(wd, "plan") if not list.is_empty() else "이번 달은 이만하면 되었습니다. 달을 넘기시지요."
	var said := Advice.word(wd)
	if not said.is_empty() and Game.voice_text(said[0], said[1]) != "":
		open = Game.voice_text(said[0], said[1])
	var t: RichTextLabel = m._rich("[color=%s]책사[/color] [b]%s[/b]\n“%s”" % [GRAY, wd.cname(who), open], 22, m.SIDE_W - 60.0 - 24.0 - 88.0)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(t)
	for x in list:
		box.add_child(_item(x))


func _item(x: Dictionary) -> Control:
	var wide: float = m.SIDE_W - 60.0 - 24.0
	var act: Dictionary = x.do
	var t: RichTextLabel = m._rich("[b]%s[/b]\n[color=%s]%s[/color]%s" % [x.text, GRAY, x.why, "\n[color=%s][b]▶ %s[/b][/color]" % [RED, x.label] if not act.is_empty() else ""], 21, wide - 18.0)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if act.is_empty():
		return t
	# 단추가 글의 높이만큼 자라게: 여백 칸 안에 글을 넣고, 단추는 그 뒤에 깐다
	var holder := MarginContainer.new()
	var b := Button.new()
	b.name = "Heed"
	for st in [["normal", Color(Game.INK4, 0.55), 1], ["hover", Game.GOLD, 3], ["pressed", Game.GOLD, 3], ["focus", Game.GOLD, 3]]:
		b.add_theme_stylebox_override(st[0], m._flat(Color(Game.PAPER, 0.8), st[1], st[2], 2, 2))
	b.pressed.connect(func() -> void: heed(x))
	holder.add_child(b)
	var mc := MarginContainer.new()
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in ["margin_left", "margin_right"]:
		mc.add_theme_constant_override(k, 9)
	for k in ["margin_top", "margin_bottom"]:
		mc.add_theme_constant_override(k, 5)
	mc.add_child(t)
	holder.add_child(mc)
	return holder


## 귀띔대로 한다
func heed(x: Dictionary) -> void:
	var wd := w()
	var d: Dictionary = x.do
	match d.do:
		"attack":
			m._chips_at.clear()
			var maxt := mini(int(wd.provs[d.from].troops), int(float(wd.grain()) / Rules.GRAIN_PER_TROOP))
			m._select(d.from)
			m._attack_build(d.from, d.to, {"leader": d.leader, "lieuts": (d.lieuts as Array).duplicate(), "troops": d.troops}, maxt)
		"call":
			m._select(d.pid)
			m._dlg_build(d.pid)
		"visit":
			m.gv._visit(d.who)
		"recruit":
			m._persuade(d.by, d.who, Orders.recruit_chance(wd, d.by, d.who))
		"promise":
			m.heg._ask_promise(d.who)
		"raid":
			m.heg.raid(d.pid)
		"finale":
			m.heg.dlg_finale()
		"march":
			m.acts.dlg_march()
		_:
			var by: String = d.get("by", "")
			if d.do == "gift":
				m._close_dialog()
				m.gifts.hand(d.who, d.what)
				return
			if d.do == "reward":
				Game.sfx("coin", -6.0)
			m._do(Advice.run(wd, d), true, by)


# ---------- 창 안의 귀띔 한 줄 ----------
## 책사의 얼굴과 한마디가 들어갈 자리(책사가 없으면 아무것도 만들지 않고 null). 글은 tell로 바꾼다
func strip(parent: Control, wide: float, say: Dictionary = {}) -> Control:
	var who := Advice.who(w())
	if who == "":
		return null
	var pc := PanelContainer.new()
	pc.name = "Counsel"
	parent.add_child(pc)
	var row: HBoxContainer = m._hbox(pc, 14)
	row.add_child(m._face(who, 62.0, Game.INK3, 2.0))
	var t: RichTextLabel = m._rich("", 23, wide - 62.0 - 14.0 - 24.0)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(t)
	pc.set_meta("t", t)
	tell(pc, say)
	return pc


## 귀띔 줄이 들어가는 창은 굴리는 칸을 그만큼 낮춘다(창이 화면을 넘지 않게)
func room(h: float) -> float:
	return h - 86.0 if Advice.who(w()) != "" else h


func tell(pc: Control, say: Dictionary) -> void:
	if pc == null:
		return
	pc.visible = not say.is_empty()
	if say.is_empty():
		return
	var col: String = MOOD.get(say.get("mood", ""), MOOD[""])
	pc.add_theme_stylebox_override("panel", m._flat(Color("#F3E4C6", 0.7), Color(col), 5, 12, 6, [5, 0, 0, 0]))
	var t: RichTextLabel = pc.get_meta("t")
	t.text = "[color=%s]책사 %s[/color]  [b][color=%s]“%s”[/color][/b]%s" % [GRAY, w().cname(Advice.who(w())), col if say.get("mood", "") != "" else "#1E1C1A", say.text,
		"\n[color=#3A342C]%s[/color]" % say.why if String(say.get("why", "")) != "" else ""]


# ---------- 벼슬 창 ----------
func dlg(seat: String = "advisor") -> void:
	var wd := w()
	if seat == "":
		seat = "advisor"
	var v: VBoxContainer = m._dialog("", 1420, func() -> void: _shut())
	var head: HBoxContainer = m._hbox(v, 18)
	head.add_child(m._lbl("벼슬", 56, Game.INK, Game.font_brush))
	var hl: RichTextLabel = m._rich("한 사람에 한 자리 · [b][color=%s]할 일을 쓰지 않는다[/color][/b] · 처음 받으면 충성 +%d, 거두면 −%d" % [GREEN, Court.FIRST, Court.STRIP], 23, 1000)
	hl.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(hl)
	m._hline(v)
	var body: HBoxContainer = m._hbox(v, 26)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	body.add_child(lv)
	for s in Court.ORDER:
		lv.add_child(_seat_row(s, s == seat))
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	rv.custom_minimum_size.x = 700
	body.add_child(rv)
	_pick(rv, seat)
	m._hline(v)
	var foot: HBoxContainer = m._hbox(v, 14)
	var gaps := Court.empty_seats(wd)
	foot.add_child(m._btn("빈자리 %d곳을 알맞게 채운다" % gaps.size() if not gaps.is_empty() else "빈자리가 없다", func() -> void:
		var n := Court.fill(wd)
		Game.sfx("gong", -10.0)
		m.refresh()
		m._toast("벼슬 %d자리를 채웠다" % n if n > 0 else "맡길 만한 사람이 더 없다", n == 0)
		dlg(seat), 380.0, "" if not gaps.is_empty() else "여섯 자리가 다 찼다"))
	foot.add_child(m._btn("닫기", func() -> void: _shut(), 200.0))
	m._focus_first(rv)


func _shut() -> void:
	m._close_dialog()
	m.refresh()


func _seat_row(seat: String, on: bool) -> Button:
	var wd := w()
	var cid := Court.holder(wd, seat)
	var d: Dictionary = Court.SEATS[seat]
	var b := Button.new()
	b.custom_minimum_size = Vector2(620, 92)
	for st in [["normal", Game.HAN if on else Color(Game.INK4, 0.6), 3 if on else 1], ["hover", Game.GOLD, 3], ["pressed", Game.GOLD, 3], ["focus", Game.GOLD, 3]]:
		b.add_theme_stylebox_override(st[0], m._flat(Color("#F3E4C6") if on else Color(Game.PAPER, 0.6), st[1], st[2], 8, 4))
	b.pressed.connect(func() -> void:
		_more = false
		dlg(seat))
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	h.add_theme_constant_override("separation", 14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var seal: Label = m._lbl(d.seal, 40, Game.PAPER, Game.font_title)
	seal.add_theme_stylebox_override("normal", m._flat(Game.HAN if cid != "" else Color(Game.INK4, 0.8), Game.INK, 0, 9, 2))
	seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(seal)
	if cid != "":
		var f: Control = m._face(cid, 74.0)
		f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(f)
	var line := "[b]%s[/b]  %s" % [d.name, "[b]%s[/b]" % wd.cname(cid) if cid != "" else "[color=%s]비었다[/color]" % (RED if not (seat == "general" and Court.shut_general(wd)) else GRAY)]
	line += "\n[color=%s]%s[/color]" % [GREEN if cid != "" else GRAY, Court.gain_text(seat, Court.gain(wd.chars[cid], seat)) if cid != "" else d.does]
	var t: RichTextLabel = m._rich(line, 23, 440.0)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(t)
	return b


## 고른 자리에 앉힐 사람들: 알맞은 차례로, 앉히면 얼마나 되는지와 함께
func _pick(rv: VBoxContainer, seat: String) -> void:
	var wd := w()
	var d: Dictionary = Court.SEATS[seat]
	var now := Court.holder(wd, seat)
	rv.add_child(m._rich("[b]%s[/b] — %s   [color=%s](%s 본다)[/color]" % [d.name, d.does, GRAY, World.eul(String(STAT.get(d.stat, d.stat)))], 26, 700.0))
	if seat == "advisor":
		rv.add_child(m._rich("[color=%s]달마다 할 만한 일을 짚어 주고, 출병 · 등용 · 계략 창에서 한마디씩 거든다. 지략 %d부터 더 나은 수를 셈하고, %d부터 숨은 것까지 본다.[/color]" % [GRAY, Advice.KEEN, Advice.DEEP], 21, 700.0))
	var list := Court.fit(wd, seat)
	if list.is_empty():
		var why := "앉힐 수 있는 사람이 없다"
		if seat == "general" and Court.shut_general(wd):
			why = "단을 쌓아 대장을 모시는 날까지 비워 둔다."
		rv.add_child(m._lbl(why, 24, Game.INK3, null, 700.0))
		return
	var top := list if _more else list.slice(0, 10)
	var area: HFlowContainer = m._chip_area(rv, 440.0, "seat")
	for cid in top:
		var c: String = cid
		var was := Court.seat_of(wd, cid)
		var txt := "%s %s\n%s" % [wd.cname(cid), "%s%d" % [String(STAT.get(d.stat, "")).left(1), Court.worth(wd.chars[cid], seat)], _brief(seat, Court.gain(wd.chars[cid], seat))]
		var chip: Button = m._face_chip(cid, txt, cid == now, func() -> void: _give(seat, c))
		chip.tooltip_text = "지금은 %s — 앉히면 그 자리가 빈다" % Court.SEATS[was].name if was != "" and was != seat else Court.gain_text(seat, Court.gain(wd.chars[cid], seat))
		if was != "" and was != seat:
			chip.modulate.a = 0.72
		area.add_child(chip)
	if list.size() > 10:
		area.add_child(m._chip("접기" if _more else "그 밖에 %d명" % (list.size() - 10), false, func() -> void:
			_more = not _more
			dlg(seat)))
	if now != "":
		rv.add_child(m._btn("%s에게서 벼슬을 거둔다 (충성 −%d)" % [wd.cname(now), Court.STRIP], func() -> void:
			Court.dismiss(wd, seat)
			m.refresh()
			dlg(seat), 360.0))


func _brief(seat: String, v: float) -> String:
	match seat:
		"advisor":
			return "계략 +%d%%" % roundi(v * 100.0)
		"chancellor":
			return "돈 · 곡식 +%d%%" % roundi(v * 100.0)
		"general":
			return "힘 +%d%%" % roundi(v * 100.0)
		"granary":
			return "군량 −%d%%" % roundi(v * 100.0)
		"censor":
			return "충성 +%d" % roundi(v)
		"coach":
			return "훈련 +%.1f" % v
	return ""


## 앉힌다: 북소리와 함께 그 사람의 한마디
func _give(seat: String, cid: String) -> void:
	var wd := w()
	if Court.holder(wd, seat) == cid:
		return
	var res := Court.appoint(wd, seat, cid)
	if not res.ok:
		m._toast(res.msg, true)
		return
	Game.sfx("gong", -10.0)
	m.refresh()
	dlg(seat)
	m._toast("%s %s 삼았다" % [World.eul(wd.cname(cid)), World.ro(Court.SEATS[seat].name)])
	if not m.quiet:
		Game.voice(cid, "ok", 2)
