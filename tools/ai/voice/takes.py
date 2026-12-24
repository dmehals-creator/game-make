"""대사 전부의 녹음 주문을 만들고, 여러 번 녹음한 것 가운데 가장 나은 것을 고른다.

  python takes.py order 나갈.json 본목소리.json 번수 [인물 …] [--anchors | --rest] [--not 인물,…] [--skip 고른폴더]
        (본목소리.json = 인물 → {"wav", "text", "moods": {"e": …, "s": …, "j": …}})
  python act.py 나갈.json 폴더 16  →  ear.py 폴더 · match.py 폴더 · check.py 폴더 나갈.json --sound
  python takes.py short 본목소리.json 폴더 2      → 폴더/short.json(대사마다 나은 것 둘) → check.py 폴더 나갈.json --only 폴더/short.json(받아쓰기)
  python takes.py choose 고른폴더 본목소리.json 폴더 [폴더 …]     → 고른폴더/<인물>__<대사>.wav, 고른폴더/again.json(다시 녹음할 것)
  python takes.py bind 본목소리.json 고른폴더      → 잘 녹음된 외침·슬픔·웃음 대사를 그 사람의 본보기("moods")로 적는다

차례: ① --anchors 로 사람마다 외침·슬픔·웃음 대사를 하나씩 여러 번 녹음해 고르고 bind → ② --rest 로 나머지를 본보기에 이어 말하게 한다.
이어 말하기(prompt)는 자연스러움과 닮음을 올린다(12/24에 번쾌로 잼: 자연 2.7 → 3.2, 닮음 .69 → .80). 짧은 말은 가끔 딴 사람처럼 나오므로 닮음으로 걸러 낸다.
세 번 가운데 한 번은 영어가 아닌 지시(acting.py의 style2)로 — 영어 지시는 감정이 크게 실리고, 우리말·중국어 지시는 낮고 자연스럽다 — 한 번은 이어 말하지 않고 본 목소리만으로 녹음한다.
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


def anchors(R):
    """감정마다 본보기로 삼을 대사 하나: 그 감정의 대사 가운데 길이가 알맞은 것(열여덟 글자쯤 — 너무 짧으면 목소리가 흔들리고 길면 느리다)"""
    from common import syl
    out = {}
    for c, (_, ls) in voices().V.items():
        v = A.SAME.get(c, c)
        if v.startswith("e_") or v not in R: continue
        for k, t in ls.items():
            m = mood(A.ACT[c][k], t)
            if m == "c" or m in R[v]["moods"]: continue
            d = abs(syl(t) - 18)
            if (v, m) not in out or d < out[v, m][0]: out[v, m] = (d, f"{c}__{k}")
    return {i: (v, m) for (v, m), (_, i) in out.items()}


def order(out, ref, n, who, only="", skip="", no=()):
    R, jobs, miss = refs(ref), [], set(); AN = anchors(R) if only else {}
    for c, (_, ls) in voices().V.items():
        if c in no or who and c not in who and not any(w.startswith(c + "__") for w in who): continue
        v = A.SAME.get(c, c)
        for k, t in ls.items():
            if who and c not in who and f"{c}__{k}" not in who: continue
            solo = v.startswith("e_"); t = t.replace("…", "...")
            if only and (f"{c}__{k}" in AN or solo) != (only == "anchors"): continue      # 기연 인물(대사 하나)은 본보기와 함께 먼저
            if skip and os.path.exists(f"{skip}/{c}__{k}.wav"): continue
            if not solo and v not in R: miss.add(c); continue
            m = mood(A.ACT[c][k], ls[k])
            for i in range(n):
                st = A.style2(c, m) if i % 3 == 1 and not solo else f"{A.ZH[v]}. {A.ACT[c][k]}" if solo and v in A.ZH and i % 2 else A.style(c, k)
                j = dict(id=f"{c}__{k}__t{START + i}", text=t, style=st, seed=START + i, cfg=2.0)
                if not solo:
                    j["ref"] = R[v]["wav"]; p = R[v]["moods"].get(m) or (R[v] if m == "c" else None)
                    if p and i % 3 != 2: j.update(prompt=p["wav"], ptext=p["text"])
                jobs.append(j)
    json.dump(jobs, open(out, "w"), ensure_ascii=False, indent=0); print("주문", len(jobs), "건 · 본 목소리가 없는 사람", sorted(miss))


def bind(ref, picked):
    d = json.load(open(ref)); R = refs(ref); V = voices().V; bad = set(json.load(open(picked + "/again.json"))); n = 0
    for i, (v, m) in anchors(R).items():
        f = f"{picked}/{i}.wav"; c, k = i.split("__")
        if not os.path.exists(f) or i in bad: print("본보기 없음", i, m); continue
        d[v].setdefault("moods", {})[m] = {"wav": os.path.abspath(f), "text": V[c][1][k].replace("…", "...")}; n += 1
    json.dump(d, open(ref, "w"), ensure_ascii=False, indent=1); print("본보기를 적음", n)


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


def listen(ref, dirs, heard=True):
    """폴더들의 녹음에 점수를 매긴다 → (인물, 대사) → [(점수, 파일, 닮음, 잰 것 …)]. heard = 받아쓰기까지 끝난 것만"""
    from match import measure
    R = refs(ref); best = {}; V = voices().V; vp = voiceprints(R)
    for d in dirs:
        E, K, X = json.load(open(d + "/ear.json")), json.load(open(d + "/check.json")), measure([d])
        for i, e in E.items():
            if i not in K or i not in X or i.count("__") < 2 or heard and "err" not in K[i]: continue
            c, k, _ = i.split("__")
            if c not in V or k not in V[c][1]: continue
            m = mood(A.ACT[c][k], V[c][1][k]); v = A.SAME.get(c, c)
            same = float(np.array(e["vec"]) @ vp[v]) if v in vp else .7
            best.setdefault((c, k), []).append((round(score(c, m, X[i], e, K[i], same), 2), f"{d}/{i}.wav", round(same, 2), K[i], e, X[i], m))
    for r in best.values(): r.sort(key=lambda q: -q[0])
    return best


def short(ref, d, n):
    b = listen(ref, [d], heard=False); ids = [os.path.basename(q[1])[:-4] for r in b.values() for q in r[:n]]
    json.dump(ids, open(d + "/short.json", "w"), ensure_ascii=False); print("받아쓸 것", len(ids))


def choose(dst, ref, dirs):
    os.makedirs(dst, exist_ok=True); best = listen(ref, dirs); again, rows = [], []
    for (c, k), r in sorted(best.items()):
        s, f, same, a, e, x, m = r[0]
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
    a = sys.argv[1:]; take = lambda k, d="": (a.pop(a.index(k) + 1), a.remove(k))[0] if k in a else d
    if a[0] == "order":
        only = next((k[2:] for k in ("--anchors", "--rest") if k in a), ""); a = [q for q in a if q not in ("--anchors", "--rest")]
        skip, no = take("--skip"), tuple(take("--not").split(","))
        order(a[1], a[2], int(a[3]), a[4:], only, skip, no)
    elif a[0] == "bind": bind(a[1], a[2])
    elif a[0] == "short": short(a[1], a[2], int(a[3]) if len(a) > 3 else 2)
    else: choose(a[1], a[2], a[3:])
