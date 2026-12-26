"""녹음 마무리: WAV(<인물>__<대사 이름>.wav) → assets/voice/<인물>/<대사 이름>.ogg

앞뒤 빈 소리를 자르고(앞 0.03초·뒤 0.12초 남김), 낮은 웅웅거림을 빼고, 방 안의 울림을 아주 조금 얹는다(room). 몸집이 큰 장수는 반음쯤 낮추고(LOWER), 노인은 말을 조금 느리게 한다(SLOW).
크기·누름·쉼은 그 말의 감정을 따르고(MOOD), 가슴소리는 사람됨을 따른다(BODY). 12/24에 배운 것: 모든 말을 같은 크기로 눌러 맞추고 쉼을 줄였더니
속삭임이 외침만큼 커지고 말끝의 숨이 사라져 연기가 작게 들렸고, 노인에게 가슴소리를 보태 젊게 들렸다. 슬픈 말은 작고 길게, 외침은 크게, 노인은 얇게 둔다.
싸움터의 말(b_*·명령 c_*·부대 소식 o_*·비책 s_*·적장의 작전 m_*·skill·enter·taunt·fall·sally)은 북소리와 함성 위로 들려야 하므로 크기와 쉼의 폭이 좁다.

쓰는 법: python finish_voices.py <WAV 폴더>        (필요: numpy scipy soundfile, ffmpeg)
"""
import glob, os, subprocess, sys, tempfile
import numpy as np
import soundfile as sf
from scipy.signal import butter, fftconvolve, lfilter, resample_poly, sosfiltfilt

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path[:0] = [HERE, os.path.join(HERE, "voice")]
import acting as A                                            # noqa: E402
from moods import feeling                                       # noqa: E402

# 감정마다: 크기(LUFS) · 누르기 시작하는 크기(dB) · 누르는 비 · 남겨 둘 쉼(초)      c 차분 · e 외침 · s 슬픔 · j 웃음
MOOD = {"e": (-16.0, -19.0, 1.8, 0.55), "j": (-17.0, -19.0, 1.6, 0.65), "c": (-18.0, -20.0, 1.6, 0.80), "s": (-20.5, -16.0, 1.2, 1.20)}
FIELD = {"e": (-16.0, -21.0, 2.2, 0.40), "j": (-16.0, -21.0, 2.2, 0.45), "c": (-16.5, -21.0, 2.2, 0.45), "s": (-17.5, -20.0, 1.7, 0.80)}


def kweight(x, sr):
    """크기를 귀에 맞게 재는 거르개(ITU-R BS.1770)"""
    def shelf(f0, g, q):
        a = 10 ** (g / 40); w = 2 * np.pi * f0 / sr; al = np.sin(w) / (2 * q); c = np.cos(w)
        b = [a * ((a + 1) + (a - 1) * c + 2 * np.sqrt(a) * al), -2 * a * ((a - 1) + (a + 1) * c), a * ((a + 1) + (a - 1) * c - 2 * np.sqrt(a) * al)]
        d = [(a + 1) - (a - 1) * c + 2 * np.sqrt(a) * al, 2 * ((a - 1) - (a + 1) * c), (a + 1) - (a - 1) * c - 2 * np.sqrt(a) * al]
        return np.array(b) / d[0], np.array(d) / d[0]
    b, a = shelf(1500.0, 4.0, 0.7071)
    x = lfilter(b, a, x)
    w = 2 * np.pi * 38.0 / sr; al = np.sin(w) / (2 * 0.5); c = np.cos(w)
    b = np.array([(1 + c) / 2, -(1 + c), (1 + c) / 2]) / (1 + al)
    return lfilter(b, np.array([1 + al, -2 * c, 1 - al]) / (1 + al), x)


def lufs(x, sr):
    y = kweight(x, sr); n = int(sr * 0.4); h = int(sr * 0.1)
    if len(y) < n:
        y = np.pad(y, (0, n - len(y)))
    p = np.array([np.mean(y[i:i + n] ** 2) for i in range(0, len(y) - n + 1, h)])
    l = -0.691 + 10 * np.log10(p + 1e-12); g = p[l > -70]
    if not len(g):
        return -70.0
    g = g[-0.691 + 10 * np.log10(g) > -0.691 + 10 * np.log10(g.mean()) - 10]
    return float(-0.691 + 10 * np.log10(g.mean()))


# 반음 단위로 낮추는 폭(말이 그만큼 느려져 더 묵직해진다)
LOWER = {"xiangyu": 0.9, "fankuai": 0.9, "zhanghan": 0.4, "longju": 0.8, "wangling": 0.5}


# 높낮이는 그대로 두고 말만 느리게: 말이 느려야 나이가 들린다(운영자: 소하·범증·장한 "더 늙게")
SLOW = {"xiaohe": 1.07, "fanzeng": 1.06, "zhanghan": 1.04}


def slow(x, sr, k):
    if k <= 1.0:
        return x
    with tempfile.TemporaryDirectory() as d:
        a, b = os.path.join(d, "a.wav"), os.path.join(d, "b.wav")
        sf.write(a, x, sr, subtype="FLOAT")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", a, "-af", f"atempo={1 / k:.4f}", "-c:a", "pcm_f32le", b], check=True)
        return sf.read(b)[0].astype(np.float64)


def biquad(x, sr, kind, f0, g, q=0.8):
    """한 자리만 키우거나 줄이는 거르개(RBJ): low = 아래쪽 전체 · peak = 그 언저리"""
    a = 10 ** (g / 40); w = 2 * np.pi * f0 / sr; al = np.sin(w) / (2 * q); c = np.cos(w)
    if kind == "low":
        r = 2 * np.sqrt(a) * al
        b = [a * ((a + 1) - (a - 1) * c + r), 2 * a * ((a - 1) - (a + 1) * c), a * ((a + 1) - (a - 1) * c - r)]
        d = [(a + 1) + (a - 1) * c + r, -2 * ((a - 1) + (a + 1) * c), (a + 1) + (a - 1) * c - r]
    else:
        b = [1 + al * a, -2 * c, 1 - al * a]
        d = [1 + al / a, -2 * c, 1 - al / a]
    return lfilter(np.array(b) / d[0], np.array(d) / d[0], x)


# 사람됨마다 가슴소리를 얼마나 살리나(1 = 다, 0 = 그대로, 음수 = 얇고 메마르게 — 노인)
BODY = {"백발 노인": -1.0, "늙은 장수": 0.2, "노인": -0.8, "노파": -0.6, "여인": 0.0, "책사": 0.6, "문관": 0.5, "젊은이": 0.4, "보통 사람": 0.7, "젊은 장군": 0.8, "노장": 0.5}


def body(x, sr, k=1.0):
    """가슴소리를 살린다: 160Hz 아래를 키우고, 코맹맹이(430Hz)를 덜고, 말뜻이 들리는 2.8kHz를 살짝 올리고, 찌르는 7kHz를 누른다.
    k가 음수면 거꾸로 가슴소리를 덜고 갈라지는 소리(1.6kHz·3.4kHz)를 드러낸다"""
    if k >= 0:
        rows = (("low", 175.0, 4.2 * k, 0.7), ("peak", 430.0, -2.0 * k, 0.9), ("peak", 2800.0, 1.0, 0.8), ("peak", 7200.0, -3.0, 1.0))
    else:
        rows = (("low", 210.0, 3.5 * k, 0.7), ("peak", 1600.0, -1.6 * k, 0.8), ("peak", 3400.0, -1.6 * k, 0.9), ("peak", 7600.0, -2.0, 1.0))
    for kind, f, g, q in rows:
        x = biquad(x, sr, kind, f, g, q)
    return x


def shape(who, key, text):
    """그 말의 마무리: 감정 갈래와 (크기, 문턱, 비, 쉼), 가슴소리"""
    base = key.removesuffix("_liubang").removesuffix("_hanxin")          # 맞서는·함께하는 영웅에 따라 다른 말도 싸움터의 말
    battle = base.startswith(("b_", "o_", "c_", "s_", "m_", "x_hanxia")) or base in ("enter", "taunt", "fall", "sally", "skill", "duo", "xy_rear", "xy_stag")
    m = feeling(A, who, key, text); v = A.SAME.get(who, who)
    k = BODY.get(A.CAST[v][1], 1.0) if v in A.CAST else 0.5
    return m, (FIELD if battle else MOOD)[m], k if m != "s" or k < 0 else k * 0.5       # 힘없는 말에는 가슴소리를 반만


_ir = {}


def room(x, sr, wet=0.10):
    """작은 방의 울림: 첫 반사 넷과 0.3초 꼬리. 귀에 띄지 않을 만큼만"""
    if sr not in _ir:
        n = int(sr * 0.32); t = np.arange(n) / sr; rng = np.random.default_rng(7)
        h = rng.standard_normal(n) * np.exp(-t / 0.055) * (t > 0.012) * 0.10
        h = sosfiltfilt(butter(2, [160.0, 3800.0], "band", fs=sr, output="sos"), h)
        for ms, g in ((9.7, 0.55), (15.3, -0.42), (22.9, 0.34), (31.1, -0.25)):
            h[int(sr * ms / 1000)] += g
        _ir[sr] = h / np.sqrt((h ** 2).sum())
    return x + wet * fftconvolve(np.concatenate([x, np.zeros(len(_ir[sr]))]), _ir[sr])[:len(x)] if wet > 0 else x


def lower(x, sr, st):
    """테이프를 천천히 돌리듯 낮춘다"""
    if st <= 0:
        return x
    up = int(round(1000 * 2 ** (st / 12)))
    return resample_poly(x, up, 1000)


def squeeze(x, sr, thr=-22.0, ratio=2.6):
    """부드러운 눌러 주기: 큰 데를 눌러 작은 말끝도 들리게"""
    e = np.sqrt(lfilter([1 - np.exp(-1 / (sr * 0.012))], [1, -np.exp(-1 / (sr * 0.012))], x ** 2) + 1e-10)
    d = 20 * np.log10(e); g = np.where(d > thr, (thr - d) * (1 - 1 / ratio), 0.0)
    k = np.exp(-1 / (sr * 0.04))
    return x * 10 ** (lfilter([1 - k], [1, -k], g) / 20)


def tighten(x, sr, quiet, keep):
    """말 사이의 빈 소리가 keep초보다 길면 가운데를 덜어 낸다(이은 자리는 0.02초 겹쳐 부드럽게)"""
    n, f = int(sr * keep), int(sr * 0.02); out = []; last = i = 0
    edge = np.flatnonzero(np.diff(np.concatenate([[0], quiet.astype(np.int8), [0]])))
    for a, b in zip(edge[::2], edge[1::2]):
        if b - a > n + 2 * f and a > 0 and b < len(x):
            out.append((last, a + n // 2)); last = b - (n - n // 2)
    out.append((last, len(x)))
    y = x[out[0][0]:out[0][1]].copy()
    for a, b in out[1:]:
        z = x[a - f:b].copy(); k = np.linspace(0, 1, f)
        y = np.concatenate([y[:-f], y[-f:] * (1 - k) + z[:f] * k, z[f:]])
    return y


def finish(fn, dst, who, how, k=1.0, codec=("-c:a", "libvorbis", "-q:a", "4")):
    """how = (크기, 누르기 시작하는 크기, 누르는 비, 남겨 둘 쉼) — shape()가 돌려준 것"""
    level, thr, ratio, keep = how
    x, sr = sf.read(fn)
    x = (x if x.ndim == 1 else x.mean(1)).astype(np.float64)
    x = slow(lower(x, sr, LOWER.get(who, 0.0)), sr, SLOW.get(who, 1.0))
    x = sosfiltfilt(butter(2, 60.0, "high", fs=sr, output="sos"), x)
    x = body(x, sr, k)
    r = np.sqrt(np.convolve(x ** 2, np.ones(int(sr * 0.02)) / int(sr * 0.02), "same"))
    on = np.where(r > r.max() * 0.022)[0]
    a, b = max(0, on[0] - int(sr * 0.03)), min(len(x), on[-1] + int(sr * 0.16))
    x = tighten(x[a:b], sr, r[a:b] <= r.max() * 0.022, keep)
    x = room(np.concatenate([x, np.zeros(int(sr * 0.14))]), sr)
    fi, fo = int(sr * 0.006), int(sr * 0.12)
    x[:fi] *= np.linspace(0, 1, fi); x[-fo:] *= np.linspace(1, 0, fo) ** 1.5
    x *= 10 ** ((-20.0 - lufs(x, sr)) / 20)
    x = squeeze(x, sr, thr, ratio)
    x *= 10 ** ((level - lufs(x, sr)) / 20)
    pk = np.abs(x).max()
    if pk > 0.84:                                             # 튀는 끝만 둥글게(-1.5dB)
        x = np.where(np.abs(x) > 0.6, np.sign(x) * (0.6 + 0.24 * np.tanh((np.abs(x) - 0.6) / 0.24)), x)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    with tempfile.NamedTemporaryFile(suffix=".wav") as t:
        sf.write(t.name, x, sr, subtype="PCM_16")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", t.name, "-ac", "1", *codec, "-map_metadata", "-1", dst], check=True)
    return len(x) / sr, lufs(x, sr), float(np.abs(x).max())


def one(fn):
    """녹음 하나를 마무리하고 (알릴 말, 길이)를 돌려준다"""
    from voices_src import V
    c, key = os.path.splitext(os.path.basename(fn))[0].split("__", 1)
    if c not in V or key not in V[c][1]:
        return f"대사에 없는 녹음 {c} {key}", 0.0
    m, how, k = shape(c, key, V[c][1][key])
    s, l, p = finish(fn, os.path.join(ROOT, "assets", "voice", c, key + ".ogg"), c, how, k)
    return f"살펴볼 것 {c} {key} {s:.2f}초 {l:.1f}LUFS {p:.2f}" if abs(l - how[0]) > 2.5 or s < 0.5 else "", s


if __name__ == "__main__":
    from multiprocessing import Pool
    with Pool(int(os.environ.get("NT", os.cpu_count()))) as pool:
        got = pool.map(one, sorted(glob.glob(os.path.join(sys.argv[1], "*__*.wav"))), chunksize=8)
    for say, _ in got:
        if say:
            print(say)
    print("목소리", sum(s > 0 for _, s in got), "개 ·", round(sum(s for _, s in got)), "초")
