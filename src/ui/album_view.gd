extends PanelContainer
## 기록첩 화면: 펼친 책 한 장. 왼쪽 = 함께한 사람·보물·협공·지난 판, 오른쪽 = 갈림길·기연·판의 이름·천하를 얻은 임금.
## 칸에 손을 대면(마우스·패드) 맨 아래 한 줄이 풀이해 주고, 함께한 사람을 누르면 한마디 한다. 내용은 album.gd.

signal closed

const RelicArt = preload("res://src/ui/relic_art.gd")
const Companion = preload("res://src/battle/companion.gd")
const PAGE := 838.0

var w: World                   # 이름과 제목을 읽을 처음 모습의 세상(지금 판이 아님)
var era := ""                  # 펼친 갈피(시나리오 이름)
var _tip: RichTextLabel
var _first: Button
var _worlds := {}


func _ready() -> void:
	if era == "":
		era = String(Album.runs[0].get("scen", "hanzhong")) if not Album.runs.is_empty() else String(Eras.latest().get("era", "hanzhong"))
	_open(era, false)


## 한 시대의 갈피를 펼친다
func _open(id: String, tab: bool) -> void:
	era = id
	if not _worlds.has(id):
		_worlds[id] = World.new_game(id, 1)
	w = _worlds[id]
	for c in get_children():
		remove_child(c)
		c.queue_free()
	custom_minimum_size = Vector2(1800, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 22)
	v.add_child(head)
	head.add_child(_lbl("기록첩", 58, Game.INK, Game.font_brush))
	var here: Button = null
	for q in Eras.open_ids():
		var b := _tab(q)
		head.add_child(b)
		if q == id:
			here = b
	var sub := _lbl("판이 끝나도 남는 것. 칸에 손을 대면 아래에 풀이가 나온다.", 22, Game.INK3)
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(sub)
	_first = Button.new()
	_first.text = "덮는다"
	_first.custom_minimum_size = Vector2(200, 52)
	_first.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_first.pressed.connect(func() -> void:
		Game.sfx("ui_ok", -4.0)
		closed.emit())
	head.add_child(_first)
	var book := HBoxContainer.new()
	book.add_theme_constant_override("separation", 26)
	v.add_child(book)
	var left := _page(book)
	var fold := ColorRect.new()          # 책의 접힌 자리
	fold.color = Color(Game.INK, 0.22)
	fold.custom_minimum_size = Vector2(2, 0)
	book.add_child(fold)
	var right := _page(book)
	_people(left)
	_relics(left)
	_duos(left)
	_runs(left)
	_ways(right)
	_meets(right)
	_names(right)
	_kings(right)
	var line := ColorRect.new()
	line.color = Color(Game.INK, 0.35)
	line.custom_minimum_size = Vector2(0, 2)
	v.add_child(line)
	_tip = RichTextLabel.new()
	_tip.bbcode_enabled = true
	_tip.scroll_active = false
	_tip.custom_minimum_size = Vector2(0, 58)
	_tip.add_theme_font_override("normal_font", Game.font_body)
	_tip.add_theme_font_override("bold_font", Game.font_bold)
	_tip.add_theme_font_size_override("normal_font_size", 22)
	_tip.add_theme_font_size_override("bold_font_size", 23)
	_tip.add_theme_color_override("default_color", Game.INK2)
	v.add_child(_tip)
	_say_tip("")
	(here if tab else _first).call_deferred("grab_focus")


## 책 옆구리에 붙은 갈피: 시대의 이름
func _tab(id: String) -> Button:
	var e := Eras.info(id)
	var on := id == era
	var b := Button.new()
	b.text = "%s년 %s" % [e.year, e.name]
	b.custom_minimum_size = Vector2(190, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_override("font", Game.font_bold)
	b.add_theme_font_size_override("font_size", 23)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Game.PAPER if on else Game.INK2)
	var bg := Game.HAN if on else Color(Game.PAPER.darkened(0.05), 1.0)
	b.add_theme_stylebox_override("normal", _box(bg, Game.HAN if on else Color(Game.INK, 0.5), 2))
	b.add_theme_stylebox_override("hover", _box(bg.lerp(Game.GOLD, 0.2), Game.GOLD, 2))
	b.add_theme_stylebox_override("pressed", _box(bg.lerp(Game.GOLD, 0.35), Game.GOLD, 2))
	b.add_theme_stylebox_override("hover_pressed", _box(bg.lerp(Game.GOLD, 0.35), Game.GOLD, 2))
	b.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), Game.INK if on else Game.HAN, 4))
	b.pressed.connect(func() -> void:
		if id == era:
			return
		Game.sfx("ui_ok", -4.0)
		_open(id, true))
	return b


func _page(book: HBoxContainer) -> VBoxContainer:
	var p := VBoxContainer.new()
	p.custom_minimum_size = Vector2(PAGE, 0)
	p.add_theme_constant_override("separation", 6)
	book.add_child(p)
	return p


func _lbl(text: String, size: int, col: Color, f: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if f != null:
		l.add_theme_font_override("font", f)
	return l


func _head(p: Control, title: String, n: int, of: int, note: String = "") -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	h.add_child(_lbl(title, 27, Game.INK, Game.font_bold))
	if of > 0:
		var c := _lbl("%d / %d" % [n, of], 24, Game.HAN if n > 0 else Game.INK4, Game.font_bold)
		c.size_flags_vertical = Control.SIZE_SHRINK_END
		h.add_child(c)
	if note != "":
		var t := _lbl(note, 18, Game.INK3)
		t.size_flags_vertical = Control.SIZE_SHRINK_END
		h.add_child(t)


func _say_tip(t: String) -> void:
	_tip.text = t if t != "" else "[color=#6B645B]아직 비어 있는 칸은 다음 판의 이야기다.[/color]"


## 손댈 수 있는 칸 하나. on = 기록이 있는 칸
func _cell(sz: Vector2, on: bool, tip: String, press: Callable = Callable()) -> Button:
	var b := Button.new()
	b.custom_minimum_size = sz
	b.focus_mode = Control.FOCUS_ALL
	var bg := Color(Game.PAPER.darkened(0.02), 1.0) if on else Color(Game.INK, 0.045)
	var bd := Color(Game.INK, 0.75) if on else Color(Game.INK, 0.18)
	b.add_theme_stylebox_override("normal", _box(bg, bd, 1))
	b.add_theme_stylebox_override("hover", _box(bg.lerp(Game.GOLD, 0.22) if on else Color("#fff7e2"), Game.GOLD, 2))          # 빈칸의 흐린 이름은 바탕이 밝아져야 읽힌다
	b.add_theme_stylebox_override("pressed", _box(bg.lerp(Game.GOLD, 0.35), Game.GOLD, 2))
	b.add_theme_stylebox_override("hover_pressed", _box(bg.lerp(Game.GOLD, 0.35), Game.GOLD, 2))
	b.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), Game.HAN, 3))
	var show_it := func() -> void: _say_tip(tip)
	b.mouse_entered.connect(show_it)
	b.focus_entered.connect(show_it)
	if press.is_valid():
		b.pressed.connect(press)
	return b


func _box(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(2)
	s.content_margin_left = 6
	s.content_margin_right = 6
	return s


## 글이 든 납작한 칸
func _chip(parent: Control, text: String, wd: float, on: bool, tip: String, sz: int = 19, ht := 36.0) -> Button:
	var b := _cell(Vector2(wd, ht), on, tip)
	b.text = text
	b.clip_text = true
	b.add_theme_font_size_override("font_size", sz)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Game.INK if on else Game.INK4)
	parent.add_child(b)
	return b


func _flow(p: Control, gap: int = 8) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", gap)
	f.add_theme_constant_override("v_separation", gap)
	f.custom_minimum_size = Vector2(PAGE, 0)
	p.add_child(f)
	return f


# ---------- 왼쪽 ----------
func _people(p: Control) -> void:
	_head(p, "함께한 사람", w.chars.keys().filter(func(x): return Album.has("people", x)).size(), w.chars.size())
	# 온 천하의 백쉰일곱 사람(12/30)은 넉 줄 높이 안에서 굴려 본다
	var host: Control = p
	if w.chars.size() > 60:
		var sc := ScrollContainer.new()
		sc.custom_minimum_size = Vector2(PAGE, 342)
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.follow_focus = true
		p.add_child(sc)
		host = sc
	var fl := _flow(host, 6)
	if host != p:
		fl.custom_minimum_size.x = PAGE - 16
	# 온 천하의 마흔여덟 사람은 한 줄에 열둘씩 넉 줄(예전 지도의 판은 서른여덟)
	var side := 78.0 if w.chars.size() <= 40 else 64.0
	for cid in w.chars:
		var who: String = cid
		var c: Dictionary = w.chars[who]
		var on := Album.has("people", who)
		# 아직 만나지 못한 숨은 사람은 이름도 가린다
		var hid: bool = not on and c.status in ["hidden", "wander", "offmap", "guest", "army", "with"]
		var b := _cell(Vector2(side, side + 17.0), on, _person_tip(who, on, hid), func() -> void:
			if on:
				for k in ["join2", "join", "hello", "enter"]:
					if Game.voice_text(who, k) != "":
						Game.voice(who, k, 3)
						return)
		var f := Portrait.make(who, Vector2(side - 8.0, side - 8.0), Portrait.FACE, c.hanja)
		f.position = Vector2(4, 3)
		f.lazy = true
		f.shade = 0.0 if on else 1.0
		f.modulate.a = 1.0 if on else 0.42
		b.add_child(f)
		var n := _lbl("？" if hid else c.name, 16 if side > 70.0 else 15, Game.INK if on else Game.INK4, Game.font_bold)
		n.position = Vector2(0, side - 6.0)
		n.size = Vector2(side, 22)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.clip_text = true
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(n)
		fl.add_child(b)


func _person_tip(cid: String, on: bool, hid: bool) -> String:
	var c: Dictionary = w.chars[cid]
	if hid:
		return "[b]아직 만나지 못한 사람[/b] — " + {"hidden": "어느 고을에 숨어 산다. 그 땅의 소문에 귀를 기울이면 만난다.", "army": "우리 군사들 사이에 있다. 싸움에서 눈에 띈다.", "with": "벗이 오면 함께 온다.",
			"wander": "천하를 떠돈다. 바라던 고을이 보이면 찾아온다.", "guest": "바라던 고을이 보이면 찾아온다."}.get(c.status, "먼 곳에 있다. 때가 되면 소식이 온다.")
	var t := "[b]%s[/b] %s" % [c.name, c.hanja]
	if not on:
		if w.is_lord(cid):
			return t + " — 맞서야 할 왕."
		return t + (" — 초의 장수. 그 마음을 돌리기는 몹시 어렵다." if c.faction == "chu" else " — 싸워 이겨 사로잡거나, 충성이 낮을 때 마음을 돌리면 함께할 수 있다.")
	var sk: Dictionary = Companion.info(cid)
	if sk.has("name"):
		t += (" — 싸움터의 으뜸 꾀 「%s」" if not Array(sk.get("book", [])).is_empty() else " — 싸움터의 필살기 「%s」") % sk.name
	if sk.has("duo"):
		t += " · 한신과의 협공 「%s」" % sk.duo.name
	return t + "  [color=#6B645B]누르면 한마디[/color]"


func _relics(p: Control) -> void:
	var data: Dictionary = Encounters.data().get("treasures", {})
	# 그 시대의 기연에서 얻을 수 있는 것만(이미 얻었으면 어느 시대의 것이든)
	var all := Encounters.treasures_in(era)
	_head(p, "보물", all.filter(func(x): return Album.has("relics", x)).size(), all.size(), "기연에서 얻는다")
	var fl := _flow(p, 8)
	var cw := minf(97.0, floorf((PAGE - 8.0 * (all.size() - 1)) / maxf(1.0, all.size())))
	var tight := cw < 68.0          # 칸이 좁으면 그림만 두고, 이름은 손을 댄 칸의 것을 맨 아래 줄이 읽어 준다
	var ch := 98.0 if not tight else 66.0
	for id in all:
		var on := Album.has("relics", id)
		var r: Dictionary = data[id]
		var b := _cell(Vector2(cw, ch), on, ("[b]%s[/b] — %s" % [r.name, r.desc]) if on else "아직 손에 넣지 못한 보물. 천하 어딘가의 기연에 있다.")
		if on:
			var a: Control = RelicArt.make(r.pic, 56.0, false)
			a.position = Vector2(cw * 0.5 - 28.0, 3 if not tight else 5)
			a.size = Vector2(56, 56)
			b.add_child(a)
			if tight:
				fl.add_child(b)
				continue
		# 이름이 길면 두 줄로
		var n := _lbl(r.name if on else "？", 15 if on else 30, Game.INK if on else Game.INK4, Game.font_bold)
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		n.add_theme_constant_override("line_spacing", -5)
		n.position = Vector2(4, 57 if on else (29 if not tight else 13))
		n.size = Vector2(cw - 8.0, 40)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(n)
		fl.add_child(b)


func _duos(p: Control) -> void:
	# 이끄는 영웅이 하나뿐인 시대에는 그 사람이 동료로 설 일이 없다
	var lead := w.chars.keys().filter(func(x): return w.chars[x].get("hero", false))
	var ids := Companion.table().keys().filter(func(x): return Companion.info(x).has("duo") and w.chars.has(x) and not (lead.size() == 1 and x == lead[0]))
	var got := ids.filter(func(x): return Album.has("duos", x))
	_head(p, "협공", got.size(), ids.size(), "동료의 필살기 바로 뒤에 %s의 필살기" % "·".join(PackedStringArray(lead.map(func(x): return w.chars[x].name))))
	var fl := _flow(p, 6)
	for id in ids:
		var on: bool = id in got
		var d: Dictionary = Companion.info(id).duo
		var nm: String = w.chars[id].name if w.chars.has(id) else id
		_chip(fl, d.name if on else nm + " ？", 99, on, ("[b]%s[/b] %s — %s (%s) · %s" % [d.name, d.hanja, d.mean, nm, Companion.duo_text(id)]) if on
			else "[b]%s[/b] — 함께 나가 %s 필살기를 쓴 바로 뒤에 %s: 고사에서 온 이름의 협공." % [nm, World.i_ga(nm), Game.button_name("ultimate")], 17)


# ---------- 오른쪽 ----------
func _ways(p: Control) -> void:
	var evs: Array = w.scen.events.filter(func(e): return e.has("choices"))
	var of := 0
	var got := 0
	for e in evs:
		of += e.choices.size()
		for i in e.choices.size():
			got += 1 if Album.has("ways", "%s/%d" % [e.id, i]) else 0
	_head(p, "갈림길", got, of, "● 가 본 길  ○ 가지 않은 길")
	if evs.size() > 12:
		_ways_small(p, evs)
		return
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 6)
	p.add_child(g)
	for e in evs:
		var known := false
		var tip := ""
		for i in e.choices.size():
			known = known or Album.has("ways", "%s/%d" % [e.id, i])
			if tip != "":
				tip += "  ·  "
			tip += "[b]%s[/b] %s" % [e.choices[i].label, String(e.choices[i].get("hint", "")).replace("{spy_from}", "보낸")]
		var b := _cell(Vector2((PAGE - 12) * 0.5, 29 + 23 * e.choices.size()), known, tip if known else "아직 이르지 못한 갈림길. 이야기가 흘러가면 만난다.")
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -4)
		v.position = Vector2(12, 1)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		v.add_child(_lbl(e.title if known else "？", 19, Game.INK if known else Game.INK4, Game.font_bold))
		for i in e.choices.size():
			var on := Album.has("ways", "%s/%d" % [e.id, i])
			v.add_child(_lbl(("● " if on else "○ ") + (e.choices[i].label if known else "……"), 18, Game.HAN if on else Game.INK4, Game.font_bold if on else null))
		g.add_child(b)


## 갈림길이 많은 시대: 한 줄짜리 칸에 길마다 동그라미 하나, 풀이는 손을 대면
func _ways_small(p: Control, evs: Array) -> void:
	var many := evs.size() >= 25          # 205년: 기연까지 넉 줄이라(M4-9) 갈림길 열 줄을 조금 더 붙인다
	var fl := _flow(p, 6)
	if many:
		fl.add_theme_constant_override("v_separation", 4)
	for e in evs:
		var known := false
		var marks := ""
		var tip := ""
		for i in e.choices.size():
			var on := Album.has("ways", "%s/%d" % [e.id, i])
			known = known or on
			marks += "●" if on else "○"
			tip += ("  ·  " if tip != "" else "") + ("[color=#B3261E]●[/color] [b]%s[/b] %s" if on else "○ [b]%s[/b] %s") % [e.choices[i].label, String(e.choices[i].get("hint", "")).replace("{spy_from}", "보낸")]
		_chip(fl, "%s %s" % [marks, e.title] if known else "%s ？" % "○".repeat(e.choices.size()), 275, known, tip if known else "아직 이르지 못한 갈림길. 이야기가 흘러가면 만난다.", 17, 32.0 if many else 36.0)


func _meets(p: Control) -> void:
	var all: Array = Encounters.data().get("meets", []).filter(func(m): return m.get("scen", era) == era)
	_head(p, "기연", all.filter(func(m): return Album.has("meets", m.id)).size(), all.size(), "길에서 만난 뜻밖의 사람들")
	var fl := _flow(p, 6)
	for m in all:
		var on := Album.has("meets", m.id)
		_chip(fl, m.title if on else "？", 162, on, ("[b]%s[/b] — %s" % [m.title, m.sign]) if on else "아직 만나지 못했다. 지도에 奇가 뜨면 사람을 보내 보라.", 17)


func _names(p: Control) -> void:
	var all := Album.names_for(era)
	all.append_array(Album.names_for("lords").filter(func(n): return n.get("scen", "") == "lords"))      # 다른 임금의 판에서만 얻는 이름
	_head(p, "판의 이름", all.filter(func(n): return Album.has("names", n.id)).size(), all.size(), "어떻게 이겼는가")
	var fl := _flow(p, 6)
	for n in all:
		var on := Album.has("names", n.id)
		_chip(fl, n.name if on else "？", floorf((PAGE - 48.0) / 9.0), on, ("[b]%s[/b] %s — %s  [color=#6B645B]%s[/color]" % [n.name, n.hanja, n.mean, n.how]) if on
			else "아직 얻지 못한 이름 — %s." % n.how)


func _runs(p: Control) -> void:
	var mine := Album.runs.filter(func(r): return r.get("scen", "hanzhong") == era)
	if mine.is_empty():
		return
	_head(p, "지난 판", 0, 0)
	for r in mine.slice(0, 3 if w.chars.size() < 39 else 2):
		var n := Album.name_info(r.name)
		var who: String = "" if r.get("who", Lords.HAN) == Lords.HAN else String(r.get("lord", "")) + "  ·  "
		p.add_child(_lbl("%s%s  ·  %d달  ·  사람 %d명  ·  「%s」 %s" % [who, r.date, int(r.months), int(r.people), n.get("name", ""), n.get("mean", "")], 19, Game.INK2))


## 천하를 얻은 임금: 그 시대에 고를 수 있는 임금 모두. 이긴 임금은 얼굴이 밝고 붉은 테가 둘린다
func _kings(p: Control) -> void:
	var all := Lords.list(era)
	var won := all.filter(func(f): return Album.has("lords", Lords.slot(era, f)))
	_head(p, "천하를 얻은 임금", won.size(), all.size(), "누구로든 시작할 수 있다")
	var fl := _flow(p, 6)
	var cw := minf(52.0, floorf((PAGE - 6.0 * (all.size() - 1)) / all.size()))
	for f in all:
		var on: bool = f in won
		var b := Lords.brief(era, f)
		var c := _cell(Vector2(cw, cw + 16.0), on, "[b]%s %s[/b] — %s" % [b.tag, b.name, b.line])
		var pic := Portrait.make(b.lord, Vector2(cw - 8.0, cw - 8.0), Portrait.FACE, b.hanja)
		pic.position = Vector2(4, 3)
		pic.lazy = true
		pic.modulate.a = 1.0 if on else 0.5
		if on:
			pic.frame_col = Game.HAN
			pic.frame_w = 3.0
		c.add_child(pic)
		var n := _lbl(b.name, 14, Game.HAN if on else Game.INK3, Game.font_bold)
		n.position = Vector2(0, cw - 6.0)
		n.size = Vector2(cw, 20)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.clip_text = true
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(n)
		fl.add_child(c)
