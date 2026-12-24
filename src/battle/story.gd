extends Node3D
## 열전(列傳)의 한 싸움: 그 영웅만의 전장과 규칙.
## 군대·명령·작전·사기는 지도 싸움과 똑같이 war.gd가 맡고, 여기서는 그 싸움에만 있는 것을 맡는다.
## 이 파일은 바탕이다: 싸움 설정(CFG), 앞 이야기 세 장면, 자리 붙들기, 화면에 보일 칸의 꼴.
## 싸움마다의 규칙은 story_<이름>.gd가 이것을 이어받아 적는다(julu 거록 · pengcheng 팽성 · gaixia 해하).
## 새 싸움을 더할 때: CFG에 설정, story_<이름>.gd, 전장이 다르면 <이름>_field.gd(battlefield.gd의 SPECIAL), heroes.gd에 영웅, screens.gd에 문.

const Army = preload("res://src/battle/army.gd")
const Battlefield = preload("res://src/battle/battlefield.gd")
const Crowd = preload("res://src/battle/crowd.gd")

## main.gd가 Game.battle_setup에 넣는 싸움 설정(지도 싸움과 같은 꼴)
const CFG := {
	"julu": {"story": "julu", "hero_id": "xiangyu", "hero": "항우", "place": "거록", "prov": "", "kind": "field", "terrain": "plain", "defending": false,
		"us_name": "초", "us_seal": "楚", "us_troops": 50000, "us_train": 82.0, "them_name": "진", "them_seal": "秦", "them_color": "#24211f",
		"them_troops": 200000, "them_train": 66.0, "them_leader": "왕리", "them_id": "wangli", "ratio": 1.2, "wall": 0.0, "surprise": false,
		"allies": ["fanzeng", "longju", "zhonglimei"], "sky": "clear", "odds": 0.5},
}

const CARD_SEC := 3.4          # 앞 이야기 한 장면

var battle = null
var war = null
var id := ""
var t := 0.0
var champ = null               # 자리를 지키는 적장(officer.gd). 이 사람이 쓰러져도 싸움은 끝나지 않는다
var _card := -1
var _cine_t := -1.0            # 가운데 볼거리(카메라가 떠오르는 동안)가 흐른 때


static func cfg_of(story_id: String) -> Dictionary:
	return (CFG[story_id] as Dictionary).duplicate(true)


static func make(story_id: String) -> Node3D:
	return load("res://src/battle/story_%s.gd" % story_id).new()


func setup(b, story_id: String) -> void:
	battle = b
	id = story_id


func lv() -> int:
	return clampi(int(Game.settings.difficulty), 0, 2)


# ---------- 싸움마다 다르게 적는 것 ----------
## 전장 모양(battlefield.gd의 layout)과 다투는 언덕
func layout() -> String:
	return id


func hill() -> Vector2:
	return Vector2.INF


## 앞 이야기: [[큰 글씨, 풀이], …]과 장면마다의 카메라 [자리, 보는 곳](u = 0~1)
func cards() -> Array:
	return []


func shot(_n: int, _u: float) -> Array:
	return [Vector3(0, 12, 30), Vector3(0, 0, -20)]


## war.spawn()이 두 군대를 세운 다음 부른다
func muster(w) -> void:
	war = w


## 적 부대를 진형대로 세운 다음 부른다
func arrange(_inf: Array, _bow: Array, _cav: Array, _z: float) -> void:
	pass


## 우리 부대를 진형대로 세운 다음 부른다(진형을 바꿀 때마다)
func arrange_ours(_ours: Array) -> void:
	pass


func tick(delta: float) -> void:
	t += delta


## 제자리를 지키는 적 부대(적장의 작전에 끌려 나가지 않는다)
func posts() -> Array:
	return []


## 참인 동안에는 적을 다 무너뜨려도 싸움이 끝나지 않는다
func locked() -> bool:
	return false


## 적장이 쓰러졌을 때 큰 글씨 [제목, 풀이]
func officer_fell(o) -> Array:
	return ["적장을 베었다", o.title]


## 적장이 쓰러지는 대신 물러나는 때(남은 체력의 몫). 0이면 쓰러질 때까지 싸운다
func yields(_o) -> float:
	return 0.0


## 적이 무너지는 순간(추격이 시작될 때)
func on_rout() -> void:
	pass


func on_win() -> Array:
	return ["이겼다", ""]


func on_lose() -> Array:
	return ["무너졌다", "남은 병사를 이끌고 물러난다"]


## 말의 이름: 앞 이야기 끝 · 싸움을 시작할 때 · 이겼을 때
func open_key() -> String:
	return "b_start_" + id


func start_key() -> String:
	return ""


func win_key() -> String:
	return "b_win_" + id


func objective() -> String:
	return ""


## 작전 회의에서 모사가 하는 말, 진 뒤 '다음에는'
func tip() -> String:
	return ""


func next_tip(_win: bool) -> String:
	return ""


# ---------- 화면에 보일 것(hud.gd · command_view.gd가 그린다) ----------
## 전세 띠 왼쪽 칸: {"title", "k" 채운 정도, "col", "say", "say_col"}
func left() -> Dictionary:
	return {}


## 오른쪽 칸: {"title", "value", "value_col", "pots": [남은 정도…]} 또는 {"title", "value", "say"}
func right() -> Dictionary:
	return {}


## 싸움터 위에 뜨는 표시: [{"at", "glyph", "k", "text"}]
func marks() -> Array:
	return []


## 하늘 시점의 고리: [{"at", "r", "col", "text"}]
func rings() -> Array:
	return []


## 시험용 봇이 갈 곳: {"at": 자리, "r": 다 왔다고 볼 거리, "units": 함께 보낼 부대 수, "foe": 그 자리를 지키는 적 부대}
func bot_goal() -> Dictionary:
	return {}


## 시험 기록 한 줄
func bot_note() -> String:
	return ""


# ---------- 함께 쓰는 것 ----------
func intro_len() -> float:
	return CARD_SEC * cards().size() + 0.6


## 앞 이야기: 장면마다 자막 한 줄, 마지막 장면에서 영웅이 말한다. 돌려줌: [카메라 자리, 보는 곳]
func intro_cam(pt: float) -> Array:
	var all := cards()
	var n := mini(int(pt / CARD_SEC), all.size() - 1)
	if n != _card:
		_card = n
		var c: Array = all[n]
		var end: bool = n == all.size() - 1
		battle.hud.banner(String(c[0]), String(c[1]), end, CARD_SEC - 0.1)
		battle._cine_snap = true
		if end:
			battle.say(battle.hero_id, open_key(), 4, 0.5)
			Game.sfx("drum", -2.0, 0.8)
	return shot(n, (pt - CARD_SEC * n) / CARD_SEC)


## 자리 하나를 두고 누가 더 많은가. 돌려줌: [우리 힘, 적의 수]
func press_on(at: Vector2, r: float) -> Array:
	var crowd = war.crowd
	var w := float(crowd.query(at, r, 0).size())
	if battle.hero.state != "dead" and battle.hero.pos2().distance_to(at) < r:
		w += 24.0
	for a in battle.allies:
		if a.up() and a.pos2().distance_to(at) < r:
			w += 6.0
	return [w, crowd.query(at, r, 1).size()]


## 볼거리를 시작한다: 카메라가 떠오르고 시간이 느려진다
func cine(slow: float, sec: float) -> void:
	_cine_t = 0.0
	battle.cine_cam = true
	battle.hud.letterbox_target = 1.0
	battle.hud.pops.clear()
	if slow < 1.0:
		Game.slowmo(slow, sec)


## 볼거리가 흐르는 동안 매 순간 부른다(느린 시간과 상관없이 진짜 시간으로 센다). 참이면 끝났다
func cine_step(delta: float, sec: float) -> bool:
	_cine_t += delta / maxf(Engine.time_scale, 0.0001)
	if _cine_t < sec:
		return false
	_cine_t = -1.0
	battle.cine_cam = false
	battle.hud.letterbox_target = 0.0
	return true
