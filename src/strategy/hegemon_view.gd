## 형양의 화면: 위 띠의 지침 막대 · 목표 세 줄 · 패왕의 마음 · 제후에게 · 팽월의 유격 · 해하 결전 창.
## 셈은 모두 hegemon.gd에 있고, 여기서는 보여 주고 고르게만 한다. 글·단추를 만드는 도구는 천하 지도 화면(map_screen.gd)의 것을 빌려 쓴다.
class_name HegemonView
extends RefCounted

const Story = preload("res://src/battle/story.gd")
const RED := "#B3261E"
const GRAY := "#6B645B"
const GREEN := "#2F6F62"
const AMBER := "#9A6B12"
## 지침 막대의 색: 밑지침(풀리지 않는 몫)은 어둡게, 그 위는 밝게
const TIRED_COL := Color("#C8602B")
const FLOOR_COL := Color("#7A3318")

var m                        # 천하 지도 화면


func _init(screen) -> void:
	m = screen


func w() -> World:
	return m.w


static func bar_text(n: int) -> String:
	return "%d" % n


## "4.5만"
static func men(n: int) -> String:
	return "%.1f만" % (n / 10000.0) if n >= 10000 else Rules.fmt(n)


# ---------- 위 띠 ----------
## 패왕의 지침: 어두운 칸은 쉬어도 풀리지 않는 밑지침, 하얀 금은 해하로 갈 수 있는 자리
func gauge() -> Control:
	var wd := w()
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	var lord := wd.lord(Hegemon.CHU)
	box.add_child(m._face(lord, 52.0, Color(wd.factions[Hegemon.CHU].color), 2.0))
	box.add_child(m._lbl("지침", 24, Game.PAPER, Game.font_body))
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(170, 30)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var v := float(wd.chu_army.tired)
	var fl := Hegemon.floor_of(wd)
	var need := float(Hegemon.cfg(wd).get("win", {}).get("tired", 70))
	bar.draw.connect(func() -> void: _draw_bar(bar, v, fl, need))
	box.add_child(bar)
	box.set_meta("bar", bar)
	box.add_child(m._lbl(str(Hegemon.tired(wd)), 28, Color("#F0B24A") if v < need else Color("#FF8A5C"), Game.font_bold))
	box.tooltip_text = tired_tip()
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	box.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and m._dlg == null and wd.ended == "":
			dlg_mind())
	return box


func _draw_bar(bar: Control, v: float, fl: float, need: float) -> void:
	var bw := bar.custom_minimum_size.x
	var r := Rect2(0, 7, bw, 16)
	bar.draw_rect(r, Color(Game.PAPER, 0.18))
	bar.draw_rect(Rect2(r.position, Vector2(bw * v / 100.0, 16)), TIRED_COL)
	bar.draw_rect(Rect2(r.position, Vector2(bw * minf(fl, v) / 100.0, 16)), FLOOR_COL)
	var x := bw * need / 100.0
	bar.draw_line(Vector2(x, 2), Vector2(x, 28), Game.PAPER, 2.0)
	bar.draw_rect(r, Color(Game.PAPER, 0.6), false, 1.5)


func tired_tip() -> String:
	var wd := w()
	var t := "%s의 지침 %d — 군사의 힘 −%d%%\n걷고 싸우고 양식이 끊길수록 오르고, 쉬면 풀린다.\n%d이 넘으면 해하에서 끝을 볼 수 있다(하얀 금).\n쉬어도 풀리지 않는 몫 %d(어두운 칸):" % [Hegemon.lord_name(wd), Hegemon.tired(wd),
		roundi((1.0 - Hegemon.vigor(wd)) * 100.0), int(Hegemon.cfg(wd).get("win", {}).get("tired", 70)), roundi(Hegemon.floor_of(wd))]
	for x in Hegemon.floor_list(wd):
		t += "\n   +%d  %s" % [roundi(float(x[0])), x[1]]
	return t + "\n누르면 그의 마음을 들여다본다."


# ---------- 옆 칸(아무 땅도 고르지 않았을 때) ----------
## 목표 세 줄과 「해하로」
func goals(side: Control) -> void:
	var wd := w()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	side.add_child(v)
	v.add_child(m._lbl("목표 — 해하에서 끝낸다", 25, Game.INK, Game.font_bold))
	for g in Hegemon.goals(wd):
		v.add_child(m._rich("[color=%s]%s[/color] %s  [color=%s]%s[/color]" % [RED if g.ok else GRAY, "■" if g.ok else "□", g.text, GREEN if g.ok else GRAY, g.now], 23))
	var dl: Array = wd.scen.get("deadline", [-202, 6])
	v.add_child(m._lbl("기한 %s · %s" % [World.key_text(World.key(int(dl[0]), int(dl[1]))), wd.word("lose")], 20, Game.INK3, null, m.SIDE_W - 60))
	if Hegemon.ready(wd):
		var b: Button = m._btn("해하로 — 끝을 본다", func() -> void: dlg_finale(), m.SIDE_W - 60, Hegemon.can_finale(wd))
		b.add_theme_stylebox_override("normal", m._flat(Game.HAN, Game.INK, 2, 16, 9))
		b.add_theme_color_override("font_color", Game.PAPER)
		b.add_theme_color_override("font_focus_color", Game.PAPER)
		side.add_child(b)
		if b.disabled:
			side.add_child(m._lbl(b.tooltip_text, 20, Game.INK3))


## 패왕 한 칸: 얼굴 · 어디에 얼마 · 다음 걸음 · 까닭
func card(side: Control) -> void:
	var wd := w()
	var h := wd.chu_army
	var pl := Hegemon.plan(wd)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", m._flat(Color(Game.INK, 0.07), Color(wd.factions[Hegemon.CHU].color), 2, 12, 10))
	side.add_child(pc)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	pc.add_child(box)
	var row: HBoxContainer = m._hbox(box, 14)
	row.add_child(m._face(wd.lord(Hegemon.CHU), 92.0, Color(wd.factions[Hegemon.CHU].color), 3.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	v.add_child(m._rich("[b]%s[/b]  %s · 병사 [b]%s[/b]" % [Hegemon.lord_name(wd), wd.pname(h.at), men(int(h.troops))], 23))
	var bad: bool = pl.act == "attack" and wd.is_mine(pl.to)
	v.add_child(m._rich("[color=%s][b]%s[/b][/color]" % [RED if bad else "#1E1C1A", next_text(pl)], 23))
	v.add_child(m._rich("[color=%s]%s[/color]" % [GRAY, why_text(pl, 3)], 20))
	var bh: HBoxContainer = m._hbox(box, 8)
	var bw: float = (m.SIDE_W - 92.0) / 2.0
	bh.add_child(m._btn("그의 마음", func() -> void: dlg_mind(), bw))
	bh.add_child(m._btn("제후에게", func() -> void: dlg_lords(), bw))
	raid_btn(box)


## 다음 걸음 한 줄(치러 오면 버틸 가망까지)
func next_text(pl: Dictionary) -> String:
	var t := Hegemon.line(w(), pl)
	if pl.act == "attack" and w().is_mine(pl.to):
		t += " — 버틸 가망 %d%%" % roundi(Hegemon.hold_odds(w(), pl.to) * 100.0)
	return "다음 달 " + t


## 까닭을 큰 것부터: "빼앗고 싶은 땅 +46 · 유방이 있다 +16"
func why_text(pl: Dictionary, n: int = 9) -> String:
	var ws: Array = (pl.why as Array).duplicate()
	ws.sort_custom(func(a, b): return absf(float(a[0])) > absf(float(b[0])))
	var out := []
	for x in ws.slice(0, n):
		var k := roundi(float(x[0]))
		out.append(String(x[1]) if k == 0 else "%s %s%d" % [x[1], "+" if k > 0 else "−", absi(k)])
	return " · ".join(PackedStringArray(out))


## 팽월에게 뒤를 치게 하는 단추(손을 잡은 뒤에만)
func raid_btn(parent: Control) -> void:
	var wd := w()
	if not wd.flags.has("pengyue_ally"):
		return
	var wait := Hegemon.raid_wait(wd)
	var spots := raid_spots()
	var why := ""
	if wait > 0:
		why = "팽월이 군사를 다시 모으는 중이다(%d달 뒤)" % wait
	elif spots.is_empty():
		why = "팽월의 군사가 닿는 초나라 땅이 없다"
	var b: Button = m._btn("팽월의 유격 — 뒤를 친다" if wait <= 0 else "팽월의 유격 — %d달 뒤" % wait, func() -> void: m._start_pick("raid", ""), m.SIDE_W - 84, why)
	if why == "":
		b.add_theme_stylebox_override("normal", m._flat(Color(GREEN), Game.INK, 2, 16, 7))
		b.add_theme_color_override("font_color", Game.PAPER)
		b.add_theme_color_override("font_focus_color", Game.PAPER)
		b.tooltip_text = "할 일을 쓰지 않는다. 초나라 땅 한 곳의 병사와 양식을 태우고, 패왕의 마음을 그리로 돌린다."
	parent.add_child(b)


func raid_spots() -> Array:
	var out := []
	for pid in Hegemon.cfg(w()).get("raid", {}):
		if Hegemon.can_raid(w(), pid) == "":
			out.append(pid)
	return out


## 유격을 고르는 동안 가리킨 땅에서 바뀔 패왕의 길(지도 화살이 이것을 그린다)
func raid_ghost(pid: String) -> Dictionary:
	if Hegemon.can_raid(w(), pid) != "":
		return {}
	var r := Hegemon.preview_raid(w(), pid)
	var pl: Dictionary = r.then
	pl["note"] = "패왕이 돌아선다" if r.turns else "돌아서지 않는다 — 여전히 %s" % World.ro(w().pname(pl.mind))
	pl["good"] = r.turns
	return pl


func raid(pid: String) -> void:
	var r := Hegemon.raid(w(), pid)
	if r.get("ok", false):
		var n := int(w().stats.get("raids", 1))
		Game.voice("pengyue", "xy_raid" if n % 2 == 1 else "xy_raid2", 3)
		# 이따금 들판 건너에서 항우의 고함이 돌아온다
		if n % 3 == 1 and Game.voice_playing():
			m._after_voice = func() -> void: Game.voice("xiangyu", "xy_raided", 3)
	m._do(r, true)
	m.view.shake_at(pid)


# ---------- 옆 칸(땅을 골랐을 때) ----------
## 그 땅과 패왕·제후의 사이: 누가 있는가, 다음 달 누가 치는가, 약속한 땅인가, 틈이 열렸는가
func land_notes(side: Control, pid: String) -> void:
	var wd := w()
	var wrap: float = m.SIDE_W - 60
	if Hegemon.here(wd, pid):
		side.add_child(m._lbl("%s의 본군 %s명이 여기 있다 — 치면 함께 막는다(힘 −%d%%)" % [Hegemon.lord_name(wd), Rules.fmt(int(wd.chu_army.troops)), roundi((1.0 - Hegemon.vigor(wd)) * 100.0)],
			22, Game.HAN, Game.font_bold, wrap))
	var pl := Hegemon.plan(wd)
	if wd.is_mine(pid) and pl.act == "attack" and pl.to == pid:
		side.add_child(m._lbl("다음 달 %s 여기를 친다 — 버틸 가망 %d%%" % [World.i_ga(Hegemon.lord_name(wd)), roundi(Hegemon.hold_odds(wd, pid) * 100.0)], 22, Game.HAN, Game.font_bold, wrap))
	elif wd.is_mine(pid) and pl.act == "move" and pl.goal == pid:
		side.add_child(m._lbl("%s 이쪽으로 오고 있다" % World.i_ga(Hegemon.lord_name(wd)), 22, Color(AMBER), Game.font_bold, wrap))
	var lord := Hegemon.fief_of(wd, pid)
	if lord != "" and wd.is_mine(pid):
		side.add_child(m._lbl("%s의 땅 — 돈과 곡식을 절반만 보낸다" % who_text(lord), 22, Color(AMBER), Game.font_bold, wrap))
	if not wd.is_mine(pid) and int(wd.flags.get("open_" + pid, Plots.NEVER)) >= wd.now():
		side.add_child(m._lbl("틈이 열렸다 — %d달 안에 치면 기습이 된다. %s" % [int(wd.flags["open_" + pid]) - wd.now() + 1, wd.word("open", {}).get(pid, "")], 22, Game.HAN, Game.font_bold, wrap))


## 초나라 땅에서: 팽월에게 이 땅을 치게 한다
func land_raid(side: Control, pid: String) -> void:
	var wd := w()
	if not wd.flags.has("pengyue_ally") or wd.owner(pid) != Hegemon.CHU or not Hegemon.cfg(wd).get("raid", {}).has(pid):
		return
	var why := Hegemon.can_raid(wd, pid)
	var t := "팽월의 유격"
	if why == "":
		t += " — 패왕이 돌아선다" if Hegemon.preview_raid(wd, pid).turns else " — 그래도 돌아서지 않는다"
	side.add_child(m._btn(t, func() -> void: raid(pid), 0.0, why))


func who_text(cid: String) -> String:
	var t: String = w().chars[cid].get("title", "")
	return (t + " " if t != "" else "") + w().cname(cid)


# ---------- 그의 마음 ----------
## 끌림을 막대로. 가장 긴 곳으로 간다 — 숨긴 주사위는 없다.
func dlg_mind() -> void:
	var wd := w()
	wd.flags["g_mind"] = 1        # 길잡이(map_screen.gd의 GUIDE_XY): 그의 마음을 읽어 보았다
	var h := wd.chu_army
	var pl := Hegemon.plan(wd)
	var root: VBoxContainer = m._dialog("", 1440, m._close_dialog)
	var row: HBoxContainer = m._hbox(root, 30)
	row.add_child(m._bust_named(wd.lord(Hegemon.CHU), 340, 442))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	v.add_child(m._lbl("패왕의 마음", 56, Game.INK, Game.font_brush))
	var where := "%s에 있다 · 병사 %s · 지침 %d(힘 −%d%%)" % [wd.pname(h.at), Rules.fmt(int(h.troops)), Hegemon.tired(wd), roundi((1.0 - Hegemon.vigor(wd)) * 100.0)]
	if bool(h.get("cut", false)):
		where += " · 양식 길이 끊겼다"
	if Hegemon.advised(wd):
		where += " · 범증이 곁에 있다"
	v.add_child(m._lbl(where, 24, Game.INK2, null, 980))
	v.add_child(m._rich("[b][color=%s]%s[/color][/b]" % [RED if pl.act == "attack" else "#1E1C1A", next_text(pl)], 28, 980))
	m._hline(v)
	var list: Array = (pl.list as Array).slice(0, 6)
	var hp := Hegemon.home_pull(wd)
	var top := maxf(60.0, float(hp.n))
	for x in list:
		top = maxf(top, float(x.n))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 8)
	v.add_child(g)
	for x in list:
		_mind_row(g, wd.pname(x.to), float(x.n), top, why_text(x), x.to == pl.goal and pl.act in ["move", "attack", "hold"], wd.is_mine(x.to))
	if float(hp.n) > 0.0:
		_mind_row(g, "돌아가 쉰다", float(hp.n), top, why_text(hp), pl.act in ["rest", "home"], false)
	if list.is_empty() and float(hp.n) <= 0.0:
		v.add_child(m._lbl(why_text(pl), 23, Game.INK3))
	m._hline(v, 0.2)
	v.add_child(m._lbl("가장 끌리는 곳으로 간다. 한 달에 싸우지 않는 땅 두 곳을 지나고, 이미 옆에 와 있을 때만 친다. 그래서 다음 달 걸음은 지도의 화살 그대로 일어난다.", 21, Game.INK3, null, 980))
	var tips := []
	if wd.flags.has("pengyue_ally"):
		tips.append("팽월이 초의 뒤를 치면 그쪽으로 돌아선다")
	else:
		tips.append("팽월과 손을 잡으면 그의 뒤를 칠 수 있다")
	tips.append("유방이 있는 곳으로 끌린다")
	tips.append("성벽·병사·훈련이 단단한 성은 비켜 간다")
	tips.append("계략 「거짓 봉화」로 속일 수 있다" + ("(범증이 있으면 덜 속는다)" if Hegemon.advised(wd) else ""))
	v.add_child(m._rich("[color=%s]돌려세우는 길 — %s.[/color]" % [GREEN, " · ".join(PackedStringArray(tips))], 21, 980))
	var ok: Button = m._btn("알겠다", m._close_dialog, 240)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(ok)
	ok.call_deferred("grab_focus")


func _mind_row(g: GridContainer, name: String, n: float, top: float, why: String, on: bool, ours: bool) -> void:
	var lh := HBoxContainer.new()
	lh.add_theme_constant_override("separation", 10)
	lh.custom_minimum_size = Vector2(440, 0)
	g.add_child(lh)
	var nl: Label = m._lbl(name, 25, Game.HAN if on else Game.INK, Game.font_bold)
	nl.custom_minimum_size = Vector2(150, 0)
	lh.add_child(nl)
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(220, 26)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var k := clampf(n / top, 0.0, 1.0)
	var need := clampf(Hegemon.NEED / top, 0.0, 1.0)
	bar.draw.connect(func() -> void:
		bar.draw_rect(Rect2(0, 4, 220, 18), Color(Game.INK, 0.10))
		bar.draw_rect(Rect2(0, 4, 220 * k, 18), Game.HAN if on else (Color(Game.INK, 0.62) if ours else Color(Game.INK, 0.38)))
		bar.draw_line(Vector2(220 * need, 0), Vector2(220 * need, 26), Color(Game.INK, 0.6), 2.0))
	bar.tooltip_text = "세로 금은 몸소 나서는 자리(%d)" % int(Hegemon.NEED)
	lh.add_child(bar)
	lh.add_child(m._lbl(str(maxi(0, roundi(n))), 24, Game.HAN if on else Game.INK2, Game.font_bold))
	var wl: RichTextLabel = m._rich("[color=%s]%s[/color]" % [GRAY, why], 21, 520)
	wl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g.add_child(wl)


# ---------- 제후에게 ----------
## 한신 · 팽월 · 영포: 마음을 얻었는가, 무엇을 주면 오는가, 지금 무엇을 해 주는가
func dlg_lords() -> void:
	var wd := w()
	if m._guide_at == 4:
		wd.flags["g_lords"] = 1
	var root: VBoxContainer = m._dialog("", 1500, m._close_dialog)
	var head: HBoxContainer = m._hbox(root, 20)
	head.add_child(m._lbl("제후에게", 56, Game.INK, Game.font_brush))
	var hs := Hegemon.hearts(wd)
	var need := int(Hegemon.cfg(wd).get("win", {}).get("hearts", 2))
	var hl: Label = m._lbl("해하에 군사를 이끌고 올 사람 %d / %d" % [hs.size(), need], 25, Color(GREEN) if hs.size() >= need else Game.INK3, Game.font_bold)
	hl.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(hl)
	root.add_child(m._lbl("“초군은 곧 무너질 터인데 한신과 팽월에게는 아직 나눠 받은 땅이 없으니, 그들이 오지 않는 것은 당연합니다.” — 장량, 『사기』 항우본기", 22, Game.INK3, null, 1420))
	var row: HBoxContainer = m._hbox(root, 22)
	for cid in Hegemon.cfg(wd).get("lords", []):
		_lord_col(row, cid)
	var ok: Button = m._btn("닫기", m._close_dialog, 260)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(ok)
	m._focus_first(root)


func _lord_col(row: HBoxContainer, cid: String) -> void:
	var wd := w()
	var c: Dictionary = wd.chars[cid]
	var f: Dictionary = Hegemon.cfg(wd).fiefs.get(cid, {})
	var ours: bool = c.faction == wd.player and c.status in ["active", "away"]
	var known: bool = ours or wd.flags.has("%s_ally" % cid) or c.status in ["active", "free", "captive"]
	var won := cid in Hegemon.hearts(wd)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", m._flat(Color(Game.HAN, 0.06) if won else Color(Game.INK, 0.04), Game.HAN if won else Color(Game.INK, 0.4), 3 if won else 2, 16, 12))
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.size_flags_vertical = Control.SIZE_FILL
	row.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size = Vector2(430, 0)
	pc.add_child(v)
	var pic: Portrait = m._bust(cid, 250, 325)
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if not known:
		pic.shade = 1.0
	v.add_child(pic)
	var nh: HBoxContainer = m._hbox(v, 12)
	nh.alignment = BoxContainer.ALIGNMENT_CENTER
	nh.add_child(m._lbl(wd.cname(cid), 40, Game.INK, Game.font_brush))
	if won:
		var s: Label = m._lbl("마음을 얻었다", 20, Game.PAPER, Game.font_bold)
		s.add_theme_stylebox_override("normal", m._flat(Game.HAN, Game.HAN, 0, 10, 2))
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		nh.add_child(s)
	elif c.get("title", "") != "":
		var tl: Label = m._lbl(c.title, 22, Game.INK3)
		tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		nh.add_child(tl)
	v.add_child(m._lbl(state_text(cid), 22, Game.INK2, null, 430))
	var bring: Array = Hegemon.cfg(wd).get("finale", {}).get("bring", {}).get(cid, [])
	if bring.size() == 2:
		v.add_child(m._rich("해하에 [b]%s명[/b]을 이끌고 온다" % Rules.fmt(int(bring[0])), 22, 430))
	v.add_child(m._rich("[color=%s]%s[/color]" % [AMBER, f.get("cost", "")], 21, 430))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)
	if not won:
		var why := Hegemon.can_promise(wd, cid)
		var lands := "·".join(PackedStringArray((f.get("lands", []) as Array).map(func(x): return wd.pname(x))))
		v.add_child(m._btn("「%s」%s 약속한다" % [f.get("title", "왕"), "과 %s" % World.eul(lands) if lands != "" else "의 자리를"], func() -> void: _ask_promise(cid), 430, why))
		if why != "":
			v.add_child(m._lbl(why, 20, Game.INK3, null, 430))
	if cid == "pengyue" and wd.flags.has("pengyue_ally"):
		var wait := Hegemon.raid_wait(wd)
		v.add_child(m._btn("초의 뒤를 쳐 달라" if wait <= 0 else "군사를 다시 모으는 중 — %d달" % wait, func() -> void:
			m._close_dialog()
			m._start_pick("raid", ""), 430, "팽월이 군사를 다시 모으는 중이다" if wait > 0 else ("칠 만한 초나라 땅이 없다" if raid_spots().is_empty() else "")))


## 그 사람이 지금 어디서 무엇을 하는가
func state_text(cid: String) -> String:
	var wd := w()
	var c: Dictionary = wd.chars[cid]
	var note: String = wd.word("lords", {}).get(cid, "")
	if cid == "pengyue" and wd.flags.has("pengyue_ally"):
		return "양 땅의 물가에 숨어 초의 뒤를 친다. 지금까지 %d번." % wd.chu_army.get("raids", []).size()
	if c.status == "away" and c.faction == wd.player:
		return "회남에서 초의 남쪽을 흔들고 있다."
	if c.faction == wd.player and c.status == "active":
		return "%s에 있다. 충성 %d." % [wd.pname(c.at), int(c.loyalty)]
	if c.faction == wd.player and c.status == "captive":
		return "적에게 붙잡혀 있다."
	return note if note != "" else "아직 만나지 못했다."


func _ask_promise(cid: String) -> void:
	var wd := w()
	var f: Dictionary = Hegemon.cfg(wd).fiefs[cid]
	var root: VBoxContainer = m._dialog("", 1100, func() -> void: dlg_lords())
	var row: HBoxContainer = m._hbox(root, 28)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	row.add_child(m._bust_named(cid, 320, 416))
	v.add_child(m._lbl("땅을 약속한다", 56, Game.INK, Game.font_brush))
	v.add_child(m._lbl("%s %s 세운다." % [World.eul(wd.cname(cid)), World.ro(f.title)], 28, Game.INK, Game.font_bold))
	var bring: Array = Hegemon.cfg(wd).get("finale", {}).get("bring", {}).get(cid, [])
	var gain := ["마음을 얻는다 — 등을 돌리지 않는다"]
	if bring.size() == 2:
		gain.append("해하에 %s명을 이끌고 온다" % Rules.fmt(int(bring[0])))
	v.add_child(m._rich("[color=%s][b]얻는 것[/b][/color]  %s" % [GREEN, " · ".join(PackedStringArray(gain))], 24, 640))
	v.add_child(m._rich("[color=%s][b]내주는 것[/b][/color]  %s · 땅을 바라고 따라온 다른 장수들의 충성 −2" % [RED, f.cost], 24, 640))
	var h: HBoxContainer = m._hbox(v, 14)
	h.add_child(m._btn("약속한다", func() -> void:
		var r := Hegemon.promise(wd, cid)
		Events.check(wd)
		m._do(r, true)
		if r.get("ok", false):
			var t := Game.voice(cid, "xy_fief", 4)
			if t != "" and m._dlg == null:
				m._toast_say(cid, t), 240))
	h.add_child(m._btn("아직은", func() -> void: dlg_lords(), 200))
	m._focus_first(h)


# ---------- 해하 ----------
## 마지막 싸움: 두 편의 군사가 어디서 얼마나 오는지 늘어놓고, 직접 싸우거나 맡긴다
func dlg_finale() -> void:
	var wd := w()
	var f := Hegemon.finale(wd)
	var root: VBoxContainer = m._dialog("", 1640, m._close_dialog)
	var row: HBoxContainer = m._hbox(root, 26)
	row.add_child(m._versus_side(f.att.leader, true, true, wd.player))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.custom_minimum_size = Vector2(980, 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	row.add_child(m._versus_side(f.def.leader, false, true, Hegemon.CHU))
	v.add_child(m._lbl("해하로", 64, Game.HAN, Game.font_brush))
	v.add_child(m._lbl("모든 길의 군사가 한곳에 모인다. 여덟 해의 싸움을 여기서 끝낸다.", 24, Game.INK2, null, 960))
	m._hline(v)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 40)
	v.add_child(g)
	var a := VBoxContainer.new()
	a.custom_minimum_size = Vector2(460, 0)
	a.add_theme_constant_override("separation", 3)
	g.add_child(a)
	a.add_child(m._rich("[color=%s][b]한 %s명[/b][/color]" % [RED, Rules.fmt(int(f.att.troops))], 30))
	a.add_child(m._rich("우리 땅에서 [b]%s[/b]  [color=%s](땅마다 절반)[/color]" % [Rules.fmt(int(f.mine)), GRAY], 23))
	for x in f.guests:
		a.add_child(m._rich("[color=%s][b]%s[/b][/color]의 군사 [b]%s[/b]" % [GREEN, who_text(x[0]), Rules.fmt(int(x[1]))], 23))
	for cid in Hegemon.cfg(wd).lords:
		if not cid in Hegemon.hearts(wd):
			a.add_child(m._rich("[color=%s]%s 오지 않는다[/color]" % [GRAY, World.eun(wd.cname(cid))], 21))
	var b := VBoxContainer.new()
	b.custom_minimum_size = Vector2(460, 0)
	b.add_theme_constant_override("separation", 3)
	g.add_child(b)
	b.add_child(m._rich("[color=%s][b]초 %s명[/b][/color]" % [GREEN, Rules.fmt(int(f.def.troops))], 30))
	b.add_child(m._rich("패왕의 본군 [b]%s[/b]" % Rules.fmt(int(wd.chu_army.troops)), 23))
	b.add_child(m._rich("남은 성에서 [b]%s[/b]" % Rules.fmt(int(f.def.troops) - int(wd.chu_army.troops)), 23))
	b.add_child(m._rich("지침 [b]%d[/b] — 힘 [b]−%d%%[/b]" % [Hegemon.tired(wd), roundi((1.0 - Hegemon.vigor(wd)) * 100.0)], 23))
	m._hline(v, 0.2)
	v.add_child(m._lbl("쓰는 곡식 %s석%s" % [Rules.fmt(int(f.food)), " (양왕 팽월이 절반을 댄다)" if wd.flags.has("promised_pengyue") else ""], 22, Game.INK3))
	var o := Hegemon.finale_odds(wd)
	var col := GREEN if o >= 0.7 else (AMBER if o >= 0.4 else RED)
	v.add_child(m._rich("맡기면 이길 가능성 [b][color=%s]약 %d%%[/color][/b]   [color=%s]지면 패왕이 숨을 돌린다(지침 −15)[/color]" % [col, roundi(o * 100.0), GRAY], 28, 960))
	var h: HBoxContainer = m._hbox(v, 14)
	var no := Hegemon.can_finale(wd)
	for hid in m._heroes_in([f.att.leader] + m._heroes_all()):
		h.add_child(m._btn("직접 싸운다 (%s)" % wd.cname(hid), func() -> void: _go_finale("direct", hid), 300, no))
	h.add_child(m._btn("맡긴다", func() -> void: _go_finale("auto", ""), 200, no))
	h.add_child(m._btn("아직은", m._close_dialog, 180))
	m._focus_first(h)
	Game.sfx("gong", -10.0)


func _go_finale(mode: String, hid: String) -> void:
	var wd := w()
	var r := Hegemon.go_finale(wd, mode)
	if not r.get("ok", false):
		m._do(r)
		return
	m._close_dialog()
	if mode == "direct":
		m.direct_battle.emit(finale_setup(r.finale, hid), {"kind": "finale", "finale": r.finale})
		return
	m._pump()


## 전투 장면에 넘길 설정(story.gd의 "hanxia" — 한군이 이끄는 해하)
func finale_setup(f: Dictionary, hid: String) -> Dictionary:
	var wd := w()
	var chu: Dictionary = wd.factions[Hegemon.CHU]
	var s := Story.cfg_of("hanxia")
	var pa := BattleCalc.power(wd, f.att, maxf(1.0, float(f.att.troops)))
	var pd := BattleCalc.power(wd, f.def, maxf(1.0, float(f.def.troops)))
	var wit := BattleCalc.sharpest(wd, f.def)
	var party: Array = [f.att.leader] + Array(f.att.lieuts)
	s.merge({"hero_id": hid, "hero": wd.cname(hid), "us_troops": int(f.att.troops), "them_troops": int(f.def.troops), "us_train": float(f.att.train), "them_train": float(f.def.train),
		"allies": party.filter(func(x): return x != "" and x != hid), "guests": f.guests.map(func(x): return x[0]), "sung": bool(f.def.sung), "trapped": false,
		"them_name": chu.name, "them_color": chu.color, "them_seal": chu.seal, "them_leader": wd.cname(f.def.leader), "them_id": f.def.leader,
		"them_wit": wit.wit, "them_wit_id": wit.id, "them_wit_name": wit.name, "vigor": Hegemon.vigor(wd), "fanzeng": Hegemon.advised(wd),
		"ratio": pd / maxf(1.0, pa), "odds": Hegemon.finale_odds(wd, 20), "campaign": true, "when": "기원전 %d년 %d월" % [-wd.year, wd.month]}, true)
	return s
