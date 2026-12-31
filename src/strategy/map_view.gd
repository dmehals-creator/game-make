## 천하 지도: 3D 수묵 지형 위에 도시가 서 있고, 지은 만큼 자란다. 땅을 고르면 카메라가 그 도시로 내려간다.
## 이 컨트롤은 3D 그림(SubViewport) 위에 이름표·고르기 고리·쪽지·도장을 덧그린다.
## 달이 바뀌면 계절이 흐르고(풀·나무·작물·눈), 다 지은 시설은 흙먼지 속에서 솟아오른다.
extends Control

signal province_clicked(pid: String)
## 가까이 본 우리 도시의 빈 터·지은 터를 눌렀을 때
signal lot_clicked(pid: String, idx: int)
signal meet_clicked(id: String)
signal sight_clicked(pid: String)
## 오른쪽 단추: 물러나기
signal back_clicked

const NODE_R := 26.0
const NOTE_LIFE := 3.0
const NOTE_FONT := 25
const NOTE_LINE := 31.0
const STAMP_LIFE := 2.6
const FOV := 20.0
const PITCH_FAR := 54.0
const PITCH_NEAR := 40.0
const NEAR_D := 37.0
const WIDE_T := Vector3(0.0, 0.0, 9.0)     # 온 천하를 볼 때의 가운데(아래쪽 끝이 잘리지 않게 조금 남쪽)
const REGION := Vector2(152.0, 104.0)      # 한 고장: 물러나 볼 때 한눈에 드는 넓이(옛 지도는 이것이 판 전체)

var w: World
var selected := ""
## 지금 고를 수 있는 땅(출병 대상 등): 깜빡이는 테두리
var targets: Array = []
var hover := ""
var hover_lot := -1
var hover_sight := false
var _sight_r := Rect2()            # 명물 이름표가 그려진 자리(누르기)
var hover_meet := ""
## 달이 바뀐 뒤 땅마다 뜨는 쪽지: [{pid, lines:[[글, 색]], t0, pos(왼쪽 위), size}]
var _notes: Array = []
## 완공 도장: [{pid, glyph, idx(칸 번호), t0}]
var _stamps: Array = []
var _note_box := StyleBoxFlat.new()
var _plate := StyleBoxFlat.new()
var _t := 0.0
## 패왕의 군대: 그림이 있는 땅, 길을 따라 움직이는 중이면 그 길과 나아간 만큼
var _lord_at := ""
var _lord_line := PackedVector3Array()
var _lord_k := 1.0
var _lord_face: Portrait
## 다음 달에 갈 길(hegemon.gd의 plan). 유격을 고르는 동안에는 가리킨 땅마다 바뀔 길(ghost)
var _plan := {}
var ghost := Callable()
var _ghost := {}
var _ghost_at := ""
## 팽월이 친 땅의 불길: [{pid, t0}]
var _burns: Array = []
const LORD_WALK := 1.5
const BURN_LIFE := 3.2

# 3D
var vp: SubViewport
var _env: Environment
var _tex: TextureRect
var cam: Camera3D
var sun: DirectionalLight3D
var terrain: MapTerrain
var cities := {}
var _post: ShaderMaterial
var _built := false
var cam_t := Vector3.ZERO
var cam_d := 250.0
var goal_t := Vector3.ZERO
var goal_d := 250.0
var city_d := NEAR_D             # 도시를 고를 때 다가가는 거리(휠로 바꾸면 기억)
var _drag := false
var _press := Vector2.ZERO
var _pressed := false
var _pan_from := Vector3.ZERO
var _month := -1
var _season := 3.0
var _snow := 0.0
var _terr_key := ""
var _terr_img: Image
var _terr_tex: ImageTexture
var _rim_tex: ImageTexture        # 나라의 경계까지의 거리
var _own := PackedByteArray()     # 땅 위의 점마다의 임자(번호는 _own_ids)
var _own_ids: Array = []
var _names: Array = []            # 땅 위에 크게 쓰는 나라 이름: [{f, text, at, sz}]
var _name_rects: Array[Rect2] = []
var _legend: Array = []           # 나라 목록의 줄: [나라, 자리]
var hover_nation := ""
var _road_state := {}
var _tw := 220
var _th := 160
static var _terr_cache := {}
## 물러났을 때 돌아갈 자리: 사람이 지도를 옮기거나 당겨 두었으면 그 자리([] = 앞줄)
var _rest: Array = []
## 온 천하의 작은 지도(넓은 판에서만)
var _mini: ImageTexture
var _mini_drag := false

## 달마다 눈(1월~12월)
const SNOW := [1.0, 0.65, 0.05, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.12, 0.75]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_tex = TextureRect.new()
	_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tex.stretch_mode = TextureRect.STRETCH_SCALE
	_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tex.show_behind_parent = true
	add_child(_tex)
	resized.connect(_fit)
	Game.quality_changed.connect(_fit)
	Game.watch_speed(self)
	if w != null:
		_build()


func _exit_tree() -> void:
	Game.map_ready = false


# ------------------------------------------------------------------ 3D 만들기
func _build() -> void:
	_built = true
	vp = SubViewport.new()
	vp.own_world_3d = true
	# MSAA를 켜면 깊이 그림이 비는 그래픽 장치가 있다(먹선이 사라짐) → SMAA로 다듬는다
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var root := Node3D.new()
	vp.add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.925, 0.882, 0.785)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.94, 0.91, 0.86)
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_env = env
	env.ssao_enabled = true
	env.ssao_radius = 0.9
	env.ssao_intensity = 1.8
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.12
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_blur = 1.4
	sun.rotation_degrees = Vector3(-48.0, -42.0, 0.0)
	root.add_child(sun)
	cam = Camera3D.new()
	cam.fov = FOV
	cam.near = 4.0
	cam.far = 1100.0
	root.add_child(cam)
	cam.current = true
	var quad := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2, 2)
	quad.mesh = qm
	_post = ShaderMaterial.new()
	_post.shader = load("res://src/map3d/map_post.gdshader")
	_post.set_shader_parameter("near_z", cam.near)
	_post.set_shader_parameter("far_z", cam.far)
	_post.set_shader_parameter("view_h", 2.0 * tan(deg_to_rad(FOV * 0.5)))
	quad.material_override = _post
	quad.extra_cull_margin = 16384.0
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.position = Vector3(0, 0, -10.0)
	cam.add_child(quad)
	terrain = MapTerrain.new()
	root.add_child(terrain)
	terrain.build(w)
	RenderingServer.global_shader_parameter_set("map_south", Vector2(12.0, 46.0) if MapTerrain.big() else Vector2(100000.0, 200000.0))
	_terr_prepare()
	_mini_prepare()
	for pid in w.provs:
		var c := CityModel.new()
		var p := MapTerrain.pos3(MapTerrain.prov_pos(w, pid))
		root.add_child(c)
		c.position = Vector3(p.x, terrain.height(p.x, p.z), p.z)
		c.setup(w, pid)
		cities[pid] = c
	_tex.texture = vp.get_texture()
	_rest = []
	_fit()
	overview()
	cam_t = goal_t
	cam_d = goal_d
	_set_season(w.month)
	_month = w.month
	sync()
	_place_cam()
	Game.map_ready = true


## 다른 판을 불러왔을 때: 통째로 다시
func reset(world: World) -> void:
	w = world
	for c in cities.values():
		c.queue_free()
	cities.clear()
	if vp != null:
		vp.queue_free()
		vp = null
	_terr_key = ""
	_terr_tex = null
	_road_state.clear()
	_notes.clear()
	_stamps.clear()
	_build()


func _fit() -> void:
	if vp == null or size.x < 8.0:
		return
	var sc := get_screen_transform().get_scale()
	var px := size * Vector2(maxf(0.2, sc.x), maxf(0.2, sc.y))
	var k := minf(1.0, 2000.0 / maxf(px.x, 1.0))
	vp.size = Vector2i(maxi(64, int(px.x * k)), maxi(64, int(px.y * k)))
	Game.fit_view(vp, float(vp.size.y), _env)
	if selected == "" and _rest.is_empty():
		var h := _home_view()
		goal_t = h[0]
		goal_d = h[1]
	queue_redraw()


## 이만한 넓이(가로, 세로)가 화면에 다 드는 거리
func _fit_d(ext: Vector2) -> float:
	var asp := size.x / maxf(size.y, 1.0)
	var t := tan(deg_to_rad(FOV * 0.5)) * 2.0
	return maxf(ext.x / (t * asp), ext.y * sin(deg_to_rad(PITCH_FAR)) / t)


## 한 고장을 보는 거리(옛 지도는 판 전체)
func _over_d() -> float:
	return _fit_d(REGION)


## 온 판을 보는 거리(가장 멀리)
func _board_d() -> float:
	return _fit_d(Vector2(MapTerrain.W + 6.0, MapTerrain.H + 2.0)) if MapTerrain.big() else _over_d()


## 땅을 고르지 않았을 때 보는 자리: 앞줄 — 군사가 모이는 땅에서 두 걸음 안의 땅들과 항우
func _home_view() -> Array:
	if not MapTerrain.big():
		return [Vector3(1.5, 0, 2.5), _over_d()]
	var base := Rules.rally(w)
	if base == "":
		base = Events.capital(w, w.player)
	if not cities.has(base):
		return [Vector3.ZERO, _board_d()]
	var ids := {base: 0}
	var q := [base]
	while not q.is_empty():
		var cur: String = q.pop_front()
		if int(ids[cur]) >= 2:
			continue
		for n in w.neighbors(cur):
			if not ids.has(n):
				ids[n] = int(ids[cur]) + 1
				q.append(n)
	if not w.chu_army.is_empty() and cities.has(w.chu_army.at):
		ids[w.chu_army.at] = 1
	var c0: Vector3 = _spot(base)
	var lo := c0
	var hi := c0
	for pid in ids:
		# 너무 먼 이웃(장강 물길 따위)은 빼고 잡는다
		var p := _spot(pid)
		if absf(p.x - c0.x) < 92.0 and absf(p.z - c0.z) < 74.0:
			lo = lo.min(p)
			hi = hi.max(p)
	var ext := Vector2(maxf(REGION.x * 0.80, hi.x - lo.x + 30.0), maxf(REGION.y * 0.80, hi.z - lo.z + 34.0))
	return [_in_board((lo + hi) * 0.5 + Vector3(0, 0, 1.0), ext), minf(_fit_d(ext), _board_d())]


func _spot(pid: String) -> Vector3:
	return MapTerrain.pos3(MapTerrain.prov_pos(w, pid))


## 판 밖의 빈 종이가 넓게 보이지 않게 가운데를 안쪽으로
func _in_board(p: Vector3, ext: Vector2) -> Vector3:
	var mx := maxf(0.0, (MapTerrain.W - ext.x) * 0.5 + 4.0)
	var mz := maxf(0.0, (MapTerrain.H - ext.y) * 0.5 + 6.0)
	return Vector3(clampf(p.x, -mx, mx), p.y, clampf(p.z, -mz, mz))


## 0 = 가까이, 1 = 한 고장을 볼 만큼 멀리
func far_k() -> float:
	return clampf((cam_d - 60.0) / maxf(1.0, _over_d() - 60.0), 0.0, 1.0)


## 0 = 한 고장, 1 = 온 천하
func wide_k() -> float:
	return clampf((cam_d - _over_d() * 1.04) / maxf(1.0, _board_d() * 0.94 - _over_d() * 1.04), 0.0, 1.0) if MapTerrain.big() else 0.0


## 화면의 점 하나가 땅 위의 1에 드는 만큼(고장을 볼 때 9 안팎, 온 천하를 볼 때 5 안팎)
func _ppu() -> float:
	return size.y / maxf(1.0, cam_d * tan(deg_to_rad(FOV * 0.5)) * 2.0)


func _place_cam() -> void:
	var k := smoothstep(0.0, 1.0, clampf((cam_d - NEAR_D) / maxf(1.0, _over_d() - NEAR_D), 0.0, 1.0))
	var wide := wide_k()
	var pitch := deg_to_rad(lerpf(PITCH_NEAR, PITCH_FAR, k))
	cam.position = cam_t + Vector3(0, sin(pitch), cos(pitch)) * cam_d
	cam.look_at_from_position(cam.position, cam_t, Vector3.UP)
	_post.set_shader_parameter("edge_world", lerpf(0.14, 0.75, k) + 0.55 * wide)
	_post.set_shader_parameter("inner", lerpf(0.75, 0.0, clampf(k * 2.0, 0.0, 1.0)))
	_post.set_shader_parameter("line_px", lerpf(1.5, 1.25, k))
	_post.set_shader_parameter("line_k", lerpf(0.80, 0.62, k) - 0.14 * wide)
	_post.set_shader_parameter("tree_k", lerpf(0.45, 0.92, k) + 0.06 * wide)
	terrain.mat.set_shader_parameter("terr_mix", lerpf(0.34, 0.86, k) + 0.08 * wide)
	terrain.mat.set_shader_parameter("terr_line", lerpf(0.30, 0.80, k))
	sun.directional_shadow_max_distance = cam_d + 90.0 + 40.0 * wide
	for pid in cities:
		cities[pid].set_near(cam_d < 120.0 and cities[pid].position.distance_to(cam_t) < 40.0)


## 도시로 다가가기 / 지도 전체로 물러나기
func focus(pid: String) -> void:
	if not _built or not cities.has(pid):
		return
	_tour.clear()
	goal_t = cities[pid].position + Vector3(0, 0.4, 0.9)
	goal_d = city_d


## 명물을 가까이 들여다본다(화면 아래의 설명 창에 가리지 않게 조금 위로 잡는다)
func look_sight(pid: String) -> void:
	if not _built or not cities.has(pid) or not cities[pid].has_sight():
		return
	_tour.clear()
	goal_t = cities[pid].sight_eye() + Vector3(0, 0, 2.3)
	goal_d = NEAR_D * 0.52


func overview() -> void:
	_tour.clear()
	var h := _home_view() if _rest.is_empty() else _rest
	goal_t = h[0]
	goal_d = h[1]


## 앞줄로: 옮겨 둔 자리를 잊고, 지금 싸움이 있는 곳을 본다
func go_home() -> void:
	_rest = []
	overview()


## 온 천하를 한눈에(작은 지도의 단추)
func go_wide() -> void:
	_tour.clear()
	goal_t = WIDE_T
	goal_d = _board_d()
	_rest = [goal_t, goal_d]


## 키보드 M · 패드 오른쪽 막대 누르기: 온 천하 ↔ 앞줄. 옛 지도(한 화면에 다 들어온다)에서는 할 일이 없다
func flip_wide() -> bool:
	if _mini == null:
		return false
	if wide_k() > 0.5:
		go_home()
	else:
		go_wide()
	return true


## 키보드 WASD · 패드 오른쪽 막대로 지도를 민다. 창이 떠 있거나 달을 넘기는 동안에는 화면(map_screen.gd)이 꺼 둔다
var can_pan := false


func _pan_keys(delta: float) -> void:
	var v := Input.get_vector("pan_left", "pan_right", "pan_up", "pan_down")
	if v == Vector2.ZERO or _drag or _mini_drag:
		return
	_tour.clear()
	goal_t = _inside(goal_t + Vector3(v.x, 0, v.y) * goal_d * 0.9 * delta)
	_keep_rest()


## 카메라가 보는 곳은 땅 밖으로 나가지 않는다
func _inside(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, 6.0 - MapTerrain.W * 0.5, MapTerrain.W * 0.5 - 6.0), p.y, clampf(p.z, 6.0 - MapTerrain.H * 0.5, MapTerrain.H * 0.5 - 4.0))


## 도시를 차례로 잠깐씩 들렀다가 있던 자리로 돌아온다. stops = [[땅, 머무는 초], ...]
var _tour: Array = []
var _tour_t := 0.0
var _home := []


func tour(stops: Array) -> void:
	if not _built or stops.is_empty():
		return
	if _tour.is_empty():
		_home = [goal_t, goal_d]
	_tour = stops.duplicate()
	_tour_go()


func _tour_go() -> void:
	var pid: String = _tour[0][0]
	_tour_t = float(_tour[0][1])
	goal_t = cities[pid].position + Vector3(0, 0.4, 1.4)
	goal_d = NEAR_D * 1.25


func stop_tour() -> void:
	if _tour.is_empty():
		return
	_tour.clear()
	goal_t = _home[0]
	goal_d = _home[1]


func touring() -> bool:
	return not _tour.is_empty()


func tour_time() -> float:
	var t := maxf(0.0, _tour_t) if not _tour.is_empty() else 0.0
	for i in range(1, _tour.size()):
		t += float(_tour[i][1])
	return t


## 고를 땅들이 모두 보이게(출병·이동 고르기)
func frame(ids: Array) -> void:
	if not _built or ids.is_empty():
		return
	var lo := Vector3(1e9, 0, 1e9)
	var hi := -lo
	for pid in ids:
		if cities.has(pid):
			var q: Vector3 = cities[pid].position
			lo = lo.min(q)
			hi = hi.max(q)
	goal_t = (lo + hi) * 0.5
	var ext := maxf(hi.x - lo.x + 34.0, (hi.z - lo.z + 34.0) * 1.35)
	var asp := size.x / maxf(size.y, 1.0)
	goal_d = clampf(ext / (tan(deg_to_rad(FOV * 0.5)) * 2.0 * asp), 90.0, _board_d())


## 바로 그 자리로(시험 사진)
func snap() -> void:
	cam_t = goal_t
	cam_d = goal_d
	if _built:
		_place_cam()
	queue_redraw()


# ------------------------------------------------------------------ 상태 맞추기
func sync() -> void:
	if not _built or w == null:
		return
	for pid in cities:
		cities[pid].rebuild()
	_territory()
	_lab_key = Vector4.INF          # 병사 수가 바뀌면 이름표의 너비도 달라진다
	for i in w.roads.size():
		var st: String = w.roads[i].get("state", "open")
		if _road_state.get(i, "open") != st:
			terrain.refresh_road(i)
		_road_state[i] = st
	if w.month != _month:
		_month = w.month
		_season_to(w.month)
	_sync_lord()
	_read_omens()
	queue_redraw()


## 패왕이 다른 땅으로 갔으면 그 길을 따라 걷게 하고, 다음 걸음을 새로 셈한다
func _sync_lord() -> void:
	_ghost_at = ""
	if w.chu_army.is_empty():
		_lord_at = ""
		_plan = {}
		if _lord_face != null:
			_lord_face.visible = false
		return
	_plan = Hegemon.plan(w) if Hegemon.on(w) else {}
	var at: String = w.chu_army.at
	if at == _lord_at or not cities.has(at):
		return
	if _lord_at != "" and cities.has(_lord_at):
		var way := Hegemon.ways(w, _lord_at)
		if way.has(at):
			_lord_line = _walk_line([_lord_at] + (way[at].path as Array))
			_lord_k = 0.0
	_lord_at = at
	if _lord_face == null:
		_lord_face = Portrait.make(w.lord("chu"), Vector2(58, 58), Portrait.FACE)
		_lord_face.frame_col = Game.PAPER
		_lord_face.frame_w = 3.0
		add_child(_lord_face)
	_lord_face.visible = true


## 땅들을 잇는 길 위의 점들(앞 땅의 가운데에서 끝 땅의 가운데까지)
func _walk_line(pids: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in pids.size() - 1:
		for l in terrain._roads_px:
			var r: Dictionary = w.roads[l.i]
			var fwd: bool = r.a == pids[i] and r.b == pids[i + 1]
			if not fwd and not (r.b == pids[i] and r.a == pids[i + 1]):
				continue
			var n: int = l.pts.size()
			for k in n:
				var q: Vector2 = l.pts[k if fwd else n - 1 - k]
				out.append(Vector3(q.x, terrain.height(q.x, q.y) + 0.6, q.y))
			break
	return out


## 팽월이 치고 간 자리: 잠깐 불길이 인다
func shake_at(pid: String) -> void:
	_burns.append({"pid": pid, "t0": _t})
	queue_redraw()


func _set_season(m: int) -> void:
	_season = float(m - 1)
	_snow = SNOW[m - 1]
	RenderingServer.global_shader_parameter_set("map_month", _season)
	RenderingServer.global_shader_parameter_set("map_snow", _snow)


## 달이 넘어간다: 해가 한 바퀴 돌고 철이 바뀐다
func _season_to(m: int) -> void:
	var a := _season
	var b := float(m - 1)
	if b < a:
		b += 12.0
	var s0 := _snow
	var s1: float = SNOW[m - 1]
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		var v := lerpf(a, b, k)
		_season = fposmod(v, 12.0) if v >= 12.0 else v
		_snow = lerpf(s0, s1, k)
		RenderingServer.global_shader_parameter_set("map_month", v if v < 12.0 else v - 12.0)
		RenderingServer.global_shader_parameter_set("map_snow", _snow)
		sun.rotation_degrees = Vector3(-48.0 + 26.0 * sin(k * PI), -42.0 - 60.0 * sin(k * TAU) * (1.0 - k), 0.0)
		_post.set_shader_parameter("dusk", sin(k * PI)), 0.0, 1.0, 1.1).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		_set_season(m)
		sun.rotation_degrees = Vector3(-48.0, -42.0, 0.0)
		_post.set_shader_parameter("dusk", 0.0))


## 세력 땅: 점마다 가장 가까운 두 도시를 한 번만 셈해 두고, 주인이 바뀌면 색만 다시 칠한다
## 땅 위의 점마다 가까운 도시 다섯과 그 거리를 한 번 재어 둔다(임자가 바뀌어도 그대로)
const NEAR_N := 5
const RIM := 8.0                  # 경계의 띠를 셈하는 너비


func _terr_prepare() -> void:
	_tw = 330 if MapTerrain.big() else 220
	_th = 238 if MapTerrain.big() else 160
	var key := "%s %d" % [w.scen_id if w.old else "realm", _tw]
	if _terr_cache.get("key", "") == key:
		return
	var n := FastNoiseLite.new()
	n.seed = 3
	n.frequency = 0.05
	var ids: Array = w.provs.keys()
	var pts := []
	for pid in ids:
		pts.append(MapTerrain._xz(MapTerrain.prov_pos(w, pid)))
	var near := PackedByteArray()
	var dist := PackedFloat32Array()
	near.resize(_tw * _th * NEAR_N)
	near.fill(255)
	dist.resize(_tw * _th * NEAR_N)
	dist.fill(1e6)
	const B := 12                     # 토막마다 가까울 수 있는 도시만 추려 두고 점마다 고른다
	var half := Vector2(B / (_tw - 1.0) * MapTerrain.W, B / (_th - 1.0) * MapTerrain.H) * 0.5
	var spread := 2.0 * (half.length() + 10.0) + RIM * 2.0
	for by in range(0, _th, B):
		for bx in range(0, _tw, B):
			var c := Vector2((bx / (_tw - 1.0) - 0.5) * MapTerrain.W, (by / (_th - 1.0) - 0.5) * MapTerrain.H) + half
			var least := 1e9
			for q in pts:
				least = minf(least, c.distance_to(q))
			var cand := []
			for i in pts.size():
				if c.distance_to(pts[i]) < least + spread:
					cand.append(i)
			for y in range(by, mini(by + B, _th)):
				for x in range(bx, mini(bx + B, _tw)):
					var p := Vector2((x / (_tw - 1.0) - 0.5) * MapTerrain.W, (y / (_th - 1.0) - 0.5) * MapTerrain.H)
					p += Vector2(n.get_noise_2d(p.x, p.y), n.get_noise_2d(p.x + 90.0, p.y)) * 5.0
					var at := (y * _tw + x) * NEAR_N
					var last := at + NEAR_N - 1
					for i in cand:
						var q: float = p.distance_to(pts[i])
						if q >= dist[last]:
							continue
						var j := last
						while j > at and dist[j - 1] > q:
							dist[j] = dist[j - 1]
							near[j] = near[j - 1]
							j -= 1
						dist[j] = q
						near[j] = i
	_terr_cache = {"key": key, "ids": ids, "near": near, "dist": dist}


func _territory() -> void:
	var key := ""
	for pid in w.provs:
		key += w.provs[pid].owner + ","
	if key == _terr_key:
		return
	_terr_key = key
	var ids: Array = _terr_cache.ids
	_own_ids = w.factions.keys()
	var own := PackedByteArray()
	var cols := PackedByteArray()
	for pid in ids:
		var o: String = w.provs[pid].owner
		own.append(_own_ids.find(o))
		var c := Color(w.factions[o].color)
		cols.append_array([c.r8, c.g8, c.b8])
	var near: PackedByteArray = _terr_cache.near
	var dist: PackedFloat32Array = _terr_cache.dist
	var N := _tw * _th
	var buf := PackedByteArray()
	var rim := PackedByteArray()
	buf.resize(N * 4)
	rim.resize(N)
	_own.resize(N)
	for k in N:
		var j := k * NEAR_N
		var i := near[j]
		var o := own[i]
		var d := dist[j]
		var e := RIM
		for m in range(j + 1, j + NEAR_N):          # 임자가 다른 가장 가까운 도시
			if near[m] == 255:
				break
			if own[near[m]] != o:
				e = minf(RIM, (dist[m] - d) * 0.5)
				break
		var q := k * 4
		buf[q] = cols[i * 3]
		buf[q + 1] = cols[i * 3 + 1]
		buf[q + 2] = cols[i * 3 + 2]
		buf[q + 3] = int(clampf(1.0 - (d - 16.0) / 17.0, 0.0, 1.0) * 255.0)
		rim[k] = int(e / RIM * 255.0)
		_own[k] = o if d < 27.0 else 255
	_terr_img = Image.create_from_data(_tw, _th, false, Image.FORMAT_RGBA8, buf)
	var ri := Image.create_from_data(_tw, _th, false, Image.FORMAT_L8, rim)
	if _terr_tex == null:
		_terr_tex = ImageTexture.create_from_image(_terr_img)
		_rim_tex = ImageTexture.create_from_image(ri)
	else:
		_terr_tex.update(_terr_img)
		_rim_tex.update(ri)
	terrain.mat.set_shader_parameter("territory", _terr_tex)
	terrain.mat.set_shader_parameter("rim", _rim_tex)
	_name_lands()


## 나라마다 그 땅 위에 이름을 크게 쓸 자리: 이어진 땅의 가운데 가까이, 도시와 이름표를 비키고 남의 땅으로 넘치지 않는 곳
func _name_lands() -> void:
	_names.clear()
	if not MapTerrain.big():
		return
	var u := size.y / maxf(1.0, _board_d() * tan(deg_to_rad(FOV * 0.5)) * 2.0) if size.y > 8.0 else 4.6          # 온 천하를 볼 때의 화면 점 ÷ 땅의 칸
	var lie := sin(deg_to_rad(PITCH_FAR))
	var busy: Array[Rect2] = []          # 도시와 그 이름표가 차지한 자리(땅의 칸으로)
	for pid in cities:
		var p := _spot(pid)
		busy.append(Rect2(p.x - 6.5, p.z - 5.0, 13.0, 11.0))
		var lw := _block_w(w.owner(pid), 17) + 24.0 + Game.font_bold.get_string_size(w.pname(pid), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		busy.append(Rect2(p.x - lw * 0.5 / u, p.z - 6.0 - 36.0 / u / lie, lw / u, 36.0 / u / lie))
	var lh := LEG_H * w.factions.keys().filter(func(f): return not w.provs_of(f).is_empty()).size() + 30.0          # 왼쪽 위의 나라 목록
	busy.append(Rect2(WIDE_T.x - size.x * 0.5 / u, WIDE_T.z - size.y * 0.5 / u / lie, (LEG_W + 26.0) / u, lh / u / lie))
	for l in terrain._roads_px:          # 길 이름(잔도 · 옛길 · 관문)이 적히는 자리
		var r: Dictionary = w.roads[l.i]
		if not r.kind in ["plank", "old", "pass"]:
			continue
		var q: Vector2 = l.pts[int(l.pts.size() * (float(l.get("gate", 0.52)) if r.kind == "pass" else 0.5))]
		var o := Vector2(-54, 18) if r.kind == "pass" else Vector2(-56, -16) if r.kind == "old" else Vector2(-14, -16)
		busy.append(Rect2(q + o / Vector2(u, u * lie), Vector2(112 if r.kind != "plank" else 134, 32) / Vector2(u, u * lie)))
	for f in w.factions:
		var left: Array = w.provs_of(f)
		var most := []
		while not left.is_empty():          # 이어진 땅끼리 묶어 가장 큰 덩이
			var part := [left.pop_back()]
			var i := 0
			while i < part.size():
				for nb in w.neighbors(part[i]):
					if nb in left:
						left.erase(nb)
						part.append(nb)
				i += 1
			if part.size() > most.size():
				most = part
		if most.is_empty():
			continue
		var mid := Vector2.ZERO
		var box := Rect2(_flat_spot(most[0]), Vector2.ZERO)
		for pid in most:
			mid += _flat_spot(pid) / float(most.size())
			box = box.expand(_flat_spot(pid))
		box = box.grow(20.0)
		var text := w.nick(f)
		var n: int = w.provs_of(f).size()
		var sz := 40 if n <= 1 else 50 if n <= 3 else 66 if n <= 6 else 86
		var me := _own_ids.find(f)
		var ext := Vector2(sz * 1.02 * text.length() / u, sz * 0.98 / u / lie)
		var best := INF
		var at := mid
		for shrink in 2:          # 자리가 비좁으면 한 번 줄여서 다시
			if shrink == 1:
				if best < 0.9:
					break
				sz = int(sz * 0.76)
				ext *= 0.76
				best = INF
			var x := box.position.x
			while x < box.end.x:
				var z := box.position.y
				while z < box.end.y:
					var c := Vector2(x, z)
					if _own_at(c) == me:
						var r := Rect2(c - ext * 0.5, ext)
						var cost := c.distance_to(mid) / 70.0
						for b in busy:
							if b.intersects(r):
								cost += b.intersection(r).get_area() / ext.x / ext.y * 3.0
						for e in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0), Vector2(0.5, 0), Vector2(0, -0.5), Vector2(0, 0.5)]:
							var g: Vector2 = c + e * ext
							if _own_at(g) != me:
								cost += 0.22
							if terrain.shore(g.x, g.y) < 1.0:
								cost += 0.3
						if cost < best:
							best = cost
							at = c
					z += 3.0
				x += 3.0
		busy.append(Rect2(at - ext * 0.5, ext))
		_names.append({"f": f, "text": text, "at": Vector3(at.x, 0.0, at.y), "sz": sz})


func _flat_spot(pid: String) -> Vector2:
	var p := _spot(pid)
	return Vector2(p.x, p.z)


## 땅 위 그 점의 임자(_own_ids의 번호, 255 = 다스림이 미치지 않는 곳)
func _own_at(p: Vector2) -> int:
	var x := int((p.x / MapTerrain.W + 0.5) * (_tw - 1))
	var y := int((p.y / MapTerrain.H + 0.5) * (_th - 1))
	return _own[y * _tw + x] if x >= 0 and y >= 0 and x < _tw and y < _th else 255


# ------------------------------------------------------------------ 매 화면
func _process(delta: float) -> void:
	_t += delta
	if not _built:
		return
	if can_pan:
		_pan_keys(delta)
	if not _tour.is_empty():
		_tour_t -= delta
		if _tour_t <= 0.0:
			_tour.pop_front()
			if _tour.is_empty():
				goal_t = _home[0]
				goal_d = _home[1]
			else:
				_tour_go()
	var moving := cam_t.distance_squared_to(goal_t) > 0.0004 or absf(cam_d - goal_d) > 0.02
	if moving:
		var k := 1.0 - exp(-delta * 7.0)
		cam_t = cam_t.lerp(goal_t, k)
		# 거리는 비율로 다가가야 부드럽다
		cam_d = exp(lerpf(log(cam_d), log(goal_d), k))
		_place_cam()
	if not _notes.is_empty():
		_notes = _notes.filter(func(n): return _t - float(n.t0) < NOTE_LIFE)
	if not _stamps.is_empty():
		_stamps = _stamps.filter(func(s): return _t - float(s.t0) < STAMP_LIFE)
	if _lord_k < 1.0:
		_lord_k = minf(1.0, _lord_k + delta / LORD_WALK)
	if not _burns.is_empty():
		_burns = _burns.filter(func(b): return _t - float(b.t0) < BURN_LIFE)
	if moving or not targets.is_empty() or not _notes.is_empty() or not _stamps.is_empty() or not w.chu_army.is_empty() or not w.meets.is_empty() or selected != "":
		queue_redraw()


# ------------------------------------------------------------------ 쪽지·도장
## 땅 곁에 쪽지 한 장을 띄운다(달이 바뀔 때: 돈·곡식·병사·완공). lines = [[글, 색], ...]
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


## 다 지은 시설(idx번째 칸): 흙먼지 속에서 솟아오르고, 그 위에 도장이 찍힌다
func stamp(pid: String, glyph: String, idx: int, delay: float = 0.0) -> void:
	if w == null or not w.provs.has(pid):
		return
	_stamps.append({"pid": pid, "glyph": glyph, "idx": idx, "t0": _t + delay + 0.35})
	if _built and cities.has(pid):
		cities[pid].rebuild()
		cities[pid].show_build(idx, delay)
	queue_redraw()


## 짓기를 막 시작했을 때: 비계와 일꾼이 나타난다
func pop_site(pid: String) -> void:
	if not _built or not cities.has(pid):
		return
	var p: Dictionary = w.provs[pid]
	if p.project.is_empty() or p.project.kind == "expand":
		return
	cities[pid].rebuild()
	cities[pid].show_build((p.builds as Array).size(), 0.0)
	queue_redraw()


## 땅 하나가 화면에서 차지하는 자리(도시와 이름표)
func _footprint(pid: String) -> Rect2:
	var c := prov_px(pid)
	var r := _city_px(pid)
	return Rect2(c - Vector2(maxf(r.x, 70.0), r.y + 62.0), Vector2(maxf(r.x, 70.0) * 2.0, r.y * 2.0 + 66.0))


func _note_place(pid: String, sz: Vector2) -> Vector2:
	var c := prov_px(pid)
	var r := _city_px(pid)
	var cands := [
		Vector2(c.x + r.x + 14.0, c.y - sz.y / 2.0),                # 오른쪽
		Vector2(c.x - r.x - 14.0 - sz.x, c.y - sz.y / 2.0),         # 왼쪽
		Vector2(c.x - sz.x / 2.0, c.y + r.y + 12.0),                # 아래
		Vector2(c.x - sz.x / 2.0, c.y - r.y - 70.0 - sz.y),         # 위
		Vector2(c.x + r.x * 0.8, c.y - r.y - 50.0 - sz.y),          # 오른쪽 위
		Vector2(c.x - r.x * 0.8 - sz.x, c.y - r.y - 50.0 - sz.y),   # 왼쪽 위
	]
	var bounds := Rect2(Vector2(8, 8), size - Vector2(16, 16))
	var best := Vector2.ZERO
	var best_cost := INF
	for i in cands.size():
		var rc := Rect2(cands[i], sz)
		var cost := float(i) * 40.0
		var inside := rc.intersection(bounds)
		cost += (rc.get_area() - (inside.get_area() if rc.intersects(bounds) else 0.0)) * 4.0
		for q in w.provs:
			if w.provs[q].offmap and q != pid:
				continue
			var fp := _footprint(q)
			if rc.intersects(fp):
				cost += rc.intersection(fp).get_area() * (2.0 if q == pid else 1.0)
		for nt in _notes:
			var r2 := Rect2(nt.pos, nt.size)
			if rc.intersects(r2):
				cost += rc.intersection(r2).get_area() * 2.0
		if cost < best_cost:
			best_cost = cost
			best = cands[i]
	return best


# ------------------------------------------------------------------ 자리 셈
func px(p: Vector3) -> Vector2:
	if not _built or cam == null or not cam.is_inside_tree():
		return size * 0.5
	var v := cam.unproject_position(p)
	return v * size / Vector2(vp.size)


## 화면의 점이 가리키는 땅
func _ground(p: Vector2) -> Vector3:
	var sp := p / size * Vector2(vp.size)
	var o := cam.project_ray_origin(sp)
	var d := cam.project_ray_normal(sp)
	return o + d * (o.y / maxf(0.001, -d.y))


func prov_px(pid: String) -> Vector2:
	if _built and cities.has(pid):
		return px(cities[pid].position)
	var q: Array = MapTerrain.prov_pos(w, pid)
	return Vector2(float(q[0]) * size.x, float(q[1]) * size.y)


## 도시의 화면 반지름(가로·세로)
func _city_px(pid: String) -> Vector2:
	if not _built or not cities.has(pid):
		return Vector2(50, 36)
	var c: Vector3 = cities[pid].position
	var o := px(c)
	return Vector2(absf(px(c + Vector3(5.4, 0, 0)).x - o.x), absf(px(c + Vector3(0, 0, 5.2)).y - o.y))


# ------------------------------------------------------------------ 마우스
func _gui_input(event: InputEvent) -> void:
	if w == null or not _built:
		return
	if _mini_input(event):
		return
	if event is InputEventMouseMotion:
		if _pressed and not _drag and event.position.distance_to(_press) > 9.0:
			_drag = true
			_pan_from = goal_t
		if _drag:
			var u := cam_d * tan(deg_to_rad(FOV * 0.5)) * 2.0 / maxf(size.y, 1.0)
			var d: Vector2 = event.position - _press
			goal_t = _inside(_pan_from + Vector3(-d.x * u, 0, -d.y * u * 1.25))
			_keep_rest()
			return
		var h := _pick(event.position)
		var l := _pick_lot(event.position)
		var mt := _pick_meet(event.position)
		var st := _pick_sight(event.position)
		if st:
			l = -1
		var na := _pick_nation(event.position)
		if na != "":
			h = ""
		if h != hover or l != hover_lot or mt != hover_meet or st != hover_sight or na != hover_nation:
			hover_nation = na
			hover = h
			hover_lot = l
			hover_meet = mt
			hover_sight = st
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if h != "" or l >= 0 or mt != "" or st else Control.CURSOR_ARROW
			queue_redraw()
	elif event is InputEventMouseButton:
		if event.pressed:
			_tour.clear()
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_pressed = true
				_drag = false
				_press = event.position
			else:
				var was := _drag
				_pressed = false
				_drag = false
				if not was:
					_click(event.position)
		elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			back_clicked.emit()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var up: bool = event.button_index == MOUSE_BUTTON_WHEEL_UP
			var f := 0.84 if up else 1.19
			var nd := clampf(goal_d * f, 20.0, _board_d())
			# 확대할 때는 마우스가 가리키는 쪽으로
			if up and goal_d > 24.0:
				var u2 := goal_d * tan(deg_to_rad(FOV * 0.5)) * 2.0 / maxf(size.y, 1.0)
				var dd: Vector2 = event.position - size * 0.5
				goal_t += Vector3(dd.x * u2, 0, dd.y * u2 * 1.25) * (1.0 - f)
			goal_d = nd
			if goal_d >= _board_d() - 0.5:
				goal_t = WIDE_T if MapTerrain.big() else _home_view()[0]
			elif selected != "" and goal_d < 90.0:
				city_d = goal_d
			_keep_rest()


## 사람이 옮기거나 당겨 둔 자리를 적어 둔다(도시를 들여다보고 물러날 때 그 자리로 돌아오게)
func _keep_rest() -> void:
	if MapTerrain.big() and goal_d > 110.0:
		_rest = [goal_t, goal_d]


func _click(pos: Vector2) -> void:
	var mt := _pick_meet(pos)
	if mt != "":
		Game.sfx("ui_ok", -6.0)
		meet_clicked.emit(mt)
		return
	if _pick_sight(pos):
		Game.sfx("ui_ok", -6.0)
		sight_clicked.emit(selected)
		return
	var l := _pick_lot(pos)
	if l >= 0:
		Game.sfx("ui_ok", -6.0)
		lot_clicked.emit(selected, l)
		return
	var p := _pick(pos)
	if p != "":
		Game.sfx("ui_ok", -6.0)
		province_clicked.emit(p)


## 기연 표시(奇)의 가운데: 이름표 왼쪽. 지도 끝이거나 이웃 땅의 이름표를 가리면 위, 그다음은 오른쪽에
func _meet_px(pid: String) -> Vector2:
	var r := _label_rect(pid)
	var bob := Vector2(0.0, sin(_t * 2.4) * 3.0)
	var left := Vector2(r.position.x - 20.0, r.get_center().y)
	var over := Vector2(maxf(r.position.x + 22.0, 24.0), r.position.y - 23.0)
	for c in [left, over, Vector2(r.end.x + 20.0, r.get_center().y)]:
		if c.x >= 24.0 and not _on_label(c, pid):
			return c + bob
	return (over if r.position.x < 44.0 else left) + bob


## 그 자리의 도장이 다른 땅의 이름표를 가리는지
func _on_label(c: Vector2, except: String) -> bool:
	for q in _lab:
		if q != except and (_lab[q] as Rect2).grow(17.0).has_point(c):
			return true
	return false


func _pick_meet(pos: Vector2) -> String:
	for m in w.meets:
		if _meet_shown(m.at) and pos.distance_to(_meet_px(m.at)) < 26.0:
			return m.id
	return ""


## 가까이 들여다보는 도시는 이름표가 없으니 옆 칸의 단추로만
func _meet_shown(pid: String) -> bool:
	return targets.is_empty() and w.provs.has(pid) and not (pid == selected and far_k() <= 0.12)


func _pick(pos: Vector2) -> String:
	var best := ""
	var bd := 1.0
	for pid in w.provs:
		var r := _city_px(pid)
		var d: Vector2 = (pos - prov_px(pid)) / Vector2(maxf(r.x * 1.15, 52.0), maxf(r.y * 1.15, 44.0))
		# 이름표도 누를 수 있다
		var lb := _label_rect(pid)
		var v := d.length()
		if lb.has_point(pos):
			v = minf(v, 0.5)
		if v < bd:
			bd = v
			best = pid
	return best


## 가까이 본 도시의 명물 이름표 위인가(우리 땅이 아니어도 볼 수 있다)
func _pick_sight(pos: Vector2) -> bool:
	return selected != "" and far_k() <= 0.12 and targets.is_empty() and _sight_r.has_point(pos)


## 가까이 본 도시의 터 번호(없으면 −1). 우리 땅만.
func _pick_lot(pos: Vector2) -> int:
	if selected == "" or far_k() > 0.12 or not cities.has(selected) or not targets.is_empty():
		return -1
	if not w.is_mine(selected):
		return -1
	var best := -1
	var bd := 46.0 * clampf(NEAR_D / cam_d, 0.5, 1.8)
	for i in _lot_count(selected):
		var c: Vector2 = px(cities[selected].slot_center(i))
		var t: Vector2 = px(cities[selected].slot_top(i))
		var d := minf(pos.distance_to(c), pos.distance_to(t))
		if d < bd:
			bd = d
			best = i
	return best


func _lot_count(pid: String) -> int:
	var p: Dictionary = w.provs[pid]
	return maxi(int(p.slots), (p.builds as Array).size())


func _get_tooltip(at_position: Vector2) -> String:
	var mt := _pick_meet(at_position)
	if mt != "":
		var d := Encounters.meet(mt)
		return "기연 「%s」 — %s\n%d달 안에 떠난다. 할 일을 쓰지 않는다." % [d.get("title", ""), d.get("sign", ""), Encounters.left(w, Encounters.find_open(w, mt))]
	if _pick_sight(at_position):
		return "명물 「%s」 — 눌러서 들여다본다" % Rules.sight(w, selected).get("name", "")
	var l := _pick_lot(at_position)
	if l < 0:
		return ""
	var p: Dictionary = w.provs[selected]
	if l < p.builds.size():
		var k: String = p.builds[l]
		return "%s — %s" % [Rules.fac(w, k).get("name", k), Rules.fac_effect(w, selected, k)]
	if not p.project.is_empty() and p.project.kind != "expand" and l == p.builds.size():
		return "%s 짓는 중 — %d달 뒤 끝남" % [Rules.fac(w, p.project.kind).get("name", ""), int(p.project.left)]
	return "빈 터 — 눌러서 시설을 짓는다"


# ------------------------------------------------------------------ 덧그리기
func _draw() -> void:
	if w == null or not _built:
		return
	_layout_labels()          # 도시 이름표의 자리부터: 강과 산의 이름이 그 자리를 피해 앉는다
	var fk := far_k()
	_lay_names()
	if fk > 0.35:
		_draw_regions((fk - 0.35) / 0.65)
	if fk > 0.15:
		_draw_waters(clampf((fk - 0.15) / 0.2, 0.0, 1.0))
	if fk > 0.35:
		_draw_names(clampf((fk - 0.35) / 0.35, 0.0, 1.0))
	_draw_road_names(clampf(fk * 2.0, 0.0, 1.0))
	for pid in w.provs:
		_draw_ring(pid)
	for pid in w.provs:
		if pid != selected or fk > 0.12:
			_draw_label(pid)
	if selected != "" and fk <= 0.12:
		_draw_lots(selected)
		_draw_sight(selected)
		_draw_city_title(selected)
	_draw_burns()
	if fk > 0.2:
		_draw_omens(clampf((fk - 0.2) / 0.3, 0.0, 1.0))
		_draw_lord_way(clampf((fk - 0.2) / 0.3, 0.0, 1.0))
	_draw_chu_army()
	_draw_meets()
	_draw_stamps()
	_draw_notes()
	_draw_mini()
	_legend.clear()
	if wide_k() > 0.5 and targets.is_empty():
		_draw_legend(clampf((wide_k() - 0.5) / 0.4, 0.0, 1.0))


## 고장의 이름(옛 지도에서만. 온 천하의 지도에는 나라 이름을 쓴다)
func _draw_regions(a: float) -> void:
	var f: Font = Game.font_title
	if MapTerrain.big():
		return
	for r in w.scen.get("map", {}).get("regions", []):
		var s := int(104.0 * clampf(_ppu() / 9.0, 0.62, 1.25)) if MapTerrain.big() else 104
		var ts := f.get_string_size(r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, s)
		var q := MapTerrain.pos3([r[1], r[2]])
		draw_string(f, px(q) - Vector2(ts.x / 2, -s * 0.35), r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(Game.INK, 0.13 * a))


## 강과 산의 이름: 옛 지도처럼 물줄기 곁에 푸르게, 산에는 흐린 먹으로
const PEAKS := ["진령", "태항산", "태산", "농산", "민산", "대별산", "대파산"]          # 이름을 적는 산줄기


func _draw_waters(a: float) -> void:
	if not MapTerrain.big():
		return
	var wide := wide_k()
	var f: Font = Game.font_brush if wide < 0.6 else Game.font_title          # 작게 쓰면 붓글씨의 '장강'이 '창강'으로 읽힌다
	var sz := int(lerpf(34.0, 27.0, wide))
	for r in terrain._rivers:
		if float(r.w) < 0.75 and wide > 0.35:
			continue
		var name := String(r.name).get_slice("(", 0)
		# 화면 안에 드는 마디 가운데 도시에서 먼 곳
		var best := Vector2.INF
		var far := 0.0
		for i in range(4, r.pts.size() - 4, 5):
			var q: Vector2 = r.pts[i]
			if absf(q.x) > MapTerrain.W * 0.5 - 10.0 or absf(q.y) > MapTerrain.H * 0.5 - 10.0 or terrain.shore(q.x, q.y) < 0.5:
				continue
			var at := px(Vector3(q.x, 0.0, q.y))
			if not Rect2(90, 60, size.x - 180.0, size.y - 120.0).has_point(at) or _taken(Rect2(at - Vector2(50, 40), Vector2(100, 44))):
				continue
			var near := 1e9
			for pid in cities:
				var c: Vector3 = cities[pid].position
				near = minf(near, Vector2(c.x, c.z).distance_to(q))
			if near > far + 1.5:
				far = near
				best = at
		if best != Vector2.INF and far > 11.0:
			_ctext(best + Vector2(0, -10), name, sz, Color(0.12, 0.30, 0.40, 0.92 * a), f)
	var tf: Font = Game.font_title
	# 길 이름(잔도·옛길·관문)이 적히는 자리는 비워 둔다
	var said := []
	for r in w.roads:
		if r.kind in ["plank", "old", "pass"]:
			said.append(_road_mid(r, -1.0) + (Vector2(60, 0) if r.kind == "plank" else (Vector2(-30, 0) if r.kind == "old" else Vector2(0, 40))))
	for m in w.scen.get("map", {}).get("ridges", []):
		if m.name in PEAKS:
			var L: int = m.pts.size()
			for i in [L / 2, L / 4, L * 3 / 4]:
				var q := MapTerrain.pos3(m.pts[clampi(i, 0, L - 1)])
				q.z = clampf(q.z, 9.0 - MapTerrain.H * 0.5, MapTerrain.H * 0.5 - 9.0)
				var at := px(q) + Vector2(0, 8)
				var tw := tf.get_string_size(m.name, HORIZONTAL_ALIGNMENT_LEFT, -1, sz - 6).x
				if said.any(func(s): return absf(s.x - at.x) < tw * 0.5 + 62.0 and absf(s.y - at.y) < 30.0):
					continue
				if not _taken(Rect2(at - Vector2(tw * 0.5 + 4.0, sz - 4.0), Vector2(tw + 8.0, sz + 2.0))):
					_ctext(at, m.name, sz - 6, Color(0.17, 0.14, 0.12, 0.86 * a), tf)
					break
	for l in terrain._lakes:
		if wide < 0.5:
			var q: Vector2 = l.pts[l.pts.size() / 2]
			_ctext(px(Vector3(q.x, 0, q.y)) + Vector2(0, 8), String(l.name), sz - 9, Color(0.16, 0.33, 0.42, 0.8 * a), f)


## 도시 이름표나 도시가 이미 있는 자리인가
func _taken(r: Rect2) -> bool:
	for pid in _lab:
		if r.intersects(_lab[pid]):
			return true
	for x in _name_rects:
		if r.intersects(x):
			return true
	return not _mini_hidden() and _mini != null and r.intersects(_mini_rect().grow_side(SIDE_TOP, 40.0))


# ------------------------------------------------------------------ 작은 지도
const MINI := Vector2(276.0, 199.0)


func _mini_rect() -> Rect2:
	return Rect2(size - MINI - Vector2(14.0, 14.0), MINI)


## 밑그림: 뭍의 높낮이와 물(한 번만)
func _mini_prepare() -> void:
	_mini = null
	if not MapTerrain.big():
		return
	var mw := int(MINI.x)
	var mh := int(MINI.y)
	var img := Image.create(mw, mh, false, Image.FORMAT_RGB8)
	for y in mh:
		for x in mw:
			var wx := (x / (mw - 1.0) - 0.5) * MapTerrain.W
			var wz := (y / (mh - 1.0) - 0.5) * MapTerrain.H
			var m := terrain._sample(terrain.mount, wx, wz)
			var c := Color(0.90, 0.855, 0.745).lerp(Color(0.56, 0.54, 0.45), clampf(m * 1.6, 0.0, 0.85))
			var d := terrain.shore(wx, wz)
			if d < 0.0:
				c = Color(0.52, 0.66, 0.70).lerp(Color(0.38, 0.54, 0.60), clampf(-d / 12.0, 0.0, 1.0))
			elif terrain.height(wx, wz) < -0.12:
				c = Color(0.36, 0.53, 0.60)
			img.set_pixel(x, y, c)
	_mini = ImageTexture.create_from_image(img)


## 작은 지도 위의 자리 → 땅 위의 자리
func _mini_at(pos: Vector2) -> Vector3:
	var r := _mini_rect()
	var k := (pos - r.position) / r.size
	return Vector3((clampf(k.x, 0.02, 0.98) - 0.5) * MapTerrain.W, 0.0, (clampf(k.y, 0.03, 0.98) - 0.5) * MapTerrain.H)


func _mini_wide_btn() -> Rect2:
	var r := _mini_rect()
	return Rect2(Vector2(r.position.x, r.end.y - 32.0 if _mini_hidden() else r.position.y - 36.0), Vector2(r.size.x * 0.5 - 3.0, 32.0))


func _mini_home_btn() -> Rect2:
	var b := _mini_wide_btn()
	return Rect2(b.position + Vector2(b.size.x + 6.0, 0), b.size)


func _mini_input(event: InputEvent) -> bool:
	if _mini == null or not targets.is_empty() and event is InputEventMouseMotion and not _mini_drag:
		return false
	if event is InputEventMouseMotion and _mini_drag:
		goal_t = _mini_at(event.position)
		_keep_rest()
		return true
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return false
	if not event.pressed:
		if _mini_drag:
			_mini_drag = false
			return true
		return false
	var on := _mini_rect().has_point(event.position) and not _mini_hidden()
	var wide := _mini_wide_btn().has_point(event.position)
	var home := _mini_home_btn().has_point(event.position)
	if not on and not wide and not home:
		return false
	Game.sfx("ui_ok", -8.0)
	if selected != "" and targets.is_empty():
		back_clicked.emit()
	if wide:
		go_wide()
	elif home:
		go_home()
	else:
		_tour.clear()
		_mini_drag = true
		goal_t = _mini_at(event.position)
		goal_d = clampf(goal_d, _over_d() * 0.62, _over_d())
		_keep_rest()
	return true


func _draw_mini() -> void:
	if _mini == null or far_k() < 0.12:
		return
	# 온 천하를 보는 동안에는 큰 지도가 곧 그 지도다(강동을 가리지 않게 단추만)
	if not _mini_hidden():
		_draw_mini_map()
	for b in [[_mini_wide_btn(), "온 천하", wide_k() > 0.9], [_mini_home_btn(), "앞줄", _rest.is_empty()]]:
		_plate.bg_color = Game.INK if b[2] else Color(Game.PAPER, 0.96)
		_plate.border_color = Game.INK
		_plate.set_border_width_all(2)
		_plate.set_corner_radius_all(3)
		_plate.shadow_color = Color(0, 0, 0, 0.22)
		_plate.shadow_size = 3
		draw_style_box(_plate, b[0])
		var ts := Game.font_bold.get_string_size(b[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		draw_string(Game.font_bold, b[0].position + Vector2((b[0].size.x - ts) * 0.5, 23.0), b[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Game.PAPER if b[2] else Game.INK)


func _mini_hidden() -> bool:
	return wide_k() > 0.8


func _draw_mini_map() -> void:
	var r := _mini_rect()
	_plate.bg_color = Color(Game.PAPER, 0.96)
	_plate.border_color = Game.INK
	_plate.set_border_width_all(2)
	_plate.set_corner_radius_all(3)
	_plate.shadow_color = Color(0, 0, 0, 0.22)
	_plate.shadow_size = 6
	draw_style_box(_plate, r.grow(4.0))
	draw_texture_rect(_mini, r, false)
	if _terr_tex != null:
		draw_texture_rect(_terr_tex, r, false, Color(1, 1, 1, 0.72))
	for pid in w.provs:
		var q: Array = MapTerrain.prov_pos(w, pid)
		var c := r.position + Vector2(float(q[0]), float(q[1])) * r.size
		var mine := w.is_mine(pid)
		var h := 4.5 if mine else 3.5
		draw_rect(Rect2(c - Vector2(h, h), Vector2(h, h) * 2.0), Game.PAPER)
		draw_rect(Rect2(c - Vector2(h - 1.5, h - 1.5), Vector2(h - 1.5, h - 1.5) * 2.0), Color(w.factions[w.provs[pid].owner].color).darkened(0.12))
	if not w.chu_army.is_empty() and w.provs.has(w.chu_army.at):
		var q: Array = MapTerrain.prov_pos(w, w.chu_army.at)
		var c := r.position + Vector2(float(q[0]), float(q[1])) * r.size
		var k := fposmod(_t * 0.7, 1.0)
		draw_arc(c, 6.0 + 7.0 * k, 0, TAU, 24, Color(Game.INK, 0.8 * (1.0 - k)), 2.0, true)
		draw_circle(c, 6.0, Game.INK)
		draw_circle(c, 4.0, Color(w.factions["chu"].color).lightened(0.25))
	# 지금 보고 있는 곳
	var pts := PackedVector2Array()
	for e in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0)]:
		var sp: Vector2 = e * Vector2(vp.size)
		var o := cam.project_ray_origin(sp)
		var dir := cam.project_ray_normal(sp)
		var hit := o + dir * (o.y / maxf(0.001, -dir.y))
		var k2 := Vector2(clampf(hit.x / MapTerrain.W + 0.5, 0.0, 1.0), clampf(hit.z / MapTerrain.H + 0.5, 0.0, 1.0))
		pts.append(r.position + k2 * r.size)
	draw_polyline(pts, Color(Game.PAPER, 0.9), 4.0, true)
	draw_polyline(pts, Game.HAN, 2.0, true)


func _text(p: Vector2, s: String, sz: int, col: Color, f: Font = null, outline := true) -> void:
	if f == null:
		f = Game.font_bold
	if outline:
		draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 7, Color(Game.PAPER, 0.88 * col.a))
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func _ctext(p: Vector2, s: String, sz: int, col: Color, f: Font = null) -> void:
	if f == null:
		f = Game.font_bold
	var ts := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz)
	_text(p - Vector2(ts.x / 2, 0), s, sz, col, f)


func _name_k() -> float:
	return clampf(_ppu() / 5.0, 1.0, 1.3)


## 큰 나라 이름과 나라 목록이 화면에서 차지하는 자리(강과 산의 이름이 비켜 앉는다)
func _lay_names() -> void:
	_name_rects.clear()
	var mini := _mini_rect().grow_side(SIDE_TOP, 40.0).grow(6.0) if _mini != null and not _mini_hidden() else Rect2()
	for x in _names:
		var sz: float = x.sz * _name_k()
		var r := Rect2(px(x.at) - Vector2(sz * 0.5 * x.text.length(), sz * 0.56), Vector2(sz * x.text.length(), sz * 1.12))
		x["off"] = false
		if mini.has_area() and r.intersects(mini):          # 작은 지도에 걸리면 그 나라 땅 안에서 옆이나 위로 비킨다
			x["off"] = true
			for q in [Vector2(mini.position.x - r.size.x, r.position.y), Vector2(r.position.x, mini.position.y - r.size.y)]:
				var g := _ground(q + r.size * 0.5)
				var o := _own_at(Vector2(g.x, g.z))
				if o != 255 and _own_ids[o] == x.f:
					r.position = q
					x["off"] = false
					break
		x["r"] = r
		if not x.off:
			_name_rects.append(r)
	if wide_k() > 0.5:
		_name_rects.append(Rect2(12, 12, LEG_W, LEG_H * w.factions.keys().filter(func(f): return not w.provs_of(f).is_empty()).size() + 14.0))


## 땅 위에 크게 쓴 나라 이름: 그 나라의 색(밝은 색은 짙게)에 종이빛 테두리
func _draw_names(a: float) -> void:
	var f: Font = Game.font_title
	for x in _names:
		if x.off:
			continue
		var sz := int(x.sz * _name_k())
		var c := Color(w.factions[x.f].color)
		var lum := c.srgb_to_linear().get_luminance()
		if lum > 0.16:
			c = c.darkened(clampf((lum - 0.16) * 1.3 + 0.12, 0.0, 0.58))
		var ts := f.get_string_size(x.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz)
		var q: Vector2 = x.r.get_center() + Vector2(-ts.x * 0.5, sz * 0.36)
		draw_string_outline(f, q, x.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, int(sz * 0.2), Color(Game.PAPER, 0.80 * a))
		draw_string(f, q, x.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(c, a))


## 온 천하를 볼 때 왼쪽 위의 나라 목록: 색 · 이름 · 임금 · 땅의 수 · 우리와의 사이. 줄에 올리면 그 나라의 도시에 고리가 선다
const LEG_W := 244.0
const LEG_H := 27.0


func _draw_legend(a: float) -> void:
	_legend.clear()
	var fs := w.factions.keys().filter(func(f): return w.alive(f) and not w.provs_of(f).is_empty())
	fs.sort_custom(func(x, y): return x == w.player if (x == w.player) != (y == w.player) else w.provs_of(x).size() > w.provs_of(y).size())
	var r := Rect2(12, 12, LEG_W, LEG_H * fs.size() + 14.0)
	_plate.bg_color = Color(Game.PAPER, 0.93 * a)
	_plate.border_color = Color(Game.INK, a)
	_plate.set_border_width_all(2)
	_plate.set_corner_radius_all(3)
	_plate.shadow_color = Color(0, 0, 0, 0.2 * a)
	_plate.shadow_size = 4
	draw_style_box(_plate, r)
	var y := r.position.y + 7.0
	for f in fs:
		var row := Rect2(r.position.x + 4.0, y, LEG_W - 8.0, LEG_H)
		if a > 0.9:
			_legend.append([f, row])
		if f == hover_nation:
			draw_rect(row, Color(Game.GOLD, 0.28))
		var c := Color(w.factions[f].color)
		var sw := Rect2(row.position + Vector2(5, 4), Vector2(46, 19))
		draw_rect(sw, Color(c, a))
		draw_rect(sw, Color(Game.INK, 0.6 * a), false, 1.0)
		var nm := w.nick(f)
		var ns := Game.font_bold.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		draw_string(Game.font_bold, sw.position + Vector2((46.0 - ns) * 0.5, 15.5), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(Game.over(c), a))
		draw_string(Game.font_bold, row.position + Vector2(60, 20), w.lord_text(f), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(Game.INK, a))
		var tag := "우리" if f == w.player else "싸움" if w.at_war(f, w.player) else ""
		if tag != "":
			draw_string(Game.font_bold, row.position + Vector2(138, 20), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(Game.HAN if tag == "싸움" else Color("#2F6F62"), a))
		var cnt := "%d곳" % w.provs_of(f).size()
		draw_string(Game.font_bold, row.position + Vector2(LEG_W - 16.0 - Game.font_bold.get_string_size(cnt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x, 20), cnt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(Game.INK2, a))
		y += LEG_H


func _pick_nation(pos: Vector2) -> String:
	for x in _legend:
		if x[1].has_point(pos):
			return x[0]
	return ""


func _road_mid(r: Dictionary, t: float = 0.5) -> Vector2:
	for l in terrain._roads_px:
		if w.roads[l.i] == r:
			var q: Vector2 = l.pts[int(l.pts.size() * (t if t >= 0.0 else float(l.get("gate", 0.52))))]
			return px(Vector3(q.x, terrain.height(q.x, q.y) + 0.6, q.y))
	return Vector2.ZERO


func _draw_road_names(a: float) -> void:
	if a <= 0.02:
		return
	for r in w.roads:
		match String(r.kind):
			"plank":
				var m := _road_mid(r)
				if r.state != "open":
					draw_line(m + Vector2(-11, -11), m + Vector2(11, 11), Color(Game.HAN, a), 5.0, true)
					draw_line(m + Vector2(-11, 11), m + Vector2(11, -11), Color(Game.HAN, a), 5.0, true)
					_text(m + Vector2(18, 8), "잔도 끊김", 21, Color(Game.HAN, a))
				else:
					_text(m + Vector2(14, 8), "잔도", 21, Color(0.45, 0.28, 0.16, a))
			"old":
				_text(_road_mid(r) + Vector2(-52, 6), "옛길", 21, Color(Game.INK2, a))
			"ford":
				if far_k() < 0.7:
					_text(_road_mid(r) + Vector2(10, -6), "나루", 20, Color(Game.INK2, a))
			"pass":
				_ctext(_road_mid(r, -1.0) + Vector2(0, 40), r.get("name", ""), 21, Color(Game.INK2, a))


## 고리: 고른 땅·고를 수 있는 땅·가리킨 땅을 도시 둘레 땅바닥에 그린다
func _draw_ring(pid: String) -> void:
	var col := Color.TRANSPARENT
	var wd := 3.0
	var rad := 7.4
	if pid in targets:
		var pulse := 0.5 + 0.5 * sin(_t * 6.0)
		col = Color(Game.GOLD, 0.95)
		wd = 5.0
		rad = 7.5 + pulse * 0.4
	elif pid == selected:
		if far_k() < 0.12:
			return
		col = Game.HAN
		wd = 4.5
	elif pid == hover:
		col = Color(Game.INK, 0.55)
	elif hover_nation != "" and w.owner(pid) == hover_nation:
		col = Color(Game.GOLD, 0.95)
		wd = 5.0
	if col.a <= 0.01:
		return
	var c: Vector3 = cities[pid].position
	var pts := PackedVector2Array()
	for i in 49:
		var a := TAU * i / 48.0
		var q := c + Vector3(cos(a) * rad, 0.15, sin(a) * rad * 0.94 + 0.4)
		pts.append(px(q))
	draw_polyline(pts, col, wd, true)


## 이름표 자리: 도시 위쪽에 놓되, 서로 겹치면 옆으로 비키고 화면 밖으로 나가지 않는다
var _lab := {}
var _lab_off := {}          # 작은 지도에 가려져 적지 않는 것
var _lab_key := Vector4.INF


func _layout_labels() -> void:
	var key := Vector4(cam_t.x, cam_t.z, cam_d, size.x * 10000.0 + size.y)
	if key == _lab_key and not _lab.is_empty():
		return
	_lab_key = key
	_lab.clear()
	var f: Font = Game.font_bold
	var small := _compact()
	for pid in w.provs:
		var p: Dictionary = w.provs[pid]
		var wd := 0.0
		var ht := 40.0
		if small:
			wd = _block_w(p.owner, 17) + 14.0 + f.get_string_size(p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 7.0
			ht = 31.0
		else:
			var ns := f.get_string_size(p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
			var ts := f.get_string_size(_troop_text(p), HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
			wd = _block_w(p.owner, 21) + 14.0 + ns + 9.0 + ts + 10.0
		var c: Vector3 = cities[pid].position
		var a := px(c + Vector3(0, 0.6, -4.4)) - Vector2(0, 8.0 if not small else 3.0)
		_lab[pid] = Rect2(Vector2(a.x - wd * 0.5, a.y - ht), Vector2(wd, ht))
	var ids: Array = _lab.keys()
	for it in 6:
		var hit := false
		for i in ids.size():
			for j in range(i + 1, ids.size()):
				var ra: Rect2 = _lab[ids[i]].grow(3.0)
				var rb: Rect2 = _lab[ids[j]].grow(3.0)
				if not ra.intersects(rb):
					continue
				hit = true
				var o := ra.intersection(rb).size
				var dir := 1.0 if ra.get_center().x > rb.get_center().x else -1.0
				if o.x < 90.0:
					_lab[ids[i]].position.x += dir * o.x * 0.5
					_lab[ids[j]].position.x -= dir * o.x * 0.5
				else:
					var dy := 1.0 if ra.get_center().y > rb.get_center().y else -1.0
					_lab[ids[i]].position.y += dy * o.y * 0.5
					_lab[ids[j]].position.y -= dy * o.y * 0.5
		if not hit:
			break
	if far_k() > 0.5:
		for pid in ids:
			# 도시가 화면 안에 있을 때만 이름표를 안으로 들인다(넓은 지도에서는 화면 밖의 땅이 많다)
			if MapTerrain.big() and not Rect2(Vector2.ZERO, size).grow(20.0).has_point(prov_px(pid)):
				continue
			_lab[pid].position.x = clampf(_lab[pid].position.x, 8.0, size.x - _lab[pid].size.x - 8.0)
	# 작은 지도에 걸리는 이름표: 도시까지 가려지면 적지 않고, 도시가 보이면 옆으로 비킨다(반쯤 잘린 글자가 남지 않게)
	_lab_off.clear()
	if _mini != null and not _mini_hidden():
		var mr := _mini_rect().grow_side(SIDE_TOP, 40.0)
		for pid in ids:
			if not mr.intersects(_lab[pid]):
				continue
			if prov_px(pid).x > mr.position.x - 10.0:
				_lab_off[pid] = true
			else:
				_lab[pid].position.x = mr.position.x - _lab[pid].size.x - 5.0


## 온 천하를 볼 때는 이름표를 작게(인장과 이름만)
func _compact() -> bool:
	return MapTerrain.big() and _ppu() < 7.2


static func _troop_text(p: Dictionary) -> String:
	var t := int(p.troops)
	return ("%.1f만" % (t / 10000.0)) if t >= 10000 else Rules.fmt(t)


func _label_rect(pid: String) -> Rect2:
	if not _built or not cities.has(pid):
		return Rect2()
	_layout_labels()
	return _lab.get(pid, Rect2())


## 이름표 앞머리의 나라 칸 너비
func _block_w(fid: String, sz: int) -> float:
	return Game.font_bold.get_string_size(w.nick(fid), HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x + sz * 0.62


## 나라 칸: 그 나라의 색 바탕에 이름. 우리 이름표는 바탕이 모두 우리 색이라 칸을 뒤집는다
func _draw_block(r: Rect2, fid: String, sz: int, mine: bool) -> void:
	var c := Color(w.factions[fid].color)
	draw_rect(r, Game.PAPER if mine else c)
	var ts := Game.font_bold.get_string_size(w.nick(fid), HORIZONTAL_ALIGNMENT_LEFT, -1, sz)
	var ink := c.darkened(0.5) if mine and Game.over(c) == Game.INK else c if mine else Game.over(c)
	draw_string(Game.font_bold, Vector2(r.position.x + (r.size.x - ts.x) * 0.5, r.get_center().y + sz * 0.36), w.nick(fid), HORIZONTAL_ALIGNMENT_LEFT, -1, sz, ink)


## 이름표: 나라 · 이름 · 병사 · 칸 점(지은 것 ●, 짓는 중 ◐, 빈 터 ○). 우리 땅은 이름표 전체가 우리 색이다
func _draw_label(pid: String) -> void:
	var p: Dictionary = w.provs[pid]
	var mine: bool = p.owner == w.player
	var fc := Color(w.factions[p.owner].color)
	var f: Font = Game.font_bold
	var nm: String = p.name
	var ns := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 30)
	var r := _label_rect(pid)
	if _lab_off.has(pid) or not r.intersects(Rect2(Vector2(-40, -40), size + Vector2(80, 80))):
		return
	if _compact():
		_draw_label_small(pid, r, fc, mine)
		return
	_plate.bg_color = Color(fc, 0.97) if mine else Color(Game.PAPER, 0.95)
	_plate.border_color = Game.GOLD if pid == selected else (Game.INK if mine else fc.darkened(0.22))
	_plate.set_border_width_all(4 if pid == selected else (2 if mine else 3))
	_plate.set_corner_radius_all(4)
	_plate.shadow_color = Color(0, 0, 0, 0.16)
	_plate.shadow_size = 4
	draw_style_box(_plate, r)
	var bw := _block_w(p.owner, 21)
	_draw_block(Rect2(r.position + Vector2(5, 5), Vector2(bw, 30)), p.owner, 21, mine)
	var ink := Game.over(fc) if mine else Game.INK
	draw_string(f, r.position + Vector2(bw + 13, 31), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, ink)
	draw_string(f, r.position + Vector2(bw + 13 + ns.x + 8, 30), _troop_text(p), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, ink if mine else Game.INK2)
	var ax := r.get_center().x
	if p.offmap:
		_ctext(Vector2(ax, r.end.y + 22), "멀리 동쪽", 19, Game.INK3)
		return
	if mine:
		# 칸 점
		var n := int(p.slots)
		var building: bool = not p.project.is_empty() and p.project.kind != "expand"
		var x0 := ax - (n - 1) * 8.5
		for i in n:
			var q := Vector2(x0 + i * 17.0, r.end.y + 10.0)
			draw_circle(q, 7.5, Color(Game.PAPER, 0.9))
			if i < p.builds.size():
				draw_circle(q, 5.5, Game.INK)
			elif i == p.builds.size() and building:
				draw_arc(q, 5.0, 0, TAU, 18, Game.HAN, 2.0, true)
				draw_circle(q, 2.6, Game.HAN)
			else:
				draw_arc(q, 5.0, 0, TAU, 18, Color(Game.INK, 0.75), 1.8, true)


func _draw_label_small(pid: String, r: Rect2, fc: Color, mine: bool) -> void:
	var f: Font = Game.font_bold
	_plate.bg_color = Color(fc, 0.97) if mine else Color(Game.PAPER, 0.95)
	_plate.border_color = Game.GOLD if pid == selected else (Game.INK if mine else fc.darkened(0.22))
	_plate.set_border_width_all(3 if pid == selected or not mine else 2)
	_plate.set_corner_radius_all(3)
	_plate.shadow_color = Color(0, 0, 0, 0.14)
	_plate.shadow_size = 3
	draw_style_box(_plate, r)
	var o: String = w.provs[pid].owner
	var bw := _block_w(o, 17)
	_draw_block(Rect2(r.position + Vector2(4, 4), Vector2(bw, 23)), o, 17, mine)
	draw_string(f, r.position + Vector2(bw + 9, 23.5), w.provs[pid].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Game.over(fc) if mine else Game.INK)


## 시설 하나가 한 달에 내는 것(이름 옆 작은 글씨): [글, 색]
func _yield_text(pid: String, kind: String) -> Array:
	match kind:
		"farm":
			return ["+" + Rules.fmt(int(Rules.farm_unit(w, pid))), Color("#9AD3BC")]
		"market":
			return ["+" + Rules.fmt(int(Rules.market_unit(w, pid))), Color("#EBC866")]
		"barracks":
			if Rules.troop_income(w, pid) <= 0:
				return ["쉼", Color("#B9AE9C")]
			return ["+" + Rules.fmt(int(round(Rules.barracks_unit(w, pid) / 100.0) * 100)), Color("#F59A8C")]
	return ["", Color.WHITE]


## 가까이 본 도시: 터마다 이름과 한 달 소출, 빈 터에는 '짓기'
func _draw_lots(pid: String) -> void:
	var p: Dictionary = w.provs[pid]
	var mine := w.is_mine(pid)
	var n := _lot_count(pid) if mine else (p.builds as Array).size()
	var building: bool = not p.project.is_empty() and p.project.kind != "expand"
	var f: Font = Game.font_bold
	for i in n:
		var c: Vector2 = px(cities[pid].slot_top(i))
		var on := i == hover_lot
		var glyph := "＋"
		var name := "짓기"
		var extra := ["", Color.WHITE]
		var bg := Color(Game.PAPER, 0.92)
		var fg := Game.INK2
		var bd := Game.INK3
		if i < p.builds.size():
			var fd := Rules.fac(w, p.builds[i])
			glyph = fd.get("seal", "?")
			name = fd.get("name", "")
			if mine:
				extra = _yield_text(pid, p.builds[i])
			bg = Color(Game.INK, 0.86)
			fg = Game.PAPER
			bd = Game.INK
		elif i == p.builds.size() and building:
			var fd2 := Rules.fac(w, p.project.kind)
			glyph = "工"
			name = "%s %d달" % [fd2.get("name", ""), int(p.project.left)]
			fg = Game.HAN
			bd = Game.HAN
		if on:
			bg = Game.HAN
			fg = Game.PAPER
			bd = Game.HAN
		var ts := f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 21)
		var gs := Game.font_title.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 23)
		var es := f.get_string_size(extra[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		var wd := gs.x + ts.x + 26.0 + (es + 8.0 if extra[0] != "" else 0.0)
		var r := Rect2(c - Vector2(wd * 0.5, 17.0), Vector2(wd, 34.0))
		_plate.bg_color = bg
		_plate.border_color = bd
		_plate.set_border_width_all(2)
		_plate.set_corner_radius_all(4)
		_plate.shadow_size = 3
		draw_style_box(_plate, r)
		draw_string(Game.font_title, r.position + Vector2(8, 25.5), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, fg)
		draw_string(f, r.position + Vector2(14 + gs.x, 24.5), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, fg)
		if extra[0] != "":
			draw_string(f, r.position + Vector2(22 + gs.x + ts.x, 24.0), extra[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, extra[1] if not on else Game.PAPER)


## 명물의 이름표: 쇠붙이 빛 바탕에 한자 도장과 이름
func _draw_sight(pid: String) -> void:
	_sight_r = Rect2()
	if not cities[pid].has_sight():
		return
	var s := Rules.sight(w, pid)
	var f: Font = Game.font_bold
	var c: Vector2 = px(cities[pid].sight_top())
	var glyph := String(s.get("seal", "名"))
	var name := String(s.get("name", ""))
	var ts := f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
	var gs := Game.font_title.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
	var wd := gs.x + ts.x + 30.0
	c.x = clampf(c.x, wd * 0.5 + 8.0, size.x - wd * 0.5 - 8.0)
	_sight_r = Rect2(c - Vector2(wd * 0.5, 19.0), Vector2(wd, 38.0))
	_plate.bg_color = Game.HAN if hover_sight else Color(0.36, 0.27, 0.11, 0.94)
	_plate.border_color = Game.GOLD
	_plate.set_border_width_all(2)
	_plate.set_corner_radius_all(4)
	_plate.shadow_size = 4
	draw_style_box(_plate, _sight_r)
	draw_string(Game.font_title, _sight_r.position + Vector2(9, 28.0), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color("#F0D58A"))
	draw_string(f, _sight_r.position + Vector2(17 + gs.x, 27.0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Game.PAPER)


## 왼쪽 위 이름판: 도시 이름과 크기, 물러나는 법
func _draw_city_title(pid: String) -> void:
	var p: Dictionary = w.provs[pid]
	var bf: Font = Game.font_brush
	var o := Vector2(30, 78)
	draw_string_outline(bf, o, p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 78, 14, Color(Game.PAPER, 0.85))
	draw_string(bf, o, p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 78, Game.INK)
	var nw := bf.get_string_size(p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 78).x
	var f: Font = Game.font_bold
	var g := CityModel.grade_name(p)
	var gs := f.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var r := Rect2(o + Vector2(nw + 16, -40), Vector2(gs + 24, 38))
	_plate.bg_color = Color(w.factions[p.owner].color)
	_plate.set_border_width_all(0)
	_plate.set_corner_radius_all(3)
	_plate.shadow_size = 0
	draw_style_box(_plate, r)
	draw_string(f, r.position + Vector2(12, 27.5), g, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Game.over(_plate.bg_color))
	_text(Vector2(32, size.y - 22), "휠: 당기기·밀기   끌기: 옮기기   오른쪽 단추·Esc: 물러나기", 20, Game.INK2, Game.font_body)


## 쪽지: 살짝 떠오르며 나타났다가 흐려진다
func _draw_notes() -> void:
	var f: Font = Game.font_bold
	var at: String = _tour[0][0] if not _tour.is_empty() else ""
	var k := far_k()
	for nt in _notes:
		var age: float = _t - float(nt.t0)
		if age < 0.0 or not w.provs.has(nt.pid):
			continue
		var a := clampf(age / 0.2, 0.0, 1.0) * clampf((NOTE_LIFE - age) / 0.6, 0.0, 1.0)
		var rise := 14.0 * (1.0 - pow(1.0 - clampf(age / 0.5, 0.0, 1.0), 2.0))
		var r := Rect2(Vector2(nt.pos) + Vector2(0, 10.0 - rise), nt.size)
		if at != "":
			# 도시를 들르는 동안은 그 도시 것만, 도시 오른쪽에
			if nt.pid != at:
				continue
			var cr := _city_px(at)
			var c := prov_px(at)
			r.position = Vector2(minf(c.x + cr.x * 1.12 + 18.0, size.x - r.size.x - 16.0), clampf(c.y - r.size.y * 0.35, 90.0, size.y - r.size.y - 16.0))
		else:
			# 지도 전체 자리에 맞춘 쪽지라, 가까이 있을 때는 흐린다
			a *= smoothstep(0.55, 0.95, k)
			if a <= 0.01:
				continue
		_note_box.bg_color = Color(Game.PAPER, 0.95 * a)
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


## 완공 도장: 크게 내려와 새 집 위에 찍히고, 금빛 테두리가 잠시 번진다
func _draw_stamps() -> void:
	var f: Font = Game.font_title
	for st in _stamps:
		var age: float = _t - float(st.t0)
		if age < 0.0 or not w.provs.has(st.pid) or not cities.has(st.pid):
			continue
		var cc: Vector2 = px(cities[st.pid].slot_top(int(st.idx)))
		var land := clampf(age / 0.3, 0.0, 1.0)
		var s := 1.0 + 2.4 * pow(1.0 - land, 2.0)
		var a := clampf(age / 0.06, 0.0, 1.0) * clampf((STAMP_LIFE - age) / 0.8, 0.0, 1.0)
		if land >= 1.0:
			var k := clampf((age - 0.3) / 1.2, 0.0, 1.0)
			draw_arc(cc, 20.0 + 26.0 * k, 0, TAU, 32, Color(Game.GOLD, 0.9 * (1.0 - k)), 4.0, true)
		var hr := 17.0 * s
		var rr := Rect2(cc - Vector2(hr, hr), Vector2(hr, hr) * 2.0)
		draw_rect(rr, Color(Game.HAN, 0.95 * a))
		draw_rect(rr.grow(-3.0 * s), Color(Game.PAPER, 0.8 * a), false, maxf(1.0, 1.6 * s))
		var sz := int(24.0 * s)
		var ts := f.get_string_size(st.glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, sz)
		draw_string(f, cc + Vector2(-ts.x / 2.0, sz * 0.36), st.glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(Game.PAPER, a))


## 기연이 머무는 땅: 이름표 왼쪽(자리가 없으면 위)에 '奇' 도장이 천천히 떠오르내린다
func _draw_meets() -> void:
	var f: Font = Game.font_title
	var col := Color("#7A3B6B")
	for m in w.meets:
		if not _meet_shown(m.at):
			continue
		var c := _meet_px(m.at)
		var k := fposmod(_t * 0.6, 1.0)
		draw_arc(c, 19.0 + 13.0 * k, 0, TAU, 32, Color(col, 0.55 * (1.0 - k)), 3.0, true)
		var hot: bool = m.id == hover_meet
		draw_circle(c, 21.0 if hot else 19.0, Game.PAPER)
		draw_circle(c, 19.0 if hot else 17.0, Game.HAN if hot else col)
		var ts := f.get_string_size("奇", HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
		draw_string(f, c + Vector2(-ts.x / 2.0, 8.5), "奇", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Game.PAPER)


## 지금 패왕의 군대가 서 있는(걷고 있는) 화면 자리
func _lord_px() -> Vector2:
	var at: String = w.chu_army.at
	if _lord_k < 1.0 and _lord_line.size() > 1:
		var x := smoothstep(0.0, 1.0, _lord_k) * (_lord_line.size() - 1)
		var i := mini(int(x), _lord_line.size() - 2)
		var p := px(_lord_line[i].lerp(_lord_line[i + 1], x - i))
		return p.lerp(_lord_rest(at), smoothstep(0.82, 1.0, _lord_k))
	return _lord_rest(at)


## 머무는 땅에서는 도시 오른쪽 아래에(이름표를 가리지 않게)
func _lord_rest(at: String) -> Vector2:
	var r := _city_px(at)
	var c := prov_px(at) + Vector2(r.x + 26.0, r.y * 0.35 + 6.0)
	# 가까이 들여다볼 때는 성문 앞에(오른쪽 앞의 명물을 가리지 않게)
	c = c.lerp(px(cities[at].position + Vector3(0, 0.6, 5.0)), 1.0 - clampf(far_k() / 0.2, 0.0, 1.0))
	return Vector2(minf(c.x, size.x - 62.0), minf(c.y, size.y - 66.0))


## 패왕의 군대: 초나라 색 고리를 두른 얼굴과 군사 수
func _draw_chu_army() -> void:
	if w.chu_army.is_empty() or not cities.has(w.chu_army.at):
		return
	# 다른 도시를 가까이 들여다보는 동안 화면 밖에 있으면 그리지 않는다
	var here := prov_px(w.chu_army.at)
	var seen := _lord_k < 1.0 or Rect2(-60, -60, size.x + 120, size.y + 120).has_point(here)
	if _lord_face != null:
		_lord_face.visible = seen
	if not seen:
		return
	var c := _lord_px()
	var col := Color(w.factions["chu"].color)
	var pulse := 0.5 + 0.5 * sin(_t * 4.0)
	if _plan.get("act", "") == "attack" and w.is_mine(_plan.to):
		draw_circle(c, 40.0 + pulse * 5.0, Color(Game.HAN, 0.35))
	draw_circle(c, 36.0, Color(Game.INK, 0.92))
	draw_arc(c, 36.0, 0, TAU, 40, col, 4.0, true)
	if _lord_face != null:
		_lord_face.position = c - Vector2(29, 29)
	var f: Font = Game.font_bold
	var t := "%s %.1f만" % [w.cname(w.lord("chu")), int(w.chu_army.troops) / 10000.0]
	var ts := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	var r := Rect2(c + Vector2(-ts * 0.5 - 8.0, 34.0), Vector2(ts + 16.0, 27.0))
	_plate.bg_color = Color(Game.INK, 0.9)
	_plate.set_border_width_all(0)
	_plate.set_corner_radius_all(4)
	_plate.shadow_size = 0
	draw_style_box(_plate, r)
	draw_string(f, r.position + Vector2(8, 20.5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Game.PAPER)


## 다음 달 그가 갈 길: 이번에 걷는 만큼은 굵은 붓 화살, 그 너머 마음이 향하는 곳까지는 점. 우리를 치러 오면 붉다.
func _draw_lord_way(a: float) -> void:
	if not Hegemon.on(w) or _lord_k < 1.0:
		return
	var pl := _plan
	var peek := false
	if ghost.is_valid() and hover != "" and hover in targets:
		if _ghost_at != hover:
			_ghost_at = hover
			_ghost = ghost.call(hover)
		if not _ghost.is_empty():
			_way(_plan, a * 0.28)
			pl = _ghost
			peek = true
	_way(pl, a)
	if peek:
		var c := prov_px(hover) + Vector2(0, _city_px(hover).y + 30.0)
		var good: bool = pl.get("good", false)
		var f: Font = Game.font_bold
		var t := ("○ " if good else "× ") + String(pl.get("note", ""))
		var ts := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		var r := Rect2(Vector2(clampf(c.x - ts * 0.5 - 14.0, 8.0, size.x - ts - 36.0), minf(c.y, size.y - 52.0)), Vector2(ts + 28.0, 42.0))
		_plate.bg_color = Color("#2F6F62") if good else Color(Game.INK, 0.92)
		_plate.set_border_width_all(2)
		_plate.border_color = Game.PAPER
		_plate.set_corner_radius_all(5)
		_plate.shadow_size = 6
		draw_style_box(_plate, r)
		draw_string(f, r.position + Vector2(14, 30), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Game.PAPER)


func _way(pl: Dictionary, a: float) -> void:
	if not pl.get("act", "") in ["move", "attack", "home"]:
		return
	var at: String = w.chu_army.at
	var near: Array = [at] + (pl.path as Array)
	if near.back() != pl.to:
		near.append(pl.to)
	var hit: bool = pl.act == "attack" and w.is_mine(pl.to)
	var col := Game.HAN if hit else (Color("#2F6F62") if pl.act == "home" else Game.INK)
	# 마음이 향하는 곳까지의 나머지 길
	if pl.goal != pl.to:
		var ways := Hegemon.ways(w, pl.to)
		if ways.has(pl.goal):
			var far := _walk_line([pl.to] + (ways[pl.goal].path as Array))
			var step := 0.0
			for i in range(1, far.size()):
				var p0 := px(far[i - 1])
				var p1 := px(far[i])
				step += p0.distance_to(p1)
				if step >= 15.0:
					step = 0.0
					draw_circle(p1, 4.2, Color(Game.PAPER, 0.8 * a))
					draw_circle(p1, 3.0, Color(col, 0.85 * a))
	_brush(near, col, a)


## 땅에서 땅으로 가는 굵은 붓 화살. fat = 굵기의 몫
func _brush(ids: Array, col: Color, a: float, fat: float = 1.0) -> void:
	var line := _walk_line(ids)
	if line.size() < 2:
		return
	var pts := PackedVector2Array()
	for p in line:
		var q := px(p)
		if pts.is_empty() or q.distance_to(pts[-1]) > 2.0:
			pts.append(q)
	# 도시 둘레에서 시작하고 끝난다
	pts = _trim(pts, 34.0, 40.0)
	if pts.size() < 2:
		return
	var n := pts.size()
	for back in [true, false]:
		var w2 := 9.0 * fat + (6.0 if back else 0.0)
		var c2 := Color(Game.PAPER, 0.85 * a) if back else Color(col, 0.95 * a)
		for i in n - 1:
			# 붓 자국처럼 뒤는 가늘고 앞은 굵게
			var k := float(i) / float(maxi(1, n - 2))
			draw_line(pts[i], pts[i + 1], c2, w2 * (0.45 + 0.55 * k), true)
	var dir := (pts[n - 1] - pts[maxi(0, n - 5)]).normalized()
	var tip := pts[n - 1] + dir * 20.0 * lerpf(1.0, fat, 0.5)
	var side := dir.orthogonal() * lerpf(1.0, fat, 0.5)
	for g in [[1.35, Color(Game.PAPER, 0.85 * a)], [1.0, Color(col, a)]]:
		var s: float = g[0]
		draw_colored_polygon(PackedVector2Array([tip + dir * 4.0 * (s - 1.0) * 6.0, pts[n - 1] + side * 15.0 * s - dir * 4.0 * s, pts[n - 1] + dir * 3.0, pts[n - 1] - side * 15.0 * s - dir * 4.0 * s]), g[1])


## 우리 땅을 노리는 적의 길(raids.gd의 낌새 · 이미 떠난 군사): 막을 군사가 모자라면 붉은 화살, 이미 찼으면 가는 초록 화살
var _omens: Array = []


func _read_omens() -> void:
	_omens.clear()
	for o in w.omens:
		var ok: bool = Raids.enough(w, o) <= int(w.provs[o.to].troops)
		if w.owner(o.from) == o.by:          # 떠나려던 성을 우리가 빼앗았으면 우리 땅에서 화살이 나오지 않게
			_omens.append([o.from, o.to, ok])
			var b := Raids.turning(w, o)          # 막힌 적이 길을 틀 곳
			if not b.is_empty():
				_omens.append([o.from, b.to, false])
		var with := Raids.other(w, o)
		if not with.is_empty():
			_omens.append([with[1], o.to, ok])
	for x in w.incoming:
		if w.provs.has(x.get("from", "")) and x.to in w.neighbors(x.from):
			_omens.append([x.from, x.to, false])


func _draw_omens(a: float) -> void:
	for x in _omens:
		if not w.is_mine(x[1]) or not cities.has(x[0]) or not cities.has(x[1]):
			continue
		var pulse := 1.0 if x[2] else 0.82 + 0.18 * sin(_t * 3.2)
		_brush([x[0], x[1]], Color("#2F6F62") if x[2] else Game.HAN, a * pulse * (0.7 if x[2] else 1.0), 0.5 if x[2] else 0.8)


## 이어진 선의 앞뒤를 몇 점(화면)만큼 잘라 낸다
static func _trim(pts: PackedVector2Array, head: float, tail: float) -> PackedVector2Array:
	for k in 2:
		var cut := head if k == 0 else tail
		while pts.size() > 2 and cut > 0.0:
			var d := pts[0].distance_to(pts[1])
			if d > cut:
				pts[0] = pts[0].lerp(pts[1], cut / d)
				break
			cut -= d
			pts.remove_at(0)
		pts.reverse()
	return pts


## 불탄 양식 창고: 도시 위로 솟는 불길과 연기(잠깐)
func _draw_burns() -> void:
	for b in _burns:
		if not cities.has(b.pid):
			continue
		var age: float = _t - float(b.t0)
		var a := clampf(age / 0.25, 0.0, 1.0) * clampf((BURN_LIFE - age) / 1.2, 0.0, 1.0)
		var c := prov_px(b.pid)
		var r := _city_px(b.pid)
		for i in 9:
			var h := fposmod(age * (0.55 + 0.07 * i) + i * 0.37, 1.0)
			var x := c.x + r.x * (0.75 * sin(i * 2.4) * (1.0 - 0.3 * h))
			var y := c.y + r.y * 0.35 * cos(i * 1.7) - h * (38.0 + 7.0 * (i % 3))
			var sz := (12.0 + 5.0 * (i % 4)) * (1.0 - 0.45 * h)
			draw_circle(Vector2(x, y), sz * 1.5, Color(0.16, 0.13, 0.11, 0.22 * a * h))
			draw_circle(Vector2(x, y), sz, Color(0.86, 0.33, 0.12, 0.75 * a * (1.0 - h)))
			draw_circle(Vector2(x, y + 3.0), sz * 0.5, Color(1.0, 0.78, 0.36, 0.9 * a * (1.0 - h)))
