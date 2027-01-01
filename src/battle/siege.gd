extends Node3D
## 성을 두고 벌이는 싸움(12/29 운영자: "너무 백병전 위주고 공성전도 있었으면"). 설계 design.md 0-11절 가 · 나, 땅의 셈은 bulwark.gd.
## 치는 싸움: 문(충차) · 벽(운제) · 말(끌어내기) · 꾀(안에서 열기) 가운데 어느 것으로든 문이 열리면 성안의 군사와 끝을 본다.
## 지키는 싸움: 우리가 벽 위에 선다. 사다리를 밀고(세게 세 번), 돌과 끓는 물을 쏟고(E), 화살로 병기를 태우고(4), 기병을 내보내(1) 병기를 부순다.
## 병기는 사람이 민다(crew.gd): 손잡이를 잡은 병사가 모자라면 움직이지도 치지도 않는다. 우리 진영에서 떠나 보병의 뒤를 따라간다.

const Army = preload("res://src/battle/army.gd")
const Crowd = preload("res://src/battle/crowd.gd")
const Bulwark = preload("res://src/battle/bulwark.gd")
const Battlefield = preload("res://src/battle/battlefield.gd")
const Rampart = preload("res://src/battle/rampart.gd")
const Works = preload("res://src/render/works.gd")
const Crew = preload("res://src/battle/crew.gd")
const Route = preload("res://src/battle/route.gd")
const Preps = preload("res://src/battle/preps.gd")
const Earthwork = preload("res://src/battle/earthwork.gd")

const WAYS := {
	"gate": {"name": "문 — 충차", "do": "보병이 붙으면 충차가 문을 부순다"},
	"wall": {"name": "벽 — 운제", "do": "사다리로 벽에 올라 빗장을 든다"},
	"dig": {"name": "땅굴 — 안으로", "do": "굴로 마당에 들어가 빗장을 든다"},
	"call": {"name": "말 — 끌어내기", "do": "문 앞에서 이름을 불러 일기토"},
	"ruse": {"name": "꾀 — 안에서 열기", "do": "횃불이 오르면 안에서 문을 연다"},
}
const ORDER := ["gate", "wall", "dig", "call", "ruse"]
const RAM_FROM := -9.0                 # 병기가 떠나는 자리: 우리 진영의 앞(지키는 싸움에서는 FOE_FROM)
const RAM_TO := -77.4
const LAD_FROM := -8.0
const LAD_TO := -79.0
const FOE_FROM := -21.0
## 병기를 미는 자리(옆, 앞). 뒤의 가로대부터 채운다(rampart.gd의 RAM_BARS · LAD_BARS)
const RAM_SEATS := [Vector2(-0.56, -3.26), Vector2(0.56, -3.26), Vector2(-1.80, -3.26), Vector2(1.80, -3.26), Vector2(-1.82, -1.42), Vector2(1.82, -1.42), Vector2(-0.62, -1.42), Vector2(0.62, -1.42), Vector2(-1.82, 0.38), Vector2(1.82, 0.38)]
const LAD_SEATS := [Vector2(-0.95, -3.32), Vector2(0.95, -3.32), Vector2(-1.80, -3.32), Vector2(1.80, -3.32), Vector2(-1.80, -1.48), Vector2(1.80, -1.48), Vector2(-1.80, 0.37), Vector2(1.80, 0.37)]
const RAM_MIN := 4                     # 이만큼은 붙어야 움직인다
const LAD_MIN := 3
const RAM_PACE := 2.7                  # 자리가 다 찼을 때의 걸음(m/s)
const LAD_PACE := 2.9
const SECOND := 0.36                   # 고르지 않은 길의 병기는 이만큼의 걸음으로 뒤따른다
const RUN := 1.5                       # 성 밖이 비면(막을 적이 없으면) 뛰어서 민다
const LINE_SEC := 11.0                 # 문이 열린 뒤 성안의 적이 마당에 줄을 지킨 채 맞는 동안(문길로 몰려와 틀어막으면 아무도 못 들어간다)
const LINE_IN := 34                    # 우리 군사가 이만큼 마당에 들 때까지는 그 줄을 지킨다(문이 열렸을 때 우리가 멀리 있어도)
const LINE_MAX := 48.0                 # 그래도 이만큼 지나면 나온다
const RAM_BACK := -58.0                # 문이 열린 뒤 충차가 물러나 멈추는 자리(두 줄 사이)
const LATCH_R := 3.1                   # 빗장을 드는 자리의 반지름
const RAM_SEC := 3.0                   # 한 번 치는 데 드는 때
const SORTIE := 150.0                  # 이때까지 문이 닫혀 있으면 적이 열고 나온다
const TORCH := 30.0                    # 꾀를 골랐을 때 성안의 우리 사람이 횃불을 올리는 때
const HOLD_SEC := 150.0                # 지키는 싸움: 해가 질 때까지
const LAST_SEC := 60.0                 # 문이 깨진 뒤에는 적어도 이만큼 더 버텨야 한다(해 질 녘에 깨졌으면 LAST_MIN까지 짧아진다)
const LAST_MIN := 37.0
const TIRED := 235.0                   # 이보다 길어지면 밀리던 쪽이 지쳐 무너져 간다(한 판이 다섯 분을 넘지 않게)
const BOIL_CD := 20.0
const BURN_CD := 18.0
const ASIDE := 12.5                    # 이긴 뒤의 볼거리에서 충차를 치워 두는 자리(x)
const REACH := 6.5                     # 돌과 끓는 물이 미치는 거리(벽을 따라)

var att: Array = []                    # 치는 편이 갖추어 온 둘(preps.gd)
var def: Array = []                    # 지키는 편이 갖춘 것
var seen: Array = []                   # 그 가운데 우리가 아는 상대의 것
var full: Array = []                   # 지키는 적이 갖출 수 있는 모두(우리가 오래 에워싸면 하나 더)
var purse := {}                        # 준비의 값을 치를 금과 곡식(본보기 싸움이면 비어 있다)
var works: Earthwork = null            # 토산 · 땅굴 · 밑 파기 · 항아리 · 문 뒤 흙
var _pour_t := 9.0
var _foe_burn := 8.0
var battle = null
var war = null
var army = null
var crowd = null
var way := "gate"                      # 고른 길(치는 싸움)
var mine := false                      # 우리가 성을 가졌다(지키는 싸움)
var clock := 0.0
var gate_hp := 1.0
var gate_max := 10.0                   # 충차가 몇 번 쳐야 부서지나
var opened := ""                       # 문을 연 길: gate · wall · call · ruse · sortie
var ram := {}
var lads := []
var guards: Array = []                 # 벽 위의 부대(적장의 작전에 끌려 나가지 않는다)
var boil_cd := 0.0
var burn_cd := 6.0
var heavy := 0.0                       # 지키는 싸움: 적이 우리보다 얼마나 센가(0 맞수보다 약함 ~ 1 두 배 넘음). 병기가 거듭 오고, 부서져도 덜 흔들린다
var flood := 0.0                       # 두 배를 넘어 얼마나 더 많은가(1 = 세 배 반): 문이 빨리 깨지고 기병이 곧장 뒤따른다
var spare := 0                         # 충차가 부서져도 뒤에서 다시 끌어오는 수
var _ram_back := 0.0
var _horse_in := false                 # 깨진 문으로 적의 기병이 들어오기 시작했다
var _broke := 0.0                      # 지키던 문이 깨진 때
var _apart := 0.0                      # 무너진 적의 대장과 한신이 갈라서 있는 동안(초)
var _still := 0.0          # 쫓는 동안 둘 다 다치지 않은 채 흐른 시간
var _worn := 0.0
var stay := false                      # 장수가 지키라고 했다: 저절로 나아가지 않는다
var stats := {"boil": 0, "tip": 0, "burn": 0, "rock": 0}
var _taunted := -1.0                   # 적장을 이긴 뒤 문이 열리기까지
var _latch := 0.0
var _clear := false                   # 치는 싸움: 성 밖의 적이 모두 무너졌다
var _foot := true                     # 성 밖에 아직 버티는 적의 보병과 쇠뇌가 있다
var gates: Array = []                 # 열린 문으로 들어가는 두 줄(왼쪽 · 오른쪽, route.gd)
var climbs := {}                      # 사다리마다 오르는 줄
var stairs := {}                      # 벽 위에서 마당으로 내려오는 줄(-1 왼쪽 · 1 오른쪽)
var _in: Array = []                   # 들어가는 줄에 넣은 부대
var _up: Array = []                   # 사다리에 오르는 줄에 넣은 부대
var _open_t := 0.0                    # 문이 열린 지
var _came := 0                        # 마당에 든 우리 군사(많았을 때)
var _sweep_t := 0.0
var _tops := {}                       # 벽 위에 올라선 사람 수(사다리마다)
var _spot: MeshInstance3D = null      # 빗장을 드는 자리: 바닥의 붉은 원
var _spot_mat: ShaderMaterial = null
var _assign_t := 0.0
var _rock_t := 4.0
var _stones := []
var _doors := []
var _door_t := -1.0
var _door_way := ""
var _torch := false
var _sally := 0.0
var _ride := 0.0                     # 장수가 몸소 나가느라 열어 둔 문(0 = 닫힘, 열린 뒤 흐른 시간)
var _rode := 0                       # 나간 횟수(시험이 본다)
var _out := false                    # 장수가 성 밖에 있다
var _torch_at := 75.0                  # 성안의 우리 사람이 횃불을 올리는 때(꾀를 고르면 30초)
var _cut := 0.0                        # 문루를 비운 정도(영웅이 문루 앞길에 있을 때)
var _cut_mat: ShaderMaterial = null
var _homes := 0.0                      # 마당의 집을 비운 정도
var _homes_mat: ShaderMaterial = null


static func fits(b) -> bool:
	if b.story != null or not b.campaign or b.cfg.get("trapped", false) or b.cfg.get("surprise", false) or Game.has_arg("--no-siege"):
		return false
	return b.cfg.get("kind", "") == "siege" or b.cfg.get("defending", false) and float(b.cfg.get("wall", 0.0)) >= 50.0


func setup(w) -> void:
	war = w
	battle = w.battle
	army = w.army
	crowd = w.crowd
	crowd.walls = true
	mine = Bulwark.held == 0
	var wall := clampf(float(battle.cfg.get("wall", 60.0)), 0.0, 100.0)
	var lv := clampi(int(Game.settings.difficulty), 0, 2)
	if mine:
		var many: float = clampf(float(battle.cfg.get("ratio", 1.0)), 0.1, 4.0) * [0.85, 1.0, 1.15][lv]
		heavy = clampf((many - 0.9) / 1.3, 0.0, 1.0)
		flood = clampf((many - 2.2) / 1.3, 0.0, 1.0)
		spare = 2 if many > 2.0 else (1 if many > 1.25 else 0)
	gate_max = roundf((4.0 + wall * 0.07) * [0.85, 1.0, 1.15][lv]) if not mine else roundf((8.0 + wall * 0.09) * [1.15, 1.0, 0.9][lv] * lerpf(1.0, 0.66, heavy) * lerpf(1.0, 0.72, flood))
	_set_preps(wall, lv)
	way = Game.arg_value("--way", advice())
	if why_not(way) != "":
		way = _first_way()
	pick(way)
	army.parapet = 0.75 + wall * 0.005
	army.cover = lerpf(0.72, 0.46, wall / 100.0)
	if not mine:
		army.tide_hi = 92.0          # 문이 열리기 전에는 끝나지 않는다
	var col: Color = Battlefield.tint(false)
	ram = {"node": Works.alone(self, Rampart.piece("ram"), Transform3D.IDENTITY, _dye(col)), "z": _home_z(RAM_FROM), "x": 0.0, "v": 0.0, "hp": 1.0, "swing": 0.0, "on": false, "dead": false, "fire": {}, "crew": null}
	(ram.node.material_override as ShaderMaterial).set_shader_parameter("near_cut", 8.0)
	(ram.node.material_override as ShaderMaterial).set_shader_parameter("cut_wide", 1.0)
	for k in 2:
		lads.append({"node": Works.alone(self, Rampart.piece("ladder"), Transform3D.IDENTITY, _dye(col)), "z": _home_z(LAD_FROM), "x": Bulwark.LAD_X[k], "v": 0.0, "on": false, "hp": 3, "lives": 2 + spare + (1 if not "ram" in att else 0) if mine else 9, "fall": -1.0, "back": 0.0, "dead": Battlefield.moat, "wait": (8.0 if k == 0 else 34.0) if mine else 0.0, "crew": null})
		lads[k].node.visible = not Battlefield.moat
	_build_doors()
	_place()
	_show()


## 고른 준비대로 병기와 흙일을 차린다(작전 회의가 끝날 때 한 번)
func arm() -> void:
	if works != null:
		return
	if not mine:
		def = Preps.def_list(full, att)
	works = Earthwork.new()
	add_child(works)
	works.setup(self)
	if "earth" in def:
		gate_max = roundf(gate_max * 1.6)
	ram.node.visible = "ram" in att
	if "ram" in att:
		_man_engine(ram)
	else:
		ram.dead = true
		ram.node.visible = false
		spare = 0
	for l in lads:
		if not "ladder" in att:
			l.dead = true
			l.node.visible = false
		if not l.dead:
			_man_engine(l)
	_place()
	_crews(0.0)
	if OS.get_cmdline_user_args().has("--autotest"):
		print("[준비] 치는 쪽 %s · 지키는 쪽 %s · 아는 것 %s" % [Preps.names(att), Preps.names(def), Preps.names(seen)])


# ---------- 준비(preps.gd) ----------
func _set_preps(wall: float, lv: int) -> void:
	var cfg: Dictionary = battle.cfg
	var sd := int(cfg.get("prep_seed", Game.arg_value("--seed", "7").to_int() * 7919 + 13))
	purse = cfg.get("purse", {})
	var ours := float(cfg.get("our_wit", war.wits.our_wit()))
	var theirs := float(cfg.get("them_wit", 0.0))
	var spy: bool = cfg.get("spy", cfg.get("inside", false))
	var want := Array(Game.arg_value("--prep", "").split(",", false))
	var foe := Array(Game.arg_value("--foe-prep", "").split(",", false))
	if mine:
		att = foe if not foe.is_empty() else Preps.foe_att(sd, Battlefield.moat)
		seen = Preps.known(att, spy, ours, theirs)
		def = want if not want.is_empty() else Preps.best_def(seen, purse)
		return
	full = Preps.foe_def(sd, wall, theirs, lv) if foe.is_empty() else foe + ["log"]
	if Game.has_arg("--no-foe-prep"):
		full = ["log"]
	seen = Preps.known(full.slice(0, full.size() - 1), spy, ours, theirs)
	att = want if not want.is_empty() else Preps.best_att(seen, wall, barred_preps(), purse)
	var w := Game.arg_value("--way", "")          # 시험에서 길만 정했으면 그 길의 병기를 갖춘다
	if want.is_empty() and w != "":
		for id in Preps.ATT:
			if Preps.INFO[id].way == w and not id in att:
				att = [id, "ram" if id != "ram" else "ladder"]


## 이 성에서는 못 쓰는 준비
func barred_preps() -> Array:
	return ["ladder", "tunnel"] if Battlefield.moat else []


## 상대의 준비를 알리는 한 줄
func foe_line() -> String:
	var n := (att.size() if mine else full.size() - 1) - seen.size()
	return "%s%s" % [Preps.names(seen), ("%s%d가지는 모른다" % [" · " if not seen.is_empty() else "", n]) if n > 0 else ""]


func prep_why(id: String) -> String:
	if id in barred_preps():
		return "해자가 깊어 쓸 수 없다"
	if not purse.is_empty() and not Preps.can_pay([id], purse):
		return "금이나 곡식이 모자란다"
	return ""


## 준비 하나를 고른다: 늘 둘(셋)이 차 있고, 새로 고르면 먼저 고른 것이 빠진다
func take(id: String) -> void:
	var mine_: Array = def if mine else att
	if works != null or prep_why(id) != "":
		return
	if not id in mine_:
		mine_.append(id)
		while mine_.size() > (Preps.N_DEF if mine else Preps.N_ATT) or mine_.size() > 1 and not Preps.can_pay(mine_, purse):
			mine_.pop_front()
	if mine:
		return
	_show()
	var w := String(Preps.INFO[id].way)
	if w != "":
		pick(w)
	elif why_not(way) != "":
		way = _first_way()


## 작전 회의의 싸움터에 고른 병기만 서 있다(적의 것은 아는 것만)
func _show() -> void:
	var on: Array = seen if mine else att
	ram.node.visible = "ram" in on
	for l in lads:
		l.node.visible = "ladder" in on and not Battlefield.moat


func spent() -> Dictionary:
	return Preps.cost(def if mine else att, int(purse.get("month_grain", 0)))


func _first_way(spoke := false) -> String:
	for id in ["ruse", "gate", "wall", "dig"] + ([] if spoke else ["call"]):
		if why_not(id) == "":
			return id
	return "gate"


## 병기나 흙일 하나를 잃었다(earthwork.gd · hit_ram): 그 길로 가던 중이면 남은 길로 돌린다
func lost(_what: String) -> void:
	if mine or opened != "" or why_not(way) == "":
		return
	way = _first_way()
	stay = false
	_assign_t = 0.0
	if why_not(way) == "":
		battle.hud.note("남은 길로 — %s" % WAYS[way].name, true)


## 병기가 떠나는 자리: 치는 편의 진영
func _home_z(ours: float) -> float:
	return FOE_FROM if mine else ours


## 병기에 딸린 공병을 붙인다(crew.gd)
func _man_engine(e: Dictionary) -> void:
	var is_ram: bool = e == ram
	var seats: Array = RAM_SEATS if is_ram else LAD_SEATS
	e.crew = Crew.new(crowd, 1 if mine else 0, seats, RAM_MIN if is_ram else LAD_MIN, seats.size())
	e.crew.muster(Vector2(e.x, e.z), PI, seats.size(), 5.0 if not mine else 5.6)


## 병기에서 손을 놓는다: 빌려 온 병사는 제 부대로, 딸린 공병은 가까운 보병 부대에 든다. 돌려줌: 놓은 사람들
func _let_go(e: Dictionary) -> PackedInt32Array:
	if e.crew == null:
		return PackedInt32Array()
	var out: PackedInt32Array = e.crew.release()
	var best = null
	for u in army.alive_units(1 if mine else 0):
		if u.kind == Army.INF and not u in guards and (best == null or u.pos.distance_to(Vector2(e.x, e.z)) < best.pos.distance_to(Vector2(e.x, e.z))):
			best = u
	if best != null:
		e.crew.enlist(best)
	e.crew = null
	return out


func _dye(c: Color) -> ShaderMaterial:
	var m: ShaderMaterial = Works.material().duplicate()
	m.set_shader_parameter("team", c)
	return m


# ---------- 여는 길 ----------
func why_not(id: String) -> String:
	if id == "gate" and (not "ram" in att or works != null and ram.dead):
		return "충차가 없다"
	if id == "wall" and not Battlefield.moat and (not "ladder" in att or works != null and lads.all(func(l): return l.dead)):
		return "운제가 없다"
	if id == "dig" and (not "tunnel" in att or works != null and (works.tunnel.is_empty() or works.tunnel.dead)):
		return "땅굴이 없다"
	if id == "wall" and Battlefield.moat:
		return "해자가 깊어 사다리를 댈 수 없다"
	if id == "call" and String(battle.cfg.get("them_leader", "")) == "":
		return "부를 만한 장수가 없다"
	if id == "ruse" and not battle.cfg.get("inside", false):
		return "성안에 우리 사람이 없다(지도에서 반간이나 첩자)"
	return ""


func advice() -> String:
	if why_not("ruse") == "":
		return "ruse"
	if why_not("call") == "" and war.temper == "fierce" and int(World.sample_char(battle.hero_id).get("str", 70)) >= 80:
		return "call"
	if why_not("wall") == "" and (float(battle.cfg.get("wall", 60.0)) >= 75.0 or why_not("gate") != "" or Preps.foiled_by("ram", seen).size() > Preps.foiled_by("ladder", seen).size()):
		return "wall"
	return "gate" if why_not("gate") == "" else ("dig" if why_not("dig") == "" else _first_way())


## 작전 회의에서 책사가 하는 한마디
func tip() -> String:
	if mine:
		return "%s 몰고 옵니다. %s 맞서십시오." % [World.eul(Preps.names(seen)), World.ro(Preps.names(Preps.best_def(seen, purse)))] if not seen.is_empty() else "적이 무엇을 몰고 오는지 모릅니다. 두루 갖추십시오."
	var wall := int(battle.cfg.get("wall", 60.0))
	return {"ruse": "성안에 우리 사람이 있습니다. 횃불이 오르면 문이 열립니다.", "call": "대장이 성급하니, 문 앞에서 이름을 부르면 나올 것입니다.",
		"wall": "성벽이 단단합니다(%d). 문을 치기보다 사다리로 오르십시오." % wall, "gate": "성벽은 %d — 충차로 문을 치는 것이 빠릅니다." % wall, "dig": "위로는 막혔습니다. 땅 밑으로 들어가십시오."}[advice()]


func pick(id: String) -> void:
	if why_not(id) == "":
		way = id
		_torch_at = TORCH if id == "ruse" else 75.0


## 싸우다가 여는 길을 바꾼다(지휘 화면의 단추, 또는 영웅이 벽에 올랐을 때). 부대는 곧 그리로 간다
func turn(id: String, say := true) -> void:
	if mine or opened != "" or id == way or why_not(id) != "":
		return
	way = id
	if id == "ruse":
		_torch_at = minf(_torch_at, maxf(clock + 12.0, TORCH))
	stay = false
	_assign_t = 0.0
	for u in army.alive_units(0):
		if u.kind == Army.INF and u.order in [Army.MOVE, Army.HOLD]:
			u.by = "mind"
	if say:
		battle.hud.pop("여는 길을 바꾼다 — %s" % WAYS[id].name.split(" — ")[0], true)


## 뒤이어 나올 적이 나타나는 자리
func wave_spot(i: int) -> Vector2:
	var step := float((i + 1) / 2) * (1.0 if i % 2 == 0 else -1.0)
	return Vector2(step * 16.0, 8.0) if mine else Vector2(step * 11.0, -106.0)


func posted(u) -> bool:
	if mine or u in guards:
		return true
	return not opened in ["", "sortie"] and Bulwark.zone(u.pos) == 2 and (_open_t < LINE_SEC or _open_t < LINE_MAX and _came < LINE_IN)


# ---------- 세우기(war.spawn 뒤) ----------
func arrange() -> void:
	var foes: Array = army.units.filter(func(u): return u.team == 1)
	if mine:
		_arrange_home(foes)
		return
	var inf: Array = foes.filter(func(u): return u.kind == Army.INF)
	var bow: Array = foes.filter(func(u): return u.kind == Army.BOW)
	var cav: Array = foes.filter(func(u): return u.kind == Army.CAV)
	# 쇠뇌는 벽 위로, 보병 한 부대는 벽을 지키고, 나머지가 성 밖에서 맞선다
	for i in bow.size():
		_man(bow[i], -26.0 if i % 2 == 0 else 26.0, 0.0)
	for u in inf:
		if "벽" in u.name:
			_man(u, 36.0 if "오른" in u.name else -36.0, 0.0)
	var out := inf.filter(func(u): return not u in guards)
	for i in out.size():
		army.place(out[i], Vector2([0.0, -17.0, 17.0, -32.0, 32.0][mini(i, 4)], -52.0 - 3.0 * i), 0.0)
	for i in cav.size():
		army.place(cav[i], Vector2(30.0 if i % 2 == 0 else -30.0, -58.0), 0.0)


func _man(u, x: float, face: float) -> void:
	army.place(u, Vector2(x, -87.4), face)
	u.width = 14.0
	guards.append(u)
	for s in u.squads:
		for i in army._men_of(s):
			crowd.pos[i] = Bulwark.walk(crowd.pos[i], crowd.pos[i], 0.6)


## 우리 부대를 벽 위와 마당에 세운다(작전 회의에서 진형을 바꿔도 이 자리 그대로)
func arrange_ours() -> void:
	guards = guards.filter(func(u): return u.team != 0)
	var n := 0
	for u in army.units:
		if u.team != 0:
			continue
		match u.kind:
			Army.BOW:
				_man(u, 28.0, 0.0)
			Army.CAV:
				army.place(u, Vector2(-14.0, -104.0), 0.0)
			_:
				if n < 2:
					_man(u, -30.0 if n == 0 else 36.0, 0.0)
				else:
					army.place(u, Vector2((n - 2) * 13.0, -103.0), 0.0)
				n += 1


func _arrange_home(foes: Array) -> void:
	arrange_ours()
	var n := 0
	for i in foes.size():
		var u = foes[i]
		var x: float = [0.0, -28.0, 28.0, -14.0, 14.0, -40.0, 40.0][i % 7]
		army.place(u, Vector2(x, (-30.0 if u.kind == Army.INF else (-40.0 if u.kind == Army.BOW else -16.0)) + 6.0 * int(i / 7)), PI)


func lad_x(k: int) -> float:
	return Bulwark.LAD_X[k]


## 지키는 싸움에서 영웅이 서는 자리
func post() -> Vector2:
	return Vector2(24.0, -87.2)


# ---------- 문짝 ----------
func _build_doors() -> void:
	# 카메라에 가까운 문짝은 화면 끝까지 비운다: 문길에서 싸울 때 문짝이 화면의 절반을 덮었다
	var thin: ShaderMaterial = Works.material().duplicate()
	thin.set_shader_parameter("near_cut", 9.0)
	thin.set_shader_parameter("cut_wide", 1.0)
	for s in [-1.0, 1.0]:
		var w := Works.new()
		w.ink(Works.RED.darkened(0.12), Works.DOOR)
		var a := Vector3(0, 0, 0)
		var b := Vector3(-s * 4.0, 0, 0)
		if s < 0.0:
			w.panel(a, b, 5.9)
			w.panel(b + Vector3(0, 0, -0.22), a + Vector3(0, 0, -0.22), 5.9)
		else:
			w.panel(b, a, 5.9)
			w.panel(a + Vector3(0, 0, -0.22), b + Vector3(0, 0, -0.22), 5.9)
		w.ink(Works.LOG_D, Works.WOOD)
		for y in [0.5, 3.0, 5.6]:
			w.beam(Vector3(-s * 0.05, y, 0.06), Vector3(-s * 3.95, y, 0.06), 0.30, 0.14)
		w.beam(Vector3(-s * 3.92, 0, -0.1), Vector3(-s * 3.92, 5.9, -0.1), 0.18, 0.3)
		var n := Node3D.new()
		add_child(n)
		n.position = Vector3(s * 4.02, 0.05, Bulwark.Z + 1.9)
		Works.alone(n, w.mesh(), Transform3D.IDENTITY, thin)
		_doors.append(n)


func _door_tick(delta: float) -> void:
	if _door_t < 0.0:
		return
	_door_t += delta
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var n: Node3D = _doors[i]
		if _door_way == "gate":
			# 부서진 문: 버티다가 천천히 기울고, 끝에 가서 쿵(느리게 → 빠르게)
			var u := clampf((_door_t - 0.12 * i) / 0.85, 0.0, 1.0)
			n.rotation = Vector3(-PI * 0.49 * pow(u, 2.6), 0.10 * s * u, 0.03 * s * sin(u * 9.0) * (1.0 - u))
			if _door_t - delta < 0.85 + 0.12 * i and _door_t >= 0.85 + 0.12 * i:
				battle.fx.dust(Vector3(s * 2.0, 0.2, Bulwark.Z - 2.0), 4.0, 22, 2.0)
				Game.sfx("fall", 0.0, 0.6)
				Game.add_shake(0.9)
		else:
			var u2 := smoothstep(0.0, 1.0, clampf(_door_t / 2.0, 0.0, 1.0))
			n.rotation.y = -s * 1.32 * u2


## 문길을 열고 닫는다. 열리는 순간 문루 앞길 한가운데에 있던 장수는 옆으로 비켜선다(문길 위가 비므로)
func _swing(yes: bool) -> void:
	if yes:
		for a in [battle.hero] + battle.allies:
			var p: Vector2 = a.pos2()
			if Bulwark.on_gate(p) and absf(p.x) < 5.4:
				a.position.x = 5.6 if p.x >= 0.0 else -5.6
	Bulwark.open_gate(yes)


func open(how: String) -> void:
	if opened != "":
		return
	opened = how
	_swing(true)
	army.tide_hi = 100.0
	_door_t = 0.0
	_door_way = "gate" if how == "gate" else "swing"
	Game.sfx("gong", 0.0, 0.9)
	Game.sfx("roar", -1.0)
	Game.slowmo(0.35, 0.8)
	var word: Array = {"gate": ["성문이 부서졌다", "문 안으로 — 성안의 군사가 막아선다"], "wall": ["빗장을 들어 올렸다", "문이 안에서 열린다"], "call": ["성문이 열린다", "장수를 잃은 성이 흔들린다"],
		"ruse": ["횃불이 올랐다", "성안의 우리 사람이 문을 열었다"], "dig": ["땅굴로 든 병사가 빗장을 들었다", "문이 안에서 열린다"], "sortie": ["적이 문을 열고 나온다", "기다리다 못한 성안의 군사가 쏟아진다"]}[how]
	if mine:
		_broke = clock
		if works != null:
			works.finish(how == "gate")
		battle.hud.banner("성문이 깨졌다" if how == "gate" else "땅굴로 든 적이 문을 열었다", "문길에서 막아라 — 물러설 곳이 없다", false, 3.0)
		battle.objective = "문길을 막아라"
		army.add_tide(-16.0)
		for u in army.alive_units(0):
			if u in guards and u.kind == Army.INF:
				guards.erase(u)
			if u.kind == Army.INF:
				army.order(u, Army.MOVE, Vector2(clampf(u.pos.x * 0.2, -7.0, 7.0), -99.0), null, "player")
		return
	if works != null:
		works.finish(how == "gate")
	battle.hud.banner(word[0], word[1], how != "sortie", 3.0)
	battle.objective = "성안의 적을 깨뜨려라"
	stay = false          # 앞서 「지켜라」고 한 부대도 함께 들어간다(들어가지 않게 하려면 다시 지키라 하면 된다)
	if how != "sortie":
		army.add_tide({"gate": 14.0, "wall": 20.0, "call": 8.0, "ruse": 22.0, "dig": 18.0}[how])
		for u in army.alive_units(1):
			army.shock(u, {"gate": 8.0, "wall": 12.0, "call": 6.0, "ruse": 15.0, "dig": 13.0}[how], 20.0, "열린 성문")
	for v in war.waves:
		v.t = (7.0 if how == "wall" else 2.2) if v == war.waves[0] else 20.0          # 벽을 넘은 부대가 계단을 내려와 모일 겨를
		if how == "call":
			for q in v.units:
				q[3] = float(q[3]) * 0.6          # 장수를 잃은 성: 사기가 뚝 떨어져 나온다
	if how == "wall":
		# 가장 위험한 길을 앞장서서 연 값: 장수의 기세가 가득 차고 숨을 돌리며, 군사들이 뒤따라 용기를 낸다
		battle.hero.momentum = 100.0
		battle.hero.hp = minf(battle.hero.max_hp, battle.hero.hp + battle.hero.max_hp * 0.4)
		for u in army.alive_units(0):
			army.cheer(u, 16.0)
	_open_t = 0.0
	_came = 0
	_in.clear()
	for r in climbs.values():
		r.cut(5.0)


# ---------- 줄지어 들어가기(치는 싸움) ----------
## 문이 열리면 두 줄로(보병 → 쇠뇌 → 기병), 사다리가 걸리면 한 줄로, 벽 위에 있던 사람은 계단으로. 길은 모두 route.gd.
## 부대의 닻은 먼저 마당에 옮겨 두고 사람은 저마다의 길로 들어간다: 닻이 벽을 뚫고 지나가면 병사들이 벽 밑에서 헤맸다
func _storm_tick(delta: float) -> void:
	if mine:
		return
	for r in climbs.values() + stairs.values() + gates:
		r.tick(delta)
	if opened == "":
		return
	_open_t += delta
	if _open_t < 1.2:
		return
	if gates.is_empty():
		_lay_gates()
	var in_yard: bool = Bulwark.zone(battle.hero.pos2()) == 2
	var line: Array = army.alive_units(0).filter(func(u): return not u in _in and u.order != Army.BACK and not (stay and u.by == "player") and (u.order != Army.FOLLOW or in_yard))
	line.sort_custom(func(a, b): return a.pos.distance_squared_to(Vector2(0, -78)) < b.pos.distance_squared_to(Vector2(0, -78)))
	var foot: bool = line.any(func(u): return u.kind == Army.INF)
	for u in line:
		if opened == "sortie" and _foot and u.kind != Army.INF:
			continue          # 적이 쏟아져 나오는 동안에는 보병이 문 앞에서 맞선다
		if u.kind == Army.CAV and (foot or gates[0].waiting() + gates[1].waiting() > 8):
			# 말은 사람의 줄이 다 든 뒤에: 그동안 문 앞으로 다가와 선다
			if u.goal.distance_to(Vector2(0, -42)) > 3.0 and u.engaged < 0.2 or u.order == Army.CHARGE and Bulwark.zone(u.pos) == 0:
				army.order(u, Army.MOVE, Vector2(0, -42), null, "mind")
			continue
		_enter(u)
	_sweep_t -= delta
	if _sweep_t <= 0.0:
		_sweep_t = 1.5
		_stragglers()
		var n := 0
		for i in crowd.count:
			if crowd.team[i] == 0 and crowd.alive(i) and Bulwark.zone(crowd.pos[i]) == 2:
				n += 1
		_came = maxi(_came, n)


const YARD := [Vector2(-11, -102), Vector2(11, -102), Vector2(0, -104.5), Vector2(-28, -104), Vector2(28, -104), Vector2(0, -108.5), Vector2(-12, -108.5), Vector2(12, -108.5)]


func _lay_gates() -> void:
	var foot := PackedFloat32Array([-1.15, 0.0, 1.15])
	for s in [-1.0, 1.0]:
		gates.append(Route.new(crowd, PackedVector2Array([Vector2(s * 6.0, -64.0), Vector2(s * 2.5, -76.6), Vector2(s * 2.4, -98.4)]), foot, 1.25, 4.8, _through))
	var horse := Route.new(crowd, PackedVector2Array([Vector2(0, -64.0), Vector2(0, -98.4)]), PackedFloat32Array([-2.1, 0.0, 2.1]), 3.3, 6.4, _through)
	horse.wide = 5
	gates.append(horse)


## 부대 하나가 들어간다: 성 밖의 사람은 문으로, 벽 위의 사람은 계단으로
func _enter(u) -> void:
	var low := []
	var high := []
	for s in u.squads:
		for i in army._men_of(s):
			if crowd.alive(i) and crowd.state[i] != Crowd.S_ROUT and crowd.job[i] in [Crowd.J_NONE, Crowd.J_WAIT]:
				match Bulwark.zone(crowd.pos[i]):
					0:
						if crowd.job[i] == Crowd.J_NONE:
							low.append(i)
					1:
						high.append(i)
	army.plant(u, YARD[_in.size() % YARD.size()], PI)
	_in.append(u)
	if u.order != Army.FOLLOW:
		army.order(u, Army.MOVE, u.goal, null, "mind")
	u.pow = maxf(u.pow if u.pow_t > 0.0 else 1.0, 1.3)          # 열린 문으로 밀고 드는 기세
	u.pow_t = maxf(u.pow_t, 14.0)
	_to_gate(low, u.pos.x, u.kind == Army.CAV)
	_to_stairs(high)


func _to_gate(ids: Array, x: float, horse := false) -> void:
	if ids.is_empty():
		return
	if horse:
		gates[2].add(ids)
		return
	var k := 0 if x < 0.0 else 1
	if gates[k].waiting() > gates[1 - k].waiting() + 24:
		k = 1 - k
	gates[k].add(ids)


func _to_stairs(ids: Array) -> void:
	for sd in [-1, 1]:
		var some := ids.filter(func(i): return (crowd.pos[i].x > 0.0) == (sd > 0) and not Bulwark.on_ladder(crowd.pos[i]))
		if some.is_empty():
			continue
		if not stairs.has(sd):
			stairs[sd] = Route.new(crowd, PackedVector2Array([Vector2(sd * Bulwark.STAIR, -88.4), Vector2(sd * Bulwark.STAIR, -104.8)]), PackedFloat32Array([-0.5, 0.5]), 1.25, 3.6, _through)
			stairs[sd].line = 0.0
			stairs[sd].tail = false
		stairs[sd].add(some)


## 문이나 계단을 다 지났다: 부대의 자리로 간다
func _through(_i: int) -> void:
	pass


## 줄에서 떨어져 나와 밖에 남은 사람 · 늦게 온 사람 · 충차를 밀던 사람을 다시 줄에 세운다: 한 사람도 밖에 남지 않게
func _stragglers() -> void:
	var foot := [[], []]
	var horse := []
	var high := []
	for i in crowd.count:
		if crowd.team[i] != 0 or crowd.job[i] != Crowd.J_NONE and crowd.job[i] != Crowd.J_WAIT or not crowd.alive(i) or crowd.state[i] == Crowd.S_ROUT or crowd.tgt[i] != -1:
			continue
		var id: int = crowd.sq_unit[crowd.squad[i]]
		if id < 0 or id >= army.units.size() or not army.units[id] in _in:
			continue
		match Bulwark.zone(crowd.pos[i]):
			0:
				if crowd.job[i] == Crowd.J_NONE:
					if crowd.kind[i] == 4:
						horse.append(i)
					else:
						foot[0 if crowd.pos[i].x < 0.0 else 1].append(i)
			1:
				high.append(i)
	_to_gate(foot[0], -1.0)
	_to_gate(foot[1], 1.0)
	_to_gate(horse, 0.0, true)
	_to_stairs(high.filter(func(i): return not stairs.values().any(func(r): return r.has(i))))


## 걸린 사다리로 오른다(k = 0 왼쪽 · 1 오른쪽)
func _climb(k: int, ids: Array) -> void:
	if not climbs.has(k):
		var s := -1.0 if k == 0 else 1.0
		var x: float = Bulwark.LAD_X[k]
		if k == Bulwark.SPAN:
			climbs[k] = Route.new(crowd, PackedVector2Array([Vector2(x, -62.5), Vector2(x, -74.5), Vector2(x, -84.8), Vector2(x - 0.8, -87.0)]), PackedFloat32Array([-0.75, 0.75]), 1.15, 4.6, _on_top.bind(k))
			climbs[k].line = 8.0
			climbs[k].add(ids)
			return
		climbs[k] = Route.new(crowd, PackedVector2Array([Vector2(x, -70.0), Vector2(x, -75.6), Vector2(x, -83.6), Vector2(x - s * 0.6, -86.4)]), PackedFloat32Array([0.0]), 1.0, 4.2, _on_top.bind(k))
		climbs[k].line = 8.0
	climbs[k].add(ids)


## 사다리나 널다리가 떨어졌다: 오르던 줄을 흩고, 다시 걸리면 새로 세운다
func cut_climb(k: int) -> void:
	if climbs.has(k):
		climbs[k].clear()
		climbs.erase(k)
	_up.clear()


## 벽 위에 올라섰다: 빗장 쪽으로 석 줄을 지어 나아간다(다섯이 빗장 곁에 서면 문이 열린다). 문이 이미 열렸으면 계단으로
func _on_top(i: int, k: int) -> void:
	if opened != "":
		_to_stairs([i])
		return
	var n: int = _tops.get(k, 0)
	_tops[k] = n + 1
	var s := -1.0 if k == 0 else 1.0
	crowd.job[i] = Crowd.J_WAIT
	crowd.job_at[i] = Vector2(s * minf(Bulwark.LATCH + 0.4 + 1.25 * (n / 3), 44.0), [-87.6, -86.3, -88.9][n % 3])
	crowd.job_yaw[i] = Crowd.yaw_of(Vector2(-s, 0))
	crowd.job_v[i] = 3.4


# ---------- 매 프레임(war.tick) ----------
func tick(delta: float) -> void:
	arm()
	clock += delta
	if clock > TIRED and not army.over:
		army.add_tide((1.0 if army.tide >= 0.0 else -1.0) * 1.7 * delta)
	_door_tick(delta)
	_tower_tick(delta)
	_home_cut(delta)
	_ram_tick(delta)
	for k in 2:
		_lad_tick(k, delta)
	_place()
	_crews(delta)
	works.tick(delta)
	_storm_tick(delta)
	_stone_tick(delta)
	_assign_t -= delta
	if _assign_t <= 0.0:
		_assign_t = 1.0
		_assign()
	if mine:
		_home_tick(delta)
	else:
		_ways_tick(delta)


## 적이 무너진 뒤(chase)에도 들어가던 줄은 끝까지 들어간다
func after(delta: float) -> void:
	if works != null:
		works.after(delta)
	_door_tick(delta)
	_tower_tick(delta)
	_home_cut(delta)
	_place()
	_crews(delta)
	_storm_tick(delta)


## 문루 앞길에 올라서면 카메라가 문루 안에 들어앉는다: 그동안 문루를 성기게 비운다
func _tower_tick(delta: float) -> void:
	var want := 1.0 if Bulwark.on_gate(battle.hero.pos2()) and not battle.cine_cam and battle.phase in ["hold", "chase"] else 0.0
	if want == _cut and (_cut_mat != null) == (_cut > 0.0):
		return
	_cut = move_toward(_cut, want, delta * 4.5)
	if _cut > 0.0 and _cut_mat == null:
		_cut_mat = Works.material().duplicate()
	for mi in battle.field.city.get("works", []):
		if String(mi.get_meta("piece", "")) in ["tower", "wing"]:
			mi.material_override = _cut_mat if _cut > 0.0 else Works.material()
	if _cut > 0.0:
		_cut_mat.set_shader_parameter("near_cut", lerpf(6.0, 19.0, _cut))
		_cut_mat.set_shader_parameter("cut_wide", _cut)
	else:
		_cut_mat = null


## 마당에 들어서면 카메라와 장수 사이의 집을 비운다(지붕이 장수를 통째로 가렸다)
func _home_cut(delta: float) -> void:
	var want := 1.0 if Bulwark.zone(battle.hero.pos2()) == 2 and not battle.cine_cam and battle.phase in ["hold", "chase"] else 0.0
	if want == _homes and (_homes_mat != null) == (_homes > 0.0):
		return
	_homes = move_toward(_homes, want, delta * 4.0)
	if _homes > 0.0 and _homes_mat == null:
		_homes_mat = Works.material().duplicate()
		_homes_mat.set_shader_parameter("cut_wide", 0.6)
	for mi in get_tree().get_nodes_in_group("homes"):
		mi.material_override = _homes_mat if _homes > 0.0 else Works.material()
	if _homes > 0.0:
		_homes_mat.set_shader_parameter("near_cut", lerpf(6.0, 11.5, _homes))
	else:
		_homes_mat = null


## 적이 병기의 앞을 막아섰나
func _barred(at: Vector2) -> bool:
	var bar := 0
	for i in crowd.query(at + Vector2(0, -3.6), 4.6, 0 if mine else 1):
		if not Bulwark.sheer(crowd.pos[i], at):
			bar += 1
	return bar > 5


## 우리 병기는 보병의 뒤를 따라간다: 성 밖에 버티는 보병이 있으면 앞줄보다 다섯 걸음 뒤, 말만 남았으면 조금 앞서도 된다
func _behind(z: float) -> bool:
	return mine or _clear or z > _front() + (5.0 if _foot else -6.0)


## 병기마다의 공병을 제자리에: 병기가 덜컹거리고 물러났다 칠 때 손잡이를 잡은 사람도 함께 움직인다
func _crews(delta: float) -> void:
	if ram.crew != null:
		ram.crew.tick(delta, Vector2(ram.x, float(ram.z) + _rock()), PI + float(ram.x) * 0.05, ram.v)
	for l in lads:
		if l.crew != null:
			l.crew.tick(delta, Vector2(l.x, l.z), PI, l.v if not l.on else 0.0)
	var bulk := PackedFloat32Array()
	if not ram.dead:
		bulk.append_array([ram.x, ram.z, 2.0, 1.75])
	for l in lads:
		if not l.dead and not l.on and l.back <= 0.0 and l.fall < 0.0:
			bulk.append_array([l.x, l.z, 1.9, 1.7])
	crowd.bulk = bulk


## 병기에 부딪힌 장수는 옆으로 비켜 간다
func bump(p: Vector2) -> Vector2:
	for b in range(0, crowd.bulk.size(), 4):
		var c := Vector2(crowd.bulk[b], clampf(p.y, crowd.bulk[b + 1] - crowd.bulk[b + 2], crowd.bulk[b + 1] + crowd.bulk[b + 2]))
		var d := p - c
		var r: float = crowd.bulk[b + 3] + 0.5
		if d.length_squared() < r * r:
			if absf(d.x) < 0.05:
				d.x = 0.05
			p = c + d.normalized() * r
	return p


func _ram_tick(delta: float) -> void:
	if ram.dead and spare > 0 and opened == "":
		_ram_back -= delta
		if _ram_back <= 0.0:
			spare -= 1
			ram.dead = false
			ram.hp = 1.0
			ram.z = _home_z(RAM_FROM) - 2.0
			ram.on = false
			ram.swing = 0.0
			ram.node.scale = Vector3.ONE
			_man_engine(ram)
			battle.hud.banner("충차가 또 온다", "적이 새 충차를 밀고 온다", false, 2.2)
			Game.sfx("drum", -2.0, 0.7)
		return
	ram.v = 0.0
	if ram.dead or ram.crew == null:
		return
	var c = ram.crew
	if opened != "":
		# 길을 비켜 준다: 들어가는 두 줄 사이로 곧게 물러나 멈추고, 밀던 사람들도 무기를 들고 뒤따라 들어간다
		ram.swing = 0.0
		if c.hands > 0:
			ram.v = -minf(3.2, 1.2 + c.hands * 0.25)
			ram.z = minf(RAM_BACK, float(ram.z) - ram.v * delta)
		if ram.z >= RAM_BACK or c.hands + c.coming == 0:
			ram.v = 0.0
			_let_go(ram)
		return
	if ram.z > RAM_TO:
		var top := 1.5 if mine else RAM_PACE * (1.0 if way == "gate" else SECOND) * (RUN if _clear else 1.0)
		if clock < (13.0 if mine else (2.0 if way == "gate" else 12.0)) or not _behind(ram.z) or _barred(Vector2(0, ram.z)):
			top = 0.0
		ram.v = c.pace(top)
		ram.z = maxf(RAM_TO, float(ram.z) - ram.v * delta)
		if not mine and clock > 10.0 and way == "gate" and c.short() > 0 and c.coming == 0:
			war.tip("crew", "충차를 밀 사람이 없다 — 보병이 곁에 가면 저절로 붙는다")
		return
	if not ram.on:
		ram.on = true
		battle.hud.banner("충차가 문에 닿았다", "쇠뇌대로 성가퀴를 눌러라 — 돌이 떨어진다" if not mine else "문루 곁에서 %s — 돌과 물을 쏟아라" % Game.button_name("chance"), not mine, 2.6)
	if c.hands < c.least:
		ram.swing = move_toward(ram.swing, 0.0 if ram.swing < 0.72 else 1.0, delta * 0.8)          # 밀 사람이 모자라다: 통나무가 멎는다
		if ram.swing >= 1.0:
			ram.swing = 0.0
		return
	var was: float = ram.swing
	ram.swing += delta / RAM_SEC * lerpf(0.6, 1.0, clampf(float(c.hands - c.least) / 5.0, 0.0, 1.0))
	if was < 0.72 and ram.swing >= 0.72:
		gate_hp = maxf(0.0, gate_hp - 1.0 / gate_max)
		Game.sfx("quake", -3.0, 0.8)
		Game.add_shake(0.5 if battle.hero.pos2().distance_to(Vector2(0, -78)) < 26.0 else 0.15)
		battle.fx.dust(Vector3(0, 1.4, Bulwark.Z + 2.6), 1.8, 10, 1.0)
		for n in _doors:
			var tw := create_tween()
			tw.tween_property(n, "position:z", Bulwark.Z + 1.55, 0.05)
			tw.tween_property(n, "position:z", Bulwark.Z + 1.9, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		if gate_hp <= 0.001:
			open("gate")
	if ram.swing >= 1.0:
		ram.swing = 0.0


## 충차가 뒤로 물러났다가 치는 만큼(앞뒤로, m)
func _rock() -> float:
	var s: float = ram.swing
	if s <= 0.0:
		return 0.0
	if s < 0.6:
		return lerpf(0.0, 1.1, smoothstep(0.0, 0.6, s))
	return lerpf(1.1, -0.35, pow((s - 0.6) / 0.12, 2.0)) if s < 0.72 else lerpf(-0.35, 0.0, smoothstep(0.72, 1.0, s))


## 이긴 뒤의 볼거리: 충차가 아직 문 앞에 있으면 곁으로 치운다
func clear_way() -> void:
	if ram.dead and ram.z < -66.0:
		ram.node.visible = false
	ram.x = ASIDE
	ram.z = -71.5
	_place()


## 우리 보병의 가장 앞(북쪽)
func _front() -> float:
	var z := 0.0
	for u in army.alive_units(0):
		if u.kind != Army.CAV:
			z = minf(z, u.pos.y)
	return z


func _lad_tick(k: int, delta: float) -> void:
	var l: Dictionary = lads[k]
	if l.dead:
		return
	if l.fall >= 0.0:
		l.fall += delta / 1.5
		if l.fall >= 1.0:
			l.fall = -1.0
			l.lives -= 1
			l.back = lerpf(16.0, 9.0, heavy)
			battle.fx.dust(Vector3(l.x, 0.3, LAD_TO + 8.0), 5.0, 24, 2.0)
			Game.sfx("fall", -2.0, 0.6)
			if l.lives <= 0:
				l.dead = true
				l.node.visible = false
			else:
				l.z = _home_z(LAD_FROM) - (10.0 if mine else 34.0)
				l.hp = 3
		return
	l.v = 0.0
	if l.back > 0.0:
		l.back -= delta
		if l.back <= 0.0:
			_man_engine(l)          # 새 사다리와 새 사람들
		return
	if l.on or l.crew == null:
		return
	if opened != "" and not mine:
		_let_go(l)          # 문이 열렸다: 사다리는 세워 두고 문으로 간다
		return
	l.wait -= delta
	var c = l.crew
	var top := 2.3 if mine else LAD_PACE * (1.0 if way == "wall" else SECOND) * (RUN if _clear else 1.0)
	if l.wait > 0.0 or not mine and clock < (2.0 if way == "wall" else 12.0) or not _behind(l.z) or _barred(Vector2(l.x, l.z)):
		top = 0.0
	l.v = c.pace(top)
	if not mine and clock > 10.0 and way == "wall" and c.short() > 0 and c.coming == 0:
		war.tip("crew", "사다리를 밀 사람이 없다 — 보병이 곁에 가면 저절로 붙는다")
	l.z = maxf(LAD_TO, l.z - delta * float(l.v))
	if l.z <= LAD_TO:
		l.on = true
		l.v = 0.0
		Bulwark.dock(k, true)
		var hands := _let_go(l)
		if not mine and way == "wall":
			_climb(k, Array(hands))          # 밀던 사람들이 가장 먼저 오른다
			stay = false          # 지키고 섰던 부대도 뒤따라 오른다
			for u in army.alive_units(0):
				if u.kind == Army.INF and u.order == Army.HOLD:
					u.by = "mind"
		Game.sfx("clang", -2.0, 0.6)
		if mine:
			battle.hud.banner("%s 사다리가 걸렸다" % ["왼쪽", "오른쪽"][k if battle.cam_yaw < 1.0 else 1 - k], "달려가 세게 세 번 — 밀어 넘어뜨려라", false, 2.6)
		else:
			battle.hud.banner("사다리가 걸렸다", "벽 위로 — 문루 곁 붉은 원에서 빗장을 든다", true, 2.6)
			battle.say(battle.hero_id, "b_charge", 3, 0.4)


## 병기가 떠난 자리에서 성까지 얼마나 왔나(0~1)
func _gone(z: float, from: float, to: float) -> float:
	var a := _home_z(from)
	return clampf((z - a) / (to - a), 0.0, 1.0)


## 병기의 자리: 밀고 가는 덜컹거림, 충차는 뒤로 물러났다가 친다(예비 동작), 넘어가는 사다리는 느리게 시작해 빠르게
## 땅의 높낮이를 따라 앉힌다: [높이, 앞뒤로 기운 만큼, 옆으로 기운 만큼]
func _lay(x: float, z: float) -> Vector3:
	var f: float = battle.ground_y(Vector2(x, z - 2.3))
	var b: float = battle.ground_y(Vector2(x, z + 2.3))
	var l: float = battle.ground_y(Vector2(x - 1.5, z))
	var r: float = battle.ground_y(Vector2(x + 1.5, z))
	return Vector3((f + b) * 0.5, atan((f - b) / 4.6), atan((r - l) / 3.0))


func _place() -> void:
	var rn: Node3D = ram.node
	var push := _rock()
	var g := _lay(ram.x, ram.z)
	rn.transform = Transform3D(Basis(Vector3.RIGHT, g.y) * Basis(Vector3.BACK, g.z) * Basis(Vector3.UP, PI + float(ram.x) * 0.05) * Basis(Vector3.BACK, 0.012 * sin(float(ram.z) * 5.0)), Vector3(ram.x, g.x + 0.03 * absf(sin(float(ram.z) * 4.0)), float(ram.z) + push))
	for l in lads:
		if l.dead:
			continue
		var n: Node3D = l.node
		var tilt := 0.0
		if l.fall >= 0.0:
			tilt = 1.45 * pow(clampf(l.fall, 0.0, 1.0), 2.4)
		elif l.hp < 3:
			tilt = 0.05 * (3 - int(l.hp)) + 0.02 * sin(clock * 9.0) * (3 - int(l.hp))
		n.visible = l.back <= 0.0
		g = _lay(l.x, l.z) if not l.on else Vector3.ZERO
		n.transform = Transform3D(Basis(Vector3.RIGHT, tilt + g.y) * Basis(Vector3.BACK, g.z) * Basis(Vector3.UP, PI).scaled(Vector3.ONE * 0.88), Vector3(l.x, g.x + 0.025 * absf(sin(float(l.z) * 4.0)), l.z))


## 벽 위에서 떨어지는 돌: 충차 곁을 노린다. 쇠뇌대가 성가퀴를 겨누고 있으면 뜸해진다
func _stone_tick(delta: float) -> void:
	for i in range(_stones.size() - 1, -1, -1):
		var q: Dictionary = _stones[i]
		q.t += delta
		var u: float = q.t / q.sec
		q.node.position = Vector3(lerpf(q.a.x, q.b.x, minf(u, 1.0)), lerpf(q.a.y, q.b.y, minf(1.0, u * u)), lerpf(q.a.z, q.b.z, minf(u, 1.0)))
		q.node.rotation += Vector3(6.0, 1.0, 3.0) * delta
		if u >= 1.0:
			_smash(q)
			q.node.queue_free()
			_stones.remove_at(i)
	if mine or opened != "":
		return
	_foe_pour(delta)
	_foe_fire(delta)
	if not ram.on or ram.dead:
		return
	_rock_t -= delta
	if _rock_t > 0.0:
		return
	var held_down: bool = army.alive_units(0).any(func(u): return u.kind == Army.BOW and u.pos.distance_to(Vector2(0, -84)) < 37.0 and u.engaged < 0.3) or works.manned
	_rock_t = randf_range(5.0, 7.0) * (2.4 if held_down else 1.0)
	stats.rock += 1
	drop(Vector2(randf_range(-2.6, 2.6), randf_range(-78.5, -75.0)), 2.6, 1, 9.0)
	if not held_down:
		war.tip("rock", "문 위에서 돌이 떨어진다 — 쇠뇌대를 앞으로 보내 성가퀴를 누르자")


## 그 사다리 위의 벽에 버티는 적이 있나(사람이 있어야 쏟고 굴린다)
func _held(x: float) -> bool:
	for i in crowd.query(Vector2(x, -87.0), 11.0, 1):
		if Bulwark.zone(crowd.pos[i]) == 1:
			return true
	return false


## 지키는 적이 걸린 사다리에 끓는 물을 쏟고 통나무를 굴린다
func _foe_pour(delta: float) -> void:
	if not ("water" in def or "log" in def):
		return
	_pour_t -= delta
	if _pour_t > 0.0:
		return
	_pour_t = 1.0
	for l in lads:
		if l.dead or not l.on or not _held(l.x):
			continue
		var at := Vector2(l.x, -78.5)
		if crowd.query(at, 5.0, 0).size() < 3 and battle.hero.pos2().distance_to(at) > 5.0:
			continue
		_pour_t = randf_range(6.5, 9.0) * (0.65 if "water" in def and "log" in def else 1.0) * (1.8 if works.manned else 1.0)
		if "water" in def and (not "log" in def or randf() < 0.5):
			war.tip("pour", "벽 위에서 끓는 물이 쏟아진다 — 벽을 지키는 군사를 쇠뇌로 누르자")
			scald(at, 0, 5)
		else:
			war.tip("roll", "벽 위에서 통나무가 굴러 내린다 — 김이 오르면 비켜서자")
			roll(l.x, 0)
			_knock(l)
		return


## 통나무에 세 번 맞은 우리 사다리는 넘어간다. 뒤에 둔 새 사다리를 다시 밀고 온다
func _knock(l: Dictionary) -> void:
	l.hp -= 1
	if l.hp > 0:
		return
	var k := lads.find(l)
	get_tree().create_timer(0.7, false).timeout.connect(func() -> void:
		if opened != "" or not l.on:
			return
		l.fall = 0.0
		l.on = false
		Bulwark.dock(k, false)
		cut_climb(k)
		crowd.killer = "넘어진 사다리"
		for i in crowd.query(Vector2(l.x, -80.0), 4.0, 0):
			if absf(crowd.pos[i].x - float(l.x)) < 1.4:
				crowd.damage(i, 30.0, Vector2(0, 1), 5.0, 4.0, false)
		battle.hud.banner("사다리가 넘어갔다", "뒤의 새 사다리를 밀고 온다", false, 2.4)
		Game.sfx("fall", -1.0, 0.7)
		army.add_tide(-5.0))


## 지키는 적의 불화살: 다가온 충차를 태운다
func _foe_fire(delta: float) -> void:
	if not "fire" in def or ram.dead or ram.z > -55.0:
		return
	_foe_burn -= delta
	if _foe_burn > 0.0:
		return
	var from := PackedVector2Array()
	for u in army.alive_units(1):
		if u.kind == Army.BOW:
			for s in u.squads:
				for i in army._men_of(s):
					if crowd.alive(i) and from.size() < 22:
						from.append(crowd.pos[i])
	if from.is_empty():
		return          # 쏠 사람이 없다
	_foe_burn = randf_range(11.0, 14.0) * (1.7 if works.manned else 1.0)
	war.tip("foe_fire", "충차에 불화살이 쏟아진다 — 벽 위의 쇠뇌를 먼저 쓰러뜨리자")
	var at := Vector2(0, ram.z)
	battle.fx.volley(from, at, 2.2, 1.1, battle.ground_y, true)
	Game.sfx("bow", -2.0, 0.9)
	get_tree().create_timer(1.1, false).timeout.connect(func() -> void:
		if ram.dead or opened != "":
			return
		battle.fx.fire(battle.gpos(Vector2(0, ram.z), 1.6), 1.5, 5.0, 1.1)
		hit_ram(0.24))


## 끓는 물 한 솥: at 둘레의 team 편이 덴다
func scald(at: Vector2, team: int, most: int) -> void:
	battle.fx.volley_mark(battle.gpos(at, 0.0), 3.4, 0.9)
	battle.fx.dust(Vector3(at.x, 6.0, -81.0), 2.6, 30, 1.8, Color(0.94, 0.95, 0.95))
	Game.sfx("fall", -4.0, 1.3)
	get_tree().create_timer(0.9, false).timeout.connect(func() -> void:
		battle.fx.dust(Vector3(at.x, 0.8, at.y), 3.6, 34, 2.2, Color(0.94, 0.95, 0.95))
		crowd.killer = "끓는 물"
		var c := 0
		for i in crowd.query(at, 4.0, team):
			if c < most and (Bulwark.zone(crowd.pos[i]) != 1 or Bulwark.on_ladder(crowd.pos[i])):
				crowd.damage(i, 9.0, Vector2(randf() - 0.5, 1.0).normalized(), 3.0, 0.0, false)
				c += 1
		if team == 0 and battle.hero.pos2().distance_to(at) < 3.4:
			battle._on_hero_struck(13.0, at))


## 통나무를 굴려 사다리를 쓸어 내린다
func roll(x: float, team: int) -> void:
	var n := MeshInstance3D.new()
	var w := Works.new()
	w.ink(Works.LOG, Works.BARK)
	w.pole(Vector3(-1.6, 0, 0), Vector3(1.6, 0, 0), 0.3, 0.28, 8)
	n.mesh = w.mesh()
	n.material_override = Works.material()
	add_child(n)
	n.position = Vector3(x, Bulwark.TOP + 1.2, -83.4)
	battle.fx.volley_mark(battle.gpos(Vector2(x, -76.0), 0.0), 2.4, 1.0)
	var tw := create_tween()
	tw.tween_property(n, "position", Vector3(x, 0.4, -75.6), 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(n, "rotation:x", 14.0, 1.0)
	tw.tween_callback(func() -> void:
		battle.fx.dust(Vector3(x, 0.4, -75.6), 2.4, 16, 1.4)
		Game.sfx("fall", -4.0, 0.8)
		crowd.killer = "굴린 통나무"
		var c := 0
		for i in crowd.query(Vector2(x, -78.6), 5.0, team):
			if (Bulwark.on_ladder(crowd.pos[i]) or absf(crowd.pos[i].x - x) < 1.9 and Bulwark.zone(crowd.pos[i]) == 0) and c < 7:
				crowd.damage(i, 11.0, Vector2(0, 1), 6.0, 3.0, false)
				c += 1
		var h: Vector2 = battle.hero.pos2()
		if team == 0 and absf(h.x - x) < 1.8 and h.y > -83.5 and h.y < -73.5:
			battle._on_hero_struck(12.0, Vector2(x, -84.0)))
	tw.tween_property(n, "position:z", -72.5, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(3.0)
	tw.tween_callback(n.queue_free)


## at에 돌 하나. team = 떨어뜨리는 편
func drop(at: Vector2, r: float, team: int, hurt: float) -> void:
	var n := Works.alone(self, Rampart.piece("stone"))
	n.scale = Vector3.ONE * 1.6
	_stones.append({"node": n, "t": 0.0, "sec": 0.95, "a": Vector3(at.x * 0.9, 11.6, -81.6), "b": Vector3(at.x, 0.3, at.y), "r": r, "team": team, "hurt": hurt})
	battle.fx.volley_mark(battle.gpos(at, 0.0), r, 0.95)


func _smash(q: Dictionary) -> void:
	var at := Vector2(q.b.x, q.b.z)
	battle.fx.dust(q.b, 2.2, 14, 1.4)
	Game.sfx("fall", -7.0, 0.8)
	crowd.killer = "떨어진 돌"
	var c := 0
	for i in crowd.query(at, q.r, 1 - int(q.team)):
		if crowd.grip[i] == 1 and randf() < 0.7:
			continue          # 충차의 가죽 지붕이 막아 준다
		if c < 4 and not Bulwark.sheer(crowd.pos[i], at):
			crowd.damage(i, 6.0, (crowd.pos[i] - at).normalized(), 4.0, 3.0 if randf() < 0.5 else 0.0, false)
			c += 1
	if q.team == 1 and battle.hero.pos2().distance_to(at) < q.r and not Bulwark.sheer(battle.hero.pos2(), at):
		battle._on_hero_struck(float(q.hurt), at)


# ---------- 부대가 저절로 하는 일 ----------
## 치는 편의 보병은 맞설 적이 없으면 고른 길로 간다. 장수가 「지켜라」고 했으면 그대로 선다
func _assign() -> void:
	var i := 0
	var horse := 0
	for u in army.alive_units(0):
		if mine or u.by == "mind":
			u.idle_t = 0.0          # 벽을 지키거나 병기를 미는 부대는 할 일을 안다
	for u in army.alive_units(1 if mine else 0):
		if u.kind == Army.INF:
			i += 1
		if u in guards or u.tied or u.frozen > 0.0 or u.order in [Army.FOLLOW, Army.BACK]:
			continue
		if not mine and (stay or u.by == "player" and (u.order == Army.MOVE or u.order == Army.HOLD and u.idle_t < 12.0)):
			continue          # 장수가 따로 시킨 부대
		if u.kind == Army.CAV:
			if mine and opened == "" and u.engaged < 0.1 and army.nearest_foe(u) == null:
				army.order(u, Army.HOLD, Vector2(u.pos.x, maxf(u.pos.y, -34.0)), null, "mind")
			elif mine and opened != "":
				# 문이 깨지면 밖에서 맴돌던 기병도 보병의 뒤를 따라 문길로 밀고 들어온다
				var yard := Vector2(-6.0 + 6.0 * (horse % 3), -101.0)
				horse += 1
				if clock - _broke > lerpf(9.0, 5.0, flood) + lerpf(7.0, 5.0, flood) * horse and u.engaged < 0.2 and (u.goal.distance_to(yard) > 3.0 or u.order != Army.MOVE and u.pos.distance_to(yard) > 6.0):
					army.order(u, Army.MOVE, yard, null, "mind")
					if not _horse_in:
						_horse_in = true
						battle.hud.banner("적의 기병이 들어온다", "부서진 문으로 말이 쏟아진다 — 문길에 창을 세워라", false, 2.6)
						Game.sfx("horn", -3.0, 0.9)
			continue
		if u.kind == Army.BOW:
			if not works.mound.is_empty() and works.mound.done:
				continue          # 토산에 오른다(earthwork.gd)
			var at := Vector2(clampf(u.pos.x, -16.0, 16.0), -60.0)
			if mine and u.pos.distance_to(at) > 9.0 and u.engaged < 0.1:
				army.order(u, Army.MOVE, at, null, "mind")
			continue
		if u.engaged > 0.2:
			continue
		var foe = army.nearest_foe(u)
		if opened != "" and not mine:
			if u in _in and foe != null and u.order != Army.CHARGE:
				army.order(u, Army.CHARGE, Vector2.INF, null, "mind")          # 마당에 든 부대는 남은 적에게 달려든다. 들어가는 일은 _storm_tick
			continue
		if foe != null and not mine and opened == "" and foe.kind == Army.CAV and foe.pos.distance_to(u.pos) > 14.0:
			foe = null          # 멀리서 맴도는 말은 창을 든 보병을 붙들지 못한다
		if foe != null:
			# 벽 위나 성안에서는 저절로 들이친다. 성 밖의 적과 어떻게 싸울지는 장수의 몫이다
			if (mine or opened != "" or Bulwark.zone(u.pos) != 0) and u.order != Army.CHARGE:
				army.order(u, Army.CHARGE, Vector2.INF, null, "mind")
			continue
		var spot := Vector2([-9.5, 9.5, -10.5, 10.5, 0.0][(i - 1) % 5], -50.0 + 9.5 * ((i - 1) / 2))
		if opened != "":
			spot = Vector2(-5.0 + 5.0 * (i % 3), -99.0)
		elif mine:
			spot = _foe_spot(i)
		elif Bulwark.ladder[Bulwark.SPAN] and (i % 3 == 0 or way != "wall" and i % 3 != 1 or way == "wall" and not lads[i % 2].on):
			# 토산의 널다리: 두 줄로 건넌다
			if not u in _up:
				_up.append(u)
				army.order(u, Army.HOLD, u.pos, null, "mind")
				_climb(Bulwark.SPAN, _idle_men(u))
			continue
		elif way == "wall" and i <= 4 and not Battlefield.moat:
			var k := i % 2
			if lads[k].on:
				# 사다리가 걸렸다: 온 부대가 한 줄로 오른다
				if not u in _up:
					_up.append(u)
					army.order(u, Army.HOLD, u.pos, null, "mind")
					_climb(k, _idle_men(u))
				continue
			var past: bool = lads[k].z < -68.0          # 사다리가 지날 길은 비워 두었다가, 지나간 뒤에 그 뒤로 모인다
			spot = Vector2(Bulwark.LAD_X[k] * (1.0 if past else 0.74), -58.0 if i <= 2 else -48.0)
		elif way == "dig" and i <= 2 and not works.tunnel.is_empty():
			spot = Earthwork.SHAFT + Vector2(-4.0 + 11.0 * (i - 1), 1.0 + 2.0 * i)          # 파는 일꾼을 지키다가 굴로 든다
		elif way == "gate":
			spot.y -= 7.5          # 충차가 지날 가운데를 비우고 양옆에 선다. 문이 열리면 그 자리에서 곧장 두 줄이 된다
		if u.goal.distance_to(spot) > 3.0 or u.order != Army.MOVE and u.pos.distance_to(spot) > 6.0:
			army.order(u, Army.MOVE, spot, null, "mind")


## 다른 일을 맡지 않은 그 부대의 병사들
func _idle_men(u) -> Array:
	var men := []
	for q in u.squads:
		for m in army._men_of(q):
			if crowd.job[m] == Crowd.J_NONE:
				men.append(m)
	return men


## 장수의 명령(war.command 뒤)
func on_command(name: String) -> void:
	stay = name == "hold"
	if name == "charge" and not mine:
		for u in army.alive_units(0):
			if u.kind == Army.INF and army.nearest_foe(u) == null:
				u.by = "mind"          # 칠 적이 없으면 병기로 간다
		_assign_t = 0.0


func _foe_spot(i: int) -> Vector2:
	var k := i % 3
	if Bulwark.ladder[Bulwark.SPAN] and k != 0:
		return Vector2(Bulwark.LAD_X[Bulwark.SPAN] - 3.0, -87.4)
	if k == 0 and not ram.dead:
		return Vector2(0.0, float(ram.z) + 4.5)
	var l: Dictionary = lads[0 if k == 1 else 1]
	if l.dead:
		l = lads[1 if k == 1 else 0]
	if l.dead:
		if not works.tunnel.is_empty() and not works.tunnel.dead and k == 1:
			return Earthwork.SHAFT + Vector2(3.0, 3.0)
		if not works.mound.is_empty() and not works.mound.dead and k == 2:
			return Earthwork.MOUND + Vector2(-9.0, 6.0)
		return Vector2(0.0, float(ram.z) + 5.0) if not ram.dead else Vector2(0, -56.0)
	return Vector2(float(l.x) * 0.9, -87.4) if l.on else Vector2(l.x, float(l.z) + 3.0)


func _ways_tick(delta: float) -> void:
	_foot = army.alive_units(1).any(func(u): return not u in guards and u.kind != Army.CAV and Bulwark.zone(u.pos) == 0)
	if opened != "":
		# 성 밖과 마당이 비었는데 벽 위에만 남은 군사는 활을 버린다
		if war.waves.is_empty() and not army.alive_units(1).any(func(u): return not u in guards):
			for u in army.alive_units(1):
				army.shock(u, 120.0, 100.0, "열린 성문")
		if war.king == null or not war.king.here():          # 항우와 맞선 동안은 king.gd가 적는다
			battle.objective = "성에서 나온 적을 깨뜨려라" if army.alive_units(1).any(func(u): return not u in guards and Bulwark.zone(u.pos) == 0) else "열린 문으로 — 성안의 적을 깨뜨려라"
		_spot_tick(Vector2.INF, 0.0)
		return
	_clear = not army.alive_units(1).any(func(u): return not u in guards)
	if _taunted >= 0.0:
		_taunted += delta
		if _taunted > 3.4:
			open("call")
		return
	# 빗장: 벽 위 문루 곁, 또는 마당에 내려섰으면 문 안쪽(장수만)
	var h = battle.hero
	var at: Vector2 = h.pos2()
	var z := Bulwark.zone(at)
	var bar := latch_spot(at)
	var by_hero: bool = bar != Vector2.INF and at.distance_to(bar) < LATCH_R and h.state != "dead"
	var barred: bool = bar != Vector2.INF and not crowd.query(bar, 3.2, 1).is_empty()          # 곁에 적이 있으면 들 수 없다
	var by_men := by_hero and not barred
	for s in [-1.0, 1.0]:
		var c := Vector2(s * Bulwark.LATCH, -87.4)
		if crowd.query(c, 3.2, 1).is_empty() and crowd.query(c, 3.4, 0).size() >= 5:
			by_men = true
	_spot_tick(bar if not Bulwark.on_ladder(at) else Vector2.INF, _latch / latch_sec())
	_latch = _latch + delta if by_men else maxf(0.0, _latch - delta)
	if _latch > latch_sec():
		open("wall")
		return
	# 꾀: 성안의 우리 사람
	if battle.cfg.get("inside", false) and clock > _torch_at:
		if not _torch:
			_torch = true
			battle.fx.fire(Vector3(9.0, 11.0, -83.0), 1.2, 40.0, 1.6)
			battle.hud.banner("문루에 횃불이 오른다", "약속한 신호다 — 문 앞으로", true, 2.6)
			Game.sfx("horn", -2.0)
		_latch = 0.0
		if clock > _torch_at + (6.0 if not "earth" in def else 13.0):
			open("ruse")
		return
	if clock > SORTIE:
		open("sortie")
	# 영웅이 벽에 올랐으면 부대도 그 길을 따른다
	if Bulwark.zone(at) == 1 and way != "wall" and not Bulwark.on_ladder(at):
		turn("wall")
	# 이름을 두 번 불러도 나오지 않거나, 겨루어 졌다: 말로는 열 수 없다
	if way == "call" and not battle.duel.on and battle.duel.spent():
		way = _first_way(true)
		_assign_t = 0.0
		battle.hud.banner("말로는 열리지 않는다", "남은 길: %s" % String(WAYS[way].name).split(" — ")[0] if why_not(way) == "" else "적이 나올 때까지 버틴다", false, 2.4)
	# 할 일
	if by_hero and barred:
		battle.objective = "빗장 곁의 적부터 물리쳐라"
	elif by_hero or _latch > 0.0:
		battle.objective = "빗장을 들어 올린다"
	elif z == 1:
		battle.objective = "문루 곁 붉은 원에 서서 빗장을 들어라"
	elif z == 2:
		battle.objective = "성문 안쪽 붉은 원에 서서 빗장을 들어라"
	elif not _clear:
		battle.objective = "성 밖의 적을 밀어내라"
	else:
		var eta := lad_eta()
		battle.objective = {"gate": "충차를 밀어 문을 부숴라", "wall": "토산의 널다리로 벽에 올라라" if Bulwark.ladder[Bulwark.SPAN] else "사다리로 벽에 올라라" if eta <= 0 else "사다리가 걸리면 벽에 올라라  %d초" % eta, "call": "문 앞에서 적장의 이름을 불러라  (%s)" % Game.button_name("lock"), "dig": _dig_word(),
			"ruse": "횃불이 오르기를 기다려라  %d초" % maxi(0, int(ceilf(_torch_at - clock)))}[way]


func _dig_word() -> String:
	if works.tunnel.is_empty() or works.tunnel.dead:
		return "남은 길로 성을 열어라"
	if works.tunnel.done:
		return "땅굴로 든 병사들이 빗장을 든다"
	return "땅굴을 파는 일꾼을 지켜라  %d%%" % roundi(works.tunnel.k * 100.0) if works.tunnel.crew.hands >= works.tunnel.crew.least or works.tunnel.k <= 0.0 else "땅굴에 일꾼이 없다 — 보병을 곁으로"


## 빗장을 드는 데 걸리는 때: 문 안쪽에 흙이 쌓였으면 파헤치고 들어야 한다
func latch_sec() -> float:
	return 1.6 if not "earth" in def else 4.2


## 여기서 들 빗장은 어디인가: 벽 위면 같은 쪽 문루 곁, 마당이면 성문 안쪽, 성 밖이면 없다
func latch_spot(p: Vector2) -> Vector2:
	match Bulwark.zone(p):
		1:
			return Vector2(Bulwark.LATCH * (1.0 if p.x >= 0.0 else -1.0), -87.5)
		2:
			return Vector2(0.0, -97.2)
	return Vector2.INF


## 가장 먼저 걸릴 사다리까지 몇 초(이미 걸렸으면 0)
func lad_eta() -> int:
	var best := 99.0
	for l in lads:
		if not l.dead:
			best = minf(best, 0.0 if l.on else _lad_sec(l))
	return ceili(best) if best < 99.0 else 0


func _lad_sec(l: Dictionary) -> float:
	return (float(l.z) - LAD_TO) / (float(l.v) if l.v > 0.3 else LAD_PACE * (1.0 if way == "wall" else SECOND) * (RUN if _clear else 1.0))


## 빗장을 드는 자리: 바닥의 붉은 원. 서 있으면 안에서부터 차오른다(글과 화살표만으로는 어디에 서야 하는지 몰라 지나쳐 버렸다)
func _spot_tick(at: Vector2, k: float) -> void:
	if at == Vector2.INF:
		if _spot != null:
			_spot.visible = false
		return
	if _spot == null:
		_spot = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2.ONE * LATCH_R * 2.0
		q.orientation = PlaneMesh.FACE_Y
		_spot.mesh = q
		_spot_mat = ShaderMaterial.new()
		_spot_mat.shader = load("res://src/render/spot.gdshader")
		_spot_mat.render_priority = 9
		_spot.material_override = _spot_mat
		_spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_spot)
	_spot.visible = battle.phase == "hold" and not battle.cine_cam
	_spot.position = Vector3(at.x, Bulwark.height(at.x, at.y) + 0.14, at.y)
	_spot_mat.set_shader_parameter("k", clampf(k, 0.0, 1.0))


## 싸움터 위에 띄울 표시(hud.gd의 _draw_marks): 어디로 가야 하는지
func marks() -> Array:
	var out := []
	if battle.phase != "hold" or works == null:
		return out
	var p: Vector2 = battle.hero.pos2()
	var z := Bulwark.zone(p)
	var red := Color("#c2410c")
	if mine:
		for k in 2:
			var l: Dictionary = lads[k]
			if opened == "" and l.on and l.fall < 0.0:
				out.append({"at": Vector2(l.x, -85.0), "y": 2.6, "glyph": "梯", "text": "사다리 — 세게 쳐서 민다", "k": float(l.hp) / 3.0, "col": red})
		if opened == "" and Bulwark.ladder[Bulwark.SPAN]:
			out.append({"at": Vector2(Earthwork.MOUND.x, -85.4), "y": 2.6, "glyph": "堙", "text": "널다리 — 세게 쳐서 민다", "k": float(works.span.hp) / Earthwork.SPAN_HP, "col": red})
		if opened == "" and ram.on and not ram.dead and boil_cd <= 0.0 and _under(p) == Vector2.INF:
			out.append({"at": Vector2(17.5 * (1.0 if p.x >= 0.0 else -1.0), -85.0), "y": 2.6, "glyph": "湯", "text": "%s %s" % [Game.button_name("chance"), "끓는 물" if "water" in def else "돌"], "k": 1.0, "col": Color("#23435c")})
		if opened == "" and not works.tunnel.is_empty() and not works.tunnel.dead and works.tunnel.k > 0.8 and not "jar" in def:
			out.append({"at": Earthwork.EXIT, "y": 2.6, "glyph": "穴", "text": "땅굴로 든 적" if works.tunnel.done else "땅이 울린다", "k": works.tunnel.k, "col": red})
		if opened != "" and p.distance_to(Vector2(0, -97)) > 14.0:
			out.append({"at": Vector2(0, -97), "y": 3.6, "glyph": "門", "text": "문길", "k": 1.0, "col": red})
		return out
	if opened != "":
		if z != 2 and p.distance_to(Vector2(0, -82)) > 9.0:
			out.append({"at": Vector2(0, -79), "y": 4.0, "glyph": "門", "text": "열린 성문", "k": 1.0, "col": red})
		return out
	if z != 0:
		var bar := latch_spot(p)
		if not Bulwark.on_ladder(p) or p.y < -81.0:
			var on_it: bool = p.distance_to(bar) < LATCH_R
			out.append({"at": bar, "y": 2.8, "glyph": "關", "text": "빗장", "k": clampf(_latch / latch_sec(), 0.0, 1.0), "col": red, "tag": "그대로 서서 든다" if on_it else "빗장 %dm" % int(p.distance_to(bar))})
		return out
	if clock < 6.0:
		return out
	if Bulwark.ladder[Bulwark.SPAN]:
		out.append({"at": Vector2(Earthwork.MOUND.x, -72.0), "y": 13.6, "glyph": "堙", "text": "토산을 올라 성벽으로", "k": 1.0, "col": red})
	elif not works.mound.is_empty() and not works.mound.dead and not works.manned:
		out.append({"at": Vector2(Earthwork.MOUND.x, works.mound.z), "y": 3.0 + 11.0 * works.mound.k, "glyph": "堙", "text": "토산" if not works.mound.done else "쇠뇌대가 오른다", "k": works.mound.k, "col": red})
	match way:
		"wall":
			for k in 2:
				var l: Dictionary = lads[k]
				if not l.dead:
					var none: bool = not l.on and l.crew != null and l.crew.short() > 0
					out.append({"at": Vector2(l.x, maxf(float(l.z), -76.0)), "y": 4.4, "glyph": "梯", "text": "오른다" if l.on else ("사다리 — 밀 사람이 없다" if none else ("%d초 뒤에 걸린다 ·" % ceili(_lad_sec(l)) if _clear else "사다리가 간다")), "k": _gone(l.z, LAD_FROM, LAD_TO), "col": red})
		"gate":
			if not ram.dead and p.distance_to(Vector2(0, ram.z)) > 11.0:
				out.append({"at": Vector2(0, ram.z), "y": 4.4, "glyph": "衝", "text": "충차 — 밀 사람이 없다" if ram.crew != null and ram.crew.short() > 0 else "충차", "k": 1.0 - gate_hp if ram.on else _gone(ram.z, RAM_FROM, RAM_TO), "col": red})
		"call":
			if p.distance_to(Vector2(0, -80)) > 27.0:
				out.append({"at": Vector2(0, -66), "y": 3.4, "glyph": "呼", "text": "이름을 부를 자리", "k": 1.0, "col": red})
		"dig":
			if not works.tunnel.is_empty() and not works.tunnel.dead and not works.tunnel.done:
				out.append({"at": Vector2(Earthwork.SHAFT.x, works.tunnel.z), "y": 3.8, "glyph": "穴", "text": "땅굴", "k": works.tunnel.k, "col": red})
		"ruse":
			out.append({"at": Vector2(9.0, -82.0), "y": 5.0, "glyph": "火", "text": "횃불 %d초" % maxi(0, int(ceilf(_torch_at - clock))) if not _torch else "횃불", "k": clampf(clock / maxf(1.0, _torch_at), 0.0, 1.0), "col": red})
	return out


## 일기토가 끝났다(duel.gd)
func on_duel(won: bool) -> void:
	if won and not mine and opened == "":
		_taunted = 0.0


## 복기의 한 줄(war.gd의 _cause_text)
func cause_text(n: int, win: bool) -> String:
	if mine:
		if not win:
			return "성문이 부서져 적이 밀려들었다" if opened != "" else "사다리를 타고 오른 적을 막지 못했다"
		var did := []
		for q in [["sap", "토산을 무너뜨리고"], ["jar", "땅굴을 막고"]]:
			if int(stats.get(q[0], 0)) > 0:
				did.append(q[1])
		for q in [["tip", "사다리를 %d번 넘어뜨리고"], ["boil", "돌과 물을 %d번 쏟고"], ["burn", "불화살을 %d번 놓아"]]:
			if int(stats[q[0]]) > 0:
				did.append(q[1] % int(stats[q[0]]))
		return "%s 성을 지켰다" % " ".join(PackedStringArray(did)) if not did.is_empty() else "성벽에 기대어 버텼다"
	if not win:
		return "성문 앞에서 떨어지는 돌에 %d명을 잃었다" % n if n > 0 else "성을 열지 못했다"
	return {"gate": "충차로 성문을 부수고 밀려들었다", "wall": "사다리로 벽에 올라 빗장을 들었다", "call": "적장을 끌어내 꺾자 성문이 열렸다", "ruse": "성안의 우리 사람이 문을 열었다", "dig": "땅굴로 들어간 병사들이 문을 열었다",
		"sortie": "문을 열고 나온 적을 맞아 깨뜨렸다"}.get(opened, "성벽 아래에서 적을 깨뜨렸다")


## 문 앞에서는 멀리서도 이름을 부를 수 있다. 돌려줌: 더 잘 나오는 몫, 부를 수 없으면 -1
func taunt() -> float:
	if mine or opened != "" or Bulwark.zone(battle.hero.pos2()) != 0 or battle.hero.pos2().distance_to(Vector2(0, -80)) > 27.0:
		return -1.0
	return 0.38 if way == "call" else 0.12


# ---------- 지키는 싸움 ----------
func _home_tick(delta: float) -> void:
	boil_cd = maxf(0.0, boil_cd - delta)
	burn_cd = maxf(0.0, burn_cd - delta)
	_sally = maxf(0.0, _sally - delta)
	if _sally > 0.0 and opened == "":
		_sally_tick()
	if opened == "":
		_ride_tick(delta)
	var end := HOLD_SEC if opened == "" else maxf(HOLD_SEC, _broke + lerpf(LAST_SEC, LAST_MIN, clampf((_broke - 90.0) / 60.0, 0.0, 1.0)))
	var left := maxi(0, int(ceilf(end - clock)))
	battle.objective = (todo() + "  해 질 때까지 %d:%02d" if opened == "" else "해가 질 때까지 문길을 막아라  %d:%02d") % [left / 60, left % 60]
	if opened == "":
		if clock > 12.0 and boil_cd <= 0.0 and _under(battle.hero.pos2()) != Vector2.INF:
			war.tip("boil", "%s — 벽 아래로 %s 쏟는다" % [Game.button_name("chance"), "돌과 끓는 물을" if "water" in def else "돌을"], true)
	var gone: bool = ram.dead and spare == 0 and lads.all(func(l): return l.dead) and not works.live() and not works.manned
	if clock >= end and opened != "" and not army.over:
		# 문이 깨진 채 해가 졌다: 마당을 누가 차지했나
		var men := [0, 0]
		for i in crowd.count:
			if crowd.hp[i] > 0.0 and crowd.state[i] != Crowd.S_ROUT and Bulwark.zone(crowd.pos[i]) == 2:
				men[crowd.team[i]] += 1
		if OS.get_cmdline_user_args().has("--autotest"):
			print("[성] 해가 졌다: 마당의 우리 %d · 적 %d · 문이 깨진 지 %.0f초" % [men[0], men[1], clock - _broke])
		if men[1] > 24 and men[1] > men[0] * 1.3:
			battle.hud.banner("성안을 내주었다", "해가 졌지만 적이 마당을 차지했다", false, 3.0)
			army.over = true
			war._on_tide_full(false)
			return
	if (clock >= end or gone and opened == "") and not army.over:
		battle.hud.banner("해가 졌다" if not gone else "병기를 모두 부쉈다", "적이 성을 등지고 물러난다", true, 3.0)
		army.over = true
		war._on_tide_full(true)


## 적이 무너졌다: 지키던 성이면 문을 열고 뒤쫓는다. 치던 성이면 — 문이 아직 닫혀 있어도 버틸 군사가 없으니 안에서 문을 연다
func on_rout() -> void:
	for e in [ram] + lads:
		_let_go(e)
	if works != null:
		works.finish()
	if not mine:
		if opened == "":
			opened = "yield"
			_swing(true)
			_door_t = 0.0
			_door_way = "swing"
			battle.hud.banner("성이 문을 열었다", "성 밖의 군사를 모두 잃은 성이 더 버티지 못한다", true, 2.6)
		return
	_swing(true)
	if opened == "":
		for i in 2:
			create_tween().tween_property(_doors[i], "rotation:y", 1.3 if i == 0 else -1.3, 1.6).set_trans(Tween.TRANS_SINE)


## 무너진 적의 대장이 나와 설 자리: 한신과 같은 쪽(성 밖이면 문 앞, 벽 위면 같은 벽 위)이라야 서로 만난다
func stand_of(from: Vector2, want: Vector2) -> Vector2:
	match Bulwark.zone(from):
		0:
			if opened != "" and not mine:
				return Vector2(0.0, -104.0)          # 문이 열렸으면 마당에서 마지막으로 버틴다: 우리 군사가 줄지어 들어가 에워싼다
			return want if Bulwark.zone(want) == 0 else Vector2(clampf(from.x * 0.4, -5.0, 5.0), -70.0)
		1:
			return want if Bulwark.zone(want) == 1 else Vector2(from.x + (9.0 if from.x < 0.0 else -9.0), from.y)
	return Vector2(clampf(want.x, -9.0, 9.0), clampf(want.y, -104.5, -102.5)) if Bulwark.zone(want) == 2 else Vector2(clampf(from.x, -8.0, 8.0), -103.0)


## 무너진 적의 대장과 벽을 사이에 두고 갈라섰으면(한쪽은 벽 위, 한쪽은 마당) 몇 숨 뒤 한신이 있는 데로 온다 — 서로 못 찾아 싸움이 끝나지 않는 일이 없게
func meet(o, hero, delta: float) -> void:
	var h: Vector2 = hero.pos2()
	var p: Vector2 = o.pos2()
	_apart = _apart + delta if Bulwark.zone(h) != Bulwark.zone(p) or h.distance_to(p) > 30.0 else 0.0
	# 가까워도 서로 한 번도 맞지 않은 채 오래 서 있으면 무엇엔가 막힌 것이다
	var worn: float = float(o.hp) + float(hero.hp)
	_still = _still + delta if is_equal_approx(worn, _worn) else 0.0
	_worn = worn
	if _apart < (9.0 if Bulwark.zone(h) != 0 or opened == "" else 24.0) and _still < (16.0 if _apart <= 0.0 else 26.0):
		return
	_apart = 0.0
	_still = 0.0
	var f: Vector2 = hero.forward2() * 11.0
	var at := stand_of(h, battle.clamp_hero(h + f, h))
	if at.distance_to(h) < 4.0:
		at = stand_of(h, battle.clamp_hero(h - f, h))
	o.position = battle.gpos(at, 0.0)
	o.state = "approach"
	o.t = 0.0


## 벽 위의 이 자리에서 쏟으면 어디에 떨어지나. 알맞은 과녁이 없으면 INF
func _under(p: Vector2) -> Vector2:
	if Bulwark.zone(p) != 1:
		return Vector2.INF
	if absf(p.x) < 16.4 + REACH and not ram.dead and ram.z < -70.0:
		return Vector2(0.0, float(ram.z) + 0.6)          # 문루 곁에서는 문 앞까지 쏟아진다
	var n := 0
	var c := Vector2.ZERO
	for i in crowd.query(Vector2(p.x, -76.5), REACH, 1):
		if crowd.pos[i].y > -80.0:
			n += 1
			c += crowd.pos[i]
	return c / n if n >= 4 else Vector2.INF


## 지키는 싸움의 「지금 할 일」 하나: 가장 급한 것
func todo() -> String:
	for m in works.tunnel.get("men", []):
		if crowd.alive(m.i) and Bulwark.zone(crowd.pos[m.i]) == 2:
			return "마당에 든 적을 베어라"
	for k in 2:
		if lads[k].on and lads[k].fall < 0.0:
			return "%s 사다리를 밀어 넘어뜨려라" % ["왼쪽", "오른쪽"][k if battle.cam_yaw < 1.0 else 1 - k]
	if Bulwark.ladder[Bulwark.SPAN]:
		return "토산에서 적이 건너온다 — 널다리를 밀어내라"
	if ram.on and not ram.dead:
		return "충차가 문을 친다 — %s" % ("문루 곁에서 %s" % Game.button_name("chance") if boil_cd <= 0.0 else ("불화살 %s" % Game.button_name("cmd_volley") if "fire" in def and burn_cd <= 0.0 else "버텨라"))
	if not works.mound.is_empty() and not works.mound.dead and works.mound.k > 0.4:
		if "sap" in def:
			return "토산 밑을 파는 일꾼을 지켜라"
		return "토산의 쇠뇌를 피해 버텨라" if works.mound.done else "토산이 오른다"
	return "성을 지켜라"


## E: 돌과 끓는 물
func boil() -> bool:
	if not mine or opened != "":
		return false
	if ride_out():
		return true
	var at := _under(battle.hero.pos2())
	if at == Vector2.INF:
		battle.hud.pop("벽 아래에 과녁이 없다", false)
		return true
	if boil_cd > 0.0:
		battle.hud.pop("%s — %d초" % ["물이 끓는 중" if "water" in def else "돌을 나르는 중", int(ceilf(boil_cd))], false)
		return true
	boil_cd = BOIL_CD
	stats.boil += 1
	battle.hero._start("order", Vector2.ZERO)
	Game.sfx("fall", -1.0, 1.2)
	for i in (2 if not "log" in def else 4):
		drop(at + Vector2(randf_range(-3.0, 3.0), randf_range(-1.6, 1.8)), 2.6, 0, 0.0)
	for l in lads:
		if l.on and absf(float(l.x) - battle.hero.pos2().x) < REACH + 2.0:          # 곁에 걸린 사다리를 쓸어 내린다
			if "log" in def:
				roll(l.x, 1)
			if "water" in def:
				scald(Vector2(l.x, -78.5), 1, 5)
	if not ram.dead and at.distance_to(Vector2(ram.x, ram.z)) < 5.0 and "log" in def:
		hit_ram(0.06)
	if not "water" in def:
		return true
	battle.fx.dust(Vector3(at.x, 3.0, -80.6), 3.6, 34, 1.8, Color(0.94, 0.95, 0.95))
	get_tree().create_timer(0.8, false).timeout.connect(func() -> void:
		battle.fx.dust(Vector3(at.x, 0.8, at.y), 4.6, 40, 2.4, Color(0.94, 0.95, 0.95))
		crowd.killer = "끓는 물"
		var c := 0
		for i in crowd.query(at, 4.4, 1):
			if c < 11 and not Bulwark.sheer(crowd.pos[i], at):
				crowd.damage(i, 5.0, Vector2(randf() - 0.5, 1.0).normalized(), 4.0, 0.0, false)
				c += 1
		if not ram.dead and at.distance_to(Vector2(ram.x, ram.z)) < 5.0:
			hit_ram(0.24))
	return true


## 4: 불화살로 병기를 태운다
func burn() -> bool:
	if not mine or opened != "" or not "fire" in def:
		return false          # 불화살을 갖추지 않았으면 여느 쇠뇌 한 번
	if not army.alive_units(0).any(func(u): return u.kind == Army.BOW):
		battle.hud.pop("쇠뇌대가 없다", false)
		return true
	if burn_cd > 0.0:
		battle.hud.pop("불화살을 재는 중 — %d초" % int(ceilf(burn_cd)), false)
		return true
	if ram.dead and spare == 0:
		return false          # 태울 충차가 없다: 여느 쇠뇌 한 번
	if ram.dead or ram.z > -34.0:
		battle.hud.pop("충차가 아직 멀다", false)
		return true
	burn_cd = BURN_CD
	stats.burn += 1
	var at := Vector2(0, ram.z)
	var from := PackedVector2Array()
	for u in army.alive_units(0):
		if u.kind == Army.BOW:
			for s in u.squads:
				for i in army._men_of(s):
					if crowd.alive(i) and from.size() < 26:
						from.append(crowd.pos[i])
	battle.hero._start("order", Vector2.ZERO)
	battle.fx.volley(from, at, 2.4, 1.1, battle.ground_y, true)
	Game.sfx("bow", 0.0, 0.9)
	get_tree().create_timer(1.1, false).timeout.connect(func() -> void:
		battle.fx.fire(battle.gpos(at, 1.6), 1.7, 6.0, 1.2)
		hit_ram(0.26))
	return true


func hit_ram(v: float) -> void:
	if ram.dead:
		return
	ram.hp -= v
	if ram.hp > 0.0:
		return
	ram.dead = true
	_let_go(ram)
	_ram_back = lerpf(18.0, 11.0, heavy)
	battle.hud.banner("충차가 부서졌다" if mine else "충차가 불탔다", "" if spare == 0 or not mine else "뒤에 또 하나가 있다", mine, 2.2)
	battle.fx.dust(Vector3(ram.x, 1.0, ram.z), 5.0, 30, 2.4)
	battle.fx.fire(Vector3(ram.x, 0.8, ram.z), 2.6, 24.0, 1.5)
	Game.sfx("fall", 0.0, 0.5)
	var tw := create_tween()
	tw.tween_property(ram.node, "scale", Vector3(1.12, 0.34, 1.12), 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	var k := lerpf(1.0, 0.4, heavy)          # 많은 적은 병기 하나에 덜 흔들린다
	if not mine:
		army.add_tide(-10.0)
		for u in army.alive_units(0):
			army.shock(u, 5.0, 8.0, "부서진 병기")
		lost("ram")
		return
	army.add_tide(14.0 * k)
	for u in army.alive_units(1):
		army.shock(u, 7.0 * k, 12.0 * k, "부서진 병기")


## 영웅이 사다리 머리에서 세게 쳤다(battle.strike가 부른다)
func heavy_at(p: Vector2, f: Vector2, rng: float) -> bool:
	if not mine or Bulwark.zone(p) != 1:
		return false
	for k in 2:
		var l: Dictionary = lads[k]
		if l.on and l.fall < 0.0 and p.distance_to(Vector2(l.x, -84.4)) < rng + 1.6 and f.y > -0.2:
			shove(k, 1)
			return true
	return f.y > -0.2 and works.hit_span(p, rng)


func shove(k: int, n: int) -> void:
	var l: Dictionary = lads[k]
	if l.fall >= 0.0 or l.back > 0.0:
		return
	l.hp -= n
	Game.sfx("clang", -2.0, 0.5)
	Game.add_shake(0.35)
	if l.hp > 0:
		battle.hud.pop("사다리가 휘청인다 — %d번 더" % l.hp, true)
		return
	l.fall = 0.0
	l.on = false
	stats.tip += 1
	# 오르던 병사가 함께 넘어간다
	crowd.killer = "넘어진 사다리"
	for i in crowd.query(Vector2(l.x, -80.5), 5.0, 1):
		if Bulwark.on_ladder(crowd.pos[i]):
			crowd.damage(i, 30.0, Vector2(0, 1), 9.0, 6.0, true)
	Bulwark.dock(k, false)
	battle.hud.banner("사다리를 넘어뜨렸다", "", true, 1.8)
	Game.sfx("roar", -3.0)
	Game.slowmo(0.4, 0.5)
	var v := lerpf(1.0, 0.4, heavy)
	army.add_tide(10.0 * v)
	battle.hero.momentum = minf(100.0, battle.hero.momentum + 18.0)
	for u in army.alive_units(1):
		army.shock(u, 5.0 * v, 8.0 * v, "부서진 병기")


## 1: 기병을 내보낸다. 문이 잠깐 열린다(크게 얻고 크게 잃는다)
func sally() -> bool:
	if not mine or opened != "":
		return false
	var cav: Array = army.alive_units(0).filter(func(u): return u.kind == Army.CAV)
	if "earth" in def:
		battle.hud.pop("문 안쪽을 흙으로 막아 나갈 수 없다", false)
		return true
	if cav.is_empty() or _sally > 0.0:
		battle.hud.pop("내보낼 기병이 없다" if cav.is_empty() else "기병이 이미 나갔다", false)
		return true
	_sally = 26.0
	_swing(true)
	for i in 2:
		var tw := create_tween()
		tw.tween_property(_doors[i], "rotation:y", (1.3 if i == 0 else -1.3), 0.9)
		tw.tween_interval(8.0)
		tw.tween_property(_doors[i], "rotation:y", 0.0, 1.0)
	for u in cav:
		var aim := Vector2(0.0, float(ram.z) + 6.0 if not ram.dead else -58.0)
		if ram.dead and not works.mound.is_empty() and not works.mound.dead and not works.mound.done:
			aim = Vector2(Earthwork.MOUND.x, works.mound.z + 7.0)
		elif ram.dead and not works.tunnel.is_empty() and not works.tunnel.dead and not works.tunnel.done:
			aim = Vector2(Earthwork.SHAFT.x, works.tunnel.z + 4.0)
		army.order(u, Army.PASS, aim, null, "player")
	battle.hud.banner("문을 열고 나간다", "기병이 병기를 부순다", true, 2.4)
	Game.sfx("gallop", 0.0)
	return true


func _sally_tick() -> void:
	var cav: Array = army.alive_units(0).filter(func(u): return u.kind == Army.CAV)
	for u in cav:
		works.raid(u)
		if not ram.dead and u.pos.distance_to(Vector2(ram.x, ram.z)) < 8.0:
			hit_ram(0.02)
		for k in 2:
			if not lads[k].dead and not lads[k].on and lads[k].fall < 0.0 and u.pos.distance_to(Vector2(lads[k].x, lads[k].z)) < 7.0 and lads[k].back <= 0.0 and lads[k].wait <= 0.0:
				lads[k].dead = true
				lads[k].node.visible = false
				_let_go(lads[k])
				battle.fx.dust(Vector3(lads[k].x, 1.0, lads[k].z), 5.0, 26, 2.0)
				battle.hud.pop("기병이 운제를 부쉈다", true)
				army.add_tide(8.0)
	if _sally < 17.0 and Bulwark.gate and _ride <= 0.0 and not cav.any(func(u): return Bulwark.zone(u.pos) == 2):
		Bulwark.open_gate(false)
	if _sally < 1.0:
		_sally = 0.0
		if Bulwark.gate and _ride <= 0.0:
			Bulwark.open_gate(false)


# ---------- 몸소 나가기(M4-12, 1/1 운영자: "도시를 지킬 때 직접 말을 끌고 나갈 수도 있어야") ----------
## 마당의 문 앞에 서서 E를 누르면 문이 열린다. 나가면 닫히고, 돌아와 문 앞에 서면 다시 열린다.
## 문이 열린 동안은 적도 들어올 수 있다. 문 뒤를 흙으로 막았으면 나가지 못한다.
const RIDE_MOST := 9.0               # 이만큼 지나면 문을 닫는다

func at_gate() -> bool:
	var p: Vector2 = battle.hero.pos2()
	return mine and opened == "" and absf(p.x) < 8.0 and p.y < -87.0 and p.y > -104.5 and Bulwark.zone(p) == 2


func ride_out() -> bool:
	if not at_gate() or _ride > 0.0:
		return false
	if "earth" in def:
		battle.hud.pop("문 안쪽을 흙으로 막아 나갈 수 없다", false)
		return true
	_ride = 0.01
	_rode += 1
	_leaves(1.3)
	battle.hud.banner("문을 열어라", "짧게 치고 돌아온다 — 성 밖에서 문 앞에 서면 다시 연다", true, 2.4)
	Game.sfx("gong", -4.0, 1.1)
	return true


func _leaves(to: float) -> void:
	_swing(to > 0.0)
	for i in 2:
		create_tween().tween_property(_doors[i], "rotation:y", to if i == 0 else -to, 0.8)


func _ride_tick(delta: float) -> void:
	var p: Vector2 = battle.hero.pos2()
	var was := _out
	var lane := absf(p.x) < 5.2 and p.y < -76.0 and p.y > -90.5          # 문길 안
	_out = Bulwark.zone(p) == 0 and not lane and not Bulwark.on_ladder(p)
	if _out and not was:
		army.add_tide(3.0)
	if _ride <= 0.0:
		if _out and battle.hero.hp > 0.0 and absf(p.x) < 7.0 and p.y < -68.0 and not "earth" in def and not Bulwark.gate:
			_ride = 0.01
			_leaves(1.3)
			battle.hud.pop("문이 열린다 — 들어오라", true)
		elif at_gate() and not "earth" in def:
			war.tip("ride", "%s — 문을 열고 말을 달려 나간다" % Game.button_name("chance"), true)
		return
	_ride += delta
	# 장수와 곁의 부장이 다 지났거나, 오래 열려 있었으면 닫는다(문길에 선 사람은 끼우지 않는다)
	var near: bool = battle.allies.any(func(a): return a.visible and absf(a.pos2().x) < 5.2 and a.pos2().y < -76.0 and a.pos2().y > -90.5)
	var through: bool = _ride > 2.5 and not lane and (_out and p.y > -72.0 or not _out and was == _out and _ride > 4.0)
	if (through and not near or _ride > RIDE_MOST) and not lane:
		_ride = 0.0
		if _sally < 17.0:
			_leaves(0.0)


# ---------- 화면 ----------
## 부대 카드의 말: 성을 두고 하는 일이 있으면 그것을, 없으면 빈 글(army.gd의 state_word)
func word(u) -> String:
	if u.team != 0 or u.engaged > 0.2 or u.kind == Army.CAV:
		return ""
	var z := Bulwark.zone(u.pos)
	if u.kind == Army.BOW:
		return "성가퀴를 쏜다" if u.target != null and Bulwark.parted(u.pos, u.target.pos) and not mine else ""
	if z == 1:
		return "벽을 지킨다" if mine else "벽 위에 올랐다"
	if mine or opened != "" or u.by != "mind" or u.order != Army.MOVE:
		return ""
	if way == "wall":
		return "사다리로 간다"
	return "충차를 민다" if not ram.dead and u.pos.distance_to(Vector2(ram.x, ram.z)) < 11.0 else "충차로 간다"


## 하늘에서 볼 때의 이름표 [[자리, 높이, 글, 색]…]
func tags() -> Array:
	if opened != "":
		return [[Vector2(0, -78), 0.0, "열린 성문", Game.on_paper(Game.ours) if not mine else Game.INK]]
	var out := [[Vector2(0, -84 if not mine else -91), 12.0, "성문 %d%%" % roundi(gate_hp * 100.0), Game.INK]]
	if ram.node.visible and not ram.dead:
		out.append([Vector2(ram.x, ram.z), 2.0, "충차", Game.on_paper(Game.ours) if not mine else Game.INK])
	for l in lads:
		if l.node.visible and not l.dead and l.back <= 0.0 and l.wait <= 6.0:
			out.append([Vector2(l.x, maxf(float(l.z), -74.0)), 2.0, "사다리" if not l.on else "걸린 사다리", Game.on_paper(Game.ours) if not mine else Game.INK])
	if works != null:
		for q in [["토산", works.mound, Earthwork.MOUND.x, 11.0], ["땅굴", works.tunnel, Earthwork.SHAFT.x, 2.0]]:
			if not q[1].is_empty() and not q[1].dead:
				out.append([Vector2(q[2], q[1].z), q[3] * float(q[1].k) + 1.5, "%s %d%%" % [q[0], roundi(q[1].k * 100.0)], Game.on_paper(Game.ours) if not mine else Game.INK])
	return out


## 병기와 문의 형편: 전세 칸 왼쪽의 작은 판 [[이름, 0~1, 말, 색]…]
func rows() -> Array:
	var out := []
	var red := Game.HAN
	var blue := Color("#3d7c6b")
	if opened != "":
		return out
	out.append(["성문", gate_hp, "" if mine or not ram.on or ram.dead else "치는 중", blue if mine else red])
	if works != null:
		for q in works.rows():
			out.append(q + [red if mine else blue])
	if "ram" in att and not mine and ram.hp < 1.0:
		out.append(["충차", maxf(0.0, ram.hp), "불탔다" if ram.dead else "불붙는다", blue])
	if mine:
		if not ram.dead:
			out.append(["충차", ram.hp, "친다" if ram.on else "온다", red])
	if not Battlefield.moat and "ladder" in att:
		for k in 2:
			var l: Dictionary = lads[k]
			var side: String = ["왼쪽", "오른쪽"][k if not mine else 1 - k]
			var say := "걸렸다" if l.on else ("넘어졌다" if l.fall >= 0.0 or l.back > 0.0 else ("부서졌다" if l.dead else "온다"))
			out.append(["%s 사다리" % side, _gone(l.z, LAD_FROM, LAD_TO) if not l.dead and l.back <= 0.0 else 0.0, say, red if mine else blue])
	return out


func draw(hud, S: Vector2) -> void:
	var rs := rows()
	if rs.is_empty() or battle.phase != "hold":
		return
	var w := 268.0
	var x := S.x * 0.5 - 380.0 - w - 8.0
	hud._panel(Rect2(x, 16, w, 12.0 + 31.0 * rs.size()))
	for i in rs.size():
		var r: Array = rs[i]
		var y := 22.0 + 31.0 * i
		hud._t(Vector2(x + 12, y + 21), r[0], 19, Game.INK, Game.font_bold)
		hud._bar(Rect2(x + 132, y + 6, 60, 14), r[1], r[3])
		hud._t(Vector2(x + 200, y + 20), r[2], 16, Game.INK2, Game.font_bold)


## 지키는 싸움의 아래 줄 단추(hud.gd의 _draw_orders): [행동, 말, 쓸 수 있나]
func keys() -> Array:
	var cav: bool = army.alive_units(0).any(func(u): return u.kind == Army.CAV)
	var pour := "끓는 물" if "water" in def else ("통나무" if "log" in def else "돌")
	var shot: Array = ["cmd_volley", "불화살" if burn_cd <= 0.0 else "불화살 %d" % ceili(burn_cd), burn_cd <= 0.0 and war.has_bows()]
	if not "fire" in def or ram.dead and spare == 0:
		var cd: float = battle.han_volley_cd
		shot = ["cmd_volley", "쇠뇌" if cd <= 0.0 else "쇠뇌 %d" % ceili(cd), cd <= 0.0 and war.has_bows()]
	if at_gate() and _ride <= 0.0:
		return [["chance", "문 열고 나간다", not "earth" in def], shot,
			["cmd_charge", "기병 나가라", cav and _sally <= 0.0 and not "earth" in def], ["cmd_hold", "지켜라", true]]
	return [["chance", pour if boil_cd <= 0.0 else "%s %d" % [pour, ceili(boil_cd)], boil_cd <= 0.0], shot,
		["cmd_charge", "기병 나가라", cav and _sally <= 0.0 and not "earth" in def], ["cmd_hold", "지켜라", true]]
