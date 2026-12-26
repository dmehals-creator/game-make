#!/bin/bash
# 내보낸 Windows 실행 파일을 리눅스에서 Wine으로 켜 본다: 서장 끝까지 · 지도↔싸움 왕복 · 처음 화면 사진.
#   apt-get install -y --no-install-recommends wine64 wine xvfb mesa-vulkan-drivers
#   tools/win_check.sh build/windows/BackToTheRiver.exe 결과폴더        (약 1분, 하나라도 실패하면 종료 코드 1)
# 진짜 Windows가 아니다 — 화면 속도와 게임패드는 이것으로 알 수 없다.
# - 환경 변수를 비우고 돌린다: 클라우드 환경에서 그대로 돌리면 Wine이 시작하다 죽는다(12/23).
# - 셰이더를 옮겨 둔 곳(MESA_SHADER_CACHE_DIR)을 결과 폴더에 새로 만든다: 클라우드가 다른 기계로 옮겨 가면 옛것을 읽다 죽는다(종료 132, 12/25).
# - dinput8은 끈다: Godot 4.7이 그 라이브러리를 다루는 방식을 Wine 9.0이 처리하지 못해 죽는다(게임 잘못이 아님).
set -u
EXE="$(realpath "${1:?실행 파일을 적어 주세요}")"
OUT="${2:?결과 폴더를 적어 주세요}"
mkdir -p "$OUT/prefix"
OUT="$(realpath "$OUT")"

run() { # 이름 제한초 옵션...
	local name="$1" limit="$2" code
	shift 2
	(
		cd "$(dirname "$EXE")" || exit 1
		env -i HOME="$HOME" USER="${USER:-root}" PATH=/usr/bin:/bin:/usr/lib/wine LANG=C.UTF-8 \
			WINEPREFIX="$OUT/prefix" WINEARCH=win64 WINEDEBUG=-all WINEDLLOVERRIDES="winedbg.exe=d;dinput8=d" \
			MESA_SHADER_CACHE_DIR="$OUT/mesa" timeout "$limit" xvfb-run -a -s "-screen 0 1280x720x24" /usr/lib/wine/wine64 "$(basename "$EXE")" --audio-driver Dummy "$@"
	) > "$OUT/$name.log" 2>&1
	code=$?
	echo "[윈도] $name 종료 $code"
	return $code
}

bad=0
run prologue 90 --headless --fixed-fps 60 -- --autotest --prologue || bad=1
run prologue2 90 --headless --fixed-fps 60 -- --autotest --prologue --era xingyang || bad=1
run trip 240 --headless --fixed-fps 60 -- --autotest --trip --seed 1 & trip=$!
run title 150 --resolution 1280x720 --fixed-fps 10 -- --jump title --shot 'C:\title.png' --shot-frames 40 || bad=1
wait $trip || bad=1
# 이 폴더로 띄운 Wine만 끈다
env -i HOME="$HOME" PATH=/usr/bin:/bin:/usr/lib/wine WINEPREFIX="$OUT/prefix" /usr/lib/wine/wineserver -k > /dev/null 2>&1
if [ -s "$OUT/prefix/drive_c/title.png" ]; then
	cp "$OUT/prefix/drive_c/title.png" "$OUT/title.png"
	echo "[윈도] 처음 화면 사진: $OUT/title.png"
else
	echo "[윈도] 처음 화면 사진이 없음"
	bad=1
fi
grep -ahE "서장\]|왕복\]|SCRIPT ERROR" "$OUT"/*.log
echo "[윈도] $([ $bad = 0 ] && echo 통과 || echo 실패)"
exit $bad
