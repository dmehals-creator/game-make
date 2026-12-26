"""배수진 음악 — 악보를 코드로 적고 MuseScore General(MIT) 음원으로 소리를 낸다.

곡: map(천하, 지도), battle(출진, 싸움), victory(개선, 이김),
    xingyang(대치, 형양의 지도), hanxia(해하, 마지막 결전), bigwind(큰 바람, 형양의 끝맺음),
    song_w · song_e · song_n(초의 노래 — 해하의 밤, 세 진영이 나눠 부르는 한 가락. 길이가 같아 함께 틀면 하나의 노래가 된다)
선율은 오음 음계(궁·상·각·치·우)로 직접 지었고, 화성은 영화 음악처럼 단조 진행을 받친다.
"""
from score import Score, pitch

# (프로그램, 뱅크) — MuseScore_General_Full.sf3
KOTO = (107, 0)
SHAKU = (77, 17)      # 샤쿠하치(퉁소 느낌), 표현 조절
FIDDLE = (110, 17)    # 피들(얼후 느낌), 표현 조절
FLUTE = (73, 17)      # 플루트(디즈 느낌)
PICCOLO = (72, 17)
VLN_SLOW = (49, 21)
VLN_FAST = (48, 21)
VLN_TREM = (44, 21)
VLA_SLOW = (49, 31)
CEL_SLOW = (49, 41)
CEL_FAST = (48, 41)
CEL_TREM = (44, 41)
BAS_SLOW = (49, 51)
BAS_FAST = (48, 51)
HORNS = (60, 17)
TROMBONE = (57, 17)
TRUMPET = (56, 17)
CHOIR = (52, 17)
TAIKO = (116, 0)
CONCERT_BD = (116, 8)
TIMPANI = (47, 0)
TUBULAR = (14, 0)
SHAMISEN = (106, 0)
REV_CYMBAL = (119, 0)

# 드럼(10번 채널, 표준 세트)
K_LOW_TOM, K_MID_TOM, K_HI_TOM = 41, 45, 48
K_CHINA, K_CRASH, K_CRASH2, K_SPLASH = 52, 49, 57, 55
K_WOOD_HI, K_WOOD_LO = 76, 77
DR = 9


def setup(s, ch, inst, **kw):
    s.setup(ch, inst[0], inst[1], **kw)


def phrase_swells(s, ch, beat, text, lo=70, hi=112, vib=0):
    """선율 줄의 음마다 숨을 넣는다: 긴 음은 부풀었다 가라앉고, 길면 떨림(비브라토)을 더함."""
    from score import parse_line
    b = beat
    for pre, p, d in parse_line(text):
        if p is not None:
            if d >= 1.0:
                s.swell(ch, b, b + d * 0.4, lo, hi, steps=6)
                s.swell(ch, b + d * 0.4, b + d * 0.95, hi, int(lo + (hi - lo) * 0.55), steps=6)
            else:
                s.expr(ch, b, int((lo + hi) / 2 + 8))
            if vib and d >= 1.5:
                s.cc(ch, b, 1, 0)
                for i in range(1, 7):
                    s.cc(ch, b + 0.45 + (d - 0.6) * i / 6, 1, int(vib * i / 6))
                s.cc(ch, b + d - 0.02, 1, 0)
        b += d
    return b


def pad(s, ch, bar0, chords, vel=70, lo=55, hi=95, beats=4):
    """현악·합창 화음: 마디마다 한 화음, 부풀었다 가라앉음"""
    for i, notes in enumerate(chords):
        b = s.bar(bar0 + i)
        s.chord(ch, b, beats, notes, vel=vel, jitter=0.02, legato=1.0)
        s.swell(ch, b, b + beats * 0.5, lo, hi, steps=8)
        s.swell(ch, b + beats * 0.5, b + beats, hi, lo + 10, steps=8)


# ------------------------------------------------------------------ 천하(지도)
def map_theme():
    """천하 — 지도 화면. D 우조(羽調, D F G A C), 66박. 32마디 ≈ 1분 56초, 처음으로 돌아가 이어짐."""
    s = Score(66, seed=11)
    KO, SH, FI, VL, VA, CE, BA, BE, BD = 0, 1, 2, 3, 4, 5, 6, 7, 8
    setup(s, KO, KOTO, vol=100, pan=46, rev=72)
    setup(s, SH, SHAKU, vol=104, pan=74, rev=85, expr=80)
    setup(s, FI, FIDDLE, vol=98, pan=86, rev=80, expr=80)
    setup(s, VL, VLN_SLOW, vol=72, pan=50, rev=95, expr=60)
    setup(s, VA, VLA_SLOW, vol=70, pan=78, rev=95, expr=60)
    setup(s, CE, CEL_SLOW, vol=80, pan=70, rev=90, expr=60)
    setup(s, BA, BAS_SLOW, vol=78, pan=64, rev=85, expr=60)
    setup(s, BE, TUBULAR, vol=92, pan=36, rev=110)
    setup(s, BD, CONCERT_BD, vol=92, pan=64, rev=70)

    # 화음(마디마다): 이름 → (낮은 소리, 첼로, 비올라, 바이올린)
    V = {
        "Dm": ("D2", ["D3", "A3"], ["F4"], ["A4", "D5"]),
        "Bb": ("Bb1", ["Bb2", "F3"], ["D4"], ["F4", "Bb4"]),
        "C": ("C2", ["C3", "G3"], ["E4"], ["G4", "C5"]),
        "F": ("F2", ["F3", "C4"], ["A4"], ["C5", "F5"]),
        "Gm": ("G1", ["G2", "D3"], ["Bb3"], ["D4", "G4"]),
    }
    prog = (["Dm", "Bb", "C", "Dm"] +                       # 0-3 들어가기
            ["Dm", "Bb", "C", "Dm", "Dm", "Bb", "C", "Dm"] +  # 4-11 A A'
            ["Bb", "F", "C", "Gm", "Dm", "Bb", "C", "Dm"] +   # 12-19 B
            ["Dm", "Bb", "C", "Dm", "Dm", "Bb", "C", "Dm"] +  # 20-27 A A' (함께)
            ["Dm", "Bb", "C", "Dm"])                         # 28-31 마무리
    # 고쟁(고토): 첫 박 낮은 소리 + 오음 음계 여덟 음 무늬
    fig = {
        "Dm": ["A3", "D4", "F4", "A4", "G4", "F4", "D4"],
        "Bb": ["F3", "Bb3", "D4", "F4", "D4", "C4", "Bb3"],
        "C": ["G3", "C4", "D4", "G4", "A4", "G4", "D4"],
        "F": ["C4", "F4", "A4", "C5", "A4", "G4", "F4"],
        "Gm": ["D4", "G4", "A4", "Bb4", "A4", "G4", "D4"],
    }
    for i, c in enumerate(prog):
        b = s.bar(i)
        low = V[c][0]
        s.note(KO, b, 2.0, pitch(low) + 12, vel=74, jitter=0.01)
        quiet = i >= 28 or i < 2
        for k, n in enumerate(fig[c]):
            s.note(KO, b + 0.5 + k * 0.5, 0.9, n, vel=(52 if quiet else 60) + (8 if k in (2, 5) else 0), jitter=0.015, legato=1.0)
        # 마디 끝 미끄럼(글리산도): 4마디마다
        if i % 4 == 3 and i < 28:
            run = ["D4", "F4", "G4", "A4", "C5", "D5", "F5"]
            for k, n in enumerate(run):
                s.note(KO, b + 3.0 + k * 0.125, 0.5, n, vel=48 + k * 4, jitter=0.004, legato=1.0)
    # 현악: 들어가기는 아주 작게, 함께 부분은 크게
    for i, c in enumerate(prog):
        lowp, cel, vla, vln = V[c]
        b = s.bar(i)
        big = 20 <= i <= 27
        lo, hi = (40, 70) if i < 4 or i >= 28 else ((62, 100) if big else (50, 84))
        s.note(BA, b, 4, lowp, vel=70, jitter=0.02, legato=1.0)
        s.chord(CE, b, 4, cel, vel=66, jitter=0.02, legato=1.0)
        s.chord(VA, b, 4, vla, vel=62, jitter=0.02, legato=1.0)
        if i >= 4:
            s.chord(VL, b, 4, vln, vel=60, jitter=0.02, legato=1.0)
        for ch in (BA, CE, VA, VL):
            s.swell(ch, b, b + 2, lo, hi, steps=6)
            s.swell(ch, b + 2, b + 4, hi, lo + 8, steps=6)

    A = "A4:2 G4:.5 A4:.5 C5:1 | /D5:3 C5:.5 A4:.5 | G4:1.5 A4:.5 F4:1 G4:1 | D4:4"
    A2 = "A4:2 G4:.5 A4:.5 C5:1 | D5:1.5 F5:.5 E5:1 D5:1 | C5:1 A4:1 G4:1 A4:1 | /D5:4"
    B = ("F5:2 G5:1 F5:.5 D5:.5 | C5:3 A4:1 | C5:1.5 D5:.5 C5:1 A4:1 | //G4:4 | "
         "A4:1 C5:1 D5:1.5 C5:.5 | A4:2 G4:1 F4:1 | G4:1.5 A4:.5 G4:1 F4:.5 G4:.5 | D4:4")
    # 4-11: 퉁소 A A'
    s.line(SH, s.bar(4), A, vel=92)
    phrase_swells(s, SH, s.bar(4), A, lo=62, hi=112, vib=40)
    s.line(SH, s.bar(8), A2, vel=94)
    phrase_swells(s, SH, s.bar(8), A2, lo=62, hi=115, vib=40)
    # 12-19: 얼후 느낌 B, 퉁소는 길게 받침
    s.line(FI, s.bar(12), B, vel=90, transpose=0)
    phrase_swells(s, FI, s.bar(12), B, lo=60, hi=110, vib=55)
    s.line(SH, s.bar(16), "A4:4 | Bb4:4 | C5:4 | A4:4", vel=70)
    phrase_swells(s, SH, s.bar(16), "A4:4 | Bb4:4 | C5:4 | A4:4", lo=45, hi=78)
    # 20-27: 둘이 함께(얼후는 한 옥타브 아래에서 따라감)
    s.line(SH, s.bar(20), A, vel=96)
    phrase_swells(s, SH, s.bar(20), A, lo=70, hi=120, vib=45)
    s.line(FI, s.bar(20), A, vel=84, transpose=-12)
    phrase_swells(s, FI, s.bar(20), A, lo=55, hi=96, vib=45)
    s.line(SH, s.bar(24), A2, vel=98)
    phrase_swells(s, SH, s.bar(24), A2, lo=70, hi=122, vib=45)
    s.line(FI, s.bar(24), A2, vel=86, transpose=-12)
    phrase_swells(s, FI, s.bar(24), A2, lo=55, hi=98, vib=45)
    # 종과 큰북
    for bar_, n, v in ((0, "D4", 70), (12, "A3", 56), (20, "D4", 74), (28, "D4", 60)):
        s.note(BE, s.bar(bar_), 6, n, vel=v, jitter=0.0)
    for bar_ in (4, 8, 12, 16, 20, 24):
        s.note(BD, s.bar(bar_), 2, "C2", vel=58 if bar_ != 20 else 76, jitter=0.0)
    s.note(BD, s.bar(19) + 3.0, 0.5, "C2", vel=60, jitter=0.0)
    s.note(BD, s.bar(19) + 3.5, 0.5, "C2", vel=70, jitter=0.0)
    return s, 32


# ------------------------------------------------------------------ 출진(싸움)
def battle_theme():
    """출진 — 싸움. A 우조(A C D E G), 132박. 56마디 ≈ 1분 42초. 4마디 들어가기 뒤 4~55마디가 되풀이됨."""
    s = Score(132, seed=7)
    FI, FL, KO, VF, CE, BA, HO, TB, TK, BD, TI, CH, VT, SH, SM = 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15
    setup(s, FI, FIDDLE, vol=122, pan=72, rev=60, expr=90)
    setup(s, FL, FLUTE, vol=96, pan=84, rev=62, expr=80)
    setup(s, KO, KOTO, vol=96, pan=40, rev=55)
    setup(s, VF, VLN_FAST, vol=104, pan=48, rev=60, expr=118)
    setup(s, CE, CEL_FAST, vol=100, pan=70, rev=50, expr=100)
    setup(s, BA, BAS_FAST, vol=96, pan=64, rev=45, expr=100)
    setup(s, HO, HORNS, vol=92, pan=56, rev=70, expr=80)
    setup(s, TB, TROMBONE, vol=88, pan=74, rev=60, expr=90)
    setup(s, TK, TAIKO, vol=100, pan=62, rev=50)
    s.setup(DR, 0, None, vol=100, pan=64, rev=45)
    setup(s, BD, CONCERT_BD, vol=112, pan=64, rev=55)
    setup(s, TI, TIMPANI, vol=100, pan=60, rev=60)
    setup(s, CH, CHOIR, vol=92, pan=64, rev=90, expr=70)
    setup(s, VT, VLN_TREM, vol=92, pan=40, rev=70, expr=70)
    setup(s, SH, SHAKU, vol=104, pan=80, rev=80, expr=80)
    setup(s, SM, SHAMISEN, vol=118, pan=30, rev=50)

    roots = {"Am": "A", "C": "C", "G": "G", "F": "F", "Em": "E", "E": "E"}
    chords = {
        "Am": ["A3", "C4", "E4"], "C": ["G3", "C4", "E4"], "G": ["G3", "B3", "D4"],
        "F": ["F3", "A3", "C4"], "Em": ["G3", "B3", "E4"], "E": ["G#3", "B3", "E4"],
    }
    theme_ch = ["Am", "C", "G", "Am", "F", "Am", "G", "Em", "Am", "C", "G", "F", "C", "G", "F", "Am"]
    B_ch = ["Am", "Am", "F", "G", "Am", "Am", "F", "G"]
    bridge_ch = ["F", "G", "Em", "Am", "F", "G", "E", "E"]
    prog = (["Am"] * 4 + theme_ch + B_ch + theme_ch + bridge_ch + ["Am"] * 4)
    n_bars = len(prog)  # 56

    def low(c, octv):
        return pitch(roots[c] + str(octv))

    # 낮은 현악 되풀이(3+3+2)
    acc = [112, 72, 76, 104, 72, 78, 100, 74]
    for i, c in enumerate(prog):
        b = s.bar(i)
        if i < 2:
            continue
        breakdown = 20 <= i <= 27
        for k in range(8):
            v = acc[k] - (24 if breakdown else 0)
            s.note(CE, b + k * 0.5, 0.42, low(c, 3), vel=v, jitter=0.006, legato=0.85)
            if k in (0, 3, 6):
                s.note(BA, b + k * 0.5, 0.9 if k < 6 else 0.45, low(c, 2), vel=v, jitter=0.006, legato=0.9)

    # 북: 큰 태고 무늬(16분음표 자리)
    taiko_low = {0: 122, 3: 92, 6: 104, 10: 98, 12: 112}
    taiko_hi = {8: 92, 14: 84, 15: 70}
    tom_low = {2: 80, 11: 84}
    tom_mid = {5: 76, 13: 82, 15: 70}
    for i, c in enumerate(prog):
        b = s.bar(i)
        breakdown = 20 <= i <= 27
        bridge = 44 <= i <= 51
        intro_lvl = i if i < 4 else 4
        if breakdown:
            # 쉼: 나무토막 8분음표와 작은 북
            for k in range(8):
                s.note(DR, b + k * 0.5, 0.2, K_WOOD_HI if k % 2 else K_WOOD_LO, vel=70 + (12 if k % 4 == 0 else 0), jitter=0.004)
            s.note(TK, b, 1, "C2", vel=96, jitter=0.0)
            if i % 2 == 1:
                s.note(TK, b + 2.5, 1, "G2", vel=80, jitter=0.0)
            continue
        for pos, v in taiko_low.items():
            if intro_lvl == 0 and pos not in (0, 6):
                continue
            if bridge and pos in (3, 10):
                continue
            s.note(TK, b + pos * 0.25, 0.5, "C2", vel=v, jitter=0.004)
        if intro_lvl >= 1:
            for pos, v in taiko_hi.items():
                s.note(TK, b + pos * 0.25, 0.4, "G2", vel=v, jitter=0.004)
        if intro_lvl >= 2:
            for pos, v in tom_low.items():
                s.note(DR, b + pos * 0.25, 0.3, K_LOW_TOM, vel=v, jitter=0.004)
            for pos, v in tom_mid.items():
                s.note(DR, b + pos * 0.25, 0.3, K_MID_TOM, vel=v, jitter=0.004)
        s.note(BD, b, 1.5, "C2", vel=112 if i % 4 == 0 else 96, jitter=0.0)
        s.note(BD, b + 2, 1.0, "C2", vel=82, jitter=0.0)
    # 심벌즈
    for bar_ in (4, 12, 28, 36, 52):
        s.note(DR, s.bar(bar_), 2, K_CHINA, vel=110, jitter=0.0)
    for bar_ in (8, 16, 32, 40, 44):
        s.note(DR, s.bar(bar_), 2, K_CRASH, vel=100, jitter=0.0)
    # 팀파니 굴림(들어가기 전)
    def timp_roll(bar_, note="A2", beats=4, v0=50, v1=118):
        b = s.bar(bar_)
        n = int(beats / 0.125)
        for k in range(n):
            s.note(TI, b + k * 0.125, 0.15, note, vel=int(v0 + (v1 - v0) * k / n), jitter=0.002)
    timp_roll(3)
    timp_roll(27, beats=4, v0=40)
    timp_roll(43, "E2", 4, 60, 120)
    timp_roll(51, "E2", 4, 60, 124)
    # 거꾸로 심벌즈 대신: 크게 부푸는 심벌 떨림
    for bar_ in (3, 27, 51):
        b = s.bar(bar_) + 2.0
        for k in range(16):
            s.note(DR, b + k * 0.125, 0.12, K_SPLASH if k < 12 else K_CRASH, vel=30 + k * 5, jitter=0.002)

    # 호른: A에서는 긴 화음, A'에서는 받는 선율
    for idx, c in enumerate(theme_ch):
        b = s.bar(4 + idx)
        s.chord(HO, b, 4, [n for n in chords[c][:2]], vel=72, jitter=0.02, legato=1.0)
        s.swell(HO, b, b + 2, 55, 85, steps=4)
        s.swell(HO, b + 2, b + 4, 85, 62, steps=4)
    counter = ("E4:4 | E4:2 G4:2 | D4:4 | C4:2 E4:2 | F4:4 | E4:4 | D4:2 B3:2 | E4:4 | "
               "E4:4 | G4:2 E4:2 | D4:4 | C4:4 | E4:2 G4:2 | D4:4 | C4:2 D4:2 | E4:4")
    s.line(HO, s.bar(28), counter, vel=96, legato=1.0)
    phrase_swells(s, HO, s.bar(28), counter, lo=80, hi=120)
    # 트롬본: 마디 첫 박을 힘차게(A')
    for idx, c in enumerate(theme_ch):
        b = s.bar(28 + idx)
        s.note(TB, b, 1.2, low(c, 2) + 12, vel=104, jitter=0.01)
        s.note(TB, b + 1.5, 0.5, low(c, 2) + 12, vel=86, jitter=0.01, legato=0.6)
    # 합창: A' 전체
    pad(s, CH, 28, [chords[c] for c in theme_ch], vel=74, lo=60, hi=104)
    # 바이올린: A는 떨기 화음 작게, A'는 16분음표로 몰아침
    for idx, c in enumerate(theme_ch):
        b = s.bar(4 + idx)
        s.chord(VT, b, 4, [pitch(n) + 12 for n in chords[c][1:]], vel=70, jitter=0.02, legato=1.0)
        s.swell(VT, b, b + 4, 60, 84, steps=4)
    for idx, c in enumerate(theme_ch):
        b = s.bar(28 + idx)
        tones = [pitch(n) + 12 for n in chords[c]]
        for k in range(16):
            s.note(VF, b + k * 0.25, 0.25, tones[(k // 2) % 3] if k % 2 == 0 else tones[2] + 12 - 12 * (k % 4 == 1),
                   vel=96 + (16 if k % 4 == 0 else 0), jitter=0.004, legato=0.95)

    theme = ("A4:1 E5:1 D5:.5 C5:.5 D5:1 | /E5:2 G5:1 E5:1 | D5:1 C5:.5 A4:.5 C5:1 D5:1 | A4:3 G4:.5 A4:.5 | "
             "C5:1 D5:1 E5:1 G5:1 | //A5:2 G5:1 E5:1 | D5:1 E5:.5 D5:.5 C5:1 D5:1 | /E5:4 | "
             "A5:1.5 G5:.5 E5:1 D5:1 | E5:2 D5:1 C5:1 | D5:1 C5:.5 A4:.5 G4:1 A4:1 | C5:2 /D5:2 | "
             "E5:1 G5:1 A5:1 G5:.5 E5:.5 | D5:2 E5:1 G5:1 | A5:1 G5:.5 E5:.5 D5:1 C5:.5 D5:.5 | A4:4")
    # A: 얼후 느낌, 뒤 절반부터 디즈 느낌 플루트가 옥타브 위
    s.line(FI, s.bar(4), theme, vel=98)
    phrase_swells(s, FI, s.bar(4), theme, lo=82, hi=124, vib=50)
    half2 = theme.split("|")[8:]
    s.line(FL, s.bar(12), "|".join(half2), vel=80, transpose=12)
    phrase_swells(s, FL, s.bar(12), "|".join(half2), lo=60, hi=96)
    # A': 둘 다 크게
    s.line(FI, s.bar(28), theme, vel=108)
    phrase_swells(s, FI, s.bar(28), theme, lo=96, hi=127, vib=55)
    s.line(FL, s.bar(28), theme, vel=96, transpose=12)
    phrase_swells(s, FL, s.bar(28), theme, lo=80, hi=118)

    # B(쉼): 고쟁 16분음표 무늬 + 퉁소 부름
    figure = ["A4", "C5", "E5", "A5", "G5", "E5", "D5", "C5"]
    for i in range(20, 28):
        b = s.bar(i)
        for k in range(16):
            s.note(KO, b + k * 0.25, 0.3, figure[k % 8], vel=62 + (14 if k % 4 == 0 else 0), jitter=0.006, legato=1.0)
    call = "E5:2 D5:1 C5:.5 D5:.5 | A4:4 | G4:1 A4:1 C5:1 D5:1 | /E5:4 | G5:2 E5:1 D5:1 | C5:2 D5:2 | //E5:4 | r:4"
    s.line(SH, s.bar(20), call, vel=96)
    phrase_swells(s, SH, s.bar(20), call, lo=70, hi=120, vib=45)
    pad(s, HO, 24, [chords[c][:2] for c in B_ch[4:]], vel=60, lo=40, hi=100)

    # 다리(44-51): 떨리는 현악, 샤미센(비파 느낌) 떨기, 높은 얼후
    for idx, c in enumerate(bridge_ch):
        b = s.bar(44 + idx)
        s.chord(VT, b, 4, [pitch(n) + 12 for n in chords[c]], vel=70, jitter=0.02, legato=1.0)
        s.swell(VT, b, b + 4, 60, 100, steps=6)
        tone = pitch(chords[c][2]) + 12
        for k in range(16):
            s.note(SM, b + k * 0.25, 0.25, tone if k % 2 == 0 else tone - (3 if c in ("Am", "Em") else 2),
                   vel=70 + (16 if k % 4 == 0 else 0), jitter=0.004, legato=0.9)
        for pos in (1.5, 3.5):
            s.chord(TB, b + pos, 0.4, [low(c, 2) + 12, low(c, 2) + 19], vel=100, jitter=0.004, legato=0.7)
    wail = "//E6:4 | D6:2 C6:2 | B5:4 | //E5:4 | F5:4 | G5:4 | //G#5:4 | E5:4"
    s.line(FI, s.bar(44), wail, vel=104)
    phrase_swells(s, FI, s.bar(44), wail, lo=80, hi=127, vib=60)
    return s, n_bars


# ------------------------------------------------------------------ 개선(이김)
def victory_theme():
    """개선 — 이김. D 궁조(宮調, D E F# A B), 100박, 12마디 ≈ 29초(끝에 울림)."""
    s = Score(100, seed=5)
    HO, TR, FI, FL, VL, CE, BA, CH, TK, BD, TI, BE = 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 11, 12
    setup(s, HO, HORNS, vol=104, pan=56, rev=80, expr=100)
    setup(s, TR, TRUMPET, vol=92, pan=74, rev=75, expr=100)
    setup(s, FI, FIDDLE, vol=104, pan=80, rev=80, expr=100)
    setup(s, FL, FLUTE, vol=96, pan=88, rev=80, expr=90)
    setup(s, VL, VLN_SLOW, vol=86, pan=46, rev=90, expr=80)
    setup(s, CE, CEL_SLOW, vol=90, pan=70, rev=85, expr=80)
    setup(s, BA, BAS_SLOW, vol=90, pan=64, rev=80, expr=80)
    setup(s, CH, CHOIR, vol=94, pan=64, rev=100, expr=80)
    setup(s, TK, TAIKO, vol=118, pan=62, rev=60)
    s.setup(DR, 0, None, vol=100, pan=64, rev=60)
    setup(s, BD, CONCERT_BD, vol=114, pan=64, rev=70)
    setup(s, TI, TIMPANI, vol=100, pan=60, rev=70)
    setup(s, BE, TUBULAR, vol=84, pan=40, rev=110)
    C = {"D": ["D3", "A3", "D4", "F#4", "A4"], "G": ["G2", "D3", "G3", "B3", "D4"], "A": ["A2", "E3", "A3", "C#4", "E4"],
         "Bm": ["B2", "F#3", "B3", "D4", "F#4"], "Em": ["E3", "B3", "E4", "G4"]}
    prog = ["D", "D", "G", "A", "A", "Bm", "G", "A", "D", "G", "A", "D"]
    for i, c in enumerate(prog):
        b = s.bar(i)
        notes = C[c]
        s.note(BA, b, 4, pitch(notes[0]) - 12, vel=86, jitter=0.01, legato=1.0)
        s.chord(CE, b, 4, notes[:2], vel=80, jitter=0.015, legato=1.0)
        s.chord(VL, b, 4, [pitch(n) + 12 for n in notes[2:]], vel=74, jitter=0.015, legato=1.0)
        if i >= 5:
            s.chord(CH, b, 4, notes[2:], vel=78, jitter=0.02, legato=1.0)
        for ch in (BA, CE, VL, CH):
            s.swell(ch, b, b + 2, 70, 108, steps=5)
            s.swell(ch, b + 2, b + 4, 108, 86, steps=5)
        # 북: 마디마다 둥, 둥둥
        s.note(BD, b, 1.5, "C2", vel=118 if i % 4 == 0 else 96, jitter=0.0)
        for pos, v in ((0, 118), (1.5, 92), (2.0, 104), (3.0, 96), (3.5, 86)):
            s.note(TK, b + pos, 0.5, "C2" if pos in (0, 2.0) else "G2", vel=v, jitter=0.004)
    s.note(DR, 0, 3, K_CHINA, vel=118, jitter=0.0)
    s.note(DR, s.bar(5), 3, K_CRASH, vel=104, jitter=0.0)
    s.note(DR, s.bar(8), 3, K_CHINA, vel=112, jitter=0.0)
    for k in range(32):  # 처음 팀파니 굴림
        s.note(TI, k * 0.125, 0.15, "D2", vel=60 + k * 2, jitter=0.002)
    fanfare = "D5:1 F#5:.5 A5:.5 B5:1 A5:1 | F#5:2 E5:1 D5:1 | E5:1 F#5:1 A5:1.5 F#5:.5 | E5:4"
    s.line(HO, s.bar(1), fanfare, vel=104, transpose=-12)
    phrase_swells(s, HO, s.bar(1), fanfare, lo=90, hi=127)
    s.line(TR, s.bar(1), fanfare, vel=96)
    phrase_swells(s, TR, s.bar(1), fanfare, lo=80, hi=120)
    song = "A5:1.5 B5:.5 A5:1 F#5:1 | E5:1 D5:1 E5:2 | F#5:1 A5:1 B5:1 D6:1 | //A5:4"
    s.line(FI, s.bar(5), song, vel=104)
    phrase_swells(s, FI, s.bar(5), song, lo=90, hi=127, vib=55)
    s.line(FL, s.bar(5), song, vel=88)
    phrase_swells(s, FL, s.bar(5), song, lo=80, hi=118)
    s.line(HO, s.bar(5), "D4:4 | B3:4 | D4:4 | E4:4", vel=92, legato=1.0)
    ending = "D5:1 E5:1 F#5:1 A5:1 | B5:2 A5:2 | E5:2 F#5:1 E5:1 | D5:4"
    s.line(FI, s.bar(8), ending, vel=110)
    phrase_swells(s, FI, s.bar(8), ending, lo=96, hi=127, vib=55)
    s.line(TR, s.bar(8), ending, vel=100)
    s.line(HO, s.bar(8), ending, vel=100, transpose=-12)
    # 마지막 큰 울림 + 종
    end = s.bar(12)
    s.chord(HO, end, 6, ["D3", "A3", "D4"], vel=110, jitter=0.0, legato=1.0)
    s.chord(CH, end, 6, ["D4", "F#4", "A4"], vel=96, jitter=0.0, legato=1.0)
    s.chord(VL, end, 6, ["D5", "A5"], vel=96, jitter=0.0, legato=1.0)
    s.note(BA, end, 6, "D1", vel=100, jitter=0.0)
    s.note(BD, end, 3, "C2", vel=127, jitter=0.0)
    s.note(TK, end, 3, "C2", vel=127, jitter=0.0)
    s.note(DR, end, 4, K_CHINA, vel=124, jitter=0.0)
    s.note(BE, end, 8, "D4", vel=96, jitter=0.0)
    return s, 13.5


# ------------------------------------------------------------------ 초의 노래(해하의 밤)
def chu_song(part):
    """사면초가 — A 우조(羽調, A C D E G), 52박, 8마디. 사내들이 먼 데서 낮게 부르는 고향 노래.
    세 진영이 두 마디씩 메기고, 다른 두 진영은 낮은 소리로 받친다. 마지막 두 마디는 함께 부른다.
    part: "w" 서쪽(북과 낮은 소리) · "e" 동쪽 · "n" 북쪽(퉁소가 따른다)"""
    s = Score(52, seed={"w": 11, "e": 12, "n": 13}[part])
    lead = {"w": ("A3:1.5 C4:.5 D4:1 E4:1 | D4:1 C4:.5 A3:.5 G3:2", 0),
            "e": ("A3:1 C4:1 E4:1.5 D4:.5 | C4:1 D4:.5 C4:.5 A3:2", 2),
            "n": ("//E4:1.5 G4:.5 E4:1 D4:1 | C4:1 D4:1 E4:2", 4)}[part]
    pans = {"w": (20, 44), "e": (84, 108), "n": (52, 76)}[part]
    # 여럿이 부르는 소리: 조금씩 어긋나고 자리가 다른 두 무리
    for ch, pan in ((0, pans[0]), (1, pans[1])):
        setup(s, ch, CHOIR, vol=104, pan=pan, rev=118, expr=80)
    setup(s, 2, CHOIR, vol=88, pan=sum(pans) // 2, rev=120, expr=60)
    end = "D4:1 C4:1 A3:1 G3:1 | A3:4"
    for ch, tr, late in ((0, 0, 0.0), (1, -12, 0.045)):
        for text, bar in (lead, (end, 6)):
            b = s.bar(bar) + late
            s.line(ch, b, text, vel=96, transpose=tr, legato=1.02, jitter=0.03, slide_beats=0.25)
            phrase_swells(s, ch, b, text, lo=74, hi=116, vib=26)
    # 받치는 낮은 소리: 메기지 않는 마디마다
    low = {"w": ("A2", "G2"), "e": ("E3", "D3"), "n": ("A2", "E3")}[part]
    for bar in range(6):
        if bar in (lead[1], lead[1] + 1):
            continue
        s.note(2, s.bar(bar), 4, low[bar % 2], vel=74, jitter=0.03, legato=0.96)
        s.swell(2, s.bar(bar), s.bar(bar) + 2, 44, 78, steps=8)
        s.swell(2, s.bar(bar) + 2, s.bar(bar) + 3.9, 78, 40, steps=8)
    if part == "w":
        setup(s, 3, CONCERT_BD, vol=88, pan=40, rev=118)
        for bar in range(8):
            s.note(3, s.bar(bar), 2, "C2", vel=66 if bar % 2 == 0 else 50, jitter=0.01)
    elif part == "n":
        setup(s, 3, SHAKU, vol=78, pan=66, rev=122, expr=70)
        for text, bar in (("r:2 E5:1 D5:1 | C5:1.5 A4:.5 G4:2", 0), ("A4:1 C5:1 D5:1 E5:1 | //E5:4", 2), ("r:1 //A5:2 G5:1 | E5:1 D5:1 C5:2", 5)):
            s.line(3, s.bar(bar), text, vel=74, legato=1.0, jitter=0.02, slide_beats=0.3)
            phrase_swells(s, 3, s.bar(bar), text, lo=52, hi=92, vib=48)
    return s, 8


# ------------------------------------------------------------------ 대치(형양의 지도)
def xingyang_theme():
    """대치 — 형양의 지도 화면. E 우조(羽調, E G A B D), 69박, 36마디 ≈ 2분 5초, 처음으로 돌아가 이어짐.
    두 해를 마주 보고 버티는 군사들: 먼 북이 심장처럼 뛰고, 선율은 한 음에서 물러나지 않다가 가운데에서 강바람처럼 트인다."""
    s = Score(69, seed=23)
    KO, SH, FI, VL, VA, CE, BA, FL, HO, BE, BD, TK, CF = 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 11, 12, 13
    setup(s, KO, KOTO, vol=98, pan=44, rev=74)
    setup(s, SH, SHAKU, vol=102, pan=78, rev=88, expr=80)
    setup(s, FI, FIDDLE, vol=104, pan=58, rev=80, expr=80)
    setup(s, VL, VLN_SLOW, vol=70, pan=46, rev=95, expr=60)
    setup(s, VA, VLA_SLOW, vol=72, pan=80, rev=95, expr=60)
    setup(s, CE, CEL_SLOW, vol=82, pan=70, rev=90, expr=60)
    setup(s, BA, BAS_SLOW, vol=84, pan=64, rev=85, expr=60)
    setup(s, FL, FLUTE, vol=84, pan=88, rev=82, expr=70)
    setup(s, HO, HORNS, vol=78, pan=54, rev=90, expr=60)
    setup(s, BE, TUBULAR, vol=84, pan=34, rev=112)
    setup(s, BD, CONCERT_BD, vol=96, pan=64, rev=88)
    setup(s, TK, TAIKO, vol=84, pan=66, rev=80)
    setup(s, CF, CEL_FAST, vol=78, pan=60, rev=60, expr=90)

    V = {
        "Em": ("E2", ["E3", "B3"], ["G4"], ["B4", "E5"]),
        "C": ("C2", ["C3", "G3"], ["E4"], ["G4", "C5"]),
        "D": ("D2", ["D3", "A3"], ["F#4"], ["A4", "D5"]),
        "G": ("G1", ["G2", "D3"], ["B3"], ["D4", "G4"]),
        "Am": ("A1", ["A2", "E3"], ["C4"], ["E4", "A4"]),
        "Bs": ("B1", ["B2", "F#3"], ["E4"], ["F#4", "B4"]),          # 머뭇거리는 화음(B sus)
    }
    A_ch = ["Em", "C", "D", "Em", "C", "G", "Am", "Em"]
    B_ch = ["G", "D", "C", "Em", "Am", "G", "C", "Bs"]
    prog = ["Em"] * 4 + A_ch + A_ch + B_ch + A_ch[:]          # 0-3 · 4-11 A · 12-19 A' · 20-27 B · 28-35 A''
    fig = {
        "Em": ["B3", "E4", "G4", "B4", "A4", "G4", "E4"],
        "C": ["G3", "C4", "E4", "G4", "E4", "D4", "C4"],
        "D": ["A3", "D4", "E4", "A4", "B4", "A4", "E4"],
        "G": ["D4", "G4", "A4", "B4", "A4", "G4", "D4"],
        "Am": ["A3", "C4", "E4", "A4", "G4", "E4", "D4"],
        "Bs": ["B3", "E4", "F#4", "B4", "A4", "F#4", "E4"],
    }
    # 거문고처럼 낮게 뜯는 줄: 들어가기와 A에서는 성기게, B부터 물결처럼
    low_line = "E3:1.5 /B3:.5 A3:1 B3:1 | /E3:3 D3:1 | E3:1.5 G3:.5 A3:1 //B3:1 | E3:4"
    s.line(KO, s.bar(0), low_line, vel=78, legato=1.5, slide_beats=0.3)
    for i in range(4, 20):
        b = s.bar(i); c = prog[i]
        s.note(KO, b, 3.0, pitch(V[c][0]) + 12, vel=72, jitter=0.01, legato=1.2)
        for pos, k in ((1.0, 1), (1.5, 3), (3.0, 2)) if i < 12 else ((0.5, 0), (1.0, 1), (1.5, 2), (2.0, 3), (3.0, 4), (3.5, 5)):
            s.note(KO, b + pos, 1.4, fig[c][k], vel=56 + (8 if pos in (1.0, 3.0) else 0), jitter=0.015, legato=1.0)
    for i in range(20, 36):
        b = s.bar(i); c = prog[i]
        s.note(KO, b, 2.0, pitch(V[c][0]) + 12, vel=76, jitter=0.01)
        for k, n in enumerate(fig[c]):
            s.note(KO, b + 0.5 + k * 0.5, 0.9, n, vel=(58 if i < 34 else 48) + (8 if k in (2, 5) else 0), jitter=0.015, legato=1.0)
        if i in (23, 27):
            for k, n in enumerate(["E4", "G4", "A4", "B4", "D5", "E5", "G5"]):
                s.note(KO, b + 3.0 + k * 0.125, 0.5, n, vel=50 + k * 4, jitter=0.004, legato=1.0)
    # 현악
    for i, c in enumerate(prog):
        lowp, cel, vla, vln = V[c]
        b = s.bar(i)
        if i < 4: lo, hi = 34, 62
        elif i < 12: lo, hi = 44, 74
        elif i < 20: lo, hi = 52, 88
        elif i < 28: lo, hi = 56, 94
        elif i < 34: lo, hi = 66, 106
        else: lo, hi = 40, 70
        s.note(BA, b, 4, lowp, vel=72, jitter=0.02, legato=1.0)
        s.chord(CE, b, 4, cel, vel=66, jitter=0.02, legato=1.0)
        if i >= 4: s.chord(VA, b, 4, vla, vel=62, jitter=0.02, legato=1.0)
        if i >= 8: s.chord(VL, b, 4, vln, vel=60, jitter=0.02, legato=1.0)
        for ch in (BA, CE, VA, VL):
            s.swell(ch, b, b + 2, lo, hi, steps=6)
            s.swell(ch, b + 2, b + 4, hi, lo + 8, steps=6)
    # 짧게 긁는 낮은 첼로(3+3+2): 물러나지 않는 발걸음
    for i in list(range(12, 20)) + list(range(28, 34)):
        b = s.bar(i); n = pitch(V[prog[i]][0]) + 12
        for k in range(8):
            v = (74, 48, 50, 70, 48, 52, 68, 50)[k] + (12 if i >= 28 else 0)
            s.note(CF, b + k * 0.5, 0.4, n, vel=v, jitter=0.006, legato=0.8)

    A = ("E5:1.5 E5:.5 D5:1 E5:1 | B4:3 A4:.5 B4:.5 | D5:1.5 D5:.5 B4:1 A4:1 | //B4:4 | "
         "E5:1.5 E5:.5 G5:1 E5:1 | D5:2 B4:1 A4:1 | G4:1 A4:1 C5:1 A4:1 | E4:4")
    B = ("D5:1 G5:1.5 E5:.5 D5:1 | A4:2 D5:2 | E5:1 G5:1 A5:1.5 G5:.5 | /B5:3 A5:1 | "
         "C6:1 A5:1 G5:1 E5:1 | D5:2 E5:1 G5:1 | A5:1 G5:.5 E5:.5 D5:1 E5:1 | //F#5:4")
    s.line(FI, s.bar(4), A, vel=90, transpose=-12)
    phrase_swells(s, FI, s.bar(4), A, lo=60, hi=108, vib=48)
    s.line(SH, s.bar(12), A, vel=92)
    phrase_swells(s, SH, s.bar(12), A, lo=62, hi=114, vib=42)
    under = "B4:4 | G4:4 | A4:4 | G4:4 | G4:4 | B4:4 | A4:4 | G4:4"
    s.line(FI, s.bar(12), under, vel=74, transpose=-12)
    phrase_swells(s, FI, s.bar(12), under, lo=44, hi=80, vib=40)
    # B: 물길이 트인다(황하를 내려오는 관중의 곡식 배)
    s.line(FL, s.bar(20), B, vel=88)
    phrase_swells(s, FL, s.bar(20), B, lo=60, hi=108, vib=30)
    s.line(FI, s.bar(20), B, vel=82, transpose=-12)
    phrase_swells(s, FI, s.bar(20), B, lo=54, hi=98, vib=50)
    pad(s, HO, 20, [V[c][1] for c in B_ch], vel=66, lo=44, hi=88)
    # A'': 모두 함께
    s.line(SH, s.bar(28), A, vel=98)
    phrase_swells(s, SH, s.bar(28), A, lo=74, hi=122, vib=45)
    s.line(FI, s.bar(28), A, vel=92, transpose=-12)
    phrase_swells(s, FI, s.bar(28), A, lo=66, hi=112, vib=48)
    pad(s, HO, 28, [V[c][1] for c in A_ch], vel=70, lo=50, hi=96)
    # 북: 먼 심장 소리 → A''에서는 행군
    for i in range(36):
        b = s.bar(i)
        if i < 28 or i >= 34:
            s.note(BD, b, 2, "C2", vel=66 if i % 2 == 0 else 58, jitter=0.0)
            s.note(BD, b + 0.75, 1, "C2", vel=44, jitter=0.0)
            if i % 4 == 3 and i < 34:
                s.note(BD, b + 3.0, 0.5, "C2", vel=50, jitter=0.0); s.note(BD, b + 3.5, 0.5, "C2", vel=60, jitter=0.0)
        else:
            s.note(BD, b, 2, "C2", vel=84, jitter=0.0)
            for pos, v in ((0, 92), (1.5, 66), (2.0, 80), (3.0, 72), (3.5, 60)):
                s.note(TK, b + pos, 0.5, "C2" if pos in (0, 2.0) else "G2", vel=v, jitter=0.006)
    for bar_, n, v in ((0, "E4", 70), (12, "B3", 52), (20, "E4", 60), (28, "E4", 74)):
        s.note(BE, s.bar(bar_), 6, n, vel=v, jitter=0.0)
    return s, 36


# ------------------------------------------------------------------ 해하(마지막 결전)
def hanxia_theme():
    """해하 — 한신과 항우의 마지막 싸움. A 우조(A C D E G), 126박, 64마디 ≈ 2분 2초. 4마디 들어가기 뒤 4~63마디가 되풀이됨.
    가운데(20~35마디)에서는 북이 잦아들고 「초의 노래」(chu_song)를 두 배로 느리게 합창한다. 뒤의 합주(36~51)에서 그 가락이 저음으로 돌아온다."""
    s = Score(126, seed=41)
    FI, FL, HO, VF, CE, BA, TR, TB, TK, BD, TI, CH, VT, SH, CL = 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15
    setup(s, FI, FIDDLE, vol=118, pan=74, rev=64, expr=90)
    setup(s, FL, FLUTE, vol=92, pan=86, rev=64, expr=80)
    setup(s, HO, HORNS, vol=106, pan=54, rev=74, expr=90)
    setup(s, VF, VLN_FAST, vol=98, pan=46, rev=60, expr=112)
    setup(s, CE, CEL_FAST, vol=104, pan=70, rev=50, expr=104)
    setup(s, BA, BAS_FAST, vol=100, pan=64, rev=45, expr=104)
    setup(s, TR, TRUMPET, vol=84, pan=78, rev=70, expr=90)
    setup(s, TB, TROMBONE, vol=96, pan=72, rev=62, expr=94)
    setup(s, TK, TAIKO, vol=108, pan=62, rev=55)
    s.setup(DR, 0, None, vol=100, pan=64, rev=48)
    setup(s, BD, CONCERT_BD, vol=116, pan=64, rev=60)
    setup(s, TI, TIMPANI, vol=100, pan=58, rev=62)
    setup(s, CH, CHOIR, vol=110, pan=60, rev=100, expr=80)
    setup(s, VT, VLN_TREM, vol=88, pan=40, rev=74, expr=66)
    setup(s, SH, SHAKU, vol=100, pan=82, rev=88, expr=80)
    setup(s, CL, CHOIR, vol=96, pan=74, rev=104, expr=70)

    roots = {"Am": "A", "C": "C", "G": "G", "F": "F", "Em": "E", "Dm": "D", "E": "E"}
    chords = {"Am": ["A3", "C4", "E4"], "C": ["G3", "C4", "E4"], "G": ["G3", "B3", "D4"], "F": ["F3", "A3", "C4"],
              "Em": ["G3", "B3", "E4"], "Dm": ["F3", "A3", "D4"], "E": ["G#3", "B3", "E4"]}
    A_ch = ["Am", "G", "C", "Am", "G", "F", "C", "G", "F", "Am", "G", "Am", "C", "G", "Em", "Am"]
    S_ch = ["Am", "Am", "F", "C", "Am", "C", "F", "Am", "C", "G", "F", "Em", "Dm", "G", "Am", "Am"]
    R_ch = ["F", "G", "Am", "Am", "F", "G", "Em", "Em", "Dm", "F", "E", "E"]
    prog = ["Am"] * 4 + A_ch + S_ch + A_ch + R_ch          # 0-3 · 4-19 · 20-35 · 36-51 · 52-63
    n_bars = len(prog)

    def low(c, octv):
        return pitch(roots[c] + str(octv))

    # 낮은 현악: 말발굽(긴-짧짧)
    gal = ((0.0, 118), (0.5, 78), (0.75, 84), (1.0, 104), (1.5, 76), (1.75, 82), (2.0, 114), (2.5, 78), (2.75, 84), (3.0, 104), (3.5, 82), (3.75, 90))
    for i, c in enumerate(prog):
        b = s.bar(i)
        if 20 <= i <= 35:
            s.note(BA, b, 4, low(c, 2), vel=78, jitter=0.02, legato=1.0)
            if i >= 28:
                for k in range(8):
                    s.note(CE, b + k * 0.5, 0.4, low(c, 3), vel=58 + (i - 28) * 4 + (12 if k in (0, 3, 6) else 0), jitter=0.006, legato=0.85)
            continue
        if i < 1:
            continue
        for pos, v in gal:
            s.note(CE, b + pos, 0.24, low(c, 3), vel=v, jitter=0.005, legato=0.9)
        for pos, v in ((0.0, 112), (1.0, 92), (2.0, 108), (3.0, 96)):
            s.note(BA, b + pos, 0.8, low(c, 2), vel=v, jitter=0.006, legato=0.9)

    # 북
    for i in range(n_bars):
        b = s.bar(i)
        if 20 <= i <= 35:          # 노래: 심장 소리만 남고, 뒤로 갈수록 다시 모인다
            s.note(BD, b, 2, "C2", vel=92, jitter=0.0)
            s.note(BD, b + 1.0, 1, "C2", vel=62, jitter=0.0)
            if i >= 28:
                for pos, v in ((2.0, 70), (3.0, 64), (3.5, 74)):
                    s.note(TK, b + pos, 0.5, "C2" if pos == 2.0 else "G2", vel=v + (i - 28) * 4, jitter=0.004)
            continue
        lvl = i if i < 4 else 4
        for pos, v in ((0.0, 124), (0.75, 88), (1.5, 104), (2.0, 118), (2.75, 90), (3.0, 108), (3.5, 96)):
            if lvl == 0 and pos not in (0.0, 1.5):
                continue
            s.note(TK, b + pos, 0.5, "C2" if pos in (0.0, 1.5, 2.0, 3.0) else "G2", vel=v, jitter=0.004)
        if lvl >= 2:
            for pos, n, v in ((0.5, K_LOW_TOM, 78), (1.0, K_MID_TOM, 86), (1.75, K_LOW_TOM, 72), (2.5, K_MID_TOM, 80), (3.25, K_LOW_TOM, 74), (3.75, K_MID_TOM, 88)):
                s.note(DR, b + pos, 0.3, n, vel=v, jitter=0.004)
        s.note(BD, b, 1.5, "C2", vel=120 if i % 4 == 0 else 102, jitter=0.0)
        s.note(BD, b + 2, 1.0, "C2", vel=92, jitter=0.0)
    for bar_ in (4, 12, 20, 36, 44, 52):
        s.note(DR, s.bar(bar_), 3, K_CHINA, vel=112, jitter=0.0)
    for bar_ in (8, 16, 40, 48, 56, 60):
        s.note(DR, s.bar(bar_), 2, K_CRASH, vel=100, jitter=0.0)

    def timp_roll(bar_, note="A2", beats=4, v0=50, v1=118):
        b = s.bar(bar_)
        n = int(beats / 0.125)
        for k in range(n):
            s.note(TI, b + k * 0.125, 0.15, note, vel=int(v0 + (v1 - v0) * k / n), jitter=0.002)
    timp_roll(3); timp_roll(34, "E2", 8, 40, 122); timp_roll(51, "A2", 4, 60, 110); timp_roll(62, "E2", 8, 60, 124)
    for bar_ in (3, 35, 63):
        b = s.bar(bar_) + 2.0
        for k in range(16):
            s.note(DR, b + k * 0.125, 0.12, K_SPLASH if k < 12 else K_CRASH, vel=30 + k * 5, jitter=0.002)
    # 부름: 호른의 다섯째 음
    s.line(HO, s.bar(0), "A3:3 E4:1 | //E4:4 | A3:2 E4:1 G4:1 | //A4:4", vel=104)
    phrase_swells(s, HO, s.bar(0), "A3:3 E4:1 | //E4:4 | A3:2 E4:1 G4:1 | //A4:4", lo=70, hi=122)

    theme = ("A4:3 E5:1 | D5:2 C5:1 D5:1 | E5:3 G5:1 | /E5:4 | D5:2 E5:1 G5:1 | //A5:3 G5:1 | E5:2 D5:1 C5:1 | D5:4 | "
             "C5:3 D5:1 | E5:2 C5:2 | D5:2 E5:1 D5:1 | A4:4 | G4:2 A4:1 C5:1 | D5:2 E5:2 | G5:2 E5:1 D5:1 | //A5:4")
    # A: 호른이 부르고 얼후가 위에서 받는다
    s.line(HO, s.bar(4), theme, vel=102, transpose=-12, legato=1.0)
    phrase_swells(s, HO, s.bar(4), theme, lo=84, hi=122)
    s.line(FI, s.bar(4), theme, vel=92)
    phrase_swells(s, FI, s.bar(4), theme, lo=72, hi=116, vib=50)
    for idx, c in enumerate(A_ch):
        b = s.bar(4 + idx)
        s.chord(VT, b, 4, [pitch(n) + 12 for n in chords[c][1:]], vel=72, jitter=0.02, legato=1.0)
        s.swell(VT, b, b + 4, 60, 88, steps=4)
        s.note(TB, b, 1.0, low(c, 2) + 12, vel=96, jitter=0.01, legato=0.8)
        s.note(TB, b + 2.0, 0.6, low(c, 2) + 12, vel=84, jitter=0.01, legato=0.7)

    # 노래: 초의 노래를 두 배로 느리게. 여럿이 부르는 소리(두 무리가 조금 어긋난다)
    song = ("A3:3 C4:1 | D4:2 E4:2 | D4:2 C4:1 A3:1 | G3:4 | A3:2 C4:2 | E4:3 D4:1 | C4:2 D4:1 C4:1 | A3:4 | "
            "//E4:3 G4:1 | E4:2 D4:2 | C4:2 D4:2 | E4:4 | D4:2 C4:2 | A3:2 G3:2 | A3:4 | A3:4")
    for ch, tr, late in ((CH, 0, 0.0), (CL, -12, 0.06)):
        s.line(ch, s.bar(20) + late, song, vel=100, transpose=tr, legato=1.02, jitter=0.03, slide_beats=0.3)
        phrase_swells(s, ch, s.bar(20) + late, song, lo=78, hi=122, vib=24)
    for idx, c in enumerate(S_ch):
        b = s.bar(20 + idx)
        s.chord(VT, b, 4, [pitch(n) + 12 for n in chords[c][1:]], vel=60, jitter=0.02, legato=1.0)
        s.swell(VT, b, b + 2, 40, 70 + idx * 2, steps=5); s.swell(VT, b + 2, b + 4, 70 + idx * 2, 46 + idx * 2, steps=5)
    answer = "r:4 | r:2 E5:1 G5:1 | //A5:3 G5:1 | E5:4 | r:4 | r:2 G5:1 A5:1 | G5:2 E5:1 D5:1 | C5:4"
    s.line(SH, s.bar(20), answer, vel=84, slide_beats=0.3)
    phrase_swells(s, SH, s.bar(20), answer, lo=54, hi=98, vib=48)
    fi2 = "C5:4 | D5:2 E5:2 | A5:4 | G5:4 | F5:4 | G5:4 | //A5:4 | A5:4"
    s.line(FI, s.bar(28), fi2, vel=86)
    phrase_swells(s, FI, s.bar(28), fi2, lo=60, hi=118, vib=55)

    # A': 모두 함께. 저음(트롬본)에는 노래의 앞 네 마디가 거듭 울린다
    s.line(HO, s.bar(36), theme, vel=110, transpose=-12, legato=1.0)
    phrase_swells(s, HO, s.bar(36), theme, lo=96, hi=127)
    s.line(TR, s.bar(36), theme, vel=96, transpose=0)
    phrase_swells(s, TR, s.bar(36), theme, lo=80, hi=118)
    s.line(FI, s.bar(36), theme, vel=106)
    phrase_swells(s, FI, s.bar(36), theme, lo=94, hi=127, vib=55)
    s.line(FL, s.bar(36), theme, vel=94, transpose=12)
    phrase_swells(s, FL, s.bar(36), theme, lo=78, hi=116)
    for idx, c in enumerate(A_ch):
        b = s.bar(36 + idx)
        s.note(TB, b, 1.8, low(c, 2) + 12, vel=108, jitter=0.01, legato=0.95)
        s.note(TB, b + 2.0, 1.8, low(c, 2) + 12 + (7 if idx % 2 == 0 else 0), vel=98, jitter=0.01, legato=0.95)
        tones = [pitch(n) + 12 for n in chords[c]]
        for k in range(16):
            s.note(VF, b + k * 0.25, 0.25, tones[(0, 1, 2, 1)[k % 4]] + (12 if k % 8 == 6 else 0),
                   vel=92 + (18 if k % 4 == 0 else 0), jitter=0.004, legato=0.95)
    pad(s, CH, 36, [chords[c] for c in A_ch], vel=84, lo=70, hi=112)
    pad(s, CL, 36, [[pitch(chords[c][0]) - 12, pitch(chords[c][2]) - 12] for c in A_ch], vel=78, lo=66, hi=104)

    # 다리: 좁혀 오는 포위 — 두 마디씩 높아지며 되풀이 자리로
    climb = ("A4:1 C5:1 F5:2 | B4:1 D5:1 G5:2 | C5:1 E5:1 A5:2 | //A5:4 | A4:1 C5:1 F5:2 | B4:1 D5:1 G5:2 | "
             "E5:1 G5:1 B5:2 | //B5:4 | A5:2 F5:1 D5:1 | C6:2 A5:1 F5:1 | B5:4 | //B5:4")
    s.line(FI, s.bar(52), climb, vel=106)
    phrase_swells(s, FI, s.bar(52), climb, lo=88, hi=127, vib=55)
    s.line(HO, s.bar(52), climb, vel=100, transpose=-12)
    phrase_swells(s, HO, s.bar(52), climb, lo=80, hi=122)
    for idx, c in enumerate(R_ch):
        b = s.bar(52 + idx)
        s.chord(VT, b, 4, [pitch(n) + 12 for n in chords[c]], vel=74, jitter=0.02, legato=1.0)
        s.swell(VT, b, b + 4, 62, 100, steps=6)
        for pos in (0.0, 1.5, 3.0):
            s.chord(TB, b + pos, 0.5, [low(c, 2) + 12, low(c, 2) + 19], vel=104, jitter=0.004, legato=0.7)
    pad(s, CH, 60, [chords[c] for c in R_ch[8:]], vel=80, lo=60, hi=118)
    return s, n_bars


# ------------------------------------------------------------------ 큰 바람(형양의 끝맺음)
def bigwind_theme():
    """큰 바람 — 형양을 이긴 뒤의 그림자극. A 우조(羽調, A C D E G), 58박, 20마디 ≈ 1분 23초, 처음으로 돌아가 이어짐.
    0-5 오강: 낮게 깔린 두 음 위의 퉁소 하나 · 6-9 남궁: 따뜻한 현과 피리 · 10-17 큰 바람의 노래: 해하의 밤에 들리던 「초의 노래」 가락을
    모두 함께 부른다(유방도 초의 패 사람이다) · 18-19 다시 퉁소 하나."""
    s = Score(58, seed=31)
    KO, SH, FI, VL, VA, CE, BA, FL, HO, CH, BD, TK, BE = 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 11, 12, 13
    setup(s, KO, KOTO, vol=92, pan=44, rev=84)
    setup(s, SH, SHAKU, vol=106, pan=74, rev=108, expr=80)
    setup(s, FI, FIDDLE, vol=104, pan=56, rev=90, expr=80)
    setup(s, VL, VLN_SLOW, vol=76, pan=46, rev=100, expr=60)
    setup(s, VA, VLA_SLOW, vol=76, pan=80, rev=100, expr=60)
    setup(s, CE, CEL_SLOW, vol=86, pan=70, rev=95, expr=60)
    setup(s, BA, BAS_SLOW, vol=86, pan=64, rev=90, expr=60)
    setup(s, FL, FLUTE, vol=88, pan=88, rev=90, expr=70)
    setup(s, HO, HORNS, vol=80, pan=54, rev=95, expr=60)
    setup(s, CH, CHOIR, vol=92, pan=64, rev=116, expr=60)
    setup(s, BD, CONCERT_BD, vol=92, pan=64, rev=96)
    setup(s, TK, TAIKO, vol=74, pan=66, rev=90)
    setup(s, BE, TUBULAR, vol=78, pan=36, rev=116)
    V = {
        "Am": ("A1", ["A2", "E3"], ["C4"], ["E4", "A4"]),
        "C": ("C2", ["C3", "G3"], ["E4"], ["G4", "C5"]),
        "F": ("F1", ["F2", "C3"], ["A3"], ["C4", "F4"]),
        "G": ("G1", ["G2", "D3"], ["B3"], ["D4", "G4"]),
        "Dm": ("D2", ["D3", "A3"], ["F4"], ["A4", "D5"]),
        "Em": ("E2", ["E3", "B3"], ["G4"], ["B4", "E5"]),
        "A5": ("A1", ["A2", "E3"], ["A3"], ["E4", "A4"]),            # 셋째 음이 없는 빈 화음
    }
    prog = ["A5"] * 6 + ["C", "Am", "F", "G"] + ["Am", "G", "C", "Am", "F", "C", "Dm", "Em"] + ["A5"] * 2
    # 오강: 낮은 두 음과 퉁소
    solo = ("r:1 /E5:1.5 D5:.5 C5:1 | //A4:4 | r:1 C5:1 D5:1 E5:1 | //G5:2.5 E5:1.5 | A5:1.5 G5:.5 E5:1 D5:1 | //E5:4")
    s.line(SH, s.bar(0), solo, vel=88, legato=1.0, jitter=0.02, slide_beats=0.3)
    phrase_swells(s, SH, s.bar(0), solo, lo=54, hi=106, vib=50)
    for i, c in enumerate(prog):
        lowp, cel, vla, vln = V[c]
        b = s.bar(i)
        if i < 6: lo, hi = 30, 58
        elif i < 10: lo, hi = 50, 86
        elif i < 14: lo, hi = 60, 100
        elif i < 18: lo, hi = 70, 114
        else: lo, hi = 32, 62
        if i >= 1: s.note(BA, b, 4, lowp, vel=70, jitter=0.02, legato=1.0)
        s.chord(CE, b, 4, cel, vel=66, jitter=0.02, legato=1.0)
        if 6 <= i < 18:
            s.chord(VA, b, 4, vla, vel=64, jitter=0.02, legato=1.0)
            s.chord(VL, b, 4, vln, vel=62, jitter=0.02, legato=1.0)
        for ch in (BA, CE, VA, VL):
            s.swell(ch, b, b + 2, lo, hi, steps=6)
            s.swell(ch, b + 2, b + 4, hi, lo + 8, steps=6)
    # 남궁: 피리와 거문고
    warm = "E5:1.5 G5:.5 A5:1 G5:1 | E5:2 D5:1 C5:1 | D5:1 E5:1 G5:1 A5:1 | //G5:3 E5:1"
    s.line(FL, s.bar(6), warm, vel=84)
    phrase_swells(s, FL, s.bar(6), warm, lo=58, hi=104, vib=28)
    fig = {"C": ["C4", "E4", "G4", "C5", "G4", "E4"], "Am": ["A3", "C4", "E4", "A4", "E4", "C4"], "F": ["F3", "A3", "C4", "F4", "C4", "A3"], "G": ["G3", "B3", "D4", "G4", "D4", "B3"],
           "Dm": ["D4", "F4", "A4", "D5", "A4", "F4"], "Em": ["E4", "G4", "B4", "E5", "B4", "G4"]}
    for i in range(6, 18):
        b = s.bar(i)
        s.note(KO, b, 3.0, pitch(V[prog[i]][0]) + 12, vel=72, jitter=0.01, legato=1.2)
        for k, n in enumerate(fig[prog[i]]):
            s.note(KO, b + 0.5 + k * 0.5, 1.0, n, vel=52 + (8 if k in (1, 3) else 0), jitter=0.015, legato=1.0)
    # 큰 바람의 노래: 「초의 노래」의 여덟 마디를 그대로, 끝만 열어 둔다
    song = ("A4:1.5 C5:.5 D5:1 E5:1 | D5:1 C5:.5 A4:.5 G4:2 | A4:1 C5:1 E5:1.5 D5:.5 | C5:1 D5:.5 C5:.5 A4:2 | "
            "//E5:1.5 G5:.5 E5:1 D5:1 | C5:1 D5:1 E5:2 | D5:1 C5:1 A4:1 G4:1 | B4:2 E5:2")
    s.line(FI, s.bar(10), song, vel=96)
    phrase_swells(s, FI, s.bar(10), song, lo=66, hi=118, vib=54)
    s.line(SH, s.bar(10), song, vel=88)
    phrase_swells(s, SH, s.bar(10), song, lo=58, hi=108, vib=44)
    s.line(CH, s.bar(10), song, vel=84, transpose=-12, legato=1.02, jitter=0.03, slide_beats=0.2)
    phrase_swells(s, CH, s.bar(10), song, lo=62, hi=108)
    pad(s, HO, 14, [V[c][1] for c in prog[14:18]], vel=68, lo=50, hi=100)
    for i in range(10, 18):
        b = s.bar(i)
        s.note(BD, b, 2, "C2", vel=90 if i % 2 == 0 else 74, jitter=0.0)
        if i >= 12:
            s.note(TK, b + 2.0, 0.6, "C2", vel=66, jitter=0.006); s.note(TK, b + 3.0, 0.5, "G2", vel=54, jitter=0.006)
    # 먼 북
    for i in (1, 3, 5, 19):
        s.note(BD, s.bar(i) + 2, 2, "C2", vel=52, jitter=0.0)
    last = "r:1 E5:1 D5:1 C5:1 | //A4:4"
    s.line(SH, s.bar(18), last, vel=80, legato=1.0, jitter=0.02, slide_beats=0.3)
    phrase_swells(s, SH, s.bar(18), last, lo=48, hi=92, vib=50)
    for bar_, n, v in ((0, "A3", 62), (6, "C4", 56), (10, "A3", 74)):
        s.note(BE, s.bar(bar_), 6, n, vel=v, jitter=0.0)
    return s, 20


PIECES = {"bigwind": bigwind_theme, "map": map_theme, "battle": battle_theme, "victory": victory_theme,
          "xingyang": xingyang_theme, "hanxia": hanxia_theme,
          "song_w": lambda: chu_song("w"), "song_e": lambda: chu_song("e"), "song_n": lambda: chu_song("n")}
