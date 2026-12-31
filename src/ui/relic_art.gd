## 보물 그림 한 장(assets/relics/<이름>.webp). 모양을 코드로 빚고 빛을 비춘 뒤 먹선을 얹은 것이다 — tools/blender/relics.py(생성형 AI 그림 없음).
## 만들기: RelicArt.make("night_sword", 160)
## 크게 보일 때(BIG 이상)는 가끔 빛이 한 줄 훑고 지나간다.
extends Control

const DIR := "res://assets/relics/"
const BIG := 150.0

static var _tex: Dictionary = {}

var pic := ""
var paper := true


static func make(p: String, px: float, on_paper: bool = true) -> Control:
	var c := new()
	c.pic = p
	c.paper = on_paper
	c.custom_minimum_size = Vector2(px, px)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return c


static func has(p: String) -> bool:
	return p != "" and ResourceLoader.exists(DIR + p + ".webp")


static func tex(p: String) -> Texture2D:
	if not _tex.has(p):
		_tex[p] = load(DIR + p + ".webp") if has(p) else null
	return _tex[p]


func _ready() -> void:
	if custom_minimum_size.x < BIG or tex(pic) == null:
		return
	var r := TextureRect.new()
	r.texture = tex(pic)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = _glint()
	m.set_shader_parameter("born", Time.get_ticks_msec() / 1000.0)
	r.material = m
	add_child(r)


static var _sh: Shader

static func _glint() -> Shader:
	if _sh == null:
		_sh = Shader.new()
		_sh.code = """shader_type canvas_item;
uniform float born = 0.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float t = mod(TIME, 4.6) * 1.25 - 0.55;                       // 넉 초 반에 한 번, 왼쪽 위에서 오른쪽 아래로
	float d = (UV.x * 0.78 + UV.y * 0.62) - t;
	float s = exp(-d * d * 190.0) * 0.55 + exp(-(d + 0.07) * (d + 0.07) * 900.0) * 0.25;
	float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	COLOR = vec4(c.rgb + s * (0.25 + 0.75 * smoothstep(0.12, 0.75, lum)) * vec3(1.0, 0.96, 0.86), c.a);
}"""
	return _sh


func _draw() -> void:
	var s := minf(size.x, size.y)
	var r := Rect2(Vector2.ZERO, Vector2(s, s))
	if paper:
		# 한지 조각: 안쪽은 밝고 가장자리는 해가 묵은 빛, 붉은 속테
		draw_rect(r, Color(Game.PAPER.darkened(0.10), 1.0))
		for i in 7:
			draw_rect(r.grow(-s * 0.018 * (i + 1)), Color(Game.PAPER.lightened(0.10), 0.20))
		draw_rect(r.grow(-maxf(2.0, s * 0.032)), Color(Game.HAN, 0.42), false, maxf(1.0, s * 0.007))
		draw_rect(r, Color(Game.INK, 0.8), false, maxf(1.5, s * 0.014))
	if tex(pic) != null and s < BIG:
		draw_texture_rect(tex(pic), r.grow(s * (0.0 if paper else 0.04)), false)
