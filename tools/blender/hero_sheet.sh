#!/usr/bin/env bash
# 캐릭터 시트(12/31): 흉상 하나와 전신 네 쪽(앞 · 비낀 앞 · 옆 · 뒤)을 찍어 한지빛 바탕 한 장으로 모은다.
#   tools/blender/hero_sheet.sh <godot> <PIL · numpy · scipy가 든 python> <나갈 폴더> [liubang xiangyu hanxin …]
# 셋에 약 2분(그래픽 카드 없이). 바탕은 한 빛깔(#f5efe2)이라 그대로 오려 낼 수 있다.
set -u
G=$1; PY=$2; O=$(realpath -m "$3"); shift 3
cd "$(dirname "$0")/../.."
mkdir -p "$O"
who=("$@"); [ ${#who[@]} -eq 0 ] && who=(liubang xiangyu hanxin)
one() {
	timeout 400 xvfb-run -a -s "-screen 0 1400x2380x24" "$G" --path . --resolution 1400x2380 --fixed-fps 60 --script tests/visual/look_view.gd -- \
		--out "$O" --name "s_$1" --views hero_full:0:0,hero_full:0:1,hero_full:0:2,hero_full:0:3,hero_bust:0:4 --heroes "$1" --warm 30 --sheet > "$O/$1.log" 2>&1
}
export -f one; export G O
printf '%s\n' "${who[@]}" | xargs -P 3 -I{} bash -c 'one {}'
"$PY" "$(dirname "$0")/hero_sheet.py" "$O" "${who[@]}"
