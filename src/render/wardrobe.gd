extends RefCounted
## 초상에 나온 사람마다의 머리와 옷깃: 입체 얼굴(face3d.gd)을 붙이는 영웅·동료·적장이 초상과 같은 사람으로 보이게 한다.
## 병사의 머리와 투구는 garb.gd, 이름 없는 장수의 투구와 관은 regalia.gd가 씌운다.
## mail: 갑옷의 짜임(scale 비늘 · plate 찰갑) · tone 옻칠한 빛 · bulk 어깨 갑옷의 품 · sash 허리띠(regalia.gd)
## top: bun 상투 · crown 작은 금관 · pony 높이 묶어 늘어뜨림 · cap 두건(뒤로 끈 둘) · guan 문관의 관 · helm 투구 · band 이마띠 · diadem 항우의 머리띠와 관
##      drum 높은 통관(tall 높이를 더함) · kingcap 쇠관을 두른 제후의 관 · furhat 털모자(brim 털의 빛) · straw 삿갓 · crop 짧게 깎은 머리 · cap에 knob이 있으면 두건 위로 상투가 솟는다
## 투구(helm): iron 쇠의 빛 · plume 술의 빛 · brim 털을 두른 빛 · horns 뿔 · cheek 볼 가리개
## lady: 여인(lady.gd의 차림) · hem 옷단 · sash 허리띠 · ribbon 머리끈 · high 높이 얹은 머리 · plain 수수한 비녀 하나만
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
	"hanxin": {"top": "bun", "tie": RED, "knotted": true, "ribbon": 0.40, "beard": [0.016, 0.009], "collar": "#6d1c22", "mail": "plate", "lace": "row", "long": 0.60, "short": 0.86, "cols": 32.0, "rim": "stud", "jade": 0.62,
		"lone": 0.262, "crossed": "#ddd3bd", "piping": "#5f8674", "sash": "#4f7567", "tails": 0.66, "hem": 0.36, "tassel": "#3f6659"},          # 글과 무예를 겸한 사람: 가벼운 어깨, 갑옷 위로 여민 상아빛 깃, 옥색 띠
	"xiangyu": {"top": "diadem", "tie": "#6b4b2a", "wild": true, "beard": [0.072, 0.030], "jaw": 0.012, "collar": INK, "sash": "#1f4650", "mail": "plate", "long": 0.80, "low": 0.70, "rim": "stud", "jade": 0.44, "beast": true, "bulk": 0.036},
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
	"fankuai": {"top": "helm", "plume": "#29211f", "down": true, "beard": [0.100, 0.044], "jaw": 0.018, "collar": "#8f2a2a", "size": 1.07, "mail": "plate", "tone": "#3b3a3a", "bulk": 0.012},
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
	# 초야와 여러 나라의 사람들(data/guests.json, 12/31): 초상 109장을 보고 적음
	"hanwangxin": {"top": "cap", "knob": true, "cap": INK, "beard": [0.030, 0.013], "collar": "#6d1c2c"},
	"zhouchang": {"top": "drum", "cap": INK, "beard": [0.060, 0.034], "jaw": 0.014, "collar": "#4a4a4c"},
	"zhangcang": {"top": "cap", "cap": INK, "beard": [0.050, 0.014], "collar": "#54434f", "robe": "#65525f", "size": 1.06},
	"renao": {"top": "cap", "cap": "#7a5440", "hair": DARK, "beard": [0.044, 0.030], "jaw": 0.010, "collar": "#2f3d63"},
	"fukuan": {"top": "cap", "knob": true, "cap": INK, "tie": RED, "collar": "#66804c"},
	"jinxi": {"top": "band", "band": RED, "tie": RED, "wild": true, "beard": [0.026, 0.012], "collar": "#7a2236"},
	"zhouxie": {"top": "cap", "cap": INK, "collar": "#7c2638"},
	"xueou": {"top": "helm", "cheek": true, "iron": "#4b4340", "beard": [0.026, 0.024], "jaw": 0.008, "collar": "#7d7f86"},
	"wangxi": {"top": "bun", "tie": RED, "beard": [0.030, 0.026], "jaw": 0.010, "collar": "#9a4a2c"},
	"jicheng": {"top": "cap", "cap": "#3c3f45", "beard": [0.012, 0.007], "collar": "#2f416a"},
	"zhouzao": {"top": "cap", "cap": "#a3322f", "beard": [0.034, 0.016], "jaw": 0.006, "collar": "#34343a"},
	"chaiwu": {"top": "helm", "iron": "#2c2c2f", "hair": "#b4b0ac", "beard": [0.150, 0.034], "jaw": 0.012, "collar": "#4a3a34"},
	"kongjiangjun": {"top": "helm", "cheek": true, "iron": "#5b5c5f", "beard": [0.044, 0.028], "jaw": 0.010, "collar": "#6a7348"},
	"feijiangjun": {"top": "helm", "cheek": true, "iron": "#55565a", "plume": "#b03a35", "collar": "#7c2630"},
	"liujia": {"top": "bun", "tie": RED, "beard": [0.050, 0.034], "jaw": 0.013, "collar": "#6d1f2c"},
	"liujiao": {"top": "cap", "cap": "#3a4048", "collar": "#7f9aa8", "robe": "#a4bfc9"},
	"liuzhong": {"top": "straw", "hair": "#cfcac2", "beard": [0.040, 0.026], "jaw": 0.012, "collar": "#b9b5ad"},
	"lvze": {"top": "helm", "iron": "#2a2a2d", "beard": [0.120, 0.038], "jaw": 0.014, "collar": "#5f4576"},
	"shenyiji": {"top": "cap", "cap": INK, "collar": "#6c7a68", "robe": "#8b9a84"},
	"yongchi": {"top": "bun", "tie": "#8a6a3a", "beard": [0.120, 0.034], "jaw": 0.014, "collar": "#2a2a2d"},
	"zhengzhong": {"top": "cap", "cap": INK, "hair": GREY, "beard": [0.060, 0.011], "collar": "#4a5a6e", "robe": "#5f7186"},
	"weiwuzhi": {"top": "cap", "knob": true, "cap": "#6b5146", "hair": DARK, "beard": [0.060, 0.026], "jaw": 0.010, "collar": "#96632a", "robe": "#b9792f"},
	"chenxi": {"top": "band", "band": GOLD, "tie": RED, "beard": [0.050, 0.024], "jaw": 0.008, "collar": "#a8471f"},
	"conggong": {"top": "helm", "cheek": true, "iron": "#2f2f33", "beard": [0.040, 0.024], "jaw": 0.010, "collar": "#85888a"},
	"yuansheng": {"top": "bun", "tie": "#7a5a44", "pin": "#6b4a34", "hair": "#b9b5b0", "beard": [0.140, 0.028], "collar": "#3a4f6a", "robe": "#4a6383"},
	"hougong": {"top": "guan", "cap": INK, "knot": true, "hair": WHITE, "beard": [0.150, 0.016], "collar": "#264a48", "robe": "#2f5a57"},
	"donggong": {"top": "cap", "cap": "#dedbd4", "hair": WHITE, "beard": [0.130, 0.036], "jaw": 0.012, "collar": "#8d8c89", "robe": "#a6a5a2"},
	"lvmatong": {"top": "cap", "knob": true, "tie": RED, "cap": "#26272b", "beard": [0.030, 0.022], "jaw": 0.007, "collar": "#2d5a5c"},
	"yangxi": {"top": "cap", "knob": true, "cap": "#2b2b30", "wild": true, "collar": "#6d5546"},
	"loujing": {"top": "bun", "tie": "#3a2c26", "beard": [0.044, 0.032], "jaw": 0.013, "collar": "#7c7a76", "fur": true, "robe": "#a8a49c"},
	"baosheng": {"top": "cap", "cap": "#76777a", "hair": GREY, "beard": [0.100, 0.024], "jaw": 0.008, "collar": "#5a4e48", "robe": "#6f625a"},
	"zhaoping": {"top": "bun", "tie": "#8a8680", "hair": WHITE, "beard": [0.080, 0.024], "collar": "#4a4a4c", "robe": "#a2a09c"},
	"shifen": {"top": "bun", "tie": "#6b6f78", "collar": "#66727f", "robe": "#7c8698"},
	"lvchen": {"top": "cap", "cap": "#2f5f66", "beard": [0.040, 0.022], "jaw": 0.009, "collar": "#3b6c6b"},
	"boji": {"lady": true, "robe": "#8fa98c", "hem": "#4f6a56", "sash": "#cfc7ab", "ribbon": "#8a5a3a"},
	"qiji": {"lady": true, "robe": "#d58f82", "hem": "#8f4a50", "sash": "#b5b1ad", "ribbon": "#e0a9b4", "high": true},
	"guanfuren": {"lady": true, "robe": "#74619a", "hem": "#38304e", "sash": "#9a97a8", "ribbon": "#4f8a78", "high": true},
	"zhaozier": {"lady": true, "robe": "#c9694f", "hem": "#6f2f28", "sash": "#8a8c90", "ribbon": RED},
	"lvxu": {"lady": true, "robe": "#5a2432", "hem": "#231c20", "sash": "#3a3438", "ribbon": GOLD, "high": true},
	"wangao": {"lady": true, "robe": "#8b8a88", "hem": "#5a4636", "sash": "#8a6344", "ribbon": "#cdbf9d", "hair": "#a09c98", "high": true, "plain": true},
	"tangshan": {"lady": true, "robe": "#2f4468", "hem": "#1c2230", "sash": "#20242c", "ribbon": "#d3b13f"},
	"xufu": {"lady": true, "robe": "#5a525a", "hem": "#2f2b30", "sash": "#3c363c", "ribbon": "#8a5a34", "hair": "#aeaaa6", "plain": true},
	"xiangzhuang": {"top": "bun", "tie": DARK, "down": true, "collar": "#1f1e21"},
	"xiangtuo": {"top": "helm", "iron": "#5c5344", "beard": [0.060, 0.028], "jaw": 0.009, "collar": "#2f4a3c"},
	"xiangsheng": {"top": "helm", "iron": "#3a3d3f", "beard": [0.066, 0.034], "jaw": 0.012, "collar": "#2c4f49"},
	"huanchu": {"top": "pony", "tie": "#4a3a2e", "feather": true, "beard": [0.040, 0.026], "jaw": 0.011, "collar": "#3b3936", "fur": true},
	"xiaogongjiao": {"top": "helm", "cheek": true, "iron": "#6a6b6c", "hair": "#c4c0ba", "beard": [0.060, 0.034], "jaw": 0.012, "collar": "#8a8782"},
	"zhouyin": {"top": "drum", "cap": INK, "tall": 0.035, "beard": [0.056, 0.028], "jaw": 0.009, "collar": "#8a7436"},
	"zhoulan": {"top": "helm", "iron": "#4a4b4e", "beard": [0.030, 0.014], "collar": "#8b938c"},
	"dinggong": {"top": "helm", "iron": "#3c3d42", "plume": "#2a2a2c", "hair": GREY, "beard": [0.074, 0.026], "jaw": 0.008, "collar": "#2b3d57"},
	"zhengchang": {"top": "drum", "cap": INK, "tall": -0.020, "hair": GREY, "beard": [0.100, 0.034], "jaw": 0.010, "collar": "#3e5540"},
	"wushe": {"top": "cap", "knob": true, "cap": INK, "beard": [0.056, 0.022], "jaw": 0.007, "collar": "#417a72", "robe": "#5fa394"},
	"pujiangjun": {"top": "helm", "iron": "#4b4b4d", "beard": [0.040, 0.026], "jaw": 0.010, "collar": "#3b3b3e"},
	"liji": {"top": "cap", "knob": true, "cap": INK, "beard": [0.014, 0.010], "collar": "#6f6a48"},
	"zhengjun": {"top": "cap", "cap": INK, "hair": GREY, "beard": [0.140, 0.036], "jaw": 0.012, "collar": "#2f5a4c"},
	"jixinx": {"top": "band", "band": "#7c2a35", "tie": "#7c2a35", "beard": [0.022, 0.014], "jaw": 0.005, "collar": "#4b4b50"},
	"caoqiu": {"top": "bun", "tie": "#c9692a", "ribbon": 0.30, "collar": "#8a4a20", "robe": "#c56a24"},
	"wangwu": {"top": "helm", "iron": "#55565a", "plume": "#b58a4a", "wild": true, "beard": [0.018, 0.014], "collar": "#a98d45"},
	"chenying": {"top": "drum", "cap": INK, "beard": [0.034, 0.028], "jaw": 0.010, "collar": "#8f8e8a"},
	"xuegong": {"top": "drum", "cap": "#26262b", "hair": GREY, "beard": [0.120, 0.030], "jaw": 0.008, "collar": "#4c3c56", "robe": "#5e4a66"},
	"gongao": {"top": "kingcap", "cap": "#26272c", "hair": "#b4b0ac", "beard": [0.120, 0.028], "jaw": 0.008, "collar": "#2c3650"},
	"gongwei": {"top": "crown", "tie": GOLD, "pin": GOLD, "collar": "#2f4a80"},
	"wurui": {"top": "cap", "cap": "#2f4f8f", "hair": WHITE, "beard": [0.160, 0.044], "jaw": 0.014, "collar": "#3f6a4c"},
	"meixuan": {"top": "bun", "tie": "#8a3a44", "beard": [0.010, 0.007], "collar": "#7f7a86", "tone": "#6f6a56"},
	"wuzhu": {"top": "crop", "hair": "#4a4744", "beard": [0.040, 0.024], "jaw": 0.008, "collar": "#8d8c88"},
	"zhujian": {"top": "cap", "cap": INK, "beard": [0.044, 0.020], "jaw": 0.005, "collar": "#8f8c86", "robe": "#d4d2cc"},
	"tianrong": {"top": "helm", "iron": "#3b3b3e", "plume": "#c9a23a", "beard": [0.086, 0.036], "jaw": 0.014, "collar": "#b79a35"},
	"tiandu": {"top": "crown", "tie": GOLD, "pin": GOLD, "beard": [0.026, 0.014], "collar": "#cf7e38"},
	"tianan": {"top": "kingcap", "cap": "#3a3a3c", "beard": [0.050, 0.014], "collar": "#a98f4c"},
	"tianji": {"top": "helm", "cheek": true, "iron": "#4c2a2b", "hair": "#6f6b68", "beard": [0.100, 0.042], "jaw": 0.018, "collar": "#a99a80"},
	"huawushang": {"top": "band", "band": "#dcd8ce", "tie": "#c9c4b8", "beard": [0.050, 0.026], "jaw": 0.010, "collar": "#8a5a30"},
	"daojian": {"top": "cap", "cap": "#2f8a86", "beard": [0.080, 0.032], "jaw": 0.012, "collar": "#8d8a84", "fur": true, "robe": "#5e86a4"},
	"yangqing": {"top": "cap", "cap": "#76797b", "beard": [0.060, 0.022], "jaw": 0.007, "collar": "#566e54", "robe": "#6c8466"},
	"anqisheng": {"top": "bun", "tie": "#c9c4bb", "down": true, "hair": WHITE, "beard": [0.130, 0.034], "jaw": 0.012, "collar": "#5f87a0", "robe": "#7ea3ba"},
	"liangshijun": {"top": "bun", "tie": "#5a4a3a", "wild": true, "hair": DARK, "beard": [0.060, 0.026], "jaw": 0.010, "collar": "#65503c", "robe": "#7d6249"},
	"gaigong": {"top": "bun", "tie": "#9a958c", "pin": "#5a4030", "hair": WHITE, "beard": [0.140, 0.038], "jaw": 0.012, "collar": "#a8a59e", "robe": "#d2cfc8"},
	"tianhe": {"top": "drum", "cap": "#34343a", "hair": GREY, "beard": [0.066, 0.026], "jaw": 0.008, "collar": "#574d48", "robe": "#6c605a"},
	"fusheng": {"top": "cap", "cap": INK, "hair": WHITE, "beard": [0.090, 0.018], "collar": "#5f5852", "robe": "#857d76"},
	"zhaoxie": {"top": "kingcap", "cap": "#3a3b40", "hair": DARK, "beard": [0.060, 0.022], "jaw": 0.005, "collar": "#5e2a36"},
	"zhangao": {"top": "bun", "tie": "#b9d3b4", "beard": [0.010, 0.006], "collar": "#9c6470"},
	"guangao": {"top": "cap", "cap": "#222226", "hair": WHITE, "beard": [0.180, 0.044], "jaw": 0.016, "collar": "#6a3542"},
	"xiayue": {"top": "furhat", "cap": "#5a5e66", "brim": "#8d8f93", "beard": [0.070, 0.036], "jaw": 0.013, "collar": "#8d82a6"},
	"liliang": {"top": "cap", "cap": "#4b4b49", "hair": "#b4b0ac", "beard": [0.030, 0.030], "jaw": 0.010, "collar": "#5a5a58"},
	"gangong": {"top": "drum", "cap": INK, "tall": 0.020, "hair": WHITE, "beard": [0.130, 0.028], "jaw": 0.008, "collar": "#1d254a", "robe": "#26305a"},
	"tianshu": {"top": "crop", "hair": "#5a5653", "beard": [0.022, 0.014], "collar": "#7a6252"},
	"mengshu": {"top": "bun", "tie": "#7c5a44", "ribbon": 0.34, "hair": DARK, "beard": [0.060, 0.036], "jaw": 0.012, "collar": "#8a6a50"},
	"simaang": {"top": "helm", "iron": "#3a3b3e", "horns": true, "hair": WHITE, "beard": [0.040, 0.014], "collar": "#6d4f82"},
	"zangtu": {"top": "helm", "iron": "#3a3b3e", "brim": "#8d8f93", "hair": "#6d6a68", "beard": [0.084, 0.042], "jaw": 0.018, "collar": "#2c3a58"},
	"luanbu": {"top": "cap", "cap": "#26262a", "beard": [0.032, 0.020], "jaw": 0.006, "collar": "#54413a"},
	"wanghuang": {"top": "furhat", "cap": "#8b8a88", "brim": "#b4b1ac", "beard": [0.020, 0.012], "collar": "#a09d98", "fur": true},
	"manqiuchen": {"top": "furhat", "cap": "#5f6164", "brim": "#6d6b68", "collar": "#a5a5a2"},
	"shengong": {"top": "cap", "cap": INK, "beard": [0.016, 0.008], "collar": "#7e8082", "robe": "#9fa1a2"},
	"fuqiubo": {"top": "cap", "cap": "#7c7d7f", "hair": WHITE, "beard": [0.180, 0.042], "jaw": 0.014, "collar": "#7f7f7d", "robe": "#a3a3a0"},
	"musheng": {"top": "cap", "cap": "#a7abb0", "hair": DARK, "beard": [0.050, 0.014], "collar": "#bfae72", "robe": "#c7c3b3"},
	"liangsheng": {"top": "drum", "cap": INK, "tall": -0.010, "hair": WHITE, "beard": [0.110, 0.022], "collar": "#8f8f8d", "robe": "#c4c2bd"},
	"zhishi": {"top": "cap", "cap": "#232327", "hair": GREY, "beard": [0.040, 0.020], "jaw": 0.006, "collar": "#4a2029", "robe": "#5f2b36"},
	"zhujia": {"top": "bun", "tie": "#b08a54", "hair": "#b4b0ac", "beard": [0.080, 0.030], "jaw": 0.010, "collar": "#7c6450"},
	"tianzhong": {"top": "band", "band": "#2f8a80", "tie": "#2f8a80", "wild": true, "collar": "#3c3c42"},
	"zhuoshi": {"top": "bun", "tie": RED, "beard": [0.044, 0.028], "jaw": 0.012, "collar": "#5a2634", "robe": "#7c3346"},
	"chengzheng": {"top": "cap", "cap": "#6b4a38", "beard": [0.020, 0.013], "collar": "#a0443a", "robe": "#bab8b2"},
	"kongshi": {"top": "bun", "tie": GOLD, "beard": [0.080, 0.022], "jaw": 0.006, "collar": "#b8963e", "robe": "#a8798a"},
	"bingshi": {"top": "bun", "tie": "#5a5a5c", "beard": [0.060, 0.022], "jaw": 0.007, "collar": "#7c7c80", "robe": "#a3a2a4"},
	"shishi": {"top": "cap", "cap": "#7a6c50", "beard": [0.030, 0.020], "jaw": 0.006, "collar": "#7a3c48", "robe": "#6f4a3e"},
	"qiaoyao": {"top": "bun", "tie": "#a07048", "wild": true, "beard": [0.060, 0.038], "jaw": 0.014, "collar": "#8d8a86", "fur": true},
	"renshi": {"top": "bun", "tie": "#8a6a44", "hair": "#9c9894", "beard": [0.018, 0.020], "jaw": 0.005, "collar": "#8f8b82", "robe": "#b5b1a8"},
	"zhangfu": {"top": "cap", "cap": "#3a3a3c", "hair": WHITE, "beard": [0.080, 0.032], "jaw": 0.010, "collar": "#3c3a39", "fur": true, "robe": "#8a4a48"},
	"chenhui": {"top": "cap", "cap": "#6a4a36", "beard": [0.034, 0.022], "jaw": 0.006, "collar": "#566346", "robe": "#6f7c58"},
	"nanyangyi": {"top": "cap", "cap": INK, "hair": GREY, "beard": [0.120, 0.028], "jaw": 0.009, "collar": "#4c4c50"},
	"shangshan": {"top": "bun", "tie": "#9a7a54", "pin": "#8a5a34", "hair": WHITE, "beard": [0.170, 0.034], "jaw": 0.010, "collar": "#85858a", "robe": "#a5a5a4"},
}


## 망토의 등에 금실로 수놓은 성(姓): 뒤에서 보는 싸움터에서도 누구인지 한눈에 읽힌다(realm.json의 한자 이름 첫 글자)
const CREST := {"liubang": "劉", "xiaohe": "蕭", "zhangliang": "張", "fankuai": "樊", "xiahouying": "夏", "caoshen": "曹", "zhoubo": "周", "guanying": "灌", "lishang": "酈", "liyiji": "酈", "luwan": "盧", "jixin": "紀", "hanxin": "韓", "zhanghan": "章", "zhangping": "章", "zhaoben": "趙", "neishibao": "內", "simaxin": "司", "dongyi": "董", "shenyang": "申", "weibao": "魏", "baizhi": "柏", "fengjing": "馮", "xiangyu": "項", "fanzeng": "范", "longju": "龍", "zhonglimei": "鍾", "jibu": "季", "xiangbo": "項", "chenping": "陳", "fanmu": "范", "libi": "李", "luojia": "駱", "shentujia": "申", "lujia": "陸", "wangling": "王", "shusuntong": "叔", "zhanger": "張", "zhouke": "周", "suihe": "隨", "pengyue": "彭", "yingbu": "英", "kuaitong": "蒯", "lizuoche": "李", "chenyu": "陳", "tianguang": "田", "tianheng": "田", "caojiu": "曹",
	"hanwangxin": "韓", "zhouchang": "周", "zhangcang": "張", "renao": "任", "fukuan": "傅", "jinxi": "靳", "zhouxie": "周", "xueou": "薛", "wangxi": "王", "jicheng": "紀", "zhouzao": "周", "chaiwu": "柴", "kongjiangjun": "孔", "feijiangjun": "費", "liujia": "劉", "liujiao": "劉", "liuzhong": "劉", "lvze": "呂", "shenyiji": "審", "yongchi": "雍", "zhengzhong": "鄭", "weiwuzhi": "魏", "chenxi": "陳", "conggong": "樅", "yuansheng": "袁", "hougong": "侯", "donggong": "董", "lvmatong": "呂", "yangxi": "楊", "loujing": "婁", "baosheng": "鮑", "zhaoping": "召", "shifen": "石", "lvchen": "呂", "boji": "薄", "qiji": "戚", "guanfuren": "管", "zhaozier": "趙", "lvxu": "呂", "wangao": "王", "tangshan": "唐", "xufu": "許", "xiangzhuang": "項", "xiangtuo": "項", "xiangsheng": "項", "huanchu": "桓", "xiaogongjiao": "蕭", "zhouyin": "周", "zhoulan": "周", "dinggong": "丁", "zhengchang": "鄭", "wushe": "武", "pujiangjun": "蒲", "liji": "利", "zhengjun": "鄭", "jixinx": "季", "caoqiu": "曹", "wangwu": "王", "chenying": "陳", "xuegong": "薛", "gongao": "共", "gongwei": "共", "wurui": "吳", "meixuan": "梅", "wuzhu": "無", "zhujian": "朱", "tianrong": "田", "tiandu": "田", "tianan": "田", "tianji": "田", "huawushang": "華", "daojian": "刀", "yangqing": "陽", "anqisheng": "安", "liangshijun": "梁", "gaigong": "蓋", "tianhe": "田", "fusheng": "伏", "zhaoxie": "趙", "zhangao": "張", "guangao": "貫", "xiayue": "夏", "liliang": "李", "gangong": "甘", "tianshu": "田", "mengshu": "孟", "simaang": "司", "zangtu": "臧", "luanbu": "欒", "wanghuang": "王", "manqiuchen": "曼", "shengong": "申", "fuqiubo": "浮", "musheng": "穆", "liangsheng": "魯", "zhishi": "制", "zhujia": "朱", "tianzhong": "田", "zhuoshi": "卓", "chengzheng": "程", "kongshi": "孔", "bingshi": "邴", "shishi": "師", "qiaoyao": "橋", "renshi": "任", "zhangfu": "張", "chenhui": "陳", "nanyangyi": "齮", "shangshan": "商"}


static func crest(id: String) -> String:
	return String(CREST.get(id, ""))


static func lady(id: String) -> bool:
	return bool((T.get(id, {}) as Dictionary).get("lady", false))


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
	if w.get("lady", false):
		l.merge({"lady": true, "armored": false, "cape": null, "cloth": Color(String(w.robe)), "hem": Color(String(w.hem)), "inner": Color("#d8d1c2"),
			"sash": Color(String(w.sash)), "ribbon": Color(String(w.ribbon)), "jade": Color("#7fb493")})
	return l


## 싸움터에 서는 차림: 얼굴과 머리를 초상대로 씌우고, 문사는 갑옷 없이 초상의 긴 옷을 입힌다(띠와 소맷부리만 제 편의 빛 side)
static func suit(look: Dictionary, id: String, scholar: bool, side: Color) -> void:
	look.merge(of(id), true)
	if scholar and has(id) and not lady(id):
		look.merge({"cloth": Color(String(T[id].get("robe", "#8a8a86"))), "trim": side, "cape": null, "long": true, "armored": false}, true)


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
	var leaf: Array = load("res://src/render/face3d.gd").ear(String(look.get("face", "")))
	for sx in [-1.0, 1.0]:
		if leaf.is_empty():
			_ear(M, out, sx, skin)
		else:
			_ear_leaf(M, out, sx, skin, leaf)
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
		# 머리를 감싼 두건: 정수리는 뒤로 처지고 앞은 한 겹 접어 올린다
		M._tube(out, [[1.8745, 0.004, 0.004, -0.062], [1.872, 0.032, 0.034, -0.060], [1.860, 0.063, 0.071, -0.046], [1.834, 0.0875, 0.1040, -0.024], [1.802, 0.0950, 0.1170, -0.009], [1.772, 0.0940, 0.1195, -0.003], [1.744, 0.0925, 0.1205, -0.001]], 22, cap, 0.0, 0.0, _head, true)
		var fold := cap.lightened(0.09)
		M._tube(out, [[1.792, 0.0945, 0.1180, -0.006], [1.795, 0.0985, 0.1225, -0.005], [1.782, 0.1000, 0.1250, -0.004], [1.750, 0.0985, 0.1260, -0.002], [1.741, 0.0940, 0.1220, -0.001]], 22, fold, 0.0, 0.0, _head, true)
		M._sphere(out, Vector3(0, 1.752, -0.128), 0.020, cap, 0.0, HW)
		_tails(M, out, cap, 1.752, 0.15)
		if w.get("knob", false):          # 두건 위로 솟은 상투
			M._sphere(out, Vector3(0, 1.898, -0.058), 0.034, hair, 0.0, HW)
			_repat(out, 54, P_HAIR)
			M._tube(out, [[1.884, 0.027, 0.027, -0.058], [1.866, 0.036, 0.038, -0.056]], 12, tie, 0.0, P_BARE, _head, true)
	if top == "guan":
		guan(M, out, look, cap, Color("#5b4a34"), float(w.get("tall", 0.0)))
		if w.get("knot", false):
			M._sphere(out, Vector3(0, 1.812, -0.138), 0.026, hair, 0.0, HW)
			_repat(out, 54, P_HAIR)
		if w.get("tails", false):
			_tails(M, out, cap, 1.752, 0.15)
	if top == "crop":          # 짧게 깎은 머리: 머리통을 따라 둥글게
		M._tube(out, [[1.8490, 0.004, 0.004, -0.034], [1.8460, 0.034, 0.038, -0.033], [1.8330, 0.063, 0.074, -0.028], [1.8080, 0.0840, 0.1020, -0.018], [1.7800, 0.0915, 0.1140, -0.010], [1.7580, 0.0905, 0.1130, -0.010]], 22, hair.lightened(0.16), 0.0, P_HAIR, _head, false)
	if top == "drum":
		var up := 1.895 + float(w.get("tall", 0.0))
		M._tube(out, [[up + 0.0005, 0.004, 0.004, -0.014], [up, 0.0880, 0.1040, -0.014], [up - 0.010, 0.0945, 0.1110, -0.013], [1.806, 0.0935, 0.1140, -0.006], [1.770, 0.0940, 0.1195, -0.003], [1.744, 0.0925, 0.1205, -0.001]], 24, cap, 0.0, 0.0, _head, true)
		M._tube(out, [[1.776, 0.0965, 0.1225, -0.002], [1.741, 0.0950, 0.1230, -0.001]], 24, cap.lightened(0.07), 0.0, P_BARE, _head, true)
	if top == "kingcap":
		_dome(M, out, cap, 0.010)
		var iron := Color("#6d6a64")
		M._tube(out, [[1.796, 0.0955, 0.1180, -0.004], [1.792, 0.1000, 0.1230, -0.003], [1.750, 0.1000, 0.1265, -0.001], [1.744, 0.0950, 0.1220, -0.001]], 24, iron, 0.0, 5.0, _head, true)
		for a in [0.0, 1.05, 2.1, PI, -2.1, -1.05]:
			var p := Vector3(sin(a) * 0.0985, 1.790, -0.003 + cos(a) * 0.1215)
			rope(M, out, [[p, 0.007, 0.007], [p + Vector3(sin(a) * 0.006, 0.026, cos(a) * 0.006), 0.005, 0.005], [p + Vector3(sin(a) * 0.010, 0.050, cos(a) * 0.010), 0.003, 0.003]], iron.lightened(0.1), 5.0, _head, 6)
			M._sphere(out, p + Vector3(sin(a) * 0.010, 0.052, cos(a) * 0.010), 0.0085, iron.lightened(0.15), 0.0, HW)
		M._sphere(out, Vector3(0, 1.910, -0.030), 0.020, iron, 0.0, HW)
	if top == "furhat":
		_dome(M, out, cap, 0.018)
		M._sphere(out, Vector3(0, 1.914, -0.032), 0.016, cap.darkened(0.3), 0.0, HW)
		_brim(M, out, Color(String(w.get("brim", "#8d8f93"))), 1.0)
	if top == "straw":
		var hay := Color("#c0a468")
		var tilt := [[1.952, 0.004], [1.940, 0.026], [1.892, 0.104], [1.836, 0.190], [1.782, 0.272], [1.776, 0.272]]
		var rings := []
		for e in tilt:
			rings.append([e[0], e[1], e[1], -0.012])
		M._tube(out, rings, 28, hay, 0.0, P_HAIR, _head, true)
		M._tube(out, [[1.846, 0.176, 0.176, -0.012], [1.843, 0.180, 0.180, -0.012], [1.838, 0.188, 0.188, -0.012], [1.834, 0.186, 0.186, -0.012]], 28, hay.darkened(0.35), 0.0, P_BARE, _head, true)
		for sx in [-1.0, 1.0]:
			rope(M, out, [[Vector3(sx * 0.100, 1.800, 0.004), 0.004, 0.003], [Vector3(sx * 0.095, 1.690, 0.020), 0.004, 0.003], [Vector3(sx * 0.074, 1.602, 0.052), 0.004, 0.003], [Vector3(sx * 0.010, 1.545, 0.094), 0.004, 0.003]], Color("#3a2c22"), P_BARE, _head, 6)
	if top == "helm":
		var iron := Color(String(w.iron)) if w.has("iron") else Color(0.40, 0.41, 0.42)
		M._tube(out, [[1.925, 0.004, 0.004, -0.018], [1.912, 0.020, 0.022, -0.018], [1.892, 0.052, 0.060, -0.018], [1.850, 0.086, 0.103, -0.010], [1.795, 0.0980, 0.1200, -0.004], [1.752, 0.1000, 0.1260, -0.001]], 22, iron, 0.0, 5.0, _head, true)
		M._tube(out, [[1.772, 0.1025, 0.1285, -0.002], [1.744, 0.1025, 0.1295, -0.001]], 22, iron.darkened(0.45), 0.0, 5.0, _head, true)
		for a in 6:      # 투구의 골
			var an := TAU * float(a) / 6.0
			rope(M, out, [[Vector3(sin(an) * 0.020, 1.914, -0.018 + cos(an) * 0.022), 0.003, 0.003], [Vector3(sin(an) * 0.0885, 1.850, -0.010 + cos(an) * 0.1055), 0.004, 0.004], [Vector3(sin(an) * 0.1010, 1.772, -0.002 + cos(an) * 0.1230), 0.004, 0.004]], iron.darkened(0.35), 5.0, _head, 6)
		_hood(M, out, Color(0.13, 0.12, 0.11).lerp(iron, 0.35) if w.has("iron") else Color(0.13, 0.12, 0.11))
		if w.has("plume"):
			rope(M, out, [[Vector3(0, 1.915, -0.018), 0.010, 0.010], [Vector3(0, 1.958, -0.024), 0.026, 0.022], [Vector3(0, 1.985, -0.052), 0.030, 0.026], [Vector3(0, 1.975, -0.096), 0.024, 0.022], [Vector3(0, 1.930, -0.128), 0.006, 0.006]], Color(String(w.plume)), P_HAIR, _head)
		else:
			M._sphere(out, Vector3(0, 1.932, -0.018), 0.016, iron.darkened(0.15), 0.0, HW)
		if w.get("horns", false):
			for sx in [-1.0, 1.0]:
				rope(M, out, [[Vector3(sx * 0.062, 1.872, -0.012), 0.012, 0.010], [Vector3(sx * 0.082, 1.930, -0.014), 0.011, 0.009], [Vector3(sx * 0.092, 1.992, -0.018), 0.009, 0.008], [Vector3(sx * 0.094, 2.020, -0.020), 0.008, 0.007]], iron.lightened(0.06), 5.0, _head, 8)
		if w.get("cheek", false):
			_cheeks(M, out, iron.darkened(0.12))
		if w.has("brim"):
			_brim(M, out, Color(String(w.brim)), 0.8)
	if w.get("down", false) or w.get("wild", false):
		_loose(M, out, hair, w.get("wild", false))
	if w.has("beard"):
		_beard(M, out, hair, float(w.beard[0]), float(w.beard[1]), float(w.get("jaw", 0.0)), look.get("chin", Vector3.ZERO))
	if w.get("fur", false):
		_fur(M, out, look)


## 머리를 감싼 둥근 모자의 바탕. up = 정수리를 더 높이는 만큼
static func _dome(M, out: Dictionary, col: Color, up: float) -> void:
	M._tube(out, [[1.8935 + up, 0.004, 0.004, -0.034], [1.889 + up, 0.038, 0.042, -0.032], [1.872 + up * 0.8, 0.066, 0.076, -0.025], [1.840 + up * 0.5, 0.087, 0.103, -0.014], [1.800, 0.0945, 0.1165, -0.006], [1.770, 0.0940, 0.1195, -0.003], [1.744, 0.0925, 0.1205, -0.001]], 22, col, 0.0, 0.0, _head, true)


## 머리에 두른 털
static func _brim(M, out: Dictionary, col: Color, k: float) -> void:
	M._tube(out, [[1.812 + 0.010 * k, 0.0930, 0.1130, -0.005], [1.820 + 0.012 * k, 0.1060, 0.1290, -0.005], [1.810 + 0.010 * k, 0.1180 + 0.010 * k, 0.1410 + 0.010 * k, -0.004], [1.784, 0.1240 + 0.014 * k, 0.1480 + 0.014 * k, -0.003],
		[1.756, 0.1190 + 0.010 * k, 0.1440 + 0.010 * k, -0.002], [1.742, 0.1060, 0.1320, -0.001], [1.744, 0.0930, 0.1200, -0.001]], 26, col, 0.0, 10.0, _head, true)


## 투구에서 볼로 드리운 쇳조각 둘
static func _cheeks(M, out: Dictionary, col: Color) -> void:
	# [높이, 앞쪽 각, 뒤쪽 각, 옆 반지름, 앞뒤 반지름]
	var rows := [[1.758, 0.92, 1.80, 0.1015, 0.1260], [1.715, 0.98, 1.80, 0.1030, 0.1230], [1.670, 1.02, 1.78, 0.1020, 0.1150], [1.625, 1.00, 1.72, 0.0960, 0.1070], [1.592, 1.08, 1.58, 0.0880, 0.1010]]
	for sx in [-1.0, 1.0]:
		for face in [1.0, -1.0]:
			var start: int = (out["v"] as Array).size()
			for r in rows:
				for s in 6:
					var a := lerpf(float(r[1]), float(r[2]), float(s) / 5.0)
					var d := Vector3(sx * sin(a), 0.0, cos(a))
					M._vert(out, Vector3(d.x * float(r[3]), r[0], -0.004 + d.z * float(r[4])) + d * 0.0016 * face, d * face, col if face > 0.0 else col.darkened(0.5), 0.0, 5.0, HW)
			for r in rows.size() - 1:
				for s in 5:
					var a0 := start + r * 6 + s
					var b0 := a0 + 6
					out["i"].append_array([a0, a0 + 1, b0, a0 + 1, b0 + 1, b0] if sx * face > 0.0 else [a0, b0, a0 + 1, a0 + 1, b0, b0 + 1])
		rope(M, out, [[Vector3(sx * 0.082, 1.596, 0.036), 0.003, 0.003], [Vector3(sx * 0.050, 1.566, 0.074), 0.003, 0.003], [Vector3(0, 1.546, 0.094), 0.003, 0.003]], Color("#5a2022"), P_BARE, _head, 6)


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


## 정면 붓그림이 있는 사람의 귀: 비스듬히 선 한 장에 그림의 귀를 비추고 테두리 밖은 도려낸다(body.gdshader의 무늬 3.85). box = 그림 속 귀의 [귀밑머리의 x 왼쪽 · 오른쪽, 바깥 x, 아래 y, 위 y, …]
const P_LEAF := 3.85

static func _ear_leaf(M, out: Dictionary, sx: float, skin: Color, box: Array) -> void:
	var start: int = (out["v"] as Array).size()
	var x0 := float(box[0 if sx < 0.0 else 1]) - 0.004
	var x1 := float(box[2])
	var y0 := float(box[3])
	var y1 := float(box[4])
	const U := 5
	const V := 6
	for j in V + 1:
		for i in U + 1:
			var t := float(i) / U
			var y := lerpf(y0, y1, float(j) / V)
			var z := 0.012 - 0.044 * t - (y - (y0 + y1) * 0.5) * 0.22
			M._vert(out, Vector3(sx * lerpf(x0, x1, t), y, z), Vector3(sx * 0.044, 0.0, x1 - x0).normalized(), skin, 0.0, P_LEAF, HW)
	for j in V:
		for i in U:
			var a := start + j * (U + 1) + i
			var up := a + U + 1
			if sx > 0.0:
				out["i"].append_array([a, up, up + 1, a, up + 1, a + 1])
			else:
				out["i"].append_array([a, up + 1, up, a, a + 1, up + 1])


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
