class_name SavesView
extends VBoxContainer
## 저장을 고르는 목록(M4-9): 임금의 얼굴 · 달 · 땅과 군사 · 저장한 때. 지도의 메뉴와 처음 화면이 함께 쓴다.
##   불러오기   누르면 바로 그 판으로
##   저장하기   맨 위가 새 자리. 이미 있는 자리는 한 번 더 눌러야 덮는다
##   지우기     손으로 한 저장과 밀려난 판만. 한 번 더 눌러야 지운다
## 셈과 파일은 src/strategy/saves.gd. 글자와 단추의 모양은 열어 준 화면의 테마를 물려받는다.

signal picked(slot: String)
signal emptied                        # 마지막 하나를 지웠다

const KINDS := {"hand": "손으로 한 저장", "auto": "저절로 한 저장", "kept": "밀려난 판"}
const COLS := {"hand": "#B3261E", "auto": "#2F6F62", "kept": "#6B645B"}

var saving := false                   # 저장하는 창인가
var wide := 1120.0
var tall := 560.0
var _box: VBoxContainer
var _sc: ScrollContainer
var _ask: Button = null               # 한 번 더 누르기를 기다리는 단추
var _ask_undo := Callable()


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	if saving:
		var slot := Saves.fresh()
		var b := _button("새 자리에 저장한다" if slot != "" else "저장 자리 %d곳이 다 찼다 — 아래에서 하나를 덮거나 지우자" % Saves.MOST, func() -> void: picked.emit(slot))
		b.custom_minimum_size = Vector2(wide, 64)
		b.disabled = slot == ""
		add_child(b)
	_sc = ScrollContainer.new()
	_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sc.follow_focus = true
	add_child(_sc)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 8)
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sc.add_child(_box)
	fill()


func fill() -> void:
	_ask = null
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	var all := Saves.list(["hand"] if saving else ["hand", "auto", "kept"])
	for x in all:
		_box.add_child(_row(x))
	if all.is_empty():
		_box.add_child(_text("손으로 저장한 것이 아직 없다." if saving else "저장한 것이 없다.", 22, Game.INK3))
	_sc.custom_minimum_size = Vector2(wide, clampf(all.size() * 100.0 - 8.0, 40.0, tall))


## 처음 손을 댈 단추
func first() -> Button:
	for b in find_children("*", "Button", true, false):
		if not (b as Button).disabled:
			return b
	return null


func _row(x: Dictionary) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var can_del: bool = x.kind != "auto"
	var b := Button.new()
	b.custom_minimum_size = Vector2(wide - 26.0 - (118.0 if can_del else 0.0), 92)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_stylebox_override("normal", _flat(Color(Game.PAPER, 0.94), Game.INK3, 2))
	for st in ["hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, _flat(Color(Game.PAPER.lerp(Game.GOLD, 0.16), 0.98), Game.HAN, 2))
	b.add_theme_stylebox_override("focus", _flat(Color(0, 0, 0, 0), Game.HAN, 4))
	h.add_child(b)
	var r := HBoxContainer.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.offset_left = 10.0
	r.offset_right = -16.0
	r.add_theme_constant_override("separation", 16)
	b.add_child(r)
	var pic := Portrait.make(x.lord, Vector2(74, 74), Portrait.FACE)
	pic.frame_col = x.color
	pic.frame_w = 3
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(pic)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	r.add_child(v)
	var act := " · %s" % Acts.NAMES[clampi(int(x.act), 0, 4)] if int(x.get("act", 0)) > 0 else ""
	v.add_child(_text("%s — %s" % [x.who, World.key_text(x.now)], 29, Game.INK, Game.font_bold))
	v.add_child(_text("땅 %d곳 · 군사 %s · 장수 %d명 · %s에서 시작%s%s" % [x.lands, Rules.fmt(x.troops), x.people, Eras.info(x.era).get("name", ""), act,
		" (예전 지도)" if x.old else " (끝난 판)" if x.ended != "" else ""], 21, Game.INK2))
	var q := VBoxContainer.new()
	q.alignment = BoxContainer.ALIGNMENT_CENTER
	q.add_theme_constant_override("separation", 2)
	r.add_child(q)
	var k := _text(KINDS[x.kind], 20, Color(COLS[x.kind]), Game.font_bold)
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	q.add_child(k)
	var t := _text(Saves.when_text(x.at), 20, Game.INK3)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	q.add_child(t)
	_ghost(r)
	b.pressed.connect(func() -> void:
		if not saving or _ask == b:
			Game.sfx("ui_ok", -4.0)
			picked.emit(x.slot)
			return
		Game.sfx("ui_move", -8.0)
		var was := k.text
		k.text = "한 번 더 누르면"
		t.text = "여기에 덮어쓴다"
		t.add_theme_color_override("font_color", Game.HAN)
		_wait(b, func() -> void:
			k.text = was
			t.text = Saves.when_text(x.at)
			t.add_theme_color_override("font_color", Game.INK3)))
	b.focus_exited.connect(func() -> void: _calm(b))
	if can_del:
		var d := Button.new()
		d.text = "지우기"
		d.custom_minimum_size = Vector2(110, 92)
		d.focus_mode = Control.FOCUS_ALL
		d.add_theme_font_size_override("font_size", 22)
		h.add_child(d)
		d.pressed.connect(func() -> void:
			if _ask != d:
				Game.sfx("ui_move", -8.0)
				d.text = "정말\n지운다"
				d.add_theme_color_override("font_color", Game.HAN)
				d.add_theme_color_override("font_focus_color", Game.HAN)
				_wait(d, func() -> void:
					d.text = "지우기"
					d.remove_theme_color_override("font_color")
					d.remove_theme_color_override("font_focus_color"))
				return
			Game.sfx("ui_ok", -8.0)
			Saves.erase(x.slot)
			fill()
			if not Saves.any():
				emptied.emit()
			var n := first()
			if n != null:
				n.call_deferred("grab_focus"))
		d.focus_exited.connect(func() -> void: _calm(d))
	return h


func _wait(b: Button, undo: Callable) -> void:
	if _ask != null and _ask != b:
		_calm(_ask)
	_ask = b
	_ask_undo = undo


func _calm(b: Button) -> void:
	if _ask == b and is_instance_valid(b):
		_ask = null
		_ask_undo.call()


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(func() -> void:
		Game.sfx("ui_ok", -4.0)
		cb.call())
	return b


func _text(t: String, size: int, col: Color, f: Font = null) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if f != null:
		l.add_theme_font_override("font", f)
	return l


func _flat(bg: Color, col: Color, w: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = col
	s.set_border_width_all(w)
	s.set_corner_radius_all(2)
	return s


## 단추 위의 글과 그림이 마우스를 가로채지 않게
func _ghost(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in c.get_children():
		if k is Control:
			_ghost(k)
