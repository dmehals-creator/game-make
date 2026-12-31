class_name ContestView
extends RefCounted
## 겨루는 창: 손님 창(guests_view.gd의 dlg_guest) 아래에 붙는 한 칸(나설 사람 · 단추)과, 단추를 누르면 그 창 안에서 벌어지는 겨루기.
##   맡긴다            Stage. 여덟 초쯤 · 누르면 넘어간다 · 끝나면 저절로 닫힌다(설전 · 일기토)
##   말로 겨룬다        Debate(M4-9). 상대의 말과 낯빛을 읽고 셋 가운데 하나로 받아친다. 여섯 마디, 1분쯤. 지닌 보물을 꺼내 들 수 있다
##   말을 몰고 나간다    싸움 화면(duel.gd)을 빌린다(_ride · back)
## 이길 몫은 숫자로 보이지 않는다(운영자: "확률 표시가 있으니 그런 것 같아"). 셈은 contest.gd, 말은 data/contest.json · data/debate.json

const Heroes = preload("res://src/hero/heroes.gd")
const RelicArt = preload("res://src/ui/relic_art.gd")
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


## 사진과 시험: 겨루어 곧바로 끝까지. way가 "talk"면 직접 하는 설전
func demo(way: String) -> void:
	_start(way == "talk")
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
		said = "[b]말로 마음을 얻으면 우리 사람이 된다.[/b] %s %s. " % [World.i_ga(wd.cname(by)), Contest.weigh(wd, by, cid, kind)]
		if good != "":
			said += "[color=%s]책사 %s — “[b]%s[/b]에 약한 사람입니다.”[/color]" % [GREEN, wd.cname(Court.holder(wd, "advisor")), Contest.data().ways[good].name]
		else:
			said += "[color=%s]책사가 있으면 그 사람의 속을 귀띔해 준다.[/color]" % GRAY
	var tries := int(c.get("tries", 0))
	if tries > 0:
		said += " [color=%s](%s)[/color]" % [RED if tries >= Contest.LAST - 1 else GREEN, "이번에도 얻지 못하면 다른 임금에게 간다" if tries >= Contest.LAST - 1 else "지난번보다 마음이 누그러졌다"]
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
		first = _big("맡긴다", Contest.weigh(wd, by, cid, kind), 250, func() -> void: _start(false))
		line.add_child(first)
		if Heroes.can_front(by):
			line.add_child(_big("말을 몰고 나간다", "직접 본다 · 방향과 꾀를 고른다", 300, func() -> void: _ride()))
	else:
		var bag := Contest.tools(wd, by)          # 지닌 보물은 설전에서 꺼내 들 수 있다
		first = _big("말로 겨룬다", "말과 낯빛을 읽고 받아친다" if bag.is_empty() else "지닌 %s 꺼내 들 수 있다" % World.eul(String(Encounters.relic(bag[0]).name)) if bag.size() == 1 else "지닌 보물 %d가지를 꺼낼 수 있다" % bag.size(), 300, func() -> void: _start(true))
		first.set_meta("way", "talk")
		var all := _big("맡긴다", "%s의 말재주에" % wd.cname(by), 230, func() -> void: _start(false))
		all.set_meta("way", "auto")
		for b in [first, all]:
			line.add_child(b)
		if on_way == "auto":
			first = all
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
	var b: Button = m._laid(m._btn("", cb, wide))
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


# ---------- 창 안에서 겨루기 ----------
## talk = 직접 하는 설전, 아니면 맡긴 겨루기
func _start(talk: bool) -> void:
	var wd := w()
	var live_talk := talk and kind == "debate"
	var mt: Contest.Match = Contest.Talk.new(wd, cid, by, wd.rng.randi(), World.level) if live_talk else Contest.Match.new(wd, cid, by, kind, Contest.read(wd, cid) if kind == "debate" else "", wd.rng.randi())
	var v := _box.get_parent() as VBoxContainer
	v.custom_minimum_size.y = v.size.y          # 판이 벌어지는 동안 창이 줄었다 늘었다 하지 않게
	var st: Stage = Debate.new() if live_talk else Stage.new()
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

	func _input(e: InputEvent) -> void:
		var go: bool = e.is_action_pressed("ui_accept") or e.is_action_pressed("ui_cancel") or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT)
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
		_shake(delta)
		if step == "talk":
			_talk(delta)
		elif step == "end":
			if is_instance_valid(_bar):
				_bar.value = clampf(t / STAY, 0.0, 1.0)
			if t >= STAY:
				close()
		queue_redraw()

	func _shake(delta: float) -> void:
		shown = move_toward(shown, mt.g if _hit else shown, delta * 1.5)
		for i in 2:
			_jolt[i] = move_toward(_jolt[i], 0.0, delta * 2.6)
		if is_instance_valid(bust) and _bust_at != Vector2.ZERO:
			bust.position = _bust_at + Vector2(sin(t * 60.0) * 7.0 * _jolt[0], 0)
		if is_instance_valid(pic) and step == "talk":
			pic.position = _pic_at + Vector2(sin(t * 60.0) * 8.0 * _jolt[1], 0)

	func _talk(_delta: float) -> void:
		if not _hit and t >= HIT:
			_land()
		elif _hit and t >= (BEAT if lines.get_child_count() > 0 else 0.0):
			if mt.over != 0:
				_end()
			else:
				t = 0.0
				_say(true)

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
			var way: String = mt.way if mt.way != "" and mt.rng.randf() < 0.5 else Contest.WAYS[mt.rng.randi() % 3]
			text = _draw_line(way, d.ours[way])
			seal = way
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
			var pool: Array = Contest.data().marks["hear" if _won else "shun"]
			mood.text = "%s — %s" % [m.w.cname(mt.cid), pool[mt.n % pool.size()]]
			mood.add_theme_color_override("font_color", Color("#2F6F62") if _won else Game.HAN)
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
		var pc := "이겼다" if mt.over > 0 else "졌다" if mt.over < 0 else "몰아친다" if shown > 0.35 else "밀린다" if shown < -0.35 else "팽팽하다"
		if mood.text == "":          # 낯빛을 적는 동안에는 비켜 준다
			draw_string(Game.font_bold, Vector2(4 + wide * 0.5 - 100.0, 26), pc, HORIZONTAL_ALIGNMENT_CENTER, 200, 20, Game.INK3)


# ---------- 직접: 말로 겨룬다 ----------
## 위에 마음의 저울과 남은 말, 가운데 상대의 말 · 낯빛 · 대답할 틈, 아래에 답 셋과 지닌 보물
class Debate extends Stage:
	const RULE := "[color=#6B645B]따지는 말에는[/color] [b]뜻[/b][color=#6B645B]으로  ·  잇속을 재는 말에는[/color] [b]이치[/b][color=#6B645B]로  ·  뜻을 세우는 말에는[/color] [b]실속[/b][color=#6B645B]으로[/color]"
	const NAMES := {"理": "이치로", "利": "실속으로", "志": "뜻으로"}
	const INNER := {"理": "앞뒤를 따지고 있었다", "利": "잇속을 재고 있었다", "志": "뜻을 세우고 있었다"}
	const HEART := ["돌아앉았다", "듣고 있다", "솔깃하다", "마음이 기운다", "거의 다 열렸다"]

	var tk: Contest.Talk
	var sub := "ask"                   # ask 묻는 중 · told 대답한 뒤
	var left := 0.0                    # 대답할 틈
	var stay := 2.0
	var _col: VBoxContainer
	var _said: Label
	var _face: RichTextLabel
	var _time: ProgressBar
	var _told: VBoxContainer
	var _stamp: Label
	var _rule: Control
	var _ans := {}                     # {갈래나 tool:보물: 단추}
	var _txt := {}                     # {갈래: 글}
	var _last := "理"
	var _was := 0.0                    # 방금 움직이기 전의 저울(움직인 만큼을 밝게)
	var _tick := 99

	func begin() -> void:
		tk = mt
		_hit = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var wd: World = m.w
		var W := custom_minimum_size.x
		bust = m._bust(mt.by, 236, 307, true)
		bust.position = Vector2(0, 78)
		add_child(bust)
		var nm: Label = m._lbl(wd.cname(mt.by), 34, Game.INK, Game.font_brush, 236, HORIZONTAL_ALIGNMENT_CENTER)
		nm.position = Vector2(0, 386)
		add_child(nm)
		mood = m._lbl("", 22, Game.INK3)
		add_child(mood)
		_col = VBoxContainer.new()
		_col.position = Vector2(256, 82)
		_col.custom_minimum_size = Vector2(W - 256.0, 0)
		_col.add_theme_constant_override("separation", 10)
		add_child(_col)
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", m._flat(Color(Game.PAPER, 0.96), Game.INK, 2, 18, 12))
		_col.add_child(pc)
		_said = m._lbl("", 31, Game.INK, Game.font_bold, W - 256.0 - 40.0)
		_said.custom_minimum_size.y = 176          # 네 줄까지. 말마다 칸이 오르내리지 않게
		_said.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pc.add_child(_said)
		_face = m._rich("", 22, W - 256.0)
		_col.add_child(_face)
		_time = ProgressBar.new()
		_time.show_percentage = false
		_time.max_value = 1.0
		_time.custom_minimum_size = Vector2(W - 256.0, 9)
		_time.add_theme_stylebox_override("background", m._flat(Color(Game.INK, 0.13), Game.INK4, 0, 0, 0))
		_col.add_child(_time)
		_told = VBoxContainer.new()
		_told.add_theme_constant_override("separation", 8)
		_col.add_child(_told)
		_stamp = m._lbl("", 128, Game.HAN, Game.font_title)
		_stamp.add_theme_constant_override("outline_size", 14)
		_stamp.add_theme_color_override("font_outline_color", Color(Game.PAPER, 0.8))
		_stamp.visible = false
		_stamp.z_index = 3
		add_child(_stamp)
		_buttons()
		Game.voice_stop()
		Game.sfx("drum_1", -10.0)
		shown = tk.g
		_was = tk.g
		_next()

	## 아래 칸: 규칙 한 줄과 답 셋, 지닌 보물
	func _buttons() -> void:
		foot.custom_minimum_size.y = 0
		foot.alignment = BoxContainer.ALIGNMENT_BEGIN
		_rule = m._rich(RULE, 21, 1180)
		foot.add_child(_rule)
		var h: HBoxContainer = m._hbox(foot, 10)
		var bag := Contest.tools(m.w, mt.by)
		var slim := 146.0 if bag.size() < 2 else 126.0
		var wide := (1180.0 - 10.0 * (2 + bag.size()) - slim * bag.size()) / 3.0
		_tall = 172.0 if bag.size() < 2 else 206.0          # 보물이 둘이면 답의 칸이 좁아져 다섯 줄까지 간다
		var i := 0
		for y in Contest.WAYS:
			var way: String = y
			i += 1
			var b := _slot(wide, func() -> void: _give(way))
			var v: VBoxContainer = b.get_meta("box")
			var top := HBoxContainer.new()
			top.add_theme_constant_override("separation", 8)
			top.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_child(top)
			var s: Label = m._lbl(way, 27, Game.PAPER, Game.font_title)
			s.add_theme_stylebox_override("normal", m._flat(Game.HAN, Game.HAN, 0, 6, 0))
			top.add_child(s)
			var n: Label = m._lbl(NAMES[way], 25, Game.INK, Game.font_bold)
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			top.add_child(n)
			top.add_child(m._lbl(str(i), 19, Game.INK4))
			var l: Label = m._lbl("", 22, Game.INK2, null, wide - 26.0)
			l.size_flags_vertical = Control.SIZE_EXPAND_FILL
			v.add_child(l)
			_txt[way] = l
			for c in [s, n, l] + top.get_children():
				c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			h.add_child(b)
			_ans[way] = b
		for r in bag:
			var id: String = "tool:" + r
			var d: Dictionary = Contest.talk().tools[r]
			i += 1
			var b := _slot(slim, func() -> void: _give(id))
			var v: VBoxContainer = b.get_meta("box")
			v.alignment = BoxContainer.ALIGNMENT_CENTER
			var a: Control = RelicArt.make(Encounters.relic(r).get("pic", ""), 74.0, false)
			a.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			v.add_child(a)
			var l: Label = m._lbl(d.do, 20, Color("#7A3B6B"), Game.font_bold, slim - 20.0, HORIZONTAL_ALIGNMENT_CENTER)
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_child(l)
			b.tooltip_text = "%s — %s" % [Encounters.relic(r).get("name", ""), "이 겨루기가 끝날 때까지 상대의 속이 보인다" if d.get("eye", false) else "한 번, 반드시 통한다"]
			h.add_child(b)
			_ans[id] = b

	var _tall := 172.0

	func _slot(wide: float, cb: Callable) -> Button:
		var b: Button = m._laid(m._btn("", cb, wide))
		b.custom_minimum_size.y = _tall
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
		v.offset_top = 8
		v.offset_bottom = -6
		v.add_theme_constant_override("separation", 4)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		b.set_meta("box", v)
		return b

	## 상대가 입을 연다
	func _next() -> void:
		sub = "ask"
		t = 0.0
		tk.next()
		left = tk.secs() + (4.0 if tk.n == 0 else 0.0)          # 첫 마디는 규칙을 읽을 틈까지
		_tick = 99
		_was = tk.g
		_said.text = "“%s”" % tk.now.say
		_said.add_theme_color_override("font_color", Game.INK)
		for c in _told.get_children():
			c.queue_free()
		_stamp.visible = false
		_show_face()
		for y in _txt:
			_txt[y].text = tk.now.a[y]
		for y in _ans:
			_ans[y].disabled = false
			_ans[y].modulate.a = 1.0
		_said.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_said, "modulate:a", 1.0, 0.2)
		Game.sfx("drum_0", -12.0, 1.1)
		if _ans.has(_last):
			_ans[_last].call_deferred("grab_focus")

	func _show_face() -> void:
		var by: String = tk.now.by
		var who := ""
		if tk.now.read and by != mt.by:
			who = "책사 %s의 귀띔 — " % m.w.cname(by)
		_face.text = "[color=%s]%s%s[/color]" % ["#2F6F62" if tk.now.read else "#6B645B", who, tk.now.face + "."]

	func _give(gave: String) -> void:
		if step != "talk" or sub != "ask" or t < 0.12:
			return
		_was = tk.g
		var r := tk.give(gave)
		if r.how == "open":
			_ans[gave].queue_free()
			_ans.erase(gave)
			_show_face()
			_face.pivot_offset = _face.size * 0.5
			_flash(gave.trim_prefix("tool:"))
			left = tk.secs()
			Game.sfx("gong", -12.0, 1.3)
			_ans[_last].call_deferred("grab_focus")
			return
		if gave in Contest.WAYS:
			_last = gave
		sub = "told"
		t = 0.0
		stay = 1.5 + 0.03 * (String(r.say).length() + String(r.back).length())
		for y in _ans:
			_ans[y].disabled = true
			_ans[y].modulate.a = 1.0 if y == gave else 0.45
		_said.add_theme_color_override("font_color", Game.INK3)
		if r.say != "":
			_told.add_child(m._lbl(r.say, 25, Game.HAN, Game.font_bold, _col.custom_minimum_size.x))
		var inner := ""
		if tk.now.word != tk.now.real:          # 겉말과 속이 달랐다: 무엇이었는지 알려 준다
			inner = "   [color=#7A3B6B](속으로는 %s)[/color]" % INNER[tk.now.real]
		_told.add_child(m._rich("[b]“%s”[/b]%s" % [m._esc(r.back), inner], 24, _col.custom_minimum_size.x))
		var good: bool = r.how == "hit"
		_jolt[1 if good else 0] = 1.0 if r.how != "same" else 0.3
		_mark({"hit": "通", "same": "平", "miss": "塞", "late": "塞"}[r.how], good)
		if gave.begins_with("tool:"):
			_flash(gave.trim_prefix("tool:"))
			_ans[gave].queue_free()
			_ans.erase(gave)
		Game.sfx("drum_1" if good else "drum_0", -5.0 if good else -8.0, 1.0 if good else 0.7)
		if good and tk.over > 0:
			Game.sfx("clang", -14.0)

	## 큰 도장 하나가 찍힌다: 통함 · 비김 · 막힘
	func _mark(g: String, good: bool) -> void:
		_stamp.text = g
		_stamp.add_theme_color_override("font_color", Game.HAN if good else Game.INK)
		_stamp.reset_size()
		# 그 사람의 초상 위에 찍힌다(글을 가리지 않게)
		_stamp.position = Vector2(custom_minimum_size.x + 292.0, 356.0)
		_stamp.pivot_offset = _stamp.size * 0.5
		_stamp.rotation = -0.14 if good else 0.1
		_stamp.scale = Vector2(2.1, 2.1)
		_stamp.modulate.a = 0.0
		_stamp.visible = true
		var tw := create_tween().set_parallel()
		tw.tween_property(_stamp, "scale", Vector2.ONE, 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(_stamp, "modulate:a", 0.88, 0.12)

	## 꺼내 든 보물이 크게 떠올랐다 사라진다
	func _flash(r: String) -> void:
		var a: Control = RelicArt.make(Encounters.relic(r).get("pic", ""), 230.0)
		a.position = Vector2(4, 116)
		a.size = Vector2(230, 230)
		a.pivot_offset = Vector2(115, 115)
		a.scale = Vector2(0.5, 0.5)
		a.z_index = 4
		add_child(a)
		var tw := a.create_tween()
		tw.tween_property(a, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(1.3)
		tw.tween_property(a, "modulate:a", 0.0, 0.3)
		tw.tween_callback(a.queue_free)

	func _input(e: InputEvent) -> void:
		if step != "talk":
			return
		if sub == "told":
			var go: bool = e.is_action_pressed("ui_accept") or e.is_action_pressed("ui_cancel") or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT)
			if go:
				get_viewport().set_input_as_handled()
				if t > 0.3:
					t = 99.0
		elif e is InputEventKey and e.pressed and not e.echo and e.keycode >= KEY_1 and e.keycode <= KEY_9:
			var ks := _ans.keys()
			var i: int = e.keycode - KEY_1
			if i < ks.size():
				get_viewport().set_input_as_handled()
				_give(ks[i])

	func _talk(delta: float) -> void:
		if sub == "ask":
			left -= delta
			var f := clampf(left / tk.secs(), 0.0, 1.0)
			_time.value = f
			_time.add_theme_stylebox_override("fill", m._flat(Game.HAN if left < 4.0 else Game.INK2, Game.HAN, 0, 0, 0))
			if left < 4.0 and ceili(left) < _tick:
				_tick = ceili(left)
				Game.sfx("ui_move", -8.0, 0.7)
			if left <= 0.0:
				_give("")
		elif t >= stay:
			if tk.over != 0:
				shown = tk.g
				_end()
			else:
				_next()

	## 남은 말을 그 사람에게 맡긴다(시험과 사진)
	func skip() -> void:
		if step != "talk":
			return
		while tk.over == 0:
			if sub != "ask":
				tk.next()
			sub = "told"
			tk.give(tk.wise())
		shown = tk.g
		_end()

	func _end() -> void:
		_stamp.visible = false
		_time.visible = false
		foot.alignment = BoxContainer.ALIGNMENT_CENTER
		super()
		for c in _told.get_children():
			c.queue_free()
		_said.text = "여섯 마디 가운데 %d마디가 통했다." % tk.log.filter(func(x): return x.how == "hit").size() if tk.over < 0 and tk.n >= Contest.Talk.SPAN else ("%d마디 만에 마음을 다 열었다." % tk.n if tk.over > 0 else "%d마디 만에 돌아앉았다." % tk.n)
		_face.text = ""

	## 마음의 저울: 붉은 붓이 오른쪽 끝의 「心」에 닿으면 이긴다. 오른쪽 위의 점은 남은 말
	func _draw() -> void:
		var wide := custom_minimum_size.x - 34.0
		var y := 52.0
		var x := 4.0 + wide * clampf((shown + 1.0) * 0.5, 0.0, 1.0)
		var x0 := 4.0 + wide * clampf((_was + 1.0) * 0.5, 0.0, 1.0)
		draw_line(Vector2(4, y), Vector2(4 + wide, y), Color(Game.INK, 0.16), 15.0)
		for i in 5:
			var o := (i - 2) * 2.7
			var k := 1.0 - absf(i - 2) * 0.28
			draw_line(Vector2(4, y + o), Vector2(maxf(4.0, x - 5.0 * absf(i - 2)), y + o), Color(Game.HAN, 0.88 * k), 3.2)
		if sub == "told" and absf(x - x0) > 2.0:          # 방금 움직인 만큼
			draw_line(Vector2(minf(x, x0), y), Vector2(maxf(x, x0), y), Color(Game.GOLD if x > x0 else Game.INK, 0.55), 15.0)
		var full := tk.heart >= 1.0
		draw_circle(Vector2(4 + wide + 6.0, y), 21.0, Game.HAN if full else Game.PAPER)
		draw_arc(Vector2(4 + wide + 6.0, y), 21.0, 0.0, TAU, 32, Game.HAN if full else Game.INK, 2.5, true)
		draw_string(Game.font_title, Vector2(4 + wide - 7.0, y + 10.0), "心", HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Game.PAPER if full else Game.INK)
		var h := clampi(int(tk.heart * 5.0), 0, 4)
		draw_string(Game.font_bold, Vector2(4, 28), "%s의 마음 — %s" % [m.w.cname(mt.cid), HEART[h] if tk.over == 0 else ("열렸다" if tk.over > 0 else "닫혔다")], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Game.INK)
		var rest := Contest.Talk.SPAN - tk.n
		var rx := custom_minimum_size.x - 8.0 - 20.0 * Contest.Talk.SPAN
		draw_string(Game.font_bold, Vector2(rx - 84.0, 28), "마지막 말" if rest == 1 and tk.over == 0 else "남은 말", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Game.HAN if rest == 1 else Game.INK3)
		for i in Contest.Talk.SPAN:
			var c := Vector2(rx + 14.0 + 20.0 * i, 21.0)
			if i < rest:
				draw_circle(c, 6.5, Game.INK2)
			else:
				draw_arc(c, 6.0, 0.0, TAU, 20, Game.INK4, 1.6, true)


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
