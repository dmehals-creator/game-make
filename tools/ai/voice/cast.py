"""본 목소리 후보의 주문을 만들고 고른다(VoxCPM2로 글에서 새 목소리를 만든다).

  python cast.py order 나갈.json 후보수 [인물 …]        → act.py 나갈.json 폴더 16 → ear.py · match.py 폴더 → check.py 폴더 나갈.json
  python cast.py pick 폴더 나갈.json [나갈.json …]      → 폴더/picks.json(인물 → 고른 wav와 글)과 표
  python cast.py moods 본목소리.json 나갈.json 번수 [인물 …]   → 감정 본보기의 주문: 그 사람의 대사에 있는 외침·슬픔·웃음을 같은 목소리로 한 번씩
  python cast.py bind 본목소리.json 폴더 나갈.json      → 가장 나은 본보기를 골라 본목소리.json의 "moods"에 적는다

- 견본 글에는 느낌표와 웃음소리를 넣지 않는다. 들어가면 외치느라 소리가 두 배 가까이 높아져 걸걸한 장수가 새된 목소리가 된다(12/24에 잼).
- CAST에도 loud·booming·roaring·shouting을 적지 않는다. 굵기·걸걸함·나이·말하는 맛만 적는다. 외침은 감정 본보기로 따로 녹음한다.
"""
import json, os, re, sys
from common import syl, voices
from fit import A, feel, pitch_off, type_off
from moods import FEEL, TEXT, mood

SKIP = {"fall", "refuse", "refuse2", "betray", "taunt", "sally", "skill", "enter", "news", "news_bad"}
SPEECH = {"책사": "선비", "문관": "선비", "노인": "노인", "노파": "노인", "여인": "여인"}          # 사람됨 → 감정 본보기 글의 말씨(없으면 장수)
EXTRA = ["", ". Very expressive, lively natural rhythm, talking to someone he knows", ". Dramatic, proud, with telling pauses"]


def sample(c, V):
    """차분한 말 둘(음절 24~40). 느낌표와 웃음은 뺀다"""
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
    return plain(re.sub(r"(으?하|허|호|클|흐){2,}[!,.… ]*", "", t).replace("!", "."))


def plain(t):
    return t.replace("…", "...").strip()


def order(out, n, who):
    V = voices().V; jobs = []
    for c, (d, _) in A.CAST.items():
        if c not in V or c.startswith("e_") or (who and c not in who): continue      # 기연 인물은 대사가 하나뿐이라 takes.py가 바로 녹음한다
        t = sample(c, V)
        for i in range(n):
            jobs.append(dict(id=f"{c}__r{i}", text=t, style=d + EXTRA[i % 3], seed=11 + i))
    jobs.sort(key=lambda j: syl(j["text"]))
    json.dump(jobs, open(out, "w"), ensure_ascii=False, indent=1); print("주문", len(jobs), "건", len({j["id"].split("__")[0] for j in jobs}), "명")


def data(d):
    from match import measure
    return measure([d]), json.load(open(d + "/ear.json")), json.load(open(d + "/check.json"))


def score(c, m, x, e, k):
    """사람됨(높이·나이·걸걸함·굵기) − 벗어난 만큼, 연기, 자연스러움, 글을 틀리지 않은 것"""
    man = A.SAME.get(c, c) not in A.FEMALE
    pace = max(0, 2.7 - k["rate"]) * 0.5 + max(0, k["rate"] - 7.4) * 0.5
    return round(k["mos"] * 0.9 - 0.45 * pitch_off(c, m, e["hz"]) - (0.9 * type_off(c, x) if man else 0) + 0.45 * min(4.0, feel(m, x))
                 - 5 * max(0, k.get("err", 0) - 0.03) - pace + min(0.5, e["span"] / 24), 2)


def pick(d, files):
    T = {j["id"]: j["text"] for f in files for j in json.load(open(f))}
    X, E, K = data(d); best = {}
    for i in T:
        c = i.split("__")[0]
        if i in E and i in K and i in X: best.setdefault(c, []).append((score(c, "c", X[i], E[i], K[i]), i))
    out = {}
    for c in A.CAST:
        r = sorted(best.get(c, []), reverse=True)
        if not r: continue
        s, i = r[0]; weak = pitch_off(c, "c", E[i]["hz"]) > 2 or (c not in A.FEMALE and type_off(c, X[i]) > 1.2) or K[i]["mos"] < 2.2
        out[c] = {"wav": os.path.abspath(f"{d}/{i}.wav"), "text": T[i], "score": s, "weak": weak}
        print("✗" if weak else " ", c.ljust(13), A.CAST[c][1], " | ".join(f"{q.split('__')[1]} {p} {E[q]['hz']}Hz 나이{X[q]['나이']} 걸걸{X[q]['걸걸']} 굵기{X[q]['굵기']} 연기{X[q]['연기']} 자연{K[q]['mos']} 틀림{K[q].get('err')}" for p, q in r[:3]))
    json.dump(out, open(d + "/picks.json", "w"), ensure_ascii=False, indent=1)
    print("고름", len(out), "· 다시 뽑을 사람", [c for c, v in out.items() if v["weak"]])


def moods(ref, out, n, who):
    R = json.load(open(ref)); base = os.path.dirname(os.path.abspath(ref)); V = voices().V; jobs = []
    need = {}
    for c, (_, ls) in V.items():
        v = A.SAME.get(c, c)
        if v.startswith("e_") or v not in R or (who and v not in who): continue
        need.setdefault(v, set()).update(mood(A.ACT[c][k], t) for k, t in ls.items())
    for c, ms in need.items():
        typ = A.CAST[c][1]; tx = TEXT[SPEECH.get(typ, "장수")]
        for m in sorted(ms - {"c"}):
            for i in range(n):
                jobs.append(dict(id=f"{c}__{m}{START + i}", text=plain(tx[m]), style=f"{A.CAST[c][0]}. {FEEL[m]}", ref=os.path.join(base, R[c]["wav"]), seed=START + i, cfg=2.0))
    json.dump(jobs, open(out, "w"), ensure_ascii=False, indent=1); print("감정 본보기", len(jobs), "건", len(need), "명")


def bind(ref, d, files):
    import numpy as np
    R = json.load(open(ref)); base = os.path.dirname(os.path.abspath(ref)); T = {j["id"]: j["text"] for f in files for j in json.load(open(f))}
    X, E, K = data(d); V = {}; best = {}; bad = []
    import ear
    who = ear.Who()
    for i in T:
        if i not in E or i not in K or i not in X: continue
        c, m = i.split("__"); m = m[0]
        if c not in V: y = ear.load(os.path.join(base, R[c]["wav"])); V[c] = who(y / max(1e-3, np.abs(y).max()) * 0.7)
        same = float(np.array(E[i]["vec"]) @ V[c])
        best.setdefault((c, m), []).append((round(score(c, m, X[i], E[i], K[i]) + 3.0 * min(same, .75), 2), i, round(same, 2)))
    for (c, m), r in sorted(best.items()):
        r.sort(reverse=True); s, i, same = r[0]
        R[c].setdefault("moods", {})[m] = {"wav": os.path.relpath(os.path.abspath(f"{d}/{i}.wav"), base), "text": T[i]}
        if same < .45 or pitch_off(c, m, E[i]["hz"]) > 2.5: bad.append(f"{c}__{m}")
        print(c.ljust(13), m, i.split("__")[1], s, f"닮음 {same} {E[i]['hz']}Hz 용맹{X[i]['용맹']} 슬픔{X[i]['슬픔']} 호탕{X[i]['호탕']} 연기{X[i]['연기']} 자연{K[i]['mos']}", "✗" if bad and bad[-1] == f"{c}__{m}" else "")
    json.dump(R, open(ref, "w"), ensure_ascii=False, indent=1); print("감정 본보기를 적음", len(best), "· 아쉬운 것", bad)


START = int(os.environ.get("TAKE", "1"))
if __name__ == "__main__":
    a = sys.argv
    if a[1] == "order": order(a[2], int(a[3]), a[4:])
    elif a[1] == "pick": pick(a[2], a[3:])
    elif a[1] == "moods": moods(a[2], a[3], int(a[4]), a[5:])
    else: bind(a[2], a[3], a[4:])
