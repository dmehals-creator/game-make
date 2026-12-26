"""남자 대사가 여자처럼 들리지 않는지 잰다.

  python man.py 폴더 [폴더 …]     → 폴더마다 man.json {녹음: {"fem", "hz", "vtl", "who"}} · 여자처럼 들리는 남자 대사를 찍는다
  python man.py game              → assets/voice의 모든 대사(배에 실린 것)를 잰다

12/25에 만들었다: 운영자가 신양과 조분을 여자 목소리로 들었는데, 고르는 자(takes.py)에는 높이의 범위만 있고 남녀를 가리는 눈금이 없었다.
세 가지를 섞는다 — 높낮이(hz) · 목의 길이(vtl, 셋째와 넷째 울림에서 셈한 cm: 남자 17 안팎, 여자 14.5 안팎) · 목소리 지문(who, + = 남자).
지문의 눈금(man.npz)은 Common Voice(CC0)의 한국어 녹음에서 남녀를 가르는 직선 하나를 맞춘 것뿐이고, 그 목소리를 흉내 내는 데는 쓰지 않는다.
fem이 클수록 여자처럼 들린다: 실제 여자 배역은 0.6~3.7, 다시 만든 남자는 -0.8 아래. FEM(-0.2)을 넘는 남자 대사는 다시 녹음한다.
"""
import glob, json, os, sys, warnings
import numpy as np

warnings.filterwarnings("ignore")
HERE = os.path.dirname(os.path.abspath(__file__))
FEM = -0.2


def tract(y, r):
    """(높낮이 가운데값, 목의 길이). 목소리가 너무 짧으면 None"""
    import parselmouth
    s = parselmouth.Sound(np.asarray(y, np.float64), r)
    p = s.to_pitch_ac(time_step=0.01, pitch_floor=60, pitch_ceiling=500)
    q = p.selected_array["frequency"]; v = q[q > 0]
    if len(v) < 8: return None
    mid = np.median(v); v = v[(v > mid * .55) & (v < mid * 1.9)]
    fm = s.to_formant_burg(time_step=0.01, max_number_of_formants=5, maximum_formant=5200, window_length=0.025, pre_emphasis_from=50)
    F = [[fm.get_value_at_time(k, t) for k in (3, 4)] for t, h in zip(p.xs(), q) if h > 0]
    F = np.array([f for f in F if not np.any(np.isnan(f))])
    if len(F) < 8: return None
    f3, f4 = np.median(F, 0)
    # 고른 관이라고 보면 k째 울림 = (2k-1)·소리 빠르기 ÷ 4·길이
    return float(np.median(v)), float((5 * 35000 / 4 / f3 + 7 * 35000 / 4 / f4) / 2)


def low(y, r):
    """낮은 띠(60~400Hz)에 실린 힘의 몫. 보통 말은 0.03~0.6, 목청이 울리지 않는 속삭임은 0.01 안팎(12/26 장이의 막사의 말 하나가 그랬다)"""
    s = np.abs(np.fft.rfft(y * np.hanning(len(y)))) ** 2; f = np.fft.rfftfreq(len(y), 1 / r)
    return float(s[(f >= 60) & (f < 400)].sum() / max(1e-9, s[(f >= 60) & (f < 8000)].sum()))


class Man:
    def __init__(self):
        import ear
        m = np.load(os.path.join(HERE, "man.npz")); self.w, self.b = m["w"], float(np.ravel(m["b"])[0])
        self.ear, self.print = ear, ear.Who()

    def __call__(self, path):
        import soundfile as sf
        y, r = sf.read(path); y = y if y.ndim == 1 else y.mean(1)
        t = tract(y, r)
        if t is None: return None
        lo = low(y, r); y = self.ear.load(path); v = self.print(y / max(1e-3, float(np.abs(y).max())) * .7)
        who = float(v / np.linalg.norm(v) @ self.w + self.b)
        return dict(hz=round(t[0]), vtl=round(t[1], 1), who=round(who, 2), low=round(lo, 3), fem=round(3.2 * float(np.log2(t[0] / 165)) + (16.4 - t[1]) * .9 - .25 * who, 2))


def men(name):
    """이 녹음의 주인이 남자인가(이름 = 인물__대사…)"""
    from fit import A
    c = name.split("__")[0]
    return A.SAME.get(c, c) not in A.FEMALE


if __name__ == "__main__":
    M = Man(); bad = []
    for d in sys.argv[1:]:
        fs = sorted(glob.glob(os.path.join(HERE, "../../../assets/voice/*/*.ogg"))) if d == "game" else sorted(glob.glob(d + "/*.wav"))
        out = {}
        for f in fs:
            n = os.path.splitext(os.path.basename(f))[0]
            n = os.path.basename(os.path.dirname(f)) + "__" + n if d == "game" else n
            r = M(f)
            if r is None: continue
            out[n] = r
            if men(n) and r["fem"] > FEM: bad.append((r["fem"], n, r))
        if d != "game": json.dump(out, open(d + "/man.json", "w"), ensure_ascii=False)
        print(d, "잰 것", len(out))
    for f, n, r in sorted(bad, reverse=True, key=lambda q: q[0]): print("여자처럼 들림 %+.2f  %-30s %dHz · 목 %.1fcm · 지문 %+.1f" % (f, n, r["hz"], r["vtl"], r["who"]))
