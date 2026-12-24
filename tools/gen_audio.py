#!/usr/bin/env python3
"""배수진 효과음 만들기(합성하는 것만): 피하기·징·주먹밥·메뉴·말발굽·동전 → assets/audio/sfx/*.wav
실행: python3 tools/gen_audio.py ["more" | "air"]     # more = 말발굽·동전만, air = 날씨 소리(rain.ogg·wind.ogg)만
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
    y = np.convolve(x, ir)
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


if __name__ == "__main__":
    import sys
    if "air" in sys.argv:
        air()
        sys.exit()
    if "more" not in sys.argv:          # "more"만 주면 뒤에 더한 소리만 만든다
        sfx()
    sfx_more()
    print("효과음을 만들었다:", ROOT)
