#!/usr/bin/env python3
"""봇 기록(build/bot/seed_N.log)을 읽어 승패·시간·오류를 요약한다. 하나라도 지거나 오류가 있으면 종료 코드 1."""
import glob
import os
import re
import statistics
import sys

# 소리 장치가 없는 기계(클라우드·CI)에서만 나오는, 게임과 상관없는 줄
HARMLESS_NEXT = ("audio_driver_alsa", "audio_server.cpp")


def errors_in(lines):
    out = []
    for i, line in enumerate(lines):
        if line.startswith(("ERROR:", "SCRIPT ERROR:", "WARNING:", "USER ERROR:", "USER WARNING:")):
            nxt = lines[i + 1] if i + 1 < len(lines) else ""
            if any(h in nxt for h in HARMLESS_NEXT):
                continue
            out.append(line.strip())
    return out


def main() -> int:
    d = sys.argv[1] if len(sys.argv) > 1 else "build/bot"
    rows = []
    for path in sorted(glob.glob(os.path.join(d, "seed_*.log")), key=lambda p: int(re.findall(r"\d+", os.path.basename(p))[0])):
        seed = int(re.findall(r"\d+", os.path.basename(path))[0])
        lines = open(path, encoding="utf-8", errors="replace").read().splitlines()
        code_path = path.replace(".log", ".code")
        code = open(code_path).read().strip() if os.path.exists(code_path) else "?"
        m = None
        for line in lines:
            m = re.search(r"승리 (true|false) · 등급 (\S) · 시간 (\d+)초 · 처치 (\d+) · 받아치기 (\d+) · 받은 피해 (\d+) · 한군 생존 (\d+)", line) or m
        errs = errors_in(lines)
        rows.append((seed, code, m.groups() if m else None, errs))
    fails = 0
    times, dmg = [], []
    print("판  결과  등급  시간  처치  받아치기  받은피해  한군  오류")
    for seed, code, g, errs in rows:
        if g is None:
            print(f"{seed:>2}  끝나지 않음(코드 {code})  오류 {len(errs)}")
            fails += 1
            continue
        win = g[0] == "true"
        if not win or errs or code != "0":
            fails += 1
        times.append(int(g[2]))
        dmg.append(int(g[5]))
        print(f"{seed:>2}  {'승리' if win else '패배'}  {g[1]}    {g[2]:>4}  {g[3]:>4}  {g[4]:>8}  {g[5]:>8}  {g[6]:>4}  {len(errs)}")
        for e in errs[:3]:
            print("      ", e)
    if times:
        print(f"\n{len(rows)}판 · 실패 {fails} · 시간 평균 {statistics.mean(times):.0f}초 (최소 {min(times)} · 최대 {max(times)}) · 받은 피해 평균 {statistics.mean(dmg):.0f}")
    return 1 if fails or not rows else 0


if __name__ == "__main__":
    sys.exit(main())
