class_name ContestView
extends RefCounted
## 겨루는 창: 손님 창(guests_view.gd의 dlg_guest) 아래에 붙는 한 칸(나설 사람 · 방향)과,
## 단추를 누르면 그 창 안에서 벌어지는 설전 · 맡긴 일기토(Stage, 여덟 초쯤 · 누르면 넘어간다 · 끝나면 저절로 닫힌다).
## 셈은 contest.gd, 말은 data/contest.json. 「말을 몰고 나간다」는 싸움 화면(duel.gd)을 빌린다(_ride · back).

const Heroes = preload("res://src/hero/heroes.gd")
const RED := "#B3261E"
const GRAY := "#6B645B"
const GREEN := "#2F6F62"
const CHIPS := 5                       # 나설 사람으로 보이는 얼굴의 수

var m                                  # 천하 지도 화면
var cid := ""
var how := ""
var at := ""
var kind := ""
var by := ""
var _row: Control = null               # 창의 윗줄(글 · 그림)
var _text: Control = null
var _pic: Portrait = null
var _box: VBoxContainer = null         # 고르는 칸
var _apply := Callable()               # 끝을 판에 넣는다(result) → {joined, say, sub}
var _shut := Callable()                # 창을 닫는다
var _stage: Stage = null


func _init(screen) -> void:
	m = screen


func w() -> World:
	return m.w


## 지금 창 안에서 겨루는 중인가(끝난 뒤의 한마디까지는 아니다)
func live() -> bool:
	return _stage != null and is_instance_valid(_stage) and _stage.step == "talk"


## 겨룬 뒤 저절로 닫힐 때를 기다리는 중인가(꼭 누르지 않아도 되는 창 — 시험이 누르는 수를 잴 때 본다)
func closing() -> bool:
	return _stage != null and is_instance_valid(_stage) and _stage.step == "end"


## 사진과 시험: 그 방향으로 겨루어 곧바로 끝까지
func demo(way: String) -> void:
	_start(way)
	_stage.t = 0.0
	_stage.skip()


## 손님 창 아래에 고르는 칸을 붙인다. 나설 사람이 없으면 null
func offer(v: VBoxContainer, row: Control, text: Control, pic: Portrait, x: Dictionary, apply: Callable, shut: Callable) -> Control:
	cid = x.cid
	how = x.how
	at = x.at
	kind = Contest.kind(w(), cid, how)
	_row = row
	_text = text
	_pic = pic
	_apply = apply
	_shut = shut
	var list := Contest.seconds(w(), cid, kind, how == "free")
	if list.is_empty():
		return null
	var ask := String(x.get("by", ""))
	by = ask if ask in list else list[0]
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 8)
	v.add_child(_box)
	_fill(list)
	return _box


func _fill(list: Array) -> void:
	var held: Control = m.get_viewport().gui_get_focus_owner()
	var on_way := String(held.get_meta("way", "")) if held != null and is_instance_valid(held) else ""
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	var wd := w()
	var good := Contest.read(wd, cid)
	# 첫 줄: 무엇으로 겨루나 · 책사의 귀띔(책사가 없으면 소문이 실마리)
	var head: HBoxContainer = m._hbox(_box, 12)
	var seal: Label = m._lbl("一騎" if kind == "duel" else "舌戰", 24, Game.PAPER, Game.font_title)
	seal.add_theme_stylebox_override("normal", m._flat(Game.INK, Game.INK, 0, 9, 1))
	seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(seal)
	var said := ""
	var c: Dictionary = wd.chars[cid]
	if kind == "duel":
		said = "[b]%s 겨루어 이기면 우리 사람이 된다.[/b] [color=%s]무력이 높은 사람을 내보내자.[/color]" % [World.wa(c.name), GRAY]
	else:
		said = "[b]말로 마음을 얻으면 우리 사람이 된다.[/b] "
		if good != "":
			said += "[color=%s]책사 %s — “[b]%s[/b]%s 말하십시오.”[/color]" % [GREEN, wd.cname(Court.holder(wd, "advisor")), Contest.data().ways[good].name, "로" if good != "志" else "으로"]
		else:
			var r := String(Guests.info(cid).get("rumor", ""))
			said += "[color=%s]무엇에 마음이 움직일까%s[/color]" % [GRAY, " — " + r if r != "" else ". 책사가 있으면 귀띔해 준다."]
	if int(c.get("tries", 0)) > 0:
		said += " [color=%s](지난번보다 마음이 누그러졌다)[/color]" % GREEN
	var hl: RichTextLabel = m._rich(said, 22, 1060 if how != "free" else 920)
	hl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(hl)
	if how == "free":
		var out: Button = m._btn("돌아간다", _shut, 130)
		out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(out)
	# 둘째 줄: 왼쪽에 나설 사람, 오른쪽에 단추
	var line: HBoxContainer = m._hbox(_box, 8)
	var shown := list.slice(0, CHIPS)
	if not by in shown:
		shown[-1] = by
	for x in shown:
		line.add_child(_who(x, x == by, list))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(gap)
	var first: Button = null
	if kind == "duel":
		var p := Contest.odds(wd, by, cid, kind)
		first = _big("맡긴다", "이길 몫 %s" % m._pct(p), 250, func() -> void: _start(""))
		line.add_child(first)
		if Heroes.can_front(by):
			line.add_child(_big("말을 몰고 나간다", "직접 본다 · 방향과 꾀를 고른다", 300, func() -> void: _ride()))
	else:
		for y in Contest.WAYS:
			var way: String = y
			var b := _way(way, good, func() -> void: _start(way))
			line.add_child(b)
			if first == null or way == good or way == on_way:
				first = b
	first.call_deferred("grab_focus")


## 나설 사람 한 칸: 얼굴 · 이름 · 힘. 누르면 바꾼다
func _who(x: String, on: bool, list: Array) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(100, 118)
	b.focus_mode = Control.FOCUS_ALL
	var c: Dictionary = w().chars[x]
	b.tooltip_text = "%s — %s" % [c.name, "무력 %d" % int(c["str"]) if kind == "duel" else "지략 %d · 매력 %d(설전은 지략 여섯에 매력 넷)" % [int(c["int"]), int(c.cha)]]
	for st in [["normal", Game.HAN if on else Color(Game.INK4, 0.6)], ["hover", Game.GOLD], ["pressed", Game.GOLD], ["focus", Game.GOLD]]:
		b.add_theme_stylebox_override(st[0], m._flat(Color(Game.PAPER, 0.85 if on else 0.4), st[1], 3 if on or st[0] != "normal" else 2, 2, 2))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	v.add_theme_constant_override("separation", -2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var f: Portrait = m._face(x, 58.0, Game.HAN if on else Game.INK4, 2.0)
	f.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(f)
	for t in [[c.name, 19, Game.INK, Game.font_bold], ["%s %d" % ["무력" if kind == "duel" else "말", roundi(Contest.might(w(), x, kind))], 18, Game.HAN if on else Game.INK3, null]]:
		var l: Label = m._lbl(t[0], t[1], t[2], t[3], 0.0, HORIZONTAL_ALIGNMENT_CENTER)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.clip_text = true
		l.custom_minimum_size.x = 92
		v.add_child(l)
	b.pressed.connect(func() -> void:
		Game.sfx("ui_move", -6.0)
		by = x
		_fill(list))
	return b


func _big(title: String, sub: String, wide: float, cb: Callable) -> Button:
	var b: Button = m._btn("", cb, wide)
	b.custom_minimum_size.y = 118
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	for t in [[title, 28, Game.INK, Game.font_bold], [sub, 20, Game.INK2, null]]:
		var l: Label = m._lbl(t[0], t[1], t[2], t[3], 0.0, HORIZONTAL_ALIGNMENT_CENTER)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	return b


## 방향 단추: 큰 글자 · 이름 · 이길 몫(책사가 마음을 읽었을 때만 방향마다 다르게 보인다)
func _way(way: String, good: String, cb: Callable) -> Button:
	var wd := w()
	var d: Dictionary = Contest.data().ways[way]
	var p := Contest.odds(wd, by, cid, kind, way if good != "" else "")
	var b := _big(d.name, "이길 몫 %s" % m._pct(p) if good != "" else "말재주 %s" % m._pct(p), 178, cb)
	b.tooltip_text = "%s — %s" % [d.name, d.does]
	b.set_meta("way", way)
	var g: Label = m._lbl(way, 34, Game.HAN if way == good else Game.INK3, Game.font_title)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.position = Vector2(12, 4)
	b.add_child(g)
	if way == good:
		b.add_theme_stylebox_override("normal", m._flat(Color(Game.PAPER, 0.8), Game.HAN, 3, 6, 4))
	return b


# ---------- 창 안에서 겨루기 ----------
func _start(way: String) -> void:
	var wd := w()
	var mt := Contest.Match.new(wd, cid, by, kind, way, wd.rng.randi())
	var v := _box.get_parent() as VBoxContainer
	v.custom_minimum_size.y = v.size.y          # 판이 벌어지는 동안 창이 줄었다 늘었다 하지 않게
	var st := Stage.new()
	st.m = m
	st.mt = mt
	st.pic = _pic
	st.apply = _apply
	st.shut = _shut
	st.custom_minimum_size = Vector2(maxf(700.0, _text.size.x), maxf(572.0, _text.size.y))
	_text.visible = false
	_row.add_child(st)
	_row.move_child(st, 0)
	_box.custom_minimum_size.y = _box.size.y
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	for c in _box.get_children():
		c.queue_free()
	st.foot = _box
	_stage = st
	st.begin()


class Stage extends Control:
	const BEAT := 1.45                 # 한 합
	const HIT := 0.45                  # 말이 떨어지고 저울이 움직일 때까지
	const STAY := 3.4                  # 끝난 뒤 저절로 닫힐 때까지

	var m
	var mt: Contest.Match
	var pic: Portrait                  # 오른쪽의 큰 그림(그 사람)
	var foot: VBoxContainer
	var apply: Callable
	var shut: Callable
	var t := 0.0
	var step := "talk"                 # talk · end
	var bust: Portrait
	var lines: VBoxContainer
	var mood: Label
	var ways := {}
	var shown := 0.0                   # 보이는 저울
	var _pool := {}
	var _hit := false
	var _won := false
	var _bar: ProgressBar
	var _res := {}
	var _pic_at := Vector2.ZERO
	var _bust_at := Vector2.ZERO
	var _jolt := [0.0, 0.0]            # 흔들림: 우리 · 그 사람

	func begin() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var wd: World = m.w
		bust = m._bust(mt.by, 236, 307, true)
		bust.position = Vector2(0, 78)
		add_child(bust)
		var nm: Label = m._lbl(wd.cname(mt.by), 34, Game.INK, Game.font_brush, 236, HORIZONTAL_ALIGNMENT_CENTER)
		nm.position = Vector2(0, 386)
		add_child(nm)
		mood = m._lbl("", 22, Game.INK3, Game.font_bold, 0.0, HORIZONTAL_ALIGNMENT_RIGHT)
		add_child(mood)
		lines = VBoxContainer.new()
		lines.position = Vector2(256, 78)
		lines.custom_minimum_size = Vector2(custom_minimum_size.x - 256.0, 0)
		lines.add_theme_constant_override("separation", 9)
		add_child(lines)
		if mt.kind == "debate":
			var h: HBoxContainer = m._hbox(foot, 10)
			h.name = "Ways"
			var l: Label = m._lbl("말을 바꾼다", 21, Game.INK3)
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(l)
			for y in Contest.WAYS:
				var way: String = y
				var b: Button = m._btn("%s %s" % [way, Contest.data().ways[way].name], func() -> void: _turn(way), 132)
				b.focus_mode = Control.FOCUS_NONE
				h.add_child(b)
				ways[way] = b
			var tip: Label = m._lbl("누르면 끝까지 넘긴다", 20, Game.INK4)
			tip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(tip)
			_light()
		else:
			foot.add_child(m._lbl("누르면 끝까지 넘긴다", 20, Game.INK4))
		grab_focus()
		Game.voice_stop()
		Game.sfx("horn" if mt.kind == "duel" else "drum_1", -10.0)
		t = -0.35
		_hit = true

	func _ready() -> void:
		await get_tree().process_frame
		if is_instance_valid(pic):
			_pic_at = pic.position
		if is_instance_valid(bust):
			_bust_at = bust.position

	## 도중에 방향을 바꾼다
	func _turn(way: String) -> void:
		if step == "talk":
			mt.way = way
			_light()

	func _light() -> void:
		for y in ways:
			var on: bool = y == mt.way
			for st in ["normal", "hover", "pressed"]:
				ways[y].add_theme_stylebox_override(st, m._flat(Game.HAN if on else Color(Game.PAPER, 0.5), Game.GOLD if st == "hover" else (Game.HAN if on else Game.INK4), 2, 8, 4))
			for col in ["font_color", "font_hover_color", "font_pressed_color"]:
				ways[y].add_theme_color_override(col, Game.PAPER if on else Game.INK2)

	func _input(e: InputEvent) -> void:
		var go: bool = e.is_action_pressed("ui_accept") or e.is_action_pressed("ui_cancel")
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			go = true
			for y in ways:
				if is_instance_valid(ways[y]) and ways[y].get_global_rect().has_point(e.position):
					go = false
		if go and step == "talk":
			get_viewport().set_input_as_handled()
			skip()

	## 남은 합을 한꺼번에
	func skip() -> void:
		if step != "talk" or t < 0.0:
			return
		if not _hit:
			_land()
		while mt.over == 0:
			_say(false)
			_land()
		shown = mt.g
		_end()

	func _process(delta: float) -> void:
		t += delta
		shown = move_toward(shown, mt.g if _hit else shown, delta * 1.5)
		for i in 2:
			_jolt[i] = move_toward(_jolt[i], 0.0, delta * 2.6)
		if is_instance_valid(bust) and _bust_at != Vector2.ZERO:
			bust.position = _bust_at + Vector2(sin(t * 60.0) * 7.0 * _jolt[0], 0)
		if is_instance_valid(pic) and step == "talk":
			pic.position = _pic_at + Vector2(sin(t * 60.0) * 8.0 * _jolt[1], 0)
		if step == "talk":
			if not _hit and t >= HIT:
				_land()
			elif _hit and t >= (BEAT if lines.get_child_count() > 0 else 0.0):
				if mt.over != 0:
					_end()
				else:
					t = 0.0
					_say(true)
		elif step == "end":
			if is_instance_valid(_bar):
				_bar.value = clampf(t / STAY, 0.0, 1.0)
			if t >= STAY:
				close()
		queue_redraw()

	## 한 합: 이긴 쪽의 말 한 줄
	func _say(live: bool) -> void:
		_won = mt.strike()
		_hit = false
		var d := Contest.data()
		var wd: World = m.w
		var text := ""
		var seal := ""
		if mt.kind == "duel":
			var end := "" if mt.over == 0 else ("win" if mt.over > 0 else "lose")
			text = Contest.fill(_draw_line(end if end != "" else ("us" if _won else "them"), d.blows[end if end != "" else ("us" if _won else "them")]), wd.cname(mt.by), wd.cname(mt.cid))
			seal = "攻" if _won else "守"
		elif _won:
			text = _draw_line(mt.way, d.ours[mt.way])
			seal = mt.way
		else:
			var k := Guests.kind(mt.cid)
			text = _draw_line("them", d.theirs.get(k, d.theirs["꾀"]))
			seal = "答"
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		if not _won and mt.kind == "debate":
			h.alignment = BoxContainer.ALIGNMENT_END
		var s: Label = m._lbl(seal, 25, Game.PAPER, Game.font_title)
		s.add_theme_stylebox_override("normal", m._flat(Game.HAN if _won else Game.INK3, Game.HAN, 0, 6, 0))
		s.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var wide: float = lines.custom_minimum_size.x - 56.0
		var l: Label = m._lbl(text, 24, Game.INK if _won else Game.INK2, null, wide if _won or mt.kind == "duel" else 0.0)
		if not _won and mt.kind == "debate" and l.get_minimum_size().x > wide:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = wide
		if _won or mt.kind == "duel":
			h.add_child(s)
			h.add_child(l)
		else:
			h.add_child(l)
			h.add_child(s)
		for old in lines.get_children():          # 지난 말은 옅어진다
			old.modulate.a = 0.55
		lines.add_child(h)
		if live:
			h.modulate.a = 0.0
			var tw := h.create_tween()
			tw.tween_property(h, "modulate:a", 1.0, 0.16)
			if mt.kind == "duel":
				Game.sfx("clang", -9.0, randf_range(0.92, 1.08))
				if mt.n % 2 == 1:
					Game.sfx("gallop", -16.0)
			else:
				Game.sfx("drum_0", -12.0, 1.15 if _won else 0.85)

	func _draw_line(key: String, pool: Array) -> String:
		if not _pool.has(key) or _pool[key].is_empty():
			_pool[key] = pool.duplicate()
		var i: int = mt.rng.randi() % _pool[key].size()
		var s: String = _pool[key][i]
		_pool[key].remove_at(i)
		return s

	func _land() -> void:
		_hit = true
		_jolt[1 if _won else 0] = 1.0
		if mt.kind == "debate":
			var pool: Array = Contest.data().marks[mt.mood()]
			mood.text = "%s — %s" % [m.w.cname(mt.cid), pool[mt.n % pool.size()]]
			mood.add_theme_color_override("font_color", {"hear": Color("#2F6F62"), "shun": Game.HAN}.get(mt.mood(), Game.INK3))
			mood.reset_size()
			mood.position.x = custom_minimum_size.x - mood.size.x          # 저울의 오른쪽 끝에 맞춘다(그 사람의 초상을 넘지 않게)

	## 끝: 판에 넣고, 도장과 한마디, 저절로 닫히는 단추
	func _end() -> void:
		step = "end"
		t = 0.0
		if is_instance_valid(pic):
			pic.position = _pic_at
		_res = apply.call(mt.result())
		var win: bool = mt.over > 0
		mood.text = ""
		for c in foot.get_children():
			foot.remove_child(c)
			c.queue_free()
		ways = {}
		# 마지막 한마디는 아래 칸에 크게
		var h: HBoxContainer = m._hbox(foot, 18)
		var key := String(_res.get("key", ""))
		# 결과 한 줄은 이름 옆에: 단추 밑에 두면 두 줄이 되어 창이 화면을 넘쳤다
		var sub := String(_res.get("sub", ""))
		var q: Control = m._quote(h, mt.cid, key, 27, 840, String(_res.get("say", "")),
			"   [color=%s][b][font_size=21]%s[/font_size][/b][/color]" % ["#2F6F62" if win else "#6B645B", m._esc(sub)] if sub != "" else "")
		q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if key != "":
			Game.voice(mt.cid, key, 3)
			m._say_now = [mt.cid, key]
			m._mark_bars()
		var bv := VBoxContainer.new()
		bv.add_theme_constant_override("separation", 0)
		h.add_child(bv)
		var ok: Button = m._btn("반갑다" if win else "다음에 다시", func() -> void: close(), 270)
		ok.custom_minimum_size.y = 62
		bv.add_child(ok)
		_bar = ProgressBar.new()
		_bar.show_percentage = false
		_bar.max_value = 1.0
		_bar.custom_minimum_size = Vector2(270, 5)
		_bar.add_theme_stylebox_override("background", m._flat(Color(Game.INK4, 0.3), Game.INK4, 0, 0, 0))
		_bar.add_theme_stylebox_override("fill", m._flat(Game.HAN if win else Game.INK3, Game.HAN, 0, 0, 0))
		bv.add_child(_bar)
		ok.call_deferred("grab_focus")
		if win:
			m._stamp_on(pic, "登用")
			Game.sfx("gong", -8.0)
		else:
			Game.sfx("drum_0", -8.0, 0.7)
		# 목소리가 길면 그만큼 더 머문다
		if Game.voice_playing():
			t = minf(0.0, STAY - 1.0 - Game.voice_len())

	func close() -> void:
		if step == "done":
			return
		step = "done"
		shut.call()

	## 저울: 왼쪽(우리)에서 붉은 붓이 밀고 오른쪽에서 먹이 민다
	func _draw() -> void:
		var wide := custom_minimum_size.x - 8.0
		var y := 50.0
		var x := 4.0 + wide * (0.5 + 0.5 * clampf(shown, -1.0, 1.0))
		draw_line(Vector2(4, y), Vector2(4 + wide, y), Color(Game.INK, 0.16), 14.0)
		for i in 5:
			var o := (i - 2) * 2.6
			var k := 1.0 - absf(i - 2) * 0.28
			draw_line(Vector2(4, y + o), Vector2(x - 4.0 * absf(i - 2), y + o), Color(Game.HAN, 0.85 * k), 3.0)
			draw_line(Vector2(x + 4.0 * absf(i - 2), y + o), Vector2(4 + wide, y + o), Color(Game.INK, 0.62 * k), 3.0)
		draw_line(Vector2(4 + wide * 0.5, y - 15), Vector2(4 + wide * 0.5, y + 15), Color(Game.INK, 0.45), 2.0)
		draw_circle(Vector2(x, y), 15.0, Game.PAPER)
		draw_arc(Vector2(x, y), 15.0, 0.0, TAU, 28, Game.INK, 2.5, true)
		var f: Font = Game.font_title
		var g := "衡"
		draw_string(f, Vector2(x - 10.0, y + 8.0), g, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Game.INK)
		draw_string(Game.font_bold, Vector2(4, 26), m.w.cname(mt.by), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Game.HAN)
		var pc: String = "이길 몫 %s" % m._pct(minf(mt.chance(), 0.99)) if mt.over == 0 else ("이겼다" if mt.over > 0 else "졌다")
		draw_string(Game.font_bold, Vector2(4 + wide * 0.5 - 100.0, 26), pc, HORIZONTAL_ALIGNMENT_CENTER, 200, 20, Game.INK3)


# ---------- 직접: 말을 몰고 나간다 ----------
## 말 위의 일기토(src/battle/duel.gd)만 하는 짧은 싸움터를 연다
func _ride() -> void:
	var wd := w()
	m.gv.unfold()
	m._close_dialog()
	m.direct_battle.emit(setup(wd, cid, by, at), {"kind": "trial", "cid": cid, "by": by, "how": how, "at": at})


static func setup(wd: World, cid: String, by: String, at: String) -> Dictionary:
	var p: Dictionary = wd.provs[at]
	var c: Dictionary = wd.chars[cid]
	var rs := Encounters.relics_of(wd, by)
	var cfg := {"trial": {"id": cid, "by": by, "p": Contest.odds(wd, by, cid, "duel"), "soft": Contest.SOFT * int(c.get("tries", 0))},
		"place": p.name, "hanja": wd.phanja(at), "prov": at, "kind": "field", "terrain": p.terrain, "defending": false, "allies": [], "relics": {"hero": rs.duplicate()} if not rs.is_empty() else {},
		"us_troops": 2400, "them_troops": 1200, "us_train": 60.0, "them_train": 60.0, "ratio": 1.0, "odds": 0.5, "wall": 0.0, "foe_vigor": 1.0,
		"them_name": c.name, "them_color": "#8a7452", "them_seal": "客", "them_leader": c.name, "them_id": cid, "them_lord": false,
		"them_wit": int(c["int"]), "them_wit_id": cid, "them_wit_name": c.name, "hero_id": by, "hero": wd.cname(by),
		"sight": Sight.model_of(wd, at), "sight_name": String(Rules.sight(wd, at).get("name", ""))}
	if Lords.on(wd):
		var us: Dictionary = wd.factions[wd.player]
		cfg.merge({"us_name": us.name, "us_seal": us.seal, "us_color": us.color}, true)
	return cfg


## 겨루고 돌아왔다. 그만두고 나왔으면(result가 비었으면) 맡긴 셈
func back(ctx: Dictionary, result: Dictionary) -> void:
	var wd := w()
	cid = ctx.cid
	how = ctx.how
	at = ctx.at
	var win: bool = result.win if result.has("win") else wd.roll(Contest.odds(wd, ctx.by, cid, "duel"))
	var r: Dictionary = m.gv.settle_bout(cid, how, {"kind": "duel", "by": ctx.by, "way": "", "win": win})
	m.refresh()
	if r.is_empty():
		m._pump()
		return
	Game.sfx("gong" if win else "drum_0", -8.0)
	if String(r.key) != "":
		Game.voice(cid, r.key, 3)
	m._pump()
	if m._dlg == null:
		m.gv._tell(cid, r.say, r.sub, 6.0)
