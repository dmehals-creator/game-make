class_name CampTalk
extends Control
## 막사의 말이 나오는 띠(지도 아래 연대기 자리). 두 사람의 얼굴이 양쪽에 뜨고 차례로 말한다.
## 눌러도 되고(다음 말로) 두면 저절로 지나간다. 하던 일을 막지 않으며, 창이 열리면 물러난다(무엇이 나올지는 src/strategy/talks.gd).

signal over(whole: bool)

const FACE := 124.0
const TAIL := 0.55        # 한 마디가 끝나고 쉬는 동안
var who: Array = []       # 두 사람 id
var names: Array = []
var say: Array = []       # [[인물, 대사 이름]…]
var place := ""
var note := ""            # 다 끝난 뒤 보여 줄 한 줄(부르는 쪽이 on_end로 채운다)
var on_end := Callable()

var _i := -1
var _t := 0.0             # 이 말이 시작된 뒤
var _len := 0.0           # 녹음이 없을 때 이 말이 머무는 동안
var _voiced := false
var _quiet_t := 0.0
var _gone := false
var _faces: Array[Portrait] = []
var _name: Label
var _text: Label
var _sub: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	modulate.a = 0.0
	for k in 2:
		var p := Portrait.make(who[k], Vector2(FACE, FACE), Portrait.FACE, "")
		p.live = true
		p.flip = k == 1
		p.frame_col = Game.INK
		p.frame_w = 2.0
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(p)
		_faces.append(p)
	_name = _label(24, Game.on_paper(Color(Game.world.factions[Game.world.player].color)) if Game.world != null else Game.HAN, Game.font_bold)          # 우리 나라의 색
	_text = _label(34, Game.INK, Game.font_bold)
	_sub = _label(20, Game.INK3, Game.font_body)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_sub.text = place
	_place()
	resized.connect(_place)
	_next()


func _label(sz: int, col: Color, f: Font) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _place() -> void:
	var y := (size.y - FACE) * 0.5 + 1.0
	_faces[0].position = Vector2(26, y)
	_faces[1].position = Vector2(size.x - 26 - FACE, y)
	for f in _faces:
		f.size = Vector2(FACE, FACE)
	_name.position = Vector2(26 + FACE + 26, 22)
	_text.position = Vector2(26 + FACE + 26, 56)
	_text.size = Vector2(size.x - (26 + FACE + 26) * 2.0, 60)
	_sub.position = Vector2(size.x - 26 - FACE - 26 - 420, 20)
	_sub.size = Vector2(420, 28)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Game.PAPER.darkened(0.03))
	draw_rect(Rect2(0, 0, size.x, 3), Game.INK)
	# 말하는 쪽으로 번지는 옅은 붉은 기운
	if _i >= 0 and _i < say.size():
		var left: bool = say[_i][0] == who[0]
		for k in 12:
			var x := k * 26.0
			draw_rect(Rect2(x if left else size.x - x - 26.0, 3, 26, size.y - 3), Color(Game.HAN, 0.075 * (1.0 - k / 12.0)))


func _next() -> void:
	_i += 1
	_t = 0.0
	_quiet_t = 0.0
	if _i < say.size():
		var s: Array = say[_i]
		var k := 0 if s[0] == who[0] else 1
		_name.text = names[k]
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if k == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		_name.size.x = size.x - (26 + FACE + 26) * 2.0
		_text.horizontal_alignment = _name.horizontal_alignment
		_sub.visible = k == 0
		_text.text = Game.voice(s[0], s[1], 2)
		_text.add_theme_font_size_override("font_size", 34 if _text.text.length() <= 34 else 30)
		_voiced = Game.voice_playing() and Game.voice_who == s[0]
		_len = maxf(2.2, _text.text.length() * 0.13)
		for j in 2:
			_faces[j].speaking = _voiced and j == k
			create_tween().tween_property(_faces[j], "modulate", Color.WHITE if j == k else Color(0.62, 0.60, 0.57), 0.2)
	elif _i == say.size():
		if on_end.is_valid():
			note = on_end.call()
		_name.text = ""
		_sub.visible = false
		_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_text.add_theme_font_size_override("font_size", 25)
		_text.add_theme_color_override("font_color", Game.INK2)
		_text.text = note
		_voiced = false
		_len = 3.4
		for j in 2:
			_faces[j].speaking = false
			create_tween().tween_property(_faces[j], "modulate", Color.WHITE, 0.2)
	else:
		leave()
	queue_redraw()


func _process(delta: float) -> void:
	if _gone:
		modulate.a = move_toward(modulate.a, 0.0, delta * 5.0)
		if modulate.a <= 0.0:
			queue_free()
		return
	modulate.a = move_toward(modulate.a, 1.0, delta * 4.0)
	_t += delta
	if _voiced:
		if Game.voice_playing():
			_quiet_t = 0.0
		else:
			_quiet_t += delta
			if _quiet_t >= TAIL:
				_next()
	elif _t >= _len:
		_next()


## 물러난다. 말이 남았으면 다 듣지 못한 것(whole = false)
func leave() -> void:
	if _gone:
		return
	_gone = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _i < say.size() and _voiced and Game.voice_playing():
		Game.voice_stop()
	over.emit(_i >= say.size())


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and _t > 0.25:
		accept_event()
		if _voiced and Game.voice_playing():
			Game.voice_stop()
		_next()
