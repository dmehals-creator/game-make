class_name GiftsView
extends RefCounted
## 보물을 건네는 화면(규칙은 gifts.gd): 얻은 자리에서 바로 고르는 얼굴 줄(pick), 곳간과 지닌 사람을 한 장에 보는 창(dlg),
## 나라 칸과 명부의 작은 단추. 천하 지도 화면(map_screen.gd)이 부른다. 할 일을 쓰지 않는다.

const RelicArt = preload("res://src/ui/relic_art.gd")
const Bout = preload("res://src/battle/bout.gd")
const COL := Color("#7A3B6B")
const GREEN := "#2F6F62"
const GRAY := "#6B645B"
const RED := "#B3261E"

var m                                  # 천하 지도 화면
var _said := []                        # 방금 받은 사람 [사람, 한마디, 작은 글]


func _init(screen) -> void:
	m = screen


func w() -> World:
	return m.w


## 칸 하나의 네 모습
func _dress(b: Button, line: Color, on := false) -> void:
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_stylebox_override("normal", m._flat(Color("#F3E4C6") if on else Color(Game.PAPER, 0.6), line, 3 if on else 2, 6, 4))
	for st in ["hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, m._flat(Color("#F3E4C6") if st != "focus" else Color(0, 0, 0, 0), Game.GOLD, 3, 6, 4))
	b.add_theme_stylebox_override("disabled", m._flat(Color(Game.INK4, 0.16), Color(Game.INK4, 0.4), 1, 6, 4))


func _line(parent: Control, t: String, sz: int, col: Color, f: Font = null, wide := 0.0) -> void:
	var l: Label = m._lbl(t, sz, col, f, 0.0, HORIZONTAL_ALIGNMENT_CENTER)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wide > 0.0:
		l.clip_text = true
		l.custom_minimum_size.x = wide
	parent.add_child(l)


## 어울림의 도장: 合 어울리는 사람 · 知 이 물건을 알아보는(인연이 있는) 사람
func _mark(cid: String, rid: String) -> String:
	return "知" if Gifts.own(cid, rid) else ("合" if Gifts.suits(w(), cid, rid) else "")


func _seal(b: Control, t: String, at: Vector2) -> void:
	if t == "":
		return
	var s: Label = m._lbl(t, 22, Game.PAPER, Game.font_title)
	s.add_theme_stylebox_override("normal", m._flat(Game.HAN if t == "合" else COL, Game.HAN, 0, 4, 0))
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.position = at
	b.add_child(s)


# ---------- 얻은 자리에서 바로 ----------
## 네 사람까지: 다녀온 사람과, 가장 줄 만한 사람들. done(사람) — ""이면 곳간에 둔다
func pick(parent: Control, rid: String, first: String, done: Callable) -> void:
	var wd := w()
	var who := Gifts.ranked(wd, rid)
	var show := who.slice(0, 4)
	if first in who and not first in show:
		show[-1] = first
	parent.add_child(m._rich("[b]누구에게 줄까[/b]  [color=%s]%s %d부터 어울린다(충성 +%d, 능력이 반 더)[/color]" % [GRAY, Encounters.STAT_NAMES[Encounters.relic(rid).fit], Gifts.SUIT, Gifts.FIT], 22, 660))
	var row: HBoxContainer = m._hbox(parent, 8)
	var lead: Button = null
	for x in show:
		var cid: String = x
		var b := Button.new()
		b.custom_minimum_size = Vector2(158, 176)
		_dress(b, Game.HAN if cid == show[0] else Color(Game.INK4, 0.7))
		b.tooltip_text = "%s — 충성 %d · %s" % [wd.cname(cid), int(wd.chars[cid].loyalty), Gifts.stats_text(Gifts.stats(wd, cid, rid))]
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
		v.add_theme_constant_override("separation", -1)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var f: Portrait = m._face(cid, 80.0)
		f.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(f)
		_line(v, wd.cname(cid), 21, Game.INK, Game.font_bold)
		var up := Gifts.loyal(wd, cid, rid)
		_line(v, "충성 +%d" % up if up > 0 else ("임금" if wd.is_lord(cid) else "충성이 가득하다"), 18, Color(GREEN) if up > 0 else Game.INK3)
		_line(v, Gifts.stats_text(Gifts.stats(wd, cid, rid)), 17, Game.INK2, null, 144)
		_seal(b, _mark(cid, rid), Vector2(8, 8))
		b.pressed.connect(func() -> void: done.call(cid))
		row.add_child(b)
		if lead == null:
			lead = b
	var keep: Button = m._btn("곳간에 둔다", func() -> void: done.call(""), 240)
	keep.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	keep.tooltip_text = "나라 칸과 명부, 상 주는 창에서 언제든 건넬 수 있다."
	parent.add_child(keep)
	(lead if lead != null else keep).call_deferred("grab_focus")


## 건네고 알린다. 창을 닫은 뒤에 부른다
func hand(cid: String, rid: String) -> void:
	var r := Gifts.give(w(), cid, rid)
	m.refresh()
	if not r.ok:
		m._toast(r.msg, true)
		return
	Game.sfx("coin", -8.0, 0.8)
	m.gv._tell(cid, r.say, "「%s」 · %s" % [Gifts.name_of(rid), r.gain], 5.5)


# ---------- 나라 칸 ----------
## 곳간에 보물이 남아 있을 때만
func vault_btn(side: Control) -> void:
	var wd := w()
	if wd.vault.is_empty() or wd.ended != "":
		return
	var rid: String = wd.vault[0]
	var b: Button = m._btn("", func() -> void: dlg(), m.SIDE_W - 60.0)
	b.custom_minimum_size.y = 74
	_dress(b, COL)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	h.add_child(RelicArt.make(Encounters.relic(rid).get("pic", ""), 48.0))
	var t := "[b]곳간의 보물[/b]  %s%s\n[color=%s]누구에게 줄까[/color]" % [Gifts.name_of(rid), " 밖에 %d가지" % (wd.vault.size() - 1) if wd.vault.size() > 1 else "", GRAY]
	var r: RichTextLabel = m._rich(t, 20, m.SIDE_W - 150.0)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(r)
	side.add_child(b)


# ---------- 명부의 자세한 칸 ----------
## 그 사람이 지닌 보물들과, 건네고 돌려받는 단추(우리 사람만)
func rows(parent: Control, cid: String, wide: float) -> void:
	var wd := w()
	var ours: bool = wd.active(cid) and wd.chars[cid].faction == wd.player and wd.ended == ""
	for x in Encounters.relics_of(wd, cid):
		var rid: String = x
		var r := Encounters.relic(rid)
		var h: HBoxContainer = m._hbox(parent, 12)
		h.add_child(RelicArt.make(r.get("pic", ""), 62.0))
		var st := Gifts.stats_text(wd.chars[cid].get("gifts", {}).get(rid, r.get("stats", {})))
		var l: RichTextLabel = m._rich("[b][color=#7A3B6B]%s[/color][/b]%s\n%s" % [r.get("name", ""), " · " + st if st != "" else "", r.get("desc", "")], 20, wide - 74.0 - (112.0 if ours else 0.0))
		h.add_child(l)
		if ours:
			var b: Button = m._btn("옮긴다", func() -> void: dlg(rid), 100)
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(b)
	if ours and not wd.vault.is_empty() and Gifts.can_hold(wd, cid) == "":
		parent.add_child(m._btn("보물을 건넨다 (곳간에 %d)" % wd.vault.size(), func() -> void: dlg("", cid), wide))


## 일기토와 설전에서 이 보물이 하는 일. 들판의 싸움에서 하는 일은 보물의 풀이(desc)에 있다
const HOLD := {"night_sword": "손에 쥐고 나선다", "fuchai_spear": "손에 쥐고 나선다", "bolang_hammer": "손에 쥐고 나선다", "ba_shield": "들고 나선다", "black_horse": "타고 나선다", "tiger_skin": "안장에 깔고 나선다", "white_silk": "두르고 나선다", "horn_bow": "돌아서며 당긴다"}


static func uses(rid: String) -> String:
	var g: Dictionary = Bout.GEAR.get(rid, {})
	var t: Dictionary = Contest.talk().tools.get(rid, {})
	var how := [HOLD.get(rid, ""), g.get("say", "")].filter(func(s): return s != "")
	var duel := "쓰이지 않는다" if how.is_empty() else " · ".join(PackedStringArray(how))
	var talk := "쓰이지 않는다" if t.is_empty() else (String(t.do) + (" · 그 뒤로 속마음이 보인다" if t.get("eye", false) else " · 한 판에 한 번, 어떤 말에도 통한다"))
	return "[b][color=%s]일기토[/color][/b] %s      [b][color=%s]설전[/color][/b] %s" % [RED, duel, GREEN, talk]


# ---------- 한 장에 보는 창 ----------
## rid = 고른 보물(비우면 곳간의 첫째), who = 먼저 비출 사람
func dlg(rid := "", who := "") -> void:
	var wd := w()
	var list := wd.vault.map(func(r): return [r, ""]) + Gifts.held(wd)
	if list.is_empty():
		m._toast("아직 얻은 보물이 없다", true)
		return
	if not list.any(func(x): return x[0] == rid):
		rid = list[0][0]
		if who != "":          # 이 사람에게 어울리는 것부터
			for x in wd.vault:
				if Gifts.suits(wd, who, x):
					rid = x
					break
	var at := ""
	for x in list:
		if x[0] == rid:
			at = x[1]
	var r := Encounters.relic(rid)
	var v: VBoxContainer = m._dialog("", 1240, m._close_dialog)
	var head: HBoxContainer = m._hbox(v, 18)
	head.add_child(m._lbl("보물 선물", 56, Game.INK, Game.font_brush))
	var hl: RichTextLabel = m._rich("[b][color=%s]할 일을 쓰지 않는다[/color][/b] · 한 사람이 %s까지 · 떠나는 사람은 지닌 채로 떠난다" % [GREEN, ["", "하나", "둘"][Gifts.MOST]], 22, 800)
	hl.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(hl)
	if not _said.is_empty():
		var sh: HBoxContainer = m._hbox(v, 14)
		sh.add_child(m._face(_said[0], 62.0))
		var sl: RichTextLabel = m._rich("[b]%s[/b]  [color=%s]%s[/color]\n“%s”" % [wd.cname(_said[0]), GREEN if _said[3] else RED, _said[2], m._esc(_said[1])], 21, 1060)
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sh.add_child(sl)
		_said = []
	# 보물들: 곳간의 것이 앞에
	var fl := HFlowContainer.new()
	fl.add_theme_constant_override("h_separation", 8)
	fl.add_theme_constant_override("v_separation", 8)
	v.add_child(fl)
	for x in list:
		fl.add_child(_card(x[0], x[1], x[0] == rid, who))
	# 고른 보물
	v.add_child(m._rich("[b][color=#7A3B6B]%s[/color][/b] · %s — %s" % [r.name, Gifts.stats_text(r.stats), r.desc], 22, 1160))
	v.add_child(m._rich(uses(rid), 21, 1160))
	var first: Button = null
	if at != "":
		first = _back(v, rid, at)
	else:
		v.add_child(m._rich("[color=%s][b]%s %d부터 어울린다[/b][/color] — 충성 +%d, 능력이 반 더 붙는다. 그 밖의 사람은 충성 +%d. [color=%s]知는 이 물건을 알아보는 사람(+%d)[/color]" % [RED, Encounters.STAT_NAMES[r.fit], Gifts.SUIT, Gifts.FIT, Gifts.PLAIN, GRAY, Gifts.KNOW], 21, 1160))
		first = _people(v, rid, who, 418.0 - 156.0 * maxi(0, ceili(list.size() / 8.0) - 2))          # 보물이 세 줄이면 사람의 칸을 줄인다(창이 화면을 넘지 않게)
	var foot: HBoxContainer = m._hbox(v, 14)
	foot.alignment = BoxContainer.ALIGNMENT_END
	var shut: Button = m._btn("닫기", m._close_dialog, 200)
	foot.add_child(shut)
	(first if first != null else shut).call_deferred("grab_focus")


func _card(rid: String, at: String, on: bool, who: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(138, 148)
	_dress(b, Game.HAN if on else (COL if at == "" else Color(Game.INK4, 0.6)), on)
	b.tooltip_text = "%s — %s" % [Gifts.name_of(rid), "곳간에 있다" if at == "" else World.i_ga(w().cname(at)) + " 지니고 있다"]
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var art: Control = RelicArt.make(Encounters.relic(rid).get("pic", ""), 84.0)
	art.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(art)
	_line(v, Gifts.name_of(rid), 17 if Gifts.name_of(rid).length() <= 8 else 14, Game.INK, Game.font_bold, 126)
	_line(v, "곳간" if at == "" else w().cname(at), 17, COL if at == "" else Game.INK3, Game.font_bold if at == "" else null, 126)
	b.pressed.connect(func() -> void:
		Game.sfx("ui_move", -8.0)
		dlg(rid, who))
	return b


## 누군가 지닌 보물: 돌려받는 단추
func _back(parent: Control, rid: String, at: String) -> Button:
	var wd := w()
	var h: HBoxContainer = m._hbox(parent, 18)
	h.add_child(m._face(at, 104.0))
	var loy := int(wd.chars[at].loyalty)
	var lord := wd.is_lord(at)
	var l: RichTextLabel = m._rich("[b]%s[/b] 지니고 있다.\n[color=%s]%s[/color]" % [World.i_ga(wd.cname(at)), GRAY,
		"임금의 것은 언제든 내줄 수 있다." if lord else "돌려받으면 마음이 크게 상한다(충성 %d → %d). 붙었던 능력도 함께 빠진다." % [loy, maxi(0, loy - Gifts.TAKEN)]], 23, 640)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	var b: Button = m._btn("곳간에 넣는다" if lord else "돌려받는다 (충성 −%d)" % Gifts.TAKEN, func() -> void:
		var r := Gifts.take(wd, at, rid)
		m.refresh()
		if String(r.get("say", "")) != "":
			_said = [at, r.say, r.gain, false]
		dlg(rid), 300)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(b)
	return b


func _people(parent: Control, rid: String, who: String, tall := 418.0) -> Button:
	var wd := w()
	var all := Gifts.ranked(wd, rid)
	if who in all:
		all.erase(who)
		all.push_front(who)
	var full := wd.chars_of(wd.player).filter(func(x): return not x in all)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	sc.custom_minimum_size.y = minf(tall, 84.0 * ceili((all.size() + full.size()) / 2.0) + 4.0)
	parent.add_child(sc)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 8)
	sc.add_child(g)
	var first: Button = null
	for x in all + full:
		var cid: String = x
		var c: Dictionary = wd.chars[cid]
		var no := Gifts.can_hold(wd, cid)
		var b := Button.new()
		b.custom_minimum_size = Vector2(580, 76)
		b.disabled = no != ""
		_dress(b, Game.HAN if cid == who else Color(Game.INK4, 0.7), cid == who)
		var h := HBoxContainer.new()
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
		h.add_theme_constant_override("separation", 12)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		h.add_child(m._face(cid, 64.0))
		var loy := int(c.loyalty)
		var up := Gifts.loyal(wd, cid, rid)
		var st := Gifts.stats(wd, cid, rid)
		var gain := []
		for k in st:
			gain.append("%s %d → [color=%s][b]%d[/b][/color]" % [Encounters.STAT_NAMES.get(k, k), int(c[k]), GREEN, int(c[k]) + int(st[k])])
		var tail: String = no if no != "" else (" · ".join(PackedStringArray(gain)) if not gain.is_empty() else "능력은 이미 가득하다")
		var t: RichTextLabel = m._rich("[b]%s[/b]   %s\n[color=%s]%s[/color]" % [c.name, "임금" if wd.is_lord(cid) else "충성 [color=%s][b]%d[/b][/color]%s" % [m._col_hex(m._loy_col(loy)), loy, "  →  [color=%s][b]%d[/b][/color]" % [GREEN, loy + up] if up > 0 and no == "" else ""], GRAY, tail], 21, 420)
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(t)
		_seal(b, _mark(cid, rid) if no == "" else "", Vector2(536, 20))
		b.pressed.connect(func() -> void: _give(cid, rid))
		g.add_child(b)
		if first == null and no == "":
			first = b
	return first


func _give(cid: String, rid: String) -> void:
	var r := Gifts.give(w(), cid, rid)
	if not r.ok:
		m._toast(r.msg, true)
		return
	m.refresh()
	Game.sfx("coin", -8.0, 0.8)
	var sub := "「%s」 · %s" % [Gifts.name_of(rid), r.gain]
	if not w().vault.is_empty():          # 아직 남았으면 이어서
		_said = [cid, r.say, sub, true]
		dlg()
		return
	m._close_dialog()
	m._pump()
	if m._dlg == null:
		m.gv._tell(cid, r.say, sub, 5.5)
