extends RefCounted
## 성을 두고 싸워 이긴 뒤의 볼거리(지도 싸움만): 영웅이 성문 앞에 서고, 백성이 밥과 술을 들고 나와 길 양옆에서 맞는다(簞食壺漿).
## 빼앗은 성이면 성가퀴의 깃발이 문에서부터 하나씩 우리 것으로 바뀐다.
## 『사기』 고조본기에 유방이 관중에 들었을 때 "秦人大喜，爭持牛羊酒食獻饗軍士"라 했다 — history.md 29절

const Battlefield = preload("res://src/battle/battlefield.gd")
const Crowd = preload("res://src/battle/crowd.gd")
const Army = preload("res://src/battle/army.gd")
const Rampart = preload("res://src/battle/rampart.gd")

const CUT := 1.7                       # 마지막 한 칼을 보여 준 뒤 성문으로
const LEN := 8.6                       # 모두 이만큼(초). 단추로 넘길 수 있다

var b                                  # battle.gd
var base := Transform3D.IDENTITY
var taken := false                     # 빼앗은 성
var head := 14.4                       # 영웅이 서는 자리(성문의 틀에서 z). 지키는 싸움에서는 영웅이 성문 가까이(세계 z 15.6 너머)로 가지 못한다
var _on := false
var _order := []
var _turned := 0
var _crew := false


## 이 싸움에 있을까
static func due(battle) -> bool:
	return battle.campaign and battle.story == null and Battlefield.layout in ["siege", "defend"] and battle.field.folk != null and not (Battlefield.Bulwark.on and Battlefield.Bulwark.held == 0)


func _init(battle) -> void:
	b = battle
	taken = Battlefield.layout == "siege"
	base = b.field.folk.frame
	if not taken:
		head = base.origin.z - 14.2


func _at(x: float, z: float, y := 0.0) -> Vector3:
	return base * Vector3(x, y, z)


func _flat(x: float, z: float) -> Vector2:
	var p := _at(x, z)
	return Vector2(p.x, p.z)


## t = 이긴 뒤 초. 카메라 [자리, 보는 곳] 또는 빈 것(아직)
func tick(t: float) -> Array:
	if t < CUT:
		return []
	if not _on:
		_on = true
		_begin()
	if taken:
		_turn(t - CUT)
	var u := smoothstep(0.0, 1.0, clampf((t - CUT) / (LEN - CUT + 0.6), 0.0, 1.0))
	return [_at(lerpf(4.3, 3.0, u), head + lerpf(8.4, 6.0, u), lerpf(2.75, 2.25, u)), _at(lerpf(-0.9, -0.4, u), lerpf(4.0, 1.0, u), lerpf(2.6, 3.7, u))]


func _begin() -> void:
	var war = b.war
	if b.ring != null:
		b.ring.clear()
	# 적은 달아났고, 문 앞의 쓰러진 이들은 치웠다
	for u in war.army.alive_units(1):
		war.army.vanish(u)
	for s in b.crowd.sq_team.size():
		if b.crowd.sq_team[s] == Crowd.ZHAO:
			b.crowd.vanish_squad(s)
	var gate := _flat(0.0, 8.0)
	for i in b.crowd.count:
		if b.crowd.state[i] == Crowd.S_DEAD and b.crowd.pos[i].distance_to(gate) < 30.0:
			b.crowd.hgt[i] = -100.0
	if b.officer != null and is_instance_valid(b.officer):
		b.officer.visible = false
	if war.siege != null and not war.siege.mine:
		war.siege.clear_way()
	if war.king != null and war.king.man != null and is_instance_valid(war.king.man):
		war.king.man.visible = false
	# 영웅과 동료가 성문을 바라보고 선다
	var yaw := base.basis.get_euler().y + PI
	var h: Vector2 = _flat(0.35, head + 0.5)
	b.hero.control = false
	b.hero.position = Vector3(h.x, b.ground_y(h), h.y)
	b.hero.yaw = yaw
	if b.hero.horse != null:
		b.hero.horse.settle_on(yaw)          # 걸어서 싸우던 사람도 말을 타고 들어간다
	for i in b.allies.size():
		var q: Vector2 = [_flat(-1.35, head + 1.5), _flat(2.1, head + 1.9), _flat(-2.9, head + 2.2)][mini(i, 2)]
		b.allies[i].place(q, yaw)
		b.crowd.ally_pos[i] = b.allies[i].pos2()
	# 우리 군사는 길 양옆에 줄지어 선다
	var n := 0
	for u in war.army.alive_units(0):
		var spot := _flat([-15.5, 15.5, -15.5, 15.5][n % 4], head + 3.0 + 8.0 * int(n / 2))
		if u.kind == Army.CAV or n >= 4:
			war.army.place(u, _flat(-24.0 + 12.0 * (n % 5), head + 26.0), yaw)
			continue
		war.army.place(u, spot, yaw)
		n += 1
	b.field.folk.welcome(head)
	b.field.folk.on_wall(Rampart.H, Rampart.GH, 16)
	b.show_hud = false
	if taken and b.field.zhao_flags != null:
		var mm: MultiMesh = b.field.zhao_flags.multimesh
		var d := []
		for i in mm.instance_count:
			var o := mm.get_instance_transform(i).origin - base.origin
			d.append([absf(o.x) + (0.0 if o.y > Rampart.GH - 0.5 else 4.0), i])
		d.sort_custom(func(p, q) -> bool: return p[0] < q[0])
		_order = d.map(func(e): return e[1])
	Game.sfx("horn", -8.0)


## 깃발이 문 위에서부터 바깥으로 바뀌고, 성 위의 군사도 우리 군사가 된다
func _turn(u: float) -> void:
	var due_ := int(clampf((u - 0.7) / 3.6, 0.0, 1.0) * _order.size())
	while _turned < due_:
		Battlefield.turn_flag(b.field.zhao_flags.multimesh, _order[_turned], b.our_color(), Battlefield.Banner.OURS)
		_turned += 1
		if _turned % 6 == 1:
			Game.sfx("drum", -9.0, randf_range(0.92, 1.08))
	if not _crew and u > 0.6:
		_crew = true
		for m in b.field.city.get("men", []):
			(m.material_override as ShaderMaterial).set_shader_parameter("han_col", b.our_color())
		Rampart.hang(b.field.city, b.our_color())
