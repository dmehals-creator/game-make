extends CanvasLayer
## 싸우는 동안의 화면 표시(직접 그림): 목표와 '조의 진이 빈 정도'(지도 싸움은 '적의 남은 힘'), 두 군대의 사기, 한신의 체력·기세,
## 처치 수, 큰 알림(붓글씨), 부장 체력, 버튼 안내, 영화 같은 위아래 띠.

var battle = null
var canvas: Control
var banners: Array = []
var pops: Array = []
var kill_flash := 0.0
var letterbox := 0.0
var letterbox_target := 0.0
var hurt_flash := 0.0
var _last_kills := 0
var streak_flash := 0.0
var feat := {}                 # 백인참 같은 도장 {hanja, name, t}
var panel_sb: StyleBoxFlat
## 얼굴들: 한신(왼쪽 아래)·적장(체력 줄)·말 한마디와 등장 띠
const Faces = preload("res://src/ui/battle_faces.gd")
var faces: Control
var hero_face: Portrait
var foe_face: Portrait
const FACE_PX := 114.0
## 함께 나온 동료의 얼굴 카드(한신 칸 위에 쌓는다)
var ally_faces: Array = []
var ally_glow: Array = []
const ALLY_H := 74.0
const ALLY_W := 366.0


func _ready() -> void:
	layer = 5
	canvas = Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_draw_hud)
	add_child(canvas)
	panel_sb = StyleBoxFlat.new()
	panel_sb.bg_color = Color(0.937, 0.902, 0.824, 0.82)
	panel_sb.set_corner_radius_all(4)
	panel_sb.border_color = Color(0.12, 0.11, 0.1, 0.9)
	panel_sb.set_border_width_all(2)
	hero_face = Portrait.make("hanxin", Vector2(FACE_PX, FACE_PX), Portrait.FACE, "韓信")
	hero_face.live = true
	hero_face.frame_col = Game.INK
	hero_face.frame_w = 2
	hero_face.visible = false      # 자리를 잡기 전(시작하자마자 멈춤)에는 숨긴다
	canvas.add_child(hero_face)
	foe_face = Portrait.make("", Vector2(84, 84), Portrait.FACE)
	foe_face.live = true
	foe_face.frame_col = Game.INK
	foe_face.frame_w = 2
	foe_face.visible = false
	canvas.add_child(foe_face)
	faces = Faces.new()
	add_child(faces)


## 백·삼백·오백 명째에 찍히는 붉은 도장
func stamp_feat(hanja: String, name: String) -> void:
	feat = {"hanja": hanja, "name": name, "t": 0.0}


## 동료의 기운이 찼을 때 카드가 한 번 번쩍인다
func ally_ready(k: int) -> void:
	while ally_glow.size() <= k:
		ally_glow.append(0.0)
	ally_glow[k] = 1.0


func banner(title: String, sub: String = "", red: bool = false, life: float = 3.2) -> void:
	banners.append({"title": title, "sub": sub, "red": red, "t": 0.0, "life": life})
	if banners.size() > 3:
		banners.pop_front()


func pop(text: String, red: bool = false) -> void:
	pops.append({"text": text, "red": red, "t": 0.0})
	if pops.size() > 3:
		pops.pop_front()


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.0001)
	if banners.size() > 0:
		banners[0].t += real
		if banners[0].t >= banners[0].life:
			banners.pop_front()
	for p in pops:
		p.t += real
	while pops.size() > 0 and pops[0].t > 1.1:
		pops.pop_front()
	kill_flash = maxf(0.0, kill_flash - real * 3.0)
	streak_flash = maxf(0.0, streak_flash - real * 1.6)
	if not feat.is_empty():
		feat.t += real
		if feat.t > 2.4:
			feat = {}
	hurt_flash = maxf(0.0, hurt_flash - real * 2.0)
	letterbox = move_toward(letterbox, letterbox_target, real * 2.5)
	faces.lift = canvas.size.y * 0.11 * letterbox - 40.0 * minf(1.0, letterbox)
	_place_faces()
	if battle != null and battle.hero != null:
		var k: int = battle.hero.kills
		if k != _last_kills:
			kill_flash = 1.0
			_last_kills = k
	canvas.queue_redraw()


## 얼굴의 자리와 빛깔(다치면 붉게 흔들리고, 쓰러지면 색이 빠진다)
func _place_faces() -> void:
	var on: bool = battle != null and battle.show_hud and letterbox <= 0.01 and battle.hero != null
	hero_face.visible = on
	if on:
		var h = battle.hero
		hero_face.position = Vector2(30, canvas.size.y - 144.0) + Vector2(sin(hurt_flash * 40.0) * 7.0 * hurt_flash, 0)
		hero_face.modulate = Color.WHITE.lerp(Color(1.0, 0.45, 0.4), hurt_flash * 0.8)
		if h.hp <= 0.0:
			hero_face.modulate = Color(0.6, 0.58, 0.55)
	_place_allies(on)
	var o = battle.officer if battle != null else null
	foe_face.visible = on and o != null and not o.dead and Portrait.has_pic(foe_face.cid)
	if foe_face.visible:
		foe_face.position = Vector2(canvas.size.x * 0.5 - 320.0, 122.0)


## 둥근 전장 지도: 한신이 가운데, 위쪽이 카메라가 보는 쪽. 붉은 점 한군 · 먹 점 적군(점이 클수록 많이 모임) · 마름모 적장 · 고리 동료
const RADAR_R := 104.0
const RADAR_M := 46.0

func _draw_radar(S: Vector2) -> void:
	if not battle.phase in ["hold", "signal_ready", "chase"]:
		return
	var c := Vector2(S.x - 26.0 - RADAR_R, 26.0 + RADAR_R)
	canvas.draw_circle(c, RADAR_R, Color(0.937, 0.902, 0.824, 0.8))
	# 카메라가 보는 쪽(부채꼴)
	var fan := PackedVector2Array([c])
	for i in 9:
		fan.append(c + Vector2.UP.rotated(lerpf(-0.6, 0.6, i / 8.0)) * (RADAR_R - 3.0))
	canvas.draw_colored_polygon(fan, Color(0.12, 0.11, 0.1, 0.07))
	canvas.draw_arc(c, RADAR_R, 0.0, TAU, 56, Color(0.12, 0.11, 0.1, 0.9), 2.5, true)
	canvas.draw_arc(c, RADAR_R * 0.5, 0.0, TAU, 40, Color(0.12, 0.11, 0.1, 0.16), 1.0, true)
	var here: Vector2 = battle.hero.pos2()
	var f := Vector2(-sin(battle.cam_yaw), -cos(battle.cam_yaw))
	var r := Vector2(-f.y, f.x)
	var put := func(p: Vector2, pad: float) -> Vector2:
		var d := p - here
		var v := Vector2(d.dot(r), -d.dot(f)) * (RADAR_R / RADAR_M)
		return c + v.limit_length(RADAR_R - pad)
	var cr = battle.crowd
	for s in cr.sq_team.size():
		var n: int = cr.sq_alive[s]
		if n <= 0:
			continue
		var han: bool = cr.sq_team[s] == cr.HAN
		var rout: bool = cr.sq_mode[s] == cr.M_ROUT
		var rad := 2.5 + sqrt(float(n)) * 0.95
		canvas.draw_circle(put.call(cr.sq_anchor[s], rad + 1.0), rad, Color(Game.HAN if han else Game.INK, 0.28 if rout else 0.72))
	for a in battle.allies:
		var ap: Vector2 = put.call(a.pos2(), 6.0)
		canvas.draw_circle(ap, 5.0, Color(0.937, 0.902, 0.824))
		canvas.draw_arc(ap, 5.0, 0.0, TAU, 16, Game.HAN if a.up() else Game.INK3, 2.5, true)
	var o = battle.officer
	if o != null and not o.dead:
		var op: Vector2 = put.call(o.pos2(), 10.0)
		var dia := PackedVector2Array([op + Vector2(0, -10), op + Vector2(8, 0), op + Vector2(0, 10), op + Vector2(-8, 0)])
		canvas.draw_colored_polygon(dia, Game.INK)
		dia.append(dia[0])
		canvas.draw_polyline(dia, Game.GOLD, 2.5, true)
	# 한신: 몸이 향한 쪽을 가리키는 붉은 화살촉
	var hf: Vector2 = battle.hero.forward2()
	var up := Vector2(hf.dot(r), -hf.dot(f)).normalized()
	var side := Vector2(-up.y, up.x)
	canvas.draw_colored_polygon(PackedVector2Array([c + up * 11.0, c - up * 7.0 + side * 7.5, c - up * 3.0, c - up * 7.0 - side * 7.5]), Game.HAN)


func _ally_rect(k: int, n: int) -> Rect2:
	return Rect2(24.0, canvas.size.y - 162.0 - (n - k) * (ALLY_H + 8.0), ALLY_W, ALLY_H)


func _place_allies(on: bool) -> void:
	if battle == null:
		return
	var n: int = battle.allies.size()
	while ally_faces.size() < n:
		var f := Portrait.make(battle.allies[ally_faces.size()].cid, Vector2(ALLY_H - 8.0, ALLY_H - 8.0), Portrait.FACE)
		f.live = true
		f.frame_col = Game.INK
		f.frame_w = 2
		canvas.add_child(f)
		ally_faces.append(f)
	for k in n:
		var f: Portrait = ally_faces[k]
		f.visible = on and Portrait.has_pic(f.cid)
		f.position = _ally_rect(k, n).position + Vector2(4, 4)
		f.modulate = Color(0.62, 0.6, 0.57) if not battle.allies[k].up() else Color.WHITE
	for k in ally_glow.size():
		ally_glow[k] = maxf(0.0, float(ally_glow[k]) - get_process_delta_time() / maxf(Engine.time_scale, 0.0001) * 0.9)


## 동료 카드: 얼굴 · 이름 · 체력 · 기운, 기운이 차면 부르는 버튼과 필살기 이름
func _draw_allies() -> void:
	var n: int = battle.allies.size()
	for k in n:
		var a = battle.allies[k]
		var r := _ally_rect(k, n)
		var full: bool = a.can_skill()
		_panel(r)
		var tx := r.position.x + ALLY_H + 8.0
		var w := r.size.x - ALLY_H - 20.0
		_t(Vector2(tx, r.position.y + 25), a.title, 23, Game.INK, Game.font_bold)
		if not a.up():
			_t(Vector2(tx, r.position.y + 56), "상처를 싸매는 중 %d" % ceili(a.DOWN_SEC - a.t), 20, Game.INK3, Game.font_bold)
			continue
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.009)
		var sk := "%s 「%s」" % [Game.button_name("ally_%d" % (k + 1)), a.skill.get("name", "")]
		_t(Vector2(tx, r.position.y + 25), sk, 21 if full else 19, Game.HAN if full else Color(Game.INK3, 0.75), Game.font_bold, HORIZONTAL_ALIGNMENT_RIGHT, w)
		_bar(Rect2(tx, r.position.y + 36, w, 11), a.hp / a.max_hp, Game.HAN)
		_bar(Rect2(tx, r.position.y + 53, w, 11), a.gauge / 100.0, Game.GOLD if not full else Color(0.85, 0.7, 0.2).lerp(Game.HAN, beat))
		if full:
			canvas.draw_rect(r.grow(2.0 + beat * 2.0), Color(Game.HAN, 0.55 + 0.45 * beat), false, 3.0)
		var g: float = ally_glow[k] if k < ally_glow.size() else 0.0
		if g > 0.0:
			canvas.draw_rect(r.grow(4.0 + (1.0 - g) * 26.0), Color(Game.HAN, g * 0.8), false, 4.0)


## 동료의 머리 위 이름(멀거나 뒤에 있거나, 화면 가장자리·왼쪽 카드에 걸리면 그리지 않는다)
func _draw_ally_tags() -> void:
	var cam: Camera3D = battle.cam
	for a in battle.allies:
		var at: Vector3 = a.global_position + Vector3(0, 2.45, 0)
		if cam.is_position_behind(at) or cam.global_position.distance_to(at) > 34.0:
			continue
		var p := cam.unproject_position(at)
		if p.x < 60.0 or p.x > canvas.size.x - 60.0 or (p.x < 440.0 and p.y > canvas.size.y - 340.0):
			continue
		_t(p - Vector2(80, 0), a.title, 24, Game.HAN if a.up() else Game.INK3, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, 160.0, 5)


# ---------- 그리기 도우미 ----------
func _t(pos: Vector2, s: String, size: int, c: Color, f: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0, outline := 0) -> void:
	var fo: Font = f if f != null else Game.font_bold
	if outline > 0:
		canvas.draw_string_outline(fo, pos, s, align, w, size, outline, Color(0.937, 0.902, 0.824, c.a * 0.9))
	canvas.draw_string(fo, pos, s, align, w, size, c)


func _bar(r: Rect2, v: float, c: Color, back := Color(0.12, 0.11, 0.1, 0.35)) -> void:
	canvas.draw_rect(r, back)
	canvas.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(v, 0.0, 1.0), r.size.y)), c)
	canvas.draw_rect(r, Color(0.12, 0.11, 0.1, 0.9), false, 2.0)


func _panel(r: Rect2, a := 1.0) -> void:
	panel_sb.bg_color.a = 0.82 * a
	panel_sb.border_color.a = 0.9 * a
	panel_sb.draw(canvas.get_canvas_item(), r)


# ---------- 그리기 ----------
func _draw_hud() -> void:
	if battle == null:
		return
	var S := canvas.size
	var ink := Game.INK
	var red := Game.HAN
	var hero = battle.hero
	# 다친 느낌: 가장자리가 붉게
	if hurt_flash > 0.0 or (hero != null and hero.hp < hero.max_hp * 0.3):
		var a := maxf(hurt_flash * 0.35, 0.18 if hero != null and hero.hp < hero.max_hp * 0.3 else 0.0)
		for k in 6:
			var w := 24.0 + k * 22.0
			var col := Color(0.55, 0.08, 0.06, a * (1.0 - k / 6.0) * 0.5)
			canvas.draw_rect(Rect2(0, 0, w, S.y), col)
			canvas.draw_rect(Rect2(S.x - w, 0, w, S.y), col)
	var cine: bool = letterbox > 0.01
	if not cine and battle.show_hud:
		_draw_objective(S)
		_draw_armies(S)
		_draw_ally_tags()
		_draw_radar(S)
		_draw_hero(S)
		_draw_allies()
		_draw_kills(S)
		_draw_officer(S)
		_draw_hints(S)
	# 받아치기 같은 짧은 글
	for p in pops:
		var a: float = clampf(1.2 - p.t, 0.0, 1.0)
		var y: float = S.y * 0.42 - p.t * 40.0
		_t(Vector2(0, y), p.text, 64, Color(red.r, red.g, red.b, a) if p.red else Color(ink.r, ink.g, ink.b, a), Game.font_brush, HORIZONTAL_ALIGNMENT_CENTER, S.x, 10)
	# 큰 알림
	if banners.size() > 0:
		var b: Dictionary = banners[0]
		var a2 := minf(1.0, minf(b.t / 0.25, (b.life - b.t) / 0.5))
		var by := S.y * 0.3
		var col: Color = red if b.red else ink
		_t(Vector2(0, by), b.title, 120, Color(col.r, col.g, col.b, a2), Game.font_brush, HORIZONTAL_ALIGNMENT_CENTER, S.x, 14)
		if b.sub != "":
			_t(Vector2(0, by + 62), b.sub, 32, Color(ink.r, ink.g, ink.b, a2), Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, S.x, 8)
	# 영화 띠
	if letterbox > 0.0:
		var h := S.y * 0.11 * letterbox
		canvas.draw_rect(Rect2(0, 0, S.x, h), Color(0.08, 0.07, 0.06))
		canvas.draw_rect(Rect2(0, S.y - h, S.x, h), Color(0.08, 0.07, 0.06))


func _draw_objective(S: Vector2) -> void:
	var w := 720.0
	var x := S.x * 0.5 - w * 0.5
	_panel(Rect2(x, 18, w, 92))
	_t(Vector2(x, 58), battle.objective, 34, Game.INK, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, w)
	if battle.meter_label != "":
		_t(Vector2(x + 24, 94), battle.meter_label, 22, Game.INK3, Game.font_body)
		_bar(Rect2(x + 250, 78, w - 280, 18), battle.meter / 100.0, Game.HAN)


func _draw_armies(S: Vector2) -> void:
	var c = battle.crowd
	var x := 24.0
	var y := 20.0
	_panel(Rect2(x, y, 360, 112))
	_t(Vector2(x + 18, y + 40), "漢", 34, Game.HAN, Game.font_title)
	_t(Vector2(x + 64, y + 36), "한군 %d" % c.alive_count(0), 24, Game.INK, Game.font_bold)
	_bar(Rect2(x + 190, y + 18, 150, 16), c.army_morale(0) / 100.0, Game.HAN)
	_t(Vector2(x + 18, y + 92), battle.enemy_seal, 34, Game.INK3, Game.font_title)
	_t(Vector2(x + 64, y + 88), "%s군 %d" % [battle.enemy_name, c.alive_count(1)], 24, Game.INK, Game.font_bold)
	_bar(Rect2(x + 190, y + 70, 150, 16), c.army_morale(1) / 100.0, Color(0.55, 0.53, 0.5))
	_t(Vector2(x + 190, y + 52), "사기", 16, Game.INK3, Game.font_body)
	_t(Vector2(x + 190, y + 104), "사기", 16, Game.INK3, Game.font_body)


func _draw_hero(S: Vector2) -> void:
	var h = battle.hero
	var x := 24.0
	var y := S.y - 150.0
	_panel(Rect2(x, y, 470 + FACE_PX + 6.0, 126))
	x += FACE_PX + 6.0
	_t(Vector2(x + 18, y + 42), "韓信", 36, Game.HAN, Game.font_title)
	_t(Vector2(x + 110, y + 38), "한신 · 대장", 24, Game.INK, Game.font_bold)
	_t(Vector2(x + 252, y + 38), "%d / %d" % [ceili(h.hp), int(h.max_hp)], 22, Game.INK, Game.font_bold, HORIZONTAL_ALIGNMENT_RIGHT, 200.0)
	_bar(Rect2(x + 18, y + 54, 434, 20), h.hp / h.max_hp, Game.HAN)
	var full: bool = h.momentum >= 100.0
	var gc := Game.GOLD if not full else Color(0.85, 0.7, 0.2).lerp(Game.HAN, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012))
	_bar(Rect2(x + 18, y + 84, 434, 14), h.momentum / 100.0, gc)
	_t(Vector2(x + 18, y + 118), "기세" + ("  · 대기술 「배수일격」 %s" % Game.button_name("ultimate") if full else ""), 18, Game.INK if full else Game.INK3, Game.font_bold)


func _draw_kills(S: Vector2) -> void:
	var h = battle.hero
	var x := S.x - 270.0
	var y := S.y - 170.0
	var sc := 1.0 + kill_flash * 0.15
	_panel(Rect2(x + 26, y + 6, 226, 126))
	_t(Vector2(x + 42, y + 42), "처치", 24, Game.INK2, Game.font_bold)
	_t(Vector2(x - 40, y + 118), str(h.kills), int(92 * sc), Game.HAN if kill_flash > 0.5 else Game.INK, Game.font_brush, HORIZONTAL_ALIGNMENT_RIGHT, 280.0, 10)
	# 이어 베기: 열 명부터. 밑줄이 줄어드는 동안 또 베면 이어진다
	if battle.streak >= 10:
		var big := int(44 + streak_flash * 26)
		_t(Vector2(x - 160, y - 24), "%d 연속" % battle.streak, big, Game.HAN, Game.font_brush, HORIZONTAL_ALIGNMENT_RIGHT, 400.0, 12)
		var bw := 170.0 * clampf(battle.streak_t / battle.STREAK_SEC, 0.0, 1.0)
		canvas.draw_rect(Rect2(x + 240.0 - bw - 2.0, y - 10, bw + 4.0, 9), Color(0.937, 0.902, 0.824, 0.9))
		canvas.draw_rect(Rect2(x + 240.0 - bw, y - 8, bw, 5), Game.HAN)
	if not feat.is_empty():
		var k := clampf(float(feat.t) / 0.14, 0.0, 1.0)
		var a := clampf((2.4 - float(feat.t)) / 0.4, 0.0, 1.0)
		var n: int = String(feat.hanja).length()
		var fs := 58.0 * lerpf(2.1, 1.0, k * k)
		var sz := Vector2(fs * n + fs * 0.7, fs * 1.62)
		var o := Vector2(x + 240.0 - (58.0 * n + 40.0) * 0.5, y - 140.0)
		canvas.draw_set_transform(o, -0.06, Vector2.ONE)
		canvas.draw_rect(Rect2(-sz * 0.5, sz), Color(Game.HAN, a * k))
		canvas.draw_rect(Rect2(-sz * 0.5 + Vector2(5, 5), sz - Vector2(10, 10)), Color(0.96, 0.92, 0.84, a * k), false, 2.5)
		canvas.draw_string(Game.font_title, Vector2(-sz.x * 0.5, fs * 0.36), feat.hanja, HORIZONTAL_ALIGNMENT_CENTER, sz.x, int(fs), Color(0.96, 0.92, 0.84, a * k))
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_officer(S: Vector2) -> void:
	var o = battle.officer
	if o == null or o.dead:
		return
	var w := 640.0
	var x := S.x * 0.5 - w * 0.5
	var y := 122.0
	var fw := 84.0 if Portrait.has_pic(foe_face.cid) else 0.0
	_panel(Rect2(x, y, w, 84.0 if fw > 0.0 else 66.0))
	_t(Vector2(x + fw + 18, y + (38.0 if fw > 0.0 else 32.0)), o.title, 26, Game.INK, Game.font_bold)
	_bar(Rect2(x + fw + 18, y + (52.0 if fw > 0.0 else 42.0), w - fw - 36, 15), o.hp / o.max_hp, Color(0.55, 0.13, 0.1))


func _draw_hints(S: Vector2) -> void:
	var vcd: float = battle.han_volley_cd
	var s := "%s 약공격 · %s 강공격 · %s 회피 · %s 막기 · %s 돌격 · %s 지켜라 · %s 쇠뇌%s" % [
		Game.button_name("light"), Game.button_name("heavy"), Game.button_name("dodge"),
		Game.button_name("guard"), Game.button_name("cmd_charge"), Game.button_name("cmd_hold"),
		Game.button_name("cmd_volley"), "" if vcd <= 0.0 else " %d초" % ceili(vcd)]
	if battle.hint != "":
		s = battle.hint
	var tw := Game.font_bold.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 20).x
	# 가운데에 두되 한신 칸과 겹치면 오른쪽으로 비킨다
	var x0 := maxf(S.x * 0.5 - tw * 0.5 - 18.0, 24.0 + 470.0 + FACE_PX + 6.0 + 14.0)
	canvas.draw_rect(Rect2(x0, S.y - 44.0, tw + 36.0, 32.0), Color(0.937, 0.902, 0.824, 0.72))
	_t(Vector2(x0 + 18.0, S.y - 21), s, 20, Game.INK2, Game.font_bold)
