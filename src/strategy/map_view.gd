## 천하 지도 그림: 종이 위에 먹으로 그린 두루마리 지도. 땅(세력 색 번짐) · 산 · 강 · 길 · 성.
## 좌표는 시나리오의 pos(0~1)를 이 컨트롤 크기에 맞춰 펼친다. 성을 누르면 province_clicked.
extends Control

signal province_clicked(pid: String)

var w: World
var selected := ""
## 지금 고를 수 있는 땅(출병 대상 등): 깜빡이는 테두리
var targets: Array = []
var hover := ""
var _terr_tex: ImageTexture
var _terr_key := ""
var _paper_tex: ImageTexture
var _mountains: Array = []
var _t := 0.0

const NODE_R := 26.0
## 강(정규 좌표): 위수·황하·한수·장강
const RIVERS := [
	[[0.04, 0.47], [0.13, 0.45], [0.21, 0.44], [0.30, 0.46], [0.37, 0.48], [0.44, 0.45], [0.52, 0.43], [0.60, 0.45], [0.63, 0.46]],
	[[0.60, 0.00], [0.61, 0.10], [0.60, 0.20], [0.62, 0.30], [0.62, 0.40], [0.63, 0.46], [0.70, 0.45], [0.80, 0.43], [0.90, 0.40], [1.00, 0.38]],
	[[0.08, 0.66], [0.16, 0.68], [0.25, 0.73], [0.34, 0.74], [0.44, 0.77], [0.55, 0.80], [0.66, 0.86]],
	[[0.04, 0.84], [0.11, 0.91], [0.20, 0.95], [0.31, 0.95], [0.42, 0.97], [0.55, 0.98], [0.70, 1.00]],
]
## 지역 이름(옅은 큰 글씨)
const REGIONS := [["關中", 0.40, 0.31], ["漢中", 0.31, 0.64], ["巴蜀", 0.19, 0.80], ["河南", 0.80, 0.62], ["西魏", 0.79, 0.15], ["楚", 0.93, 0.70]]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(func() -> void:
		_terr_key = ""
		_build_mountains()
		queue_redraw())
	_paper_tex = _make_paper()
	_build_mountains()


func _process(delta: float) -> void:
	_t += delta
	if not targets.is_empty() or selected != "":
		queue_redraw()


func to_px(pos) -> Vector2:
	return Vector2(float(pos[0]) * size.x, float(pos[1]) * size.y)


func prov_px(pid: String) -> Vector2:
	return to_px(w.provs[pid].pos)


func _gui_input(event: InputEvent) -> void:
	if w == null:
		return
	if event is InputEventMouseMotion:
		var h := _pick(event.position)
		if h != hover:
			hover = h
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var p := _pick(event.position)
		if p != "":
			Game.sfx("ui_ok", -6.0)
			province_clicked.emit(p)


func _pick(pos: Vector2) -> String:
	var best := ""
	var bd := NODE_R * 1.9
	for pid in w.provs:
		var d := pos.distance_to(prov_px(pid))
		if d < bd:
			bd = d
			best = pid
	return best


# ---------- 미리 만들어 두는 그림 ----------
func _make_paper() -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = 7
	n.frequency = 0.02
	n.fractal_octaves = 4
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	for y in 256:
		for x in 256:
			var v := n.get_noise_2d(x, y)
			var fib := n.get_noise_2d(x * 6.0, y * 0.4) * 0.5
			var a := clampf(0.10 + v * 0.18 + fib * 0.10, 0.0, 0.35)
			img.set_pixel(x, y, Color(0.45, 0.36, 0.22, a))
	return ImageTexture.create_from_image(img)


## 산: 진령 산맥(관중과 한중 사이), 한중 남쪽 대파산, 북쪽 고원
func _build_mountains() -> void:
	_mountains.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var bands := [[0.03, 0.62, 0.505, 0.62, 60], [0.04, 0.42, 0.76, 0.84, 26], [0.36, 0.62, 0.04, 0.26, 20], [0.0, 0.12, 0.22, 0.62, 14], [0.62, 0.74, 0.52, 0.64, 10]]
	for b in bands:
		for i in int(b[4]):
			var p := Vector2(rng.randf_range(b[0], b[1]), rng.randf_range(b[2], b[3]))
			var s := rng.randf_range(0.7, 1.3)
			var r := rng.randf()
			if _clear_of_marks(p):
				_mountains.append([p, s, r])
	_mountains.sort_custom(func(a, b): return a[0].y < b[0].y)


## 산이 성·이름·길을 가리지 않게(화면 비율을 따져 픽셀 거리로 본다)
func _clear_of_marks(p: Vector2) -> bool:
	if w == null:
		return true
	var asp := Vector2(maxf(size.x, 1.0), maxf(size.y, 1.0))
	var pp := p * asp
	for pid in w.provs:
		var q: Array = w.provs[pid].pos
		var c := Vector2(q[0], q[1]) * asp
		# 성과 그 위 이름, 아래 병사 수
		if absf(pp.x - c.x) < 80.0 and pp.y > c.y - 60.0 and pp.y < c.y + 120.0:
			return false
	for r in w.roads:
		var a: Array = w.provs[r.a].pos
		var b: Array = w.provs[r.b].pos
		var pa := Vector2(a[0], a[1]) * asp
		var pb := Vector2(b[0], b[1]) * asp
		var t := clampf((pp - pa).dot(pb - pa) / maxf(1.0, (pb - pa).length_squared()), 0.0, 1.0)
		# 산 그림은 점 위로 솟으니 길 위아래를 함께 비운다
		var d := pp - (pa + (pb - pa) * t)
		if absf(d.x) < 34.0 and d.y > -6.0 and d.y < 58.0:
			return false
	return true


## 세력 땅 번짐: 성마다 가장 가까운 곳을 그 주인 색으로, 흐리게
func _territory() -> void:
	var key := ""
	for pid in w.provs:
		key += w.provs[pid].owner
	if key == _terr_key and _terr_tex != null:
		return
	_terr_key = key
	var W := 192
	var H := 108
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var pts := []
	for pid in w.provs:
		var p: Dictionary = w.provs[pid]
		pts.append([Vector2(p.pos[0] * W, p.pos[1] * H), Color(w.factions[p.owner].color)])
	for y in H:
		for x in W:
			var best := 1e9
			var second := 1e9
			var col := Color(0, 0, 0, 0)
			var col2 := col
			for pt in pts:
				var d: float = Vector2(x, y).distance_squared_to(pt[0])
				if d < best:
					second = best
					col2 = col
					best = d
					col = pt[1]
				elif d < second:
					second = d
					col2 = pt[1]
			var far := clampf(1.0 - sqrt(best) / 38.0, 0.0, 1.0)
			var edge: float = sqrt(second) - sqrt(best)
			var a := 0.34 * far
			if edge < 1.2 and col != col2:
				a = 0.55 * far
				col = col.darkened(0.35)
			img.set_pixel(x, y, Color(col, a))
	_terr_tex = ImageTexture.create_from_image(img)


# ---------- 그리기 ----------
func _draw() -> void:
	if w == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Game.PAPER)
	var tile := 256.0
	for ty in int(ceil(size.y / tile)):
		for tx in int(ceil(size.x / tile)):
			draw_texture(_paper_tex, Vector2(tx * tile, ty * tile))
	_territory()
	draw_texture_rect(_terr_tex, Rect2(Vector2.ZERO, size), false)
	for r in REGIONS:
		var f: Font = Game.font_title
		var s := 120
		var ts := f.get_string_size(r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, s)
		draw_string(f, to_px([r[1], r[2]]) - Vector2(ts.x / 2, -s * 0.35), r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(Game.INK, 0.07))
	_draw_rivers()
	for m in _mountains:
		_draw_mountain(to_px([m[0].x, m[0].y]), m[1], m[2])
	_draw_roads()
	for pid in w.provs:
		_draw_node(pid)
	_draw_chu_army()


func _draw_rivers() -> void:
	var col := Color(0.24, 0.32, 0.36, 0.55)
	for r in RIVERS:
		var pts := PackedVector2Array()
		for i in r.size() - 1:
			var a := to_px(r[i])
			var b := to_px(r[i + 1])
			for k in 6:
				var t := k / 6.0
				var p := a.lerp(b, t)
				var nrm := (b - a).orthogonal().normalized()
				pts.append(p + nrm * sin((i + t) * 2.3) * 5.0)
		pts.append(to_px(r[-1]))
		draw_polyline(pts, Color(col, 0.18), 13.0, true)
		draw_polyline(pts, col, 4.0, true)


func _draw_mountain(p: Vector2, s: float, r: float) -> void:
	var h := 46.0 * s
	var wd := 64.0 * s
	var peak := p + Vector2(wd * (r - 0.5) * 0.3, -h)
	var poly := PackedVector2Array([p + Vector2(-wd / 2, 0), p + Vector2(-wd * 0.18, -h * 0.55), peak, p + Vector2(wd * 0.22, -h * 0.6), p + Vector2(wd / 2, 0)])
	var cols := PackedColorArray([Color(Game.INK, 0.0), Color(Game.INK, 0.16), Color(Game.INK, 0.42), Color(Game.INK, 0.18), Color(Game.INK, 0.0)])
	draw_polygon(poly, cols)
	draw_polyline(PackedVector2Array([p + Vector2(-wd / 2, 0), p + Vector2(-wd * 0.18, -h * 0.55), peak, p + Vector2(wd * 0.22, -h * 0.6), p + Vector2(wd / 2, 0)]), Color(Game.INK, 0.6), 2.2, true)
	draw_line(peak, peak + Vector2(wd * 0.05, h * 0.5), Color(Game.INK, 0.35), 1.6, true)


func _draw_roads() -> void:
	for r in w.roads:
		var a := prov_px(r.a)
		var b := prov_px(r.b)
		var dir := (b - a).normalized()
		a += dir * NODE_R
		b -= dir * NODE_R
		var col := Color(Game.INK2, 0.85)
		match r.kind:
			"plank":
				var n := (b - a).orthogonal().normalized() * 4.0
				var c := Color(0.45, 0.30, 0.18, 0.9) if r.state == "open" else Color(Game.HAN, 0.55)
				draw_line(a + n, b + n, c, 2.0, true)
				draw_line(a - n, b - n, c, 2.0, true)
				var L := a.distance_to(b)
				for k in int(L / 10.0):
					var p := a + dir * (k * 10.0 + 5.0)
					draw_line(p + n * 1.5, p - n * 1.5, c, 2.0, true)
				if r.state != "open":
					var m := (a + b) / 2
					draw_line(m + Vector2(-12, -12), m + Vector2(12, 12), Game.HAN, 5.0, true)
					draw_line(m + Vector2(-12, 12), m + Vector2(12, -12), Game.HAN, 5.0, true)
					_text(m + Vector2(16, -10), "잔도 끊김", 20, Game.HAN)
				else:
					_text((a + b) / 2 + Vector2(12, -8), "잔도", 20, Color(0.45, 0.30, 0.18))
			"old":
				_dashes(a, b, col, 3.0, 4.0, 9.0)
				_text((a + b) / 2 + Vector2(-56, 0), "옛길", 20, Game.INK3)
			"mountain":
				_dashes(a, b, col, 3.0, 14.0, 8.0)
			"long":
				_dashes(a, b, Color(Game.INK3, 0.7), 2.5, 20.0, 12.0)
			"ford", "river":
				draw_line(a, b, col, 3.0, true)
				_text((a + b) / 2 + Vector2(8, -6), "나루" if r.kind == "ford" else "물길", 18, Game.INK3)
			"pass":
				draw_line(a, b, col, 3.5, true)
				var m := (a + b) / 2
				draw_rect(Rect2(m - Vector2(10, 7), Vector2(20, 14)), Game.INK2)
				_text(m + Vector2(14, -8), "함곡관", 20, Game.INK2)
			_:
				draw_line(a, b, col, 3.5, true)


func _dashes(a: Vector2, b: Vector2, col: Color, wd: float, on: float, off: float) -> void:
	var L := a.distance_to(b)
	var d := (b - a).normalized()
	var t := 0.0
	while t < L:
		draw_line(a + d * t, a + d * minf(t + on, L), col, wd, true)
		t += on + off


func _text(p: Vector2, s: String, sz: int, col: Color, f: Font = null, outline := true) -> void:
	if f == null:
		f = Game.font_bold
	if outline:
		draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 6, Color(Game.PAPER, 0.85))
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func _ctext(p: Vector2, s: String, sz: int, col: Color, f: Font = null) -> void:
	if f == null:
		f = Game.font_bold
	var ts := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz)
	_text(p - Vector2(ts.x / 2, 0), s, sz, col, f)


func _draw_node(pid: String) -> void:
	var p: Dictionary = w.provs[pid]
	var c := prov_px(pid)
	var fc := Color(w.factions[p.owner].color)
	var mine: bool = p.owner == w.player
	if pid in targets:
		var pulse := 0.5 + 0.5 * sin(_t * 6.0)
		draw_arc(c, NODE_R + 10 + pulse * 4, 0, TAU, 40, Color(Game.GOLD, 0.9), 4.0, true)
	if pid == selected:
		draw_arc(c, NODE_R + 7, 0, TAU, 40, Game.HAN, 5.0, true)
	elif pid == hover:
		draw_arc(c, NODE_R + 6, 0, TAU, 40, Color(Game.INK, 0.5), 3.0, true)
	# 성: 네모난 인장 모양(도읍은 두 겹)
	var r := NODE_R
	draw_rect(Rect2(c - Vector2(r, r), Vector2(r, r) * 2), Color(Game.PAPER, 0.95))
	draw_rect(Rect2(c - Vector2(r, r) * 0.82, Vector2(r, r) * 1.64), fc)
	draw_rect(Rect2(c - Vector2(r, r), Vector2(r, r) * 2), Game.INK, false, 3.0)
	if p.capital:
		draw_rect(Rect2(c - Vector2(r + 6, r + 6), Vector2(r + 6, r + 6) * 2), Game.INK, false, 2.0)
	var seal: String = w.factions[p.owner].seal
	var f: Font = Game.font_title
	var ts := f.get_string_size(seal, HORIZONTAL_ALIGNMENT_LEFT, -1, 30)
	var light := fc.get_luminance() < 0.45
	draw_string(f, c + Vector2(-ts.x / 2, 11), seal, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Game.PAPER if light else Game.INK)
	# 이름과 병사
	_ctext(c + Vector2(0, -r - 20), p.name, 34, Game.INK, Game.font_bold)
	var t := int(p.troops)
	var tt := ("%.1f만" % (t / 10000.0)) if t >= 10000 else Rules.fmt(t)
	_ctext(c + Vector2(0, r + 30), "병 " + tt, 24, Game.HAN if mine else Game.INK2)
	if p.offmap:
		_ctext(c + Vector2(0, r + 56), "(멀리)", 20, Game.INK3)


func _draw_chu_army() -> void:
	if w.chu_army.is_empty():
		return
	var at: String = w.chu_army.at
	var c := prov_px(at) + Vector2(44, -44)
	var pulse := 0.5 + 0.5 * sin(_t * 4.0)
	draw_circle(c, 30 + pulse * 3, Color(Game.INK, 0.9))
	var f: Font = Game.font_title
	var ts := f.get_string_size("楚", HORIZONTAL_ALIGNMENT_LEFT, -1, 36)
	draw_string(f, c + Vector2(-ts.x / 2, 13), "楚", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Game.PAPER)
	_ctext(c + Vector2(0, 56), "항우 %.1f만" % (int(w.chu_army.troops) / 10000.0), 22, Game.INK)
