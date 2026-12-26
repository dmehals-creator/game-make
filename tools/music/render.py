"""악보(pieces.py) → MIDI → FluidSynth(MuseScore General, MIT) → 소리 고르기·되풀이 이음 → wav/ogg/mp3

실행: python3 tools/music/render.py [곡 이름 ...]   (이름이 없으면 모두)
필요: apt-get install -y fluidsynth musescore-general-soundfont ffmpeg
나오는 곳: build/music/<이름>.mid · .wav(되풀이 이음) · _preview.mp3(듣기용)
          assets/audio/music/<이름>.ogg(게임용) · assets/audio/music/loops.json(되풀이 시작 초)
"""
import json
import os
import subprocess
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import pieces  # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "build", "music")
GAME = os.path.join(ROOT, "assets", "audio", "music")
SF = "/usr/share/sounds/sf3/MuseScore_General_Full.sf3"
SR = 48000

# 곡마다: 되풀이 시작 마디(None이면 되풀이 없음), 목표 크기(LUFS)
LOOP = {"map": (0, -18.0), "battle": (4, -15.0), "victory": (None, -15.0), "xingyang": (0, -18.0), "hanxia": (4, -15.0), "bigwind": (0, -18.0), "song_w": (0, -20.0), "song_e": (0, -20.0), "song_n": (0, -20.0)}
# 되풀이 한 바퀴만 남길 곡(처음부터 앞 바퀴의 울림이 깔려도 되는 것) — 함께 트는 노래는 길이가 표본 하나까지 같아야 한다
ONE_LAP = ("song_w", "song_e", "song_n")


def run(cmd, **kw):
    return subprocess.run(cmd, check=True, capture_output=True, text=True, **kw)


def render(name):
    os.makedirs(OUT, exist_ok=True)
    score, bars = pieces.PIECES[name]()
    spb = int(60_000_000 / score.bpm) / 1e6  # MIDI 빠르기는 4분음표당 마이크로초(정수)
    bar_s = spb * score.bpb
    loop_start_bar, lufs = LOOP[name]
    if loop_start_bar is not None:
        # 되풀이 부분을 세 번 잇달아 렌더하고 두 번째 바퀴를 되풀이 구간으로 쓴다.
        # 그러면 되풀이가 시작되는 자리에는 '앞 바퀴 끝의 울림'이 실제로 들어 있어 이음매가 자연스럽다.
        a_beat, e_beat = loop_start_bar * score.bpb, bars * score.bpb
        score.repeat_body(a_beat, e_beat, 3)
    mid = os.path.join(OUT, name + ".mid")
    score.write(mid)
    raw = os.path.join(OUT, name + "_raw.wav")
    run(["fluidsynth", "-ni", "-q", "-F", raw, "-T", "wav", "-O", "float", "-r", str(SR), "-g", "0.5",
         "-o", "synth.polyphony=768",
         "-o", "synth.reverb.active=1", "-o", "synth.reverb.room-size=0.72", "-o", "synth.reverb.damp=0.38",
         "-o", "synth.reverb.width=0.95", "-o", "synth.reverb.level=0.82", "-o", "synth.chorus.active=0",
         SF, mid])
    pcm = run_pcm(raw)
    seam = None
    if loop_start_bar is not None:
        a = int(round(loop_start_bar * bar_s * SR))
        L = int(round((bars - loop_start_bar) * bar_s * SR))
        game = pcm[:a + 2 * L].copy()
        loop_offset = (a + L) / SR
        # 이음매: 두 번째 바퀴 끝 30ms를 '첫 바퀴 끝'(= 되풀이 시작 바로 앞에 실제로 있던 소리)으로 서서히 바꿔,
        # 끝 → 되풀이 시작으로 뛸 때 파형이 그대로 이어지게 한다. 처음 한 번(첫 바퀴 → 두 번째)은 렌더 그대로.
        m = int(0.03 * SR)
        w = (0.5 - 0.5 * np.cos(np.linspace(0, np.pi, m)))[:, None]
        e = a + 2 * L
        game[e - m:e] = (1 - w) * pcm[e - m:e] + w * pcm[a + L - m:a + L]
        seam = seam_click(game, a + L)
        if name in ONE_LAP:
            game = game[a + L:]
            loop_offset = 0.0
    else:
        game = trim_tail(pcm)
        loop_offset = None
    gain = loudness_gain(game, lufs)
    game = soft_limit(game * gain)
    wav = os.path.join(OUT, name + ".wav")
    write_wav(wav, game)
    # 듣기용: 되풀이 곡은 한 바퀴 + 되풀이로 돌아간 뒤 20초 + 끝을 부드럽게
    if loop_start_bar is not None:
        o = int(round(loop_offset * SR))
        prev = np.concatenate([game[:o], game[o:o + int(20.0 * SR)]]) if o else game.copy()
        fade = int(4.0 * SR)
        prev[-fade:] *= np.linspace(1, 0, fade)[:, None]
    else:
        prev = game
    tmp = os.path.join(OUT, name + "_prev.wav")
    write_wav(tmp, prev)
    mp3 = os.path.join(OUT, name + "_preview.mp3")
    run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-codec:a", "libmp3lame", "-b:a", "192k", mp3])
    os.remove(tmp)
    os.remove(raw)
    info = {"name": name, "bpm": score.bpm, "bars": bars, "seconds": round(len(game) / SR, 2),
            "loop_offset": None if loop_offset is None else round(loop_offset, 4), "gain_db": round(20 * np.log10(gain), 2),
            "peak": round(float(np.max(np.abs(game))), 3), "seam_db": seam}
    with open(os.path.join(OUT, name + ".json"), "w") as f:
        json.dump(info, f, ensure_ascii=False)
    to_game(name, wav, loop_offset)
    print(info)


def to_game(name, wav, loop_offset):
    """게임용 Ogg Vorbis(q5, 약 160kbps)와 되풀이 시작 초를 assets/audio/music/에 쓴다"""
    os.makedirs(GAME, exist_ok=True)
    run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "5",
         os.path.join(GAME, name + ".ogg")])
    path = os.path.join(GAME, "loops.json")
    loops = {}
    if os.path.exists(path):
        with open(path) as f:
            loops = json.load(f)
    loops[name] = -1.0 if loop_offset is None else round(loop_offset, 4)
    with open(path, "w") as f:
        json.dump(loops, f, ensure_ascii=False, indent=1, sort_keys=True)


def seam_click(game, o, n=480):
    """되풀이 이음매(끝 → o)에서 튀는 소리 크기: 이음매 앞뒤 1ms의 2차 차분 크기를 곡 전체 평균과 비교(dB, 0 근처면 정상)"""
    y = np.concatenate([game[-n:], game[o:o + n]])
    d2 = np.abs(np.diff(y, n=2, axis=0)).max(axis=1)
    ref = np.abs(np.diff(game[o:o + 20 * SR], n=2, axis=0)).max(axis=1)
    k = n - 1
    return round(float(20 * np.log10(d2[k - 48:k + 48].max() / (np.percentile(ref, 99.9) + 1e-12))), 1)


def trim_tail(x, floor_db=-60.0, fade_s=0.6):
    """끝의 거의 들리지 않는 울림을 잘라 내고 짧게 줄여 끝냄"""
    win = int(0.05 * SR)
    m = np.max(np.abs(x), axis=1)
    n = len(m) // win
    env = m[:n * win].reshape(n, win).max(axis=1)
    peak = env.max()
    above = np.where(env > peak * 10 ** (floor_db / 20))[0]
    end = min(len(x), (above[-1] + 1) * win) if len(above) else len(x)
    y = x[:end].copy()
    f = min(int(fade_s * SR), len(y))
    y[-f:] *= np.linspace(1, 0, f)[:, None] ** 2
    return y


def run_pcm(path):
    p = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-f", "f32le", "-ac", "2", "-ar", str(SR), "-"],
                       check=True, capture_output=True)
    return np.frombuffer(p.stdout, dtype=np.float32).reshape(-1, 2).astype(np.float64)


def loudness_gain(x, target):
    """ffmpeg ebur128(ITU-R BS.1770)로 통합 크기를 재고 목표까지의 배율을 돌려줌"""
    tmp = os.path.join(OUT, "_measure.wav")
    write_wav(tmp, x * 0.5)
    p = subprocess.run(["ffmpeg", "-nostats", "-i", tmp, "-af", "ebur128=framelog=quiet", "-f", "null", "-"],
                       capture_output=True, text=True)
    os.remove(tmp)
    L = None
    for line in p.stderr.splitlines():
        line = line.strip()
        if line.startswith("I:") and "LUFS" in line:
            L = float(line.split()[1])
    if L is None:
        raise RuntimeError("크기를 재지 못함")
    L += 20 * np.log10(2.0)  # 잴 때 절반으로 줄여 넘침을 막았으니 되돌림
    return 10 ** ((target - L) / 20)


def soft_limit(x, ceiling=0.93):
    """넘치는 꼭대기만 부드럽게 누름"""
    y = x.copy()
    over = np.abs(y) > ceiling * 0.8
    k = ceiling * 0.8
    y[over] = np.sign(y[over]) * (k + (ceiling - k) * np.tanh((np.abs(y[over]) - k) / (ceiling - k)))
    return y


def write_wav(path, x):
    pcm = np.clip(x, -1, 1)
    data = (pcm * 32767).astype("<i2").tobytes()
    import wave
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)


if __name__ == "__main__":
    names = sys.argv[1:] or list(pieces.PIECES)
    for n in names:
        render(n)
