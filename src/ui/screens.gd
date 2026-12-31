extends CanvasLayer
## 화면들: 처음 화면, 영웅 고르기(열전·천하영웅전), 결과, 멈춤. 패드로도 고를 수 있게 버튼에 초점을 준다.

signal start_pressed
signal hero_chosen(id: String, tale: String)
signal retry
signal to_select
signal to_title
signal resume
signal quit_game
signal campaign_new(id: String)            # 시대(시나리오) 이름
signal campaign_continue(id: String)
signal load_slot(slot: String)              # 저장 목록에서 고른 자리
signal prologue(id: String)                 # 서장 다시 보기
signal to_eras
## 지도에서 들어온 싸움이 끝나고 지도로(auto면 싸움을 맡김)
signal to_map(auto: bool)

const AlbumView = preload("res://src/ui/album_view.gd")
const LordsView = preload("res://src/ui/lords_view.gd")

const HEROES := [
	{"id": "hanxin", "hanja": "韓信", "name": "한신", "line": "가랑이 밑에서 국사무쌍으로", "stage": "정형 · 유수 · 해하", "open": true},
	{"id": "xiangyu", "hanja": "項羽", "name": "항우", "line": "산을 뽑는 힘, 세상을 덮는 기개", "stage": "거록 · 파부침주", "open": true, "tale": "julu"},
	{"id": "liubang", "hanja": "劉邦", "name": "유방", "line": "건달에서 황제로, 사람을 얻은 왕", "stage": "팽성 · 큰 바람", "open": true, "tale": "pengcheng"},
	{"id": "yuji", "hanja": "虞姬", "name": "우희", "line": "패왕 곁을 지킨 검무 (가상 각색)", "stage": "해하의 밤 · 사면초가", "open": true, "tale": "gaixia"},
]
## 싸움이 여럿인 영웅은 카드를 고른 뒤 싸움을 고른다(하나뿐이면 바로 싸움으로). id = story.gd의 이름, 빈 것은 정형 전투
const BATTLES := {
	"hanxin": [
		{"id": "", "name": "정형", "hanja": "井陘", "sub": "배수진", "when": "기원전 204년 10월 · 조나라 이십만", "seal": "背水",
			"line": "강을 등지고 서서 버틴다.\n적의 성이 비는 때를 기다려, 붉은 깃발 이천을 바꿔 단다."},
		{"id": "weishui", "name": "유수", "hanja": "濰水", "sub": "모래주머니 만 개", "when": "기원전 203년 11월 · 초의 맹장 용저", "seal": "水攻",
			"line": "밤새 상류를 막아 두고, 못 이기는 척 달아나 적을 강바닥으로 부른다.\n때가 되면 둑을 터뜨린다."},
		{"id": "hanxia", "name": "해하", "hanja": "垓下", "sub": "두 날개", "when": "기원전 202년 12월 · 서초패왕 항우", "seal": "兩翼",
			"line": "벨 수 없는 사람을 이기는 법. 먼저 맞붙어 져 주며 자루 속으로 불러들이고,\n양옆의 날개를 놓아 덮는다."},
	],
}
const LEGENDS := ["을지문덕", "이순신", "계백", "척준경", "관우", "제갈량", "여포", "사마의", "백기", "곽거병", "악비", "조운", "미나모토노 요시쓰네", "다케다 신겐", "우에스기 겐신", "오다 노부나가", "한니발"]

var root: Control
var theme_ui: Theme
var _chosen := "hanxin"
var in_settings := false       # 처음 화면의 「설정」이 열려 있는가(Esc로 돌아가기)
var in_battles := false        # 영웅을 고른 뒤 싸움을 고르는 장인가
var _side: VBoxContainer       # 결과 창 왼쪽(초상 칸)
const RESULT_MOST := 1056.0    # 결과 창의 가장 큰 세로 길이(화면은 1080)


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme_ui = _make_theme()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = theme_ui
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)


func clear() -> void:
	in_settings = false
	in_battles = false
	for c in root.get_children():
		c.queue_free()


# ---------- 모양 ----------
## 글을 따로 얹은 칸: 손을 대도 글자가 읽히게 종이빛을 지킨다(그냥 두면 바탕만 먹빛으로 바뀌어 안 읽힌다)
func _paper(card: Button) -> void:
	card.add_theme_stylebox_override("hover", _sb(Color(Game.PAPER.lerp(Game.GOLD, 0.10), 0.97), Game.HAN, 4))
	for st in ["pressed", "hover_pressed"]:
		card.add_theme_stylebox_override(st, _sb(Color(Game.PAPER.lerp(Game.GOLD, 0.18), 0.97), Game.HAN, 4))


func _sb(bg: Color, border: Color, w: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(w)
	s.set_corner_radius_all(2)
	s.content_margin_left = 28
	s.content_margin_right = 28
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s


func _make_theme() -> Theme:
	var th := Theme.new()
	th.default_font = Game.font_body
	th.default_font_size = 28
	var paper := Color(Game.PAPER, 0.88)
	th.set_stylebox("normal", "Button", _sb(paper, Game.INK, 2))
	th.set_stylebox("hover", "Button", _sb(Game.INK, Game.INK, 2))
	th.set_stylebox("focus", "Button", _sb(Color(0, 0, 0, 0), Game.HAN, 4))
	th.set_stylebox("pressed", "Button", _sb(Game.HAN, Game.HAN, 2))
	th.set_stylebox("hover_pressed", "Button", _sb(Game.HAN, Game.HAN, 2))
	th.set_stylebox("disabled", "Button", _sb(Color(Game.PAPER, 0.5), Game.INK4, 2))
	th.set_color("font_color", "Button", Game.INK)
	th.set_color("font_hover_color", "Button", Game.PAPER)
	th.set_color("font_focus_color", "Button", Game.INK)
	th.set_color("font_pressed_color", "Button", Game.PAPER)
	th.set_color("font_hover_pressed_color", "Button", Game.PAPER)
	th.set_color("font_disabled_color", "Button", Game.INK4)
	th.set_font("font", "Button", Game.font_bold)
	th.set_color("font_color", "Label", Game.INK)
	var pn := _sb(Color(Game.PAPER, 0.93), Game.INK, 3)
	pn.set_content_margin_all(40)
	th.set_stylebox("panel", "PanelContainer", pn)
	return th


## wrap_w > 0 이면 그 너비에서 줄을 바꾼다(짧은 글은 줄바꿈 없이)
func _label(text: String, size: int, col: Color, f: Font = null, align := HORIZONTAL_ALIGNMENT_CENTER, wrap_w := 0.0) -> Label:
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


func _button(text: String, cb: Callable, w := 360.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, 66)
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(func() -> void:
		Game.sfx("ui_ok", -4.0)
		cb.call())
	b.focus_entered.connect(func() -> void: Game.sfx("ui_move", -10.0))
	return b


func _seal(text: String, size: int) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Game.HAN
	s.set_corner_radius_all(6)
	s.set_content_margin_all(minf(10.0, size * 0.28))
	p.add_theme_stylebox_override("panel", s)
	var l := _label(text, size, Game.PAPER, Game.font_title)
	p.add_child(l)
	return p


# ---------- 처음 화면 ----------
func show_title() -> void:
	clear()
	# 오른쪽 안개 속의 한신
	var fog := TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 512
	gt.height = 512
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	gr.colors = PackedColorArray([Color(Game.PAPER, 0.97), Color(Game.PAPER, 0.9), Color(Game.PAPER, 0.0)])
	gt.gradient = gr
	fog.texture = gt
	fog.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fog.position = Vector2(910, -120)
	fog.size = Vector2(1180, 1420)
	fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fog)
	var pic := Portrait.make("hanxin", Vector2(780, 1014), Portrait.BUST)
	pic.on_paper = true
	pic.live = true
	pic.edge = 0.10
	pic.position = Vector2(1090, 66)
	pic.reveal(1.6)
	root.add_child(pic)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	box.position = Vector2(150, 120)
	box.size = Vector2(900, 860)
	box.add_theme_constant_override("separation", 6)
	root.add_child(box)
	var title := _label("배수진", 250, Game.INK, Game.font_brush, HORIZONTAL_ALIGNMENT_LEFT)
	title.add_theme_constant_override("outline_size", 18)
	title.add_theme_color_override("font_outline_color", Color(Game.PAPER, 0.7))
	box.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	row.add_child(_seal("背水陣", 58))
	var sub := VBoxContainer.new()
	var en := _label("BACK TO THE RIVER", 30, Game.INK, Game.font_bold, HORIZONTAL_ALIGNMENT_LEFT)
	en.add_theme_constant_override("outline_size", 8)
	en.add_theme_color_override("font_outline_color", Color(Game.PAPER, 0.8))
	sub.add_child(en)
	var sl := _label("초한지 액션 시뮬레이션 RPG", 26, Game.INK2, Game.font_body, HORIZONTAL_ALIGNMENT_LEFT)
	# 뒤의 산 그림 위에서도 읽히게 옅은 종이빛 테두리
	sl.add_theme_constant_override("outline_size", 8)
	sl.add_theme_color_override("font_outline_color", Color(Game.PAPER, 0.8))
	sub.add_child(sl)
	row.add_child(sub)
	box.add_child(row)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 60)
	box.add_child(gap)
	var first := _button("천하 — 해를 골라 시작", func() -> void: to_eras.emit(), 600)
	box.add_child(first)
	var kept := Eras.latest()
	if not kept.is_empty():
		var cont := _button("이어 하기 — %s · %s%s" % [Eras.called(kept), kept.date, " (예전 지도)" if kept.old else ""], func() -> void: campaign_continue.emit(kept.id), 600)
		box.add_child(cont)
		first = cont
	if Saves.any():
		box.add_child(_button("불러오기 — 저장한 판을 고른다", show_saves, 600))
	box.add_child(_button("열전 — 한신 · 항우 · 유방 · 우희", func() -> void: start_pressed.emit(), 600))
	var leg := _button("천하영웅전 (두루마리가 아직 열리지 않았다)", func() -> void: pass, 600)
	leg.disabled = true
	box.add_child(leg)
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 10)
	# 기록첩은 적힌 것이 생긴 뒤부터(처음 켠 사람에게 빈 책을 내밀지 않는다)
	var book := not Album.is_empty()
	lrow.add_child(_button("설정", show_settings, 193 if book else 295))
	if book:
		lrow.add_child(_button("기록첩", show_album, 194))
	lrow.add_child(_button("끝내기", func() -> void: quit_game.emit(), 193 if book else 295))
	box.add_child(lrow)
	var foot := _label("시험판 %s · %s · 지도는 마우스·키보드·패드, 싸움은 키보드·마우스와 패드" % [Game.STAGE, Game.STAGE_TITLE], 23, Game.INK2, Game.font_bold, HORIZONTAL_ALIGNMENT_LEFT)
	foot.add_theme_constant_override("outline_size", 12)
	foot.add_theme_color_override("font_outline_color", Color(Game.PAPER, 0.85))
	foot.position = Vector2(150, 1010)
	foot.size = Vector2(1200, 40)
	root.add_child(foot)
	for b in box.get_children():
		if b is Button:
			b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	first.call_deferred("grab_focus")


# ---------- 시대 고르기 ----------
## 가로로 펼친 연표: 열린 해는 넓은 두루마리, 아직 열리지 않은 해는 좁은 먹빛 두루마리
func show_eras() -> void:
	clear()
	var dim := ColorRect.new()
	dim.color = Color(Game.PAPER, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var v := VBoxContainer.new()
	v.position = Vector2(90, 34)
	v.size = Vector2(1740, 1010)
	v.add_theme_constant_override("separation", 10)
	root.add_child(v)
	var hd := HBoxContainer.new()
	hd.add_theme_constant_override("separation", 26)
	v.add_child(hd)
	hd.add_child(_label("천하", 92, Game.INK, Game.font_brush, HORIZONTAL_ALIGNMENT_LEFT))
	var hh := _label("天下", 44, Game.HAN, Game.font_title, HORIZONTAL_ALIGNMENT_LEFT)
	hh.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hd.add_child(hh)
	var ask := _label("어느 해에서 시작할 것인가.", 28, Game.INK2, Game.font_body, HORIZONTAL_ALIGNMENT_LEFT)
	ask.size_flags_vertical = Control.SIZE_SHRINK_END
	hd.add_child(ask)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	v.add_child(row)
	var late := Eras.latest()
	var first: Button = null
	for e in Eras.LIST:
		var kept := Eras.latest(e.id) if e.open else {}
		var card := _era_card(e, kept)
		row.add_child(card)
		# 하던 이야기가 있으면 거기, 서장을 본 사람에게는 새로 열린 해, 처음이면 한중
		if e.open and (first == null or e.id == late.get("era", "xingyang" if Game.settings.get("seen_prologue", false) else "hanzhong")):
			first = card
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	v.add_child(foot)
	foot.add_child(_button("돌아가기", func() -> void: to_title.emit(), 260))
	var again := []
	# 막과 막 사이에 본 장면도 같은 이름으로 다시 본다(between.gd가 빌려 쓰는 장면들)
	for q in [["seen_prologue", "hanzhong", "한중의 서장", []], ["seen_prologue_hanzhong_end", "hanzhong_end", "관중의 끝맺음", ["act2"]], ["seen_prologue_xingyang", "xingyang", "형양의 서장", ["march", "act3", "act3_all"]], ["seen_prologue_xingyang_end", "xingyang_end", "해하의 끝맺음", []]]:
		if Game.settings.get(q[0], false) or q[3].any(func(x): return Game.settings.seen.has(x)):
			again.append(q)
	if not again.is_empty():
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		foot.add_child(gap)
		var al := _label("다시 보기", 22, Game.INK3, Game.font_bold, HORIZONTAL_ALIGNMENT_LEFT)
		al.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		foot.add_child(al)
	for q in again:
		var pid: String = q[1]
		foot.add_child(_button(q[2], func() -> void: prologue.emit(pid), 262))
	first.call_deferred("grab_focus")


func _era_card(e: Dictionary, kept: Dictionary) -> Button:
	var on: bool = e.open
	var wd := 520.0 if on else 206.0
	var card := Button.new()
	card.custom_minimum_size = Vector2(wd, 760)
	card.focus_mode = Control.FOCUS_ALL if on else Control.FOCUS_NONE
	card.disabled = not on
	if not on:
		var off := StyleBoxFlat.new()
		off.bg_color = Color(Game.PAPER, 0.62)
		off.border_color = Game.INK4
		off.set_border_width_all(2)
		card.add_theme_stylebox_override("disabled", off)
	else:
		_paper(card)
		card.add_theme_stylebox_override("normal", _sb(Color(Game.PAPER, 0.95), Game.INK, 2))
	var inner := VBoxContainer.new()
	inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 10.0
	inner.offset_top = 12.0
	inner.offset_right = -10.0
	inner.offset_bottom = -10.0
	inner.add_theme_constant_override("separation", 6 if on else 8)
	card.add_child(inner)
	inner.add_child(_label("기원전 %s년" % e.year, 30 if on else 23, Game.HAN if on else Game.INK3, Game.font_bold))
	# 마주 선 두 사람(닫힌 해는 먹빛 한 사람)
	var pics := HBoxContainer.new()
	pics.alignment = BoxContainer.ALIGNMENT_CENTER
	pics.add_theme_constant_override("separation", 0)
	inner.add_child(pics)
	for k in e.who.size():
		var pic := Portrait.make(e.who[k], Vector2(244, 317) if on else Vector2(184, 239), Portrait.BUST, "")
		pic.on_paper = true
		pic.edge = 0.09
		pic.live = on
		pic.flip = on and k == 1
		if not on:
			pic.gray = 1.0
			pic.modulate = Color(1, 1, 1, 0.42)
		pics.add_child(pic)
	var nr := HBoxContainer.new()
	nr.alignment = BoxContainer.ALIGNMENT_CENTER
	nr.add_theme_constant_override("separation", 14)
	inner.add_child(nr)
	nr.add_child(_label(e.name, 84 if on else 46, Game.INK if on else Game.INK3, Game.font_brush))
	var hz := _label(e.hanja, 40 if on else 22, Game.HAN if on else Game.INK4, Game.font_title)
	hz.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nr.add_child(hz)
	inner.add_child(_label("「%s」" % e.line if on else e.line, 28 if on else 20, Game.INK if on else Game.INK3, Game.font_bold if on else Game.font_body, HORIZONTAL_ALIGNMENT_CENTER, wd - 30.0))
	if on:
		inner.add_child(_label(e.text, 22, Game.INK2, Game.font_body, HORIZONTAL_ALIGNMENT_CENTER, wd - 44.0))
		inner.add_child(_label(e.taste, 20, Color(Game.CHU), Game.font_body, HORIZONTAL_ALIGNMENT_CENTER, wd - 44.0))
		var gap := Control.new()
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		inner.add_child(gap)
		var bag: Dictionary = Game.settings.bags.get(e.id, {})
		if not bag.is_empty() and kept.is_empty():
			var n := 0
			for who in bag:
				n += (bag[who] as Array).size()
			inner.add_child(_label("앞 이야기에서 얻은 보물 %d개를 지니고 시작한다" % n, 20, Color("#7A3B6B"), Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, wd - 44.0))
		var tail := _label("하던 이야기 — %s%s%s" % [kept.who + " · " if kept.who != "" else "", kept.date, " (예전 지도)" if kept.old else ""] if not kept.is_empty() else "뜻 — " + e.goal, 23, Game.HAN, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, wd - 44.0)
		inner.add_child(tail)
	else:
		var gap2 := Control.new()
		gap2.size_flags_vertical = Control.SIZE_EXPAND_FILL
		inner.add_child(gap2)
		inner.add_child(_label("두루마리가 아직\n열리지 않았다", 18, Game.INK4, Game.font_body))
	_ghost(inner)
	var id: String = e.id
	card.pressed.connect(func() -> void:
		Game.sfx("ui_ok", -4.0)
		show_lords(id))
	card.focus_entered.connect(func() -> void: Game.sfx("ui_move", -10.0))
	return card


# ---------- 임금 고르기 ----------
## 해를 고른 다음: 그해의 임금들 가운데 누구로 할 것인가(lords_view.gd)
func show_lords(id: String, who := "") -> void:
	clear()
	in_battles = true               # 뒤로 = 시대 고르기로
	var lv = LordsView.new()
	lv.era = id
	lv.ui = self
	lv.first = who
	lv.chosen.connect(func(slot: String) -> void: campaign_new.emit(slot))
	lv.resumed.connect(func(slot: String) -> void: campaign_continue.emit(slot))
	lv.closed.connect(func() -> void: to_eras.emit())
	root.add_child(lv)


## 이어지는 이야기로 넘어갈 때 하던 판이 있으면: 이어 할지, 처음부터 할지
func ask_era(id: String, kept: Dictionary) -> void:
	clear()
	in_battles = true               # 뒤로 = 시대 고르기로
	var e := Eras.info(id)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(1080, 0)
	cc.add_child(pc)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 36)
	pc.add_child(h)
	var pic := Portrait.make(e.who[0], Vector2(300, 390), Portrait.BUST, "")
	pic.on_paper = true
	pic.live = true
	pic.edge = 0.08
	h.add_child(pic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	h.add_child(v)
	v.add_child(_label("%s — 기원전 %s년" % [e.name, e.year], 56, Game.INK, Game.font_brush, HORIZONTAL_ALIGNMENT_LEFT))
	var on := _button("이어 하기 — %s" % kept.get("date", ""), func() -> void: campaign_continue.emit(id), 620)
	v.add_child(on)
	if kept.get("old", false):
		# 예전 시험판의 저장: 그 판은 예전 지도로만 이어진다. 새 지도를 못 보고 지나치지 않게 적어 둔다
		v.add_child(_label("하던 이야기는 예전 지도로 이어집니다. 온 천하가 한 장이 된 새 지도는 「처음부터」에서 열립니다.", 22, Game.HAN, Game.font_bold, HORIZONTAL_ALIGNMENT_LEFT, 640.0))
	v.add_child(_button("처음부터 (하던 이야기는 지워진다)", func() -> void: campaign_new.emit(id), 620))
	v.add_child(_button("돌아가기", func() -> void: to_eras.emit(), 300))
	on.call_deferred("grab_focus")


# ---------- 영웅 고르기 ----------
func show_select() -> void:
	clear()
	var dim := ColorRect.new()
	dim.color = Color(Game.PAPER, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var v := VBoxContainer.new()
	v.position = Vector2(110, 40)
	v.size = Vector2(1700, 980)
	v.add_theme_constant_override("separation", 12)
	root.add_child(v)
	v.add_child(_label("열전 列傳", 96, Game.INK, Game.font_brush, HORIZONTAL_ALIGNMENT_LEFT))
	v.add_child(_label("누구의 이야기를 따라갈 것인가. 고른 영웅의 이야기로 진행합니다.", 28, Game.INK2, Game.font_body, HORIZONTAL_ALIGNMENT_LEFT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	v.add_child(row)
	var first: Button = null
	for h in HEROES:
		var card := Button.new()
		card.custom_minimum_size = Vector2(395, 520)
		card.focus_mode = Control.FOCUS_ALL
		card.disabled = not h.open
		card.text = ""
		_paper(card)
		if not h.open:
			var off := StyleBoxFlat.new()
			off.bg_color = Color(Game.PAPER, 0.86)
			off.border_color = Game.INK4
			off.set_border_width_all(2)
			card.add_theme_stylebox_override("disabled", off)
		var inner := VBoxContainer.new()
		inner.set_anchors_preset(Control.PRESET_FULL_RECT)
		# 고른 카드의 붉은 테두리를 그림이 덮지 않게 안으로 들인다
		inner.offset_left = 7.0
		inner.offset_top = 7.0
		inner.offset_right = -7.0
		inner.offset_bottom = -7.0
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_theme_constant_override("separation", 2)
		card.add_child(inner)
		# 큰 그림: 아직 열리지 않은 사람은 먹빛으로 가라앉는다
		var pic := Portrait.make(h.id, Vector2(381, 340), Portrait.BUST, h.hanja)
		pic.live = h.open
		pic.edge = 0.04
		pic.gray = 0.0 if h.open else 1.0
		if not h.open:
			pic.modulate = Color(1, 1, 1, 0.72)
		pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		inner.add_child(pic)
		var nr := HBoxContainer.new()
		nr.alignment = BoxContainer.ALIGNMENT_CENTER
		nr.add_theme_constant_override("separation", 14)
		nr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(nr)
		var nm := _label(h.name, 60, Game.INK if h.open else Game.INK3, Game.font_brush)
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nr.add_child(nm)
		var hz := _label(h.hanja, 34, Game.HAN if h.open else Game.INK4, Game.font_title)
		hz.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nr.add_child(hz)
		var ln := _label(h.line, 24, Game.INK2 if h.open else Game.INK4, Game.font_body, HORIZONTAL_ALIGNMENT_CENTER, 360.0)
		ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(ln)
		# 싸움 이름 곁에 여태 받은 가장 높은 등급
		var sr := HBoxContainer.new()
		sr.alignment = BoxContainer.ALIGNMENT_CENTER
		sr.add_theme_constant_override("separation", 7)
		inner.add_child(sr)
		var bits := [["두루마리가 아직 열리지 않았다", null]]
		if h.open and BATTLES.has(h.id):
			bits = [["%s 싸움 ·" % ["한", "두", "세", "네"][clampi(BATTLES[h.id].size() - 1, 0, 3)], null]]
			for i in BATTLES[h.id].size():
				bits.append([("· " if i > 0 else "") + BATTLES[h.id][i].name, BATTLES[h.id][i].id])
		elif h.open:
			bits = [["첫 싸움 · " + h.stage, h.tale]]
		for b in bits:
			sr.add_child(_label(b[0], 22, Game.INK3, Game.font_body))
			var got := Game.best_tale(b[1]) if b[1] != null else []
			if not got.is_empty():
				var gs := _seal(String(got[0]), 21)
				gs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				sr.add_child(gs)
		_ghost(sr)
		var hid: String = h.id
		card.pressed.connect(func() -> void:
			Game.sfx("ui_ok", -4.0)
			_chosen = hid
			if BATTLES.has(hid):
				show_battles(hid)
			else:
				hero_chosen.emit(hid, ""))
		card.focus_entered.connect(func() -> void:
			Game.sfx("ui_move", -10.0)
			Game.voice(hid, "hello", 1))
		row.add_child(card)
		if h.open and (first == null or h.id == _chosen):
			first = card
	v.add_child(_label("천하영웅전 天下英雄傳 — 시대를 넘은 영웅들의 '만약' 이야기 (차례로 열립니다)", 28, Game.INK2, Game.font_bold, HORIZONTAL_ALIGNMENT_LEFT))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 12)
	flow.custom_minimum_size = Vector2(1700, 0)
	v.add_child(flow)
	for n in LEGENDS:
		var chip := PanelContainer.new()
		var s := StyleBoxFlat.new()
		s.bg_color = Color(Game.PAPER, 0.7)
		s.border_color = Game.INK4
		s.set_border_width_all(2)
		s.content_margin_left = 16
		s.content_margin_right = 16
		s.content_margin_top = 6
		s.content_margin_bottom = 6
		chip.add_theme_stylebox_override("panel", s)
		chip.add_child(_label(n, 24, Game.INK3, Game.font_body))
		flow.add_child(chip)
	var back := _button("돌아가기", func() -> void: to_title.emit(), 300)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(back)
	if first != null:
		first.call_deferred("grab_focus")


## 한 영웅의 싸움들: 왼쪽에 그 사람, 오른쪽에 싸움마다 한 폭
func show_battles(who: String) -> void:
	clear()
	in_battles = true
	var hero: Dictionary = HEROES.filter(func(h): return h.id == who)[0]
	var dim := ColorRect.new()
	dim.color = Color(Game.PAPER, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var v := VBoxContainer.new()
	v.position = Vector2(110, 84)
	v.size = Vector2(1700, 980)
	v.add_theme_constant_override("separation", 14)
	root.add_child(v)
	v.add_child(_label("%s 열전" % hero.name, 96, Game.INK, Game.font_brush, HORIZONTAL_ALIGNMENT_LEFT))
	v.add_child(_label("어느 싸움으로 갈 것인가.", 28, Game.INK2, Game.font_body, HORIZONTAL_ALIGNMENT_LEFT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	v.add_child(row)
	var pic := Portrait.make(who, Vector2(430, 559), Portrait.BUST, hero.hanja)
	pic.live = true
	pic.on_paper = true
	pic.edge = 0.07
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(pic)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 26)
	list.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(list)
	var first: Button = null
	for b in BATTLES[who]:
		var card := Button.new()
		card.custom_minimum_size = Vector2(1200, 262)
		card.focus_mode = Control.FOCUS_ALL
		_paper(card)
		var inner := HBoxContainer.new()
		inner.set_anchors_preset(Control.PRESET_FULL_RECT)
		inner.offset_left = 34.0
		inner.offset_right = -34.0
		inner.add_theme_constant_override("separation", 38)
		card.add_child(inner)
		var s := _seal("\n".join(String(b.seal).split("")), 58)
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		inner.add_child(s)
		var tx := VBoxContainer.new()
		tx.alignment = BoxContainer.ALIGNMENT_CENTER
		tx.add_theme_constant_override("separation", 4)
		inner.add_child(tx)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 18)
		tx.add_child(top)
		top.add_child(_label(b.name, 78, Game.INK, Game.font_brush))
		var hz := _label(b.hanja, 36, Game.HAN, Game.font_title)
		hz.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(hz)
		var sb := _label(b.sub, 40, Game.INK, Game.font_bold)
		sb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(sb)
		# 여태 받은 가장 높은 등급
		var best := Game.best_tale(b.id)
		if not best.is_empty():
			var bs := _seal(String(best[0]), 30)
			bs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			top.add_child(bs)
			var dn := _label(Game.DIFFICULTY_NAMES[int(best[1])], 22, Game.HAN, Game.font_bold)
			dn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			top.add_child(dn)
		tx.add_child(_label(b.when, 23, Game.INK3, Game.font_body, HORIZONTAL_ALIGNMENT_LEFT))
		tx.add_child(_label(b.line, 27, Game.INK2, Game.font_body, HORIZONTAL_ALIGNMENT_LEFT, 940.0))
		_ghost(inner)
		var tale: String = b.id
		card.pressed.connect(func() -> void:
			Game.sfx("ui_ok", -4.0)
			hero_chosen.emit(who, tale))
		card.focus_entered.connect(func() -> void: Game.sfx("ui_move", -10.0))
		list.add_child(card)
		if first == null:
			first = card
	var back := _button("돌아가기", func() -> void: show_select(), 300)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(back)
	first.call_deferred("grab_focus")


## 싸움 끝에 뜨는 화면: 칼을 휘두르던 손이 첫 단추를 눌러 버리지 않게 조금 뒤에 단추를 잡는다
func _focus_later(b: Button) -> void:
	var w: WeakRef = weakref(b)     # 그사이 창이 닫혀 단추가 사라져도 되게
	get_tree().create_timer(0.9).timeout.connect(func() -> void:
		var x: Button = w.get_ref()
		if x != null and x.is_inside_tree() and get_viewport().gui_get_focus_owner() == null:
			x.grab_focus())


## 카드 안의 그림과 글은 마우스를 받지 않는다(카드 단추가 받게)
func _ghost(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in c.get_children():
		if k is Control:
			_ghost(k)


# ---------- 결과 ----------
func show_results(r: Dictionary) -> void:
	clear()
	if r.get("campaign", false):
		_campaign_results(r)
		return
	var dim := ColorRect.new()
	dim.color = Color(Game.PAPER, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(1400, 0)
	cc.add_child(pc)
	var v := _result_side(pc, "b_win_jx" if r.get("win", false) else "b_lose")
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 30)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(top)
	var head := _label("승리" if r.get("win", false) else "패배", 150, Game.HAN if r.get("win", false) else Game.INK, Game.font_brush)
	top.add_child(head)
	top.add_child(_seal("等級\n" + String(r.get("grade", "정")), 64))
	var secs := int(r.get("time", 0.0))
	var lines := [
		"걸린 시간  %d분 %d초" % [secs / 60, secs % 60],
		"처치  %d명 (이어 베기 %d)   ·   받아치기  %d번" % [int(r.get("kills", 0)), int(r.get("streak", 0)), int(r.get("parries", 0))],
		"받은 피해  %d   ·   살아남은 우리 군사  %d명" % [int(r.get("damage", 0)), int(r.get("han_alive", 0))],
	]
	for s in lines:
		v.add_child(_label(s, 32, Game.INK, Game.font_bold))
	_ally_row(v, r)
	_score_lines(v, r)
	if r.get("win", false):
		_side_quote("「오늘 조를 깨뜨리고 모여서 먹자.」 장수들은 아무도 믿지 않았다. — 『사기』 「회음후열전」")
	v.add_child(_label("느낀 점을 알려 주세요: 다시 하고 싶은 정도(0~10), 가장 짜릿했던 순간, 가장 답답했던 순간", 22, Game.HAN, Game.font_body, HORIZONTAL_ALIGNMENT_CENTER, 1000.0))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	var again := _button("다시 하기", func() -> void: retry.emit(), 300)
	row.add_child(again)
	row.add_child(_button("영웅 고르기", func() -> void: to_select.emit(), 300))
	row.add_child(_button("처음 화면", func() -> void: to_title.emit(), 300))
	v.add_child(row)
	_focus_later(again)


## 결과 창의 왼쪽: 한신의 큰 그림과 싸움이 끝난 뒤의 한마디. 오른쪽 칸을 돌려준다.
func _result_side(pc: PanelContainer, key: String, who: String = "hanxin") -> VBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 34)
	pc.add_child(h)
	var lv := VBoxContainer.new()
	lv.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(lv)
	_side = lv
	var p := Portrait.make(who, Vector2(330, 429), Portrait.BUST, HEROES.filter(func(h): return h.id == who)[0].hanja)
	p.on_paper = true
	p.live = true
	p.edge = 0.09
	p.flip = true
	p.reveal(0.7)
	lv.add_child(p)
	var q := Game.voice_text(who, key)
	if q != "":
		lv.add_child(_label("“%s”" % q, 25, Game.HAN, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, 330.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	_fit_panel(pc)
	return v


## 결과 창이 화면보다 길어지면 그만큼 줄여 담는다(글이 길어도 단추가 화면 밖으로 나가지 않게)
func _fit_panel(pc: Control) -> void:
	for i in 2:
		await get_tree().process_frame
	if is_instance_valid(pc) and pc.size.y > RESULT_MOST:
		var cc: Control = pc.get_parent()      # 창을 바로 줄이면 가운데 맞추는 칸이 되돌려 놓는다
		cc.pivot_offset = cc.size * 0.5
		cc.scale = Vector2.ONE * (RESULT_MOST / pc.size.y)


## 초상 아래에 원전의 한 줄
func _side_quote(text: String) -> void:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 16)
	_side.add_child(gap)
	_side.add_child(_label(text, 20, Game.INK3, Game.font_body, HORIZONTAL_ALIGNMENT_CENTER, 330.0))


## 지도에서 들어온 싸움의 결과: 남은 병사를 지도에 넣고 돌아간다
func _campaign_results(r: Dictionary) -> void:
	var dim := ColorRect.new()
	dim.color = Color(Game.PAPER, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(1400, 0)
	cc.add_child(pc)
	var win: bool = r.get("win", false)
	var cfg: Dictionary = r.get("cfg", {})
	var own: String = cfg.get("hero_id", "hanxin")
	var tale: bool = r.get("story", false)
	# 이름난 싸움(지도 안에서 하는 열전의 싸움과 정형)은 그 싸움의 말로 맺는다
	var named: String = "jx" if cfg.get("classic", false) else String(cfg.get("story", ""))
	var say := "b_win_" + named if named != "" and Game.voice_text(own, "b_win_" + named) != "" else "b_win"
	var v := _result_side(pc, say if win else "b_lose", own)
	var place: String = cfg.get("place", "")
	var head := ("%s 지켜 냈다" % World.eul(place) if cfg.get("defending", false) else "%s 얻었다" % World.eul(place)) if win else "물러났다"
	if String(r.get("head", "")) != "":
		head = String(r.head)
	elif cfg.get("classic", false):
		head = "강을 등지고 조를 깨뜨렸다" if win else "강가의 진이 무너졌다"
	var crest := HBoxContainer.new()
	crest.add_theme_constant_override("separation", 34)
	crest.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(crest)
	crest.add_child(_label("승리" if win else "패배", 112, Game.HAN if win else Game.INK, Game.font_brush))
	if win:
		var gr := _seal(("戰功\n" if not tale and named == "" else "等級\n") + String(r.get("grade", "병")), 43)
		gr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		crest.add_child(gr)
	v.add_child(_label(head, 40, Game.INK, Game.font_bold))
	var us0 := int(cfg.get("us_troops", 0))
	var th0 := int(cfg.get("them_troops", 0))
	var us1 := int(us0 * float(r.get("ally_left", 0.0)))
	var th1 := int(th0 * float(r.get("enemy_left", 0.0)))
	v.add_child(_label("우리 %s → %s   ·   %s군 %s → %s" % [Rules.fmt(us0), Rules.fmt(us1), cfg.get("them_name", "적"), Rules.fmt(th0), Rules.fmt(th1)], 30, Game.INK, Game.font_bold))
	var secs := int(r.get("time", 0.0))
	v.add_child(_label("걸린 시간 %d분 %d초 · 처치 %d명(이어 베기 %d) · 받아치기 %d번" % [secs / 60, secs % 60, int(r.get("kills", 0)), int(r.get("streak", 0)), int(r.get("parries", 0))], 26, Game.INK2, Game.font_body))
	if win and r.has("grade_at"):
		_tale_score(v, r)
	elif win:
		_honor_row(v, r.get("honors", {}))
	_ally_row(v, r)
	_review(v, r.get("review", {}), win)
	v.add_child(_label("느낀 점을 알려 주세요: 다시 하고 싶은 정도(0~10), 가장 짜릿했던 순간, 가장 답답했던 순간", 22, Game.HAN, Game.font_body, HORIZONTAL_ALIGNMENT_CENTER, 1000.0))
	if tale:
		if String(r.get("end", "")) != "":
			_side_quote(String(r.end))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 18)
		var again := _button("다시 하기", func() -> void: retry.emit(), 300)
		row.add_child(again)
		row.add_child(_button("영웅 고르기", func() -> void: to_select.emit(), 300))
		row.add_child(_button("처음 화면", func() -> void: to_title.emit(), 300))
		v.add_child(row)
		_focus_later(again)
		return
	if win and named == "jx":
		_side_quote("「오늘 조를 깨뜨리고 모여서 먹자.」 장수들은 아무도 믿지 않았다. — 『사기』 「회음후열전」")
	elif String(r.get("end", "")) != "":
		_side_quote(String(r.end))
	var back := _button("지도로 돌아간다" if win else "이대로 물러난다", func() -> void: to_map.emit(false), 400)
	if win:
		v.add_child(back)
		_focus_later(back)
		return
	# 진 싸움은 작전 회의부터 다시 해 볼 수 있다(지도에는 아직 아무 일도 일어나지 않았다)
	if int(r.get("difficulty", 1)) > 0:
		v.add_child(_label("너무 버거우면 멈춤(%s)에서 난이도를 「쉬움」으로 바꿀 수 있습니다" % ("Start" if Game.pad else "Esc"), 21, Game.INK3, Game.font_body, HORIZONTAL_ALIGNMENT_CENTER, 1000.0))
	var pick := HBoxContainer.new()
	pick.alignment = BoxContainer.ALIGNMENT_CENTER
	pick.add_theme_constant_override("separation", 18)
	var redo := _button("작전 회의부터 다시" if not cfg.get("classic", false) else "처음부터 다시", func() -> void: retry.emit(), 400)
	pick.add_child(redo)
	pick.add_child(back)
	v.add_child(pick)
	_focus_later(redo)


## 전공: 어떻게 이겼는가 넷(war.gd의 honors) — 이름과 한 일, 얻은 만큼 차는 붓 획
func _honor_row(v: VBoxContainer, q: Dictionary) -> void:
	if q.is_empty():
		return
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 26)
	v.add_child(h)
	for i in q.rows.size():
		var x: Array = q.rows[i]
		var c := VBoxContainer.new()
		c.add_theme_constant_override("separation", 0)
		h.add_child(c)
		var bad: bool = int(x[2]) < 0
		c.add_child(_label("%s  %s" % [x[0], x[1]], 22, Game.INK, Game.font_bold, HORIZONTAL_ALIGNMENT_LEFT))
		var bar := Control.new()
		bar.custom_minimum_size = Vector2(196, 26)
		c.add_child(bar)
		var part: float = clampf(float(x[2]) / maxf(1.0, float(x[3])), 0.0, 1.0) if not bad else 0.0
		var full: bool = part >= 0.8
		var txt := ("+%d" % int(x[2])) if not bad else str(int(x[2])).replace("-", "−")
		bar.draw.connect(func() -> void:
			var w := 140.0
			bar.draw_line(Vector2(0, 13), Vector2(w, 13), Color(Game.INK, 0.14), 7.0)
			if part > 0.0:
				bar.draw_line(Vector2(0, 13), Vector2(w * part, 13), Game.HAN if full else Game.INK2, 7.0)
			bar.draw_string(Game.font_bold, Vector2(w + 10.0, 21), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Game.HAN if full or bad else Game.INK2))
	var next := ""
	if String(q.grade) != "갑":
		var up := 0 if String(q.grade) == "을" else 1
		next = "%d점 · 「%s」까지 %d점" % [int(q.score), ["갑", "을"][up], int(q.at[up]) - int(q.score)]
	else:
		next = "%d점 · 크게 이긴 소문이 이웃 성에 퍼진다" % int(q.score)
	v.add_child(_label(next, 22, Game.HAN, Game.font_bold))


## 열전의 점수: 몇 점인지, 다음 등급까지 얼마인지, 무엇이 점수가 되는지
func _tale_score(v: VBoxContainer, r: Dictionary) -> void:
	var at: Array = r.get("grade_at", [])
	if at.size() < 2:
		return
	var score := int(r.get("score", 0))
	var prev: Array = r.get("prev_tale", [])
	var s := "점수  %d" % score
	if score <= int(at[0]):
		var goal: int = int(at[1]) if score <= int(at[1]) else int(at[0])
		s += "   ·   「%s」까지 %d점" % ["을" if goal == int(at[1]) else "갑", goal - score + 1]
	if not prev.is_empty():
		s += "   ·   새 최고 기록! (지난 %d)" % int(prev[0]) if score > int(prev[0]) else "   ·   최고 기록  %d 「%s」" % [int(prev[0]), prev[1]]
	v.add_child(_label(s, 26, Game.HAN, Game.font_bold))
	v.add_child(_label(String(r.get("score_how", "")), 20, Game.INK3, Game.font_body))


## 복기: 이 싸움을 가른 것 셋(war.gd의 review). 인장 · 한 일 · 붓 획 막대, 그 아래 셈 한 줄과 다음에 해 볼 것
func _review(v: VBoxContainer, q: Dictionary, win: bool) -> void:
	if q.is_empty() or q.rows.is_empty():
		return
	var col: Color = Game.HAN if win else Game.INK2
	var pc := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(Game.INK, 0.045)
	box.border_color = Color(Game.INK, 0.35)
	box.border_width_top = 2
	box.border_width_bottom = 2
	box.content_margin_left = 26
	box.content_margin_right = 26
	box.content_margin_top = 12
	box.content_margin_bottom = 12
	pc.add_theme_stylebox_override("panel", box)
	v.add_child(pc)
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", 7)
	pc.add_child(b)
	b.add_child(_label("이 싸움을 가른 것" if win else "밀린 까닭", 28, col, Game.font_bold, HORIZONTAL_ALIGNMENT_LEFT))
	var top := 0.01
	for x in q.rows:
		top = maxf(top, float(x.share))
	for k in q.rows.size():
		var x: Dictionary = q.rows[k]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		b.add_child(h)
		var s := _seal(String(x.seal), 23)
		var st: StyleBoxFlat = s.get_theme_stylebox("panel")
		st.bg_color = col
		st.set_content_margin_all(5)
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(s)
		var l := _label(String(x.text), 25, Game.INK, Game.font_bold, HORIZONTAL_ALIGNMENT_LEFT)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(l)
		var bar := Control.new()
		bar.custom_minimum_size = Vector2(300, 34)
		h.add_child(bar)
		var grow := {"v": 0.0}
		bar.draw.connect(_stroke_bar.bind(bar, grow, float(x.share) / top, float(x.share), col))
		var tw := bar.create_tween()
		tw.tween_interval(0.25 + 0.22 * k)
		tw.tween_method(func(t: float) -> void:
			grow.v = t
			bar.queue_redraw(), 0.0, 1.0, 0.5).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	b.add_child(_label(String(q.sum), 21, Game.INK2, Game.font_body, HORIZONTAL_ALIGNMENT_LEFT))
	if String(q.tip) != "":
		b.add_child(_label("다음에는  " + String(q.tip), 23, Game.HAN, Game.font_bold, HORIZONTAL_ALIGNMENT_LEFT, 940.0))


## 붓으로 그은 막대: 앞은 굵고 끝은 갈라지며 가늘어진다. 오른쪽에 몇 할인지
func _stroke_bar(bar: Control, grow: Dictionary, part: float, share: float, col: Color) -> void:
	var full := 222.0
	var w: float = maxf(10.0, full * part * float(grow.v))
	var mid := bar.size.y * 0.5
	bar.draw_line(Vector2(0, mid), Vector2(full, mid), Color(Game.INK, 0.12), 2.0)
	var up := PackedVector2Array()
	var dn := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		var th: float = 9.5 * (0.55 + 0.45 * minf(1.0, t * 7.0)) * (1.0 - 0.55 * pow(t, 3.0)) + sin(t * 23.0) * 0.7
		up.append(Vector2(w * t, mid - th))
		dn.append(Vector2(w * t - 3.0 * t, mid + th * 0.92))
	dn.reverse()
	bar.draw_colored_polygon(up + dn, Color(col, 0.92))
	for k in 2:
		bar.draw_line(Vector2(w * (0.55 + 0.12 * k), mid - 3.0 + 6.0 * k), Vector2(w * 0.99, mid - 2.0 + 5.0 * k), Color(Game.PAPER, 0.55), 1.6)
	bar.draw_string(Game.font_bold, Vector2(full + 14.0, mid + 8.0), "%d%%" % int(round(share * 100.0 * float(grow.v))), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 23, Game.INK2)


## 함께 싸운 동료: 얼굴 · 벤 수 · 필살기를 쓴 번수. 가장 많이 벤 사람에게 붉은 테
func _ally_row(v: VBoxContainer, r: Dictionary) -> void:
	var list: Array = r.get("allies", [])
	if list.is_empty():
		return
	# 으뜸 공: 벤 수에, 꾀로 무너뜨린 부대 하나를 스무 명으로 쳐서 견준다
	var worth := func(a: Dictionary) -> int: return int(a.kills) + 20 * int(a.get("broke", 0)) + (int(a.get("undone", 0)) if a.get("wise", false) else 0)
	var best := 0
	for a in list:
		best = maxi(best, worth.call(a))
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 34)
	v.add_child(h)
	for a in list:
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 12)
		h.add_child(cell)
		var top: bool = list.size() > 1 and best > 0 and int(worth.call(a)) == best
		var f := Portrait.make(String(a.id), Vector2(92, 92), Portrait.FACE)
		f.frame_col = Game.HAN if top else Game.INK2
		f.frame_w = 4 if top else 2
		cell.add_child(f)
		var tv := VBoxContainer.new()
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.add_theme_constant_override("separation", 0)
		cell.add_child(tv)
		tv.add_child(_label(String(a.name) + ("  으뜸 공" if top else ""), 27, Game.HAN if top else Game.INK, Game.font_bold))
		if a.get("wise", false):
			# 책사: 벤 수가 아니라 꾀가 한 일
			var did := []
			if int(a.get("broke", 0)) > 0:
				did.append("꾀로 무너뜨린 부대 %d" % int(a.broke))
			if int(a.get("undone", 0)) > 0:
				did.append("꾀로 줄인 적 %d명" % int(a.undone))
			tv.add_child(_label(" · ".join(PackedStringArray(did)) if not did.is_empty() else "꾀 %d번" % int(a.skills), 22, Game.INK2))
			if String(a.get("deeds", "")) != "":
				tv.add_child(_label(String(a.deeds), 19, Game.INK3))
			continue
		tv.add_child(_label("처치 %d명 · 「%s」 %d번" % [int(a.kills), a.skill, int(a.skills)], 22, Game.INK2))


## 점수·최고 기록 한 줄, 다음 등급까지 남은 점수와 점수 매기는 법 한 줄
func _score_lines(v: VBoxContainer, r: Dictionary) -> void:
	var score := int(r.get("score", 0))
	var win: bool = r.get("win", false)
	var prev := int(r.get("prev_best", 0))
	var s := "점수  %d" % score
	var new_best := win and prev > 0 and score > prev
	if new_best:
		s += "   ·   새 최고 기록! (지난 %d)" % prev
	elif win and prev > 0:
		var dn: String = Game.DIFFICULTY_NAMES[clampi(int(r.get("difficulty", 1)), 0, 2)]
		s += "   ·   최고 기록  %d (%s)" % [prev, dn]
	v.add_child(_label(s, 32, Game.HAN if new_best else Game.INK, Game.font_bold))
	var how := "처치(동료 몫까지) 한 명 +0.3 · 받아치기 한 번 +8 · 살아남은 우리 군사 한 명 +0.5 · 받은 피해 −0.2"
	var head := ""
	if not win:
		head = "이기면 점수로 등급이 붙습니다(갑 %d점 · 을 %d점 넘게)" % [Game.GRADE_A, Game.GRADE_B]
	elif score <= Game.GRADE_A:
		var goal: int = Game.GRADE_B if score <= Game.GRADE_B else Game.GRADE_A
		var need: int = goal - score + 1
		head = "%s까지 %d점 — 받아치기 %d번이면 됩니다" % ["을" if goal == Game.GRADE_B else "갑", need, ceili(need / 8.0)]
	else:
		head = "갑 %d점 · 을 %d점 넘게" % [Game.GRADE_A, Game.GRADE_B]
	v.add_child(_label(head + "\n" + how, 22, Game.INK3, Game.font_body, HORIZONTAL_ALIGNMENT_CENTER, 1000.0))


# ---------- 멈춤 ----------
func _volume_text() -> String:
	var v := int(roundf(float(Game.settings.volume) * 100.0))
	return "소리 크기: " + ("끔" if v <= 0 else "%d%%" % v)


## 설정 단추들(두 줄): 멈춤 화면과 처음 화면의 「설정」이 함께 쓴다
func _settings_grid(v: Control) -> void:
	# 설정: 누를 때마다 다음 것으로 바뀌고 바로 저장된다
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(grid)
	_setting(grid, func() -> String: return "화면 흔들림: " + ("켬" if Game.settings.shake else "끔"), func() -> void:
		Game.settings.shake = not Game.settings.shake
		Game.save_settings())
	_setting(grid, func() -> String: return "타격 멈춤: " + Game.STOP_NAMES[clampi(int(Game.settings.hit_stop), 0, 2)], func() -> void:
		Game.settings.hit_stop = (int(Game.settings.hit_stop) + 1) % 3
		Game.save_settings())
	_setting(grid, func() -> String: return "피 표현: " + ("붉은 먹" if Game.settings.blood else "검은 먹"), func() -> void:
		Game.settings.blood = not Game.settings.blood
		Game.save_settings())
	_setting(grid, func() -> String: return "난이도: " + Game.DIFFICULTY_NAMES[int(Game.settings.difficulty)], func() -> void:
		Game.settings.difficulty = (int(Game.settings.difficulty) + 1) % 3
		Game.save_settings())
	_setting(grid, func() -> String: return _volume_text(), func() -> void:
		# 100 → 80 → 60 → 40 → 20 → 0(끔) → 100
		var cur := int(roundf(float(Game.settings.volume) * 5.0))
		Game.settings.volume = (5 if cur <= 0 else cur - 1) / 5.0
		Game.apply_volume()
		Game.save_settings())
	_setting(grid, func() -> String: return Game.voice_volume_text(), func() -> void: Game.next_voice_volume())
	_setting(grid, func() -> String: return Game.look_text(), func() -> void:
		Game.settings.look = (int(Game.settings.look) + 1) % Game.LOOK.size()
		Game.save_settings())
	_setting(grid, func() -> String: return Game.zoom_text(), func() -> void: Game.next_zoom())
	_setting(grid, func() -> String: return Game.quality_text(), func() -> void: Game.next_quality())
	_setting(grid, func() -> String: return Game.fullscreen_text(), func() -> void: Game.toggle_fullscreen())
	# 한 번 해 본 조작은 다시 말하지 않으므로, 오랜만에 켠 사람은 처음부터 다시 볼 수 있게
	_setting(grid, func() -> String: return "조작 귀띔: " + ("처음부터 다시" if Game.settings.knows.is_empty() else "해 본 것은 빼고"), func() -> void:
		Game.settings.knows = {}
		Game.save_settings())
	if String(Game.settings.hitch) != "":
		var l := Label.new()
		l.text = "지난 싸움: " + String(Game.settings.hitch)
		l.add_theme_font_size_override("font_size", 20)
		l.add_theme_color_override("font_color", Game.INK2)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)


## 처음 화면의 「기록첩」: 판이 끝나도 남는 것(src/core/album.gd)
func show_album(era: String = "") -> void:
	clear()
	in_settings = true
	var dim := ColorRect.new()
	dim.color = Color(Game.INK, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var book := AlbumView.new()
	book.era = era
	book.add_theme_stylebox_override("panel", _paper_panel())
	book.closed.connect(func() -> void: to_title.emit())
	cc.add_child(book)


func _paper_panel() -> StyleBoxFlat:
	var s := _sb(Color(Game.PAPER, 0.98), Game.INK, 3)
	s.content_margin_left = 34
	s.content_margin_right = 34
	s.content_margin_top = 16
	s.content_margin_bottom = 14
	return s


## 처음 화면의 「불러오기」: 손으로 한 저장과 저절로 한 저장을 한 목록에서
func show_saves() -> void:
	clear()
	in_settings = true
	var dim := ColorRect.new()
	dim.color = Color(Game.PAPER, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _paper_panel())
	cc.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	pc.add_child(v)
	v.add_child(_label("불러오기", 84, Game.INK, Game.font_brush))
	var sv := SavesView.new()
	sv.wide = 1220.0
	sv.tall = 692.0
	sv.picked.connect(func(slot: String) -> void: load_slot.emit(slot))
	sv.emptied.connect(func() -> void: to_title.emit())
	v.add_child(sv)
	var back := _button("돌아가기", func() -> void: to_title.emit(), 520)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(back)
	var b := sv.first()
	(b if b != null else back).call_deferred("grab_focus")


## 처음 화면의 「설정」
func show_settings() -> void:
	clear()
	in_settings = true
	var dim := ColorRect.new()
	dim.color = Color(Game.PAPER, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(880, 0)
	cc.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	pc.add_child(v)
	v.add_child(_label("설정", 96, Game.INK, Game.font_brush))
	_settings_grid(v)
	var back := _button("돌아가기", func() -> void: to_title.emit(), 520)
	v.add_child(back)
	v.add_child(_label("F11  전체 화면 ↔ 창   ·   F3  화면 속도 보기", 21, Game.INK2, Game.font_body, HORIZONTAL_ALIGNMENT_CENTER))
	back.call_deferred("grab_focus")


## 누르면 바뀌는 설정 단추 하나
func _setting(box: Control, text: Callable, change: Callable) -> void:
	var b := _button("", func() -> void: pass, 400)
	b.pressed.connect(func() -> void:
		change.call()
		b.text = text.call())
	b.text = text.call()
	box.add_child(b)


func show_pause(campaign := false, units := false) -> void:
	clear()
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.05, 0.05, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(820, 0)
	cc.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	pc.add_child(v)
	v.add_child(_label("멈춤", 110, Game.INK, Game.font_brush))
	var cont := _button("이어 하기", func() -> void: resume.emit(), 520)
	v.add_child(cont)
	_settings_grid(v)
	if campaign:
		v.add_child(_button("싸움을 맡기고 지도로", func() -> void: to_map.emit(true), 520))
	else:
		v.add_child(_button("처음부터 다시", func() -> void: retry.emit(), 520))
		v.add_child(_button("처음 화면으로", func() -> void: to_title.emit(), 520))
	var keys := "이동 WASD / 왼쪽 스틱  ·  카메라 마우스 / 오른쪽 스틱 (휠: 당기기·밀기)\n약공격 J·왼쪽 클릭 / X  ·  강공격 K·오른쪽 클릭 / Y  ·  회피 Space / A\n막기 Shift / B (맞기 직전이면 받아치기)  ·  대기술 Q / RB\n틈을 친다 E / RT  ·  지휘 화면 Tab / LB  ·  비책 R / 왼쪽 스틱 누르기\n돌격 1 / ↑  ·  지켜라 2 / ↓  ·  따르라 3 / ←  ·  쇠뇌 4 / →\n동료 필살기 Z · X · C / LT 누른 채 X · Y · B" if units or campaign else "이동 WASD / 왼쪽 스틱  ·  카메라 마우스 / 오른쪽 스틱 (휠: 당기기·밀기)\n약공격 J·왼쪽 클릭 / X  ·  강공격 K·오른쪽 클릭 / Y  ·  회피 Space / A\n막기 Shift / B (맞기 직전이면 받아치기)  ·  대기술 Q / RB\n돌격 1 / ↑  ·  지켜라 2 / ↓  ·  쇠뇌 4 / →  ·  신호 E / LB\n동료 필살기 Z · X · C / LT 누른 채 X · Y · B"
	v.add_child(_label(keys, 21, Game.INK2, Game.font_body, HORIZONTAL_ALIGNMENT_CENTER))
	cont.call_deferred("grab_focus")
