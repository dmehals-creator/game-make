#!/usr/bin/env python3
"""배수진 효과음 만들기(합성하는 것만): 피하기·징·주먹밥·메뉴·말발굽·동전 → assets/audio/sfx/*.wav
실행: python3 tools/gen_audio.py ["more" | "air" | "storm" | "grand"]     # more = 말발굽·동전만, air = 날씨 소리(rain.ogg·wind.ogg)만,
                                                       # storm = 한바탕 큰 바람·꺾이는 나무·깨지는 독·뿔나팔만,
                                                       # grand = 대계(밀려오는 물·번지는 불, 불어난 강과 타는 들의 되풀이 소리)만
치고 막고 쏘는 소리와 함성·북·전장 소음은 실제 녹음(CC0)을 섞는 tools/mix_sfx.py가 만든다(12/23에 바꿈).
음악은 tools/music/render.py가 만든다(악보 → MuseScore General 음원).
"""
import os, wave, struct, math
import numpy as np

ROOT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
SR = 32000
rng = np.random.default_rng(7)


def write(path, x, sr=SR):
    x = np.asarray(x, dtype=np.float64)
    peak = np.max(np.abs(x)) + 1e-9
    x = x / peak * 0.89
    data = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(data.tobytes())


def t_(d):
    return np.arange(int(d * SR)) / SR


def env(n, a, d, sustain=0.0, curve=4.0):
    """a: 올라가는 초, d: 사라지는 초"""
    t = np.arange(n) / SR
    e = np.minimum(1.0, t / max(a, 1e-4))
    e *= np.exp(-np.maximum(0, t - a) * curve / max(d, 1e-4)) * (1 - sustain) + sustain
    return e


def lowpass(x, cut):
    """한 극 저역 통과(cut은 Hz, 배열도 됨)"""
    y = np.zeros_like(x)
    cut = np.broadcast_to(np.asarray(cut, dtype=np.float64), x.shape)
    a = 1 - np.exp(-2 * np.pi * cut / SR)
    s = 0.0
    for i in range(len(x)):
        s += a[i] * (x[i] - s)
        y[i] = s
    return y


def bandpass(x, lo, hi):
    return lowpass(x, hi) - lowpass(x, lo)


def noise(d):
    return rng.uniform(-1, 1, int(d * SR))


def pitch_sine(d, f0, f1, curve=6.0):
    t = t_(d)
    f = f1 + (f0 - f1) * np.exp(-t * curve)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph)


def pluck(freq, d, bright=0.5, decay=0.996):
    """카플러스-스트롱 퉁김: 가야금·고금 같은 현"""
    n = int(d * SR)
    p = max(2, int(SR / freq))
    buf = rng.uniform(-1, 1, p)
    buf = lowpass(buf, 1500 + bright * 6000)
    out = np.zeros(n)
    for i in range(n):
        j = i % p
        out[i] = buf[j]
        buf[j] = decay * 0.5 * (buf[j] + buf[(j + 1) % p])
    return out * env(n, 0.002, d * 0.9, curve=2.5)


def bell(freq, d, partials=(1.0, 2.76, 5.4, 8.93), amps=(1.0, 0.5, 0.3, 0.15)):
    t = t_(d)
    out = np.zeros_like(t)
    for k, (r, a) in enumerate(zip(partials, amps)):
        out += a * np.sin(2 * np.pi * freq * r * t) * np.exp(-t * (1.2 + k * 1.3))
    return out * env(len(t), 0.003, d, curve=1.0)


def reverb(x, wet=0.25, length=1.2):
    n = int(length * SR)
    ir = rng.normal(0, 1, n) * np.exp(-np.arange(n) / SR * 5.0)
    ir[0] = 0
    m = len(x) + n - 1
    y = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)      # 곧이곧대로 겹치면 긴 소리에서 몇 분이 걸린다
    y = y / (np.max(np.abs(y)) + 1e-9) * np.max(np.abs(x))
    out = np.zeros(len(x) + n)
    out[: len(x)] += x
    out[: len(y)] += y * wet
    return out


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def place(out, x, at):
    i = int(at * SR)
    j = min(len(out), i + len(x))
    out[i:j] += x[: j - i]


# ---------- 효과음 ----------
def sfx():
    S = os.path.join(ROOT, "sfx")
    # 피하기
    d = 0.3
    n = noise(d)
    write(os.path.join(S, "dodge.wav"), bandpass(n, np.linspace(300, 900, len(n)), np.linspace(1200, 3000, len(n))) * env(len(n), 0.08, 0.2) * 0.6)
    # 징
    d = 3.5
    t = t_(d)
    g = sum(a * np.sin(2 * np.pi * f * t + 0.3 * np.sin(2 * np.pi * 0.7 * t)) * np.exp(-t * dcy) for f, a, dcy in
            [(176, 1.0, 0.8), (181, 0.6, 0.9), (352, 0.4, 1.4), (529, 0.25, 1.8), (707, 0.15, 2.4), (1093, 0.08, 3.0)])
    g *= np.minimum(1.0, t / 0.05)
    write(os.path.join(S, "gong.wav"), reverb(g, 0.25, 1.5))
    # 주먹밥: 밝은 퉁김 두 번
    write(os.path.join(S, "eat.wav"), mix(pluck(784, 0.5, 0.6), np.concatenate([np.zeros(int(0.09 * SR)), pluck(1175, 0.5, 0.6)])))
    # 메뉴
    write(os.path.join(S, "ui_move.wav"), bandpass(noise(0.05), 1500, 5000) * env(int(0.05 * SR), 0.001, 0.03) * 0.5)
    wood = sum(a * np.sin(2 * np.pi * f * t_(0.25)) * np.exp(-t_(0.25) * dcy) for f, a, dcy in [(820, 1, 18), (1460, 0.5, 25), (2300, 0.3, 30)])
    write(os.path.join(S, "ui_ok.wav"), wood)


def sfx_more():
    """12/23에 더한 것: 기병이 내닫는 말발굽, 동전. 앞의 소리가 달라지지 않게 난수를 따로 쓴다"""
    global rng
    rng = np.random.default_rng(23)
    S = os.path.join(ROOT, "sfx")
    # 말발굽: 한 마리가 '다가닥' 세 박을 되풀이하고, 여러 마리가 조금씩 어긋난다. 멀리서 다가와 지나간다
    d = 2.6
    out = np.zeros(int((d + 0.4) * SR))
    for h in range(9):
        step = rng.uniform(0.36, 0.43)
        at = rng.uniform(0.0, step)
        f = rng.uniform(62, 84)
        g = rng.uniform(0.5, 1.0)
        while at < d:
            for off, k in ((0.0, 0.7), (0.085, 0.75), (0.185, 1.0)):
                n = int(0.13 * SR)
                thud = pitch_sine(0.13, f * 1.9, f, 7) * env(n, 0.002, 0.10, curve=6)
                clop = bandpass(noise(0.045), 380, 1500) * env(int(0.045 * SR), 0.001, 0.035, curve=6) * 0.55
                swell = min(1.0, 0.25 + at / 0.9) * min(1.0, max(0.0, (d - at) / 0.7))
                place(out, mix(thud, clop) * g * k * swell * rng.uniform(0.75, 1.1), at + off)
            at += step * rng.uniform(0.97, 1.03)
    rumble = lowpass(noise(d + 0.4), 130) * np.interp(np.linspace(0, 1, len(out)), [0, 0.35, 0.7, 1], [0, 1, 0.8, 0]) * 1.4
    write(os.path.join(S, "gallop.wav"), reverb(mix(out, rumble * 0.5), 0.16, 0.7))
    # 동전: 구리 돈 몇 닢이 손바닥에 떨어진다
    out = np.zeros(int(0.9 * SR))
    for k, at in enumerate((0.0, 0.07, 0.125, 0.22, 0.34)):
        f = rng.uniform(2300, 3100)
        t = t_(0.32)
        ring = sum(a * np.sin(2 * np.pi * f * m * t) * np.exp(-t * dcy) for m, a, dcy in ((1, 1.0, 16), (1.52, 0.6, 20), (2.31, 0.35, 28)))
        tick = bandpass(noise(0.012), 2500, 9000) * env(int(0.012 * SR), 0.0005, 0.01, curve=6)
        place(out, mix(ring * 0.6, tick * 0.5) * rng.uniform(0.6, 1.0), at)
    write(os.path.join(S, "coin.wav"), reverb(out, 0.10, 0.4))


def _ogg(name, out, rms_db):
    """두 귀 소리를 되풀이해 틀 수 있게(끝과 처음이 이어짐) ogg로"""
    import subprocess, tempfile
    out = out * 10 ** (rms_db / 20) / np.sqrt((out ** 2).mean())
    out = np.tanh(out * 1.05) / 1.05
    with tempfile.TemporaryDirectory() as d:
        with wave.open(d + "/a.wav", "wb") as w:
            w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes((np.clip(out, -1, 1) * 32767).astype(np.int16).tobytes())
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", d + "/a.wav", "-c:a", "libvorbis", "-q:a", "2", "-map_metadata", "-1", os.path.join(ROOT, "sfx", name + ".ogg")], check=True)


def _ring(n, shape):
    """끝과 처음이 저절로 이어지는 잡음: 주파수마다의 크기(shape(f))를 정하고 되돌린다"""
    f = np.fft.rfftfreq(n, 1 / SR)
    X = np.fft.rfft(rng.standard_normal(n)) * shape(np.maximum(f, 1.0))
    x = np.fft.irfft(X, n)
    return x / np.sqrt((x ** 2).mean())


def air():
    """12/24 싸움터의 날씨 소리: 비(고른 빗발 + 가까이 떨어지는 방울 + 먼 울림), 바람(높낮이가 천천히 도는 바람 셋)"""
    global rng
    rng = np.random.default_rng(1224)
    n = 14 * SR
    t = np.arange(n) / n
    band = lambda lo, hi: (lambda f: 1.0 / (1.0 + (lo / f) ** 4) / (1.0 + (f / hi) ** 4))
    # 비
    out = np.zeros((n, 2))
    for c in range(2):
        out[:, c] = _ring(n, band(900, 7000)) * 0.55 + _ring(n, band(180, 700)) * 0.35 * (0.8 + 0.2 * np.sin(2 * np.pi * (2 * t + 0.3 * c)))
        for _ in range(2600):                        # 투둑: 짧고 높이가 저마다 다른 방울
            m = int(rng.uniform(0.004, 0.016) * SR)
            f = rng.uniform(700, 4200)
            drop = np.sin(2 * np.pi * f * np.arange(m) / SR * np.linspace(1.0, 1.25, m)) * np.exp(-np.linspace(0, 6, m))
            i = (int(rng.integers(n)) + np.arange(m)) % n
            out[i, c] += drop * rng.uniform(0.2, 1.0) ** 3 * 5.0
    _ogg("rain", out, -23.0)
    # 바람: 띠마다 다른 박자로 부풀었다 잦아든다. 끝자락이 휘파람처럼 조금 운다
    out = np.zeros((n, 2))
    for k, (lo, hi, g, a, b) in enumerate(((90, 320, 1.0, 1, 3), (300, 900, 0.5, 2, 5), (900, 2600, 0.16, 3, 7))):
        for c in range(2):
            sway = 0.55 + 0.45 * np.sin(2 * np.pi * (a * t + 0.21 * k + 0.12 * c)) * np.sin(2 * np.pi * (b * t + 0.4 * k))
            out[:, c] += _ring(n, band(lo, hi)) * g * (0.25 + sway)
    howl = np.cumsum(430 + 90 * np.sin(2 * np.pi * 2 * t) + 40 * np.sin(2 * np.pi * 5 * t + 1.0)) / SR
    howl -= t * (howl[-1] - round(howl[-1]))        # 한 바퀴가 딱 맞게
    whistle = np.sin(2 * np.pi * howl) * np.clip(np.sin(2 * np.pi * (2 * t + 0.1)), 0, 1) ** 3 * np.abs(_ring(n, lambda f: 1.0 / (1.0 + (f / 9.0) ** 4)))
    out += whistle[:, None] * 0.13
    _ogg("wind", out, -23.0)


def storm():
    """12/24 열전에 쓰는 소리: 한바탕 큰 바람(gale), 꺾이는 나무와 지붕(crack), 깨지는 독(jar), 멀리서 부는 뿔나팔(horn)"""
    global rng
    rng = np.random.default_rng(205)
    S = os.path.join(ROOT, "sfx")
    band = lambda lo, hi: (lambda f: 1.0 / (1.0 + (lo / f) ** 4) / (1.0 + (f / hi) ** 4))

    def splinter(sec, k):
        """나무가 찢어지는 소리: 촘촘히 터지는 짧은 딱 소리와 낮은 울림"""
        o = np.zeros(int(sec * SR))
        at = 0.0
        while at < sec * 0.7:
            m = rng.uniform(0.006, 0.03)
            f = rng.uniform(240, 1300)
            snap = (np.sin(2 * np.pi * f * t_(m)) * 0.7 + noise(m)[: len(t_(m))] * 0.6) * np.exp(-t_(m) * 190)
            place(o, snap * rng.uniform(0.25, 1.0) * (1.0 - at / sec) ** k, at)
            at += rng.uniform(0.004, 0.05) * (1 + 2.2 * at / sec)
        thud = pitch_sine(0.35, 130, 52, 9) * env(int(0.35 * SR), 0.002, 0.2, curve=5)
        place(o, thud * 0.8, 0.02)
        return o

    # 큰 바람: 땅울림이 먼저 오고, 벽처럼 덮치고, 길게 빠진다. 사이사이 부러지고 날아가는 것들
    d = 6.0
    n = int(d * SR)
    u = np.linspace(0, d, n)
    swell = np.interp(u, [0, 1.2, 2.1, 2.6, 4.0, d], [0.0, 0.25, 0.9, 1.0, 0.55, 0.0])
    low = _ring(n, band(38, 210)) * swell ** 0.8 * 1.15
    mid = _ring(n, band(240, 1100)) * swell ** 1.6 * (0.8 + 0.2 * np.sin(2 * np.pi * 3.1 * u))
    top = _ring(n, band(1300, 5200)) * swell ** 2.6 * 0.42
    ph = 2 * np.pi * np.cumsum(330 + 260 * swell + 60 * np.sin(2 * np.pi * 0.9 * u)) / SR
    howl = np.sin(ph) * swell ** 2 * np.abs(_ring(n, lambda f: 1.0 / (1.0 + (f / 7.0) ** 4))) * 0.32
    out = low + mid + top + howl
    for at in (1.9, 2.3, 2.75, 3.3):
        place(out, splinter(rng.uniform(0.5, 0.9), 1.2) * rng.uniform(1.3, 2.4), at)
    write(os.path.join(S, "gale.wav"), np.tanh(out * 0.42))
    for k in range(2):
        write(os.path.join(S, "crack_%d.wav" % k), reverb(splinter(0.7 + 0.2 * k, 1.0), 0.14, 0.5))
    # 깨지는 독: 둔한 소리 하나와 흩어지는 조각
    out = np.zeros(int(0.8 * SR))
    place(out, pitch_sine(0.12, 300, 120, 20) * env(int(0.12 * SR), 0.001, 0.08, curve=5), 0.0)
    place(out, bandpass(noise(0.09), 500, 3600) * env(int(0.09 * SR), 0.0006, 0.06, curve=5) * 1.6, 0.0)
    for _ in range(26):
        m = rng.uniform(0.03, 0.09)
        f = rng.uniform(900, 3400)
        place(out, np.sin(2 * np.pi * f * t_(m)) * np.exp(-t_(m) * 60) * rng.uniform(0.05, 0.35), abs(rng.normal(0.05, 0.13)))
    write(os.path.join(S, "jar.wav"), reverb(out, 0.10, 0.35))
    # 뿔나팔: 여럿이 조금 어긋나게 부는 낮은 소리. 입술이 떨리는 소리라 배음이 많고 처음에 미끄러져 오른다
    d = 3.0
    n = int(d * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for k in range(3):
        f0 = [98.0, 98.9, 146.6][k]
        glide = f0 * (1.0 - 0.13 * np.exp(-t * 7.0)) * (1 + 0.006 * np.sin(2 * np.pi * (4.6 + k * 0.3) * t))
        p = 2 * np.pi * np.cumsum(glide) / SR + k
        a = np.interp(t, [0, 0.12 + 0.05 * k, 0.5, 2.0, 2.8, d], [0, 0.65, 1.0, 0.9, 0.0, 0.0])
        out += sum(np.sin(p * h) * a ** (1 + 0.22 * h) / h ** 0.85 for h in range(1, 15)) * [1.0, 0.8, 0.45][k]
    out += bandpass(noise(d)[:n], 200, 900) * 0.10 * np.interp(t, [0, 0.2, 2.4, d], [0, 1, 0.5, 0])
    write(os.path.join(S, "horn.wav"), reverb(lowpass(np.tanh(out * 0.5), 1500), 0.32, 1.4))


def grand():
    """12/24 대계의 소리: 둑이 터져 밀려오는 물(flood), 갈대밭에 번지는 불(blaze), 되풀이하는 강물(torrent)과 타는 들(burning)"""
    global rng
    rng = np.random.default_rng(203)
    S = os.path.join(ROOT, "sfx")
    band = lambda lo, hi: (lambda f: 1.0 / (1.0 + (lo / f) ** 4) / (1.0 + (f / hi) ** 4))
    slow = lambda n, hz: np.abs(_ring(n, lambda f: 1.0 / (1.0 + (f / hz) ** 4)))

    # 물머리: 땅울림이 먼저 오고, 물의 벽이 덮치고, 부딪쳐 부서지는 물소리가 길게 이어진다
    d = 7.0
    n = int(d * SR)
    u = np.linspace(0, d, n)
    swell = np.interp(u, [0, 0.9, 1.7, 2.3, 3.2, 4.6, d], [0.05, 0.28, 0.74, 1.0, 0.95, 0.6, 0.0])
    out = _ring(n, band(28, 120)) * swell ** 0.7 * 1.25
    out += _ring(n, band(130, 620)) * swell ** 1.3 * (0.6 + 0.4 * slow(n, 6.0)) * 1.0
    out += _ring(n, band(700, 2600)) * swell ** 2.0 * (0.35 + 0.65 * slow(n, 11.0)) * 0.55
    out += _ring(n, band(2800, 9000)) * swell ** 2.8 * (0.3 + 0.7 * slow(n, 17.0)) * 0.34
    for _ in range(70):                               # 둑과 바위에 부딪치는 물 덩이
        at = rng.uniform(1.6, 5.0)
        m = rng.uniform(0.10, 0.34)
        hit = _ring(int(m * SR), band(90, rng.uniform(500, 1700))) * env(int(m * SR), 0.012, m * 0.7, curve=5)
        place(out, hit * rng.uniform(0.3, 1.1) * np.interp(at, u, swell), at)
    write(os.path.join(S, "flood.wav"), np.tanh(out * 0.40))

    def crackle(n, count, k):
        """마른 줄기가 터지는 소리: 아주 짧은 딱 소리"""
        o = np.zeros(n)
        for _ in range(count):
            m = rng.uniform(0.002, 0.012)
            f = rng.uniform(500, 4200)
            snap = np.sin(2 * np.pi * f * t_(m) + rng.uniform(0, 6)) * np.exp(-t_(m) * rng.uniform(260, 900))
            i = int(rng.integers(max(1, n - len(snap))))
            o[i : i + len(snap)] += snap * rng.uniform(0.1, 1.0) ** 2 * k
        return o

    # 불: 확 붙는 숨소리 → 바람을 타고 커지는 우르릉 → 잦아든다
    d = 6.5
    n = int(d * SR)
    u = np.linspace(0, d, n)
    swell = np.interp(u, [0, 0.18, 0.6, 2.4, 4.4, d], [0.0, 0.75, 0.5, 1.0, 0.8, 0.0])
    flap = 0.55 + 0.45 * slow(n, 9.0)
    out = _ring(n, band(45, 190)) * swell * flap * 1.2 + _ring(n, band(200, 800)) * swell ** 1.4 * flap * 0.62
    out += _ring(n, band(1200, 5200)) * swell ** 2.2 * (0.3 + 0.7 * slow(n, 14.0)) * 0.20
    out += crackle(n, 900, 5.5) * np.interp(u, [0, 0.5, 2.5, d], [0.2, 0.7, 1.0, 0.3])
    write(os.path.join(S, "blaze.wav"), np.tanh(out * 0.42))

    # 되풀이: 불어난 강 · 타는 들
    n = 12 * SR
    t = np.arange(n) / n
    out = np.zeros((n, 2))
    for c in range(2):
        out[:, c] = _ring(n, band(60, 260)) * 0.9 * (0.75 + 0.25 * np.sin(2 * np.pi * (3 * t + 0.2 * c)))
        out[:, c] += _ring(n, band(300, 1300)) * (0.35 + 0.65 * slow(n, 5.0)) * 0.7 + _ring(n, band(1600, 6000)) * (0.2 + 0.8 * slow(n, 9.0)) * 0.22
    _ogg("torrent", out, -23.0)
    out = np.zeros((n, 2))
    for c in range(2):
        out[:, c] = _ring(n, band(50, 240)) * (0.5 + 0.5 * slow(n, 7.0)) + _ring(n, band(260, 900)) * (0.4 + 0.6 * slow(n, 10.0)) * 0.42
        out[:, c] += crackle(n, 700, 4.0)
    _ogg("burning", out, -23.0)


def hoof():
    """12/31에 더한 것: 영웅이 탄 말의 한 걸음(「다가닥」 네 박). mount.gd가 걸음마다 하나씩 골라 낸다"""
    global rng
    rng = np.random.default_rng(1231)
    S = os.path.join(ROOT, "sfx")
    for v in range(4):
        out = np.zeros(int(0.62 * SR))
        f = 66 + v * 4.5
        for off, k in ((0.0, 0.62), (0.088, 0.78), (0.128, 0.70), (0.222, 1.0)):
            thud = pitch_sine(0.15, f * 1.9, f, 7) * env(int(0.15 * SR), 0.002, 0.12, curve=6)
            clop = bandpass(noise(0.05), 340, 1300) * env(int(0.05 * SR), 0.001, 0.038, curve=6) * 0.62
            grit = bandpass(noise(0.10), 1400, 4200) * env(int(0.10 * SR), 0.004, 0.07, curve=5) * 0.10          # 튀는 흙
            place(out, mix(thud, clop, grit) * k * rng.uniform(0.85, 1.1), max(0.0, off + rng.uniform(-0.006, 0.006)))
        write(os.path.join(S, "hoof_%d.wav" % v), reverb(out, 0.10, 0.5))


if __name__ == "__main__":
    import sys
    if "hoof" in sys.argv:
        hoof()
        sys.exit()
    if "grand" in sys.argv:
        grand()
        sys.exit()
    if "storm" in sys.argv:
        storm()
        sys.exit()
    if "air" in sys.argv:
        air()
        sys.exit()
    if "more" not in sys.argv:          # "more"만 주면 뒤에 더한 소리만 만든다
        sfx()
    sfx_more()
    print("효과음을 만들었다:", ROOT)
