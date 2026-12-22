"""녹음 마무리: WAV(<인물>__<대사 이름>.wav) → assets/voice/<인물>/<대사 이름>.ogg

앞뒤 빈 소리를 자르고(앞 0.03초·뒤 0.12초 남김), 말 사이가 너무 길면 줄이고, 낮은 웅웅거림을 빼고, 모두 같은 크기로 맞춘다.
싸움터의 말(b_*·enter·taunt·fall)은 북소리와 함성 위로 들리게 조금 더 단단하게 누른다.

쓰는 법: python finish_voices.py <WAV 폴더>        (필요: numpy scipy soundfile, ffmpeg)
"""
import glob, os, subprocess, sys, tempfile
import numpy as np
import soundfile as sf
from scipy.signal import butter, lfilter, sosfiltfilt

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TARGET = -18.0            # LUFS
BATTLE = -16.0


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


def finish(fn, dst, battle, keep):
    x, sr = sf.read(fn)
    x = (x if x.ndim == 1 else x.mean(1)).astype(np.float64)
    x = sosfiltfilt(butter(2, 65.0, "high", fs=sr, output="sos"), x)
    r = np.sqrt(np.convolve(x ** 2, np.ones(int(sr * 0.02)) / int(sr * 0.02), "same"))
    on = np.where(r > r.max() * 0.022)[0]
    a, b = max(0, on[0] - int(sr * 0.03)), min(len(x), on[-1] + int(sr * 0.12))
    x = tighten(x[a:b], sr, r[a:b] <= r.max() * 0.022, keep)
    fi, fo = int(sr * 0.006), int(sr * 0.05)
    x[:fi] *= np.linspace(0, 1, fi); x[-fo:] *= np.linspace(1, 0, fo) ** 1.5
    x *= 10 ** ((-20.0 - lufs(x, sr)) / 20)
    if battle:
        x = squeeze(x, sr)
    x *= 10 ** (((BATTLE if battle else TARGET) - lufs(x, sr)) / 20)
    pk = np.abs(x).max()
    if pk > 0.84:                                             # 튀는 끝만 둥글게(-1.5dB)
        x = np.where(np.abs(x) > 0.6, np.sign(x) * (0.6 + 0.24 * np.tanh((np.abs(x) - 0.6) / 0.24)), x)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    with tempfile.NamedTemporaryFile(suffix=".wav") as t:
        sf.write(t.name, x, sr, subtype="PCM_16")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", t.name, "-ac", "1", "-c:a", "libvorbis", "-q:a", "4", "-map_metadata", "-1", dst], check=True)
    return len(x) / sr, lufs(x, sr), float(np.abs(x).max())


if __name__ == "__main__":
    out = os.path.join(ROOT, "assets", "voice"); tot = n = 0
    for fn in sorted(glob.glob(os.path.join(sys.argv[1], "*__*.wav"))):
        c, k = os.path.splitext(os.path.basename(fn))[0].split("__", 1)
        battle = k.startswith("b_") or k in ("enter", "taunt", "fall", "sally")
        keep = 0.36 if battle or k == "skill" else 0.75 if k.startswith(("p_", "ev_")) else 0.55     # 싸움터의 말은 바짝, 이야기는 여유 있게
        s, l, p = finish(fn, os.path.join(out, c, k + ".ogg"), battle, keep)
        tot += s; n += 1
        if abs(l - TARGET) > 3.5 or s < 0.5:
            print("살펴볼 것", c, k, round(s, 2), "초", round(l, 1), "LUFS", round(p, 2))
    print("목소리", n, "개 ·", round(tot), "초")
