## 천하 지도 그림: 종이 위에 먹으로 그린 두루마리 지도. 땅(세력 색 번짐) · 산 · 강 · 길 · 성 · 시설 칸.
## 달이 바뀌면 땅마다 쪽지(note)에 들어온 돈·곡식·병사가 뜨고, 시설이 다 지어지면 새 칸에 도장이 찍힌다(stamp).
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
## 달이 바뀐 뒤 땅마다 뜨는 쪽지: [{pid, lines:[[글, 색]], t0, pos(왼쪽 위), size}]
var _notes: Array = []
## 완공 도장: [{pid, glyph, idx(칸 번호), t0}]
var _stamps: Array = []
var _note_box := StyleBoxFlat.new()

const NODE_R := 26.0
## 땅 아래 시설 칸 한 칸의 크기
const CELL := 21.0
const NOTE_LIFE := 3.0
const NOTE_FONT := 25
const NOTE_LINE := 31.0
const STAMP_LIFE := 2.6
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
	if not _notes.is_empty():
		_notes = _notes.filter(func(n): return _t - float(n.t0) < NOTE_LIFE)
	if not _stamps.is_empty():
		_stamps = _stamps.filter(func(s): return _t - float(s.t0) < STAMP_LIFE)
	if not targets.is_empty() or selected != "" or not _notes.is_empty() or not _stamps.is_empty():
		queue_redraw()


## 땅 곁에 쪽지 한 장을 띄운다(달이 바뀔 때: 돈·곡식·병사·완공). lines = [[글, 색], ...]
## 놓을 자리는 위·오른쪽·왼쪽·아래 가운데 다른 땅 이름·병사·시설 칸과 덜 겹치는 곳.
func note(pid: String, lines: Array, delay: float = 0.0) -> void:
	if w == null or not w.provs.has(pid) or lines.is_empty():
		return
	var f: Font = Game.font_bold
	var bw := 0.0
	for ln in lines:
		bw = maxf(bw, f.get_string_size(String(ln[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, NOTE_FONT).x)
	var sz := Vector2(bw + 24.0, lines.size() * NOTE_LINE + 12.0)
	_notes.append({"pid": pid, "lines": lines, "t0": _t + delay, "pos": _note_place(pid, sz), "size": sz})
	queue_redraw()


## 다 지은 시설 칸(idx번째)에 도장을 찍는다
func stamp(pid: String, glyph: String, idx: int, delay: float = 0.0) -> void:
	if w == null or not w.provs.has(pid):
		return
	_stamps.append({"pid": pid, "glyph": glyph, "idx": idx, "t0": _t + delay})
	queue_redraw()


## 떠 있는 쪽지와 도장을 모두 치운다(시험 사진용)
func clear_fx() -> void:
	_notes.clear()
	_stamps.clear()
	queue_redraw()


## 땅 하나가 지도에서 차지하는 자리(이름·인장·병사·시설 칸)
func _footprint(pid: String) -> Rect2:
	var c := prov_px(pid)
	var p: Dictionary = w.provs[pid]
	var n := maxi(int(p.slots), 4)
	var half := maxf(62.0, (n * (CELL + 2.0)) / 2.0 + 6.0)
	return Rect2(Vector2(c.x - half, c.y - NODE_R - 58.0), Vector2(half * 2.0, NODE_R * 2.0 + 58.0 + 40.0 + CELL + 6.0))


func _note_place(pid: String, sz: Vector2) -> Vector2:
	var c := prov_px(pid)
	var cands := [
		Vector2(c.x - sz.x / 2.0, c.y - NODE_R - 64.0 - sz.y),          # 위
		Vector2(c.x + NODE_R + 64.0, c.y - sz.y / 2.0),                  # 오른쪽
		Vector2(c.x - NODE_R - 64.0 - sz.x, c.y - sz.y / 2.0),           # 왼쪽
		Vector2(c.x + NODE_R + 30.0, c.y - NODE_R - 50.0 - sz.y),        # 오른쪽 위
		Vector2(c.x - NODE_R - 30.0 - sz.x, c.y - NODE_R - 50.0 - sz.y), # 왼쪽 위
		Vector2(c.x - sz.x / 2.0, c.y + NODE_R + 40.0 + CELL + 12.0),    # 아래
	]
	var bounds := Rect2(Vector2(8, 8), size - Vector2(16, 16))
	var best := Vector2.ZERO
	var best_cost := INF
	for i in cands.size():
		var r := Rect2(cands[i], sz)
		var cost := float(i) * 40.0
		var inside := r.intersection(bounds)
		cost += (r.get_area() - (inside.get_area() if r.intersects(bounds) else 0.0)) * 4.0
		for q in w.provs:
			if w.provs[q].offmap and q != pid:
				continue
			var fp := _footprint(q)
			if r.intersects(fp):
				cost += r.intersection(fp).get_area() * (3.0 if q == pid else 1.0)
		for nt in _notes:
			var r2 := Rect2(nt.pos, nt.size)
			if r.intersects(r2):
				cost += r.intersection(r2).get_area() * 2.0
		if cost < best_cost:
			best_cost = cost
			best = cands[i]
	return best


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
		if absf(pp.x - c.x) < 90.0 and pp.y > c.y - 60.0 and pp.y < c.y + 140.0:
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
	_draw_stamps()
	_draw_notes()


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
					_text(m + Vector2(16, -10), "잔도 끊김", 23, Game.HAN)
				else:
					_text((a + b) / 2 + Vector2(12, -8), "잔도", 23, Color(0.45, 0.30, 0.18))
			"old":
				_dashes(a, b, col, 3.0, 4.0, 9.0)
				_text((a + b) / 2 + Vector2(-56, 0), "옛길", 23, Game.INK3)
			"mountain":
				_dashes(a, b, col, 3.0, 14.0, 8.0)
			"long":
				_dashes(a, b, Color(Game.INK3, 0.7), 2.5, 20.0, 12.0)
			"ford", "river":
				draw_line(a, b, col, 3.0, true)
				_text((a + b) / 2 + Vector2(8, -6), "나루" if r.kind == "ford" else "물길", 22, Game.INK3)
			"pass":
				draw_line(a, b, col, 3.5, true)
				var m := (a + b) / 2
				draw_rect(Rect2(m - Vector2(10, 7), Vector2(20, 14)), Game.INK2)
				_text(m + Vector2(14, -8), "함곡관", 23, Game.INK2)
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
	# 성벽 시설이 있으면 인장 위에 성가퀴
	if Rules.count(p, "wall") > 0:
		var top := c.y - r - (6.0 if p.capital else 0.0)
		for k in 5:
			var x := c.x - r + 2.0 + k * (2.0 * r - 4.0) / 4.0
			draw_rect(Rect2(Vector2(x - 4.0, top - 8.0), Vector2(8.0, 8.0)), Game.INK)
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
	else:
		_draw_facilities(pid, c, c.y + r + 38.0)


## 땅 아래 시설 칸: 지은 것은 먹 바탕에 한자, 짓는 중은 붉은 테두리 工, 빈 칸은 점선 테두리(우리 땅만)
## 남의 땅은 지은 것만, 고르거나 가리킬 때만 보인다.
func _draw_facilities(pid: String, c: Vector2, y0: float) -> void:
	var p: Dictionary = w.provs[pid]
	var mine: bool = p.owner == w.player
	if not mine and pid != selected and pid != hover:
		return
	var builds: Array = p.builds
	var building: bool = not p.project.is_empty() and p.project.kind != "expand"
	var n: int = int(p.slots) if mine else builds.size()
	if n <= 0:
		return
	var gap := 2.0
	var x0 := c.x - (n * CELL + (n - 1) * gap) / 2.0
	var facs: Dictionary = w.scen.get("facilities", {})
	var f: Font = Game.font_title
	for i in n:
		var r := Rect2(Vector2(x0 + i * (CELL + gap), y0), Vector2(CELL, CELL))
		var glyph := ""
		var gcol := Game.PAPER
		if i < builds.size():
			draw_rect(r, Color(Game.INK, 0.9) if mine else Color(Game.INK2, 0.75))
			glyph = facs.get(builds[i], {}).get("seal", "?")
		elif i == builds.size() and building:
			draw_rect(r, Color(Game.PAPER, 0.95))
			draw_rect(r, Game.HAN, false, 2.0)
			glyph = "工"
			gcol = Game.HAN
		else:
			draw_rect(r, Color(Game.PAPER, 0.6))
			_dashed_rect(r, Color(Game.INK, 0.55))
		if glyph != "":
			var ts := f.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 17)
			draw_string(f, Vector2(r.position.x + (CELL - ts.x) / 2.0, r.position.y + CELL - 4.0), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, gcol)
	# 땅을 넓히는 중이면 칸 줄 오른쪽 끝에 '拓'
	if mine and not p.project.is_empty() and p.project.kind == "expand":
		var r2 := Rect2(Vector2(x0 + n * (CELL + gap) + 2.0, y0), Vector2(CELL, CELL))
		draw_rect(r2, Color(Game.PAPER, 0.95))
		draw_rect(r2, Game.HAN, false, 2.0)
		var ts2 := f.get_string_size("拓", HORIZONTAL_ALIGNMENT_LEFT, -1, 17)
		draw_string(f, Vector2(r2.position.x + (CELL - ts2.x) / 2.0, r2.position.y + CELL - 4.0), "拓", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Game.HAN)


func _dashed_rect(r: Rect2, col: Color) -> void:
	var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
	for i in 4:
		_dashes(pts[i], pts[i + 1], col, 1.5, 4.0, 3.0)


## 쪽지: 살짝 떠오르며 나타났다가 흐려진다. 종이 바탕이라 겹쳐도 글이 섞이지 않는다.
func _draw_notes() -> void:
	var f: Font = Game.font_bold
	for nt in _notes:
		var age: float = _t - float(nt.t0)
		if age < 0.0 or not w.provs.has(nt.pid):
			continue
		var a := clampf(age / 0.2, 0.0, 1.0) * clampf((NOTE_LIFE - age) / 0.6, 0.0, 1.0)
		var rise := 14.0 * (1.0 - pow(1.0 - clampf(age / 0.5, 0.0, 1.0), 2.0))
		var r := Rect2(Vector2(nt.pos) + Vector2(0, 10.0 - rise), nt.size)
		# 땅에서 쪽지로 가는 가는 먹줄
		var c := prov_px(nt.pid)
		var tip := Vector2(clampf(c.x, r.position.x + 10.0, r.end.x - 10.0), clampf(c.y, r.position.y + 6.0, r.end.y - 6.0))
		draw_line(c, tip, Color(Game.INK, 0.35 * a), 2.0, true)
		_note_box.bg_color = Color(Game.PAPER, 0.94 * a)
		_note_box.border_color = Color(Game.INK, 0.75 * a)
		_note_box.set_border_width_all(2)
		_note_box.set_corner_radius_all(6)
		_note_box.shadow_color = Color(0, 0, 0, 0.18 * a)
		_note_box.shadow_size = 6
		draw_style_box(_note_box, r)
		var y := r.position.y + 6.0 + NOTE_LINE - 8.0
		for ln in nt.lines:
			var col: Color = ln[1]
			draw_string(f, Vector2(r.position.x + 12.0, y), String(ln[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, NOTE_FONT, Color(col, a))
			y += NOTE_LINE


## 시설 칸 idx의 자리(_draw_facilities와 같은 배치)
func _cell_rect(pid: String, idx: int) -> Rect2:
	var p: Dictionary = w.provs[pid]
	var c := prov_px(pid)
	var n: int = int(p.slots) if p.owner == w.player else (p.builds as Array).size()
	var gap := 2.0
	var x0 := c.x - (n * CELL + (n - 1) * gap) / 2.0
	return Rect2(Vector2(x0 + idx * (CELL + gap), c.y + NODE_R + 38.0), Vector2(CELL, CELL))


## 완공 도장: 크게 내려와 새 칸에 찍히고, 금빛 테두리가 잠시 번진다
func _draw_stamps() -> void:
	var f: Font = Game.font_title
	for st in _stamps:
		var age: float = _t - float(st.t0)
		if age < 0.0 or not w.provs.has(st.pid):
			continue
		var cell := _cell_rect(st.pid, int(st.idx))
		var cc := cell.get_center()
		var land := clampf(age / 0.3, 0.0, 1.0)
		var s := 1.0 + 3.2 * pow(1.0 - land, 2.0)
		var a := clampf(age / 0.06, 0.0, 1.0) * clampf((STAMP_LIFE - age) / 0.8, 0.0, 1.0)
		if land >= 1.0:
			# 찍힌 뒤: 금빛 고리가 퍼지며 옅어진다
			var k := clampf((age - 0.3) / 1.2, 0.0, 1.0)
			draw_rect(cell.grow(3.0 + 10.0 * k), Color(Game.GOLD, 0.9 * (1.0 - k)), false, 3.0)
		var hr := CELL * 0.5 * s + 2.0
		var rr := Rect2(cc - Vector2(hr, hr), Vector2(hr, hr) * 2.0)
		draw_rect(rr, Color(Game.HAN, 0.95 * a))
		draw_rect(rr.grow(-2.0 * s), Color(Game.PAPER, 0.8 * a), false, maxf(1.0, 1.4 * s))
		var sz := int(17.0 * s)
		var ts := f.get_string_size(st.glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, sz)
		draw_string(f, cc + Vector2(-ts.x / 2.0, sz * 0.36), st.glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(Game.PAPER, a))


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
