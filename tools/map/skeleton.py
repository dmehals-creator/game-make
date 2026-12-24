"""형양 205의 뼈대를 data/scenarios/xingyang.json으로 짓는다(땅·길·세력·사람의 자리). 사건은 그 뒤에 손으로 더한다.
    python skeleton.py   (make_map.py의 지도를 그대로 씀, 계략·시설·특기 표는 한중 시나리오의 것을 함께 씀)"""
import json, os
from make_map import make
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
src = json.load(open(os.path.join(ROOT, "data/scenarios/hanzhong.json"), encoding="utf-8"))
m, _ = make("xingyang")
# 땅: 임자, 도읍인가, 인구, 칸, 시설, 성벽, 병사, 훈련, 민심, 태수, 설명
P = {
    "xingyang": ("han", True, 20, 5, "farm barracks wall", 62, 26000, 52, 60, "liubang", "강가의 큰 창고 오창을 등에 진 성. 한과 초가 여기서 두 해를 겨뤘다."),
    "chenggao": ("han", False, 8, 3, "wall", 80, 7000, 50, 55, "zhoubo", "범수 가의 험한 성. 이곳이 뚫리면 낙양까지 막을 것이 없다."),
    "luoyang": ("han", False, 22, 5, "farm market market", 60, 9000, 45, 58, "hanxin", "천하의 한가운데. 사람과 돈이 모이는 큰 도시."),
    "wan": ("han", False, 24, 5, "farm farm market", 55, 5000, 38, 50, "wangling", "남양의 큰 고을. 이어진 성이 수십이고 쌓아 둔 것이 많다."),
    "anyi": ("wei", True, 18, 4, "farm farm market", 55, 16000, 46, 52, "weibao", "하동의 도읍. 소금 못이 가깝고 강이 앞을 막아 준다."),
    "jingxing": ("zhao", False, 6, 2, "wall", 75, 12000, 45, 50, "", "태항산을 넘는 외길 어귀. 수레 두 대가 나란히 가지 못한다."),
    "handan": ("zhao", True, 24, 5, "farm market market barracks", 65, 22000, 44, 55, "", "조나라의 옛 도읍. 북쪽에서 가장 번화한 거리."),
    "lixia": ("qi", False, 14, 3, "farm wall", 55, 14000, 44, 50, "", "제나라의 서쪽 문. 제수가 앞을 흐른다."),
    "linzi": ("qi", True, 30, 5, "farm farm market market", 65, 18000, 44, 58, "", "칠만 호가 사는 동쪽의 큰 도읍. 물고기와 소금이 난다."),
    "waihuang": ("chu", False, 12, 3, "farm", 50, 12000, 58, 40, "zhonglimei", "양 땅의 들. 열세 살 아이가 항우를 말린 곳."),
    "dingtao": ("chu", False, 22, 4, "farm market market", 52, 9000, 50, 42, "xiangbo", "천하의 물길이 만나는 장사 도시. 항량이 이곳에서 죽었다."),
    "suiyang": ("chu", False, 20, 4, "farm farm market", 58, 12000, 55, 45, "longju", "양나라의 옛 도읍. 팽성으로 가는 길목."),
    "chen": ("chu", False, 14, 3, "farm", 48, 8000, 50, 44, "jibu", "진승이 왕을 일컬은 곳. 홍구가 끝나는 물가."),
    "pengcheng": ("chu", True, 28, 5, "farm farm market barracks wall", 72, 45000, 72, 60, "xiangyu", "서초의 도읍. 지난달 유방의 오십육만이 여기서 무너졌다."),
    "xiapi": ("chu", False, 16, 4, "farm market", 50, 8000, 50, 48, "", "장량이 다리에서 노인의 신을 주워 준 곳."),
}
R = [("luoyang", "chenggao", "pass", "공현 길목"), ("chenggao", "xingyang", "plain", ""), ("luoyang", "wan", "mountain", "노양의 산길"), ("luoyang", "anyi", "ford", "황하 나루"),
     ("xingyang", "waihuang", "plain", ""), ("xingyang", "chen", "river", "홍구를 따라"), ("xingyang", "dingtao", "plain", "제수를 따라"), ("wan", "chen", "long", "남쪽 큰길"),
     ("waihuang", "dingtao", "plain", ""), ("waihuang", "suiyang", "plain", ""), ("chen", "suiyang", "plain", ""), ("dingtao", "suiyang", "plain", ""), ("suiyang", "pengcheng", "plain", ""),
     ("pengcheng", "xiapi", "river", "사수를 따라"), ("anyi", "jingxing", "mountain", "태원을 돌아"), ("jingxing", "handan", "plain", ""), ("handan", "dingtao", "ford", "백마 나루"),
     ("handan", "lixia", "ford", "평원 나루"), ("lixia", "linzi", "plain", ""), ("dingtao", "lixia", "plain", ""), ("linzi", "xiapi", "mountain", "성양의 산길")]
F = {
    "han": dict(src["factions"]["han"], gold=1500, grain=60000),
    "chu": dict(src["factions"]["chu"], ai="strong", war=["han"]),
    "wei": dict(src["factions"]["wei"], ai="neutral"),
    "zhao": {"name": "조", "seal": "趙", "lord": "", "color": "#7a4f63", "gold": 900, "grain": 40000, "ai": "defensive", "war": ["han"]},
    "qi": {"name": "제", "seal": "齊", "lord": "", "color": "#8a6a2c", "gold": 1200, "grain": 60000, "ai": "neutral"},
}
AT = {"liubang": "xingyang", "zhangliang": "xingyang", "chenping": "xingyang", "fankuai": "xingyang", "guanying": "xingyang", "jixin": "xingyang", "liyiji": "xingyang", "xiahouying": "xingyang",
      "hanxin": "luoyang", "caoshen": "luoyang", "zhanger": "luoyang", "xiaohe": "luoyang", "luwan": "luoyang", "zhoubo": "chenggao", "lishang": "chenggao", "wangling": "wan", "lujia": "wan", "shusuntong": "luoyang"}
CHU = {"xiangyu": "pengcheng", "fanzeng": "pengcheng", "zhonglimei": "waihuang", "longju": "suiyang", "jibu": "chen", "xiangbo": "dingtao"}
WEI = {"weibao": "anyi", "baizhi": "anyi", "fengjing": "anyi"}
chars = {}
for f, tab in (("han", AT), ("chu", CHU), ("wei", WEI)):
    for c, at in tab.items():
        chars[c] = dict(src["chars"][c], faction=f, at=at)
        if c not in ("liubang", "xiangyu", "weibao"): chars[c]["loyalty"] = max(70, src["chars"][c].get("loyalty") or 80)
provs = {}
for k, v in P.items():
    o, cap, pop, slots, builds, wall, troops, train, support, gov, desc = v
    q = m["provinces"][k]
    provs[k] = {"name": q["name"], "owner": o, "pos": q["pos"], "terrain": q["terrain"], "capital": cap, "pop": pop, "slots": slots, "builds": builds.split(), "wall": wall, "troops": troops, "train": train, "support": support, "governor": gov, "desc": desc}
out = {"id": "xingyang", "title": "형양 — 버티는 자가 이긴다", "subtitle": "기원전 205년 5월 — 팽성에서 지고 돌아온 유방", "player": "han", "start": [-205, 5], "deadline": [-202, 12], "orders_per_month": 3, "chu_alert": 60,
       "goal": {"owns": ["pengcheng"]}, "lose": {"not_owns": ["xingyang"]},
       "words": {"goal": "항우의 도읍 팽성을 빼앗는다", "lose": "형양을 잃으면 진다", "ends": {"victory": ["초를 꺾다", "hanxin", "ev_victory", " 역사에서는 기원전 202년 12월, 해하에서 싸움이 끝났다."], "defeat": ["형양이 떨어지다", "liubang", "b_lose", " 역사에서는 기원전 204년 여름, 기신이 유방인 척 항복해 임금을 살렸다."], "timeout": ["때를 놓치다", "liubang", "b_lose", ""]}},
       "map": dict(m["map"], regions=[["魏", .12, .30], ["趙", .52, .16], ["齊", .80, .13], ["河南", .17, .73], ["梁", .70, .60], ["楚", .87, .86]]),
       "factions": F, "provinces": provs, "roads": [dict({"a": a, "b": b, "kind": k}, **({"name": n} if n else {})) for a, b, k, n in R], "chars": chars, "events": [],
       "skills": src["skills"], "schemes": src["schemes"], "facilities": src["facilities"]}
json.dump(out, open(os.path.join(ROOT, "data/scenarios/xingyang.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print("땅", len(provs), "길", len(R), "사람", len(chars))
