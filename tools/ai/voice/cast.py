"""본 목소리 후보의 주문을 만들고 고른다(VoxCPM2로 글에서 새 목소리를 만든다).

  python cast.py order 나갈.json 후보수 [인물 …]        → act.py 나갈.json 폴더 16 → ear.py · match.py 폴더 → check.py 폴더 나갈.json
  python cast.py pick 폴더 나갈.json [나갈.json …]      → 폴더/picks.json(인물 → 고른 wav와 글)과 표
  python cast.py moods 본목소리.json 나갈.json 번수 [인물 …]   → 감정 본보기의 주문: 그 사람의 대사에 있는 외침·슬픔·웃음을 같은 목소리로 한 번씩
  python cast.py bind 본목소리.json 폴더 나갈.json      → 가장 나은 본보기를 골라 본목소리.json의 "moods"에 적는다

- 견본 글은 '평소에 하는 말'(CALM)로 한다. 느낌표·웃음은 물론 싸움·자랑·한탄을 읽혀도 외치느라 소리가 두 배 가까이 높아져
  걸걸한 장수가 새된 목소리가 된다(12/24에 항우로 잼: 172Hz 아래로 낮게 나온 것이 싸움 글은 열두 번 가운데 한 번, 평소 말은 열다섯 번 가운데 일곱 번).
- 노인은 점잖게 아뢰는 글("이 늙은이가 한 말씀…")과 중국어 지시(acting.py의 ZH)가 가장 낮고 늙게 나왔다(12/24에 범증으로 잼: 172Hz 아래가
  중국어 네 번 가운데 네 번, 영어 여덟 번 가운데 세 번, 우리말 네 번 가운데 없음). "허어…"로 여는 글은 웃음이 섞여 높아진다.
- CAST에도 loud·booming·roaring·shouting을 적지 않는다. 굵기·걸걸함·나이·말하는 맛만 적는다. 외침은 감정 본보기로 따로 녹음한다.
"""
import json, os, sys
from common import syl, voices
from fit import A, feel, pitch_off, type_off
from moods import FEEL, TEXT, mood

START = int(os.environ.get("TAKE", "1"))
SPEECH = {"책사": "선비", "문관": "선비", "노인": "노인", "노파": "노인", "여인": "여인"}          # 사람됨 → 감정 본보기 글의 말씨(없으면 장수)
EXTRA = ["", ". Lively, natural rhythm, talking to someone he knows", ". From the chest, relaxed, with telling pauses"]


CALM = {
    "장수": ["밥은 먹었소? 날이 차니, 불 곁으로 오시오. 내일 길은, 내가 앞장서겠소.", "말은 배불리 먹였소. 비가 오기 전에, 강을 건넙시다. 나만 따라오시오."],
    "선비": ["먼 길을 오셨습니다. 차 한 잔 드시지요. 서두를 일은, 없습니다.", "이 글을 읽어 보십시오. 답은, 늘 가까운 데 있습니다. 천천히 생각하십시오."],
    "노인": ["공자, 이 늙은이가 한 말씀 드리겠소. 길을, 서두르시면 아니 되오.", "공자, 이 늙은이의 말을, 부디 흘려듣지 마시오. 때는, 저절로 오는 법이오."],
    "여인": ["바람이 찹니다. 이리 가까이 오셔요. 제가, 불을 밝히겠습니다.", "꽃이 졌습니다. 그래도, 내년 봄이면 다시 피겠지요. 함께 보아요."],
    "노파": ["배가 고팠구먼. 어여 먹게. 젊은 사람이, 굶으면 못쓰네.", "이 강물이 차도, 빨래는 해야지. 자네는, 어디서 왔는가."]}


def sample(c, i=0):
    """평소에 하는 말(느낌표·웃음·싸움 없이). i번째 후보마다 두 글을 번갈아"""
    typ = A.CAST[c][1]; k = "노파" if typ == "노파" else SPEECH.get(typ, "장수")
    return plain(CALM[k][i % 2])


def plain(t):
    return t.replace("…", "...").strip()


def order(out, n, who):
    V = voices().V; jobs = []
    for c, (d, _) in A.CAST.items():
        if c not in V or c.startswith("e_") or (who and c not in who): continue      # 기연 인물은 대사가 하나뿐이라 takes.py가 바로 녹음한다
        for i in range(n):
            st = A.ZH[c] if c in A.ZH and (i % 2 or START > 1) else d + EXTRA[i % 3]       # 다시 뽑을 때(TAKE>1)는 중국어 지시만
            jobs.append(dict(id=f"{c}__r{START + i}", text=sample(c, i), style=st, seed=10 + START + i))
    jobs.sort(key=lambda j: syl(j["text"]))
    json.dump(jobs, open(out, "w"), ensure_ascii=False, indent=1); print("주문", len(jobs), "건", len({j["id"].split("__")[0] for j in jobs}), "명")


def data(d):
    from match import measure
    return measure([d]), json.load(open(d + "/ear.json")), json.load(open(d + "/check.json"))


def score(c, m, x, e, k):
    """자연스러움이 가장 크고(운영자는 거칠고 어색한 소리를 고르지 않았다), 사람됨(높이·나이·걸걸함·굵기)에서 벗어난 만큼 깎고, 연기와 틀린 글을 본다"""
    man = A.SAME.get(c, c) not in A.FEMALE
    pace = max(0, 2.7 - k["rate"]) * 0.5 + max(0, k["rate"] - 7.4) * 0.5
    return round(1.5 * min(k["mos"], 3.4) - 0.6 * pitch_off(c, m, e["hz"]) - (1.0 * type_off(c, x) if man else 0) + 0.45 * min(3.0, feel(m, x))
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
        for m in sorted(ms - {"c"} - set(R[c].get("moods", {}))):      # 이미 정한 본보기(운영자가 고른 견본)는 그대로 둔다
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


if __name__ == "__main__":
    a = sys.argv
    if a[1] == "order": order(a[2], int(a[3]), a[4:])
    elif a[1] == "pick": pick(a[2], a[3:])
    elif a[1] == "moods": moods(a[2], a[3], int(a[4]), a[5:])
    else: bind(a[2], a[3], a[4:])
