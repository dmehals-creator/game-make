## 유방이 아닌 임금의 판(lords.gd)과 잦은 침입(raids.gd)이 지도 화면에 다는 것들:
## 세 걸음의 띠와 목표 · 천하를 기울이는 나라 · 위 띠의 막대 · 우리 땅을 노리는 적의 쪽지(한 번 눌러 군사를 채운다) · 걸음이 바뀔 때의 큰 글씨.
## 글과 단추를 만드는 도구는 천하 지도 화면(map_screen.gd)의 것을 빌려 쓴다.
class_name RealmView
extends RefCounted

const RED := "#B3261E"
const GRAY := "#6B645B"
const GREEN := "#2F6F62"
const NUM := ["", "一", "二", "三"]

var m                            # 천하 지도 화면


func _init(screen) -> void:
	m = screen


func w() -> World:
	return m.w


func on() -> bool:
	return Lords.on(w())


# ---------- 위 띠 ----------
## 초의 경계(항우의 판에서는 제후의 이반): [이름, 풀이]
func gauge() -> Array:
	var wd := w()
	if wd.player == Lords.CHU:
		return ["제후의 이반", "제후들이 초를 얼마나 미워하는가. 60을 넘으면 넉 달에 한 나라씩 등을 돌리고, 85에 이르면 모두 손을 잡고 초를 친다. 땅을 힘으로 빼앗으면 오르고, 땅을 돌려주거나 약속을 지키면 내린다."]
	if on():
		return ["초의 경계", "초나라가 우리를 얼마나 경계하는가. 60을 넘으면 범증의 첩자가 장수들을 흔들고, 85에 이르면 항우가 온다. 땅을 힘으로 빼앗으면 오르고, 스스로 따르게 하면 오르지 않는다."]
	return ["초의 경계", "초나라가 한을 얼마나 경계하는가. 60을 넘으면 범증의 첩자가 장수들을 흔들고, 85에 이르면 항우가 서쪽으로 온다. 관중 밖의 땅을 힘으로 빼앗으면 크게 오르고, 스스로 따르게 하면 오르지 않는다."]


## 위 띠의 오른쪽: 천하가 기울기까지 남은 달. [글, 풀이, 얼마 안 남았는가]
func left() -> Array:
	var wd := w()
	var n := Lords.tilt_left(wd)
	if n >= 0:
		return ["천하가 기울기까지 %d달" % n, "한 턴은 한 달. %s 땅을 %d곳 아래로 끌어내리지 못하면 %d달 뒤에 진다." % [String(wd.flags.tilt_name) + "의", Lords.TILT, n], true]
	return ["", "한 턴은 한 달. 정해진 기한은 없다. 다만 다른 한 나라가 땅 %d곳을 차지하면 천하가 기운다." % Lords.TILT, false]


# ---------- 옆 칸 ----------
## 세 걸음의 띠와 지금 걸음의 목표, 천하를 기울이는 나라
func goals(side: Control) -> void:
	var wd := w()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	side.add_child(row)
	for n in range(1, 4):
		var here: bool = n == wd.act
		var pc := PanelContainer.new()
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pc.add_theme_stylebox_override("panel", m._flat(Game.HAN if here else Color(Game.INK, 0.05), Game.HAN if here else Color(Game.INK, 0.25), 1, 4, 2))
		pc.tooltip_text = Lords.step_words(wd, n)
		row.add_child(pc)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -6)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.add_child(v)
		var col: Color = Game.PAPER if here else (Game.INK3 if n < wd.act else Game.INK4)
		v.add_child(m._lbl(NUM[n], 18, col, Game.font_title, 0.0, HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(m._lbl(Lords.STEP_NAMES[n], 21, col, Game.font_bold, 0.0, HORIZONTAL_ALIGNMENT_CENTER))
	var v2 := VBoxContainer.new()
	v2.add_theme_constant_override("separation", 3)
	side.add_child(v2)
	v2.add_child(m._lbl("목표 — " + wd.word("goal"), 25, Game.INK, Game.font_bold, m.SIDE_W - 60))
	for g in Lords.goals(wd):
		var now: String = "얻음" if g.ok else g.now
		if not g.ok and g.pid != "":
			now += " · 병 %s" % Rules.fmt(int(wd.provs[g.pid].troops))
		v2.add_child(m._rich("[color=%s]%s[/color] %s  [color=%s]%s[/color]" % [RED if g.ok else GRAY, "■" if g.ok else "□", g.text, GREEN if g.ok else GRAY, now], 23))
	_rival(v2)


## 땅이 가장 많은 다른 나라: 스물두 곳에 이르면 여섯 달을 센다
func _rival(v: Control) -> void:
	var wd := w()
	var f := Lords.biggest(wd)
	if f == "":
		return
	var n := wd.provs_of(f).size()
	var hot := n >= Lords.TILT_WARN[0]
	var tl := Lords.tilt_left(wd)
	var l: Label = m._lbl("%s 땅 %d곳 — %s" % [wd.fname(f), n, "%d달 안에 %d곳 아래로 줄여야 한다" % [tl, Lords.TILT] if tl >= 0 else "%d곳에 이르면 천하가 기운다" % Lords.TILT],
		21, Game.HAN if hot or tl >= 0 else Game.INK3, Game.font_bold if hot or tl >= 0 else null, m.SIDE_W - 60)
	l.tooltip_text = "다른 한 나라가 땅 %d곳을 차지하고 여섯 달이 지나면 이 판은 끝난다. 그 나라와 싸워 땅을 빼앗거나, 그 나라와 싸우는 나라를 돕는다." % Lords.TILT
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_child(l)
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(m.SIDE_W - 60, 12)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := Color(wd.factions[f].color)
	bar.draw.connect(func() -> void:
		var r := Rect2(0, 1, bar.size.x, 9)
		bar.draw_rect(r, Color(Game.INK, 0.10))
		bar.draw_rect(Rect2(0, 1, bar.size.x * clampf(float(n) / Lords.TILT, 0.0, 1.0), 9), col)
		bar.draw_rect(r, Color(Game.INK, 0.45), false, 1.2))
	v.add_child(bar)


# ---------- 우리 땅을 노리는 적 ----------
## 땅의 칸에 다는 쪽지: 누가 언제 오는가, 얼마면 돌아서는가, 한 번 눌러 이웃의 군사를 채운다
func omen_note(side: Control, pid: String) -> void:
	var wd := w()
	var o := Raids.eye(wd, pid)
	if o.is_empty():
		return
	if o.has("beside"):
		if Raids.turning(wd, Raids.omen_at(wd, o.beside)).is_empty() or int(wd.provs[pid].troops) >= int(o.ask):
			return
	var need := Raids.enough(wd, o)
	var lack := need - int(wd.provs[pid].troops)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", m._flat(Color(Game.HAN, 0.07) if lack > 0 else Color(GREEN, 0.08), Game.HAN if lack > 0 else Color(GREEN), 2, 12, 8))
	side.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	pc.add_child(v)
	var when := "다음 달 끝에" if int(o.made) >= wd.now() else "이번 달 끝에"
	var who := "%s의 %s 군사" % [wd.fname(o.by), wd.pname(o.from)]
	var with := Raids.other(wd, o)
	if not with.is_empty():
		who += "와 %s 군사" % (wd.pname(with[1]) if with[0] == o.by else "%s의 %s" % [wd.fname(with[0]), wd.pname(with[1])])
	v.add_child(m._lbl("%s 이 땅을 노린다 — %s" % [World.i_ga(who), when] if not o.has("beside") else "%s 막혀 %s군이 이리로 길을 튼다 — %s" % [World.i_ga(wd.pname(o.beside)), wd.fname(o.by), when], 22, Game.HAN if lack > 0 else Color(GREEN), Game.font_bold, m.SIDE_W - 92))
	if lack <= 0:
		var b := Raids.turning(wd, o)
		if o.get("bent", false):
			v.add_child(m._lbl("마음을 굳혀 꼭 온다. 이만한 군사면 넉넉히 막는다(%s). 발을 묶으려면 계략이나 화친." % Rules.fmt(need), 21, Game.INK2, null, m.SIDE_W - 92))
			return
		if b.is_empty():
			v.add_child(m._lbl("이만한 군사면 보고 돌아선다" + ("(%s이면 넉넉하다)." % Rules.fmt(need) if need > 0 else "."), 21, Game.INK2, null, m.SIDE_W - 92))
			return
		v.add_child(m._lbl("이리로는 오지 못한다. 대신 %s 길을 틀 수 있다(군사 %s이면 막는다)." % [World.ro(wd.pname(b.to)), Rules.fmt(int(b.ask))], 21, Game.INK2, null, m.SIDE_W - 92))
		v.add_child(m._btn("%s 본다" % World.eul(wd.pname(b.to)), func() -> void: m._select(b.to), m.SIDE_W - 92))
		return
	v.add_child(m._lbl(("마음을 굳혀 꼭 온다. 군사 %s이면 넉넉히 막는다 — %s 모자란다." if o.get("bent", false) else "군사 %s이면 돌아선다 — %s 모자란다.") % [Rules.fmt(need), Rules.fmt(lack)], 21, Game.INK2, null, m.SIDE_W - 92))
	var h := Advice.helper(wd, pid, true)
	var free := not Raids.rush(wd, pid).is_empty()
	if h[0] != "" and int(h[1]) >= 1000:
		var n := mini(int(h[1]), int(ceilf(float(lack) / 500.0)) * 500)
		var why := "이번 달 할 일을 다 썼다" if not free and wd.orders_left <= 0 else ""
		v.add_child(m._btn("%s에서 %s명을 보낸다" % [wd.pname(h[0]), Rules.fmt(n)], func() -> void: m._do(Orders.move(wd, h[0], pid, [], n)), m.SIDE_W - 92, why))
		if free:
			v.add_child(m._lbl("막으러 보내는 첫 군사는 할 일을 쓰지 않는다.", 20, Game.INK3, null, m.SIDE_W - 92))
		if n < lack:
			v.add_child(m._lbl("그래도 %s 모자란다. 징병이나 계략(허장성세 · 군량 끊기%s)을 더한다." % [Rules.fmt(lack - n), " · 화친" if on() else ""], 20, Game.INK3, null, m.SIDE_W - 92))
	else:
		v.add_child(m._lbl("이웃에 나눌 군사가 없다. 징병이나 계략(허장성세 · 군량 끊기%s)으로 막는다." % (" · 화친" if on() else ""), 20, Game.INK3, null, m.SIDE_W - 92))


## 아무 땅도 고르지 않았을 때의 옆 칸: 노리는 적이 있으면 그 땅으로 가는 단추
func omen_btns(side: Control) -> void:
	var wd := w()
	for o in wd.omens:
		var pid: String = o.to
		var ok := Raids.enough(wd, o) <= int(wd.provs[pid].troops)
		var alt := Raids.turning(wd, o)
		if not alt.is_empty():
			pid = alt.to
			ok = false
		var b: Button = m._btn((("%s군이 %s 친다 — 막을 군사는 찼다" if o.get("bent", false) else "%s군이 %s 노린다 — 군사가 찼다") if ok else "%s군이 %s 노린다!") % [wd.fname(o.by), World.eul(wd.pname(pid))] if alt.is_empty() else "%s군이 %s 길을 튼다!" % [wd.fname(o.by), World.ro(wd.pname(pid))], func() -> void: m._select(pid), m.SIDE_W - 60)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_color_override("font_color", Color(GREEN) if ok else Game.HAN)
		side.add_child(b)


# ---------- 걸음이 바뀔 때 ----------
func card() -> bool:
	var wd := w()
	if not on() or not wd.flags.has("act_card") or m.quiet:
		return false
	var n := clampi(int(wd.flags["act_card"]), 1, 3)
	wd.flags.erase("act_card")
	m.acts.letters([["%s  %s" % [Lords.title(wd), wd.cname(wd.lord(wd.player))], 40, Game.HAN, Game.font_title], [Lords.STEP_NAMES[n], 128, Game.INK, Game.font_brush], [Lords.step_words(wd, n), 30, Game.INK, Game.font_bold]])
	return true
