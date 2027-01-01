extends Node
## 부대 싸움: 두 군대를 좌군·중군·우군(보병) · 쇠뇌대 · 기병대로 나누어 부린다.
## - 명령: 지켜라 · 옮겨라 · 쳐라(고른 적) · 돌격(가장 가까운 적) · 따르라 · 물러나라
## - 상성: 기병 > 쇠뇌 > 보병 > 기병. 옆·뒤를 치면 아프고, 대열이 흐트러진 부대는 쉽게 무너진다(crowd.gd).
## - 전세(tide): -100(우리가 무너짐) ~ +100(적이 무너짐). 부대를 무너뜨리면 크게 움직인다.
## - 언덕(hill): 차지한 쪽으로 전세가 조금씩 기울고, 그 위의 쇠뇌는 멀리 나간다.
## 적의 생각은 mind.gd, 화면은 command_view.gd·hud.gd.

const Crowd = preload("res://src/battle/crowd.gd")
const Battlefield = preload("res://src/battle/battlefield.gd")

## 강바닥에 든 부대: 걸음 · 힘 · 버팀에 곱하는 수(여울, 마른 바닥)와 기병의 걸음. 강을 건너는 적은 반쯤 건넜을 때 친다(半渡而擊)
const FORDING := [0.72, 0.84, 0.88]
const MUDDY := [0.86, 0.92, 0.94]
const FORD_CAV := 0.8
## 갈대밭: 걸음이 조금 더디고, 화살이 갈대에 걸린다
const IN_REEDS := [0.90, 1.0, 1.0]
const REED_SHOT := 0.62

enum { INF, BOW, CAV }
enum { HOLD, MOVE, ATTACK, CHARGE, FOLLOW, BACK, HUNT, PASS }      # PASS = 맞서지 않고 내달려 지나간다(기병, 열전)
const HAN := 0
const FOE := 1
const GLYPH := ["步", "弩", "騎"]
const KIND_NAME := ["보병", "쇠뇌", "기병"]
const RANGE := 27.0
const HILL_RANGE := 8.0
const RELOAD := 4.8
const SHOT_HIT := 0.21         # 한 사람이 쏜 화살이 맞을 확률
const SHOT_DMG := 2.8
const SHIELD_UP := 0.55        # 지키라는 명령을 받고 선 보병은 방패를 들어 화살을 덜 맞는다
const BREAK_FRAC := 0.24       # 이만큼만 남으면 부대가 무너진 것으로 친다
const URGE := 1.33             # 장수의 명령을 받은 부대는 잠시 힘껏 싸운다
const URGE_SEC := 10.0
const URGE_CD := 15.0
const IDLE_SEC := 22.0         # 우리 부대는 이만큼 명령이 없으면 머뭇거린다
const IDLE_POWER := 0.64
const HAMMER := [[15.0, 130.0], [9.0, 70.0]]       # 붙잡힌 보병의 옆을 기병이 쳤을 때 꺾는 사기·대열 [우리, 적]
const FLANK_SHOCK := [[8.0, 60.0], [5.0, 35.0]]    # 보병이 옆으로 붙었을 때
const PIERCE := [[13.0, 110.0], [7.0, 50.0]]        # 송곳진 보병이 달려들어 부딪쳤을 때: 기러기진이면 그대로, 다른 진형이면 절반, 둥근진은 끄떡없다
const SPEAR_REACH := 12.5      # 기병은 적 보병에게 이보다 가까이 지나가지 않게 돌아간다
const HILL_R := 11.0
const HILL_TIDE := 0.45        # 언덕을 차지한 쪽으로 1초에 기우는 전세

signal unit_broken(u)
signal unit_opened(u)
signal tide_full(win: bool)
signal order_done(u)


class Unit:
	extends RefCounted
	var id := 0
	var team := 0
	var kind := 0
	var name := ""
	var squads: Array[int] = []
	var order := HOLD
	var goal := Vector2.ZERO
	var face := 0.0
	var target: Unit = null
	var via: Array = []            # 거쳐 갈 곳(돌아가기)
	var men0 := 0
	var men := 0
	var morale := 60.0
	var coh := 100.0
	var open := 0.0
	var side := 0.0                # 요즘 옆·뒤를 맞은 정도
	var engaged := 0.0
	var pos := Vector2.ZERO
	var broken := false
	var gone := false              # 무너진 것이 아니라 싸움터를 빠져나갔다(열전)
	var hidden := false            # 부대 카드에서 뺀다(열전: 장면이 바뀌어 새로 짠 뒤의 옛 부대)
	var ride := ""                 # 기병: "" · go(줄 맞추러) · run(돌격) · past(지나감)
	var ride_t := 0.0
	var look_cd := 0.0             # 기병: 돌아갈 길을 다시 살필 때까지
	var plan_way := false          # 기병: 적장의 작전대로 정해진 길을 도는 중(길을 다시 고르지 않는다)
	var retry := 0
	var dir := Vector2.ZERO
	var cd := 0.0
	var by := ""                   # 마지막 명령: "player" · "mind" · "auto"
	var order_t := 0.0
	var captain := -1
	var shot_at := Vector2.INF     # 방금 쏜 곳(화면 표시용)
	var pow_t := 0.0               # 힘이 세진 시간(비책)
	var pow := 1.0
	var frozen := 0.0              # 머뭇거리는 시간(의병·계책)
	var width := 7.5
	var spur := 1.0               # 급히 부른 걸음(토산에 오를 쇠뇌대가 뛴다)
	var idle_t := 0.0              # 장수의 명령을 받은 지 얼마나 됐나(오래되면 머뭇거린다)
	var urged := 0.0               # 다음 북돋움까지 남은 시간(명령을 막 받은 부대는 힘껏 싸운다)
	var surprise := false          # 돌아 들어온 돌격(처음 부딪칠 때 크게 흔든다)
	var struck := false            # 이번 돌격이 벌써 부딪쳤나
	var reflex := 0.0              # 덮쳐 오는 기병을 보고 멈춰 창을 세운 시간
	var flank_cd := 0.0            # 옆을 친 보병의 흔들기는 한동안에 한 번만
	var pierce_cd := 0.0           # 송곳진의 첫 부딪침도
	var pierced := 0.0             # 줄이 뚫린 지 얼마 안 됨
	var feud: Unit = null          # 이간에 걸려 칼을 겨누는 같은 편 부대(wits.gd)
	var guest := false             # 항복해 우리 편이 된 부대(무너져도 전세가 덜 기운다)
	var tied := false              # 때를 기다리는 부대(열전 「해하」의 두 날개): 장수의 명령을 듣지 않는다


var battle = null
var crowd = null
var units: Array = []
var tide := 0.0
var weight := [1.0, 1.0]
var hill := Vector2.INF
var hill_owner := -1
var over := false
var time := 0.0
var volleys: Array = []            # 날아가는 화살 [{t, at, team, n, u(쏜 부대), v(맞을 부대)}]
var formation := ["", ""]          # wedge · geese · circle
var vigor := [1.0, 1.0]            # 군대마다 힘(난이도)
var haste := [1.0, 1.0]            # 군대마다 걸음의 곱(열전: 바람을 등지고 달아날 때)
var flee := [false, false]         # 달아나는 군대: 영웅을 따르는 부대는 맞서지 않고 내달린다(열전 「팽성」). 다른 명령을 받은 부대는 싸운다
var ward := [1.0, 1.0]             # 군대마다 덜 다치는 곱(열전)
var brittle := [1.0, 1.0]          # 몇 남지 않으면 무너지는 문턱의 곱(열전: 달아나는 길에는 몇만 남아도 따라온다)
var drilled := 1.0                 # 군율(숙손통): 우리 부대가 한동안 덜 다치는 곱
var tide_lo := -100.0              # 전세가 움직이는 폭(열전: 아직 끝날 때가 아니면 좁힌다)
var tide_hi := 100.0
var parapet := 1.0                 # 벽 위의 활이 매서운 만큼(siege.gd: 지도의 성벽 수치)
var cover := 0.55                  # 성가퀴 뒤에 숨은 사람이 화살에 맞는 만큼
## 편마다 센 것 [우리, 적]: 무너진 부대 · 옆을 친 보병 · 기병 돌격 · 쏜 화살 · 옆과 뒤를 찌른 것 · 망치와 모루
var log := {"broken": [0, 0], "flank": [0, 0], "charges": [0, 0], "volleys": [0, 0], "side": [0, 0], "hammer": [0, 0]}
var _hill_t := 0.0


func setup(c, b = null) -> void:
	crowd = c
	battle = b
	crowd.ranks = true
	crowd.han_bonus = 1.0
	crowd.ranks_opened.connect(_on_ranks_opened)
	crowd.squad_routed.connect(_on_squad_routed)
	crowd.captain_fell.connect(_on_captain_fell)


# ---------- 부대 만들기 ----------
## 부대 하나. men은 대략의 사람 수(분대로 나누어 세운다). 돌려줌: Unit(자리가 없으면 null)
func add_unit(team: int, kind: int, name: String, at: Vector2, face: float, men: int, morale: float, hp_mul: float = 1.0, captain_hp: float = 0.0) -> Unit:
	var u := Unit.new()
	u.id = units.size()
	u.team = team
	u.kind = kind
	u.name = name
	u.goal = at
	u.face = face
	u.pos = at
	u.morale = morale
	var cols := 5
	var per: int = [20, 15, 10][kind]
	var n := maxi(1, int(round(float(men) / per)))
	var rows := per / cols
	if kind == INF and n > 3:
		n = maxi(2, int(round(float(men) / 25.0)))
		rows = 5
	u.width = 7.6 if kind != CAV else 13.2
	for k in n:
		var ck: int = [k % 2, 3, 4][kind]
		var p := at + slot_of(u, k, n, face)
		var s: int = crowd.add_squad(team, ck, p, face, cols, rows, morale, 4.0 * [1.0, 0.8, 2.3][kind] * hp_mul)
		if s < 0:
			break
		crowd.sq_unit[s] = u.id
		u.squads.append(s)
		if captain_hp > 0.0 and k == n / 2:
			# 우리 쇠뇌대는 영웅과 동료의 바로 뒤에 서므로, 부대장이 앞에 서면 그들을 가린다: 분대와 분대 사이로 물러선다
			u.captain = crowd.add_captain(s, captain_hp, Vector2(3.8, -1.6) if kind == BOW and team == 0 else Vector2(0, 1.9))
		u.men0 += crowd.sq_size[s]
	if u.squads.is_empty():
		return null
	u.men = u.men0
	u.cd = randf_range(0.5, 2.5)
	units.append(u)
	weight[team] = 0.0
	for q in units:
		if q.team == team:
			weight[team] += q.men0
	return u


func slot_of(u: Unit, k: int, n: int, face: float) -> Vector2:
	# 넷이 넘으면 두 줄로. 기병은 자리를 넓게 차지하므로 둘씩
	var per_row := n if n <= 3 else int(ceil(n / 2.0))
	if u.kind == CAV:
		per_row = mini(n, 2)
	var row := k / per_row
	var in_row := mini(per_row, n - row * per_row)
	return Crowd._rot(Vector2((k % per_row - (in_row - 1) * 0.5) * u.width, -row * (7.0 if u.kind != CAV else 7.5)), face)


# ---------- 찾기 ----------
func alive_units(team: int) -> Array:
	return units.filter(func(u): return u.team == team and not u.broken)


func nearest_foe(u: Unit, prefer: Array = [1.0, 1.0, 1.0]) -> Unit:
	var best: Unit = null
	var bd := 1e9
	for v in units:
		if v.team == u.team or v.broken or crowd.walls and u.kind != BOW and Battlefield.parted(u.pos, v.pos):
			continue
		var d: float = v.pos.distance_to(u.pos) * prefer[v.kind]
		if d < bd:
			bd = d
			best = v
	return best


## 이 부대가 저 적을 치면 어떤가: 화면에 보여 줄 한마디와 유리함(+1·0·-1)
func outlook(u: Unit, v: Unit) -> Array:
	var from: Vector2 = (u.pos - v.pos).normalized()
	var side: int = crowd.side_of(v.squads[0], from) if not v.squads.is_empty() else 0
	if v.open > 0.0:
		return ["대열이 흐트러졌다 — 지금이다", 1]
	if v.engaged > 0.2 and u.kind != BOW and side > 0:
		return ["맞붙은 적의 " + ("옆구리" if side == 1 else "등"), 1]
	match [u.kind, v.kind]:
		[CAV, BOW]:
			if _spears_on(u, v, u.pos, v.pos) > 0:
				return ["가는 길에 적 보병의 창이 서 있다", -1]
			return ["쇠뇌는 기병에 약하다", 1]
		[INF, CAV]:
			return ["창은 기병에 강하다", 1]
		[BOW, INF]:
			# 앞을 막아 주는 보병이 있거나 적이 이미 붙잡혀 있을 때만 이긴다(tests/army_sim.gd의 bow_line · bow_inf)
			if v.engaged > 0.2 or _screened(u):
				return ["쇠뇌는 보병에 강하다", 1]
			return ["앞을 막아 줄 보병이 없다 — 붙잡히면 무너진다", 0]
		[CAV, INF]:
			if not v.squads.is_empty() and crowd.sq_round[v.squads[0]] == 1:
				return ["둥근진에는 옆이 없다 — 창에 걸린다", -1]
			if v.engaged > 0.2:
				return ["보병이 붙잡은 적을 돌아 친다", 1]
			return ["세워 둔 창 앞이다 — 크게 다친다", -1]
		[BOW, CAV]:
			return ["기병이 덮치면 버티지 못한다", -1]
		[INF, BOW]:
			return ["다가가는 동안 화살을 맞는다", -1]
	return ["비슷하다", 0]


## 이 쇠뇌대 곁에 앞을 막아 줄 우리 보병이 있나
func _screened(u: Unit) -> bool:
	for w in units:
		if w.team == u.team and w.kind == INF and not w.broken and w.pos.distance_to(u.pos) < 20.0:
			return true
	return false


## 지금 무엇을 하고 있나(부대 카드)
func state_word(u: Unit) -> String:
	if u.tied:
		return "때를 기다린다"
	if u.feud != null:
		return "저희끼리 싸운다"
	if u.open > 0.0:
		return "흐트러졌다!"
	if u.by == "trick" and u.order == BACK:
		return "거짓 명령!"
	if u.frozen > 0.0:
		return "머뭇거린다"
	if battle != null and battle.war != null and battle.war.siege != null:
		var at_wall: String = battle.war.siege.word(u)
		if at_wall != "":
			return at_wall
	elif u.target != null and Battlefield.parted(u.pos, u.target.pos):
		return "강에 막혔다" if Battlefield.torrent else "불길에 막혔다"
	if u.engaged <= 0.2 and Battlefield.in_bed(u.pos, 0.85):
		return "강을 건넌다"
	if u.engaged <= 0.2 and Battlefield.in_reeds(u.pos):
		return "갈대밭에 있다"
	if waiting(u):
		return "명령을 기다린다"
	if u.engaged > 0.2:
		return "싸운다"
	match u.order:
		ATTACK, CHARGE:
			if u.kind == BOW:
				return "쏜다"
			return "내달린다" if u.ride == "run" else "치러 간다"
		MOVE:
			return "옮긴다"
		FOLLOW:
			return "따른다"
		BACK:
			return "물러난다"
		HUNT, PASS:
			return "쫓는다"
	return "쏜다" if u.kind == BOW and u.cd > 0.0 else "지킨다"


# ---------- 명령 ----------
func order(u: Unit, what: int, at: Vector2 = Vector2.INF, target: Unit = null, by: String = "player", via: Array = []) -> void:
	if u == null or u.broken or (u.tied and by == "player"):
		return
	u.order = what
	u.by = by
	u.order_t = 0.0
	u.via = via.duplicate()
	u.plan_way = not via.is_empty()
	u.retry = 0
	u.look_cd = 0.0
	u.ride = ""
	u.target = target if what == ATTACK else null
	for s in u.squads:
		crowd.sq_quiet[s] = 1 if what == BACK else 0
		crowd.sq_spiked[s] = 0
	if by == "player":
		u.idle_t = 0.0
	if by == "player" and u.urged <= 0.0 and what != BACK:
		u.urged = URGE_CD
		u.pow = maxf(URGE, u.pow if u.pow_t > 0.0 else 0.0)
		u.pow_t = maxf(URGE_SEC, u.pow_t)
		cheer(u, 5.0)
	match what:
		HOLD:
			u.goal = u.pos if at == Vector2.INF else at
		PASS:
			u.goal = at
			u.ride = "run"
			u.dir = (at - u.pos).normalized()
		MOVE, BACK:
			u.goal = clamp_field(at)
			var d := u.goal - u.pos
			if d.length() > 6.0 and what == MOVE:
				u.face = Crowd.yaw_of(d)


func order_all(team: int, what: int, by: String = "player") -> void:
	for u in alive_units(team):
		if u.kind == BOW and what == CHARGE:
			order(u, ATTACK, Vector2.INF, nearest_foe(u), by)
		elif u.kind == BOW and what == FOLLOW:
			continue
		else:
			order(u, what, Vector2.INF, null, by)


static func clamp_field(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, -58.0, 58.0), clampf(p.y, -92.0 if not Battlefield.Bulwark.on else -108.0, 12.0))


# ---------- 매 프레임 ----------
func tick(delta: float) -> void:
	if over:
		return
	time += delta
	for u in units:
		_measure(u, delta)
	for u in units:
		if not u.broken:
			_run(u, delta)
	_volley_tick(delta)
	_hill_tick(delta)
	if tide >= 100.0 or tide <= -100.0:
		over = true
		tide_full.emit(tide > 0.0)


func add_tide(v: float) -> void:
	tide = clampf(tide + v, tide_lo, tide_hi)


## 부대가 싸움터를 빠져나간다(무너진 것이 아니다: 전세도 곁의 부대도 흔들리지 않는다). 돌려줌: 빠져나간 사람 수
func leave(u: Unit, dir: Vector2) -> int:
	if u.broken:
		return 0
	u.broken = true
	u.gone = true
	for s in u.squads:
		if crowd.sq_mode[s] != Crowd.M_ROUT and crowd.sq_alive[s] > 0:
			crowd.rout_squad(s)
			crowd.sq_rout_dir[s] = dir.normalized()
	for v in units:
		if v.target == u:
			v.target = null
	return u.men


## 부대를 싸움터에서 치운다(열전에서 장면이 바뀔 때). 무너지거나 쓰러진 것으로 세지 않는다
func vanish(u: Unit) -> void:
	u.broken = true
	u.gone = true
	for s in u.squads:
		crowd.vanish_squad(s)
	for v in units:
		if v.target == u:
			v.target = null


func _measure(u: Unit, delta: float) -> void:
	if u.broken:
		return
	var men := 0
	var sum := Vector2.ZERO
	var mor := 0.0
	var coh := 0.0
	var eng := 0
	u.open = 0.0
	u.side = 0.0
	for s in u.squads:
		if crowd.sq_mode[s] == Crowd.M_ROUT:
			continue
		var n: int = crowd.sq_alive[s]
		if n <= 0:
			continue
		men += n
		sum += squad_center(s) * n
		mor += crowd.sq_morale[s] * n
		coh += crowd.sq_coh[s] * n
		eng += crowd.sq_engaged[s]
		u.open = maxf(u.open, crowd.sq_open[s])
		u.side = maxf(u.side, crowd.sq_side[s])
	if men < u.men:
		# 쓰러질 때마다 전세가 조금씩 움직인다
		add_tide((1.0 if u.team == FOE else -1.0) * 22.0 * float(u.men - men) / maxf(1.0, weight[u.team]))
	u.men = men
	if men > 0:
		u.pos = sum / men
		u.morale = mor / men
		u.coh = coh / men
		u.engaged = float(eng) / men
	u.order_t += delta
	u.pow_t = maxf(0.0, u.pow_t - delta)
	u.urged = maxf(0.0, u.urged - delta)
	u.idle_t += delta
	u.frozen = maxf(0.0, u.frozen - delta)
	u.reflex = maxf(0.0, u.reflex - delta)
	u.flank_cd = maxf(0.0, u.flank_cd - delta)
	u.pierce_cd = maxf(0.0, u.pierce_cd - delta)
	u.pierced = maxf(0.0, u.pierced - delta)
	if men <= int(u.men0 * BREAK_FRAC * float(brittle[u.team])):
		_break(u)


## 분대의 산 병사 몇 명의 가운데(닻이 아니라 사람이 있는 곳)
func squad_center(s: int) -> Vector2:
	var b: int = crowd.sq_first[s]
	var sum := Vector2.ZERO
	var n := 0
	for q in range(0, crowd.sq_size[s], 2):
		var i: int = b + q
		if i < crowd.count and crowd.squad[i] == s and crowd.alive(i):
			sum += crowd.pos[i]
			n += 1
	return sum / n if n > 0 else crowd.sq_anchor[s]


func _break(u: Unit) -> void:
	if u.broken:
		return
	u.broken = true
	log.broken[u.team] += 0 if u.guest else 1      # 항복해 온 부대는 우리 피해로 세지 않는다
	for s in u.squads:
		if crowd.sq_mode[s] != Crowd.M_ROUT and crowd.sq_alive[s] > 0:
			crowd.sq_morale[s] = -1.0
	# 적은 거의 다 무너져야 끝나고(친위대까지), 우리는 넷쯤 무너지면 끝난다
	add_tide((75.0 if u.team == FOE else -104.0) * (0.3 if u.guest else 1.0) * u.men0 / maxf(1.0, weight[u.team]))
	# 이어 무너짐: 곁의 부대도 흔들린다
	for v in units:
		if v != u and v.team == u.team and not v.broken and v.pos.distance_to(u.pos) < 20.0:
			shock(v, 7.0, 25.0, "곁 부대가 무너짐")
	for v in units:
		if v.target == u:
			v.target = null
	unit_broken.emit(u)


## 부대의 마음을 흔든다: 사기와 대열
func shock(u: Unit, morale: float, ranks: float, why: String = "흔들림") -> void:
	for s in u.squads:
		if crowd.sq_mode[s] != Crowd.M_ROUT:
			crowd.lower(s, morale, why)
			crowd.shake_ranks(s, ranks)


func cheer(u: Unit, morale: float) -> void:
	for s in u.squads:
		if crowd.sq_mode[s] != Crowd.M_ROUT:
			crowd.sq_morale[s] = minf(100.0, crowd.sq_morale[s] + morale)
			crowd.sq_coh[s] = minf(100.0, crowd.sq_coh[s] + morale * 1.5)


func _on_ranks_opened(s: int) -> void:
	var id: int = crowd.sq_unit[s]
	if id >= 0 and id < units.size():
		unit_opened.emit(units[id])


func _on_squad_routed(s: int) -> void:
	var id: int = crowd.sq_unit[s]
	if id < 0 or id >= units.size():
		return
	var u: Unit = units[id]
	if u.broken:
		return
	for q in u.squads:
		if q != s and crowd.sq_mode[q] != Crowd.M_ROUT:
			crowd.lower(q, 9.0, "곁 분대가 달아남")


func _on_captain_fell(s: int, _by_hero: bool) -> void:
	var id: int = crowd.sq_unit[s]
	if id >= 0 and id < units.size():
		var u: Unit = units[id]
		u.captain = -1
		shock(u, 16.0, 60.0, "부대장")
		add_tide(2.0 if u.team == FOE else -4.0)


# ---------- 부대 움직이기 ----------
func _put(u: Unit, at: Vector2, face: float, mode: int, turn: float) -> void:
	var live: Array[int] = []
	for s in u.squads:
		if crowd.sq_mode[s] != Crowd.M_ROUT and crowd.sq_alive[s] > 0:
			live.append(s)
	var n := live.size()
	for k in n:
		var s := live[k]
		crowd.sq_goal[s] = at + slot_of(u, k, n, face)
		crowd.sq_mode[s] = mode
		if turn > 0.0:
			var d := angle_difference(crowd.sq_face[s], face)
			crowd.sq_face[s] += clampf(d, -turn, turn)


func _run(u: Unit, delta: float) -> void:
	var pw := u.pow if u.pow_t > 0.0 else (IDLE_POWER if waiting(u) else 1.0)
	var brace := (u.order == HOLD or u.reflex > 0.0) and u.kind == INF and u.frozen <= 0.0
	var high := on_hill(u.pos)
	var wade: Array = _wading(u)
	for s in u.squads:
		crowd.sq_brace[s] = 1 if brace else 0
		crowd.sq_power[s] = pw * _team_power(u) * (1.1 if high else 1.0) * wade[1]
		crowd.sq_guard[s] = _team_guard(u) * (1.18 if brace else 1.0) * (1.12 if high else 1.0) * wade[2]
		crowd.sq_speed[s] = _team_speed(u) * wade[0] * u.spur
	if u.feud != null and not u.feud.broken:
		# 이간: 곁의 부대를 적으로 알고 달려든다(우리는 거들떠보지 않는다)
		u.face = Crowd.yaw_of(u.feud.pos - u.pos)
		_put(u, u.feud.pos, u.face, Crowd.M_CHARGE, 1.8 * delta)
		return
	if u.frozen > 0.0:
		_put(u, u.pos, u.face, Crowd.M_HOLD, 0.0)
		return
	match u.kind:
		CAV:
			_run_cav(u, delta)
		BOW:
			_run_bow(u, delta)
		_:
			_run_inf(u, delta)


const DRY_LAND := [1.0, 1.0, 1.0]

## 강바닥을 건너는 중이면 느리고 약하다. 돌려줌: [걸음, 힘, 버팀]
func _wading(u: Unit) -> Array:
	if Battlefield.in_reeds(u.pos):
		return IN_REEDS
	if not Battlefield.in_bed(u.pos, 0.85):
		return DRY_LAND
	var k: Array = MUDDY if crowd.water != null and crowd.water.stage == crowd.water.DRY else FORDING
	if u.kind == CAV:
		return [k[0] * FORD_CAV, k[1], k[2]]
	return k


## 명령을 기다리며 머뭇거리는가(우리 부대만)
func waiting(u: Unit) -> bool:
	return u.team == HAN and battle != null and u.idle_t > IDLE_SEC


## 진형의 상성: 송곳은 벌려 선 기러기의 얇은 가운데를 꿰뚫고, 기러기는 웅크린 둥근진을 에워싸고, 둥근진은 송곳 끝을 받아 낸다.
## 이기는 진형은 더 세게 치고 덜 다친다(진형마다의 장점은 따로)
const BEATS := {"wedge": "geese", "geese": "circle", "circle": "wedge"}
## 이기는 상대를 만났을 때 [힘, 버팀]. 둥근진은 옆과 뒤가 없는 것만으로 이미 송곳을 받아 내므로 조금만
var edge := {"wedge": [1.28, 1.20], "geese": [1.30, 1.20], "circle": [1.04, 1.04]}
const NO_EDGE := [1.0, 1.0]

func _edge(team: int) -> Array:
	var f: String = formation[team]
	return edge[f] if f != "" and String(BEATS.get(f, "-")) == formation[1 - team] else NO_EDGE


## 군대의 힘을 크게 올려도 말과 쇠뇌는 조금만 세진다: 함께 세지면 부대가 몇 숨 만에 녹아 명령할 틈이 없다(보병의 칼은 다 세진다)
const STRIKE_BASE := 1.5
const STRIKE_K := 0.3

func _vigor(u: Unit) -> float:
	var v: float = vigor[u.team]
	return v if u.kind == INF or v <= STRIKE_BASE else STRIKE_BASE + (v - STRIKE_BASE) * STRIKE_K


func _team_power(u: Unit) -> float:
	var v: float = _vigor(u) * (sky("cav") if u.kind == CAV else 1.0) * float(_edge(u.team)[0])
	match formation[u.team]:
		"wedge":
			return v * (1.18 if u.kind != BOW else 1.0)
		"geese":
			return v * (1.25 if u.kind == BOW else 1.0)
	return v


## 날씨가 거는 곱(weather.gd): bow 쇠뇌의 힘 · reach 닿는 거리 · cav 기병의 힘 · pace 걸음
func sky(what: String) -> float:
	return battle.weather.mul(what) if battle != null and battle.weather != null else 1.0


func _team_guard(u: Unit) -> float:
	return {"wedge": 0.95, "circle": 1.14}.get(formation[u.team], 1.0) * (0.96 if u.kind == BOW else 1.0) * float(_edge(u.team)[1]) * float(ward[u.team]) * (drilled if u.team == HAN else 1.0)


func _team_speed(u: Unit) -> float:
	return {"wedge": 1.12, "circle": 0.88}.get(formation[u.team], 1.0) * sky("pace") * float(haste[u.team])


## 서 있는 보병은 다가오는 적 쪽으로 돌아선다(맞붙은 뒤에는 천천히만)
func _watch(u: Unit, delta: float) -> void:
	if u.engaged > 0.12:
		return
	var near: Unit = null
	var bd := 26.0
	for v in units:
		if v.team == u.team or v.broken or v.kind == BOW:
			continue
		var d: float = v.pos.distance_to(u.pos)
		if d < bd:
			bd = d
			near = v
	if near != null:
		var want := Crowd.yaw_of(near.pos - u.pos)
		u.face += clampf(angle_difference(u.face, want), -0.8 * delta, 0.8 * delta)


func _run_inf(u: Unit, delta: float) -> void:
	# 나아가던 보병도 덮쳐 오는 기병을 보면 스스로 멈춰 창을 세운다(명령은 그대로 두고, 지나가면 이어서 간다).
	# 맞붙어 있을 때는 그럴 겨를이 없다 — 그래서 붙잡힌 보병의 옆이 약하다
	if u.order != BACK and u.engaged < 0.15 and not (flee[u.team] and u.order == FOLLOW):
		var r := _rider_at(u)
		if r != null:
			if u.reflex <= 0.0 and u.order != HOLD and battle != null and u.team == HAN:
				battle.army_brace(u, r)
			u.reflex = 0.8
			u.face += clampf(angle_difference(u.face, Crowd.yaw_of(r.pos - u.pos)), -2.4 * delta, 2.4 * delta)
			_put(u, u.pos, u.face, Crowd.M_HOLD, 2.4 * delta)
			return
	match u.order:
		HOLD:
			_watch(u, delta)
			_put(u, u.goal, u.face, Crowd.M_ADVANCE if u.pos.distance_to(u.goal) > 3.5 and u.engaged < 0.15 else Crowd.M_HOLD, 0.9 * delta if u.engaged < 0.12 else 0.0)
		MOVE, BACK:
			_go(u, Crowd.M_CHARGE if u.order == BACK else Crowd.M_ADVANCE)
		FOLLOW:
			_follow(u)
		HUNT:
			_hunt(u)
		ATTACK, CHARGE:
			_chase(u, delta)


## 정한 곳으로 간다. 닿으면 지킨다.
func _go(u: Unit, mode: int) -> void:
	var g: Vector2 = u.via[0] if not u.via.is_empty() else u.goal
	var d := g - u.pos
	if d.length() < (3.0 if u.via.is_empty() else 9.0):
		if not u.via.is_empty():
			u.via.pop_front()
			return
		var was := u.order
		order(u, HOLD, u.goal, null, u.by)
		if was == MOVE:
			order_done.emit(u)
		return
	_put(u, g, Crowd.yaw_of(d), mode, 0.06)


func _follow(u: Unit) -> void:
	if battle == null or battle.hero == null:
		order(u, HOLD)
		return
	var h: Vector2 = battle.hero.pos2()
	var back := 5.5 if u.kind == INF else 10.0
	var idx := 0
	for v in units:
		if v == u:
			break
		if v.team == u.team and not v.broken and v.order == FOLLOW:
			idx += 1
	var f: Vector2 = battle.hero.forward2()
	if (h - u.pos).length() > 3.0:
		f = (h - u.pos).normalized()
	var g: Vector2 = h - f * back + Vector2(-f.y, f.x) * [0.0, 9.0, -9.0, 18.0][mini(idx, 3)]
	u.face = Crowd.yaw_of(f)
	if flee[u.team]:
		for s in u.squads:
			crowd.sq_quiet[s] = 1
	_put(u, g, u.face, Crowd.M_CHARGE, 0.05)


## 영웅을 노리고 달려든다
func _hunt(u: Unit) -> void:
	if battle == null or battle.hero == null or battle.hero.state == "dead":
		order(u, HOLD, u.pos, null, u.by)
		return
	var h: Vector2 = battle.hero.pos2()
	u.face = Crowd.yaw_of(h - u.pos)
	_put(u, h, u.face, Crowd.M_CHARGE, 0.05)


func _chase(u: Unit, _delta: float) -> void:
	if u.order == CHARGE and (u.target == null or u.target.broken or (u.engaged < 0.05 and fmod(u.order_t, 1.5) < 0.02)):
		u.target = nearest_foe(u)
	if u.target == null or u.target.broken:
		var nx := nearest_foe(u)
		if u.order == CHARGE and nx != null:
			u.target = nx
		else:
			# 할 일을 마쳤다: 그 자리를 지키며 가까운 적을 바라본다
			order(u, HOLD, u.pos, null, u.by)
			if nx != null:
				u.face = Crowd.yaw_of(nx.pos - u.pos)
			order_done.emit(u)
			return
	var t := u.target
	var to := t.pos - u.pos
	var d := to.length()
	var f := Crowd.yaw_of(to)
	u.face = f
	# 다른 부대가 붙잡은 적의 옆·뒤로 붙으면 그 대열이 크게 흔들린다
	if d < 9.5 and u.flank_cd <= 0.0 and u.engaged < 0.15 and t.engaged > 0.15 and t.kind == INF and t.open <= 0.0 and not t.squads.is_empty():
		u.flank_cd = 14.0
		if crowd.side_of(t.squads[0], -to / maxf(d, 0.1)) > 0:
			shock(t, FLANK_SHOCK[u.team][0], FLANK_SHOCK[u.team][1], "옆을 친 보병")
			log.flank[u.team] += 1
			if battle != null:
				battle.army_flank(u, t)
	# 송곳진은 달려들어 부딪치는 첫 힘으로 적의 줄을 꿰뚫는다. 서서 기다리면 얻지 못한다
	if d < 9.5 and u.pierce_cd <= 0.0 and formation[u.team] == "wedge" and u.kind == INF and t.kind != CAV and u.engaged < 0.15 and u.order_t > 1.2:
		u.pierce_cd = 18.0
		var into: String = formation[1 - u.team]
		if into != "circle":
			var pk := 1.0 if into == "geese" else 0.5
			if t.pierced > 0.0:
				pk *= 0.3              # 이미 뚫린 줄을 또 뚫는 것은 크지 않다
			else:
				t.pierced = 10.0
			shock(t, PIERCE[u.team][0] * pk, PIERCE[u.team][1] * pk, "송곳에 뚫림")
			if battle != null:
				battle.army_pierce(u, t, pk)
	_put(u, t.pos if u.via.is_empty() else u.via[0], f, Crowd.M_CHARGE if d < 17.0 else Crowd.M_ADVANCE, 0.05)
	if not u.via.is_empty() and u.pos.distance_to(u.via[0]) < 8.0:
		u.via.pop_front()


# ---------- 쇠뇌 ----------
func reach_of(u: Unit) -> float:
	return (RANGE + (HILL_RANGE if on_hill(u.pos) or crowd.walls and Battlefield.Bulwark.zone(u.pos) == 1 else 0.0) + (3.0 if formation[u.team] == "geese" else 0.0)) * sky("reach")


func _run_bow(u: Unit, delta: float) -> void:
	var busy := u.engaged > 0.3
	u.cd = maxf(0.0, u.cd - delta)
	match u.order:
		MOVE, BACK:
			_go(u, Crowd.M_CHARGE if u.order == BACK else Crowd.M_ADVANCE)
			return
		ATTACK, CHARGE:
			if u.target == null or u.target.broken:
				u.target = nearest_foe(u, [0.8, 1.0, 1.0])
			if u.target == null:
				order(u, HOLD)
				return
			var to := u.target.pos - u.pos
			var d := to.length()
			u.face = Crowd.yaw_of(to)
			if d > reach_of(u) * 0.92 and not busy:
				_put(u, u.target.pos, u.face, Crowd.M_ADVANCE, 0.05)
			else:
				_put(u, u.pos, u.face, Crowd.M_HOLD, 0.05)
				if not busy and u.cd <= 0.0:
					shoot(u, u.target)
			return
		FOLLOW:
			_follow(u)
		HUNT:
			order(u, HOLD, u.pos, null, u.by)
		_:
			_put(u, u.goal, u.face, Crowd.M_ADVANCE if u.pos.distance_to(u.goal) > 3.5 and not busy else Crowd.M_HOLD, 0.04)
	if busy or u.cd > 0.0:
		return
	# 지키는 쇠뇌는 닿는 적에게 스스로 쏜다(보병 먼저)
	var best: Unit = null
	var bd := 1e9
	var rng := reach_of(u)
	for v in units:
		if v.team == u.team or v.broken:
			continue
		var d: float = v.pos.distance_to(u.pos)
		if d > rng:
			continue
		d *= [0.7, 1.0, 1.15][v.kind]
		if d < bd:
			bd = d
			best = v
	if best != null:
		u.face = Crowd.yaw_of(best.pos - u.pos)
		shoot(u, best)


func shoot(u: Unit, v: Unit) -> void:
	u.cd = RELOAD * randf_range(0.92, 1.1) * (pow(battle.perk_volley, 0.6) if u.team == 0 and battle != null else 1.0)
	var from := PackedVector2Array()
	for s in u.squads:
		if crowd.sq_mode[s] == Crowd.M_ROUT:
			continue
		var b: int = crowd.sq_first[s]
		for q in crowd.sq_size[s]:
			var i: int = b + q
			if i < crowd.count and crowd.squad[i] == s and crowd.shoot(i, v.pos):
				from.append(crowd.pos[i])
	if from.is_empty():
		return
	log.volleys[u.team] += 1
	u.shot_at = v.pos
	var fly := 0.5 + u.pos.distance_to(v.pos) / 34.0
	volleys.append({"t": fly, "team": u.team, "n": from.size(), "u": u, "v": v, "high": on_hill(u.pos)})
	if battle != null:
		battle.army_volley(u, v, from, fly)


func _volley_tick(delta: float) -> void:
	for k in range(volleys.size() - 1, -1, -1):
		var a: Dictionary = volleys[k]
		a.t -= delta
		if a.t > 0.0:
			continue
		volleys.remove_at(k)
		_volley_land(a)


func _volley_land(a: Dictionary) -> void:
	var v: Unit = a.v
	var u: Unit = a.u
	if v.broken:
		return
	var pool := []
	for s in v.squads:
		if crowd.sq_mode[s] == Crowd.M_ROUT:
			continue
		var b: int = crowd.sq_first[s]
		for q in crowd.sq_size[s]:
			var i: int = b + q
			if i < crowd.count and crowd.squad[i] == s and crowd.alive(i):
				pool.append(i)
	if pool.is_empty():
		return
	var p: float = SHOT_HIT * _vigor(u) * Crowd.VERSUS[1][v.kind] * (1.25 if formation[u.team] == "geese" else 1.0) * (1.2 if a.high else 1.0) * sky("bow")
	# 벌려 선 쇠뇌(기러기진)는 웅크린 둥근진을 여러 쪽에서 쏜다: 방패가 다 막지 못하고, 몇 번이면 대열이 흐트러진다
	var cross: bool = formation[u.team] == "geese" and formation[v.team] == "circle"
	var shields: bool = v.kind == INF and v.order == HOLD and v.engaged < 0.15
	if shields and not (cross and u.team == HAN):
		p *= SHIELD_UP
	if Battlefield.in_reeds(v.pos):
		p *= REED_SHOT
	if crowd.walls and Battlefield.Bulwark.zone(v.pos) == 1:
		p *= cover              # 성가퀴 뒤에 몸을 숨긴다
	if crowd.walls and Battlefield.Bulwark.zone(u.pos) == 1:
		p *= parapet
	var hits := 0
	crowd.killer = "쇠뇌"
	for k in int(a.n):
		if randf() < p:
			var i: int = pool[randi() % pool.size()]
			crowd._hit_side = 0
			crowd.damage(i, SHOT_DMG * randf_range(0.7, 1.4) / crowd.sq_guard[crowd.squad[i]], (crowd.pos[i] - u.pos).normalized(), 1.2, 0.0, false)
			hits += 1
	for s in v.squads:
		crowd.shake_ranks(s, (1.0 + 26.0 * hits / maxf(6.0, float(v.men))) * ((2.6 if u.team == HAN else 1.5) if cross else 1.0))
	if battle != null:
		battle.army_volley_land(u, v, hits)


# ---------- 기병 ----------
func _run_cav(u: Unit, delta: float) -> void:
	match u.order:
		HOLD:
			# 덮쳐 오는 기병을 서서 맞지 않는다: 마주 내달린다
			var r := _rider_at(u)
			if r != null:
				u.order = ATTACK
				u.target = r
				u.via = []
				u.dir = (r.pos - u.pos).normalized()
				u.ride = "run"
				u.ride_t = 0.0
				u.struck = true
				return
			_put(u, u.goal, u.face, Crowd.M_ADVANCE if u.pos.distance_to(u.goal) > 4.5 and u.engaged < 0.2 else Crowd.M_HOLD, 0.05)
			return
		MOVE, BACK:
			# 말은 창을 피해 돌아가고, 적 보병이 가까우면 내달려 빠져나간다
			u.look_cd -= delta
			if u.look_cd <= 0.0 and not u.plan_way:
				u.look_cd = 0.7
				var round_ := _way_round(u, null, u.goal)
				u.via = [round_] if round_ != Vector2.INF else []
			_go(u, Crowd.M_CHARGE if u.order == BACK or _spears_on(u, null, u.pos, u.pos) > 0 else Crowd.M_ADVANCE)
			return
		FOLLOW:
			_follow(u)
			return
		HUNT:
			_hunt_ride(u, delta)
			return
		PASS:
			if not u.via.is_empty() and u.pos.distance_to(u.via[0]) < 9.0:
				u.via.pop_front()
			var g: Vector2 = u.via[0] if not u.via.is_empty() else u.goal
			u.dir = (g - u.pos).normalized()
			_put(u, g, Crowd.yaw_of(u.dir), Crowd.M_CHARGE, 0.1)
			return
	if u.order == CHARGE and (u.target == null or u.target.broken):
		u.target = nearest_foe(u, [1.3, 0.6, 1.0])
		u.ride = ""
	if u.target == null or u.target.broken:
		order(u, HOLD, u.pos, null, u.by)
		order_done.emit(u)
		return
	var t := u.target
	if u.team == HAN and u.ride in ["go", "run"] and _rein(u, t):
		return
	if u.via.is_empty():
		u.ride_t += delta
	u.look_cd -= delta
	# 적 보병은 움직인다: 돌아가는 동안에도 창 앞을 스치지 않게 길을 다시 고른다
	if u.ride == "go" and u.look_cd <= 0.0 and not u.plan_way:
		u.look_cd = 0.7
		var again := _way_round(u, t, t.pos - u.dir * 18.0)
		u.via = [again] if again != Vector2.INF else []
	if not u.via.is_empty():
		if u.pos.distance_to(u.via[0]) < (10.0 if u.plan_way else 6.0):
			u.via.pop_front()
		else:
			_put(u, u.via[0], Crowd.yaw_of(u.via[0] - u.pos), Crowd.M_ADVANCE, 0.08)
			return
	u.plan_way = false
	match u.ride:
		"":
			u.dir = _ride_dir(u, t)
			u.ride = "go"
			u.ride_t = 0.0
			u.look_cd = 0.0
		"go":
			# 적에게서 18m 떨어진 곳에 줄을 맞추고, 그 방향으로 내달린다
			var line := t.pos - u.dir * 18.0
			var off := u.pos.distance_to(line)
			var along := (t.pos - u.pos).dot(u.dir)
			if off < 6.0 or u.ride_t > 9.0 or (along > 10.0 and along < 24.0 and absf((t.pos - u.pos).cross(u.dir)) < 5.0):
				# 그사이 적 보병이 내달릴 길을 막아섰으면 한 번 더 다른 쪽을 찾는다
				if _spears_on(u, t, u.pos, t.pos) > 0:
					if u.retry < 2:
						u.retry += 1
						u.ride = ""
						return
					# 우리 기병은 창 사이로 뛰어들지 않는다: 물러서서 다음 명령을 기다린다
					if u.team == HAN:
						order(u, MOVE, u.pos + (u.pos - t.pos).normalized() * 18.0, null, "ai")
						u.by = "player"
						if battle != null:
							battle.army_no_way(u, t)
						return
				u.retry = 0
				u.dir = (t.pos - u.pos).normalized()
				u.ride = "run"
				u.ride_t = 0.0
				u.struck = false
				for s in u.squads:
					crowd.sq_spiked[s] = 0
				log.charges[u.team] += 1
				if battle != null:
					battle.army_charge(u, t)
			else:
				_put(u, line, Crowd.yaw_of(line - u.pos) if off > 9.0 else Crowd.yaw_of(u.dir), Crowd.M_ADVANCE, 0.08)
		"run":
			_put(u, t.pos + u.dir * 15.0, Crowd.yaw_of(u.dir), Crowd.M_CHARGE, 0.2)
			if not u.struck and u.pos.distance_to(t.pos) < 7.0 and not t.squads.is_empty():
				u.struck = true
				var side: int = crowd.side_of(t.squads[0], -u.dir)
				var sneak := u.surprise
				u.surprise = false
				if not sneak:
					# 망치와 모루: 우리 보병이 붙잡은 적의 옆·뒤를 기병이 들이치면 대열이 단번에 무너진다
					if side > 0 and t.kind == INF and t.engaged > 0.12:
						shock(t, HAMMER[u.team][0], HAMMER[u.team][1], "망치와 모루")
						log.side[u.team] += 1
						log.hammer[u.team] += 1
						add_tide(3.0 if u.team == HAN else -2.0)
						if battle != null:
							battle.army_hammer(u, t)
				elif side > 0 or t.kind != INF or (t.order != HOLD and t.reflex <= 0.0):
					shock(t, 20.0, 120.0, "우회 돌격")
					log.side[u.team] += 1
					if battle != null:
						battle.army_surprise(u, t)
			if (u.pos - t.pos).dot(u.dir) > 7.0 or u.ride_t > 4.2:
				u.ride = "past"
				u.ride_t = 0.0
				u.goal = clamp_field(u.pos + u.dir * 15.0)
		"past":
			_put(u, u.goal, Crowd.yaw_of(u.dir), Crowd.M_ADVANCE, 0.1)
			# 지나간 뒤에는 말을 돌려 줄을 맞춘다(곧바로 다시 들이치지 못한다)
			if u.ride_t > 5.0:
				u.ride = ""


## 세운 창에 걸린 우리 기병은 돌격을 거두고 온 길로 물러난다(다 죽을 때까지 들이박지 않는다)
func _rein(u: Unit, t: Unit) -> bool:
	var n := 0
	for s in u.squads:
		n += crowd.sq_spiked[s]
	if n < maxi(5, int(u.men * 0.3)):
		return false
	var by := u.by
	order(u, MOVE, u.pos - u.dir * 26.0, null, "ai")
	u.by = by
	if battle != null:
		battle.army_spiked(u, t)
	return true


## 기병의 사냥: 영웅을 꿰뚫고 지나가 다시 돌아선다
func _hunt_ride(u: Unit, delta: float) -> void:
	if battle == null or battle.hero == null or battle.hero.state == "dead":
		order(u, HOLD, u.pos, null, u.by)
		return
	var h: Vector2 = battle.hero.pos2()
	u.ride_t += delta
	if u.ride != "run" or u.ride_t > 4.0 or (u.pos - h).dot(u.dir) > 11.0:
		u.dir = (h - u.pos).normalized()
		u.ride = "run"
		u.ride_t = 0.0
	_put(u, h + u.dir * 16.0, Crowd.yaw_of(u.dir), Crowd.M_CHARGE, 0.12)


## 어느 쪽에서 칠까: 붙잡힌 보병이면 옆·뒤로 돌아가고, 쇠뇌나 기병이면 보병의 창이 없는 쪽으로
func _ride_dir(u: Unit, t: Unit) -> Vector2:
	var straight := (t.pos - u.pos).normalized()
	if t.kind != INF:
		var best := straight
		var bc := 1e9
		for a in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9, 2.6, -2.6]:
			var d := straight.rotated(a)
			var line := t.pos - d * 18.0
			var c := u.pos.distance_to(line) + clamp_field(line).distance_to(line) * 4.0
			c += 45.0 * _spears_on(u, t, line, t.pos) + 14.0 * _spears_on(u, t, u.pos, line)
			if c < bc:
				bc = c
				best = d
		return best
	if t.squads.is_empty() or formation[t.team] == "circle":
		return straight
	var f := Vector2(sin(t.face), cos(t.face))
	var side: int = crowd.side_of(t.squads[0], -straight)
	if side > 0 or t.engaged < 0.12:
		return straight
	# 가까운 옆구리로
	var r := Vector2(f.y, -f.x)
	return -r if (u.pos - t.pos).dot(r) > 0.0 else r


## 이 길을 가로막는 적 보병 부대가 몇인가(칠 부대는 빼고)
func _spears_on(u: Unit, t: Unit, from: Vector2, to: Vector2) -> int:
	var n := 0
	for v in units:
		if v.team == u.team or v.broken or v.kind != INF or v == t:
			continue
		if Geometry2D.get_closest_point_to_segment(v.pos, from, to).distance_to(v.pos) < SPEAR_REACH - 2.0:
			n += 1
	return n


## 곧 덮칠 적 기병(없으면 null)
func _rider_at(u: Unit) -> Unit:
	if u.engaged > 0.15 or u.frozen > 0.0 or u.open > 0.0:
		return null
	for v in units:
		if v.team != u.team and v.kind == CAV and not v.broken and v.ride == "run" and v.pos.distance_to(u.pos) < 24.0 and (u.pos - v.pos).normalized().dot(v.dir) > 0.75:
			return v
	return null


## 줄을 맞출 곳까지 곧장 가면 적 보병의 창 앞을 스치는가? 그러면 돌아서 지날 곳을 준다
func _way_round(u: Unit, t: Unit, line: Vector2) -> Vector2:
	var way := line - u.pos
	var far := way.length()
	if far < 12.0:
		return Vector2.INF
	var hit: Unit = null
	var hk := 2.0
	for v in units:
		if v.team == u.team or v.broken or v.kind != INF:
			continue
		var k := clampf((v.pos - u.pos).dot(way) / (far * far), 0.0, 1.0)
		if k > 0.08 and k < hk and v.pos.distance_to(u.pos + way * k) < SPEAR_REACH and v.pos.distance_to(line) > 8.0:
			hk = k
			hit = v
	if hit == null:
		return Vector2.INF
	var side := Vector2(-way.y, way.x) / far
	if (u.pos + way * hk - hit.pos).dot(side) < 0.0:
		side = -side
	# 싸움터 밖으로 밀려나면 반대쪽으로
	var p := hit.pos + side * (SPEAR_REACH + 6.0)
	if clamp_field(p).distance_to(p) > 3.0:
		p = hit.pos - side * (SPEAR_REACH + 6.0)
	return clamp_field(p)


# ---------- 언덕 ----------
func on_hill(p: Vector2) -> bool:
	return hill != Vector2.INF and p.distance_to(hill) < HILL_R


func _hill_tick(delta: float) -> void:
	if hill == Vector2.INF:
		return
	_hill_t -= delta
	if _hill_t <= 0.0:
		_hill_t = 0.5
		var n := [0, 0]
		for u in units:
			if not u.broken and u.pos.distance_to(hill) < HILL_R + 3.0:
				n[u.team] += u.men
		var own := hill_owner
		if n[0] >= 8 and n[0] > n[1] * 2:
			own = HAN
		elif n[1] >= 8 and n[1] > n[0] * 2:
			own = FOE
		elif n[0] + n[1] > 0:
			own = -1
		if own != hill_owner:
			hill_owner = own
			if battle != null:
				battle.army_hill(own)
	if hill_owner >= 0:
		add_tide((HILL_TIDE if hill_owner == HAN else -HILL_TIDE) * delta)


# ---------- 자리 잡기(작전 회의) ----------
## 부대를 그 자리에 바로 세운다
func place(u: Unit, at: Vector2, face: float) -> void:
	u.goal = at
	u.pos = at
	u.face = face
	u.order = HOLD
	var n := u.squads.size()
	for k in n:
		var s: int = u.squads[k]
		var c := at + slot_of(u, k, n, face)
		crowd.sq_anchor[s] = c
		crowd.sq_goal[s] = c
		crowd.sq_face[s] = face
		crowd.sq_mode[s] = Crowd.M_HOLD
		for i in _men_of(s):
			crowd.pos[i] = c + Crowd._rot(crowd.slot[i], face)
			crowd.face[i] = face
			crowd.vel[i] = Vector2.ZERO


## 부대의 닻만 그 자리로 옮긴다: 사람은 저마다의 길로 찾아간다(siege.gd — 문과 사다리를 줄지어 지나는 부대)
func plant(u: Unit, at: Vector2, face: float) -> void:
	u.goal = at
	u.face = face
	var live := u.squads.filter(func(s): return crowd.sq_mode[s] != Crowd.M_ROUT and crowd.sq_alive[s] > 0)
	for k in live.size():
		var s: int = live[k]
		crowd.sq_anchor[s] = at + slot_of(u, k, live.size(), face)
		crowd.sq_goal[s] = crowd.sq_anchor[s]
		crowd.sq_face[s] = face


## 분대원 번호들(부대장 포함)
func _men_of(s: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var b: int = crowd.sq_first[s]
	for q in crowd.sq_size[s]:
		var i: int = b + q
		if i < crowd.count and crowd.squad[i] == s:
			out.append(i)
	var c: int = crowd.sq_captain[s]
	if c >= 0 and not c in out:
		out.append(c)
	return out


## 싸우는 도중에 들어오는 부대(후군 · 매복 · 새 병사). 전세의 무게는 처음 그대로 둔다
func join_unit(team: int, kind: int, name: String, at: Vector2, face: float, men: int, morale: float, hp_mul: float = 1.0, captain_hp: float = 0.0) -> Unit:
	var w: Array = weight.duplicate()
	var u := add_unit(team, kind, name, at, face, men, morale, hp_mul, captain_hp)
	weight = w
	return u


## 부대가 깃발을 바꾸어 다른 편이 된다(항복 권고). 그 편을 잃은 몫만큼 전세가 기운다
func turn_coat(u: Unit) -> void:
	if u.broken:
		return
	var was := u.team
	add_tide((62.0 if was == FOE else -80.0) * u.men / maxf(1.0, weight[was]))
	u.team = 1 - was
	u.guest = true
	u.men0 = u.men
	u.captain = -1
	u.feud = null
	u.frozen = 0.0
	u.target = null
	for s in u.squads:
		if crowd.sq_mode[s] == Crowd.M_ROUT:
			continue
		crowd.sq_team[s] = u.team
		crowd.sq_morale[s] = maxf(62.0, crowd.sq_morale[s])
		crowd.sq_coh[s] = 80.0
		crowd.sq_open[s] = 0.0
		crowd.sq_floor[s] = 0.0
		for i in _men_of(s):
			if crowd.alive(i):
				crowd.switch_side(i, u.team)
	for v in units:
		if v.target == u:
			v.target = null
	order(u, HOLD, u.pos, null, "auto")
	u.idle_t = 0.0


## 흩어졌던 병사 men명이 이 부대의 깃발 아래로 돌아온다(뒤에서 걸어 들어와 줄을 선다). 돌려줌: 돌아온 수
func regroup(u: Unit, men: int) -> int:
	var n := 0
	var back := u.pos + Vector2(0, 11.0 if u.team == HAN else -11.0)
	var side := -1.0
	while men - n >= 5:
		var rows := clampi(int(ceil((men - n) / 5.0)), 1, 4)
		var s: int = crowd.add_squad(u.team, [side > 0.0, 3, 4][u.kind] as int, clamp_field(back + Vector2(side * 4.0, 0)), u.face, 5, rows, 70.0, 4.0 * [1.0, 0.8, 2.3][u.kind])
		if s < 0:
			break
		crowd.sq_unit[s] = u.id
		crowd.sq_round[s] = 1 if formation[u.team] == "circle" else 0
		u.squads.append(s)
		n += crowd.sq_size[s]
		side = -side
	return n


## 가장 많이 줄어든 부대에 새 병사를 채운다. 돌려줌: 채운 부대(없으면 null)
func refill(team: int, men: int) -> Unit:
	var best: Unit = null
	var bf := 0.95
	for u in alive_units(team):
		var f := float(u.men) / maxf(1.0, u.men0)
		if u.kind == INF and f < bf:
			bf = f
			best = u
	if best == null:
		return null
	var back := best.pos + Vector2(0, 7.0 if team == HAN else -7.0)
	for k in maxi(1, men / 20):
		var s: int = crowd.add_squad(team, k % 2, clamp_field(back + Vector2(-4.0 + k * 8.0, 0)), best.face, 5, 4, 75.0, 4.0)
		if s >= 0:
			crowd.sq_unit[s] = best.id
			best.squads.append(s)
	return best
