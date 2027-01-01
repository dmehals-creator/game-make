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
## 부대 싸움(battle.war가 있을 때): 전세 띠 · 우리 부대 카드 · 적의 작전 띠 · 부대 머리 위 표 · 오른쪽 소식 줄
const Army = preload("res://src/battle/army.gd")
const View = preload("res://src/battle/command_view.gd")
const Battlefield = preload("res://src/battle/battlefield.gd")
var notes: Array = []          # {text, red, t}
var unit_flash := 0.0
var marked = null              # 방금 나타난 부대(복병) — 몇 초 동안 화살표로 가리킨다
var mark_t := 0.0
var notes_y := 282.0           # 오른쪽 알림의 자리(큰 글씨가 나오면 그 아래로 비킨다)
var plan_face: Portrait
const NOTE_SEC := 4.6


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
	hero_face = Portrait.make(battle.hero_id, Vector2(FACE_PX, FACE_PX), Portrait.FACE, String(battle.hero.info.hanja))
	hero_face.live = true
	hero_face.frame_col = Game.INK
	hero_face.frame_w = 2
	hero_face.visible = false      # 자리를 잡기 전(시작하자마자 멈춤)에는 숨긴다
	canvas.add_child(hero_face)
	foe_face = Portrait.make("", Vector2(84, 84), Portrait.FACE)
	_swipe_tex()                                # 글 뒤의 붓질은 미리 만들어 둔다(처음 뜰 때 멈칫하지 않게)
	foe_face.live = true
	foe_face.frame_col = Game.INK
	foe_face.frame_w = 2
	foe_face.visible = false
	canvas.add_child(foe_face)
	plan_face = Portrait.make("", Vector2(72, 72), Portrait.FACE)
	plan_face.live = true
	plan_face.frame_col = Game.INK
	plan_face.frame_w = 2
	plan_face.visible = false
	canvas.add_child(plan_face)
	faces = Faces.new()
	faces.battle = battle
	add_child(faces)


## 오른쪽 위(전장 지도 아래)에 쌓이는 짧은 소식
func note(text: String, red: bool = false) -> void:
	notes.append({"text": text, "red": red, "t": 0.0})
	if notes.size() > 4:
		notes.pop_front()


## 화면이 먹빛으로 덮였다가 걷힌다(한신이 업혀 나올 때)
func ink_wipe(sec: float) -> void:
	var r := ColorRect.new()
	r.color = Color(Game.INK, 0.0)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	var tw := create_tween()
	tw.tween_property(r, "color:a", 1.0, sec * 0.45)
	tw.tween_interval(sec * 0.15)
	tw.tween_property(r, "color:a", 0.0, sec * 0.4)
	tw.tween_callback(r.queue_free)


func mark_unit(u) -> void:
	marked = u
	mark_t = 5.0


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


## 부대가 무너졌다는 짧은 소식: 싸움을 가리지 않게 전세 띠 바로 아래에 작게. 잇달으면 한 줄로 묶는다
func broke(side: String, unit: String, red: bool) -> void:
	for b in banners:
		if b.get("small", false) and b.red == red and b.names.size() < 3:
			b.names.append(unit)
			b.title = "%s 무너졌다" % World.i_ga(side + " " + " · ".join(b.names))
			b.t = minf(b.t, 0.25)
			return
	banners.append({"title": "%s 무너졌다" % World.i_ga(side + " " + unit), "sub": "", "red": red, "t": 0.0, "life": 1.7, "small": true, "names": [unit]})
	if banners.size() > 3:
		banners.pop_front()


func pop(text: String, red: bool = false) -> void:
	# 한꺼번에 여럿이 뜨면 줄을 나눈다(같은 자리에 겹쳐 쓰지 않게)
	var line := 0
	while pops.any(func(p): return int(p.line) == line):
		line += 1
	pops.append({"text": text, "red": red, "t": 0.0, "line": line, "y": 0.0})
	if pops.size() > 3:
		pops.pop_front()


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.0001)
	# 눈매 띠가 지나가는 동안, 하늘에서 내려다보는 동안(작전 회의·지휘) 큰 글씨는 기다린다(띠에 가리거나 부대 이름을 가린다)
	if banners.size() > 0 and faces.cut == null and not _sky():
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
	unit_flash = maxf(0.0, unit_flash - real * 0.8)
	mark_t = maxf(0.0, mark_t - real)
	notes_y = move_toward(notes_y, 282.0 if banners.is_empty() or banners[0].get("small", false) else 408.0, real * 900.0)
	for q in notes:
		q.t += real
	while notes.size() > 0 and notes[0].t > NOTE_SEC:
		notes.pop_front()
	letterbox = move_toward(letterbox, letterbox_target, real * 2.5)
	faces.lift = canvas.size.y * 0.11 * letterbox - 40.0 * minf(1.0, letterbox) + (64.0 if _sky() else (150.0 if battle != null and battle.duel != null and battle.duel.step in ["ring", "fight"] else 0.0))      # 하늘 시점에서는 명령 단추, 일기토에서는 방향 단추 위로
	_place_faces()
	if battle != null and battle.hero != null:
		var k: int = battle.hero.kills
		if k != _last_kills:
			kill_flash = 1.0
			_last_kills = k
	canvas.queue_redraw()


## 얼굴의 자리와 빛깔(다치면 붉게 흔들리고, 쓰러지면 색이 빠진다)
func _place_faces() -> void:
	var dl: bool = battle != null and battle.duel != null and battle.duel.on
	var on: bool = battle != null and battle.show_hud and letterbox <= 0.01 and battle.hero != null and not _sky() and not dl          # 일기토의 두 얼굴은 duel_show.gd가 그린다
	hero_face.visible = on
	if on:
		var h = battle.hero
		hero_face.position = Vector2(30, canvas.size.y - 144.0) + Vector2(sin(hurt_flash * 40.0) * 7.0 * hurt_flash, 0)
		hero_face.modulate = Color.WHITE.lerp(Color(1.0, 0.45, 0.4), hurt_flash * 0.8)
		if h.hp <= 0.0:
			hero_face.modulate = Color(0.6, 0.58, 0.55)
	_place_allies(on)
	var pl: bool = on and battle.war != null and not battle.war.plan_now.is_empty() and battle.phase == "hold"
	var who: String = battle.war.plan_now.get("face", battle.foe_id) if pl else ""
	plan_face.visible = pl and Portrait.has_pic(who)
	if plan_face.visible:
		if plan_face.cid != who:
			plan_face.set_who(who)
		plan_face.position = Vector2(canvas.size.x * 0.5 - PLAN_W * 0.5 + 8.0, _plan_y() + 8.0)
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
	if battle.war != null and battle.phase == "hold":
		_radar_units(put, c)
	for s in cr.sq_team.size() if battle.war == null or battle.phase != "hold" else 0:
		var n: int = cr.sq_alive[s]
		if n <= 0:
			continue
		var han: bool = cr.sq_team[s] == cr.HAN
		var rout: bool = cr.sq_mode[s] == cr.M_ROUT
		var rad := 2.5 + sqrt(float(n)) * 0.95
		canvas.draw_circle(put.call(cr.sq_anchor[s], rad + 1.0), rad, Color(Game.ours if han else Game.INK, 0.28 if rout else 0.72))
	for a in battle.allies:
		var ap: Vector2 = put.call(a.pos2(), 6.0)
		canvas.draw_circle(ap, 5.0, Color(0.937, 0.902, 0.824))
		canvas.draw_arc(ap, 5.0, 0.0, TAU, 16, Game.ours if a.up() else Game.INK3, 2.5, true)
	var o = battle.officer
	if o != null and not o.dead:
		var op: Vector2 = put.call(o.pos2(), 10.0)
		var dia := PackedVector2Array([op + Vector2(0, -10), op + Vector2(8, 0), op + Vector2(0, 10), op + Vector2(-8, 0)])
		canvas.draw_colored_polygon(dia, Game.INK)
		dia.append(dia[0])
		canvas.draw_polyline(dia, Game.GOLD, 2.5, true)
	if battle.weather != null and battle.weather.id != "clear":
		var tag: String = "%s %s" % [battle.weather.s.hanja, battle.weather.s.name]
		var tw := Game.font_bold.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 26.0
		_panel(Rect2(c + Vector2(-tw * 0.5, RADAR_R + 5.0), Vector2(tw, 32.0)))
		_t(c + Vector2(-tw * 0.5, RADAR_R + 28.0), tag, 20, Game.INK2, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, tw)
	# 영웅: 몸이 향한 쪽을 가리키는 우리 색의 화살촉
	var hf: Vector2 = battle.hero.forward2()
	var up := Vector2(hf.dot(r), -hf.dot(f)).normalized()
	var side := Vector2(-up.y, up.x)
	canvas.draw_colored_polygon(PackedVector2Array([c + up * 11.0, c - up * 7.0 + side * 7.5, c - up * 3.0, c - up * 7.0 - side * 7.5]), Game.ours)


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
		var wits = battle.war.wits if a.wise else null
		var aim: Dictionary = wits.pick(a) if wits != null else {}
		if wits != null and aim.is_empty():
			full = false
		_panel(r)
		var tx := r.position.x + ALLY_H + 8.0
		var w := r.size.x - ALLY_H - 20.0
		_t(Vector2(tx, r.position.y + 25), a.title, 23, Game.INK, Game.font_bold)
		if not a.up():
			_t(Vector2(tx, r.position.y + 56), "상처를 싸매는 중 %d" % ceili(a.DOWN_SEC - a.t), 20, Game.INK3, Game.font_bold)
			continue
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.009)
		var sk := "%s 「%s」" % [Game.button_name("ally_%d" % (k + 1)), a.skill.get("name", "")]
		if wits != null:
			# 책사: 지금 쥔 꾀와 그 꾀가 노리는 부대
			sk = "%s 「%s」" % [Game.button_name("ally_%d" % (k + 1)), wits.title(a, aim.id)] if not aim.is_empty() else ""
			_fit(Vector2(tx, r.position.y + 47), wits.aim_text(a), 19, Game.INK if full else Color(Game.INK3, 0.85), w)
			_bar(Rect2(tx, r.position.y + 55, w * 0.34, 9), a.hp / a.max_hp, Game.ours)
			_bar(Rect2(tx + w * 0.38, r.position.y + 55, w * 0.62, 9), a.gauge / 100.0, Game.GOLD if not full else Color(0.85, 0.7, 0.2).lerp(Game.HAN, beat))
		_t(Vector2(tx, r.position.y + 25), sk, 21 if full else 19, Game.HAN if full else Color(Game.INK3, 0.75), Game.font_bold, HORIZONTAL_ALIGNMENT_RIGHT, w)
		if wits == null:
			_bar(Rect2(tx, r.position.y + 36, w, 11), a.hp / a.max_hp, Game.ours)
			_bar(Rect2(tx, r.position.y + 53, w, 11), a.gauge / 100.0, Game.GOLD if not full else Color(0.85, 0.7, 0.2).lerp(Game.HAN, beat))
		if full:
			canvas.draw_rect(r.grow(2.0 + beat * 2.0), Color(Game.HAN, 0.55 + 0.45 * beat), false, 3.0)
		var g: float = ally_glow[k] if k < ally_glow.size() else 0.0
		if g > 0.0:
			canvas.draw_rect(r.grow(4.0 + (1.0 - g) * 26.0), Color(Game.HAN, g * 0.8), false, 4.0)


## 이을 수 있는 짧은 동안: 영웅의 머리 위에 협공 도장과 누를 단추, 줄어드는 붓줄(큰 글씨가 떠 있으면 그 아래)
var _cue_y := 0.0
func _draw_duo_cue() -> void:
	var c: Array = battle.duo_cue()
	if c.is_empty():
		_cue_y = 0.0
		return
	var cam: Camera3D = battle.cam
	var at: Vector3 = battle.hero.global_position + Vector3(0, 2.6 + battle.hero.tall(), 0)
	if cam.is_position_behind(at):
		return
	var p := cam.unproject_position(at)
	var want := clampf(p.y - 58.0, _cue_top(canvas.size), canvas.size.y - 330.0)
	_cue_y = want if _cue_y <= 0.0 else lerpf(_cue_y, want, 1.0 - exp(-14.0 * get_process_delta_time() / maxf(Engine.time_scale, 0.0001)))
	p = Vector2(clampf(p.x, 420.0, canvas.size.x - 420.0), _cue_y)
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.02)
	var r := Rect2(p - Vector2(33, 33), Vector2(66, 66))
	canvas.draw_rect(r.grow(5.0 + beat * 5.0), Color(Game.HAN, 0.25 + 0.35 * beat), false, 4.0)
	canvas.draw_rect(r, Color(Game.HAN, 0.96))
	canvas.draw_rect(r.grow(-4.0), Color(Game.PAPER, 0.85), false, 2.0)
	_t(Vector2(r.position.x, r.position.y + 51), "挾", 48, Game.PAPER, Game.font_title, HORIZONTAL_ALIGNMENT_CENTER, 66.0)
	_brush(Vector2(p.x + 46, p.y + 22), Game.button_name(c[0]), 60, Game.HAN, HORIZONTAL_ALIGNMENT_LEFT, 300.0, 12)
	var w: float = 170.0 * float(c[1])
	canvas.draw_rect(Rect2(p.x - w * 0.5 - 2.0, p.y + 44, w + 4.0, 11), Color(0.937, 0.902, 0.824, 0.9))
	canvas.draw_rect(Rect2(p.x - w * 0.5, p.y + 46, w, 7), Game.HAN)


## 책사가 노리는 부대 위의 도장: 기운이 찬 책사마다 하나씩(이간이면 두 부대를 잇는 줄까지)
func _draw_wits() -> void:
	if battle.phase != "hold" or faces.cut != null:
		return
	var cam: Camera3D = battle.cam
	for k in battle.allies.size():
		var a = battle.allies[k]
		if not a.wise or not a.can_skill():
			continue
		var w: Dictionary = battle.war.wits.pick(a)
		if w.is_empty():
			continue
		var pts: Array[Vector2] = []
		var at: Array = []
		if w.get("officer", false):
			at.append(battle.officer.global_position + Vector3(0, 3.0, 0))
		for key in ["u", "v"]:
			if w.has(key):
				at.append(battle.gpos(w[key].pos, 3.3))
		for q in at:
			if cam.is_position_behind(q):
				continue
			var p := cam.unproject_position(q) + Vector2(0, -52.0)
			if p.x > 50.0 and p.x < canvas.size.x - 50.0 and p.y > 100.0 and p.y < canvas.size.y - 220.0:
				p = _beside(p, 30.0, 34.0)
				if p != Vector2.INF:
					pts.append(p)
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.007)
		if pts.size() == 2:
			canvas.draw_dashed_line(pts[0], pts[1], Color(Game.HAN, 0.55 + 0.35 * beat), 3.0, 12.0)
		var info: Dictionary = battle.war.wits.info(String(w.id))
		for p in pts:
			_wit_seal(p, String(info.get("seal", "計")), Game.button_name("ally_%d" % (k + 1)), beat)


## 붉은 도장 하나와 부르는 단추
func _wit_seal(p: Vector2, glyph: String, key: String, beat: float) -> void:
	var r := Rect2(p - Vector2(20, 20), Vector2(40, 40))
	canvas.draw_rect(r.grow(3.0 + beat * 2.5), Color(Game.HAN, 0.22 + 0.25 * beat), false, 3.0)
	canvas.draw_rect(r, Color(Game.HAN, 0.94))
	canvas.draw_rect(r.grow(-3.0), Color(Game.PAPER, 0.8), false, 1.5)
	_t(Vector2(r.position.x, r.position.y + 31), glyph, 29, Game.PAPER, Game.font_title, HORIZONTAL_ALIGNMENT_CENTER, 40.0)
	_t(Vector2(r.position.x - 30, r.position.y - 8), key, 21, Game.HAN, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, 100.0, 6)


## 동료의 머리 위 이름(멀거나 뒤에 있거나, 화면 가장자리·왼쪽 카드에 걸리면 그리지 않는다)
func _draw_ally_tags() -> void:
	if faces.cut != null:
		return                    # 얼굴 띠가 떠 있는 동안은 글씨끼리 겹치지 않게
	var cam: Camera3D = battle.cam
	for a in battle.allies:
		var at: Vector3 = a.global_position + Vector3(0, 2.45 + a.tall(), 0)
		if cam.is_position_behind(at) or cam.global_position.distance_to(at) > 34.0:
			continue
		var p := cam.unproject_position(at)
		if p.x < 60.0 or p.x > canvas.size.x - 60.0 or (p.x < 440.0 and p.y > canvas.size.y - 340.0):
			continue
		if notes.size() > 0 and p.x > canvas.size.x - 720.0 and p.y > notes_y - 8.0 and p.y < notes_y + 40.0 * notes.size() + 22.0:
			continue
		if battle.duel != null and battle.duel.panel.grow_individual(80, 6, 80, 26).has_point(p):
			continue                    # 일기토를 부르는 칸 위에는 쓰지 않는다
		_t(p - Vector2(80, 0), a.title, 24, Game.on_paper(Game.ours) if a.up() else Game.INK3, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, 160.0, 5)


# ---------- 그리기 도우미 ----------
var _on_paper := false          # 종이판 위에 쓰는 동안: 밤에도 먹빛 그대로(종이색으로 바꾸면 판에 묻힌다)


func _t(pos: Vector2, s: String, size: int, c: Color, f: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0, outline := 0) -> void:
	var fo: Font = f if f != null else Game.font_bold
	if outline > 0:
		var edge := Color(0.937, 0.902, 0.824, c.a * 0.9)
		if not _on_paper and battle != null and battle.weather != null and battle.weather.dark:
			# 어두운 싸움터에서는 밝은 글씨에 어두운 테두리
			edge = Color(0.04, 0.045, 0.07, c.a * 0.88)
			c = Color(Game.PAPER, c.a) if c.s < 0.4 and c.v < 0.6 else Color(c.lightened(0.34), c.a)
		canvas.draw_string_outline(fo, pos, s, align, w, size, outline, edge)
	canvas.draw_string(fo, pos, s, align, w, size, c)


## 붓글씨 한 줄. 숫자만은 반듯한 글꼴로 쓴다(붓글씨로 쓴 71은 「키」로, 1은 「ㅣ」로 읽힌다)
func _brush(pos: Vector2, s: String, size: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0, outline := 0) -> void:
	var parts := []                      # [글, 숫자인가, 너비]
	for ch in s:
		var num: bool = ch >= "0" and ch <= "9"
		if parts.is_empty() or parts[-1][1] != num:
			parts.append([ch, num, 0.0])
		else:
			parts[-1][0] += ch
	var small := int(size * 0.84)
	var full := 0.0
	for p in parts:
		p[2] = (Game.font_title if p[1] else Game.font_brush).get_string_size(p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, small if p[1] else size).x
		full += p[2]
	var x := pos.x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x += (w - full) * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x += w - full
	for p in parts:
		_t(Vector2(x, pos.y), p[0], small if p[1] else size, c, Game.font_title if p[1] else Game.font_brush, HORIZONTAL_ALIGNMENT_LEFT, -1.0, outline)
		x += p[2]


static var _swipe: ImageTexture

## 옆으로 한 번 그은 붓 자국(투명도만): 왼쪽은 붓을 댄 자리라 뭉툭하고 오른쪽은 말라 갈라진다
static func _swipe_tex() -> ImageTexture:
	if _swipe == null:
		var n := FastNoiseLite.new()
		n.seed = 11
		n.frequency = 0.05
		var im := Image.create(384, 48, false, Image.FORMAT_RGBA8)
		for y in 48:
			var v := absf((y - 23.5) / 23.5)
			var lean := n.get_noise_2d(y * 5.0, 90.0) * 0.05          # 털마다 닿고 떨어지는 자리가 조금씩 다르다
			for x in 384:
				var u := x / 383.0
				var hair := n.get_noise_2d(x * 0.35, y * 7.0)
				var ends := minf((u + lean) / 0.07, (1.0 - u + lean * 2.0) / 0.20)
				var a := smoothstep(0.0, 1.0, ends + hair * 0.9) * smoothstep(1.0, 0.74, v + n.get_noise_2d(x * 0.5, 300.0) * 0.22)
				im.set_pixel(x, y, Color(1, 1, 1, a))
		_swipe = ImageTexture.create_from_image(im)
	return _swipe


## 병사들 위에 놓이는 글의 바탕: 옅은 종이(밤에는 먹) 붓질이 왼쪽에서 오른쪽으로 그어진다. grow 0 → 1
func _swash(mid: Vector2, w: float, h: float, a: float, grow: float) -> void:
	var night: bool = battle != null and battle.weather != null and battle.weather.dark
	var g := 1.0 - pow(1.0 - clampf(grow, 0.02, 1.0), 3.0)
	canvas.draw_texture_rect_region(_swipe_tex(), Rect2(mid.x - w * 0.5, mid.y - h * 0.5, w * g, h), Rect2(0, 0, 384.0 * g, 48.0),
		Color(0.05, 0.055, 0.08, 0.74 * a) if night else Color(Game.PAPER, 0.84 * a))


## 좁은 칸의 글: 너비를 넘치면 그만큼 작게 쓴다
func _fit(pos: Vector2, s: String, size: int, c: Color, room: float, f: Font = null) -> void:
	var fo: Font = f if f != null else Game.font_bold
	var need := fo.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_t(pos, s, size if need <= room else maxi(12, int(size * room / need)), c, fo)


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
	if letterbox <= 0.01 and (hurt_flash > 0.0 or (hero != null and hero.hp < hero.max_hp * 0.3)):
		var a := maxf(hurt_flash * 0.35, 0.18 if hero != null and hero.hp < hero.max_hp * 0.3 else 0.0)
		for k in 6:
			var w := 24.0 + k * 22.0
			var col := Color(0.55, 0.08, 0.06, a * (1.0 - k / 6.0) * 0.5)
			canvas.draw_rect(Rect2(0, 0, w, S.y), col)
			canvas.draw_rect(Rect2(S.x - w, 0, w, S.y), col)
	var cine: bool = letterbox > 0.01
	if battle.duel != null and battle.duel.on:
		battle.duel.draw(self, S)
	elif not cine and battle.show_hud and not _sky():
		if battle.war != null:
			_draw_units()
			_draw_wits()
			_draw_tide(S)
			if battle.story != null and battle.phase == "hold":
				_draw_story(S)
			_draw_grand(S)
			if battle.war.siege != null:
				_draw_marks(battle.war.siege.marks(), S)
				battle.war.siege.draw(self, S)
			_draw_plan(S)
			_draw_chance(S)
			battle.duel.draw_ask(self, S)
			_draw_notes(S)
			_draw_lesson(S)
		else:
			_draw_objective(S)
			_draw_armies(S)
		_draw_strikes()
		_draw_here()
		_draw_ally_tags()
		_draw_burst(S)
		_draw_radar(S)
		_draw_hero(S)
		_draw_allies()
		_draw_duo_cue()
		_draw_kills(S)
		_draw_officer(S)
		_draw_hints(S)
	# 받아치기 같은 짧은 글
	for p in pops:
		var a: float = clampf(1.2 - p.t, 0.0, 1.0)
		p.y = maxf(float(p.y), _pop_y(S))
		var y: float = float(p.y) + int(p.line) * 64.0 - p.t * 40.0
		_brush(Vector2(0, y), p.text, 64, Color(red.r, red.g, red.b, a) if p.red else Color(ink.r, ink.g, ink.b, a), HORIZONTAL_ALIGNMENT_CENTER, S.x, 10)
	# 큰 알림
	if _banner_on():
		var b: Dictionary = banners[0]
		var a2 := minf(1.0, minf(b.t / 0.25, (b.life - b.t) / 0.5))
		b["y"] = maxf(float(b.get("y", 0.0)), _banner_y(S))   # 떠 있는 동안에는 위로 도로 올라가지 않는다
		var by: float = b.y
		var col: Color = red if b.red else ink
		if b.get("small", false):
			var nw := Game.font_title.get_string_size(b.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
			_swash(Vector2(S.x * 0.5, by - 15.0), nw + 170.0, 66.0, a2, b.t / 0.22)
			_brush(Vector2(0, by), b.title, 46, Color(Color("#a01e14") if b.red else Game.INK, a2), HORIZONTAL_ALIGNMENT_CENTER, S.x, 0)
		else:
			_brush(Vector2(0, by), b.title, 120, Color(col.r, col.g, col.b, a2), HORIZONTAL_ALIGNMENT_CENTER, S.x, 14)
		if b.sub != "":
			var sw := Game.font_bold.get_string_size(b.sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x
			_swash(Vector2(S.x * 0.5 + 8.0, by + 51.0), sw + 210.0, 62.0, a2, b.t / 0.3)
			_t(Vector2(0, by + 62), b.sub, 32, Color(ink.r, ink.g, ink.b, a2), Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, S.x, 8)
	# 영화 띠
	if letterbox > 0.0:
		var h := S.y * 0.11 * letterbox
		canvas.draw_rect(Rect2(0, 0, S.x, h), Color(0.08, 0.07, 0.06))
		canvas.draw_rect(Rect2(0, S.y - h, S.x, h), Color(0.08, 0.07, 0.06))
		if battle != null and battle.phase == "intro" and battle.phase_t > 0.8:
			canvas.draw_string(Game.font_body, Vector2(0, S.y - h * 0.5 + 9.0), "%s  다음" % Game.button_name("dodge"), HORIZONTAL_ALIGNMENT_RIGHT, S.x - 48.0, 24, Color(Game.PAPER, 0.62 * letterbox))


func _draw_objective(S: Vector2) -> void:
	var w := 720.0
	var x := S.x * 0.5 - w * 0.5
	_panel(Rect2(x, 18, w, 92))
	_t(Vector2(x, 58), battle.objective, 34, Game.INK, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, w)
	if battle.meter_label != "":
		_t(Vector2(x + 24, 94), battle.meter_label, 22, Game.INK3, Game.font_body)
		_bar(Rect2(x + 250, 78, w - 280, 18), battle.meter / 100.0, Game.HAN)


# ---------- 부대 싸움 ----------
var _marks_at := []            # 싸움터의 표시가 화면에서 놓인 자리(부대 표가 비킨다)
var _list_y := 20.0             # 왼쪽 위 부대 칸의 아래 끝(이름표가 비킨다)
const PLAN_W := 640.0
const PLAN_Y := 132.0

## 지휘 화면(하늘)이 열려 있나
func _sky() -> bool:
	return battle != null and battle.war != null and battle.war.view != null and battle.war.view.k > 0.35


## 전세 띠: 왼쪽 붉은 우리, 오른쪽 먹빛 적. 끝까지 밀면 이긴다
func _draw_tide(S: Vector2) -> void:
	var w := 760.0
	var x := S.x * 0.5 - w * 0.5
	_panel(Rect2(x, 16, w, 106))
	_t(Vector2(x, 50), battle.objective, 28, Game.INK, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, w)
	if battle.phase != "hold":
		var cr = battle.crowd
		_t(Vector2(x, 96), "%s군 %d  ·  달아나는 적 %d" % [battle.our_name, cr.alive_count(0), cr.alive_count(1)], 24, Game.INK2, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, w)
		return
	var a = battle.war.army
	var men := [0, 0]
	for u in a.units:
		if not u.broken:
			men[u.team] += u.men
	var r := Rect2(x + 122, 64, w - 244, 26)
	var k: float = clampf((a.tide + 100.0) / 200.0, 0.0, 1.0)
	canvas.draw_rect(r, Color(0.24, 0.22, 0.2, 0.92))
	canvas.draw_rect(Rect2(r.position, Vector2(r.size.x * k, r.size.y)), Game.ours)
	# 흐르는 쪽을 가리키는 빗금
	var bx := r.position.x + r.size.x * k
	canvas.draw_rect(Rect2(bx - 3, r.position.y - 6, 6, r.size.y + 12), Game.GOLD)
	canvas.draw_rect(r, Game.INK, false, 2.0)
	canvas.draw_line(Vector2(r.get_center().x, r.position.y - 4), Vector2(r.get_center().x, r.end.y + 4), Color(Game.PAPER, 0.8), 2.0)
	_t(Vector2(x + 16, 86), "%s %d" % [battle.our_seal, men[0]], 25, Game.on_paper(Game.ours), Game.font_title)
	_t(Vector2(x + w - 116, 86), "%d %s" % [men[1], battle.enemy_seal], 25, Game.INK, Game.font_title, HORIZONTAL_ALIGNMENT_RIGHT, 100.0)
	var say := "전세 — 팽팽하다"
	if a.tide > 60.0:
		say = "전세 — 적이 무너지기 직전이다"
	elif a.tide > 18.0:
		say = "전세 — 우리가 밀고 있다"
	elif a.tide < -60.0:
		say = "전세 — 무너지기 직전이다"
	elif a.tide < -18.0:
		say = "전세 — 밀리고 있다"
	if battle.story != null and battle.story.tide_say() != "":
		say = battle.story.tide_say()
	else:
		var hard := _tide_truth(a, men)
		if hard != "":
			# 기세만 보면 이기는 듯해도 부대가 바닥났으면 그것부터 말한다
			var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
			_t(Vector2(x, 115), hard, 21, Color("#8a1c12").lerp(Color("#d8381f"), beat), Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, w)
			return
	_t(Vector2(x, 114), say, 19, Game.on_paper(Game.ours) if a.tide > 18.0 else (Game.INK3 if a.tide > -18.0 else Color("#8a2f10")), Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, w)


## 전세 막대(기세)만으로는 알 수 없는 것: 남은 부대와 병사의 차이. 말할 것이 없으면 ""
func _tide_truth(a, men: Array) -> String:
	var left: int = a.alive_units(0).size()
	var had: int = a.units.filter(func(u): return u.team == 0).size()
	if had >= 3 and left == 1 and a.tide <= 60.0:
		return "마지막 부대만 남았다 — 무너지면 진다"
	if a.tide > 60.0 or battle.war.siege != null:          # 공성에서는 병사의 수가 성벽 뒤의 군사를 다 말해 주지 않는다
		return ""
	if had >= 4 and left == 2 and men[1] > men[0]:
		return "우리 부대가 둘만 남았다 — 곁에서 지켜라"
	if a.tide > -18.0 and men[0] * 2 < men[1]:
		return "기세는 버티지만 병사가 모자란다" if a.tide <= 18.0 else "기세는 우리 것 — 병사는 적이 두 배"
	return ""


## 열전의 싸움: 전세 띠 양옆의 칸(그 싸움에만 있는 셈)과 싸움터 위에 뜨는 표시. 무엇을 보일지는 story_*.gd가 정한다
func _draw_story(S: Vector2) -> void:
	var st = battle.story
	var mid := S.x * 0.5
	var l: Dictionary = st.left()
	if not l.is_empty():
		var r := Rect2(mid - 380.0 - 236.0, 16, 226, 106)
		_panel(r)
		_fit(r.position + Vector2(14, 32), String(l.title), 23, Game.INK, 200.0)
		_bar(Rect2(r.position + Vector2(14, 44), Vector2(198, 18)), float(l.k), l.col)
		_fit(r.position + Vector2(14, 90), String(l.say), 20, l.get("say_col", Game.INK2), 200.0)
	var q: Dictionary = st.right()
	if not q.is_empty():
		var r2 := Rect2(mid + 380.0 + 10.0, 16, 196, 106)
		_panel(r2)
		var o := r2.position
		_fit(o + Vector2(14, 32), String(q.title), 23, Game.INK, 170.0)
		if q.has("pots"):
			# 양식 같은 것: 하나에 동그라미 하나, 남은 만큼 찬다
			_t(o + Vector2(66, 32), String(q.value), 23, q.get("value_col", Game.INK2), Game.font_bold)
			for i in Array(q.pots).size():
				var c := o + Vector2(38.0 + i * 60.0, 70.0)
				var k: float = q.pots[i]
				canvas.draw_arc(c, 21.0, 0.0, TAU, 32, Game.INK, 2.5, true)
				if k > 0.0:
					var pts := PackedVector2Array([c])
					for j in 25:
						pts.append(c + Vector2.UP.rotated(TAU * k * float(j) / 24.0) * 18.0)
					canvas.draw_colored_polygon(pts, q.pot_col)
		else:
			_t(o + Vector2(0, 74), String(q.value), 38, q.get("value_col", Game.INK), Game.font_title, HORIZONTAL_ALIGNMENT_CENTER, 196.0)
			var qs := String(q.get("say", ""))
			var qw := Game.font_bold.get_string_size(qs, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			_t(o + Vector2(0, 98), qs, 18 if qw <= 184.0 else maxi(12, int(18.0 * 184.0 / qw)), Game.INK2, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, 196.0)
	_draw_marks(st.marks(), S)


## 싸움터의 표시: 다투는 자리 위에 뜨는 낙관과 거리(열전 · 공성). y = 땅에서 띄울 높이
func _draw_marks(list: Array, S: Vector2) -> void:
	var cam: Camera3D = battle.cam
	var mid := S.x * 0.5
	var used := []
	_marks_at.clear()
	for m in list:
		var at: Vector3 = battle.gpos(m.at, float(m.get("y", 6.4)))
		var d: float = battle.hero.pos2().distance_to(m.at)
		var p := cam.unproject_position(at)
		if cam.is_position_behind(at):
			# 등 뒤에 있으면 화면 가장자리에
			p = Vector2(S.x - 70.0 if cam.global_transform.basis.x.dot(at - cam.global_position) > 0.0 else 70.0, S.y * 0.45)
		# 적장의 체력 칸이나 적의 작전을 알리는 띠가 떠 있으면 그 아래로 비킨다
		var top := 158.0
		if absf(clampf(p.x, 400.0, S.x - 390.0) - mid) < PLAN_W * 0.5 + 96.0:
			if _top_end() > PLAN_Y:
				top = _top_end() + 38.0
			if _banner_on() and not banners[0].get("small", false):          # 큰 붓글씨와 겹쳐 둘 다 안 읽히지 않게 그 아래로
				top = maxf(top, float(banners[0].get("y", _banner_y(S))) + 118.0)
		# 바로 곁의 것은 제자리에 둔다: 가장자리로 밀려나면 엉뚱한 데를 가리켜 지나쳐 버린다
		var near := 1.0 - smoothstep(10.0, 18.0, d) if not cam.is_position_behind(at) else 0.0
		p = Vector2(clampf(p.x, lerpf(400.0, 90.0, near), S.x - lerpf(390.0, 90.0, near)), clampf(p.y, top, S.y * lerpf(0.62, 0.70, near)))
		# 두 표가 화면 가장자리에 함께 몰리면 아래로 비켜 세운다
		for w in used:
			if absf(w.x - p.x) < 190.0 and absf(w.y - p.y) < 92.0:
				p.y = w.y + 96.0
		used.append(p)
		_marks_at.append(p)
		var col: Color = m.get("col", Color("#c2410c"))
		canvas.draw_circle(p, 23.0, Color(0.937, 0.902, 0.824, 0.92))
		canvas.draw_arc(p, 21.0, -PI * 0.5, -PI * 0.5 + TAU * maxf(0.001, float(m.k)), 40, col, 6.0, true)
		canvas.draw_arc(p, 25.0, 0.0, TAU, 40, Game.INK, 2.5, true)
		_t(p + Vector2(-20, 10), String(m.glyph), 27, col.darkened(0.3), Game.font_title, HORIZONTAL_ALIGNMENT_CENTER, 40.0)
		var tag: String = m.get("tag", "%s %dm" % [m.text, int(d)])
		var tw: float = Game.font_bold.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 20.0
		canvas.draw_rect(Rect2(p.x - tw * 0.5, p.y + 30.0, tw, 28.0), Color(0.937, 0.902, 0.824, 0.86))      # 군사들 위에서도 읽히게 종이를 댄다
		_t(p + Vector2(-tw * 0.5, 51), tag, 20, Game.INK, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, tw)


## 우리 부대 카드(왼쪽 위)와 부대 머리 위 표
func _draw_units() -> void:
	if battle.phase != "hold":
		return
	var a = battle.war.army
	var cam: Camera3D = battle.cam
	# 머리 위 표: 멀수록 작고 옅게
	for u in a.units:
		if u.broken:
			continue
		var at: Vector3 = battle.gpos(u.pos, 3.3)
		if cam.is_position_behind(at):
			continue
		var d := cam.global_position.distance_to(at)
		if d > 85.0 or d < 5.0:
			continue
		var p := cam.unproject_position(at)
		if p.x < 40.0 or p.x > canvas.size.x - 40.0 or p.y < 140.0 or p.y > canvas.size.y - 180.0:
			continue
		var sc := clampf(26.0 / d, 0.5, 0.82)
		p = _beside(p, 62.0 * sc + 4.0, 22.0 * sc)
		if p == Vector2.INF:
			continue
		if _marks_at.any(func(w): return absf(w.x - p.x) < 118.0 and absf(w.y + 14.0 - p.y) < 62.0):
			continue                 # 싸움터의 표시(살길·아이…)와 겹치면 표시를 살린다
		View.draw_plate(canvas, u, p, clampf(1.25 - d / 90.0, 0.35, 0.95), false, false, sc)
		if u == marked and mark_t > 0.0:
			var by := p.y - 34.0 - 8.0 * absf(sin(mark_t * 6.0))
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(p.x, by + 14), Vector2(p.x - 13, by - 8), Vector2(p.x + 13, by - 8)]), Game.HAN)
	var y := 20.0
	for u in a.units:
		if u.team != 0 or u.hidden:
			continue
		var r := Rect2(24, y, 262, 46)
		_panel(r, 0.9 if not u.broken else 0.55)
		var fade := 1.0 if not u.broken else 0.4
		canvas.draw_rect(Rect2(28, y + 4, 38, 38), Color(Game.ours, fade))
		_t(Vector2(33, y + 33), View.GLYPH[u.kind], 29, Color(Game.over(Game.ours), fade), Game.font_title)
		_t(Vector2(74, y + 22), u.name, 19, Color(Game.INK, fade), Game.font_bold)
		var st: String = "빠져나갔다" if u.gone else ("무너졌다" if u.broken else a.state_word(u))
		_t(Vector2(74, y + 22), st, 17, Game.HAN if u.open > 0.0 and not u.broken else Color(Game.INK3, fade), Game.font_bold, HORIZONTAL_ALIGNMENT_RIGHT, 204.0)
		if not u.broken:
			_bar(Rect2(74, y + 29, 204, 10), float(u.men) / maxf(1.0, u.men0), Game.ours)
		y += 50.0
	_list_y = y


## 왼쪽 위의 부대 칸과 오른쪽 위의 둥근 지도에 가려지지 않게 옆으로 비킨 자리(half·tall 표의 반 폭과 반 높이). 그 뒤에 푹 들어가 있으면 Vector2.INF
func _beside(p: Vector2, half: float, tall: float) -> Vector2:
	if p.y - tall < _list_y and p.x - half < 290.0:
		return Vector2(290.0 + half, p.y) if p.x > 220.0 else Vector2.INF
	var rx := canvas.size.x - 30.0 - RADAR_R * 2.0
	if p.y - tall < 30.0 + RADAR_R * 2.0 and p.x + half > rx:
		return Vector2(rx - half, p.y) if p.x < rx + 50.0 else Vector2.INF
	return p


## 적장의 체력 칸이 떠 있는가
func _officer_on() -> bool:
	return battle.officer != null and not battle.officer.dead


## 가운데 위에 쌓이는 것들은 뒤의 것이 앞의 것을 비킨다: 전세 띠 → 적장의 체력 칸 → 적의 작전 → 조작 귀띔 → 큰 글씨 → 짧은 글 → 협공 도장
func _plan_y() -> float:
	return PLAN_Y + (86.0 if _officer_on() else 0.0)


func _plan_on() -> bool:
	return battle.war != null and not battle.war.plan_now.is_empty() and battle.phase == "hold"


func _lesson_y() -> float:
	return _plan_y() + (98.0 if _plan_on() else 4.0)


func _top_end() -> float:
	if battle.war != null and not battle.war.card().is_empty():
		return _lesson_y() + 54.0
	return _plan_y() + (88.0 if _plan_on() else -10.0)


func _banner_on() -> bool:
	return banners.size() > 0 and faces.cut == null and not _sky()


func _banner_y(S: Vector2) -> float:
	if banners[0].get("small", false):
		return _top_end() + 58.0
	return maxf(S.y * 0.3, _top_end() + 108.0)


func _pop_y(S: Vector2) -> float:
	return maxf(S.y * 0.42, float(banners[0].get("y", _banner_y(S))) + 186.0) if _banner_on() and not banners[0].get("small", false) else S.y * 0.42


## 협공 도장이 올라갈 수 있는 가장 높은 자리
func _cue_top(S: Vector2) -> float:
	var y := 450.0
	if _banner_on():
		y = maxf(y, float(banners[0].get("y", _banner_y(S))) + (40.0 if banners[0].get("small", false) else 136.0))
	for p in pops:
		y = maxf(y, maxf(float(p.y), _pop_y(S)) + int(p.line) * 64.0 + 66.0)
	return minf(y, S.y - 330.0)


## 적의 작전: 무엇을 하려는지와 받아칠 길. 붉은 줄이 다 차면 움직인다
func _draw_plan(S: Vector2) -> void:
	var p: Dictionary = battle.war.plan_now
	if p.is_empty() or battle.phase != "hold":
		return
	var x := S.x * 0.5 - PLAN_W * 0.5
	var into := clampf(float(p.t) / 0.2, 0.0, 1.0)
	var y := _plan_y() - (1.0 - into) * 20.0
	_panel(Rect2(x, y, PLAN_W, 88), into)
	var tx := x + (94.0 if plan_face.visible else 20.0)
	var hot: bool = float(p.t) < float(p.warn)
	_t(Vector2(tx, y + 36), String(p.title), 28, Color("#8a1c12") if hot else Game.INK, Game.font_bold)
	_t(Vector2(tx, y + 67), "→ " + String(p.tip), 21, Game.INK2, Game.font_bold)
	if hot:
		var k := clampf(float(p.t) / float(p.warn), 0.0, 1.0)
		canvas.draw_rect(Rect2(tx, y + 78, (x + PLAN_W - 18.0 - tx) * k, 4), Color("#8a1c12"))


## 틈: 한신이 알아본 적의 빈 곳. 버튼 하나로 그 부대를 보낸다(가는 줄이 다 줄면 사라진다)
## 대계: 전세 띠 왼쪽의 칸(상류의 물 · 강바닥의 적)과, 때가 왔을 때 아래 가운데에 뜨는 큰 단추
func _draw_grand(S: Vector2) -> void:
	var g = battle.war.grand
	if battle.phase != "hold":
		return
	var l: Dictionary = g.panel()
	if not l.is_empty() and (battle.story == null or battle.story.left().is_empty()):
		var r := Rect2(S.x * 0.5 - 380.0 - 266.0, 16, 256, 106)
		_panel(r)
		var tx := 14.0 if not l.has("wind") else 54.0
		_fit(r.position + Vector2(tx, 32), String(l.title), 23, Game.INK, 244.0 - tx)
		_bar(Rect2(r.position + Vector2(14, 48), Vector2(228, 16)), float(l.k), l.col)
		_fit(r.position + Vector2(14, 90), String(l.say), 20, l.get("say_col", Game.INK2), 230.0)
		if l.has("wind"):
			# 바람이 부는 쪽(카메라가 보는 쪽이 위)
			var w: Vector2 = l.wind
			var f := Vector2(-sin(battle.cam_yaw), -cos(battle.cam_yaw))
			var up := Vector2(w.dot(Vector2(-f.y, f.x)), -w.dot(f)).normalized()
			var o := r.position + Vector2(29, 25)
			var sd := Vector2(-up.y, up.x)
			canvas.draw_circle(o, 19.0, Color(0.937, 0.902, 0.824, 0.9))
			canvas.draw_arc(o, 19.0, 0.0, TAU, 32, Game.INK, 2.0, true)
			canvas.draw_colored_polygon(PackedVector2Array([o + up * 15.0, o - up * 9.0 + sd * 9.0, o - up * 4.0, o - up * 9.0 - sd * 9.0]), l.col)
	var c: Dictionary = g.call_out()
	if c.is_empty():
		return
	if c.get("wait", false):
		# 아직 때가 아니다: 작은 쪽지로
		var tw := Game.font_bold.get_string_size(c.say, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 23).x + 36.0
		_panel(Rect2(S.x * 0.5 - tw * 0.5, S.y * 0.72, tw, 46), 0.9)
		_t(Vector2(S.x * 0.5 - tw * 0.5, S.y * 0.72 + 32), c.say, 23, Game.INK2, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, tw)
		return
	var bt := Game.button_name("stratagem")
	var fb := Game.font_bold
	var w := 40.0 + 60.0 + 18.0 + maxf(fb.get_string_size(c.title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 32).x, fb.get_string_size(c.say, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 21).x)
	var x := S.x * 0.5 - w * 0.5
	var y := S.y * 0.69
	var beat := 0.5 + 0.5 * sin(battle.time * 8.0)
	_panel(Rect2(x, y, w, 92))
	canvas.draw_rect(Rect2(x - 4, y - 4, w + 8, 100), Color(Game.HAN, 0.35 + 0.5 * beat), false, 4.0)
	var key := Rect2(x + 14, y + 16, 60, 60)
	canvas.draw_rect(key, Game.HAN.lerp(Color("#e0452e"), beat))
	canvas.draw_rect(key, Game.INK, false, 2.0)
	_t(Vector2(key.position.x, y + 58), bt, 34 if bt.length() < 2 else 25, Game.PAPER, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, 60.0)
	_t(Vector2(x + 92, y + 42), c.title, 32, Color("#8a1c12"), Game.font_bold)
	_t(Vector2(x + 92, y + 74), c.say, 21, c.get("col", Game.INK2), Game.font_bold)


func _draw_chance(S: Vector2) -> void:
	var c: Dictionary = battle.war.chance
	if c.is_empty() or battle.phase != "hold" or not battle.war.grand.call_out().is_empty():
		return
	var into := clampf(float(c.t) / 0.2, 0.0, 1.0)
	var bt := Game.button_name("chance")
	var fb := Game.font_bold
	var w := 40.0 + 52.0 + 16.0 + maxf(fb.get_string_size(c.title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 25).x, fb.get_string_size(c.act, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 21).x)
	var x := S.x * 0.5 - w * 0.5
	var y := S.y * (0.7 if not battle.hero.riding() else 0.745) + (1.0 - into) * 20.0          # 말을 타면 몸이 화면을 더 차지한다
	_panel(Rect2(x, y, w, 78), into)
	var beat := 0.5 + 0.5 * sin(float(c.t) * 7.0)
	var key := Rect2(x + 14, y + 12, 52, 50)
	canvas.draw_rect(key, Game.HAN.lerp(Color("#c8321e"), beat))
	canvas.draw_rect(key, Game.INK, false, 2.0)
	_t(Vector2(key.position.x, y + 47), bt, 28 if bt.length() < 2 else 23, Game.PAPER, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, 52.0)
	_t(Vector2(x + 82, y + 34), c.title, 25, Color("#8a1c12"), Game.font_bold)
	_t(Vector2(x + 82, y + 61), c.act, 21, Game.INK2, Game.font_bold)
	canvas.draw_rect(Rect2(x + 14, y + 69, (w - 28.0) * (1.0 - float(c.t) / battle.war.CHANCE_LIFE), 4), Game.HAN)


## 떨쳐 내기를 쓸 수 있을 때: 영웅 곁에 누를 단추를 크게
var _burst_k := 0.0
func _draw_burst(S: Vector2) -> void:
	var h = battle.hero
	var on: bool = h != null and h.can_burst() and battle.phase in ["hold", "signal_ready", "chase"] and faces.cut == null
	_burst_k = move_toward(_burst_k, 1.0 if on else 0.0, get_process_delta_time() / maxf(Engine.time_scale, 0.0001) * 7.0)
	if _burst_k <= 0.01:
		return
	var cam: Camera3D = battle.cam
	var at: Vector3 = h.global_position + Vector3(0, 1.1 + h.tall(), 0)
	var p := Vector2(S.x * 0.5, S.y * 0.5) if cam.is_position_behind(at) else cam.unproject_position(at)
	var how: Array = h.info.get("burst", ["奮", "떨쳐 내기"])
	var bt := Game.button_name("heavy")
	var f := Game.font_bold
	var bw := maxf(54.0, f.get_string_size(bt, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 24).x + 24.0)
	var w := bw + f.get_string_size(how[1], HORIZONTAL_ALIGNMENT_LEFT, -1.0, 28).x + 44.0
	var x := clampf(p.x + 92.0, 480.0, S.x - w - 40.0)
	var y := clampf(p.y - 30.0, S.y * 0.3, S.y * 0.64)
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.014)
	var gr := (1.0 - _burst_k) * 14.0
	_panel(Rect2(x - gr, y - gr, w + gr * 2.0, 60.0 + gr * 2.0), _burst_k)
	canvas.draw_rect(Rect2(x - 3.0 - beat * 3.0, y - 3.0 - beat * 3.0, w + 6.0 + beat * 6.0, 66.0 + beat * 6.0), Color(Game.HAN, _burst_k * (0.5 + 0.5 * beat)), false, 4.0)
	canvas.draw_rect(Rect2(x + 9.0, y + 9.0, bw, 42.0), Color(Game.HAN.lerp(Color("#d8381f"), beat), _burst_k))
	_t(Vector2(x + 9.0, y + 39.0), bt, 24, Color(Game.PAPER, _burst_k), f, HORIZONTAL_ALIGNMENT_CENTER, bw)
	_t(Vector2(x + bw + 24.0, y + 40.0), how[1], 28, Color("#8a1c12", _burst_k), f)


## 영웅이 여기 있다: 병사들 속에 섞이면 머리 위에 금빛 표시와 이름
var _here_k := 0.0
var _here_cd := 0.0
var _here_on := false
func _draw_here() -> void:
	var h = battle.hero
	var dt := get_process_delta_time()
	_here_cd -= dt
	if _here_cd <= 0.0:
		_here_cd = 0.2
		var near := 0
		for tm in [0, 1]:
			near += battle.crowd.query(h.pos2(), 3.0, tm).size()
		_here_on = near >= (3 if _here_on else 5) and h.state != "dead" and faces.cut == null
	_here_k = move_toward(_here_k, 1.0 if _here_on else 0.0, dt * 5.0)
	var cam: Camera3D = battle.cam
	var at: Vector3 = h.global_position + Vector3(0, 2.35 + h.tall(), 0)
	if _here_k <= 0.01 or cam.is_position_behind(at):
		return
	var p := cam.unproject_position(at) + Vector2(0, -4.0 + sin(Time.get_ticks_msec() * 0.005) * 3.0)
	for q in [[13.0, Color(0.07, 0.055, 0.045, 0.9 * _here_k)], [9.0, Color(0.98, 0.79, 0.30, _here_k)]]:
		var r: float = q[0]
		canvas.draw_colored_polygon(PackedVector2Array([p + Vector2(-r, -r * 0.9), p + Vector2(r, -r * 0.9), p + Vector2(0, r * 0.9)]), q[1])
	canvas.draw_string_outline(Game.font_bold, p + Vector2(-80, -20), battle.hero_name, HORIZONTAL_ALIGNMENT_CENTER, 160.0, 24, 7, Color(0.07, 0.055, 0.045, 0.9 * _here_k))
	canvas.draw_string(Game.font_bold, p + Vector2(-80, -20), battle.hero_name, HORIZONTAL_ALIGNMENT_CENTER, 160.0, 24, Color(1.0, 0.86, 0.50, _here_k))


## 지금 영웅에게 칼을 든 병사: 머리 위 붉은 붓 자국. 칼이 닿을 때가 가까울수록 굵고 짧아진다(막거나 구를 때를 알 수 있게)
func _draw_strikes() -> void:
	var cr = battle.crowd
	if cr == null or cr.strikes.is_empty():
		return
	var cam: Camera3D = battle.cam
	for i in cr.strikes:
		var k := clampf(cr.st_t[i] / (cr.ATTACK_T * 0.62), 0.0, 1.0)
		var at: Vector3 = battle.gpos(cr.pos[i], 2.25)
		if cam.is_position_behind(at):
			continue
		var p := cam.unproject_position(at)
		if p.x < 20.0 or p.y < 20.0 or p.x > canvas.size.x - 20.0 or p.y > canvas.size.y - 20.0:
			continue
		var sc := clampf(9.0 / maxf(2.0, cam.global_position.distance_to(at)), 0.6, 1.5)
		var c := Color(Game.HAN.lerp(Color("#ff4a2a"), k), 0.55 + 0.45 * k)
		var ln := (46.0 - 16.0 * k) * sc
		var th := (6.0 + 8.0 * k) * sc
		# 종이빛 테두리를 먼저 그어 어두운 병사들 위에서도 또렷하게
		for q in [[Color(Game.PAPER, c.a * 0.85), th + 5.0 * sc], [c, th]]:
			canvas.draw_line(p + Vector2(-ln * 0.38, -ln), p, q[0], q[1], true)
			canvas.draw_line(p + Vector2(ln * 0.38, -ln), p, q[0], q[1], true)


## 새 조작 귀띔(war.gd의 lesson): 위쪽 가운데 종이 쪽지. 누를 단추는 붉은 칸
func _draw_lesson(S: Vector2) -> void:
	var q: Dictionary = battle.war.card()
	if q.is_empty():
		return
	var f := Game.font_bold
	var a := clampf(float(q.t) / 0.25, 0.0, 1.0) * clampf((battle.war.LESSON_SEC - float(q.t)) / 0.6, 0.0, 1.0)
	var w := f.get_string_size(q.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 24).x + 44.0
	var ks := []
	for k in q.keys:
		ks.append([Game.button_name(k), f.get_string_size(Game.button_name(k), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 24).x + 24.0])
		w += ks[-1][1] + 10.0
	var x := (S.x - w) * 0.5
	var y := _lesson_y() - (1.0 - minf(1.0, float(q.t) / 0.25)) * 16.0
	_panel(Rect2(x, y, w, 54.0), a)
	x += 16.0
	var beat := 0.5 + 0.5 * sin(float(q.t) * 6.0)
	for k in ks:
		canvas.draw_rect(Rect2(x, y + 9.0, k[1], 36.0), Color(Game.HAN.lightened(0.18 * beat), a))
		_t(Vector2(x + 12.0, y + 36.0), k[0], 24, Color(Game.PAPER, a), f)
		x += k[1] + 10.0
	_t(Vector2(x + 4.0, y + 36.0), q.text, 24, Color(Game.INK, a), f)


func _draw_notes(S: Vector2) -> void:
	var y := notes_y
	for i in notes.size():
		var q: Dictionary = notes[notes.size() - 1 - i]
		var a := minf(1.0, (NOTE_SEC - float(q.t)) / 0.5)
		var k := minf(1.0, float(q.t) / 0.18)
		var tw := Game.font_bold.get_string_size(q.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 21).x
		var x := S.x - 26.0 - tw - 24.0 + (1.0 - k) * 60.0
		canvas.draw_rect(Rect2(x, y, tw + 24.0, 34), Color(0.937, 0.902, 0.824, 0.86 * a))
		canvas.draw_rect(Rect2(x, y, 5, 34), Color(Game.HAN if q.red else Game.INK, a))
		_t(Vector2(x + 14, y + 25), q.text, 21, Color(Game.HAN if q.red else Game.INK, a), Game.font_bold)
		y += 40.0


## 전장 지도 위의 부대: 병종 글자 칸(붉은 우리, 먹빛 적)
func _radar_units(put: Callable, _c: Vector2) -> void:
	var a = battle.war.army
	if Battlefield.bed_on:
		# 가로지르는 강
		var wet: bool = Battlefield.torrent
		for i in 16:
			var x0 := -60.0 + i * 7.5
			var p0: Vector2 = put.call(Vector2(x0, Battlefield.bed_z(x0)), 3.0)
			var p1: Vector2 = put.call(Vector2(x0 + 7.5, Battlefield.bed_z(x0 + 7.5)), 3.0)
			if p0.distance_to(p1) > 2.0:
				canvas.draw_line(p0, p1, Color("#23435c", 0.75 if wet else 0.38), 13.0 if wet else 10.0)
	if Battlefield.reeds_on:
		for i in 17:
			for k in 3:
				var g := Vector2(-51.0 + i * 6.4, Battlefield.REED_C + (k - 1) * 7.0)
				var q: Vector2 = put.call(g, 3.0)
				if q.distance_to(_c) < RADAR_R - 4.0 and Battlefield.in_reeds(g):
					var fl: int = Battlefield.fire.hot(g) if Battlefield.fire != null else 0
					canvas.draw_circle(q, 7.0, Color("#d9541e", 0.85) if fl == 1 else Color("#8a6a2c", 0.30))
	if a.hill != Vector2.INF:
		var hp: Vector2 = put.call(a.hill, 8.0)
		canvas.draw_arc(hp, 13.0, 0.0, TAU, 24, Game.GOLD if a.hill_owner < 0 else [Game.ours, Game.INK][a.hill_owner], 3.0, true)
	for u in a.units:
		if u.broken:
			continue
		var p: Vector2 = put.call(u.pos, 13.0)
		var col: Color = Game.ours if u.team == 0 else Game.INK
		canvas.draw_rect(Rect2(p - Vector2(10, 10), Vector2(20, 20)), Color(col, 0.92))
		canvas.draw_string(Game.font_title, p + Vector2(-8, 6), View.GLYPH[u.kind], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Game.over(col))
		if u.open > 0.0:
			canvas.draw_rect(Rect2(p - Vector2(12, 12), Vector2(24, 24)), Color("#e07a1c"), false, 2.5)


## 아래 줄의 높이 · 글씨 크기 · 종이의 짙기(가운데 병사들의 다리를 덜 가리게 낮고 옅게)
const ORDER_H := 29.0
const ORDER_PX := 18
const ORDER_A := 0.76


## 아래 줄: 명령 단추들(누를 키와 이름)
func _draw_orders(S: Vector2) -> void:
	var w = battle.war
	var vcd: float = battle.han_volley_cd
	var items := [["cmd_view", "지휘", true], ["cmd_charge", "돌격", true], ["cmd_hold", "지켜라", true], ["cmd_follow", "따르라", true],
		["cmd_volley", "쇠뇌" if vcd <= 0.0 else "쇠뇌 %d" % ceili(vcd), vcd <= 0.0 and w.has_bows()],
		["stratagem", w.grand.label() if w.grand.takes_key() else (String(w.PLOTS[w.plot].name) if not w.plot_used else "비책 씀"), w.plot_ready()]]
	if w.siege != null and w.siege.mine and w.siege.opened == "":
		items = [items[0]] + w.siege.keys() + [items[-1]]
	var x := 24.0 + 470.0 + FACE_PX + 6.0 + 16.0
	for it in items:
		var key := Game.button_name(it[0])
		var ks := Game.font_bold.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1.0, ORDER_PX).x + 12.0
		var ls := Game.font_bold.get_string_size(it[1], HORIZONTAL_ALIGNMENT_LEFT, -1.0, ORDER_PX + 1).x + 13.0
		var hot: bool = it[0] == "stratagem" and it[2]
		var a := 0.95 if it[2] else 0.58
		var y := S.y - ORDER_H - 14.0
		canvas.draw_rect(Rect2(x + ks, y, ls, ORDER_H), Color(0.937, 0.902, 0.824, ORDER_A * a))
		canvas.draw_rect(Rect2(x, y, ks, ORDER_H), Color(Game.HAN if hot or it[0] == "cmd_view" else Game.INK, a * 0.88))
		_t(Vector2(x + 6, y + ORDER_H - 8.0), key, ORDER_PX, Color(Game.PAPER, a), Game.font_bold)
		_t(Vector2(x + ks + 7, y + ORDER_H - 8.0), it[1], ORDER_PX + 1, Color(Game.INK, a), Game.font_bold)
		canvas.draw_rect(Rect2(x, y, ks + ls, ORDER_H), Color(Game.INK, a * 0.70), false, 1.5)
		x += ks + ls + 6.0
	# 처음 얼마 동안만: 손에 익힐 조작
	if (battle.phase_t < 26.0 or battle.hint != "") and not faces.sub.visible:
		var s: String = battle.hint if battle.hint != "" else ("%s 베기 · %s 세게 · %s 박차 · %s 막기 · 기세가 차면 %s" if battle.hero.riding() else "%s 베기 · %s 세게 · %s 구르기 · %s 막기 · 기세가 차면 %s") % [Game.button_name("light"), Game.button_name("heavy"), Game.button_name("dodge"), Game.button_name("guard"), Game.button_name("ultimate")]
		var tw := Game.font_bold.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1.0, ORDER_PX).x
		var hx := 24.0 + 470.0 + FACE_PX + 6.0 + 16.0
		var hy := S.y - ORDER_H - 14.0 - 27.0
		canvas.draw_rect(Rect2(hx, hy, tw + 14.0, 23.0), Color(0.937, 0.902, 0.824, ORDER_A * 0.80))
		_t(Vector2(hx + 7.0, hy + 17.5), s, ORDER_PX, Game.INK, Game.font_bold)


func _draw_armies(S: Vector2) -> void:
	var c = battle.crowd
	var x := 24.0
	var y := 20.0
	_panel(Rect2(x, y, 360, 112))
	_t(Vector2(x + 18, y + 40), battle.our_seal, 34, Game.on_paper(Game.ours), Game.font_title)
	_t(Vector2(x + 64, y + 36), "%s군 %d" % [battle.our_name, c.alive_count(0)], 24, Game.INK, Game.font_bold)
	_bar(Rect2(x + 190, y + 18, 150, 16), c.army_morale(0) / 100.0, Game.ours)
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
	_t(Vector2(x + 18, y + 42), String(h.info.hanja), 36, Game.on_paper(Game.ours), Game.font_title)
	_t(Vector2(x + 110, y + 38), "%s · 대장" % battle.hero_name, 24, Game.INK, Game.font_bold)
	_t(Vector2(x + 252, y + 38), "%d / %d" % [ceili(h.hp), int(h.max_hp)], 22, Game.INK, Game.font_bold, HORIZONTAL_ALIGNMENT_RIGHT, 200.0)
	_bar(Rect2(x + 18, y + 54, 434, 20), h.hp / h.max_hp, Game.ours)
	var full: bool = h.momentum >= 100.0
	var gc := Game.GOLD if not full else Color(0.85, 0.7, 0.2).lerp(Game.HAN, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012))
	_bar(Rect2(x + 18, y + 84, 434, 14), h.momentum / 100.0, gc)
	var n: int = battle.allies.size()
	var ay := (_ally_rect(0, n).position.y if n > 0 else y) - 44.0          # 동료 카드 위에 띠를 쌓는다
	if battle.war != null and battle.war.alone > 0.45 and battle.phase == "hold":
		var ak: float = clampf((battle.war.alone - 0.45) * 3.0, 0.0, 1.0)
		var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.009)
		canvas.draw_rect(Rect2(24.0, ay, 366, 36), Color(Game.HAN, 0.92 * ak * pulse))
		_t(Vector2(24.0, ay + 26.0), "홀로 적진에 있다 — 더 아프다", 21, Color(Game.PAPER, ak), Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, 366.0)
		ay -= 42.0
	if full and n > 0 and battle.phase in ["hold", "signal_ready", "chase"] and battle.duo_cue().is_empty():
		# 기세와 동료의 기운이 함께 찼다: 잇달아 누르면 협공(부르고 나면 영웅 머리 위의 도장이 이어받는다)
		for k in n:
			if battle.ally_ready(k):
				var db := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
				canvas.draw_rect(Rect2(24.0, ay, 366, 36), Color("#5b1712").lerp(Color("#a3201a"), db))
				canvas.draw_rect(Rect2(24.0, ay, 366, 36).grow(-3.0), Color(Game.PAPER, 0.55), false, 1.5)
				_t(Vector2(24.0, ay + 26.0), "협공할 때 — %s 다음 %s" % [Game.button_name("ally_%d" % (k + 1)), Game.button_name("ultimate")], 21, Game.PAPER, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, 366.0)
				ay -= 42.0
				break
	if battle.war != null and battle.phase == "hold":
		# 타고난 것(만인적 · 득인 · 검무): 찬 만큼 물드는 띠
		var g: Dictionary = battle.war.gift.bar()
		if not g.is_empty():
			var fk: float = g.k
			var gc1 := Color("#a3201a").lerp(Color("#e0451c"), 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.011)) if g.hot else Color("#8a5a1c")
			canvas.draw_rect(Rect2(24.0, ay, 366, 36), Color(0.937, 0.902, 0.824, 0.9))
			canvas.draw_rect(Rect2(24.0, ay, 366.0 * fk, 36), gc1)
			# 띠가 반쯤 찼을 때도 읽히게: 먹 글자에 종이빛 테두리
			_on_paper = true
			_t(Vector2(24.0, ay + 26.0), g.text, 20, Game.INK, Game.font_bold, HORIZONTAL_ALIGNMENT_CENTER, 366.0, 9)
			_on_paper = false
	# 투지: 맞고 에워싸일수록 찬다. 다 차면 떨쳐 내기
	var gx := x + 312.0
	_t(Vector2(gx, y + 118), "투지", 18, Game.HAN if h.grit >= 1.0 else Game.INK3, Game.font_bold)
	_bar(Rect2(gx + 42.0, y + 106.0, 98.0, 11.0), h.grit, Color("#a3391f") if h.grit < 1.0 else Color("#a3391f").lerp(Color("#e8632c"), 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.01)))
	_t(Vector2(x + 18, y + 118), "기세" + ("  · 대기술 「%s」 %s" % [h.info.ult, Game.button_name("ultimate")] if full else ""), 18, Game.INK if full else Game.INK3, Game.font_bold)


func _draw_kills(S: Vector2) -> void:
	var h = battle.hero
	var x := S.x - 270.0
	var y := S.y - 170.0
	var sc := 1.0 + kill_flash * 0.15
	_panel(Rect2(x + 26, y + 6, 226, 126))
	_t(Vector2(x + 42, y + 42), "처치", 24, Game.INK2, Game.font_bold)
	_on_paper = true
	_brush(Vector2(x - 40, y + 112), str(h.kills), int(82 * sc), Game.HAN if kill_flash > 0.5 else Game.INK, HORIZONTAL_ALIGNMENT_RIGHT, 276.0, 10)
	_on_paper = false
	# 이어 베기: 열 명부터. 밑줄이 줄어드는 동안 또 베면 이어진다
	if battle.streak >= 10:
		var big := int(44 + streak_flash * 26)
		_brush(Vector2(x - 160, y - 24), "%d 연속" % battle.streak, big, Game.HAN, HORIZONTAL_ALIGNMENT_RIGHT, 400.0, 12)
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
	if o.unbeaten:
		# 쓰러뜨릴 수 없는 적장: 체력 대신 얼마나 지치게 했는지(다 차면 비틀거린다)
		_t(Vector2(x, y + (38.0 if fw > 0.0 else 32.0)), o.bar_text, 21, Game.HAN, Game.font_bold, HORIZONTAL_ALIGNMENT_RIGHT, w - 18.0)
		_bar(Rect2(x + fw + 18, y + (52.0 if fw > 0.0 else 42.0), w - fw - 36, 15), o.weary, Color("#b07a2c"))
	else:
		_bar(Rect2(x + fw + 18, y + (52.0 if fw > 0.0 else 42.0), w - fw - 36, 15), o.hp / o.max_hp, Color(0.55, 0.13, 0.1))


func _draw_hints(S: Vector2) -> void:
	if battle.war != null and battle.phase == "hold":
		_draw_orders(S)
		return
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
