"""싸움 소리를 실제 녹음(CC0)으로 섞는다 → assets/audio/sfx/*.wav · din.ogg

  python tools/mix_sfx.py <묶음 폴더> [이름 …]      (이름을 주면 그 소리만)

묶음 폴더: OpenGameArt에서 받은 CC0 녹음을 이름별 폴더에 풀어 둔 것(받는 곳과 만든 사람은 CREDITS.md)
  punch  37 hits/punches (Independent.nu)          sword·clash  20 Sword Sound Effects (StarNinjas)
  rpg    RPG Sound Pack (artisticdude)             battle       Battle Sound Effects (Ogrebane)
  med1·med2  Medieval sound effects - Weapon impacts (Still North Media: Ben Jaszczak & Brian Nelson)
  yell   Male Grunt/Yelling sounds (HaelDB)        grunt        grunts of male death and pain (thebardofblasphemy)
큰 북은 음악과 같은 MuseScore General 음원(MIT)을 fluidsynth로 울린다.

한 번 베는 소리 = 칼끝의 바람과 쇳소리(높음) + 살과 갑옷에 부딪는 소리(중간, 녹음) + 묵직한 울림(낮음, 합성).
합성음만 쓰던 때(tools/gen_audio.py)는 소리의 91~96%가 200Hz 아래라 노트북 스피커에서는 거의 들리지 않았다.
필요: numpy, scipy, ffmpeg, fluidsynth, musescore-general-soundfont
"""
import glob, os, struct, subprocess, sys, tempfile, wave
import numpy as np
from scipy.signal import fftconvolve, resample_poly

SR = 44100
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio", "sfx")
PACK = ""
rng = np.random.default_rng(1223)
_mem = {}


# ---------- 바탕 ----------
def load(p, ch=1):
    if p not in _mem:
        r = subprocess.run(["ffmpeg", "-v", "error", "-i", p, "-f", "f32le", "-ac", str(ch), "-ar", str(SR), "-"], capture_output=True, check=True)
        _mem[p] = np.frombuffer(r.stdout, np.float32).astype(np.float64)
    return _mem[p].copy()


def find(pat):
    r = [p for p in glob.glob(os.path.join(PACK, "**", pat), recursive=True) if "__MACOSX" not in p]
    if not r: raise SystemExit("없음: " + pat)
    return sorted(r)


def pitch(x, k):
    """k > 1이면 높고 짧게"""
    a = max(1, int(round(100 / k)))
    return resample_poly(x, a, 100)


def band(x, lo=0.0, hi=1e9):
    X = np.fft.rfft(x, len(x) * 2); f = np.fft.rfftfreq(len(x) * 2, 1 / SR)
    g = np.ones(len(f))
    if lo > 0: g *= 1 / np.sqrt(1 + (lo / np.maximum(f, 1e-3)) ** 6)
    if hi < SR / 2: g *= 1 / np.sqrt(1 + (f / hi) ** 6)
    return np.fft.irfft(X * g)[: len(x)]


def level(x, w=0.004):
    n = max(1, int(SR * w))
    return np.sqrt(np.convolve(x ** 2, np.ones(n) / n, "same"))


def trim(x, floor=0.02, pre=0.002):
    """앞의 빈 곳을 자르고 소리가 시작하는 데서 시작하게"""
    e = level(x); i = int(np.argmax(e > e.max() * floor))
    return x[max(0, i - int(pre * SR)):]


def fade(x, sec, out=0.05, a=0.001):
    n = min(len(x), int(sec * SR)); y = x[:n].copy(); r = min(n, int(out * SR)); k = min(n, int(a * SR))
    y[n - r:] *= np.cos(np.linspace(0, np.pi / 2, r)) ** 2
    y[:k] *= np.linspace(0, 1, k)
    return y


def unit(x):
    return x / max(1e-9, np.abs(x).max())


def mix(sec, *parts):
    """parts: (소리, 크기 dB, 시작 초)"""
    out = np.zeros(int(sec * SR))
    for x, db, at in parts:
        i = int(at * SR); n = min(len(x), len(out) - i)
        if n > 0: out[i:i + n] += unit(x)[:n] * 10 ** (db / 20)
    return out


def sweep(sec, f0, f1, curve=5.0, decay=0.1):
    t = np.arange(int(sec * SR)) / SR
    f = f1 + (f0 - f1) * np.exp(-curve * t / sec)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / decay)


def glue(x, g=1.6):
    x = unit(x)
    return np.tanh(x * g) / np.tanh(g)


def room(x, wet=0.15, sec=0.5, dark=3500):
    n = int(sec * SR); ir = rng.standard_normal(n) * np.exp(-np.arange(n) / SR * 6.9 / sec); ir = band(ir, 150, dark)
    ir /= np.sqrt((ir ** 2).sum())
    y = fftconvolve(np.concatenate([x, np.zeros(n)]), ir)[: len(x) + n]
    y = y * np.sqrt((x ** 2).sum() / max(1e-12, (y ** 2).sum()))
    return np.concatenate([x, np.zeros(n)]) * (1 - wet) + y * wet


def loud(x, w=0.08):
    """귀에 들리는 크기(K 무게를 어림한 것, 가장 큰 80ms) dB"""
    X = np.fft.rfft(x, len(x) * 2); f = np.fft.rfftfreq(len(x) * 2, 1 / SR)
    g = (f / 60) ** 2 / (1 + (f / 60) ** 2) * (1 + 0.58 * (f / 1500) ** 2 / (1 + (f / 1500) ** 2))
    y = np.fft.irfft(X * g)[: len(x)]
    return 20 * np.log10(max(1e-9, level(np.pad(y, int(w * SR)), w).max()))


def write(name, x, want):
    """want = 들리는 크기(dB). 봉우리는 -0.8dB를 넘지 않게 부드럽게 누른다"""
    x = x * 10 ** ((want - loud(x)) / 20); top = 10 ** (-0.8 / 20)
    if np.abs(x).max() > top:
        x = np.tanh(x / top) * top; x *= min(10 ** ((want - loud(x)) / 20), top / np.abs(x).max())
    x[-64:] *= np.linspace(1, 0, 64)
    with wave.open(os.path.join(ROOT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).round().astype(np.int16).tobytes())
    X = np.abs(np.fft.rfft(x)) ** 2; f = np.fft.rfftfreq(len(x), 1 / SR); s = X.sum()
    print(name.ljust(17), "%.2f초 들리는 크기 %.1f 봉우리 %.1f · 낮은음 %.0f%% 가운데 %.0f%% 높은음 %.0f%%" % (
        len(x) / SR, loud(x), 20 * np.log10(np.abs(x).max()), X[f < 200].sum() / s * 100, X[(f >= 200) & (f < 1200)].sum() / s * 100, X[f >= 1200].sum() / s * 100))


def cuts(p, gap=0.30):
    """긴 녹음에서 한 번씩 부딪는 소리를 큰 것부터"""
    x = load(p); h = int(SR * 0.004); e = level(x)[::h]; m = e.max(); on = []
    for k in range(len(e)):
        if e[k] > m * 0.10 and (not on or k * h - on[-1] > gap * SR):
            j = k
            while j > 0 and e[j] > m * 0.03 and k - j < 8: j -= 1
            on.append(j * h)
    r = [x[a: min(len(x), a + int(1.2 * SR), (on[i + 1] - int(0.01 * SR)) if i + 1 < len(on) else len(x))] for i, a in enumerate(on)]
    return sorted((y for y in r if len(y) > 0.08 * SR), key=lambda y: -np.abs(y).max())


def hits_of(*names, top=6):
    r = []
    for n in names: r += cuts(find(n + ".wav")[0])[:top]
    return r


def punch(k):
    return trim(load(find("hit%02d.mp3.flac" % k)[0]), 0.12, 0.004)


# ---------- 소리마다 ----------
def hit():
    """약공격: 짧고 또렷하게"""
    body = [punch(k) for k in (14, 15, 17, 12, 23, 18)]
    armor = hits_of("Axe Sabre Haft on Hilt", "Spear Sabre Haft on Hilt", "Axe Spear Haft on Haft", top=3)
    edge = [trim(load(p), 0.1) for p in find("sword.6.ogg") + find("sword.8.ogg") + find("sword.5.ogg")]
    for k in range(6):
        b = fade(band(pitch(body[k], rng.uniform(0.86, 0.96)), 70), 0.20, 0.09)
        e = fade(band(edge[k % 3], 2200, 9500), 0.10, 0.07)
        a = fade(band(pitch(armor[(k * 2) % len(armor)], rng.uniform(0.75, 0.9)), 250, 6000), 0.09, 0.06)
        s = sweep(0.17, 150, 55, 6, 0.05)
        write("hit_%d" % k, glue(mix(0.27, (b, 0, 0.004), (e, -9, 0.0), (a, -8, 0.006), (s, -3, 0.004))), -11.5)


def hit_heavy():
    """강공격: 뼈까지 닿는 무게 + 쇳소리 + 짧은 울림"""
    low = [punch(k) for k in (21, 28, 34, 22)]
    crack = [punch(k) for k in (23, 12, 31, 13)]
    blade = hits_of("Spear Norse Sword Blade on Blade", "Axe Norse Sword Blade on Blade", top=4)
    edge = [trim(load(p), 0.1) for p in find("sword.8.ogg") + find("sword.6.ogg")]
    for k in range(4):
        b = fade(band(pitch(low[k], 0.80), 40), 0.34, 0.16)
        c = fade(band(pitch(crack[k], 0.88), 150), 0.16, 0.08)
        m = fade(band(pitch(blade[k], 0.82), 400, 7000), 0.30, 0.2)
        e = fade(band(edge[k % 2], 2000, 9000), 0.13, 0.09)
        s = sweep(0.42, 105, 36, 5, 0.13)
        x = glue(mix(0.50, (s, -1, 0.006), (b, 0, 0.004), (c, 0, 0.004), (m, -11, 0.0), (e, -9, 0.0)), 1.9)
        write("hit_heavy_%d" % k, room(x, 0.16, 0.45), -8.0)


def clang():
    """받아치기·쇠와 쇠: 맑게 울리는 녹음 + 낮은 몸통"""
    a = hits_of("Spear Norse Sword Blade on Blade", "Norse Sword Katana Blade on Blade", "Spear Spear Blade on Blade", top=2)
    t = np.arange(int(0.9 * SR)) / SR
    ring = sum(g * np.sin(2 * np.pi * f * t) * np.exp(-t * d) for f, g, d in [(828, 1.0, 6), (1316, 0.7, 7), (2154, 0.5, 8), (3283, 0.3, 10)])
    for k in range(5):
        x = mix(0.9, (fade(a[k], 0.6, 0.3), 0, 0.0), (fade(pitch(a[(k + 3) % len(a)], 0.72), 0.5, 0.3), -5, 0.004),
                (ring, -13, 0.002), (fade(pitch(punch(12 + k), 0.9), 0.14, 0.08), -7, 0.0))
        write("clang_%d" % k, room(glue(x, 1.3), 0.2, 0.7, 6000), -11.0)


def block():
    """방패에 막힘: 나무와 가죽의 둔한 소리"""
    a = hits_of("Axe Spear Haft on Haft", "Mace Spear Haft", "Spear Spear Haft on Haft", top=3)
    for k in range(4):
        x = mix(0.3, (fade(pitch(a[k * 2], 0.62), 0.24, 0.12), 0, 0.0), (fade(pitch(a[k * 2 + 1], 0.8), 0.1, 0.06), -6, 0.003),
                (fade(pitch(punch(10 + k * 5), 0.85), 0.16, 0.09), -3, 0.0), (sweep(0.16, 170, 80, 5, 0.05), -5, 0.002))
        write("block_%d" % k, room(glue(x, 1.5), 0.1, 0.25), -13.0)


def swing():
    """휘두름: 바람 + 칼날의 쉿. 가장 셀 때가 맞는 순간 바로 앞에 오게 놓는다"""
    air = [load(p) for p in find("swing.wav") + find("swing2.wav") + find("swing3.wav") + find("swish_4.wav") + find("swish_2.wav")]
    edge = [load(p) for p in find("sword.3.ogg") + find("sword.4.ogg") + find("sword.1.ogg")]
    pk = lambda x: int(np.argmax(level(x, 0.012)))
    for k in range(4):
        a = pitch(air[k], rng.uniform(0.62, 0.74)); e = fade(band(edge[k % 3], 1800, 9000), 0.6, 0.1)
        x = mix(0.34, (a, 0, max(0.0, 0.085 - pk(a) / SR)), (e, -7, 0.0))
        e2 = np.zeros(len(x)); j = pk(e) - int(0.075 * SR); y = unit(e)[max(0, j):][: len(x)]; e2[: len(y)] = y
        x = mix(0.34, (a, 0, max(0.0, 0.085 - pk(a) / SR)), (fade(e2, 0.3, 0.12, 0.02), -5, 0.0))
        write("swing_%d" % k, fade(x, 0.34, 0.1), -16.5)
    for k in range(3):
        a = pitch(air[(k + 3) % 5], 0.42); b = pitch(air[k], 0.36); e = band(pitch(edge[k], 0.72), 1200, 7500)
        e2 = np.zeros(int(0.5 * SR)); j = pk(e) - int(0.17 * SR); y = unit(e)[max(0, j):][: len(e2)]; e2[: len(y)] = y
        x = mix(0.5, (a, 0, max(0.0, 0.17 - pk(a) / SR)), (b, -2, max(0.0, 0.2 - pk(b) / SR)), (fade(e2, 0.45, 0.2, 0.04), -6, 0.0), (sweep(0.4, 90, 60, 3, 0.18), -12, 0.05))
        write("swing_heavy_%d" % k, fade(x, 0.5, 0.15), -14.0)


def yells(short=0.0, long=9.0):
    r = []
    for p in find("*yell*.wav"):
        x = trim(load(p), 0.08, 0.01); e = level(x); d = np.where(e > e.max() * 0.06)[0][-1] / SR
        if short <= d <= long and np.abs(x).max() > 0.25: r.append(fade(x, d + 0.05, 0.08, 0.004))
    return r


def roar():
    """함성: 네 사람의 녹음을 높낮이와 때를 달리해 수십 명으로"""
    Y = yells(0.45)
    for k, (n, sec) in enumerate(((58, 2.6), (64, 2.9), (78, 3.4))):
        parts = []
        for q in range(n):
            y = pitch(Y[int(rng.integers(len(Y)))], rng.uniform(0.74, 0.97)); far = rng.uniform(0, 1)
            y = band(y, 140, 5200 - 3600 * far)
            t = abs(rng.normal(0, 0.16)) if q < n * 0.6 else rng.uniform(0.25, sec * 0.45)
            parts.append((y, -3 - 13 * far, t))
        x = mix(sec, *parts); x = np.tanh(x / np.abs(x).max() * 1.5)
        write("roar_%d" % k, room(fade(x, sec, 0.9, 0.03), 0.34, 1.3, 2600), -12.5)


def officer_shout():
    """적장의 기합"""
    Y = [y for y in yells(0.4, 1.1)]
    pick = sorted(Y, key=lambda y: -np.abs(y).max())[:12][::2]
    for k, y in enumerate(pick):
        x = glue(band(pitch(y, 0.80 + 0.02 * (k % 3)), 110, 6500), 1.7)
        write("officer_shout_%d" % k, room(fade(x, 1.1, 0.2), 0.18, 0.6), -13.0)


def fall():
    """쓰러지는 병사의 짧은 신음(작게)"""
    r = [c for c in cuts(find("pack.wav")[0], 0.5)][:9]
    for n in ("3grunt1", "3grunt3", "3grunt4", "3grunt5", "1yell2", "1yell7", "1yell9"): r.append(trim(load(find(n + ".wav")[0]), 0.08, 0.01))
    for k, y in enumerate(r[:14]):
        x = band(pitch(y, rng.uniform(0.80, 0.95)), 130, 4600)
        write("fall_%d" % k, room(fade(x, 0.62, 0.25, 0.006), 0.12, 0.35), -18.0)


def hurt():
    for k, n in enumerate((20, 33, 19)):
        x = mix(0.34, (fade(pitch(punch(n), 0.85), 0.28, 0.14), 0, 0.0), (fade(pitch(punch(12), 0.8), 0.12, 0.07), -7, 0.0), (sweep(0.26, 110, 48, 4, 0.08), -2, 0.0))
        write("hurt_%d" % k, glue(x, 1.6), -11.0)


def bow():
    """쇠뇌 부대가 한꺼번에 쏨"""
    b = trim(load(find("Bow.wav")[0]), 0.05)
    for k in range(3):
        parts = [(fade(pitch(b, rng.uniform(0.66, 1.0)), 0.4, 0.2), -12 * rng.uniform(0, 1), abs(rng.normal(0, 0.09))) for _ in range(20)]
        x = mix(0.8, (sweep(0.2, 120, 60, 4, 0.06), -8, 0.0), *parts)
        write("bow_%d" % k, room(glue(fade(x, 0.8, 0.3), 1.4), 0.12, 0.4), -15.0)


def arrows():
    """화살이 쏟아져 꽂힘: 날카로운 바람 + 나무와 살에 박히는 소리"""
    w = hits_of("Seax Spear Blade on Haft", "Dagger Spear Blade on Haft", "Spear Spear Blade on Haft", top=5)
    for k in range(3):
        parts = []
        for q in range(34):
            t = 0.08 + abs(rng.normal(0, 0.17)); d = rng.uniform(0, 1)
            parts.append((fade(band(pitch(w[int(rng.integers(len(w)))], rng.uniform(0.55, 0.9)), 160, 6000 - 3500 * d), 0.12, 0.08), -4 - 14 * d, t))
        for q in range(6): parts.append((fade(pitch(punch(int(rng.integers(12, 19))), 0.9), 0.12, 0.08), -10, 0.1 + rng.uniform(0, 0.35)))
        n = int(0.34 * SR); air = band(rng.standard_normal(n), 2600, 7000) * np.linspace(0.2, 1, n) ** 2
        x = mix(1.0, (fade(air, 0.34, 0.12, 0.05), -13, 0.0), *parts)
        write("arrows_%d" % k, room(fade(x, 1.0, 0.35), 0.14, 0.4), -15.0)


def drum():
    """큰 북: MuseScore General의 Taiko Drum을 울리고 낮은 몸통을 보탠다"""
    sf = next(p for p in ("/usr/share/sounds/sf3/MuseScore_General_Full.sf3", "/usr/share/sounds/sf3/MuseScore_General.sf3") if os.path.exists(p))
    for k, note in enumerate((40, 43, 38)):
        ev = bytes([0, 0xC0, 116, 0, 0xB0, 91, 40]) + bytes([0, 0x90, note, 122]) + bytes([0x8F, 0x00, 0x80, note, 0]) + bytes([0, 0xFF, 0x2F, 0])
        mid = b"MThd" + struct.pack(">IHHH", 6, 0, 1, 960) + b"MTrk" + struct.pack(">I", len(ev)) + ev
        with tempfile.TemporaryDirectory() as d:
            open(d + "/n.mid", "wb").write(mid)
            subprocess.run(["fluidsynth", "-ni", "-q", "-F", d + "/n.wav", "-T", "wav", "-r", str(SR), "-g", "1.0", sf, d + "/n.mid"], check=True, capture_output=True)
            x = trim(load(d + "/n.wav"), 0.03, 0.001); _mem.pop(d + "/n.wav")
        # 작은 스피커에서도 들리게: 낮은 몸통은 줄이고 가죽을 치는 소리(가운데 음)를 살린다
        skin = fade(band(pitch(punch((23, 12, 31)[k]), 0.62), 180, 3200), 0.16, 0.1); mid = fade(band(x, 170, 2600), 0.9, 0.5)
        y = mix(1.5, (band(x, 55), 0, 0.0), (mid, -4, 0.0), (skin, -5, 0.0), (sweep(0.7, 128 + 8 * k, 82 + 5 * k, 5, 0.2), -9, 0.0))
        write("drum_%d" % k, room(fade(glue(y, 1.8), 1.5, 0.7), 0.16, 0.8, 2600), -11.0)


def ult():
    """대기술: 숨을 모았다가 터진다(0.72초에 맞음 — hero.gd의 ult 표)"""
    n = int(0.72 * SR); air = band(rng.standard_normal(n), 180, 1500) * np.linspace(0, 1, n) ** 2.4
    m = hits_of("Spear Norse Sword Blade on Blade", "Norse Sword Katana Blade on Blade", top=2)
    x = mix(2.6, (air, -12, 0.0), (sweep(1.8, 82, 27, 3, 0.55), 0, 0.72), (fade(pitch(punch(21), 0.55), 0.6, 0.3), 0, 0.72), (fade(pitch(punch(34), 0.7), 0.5, 0.3), -3, 0.725),
            (fade(pitch(punch(12), 0.75), 0.25, 0.15), -4, 0.72), (fade(pitch(m[0], 0.6), 0.9, 0.6), -9, 0.72), (fade(pitch(m[2], 0.8), 0.7, 0.5), -12, 0.74))
    write("ult", room(glue(x, 1.8), 0.24, 1.3, 3000), -6.5)


def quake():
    """땅이 갈라지는 내리찍기(항우의 극): 깊은 울림 + 흙더미가 무너지는 소리"""
    wood = find("wood-small.wav") + find("door.wav")
    for k in range(3):
        parts = [(sweep(1.5, 110 - 6 * k, 34, 3.4, 0.36), -4, 0.0), (fade(pitch(punch(21), 0.5 + 0.03 * k), 0.8, 0.4), 0, 0.004),
                 (fade(pitch(punch(34), 0.62), 0.6, 0.3), -2, 0.01), (fade(band(pitch(punch(12), 0.7), 160), 0.2, 0.1), -4, 0.0)]
        n = int(1.1 * SR); dirt = band(rng.standard_normal(n), 90, 900) * np.exp(-np.arange(n) / SR * 4.2)
        parts.append((dirt, -7, 0.02))
        for _ in range(34):                      # 튀었다 떨어지는 흙과 돌
            at = 0.05 + 0.95 * rng.random() ** 1.6; src = load(wood[int(rng.integers(len(wood)))]) if rng.random() < 0.3 else punch(int(rng.integers(1, 38)))
            bit = fade(band(pitch(src, rng.uniform(0.7, 1.5)), 260, 3800), rng.uniform(0.05, 0.13), 0.05)
            parts.append((bit, -7 - 11 * at - 5 * rng.random(), at))
        write("quake_%d" % k, room(fade(glue(mix(1.9, *parts), 1.7), 1.9, 0.8), 0.2, 1.1, 2600), -8.0)


def din():
    """전장 소음: 멀리서 뒤엉켜 싸우는 소리 24초(끝과 처음이 이어지게 둥글게 섞음). 싸움이 붙은 만큼 크게 틀린다(Game.din)"""
    n = 24 * SR; out = np.zeros((n, 2))

    def put(x, db, pan):
        i = int(rng.integers(n)); idx = (i + np.arange(len(x))) % n; g = 10 ** (db / 20); y = unit(x) * g
        out[idx, 0] += y * np.cos((pan + 1) * np.pi / 4); out[idx, 1] += y * np.sin((pan + 1) * np.pi / 4)

    met = []
    for p in find("Spear*.wav") + find("Axe Spear*.wav") + find("Seax Spear*.wav") + find("Mace Spear*.wav") + find("Norse Sword*.wav"): met += cuts(p)[:7]
    for _ in range(250):
        far = rng.uniform(0.25, 1); put(band(pitch(met[int(rng.integers(len(met)))], rng.uniform(0.62, 1.0)), 250, 5200 - 3900 * far), -7 - 17 * far, rng.uniform(-0.9, 0.9))
    Y = yells(0.2)
    for _ in range(74):
        far = rng.uniform(0.3, 1); put(band(pitch(Y[int(rng.integers(len(Y)))], rng.uniform(0.74, 0.98)), 160, 3600 - 2300 * far), -5 - 14 * far, rng.uniform(-0.8, 0.8))
    for _ in range(110):
        far = rng.uniform(0.3, 1); put(band(pitch(punch(int(rng.integers(1, 38))), rng.uniform(0.6, 0.9)), 60, 2600 - 1700 * far), -9 - 13 * far, rng.uniform(-0.8, 0.8))
    w = rng.standard_normal((n, 2)); t = np.arange(n) / n
    sway = 0.7 + 0.3 * np.sin(2 * np.pi * 3 * t) * np.sin(2 * np.pi * 7 * t + 1)
    for c in range(2):
        X = np.fft.rfft(w[:, c]); f = np.fft.rfftfreq(n, 1 / SR); foot = np.fft.irfft(X * np.exp(-((np.log2(np.maximum(f, 1) / 420)) ** 2) / 2.2), n)
        out[:, c] += unit(foot) * sway * 10 ** (-19 / 20)
        ir = np.zeros(n); m = int(1.1 * SR); ir[:m] = band(rng.standard_normal(m) * np.exp(-np.arange(m) / SR * 5.5), 150, 2400); ir /= np.sqrt((ir ** 2).sum())
        dry = out[:, c].copy(); wet = np.fft.irfft(np.fft.rfft(dry) * np.fft.rfft(ir), n)
        out[:, c] = dry * 0.62 + wet * 0.55
    rms = np.sqrt((out ** 2).mean()); out *= 10 ** (-23 / 20) / rms; out = np.tanh(out * 1.1) / 1.1
    with tempfile.TemporaryDirectory() as d:
        with wave.open(d + "/d.wav", "wb") as w:
            w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((np.clip(out, -1, 1) * 32767).astype(np.int16).tobytes())
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", d + "/d.wav", "-c:a", "libvorbis", "-q:a", "3", "-map_metadata", "-1", os.path.join(ROOT, "din.ogg")], check=True)
    jump = np.abs(out[0] - out[-1]).max() / np.abs(np.diff(out[:, 0])).max()
    print("din", "24초 두 귀 · 평균 -23dB · 봉우리 %.1f · 이음매 %.2f(1보다 작으면 튀지 않음) · %.0fKB" % (20 * np.log10(np.abs(out).max()), jump, os.path.getsize(os.path.join(ROOT, "din.ogg")) / 1024))


ALL = [hit, hit_heavy, clang, block, swing, roar, officer_shout, fall, hurt, bow, arrows, drum, ult, din, quake]
if __name__ == "__main__":
    PACK = os.path.abspath(sys.argv[1])
    for f in ALL:
        if len(sys.argv) < 3 or f.__name__ in sys.argv[2:]: f()
