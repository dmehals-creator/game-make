## 보물 그림: 납작한 붓 획으로 그린 물건 하나(생성형 AI 없음). 종이 조각 위에 먹으로, 한 군데만 붉게.
## 만들기: RelicArt.make("sword", 160)
extends Control

const Cut = preload("res://src/story/cut.gd")

## 칸에 알맞게: 크기 · 옆으로 · 위로
const FIT := {"sword": [0.8, 0.09, 0.16], "horse": [0.84, -0.05, 0.0], "rice": [0.92, 0.0, -0.06], "bow": [0.92, 0.0, 0.0]}

static var _meshes: Dictionary = {}

var pic := ""
var paper := true


static func make(p: String, px: float, on_paper: bool = true) -> Control:
	var c := new()
	c.pic = p
	c.paper = on_paper
	c.custom_minimum_size = Vector2(px, px)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c


func _draw() -> void:
	var s := minf(size.x, size.y)
	if paper:
		var r := Rect2(Vector2.ZERO, Vector2(s, s))
		draw_rect(r, Color(Game.PAPER.darkened(0.05), 1.0))
		draw_circle(Vector2(s, s) * 0.5, s * 0.41, Color(Game.INK, 0.055))
		draw_rect(r, Color(Game.INK, 0.8), false, maxf(1.5, s * 0.014))
	var ft: Array = FIT.get(pic, [1.0, 0.0, 0.0])
	var k := s / 2.5 * float(ft[0])
	var xf := Transform2D(Vector2(k, 0), Vector2(0, -k), Vector2(s, s) * 0.5 + Vector2(float(ft[1]), -float(ft[2])) * s / 2.5)
	for part in _parts(pic):
		draw_mesh(part[0], null, xf, part[1])


## [[그림, 색], ...] — 단위는 가로세로 −1.25~1.25
static func _parts(p: String) -> Array:
	if _meshes.has(p):
		return _meshes[p]
	var ink := Cut.new(3)
	var red := Cut.new(5)
	var pale := Cut.new(7)
	var fine := Cut.new(9)          # 밝은 면 위에 얹는 가는 먹
	match p:
		"sword":
			_sword(ink, red, pale)
		"horse":
			_horse(ink, red, pale)
		"scroll":
			_scroll(ink, red, pale, fine)
		"bow":
			_bow(ink, red, pale)
		"gourd":
			_gourd(ink, red, pale)
		"hide":
			_hide(ink, red, pale, fine)
		"rice":
			_rice(ink, red, pale, fine)
		_:
			ink.ring(Vector2.ZERO, 0.8, 0.12)
			red.disc(Vector2.ZERO, 0.3, 0.3)
	var out := []
	for a in [[ink, Color(0.13, 0.12, 0.11)], [pale, Color(0.86, 0.80, 0.67)], [fine, Color(0.13, 0.12, 0.11)], [red, Color(0.70, 0.15, 0.12)]]:
		var m: ArrayMesh = a[0].mesh()
		if m != null and m.get_surface_count() > 0:
			out.append([m, a[1]])
	_meshes[p] = out
	return out


static func _v(x: float, y: float) -> Vector2:
	return Vector2(x, y)


## 곧은 양날 검(한나라 장검): 비스듬히, 붉은 술
static func _sword(ink, red, pale) -> void:
	var d := Vector2(0.72, 0.69).normalized()
	var n := Vector2(-d.y, d.x)
	var o := Vector2(-0.62, -0.60)
	var tip := o + d * 1.86
	ink.poly(PackedVector2Array([o + n * 0.085, o + d * 1.66 + n * 0.07, tip, o + d * 1.66 - n * 0.07, o - n * 0.085]))
	# 등줄기의 빛
	pale.quad(o + d * 0.08 + n * 0.012, o + d * 1.62 + n * 0.012, o + d * 1.62 - n * 0.012, o + d * 0.08 - n * 0.012)
	# 코등이와 자루
	ink.poly(PackedVector2Array([o + n * 0.2 + d * 0.05, o + n * 0.17 - d * 0.06, o - n * 0.17 - d * 0.06, o - n * 0.2 + d * 0.05]))
	ink.stroke([o - d * 0.05, o - d * 0.46], 0.11, 0.1)
	for i in 5:
		var q := o - d * (0.12 + i * 0.075)
		pale.quad(q + n * 0.05, q + n * 0.05 + d * 0.02, q - n * 0.05 + d * 0.02, q - n * 0.05)
	ink.disc(o - d * 0.5, 0.09, 0.09)
	# 술
	var t := o - d * 0.55
	red.stroke([t, t + _v(-0.02, -0.2), t + _v(0.1, -0.34)], 0.05, 0.035)
	for i in 5:
		red.stroke([t + _v(0.1, -0.32), t + _v(0.03 + i * 0.045, -0.5), t + _v(0.0 + i * 0.06, -0.66 + (i % 2) * 0.04)], 0.035, 0.012)


static func _horse(ink, red, _pale) -> void:
	var c := _v(0.18, -0.98)
	# 달리는 말: cut.gd의 말을 줄여 놓을 수 없으니 여기서 한 획씩
	ink.disc(c + _v(0.0, 1.0), 0.56, 0.25)
	ink.disc(c + _v(-0.42, 1.05), 0.26, 0.28)
	ink.disc(c + _v(0.42, 1.03), 0.28, 0.28)
	ink.stroke([c + _v(-0.5, 1.08), c + _v(-0.74, 1.42), c + _v(-0.9, 1.72)], 0.4, 0.2)
	ink.stroke([c + _v(-0.88, 1.74), c + _v(-1.05, 1.62), c + _v(-1.22, 1.42)], 0.21, 0.11)
	ink.tri(c + _v(-0.86, 1.8), c + _v(-0.77, 1.8), c + _v(-0.8, 1.98))
	for i in 9:
		var m := c + _v(lerpf(-0.8, -0.38, i / 8.0), lerpf(1.82, 1.26, i / 8.0))
		ink.stroke([m, m + _v(0.17, 0.05), m + _v(0.36, 0.0 + (i % 3) * 0.03)], 0.07, 0.012, 0.0, 4)
	for lg in [[-0.55, -0.42, 0.3], [-0.36, -0.12, 0.12], [0.42, 0.34, 0.2], [0.58, 0.62, 0.34]]:
		var x: float = lg[0]
		ink.stroke([c + _v(x, 0.95), c + _v(x + float(lg[1]) * 0.7, 0.62), c + _v(x + float(lg[1]), float(lg[2]))], 0.17, 0.06)
		ink.disc(c + _v(x + float(lg[1]), float(lg[2])), 0.06, 0.04)
	for i in 5:
		ink.stroke([c + _v(0.66, 1.16), c + _v(0.95, 1.2 - i * 0.05), c + _v(1.02 + i * 0.01, 0.72 + i * 0.05)], 0.07, 0.015)
	# 붉은 고삐
	red.stroke([c + _v(-1.14, 1.5), c + _v(-0.92, 1.38), c + _v(-0.52, 1.28)], 0.035, 0.025)


## 죽간 두루마리: 대쪽을 끈으로 엮었다
static func _scroll(ink, red, pale, fine) -> void:
	for i in 9:
		var x := -0.86 + i * 0.155
		var y: float = 0.02 * sin(i * 1.7)
		ink.rect(x - 0.012, -0.7 + y - 0.012, 0.139, 1.32)
		pale.rect(x, -0.7 + y, 0.115, 1.296)
		# 글씨 자국
		for k in 7:
			if (i * 3 + k) % 5 != 0:
				var yy := 0.42 - k * 0.15 + y
				fine.stroke([_v(x + 0.022, yy), _v(x + 0.094, yy - 0.012)], 0.028, 0.02, 0.0, 2)
				fine.stroke([_v(x + 0.058, yy + 0.035), _v(x + 0.055, yy - 0.055)], 0.024, 0.014, 0.0, 2)
	for y in [0.36, -0.42]:
		red.stroke([_v(-0.9, y), _v(-0.4, y + 0.02), _v(0.1, y - 0.015), _v(0.56, y + 0.01)], 0.032, 0.03)
	# 말린 끝
	for r in [0.24, 0.17, 0.1]:
		ink.ring(_v(0.74, 0.60), r, 0.035)
	ink.rect(0.50, -0.72, 0.035, 1.33)
	ink.rect(0.945, -0.72, 0.035, 1.33)
	pale.rect(0.535, -0.7, 0.41, 1.28)
	for i in 3:
		fine.rect(0.62 + i * 0.1, -0.7, 0.014, 1.26)
	red.stroke([_v(0.95, 0.36), _v(1.06, 0.1), _v(1.0, -0.2)], 0.03, 0.015)


## 쇠뇌
static func _bow(ink, red, pale) -> void:
	ink.stroke([_v(-0.06, -1.02), _v(-0.02, -0.2), _v(0.0, 0.72)], 0.2, 0.15, 0.0, 6)
	pale.stroke([_v(-0.02, -0.5), _v(0.0, 0.66)], 0.03, 0.03, 0.0, 3)
	ink.stroke([_v(-1.05, 0.3), _v(-0.62, 0.62), _v(0.0, 0.7), _v(0.62, 0.62), _v(1.05, 0.3)], 0.1, 0.1, 0.0, 8)
	for sx in [-1.0, 1.0]:
		ink.stroke([_v(1.05 * sx, 0.3), _v(1.12 * sx, 0.2)], 0.08, 0.05)
		ink.stroke([_v(1.06 * sx, 0.26), _v(0.02 * sx, -0.34)], 0.022, 0.022, 0.0, 2)
	# 걸쇠와 방아쇠
	ink.rect(-0.13, -0.48, 0.24, 0.2)
	ink.stroke([_v(-0.02, -0.46), _v(0.14, -0.62), _v(0.1, -0.74)], 0.06, 0.04)
	# 살
	red.stroke([_v(0.0, -0.3), _v(0.0, 0.98)], 0.045, 0.04, 0.0, 2)
	red.tri(_v(-0.09, 0.94), _v(0.09, 0.94), _v(0.0, 1.2))


## 호리병
static func _gourd(ink, red, pale) -> void:
	ink.disc(_v(0.0, -0.42), 0.56, 0.52)
	ink.disc(_v(0.03, 0.32), 0.33, 0.31)
	ink.stroke([_v(0.03, 0.55), _v(0.05, 0.74), _v(0.13, 0.9)], 0.17, 0.09)
	pale.stroke([_v(-0.36, -0.24), _v(-0.42, -0.46), _v(-0.32, -0.68)], 0.07, 0.03)
	pale.stroke([_v(-0.15, 0.42), _v(-0.18, 0.32)], 0.05, 0.03)
	red.stroke([_v(-0.28, 0.02), _v(0.02, -0.03), _v(0.34, 0.03)], 0.09, 0.09)
	red.stroke([_v(0.32, 0.03), _v(0.56, -0.12), _v(0.5, -0.42), _v(0.64, -0.7)], 0.05, 0.02)
	red.stroke([_v(0.32, 0.03), _v(0.62, 0.08), _v(0.78, -0.16)], 0.05, 0.02)


## 호랑이 가죽
static func _hide(ink, red, pale, fine) -> void:
	var half := [_v(0.0, 0.98), _v(0.2, 0.98), _v(0.27, 0.78), _v(0.34, 0.62), _v(0.74, 0.72), _v(0.92, 0.56), _v(0.62, 0.36), _v(0.52, 0.0), _v(0.6, -0.34), _v(0.92, -0.62),
		_v(0.76, -0.8), _v(0.4, -0.64), _v(0.12, -0.7), _v(0.07, -1.1), _v(0.0, -1.12)]
	var pts := PackedVector2Array()
	var pin := PackedVector2Array()
	for q in half:
		pts.append(q)
	for i in range(half.size() - 2, 0, -1):
		pts.append(_v(-half[i].x, half[i].y))
	for q in pts:
		pin.append(_v(q.x * 0.94, q.y * 0.965 - 0.005))
	ink.poly(pts)
	pale.poly(pin)
	# 줄무늬와 두 눈, 이마의 임금 왕
	for sx in [-1.0, 1.0]:
		for i in 6:
			var y := 0.46 - i * 0.2
			fine.stroke([_v(0.52 * sx, y + 0.06), _v(0.3 * sx, y - 0.02), _v(0.08 * sx, y + 0.03)], 0.075, 0.016)
		fine.stroke([_v(0.8 * sx, 0.6), _v(0.68 * sx, 0.44)], 0.05, 0.02)
		fine.stroke([_v(0.78 * sx, -0.6), _v(0.64 * sx, -0.46)], 0.05, 0.02)
		fine.disc(_v(0.1 * sx, 0.72), 0.035, 0.022)
	for k in 3:
		fine.stroke([_v(-0.02, -0.78 - k * 0.11), _v(0.04, -0.79 - k * 0.11)], 0.05, 0.03, 0.0, 2)
	for y in [0.93, 0.875, 0.82]:
		red.stroke([_v(-0.055, y), _v(0.055, y)], 0.022, 0.022, 0.0, 2)
	red.stroke([_v(0.0, 0.93), _v(0.0, 0.82)], 0.022, 0.022, 0.0, 2)


## 잎에 싼 주먹밥
static func _rice(ink, red, pale, fine) -> void:
	# 둥근 세모꼴 밥(위)과 그것을 감싼 잎(아래)
	ink.poly(PackedVector2Array([_v(0.0, 0.88), _v(0.2, 0.8), _v(0.36, 0.58), _v(0.92, -0.42), _v(0.94, -0.66), _v(0.74, -0.82), _v(-0.74, -0.82), _v(-0.94, -0.66), _v(-0.92, -0.42), _v(-0.36, 0.58), _v(-0.2, 0.8)]))
	pale.poly(PackedVector2Array([_v(0.0, 0.81), _v(0.16, 0.74), _v(0.3, 0.54), _v(0.62, -0.02), _v(0.2, 0.12), _v(0.0, 0.02), _v(-0.22, 0.13), _v(-0.62, -0.02), _v(-0.3, 0.54), _v(-0.16, 0.74)]))
	for g in [[-0.14, 0.52], [0.06, 0.64], [0.19, 0.42], [-0.27, 0.32], [-0.02, 0.36], [0.33, 0.24], [-0.07, 0.72], [-0.4, 0.12], [0.14, 0.22], [-0.16, 0.2], [0.44, 0.09]]:
		fine.disc(_v(g[0], g[1]), 0.034, 0.016, 0.0, float(g[0]) * 5.0, 8)
	# 잎맥
	for i in 5:
		pale.stroke([_v(0.06, -0.06 - i * 0.15), _v(0.5 + i * 0.05, -0.16 - i * 0.13)], 0.018, 0.008, 0.0, 2)
		pale.stroke([_v(-0.06, -0.06 - i * 0.15), _v(-0.5 - i * 0.05, -0.16 - i * 0.13)], 0.018, 0.008, 0.0, 2)
	red.stroke([_v(-0.88, -0.36), _v(0.0, -0.44), _v(0.88, -0.36)], 0.07, 0.07)
	red.stroke([_v(0.04, -0.44), _v(0.2, -0.6), _v(0.14, -0.76)], 0.05, 0.02)
	red.stroke([_v(-0.04, -0.44), _v(-0.22, -0.58), _v(-0.2, -0.74)], 0.05, 0.02)
	# 김
	for i in 2:
		ink.stroke([_v(-0.18 + i * 0.36, 0.96), _v(-0.27 + i * 0.36, 1.1), _v(-0.13 + i * 0.36, 1.26)], 0.045, 0.012)
