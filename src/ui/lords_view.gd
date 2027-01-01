extends Control
## 임금 고르기(M4-8): 그해 땅을 가진 임금들의 초상과, 손을 댄 임금의 땅 · 군사 · 어려움 · 세 걸음.
## 고르면 저장 자리의 이름(hanzhong · hanzhong_chu …)을 알린다. 규칙은 src/strategy/lords.gd, 글은 data/lords.json.

signal chosen(slot: String)
signal resumed(slot: String)
signal closed

const CARD := Vector2(196, 252)
const SIDE := 690.0

var era := "hanzhong"
var ui: CanvasLayer                 # 글자와 단추의 모양(screens.gd)
var first := ""                     # 처음에 손을 대고 있을 임금("" = 하던 이야기가 있는 임금, 없으면 유방)
var _side: VBoxContainer
var _cards := {}
var _kept := {}                     # {임금: 하던 이야기}
var _at := ""
var _next: Button                   # 오른쪽 칸의 첫 단추(이어 하기 · 이야기를 시작한다)
var _soft := false                  # 지금의 누름은 고르기만 한다(마우스로 다른 임금을 눌렀다)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var e := Eras.info(era)
	var dim := ColorRect.new()
	dim.color = Color(Game.PAPER, 0.66)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var v := VBoxContainer.new()
	v.position = Vector2(70, 30)
	v.size = Vector2(1780, 1020)
	v.add_theme_constant_override("separation", 10)
	add_child(v)
	var hd := HBoxContainer.new()
	hd.add_theme_constant_override("separation", 22)
	v.add_child(hd)
	hd.add_child(ui._label(e.name, 78, Game.INK, Game.font_brush, HORIZONTAL_ALIGNMENT_LEFT))
	for x in [[e.hanja, 36, Game.HAN, Game.font_title, Control.SIZE_SHRINK_CENTER], ["기원전 %s년 · 누구의 천하인가." % e.year, 28, Game.INK2, Game.font_body, Control.SIZE_SHRINK_END]]:
		var l: Label = ui._label(x[0], x[1], x[2], x[3], HORIZONTAL_ALIGNMENT_LEFT)
		l.size_flags_vertical = x[4]
		hd.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 30)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(row)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.custom_minimum_size = Vector2(5 * CARD.x + 48.0, 3 * CARD.y + 24.0)
	grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(grid)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(SIDE, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Game.PAPER, 0.95)
	sb.border_color = Game.INK
	sb.set_border_width_all(2)
	sb.set_content_margin_all(22)
	pc.add_theme_stylebox_override("panel", sb)
	row.add_child(pc)
	_side = VBoxContainer.new()
	_side.add_theme_constant_override("separation", 8)
	pc.add_child(_side)
	var fresh := 0
	for f in Lords.list(era):
		var k := Eras.saved(Lords.slot(era, f))
		if not k.is_empty():
			_kept[f] = k
			if first == "" and int(k.at) > fresh:
				fresh = int(k.at)
	if first == "":
		first = Lords.HAN
		for f in _kept:
			if int(_kept[f].at) == fresh:
				first = f
	for f in Lords.list(era):
		_cards[f] = _card(f)
		grid.add_child(_cards[f])
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 20)
	v.add_child(foot)
	foot.add_child(ui._button("돌아가기", func() -> void: closed.emit(), 260))
	var tip: Label = ui._label("누구로 하든 지도와 사람과 싸움의 규칙은 같다. 유방의 이야기에는 그림자극과 이름난 싸움이 함께 있다.", 21, Game.INK3, Game.font_body, HORIZONTAL_ALIGNMENT_LEFT)
	tip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(tip)
	show_lord(first)
	_cards[first].call_deferred("grab_focus")


func _card(f: String) -> Button:
	var d := Lords.brief(era, f)
	var b := Button.new()
	b.custom_minimum_size = CARD
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_stylebox_override("normal", _line(Color(Game.PAPER, 0.93), Game.INK3, 2))
	for st in ["hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, _line(Color(Game.PAPER.lerp(Game.GOLD, 0.14), 0.97), Game.HAN, 3))
	b.add_theme_stylebox_override("focus", _line(Color(0, 0, 0, 0), Game.HAN, 5))
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 6.0
	box.offset_top = 6.0
	box.offset_right = -6.0
	box.offset_bottom = -4.0
	box.add_theme_constant_override("separation", 0)
	b.add_child(box)
	var pic := Portrait.make(d.lord, Vector2(CARD.x - 12.0, 176), Portrait.FACE, "")
	pic.on_paper = true
	pic.edge = 0.08
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(pic)
	var nr := HBoxContainer.new()
	nr.alignment = BoxContainer.ALIGNMENT_CENTER
	nr.add_theme_constant_override("separation", 8)
	box.add_child(nr)
	nr.add_child(_seal(d.seal, d.color, 19))
	nr.add_child(ui._label(d.name, 34, Game.INK, Game.font_brush))
	box.add_child(ui._label("하던 이야기" if _kept.has(f) else stars(int(d.hard)), 17 if _kept.has(f) else 16, Game.HAN if _kept.has(f) else Game.INK3, Game.font_bold))
	ui._ghost(box)
	# 마우스가 지나가기만 해서는 바꾸지 않는다: 오른쪽 단추로 가는 길에 다른 임금으로 바뀌면 안 된다
	b.focus_entered.connect(func() -> void:
		if _at != f:
			_soft = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
			Game.sfx("ui_move", -10.0)
			show_lord(f))
	b.pressed.connect(func() -> void:
		if not _soft:
			Game.sfx("ui_ok", -4.0)
			_go(f))
	b.button_up.connect(func() -> void: _soft = false)
	return b


## 고른 임금의 카드를 누르면: 하던 이야기가 없으면 바로 시작하고, 있으면 오른쪽의 「이어 하기 · 처음부터」로 옮겨 간다
func _go(f: String) -> void:
	if _kept.has(f):
		_next.grab_focus()
	else:
		chosen.emit(Lords.slot(era, f))


## 오른쪽 단추에서 물러나면 그 임금의 카드로(카드에서 물러나면 시대 고르기 — main.gd)
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		var o := get_viewport().gui_get_focus_owner()
		if o != null and _side.is_ancestor_of(o):
			_cards[_at].grab_focus()
			get_viewport().set_input_as_handled()


static func stars(n: int) -> String:
	return "★".repeat(n) + "☆".repeat(5 - n)


func _line(bg: Color, col: Color, w: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = col
	s.set_border_width_all(w)
	return s


func _seal(t: String, col: Color, size: int) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(3)
	s.content_margin_left = 5
	s.content_margin_right = 5
	s.content_margin_top = 0
	s.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(ui._label(t, size, Game.over(col), Game.font_title))
	return p


## 오른쪽 칸: 고른 임금의 모든 것
func show_lord(f: String) -> void:
	_at = f
	for c in _side.get_children():
		_side.remove_child(c)
		c.queue_free()
	var d := Lords.brief(era, f)
	var wd := SIDE - 44.0
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	_side.add_child(top)
	var pic := Portrait.make(d.lord, Vector2(200, 260), Portrait.BUST, "")
	pic.on_paper = true
	pic.live = true
	pic.edge = 0.08
	top.add_child(pic)
	var r := VBoxContainer.new()
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_theme_constant_override("separation", 4)
	top.add_child(r)
	var nr := HBoxContainer.new()
	nr.add_theme_constant_override("separation", 12)
	r.add_child(nr)
	nr.add_child(ui._label(d.name, 56, Game.INK, Game.font_brush, HORIZONTAL_ALIGNMENT_LEFT))
	for x in [[d.hanja, 26, Game.on_paper(Color(d.color)), Game.font_title], [d.tag, 24, Game.INK2, Game.font_bold]]:
		var l: Label = ui._label(x[0], x[1], x[2], x[3])
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		nr.add_child(l)
	r.add_child(ui._label(d.line, 22, Game.INK2, Game.font_body, HORIZONTAL_ALIGNMENT_LEFT, wd - 224.0))
	r.add_child(ui._label("땅 %d곳 · 군사 %s · 장수 %d명" % [d.lands, Rules.fmt(d.troops), d.people], 22, Game.INK, Game.font_bold, HORIZONTAL_ALIGNMENT_LEFT))
	r.add_child(ui._label("어려움 %s" % stars(int(d.hard)), 22, Game.HAN, Game.font_bold, HORIZONTAL_ALIGNMENT_LEFT))
	var map := MiniLand.new()
	map.era = era
	map.who = f
	map.custom_minimum_size = Vector2(wd, 170)          # 글이 긴 임금이면 지도가 낮아진다(아래의 「돌아가기」가 밀려나지 않게)
	map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side.add_child(map)
	for x in [["좋은 점", d.good, Color(Game.CHU)], ["어려운 점", d.bad, Game.HAN]]:
		_pair(x[0], x[1], x[2], wd)
	var i := 0
	for s in d.steps:
		i += 1
		_pair(["첫 걸음", "둘째 걸음", "마지막", "넷째"][i - 1] if f != Lords.HAN else "%d막" % (i + d.act0 - 1), s, Game.INK, wd)
	var bs := HBoxContainer.new()
	bs.add_theme_constant_override("separation", 12)
	_side.add_child(bs)
	var slot := Lords.slot(era, f)
	if _kept.has(f):
		bs.add_child(ui._button("이어 하기 — %s" % _kept[f].date, func() -> void: resumed.emit(slot), 390))
		bs.add_child(ui._button("처음부터", func() -> void: chosen.emit(slot), 240))
		if _kept[f].old:
			_side.add_child(ui._label("하던 이야기는 예전 지도로 이어집니다. 새 지도는 「처음부터」에서 열립니다.", 19, Game.HAN, Game.font_bold, HORIZONTAL_ALIGNMENT_LEFT, wd))
	else:
		bs.add_child(ui._button("%s의 이야기를 시작한다" % d.name, func() -> void: chosen.emit(slot), wd))
	# 방향 단추: 왼쪽은 그 임금의 카드로, 위아래로는 다른 임금에게 새지 않는다
	var row := bs.get_children()
	_next = row[0]
	for k in row.size():
		var self_at := NodePath(".")
		row[k].focus_neighbor_left = row[k].get_path_to(_cards[f] if k == 0 else row[k - 1])
		row[k].focus_neighbor_right = self_at if k == row.size() - 1 else row[k].get_path_to(row[k + 1])
		row[k].focus_neighbor_top = self_at
		row[k].focus_neighbor_bottom = self_at
	if f == Lords.HAN:
		var bag: Dictionary = Game.settings.bags.get(era, {})
		if not bag.is_empty() and not _kept.has(f):
			var n := 0
			for who in bag:
				n += (bag[who] as Array).size()
			_side.add_child(ui._label("앞 이야기에서 얻은 보물 %d개를 지니고 시작한다" % n, 19, Color("#7A3B6B"), Game.font_bold, HORIZONTAL_ALIGNMENT_LEFT, wd))


func _pair(k: String, t: String, col: Color, wd: float) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	_side.add_child(h)
	var a: Label = ui._label(k, 20, col, Game.font_bold, HORIZONTAL_ALIGNMENT_LEFT)
	a.custom_minimum_size = Vector2(96, 0)
	a.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(a)
	h.add_child(ui._label(t, 20, Game.INK2, Game.font_body, HORIZONTAL_ALIGNMENT_LEFT, wd - 108.0))


## 천하의 서른 고을을 점과 길로: 고른 임금의 땅은 크고 짙게, 이름을 달아
class MiniLand:
	extends Control
	var era := ""
	var who := ""

	func _draw() -> void:
		var d := Lords.scene(era, who)
		draw_rect(Rect2(Vector2.ZERO, size), Color(Game.INK, 0.045))
		var at := {}
		for pid in d.provinces:
			var p: Array = d.provinces[pid].get("pos", [0.5, 0.5])
			at[pid] = Vector2(22.0 + float(p[0]) * (size.x - 44.0), 12.0 + float(p[1]) * (size.y - 30.0))
		for r in d.roads:
			if at.has(r.a) and at.has(r.b):
				draw_line(at[r.a], at[r.b], Color(Game.INK, 0.20), 1.5, true)
		var f := Game.font_bold
		var used: Array[Rect2] = []
		for pid in at:
			var big: bool = d.provinces[pid].owner == who
			used.append(Rect2(at[pid] - Vector2.ONE * (12.0 if big else 6.0), Vector2.ONE * (24.0 if big else 12.0)))
		for pid in at:
			var o: String = d.provinces[pid].owner
			var col := Color(d.factions[o].color)
			if o == who:
				draw_circle(at[pid], 11.0, Color(Game.PAPER))
				draw_circle(at[pid], 9.0, col)
				draw_arc(at[pid], 12.0, 0.0, TAU, 28, Color(Game.HAN), 2.0, true)
			else:
				draw_circle(at[pid], 5.5, Color(col, 0.62))
		# 이름: 우리 땅부터, 빈자리(아래 · 위 · 오른쪽 · 왼쪽)를 찾아서. 남의 땅은 자리가 없으면 적지 않는다
		for mine in [true, false]:
			for pid in at:
				if (d.provinces[pid].owner == who) != mine:
					continue
				var t: String = d.provinces[pid].name
				var fs := 17 if mine else 12
				var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				var r := 14.0 if mine else 7.0
				var spots := [Vector2(-w / 2.0, r + fs * 0.85), Vector2(-w / 2.0, -r - 1.0), Vector2(r + 1.0, fs * 0.36), Vector2(-r - w - 1.0, fs * 0.36)]
				var pick := -1
				for i in spots.size():
					var box := Rect2(at[pid] + spots[i] + Vector2(0, -fs * 0.8), Vector2(w, fs * 0.95))
					if not used.any(func(q): return q.intersects(box)) and Rect2(Vector2.ZERO, size).encloses(box):
						pick = i
						used.append(box)
						break
				if pick < 0 and not mine:
					continue
				var c: Vector2 = at[pid] + spots[maxi(0, pick)]
				draw_string_outline(f, c, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(Game.PAPER, 0.9))
				draw_string(f, c, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Game.INK if mine else Color(Game.INK, 0.5))
