extends "res://src/story/moments.gd"
## 막과 막 사이의 그림자극: 206년에 시작한 판이 끊기지 않고 이어질 때 흐른다(src/strategy/acts_view.gd가 부른다).
## 장면은 모두 앞서 만든 것 — 한중의 끝맺음(tiptoe.gd)과 형양의 서장(xingyang.gd) — 을 빌려 이어 붙인다.
## 지도에서 큰일을 고른 뒤의 짧은 장면은 moments.gd(altar · yield · decoy).
## 이 판에서 곁에 없는 사람의 말은 뺀다. 시험: --jump prologue --era act2|march|act3|act3_all|act3_wait [--beat 말번호] [--gone hanxin,xiaohe]

const PLAYS := {
	"act2": ["ash", "toes"],                                                            # 관중을 얻은 뒤
	"march": ["east", "feast", "dawn"],                                                 # 팽성으로 떠난다(직접 싸우기 앞)
	"act3": ["cart", "saddle", "stand"],                                                # 팽성에서 직접 빠져나온 뒤
	"act3_all": ["east", "feast", "dawn", "wind", "cart", "saddle", "stand"],           # 팽성의 싸움을 맡겼을 때
	"act3_wait": ["saddle", "stand"],                                                   # 팽성에 가지 않고 항우를 맞을 때
	"altar": ["altar"], "yield": ["yield"], "decoy": ["decoy"],                         # 단을 쌓고 예를 갖춤 · 임금의 항복 · 기신의 수레
}


func _init(id: String = "act2") -> void:
	super()
	captions = captions.duplicate()
	captions.merge(XY_CAPTIONS)
	captions.merge(MO_CAPTIONS)
	names = names.duplicate()
	names.merge(XY_NAMES)
	cap_at = cap_at.duplicate()
	cap_at.merge(XY_CAP_AT)
	cap_at.merge(MO_CAP_AT)
	cap_pale = ["feast", "decoy"]
	beats = []
	for sc in PLAYS.get(id, PLAYS.act2):
		beats.append_array(_scene(sc))


## 한 장면의 말들. 곁에 없는 사람의 말과, 그 말에 이어지는 대답은 뺀다
func _scene(sc: String) -> Array:
	var out: Array = []
	var on := false
	for b in TOE_BEATS + XY_BEATS + MO_BEATS:
		if b.has("scene"):
			on = b.scene == sc
		if not on or _gone(b.who) or (b.key == "p4_book" and b.who == "liubang" and _gone("xiaohe")):
			continue
		var c: Dictionary = b.duplicate()
		if out.is_empty():
			c["scene"] = sc
		else:
			c.erase("scene")
		out.append(c)
	return out


func _gone(who: String) -> bool:
	if Game.arg_value("--gone", "") != "":
		return who in Game.arg_value("--gone", "").split(",")
	var w: World = Game.world
	if w == null or w.start_id != "hanzhong" or who in ["", "liubang", "xiangyu"]:
		return false
	return not (w.active(who) and w.chars[who].faction == w.player)
