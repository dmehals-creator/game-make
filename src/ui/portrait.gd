class_name Portrait
extends Control
## 인물 그림 한 장. 그림 파일은 assets/portraits/<인물>.webp(바탕이 흰 붓그림), 얼굴 자리는 data/portraits.json.
## 화가의 그림으로 바꿀 때는 같은 이름·크기(640×832)로 갈아 끼우면 된다(docs/AI_DISCLOSURE.md).
## 그림이 없는 사람은 이름 글자(한자)를 대신 그린다.

const DIR := "res://assets/portraits/"
const PIC := Vector2(640, 832)
enum { FACE, BUST, EYES }          # 얼굴 · 가슴까지 · 눈매만(가로로 긴 칸)

static var _info: Dictionary = {}
static var _same: Dictionary = {}   # 기연에서 이미 만난 사람(허부 · 임씨 · 상산의 네 노인): 그때의 얼굴을 함께 쓴다(guests.json의 "portrait")
static var _loaded := false

var cid := ""
var glyph := ""                 # 그림이 없을 때 보여 줄 글자
var mode := FACE
var live := false               # 눈 깜박임과 말하기
static var test_mouth := Vector2.INF   # 시험·사진용: 입 모양을 이대로(벌림, 오므림)
var speaking := false           # 이 사람이 지금 말하는 중(Game.voice의 소리 크기로 입이 움직임)
var flip := false               # 좌우로 뒤집어 마주 보게
var edge := 0.0                 # 가장자리가 종이로 스미는 너비
var shade := 0.0                # 1 = 누군지 모르는 사람(먹 그림자)
var gray := 0.0                 # 1 = 세상을 떠난 사람
var see := 0.0                  # 1 = 흰 바탕을 비움
var lazy := false               # 여럿을 한꺼번에 띄울 때: 뒤에서 읽고 다 되면 나타난다
var _wait := false
var _veil := 1.0                # 그림이 없는 사람의 그림자가 걷히는 정도(1 = 그림자)
var on_paper := false           # 뒤의 종이에 곱하기로 얹음(창 안의 큰 그림)
var frame_col := Color(0, 0, 0, 0)
var frame_w := 0.0
var _frame: Panel
var _reveal := -1.0
var _rect: TextureRect
var _mat: ShaderMaterial
var _blink_t := 2.0
var _open := 0.0                # 지금 입: 벌림
var _round := 0.0               # 지금 입: 오므림(오·우) + / 옆으로 벌림(이·에) −
var _narrow := 1.0               # 오므릴 때 얼마나까지(턱선에 가까운 입은 덜 — data/portraits.json의 "round")
var _nod := 0.0
var _breath := 0.0


static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	var f := FileAccess.open("res://data/portraits.json", FileAccess.READ)
	if f != null:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			_info = d
	var ppl: Dictionary = Guests.data().get("people", {})
	for id in ppl:
		if ppl[id].has("portrait"):
			_same[id] = String(ppl[id].portrait)


## 이 사람의 그림이 적힌 이름
static func pic(id: String) -> String:
	_ensure()
	return String(_same.get(id, id))


## 초상표(data/portraits.json): 사람 → 얼굴 자리
static func table() -> Dictionary:
	_ensure()
	return _info


static func has_pic(id: String) -> bool:
	return id != "" and ResourceLoader.exists(DIR + pic(id) + ".webp")


## 곧 나올 사람만 뒤에서 미리 읽는다(싸움에 나올 사람 · 우리 사람). 157명을 다 읽으면 그림 기억을 600MB쯤 먹는다 → 명부는 lazy로
static func warm(ids: Array) -> void:
	_ensure()
	for id in ids:
		if has_pic(String(id)):
			ResourceLoader.load_threaded_request(DIR + pic(String(id)) + ".webp")
			if _info.get(pic(String(id)), {}).has("alt"):
				ResourceLoader.load_threaded_request(DIR + pic(String(id)) + "_t.webp")


## 얼굴 한 장(정사각형 칸이면 얼굴이 가득). bust = 가슴까지
static func make(id: String, sz: Vector2, m: int = FACE, hanja: String = "") -> Portrait:
	var p := Portrait.new()
	p.cid = id
	p.mode = m
	p.glyph = hanja
	p.custom_minimum_size = sz
	p.size = sz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _ready() -> void:
	_ensure()
	clip_contents = true
	_rect = TextureRect.new()
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://src/ui/portrait_mul.gdshader" if on_paper else "res://src/ui/portrait.gdshader")
	_rect.material = _mat
	if frame_w > 0.0:
		_frame = Panel.new()
		_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
		_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.border_color = frame_col
		sb.set_border_width_all(int(frame_w))
		_frame.add_theme_stylebox_override("panel", sb)
		add_child(_frame)
	resized.connect(_layout)
	_apply()
	if _reveal > 0.0:
		reveal(_reveal)


func set_who(id: String, hanja: String = "") -> void:
	cid = id
	glyph = hanja
	if _rect != null:
		_apply()


func _apply() -> void:
	var ok := has_pic(cid)
	_rect.visible = ok
	_rect.flip_h = flip
	for kv in [["edge", edge], ["shade", shade], ["gray", gray], ["see", see]]:
		_mat.set_shader_parameter(kv[0], kv[1])
	if ok and lazy and not ResourceLoader.has_cached(DIR + pic(cid) + ".webp"):
		ResourceLoader.load_threaded_request(DIR + pic(cid) + ".webp")
		_wait = true
	elif ok:
		_rect.texture = load(DIR + pic(cid) + ".webp")
		var inf: Dictionary = _info.get(pic(cid), {})
		var has_alt := inf.has("alt") and ResourceLoader.exists(DIR + pic(cid) + "_t.webp")
		_mat.set_shader_parameter("has_alt", 1.0 if has_alt else 0.0)
		if has_alt:
			_mat.set_shader_parameter("alt", load(DIR + pic(cid) + "_t.webp"))
			_mat.set_shader_parameter("alt_rect", _v4(inf.alt))
			var lp: Array = inf.get("lips", [float(inf.mouth[0]), float(inf.mouth[1]) - 0.012, float(inf.mouth[1]) + 0.012, 0.04, float(inf.mouth[1])])
			_narrow = float(inf.get("round", 1.0))
			_mat.set_shader_parameter("lips", _v4(lp))
			_mat.set_shader_parameter("lip_line", float(lp[4]))
			_mat.set_shader_parameter("eyes", _v4(inf.eyes))
	_layout()
	queue_redraw()


## 입 바로 아래(그림 높이의 비율)
static func _chin(inf: Dictionary) -> float:
	return float(inf.mouth[1]) + float(inf.mouth[3]) * 0.5 + 0.035


## 높이 h인 가로로 긴 칸에 관부터 입까지 다 담기는 너비(적장이 나타나는 띠)
static func talk_width(id: String, h: float) -> float:
	_ensure()
	var inf: Dictionary = _info.get(pic(id), {})
	if not inf.has("mouth"):
		return h * 1.7
	var need := _chin(inf) - maxf(0.0, float(inf.get("top", 0.04)) - 0.012)
	return h * PIC.x / (clampf(need, 0.36, 0.50) * PIC.y)


static func _v4(a: Array) -> Vector4:
	return Vector4(float(a[0]), float(a[1]), float(a[2]), float(a[3]))


## 칸의 모양에 맞춰 그림에서 보여 줄 곳을 정한다
func _layout() -> void:
	if _mat == null or size.x < 2.0 or size.y < 2.0:
		return
	var asp := size.x / size.y
	_mat.set_shader_parameter("aspect", asp)
	var inf: Dictionary = _info.get(pic(cid), {})
	var fc: Array = inf.get("face", [0.42, 0.33, 0.36])   # 얼굴 가운데 x, y(0~1), 얼굴 너비(그림 너비의 비율)
	var r := Rect2()
	if mode == FACE:
		var hw: float = float(fc[2]) * PIC.x * 0.78
		var sz := Vector2(hw * 2.0, hw * 2.0 / asp) if asp <= 1.0 else Vector2(hw * 2.0 * asp, hw * 2.0)
		var c := Vector2(float(fc[0]) * PIC.x + hw * 0.10, float(fc[1]) * PIC.y - hw * 0.10)
		r = Rect2(c - sz * 0.5, sz)
	elif mode == EYES:
		# 눈매: 눈 높이를 가운데로, 얼굴 너비보다 조금 넓게
		var ey: Array = inf.get("eyes", [float(fc[0]), float(fc[1]) - 0.035, 0.0, 0.0])
		var sw: float = float(fc[2]) * PIC.x * 1.75
		var sz := Vector2(sw, sw / asp)
		r = Rect2(Vector2(float(fc[0]) * PIC.x + 14.0, float(ey[1]) * PIC.y) - sz * 0.5, sz)
	else:
		# 가슴까지: 칸에 가득 차게(가운데는 얼굴 쪽으로)
		var pa := PIC.x / PIC.y
		var sz := PIC
		if asp > pa:
			sz.y = PIC.x / asp
		else:
			sz.x = PIC.y * asp
		var cx := clampf(float(fc[0]) * PIC.x + 30.0, sz.x * 0.5, PIC.x - sz.x * 0.5)
		# 가로로 긴 칸이면 얼굴이 가운데 오게 내린다
		var cy := clampf(float(fc[1]) * PIC.y - sz.y * 0.5, 0.0, PIC.y - sz.y) if asp > pa else 0.0
		# 갓·상투가 잘리지 않게(얼굴이 너무 내려가지 않는 데까지)
		if inf.has("top"):
			cy = minf(cy, maxf(0.0, float(inf.top) * PIC.y - 10.0))
		# 말하는 얼굴이면 입까지 보이게(관이 조금 잘리더라도)
		if live and inf.has("mouth"):
			cy = clampf(maxf(cy, _chin(inf) * PIC.y - sz.y), 0.0, PIC.y - sz.y)
		r = Rect2(Vector2(cx - sz.x * 0.5, cy), sz)
	_mat.set_shader_parameter("crop", Vector4(r.position.x / PIC.x, r.position.y / PIC.y, r.size.x / PIC.x, r.size.y / PIC.y))


func _process(delta: float) -> void:
	if _wait:
		var st := ResourceLoader.load_threaded_get_status(DIR + pic(cid) + ".webp")
		if st != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_wait = false
			if st == ResourceLoader.THREAD_LOAD_LOADED:
				_rect.texture = ResourceLoader.load_threaded_get(DIR + pic(cid) + ".webp")
			else:                   # 같은 얼굴이 한 화면에 둘이면 먼저 받은 쪽이 가져갔다: 이미 읽힌 것을 그대로 쓴다
				_rect.texture = load(DIR + pic(cid) + ".webp")
	if not live or _mat == null:
		return
	_blink_t -= delta
	var b := 0.0
	if _blink_t < 0.0:
		b = 1.0 if _blink_t > -0.11 else 0.0
		if _blink_t < -0.11:
			_blink_t = randf_range(1.8, 5.0) if randf() > 0.15 else 0.12
	_mat.set_shader_parameter("blink", b)
	# 말하기: 소리에 맞춘 입 모양(Game.voice_mouth)을 부드럽게 따라간다
	speaking = Game.voice_who == cid and cid != ""
	var want := Game.voice_mouth() if speaking else Vector2.ZERO
	if test_mouth != Vector2.INF:
		want = test_mouth
	elif speaking and bool(_info.get(pic(cid), {}).get("grin", false)):
		want.x = maxf(want.x, 0.22)      # 이를 드러내고 웃는 얼굴은 말하는 동안 그 웃음으로 돌아가지 않는다
	_open = lerpf(_open, want.x, 1.0 - exp(-delta * (34.0 if want.x > _open else 26.0)))
	_round = lerpf(_round, want.y, 1.0 - exp(-delta * 20.0))
	_mat.set_shader_parameter("open_", _open)
	_mat.set_shader_parameter("round_", _round * (_narrow if _round > 0.0 else 1.0))
	# 숨쉬기: 아주 조금 오르내린다. 말할 때는 말의 힘에 따라 고개가 조금 움직인다
	_breath += delta
	_nod = lerpf(_nod, want.x if speaking else 0.0, 1.0 - exp(-delta * 5.0))
	_rect.pivot_offset = Vector2(size.x * 0.5, size.y)
	_rect.scale = Vector2.ONE * (1.012 + 0.006 * sin(_breath * 1.7) + 0.008 * _nod)
	_rect.rotation = (0.006 * sin(_breath * 2.3) + 0.004 * sin(_breath * 3.7)) * _nod


## 먹이 번지며 드러나는 등장
func reveal(sec: float = 0.55) -> void:
	if _mat == null:
		_reveal = sec     # 화면에 붙은 뒤에
		return
	_mat.set_shader_parameter("reveal", 0.0)
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_method(func(v: float) -> void: _mat.set_shader_parameter("reveal", v), 0.0, 1.0, sec).set_ease(Tween.EASE_OUT)


## 그림자(shade = 1)가 걷히며 얼굴이 드러난다: 손님이 오는 순간. delay초는 그림자로 서 있는다
func unveil(sec: float, delay: float) -> void:
	shade = 1.0
	if _mat != null:
		_mat.set_shader_parameter("shade", 1.0)
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_interval(delay)
	tw.tween_method(func(v: float) -> void:
		_veil = 1.0 - v
		if _mat != null:
			_mat.set_shader_parameter("unveil", v)
		if not has_pic(cid):
			queue_redraw(), 0.0, 1.0, sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## 그림이 아직 없는 사람의 그림자: 상투와 어깨만
func _silhouette(a: float) -> void:
	var col := Color(Game.INK, a)
	var u := minf(size.x, size.y)
	var c := Vector2(size.x * 0.5, size.y * 0.5 if mode == FACE else size.y * 0.36)
	var by := size.y
	draw_circle(c + Vector2(0, -u * 0.27), u * 0.075, col)
	draw_circle(c + Vector2(0, -u * 0.05), u * 0.185, col)
	draw_rect(Rect2(c.x - u * 0.075, c.y + u * 0.08, u * 0.15, u * 0.16), col)
	var sh := PackedVector2Array([Vector2(c.x - u * 0.44, by), Vector2(c.x - u * 0.40, c.y + u * 0.36), Vector2(c.x - u * 0.26, c.y + u * 0.24),
		Vector2(c.x - u * 0.06, c.y + u * 0.17), Vector2(c.x + u * 0.06, c.y + u * 0.17), Vector2(c.x + u * 0.26, c.y + u * 0.24), Vector2(c.x + u * 0.40, c.y + u * 0.36), Vector2(c.x + u * 0.44, by)])
	if by > c.y + u * 0.37:
		draw_colored_polygon(sh, col)


func _draw() -> void:
	if not has_pic(cid):
		draw_rect(Rect2(Vector2.ZERO, size), Color(Game.PAPER, 0.6))
		if shade > 0.5 and _veil > 0.02:
			_silhouette(0.86 * _veil)
			if _veil > 0.6:
				return
		var t := glyph if glyph != "" else "?"
		var fs := int(minf(size.x * (0.86 / maxf(1.0, t.length() * 0.98)), size.y * 0.62))
		var f: Font = Game.font_title
		var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, Vector2((size.x - tw) * 0.5, size.y * 0.5 + fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Game.INK3)
