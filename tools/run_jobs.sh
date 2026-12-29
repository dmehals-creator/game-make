#!/bin/bash
# 시험 목록을 한꺼번에 여럿씩 돌린다(내 컴퓨터와 자동 빌드가 같은 목록을 쓴다).
#   tools/run_jobs.sh <godot> [목록=tests/jobs.txt] [동시에=4] [이름 고르기(정규식)]
#   보기: tools/run_jobs.sh "$GODOT" tests/jobs.txt 4 '^(dlg|sim)_'
# 시험마다 저장 자리를 따로 주고(앞 시험의 저장이 끼어들지 않게), 기록은 build/tests/<이름>.log에 남긴다.
# 하나라도 어긋나면(종료 코드 · 스크립트 오류 · 꼭 나와야 하는 글이 없음) 무엇이 어긋났는지 다시 적고 종료 코드 1.
set -u
cd "$(dirname "$0")/.."
G=${1:?"godot 실행 파일 경로를 주세요"}
LIST=${2:-tests/jobs.txt}
P=${3:-4}
PICK=${4:-.}
OUT=${OUT:-build/tests}
mkdir -p "$OUT"
export G OUT

one() {
  IFS=';' read -r name limit show must args <<< "$1"
  local home t0 code=0 last
  home=$(mktemp -d); t0=$(date +%s)
  # 목록의 칸에 적힌 Godot 옵션을 낱말로 나눈다(따옴표는 쓰지 않는다)
  # shellcheck disable=SC2086
  XDG_DATA_HOME="$home" SAVE_LOG="$OUT/$name.log" tools/run_test.sh "$limit" "$show" "$G" --headless --path . $args > "$OUT/$name.out" 2>&1 || code=1
  if [ "$code" = 0 ] && [ -n "$must" ] && ! grep -qF -- "$must" "$OUT/$name.log"; then
    echo "꼭 나와야 하는 글이 없음: $must" >> "$OUT/$name.out"; code=1
  fi
  last=$(grep -aE -- "$show" "$OUT/$name.log" | tail -1 | cut -c1-200)
  [ "$code" = 0 ] && echo "맞음 $name $(( $(date +%s) - t0 ))초 :: $last" || echo "어긋남 $name $(( $(date +%s) - t0 ))초 :: $last"
  rm -rf -- "$home"
}
export -f one

t0=$(date +%s)
grep -vE '^[[:space:]]*(#|$)' "$LIST" | awk -F';' -v pick="$PICK" '$1 ~ pick' | tr '\n' '\0' \
  | xargs -0 -P "$P" -n 1 bash -c 'one "$1"' _ | tee "$OUT/result.txt"
# 공성전은 판마다 운이 달라 한 판의 승패는 따지지 않는 대신, 여럿을 합쳐 절반은 이겨야 한다
s=$(grep -cE "^(맞음|어긋남) siege_" "$OUT/result.txt"); w=$(grep -cE "^(맞음|어긋남) siege_.*승리 true" "$OUT/result.txt")
if [ "$s" -ge 4 ]; then
  if [ $((w * 2)) -ge "$s" ]; then ok=맞음; else ok=어긋남; fi
  echo "$ok siege_wins 0초 :: 공성 $s판 가운데 $w판 이김" | tee -a "$OUT/result.txt" "$OUT/siege_wins.out"
fi
n=$(grep -c "" "$OUT/result.txt"); bad=$(grep -c "^어긋남" "$OUT/result.txt")
echo "==== 시험 $n가지 · 어긋남 $bad · $(( $(date +%s) - t0 ))초"
if [ "$n" = 0 ] || [ "$bad" != 0 ]; then
  for name in $(grep "^어긋남" "$OUT/result.txt" | cut -d' ' -f2); do
    echo "---- $name"; tail -30 "$OUT/$name.out"
  done
  exit 1
fi
