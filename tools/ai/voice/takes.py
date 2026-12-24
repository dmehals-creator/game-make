"""대사 전부의 녹음 주문을 만들고, 여러 번 녹음한 것 가운데 가장 나은 것을 고른다.

  python takes.py order 나갈.json 본목소리.json 번수 [인물 …]    (본목소리.json = cast.py가 만든 것: 인물 → {"wav", "text", "moods": {"e": …, "s": …, "j": …}})
  python act.py 나갈.json 폴더 16  →  ear.py 폴더 · match.py 폴더  →  check.py 폴더 나갈.json
  python takes.py choose 고른폴더 본목소리.json 폴더 [폴더 …]     → 고른폴더/<인물>__<대사>.wav, 고른폴더/again.json(다시 녹음할 것)

세 번에 한 번은 영어가 아닌 지시(acting.py의 style2)로 녹음한다: 영어 지시는 감정이 크게 실리고, 우리말·중국어 지시는 낮고 자연스럽다.
대사마다 그 감정의 본보기(외침·슬픔·웃음)를 앞에 이어 말하게 해서, 같은 사람이 정말로 성내고 울고 웃는 것처럼 들리게 한다.
고르는 자: 그 감정이 실렸는가 · 본 목소리와 닮음(늘 같은 사람) · 사람됨(나이·걸걸함·굵기·높이) · 자연스러움 · 글 틀림.
기연에서 만나는 사람(e_*)은 대사가 하나뿐이라 본 목소리 없이 CAST와 연기 지시로 바로 녹음한다.
"""
import json, os, shutil, sys
import numpy as np
from common import voices
from fit import A, feel, pitch_off, type_off
from moods import mood

START = int(os.environ.get("TAKE", "1"))


def refs(p):
    d = json.load(open(p)); base = os.path.dirname(os.path.abspath(p))
    ab = lambda w: w if os.path.isabs(w) else os.path.join(base, w)
    return {c: dict(v, wav=ab(v["wav"]), moods={m: dict(q, wav=ab(q["wav"])) for m, q in v.get("moods", {}).items()}) for c, v in d.items()}


def order(out, ref, n, who):
    R, jobs, miss = refs(ref), [], set()
    for c, (_, ls) in voices().V.items():
        if who and c not in who and not any(w.startswith(c + "__") for w in who): continue
        v = A.SAME.get(c, c)
        for k, t in ls.items():
            if who and c not in who and f"{c}__{k}" not in who: continue
            solo = v.startswith("e_"); t = t.replace("…", "...")
            if not solo and v not in R: miss.add(c); continue
            m = mood(A.ACT[c][k], ls[k])
            for i in range(n):
                st = A.style2(c, m) if i % 3 == 2 else f"{A.ZH[v]}. {A.ACT[c][k]}" if solo and v in A.ZH and i % 2 else A.style(c, k)
                j = dict(id=f"{c}__{k}__t{START + i}", text=t, style=st, seed=START + i, cfg=2.0)
                if not solo:
                    p = R[v]["moods"].get(m) or R[v]
                    j.update(ref=R[v]["wav"], prompt=p["wav"], ptext=p["text"])
                jobs.append(j)
    json.dump(jobs, open(out, "w"), ensure_ascii=False, indent=0); print("주문", len(jobs), "건 · 본 목소리가 없는 사람", sorted(miss))


def voiceprints(R):
    import ear
    who = ear.Who(); out = {}
    for c, v in R.items(): y = ear.load(v["wav"]); out[c] = who(y / max(1e-3, np.abs(y).max()) * 0.7)
    return out


def score(c, m, x, e, k, same):
    man = A.SAME.get(c, c) not in A.FEMALE
    pace = max(0, 2.4 - k["rate"]) * 0.5 + max(0, k["rate"] - 7.8) * 0.5
    return (1.0 * min(k["mos"], 3.4) + 2.5 * min(same, .8) - 0.4 * pitch_off(c, m, e["hz"]) - (0.45 * type_off(c, x) if man else 0)
            + 0.55 * min(5.0, feel(m, x)) - 6 * max(0, k.get("err", 0) - .02) - pace + min(0.4, e["span"] / 28))


def choose(dst, ref, dirs):
    from match import measure
    R = refs(ref); os.makedirs(dst, exist_ok=True); best = {}; V = voices().V; vp = voiceprints(R)
    for d in dirs:
        E, K, X = json.load(open(d + "/ear.json")), json.load(open(d + "/check.json")), measure([d])
        for i, e in E.items():
            if i not in K or i not in X or i.count("__") < 2: continue
            c, k, _ = i.split("__")
            if c not in V or k not in V[c][1]: continue
            m = mood(A.ACT[c][k], V[c][1][k]); v = A.SAME.get(c, c)
            same = float(np.array(e["vec"]) @ vp[v]) if v in vp else .7
            best.setdefault((c, k), []).append((round(score(c, m, X[i], e, K[i], same), 2), f"{d}/{i}.wav", round(same, 2), K[i], e, X[i], m))
    again, rows = [], []
    for (c, k), r in sorted(best.items()):
        r.sort(key=lambda q: -q[0]); s, f, same, a, e, x, m = r[0]
        shutil.copy(f, f"{dst}/{c}__{k}.wav"); why = []
        if a.get("err", 0) > 0.09: why.append(f"틀림 {a['err']} “{a.get('heard', '')}”")
        if same < 0.45 and not c.startswith("e_"): why.append(f"닮음 {same}")
        if a["mos"] < 1.9: why.append(f"자연 {a['mos']}")
        if pitch_off(c, m, e["hz"]) > 4: why.append(f"높이 {e['hz']}Hz")
        if m != "c" and feel(m, x) < 0.6: why.append(f"감정 {m} {feel(m, x):.1f}")
        rows.append((c, k, s, same, a["mos"], e["hz"], feel(m, x), m))
        if why: again.append(f"{c}__{k}"); print("다시", c, k, "·", " · ".join(why))
    json.dump(again, open(dst + "/again.json", "w"), ensure_ascii=False)
    sm = [x[3] for x in rows if not x[0].startswith("e_")]
    print(f"고른 것 {len(rows)} · 다시 {len(again)} · 닮음 평균 {np.mean(sm):.2f}(가장 낮음 {min(sm):.2f}) · 자연 {np.mean([x[4] for x in rows]):.2f}")
    print("감정마다 실린 정도", {m: round(float(np.mean([x[6] for x in rows if x[7] == m])), 2) for m in "cesj" if any(x[7] == m for x in rows)})
    by = {}
    for x in rows: by.setdefault(x[0], []).append(x)
    for c, r in sorted(by.items()): print(c.ljust(13), "대사", len(r), "닮음 %.2f" % np.mean([x[3] for x in r]), "자연 %.1f" % np.mean([x[4] for x in r]), "높이", [x[5] for x in r][:12])


if __name__ == "__main__":
    if sys.argv[1] == "order": order(sys.argv[2], sys.argv[3], int(sys.argv[4]), sys.argv[5:])
    else: choose(sys.argv[2], sys.argv[3], sys.argv[4:])
