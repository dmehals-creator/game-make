extends PanelContainer
## 기록첩 화면: 펼친 책 한 장. 왼쪽 = 함께한 사람·보물·협공·지난 판, 오른쪽 = 갈림길·기연·판의 이름.
## 칸에 손을 대면(마우스·패드) 맨 아래 한 줄이 풀이해 주고, 함께한 사람을 누르면 한마디 한다. 내용은 album.gd.

signal closed

const RelicArt = preload("res://src/ui/relic_art.gd")
const Companion = preload("res://src/battle/companion.gd")
const PAGE := 838.0

var w: World                   # 이름과 제목을 읽을 처음 모습의 세상(지금 판이 아님)
var _tip: RichTextLabel
var _first: Button


func _ready() -> void:
	w = World.new_game("hanzhong", 1)
	custom_minimum_size = Vector2(1800, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 22)
	v.add_child(head)
	head.add_child(_lbl("기록첩", 58, Game.INK, Game.font_brush))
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
	_first.call_deferred("grab_focus")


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
	b.add_theme_stylebox_override("hover", _box(bg.lerp(Game.GOLD, 0.22), Game.GOLD, 2))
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
func _chip(parent: Control, text: String, wd: float, on: bool, tip: String, sz: int = 19) -> Button:
	var b := _cell(Vector2(wd, 36), on, tip)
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
	_head(p, "함께한 사람", Album.count("people"), w.chars.size())
	var fl := _flow(p, 6)
	for cid in w.chars:
		var who: String = cid
		var c: Dictionary = w.chars[who]
		var on := Album.has("people", who)
		# 아직 만나지 못한 숨은 사람은 이름도 가린다
		var hid: bool = not on and c.status in ["hidden", "wander", "offmap"]
		var b := _cell(Vector2(78, 95), on, _person_tip(who, on, hid), func() -> void:
			if on:
				for k in ["join2", "join", "hello", "enter"]:
					if Game.voice_text(who, k) != "":
						Game.voice(who, k, 3)
						return)
		var f := Portrait.make(who, Vector2(70, 70), Portrait.FACE, c.hanja)
		f.position = Vector2(4, 3)
		f.shade = 0.0 if on else 1.0
		f.modulate.a = 1.0 if on else 0.42
		b.add_child(f)
		var n := _lbl("？" if hid else c.name, 16, Game.INK if on else Game.INK4, Game.font_bold)
		n.position = Vector2(0, 72)
		n.size = Vector2(78, 22)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.clip_text = true
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(n)
		fl.add_child(b)


func _person_tip(cid: String, on: bool, hid: bool) -> String:
	var c: Dictionary = w.chars[cid]
	if hid:
		return "[b]아직 만나지 못한 사람[/b] — " + {"hidden": "우리 땅 어딘가에 숨어 산다. 「인재 찾기」로 만난다.",
			"wander": "천하를 떠돈다. 「객사」를 지어 두면 찾아와 묵는다."}.get(c.status, "먼 곳에 있다. 때가 되면 소식이 온다.")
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
	var all: Dictionary = Encounters.data().get("treasures", {})
	_head(p, "보물", Album.count("relics"), all.size(), "기연에서 얻는다")
	var fl := _flow(p, 8)
	for id in all:
		var on := Album.has("relics", id)
		var r: Dictionary = all[id]
		var b := _cell(Vector2(97, 98), on, ("[b]%s[/b] — %s" % [r.name, r.desc]) if on else "아직 손에 넣지 못한 보물. 천하 어딘가의 기연에 있다.")
		if on:
			var a: Control = RelicArt.make(r.pic, 56.0, false)
			a.position = Vector2(20, 3)
			a.size = Vector2(56, 56)
			b.add_child(a)
		# 이름이 길면 두 줄로
		var n := _lbl(r.name if on else "？", 15 if on else 30, Game.INK if on else Game.INK4, Game.font_bold)
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		n.add_theme_constant_override("line_spacing", -5)
		n.position = Vector2(4, 57 if on else 29)
		n.size = Vector2(89, 40)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(n)
		fl.add_child(b)


func _duos(p: Control) -> void:
	var ids := Companion.table().keys().filter(func(x): return Companion.info(x).has("duo"))
	var got := ids.filter(func(x): return Album.has("duos", x))
	_head(p, "협공", got.size(), ids.size(), "동료의 필살기 바로 뒤에 한신의 필살기")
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
	for e in evs:
		of += e.choices.size()
	_head(p, "갈림길", Album.count("ways"), of, "● 가 본 길  ○ 가지 않은 길")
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
		var b := _cell(Vector2((PAGE - 12) * 0.5, 34 + 25 * e.choices.size()), known, tip if known else "아직 이르지 못한 갈림길. 이야기가 흘러가면 만난다.")
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -2)
		v.position = Vector2(12, 3)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		v.add_child(_lbl(e.title if known else "？", 19, Game.INK if known else Game.INK4, Game.font_bold))
		for i in e.choices.size():
			var on := Album.has("ways", "%s/%d" % [e.id, i])
			v.add_child(_lbl(("● " if on else "○ ") + (e.choices[i].label if known else "……"), 18, Game.HAN if on else Game.INK4, Game.font_bold if on else null))
		g.add_child(b)


func _meets(p: Control) -> void:
	var all: Array = Encounters.data().get("meets", [])
	_head(p, "기연", Album.count("meets"), all.size(), "길에서 만난 뜻밖의 사람들")
	var fl := _flow(p, 6)
	for m in all:
		var on := Album.has("meets", m.id)
		_chip(fl, m.title if on else "？", 162, on, ("[b]%s[/b] — %s" % [m.title, m.sign]) if on else "아직 만나지 못했다. 지도에 奇가 뜨면 사람을 보내 보라.", 17)


func _names(p: Control) -> void:
	_head(p, "판의 이름", Album.count("names"), Album.NAMES.size(), "어떻게 이겼는가")
	var fl := _flow(p, 6)
	for n in Album.NAMES:
		var on := Album.has("names", n.id)
		_chip(fl, n.name if on else "？", 134, on, ("[b]%s[/b] %s — %s  [color=#6B645B]%s[/color]" % [n.name, n.hanja, n.mean, n.how]) if on
			else "아직 얻지 못한 이름 — %s." % n.how)


func _runs(p: Control) -> void:
	if Album.runs.is_empty():
		return
	_head(p, "지난 판", 0, 0)
	for r in Album.runs.slice(0, 3):
		var n := Album.name_info(r.name)
		p.add_child(_lbl("%s  ·  %d달  ·  사람 %d명  ·  「%s」 %s" % [r.date, int(r.months), int(r.people), n.get("name", ""), n.get("mean", "")], 19, Game.INK2))
