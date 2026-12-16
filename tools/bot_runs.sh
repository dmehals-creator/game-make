#!/usr/bin/env bash
# 자동 시험 봇을 여러 판 돌리고 요약한다.
# 쓰는 법: tools/bot_runs.sh <godot 실행 파일> [판 수=30] [동시에=4]
# 결과: build/bot/seed_N.log, 요약은 화면과 build/bot/summary.txt
set -u
G=${1:?"godot 실행 파일 경로를 주세요"}
N=${2:-30}
P=${3:-4}
OUT=${OUT:-build/bot}
rm -rf "$OUT"
mkdir -p "$OUT"
seq 1 "$N" | xargs -P "$P" -I{} sh -c \
  "timeout 1500 '$G' --headless --path . --fixed-fps 60 -- --autotest --seed {} > '$OUT/seed_{}.log' 2>&1; echo \$? > '$OUT/seed_{}.code'"
python3 "$(dirname "$0")/bot_summary.py" "$OUT" | tee "$OUT/summary.txt"
