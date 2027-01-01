"""M4-12(1/1 운영자: "군주나 책사, 찾아오는 장수, 문관의 목소리도 좀 더 들렸으면")에서 더한 말.
  · 찾아오는 사람(data/guests.json) 모두의 첫인사 greet(글은 그 자료 그대로)와 명령을 받았을 때의 대답 ok
  · 책사가 달마다 여는 말 a_*(advice.gd의 갈래마다) · 임금의 혼잣말 ld_*(땅을 얻고 잃고 사람을 얻었을 때)
찾아오는 사람의 목소리는 첫인사를 글로 적은 주문으로 바로 녹음하고(SOLO), 고른 첫인사가 그 사람의 본 목소리가 된다.
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PEOPLE = json.load(open(os.path.join(ROOT, "data", "guests.json"), encoding="utf-8"))["people"]

WOMEN = {"boji": 24, "qiji": 22, "guanfuren": 25, "zhaozier": 24, "lvxu": 34, "tangshan": 30, "xufu": 52, "wangao": 62}
OLD = {"donggong": 82, "fuqiubo": 78, "fusheng": 72, "shengong": 66, "gaigong": 74, "tianhe": 64, "anqisheng": 80, "liangshijun": 68, "shangshan": 84,
       "liangsheng": 67, "zhishi": 65, "yangqing": 66, "gangong": 65, "xuegong": 64, "baosheng": 62, "yuansheng": 60, "zhaoping": 60, "zhangfu": 63, "renshi": 58}
YOUNG = {"zhangao": 26, "gongwei": 27, "shifen": 18, "lvchen": 29, "liujiao": 27, "xiangzhuang": 26, "tianan": 30, "musheng": 29, "jixinx": 28, "zhoulan": 30, "tianzhong": 31}
AGES = {"장수": (34, 52), "꾀": (34, 50), "살림": (38, 54), "글": (36, 50), "재주": (40, 55), "의협": (33, 48), "제후": (40, 56)}
KIND = {"장수": ("Korean soldier", "武将"), "꾀": ("Korean strategist", "谋士"), "살림": ("Korean steward", "掌管钱粮的人"), "글": ("Korean scholar", "儒生"),
        "재주": ("Korean master of a rare craft", "身怀绝技的人"), "의협": ("Korean swordsman of honor", "侠客"), "제후": ("Korean petty king", "诸侯")}
GRAIN = {"장수": [("Deep, hoarse, thick voice from the chest", "从胸腔里发出的低沉沙哑的粗嗓子男声"), ("Low, hard, gravelly voice from the chest", "低沉生硬、粗粝的男声"),
                ("Very deep, rough bass voice, thick neck", "极低沉粗犷的男低音"), ("Low, dry, husky voice from the chest", "低沉干涩、略带沙哑的男声"),
                ("Deep, solid, weathered voice from the chest", "低沉厚实、饱经风霜的男声")],
         "꾀": [("Low, smooth, quiet baritone", "低沉圆润、安静的男声"), ("Low, dry, clear voice", "低沉清晰、干净的男声"), ("Low, slightly husky, unhurried voice", "低沉略哑、不慌不忙的男声")],
         "글": [("Low, gentle, clear voice", "低沉温和、清晰的男声"), ("Low, grave, careful voice", "低沉庄重、谨慎的男声")]}
GRAIN["의협"] = GRAIN["제후"] = GRAIN["장수"]
GRAIN["살림"] = GRAIN["재주"] = [("Low, round, husky voice", "低沉圆厚、略哑的男声"), ("Low, plain, firm voice", "低沉朴实、坚定的男声"), ("Low, dry, creaky voice from the chest", "低沉干哑的男声")]
WAY = {"호탕": ("Hearty, bold and open", "豪爽大方"), "곧음": ("Upright, blunt and unbending", "刚直不屈"), "셈": ("Shrewd, cool and amused", "精明冷静，带着一丝笑意"),
       "법": ("Strict, plain and exact", "严谨朴实"), "엄함": ("Stern, hard and disciplined", "严厉沉稳"), "어짐": ("Warm, kind and humble", "温厚谦和"), "고요": ("Calm, deep and unhurried", "沉静深邃，不急不忙")}
# 대답: 사람됨마다 몇 가지(같은 말이 이웃에서 겹치지 않게 차례로)
OK = {"호탕": ["좋습니다, 맡겨 주십시오!", "하하, 그 말씀을 기다렸소!", "한걸음에 다녀오지요!", "시원하게 해치우겠습니다!"],
      "곧음": ["옳은 일이니, 하겠습니다.", "맡은 일은 반드시 해냅니다.", "두말하지 않겠습니다.", "부끄럽지 않게 하겠습니다."],
      "셈": ["셈이 섰습니다. 맡기시지요.", "밑지지 않게 하겠습니다.", "좋은 거래로군요. 가지요.", "다 생각해 두었습니다."],
      "법": ["정한 대로 하겠습니다.", "어김없이 마치겠습니다.", "빈틈없이 하겠습니다."],
      "엄함": ["명을 받들겠습니다.", "곧 떠나겠습니다.", "맡기셨으면, 믿으십시오.", "군령대로 하겠습니다."],
      "어짐": ["정성껏 하겠습니다.", "믿어 주시니 고맙습니다.", "사람이 다치지 않게 하지요.", "힘닿는 데까지 하겠습니다."],
      "고요": ["알겠습니다.", "서두르지 않고, 해 두겠습니다.", "때를 보아 하겠습니다.", "그리 어렵지 않은 일입니다."]}
OK_HER = ["제가 하겠습니다.", "염려 마시고 맡겨 주세요.", "곧 다녀오겠습니다.", "그 일이라면 잘할 수 있어요."]
OK_OLD = ["허허, 늙은이도 할 일이 있구려.", "천천히, 그러나 틀림없이 하지요.", "오래 산 값은 하겠소이다."]

CAST, ZH, ACT, ACT_ZH, LINES, FEMALE, MOOD = {}, {}, {}, {}, {}, set(), {}
SOLO = set(PEOPLE)


def _guests() -> None:
    n = {}
    for i, (c, p) in enumerate(PEOPLE.items()):
        kind, way = p["kind"], p["way"]
        k = n[way] = n.get(way, -1) + 1
        w, wz = WAY[way]
        if c in WOMEN:
            a = WOMEN[c]
            FEMALE.add(c)
            CAST[c] = (f"A Korean woman about {a}. {'Low, husky, creaky old woman voice' if a > 50 else 'Soft, clear, natural low voice'}. {w}", "노파" if a > 50 else "여인")
            ZH[c] = f"{a}岁的女子，{'低沉沙哑的老妇人声音' if a > 50 else '柔和清澈、自然的女声'}，{wz}"
            ok = OK_HER[k % 4] if a <= 50 else "이 늙은것이 해 보지요."
        elif c in OLD:
            a = OLD[c]
            CAST[c] = (f"An old Korean {KIND[kind][0][7:]} of {a}. Low, hoarse, creaky, slightly trembling old MAN's voice from the chest, slow. {w}", "백발 노인" if a >= 78 else "노인")
            ZH[c] = f"{a}岁的老{KIND[kind][1]}，低沉沙哑、略带颤抖的老年男声，缓慢，{wz}"
            ok = OK_OLD[k % 3]
        else:
            lo, hi = AGES[kind]
            a = YOUNG.get(c, lo + (i * 7) % (hi - lo + 1))
            g = GRAIN[kind][i % len(GRAIN[kind])]
            t = "젊은이" if a < 30 and kind != "장수" else "젊은 장군" if a < 36 and kind in ("장수", "의협") else "걸걸한 장수" if kind in ("장수", "의협") else "책사" if kind == "꾀" else "보통 사람"
            CAST[c] = (f"A {KIND[kind][0]} about {a}. {g[0]}. {w}", t)
            ZH[c] = f"{a}岁的{KIND[kind][1]}，{g[1]}，{wz}"
            ok = OK[way][k % len(OK[way])]
        ACT[c] = {"greet": f"meeting the lord of the land for the first time and introducing himself, looking him straight in the eye, {w.lower()}",
                  "ok": "a short firm answer on receiving an order"}
        ACT_ZH[c] = {"greet": f"初次拜见主公，直视对方，自报来意，{wz}", "ok": "接到命令，简短有力地答应"}
        greet = p["greet"].split("\n")[0]
        LINES[c] = ("greet", {"greet": greet, "ok": ok})
        MOOD[f"{c}.greet"] = MOOD[f"{c}.ok"] = "c"


_guests()

# 책사가 달을 여는 말: [글, 영어 지시, 중국어 지시]
TONE = {"a_strike": ("urging the lord to strike now, low and certain", "低声而笃定地劝主公此时出兵"), "a_guard": ("warning the lord of an enemy on the way, tense and low", "低声警告主公敌军将至，语气紧张"),
        "a_people": ("advising the lord to win over talented men, warm", "劝主公招揽贤才，语气温和"), "a_hearts": ("worried about a wavering officer, confiding quietly", "担忧有人心生离意，悄声相告"),
        "a_house": ("talking over the granary and the ledger, matter-of-fact", "谈论粮仓与账目，平实从容"), "a_ploy": ("proposing a secret scheme, lowering the voice, a hint of a smile", "压低声音献上密计，带一丝笑意"),
        "a_calm": ("at ease, telling the lord that all is well this month", "神情从容，告诉主公本月无事")}
ADVICE = {
 "zhangliang": ["저 성이 비었습니다. 지금이… 그때입니다.", "적이 이쪽을 보고 있습니다. 먼저, 그 성을 두텁게 하십시오.", "땅보다, 사람을 먼저 얻으십시오.", "마음이 흔들리는 이가 있습니다. 상은, 떠난 뒤에는 늦습니다.",
                "창고가 먼저입니다. 천 리 밖의 승부도… 곡식에서 시작됩니다.", "칼을 쓰지 않아도 되는 길이 있습니다.", "이달은, 이만하면 되었습니다."],
 "chenping": ["지금 치시지요. 저쪽은 아직 아침밥도 못 먹었습니다.", "손님이 옵니다. 칼을 찬 손님이요.", "쓸 만한 사람이 놀고 있더군요. 아깝지 않습니까?", "누가 편지를 받는 눈치입니다. 금이 싸게 먹힐 때… 쓰시지요.",
              "금이 있어야 꾀도 냅니다. 창고부터 채우시지요.", "후후… 저들끼리 싸우게 하면, 우리는 구경만 하면 됩니다.", "오늘은 꾀가 없습니다. 쉬는 것도 꾀지요."],
 "liyiji": ["허허! 저 성은 이 늙은이 혀로도 떨어지겠소. 군사를 내시오!", "적이 오는구먼. 술잔은 내려놓고, 성문부터 닫으시오!", "천하의 선비를 얻는 이가 천하를 얻는 법이외다!", "토라진 사람이 있소. 한잔 따라 주시오, 그러면 풀리오.",
            "백성은 밥을 하늘로 삼소이다. 곡식을 쌓으시오!", "이 늙은이에게 수레 한 대만 주시오. 말로 흔들어 놓으리다.", "할 일이 없으니, 술이나 한잔하십시다! 하하하!"],
 "xiaohe": ["군량은… 넉넉히 대어 놓았습니다. 나아가시지요.", "적이… 온다 합니다. 성안의 곡식부터 헤아려 두었습니다.", "사람이 모자랍니다. 좋은 이는… 달밤에라도 쫓아가야 합니다.", "섭섭해하는 이가 있습니다. 놓치면… 다시 얻기 어렵습니다.",
            "장부를 펴 보니… 밭과 창고가 먼저입니다.", "저들의 창고를… 흔들어 볼 만합니다.", "창고도 사람도, 제자리에 있습니다. 편히 쉬시지요."],
 "lujia": ["지금 나아가면, 싸움은 짧을 것입니다.", "적이 움직입니다. 지킬 곳을 먼저 정하시지요.", "말 위에서 얻은 천하도, 붓 든 이가 있어야 다스립니다.", "말 한마디면 될 사람을… 잃으려 하십니까?",
           "백성이 배부르면, 나라는 저절로 섭니다.", "제가 글 한 장을 쓰겠습니다. 군사 만 명 몫은 하지요.", "고요히 계시는 것이, 가장 좋은 다스림입니다."],
 "suihe": ["저쪽 문이 반쯤 열려 있습니다. 미시지요.", "적의 사신은 오지 않고, 군사만 옵니다.", "스무 명만 붙여 주시면, 사람 하나 데려오겠습니다.", "저 사람… 짐을 싸는 눈치입니다.",
           "빈손으로는, 사신도 못 보냅니다. 살림부터 보시지요.", "거짓말도 자리를 잘 잡으면, 군사 오만입니다.", "보고드릴 것이 없는 달입니다. 좋은 일이지요."],
 "shusuntong": ["나아갈 때입니다. 차례도 모두 갖추어졌습니다.", "지킬 때입니다. 북과 깃발부터 바로 세우시지요.", "사람을 쓰는 일에도, 예가 먼저입니다.", "상과 벌이 늦으면… 마음이 먼저 떠납니다.",
                "창고의 문서가 어지럽습니다. 바로잡게 해 주십시오.", "저들의 차례를… 슬쩍 어그러뜨려 볼까요.", "모든 것이 제 차례에 있습니다."],
 "kuaitong": ["때는 얻기 어렵고, 잃기는 쉽습니다. 지금입니다.", "등 뒤를 보십시오. 그림자가… 다가옵니다.", "천하의 사람들이 아직 주인을 못 정했습니다. 먼저 부르시지요.", "저 사람의 얼굴은 충신이나… 그 등은, 알 수 없습니다.",
              "곳간이 빈 임금에게는, 권할 꾀도 없습니다.", "솥의 발 하나만 흔들면… 솥은 저절로 엎어집니다.", "기다리는 것도… 큰 꾀입니다."],
 "lizuoche": ["싸움에 진 장수의 말입니다만… 저 성은, 떨어집니다.", "좁은 길을 먼저 막으십시오. 저는 그 말을, 한 번 못 지켰습니다.", "어진 이를 얻는 것이, 성 열을 얻는 것보다 낫습니다.", "들어 주지 않으면… 사람은 떠납니다. 제가 압니다.",
              "지친 군사로는 못 이깁니다. 먼저 먹이고, 쉬게 하시지요.", "소문을 먼저 보내고, 군사는 나중에 보내십시오.", "군사를 쉬게 하기에… 좋은 달입니다."],
 "fanzeng": ["지금 치시오! 머뭇거리면… 반드시 뉘우칠 게요!", "적이 오고 있소. 이 늙은이 눈에는… 먼지가 보이오.", "쓸 만한 아이들을… 남에게 빼앗기지 마시오.", "저자의 마음은 이미 반쯤 떠났소. 잡으시오, 아니면… 베시오.",
             "곡식 없는 용맹은… 사흘을 못 가오.", "저들의 사이를… 갈라놓읍시다.", "오늘은… 이 늙은이도 할 말이 없소."],
}
# 임금의 혼잣말: 성을 얻음 · 성을 잃음 · 사람을 얻음 · 살림이 빔 · 쳐들어온 적을 막아 냄
LORD_TONE = {"ld_take": ("just took a new city, proud and glad", "刚刚夺得一城，得意而欣喜"), "ld_lost": ("just lost a city, bitter, holding it in", "刚刚失去一城，强忍痛惜"),
             "ld_new": ("welcoming a new man, truly glad", "喜得贤才，真心高兴"), "ld_poor": ("looking into an empty granary, a dry sigh", "望着空空的粮仓，苦笑叹息"), "ld_held": ("the enemy has just been driven off, catching breath, fierce relief", "刚刚击退来敌，喘着气，痛快")}
LORDS = {
 "liubang": ["하하! 이 성도 이제 우리 집이로구나!", "에잇… 뺏긴 것은, 뺏긴 것이다. 다시 찾으면 돼.", "잘 왔네, 잘 왔어! 술부터 한잔하세!", "이런… 쥐가 울고 가겠구먼. 먹을 것부터 구하세.", "휴우… 내 목이 아직 붙어 있구나! 잘들 버텼다!"],
 "hanxin": ["병법대로다. 다음 성으로 간다.", "내 셈이 틀렸다. 두 번은… 틀리지 않는다.", "그대의 재주를, 썩히지 않겠소.", "배고픔이 무엇인지, 나는 안다. 곡식부터 구하라.", "저들은 이 성의 그림자만 보고 돌아갔다."],
 "xiangyu": ["보았느냐! 내 앞에 닫힌 문은 없다!", "감히… 내 땅을! 그 성, 내 손으로 되찾는다!", "좋다. 내 곁에서 싸워라.", "먹을 것이 없으면, 적의 것을 먹으면 된다!", "그 정도로, 나를 넘으려 했느냐!"],
 "pengyue": ["큰 못에 그물 한 번 더 던졌을 뿐이야.", "줄 건 주고… 밤에 다시 가져오면 돼.", "어서 오게. 늦잠만 안 자면 되네.", "그물이 비었군. 이러면 곤란해.", "허허, 헛걸음들 했구먼."],
 "yingbu": ["이 얼굴의 글자가, 성 하나 값이 되었군!", "…누가 그 성을 내주라 했느냐.", "내 밑에서는 공만 세우면 된다. 지난 일은 묻지 않는다.", "창고가 이 꼴로… 왕이라 할 수 있나.", "또 와라! 얼마든지 베어 주마!"],
 "zhanghan": ["이 늙은이에게… 아직 이길 싸움이 남아 있었나.", "또… 잃었는가. 스무 만이 묻힌 날만은 못하다.", "잘 왔네. 이번에는… 자네들을 지키겠네.", "굶은 군사를 이끌 수는 없네. 두 번은… 안 되네.", "버텼다… 오늘은, 아무도 묻지 않아도 되겠구나."],
 "weibao": ["위나라의 옛 성이다. 마땅히 내 것이었지.", "이런 치욕이… 잊지 않겠다.", "그대도 이제야 주인을 알아보았군.", "왕의 창고가 이 모양이라니.", "이 강을, 누구도 함부로 건너지 못한다."],
 "simaxin": ["흐흠, 값을 잘 치렀군요.", "손해가… 큽니다. 아주 커요.", "잘 오셨소. 서로 이로운 일이지요.", "장부에 빈 줄이 많군. 안 좋아.", "물러갔습니까? 물러갔지요? 하아…"],
 "dongyi": ["크하하! 이 성은 이제 내 거다!", "에이, 제기랄! 그 성을 내주다니!", "왔으면 됐다. 밥 먹고, 싸우자.", "배가 고프다. 너희도 고프냐.", "어딜 기어들어 와!"],
 "shenyang": ["좋은 길목이오. 이제 물건이 돌겠군.", "본전을 잃었소. 다시 벌어야지.", "사람이 곧 밑천이오. 반갑소.", "돈이 마르면, 성벽도 마르오.", "휴우, 문짝 값만 들었군."],
 "zhanger": ["옛 조나라가… 한 걸음 가까워졌소.", "성 하나에… 벗 하나를 잃던 날이 떠오르는구려.", "손님을 모시는 것이, 내 평생의 일이오.", "손님은 많은데… 상이 비었구려.", "성벽 안의 사람들이, 서로를 믿은 덕이오."],
 "chenyu": ["의로운 군사는, 속임수 없이도 이기오.", "이 부끄러움은… 반드시 갚겠소.", "글 읽는 이를 얻었으니, 반갑소.", "군자도… 밥은 먹어야 하오.", "바른 군사가, 어찌 물러서겠소."],
 "tianheng": ["제나라의 성이, 제 이름을 되찾았소.", "형님들께… 뵐 낯이 없소.", "그대도 이제, 우리 오백의 벗이오.", "벗들이 굶고 있소. 내 밥부터 줄이시오.", "제나라는, 아직 무릎 꿇지 않았소!"],
}


def _more() -> None:
    for src, tone in ((ADVICE, TONE), (LORDS, LORD_TONE)):
        for c, ls in src.items():
            assert len(ls) == len(tone), c
            for k, t in zip(tone, ls):
                LINES.setdefault(c, ("hello", {}))[1][k] = t
                ACT.setdefault(c, {})[k], ACT_ZH.setdefault(c, {})[k] = tone[k]
                MOOD[f"{c}.{k}"] = "j" if "하하" in t else "e" if k in ("ld_held", "ld_take") and t.endswith("!") or c == "fanzeng" and k == "a_strike" else "s" if k == "ld_lost" and "!" not in t else "c"


_more()

# 기연의 새 만남(M4-9)에서 만나는 사람: 글은 data/encounters.json
for _c, _k, _e, _z in [("e_hunter", "meet_banshun", "telling an old tale of a tiger hunt by the fire, slow and proud", "在火边讲打虎的旧事，缓慢而自豪"),
                       ("e_musician", "meet_hongmen", "remembering a dangerous banquet, lowering the voice", "回忆那场凶险的宴席，压低声音"),
                       ("e_granny", "meet_suqin", "a kindly old woman telling a story with a dry chuckle", "慈祥的老妇人讲故事，带着干笑"),
                       ("e_wellman", "meet_bolang", "telling a secret from long ago, looking around first", "先看看四周，再说出多年前的秘密"),
                       ("e_ferryman", "meet_fuchai", "resting on the oar and telling an old king's story, wry", "靠着船桨讲古时君王的故事，诙谐")]:
    ACT.setdefault(_c, {})[_k], ACT_ZH.setdefault(_c, {})[_k] = _e, _z
    MOOD[f"{_c}.{_k}"] = "c"
