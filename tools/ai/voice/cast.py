"""본 목소리 후보의 주문을 만들고 고른다(VoxCPM2로 글에서 새 목소리를 만든다).

  python cast.py order 나갈.json 후보수 [인물 …]     → act.py 나갈.json 폴더 → ear.py·check.py 폴더 나갈.json
  python cast.py pick 폴더 나갈.json                 → 폴더/picks.json(인물 → 고른 wav와 글)과 표

acting.py의 CAST(초상의 나이에 맞춘 목소리와 바라는 높낮이)를 쓴다. 견본 글은 그 사람의 차분한 대사 둘 — 외치면 본 목소리가 높고 갈라진다.
"""
import importlib.util, json, os, sys
from common import HERE, syl, voices

sp = importlib.util.spec_from_file_location("acting", os.path.join(HERE, "..", "acting.py"))
A = importlib.util.module_from_spec(sp); sp.loader.exec_module(A)
SKIP = {"fall", "refuse", "refuse2", "betray", "taunt", "sally", "skill", "enter", "news", "news_bad"}


def sample(c, V):
    """차분한 말 둘(음절 24~40)"""
    sig, ls = V[c]
    if c in ("piaomu", "tuzhong", "yuji"):
        t = ls[sig]
    else:
        ks = [k for k in ls if k not in SKIP and not k.startswith(("b_", "m_", "o_", "c_", "s_")) and "!" not in ls[k]] or [sig]
        ks.sort(key=lambda k: -min(syl(ls[k]), 26)); t = ls[ks[0]]
        for k in ks[1:]:
            if syl(t) >= 24: break
            if syl(t) + syl(ls[k]) <= 44: t += " " + ls[k]
    if c in ("foe_a", "foe_b"):
        t = {"foe_a": "여기는 우리가 지킨다. 한 걸음도 들이지 마라. 겁내지 말고 자리를 지켜라.", "foe_b": "한나라 군사가 여기까지 왔군. 좋다. 돌아갈 길은 없을 것이다."}[c]
    return t.replace("!", ".")


def order(out, n, who):
    V = voices().V; jobs = []
    for c, (d, lo, hi) in A.CAST.items():
        if c not in V or c.startswith("e_") or (who and c not in who): continue      # 기연 인물은 대사가 하나뿐이라 takes.py가 바로 녹음한다
        t = sample(c, V)
        for i in range(n):
            st = d + (". Veteran voice actor in an epic historical drama." if i % 2 else ".")
            jobs.append(dict(id=f"{c}__r{i}", text=t, style=st, seed=11 + i))
    jobs.sort(key=lambda j: syl(j["text"]))
    json.dump(jobs, open(out, "w"), ensure_ascii=False, indent=1); print("주문", len(jobs), "건", len({j["id"].split("__")[0] for j in jobs}), "명")


def score(c, e, k):
    """높낮이가 나이·몸집에 맞고, 가슴소리가 있고, 자연스럽고, 글을 틀리지 않은 것"""
    _, lo, hi = A.CAST[c]
    off = max(0, e["hz"] - hi) / hi * 5 + max(0, lo - e["hz"]) / lo * 3
    calm = {"담담", "슬픔"} if c not in ("liyiji", "luojia", "luwan", "tuzhong", "baizhi", "e_wellman") else {"담담", "기쁨"}
    top = max(e.get("emo", {}) or {"?": 0}, key=lambda x: e["emo"].get(x, 0)) if e.get("emo") else "?"
    r = k["rate"]; pace = max(0, 2.9 - r) * 0.5 + max(0, r - 6.8) * 0.5
    return round(k["mos"] - off - 5 * max(0, k.get("err", 0) - 0.02) - pace + min(1.0, max(0, e["low"] + 4) / 16) * 0.5 + (0.15 if top in calm else 0), 2)


def pick(d, order_file):
    T = {j["id"]: j["text"] for f in order_file for j in json.load(open(f))}
    E, K = json.load(open(d + "/ear.json")), json.load(open(d + "/check.json")); best = {}
    for i in T:
        if i in E and i in K: best.setdefault(i.split("__")[0], []).append((score(i.split("__")[0], E[i], K[i]), i))
    out = {}
    for c in A.CAST:
        r = sorted(best.get(c, []), reverse=True)
        if not r: continue
        s, i = r[0]; bad = s < 2.0
        out[c] = {"wav": os.path.abspath(f"{d}/{i}.wav"), "text": T[i], "score": s}
        print("✗" if bad else " ", c.ljust(13), A.CAST[c][1:], " | ".join(f"{x.split('__')[1]} {q} {E[x]['hz']}Hz 자연 {K[x]['mos']} 틀림 {K[x].get('err')} 무게 {E[x]['low']}" for q, x in r[:3]))
    json.dump(out, open(d + "/picks.json", "w"), ensure_ascii=False, indent=1)
    print("고름", len(out), "· 다시 뽑을 사람", [c for c, v in out.items() if v["score"] < 2.0])


if __name__ == "__main__":
    if sys.argv[1] == "order": order(sys.argv[2], int(sys.argv[3]), sys.argv[4:])
    else: pick(sys.argv[2], sys.argv[3:])
