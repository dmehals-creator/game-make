#!/usr/bin/env python3
"""배수진 소리 만들기: 효과음과 음악을 numpy로 합성해 assets/audio/에 WAV로 쓴다.
외부 녹음을 쓰지 않으므로 저작권 걱정이 없다. 실행: python3 tools/gen_audio.py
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
    # 휘두름: 주파수가 올라가는 바람 소리
    for k in range(3):
        d = 0.24
        n = noise(d)
        cut = np.linspace(700 + k * 150, 3200 + k * 300, len(n))
        x = bandpass(n, cut * 0.35, cut) * env(len(n), 0.06, 0.16, curve=5)
        write(os.path.join(S, f"swing_{k}.wav"), x)
    for k in range(2):
        d = 0.42
        n = noise(d)
        cut = np.linspace(400 + k * 100, 2200, len(n))
        x = bandpass(n, cut * 0.3, cut) * env(len(n), 0.12, 0.28, curve=4)
        x += 0.4 * pitch_sine(d, 120, 70) * env(len(n), 0.1, 0.3)
        write(os.path.join(S, f"swing_heavy_{k}.wav"), x)
    # 벰: 둔탁한 타격 + 짧은 파열
    for k in range(4):
        d = 0.22
        thump = pitch_sine(d, 160 + k * 15, 55) * env(int(d * SR), 0.002, 0.12, curve=6)
        crack = bandpass(noise(0.05), 600, 4000) * env(int(0.05 * SR), 0.001, 0.04, curve=6)
        flesh = bandpass(noise(0.12), 200, 1200) * env(int(0.12 * SR), 0.002, 0.08, curve=5) * 0.6
        write(os.path.join(S, f"hit_{k}.wav"), mix(thump, crack * 0.8, flesh))
    for k in range(2):
        d = 0.5
        thump = pitch_sine(d, 120, 38, 4) * env(int(d * SR), 0.002, 0.35, curve=5)
        crack = bandpass(noise(0.12), 300, 5000) * env(int(0.12 * SR), 0.001, 0.08, curve=5)
        write(os.path.join(S, f"hit_heavy_{k}.wav"), reverb(mix(thump * 1.2, crack), 0.18, 0.6))
    # 받아치기: 쇠가 부딪는 맑은 소리
    t = t_(0.9)
    metal = sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t * dcy) for f, a, dcy in
                [(820, 1.0, 5), (1312, 0.7, 6), (2150, 0.5, 7), (3270, 0.35, 9), (4410, 0.25, 11)])
    metal += bandpass(noise(0.9), 2000, 8000) * np.exp(-t * 40) * 0.6
    write(os.path.join(S, "clang.wav"), reverb(metal * env(len(t), 0.001, 0.8, curve=3), 0.2, 0.5))
    # 맞음
    d = 0.3
    write(os.path.join(S, "hurt.wav"), mix(pitch_sine(d, 110, 60) * env(int(d * SR), 0.002, 0.2), bandpass(noise(d), 150, 900) * env(int(d * SR), 0.01, 0.2) * 0.5))
    # 피하기
    d = 0.3
    n = noise(d)
    write(os.path.join(S, "dodge.wav"), bandpass(n, np.linspace(300, 900, len(n)), np.linspace(1200, 3000, len(n))) * env(len(n), 0.08, 0.2) * 0.6)
    # 전고(큰 북)
    for k in range(3):
        d = 1.2
        n = int(d * SR)
        body = pitch_sine(d, 95 + k * 6, 62 + k * 3, 5) * env(n, 0.003, 0.8, curve=4)
        body += 0.4 * pitch_sine(d, 160 + k * 8, 100, 8) * env(n, 0.003, 0.3, curve=5)
        skin = bandpass(noise(0.08), 100, 2500) * env(int(0.08 * SR), 0.001, 0.06, curve=6)
        write(os.path.join(S, f"drum_{k}.wav"), reverb(mix(body, skin * 0.7), 0.3, 1.0))
    # 징
    d = 3.5
    t = t_(d)
    g = sum(a * np.sin(2 * np.pi * f * t + 0.3 * np.sin(2 * np.pi * 0.7 * t)) * np.exp(-t * dcy) for f, a, dcy in
            [(176, 1.0, 0.8), (181, 0.6, 0.9), (352, 0.4, 1.4), (529, 0.25, 1.8), (707, 0.15, 2.4), (1093, 0.08, 3.0)])
    g *= np.minimum(1.0, t / 0.05)
    write(os.path.join(S, "gong.wav"), reverb(g, 0.25, 1.5))
    # 함성: 여러 목소리의 '와아'
    d = 2.2
    n = int(d * SR)
    out = np.zeros(n)
    for v in range(14):
        src = noise(d)
        f1 = 650 + rng.uniform(-80, 80)
        f2 = 1150 + rng.uniform(-120, 120)
        vo = bandpass(src, f1 * 0.85, f1 * 1.15) + 0.6 * bandpass(src, f2 * 0.9, f2 * 1.1)
        buzz = np.sign(np.sin(2 * np.pi * (110 + v * 9) * t_(d))) * 0.15
        e = env(n, 0.25 + rng.uniform(0, 0.25), 1.6, sustain=0.5, curve=2)
        out += (vo + lowpass(buzz, 900)) * e
    write(os.path.join(S, "roar.wav"), reverb(out, 0.3, 1.2))
    # 부장의 기합
    d = 0.45
    n = int(d * SR)
    src = noise(d)
    vo = bandpass(src, 500, 900) + 0.7 * bandpass(src, 1000, 1400) + 0.3 * lowpass(np.sign(np.sin(2 * np.pi * 135 * t_(d))), 1200)
    write(os.path.join(S, "officer_shout.wav"), reverb(vo * env(n, 0.03, 0.35, curve=3), 0.2, 0.6))
    # 쇠뇌 발사: 여러 현이 튕기는 소리
    out = np.zeros(int(0.9 * SR))
    for k in range(10):
        place(out, pluck(rng.uniform(280, 520), 0.18, 0.9, 0.97) * 0.7, k * 0.028)
        place(out, bandpass(noise(0.12), 800, 3000) * env(int(0.12 * SR), 0.01, 0.1) * 0.3, k * 0.028)
    write(os.path.join(S, "bow.wav"), out)
    # 화살 비: 짧은 탁탁 소리가 흩어짐
    out = np.zeros(int(0.8 * SR))
    for k in range(40):
        tick = bandpass(noise(0.03), 400, 3000) * env(int(0.03 * SR), 0.001, 0.02, curve=6)
        place(out, tick * rng.uniform(0.3, 1.0), rng.uniform(0, 0.4))
    write(os.path.join(S, "arrows.wav"), out)
    # 주먹밥: 밝은 퉁김 두 번
    write(os.path.join(S, "eat.wav"), mix(pluck(784, 0.5, 0.6), np.concatenate([np.zeros(int(0.09 * SR)), pluck(1175, 0.5, 0.6)])))
    # 대기술: 낮게 깔렸다가 터지는 소리
    d = 2.0
    n = int(d * SR)
    boom = pitch_sine(d, 70, 28, 2) * env(n, 0.004, 1.4, curve=3)
    blast = bandpass(noise(0.5), 80, 4000) * env(int(0.5 * SR), 0.002, 0.4, curve=4)
    pre = bandpass(noise(0.5), 200, 1500) * np.linspace(0, 1, int(0.5 * SR)) ** 2 * 0.5
    write(os.path.join(S, "ult.wav"), reverb(mix(np.concatenate([pre, boom * 1.3]), np.concatenate([np.zeros(len(pre)), blast])), 0.3, 1.5))
    # 메뉴
    write(os.path.join(S, "ui_move.wav"), bandpass(noise(0.05), 1500, 5000) * env(int(0.05 * SR), 0.001, 0.03) * 0.5)
    wood = sum(a * np.sin(2 * np.pi * f * t_(0.25)) * np.exp(-t_(0.25) * dcy) for f, a, dcy in [(820, 1, 18), (1460, 0.5, 25), (2300, 0.3, 30)])
    write(os.path.join(S, "ui_ok.wav"), wood)


# ---------- 음악 ----------
PENTA = [0, 3, 5, 7, 10]  # 단조 오음계(라·도·레·미·솔 꼴)


def note(base, degree, octave=0):
    o, d = divmod(degree, 5)
    semi = PENTA[d] + 12 * (o + octave)
    return base * 2 ** (semi / 12)


def music_title():
    """처음 화면: 고요한 퉁김과 종, 낮은 울림. 약 32초, 이어 붙여 되풀이"""
    d = 32.0
    out = np.zeros(int(d * SR))
    base = 146.83  # D3
    t = t_(d)
    drone = 0.12 * np.sin(2 * np.pi * base / 2 * t) + 0.06 * np.sin(2 * np.pi * base * t + 0.4)
    drone *= 0.6 + 0.4 * np.sin(2 * np.pi * t / d) ** 2
    out += drone
    phrase = [(0, 4, 1.0), (1.2, 3, 0.6), (1.8, 2, 0.6), (2.4, 0, 1.6), (4.8, 2, 0.8), (5.6, 3, 0.8), (6.4, 4, 0.8), (7.2, 7, 2.2),
              (10.0, 6, 0.8), (10.8, 5, 0.8), (11.6, 4, 1.6), (13.6, 3, 0.6), (14.2, 2, 1.8)]
    for rep, off in enumerate([0.0, 16.0]):
        for (at, deg, ln) in phrase:
            out_note = pluck(note(base * 2, deg + (1 if rep and deg < 4 else 0)), ln + 1.2, 0.35, 0.9985)
            place(out, out_note * 0.55, off + at)
        place(out, bell(note(base * 4, 0), 3.0) * 0.18, off + 7.2)
        place(out, bell(note(base * 4, 2), 3.0) * 0.14, off + 14.2)
    return reverb(out, 0.35, 2.0)[: int(d * SR)]


def music_battle():
    """싸움: 큰 북의 박자, 퉁김 반복, 낮은 울림. 120박, 32초 되풀이"""
    d = 32.0
    out = np.zeros(int(d * SR))
    beat = 0.5
    base = 110.0  # A2
    drum_lo = pitch_sine(0.9, 90, 58, 5) * env(int(0.9 * SR), 0.003, 0.6, curve=4)
    drum_hi = pitch_sine(0.4, 180, 110, 8) * env(int(0.4 * SR), 0.002, 0.2, curve=5) * 0.5
    rim = bandpass(noise(0.05), 800, 5000) * env(int(0.05 * SR), 0.001, 0.03) * 0.25
    pattern = [1, 0, 0.5, 0, 1, 0.5, 0.5, 0, 1, 0, 0.5, 0, 1, 0.5, 1, 0.7]
    for bar in range(int(d / (beat * 4))):
        for k, v in enumerate(pattern):
            at = bar * beat * 4 + k * beat / 4
            if v >= 1:
                place(out, drum_lo * 0.9, at)
            elif v > 0:
                place(out, drum_hi * v, at)
            if k % 4 == 2:
                place(out, rim, at)
    # 퉁김 반복(오스티나토)
    ost = [0, 0, 3, 2, 0, 0, 4, 3]
    for bar in range(int(d / (beat * 4))):
        for k, deg in enumerate(ost):
            at = bar * beat * 4 + k * beat / 2
            place(out, pluck(note(base * 2, deg + (5 if bar % 4 == 3 and k > 3 else 0)), 0.5, 0.5, 0.993) * 0.32, at)
    # 낮은 나팔 같은 울림(톱니파를 낮게 거른 것)
    t = t_(d)
    chord = [note(base / 2, 0), note(base / 2, 2), note(base / 2, 4)]
    horn = np.zeros_like(t)
    for f in chord:
        horn += 2 * ((t * f) % 1.0) - 1
    horn = lowpass(horn, 500) * (0.55 + 0.45 * np.sin(2 * np.pi * t / 8.0) ** 2) * 0.16
    out += horn
    return reverb(out, 0.18, 1.2)[: int(d * SR)]


def music_chase():
    """추격: 빠른 큰북(150박), 4마디마다 올라가는 퉁김, 높게 깔리는 울림. 25.6초 되풀이"""
    beat = 0.4
    bars = 16
    d = beat * 4 * bars
    out = np.zeros(int(d * SR))
    base = 110.0  # A2
    drum_lo = pitch_sine(0.7, 95, 60, 5) * env(int(0.7 * SR), 0.003, 0.45, curve=4)
    drum_hi = pitch_sine(0.3, 200, 120, 8) * env(int(0.3 * SR), 0.002, 0.15, curve=5) * 0.5
    rim = bandpass(noise(0.05), 900, 6000) * env(int(0.05 * SR), 0.001, 0.03) * 0.28
    pattern = [1, 0, 0.6, 0.4, 1, 0, 0.6, 0.4, 1, 0.5, 0.6, 0.4, 1, 0.7, 1, 0.8]
    for bar in range(bars):
        for k, v in enumerate(pattern):
            at = bar * beat * 4 + k * beat / 4
            if v >= 1:
                place(out, drum_lo * 0.95, at)
            elif v > 0:
                place(out, drum_hi * v, at)
            if k % 2 == 1:
                place(out, rim * (0.6 if k % 4 == 1 else 1.0), at)
        if bar % 4 == 0:
            place(out, bell(note(base * 4, 0), 2.0) * 0.12, bar * beat * 4)
    ost = [0, 2, 3, 4, 3, 2, 4, 5]
    for bar in range(bars):
        lift = [0, 0, 2, 3][bar % 4]
        for k, deg in enumerate(ost):
            at = bar * beat * 4 + k * beat / 2
            place(out, pluck(note(base * 2, deg + lift), 0.4, 0.6, 0.992) * 0.3, at)
    t = t_(d)
    chord = [note(base / 2, 0), note(base / 2, 2), note(base / 2, 4), note(base, 0)]
    horn = np.zeros_like(t)
    for f in chord:
        horn += 2 * ((t * f) % 1.0) - 1
    horn = lowpass(horn, 700) * (0.5 + 0.5 * np.sin(2 * np.pi * t / 6.4) ** 2) * 0.14
    out += horn
    return reverb(out, 0.16, 1.0)[: int(d * SR)]


def music_victory():
    d = 6.0
    out = np.zeros(int(d * SR))
    base = 220.0
    for k, deg in enumerate([0, 2, 4, 5, 7]):
        place(out, pluck(note(base, deg), 2.5, 0.5, 0.998) * 0.5, k * 0.18)
    place(out, bell(note(base * 2, 0), 4.0) * 0.4, 0.9)
    place(out, pitch_sine(1.5, 90, 58, 5) * env(int(1.5 * SR), 0.003, 0.8) * 0.8, 0.0)
    place(out, pitch_sine(1.5, 90, 58, 5) * env(int(1.5 * SR), 0.003, 0.8) * 0.8, 0.9)
    return reverb(out, 0.3, 1.5)[: int(d * SR)]


if __name__ == "__main__":
    # 인자 없이: 전부 다시 만든다. 이름을 주면 그 곡만(예: python3 tools/gen_audio.py chase)
    import sys
    only = set(sys.argv[1:])
    M = os.path.join(ROOT, "music")
    if not only:
        sfx()
    for name, fn in [("title", music_title), ("battle", music_battle), ("victory", music_victory), ("chase", music_chase)]:
        if not only or name in only:
            write(os.path.join(M, name + ".wav"), fn())
    print("소리를 만들었다:", ROOT)
