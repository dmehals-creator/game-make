## 천하 지도 화면: 위 띠(날짜·돈·곡식·할 일·초의 경계) + 지도 + 오른쪽 땅 정보·명령 + 아래 연대기 + 창(사건·출병·계략…)
## 규칙은 모두 src/strategy/*.gd(World·Orders·Turn·Events)에 있고, 여기서는 보여 주고 고르게만 한다.
## 직접 싸우기는 direct_battle 신호로 main에 넘기고, 전투가 끝나면 main이 resume_battle()로 결과를 돌려준다.
extends Control

signal direct_battle(setup: Dictionary, ctx: Dictionary)
signal to_title
signal restart
signal back_to(nw: World)   # 진 판에서 몇 달 전으로 되돌아가기
signal load_save(nw: World) # 저장 목록에서 고른 판으로
signal to_album            # 판이 끝난 창의 「기록첩」
signal epilogue(id: String)   # 이긴 판의 끝맺음 그림자극(시나리오 자료의 epilogue)
signal to_next(id: String)    # 이긴 판의 「이어지는 이야기」(시나리오 자료의 next — 옛 지도의 판에서만)
signal interlude(id: String, setup: Dictionary, ctx: Dictionary)   # 막과 막 사이의 그림자극. setup이 있으면 그 뒤에 바로 싸움으로, 없으면 지도로

const Preps = preload("res://src/battle/preps.gd")
const Story = preload("res://src/battle/story.gd")
const MapView = preload("res://src/strategy/map_view.gd")
const Companion = preload("res://src/battle/companion.gd")
const RelicArt = preload("res://src/ui/relic_art.gd")
const Weather = preload("res://src/battle/weather.gd")
const Wits = preload("res://src/battle/wits.gd")
const Heroes = preload("res://src/hero/heroes.gd")
const Calls = preload("res://src/core/calls.gd")

const TOP_H := 84.0
const SIDE_W := 520.0
const CHRON_H := 150.0
## 세력 기록 줄 색
const KIND_COL := {"good": "#2F6F62", "win": "#B3261E", "lose": "#8E1B14", "betray": "#8E1B14", "warn": "#9A6B12",
	"event": "#1E1C1A", "choice": "#3A3632", "end": "#B3261E", "world": "#6B645B", "econ": "#6B645B", "build": "#2F6F62", "meet": "#7A3B6B", "act": "#B3261E",
	"omen": "#9A6B12", "luck": "#2F6F62"}
## 소식 창을 여는 줄의 종류. 작은 소식(omen · luck)은 쪽지로만 알린다(누르는 수를 늘리지 않게)
const BIG_NEWS := ["warn", "betray", "lose", "world", "good", "win", "end", "meet"]
## 계략 창의 묶음: 누구에게(어디에) 거는 꾀인가
const SCHEME_GROUPS := [["적 장수", ["counter", "discord", "lure"]], ["적 땅", ["rumor", "song", "supply", "flood"]], ["우리 땅", ["bait", "bluff"]], ["천하", ["envoy", "plank", "north", "beacon"]]]
## 기연의 색(지도의 '奇' 표시와 창)
const MEET_COL := Color("#7A3B6B")
const ROAD_NAMES := {"plain": "큰길", "mountain": "산길", "old": "옛길", "plank": "잔도", "ford": "나루", "river": "물길", "pass": "관문", "long": "먼 길"}
const TERRAIN_NAMES := {"basin": "분지", "river": "강가", "pass": "길목", "plain": "들판", "city": "큰 성", "mountain": "산"}

var w: World
var view: Control
var top: HBoxContainer
var side: VBoxContainer
var chron: VBoxContainer
var dlg_layer: Control
var banner: Label
var hint_bar: Label
var sel := ""
## 지도에서 땅을 고르는 중: "attack" (우리 땅 → 칠 땅), "attack_from" (칠 땅 ← 우리 땅), "move"
var pick_mode := ""
var pick_from := ""
## 키보드·패드로 고르기 모드에서 가리키는 땅
var pick_cursor := ""
## 달 넘기기 단계: "orders"(우리 차례) · "defend"(쳐들어온 싸움 처리 중)
var phase := "orders"
var _dlg: Control = null
## 장수 단추 칸을 굴려 둔 자리(단추를 누르면 창을 다시 그리므로)
var _chips_at: Dictionary = {}
## 태수 후보를 모두 펼쳐 볼까(평소에는 잘하는 다섯만)
var _gov_all := false
var _chron_full := false
## 시험·사진용: 창을 열지 않고 바로 지나가기
var quiet := false
## 이번 달 소식에 모을 연대기의 첫 자리(달을 넘길 때 잡는다)
var _chron_mark := 0
var _known := {}                # 결과 창이나 쪽지로 이미 본 연대기 줄의 번호: 이 줄 때문에 소식 창을 또 띄우지 않는다
var _small_mark := 0            # 쪽지로 알린 데까지
var _why := Game.has_arg("--why")
## 새 달이 막 시작됨: 지난달 일을 '이번 달 소식' 한 장에 보여 줄 차례
var _news_month := false
## 형양의 패왕·제후·해하 화면(시나리오에 "hegemon"이 있을 때만 쓴다)
var heg: HegemonView
## 막의 화면: 네 막의 띠 · 1막과 2막의 목표 · 「동벌초」 · 막이 바뀔 때의 큰 글씨
var acts: ActsView
var realm: RealmView
var court: CourtView             # 벼슬과 책사의 귀띔
var gv: GuestsView               # 소문 · 손님 · 결 · 사연(12/30)
var gifts: GiftsView             # 보물 선물


func setup(world: World) -> void:
	w = world
	World.level = clampi(int(Game.settings.difficulty), 0, 2)
	heg = HegemonView.new(self)
	acts = ActsView.new(self)
	realm = RealmView.new(self)
	court = CourtView.new(self)
	gv = GuestsView.new(self)
	gifts = GiftsView.new(self)
	Game.retold = Lords.retell(w, Game.voice_table())


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = make_theme()
	Game.voice_ended.connect(_on_voice_ended)
	Portrait.warm(w.chars_of(w.player))
	var bg := ColorRect.new()
	bg.color = Game.PAPER
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	view = MapView.new()
	view.w = w
	view.anchor_right = 1.0
	view.anchor_bottom = 1.0
	view.offset_top = TOP_H
	view.offset_right = -SIDE_W
	view.offset_bottom = -CHRON_H
	view.province_clicked.connect(_on_province)
	view.lot_clicked.connect(_on_lot)
	view.back_clicked.connect(_back)
	view.meet_clicked.connect(func(id: String) -> void:
		if _dlg == null and pick_mode == "" and phase == "orders":
			_dlg_meet(id))
	view.sight_clicked.connect(func(pid: String) -> void:
		if _dlg == null and pick_mode == "":
			_dlg_sight(pid))
	add_child(view)
	# 위 띠
	var tp := PanelContainer.new()
	tp.anchor_right = 1.0
	tp.offset_bottom = TOP_H
	tp.add_theme_stylebox_override("panel", _flat(Game.INK, Game.INK, 0, 18, 8))
	add_child(tp)
	top = HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	tp.add_child(top)
	# 오른쪽 칸
	var sp := PanelContainer.new()
	sp.anchor_left = 1.0
	sp.anchor_right = 1.0
	sp.anchor_bottom = 1.0
	sp.offset_left = -SIDE_W
	sp.offset_top = TOP_H
	sp.add_theme_stylebox_override("panel", _flat(Color(Game.PAPER.darkened(0.04), 0.98), Game.INK, 0, 26, 18, [3, 0, 0, 0]))
	add_child(sp)
	var ss := ScrollContainer.new()
	ss.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sp.add_child(ss)
	side = VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 10)
	ss.add_child(side)
	# 아래 연대기
	var cp := PanelContainer.new()
	cp.anchor_top = 1.0
	cp.anchor_right = 1.0
	cp.anchor_bottom = 1.0
	cp.offset_top = -CHRON_H
	cp.offset_right = -SIDE_W
	cp.add_theme_stylebox_override("panel", _flat(Color(Game.PAPER.darkened(0.06), 0.97), Game.INK, 0, 22, 10, [0, 3, 0, 0]))
	add_child(cp)
	chron = VBoxContainer.new()
	chron.add_theme_constant_override("separation", 2)
	cp.add_child(chron)
	# 지도 위 안내 줄과 달 바뀜 글씨
	hint_bar = _lbl("", 28, Game.PAPER, Game.font_bold)
	hint_bar.position = Vector2(24, TOP_H + 16)
	hint_bar.add_theme_stylebox_override("normal", _flat(Color(Game.INK, 0.85), Game.INK, 0, 18, 8))
	hint_bar.visible = false
	add_child(hint_bar)
	banner = _lbl("", 120, Game.INK, Game.font_brush)
	banner.add_theme_constant_override("outline_size", 22)
	banner.add_theme_color_override("font_outline_color", Color(Game.PAPER, 0.9))
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.anchor_right = 1.0
	banner.offset_right = -SIDE_W
	banner.offset_top = 380
	banner.modulate.a = 0.0
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(banner)
	dlg_layer = Control.new()
	dlg_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	dlg_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dlg_layer)
	refresh()


## 처음 들어올 때(새 게임·이어 하기): 이번 달 사건부터
func begin() -> void:
	_chron_mark = w.chronicle.size()
	_small_mark = _chron_mark
	_known.clear()
	_news_month = false
	if not acts.card() and not realm.card():
		_show_banner()
	_pump()


# ---------- 모양 ----------
static func _flat(bg: Color, border: Color, bw: int, mx: float, my: float, sides: Array = []) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	if sides.is_empty():
		s.set_border_width_all(bw)
	else:
		s.border_width_left = sides[0]
		s.border_width_top = sides[1]
		s.border_width_right = sides[2]
		s.border_width_bottom = sides[3]
	s.content_margin_left = mx
	s.content_margin_right = mx
	s.content_margin_top = my
	s.content_margin_bottom = my
	return s


static func _circle_tex(r: int, col: Color) -> ImageTexture:
	var img := Image.create(r * 2, r * 2, false, Image.FORMAT_RGBA8)
	for y in r * 2:
		for x in r * 2:
			var d := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			img.set_pixel(x, y, Color(col, clampf(r - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


## 지도 화면의 촘촘한 단추·글씨(처음 화면보다 작게)
static func make_theme() -> Theme:
	var th := Theme.new()
	th.default_font = Game.font_body
	th.default_font_size = 24
	var paper := Color(Game.PAPER, 0.94)
	th.set_stylebox("normal", "Button", _flat(paper, Game.INK, 2, 16, 7))
	th.set_stylebox("hover", "Button", _flat(Game.INK, Game.INK, 2, 16, 7))
	th.set_stylebox("pressed", "Button", _flat(Game.HAN, Game.HAN, 2, 16, 7))
	th.set_stylebox("hover_pressed", "Button", _flat(Game.HAN.darkened(0.15), Game.HAN, 2, 16, 7))
	th.set_stylebox("disabled", "Button", _flat(Color(Game.PAPER, 0.45), Game.INK4, 2, 16, 7))
	th.set_stylebox("focus", "Button", _flat(Color(0, 0, 0, 0), Game.HAN, 3, 16, 7))
	th.set_color("font_color", "Button", Game.INK)
	th.set_color("font_hover_color", "Button", Game.PAPER)
	th.set_color("font_focus_color", "Button", Game.INK)
	th.set_color("font_pressed_color", "Button", Game.PAPER)
	th.set_color("font_hover_pressed_color", "Button", Game.PAPER)
	th.set_color("font_disabled_color", "Button", Game.INK4)
	th.set_font("font", "Button", Game.font_bold)
	th.set_font_size("font_size", "Button", 24)
	th.set_color("font_color", "Label", Game.INK)
	var pn := _flat(Color(Game.PAPER, 0.98), Game.INK, 3, 40, 30)
	pn.shadow_color = Color(0, 0, 0, 0.25)
	pn.shadow_size = 18
	th.set_stylebox("panel", "PanelContainer", pn)
	th.set_stylebox("panel", "TooltipPanel", _flat(Game.INK, Game.INK, 0, 14, 8))
	th.set_color("font_color", "TooltipLabel", Game.PAPER)
	th.set_font_size("font_size", "TooltipLabel", 22)
	var line := _flat(Color(Game.INK4, 0.6), Game.INK4, 0, 0, 3)
	th.set_stylebox("slider", "HSlider", line)
	th.set_stylebox("grabber_area", "HSlider", _flat(Game.HAN, Game.HAN, 0, 0, 3))
	th.set_stylebox("grabber_area_highlight", "HSlider", _flat(Game.HAN, Game.HAN, 0, 0, 3))
	th.set_icon("grabber", "HSlider", _circle_tex(13, Game.HAN))
	th.set_icon("grabber_highlight", "HSlider", _circle_tex(15, Game.HAN.darkened(0.2)))
	th.set_stylebox("scroll", "VScrollBar", _flat(Color(Game.INK4, 0.25), Game.INK4, 0, 4, 0))
	th.set_stylebox("grabber", "VScrollBar", _flat(Color(Game.INK3, 0.8), Game.INK3, 0, 4, 0))
	th.set_stylebox("grabber_highlight", "VScrollBar", _flat(Game.INK2, Game.INK2, 0, 4, 0))
	th.set_stylebox("grabber_pressed", "VScrollBar", _flat(Game.INK, Game.INK, 0, 4, 0))
	return th


func _lbl(text: String, size: int = 24, col: Color = Game.INK, f: Font = null, wrap_w: float = 0.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if f != null:
		l.add_theme_font_override("font", f)
	l.horizontal_alignment = align
	if wrap_w > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(wrap_w, 0)
	return l


func _rich(text: String, size: int = 24, wrap_w: float = 0.0) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = text
	r.add_theme_font_override("normal_font", Game.font_body)
	r.add_theme_font_override("bold_font", Game.font_bold)
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_color_override("default_color", Game.INK)
	r.custom_minimum_size = Vector2(wrap_w, 0)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _btn(text: String, cb: Callable, min_w: float = 0.0, why: String = "") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 50)
	b.focus_mode = Control.FOCUS_ALL
	if why != "":
		b.disabled = true
		b.tooltip_text = why
		# 흐린 단추를 눌러 보면 왜 안 되는지 말해 준다
		b.gui_input.connect(func(e: InputEvent) -> void:
			if b.disabled and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_toast(why, true))
	b.pressed.connect(func() -> void:
		Game.sfx("ui_ok", -6.0)
		cb.call())
	return b


## 글을 따로 얹은 단추: 가리키면 밝은 종이로. 지도의 단추는 가리키면 바탕이 먹빛으로 바뀌고 글은 종이빛이 되는데,
## 얹은 글은 색이 따라 바뀌지 않아 먹 위의 먹이 되어 안 읽혔다(tests/dialog_check.gd가 지킨다)
static func _laid(b: Button) -> Button:
	b.add_theme_stylebox_override("hover", _flat(Color("#fff7e2"), Game.HAN, 3, 16, 7))
	b.add_theme_stylebox_override("pressed", _flat(Color("#ecd9b8"), Game.HAN, 3, 16, 7))
	b.add_theme_stylebox_override("hover_pressed", _flat(Color("#ecd9b8"), Game.HAN, 3, 16, 7))
	return b


## 명령 단추: 이름 아래 작은 글씨 한 줄. 할 수 있으면 드는 것을, 할 수 없으면 그 까닭을 그대로 적는다
## (12/27 운영자: "징병이 될 때가 있고 안될 때가 있는데 차이점이 뭐지?")
func _order_btn(title: String, cb: Callable, min_w: float, why: String, cost: String, brief: String = "") -> Button:
	var b := _laid(_btn("", cb, min_w, why))
	b.custom_minimum_size.y = 62
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var off := why != ""
	var a := _lbl(title, 25, Game.INK4 if off else Game.INK, Game.font_bold, 0.0, HORIZONTAL_ALIGNMENT_CENTER)
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(a)
	var line := (brief if brief != "" else why) if off else cost
	var n := _lbl(line, 17, Game.HAN if off else Game.INK3, null, 0.0, HORIZONTAL_ALIGNMENT_CENTER)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.clip_text = true
	v.add_child(n)
	return b


## 고르기 단추(골라져 있으면 붉게)
func _chip(text: String, on: bool, cb: Callable, why: String = "") -> Button:
	var b := _btn(text, cb, 0.0, why)
	b.toggle_mode = true
	b.set_pressed_no_signal(on)
	b.custom_minimum_size = Vector2(0, 44)
	b.add_theme_font_size_override("font_size", 22)
	return b


func _hline(parent: Control, a: float = 0.35) -> void:
	var r := ColorRect.new()
	r.color = Color(Game.INK, a)
	r.custom_minimum_size = Vector2(0, 2)
	parent.add_child(r)


func _gap(parent: Control, h: float) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	parent.add_child(c)


func _hbox(parent: Control, sep: int = 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	parent.add_child(h)
	return h


# ---------- 얼굴과 목소리 ----------
## 작은 얼굴(정사각형). 테두리 색을 주면 그 색으로 두른다.
func _face(cid: String, px: float, border: Color = Game.INK, bw: float = 2.0) -> Portrait:
	var hz: String = w.chars[cid].hanja if w.chars.has(cid) else ""
	var p := Portrait.make(cid, Vector2(px, px), Portrait.FACE, hz)
	p.frame_col = border
	p.frame_w = bw
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


## 가슴까지 나오는 큰 그림: 눈을 깜박이고, 말하면 입이 움직이고, 먹이 번지며 드러난다
func _bust(cid: String, wd: float, ht: float, flip: bool = false) -> Portrait:
	var hz: String = w.chars[cid].hanja if w.chars.has(cid) else ""
	var p := Portrait.make(cid, Vector2(wd, ht), Portrait.BUST, hz)
	p.live = true
	p.on_paper = true
	p.edge = 0.09
	p.flip = flip
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	p.reveal(0.6)
	return p


## 큰 그림 아래에 이름표를 단다
func _bust_named(cid: String, wd: float, ht: float, flip: bool = false, sub: String = "") -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	v.add_child(_bust(cid, wd, ht, flip))
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	h.add_child(_lbl(w.cname(cid), 34, Game.INK, Game.font_brush))
	if sub == "" and w.chars.has(cid):
		sub = w.chars[cid].get("title", "")
	if sub != "":
		var sl := _lbl(sub, 20, Game.INK3)
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(sl)
	return v


## 말 한마디(따옴표): 지금 말하는 줄은 붉은 막대가 선다. 녹음이 없으면 글만.
## tail = 이름 옆에 붙일 작은 글(BBCode)
func _quote(parent: Control, cid: String, key: String, size: int, wrap_w: float, text: String = "", tail: String = "") -> Control:
	var t := text if text != "" else Game.voice_text(cid, key)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	parent.add_child(h)
	if t == "" and tail == "":          # 녹음도 글도 없는 사람(첩자를 잡은 항백 …): 빈 따옴표를 띄우지 않는다
		h.visible = false
		return h
	var bar := ColorRect.new()
	bar.custom_minimum_size = Vector2(5, 0)
	bar.color = Color(Game.INK, 0.25)
	h.add_child(bar)
	var r := _rich("[color=#B3261E][b]%s[/b][/color]%s\n“%s”" % [w.cname(cid), tail, _esc(t)], size, wrap_w - 19.0)
	h.add_child(r)
	bar.set_meta("who", cid)
	bar.set_meta("key", key)
	_say_bars.append(bar)
	return h


var _say_bars: Array = []
## 이 창에서 차례로 말할 대사 [[사람, 대사 이름], ...]
var _say_q: Array = []
var _say_now := []


## 창이 열려 있는 동안 차례로 말한다. 창을 닫으면 바로 그친다.
func _say_all(lines: Array, delay: float = 0.45) -> void:
	_say_q = lines.duplicate()
	_say_later(delay)


func _say_later(delay: float) -> void:
	if _say_q.is_empty():
		return
	# 창을 통째로 잡아 두면 먼저 닫았을 때 엔진이 오류를 찍는다 — 번호만
	var root := _dlg.get_instance_id() if _dlg != null else 0
	get_tree().create_timer(delay).timeout.connect(func() -> void:
		if _dlg == null or _dlg.get_instance_id() != root or _say_q.is_empty() or Game.voice_playing():
			return
		_say_now = _say_q.pop_front()
		Game.voice(_say_now[0], _say_now[1], 3)
		_mark_bars())


func _on_voice_ended(_who: String) -> void:
	_say_now = []
	_mark_bars()
	if _after_voice.is_valid():
		var cb := _after_voice
		_after_voice = Callable()
		get_tree().create_timer(0.5).timeout.connect(cb)
		return
	_say_later(0.35)


func _mark_bars() -> void:
	_say_bars = _say_bars.filter(func(b): return is_instance_valid(b) and not b.is_queued_for_deletion())
	for b in _say_bars:
		var on: bool = not _say_now.is_empty() and b.get_meta("who") == _say_now[0] and b.get_meta("key") == _say_now[1] and Game.voice_playing()
		(b as ColorRect).color = Game.HAN if on else Color(Game.INK, 0.25)


## 사건에서 말하는 사람들 [[사람, 대사], ...] — 그 사람이 있을 때만
func _cast_of(e: Dictionary) -> Array:
	var out := []
	for c in e.get("cast", []):
		if c[0] == "@spy_by":
			# 첩자를 잡은 사람: 저마다 가진 짧은 말로
			var by: String = w.spy.get("by", "")
			if w.chars.has(by):
				out.append([by, "spy" if Game.voice_text(by, "spy") != "" else "ok"])
		elif w.chars.has(c[0]) and Game.voice_text(c[0], c[1]) != "":
			if e.get("id", "") == "victory":
				out.append(_ours_or_lord(c))
			elif e.get("afar", false) or not Court.absent(w, c[0]):
				out.append(c)          # 곁에 없는 우리 사람(떠난 장량 …)은 말하지 않는다. 글로 전하는 것(afar)만
	return out


## 녹음한 말이 없는 사건을 이끄는 사람. 곁에 없는 우리 사람이면 곁에 있는 사람(책사부터)이 대신 선다
func _speaker_of(e: Dictionary) -> String:
	var sp: String = e.get("speaker", "")
	if not e.get("afar", false) and Court.absent(w, sp):
		return Court.mouth(w)
	return sp if w.chars.has(sp) and w.chars[sp].status != "dead" else ""


## 이긴 날의 말: 그 사람이 떠나고 없으면 임금이 대신한다
func _ours_or_lord(c: Array) -> Array:
	var ld := w.lord(w.player)
	if w.active(c[0]) and w.chars[c[0]].faction == w.player or Game.voice_text(ld, c[1]) == "":
		return c
	return [ld, c[1]]


## 얼굴이 붙은 고르기 단추
func _face_chip(cid: String, text: String, on: bool, cb: Callable, why: String = "") -> Button:
	var b := _chip(text, on, cb, why)
	if Portrait.has_pic(cid):
		b.custom_minimum_size = Vector2(0, 58)
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			# 아직 화면에 붙기 전이라 이 화면의 테마에서 바로 가져온다
			if not theme.has_stylebox(st, "Button"):
				continue
			var sb := theme.get_stylebox(st, "Button").duplicate() as StyleBox
			sb.content_margin_left = 66.0
			b.add_theme_stylebox_override(st, sb)
		var f := Portrait.make(cid, Vector2(54, 54), Portrait.FACE)
		f.position = Vector2(2, 2)
		b.add_child(f)
		if why != "":
			f.modulate.a = 0.5
	return b


## 명령을 받은 사람의 짧은 대답
func _ack(cid: String) -> void:
	if quiet or cid == "" or not w.chars.has(cid):
		return
	var t := Game.voice(cid, "ok", 1)
	if t != "":
		_toast_say(cid, t)


## 달이 바뀐 뒤 창이 모두 닫히면 한마디씩: 임금(새 사람 · 빈 창고)과 책사(이번 달에 할 일). 저마다 한 달에 한 번
var _words: Array = []
var _words_at := -1
var _word_gap := 0.0
var _got_new := false


func _month_words() -> void:
	_words.clear()
	var ld := w.lord(w.player)
	if _got_new and Game.voice_text(ld, "ld_new") != "":
		_words.append([ld, "ld_new"])
	elif Advice.months_of_grain(w) < 2.5 and Game.voice_text(ld, "ld_poor") != "" and w.now() - int(w.flags.get("ld_poor_at", -99)) >= 6:
		w.flags["ld_poor_at"] = w.now()
		_words.append([ld, "ld_poor"])
	_got_new = false
	var a := Advice.word(w)
	# 같은 말을 달마다 되풀이하지 않는다: 지난번과 갈래가 같으면 석 달에 한 번만
	if not a.is_empty() and Game.voice_text(a[0], a[1]) != "" and (a[1] != String(w.flags.get("a_word", "")) or w.now() - int(w.flags.get("a_word_at", -99)) >= 3):
		_words.append(a)


func _words_tick(delta: float) -> void:
	if quiet or _dlg != null or phase != "orders" or pick_mode != "" or view.touring() or banner.modulate.a > 0.05 or Game.voice_playing() or is_instance_valid(_talk):
		_word_gap = 0.9
		return
	if is_instance_valid(_guide_node) and not _guide_node.get_meta("said"):
		return
	_word_gap -= delta
	if _word_gap > 0.0:
		return
	if _words_at != w.now():
		_words_at = w.now()
		_month_words()
	if _words.is_empty():
		return
	var x: Array = _words.pop_front()
	if String(x[1]).begins_with("a_"):
		w.flags["a_word"] = x[1]
		w.flags["a_word_at"] = w.now()
	_word_gap = 1.2
	var t := Game.voice(x[0], x[1], 0)
	if t != "":
		_float_say(_say_panel(x[0], t, ""), maxf(2.6, Game.voice_len() + 0.4))


## 얼굴과 말이 함께 뜨는 알림
func _toast_say(cid: String, text: String, sub: String = "") -> void:
	_float_say(_say_panel(cid, text, sub), 2.6)


## 잠깐 떴다 사라지는 말. 누를 것이 아니므로 마우스는 뚫고 지나간다(칸 하나라도 마우스를 받으면 그 밑의 단추가 몇 초 동안 눌리지 않는다)
func _float_say(pc: Control, secs: float) -> void:
	if _say_node != null and is_instance_valid(_say_node):
		_say_node.queue_free()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in pc.find_children("*", "Control", true, false):
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pc)
	_say_node = pc
	_say_low = false
	_say_tuck()
	var tw := pc.create_tween()
	pc.modulate.a = 0.0
	tw.tween_property(pc, "modulate:a", 1.0, 0.15)
	tw.tween_interval(secs)
	tw.tween_property(pc, "modulate:a", 0.0, 0.6)
	tw.tween_callback(pc.queue_free)


## 지도 위 왼쪽 아래에 뜨고, 창이 열리면 아래 띠로 내려간다. 창이 띠까지 내려올 만큼 크면 창 밑에 깔린다(고를 글을 덮지 않게)
var _say_low := false
func _say_tuck() -> void:
	if _say_node == null or not is_instance_valid(_say_node):
		return
	_say_low = _say_low or _dlg != null
	var h := _say_node.size.y
	_say_node.position = Vector2(24, size.y - h - 3.0 if _say_low else size.y - CHRON_H - 24.0 - h)
	if _dlg == null or _say_node.get_index() < dlg_layer.get_index():
		return
	for box in _dlg.find_children("*", "PanelContainer", true, false):
		if (box as Control).get_global_rect().intersects(_say_node.get_global_rect()):
			move_child(_say_node, dlg_layer.get_index())
			return


## small = 아래 띠(CHRON_H) 안에 두 줄이 다 들어가게 조금 작은 글씨로
func _say_panel(cid: String, text: String, sub: String = "", small := false) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _flat(Color(Game.PAPER, 0.97), Game.INK, 2, 10, 4 if small else 8))
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	pc.add_child(h)
	var f := _face(cid, 92.0)
	f.live = true
	h.add_child(f)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	h.add_child(v)
	v.add_child(_lbl(w.cname(cid), 20 if small else 22, Game.HAN, Game.font_bold))
	v.add_child(_lbl("“%s”" % text, 24 if small else 27, Game.INK, Game.font_bold))
	if sub != "":
		v.add_child(_lbl(sub, 19 if small else 21, Game.INK3))
	return pc


var _say_node: Control = null


# ---------- 첫 달 길잡이 ----------
## 새 이야기의 첫 두 달만, 소하가 다음에 할 것을 한 줄로 알려 준다. 누를 것은 없고, 하면 저절로 다음으로 넘어간다.
const GUIDE := [
	["guide_city", "누르면 카메라가 내려갑니다 · 휠로 당기고, 오른쪽 단추로 돌아옵니다"],
	["guide_build", "오른쪽 창의 빈 칸(+)이나 도시의 빈 터 · 짓기는 할 일을 쓰지 않습니다"],
	["guide_month", "할 일 세 번은 다 쓰지 않아도 됩니다 · N 키나 오른쪽 위 단추"],
	["guide_people", "오른쪽 창 아래 「인재 명부」 · 붉은 테는 지금 얻을 수 있는 사람"],
]
## 형양: 장량이 패왕을 부리는 법을 짚어 준다. 앞의 셋은 첫 두 달, 뒤의 둘은 처음 쓸 수 있게 된 때 두 달 동안.
const GUIDE_XY := [
	["xy_g_mind", "오른쪽 창의 「그의 마음」 · 왜 그리로 가는지, 무엇이면 돌아서는지 적혀 있습니다"],
	["xy_g_build", "우리 땅을 누르고 빈 칸(+)에 · 짓기는 할 일을 쓰지 않습니다"],
	["xy_g_month", "위의 「지침」이 70을 넘으면 해하로 갈 수 있습니다 · N 키나 「달을 넘긴다」"],
	["xy_g_raid", "오른쪽 창의 「팽월의 유격」 · 할 일을 쓰지 않고 패왕의 발길을 뒤로 돌립니다"],
	["xy_g_lords", "오른쪽 창의 「제후에게」 · 땅을 약속하면 해하에 군사를 이끌고 옵니다"],
]
var _guide_node: Control = null
var _guide_at := -1


func _guide_who() -> String:
	return "zhangliang" if str(w.scen.get("guide", "")) == "xingyang" else "xiaohe"


## 지금 알려 줄 것(-1 = 없음). 한 일은 세상(flags)에 적어 저장해도 이어진다.
func _guide_step() -> int:
	var past := w.since()
	var who := _guide_who()
	if not w.scen.has("guide") or w.ended != "" or not w.chars.has(who) or w.chars[who].get("faction", "") != w.player:
		return -1
	if who == "zhangliang":
		return _guide_xy(past)
	if past > 1:
		return -1
	var g := int(w.flags.get("guide", 0))
	if past == 1:
		return 3 if g < 4 else -1
	if g == 0 and sel != "" and w.provs[sel].owner == w.player:
		g = 1
	if g == 1:
		for pid in w.provs_of(w.player):
			if not (w.provs[pid].project as Dictionary).is_empty():
				g = 2
	w.flags["guide"] = g
	return mini(g, 2)


## 형양: 마음 읽기 → 짓기 → 달 넘기기, 그 뒤로 팽월과 손잡은 때와 땅을 약속할 수 있게 된 때 한 번씩
func _guide_xy(past: int) -> int:
	var f := w.flags
	if past <= 1:
		if not f.has("g_mind"):
			return 0
		for pid in w.provs_of(w.player):
			if not (w.provs[pid].project as Dictionary).is_empty():
				f["g_build"] = 1
		if not f.has("g_build"):
			return 1
		if past == 0:
			return 2
	if f.has("pengyue_ally") and int(w.stats.get("raids", 0)) == 0 and _guide_fresh("g_raid"):
		return 3
	if not f.has("g_lords"):
		for cid in Hegemon.cfg(w).get("fiefs", {}):
			if Hegemon.can_promise(w, cid) == "" and _guide_fresh("g_lords_at"):
				return 4
	return -1


## 처음 알려 준 달과 그다음 달까지만
func _guide_fresh(key: String) -> bool:
	if not w.flags.has(key):
		w.flags[key] = w.now()
	return w.now() - int(w.flags[key]) <= 1


func _guide() -> void:
	if quiet:
		return
	var k := _guide_step()
	if k == _guide_at and (k < 0 or is_instance_valid(_guide_node)):
		return
	_guide_at = k
	if is_instance_valid(_guide_node):
		_guide_node.queue_free()
	_guide_node = null
	if k < 0:
		return
	var who := _guide_who()
	var g: Array = (GUIDE_XY if who == "zhangliang" else GUIDE)[k]
	var said := Game.voice_text(who, g[0])
	if said.length() > 34:
		said = said.replace(". ", ".\n")        # 긴 말은 두 줄로 — 연대기를 덜 가리게
	_guide_node = _say_panel(who, said, g[1], said.contains("\n"))
	_guide_node.set_meta("say", [who, g[0]])
	_guide_node.modulate.a = 0.0
	_guide_node.set_meta("said", false)
	add_child(_guide_node)
	move_child(_guide_node, dlg_layer.get_index())


## 창이 열려 있거나 땅을 고르는 중, 다른 사람이 말하는 중에는 길잡이를 잠깐 숨긴다
func _process(delta: float) -> void:
	view.can_pan = _dlg == null and phase == "orders"
	_say_tuck()
	_words_tick(delta)
	if is_instance_valid(_talk) and (_dlg != null or phase != "orders"):
		_talk.leave()
	if not is_instance_valid(_guide_node):
		return
	var on: bool = _dlg == null and pick_mode == "" and phase == "orders" and not view.touring() and banner.modulate.a < 0.05 \
		and not (_say_node != null and is_instance_valid(_say_node))
	_guide_node.modulate.a = move_toward(_guide_node.modulate.a, 1.0 if on else 0.0, delta * 4.0)
	# 아래 띠의 오른쪽 빈자리에: 지도 위에 두면 우리 땅이나 작은 지도를 가려, 눌러도 눌리지 않았다(12/29)
	_guide_node.position = Vector2(size.x - SIDE_W - _guide_node.size.x - 14.0, size.y - CHRON_H + (CHRON_H - _guide_node.size.y) * 0.5)
	if on and _guide_node.modulate.a > 0.9 and not _guide_node.get_meta("said"):
		_guide_node.set_meta("said", true)
		var say: Array = _guide_node.get_meta("say")
		Game.voice(say[0], say[1], 1)


## 내용이 적으면 그만큼만, 많으면 h까지 자라고 그 뒤로는 굴린다
func _scroll(parent: Control, h: float) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# 막대 자리는 늘 비워 둔다: 높이가 경계에 걸리면 막대가 생기고(폭이 줄어 줄이 늘고) 사라지기를 끝없이 되풀이해 게임이 멈췄다(12/26)
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	parent.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	sc.add_child(v)
	var fit := func() -> void:
		sc.custom_minimum_size.y = minf(h, v.get_combined_minimum_size().y + 4.0)
	v.minimum_size_changed.connect(fit)
	return v


## 장수 단추를 늘어놓는 칸. 많으면 h까지만 자라고 그 안에서 굴린다(나라가 커져 서른 명이 모여도 창이 화면을 넘지 않게).
## 단추를 눌러 창을 다시 그려도 보던 자리를 지킨다(key로 기억).
func _chip_area(parent: Control, h: float, key: String) -> HFlowContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE     # 까닭은 _scroll과 같다
	sc.follow_focus = true
	parent.add_child(sc)
	var f := HFlowContainer.new()
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.add_theme_constant_override("h_separation", 8)
	f.add_theme_constant_override("v_separation", 8)
	sc.add_child(f)
	sc.set_meta("most", h)
	var fit := func() -> void:
		sc.custom_minimum_size.y = minf(float(sc.get_meta("most")), f.get_combined_minimum_size().y + 2.0)
	f.minimum_size_changed.connect(fit)
	_keep_chips_at(sc, key)
	return f


## 알릴 말이 많아 창이 화면을 넘치면, 넘친 만큼 사람 칸들을 낮춘다(칸은 굴려서 본다)
func _squeeze(areas: Array) -> void:
	for _i in 3:
		await get_tree().process_frame
		if _dlg == null or not areas.all(func(f): return is_instance_valid(f)):
			return
		var pc: Control = _dlg.find_children("*", "PanelContainer", true, false)[0]
		var over := pc.size.y - (get_viewport_rect().size.y - 20.0)
		if over <= 0.0:
			return
		for f in areas:
			var sc: ScrollContainer = f.get_parent()
			var h := sc.custom_minimum_size.y          # 한 줄짜리 칸은 그대로 둔다(늘리지 않는다)
			sc.set_meta("most", maxf(minf(h, 72.0), h - ceilf(over / areas.size())))
			sc.custom_minimum_size.y = sc.get_meta("most")


func _keep_chips_at(sc: ScrollContainer, key: String) -> void:
	var want := int(_chips_at.get(key, 0))
	if want > 0:
		await get_tree().process_frame
		await get_tree().process_frame
		if not is_instance_valid(sc):
			return
		sc.scroll_vertical = want
	sc.get_v_scroll_bar().value_changed.connect(func(x: float) -> void: _chips_at[key] = int(x))


## 칸을 바로 비운다. queue_free만 하면 그 프레임 동안 옛 것과 새 것이 함께 있어 칸이 두 배로 커지고,
## 옆의 굴리는 목록이 늘어났다 줄면서 보던 자리가 맨 위로 튄다(12/23).
static func _clear(box: Node) -> void:
	for ch in box.get_children():
		box.remove_child(ch)
		ch.queue_free()


static func _pct(p: float) -> String:
	return "%d%%" % int(round(p * 100.0))


static func _col_hex(c: Color) -> String:
	return "#" + c.to_html(false)


## 충성 색: 높으면 먹, 흔들리면 누런빛, 위험하면 붉게
static func _loy_col(v: int) -> Color:
	if v < 30:
		return Game.HAN
	if v < 55:
		return Color("#9A6B12")
	return Game.INK2


# ---------- 다시 그리기 ----------
func refresh() -> void:
	if w == null:
		return
	_top_bar()
	_side()
	_chronicle()
	view.selected = sel
	view.sync()
	_guide()


func _top_bar() -> void:
	for c in top.get_children():
		c.queue_free()
	top.add_theme_constant_override("separation", 20)
	var f: Dictionary = w.factions[w.player]
	var seal := _lbl(f.seal, 42, Game.over(Color(f.color)), Game.font_title)
	seal.add_theme_stylebox_override("normal", _flat(Color(f.color), Color(f.color), 0, 10, 0))
	top.add_child(seal)
	var left := acts.left()
	var date := _lbl(w.date_text(), 32, Game.PAPER, Game.font_bold)
	date.tooltip_text = left[1]
	date.mouse_filter = Control.MOUSE_FILTER_PASS
	top.add_child(date)
	var inc := Rules.income_of(w, w.player)
	var use := Rules.grain_use(w, w.player)
	var gin := Rules.grain_income_of(w, w.player)
	var g := _lbl("돈 %s +%s" % [Rules.fmt(w.gold()), Rules.fmt(inc)], 24, Game.PAPER, Game.font_body)
	g.tooltip_text = "매달 들어오는 돈: 땅마다 사람 수와 민심만큼, 시장마다 더."
	g.mouse_filter = Control.MOUSE_FILTER_PASS
	top.add_child(g)
	var net := gin - use
	var gr := _lbl("곡식 %s %s%s" % [Rules.fmt(w.grain()), "+" if net >= 0 else "−", Rules.fmt(absi(net))], 24, Game.PAPER if net >= 0 else Color("#F0B24A"), Game.font_body)
	gr.tooltip_text = "매달 논밭과 땅에서 +%s, 병사가 −%s 먹는다(한 명당 0.2석). 9월 가을걷이에는 논밭마다 석 달 치를 더 거둔다(+%s).\n누르면 곡식을 사고판다." % [Rules.fmt(gin), Rules.fmt(use), Rules.fmt(Rules.grain_income_of(w, w.player, true) - gin)]
	gr.mouse_filter = Control.MOUSE_FILTER_STOP
	gr.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	gr.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and _dlg == null and w.ended == "":
			_dlg_trade())
	top.add_child(gr)
	var tin := Rules.troop_income_of(w, w.player)
	var tl := _lbl("병사 %s%s" % [Rules.fmt(w.troops_of(w.player)), (" +" + Rules.fmt(tin)) if tin > 0 else ""], 24, Game.PAPER, Game.font_body)
	tl.tooltip_text = "병영이 매달 병사를 모은다. 급할 때는 땅을 골라 '징병'(할 일 하나)."
	tl.mouse_filter = Control.MOUSE_FILTER_PASS
	top.add_child(tl)
	# 할 일 점
	var od := HBoxContainer.new()
	od.add_theme_constant_override("separation", 6)
	od.add_child(_lbl("할 일", 24, Game.PAPER, Game.font_body))
	var total := int(w.scen.get("orders_per_month", 3)) + int(w.orders_bonus)
	for i in maxi(total, w.orders_left):
		var on := i < w.orders_left
		od.add_child(_lbl("●" if on else "○", 28, Color("#F0B24A") if on else Color(Game.PAPER, 0.5), Game.font_body))
	od.tooltip_text = "한 달에 할 수 있는 명령(출병·이동·인재·계략·징병…). 태수 바꾸기·시설 짓기·상 주기·곡식 사고팔기는 할 일을 쓰지 않는다."
	od.mouse_filter = Control.MOUSE_FILTER_PASS
	top.add_child(od)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(sp)
	var gauge := heg.gauge() if Hegemon.on(w) else _chu_gauge()
	top.add_child(gauge)
	var ll := _lbl(left[0], 24, Color("#F0B24A") if left[2] else Game.PAPER, Game.font_body)
	ll.tooltip_text = left[1]
	ll.mouse_filter = Control.MOUSE_FILTER_PASS
	top.add_child(ll)
	var end_b := _btn("달을 넘긴다", _end_month, 180)
	end_b.add_theme_stylebox_override("normal", _flat(Game.HAN, Game.PAPER, 2, 16, 7))
	end_b.add_theme_color_override("font_color", Game.PAPER)
	if w.ended != "":
		end_b.disabled = true
	top.add_child(end_b)
	var menu_b := _btn("≡", _menu, 56)
	menu_b.tooltip_text = "저장·불러오기·처음 화면 (Esc)"
	top.add_child(menu_b)
	# 나라가 커져 숫자가 길어져도 메뉴 단추가 화면 밖으로 밀리지 않게, 넘치면 조금씩 좁힌다.
	# 끝까지 넘치면 매달 늘어나는 수를 뺀다(마우스를 올리면 나온다)
	var room := get_viewport_rect().size.x - 36.0
	for step in 4:
		if _row_width(top) <= room:
			break
		match step:
			0:
				top.add_theme_constant_override("separation", 14)
			1:
				(gauge.get_meta("bar") as Control).custom_minimum_size.x = 110.0
			2:
				for l in [g, gr, tl]:
					l.add_theme_font_size_override("font_size", 21)
			3:
				g.text = "돈 %s" % Rules.fmt(w.gold())
				gr.text = "곡식 %s" % Rules.fmt(w.grain())
				tl.text = "병사 %s" % Rules.fmt(w.troops_of(w.player))


## 가로줄에 놓인 것들이 차지하는 너비(곧 지워질 것은 빼고)
func _row_width(row: HBoxContainer) -> float:
	var x := 0.0
	var n := 0
	for c in row.get_children():
		if c is Control and not c.is_queued_for_deletion():
			x += c.get_combined_minimum_size().x
			n += 1
	return x + maxi(0, n - 1) * row.get_theme_constant("separation")


## 초의 경계 막대: 60에서 범증의 첩자, 85에서 항우가 온다
func _chu_gauge() -> Control:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	var said := realm.gauge()
	box.add_child(_lbl(said[0], 24, Game.PAPER, Game.font_body))
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(170, 30)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var v := w.chu
	bar.draw.connect(func() -> void:
		var bw := bar.custom_minimum_size.x
		var r := Rect2(Vector2(0, 7), Vector2(bw, 16))
		bar.draw_rect(r, Color(Game.PAPER, 0.18))
		var fill := Color("#C9A227").lerp(Game.HAN, clampf((v - 40.0) / 50.0, 0.0, 1.0))
		bar.draw_rect(Rect2(r.position, Vector2(bw * v / 100.0, 16)), fill)
		for t in [60, 85]:
			var x: float = bw * float(t) / 100.0
			bar.draw_line(Vector2(x, 2), Vector2(x, 28), Game.PAPER, 2.0)
		bar.draw_rect(r, Color(Game.PAPER, 0.6), false, 1.5))
	bar.tooltip_text = said[1]
	box.add_child(bar)
	box.set_meta("bar", bar)
	box.add_child(_lbl(str(v), 26, Game.PAPER if v < 60 else Color("#F0B24A"), Game.font_bold))
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	return box


func _chronicle() -> void:
	for c in chron.get_children():
		c.queue_free()
	var row := _hbox(chron, 20)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	row.add_child(lv)
	var cl := _lbl("연대기", 24, Game.INK3, Game.font_bold)
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(cl)
	var all_b := _btn("모두 보기", _show_chronicle)
	all_b.custom_minimum_size = Vector2(0, 30)
	all_b.add_theme_font_size_override("font_size", 18)
	lv.add_child(all_b)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 4)
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(rv)
	var left := 2 if _ahead_line(rv) else 3
	var n := w.chronicle.size()
	for i in range(maxi(0, n - left), n):
		var e: Dictionary = w.chronicle[i]
		var col: String = KIND_COL.get(e.get("kind", ""), "#3A3632")
		rv.add_child(_strip("[color=#6B645B]%s[/color]  [color=%s]%s[/color]" % [World.key_text(int(e.t)).replace("기원전 ", ""), col, _esc(e.text)]))


## 다음 달에 일어날 일 한 줄(연대기 맨 위): 한 달 더 넘겨 보고 싶어지게
const AHEAD_COL := {"betray": "#B3261E", "chu": "#B3261E", "lord": "#B3261E", "omen": "#B3261E", "ward": "#2F6F62", "build": "#6B4F2A", "harvest": "#2F6F62", "back": "#22456B", "scheme": "#22456B", "meet": "#7A3B6B", "soon": "#6B645B"}
const AHEAD_MAX := 4


func _ahead_line(parent: Control) -> bool:
	var list := Turn.ahead(w)
	if list.is_empty() or w.ended != "":
		return false
	var head := _hbox(parent, 14)
	# 공사가 여럿 끝나면 한마디로 묶는다
	var works := list.filter(func(a): return a[0] == "build")
	if works.size() > 2:
		var names := works.slice(0, 2).map(func(a): return w.pname(a[2]))
		var at := list.find(works[0])
		list = list.filter(func(a): return a[0] != "build")
		list.insert(at, ["build", "%s 등 %d곳 공사가 끝난다" % ["·".join(PackedStringArray(names)), works.size()], ""])
	# 칸을 넘지 않을 만큼만 적고 나머지는 "외 N"으로
	var room := size.x - SIDE_W - 420.0
	var parts := []
	var used := 0.0
	for a in list:
		var tw: float = Game.font_bold.get_string_size(String(a[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 46.0
		if parts.size() >= AHEAD_MAX or (not parts.is_empty() and used + tw > room):
			break
		used += tw
		parts.append("[color=%s]%s[/color]" % [AHEAD_COL.get(a[0], "#3A3632"), _esc(a[1])])
	if list.size() > parts.size():
		parts.append("[color=#6B645B]외 %d[/color]" % (list.size() - parts.size()))
	var near := list.any(func(a): return a[0] != "soon")
	var tag := _lbl("다음 달" if near else "머지않아", 20, Game.PAPER, Game.font_bold)
	tag.add_theme_stylebox_override("normal", _flat(Game.INK2, Game.INK2, 0, 10, 0))
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(tag)
	var r := _strip("[b]%s[/b]" % "   ·   ".join(PackedStringArray(parts)))
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(r)
	return true


## 한 줄로만 보이는 글: 길어도 칸을 밀어 넓히지 않고 끝에서 잘린다(밀어 넓히면 아래 띠가 오른쪽 칸을 덮는다)
func _strip(text: String, size_px: int = 22) -> RichTextLabel:
	var r := _rich(text, size_px)
	r.fit_content = false
	r.autowrap_mode = TextServer.AUTOWRAP_OFF
	r.clip_contents = true
	r.custom_minimum_size = Vector2(0, ceilf(Game.font_bold.get_height(size_px)))
	return r


static func _esc(s: String) -> String:
	return s.replace("[", "[lb]")


# ---------- 오른쪽 칸 ----------
func _side() -> void:
	for c in side.get_children():
		c.queue_free()
	if sel == "" or not w.provs.has(sel):
		_side_overview()
	else:
		_side_province(sel)


func _side_overview() -> void:
	var f: Dictionary = w.factions[w.player]
	var lid := w.lord(w.player)
	var lord: Dictionary = w.chars[lid]
	var lh := _hbox(side, 16)
	lh.add_child(_face(lid, 124, Color(f.color), 3))
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", -4)
	lv.alignment = BoxContainer.ALIGNMENT_CENTER
	lh.add_child(lv)
	lv.add_child(_lbl(f.name + " " + f.seal, 60, Game.INK, Game.font_brush))
	lv.add_child(_lbl("%s %s" % [lord.get("title", ""), lord.name], 24, Game.INK3))
	court.seats(side)
	court.counsel(side)
	_hline(side)
	if Acts.on(w):
		acts.ribbon(side)
	realm.omen_btns(side)
	if Hegemon.on(w):
		heg.goals(side)
		heg.card(side)
	elif realm.on():
		realm.goals(side)
	elif Acts.on(w):
		acts.goals(side)
	else:
		var goal := []
		for pid in w.rule("goal", {}).get("owns", []):
			goal.append(("[color=#B3261E]■[/color] " if w.is_mine(pid) else "□ ") + w.pname(pid))
		side.add_child(_rich("[b]목표[/b]  %s\n%s\n[color=#6B645B]기한 %s · %s[/color]" % [w.word("goal"), "   ".join(PackedStringArray(goal)), World.key_text(w.deadline()), w.word("lose")], 24))
	_hline(side)
	side.add_child(_rich(_monthly_all(), 24))
	for m in w.meets:
		side.add_child(_meet_btn(m))
	gifts.vault_btn(side)
	gv.tale_btn(side)
	gv.near(side)
	var mine := w.provs_of(w.player)
	var empty := 0
	for pid in mine:
		empty += maxi(0, Rules.free_slots(w.provs[pid]))
	# 땅이 많아지면 남의 땅과 닿은 앞줄만 펼치고, 후방은 한 줄로 접는다(누르면 펼침)
	var front := mine
	var rear := []
	if mine.size() > 7:
		var hub := Rules.rally(w)
		var edge := mine.filter(func(x): return x == hub or w.neighbors(x).any(func(q): return not w.is_mine(q) and not w.provs[q].offmap))
		# 군사가 모이는 곳이 맨 위, 그다음은 군사가 많은 차례로 여섯
		edge.sort_custom(func(a, b): return (1 << 30 if a == hub else int(w.provs[a].troops)) > (1 << 30 if b == hub else int(w.provs[b].troops)))
		front = edge.slice(0, 6)
		rear = mine.filter(func(x): return not x in front)
	side.add_child(_lbl("우리 땅" if rear.is_empty() else "앞줄", 26, Game.INK, Game.font_bold))
	for pid in front:
		_land_btn(pid)
	if not rear.is_empty():
		var n := 0
		for pid in rear:
			n += int(w.provs[pid].troops)
		var rb := _btn("그 밖에 %d곳   병 %s   %s" % [rear.size(), Rules.fmt(n), "접기 ▲" if _rear_open else "펼치기 ▼"], func() -> void:
			_rear_open = not _rear_open
			refresh())
		rb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		rb.tooltip_text = "남의 땅과 닿지 않은 후방이 대부분이다. 태수에게 맡긴 땅은 알아서 짓고, 지킬 군사만 남기고 달마다 앞줄로 보낸다."
		side.add_child(rb)
		if _rear_open:
			for pid in rear:
				_land_btn(pid)
		var to := Rules.rally(w)
		if to != "":
			side.add_child(_lbl("후방 군사가 모이는 곳 — %s (땅을 눌러 바꿀 수 있습니다)" % w.pname(to), 20, Game.INK3, null, SIDE_W - 60))
	var left := w.provs_of(w.player).filter(func(x): return not Rules.is_auto(w, x))
	if empty > 0:
		side.add_child(_lbl("빈 칸 %d — %s" % [empty, "땅을 눌러 시설을 지으세요. 짓기는 할 일을 쓰지 않습니다." if not left.is_empty() else "태수들이 돈이 넉넉한 달마다 알아서 짓습니다."], 22, Color("#2F6F62"), null, SIDE_W - 60))
	var all_b := _btn("짓기를 태수들에게 모두 맡긴다" if not left.is_empty() else "짓기를 다시 내가 정한다", func() -> void:
		var to: bool = not left.is_empty()
		for q in w.provs_of(w.player):
			w.provs[q]["auto"] = to
		_toast("태수들이 돈이 넉넉한 달마다 하나씩 짓고, 남는 군사를 앞줄로 보낸다" if to and not w.old else ("태수들이 돈이 넉넉한 달마다 하나씩 짓는다(%d금은 남겨 둔다)" % Rules.AUTO_SPARE if to else "이제 짓기는 직접 정한다"))
		refresh(), SIDE_W - 60)
	side.add_child(all_b)
	_hline(side)
	var idle := []
	for cid in w.chars_of(w.player):
		if not w.chars[cid].acted and not w.is_lord(cid):
			idle.append(w.cname(cid))
	side.add_child(_rich("[b]이번 달 움직일 수 있는 장수[/b] %d명\n[color=#6B645B]%s[/color]" % [idle.size(), ", ".join(PackedStringArray(idle))], 22))
	var caps := Orders.recruitable(w)
	if not caps.is_empty():
		var names := []
		for cid in caps:
			names.append(w.cname(cid) + ("(포로)" if w.chars[cid].status == "captive" else "(재야)"))
		side.add_child(_rich("[b]등용할 수 있는 사람[/b]\n[color=#6B645B]%s[/color]" % ", ".join(PackedStringArray(names)), 22))
	var rc := _roster_count()
	side.add_child(_btn(("천하의 사람 — %d명 가운데 %d명" % [rc[1], rc[0]]) if gv.on() else "인재 명부 — 모인 사람 %d / %d" % [rc[0], rc[1]], func() -> void: _dlg_roster(), SIDE_W - 60))
	_gap(side, 8)
	side.add_child(_lbl("땅을 누르면 자세히 보고 명령을 내립니다.", 22, Game.INK3, null, SIDE_W - 60))
	side.add_child(_lbl("Q·E / LB·RB: 땅 고르기 · N / Back: 달을 넘긴다\nWASD / 오른쪽 막대: 지도 밀기\nM / 오른쪽 막대 누르기: 온 천하 ↔ 앞줄", 20, Game.INK3, null, SIDE_W - 60))


var _rear_open := false


func _land_btn(pid: String) -> void:
	var p: Dictionary = w.provs[pid]
	var b := _btn("%s   병 %s   %s" % [p.name, Rules.fmt(int(p.troops)), _fac_glyphs(p)], func() -> void: _select(pid))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	side.add_child(b)


## 땅 하나의 시설을 한 줄 글자로: 지은 것 한자, 짓는 중 工, 빈 칸 □
func _fac_glyphs(p: Dictionary) -> String:
	var s := ""
	for b in p.builds:
		s += String(Rules.fac(w, b).get("seal", "?"))
	if not p.project.is_empty() and p.project.kind != "expand":
		s += "工"
	for i in maxi(0, Rules.free_slots(p)):
		s += "□"
	return s


## 우리 세력 전체가 한 달에 얻고 쓰는 것
func _monthly_all() -> String:
	var gi := Rules.income_of(w, w.player)
	var gr := Rules.grain_income_of(w, w.player)
	var use := Rules.grain_use(w, w.player)
	var tr := Rules.troop_income_of(w, w.player)
	var t := "[b]매달[/b]  돈 [color=#9A6B12][b]+%s[/b][/color] · 곡식 [color=#2F6F62][b]+%s[/b][/color] [color=#6B645B](병사가 −%s 먹음)[/color]" % [Rules.fmt(gi), Rules.fmt(gr), Rules.fmt(use)]
	if tr > 0:
		t += " · 병사 [color=#B3261E][b]+%s[/b][/color]" % Rules.fmt(tr)
	# 군사가 인구가 받쳐 주는 수에 가까워지면 병영에 들어올 사람이 준다
	var mp := Rules.manpower(w, w.player)
	if mp < 0.6:
		t += "\n[color=#9A6B12]들어올 사람이 %s[/color] [color=#6B645B]— 이 땅들이 받쳐 줄 수 있는 군사는 %s명쯤이다[/color]" % ["없다" if mp <= 0.02 else "줄었다", Rules.fmt(int(Rules.host_cap(w, w.player) / 1000.0) * 1000)]
	return t


## 땅 하나가 한 달에 내는 것
func _monthly_line(pid: String) -> String:
	var p: Dictionary = w.provs[pid]
	var t := "[b]매달[/b]  돈 [color=#9A6B12][b]+%d[/b][/color] · 곡식 [color=#2F6F62][b]+%s[/b][/color]" % [Rules.gold_income(w, pid), Rules.fmt(Rules.grain_income(w, pid))]
	var tr := Rules.troop_income(w, pid)
	if tr > 0:
		t += " · 병사 [color=#B3261E][b]+%s[/b][/color]" % Rules.fmt(tr)
	elif Rules.count(p, "barracks") > 0:
		t += " · [color=#9A6B12]병영이 쉰다(%s)[/color]" % ("민심 20 아래" if float(p.support) < 20.0 else "들어올 사람이 없다")
	var farms := Rules.count(p, "farm")
	if farms > 0:
		var extra := int(farms * Rules.farm_unit(w, pid) * Rules.HARVEST_X)
		t += "\n[color=#6B645B]가을걷이(9월)에는 곡식 +%s 더[/color]" % Rules.fmt(extra)
	return t


## 고른 땅의 나라: 그 나라의 색 띠에 도장 · 이름 · 임금 · 우리와의 사이
func _nation_band(fid: String) -> void:
	var f: Dictionary = w.factions[fid]
	var c := Color(f.color)
	var ink := Game.over(c)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _flat(c, Game.INK, 0, 12, 3))
	side.add_child(pc)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	pc.add_child(h)
	h.add_child(_lbl(f.seal, 32, ink, Game.font_title))
	var who := w.lord_text(fid)
	var nm := _lbl("%s%s" % [f.name, " — %s의 땅" % who if fid != w.player and who != "" else " — 우리 땅" if fid == w.player else ""], 26, ink, Game.font_bold)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(nm)
	var tie := "" if fid == w.player else "싸우는 중" if w.at_war(fid, w.player) else "화친 %d달" % (int(w.flags["truce_" + fid]) - w.now()) if Lords.truce(w, fid) else ""
	if tie != "":
		var t := _lbl(tie, 21, Game.PAPER if tie == "싸우는 중" else Game.INK, Game.font_bold)
		t.add_theme_stylebox_override("normal", _flat(Game.HAN if tie == "싸우는 중" else Game.PAPER, Game.PAPER, 2 if tie == "싸우는 중" else 0, 8, 0))
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(t)


func _side_province(pid: String) -> void:
	var p: Dictionary = w.provs[pid]
	var mine := w.is_mine(pid)
	var f: Dictionary = w.factions[p.owner]
	_nation_band(p.owner)
	var head := _hbox(side, 14)
	head.add_child(_lbl(p.name, 58, Game.INK, Game.font_brush))
	var sub := [TERRAIN_NAMES.get(p.terrain, p.terrain)]
	if p.capital:
		sub.append("도읍")
	if p.riverside and p.terrain != "river":
		sub.append("강가")
	sub.append("인구 %d만" % int(p.pop))
	side.add_child(_lbl(" · ".join(PackedStringArray(sub)), 22, Game.INK3))
	if not Rules.sight(w, pid).is_empty():
		side.add_child(_sight_btn(pid))
	if p.offmap:
		side.add_child(_lbl("멀리 동쪽 — 이번 이야기에서는 칠 수 없다.", 22, Game.INK3, null, SIDE_W - 60))
	_hline(side)
	var g := GridContainer.new()
	g.columns = 8
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 2)
	side.add_child(g)
	for kv in [["병사", Rules.fmt(int(p.troops))], ["훈련", str(int(p.train))], ["성벽", str(int(p.wall))], ["민심", str(int(p.support))]]:
		g.add_child(_lbl(kv[0], 22, Game.INK3))
		g.add_child(_lbl(kv[1], 26, Game.INK, Game.font_bold))
	if mine:
		side.add_child(_rich(_monthly_line(pid), 23))
		var om := Encounters.open_at(w, pid)
		if not om.is_empty():
			side.add_child(_meet_btn(om))
	else:
		if Plots.agent(w, p.owner):
			side.add_child(_lbl("우리 사람이 된 첩자가 이 나라에 있다 (%d달)" % Plots.agent_left(w, p.owner), 22, Color("#2F6F62"), Game.font_bold, SIDE_W - 60))
		if Plots.fooled(w, p.owner):
			side.add_child(_lbl("거짓 소식을 믿고 군사를 움직이지 않는다 (%d달)" % Plots.fooled_left(w, p.owner), 22, Color("#2F6F62"), Game.font_bold, SIDE_W - 60))
	var doubted := []
	for cid in w.chars_at(pid, p.owner):
		if Plots.shut(w, cid):
			doubted.append("%s %d달" % [w.cname(cid), int(w.chars[cid].get("shut", w.now())) - w.now()])
	if not doubted.is_empty():
		side.add_child(_lbl("의심받아 싸움에 못 나섬: " + ", ".join(PackedStringArray(doubted)), 22, Game.HAN, Game.font_bold, SIDE_W - 60))
	for s in w.schemes:
		if s.target == pid:
			var t := ""
			match s.kind:
				"flood":
					t = "둑을 쌓는 중 — %d달 뒤 물이 터진다" % int(s.left)
				"bluff":
					t = "허장성세 — %d달 동안 적이 덤비지 못한다" % int(s.left)
				"plank_ruse":
					t = "명수잔도 — 장한의 눈이 잔도에 쏠려 있다 (%d달)" % int(s.left)
				"supply":
					t = "군량이 끊겼다 — %d달 동안 굶주리고 쳐들어오지 못한다" % int(s.left)
				"song":
					t = "고향 노래 — %d달 안에 치면 적의 사기가 꺾여 있다" % int(s.left)
				"bait":
					t = "유인과 매복 — 골짜기에 군사를 숨겼다 (%d달)" % int(s.left)
			if t != "":
				side.add_child(_lbl(t, 22, Game.HAN, Game.font_bold, SIDE_W - 60))
	if mine:
		realm.omen_note(side, pid)
	if Hegemon.on(w):
		heg.land_notes(side, pid)
	court.strip(side, SIDE_W - 60, Advice.on_land(w, pid))
	_hline(side)
	# 시설
	if not p.offmap:
		_side_facilities(pid)
		_hline(side)
		if mine and gv.on():
			gv.tale_btn(side, pid)
			gv.rumors(side, pid)
			_hline(side)
	# 명령: 장수가 많은 도읍에서도 굴리지 않고 바로 누르게 목록보다 위에
	_side_people_hint(pid, mine)
	if mine:
		_side_orders_mine(pid)
		_hline(side)
	elif not p.offmap:
		_side_orders_enemy(pid)
		_hline(side)
	# 태수
	if mine:
		var gl := _lbl("태수 (공짜로 바꿈)", 22, Game.INK3)
		gl.tooltip_text = "태수의 능력만큼 시설이 더 낸다: 정치 → 논밭·시장·성벽, 매력 → 병영·객사·징병, 무력 → 대장간. 태수가 없으면 ×%.1f." % Rules.NO_GOV
		gl.mouse_filter = Control.MOUSE_FILTER_PASS
		side.add_child(gl)
		var gf := HFlowContainer.new()
		gf.add_theme_constant_override("h_separation", 8)
		gf.add_theme_constant_override("v_separation", 8)
		side.add_child(gf)
		# 다스리는 솜씨(정치)가 좋은 사람부터 다섯, 나머지는 펼쳐서
		var gs := w.chars_at(pid, w.player).filter(func(x): return not w.is_lord(x))
		gs.sort_custom(func(a, b): return int(w.chars[a].pol) > int(w.chars[b].pol))
		var shown := gs if _gov_all or gs.size() <= 6 else gs.slice(0, 5)
		if p.governor != "" and p.governor in gs and not (p.governor in shown):
			shown = [p.governor] + shown.slice(0, 4)
		for cid in shown:
			var c: String = cid
			var chip := _face_chip(cid, "%s 정%d" % [w.cname(cid), int(w.chars[cid].pol)], p.governor == cid, func() -> void: _do(Orders.set_governor(w, pid, c), false, c))
			chip.tooltip_text = "정치 %d · 매력 %d · 무력 %d" % [int(w.chars[cid].pol), int(w.chars[cid].cha), int(w.chars[cid]["str"])]
			if gv.on() and Guests.way(cid) != "":
				var wd: Dictionary = Guests.data().ways[Guests.way(cid)]
				chip.text += " " + wd.seal
				chip.tooltip_text += "\n버릇 「%s」 — %s (%s)" % [Guests.way(cid), wd.good, wd.but]
			gf.add_child(chip)
		if gs.size() > 6:
			gf.add_child(_chip("접기" if _gov_all else "그 밖에 %d명" % (gs.size() - shown.size()), false, func() -> void:
				_gov_all = not _gov_all
				refresh()))
		gf.add_child(_chip("없음", p.governor == "", func() -> void: _do(Orders.set_governor(w, pid, ""), false)))
		gv.governor(side, pid)
		side.add_child(_rich("[color=#6B645B]솜씨[/color]  논밭·시장 [b]×%.2f[/b] · 병영 [b]×%.2f[/b] · 대장간 [b]×%.2f[/b]" % [Rules.gov_mult(w, pid, "farm"), Rules.gov_mult(w, pid, "barracks"), Rules.gov_mult(w, pid, "forge")], 21))
	else:
		var gname := w.cname(p.governor) if p.governor != "" else "없음"
		var gh := _hbox(side, 12)
		if p.governor != "":
			gh.add_child(_face(p.governor, 60))
		var gn := _lbl("태수 %s" % gname, 24, Game.INK2)
		gn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		gh.add_child(gn)
	_hline(side)
	# 장수
	var cs := w.chars_at(pid, p.owner)
	side.add_child(_lbl("장수 %d명" % cs.size() if Garrison.warden(w, pid) == "" else "수비대장이 지킨다 — 이름난 장수는 없다", 24, Game.INK, Game.font_bold, SIDE_W - 60))
	for cid in cs:
		side.add_child(_char_row(cid))
	_gap(side, 6)
	side.add_child(_btn("닫기", func() -> void: _select("")))


## 이 땅에서 얻을 수 있는 사람: 포로, 재야, 숨은 사람 소문
func _side_people_hint(pid: String, mine: bool) -> void:
	for cid in w.chars:
		var c: Dictionary = w.chars[cid]
		if c.status == "captive" and c.at == pid:
			side.add_child(_lbl("포로: %s (%s에 잡힘)" % [c.name, w.fname(c.captor)] + (" — 등용" if c.captor == w.player else ""), 22, Game.HAN, null, SIDE_W - 60))
	var free := []
	for cid in w.chars:
		if w.chars[cid].status == "free" and w.chars[cid].at == pid:
			free.append(w.cname(cid))
	if not free.is_empty():
		side.add_child(_lbl("재야: " + ", ".join(PackedStringArray(free)) + (" — 등용" if mine else ""), 22, Color("#2F6F62"), null, SIDE_W - 60))
	if gv.on():
		if not mine:
			gv.foreign(side, pid)
		return
	# 옛 판: 숨은 사람 소문(우리 땅이면 인재 찾기로 찾는다)
	var hidden := 0
	for cid in w.chars:
		if w.chars[cid].status == "hidden" and w.chars[cid].at == pid:
			hidden += 1
	if hidden > 0:
		side.add_child(_lbl("소문: 이 땅 어딘가에 숨어 사는 사람이 있다" + (" — 인재 찾기" if mine else " — 땅을 얻으면 찾을 수 있다"), 22, Color("#2F6F62"), null, SIDE_W - 60))


## 시설 칸: 우리 땅이면 누를 수 있다(빈 칸 → 짓기, 지은 칸 → 보기·헐기, 짓는 칸 → 그만두기)
func _side_facilities(pid: String) -> void:
	var p: Dictionary = w.provs[pid]
	var mine := w.is_mine(pid)
	var head := _hbox(side, 12)
	head.add_child(_lbl("시설 %d/%d칸" % [p.builds.size(), int(p.slots)], 24, Game.INK, Game.font_bold))
	if mine:
		head.add_child(_lbl("짓기는 할 일을 쓰지 않는다", 20, Game.INK3))
	if p.builds.is_empty() and not mine:
		side.add_child(_lbl("시설 없음", 22, Game.INK3))
		return
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	side.add_child(grid)
	for i in p.builds.size():
		var kind: String = p.builds[i]
		var fd := Rules.fac(w, kind)
		var idx: int = i
		var cb := (func() -> void: _dlg_facility(pid, idx)) if mine else (func() -> void: pass)
		grid.add_child(_fac_cell(fd.get("seal", "?"), fd.get("name", kind), "built", cb, Rules.fac_effect(w, pid, kind)))
	if not mine:
		return
	if not p.project.is_empty() and p.project.kind != "expand":
		var pd := Rules.fac(w, p.project.kind)
		grid.add_child(_fac_cell("工", "%s %d달" % [pd.get("name", ""), int(p.project.left)], "project", func() -> void: _dlg_project(pid),
			"%s 짓는 중 — %d달 뒤 끝남" % [pd.get("name", ""), int(p.project.left)]))
	for i in maxi(0, Rules.free_slots(p)):
		grid.add_child(_fac_cell("+", "짓기", "empty", func() -> void: _dlg_build(pid), "빈 칸 — 눌러서 시설을 짓는다"))
	if not p.project.is_empty() and p.project.kind == "expand":
		side.add_child(_lbl("땅을 넓히는 중 — %d달 뒤 칸 +1" % int(p.project.left), 22, Game.HAN, Game.font_bold))
	elif Rules.free_slots(p) <= 0 and p.project.is_empty():
		var why := Orders.can_build(w, pid, "expand")
		side.add_child(_btn("땅 넓히기 (+1칸 · %d금 · 2달)" % Rules.build_cost(w, pid, "expand"), func() -> void: _dlg_build(pid), 0.0, why))
	if gv.on():
		gv.styles(side, pid)
		_side_rally(pid)
		return
	# 옛 판 — 태수에게 맡기기: 켜 두면 돈이 넉넉한 달에 태수가 알아서 하나씩 짓는다
	var on := Rules.is_auto(w, pid)
	var ah := _hbox(side, 12)
	var chip := _chip("태수에게 맡긴다", on, func() -> void:
		p["auto"] = not on
		refresh())
	chip.tooltip_text = "켜 두면 태수가 달마다 알아서 하나씩 짓는다. 성벽·곡식·돈 가운데 모자란 것부터, 돈은 %d금을 늘 남겨 둔다." % Rules.AUTO_SPARE
	if not w.old:
		chip.tooltip_text += "\n지킬 군사만 남기고, 남는 군사는 달마다 모이는 곳으로 한 길씩 보낸다."
	ah.add_child(chip)
	if on:
		var next := Rules.auto_pick(w, pid)
		var t := "빈 칸이 나면 짓는다" if next == "" else "다음은 %s(%d금)" % [Rules.fac(w, next).get("name", next), Rules.build_cost(w, pid, next)]
		var al := _lbl(t, 21, Color("#2F6F62"))
		al.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ah.add_child(al)
	_side_rally(pid)


## 후방 군사가 모이는 곳
func _side_rally(pid: String) -> void:
	if w.old or w.provs_of(w.player).size() < 4:
		return
	# 후방 군사가 모이는 곳: 하나만 고른다
	var here := Rules.rally(w) == pid
	var rh := HFlowContainer.new()          # 「다음 달 1,700명이 형양 쪽으로 떠난다」가 길면 아랫줄로(한 줄로 두면 칸이 통째로 밀린다)
	rh.add_theme_constant_override("h_separation", 12)
	rh.add_theme_constant_override("v_separation", 4)
	side.add_child(rh)
	var rc := _chip("후방 군사는 이리로", here, func() -> void:
		if here:
			w.flags.erase("rally")
		else:
			w.flags["rally"] = pid
		refresh())
	rc.tooltip_text = "태수에게 맡긴 땅들이 남는 군사를 달마다 한 길씩 이 땅으로 보낸다. 할 일을 쓰지 않는다."
	rh.add_child(rc)
	var send := Rules.to_forward(w, pid)
	var rt := "이 땅으로 모인다" if here else ("다음 달 %s명이 %s 쪽으로 떠난다" % [Rules.fmt(send), w.pname(Rules.rally(w))] if send > 0 and Rules.rally(w) != "" else "")
	if rt != "":
		var rl := _lbl(rt, 20, Color("#2F6F62"))
		rl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rh.add_child(rl)


## 시설 칸 단추: 큰 한자와 작은 이름
func _fac_cell(glyph: String, name: String, kind: String, cb: Callable, tip: String = "") -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(86, 84)
	b.focus_mode = Control.FOCUS_ALL
	b.tooltip_text = tip
	var bg := Game.INK
	var fg := Game.PAPER
	var border := Game.INK
	if kind == "project":
		bg = Color(Game.PAPER, 0.95)
		fg = Game.HAN
		border = Game.HAN
	elif kind == "empty":
		bg = Color(Game.PAPER, 0.55)
		fg = Game.INK3
		border = Game.INK4
	b.add_theme_stylebox_override("normal", _flat(bg, border, 2, 2, 2))
	b.add_theme_stylebox_override("hover", _flat(bg.lerp(Game.HAN, 0.45), Game.HAN, 3, 2, 2))
	b.add_theme_stylebox_override("pressed", _flat(Game.HAN, Game.HAN, 3, 2, 2))
	b.add_theme_stylebox_override("focus", _flat(Color(0, 0, 0, 0), Game.HAN, 3, 2, 2))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var gl := _lbl(glyph, 38, fg, Game.font_title, 0.0, HORIZONTAL_ALIGNMENT_CENTER)
	gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(gl)
	var nl := _lbl(name, 18, fg, Game.font_bold, 0.0, HORIZONTAL_ALIGNMENT_CENTER)
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(nl)
	b.pressed.connect(func() -> void:
		Game.sfx("ui_ok", -6.0)
		cb.call())
	return b


## 지으면 이 땅의 숫자가 어떻게 바뀌나(지금 → 지은 뒤)
func _build_preview(pid: String, kind: String) -> String:
	var p: Dictionary = w.provs[pid]
	match kind:
		"farm":
			var u := int(Rules.farm_unit(w, pid))
			var now := Rules.grain_income(w, pid)
			return "곡식 %s → [b]%s[/b]/달 (+%s) · 가을걷이에 +%s 더" % [Rules.fmt(now), Rules.fmt(now + u), Rules.fmt(u), Rules.fmt(u * Rules.HARVEST_X)]
		"market":
			var u := int(Rules.market_unit(w, pid))
			var now := Rules.gold_income(w, pid)
			return "돈 %d → [b]%d[/b]/달 (+%d)" % [now, now + u, u]
		"barracks":
			var now := Rules.troop_income(w, pid)
			var add := int(round(Rules.barracks_unit(w, pid) / 100.0) * 100)
			var t := "병사 %s → [b]%s[/b]/달 · 훈련 +%d/달" % [Rules.fmt(now), Rules.fmt(now + add), int(Rules.BARRACKS_TRAIN)]
			if float(p.support) < 20.0:
				t += " [color=#9A6B12](민심 20 아래에서는 병사가 모이지 않는다)[/color]"
			elif Rules.manpower(w, w.player) <= 0.02:
				t += " [color=#9A6B12](지금은 들어올 사람이 없다 — 군사가 인구에 넘친다)[/color]"
			return t
		"wall":
			return "성벽 %d → [b]%d[/b] · 그 뒤 매달 +%d 고침 · 지킬 때 강하다" % [int(p.wall), mini(100, int(p.wall + Rules.WALL_ADD)), int(Rules.WALL_FIX)]
		"shrine":
			return "민심 [b]+1[/b]/달 · 글 하는 사람과 별 보는 사람이 찾아오는 까닭이 된다"
		"inn":
			if gv.on():
				return "이 땅에서 등용 [b]+%d%%[/b] · 길손과 말 잘하는 사람이 찾아오는 까닭이 된다" % int(Rules.INN_RECRUIT * 100)
			var n := 0
			for q in w.provs_of(w.player):
				n += Rules.count(w.provs[q], "inn")
			var ch := minf(0.6, Rules.INN_VISIT * (n + 1))
			return "떠돌던 인재가 찾아옴(한 달 %s) · 이 땅 인재 찾기 +%d%% · 등용 +%d%%" % [_pct(ch), int(Rules.INN_SEARCH * 100), int(Rules.INN_RECRUIT * 100)]
		"forge":
			return "이 땅 군대 힘 [b]+%d%%[/b](치든 지키든) · 훈련 +%d/달" % [int(Rules.FORGE_POWER * 100), int(Rules.FORGE_TRAIN)]
		"expand":
			return "칸 %d → [b]%d[/b]" % [int(p.slots), mini(Rules.SLOTS_MAX, int(p.slots) + 1)]
	return ""


func _dlg_build(pid: String) -> void:
	var p: Dictionary = w.provs[pid]
	var v := _dialog(("누구를 부를까 — " if gv.on() else "짓기 — ") + p.name, 1360 if gv.on() else 1180, _close_dialog)
	if gv.on():
		v.add_child(_lbl("시설마다 그것을 바라는 사람이 있다. 그림자는 지으면 한 걸음 가까워지는 사람, 붉은 테는 이것만 지으면 찾아올 사람.", 22, Color("#2F6F62"), Game.font_bold, 1280))
	v.add_child(_rich("빈 칸 [b]%d[/b] · 돈 [b]%s[/b]금   [color=#6B645B]짓기는 할 일을 쓰지 않는다. 한 땅에 한 번에 하나씩.[/color]" % [maxi(0, Rules.free_slots(p)), Rules.fmt(w.gold())], 24))
	court.strip(v, 1100, Advice.on_build(w, pid))
	_hline(v)
	var sv := _scroll(v, 640)
	for k in Rules.FAC_ORDER:
		_build_row(sv, pid, k)
	_hline(sv, 0.2)
	_build_row(sv, pid, "expand")
	v.add_child(_btn("그만둔다", _close_dialog, 200))
	_focus_first(v)


func _build_row(parent: Control, pid: String, kind: String) -> void:
	var p: Dictionary = w.provs[pid]
	var fd := Rules.fac(w, kind)
	var h := _hbox(parent, 16)
	var seal := _lbl(fd.get("seal", "?"), 40, Game.PAPER, Game.font_title)
	seal.add_theme_stylebox_override("normal", _flat(Game.INK, Game.INK, 0, 10, 2))
	seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(seal)
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 0)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(mid)
	var months := int(fd.get("months", 1))
	var have := Rules.count(p, kind)
	var head := "[b]%s[/b]   [color=#6B645B]%d금 · %s[/color]" % [fd.get("name", kind), Rules.build_cost(w, pid, kind), "다음 달 끝남" if months <= 1 else "%d달 걸림" % months]
	if have > 0:
		head += "   [color=#6B645B]이 땅에 %d개[/color]" % have
	mid.add_child(_rich(head, 26))
	mid.add_child(_rich("[color=#2F6F62]%s[/color]" % _build_preview(pid, kind), 22))
	mid.add_child(_lbl(fd.get("desc", ""), 20, Game.INK3, null, 700 if gv.on() else 800))
	if kind != "expand":
		gv.callers(h, pid, kind)
	var why := Orders.can_build(w, pid, kind)
	var bb := _btn("넓힌다" if kind == "expand" else "짓는다", func() -> void: _build_now(pid, kind), 150, why)
	bb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(bb)


## 짓기 시작: 그 도시로 내려가 비계가 서는 것을 보여 준다
func _build_now(pid: String, kind: String) -> void:
	var res := Orders.build(w, pid, kind)
	_do(res)
	if res.get("ok", false) and _dlg == null:
		if sel != pid:
			_select(pid)
		else:
			view.focus(pid)
		view.pop_site(pid)
		Game.sfx("drum_0", -14.0, 1.4)


## 지은 시설 하나: 효과 보기·헐기
func _dlg_facility(pid: String, idx: int) -> void:
	var p: Dictionary = w.provs[pid]
	if idx < 0 or idx >= p.builds.size():
		return
	var kind: String = p.builds[idx]
	var fd := Rules.fac(w, kind)
	var v := _dialog("%s — %s" % [fd.get("name", kind), p.name], 900, _close_dialog)
	v.add_child(_rich("[color=#2F6F62][b]%s[/b][/color]" % Rules.fac_effect(w, pid, kind), 28))
	v.add_child(_lbl(fd.get("desc", ""), 22, Game.INK2, null, 820))
	var h := _hbox(v, 14)
	h.add_child(_btn("닫기", _close_dialog, 200))
	h.add_child(_btn("헐기 (돈은 돌아오지 않는다)", func() -> void: _do(Orders.demolish(w, pid, idx))))
	_focus_first(v)


## 짓는 중인 시설: 남은 달·그만두기
func _dlg_project(pid: String) -> void:
	var p: Dictionary = w.provs[pid]
	if p.project.is_empty():
		return
	var kind: String = p.project.kind
	var fd := Rules.fac(w, kind)
	var v := _dialog("짓는 중 — %s" % fd.get("name", kind), 900, _close_dialog)
	v.add_child(_rich("%d달 뒤 끝남 → [color=#2F6F62]%s[/color]" % [int(p.project.left), _build_preview(pid, kind)], 26, 820))
	var back := int(p.project.get("cost", 0))
	if int(p.project.get("since", -1)) != w.now():
		back /= 2
	var h := _hbox(v, 14)
	h.add_child(_btn("닫기", _close_dialog, 200))
	h.add_child(_btn("그만두기 (%d금 돌려받음)" % back, func() -> void: _do(Orders.cancel_build(w, pid))))
	_focus_first(v)


func _char_row(cid: String) -> Control:
	var c: Dictionary = w.chars[cid]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(_face(cid, 64, Color(w.factions[c.faction].color) if w.factions.has(c.faction) else Game.INK, 2))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	var h := _hbox(v, 10)
	var nm: String = c.name
	if c.title != "":
		nm += " [color=#6B645B](%s)[/color]" % c.title
	if w.is_lord(cid):
		nm = "[color=#B3261E]王[/color] " + nm
	var r := _rich("[b]%s[/b]" % nm, 24)
	h.add_child(r)
	if c.faction == w.player and c.acted:
		h.add_child(_lbl("움직임 끝", 18, Game.INK4))
	var sk: String = w.scen.skills.get(c.skill, {}).get("name", "") if c.skill != "" else ""
	var line := "무%d 지%d 정%d 매%d" % [int(c["str"]), int(c["int"]), int(c.pol), int(c.cha)]
	var loy := int(c.loyalty)
	var t := "[color=#6B645B]%s[/color]  충성 [color=%s]%d[/color]" % [line, _col_hex(_loy_col(loy)), loy]
	v.add_child(_rich(t, 20))
	if sk != "":
		h.add_child(_lbl(sk, 20, Color("#2F6F62"), Game.font_bold))
		row.tooltip_text = w.scen.skills[c.skill].desc
		row.mouse_filter = Control.MOUSE_FILTER_PASS
	return row


func _ready_chars_at(pid: String) -> Array:
	var out := []
	for cid in w.chars_at(pid, w.player):
		if not w.chars[cid].acted:
			out.append(cid)
	return out


func _ready_chars() -> Array:
	var out := []
	for cid in w.chars_of(w.player):
		if not w.chars[cid].acted:
			out.append(cid)
	return out


func _side_orders_mine(pid: String) -> void:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 8)
	side.add_child(g)
	var bw := (SIDE_W - 62) / 2.0
	var none := "이번 달 할 일을 다 썼다" if w.orders_left <= 0 else ""
	const ONE := "할 일 하나"
	var targets := _attack_targets(pid)
	var why_a := none
	if why_a == "" and targets.is_empty():
		why_a = "칠 수 있는 이웃 땅이 없다"
	if why_a == "" and _ready_chars_at(pid).is_empty():
		why_a = "이 땅에 움직일 장수가 없다"
	g.add_child(_order_btn("출병", func() -> void: _start_pick("attack", pid), bw, why_a, ONE))
	var mt := _move_targets(pid)
	var dash := mt.any(func(x): return not Raids.rush(w, x).is_empty())       # 낌새가 뜬 땅으로 가는 첫 군사는 할 일을 쓰지 않는다
	var why_m := none if not dash else ""
	if why_m == "" and mt.is_empty():
		why_m = "이어진 우리 땅이 없다"
	g.add_child(_order_btn("이동", func() -> void: _start_pick("move", pid), bw, why_m, ONE if not dash else "막으러 가면 할 일을 쓰지 않음"))
	var why_s := none
	if why_s == "" and _ready_chars().filter(func(x): return not w.is_lord(x)).is_empty():
		why_s = "움직일 장수가 없다"
	if gv.on():
		var told := Guests.heard(w, pid).size()
		g.add_child(_order_btn("뵙기 · 잔치", func() -> void: gv.dlg_rumors(pid), bw, "", "%s · 소문 %d명" % [ONE, told]))
	else:
		g.add_child(_order_btn("인재 찾기", func() -> void: _dlg_search(pid), bw, why_s, ONE))
	var why_r := none
	var who := Orders.recruitable(w).size()
	if why_r == "" and who == 0:
		why_r = "등용할 사람이 없다(재야를 찾거나 포로를 잡아야)"
	g.add_child(_order_btn("등용", func() -> void: _dlg_recruit(), bw, why_r, "%s · %d명" % [ONE, who], "" if none != "" else "등용할 사람이 없다"))
	g.add_child(_order_btn("계략", func() -> void: _dlg_scheme(pid), bw, none, ONE))
	g.add_child(_order_btn("상 주기", func() -> void: _dlg_reward(), bw, "", "할 일을 쓰지 않음"))
	g.add_child(_order_btn("곡식 사고팔기", func() -> void: _dlg_trade(), bw, "", "할 일을 쓰지 않음"))
	var n := Rules.draft_amount(w, pid)
	var db := _order_btn("징병 +%s" % Rules.fmt(n), func() -> void: _do(Orders.draft(w, pid)), bw, Orders.can_draft(w, pid),
		"할 일 1 · 돈 −%d · 민심 −%d" % [Rules.draft_price(n), int(Rules.DRAFT_SUPPORT)])
	if not db.disabled:
		db.tooltip_text = "병사 +%s명(새 병사는 훈련 %d) · 돈 −%d · 민심 −%d · 할 일 하나\n한 땅에서 한 달에 한 번, 민심이 %d은 되어야 한다." % [Rules.fmt(n), int(Rules.RECRUIT_TRAIN), Rules.draft_price(n), int(Rules.DRAFT_SUPPORT), int(Orders.DRAFT_HEART)]
	g.add_child(db)
	if float(w.provs[pid].support) < Rules.RELIEF_TOP:
		var rb := _order_btn("곡식 풀기", func() -> void: _do(Orders.relief(w, pid)), bw, Orders.can_relief(w, pid),
			"할 일 1 · 곡식 −%s · 민심 +%d" % [Rules.fmt(Rules.relief_cost(w, pid)), int(Rules.RELIEF_GAIN)])
		if not rb.disabled:
			rb.tooltip_text = "창고를 열어 백성을 먹인다. 민심이 오르면 돈 · 곡식 · 병사가 더 들어온다.\n맡긴 땅은 민심이 %d 아래로 떨어지면 태수가 스스로 한다(곡식이 넉넉할 때)." % int(Rules.RELIEF_AUTO)
		g.add_child(rb)


func _side_orders_enemy(pid: String) -> void:
	var froms := []
	for q in w.neighbors(pid):
		if w.is_mine(q) and Orders.can_attack(w, q, pid) == "" and not _ready_chars_at(q).is_empty():
			froms.append(q)
	var why := ""
	if w.orders_left <= 0:
		why = "이번 달 할 일을 다 썼다"
	elif froms.is_empty():
		why = "이 땅에 닿은 우리 땅(움직일 장수와 병사가 있는 곳)이 없다"
	var go := func() -> void:
		if froms.size() == 1:
			_dlg_attack(froms[0], pid)
		else:
			_start_pick("attack_from", pid)
	side.add_child(_order_btn("이 땅을 친다", go, 0.0, why, "할 일 하나", "우리 땅에서 닿지 않거나 움직일 장수가 없다" if w.orders_left > 0 else ""))
	if Hegemon.on(w):
		heg.land_raid(side, pid)
	side.add_child(_order_btn("계략을 쓴다", func() -> void: _dlg_scheme(pid), 0.0, "이번 달 할 일을 다 썼다" if w.orders_left <= 0 else "", "할 일 하나"))


func _attack_targets(from: String) -> Array:
	var out := []
	for q in w.neighbors(from):
		if Orders.can_attack(w, from, q) == "":
			out.append(q)
	return out


func _move_targets(from: String) -> Array:
	var out := []
	for q in w.neighbors(from):
		if w.is_mine(q):
			out.append(q)
	# 장수만이면 먼 땅까지 한 번에(가는 데 한 달에서 석 달 — orders.gd의 travel)
	if not w.old and not _ready_chars_at(from).is_empty():
		for q in w.provs_of(w.player):
			if not q in out and Orders.trip_months(w, from, q) > 0:
				out.append(q)
	return out


# ---------- 땅 고르기 ----------
func _select(pid: String) -> void:
	sel = pid
	refresh()
	if pid == "":
		view.overview()
	else:
		view.focus(pid)


## 가까이 본 도시의 터를 눌렀을 때: 빈 터 → 짓기, 짓는 중 → 그만두기, 지은 것 → 보기
func _on_lot(pid: String, idx: int) -> void:
	if _dlg != null or not w.is_mine(pid):
		return
	var p: Dictionary = w.provs[pid]
	if idx < p.builds.size():
		_dlg_facility(pid, idx)
	elif not p.project.is_empty() and p.project.kind != "expand" and idx == p.builds.size():
		_dlg_project(pid)
	else:
		_dlg_build(pid)


## 오른쪽 단추: 고르기를 그만두거나 도시에서 물러난다
func _back() -> void:
	if _dlg != null:
		return
	if pick_mode != "":
		_cancel_pick()
	elif sel != "":
		_select("")
	else:
		view.overview()


func _start_pick(mode: String, pid: String) -> void:
	pick_mode = mode
	pick_from = pid
	match mode:
		"attack":
			view.targets = _attack_targets(pid)
			_hint("칠 땅을 고르세요 — %s에서 출병 (%s)" % [w.pname(pid), Game.pick_keys()])
		"attack_from":
			var froms := []
			for q in w.neighbors(pid):
				if w.is_mine(q) and Orders.can_attack(w, q, pid) == "":
					froms.append(q)
			view.targets = froms
			_hint("어느 땅에서 군사를 낼까요 — %s 치기 (%s)" % [w.pname(pid), Game.pick_keys()])
		"move":
			view.targets = _move_targets(pid)
			_hint("옮겨 갈 우리 땅을 고르세요 — %s에서 (%s)" % [w.pname(pid), Game.pick_keys()])
		"raid":
			view.targets = heg.raid_spots()
			view.ghost = heg.raid_ghost
			_hint("팽월이 칠 초나라 땅을 고르세요 — 화살은 그때 패왕이 갈 길 (%s)" % Game.pick_keys())
	# 키보드·패드: 고를 수 있는 첫 땅을 가리키고, 버튼에서 초점을 뺀다(Enter·A가 땅 고르기로 가게)
	pick_cursor = view.targets[0] if not view.targets.is_empty() else ""
	view.hover = pick_cursor
	view.frame(view.targets + ([pid] if pid != "" else [w.chu_army.at]))
	get_viewport().gui_release_focus()
	view.queue_redraw()


## 키보드 Q·E / 패드 LB·RB: 땅을 지도 왼쪽→오른쪽 차례로 고른다(고르기 모드면 고를 수 있는 땅만)
func _cycle(dir: int) -> void:
	var ids: Array = view.targets.duplicate() if pick_mode != "" else w.provs.keys()
	if ids.is_empty():
		return
	ids.sort_custom(func(a, b): return view.prov_px(a).x < view.prov_px(b).x)
	var cur := pick_cursor if pick_mode != "" else sel
	var k := ids.find(cur)
	k = (k + dir + ids.size()) % ids.size() if k >= 0 else (0 if dir > 0 else ids.size() - 1)
	var pid: String = ids[k]
	Game.sfx("swing_0", -18.0, 1.6)
	if pick_mode != "":
		pick_cursor = pid
		view.hover = pid
		view.queue_redraw()
	else:
		_select(pid)
		_focus_first.call_deferred(side)


func _cancel_pick() -> void:
	pick_mode = ""
	pick_cursor = ""
	view.hover = ""
	view.targets = []
	view.ghost = Callable()
	_hint("")
	if sel != "":
		view.focus(sel)
	else:
		view.overview()
	view.queue_redraw()


func _hint(t: String) -> void:
	hint_bar.text = t
	hint_bar.visible = t != ""


func _on_province(pid: String) -> void:
	if _dlg != null:
		return
	if pick_mode != "":
		var mode := pick_mode
		var from := pick_from
		if not (pid in view.targets):
			_cancel_pick()
			_select(pid)
			return
		_cancel_pick()
		match mode:
			"attack":
				_dlg_attack(from, pid)
			"attack_from":
				_dlg_attack(pid, from)
			"move":
				_dlg_move(from, pid)
			"raid":
				heg.raid(pid)
		return
	_select(pid)


func _unhandled_input(event: InputEvent) -> void:
	if _dlg == null and pick_mode != "" and (event is InputEventKey or event is InputEventJoypadButton):
		var step := int(event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down")) - int(event.is_action_pressed("ui_left") or event.is_action_pressed("ui_up"))
		if step != 0:
			_cycle(step)
			get_viewport().set_input_as_handled()
			return
	if _dlg == null and (event.is_action_pressed("map_prev") or event.is_action_pressed("map_next")):
		_cycle(1 if event.is_action_pressed("map_next") else -1)
		get_viewport().set_input_as_handled()
		return
	if _dlg == null and phase == "orders" and event.is_action_pressed("map_wide"):
		if sel != "" and pick_mode == "":
			_select("")
		if view.flip_wide():
			Game.sfx("ui_ok", -8.0)
		get_viewport().set_input_as_handled()
		return
	if _dlg == null and pick_mode != "" and pick_cursor != "" and (event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_ok")):
		_on_province(pick_cursor)
		get_viewport().set_input_as_handled()
		return
	if _dlg == null and pick_mode == "" and event.is_action_pressed("map_end") and phase == "orders" and w.ended == "":
		_end_month()
		get_viewport().set_input_as_handled()
		return
	if _dlg == null and pick_mode == "" and get_viewport().gui_get_focus_owner() == null and (event is InputEventKey or event is InputEventJoypadButton):
		# 키보드·패드: 어디에도 초점이 없으면 화살표가 오른쪽 칸의 첫 단추를 잡는다
		for a in ["ui_down", "ui_up", "ui_left", "ui_right"]:
			if event.is_action_pressed(a):
				_focus_first(side)
				get_viewport().set_input_as_handled()
				return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		if pick_mode != "":
			_cancel_pick()
		elif _dlg != null:
			if _dlg.has_meta("cancel"):
				(_dlg.get_meta("cancel") as Callable).call()
		elif sel != "":
			_select("")
		elif not (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B):
			_menu()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_back()


# ---------- 창 ----------
func _dialog(title: String, wd: float = 1040.0, cancel: Callable = Callable()) -> VBoxContainer:
	_close_dialog()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	dlg_layer.add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.12, 0.09, 0.06, 0.42)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(wd, 0)
	cc.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	pc.add_child(v)
	if title != "":
		v.add_child(_lbl(title, 56, Game.INK, Game.font_brush))
	if cancel.is_valid():
		root.set_meta("cancel", cancel)
	_dlg = root
	return v


func _close_dialog() -> void:
	if _dlg != null:
		_dlg.queue_free()
		_dlg = null
		_say_q.clear()
		_say_now = []
		_after_voice = Callable()
		Game.voice_stop()
		_guide()        # 길잡이가 시킨 창을 열어 보았으면 바로 다음 말로


func _focus_first(v: Control) -> void:
	for c in v.find_children("*", "Button", true, false):
		if not (c as Button).disabled and (c as Button).focus_mode != Control.FOCUS_NONE and not _dying(c, v):
			(c as Button).call_deferred("grab_focus")
			return


## 칸을 새로 그리느라 곧 지워질 것인가(그런 단추에 초점을 주면 초점이 사라진다)
func _dying(c: Node, top: Node) -> bool:
	while c != null and c != top:
		if c.is_queued_for_deletion():
			return true
		c = c.get_parent()
	return false


## 명령 하나를 한 뒤: 결과 알림, 사건, 다시 그리기
func _do(res: Dictionary, toast: bool = true, who: String = "") -> void:
	if not res.get("ok", false):
		_toast(res.get("msg", "할 수 없다"), true)
		refresh()
		return
	if toast and res.get("msg", "") != "":
		_toast(res.msg)
	_close_dialog()
	_pump()
	if who != "" and _dlg == null:
		_ack(who)


var _toast_node: Control = null


func _toast(text: String, bad: bool = false) -> void:
	if _toast_node != null:
		_toast_node.queue_free()
	var l := _lbl(text, 28, Game.PAPER, Game.font_bold)
	l.add_theme_stylebox_override("normal", _flat(Color(Game.HAN if bad else Game.INK, 0.92), Game.INK, 0, 22, 10))
	l.position = Vector2(24, TOP_H + 70)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	_toast_node = l
	var tw := l.create_tween()
	tw.tween_interval(2.2)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)


## 창을 띄우지 않는 작은 소식(노리는 적 · 약탈 · 첩자 · 패왕의 걸음 …): 왼쪽 위에 잠깐 떴다 사라진다. 소식 창에 이미 실렸으면 띄우지 않는다
var _note_node: Control = null
func _small_news() -> void:
	var from := maxi(_chron_mark, _small_mark)
	_small_mark = w.chronicle.size()
	if quiet or _dlg != null or w.ended != "":
		return
	var ls := []
	for i in range(clampi(from, 0, w.chronicle.size()), w.chronicle.size()):
		if w.chronicle[i].get("kind", "") in ["omen", "luck"]:
			ls.append(w.chronicle[i])
	if ls.is_empty():
		return
	ls.sort_custom(func(a, b): return a.kind == "omen" and b.kind != "omen")          # 조심할 것부터
	if is_instance_valid(_note_node):
		_note_node.queue_free()
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _flat(Color(Game.PAPER, 0.96), Game.INK, 2, 16, 10))
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(v)
	for e in ls.slice(0, 3):
		v.add_child(_lbl("· " + String(e.text), 23, Color(KIND_COL[e.kind]), Game.font_bold, 0.0 if String(e.text).length() < 44 else 900.0))
	if ls.size() > 3:
		v.add_child(_lbl("그 밖에 %d가지는 연대기에" % (ls.size() - 3), 19, Game.INK3))
	add_child(pc)
	move_child(pc, dlg_layer.get_index())
	pc.position = Vector2(24, TOP_H + 18)
	_note_node = pc
	pc.modulate.a = 0.0
	var tw := pc.create_tween()
	tw.tween_property(pc, "modulate:a", 1.0, 0.2)
	tw.tween_interval(3.6 + 1.4 * mini(3, ls.size()))
	tw.tween_property(pc, "modulate:a", 0.0, 0.7)
	tw.tween_callback(pc.queue_free)


## 맡겨서 지켜 낸 싸움: 잡은 사람도 전공도 없으면 창 대신 쪽지로(장수의 얼굴과 남은 군사). 쪽지로 알렸으면 true
func _held(r: Dictionary) -> bool:
	if quiet or r.get("win", true) or r.get("att_faction", "") == w.player or not r.get("captured", []).is_empty() or not r.get("killed", []).is_empty() \
			or String(r.get("feat_text", "")) != "" or String(r.get("bout", "")) != "" or r.get("att_leader", "") == "xiangyu":
		return false
	var by := String(r.get("def_leader", ""))
	if by == "" or not w.chars.has(by) or not w.active(by):
		by = w.lord(w.player)
	Game.sfx("drum_1", -8.0)
	gv._tell(by, "%s 지켜 냈다." % World.eul(w.pname(r.to)), "우리 %s → %s · %s군 %s → %s" % [Rules.fmt(int(r.def_start)), Rules.fmt(int(r.def_left)), w.fname(r.att_faction),
		Rules.fmt(int(r.att_start)), Rules.fmt(int(r.att_left))], 5.0)
	return true


## 그 싸움에서 적힌 줄은 창이나 쪽지로 이미 보았다
func _defend(i: int, result := {}) -> Dictionary:
	var a: Dictionary = w.incoming[i]
	var n := w.chronicle.size()
	var r := Turn.defend(w, i, result)
	for k in range(maxi(0, n - 40), w.chronicle.size()):
		var e: Dictionary = w.chronicle[k]
		if k >= n or (int(e.t) == w.now() and e.kind == "warn" and String(e.text).ends_with("!") and String(e.text).contains(w.pname(a.to))):
			_known[k] = true
	return r


func _show_banner() -> void:
	banner.text = w.date_text()
	# 다 지은 도시를 들르는 중이면 도시를 가리지 않게 위쪽에
	banner.offset_top = 96.0 if view.touring() else 380.0
	var tw := banner.create_tween()
	banner.modulate.a = 0.0
	tw.tween_property(banner, "modulate:a", 1.0, 0.35)
	tw.tween_interval(0.9)
	tw.tween_property(banner, "modulate:a", 0.0, 0.7)


# ---------- 흐름: 소식 한 장 → 새 동료 → 고를 사건 → 쳐들어온 싸움 → 새 달 ----------
func _pump() -> void:
	refresh()
	gv.hush()
	# 알림 사건과 지난달 일은 '이번 달 소식' 한 장에 모아 한 번에 치운다
	if _news_due() and not gv.folds():
		_dlg_news()
		return
	if phase == "orders" and w.ended == "" and not w.guests.here.is_empty():
		gv.dlg_guest()
		return
	if not w.joined.is_empty() and w.ended == "":
		_dlg_join()
		return
	if not w.queue.is_empty():
		var q: Dictionary = w.queue[0]
		if w.ended == "" or not q.choose:
			_dlg_event(q)
			return
		w.queue.clear()
	if w.ended != "":
		if w.ended == "victory" and w.scen.has("epilogue") and not quiet and not w.flags.get("epilogue", false):
			w.flags["epilogue"] = true
			epilogue.emit(String(w.scen.epilogue))
			return
		_dlg_end()
		return
	if phase == "orders" and acts.turn():
		return
	if phase == "orders":
		realm.card()
	gv.tell_hushed()
	if phase == "defend":
		if not w.incoming.is_empty():
			if _govern_defend():
				return
			_dlg_defend(0)
			return
		phase = "orders"
		Turn.finish_month(w)
		if w.ended == "":
			Album.sync(w)
			w.save_month()
		_month_fx()
		_show_banner()
		_news_month = true
		# 다음 창(소식·새 동료·사건·끝)이 있으면 지도 위 쪽지를 잠깐 먼저 보여 준다
		if not quiet and (w.ended != "" or not w.joined.is_empty() or not w.queue.is_empty() or not w.guests.here.is_empty() or _news_due()):
			refresh()
			_after_fx(maxf(1.6, view.tour_time() + 0.25))
		else:
			_pump()
	elif _meet_after != "" and _dlg == null:
		var mid := _meet_after
		_meet_after = ""
		_dlg_meet(mid)
	elif _reward_after and _dlg == null:
		_reward_after = false
		_dlg_reward()
	else:
		_small_news()
		if _tale_told != w.now() and not w.tale.is_empty():
			_tale_told = w.now()
			gv.tale_hint()
		else:
			_camp_talk()


## 직접 싸울 사람이 닿지 못하는 땅은 고를 것이 「맡긴다」뿐이다: 창을 띄우지 않고 태수가 맡아 싸운다.
## 지켜 냈으면 이번 달 소식에 한 줄로, 빼앗겼으면 결과 창으로 알린다(패왕이 몸소 온 싸움은 늘 묻는다). 맡아 싸웠으면 true
const ASK_HOLD := 0.7
func _govern_defend() -> bool:
	var a: Dictionary = w.incoming[0]
	if quiet or a.get("chu_army", false) or _heroes_all().any(func(x): return Special.can_reach(w, a, x)):
		return false
	var o := 1.0 - BattleCalc.odds(w, a)
	# 맡기면 위태로운 싸움은, 그 성에 싸울 줄 아는 장수가 있으면 묻는다
	if o < ASK_HOLD and not _defenders(a).is_empty():
		return false
	var r := _defend(0)
	if r.is_empty() or not r.get("win", false):
		if not r.is_empty():
			_held(r)
		_pump()
		return true
	view.targets = []
	r["note"] = "직접 싸울 사람이 곁에 없어 태수가 맡아 막았다(지켜 낼 가능성은 약 %s였다)." % _pct(o)
	_dlg_battle_report(r)
	return true


# ---------- 막사의 말 ----------
var _talk: CampTalk = null


## 달이 바뀌고 창이 다 닫힌 한가한 때, 아래 띠에서 두 사람이 몇 마디를 주고받는다(talks.gd). 하던 일을 막지 않고, 창이 열리면 물러난다.
func _camp_talk(id: String = "") -> void:
	if (quiet and id == "") or _dlg != null or pick_mode != "" or phase != "orders" or w.ended != "" or is_instance_valid(_talk) or is_instance_valid(_guide_node):
		return
	var t := Talks.pick(w) if id == "" else Talks.find(id)
	if t.is_empty():
		return
	Talks.begin(w)
	var c := CampTalk.new()
	c.who = t.who
	c.names = [w.cname(t.who[0]), w.cname(t.who[1])]
	c.say = t.say
	var at: String = w.chars[t.who[1] if w.is_lord(t.who[0]) else t.who[0]].at
	c.place = "편지" if w.chars[t.who[0]].at != w.chars[t.who[1]].at else ("%s의 막사" % w.pname(at) if w.provs.has(at) else "막사")
	c.on_end = func() -> String: return Talks.finish(w, t)
	c.over.connect(func(whole: bool) -> void:
		if not whole and not w.flags.has("talk:" + String(t.id)):
			Talks.cut(w))
	c.anchor_top = 1.0
	c.anchor_right = 1.0
	c.anchor_bottom = 1.0
	c.offset_top = -CHRON_H
	c.offset_right = -SIDE_W
	add_child(c)
	move_child(c, dlg_layer.get_index())
	_talk = c


## 달이 바뀐 직후: secs초 동안 지도 위 쪽지·도장을 보여 주고(누르면 바로 넘어감) 다음 창으로
func _after_fx(secs: float) -> void:
	_close_dialog()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	dlg_layer.add_child(root)
	_dlg = root
	var go := func() -> void:
		if _dlg == root:
			view.stop_tour()
			_close_dialog()
			_pump()
	root.set_meta("cancel", go)
	root.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			go.call())
	get_tree().create_timer(secs).timeout.connect(go)


## 소식 한 장을 띄울까: 알림 사건이 있거나, 새 달이 막 시작됐고 알릴 만한 일이 있으면
func _news_due() -> bool:
	for q in w.queue:
		if not q.choose:
			return true
	if not _news_month:
		return false
	for i in range(clampi(_chron_mark, 0, w.chronicle.size()), w.chronicle.size()):
		var e: Dictionary = w.chronicle[i]
		if not _known.has(i) and e.get("kind", "") in BIG_NEWS:
			if _why:
				print("[소식 까닭] %s · %s · %s" % [w.date_text(), e.kind, e.text])          # --why: 무엇이 소식 창을 여는가
			return true
	_news_month = false
	return false


## 달을 넘긴 뒤 쌓인 연대기(사건 제목·고른 것은 빼고)
func _news_lines() -> Array:
	var out := []
	for i in range(clampi(_chron_mark, 0, w.chronicle.size()), w.chronicle.size()):
		var e: Dictionary = w.chronicle[i]
		var k: String = e.get("kind", "")
		if k == "choice" or (k == "event" and String(e.text).begins_with("「")):
			continue
		out.append(e)
	return out


## 지난달 살림 한 줄(w.report)
func _report_text() -> String:
	var r: Dictionary = w.report
	if r.is_empty():
		return ""
	var gold := 0
	var grain := 0
	var troops := 0
	for pid in r.get("gold", {}):
		gold += int(r.gold[pid])
	for pid in r.get("grain", {}):
		grain += int(r.grain[pid])
	for pid in r.get("troops", {}):
		troops += int(r.troops[pid])
	var t := "[b]지난달 살림[/b]   돈 [color=#9A6B12][b]+%s[/b][/color] · 곡식 [color=#2F6F62][b]+%s[/b][/color] [color=#6B645B](병사가 −%s 먹음%s)[/color]" % [Rules.fmt(gold), Rules.fmt(grain), Rules.fmt(int(r.get("use", 0)) - int(r.get("pay", 0))), " · 사람들의 녹 −%s" % Rules.fmt(int(r.pay)) if int(r.get("pay", 0)) > 0 else ""]
	if troops > 0:
		t += " · 병사 [color=#B3261E][b]+%s[/b][/color]" % Rules.fmt(troops)
	var came := {}
	for x in r.get("rear", []):
		if int(x[2]) > 0 and w.provs.has(x[1]):
			came[x[1]] = int(came.get(x[1], 0)) + int(x[2])
	if not came.is_empty():
		t += "\n후방에서 앞줄로  " + " · ".join(PackedStringArray(came.keys().map(func(q): return "%s [b]+%s[/b]" % [w.pname(q), Rules.fmt(int(came[q]))])))
	if r.get("harvest", false):
		t += "\n[color=#2F6F62]가을걷이 — 논밭에서 석 달 치를 더 거두었다.[/color]"
	if r.get("starve", false):
		t += "\n[color=#B3261E]곡식이 떨어져 병사들이 굶었다! 논밭을 늘려라.[/color]"
	return t


## 이번 달 소식: 지난달 살림 · 알림 사건(글 전체) · 그동안의 일. '알겠다' 한 번으로 모두 치운다.
func _dlg_news() -> void:
	var infos := w.queue.filter(func(q): return not q.choose)
	var month_start := _news_month
	var lines := _news_lines() if month_start else []
	_news_month = false
	var v := _dialog("", 1180)
	var row := _hbox(v, 26)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lv)
	# 알려 주는 사람: 소하(없으면 유방). 알림 사건이 있으면 그 사람이 말한다.
	var says := []
	for q in infos:
		for c in _cast_of(Events.find(w, q.id)):
			says.append(c)
	var who := "xiaohe" if w.chars.has("xiaohe") and w.chars.xiaohe.status == "active" and w.chars.xiaohe.faction == w.player else w.lord(w.player)
	var opener := _news_opener(lines)
	# 초 쪽에서 들려온 한마디(헛걸음한 항우, 말리는 범증)
	var word: Array = w.chu_army.get("word", []) if month_start and Hegemon.on(w) else []
	if word.size() == 2 and Game.voice_text(word[0], word[1]) != "":
		says.append(word)
	else:
		word = []
	if month_start and who == "xiaohe" and says.is_empty():
		says.append([who, opener])
	var face: String = says[0][0] if not says.is_empty() else who
	var bust_box := VBoxContainer.new()
	bust_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(bust_box)
	bust_box.add_child(_bust_named(face, 320, 416))
	var head := _hbox(lv, 18)
	head.add_child(_lbl("이번 달 소식" if month_start else "소식", 54, Game.INK, Game.font_brush))
	var dl := _lbl(w.date_text(), 24, Game.INK3)
	dl.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(dl)
	_hline(lv)
	var sv := _scroll(lv, 610)
	if says.size() == 1 and says[0][0] == who and infos.is_empty():
		_quote(sv, who, opener, 26, 800)
	if not word.is_empty():
		_quote(sv, word[0], word[1], 26, 800)
	if month_start and _report_text() != "":
		sv.add_child(_rich(_report_text(), 24, 800))
	for q in infos:
		var e := Events.find(w, q.id)
		if e.is_empty():
			continue
		_gap(sv, 4)
		sv.add_child(_lbl(e.title, 42, Game.INK, Game.font_brush))
		sv.add_child(_lbl(Events.text(w, e), 25, Game.INK, null, 800))
		for c in _cast_of(e):
			_quote(sv, c[0], c[1], 26, 800)
	var shut_news := func() -> void:
		for q in infos:
			Events.ack(w, q.id)
		w.chu_army.erase("word")
		_chron_mark = w.chronicle.size()
		_close_dialog()
		_pump()
	if month_start:
		for m in w.meets:
			if int(m.get("since", 0)) == w.now():
				_meet_card(sv, m, shut_news)
		lines = lines.filter(func(e): return e.get("kind", "") != "meet")
	if not lines.is_empty():
		_gap(sv, 4)
		_hline(sv, 0.2)
		for e in lines:
			var col: String = KIND_COL.get(e.get("kind", ""), "#3A3632")
			var tr: String = _betrayer(e)
			if tr != "":
				# 배신한 사람은 얼굴과 마지막 말을 함께
				var bh := _hbox(sv, 14)
				bh.add_child(_face(tr, 92, Color(Game.BLOOD), 3))
				var bv := VBoxContainer.new()
				bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				bh.add_child(bv)
				bv.add_child(_rich("[b][color=%s]%s[/color][/b]" % [col, _esc(e.text)], 22, 680))
				var bt := Game.voice_text(tr, "betray")
				if bt != "":
					bv.add_child(_lbl("“%s”" % bt, 24, Game.INK, null, 680))
					says.append([tr, "betray"])
				continue
			sv.add_child(_rich("[color=%s]· %s[/color]" % [col, _esc(e.text)], 22, 800))
	var ok := _btn("알겠다", shut_news, 260)
	# 떠날 마음을 품은 사람이 있으면 소식을 닫으면서 바로 상 주기로
	var shaky := w.chars_of(w.player).filter(func(x): return not w.is_lord(x) and (Turn.betray_chance(w.chars[x]) > 0.0 or int(w.chars[x].loyalty) < 45) and Orders.can_reward(w, x) == "")
	if shaky.is_empty():
		lv.add_child(ok)
	else:
		var nm := "·".join(PackedStringArray(shaky.slice(0, 2).map(func(x): return w.cname(x))))
		var foot := _hbox(lv, 12)
		foot.add_child(ok)
		foot.add_child(_btn("알겠다 — %s%s에게 상 주기" % [nm, " 등 %d명" % shaky.size() if shaky.size() > 2 else ""], func() -> void:
			_reward_after = true
			shut_news.call(), 460))
	ok.call_deferred("grab_focus")
	Game.sfx("gong", -14.0)
	_say_all(says)


## 소식을 닫고 밀린 창(새 동료·사건)까지 치운 뒤 상 주기를 연다
var _reward_after := false
## 소식에서 '만나러 간다'를 누른 기연
var _meet_after := ""
var _tale_told := 0             # 사연을 알린 달


## 소하가 어떤 말로 시작할까(지난달 일에 따라)
func _news_opener(lines: Array) -> String:
	for e in lines:
		if String(e.text).begins_with("고향을 그리는"):
			return "ev_homesick"
	for e in lines:
		if e.get("kind", "") in ["warn", "betray", "lose"]:
			return "news_bad"
	if w.report.get("harvest", false):
		return "news_harvest"
	return "news"


## 연대기 한 줄이 배신이면 그 사람
func _betrayer(e: Dictionary) -> String:
	if e.get("kind", "") != "betray":
		return ""
	for cid in w.chars:
		if String(e.text).begins_with(w.cname(cid)):
			return cid
	return ""


## 달이 바뀐 뒤: 우리 땅마다 쪽지(들어온 돈·곡식·병사, 완공, 객사 손님)를 띄우고, 다 지은 칸에 도장을 찍는다
func _month_fx() -> void:
	var r: Dictionary = w.report
	if r.is_empty():
		return
	var done: Array = r.get("done", [])
	var visits: Array = r.get("visits", [])
	var stops := []
	for dn in done:
		if w.is_mine(dn[0]) and not stops.any(func(s): return s[0] == dn[0]) and stops.size() < 2:
			stops.append([dn[0], 1.5])
	if not stops.is_empty() and not quiet:
		view.tour(stops)
	var i := 0
	var many := w.provs_of(w.player).size() > 7
	for pid in w.provs_of(w.player):
		if w.provs[pid].offmap:
			continue
		# 땅이 많으면 후방은 다 지은 곳과 손님이 온 곳만 쪽지를 띄운다
		if many and not Rules.is_front(w, pid) and pid != Rules.rally(w) and not done.any(func(x): return x[0] == pid) and not visits.any(func(x): return x[1] == pid):
			continue
		var lines := []
		var g := int(r.get("gold", {}).get(pid, 0))
		var gr := int(r.get("grain", {}).get(pid, 0))
		var tr := int(r.get("troops", {}).get(pid, 0))
		if g > 0:
			lines.append(["돈 +%s" % Rules.fmt(g), Color("#9A6B12")])
		if gr > 0:
			lines.append(["곡식 +%s" % Rules.fmt(gr), Color("#2F6F62")])
		if tr > 0:
			lines.append(["병사 +%s" % Rules.fmt(tr), Game.HAN])
		for dn in done:
			if dn[0] != pid:
				continue
			var kind: String = dn[1]
			var fd := Rules.fac(w, kind)
			lines.append(["%s %s" % [fd.get("seal", "工"), "땅을 넓혔다" if kind == "expand" else fd.get("name", "") + " 완공"], Game.INK])
			var idx: int = int(w.provs[pid].slots) - 1 if kind == "expand" else (w.provs[pid].builds as Array).rfind(kind)
			if idx >= 0:
				view.stamp(pid, fd.get("seal", "工"), idx, 0.4 + 0.15 * i)
		# 다 지어서 도시 크기가 한 단계 올랐으면 알린다
		var gone := done.filter(func(x): return x[0] == pid and x[1] != "expand")
		if not gone.is_empty():
			var was: Dictionary = w.provs[pid].duplicate()
			var left: Array = (w.provs[pid].builds as Array).duplicate()
			for x in gone:
				left.erase(x[1])
			was["builds"] = left
			if CityModel.grade(w.provs[pid]) > CityModel.grade(was):
				lines.append(["%s 되었다" % World.i_ga(CityModel.grade_name(w.provs[pid])), Game.HAN])
		for vs in visits:
			if vs[1] == pid and w.chars.has(vs[0]):
				lines.append(["館 손님: %s" % w.cname(vs[0]), Game.INK])
		if not lines.is_empty():
			view.note(pid, lines, 0.15 * i)
			i += 1
	if not done.is_empty():
		Game.sfx("drum_1", -10.0)


## 새 동료: 이름·소개·능력·특기·쓸모를 크게. 한꺼번에 여럿이면 한 장에.
func _dlg_join() -> void:
	var ids: Array = w.joined.duplicate()
	_got_new = true
	var v := _dialog("", 1140)
	if ids.size() == 1:
		_join_block(v, ids[0], true)
	else:
		v.add_child(_lbl("새 동료 %d명" % ids.size(), 54, Game.INK, Game.font_brush))
		var sv := _scroll(v, 660 if not _news_due() else 560)
		for cid in ids:
			_join_block(sv, cid, false)
			_hline(sv, 0.2)
	gv._folded(v, 1080)
	var rc := _roster_count()
	var row := _hbox(v, 16)
	var cl := _rich("인재 명부  모인 사람 [b][color=#B3261E]%d[/color][/b] / %d" % [rc[0], rc[1]], 24)
	cl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(cl)
	var ok := _btn("반갑다", func() -> void:
		gv.unfold()
		w.joined.clear()
		_close_dialog()
		_pump(), 260)
	row.add_child(ok)
	ok.call_deferred("grab_focus")
	Game.sfx("gong", -9.0)
	var says := []
	for cid in ids:
		if cid != _just_said and Game.voice_text(cid, _sig(cid)) != "":
			says.append([cid, _sig(cid)])
	_just_said = ""
	_say_all(says.slice(0, 3), 0.7)


## 방금 다른 창에서 합류 말을 한 사람(두 번 말하지 않게)
var _just_said := ""


## 그 사람을 대표하는 한마디
func _sig(cid: String) -> String:
	# 처음부터 그 임금의 사람이면 「이 손을 빌려 주마」 같은 합류 말이 아니라 제 말을
	for k in (Lords.OWN_WORDS.get(cid, ["hello", "skill", "enter", "join"]) if Lords.own(w, cid) else ["join2", "join", "hello", "enter"]):
		if Game.voice_text(cid, k) != "":
			return k
	return ""


func _join_block(parent: Control, cid: String, big: bool, found: bool = false) -> void:
	if not w.chars.has(cid):
		return
	var c: Dictionary = w.chars[cid]
	var h := _hbox(parent, 30)
	var tw := 640.0 if big else 800.0
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 8)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if big:
		h.add_child(tv)
		h.add_child(_bust(cid, 420, 546))
	else:
		h.add_child(_bust(cid, 230, 299))
		h.add_child(tv)
	var where := " · %s에 있다" % w.pname(c.at) if w.provs.has(c.at) else ""
	var role: String = c.get("title", "") if c.get("title", "") != "" else ("재야" if found else "새 동료")
	tv.add_child(_lbl("%s %s%s" % [c.hanja, role, where], 24, Game.INK3))
	tv.add_child(_lbl("%s %s에 들다" % [World.i_ga(c.name), w.us()] if big and not found else c.name, 72 if big else 50, Game.INK, Game.font_brush))
	if not found and _sig(cid) != "":
		_quote(tv, cid, _sig(cid), 30 if big else 25, tw)
	var intro: String = w.scen.chars.get(cid, {}).get("intro", "")
	if found and w.scen.chars.get(cid, {}).has("found"):
		intro = w.scen.chars[cid].found
	if intro != "":
		tv.add_child(_lbl(intro, 24 if big else 22, Game.INK2, null, tw))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 26)
	g.add_theme_constant_override("v_separation", 4)
	tv.add_child(g)
	for kv in [["무력", "str"], ["지략", "int"], ["정치", "pol"], ["매력", "cha"]]:
		g.add_child(_stat_bar(kv[0], int(c[kv[1]]), 190.0 if big else 220.0))
	var sk: Dictionary = w.scen.skills.get(c.skill, {}) if c.skill != "" else {}
	if not sk.is_empty():
		tv.add_child(_rich("특기 [b][color=#2F6F62]%s[/color][/b] — %s" % [sk.get("name", ""), sk.get("desc", "")], 23, tw))
	var ult := _ult_line(cid)
	if ult != "":
		tv.add_child(_rich(ult, 23, tw))
	var use := _join_use(cid)
	if use != "" and not found:
		tv.add_child(_rich("[color=#B3261E][b]쓸모[/b][/color]  %s" % use, 23, tw))


## 그 사람이 싸움터에서 쓰는 필살기 한 줄(없으면 "")
func _ult_line(cid: String) -> String:
	var u := Companion.info(cid)
	if u.is_empty():
		return ""
	if _is_wise(cid):
		# 책사: 싸움터에서 때를 골라 쓰는 꾀들
		var more := []
		for k in u.book:
			if k != u.own:
				more.append(String(Wits.info(k).get("name", "")))
		return "꾀 [b][color=#B3261E]「%s」[/color][/b]%s — 싸움터에서 때를 골라 쓴다%s" % [u.get("name", ""), "" if more.is_empty() else " · " + " · ".join(PackedStringArray(more)), _duo_line(cid)]
	return "필살기 [b][color=#B3261E]「%s」[/color][/b] — %s%s" % [u.get("name", ""), Companion.kind_text(cid), _duo_line(cid)]


## 영웅의 필살기를 이으면: "협공 「쾌등위오」 — 함께 내리찍은 힘이 땅을 가르며 적진을 뚫는다"
func _duo_line(cid: String) -> String:
	var d := String(Companion.info(cid).get("duo", {}).get("name", ""))
	var pals := Talks.friends(w, cid).map(func(x): return w.cname(x))
	return "\n[color=#6B645B]협공%s — %s[/color]%s" % [" 「%s」" % d if d != "" else "", Companion.duo_text(cid),
		"" if pals.is_empty() else "\n[color=#6B645B]마음이 통하는 사람 — %s (함께 나가면 기운을 더 채우고 시작)[/color]" % " · ".join(PackedStringArray(pals))]


## 칼 대신 꾀로 싸우는 사람인가
func _is_wise(cid: String) -> bool:
	return not (Companion.info(cid).get("book", []) as Array).is_empty()


## 한신과 함께 나가는 동료들의 필살기를 한 줄로: "번쾌 「두주불사」 · 장량 「운주유악」"
func _allies_line(ids: Array) -> String:
	var hs := _heroes_in(ids)
	if hs.is_empty():
		# 지키는 싸움: 그 성에 있는 영웅이 나선다
		hs = _heroes_all().filter(func(x): return ids.any(func(q): return q != "" and w.chars[q].at == w.chars[x].at))
	if hs.is_empty() and not ids.is_empty():
		hs = _fronts(ids[0], [])
	if hs.is_empty():
		return ""
	var hero: String = hs[0]
	var out := []
	for cid in ids:
		if cid != "" and cid != hero and not Companion.info(cid).is_empty():
			out.append("%s [b][color=#B3261E]「%s」[/color][/b]" % [w.cname(cid), Companion.info(cid).get("name", "")])
	if out.is_empty():
		return "[color=#6B645B]%s 혼자 싸운다 — 부장을 데려가면 곁에서 필살기와 꾀를 쓴다.[/color]" % World.i_ga(w.cname(hero))
	return "직접 싸우면 함께 뛰는 동료  " + " · ".join(PackedStringArray(out))


## 숨은 사람·떠돌이를 찾았을 때: 얼굴이 드러나고, 곧바로 등용하러 갈 수 있다
func _dlg_found(hid: String) -> void:
	if not w.chars.has(hid):
		_pump()
		return
	var v := _dialog("", 1140)
	v.add_child(_lbl("인재를 찾았다", 30, Game.HAN, Game.font_bold))
	_join_block(v, hid, true, true)
	var h := _hbox(v, 14)
	var why := "이번 달 할 일을 다 썼다 — 다음 달에 등용하자" if w.orders_left <= 0 else ""
	if why == "" and _ready_chars().is_empty():
		why = "이번 달 움직일 장수가 없다 — 다음 달에 등용하자"
	var go := _btn("등용하러 간다", func() -> void:
		_close_dialog()
		if Contest.kind(w, hid, "free") != "":
			_call_on(hid)
		else:
			_dlg_recruit(), 300, why)
	h.add_child(go)
	h.add_child(_btn("나중에", func() -> void:
		_close_dialog()
		_pump(), 200))
	v.add_child(_lbl("찾은 사람은 그 땅에 머문다. 등용하지 않아도 떠나지 않는다.", 21, Game.INK3))
	_focus_first(h)
	Game.sfx("gong", -12.0)


# ---------- 기연과 보물 ----------
## 옆 칸에 뜨는 기연 단추
## 옆 칸의 명물: 한자 도장 · 이름 · 무슨 덕을 보는가. 누르면 들여다본다
func _sight_btn(pid: String) -> Button:
	var s := Rules.sight(w, pid)
	var b := Button.new()
	b.custom_minimum_size = Vector2(SIDE_W - 60, 72)
	b.tooltip_text = String(s.get("text", ""))
	b.add_theme_stylebox_override("normal", _flat(Color(Game.GOLD, 0.14), Color(Game.GOLD, 0.9), 2, 10, 4))
	b.add_theme_stylebox_override("hover", _flat(Color(Game.GOLD, 0.34), Game.GOLD, 2, 10, 4))
	b.add_theme_stylebox_override("pressed", _flat(Color(Game.GOLD, 0.5), Game.GOLD, 2, 10, 4))
	b.add_theme_stylebox_override("focus", _flat(Color(0, 0, 0, 0), Game.HAN, 3, 10, 4))
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 12.0
	h.offset_right = -8.0
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var g := _lbl(String(s.get("seal", "名")), 40, Color("#7A5A12"), Game.font_title)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(g)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", -2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	for q in [_lbl("명물 「%s」" % s.get("name", ""), 23, Game.INK, Game.font_bold),
			_lbl(("" if w.is_mine(pid) else "얻으면 ") + Rules.sight_line(w, pid), 20, Color("#2F6F62") if w.is_mine(pid) else Color("#7A5A12"), Game.font_bold)]:
		q.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# 두 가지 덕을 보는 명물은 글이 길다: 칸을 넘지 않을 때까지 조금씩 작게
		var fs: int = q.get_theme_font_size("font_size")
		while fs > 14 and Game.font_bold.get_string_size(q.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > SIDE_W - 142.0:
			fs -= 1
		q.add_theme_font_size_override("font_size", fs)
		v.add_child(q)
	b.pressed.connect(func() -> void:
		Game.sfx("ui_ok", -6.0)
		if _dlg == null and pick_mode == "":
			_dlg_sight(pid))
	return b


## 명물 들여다보기: 화면은 그곳으로 다가가고, 아래에 이야기와 원전의 글귀
func _dlg_sight(pid: String) -> void:
	var s := Rules.sight(w, pid)
	if s.is_empty():
		return
	view.look_sight(pid)
	var done := func() -> void:
		_close_dialog()
		if sel != "":
			view.focus(sel)
		else:
			view.overview()
	var v := _dialog("", 1180, done)
	# 가운데를 가리지 않게 아래로 내리고 어둡게 덮지 않는다
	(_dlg.get_child(0) as ColorRect).color.a = 0.0
	var cc: Control = _dlg.get_child(1)
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.anchor_top = 0.60
	cc.offset_right = -SIDE_W
	var row := _hbox(v, 26)
	var seal := _lbl(String(s.get("seal", "名")), 104, Color("#7A5A12"), Game.font_title)
	seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(seal)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 6)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(tv)
	tv.add_child(_lbl("%s — %s" % [w.pname(pid), s.get("name", "")], 48, Game.INK, Game.font_brush))
	tv.add_child(_lbl(String(s.get("text", "")), 26, Game.INK, null, 980))
	var q: Array = s.get("quote", [])
	if q.size() == 3:
		tv.add_child(_lbl(q[0], 26, Color("#7A5A12"), Game.font_title, 980))
		tv.add_child(_lbl("%s  (%s)" % [q[1], q[2]], 21, Game.INK3, null, 980))
	var foot := _hbox(tv, 20)
	var got := _lbl(("우리가 쥐고 있다: " if w.is_mine(pid) else "얻으면: ") + Rules.sight_line(w, pid), 26, Color("#2F6F62") if w.is_mine(pid) else Game.HAN, Game.font_bold)
	got.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	got.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(got)
	var ok := _btn("돌아가기", done, 200)
	foot.add_child(ok)
	ok.call_deferred("grab_focus")


func _meet_btn(m: Dictionary) -> Button:
	var d := Encounters.meet(m.id)
	var id: String = m.id
	var b := _btn("奇  %s — %s" % [w.pname(m.at), d.get("title", "")], func() -> void: _dlg_meet(id))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.tooltip_text = "%s\n%d달 안에 떠난다. 할 일을 쓰지 않는다." % [d.get("sign", ""), Encounters.left(w, m)]
	b.add_theme_stylebox_override("normal", _flat(Color(MEET_COL, 0.12), MEET_COL, 2, 14, 6))
	b.add_theme_stylebox_override("hover", _flat(MEET_COL, MEET_COL, 2, 14, 6))
	b.add_theme_color_override("font_color", MEET_COL)
	b.add_theme_color_override("font_focus_color", MEET_COL)
	return b


## 기연에서 만나는 사람의 얼굴(그림이 없으면 글자)
func _meet_face(d: Dictionary, wd: float, ht: float, mode: int) -> Portrait:
	var p := Portrait.make(d.get("person", ""), Vector2(wd, ht), mode, d.get("glyph", "奇"))
	if mode == Portrait.BUST:
		p.live = true
		p.on_paper = true
		p.edge = 0.09
		p.reveal(0.6)
	else:
		p.frame_col = MEET_COL
		p.frame_w = 3.0
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return p


## 이번 달 소식에 실리는 기연 한 칸
func _meet_card(parent: Control, m: Dictionary, shut: Callable) -> void:
	var d := Encounters.meet(m.id)
	if d.is_empty():
		return
	var id: String = m.id
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _flat(Color(MEET_COL, 0.09), MEET_COL, 2, 14, 10))
	parent.add_child(pc)
	var h := _hbox(pc, 16)
	h.add_child(_meet_face(d, 104, 104, Portrait.FACE))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var hh := _hbox(v, 12)
	hh.add_child(_lbl(d.title, 34, Game.INK, Game.font_brush))
	var sub := _lbl("기연 · %s" % w.pname(m.at), 21, MEET_COL, Game.font_bold)
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hh.add_child(sub)
	v.add_child(_lbl(d.sign, 22, Game.INK2, null, 480))
	var go := _btn("만나러 간다", func() -> void:
		_meet_after = id
		shut.call(), 170)
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(go)


var _meet_all := false


## 기연: 만나는 사람 · 이야기 · 누가 갈까 · 어떻게 할까
func _dlg_meet(id: String, cid: String = "") -> void:
	var d := Encounters.meet(id)
	var o := Encounters.find_open(w, id)
	if d.is_empty() or o.is_empty():
		_pump()
		return
	var cs: Array = d.choices
	var goers := Encounters.goers(w, id)
	# 고르기에 필요한 능력들
	var stats := []
	for ch in cs:
		if ch.has("stat") and not (ch.stat in stats):
			stats.append(ch.stat)
	var top_of := func(x: String) -> float:
		var b := 0.0
		for ch in cs:
			if ch.has("stat"):
				b = maxf(b, Encounters.chance(w, x, ch) + float(w.chars[x][ch.stat]) * 0.001)
		return b
	goers.sort_custom(func(a, b): return float(top_of.call(a)) > float(top_of.call(b)))
	if cid == "":
		_meet_all = false
	if not (cid in goers):
		cid = goers[0] if not goers.is_empty() else ""
	var fresh := _dlg == null
	var v := _dialog("", 1300, func() -> void:
		_close_dialog()
		_pump())
	var row := _hbox(v, 30)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 0)
	row.add_child(pv)
	var face := _meet_face(d, 360, 468, Portrait.BUST)
	if not fresh:
		face.reveal(0.01)
	pv.add_child(face)
	pv.add_child(_lbl(d.get("name", ""), 34, Game.INK, Game.font_brush, 0.0, HORIZONTAL_ALIGNMENT_CENTER))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 9)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(tv)
	tv.add_child(_lbl("기연(奇緣) · %s · %d달 안에 떠난다" % [w.pname(o.at), Encounters.left(w, o)], 22, MEET_COL, Game.font_bold))
	tv.add_child(_lbl(d.title, 58, Game.INK, Game.font_brush))
	_hline(tv)
	tv.add_child(_lbl(Encounters.fill(w, d.text, o.at, cid), 25, Game.INK, null, 820))
	_gap(tv, 2)
	if cid == "":
		tv.add_child(_lbl("보낼 사람이 없다.", 24, Game.INK3))
	elif goers.size() > 1:
		tv.add_child(_lbl("누가 갈까 — 할 일을 쓰지 않는다", 22, Game.INK3))
		var shown := goers if _meet_all or goers.size() <= 6 else goers.slice(0, 5)
		if not (cid in shown):
			shown = [cid] + shown.slice(0, 4)
		var cf := _chip_area(tv, 134.0, "meet")
		for x in shown:
			var xx: String = x
			var nums := []
			for s in stats:
				nums.append("%s%d" % [String(Encounters.STAT_NAMES[s]).left(1), int(w.chars[x][s])])
			cf.add_child(_face_chip(x, "%s %s" % [w.cname(x), " ".join(PackedStringArray(nums))], x == cid, func() -> void: _dlg_meet(id, xx)))
		if goers.size() > 6:
			cf.add_child(_chip("접기" if _meet_all else "그 밖에 %d명" % (goers.size() - shown.size()), false, func() -> void:
				_meet_all = not _meet_all
				_dlg_meet(id, cid)))
	var first: Button = null
	for i in cs.size():
		var ch: Dictionary = cs[i]
		var idx := i
		var why := Encounters.can_choose(w, ch) if cid != "" else "보낼 사람이 없다"
		var b := _btn(Lords.tongue(w, ch.label), func() -> void: _meet_go(id, cid, idx), 0.0, why)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tv.add_child(b)
		if first == null and why == "":
			first = b
		var bits := []
		if ch.has("stat") and cid != "":
			bits.append("%s의 %s %d → 잘될 가능성 [b]%s[/b]" % [w.cname(cid), Encounters.STAT_NAMES[ch.stat], int(w.chars[cid][ch.stat]), _pct(Encounters.chance(w, cid, ch))])
		if ch.has("cost"):
			bits.append("돈 %d" % int(ch.cost))
		if ch.has("cost_grain"):
			bits.append("곡식 %s" % Rules.fmt(int(ch.cost_grain)))
		var hp := Encounters.hopes(ch)
		if hp != "":
			bits.append("[color=#7A3B6B]%s[/color]" % hp)
		if why != "" and cid != "":
			bits.append("[color=#9A6B12]%s[/color]" % why)
		if not bits.is_empty():
			tv.add_child(_rich("[color=#6B645B]    %s[/color]" % "  ·  ".join(PackedStringArray(bits)), 21, 820))
	tv.add_child(_btn("나중에", func() -> void:
		_close_dialog()
		_pump(), 180))
	if first != null:
		first.call_deferred("grab_focus")
	if fresh:
		Game.sfx("gong", -14.0)
		_say_all([[d.get("person", ""), d.get("key", "meet")]], 0.7)


func _meet_go(id: String, cid: String, idx: int) -> void:
	var r := Encounters.go(w, id, cid, idx)
	if not r.get("ok", false):
		_toast(r.get("msg", "안 된다"), true)
		return
	refresh()
	_dlg_met(id, r)


## 만난 뒤: 이야기의 끝과 얻은 것
func _dlg_met(id: String, r: Dictionary) -> void:
	var d := Encounters.meet(id)
	var done := func() -> void:
		var hid: String = r.get("found", "")
		_close_dialog()
		if hid != "" and w.chars.has(hid) and w.chars[hid].status == "free" and w.is_mine(w.chars[hid].at):
			_dlg_found(hid)
		else:
			_pump()
	var v := _dialog("", 1080, done)
	var row := _hbox(v, 28)
	var rid: String = r.get("relic", "")
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	row.add_child(lv)
	if rid != "":
		var art := RelicArt.make(Encounters.relic(rid).get("pic", ""), 300.0)
		lv.add_child(art)
		art.pivot_offset = Vector2(150, 150)
		art.scale = Vector2(1.25, 1.25)
		art.modulate.a = 0.0
		var tw := art.create_tween().set_parallel(true)
		tw.tween_property(art, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(art, "modulate:a", 1.0, 0.25)
		lv.add_child(_lbl("보물", 22, MEET_COL, Game.font_bold, 0.0, HORIZONTAL_ALIGNMENT_CENTER))
		lv.add_child(_lbl(Encounters.relic(rid).get("name", ""), 38, Game.INK, Game.font_brush, 300.0, HORIZONTAL_ALIGNMENT_CENTER))
	if rid != "" and not rid in w.vault:
		rid = ""                       # 이미 누군가에게 간 보물(사진용)
	else:
		lv.add_child(_meet_face(d, 280, 364, Portrait.BUST))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 12)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(tv)
	tv.add_child(_lbl(d.title, 50, Game.INK, Game.font_brush))
	_hline(tv)
	tv.add_child(_lbl(r.text, 26, Game.INK, null, 660))
	if rid != "":
		tv.add_child(_rich("[b][color=#7A3B6B]%s[/color][/b] — %s%s" % [Encounters.relic(rid).name, Encounters.relic(rid).desc, _relic_stats(rid)], 23, 660))
	for g in r.gains:
		if rid == "" or not String(g).begins_with("보물"):
			tv.add_child(_rich("[color=#2F6F62][b]· %s[/b][/color]" % _esc(String(g)), 24, 660))
	if r.gains.is_empty():
		tv.add_child(_lbl("얻은 것은 없다. 이야기만 남았다.", 23, Game.INK3))
	_gap(tv, 4)
	if rid != "":
		# 얻은 자리에서 바로 누구에게 줄지 고른다(누르는 수는 「알겠다」 하나와 같다)
		gifts.pick(tv, rid, r.cid, func(to: String) -> void:
			done.call()
			if to != "":
				gifts.hand(to, rid))
	else:
		tv.add_child(_btn("알겠다", done, 240))
		_focus_first(tv)
	Game.sfx("ult" if rid != "" else ("gong" if r.get("success", false) else "drum"), -10.0)


## 보물이 올려 주는 능력(" · 지략 +6")
func _relic_stats(rid: String) -> String:
	var t := ""
	var st: Dictionary = Encounters.relic(rid).get("stats", {})
	for k in st:
		t += " · %s +%d" % [Encounters.STAT_NAMES.get(k, k), int(st[k])]
	return t


## 능력 막대 하나: 이름 · 막대 · 숫자
func _stat_bar(label: String, v: int, bw: float = 300.0) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.add_child(_lbl(label, 22, Game.INK3))
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(bw, 26)
	var col := Game.HAN if v >= 80 else (Game.INK2 if v >= 60 else Game.INK4)
	bar.draw.connect(func() -> void:
		bar.draw_rect(Rect2(Vector2(0, 8), Vector2(bw, 12)), Color(Game.INK, 0.12))
		bar.draw_rect(Rect2(Vector2(0, 8), Vector2(bw * minf(1.0, v / 100.0), 12)), col)
		if v > 100:          # 백을 넘는 것은 항우의 무력뿐: 금빛으로 한 줄 더
			bar.draw_rect(Rect2(Vector2(bw * (1.0 - (v - 100) / 20.0), 5), Vector2(bw * (v - 100) / 20.0, 18)), Game.GOLD))
	h.add_child(bar)
	h.add_child(_lbl(str(v), 26, Game.INK, Game.font_bold))
	return h


## 새 동료를 어디에 쓰면 좋은가(능력과 특기로)
func _join_use(cid: String) -> String:
	var c: Dictionary = w.chars[cid]
	var tips := []
	match String(c.skill):
		"band", "bayu":
			tips.append("데려온 무리 3,000명이 %s에 있다" % w.pname(c.at))
		"crossbow":
			tips.append("출병 때 부장으로 데려가면 힘 +5%, 직접 싸우면 쇠뇌 일제사격이 잦아진다")
		"scholar":
			tips.append("태수로 두면 그 땅 민심이 매달 +3" + (", 객사 손님이 잦아진다" if not gv.on() else ""))
		"persuade":
			tips.append("등용·회유에 보내면 잘 넘어온다")
		"supply":
			tips.append("태수로 두면 그 땅 논밭 곡식 +25%")
	if int(c.pol) >= 70:
		tips.append("태수로 두면 논밭·시장 ×%.2f" % (0.7 + float(c.pol) / 200.0))
	if int(c.cha) >= 70:
		tips.append("태수로 두면 병영 ×%.2f" % (0.7 + float(c.cha) / 200.0))
	if int(c["int"]) >= 80:
		tips.append("계략을 맡겨라")
	if int(c["str"]) >= 74:
		tips.append("부장으로 데려가면 싸움 힘이 오른다")
	return " · ".join(PackedStringArray(tips.slice(0, 3)))


## ---------- 인재 명부 ----------
## 사람 하나가 명부의 어느 칸에 드는가: ours(우리) · near(얻을 수 있음) · foe(남의 장수) · gone(죽음)
func _roster_group(cid: String) -> String:
	var c: Dictionary = w.chars[cid]
	if c.status == "dead":
		return "gone"
	if c.faction == w.player and c.status in ["active", "away"]:
		return "ours"
	if c.status in ["free", "hidden", "wander", "offmap", "guest", "army", "with"] or (c.status == "captive" and c.captor == w.player):
		return "near"
	return "foe"


func _roster_count() -> Array:
	var n := 0
	for cid in w.chars:
		if _roster_group(cid) == "ours":
			n += 1
	return [n, w.chars.size()]


## 아직 얼굴을 모르는 사람(숨은 사람, 아직 찾아오지 않은 떠돌이, 먼 곳 사람)
func _roster_unknown(cid: String) -> bool:
	var c: Dictionary = w.chars[cid]
	if gv.on():
		return not Guests.seen(w, cid)
	return c.status in ["hidden", "wander", "offmap"]


## 지금 손쓸 수 있는가(우리 땅에 숨은 사람, 때가 된 떠돌이, 우리 땅의 재야, 우리 포로)
func _roster_ready(cid: String) -> bool:
	var c: Dictionary = w.chars[cid]
	if gv.on() and Guests.hoping(w, cid):
		return Guests.spot(w, cid) != ""
	match String(c.status):
		"hidden", "free":
			return w.is_mine(c.at)
		"wander":
			return Orders.wanderers(w).has(cid)
		"captive":
			return c.captor == w.player
	return false


## 얼굴 모르는 사람의 이름 대신 부르는 말
func _roster_alias(cid: String) -> String:
	var c: Dictionary = w.chars[cid]
	if gv.on():
		return GuestsView.ALIAS.get(Guests.kind(cid), "이름 모를 사람").replace("이름 모를 ", "")
	if c.status == "hidden":
		return "숨은 인재"
	if c.status == "offmap":
		return "먼 곳 사람"
	match String(c.skill):
		"band":
			return "떠도는 호걸"
		"persuade", "scholar":
			return "떠도는 선비"
		"crossbow":
			return "떠도는 무사"
	return "떠도는 사람"


## 이 사람을 어떻게 얻는가(우리 사람이면 지금 무엇을 하는가)
func _roster_hint(cid: String) -> String:
	var c: Dictionary = w.chars[cid]
	if gv.on():
		var gh := gv.roster_hint(cid)
		if gh != "":
			return gh
	var inns := 0
	for pid in w.provs_of(w.player):
		inns += Rules.count(w.provs[pid], "inn")
	match String(c.status):
		"dead":
			return "세상을 떠났다."
		"away":
			if c.get("dest", "") != "":
				return "%s 가는 길이다 — %s에 닿는다." % [World.ro(w.pname(c.dest)), World.key_text(int(c.away))]
			return "잠시 %s 떠나 있다 — %s 무렵 돌아온다." % [World.eul(w.us()), World.key_text(int(c.away))]
		"hidden":
			if w.is_mine(c.at):
				return "%s 어딘가에 숨어 사는 사람이 있다는 소문이 돈다. 그 땅에서 [b]인재 찾기[/b]를 해 보라." % w.pname(c.at)
			return "%s 어딘가에 숨어 사는 사람이 있다는 소문이 돈다. 그 땅을 얻은 뒤 [b]인재 찾기[/b]를 해 보라." % w.pname(c.at)
		"wander":
			var fr: Array = c.get("from", [])
			if fr.size() == 2 and w.now() < w.day(fr):
				return "아직 소식이 없다. 때가 되면 객사를 찾아올지 모른다."
			if inns == 0:
				return "천하를 떠돌고 있다. [b]객사[/b]를 지어 두면 찾아와 묵는다. 인재 찾기 중에 만나기도 한다."
			return "천하를 떠돌고 있다. 객사(%d곳)에 찾아올 날을 기다리거나, 인재 찾기로 만나 보라." % inns
		"offmap":
			return "먼 곳에 있다. 때가 되면 소식이 온다."
		"free":
			if w.is_mine(c.at):
				return "%s에 머물고 있다 — [b]등용[/b]해 보라." % w.pname(c.at)
			return "%s에 머물고 있다. 그 땅을 얻으면 등용할 수 있다." % w.pname(c.at)
		"captive":
			if c.captor == w.player:
				return "우리가 사로잡았다 — [b]등용[/b]해 보라. 마음을 얻지 못하면 풀어 주거나 벤다."
			return "%s에 사로잡혀 있다." % w.fname(c.captor)
	if c.faction == w.player:
		var where := w.pname(c.at) if w.provs.has(c.at) else ""
		var gov := ""
		if w.provs.has(c.at) and w.provs[c.at].governor == cid:
			gov = " 태수"
		return "%s%s · 충성 %d" % [where, gov, int(c.loyalty)]
	if w.is_lord(cid):
		return "%s의 왕. 그 나라를 무너뜨리면 길이 열린다." % w.fname(c.faction)
	if c.faction == "chu":
		return "초의 장수. 아직 손이 닿지 않는 먼 동쪽에 있다." if w.provs.has(c.at) and w.provs[c.at].offmap else "초의 장수(%s). 싸워 이기면 사로잡을 수 있고, 사로잡으면 등용해 볼 수 있다." % (w.pname(c.at) if w.provs.has(c.at) else "?")
	var t := "%s의 장수(%s). 싸워 이기면 사로잡을 수 있고, 사로잡으면 등용해 볼 수 있다." % [w.fname(c.faction), w.pname(c.at) if w.provs.has(c.at) else "?"]
	if World.steadfast(c):
		t += " 충절이 굳어 좀처럼 넘어오지 않는다."
	elif int(c.loyalty) < 70:
		t += " 충성이 낮아 [b]회유[/b]도 통할 만하다."
	return t


## 명부 한 칸: 인장과 이름
func _roster_cell(cid: String, cb: Callable) -> Button:
	var c: Dictionary = w.chars[cid]
	var grp := _roster_group(cid)
	var unk := _roster_unknown(cid)
	var b := Button.new()
	b.custom_minimum_size = Vector2(116, 146)
	b.focus_mode = Control.FOCUS_ALL
	var bg := Game.HAN
	var fg := Game.PAPER
	var border := Game.HAN
	if unk:
		bg = Color(Game.PAPER, 0.5)
		fg = Game.INK3
		border = Game.INK4
		if _roster_ready(cid):
			bg = Color(Game.PAPER, 0.9)
			fg = Game.HAN
			border = Game.HAN
	elif grp == "near":
		bg = Color(Game.PAPER, 0.95)
		fg = Game.HAN
		border = Game.HAN
	elif grp == "foe":
		var fc := Color(w.factions[c.faction].color) if w.factions.has(c.faction) else Game.INK2
		bg = fc.lerp(Game.PAPER, 0.35)
		fg = Game.INK if bg.srgb_to_linear().get_luminance() > 0.19 else Game.PAPER          # 작은 이름이라 더 잘 읽히는 쪽으로
		border = fc
	elif grp == "gone":
		bg = Color(Game.INK4, 0.5)
		fg = Game.INK3
		border = Game.INK4
	elif c.status == "away":
		bg = Game.HAN.lerp(Game.PAPER, 0.45)
	b.add_theme_stylebox_override("normal", _flat(bg, border, 2, 4, 2))
	b.add_theme_stylebox_override("hover", _flat(bg.lerp(Game.GOLD, 0.25), Game.GOLD, 3, 4, 2))
	b.add_theme_stylebox_override("pressed", _flat(bg.lerp(Game.GOLD, 0.35), Game.GOLD, 3, 4, 2))
	b.add_theme_stylebox_override("focus", _flat(Color(0, 0, 0, 0), Game.GOLD, 4, 4, 2))
	var f := Portrait.make(cid, Vector2(110, 110), Portrait.FACE, "?" if unk else c.hanja)
	f.lazy = true
	f.position = Vector2(3, 3)
	if unk:
		f.shade = 1.0
	elif grp == "gone":
		f.gray = 1.0
	elif c.status == "away" or grp == "foe":
		f.modulate = Color(1, 1, 1, 0.86)
	b.add_child(f)
	var nl := _lbl(_roster_alias(cid) if unk else c.name, 19, fg, Game.font_bold, 0.0, HORIZONTAL_ALIGNMENT_CENTER)
	nl.position = Vector2(0, 114)
	nl.size = Vector2(116, 28)
	nl.clip_text = true
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(nl)
	b.pressed.connect(func() -> void:
		Game.sfx("ui_move", -10.0)
		cb.call()
		# 누르면 한마디
		if not unk and _sig(cid) != "" and Game.voice_who != cid:
			Game.voice(cid, _sig(cid), 3))
	b.focus_entered.connect(cb)
	b.mouse_entered.connect(cb)
	return b


## 오른쪽 자세히 보기
func _roster_detail(box: VBoxContainer, cid: String) -> void:
	_clear(box)
	if cid == "" or not w.chars.has(cid):
		box.add_child(_lbl("사람을 누르면 여기에 자세히 나온다.", 23, Game.INK3, null, 540))
		return
	var c: Dictionary = w.chars[cid]
	var unk := _roster_unknown(cid)
	var grp := _roster_group(cid)
	var h := _hbox(box, 16)
	var pic := _bust(cid, 250, 325)
	if unk:
		pic.shade = 1.0
		pic.live = false
	elif grp == "gone":
		pic.gray = 1.0
		pic.live = false
	h.add_child(pic)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 4)
	tv.alignment = BoxContainer.ALIGNMENT_END
	h.add_child(tv)
	tv.add_child(_lbl("" if unk else c.hanja, 26, Game.INK3, Game.font_title))
	tv.add_child(_lbl(_roster_alias(cid) if unk else c.name, 54, Game.INK, Game.font_brush))
	var sub := []
	if not unk:
		if c.get("title", "") != "":
			sub.append(c.title)
		if c.faction != "" and w.factions.has(c.faction):
			sub.append(w.fname(c.faction))
		elif c.status == "free":
			sub.append("재야")
		elif c.status == "captive":
			sub.append("포로")
	if not sub.is_empty():
		tv.add_child(_lbl(" · ".join(PackedStringArray(sub)), 22, Game.INK3))
	if not unk and grp != "gone" and _sig(cid) != "":
		tv.add_child(_lbl("“%s”" % Game.voice_text(cid, _sig(cid)), 22, Game.INK, Game.font_bold, 270))
	box.add_child(_rich(_roster_hint(cid), 23, 540))
	if unk:
		return
	var intro: String = w.scen.chars.get(cid, {}).get("intro", "")
	if intro != "":
		box.add_child(_lbl(intro, 21, Game.INK2, null, 540))
	gv.roster_more(box, cid)
	var sg := GridContainer.new()
	sg.columns = 2
	sg.add_theme_constant_override("h_separation", 20)
	sg.add_theme_constant_override("v_separation", 2)
	box.add_child(sg)
	for kv in [["무력", "str"], ["지략", "int"], ["정치", "pol"], ["매력", "cha"]]:
		sg.add_child(_stat_bar(kv[0], int(c[kv[1]]), 130.0))
	var sk: Dictionary = w.scen.skills.get(c.skill, {}) if c.skill != "" else {}
	if not sk.is_empty():
		box.add_child(_rich("특기 [b][color=#2F6F62]%s[/color][/b] — %s" % [sk.get("name", ""), sk.get("desc", "")], 21, 540))
	var ult := _ult_line(cid)
	if ult != "":
		box.add_child(_rich(ult, 21, 540))
	gifts.rows(box, cid, 540.0)
	if grp == "ours" and c.status == "active":
		var use := _join_use(cid)
		if use != "":
			box.add_child(_rich("[color=#B3261E][b]쓸모[/b][/color]  %s" % use, 21, 540))


func _dlg_roster(focus: String = "") -> void:
	if _guide_at == 3 and _guide_who() == "xiaohe":
		w.flags["guide"] = 4        # 길잡이의 마지막(명부를 열어 봄)
	var v := _dialog("", 1600, _close_dialog)
	var groups := {"ours": [], "near": [], "foe": [], "gone": []}
	for cid in w.chars:
		groups[_roster_group(cid)].append(cid)
	# 우리 사람은 왕 → 처음부터 있던 사람 → 새로 든 사람 차례, 남의 장수는 세력별
	var lord := w.lord(w.player)
	var order: Array = w.chars.keys()
	var rank := func(cid: String) -> int:
		var r := 2
		if cid == lord:
			r = 0
		elif w.chars[cid].orig == w.player:
			r = 1
		return r * 1000 + order.find(cid)
	groups.ours.sort_custom(func(a, b2): return int(rank.call(a)) < int(rank.call(b2)))
	var frank := func(cid: String) -> String:
		return "%s%04d" % [String(w.chars[cid].faction), order.find(cid)]
	groups.foe.sort_custom(func(a, b2): return String(frank.call(a)) < String(frank.call(b2)))
	var cnt := _roster_count()
	var head := _hbox(v, 18)
	head.add_child(_lbl("천하의 사람" if gv.on() else "인재 명부", 56, Game.INK, Game.font_brush))
	var cl := _rich(("%d명 가운데 [b][color=#B3261E]%d[/color][/b]명이 모였다" % [cnt[1], cnt[0]]) if gv.on() else "모인 사람 [b][color=#B3261E]%d[/color][/b] / %d" % [cnt[0], cnt[1]], 28, 460)
	cl.size_flags_vertical = Control.SIZE_SHRINK_END
	cl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	head.add_child(cl)
	_hline(v)
	if gv.on():
		gv.roster_tabs(v, focus)
		for gk in groups:
			groups[gk] = groups[gk].filter(func(x): return gv.in_tab(x))
	var body := _hbox(v, 28)
	var sv := _scroll(body, 600 if gv.on() else 660)
	var sc_box := sv.get_parent() as ScrollContainer
	sc_box.custom_minimum_size.x = 960
	var detail := VBoxContainer.new()
	detail.add_theme_constant_override("separation", 6)
	# 왼쪽 목록과 높이를 같게 묶는다. 설명이 길어져도(보물이 여럿) 목록을 밀지 않고 안에서 굴린다
	detail.custom_minimum_size = Vector2(556, 0)
	var dsc := ScrollContainer.new()
	dsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dsc.custom_minimum_size = Vector2(576, 600 if gv.on() else 660)
	dsc.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	dsc.add_child(detail)
	sc_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	body.add_child(dsc)
	var first: Button = null
	var heads := {"ours": w.us() + "의 사람들", "near": "만날 수 있는 사람", "foe": "남의 장수", "gone": "세상을 떠난 사람"}
	var tips := {"ours": "", "near": "소문의 사람은 바라는 것이 차면 스스로 찾아온다. 재야와 포로는 등용으로 얻는다." if gv.on() else "숨은 사람은 인재 찾기로, 떠도는 사람은 객사로, 재야와 포로는 등용으로 얻는다.",
		"foe": "싸워 이기면 사로잡는다. 충성이 낮은 장수는 회유도 통한다.", "gone": ""}
	for gk in ["ours", "near", "foe", "gone"]:
		var ids: Array = groups[gk]
		if ids.is_empty():
			continue
		var hh := _hbox(sv, 12)
		hh.add_child(_lbl(heads[gk], 30, Game.INK, Game.font_bold))
		var nlb := _lbl("%d명" % ids.size(), 24, Game.INK3)
		nlb.size_flags_vertical = Control.SIZE_SHRINK_END
		hh.add_child(nlb)
		if tips[gk] != "":
			sv.add_child(_lbl(tips[gk], 20, Game.INK3, null, 920))
		var fl := HFlowContainer.new()
		fl.add_theme_constant_override("h_separation", 8)
		fl.add_theme_constant_override("v_separation", 8)
		fl.custom_minimum_size.x = 930
		sv.add_child(fl)
		for cid in ids:
			var who: String = cid
			var cell := _roster_cell(who, func() -> void: _roster_detail(detail, who))
			fl.add_child(cell)
			if first == null or who == focus:
				first = cell
		_gap(sv, 6)
	_roster_detail(detail, focus if w.chars.has(focus) else "")
	var row := _hbox(v, 12)
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(_btn("닫기", _close_dialog, 220))
	if first != null:
		first.call_deferred("grab_focus")


func _end_month() -> void:
	if _dlg != null or w.ended != "":
		return
	_cancel_pick()
	if Events.pending_choice(w):
		_pump()
		return
	# 남은 할 일이 있어도 묻지 않는다(위 띠의 할 일 점으로 보인다)
	_go_month()


func _go_month() -> void:
	_chron_mark = w.chronicle.size()
	Turn.end_month(w)
	phase = "defend"
	_pump()


func _dlg_event(q: Dictionary) -> void:
	var e := Events.find(w, q.id)
	if e.is_empty():
		Events.ack(w, q.id)
		_pump()
		return
	var cast := _cast_of(e)
	var two := cast.size() > 1
	# 한 사람이면 글 옆에 크게, 두 사람이면 마주 보게. 녹음한 말이 없는 사건은 이야기를 이끄는 사람(speaker)을 세운다
	var face: String = cast[1 if two else 0][0] if not cast.is_empty() else _speaker_of(e)
	var bw := 300.0 if two else 380.0
	var tw := 700.0 if two else (760.0 if face != "" else 1030.0)
	var v := _dialog("", 1120)
	var row := _hbox(v, 28)
	if two:
		row.add_child(_bust_named(cast[0][0], bw, bw * 1.3, true))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 10)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(tv)
	if face != "":
		row.add_child(_bust_named(face, bw, bw * 1.3))
	tv.add_child(_lbl(w.date_text(), 22, Game.INK3))
	tv.add_child(_lbl(e.title, 58, Game.INK, Game.font_brush, tw))
	_hline(tv)
	var txt: String = Events.text(w, e)
	var body := _lbl(txt, 25, Game.INK, null, tw)
	if txt.length() > 420:
		_scroll(tv, 430).add_child(body)
	else:
		tv.add_child(body)
	for c in cast:
		_quote(tv, c[0], c[1], 27, tw)
	_gap(tv, 4)
	if q.choose:
		var cs: Array = e.get("choices", [])
		for i in cs.size():
			var ch: Dictionary = cs[i]
			var idx := i
			var b := _btn(ch.label, func() -> void:
				Events.choose(w, q.id, idx)
				_close_dialog()
				if ch.has("play") and not quiet and not Game.settings.seen.get(ch.play, false):
					interlude.emit(ch.play, {}, {})          # 짧은 그림자극을 보고 지도로(한 번 본 것은 건너뛴다)
					return
				_pump())
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			if ch.get("history", false):
				b.text = ch.label + "     — 역사대로"
			tv.add_child(b)
			if ch.get("hint", "") != "":
				tv.add_child(_lbl("   " + Events.fill(w, ch.hint), 21, Game.INK3, null, tw))
	else:
		var ok := _btn("알겠다", func() -> void:
			Events.ack(w, q.id)
			_close_dialog()
			_pump(), 260)
		tv.add_child(ok)
	_focus_first(v)
	Game.sfx("gong", -14.0)
	_say_all(cast)


func _dlg_end() -> void:
	var how := w.ended
	var bye: Array = w.word("ends", {}).get(how, ["끝", "", "", ""]) if not Lords.on(w) else Lords.bye(w)      # 제목 · 마지막 말을 할 사람 · 그 말 · 역사에서는
	var title: String = bye[0]
	var names := Album.finish(w)
	var root_v := _dialog("", 1600)
	root_v.add_theme_constant_override("separation", 10)
	var row := _hbox(root_v, 28)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	var last := _ours_or_lord([bye[1], bye[2]]) if how == "victory" and w.chars.has(bye[1]) and not Lords.on(w) else [bye[1], bye[2]]
	if w.chars.has(last[0]):
		row.add_child(_bust_named(last[0], 262, 341))
	var head := _hbox(v, 24)
	head.add_child(_lbl(title, 60, Game.INK, Game.font_brush))
	_run_name(head, names)
	if w.chars.has(last[0]):
		_quote(v, last[0], last[1], 26, 1160, last[1] if Lords.on(w) else "")      # 다른 임금의 마지막 말은 글로만(lords.json)
		if not Lords.on(w):
			_say_all([last], 1.2)
	for i in range(w.chronicle.size() - 1, -1, -1):
		if w.chronicle[i].kind == "end":
			v.add_child(_lbl(w.chronicle[i].text + ("" if Lords.on(w) else bye[3]), 21, Game.INK3, null, 1160))
			break
	if Lords.on(w):
		v.add_child(_lbl(bye[3], 21, Game.INK3, null, 1160))
	var st: Dictionary = w.stats
	v.add_child(_lbl("걸린 달 %d · 이긴 싸움 %d(직접 %d) · 진 싸움 %d · 빼앗은 땅 %d · 잃은 땅 %d" % [Album.months_of(w), int(st.won), int(st.get("direct", 0)), int(st.lost),
		int(st.taken), int(st.lost_provs)], 23, Game.INK, Game.font_bold, 1160))
	v.add_child(_lbl("등용 %d명 · 계략 성공 %d / 실패 %d · 기연 %d · 배신 %d번" % [int(st.recruited), int(st.schemes_ok), int(st.schemes_fail), w.met.size(), int(st.betrayals)],
		23, Game.INK, Game.font_bold, 1160))
	for s in Lessons.of(w):
		v.add_child(_lbl("다음에는 — " + s, 22, Color("#2F6F62"), Game.font_bold, 1160))
	if how != "victory" and World.level > 0 and Hegemon.on(w):
		v.add_child(_lbl("벅차면 — Esc 메뉴에서 난이도를 「%s」으로 낮출 수 있습니다. 항우가 더 빨리 지칩니다." % Game.DIFFICULTY_NAMES[0], 22, Game.INK3, Game.font_body, 1160))
	if how == "victory" and String(w.scen.get("next", "")) != "":
		# 오늘은 여기서 끄고 다음 날 시작해도 따라가게 적어 둔다
		Game.settings.bags[w.scen.next] = Encounters.pack(w)
		Game.save_settings()
	if how == "victory" and String(w.scen.get("next", "")) != "" and not Encounters.pack(w).is_empty():
		v.add_child(_lbl("이어지는 이야기로 지니고 갈 보물 — " + Encounters.pack_text(w, Encounters.pack(w)), 22, Color("#7A3B6B"), Game.font_bold, 1160))
	_hline(root_v)
	var mid := _hbox(root_v, 30)
	_end_ways(mid)
	_end_people(mid)
	_hline(root_v)
	root_v.add_child(_lbl("느낀 점을 알려 주세요: 다시 하고 싶은 정도(0~10), 가장 짜릿했던 순간, 가장 답답했던 순간", 22, Game.HAN))
	var h := _hbox(root_v, 16)
	if how != "victory":
		_end_backs(h)
	elif String(w.scen.get("next", "")) != "":
		var nx: String = w.scen.next
		h.add_child(_btn("이어지는 이야기 — %s" % Eras.info(nx).name, func() -> void:
			Game.voice_stop()
			to_next.emit(nx), 430))
	var slim := h.get_child_count() > 0
	# 마지막 말이 다음 화면까지 따라가지 않게 목소리를 멈추고 떠난다
	h.add_child(_btn("처음부터 다시", func() -> void:
		Game.voice_stop()
		restart.emit(), 220 if slim else 280))
	h.add_child(_btn("기록첩", func() -> void:
		Game.voice_stop()
		to_album.emit(), 150 if slim else 220))
	h.add_child(_btn("처음 화면", func() -> void:
		Game.voice_stop()
		to_title.emit(), 180 if slim else 240))
	h.add_child(_btn("지도 보기", _close_dialog, 180 if slim else 220))
	_focus_first(h)
	if not w.flags.get("epilogue", false):          # 끝맺음을 본 판은 그 곡이 이어진다
		Game.music("victory" if how == "victory" else "title", -9.5, how != "victory")


## 진 판에서 되돌아갈 달: 석 달 전과 여섯 달 전(남겨 둔 저장이 있을 때만)
func _end_backs(h: Control) -> void:
	var seen := []
	for n in ([6, 9] if w.ended == "timeout" else [3, 6]):
		var o := w.past(n)
		if o == null or o.now() in seen:
			continue
		seen.append(o.now())
		h.add_child(_btn("%s 되돌아가기" % World.ro(o.date_text().trim_prefix("기원전 ")), func() -> void:
			Game.voice_stop()
			back_to.emit(o), 330))


## 되돌아온 뒤 한 줄
func say_back() -> void:
	_toast("%s 되돌아왔다" % World.ro(w.date_text()))


func say_loaded() -> void:
	_toast("불러왔다 — %s · %s" % [w.cname(w.lord(w.player)), w.date_text()])


## 이 판의 이름: 붉은 도장(한자)과 뜻. 함께 맞은 이름은 작게
func _run_name(parent: Control, names: Array) -> void:
	if names.is_empty():
		return
	var n := Album.name_info(names[0])
	var seal := PanelContainer.new()
	seal.add_theme_stylebox_override("panel", _flat(Game.HAN, Game.HAN, 0, 12, 4))
	seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seal.add_child(_lbl(n.hanja, 34, Game.PAPER, Game.font_title))
	parent.add_child(seal)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(v)
	v.add_child(_lbl("「%s」 — %s" % [n.name, n.mean], 25, Game.INK, Game.font_bold))
	var more := names.slice(1).map(func(x): return "「%s」" % Album.name_info(x).name)
	v.add_child(_lbl("이 판의 이름" + ("" if more.is_empty() else " · 함께 얻은 이름 " + " ".join(PackedStringArray(more))), 19, Game.INK3))


## 걸어온 갈림길: 고른 길은 붉게, 가지 않은 길은 흐리게(어느 판에서도 가 보지 않았으면 그렇다고 적는다)
func _end_ways(parent: Control) -> void:
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(860, 0)
	v.add_theme_constant_override("separation", 6)
	parent.add_child(v)
	var ways := Album.ways_of(w)
	var h := _hbox(v, 12)
	h.add_child(_lbl("걸어온 갈림길", 26, Game.INK, Game.font_bold))
	var all: int = w.all_events().filter(func(e): return e.has("choices")).size()
	var t := _lbl("이르지 못한 갈림길 %d곳" % (all - ways.size()) if ways.size() < all else "모든 갈림길에 이르렀다", 19, Game.INK3)
	t.size_flags_vertical = Control.SIZE_SHRINK_END
	h.add_child(t)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 20)
	g.add_theme_constant_override("v_separation", 8 if ways.size() <= 9 else 3)
	v.add_child(g)
	if ways.size() > 9:
		# 긴 이야기(형양): 갈림길마다 두 줄 — 이름과 고른 길. 가지 않은 길은 기록첩에서 본다
		if ways.size() > 16:
			t.text += " · 처음 %d곳은 기록첩에" % (ways.size() - 16)
		for q in ways.slice(-16):
			var c := VBoxContainer.new()
			c.custom_minimum_size = Vector2(420, 0)
			c.add_theme_constant_override("separation", -5)
			g.add_child(c)
			c.add_child(_lbl(q.title, 16, Game.INK3))
			c.add_child(_lbl("● " + " → ".join(PackedStringArray(q.picks.map(func(i): return q.labels[i]))), 18, Game.HAN, Game.font_bold))
		return
	for q in ways:
		var c := VBoxContainer.new()
		c.custom_minimum_size = Vector2(420, 0)
		c.add_theme_constant_override("separation", -3)
		g.add_child(c)
		c.add_child(_lbl(q.title, 19, Game.INK, Game.font_bold))
		for i in q.labels.size():
			var on: bool = i in q.picks
			var new_way := not Album.has("ways", "%s/%d" % [q.id, i])
			c.add_child(_lbl("● " + q.labels[i] if on else "○ " + q.labels[i] + (" — 가 보지 않은 길" if new_way else ""), 18,
				Game.HAN if on else (Game.INK3 if new_way else Game.INK4), Game.font_bold if on else null))


## 모은 사람들과, 기록첩에 새로 적힌 것
func _end_people(parent: Control) -> void:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	parent.add_child(v)
	var ours := Album.ours(w)
	var h := _hbox(v, 12)
	h.add_child(_lbl("모은 사람", 26, Game.INK, Game.font_bold))
	h.add_child(_lbl("%d / %d" % [ours.size(), w.chars.size()], 26, Game.HAN, Game.font_bold))
	var fl := HFlowContainer.new()
	fl.add_theme_constant_override("h_separation", 5)
	fl.add_theme_constant_override("v_separation", 5)
	fl.custom_minimum_size = Vector2(620, 0)
	v.add_child(fl)
	for cid in ours:
		fl.add_child(_face(cid, 57.0, Game.HAN if cid in w.fresh.get("people", []) else Game.INK, 2.0))
	var got := []
	for k in [["people", "사람"], ["ways", "갈림길"], ["meets", "기연"], ["relics", "보물"], ["names", "이름"]]:
		var n: int = w.fresh.get(k[0], []).size()
		if n > 0:
			got.append("%s %d" % [k[1], n])
	if not got.is_empty():
		v.add_child(_rich("[b]기록첩에 새로 적힌 것[/b]  [color=#B3261E][b]%s[/b][/color]" % " · ".join(PackedStringArray(got)), 21, 620))


# ---------- 출병 ----------
func _dlg_attack(from: String, to: String) -> void:
	_chips_at.clear()
	var d := _attack_default(from)
	_attack_build(from, to, d[0], int(d[1]))


## 출병 대화창의 처음 값: [{대장, 부장들, 병사}, 보낼 수 있는 최대 병사]
func _attack_default(from: String) -> Array:
	var st := {"leader": "", "lieuts": [], "troops": 0}
	var ready := _ready_chars_at(from)
	# 가장 잘 부리는 장수를 대장으로. 부장은 칼 쓰는 사람 하나에 꾀 쓰는 사람 하나가 함께면 가장 좋다
	var leaders := ready.filter(func(x): return w.can_lead(x))
	leaders.sort_custom(func(a, b): return BattleCalc.lead(w.chars[a]) > BattleCalc.lead(w.chars[b]))
	if not leaders.is_empty():
		st.leader = leaders[0]
	# 영웅이 있으면 함께(임금보다 장수가 먼저). 임금이 영웅이면 앞장선다
	var here := _heroes_all().filter(func(x): return x in ready)
	var hero: String = here[0] if not here.is_empty() else ""
	if hero != "" and (_king_leads(hero) or _king_leads(st.leader)) and w.can_lead(hero):
		st.leader = hero
	var rest := ready.filter(func(x): return x != st.leader and not w.is_lord(x))
	var with_hero: bool = hero != ""
	if with_hero and hero != st.leader:
		st.lieuts.append(hero)
		rest.erase(hero)
	var arms := rest.filter(func(x): return not _is_wise(x))
	var minds := rest.filter(func(x): return _is_wise(x))
	arms.sort_custom(func(a, b): return w.chars[a]["str"] > w.chars[b]["str"])
	# 살림하는 사람(소하의 군량 · 숙손통의 군율)은 다른 책사가 없을 때만 싸움터로 부른다
	var sly := func(x: String) -> float: return float(w.chars[x]["int"]) - (12.0 if String(Companion.info(x).get("own", "")) in ["supply", "drill"] else 0.0)
	minds.sort_custom(func(a, b): return sly.call(a) > sly.call(b))
	var order := (arms.slice(0, 1) + minds.slice(0, 1)) if not (st.leader != hero and st.leader != "" and not _is_wise(st.leader)) else (minds.slice(0, 1) + arms.slice(0, 1))
	for x in order:
		if st.lieuts.size() < (BattleCalc.MAX_LIEUTS if with_hero else 1):
			st.lieuts.append(x)
	var food_room := int(float(w.grain()) / Rules.GRAIN_PER_TROOP)
	var maxt := mini(int(w.provs[from].troops), food_room)
	st.troops = int(maxt * 0.8 / 500.0) * 500
	return [st, maxt]


func _hero_char() -> String:
	var all := _heroes_all()
	return all[0] if not all.is_empty() else ""


## 직접 움직일 수 있는 우리 영웅들(한신 · 유방): 임금이 아닌 사람부터
func _heroes_all() -> Array:
	var out := []
	for cid in w.chars:
		if (w.chars[cid].get("hero", false) or Lords.on(w)) and Heroes.TABLE.has(cid) and w.active(cid) and w.chars[cid].faction == w.player:
			out.append(cid)
	out.sort_custom(func(a, b): return int(w.is_lord(a)) < int(w.is_lord(b)))
	return out


## 그 무리 안의 영웅들(적힌 차례대로 — 대장이 영웅이면 맨 앞)
func _heroes_in(ids: Array) -> Array:
	var all := _heroes_all()
	var out := []
	for cid in ids:
		if cid in all and not cid in out:
			out.append(cid)
	return out


## 그 군사에서 몸소 싸울 수 있는 사람: 이름난 영웅이 있으면 그들, 없으면 대장(무력 60부터 — 글로 싸우는 사람은 빼고)
func _fronts(leader: String, lieuts: Array) -> Array:
	var out := _heroes_in([leader] + lieuts)
	if out.is_empty() and leader != "" and w.active(leader) and Heroes.can_front(leader):
		out = [leader]
	return out


## 쳐들어온 싸움을 몸소 막을 수 있는 사람: 달려올 수 있는 영웅, 없으면 그 성을 지키는 대장
func _defenders(a: Dictionary) -> Array:
	var out := _heroes_all().filter(func(x): return Special.can_reach(w, a, x))
	if out.is_empty():
		out = _fronts(BattleCalc.defender_side(w, a.to).leader, [])
	return out


## 임금이 영웅이면(형양의 유방) 부장으로는 가지 않는다: 가면 대장으로
func _king_leads(cid: String) -> bool:
	return w.is_lord(cid) and w.chars[cid].get("hero", false)


func _attack_build(from: String, to: String, st: Dictionary, maxt: int) -> void:
	var r := w.road(from, to)
	var rk: String = r.get("kind", "plain")
	var root_v := _dialog("", 1080, func() -> void:
		_close_dialog())
	var to_p: Dictionary = w.provs[to]
	var foe_leader: String = BattleCalc.defender_side(w, to).leader
	var fresh: bool = not st.has("shown") or st.shown != st.leader
	st["shown"] = st.leader
	var frow := _hbox(root_v, 26)
	frow.add_child(_versus_side(st.leader, true, fresh, w.player))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.custom_minimum_size = Vector2(1000, 0)
	frow.add_child(v)
	frow.add_child(_versus_side(foe_leader, false, not st.has("foe_shown"), to_p.owner, Garrison.warden(w, to)))
	st["foe_shown"] = true
	v.add_child(_lbl("출병", 56, Game.INK, Game.font_brush))
	var who := w.fname(to_p.owner)
	var prize := Rules.sight(w, to)
	v.add_child(_rich("[b]%s[/b] → [b][color=#B3261E]%s[/color][/b] (%s, %s)%s" % [w.pname(from), to_p.name, who,
		r.get("name", "") if r.get("name", "") != "" else ROAD_NAMES.get(rk, rk),
		"" if prize.is_empty() else "    [font_size=22][color=#7A5A12]명물 「%s」 — %s[/color][/font_size]" % [prize.name, Rules.sight_line(w, to)]], 28))
	# 이름난 싸움이면 알릴 말이 많으니 사람 칸을 조금 낮춘다
	var chip_h := 190.0 if Advice.who(w) == "" else 144.0
	for hid in _heroes_all():
		if not Special.find(w, Orders.make_attack(w, from, to, hid, [], 1000), false, hid).is_empty():
			chip_h = 124.0 if Advice.who(w) == "" else 94.0
			break
	var ready := _ready_chars_at(from)
	v.add_child(_lbl("대장", 22, Game.INK3))
	# 잘 이끄는 사람부터(대장), 힘이나 꾀가 뛰어난 사람부터(부장)
	var lf := _chip_area(v, chip_h, "lead")
	ready.sort_custom(func(a, b): return BattleCalc.lead(w.chars[a]) > BattleCalc.lead(w.chars[b]))
	for cid in ready:
		var c: String = cid
		var why := "" if w.can_lead(cid) else "대장군이 되기 전에는 부장까지만"
		lf.add_child(_face_chip(cid, "%s 통솔 %d" % [w.cname(cid), int(BattleCalc.lead(w.chars[cid]))], st.leader == cid, func() -> void:
			st.leader = c
			st.lieuts = st.lieuts.filter(func(x): return x != c)
			_attack_build(from, to, st, maxt), why))
	v.add_child(_lbl("부장 (둘까지)", 22, Game.INK3))
	var pf := _chip_area(v, chip_h, "lieut")
	ready.sort_custom(func(a, b): return BattleCalc.might(w.chars[a]) > BattleCalc.might(w.chars[b]))
	for cid in ready:
		if cid == st.leader or _king_leads(cid):
			continue
		var c: String = cid
		var on: bool = cid in st.lieuts
		pf.add_child(_face_chip(cid, "%s %s" % [w.cname(cid), BattleCalc.might_text(w.chars[cid])], on, func() -> void:
			if c in st.lieuts:
				st.lieuts.erase(c)
			elif st.lieuts.size() < BattleCalc.MAX_LIEUTS:
				st.lieuts.append(c)
			_attack_build(from, to, st, maxt)))
	# 병사
	var th := _hbox(v, 14)
	th.add_child(_lbl("병사", 22, Game.INK3))
	var tl := _lbl("", 26, Game.INK, Game.font_bold)
	th.add_child(tl)
	var sl := HSlider.new()
	sl.min_value = 1000
	sl.max_value = maxf(1000.0, float(maxt))
	sl.step = 500
	sl.value = clampi(int(st.troops), 1000, maxi(1000, maxt))
	sl.custom_minimum_size = Vector2(980, 36)
	v.add_child(sl)
	var info := _rich("", 24, 980)
	v.add_child(info)
	var odds_l := _rich("", 30, 980)
	v.add_child(odds_l)
	var tip := court.strip(v, 980)
	var upd := func() -> void:
		st.troops = int(sl.value)
		var left := int(w.provs[from].troops) - int(st.troops)
		tl.text = "%s명   (%s에 남는 병사 %s · 곡식 %s석)" % [Rules.fmt(int(st.troops)), w.pname(from), Rules.fmt(left), Rules.fmt(int(st.troops * Rules.GRAIN_PER_TROOP))]
		var lines := []
		var ds := BattleCalc.defender_side(w, to)
		var dnames := []
		for cid in [ds.leader] + Array(ds.lieuts):
			if cid != "":
				dnames.append(w.cname(cid))
		lines.append("적 %s: 병사 %s · 훈련 %d · 성벽 %d · 장수 %s" % [to_p.name, Rules.fmt(int(to_p.troops)), int(to_p.train), int(to_p.wall), ", ".join(PackedStringArray(dnames)) if not dnames.is_empty() else ("수비대장" if Garrison.warden(w, to) != "" else "없음")])
		var a := Orders.make_attack(w, from, to, st.leader, st.lieuts, int(st.troops))
		if a.surprise:
			lines.append("[color=#B3261E][b]기습![/b] %s — 성벽이 힘을 못 쓰고 길도 지치지 않는다.[/color]" % w.word("open", {}).get(to, "장한의 눈이 잔도에 쏠려 있다" if to == "chencang" else "적의 눈이 다른 곳에 쏠려 있다"))
		elif BattleCalc.ROAD_ATTACK.has(rk):
			lines.append("[color=#6B645B]%s — 험한 길이라 지쳐서 힘이 %d%% 준다.[/color]" % [ROAD_NAMES.get(rk, rk), int(round((1.0 - float(BattleCalc.ROAD_ATTACK[rk])) * 100.0))])
		if not w.at_war(w.player, to_p.owner):
			lines.append("[color=#9A6B12]%s 아직 싸우지 않는 세력이다. 치면 싸움이 시작된다%s[/color]" % [World.eun(who), "." if Hegemon.on(w) else "(%s +5)." % realm.gauge()[0]])
		if Hegemon.here(w, to):
			lines.append("[color=#B3261E]%s 여기 있다 — 본군 %s명이 함께 막는다(힘 −%d%%). 이기면 지침이 크게 오른다.[/color]" % [World.i_ga(Hegemon.lord_name(w)), Rules.fmt(int(w.chu_army.troops)), roundi((1.0 - Hegemon.vigor(w)) * 100.0)])
		for cid in [st.leader] + Array(st.lieuts):
			if cid != "" and w.is_lord(cid):
				lines.append("[color=#9A6B12]왕이 앞장선다 — 이기면 그 땅에 머물고, 패왕의 마음도 그리로 끌린다.[/color]" if Hegemon.on(w) else "[color=#B3261E]왕이 직접 나선다 — 싸움에 져서 붙잡히면 끝이다.[/color]")
		var gain := 0 if Hegemon.on(w) else BattleCalc.chu_gain(to)
		if gain >= 10:
			lines.append("[color=#9A6B12]%s얻으면 %s +%d.[/color]" % ["" if realm.on() else "관중 밖의 땅 — ", World.i_ga(realm.gauge()[0]), gain])
		# 적에게 꾀 밝은 사람이 있으면 미리 알린다: 우리 책사가 있으면 더 잘 알아챈다
		var brain := BattleCalc.sharpest(w, ds)
		if float(brain.wit) >= Wits.FOE_WIT and not _fronts(st.leader, st.lieuts).is_empty():
			var ours := BattleCalc.sharpest(w, {"leader": st.leader, "lieuts": st.lieuts})
			lines.append("[color=#9A6B12]%s 거짓 명령과 뜬소문을 부릴 줄 안다(지%d)%s[/color]" % [World.eun(brain.name), int(brain.wit),
				" — 우리에게는 지%d %s 있다" % [int(ours.wit), World.i_ga(ours.name)] if float(ours.wit) >= float(brain.wit) else " — 책사를 데려가면 알아채기 쉽다"])
		var air: String = BattleCalc.sky(w, to)
		var by_wall := false
		for hid in _fronts(st.leader, st.lieuts):
			var sp := Special.find(w, a, false, hid)
			by_wall = by_wall or _by_wall(a, sp)
			air = sp.get("sky", air)
			if sp.get("note", "") != "":
				lines.append("[color=#B3261E][b]%s 직접 싸우면[/b] — %s[/color]" % [World.i_ga(w.cname(hid)), sp.note])
				break
		if by_wall:
			lines.append("[color=#B3261E][b]공성전[/b] — 직접 싸우면 성을 연다. 문 · 벽 · 말 · 꾀 가운데 길을 고른다.[/color]")
			lines.append("[color=#23435C]%s[/color]" % _prep_line(a, false, [st.leader] + Array(st.lieuts)))
		var al := _allies_line([st.leader] + Array(st.lieuts))
		if al != "":
			lines.append(al)
		var sky := Weather.line(air)
		if sky != "":
			lines.append("[color=#6B645B]%s — %s[/color]" % ["이달 하늘" if air != "night" else "직접 싸우면", sky])
		var land := BattleCalc.ground_line(w, to)
		if land != "" and not a.surprise:
			lines.append("[color=#23435C]%s[/color]" % land)
		info.text = "\n".join(PackedStringArray(lines))
		if st.leader == "":
			odds_l.text = "[color=#B3261E]대장을 정해야 한다.[/color]"
			court.tell(tip, Advice.on_attack(w, from, to, st, 0.0))
		else:
			var o := BattleCalc.odds(w, a)
			court.tell(tip, Advice.on_attack(w, from, to, st, o))
			var col := "#2F6F62" if o >= 0.7 else ("#9A6B12" if o >= 0.4 else "#B3261E")
			odds_l.text = "맡기면 이길 가능성 [b][color=%s]약 %s[/color][/b]" % [col, _pct(o)]
	sl.value_changed.connect(func(_x: float) -> void: upd.call())
	upd.call()
	_hline(v)
	var h := _hbox(v, 14)
	var can: bool = st.leader != ""
	var go_auto := func() -> void:
		var res := Orders.attack(w, from, to, st.leader, st.lieuts, int(st.troops), "auto")
		_close_dialog()
		if res.get("ok", false) and res.has("battle"):
			_dlg_battle_report(res.battle)
		else:
			_do(res)
	h.add_child(_btn("맡긴다", go_auto, 220, "" if can else "대장을 정해야 한다"))
	var going := _fronts(st.leader, st.lieuts)
	if going.is_empty():
		h.add_child(_btn("직접 싸운다", _close_dialog, 300, "대장을 정해야 한다" if not can else "%s 칼을 드는 사람이 아니다 — 대장을 바꾸면 직접 싸울 수 있다" % World.eun(w.cname(st.leader))))
	for hid in going:
		var hh: String = hid
		h.add_child(_btn(_direct_name(Orders.make_attack(w, from, to, st.leader, st.lieuts, int(st.troops)), false, hh), func() -> void:
			var res := Orders.attack(w, from, to, st.leader, st.lieuts, int(st.troops), "direct")
			if not res.get("ok", false):
				_do(res)
				return
			_close_dialog()
			direct_battle.emit(_scene_setup(res.attack, false, hh), {"kind": "attack", "attack": res.attack}), 300, "" if can else "대장을 정해야 한다"))
	h.add_child(_btn("그만둔다", _close_dialog, 200))
	_focus_first(h)
	_squeeze([lf, pf])


## 직접 싸우면 성벽을 두고 싸우나(siege.gd의 fits와 같은 셈): 성벽 50부터. 기습 · 함정과 들에서 벌이는 이름난 싸움은 아니다
func _by_wall(a: Dictionary, sp: Dictionary) -> bool:
	return float(w.provs[a.to].wall) >= 50.0 and not a.get("surprise", false) and not a.get("trapped", false) \
		and String(sp.get("battle", "")) == "" and not sp.has("half") and not sp.has("backs")


## 첩자와 책사가 알아낸 적의 준비(싸움터의 작전 회의와 같은 답)
func _prep_line(a: Dictionary, defending: bool, ours: Array) -> String:
	var them: String = a.faction if defending else w.provs[a.to].owner
	var side := BattleCalc.attacker_side(w, a) if defending else BattleCalc.defender_side(w, a.to)
	var wit := float(BattleCalc.sharpest(w, side).wit)
	var mine := 0.0
	for cid in ours:
		if cid != "" and w.chars.has(cid):
			mine = maxf(mine, float(w.chars[cid].get("int", 0)))
	var sd := BattleCalc.prep_seed(w, a)
	var all: Array
	if defending:
		all = Preps.foe_att(sd, Sight.model_of(w, a.to) == "moat")
	else:
		all = Preps.foe_def(sd, float(w.provs[a.to].wall), wit, clampi(int(Game.settings.difficulty), 0, 2))
		all.pop_back()
	var spy := Plots.agent(w, them)
	var seen := Preps.known(all, spy, mine, wit)
	if seen.is_empty():
		return "적이 무엇을 갖추었는지 모른다 — 첩자를 보내거나 책사를 데려가면 알 수 있다."
	return "%s — 적은 [b]%s[/b]%s 갖추었다." % ["첩자의 말" if spy else "책사의 눈", Preps.names(seen) if all.size() > seen.size() else World.eul(Preps.names(seen)), " 말고도 %d가지를 더" % (all.size() - seen.size()) if all.size() > seen.size() else ""]


## 「직접 싸운다 (한신)」 — 이름난 싸움이면 그 이름으로
func _direct_name(a: Dictionary, defending: bool, hid: String) -> String:
	return "%s (%s)" % [Special.find(w, a, defending, hid).get("button", "직접 싸운다"), w.cname(hid)]


## 마주 선 두 편의 한쪽: 큰 그림과 이름, 나라. 장수가 없으면 나라 글자만.
func _versus_side(cid: String, flip: bool, anim: bool, fid: String, other := "") -> Control:
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(250, 0)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var f: Dictionary = w.factions[fid]
	if cid != "" and w.chars.has(cid):
		var b := _bust(cid, 250, 325, flip)
		if not anim:
			b._reveal = -1.0
		v.add_child(b)
		v.add_child(_lbl(w.cname(cid), 36, Game.INK, Game.font_brush, 0.0, HORIZONTAL_ALIGNMENT_CENTER))
	else:
		var s := _lbl(f.seal, 120, Color(Color(f.color), 0.8), Game.font_title, 0.0, HORIZONTAL_ALIGNMENT_CENTER)
		s.custom_minimum_size = Vector2(250, 260)
		s.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v.add_child(s)
		v.add_child(_lbl("장수가 없다" if other == "" else other, 24, Game.INK3 if other == "" else Game.INK, null if other == "" else Game.font_bold, 250.0 if other != "" else 0.0, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(_lbl(f.name, 22, Game.on_paper(Color(f.color)), Game.font_bold, 0.0, HORIZONTAL_ALIGNMENT_CENTER))
	return v


## 싸움 뒤 한 사람의 처지를 얼굴로: 사로잡음·죽음·달아남
func _fate_cell(cid: String, what: String, col: Color, gray: bool) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var f := _face(cid, 116, col, 3)
	f.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if gray:
		f.gray = 1.0
	v.add_child(f)
	v.add_child(_lbl(w.cname(cid), 24, Game.INK, Game.font_bold, 0.0, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(_lbl(what, 21, col, Game.font_bold, 0.0, HORIZONTAL_ALIGNMENT_CENTER))
	return v


func _dlg_battle_report(r: Dictionary) -> void:
	var win: bool = r.get("win", false)
	var mine_att: bool = r.get("att_faction", "") == w.player
	var good := win == mine_att
	var root_v := _dialog("", 1080)
	var row := _hbox(root_v, 28)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	# 말하는 사람: 이기면 진 적장, 지면 이긴 적장
	var foe: String = r.get("def_leader" if mine_att else "att_leader", "")
	var foe_key := "fall" if good else "enter"
	if foe != "" and w.chars.has(foe):
		row.add_child(_bust_named(foe, 300, 390, false, w.fname(r.get("def_faction" if mine_att else "att_faction", ""))))
	v.add_child(_lbl(("이겼다" if good else "졌다") + " — " + w.pname(r.get("to", "")), 60, Game.HAN if good else Game.INK, Game.font_brush))
	var us_s := int(r.att_start) if mine_att else int(r.def_start)
	var us_l := int(r.att_left) if mine_att else int(r.def_left)
	var en_s := int(r.def_start) if mine_att else int(r.att_start)
	var en_l := int(r.def_left) if mine_att else int(r.att_left)
	v.add_child(_lbl("우리 %s → %s   ·   적 %s → %s" % [Rules.fmt(us_s), Rules.fmt(us_l), Rules.fmt(en_s), Rules.fmt(en_l)], 28, Game.INK, Game.font_bold))
	if r.has("note"):
		v.add_child(_lbl(r.note, 23, Game.INK3, null, 660))
	if String(r.get("bout", "")) != "":
		v.add_child(_lbl(r.bout, 24, Game.INK, Game.font_bold, 660))
	if String(r.get("opened", "")) != "":
		var cost := int(BattleCalc.OPEN_COST.get(r.opened, 10.0))
		v.add_child(_lbl("%s — %s" % [BattleCalc.OPEN_SAY.get(r.opened, ""), "성벽 −%d" % cost if cost > 0 else "성벽이 그대로다"], 24, Game.INK, Game.font_bold, 660))
	var got_s := Rules.sight(w, r.get("to", ""))
	if good and mine_att and not got_s.is_empty():
		v.add_child(_rich("[b][color=#7A5A12]명물 「%s」[/color][/b]  %s" % [got_s.name, Rules.sight_line(w, r.to)], 24, 660))
	if good and String(r.get("feat_text", "")) != "":
		v.add_child(_rich("[b][color=#B3261E]전공 「%s」[/color][/b]  %s" % [r.feat, r.feat_text], 24, 660))
	# 패왕은 지고도 다음 달에 또 온다: 마지막 말(fall)은 아껴 두고 군사를 물리는 말을. 싸움터에서 이미 했으면 말이 없다
	if good and foe == "xiangyu" and w.chars.has(foe) and w.chars[foe].status == "active":
		foe_key = "" if r.get("king", 0) > 0 else "xy_home"
	var says := []
	if foe != "" and foe_key != "" and Game.voice_text(foe, foe_key) != "" and good:
		var c := Calls.fit(foe, foe_key, r.get("ours", []))          # 한신에게 하던 마지막 말은 한신이 싸운 싸움에서만
		_quote(v, foe, c.key, 26, 660, c.text)
		if c.text == "":
			says.append([foe, c.key])
	# 우리 임금의 한마디: 성을 얻고 · 지켜 내고 · 잃었을 때
	var ld := w.lord(w.player)
	var lk := ("ld_take" if mine_att else "ld_held") if good else ("" if mine_att else "ld_lost")
	if lk != "" and ld != foe and Game.voice_text(ld, lk) != "":
		_quote(v, ld, lk, 24, 660)
		says.append([ld, lk])
	if not says.is_empty():
		_say_all(says, 0.6)
	var fates := HFlowContainer.new()
	fates.add_theme_constant_override("h_separation", 22)
	fates.add_theme_constant_override("v_separation", 10)
	for cid in r.get("captured", []):
		var ours: bool = w.chars[cid].captor == w.player
		fates.add_child(_fate_cell(cid, "사로잡음" if ours else "잡혀감", Game.HAN if ours else Game.INK2, false))
	for cid in r.get("killed", []):
		fates.add_child(_fate_cell(cid, "죽음", Game.INK3, true))
	for cid in r.get("fled", []):
		fates.add_child(_fate_cell(cid, "달아남", Game.INK3, false))
	if fates.get_child_count() > 0:
		v.add_child(fates)
	else:
		fates.free()
	if good and mine_att and not r.get("captured", []).is_empty():
		v.add_child(_lbl("포로는 '등용'에서 설득하거나 풀어 주거나 벨 수 있다.", 22, Game.INK3, null, 660))
	var ok := _btn("알겠다", func() -> void:
		_close_dialog()
		_pump(), 240)
	v.add_child(ok)
	ok.call_deferred("grab_focus")
	Game.sfx("drum_1" if good else "drum_0", -8.0)


# ---------- 쳐들어온 싸움 ----------
func _dlg_defend(i: int) -> void:
	var a: Dictionary = w.incoming[i]
	var to: String = a.to
	view.targets = [to]
	_select(to)
	var root_v := _dialog("", 1300)
	var row := _hbox(root_v, 28)
	var foe: String = a.get("leader", "")
	row.add_child(_versus_side(foe, true, true, a.faction, Garrison.vanguard(w, a.faction)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(v)
	var by_lord: bool = a.get("chu_army", false) and Hegemon.on(w)
	v.add_child(_lbl("패왕이 몸소 왔다" if by_lord else "적이 쳐들어온다", 60, Game.HAN, Game.font_brush))
	# 패왕이 몸소 올 때는 두 가지 말을 번갈아(같은 달에 창을 다시 열면 같은 말)
	var foe_word := _enter_word(foe, w.chars_at(to, w.player))
	if by_lord and Game.voice_text(foe, "xy_come") != "":
		var said: Dictionary = w.chu_army.get("said", {})
		var gone := w.now() - int(said.get("xy_come", Plots.NEVER))
		if gone == 0 or gone > 3:
			foe_word = "xy_come"
			said["xy_come"] = w.now()
			w.chu_army["said"] = said
	if foe != "" and Game.voice_text(foe, foe_word) != "":
		var c := Calls.fit(foe, foe_word, w.chars_at(to, w.player))
		_quote(v, foe, c.key, 28, 940, c.text)
		if c.text == "":
			_say_all([[foe, c.key]], 0.5)
	var lname := w.cname(a.get("leader", "")) if a.get("leader", "") != "" else w.fname(a.faction) + "군"
	var src := (" " + w.pname(a.from) + "에서") if a.get("from", "") != "" else ""
	v.add_child(_rich("[b]%s[/b]의 %s — 병사 [b]%s[/b](훈련 %d).%s [b][color=#B3261E]%s[/color][/b] 친다." % [w.fname(a.faction), lname, Rules.fmt(int(a.troops)), int(a.train), src, World.eul(w.pname(to))], 28, 920))
	if a.has("with"):
		v.add_child(_rich("[color=#B3261E][b]두 길로 온다[/b] — 이 가운데 %s명은 %s의 %s에서 왔다.[/color]" % [Rules.fmt(int(a.with.troops)), w.fname(a.with.by), w.pname(a.with.from)], 24, 920))
	if by_lord:
		v.add_child(_rich("지침 [b]%d[/b] — 먼 길에 지쳐 힘이 [b]−%d%%[/b]. 막아 내면 지침이 더 오르고, 그는 한 달 군사를 추스른다." % [Hegemon.tired(w), roundi((1.0 - Hegemon.vigor(w)) * 100.0)], 24, 920))
	var p: Dictionary = w.provs[to]
	var ds := BattleCalc.defender_side(w, to)
	var dn := []
	for cid in [ds.leader] + Array(ds.lieuts):
		if cid != "":
			dn.append(w.cname(cid))
	v.add_child(_lbl("우리 %s: 병사 %s · 훈련 %d · 성벽 %d · 장수 %s" % [p.name, Rules.fmt(int(p.troops)), int(p.train), int(p.wall), ", ".join(PackedStringArray(dn)) if not dn.is_empty() else "없음"], 24, Game.INK2, null, 920))
	var o := 1.0 - BattleCalc.odds(w, a)
	var col := "#2F6F62" if o >= 0.7 else ("#9A6B12" if o >= 0.4 else "#B3261E")
	var al := _allies_line([ds.leader] + Array(ds.lieuts))
	if al != "":
		v.add_child(_rich(al, 24, 920))
	var sky := Weather.line(BattleCalc.sky(w, to))
	if sky != "":
		v.add_child(_lbl("이달 하늘 — " + sky, 24, Game.INK3, null, 920))
	var land := BattleCalc.ground_line(w, to)
	if land != "":
		v.add_child(_lbl(land, 24, Color("#23435c"), null, 920))
	var there := _defenders(a)
	for hid in there:
		var sp := Special.find(w, a, true, hid)
		if sp.get("note", "") != "":
			v.add_child(_rich("[color=#B3261E][b]%s 직접 싸우면[/b] — %s[/color]" % [World.i_ga(w.cname(hid)), sp.note], 24, 920))
			break
	if there.any(func(x): return _by_wall(a, Special.find(w, a, true, x))):
		v.add_child(_rich("[color=#B3261E][b]공성전[/b] — 직접 막으면 우리 성벽 위에서 싸운다. 해가 질 때까지 버티면 이긴다.[/color]", 24, 920))
		v.add_child(_rich("[color=#23435C]%s[/color]" % _prep_line(a, true, [ds.leader] + Array(ds.lieuts)), 24, 920))
	if foe == "xiangyu" and not there.is_empty():
		v.add_child(_rich("직접 막으면 [b]항우가 몸소 나선다[/b] — 벨 수는 없지만, 붙들어 지치게 하면 물러난다%s." % (" (지침 +%d)" % roundi(Hegemon.wear(Hegemon.TIRED_FACE)) if by_lord else ""), 24, 920))
	v.add_child(_rich("맡기면 지켜 낼 가능성 [b][color=%s]약 %s[/color][/b]" % [col, _pct(o)], 30, 920))
	court.strip(v, 920, Advice.on_defend(w, a, o))
	var h := _hbox(v, 14)
	var go_auto := func() -> void:
		view.targets = []
		var r := _defend(i)
		_close_dialog()
		if r.is_empty() or _held(r):
			_pump()
		else:
			_dlg_battle_report(r)
	h.add_child(_btn("맡긴다", go_auto, 220))
	if there.is_empty():
		h.add_child(_btn("직접 싸운다", _close_dialog, 320, "%s 몸소 싸울 장수가 없다" % (w.pname(to) + "에")))
	for hid in there:
		var hh: String = hid
		h.add_child(_btn(_direct_name(a, true, hid), func() -> void:
			view.targets = []
			if w.chars[hh].at != to:
				w.say("%s %s 군사를 몰아 달려왔다." % [World.i_ga(w.cname(hh)), World.ro(w.pname(to))], "world")
				w.chars[hh].at = to              # 이름난 싸움은 이웃 땅에서도 달려와 맡는다
			var s := _scene_setup(w.incoming[i], true, hh)
			_close_dialog()
			direct_battle.emit(s, {"kind": "defend", "i": i}), 320))
	_focus_first(h)
	Game.sfx("drum_2", -6.0)


## 적장의 첫마디: 우리 쪽에 누가 있느냐에 따라(그냥 "enter"는 한신에게 하는 말인 사람이 있다 — 아무도 없으면 calls.gd가 부르지 않는 말로 바꾼다)
func _enter_word(foe: String, ours: Array) -> String:
	for hid in ["hanxin", "liubang"]:
		if hid in ours:
			if Game.voice_text(foe, "enter_" + hid) != "":
				return "enter_" + hid
			if hid == "hanxin":
				return "enter"
	return "enter"


## 전투 장면이 끝난 뒤 main이 부른다. result = {win, ally_left, enemy_left}(우리 쪽 기준). 비어 있으면 맡긴다.
func resume_battle(ctx: Dictionary, result: Dictionary) -> void:
	var r := {}
	if ctx.get("kind", "") == "attack":
		if result.is_empty():
			r = BattleCalc.resolve(w, ctx.attack)
			Events.check(w)
		else:
			var res := Orders.finish_direct(w, ctx.attack, result)
			r = res.get("battle", {})
	elif ctx.get("kind", "") == "defend":
		phase = "defend"
		r = _defend(int(ctx.get("i", 0)), result)
	elif ctx.get("kind", "") == "march":
		acts.back(result)
		return
	elif ctx.get("kind", "") == "trial":
		gv.con.back(ctx, result)
		return
	elif ctx.get("kind", "") == "finale":
		# 해하: 그만두고 나왔으면 맡긴 셈(같은 두 편으로 셈만 한다)
		var f: Dictionary = ctx.finale
		if result.is_empty():
			var q := BattleCalc.fight(w, f.att, f.def)
			result = {"win": q.win, "ally_left": float(q.att_left) / maxf(1.0, float(q.att_start)), "enemy_left": float(q.def_left) / maxf(1.0, float(q.def_start))}
		Hegemon.finish_finale(w, f, result)
	refresh()
	if r.is_empty():
		_pump()
	else:
		_dlg_battle_report(r)


## 전투 장면에 넘길 설정: 우리 쪽·적 쪽으로 바꿔 담는다(a는 치는 쪽 기준 공격 정보)
func _scene_setup(a: Dictionary, defending: bool, hero: String = "") -> Dictionary:
	var s := BattleCalc.prepare_direct(w, a, int(Game.settings.difficulty))
	var p: Dictionary = w.provs[a.to]
	var them_f: String = a.faction if defending else p.owner
	var them_leader: String = a.get("leader", "") if defending else s.enemy_leader
	# 이름난 장수가 없으면 수비대장(선봉장)이 이끈다
	var them_name: String = w.cname(them_leader) if them_leader != "" else (Garrison.vanguard(w, them_f) if defending else Garrison.warden(w, a.to))
	var f: Dictionary = w.factions[them_f]
	if hero == "":
		hero = _hero_char()
	var wit: Dictionary = s.att_wit if defending else s.def_wit
	# 쇠뇌 특기 장수가 함께 싸우면 한군 쇠뇌 일제사격이 잦아진다
	var party: Array = []
	if defending:
		var ds := BattleCalc.defender_side(w, a.to)
		party = [ds.leader] + Array(ds.lieuts)
	else:
		party = [a.get("leader", "")] + Array(a.get("lieuts", []))
	var xbow := false
	for cid in party:
		if cid != "" and w.chars.has(cid) and w.chars[cid].skill == "crossbow":
			xbow = true
	var allies := party.filter(func(x): return x != "" and x != hero and w.chars.has(x))
	# 지닌 보물: {"hero": [보물…], 동료: [보물…]} — 힘은 battle.gd가 낸다
	var relics := {}
	for cid in party:
		var rs := Encounters.relics_of(w, cid)
		if not rs.is_empty():
			relics["hero" if cid == hero else cid] = rs.duplicate()
	var cfg := {"place": p.name, "hanja": w.phanja(a.to), "close": Talks.close(w, allies + [hero]), "allies": allies, "relics": relics, "sung": s.sung and not defending, "trapped": s.trapped, "sky": s.sky, "river": s.ground == "river", "reeds": s.ground == "reeds", "foe_grand": "" if defending else s.foe_grand, "prov": a.to, "kind": s.kind, "terrain": p.terrain, "defending": defending, "crossbow": xbow,
		"us_troops": int(p.troops) if defending else int(a.troops), "them_troops": int(a.troops) if defending else int(s.def_troops),
		"us_train": float(p.train) if defending else float(a.train), "them_train": float(a.train) if defending else float(s.def_train),
		"wall": float(p.wall), "inside": not defending and Plots.agent(w, them_f), "surprise": a.get("surprise", false),
		"prep_seed": BattleCalc.prep_seed(w, a), "our_wit": BattleCalc.sharpest(w, {"leader": "", "lieuts": party}).wit, "spy": Plots.agent(w, them_f), "purse": BattleCalc.purse(w, a),
		"them_name": f.name, "them_color": f.color, "them_seal": f.seal,
		"them_leader": them_name, "them_id": them_leader, "them_lord": them_leader != "" and w.is_lord(them_leader),
		"them_wit": wit.wit, "them_wit_id": wit.id, "them_wit_name": wit.name,
		"odds": (1.0 - float(s.odds)) if defending else float(s.odds),
		"ratio": 1.0 / maxf(float(s.ratio), 0.05) if defending else float(s.ratio),
		"hero_id": hero if hero != "" else "hanxin", "hero": w.cname(hero) if hero != "" else "한신",
		"foe_vigor": float(s.att_vigor if defending else s.def_vigor),
		"sight": Sight.model_of(w, a.to), "sight_name": String(Rules.sight(w, a.to).get("name", ""))}
	if Lords.on(w):
		var us: Dictionary = w.factions[w.player]
		cfg.merge({"us_name": us.name, "us_seal": us.seal, "us_color": us.color}, true)
	if defending and a.has("with") and int(a.with.get("troops", 0)) > 0:          # 다른 길로 온 군사는 나중에 닿는다
		cfg["with"] = {"name": "%s의 %s 군사" % [w.fname(a.with.by), w.pname(a.with.from)], "troops": Rules.fmt(int(a.with.troops))}
	var sp := Special.find(w, a, defending, hero)
	var tale := String(sp.get("battle", ""))
	return Special.dress(sp, cfg, Story.cfg_of(tale) if Story.CFG.has(tale) else {}, "기원전 %d년 %d월" % [-w.year, w.month])


# ---------- 시험·사진 ----------
## 시험(--trip): 사건은 역사대로 치우며 달을 넘기다가, 영웅이 낄 수 있는 첫 공격을
## 출병 대화창의 처음 값 그대로 '직접 싸운다'로 낸다. 못 하면 까닭을 돌려준다.
func trip_direct() -> String:
	for _m in 18:
		_auto_events()
		if w.ended != "":
			return "싸우기 전에 끝났다(%s)" % w.ended
		var hero := Game.arg_value("--hero", _hero_char() if not Lords.on(w) or _hero_char() != "" else w.lord(w.player))
		if hero == "" or not w.active(hero) or w.chars[hero].faction != w.player or not Heroes.can_front(hero):
			return "영웅이 없다"
		var from: String = w.chars[hero].at
		if w.is_mine(from) and Orders._ready_char(w, hero) == "":
			for to in w.neighbors(from):
				var t: String = to
				if w.is_mine(t) or Orders.can_attack(w, from, t) != "":
					continue
				var d := _attack_default(from)
				var st: Dictionary = d[0]
				if not hero in _fronts(st.leader, st.lieuts):
					continue
				var res := Orders.attack(w, from, t, st.leader, st.lieuts, int(st.troops), "direct")
				if res.get("ok", false):
					print("[왕복] %d년 %d월 %s → %s 직접 싸움 · 병사 %d" % [-w.year, w.month, w.pname(from), w.pname(t), int(st.troops)])
					direct_battle.emit(_scene_setup(res.attack, false, hero), {"kind": "attack", "attack": res.attack})
					return ""
		Turn.next_month(w)
	return "열여덟 달 동안 칠 곳이 없었다"
## 시험(--trip --trial 사람 [--hero 나설 사람]): 그 사람이 손님으로 온 것으로 치고 「말을 몰고 나간다」
func trip_trial(cid: String) -> String:
	_auto_events()
	if not w.chars.has(cid):
		return "그런 사람이 없다: " + cid
	w.chars[cid].merge({"status": "guest", "faction": "", "known": false}, true)
	w.guests.here = [{"cid": cid, "at": w.provs_of(w.player)[0], "how": "guest", "by": Game.arg_value("--hero", "")}]
	if Contest.kind(w, cid) != "duel":
		return "겨룰 무장이 아니다: " + cid
	gv.dlg_guest(w.guests.here[0])
	print("[왕복] 겨루러 나감: %s 對 %s · 이길 몫 %d%%" % [w.cname(gv.con.by), w.cname(cid), roundi(Contest.odds(w, gv.con.by, cid, "duel") * 100.0)])
	gv.con._ride()
	return ""


## 시험(--trip --march): 관중과 낙양을 얻은 봄의 판을 만들어 「동벌초」로 팽성에 직접 간다
func trip_march() -> String:
	_auto_events()
	acts.demo(2)
	refresh()
	var why := Acts.march_why(w)
	if why != "":
		return why
	var h := Acts.host(w)
	print("[왕복] 동벌초: %s · 떠나는 군사 %d · 함께 가는 제후 %d · 맡기면 %.2f" % [w.date_text(), int(h.n), h.guests.size(), Acts.auto_saved(w)])
	acts._go("direct")
	return ""


## 시험(--trip --finale [--hero id]): 결전을 청할 수 있는 판을 만들어 해하로 바로 간다
func trip_finale() -> String:
	_auto_events()
	_demo_rich()
	var hid := Game.arg_value("--hero", _hero_char())
	var no := Hegemon.can_finale(w)
	if no != "":
		return no
	print("[왕복] 해하로: %s · 승산 %d%%" % [w.cname(hid), roundi(Hegemon.finale_odds(w, 20) * 100.0)])
	heg._go_finale("direct", hid)
	return ""


## 시험(--trip --special 이름): 이름난 싸움 하나를 할 수 있는 판을 만들어 바로 싸우러 간다
func trip_special(id: String) -> String:
	_auto_events()
	var q := _set_special(id)
	if q.is_empty():
		return "그런 싸움이 없다: " + id
	if q.defending:
		print("[왕복] %s에서 지키는 이름난 싸움 「%s」 · 승산 %d%%" % [w.pname(q.to), id, roundi((1.0 - BattleCalc.odds(w, w.incoming[0])) * 100.0)])
		direct_battle.emit(_scene_setup(w.incoming[0], true, q.hero), {"kind": "defend", "i": 0})
		return ""
	var res := Orders.attack(w, q.from, q.to, q.hero, q.with, 20000, "direct")
	if not res.get("ok", false):
		return str(res.get("msg", "칠 수 없다"))
	print("[왕복] %s → %s 이름난 싸움 「%s」 · 승산 %d%%" % [w.pname(q.from), w.pname(q.to), id, roundi(BattleCalc.odds(w, res.attack) * 100.0)])
	direct_battle.emit(_scene_setup(res.attack, false, q.hero), {"kind": "attack", "attack": res.attack})
	return ""


## 시험: 이름난 싸움을 할 수 있는 판. 돌려줌 {defending, hero, from, to, with}
func _set_special(id: String) -> Dictionary:
	var s := {}
	for x in w.scen.get("special", []):
		if x.id == id:
			s = x
	if s.is_empty():
		return {}
	var hid: String = s.get("hero", ["hanxin"])[0]
	var to: String = s.to
	var with := ["caoshen", "guanying"]
	if s.has("flag"):
		w.flags[s.flag] = true
	if s.side == "defend":
		BattleCalc.change_owner(w, to, w.player)
		w.provs[to].troops = 22000
		w.provs[to].train = 70
		for cid in [hid] + with:
			w.chars[cid].at = to
		w.incoming = [{"faction": "chu", "from": "", "to": to, "leader": s.get("leader", ""), "lieuts": [], "troops": 24000, "train": 68, "road": "ford", "surprise": false, "trapped": false, "story": ""}]
		return {"defending": true, "hero": hid, "from": "", "to": to, "with": with}
	var from := ""
	for q in w.neighbors(to):
		if from == "" or w.is_mine(q):
			from = q
	if not w.is_mine(from):
		BattleCalc.change_owner(w, from, w.player)
	if s.has("foe") and w.owner(to) != s.foe:
		BattleCalc.change_owner(w, to, s.foe)
		w.provs[to].troops = 14000
	w.provs[from].troops = 26000
	w.provs[from].train = 66
	for cid in [hid] + with:
		w.chars[cid].at = from
		w.chars[cid].acted = false
	w.flags["open_" + to] = w.now() + 2
	return {"defending": false, "hero": hid, "from": from, "to": to, "with": with}


## 고를 사건만 역사대로 고른다(알림 사건은 소식 한 장에 남겨 둔다)
func _auto_choices() -> void:
	var guard := 0
	while guard < 20:
		guard += 1
		var qs := w.queue.filter(func(q): return q.choose)
		if qs.is_empty():
			return
		var e := Events.find(w, qs[0].id)
		var cs: Array = e.get("choices", [])
		var idx := 0
		for i in cs.size():
			if cs[i].get("history", false):
				idx = i
		Events.choose(w, qs[0].id, idx)


## 쌓인 사건을 역사대로 고르고 치운다
func _auto_events() -> void:
	var guard := 0
	while not w.queue.is_empty() and guard < 60:
		guard += 1
		var q: Dictionary = w.queue[0]
		if q.choose:
			var e := Events.find(w, q.id)
			var cs: Array = e.get("choices", [])
			var idx := 0
			for i in cs.size():
				if cs[i].get("history", false):
					idx = i
			Events.choose(w, q.id, idx)
		else:
			Events.ack(w, q.id)


## 그 땅을 골라 둔다(창 없이)
func quiet_select(pid: String) -> void:
	if w.provs.has(pid) and _dlg == null:
		_select(pid)


## 사진용: 북쪽을 다 얻고 제후 둘의 마음을 얻고 패왕이 지친 판
func _demo_rich() -> void:
	for pid in ["anyi", "jingxing", "handan", "lixia", "linzi"]:
		BattleCalc.change_owner(w, pid, w.player)
		w.provs[pid].troops = 14000
	for f in ["pengyue_ally", "yingbu_ally", "fanzeng_left"]:
		w.flags[f] = true
	for cid in ["yingbu"]:
		w.chars[cid].faction = w.player
		w.chars[cid].status = "active"
		w.chars[cid].at = "xingyang"
	w.chu_army.tired = 78.0
	w.chu_army.troops = 31000
	w.factions[w.player].grain = 90000
	for cid in ["hanxin", "pengyue"]:
		w.flags["promised_" + cid] = true
	refresh()


## 시험·사진에 쓸 적: 우리 땅과 맞닿은 적 땅 하나(한중은 진창의 옹, 형양은 외황의 초)
func _demo_foe() -> Dictionary:
	var cap := Events.capital(w, w.player)
	var best := {"faction": "yong", "from": "chencang", "to": cap, "leader": "zhaoben", "road": "old"}
	if w.chars.has("zhaoben"):
		return best
	for pid in w.provs_of(w.player):
		for q in w.neighbors(pid):
			var o: String = w.owner(q)
			var cs := w.chars_at(q, o)
			if o != w.player and w.at_war(w.player, o) and not cs.is_empty():
				return {"faction": o, "from": q, "to": pid, "leader": cs[0], "road": w.road(pid, q).get("kind", "plain")}
	# 장수가 하나도 없는 이웃뿐이면(사람을 다 모은 나라) 그 나라 임금을 세운다
	for pid in w.provs_of(w.player):
		for q in w.neighbors(pid):
			if w.owner(q) != w.player and w.lord(w.owner(q)) != "":
				return {"faction": w.owner(q), "from": q, "to": pid, "leader": w.lord(w.owner(q)), "road": w.road(pid, q).get("kind", "plain")}
	return best


## 사진용: 사건을 역사대로 넘기고(--map-months N이면 N달을 맡겨 흘려 보내고) 창 하나를 열어 둔다
func demo(kind: String, pid: String) -> void:
	quiet = true
	if is_instance_valid(_guide_node):
		_guide_node.queue_free()
	_guide_node = null
	_guide_at = -1
	if kind == "event":
		begin()
		return
	_auto_events()
	for i in int(Game.arg_value("--map-months", "0")):
		Turn.next_month(w)
		_auto_events()
		if w.ended != "":
			break
		if kind in ["end", "menu"]:
			w.save_month()          # 진 판의 되돌아가기 단추까지 보이게
	if not w.old and Game.arg_value("--act", "") != "":
		acts.demo(int(Game.arg_value("--act")))
	if pid != "" and w.provs.has(pid):
		sel = pid
		# 사진용: 이 땅에 시설을 세워 둔다(--map-fac farm,farm,market…, --map-wall 78)
		var fac := Game.arg_value("--map-fac", "")
		if fac != "":
			w.provs[pid].builds = Array(fac.split(",", false))
			w.provs[pid].slots = clampi(w.provs[pid].builds.size() + 1, 5, Rules.SLOTS_MAX)
			w.provs[pid].wall = float(Game.arg_value("--map-wall", str(w.provs[pid].wall)))
			w.provs[pid]["style"] = Game.arg_value("--map-style", "")
			w.provs[pid]["work"] = Game.arg_value("--map-work", "")
			w.provs[pid].pop = float(Game.arg_value("--map-pop", str(w.provs[pid].pop)))
	# 사진용: 사람이 많이 모인 나라(--map-people 명수, 도읍에 모아 둠)
	var seat := Events.capital(w, w.player)
	var many := int(Game.arg_value("--map-people", "0"))
	for cid in w.chars:
		if w.chars_of(w.player).size() >= many:
			break
		if w.chars[cid].faction != w.player and not w.is_lord(cid):
			w.chars[cid].merge({"faction": w.player, "status": "active", "at": seat, "acted": false, "loyalty": 70, "captor": ""}, true)
	# 사진용: 커진 나라의 숫자(--map-nums 돈,곡식,병사)
	var nums := Game.arg_value("--map-nums", "").split_floats(",", false)
	if nums.size() == 3:
		w.factions[w.player].gold = int(nums[0])
		w.factions[w.player].grain = int(nums[1])
		w.provs[w.provs_of(w.player)[0]].troops = int(nums[2])
	# 사진용: 할 일이 남은 수와 이 땅의 민심(--map-orders N, --map-heart N) — 명령 단추의 까닭 글씨를 보려고
	if Game.arg_value("--map-orders", "") != "":
		w.orders_left = int(Game.arg_value("--map-orders"))
	if sel != "" and Game.arg_value("--map-heart", "") != "":
		w.provs[sel].support = float(Game.arg_value("--map-heart"))
	# 사진용: 보물을 지닌 사람(--relics 사람id:보물id,…)과 찾아온 기연(--open 기연id,…)
	w.vault.append_array(Array(Game.arg_value("--vault", "").split(",", false)))
	for rr in Game.arg_value("--relics", "").split(",", false):
		var kv := String(rr).split(":")
		if kv.size() == 2 and w.chars.has(kv[0]):
			Encounters.give(w, kv[0], kv[1])
	for oid in Game.arg_value("--open", "").split(",", false):
		for q in w.provs_of(w.player):
			if Encounters.open_at(w, q).is_empty() and Encounters.find_open(w, oid).is_empty():
				Encounters.put(w, oid, q)
	# 사진용: 우리 땅을 노리는 적의 낌새(--omen 떠날 땅[,둘째 길의 땅] — 고른 땅이나 도읍으로)
	var oms := Game.arg_value("--omen", "").split(",", false)
	if not oms.is_empty():
		w.queue.clear()
		w.omens = [{"by": w.owner(oms[0]), "from": oms[0], "to": sel if sel != "" else seat, "with": [w.owner(oms[1]), oms[1]] if oms.size() > 1 else [], "need": 1.0, "made": w.now()}]
	# 사진용: 벼슬(--posts fill 알맞게 모두 · --posts advisor:zhangliang,…)
	for pp in Game.arg_value("--posts", "").split(",", false):
		if pp == "fill":
			Court.fill(w)
		else:
			Court.appoint(w, String(pp).get_slice(":", 0), String(pp).get_slice(":", 1))
	refresh()
	if sel != "":
		view.focus(sel)
	if Game.has_arg("--map-wide"):
		view.go_wide()
	# 사진용: 옆 칸을 맨 아래까지 내려 둔다(조작 안내 줄)
	if Game.has_arg("--side-end"):
		(func() -> void:
			for i in 3:
				await get_tree().process_frame
			(side.get_parent() as ScrollContainer).scroll_vertical = 99999).call()
	if Game.arg_value("--map-zoom", "") != "":
		view.goal_d = float(Game.arg_value("--map-zoom"))
	if Game.arg_value("--map-look", "") != "":
		# 사진용: 땅 위의 한 점을 가운데로(--map-look x,z)
		var lk := Game.arg_value("--map-look").split_floats(",")
		view.goal_t = Vector3(lk[0], 0.0, lk[1])
	view.snap()
	var cap := Events.capital(w, w.player)
	var at := sel if sel != "" and w.is_mine(sel) else cap
	var foe := _demo_foe()
	if kind == "sight":
		# 명물 들여다보기(--sight 땅)
		var sp := Game.arg_value("--sight", sel if sel != "" else cap)
		_select(sp)
		_dlg_sight(sp)
		view.snap()
		return
	if kind == "special":
		# 이름난 싸움의 창(--special 이름)
		var q := _set_special(Game.arg_value("--special", "anyi"))
		refresh()
		if q.defending:
			_dlg_defend(0)
		else:
			_attack_build(q.from, q.to, {"leader": q.hero, "lieuts": q.with, "troops": 20000}, 20000)
		return
	if kind.begins_with("event:"):
		var eid := kind.substr(6)
		if eid == "spy_caught":
			w.spy = {"from": foe.faction, "at": cap, "by": w.chars_at(cap, w.player)[0]}
		w.queue.append({"id": eid, "choose": Events.find(w, eid).has("choices")})
		_pump()
		return
	match kind:
		"court":
			court.dlg(Game.arg_value("--seat", "advisor"))
		"attack":
			var ts := _attack_targets(at)
			if not ts.is_empty():
				_dlg_attack(at, ts[0])
		"move":
			var ms := _move_targets(at)
			if not ms.is_empty():
				_dlg_move(at, ms[0])
		"scheme":
			for c in w.chars_of(foe.faction).slice(1, 2):
				w.agents[foe.faction] = w.now() + 5
			_dlg_scheme(sel, Game.arg_value("--kind", ""))
		"meet", "met":
			# 사진용: --meet 기연id, --pick 번호(met에서 고를 것)
			var mid := Game.arg_value("--meet", "shoe")
			w.meets.clear()
			Encounters.put(w, mid, w.provs_of(w.player)[0])
			if kind == "meet":
				_dlg_meet(mid, Game.arg_value("--join", ""))
			else:
				var pk := int(Game.arg_value("--pick", "0"))
				var who := Encounters.best_for(w, mid, Encounters.meet(mid).choices[pk])
				var rr := {}
				for _t in 40:
					w.meets.clear()
					w.met.erase(mid)
					Encounters.put(w, mid, w.provs_of(w.player)[0])
					rr = Encounters.go(w, mid, who, pk)
					if rr.get("success", false) == (Game.arg_value("--won", "1") == "1"):
						break
				_dlg_met(mid, rr)
		"recruit":
			# 사진용: --join 사람id,id 는 옥에 있는 포로로, --asker 는 설득하러 갈 사람
			for cid in Game.arg_value("--join", "").split(",", false):
				if w.chars.has(cid):
					w.chars[cid].at = at
					w.chars[cid].status = "captive"
					w.chars[cid].captor = w.player
			_dlg_recruit(Game.arg_value("--asker", ""))
		"reward":
			_dlg_reward()
		"mind":
			heg.dlg_mind()
		"march", "home":
			# 「동벌초」 창(--act 2와 함께)과 다녀온 뒤의 창
			if kind == "march":
				acts.dlg_march()
			else:
				acts.home(Acts.march(w, float(Game.arg_value("--saved", "0.5")), Game.arg_value("--grade", "을")))
		"card":
			# 막의 큰 글씨
			w.flags["act_card"] = w.act
			quiet = false
			acts.card()
		"lords", "fief", "finale":
			# 형양: 제후 창 · 땅을 약속하는 창(--join 사람id) · 해하 창. --rich면 다 갖춘 판으로
			if Game.has_arg("--rich"):
				_demo_rich()
			if kind == "lords":
				heg.dlg_lords()
			elif kind == "fief":
				heg._ask_promise(Game.arg_value("--join", "pengyue"))
			else:
				heg.dlg_finale()
		"note":
			# 창을 띄우지 않는 소식들의 본보기: 왼쪽 위의 쪽지(노림 · 약탈 · 패왕의 걸음)와 왼쪽 아래의 맡겨서 지켜 낸 싸움
			var nb: String = w.owner(foe.from)
			w.say(Raids.say(w, {"by": nb, "from": foe.from, "to": at, "with": [], "need": 1.0, "made": w.now()}), "omen")
			Raids.raid(w, at, nb)
			w.say("%s의 첩자가 %s 곳집에 불을 놓았다. (곡식 −800)" % [w.fname(nb), w.pname(at)], "omen")
			w.say("성벽을 넘던 첩자 하나를 더 잡았다.", "luck")
			_chron_mark = w.chronicle.size() - 4
			_small_mark = _chron_mark
			quiet = false
			_small_news()
			_held({"win": false, "att_faction": nb, "to": at, "def_leader": w.provs[at].governor, "att_leader": foe.leader, "def_start": 12400, "def_left": 10900, "att_start": 9800, "att_left": 4100})
		"raid":
			w.flags["pengyue_ally"] = true
			refresh()
			_start_pick("raid", "")
			for _i in maxi(1, int(Game.arg_value("--pick", "1"))):
				_cycle(1)
		"trade":
			_dlg_trade()
		"chronicle":
			_show_chronicle()
		"save":
			_dlg_save()
		"load":
			_dlg_load()
		"menu":
			_menu()
		"defend":
			# 형양에서 --by-lord면 패왕이 몸소
			if Hegemon.on(w) and Game.has_arg("--by-lord"):
				var h := w.chu_army
				w.incoming.append({"faction": "chu", "from": h.at, "to": at, "troops": int(h.troops), "train": float(h.train),
					"leader": w.lord("chu"), "lieuts": [], "road": "plain", "surprise": false, "chu_army": true, "vigor": Hegemon.vigor(w)})
			else:
				w.incoming.append({"faction": foe.faction, "from": foe.from, "to": foe.to, "troops": 9000, "train": 50.0,
					"leader": foe.leader, "lieuts": [], "road": foe.road, "surprise": false})
			phase = "defend"
			_pump()
		"end":
			Album.live = false
			var how := Game.arg_value("--how", "victory")
			w.queue.clear()
			Events.end_game(w, how, String(w.word("ends", {}).get(how, ["때를 놓쳤다"])[0]) + ".")
			_pump()
		"pick":
			_start_pick("attack", at)
		"cycle":
			# 키보드·패드 고르기: 오른쪽으로 두 번
			_cycle(1)
			_cycle(1)
		"pickcycle":
			_start_pick("attack", at)
			_cycle(1)
		"build":
			_dlg_build(at)
		"roster":
			if Game.arg_value("--tab", "") != "":
				gv.tab = Game.arg_value("--tab")
			_dlg_roster(Game.arg_value("--join", ""))
		"rumors":
			gv.dlg_rumors(at)
		"gifts":
			# 보물 창(--vault 보물,보물 · --sel 고른 보물 · --who 비출 사람)
			gifts.dlg(Game.arg_value("--sel", ""), Game.arg_value("--who", ""))
		"raze":
			w.provs[at].builds = ["farm", "farm", "market", "market", "inn"]
			w.provs[at].slots = 5
			gv._pick_style(at, "關", false)
		"guest":
			# 손님이 오는 장면(--join 사람id, --how guest|army|with)
			quiet = false
			var cid := Game.arg_value("--join", "zhouchang")
			w.chars[cid].merge({"status": "guest", "faction": "", "known": false}, true)
			var door := {"cid": cid, "at": at, "how": Game.arg_value("--how", "guest"), "by": Game.arg_value("--by", "")}
			if door.how == "free":          # 재야의 사람에게 우리가 찾아간 자리
				w.chars[cid].merge({"status": "free", "at": at}, true)
			else:
				w.guests.here = [door]
			if Game.has_arg("--advisor"):          # 책사를 앉힌다(빈 이름이면 비운다)
				w.posts.erase("advisor")
				Court.appoint(w, "advisor", Game.arg_value("--advisor", ""))
			w.chars[cid]["tries"] = int(Game.arg_value("--tries", "0"))
			_news_month = Game.has_arg("--fold") and Guests.ask(cid).is_empty()
			gv.dlg_guest(door)
			var go := Game.arg_value("--way", "")
			if Game.has_arg("--ended"):        # 겨룬 뒤의 창
				gv.con.demo(go)
			elif Game.has_arg("--way"):        # 겨루는 장면(--way talk 직접 하는 설전 · auto 맡긴 겨루기): 2.2초 뒤에 그 단추를 누른 것으로
				get_tree().create_timer(2.2).timeout.connect(func() -> void:
					gv.con._start(go == "talk")
					if Game.has_arg("--say"):          # --say 理|利|志|tool:보물 : 이어서 그렇게 받아친 것으로
						get_tree().create_timer(0.8).timeout.connect(func() -> void: gv.con._stage._give(Game.arg_value("--say", "理"))))
		"tale":
			var gov := Rules.valid_governor(w, at)
			for x in Guests.data().tales:
				if x.id == Game.arg_value("--tale", "three_lines"):
					w.tale = {"id": x.id, "at": at, "cid": gov if gov != "" and not w.is_lord(gov) else "xiaohe"}
			gv.dlg_tale()
		"found":
			var hid := w.chars.keys().filter(func(x): return w.chars[x].status == "wander")
			var cid := Game.arg_value("--join", "fanmu" if w.chars.has("fanmu") or hid.is_empty() else String(hid[0]))
			if w.chars.has(cid):
				w.chars[cid].status = "free"
				if not w.is_mine(w.chars[cid].at):
					w.chars[cid].at = at
				_dlg_found(cid)
		"guide":
			# 첫 달 길잡이(--map-sel이면 다음 단계, --map-months 1이면 마지막)
			quiet = false
			_guide()
		"persuade":
			# 설득 장면(--join 사람id, --won 0이면 거절)
			var cid := Game.arg_value("--join", "chenping")
			var yes := Game.arg_value("--won", "1") == "1"
			w.chars[cid].at = at
			if yes:
				w.chars[cid].faction = w.player
				w.chars[cid].status = "active"
				w.chars[cid].loyalty = 66
			_dlg_persuade(Game.arg_value("--asker", "liubang"), cid, 0.62, yes, false)
		"report":
			var hz: bool = w.chars.has("zhangping")
			_dlg_battle_report({"win": true, "att_faction": w.player, "def_faction": foe.faction, "to": foe.from, "att_start": 18000, "att_left": 14200,
				"def_start": 12000, "def_left": 3100, "att_leader": "hanxin", "def_leader": "zhangping" if hz else foe.leader, "captured": ["zhangping" if hz else foe.leader], "killed": ["neishibao"] if hz else [], "fled": ["zhaoben"] if hz else [],
				"feat": "갑", "feat_text": "함께 싸운 장수의 공 +3 · 사로잡은 장수가 마음을 연다(등용 +15%) · 이웃 성의 적 장수 3명이 흔들린다(충성 −6)"})
		"talk":
			_camp_talk(Game.arg_value("--talk", "dog"))
		"endmonth", "visit":
			# 실제로 '달을 넘긴다'를 누른 것처럼(쪽지 → 소식 순서 확인용). visit은 먼저 땅마다 시설 하나씩 짓기 시작한다
			if kind == "visit":
				for q in w.provs_of(w.player):
					for k in ["inn", "farm", "market"]:
						if Orders.can_build(w, q, k) == "":
							Orders.build(w, q, k)
							break
				view.sync()
			quiet = false
			sel = ""
			_end_month()
		"facility":
			if not w.provs[at].builds.is_empty():
				_dlg_facility(at, 0)
		"join":
			# 떠돌던 인재 하나가 들어온다(--join 사람id, 없으면 왕릉)
			var cid := Game.arg_value("--join", "wangling")
			if w.chars.has(cid):
				w.chars[cid].at = at
				Events.join(w, cid, 70)
			_pump()
		"news", "fx":
			# 한 달을 넘긴다: 지을 수 있는 곳에 시설 하나씩 짓고, 소식 한 장(news) 또는 지도 위 숫자·도장(fx)
			for q in w.provs_of(w.player):
				for k in ["inn", "farm", "market"]:
					if Orders.can_build(w, q, k) == "":
						Orders.build(w, q, k)
						break
			_chron_mark = w.chronicle.size()
			Turn.end_month(w)
			Turn.finish_month(w)
			_auto_choices()
			_month_fx()
			_news_month = kind == "news"
			sel = ""
			_pump()


# ---------- 이동 ----------
func _dlg_move(from: String, to: String) -> void:
	_chips_at.clear()
	var st := {"cids": [], "troops": 0}
	_move_build(from, to, st)


func _move_build(from: String, to: String, st: Dictionary) -> void:
	var v := _dialog("이동", 980, _close_dialog)
	var far := 0 if w.old else maxi(0, Orders.trip_months(w, from, to))
	v.add_child(_rich("[b]%s[/b] → [b]%s[/b]%s" % [w.pname(from), w.pname(to), "  [color=#B3261E]가는 데 %d달[/color]" % far if far > 0 else ""], 28))
	v.add_child(_lbl("데려갈 장수" if far == 0 else "보낼 장수 — 먼 길은 장수만 간다. 병사는 한 번에 이웃 땅까지만 옮긴다", 22, Game.INK3))
	var cf := _chip_area(v, 394.0, "move")
	for cid in _ready_chars_at(from):
		if far > 0 and w.is_lord(cid):
			continue                    # 임금은 나라를 비우지 못한다
		var c: String = cid
		cf.add_child(_face_chip(cid, w.cname(cid), cid in st.cids, func() -> void:
			if c in st.cids:
				st.cids.erase(c)
			else:
				st.cids.append(c)
			_move_build(from, to, st)))
	if far > 0:
		v.add_child(_lbl("가는 동안은 어느 땅의 일도 싸움도 맡지 못한다. 닿으면 소식으로 알린다.", 22, Game.INK3, null, 900))
		var fh := _hbox(v, 14)
		fh.add_child(_btn("떠난다", func() -> void:
			_do(Orders.travel(w, from, to, st.cids)), 220))
		fh.add_child(_btn("그만둔다", _close_dialog, 200))
		_focus_first(fh)
		return
	var tl := _lbl("", 26, Game.INK, Game.font_bold)
	v.add_child(tl)
	var sl := HSlider.new()
	sl.min_value = 0
	sl.max_value = int(w.provs[from].troops)
	sl.step = 500
	sl.value = int(st.troops)
	sl.custom_minimum_size = Vector2(900, 36)
	v.add_child(sl)
	var tip := court.strip(v, 900)
	var upd := func() -> void:
		st.troops = int(sl.value)
		court.tell(tip, Advice.on_move(w, from, to, int(st.troops)))
		tl.text = "병사 %s명   (%s에 남는 병사 %s)" % [Rules.fmt(int(st.troops)), w.pname(from), Rules.fmt(int(w.provs[from].troops) - int(st.troops))]
	sl.value_changed.connect(func(_x: float) -> void: upd.call())
	upd.call()
	v.add_child(_lbl("옮긴 장수는 이번 달에 더 움직이지 못한다." + ("" if Raids.rush(w, to).is_empty() else " 적이 노리는 땅으로 보내는 첫 군사는 할 일을 쓰지 않는다."), 22, Game.INK3, null, 900))
	var h := _hbox(v, 14)
	h.add_child(_btn("옮긴다", func() -> void:
		_do(Orders.move(w, from, to, st.cids, int(st.troops)))
		_select(to), 220))
	h.add_child(_btn("그만둔다", _close_dialog, 200))
	_focus_first(h)


# ---------- 인재 ----------
func _dlg_search(pid: String) -> void:
	var v := _dialog("인재 찾기 — " + w.pname(pid), 980, _close_dialog)
	v.add_child(_lbl("장수 한 명을 %s 보내 숨은 사람과 재물을 찾는다. 보낸 장수는 그 땅에 머문다(태수가 없으면 태수가 된다)." % World.ro(w.pname(pid)), 24, Game.INK2, null, 900))
	var sv := _scroll(v, 520)
	var cands := _ready_chars().filter(func(x): return not w.is_lord(x))
	cands.sort_custom(func(a, b): return int(w.chars[a]["int"]) + int(w.chars[a].cha) > int(w.chars[b]["int"]) + int(w.chars[b].cha))
	if cands.is_empty():
		sv.add_child(_lbl("이번 달 보낼 수 있는 장수가 없다(다른 일을 맡았거나 왕뿐이다).", 24, Game.INK3, null, 900))
	for cid in cands:
		var c: Dictionary = w.chars[cid]
		var p := clampf(0.35 + float(int(c["int"]) + int(c.cha)) / 400.0, 0.0, 1.0)
		var h := _hbox(sv, 12)
		var who: String = cid
		h.add_child(_face(cid, 64))
		var b := _btn("%s 보낸다" % c.name, func() -> void:
			var res := Orders.search(w, who, pid)
			if res.get("ok", false) and res.has("found"):
				_close_dialog()
				_dlg_found(String(res.found))
			else:
				_do(res, true, who), 260)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
		var away := "" if c.at == pid else " · 지금 %s" % w.pname(c.at)
		var il := _lbl("지%d 매%d · 찾는 솜씨 %s%s" % [int(c["int"]), int(c.cha), _pct(p), away], 22, Game.INK2)
		il.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(il)
	v.add_child(_lbl("숨은 사람이 있는지는 가 봐야 안다. 숨은 사람이 없으면 재물이라도 찾을 때가 있다.", 22, Game.INK3, null, 900))
	v.add_child(_btn("그만둔다", _close_dialog, 200))
	_focus_first(v)


func _dlg_recruit(recruiter: String = "") -> void:
	var ready := _ready_chars()
	ready.sort_custom(func(a, b): return int(w.chars[a].cha) > int(w.chars[b].cha))
	if recruiter == "" or not (recruiter in ready):
		_chips_at.clear()
		recruiter = ready[0] if not ready.is_empty() else ""
	var v := _dialog("등용", 1080, _close_dialog)
	v.add_child(_lbl("설득하러 갈 사람", 22, Game.INK3))
	var rf := _chip_area(v, 196.0, "asker")
	for cid in ready:
		var c: String = cid
		rf.add_child(_face_chip(cid, "%s 매%d" % [w.cname(cid), int(w.chars[cid].cha)], cid == recruiter, func() -> void: _dlg_recruit(c)))
	if ready.is_empty():
		rf.add_child(_lbl("이번 달 움직일 수 있는 장수가 없다 — 다음 달에 다시 오자.", 22, Game.INK3))
	court.strip(v, 1000, Advice.on_recruit(w, recruiter))
	_hline(v)
	var sv := _scroll(v, court.room(480))
	var people := Orders.recruitable(w)
	if people.is_empty():
		sv.add_child(_lbl("지금 등용할 사람이 없다.\n소문의 사람은 바라는 것이 차면 스스로 찾아온다. 싸움에서 적장을 사로잡으면 여기에 나온다.", 24, Game.INK3, null, 980))
	for t in people:
		var c: Dictionary = w.chars[t]
		var trow := _hbox(sv, 20)
		trow.add_child(_face(t, 132, Game.INK if c.status != "captive" else Game.HAN, 3))
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		trow.add_child(box)
		var where := "포로 · %s" % w.pname(c.at) if c.status == "captive" else "재야 · %s" % w.pname(c.at)
		var orig := (" · 옛 " + w.fname(c.orig)) if c.orig != "" and c.orig != w.player and w.factions.has(c.orig) else ""
		box.add_child(_rich("[b]%s[/b] %s  [color=#6B645B]%s%s · 무%d 지%d 정%d 매%d · 의리 %d[/color]" % [c.name, c.hanja, where, orig, int(c["str"]), int(c["int"]), int(c.pol), int(c.cha), int(c.gi)], 24))
		var sk: String = w.scen.skills.get(c.skill, {}).get("name", "") if c.skill != "" else ""
		if sk != "":
			box.add_child(_lbl("특기 %s — %s" % [sk, w.scen.skills[c.skill].desc], 20, Color("#2F6F62"), null, 820))
		var pal: String = Orders.BONDS.get(t, "")
		if pal in ready:
			box.add_child(_lbl("%s의 벗 — %s 가면 마음이 크게 움직인다(+%s)" % [w.cname(pal), World.i_ga(w.cname(pal)), _pct(Orders.BOND_RECRUIT)], 20, Game.HAN, null, 820))
		var h := _hbox(box, 10)
		var tt: String = t
		if recruiter != "":
			var p := Orders.recruit_chance(w, recruiter, t)
			var full := "이번 달 할 일을 다 썼다" if w.orders_left <= 0 else ""
			var ck := Orders.contest(w, recruiter, t)
			var sec := Contest.seconds(w, t, ck, true) if ck != "" else []
			if not sec.is_empty():
				h.add_child(_btn("%s 겨루러 간다 (%s)" % ["창으로" if ck == "duel" else "말로", w.cname(sec[0])], func() -> void: _call_on(tt), 330, full))
			else:
				h.add_child(_btn("등용한다 (%s)" % _pct(p), func() -> void: _persuade(recruiter, tt, p), 240, full))
			if pal in ready and pal != recruiter:
				var pp := Orders.recruit_chance(w, pal, t)
				h.add_child(_btn("벗 %s 간다 (%s)" % [World.i_ga(w.cname(pal)), _pct(pp)], func() -> void: _persuade(pal, tt, pp), 280, full))
		if c.status == "captive":
			h.add_child(_btn("풀어 준다", func() -> void: _do(Orders.release(w, tt)), 180))
			h.add_child(_btn("벤다", func() -> void: _do(Orders.execute(w, tt)), 140))
		_hline(sv, 0.15)
	v.add_child(_lbl("등용은 할 일 하나를 쓴다. 풀어 주기·베기는 공짜(풀어 주면 민심이 조금 오르고, 베면 의리 높은 장수들이 언짢아한다).", 21, Game.INK3, null, 1000))
	v.add_child(_btn("닫기", _close_dialog, 200))
	_focus_first(v)


## 재야의 무장 · 문관에게 찾아가 겨루는 창(손님 창과 같은 창)
func _call_on(target: String, by: String = "") -> void:
	gv.dlg_guest({"cid": target, "at": w.chars[target].at, "how": "free", "by": by})


## 설득 장면: 왼쪽 우리 사람이 말을 걸고, 오른쪽 사람이 대답한다. 단추를 누르면 바로 대답을 듣는다.
func _persuade(recruiter: String, target: String, chance: float) -> void:
	if Orders.contest(w, recruiter, target) != "":
		_call_on(target, recruiter)
		return
	var was_captive: bool = w.chars[target].status == "captive"
	var res := Orders.recruit(w, recruiter, target)
	if not res.get("ok", false):
		_do(res)
		return
	var won: bool = res.get("joined", "") != ""
	w.joined.erase(target)       # 이 창이 합류 장면을 대신한다
	refresh()
	_dlg_persuade(recruiter, target, chance, won, was_captive)


func _dlg_persuade(recruiter: String, target: String, chance: float, won: bool, was_captive: bool) -> void:
	var ask := _ask_key(recruiter, target)
	var asker := recruiter if Game.voice_text(recruiter, ask) != "" or Lords.on(w) else "liubang"
	var v := _dialog("", 1500)
	var row := _hbox(v, 26)
	row.add_child(_bust_named(asker, 340, 442, true))
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 14)
	mid.custom_minimum_size = Vector2(680, 442)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(mid)
	var tb := _bust_named(target, 340, 442)
	row.add_child(tb)
	mid.add_child(_lbl("%s에서 — %s 설득한다" % [w.pname(w.chars[target].at), World.eul(w.cname(target))], 24, Game.INK3))
	_quote(mid, asker, ask, 30, 680, "" if Game.voice_text(asker, ask) != "" else "우리와 함께 가시지요. 이 손을 잡으시겠소?")
	var ans := VBoxContainer.new()
	ans.add_theme_constant_override("separation", 12)
	ans.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_child(ans)
	var wait := _lbl("%s 잠시 말이 없다…   (넘어올 가능성 %s)" % [World.i_ga(w.cname(target)), _pct(chance)], 24, Game.INK3)
	ans.add_child(wait)
	var foot := _hbox(v, 16)
	foot.alignment = BoxContainer.ALIGNMENT_END
	var ok := _btn("대답을 듣는다", func() -> void: pass, 280)
	foot.add_child(ok)
	ok.call_deferred("grab_focus")
	var root := _dlg
	var st := {"open": false}
	var show_answer := func() -> void:
		if st.open or root != _dlg or not is_instance_valid(ans):
			return
		st.open = true
		wait.queue_free()
		_persuade_answer(ans, tb, recruiter, target, won, was_captive)
		ok.text = "반갑다" if won else "다음에 다시"
	ok.pressed.connect(func() -> void:
		if not st.open:
			Game.voice_stop()
			show_answer.call()
			return
		_close_dialog()
		_pump())
	Game.voice(asker, ask, 3)
	_say_now = [asker, ask]
	_mark_bars()
	if Game.voice_playing():
		_after_voice = show_answer
	else:
		get_tree().create_timer(1.7).timeout.connect(show_answer)


## 목소리가 끝나면 할 일(설득 장면의 대답)
var _after_voice := Callable()


func _ask_key(recruiter: String, target: String) -> String:
	if Orders.is_bond(recruiter, target) and Game.voice_text(recruiter, "recruit_friend") != "":
		return "recruit_friend"
	# 유방은 두 가지 말을 번갈아
	if recruiter == "liubang" and hash(target) % 2 == 1:
		return "recruit2"
	return "recruit"


func _persuade_answer(ans: VBoxContainer, tb: Control, recruiter: String, target: String, won: bool, was_captive: bool) -> void:
	var key := "join" if won else "refuse"
	# 벗에게만 하는 대답이 있는 사람(종리매)은, 다른 사람이 오면 다르게 말한다
	if not Orders.is_bond(recruiter, target) and Game.voice_text(target, key + "2") != "":
		key += "2"
	# 대답을 따로 써 두지 않은 사람(적에게 넘어갔다 돌아온 우리 장수 등): 들면 늘 하던 말, 아니면 말없이
	if Game.voice_text(target, key) == "":
		key = _sig(target) if won else ""
	_quote(ans, target, key, 32, 680, "……" if key == "" else "")
	_say_now = [target, key]
	if key != "":
		Game.voice(target, key, 3)
	_mark_bars()
	if won:
		var c: Dictionary = w.chars[target]
		var rc := _roster_count()
		var sk: Dictionary = w.scen.skills.get(c.skill, {}) if c.skill != "" else {}
		var info := "[b][color=#B3261E]%s %s에 들었다![/color][/b]   모인 사람 [b]%d[/b] / %d" % [World.i_ga(c.name), w.us(), rc[0], rc[1]]
		info += "\n무력 [b]%d[/b] · 지략 [b]%d[/b] · 정치 [b]%d[/b] · 매력 [b]%d[/b] · 충성 [b]%d[/b]" % [int(c["str"]), int(c["int"]), int(c.pol), int(c.cha), int(c.loyalty)]
		if not sk.is_empty():
			info += "\n특기 [b][color=#2F6F62]%s[/color][/b] — %s" % [sk.get("name", ""), sk.get("desc", "")]
		var use := _join_use(target)
		if use != "":
			info += "\n[color=#B3261E][b]쓸모[/b][/color]  " + use
		ans.add_child(_rich(info, 23, 680))
		_stamp_on(tb, "登用")
		Game.sfx("gong", -8.0)
	else:
		var pal: String = Orders.BONDS.get(target, "")
		var hint := "옥에 두고 다음 달에 다시 권할 수 있다." if was_captive else "매력이 높은 사람을 보내면 더 잘 통한다. 다음 달에 다시 권할 수 있다."
		if pal != "" and pal != recruiter and w.chars.has(pal) and w.chars[pal].faction == w.player:
			hint = "벗인 %s 가면 마음이 크게 움직인다. 다음 달에 다시 권할 수 있다." % World.i_ga(w.cname(pal))
		ans.add_child(_rich("[color=#6B645B]거절당했다. %s[/color]" % hint, 23, 680))
		Game.sfx("drum_0", -12.0)


## 그림 위에 붉은 도장을 쾅 찍는다
func _stamp_on(host: Control, text: String) -> void:
	var s := _lbl(text, 54, Game.PAPER, Game.font_title, 0.0, HORIZONTAL_ALIGNMENT_CENTER)
	s.add_theme_stylebox_override("normal", _flat(Color(Game.HAN, 0.94), Color(Game.PAPER, 0.9), 3, 12, 2))
	s.top_level = true
	s.z_index = 5
	host.add_child(s)
	s.reset_size()
	s.pivot_offset = s.size / 2.0
	s.modulate.a = 0.0
	var tw := s.create_tween()
	tw.tween_interval(0.25)
	tw.tween_callback(func() -> void:
		s.global_position = host.global_position + Vector2(host.size.x - s.size.x - 6.0, 300.0)
		s.rotation = -0.12
		s.scale = Vector2(2.4, 2.4)
		s.modulate.a = 1.0)
	tw.tween_property(s, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: Game.sfx("drum_1", -5.0))


## 상 주기: 충성이 낮은 사람부터 늘어놓고 여럿을 한꺼번에 고른다. 할 일을 쓰지 않는다.
## picked가 비어 있으면(처음 열 때) 충성 60 아래를 돈이 닿는 데까지 미리 골라 둔다.
func _dlg_reward(picked: Array = [], fresh: bool = true) -> void:
	var cs := w.chars_of(w.player).filter(func(x): return not w.is_lord(x))
	cs.sort_custom(func(a, b): return int(w.chars[a].loyalty) < int(w.chars[b].loyalty))
	var can := cs.filter(func(x): return int(w.chars[x].get("rewarded", 0)) != w.now() and int(w.chars[x].loyalty) < 100)
	var most := w.gold() / Rules.REWARD_GOLD
	var under := func(lim: int) -> Array:
		return can.filter(func(x): return int(w.chars[x].loyalty) < lim).slice(0, most)
	if fresh:
		_chips_at.erase("reward")
		picked = under.call(60)
	var v := _dialog("", 1240, _close_dialog)
	var head := _hbox(v, 18)
	head.add_child(_lbl("상 주기", 56, Game.INK, Game.font_brush))
	var hl := _rich("한 사람에 %d금 · 한 달에 한 번 · [b][color=#2F6F62]할 일을 쓰지 않는다[/color][/b]" % Rules.REWARD_GOLD, 24, 700)
	hl.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(hl)
	var qf := _hbox(v, 10)
	for q in [["충성 60 아래", 60], ["80 아래", 80], ["모두", 101]]:
		var ids: Array = under.call(int(q[1]))
		qf.add_child(_btn("%s %d명" % [q[0], ids.size()], func() -> void: _dlg_reward(ids, false), 0, "고를 사람이 없다" if ids.is_empty() else ""))
	qf.add_child(_btn("고른 것 지우기", func() -> void: _dlg_reward([], false), 0, "" if not picked.is_empty() else "고른 사람이 없다"))
	court.strip(v, 1160, Advice.on_reward(w))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	sc.custom_minimum_size.y = minf(560.0, 84.0 * ceili(cs.size() / 2.0) + 4.0)
	v.add_child(sc)
	_keep_chips_at(sc, "reward")
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 8)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(g)
	if cs.is_empty():
		g.add_child(_lbl("상을 줄 장수가 없다.", 24, Game.INK3))
	for cid in cs:
		var c: Dictionary = w.chars[cid]
		var who: String = cid
		var on: bool = cid in picked
		var why := "" if cid in can else ("이번 달에 받았다" if int(c.get("rewarded", 0)) == w.now() else "충성이 가득하다")
		var b := Button.new()
		b.custom_minimum_size = Vector2(580, 76)
		b.disabled = why != ""
		var line := Game.HAN if on else Color(Game.INK4, 0.7)
		b.add_theme_stylebox_override("normal", _flat(Color("#F3E4C6") if on else Color(Game.PAPER, 0.6), line, 3 if on else 1, 8, 4))
		b.add_theme_stylebox_override("hover", _flat(Color("#F3E4C6"), Game.GOLD, 3, 8, 4))
		b.add_theme_stylebox_override("pressed", _flat(Color("#EBD7AE"), Game.GOLD, 3, 8, 4))
		b.add_theme_stylebox_override("focus", _flat(Color(0, 0, 0, 0), Game.GOLD, 3, 8, 4))
		b.add_theme_stylebox_override("disabled", _flat(Color(Game.INK4, 0.16), Color(Game.INK4, 0.4), 1, 8, 4))
		var h := HBoxContainer.new()
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
		h.add_theme_constant_override("separation", 12)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		h.add_child(_face(cid, 64))
		var loy := int(c.loyalty)
		var up := "" if why != "" else ("  →  [color=#2F6F62][b]%d[/b][/color]" % (loy + Orders.reward_gain(w, cid)) if on else "")
		var tail := why if why != "" else ("야심 %d" % int(c.amb) if int(c.amb) > 50 else "")
		if Turn.betray_chance(c) > 0.0:
			tail = "[color=#B3261E]떠날 마음을 품었다[/color]"
		var r := _rich("[b]%s[/b]   충성 [color=%s][b]%d[/b][/color]%s\n[color=#6B645B]%s%s[/color]" % [c.name, _col_hex(_loy_col(loy)), loy, up, w.pname(c.at), " · " + tail if tail != "" else ""], 22, 400)
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(r)
		var ck := _lbl("✓" if on else "", 40, Game.HAN, Game.font_bold, 36)
		ck.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ck)
		b.pressed.connect(func() -> void:
			Game.sfx("ui_move", -10.0)
			var nx := picked.duplicate()
			if on:
				nx.erase(who)
			elif nx.size() < most:
				nx.append(who)
			else:
				_toast("돈이 모자란다(%d명까지)" % most, true)
				return
			_focus_key = who
			_dlg_reward(nx, false))
		if _focus_key == who:
			b.call_deferred("grab_focus")
		g.add_child(b)
	_focus_key = ""
	var row := _hbox(v, 14)
	row.alignment = BoxContainer.ALIGNMENT_END
	var ml := _rich("가진 돈 [b]%s[/b]금" % Rules.fmt(w.gold()), 24, 260)
	ml.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ml)
	if not w.vault.is_empty():
		row.add_child(_btn("보물을 건넨다 (%d)" % w.vault.size(), func() -> void: gifts.dlg(), 250))
	row.add_child(_btn("닫기", _close_dialog, 180))
	var go := _btn("%d명에게 상을 준다 (−%s금)" % [picked.size(), Rules.fmt(picked.size() * Rules.REWARD_GOLD)] if not picked.is_empty() else "받을 사람을 고른다",
		func() -> void:
			var res := Orders.reward(w, picked)
			_do(res, true, picked[0]), 420, "" if not picked.is_empty() else "받을 사람을 고른다")
	row.add_child(go)
	if fresh and not go.disabled:
		go.call_deferred("grab_focus")
	elif fresh:
		_focus_first(v)


## 창을 다시 그린 뒤 눌렀던 단추로 돌아갈 이름
var _focus_key := ""


# ---------- 곡식 사고팔기 ----------
## 한 해 곡식값 흐름과 지금 값, 사고파는 단추. 할 일을 쓰지 않는다.
func _dlg_trade() -> void:
	var v := _dialog("", 1120, _close_dialog)
	var head := _hbox(v, 18)
	head.add_child(_lbl("곡식 사고팔기", 56, Game.INK, Game.font_brush))
	var hl := _rich("[b][color=#2F6F62]할 일을 쓰지 않는다[/color][/b]", 24, 400)
	hl.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(hl)
	var buy := Rules.grain_cost(w, 1000)
	var sell := Rules.grain_worth(w, 1000)
	var use := Rules.grain_use(w, w.player)
	var gin := Rules.grain_income_of(w, w.player)
	var left := Rules.trade_left(w)
	var mid := _hbox(v, 26)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	lv.custom_minimum_size.x = 430
	mid.add_child(lv)
	lv.add_child(_rich("1,000석  살 때 [b][color=#B3261E]%d금[/color][/b] · 팔 때 [b][color=#2F6F62]%d금[/color][/b]" % [buy, sell], 27, 430))
	var tr := Rules.trader(w)
	if tr != "":
		lv.add_child(_rich("[color=#6B645B]장사하던 [b]%s[/b] 나서서 값을 잘 받는다.[/color]" % World.i_ga(w.cname(tr)), 21, 430))
	var months := ""
	if gin < use:
		months = "  [color=#B3261E](%d달이면 바닥난다)[/color]" % maxi(0, w.grain() / maxi(1, use - gin))
	lv.add_child(_rich("곡식 [b]%s[/b]석 · 돈 [b]%s[/b]금" % [Rules.fmt(w.grain()), Rules.fmt(w.gold())], 24, 430))
	lv.add_child(_rich("한 달에 +%s, 병사가 −%s%s" % [Rules.fmt(gin), Rules.fmt(use), months], 22, 430))
	lv.add_child(_rich("이번 달에 더 사고팔 수 있는 양 [b]%s[/b]석\n[color=#6B645B]시장을 지을수록 늘어난다.[/color]" % Rules.fmt(left), 22, 430))
	mid.add_child(_grain_chart(Vector2(600, 262)))
	court.strip(v, 1040, Advice.on_trade(w))
	_hline(v)
	for mode in [1, -1]:
		var row := _hbox(v, 10)
		var tl := _lbl("산다" if mode > 0 else "판다", 30, Game.HAN if mode > 0 else Color("#2F6F62"), Game.font_bold, 80)
		tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(tl)
		var top_n := left
		if mode > 0:
			while top_n > 0 and Rules.grain_cost(w, top_n) > w.gold():
				top_n -= Orders.TRADE_STEP
		else:
			top_n = mini(left, w.grain() / Orders.TRADE_STEP * Orders.TRADE_STEP)
		var ns := [1000, 3000, 5000, 10000]
		if not top_n in ns and top_n > 0:
			ns = ns.filter(func(x): return x < top_n)
			ns.append(top_n)
		for n in ns.slice(maxi(0, ns.size() - 5)):
			var nn: int = n * mode
			var gold := Rules.grain_cost(w, n) if mode > 0 else Rules.grain_worth(w, n)
			row.add_child(_btn("%s석\n%s%s금" % [Rules.fmt(n), "−" if mode > 0 else "+", Rules.fmt(gold)], func() -> void:
				var res := Orders.trade_grain(w, nn)
				if res.ok:
					Game.sfx("coin", -4.0)
				refresh()
				_toast(res.msg, not res.ok)
				_dlg_trade(), 186, Orders.can_trade(w, nn)))
	var foot := _hbox(v, 12)
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_child(_btn("닫기", func() -> void:
		_close_dialog()
		refresh(), 220))
	_focus_first(v)


## 한 해 곡식값: 지난 여섯 달(먹선)과 앞으로 다섯 달의 보통 값(점선). 지금 달에 붉은 점.
func _grain_chart(sz: Vector2) -> Control:
	var c := Control.new()
	c.custom_minimum_size = sz
	var now := w.now()
	c.draw.connect(func() -> void:
		var r := Rect2(Vector2(58, 14), sz - Vector2(80, 84))
		var lo := 35.0
		var hi := 95.0
		c.draw_rect(Rect2(Vector2.ZERO, sz), Color(Game.INK4, 0.16))
		for y in [40, 60, 80]:
			var py: float = r.end.y - (y - lo) / (hi - lo) * r.size.y
			c.draw_line(Vector2(r.position.x, py), Vector2(r.end.x, py), Color(Game.INK4, 0.5), 1.0)
			c.draw_string(Game.font_body, Vector2(6, py + 7), "%d금" % y, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Game.INK3)
		var pts := PackedVector2Array()
		for k in 12:
			var t := now - 6 + k
			var p := Rules.grain_price(w, t) if k <= 6 else Rules.GRAIN_PRICE * float(Rules.GRAIN_SEASON[posmod(t - 1, 12)])
			var x := r.position.x + r.size.x * k / 11.0
			pts.append(Vector2(x, r.end.y - (p - lo) / (hi - lo) * r.size.y))
			var mm := posmod(t - 1, 12) + 1
			c.draw_string(Game.font_bold if k == 6 else Game.font_body, Vector2(x - 22, r.end.y + 26), "%d월" % mm, HORIZONTAL_ALIGNMENT_CENTER, 44, 18, Game.HAN if k == 6 else Game.INK3)
		for k in 11:
			if k < 6:
				c.draw_line(pts[k], pts[k + 1], Game.INK, 3.5, true)
			else:
				c.draw_dashed_line(pts[k], pts[k + 1], Game.INK3, 2.5, 9.0)
		c.draw_circle(pts[6], 8.0, Game.HAN)
		c.draw_string(Game.font_body, Vector2(r.position.x - 10, sz.y - 12), "먹선은 지난 값, 점선은 여느 해의 값. 가을걷이 뒤가 싸고 초여름이 비싸다.", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Game.INK3))
	return c


# ---------- 계략 ----------
func _dlg_scheme(ctx_pid: String, kind: String = "", plotter: String = "") -> void:
	var ctx_enemy := w.provs.has(ctx_pid) and not w.is_mine(ctx_pid)
	var ready := _ready_chars()
	if kind == "":
		kind = "rumor" if ctx_enemy else "discord"
		if w.flags.has("plan_chencang") and not ready.is_empty() and Orders.can_scheme(w, "plank", ready[0], "") == "":
			kind = "plank"
	var targets := _scheme_targets(kind, ctx_pid)
	# 그 꾀를 가장 잘 낼 사람부터(첫 대상을 두고 잰 가능성, 같으면 능력)
	var st := Orders.scheme_stat(kind)
	var worth := func(x: String) -> float:
		return (Orders.scheme_chance(w, kind, x, targets[0]) if not targets.is_empty() else 0.0) * 1000.0 + float(w.chars[x][st])
	ready.sort_custom(func(a, b): return float(worth.call(a)) > float(worth.call(b)))
	if plotter == "" or not (plotter in ready):
		_chips_at.clear()
		plotter = ready[0] if not ready.is_empty() else ""
	var v := _dialog("", 1200, _close_dialog)
	var head := _hbox(v, 18)
	head.add_child(_lbl("계략", 56, Game.INK, Game.font_brush))
	var left := _lbl("돈 %s · 이번 달 할 일 %d" % [Rules.fmt(w.gold()), w.orders_left], 22, Game.INK3)
	left.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(left)
	var sch: Dictionary = w.scen.get("schemes", {})
	for g in SCHEME_GROUPS:
		var gh := _hbox(v, 8)
		var gl := _lbl(g[0], 22, Game.INK3, Game.font_bold)
		gl.custom_minimum_size = Vector2(92, 0)
		gl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		gh.add_child(gl)
		for k in g[1]:
			if not sch.has(k):
				continue
			var kk: String = k
			gh.add_child(_chip("%s %d금" % [sch[k].name, int(sch[k].cost)], k == kind, func() -> void: _dlg_scheme(ctx_pid, kk)))
	var ds := _hbox(v, 0)
	ds.add_child(_lbl(sch[kind].desc, 23, Game.INK2, null, 1120))
	var names := {"str": "무력", "int": "지략", "cha": "매력"}
	v.add_child(_rich("[color=#6B645B]꾀를 낼 사람 —[/color] [b]%s[/b][color=#6B645B]을 본다 · ★ 도움이 되는 특기[/color]" % names[st], 22, 1120))
	var pf := _chip_area(v, 134.0, "plot")
	for cid in ready:
		var c: String = cid
		var mark := " ★" if Orders.scheme_skill(kind, w.chars[cid].skill) else ""
		pf.add_child(_face_chip(cid, "%s %s%d%s" % [w.cname(cid), String(names[st]).left(1), int(w.chars[cid][st]), mark], cid == plotter, func() -> void: _dlg_scheme(ctx_pid, kind, c)))
	court.strip(v, 1120, Advice.on_scheme(w, kind, plotter, targets))
	_hline(v)
	var sv := _scroll(v, court.room(330))
	if plotter == "":
		sv.add_child(_lbl("이번 달 움직일 수 있는 장수가 없다.", 24, Game.INK3))
	else:
		if targets.is_empty():
			sv.add_child(_lbl("지금 쓸 수 있는 대상이 없다.", 24, Game.INK3))
		for t in targets:
			var why := Orders.can_scheme(w, kind, plotter, t)
			var h := _hbox(sv, 12)
			var tt: String = t
			var p := Orders.scheme_chance(w, kind, plotter, t) if why == "" or why.begins_with("돈") or why.begins_with("이번 달") else 0.0
			var cost := Orders.scheme_cost(w, kind, t)
			var label := "쓴다 (%s)" % _pct(p) if why == "" else "쓸 수 없다"
			if why == "" and cost != int(sch[kind].cost):
				label = "쓴다 (%s · %d금)" % [_pct(p), cost]
			if w.chars.has(t):
				h.add_child(_face(t, 72))
			var sb := _btn(label, func() -> void: _do(Orders.scheme(w, kind, plotter, tt), true, plotter), 220, why)
			sb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(sb)
			var tx := _scheme_target_text(kind, t)
			if t != "" and not w.is_mine(t) and Plots.agent(w, Plots.faction_of_target(w, t)):
				tx += "  [color=#2F6F62][b]★ 우리 첩자[/b][/color]"
			var sl := _rich(tx + ("" if why == "" else "\n[color=#9A6B12]%s[/color]" % why), 23, 780)
			sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(sl)
	v.add_child(_btn("닫기", _close_dialog, 200))
	_focus_first(sv)


## 계략마다 고를 수 있는 대상(지금 보는 땅에 걸린 것을 앞에)
func _scheme_targets(kind: String, ctx_pid: String) -> Array:
	var out := []
	match kind:
		"discord", "lure", "counter":
			for cid in w.chars:
				var c: Dictionary = w.chars[cid]
				if c.status != "active" or c.faction == w.player or c.faction == "" or w.is_lord(cid):
					continue
				if not w.provs.has(c.at) or w.provs[c.at].offmap and c.faction != "chu":
					continue
				if not _touches_mine(c.at) and c.faction != "chu":
					continue
				out.append(cid)
			out.sort_custom(func(a, b):
				var ka := 0 if w.chars[a].at == ctx_pid else 1
				var kb := 0 if w.chars[b].at == ctx_pid else 1
				if ka != kb:
					return ka < kb
				if kind == "counter":
					# 바로 이웃한 적 가운데 싸움을 잘 이끄는 사람부터
					var na := 0 if _touches_mine(w.chars[a].at) else 1
					var nb := 0 if _touches_mine(w.chars[b].at) else 1
					if na != nb:
						return na < nb
					return BattleCalc.lead(w.chars[a]) > BattleCalc.lead(w.chars[b])
				return int(w.chars[a].loyalty) < int(w.chars[b].loyalty))
		"rumor", "song", "supply":
			for pid in w.provs:
				if not w.is_mine(pid) and not w.provs[pid].offmap and _touches_mine(pid):
					out.append(pid)
		"flood":
			for pid in w.provs:
				if not w.is_mine(pid) and w.provs[pid].riverside:
					out.append(pid)
		"bluff":
			for pid in w.provs_of(w.player):
				out.append(pid)
		"bait":
			for pid in w.provs_of(w.player):
				if Plots.can(w, "bait", pid) != "싸우는 적과 닿은 땅만":
					out.append(pid)
		"envoy":
			out = Lords.courts(w)
		"plank", "north":
			out.append("")
		"beacon":
			for pid in w.provs:
				if Hegemon.on(w) and w.owner(pid) == Hegemon.CHU and not Hegemon.here(w, pid):
					out.append(pid)
			# 봉화를 믿으면 정말 돌아서는 곳부터
			out.sort_custom(func(a, b): return int(Hegemon.preview_lie(w, a).turns) > int(Hegemon.preview_lie(w, b).turns))
	if kind in ["rumor", "song", "supply", "flood", "bluff", "bait", "beacon"] and ctx_pid in out:
		out.erase(ctx_pid)
		out.push_front(ctx_pid)
	return out


## 우리 땅 어디선가 칠 수 있는 적 땅인가
func _can_strike(pid: String) -> bool:
	for q in w.neighbors(pid):
		if w.is_mine(q) and Orders.can_attack(w, q, pid) == "":
			return true
	return false


func _touches_mine(pid: String) -> bool:
	for q in w.neighbors(pid):
		if w.is_mine(q):
			return true
	return false


func _scheme_target_text(kind: String, t: String) -> String:
	match kind:
		"discord", "lure", "counter":
			var c: Dictionary = w.chars[t]
			if kind == "counter":
				var ld := w.lord(c.faction)
				var gov: String = " · %s 태수" % w.pname(c.at) if w.provs.has(c.at) and w.provs[c.at].governor == t else ""
				return "[b]%s[/b] [color=#6B645B](%s%s)[/color]  무%d 지%d [color=#6B645B]· 의심할 사람 %s 지%d[/color]" % [c.name, w.fname(c.faction), gov, int(c["str"]), int(c["int"]),
					w.cname(ld) if ld != "" else "없음", int(w.chars[ld]["int"]) if w.chars.has(ld) else 50]
			return "[b]%s[/b] [color=#6B645B](%s · %s)[/color]  충성 [color=%s]%d[/color] [color=#6B645B]· 지%d · 야심 %d[/color]" % [c.name, w.fname(c.faction), w.pname(c.at), _col_hex(_loy_col(int(c.loyalty))), int(c.loyalty), int(c["int"]), int(c.amb)]
		"rumor":
			var p: Dictionary = w.provs[t]
			var gov := w.cname(p.governor) if p.governor != "" else "태수 없음"
			return "[b]%s[/b] [color=#6B645B](%s)[/color]  민심 %d [color=#6B645B]· %s · 병사 %s[/color]" % [p.name, w.fname(p.owner), int(p.support), gov, Rules.fmt(int(p.troops))]
		"song":
			var p: Dictionary = w.provs[t]
			return "[b]%s[/b] [color=#6B645B](%s)[/color]  병사 %s [color=#6B645B]· 훈련 %d%s[/color]" % [p.name, w.fname(p.owner), Rules.fmt(int(p.troops)), int(p.train), " · 우리가 칠 수 있다" if _can_strike(t) else ""]
		"supply":
			var p: Dictionary = w.provs[t]
			var gov: String = "%s 무%d" % [w.cname(p.governor), int(w.chars[p.governor]["str"])] if p.governor != "" and w.chars.has(p.governor) else "태수 없음"
			return "[b]%s[/b] [color=#6B645B](%s)[/color]  병사 %s [color=#6B645B]→ 두 달 뒤 %s · %s[/color]" % [p.name, w.fname(p.owner), Rules.fmt(int(p.troops)), Rules.fmt(int(int(p.troops) * 0.846)), gov]
		"bait":
			var p: Dictionary = w.provs[t]
			var foes := []
			for q in w.neighbors(t):
				if w.at_war(w.player, w.owner(q)) and not w.provs[q].offmap:
					foes.append("%s %s" % [w.pname(q), Rules.fmt(int(w.provs[q].troops))])
			return "[b]%s[/b]  병사 %s [color=#6B645B]· 닿은 적: %s[/color]" % [p.name, Rules.fmt(int(p.troops)), ", ".join(PackedStringArray(foes))]
		"envoy":
			var foes := w.factions.keys().filter(func(g): return g != t and g != w.player and w.alive(g) and w.at_war(t, g)).map(func(g): return w.fname(g))
			return "[b]%s[/b]  땅 %d곳 · 병사 %s [color=#6B645B]· %s%s[/color]" % [w.fname(t), w.provs_of(t).size(), Rules.fmt(w.troops_of(t)), "우리와 싸우는 중" if w.at_war(t, w.player) else "우리와 맞닿았다",
				" · 다른 싸움: " + ", ".join(PackedStringArray(foes)) if not foes.is_empty() else ""]
		"north":
			return "[b]팽성의 항왕[/b] — 지금 초의 경계 %d" % w.chu
		"beacon":
			var pv := Hegemon.preview_lie(w, t)
			var turn := "[color=#2F6F62][b]믿으면 패왕이 돌아선다[/b][/color] — %s" % Hegemon.line(w, pv.then) if pv.turns else "[color=#9A6B12]믿어도 돌아서지 않는다[/color] — 여전히 %s" % World.ro(w.pname(pv.then.mind))
			return "[b]%s[/b] [color=#6B645B](지금은 %s 간다)[/color]\n%s" % [w.pname(t), World.ro(w.pname(pv.now.mind)), turn]
		"flood":
			var p: Dictionary = w.provs[t]
			return "[b]%s[/b] [color=#6B645B](%s)[/color]  성벽 %d · 병사 %s" % [p.name, w.fname(p.owner), int(p.wall), Rules.fmt(int(p.troops))]
		"bluff":
			var p: Dictionary = w.provs[t]
			return "[b]%s[/b]  병사 %s" % [p.name, Rules.fmt(int(p.troops))]
		"plank":
			return "[b]잔도[/b] — 남정과 폐구 사이"
	return t


# ---------- 메뉴·연대기 ----------
## 저장하기: 새 자리나 이미 있는 자리를 골라(M4-9)
func _dlg_save() -> void:
	var v := _dialog("저장하기", 1200, _menu_back)
	var sv := SavesView.new()
	sv.saving = true
	sv.picked.connect(func(slot: String) -> void:
		var ok := w.save(slot)
		_close_dialog()
		_toast("저장했다 (%s)" % w.date_text() if ok else "저장하지 못했다", not ok))
	v.add_child(sv)
	_saves_foot(v, sv, "지금 하는 판: %s — %s. 저장은 %d개까지." % [w.cname(w.lord(w.player)), w.date_text(), Saves.MOST])


## 불러오기: 모든 임금의 저장을 한 목록에서 고른다. 하던 판은 「밀려난 판」으로 남는다
func _dlg_load() -> void:
	var v := _dialog("불러오기", 1200, _menu_back)
	var sv := SavesView.new()
	sv.picked.connect(func(slot: String) -> void:
		var nw := World.load_slot(slot)
		if nw == null:
			_toast("불러오지 못했다", true)
			return
		Game.voice_stop()
		Saves.keep(w)
		load_save.emit(nw))
	sv.emptied.connect(_menu_back)
	v.add_child(sv)
	_saves_foot(v, sv, "불러와도 지금 하던 판은 「밀려난 판」으로 남아, 여기서 다시 고를 수 있다.")


func _menu_back() -> void:
	_close_dialog()
	_menu()


func _saves_foot(v: VBoxContainer, sv: SavesView, tip: String) -> void:
	var h := _hbox(v, 18)
	h.add_child(_btn("돌아가기", _menu_back, 200))
	var l := _lbl(tip, 21, Game.INK3, null, 940)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	var b := sv.first()
	if b != null:
		b.call_deferred("grab_focus")


func _menu() -> void:
	if _dlg != null:
		return
	var v := _dialog("멈춤", 700, _close_dialog)
	v.add_child(_btn("이어 하기", _close_dialog, 600))
	v.add_child(_btn("인재 명부", func() -> void: _dlg_roster(), 600))
	var sr := _hbox(v, 12)
	sr.add_child(_btn("저장하기", _dlg_save, 294))
	sr.add_child(_btn("불러오기", _dlg_load, 294, "" if Saves.any() else "저장한 것이 없다"))
	# 달을 잘못 넘겼을 때: 지난달 처음으로
	var last := w.past(1) if w.ended == "" else null
	if last != null:
		v.add_child(_btn("지난달로 되돌아가기 (%s)" % last.date_text().trim_prefix("기원전 "), func() -> void:
			Game.voice_stop()
			back_to.emit(last), 600))
	var auto_ok := FileAccess.file_exists(World.SAVE_DIR + World.auto_slot(w.slot_id()) + ".sav")
	v.add_child(_lbl("매달 처음에 저절로도 저장한다(처음 화면의 '이어 하기')." if auto_ok else "", 21, Game.INK3))
	# 난이도: 직접 싸움과, 형양에서는 패왕이 지치는 빠르기. 하던 판에도 바로 듣는다
	var lv_b := _btn(_level_text(), func() -> void: pass, 600)
	lv_b.pressed.connect(func() -> void:
		Game.settings.difficulty = (int(Game.settings.difficulty) + 1) % 3
		Game.save_settings()
		World.level = int(Game.settings.difficulty)
		lv_b.text = _level_text()
		refresh())
	v.add_child(lv_b)
	var vh := GridContainer.new()
	vh.columns = 2
	vh.add_theme_constant_override("h_separation", 12)
	vh.add_theme_constant_override("v_separation", 12)
	v.add_child(vh)
	var vol_b := _btn("", func() -> void: pass, 294)
	vol_b.pressed.connect(func() -> void:
		# 100 → 80 → … → 끔 → 100
		var cur := int(roundf(float(Game.settings.volume) * 5.0))
		Game.settings.volume = (5 if cur <= 0 else cur - 1) / 5.0
		Game.apply_volume()
		Game.save_settings()
		vol_b.text = _vol_text())
	vol_b.text = _vol_text()
	vh.add_child(vol_b)
	var voice_b := _btn("", func() -> void: pass, 294)
	voice_b.pressed.connect(func() -> void: voice_b.text = Game.next_voice_volume())
	voice_b.text = Game.voice_volume_text()
	vh.add_child(voice_b)
	var qual_b := _btn(Game.quality_text(), func() -> void: pass, 294)
	qual_b.pressed.connect(func() -> void: qual_b.text = Game.next_quality())
	vh.add_child(qual_b)
	var full_b := _btn(Game.fullscreen_text(), func() -> void: pass, 294)
	full_b.pressed.connect(func() -> void:
		Game.toggle_fullscreen()
		full_b.text = Game.fullscreen_text())
	vh.add_child(full_b)
	for b in vh.get_children():
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(_btn("처음 화면으로", func() -> void: to_title.emit(), 600))
	_focus_first(v)


func _level_text() -> String:
	return "난이도: %s (직접 싸움%s)" % [Game.DIFFICULTY_NAMES[int(Game.settings.difficulty)], " · 항우가 지치는 빠르기" if Hegemon.on(w) else ""]


func _vol_text() -> String:
	var v := int(roundf(float(Game.settings.volume) * 100.0))
	return "소리: " + ("끔" if v <= 0 else "%d%%" % v)


func _show_chronicle() -> void:
	var v := _dialog("연대기", 1200, _close_dialog)
	var sv := _scroll(v, 700)
	var last := -1
	for e in w.chronicle:
		if int(e.t) != last:
			last = int(e.t)
			sv.add_child(_lbl(World.key_text(last), 24, Game.INK3, Game.font_bold))
		var col: String = KIND_COL.get(e.get("kind", ""), "#3A3632")
		sv.add_child(_rich("[color=%s]%s[/color]" % [col, _esc(e.text)], 23, 1100))
	v.add_child(_btn("닫기", _close_dialog, 200))
	_focus_first(v)
	# 맨 아래(최근)부터 보이게
	var sc := sv.get_parent() as ScrollContainer
	sc.call_deferred("set_v_scroll", 1 << 30)
