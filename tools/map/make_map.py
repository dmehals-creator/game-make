"""바탕 지도(cheonha.py)에서 한 시대의 무대를 잘라 시나리오의 지도로 만든다.

    python make_map.py <무대> [--png 미리보기.png] [--json 나갈.json]          무대는 STAGE의 이름

1) 창(동경·북위)을 게임 판(가로 160 · 세로 116, 전국 지도는 STAGE의 size)에 맞춰 편다.
2) 도시끼리 GAP보다 가까우면 서로 밀어 벌린다(제자리로 돌아가려는 힘과 겨루게 해 방향은 지킨다).
3) 도시가 밀린 만큼 가까운 강과 산줄기도 함께 밀고, 강이 도시 터를 지나지 않게 제 쪽으로 비켜 준다.
"""
import json, math, sys
import numpy as np
from cheonha import CITY, RIVER, RIDGE, LAKE, COAST, WALL

W, H = 160.0, 116.0
GAP, CLEAR, EDGE = 19.0, 9.4, 11.0           # 도시 사이 · 강과 도시 터 · 판 가장자리(판의 단위)

STAGE = {
    # 기원전 205년 여름, 팽성에서 진 유방이 형양에 버티고 선 뒤
    "xingyang": {"box": (110.2, 32.45, 119.0, 38.35), "city": ["anyi", "jingxing", "handan", "linzi", "luoyang", "chenggao", "xingyang", "wan", "waihuang", "dingtao", "suiyang", "chen", "pengcheng", "xiapi", "lixia"],
        "nudge": {"luoyang": (-9, 3), "chenggao": (-1, 5), "xingyang": (11, 6), "anyi": (-3, -6), "waihuang": (6, 6), "pengcheng": (2, 4), "xiapi": (6, 0), "dingtao": (4, 0)}},
    # 온 천하 한 장(기원전 206년에도 205년에도 같은 지도 — 시나리오는 어느 땅이 누구 것인지만 다르다)
    "cheonha": {"size": (300.0, 216.0), "box": (102.75, 28.75, 121.75, 40.45), "city": ["chengdu", "jiangzhou", "nanzheng", "chencang", "haozhi", "feiqiu", "xianyang", "yueyang", "gaonu",
        "anyi", "pingyang", "jingxing", "handan", "xiuwu", "ji", "luoyang", "chenggao", "xingyang", "wan", "waihuang", "dingtao", "suiyang", "chen", "pengcheng", "xiapi", "lu", "kuaiji", "jiangling", "linzi", "lixia"],
        "nudge": {}, "lakes": True, "sea": True, "clear_ridge": True,
        # 빽빽한 곳은 손으로 자리를 정한다(판의 단위). 강의 어느 쪽인지와 서로의 방향은 지금 지도 그대로
        "put": {"chencang": (66, 104), "haozhi": (84, 93), "feiqiu": (91, 112), "xianyang": (106.5, 101), "yueyang": (116, 84), "gaonu": (109, 62), "nanzheng": (71, 139),
            "anyi": (135, 97), "pingyang": (141, 77), "luoyang": (150, 118), "chenggao": (168, 113), "xingyang": (185.5, 105), "xiuwu": (171, 88), "wan": (152, 142),
            "waihuang": (203, 111), "dingtao": (212, 93.5), "suiyang": (220, 120), "chen": (194, 129), "pengcheng": (239, 119), "xiapi": (257, 110),
            "handan": (187, 68), "jingxing": (178, 43), "ji": (216, 15), "lixia": (224, 69), "linzi": (244, 63), "lu": (217, 162), "kuaiji": (278, 168), "jiangling": (150, 184),
            "chengdu": (28, 181), "jiangzhou": (64, 200)}},
    # 기원전 209년 가을, 패현의 정장
    "peixian": {"box": (108.3, 32.2, 119.0, 36.4), "city": ["xianyang", "bashang", "wuguan", "hanguguan", "luoyang", "wan", "chenliu", "chen", "dingtao", "suiyang", "pei", "xue", "pengcheng", "xiapi"], "nudge": {}},
}


def flat(box):
    """(동경, 북위) → 판의 (x, y). 창이 판보다 납작하거나 길쭉하면 넓은 쪽에 맞춘다"""
    a, b, c, d = box; k = math.cos(math.radians((b + d) / 2))
    s = min(W / ((c - a) * k), H / (d - b)); ox, oy = (W - (c - a) * k * s) / 2, (H - (d - b) * s) / 2
    return lambda p: np.array([(p[0] - a) * k * s + ox, (d - p[1]) * s + oy])


def spread(P, home):
    """가까운 도시끼리 밀어 벌린다. home = 손으로 살짝 옮겨 둔 제자리(강 건너편으로 밀려나지 않게)"""
    Q = home.copy(); n = len(Q)
    for _ in range(900):
        F = (home - Q) * 0.02
        for i in range(n):
            for j in range(i + 1, n):
                v = Q[i] - Q[j]; d = max(1e-6, float(np.hypot(*v)))
                if d < GAP:
                    u = v / d * (GAP - d) * 0.25; F[i] += u; F[j] -= u
        Q += F
        Q[:, 0] = np.clip(Q[:, 0], EDGE, W - EDGE); Q[:, 1] = np.clip(Q[:, 1], EDGE, H - EDGE)
    return Q


def dense(pts, step=2.0):
    """마디를 부드럽게 이어 촘촘히"""
    out = []
    for i in range(len(pts) - 1):
        a, b, c, d = pts[max(0, i - 1)], pts[i], pts[i + 1], pts[min(len(pts) - 1, i + 2)]
        n = max(2, int(np.hypot(*(c - b)) / step))
        for k in range(n):
            t = k / n
            out.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    out.append(pts[-1]); return np.array(out)


def thin(pts, eps=0.55):
    """덜 필요한 마디를 뺀다(더글러스-패커)"""
    if len(pts) < 3: return pts
    a, b = pts[0], pts[-1]; ab = b - a; L = max(1e-6, np.hypot(*ab)); r = pts - a
    d = np.abs(ab[0] * r[:, 1] - ab[1] * r[:, 0]) / L; i = int(np.argmax(d))
    return np.vstack([a, b]) if d[i] < eps else np.vstack([thin(pts[:i + 1], eps)[:-1], thin(pts[i:], eps)])


def make(name):
    global W, H
    st = STAGE[name]; W, H = st.get("size", (160.0, 116.0)); f = flat(st["box"]); ids = st["city"]
    P = np.array([f(CITY[c][2:4]) for c in ids]); put = st.get("put", {})
    Q = spread(P, np.array([put[c] if c in put else p + np.array(st["nudge"].get(c, (0, 0)), float) for c, p in zip(ids, P)], float)); D = Q - P

    def warp(v):
        w = np.exp(-((P - v) ** 2).sum(1) / (2 * 15.0 ** 2))
        return v + (w[:, None] * D).sum(0) / (w.sum() + 0.25)

    def inside(v, m=9.0): return -m <= v[0] <= W + m and -m <= v[1] <= H + m
    rivers, ridges = [], []
    for nm, (wd, pts) in RIVER.items():
        L = dense(np.array([f(p) for p in pts])); M = np.array([warp(v) for v in L])
        for _ in range(90):                                          # 도시 터를 비켜 간다: 원래 지나던 쪽으로
            for i, v in enumerate(M):
                for c in range(len(ids)):
                    r = v - Q[c]; d = np.hypot(*r)
                    if d < CLEAR:
                        o = L[i] - P[c]; o = o / max(1e-6, np.hypot(*o)); u = r / max(1e-6, d)
                        if float(r @ o) < 0: M[i] = v + o * CLEAR * .35; continue          # 엉뚱한 쪽에 와 있으면 건너간다
                        t = u * .5 + o * .5; M[i] = v + t / max(1e-6, np.hypot(*t)) * (CLEAR - d) * .5
            M[1:-1] = M[1:-1] * .5 + (M[:-2] + M[2:]) * .25
        for seg in cut(M, inside): rivers.append({"name": nm, "w": wd, "pts": norm(thin(seg))})
    for nm, (wd, ht, pts) in RIDGE.items():
        L = dense(np.array([f(p) for p in pts])); M = np.array([warp(v) for v in L])
        for _ in range(60 if st.get("clear_ridge") else 0):          # 산도 도시 터에서 물러난다(고개를 지키는 성은 산에 바짝 붙는다)
            for i, v in enumerate(M):
                for c in range(len(ids)):
                    r = v - Q[c]; d = np.hypot(*r); need = (4.5 if CITY[ids[c]][4] == "pass" else 7.4) + wd * .75
                    if d < need:
                        o = L[i] - P[c]; o = o / max(1e-6, np.hypot(*o)); u = r / max(1e-6, d)
                        if float(r @ o) < 0: M[i] = v + o * need * .3; continue
                        t = u * .5 + o * .5; M[i] = v + t / max(1e-6, np.hypot(*t)) * (need - d) * .5
            M[1:-1] = M[1:-1] * .5 + (M[:-2] + M[2:]) * .25
        for seg in cut(M, lambda v: inside(v, 14.0)): ridges.append({"name": nm, "w": wd, "h": ht, "pts": norm(thin(seg, 1.0))})
    out = {"ridges": ridges, "rivers": rivers}
    if (W, H) != (160.0, 116.0): out = {"size": [int(W), int(H)], **out}
    if st.get("lakes"):
        out["lakes"] = [{"name": nm, "w": wd, "pts": norm(thin(np.array([warp(v) for v in dense(np.array([f(p) for p in pts]))]), 0.3))} for nm, (wd, pts) in LAKE.items()]
    if st.get("sea"): out["wall"] = [norm(thin(np.array([warp(v) for v in dense(np.array([f(p) for p in l]))]), 0.4)) for l in WALL]
    if st.get("sea"): out["coast"] = norm(thin(np.array([warp(v) for v in dense(np.array([f(p) for p in COAST]))]), 0.8))
    return {"provinces": {c: {"name": CITY[c][0], "hanja": CITY[c][1], "pos": norm([q])[0], "terrain": CITY[c][4], "note": CITY[c][5]} for c, q in zip(ids, Q)},
            "map": out}, np.hypot(*D.T)


def cut(M, ok):
    out, cur = [], []
    for v in M:
        if ok(v): cur.append(v)
        else:
            if len(cur) > 3: out.append(np.array(cur))
            cur = []
    if len(cur) > 3: out.append(np.array(cur))
    return out


def norm(pts): return [[round(float(p[0]) / W, 3), round(float(p[1]) / H, 3)] for p in pts]


def picture(m, fn, font):
    from PIL import Image, ImageDraw, ImageFont
    k = 8 if W < 200 else 5; im = Image.new("RGB", (int(W * k), int(H * k)), (239, 230, 210)); d = ImageDraw.Draw(im)
    px = lambda p: (p[0] * W * k, p[1] * H * k)
    for r in m["map"]["ridges"]: d.line([px(p) for p in r["pts"]], fill=(190, 178, 150), width=int(r["w"] * k * 1.6), joint="curve")
    for r in m["map"]["rivers"]: d.line([px(p) for p in r["pts"]], fill=(96, 122, 132), width=max(3, int(r["w"] * k)), joint="curve")
    for r in m["map"].get("lakes", []): d.line([px(p) for p in r["pts"]], fill=(96, 122, 132), width=int(r["w"] * k * 2), joint="curve")
    if "coast" in m["map"]: d.polygon([px(p) for p in m["map"]["coast"]] + [(W * k + 90, H * k), (W * k + 90, 0)], fill=(150, 176, 182))
    big, small = ImageFont.truetype(font, 30), ImageFont.truetype(font, 18)
    for r in m["map"]["rivers"]:
        p = px(r["pts"][len(r["pts"]) // 2]); d.text((p[0] + 6, p[1] + 4), r["name"], font=small, fill=(60, 86, 96))
    for c in m["provinces"].values():
        x, y = px(c["pos"]); r = 7.8 * k; d.ellipse([x - r, y - r, x + r, y + r], outline=(150, 130, 100), width=2)
        d.rectangle([x - 9, y - 9, x + 9, y + 9], fill=(179, 38, 30)); d.text((x + 14, y - 20), c["name"], font=big, fill=(30, 28, 26))
    im.save(fn)


if __name__ == "__main__":
    m, moved = make(sys.argv[1]); a = sys.argv
    print("도시", len(m["provinces"]), "· 가장 많이 밀린 것 %.1f" % moved.max(), "· 강", len(m["map"]["rivers"]), "· 산줄기", len(m["map"]["ridges"]))
    if "--json" in a: json.dump(m, open(a[a.index("--json") + 1], "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    if "--png" in a:
        import os
        picture(m, a[a.index("--png") + 1], os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "fonts", [f for f in os.listdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "fonts")) if f.startswith("NotoSerifKR") and f.endswith((".ttf", ".otf"))][0]))
