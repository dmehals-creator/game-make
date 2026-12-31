extends RefCounted
## 무기 표(12/31 M4-9, design.md 0-15절): 누가 무엇을 쥐는가(data/arms.json)와 그 생김새. 모양은 gear.gd가 짓고, 몸(doll.gd)이 받아 쥔다.
## 들판의 몸짓은 긴 자루인가 아닌가만 보고(hero.gd의 stance), 말 위의 몸짓은 무기마다 다르다(battle/mounted.gd).
## 보물 무기를 지닌 사람은 그 보물을 쥔다: 그림(assets/relics)과 같은 짜임.

const Garb = preload("res://src/render/garb.gd")
const Gear = preload("res://src/render/gear.gd")
const Mannequin = preload("res://src/render/mannequin.gd")

const LONG := ["ji", "spear", "pi", "ge", "axe", "hammer", "fork"]          # 두 손으로 쥐는 자루 무기
const RELIC := {"night_sword": "sword", "fuchai_spear": "spear", "bolang_hammer": "hammer", "ba_shield": "shield"}          # 손에 쥐는 보물
const RED := Color("#8c1f1a")

static var _book := {}


static func book() -> Dictionary:
	if _book.is_empty():
		_book = JSON.parse_string(FileAccess.get_file_as_string("res://data/arms.json"))
	return _book


## 그 사람이 쥐는 무기의 종류
static func of(id: String) -> String:
	return String(book().people.get(id, "sword"))


static func long(kind: String) -> bool:
	return kind in LONG


## 지닌 보물까지 헤아려 지금 쥐는 것 {kind 종류, art 보물 무기들, name 이름, hanja}. 무기 보물이 둘이면 나중에 받은 것(칼과 방패는 함께 쥔다)
static func held(id: String, relics: Array = []) -> Dictionary:
	var kind := of(id)
	var art := []
	for r in relics:
		if not RELIC.has(r):
			continue
		match String(r):
			"night_sword":
				if kind != "shield" and kind != "twin":
					kind = "sword"
					art = []
				art.append(r)
			"ba_shield":
				art = art.filter(func(x): return x == "night_sword")
				kind = "shield"
				art.append(r)
			_:
				kind = RELIC[r]
				art = [r]
	var out := {"kind": kind, "art": art}
	var nm: Array = book().own.get(id, book().kinds[kind]) if art.is_empty() else []
	if not art.is_empty():
		var t: Dictionary = load("res://src/strategy/encounters.gd").relic(String(art[-1]))
		nm = [String(t.get("name", "")), String(book().kinds[kind][1])]
	out["name"] = String(nm[0])
	out["hanja"] = String(nm[1])
	return out


## 들판에서 쥐는 것. fixed = 몸짓을 따로 지은 영웅(제 무기와 길이가 다른 보물은 일기토에서만 쥔다)
static func field(id: String, relics: Array = [], fixed := false) -> Dictionary:
	var h := held(id, relics)
	return h if not fixed or long(h.kind) == long(of(id)) else held(id)


static func kind_name(kind: String) -> String:
	return String(book().kinds[kind][0])


## 무기 하나를 짓는다. 돌려줌: {mesh, tip 날 끝까지의 길이}. trim = 그 사람의 금속 장식 빛깔
static func forge(kind: String, art: Array, trim: Color) -> Dictionary:
	var o := {"v": [], "n": [], "c": [], "p": [], "b": [], "w": [], "i": []}
	var garb := Garb.new(Mannequin.new(), o, {}, 2)
	var none := [["root", 1.0]]
	var tall := Transform3D(Basis.from_scale(Vector3(1.3, 1.22, 1.0)), Vector3.ZERO)      # 긴 자루는 멀리서도 보이게 조금 굵다
	var g := Gear.new(garb, tall if long(kind) else Transform3D(), none)
	var tip := 1.1
	match kind:
		"ji":
			g.halberd(Game.HAN, 0.0, 1.63, 0.86)
			tip = 2.05
		"flag":
			Gear.new(garb, tall, none).pole(trim.lerp(Game.GOLD, 0.6), RED)
			tip = 2.2
		"spear":
			tip = g.king_lance() if "fuchai_spear" in art else g.lance(RED)
		"pi":
			tip = g.glaive(RED)
		"ge":
			tip = g.dagger_axe(RED)
		"axe":
			tip = g.great_axe(RED)
		"hammer":
			tip = Gear.new(garb, Transform3D(), none).maul(0.98, 0.36, Gear.LACQUER, "bolang_hammer" in art)
		"fork":
			tip = g.trident(RED)
		"dao":
			tip = g.ring_blade(0.98, trim)
		"twin":
			if "night_sword" in art:
				tip = g.jade_sword(0.88)
			else:
				# 가늘고 가벼운 쌍검: 옥으로 마감한 손잡이
				g.sword(0.87, 0.019, trim, Color(0.13, 0.10, 0.11), Color("#6fa287"))
				tip = 0.95
		_:
			if "night_sword" in art:
				tip = g.jade_sword()
			else:
				g.sword(1.02 if kind != "shield" else 0.92, 0.030, trim)
				tip = 1.1 if kind != "shield" else 1.0
	return {"mesh": Mannequin.solid(o), "tip": tip}


## 왼팔의 방패. 쉬는 자세(팔을 옆으로 뻗은 몸)의 좌표로 짓는다: at의 X = 옆 · Z = 위 · Y = 바깥
static func buckler(art: Array, col: Color, place: Transform3D) -> Node3D:
	var o := {"v": [], "n": [], "c": [], "p": [], "b": [], "w": [], "i": []}
	var garb := Garb.new(Mannequin.new(), o, {}, 2)
	var g := Gear.new(garb, place, [["root", 1.0]])
	var out := MeshInstance3D.new()
	if "ba_shield" in art:
		g.plank()
		out.add_child(_face_of(place))
	else:
		g.shield(col)
	out.mesh = Mannequin.solid(o)
	return out


## 널방패의 겉: 호랑이 얼굴을 그린 옻칠 널(assets/relics/ba_board.webp — 보물 그림과 같은 그림)
static func _face_of(place: Transform3D) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 14
	var nv := 18
	for back in 2:
		for j in nv + 1:
			for i in nu + 1:
				var u := float(i) / nu
				var v := float(j) / nv
				var p := Gear.plank_at(u, v) + Vector3(0, -0.020 * back, 0)
				st.set_uv(Vector2(u, 1.0 - v) if back == 0 else Vector2(0.03, 0.97))
				st.set_color(Color.WHITE if back == 0 else Color(1.5, 1.1, 0.8))
				st.set_normal(place.basis * Vector3(0, 1.0 if back == 0 else -1.0, 0))
				st.add_vertex(place * p)
	for back in 2:
		var b := back * (nu + 1) * (nv + 1)
		for j in nv:
			for i in nu:
				var a := b + j * (nu + 1) + i
				for t in ([a, a + nu + 1, a + 1, a + 1, a + nu + 1, a + nu + 2] if back == 0 else [a, a + 1, a + nu + 1, a + 1, a + nu + 2, a + nu + 1]):
					st.add_index(t)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/relics/ba_board.webp")
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.80          # 후처리가 「몸」으로 알아보는 거칠기(ink_post.gdshader)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	return mi
