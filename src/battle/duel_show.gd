extends Control
## 일기토의 화면(12/31 M4-9, design.md 0-15절). duel.gd가 겨루기를 시작할 때 싸움 화면(hud.gd) 위에 하나 세우고, 끝나면 걷는다.
##   대치 화면   빗금으로 갈라진 종이 두 장에 두 사람의 큰 얼굴 · 이름 · 쥔 무기 · 지닌 보물(versus.gdshader) → 부딪쳤다가 갈라져 열린다
##   싸우는 동안 위에 두 얼굴과 붓으로 그은 기세, 몇 합째인지, 지금의 형세를 한마디로. 머리 위에 방향, 아래에 단추 셋
##   고리        힘겨루기와 마지막 한 합: 붉은 고리가 겹칠 때 누른다
##   마지막 한 합  두 사람의 눈매 두 줄
## 이길 몫은 숫자로 보이지 않는다(운영자 12/31: "확률 표시가 있으니 그런 것 같아"). 글을 그리는 손은 hud.gd의 것을 빌린다.

const Bout = preload("res://src/battle/bout.gd")
const Arms = preload("res://src/render/arms.gd")
const RelicArt = preload("res://src/ui/relic_art.gd")
const GOOD := Color("#2c5e50")
const BAD := Color("#a31f12")
const SLY := Color("#3a3350")
const LEAN := 150.0                    # 대치 화면의 빗금이 기운 만큼
const SLAM := 0.30                     # 두 장이 부딪는 때
const OPEN := 0.34                     # 갈라져 열리는 시간
const HALF := 560.0                    # 기세 막대의 반 너비
const PX := 150.0                      # 위의 두 얼굴
const EYES_IN := 0.35                  # 눈매 두 줄이 들어오는 때와 나가는 때(실제 시간)
const EYES_OUT := 2.2
const ART_SEC := 1.55                  # 필살기의 외침이 머무는 시간(실제 시간)

var d = null                           # duel.gd
var hud = null
var front: Control                     # 그림 위의 글과 획
var sheet: ColorRect                   # 대치 화면의 종이 두 장
var big := []
var face := []
var bands := []                        # 마지막 한 합: [띠, 눈매]
var gear := []                         # 떠오른 보물 {id, t}
var hurt := [0.0, 0.0]                 # 막 밀린 얼굴이 흔들린다(남은 초)
var brink := -1.0                      # 마지막 한 합의 띠가 뜬 뒤(실제 초)
var art := {}                           # 필살기의 외침 {x, t, name, hanja}
var _n := 0
var _n_t := 9.0
var _slammed := false


func setup(duel) -> void:
	d = duel
	hud = d.battle.hud
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(self)
	hud.move_child(self, hud.faces.get_index())          # 얼굴 띠와 자막의 아래
	sheet = ColorRect.new()
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://src/ui/versus.gdshader")
	m.set_shader_parameter("ca", _tint(0).darkened(0.10))
	m.set_shader_parameter("cb", _tint(1).darkened(0.10))
	m.set_shader_parameter("lean", LEAN)
	sheet.material = m
	add_child(sheet)
	for i in 2:
		var id: String = d.sad_id(i)
		var hanja := String(World.sample_char(id).get("hanja", "")) if id != "" else ""
		var b := Portrait.make(id, Vector2(740, 962), Portrait.BUST, hanja)
		b.on_paper = true
		b.live = true
		b.edge = 0.07
		b.flip = i == 1
		add_child(b)
		big.append(b)
		var band := ColorRect.new()
		band.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bm := ShaderMaterial.new()
		bm.shader = load("res://src/ui/brush_band.gdshader")
		bm.set_shader_parameter("line", _tint(i))
		bm.set_shader_parameter("seed", 7.0 + 11.0 * i)
		bm.set_shader_parameter("rag", 1.0)
		bm.set_shader_parameter("mirror", float(i))
		bm.set_shader_parameter("head", 1.0)
		band.material = bm
		band.visible = false
		add_child(band)
		var e: Portrait = null
		if Portrait.has_pic(id):
			e = Portrait.make(id, Vector2(100, 100), Portrait.EYES)
			e.on_paper = true
			e.live = true
			e.edge = 0.07
			e.flip = i == 1
			band.add_child(e)
		bands.append([band, e])
	for i in 2:
		var f := Portrait.make(d.sad_id(i), Vector2(PX, PX), Portrait.FACE, (big[i] as Portrait).glyph)
		f.live = true
		f.flip = i == 1
		f.frame_col = _tint(i).darkened(0.25)
		f.frame_w = 4
		f.visible = false
		add_child(f)
		face.append(f)
	front = Control.new()
	front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	front.draw.connect(_front)
	add_child(front)
	_process(0.0)


func _tint(i: int) -> Color:
	return d.battle.our_color() if i == 0 else d.battle.enemy_color()


func _side(i: int) -> Dictionary:
	return d.bout.us if i == 0 else d.bout.them


## 보물이 제 몫을 했다: 왼쪽에 그림과 함께 한 줄(한 겨루기에 한 번씩만)
func pop(id: String) -> void:
	gear.append({"id": id, "t": 0.0})


# ---------- 매 순간 ----------
func _process(delta: float) -> void:
	if d == null or d.bout == null:
		return
	var real := delta / maxf(Engine.time_scale, 0.0001)
	var S := size
	var vs := _versus()
	sheet.visible = vs >= 0.0
	for i in 2:
		big[i].visible = vs >= 0.0
	if vs >= 0.0:
		sheet.material.set_shader_parameter("px", S)
		sheet.material.set_shader_parameter("gap", vs)
		sheet.material.set_shader_parameter("drift", float(d.t) * 0.05)
		for i in 2:
			var b: Portrait = big[i]
			var x := S.x * 0.035 + 26.0 * float(d.t) - vs * S.x * 0.66
			b.position = Vector2(x if i == 0 else S.x - x - b.size.x, S.y * 0.035)
		if not _slammed and d.t >= SLAM:
			_slammed = true
			Game.sfx("gong", -2.0, 0.9)
			Game.sfx("hit_heavy", -4.0, 0.7)
			Game.add_shake(0.7)
	# 위의 두 얼굴
	var on: bool = d.step in ["fight", "last"]
	for i in 2:
		var f: Portrait = face[i]
		f.visible = on and not d.dark()
		hurt[i] = maxf(0.0, float(hurt[i]) - real)
		var k: float = float(hurt[i]) / 0.4
		f.position = Vector2(S.x * 0.5 - HALF - 22.0 - PX if i == 0 else S.x * 0.5 + HALF + 22.0, 20.0) + Vector2(sin(k * 34.0) * 9.0 * k, cos(k * 27.0) * 5.0 * k)
		f.modulate = Color.WHITE.lerp(Color(1.0, 0.42, 0.36), k * 0.85)
	# 눈매 두 줄
	if brink >= 0.0:
		brink += real
	var e_in := clampf((brink - EYES_IN) / 0.16, 0.0, 1.0)
	var e_out := clampf((brink - EYES_OUT) / 0.22, 0.0, 1.0)
	for i in 2:
		var band: ColorRect = bands[i][0]
		band.visible = brink >= EYES_IN and brink < EYES_OUT + 0.24
		if band.visible:
			band.size = Vector2(S.x * 0.66, S.y * 0.205)
			band.material.set_shader_parameter("px", band.size)
			var slide := (1.0 - e_in * (2.0 - e_in)) * S.x * 0.7 - e_out * e_out * S.x * 0.9
			var x := -46.0 - slide + 14.0 * (brink - EYES_IN)
			band.position = Vector2(x if i == 0 else S.x - band.size.x - x, S.y * (0.175 if i == 0 else 0.62))
			var e: Portrait = bands[i][1]
			if e != null:
				e.size = Vector2(S.x * 0.40, band.size.y - 40.0)
				e.position = Vector2(S.x * 0.12 if i == 0 else band.size.x - S.x * 0.12 - e.size.x, 20.0)
	# 필살기: 쓰는 이의 눈매 한 줄
	if not art.is_empty():
		art.t = float(art.t) + real
		var u := float(art.t)
		var i := int(art.x)
		var band: ColorRect = bands[i][0]
		if u > ART_SEC + 0.3:
			band.visible = false
			art = {}
		else:
			var ein := clampf(u / 0.16, 0.0, 1.0)
			var eout := clampf((u - ART_SEC) / 0.22, 0.0, 1.0)
			band.visible = true
			band.size = Vector2(S.x * 0.66, S.y * 0.205)
			band.material.set_shader_parameter("px", band.size)
			var px := -46.0 - (1.0 - ein * (2.0 - ein)) * S.x * 0.7 - eout * eout * S.x * 0.9 + 14.0 * u
			band.position = Vector2(px if i == 0 else S.x - band.size.x - px, S.y * 0.25)
			var e: Portrait = bands[i][1]
			if e != null:
				e.size = Vector2(S.x * 0.40, band.size.y - 40.0)
				e.position = Vector2(S.x * 0.12 if i == 0 else band.size.x - S.x * 0.12 - e.size.x, 20.0)
	for g in gear:
		g.t = float(g.t) + real
	while not gear.is_empty() and float(gear[0].t) > 2.8:
		gear.pop_front()
	_n_t += real
	if d.log.n != _n:
		_n = d.log.n
		_n_t = 0.0
	front.queue_redraw()


## 대치 화면이 벌어진 만큼(0 = 맞닿음 · 1 = 화면 밖). 보이지 않으면 −1
func _versus() -> float:
	if d.step != "ring" or d.t > d.SPLIT + OPEN:
		return -1.0
	if d.t < SLAM:
		return 1.0 - pow(d.t / SLAM, 2.2)
	return pow(clampf((d.t - d.SPLIT) / OPEN, 0.0, 1.0), 1.8)


# ---------- 그림 위의 글 ----------
## hud.gd의 붓을 빌려 front에 그린다
func _front() -> void:
	if d == null or d.bout == null:
		return
	var was: Control = hud.canvas
	hud.canvas = front
	hud._on_paper = true
	var S := size
	if sheet.visible:
		_front_versus(S)
	elif brink >= EYES_IN and brink < EYES_OUT + 0.1:
		_front_brink(S)
	hud._on_paper = false
	hud.canvas = was


func _front_versus(S: Vector2) -> void:
	var t: float = d.t
	var off := _versus() * S.x * 0.66
	var paper := Game.PAPER
	for i in 2:
		var s := _side(i)
		var left := i == 0
		var x := 74.0 - off if left else S.x - 74.0 + off
		var al := HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT
		var arm: Dictionary = d.sad[i].arm
		var k1 := smoothstep(0.34, 0.50, t)
		var k2 := smoothstep(0.62, 0.80, t)
		var dx := (1.0 - k1) * (-90.0 if left else 90.0)
		var name := String(s.name)
		var nw := Game.font_brush.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 168).x
		var w := S.x * 0.45
		hud._brush(Vector2((x if left else x - w) + dx, S.y - 176.0), name, 168, Color(paper, k1), al, w)
		# 무력: 이름 곁에 작은 글자와 큰 숫자(다치거나 지쳤으면 깎인 값)
		var num := "%d" % roundi(s.might)
		var mx := x + nw + 34.0 if left else x - nw - 34.0 - 150.0
		hud._t(Vector2(mx + dx, S.y - 238.0), "무력", 26, Color(paper, 0.9 * k1), Game.font_bold, HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT, 150.0)
		hud._t(Vector2(mx + dx, S.y - 180.0), num, 62, Color(paper, k1), Game.font_title, HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT, 150.0)
		# 쥔 무기: 한자 · 이름 · 한 줄 풀이
		var dy := (1.0 - k2) * 22.0
		var hz := String(arm.hanja)
		var hw := Game.font_title.get_string_size(hz, HORIZONTAL_ALIGNMENT_LEFT, -1, 50).x
		var aw := Game.font_bold.get_string_size(String(arm.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
		var ax := x if left else x - hw - 20.0 - aw
		hud._t(Vector2(ax, S.y - 104.0 + dy), hz, 50, Color(Game.GOLD.lightened(0.35), k2), Game.font_title)
		hud._t(Vector2(ax + hw + 20.0, S.y - 108.0 + dy), String(arm.name), 36, Color(paper, k2), Game.font_bold)
		var say := String(Arms.book().kinds[arm.kind][2])
		hud._t(Vector2(x if left else x - w, S.y - 58.0 + dy), say, 25, Color(paper, 0.92 * k2), Game.font_bold, al, w)
		# 지닌 보물
		var j := 0
		for r in s.relics:
			var k3 := smoothstep(0.80 + 0.14 * j, 1.0 + 0.14 * j, t)
			var tx: Texture2D = RelicArt.tex(String(Encounters.relic(r).get("pic", r)))
			var at := Vector2(x + 62.0 + j * 300.0 if left else x - 62.0 - j * 300.0, S.y - 420.0)
			front.draw_circle(at, 58.0 * k3, Color(paper, 0.90))
			front.draw_arc(at, 58.0 * k3, 0.0, TAU, 48, Color(Game.INK, 0.9), 3.0, true)
			if tx != null and k3 > 0.0:
				front.draw_texture_rect(tx, Rect2(at - Vector2(52, 52) * k3, Vector2(104, 104) * k3), false)
			var nm := String(Encounters.relic(r).get("name", ""))
			hud._swash(at + Vector2(0, 82), Game.font_bold.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 70.0, 40.0, k3, k3)
			hud._t(at + Vector2(-150, 91), nm, 24, Color(Game.INK, k3), Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, 300.0)
			j += 1
	# 가운데의 對: 부딪치는 순간 크게 찍힌다
	var k := clampf((t - SLAM) / 0.16, 0.0, 1.0)
	if t >= SLAM:
		var out := clampf((t - d.SPLIT) / 0.16, 0.0, 1.0)
		var sz := lerpf(2.3, 1.0, k * (2.0 - k)) * (1.0 + 0.5 * out)
		front.draw_set_transform(Vector2(S.x * 0.5, S.y * 0.47), -0.10, Vector2.ONE * sz)
		front.draw_string_outline(Game.font_title, Vector2(-130, 88), "對", HORIZONTAL_ALIGNMENT_CENTER, 260.0, 236, 34, Color(paper, 0.96 * k * (1.0 - out)))
		front.draw_string(Game.font_title, Vector2(-130, 88), "對", HORIZONTAL_ALIGNMENT_CENTER, 260.0, 236, Color(Game.HAN, k * (1.0 - out)))
		front.draw_set_transform(Vector2.ZERO)
		var fl := 1.0 - clampf((t - SLAM) / 0.20, 0.0, 1.0)
		if fl > 0.0:
			front.draw_rect(Rect2(Vector2.ZERO, S), Color(1.0, 0.98, 0.94, 0.85 * fl * fl))


func _front_brink(S: Vector2) -> void:
	var a := clampf((brink - EYES_IN - 0.12) / 0.14, 0.0, 1.0) * (1.0 - clampf((brink - EYES_OUT) / 0.10, 0.0, 1.0))
	var k := clampf((brink - EYES_IN - 0.12) / 0.20, 0.0, 1.0)
	var y := S.y * 0.535
	front.draw_set_transform(Vector2(S.x * 0.5, y), 0.0, Vector2.ONE * lerpf(1.5, 1.0, k * (2.0 - k)))
	hud._brush(Vector2(-S.x * 0.5, 16.0), "마지막 한 합", 168, Color(Game.HAN, a), HORIZONTAL_ALIGNMENT_CENTER, S.x, 22)
	front.draw_set_transform(Vector2.ZERO)


# ---------- 싸우는 동안 ----------
## 이길 몫을 말로(화면에는 숫자를 보이지 않는다)
static func word(p: float) -> String:
	return "거의 잡았다" if p >= 0.88 else "우리가 앞선다" if p >= 0.62 else "팽팽하다" if p >= 0.40 else "밀리고 있다" if p >= 0.14 else "위태롭다"


## 나서기 전에 보는 말(고르는 창)
static func hope(p: float) -> String:
	return "승산이 크다" if p >= 0.85 else "앞선다" if p >= 0.62 else "팽팽하다" if p >= 0.40 else "버겁다" if p >= 0.15 else "당해 내기 어렵다"


## 꾀가 먹힐 만한가
static func sly(p: float) -> String:
	return "잘 먹힐 듯하다" if p >= 0.62 else "반반이다" if p >= 0.42 else "어려울 듯하다"


static func shade(p: float) -> Color:
	return GOOD if p >= 0.6 else (Game.INK if p >= 0.4 else BAD)


func draw_fight(S: Vector2) -> void:
	if d.step == "ring":
		if not sheet.visible:
			_skip_tag(S, 1.0)
		return
	if d.dark():
		return                         # 먹 그림자와 붉은 해뿐
	var last: bool = d.step == "last"
	_top(S)
	_gear_pops(S)
	if last:
		var cry: Dictionary = d.cry
		var a := clampf(float(cry.t) / 0.15, 0.0, 1.0)
		hud._brush(Vector2(0, S.y * 0.32), cry.text, 120, Color(Game.HAN if d.win else Game.INK, a), HORIZONTAL_ALIGNMENT_CENTER, S.x, 16)
		if cry.sub != "":
			hud._swash(Vector2(S.x * 0.5, S.y * 0.32 + 66.0), 760.0, 66.0, 1.0, (d.t - 1.0) / 0.3)
			hud._t(Vector2(0, S.y * 0.32 + 78.0), cry.sub, 36, Game.INK, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, S.x, 8)
		return
	var busy: bool = brink >= 0.0 and brink < EYES_OUT + 0.2
	if hud.banners.is_empty() and not busy and d.sync.is_empty():
		_plates()
	_cue(S)
	if not art.is_empty():
		var u := float(art.t)
		var a := minf(clampf((u - 0.12) / 0.14, 0.0, 1.0), clampf((ART_SEC + 0.2 - u) / 0.2, 0.0, 1.0))
		var c: Color = _tint(int(art.x)).darkened(0.12)
		var big2 := roundi(lerpf(190.0, 132.0, clampf((u - 0.12) / 0.16, 0.0, 1.0)))
		hud._swash(Vector2(S.x * 0.5, S.y * 0.56), 1150.0, 190.0, a, u / 0.25)
		hud._brush(Vector2(0, S.y * 0.56 + 34.0), art.name, big2, Color(c, a), HORIZONTAL_ALIGNMENT_CENTER, S.x, 14)
		if art.hanja != "":
			hud._t(Vector2(0, S.y * 0.56 + 98.0), art.hanja, 34, Color(Game.INK2, a), Game.font_title, HORIZONTAL_ALIGNMENT_CENTER, S.x, 6)
		return
	if not busy and d.mv.get("name", "") != "cross" and d.sync.is_empty():
		_buttons(S)


## 위: 붓으로 그은 기세(왼쪽 우리 · 오른쪽 적장), 이름과 무기, 숨, 몇 합째, 지금의 형세 한마디
func _top(S: Vector2) -> void:
	var cv: Control = hud.canvas
	var ink := Game.INK
	var tex: Texture2D = hud._swipe_tex()
	var x0 := S.x * 0.5 - HALF
	var x1 := S.x * 0.5 + HALF
	# 글 뒤의 종이 붓질
	hud._swash(Vector2(x0 + 205.0, 112.0), 480.0, 104.0, 1.0, 1.0)
	cv.draw_texture_rect(tex, Rect2(x1 - 445.0, 60.0, -480.0, 104.0), false, Color(Game.PAPER, 0.84))
	hud._swash(Vector2(S.x * 0.5, 118.0), 470.0, 112.0, 1.0, 1.0)
	# 기세
	var gx := lerpf(x0, x1, (float(d.gauge) + 1.0) * 0.5)
	cv.draw_texture_rect(tex, Rect2(x0 - 16.0, 22.0, -(HALF + 20.0), 44.0), false, Color(ink, 0.92))
	cv.draw_texture_rect(tex, Rect2(S.x * 0.5 - 4.0, 22.0, HALF + 20.0, 44.0), false, Color(ink, 0.92))
	cv.draw_rect(Rect2(S.x * 0.5 - 60.0, 26.0, 120.0, 36.0), Color(ink, 0.92))
	if gx - x0 > 6.0:
		cv.draw_texture_rect(tex, Rect2(x0, 28.0, -(gx - x0), 32.0), false, _tint(0).lightened(0.06))
	if x1 - gx > 6.0:
		cv.draw_texture_rect(tex, Rect2(gx, 28.0, x1 - gx, 32.0), false, _tint(1).lightened(0.10))
	cv.draw_line(Vector2(S.x * 0.5, 22.0), Vector2(S.x * 0.5, 66.0), Color(Game.PAPER, 0.55), 2.0)
	var dia := PackedVector2Array([Vector2(gx, 16.0), Vector2(gx + 13.0, 44.0), Vector2(gx, 72.0), Vector2(gx - 13.0, 44.0)])
	cv.draw_colored_polygon(dia, Game.PAPER)
	dia.append(dia[0])
	cv.draw_polyline(dia, ink, 3.0, true)
	for i in 2:
		var s := _side(i)
		var left := i == 0
		var x := x0 + 6.0 if left else x1 - 6.0
		var nw := Game.font_brush.get_string_size(s.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 54).x
		hud._brush(Vector2(x if left else x - nw, 112.0), s.name, 54, _tint(i).darkened(0.32))
		# 무력(다치거나 지쳐 깎이면 지금 것을 붉게)
		var down: bool = roundi(s.might) < roundi(s.base)
		var txt := "무력 %d" % roundi(s.base)
		var now := "→ %d" % roundi(s.might)
		var tw := Game.font_bold.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var mw := Game.font_bold.get_string_size(now, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var px := x + nw + 16.0 if left else x - nw - 16.0 - tw - (8.0 + mw if down else 0.0)
		hud._t(Vector2(px, 104.0), txt, 22, Game.INK3 if down else ink, Game.font_bold)
		if down:
			hud._t(Vector2(px + tw + 8.0, 105.0), now, 24, BAD, Game.font_bold)
		var arm: Dictionary = d.sad[i].arm
		var line := "%s %s" % [arm.hanja, arm.name] if left else "%s %s" % [arm.name, arm.hanja]
		hud._t(Vector2(x if left else x - 300.0, 141.0), line, 22, BAD if d.sad[i].bare else Game.INK2, Game.font_bold, HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT, 300.0)
		# 숨: 몰아치면 줄고 막으면 는다
		var out: bool = Bout.winded(s)
		var bw := 380.0
		var bx := x if left else x - bw
		var c := BAD if out else GOOD.lightened(0.12)
		if out:
			c = c.lightened(0.3 * (0.5 + 0.5 * sin(d.log.sec * 9.0)))
		cv.draw_rect(Rect2(bx, 151.0, bw, 9.0), Color(ink, 0.35))
		var fill := bw * float(s.breath)
		cv.draw_rect(Rect2(bx if left else bx + bw - fill, 151.0, fill, 9.0), c)
		hud._t(Vector2(bx + bw + 8.0 if left else bx - 32.0, 163.0), "숨", 20, BAD if out else Game.INK2, Game.font_bold)
		# 기세: 다 차면 필살기(한 번)
		if not s.arted:
			var full: bool = Bout.ready(s)
			var zw := 380.0
			cv.draw_rect(Rect2(bx, 165.0, zw, 7.0), Color(ink, 0.35))
			var zf := zw * float(s.zeal)
			cv.draw_rect(Rect2(bx if left else bx + zw - zf, 165.0, zf, 7.0), Color("#d08a1e") if not full else Color("#e8b23a").lightened(0.25 * (0.5 + 0.5 * sin(d.log.sec * 8.0))))
			if full:
				hud._t(Vector2(bx, 196.0), "「%s」" % d.art_of(i).name, 22, BAD, Game.font_bold, HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT, zw, 5)
		_stamp(Vector2(S.x * 0.5 - 128.0 if left else S.x * 0.5 + 84.0, 80.0), 44.0, s, left)
	# 몇 합째: 날이 닿을 때마다 한 번 커졌다 돌아온다
	var big2 := 1.0 + 0.45 * maxf(0.0, 1.0 - _n_t / 0.22)
	cv.draw_set_transform(Vector2(S.x * 0.5, 112.0), 0.0, Vector2.ONE * big2)
	hud._t(Vector2(-60, 0), "%d合" % int(d.log.n), 34, ink, Game.font_title, HORIZONTAL_ALIGNMENT_CENTER, 120.0)
	cv.draw_set_transform(Vector2.ZERO)
	var p: float = d.bout.chance()
	if d.step == "fight":
		hud._t(Vector2(S.x * 0.5 - 150.0, 152.0), word(p), 25, shade(p), Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, 300.0, 6)


## 방향을 새긴 도장과 그 이름: 공격은 붉게, 방어는 옥빛, 꾀는 먹빛
func _stamp(at: Vector2, px: float, s: Dictionary, left: bool) -> void:
	var c := _hue(s)
	hud.canvas.draw_rect(Rect2(at, Vector2(px, px)), c)
	hud.canvas.draw_rect(Rect2(at + Vector2(3, 3), Vector2(px - 6, px - 6)), Color(Game.PAPER, 0.85), false, 1.5)
	hud._brush(at + Vector2(0, px * 0.80), _glyph(s), int(px * 0.76), Game.PAPER, HORIZONTAL_ALIGNMENT_CENTER, px)
	var say: String = "성남" if s.rage > 0 else Bout.WORD[Bout.TRICK if _sly(s) else int(s.dir)]
	hud._t(at + Vector2(-88.0 if left else px + 8.0, 32), say, 24, c, Game.font_bold, HORIZONTAL_ALIGNMENT_RIGHT if left else HORIZONTAL_ALIGNMENT_LEFT, 80.0)


## 지금 꾀를 부리고 있거나 부리려 한다
func _sly(s: Dictionary) -> bool:
	return s.plot != "" or s.dir == Bout.TRICK or s == d.bout.us and d.wish != "" or d.mv.get("name", "") in Bout.TRICKS and int(d.mv.x) == (0 if s == d.bout.us else 1)


func _hue(s: Dictionary) -> Color:
	if _sly(s):
		return SLY
	return BAD if s.dir == Bout.ATTACK else GOOD


func _glyph(s: Dictionary) -> String:
	if s.rage > 0:
		return "怒"
	return Bout.GLYPH[Bout.TRICK if _sly(s) else int(s.dir)]


## 말 위의 두 사람 머리 위: 이름과 방향, 둥근 획은 남은 숨
func _plates() -> void:
	var cam: Camera3D = d.battle.cam
	var at := []
	for i in 2:
		var head: Vector3 = d.sad[i].doll.global_transform * Vector3(0, 2.05, 0)
		if cam.is_position_behind(head):
			return
		at.append(cam.unproject_position(head) + Vector2(0, -34))
	var dx: float = at[1].x - at[0].x
	if absf(dx) < 150.0 and absf(at[1].y - at[0].y) < 70.0:
		var m := (150.0 - absf(dx)) * 0.5 * (1.0 if dx >= 0.0 else -1.0)
		at[0].x -= m
		at[1].x += m
	for i in 2:
		var s := _side(i)
		var c := _hue(s)
		var o: Vector2 = at[i]
		o.y = maxf(o.y, 252.0)
		hud.canvas.draw_circle(o, 25.0, Color(Game.INK, 0.78))
		hud.canvas.draw_circle(o, 20.0, c)
		hud._brush(o + Vector2(-20, 11), _glyph(s), 30, Game.PAPER, HORIZONTAL_ALIGNMENT_CENTER, 40.0)
		hud.canvas.draw_arc(o, 25.0, -PI * 0.5, -PI * 0.5 + TAU * float(s.breath), 40, Color("#e0644e") if Bout.winded(s) else Color("#8fd0b4"), 5.0, true)
		hud._t(o + Vector2(-100, -32), s.name, 22, _tint(i).darkened(0.25), Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, 200.0, 7)


## 고리: 붉은 고리가 줄어 먹 고리에 겹치는 순간 아무 단추나
func _cue(S: Vector2) -> void:
	var q: Dictionary = d.sync
	if q.is_empty():
		return
	var cv: Control = hud.canvas
	var c: Vector2 = Vector2(S.x * 0.5, S.y * 0.5)
	var w: Vector3 = d.contact()
	if not d.battle.cam.is_position_behind(w) and d.mv.get("name", "") == "lock":
		c = d.battle.cam.unproject_position(w)
		c = Vector2(clampf(c.x, S.x * 0.3, S.x * 0.7), clampf(c.y, S.y * 0.36, S.y * 0.62))
	var r0 := 58.0
	var left: float = float(q.at) - float(q.t)
	if q.how == "":
		var k := clampf(left / float(q.at), 0.0, 1.0)
		var near := clampf(1.0 - absf(left) / 0.12, 0.0, 1.0)
		cv.draw_circle(c, r0 - 8.0, Color(Game.PAPER, 0.35 + 0.45 * near))
		cv.draw_arc(c, r0, 0.0, TAU, 64, Color(Game.PAPER, 0.95), 15.0, true)
		cv.draw_arc(c, r0, 0.0, TAU, 64, Game.INK, 6.0, true)
		cv.draw_arc(c, r0 + 235.0 * k, 0.0, TAU, 96, Color(Game.PAPER, 0.75), 15.0, true)
		cv.draw_arc(c, r0 + 235.0 * k, 0.0, TAU, 96, Game.HAN, 9.0, true)
		hud._brush(c + Vector2(-60, 24), "合", 62, Color(Game.HAN, 0.45 + 0.55 * near), HORIZONTAL_ALIGNMENT_CENTER, 120.0)
		var say := "고리가 겹칠 때 아무 단추나"
		hud._swash(Vector2(c.x, c.y + 128.0), 470.0, 54.0, 1.0, 1.0)
		hud._t(Vector2(c.x - 300.0, c.y + 138.0), say, 28, Game.INK, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, 600.0, 6)
	elif q.has("done"):
		var u := float(q.t) - float(q.done)
		var a := 1.0 - clampf((u - 0.45) / 0.35, 0.0, 1.0)
		var hit: bool = q.how in ["perfect", "good"]
		if hit:
			cv.draw_arc(c, r0 + 420.0 * u, 0.0, TAU, 96, Color(Game.HAN if q.how == "perfect" else Game.INK, maxf(0.0, 1.0 - u * 2.6)), 16.0 * maxf(0.1, 1.0 - u * 2.0), true)
		var say: String = {"perfect": "딱 맞았다!", "good": "기합이 실렸다!", "miss": "조금 빨랐다"}[q.how]
		hud._brush(Vector2(0, S.y * (0.255 if d.mv.get("name", "") == "lock" else 0.33)), say, 104 if hit else 64, Color(Game.HAN if hit else Game.INK2, a), HORIZONTAL_ALIGNMENT_CENTER, S.x, 14)


## 지닌 보물이 제 몫을 했을 때: 왼쪽 얼굴 아래에 그림과 한 줄
func _gear_pops(S: Vector2) -> void:
	var y := 236.0
	for g in gear:
		var r: Dictionary = Encounters.relic(g.id)
		var u := float(g.t)
		var a := minf(clampf(u / 0.18, 0.0, 1.0), clampf((2.8 - u) / 0.4, 0.0, 1.0))
		var x := S.x * 0.5 - HALF - 22.0 - PX - (1.0 - clampf(u / 0.18, 0.0, 1.0)) * 120.0
		var say := String(Bout.GEAR[g.id].say)
		var w := maxf(Game.font_bold.get_string_size(say, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x, 180.0)
		hud._swash(Vector2(x + 100.0 + w * 0.5, y), w + 200.0, 96.0, a, u / 0.25)
		var tx: Texture2D = RelicArt.tex(String(r.get("pic", g.id)))
		hud.canvas.draw_circle(Vector2(x + 48.0, y), 49.0, Color(Game.PAPER, 0.95 * a))
		if tx != null:
			hud.canvas.draw_texture_rect(tx, Rect2(x + 3.0, y - 45.0, 90.0, 90.0), false, Color(1, 1, 1, a))
		hud.canvas.draw_arc(Vector2(x + 48.0, y), 49.0, 0.0, TAU, 48, Color(Game.HAN, a), 3.5, true)
		hud._t(Vector2(x + 110.0, y - 6.0), String(r.get("name", "")), 26, Color(Game.HAN, a), Game.font_bold)
		hud._t(Vector2(x + 110.0, y + 25.0), say, 23, Color(Game.INK, a), Game.font_bold)
		y += 108.0


func _skip_tag(S: Vector2, a: float) -> void:
	hud._panel(Rect2(S.x - 190.0, S.y - 62.0, 160.0, 40.0), a)
	hud._t(Vector2(S.x - 190.0, S.y - 35.0), "%s  넘기기" % Game.button_name("dodge"), 20, Color(Game.INK, a), Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, 160.0)


## 아래의 단추 셋: 공격 · 방어 · 꾀. 고른 방향은 붉은 테두리
func _buttons(S: Vector2) -> void:
	var cv: Control = hud.canvas
	var ink := Game.INK
	var bout = d.bout
	var c: Dictionary = bout.best(bout.us, bout.them)
	var none: bool = c.is_empty() or bout.us.left <= 0
	var rows := [
		[Game.button_name("light"), "공격", "크게 몰아친다 · 숨이 찬다", bout.us.dir == Bout.ATTACK],
		[Game.button_name("guard"), "방어", "막으며 숨을 고른다", bout.us.dir == Bout.GUARD],
		[Game.button_name("heavy"), "꾀", "틈을 보고 있다" if d.wish != "" else ("남은 꾀가 없다" if none else c.name), d.wish != ""],
		[Game.button_name("ultimate"), "필살기", "틈을 보고 있다" if d.wish_art else ("이미 썼다" if bout.us.arted else ("「%s」 한 번" % d.art_of(0).name if Bout.ready(bout.us) else "기세가 차면 한 번")), d.wish_art or Bout.ready(bout.us)],
	]
	var hues := [BAD, GOOD, SLY, Color("#b8741a")]
	var widths := [330.0, 300.0, 430.0, 340.0]
	var gap := 14.0
	var x: float = (S.x - widths[0] - widths[1] - widths[2] - widths[3] - gap * 3.0) * 0.5
	var y := S.y - 106.0
	var adv: Array = d.advice()
	if adv[0] != "" and d.sync.is_empty():
		var aw := Game.font_bold.get_string_size(adv[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 90.0
		hud._swash(Vector2(S.x * 0.5, y - 36.0), aw, 50.0, 1.0, 1.0)
		hud._t(Vector2(0, y - 26.0), adv[0], 28, adv[1], Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, S.x, 6)
	for i in 4:
		var e: Array = rows[i]
		var dead: bool = i == 2 and none and d.wish == "" or i == 3 and not e[3]
		var r := Rect2(x, y, widths[i], 86.0)
		hud._panel(r)
		if e[3]:
			cv.draw_rect(r, Color(hues[i], 0.13))
			cv.draw_rect(r.grow(1.0), hues[i], false, 5.0)
		if i < 3 and d._press[i] > 0.0:
			cv.draw_rect(r, Color(Game.PAPER, 0.75 * d._press[i]))
		var key := String(e[0])
		var kw := maxf(46.0, Game.font_bold.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 20.0)
		cv.draw_rect(Rect2(x + 14, y + 13, kw, 38), ink if not dead else Game.INK3)
		hud._t(Vector2(x + 14, y + 41), key, 24, Game.PAPER, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, kw)
		hud._t(Vector2(x + 26 + kw, y + 43), e[1], 30, ink if not dead else Game.INK3, Game.font_bold)
		var say := String(e[2])
		if i == 2 and not none and d.wish == "":
			say += " · " + sly(float(c.odds))
		hud._fit(Vector2(x + 16, y + 74), say, 20, ink if not dead else Game.INK3, widths[i] - 32.0)
		if i == 2 and not none:
			# 남은 꾀(꽉 찬 점)
			for k in maxi(2, bout.us.left):
				var o := Vector2(x + widths[i] - 28.0 - k * 24.0, y + 32.0)
				cv.draw_circle(o, 9.0, ink)
				if k >= bout.us.left:
					cv.draw_circle(o, 6.0, Game.PAPER)
		x += widths[i] + gap
	_skip_tag(S, 1.0)
