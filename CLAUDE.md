# game-make — 초한지 액션 시뮬레이션 RPG 인수인계

기준일 2026-12-16. Claude Code가 이 저장소에서 일을 시작할 때마다 읽습니다.

## 1. 무엇인가
- 초한지(기원전 209~202년)를 배경으로 한 액션 시뮬레이션 RPG. 언젠가 스팀 출시. 가제 **배수진 (BACK TO THE RIVER)**.
- 12/16 운영자 결정: 구조는 A(장수를 직접 조작하는 전장 액션 + 부대 지휘 + 지도). 주인공은 고를 수 있고 고른 영웅의 이야기로 진행 — 「열전」(한신·항우·유방·우희)과 시대를 넘은 영웅의 '만약' 시나리오 「천하영웅전」(을지문덕·이순신·계백·척준경·관우·제갈량·여포·사마의·한니발 + 백기·곽거병·악비·조운·일본 장수 넷). 임진왜란 침략 장수는 넣지 않음. 자세한 표는 design.md 2절.
- **최상위 기준은 운영자가 승인한 개발 지시서 [docs/DEV_PROMPT.md](docs/DEV_PROMPT.md)** 입니다(12/16 "새 개발 바로 시작"). 단계(M0~M5), 품질 점검표, 보고 형식, 지킬 것이 모두 거기 있습니다.
- 지금 어디까지 했는지는 [docs/PROGRESS.md](docs/PROGRESS.md), 설계는 [docs/design.md](docs/design.md), 고증은 [docs/history.md](docs/history.md).

## 2. 운영자
- 한국 직장인. 퇴근 후 30분~1시간. 파이널 판타지 6의 "자라는 캐릭터·좋은 이야기·모이는 동료", 실시간 액션을 좋아하고 일일·출석·시즌 같은 숙제를 싫어함.
- 개발자가 아님. 쉬운 한국어로 짧게 알리고, 결정은 선택지 2~3개와 추천 하나. 붙여 넣을 코드를 주지 않고 Claude가 직접 고쳐 올림. 실행 파일은 압축만 풀면 되게(Godot 편집기를 열게 하지 않음).
- 한돌 시험판 평가(11/28 → 12/16): "몇 번 해 봤는데 다시 하고 싶다는 느낌이 별로 없었다." → 초기화하고 초한지로 새로 시작.

## 3. 지킬 것
- 다른 게임의 이름·인물·그림·음악·지도·화면 모습과 현대 초한지 작품(소설·만화·드라마·영화)의 문장·설정·그림을 베끼지 않음. 원전(『사기』·『한서』)과 고사성어는 자유롭게.
- 운영자 개인 정보를 외부 요청에 넣지 않음. 비밀값을 코드에 넣지 않음.
- 게임 파일은 이 저장소에만(stock-alert 저장소와 섞지 않음).
- 에셋은 출처·라이선스를 CREDITS.md에, 생성형 AI로 만든 것은 운영자 승인 뒤 docs/AI_DISCLOSURE.md에.
- 확인하지 못한 것은 확인 못 했다고 씀.

## 4. 클라우드 환경 메모 (12/16 확인)
- 이 세션의 개인 환경 이름은 `stock-alert`(stock-alert 저장소와 같이 씀). 12/16 에셋 사이트를 허용 목록에 넣음: quaternius.com, api.polyhaven.com, dl.polyhaven.org, ambientcg.com, opengameart.org, kenney.nl. 단 kenney.nl은 사이트 쪽이 자동 접속에 403을 줌.
- git 태그 푸시는 403으로 막힘. 보관은 갈래로 함(`archive/handol-prototype`). Releases를 어떻게 만들지는 M2에서 확인.
- Godot: https://github.com/godotengine/godot/releases 에서 `Godot_v4.7.2-stable_linux.x86_64.zip`.
- Forward+ 화면 사진: `apt-get install -y mesa-vulkan-drivers`(소프트웨어 Vulkan, llvmpipe) 뒤 `xvfb-run -a -s "-screen 0 960x540x24" godot --path . --resolution 960x540 ...` — 12/16 그림자·SSAO·볼류메트릭 안개까지 그려지는 것을 확인. 느리니 `--fixed-fps 10`, 낮은 해상도, 장면 바로 가기 옵션을 씀. 실제 fps는 여기서 잴 수 없음.
- 소리 장치가 없어 ALSA 오류가 찍히는 것은 무시.

## 5. 지난 시도
- 고대 한국풍 판타지 「한돌」(2026-11, 브라우저 시험판 3개 + Godot 실시간판): `archive/handol-prototype` 갈래. 실패 원인 다섯 가지는 DEV_PROMPT 1절. 거기서 다시 쓰는 것은 봇 자동 시험 방식과 글꼴을 넣는 방식뿐.
