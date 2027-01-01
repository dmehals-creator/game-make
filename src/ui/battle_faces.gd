extends Control
## 싸움 화면에 얹는 얼굴들
##  - speak(): 아래 가운데에 얼굴과 말 한마디(자막). 목소리가 있으면 입이 움직인다.
##  - officer_cut(): 적장이 나타날 때 화면을 가로지르는 종이 띠(큰 얼굴·이름·한마디)
##  - ult_cut(): 대기술을 쓸 때 위쪽을 스치는 눈매 띠
## 모든 시간은 느린 화면과 상관없이 실제 시간으로 흐른다.

var battle = null               # hud.gd가 넣는다
var sub: PanelContainer
var sub_face: Portrait
var sub_name: Label
var sub_text: Label
var sub_t := 0.0
var sub_life := 0.0
var sub_rank := 0
## 자막 아래쪽 자리(영화 띠가 있으면 그 위)
var lift := 0.0

var cut: Control = null
var cut_t := 0.0
var cut_life := 0.0
var _cut_mat: ShaderMaterial
var _cut_pic: Control
var _cut_txt: Control
var _cut_kind := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Game.PAPER, 0.93)
	sb.border_color = Color(Game.INK, 0.95)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(7)
	sb.content_margin_right = 26
	sub.add_theme_stylebox_override("panel", sb)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sub)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	sub.add_child(h)
	sub_face = Portrait.make("", Vector2(92, 92), Portrait.FACE)
	sub_face.live = true
	h.add_child(sub_face)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -2)
	h.add_child(v)
	sub_name = _label(v, 21, Game.HAN, Game.font_bold)
	sub_text = _label(v, 31, Game.INK, Game.font_bold)
	sub.visible = false


func _label(parent: Control, sz: int, col: Color, f: Font) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


## 말 한마디. 낮은 말은 높은 말이 끝나기 전에는 바꾸지 못한다.
func speak(who: String, name: String, text: String, sec: float, rank: int = 1) -> void:
	if sub.visible and rank < sub_rank and sub_t < sub_life - 0.4:
		return
	var pic := Portrait.has_pic(who)
	sub_face.visible = pic
	if pic:
		sub_face.set_who(who)
	sub_name.text = name
	sub_name.add_theme_color_override("font_color", Game.on_paper(Game.ours) if battle != null and who == battle.hero_id else Game.INK2)
	sub_text.text = "“%s”" % text
	# 긴 말은 두 줄로 나눈다(저절로 줄을 바꾸게 두면 칸의 높이가 한 번 크게 잡힌 채 남는다)
	if Game.font_bold.get_string_size(sub_text.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 31).x > 760.0:
		sub_text.text = _two_lines(sub_text.text)
	sub_t = 0.0
	sub_life = sec
	sub_rank = rank
	sub.visible = true
	sub.reset_size()


## 가운데에 가까운 띄어쓰기에서 나누되, 쉼표나 마침표 뒤를 먼저 고른다
static func _two_lines(s: String) -> String:
	var at := -1
	var best := 1e9
	for i in range(1, s.length() - 1):
		if s[i] != " ":
			continue
		var c := absf(i - s.length() * 0.5) - (s.length() * 0.14 if s[i - 1] in [",", ".", "?", "!", "…"] else 0.0)
		if c < best:
			best = c
			at = i
	return s if at < 0 else s.substr(0, at) + "\n" + s.substr(at + 1)


func hide_speech() -> void:
	sub.visible = false


## 적장의 등장: 이름과 나라, 한마디, 싸움 버릇
func officer_cut(who: String, name: String, side: String, text: String, tip: String, seal: String, col: Color, sec: float = 2.7) -> void:
	_new_cut("officer", 0.17, 400.0, sec, col)
	var S := size
	var px := S.x * 0.50
	if Portrait.has_pic(who):
		var pw := Portrait.talk_width(who, 372.0)
		var p := Portrait.make(who, Vector2(pw, 372), Portrait.BUST)
		p.on_paper = true
		p.live = true
		p.edge = 0.05
		_cut_pic = p
		px = S.x * 0.71 - pw * 0.5
	else:
		var l := Label.new()
		l.text = seal
		l.add_theme_font_override("font", Game.font_title)
		l.add_theme_font_size_override("font_size", 250)
		l.add_theme_color_override("font_color", Color(col, 0.55))
		l.custom_minimum_size = Vector2(760, 372)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_cut_pic = l
	cut.add_child(_cut_pic)
	_cut_pic.set_meta("x", px)
	_cut_pic.position = Vector2(px, 14)
	_cut_txt = VBoxContainer.new()
	_cut_txt.set_meta("x", S.x * 0.12)
	_cut_txt.position = Vector2(S.x * 0.12, 44.0 if text.length() < 29 else 30.0)          # 두 줄이 되는 말이면 조금 위에서
	(_cut_txt as VBoxContainer).add_theme_constant_override("separation", 2)
	cut.add_child(_cut_txt)
	_label(_cut_txt, 28, Game.INK3, Game.font_bold).text = side
	_label(_cut_txt, 128, Game.INK, Game.font_brush).text = name
	if text != "":
		var tl := _label(_cut_txt, 36, Game.HAN, Game.font_bold)
		tl.custom_minimum_size.x = S.x * 0.455          # 얼굴 앞에서 줄을 바꾼다
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.text = "“%s”" % text
	if tip != "":
		_label(_cut_txt, 24, Game.INK2, Game.font_bold).text = tip


## 대기술: 눈매가 스치고 큰 붓글씨
func ult_cut(who: String, title: String, small: String, sec: float = 0.95) -> void:
	_new_cut("ult", 0.105, 232.0, sec, Game.HAN)
	var S := size
	var p := Portrait.make(who, Vector2(S.x * 0.56, 196), Portrait.EYES)
	p.on_paper = true
	p.edge = 0.06
	_cut_pic = p
	cut.add_child(p)
	p.set_meta("x", S.x * 0.40)
	p.position = Vector2(S.x * 0.40, 18)
	_cut_txt = HBoxContainer.new()
	(_cut_txt as HBoxContainer).add_theme_constant_override("separation", 22)
	_cut_txt.set_meta("x", S.x * 0.09)
	_cut_txt.position = Vector2(S.x * 0.09, 26)
	cut.add_child(_cut_txt)
	_label(_cut_txt, 140, Game.HAN, Game.font_brush).text = title
	var sl := _label(_cut_txt, 30, Game.INK, Game.font_title)
	sl.text = small
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER


## 동료의 필살기: 위쪽 가운데의 짧은 붓질(양옆의 군세와 전장 지도는 그대로 보인다)
func ally_cut(who: String, name: String, title: String, small: String, sec: float = 1.05) -> void:
	_new_cut("ally", 0.13, 186.0, sec, Game.HAN, 0.27, 0.865)
	var W := cut.size.x
	var p := Portrait.make(who, Vector2(W * 0.52, 152), Portrait.EYES)
	p.on_paper = true
	p.edge = 0.07
	_cut_pic = p
	cut.add_child(p)
	_cut_pic.set_meta("x", W * 0.49)
	p.position = Vector2(W * 0.49, 17)
	_cut_txt = VBoxContainer.new()
	_cut_txt.add_theme_constant_override("separation", -12)
	_cut_txt.set_meta("x", W * 0.13)
	_cut_txt.position = Vector2(W * 0.13, 23)
	cut.add_child(_cut_txt)
	_label(_cut_txt, 28, Game.INK2, Game.font_bold).text = name + "   " + small
	_label(_cut_txt, 92, Game.HAN, Game.font_brush).text = title


## 협공: 두 사람의 눈매가 양쪽에서 마주 스치고 가운데에 큰 붓글씨
func duo_cut(a: String, b: String, title: String, small: String, mean: String = "", sec: float = 1.6) -> void:
	_new_cut("duo", 0.12, 268.0, sec, Game.HAN)
	var S := size
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cut.add_child(box)
	_cut_pic = box
	box.set_meta("x", 0.0)
	var k := 0
	for who in [a, b]:
		if Portrait.has_pic(who):
			var p := Portrait.make(who, Vector2(S.x * 0.40, 228), Portrait.EYES)
			p.on_paper = true
			p.edge = 0.07
			p.position = Vector2(S.x * (0.02 if k == 0 else 0.60), 20)
			box.add_child(p)
		k += 1
	_cut_txt = VBoxContainer.new()
	(_cut_txt as VBoxContainer).add_theme_constant_override("separation", -26)
	(_cut_txt as VBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	cut.add_child(_cut_txt)
	var l1 := _label(_cut_txt, 168 if title.length() <= 2 else 122, Game.HAN, Game.font_brush)
	l1.text = title
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var l2 := _label(_cut_txt, 34, Game.INK, Game.font_title)
	l2.text = small
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if mean != "":
		(_cut_txt as VBoxContainer).add_theme_constant_override("separation", -12)
		var l3 := _label(_cut_txt, 24, Game.INK2, Game.font_bold)
		l3.text = mean
		l3.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cut_txt.reset_size()
	_cut_txt.set_meta("x", S.x * 0.5 - _cut_txt.size.x * 0.5)
	_cut_txt.position = Vector2(S.x * 0.5 - _cut_txt.size.x * 0.5, 6)


## x0·x1: 띠가 시작하고 끝나는 곳(화면 너비의 몇 할)
func _new_cut(kind: String, y: float, h: float, sec: float, col: Color, x0: float = 0.0, x1: float = 1.0) -> void:
	if cut != null:
		cut.queue_free()
	_cut_kind = kind
	cut = Control.new()
	cut.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cut.position = Vector2(size.x * x0, size.y * y)
	cut.size = Vector2(size.x * (x1 - x0), h)
	add_child(cut)
	move_child(cut, 0)
	var band := ColorRect.new()
	band.size = cut.size
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cut_mat = ShaderMaterial.new()
	_cut_mat.shader = load("res://src/ui/brush_band.gdshader")
	_cut_mat.set_shader_parameter("px", cut.size)
	_cut_mat.set_shader_parameter("line", col)
	_cut_mat.set_shader_parameter("seed", randf() * 40.0)
	_cut_mat.set_shader_parameter("head", 0.0)
	_cut_mat.set_shader_parameter("rag", 1.0 if x1 < 1.0 else 0.0)
	band.material = _cut_mat
	cut.add_child(band)
	cut_t = 0.0
	cut_life = sec


func busy() -> bool:
	return cut != null and cut_t < cut_life - 0.2


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.0001)
	if sub.visible:
		sub_t += real
		var talking := sub_face.cid != "" and Game.voice_who == sub_face.cid
		if sub_t >= sub_life and not talking:
			sub.visible = false
		var a := minf(1.0, sub_t / 0.12)
		if not talking:
			a = minf(a, maxf(0.0, (sub_life - sub_t) / 0.35))
		sub.modulate.a = a
		# 가운데에 두되, 왼쪽 아래 영웅 칸과 겹치면 오른쪽으로 비킨다
		var x := (size.x - sub.size.x) * 0.5
		if battle != null and battle.show_hud and battle.hud != null and battle.hud.letterbox <= 0.01:
			x = maxf(x, 628.0)
		sub.position = Vector2(x, size.y - 80.0 - maxf(92.0, sub.size.y - 14.0) - lift + (1.0 - minf(1.0, sub_t / 0.16)) * 18.0)
	if cut != null:
		cut_t += real
		var into := 0.26 if _cut_kind == "officer" else 0.16
		var out := 0.28 if _cut_kind == "officer" else 0.18
		var hd := clampf(cut_t / into, 0.0, 1.0)
		var tl := clampf((cut_t - (cut_life - out)) / out, 0.0, 1.0)
		# 짧은 띠는 왼쪽 끝이 마른 붓처럼 갈라지게 덜 그린다
		_cut_mat.set_shader_parameter("head", (1.0 - pow(1.0 - hd, 2.0)) * (0.86 if _cut_kind == "ally" else 1.0))
		_cut_mat.set_shader_parameter("tail", tl)
		var e := 1.0 - pow(1.0 - hd, 3.0)
		var drift := cut_t * (12.0 if _cut_kind == "officer" else (0.0 if _cut_kind == "duo" else 46.0))
		var fade := e * (1.0 - tl)
		_cut_pic.position.x = float(_cut_pic.get_meta("x")) + (1.0 - e) * 420.0 - drift
		if _cut_kind == "duo":
			# 두 얼굴이 가운데로 다가든다
			_cut_pic.position.x = 0.0
			for i in _cut_pic.get_child_count():
				var c: Control = _cut_pic.get_child(i)
				if not c.has_meta("x"):
					c.set_meta("x", c.position.x)
				c.position.x = float(c.get_meta("x")) + (-1.0 if i == 0 else 1.0) * ((1.0 - e) * 360.0 - cut_t * 26.0)
		_cut_pic.modulate.a = fade
		_cut_txt.position.x = float(_cut_txt.get_meta("x")) - (1.0 - e) * 140.0 + drift * 0.5
		_cut_txt.modulate.a = fade
		if cut_t >= cut_life:
			cut.queue_free()
			cut = null
