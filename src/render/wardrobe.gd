extends RefCounted
## 초상에 나온 사람마다의 머리와 옷깃: 입체 얼굴(face3d.gd)을 붙이는 영웅·동료·적장이 초상과 같은 사람으로 보이게 한다.
## 병사의 머리와 투구는 garb.gd, 이름 없는 장수의 투구와 관은 regalia.gd가 씌운다.
## mail: 갑옷의 짜임(scale 비늘 · plate 찰갑) · tone 옻칠한 빛 · bulk 어깨 갑옷의 품 · sash 허리띠(regalia.gd)
## top: bun 상투 · crown 작은 금관 · pony 높이 묶어 늘어뜨림 · cap 두건(뒤로 끈 둘) · guan 문관의 관 · helm 투구 · band 이마띠 · diadem 항우의 머리띠와 관
## tie 상투 끈 · pin 비녀 · feather 꿩 깃 · ribbon 상투 끈의 긴 자락(길이) · down 등으로 내린 머리 · wild 흩날리는 머리 · hair 머리 빛 · beard [길이, 너비] · jaw 볼수염 굵기 · collar 옷깃 · fur 털 깃

const Garb = preload("res://src/render/garb.gd")

const BLACK := "#1d1b1c"
const DARK := "#454243"
const GREY := "#8b8786"
const WHITE := "#d8d4cd"
const RED := "#9c2126"
const GOLD := "#c39a3b"
const INK := "#17161a"

const T := {
	"hanxin": {"top": "bun", "tie": RED, "ribbon": 0.40, "beard": [0.016, 0.009], "collar": "#6d1c22", "mail": "scale", "rim": "stud", "jade": 0.44},
	"xiangyu": {"top": "diadem", "tie": "#6b4b2a", "wild": true, "beard": [0.072, 0.030], "jaw": 0.012, "collar": INK, "sash": "#5e1a1f", "mail": "plate", "long": 0.80, "low": 0.70, "rim": "stud", "jade": 0.44, "beast": true, "bulk": 0.014},
	"liubang": {"top": "bun", "tie": RED, "pin": "#b9d3b4", "knotted": true, "beard": [0.064, 0.044], "jaw": 0.018, "collar": "#2b292c", "sash": "#8f1d22", "sleeve": "#cbbfa6", "mail": "plate", "long": 1.12, "net": true, "dragon": true, "jade": 0.44},
	"yuji": {},
	"baizhi": {"top": "bun", "tie": "#5b4a86", "collar": "#6a5390"},
	"caoshen": {"top": "cap", "cap": INK, "hair": DARK, "beard": [0.050, 0.029], "jaw": 0.010, "collar": "#5a2228"},
	"pengyue": {"top": "band", "band": "#6f9a6c", "tie": "#5f8a5c", "hair": GREY, "beard": [0.070, 0.036], "jaw": 0.012, "collar": "#5f7d52"},
	"yingbu": {"top": "bun", "tie": GOLD, "beard": [0.060, 0.040], "jaw": 0.018, "collar": "#4d4470", "size": 1.05, "mail": "scale", "tone": "#31241a", "bulk": 0.008},
	"suihe": {"top": "bun", "tie": "#d9d8d2", "beard": [0.028, 0.012], "collar": "#2e4568", "robe": "#3a5580"},
	"kuaitong": {"top": "bun", "tie": INK, "beard": [0.034, 0.014], "collar": "#55565a", "robe": "#74757a"},
	"zhouke": {"top": "guan", "cap": INK, "hair": GREY, "beard": [0.100, 0.030], "jaw": 0.010, "collar": "#7a2631"},
	"tianheng": {"top": "bun", "tie": "#3f8a94", "ribbon": 0.25, "beard": [0.075, 0.036], "jaw": 0.014, "collar": "#2f5a66"},
	"tianguang": {"top": "crown", "tie": GOLD, "pin": GOLD, "down": true, "collar": "#2b7f80"},
	"caojiu": {"top": "bun", "tie": "#6b4326", "hair": GREY, "beard": [0.080, 0.016], "collar": "#c08a3a"},
	"chenping": {"top": "guan", "cap": INK, "knot": true, "collar": "#2f5244", "robe": "#d9d8d2"},
	"chenyu": {"top": "crown", "tie": GOLD, "beard": [0.032, 0.012], "collar": "#5a7d9c"},
	"dongyi": {"top": "bun", "tie": INK, "pin": GOLD, "down": true, "collar": "#c9a23a"},
	"fankuai": {"top": "helm", "down": true, "beard": [0.100, 0.044], "jaw": 0.018, "collar": "#8f2a2a", "size": 1.07, "mail": "plate", "tone": "#3b3a3a", "bulk": 0.012},
	"fanmu": {"top": "bun", "tie": INK, "beard": [0.018, 0.013], "collar": "#cfc6b4", "fur": true},
	"fanzeng": {"top": "guan", "cap": "#26272b", "hair": WHITE, "beard": [0.220, 0.040], "jaw": 0.014, "collar": "#2b2523", "robe": "#3a302c"},
	"fengjing": {"top": "bun", "tie": INK, "beard": [0.034, 0.013], "collar": "#6b5491"},
	"guanying": {"top": "pony", "tie": RED, "collar": "#a8302c"},
	"jibu": {"top": "bun", "tie": DARK, "beard": [0.016, 0.020], "collar": "#a9813f"},
	"jixin": {"top": "cap", "cap": INK, "beard": [0.120, 0.031], "jaw": 0.012, "collar": "#6d2229"},
	"libi": {"top": "bun", "tie": "#7a3034", "hair": GREY, "beard": [0.040, 0.020], "collar": "#9a9ba0"},
	"lishang": {"top": "cap", "cap": "#343a40", "hair": DARK, "collar": "#6a7d62"},
	"liyiji": {"top": "bun", "tie": "#5f8a5f", "pin": "#8a5a34", "hair": WHITE, "beard": [0.130, 0.021], "collar": "#5f7a5a", "robe": "#7c9273", "size": 1.03},
	"lizuoche": {"top": "cap", "cap": "#6d6f72", "hair": DARK, "beard": [0.150, 0.031], "jaw": 0.012, "collar": "#6c7c8e"},
	"longju": {"top": "bun", "tie": RED, "wild": true, "beard": [0.100, 0.043], "jaw": 0.020, "collar": "#c7a035", "size": 1.08, "mail": "plate", "tone": "#2c1512", "bulk": 0.012},
	"lujia": {"top": "guan", "cap": INK, "knot": true, "beard": [0.020, 0.009], "collar": "#b9d3c2", "robe": "#a9c6b4"},
	"luojia": {"top": "pony", "tie": RED, "beard": [0.022, 0.012], "collar": "#7c5a44"},
	"luwan": {"top": "cap", "cap": INK, "beard": [0.024, 0.022], "collar": "#335b4b"},
	"neishibao": {"top": "cap", "cap": INK, "hair": DARK, "beard": [0.020, 0.010], "collar": "#2c2c30"},
	"shentujia": {"top": "band", "band": RED, "tie": INK, "collar": "#b9b7b0"},
	"shenyang": {"top": "bun", "tie": DARK, "beard": [0.030, 0.013], "collar": "#4f8b8c"},
	"shusuntong": {"top": "guan", "cap": INK, "tall": 0.045, "hair": DARK, "beard": [0.070, 0.021], "collar": "#6b6a6c", "robe": "#565659"},
	"simaxin": {"top": "crown", "tie": GOLD, "down": true, "beard": [0.040, 0.014], "collar": "#2c3d5c"},
	"wangli": {"top": "cap", "cap": INK, "beard": [0.040, 0.013], "collar": "#232326"},
	"wangling": {"top": "cap", "cap": "#5b4030", "hair": GREY, "beard": [0.080, 0.032], "jaw": 0.012, "collar": "#4a3b33", "fur": true},
	"weibao": {"top": "crown", "tie": GOLD, "pin": GOLD, "down": true, "beard": [0.040, 0.012], "collar": "#5a3f7c"},
	"xiahouying": {"top": "cap", "cap": "#6a4a36", "hair": DARK, "beard": [0.060, 0.034], "jaw": 0.013, "collar": "#8a2f30"},
	"xiangbo": {"top": "bun", "tie": "#6d9a86", "hair": GREY, "beard": [0.030, 0.024], "collar": "#c98b3c"},
	"xiaohe": {"top": "guan", "cap": INK, "hair": GREY, "beard": [0.060, 0.018], "collar": "#8396ab", "robe": "#50647f"},
	"zhanger": {"top": "bun", "tie": "#6d9a86", "hair": "#b4b0ac", "beard": [0.080, 0.024], "collar": "#3f2f38"},
	"zhanghan": {"top": "guan", "cap": INK, "tails": true, "hair": GREY, "beard": [0.090, 0.025], "collar": "#1e1d20"},
	"zhangliang": {"top": "bun", "tie": "#6fae8d", "pin": "#9cc7ad", "collar": "#eceae4", "robe": "#c3c6c6"},
	"zhangping": {"top": "bun", "tie": INK, "beard": [0.050, 0.020], "jaw": 0.006, "collar": "#2a2a2d"},
	"zhaoben": {"top": "pony", "tie": "#7a2c33", "beard": [0.040, 0.013], "collar": "#3a3a3e"},
	"zhonglimei": {"top": "cap", "cap": "#6b5350", "beard": [0.090, 0.025], "jaw": 0.008, "collar": "#c08d3a"},
	"zhoubo": {"top": "bun", "tie": INK, "beard": [0.020, 0.018], "jaw": 0.006, "collar": "#6a4d38"},
}


## 망토의 등에 금실로 수놓은 성(姓): 뒤에서 보는 싸움터에서도 누구인지 한눈에 읽힌다(realm.json의 한자 이름 첫 글자)
const CREST := {"liubang": "劉", "xiaohe": "蕭", "zhangliang": "張", "fankuai": "樊", "xiahouying": "夏", "caoshen": "曹", "zhoubo": "周", "guanying": "灌", "lishang": "酈", "liyiji": "酈", "luwan": "盧", "jixin": "紀", "hanxin": "韓", "zhanghan": "章", "zhangping": "章", "zhaoben": "趙", "neishibao": "內", "simaxin": "司", "dongyi": "董", "shenyang": "申", "weibao": "魏", "baizhi": "柏", "fengjing": "馮", "xiangyu": "項", "fanzeng": "范", "longju": "龍", "zhonglimei": "鍾", "jibu": "季", "xiangbo": "項", "chenping": "陳", "fanmu": "范", "libi": "李", "luojia": "駱", "shentujia": "申", "lujia": "陸", "wangling": "王", "shusuntong": "叔", "zhanger": "張", "zhouke": "周", "suihe": "隨", "pengyue": "彭", "yingbu": "英", "kuaitong": "蒯", "lizuoche": "李", "chenyu": "陳", "tianguang": "田", "tianheng": "田", "caojiu": "曹"}


static func crest(id: String) -> String:
	return String(CREST.get(id, ""))


static func has(id: String) -> bool:
	return T.has(id)


static func size(id: String) -> float:
	return float(T.get(id, {}).get("size", 1.0))


## 인형(doll.build)에 섞어 줄 모습
static func of(id: String) -> Dictionary:
	if not T.has(id):
		return {}
	var w: Dictionary = T[id]
	var l := {"face": id, "wear": w}
	if not w.is_empty():
		l["hair"] = Color(String(w.get("hair", BLACK)))
	return l


# ------------------------------------------------------------------ 모양 만들기
const HW := [["DEF-head", 1.0]]
const P_BARE := 6.6        # 무늬 없음
const P_HAIR := 9.0        # 빗질한 머리카락·수염


## 길을 따라 굵기가 바뀌는 끈(수염 · 늘어뜨린 머리 · 깃 · 두건 끈). pts: [[자리, 옆 반지름, 앞뒤 반지름(, 색)], …]
static func rope(M, out: Dictionary, pts: Array, col: Color, pat: float, wfn: Callable, seg := 8, side := Vector3.RIGHT) -> void:
	var start: int = (out["v"] as Array).size()
	for k in pts.size():
		var p: Vector3 = pts[k][0]
		var a: Vector3 = pts[maxi(0, k - 1)][0]
		var b: Vector3 = pts[mini(pts.size() - 1, k + 1)][0]
		var d := (b - a).normalized()
		var u := (side - d * side.dot(d)).normalized()
		var w := d.cross(u)
		var c: Color = pts[k][3] if (pts[k] as Array).size() > 3 else col
		for s in seg + 1:
			var an := TAU * float(s) / float(seg)
			var n := u * sin(an) + w * cos(an)
			M._vert(out, p + u * sin(an) * float(pts[k][1]) + w * cos(an) * float(pts[k][2]), n, c, 0.0, pat, wfn.call(k))
	for k in pts.size() - 1:
		for s in seg:
			var a0 := start + k * (seg + 1) + s
			var b0 := a0 + seg + 1
			out["i"].append_array([a0, a0 + 1, b0, a0 + 1, b0 + 1, b0])


static func _head(_r = 0, _a = 0.0) -> Array:
	return HW


## 머리에서 등으로 이어지는 무게: k = 0 머리 … 1 등
static func _nape(k: float) -> Array:
	return [["DEF-head", 1.0 - k], ["DEF-spine.003", k]] if k > 0.0 else HW


static func add_head(M, out: Dictionary, look: Dictionary) -> void:
	var w: Dictionary = look["wear"]
	var hair: Color = look["hair"]
	var skin: Color = look["skin"]
	var top := String(w.get("top", "bun"))
	var tie := Color(String(w.get("tie", INK)))
	var cap := Color(String(w.get("cap", INK)))
	for sx in [-1.0, 1.0]:
		_ear(M, out, sx, skin)
	# 상투
	var bun := Vector3(0, 1.858, -0.030)
	if top in ["bun", "band", "pony", "crown", "diadem"]:
		var own: bool = top == "bun" and look.get("crowned", false)          # 큰 상투와 비녀는 regalia.gd의 big_knot
		if top != "pony" and not own:
			M._sphere(out, bun, 0.040, hair, 0.0, HW)
			_repat(out, 54, P_HAIR)
		if not own:
			M._tube(out, [[1.846, 0.030, 0.030, -0.030], [1.826, 0.034, 0.034, -0.030]], 12, tie, 0.0, P_BARE, _head, true)
	if top == "diadem" and look.get("crowned", false):
		M._box(out, bun + Vector3(0, 0.008, 0), Vector3(0.158, 0.008, 0.008), Basis(Vector3.UP, 0.12), Color("#9a8458"), 0.0, 5.0, HW)          # 관과 머리띠는 regalia.gd의 king_band
	elif top == "crown" or top == "diadem":
		var g := Color(GOLD) if top == "crown" else Color("#8a6a3a")
		M._tube(out, [[1.892, 0.040, 0.034, -0.030], [1.880, 0.041, 0.036, -0.030], [1.848, 0.037, 0.034, -0.030], [1.838, 0.040, 0.037, -0.030]], 12, g, 0.0, 5.0, _head, true)
		M._box(out, bun + Vector3(0, 0.006, 0), Vector3(0.150, 0.008, 0.008), Basis(Vector3.UP, 0.12), g.lightened(0.2), 0.0, 5.0, HW)
	if w.has("pin") and top != "crown" and not look.get("crowned", false):
		var pin := Color(String(w.pin))
		M._box(out, bun, Vector3(0.170, 0.009, 0.009), Basis(Vector3.UP, 0.25), pin, 0.0, P_BARE, HW)
		M._sphere(out, bun + Basis(Vector3.UP, 0.25) * Vector3(-0.088, 0, 0), 0.010, pin, 0.0, HW)
	if top == "pony":
		rope(M, out, [[Vector3(0, 1.822, -0.034), 0.030, 0.030], [Vector3(0, 1.864, -0.050), 0.026, 0.026], [Vector3(0, 1.890, -0.088), 0.034, 0.030],
			[Vector3(0.006, 1.868, -0.142), 0.036, 0.028], [Vector3(0.014, 1.800, -0.180), 0.034, 0.024], [Vector3(0.020, 1.715, -0.198), 0.028, 0.018],
			[Vector3(0.026, 1.625, -0.202), 0.018, 0.012], [Vector3(0.030, 1.550, -0.198), 0.004, 0.004]], hair, P_HAIR, func(k): return _nape(clampf((k - 4) / 4.0, 0.0, 0.6)))
	if top == "band" or w.has("band"):
		var bc := Color(String(w.get("band", RED)))
		M._tube(out, [[1.768, 0.0950, 0.1185, -0.002], [1.738, 0.0985, 0.1245, -0.001]], 20, bc, 0.0, 0.0, _head, true)
		_tails(M, out, bc, 1.748, 0.17)
	if top == "diadem" and not look.get("crowned", false):
		M._tube(out, [[1.782, 0.0915, 0.1130, -0.002], [1.776, 0.0935, 0.1170, -0.002], [1.750, 0.0945, 0.1215, -0.001], [1.744, 0.0930, 0.1200, -0.001]], 24, Color("#8a6a3a"), 0.0, 5.0, _head, true)
		M._box(out, Vector3(0, 1.768, 0.118), Vector3(0.040, 0.046, 0.010), Basis(Vector3.RIGHT, -0.18), Color("#b08a48"), 0.0, 5.0, HW)
	if w.get("feather", false):
		for sx in [-1.0, 1.0]:
			_feather(M, out, sx)
	if w.has("ribbon"):
		_ribbon(M, out, tie, float(w.ribbon))
	if top == "cap":
		var back := -0.006
		M._tube(out, [[1.8935, 0.004, 0.004, -0.036], [1.889, 0.036, 0.040, -0.034], [1.872, 0.064, 0.074, -0.026], [1.840, 0.086, 0.102, -0.014], [1.800, 0.0945, 0.1165, back], [1.770, 0.0940, 0.1195, -0.003], [1.744, 0.0925, 0.1205, -0.001]], 22, cap, 0.0, 0.0, _head, true)
		M._tube(out, [[1.768, 0.0955, 0.1215, -0.002], [1.742, 0.0945, 0.1225, -0.001]], 22, cap.darkened(0.25).lerp(Color(0.1, 0.1, 0.1), 0.2), 0.0, P_BARE, _head, true)
		M._sphere(out, Vector3(0, 1.752, -0.128), 0.020, cap, 0.0, HW)
		_tails(M, out, cap, 1.752, 0.15)
	if top == "guan":
		guan(M, out, look, cap, Color("#5b4a34"), float(w.get("tall", 0.0)))
		if w.get("knot", false):
			M._sphere(out, Vector3(0, 1.812, -0.138), 0.026, hair, 0.0, HW)
			_repat(out, 54, P_HAIR)
		if w.get("tails", false):
			_tails(M, out, cap, 1.752, 0.15)
	if top == "helm":
		var iron := Color(0.40, 0.41, 0.42)
		M._tube(out, [[1.925, 0.004, 0.004, -0.018], [1.912, 0.020, 0.022, -0.018], [1.892, 0.052, 0.060, -0.018], [1.850, 0.086, 0.103, -0.010], [1.795, 0.0980, 0.1200, -0.004], [1.752, 0.1000, 0.1260, -0.001]], 22, iron, 0.0, 5.0, _head, true)
		M._tube(out, [[1.772, 0.1025, 0.1285, -0.002], [1.744, 0.1025, 0.1295, -0.001]], 22, iron.darkened(0.45), 0.0, 5.0, _head, true)
		for a in 6:      # 투구의 골
			var an := TAU * float(a) / 6.0
			rope(M, out, [[Vector3(sin(an) * 0.020, 1.914, -0.018 + cos(an) * 0.022), 0.003, 0.003], [Vector3(sin(an) * 0.0885, 1.850, -0.010 + cos(an) * 0.1055), 0.004, 0.004], [Vector3(sin(an) * 0.1010, 1.772, -0.002 + cos(an) * 0.1230), 0.004, 0.004]], iron.darkened(0.35), 5.0, _head, 6)
		_hood(M, out, Color(0.13, 0.12, 0.11))
		rope(M, out, [[Vector3(0, 1.915, -0.018), 0.010, 0.010], [Vector3(0, 1.958, -0.024), 0.026, 0.022], [Vector3(0, 1.985, -0.052), 0.030, 0.026], [Vector3(0, 1.975, -0.096), 0.024, 0.022], [Vector3(0, 1.930, -0.128), 0.006, 0.006]], Color(0.16, 0.13, 0.12), P_HAIR, _head)
	if w.get("down", false) or w.get("wild", false):
		_loose(M, out, hair, w.get("wild", false))
	if w.has("beard"):
		_beard(M, out, hair, float(w.beard[0]), float(w.beard[1]), float(w.get("jaw", 0.0)), look.get("chin", Vector3.ZERO))
	if w.get("fur", false):
		_fur(M, out, look)


## 진현관: 머리를 감싼 검은 건 위에 앞이 높고 뒤가 낮은 비스듬한 관을 얹는다. 위에는 세 줄의 대(梁), 비녀로 꿰고 귀 앞으로 끈을 내린다
static func guan(M, out: Dictionary, look: Dictionary, col: Color, line: Color, up := 0.0) -> void:
	var g := Garb.new(M, out, look, 2)
	var hf := func(_p, _a, _r): return HW
	g.loft(Garb.fine([Garb.hoop(1.742, -0.001, 0.0925, 0.1205, 0.1190, 0.8), Garb.hoop(1.772, -0.003, 0.0955, 0.1200, 0.1230), Garb.hoop(1.806, -0.010, 0.0915, 0.1070, 0.1180), Garb.hoop(1.834, -0.020, 0.0750, 0.0840, 0.0980, 1.1),
		Garb.hoop(1.850, -0.026, 0.0440, 0.0500, 0.0580, 1.15), Garb.hoop(1.855, -0.028, 0.0010, 0.0010, 0.0010, 1.15)]), 26, {"col": col, "pat": Garb.P_CLOTH, "w": hf, "us": 0.66})
	g.loft([Garb.hoop(1.772, -0.002, 0.0935, 0.1200, 0.1190, 0.7), Garb.hoop(1.770, -0.002, 0.0985, 0.1250, 0.1255), Garb.hoop(1.738, -0.001, 0.0980, 0.1255, 0.1240), Garb.hoop(1.735, -0.001, 0.0925, 0.1200, 0.1180, 0.6)], 26,
		{"col": col.lightened(0.10), "pat": Garb.P_SILK, "w": hf, "us": 0.66})
	# 앞에서 뒤로 [z, 너비의 반, 밑, 위, 밝기]
	var way := [[0.1310, 0.030, 1.800, 1.905, 0.7], [0.1300, 0.056, 1.790, 1.918, 0.9], [0.1040, 0.062, 1.784, 1.922, 1.0], [0.0550, 0.063, 1.806, 1.906, 1.0], [-0.0050, 0.062, 1.826, 1.884, 1.0], [-0.0650, 0.060, 1.816, 1.861, 1.0], [-0.1180, 0.056, 1.786, 1.838, 0.95], [-0.1330, 0.050, 1.782, 1.826, 0.8], [-0.1340, 0.020, 1.795, 1.812, 0.6]]
	var rings := []
	for e in way:
		var top: float = float(e[3]) + up * smoothstep(-0.13, 0.05, float(e[0]))
		var mid: float = (float(e[2]) + top) * 0.5
		rings.append([Vector3(0, mid, e[0]), Vector3(e[1], 0, 0), Vector3(0, top - mid, 0), Vector3(0, float(e[2]) - mid, 0), e[4]])
	g.loft(rings, 20, {"col": col, "pat": Garb.P_CLOTH, "w": hf, "n": 5.0, "us": 0.3})
	for x in [-0.036, 0.0, 0.036]:
		var bar := []
		for e in way.slice(1, 8):
			var top: float = float(e[3]) + up * smoothstep(-0.13, 0.05, float(e[0]))
			bar.append([Vector3(x, top, e[0]), Vector3(0.0052, 0, 0), Vector3(0, 0.0052, 0), Vector3(0, -0.0052, 0), 1.0])
		g.loft(bar, 6, {"col": line, "pat": Garb.P_GILT, "w": hf})
	M._box(out, Vector3(0, 1.806, -0.036), Vector3(0.215, 0.010, 0.010), Basis(), line.lightened(0.25), 0.0, 5.0, HW)
	for sx in [-1.0, 1.0]:
		rope(M, out, [[Vector3(sx * 0.0985, 1.800, -0.036), 0.004, 0.003], [Vector3(sx * 0.1000, 1.735, -0.012), 0.004, 0.003], [Vector3(sx * 0.0990, 1.640, 0.004), 0.004, 0.003], [Vector3(sx * 0.0920, 1.560, 0.030), 0.004, 0.003], [Vector3(sx * 0.0800, 1.470, 0.085), 0.006, 0.003], [Vector3(sx * 0.0780, 1.400, 0.140), 0.007, 0.003]],
			line.darkened(0.2), P_BARE, func(k): return _nape(clampf((k - 1) / 3.0, 0.0, 1.0)), 6)


## 마지막에 더한 정점 n개의 무늬를 바꾼다
static func _repat(out: Dictionary, n: int, pat: float) -> void:
	var sz: int = (out["p"] as Array).size()
	for i in range(sz - n, sz):
		out["p"][i] = pat


static func _ear(M, out: Dictionary, sx: float, skin: Color, big := 1.0, root := 0.92) -> void:
	var c := Vector3(0, 1.668, -0.004)
	# [바깥 자리, 크기, 어둡기]
	var rings := [[0.066, root, 0.10], [0.0925, 1.0, 0.0], [0.0965, 0.86, 0.0], [0.0930, 0.62, 0.22], [0.0900, 0.05, 0.36]]
	var seg := 12
	var start: int = (out["v"] as Array).size()
	for r in rings.size():
		for s in seg + 1:
			var a := TAU * float(s) / float(seg)
			var drop := 1.0 - 0.28 * maxf(0.0, -cos(a))          # 귓불은 좁게
			var y := cos(a) * 0.031 * float(rings[r][1]) * big
			var z := sin(a) * 0.0185 * float(rings[r][1]) * drop * big
			var p := Vector3(sx * (float(rings[r][0]) + (0.004 if z < -0.00001 else 0.0) * float(rings[r][1])), c.y + y - z * 0.16, c.z + z - y * 0.20)
			var n := Vector3(sx * (0.35 if r == 1 else 1.0), cos(a) * (1.0 if r <= 1 else -0.3), sin(a) * (1.0 if r <= 1 else -0.3))
			M._vert(out, p, n, skin.darkened(float(rings[r][2])), 0.0, P_BARE, HW)
	for r in rings.size() - 1:
		for s in seg:
			var a0 := start + r * (seg + 1) + s
			var b0 := a0 + seg + 1
			out["i"].append_array([a0, b0, a0 + 1, a0 + 1, b0, b0 + 1])


## 뒤로 늘어뜨린 끈 둘
static func _tails(M, out: Dictionary, col: Color, y: float, ln: float) -> void:
	for sx in [-1.0, 1.0]:
		rope(M, out, [[Vector3(sx * 0.004, y, -0.124), 0.008, 0.003], [Vector3(sx * 0.020, y - ln * 0.35, -0.146), 0.017, 0.003], [Vector3(sx * 0.034, y - ln * 0.75, -0.158), 0.019, 0.003], [Vector3(sx * 0.044, y - ln * 1.05, -0.160), 0.016, 0.002]],
			col, 0.0, func(k): return _nape(k * 0.16), 6)


## 상투 끈의 긴 자락 둘: 상투 밑에서 매듭져 뒤로 흘러내린다(초상의 붉은 끈). 등만 보이는 싸움에서도 누구인지 알게
static func _ribbon(M, out: Dictionary, col: Color, ln: float) -> void:
	M._sphere(out, Vector3(0, 1.838, -0.066), 0.015, col, 0.0, HW)
	for sx in [-1.0, 1.0]:
		var pts := []
		for k in 9:
			var t := float(k) / 8.0
			var z := -0.064 - 0.100 * sin(minf(1.0, t * 2.0) * PI * 0.5) - 0.034 * t * (1.0 + sin(t * 7.0 + sx * 0.9))
			pts.append([Vector3(sx * (0.006 + 0.060 * t + 0.010 * sin(t * 5.0)), 1.842 - ln * t * (1.0 - 0.10 * sx), z), 0.010 + 0.014 * sin(PI * minf(0.62, 0.10 + t * 0.6)), 0.0030])
		rope(M, out, pts, col, 0.0, func(k): return _nape(clampf((k - 3) / 5.0, 0.0, 0.7)), 6)


## 꿩 깃: 상투 끈에 꽂아 뒤로 휜다(마디 무늬)
static func _feather(M, out: Dictionary, sx: float) -> void:
	var p := Vector3(sx * 0.026, 1.842, -0.044)
	var ang := -0.10
	var pts := []
	for k in 13:
		var t := float(k) / 12.0
		var b := Basis(Vector3.FORWARD, sx * 0.13) * Basis(Vector3.RIGHT, ang)
		var bar := 0.0 if k % 2 == 0 else 0.45
		var col := Color("#3a2a1c").lerp(Color("#d8bd7c"), t * t).darkened(bar * (1.0 - t * 0.6))
		pts.append([p, 0.0045 + 0.011 * sin(PI * minf(1.0, 0.12 + t * 0.92)), 0.0025, col])
		p += (b * Vector3.UP) * 0.044
		ang -= 0.075 + t * 0.075
	rope(M, out, pts, Color.WHITE, P_BARE, _head, 6)


## 투구 아래 목덜미를 덮는 드림(앞은 트임)
static func _hood(M, out: Dictionary, col: Color) -> void:
	var start: int = (out["v"] as Array).size()
	var seg := 14
	var rows := [[1.752, 0.100, 0.122], [1.690, 0.110, 0.130], [1.620, 0.126, 0.146]]
	for r in rows.size():
		for s in seg + 1:
			var a := lerpf(1.35, TAU - 1.35, float(s) / float(seg))
			M._vert(out, Vector3(sin(a) * float(rows[r][1]), rows[r][0], -0.004 + cos(a) * float(rows[r][2])), Vector3(sin(a), 0.1, cos(a)), col, 0.0, 1.0, _nape(0.0 if r < 2 else 0.25))
	for r in rows.size() - 1:
		for s in seg:
			var a0 := start + r * (seg + 1) + s
			var b0 := a0 + seg + 1
			out["i"].append_array([a0, a0 + 1, b0, a0 + 1, b0 + 1, b0])


## 등으로 내린 머리 / 흩날리는 머리
static func _loose(M, out: Dictionary, hair: Color, wild: bool) -> void:
	var n := 7 if wild else 5
	for i in n:
		var f := (float(i) / float(n - 1) - 0.5) * 2.0
		var out_k := 1.0 + (0.35 * absf(sin(i * 2.4)) if wild else 0.0)
		var ln := (0.20 + 0.07 * absf(sin(i * 3.1))) if wild else 0.27
		rope(M, out, [[Vector3(f * 0.066, 1.700, -0.074 + absf(f) * 0.032), 0.022, 0.018], [Vector3(f * 0.074 * out_k, 1.630, -0.106 * out_k + absf(f) * 0.030), 0.024, 0.017],
			[Vector3(f * 0.088 * out_k, 1.630 - ln * 0.5, -0.142 * out_k + absf(f) * 0.034), 0.022, 0.012], [Vector3(f * 0.098 * out_k, 1.630 - ln, -0.158 * out_k + absf(f) * 0.034), 0.005, 0.004]],
			hair, P_HAIR, func(k): return _nape([0.0, 0.25, 0.75, 1.0][k]), 7)


static func _beard(M, out: Dictionary, hair: Color, ln: float, wd: float, jaw: float, chin: Vector3) -> void:
	if jaw > 0.0:
		for sx in [-1.0, 1.0]:
			# 턱의 수염 두께만. 귀 앞에서 턱까지의 올은 face3d.gdshader가 살 위에 그린다
			rope(M, out, [[Vector3(sx * 0.0700, 1.606, 0.034), 0.001, 0.002], [Vector3(sx * 0.0560, 1.578, 0.060) + chin * 0.4, jaw * 0.55, jaw * 0.6],
				[Vector3(sx * 0.0330, 1.559, 0.084) + chin * 0.8, jaw * 0.85, jaw * 0.85], [Vector3(0.0, 1.550, 0.095) + chin, jaw, jaw]], hair, P_HAIR, _head, 7, Vector3(1, 0, 0.3))
	if ln <= 0.0:
		return
	var pts := [[Vector3(0, 1.572, 0.101) + chin, wd * 0.55, 0.010]]
	for k in 5:
		var t := float(k) / 4.0
		pts.append([chin + Vector3(0, 1.556 - ln * t, 0.102 + minf(0.030, ln * 0.35) * sin(t * 1.9)), maxf(0.0015, wd * (1.0 - pow(t, 1.8))), maxf(0.0015, (0.011 + wd * 0.28) * (1.0 - pow(t, 1.7)))])
	rope(M, out, pts, hair, P_HAIR, _head, 9)


## 털 깃(보통 옷깃은 body.gdshader의 lapel이 점마다 그린다)
static func _fur(M, out: Dictionary, look: Dictionary) -> void:
	var col := Color(String(look["wear"].get("collar", "#4a3b33")))
	var wf := func(r, _a): return [["DEF-neck", 0.4 if r <= 1 else 0.1], ["DEF-spine.003", 0.6 if r <= 1 else 0.9]]
	M._tube(out, [[1.572, 0.092, 0.080, -0.046], [1.562, 0.128, 0.108, -0.048], [1.532, 0.176, 0.140, -0.046], [1.496, 0.196, 0.160, -0.040], [1.462, 0.186, 0.158, -0.036], [1.446, 0.164, 0.146, -0.036]], 24, col, 0.0, 10.0, wf, true)
