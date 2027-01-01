# 시험 · 사진 · 빌드 · 올리기

절을 찾아 그 절만 읽을 것: `grep -n "^## " docs/TESTING.md`. 고친 규칙과 새로 알아낸 함정은 여기에 적음(CLAUDE.md에는 적지 않음).

## Godot 받기
https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip → 처음 한 번 `godot --headless --path . --editor --quit`(자원 가져오기).

## 시험 목록 한꺼번에(12/29)
`tools/run_jobs.sh <godot> [tests/jobs.txt] [동시에=4] [이름 고르기]` — 자동 빌드(CI)와 같은 목록(창 · 단추 · 그림자극 · 지도 모의 · 왕복 · 공성 · 일기토 · 말 탄 싸움 · 임금마다의 판 102가지, 넷씩 약 26분). 하나만 보려면 `… tests/jobs.txt 4 '^press_'`. 기록은 `build/tests/<이름>.log`. 새 시험을 만들면 `tests/jobs.txt`에 한 줄.

## 봇 한 판
`godot --headless --path . --fixed-fps 60 -- --autotest --seed 1`(약 40초, 이기면 종료 코드 0). 30판: `tools/bot_runs.sh <godot> 30 4`(약 10분).

## 시험은 종료 코드만 보지 말 것
`tools/run_test.sh 제한초 "보여 줄 줄" <godot> …`은 스크립트 오류가 한 줄이라도 있으면 실패로 침(CI가 씀). `src/strategy/`의 규칙 파일(world·rules·battle_calc·orders·plots·encounters·events·ai·turn·hegemon·special)에서는 자동 적재 `Game`을 부르지 말고 값을 넘겨받을 것 — 화면 없는 모의 시험이 그 규칙 없이 "위반 0"으로 끝나 버림(12/24에 있었던 일).

## 천하 지도 모의
`godot --headless --path . --script tests/strategy_sim.gd -- --bot history|smart|random --seeds 1-30`(30판 약 4초, 규칙 위반이 있으면 종료 코드 1). 지난 시험판의 저장을 이어 할 수 있는지: `-- --bot smart --saves res://tests/saves/`(저장 형식이나 시나리오 자료를 바꾸면 꼭 돌리고, 시험판을 올릴 때마다 그 판의 저장을 하나씩 더할 것 — `-- --bot smart --seeds 5 --keep 11`이 11달째의 판을 user://saves/keep_5.sav로 남김). 지도↔싸움 왕복: `-- --autotest --trip --seed 1`(약 15초). 살펴볼 때 `--events`·`--verbose`·`--econ`·`--watch 땅id`·`--watch-all`·`--march never|always`. 형양: 모의 `--scenario xingyang`, 동벌초를 지나 3막까지 `-- --autotest --trip --march --bot plan --fast --seed 1`, 이름난 싸움을 지도에서 들어갔다 나오기 `-- --autotest --trip --special jingxing --scenario xingyang --bot plan --fast --seed 1`, 해하까지 `-- --autotest --trip --finale --scenario xingyang --hero hanxin|liubang --bot plan --fast --seed 1`. 지도 싸움 한 판: `-- --autotest --seed 8 --campaign siege`(약 20초).

## 저장이 깨지지 않는지
`godot --headless --path . --script tests/save_check.gd`(1초). 파일은 `<이름>.tmp`에 다 쓴 뒤 `World.settle`로 제자리에 앉힘 — 새로 저장하는 것을 만들면 같은 방식으로.

## 얼굴·목소리 자료 시험
`godot --headless --path . --script tests/people_check.gd`(대사마다 녹음, 초상마다 그림·밉맵, 시나리오 사람마다 얼굴·목소리). 서장이 끝까지 흐르는지: `godot --headless --path . --fixed-fps 60 -- --autotest --prologue`(얼굴·목소리·눈입 조각 가운데 못 찾은 것도 셈, 하나라도 있으면 종료 코드 1).

## 지도 창 시험
`godot --headless --path . --fixed-fps 60 -- --autotest --dialogs`(네 묶음으로 나눠 `--part 1/4`, 한 묶음 약 100초) — 창과 사건을 작은 나라·큰 나라로 열어 1920×1080을 넘치는 것이 있으면 종료 코드 1. 장수를 늘어놓는 칸은 `map_screen.gd`의 `_chip_area(부모, 최대 높이, 기억할 이름)`를 써야 큰 나라에서 넘치지 않음. 형양의 창은 `--dialogs --scenario xingyang --part 1/4`. 내용에 맞춰 높이를 정하는 ScrollContainer는 꼭 `SCROLL_MODE_RESERVE`(12/26 — 아니면 끝없이 다시 그리다 "Message queue out of memory").

## 스크립트를 고친 뒤 모두 읽히는지(12/26)
`godot --headless --path . res://tests/parse.tscn`(약 5초, 못 읽는 파일이 있으면 종료 코드 1).

## 단추를 진짜로 눌러 보기
`for r in pad_tale key_tale pad_map map_wide pad_end pad_tour key_wits pad_wits mouse_wits pad_era; do XDG_DATA_HOME=$(mktemp -d) godot --headless --path . --fixed-fps 30 --script tests/press.gd -- --route $r; done`(한 갈래 10~20초, 맞으면 종료 코드 0). 손으로 짤 때는 `-- --keys "1:pad_a,2:down,3:ok,6:?phase=hold" --sec 8 [--jump …]`. 창이나 단추 차례를 바꾸면 꼭 돌릴 것.

## 화면의 단추만 눌러 한 판을 끝까지(12/26)
`godot --headless --path . --fixed-fps 30 --script tests/long_run.gd -- --jump map --no3d --seed 2 [--scenario xingyang] [--calm]`(약 30초) — 보이는 단추를 마우스로 아무렇게나 눌러 막히는 곳(모의 90초 동안 달이 그대로)과 눌리지 않는 단추를 찾음. `--calm`은 꼭 눌러야 하는 것만 눌러 **한 달에 몇 번 누르는지**를 잼(12/28: 206년 2.2~2.4번, 205년 3.4~3.6번). `--scenario xingyang --win-at 3`은 그 달에 해하를 이긴 것으로 쳐서 끝맺음 그림자극을 지나 기록 창이 열리는 것까지, `--lose-at 5 --stop 9`는 진 판의 「되돌아가기」를 눌러 몇 달 전에서 이어 하는 것까지, `--undo-at 2`는 메뉴의 「지난달로 되돌아가기」, `--from-save 저장 파일 --win-at 2`는 옛 저장을 이긴 뒤 「이어지는 이야기」로 새 지도에 넘어오는 것까지 봄. 창이나 달 넘기는 흐름을 바꾸면 꼭 돌리고, 이 수가 늘지 않게 할 것.

## 글자 빠짐
`python3 tools/check_glyphs.py`(글꼴에 없는 글자가 있으면 종료 코드 1). 새 한자를 쓰면 꼭 돌릴 것.

## 새 그림·소리를 넣은 뒤
새 그림·소리를 넣은 뒤에는 `godot --headless --path . --import`. 초상은 밉맵을 켜야 작은 칸에서 고르게 보임(`tools/ai/README.md`).

## 지도 화면 사진
`xvfb-run ... -- --jump map --seed 3 --map-dlg attack --shot 경로 --shot-frames 8`(한 장 약 2초). 전장 모양 사진: `-- --jump battle --campaign siege --phase hold --cam 0,13,20,0,3,-60 --shot 경로 --shot-frames 30`.

## 부대 싸움 난이도
`-- --autotest --bot plan|hint|solo|idle --campaign field|siege|ambush|defend --seed N [--fast] [--difficulty 0|1|2]`(plan = 몇 초마다 명령하는 봇, hint = 한신만 싸우다 화면이 짚어 주는 틈(E)만 침, solo = 명령 없이 한신만 싸움, `--fast`는 그림 없이 셈만, 한 판 약 40초). 맞수(`--ratio 1`)·보통에서 plan이 거의 이기고 solo는 자주 지는 것이 목표. 부대 싸움 볼거리 사진: `--shots 폴더 --shots-want 11_view|12_plan|13_hammer|14_duo|15_rescue|16_alone`(먼저 `--no3d`로 돌리면 "볼거리:" 줄에 때가 찍힘 → `--shots-after 초`를 주고 다시). 살펴볼 때 `--foe-hp`·`--foe-pow`·`--our-pow`·`--every`·`--form`·`--hero-hurt`(영웅이 병사에게 아픈 만큼)·`--champ`(대열이 선 부대가 영웅의 칼을 견디는 만큼)·`--gauge 100`(동료 기운을 채우고 시작). 지휘 화면에서 꾀 고르는 사진은 `--shots-want 11_view --view-wit 동료번호:꾀`. 부대 한 쌍만 붙이기: `--script tests/army_sim.gd -- --case hammer|cav_bow|…`.

## 대계
`-- --autotest --bot plan --campaign field --bed --grand flood`(우리 수공), `--reeds --grand blaze`(화공), `--foe-grand flood|blaze --bot rush`(적의 덫에 걸리기, `--deaf`는 낌새를 못 들은 척). 물과 불만 보기: `tests/visual/flood_view.gd`·`blaze_view.gd`. 봇 한 판에서 여러 때를 한꺼번에 찍기 `--shots-list "g0.9,g3.2,a2,t45" --shots 폴더`(g = 대계가 터진 뒤 초, a = 볼거리가 끝난 뒤 초, t = 싸움 시각, v = 이긴 뒤 초). 부대마다의 수와 자리는 `--log-units`. 책사의 꾀는 `w`(우리 꾀가 이루어진 뒤 초)·`x`(적의 꾀가 걸어 온 뒤 초), 떨쳐 내기는 `b`(쓸 수 있게 된 뒤)·`f`(떨쳐 낸 뒤), 둘 넘는 병사가 한신에게 칼을 든 때는 `s` — 앞의 사진보다 작은 수를 주면 그다음 것을 기다림. `--leader 장한`이면 적이 꾀를 쓰고(`--foe-wit N`), 봇이 꾀를 안 쓰게 하려면 `--no-wits`.

## 지도에서 들어간 이름난 싸움의 결과 화면
`--jump results --special jingxing|weishui|…|finale --scenario xingyang [--hero hanxin] [--lose]`. 지친 적과의 본보기 싸움 `--campaign field --foe-vigor 0.7`(1이면 멀쩡, 낮을수록 지침). 지도 없이 싸우는 본보기의 사람 자료는 `World.sample_char(id)`가 두 시나리오에서 찾음.

## 공성전 · 일기토(12/29, M4-4)
- 공성: `--jump battle --campaign siege --wall 60 [--way gate|wall|call|ruse] [--inside]`, 지키기 `--campaign defend`. 봇은 `-- --autotest --fast --campaign siege --ratio 1 --way gate --seed 1`(고른 길로), 명령 없이 혼자 싸우는 봇은 `--bot solo`. `성:` 줄에 문 · 사다리 · 충차가 찍힘. 볼거리 사진은 `--siege-shots --shots-of 이름,…`.
- 준비와 꾀(1/1): `tests/prep_check.gd`(목록의 `prep_open` · `prep_home` — 일꾼이 있을 때만 나아가나 · 토산에 오르나 · 땅굴로 문이 열리나 · 무너지고 막히나 · 고르는 규칙). 짝마다의 어려움은 `--prep` · `--foe-prep`을 바꾸어 가며 잼. 봇의 「흙일:」 줄에 때가 찍힘.
- 일기토(보는 법과 사진 이름은 docs/code/battle.md 「일기토」): `--duel ask|yes|never`(봇 시험에서 `--duel`을 주지 않으면 일기토가 열리지 않음 — 옛 판의 난이도와 견주려고), `--leader 이름`(적장), `--duel-bot read|mash|ally|refuse`(read 숨을 보고 바꾸고 꾀를 씀 · mash 아무것도 안 누름), `--duel-only`(일기토만), 고리를 맞추는 솜씨 `--duel-sync perfect|none` · `--duel-skill 0.8`, `--duel-log`(마당마다의 때 — 그림 없이 한 판의 길이를 잴 때). 같은 `--seed`면 언제 돌려도 같은 판(셈의 주사위와 봇의 마음을 씨에 묶고 봇은 한 합에 한 번만 정함 — 12/30, 80 대 84의 승패를 못 박은 시험이 컴퓨터가 바쁜 정도에 따라 어긋났음). 이길 몫의 셈은 `tests/duel_check.gd`(목록의 `duel_math`)가 1,200판씩 재고, 봇의 판(`duel_read` · `duel_mash` · `duel_ally` · `duel_home`)은 끝까지 가는지와 칼이 닿은 거리를 봄.
- 병사들이 제 할 일을 하는지(12/30): `tests/storm_check.gd`(목록의 `storm_*` 넷 — 병기를 미는 사람 · 문이 열린 뒤 들어가기 · 적장 에워싸기). 끝나면 「[할 일] 통과」.
- 말 탄 싸움(12/31): `tests/ride_check.gd`(목록의 `ride_field` · `ride_siege` — 모두 탄 채 시작하는지 · 안장에 붙어 있는지 · 떨어진 뒤 말이 돌아오는지 · 성벽에서 내리는지 · 말끼리 겹치지 않는지). 끝나면 「[말] 통과」. 걸어서 싸우던 때와 견주려면 `--on-foot`.
- 끝까지 가는지: 목록의 `siege_*` 여섯(여는 길 넷 · 지키기 · 문이 깨진 뒤에도 끝나는지)과 `trip_siege`(성을 연 길이 지도의 성벽 값으로 돌아오는지). 봇의 싸움은 같은 씨앗이어도 판마다 조금 달라 0.65에서도 스무 판에 한 판쯤은 지니, 한 판의 승패는 따지지 않고(`--either`: 고른 길로 열리고 끝까지 가면 맞음) `run_jobs.sh`가 여섯을 합쳐 절반 이상 이겼는지(`siege_wins`)를 봄. 어려움을 잴 때는 `--ratio 1`·`1.5`·`2.2`로 따로.
- 단추: `tests/press.gd`의 `key_duel`·`pad_duel`·`key_siege`·`key_home`·`pad_home`(부름 받기 · 방어와 공격과 꾀 · 넘기기, 여는 길 바꾸기, 기병 나가라 · 불화살 · 지휘 화면).
- 봇 싸움의 사진: `--fast`는 병사 그림을 건너뛰므로(`crowd.quick`) `autotest.gd`의 `_take`가 찍기 직전에 채움. 한 장면만 볼 때는 `--no3d --shots-list t24.3`(싸움 24.3초, 셈만 빨리 흘려 보내고 그때만 그림). 말 탄 장면은 `r0.6`(달리기 시작한 뒤 0.6초) · `k0.25`(말 위에서 칠 때) · `d0.3`(떨어질 때) · `m1.2`(말이 돌아올 때) · `y0.5`(적장이 칠 때) · `o0.25`(적장을 떨어뜨린 뒤). 꼭 `--bot plan --campaign field --seed N`과 함께.

## M4-12의 시험(1/1)
`span_ours` · `span_home`(널다리) · `sortie_ride`(말 타고 나가기) · `play_altar` · `play_yield` · `play_decoy`(짧은 그림자극) · `rules_check`의 먼 길 · 성장 · 항복 · 꾀. 지도 모의 `strategy_sim.gd --big`은 큰 침입만 따로 셈. 공성 준비의 사진은 `tests/visual/siege_view.gd`.

## 벼슬과 책사(12/29, M4-4)
`tests/rules_check.gd`(벼슬 · 귀띔 · 구휼 · 여는 길의 규칙), 지도 모의의 봇 `--bot counsel`(책사의 귀띔대로만), 창 시험 `dlg_*`(책사가 있으면 창마다 한 줄이 더 듦 → 넘침을 여기서 잡음). 보기 `--jump map --posts fill --map-dlg court`.
역사대로 봇(`sim_hz_history_*` · `sim_xy_history_*`)은 규칙 위반 0에 더해 **일곱 판에 여섯, 여섯 판에 다섯 넘게 이기는지**만 봄(`--need`, 12/31). 규칙을 하나 더할 때마다 주사위의 차례가 바뀌어 한 판쯤은 뒤집히므로, 어느 씨앗이 지는지를 못 박지 않음. 한 판 더 지면 씨앗 스무 개를 앞의 코드와 견주어 지는 몫이 정말 늘었는지 볼 것.

## 열전
`-- --autotest --bot plan|solo --story julu|pengcheng|gaixia|weishui|hanxia --seed N --fast`(한 판 1~2분), 사진 `-- --jump battle --story gaixia --phase hold [--story-at hush|hold|초] --shot 경로 --shot-frames 20,60,90`(쉼표로 여러 장, 찍기 직전까지는 입체 그림을 꺼 빨리 감), 결과 화면 `--jump results --story julu [--lose]`, 우리 힘 `--us-vigor N`. 싸움 한창때 사진: `--autotest --campaign field --no3d --shots 폴더 --shots-want 21_later --shots-after 초`.

## 알갱이 효과(먼지·불티·꽃잎)를 새로 만들면
재질에 `billboard_keep_scale = true`를 꼭 켜고(끄면 태어나지 않은 알갱이가 새까만 조각으로 보임) `xvfb-run … --fixed-fps 30 --script tests/visual/puff_view.gd -- --out 폴더`(약 30초, 새까만 점이 있으면 종료 코드 1).

## 다른 임금 · 겨루기 · 보물 · 침입(12/31, M4-8)
- 규칙: `--script tests/lords_check.gd -- --part seat|raid`(seat 임금마다의 자리 · 고르는 글과 하는 일의 숫자 · 물결 · 화친 · 기욺 · 성마다 지키는 사람, raid 낌새 · 길 틀기 · 약탈 · 가만히 두어도 한 해에 세 번 넘게 오는지) · `contest_check.gd` · `gifts_check.gd`. 모의: `strategy_sim.gd -- --bot smart --lord all|yong,wei --months 30 [--scenario xingyang]`. 창: `--dialogs --lord all`.
- 보기: `--jump map --lord 세력`(임금 고르는 화면은 `--jump eras --lords --era hanzhong --lord yong`), 노리는 적 `--omen 땅[,땅]`, 쪽지 `--map-dlg note`, 손님 창 `--map-dlg guest --join 사람 [--how free] [--by 나설 사람] [--advisor 책사] [--tries N] [--way talk|auto] [--say 理|利|志|tool:보물] [--ended]`(talk 직접 하는 설전, auto 맡긴 겨루기 — 설전의 사진은 `--shot-frames 240`쯤), 보물 창 `--map-dlg gifts --vault 보물,… --sel 보물 --who 사람`, 저장 목록 `--map-dlg save|load` · `--jump saves`, 나라 목록만 보는 지도 `--map-dlg none`, 두 길로 온 싸움 `--campaign defend --with "초의 수양 군사:6000"`, 말을 몰고 나가는 일기토 `--jump trial --join 사람 [--hero 나설 사람]`(왕복은 `--autotest --trip --trial 사람`).
- 싸움터를 마음대로: `--at 땅 --us 나라 --foe 나라 --hero 사람 --allies a,b --leader 이름 --relics 사람:보물,…`(나라의 이름과 색은 그 나라의 것). 싸움에서 나온 말을 모두 적기 `--log-voice`(「[말]」 줄 — 없는 사람이나 다른 나라를 부르는 말이 없는지 볼 때).
- 누르는 수: `--fixed-fps 30 --script tests/long_run.gd -- --jump map --no3d --seed 2 --calm --each --stop 24`(꼭 눌러야 하는 것만 누르는 사람. `--each`는 누른 것마다 한 줄, `--stop`은 몇 달에서 멈출지). 소식 창이 열린 까닭은 `--why`.
- **한 판을 화면으로 따라가기**(12/31, 글자 시험이 못 본 흠 여덟을 여기서 찾음 — 판을 올리기 앞에 한 번): `xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 --fixed-fps 30 --script tests/long_run.gd -- --jump map --lord jiujiang --seed 9 --no3d --stop 8 --each --walk 폴더`(여덟 달에 4분, 사진 80장. 평소에는 그리지 않고 찍을 때만 그림 — 지도의 입체는 `SubViewport`라 바탕 화면만 끄면 느린 그대로임. **마우스가 앞서 누른 단추 위에 있으니 가리킨 모습도 함께 볼 것**). `python3 tools/sheet.py 폴더 1 20 모음.jpg 4 620`으로 스무 장씩 모아 봄(PIL).
- 임금마다 이기는 수는 씨앗에 따라 크게 흔들림(세 판이면 0~3) — 힘을 고칠 때는 열두 판쯤으로 견줄 것(12/31, 장이가 3/3 → 3/12).
- 오른쪽 칸은 `dialog_check`의 `_columns`가 모든 땅을 한 번씩 골라(낌새가 없을 때 · 한 길 · 두 길, 군사가 찼을 때 · 모자랄 때) 너비를 잼. 한 임금만 빨리: `-- --autotest --dialogs --no3d --scenario hanzhong --lord yong --only note`(20초). 칸에 글과 단추를 한 줄로 붙일 때는 `HFlowContainer`로.

## 창 시험에서 한 갈래만
- `-- --autotest --dialogs --only guest,rumors,tale [--scenario xingyang]`: 고른 창만(12/30). `--album-only`는 기록첩만.
- 손님의 규칙: `--script tests/guests_test.gd`(157명이 모두 올 수 있는지, 결 · 큰 공사 · 사연 · 옛 저장). 결을 달리 고른 봇: `strategy_sim.gd -- --bot smart --style 倉市`. 창만 찍을 때는 `--no3d`를 붙이면 지도를 그리지 않아 빠름.
`--dialogs --part 1/4`(명부만 `--roster-only`, 기록첩만 `--album-only`, 싸움이 끝난 뒤의 창 열네 가지만 `--results-only`). 입 모양 그림: `--script tests/visual/mouth_view.gd -- --out 폴더 [--who id,id]`, 적장이 나타나는 띠를 사람마다 한 장에(10초): `xvfb-run … godot --path . --resolution 1920x1080 --fixed-fps 10 res://tests/visual/band_view.tscn -- --out 폴더`, 보물 그림 `tests/visual/relic_view.gd`, 병종은 `crowd_view.gd -- --kinds 3,4 [--lod]`.

## 화면 사진
`apt-get install -y mesa-vulkan-drivers xvfb` 뒤 `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 --fixed-fps 10 -- --autotest --seed 2 --shots 폴더`(한 판 15~20분), 한 장면만은 `-- --jump title --shot 경로`.

## 내보내기
`python3 tools/fetch_templates.py 4.7.2` 뒤 `godot --headless --path . --export-release "Windows Desktop" build/windows/BackToTheRiver.exe`(Linux는 "Linux").

## 내보낸 Windows 실행 파일 확인(12/23)
`apt-get install -y --no-install-recommends wine64 wine` 뒤 `tools/win_check.sh 실행파일.exe 결과폴더`(약 1분) — Wine으로 서장 끝까지·지도↔싸움 왕복·처음 화면 사진. Releases에 올린 뒤 그 묶음을 받아 풀어 돌려 볼 것. 진짜 Windows는 아니라 화면 속도와 게임패드는 알 수 없음.

## Releases
main에 푸시하면 Actions(`빌드와 시험`)가 봇 시험과 내보내기를 하고, 커밋 메시지에 `[release]`가 있으면 Releases에 올림. 문서만 바꾼 푸시는 빌드하지 않음 — `[release]`를 붙였어도 건너뜀(12/25에 있었던 일. 12/30에는 코드를 `[skip ci]`로 먼저 올리고 기록만 `[release]`로 올려 또 겪음 → 판 이름을 바꾼 것과 `[release]`는 한 푸시에, 올린 뒤 실행 목록에 새 번호가 생겼는지 볼 것). 그럴 때는 직접 돌림: `gh api -X POST 'repos/{owner}/{repo}/actions/workflows/build.yml/dispatches' -f ref=main -F 'inputs[release]=true'`(저장소 폴더 안에서). 만드는 중이라 시험이 아직 통과하지 못하는 것을 올릴 때는 맨 위 커밋 메시지에 `[skip ci]`. 시험판 이름은 워크플로의 `STAGE`·`STAGE_TITLE`(묶음 파일 이름·태그·제목), 안내 글은 `.github/release_notes.md`·`.github/README_PLAYTEST.txt`.

## 봇과 도구 `tests/` · `tools/`
`tests/autotest.gd` 봇. `tests/visual/`(`crowd_view.gd` 병종·동작별 사진과 삼각형 수, `doll_view.gd` 한신 몸, `look_view.gd` 병사 · 장수 · 말의 새 모습, `fx_view.gd` 싸움 효과, `heads_view.gd` 초상이 있는 사람들의 머리를 한 장에, `arms_view.gd` 무기를 쥔 모습과 말 위의 몸짓) — `godot --path . --script tests/visual/crowd_view.gd -- --out 폴더`. `tools/bot_runs.sh`(여러 판 + 요약), `tools/fetch_templates.py`(내보내기 틀 Windows·Linux만), `tools/gen_audio.py`(효과음 합성, `more`를 주면 12/23에 더한 말발굽·동전만, `air`를 주면 비·바람만, `storm`을 주면 큰 바람·나무 꺾임·술독·뿔나팔만, `grand`를 주면 강물·불길 소리만), `tools/music/`(음악 — 지도 「천하」·형양의 지도 「대치」·싸움 「출진」·결전 「해하」·「개선」·초의 노래: `pieces.py` 악보 → `render.py`가 MuseScore General 음원으로 연주 → `assets/audio/music/*.ogg`·`loops.json`. 필요: `apt-get install -y fluidsynth musescore-general-soundfont ffmpeg`).

## 클라우드 환경 메모
- 클라우드 환경(운영자의 개인 환경)에 12/16 에셋 사이트를 허용 목록에 넣음: quaternius.com, api.polyhaven.com, dl.polyhaven.org, ambientcg.com, opengameart.org, kenney.nl. 단 kenney.nl은 사이트 쪽이 자동 접속에 403을 줌.
- 이 세션에서 막힌 것: git 태그 푸시, 원격 갈래 지우기, Releases 만들기(API가 "이 세션 종류에서는 허용되지 않음"). 그래서 보관은 갈래로(`archive/handol-prototype`), 실행 파일은 **GitHub Actions가 빌드해 Releases에 올림**(워크플로 파일 푸시는 됨). 12/16 권한 시험에 쓴 `ci-permission-test` 갈래는 지울 수 없어 남아 있음(운영자가 GitHub에서 지우면 됨).
- Godot: https://github.com/godotengine/godot/releases 에서 `Godot_v4.7.2-stable_linux.x86_64.zip`.
- Forward+ 화면 사진: `apt-get install -y mesa-vulkan-drivers`(소프트웨어 Vulkan, llvmpipe) 뒤 `xvfb-run -a -s "-screen 0 960x540x24" godot --path . --resolution 960x540 ...` — 12/16 그림자·SSAO·볼류메트릭 안개까지 그려지는 것을 확인. 느리니 `--fixed-fps 10`, 낮은 해상도, 장면 바로 가기 옵션을 씀. 실제 fps는 여기서 잴 수 없음.
- 12/22 얼굴·목소리를 만들 때 AI 모델을 받으려고 huggingface.co와 그 내려받기 주소를 허용 목록에 넣음(운영자 승인). 모델은 저장소에 넣지 않음(만드는 법은 `tools/ai/README.md`).
- 섞인 소리를 재려면 `xvfb-run ... godot --path . --fixed-fps 6 --write-movie 폴더/o.png -- --autotest --no3d ...` → `폴더/o.wav`(그림 파일은 지움). 12/22에 이 방법으로 소리 깨짐을 찾아 고침.
- 뒤에서 여러 일을 함께 돌릴 때(12/25): `nice`는 `setsid`로 띄운 묶음끼리는 듣지 않음(리눅스 autogroup). 급한 일(녹음)에는 `echo -5 > /proc/<pid>/autogroup`, 시험에는 `echo 15 > …` — 이렇게 하니 녹음이 두 배로 빨라짐.
- 소리 장치가 없어 ALSA 오류가 찍히는 것은 무시(`tools/bot_summary.py`도 이 줄은 빼고 셈).
- 12/16 확인: Actions의 GITHUB_TOKEN(`contents: write`)으로 태그와 Releases를 만들 수 있음(빌드 3 → `m2-build-3`, 이 세션에서 직접은 막힘). 빌드 한 번 약 14분(시험까지, 12/26 빌드 27). 같은 갈래에 새로 푸시하면 돌던 빌드는 취소됨. 내보내기 틀은 공식 .tpz에서 범위 요청으로 필요한 파일만 받음(약 10초).
- 사진용 `--stand x,z`(12/30): 영웅과 동료를 그 자리에 세움. 강 한가운데는 `--campaign field --bed --stand 1,-22`.
