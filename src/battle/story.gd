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
	"pengcheng": {"story": "pengcheng", "hero_id": "liubang", "hero": "유방", "place": "팽성", "prov": "", "kind": "field", "terrain": "plain", "defending": false,
		"us_name": "한", "us_seal": "漢", "us_troops": 8000, "us_train": 56.0, "them_name": "초", "them_seal": "楚", "them_color": "#2f6f62",
		"them_troops": 30000, "them_train": 88.0, "them_leader": "항우", "them_id": "xiangyu", "ratio": 1.2, "wall": 0.0, "surprise": false,
		"allies": ["xiahouying", "zhangliang", "guanying"], "sky": "clear", "odds": 0.3},
	"gaixia": {"story": "gaixia", "hero_id": "yuji", "hero": "우희", "place": "해하", "prov": "", "kind": "field", "terrain": "plain", "defending": false,
		"us_name": "초", "us_seal": "楚", "us_troops": 10000, "us_train": 80.0, "them_name": "한", "them_seal": "漢", "them_color": "#b3261e",
		"them_troops": 300000, "them_train": 74.0, "them_leader": "관영", "them_id": "guanying", "ratio": 1.2, "wall": 0.0, "surprise": false,
		"allies": ["zhonglimei", "jibu"], "sky": "night", "odds": 0.2, "music": "", "win_music": "song_n"},
	"weishui": {"story": "weishui", "hero_id": "hanxin", "hero": "한신", "place": "유수", "prov": "", "kind": "field", "terrain": "plain", "defending": false,
		"us_name": "한", "us_seal": "漢", "us_troops": 40000, "us_train": 78.0, "them_name": "초", "them_seal": "楚", "them_color": "#2f6f62",
		"them_troops": 200000, "them_train": 78.0, "them_leader": "용저", "them_id": "longju", "ratio": 1.5, "wall": 0.0, "surprise": false,
		"allies": ["caoshen", "guanying"], "sky": "night", "odds": 0.4},
	# 천하 지도 「형양」의 마지막 싸움이기도 하다(그때는 hegemon_view.gd의 finale_setup이 두 군대와 제후를 바꿔 넣는다).
	# guests = 군사를 이끌고 온 제후, vigor = 초군에 남은 기운(1 = 멀쩡하다)
	"hanxia": {"story": "hanxia", "hero_id": "hanxin", "hero": "한신", "place": "해하", "prov": "", "kind": "field", "terrain": "plain", "defending": false,
		"us_name": "한", "us_seal": "漢", "us_troops": 300000, "us_train": 76.0, "them_name": "초", "them_seal": "楚", "them_color": "#2f6f62",
		"them_troops": 100000, "them_train": 86.0, "them_leader": "항우", "them_id": "xiangyu", "ratio": 1.2, "wall": 0.0, "surprise": false,
		"allies": ["caoshen", "guanying"], "guests": ["pengyue", "yingbu"], "vigor": 0.7, "sky": "clear", "odds": 0.5, "music": "hanxia"},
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


## 앞 이야기에 적는 때: 천하 지도에서 들어온 싸움이면 지도의 해와 달
func when(fixed: String) -> String:
	return String(battle.cfg.get("when", fixed)) if battle != null else fixed


## 천하 지도로 데리고 돌아가는 군사의 몫(0~1). 지도에서 들어온 팽성만 씀(-1 = 셈하지 않음)
func brought(_win: bool) -> float:
	return -1.0


# ---------- 싸움마다 다르게 적는 것 ----------
## 전장 모양(battlefield.gd의 layout)과 다투는 언덕
func layout() -> String:
	return id


func hill() -> Vector2:
	return Vector2.INF


## 두 군대 사이로 강이 가로지르는가 · 이 싸움에서 정해진 대계("" = 회의에서 고른다)
func river() -> bool:
	return false


func grand_plan() -> String:
	return ""


## 대계의 단추를 이 싸움의 차례대로 쓰고 싶을 때. use가 참이면 여기서 다 했다, call이 null이 아니면 그것을 띄운다,
## full은 가득 찬 둑이 저절로 터질 때(참이면 여기서 한다)
func grand_use() -> bool:
	return false


func grand_label() -> String:
	return ""


func grand_call():
	return null


func grand_full() -> bool:
	return false


## 싸움의 마디(intro · council · hold · chase …)가 바뀔 때
func on_phase(_p: String) -> void:
	pass


## 적이 무너져도 뒤쫓는 마당 없이 이야기가 스스로 끝맺는가
func no_chase() -> bool:
	return false


## 영웅이 적장에게 맞았다
func hero_hurt() -> void:
	pass


## 앞 이야기: [[큰 글씨, 풀이, (초)], …]과 장면마다의 카메라 [자리, 보는 곳](u = 0~1)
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


## 만 명을 당하는 적장이 군중을 헤치고 나아가는 때(에워싸여도 걸음이 느려지지 않는다)
## 영웅과 장수들이 말을 타고 싸우는 이야기인가
func rides() -> bool:
	return true


func unstoppable() -> bool:
	return false


## 제자리를 지키는 적 부대(적장의 작전에 끌려 나가지 않는다)
func posts() -> Array:
	return []


## 참인 동안 적장은 스스로 생각하지 않는다(적 부대를 이 싸움이 직접 부린다)
func mindless() -> bool:
	return false


## 참인 동안 부대가 무너져도 알리지 않는다(볼거리가 흐르는 동안)
func mute() -> bool:
	return false


## 적 부대가 무너진 것은 알리지 않는다(달아나는 싸움에서는 뒤에서 벌어지는 일이다)
func mute_foe() -> bool:
	return false


## 달아나거나 꾀어내는 때인가 — 이때는 "지금 쳐라"고 짚어 주지 않는다(틈 E, 흐트러진 적)
func fleeing() -> bool:
	return mute_foe()


## 영웅이 한 번 휘둘렀다. inside(자리)는 그 자리가 칼에 닿았는지 알려 준다. 돌려줌: 이 싸움에만 있는 것을 맞힌 수
func hero_swung(_inside: Callable, _dir: Vector2, _heavy: bool) -> int:
	return 0


## 참인 동안에는 적을 다 무너뜨려도 싸움이 끝나지 않는다
func locked() -> bool:
	return false


## 적장이 쓰러졌을 때 큰 글씨 [제목, 풀이]
func officer_fell(o) -> Array:
	return ["적장을 베었다", o.title]


## 적장이 맞았다(쓰러지지는 않음) — 말을 걸거나 물러나게 할 때
func officer_hurt(_o) -> void:
	pass


## 참이면 우리 부대가 하나도 남지 않아도 진 것이 아니다(달아나는 싸움)
func alone_ok() -> bool:
	return false


## 장수가 갈 수 있는 곳을 좁힌다(에워싸인 동안)
func fence(p: Vector2, _prev: Vector2) -> Vector2:
	return p


## 이긴 판의 점수를 이 싸움에 맞게 고친다
func score(base: float) -> float:
	return base


## 갑과 을이 되는 점수(이 점수를 넘으면)
func grade_at() -> Array:
	return [Game.GRADE_A, Game.GRADE_B]


## 무엇이 점수가 되는가: 결과 화면의 한 줄
func score_how() -> String:
	return "처치 · 받아치기 · 살린 군사 · 덜 맞기"


## 장수가 쓰러졌을 때 호위병이 데려가는 곳(INF면 우리 부대 뒤)과 그때의 말
func carry_to() -> Vector2:
	return Vector2.INF


func carry_say() -> String:
	return "호위병이 끌어낸다 — 전세가 크게 기운다"


## 결과 화면의 큰 글씨 아래 한 줄과 원전 한 구절(screens.gd가 결과에 실어 온 것을 보여 준다)
func result_head(_win: bool) -> String:
	return ""


func result_end(_win: bool) -> String:
	return ""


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


## 전세 띠 아래의 한마디("" = 평소대로). 이기는 것이 아니라 달아나는 싸움에서는 다른 말을 한다
func tide_say() -> String:
	return ""


func objective() -> String:
	return ""


## 작전 회의에서 모사가 하는 말, 진 뒤 '다음에는'
func tip() -> String:
	return ""


func next_tip(_win: bool) -> String:
	return ""


## 복기에 적을 글(war.gd의 갈래 g, 쓰러진 수 n). 빈 글이면 보통 싸움의 글을 쓴다
func cause_text(_g: String, _n: int, _win: bool) -> String:
	return ""


## 싸움터를 빠져나가 산 우리 군사(이긴 뒤 남은 병사에 더한다). 뒤에 남겨진 군사는 뺀다
func saved() -> int:
	return 0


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


## 사진 시험(--shots-list)에서 쓰는 이 싸움만의 때: 한 글자 → 그 일이 있은 지 몇 초(없으면 -1)
func shot_times() -> Dictionary:
	return {}


# ---------- 함께 쓰는 것 ----------
func card_sec(c: Array) -> float:
	return float(c[2]) if c.size() > 2 else CARD_SEC


func intro_len() -> float:
	var sum := 0.6
	for c in cards():
		sum += card_sec(c)
	return sum


## 지금 장면 다음이 시작하는 때. 마지막 장면이면 앞 이야기의 끝
func next_card(pt: float) -> float:
	var from := 0.0
	for c in cards():
		from += card_sec(c)
		if pt < from - 0.05:
			return from if c != cards()[-1] else intro_len() + 0.01
	return intro_len() + 0.01


## 앞 이야기의 장면이 바뀔 때(말이나 소리를 더하는 싸움이 적는다)
func on_card(_n: int) -> void:
	pass


## 이긴 뒤의 카메라 [자리, 보는 곳]. 빈 것이면 싸우던 카메라 그대로
func win_cam(_u: float) -> Array:
	return []


## 이긴 뒤 결과 화면이 뜰 때까지(초). 볼거리가 있으면 길게 — 3초가 지나면 약공격으로 넘길 수 있다
func win_sec() -> float:
	return 3.6


## 이긴 뒤 영웅의 말이 나올 때까지(초). 적장의 마지막 말이 있으면 그 뒤에
func win_say_wait() -> float:
	return 2.6


## 앞 이야기: 장면마다 자막 한 줄, 마지막 장면에서 영웅이 말한다. 돌려줌: [카메라 자리, 보는 곳]
func intro_cam(pt: float) -> Array:
	var all := cards()
	var n := 0
	var from := 0.0
	while n < all.size() - 1 and pt >= from + card_sec(all[n]):
		from += card_sec(all[n])
		n += 1
	var sec := card_sec(all[n])
	if n != _card:
		_card = n
		var c: Array = all[n]
		var end: bool = n == all.size() - 1
		battle.hud.banner(String(c[0]), String(c[1]), end, sec - 0.1)
		battle._cine_snap = true
		on_card(n)
		if end:
			battle.say(battle.hero_id, open_key(), 4, 0.5)
			Game.sfx("drum", -2.0, 0.8)
	return shot(n, (pt - from) / sec)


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
