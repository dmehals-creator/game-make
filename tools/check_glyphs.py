#!/usr/bin/env python3
"""게임 글에 쓴 글자가 우리 글꼴에 다 있는지 본다(없으면 컴퓨터마다 다른 글꼴로 나오거나 네모로 나온다).

    python3 tools/check_glyphs.py        # 모자란 글자가 있으면 종료 코드 1

모자란 한자는 Noto Serif CJK KR에서 떼어 assets/fonts/NotoSerifCJK-extra-VF.ttf에 넣는다(CREDITS.md).
"""
import glob
import os
import re
import struct
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONTS = ["NotoSerifKR-VF.ttf", "NotoSerifCJK-extra-VF.ttf"]


def cmap(path):
    """글꼴 파일의 글자표(형식 4·12)만 읽는다."""
    b = open(path, "rb").read()
    n = struct.unpack(">H", b[4:6])[0]
    tables = {}
    for i in range(n):
        tag, _, off, ln = struct.unpack(">4sIII", b[12 + 16 * i:28 + 16 * i])
        tables[tag] = off
    o = tables[b"cmap"]
    got = set()
    for i in range(struct.unpack(">H", b[o + 2:o + 4])[0]):
        q = o + struct.unpack(">I", b[o + 8 + 8 * i:o + 12 + 8 * i])[0]
        form = struct.unpack(">H", b[q:q + 2])[0]
        if form == 12:
            for g in range(struct.unpack(">I", b[q + 12:q + 16])[0]):
                a, z = struct.unpack(">II", b[q + 16 + 12 * g:q + 24 + 12 * g])
                got.update(range(a, z + 1))
        elif form == 4:
            sc = struct.unpack(">H", b[q + 6:q + 8])[0] // 2
            end = struct.unpack(">%dH" % sc, b[q + 14:q + 14 + 2 * sc])
            sta = struct.unpack(">%dH" % sc, b[q + 16 + 2 * sc:q + 16 + 4 * sc])
            dlt = struct.unpack(">%dH" % sc, b[q + 16 + 4 * sc:q + 16 + 6 * sc])
            r = q + 16 + 6 * sc
            ro = struct.unpack(">%dH" % sc, b[r:r + 2 * sc])
            for j in range(sc):
                for c in range(sta[j], end[j] + 1):
                    if c == 0xFFFF:
                        continue
                    if ro[j] == 0:
                        gid = (c + dlt[j]) & 0xFFFF
                    else:
                        x = r + 2 * j + ro[j] + 2 * (c - sta[j])
                        gid = struct.unpack(">H", b[x:x + 2])[0]
                    if gid:
                        got.add(c)
    return got


def texts():
    """(파일, 줄, 글). 코드는 따옴표 안의 글만, 설명 줄은 뺀다."""
    for f in sorted(glob.glob(ROOT + "/src/**/*.gd", recursive=True)):
        for n, line in enumerate(open(f, encoding="utf-8"), 1):
            if not line.strip().startswith("#"):
                yield f, n, "".join(re.findall(r'"((?:[^"\\]|\\.)*)"', line))
    for f in sorted(glob.glob(ROOT + "/data/**/*.json", recursive=True)):
        if os.path.basename(f) == "lips.json":
            continue
        for n, line in enumerate(open(f, encoding="utf-8"), 1):
            yield f, n, line


def main():
    have = set()
    for f in FONTS:
        have |= cmap(os.path.join(ROOT, "assets/fonts", f))
    miss = {}
    for f, n, s in texts():
        for c in s:
            if ord(c) > 0x7F and ord(c) not in have:
                miss.setdefault(c, []).append("%s:%d" % (os.path.relpath(f, ROOT), n))
    for c, w in sorted(miss.items()):
        print("글꼴에 없는 글자 %s (U+%04X) %d번: %s" % (c, ord(c), len(w), ", ".join(w[:4])))
    print("글자 확인: 모자란 글자 %d" % len(miss))
    return 1 if miss else 0


if __name__ == "__main__":
    sys.exit(main())
