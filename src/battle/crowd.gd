extends Node3D
## 군중: 병사 수백 명을 노드 없이 배열로 다루고, 병종마다 MultiMesh 두 개(가까운·먼 모델)로 그린다.
## 분대(대열) 단위로 움직이고, 가까운 적과 싸우고, 사기가 무너지면 달아난다.
## 병사 모양과 동작은 mannequin.gd(사람 모델·동작 굽기)와 soldier.gdshader(셰이더에서 뼈대로 움직임)

const Mannequin = preload("res://src/render/mannequin.gd")
const Battlefield = preload("res://src/battle/battlefield.gd")
const Bulwark = preload("res://src/battle/bulwark.gd")
const Banner = preload("res://src/render/banner.gd")
## 카메라에서 이 거리 안의 병사는 얼굴·손까지 보이는 모델로 그린다(그림 품질마다 다르다 — Game.QUALITY의 near)
var near_dist := 26.0

enum { S_IDLE, S_WALK, S_ATTACK, S_HIT, S_DEAD, S_ROUT, S_FLY, S_SWEPT }
enum { M_HOLD, M_ADVANCE, M_CHARGE, M_ROUT, M_FOLLOW }
const HAN := 0
const ZHAO := 1
const CELL := 2.5
const GW := 64
const GH := 56
const ORIGIN := Vector2(-80.0, -112.0)
const REACH := 1.75
const SEP := 0.8
## 병종(0 극병 · 1 검방패병 · 2 부대장 · 3 쇠뇌병 · 4 기병)의 갈래와 몸
enum { C_INF, C_BOW, C_CAV }
const CLASS := [0, 0, 0, 1, 2]
const MARCH := [2.4, 2.4, 2.4, 2.4, 6.2]
const RUN := [4.2, 4.2, 4.4, 4.2, 10.5]
const BODY := [0.8, 0.8, 0.8, 0.8, 1.9]
## 때리는 갈래 → 맞는 갈래: 기병 > 쇠뇌 > 보병 > 기병
const VERSUS := [[1.0, 1.3, 1.7], [1.25, 1.0, 0.75], [0.7, 1.7, 1.0]]
## 대열(隊列): 단단한 대열은 앞에서 치면 잘 버티고, 흐트러지면(open) 크게 다친다
const RANK_FRONT := 0.6
const RANK_OPEN := 1.55
const OPEN_SEC := 7.0
## 한신과 동료가 부대에 주는 아픔 [앞, 옆, 뒤]. 대열이 선 부대의 앞은 벽이고, 흐트러지면 무더기로 쓰러진다.
const CHAMP := [0.34, 0.36, 0.48]
const CHAMP_OPEN := 1.35
var lone_fear := 0.0              # 우리 군이 뒤따르지 않는 칼에는 적이 이만큼 덜 무너진다(lone이 1일 때, war.gd의 LONE_FEAR)
var lone_edge := 0.0              # 그럴 때 대열이 선 부대는 이만큼 더 버틴다
var awe := 1.0                    # 영웅의 칼에 하나 쓰러질 때 부대의 사기가 꺾이는 만큼(지도 싸움은 war.gd의 AWE)
const WALL_BLOCK := 0.6           # 대열이 선 부대의 앞을 약하게 칠 때 막힐 확률
const CLEAVE := [4, 9]            # 대열이 선 병사는 한 번 휘둘러 이만큼까지만 닿는다 [약, 강]
const BLAST_OPEN := 0.6          # 흐트러진 부대에서는 이만큼
const BLAST := 0.22               # 필살기 한가운데서도 대열이 선 병사는 이만큼만 쓰러진다(나머지는 나동그라진다)
const ATTACK_T := 0.85
const FEUD_POWER := 2.0          # 저희끼리 등을 찌르는 싸움은 훨씬 아프다(wits.gd)
const RIVER_Z := 22.0
## 맡은 일(병사마다, 12/30): 병기를 민다(crew.gd) · 줄지어 간다 · 차례를 기다린다(route.gd) · 적장을 에워싼다(ring.gd).
## 곁에 적이 붙으면 일을 놓고 싸우고, 떨쳐 내면 다시 한다. SIGHT = 그동안 적을 알아보는 거리
enum { J_NONE, J_PUSH, J_FILE, J_WAIT, J_RING }
const SIGHT := [0.0, 2.3, 2.7, 3.6, 3.4]
const GRIP := 0.75                # 손잡이에서 이만큼 안이면 잡은 것이다

signal soldier_killed(idx: int, team: int, by_hero: bool)
signal hero_struck(dmg: float, from: Vector2)
## 한군의 동료 장수가 맞음(k = 몇째 동료)
signal ally_struck(k: int, dmg: float)
## 분대의 대열이 흐트러짐 · 분대가 달아남 · 부대장이 쓰러짐
signal ranks_opened(s: int)
signal squad_routed(s: int)
signal captain_fell(s: int, by_hero: bool)
## 동료 장수의 자리와, 싸울 수 있는가. 병사의 과녁 번호는 -2 한신 · -3 첫째 동료 · -4 둘째 …
var ally_pos := PackedVector2Array()
var ally_up := PackedByteArray()

var hero = null
var hero_pos := Vector2(1e6, 1e6)
var hero_ride := false                 # 영웅이 말을 탔나: 병사들이 말의 몸만큼(앞뒤로 긴 자리) 비켜선다
var hero_dir := Vector2.UP             # 그 말의 머리 쪽
var riders := PackedVector2Array()     # 말 탄 부장과 적장: 자리와 말머리를 번갈아
## 영웅에게 한꺼번에 덤비는 병사는 몇 명뿐이고, 나머지는 빙 둘러서서 틈을 본다(칼이 오는 때를 알아볼 수 있게).
var duel_max := 4              # 한꺼번에 칼을 드는 병사 수
var duel_gap := 0.24           # 한 병사가 칼을 들고 다음 병사가 들기까지
var strikes := PackedInt32Array()      # 지금 영웅에게 칼을 들고 있는 병사(칼이 닿기 전까지)
var _duel_cd := 0.0
var hero_alive := true
var han_bonus := 1.0
## 모두가 한곳을 돌아보며 멈추는 시간(붉은 깃발을 본 순간)
var freeze_t := 0.0
var freeze_pt := Vector2.ZERO
var time := 0.0
var turn := 0                          # 몇 번째 장인가
var count := 0

var pos := PackedVector2Array()
var face := PackedFloat32Array()
var team := PackedByteArray()
var kind := PackedByteArray()
## 극병 찌르기 준비처럼 전투 쪽이 자세를 정하는 동안(초). 0보다 크면 스스로 움직이지 않는다.
var lock_t := PackedFloat32Array()
var hp := PackedFloat32Array()
var state := PackedByteArray()
var st_t := PackedFloat32Array()
var cd := PackedFloat32Array()
var tgt := PackedInt32Array()
var squad := PackedInt32Array()
var slot := PackedVector2Array()
var phase := PackedFloat32Array()
var hgt := PackedFloat32Array()
var gnd := PackedFloat32Array()        # 선 자리의 땅 높이(그릴 때 잰 것)
var nudge := PackedVector2Array()      # 곁의 병사에게 밀리는 힘(_separate)
var vy := PackedFloat32Array()
var kb := PackedVector2Array()
var flash := PackedFloat32Array()
var retarget := PackedFloat32Array()
var rnd := PackedFloat32Array()
var fly_t := PackedFloat32Array()
var job := PackedByteArray()
var job_at := PackedVector2Array()     # 일하는 자리
var job_yaw := PackedFloat32Array()    # 거기서 볼 쪽
var job_v := PackedFloat32Array()      # 걸음(병기를 밀 때는 병기의 빠르기, 줄에서는 줄의 빠르기)
var grip := PackedByteArray()          # 1 = 손잡이를 잡고 있다(그리는 동작이 다르다)
var push_stride := 1.6
var bulk := PackedFloat32Array()       # 비켜 가야 할 병기의 몸 [x, z, 길이의 반, 반지름]…(siege.gd)

var sq_team := PackedByteArray()
var sq_anchor := PackedVector2Array()
var sq_goal := PackedVector2Array()
var sq_face := PackedFloat32Array()
var sq_mode := PackedByteArray()
var sq_morale := PackedFloat32Array()
var sq_floor := PackedFloat32Array()
var sq_alive := PackedInt32Array()
var sq_size := PackedInt32Array()
var sq_bearer := PackedInt32Array()
var sq_engaged := PackedInt32Array()
var sq_rout_dir := PackedVector2Array()
var sq_fallen := PackedVector3Array()
## 부대 싸움(army.gd)에서만 쓰는 것: 대열·흐트러진 시간·힘·버팀·빠르기·창 세우기·둥근진·부대 번호
var ranks := false
var quick := false                    # 시험용: 그림은 그리지 않고 셈만
var sq_kind := PackedByteArray()
var sq_coh := PackedFloat32Array()
var sq_open := PackedFloat32Array()
var sq_power := PackedFloat32Array()
var sq_guard := PackedFloat32Array()
var sq_speed := PackedFloat32Array()
var sq_spiked := PackedInt32Array()     # 이번 돌격에서 세운 창에 걸린 말의 수
var sq_brace := PackedByteArray()
var sq_round := PackedByteArray()
var sq_unit := PackedInt32Array()
var sq_quiet := PackedByteArray()     # 1 = 싸움을 피하고 물러나는 중(적을 찾지 않음)
var sq_feud := PackedInt32Array()      # 이간에 걸려 노리는 같은 편 부대의 번호(-1 = 없음)
var feuding := 0                       # 지금 벌어진 이간의 수(0이면 셈을 건너뛴다)
var sq_captain := PackedInt32Array()
var sq_first := PackedInt32Array()    # 분대 첫 병사 번호(분대원은 이어서 놓인다. 부대장만 떨어져 있을 수 있음)
var sq_side := PackedFloat32Array()   # 요즘 옆·뒤를 맞은 정도(부대 표시용, 저절로 줄어듦)
var vel := PackedVector2Array()
var imp := PackedFloat32Array()
var blast_t := PackedFloat32Array()   # 방금 필살기에 휩쓸림(남은 시간)

var cell_start := PackedInt32Array()
var cell_items := PackedInt32Array()
var cell_of := PackedInt32Array()

var kills := [0, 0]
var log_fallen := false                 # 쓰러진 자리를 적어 둔다(traces.gd가 읽고 비움)
var fallen := PackedFloat32Array()     # x · z · 쓰러진 쪽 x · z · 병종+10×편, 다섯씩
var mm_shade: Array = []     # 병종마다 가까운 병사의 그림자만 드리우는 가벼운 모델(그림자에는 얼굴과 손이 보이지 않는다)
var mm_nodes: Array = []      # 병종마다 [가까운 MultiMeshInstance3D, 먼 것]
var mm_bufs: Array = []       # 병종마다 쓰기용 배열(가까운 칸 다음에 먼 칸)
var mm_counts := PackedInt32Array()
var mm_caps := PackedInt32Array()
## 달리기 동작 한 바퀴에 나아가는 거리와 가장 느린 바퀴 빠르기(발이 덜 미끄러지게)
var run_stride := 5.5
var run_min_rate := 0.64
var kind_members: Array = []
var flag_cloth: MultiMeshInstance3D
var _flag_mat: ShaderMaterial
## 적 깃발 색(지도에서 들어온 싸움은 그 세력 색)
var zhao_flag_col := Color("#F4F1E8")
var sq_flag := {}                      # 깃발 빛이 다른 분대(제후의 군사): 분대 → 색
## 무너진 조군이 달아나는 곳(공성: 성문). INF면 북서쪽 전장 밖으로.
var rout_goal := Vector2.INF
## 성을 두고 싸운다(bulwark.gd): 층이 다른 곳과는 칼을 섞지 않고, 문 · 운제 · 계단으로 돌아간다
var walls := false
var fallen_off := [0, 0]               # 벽에서 떨어진 수(편마다)
var kb_hero := PackedByteArray()       # 마지막으로 민 사람이 영웅인가(벽에서 떨어뜨린 공)
var flag_poles: MultiMeshInstance3D
## 불어난 강물(flood.gd). 여기에 휩쓸린 병사는 물결을 타고 떠내려간다
var water = null
var swept := [0, 0]                     # 물에 쓸려 간 수(편마다)


var mm_spots: Array = []                # 병종마다 [가까운 병사, 먼 병사]의 접지 그늘(MultiMesh)


## 접지 그늘의 판과 재질(contact.gdshader). 영웅의 것은 doll.gd가 쓴다
static func contact_mesh(size: Vector2) -> PlaneMesh:
	var pm := PlaneMesh.new()
	pm.size = size
	return pm


static func contact_mat(crowded: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://src/render/contact.gdshader")
	m.set_shader_parameter("crowd", crowded)
	m.render_priority = 1          # 수묵 후처리(0) 바로 뒤, 다른 효과(fx.gd의 PRIO)보다 먼저
	return m


# ---------- 만들기 ----------
func setup(max_per_kind: Array) -> void:
	var b := Mannequin.crowd_anim()
	run_stride = maxf(0.5, float(b["stride"]["Jog_Fwd"]))
	run_min_rate = Mannequin.crowd_cycle_rate(0.0)
	push_stride = maxf(0.4, float(b["stride"].get("@shove", 1.6)))
	for k in max_per_kind.size():
		var cap := int(max_per_kind[k])
		var mat := Mannequin.crowd_material(k)
		mat.set_shader_parameter("han_col", Game.ours)
		mat.set_shader_parameter("zhao_col", Game.ZHAO.darkened(0.06))
		var pair := []
		for far in [false, true]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = Mannequin.crowd_mesh(k, far)
			mm.instance_count = cap
			mm.visible_instance_count = 0
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = mat
			add_child(mi)
			pair.append(mi)
		var sm := MultiMesh.new()
		sm.transform_format = MultiMesh.TRANSFORM_3D
		sm.use_custom_data = true
		sm.mesh = pair[1].multimesh.mesh
		sm.instance_count = cap
		sm.visible_instance_count = 0
		var si := MultiMeshInstance3D.new()
		si.multimesh = sm
		si.material_override = mat
		si.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(si)
		pair[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mm_shade.append(si)
		mm_nodes.append(pair)
		# 발밑의 접지 그늘: 같은 인스턴스 자리를 받는 납작한 판(가까운 병사 · 먼 병사)
		var spots := []
		for far in 2:
			var cm := MultiMesh.new()
			cm.transform_format = MultiMesh.TRANSFORM_3D
			cm.use_custom_data = true
			cm.mesh = contact_mesh(Vector2(1.25, 2.9) if k == 4 else Vector2(1.18, 1.18))
			cm.instance_count = cap
			cm.visible_instance_count = 0
			var ci := MultiMeshInstance3D.new()
			ci.multimesh = cm
			ci.material_override = contact_mat(1.0)
			ci.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(ci)
			spots.append(cm)
		mm_spots.append(spots)
		var buf := PackedFloat32Array()
		buf.resize(cap * 32)
		mm_bufs.append(buf)
		mm_counts.append(0)
		mm_caps.append(cap)
		kind_members.append(PackedInt32Array())
	cell_start.resize(GW * GH + 1)


## 자리가 모자라면 -1
func add_squad(t: int, k: int, center: Vector2, facing: float, cols: int, rows: int, morale: float, hp_each: float) -> int:
	if mm_counts[k] + cols * rows > mm_caps[k]:
		return -1
	var s := sq_team.size()
	sq_team.append(t)
	sq_anchor.append(center)
	sq_goal.append(center)
	sq_face.append(facing)
	sq_mode.append(M_HOLD)
	sq_morale.append(morale)
	sq_floor.append(0.0)
	sq_alive.append(cols * rows)
	sq_size.append(cols * rows)
	sq_bearer.append(-1)
	sq_engaged.append(0)
	sq_rout_dir.append(Vector2.ZERO)
	sq_fallen.append(Vector3(0, 0, -1))
	sq_kind.append(k)
	sq_coh.append(100.0)
	sq_open.append(0.0)
	sq_power.append(1.0)
	sq_guard.append(1.0)
	sq_speed.append(1.0)
	sq_brace.append(0)
	sq_spiked.append(0)
	sq_round.append(0)
	sq_unit.append(-1)
	sq_quiet.append(0)
	sq_feud.append(-1)
	sq_captain.append(-1)
	sq_first.append(count)
	sq_side.append(0.0)
	var gap := 1.35 if k != 4 else 2.5
	for r in rows:
		for c in cols:
			var local := Vector2((c - (cols - 1) * 0.5) * gap, -r * (gap if k != 4 else 3.2))
			var i := _add_soldier(t, k, center + _rot(local, facing), facing, s, local, hp_each)
			if r == rows - 1 and c == cols / 2:
				sq_bearer[s] = i
	return s


## 분대 앞에 부대장 한 사람을 세운다(자리가 모자라면 -1). at = 분대 안의 자리(옆, 앞)
func add_captain(s: int, h: float, at := Vector2(0, 1.9)) -> int:
	if mm_counts.size() < 3 or mm_counts[2] >= mm_caps[2]:
		return -1
	var i := _add_soldier(sq_team[s], 2, sq_anchor[s] + _rot(at, sq_face[s]), sq_face[s], s, at, h)
	sq_captain[s] = i
	sq_alive[s] += 1
	sq_size[s] += 1
	return i


func _add_soldier(t: int, k: int, p: Vector2, f: float, s: int, local: Vector2, h: float) -> int:
	var i := count
	count += 1
	pos.append(p)
	face.append(f)
	team.append(t)
	kind.append(k)
	lock_t.append(0.0)
	hp.append(h)
	state.append(S_IDLE)
	st_t.append(0.0)
	cd.append(randf_range(0.2, 1.4))
	tgt.append(-1)
	squad.append(s)
	slot.append(local)
	phase.append(randf())
	hgt.append(0.0)
	gnd.append(0.0)
	nudge.append(Vector2.ZERO)
	vy.append(0.0)
	kb.append(Vector2.ZERO)
	flash.append(0.0)
	retarget.append(randf() * 0.5)
	rnd.append(randf())
	fly_t.append(0.0)
	job.append(J_NONE)
	job_at.append(p)
	job_yaw.append(f)
	job_v.append(0.0)
	grip.append(0)
	vel.append(Vector2.ZERO)
	imp.append(0.0)
	blast_t.append(0.0)
	mm_counts[k] += 1
	var km: PackedInt32Array = kind_members[k]
	km.append(i)
	kind_members[k] = km
	cell_of.append(-1)
	cell_items.append(0)
	return i


func make_flags() -> void:
	var n := sq_team.size()
	var poles := MultiMesh.new()
	poles.transform_format = MultiMesh.TRANSFORM_3D
	poles.mesh = Banner.mast(3.6)
	poles.instance_count = n
	var cloth := MultiMesh.new()
	cloth.transform_format = MultiMesh.TRANSFORM_3D
	cloth.use_colors = true
	cloth.use_custom_data = true
	cloth.mesh = Banner.cloth(1.68, 1.20)
	cloth.instance_count = n
	for s in n:
		cloth.set_instance_color(s, sq_flag.get(s, Game.ours if sq_team[s] == HAN else zhao_flag_col))
		cloth.set_instance_custom_data(s, Color(randf(), randf_range(-0.3, 0.3), Banner.OURS if sq_team[s] == HAN else Banner.THEIRS, 0))
	flag_poles = MultiMeshInstance3D.new()
	flag_poles.multimesh = poles
	flag_poles.material_override = Banner.wood()
	add_child(flag_poles)
	flag_cloth = MultiMeshInstance3D.new()
	flag_cloth.multimesh = cloth
	if _flag_mat == null:
		_flag_mat = Banner.material(self, Battlefield.seals)
	flag_cloth.material_override = _flag_mat
	add_child(flag_cloth)


# ---------- 도우미 ----------
static func _rot(v: Vector2, yaw: float) -> Vector2:
	var c := cos(yaw)
	var s := sin(yaw)
	return Vector2(c * v.x + s * v.y, -s * v.x + c * v.y)


static func yaw_of(d: Vector2) -> float:
	return atan2(d.x, d.y)


func alive(i: int) -> bool:
	return state[i] != S_DEAD and state[i] < S_FLY


func _cell(p: Vector2) -> int:
	var cx := int((p.x - ORIGIN.x) / CELL)
	var cz := int((p.y - ORIGIN.y) / CELL)
	if cx < 0 or cz < 0 or cx >= GW or cz >= GH:
		return -1
	return cz * GW + cx


func _rebuild_hash() -> void:
	cell_start.fill(0)
	for i in count:
		var c := -1
		if alive(i):
			c = _cell(pos[i])
		cell_of[i] = c
		if c >= 0:
			cell_start[c + 1] += 1
	for c in GW * GH:
		cell_start[c + 1] += cell_start[c]
	var fill := cell_start.duplicate()
	for i in count:
		var c := cell_of[i]
		if c >= 0:
			cell_items[fill[c]] = i
			fill[c] += 1


## 반지름 r 안의 산 병사들(편 조건: -1 아무나)
func query(p: Vector2, r: float, want_team: int = -1) -> PackedInt32Array:
	var out := PackedInt32Array()
	var x0 := int((p.x - r - ORIGIN.x) / CELL)
	var x1 := int((p.x + r - ORIGIN.x) / CELL)
	var z0 := int((p.y - r - ORIGIN.y) / CELL)
	var z1 := int((p.y + r - ORIGIN.y) / CELL)
	x0 = clampi(x0, 0, GW - 1)
	x1 = clampi(x1, 0, GW - 1)
	z0 = clampi(z0, 0, GH - 1)
	z1 = clampi(z1, 0, GH - 1)
	var r2 := r * r
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			var c := cz * GW + cx
			for k in range(cell_start[c], cell_start[c + 1]):
				var j := cell_items[k]
				if want_team >= 0 and team[j] != want_team:
					continue
				if pos[j].distance_squared_to(p) <= r2:
					out.append(j)
	return out


func nearest_enemy(i: int, r: float) -> int:
	var p := pos[i]
	var enemy := 1 - team[i]
	var best := -1
	var bd := r * r
	var x0 := clampi(int((p.x - r - ORIGIN.x) / CELL), 0, GW - 1)
	var x1 := clampi(int((p.x + r - ORIGIN.x) / CELL), 0, GW - 1)
	var z0 := clampi(int((p.y - r - ORIGIN.y) / CELL), 0, GH - 1)
	var z1 := clampi(int((p.y + r - ORIGIN.y) / CELL), 0, GH - 1)
	for cz in range(z0, z1 + 1):
		for cx in range(x0, x1 + 1):
			var c := cz * GW + cx
			for k in range(cell_start[c], cell_start[c + 1]):
				var j := cell_items[k]
				if team[j] != enemy or state[j] == S_ROUT:
					continue
				var d := pos[j].distance_squared_to(p)
				if d < bd and not (walls and Bulwark.sheer(p, pos[j])):
					bd = d
					best = j
	return best


# ---------- 매 프레임 ----------
func tick(delta: float) -> void:
	time += delta
	turn += 1
	_fall_late()
	freeze_t = maxf(0.0, freeze_t - delta)
	_rebuild_hash()
	_update_squads(delta)
	_duel_cd = maxf(0.0, _duel_cd - delta)
	if not strikes.is_empty():
		var keep := PackedInt32Array()
		for i in strikes:
			if state[i] == S_ATTACK and tgt[i] == -2 and st_t[i] < ATTACK_T * 0.62:
				keep.append(i)
		strikes = keep
	if _stop_t > 0.0:
		_stop_t -= delta
		for i in count:
			_update_soldier(i, delta * 0.05 if _stopped.has(i) else delta)
	else:
		for i in count:
			_update_soldier(i, delta)
	if quick:
		return
	_write_buffers()
	_update_flags()


## 맞은 병사들만 잠깐 멈춘다(타격 멈춤)
var _stopped := {}
var _stop_t := 0.0


func stop(ids: PackedInt32Array, sec: float) -> void:
	_stopped.clear()
	for i in ids:
		_stopped[i] = true
	_stop_t = sec if ids.size() > 0 else 0.0


func _update_squads(delta: float) -> void:
	for s in sq_team.size():
		sq_engaged[s] = 0
		sq_alive[s] = 0
	for i in count:
		if alive(i):
			var s := squad[i]
			sq_alive[s] += 1
			if state[i] == S_ATTACK or tgt[i] != -1:
				sq_engaged[s] += 1
	for s in sq_team.size():
		if sq_alive[s] == 0:
			continue
		if sq_morale[s] <= 0.0 and sq_mode[s] != M_ROUT:
			rout_squad(s)
		var mode := sq_mode[s]
		if mode == M_ROUT:
			continue
		var speed := 0.0
		var kd := sq_kind[s]
		if mode == M_ADVANCE:
			speed = MARCH[kd] if ranks else 2.3
		elif mode == M_CHARGE:
			speed = RUN[kd] * 0.96
		elif mode == M_FOLLOW:
			speed = 4.6 if kd != 4 else 7.5
			sq_goal[s] = hero_pos + _rot(Vector2(0, -4.0), sq_face[s])
		var eng := float(sq_engaged[s]) / float(maxi(1, sq_alive[s]))
		if kd != 4:
			speed *= clampf(1.0 - eng * 1.6, 0.0, 1.0)
		speed *= sq_speed[s]
		if ranks:
			_ranks_tick(s, delta, eng)
		var to := sq_goal[s] - sq_anchor[s]
		var d := to.length()
		if walls and speed > 0.0 and d > 0.3 and Bulwark.zone(sq_anchor[s]) != Bulwark.zone(sq_goal[s]):
			sq_anchor[s] = sq_goal[s]          # 다른 층으로 가는 부대: 닻이 벽을 뚫고 지나는 동안 병사들이 벽 밑에서 헤매지 않게 자리만 먼저 옮긴다
			sq_face[s] = yaw_of(to)
		elif d > 0.3 and speed > 0.0:
			sq_anchor[s] += to / d * minf(d, speed * delta)
			if mode != M_FOLLOW:
				sq_face[s] = lerp_angle(sq_face[s], yaw_of(to), 1.0 - exp(-2.0 * delta))
		elif mode == M_ADVANCE or mode == M_CHARGE:
			pass
		sq_morale[s] = maxf(sq_morale[s], sq_floor[s])


## 대열: 싸우지 않는 동안 다시 서고, 흐트러진 지 OPEN_SEC가 지나면 절반쯤 추스른다.
## 맞붙은 분대는 적이 몰린 쪽으로 아주 천천히 돌아선다(옆을 치인 것이 한동안 아프도록).
func _ranks_tick(s: int, delta: float, eng: float) -> void:
	sq_side[s] = maxf(0.0, sq_side[s] - delta * 0.6)
	if sq_open[s] > 0.0:
		sq_open[s] -= delta
		if sq_open[s] <= 0.0:
			sq_open[s] = 0.0
			sq_coh[s] = 55.0
	else:
		sq_coh[s] = minf(100.0, sq_coh[s] + delta * (5.0 if eng < 0.1 else 0.6))
	if eng > 0.15 and sq_kind[s] != 4:
		var sum := Vector2.ZERO
		var b := sq_first[s]
		for q in sq_size[s]:
			var i := b + q
			if i < count and squad[i] == s and tgt[i] >= 0 and alive(i):
				sum += pos[tgt[i]] - pos[i]
		if sum.length_squared() > 0.5:
			var d := angle_difference(sq_face[s], yaw_of(sum))
			sq_face[s] += clampf(d, -0.16 * delta, 0.16 * delta)


## 사기를 꺾는다. 까닭마다 모아 두어 난이도를 맞출 때 본다(tests/autotest.gd)
var morale_log := [{}, {}]
var kill_log := [{}, {}]
var killer := ""                      # 지금 때리는 쪽(셈 기록용): 보병 · 쇠뇌 · 기병 · 동료

func lower(s: int, amount: float, why: String) -> void:
	sq_morale[s] -= amount
	if ranks and sq_mode[s] != M_ROUT:
		var d: Dictionary = morale_log[sq_team[s]]
		d[why] = float(d.get(why, 0.0)) + amount


## 대열을 흔든다. 다 흔들리면 흐트러진다(signal ranks_opened)
func shake_ranks(s: int, amount: float) -> void:
	if not ranks or sq_open[s] > 0.0 or sq_mode[s] == M_ROUT:
		return
	sq_coh[s] -= amount
	if sq_coh[s] <= 0.0:
		sq_coh[s] = 0.0
		sq_open[s] = OPEN_SEC
		lower(s, 8.0, "흐트러짐")
		var b := sq_first[s]
		for q in sq_size[s]:
			var i := b + q
			if i < count and squad[i] == s and alive(i) and state[i] != S_ROUT and lock_t[i] <= 0.0 and randf() < 0.6:
				state[i] = S_HIT
				st_t[i] = randf() * 0.1
		ranks_opened.emit(s)


## 어디서 맞는가: 0 앞 · 1 옆 · 2 뒤 (from = 맞는 쪽에서 때리는 쪽으로의 방향)
func side_of(s: int, from: Vector2) -> int:
	if sq_round[s] == 1:
		return 0
	var d := Vector2(sin(sq_face[s]), cos(sq_face[s])).dot(from)
	return 0 if d > 0.3 else (1 if d > -0.45 else 2)


## 대열과 방향에 따라 얼마나 아픈가
func rank_mult(s: int, side: int) -> float:
	if not ranks:
		return 1.0
	var m: float = [1.0, 1.35, 1.7][side]
	if sq_open[s] > 0.0:
		return m * RANK_OPEN
	return m * (RANK_FRONT if side == 0 else 0.9)


func rout_squad(s: int) -> void:
	sq_mode[s] = M_ROUT
	# 조군은 진(북동)을 피해 북서쪽으로 달아난다
	var away := Vector2(-0.45, -1.0).normalized() if sq_team[s] == ZHAO else Vector2(0, 1)
	sq_rout_dir[s] = away
	for i in count:
		if squad[i] == s and alive(i):
			state[i] = S_ROUT
			lock_t[i] = 0.0
			st_t[i] = randf() * 0.4
	squad_routed.emit(s)


## 분대를 싸움터에서 치운다(처치 수에 넣지 않음)
func vanish_squad(s: int) -> void:
	sq_mode[s] = M_ROUT
	for i in count:
		if squad[i] == s and alive(i):
			state[i] = S_DEAD
			st_t[i] = 1.0
			hgt[i] = -100.0


func _update_soldier(i: int, delta: float) -> void:
	var stt := state[i]
	if stt == S_DEAD:
		st_t[i] = minf(1.0, st_t[i] + delta * 1.3)
		flash[i] = maxf(0.0, flash[i] - delta * 4.0)
		return
	flash[i] = maxf(0.0, flash[i] - delta * 4.0)
	grip[i] = 0
	blast_t[i] = maxf(0.0, blast_t[i] - delta)
	st_t[i] += delta
	if stt == S_SWEPT:
		_drift(i, delta)
		return
	var p := pos[i]
	# 밀려남
	var k := kb[i]
	if k.length_squared() > 0.01:
		p += k * delta
		kb[i] = k * pow(0.02, delta)
	if stt == S_FLY:
		vy[i] -= 22.0 * delta
		hgt[i] += vy[i] * delta
		fly_t[i] += delta
		if hgt[i] <= 0.0 and vy[i] < 0.0:
			hgt[i] = 0.0
			state[i] = S_DEAD
			st_t[i] = 0.6
			_note_fallen(i, kb[i].normalized())
			Game.add_shake(0.6)
		pos[i] = _clamp_field(p, i)
		return
	if stt == S_HIT:
		if st_t[i] > 0.35:
			state[i] = S_IDLE
			st_t[i] = 0.0
		pos[i] = _clamp_field(p, i)
		return
	if lock_t[i] > 0.0:
		lock_t[i] -= delta
		pos[i] = _clamp_field(_separate(i, p, delta), i)
		return
	var s := squad[i]
	if freeze_t > 0.0 and stt != S_ROUT:
		face[i] = lerp_angle(face[i], yaw_of(freeze_pt - p), 1.0 - exp(-(3.0 + rnd[i] * 4.0) * delta))
		state[i] = S_IDLE
		st_t[i] = 0.0
		tgt[i] = -1
		pos[i] = _clamp_field(p, i)
		return
	if stt == S_ROUT:
		var away := sq_rout_dir[s]
		var out := rout_goal if team[i] == ZHAO else Vector2.INF
		if walls:
			out = Bulwark.flee(team[i], p)
		if out != Vector2.INF:
			var tg := out - p
			if tg.length() < 5.5:
				# 성문 안으로 들어가면 사라진다(처치 수에 넣지 않음)
				state[i] = S_DEAD
				st_t[i] = 1.0
				hgt[i] = -100.0
				return
			away = tg.normalized()
		if hero_alive and hero_pos.distance_squared_to(p) < 64.0:
			away = (away + (p - hero_pos).normalized()).normalized()
		var v := away * (4.4 + rnd[i])
		p += v * delta
		face[i] = yaw_of(v)
		phase[i] = fmod(phase[i] + delta * maxf((4.4 + rnd[i]) / run_stride, run_min_rate), 1.0)
		p = _separate(i, p, delta)
		pos[i] = _clamp_field(p, i)
		# 전장 밖으로 달아난 병사는 사라진다(처치 수에 넣지 않음)
		if p.y < ORIGIN.y + 4.0 or p.x < ORIGIN.x + 4.0 or p.x > ORIGIN.x + GW * CELL - 4.0:
			state[i] = S_DEAD
			st_t[i] = 1.0
			hgt[i] = -100.0
		return
	cd[i] = maxf(0.0, cd[i] - delta)
	retarget[i] -= delta
	var mode := sq_mode[s]
	var kd := kind[i]
	var jb := job[i]
	if kd == 4 and _ride(i, s, p, mode, delta):
		return
	var engage_r := 2.6 if mode == M_HOLD else 7.0
	if ranks:
		engage_r = 3.4 if mode == M_HOLD else (5.5 if mode == M_CHARGE else 3.0)
		if kd == 3:
			engage_r = 2.2
		elif sq_open[s] > 0.0:
			engage_r = maxf(engage_r, 5.0)
	if jb != J_NONE:
		engage_r = SIGHT[jb]
	if retarget[i] <= 0.0:
		retarget[i] = 0.35 + rnd[i] * 0.3
		tgt[i] = nearest_enemy(i, engage_r)
		if feuding > 0 and sq_feud[s] >= 0:
			tgt[i] = _in_feud(i, sq_feud[s])
		elif ranks and sq_quiet[s] == 1:
			tgt[i] = -1
		elif team[i] == ZHAO and hero_alive:
			var dh := hero_pos.distance_to(p)
			if walls and dh < engage_r and Bulwark.sheer(p, hero_pos):
				dh = 99.0
			if dh < engage_r and (tgt[i] < 0 or dh < pos[tgt[i]].distance_to(p) * 0.8 or rnd[i] < 0.45):
				tgt[i] = -2
		if team[i] == ZHAO and tgt[i] != -2 and sq_quiet[s] == 0 and sq_feud[s] < 0:
			for q in ally_pos.size():
				if ally_up[q] == 0:
					continue
				var da := ally_pos[q].distance_to(p)
				if walls and da < engage_r and Bulwark.sheer(p, ally_pos[q]):
					continue
				if da < engage_r and (tgt[i] == -1 or (tgt[i] >= 0 and (da < pos[tgt[i]].distance_to(p) * 0.8 or rnd[i] > 0.72))):
					tgt[i] = -3 - q
					break
	var t := tgt[i]
	var tp := Vector2.ZERO
	var has_t := false
	if t == -2:
		if hero_alive:
			tp = hero_pos
			has_t = true
		else:
			tgt[i] = -1
	elif t <= -3:
		var ak := -3 - t
		if ak < ally_pos.size() and ally_up[ak] == 1:
			tp = ally_pos[ak]
			has_t = true
		else:
			tgt[i] = -1
	elif t >= 0:
		if alive(t) and state[t] != S_ROUT:
			tp = pos[t]
			has_t = true
		else:
			tgt[i] = -1
	if stt == S_ATTACK:
		var a := st_t[i] / ATTACK_T
		if a >= 0.62 and a - delta / ATTACK_T < 0.62:
			_resolve_attack(i, t, tp, has_t)
		if a >= 1.0:
			state[i] = S_IDLE
			st_t[i] = 0.0
			cd[i] = randf_range(0.7, 1.6) if not ranks or t > -2 or sq_open[s] > 0.0 else randf_range(0.35, 0.9)
		if has_t:
			face[i] = lerp_angle(face[i], yaw_of(tp - p), 1.0 - exp(-8.0 * delta))
		pos[i] = _clamp_field(_separate(i, p, delta), i)
		return
	var want := Vector2.ZERO
	var speed := 2.3
	if ranks:
		speed = (RUN[kd] if mode == M_CHARGE or mode == M_FOLLOW else MARCH[kd] * 1.15) * sq_speed[s]
	elif mode == M_CHARGE or mode == M_FOLLOW:
		speed = 4.2
	var firm := ranks and t <= -2 and sq_open[s] <= 0.0
	var reach := REACH + (0.5 if t <= -2 else 0.0) + (0.7 if kd == 4 else 0.0) + (0.55 if firm else 0.0)
	if has_t and walls and Bulwark.sheer(p, tp):
		has_t = false
		tgt[i] = -1
	if has_t:
		var to := tp - p
		var d := to.length()
		face[i] = lerp_angle(face[i], yaw_of(to), 1.0 - exp(-8.0 * delta))
		if d <= reach:
			if cd[i] <= 0.0 and t == -2 and (strikes.size() >= duel_max or _duel_cd > 0.0):
				cd[i] = 0.08 + rnd[i] * 0.22          # 앞의 칼을 기다린다
			elif cd[i] <= 0.0:
				if t == -2:
					strikes.append(i)
					_duel_cd = duel_gap
				state[i] = S_ATTACK
				st_t[i] = 0.0
				pos[i] = _clamp_field(_separate(i, p, delta), i)
				return
			if t == -2 and kd != 4:
				# 차례를 기다리는 동안: 두어 걸음 물러서 옆걸음으로 돈다
				var way := Vector2(-to.y, to.x) / maxf(d, 0.1) * (0.7 if rnd[i] < 0.5 else -0.7)
				want = way - to / maxf(d, 0.1) * clampf((2.45 + rnd[i] * 0.35 - d) * 3.0, -0.4, 1.7)
		else:
			want = to / d * speed
	elif jb != J_NONE:
		_toil(i, jb, p, delta)
		return
	else:
		var sp := sq_anchor[s] + _rot(slot[i], sq_face[s])
		if walls:
			sp = Bulwark.way(p, Bulwark.snug(sp, sq_anchor[s]), false, rnd[i])
		var to2 := sp - p
		var d2 := to2.length()
		if d2 > 0.25:
			want = to2 / d2 * minf(speed, d2 * 2.5 + 0.5)
			face[i] = lerp_angle(face[i], yaw_of(to2) if d2 > 1.5 else sq_face[s], 1.0 - exp(-6.0 * delta))
		else:
			face[i] = lerp_angle(face[i], sq_face[s], 1.0 - exp(-4.0 * delta))
	if want.length_squared() > 0.01:
		p += want * delta
		state[i] = S_WALK
		phase[i] = fmod(phase[i] + delta * maxf(want.length() / run_stride, run_min_rate), 1.0)
	else:
		state[i] = S_IDLE
	p = _separate(i, p, delta)
	pos[i] = _clamp_field(p, i)


## 맡은 일을 한다(곁에 적이 없을 때): 자리로 가서, 손잡이를 잡았으면 병기와 함께 움직인다
func _toil(i: int, jb: int, p: Vector2, delta: float) -> void:
	var to := job_at[i] - p
	var d := to.length()
	if jb == J_PUSH and d < GRIP:
		p = p.lerp(job_at[i], 1.0 - exp(-16.0 * delta))
		face[i] = lerp_angle(face[i], job_yaw[i], 1.0 - exp(-10.0 * delta))
		grip[i] = 1
		state[i] = S_WALK if absf(job_v[i]) > 0.05 else S_IDLE
		phase[i] = fposmod(phase[i] + delta * job_v[i] / push_stride, 1.0)
		pos[i] = _clamp_field(p, i)
		return
	var want := Vector2.ZERO
	if d > (0.2 if jb != J_WAIT else 0.45):
		want = to / d * minf(maxf(job_v[i], 0.0) * 1.18 + 1.4 if jb != J_PUSH else 4.6, d * 3.0 + 0.4)
	if want.length_squared() > 0.01:
		p += want * delta
		state[i] = S_WALK
		var turned := d > (0.7 if jb != J_RING else 3.2)
		face[i] = lerp_angle(face[i], yaw_of(want) if turned else job_yaw[i], 1.0 - exp(-8.0 * delta))
		var rate := maxf(want.length() / run_stride, run_min_rate)
		if not turned and want.dot(Vector2(sin(face[i]), cos(face[i]))) < 0.0:
			rate = -rate          # 적장을 본 채 뒷걸음으로 물러난다
		phase[i] = fposmod(phase[i] + delta * rate, 1.0)
	else:
		state[i] = S_IDLE
		face[i] = lerp_angle(face[i], job_yaw[i], 1.0 - exp(-5.0 * delta))
	pos[i] = _clamp_field(_separate(i, p, delta), i)


## 둘러선 병사가 나서서 한 번 찌른다(맞히는 셈은 ring.gd)
func thrust(i: int, at: Vector2) -> void:
	state[i] = S_ATTACK
	st_t[i] = 0.0
	tgt[i] = -1
	retarget[i] = ATTACK_T + 0.1
	face[i] = yaw_of(at - pos[i])


## 이간: 같은 편 그 부대의 가장 가까운 병사(9m 안)
func _in_feud(i: int, uid: int) -> int:
	var best := -1
	var bd := 81.0
	var p := pos[i]
	for j in query(p, 9.0, team[i]):
		if j == i or sq_unit[squad[j]] != uid or state[j] == S_ROUT:
			continue
		var d := pos[j].distance_squared_to(p)
		if d < bd:
			bd = d
			best = j
	return best


## 병사 하나가 편을 바꾼다(항복). 옷 빛깔은 편을 따른다
func switch_side(i: int, t: int) -> void:
	team[i] = t
	tgt[i] = -1
	retarget[i] = rnd[i] * 0.4
	lock_t[i] = 0.0
	strikes_drop(i)
	if state[i] == S_ATTACK or state[i] == S_HIT:
		state[i] = S_IDLE
		st_t[i] = 0.0


func strikes_drop(i: int) -> void:
	var k := strikes.find(i)
	if k >= 0:
		strikes.remove_at(k)


## 말 탄 병사: 돌격하는 동안은 저마다 적을 찾지 않고 대열로 내달리며, 부딪친 적을 튕겨 낸다.
## 멈추거나 느려지면 false를 돌려줘 보병처럼 맞붙어 싸운다.
func _ride(i: int, s: int, p: Vector2, mode: int, delta: float) -> bool:
	imp[i] = maxf(0.0, imp[i] - delta)
	var jb := job[i]
	if jb != J_NONE:
		var at := job_at[i] - p
		var far := at.length()
		vel[i] = vel[i].lerp(at / maxf(far, 0.01) * minf(maxf(job_v[i], 4.0) * 1.2, far * 2.0), 1.0 - exp(-4.0 * delta)) if far > 0.6 else vel[i].lerp(Vector2.ZERO, 1.0 - exp(-4.0 * delta))
	elif mode == M_HOLD or (mode == M_FOLLOW and hero_pos.distance_to(p) < 9.0):
		vel[i] = vel[i].lerp(Vector2.ZERO, 1.0 - exp(-3.0 * delta))
		if vel[i].length() < 1.5:
			return false
	else:
		var sp := sq_anchor[s] + _rot(slot[i], sq_face[s])
		if walls:
			sp = Bulwark.way(p, Bulwark.snug(sp, sq_anchor[s]), false, rnd[i])
		var to := sp - p
		var d := to.length()
		var top: float = (RUN[4] if mode == M_CHARGE else MARCH[4]) * sq_speed[s] * (0.94 + rnd[i] * 0.12)
		var want := to / maxf(d, 0.01) * minf(top * (1.18 if d > 3.0 else 1.0), d * 2.2 + 0.4)
		vel[i] = vel[i].lerp(want, 1.0 - exp(-3.4 * delta))
	var v := vel[i]
	var sp2 := v.length()
	if sp2 < 0.8:
		if jb != J_NONE and retarget[i] <= 0.0 and nearest_enemy(i, 3.0) >= 0:
			return false
		if jb == J_NONE and mode != M_HOLD and sq_goal[s].distance_to(sq_anchor[s]) < 1.0:
			return false
		face[i] = lerp_angle(face[i], sq_face[s], 1.0 - exp(-4.0 * delta))
	else:
		face[i] = lerp_angle(face[i], yaw_of(v), 1.0 - exp(-9.0 * delta))
	if sp2 > 4.5 and imp[i] <= 0.0:
		_ram(i, s, p, v, sp2)
	p += vel[i] * delta
	tgt[i] = -1
	state[i] = S_WALK if sp2 > 0.5 else S_IDLE
	phase[i] = fmod(phase[i] + delta * maxf(sp2 / 7.2, 0.35), 1.0)
	pos[i] = _clamp_field(_separate(i, p, delta), i)
	return true


## 말의 부딪침
## 적 기병의 부딪침(war.gd가 넣음): 다시 부딪치기까지의 초 · 곱하는 힘의 끝 · 돌격이 아닐 때(줄을 맞추러 가고 돌아설 때)의 몫.
## 힘이 1.57을 넘으면 성한 보병이 옆에서 두 번에(그 아래면 세 번에) 쓰러진다 — 막지 못한 우회 한 번에
## 백 명이 넘게 쓰러져 판이 끝나던 까닭(12/25에 잼)
var ram_gap := 0.85
var ram_top := 9.0
var trot := 1.0
func _ram(i: int, s: int, p: Vector2, v: Vector2, sp: float) -> void:
	var dir := v / sp
	var enemy := 1 - team[i]
	if enemy == HAN and hero_alive:
		var dh := hero_pos - p
		if dh.length() < 1.9 and dh.normalized().dot(dir) > 0.1:
			imp[i] = 1.6
			hero_struck.emit(13.0 * clampf(sp / 9.0, 0.6, 1.2), p)
			return
	if enemy == HAN:
		for q in ally_pos.size():
			if ally_up[q] == 1 and ally_pos[q].distance_to(p) < 1.9:
				imp[i] = 1.6
				ally_struck.emit(q, 11.0)
				return
	killer = "기병 돌격" if sq_mode[s] == M_CHARGE else "말발굽"
	for j in query(p + dir * 0.9, 1.5, enemy):
		var sj := squad[j]
		var side := side_of(sj, -dir) if ranks else 0
		var braced: bool = ranks and CLASS[kind[j]] == C_INF and sq_brace[sj] == 1 and side == 0 and sq_open[sj] <= 0.0
		imp[i] = 0.85 if enemy != HAN else ram_gap
		if braced:
			# 세워 둔 창에 부딪친다: 말이 다치고 멈춘다
			vel[i] = -dir * 2.0
			imp[i] = 1.0
			kb[i] -= dir * 3.0
			_hit_side = 0
			damage(j, 2.6 * sq_power[s] / sq_guard[sj], dir, 2.0, 0.0, false)
			shake_ranks(sj, 2.4)
			killer = "세운 창"
			sq_spiked[s] += 1
			# 우리 기병은 창 앞에서 고삐를 챈다: 앞줄만 찔리고 나머지는 말이 놀라 물러선다(army.gd의 _rein)
			var deep := 1.0 if team[i] != HAN or randf() < 0.45 else 0.3
			damage(i, 5.2 * deep * sq_power[sj] / sq_guard[s], -dir, 1.0, 0.0, false)
			lower(s, 60.0 / float(maxi(8, sq_size[s])) * 0.5, "창에 걸림")
			return
		var foot: bool = CLASS[kind[j]] != C_CAV
		_hit_side = side
		var dmg: float = [0.85, 2.2, 1.5][CLASS[kind[j]]] * clampf(sp / 9.0, 0.5, 1.15) * (sq_power[s] if enemy != HAN else minf(sq_power[s], ram_top)) / sq_guard[sj]
		if side > 0 or sq_open[sj] > 0.0:
			dmg *= 1.3
		if enemy == HAN and sq_mode[s] != M_CHARGE:
			dmg *= trot
		damage(j, dmg, dir.rotated(randf_range(-0.6, 0.6)), 6.5 if foot else 3.0, randf_range(2.6, 4.6) if foot and randf() < 0.4 else 0.0, false)
		shake_ranks(sj, 6.0 if side == 0 else 16.0)
		sq_side[sj] = minf(1.0, sq_side[sj] + 0.12 * side)
		lower(sj, [0.7, 1.3, 1.9][side], "말에 치임")
		vel[i] = v * (0.88 if foot else 0.7)
		# 말도 상한다: 앞에서 부딪친 보병의 창, 상대 기병
		if side == 0 and sq_open[sj] <= 0.0:
			damage(i, [1.5, 0.5, 1.2][CLASS[kind[j]]] * randf_range(0.4, 1.6) / sq_guard[s], -dir, 0.4, 0.0, false)
		return


## 곁의 병사와 겹치지 않게 비켜선다. 곁을 살피는 셈이 가장 무거우므로 두 장에 한 번(영웅에게서 먼 병사는 네 장에 한 번)만 하고,
## 그 사이에는 기억해 둔 힘으로 고르게 밀린다
func _separate(i: int, p: Vector2, delta: float) -> Vector2:
	if (i + turn) & (1 if hero_pos.distance_squared_to(p) < 484.0 else 3) != 0:
		return p + nudge[i] * minf(1.0, delta * 10.0)
	var push := Vector2.ZERO
	var body: float = BODY[kind[i]]
	var riding := kind[i] == 4 and vel[i].length_squared() > 16.0
	var c := cell_of[i]
	if c < 0:
		nudge[i] = Vector2.ZERO
		return p
	var cx := c % GW
	var cz := c / GW
	for dz in range(-1, 2):
		var zz := cz + dz
		if zz < 0 or zz >= GH:
			continue
		for dx in range(-1, 2):
			var xx := cx + dx
			if xx < 0 or xx >= GW:
				continue
			var cc := zz * GW + xx
			for k in range(cell_start[cc], cell_start[cc + 1]):
				var j := cell_items[k]
				if j == i:
					continue
				var d := p - pos[j]
				var l2 := d.length_squared()
				var gap := SEP
				if kind[j] == 4 or body > SEP:
					if riding and team[j] != team[i]:
						continue
					gap = 1.9 if kind[j] == 4 and body > SEP else 1.3
				if l2 < gap * gap and l2 > 0.0001:
					var l := sqrt(l2)
					push += d / l * (gap - l)
	if hero_alive:
		var dh := p - hero_pos
		if hero_ride:
			dh -= hero_dir * clampf(dh.dot(hero_dir), -0.95, 1.05)
		var lh := dh.length()
		if lh < 1.1 and lh > 0.001:
			push += dh / lh * (1.1 - lh) * 2.0
	for r in range(0, riders.size(), 2):
		var dr := p - riders[r]
		if absf(dr.x) > 2.2 or absf(dr.y) > 2.2:
			continue
		dr -= riders[r + 1] * clampf(dr.dot(riders[r + 1]), -0.95, 1.05)
		var lr := dr.length()
		if lr < 0.9 and lr > 0.001:
			push += dr / lr * (0.9 - lr) * 2.0
	for b in range(0, bulk.size() if job[i] != J_PUSH else 0, 4):          # 미는 이들은 병기에 붙어 선다
		var q := p - Vector2(bulk[b], clampf(p.y, bulk[b + 1] - bulk[b + 2], bulk[b + 1] + bulk[b + 2]))
		var lq := q.length()
		if lq < bulk[b + 3]:
			push += (q / lq if lq > 0.05 else Vector2(1.0 if rnd[i] < 0.5 else -1.0, 0.0)) * (bulk[b + 3] - lq) * 1.6
	nudge[i] = push
	return p + push * minf(1.0, delta * 10.0)


func _clamp_field(p: Vector2, i: int) -> Vector2:
	if p == pos[i] and not Battlefield.torrent:          # 움직이지 않았다(불어난 물속에서는 조금씩 기어 나온다)
		return p
	p.x = clampf(p.x, ORIGIN.x + 2.0, ORIGIN.x + GW * CELL - 2.0)
	p.y = clampf(p.y, ORIGIN.y + 2.0, RIVER_Z - 6.2)
	if walls and kb[i].length_squared() > 9.0:
		var down := Bulwark.over(pos[i], p)
		if down != Vector2.INF:
			_topple(i)
			return down
	return Battlefield.camp_wall(p, pos[i], 0.6, state[i] == S_ROUT and team[i] == ZHAO)


## 벽 위에서 밀려 떨어진다: 아홉 자를 굴러 땅에서 멎는다
func _topple(i: int) -> void:
	if state[i] != S_DEAD:
		if state[i] != S_FLY:
			_kill(i, kb[i].normalized(), 1.5, kb_hero[i] == 1 if i < kb_hero.size() else false)
			fallen_off[team[i]] += 1
		state[i] = S_FLY
		hgt[i] = Bulwark.TOP
		kb[i] = kb[i].limit_length(5.0)


## 물에 휩쓸린다: 쓰러진 것으로 셈하고(사기·부대장·기수까지) 몸은 물결을 타고 떠내려간다
func sweep(i: int) -> void:
	if not alive(i):
		return
	var was := log_fallen
	var by := killer
	log_fallen = false              # 땅에 무기를 남기지 않는다
	killer = "강물"
	_hit_side = 0
	_kill(i, Vector2.ZERO, 0.0, false)
	killer = by
	log_fallen = was
	state[i] = S_SWEPT
	st_t[i] = 0.0
	fly_t[i] = 0.0
	lock_t[i] = 0.0
	kb[i] = Vector2.ZERO
	swept[team[i]] += 1


## 떠내려가는 몸: 물머리를 타고 구르다 뒤로 처지고, 숨이 다하면 가라앉는다
func _drift(i: int, delta: float) -> void:
	if hgt[i] < -50.0 or water == null:
		state[i] = S_DEAD
		hgt[i] = -100.0
		return
	fly_t[i] += delta
	var p := pos[i]
	var r := rnd[i]
	var want: Vector2 = water.flow(p, r)
	kb[i] = kb[i].lerp(want, 1.0 - exp(-(7.0 if fly_t[i] < 1.0 else 2.5) * delta))
	p += kb[i] * delta
	pos[i] = p
	phase[i] = fmod(phase[i] + delta * (0.9 + r * 0.8), 1.0)
	face[i] += delta * (r - 0.5) * 5.0 * clampf(1.6 - fly_t[i] * 0.25, 0.25, 1.0)
	var sink := maxf(0.0, fly_t[i] - 5.0 - r * 4.0) * 0.45
	hgt[i] = water.surface(p) - Battlefield.ground_at(p.x, p.y) - 0.12 - sink + sin(fly_t[i] * (3.0 + r * 2.0) + r * 20.0) * 0.16
	if sink > 1.3 or absf(p.x) > 118.0:
		state[i] = S_DEAD
		st_t[i] = 1.0
		hgt[i] = -100.0


func _resolve_attack(i: int, t: int, tp: Vector2, has_t: bool) -> void:
	if not has_t:
		return
	if pos[i].distance_to(tp) > REACH + 0.7 + (0.5 if ranks and t <= -2 else 0.0):
		return
	if t == -2:
		hero_struck.emit(5.0 if kind[i] != 2 else 12.0, pos[i])
		return
	if t <= -3:
		ally_struck.emit(-3 - t, 5.0 if kind[i] != 2 else 12.0)
		return
	var chance := 0.4
	var dmg := 1.0
	if team[i] == HAN:
		dmg *= han_bonus
	if ranks:
		var sa := squad[i]
		var st := squad[t]
		var side := side_of(st, (pos[i] - tp).normalized())
		dmg *= VERSUS[CLASS[kind[i]]][CLASS[kind[t]]] * sq_power[sa] / sq_guard[st] * rank_mult(st, side)
		if kind[i] == 3:
			dmg *= 0.45
		elif kind[i] == 2:
			dmg *= 2.2
		_hit_side = side
		if side > 0:
			sq_side[st] = minf(1.0, sq_side[st] + 0.05 * side)
			shake_ranks(st, 1.2 * side)
	var brawl := feuding > 0 and team[t] == team[i]
	if brawl:
		dmg *= FEUD_POWER
	if randf() < chance:
		killer = "이간" if brawl else ["보병", "쇠뇌병 칼", "기병 칼"][CLASS[kind[i]]]
		damage(t, dmg, (tp - pos[i]).normalized(), 2.0, 0.0, false)
	_hit_side = 0


## 다음 damage가 어느 쪽에서 들어오는가(0 앞 · 1 옆 · 2 뒤): 쓰러질 때 사기가 꺾이는 크기를 정한다
var _hit_side := 0
var _steady := false
## 영웅이 우리 부대와 떨어져 홀로 적진에 있는 정도 0~1(war.gd의 alone)
var lone := 0.0
## 대열이 선 부대가 영웅과 동료의 칼을 견디는 만큼(작을수록 단단하다)
var champ_k := 1.0


## 영웅·동료·쇠뇌처럼 밖에서 주는 피해. 방향과 대열을 따져 곱한 뒤 damage로 넘긴다.
func smite(j: int, amount: float, from: Vector2, dir: Vector2, knock: float, lift: float, by_hero: bool, pierce: float = 0.0) -> bool:
	if not ranks:
		return damage(j, amount, dir, knock, lift, by_hero)
	var s := squad[j]
	var side := side_of(s, from)
	_hit_side = side
	var closed := sq_open[s] <= 0.0 and sq_mode[s] != M_ROUT
	var m: float = CHAMP[side] * champ_k * (1.0 - lone_edge * lone) + pierce if closed else CHAMP_OPEN
	# 대열이 선 앞줄은 가볍게 맞아서는 움찔하지 않는다
	_steady = closed and side == 0 and pierce < 0.2
	var dead := damage(j, amount * m / sq_guard[s], dir, knock * (0.35 if _steady else 1.0), lift, by_hero)
	_steady = false
	_hit_side = 0
	return dead


## 필살기처럼 한꺼번에 휩쓰는 것: 흐트러진 부대는 모두 날아가고, 대열이 선 부대는 일부만 쓰러지고 나머지는 나동그라진다
func blast(j: int, amount: float, from: Vector2, dir: Vector2, knock: float, lift: float, by_hero: bool, odds: float = BLAST) -> bool:
	if not ranks:
		return damage(j, amount, dir, knock, lift, by_hero)
	var s := squad[j]
	_hit_side = mini(1, side_of(s, from))
	var all: bool = sq_mode[s] == M_ROUT or odds >= 0.5 or blast_t[j] <= 0.0
	if all and sq_mode[s] != M_ROUT:
		all = randf() < (maxf(odds, BLAST_OPEN) if sq_open[s] > 0.0 else odds)
	blast_t[j] = 1.4
	var dead := damage(j, amount if all else 0.9, dir, knock * (1.0 if all else 0.7), lift, by_hero)
	_hit_side = 0
	return dead


## 이 병사가 단단한 대열의 앞줄인가(방패와 창의 벽)
func wall(j: int, from: Vector2) -> bool:
	if not ranks or kind[j] >= 3:
		return false
	var s := squad[j]
	return sq_open[s] <= 0.0 and sq_mode[s] != M_ROUT and side_of(s, from) == 0


## 쇠뇌를 겨누어 쏘는 동작(맞는 셈은 부대 쪽에서 화살이 닿을 때)
func shoot(i: int, at: Vector2) -> bool:
	if not alive(i) or state[i] in [S_HIT, S_ROUT, S_ATTACK] or tgt[i] != -1:
		return false
	face[i] = yaw_of(at - pos[i])
	state[i] = S_ATTACK
	st_t[i] = randf_range(-0.12, 0.1)
	return true


## 방패로 막음: 조금 밀리고 번쩍일 뿐 다치지 않는다
func block(j: int, dir: Vector2) -> void:
	kb[j] += dir * 1.4
	flash[j] = 0.6
	cd[j] = maxf(cd[j], 0.25)


## 극병 찌르기 준비 자세: 공격 동작의 앞부분(prog)에 멈춰 한 방향을 보고, blink면 번쩍인다
func hold_pose(i: int, dir: Vector2, prog: float, blink: bool) -> void:
	state[i] = S_ATTACK
	st_t[i] = prog * ATTACK_T
	face[i] = yaw_of(dir)
	flash[i] = 0.95 if blink else 0.0


## 얼어붙는다(계책): 하던 것을 멈추고 두리번거린다
func stun(i: int, sec: float) -> bool:
	if not alive(i) or state[i] == S_ROUT or state[i] == S_FLY:
		return false
	state[i] = S_IDLE
	st_t[i] = 0.0
	lock_t[i] = sec
	face[i] += randf_range(-1.6, 1.6)
	flash[i] = 0.8
	tgt[i] = -1
	return true


## 바람에 떠밀린다: dir 쪽으로 push만큼 밀리고 sec초 동안 몸을 가누지 못한다
func blow(i: int, dir: Vector2, push: float, sec: float) -> void:
	if not alive(i) or state[i] == S_FLY:
		return
	kb[i] += dir * push * (0.75 + 0.5 * rnd[i])
	if state[i] == S_ROUT:
		return
	state[i] = S_HIT
	st_t[i] = 0.0
	tgt[i] = -1
	face[i] = yaw_of(dir) + (rnd[i] - 0.5) * 1.6
	lock_t[i] = maxf(lock_t[i], sec * (0.7 + 0.6 * rnd[i]))


## 한곳에서 터져 나가는 바람: r 안의 적(team)을 바깥으로 민다. 돌려줌: 밀린 수
func gale(at: Vector2, r: float, push: float, sec: float, t: int = ZHAO) -> int:
	var list := query(at, r, t)
	for i in list:
		var d := pos[i] - at
		var l := maxf(0.5, d.length())
		blow(i, d / l, push * (1.0 - 0.6 * l / r), sec)
		shake_ranks(squad[i], 2.2)
	return list.size()


## 찌르기를 내지른다: 앞으로 뛰어들며 공격 동작의 뒷부분을 마저 한다(평소 공격 판정은 건너뜀)
func release_thrust(i: int, dir: Vector2) -> void:
	lock_t[i] = 0.0
	state[i] = S_ATTACK
	st_t[i] = 0.64 * ATTACK_T
	face[i] = yaw_of(dir)
	flash[i] = 0.0
	kb[i] += dir * 7.0
	tgt[i] = -1
	retarget[i] = 0.9


## 맞은 병사가 번쩍이는 세기(한신이 친 것은 0.9). 병사끼리 주고받는 칼까지 환하게 번쩍이면
## 싸움터가 흰 종이 인형으로 뒤덮여 내 칼이 어디에 맞았는지 묻힌다.
const GLOW := {"동료": 0.75, "화살 비": 0.5, "세운 창": 0.4, "기병 돌격": 0.32, "말발굽": 0.3, "쇠뇌": 0.25}


## 병사 하나에게 피해. lift > 0 이면 쓰러질 때 날아간다.
func damage(j: int, amount: float, dir: Vector2, knock: float, lift: float, by_hero: bool) -> bool:
	if not alive(j) or _late.has(j):
		return false
	hp[j] -= amount
	flash[j] = maxf(flash[j], 0.9 if by_hero else float(GLOW.get(killer, 0.14)))
	kb[j] += dir * knock
	if walls:
		if kb_hero.size() < count:
			kb_hero.resize(count + 64)
		kb_hero[j] = 1 if by_hero else 0
	if hp[j] <= 0.0:
		lock_t[j] = 0.0
		_kill(j, dir, lift, by_hero)
		return true
	# 찌르기를 준비하는 극병은 움찔하지 않는다(쓰러뜨려야 멈춘다)
	if state[j] != S_ROUT and lock_t[j] <= 0.0 and not _steady:
		state[j] = S_HIT
		st_t[j] = 0.0
	return false


func _note_fallen(i: int, dir: Vector2) -> void:
	if log_fallen:
		fallen.append_array([pos[i].x, pos[i].y, dir.x, dir.y, float(kind[i] + 10 * team[i])])


## 한 장에 쓰러지는 병사는 열둘까지, 나머지는 다음 장으로(필살기 한 번에 수십이 쓰러지며 멈칫하지 않게)
const FALLS := 12
var _late := {}
var _falls := 0


func _fall_late() -> void:
	_falls = 0
	if _late.is_empty():
		return
	for j in _late.keys():
		if _falls >= FALLS:
			return
		var w: Array = _late[j]
		_late.erase(j)
		if alive(j):
			_kill(j, w[0], w[1], w[2])


func _kill(j: int, dir: Vector2, lift: float, by_hero: bool) -> void:
	if _falls >= FALLS:
		_late[j] = [dir, lift, by_hero]
		return
	_falls += 1
	var s := squad[j]
	if kind[j] == 4:
		lift = 0.0
		kb[j] = kb[j] * 0.3 + vel[j] * 0.4
	if lift > 0.0:
		state[j] = S_FLY
		vy[j] = lift
		hgt[j] = 0.05
		fly_t[j] = 0.0
	else:
		state[j] = S_DEAD
		st_t[j] = 0.0
		_note_fallen(j, dir)
	face[j] = yaw_of(-dir) if dir.length_squared() > 0.001 else face[j]
	kills[1 - team[j]] += 1
	if ranks:
		var by: String = "한신" if by_hero else killer
		kill_log[team[j]][by] = int(kill_log[team[j]].get(by, 0)) + 1
		var loss: float = 68.0 / float(maxi(10, sq_size[s])) * [1.0, 1.4, 1.9][_hit_side]
		# 벽처럼 선 대열은 한신 혼자 앞에서 몇을 베어도 덜 흔들린다
		if by_hero and _hit_side == 0 and sq_open[s] <= 0.0:
			loss *= 0.6
		if by_hero:
			loss *= awe * (1.0 - lone_fear * lone)
		lower(s, loss, "쓰러짐(한신)" if by_hero else "쓰러짐")
		shake_ranks(s, [2.0, 5.0, 8.0][_hit_side] * (0.5 * awe if by_hero else 1.0))
		if sq_captain[s] == j:
			sq_captain[s] = -2
			captain_fell.emit(s, by_hero)
	else:
		sq_morale[s] -= 2.2 if not by_hero else 3.0
	if sq_bearer[s] == j:
		lower(s, 10.0, "기수")
		sq_fallen[s] = Vector3(pos[j].x, pos[j].y, face[j])
		sq_bearer[s] = -2
	soldier_killed.emit(j, team[j], by_hero)


## 한 편의 옷·깃발 색을 바꾼다(가까운·먼 모델이 같은 재질을 쓴다)
func set_team_color(t: int, c: Color) -> void:
	for pair in mm_nodes:
		var mat: ShaderMaterial = pair[0].material_override
		mat.set_shader_parameter("han_col" if t == HAN else "zhao_col", c if t == HAN else c.darkened(0.06))
	if t == ZHAO:
		zhao_flag_col = c


## 편 전체 사기 바꾸기
func add_morale(t: int, amount: float) -> void:
	for s in sq_team.size():
		if sq_team[s] == t and sq_mode[s] != M_ROUT:
			sq_morale[s] += amount


func army_morale(t: int) -> float:
	var sum := 0.0
	var n := 0
	for s in sq_team.size():
		if sq_team[s] == t and sq_alive[s] > 0:
			var m := 0.0 if sq_mode[s] == M_ROUT else sq_morale[s]
			sum += clampf(m, 0.0, 100.0) * sq_alive[s]
			n += sq_alive[s]
	return sum / float(n) if n > 0 else 0.0


func alive_count(t: int) -> int:
	var n := 0
	for s in sq_team.size():
		if sq_team[s] == t:
			n += sq_alive[s]
	return n


func set_mode(t: int, mode: int, goal_offset: Vector2 = Vector2.ZERO) -> void:
	for s in sq_team.size():
		if sq_team[s] == t and sq_mode[s] != M_ROUT:
			sq_mode[s] = mode
			if mode == M_HOLD:
				sq_goal[s] = sq_anchor[s]
			elif goal_offset != Vector2.ZERO:
				sq_goal[s] = sq_anchor[s] + goal_offset


# ---------- 그리기 ----------
func _write_buffers() -> void:
	# 카메라 가까이는 자세한 모델, 멀리는 가벼운 모델. 카메라 한참 뒤와 전장 밖으로 사라진 병사는 그리지 않는다.
	var cam := get_viewport().get_camera_3d()
	var cp := Vector2(1e6, 1e6)
	var cf := Vector2.ZERO
	if cam != null:
		var g := cam.global_transform
		cp = Vector2(g.origin.x, g.origin.z)
		var f2 := Vector2(-g.basis.z.x, -g.basis.z.z)
		if f2.length_squared() > 0.0001:
			cf = f2.normalized()
	var near2 := near_dist * near_dist
	for k in mm_nodes.size():
		if mm_counts[k] == 0:
			continue
		# 배열이 하나만 참조되게 해서 쓰기마다 통째로 복사되지 않게 한다
		var buf: PackedFloat32Array = mm_bufs[k]
		mm_bufs[k] = PackedFloat32Array()
		var cap: int = mm_caps[k]
		var nn := 0
		var nf := 0
		var members: PackedInt32Array = kind_members[k]
		var sc := 1.12 if k == 2 else 1.0
		for i in members:
			if hgt[i] < -50.0:
				continue
			var p := pos[i]
			var rel := p - cp
			if rel.dot(cf) < -8.0:
				continue
			var o: int
			if rel.length_squared() < near2:
				o = nn * 16
				nn += 1
			else:
				o = (cap + nf) * 16
				nf += 1
			var yaw := face[i]
			var c := cos(yaw)
			var s := sin(yaw)
			buf[o] = c * sc
			buf[o + 1] = 0.0
			buf[o + 2] = s * sc
			buf[o + 3] = p.x
			buf[o + 4] = 0.0
			buf[o + 5] = sc
			buf[o + 6] = 0.0
			# 누운 병사는 움직이지 않으니 땅 높이를 한 번만 잰다
			if state[i] != S_DEAD or st_t[i] < 1.0:
				gnd[i] = Battlefield.ground_at(p.x, p.y)
			buf[o + 7] = hgt[i] + gnd[i]
			buf[o + 8] = -s * sc
			buf[o + 9] = 0.0
			buf[o + 10] = c * sc
			buf[o + 11] = p.y
			# 동작 번호와 시간값(soldier.gdshader): 0 서기 · 1 걷기 · 2 공격 · 3 맞음 · 4 쓰러짐 · 5 달아남 · 6 날아감 · 7 병기를 민다
			var anim := 0.0
			var at := 0.0
			match state[i]:
				S_IDLE:
					if grip[i] == 1:
						anim = 7.0
						at = phase[i]
				S_WALK:
					anim = 7.0 if grip[i] == 1 else 1.0
					at = phase[i]
				S_ATTACK:
					anim = 2.0
					at = st_t[i] / ATTACK_T
				S_HIT:
					anim = 3.0
					at = st_t[i] / 0.35
				S_DEAD:
					if fly_t[i] > 0.0:
						# 날아갔다 떨어진 병사는 날아간 동작의 마지막(누운) 자세
						anim = 6.0
						at = 1.0
					else:
						anim = 4.0
						at = st_t[i]
				S_ROUT:
					anim = 5.0
					at = phase[i]
				S_SWEPT:
					# 무기를 놓치고 허우적거린다: 몸이 눕고 구르며 가운데가 물낯에 떠 있다
					anim = 5.0
					at = phase[i]
					var tl := 1.25 + sin(fly_t[i] * (1.3 + rnd[i]) + rnd[i] * 9.0) * 0.75
					var ct := cos(tl)
					var sn := sin(tl)
					buf[o + 1] = sn * s * sc
					buf[o + 2] = ct * s * sc
					buf[o + 5] = ct * sc
					buf[o + 6] = -sn * sc
					buf[o + 9] = sn * c * sc
					buf[o + 10] = ct * c * sc
					buf[o + 3] -= sn * s * 0.95
					buf[o + 7] -= ct * 0.95
					buf[o + 11] -= sn * c * 0.95
				S_FLY:
					anim = 6.0
					# 남은 체공 시간으로 0~1 진행도(땅에 닿을 때 한 바퀴가 끝남)
					var left := (vy[i] + sqrt(maxf(0.0, vy[i] * vy[i] + 44.0 * maxf(hgt[i], 0.0)))) / 22.0
					at = fly_t[i] / maxf(0.05, fly_t[i] + left)
			buf[o + 12] = anim
			buf[o + 13] = at
			buf[o + 14] = rnd[i]
			buf[o + 15] = float(team[i]) + minf(flash[i], 0.95)
		var near_mm: MultiMesh = mm_nodes[k][0].multimesh
		var far_mm: MultiMesh = mm_nodes[k][1].multimesh
		var near_buf := buf.slice(0, cap * 16)
		near_mm.buffer = near_buf
		near_mm.visible_instance_count = nn
		var shade_mm: MultiMesh = mm_shade[k].multimesh
		shade_mm.buffer = near_buf
		shade_mm.visible_instance_count = nn
		var far_buf := buf.slice(cap * 16)
		far_mm.buffer = far_buf
		far_mm.visible_instance_count = nf
		mm_spots[k][0].buffer = near_buf
		mm_spots[k][0].visible_instance_count = nn
		mm_spots[k][1].buffer = far_buf
		mm_spots[k][1].visible_instance_count = nf
		mm_bufs[k] = buf


func _update_flags() -> void:
	if flag_cloth == null:
		return
	if flag_cloth.multimesh.instance_count < sq_team.size():          # 싸우는 동안 새 분대가 섰다(새 충차를 미는 공병)
		flag_cloth.queue_free()
		flag_poles.queue_free()
		make_flags()
	var cloth := flag_cloth.multimesh
	var poles := flag_poles.multimesh
	for s in sq_team.size():
		var b := sq_bearer[s]
		var t: Transform3D
		var tp: Transform3D
		if b >= 0 and alive(b):
			var p := pos[b]
			var yaw := face[b] + PI * 0.5
			var gy := hgt[b] + Battlefield.ground_at(p.x, p.y)
			t = Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, gy + 3.2, p.y))
			tp = Transform3D(Basis(), Vector3(p.x - 0.05, gy + 1.8, p.y))
		elif b == -2:
			var f := sq_fallen[s]
			var lay := Basis(Vector3.UP, f.z) * Basis(Vector3.RIGHT, -1.35)
			var fy := Battlefield.ground_at(f.x, f.y)
			t = Transform3D(lay, Vector3(f.x, fy + 0.15, f.y) + lay * Vector3(0, 1.4, 0))
			tp = Transform3D(lay, Vector3(f.x, fy + 0.12, f.y) + lay * Vector3(0, 1.8, 0) * 0.5)
		else:
			t = Transform3D(Basis().scaled(Vector3(0.001, 0.001, 0.001)), Vector3(0, -50, 0))
			tp = t
		cloth.set_instance_transform(s, t)
		poles.set_instance_transform(s, tp)
