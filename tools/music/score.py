"""작은 MIDI 악보 도구: 박(beat) 단위로 음을 놓고 MIDI 파일(형식 1)로 쓴다.

- 음 이름: C4 = 60, 'Bb3', 'F#5'. 쉼표는 'r'.
- 선율 줄 표기: "A4:2 G4:.5 A4:.5 C5:1 | D5:3" (마디 줄 '|'는 읽기 편하라고 쓰는 것, 무시됨)
  앞붙이: '/' 반음 아래에서 미끄러져 올라옴, '//' 온음 아래에서, '~' 떨기(트레몰로), '>' 강하게, '.' 짧게(스타카토)
- 사람 손맛: 시작 시각과 세기에 작은 흔들림(씨앗 고정).
"""
import random
import struct

PPQ = 480
NOTE_BASE = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def pitch(name):
    if isinstance(name, int):
        return name
    n = name.strip()
    p = NOTE_BASE[n[0].upper()]
    i = 1
    while i < len(n) and n[i] in "#b":
        p += 1 if n[i] == "#" else -1
        i += 1
    octave = int(n[i:])
    return 12 * (octave + 1) + p


def parse_line(line):
    """'A4:2 /D5:1 r:.5' → [(접두, 음 또는 None, 길이)]"""
    out = []
    for tok in line.replace("|", " ").split():
        pre = ""
        while tok and tok[0] in "/~>.":
            pre += tok[0]
            tok = tok[1:]
        name, dur = tok.split(":")
        d = float(dur)
        out.append((pre, None if name == "r" else pitch(name), d))
    return out


def _vlq(n):
    out = [n & 0x7F]
    n >>= 7
    while n:
        out.append((n & 0x7F) | 0x80)
        n >>= 7
    return bytes(reversed(out))


class Score:
    def __init__(self, bpm, seed=1, beats_per_bar=4):
        self.bpm = bpm
        self.bpb = beats_per_bar
        self.rng = random.Random(seed)
        self.ev = []  # (tick, order, channel, bytes, 악보상 박 — 되풀이 복사 때 어느 부분인지 가림, 설정은 None)
        self.tempos = [(0, bpm)]
        self.end_beat = 0.0

    # ---- 기본 ----
    def t(self, beat):
        return max(0, int(round(beat * PPQ)))

    def bar(self, n):
        """n번째 마디(0부터)의 첫 박"""
        return n * self.bpb

    def _add(self, beat, order, ch, data, nominal=-1.0):
        """nominal: 악보상 박(흔들림 전). -1이면 beat 그대로, None이면 곡 전체 설정."""
        nb = beat if nominal == -1.0 else nominal
        self.ev.append((self.t(beat), order, ch, bytes(data), nb))

    def tempo(self, beat, bpm):
        self.tempos.append((self.t(beat), bpm))

    def setup(self, ch, program, bank=0, vol=100, pan=64, rev=50, cho=0, expr=127):
        if bank is not None:  # 북 채널(9)은 뱅크를 보내지 않음
            self._add(0, 1, ch, [0xB0 | ch, 0, bank], None)
            self._add(0, 1, ch, [0xB0 | ch, 32, 0], None)
        self._add(0, 1, ch, [0xC0 | ch, program], None)
        for num, val in ((7, vol), (10, pan), (91, rev), (93, cho), (11, expr), (2, expr), (1, 0)):
            self._add(0, 1, ch, [0xB0 | ch, num, val], None)
        # 피치 벤드 범위 ±2반음
        for num, val in ((101, 0), (100, 0), (6, 2), (38, 0), (101, 127), (100, 127)):
            self._add(0, 1, ch, [0xB0 | ch, num, val], None)

    def cc(self, ch, beat, num, val):
        self._add(beat, 1, ch, [0xB0 | ch, num, max(0, min(127, int(val)))])

    def expr(self, ch, beat, val):
        """표현 세기: CC11과 CC2(MuseScore의 Expr. 악기)를 함께"""
        self.cc(ch, beat, 11, val)
        self.cc(ch, beat, 2, val)

    def swell(self, ch, b0, b1, v0, v1, steps=16):
        for i in range(steps + 1):
            k = i / steps
            self.expr(ch, b0 + (b1 - b0) * k, v0 + (v1 - v0) * k)

    def bend(self, ch, beat, semis):
        v = int(8192 + max(-1.0, min(1.0, semis / 2.0)) * 8191)
        self._add(beat, 1, ch, [0xE0 | ch, v & 0x7F, (v >> 7) & 0x7F])

    def note(self, ch, beat, dur, p, vel=90, jitter=0.012, legato=0.96, vj=5):
        if p is None:
            return
        b = beat + (self.rng.gauss(0, jitter) if jitter else 0.0)
        b = max(0.0, b)
        v = max(1, min(127, int(vel + self.rng.uniform(-vj, vj))))
        p = pitch(p)
        self._add(b, 2, ch, [0x90 | ch, p, v], beat)
        self._add(b + max(0.05, dur * legato), 0, ch, [0x80 | ch, p, 0], beat)
        self.end_beat = max(self.end_beat, beat + dur)

    def chord(self, ch, beat, dur, notes, vel=80, spread=0.0, **kw):
        for i, n in enumerate(notes):
            self.note(ch, beat + i * spread, dur - i * spread, n, vel, **kw)

    def line(self, ch, beat, text, vel=92, transpose=0, legato=0.97, jitter=0.012, slide_beats=0.18):
        """선율 줄을 놓고 끝난 박을 돌려줌"""
        b = beat
        for pre, p, d in parse_line(text):
            if p is not None:
                p += transpose
                v = vel + (14 if ">" in pre else 0)
                lg = 0.45 if "." in pre else legato
                if "//" in pre or "/" in pre:
                    semis = -2.0 if "//" in pre else -1.0
                    self.bend(ch, b - 0.01, semis)
                    steps = 6
                    for i in range(1, steps + 1):
                        self.bend(ch, b + slide_beats * i / steps, semis * (1 - i / steps))
                if "~" in pre:
                    # 떨기: 짧게 되풀이
                    n = max(2, int(d / 0.125))
                    for i in range(n):
                        self.note(ch, b + i * d / n, d / n, p, v - 10 + (i % 2) * 6, jitter=0.004, legato=0.8)
                else:
                    self.note(ch, b, d, p, v, jitter=jitter, legato=lg)
            b += d
        return b

    def repeat_body(self, a_beat, e_beat, times):
        """a~e 박(되풀이 부분)을 times번 잇달아 놓는다. 곡 끝 울림이 다음 바퀴 처음에 자연스럽게 겹치도록
        렌더할 때 쓴다(두 번째 바퀴를 게임용 되풀이 구간으로 잘라 씀)."""
        L = e_beat - a_beat
        out = []
        for tick, order, ch, data, nb in self.ev:
            if nb is not None and a_beat - 1e-6 <= nb < e_beat - 1e-6:
                for k in range(times):
                    out.append((tick + int(round(k * L * PPQ)), order, ch, data, nb + k * L))
            else:
                out.append((tick, order, ch, data, nb))
        self.ev = out
        self.end_beat = max(self.end_beat, e_beat + (times - 1) * L)

    # ---- 쓰기 ----
    def write(self, path):
        tracks = {}
        for tick, order, ch, data, _nb in self.ev:
            tracks.setdefault(ch, []).append((tick, order, data))
        chunks = []
        # 빠르기 트랙
        tempo_ev = []
        for tick, bpm in sorted(self.tempos):
            us = int(60_000_000 / bpm)
            tempo_ev.append((tick, 1, bytes([0xFF, 0x51, 0x03, (us >> 16) & 0xFF, (us >> 8) & 0xFF, us & 0xFF])))
        tempo_ev.append((0, 0, bytes([0xFF, 0x58, 0x04, self.bpb, 2, 24, 8])))
        chunks.append(self._track(tempo_ev))
        for ch in sorted(tracks):
            chunks.append(self._track(tracks[ch]))
        head = b"MThd" + struct.pack(">IHHH", 6, 1, len(chunks), PPQ)
        with open(path, "wb") as f:
            f.write(head)
            for c in chunks:
                f.write(c)

    @staticmethod
    def _track(events):
        events = sorted(events, key=lambda e: (e[0], e[1]))
        out = bytearray()
        last = 0
        for tick, _o, data in events:
            out += _vlq(tick - last)
            out += data
            last = tick
        out += _vlq(0) + bytes([0xFF, 0x2F, 0x00])
        return b"MTrk" + struct.pack(">I", len(out)) + bytes(out)

    def seconds(self, beat):
        # 빠르기가 한 번만 바뀐다고 보고 어림(악보 길이 표시용)
        return beat * 60.0 / self.bpm
