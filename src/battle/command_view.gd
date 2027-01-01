extends CanvasLayer
## 하늘에서 내려다보는 지휘 화면(Tab·LB). 여는 동안 싸움은 멈춘다.
##  - 부대 고르기: 부대를 누르거나 Q·E. 명령: 적을 누르면 치고, 땅을 누르면 옮긴다(끌어다 놓아도 된다). 1 돌격 · 2 지켜라 · 3 따르라.
##  - 책사의 꾀: 왼쪽 칸에서 고르거나 Z·X·C(다시 누르면 다음 꾀) → 노릴 적 부대를 누른다(Enter·A는 짚어 준 곳에 그대로).
##  - council = 싸우기 전 작전 회의: 왼쪽에서 진형과 비책을 고르면 병사들이 바로 자리를 옮긴다. Enter로 시작.

const Army = preload("res://src/battle/army.gd")
const GLYPH := Army.GLYPH
const WBOX := 404.0            # 책사 칸의 너비

const Preps = preload("res://src/battle/preps.gd")
var _prep_btn := {}
var _prep_head: Label = null
var war = null
var battle = null
var on := false
var council := false
var k := 0.0                   # 0 싸움 화면 → 1 하늘
var sel = null                 # 고른 부대
var hover = null
var aim_plot := false          # 비책(불화살)의 과녁을 고르는 중
var canvas: Control
var side: PanelContainer       # 작전 회의 판
var bar: HBoxContainer         # 아래 단추 줄
var wbox: VBoxContainer        # 왼쪽 책사 칸들
var ways: HBoxContainer        # 성을 여는 길(싸우다 바꾸기)
var wit_k := -1                # 꾀를 고르는 책사(동료 번호)
var wit_id := ""
var wit_w := {}                # 지금 짚은 과녁(wits.on_unit의 꼴). {"no": 까닭}이면 못 쓴다
var _wit_btn := {}             # [동료 번호, 꾀] → 단추
var _wit_no := ""              # 못 쓰는 까닭을 잠깐 크게
var _wit_no_t := 0.0
var cursor := Vector2(960, 540)
var _center := Vector2(0, -16)
var _dist := 72.0
var _press_at := Vector2.INF
var _press_unit = null
var _form_btn := {}
var _way_btn := {}
var _plot_btn := {}
var _grand_btn := {}
var _tight := false             # 대계 칸이 놓여 칸이 많은 작전 회의
var _note: Label
var _bar_btn := {}
var _t := 0.0
var _plate := {}                   # 부대 번호 → 표의 자리


func setup(w) -> void:
	war = w
	battle = w.battle
	layer = 6
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _ready() -> void:
	canvas = Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_draw_view)
	add_child(canvas)
	visible = false


func freezes() -> bool:
	return on


# ---------- 열고 닫기 ----------
func open(as_council: bool = false) -> void:
	on = true
	council = as_council
	if not as_council:
		Game.learned("view")
	visible = true
	sel = null
	hover = null
	aim_plot = false
	_drop_wit()
	_t = 0.0
	battle.hero.control = false
	if not Game.has_arg("--autotest"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	cursor = canvas.get_viewport_rect().size * 0.5
	_fit()
	_build()
	Game.sfx("drum", -6.0, 1.2)


func close() -> void:
	if not on:
		return
	on = false
	_wipe()
	battle.hero.control = true
	if not Game.has_arg("--autotest") and not Game.has_arg("--shot"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Game.sfx("ui_ok", -4.0)
	if council:
		council = false
		war.begin()
		battle._set_phase("hold")


## 살아 있는 부대가 다 들어오게 카메라 거리를 맞춘다
func _fit() -> void:
	var lo := Vector2(1e9, 1e9)
	var hi := -lo
	for u in war.army.units:
		if u.broken:
			continue
		lo = lo.min(u.pos)
		hi = hi.max(u.pos)
	if hi.x < lo.x:
		return
	var h: Vector2 = battle.hero.pos2()
	lo = lo.min(h) - Vector2(9, 9)
	hi = hi.max(h) + Vector2(9, 9)
	_center = (lo + hi) * 0.5
	if war.siege != null:
		_center.y += (6.0 if war.siege.mine else -11.0) if not council else (0.0 if war.siege.mine else -4.0)          # 벽 위의 부대가 위의 띠에 가리지 않게
	var asp := 1.2 if council else (1.72 if _sages().is_empty() else 1.42)
	_dist = clampf(maxf((hi.x - lo.x) / asp, (hi.y - lo.y) * 0.95) / 1.1 + 6.0, 46.0, 92.0 if war.siege == null else 104.0)


func sky() -> Transform3D:
	var pitch := deg_to_rad(-61.0)
	var side_ := -1.0 if war.siege != null and war.siege.mine else 1.0          # 지키는 싸움은 성 안쪽에서 바깥을 내려다본다(싸움 화면과 왼쪽 · 오른쪽이 같게)
	var c := Vector3(_center.x, 0.0, _center.y + _dist * 0.02 * side_)
	var back := Vector3(0, -sin(pitch), cos(pitch) * side_) * _dist
	var tr := Transform3D(Basis.IDENTITY, c + back)
	return tr.looking_at(c, Vector3.UP)


## 왼쪽 판(작전 회의 · 책사 칸)을 뺀 나머지의 가운데로 싸움터를 민다(battle.gd의 카메라)
func shift() -> float:
	return 0.25 if council else (0.0 if _sages().is_empty() else 0.10)


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.0001)
	_t += real
	_wit_no_t = maxf(0.0, _wit_no_t - real)
	k = move_toward(k, 1.0 if on else 0.0, real / 0.42)
	visible = on or k > 0.0
	if not visible:
		return
	if on:
		if council:
			war.council_tick(real)
			war.crowd.tick(0.0001)
		_pad(real)
		_pick_hover()
	canvas.queue_redraw()


# ---------- 단추 ----------
func _wipe() -> void:
	if side != null:
		side.queue_free()
		side = null
	if bar != null:
		bar.queue_free()
		bar = null
	if wbox != null:
		wbox.queue_free()
		wbox = null
	if ways != null:
		ways.queue_free()
		ways = null
	_way_btn.clear()
	_prep_btn.clear()
	_wit_btn.clear()
	_form_btn.clear()
	_plot_btn.clear()
	_grand_btn.clear()
	_bar_btn.clear()


static func _sb(bg: Color, border: Color, w: int, pad: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(w)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(pad)
	return s


func _btn(text: String, cb: Callable, size: int = 24) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", Game.font_bold)
	b.add_theme_font_size_override("font_size", size)
	for st in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(st, Game.INK)
	b.add_theme_stylebox_override("normal", _sb(Color(Game.PAPER, 0.94), Color(Game.INK, 0.9), 2, 12))
	b.add_theme_stylebox_override("hover", _sb(Color("#fff7e2"), Game.HAN, 3, 11))
	b.add_theme_stylebox_override("pressed", _sb(Color("#ecd9b8"), Game.HAN, 3, 11))
	b.add_theme_stylebox_override("disabled", _sb(Color(Game.PAPER, 0.5), Color(Game.INK, 0.35), 2, 12))
	b.add_theme_color_override("font_disabled_color", Color(Game.INK, 0.45))
	b.pressed.connect(func() -> void:
		Game.sfx("ui_ok", -4.0)
		cb.call())
	return b


func _lab(text: String, size: int, col: Color, f: Font = null, w: float = 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", f if f != null else Game.font_bold)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if w > 0.0:
		l.custom_minimum_size.x = w
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _build() -> void:
	_wipe()
	bar = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 14)
	add_child(bar)
	if council:
		_build_council()
		return
	var shut: bool = war.siege != null and war.siege.mine and war.siege.opened == ""          # 문을 닫고 지키는 동안
	for d in [["charge", "cmd_charge", "기병 나가라" if shut else "돌격"], ["hold", "cmd_hold", "지켜라"], ["follow", "cmd_follow", "나를 따르라"]]:
		var what: String = d[0]
		var b := _btn("%s  %s" % [Game.button_name(d[1]), d[2]], func() -> void: _order_sel(what))
		bar.add_child(b)
		_bar_btn[what] = b
	var big: String = war.grand.id if war.grand.takes_key() else ""
	var p := _btn("%s  비책 「%s」" % [Game.button_name("stratagem"), war.PLOTS[war.plot].name] if big == "" else "%s  %s" % [Game.button_name("stratagem"), war.grand.label()], _plot_pressed)
	p.disabled = war.plot_used if big == "" else not war.plot_ready()
	if war.plot_used and big == "":
		p.text = "비책을 이미 썼다"
	bar.add_child(p)
	bar.add_child(_btn("%s  싸움으로" % Game.button_name("cmd_view"), close))
	_place_bar()
	_build_ways()
	_build_wits()


## 성을 치는 싸움: 여는 길을 싸우다가 바꾼다(위의 띠 아래)
func _build_ways() -> void:
	var sg = war.siege
	if sg == null or sg.mine or sg.opened != "":
		return
	ways = HBoxContainer.new()
	ways.add_theme_constant_override("separation", 10)
	add_child(ways)
	var l := _lab("여는 길", 24, Game.PAPER)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(Game.INK, 0.9))
	ways.add_child(l)
	for w in sg.ORDER:
		var id: String = w
		var b := _btn(sg.WAYS[w].name, func() -> void:
			sg.turn(id)
			_mark_cards(), 22)
		b.disabled = sg.why_not(w) != ""
		ways.add_child(b)
		_way_btn[w] = b
	_mark_cards()
	ways.reset_size()
	ways.position = Vector2((canvas.get_viewport_rect().size.x - ways.size.x) * 0.5, 114.0)


# ---------- 책사의 꾀 ----------
## 꾀를 쓰는 동료들의 번호
func _sages() -> Array:
	return range(battle.allies.size()).filter(func(i): return war.wits.on(battle.allies[i]))


func _build_wits() -> void:
	var list := _sages()
	if list.is_empty():
		return
	wbox = VBoxContainer.new()
	wbox.add_theme_constant_override("separation", 12)
	wbox.custom_minimum_size.x = WBOX
	add_child(wbox)
	for i: int in list:
		var a = battle.allies[i]
		var can: bool = a.up() and a.can_skill()
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", _sb(Color(Game.PAPER, 0.95), Color(Game.INK, 0.9), 2, 12))
		wbox.add_child(p)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		p.add_child(v)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 12)
		v.add_child(top)
		top.add_child(Portrait.make(a.cid, Vector2(66, 66), Portrait.FACE))
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 0)
		top.add_child(tv)
		tv.add_child(_lab("%s   지략 %d" % [a.title, int(a.brain)], 25, Game.INK))
		tv.add_child(_lab("%s — 꾀를 고른다" % Game.button_name("ally_%d" % (i + 1)) if can else ("상처를 싸매는 중" if not a.up() else "숨을 고르는 중 · %d%%" % int(a.gauge)), 20, Game.HAN if can else Game.INK3))
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 8)
		g.add_theme_constant_override("v_separation", 8)
		v.add_child(g)
		for id: String in a.skill.get("book", []):
			var b := _btn("%s  %s" % [war.wits.info(id).get("seal", ""), war.wits.title(a, id)], func() -> void: _wit_click(i, id), 22)
			b.custom_minimum_size.x = (WBOX - 34.0) * 0.5 if Array(a.skill.book).size() > 1 else WBOX - 26.0
			b.disabled = not can or war.wits.on_unit(a, id).has("no")
			g.add_child(b)
			_wit_btn[[i, id]] = b
	_place_wits.call_deferred()
	_mark_wits()


func _place_wits() -> void:
	if wbox == null or not is_instance_valid(wbox):
		return
	wbox.reset_size()
	wbox.position = Vector2(26.0, canvas.get_viewport_rect().size.y - wbox.size.y - 26.0)


func _mark_wits() -> void:
	for q in _wit_btn:
		var a = battle.allies[q[0]]
		_mark(_wit_btn[q], wit_k == q[0] and wit_id == q[1] if wit_k >= 0 else String(war.wits.pick(a).get("id", "")) == q[1] and not _wit_btn[q].disabled)


func _drop_wit() -> void:
	wit_k = -1
	wit_id = ""
	wit_w = {}
	_mark_wits()


## 꾀 하나를 손에 든다. 고를 것이 없는 꾀면 짚은 자리도 없다
func _take_wit(i: int, id: String) -> void:
	sel = null
	aim_plot = false
	wit_k = i
	wit_id = id
	wit_w = war.wits.on_unit(battle.allies[i], id)
	_spot = 0
	if Game.pad and wit_w.has("u"):
		cursor = to_screen(wit_w.u.pos, 1.0)
	_mark_wits()
	Game.sfx("ui_move", -3.0)


## 책사 단추: 한 번 누르면 책사가 권하는 꾀, 다시 누르면 다음 꾀
func _wit_key(i: int) -> void:
	if i >= battle.allies.size() or not war.wits.on(battle.allies[i]):
		return
	var a = battle.allies[i]
	var able: Array = Array(a.skill.book).filter(func(x): return _wit_btn.has([i, x]) and not _wit_btn[[i, x]].disabled)
	if able.is_empty():
		_refuse("%s 아직 꾀를 쓸 수 없다" % World.eun(a.title))
		return
	if wit_k == i:
		_take_wit(i, able[posmod(able.find(wit_id) + 1, able.size())])
	else:
		var best := String(war.wits.pick(a).get("id", ""))
		_take_wit(i, best if best in able else able[0])


func _wit_click(i: int, id: String) -> void:
	_take_wit(i, id)
	if not id in war.wits.AT_UNIT:
		_use_wit(wit_w)


func _refuse(why: String) -> void:
	_wit_no = why
	_wit_no_t = 2.2
	Game.sfx("ui_move", -2.0, 0.6)


## 꾀를 쓴다: 화면을 닫고 책사가 곧바로 깃발을 든다
func _use_wit(w: Dictionary) -> void:
	if w.is_empty() or w.has("no"):
		_refuse(String(w.get("no", "노릴 적 부대를 고르십시오")))
		return
	var i := wit_k
	war.wits.grasp(battle.allies[i], w)
	Game.learned("wit_pick")
	war.stats["picked"] = int(war.stats.get("picked", 0)) + 1
	close()
	battle.call_ally(i)


func _place_bar() -> void:
	bar.reset_size()
	var S := canvas.get_viewport_rect().size
	bar.position = Vector2(S.x * 0.5 - bar.size.x * 0.5, S.y - bar.size.y - 26.0)


# ---------- 작전 회의 ----------
const FORM_TIP := {
	"geese": "적은 날개를 벌린 기러기진입니다. 얇은 가운데를 송곳으로 뚫으십시오.",
	"circle": "적은 둥글게 웅크렸습니다. 기러기처럼 벌려 화살로 두들기십시오.",
	"wedge": "적은 송곳처럼 찔러 옵니다. 둥글게 버티면 제풀에 꺾입니다."}
const TEMPER_TIP := {
	"fierce": "대장이 성급하니, 지는 척 물러나면 쫓아 나올 것입니다.",
	"guard": "대장이 조심스러우니, 많은 척하면 머뭇거릴 것입니다.",
	"spear": "대장이 노련하니, 불로 대열부터 흩으십시오."}
## 날씨 때문에 권할 비책이 바뀌었을 때: 까닭 + 할 일
const SKY_WHY := {"rain": "비에 불화살은 듣지 않습니다.", "mist": "안개가 짙습니다.", "snow": "눈길이 무겁습니다.", "sand": "마른 바람이 붑니다.", "dusk": "해가 지고 있습니다."}
const PLOT_TIP := {"feint": "지는 척 물러나 끌어내십시오.", "ambush": "숨겨 둔 병사로 옆구리를 치십시오.", "fire": "불을 놓으면 걷잡지 못할 것입니다.", "decoy": "깃발을 늘려 많은 척하십시오."}


func _form_tip() -> String:
	return battle.story.tip() if battle.story != null else FORM_TIP[war.foe_form]


func _plot_tip() -> String:
	var best: String = war.best_plot()
	if best == {"fierce": "feint", "guard": "decoy", "spear": "fire"}[war.temper] or not SKY_WHY.has(battle.weather.id):
		return TEMPER_TIP[war.temper]
	return "%s %s" % [SKY_WHY[battle.weather.id], PLOT_TIP[best]]


func _build_council() -> void:
	var S := canvas.get_viewport_rect().size
	# 대계 칸까지 놓이면 칸이 하나 더 많다: 날씨 줄이 붙어도 화면(1080)을 넘지 않게 조금씩 좁힌다
	_tight = war.siege != null or war.grand.ORDER.any(func(p): return war.grand.has_land(p))
	side = PanelContainer.new()
	side.add_theme_stylebox_override("panel", _sb(Color(Game.PAPER, 0.95), Color(Game.INK, 0.9), 2, 18 if _tight else 22))
	side.position = Vector2(26, 16 if _tight else 26)
	add_child(side)
	# 글이 길어 화면을 넘치면 판을 통째로 조금 줄인다(「이대로 친다」가 늘 보이게)
	var panel := side
	panel.resized.connect(func() -> void:
		panel.scale = Vector2.ONE * clampf((S.y - panel.position.y - 12.0) / maxf(1.0, panel.size.y), 0.7, 1.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6 if _tight else 9)
	side.add_child(v)
	var W := 560.0
	v.add_child(_lab("작전 회의", 36 if _tight else 46, Game.INK, Game.font_brush))
	# 적장
	var foe := HBoxContainer.new()
	foe.add_theme_constant_override("separation", 14)
	v.add_child(foe)
	if Portrait.has_pic(battle.foe_id):
		foe.add_child(Portrait.make(battle.foe_id, Vector2(84, 84) if not _tight else Vector2(72, 72), Portrait.FACE))
	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 0)
	foe.add_child(fv)
	var ln := String(battle.cfg.get("them_leader", ""))
	fv.add_child(_lab(("%s 대장 %s — %s" if battle.foe_id != "" else "%s %s — %s") % [battle.enemy_name, ln, war.FORMS[war.foe_form].name] if ln != "" else "%s군 — %s" % [battle.enemy_name, war.FORMS[war.foe_form].name], 25, Game.INK))
	fv.add_child(_lab(war.TEMPER_SAY[war.temper], 20, Game.INK2, Game.font_body, W - 100.0))
	# 적에게 꾀 밝은 사람이 있으면
	if war.wits.foe_id != "":
		var ours := int(war.wits.our_wit())
		v.add_child(_lab("적의 꾀 — %s 거짓 명령과 뜬소문을 부린다(지%d). %s" % [World.i_ga(war.wits.foe_name), int(war.wits.foe_wit),
			"우리 책사가 지켜본다(지%d)." % ours if war.wits.our_wise() != null else "걸린 부대에는 곧바로 다시 명령하자."], 20, Color("#23435c"), Game.font_bold, W))
	if war.king != null:
		v.add_child(_lab("패왕이 끝 물결과 함께 몸소 나온다 — 벨 수 없다. 붙들어 지치게 하면 군사를 물린다.", 20, Color("#23435c"), Game.font_bold, W))
	if war.weary >= war.WEARY_SEEN:
		v.add_child(_lab("지친 군사 — 먼 길을 끌려다녀 힘이 %d%% 빠졌다. 걸음이 느리고 쉽게 겁먹는다." % roundi(war.weary * 100.0), 20, Game.HAN, Game.font_bold, W))
	var sky: String = battle.weather.line(battle.weather.id)
	if sky != "":
		v.add_child(_lab(sky, 20, Game.INK, Game.font_bold, W))
	# 군사의 한마디
	var tip := HBoxContainer.new()
	tip.add_theme_constant_override("separation", 14)
	v.add_child(tip)
	var who: String = war.advisor if war.advisor != "" else battle.hero_id
	tip.add_child(Portrait.make(who, Vector2(64, 64) if not _tight else Vector2(58, 58), Portrait.FACE))
	_note = _lab(war.grand.omen() if war.grand.omen() != "" else "%s %s" % [_form_tip(), war.siege.tip() if war.siege != null else _plot_tip() if battle.story == null or battle.story.grand_plan() == "" else ""], 21, Game.HAN, Game.font_bold, W - 80.0)
	tip.add_child(_note)
	v.add_child(_lab("진형 — 우리 군사가 설 모양", 22, Game.INK3))
	for f in war.FORM_ORDER:
		var id: String = f
		var b := _card(war.FORMS[f].name, war.FORMS[f].hanja, "%s / %s" % [war.FORMS[f]["do"], war.FORMS[f].risk], W, func() -> void: _pick_form(id))
		v.add_child(b)
		_form_btn[f] = b
	# 대계가 이미 정해진 싸움(유수)에서는 비책을 고르지 않는다
	var fixed: String = battle.story.grand_plan() if battle.story != null else ""
	if fixed != "":
		war.grand.pick(fixed)
	if war.siege != null:
		_siege_cards(v, W)
	v.add_child(_lab(("비책 — 싸우다가 %s로 한 번 쓴다" if fixed == "" else "이 싸움의 대계 — 때가 오면 %s로 쓴다") % Game.button_name("stratagem"), 22, Game.INK3))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 8)
	v.add_child(g)
	for p in (war.plot_list() if fixed == "" else []):
		var id: String = p
		var m: float = war.fit(p)
		var b := _card(war.PLOTS[p].name, "잘 먹힌다" if m >= 1.2 else ("덜 먹힌다" if m <= 0.7 else ""), war.PLOTS[p]["do"], (W - 10.0) * 0.5, func() -> void: _pick_plot(id))
		g.add_child(b)
		_plot_btn[p] = b
	# 대계: 비책 대신 하나를 고른다. 강이나 마른 갈대밭이 있는 땅에서만 보이고, 날씨 때문에 못 하면 까닭을 적어 둔다
	for p in (war.grand.ORDER if fixed == "" else [fixed]):
		if fixed == "" and not war.grand.has_land(p):
			continue
		var id: String = p
		var no: String = war.grand.why_not(p)
		var info: Dictionary = war.grand.PLANS[p]
		var b := _card("대계 「%s」" % info.name, info.hanja if fixed != "" else "%s   비책 대신 쓴다" % info.hanja, no if no != "" else "%s / %s" % [info["do"], info.risk], W, func() -> void: _pick_grand(id))
		b.disabled = no != ""
		b.modulate.a = 1.0 if no == "" else 0.5
		v.add_child(b)
		_grand_btn[p] = b
	var go := _btn(("이대로 친다   %s" if war.siege == null or not war.siege.mine else "이대로 지킨다   %s") % ("A" if Game.pad else "Enter"), close, 30)
	go.add_theme_stylebox_override("normal", _sb(Game.HAN, Game.INK, 2, 12))
	go.add_theme_stylebox_override("hover", _sb(Game.HAN.lightened(0.12), Game.INK, 3, 11))
	for st in ["font_color", "font_hover_color", "font_pressed_color"]:
		go.add_theme_color_override(st, Game.PAPER)
	v.add_child(go)
	_mark_cards()


## 고르는 칸: 이름 · 작은 말 · 풀이
func _card(name: String, small: String, text: String, w: float, cb: Callable) -> Button:
	var b := _btn("", cb)
	b.custom_minimum_size = Vector2(w, 0)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	b.add_child(v)
	v.position = Vector2(14, 5 if _tight else 8)
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	h.add_child(_lab(name, 25, Game.INK))
	if small != "":
		var sm := _lab(small, 18, Game.HAN if small == "잘 먹힌다" else Game.INK3)
		sm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(sm)
	var t := _lab(text, 18, Game.INK2, Game.font_body, w - 28.0)
	v.add_child(t)
	# 줄바꿈 뒤의 높이에 단추를 맞춘다
	var fit := func() -> void:
		if is_instance_valid(b) and is_instance_valid(v):
			b.custom_minimum_size.y = v.get_combined_minimum_size().y + (12.0 if _tight else 18.0)
	v.minimum_size_changed.connect(fit)
	fit.call_deferred()
	return b


## 공성의 준비(치는 쪽 둘, 지키는 쪽 셋 — preps.gd): 추천이 미리 골라져 있어 그대로 나서도 된다
func _siege_cards(v: VBoxContainer, W: float) -> void:
	var sg = war.siege
	var line: String = sg.foe_line()
	v.add_child(_lab("적의 준비 — %s" % line, 21, Color("#23435c"), Game.font_bold, W))
	var ids: Array = Preps.DEF if sg.mine else Preps.ATT
	_prep_head = _lab("", 21, Game.INK3)
	v.add_child(_prep_head)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 6)
	v.add_child(g)
	for w in ids:
		var id: String = w
		var info: Dictionary = Preps.INFO[id]
		var no: String = sg.prep_why(w)
		var small := []
		if int(info.gold) > 0:
			small.append("금 %d" % int(info.gold))
		if int(info.month) > 0:
			small.append("한 달")
		var hurt: Array = Preps.foiled_by(id, sg.seen) if not sg.mine else []
		if sg.mine and sg.seen.any(func(x): return x in info.foe):
			small.append("잘 먹힌다")
		var text: String = no if no != "" else ("적의 %s에 막히기 쉽다" % Preps.names(hurt) if not hurt.is_empty() else String(info["do"]))
		var b := _card(info.name, " · ".join(PackedStringArray(small)), text, (W - 10.0) * 0.5, func() -> void: _take(id))
		b.disabled = no != ""
		b.modulate.a = 1.0 if no == "" else 0.5
		g.add_child(b)
		_prep_btn[w] = b
	if sg.mine:
		return
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	h.add_child(_lab("먼저 갈 길 %s" % ("LB · RB" if Game.pad else "Q · E"), 19, Game.INK3))
	for w in sg.ORDER:
		var id: String = w
		var b := _btn(String(sg.WAYS[w].name).split(" — ")[0], func() -> void: _pick_way(id), 20)
		h.add_child(b)
		_way_btn[w] = b


func _take(id: String) -> void:
	war.siege.take(id)
	_mark_cards()


func _pick_way(id: String) -> void:
	war.siege.pick(id)
	_mark_cards()


func _pick_form(f: String) -> void:
	if war.form == f:
		return
	war.set_form(f)
	_mark_cards()


func _pick_plot(p: String) -> void:
	war.plot = p
	war.grand.pick("")
	_mark_cards()


func _pick_grand(p: String) -> void:
	if war.grand.why_not(p) != "":
		return
	war.grand.pick(p)
	_mark_cards()


func _mark_cards() -> void:
	for w in _way_btn:
		_mark(_way_btn[w], w == war.siege.way)
		var shut: bool = war.siege.why_not(w) != ""
		_way_btn[w].disabled = shut
		_way_btn[w].modulate.a = 0.45 if shut else 1.0
	for w in _prep_btn:
		if is_instance_valid(_prep_btn[w]):
			_mark(_prep_btn[w], w in (war.siege.def if war.siege.mine else war.siege.att))
	if _prep_head != null and is_instance_valid(_prep_head):
		var c: Dictionary = war.siege.spent()
		var bill := ("   드는 값 금 %d%s" % [int(c.gold), " · 곡식 %d석" % int(c.grain) if int(c.grain) > 0 else ""]) if int(c.gold) + int(c.grain) > 0 else ""
		var slow: bool = not war.siege.mine and Preps.month(war.siege.att) > 0
		_prep_head.text = "공성 준비 — 둘%s%s" % [bill, "   (한 달 동안 성안도 하나 더 갖춘다)" if slow else ""] if not war.siege.mine else "수성 준비 — 셋%s" % bill
	for f in _form_btn:
		_mark(_form_btn[f], f == war.form)
	for p in _plot_btn:
		_mark(_plot_btn[p], p == war.plot and war.grand.id == "")
	for p in _grand_btn:
		_mark(_grand_btn[p], p == war.grand.id)


func _mark(b: Button, yes: bool) -> void:
	b.add_theme_stylebox_override("normal", _sb(Color("#f6dfb2") if yes else Color(Game.PAPER, 0.9), Game.HAN if yes else Color(Game.INK, 0.45), 4 if yes else 2, 12))


# ---------- 명령 ----------
func _plot_pressed() -> void:
	if war.grand.id != "":
		war.use_plot()
		close()
		return
	if war.plot_used:
		return
	if war.plot == "fire" and not aim_plot:
		aim_plot = true
		return
	war.use_plot()
	close()


func _order_sel(what: String) -> void:
	if sel == null:
		battle.command(what)
		close()
		return
	match what:
		"charge" when war.siege != null and war.siege.mine and war.siege.opened == "":
			# 문을 닫고 지키는 동안: 기병은 문을 열고 나가 병기를 부순다. 보병은 벽을 넘어 나갈 수 없다
			if sel.kind == Army.CAV:
				war.siege.sally()
			else:
				battle.hud.pop("문이 닫혀 있다 — 사다리 머리나 문루를 눌러 옮기십시오", false)
				return
		"charge":
			war.army.order(sel, Army.CHARGE if sel.kind != Army.BOW else Army.ATTACK, Vector2.INF, war.army.nearest_foe(sel))
		"hold":
			war.army.order(sel, Army.HOLD)
		"follow":
			war.army.order(sel, Army.FOLLOW)
	war.stats.orders += 1
	Game.sfx("drum", -4.0, 1.25)


func _give(u, v, at: Vector2) -> void:
	war.stats.orders += 1
	if v != null:
		var via := []
		# 앞의 적과 맞붙은 부대를 치는 기병은 알아서 옆으로 돌아간다(army._ride_dir)
		war.army.order(u, Army.ATTACK, Vector2.INF, v, "player", via)
		Game.sfx("drum", -2.0, 1.1)
	else:
		war.army.order(u, Army.MOVE, at)
		Game.sfx("ui_ok", -3.0)


# ---------- 고르기 ----------
func to_screen(p: Vector2, y: float = 0.0) -> Vector2:
	return battle.cam.unproject_position(battle.gpos(p, y))


## 화면의 점이 가리키는 땅
func to_ground(s: Vector2) -> Vector2:
	var o: Vector3 = battle.cam.project_ray_origin(s)
	var d: Vector3 = battle.cam.project_ray_normal(s)
	if d.y > -0.05:
		return Vector2.INF
	if war.siege != null:          # 벽 위를 짚었나
		var up := o + d * ((9.0 - o.y) / d.y)
		if up.z < -84.4 and up.z > -91.0 and absf(up.x) > 16.4 and absf(up.x) < 60.0:
			return Vector2(up.x, up.z)
	var h := o + d * (-o.y / d.y)
	return Vector2(h.x, h.z)


func _unit_near(s: Vector2, team: int = -1):
	var best = null
	var bd := 1e9
	for u in war.army.units:
		if u.broken or (team >= 0 and u.team != team):
			continue
		var d := to_screen(u.pos, 1.0).distance_to(s)
		var d2 := (plate_at(u) + Vector2(0, 0)).distance_to(s)
		d = minf(d, d2)
		if d < bd and d < 74.0:
			bd = d
			best = u
	return best


func _pick_hover() -> void:
	if not Game.pad:
		cursor = canvas.get_viewport().get_mouse_position()
	hover = _unit_near(cursor) if not _over_button(cursor) else null


func _over_button(s: Vector2) -> bool:
	for c in [side, bar, wbox, ways]:
		if c != null and is_instance_valid(c) and (c as Control).get_global_rect().has_point(s):
			return true
	return false


func _unhandled_input(ev: InputEvent) -> void:
	if not on:
		return
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_down(ev.position)
			else:
				_up(ev.position)
		elif ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:
			if aim_plot:
				aim_plot = false
			elif wit_k >= 0:
				_drop_wit()
			elif sel != null:
				sel = null
			elif not council:
				close()
		get_viewport().set_input_as_handled()
		return
	if not ev.is_pressed() or ev.is_echo():
		return
	if council:
		if ev.is_action("ui_ok") or (ev is InputEventJoypadButton and ev.button_index in [JOY_BUTTON_A, JOY_BUTTON_START]):
			get_viewport().set_input_as_handled()
			if _t > 0.6:          # 앞 이야기를 넘기던 손이 회의까지 넘기지 않게
				close()
		elif war.siege != null and not war.siege.mine and (ev is InputEventJoypadButton and ev.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER] or ev is InputEventKey and ev.physical_keycode in [KEY_Q, KEY_E]):
			_step_way(-1 if ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_LEFT_SHOULDER or ev is InputEventKey and ev.physical_keycode == KEY_Q else 1)
		elif ev.is_action("cmd_follow") and ev is InputEventJoypadButton or (ev is InputEventKey and ev.physical_keycode == KEY_A):
			_step_form(-1)
		elif ev.is_action("cmd_volley") and ev is InputEventJoypadButton or (ev is InputEventKey and ev.physical_keycode == KEY_D):
			_step_form(1)
		elif ev.is_action("cmd_charge") and ev is InputEventJoypadButton or (ev is InputEventKey and ev.physical_keycode == KEY_W):
			_step_plot(-1)
		elif ev.is_action("cmd_hold") and ev is InputEventJoypadButton or (ev is InputEventKey and ev.physical_keycode == KEY_S):
			_step_plot(1)
		return
	if wit_k >= 0 and (ev.is_action("pause") or (ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_B and not Input.is_action_pressed("command"))):
		get_viewport().set_input_as_handled()
		_drop_wit()
		return
	# 책사: Z·X·C, 패드는 LT를 누른 채 X·Y·B
	for i in 3:
		if ev.is_action("ally_%d" % (i + 1)) or (ev is InputEventJoypadButton and Input.is_action_pressed("command") and ev.button_index == [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_B][i]):
			get_viewport().set_input_as_handled()
			_wit_key(i)
			return
	if wit_k >= 0 and ev.is_action("ui_ok"):
		get_viewport().set_input_as_handled()
		_use_wit(wit_w)
		return
	if ev.is_action("cmd_view") or ev.is_action("pause"):
		get_viewport().set_input_as_handled()
		close()
	elif ev.is_action("cmd_charge"):
		_order_sel("charge")
	elif ev.is_action("cmd_hold"):
		_order_sel("hold")
	elif ev.is_action("cmd_follow"):
		_order_sel("follow")
	elif ev.is_action("stratagem"):
		_plot_pressed()
	elif ev is InputEventKey and ev.physical_keycode in [KEY_Q, KEY_E]:
		_cycle(-1 if ev.physical_keycode == KEY_Q else 1)
	elif ev is InputEventJoypadButton:
		if ev.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			_cycle(1)
		elif ev.button_index == JOY_BUTTON_A:
			_pad_click()
		elif ev.button_index == JOY_BUTTON_B:
			if aim_plot:
				aim_plot = false
			elif sel != null:
				sel = null
			else:
				close()


func _step_form(d: int) -> void:
	_pick_form(war.FORM_ORDER[posmod(war.FORM_ORDER.find(war.form) + d, 3)])


func _step_way(d: int) -> void:
	var open_: Array = war.siege.ORDER.filter(func(w): return war.siege.why_not(w) == "")
	_pick_way(open_[posmod(open_.find(war.siege.way) + d, open_.size())])
	Game.sfx("ui_move", -6.0)


func _step_plot(d: int) -> void:
	if battle.story != null and battle.story.grand_plan() != "":
		return
	# 비책 넷과, 이 싸움에서 할 수 있는 대계를 한 줄로 돈다
	var all: Array = war.plot_list() + war.grand.ORDER.filter(func(p): return war.grand.why_not(p) == "")
	var now: String = war.grand.id if war.grand.id != "" else war.plot
	var to: String = all[posmod(all.find(now) + d, all.size())]
	if to in war.PLOT_ORDER:
		_pick_plot(to)
	else:
		_pick_grand(to)


func _cycle(d: int) -> void:
	var ours: Array = war.army.alive_units(0)
	if ours.is_empty():
		return
	var i := ours.find(sel)
	sel = ours[posmod(i + d, ours.size())] if i >= 0 else ours[0 if d > 0 else -1]
	Game.sfx("ui_move", -6.0)


func _down(s: Vector2) -> void:
	if council:
		return
	_press_at = s
	if aim_plot:
		var t = _unit_near(s, 1)
		if t != null:
			aim_plot = false
			war.use_plot(t)
			close()
		return
	if wit_k >= 0:
		var foe_u = _unit_near(s, 1)
		if not wit_id in war.wits.AT_UNIT:
			_use_wit(wit_w)
			return
		if foe_u != null:
			_use_wit(war.wits.on_unit(battle.allies[wit_k], wit_id, foe_u))
			return
	_press_unit = _unit_near(s, 0)
	if _press_unit != null:
		_drop_wit()
		sel = _press_unit
		Game.sfx("ui_move", -4.0)
		return
	if sel == null:
		return
	var foe = _unit_near(s, 1)
	var g := to_ground(s)
	if foe != null:
		_give(sel, foe, Vector2.ZERO)
		sel = null
	elif g != Vector2.INF:
		_give(sel, null, g)
		sel = null


func _up(s: Vector2) -> void:
	# 부대에서 끌어다 적이나 땅에 놓기
	if council or _press_unit == null or s.distance_to(_press_at) < 34.0:
		_press_unit = null
		return
	var foe = _unit_near(s, 1)
	var g := to_ground(s)
	if foe != null:
		_give(_press_unit, foe, Vector2.ZERO)
		sel = null
	elif g != Vector2.INF:
		_give(_press_unit, null, g)
		sel = null
	_press_unit = null


func _pad(real: float) -> void:
	if not Game.pad or council:
		return
	var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var S := canvas.get_viewport_rect().size
	cursor = (cursor + v * 1050.0 * real).clamp(Vector2(20, 20), S - Vector2(20, 20))


func _pad_click() -> void:
	for b in (bar.get_children() if bar != null else []) + _wit_btn.values() + _way_btn.values():
		if b is Button and not b.disabled and b.get_global_rect().has_point(cursor):
			b.pressed.emit()
			return
	_down(cursor)
	_press_unit = null


# ---------- 그리기 ----------
## 부대 표의 자리. 가까이 선 부대의 표가 서로 가리지 않게 벌려 둔 것(_spread)
func plate_at(u) -> Vector2:
	return _plate.get(u.id, to_screen(u.pos, 3.4) + Vector2(0, -30))


func _spread(keep: Array) -> void:
	_plate.clear()
	var ids := []
	var ps := PackedVector2Array()
	for u in war.army.units:
		if not u.broken:
			ids.append(u.id)
			ps.append(to_screen(u.pos, 3.4) + Vector2(0, -30))
	for turn in 5:
		var moved := false
		for i in ps.size():
			for j in range(i + 1, ps.size()):
				var d := ps[j] - ps[i]
				var o := Vector2(130.0, 50.0) - d.abs()
				if o.x <= 0.0 or o.y <= 0.0:
					continue
				moved = true
				# 덜 겹친 쪽으로 반씩 비킨다
				var push := Vector2(0, o.y * (1.0 if d.y >= 0.0 else -1.0)) if o.y <= o.x else Vector2(o.x * (1.0 if d.x >= 0.0 else -1.0), 0)
				ps[i] -= push * 0.5
				ps[j] += push * 0.5
			# 영웅의 표시와 자리 이름은 움직이지 않는다: 표가 비켜선다
			for q: Rect2 in keep:
				var e := ps[i] - q.get_center()
				var o2 := Vector2(65.0, 25.0) + q.size * 0.5 - e.abs()
				if o2.x > 0.0 and o2.y > 0.0:
					moved = true
					ps[i] += Vector2(0, o2.y * (1.0 if e.y >= 0.0 else -1.0)) if o2.y <= o2.x else Vector2(o2.x * (1.0 if e.x >= 0.0 else -1.0), 0)
		if not moved:
			break
	for i in ids.size():
		_plate[ids[i]] = ps[i]


func _draw_view() -> void:
	if k < 0.6:
		return
	var a := smoothstep(0.6, 1.0, k)
	var S := canvas.size
	if not council:
		canvas.draw_rect(Rect2(0, 0, S.x, 104), Color(Game.PAPER, 0.86 * a))
		var msg := "부대를 골라 적이나 땅을 누르십시오 · 끌어다 놓아도 됩니다"
		var ink := Game.INK
		var sub := "기병 > 쇠뇌 > 보병 > 기병   ·   쇠뇌는 보병 뒤에서 쏘아야 산다   ·   맞붙은 적의 옆과 뒤가 약하다   ·   「지켜라」를 받은 보병은 화살을 반만 맞는다"
		if wit_k >= 0:
			var sage = battle.allies[wit_k]
			var next := "%s 다음 꾀" % Game.button_name("ally_%d" % (wit_k + 1)) if Array(sage.skill.book).size() > 1 else ""
			msg = " · ".join(PackedStringArray(["%s의 꾀 「%s」 — %s" % [sage.title, war.wits.title(sage, wit_id), "노릴 적 부대를 누르십시오" if wit_id in war.wits.AT_UNIT else "고를 것이 없는 꾀입니다"],
				"%s 이대로 쓴다" % ("A" if Game.pad else "Enter"), next].filter(func(x): return x != "")))
			sub = String(war.wits.info(wit_id).get("desc", ""))
		if _wit_no_t > 0.0:
			msg = _wit_no
			ink = Game.HAN
		if aim_plot:
			msg = "불을 놓을 적 부대를 누르십시오"
		elif sel != null and war.siege != null and war.siege.mine and war.siege.opened == "":
			msg = "「%s」 — 사다리 머리나 문루를 누르면 그리로 옮깁니다%s · %s 지켜라" % [sel.name, " · %s 문을 열고 나가라" % Game.button_name("cmd_charge") if sel.kind == Army.CAV else "", Game.button_name("cmd_hold")]
		elif sel != null:
			msg = "「%s」 — 적을 누르면 치고, 땅을 누르면 그리로 갑니다 · %s 돌격 · %s 지켜라 · %s 따르라" % [sel.name, Game.button_name("cmd_charge"), Game.button_name("cmd_hold"), Game.button_name("cmd_follow")]
		canvas.draw_string(Game.font_bold, Vector2(0, 46), msg, HORIZONTAL_ALIGNMENT_CENTER, S.x, 28, Color(ink, a))
		canvas.draw_string(Game.font_bold, Vector2(0, 84), sub, HORIZONTAL_ALIGNMENT_CENTER, S.x, 21, Color(Game.INK2, a))
	# 언덕
	if war.army.hill != Vector2.INF:
		_ground_ring(war.army.hill, war.army.HILL_R, [Game.ours, Game.INK][war.army.hill_owner] if war.army.hill_owner >= 0 else Game.GOLD, 0.8 * a, 3.0)
		var hp := to_screen(war.army.hill, 2.5)
		_tag(hp + Vector2(0, 26), "언덕" + ("" if war.army.hill_owner < 0 else " — " + ["우리", "적"][war.army.hill_owner]), 20, Color(Game.INK, a))
	var h := to_screen(battle.hero.pos2(), 1.0)
	# 말 한마디(자막)가 떠 있으면 영웅의 표시와 부대의 표가 그 위로 비킨다
	var said: Control = battle.hud.faces.sub
	var over := Rect2()
	if said.visible and not council:
		over = Rect2(said.position, Vector2(said.size.x, S.y - said.position.y))
		if over.grow(18.0).has_point(h):
			h.y = over.position.y - 22.0
	var keep: Array = [Rect2(h - Vector2(18, 18), Vector2(36, 36))]
	if over.has_area():
		keep.append(over)
	# 다투는 자리(열전)
	if battle.story != null:
		for q in battle.story.rings():
			_ground_ring(q.at, q.r, q.col, 0.9 * a, 5.0)
			# 글은 동그라미 아래에(가운데에는 그 자리를 지키는 부대의 표가 선다)
			var foot := to_screen(q.at + Vector2(0, q.r)) + Vector2(0, 40)
			if foot.y > S.y - 120.0:          # 화면보다 큰 동그라미(팽성의 에움)는 위쪽 가운데에
				foot = Vector2((S.x + 630.0) * 0.5, 62.0) if council else Vector2(S.x * 0.5, 146.0)
			keep.append(_tag(foot, String(q.text), 21, Color((q.col as Color).darkened(0.3), a)))
	# 성을 두고 싸울 때: 문과 병기
	if war.siege != null:
		for q in war.siege.tags():
			var tp := to_screen(q[0], q[1])
			if tp.y > (36.0 if council else 190.0) and tp.y < S.y - (30.0 if council else 110.0):
				keep.append(_tag(tp, q[2], 19, Color(q[3], a)))
	_spread(keep)
	# 명령 줄
	for u in war.army.units:
		if u.broken or u.team != 0 or council:
			continue
		var to := Vector2.INF
		if u.order in [Army.ATTACK, Army.CHARGE] and u.target != null and not u.target.broken:
			to = u.target.pos
		elif u.order in [Army.MOVE, Army.BACK]:
			to = u.goal
		elif u.order == Army.FOLLOW:
			to = battle.hero.pos2()
		if to != Vector2.INF:
			_arrow(to_screen(u.pos), to_screen(to), Color(Game.HAN, 0.75 * a) if u.order in [Army.ATTACK, Army.CHARGE] else Color(Game.GOLD.darkened(0.2), 0.8 * a), 6.0)
	# 영웅
	canvas.draw_circle(h, 15.0, Color(Game.ours, a))
	canvas.draw_arc(h, 15.0, 0, TAU, 24, Color(Game.PAPER, a), 3.0, true)
	canvas.draw_string(Game.font_title, h + Vector2(-9, 8), String(battle.hero.info.hanja).left(1), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(Game.PAPER, a))
	for u in war.army.units:
		if not u.broken:
			draw_plate(canvas, u, plate_at(u), a, u == sel, u == hover, 1.0)
	if not council:
		_draw_wits(a)
	# 고른 부대에서 손가락 끝까지, 그리고 어찌 될지 한마디
	if sel != null and not sel.broken and not _over_button(cursor):
		var foe = hover if hover != null and hover.team == 1 else null
		if hover == null or foe != null:
			_arrow(to_screen(sel.pos), cursor if foe == null else to_screen(foe.pos), Color(Game.HAN if foe != null else Game.GOLD, 0.9 * a), 7.0)
		if foe != null:
			var o: Array = war.army.outlook(sel, foe)
			_tag(cursor + Vector2(0, -52), ("○ " if o[1] > 0 else ("× " if o[1] < 0 else "")) + o[0], 25, Game.HAN if o[1] > 0 else (Game.INK if o[1] == 0 else Color("#8a5a10")))
		elif hover == null and war.army.hill != Vector2.INF and to_ground(cursor).distance_to(war.army.hill) < war.army.HILL_R:
			_tag(cursor + Vector2(0, -52), "언덕 위: 쇠뇌가 멀리 나가고 전세가 기운다", 23, Game.HAN)
	elif hover != null and not council and (wit_k < 0 or hover.team == 0):
		var kind: String = ["보병 — 기병에 강하고 쇠뇌에 약하다", "쇠뇌 — 보병 뒤에서 쏘면 보병을 이긴다. 홀로 두면 약하다", "기병 — 쇠뇌에 강하고, 세워 둔 창에 약하다"][hover.kind]
		_tag(cursor + Vector2(0, -46), kind, 22, Game.INK)
	if Game.pad and not council:
		canvas.draw_arc(cursor, 17.0, 0, TAU, 32, Game.HAN, 4.0, true)
		canvas.draw_circle(cursor, 3.5, Game.HAN)


## 책사가 짚은 곳의 붉은 도장. 고르는 중이면 쓸 수 있는 적 부대에 금테를 두르고, 짚은 부대에 어찌 될지 적는다
func _draw_wits(a: float) -> void:
	var beat := 0.5 + 0.5 * sin(_t * 6.0)
	if wit_k < 0:
		for i: int in _sages():
			var ally = battle.allies[i]
			var w: Dictionary = war.wits.pick(ally)
			if ally.can_skill() and w.has("u"):
				_wit_on(w, Game.button_name("ally_%d" % (i + 1)), 0.85 * a, beat)
		return
	var sage = battle.allies[wit_k]
	if wit_id in war.wits.AT_UNIT:
		for u in war.army.alive_units(1):
			var r := Rect2(plate_at(u) - Vector2(62, 22), Vector2(124, 44))
			if war.wits.on_unit(sage, wit_id, u).has("no"):
				canvas.draw_rect(r.grow(1.0), Color(0.93, 0.89, 0.80, 0.62 * a))
			else:
				canvas.draw_rect(r.grow(5.0 + 2.0 * beat), Color(Game.GOLD, a), false, 4.0)
		if hover != null and hover.team == 1:
			wit_w = war.wits.on_unit(sage, wit_id, hover)
	var no := wit_w.has("no")
	var tell: String = ("× " + String(wit_w.no)) if no else "○ " + war.wits.foretell(sage, wit_w)
	var size := 23 if no else 24
	var at := to_screen(battle.hero.pos2(), 1.0) + Vector2(0, -44)
	if hover != null and hover.team == 1 and wit_id in war.wits.AT_UNIT:
		at = _clear_spot(plate_at(hover), tell, size)
	elif wit_w.has("u"):
		at = _clear_spot(plate_at(wit_w.u), tell, size)
	elif wit_w.get("officer", false) and battle.officer != null:
		at = to_screen(battle.officer.pos2(), 3.0) + Vector2(0, -40)
		if at.y < 150.0:
			at.y += 150.0          # 위의 설명 띠에 걸리면 아래에
	if not no:
		_wit_on(wit_w, "", a, beat)
	_tag(at, tell, size, Color(Color("#8a5a10") if no else Game.HAN, a))


## 쪽지를 놓을 자리: 이름표 c 둘레에서 다른 부대의 이름표 · 도장 · 위의 설명 띠 · 책사 칸을 가리지 않는 가장 가까운 곳.
## 부대가 움직여도 이리저리 튀지 않게 한 번 고른 쪽을 먼저 본다
var _spot := 0

func _clear_spot(c: Vector2, text: String, size: int) -> Vector2:
	var w := Game.font_bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 24.0
	var full: Array[Rect2] = [Rect2(0, 0, canvas.size.x, 112), Rect2(0, canvas.size.y - 96, canvas.size.x, 96)]
	for u in war.army.units:
		if not u.broken:
			full.append(Rect2(plate_at(u) - Vector2(66, 26), Vector2(132, 52)))
	for q in ["u", "v"]:
		if wit_w.has(q):
			full.append(Rect2(plate_at(wit_w[q]) + Vector2(-24, -70), Vector2(48, 48)))
	if wbox != null and is_instance_valid(wbox):
		full.append(Rect2(wbox.position, wbox.size))
	var ways: Array[Vector2] = [Vector2(0, 62), Vector2(0, -80), Vector2(0, 104), Vector2(w * 0.5 + 84.0, 8), Vector2(-w * 0.5 - 84.0, 8), Vector2(0, -122), Vector2(0, 146), Vector2(0, 188)]
	var best := _spot
	var least := INF
	for i in [_spot] + range(ways.size()):
		var p := c + ways[i]
		p.x = clampf(p.x, w * 0.5 + 14.0, canvas.size.x - w * 0.5 - 14.0)
		var r := Rect2(p.x - w * 0.5, p.y - size, w, size + 14.0).grow(3.0)
		var hid := 0.0
		for f in full:
			hid += r.intersection(f).get_area()
		if hid < least:
			least = hid
			best = i
		if hid <= 0.0:
			break
	_spot = best
	var at := c + ways[best]
	return Vector2(clampf(at.x, w * 0.5 + 14.0, canvas.size.x - w * 0.5 - 14.0), at.y)


func _wit_on(w: Dictionary, key: String, a: float, beat: float) -> void:
	var pts: Array[Vector2] = []
	for q in ["u", "v"]:
		if w.has(q):
			pts.append(plate_at(w[q]) + Vector2(0, -46))
	if pts.size() == 2:
		canvas.draw_dashed_line(pts[0], pts[1], Color(Game.HAN, (0.6 + 0.35 * beat) * a), 4.0, 13.0)
	for p in pts:
		var r := Rect2(p - Vector2(19, 19), Vector2(38, 38))
		canvas.draw_rect(r.grow(2.0 + beat * 2.5), Color(Game.HAN, (0.25 + 0.25 * beat) * a), false, 3.0)
		canvas.draw_rect(r, Color(Game.HAN, 0.95 * a))
		canvas.draw_rect(r.grow(-3.0), Color(Game.PAPER, 0.8 * a), false, 1.5)
		canvas.draw_string(Game.font_title, r.position + Vector2(0, 29), String(war.wits.info(String(w.id)).get("seal", "計")), HORIZONTAL_ALIGNMENT_CENTER, 38.0, 27, Color(Game.PAPER, a))
		if key != "":
			canvas.draw_string_outline(Game.font_bold, r.position + Vector2(-30, -7), key, HORIZONTAL_ALIGNMENT_CENTER, 98.0, 20, 6, Color(Game.PAPER, a))
			canvas.draw_string(Game.font_bold, r.position + Vector2(-30, -7), key, HORIZONTAL_ALIGNMENT_CENTER, 98.0, 20, Color(Game.HAN, a))


## 글 한 줄을 종이 조각에. 돌려줌: 그 자리
func _tag(p: Vector2, s: String, size: int, col: Color) -> Rect2:
	var w := Game.font_bold.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var x := clampf(p.x - w * 0.5, 632.0 if council else 14.0, canvas.size.x - w - 14.0)     # 작전 회의에서는 왼쪽 두루마리에 가리지 않게
	canvas.draw_rect(Rect2(x - 12, p.y - size, w + 24, size + 14), Color(Game.PAPER, 0.93 * col.a))
	canvas.draw_rect(Rect2(x - 12, p.y - size, w + 24, size + 14), Color(Game.INK, 0.8 * col.a), false, 2.0)
	canvas.draw_string(Game.font_bold, Vector2(x, p.y + 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	return Rect2(x - 12, p.y - size, w + 24, size + 14)


func _arrow(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	var d := b - a
	var l := d.length()
	if l < 40.0:
		return
	d /= l
	a += d * 26.0
	b -= d * 18.0
	canvas.draw_line(a, b - d * 16.0, col, w, true)
	var s := Vector2(-d.y, d.x)
	canvas.draw_colored_polygon(PackedVector2Array([b, b - d * 24.0 + s * 13.0, b - d * 24.0 - s * 13.0]), col)


func _ground_ring(c: Vector2, r: float, col: Color, a: float, w: float) -> void:
	var pts := PackedVector2Array()
	for i in 41:
		var an := TAU * i / 40.0
		pts.append(to_screen(c + Vector2(cos(an), sin(an)) * r))
	canvas.draw_polyline(pts, Color(col, a), w, true)


## 부대 표: 글자 칸 + 이름 + 병사 막대. 싸움 화면(hud.gd)에서도 작게 쓴다.
static func draw_plate(c: Control, u, p: Vector2, a: float, picked: bool, lit: bool, sc: float) -> void:
	var han: bool = u.team == 0
	var col: Color = Game.ours if han else Color(0.16, 0.15, 0.14)
	var W := 124.0 * sc
	var H := 44.0 * sc
	var r := Rect2(p.x - W * 0.5, p.y - H * 0.5, W, H)
	if picked or lit:
		c.draw_rect(r.grow(5.0 if picked else 3.0), Color(Game.GOLD if picked else Game.PAPER, a))
	c.draw_rect(r, Color(Game.PAPER, 0.95 * a))
	c.draw_rect(Rect2(r.position, Vector2(H, H)), Color(col, a))
	c.draw_string(Game.font_title, r.position + Vector2(H * 0.13, H * 0.78), GLYPH[u.kind], HORIZONTAL_ALIGNMENT_LEFT, -1, int(H * 0.74), Color(Game.PAPER, a))
	var fs := int(18 * sc) if u.name.length() <= 4 else int(13 * sc)
	c.draw_string(Game.font_bold, r.position + Vector2(H + 6 * sc, 20 * sc), u.name, HORIZONTAL_ALIGNMENT_LEFT, W - H - 8 * sc, fs, Color(Game.INK, a))
	var bw := W - H - 14 * sc
	var bx := r.position.x + H + 6 * sc
	var frac := clampf(float(u.men) / maxf(1.0, u.men0), 0.0, 1.0)
	c.draw_rect(Rect2(bx, r.position.y + 26 * sc, bw, 7 * sc), Color(0.12, 0.11, 0.1, 0.28 * a))
	c.draw_rect(Rect2(bx, r.position.y + 26 * sc, bw * frac, 7 * sc), Color(col, a))
	# 대열(금빛 줄). 흐트러지면 붉게 깜박인다
	var bad: bool = u.open > 0.0
	var gc: Color = Game.GOLD if not bad else (Color("#c8301c") if fmod(Time.get_ticks_msec() * 0.001, 0.4) < 0.24 else Color("#f0a030"))
	c.draw_rect(Rect2(bx, r.position.y + 35 * sc, bw * (clampf(u.coh / 100.0, 0.0, 1.0) if not bad else 1.0), 4 * sc), Color(gc, a))
	c.draw_rect(r, Color(Game.INK, 0.9 * a), false, 2.0)
	if bad:
		var bp := r.position + Vector2(W + 4 * sc, H * 0.5)
		c.draw_circle(bp + Vector2(9 * sc, 0), 12.0 * sc, Color("#c8301c", a))
		c.draw_string(Game.font_bold, bp + Vector2(5.5 * sc, 7 * sc), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, int(21 * sc), Color(Game.PAPER, a))
