"""대사 전부의 녹음 주문을 만들고, 여러 번 녹음한 것 가운데 가장 나은 것을 고른다.

  python takes.py order 나갈.json 본목소리.json 번수 [인물 또는 인물__대사 …] [--not 인물,…] [--skip 고른폴더] [--again 고른폴더]
        (본목소리.json = 인물 → {"wav", "text", "moods": {"e": …, "s": …, "j": …}})
  python act.py 나갈.json 폴더 16  →  ear.py 폴더 · match.py 폴더 · man.py 폴더 · check.py 폴더 나갈.json --sound
  python takes.py short 본목소리.json 폴더 2      → 폴더/short.json(대사마다 나은 것 둘) → check.py 폴더 나갈.json --only 폴더/short.json(받아쓰기)
  python takes.py choose 고른폴더 본목소리.json 폴더 [폴더 …]     → 고른폴더/<인물>__<대사>.wav, 고른폴더/again.json(다시 녹음할 것)
  python takes.py bind 본목소리.json 고른폴더      → 잘 녹음된 외침·슬픔·웃음 대사를 그 사람의 본보기("moods")로 적는다

차례: ① order … 2 로 모든 대사를 두 번씩(중국어·영어 지시) → 재고 choose → bind(사람과 감정마다 가장 잘된 대사를 본보기로) → ② TAKE=3 order … 2 --again 고른폴더 로 모자란 것만 본보기에 이어 다시.
이어 말하기(prompt)는 자연스러움과 닮음을 올린다(12/24에 번쾌로 잼: 자연 2.7 → 3.2, 닮음 .69 → .80). 짧은 말은 가끔 딴 사람처럼 나오므로 닮음으로 걸러 낸다.
지시는 홀수 번째는 중국어(낮고 늙은 소리·외침에 세다), 짝수 번째는 영어(울음·떨림에 세다). 우리말 지시는 연기가 절반도 안 실려 쓰지 않는다(12/24에 잼).
셋째 번부터 이어 말하기를 쓰고, 앞의 두 번은 본 목소리만 준다(이어 말하면 앞의 말투에 끌려 연기가 얌전해지는 일이 있다).
고르는 자: 그 감정이 실렸는가 · 본 목소리와 닮음(늘 같은 사람) · 사람됨(나이·걸걸함·굵기·높이) · 자연스러움 · 글 틀림.
기연에서 만나는 사람(e_*)은 대사가 하나뿐이라 본 목소리 없이 CAST와 연기 지시로 바로 녹음한다.
"""
import json, os, shutil, sys
import numpy as np
from common import voices
from fit import A, feel, pitch_off, type_off
from man import FEM
from moods import feeling

START = int(os.environ.get("TAKE", "1"))
WANT = {"c": .8, "e": 2.6, "s": 2.2, "j": 1.4}      # 감정마다 이만큼은 실려야 한다(fit.feel) — 못 미치면 다시 녹음
WOMEN = {c for c in A.ACT if A.SAME.get(c, c) in A.FEMALE}


def refs(p):
    d = json.load(open(p)); base = os.path.dirname(os.path.abspath(p))
    ab = lambda w: w if os.path.isabs(w) else os.path.join(base, w)
    return {c: dict(v, wav=ab(v["wav"]), moods={m: dict(q, wav=ab(q["wav"])) for m, q in v.get("moods", {}).items()}) for c, v in d.items()}


def order(out, ref, n, who, skip="", no=(), again=""):
    """skip = 이미 고른 것이 있는 폴더(있으면 건너뜀) · again = 고른 폴더(again.json에 남은 것만 다시)"""
    R, jobs, miss = refs(ref), [], set()
    left = set(json.load(open(again + "/again.json"))) if again else None
    for c, (_, ls) in voices().V.items():
        if c in no or who and c not in who and not any(w.startswith(c + "__") for w in who): continue
        v = A.SAME.get(c, c)
        for k, t in ls.items():
            if who and c not in who and f"{c}__{k}" not in who: continue
            solo = v.startswith("e_") or v in A.SOLO and v not in R and k == "greet"; t = t.replace("…", "...")
            if left is not None and f"{c}__{k}" not in left: continue
            if skip and os.path.exists(f"{skip}/{c}__{k}.wav"): continue
            if not solo and v not in R: miss.add(c); continue
            m = feeling(A, c, k, ls[k])
            for i in range(n):
                st = A.style_zh(c, k, m) if (START + i) % 2 else A.style(c, k, m)
                j = dict(id=f"{c}__{k}__t{START + i}", text=t, style=st, seed=START + i, cfg=2.0)
                if not solo:
                    j["ref"] = R[v]["wav"]; p = R[v]["moods"].get(m) or (R[v] if m == "c" else None)
                    if p and START + i >= 3: j.update(prompt=p["wav"], ptext=p["text"])
                jobs.append(j)
    json.dump(jobs, open(out, "w"), ensure_ascii=False, indent=0); print("주문", len(jobs), "건 · 본 목소리가 없는 사람", sorted(miss))


def bind(ref, picked):
    """사람과 감정마다 가장 점수가 높은 대사(여덟~서른 글자)를 본보기로 적는다. 이미 있는 본보기는 그대로 둔다"""
    from common import syl
    d = json.load(open(ref)); R = refs(ref); V = voices().V; best = {}; n = 0
    for c, k, sc, m, ok in json.load(open(picked + "/pick.json")):
        v = A.SAME.get(c, c)
        if ok and v in R and m not in R[v]["moods"] and 8 <= syl(V[c][1][k]) <= 30 and sc > best.get((v, m), (-9,))[0]: best[v, m] = (sc, c, k)
    for (v, m), (_, c, k) in sorted(best.items()):
        d[v].setdefault("moods", {})[m] = {"wav": os.path.abspath(f"{picked}/{c}__{k}.wav"), "text": V[c][1][k].replace("…", "...")}; n += 1
    json.dump(d, open(ref, "w"), ensure_ascii=False, indent=1); print("본보기를 적음", n)


def voiceprints(R):
    import ear
    who = ear.Who(); out = {}
    for c, v in R.items(): y = ear.load(v["wav"]); out[c] = who(y / max(1e-3, np.abs(y).max()) * 0.7)
    return out


def score(c, m, x, e, k, same):
    man = A.SAME.get(c, c) not in A.FEMALE
    pace = max(0, (1.6 if m == "s" else 2.2) - k["rate"]) * 0.5 + max(0, k["rate"] - 7.8) * 0.5
    # 자연스러움보다 연기에 무게를 둔다: 운영자가 고른 다섯은 셋 가운데 더 거칠고 감정이 큰 쪽이었고, 그래도 "연기를 더 크게"였다(12/24)
    return (.8 * min(k["mos"], 3.2) + 2.5 * min(same, .75) - 0.4 * pitch_off(c, m, e["hz"]) - (0.45 * type_off(c, x) if man else 0)
            + .75 * min(5.5, feel(m, x)) + .3 * min(4.0, x["연기"]) - 6 * max(0, k.get("err", 0) - .02) - pace + min(0.4, e["span"] / 28)
            - 5 * max(0, (.5 if m == "s" else .62) - e["voi"]))      # 목소리 없이 쉰 숨소리만 남은 것


# 흠의 무게: 연기가 조금 작은 것보다 여자처럼 들리는 남자, 딴 사람 같은 소리, 글이 틀린 것이 훨씬 나쁘다(12/26: 연기가 크다고 그런 것이 뽑히던 일)
HEAVY = {"여자처럼": 3.5, "속삭임": 3.0, "닮음": 2.5, "높이": 2.5, "틀림": 2.5, "울림": 2.5, "자연": 1.2}


def weigh(why, mos):
    """흠들이 깎는 점수. 잡음이 심한 것(자연 1.6 아래)은 더 깎는다"""
    return sum(HEAVY.get(w.split(" ")[0], 1.0) for w in why) + (2.0 if mos < 1.6 else 0.0)


def faults(c, m, x, e, k, same):
    """이대로 쓰면 안 되는 까닭들(없으면 빈 목록)"""
    why = []
    if k.get("err", 0) > 0.09: why.append(f"틀림 {k['err']} “{k.get('heard', '')}”")
    if same < 0.45 and not c.startswith("e_") and k.get("ref", True): why.append(f"닮음 {same:.2f}")
    if k["mos"] < 1.9: why.append(f"자연 {k['mos']}")
    if pitch_off(c, m, e["hz"]) > 4: why.append(f"높이 {e['hz']}Hz")
    if e["voi"] < .5: why.append(f"울림 {e['voi']}")
    if feel(m, x) < WANT[m]: why.append(f"감정 {m} {feel(m, x):.1f}")
    if k.get("low", 1) < .013: why.append(f"속삭임 {k['low']}")            # 목청이 울리지 않는 녹음(man.py의 low)
    if c not in WOMEN and k.get("fem", -9) > FEM: why.append(f"여자처럼 들림 {k['fem']:+.1f}")
    if c not in WOMEN and type_off(c, x) > 1.6: why.append(f"사람됨 {type_off(c, x):.1f}(나이 {x['나이']})")
    return why


def listen(ref, dirs, heard=True):
    """폴더들의 녹음에 점수를 매긴다 → (인물, 대사) → [(점수, 파일, 닮음, 잰 것 …)]. heard = 받아쓰기까지 끝난 것만"""
    from match import measure
    R = refs(ref); best = {}; V = voices().V; vp = voiceprints(R)
    for d in dirs:
        E, K, X = json.load(open(d + "/ear.json")), json.load(open(d + "/check.json")), measure([d])
        for i, r in (json.load(open(d + "/man.json")) if os.path.exists(d + "/man.json") else {}).items():
            if i in K: K[i].update({n: r[n] for n in ("fem", "low") if n in r})
        for i, e in E.items():
            if i not in K or i not in X or i.count("__") < 2 or heard and "err" not in K[i]: continue
            c, k, _ = i.split("__")
            if c not in V or k not in V[c][1]: continue
            m = feeling(A, c, k, V[c][1][k]); v = A.SAME.get(c, c)
            same = float(np.array(e["vec"]) @ vp[v]) if v in vp else .7
            # 흠이 있는 녹음은 점수가 높아도 흠 없는 것에 자리를 내준다(크게 질렀지만 딴 사람 같은 것이 뽑히던 일)
            sc = score(c, m, X[i], e, K[i], same) - weigh(faults(c, m, X[i], e, K[i], same), K[i]["mos"])
            if c not in WOMEN: sc -= .8 * max(0, K[i].get("fem", -9) + 1.0)      # 남자는 남자답게 들리는 쪽으로
            best.setdefault((c, k), []).append((round(sc, 2), f"{d}/{i}.wav", round(same, 2), K[i], e, X[i], m))
    for r in best.values(): r.sort(key=lambda q: -q[0])
    return best


def short(ref, d, n):
    b = listen(ref, [d], heard=False); ids = [os.path.basename(q[1])[:-4] for r in b.values() for q in r[:n]]
    json.dump(ids, open(d + "/short.json", "w"), ensure_ascii=False); print("받아쓸 것", len(ids))


def choose(dst, ref, dirs):
    """대사마다 가장 나은 것을 dst에. 다시 녹음할 것 = 글이 틀렸거나, 딴 사람 같거나, 연기가 작은 것"""
    os.makedirs(dst, exist_ok=True); best = listen(ref, dirs); again, rows = [], []
    for (c, k), r in sorted(best.items()):
        s, f, same, a, e, x, m = r[0]
        shutil.copy(f, f"{dst}/{c}__{k}.wav"); why = faults(c, m, x, e, a, same)
        rows.append((c, k, s, same, a["mos"], e["hz"], feel(m, x), m))
        if why: again.append(f"{c}__{k}"); print("다시", c, k, "·", " · ".join(why))
    json.dump(again, open(dst + "/again.json", "w"), ensure_ascii=False)
    json.dump([(c, k, s, m, f"{c}__{k}" not in again) for c, k, s, _, _, _, _, m in rows], open(dst + "/pick.json", "w"), ensure_ascii=False)
    sm = [x[3] for x in rows if not x[0].startswith("e_")]
    print(f"고른 것 {len(rows)} · 다시 {len(again)} · 닮음 평균 {np.mean(sm):.2f}(가장 낮음 {min(sm):.2f}) · 자연 {np.mean([x[4] for x in rows]):.2f}")
    print("감정마다 실린 정도", {m: round(float(np.mean([x[6] for x in rows if x[7] == m])), 2) for m in "cesj" if any(x[7] == m for x in rows)})
    by = {}
    for x in rows: by.setdefault(x[0], []).append(x)
    for c, r in sorted(by.items()): print(c.ljust(13), "대사", len(r), "닮음 %.2f" % np.mean([x[3] for x in r]), "자연 %.1f" % np.mean([x[4] for x in r]), "높이", [x[5] for x in r][:12])


if __name__ == "__main__":
    a = sys.argv[1:]; take = lambda k, d="": (a.pop(a.index(k) + 1), a.remove(k))[0] if k in a else d
    if a[0] == "order":
        skip, no, again = take("--skip"), tuple(take("--not").split(",")), take("--again")
        order(a[1], a[2], int(a[3]), a[4:], skip, no, again)
    elif a[0] == "bind": bind(a[1], a[2])
    elif a[0] == "short": short(a[1], a[2], int(a[3]) if len(a) > 3 else 2)
    else: choose(a[1], a[2], a[3:])
