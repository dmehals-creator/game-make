## 사람이 찾아오는 고을을 그리는 곳(12/30 운영자: "내정을 좀 더 재밌게"). 규칙은 guests.gd · tales.gd · rules.gd의 결에 있고, 천하 지도 화면(map_screen.gd)이 부른다.
## 소문 칸 · 뵙기와 잔치 · 결의 도장 · 짓는 창의 「누구를 부를까」 · 손님이 오는 장면 · 태수의 사연 · 명부의 갈래.
class_name GuestsView
extends RefCounted

const RED := "#B3261E"
const GRAY := "#6B645B"
const GREEN := "#2F6F62"
const AMBER := "#9A6B12"
const TALE_COL := Color("#7A3B6B")
## 얼굴을 모르는 사람을 부르는 말
const ALIAS := {"장수": "이름 모를 무사", "꾀": "이름 모를 책사", "살림": "이름 모를 일꾼", "글": "이름 모를 선비", "재주": "이름 모를 재주꾼", "의협": "이름 모를 협객", "제후": "이름 모를 귀인"}
const N := ["", "하나", "둘", "셋", "넷", "다섯", "여섯"]

var m                            # 천하 지도 화면
var con: ContestView             # 겨루는 창(contest_view.gd)


func _init(screen) -> void:
	m = screen
	con = ContestView.new(screen)


func w() -> World:
	return m.w


func on() -> bool:
	return Guests.on(w())


# ---------- 작은 부품 ----------
func alias(cid: String) -> String:
	return w().cname(cid) if Guests.known(w(), cid) else String(ALIAS.get(Guests.kind(cid), "이름 모를 사람"))


## 그림자 얼굴(만난 적이 있으면 제 얼굴)
func shadow(cid: String, px: float, border: Color = Game.INK3) -> Portrait:
	var p: Portrait = m._face(cid, px, border, 2.0)
	if not Guests.known(w(), cid):
		p.shade = 1.0
	return p


## 뜻의 점: 찬 것 ● · 남은 것 ○
static func dot_text(have: int, all: int) -> String:
	return "●".repeat(have) + "○".repeat(maxi(0, all - have))


func _dots(cid: String, pid: String) -> String:
	var d := Guests.dots(w(), cid, pid)
	return dot_text(int(d[0]), int(d[1]))


## 남은 뜻의 짧은 말("논밭 하나 더 · 장량의 벗")
func _lack_text(cid: String, pid: String) -> String:
	var wd := w()
	var out := []
	for x in Guests.wishes(wd, cid):
		if Guests.met(wd, x, pid):
			continue
		if x.has("fac"):
			var left := mini(int(x.get("n", 1)), int(wd.provs[pid].slots)) - Guests.fac_n(wd.provs[pid], x.fac)
			out.append("%s %s 더" % [Guests.FAC_WISH.get(x.fac, x.fac), N[clampi(left, 1, 6)]] if Guests.fac_n(wd.provs[pid], x.fac) > 0 else Guests.wish_text(wd, x))
		else:
			out.append(Guests.wish_text(wd, x))
	return " · ".join(PackedStringArray(out))


# ---------- 땅 화면: 소문 ----------
func rumors(side: Control, pid: String) -> void:
	if not on():
		return
	var wd := w()
	var list := Guests.heard(wd, pid)
	var all: int = Guests.rumors(wd).get(pid, []).size()
	var head: HBoxContainer = m._hbox(side, 10)
	head.add_child(m._lbl("소문", 24, Game.INK, Game.font_bold))
	var sub: Label = m._lbl("이 고을에 오고 싶어 하는 사람" if not list.is_empty() else "지금은 들리는 소문이 없다", 20, Game.INK3)
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(sub)
	if list.is_empty():
		return
	var row: HBoxContainer = m._hbox(side, 6)
	var wide: float = minf(108.0, (m.SIDE_W - 60.0 - 6.0 * (list.size() - 1)) / list.size())
	for x in list:
		row.add_child(_card(x.cid, pid, wide))
	# 가장 가까운 사람이 바라는 것 한 줄
	var near: Dictionary = list[0]
	for x in list:
		if int(x.lack) > 0:
			near = x
			break
	if int(near.lack) > 0:
		var t: Label = m._lbl("%s — %s" % [alias(near.cid), _lack_text(near.cid, pid)], 21, Color(GREEN), Game.font_bold, m.SIDE_W - 60.0)
		side.add_child(t)
	if all > list.size():
		side.add_child(m._lbl("그 밖에 %d명이 더 있다고 한다(글 고을이 되면 더 들린다)" % (all - list.size()), 19, Game.INK3, null, m.SIDE_W - 60.0))


func _card(cid: String, pid: String, wide: float) -> Button:
	var wd := w()
	var soon := Guests.lack(wd, cid, pid) <= 0
	var star := Guests.star(cid)
	var b := Button.new()
	b.custom_minimum_size = Vector2(wide, 122)
	b.focus_mode = Control.FOCUS_ALL
	b.tooltip_text = "%s%s\n%s" % [alias(cid), " · 이름난 사람" if star else "", "다음 달에 온다" if soon else "바라는 것: " + _lack_text(cid, pid)]
	var line := Game.HAN if soon else (Game.GOLD if star else Color(Game.INK4, 0.6))
	for st in [["normal", line], ["hover", Game.GOLD], ["pressed", Game.GOLD], ["focus", Game.GOLD]]:
		b.add_theme_stylebox_override(st[0], m._flat(Color(Game.PAPER, 0.55), st[1], 2 if st[0] == "normal" else 3, 2, 2))
	b.pressed.connect(func() -> void: dlg_rumors(pid))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var c := CenterContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(shadow(cid, minf(wide - 14.0, 78.0), line))
	v.add_child(c)
	var l: Label = m._lbl("다음 달" if soon else _dots(cid, pid), 19, Game.HAN if soon else Game.INK2, Game.font_bold, 0.0, HORIZONTAL_ALIGNMENT_CENTER)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.clip_text = true
	l.custom_minimum_size.x = wide - 8.0
	v.add_child(l)
	return b


## 남의 땅: 얻으면 만날 사람
func foreign(side: Control, pid: String) -> void:
	if not on():
		return
	var who := Guests.waiting_at(w(), pid)
	if who.is_empty():
		return
	side.add_child(m._lbl("이 땅에서 만날 사람 %d명" % who.size(), 24, Game.INK, Game.font_bold))
	var row: HBoxContainer = m._hbox(side, 10)
	for cid in who.slice(0, 3):
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		row.add_child(v)
		var f := shadow(cid, 84.0, Game.GOLD if Guests.star(cid) else Game.INK3)
		f.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(f)
		v.add_child(m._lbl(alias(cid).replace("이름 모를 ", ""), 19, Game.INK2, null, 0.0, HORIZONTAL_ALIGNMENT_CENTER))
	var r := String(Guests.info(who[0]).get("rumor", ""))
	if r != "":
		side.add_child(m._lbl(r, 20, Color(GREEN), null, m.SIDE_W - 60.0))


## 나라 칸(땅을 고르지 않았을 때): 다음 달에 올 사람과 한 걸음 남은 사람
func near(side: Control) -> void:
	if not on() or w().ended != "":
		return
	var wd := w()
	var list := []
	var r := Guests.rumors(wd)
	for pid in r:
		for x in Guests.heard(wd, pid, r):
			if int(x.lack) <= 1:
				list.append([x.cid, pid, int(x.lack)])
	if list.is_empty():
		return
	list.sort_custom(func(a, b): return a[2] < b[2] if a[2] != b[2] else (Guests.star(a[0]) and not Guests.star(b[0])))
	side.add_child(m._lbl("찾아올 사람", 26, Game.INK, Game.font_bold))
	for x in list.slice(0, 3):
		var pid: String = x[1]
		var b: Button = m._btn("%s — %s" % [wd.pname(pid), "다음 달에 온다" if x[2] <= 0 else _lack_text(x[0], pid)], func() -> void: m._select(pid), m.SIDE_W - 60.0)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 56
		b.clip_text = true
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb: StyleBox = b.get_theme_stylebox(st) if b.is_inside_tree() else m.theme.get_stylebox(st, "Button")
			sb = sb.duplicate()
			sb.content_margin_left = 66.0
			b.add_theme_stylebox_override(st, sb)
		var f := shadow(x[0], 48.0, Game.HAN if x[2] <= 0 else Game.INK3)
		f.position = Vector2(8, 4)
		b.add_child(f)
		side.add_child(b)


# ---------- 땅 화면: 결의 도장 여섯 ----------
func styles(side: Control, pid: String) -> void:
	var wd := w()
	var p: Dictionary = wd.provs[pid]
	var cur := String(p.get("style", ""))
	var auto := Rules.is_auto(wd, pid)
	var made := Rules.style(wd, pid)
	side.add_child(m._lbl("고을의 결 — 한 번 고르면 태수가 알아서 짓는다", 21, Game.INK3))
	var row: HBoxContainer = m._hbox(side, 6)
	var wide: float = (m.SIDE_W - 60.0 - 30.0) / 6.0
	for st in [""] + Rules.STYLES:
		var s: String = st
		var lit: bool = (cur == s and (s != "" or auto))
		row.add_child(_stamp(s, lit, made != "" and made == s, wide, func() -> void: _pick_style(pid, s, lit)))
	var t := ""
	if cur != "":
		var d: Dictionary = Guests.data().styles[cur]
		if made != "":
			t = "[color=%s][b]「%s」의 고을[/b][/color] — %s" % [GREEN, d.name, d.text]
		else:
			var need := Rules.style_need(wd, pid, cur)
			var bits := []
			for k in need:
				bits.append("%s %d/%d" % [Rules.fac(wd, k).name, mini(Rules.count(p, k), int(need[k])), int(need[k])])
			t = "[color=%s][b]「%s」으로 가꾸는 중[/b][/color]  %s\n[color=%s]이루면 %s[/color]" % [AMBER, d.name, " · ".join(PackedStringArray(bits)), GRAY, d.text]
	elif auto:
		var next := Rules.auto_pick(wd, pid)
		t = "[color=%s]태수에게 맡김 — %s[/color]" % [GREEN, "빈 칸이 나면 짓는다" if next == "" else "다음은 %s(%d금)" % [Rules.fac(wd, next).get("name", next), Rules.build_cost(wd, pid, next)]]
	else:
		t = "[color=%s]지금은 손수 짓는다. 도장을 누르면 태수가 이어서 짓는다.[/color]" % GRAY
	side.add_child(m._rich(t, 21, m.SIDE_W - 60.0))
	# 결을 이룬 땅에서만: 나라에 하나뿐인 큰 공사
	if made != "" and String(p.get("work", "")) == "" and Rules.work_at(wd, made) == "" and (p.project.is_empty() or not String(p.project.kind).begins_with("work_")):
		var k := "work_" + made
		var fd := Rules.fac(wd, k)
		var b: Button = m._order_btn("큰 공사 「%s」" % fd.name, func() -> void: m._build_now(pid, k), m.SIDE_W - 60.0, Orders.can_build(wd, pid, k),
			"곡식 %s · 돈 %d · 석 달" % [Rules.fmt(int(fd.grain)), Rules.build_cost(wd, pid, k)])
		b.tooltip_text = "%s.\n나라에 하나만 세울 수 있다. 칸을 차지하지 않는다." % fd.desc
		side.add_child(b)
		side.add_child(m._lbl(fd.desc, 20, Color(GREEN), null, m.SIDE_W - 60.0))
	elif String(p.get("work", "")) != "":
		var fd := Rules.fac(wd, "work_" + String(p.work))
		side.add_child(m._rich("[color=%s][b]%s[/b][/color] — %s" % [RED, fd.name, fd.desc], 21, m.SIDE_W - 60.0))


func _stamp(st: String, lit: bool, made: bool, wide: float, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(wide, 78)
	b.focus_mode = Control.FOCUS_ALL
	var nm := "맡김"
	if st == "":
		b.tooltip_text = "태수에게 맡긴다: 성벽 · 곡식 · 돈 가운데 모자란 것부터 달마다 하나씩 짓는다(돈 %d금은 늘 남긴다).\n지킬 군사만 남기고, 남는 군사는 모이는 곳으로 보낸다. 켜 둔 것을 다시 누르면 손수 짓는다." % Rules.AUTO_SPARE
	else:
		var d: Dictionary = Guests.data().styles[st]
		nm = d.name
		var need := []
		for k in d.need:
			need.append("%s %s" % [Rules.fac(w(), k).name, N[int(d.need[k])]])
		b.tooltip_text = "「%s」 %s\n드는 것: %s\n큰 공사 「%s」: %s" % [d.name, d.text, " · ".join(PackedStringArray(need)), d.work.name, d.work.text]
	var bg := Game.HAN if lit else Color(Game.PAPER, 0.35)
	var line := Game.GOLD if made else (Game.HAN if lit else Color(Game.INK4, 0.7))
	b.add_theme_stylebox_override("normal", m._flat(bg, line, 4 if made else 2, 2, 2))
	for s in ["hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(s, m._flat(bg.lerp(Game.GOLD, 0.2), Game.GOLD, 3, 2, 2))
	b.pressed.connect(func() -> void:
		Game.sfx("drum_0", -12.0, 1.3)
		cb.call())
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var fg := Game.PAPER if lit else Game.INK2
	for x in [["任" if st == "" else st, 38, Game.font_title], [nm, 18, Game.font_bold]]:
		var l: Label = m._lbl(x[0], x[1], fg, x[2], 0.0, HORIZONTAL_ALIGNMENT_CENTER)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	return b


## 이 결로 가려면 헐어야 하는 것들
func _to_raze(pid: String, st: String) -> Array:
	var wd := w()
	var p: Dictionary = wd.provs[pid]
	var need := 0
	for v in Rules.style_lack(wd, pid, st).values():
		need += int(v)
	need -= maxi(0, Rules.free_slots(p))
	var keep: Array = p.builds
	p.builds = keep.duplicate()
	var out := []
	while need > 0:
		var i := Rules.style_spare(wd, pid, st)
		if i < 0:
			break
		out.append(p.builds[i])
		p.builds.remove_at(i)
		need -= 1
	p.builds = keep
	return out


func _pick_style(pid: String, st: String, lit: bool) -> void:
	var wd := w()
	if lit:                         # 켜 둔 도장을 다시 누르면 손수 짓기로
		if st == "":
			wd.provs[pid].auto = false
		else:
			wd.provs[pid]["style"] = ""
		m.refresh()
		return
	var raze := _to_raze(pid, st) if st != "" else []
	if raze.is_empty():
		m._do(Rules.set_style(wd, pid, st))
		return
	var d: Dictionary = Guests.data().styles[st]
	var cnt := {}
	for k in raze:
		cnt[k] = int(cnt.get(k, 0)) + 1
	var gone := []
	for k in cnt:
		gone.append("%s %s" % [Rules.fac(wd, k).name, N[mini(int(cnt[k]), 6)]])
	var v: VBoxContainer = m._dialog("「%s」의 고을 — %s" % [d.name, wd.pname(pid)], 900, m._close_dialog)
	v.add_child(m._rich("[color=%s][b]%s[/b][/color]" % [GREEN, d.text], 26, 820))
	v.add_child(m._rich("빈 칸이 모자라 [color=%s][b]%s[/b][/color] 헐고 짓는다. 태수가 달마다 하나씩, 돈이 모이는 대로 한다." % [RED, World.eul(", ".join(PackedStringArray(gone)))], 25, 820))
	var h: HBoxContainer = m._hbox(v, 14)
	h.add_child(m._btn("그렇게 한다", func() -> void: m._do(Rules.set_style(wd, pid, st)), 240))
	h.add_child(m._btn("그만둔다", m._close_dialog, 200))
	m._focus_first(v)


# ---------- 짓는 창: 누구를 부를까 ----------
## 시설 한 줄에 붙는 그림자들: 이것을 지으면 한 걸음 가까워지는 사람
func callers(parent: Control, pid: String, kind: String) -> void:
	if not on():
		return
	var list := Guests.draws(w(), pid, kind)
	var box: HBoxContainer = m._hbox(parent, 6)
	box.custom_minimum_size.x = 292
	box.alignment = BoxContainer.ALIGNMENT_END
	for x in list.slice(0, 3):
		var come: bool = int(x.left) <= 0
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -2)
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		v.tooltip_text = "%s — %s" % [alias(x.cid), "이것만 지으면 온다" if come else _lack_text(x.cid, pid)]
		v.mouse_filter = Control.MOUSE_FILTER_PASS
		box.add_child(v)
		var f := shadow(x.cid, 66.0, Game.HAN if come else (Game.GOLD if Guests.star(x.cid) else Game.INK3))
		f.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(f)
		var d := Guests.dots(w(), x.cid, pid)
		var l: Label = m._lbl("온다!" if come else dot_text(int(d[1]) - int(x.left), int(d[1])), 19, Game.HAN if come else Game.INK2, Game.font_bold, 0.0, HORIZONTAL_ALIGNMENT_CENTER)
		l.custom_minimum_size.x = 88
		v.add_child(l)


# ---------- 뵙기와 잔치 ----------
func dlg_rumors(pid: String) -> void:
	var wd := w()
	var list := Guests.heard(wd, pid)
	var v: VBoxContainer = m._dialog("소문 — " + wd.pname(pid), 1180, m._close_dialog)
	v.add_child(m._lbl("바라는 것이 다 차면 다음 달에 스스로 찾아온다. 찾아가 뵈면 바라는 것 하나가 찬 것으로 쳐 준다 — 헛걸음은 없다.", 22, Game.INK3, null, 1100))
	m._hline(v)
	var sv: VBoxContainer = m._scroll(v, 600)
	if list.is_empty():
		sv.add_child(m._lbl("지금은 이 고을에 들리는 소문이 없다. 다른 땅을 얻거나, 이 고을을 「글 고을」로 가꾸면 먼 데서도 온다.", 24, Game.INK3, null, 1080))
	for x in list:
		var cid: String = x.cid
		var h: HBoxContainer = m._hbox(sv, 18)
		h.add_child(shadow(cid, 128.0, Game.GOLD if Guests.star(cid) else Game.INK3))
		var t := VBoxContainer.new()
		t.add_theme_constant_override("separation", 2)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(t)
		t.add_child(m._rich("[b]%s[/b]   [color=%s]%s%s[/color]" % [alias(cid), GRAY, Guests.data().kinds[Guests.kind(cid)].text, " · 이름난 사람" if Guests.star(cid) else ""], 26, 720))
		var r := String(Guests.info(cid).get("rumor", ""))
		if r != "":
			t.add_child(m._lbl(r, 22, Game.INK2, null, 720))
		var bits := []
		for d in Guests.dots(wd, cid, pid)[2]:
			bits.append("[color=%s]%s %s[/color]" % [GREEN if d[1] else AMBER, "●" if d[1] else "○", d[0]])
		var given := int(wd.chars[cid].get("given", 0))
		if given > 0:
			bits.append("[color=%s]마음이 %s 걸음 가까워짐[/color]" % [GREEN, ["", "한", "두", "세", "네"][mini(given, 4)]])
		t.add_child(m._rich("   ".join(PackedStringArray(bits)), 23, 720))
		if int(x.lack) <= 0:
			var ok: Label = m._lbl("다음 달에 온다", 26, Game.HAN, Game.font_bold)
			ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(ok)
		else:
			var cost := Guests.gift(wd, pid)
			var b: Button = m._order_btn("찾아가 뵙기", func() -> void: _visit(cid), 230, Guests.can_visit(wd, cid), "할 일 1 · %s" % ("예물 없이" if cost == 0 else "예물 %d금" % cost))
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b.tooltip_text = "반드시 다음 달에 온다." if int(x.lack) == 1 else "바라는 것 하나가 찬 것으로 친다."
			h.add_child(b)
		m._hline(sv, 0.2)
	var foot: HBoxContainer = m._hbox(v, 14)
	var c := Guests.feast_cost(wd, pid)
	var fb: Button = m._order_btn("술자리를 크게 연다", func() -> void: m._do(Guests.feast(wd, pid)), 360, Guests.can_feast(wd, pid), "할 일 1 · 곡식 %s · 돈 %d" % [Rules.fmt(int(c[0])), int(c[1])])
	fb.tooltip_text = "치주(置酒): 이 소문의 사람 모두 한 걸음 가까워지고, 우리 장수 모두 충성 +3. 한 땅에서 여섯 달에 한 번."
	foot.add_child(fb)
	foot.add_child(m._btn("닫기", m._close_dialog, 200))
	m._focus_first(v)


func _visit(cid: String) -> void:
	var res := Guests.visit(w(), cid)
	m._do(res)
	if res.get("ok", false) and m._dlg == null and not m.quiet:
		m._toast_say(cid, first_line(cid), "다음 달에 온다" if int(res.left) <= 0 else "마음이 한 걸음 가까워졌다")


## 첫말의 첫 줄(알림에 쓸 만큼만)
func first_line(cid: String) -> String:
	var k := String(m._sig(cid))
	var t := String(Guests.info(cid).get("greet", Game.voice_text(cid, k) if k != "" else "써 주십시오.")).get_slice("\n", 0)
	return t if t.length() <= 46 else t.get_slice(". ", 0).trim_suffix(".") + "."


# ---------- 바쁜 달의 손님 ----------
var _hushed := []                 # 창 없이 맞이한 손님: [인물, 있는 곳]


const HUSH := 0.75                # 이만큼 이길 만하면 책사가 알아서 내보낸다
## 이달에 다른 창(고를 사건 · 새 동료 · 접지 못한 소식)이 이미 있으면, 덜 이름난 손님은 창 없이 맞이해
## 다른 창이 다 닫힌 뒤 쪽지로 알린다(누르는 수를 늘리지 않게). 이름난 사람과 물음이 있는 사람은 늘 제 창에서.
func hush() -> void:
	var wd := w()
	if not on() or m.quiet or wd.ended != "" or m.phase != "orders" or wd.guests.here.size() != 1:
		return
	var x: Dictionary = wd.guests.here[0]
	if Guests.star(x.cid) or not Guests.ask(x.cid).is_empty():
		return
	# 겨루어야 하는 손님은 이길 몫이 넉넉할 때만 맡긴다
	var plan := Contest.plan(wd, x.cid, String(x.how))
	if not plan.is_empty() and float(plan.p) < HUSH:
		return
	var news: bool = m._news_due()
	if news and folds():
		return
	if not news and wd.joined.is_empty() and not wd.queue.any(func(q): return q.choose):
		return
	var line := first_line(x.cid)
	if not plan.is_empty():
		plan["win"] = wd.roll(plan.p)
		line = Contest.word(x.cid, plan.kind, plan.win)
	var n := wd.chronicle.size()
	var joined: bool = Guests.welcome(wd, x.cid, -1, plan).get("joined", false)
	for k in range(n, wd.chronicle.size()):
		m._known[k] = true                  # 쪽지로 알리니 이 줄 때문에 소식 창을 또 띄우지 않는다
	_hushed.append([x.cid, x.at, line, joined, plan])
	m.refresh()


func tell_hushed() -> void:
	if _hushed.is_empty() or m._dlg != null:
		return
	var x: Array = _hushed.pop_front()
	_hushed.clear()
	Game.sfx("drum_1", -8.0)
	var sub := "%s에 손님으로 와 %s에 들었다" % [w().pname(x[1]), w().us()]
	if not x[4].is_empty():
		sub = Contest.line(w(), x[0], x[4]) + (" " + sub if x[3] else " 석 달 뒤에 다시 온다.")
	_tell(x[0], x[2], sub, 7.0)


# ---------- 이번 달 소식을 손님 창에 접어 넣기(누르는 수를 늘리지 않게) ----------
## 큰일이 없는 달이면 소식 창을 따로 띄우지 않는다
func folds() -> bool:
	var wd := w()
	if not on() or wd.ended != "" or m.phase != "orders" or (wd.guests.here.is_empty() and wd.joined.is_empty()):
		return false
	if not wd.joined.is_empty():
		# 새 동료의 창에: 그 사람이 오게 된 이야기 하나까지
		if _infos().size() > 1 or not _new_meets().is_empty() or wd.joined.size() > 2 or _infos().any(func(q): return _long(q.id, 215)) or not _quiet_month():
			return false
		return wd.guests.here.is_empty()
	# 알림 사건은 하나이고 짧을 때만 함께 싣는다(긴 이야기와 새 막은 제 창에서)
	var infos := _infos()
	if infos.size() > 1 or (infos.size() == 1 and (not wd.joined.is_empty() or not Guests.ask(wd.guests.here[0].cid).is_empty() or _long(infos[0].id, 215))):
		return false
	# 물음이 있는 손님의 창에는 소식까지 넣을 자리가 없다
	if not Guests.ask(wd.guests.here[0].cid).is_empty():
		return false
	return _quiet_month()


## 큰일이 없었나: 배신 · 끝 · 초의 한마디 · 떠날 마음을 품은 사람이 있으면 소식 창을 따로 연다(잃은 땅은 싸움 결과 창에서 이미 보았다)
func _quiet_month() -> bool:
	var wd := w()
	if m._news_lines().any(func(e): return e.get("kind", "") in ["betray", "end"]) or not wd.chu_army.get("word", []).is_empty():
		return false
	return not wd.chars_of(wd.player).any(func(x): return not wd.is_lord(x) and (Turn.betray_chance(wd.chars[x]) > 0.0 or int(wd.chars[x].loyalty) < 45) and Orders.can_reward(wd, x) == "")


func _infos() -> Array:
	return w().queue.filter(func(q): return not q.choose)


func _long(id: String, top := 175) -> bool:
	var e := Events.find(w(), id)
	return Events.text(w(), e).length() > top or bool(e.get("ends", false)) or String(e.id) in ["intro", "victory"]


func _new_meets() -> Array:
	return w().meets.filter(func(x): return int(x.get("since", 0)) == w().now())


## 접은 소식: 지난달 살림 한 줄과 그동안의 일 몇 줄
func _folded(parent: Control, wide: float, shut := Callable(), tall := 290.0) -> void:
	if not m._news_month:
		return
	m._hline(parent, 0.25)
	parent = m._scroll(parent, tall)      # 길면 그 안에서 굴린다(창이 화면을 넘지 않게)
	for q in _infos():
		var e := Events.find(w(), q.id)
		parent.add_child(m._rich("[b]%s[/b]  %s" % [m._esc(e.title), m._esc(Events.text(w(), e))], 21, wide))
		for x in m._cast_of(e).slice(0, 1):
			parent.add_child(m._rich("[color=%s][b]%s[/b][/color]  “%s”" % [RED, w().cname(x[0]), m._esc(Game.voice_text(x[0], x[1]))], 21, wide))
	if shut.is_valid():
		for x in _new_meets():
			_meet_line(parent, x, shut)
	var all: Array = m._news_lines()
	var lines: Array = all.filter(func(e): return e.get("kind", "") in ["lose", "warn", "world", "good", "win"]) + all.filter(func(e): return e.get("kind", "") == "omen") \
		+ all.filter(func(e): return e.get("kind", "") == "luck")
	folded = true
	m._news_month = false
	m._chron_mark = w().chronicle.size()
	var rep: String = m._report_text()
	if rep != "":
		parent.add_child(m._rich(rep, 21, wide))
	for e in lines.slice(0, 3):
		parent.add_child(m._rich("[color=%s]· %s[/color]" % [m.KIND_COL.get(e.kind, "#3A3632"), m._esc(e.text)], 20, wide))
	if lines.size() > 3:
		parent.add_child(m._lbl("그 밖에 %d가지는 연대기(≡)에" % (lines.size() - 3), 19, Game.INK3))


## 접어 보인 알림을 치운다(창을 닫을 때)
func unfold() -> void:
	if folded:
		for q in _infos():
			Events.ack(w(), q.id)
		m._chron_mark = w().chronicle.size()
	folded = false


var folded := false               # 지금 손님 창에 이번 달 소식을 접어 넣었는가


## 접은 소식 속의 기연 한 줄: 얼굴 · 제목 · 만나러 간다(문 앞의 손님은 그동안 맞이하거나, 겨룰 사람이면 맡긴다)
func _meet_line(parent: Control, x: Dictionary, shut: Callable) -> void:
	var d := Encounters.meet(x.id)
	if d.is_empty():
		return
	var id: String = x.id
	var h: HBoxContainer = m._hbox(parent, 12)
	h.add_child(m._meet_face(d, 58, 58, Portrait.FACE))
	var l: RichTextLabel = m._rich("[color=#7A3B6B][b]기연 · %s[/b][/color]\n[b]%s[/b]" % [w().pname(x.at), d.title], 21, 400)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	var bout: bool = not w().guests.here.is_empty() and Contest.kind(w(), w().guests.here[0].cid, w().guests.here[0].how) != ""
	var go: Button = m._btn("%s 만나러 간다" % ("맡기고" if bout else "맞이하고"), func() -> void:
		m._meet_after = id
		shut.call(), 220)
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(go)


# ---------- 손님이 오는 장면 ----------
const WHERE := {"free": "%s에 묻혀 지내는 사람을 찾아왔다", "guest": "%s에 손님이 왔다", "army": "싸움이 끝난 자리에서 한 사람이 눈에 띄었다", "with": "벗을 따라 %s에 한 사람이 왔다"}
const STAND := 0.75               # 그림자로 서 있는 시간
const BLOOM := 1.25               # 그림자가 걷히는 시간


## x = {cid, at, how, by}. 비우면 문 앞의 손님. how "free"는 재야의 사람에게 우리가 찾아간 자리
func dlg_guest(x := {}) -> void:
	var wd := w()
	if x.is_empty():
		x = wd.guests.here[0]
	var cid: String = x.cid
	var c: Dictionary = wd.chars[cid]
	var i := Guests.info(cid)
	var free: bool = x.how == "free"
	var met := Guests.known(wd, cid) or free          # 찾아 둔 사람은 이미 얼굴을 안다
	var stand := 0.25 if met else STAND
	var bloom := 0.5 if met else BLOOM
	var at := stand + bloom * 0.72       # 얼굴이 거의 드러난 때: 이름이 찍히고 첫말을 한다
	var v: VBoxContainer = m._dialog("", 1240, _leave) if free else m._dialog("", 1240)
	var row: HBoxContainer = m._hbox(v, 30)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 9)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(tv)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 0)
	row.add_child(pv)
	var pic: Portrait = m._bust(cid, 440, 572)
	pv.add_child(pic)
	if not met:
		pic.unveil(bloom, stand)
	var where: String = WHERE.get(x.how, WHERE.guest)
	var kd: Dictionary = Guests.data().kinds[Guests.kind(cid)]
	var top: HBoxContainer = m._hbox(tv, 12)
	var seal: Label = m._lbl(kd.seal, 30, Game.PAPER, Game.font_title)
	seal.add_theme_stylebox_override("normal", m._flat(Game.HAN, Game.HAN, 0, 8, 0))
	top.add_child(seal)
	var wl: Label = m._lbl(where % wd.pname(x.at) if where.contains("%s") else where, 25, Game.INK2, Game.font_bold)
	wl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(wl)
	# 이름은 그림자가 걷힐 때 붓으로 찍힌다
	var name_box := Control.new()
	name_box.custom_minimum_size = Vector2(680, 100)
	tv.add_child(name_box)
	var q: Label = m._lbl(alias(cid) if not free else "", 46, Game.INK3, Game.font_brush)
	q.position = Vector2(0, 22)
	name_box.add_child(q)
	var nm: Label = m._lbl(c.name, 84, Game.INK, Game.font_brush)
	name_box.add_child(nm)
	var hz: Label = m._lbl(c.hanja, 30, Game.INK3, Game.font_title)
	hz.position = Vector2(Game.font_brush.get_string_size(c.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 84).x + 20.0, 50)
	name_box.add_child(hz)
	var later := []                  # 얼굴이 드러난 뒤에 나타날 것들
	# 처음부터 있던 사람은 제 목소리가 있는 첫말로
	var key := "greet" if i.has("greet") else String(m._sig(cid))
	if key != "greet" and Contest.kind(wd, cid, x.how) != "" and Game.voice_text(cid, "refuse") != "":
		key = "refuse"               # 아직 마음을 열지 않은 말로. 드는 말은 겨루어 이긴 뒤에
	var qb: Control = m._quote(tv, cid, key, 31, 700, String(i.get("greet", Game.voice_text(cid, key) if key != "" else "써 주십시오.")))
	later.append(qb)
	var intro := String(i.get("intro", wd.scen.chars.get(cid, {}).get("intro", "")))
	if intro != "":
		var il: Label = m._lbl(intro, 23, Game.INK2, null, 700)
		tv.add_child(il)
		later.append(il)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 26)
	g.add_theme_constant_override("v_separation", 2)
	tv.add_child(g)
	later.append(g)
	for kv in [["무력", "str"], ["지략", "int"], ["정치", "pol"], ["매력", "cha"]]:
		g.add_child(m._stat_bar(kv[0], int(c[kv[1]]), 210.0))
	var sk: Dictionary = wd.scen.skills.get(c.skill, {}) if String(c.skill) != "" else {}
	var bits := []
	if not sk.is_empty():
		bits.append("재주 [b][color=%s]%s[/color][/b] — %s" % [GREEN, sk.get("name", ""), sk.get("desc", "")])
	bits.append(way_line(cid, "태수로 두면 "))
	var sl: Control = m._rich("\n".join(PackedStringArray(bits)), 22, 700)
	tv.add_child(sl)
	later.append(sl)
	# 이 사람이 부르는 벗
	var fr := Guests.friends(wd, cid)
	if not fr.is_empty():
		var fh: HBoxContainer = m._hbox(tv, 10)
		for f in fr.slice(0, 4):
			fh.add_child(shadow(f, 58.0))
		var fl: Label = m._lbl("이 사람이 오면 벗의 소식도 들린다", 21, Color(GREEN), Game.font_bold)
		fl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fh.add_child(fl)
		later.append(fh)
	var bout := Contest.kind(wd, cid, x.how) != ""
	if bout:
		_folded(tv, 700, func() -> void: _trust(cid, x.how), 190.0)
	elif not free:
		_folded(tv, 700, func() -> void: _welcome(cid, -1))
	m._gap(tv, 2)
	var ask := Guests.ask(cid)
	var box: Control = con.offer(v, row, tv, pic, x, func(b: Dictionary) -> Dictionary: return settle_bout(cid, x.how, b), _leave) if bout else null
	if box != null:
		later.append(box)
	elif ask.is_empty():
		var ok: Button = m._btn("발탁한다" if x.how == "army" else "맞이한다", func() -> void: _welcome(cid, -1), 300)
		ok.custom_minimum_size.y = 62
		tv.add_child(ok)
		ok.call_deferred("grab_focus")
	else:
		var al: Label = m._lbl(ask.q, 26, Game.INK, Game.font_bold, 700)
		tv.add_child(al)
		later.append(al)
		var first := true
		for n in ask.a.size():
			var idx: int = n
			var b: Button = m._btn(ask.a[n].label, func() -> void: _welcome(cid, idx), 700)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			tv.add_child(b)
			if first:
				b.call_deferred("grab_focus")
				first = false
	# 움직임: 북 한 번 → 먹이 걷힘 → 이름이 찍힘 → 첫말
	nm.modulate.a = 0.0
	hz.modulate.a = 0.0
	for n in later:
		n.modulate.a = 0.0
	Game.sfx("drum_0", -10.0, 0.8)
	var tw := v.create_tween().set_ignore_time_scale(true)
	tw.tween_interval(at)
	tw.tween_callback(func() -> void:
		q.visible = false
		nm.pivot_offset = nm.size * Vector2(0.3, 0.5)
		nm.scale = Vector2(1.35, 1.35)
		Game.sfx("gong" if Guests.star(cid) else "drum_1", -8.0)
		if key != "" and Game.voice_text(cid, key) != "":
			Game.voice(cid, key, 3))
	tw.tween_property(nm, "modulate:a", 1.0, 0.12)
	tw.parallel().tween_property(nm, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(hz, "modulate:a", 1.0, 0.4)
	for n in later:
		tw.tween_property(n, "modulate:a", 1.0, 0.16)


## 버릇 한 줄: 좋은 것과 버릇값
func way_line(cid: String, lead := "") -> String:
	var y := Guests.way(cid)
	if y == "" or not Guests.data().ways.has(y):
		return ""
	var d: Dictionary = Guests.data().ways[y]
	return "버릇 [b][color=%s]%s %s[/color][/b] — %s%s [color=%s](%s)[/color]" % [RED, d.seal, y, lead, d.good, GRAY, d.but]


func _leave() -> void:
	m._close_dialog()
	m._pump()


## 겨루는 장면을 보지 않고 맡긴다(접은 소식 속의 기연을 만나러 가는 길): 끝은 쪽지로
func _trust(cid: String, how: String) -> void:
	var b := Contest.auto(w(), cid, how)
	if b.is_empty():
		_welcome(cid, -1)
		return
	var line := Contest.line(w(), cid, b)
	var r := settle_bout(cid, how, b)
	_leave()
	if not r.is_empty():
		Game.sfx("drum_1" if b.win else "drum_0", -8.0)
		_tell(cid, r.say, "%s %s" % [line, r.sub], 6.0)


## 겨룬 끝을 판에 넣는다: {joined, say 한마디, sub 작은 글, key 녹음}. 넣지 못했으면 빈 것
func settle_bout(cid: String, how: String, b: Dictionary) -> Dictionary:
	var wd := w()
	unfold()
	if how == "free":
		var r := Orders.recruit(wd, b.by, cid, b)
		if not r.get("ok", false):
			m._toast(r.get("msg", ""), true)
			return {}
		wd.joined.erase(cid)          # 이 창이 합류 장면을 대신한다
	else:
		Guests.welcome(wd, cid, -1, b)
	m._chron_mark = wd.chronicle.size()
	m.refresh()
	var key := "join" if b.win and Game.voice_text(cid, "join") != "" else ""
	var sub := "다음 달에 다시 찾아갈 수 있다" if how == "free" else "석 달 뒤에 다시 온다"
	if b.win:
		var at := String(wd.chars[cid].at)
		sub = "%s 태수를 맡았다" % wd.pname(at) if wd.provs.has(at) and wd.provs[at].governor == cid else ("%s에 머문다" % wd.pname(at) if wd.provs.has(at) else "")
		sub += " · %s의 공 +%d" % [wd.cname(b.by), Contest.MERIT]
	return {"joined": b.win, "say": Game.voice_text(cid, key) if key != "" else Contest.word(cid, b.kind, b.win), "sub": sub, "key": key}


func _welcome(cid: String, ans: int) -> void:
	var wd := w()
	unfold()
	var at := ""
	for x in wd.guests.here:
		if x.cid == cid:
			at = x.at
	var r := Guests.welcome(wd, cid, ans)
	m._chron_mark = wd.chronicle.size()
	m._close_dialog()
	m._pump()
	if m.quiet or r.is_empty():
		return
	Game.sfx("drum_1" if r.joined else "drum_0", -8.0)
	var sub := ""
	if not r.joined:
		sub = "석 달 뒤에 다시 온다"
	elif wd.provs.has(at) and wd.provs[at].governor == cid:
		sub = "%s 태수를 맡았다" % wd.pname(at)
	else:
		sub = "%s에 머문다" % wd.pname(at) if wd.provs.has(at) else ""
	if String(r.say) != "":
		_tell(cid, r.say, sub, 5.0)
	elif m._dlg == null:
		m._toast_say(cid, "잘 부탁드립니다.", sub)


## 이야기 한 도막이 얼굴과 함께 떴다가 저절로 사라진다(누를 것이 없다)
func _tell(cid: String, text: String, sub: String, secs: float) -> void:
	if m._say_node != null and is_instance_valid(m._say_node):
		m._say_node.queue_free()
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", m._flat(Color(Game.PAPER, 0.98), Game.INK, 2, 14, 10))
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h: HBoxContainer = m._hbox(pc, 16)
	h.add_child(m._face(cid, 104.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)
	v.add_child(m._lbl(w().cname(cid), 22, Game.HAN, Game.font_bold))
	v.add_child(m._lbl(text, 24, Game.INK, null, 760))
	if sub != "":
		v.add_child(m._lbl(sub, 22, Color(GREEN), Game.font_bold, 760))
	m.add_child(pc)
	m._say_node = pc
	pc.modulate.a = 0.0
	pc.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	pc.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pc.offset_left = 24
	pc.offset_bottom = -m.CHRON_H - 24.0
	pc.offset_top = pc.offset_bottom
	var tw := pc.create_tween()
	tw.tween_property(pc, "modulate:a", 1.0, 0.15)
	tw.tween_interval(secs)
	tw.tween_property(pc, "modulate:a", 0.0, 0.6)
	tw.tween_callback(pc.queue_free)


# ---------- 태수의 사연 ----------
## 나라 칸 · 땅 칸의 단추 하나. 누르지 않고 달을 넘기면 태수가 스스로 정한다(숙제가 되지 않게)
func tale_btn(side: Control, pid := "") -> void:
	var x: Dictionary = w().tale
	if x.is_empty() or (pid != "" and x.at != pid) or not w().chars.has(x.cid):
		return
	var t := Tales.find(x.id)
	var b: Button = m._btn("緣  %s 태수 %s — %s" % [w().pname(x.at), w().cname(x.cid), t.get("title", "")], dlg_tale, m.SIDE_W - 60.0)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.tooltip_text = "태수의 사연. 할 일을 쓰지 않는다. 그냥 두면 이달 안에 태수가 스스로 정한다."
	b.add_theme_stylebox_override("normal", m._flat(Color(TALE_COL, 0.12), TALE_COL, 2, 14, 6))
	b.add_theme_stylebox_override("hover", m._flat(TALE_COL, TALE_COL, 2, 14, 6))
	b.add_theme_color_override("font_color", TALE_COL)
	b.add_theme_color_override("font_focus_color", TALE_COL)
	side.add_child(b)


## 달이 바뀐 때: 태수가 아래 띠에서 한마디로 알린다(누를 것 없음)
func tale_hint() -> void:
	var x: Dictionary = w().tale
	if x.is_empty() or m.quiet or m._dlg != null:
		return
	m._toast_say(x.cid, "여쭐 일이 하나 있습니다.", "태수의 사연 「%s」 — 오른쪽 緣 단추" % Tales.find(x.id).get("title", ""))


func dlg_tale() -> void:
	var wd := w()
	var x: Dictionary = wd.tale
	var t := Tales.find(x.id)
	if t.is_empty() or not wd.chars.has(x.cid):
		wd.tale = {}
		m._pump()
		return
	var cid: String = x.cid
	var v: VBoxContainer = m._dialog("", 1180, m._close_dialog)
	var row: HBoxContainer = m._hbox(v, 28)
	row.add_child(m._bust_named(cid, 330, 429, false, "%s 태수" % wd.pname(x.at)))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 9)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(tv)
	var d: Dictionary = Guests.data().ways[t.way]
	tv.add_child(m._lbl("태수의 사연 · %s · %s %s" % [wd.pname(x.at), d.seal, t.way], 22, TALE_COL, Game.font_bold))
	tv.add_child(m._lbl(t.title, 56, Game.INK, Game.font_brush))
	m._hline(tv)
	tv.add_child(m._lbl(Encounters.fill(wd, t.text, x.at, cid), 25, Game.INK, null, 740))
	m._gap(tv, 2)
	var first: Button = null
	for n in t.choices.size():
		var ch: Dictionary = t.choices[n]
		var idx: int = n
		var why := Tales.can(wd, ch)
		var b: Button = m._btn(Encounters.fill(wd, ch.label, x.at, x.cid), func() -> void: _tale_done(Tales.choose(w(), idx), cid), 740, why)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tv.add_child(b)
		if first == null and why == "":
			first = b
		var bits := []
		if int(ch.get("cost", 0)) > 0:
			bits.append("돈 %d" % int(ch.cost))
		if int(ch.get("cost_grain", 0)) > 0:
			bits.append("곡식 %s" % Rules.fmt(int(ch.cost_grain)))
		if ch.has("stat"):
			bits.append("%s의 %s %d" % [wd.cname(cid), Encounters.STAT_NAMES[ch.stat], int(wd.chars[cid][ch.stat])])
		if why != "":
			bits.append(why)
		if not bits.is_empty():
			tv.add_child(m._lbl("    " + "  ·  ".join(PackedStringArray(bits)), 20, Game.INK3))
	tv.add_child(m._lbl("창을 닫고(Esc) 달을 넘기면 태수가 알아서 정한다.", 19, Game.INK3))
	if first != null:
		first.call_deferred("grab_focus")
	Game.sfx("gong", -16.0)


func _tale_done(r: Dictionary, cid: String) -> void:
	m._chron_mark = w().chronicle.size()
	m._close_dialog()
	m._pump()
	if r.is_empty() or m.quiet:
		return
	Game.sfx("drum_0", -10.0)
	_tell(cid, String(r.text), " · ".join(PackedStringArray(r.got.map(func(x): return String(x)))), 6.0)


# ---------- 태수 칸 ----------
func governor(side: Control, pid: String) -> void:
	var g := Rules.valid_governor(w(), pid)
	if g == "" or not on():
		return
	var nick := String(w().chars[g].get("nick", ""))
	side.add_child(m._rich(("[b]%s[/b] 「%s」  " % [w().cname(g), nick] if nick != "" else "") + way_line(g), 21, m.SIDE_W - 60.0))


# ---------- 명부 「천하의 사람」 ----------
var tab := "ours"                # ours 또는 갈래 이름


func in_tab(cid: String) -> bool:
	return m._roster_group(cid) == "ours" if tab == "ours" else Guests.kind(cid) == tab


## 갈래 일곱(과 우리 사람): 한 번에 한 갈래만 그린다
func roster_tabs(parent: Control, focus: String) -> void:
	var wd := w()
	if focus != "" and wd.chars.has(focus) and not in_tab(focus):
		tab = "ours" if m._roster_group(focus) == "ours" else Guests.kind(focus)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 6)
	parent.add_child(row)
	row.add_child(m._chip("우리 사람 %d" % m._roster_count()[0], tab == "ours", func() -> void: _tab("ours")))
	for k in Guests.data().kinds:
		var kk: String = k
		var all := 0
		var have := 0
		for cid in wd.chars:
			if Guests.kind(cid) == k:
				all += 1
				have += 1 if m._roster_group(cid) == "ours" else 0
		var c: Control = m._chip("%s %s %d/%d" % [Guests.data().kinds[k].seal, k, have, all], tab == k, func() -> void: _tab(kk))
		c.tooltip_text = Guests.data().kinds[k].text
		row.add_child(c)


func _tab(k: String) -> void:
	tab = k
	m._dlg_roster()


## 소문의 사람을 어떻게 만나는가
func roster_hint(cid: String) -> String:
	var wd := w()
	var c: Dictionary = wd.chars[cid]
	var i := Guests.info(cid)
	match String(c.status):
		"offmap":
			return "아직 이 이야기에 들지 않았다."
		"army":
			return "우리 군사들 사이 어딘가에 있다. 싸움에서 이기는 모습을 보여 주면 눈에 띌지 모른다 — [b]%s[/b]" % " · ".join(PackedStringArray(Guests.wishes(wd, cid).map(func(x): return Guests.wish_text(wd, x))))
		"with":
			return "벗이 오면 함께 온다."
	if not c.status in Guests.HOPE:
		return ""
	var r := String(i.get("rumor", ""))
	if wd.now() < int(c.get("back", -99999)):
		return "돌아갔다. %s 무렵 다시 온다고 했다." % World.key_text(int(c.back))
	if not Guests.hoping(wd, cid):
		return r + "\n아직은 때가 아니다."
	var pid := Guests.spot(wd, cid)
	if pid == "":
		var at := Guests.places(wd, cid).filter(func(q): return wd.provs.has(q)).map(func(q): return wd.pname(q))
		return "%s\n[color=%s]%s 땅을 얻으면 만날 길이 열린다.[/color]" % [r, GRAY, " · ".join(PackedStringArray(at.slice(0, 4)))]
	var bits := []
	for d in Guests.dots(wd, cid, pid)[2]:
		bits.append("[color=%s]%s %s[/color]" % [GREEN if d[1] else AMBER, "●" if d[1] else "○", d[0]])
	return "%s\n[b]%s[/b]  %s" % [r, wd.pname(pid), "  ".join(PackedStringArray(bits))]


## 만난 사람의 소개 아래: 버릇과 별명 · 원문 한 줄
func roster_more(box: Control, cid: String) -> void:
	if not on():
		return
	var i := Guests.info(cid)
	var nick := String(w().chars[cid].get("nick", ""))
	var y := way_line(cid)
	if y != "":
		box.add_child(m._rich(("별명 「%s」   " % nick if nick != "" else "") + y, 21, 540))
	var src = i.get("src")
	if src is Array and src.size() >= 2 and String(src[1]) != "":
		box.add_child(m._lbl("%s 〈%s〉" % [src[1], src[0]], 19, Game.INK3, Game.font_title, 540))
