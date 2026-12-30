extends RefCounted
## 군기(軍旗): 나라 글자를 물들인 천과 창끝이 달린 깃대. 부대의 깃발(crowd.gd) · 진과 성의 깃발(battlefield.gd)이 쓰고,
## 글자를 그리는 일은 책사의 명령 깃발(doll.gd)도 여기서 한다. 천의 모양과 색은 flag.gdshader

const Mannequin = preload("res://src/render/mannequin.gd")
const Garb = preload("res://src/render/garb.gd")
const Gear = preload("res://src/render/gear.gd")

## 깃발에 물들인 글자: 인스턴스의 셋째 값(INSTANCE_CUSTOM.z)
const THEIRS := 0.0
const OURS := 1.0
const PLAIN := 2.0

static var _mast := {}


## 바람에 접히는 천 한 장. 왼쪽 끝이 깃대
static func cloth(w: float, h: float) -> PlaneMesh:
	var pm := PlaneMesh.new()
	pm.size = Vector2(w, h)
	pm.subdivide_width = 13
	pm.subdivide_depth = 4
	pm.orientation = PlaneMesh.FACE_Z
	pm.center_offset = Vector3(w * 0.5, 0, 0)
	return pm


## 글자 하나를 그린 그림. host = 그림을 붙들고 있을 마디(사라지면 그림도 사라진다)
static func glyph(host: Node, text: String) -> Texture2D:
	var vp := SubViewport.new()
	vp.size = Vector2i(160, 160)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var l := Label.new()
	l.text = text
	l.size = Vector2(160, 160)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# 화면 없는 그림 시험(--script)에는 Game이 없으므로 이름으로 찾아본다
	var g: Node = Engine.get_main_loop().root.get_node_or_null("Game")
	l.add_theme_font_override("font", g.font_title if g != null else load("res://assets/fonts/NotoSerifKR-VF.ttf"))
	l.add_theme_font_size_override("font_size", 122)
	l.add_theme_color_override("font_color", Color.WHITE)
	vp.add_child(l)
	# 안쪽 자식으로 둔다: 싸움터의 여러 곳이 "방금 더한 자식"을 차례로 세어 깃대와 천을 찾는다
	host.add_child(vp, false, Node.INTERNAL_MODE_BACK)
	return vp.get_texture()


## 천의 재질. seals = [우리 글자, 적의 글자]
static func material(host: Node, seals: Array) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://src/render/flag.gdshader")
	m.set_shader_parameter("ours", glyph(host, String(seals[0])))
	m.set_shader_parameter("theirs", glyph(host, String(seals[1])))
	return m


## 깃대: 옻칠한 자루, 붉은 술, 청동 창끝. 가운데가 원점이고 위가 +Y
static func mast(h: float) -> Mesh:
	var key := snappedf(h, 0.1)
	if not _mast.has(key):
		var o := {"v": [], "n": [], "c": [], "p": [], "b": [], "w": [], "i": []}
		var at := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, -h * 0.5, 0))
		Gear.new(Garb.new(Mannequin.new(), o, {}, 1), at, [["root", 1.0]]).mast(h)
		_mast[key] = Mannequin.solid(o)
	return _mast[key]


static func wood() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://src/render/body.gdshader")
	m.set_shader_parameter("near_cut", 7.2)
	return m


static func clear() -> void:
	_mast.clear()
