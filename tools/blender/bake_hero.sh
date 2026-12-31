#!/usr/bin/env bash
# 붓으로 칠한 영웅의 몸을 처음부터 다시 만든다(12/31, M4-10): 내보내기 → 굽기 → 묶기 → 불러들이기.
#   tools/blender/bake_hero.sh <godot> <bpy가 든 python> <작업 폴더> [liubang xiangyu hanxin …]
# 한 사람에 1분 남짓, 둘씩 함께. 옷 빛(heroes.gd의 _look · wardrobe.gd)은 정점에 구워지므로 바꾸면 이것을 다시 돌린다.
# 빛깔만 견주어 볼 때는 다시 굽지 않아도 된다: dye.gd의 표로 한 번 더 내보내고(dump_body.gd --dye 표.json) redye.py로 옮긴다.
set -u
G=$1; PY=$2; W=$(realpath -m "$3"); shift 3
cd "$(dirname "$0")/../.."
mkdir -p "$W/out"
who=("$@"); [ ${#who[@]} -eq 0 ] && who=(liubang xiangyu hanxin)
one() {
	mkdir -p "$W/$1"
	"$G" --headless --path . --script tools/blender/dump_body.gd -- --hero "$1" --out "$W/$1/$1.json" > "$W/$1/dump.txt" 2>&1
	OMP_NUM_THREADS=2 "$PY" tools/blender/bake_body.py "$W/$1/$1.json" "$W/out/$1" > "$W/$1/bake.txt" 2>&1
	tail -1 "$W/$1/bake.txt"
}
export -f one; export G PY W
printf '%s\n' "${who[@]}" | xargs -P 2 -I{} bash -c 'one {}'
for h in "${who[@]}"; do
	for k in nrm mix ink; do cp "$W/out/${h}_$k.png" assets/bodies/; done
	"$G" --headless --path . --script tools/blender/pack_body.gd -- "$W/$h/${h}_new.json" "res://assets/bodies/$h.res" 2>&1 | grep "묶음\|ERROR"
done
"$G" --headless --path . --import > "$W/import.txt" 2>&1
echo "끝"
