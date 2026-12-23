"""대사 전부의 녹음 주문을 만들고, 여러 번 녹음한 것 가운데 가장 나은 것을 고른다.

  python takes.py order 나갈.json 본목소리.json 번수 [인물 …]    (본목소리.json = cast.py의 picks.json 꼴: 인물 → {"wav": …})
  python act.py 나갈.json 폴더 16  →  ear.py 폴더  →  check.py 폴더 나갈.json
  python takes.py choose 고른폴더 본목소리.json 폴더 [폴더 …]     → 고른폴더/<인물>__<대사>.wav, 고른폴더/again.json(다시 녹음할 것)

고르는 자: 본 목소리와 닮음(늘 같은 사람) · 자연스러움 · 글 틀림 · 바라는 높낮이 · 연기 지시에 맞는 감정 · 밋밋하지 않은 억양.
기연에서 만나는 사람(e_*)은 대사가 하나뿐이라 본 목소리 없이 CAST와 연기 지시로 바로 녹음한다.
"""
import glob, importlib.util, json, os, re, shutil, sys
import numpy as np
from common import HERE, syl, voices

sp = importlib.util.spec_from_file_location("acting", os.path.join(HERE, "..", "acting.py"))
A = importlib.util.module_from_spec(sp); sp.loader.exec_module(A)
LOUD = re.compile(r"shout|roar|cry|bellow|battle|booming|thunder|loud|calling across|explosive|charge|order|command|warning")
WANT = [("분노", r"fur|rage|angr|roar|shout|battle cry|outrag|fierce|savage|harsh|defian|indignan|thunder|bark|menac|command|order"),
        ("기쁨", r"laugh|chuckl|cheer|joy|beam|smil|amus|delight|jok|grin|hearty|boast|exult|exhilar|triumph|pleased|tipsy|excited|warm|play"),
        ("슬픔", r"sad|sorrow|regret|grief|despair|tears|asham|sigh|weary|bitter|mourn|lonely|broken|fading|tired|haunted|disappoint|melanchol|exhaust|trembl"),
        ("놀람", r"stunned|shock|disbelief|amaz|horrified|alarm|panick|gasp|awe|wonder"),
        ("두려움", r"panick|afraid|scared|dread|nervous|fright|pleading|begging|anxious"),
        ("역겨움", r"sneer|scorn|contempt|mock|disdain|sarcas|icy|offended|cold"),
        ("담담", r"calm|quiet|steady|sober|plain|composed|respectful|firm|slow|gentle|dignified|formal|brief|polite|sincere|wise|patient|solemn")]


def refs(p):
    d = json.load(open(p)); base = os.path.dirname(os.path.abspath(p))
    return {c: v["wav"] if os.path.isabs(v["wav"]) else os.path.join(base, v["wav"]) for c, v in d.items()}


def loud(c, k):
    return bool(LOUD.search(A.ACT[c][k])) and k not in ("ev_dengtan",)


def order(out, ref, n, who):
    R, jobs, miss = refs(ref), [], set()
    for c, (_, ls) in voices().V.items():
        if who and c not in who and not any(w.startswith(c + "__") for w in who): continue
        v = A.SAME.get(c, c)
        for k, t in ls.items():
            if who and c not in who and f"{c}__{k}" not in who: continue
            solo = v.startswith("e_")
            if not solo and v not in R: miss.add(c); continue
            for i in range(n):
                st = A.CAST[v][0] + ". " + A.ACT[c][k][0].upper() + A.ACT[c][k][1:] if solo else A.style(c, k)
                j = dict(id=f"{c}__{k}__t{START + i}", text=t, style=st, seed=START + i, cfg=2.4 if loud(c, k) else 2.0)
                if not solo: j["ref"] = R[v]
                jobs.append(j)
    json.dump(jobs, open(out, "w"), ensure_ascii=False, indent=0); print("주문", len(jobs), "건 · 본 목소리가 없는 사람", sorted(miss))


def wanted(c, k):
    st = A.ACT[c][k].lower(); w = [e for e, r in WANT if re.search(r, st)]
    return w or ["담담"]


def choose(dst, ref, dirs):
    R = refs(ref); os.makedirs(dst, exist_ok=True); best = {}; rv = {}
    # 본 목소리의 지문: ear.json에 있으면 그것을, 없으면 새로 잰다
    need = {A.SAME.get(c, c) for c in voices().V}
    who = None
    for c in need:
        if c not in R: continue
        ej = os.path.join(os.path.dirname(R[c]), "ear.json"); n = os.path.splitext(os.path.basename(R[c]))[0]
        e = json.load(open(ej)) if os.path.exists(ej) else {}
        if n in e: rv[c] = np.array(e[n]["vec"]); continue
        import ear
        who = who or ear.Who(); y = ear.load(R[c]); rv[c] = who(y / max(1e-3, np.abs(y).max()) * 0.7)
    for d in dirs:
        E, K = json.load(open(d + "/ear.json")), json.load(open(d + "/check.json"))
        for i, e in E.items():
            if i not in K or i.count("__") < 2: continue
            c, k, _ = i.split("__"); a = K[i]
            if c not in A.ACT or k not in A.ACT[c]: continue
            v = A.SAME.get(c, c); _, lo, hi = A.CAST[v]; big = loud(c, k)
            hi2 = hi * (1.42 if big else 1.10)
            off = max(0, e["hz"] - hi2) / hi2 * 4 + max(0, lo * 0.92 - e["hz"]) / lo * 2
            x = np.array(e["vec"]); same = float(x @ rv[v] / np.linalg.norm(x) / np.linalg.norm(rv[v])) if v in rv else 0.7
            emo = e.get("emo") or {}; w = wanted(c, k); hit = sum(emo.get(q, 0) for q in w)
            r = a["rate"]; pace = max(0, 2.4 - r) * 0.5 + max(0, r - 7.6) * 0.5
            s = a["mos"] * 0.7 + same * 2.4 - off - a.get("err", 0) * 5 - pace + 0.45 * hit + min(0.45, e["span"] / 28) + min(1.0, max(0, e["low"] + 4) / 16) * 0.3
            best.setdefault((c, k), []).append((round(s, 2), f"{d}/{i}.wav", round(same, 2), a, e, round(hit, 2)))
    again, rows = [], []
    for (c, k), r in sorted(best.items()):
        r.sort(key=lambda q: -q[0]); s, f, same, a, e, hit = r[0]
        shutil.copy(f, f"{dst}/{c}__{k}.wav")
        _, lo, hi = A.CAST[A.SAME.get(c, c)]; why = []
        if a.get("err", 0) > 0.09: why.append(f"틀림 {a['err']} “{a.get('heard', '')}”")
        if same < 0.5 and not c.startswith("e_"): why.append(f"닮음 {same}")
        if a["mos"] < 2.1: why.append(f"자연 {a['mos']}")
        if e["hz"] > hi * (1.7 if loud(c, k) else 1.3): why.append(f"높음 {e['hz']}Hz")
        rows.append((c, k, s, same, a["mos"], e["hz"], hit))
        if why: again.append(f"{c}__{k}"); print("다시", c, k, "·", " · ".join(why))
    json.dump(again, open(dst + "/again.json", "w"), ensure_ascii=False)
    sm = [x[3] for x in rows if not x[0].startswith("e_")]
    print(f"고른 것 {len(rows)} · 다시 {len(again)} · 닮음 평균 {np.mean(sm):.2f}(가장 낮음 {min(sm):.2f}) · 자연 {np.mean([x[4] for x in rows]):.2f} · 바란 감정 {np.mean([x[6] for x in rows]):.2f}")
    by = {}
    for x in rows: by.setdefault(x[0], []).append(x)
    for c, r in sorted(by.items()): print(c.ljust(13), "대사", len(r), "닮음 %.2f" % np.mean([x[3] for x in r]), "자연 %.1f" % np.mean([x[4] for x in r]), "높이", [x[5] for x in r][:12], A.CAST[A.SAME.get(c, c)][1:])


START = int(os.environ.get("TAKE", "1"))
if __name__ == "__main__":
    if sys.argv[1] == "order": order(sys.argv[2], sys.argv[3], int(sys.argv[4]), sys.argv[5:])
    else: choose(sys.argv[2], sys.argv[3], sys.argv[4:])
