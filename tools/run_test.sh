#!/bin/bash
# 시험 하나를 돌린다. 종료 코드가 0이어도 스크립트 오류가 한 줄이라도 있으면 실패로 친다
# (12/24: 규칙 파일 하나가 읽히지 않은 채 모의 시험이 '위반 0'으로 통과한 일이 있어 만듦).
#   tools/run_test.sh 제한시간(초) '보여 줄 줄(정규식)' <godot> <godot에 넘길 것…>
#   SAVE_LOG=파일 을 주면 기록을 그 파일에 남긴다
set -u
limit=$1; show=$2; shift 2
log=${SAVE_LOG:-$(mktemp)}; mkdir -p "$(dirname "$log")"
timeout "$limit" "$@" > "$log" 2>&1; code=$?
grep -aE -- "$show" "$log" | tail -12
bad=$(grep -acE "SCRIPT ERROR|Parse Error" "$log")
if [ "$code" != 0 ] || [ "$bad" != 0 ]; then
  echo "시험 실패: 종료 $code · 스크립트 오류 $bad줄 · $*"
  grep -aE -A4 "SCRIPT ERROR|Parse Error" "$log" | head -20
  [ "$bad" = 0 ] && tail -15 "$log"
  exit 1
fi
