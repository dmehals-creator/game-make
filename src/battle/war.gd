extends Node
## 지도에서 들어온 싸움의 전략: 두 군대를 부대로 세우고, 작전 회의(진형·비책), 전세, 적장의 작전 알림과
## 받아칠 길, 비책 쓰기, 싸움의 끝을 맡는다. 셈은 army.gd, 적의 생각은 mind.gd, 위에서 보는 화면은 command_view.gd.

const Army = preload("res://src/battle/army.gd")
const Mind = preload("res://src/battle/mind.gd")
const Crowd = preload("res://src/battle/crowd.gd")
const Battlefield = preload("res://src/battle/battlefield.gd")
const View = preload("res://src/battle/command_view.gd")
const Companion = preload("res://src/battle/companion.gd")
const Gift = preload("res://src/battle/gift.gd")
const Grand = preload("res://src/battle/grand.gd")
const Wits = preload("res://src/battle/wits.gd")
const King = preload("res://src/battle/king.gd")
const Siege = preload("res://src/battle/siege.gd")

## 부대 싸움에서 한신이 맞는 아픔(정형 연습의 몇 배). 혼자 뛰어들면 버티지 못하게
const HERO_HURT := 2.0
## 부대끼리 맞붙을 때 적의 힘 [쉬움, 보통, 어려움]. 영웅이 에워싸여도 싸울 수 있게 된 만큼(12/25),
## 부대를 부리지 않고 칼만 휘두르면 우리 군대가 먼저 무너지게 — 맞수·보통에서 부리면 거의 이기고, 홀로 싸우면 반쯤 진다
const FOE_POW := [1.8, 2.36, 2.6]     # 보통을 올림(1/1 운영자: "난이도가 쉬움" — 전에는 2.2)
const STORY_POW := 1.52        # 열전의 싸움은 저마다의 BOOK이 우리 힘을 정한다
const CHAMP_K := 0.8           # 대열이 선 부대가 영웅의 칼을 견디는 만큼(crowd.gd의 champ_k)
## 영웅의 칼에 하나 쓰러질 때 부대가 겁먹는 만큼. 베는 맛은 그대로 두고, 적의 군대를 무너뜨리는 것은 부대와 함께여야 한다:
## 우리 부대와 떨어진 채면 겁도 덜 먹고(LONE_FEAR) 대열이 선 부대는 칼도 더 견딘다(LONE_EDGE)
const AWE := 0.75
const LONE_FEAR := 0.7
const LONE_EDGE := 0.35
const RAM_GAP := 1.0             # 적 기병의 부딪침(crowd.gd의 ram_gap · ram_top · trot)
const RAM_TOP := 1.5
const TROT := 0.5
const WEARY_FEAR := 26.0       # 지친 만큼 적의 사기가 낮게 시작한다
const WEARY_PACE := 0.35       # 걸음도 느려진다
const WEARY_SEEN := 0.08       # 이보다 지쳤으면 화면에 알린다

## 진형: 송곳 > 기러기 > 둥근 > 송곳
const FORMS := {
	"wedge": {"name": "송곳진", "hanja": "錐行陣", "beats": "geese", "do": "힘 +18% · 빠르기 +12% · 달려들면 적의 줄을 꿰뚫는다", "risk": "서서 기다리면 손해다"},
	"geese": {"name": "기러기진", "hanja": "雁行陣", "beats": "circle", "do": "쇠뇌 +25% · 더 멀리 · 둥근진을 흐트러뜨린다", "risk": "가운데가 얇다"},
	"circle": {"name": "둥근진", "hanja": "圓陣", "beats": "wedge", "do": "덜 다친다(-12%) · 옆과 뒤가 없다", "risk": "걸음이 느리다"},
}
const FORM_ORDER := ["wedge", "geese", "circle"]
## 비책: 한 싸움에 한 번. 적장의 성격에 따라 잘 먹히기도, 덜 먹히기도 한다.
const PLOTS := {
	"feint": {"name": "거짓 후퇴", "hanja": "佯退", "do": "지는 척 물러나, 쫓아오느라 흐트러진 적을 돌아서서 친다", "fierce": 1.4, "guard": 0.6, "spear": 0.9},
	"ambush": {"name": "매복", "hanja": "伏兵", "do": "숨겨 둔 병사 예순이 적의 옆구리에서 일어난다", "fierce": 1.1, "guard": 1.0, "spear": 0.7},
	"fire": {"name": "불화살", "hanja": "火矢", "do": "고른 적 부대에 불을 놓아 대열을 무너뜨린다", "fierce": 1.0, "guard": 1.3, "spear": 1.0},
	"decoy": {"name": "의병(疑兵)", "hanja": "疑兵", "do": "깃발과 먼지로 큰 군대인 척해, 적이 잠시 머뭇거린다", "fierce": 0.6, "guard": 1.4, "spear": 0.9},
}
const PLOT_ORDER := ["feint", "ambush", "fire", "decoy"]
const TEMPER_SAY := {
	"fierce": "성급하다 — 먼저 달려든다. 거짓 후퇴에 잘 걸린다",
	"guard": "신중하다 — 언덕과 대열을 지킨다. 의병과 불에 흔들린다",
	"spear": "노련하다 — 기병을 돌려 옆을 노린다. 속임수에 잘 안 넘어간다",
}
## 적의 작전: 화면에 보일 이름과 받아칠 길
const PLAN_SAY := {
	"flank": ["기병이 %s으로 돈다", "보병을 그쪽에 세우면 창에 걸린다"],
	"hill": ["언덕을 노린다", "먼저 오르거나, 오르는 적을 옆에서 친다"],
	"hunt": ["장수를 노리고 달려든다", "우리 보병 뒤로 끌어들여라"],
	"assault": ["한꺼번에 몰려온다", "「지켜라」로 버티고 기병으로 옆을 친다"],
	"feint": ["너무 쉽게 물러난다", "쫓지 마라 — 덫이다"],
}

var battle = null
var crowd = null
var army = null
var mind = null
var grand = null               # 대계(grand.gd): 수공·화공
var view = null
var siege = null               # 성을 두고 벌이는 싸움(siege.gd): 문 · 벽 · 말 · 꾀
var king = null                # 몸소 나온 항우(king.gd): 적의 대장이 항우인 지도 싸움에만
var wits = null                # 책사의 꾀(wits.gd): 간파 · 가짜 명령 · 이간 · 항복 권고 …
var temper := "guard"
var form := ""                 # 고른 진형
var foe_form := ""
var plot := ""                 # 고른 비책
var plot_used := false
var plot_left := 1             # 남은 비책(보물 「낡은 죽간 병서」가 있으면 둘)
var plot_at := -99.0
var plots_done := []
var plot_mult := 1.0
var plot_state := {}           # 비책이 벌어지는 중
var fires: Array = []          # 불타는 자리 [{at, r, t}]
var plan_now := {}             # 화면에 보일 적의 작전 {title, tip, t, warn}
var plan_mark: Node3D = null
var waves: Array = []          # 아직 오지 않은 적 [{name, t(남은 시간), units: [[병종, 이름, 사람, 사기, 체력, 대장 체력]…], side, warned}]
var han0 := 0
var foe0 := 0
var form_note := ""
var clock := 0.0
var _arr := {}                 # 자리 옮기는 중 {t, from}
var _hint_t := 0.0
var tips := {}
var rescues := 1               # 한신이 쓰러져도 호위병이 구해 내는 횟수
var weary := 0.0               # 지도에서 끌려다닌 적의 지친 만큼(0~0.5, 패왕의 지침)
var alone := 0.0               # 우리 부대와 떨어져 적에게 둘러싸인 정도(0~1): 더 아프고 기세가 더디 찬다
var alone_sec := 0.0           # 그렇게 싸운 시간(복기에 씀)
var gift = null                # 영웅이 타고난 것(gift.gd)
var breath := 0.0              # 우리 부대 곁에서 숨을 고른 시간(1초가 넘으면 체력이 찬다)
var stats := {"orders": 0, "plans": 0, "countered": 0, "duo": 0}
## 틈: 적의 옆이 비거나 대열이 흐트러진 순간을 한신이 알아본다. 버튼 하나(E · RT)로 그 틈을 칠 부대를 보낸다.
## 어려움에서는 알려 주지 않는다(스스로 찾는다).
const CHANCE_LIFE := 7.0
const CHANCE_CD := 11.0
## 새 조작 귀띔: 꼭 필요한 순간에 한 번씩. 해 보면 다시는 나오지 않는다(Game.learned)
const LESSON_SEC := 9.0
var lesson := {}               # {id, keys: [조작 이름…], text, t}
var nudge := {}                # 부대가 놀고 있다는 쪽지(배움 쪽지와 같은 꼴). 명령하면 사라진다
var _nudge_cd := 6.0
var _lesson_cd := 5.0
var _lesson_said := {}         # 이번 싸움에서 말해 준 횟수(한 싸움에 한 번, 금방 사라지는 틈만 두 번)
var chance := {}               # {u(보낼 우리 부대), v(칠 적 부대), title, act, t}
var chance_cd := 9.0
var _chance_arrow: Node3D = null
var advisor := ""


func setup(b) -> void:
	battle = b
	crowd = b.crowd
	army = Army.new()
	army.setup(crowd, b)
	add_child(army)
	gift = Gift.new()
	gift.setup(b, self)
	grand = Grand.new()
	grand.setup(self)
	add_child(grand)
	wits = Wits.new()
	wits.setup(self)
	add_child(wits)
	if b.story == null and String(b.cfg.get("them_id", "")) == "xiangyu":
		king = King.new(self)
	army.unit_broken.connect(_on_broken)
	army.unit_opened.connect(_on_opened)
	army.tide_full.connect(_on_tide_full)
	var ln := String(b.cfg.get("them_leader", ""))
	temper = b.LEADER_STYLE.get(ln, ["fierce", "spear", "guard"][absi(ln.hash()) % 3])
	if not TEMPER_SAY.has(temper):
		temper = "guard"
	# 군사(작전 회의에서 한마디 하는 사람): 함께 나온 이 가운데 지략이 가장 높은 책사
	var top := -1.0
	for id in b.cfg.get("allies", []):
		var v := Companion.brain_of(String(id)) + (100.0 if not Array(Companion.info(String(id)).get("book", [])).is_empty() else 0.0)
		if v > top:
			top = v
			advisor = String(id)


func add_view() -> void:
	view = View.new()
	view.setup(self)
	battle.add_child(view)


# ---------- 군대 세우기 ----------
func spawn() -> void:
	var cfg: Dictionary = battle.cfg
	# 지도에서 셈한 힘의 비(적 ÷ 우리: 병력·훈련·장수·성벽). 1이면 맞수
	var ratio := clampf(float(cfg.get("ratio", 1.0)), 0.1, 4.0)
	var lv := clampi(int(Game.settings.difficulty), 0, 2)
	# 군사는 아직 버티는데 영웅이 두 번 쓰러졌다고 판이 뚝 끝나면 억울하다: 쓰러질 때마다 전세가 크게 기울고, 세 번째에 진다
	# (열전은 싸움마다 따로 맞춰 둔 수라 그대로). 우리가 훨씬 많으면 호위병도 넉넉하다
	rescues = ([3, 2, 1] if battle.story == null else [2, 1, 1])[lv] + (1 if ratio < 0.75 else 0)
	var m_us := 48.0 + float(cfg.get("us_train", 50.0)) * 0.4
	var m_em: float = 58.0 + float(cfg.get("them_train", 50.0)) * 0.4 + [-6.0, 0.0, 6.0][lv]
	if cfg.get("sung", false):
		m_em -= 13.0            # 밤마다 고향 노래를 들었다
	# 지도에서 이리저리 뛰게 한 군대(패왕의 지침): 수와 힘은 ratio에 이미 들어 있고, 여기서는 사기와 걸음에 드러난다
	weary = clampf(1.0 - float(cfg.get("foe_vigor", 1.0)), 0.0, 0.5) if battle.story == null else 0.0
	m_em -= weary * WEARY_FEAR
	army.haste[1] = float(army.haste[1]) * (1.0 - weary * WEARY_PACE)
	if battle.any_perk("awe"):
		m_em -= 6.0             # 흰 호랑이 가죽
	if battle.any_perk("cheer"):
		m_us += 7.0             # 직실의 흰 비단
	plot_left = 2 if battle.any_perk("plot") else 1
	var keep: bool = Battlefield.layout == "siege" and (not Battlefield.Bulwark.on or Battlefield.Bulwark.held == 1)
	# 우리: 좌군·중군·우군·쇠뇌대·기병대(병력이 넉넉하면 예비대도)
	for d in [["좌군", Army.INF, 50], ["중군", Army.INF, 50], ["우군", Army.INF, 50], ["쇠뇌대", Army.BOW, 45], ["기병대", Army.CAV, 30]]:
		army.add_unit(0, d[1], d[0], Vector2.ZERO, PI, d[2], m_us, 1.0 + 0.1 * (2 - lv), 26.0)
	if ratio < 0.6:
		army.add_unit(0, Army.INF, "예비대", Vector2.ZERO, PI, 50, m_us, 1.0, 26.0)
	# 적의 수 k: 맞수면 1쯤. 힘이 크게 기울어도 완만하게 — 유리한 싸움도 싸움이고, 불리한 싸움도 부리기에 달렸다
	var k: float = 1.02 * clampf(pow(ratio, 0.35), 0.6, 1.34) * [0.85, 1.06, 1.15][lv] * (1.0 + 0.08 * Array(cfg.get("allies", [])).size()) / 1.16
	var hp: float = float(Game.arg_value("--foe-hp", "1.64")) * clampf(pow(ratio, 0.2), 0.8, 1.18) * [0.88, 1.04, 1.1][lv]
	crowd.ram_gap = float(Game.arg_value("--ram-gap", str(RAM_GAP)))
	crowd.ram_top = float(Game.arg_value("--ram-top", str(RAM_TOP)))
	crowd.trot = float(Game.arg_value("--trot", str(TROT)))
	army.vigor = [float(Game.arg_value("--our-pow", "1.3")), float(Game.arg_value("--foe-pow", str(FOE_POW[lv] if battle.story == null else STORY_POW)))]
	crowd.champ_k = float(Game.arg_value("--champ", str(CHAMP_K)))
	crowd.lone_fear = float(Game.arg_value("--lone-fear", str(LONE_FEAR)))
	crowd.lone_edge = float(Game.arg_value("--lone-edge", str(LONE_EDGE)))
	crowd.awe = float(Game.arg_value("--awe", str(AWE)))
	# 적은 세 번에 나누어 온다: 선봉 → 본대 → 친위대. 힘이 약한 적은 뒤가 없다
	var n_inf := clampi(int(round((2.4 if keep else 3.2) * k)), 2, 5)
	var n_bow := 1 + (1 if k > 1.3 or keep else 0)
	var n_cav := (1 if k > 0.6 else 0) + (1 if k > 1.3 and temper != "guard" else 0)
	for i in n_inf:
		army.add_unit(1, Army.INF, ["선봉", "왼쪽 선봉", "오른쪽 선봉", "왼쪽 뒷줄", "오른쪽 뒷줄"][i], Vector2(0, -34), 0.0, 60, m_em, hp, 34.0)
	for i in n_bow:
		army.add_unit(1, Army.BOW, "쇠뇌대" if n_bow == 1 else ["왼쪽 쇠뇌대", "오른쪽 쇠뇌대"][i], Vector2(0, -44), 0.0, 45 if n_bow == 1 else 32, m_em, hp, 26.0)
	if Battlefield.Bulwark.on and Battlefield.Bulwark.held == 1:
		for nm in ["왼쪽 벽 지기", "오른쪽 벽 지기"]:
			army.add_unit(1, Army.INF, nm, Vector2(0, -44), 0.0, 24, m_em, hp, 30.0)
	for i in n_cav:
		army.add_unit(1, Army.CAV, "기병대" if n_cav == 1 else ["왼쪽 기병대", "오른쪽 기병대"][i], Vector2(0, -40), 0.0, 30, m_em, hp * 1.05, 40.0)
	waves = []
	# 들판이 아니면 길목이 좁아 적이 한꺼번에 덮치지 못하므로, 뒤의 물결이 조금 일찍 온다
	var every: float = [58.0, float(Game.arg_value("--every", "41")), 37.0][lv] * (1.0 if Battlefield.layout in ["", "field"] or battle.story != null else 0.85)
	var side := ""
	if temper == "spear" and Battlefield.layout in ["", "field", "defend"]:
		side = "왼쪽" if randf() < 0.5 else "오른쪽"
	var main := []
	# 옆에서 나타나는 본대는 그것만으로 매섭다: 보병이 한 부대 적다
	for i in clampi(int(round((2.2 if keep else 2.6) * k)) - (1 if side != "" else 0) - (1 if keep and Battlefield.Bulwark.on else 0), 1, 4):
		main.append([Army.INF, ["본대", "왼쪽 본대", "오른쪽 본대", "본대 뒷줄"][i], 60, m_em + 3.0, hp, 36.0])
	# 신중한 장수가 지키는 성: 성벽 아래의 쇠뇌 두 부대를 믿고, 뒤이어 나오는 것은 보병뿐이고 후군도 없다(더하면 지휘를 잘해도 진다)
	var walled: bool = keep and temper == "guard"
	if k >= 0.9 and temper != "guard":
		main.append([Army.CAV, "별동 기병", 30, m_em + 3.0, hp * 1.05, 40.0])
	if temper == "guard" and k >= 0.9 and not walled:
		main.append([Army.BOW, "본대 쇠뇌", 45, m_em, hp, 26.0])
	waves.append({"name": "본대", "t": every, "units": main, "side": side, "warned": false})
	if k >= 0.75:
		var last := [[Army.INF, "친위대", 60, m_em + 14.0, hp * 1.25, 60.0]]
		for i in (clampi(int(round(1.7 * k)) - 1, 0, 2) if not walled else 0):
			last.append([Army.INF, ["후군", "후군 뒷줄"][i], 60, m_em + 3.0, hp, 34.0])
		waves.append({"name": "친위대", "t": every, "units": last, "side": "", "warned": false})
	# 두 길로 온 싸움(raids.gd의 함께 치기): 맨 뒤의 물결이 다른 길로 온 군사다
	if cfg.has("with"):
		waves[-1].merge({"head": "다른 길에서 먼지가 인다", "note": "%s %s명이 닿는다" % [cfg.with.name, cfg.with.troops]})
	foe_form = {"fierce": "wedge", "guard": "circle", "spear": "geese"}[temper]
	army.formation[1] = foe_form
	han0 = 0
	foe0 = men_to_come()
	for u in army.units:
		if u.team == 0:
			han0 += u.men0
		else:
			foe0 += u.men0
	army.weight[1] = float(foe0)
	if battle.story != null:
		battle.story.muster(self)
	mind = Mind.new()
	mind.setup(army, battle, temper, lv)
	if Battlefield.hill != Vector2.INF:
		army.hill = Battlefield.hill
	_place_foes()
	set_form(best_form(), true)
	plot = best_plot()
	if Battlefield.Bulwark.on:
		siege = Siege.new()
		battle.add_child(siege)
		siege.setup(self)
		siege.arrange()


func best_form() -> String:
	for f in FORM_ORDER:
		if FORMS[f].beats == foe_form:
			return f
	return "wedge"


## 비책이 얼마나 잘 먹히나: 적장의 성격 × 날씨
func fit(p: String) -> float:
	return float(PLOTS[p][temper]) * (battle.weather.plot(p) if battle.weather != null else 1.0)


## 이 싸움에서 고를 수 있는 비책(성을 지킬 때 거짓으로 물러날 곳은 없다)
func plot_list() -> Array:
	return PLOT_ORDER if not (Battlefield.Bulwark.on and Battlefield.Bulwark.held == 0) else PLOT_ORDER.filter(func(p): return p != "feint")


func best_plot() -> String:
	var best := ""
	for id in plot_list():
		if id in plots_done:
			continue
		if best == "" or fit(id) > fit(best):
			best = id
	return best if best != "" else plot_list()[0]


func _place_foes() -> void:
	var z := -34.0
	match Battlefield.layout:
		"siege":
			z = -44.0
		"defend":
			z = -40.0
	if Battlefield.trap_on():
		z = minf(z, -48.0)          # 강(갈대밭) 건너에 선다
	var post: Array = battle.story.posts() if battle.story != null else []      # 요충지를 지키는 부대는 제자리에
	var inf: Array = army.units.filter(func(u): return u.team == 1 and u.kind == Army.INF and not u in post)
	var bow: Array = army.units.filter(func(u): return u.team == 1 and u.kind == Army.BOW and not u in post)
	var cav: Array = army.units.filter(func(u): return u.team == 1 and u.kind == Army.CAV)
	if Battlefield.layout == "ambush":
		# 길을 가던 긴 줄: 채비하지 못했다
		var line := inf + bow + cav
		for i in line.size():
			var u = line[i]
			army.place(u, Vector2(-14.0 + (i % 2) * 24.0 + randf_range(-3, 3), -20.0 - i * 9.0), PI * 0.5 if i % 2 == 0 else -PI * 0.5)
		return
	var spots := _form_spots(foe_form, inf.size(), bow.size(), cav.size())
	for i in inf.size():
		army.place(inf[i], Vector2(-spots.inf[i].x, z - spots.inf[i].y), 0.0)
	for i in bow.size():
		army.place(bow[i], Vector2(-spots.bow[i].x, z - spots.bow[i].y), 0.0)
	for i in cav.size():
		army.place(cav[i], Vector2(-spots.cav[i].x, z - spots.cav[i].y), 0.0)
	_off_guard(inf, bow, cav)
	if battle.story != null:
		battle.story.arrange(inf, bow, cav, z)


## 이름난 싸움의 첫 모습: backs = 적이 다른 곳을 보고 있다(그 초 동안 등을 보인다) · half = 앞줄이 강을 반쯤 건너는 중
func _off_guard(inf: Array, bow: Array, cav: Array) -> void:
	var t := float(battle.cfg.get("backs", 0.0))
	if t > 0.0:
		for u in inf + bow + cav:
			army.place(u, u.pos + Vector2(0, 7.0), PI)
			u.frozen = t
	if battle.cfg.get("half", false) and Battlefield.bed_on:
		for i in inf.size():
			if i < 3:
				var x: float = [0.0, -19.0, 19.0][i]
				army.place(inf[i], Vector2(x, Battlefield.bed_z(x) + 0.5), 0.0)
				inf[i].frozen = 3.0
				for s in inf[i].squads:
					crowd.sq_open[s] = 11.0          # 물속에서는 줄을 세우지 못한다


## 진형마다 부대가 설 자리(앞 = +y, 가운데 (0,0)). 돌려줌 {inf, bow, cav: [Vector2…]}
func _form_spots(f: String, ni: int, nb: int, nc: int) -> Dictionary:
	var inf := []
	var bow := []
	var cav := []
	for i in ni:
		var side := 0.0 if i == 0 else (1.0 if i % 2 == 0 else -1.0)
		var step := float((i + 1) / 2)
		match f:
			"wedge":
				inf.append(Vector2(side * step * 15.0, 5.0 - step * 6.5))
			"geese":
				inf.append(Vector2(side * step * 19.0, -3.0 + step * 5.0))
			"circle":
				inf.append(Vector2(side * step * 15.5, 4.0 - step * 3.0))
			_:
				inf.append(Vector2(side * step * 18.0, 0.0))
	for i in nb:
		bow.append(Vector2((i - (nb - 1) * 0.5) * 24.0, {"wedge": -10.0, "geese": -11.0, "circle": -9.0}.get(f, -9.0)))
	for i in nc:
		var sx := -1.0 if i % 2 == 1 else 1.0
		cav.append(Vector2(sx * (ni * 7.5 + 13.0 if f != "circle" else 24.0), {"wedge": -3.0, "geese": -6.0, "circle": -12.0}.get(f, -5.0)))
	return {"inf": inf, "bow": bow, "cav": cav}


## 영웅이 p에 서면 제 병사들의 줄 속에 묻히는가: 보병의 줄이면 그 앞을, 쇠뇌의 줄이면 그 뒤를, 아니면 p를 그대로 돌려준다
## (기러기진은 가운데가 뒤로 물러서 있고, 강이 가로지르는 땅에서는 모두가 강둑 쪽으로 나가 선다)
func front_spot(p: Vector2) -> Vector2:
	var inf := _rows(Army.INF, p.x)
	if p.y > inf.x - 1.5 and p.y < inf.y + 1.5:
		p.y = inf.x - 3.4
	var bow := _rows(Army.BOW, p.x)
	if p.y > bow.x - 1.2 and p.y < bow.y + 1.2:
		p.y = bow.y + 2.0
	return p


## x 둘레에 선 우리 부대의 앞줄과 뒷줄(자리를 옮기는 중이어도 설 자리로 셈, 아무도 없으면 뒤집힌 수)
func _rows(kind: int, x: float) -> Vector2:
	var at := Vector2(1e9, -1e9)
	for u in army.units:
		if u.team != 0 or u.kind != kind:
			continue
		for s in u.squads:
			for i in army._men_of(s):
				var q: Vector2 = crowd.sq_anchor[s] + Crowd._rot(crowd.slot[i], crowd.sq_face[s])
				if absf(q.x - x) < 4.5:
					at = Vector2(minf(at.x, q.y), maxf(at.y, q.y))
	return at


## 영웅의 바로 등 뒤에 선 우리 부대장은 분대와 분대 사이로 비켜 선다(뒤에서 보는 카메라를 가리지 않게)
func clear_view(p: Vector2) -> void:
	for u in army.units:
		if u.team != 0 or u.captain < 0 or u.broken:
			continue
		var c: int = u.captain
		var s: int = crowd.squad[c]
		var q: Vector2 = crowd.sq_anchor[s] + Crowd._rot(crowd.slot[c], crowd.sq_face[s])
		if absf(q.x - p.x) < 2.0 and q.y > p.y and q.y < p.y + 9.0:
			crowd.slot[c] = Vector2(3.8, crowd.slot[c].y)
			if battle.phase != "council":
				crowd.pos[c] = crowd.sq_anchor[s] + Crowd._rot(crowd.slot[c], crowd.sq_face[s])


## 우리 진형을 고른다(작전 회의에서는 병사들이 바로 자리를 옮긴다)
func set_form(f: String, snap: bool = false) -> void:
	form = f
	army.formation[0] = f
	var ours: Array = army.units.filter(func(u): return u.team == 0)
	var from := {}
	if not snap:
		for u in ours:
			for s in u.squads:
				for i in army._men_of(s):
					from[i] = crowd.pos[i]
	var inf: Array = ours.filter(func(u): return u.kind == Army.INF)
	# 첫 자리(가운데)는 중군
	inf.sort_custom(func(a, b): return _rank_of(a) < _rank_of(b))
	var bow: Array = ours.filter(func(u): return u.kind == Army.BOW)
	var cav: Array = ours.filter(func(u): return u.kind == Army.CAV)
	var sp := _form_spots(f, inf.size(), bow.size(), cav.size())
	var o := Vector2(0, 1.0 if not Battlefield.bed_on else -5.0)      # 강이 가로지르면 강둑 가까이에 선다
	for i in inf.size():
		army.place(inf[i], o + Vector2(sp.inf[i].x, -sp.inf[i].y), PI)
	for i in bow.size():
		army.place(bow[i], o + Vector2(sp.bow[i].x, minf(-sp.bow[i].y, 11.0)), PI)
	# 기병은 두 줄이라 뒤로 7.5미터를 더 차지한다: 등 뒤가 강이면 뒤로 물리는 대신 옆으로 넓게 세운다(말이 물에 서지 않게)
	var river: bool = not Battlefield.bed_on and not Battlefield.layout in Battlefield.DRY
	for i in cav.size():
		var c: Vector2 = sp.cav[i]
		if river and c.y < -3.5:
			c = Vector2(signf(c.x) * maxf(absf(c.x), 33.0), -3.5)
		army.place(cav[i], o + Vector2(c.x, minf(-c.y, 10.0)), PI)
	for u in ours:
		for s in u.squads:
			crowd.sq_round[s] = 1 if f == "circle" else 0
	if battle.story != null:
		battle.story.arrange_ours(ours)
	battle.line_up()
	if siege != null and siege.mine:
		siege.arrange_ours()          # 벽 위의 자리는 그대로: 진형은 싸우는 법에만 걸린다
	elif not snap:
		_arr = {"t": 0.0, "from": from}
	var w: String = FORMS[f].beats
	form_note = "이긴다" if w == foe_form else ("진다" if FORMS[foe_form].beats == f else "비긴다")


func _rank_of(u) -> int:
	return {"중군": 0, "좌군": 1, "우군": 2, "예비대": 3}.get(u.name, 4)


## 작전 회의 동안: 자리를 옮기는 병사들을 흘려 보낸다
func council_tick(delta: float) -> void:
	if _arr.is_empty():
		return
	_arr.t += delta / 0.55
	var k := smoothstep(0.0, 1.0, minf(1.0, float(_arr.t)))
	for i in _arr.from:
		var s: int = crowd.squad[i]
		var to: Vector2 = crowd.sq_anchor[s] + Crowd._rot(crowd.slot[i], crowd.sq_face[s])
		crowd.pos[i] = Vector2(_arr.from[i]).lerp(to, k)
		crowd.state[i] = Crowd.S_WALK if k < 0.98 else Crowd.S_IDLE
	if _arr.t >= 1.0:
		_arr = {}


## 회의를 마치고 싸움을 시작한다
func begin() -> void:
	council_tick(9.0)
	if battle.story != null and battle.story.grand_plan() != "":
		grand.pick(battle.story.grand_plan())
	grand.begin()
	for u in army.units:
		if u.team == 1:
			for s in u.squads:
				crowd.sq_round[s] = 1 if foe_form == "circle" else 0
	match form_note:
		"이긴다":
			army.add_tide(12.0)
			for u in army.alive_units(1):
				army.shock(u, 7.0, 12.0, "진형")
			battle.hud.pop("%s 적의 %s 눌렀다" % [World.i_ga(FORMS[form].name), World.eul(FORMS[foe_form].name)], true)
		"진다":
			army.add_tide(-12.0)
			for u in army.alive_units(0):
				army.shock(u, 5.0, 10.0, "진형")
			battle.hud.pop("적의 진형이 우리를 누른다", false)
	if battle.cfg.get("sung", false):
		army.add_tide(12.0)
		for u in army.alive_units(1):
			army.shock(u, 5.0, 14.0, "고향 노래")
		battle.hud.pop("적병들이 고향 노래에 고개를 떨군다", true)
	if weary >= WEARY_SEEN:
		army.add_tide(weary * 24.0)
		battle.hud.pop("적은 먼 길에 지쳤다 — 걸음이 무겁다", true)
	# 막사에서 말을 나눈 두 사람이 함께 나왔다(talks.gd)
	for a in battle.allies:
		var pal := String(battle.cfg.get("close", {}).get(a.cid, ""))
		if pal != "":
			battle.hud.pop("%s %s, 마음이 통한다 — 기운을 더 채우고 나섰다" % [World.wa(Companion.char_of(pal).name), Companion.char_of(a.cid).name], true)
			break
	if Battlefield.layout == "ambush":
		army.add_tide(16.0)
		for u in army.alive_units(1):
			army.shock(u, 10.0, 140.0, "매복")
	elif battle.cfg.get("defending", false):
		army.add_tide(minf(14.0, float(battle.cfg.get("wall", 0.0)) / 7.0))


# ---------- 싸우는 동안 ----------
func tick(delta: float) -> void:
	clock += delta
	army.tick(delta)
	if not army.over:
		mind.tick(delta)
		_wave_tick(delta)
		if battle.story != null:
			battle.story.tick(delta)
		_rally_tick()
	elif battle.story != null and battle.story.no_chase():
		battle.story.tick(delta)          # 이야기가 스스로 끝맺을 때까지
	if siege != null and not army.over:
		siege.tick(delta)
	grand.tick(delta)
	wits.tick(delta)
	if king != null:
		king.tick(delta)
	_plot_tick(delta)
	_fire_tick(delta)
	_lead_tick(delta)
	_chance_tick(delta)
	_lesson_tick(delta)
	if not plan_now.is_empty():
		plan_now.t += delta
		if plan_now.t > float(plan_now.life):
			plan_now = {}
	_check_end()


## 우리 부대 곁에서 적과 떨어져 있으면 숨을 골라 체력이 찬다(4분의 3까지)
func _breath_tick(delta: float) -> void:
	var h = battle.hero
	var ok: bool = h.state != "dead" and h.hp < h.max_hp * 0.75 and crowd.query(h.pos2(), 6.5, 1).is_empty()
	if ok:
		ok = false
		for u in army.alive_units(0):
			if u.pos.distance_to(h.pos2()) < 12.0:
				ok = true
				break
	breath = breath + delta if ok else 0.0
	if breath > 1.0:
		h.hp = minf(h.max_hp * 0.75, h.hp + h.max_hp * 0.035 * delta * (2.0 if battle.relic_perk("hero", "breath") else 1.0))
		tip("breath", "우리 부대 곁에서 숨을 고르면 체력이 찬다", false)


## 한신이 곁에 있는 부대는 기운을 낸다
var _lead_cd := 0.0

## 우리 부대에서 떨어져 적 한가운데 있으면 홀로 싸우는 것이 된다(gift.gd가 부른다)
func alone_tick(delta: float, h: Vector2) -> void:
	var near := false
	for u in army.alive_units(0):
		if u.men >= 10 and u.pos.distance_to(h) < 15.0:
			near = true
			break
	if near or crowd.query(h, 9.0, 1).size() < 6:
		alone = maxf(0.0, alone - delta * 1.2)
	else:
		alone = minf(1.0, alone + delta * 0.6)
		alone_sec += delta
		if alone > 0.9:
			tip("alone", "우리 부대와 떨어졌다 — 홀로 싸우면 크게 다치고, 적의 대열도 잘 무너지지 않는다")
	crowd.lone = alone


## 영웅이 맞는 아픔의 배율
func hurt_mult() -> float:
	return float(Game.arg_value("--hero-hurt", str(HERO_HURT))) * (1.0 + 0.7 * alone) * gift.hurt()


## 영웅의 기세가 차는 빠르기
func zeal() -> float:
	return (1.0 - 0.5 * alone) * gift.zeal()


## 지금 띄울 쪽지: 배움 쪽지가 먼저
func card() -> Dictionary:
	return lesson if not lesson.is_empty() else nudge


## 부대가 놀고 있으면 명령을 권한다: 오래 명령이 없거나, 대장 혼자 앞서 나갔을 때
func _nudge_tick(delta: float) -> void:
	_nudge_cd -= delta
	if not nudge.is_empty():
		nudge.t += delta
	if battle.phase != "hold" or army.over or battle.story != null or siege != null or grand.showing():
		nudge = {}
		return
	var us: Array = army.alive_units(0).filter(func(u): return not u.tied and not u.guest)
	var idle: int = us.filter(func(u): return army.waiting(u)).size()
	var h: Vector2 = battle.hero.pos2()
	var alone: bool = not us.is_empty() and us.all(func(u): return u.pos.distance_to(h) > 24.0 and u.order == Army.HOLD and u.idle_t > 5.0)
	var want: bool = alone or idle * 2 >= us.size() and idle > 0
	if not nudge.is_empty():
		if not want or nudge.t > LESSON_SEC:
			nudge = {}
			_nudge_cd = 14.0
		return
	if want and _nudge_cd <= 0.0 and lesson.is_empty():
		nudge = {"id": "nudge", "keys": ["cmd_follow"], "t": 0.0,
			"text": "대장 혼자 앞서 나왔다 — 부대를 데려오라" if alone else "부대가 명령을 기다린다 — 따르게 하라"}
		Game.sfx("ui_move", -2.0, 1.2)


func _lead_tick(delta: float) -> void:
	_nudge_tick(delta)
	_breath_tick(delta)
	gift.tick(delta)
	_lead_cd -= delta
	if _lead_cd > 0.0:
		return
	_lead_cd = 1.0
	if army.alive_units(0).any(func(u): return army.waiting(u) and not u.tied):
		tip("idle", "명령이 없으면 부대가 머뭇거린다 — 1 돌격 · 2 지켜라 · 3 따르라 · Tab 지휘")
	var h: Vector2 = battle.hero.pos2()
	for u in army.alive_units(0):
		if u.pos.distance_to(h) < 13.0:
			for s in u.squads:
				crowd.sq_morale[s] = minf(95.0, crowd.sq_morale[s] + 1.1)


## 틈이 보이는가: 붙들려 앞만 보는 적의 옆, 흐트러진 대열, 창이 지키지 않는 쇠뇌대
func _chance_tick(delta: float) -> void:
	if battle.story != null and battle.story.fleeing():
		if not chance.is_empty():
			_drop_chance()
		return
	if not chance.is_empty():
		chance.t += delta
		var cu = chance.u
		var cv = chance.v
		if chance.t > CHANCE_LIFE or cu.broken or cv.broken or cu.engaged > 0.4 or (cu.order == Army.ATTACK and cu.target == cv) or army.over:
			_drop_chance()
		return
	chance_cd -= delta
	if chance_cd > 0.0 or army.over or int(Game.settings.difficulty) >= 2 or battle.phase != "hold":
		return
	chance_cd = 0.7
	var best := {}
	var bs := 0.0
	for u in army.alive_units(0):
		if u.kind == Army.BOW or u.tied or u.men < 12 or u.engaged > 0.12 or u.frozen > 0.0 or u.order in [Army.ATTACK, Army.CHARGE] and u.order_t < 14.0:
			continue
		var cav: bool = u.kind == Army.CAV
		for v in army.alive_units(1):
			var d: float = u.pos.distance_to(v.pos)
			if v.men < 10 or d < 9.0 or d > (62.0 if cav else 30.0):
				continue
			if grand.bars(u.pos, v.pos):
				continue
			var q := 0.0
			var title := ""
			var act := "옆을 친다"
			if wits.forged.any(func(f): return f.u == v):
				# 책사의 꾀가 틈을 연다: 거짓 명령에 등을 보인 부대, 저희끼리 싸우는 부대, 말에 발이 묶인 부대
				q = 3.4
				title = "거짓 명령에 속은 적 %s 등을 보였다" % World.i_ga(v.name)
				act = "등을 친다"
			elif v.feud != null:
				q = 3.2
				title = "적 %s 저희끼리 싸우고 있다" % World.i_ga(v.name)
				act = "들이친다"
			elif v.frozen > 2.0 and v.kind != Army.CAV:
				q = 2.8
				title = "적 %s의 발이 묶였다" % v.name
			elif v.open > 2.0:
				q = 3.0
				title = "적 %s의 대열이 흐트러졌다" % v.name
				act = "들이친다"
			elif v.engaged > 0.28 and v.kind != Army.CAV and foe_form != "circle" and (cav or crowd.side_of(v.squads[0], (u.pos - v.pos).normalized()) > 0):
				q = 2.6 if cav else 2.0
				title = "적 %s의 옆이 비었다" % v.name
			elif cav and v.kind == Army.BOW and v.engaged < 0.1 and not army.alive_units(1).any(func(w): return w.kind == Army.INF and w.engaged < 0.2 and w.pos.distance_to(v.pos) < 17.0):
				q = 2.2
				title = "적 %s를 지키는 창이 없다" % v.name
				act = "덮친다"
			else:
				continue
			q -= d / 60.0
			if cav:
				q -= 0.45 * army._spears_on(u, v, u.pos, v.pos)
			if q > bs:
				bs = q
				best = {"u": u, "v": v, "title": title, "act": "%s 보내 %s" % [World.eul(u.name), act], "t": 0.0}
	if bs < 1.0:
		return
	chance = best
	stats["seen"] = int(stats.get("seen", 0)) + 1
	battle.hud.mark_unit(best.v)
	Game.sfx("ui_move", 0.0, 1.5)
	# 돌아 들어갈 길을 땅에 그려 보인다
	var a: Vector2 = best.u.pos
	var b: Vector2 = best.v.pos
	var across := Vector2(-(b - a).y, (b - a).x).normalized()
	var out: Vector2 = across * (1.0 if across.dot(a - b) + across.x * signf(a.x - b.x) >= 0.0 else -1.0)
	_chance_arrow = battle.fx.path_arrow([a, (a + b) * 0.5 + out * minf(12.0, a.distance_to(b) * 0.3), b], Color(Game.HAN, 0.85), 4.5, battle.ground_y, CHANCE_LIFE)


## 대열이 선 적의 앞만 두드리고 있는가: 4초마다 영웅의 칼이 어디에 닿았는지 본다. 옆과 뒤를 베어 보면 안 것으로 친다
var _wall_t := 0.0
var _wall_was := {}
var walled := false

func _wall_tick(delta: float) -> void:
	_wall_t += delta
	if _wall_t < 4.0:
		return
	_wall_t = 0.0
	var n := {}
	for k in ["w_front", "k_front", "w_side", "w_back", "w_open"]:
		n[k] = int(battle.hit_stats.get(k, 0)) - int(_wall_was.get(k, 0))
		_wall_was[k] = int(battle.hit_stats.get(k, 0))
	var soft: int = n.w_side + n.w_back + n.w_open
	walled = n.w_front >= 12 and soft * 3 < n.w_front and n.k_front * 5 < n.w_front
	if n.w_side + n.w_back >= 10 and int(_lesson_said.get("wall", 0)) > 0:
		Game.learned("wall")


func _lesson_tick(delta: float) -> void:
	_wall_tick(delta)
	if not lesson.is_empty():
		lesson.t += delta
		var done: bool = Game.knows(lesson.id) or (lesson.id == "chance" and chance.is_empty() and lesson.t > 3.0)
		if done or lesson.t > LESSON_SEC:
			lesson = {}
			_lesson_cd = 7.0
		return
	_lesson_cd -= delta
	if army.over or battle.phase != "hold":
		return
	# 에워싸여 맞는 사람에게는 기다리지 않고 알린다
	if battle.hero.can_burst() and _unsaid("burst", 2):
		_teach("burst", ["heavy"], "에워싸여 맞을 때 떨쳐 낸다 — 둘레의 적이 나동그라지고 잠깐 칼이 세진다")
		return
	# 거짓 전령에 속은 부대도 기다려 주지 않는다
	if not wits.tricked.is_empty() and _unsaid("trick", 2):
		_teach("trick", ["cmd_hold", "cmd_follow"], "적의 꾀에 걸린 부대가 있다 — 무엇이든 다시 명령하면 바로잡힌다")
		return
	if _lesson_cd > 0.0:
		return
	if Game.knows("burst") and battle.hero.hurt_ago < 0.5 and battle.hero.crowded >= 4 and _unsaid("parry"):
		_teach("parry", ["guard"], "칼이 닿기 직전에 막으면 받아친다 — 앞의 적이 나동그라진다")
		return
	if not chance.is_empty() and _unsaid("chance", 2):
		_teach("chance", ["chance"], "적의 빈틈이 보인다 — 누르면 알맞은 부대가 바로 그곳을 친다")
		return
	if walled and _unsaid("wall"):
		walled = false
		_teach("wall", [], "대열이 선 적의 앞은 벽이다 — 옆이나 뒤로 돌아가 베면 크게 무너진다")
		return
	for k in battle.allies.size():
		var a = battle.allies[k]
		if not a.can_skill():
			continue
		if a.wise:
			if Game.knows("wit") and _unsaid("wit_pick"):
				_teach("wit_pick", ["cmd_view"], "하늘에서 보면 %s의 다른 꾀를 고르고, 노릴 적 부대도 짚을 수 있다" % a.title)
				return
			if wits.ready(a) and _unsaid("wit"):
				_teach("wit", ["ally_%d" % (k + 1)], "%s의 꾀 「%s」 — 붉은 도장이 찍힌 적에게 쓴다. 도장은 싸움터를 따라 바뀐다" % [a.title, wits.title(a, String(wits.pick(a).id))])
				return
			if Game.knows("wit") and battle.hero.momentum >= 100.0 and wits.ready(a) and _unsaid("duo_wit"):
				_teach("duo_wit", ["ally_%d" % (k + 1), "ultimate"], "%s의 꾀에 필살기를 이으면 협공 — 꾀에 걸린 부대가 통째로 흔들린다" % a.title)
				return
			continue
		if battle.hero.momentum >= 100.0 and _unsaid("duo"):
			_teach("duo", ["ally_%d" % (k + 1), "ultimate"], "잇달아 누르면 협공 — %s" % Companion.duo_text(a.cid))
			return
		if _unsaid("ally"):
			_teach("ally", ["ally_%d" % (k + 1)], "%s의 필살기가 준비됐다" % a.title)
			return
	if battle.hero.riding() and _unsaid("ride"):
		_teach("ride", ["dodge"], "박차 — 말을 달리면 앞의 적이 밀려 쓰러진다. 창을 세운 줄은 옆으로 돌아간다")
	elif clock > 5.0 and _unsaid("view"):
		_teach("view", ["cmd_view"], "싸움을 멈추고 하늘에서 본다 — 부대를 고르고 적을 누르면 그리로 친다")
	elif grand.id in grand.ORDER and not grand.foe and grand.stage == grand.FILL and clock > 9.0 and _unsaid("grand"):
		_teach("grand", ["stratagem"], "대계 「%s」 — 먼저 적을 %s 꾀고, 몰렸을 때 한 번 더 눌러 %s" % ([grand.PLANS[grand.id].name] + (["강바닥으로", "둑을 튼다"] if grand.id == "flood" else ["갈대밭으로", "불을 놓는다"])))
	elif clock > 40.0 and not grand.takes_key() and plot_ready() and _unsaid("plot"):
		_teach("plot", ["stratagem"], "작전 회의에서 고른 비책 「%s」 — 적이 몰려들 때 한 번 쓴다" % PLOTS[plot].name)


func _unsaid(id: String, times := 1) -> bool:
	return Game.untaught(id) and int(_lesson_said.get(id, 0)) < times


func _teach(id: String, keys: Array, text: String) -> void:
	lesson = {"id": id, "keys": keys, "text": text, "t": 0.0}
	_lesson_said[id] = int(_lesson_said.get(id, 0)) + 1
	Game.told(id)
	Game.sfx("ui_move", -2.0, 1.2)


func _drop_chance() -> void:
	chance = {}
	chance_cd = CHANCE_CD
	if is_instance_valid(_chance_arrow):
		_chance_arrow.queue_free()
	_chance_arrow = null


## 틈을 친다: 짚어 둔 부대를 곧바로 보낸다
func take_chance() -> bool:
	if battle.duel != null and battle.duel.on or chance.is_empty() or army.over:
		return false
	var u = chance.u
	var v = chance.v
	army.order(u, Army.ATTACK, Vector2.INF, v, "player")
	stats["orders"] += 1
	stats["taken"] = int(stats.get("taken", 0)) + 1
	Game.learned("chance")
	battle.say(battle.hero_id, "b_flank", 3)
	battle.hud.pop("틈을 친다", true)
	Game.sfx("gallop" if u.kind == Army.CAV else "drum", -2.0)
	_drop_chance()
	return true


## 아직 오지 않은 적의 수
func men_to_come() -> int:
	var n := 0
	for v in waves:
		for q in v.units:
			n += int(q[2])
	return n


## 적의 뒷물결: 먼지가 일고(9초 전) 몰려온다. 앞의 군대가 거의 무너졌으면 서둘러 온다
var _met := false              # 마지막으로 온 물결이 맞붙었는가
var _fresh := 0                # 그 물결의 첫 부대 번호
var _came := 0.0               # 그 물결이 온 때

func _wave_tick(delta: float) -> void:
	if waves.is_empty() or grand.showing() or siege != null and not siege.mine and siege.opened == "":
		return
	var v: Dictionary = waves[0]
	# 뒷물결은 앞 물결이 맞붙은 때부터 센다: 신중한 장수가 느릿느릿 다가와도 두 물결이 한꺼번에 덮치지 않는다
	if not _met:
		_met = army.units.any(func(u): return u.team == 1 and u.id >= _fresh and (u.engaged > 0.08 or u.broken))
	v.t -= delta * (1.0 if _met or clock - _came < 12.0 else 0.2)
	if v.t > 9.5 and army.alive_units(1).size() <= 1:
		v.t = 9.5
	if v.t < 9.0 and not v.warned:
		v.warned = true
		var from := _wave_spot(v, 0)
		var where: String = "북쪽" if v.side == "" else String(v.side)
		if Battlefield.layout == "siege":
			where = "성문" if siege == null else ("성안" if not siege.mine else "남쪽")
		where = String(v.get("where", where))
		battle.hud.banner(v.get("head", "%s에 먼지가 인다" % where if where != "성문" else "성문이 열린다"), v.get("note", "적의 %s 온다" % World.i_ga(v.name)), false, 2.6)
		battle.foe_say("m_assault")
		Game.sfx("drum", -2.0, 0.75)
		var to: Vector2 = v.get("to", Vector2(0, -12) if siege == null else (Vector2(0, -92) if not siege.mine else Vector2(0, -60)))
		battle.fx.path_arrow([from, from.lerp(to, 0.55)], Color(0.72, 0.14, 0.1), 7.0, battle.ground_y, 9.0)
	if v.t > 0.0:
		return
	waves.pop_front()
	_wave_no += 1
	_met = false
	_came = clock
	_fresh = army.units.size()
	var n: int = v.units.size()
	for i in n:
		var q: Array = v.units[i]
		var at := _wave_spot(v, i)
		var aim: Vector2 = v.get("to", Vector2(0, -8) if siege == null else (Vector2(0, -70) if not siege.mine else Vector2(0, -84)))
		var u = army.join_unit(1, q[0], q[1], at, Crowd.yaw_of(aim - at), q[2], q[3], q[4], q[5])
		if u == null:
			continue
		for s in u.squads:
			crowd.sq_round[s] = 1 if foe_form == "circle" else 0
		if i % 2 == 0:
			battle.fx.dust(battle.gpos(u.pos, 0.0), 7.0, 26, 2.4)
		if siege != null:
			army.order(u, Army.MOVE, at.lerp(aim, 0.25 if siege.mine else 0.05), null, "mind")          # 성안의 군사는 문길을 틀어막지 않고 마당에 줄을 세워 맞선다
			continue
		# 다가와서 줄을 맞춘 뒤 적장의 뜻대로 움직인다
		army.order(u, Army.MOVE, Army.clamp_field(at.lerp(Vector2(at.x * 0.7, -30.0 if not Battlefield.trap_on() else -38.0), 0.75) if not v.has("to") else at.lerp(aim, 0.4)), null, "mind")
	battle._rebuild_flags()
	army.add_tide(-5.0)


## 적의 한 물결을 다 깨뜨리면 흩어졌던 병사들이 깃발 아래로 돌아온다(뒤에 올 물결이 남아 있을 때만).
## 한 물결 한 물결을 빨리 깨뜨릴수록 숨을 고를 겨를이 생긴다
const RALLY := [0.5, 0.36, 0.25]
const HOME_RALLY := 1.45          # 지키는 싸움: 등 뒤가 우리 성이라 더 많이 돌아오고, 성에서도 사람이 나온다
var _wave_no := 1
var _rallied := 0
var _returned := 0
func _rally_tick() -> void:
	if battle.story != null or siege != null and (siege.mine or siege.opened == "") or waves.is_empty() or _rallied >= _wave_no or clock < 12.0 or battle.phase != "hold" or grand.showing():
		return
	for u in army.units:
		if u.team == 1 and u.kind != Army.CAV and not u.broken and not (siege != null and u in siege.guards):
			return
	_rallied = _wave_no
	var lost := -_returned
	for u in army.units:
		if u.team == 0:
			lost += u.men0 - (0 if u.broken else u.men)
	var home: bool = battle.cfg.get("defending", false)
	var left := int(lost * RALLY[int(Game.settings.difficulty)] * (HOME_RALLY if home else 1.0))
	var n := 0
	var ours: Array = army.alive_units(0).filter(func(u): return u.kind != Army.CAV)
	if not ours.any(func(u): return u.kind == Army.INF) and left >= 15:
		var nu = army.join_unit(0, Army.INF, "돌아온 보병", Vector2(0, 12.0), PI, left, 66.0)
		if nu != null:
			army.order(nu, Army.MOVE, Vector2(0, -2.0), null, "mind")          # 쇠뇌 앞에 나가 선다
			n = nu.men
			left = 0
	while left >= 5 and not ours.is_empty():
		ours.sort_custom(func(a, b): return float(a.men) / a.men0 < float(b.men) / b.men0)
		var u = ours.pop_front()
		var want: int = mini(left, u.men0 - u.men)
		if want < 5:
			continue
		var got: int = army.regroup(u, mini(want, 28 if home else 20))
		n += got
		left -= maxi(got, 5)
	if n <= 0:
		return
	_returned += n
	for u in army.alive_units(0):
		army.cheer(u, 10.0)
	battle._rebuild_flags()
	battle.hud.banner("%s 물결을 깨뜨렸다" % ["첫", "둘째", "셋째"][mini(_wave_no - 1, 2)], ("성문이 열리고 %d명이 깃발 아래로 모인다" if home else "흩어졌던 병사 %d명이 깃발 아래로 돌아온다") % n, true, 2.8)
	Game.sfx("drum", -1.0, 1.1)
	Game.sfx("roar", -5.0, 1.05)
	log_rally.append([clock, n])


var log_rally := []


## 뒷물결이 들어서는 자리
func _wave_spot(v: Dictionary, i: int) -> Vector2:
	if siege != null:
		return siege.wave_spot(i)
	var step := float((i + 1) / 2) * (1.0 if i % 2 == 0 else -1.0)
	if v.has("spots"):
		return v.spots[mini(i, v.spots.size() - 1)]
	if String(v.side) != "":
		var sx := -1.0 if v.side == "왼쪽" else 1.0
		return Vector2(sx * (56.0 - absf(step) * 3.0), -36.0 + step * 15.0)
	match Battlefield.layout:
		"siege":
			return Vector2(step * 15.0, (-70.0 if Battlefield.moat else -78.0) - absf(step) * (1.0 if Battlefield.moat else 4.0))
		"ambush":
			return Vector2(-14.0 + (i % 2) * 24.0, -72.0 - i * 6.0)
	return Vector2(step * 17.0, -82.0 - absf(step) * 3.0)


func _check_end() -> void:
	if army.over or grand.showing():
		return
	var st = battle.story
	if st != null and st.locked() and (st.alone_ok() or not army.alive_units(0).is_empty()):
		return                  # 열전: 아직 끝낼 때가 아니다(적이 또 온다)
	if army.alive_units(1).is_empty() and waves.is_empty():
		army.over = true
		_on_tide_full(true)
	elif army.alive_units(0).is_empty():
		army.over = true
		_on_tide_full(false)


func _on_tide_full(win: bool) -> void:
	if win:
		waves = []
		battle._campaign_rout()
	else:
		for u in army.alive_units(0):
			for s in u.squads:
				crowd.sq_morale[s] = -1.0
		battle._set_phase("defeat")


func _on_broken(u) -> void:
	if battle.story != null and battle.story.mute() or grand.showing():
		return
	if u.team == 1 and battle.story != null and battle.story.mute_foe():
		return
	if u.team == 1:
		battle.hud.broke("적", u.name, true)
		battle.say(battle.hero_id, "o_break", 2, 0.3)
		Game.sfx("roar", -2.0)
		Game.sfx("gong", -8.0, 1.2)
		Game.add_shake(0.4)
		battle.hero.momentum = minf(100.0, battle.hero.momentum + 9.0)
	else:
		battle.hud.broke("우리", u.name, false)
		battle.say(battle.hero_id, "o_lost", 2, 0.3)
		Game.sfx("drum", 0.0, 0.6)
	battle.battle_unit_broken(u)


func _on_opened(u) -> void:
	if u.team == 1 and u.men > 12 and not (battle.story != null and battle.story.fleeing()):
		tip("open", "%s의 대열이 흐트러졌다 — 지금 치면 크게 무너진다" % u.name)


## 처음 겪는 것에만 한 번씩 알려 주는 말
func tip(id: String, text: String, red: bool = true) -> void:
	if tips.has(id):
		return
	tips[id] = true
	battle.hud.note(text, red)


# ---------- 명령 ----------
func command(name: String) -> void:
	stats.orders += 1
	match name:
		"charge":
			army.order_all(0, Army.CHARGE)
			for u in army.alive_units(0):
				army.cheer(u, 3.0)
		"hold":
			army.order_all(0, Army.HOLD)
		"follow":
			army.order_all(0, Army.FOLLOW)
	if siege != null:
		siege.on_command(name)


# ---------- 적의 작전 ----------
func warn(p: Dictionary) -> void:
	stats.plans += 1
	var say: Array = PLAN_SAY[p.id]
	var title: String = say[0] % p.side if String(say[0]).contains("%s") else say[0]
	plan_now = {"id": p.id, "title": "적의 %s" % title if p.id == "flank" else "적이 " + title, "tip": say[1], "t": 0.0, "warn": Mind.WARN, "life": Mind.WARN + 9.0}
	battle.foe_say("m_" + String(p.id))
	battle.say(battle.hero_id, "c_" + String(p.id), 2, 1.9)
	Game.sfx("drum", -3.0, 0.8)
	if is_instance_valid(plan_mark):
		plan_mark.queue_free()
	var pts := []
	for q in p.path:
		if pts.is_empty() or pts[-1].distance_to(q) > 2.0:
			pts.append(q)
	if pts.size() >= 2:
		plan_mark = battle.fx.path_arrow(pts, Color(0.72, 0.14, 0.1), 5.0, battle.ground_y, Mind.WARN + 5.0)


## 적의 꾀나 책사가 알아챈 것을 작전 띠에 띄운다. face = 띠에 보일 얼굴
func show_plan(title: String, tip: String, life: float, face: String) -> void:
	drop_plan()
	plan_now = {"id": "wit", "title": title, "tip": tip, "t": 0.0, "warn": 0.0, "life": life, "face": face}


func drop_plan() -> void:
	plan_now = {}
	if is_instance_valid(plan_mark):
		plan_mark.queue_free()


const FOILED := {"flank": "기병이 옆을 찌르지 못했다", "hill": "언덕을 내주지 않았다", "hunt": "장수를 잡지 못했다",
	"assault": "총공격을 버텨 냈다", "feint": "거짓 후퇴에 속지 않았다"}

## 적의 작전이 끝났다. 통하지 않았으면 막아 낸 것으로 적고 알려 준다.
func plan_over(p: Dictionary, worked: bool) -> void:
	if worked:
		return
	stats.countered += 1
	battle.hud.note("적의 작전을 막았다 — %s" % FOILED[p.id], true)


func sprung(_p: Dictionary, v) -> void:
	battle.hud.banner("덫이었다", "%s 갇혔다 — 도와라" % World.i_ga("우리 " + v.name), false, 2.0)
	battle.foe_say("m_sprung")
	Game.sfx("officer_shout", -4.0)


# ---------- 한신과 동료가 부대에 미치는 힘 ----------
## 한 번 휘두른 칼이 부대의 대열을 흔드는 정도 [앞, 옆, 뒤]
const SHAKE_LIGHT := [0.6, 2.2, 3.4]
const SHAKE_HEAVY := [5.0, 9.0, 13.0]
var _side_cd := 0.0

## 한신이 휘두른 칼에 닿은 분대들 {분대: [맞은 쪽, 몇 명]}. 앞은 막히고, 옆과 뒤는 대열이 흔들린다. 필살기는 대열을 통째로 흩는다.
func hero_swing(swept: Dictionary, heavy: bool, name: String) -> void:
	for s in swept:
		var side: int = swept[s][0]
		var few := minf(1.0, 0.4 + 0.2 * float(swept[s][1]))
		var id: int = crowd.sq_unit[s]
		var u = army.units[id] if id >= 0 and id < army.units.size() else null
		if name == "ult":
			# 멀쩡한 대열의 앞은 대기술로도 다 흩지 못한다. 흔들린 대열이나 옆·뒤라면 통째로 흩어진다
			crowd.shake_ranks(s, (72.0 if side == 0 else 110.0) * float(battle.hero.info.shake))
			continue
		var closed: bool = crowd.sq_open[s] <= 0.0
		crowd.shake_ranks(s, (SHAKE_HEAVY if heavy else SHAKE_LIGHT)[side] * few * float(battle.hero.info.shake))
		if u == null or u.team != 1 or not closed:
			continue
		if side > 0:
			tip("side", "옆과 뒤가 약하다 — 거듭 치면 대열이 무너진다")
		elif not heavy:
			tip("front", "대열의 앞은 벽이다 — 우리 부대가 붙잡은 사이 옆으로 돌아라", false)


func has_bows() -> bool:
	for u in army.units:
		if u.team == 0 and u.kind == Army.BOW and not u.broken:
			return true
	return false


## 한신을 노려 쏠 만한 적 쇠뇌대가 살아 있나
func foe_bows_near() -> bool:
	for u in army.units:
		if u.team == 1 and u.kind == Army.BOW and not u.broken and u.engaged < 0.3 and u.pos.distance_to(battle.hero.pos2()) < 48.0:
			return true
	return false


## 동료의 돌격: 가장 가까운 우리 부대 둘이 그 동료를 따라 힘껏 친다
func ally_charge(at: Vector2) -> void:
	var ours: Array = army.alive_units(0).filter(func(u): return u.kind != Army.BOW)
	ours.sort_custom(func(a, b): return a.pos.distance_squared_to(at) < b.pos.distance_squared_to(at))
	for k in mini(2, ours.size()):
		var u = ours[k]
		u.pow = 1.4
		u.pow_t = 9.0
		army.cheer(u, 10.0)
		if battle.story != null and battle.story.fleeing():
			continue                # 달아나는 중에는 돌아서지 않고 힘만 낸다
		var t = army.nearest_foe(u)
		if t != null:
			army.order(u, Army.ATTACK, Vector2.INF, t, "player")


## 동료의 유인: 둘레의 적 부대가 그쪽으로 몰려가느라 대열이 흔들린다
func ally_decoy(p: Vector2) -> void:
	for u in army.alive_units(1):
		if u.pos.distance_to(p) < 30.0:
			army.shock(u, 5.0, 40.0, "유인")
			if u.kind == Army.INF:
				army.order(u, Army.MOVE, p, null, "mind")


# ---------- 비책 ----------
func plot_ready() -> bool:
	if grand.takes_key():
		return grand.stage == grand.FILL and battle.phase == "hold" and not army.over
	if plot == "feint" and battle.story != null and battle.story.fleeing():
		return false            # 정말로 달아나는 때다
	return plot != "" and not plot_used and battle.phase == "hold" and not army.over and plot_state.is_empty() and clock - plot_at > 15.0


func plot_power() -> float:
	var m := fit(plot)
	for a in battle.allies:
		if String(a.skill.get("type", "")) == "plan":
			m *= 1.2
			break
	return m


## 비책을 쓴다. at = 노리는 곳(불화살), 없으면 가장 알맞은 적을 고른다
func use_plot(target = null) -> void:
	if grand.takes_key():
		grand.use()
		return
	if not plot_ready():
		if plot_used:
			battle.hud.pop("비책은 한 싸움에 한 번뿐이다" if not battle.any_perk("plot") else "비책을 모두 썼다", false)
		elif plot == "feint" and battle.story != null and battle.story.fleeing():
			battle.hud.pop("거짓이 아니다 — 지금은 정말로 달아날 때다", false)
		elif plot_at > 0.0:
			battle.hud.pop("앞의 꾀가 아직 끝나지 않았다", false)
		return
	Game.learned("plot")
	plot_left -= 1
	plot_used = plot_left <= 0
	plot_at = clock
	plots_done.append(plot)
	var used := plot
	var m := plot_power()
	stats["plot"] = plot
	battle.hud.banner(PLOTS[plot].name, PLOTS[plot].hanja, true, 2.0)
	battle.say(battle.hero_id, "s_" + plot, 3)
	Game.sfx("gong", -2.0, 0.9)
	if not plot_used:
		plot = best_plot()      # 같은 꾀에 두 번 속지는 않는다: 다음은 그다음으로 잘 듣는 비책
		battle.hud.pop("병서에 꾀가 하나 더 있다 — 「%s」" % PLOTS[plot].name, true)
	match used:
		"ambush":
			_do_ambush(m)
		"fire":
			_do_fire(m, target)
		"decoy":
			_do_decoy(m)
		"feint":
			for u in army.alive_units(0):
				if u.kind != Army.CAV:
					army.order(u, Army.BACK, Vector2(u.pos.x * 0.92, minf(12.0, u.pos.y + 17.0)), null, "player")
				else:
					army.order(u, Army.MOVE, Army.clamp_field(Vector2(signf(u.pos.x + 0.1) * 44.0, u.pos.y + 6.0)), null, "player")
			plot_state = {"id": "feint", "t": 0.0, "m": m}


func _do_ambush(m: float) -> void:
	# 가장 앞에 나온 적 보병의 옆, 싸움터 가장자리에서 일어난다
	var t = null
	for u in army.alive_units(1):
		if t == null or (u.kind == Army.INF and u.pos.y > t.pos.y):
			t = u
	if t == null:
		return
	var sx := -1.0 if t.pos.x < 0.0 else 1.0
	var at := Army.clamp_field(Vector2(t.pos.x + sx * 25.0, t.pos.y - 9.0))
	var f := Crowd.yaw_of(t.pos - at)
	var u = army.join_unit(0, Army.INF, "복병", at, f, 60, 90.0, 1.15, 30.0)
	if u == null:
		return
	u.pow = 1.0 + 0.55 * m
	u.pow_t = 26.0
	for s in u.squads:
		for i in army._men_of(s):
			crowd.state[i] = Crowd.S_HIT      # 몸을 일으킨다
			crowd.st_t[i] = -randf() * 0.5
	army.order(u, Army.ATTACK, Vector2.INF, t)
	battle.fx.dust(battle.gpos(at, 0.0), 8.0, 36, 2.2)
	battle.fx.ring(battle.gpos(at, 0.0), 10.0, true, 0.9)
	for v in army.alive_units(1):
		if v.pos.distance_to(at) < 32.0:
			army.shock(v, 9.0 * m, 24.0 * m, "비책")
	battle._rebuild_flags()
	battle.hud.mark_unit(u)


func _do_fire(m: float, target) -> void:
	var t = target
	if t == null or t.broken:
		var bs := -1e9
		for u in army.alive_units(1):
			var s: float = u.men - u.pos.distance_to(battle.hero.pos2()) * 0.8 + (12.0 if u.engaged < 0.2 else 0.0)
			if s > bs:
				bs = s
				t = u
	if t == null:
		return
	var from := PackedVector2Array()
	for u in army.alive_units(0):
		if u.kind == Army.BOW:
			for s in u.squads:
				for i in army._men_of(s):
					if crowd.alive(i):
						from.append(crowd.pos[i])
	if from.is_empty():
		for k in 24:
			from.append(Vector2(randf_range(-20, 20), 13.0))
	battle.fx.volley(from, t.pos, 6.0, 1.3, battle.ground_y, true)
	Game.sfx("bow", 0.0, 0.8)
	plot_state = {"id": "fire", "t": 0.0, "m": m, "u": t}


func _do_decoy(m: float) -> void:
	for k in 5:
		var x := -48.0 + k * 24.0
		battle.fx.dust(battle.gpos(Vector2(x, 14.0 if absf(x) < 30.0 else -6.0), 0.0), 9.0, 34, 3.4)
	battle.fake_banners(m)
	for u in army.alive_units(1):
		u.frozen = 6.5 * m
		army.shock(u, 9.0 * m, 16.0 * m, "비책")
	army.add_tide(7.0 * m)
	mind.next_t += 12.0 * m
	if not mind.plan.is_empty() and not mind.plan.go:
		mind._end()
		plan_now = {}


func _plot_tick(delta: float) -> void:
	if plot_state.is_empty():
		return
	plot_state.t += delta
	var m: float = plot_state.m
	match String(plot_state.id):
		"feint":
			if plot_state.t < 5.0 and plot_state.t - delta <= 0.6 and plot_state.t > 0.6:
				# 적이 쫓아 나온다: 쫓는 동안 대열이 길게 늘어진다
				for u in army.alive_units(1):
					if u.kind == Army.INF:
						army.order(u, Army.CHARGE, Vector2.INF, null, "mind")
			if plot_state.t > 5.0 and not plot_state.has("back"):
				plot_state["back"] = true
				battle.hud.banner("돌아서라", "지금 친다", true, 1.8)
				battle.say(battle.hero_id, "s_feint2", 3)
				Game.sfx("roar", -1.0)
				Game.sfx("drum", 0.0, 1.1)
				for u in army.alive_units(1):
					if u.kind == Army.INF:
						army.shock(u, 8.0 * m, 75.0 * m, "비책")
				for u in army.alive_units(0):
					u.pow = 1.0 + 0.45 * m
					u.pow_t = 15.0
					if u.kind == Army.BOW:
						army.order(u, Army.HOLD)
						u.cd = 0.2
					else:
						army.order(u, Army.ATTACK, Vector2.INF, army.nearest_foe(u, [0.8, 1.2, 1.4]))
				plot_state = {}
		"fire":
			if plot_state.t > 1.3:
				var u = plot_state.u
				var at: Vector2 = u.pos
				# 비에는 금세 꺼지고, 마른 바람에는 넓게 번진다
				var dry := clampf(sqrt(battle.weather.plot("fire")), 0.6, 1.16)
				fires.append({"at": at, "r": 7.5 * dry, "t": 8.5 * dry, "m": m})
				battle.fx.fire(battle.gpos(at, 0.0), 6.0 * dry, 7.5 * dry)
				Game.sfx("arrows", 0.0, 0.8)
				Game.add_shake(0.4)
				if not u.broken:
					army.shock(u, 14.0 * m, 120.0, "비책")
				plot_state = {}


func _fire_tick(delta: float) -> void:
	for f in fires.duplicate():
		var was := int(f.t * 2.0)
		f.t -= delta
		if f.t <= 0.0:
			fires.erase(f)
			continue
		if int(f.t * 2.0) == was:
			continue
		for j in crowd.query(f.at, f.r, -1):
			if randf() < 0.4:
				crowd.damage(j, 1.5 * f.m, (crowd.pos[j] - f.at).normalized(), 1.0, 0.0, false)
		if battle.hero.pos2().distance_to(f.at) < f.r - 1.5:
			battle._on_hero_struck(6.0, f.at)


# ---------- 협공 ----------
## 동료의 필살기와 한신의 대기술이 겹쳤다: 둘레의 부대가 크게 흔들린다
func duo(at: Vector2, r: float) -> int:
	stats.duo += 1
	var n := 0
	for u in army.alive_units(1):
		if u.pos.distance_to(at) < r + 7.0:
			army.shock(u, 20.0, 130.0, "협공")
			n += 1
	army.add_tide(6.0)
	return n


# ---------- 복기: 무엇이 이 싸움을 갈랐나(결과 화면) ----------
## 사기를 꺾은 까닭 → 갈래. 여기 없는 것(흐트러짐 · 곁으로 번짐)은 다른 까닭이 부른 것이라 셈에서 뺀다.
const CAUSE := {"열린 성문": "wall", "부서진 병기": "wall", "일기토": "duel", "일기토에 짐": "duel", "일기토를 거절함": "duel", "등 뒤의 유격": "ally", "끊긴 뒷길": "wit", "두 날개": "plot", "막힌 길": "plot", "쓰러짐(한신)": "hero", "한신이 쓰러짐": "hero", "망치와 모루": "horse", "우회 돌격": "horse", "말에 치임": "horse",
	"옆을 친 보병": "foot", "송곳에 뚫림": "foot", "창에 걸림": "foot", "화살 비": "bow", "비책": "plot", "진형": "plot", "유인": "plot", "매복": "plot",
	"고향 노래": "plot", "적의 덫": "plot", "동료가 벰": "ally", "동료 화살": "ally", "동료 계책": "wit", "협공": "ally",
	"군량이 끊김": "food", "양식이 떨어짐": "food", "장수를 잃음": "hero", "큰 바람": "wind", "초의 노래": "song", "노래가 멎음": "song", "팔백 기": "ride",
	"강물": "water", "불바다": "blaze", "항우의 꾸짖음": "hero", "패왕이 비틀거림": "hero", "패왕이 물러남": "hero", "간파": "wit", "가짜 명령": "wit", "이간": "wit", "유세": "wit", "옥결의 신호": "wit", "헛소문": "wit"}
const KILLER := {"떨어진 돌": "wall", "끓는 물": "wall", "넘어진 사다리": "wall", "한신": "hero", "동료": "ally", "쇠뇌": "bow", "쇠뇌병 칼": "bow", "화살 비": "bow", "보병": "foot", "세운 창": "foot",
	"기병 돌격": "horse", "말발굽": "horse", "기병 칼": "horse", "큰 바람": "wind", "항우": "king", "팔백 기": "ride", "강물": "water", "불바다": "blaze", "이간": "wit"}
## food부터는 열전의 싸움에만 있는 까닭이다(글은 그 싸움의 story_<이름>.gd cause_text)
const CAUSE_SEAL := {"wall": "城", "duel": "鬪", "hero": "將", "horse": "騎", "foot": "步", "bow": "弩", "plot": "計", "wit": "謀", "ally": "友", "water": "水", "blaze": "火", "food": "糧", "wind": "風", "song": "歌", "king": "王", "ride": "騎"}


## 이기면 적의 사기를 꺾은 것, 지면 우리 사기를 꺾은 것을 큰 차례로 셋까지.
## {"rows": [{"seal", "text", "share"}], "sum": 한 줄 셈, "tip": 다음에 해 볼 것}
func review(win: bool) -> Dictionary:
	var k := 1 if win else 0
	var why: Dictionary = crowd.morale_log[k]
	var by: Dictionary = crowd.kill_log[k]
	var part := {}
	for x in why:
		if CAUSE.has(x):
			part[CAUSE[x]] = float(part.get(CAUSE[x], 0.0)) + float(why[x])
	# 쓰러뜨려서 꺾은 몫은 누가 쓰러뜨렸는지에 따라 나눈다
	var n := {}
	for g in CAUSE_SEAL:
		n[g] = 0
	for x in by:
		n[KILLER.get(x, "foot")] += int(by[x])
	var others := 0
	for g in n:
		if g != "hero":
			others += n[g]
	var fell := float(why.get("쓰러짐", 0.0)) + float(why.get("기수", 0.0)) + float(why.get("부대장", 0.0))
	for g in n:
		if g != "hero" and others > 0 and n[g] > 0:
			part[g] = float(part.get(g, 0.0)) + fell * n[g] / others
	var all := 0.0
	for g in part:
		all += part[g]
	var order: Array = part.keys()
	order.sort_custom(func(a, b): return part[a] > part[b])
	var rows := []
	for g in order:
		var share: float = part[g] / maxf(1.0, all)
		if rows.size() < 3 and share >= 0.05:
			rows.append({"seal": CAUSE_SEAL[g], "text": _cause_text(g, n[g], win), "share": share, "id": g})
	var sum := []
	if int(stats.plans) > 0:
		sum.append("적의 작전 %d번 가운데 %d번 막음" % [stats.plans, stats.countered])
	if int(stats.get("seen", 0)) > 0:
		sum.append("알아본 틈 %d번 가운데 %d번 침" % [stats.seen, int(stats.get("taken", 0))])
	var big := {"flood": "수공", "blaze": "화공"}
	if stats.has("seized"):
		sum.append("적의 %s을 빼앗음" % ("둑" if grand.id == "flood" else "매복"))
	elif stats.has("dodged"):
		sum.append("적의 %s을 피함" % big[grand.id])
	elif grand.foe and stats.has("foe_grand"):
		sum.append("적의 %s에 %d명을 잃음" % [big[grand.id], int(stats.foe_grand)])
	elif grand.armed():
		sum.append("적의 %s에 걸려들지 않음" % big[grand.id])
	if int(stats.get("foe_wits", 0)) > 0:
		sum.append("적의 꾀 %d번 가운데 %d번 알아챔" % [stats.foe_wits, int(stats.get("guarded", 0)) + int(stats.get("righted", 0))])
	if king != null and king.sum_text() != "":
		sum.append(king.sum_text())
	if int(stats.get("turned", 0)) > 0:
		sum.append("항복한 적 %d명" % stats.turned)
	sum.append("무너진 부대 우리 %d · 적 %d" % army.log.broken)
	return {"rows": rows, "sum": " · ".join(PackedStringArray(sum)), "tip": _next_tip(win, rows)}


# ---------- 전공(戰功): 이긴 것으로 그치지 않고 어떻게 이겼는가 ----------
const FEAT_A := 70
const FEAT_B := 45

## 지도 싸움을 이기면 넷으로 매긴다(100점). 칼로만 이겨도 이기는 것이지만, 부려서 이겨야 갑이다.
## 돌려줌 {"score", "grade", "rows": [[이름, 한 일, 얻은 점수, 만점], …]}
func honors() -> Dictionary:
	var rows := []
	var alive := clampf(float(crowd.alive_count(Crowd.HAN)) / maxf(1.0, float(han0)), 0.0, 1.0)
	rows.append(["살린 군사", "%d%%" % roundi(alive * 100.0), clampf((alive - 0.2) / 0.6, 0.0, 1.0) * 35.0, 35])
	# 적이 벌인 작전과 꾀 가운데 막거나 바로잡은 것
	var asked := int(stats.plans) + int(stats.get("foe_wits", 0))
	var read := int(stats.countered) + int(stats.get("guarded", 0)) + int(stats.get("righted", 0))
	if stats.has("seized") or stats.has("dodged") or stats.has("foe_grand"):
		asked += 1
		read += 0 if stats.has("foe_grand") and not stats.has("dodged") else 1
	read = mini(read, asked)
	rows.append(["읽은 수", "%d번 가운데 %d" % [asked, read] if asked > 0 else "손쓸 틈 없이", 20.0 * read / asked if asked > 0 else 14.0, 20])
	# 부려서 이룬 것 [횟수, 하나의 무게, 여기까지만 셈]: 망치와 모루 · 틈 · 책사의 꾀 · 협공 · 비책 · 대계. 고루 부려야 가득 찬다
	var big: bool = stats.has("seized") or (stats.has("grand") and not grand.foe)
	var hits := [[int(army.log.hammer[0]), 1.5, 3], [int(stats.get("taken", 0)), 1.0, 4], [int(stats.get("wits", 0)), 1.5, 3], [int(stats.duo), 1.0, 2],
		[1 if stats.has("plot") else 0, 1.5, 1], [1 if big else 0, 4.0, 1], [1 if stats.has("king") else 0, 3.0, 1]]
	var n := 0
	var deft: float = minf(float(stats.orders), 10.0) * 0.4
	for h in hits:
		n += h[0]
		deft += mini(h[0], h[2]) * h[1]
	rows.append(["부린 꾀", "%d번" % n, 30.0 * clampf(deft / 13.0, 0.0, 1.0), 30])
	var sec: float = battle.time
	rows.append(["빠르기", "%d분 %d초" % [int(sec) / 60, int(sec) % 60], 15.0 * clampf((240.0 - sec) / 120.0, 0.0, 1.0), 15])
	var fallen := int(stats.get("fallen", 0))
	if fallen > 0:
		rows.append(["쓰러짐", "%d번" % fallen, -6.0 * fallen, 0])
	var all := 0.0
	for r in rows:
		r[2] = roundi(r[2])
		all += r[2]
	var score := maxi(0, int(all))
	return {"score": score, "grade": "갑" if score >= FEAT_A else ("을" if score >= FEAT_B else "병"), "rows": rows, "at": [FEAT_A, FEAT_B]}


func _cause_text(g: String, n: int, win: bool) -> String:
	var side: int = army.log.side[0 if win else 1]
	var own: String = battle.story.cause_text(g, n, win) if battle.story != null else ""
	if own != "":
		return own
	if g == "duel":
		return "일기토에서 %s 꺾자 적군이 얼어붙었다" % World.eul(battle.duel.foe_name()) if win else ("일기토에 밀려 군사들의 기가 꺾였다" if int(stats.get("duel", 0)) < 0 else "일기토의 부름을 피해 군사들이 술렁였다")
	if g == "wall" and siege != null:
		return siege.cause_text(n, win)
	if g == "water":
		return "대계 「수공」 — 강물이 적 %d명을 쓸어 갔다" % n if win else "불어난 강물에 %d명을 잃었다" % n
	if g == "wit":
		return _wit_text(win)
	if g == "blaze":
		return "대계 「화공」 — 불바다에서 적 %d명을 쓰러뜨렸다" % n if win else "불바다에서 %d명을 잃었다" % n
	if win:
		match g:
			"hero":
				return "%s 앞장서 %d명을 베었다" % [World.i_ga(battle.hero_name), n]
			"horse":
				return "기병이 옆과 뒤를 %d번 찔렀다" % side if side > 0 else "기병이 들이쳐 %d명을 쓰러뜨렸다" % n
			"foot":
				return "보병이 붙잡고 %d명을 쓰러뜨렸다" % n
			"bow":
				return "쇠뇌를 %d번 쏘아 %d명을 쓰러뜨렸다" % [army.log.volleys[0], n]
			"plot":
				return "비책 「%s」에 적이 흔들렸다" % PLOTS[stats.plot].name if stats.has("plot") else "진형과 계략으로 앞섰다"
		var who: Array = battle.allies.map(func(a): return a.title)
		return "%s 함께 %d명을 베었다%s" % [World.wa("·".join(PackedStringArray(who))), n, " · 협공 %d번" % stats.duo if int(stats.duo) > 0 else ""]
	match g:
		"hero":
			return "%s %%d번 쓰러졌다" % World.i_ga(battle.hero_name) % (int(stats.get("fallen", 0)) + (1 if battle.hero.state == "dead" else 0))
		"horse":
			return "적 기병에게 옆과 뒤를 %d번 찔렸다" % side if side > 0 else "적 기병에게 %d명을 잃었다" % n
		"foot":
			return "보병끼리 맞붙어 %d명을 잃었다" % n
		"bow":
			return "적의 쇠뇌에 %d명을 잃었다" % n
	return "적의 덫과 진형에 대열이 흔들렸다"


## 책사의 꾀를 한 줄로: "장량이 꾀로 적 63명을 없앴다 — 이간 2번 · 간파 1번"
func _wit_text(win: bool) -> String:
	if not win:
		return "%s의 꾀에 우리 부대가 흔들렸다" % (wits.foe_name if wits.foe_name != "" else "적장")
	var top := ""
	for id in wits.deeds:
		if top == "" or int(wits.undone.get(id, 0)) > int(wits.undone.get(top, 0)):
			top = id
	if top == "":
		return "책사의 꾀에 적이 흔들렸다"
	var a = battle.allies.filter(func(x): return x.cid == top)[0]
	var n := int(wits.undone.get(top, 0))
	return "%s %s — %s" % [World.i_ga(a.title), "꾀로 적 %d명을 없앴다" % n if n > 0 else "꾀로 적을 흔들었다", wits.deeds_text(a)]


## 다음에 해 볼 것 한 줄: 진 싸움은 가장 크게 밀린 까닭의 풀이, 이긴 싸움은 아직 안 써 본 수
func _next_tip(win: bool, rows: Array) -> String:
	var seen := int(stats.get("seen", 0))
	var taken := int(stats.get("taken", 0))
	if battle.story != null and battle.story.next_tip(win) != "":
		return battle.story.next_tip(win)
	if grand.foe and int(stats.get("foe_grand", 0)) > 6:
		return ("강물이 유난히 얕으면 상류를 의심한다 — 물소리가 나면 %s로 물리고, 작전 회의에서 수공을 고르면 그 둑을 빼앗는다" if grand.id == "flood" else "새 떼가 맴돌면 갈대밭을 의심한다 — 날아오르면 %s로 물리고, 작전 회의에서 화공을 고르면 먼저 태운다") % Game.button_name("stratagem")
	if not win:
		if king != null and king.here():
			return "항우는 벨 수 없다 — 막는 때를 맞춰 받아치면 크게 지친다. 그동안 부대로 그의 군사를 무너뜨린다"
		if battle.hero.state == "dead" or alone_sec > 45.0:
			return "%s 우리 부대 곁에서 숨을 고르면 체력이 찬다" % World.eun(battle.hero_name)
		if seen >= 3 and taken * 3 < seen:
			return "틈이 보일 때 %s 하나만 눌러도 알맞은 부대가 바로 친다" % Game.button_name("chance")
		match String(rows[0].id) if not rows.is_empty() else "":
			"horse":
				return "보병에게 「지켜라」(%s)를 내리면 창을 세워 기병을 막는다" % Game.button_name("cmd_hold")
			"bow":
				return "쇠뇌대는 기병이 덮치면 금방 무너진다"
			"plot":
				return "적의 작전은 5초 앞서 붉은 화살표로 보인다 — 그 길을 막는다"
		return "맞붙은 적의 옆이나 뒤를 기병으로 치면 대열이 단번에 무너진다"
	if grand.id in grand.ORDER and not grand.foe and not stats.has("grand"):
		return ("상류에 막아 둔 물을 쓰지 않았다 — 적이 강바닥에 몰렸을 때 %s" if grand.id == "flood" else "불을 놓지 않았다 — 적이 갈대밭에 들고 바람이 적에게 불 때 %s") % Game.button_name("stratagem")
	if not stats.has("plot") and (grand.id == "" or grand.foe):
		return "쓰지 않은 비책이 있다 — 「%s」, 적이 몰려들 때 %s" % [PLOTS[plot].name, Game.button_name("stratagem")] if plot != "" else ""
	if int(stats.duo) == 0 and not battle.allies.is_empty():
		return "동료의 필살기 바로 뒤에 %s — 협공은 동료마다 다르게 터진다" % Game.button_name("ultimate")
	if army.log.hammer[0] == 0:
		return "보병이 붙잡은 적의 등을 기병으로 치면 「망치와 모루」 — 대열이 단번에 무너진다"
	return ""
