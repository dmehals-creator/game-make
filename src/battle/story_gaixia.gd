extends "res://src/battle/story.gd"
## 열전 — 우희 「해하의 밤 · 사면초가」(기원전 202년 12월).
## 사방에서 들려오는 초의 노래가 우리 군사의 마음을 허문다. 노래하는 세 진영을 잠재우면 밤이 고요해지고,
## 항우의 팔백 기가 에움을 뚫고 떠난다. 동틀 녘, 관영의 추격 기병이 그 길목을 지나지 못하게 우희가 마지막까지 막아선다.

const Field = preload("res://src/battle/gaixia_field.gd")

enum { SONG, HUSH, HOLD }
## [쉬움, 보통, 어려움]. drain = 노래하는 진영 하나가 1초에 깎는 사기, need = 자리를 차지하고 다 쫓아내는 데 걸리는 초,
## every = 새 부대가 조여 오는 사이, vigor = 우리 힘의 곱, hold = 길목을 지키는 초, pass = 이만큼 놓치면 항우가 따라잡힌다
const BOOK := {
	"drain": [0.14, 0.2, 0.26], "need": [8.0, 9.5, 11.0], "every": [36.0, 30.0, 26.0], "vigor": [1.5, 1.28, 1.12], "ward": [1.25, 1.06, 1.0],
	"hold": [34.0, 38.0, 42.0], "pass": [60, 48, 40], "chief_hp": [210.0, 260.0, 310.0],
}
const DIRS := [["서쪽", Vector2(-1.0, -0.25)], ["동쪽", Vector2(1.0, -0.25)], ["북쪽", Vector2(0.15, -1.0)], ["북서쪽", Vector2(-0.75, -0.7)], ["북동쪽", Vector2(0.75, -0.7)]]
const SIDE := ["서쪽", "동쪽", "북쪽"]
const CAMP_R := 9.0
const EXIT := Vector2(0.0, -97.0)      # 항우가 떠나간 쪽
const POST := Vector2(0.0, -70.0)      # 부서진 목책의 길목
const REACH := 36.0                    # 길목에서 이보다 멀리 떠날 수 없다

var stage := SONG
var sing := [1.0, 1.0, 1.0]            # 진영마다 아직 노래하는 정도(0~1)
var quiet := 0                         # 멎은 노래
var passed := 0                        # 길목을 지나간 추격 기병
var hold_t := 0.0
var _guards: Array = []
var _sent := 0
var _dir := -1
var _leak := 0.0
var _voices: Array = []                # 세 진영의 노랫소리
var _part := -1                        # 볼거리의 마디
var _part_t := 0.0
var _last := 0                         # 마지막으로 멎은 진영
var _hit := {}
var _blown := 0
var _chasers: Array = []
var _wave_n := 0
var _fence_cd := 0.0
var _said := {}
var _dance := -1.0
var _back := 0                         # 노래가 멎은 뒤 돌아온 군사


# ---------- 앞 이야기 ----------
## 밤의 장막 둘레: 걸어서 싸운다
func rides() -> bool:
	return false


func cards() -> Array:
	return [["해하의 밤 — 기원전 202년 12월", "군사는 적고 양식은 다했다. 한군이 여러 겹으로 에워쌌다", 3.8],
		["사방에서 초의 노래가 들려왔다", "“한이 벌써 초를 다 얻었는가. 어찌 초나라 사람이 이리도 많은가”", 4.2],
		["항우가 일어나 장막에서 술을 마셨다", "눈물이 몇 줄기 흐르고, 곁의 사람도 모두 울어 고개를 들지 못했다", 9.6],
		["우희가 칼을 든다", "노래를 멎게 하고, 항우를 떠나보낸다", 4.4]]


func on_card(n: int) -> void:
	if n == 2:
		battle.say("xiangyu", "x_gaixia", 4, 0.3)


func shot(n: int, u: float) -> Array:
	match n:
		0:
			return [Vector3(26.0 - u * 5.0, 24.0 + u * 2.0, 43.0), Vector3(-16.0, 14.0, -52.0)]
		1:
			# 모닥불 곁에서 노래하는 군사들의 얼굴을 본다
			var c: Vector2 = Field.CAMPS[0]
			var to := (Field.HOME - c).normalized()
			var side := Vector2(-to.y, to.x)
			var a := c + to * (0.9 - u * 0.4) + side * (5.4 - u * 1.2)
			var b := c - to * 9.5 + side * 0.4
			return [Vector3(a.x, 1.75, a.y), Vector3(b.x, 1.75, b.y)]
		2:
			return [Vector3(-1.6 - u * 0.7, 1.75, 8.6 + u * 1.3), Vector3(-4.3, 1.75, 14.2)]
	return [Vector3(1.7 - u * 0.5, 1.35, 4.3 + u * 0.5), Vector3(0.0, 1.2, 8.0)]


# ---------- 군대 ----------
func muster(w) -> void:
	super(w)
	var army = w.army
	army.vigor[0] = float(army.vigor[0]) * float(Game.arg_value("--us-vigor", str(BOOK.vigor[lv()])))
	army.ward[0] = float(BOOK.ward[lv()])
	army.tide_hi = 60.0
	w.waves = []
	_next_wave(1.2)
	battle.field.extra.choirs(w.crowd)
	_start_songs()


## 세 진영에 하나씩 지키는 보병을 두고, 쇠뇌는 북쪽에, 기병은 옆에서 돈다
func arrange(inf: Array, bow: Array, cav: Array, _z: float) -> void:
	_guards = []
	for i in inf.size():
		if i < 3:
			_guards.append(inf[i])
			inf[i].name = SIDE[i] + " 진영"
			war.army.place(inf[i], _post_of(i), Crowd.yaw_of(Field.HOME - _post_of(i)))
		else:
			war.army.place(inf[i], Vector2(-6.0 + 14.0 * (i - 3), -40.0), 0.0)
	for i in bow.size():
		war.army.place(bow[i], Vector2(-2.0 + 14.0 * i, -50.0), 0.0)
	for i in cav.size():
		var p := Vector2(50.0 if i % 2 == 0 else -50.0, -4.0)
		war.army.place(cav[i], p, Crowd.yaw_of(Field.HOME - p))


## 진형은 고른 대로 두되, 항우의 장막 앞(앞 이야기를 보여 주는 자리)은 비운다
func arrange_ours(ours: Array) -> void:
	for u in ours:
		if u.pos.y > 0.0 and absf(u.pos.x + 2.0) < 12.0:
			war.army.place(u, Vector2(-18.0 if u.kind == Army.BOW else 20.0, 3.0), u.face)


func _post_of(k: int) -> Vector2:
	var c: Vector2 = Field.CAMPS[k]
	return c + (Field.HOME - c).normalized() * 6.5


func posts() -> Array:
	return _guards


func mindless() -> bool:
	return stage != SONG


func mute() -> bool:
	return stage == HUSH


func _next_wave(early: float = 1.0) -> void:
	_sent += 1
	var pick := randi() % DIRS.size()
	while pick == _dir:
		pick = randi() % DIRS.size()
	_dir = pick
	var d: Vector2 = (DIRS[pick][1] as Vector2).normalized()
	var m: float = 80.0 + [-6.0, 0.0, 6.0][lv()]
	var hp: float = 1.6 * [0.88, 1.0, 1.1][lv()]
	var units := [[Army.CAV, "한의 기병", 24, m, hp, 40.0]] if _sent % 2 == 0 else [[Army.INF, "한의 보병", 60, m, hp, 34.0]]
	var at := Field.HOME + d * 52.0
	at = Vector2(clampf(at.x, -56.0, 56.0), clampf(at.y, -66.0, 12.0))
	war.waves.append({"name": "한군", "t": float(BOOK.every[lv()]) * early, "units": units, "side": "", "where": DIRS[pick][0], "warned": false,
		"spots": [at], "to": Field.HOME})


# ---------- 노랫소리 ----------
## 세 갈래 노래를 함께 튼다: 한 진영이 멎으면 그 목소리만 빠진다
func _start_songs() -> void:
	for n in ["song_w", "song_e", "song_n"]:
		var p := AudioStreamPlayer.new()
		p.bus = "Music"
		p.stream = load("res://assets/audio/music/%s.ogg" % n)
		p.stream.loop = true
		p.stream.loop_offset = 0.0
		p.volume_db = -40.0
		add_child(p)
		_voices.append(p)


func _song_tick(delta: float) -> void:
	for p in _voices:
		if p.is_inside_tree() and not p.playing and stage == SONG:
			p.play()
	var h: Vector2 = battle.hero.pos2()
	for k in _voices.size():
		var p: AudioStreamPlayer = _voices[k]
		var near := 1.0 - smoothstep(12.0, 70.0, h.distance_to(Field.CAMPS[k]))
		var want := lerpf(-13.0, -5.5, near) + linear_to_db(maxf(0.004, float(sing[k])))
		if battle.phase == "intro":
			want = -5.0
		if float(sing[k]) <= 0.0:
			want = -60.0
		p.volume_db = lerpf(p.volume_db, want, 1.0 - exp(-delta * 2.6))


func _process(delta: float) -> void:
	if stage == SONG or stage == HUSH:
		_song_tick(delta)


# ---------- 싸우는 동안 ----------
func tick(delta: float) -> void:
	super(delta)
	_fence_cd = maxf(0.0, _fence_cd - delta)
	if war.clock < 1.0 and stage == SONG and Game.arg_value("--story-at", "") in ["hush", "hold"]:
		# 시험·사진: 뒤의 마디부터 본다
		quiet = 3
		for k in 3:
			sing[k] = 0.0
			battle.field.extra.hush(k)
		_silence()
		if Game.arg_value("--story-at", "") == "hold":
			_dawn()
	match stage:
		SONG:
			_guards_tick()
			_camps_tick(delta)
			_drain(delta)
			if war.waves.is_empty() and war.army.alive_units(1).size() < 7:
				_next_wave()
		HUSH:
			_hush_tick(delta)
		HOLD:
			_hold_tick(delta)


## 지키는 부대는 제 진영을 떠나지 않고, 가까이 온 부대에게만 덤빈다
func _guards_tick() -> void:
	for k in _guards.size():
		var g = _guards[k]
		if g.broken or float(sing[k]) <= 0.0:
			continue
		var c: Vector2 = Field.CAMPS[k]
		var near = war.army.nearest_foe(g)
		var hero_near: bool = battle.hero.state != "dead" and battle.hero.pos2().distance_to(c) < 14.0
		if near != null and near.pos.distance_to(c) < 17.0:
			if g.order != Army.ATTACK or g.target != near:
				war.army.order(g, Army.ATTACK, Vector2.INF, near, "story")
		elif hero_near:
			if g.order != Army.HUNT:
				war.army.order(g, Army.HUNT, Vector2.INF, null, "story")
		elif g.pos.distance_to(_post_of(k)) > 5.0:
			if g.order != Army.MOVE:
				war.army.order(g, Army.MOVE, _post_of(k), null, "story")
		elif g.order != Army.HOLD:
			war.army.order(g, Army.HOLD, _post_of(k), null, "story")


## 자리를 차지하고 있으면 노래하던 군사들이 하나둘 달아난다
func _camps_tick(delta: float) -> void:
	for k in 3:
		if float(sing[k]) <= 0.0:
			continue
		var c: Vector2 = Field.CAMPS[k]
		var pr := press_on(c, CAMP_R)
		var w: float = pr[0]
		if w >= 10.0 and w > float(pr[1]) * 1.1:
			if not _said.has("hold%d" % k):
				_said["hold%d" % k] = true
				battle.hud.note("%s 진영을 밀어냈다 — 자리를 지키면 노래가 멎는다" % SIDE[k], true)
				Game.sfx("drum", -2.0, 1.1)
			battle.field.extra.scatter(k, delta / float(BOOK.need[lv()]) * clampf(w / 30.0, 0.6, 1.5))
		sing[k] = battle.field.extra.singing(k)
		if float(sing[k]) <= 0.02:
			_silenced(k)


## 칼이 노래하는 군사들에게 닿았다
func hero_swung(inside: Callable, dir: Vector2, heavy: bool) -> int:
	if stage != SONG:
		return 0
	var n: int = battle.field.extra.cut(inside, dir, heavy, battle.hero.pos2())
	if n > 0:
		battle._hero_kill(n)
		battle.hero.momentum = minf(100.0, battle.hero.momentum + 0.5 * n)
	return n


func _silenced(k: int) -> void:
	sing[k] = 0.0
	_last = k
	quiet += 1
	war.stats["quiet"] = quiet
	battle.field.extra.hush(k)
	var g = _guards[k] if k < _guards.size() else null
	if g != null and not g.broken:
		war.army.shock(g, 30.0, 90.0, "노래가 멎음")
	for u in war.army.alive_units(0):
		war.army.cheer(u, 15.0)
	war.army.add_tide(10.0)
	battle.hero.momentum = minf(100.0, battle.hero.momentum + 25.0)
	if quiet >= 3:
		_silence()
		return
	battle.hud.banner("%s 노래가 멎었다" % SIDE[k], "우리 군사가 고개를 든다 — %s" % ["", "두 곳이 남았다", "한 곳이 남았다"][quiet], true, 2.8)
	battle.say(battle.hero_id, "y_song", 5, 0.5)
	Game.sfx("gong", -5.0, 1.1)
	Game.sfx("roar", -8.0, 1.1)


## 노래가 마음을 허문다. 우희의 춤이 깊어지면 곁의 군사는 노래를 잊는다
func _drain(delta: float) -> void:
	_leak += delta
	if _leak < 1.0:
		return
	_leak -= 1.0
	var loud := float(sing[0]) + float(sing[1]) + float(sing[2])
	if loud <= 0.0:
		return
	var h: Vector2 = battle.hero.pos2()
	var dance: int = war.gift.level()
	var low := 100.0
	for u in war.army.alive_units(0):
		var near: bool = u.pos.distance_to(h) < 16.0 and battle.hero.state != "dead"
		var keep := 1.0 - dance / 3.0 if near else 1.0
		for s in u.squads:
			if war.crowd.sq_mode[s] != Crowd.M_ROUT:
				war.crowd.lower(s, float(BOOK.drain[lv()]) * loud * keep, "초의 노래")
				if near and dance >= 2:
					war.crowd.sq_morale[s] = minf(90.0, war.crowd.sq_morale[s] + 0.9 * (dance - 1))
		low = minf(low, u.morale)
	if dance >= 2:
		war.tip("dance", "춤이 깊어지면 곁의 군사가 노래를 잊는다")
	if low < 34.0 and not _said.has("low"):
		_said["low"] = true
		battle.hud.note("군사들이 고향 노래에 고개를 떨군다 — 노래를 멎게 하라", false)


# ---------- 고요와 팔백 기 ----------
func _silence() -> void:
	stage = HUSH
	war.waves = []
	war.stats["hush"] = int(war.clock)
	war.army.tide_lo = -90.0
	battle.hero.control = false
	battle.hero.inv_t = 60.0
	for u in war.army.alive_units(1):
		u.frozen = 90.0
	for u in war.army.alive_units(0):
		war.army.order(u, Army.HOLD, Vector2.INF, null, "story")
	battle.hud.banners.clear()
	Game.music("", 0.0)
	cine(0.45, 2.6)
	_to_part(0)


func _to_part(n: int) -> void:
	_part = n
	_part_t = 0.0
	_aim()
	battle._cine_snap = true
	var f = battle.field.extra
	match n:
		0:
			battle.hud.banner("노래가 모두 멎었다", "바람 소리만 남았다", true, 3.2)
			battle.say(battle.hero_id, "y_last", 6, 0.9)
			Game.air("wind", 0.55)
		1:
			# 항우가 오추마에 오른다. 그 앞을 한군이 막아선다
			f.mount()
			battle.hud.banners.clear()
			battle.hud.banner("항우가 오추마에 올랐다", "따르는 자 팔백여 기", true, 3.0)
			battle.say("xiangyu", "x_ride", 7, 0.5)
			_open_lane()
			_block_lane()
		2:
			f.ride()
			_stand(battle.hero, Vector2(-10.5, 2.0), PI * 0.5)
			Game.sfx("horn", -2.0, 0.8)
			Game.sfx("roar", 0.0)
			Game.sfx("gallop", 0.0)
		3:
			Game.sfx("gallop", 2.0, 0.92)


func _stand(who, p: Vector2, yaw: float) -> void:
	who.position = battle.gpos(p, 0.0)
	who.yaw = yaw
	who.doll.rotation.y = yaw


## 우리 군사가 길 양옆으로 갈라서고, 우희는 말 위의 항우를 올려다본다
func _open_lane() -> void:
	var n := [0, 0]
	for u in war.army.alive_units(0):
		var s := 0 if u.pos.x < 0.0 else 1
		if n[s] > n[1 - s] + 1:
			s = 1 - s
		var p := Vector2((-1.0 if s == 0 else 1.0) * (24.0 + 13.0 * (n[s] / 2)), -8.0 + 13.0 * (n[s] % 2))
		n[s] += 1
		war.army.place(u, p, PI)
	var to: Vector2 = Field.KING - Vector2(0.1, 9.9)
	_stand(battle.hero, Vector2(0.1, 9.9), atan2(to.x, to.y))
	for i in battle.allies.size():
		_stand(battle.allies[i], Vector2(-13.0 - 1.6 * i, 5.5 - 3.4 * i), PI * 0.5)


## 길을 막아선 한군 — 팔백 기가 이들을 뚫는다
func _block_lane() -> void:
	for q in [["앞을 막은 한군", Vector2(-3.0, -21.0)], ["둘째 겹", Vector2(3.0, -39.0)], ["셋째 겹", Vector2(-1.0, -57.0)]]:
		var u = war.army.join_unit(1, Army.INF, q[0], q[1], 0.0, 60, 70.0, 1.0, 0.0)
		if u != null:
			war.army.place(u, q[1], 0.0)
			u.frozen = 90.0
	battle._rebuild_flags()


func _voice_sec(who: String, key: String, least: float) -> float:
	return maxf(least, Game.voice_len()) if Game.voice_who == who else least


func _hush_tick(delta: float) -> void:
	var rdt := delta / maxf(Engine.time_scale, 0.0001)
	_part_t += rdt
	var f = battle.field.extra
	# 첫 장면은 싸우던 손이 그대로 넘겨 버리지 않게 조금 더 기다린다
	var skip: bool = _part_t > (1.8 if _part == 0 else 0.7) and battle.skip_pressed()
	_aim()
	match _part:
		0:
			if skip or _part_t > 5.4:
				_to_part(1)
		1:
			if skip or _part_t > _voice_sec("xiangyu", "x_ride", 5.2) + 0.8:
				_to_part(2)
		2:
			Game.shake = maxf(Game.shake, 0.5 * smoothstep(0.6, 1.4, _part_t))
			_ride_blow()
			if skip or f.front() < -24.0:
				_to_part(3)
		3:
			var z: float = f.front()
			Game.shake = maxf(Game.shake, 0.35)
			_ride_blow()
			if z < Field.WALL_Z + 1.5 and f.break_wall():
				Game.sfx("crack", 1.0)
				Game.add_shake(1.2)
			if (skip or z < -104.0) and not _said.has("rode"):
				_said["rode"] = true
				_part_t = 0.0
				battle.hud.banners.clear()
				battle.hud.banner("쓰러진 한군 %d" % _blown, "팔백 기가 에움을 뚫고 나갔다", true, 2.8)
				Game.sfx("roar", -4.0, 0.85)
			elif _said.has("rode") and (skip or _part_t > 2.9):
				_dawn()


## 볼거리의 카메라: 멎은 진영 위로 떠오르기 → 우희 어깨 너머 말 위의 항우 → 말들이 스쳐 가는 길가 → 뒤쫓아 내려다보기
func _aim() -> void:
	var z: float = battle.field.extra.front()
	match _part:
		0:
			var c: Vector2 = Field.CAMPS[_last]
			var u := clampf(_part_t / 5.0, 0.0, 1.0)
			battle.cine_pos = Vector3(c.x * 0.62, 7.0 + u * 13.0, c.y + 17.0 + u * 10.0)
			battle.cine_look = Vector3(c.x * 0.8, 1.0 + u * 3.0, c.y - u * 14.0)
		1:
			var u := _part_t / 6.5
			battle.cine_pos = Vector3(0.7 - u * 0.5, 1.75, 6.2 + u * 0.7)
			battle.cine_look = Vector3(-2.6, 2.35, 13.6)
		2:
			battle.cine_pos = Vector3(9.4, 1.5, -5.5)
			battle.cine_look = Vector3(0.0, 1.9, maxf(z, -26.0))
		3:
			battle.cine_pos = Vector3(10.5, 8.6, maxf(z, -76.0) + 21.0)
			battle.cine_look = Vector3(-0.5, 0.6, maxf(z, -86.0) - 5.0)


## 말이 달려 나간 자리: 길 위의 한군이 튕겨 나간다
func _ride_blow() -> void:
	var crowd = war.crowd
	var z: float = battle.field.extra.front()
	crowd.killer = "팔백 기"
	for i in crowd.count:
		if _hit.has(i) or crowd.team[i] == 0 or not crowd.alive(i):
			continue
		var p: Vector2 = crowd.pos[i]
		if absf(p.x) > Field.LANE + 3.0 or p.y < z - 1.2 or p.y > z + 10.0:
			continue
		_hit[i] = true
		var dir := Vector2(clampf(p.x * 0.16, -1.0, 1.0) + randf_range(-0.25, 0.25), -0.8).normalized()
		if randf() < 0.86:
			_blown += 1
			crowd.damage(i, 99.0, dir, 9.0 + randf() * 6.0, 5.0 + randf() * 5.0, false)
			if _blown % 5 == 0:
				battle.fx.splash(battle.gpos(p, 1.2), Vector3(dir.x, 0.6, dir.y), true, true)
				Game.sfx("hit_heavy", -8.0, randf_range(0.85, 1.1))
		else:
			crowd.blow(i, Vector2(signf(p.x + 0.01), -0.3).normalized(), 9.0, 3.0)


# ---------- 동틀 녘의 길목 ----------
func _dawn() -> void:
	stage = HOLD
	_part = -1
	battle.hud.banners.clear()
	battle.hud.ink_wipe(1.0)
	battle.get_tree().create_timer(0.45, false, false, true).timeout.connect(func() -> void:
		if is_inside_tree():
			_set_dawn())


func _set_dawn() -> void:
	var army = war.army
	for u in army.alive_units(1):
		army.vanish(u)
	Game.air("", 0.0)
	for p in _voices:
		p.stop()
	battle.weather.dawn(Vector3(150.0, 74.0, 420.0))
	battle.field.extra.dawn()
	army.tide = 0.0
	army.tide_hi = 70.0
	# 살아남은 군사들이 부서진 목책의 길목에 늘어선다. 노래가 멎자 흩어졌던 군사들도 돌아온다
	for u in army.units:
		if u.team == 0 and u.broken:
			u.hidden = true
	var inf: Array = army.alive_units(0).filter(func(u): return u.kind == Army.INF)
	for i in range(inf.size(), [3, 3, 2][lv()]):
		var back = army.join_unit(0, Army.INF, "돌아온 군사", POST + Vector2(0.0, 6.0), 0.0, 48, 80.0, 1.0, 34.0)
		if back == null:
			break
		inf.append(back)
		_back += back.men
	for i in inf.size():
		var step := float((i + 1) / 2) * (1.0 if i % 2 == 0 else -1.0)
		army.place(inf[i], POST + Vector2(step * 13.0, 5.0 - absf(step) * 2.0), 0.0)
	for u in army.alive_units(0):
		army.cheer(u, 45.0)
		if u.kind == Army.BOW:
			# 말이 지나는 길에서 비켜, 왼쪽 보병 뒤에 선다
			army.place(u, POST + Vector2(-17.0, -4.0), 0.12)
		elif u.kind == Army.CAV:
			army.place(u, POST + Vector2(-25.0, 2.0), 0.35)
	var h = battle.hero
	h.position = battle.gpos(POST + Vector2(0.0, 12.0), 0.0)
	h.yaw = 0.0
	h.control = true
	h.inv_t = 1.2
	h.hp = minf(h.max_hp, h.hp + h.max_hp * 0.4)
	battle.cam_yaw = PI
	battle.cam_focus = h.global_position + Vector3(0, 1.6, 0)
	for i in battle.allies.size():
		var a = battle.allies[i]
		a.position = battle.gpos(POST + Vector2([-5.0, 5.0, 0.0][mini(i, 2)], 9.5), 0.0)
	battle.cine_cam = false
	battle.hud.letterbox_target = 0.0
	battle.objective = objective()
	battle._rebuild_flags()
	battle.hud.banner("동틀 녘 — 한군이 알아차렸다", "관영이 오천 기로 항우를 뒤쫓는다. 길목을 지켜라", false, 3.6)
	if _back > 0:
		battle.hud.note("노래가 멎자 흩어졌던 군사 %d명이 돌아왔다" % _back, true)
	Game.sfx("horn", -1.0)
	Game.music("battle", -11.0)
	hold_t = 0.0


## 추격 기병의 물결: [때, 서쪽·가운데·동쪽]
const CHASE := [[2.0, [-34.0, 30.0]], [12.5, [4.0, -40.0]], [23.0, [36.0, -8.0]], [32.0, [-20.0]]]


func _hold_tick(delta: float) -> void:
	if battle.phase != "hold" or war.army.over:
		return
	hold_t += delta
	var need: float = BOOK.hold[lv()]
	while _wave_n < CHASE.size() and hold_t >= float(CHASE[_wave_n][0]) and hold_t < need - 5.0:
		_chase_in(CHASE[_wave_n][1])
		_wave_n += 1
	for u in _chasers:
		if u.broken:
			continue
		if u.pos.y < Field.WALL_Z - 11.0:
			var n: int = war.army.leave(u, EXIT - u.pos + Vector2(0, -20.0))
			passed += n
			war.stats["passed"] = passed
			battle.hud.note("추격 기병 %d기가 빠져나갔다" % n, false)
			Game.sfx("gallop", -4.0)
	_chief_tick()
	for u in war.army.alive_units(0):
		if u.goal.distance_to(POST) > REACH:
			u.goal = POST + (u.goal - POST).normalized() * REACH
	if passed >= int(BOOK.pass[lv()]):
		war.army.over = true
		war._on_tide_full(false)
	elif hold_t >= need and battle.hero.state != "dead":
		war.army.over = true
		for u in _chasers:
			if not u.broken:
				war.army.leave(u, Vector2(u.pos.x * 0.3, 60.0) - u.pos)
		if champ != null and not champ.dead:
			champ.withdraw(Vector2(10.0, -20.0))
		battle._set_phase("victory")


func _chase_in(xs: Array) -> void:
	var m: float = 84.0 + [-6.0, 0.0, 6.0][lv()]
	var hp: float = 1.35 * [0.88, 1.0, 1.1][lv()]
	for i in xs.size():
		var at := Vector2(float(xs[i]), -8.0 - 4.0 * i)
		var u = war.army.join_unit(1, Army.CAV, "관영의 추격 기병", at, PI, 20 if xs.size() > 1 else 30, m, hp, 40.0)
		if u == null:
			continue
		war.army.place(u, at, PI)
		war.army.order(u, Army.PASS, EXIT, null, "story", [Vector2(clampf(at.x * 0.16, -5.0, 5.0), Field.WALL_Z + 9.0)])
		_chasers.append(u)
		battle.fx.dust(battle.gpos(at, 0.0), 6.0, 20, 2.0)
	Game.sfx("gallop", -1.0)
	if _wave_n > 0:
		battle.hud.note("추격 기병이 또 온다", false)
	battle._rebuild_flags()


func _chief_tick() -> void:
	if champ == null and battle.officer == null and hold_t > 14.0:
		battle.spawn_champion("관영", "한의 기장(騎將) — 항우를 뒤쫓는다", "spear", POST + Vector2(4.0, 30.0), float(BOOK.chief_hp[lv()]), POST + Vector2(0.0, 6.0),
			{"face": true, "tip": "길게 찌르고 물러난다 — 피한 다음이 틈"})
		champ = battle.officer
		champ.stay = 1.0


func officer_hurt(o) -> void:
	if o != champ or o.hp > o.max_hp * 0.3:
		return
	war.stats["chief"] = 1
	battle.hud.banner("관영이 말을 돌린다", "우희의 칼이 갑옷 끈을 끊었다", true, 2.8)
	Game.sfx("gong", -4.0, 1.1)
	champ.withdraw(Vector2(14.0, -24.0))
	for u in _chasers:
		if not u.broken:
			war.army.shock(u, 26.0, 60.0, "장수를 잃음")


# ---------- 끝 ----------
func on_win() -> Array:
	_dance = 0.0
	battle.hero.control = false
	battle.hero.inv_t = 60.0
	Game.music_fade(1.4)
	battle.field.extra.petals(battle.hero.global_position)
	return ["항우가 멀리 떠났다", "해가 떴다. 우희는 길목에 남았다"]


func win_sec() -> float:
	return 10.5


func win_say_wait() -> float:
	return 1.8


## 마지막 춤: 우희를 가운데 두고 카메라가 천천히 돈다
func win_cam(u: float) -> Array:
	var h = battle.hero
	if u - _dance > 1.5 and h.state == "idle":
		_dance = u
		h.tempo = 0.62
		h._start("ult" if u < 2.0 else "l3", Vector2.ZERO)
	var a := 0.55 + u * 0.24
	var p: Vector3 = h.global_position
	return [p + Vector3(sin(a) * -6.2, 1.25 + u * 0.22, -cos(a) * 6.2), p + Vector3(0, 1.45, 0)]


func on_lose() -> Array:
	if stage == HOLD:
		return ["항우가 따라잡혔다", "관영의 기병이 길목을 지나갔다"] if passed >= int(BOOK.pass[lv()]) else ["길목에서 쓰러졌다", "칼이 노을빛 땅에 떨어졌다"]
	return ["노래에 흩어졌다", "군사들이 하나둘 창을 내려놓았다"]


func score(_base: float) -> float:
	var h = battle.hero
	return 90.0 + battle.crowd.alive_count(0) * 0.7 + maxf(0.0, float(BOOK.pass[lv()]) - passed) * 2.4 + (35.0 if war.stats.has("chief") else 0.0) \
		+ h.kills * 0.25 + h.parries * 5.0 - h.damage_taken * 0.1


func grade_at() -> Array:
	return [410, 330]


func score_how() -> String:
	return "살린 군사 · 놓치지 않은 추격 기병 · 쓰러뜨린 적장 · 처치 · 받아치기 · 덜 맞기"


func result_head(win: bool) -> String:
	if not win:
		return "항우가 떠나지 못했다" if stage != HOLD else "항우의 뒤를 지키지 못했다"
	return "팔백 기가 떠났다 · 길목을 지나간 추격 기병 %d기" % passed


func result_end(win: bool) -> String:
	if not win:
		return ""
	return "“힘은 산을 뽑고 기개는 세상을 덮건만 때가 이롭지 않으니 추(騅)가 나아가지 않는구나.” 노래를 몇 번 되풀이하니 미인이 화답하였다. — 『사기』 「항우본기」\n그 뒤 우희의 일은 옛 책에 적혀 있지 않다."


func start_key() -> String:
	return ""


func objective() -> String:
	return "초의 노래를 멎게 하라" if stage != HOLD else "길목을 지켜라 — 항우가 멀어질 때까지"


func tip() -> String:
	return "노래하는 진영은 세 곳, 서쪽과 동쪽과 북쪽입니다. 한 곳을 차지하고 서 있으면 노래하던 자들이 흩어집니다."


func next_tip(win: bool) -> String:
	if win:
		return "노래하는 군사들 사이로 칼춤을 추면 노래가 더 빨리 멎는다"
	if stage == HOLD:
		return "길목에 보병을 세우고 「지켜라」(%s) — 창을 세우면 기병이 지나지 못한다" % Game.button_name("cmd_hold")
	return "세 곳에 흩어지지 말고 한 곳씩 — 노래가 멎을 때마다 군사들이 기운을 되찾는다"


func cause_text(g: String, n: int, win: bool) -> String:
	match g:
		"song":
			return "초의 노래가 멎자 적이 흔들렸다" if win else "초의 노래에 군사들의 마음이 허물어졌다"
		"ride":
			return "항우의 팔백 기가 %d명을 짓밟고 나갔다" % n
		"horse":
			if not win and stage == HOLD:
				return "추격 기병에게 %d명을 잃었다" % n
	return ""


func locked() -> bool:
	return true


func alone_ok() -> bool:
	return stage != SONG


func fence(p: Vector2, _prev: Vector2) -> Vector2:
	if stage != HOLD:
		return Vector2(p.x, maxf(p.y, Field.WALL_Z + 2.0))
	var v := p - POST
	if v.length() <= REACH:
		return p
	if _fence_cd <= 0.0:
		_fence_cd = 9.0
		battle.hud.note("길목을 비울 수 없다", false)
	return POST + v.normalized() * REACH


# ---------- 화면 ----------
func left() -> Dictionary:
	if stage == HOLD:
		var need: float = BOOK.hold[lv()]
		return {"title": "떠나는 항우", "k": clampf(hold_t / need, 0.0, 1.0), "col": Color("#b07a2c"), "say": "%d초만 더 버텨라" % ceili(maxf(0.0, need - hold_t)), "say_col": Color("#8a5a1c")}
	var loud := (float(sing[0]) + float(sing[1]) + float(sing[2])) / 3.0
	return {"title": "초의 노래", "k": loud, "col": Color("#c98a2e"), "say": ["세 곳에서 들린다", "두 곳에서 들린다", "한 곳에서 들린다", "멎었다"][mini(quiet, 3)], "say_col": Color("#8a5a1c")}


func right() -> Dictionary:
	if stage == HOLD:
		return {"title": "놓친 추격 기병", "value": "%d기" % passed, "say": "%d기면 따라잡힌다" % int(BOOK.pass[lv()]), "value_col": Game.INK if passed * 2 < int(BOOK.pass[lv()]) else Game.HAN}
	return {"title": "멎은 노래", "value": "%d / 3" % quiet, "say": "들리면 사기가 샌다"}


func marks() -> Array:
	if stage == HOLD:
		return [{"at": POST, "glyph": "關", "k": clampf(hold_t / float(BOOK.hold[lv()]), 0.0, 1.0), "text": "길목", "col": Color("#b07a2c")}]
	if stage != SONG:
		return []
	var m := []
	for k in 3:
		if float(sing[k]) > 0.0:
			m.append({"at": Field.CAMPS[k], "glyph": "歌", "k": 1.0 - float(sing[k]), "text": SIDE[k] + " 노래", "col": Color("#c98a2e")})
	return m


func rings() -> Array:
	if stage == HOLD:
		return [{"at": POST, "r": 12.0, "col": Color("#b07a2c"), "text": "길목 — 추격 기병이 여기를 지난다"}]
	var m := []
	for k in 3:
		if float(sing[k]) > 0.0:
			m.append({"at": Field.CAMPS[k], "r": CAMP_R, "col": Color("#c98a2e"), "text": "노래하는 진영 — 차지하면 노래가 멎는다"})
	return m


func bot_goal() -> Dictionary:
	match stage:
		HUSH:
			return {"at": POST, "units": 0, "foe": null, "still": true}
		HOLD:
			return {"at": POST, "units": 0, "foe": null}
	var best := -1
	var bd := 1e9
	for k in 3:
		if float(sing[k]) <= 0.0:
			continue
		var d: float = battle.hero.pos2().distance_to(Field.CAMPS[k]) + (0.0 if k < _guards.size() and _guards[k].broken else 12.0)
		if d < bd:
			bd = d
			best = k
	if best < 0:
		return {}
	var q := {"at": Field.CAMPS[best], "units": 3, "foe": _guards[best] if best < _guards.size() else null}
	var one: Vector2 = battle.field.extra.near_singer(best, battle.hero.pos2())
	if one != Vector2.INF:
		q["cut"] = one
	return q


func bot_note() -> String:
	if stage == HOLD:
		return "길목 %d초 · 놓친 기병 %d" % [int(hold_t), passed]
	return "노래 %.2f %.2f %.2f · 멎은 %d" % [sing[0], sing[1], sing[2], quiet]
