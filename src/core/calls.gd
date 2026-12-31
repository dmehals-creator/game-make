extends RefCounted
## 이름을 불러 하는 말(「한신만 잡으면 된다!」 「대장군! 이 번쾌와…」)은 그 사람이 앞에 있을 때만 한다.
## 12/31 운영자: "우리진영에 한신이 없는데도 적편에서 한신만 잡으면 된다는 소리가 들려" — 앞장서는 사람이 여럿이 된 뒤에도(M4-8) 한신에게 하던 말이 그대로 나왔다.
## 말 → [부르는 사람, 그 사람이 없을 때 하는 말]. 둘째가 「누구/말 이름」이면 그 녹음을, 아니면 그 글을 녹음 없이 쓴다.
## 새 대사에 사람을 부르는 말을 넣으면 여기에도 적을 것(tests/people_check.gd가 찾아낸다)

const TO := {
	"foe_a/m_hunt": ["hanxin", "foe_b/m_hunt"],
	"foe_a/m_hunt_liubang": ["liubang", "foe_b/m_hunt"],
	"foe_a/taunt": ["hanxin", "foe_b/taunt"],
	"longju/enter": ["hanxin", "하하! 목은 씻고 왔느냐!"],
	"longju/enter_liubang": ["liubang", "하하! 목은 씻고 왔느냐!"],
	"longju/x_chase": ["hanxin", "하하! 겁쟁이들이 달아난다! 모두 쫓아라!"],
	"longju/fall": ["hanxin", "큭… 이 용저가… 졌다고?"],
	"zhonglimei/enter": ["hanxin", "종리매다. 활줄은 이미 당겨 두었다. 오게."],
	"zhonglimei/enter_liubang": ["liubang", "종리매다. 활줄은 이미 당겨 두었다. 오게."],
	"zhonglimei/fall": ["hanxin", "zhonglimei/fall_liubang"],
	"baizhi/enter": ["hanxin", "하! 네놈이 별거냐! 내가 상대해 주마!"],
	"baizhi/enter_liubang": ["liubang", "하! 네놈이 별거냐! 내가 상대해 주마!"],
	"xiangyu/enter_hanxin": ["hanxin", "xiangyu/enter"],
	"xiangyu/enter_liubang": ["liubang", "xiangyu/enter"],
	"fankuai/duo": ["hanxin", "이 번쾌와, 한 줄에 서 주시겠소!"],
	"fankuai/duo_liubang": ["liubang", "이 번쾌와, 한 줄에 서 주시겠소!"],
	"xiahouying/duo_liubang": ["liubang", "내 수레 뒤에 붙으시오! 갑시다!"],
	"caoshen/duo": ["hanxin", "벽은 내가 오르겠소. 길을 여시오!"],
	"caoshen/duo_liubang": ["liubang", "벽은 내가 오르겠소. 길을 여시오!"],
	"lishang/duo": ["hanxin", "사천 형제와 함께면, 못 뚫을 데가 없소!"],
	"lishang/duo_liubang": ["liubang", "사천 형제와 함께면, 못 뚫을 데가 없소!"],
	"liyiji/duo": ["hanxin", "혀는, 내가 놀렸네! 칼은, 자네가 놀리게!"],
	"liyiji/duo_liubang": ["liubang", "혀는, 내가 놀렸네! 칼은, 자네가 놀리게!"],
	"zhonglimei/duo_liubang": ["liubang", "등 뒤는… 내 활이 맡겠소."],
	"hanxin/duo": ["liubang", "길은 내가 열겠소. 마음껏 치시오!"],
	# 나라를 부르는 말: 「@한」 = 듣는 쪽이 한나라일 때, 「#진」 = 맞선 쪽이 진의 옛 땅과 군사일 때만(nations가 붙인다)
	"foe_b/enter": ["@한", "foe_a/enter"],
	"xiangyu/b_start": ["#진", "xiangyu/b_charge"],
}
const QIN := ["진", "옹", "새", "적"]          # 진이 망한 뒤 그 땅과 군사를 나누어 맡은 세 나라까지


## 우리 나라와 적의 나라를 fit의 here에 넣을 꼴로
static func nations(ours: String, theirs: String) -> Array:
	return ["@" + ours, "#" + ("진" if theirs in QIN else theirs)]


## 할 말을 고른다. here = 그 자리에 있는(말이 향하는 쪽의) 사람들. 돌려줌 {who, key, text} — text가 있으면 녹음 없이 그 글로
static func fit(who: String, key: String, here: Array) -> Dictionary:
	var e: Array = TO.get(who + "/" + key, [])
	if e.is_empty() or e[0] in here:
		return {"who": who, "key": key, "text": ""}
	var s := String(e[1])
	if s.contains("/"):
		return {"who": s.get_slice("/", 0), "key": s.get_slice("/", 1), "text": ""}
	return {"who": who, "key": key, "text": s}
