# game-make — 초한지 액션 시뮬레이션 RPG 인수인계

기준일 2026-12-23(M3-3 평가 7 → M3-4 — 싸움에 전략, 무게 있는 목소리, 기연과 계략). Claude Code가 이 저장소에서 일을 시작할 때마다 읽습니다.

## 1. 무엇인가
- 초한지(기원전 209~202년)를 배경으로 한 액션 시뮬레이션 RPG. 언젠가 스팀 출시. 가제 **배수진 (BACK TO THE RIVER)**.
- 12/16 운영자 결정: 구조는 A(장수를 직접 조작하는 전장 액션 + 부대 지휘 + 지도). 주인공은 고를 수 있고 고른 영웅의 이야기로 진행 — 「열전」(한신·항우·유방·우희)과 시대를 넘은 영웅의 '만약' 시나리오 「천하영웅전」(을지문덕·이순신·계백·척준경·관우·제갈량·여포·사마의·한니발 + 백기·곽거병·악비·조운·일본 장수 넷). 임진왜란 침략 장수는 넣지 않음. 자세한 표는 design.md 2절.
- 12/16 M2 평가(다시 하고 싶은 정도 8, 손맛 8·전장 8·화면 6·효과음 6·배경음악 1·그래픽 2) 뒤 운영자 결정: **천하 지도(한 턴 = 한 달: 내정·등용·계략·배신·갈림길) + 싸움은 직접 하거나 맡기기**, 첫 시나리오 **기원전 206년 한중**(design.md 0-1절), 음악은 후보를 들어 보고 고름. 그래픽·음악이 가장 낮아 먼저 올림.
- 12/19 M3 평가(다시 하고 싶은 정도 7, 손맛 6·전장 6·화면 4 — "내정이 직관적이지 않고 진행이 느리다, 변화가 안 느껴진다, 등용하는 맛을 모르겠다") 뒤 운영자 결정: **시설 짓기 + 모이는 동료**(2~3번에 나눠 올림), 까닭은 '한 달 넘기는 데 손이 많이 감'. 점수가 내려간 것은 "좀 더 노력하라는 의미". M3-2 = 시설·소식 한 장·인재 명부.
- 12/22 M3-2 평가(다시 하고 싶은 정도 7, 손맛 7·전장 6·화면 6·내정 4 — 가장 짜릿 "인재 등용", 가장 답답 "캐릭터 얼굴이 없어서 갑갑함, 더빙도 있었으면", "도시가 개발되는 게 보이지 않음") 뒤 운영자 결정: **얼굴은 AI 붓그림, 더빙은 AI 목소리로 대사까지**(둘 다 스팀에 밝힘 — docs/AI_DISCLOSURE.md). 승인은 얼굴·목소리에만 해당, 도시·지도·음악에는 AI를 쓰지 않음. M3-3 = 얼굴·목소리·3D로 자라는 도시 + 직접 싸울 때 곁에서 싸우는 동료와 저마다의 필살기 + 한신의 젊은 날을 그린 서장(그림자극).
- 12/23 M3-3 평가(다시 하고 싶은 정도 7, 손맛 6·전장 7·화면 7·내정 8·얼굴 10·**목소리 2**, "직접 싸우면 너무 쉬움" — 가장 짜릿 "부장장수와 같이 필살기 공격", 가장 답답 "실제 전투에서 전략이 없음") — 목소리: 무게·감정·초상에 맞는 나이·늘 같은 목소리·자연스러운 입 모양과 억양. 내정: 명부 스크롤 튐, 한꺼번에 포상(할 일 안 씀), 곡식 사고팔기, 반간계와 기연 더. M3-4 = 부대·진형·비책·지휘 시점으로 싸우는 전투 + 새 목소리(VoxCPM2, 대사마다 연기 지시) + 입 모양 표 + 기연 15·보물 8·새 계략 5.
- **최상위 기준은 운영자가 승인한 개발 지시서 [docs/DEV_PROMPT.md](docs/DEV_PROMPT.md)** 입니다(12/16 "새 개발 바로 시작"). 단계(M0~M5), 품질 점검표, 보고 형식, 지킬 것이 모두 거기 있습니다.
- 지금 어디까지 했는지는 [docs/PROGRESS.md](docs/PROGRESS.md), 설계는 [docs/design.md](docs/design.md), 고증은 [docs/history.md](docs/history.md).

## 2. 운영자
- 한국 직장인. 퇴근 후 30분~1시간. 파이널 판타지 6의 "자라는 캐릭터·좋은 이야기·모이는 동료", 실시간 액션을 좋아하고 일일·출석·시즌 같은 숙제를 싫어함.
- 개발자가 아님. 쉬운 한국어로 짧게 알리고, 결정은 선택지 2~3개와 추천 하나. 붙여 넣을 코드를 주지 않고 Claude가 직접 고쳐 올림. 실행 파일은 압축만 풀면 되게(Godot 편집기를 열게 하지 않음).
- 한돌 시험판 평가(11/28 → 12/16): "몇 번 해 봤는데 다시 하고 싶다는 느낌이 별로 없었다." → 초기화하고 초한지로 새로 시작.

## 3. 지킬 것
- 다른 게임의 이름·인물·그림·음악·지도·화면 모습과 현대 초한지 작품(소설·만화·드라마·영화)의 문장·설정·그림을 베끼지 않음. 원전(『사기』·『한서』)과 고사성어는 자유롭게.
- 운영자 개인 정보를 외부 요청에 넣지 않음. 비밀값을 코드에 넣지 않음.
- 게임 파일은 이 저장소에만(운영자의 다른 저장소와 섞지 않음).
- **이 저장소는 공개(public)입니다.** 운영자의 다른 저장소 이름, 개인 정보, 비공개 링크를 문서·코드·커밋 메시지에 쓰지 않습니다.
- 에셋은 출처·라이선스를 CREDITS.md에, 생성형 AI로 만든 것은 운영자 승인 뒤 docs/AI_DISCLOSURE.md에.
- 확인하지 못한 것은 확인 못 했다고 씀.

## 4. 클라우드 환경 메모 (12/16 확인)
- 클라우드 환경(운영자의 개인 환경)에 12/16 에셋 사이트를 허용 목록에 넣음: quaternius.com, api.polyhaven.com, dl.polyhaven.org, ambientcg.com, opengameart.org, kenney.nl. 단 kenney.nl은 사이트 쪽이 자동 접속에 403을 줌.
- 이 세션에서 막힌 것: git 태그 푸시, 원격 갈래 지우기, Releases 만들기(API가 "이 세션 종류에서는 허용되지 않음"). 그래서 보관은 갈래로(`archive/handol-prototype`), 실행 파일은 **GitHub Actions가 빌드해 Releases에 올림**(워크플로 파일 푸시는 됨). 12/16 권한 시험에 쓴 `ci-permission-test` 갈래는 지울 수 없어 남아 있음(운영자가 GitHub에서 지우면 됨).
- Godot: https://github.com/godotengine/godot/releases 에서 `Godot_v4.7.2-stable_linux.x86_64.zip`.
- Forward+ 화면 사진: `apt-get install -y mesa-vulkan-drivers`(소프트웨어 Vulkan, llvmpipe) 뒤 `xvfb-run -a -s "-screen 0 960x540x24" godot --path . --resolution 960x540 ...` — 12/16 그림자·SSAO·볼류메트릭 안개까지 그려지는 것을 확인. 느리니 `--fixed-fps 10`, 낮은 해상도, 장면 바로 가기 옵션을 씀. 실제 fps는 여기서 잴 수 없음.
- 12/22 얼굴·목소리를 만들 때 AI 모델을 받으려고 huggingface.co와 그 내려받기 주소를 허용 목록에 넣음(운영자 승인). 모델은 저장소에 넣지 않음(만드는 법은 `tools/ai/README.md`).
- 섞인 소리를 재려면 `xvfb-run ... godot --path . --fixed-fps 6 --write-movie 폴더/o.png -- --autotest --no3d ...` → `폴더/o.wav`(그림 파일은 지움). 12/22에 이 방법으로 소리 깨짐을 찾아 고침.
- 소리 장치가 없어 ALSA 오류가 찍히는 것은 무시(`tools/bot_summary.py`도 이 줄은 빼고 셈).
- 12/16 확인: Actions의 GITHUB_TOKEN(`contents: write`)으로 태그와 Releases를 만들 수 있음(빌드 3 → `m2-build-3`, 이 세션에서 직접은 막힘). 빌드 한 번 약 3분(봇 3판은 동시에). 같은 갈래에 새로 푸시하면 돌던 빌드는 취소됨. 내보내기 틀은 공식 .tpz에서 범위 요청으로 필요한 파일만 받음(약 10초).

## 5. 코드 지도
- `src/main.gd` 화면 전환(제목 → 천하 지도 ↔ 전투 → 결과, 또는 제목 → 영웅 고르기 → 정형 전투), 멈춤. 시험 옵션: `--jump title|select|battle|pause|results|map|prologue`(서장은 `--beat 말번호`), `--shot 경로 --shot-frames N`, `--autotest [--seed N] [--shots 폴더]`, 전투 안 `--phase hold|flags|chase`, `--cam x,y,z,tx,ty,tz`. 지도: `--seed N`(새 판), `--map-sel 땅id`, `--map-dlg event|event:<id>|attack|move|scheme|recruit|reward|chronicle|menu|defend|end|pick|cycle|pickcycle|build|facility|join|found|persuade|report|news|fx|roster|endmonth|visit|side`(`join`·`found`·`roster`·`persuade`는 `--join 사람id`, `persuade`는 `--won 0`·`--asker 사람id`도; `recruit`에 `--join id,id`를 주면 그 사람들이 포로로 나옴), `reward|trade|scheme|meet|met`도(계략 종류 `--kind counter|supply|song|bait|north|…`, 기연 `--meet <기연id> [--pick 번호 --won 1|0]`, 지도에 열린 기연 `--open 기연id,…`), 키운 도시 사진 `--map-sel 땅id --map-fac farm,farm,market… --map-wall N --map-pop N`, `--map-months N`, `--map-zoom N`, 커진 나라 `--map-people 명수 --map-nums 돈,곡식,병사`. 전투 `--phase ult`(눈매 띠), `--phase council`(작전 회의), `--ratio N`(적 ÷ 우리 힘, 1이 맞수)·`--sung`(고향 노래를 들은 적)·`--trapped`(유인에 걸린 적)·`--relics 사람id:보물id,…`, `--allies id,id`(함께 나갈 동료, `none`이면 혼자), `--phase ally --ally-k N --ally-t 초`(동료 필살기 사진). 지도 싸움 본보기 `--campaign field|siege|ambush|defend`(`--autotest`·`--jump battle`과 함께), 적장 `--leader 이름`. 왕복 시험 `--autotest --trip --seed N [--merit N]`(공을 N으로 두고 성장 효과까지). 이긴 뒤 다시 하기 `--autotest --again N`. 입체 그림 끄기 `--no3d`(소리 녹음용). 봇 사진 하나만 `--shots 폴더 --shots-want 이름`(`07_melee --shots-after 초`는 그 뒤 처음으로 적에게 둘러싸여 크게 베는 순간).
- `src/strategy/` 천하 지도. 상태는 `world.gd`(World: 땅·길·세력·장수·사건 대기·연대기·저장 `save`/`load_slot`, 한국어 조사 `i_ga`·`eul`·`eun`·`wa`·`ro`), 규칙은 정적 함수: `rules.gd`(시설 짓기·수입·가을걷이·징병·객사 손님, 수치 상수 — 12/19 방침을 없앰, 저장 형식 2) · `battle_calc.gd`(맡기기 싸움 셈·운·승산 `odds`·직접 싸움 설정 `prepare_direct`/결과 `apply_direct`·공과 성장 `_merit`·한신 성장 표 `HERO_PERKS`) · `orders.gd`(명령과 안 되는 까닭, 벗이 가면 등용이 잘 되는 `BONDS`) · `events.gd`(역사 사건·갈림길) · `ai.gd`(적 세력) · `turn.gd`(한 달: `end_month` → 쳐들어옴 `defend` → `finish_month`, 충성·배신, 미리 알리는 다음 달 `ahead` — 여기 적은 일은 꼭 일어나야 함, 모의 시험이 확인). 그림 `map_view.gd`(3D 지도를 SubViewport에 그리고 그 위에 이름표·시설 칸·쪽지를 얹음, 도시로 다가가기 `focus`·물러나기 `overview`, 달 넘김 때 도시 들르기 `tour`, 쪽지 `note`·완공 도장 `stamp`), 화면 `map_screen.gd`(흐름 `_pump`: 쪽지를 보여 주는 `_after_fx` → 이번 달 소식 `_dlg_news` → 새 동료 `_dlg_join` → 사건. 짓기 `_dlg_build`, 인재 명부 `_dlg_roster`, 찾은 장면 `_dlg_found`, 등용 설득 `_dlg_persuade`, 창에서 차례로 말하기 `_say_all`(창을 닫으면 그침), 대화창·고르기 모드·키보드/패드 땅 고르기 `_cycle`(입력 `map_prev`·`map_next`·`map_end`)·`resume_battle`·시험용 `demo`/`trip_direct`). 시나리오 `data/scenarios/hanzhong.json`. `Game.world`·`Game.battle_setup`(지도 → 전투 설정).
- `src/strategy/plots.gd` 12/23에 더한 계략(반간·군량 끊기·고향 노래·유인·북쪽을 가리킨다, 적이 우리에게 쓰는 것도) · `encounters.gd` 기연과 보물(자료 `data/encounters.json` — `treasures`·`meets`, 지도에 奇 표시, 싸움에 주는 힘은 `battle.gd`의 `relic_perk`·`any_perk`), 보물 그림 `src/ui/relic_art.gd`(코드로 그림). **달 번호는 음수**(`World.key` = 해×12+달, 기원전): 없는 값을 0으로 두고 `w.now()`와 견주지 말 것(`Plots.NEVER`를 씀).
- `src/story/` 서장(그림자극). `prologue.gd` 말 순서 `BEATS`와 장면마다 `_set_이름`(인형·소품 놓기)·`_act_이름`(움직임), 새 이야기를 처음 시작할 때 한 번(`Game.settings.seen_prologue`), 끝나면 `done`. `cut.gd` 납작한 도형 오리기(버드나무·말·수레·집·성문), 셰이더 셋(인형 `shade`·종이 막 `screen`·먹 테두리 `frame`). 생성형 AI 그림 없음.
- `src/map3d/` 3D 천하 지도. `terrain.gd`(시나리오 자료의 산줄기·강·길 → 땅 높낮이, 숲, 물) · `kit.gd`(집·성벽·망루·논밭을 면으로 쌓는 재료) · `city.gd`(땅의 시설·성벽·인구·민심을 보고 지은 만큼 도시를 세움, 크기 등급 `grade`, 짓는 모습 `show_build`) · 셰이더(계절·눈은 전역 변수 `map_month`, `map_post` 먹선, `folk` 오가는 사람).
- `src/ui/portrait.gd` 인물 그림(FACE·BUST·EYES, 눈 깜박임·입, `data/portraits.json`의 얼굴 자리) · `battle_faces.gd` 싸움 화면의 얼굴·자막·띠.
- 말하는 입: `data/lips.json`(인물 → 말 → 1초에 25번, 두 글자 = 벌림·모양, `tools/ai/voice/lips.py`가 녹음과 글을 맞춰 만듦) → `Game.voice_mouth()` → `portrait.gd` → `portrait.gdshaderinc`의 `mouth_at`(입술 자리 `lips`는 `tools/ai/mouth_marks.py`). 녹음을 바꾸면 lips.py를 다시 돌려야 함(people_check가 길이를 견줌).
- 목소리: `Game.voice(인물, 말 이름, 우선순위)` → `assets/voice/<인물>/<말>.ogg`를 틀고 글을 돌려줌(파일이 없으면 글만). 글은 `data/voices.json`(원본 `tools/ai/voices_src.py`, 연기 지시 `tools/ai/acting.py`). 만드는 법은 `tools/ai/README.md`.
- 목소리 고르기(12/23~24): 1차 견본에서 장량·번쾌만 골라졌고 나머지 여섯은 다시(까닭: 상황에 맞는 연기 부족, 우락부락한 장수는 걸걸하게·항우와 번쾌는 용맹하게·노인은 노인 목소리로). 본 목소리의 견본 글에는 느낌표·웃음을 넣지 말고 '평소에 하는 말'을 쓸 것(싸움 글을 읽히면 300Hz대로 새된 소리가 됨). 재는 자와 알아낸 것은 `tools/ai/README.md`.
- 효과음: `tools/mix_sfx.py`(CC0 녹음을 섞음, 묶음은 CREDITS.md) → `assets/audio/sfx/`. 같은 이름에 `_1`·`_2`…를 붙이면 `Game.sfx(이름)`이 섞어 냄. 전장 소음은 `Game.din(0~1)`(싸움이 커질수록 커짐), 패드 떨림은 `Game.add_shake`.
- `src/core/game.gd`(오토로드 Game): 색·글꼴, 낱말을 지키는 줄바꿈 `_keep_words`(모든 Label·RichTextLabel에 저절로), 입력 지도(키보드·마우스·패드), 멈칫·느린 화면·흔들림, 효과음·음악(장면 이름 → 곡 파일 `MUSIC_FILES`, 같은 파일이면 다시 틀지 않음), F3 화면 속도, 설정(user://settings.cfg: 피·흔들림·소리·목소리 크기·난이도), `Game.quit()`(소리를 먼저 멈추고 끝냄 — `get_tree().quit()`을 직접 쓰지 말 것).
- **지도 싸움은 부대 싸움(12/23)**: `src/battle/war.gd`(군대 세우기·적의 물결 셋·작전 회의(진형 셋·비책 넷)·비책 쓰기·적장 작전 알림·홀로 싸우면 더 아픔·끝) · `army.gd`(부대 `Unit`과 명령 HOLD·MOVE·ATTACK·CHARGE·FOLLOW·BACK, 상성 기병>쇠뇌>보병>기병, 망치와 모루 `HAMMER`·옆을 친 보병 `FLANK_SHOCK`·달려오는 기병에 창 세우기 `reflex`, 전세 `tide`, 언덕) · `mind.gd`(적장의 버릇과 작전 flank·hill·hunt·assault·feint, 5초 전에 알림) · `command_view.gd`(Tab 하늘 시점과 작전 회의 화면). 셈의 바탕은 `crowd.gd`의 `ranks` 규칙(대열·흐트러짐·옆과 뒤). 정형 전투(`war == null`)는 옛 규칙 그대로.
- `src/battle/battle.gd` 전투 흐름(intro → hold → signal_ready → flags → chase → victory/defeat), 조군 증원·총공격, 한군 예비대, 쇠뇌(조군·한군), 주먹밥, 카메라, 등급. 지도 싸움이면 물결·남은 힘(`ROUT_AT`)·적장 버릇(`LEADER_STYLE`)·한신 성장(`_apply_perks`). 극병 긴 찌르기 `_thrust_tick`(붉은 띠 예고), 방패 막기 `_shield_blocks`. `battlefield.gd` 땅(Poly Haven 질감 4종 섞기)·풀 14,000포기·갈대·바위·나무·강·산 고리·진영·깃발, 전장 모양 `Battlefield.layout`(""·field·siege 성벽·ambush 산길·defend), `ground_at()` 땅 높이·`camp_wall()` 목책·성벽·벼랑. `crowd.gd` 군중(배열·공간 해시·분대·사기·MultiMesh — 종류마다 가까운/먼 두 벌, 카메라 26m 안은 고운 모델, 찌르기 자세 고정 `lock_t`·막기 `block`·달아날 곳 `rout_goal`). `companion.gd` 함께 나온 동료(스스로 싸움·기운·필살기 여섯 종류, 표 `data/skills.json`; 전투 쪽 함수는 `battle.gd`의 `call_ally`·`ally_*`, 병사가 동료를 노리는 것은 `crowd.gd`의 `ally_pos`·과녁 번호 -3부터, 카드는 `hud.gd`의 `_draw_allies`). `officer.gd` 적장(버릇 mixed·fierce·spear·guard, 막는 자세). 방패병은 1.5초 안에 두 번 막으면 세 번째에 뚫림(`_shield_blocks`), 대기술이 맞으면 느린 화면. `fx.gd` 튐·칼 궤적(붓 획, `trail(누구, …)`)·고리(한 붓 동그라미)·얼룩·예고 원·화살 비 — 셰이더는 `_sh(종류, 코드)`로 한 번만 만들 것.
- `src/hero/hero.gd` 한신 조작(행동 표 ACTIONS), `doll.gd` 한신 몸(뼈대 있는 사람 모델에 갑옷·관·망토·검). `src/ui/hud.gd`(직접 그림), `screens.gd`(제목·고르기·결과·멈춤).
- `src/render/mannequin.gd` 사람 모델(Quaternius UAL1·UAL2, CC0)을 읽어 옷·찰갑·관·무기를 코드로 입히고, 군중용 애니메이션을 그림 한 장(뼈 행렬)으로 굽기(`bake`, "A+B"는 두 동작 잇기). 병종 표 `CROWD_CLIPS`. `soldier.gdshader`가 그 그림으로 GPU에서 뼈를 움직임(INSTANCE_CUSTOM = 동작·진행·난수·편+번쩍임). 머리·얼굴은 픽셀마다(`body_pattern.gdshaderinc`의 `head_color`).
- `src/render/*.gdshader` 수묵 후처리(`ink_post`), 땅(`ground` 질감 섞기·바둑판 무늬 숨기기)·풀(`grass` 바람)·강·산·깃발·병사·몸(`body`). 화면 전체 후처리는 불투명 물체 뒤에 그려지므로 반투명 효과는 render_priority 10. 계단 현상은 SMAA로 없앰(MSAA를 켜면 후처리가 읽는 깊이·법선이 비어 먹선이 사라짐). 글자 굵기는 `FontVariation.variation_opentype`에 `name_to_tag("wght")`로 넣어야 먹음.
- `tests/autotest.gd` 봇. `tests/visual/`(`crowd_view.gd` 병종·동작별 사진과 삼각형 수, `doll_view.gd` 한신 몸, `fx_view.gd` 싸움 효과) — `godot --path . --script tests/visual/crowd_view.gd -- --out 폴더`. `tools/bot_runs.sh`(여러 판 + 요약), `tools/fetch_templates.py`(내보내기 틀 Windows·Linux만), `tools/gen_audio.py`(효과음 합성, `more`를 주면 12/23에 더한 말발굽·동전만), `tools/music/`(음악: `pieces.py` 악보 → `render.py`가 MuseScore General 음원으로 연주 → `assets/audio/music/*.ogg`·`loops.json`. 필요: `apt-get install -y fluidsynth musescore-general-soundfont ffmpeg`).

## 6. 시험·빌드 하는 법
- Godot 받기: https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip → 처음 한 번 `godot --headless --path . --editor --quit`(자원 가져오기).
- 봇 한 판: `godot --headless --path . --fixed-fps 60 -- --autotest --seed 1`(약 40초, 이기면 종료 코드 0). 30판: `tools/bot_runs.sh <godot> 30 4`(약 10분).
- 천하 지도 모의: `godot --headless --path . --script tests/strategy_sim.gd -- --bot history|smart|random --seeds 1-30`(30판 약 4초, 규칙 위반이 있으면 종료 코드 1). 지도↔싸움 왕복: `-- --autotest --trip --seed 1`(약 15초). 지도 싸움 한 판: `-- --autotest --seed 8 --campaign siege`(약 20초).
- 얼굴·목소리 자료 시험: `godot --headless --path . --script tests/people_check.gd`(대사마다 녹음, 초상마다 그림·밉맵, 시나리오 사람마다 얼굴·목소리). 서장이 끝까지 흐르는지: `godot --headless --path . --fixed-fps 60 -- --autotest --prologue`(얼굴·목소리·눈입 조각 가운데 못 찾은 것도 셈, 하나라도 있으면 종료 코드 1).
- 지도 창 시험: `godot --headless --path . --fixed-fps 60 -- --autotest --dialogs`(약 1분) — 창과 사건 88개를 작은 나라·큰 나라로 열어 1920×1080을 넘치는 것이 있으면 종료 코드 1. 장수를 늘어놓는 칸은 `map_screen.gd`의 `_chip_area(부모, 최대 높이, 기억할 이름)`를 써야 큰 나라에서 넘치지 않음.
- 새 그림·소리를 넣은 뒤에는 `godot --headless --path . --import`. 초상은 밉맵을 켜야 작은 칸에서 고르게 보임(`tools/ai/README.md`).
- 지도 화면 사진: `xvfb-run ... -- --jump map --seed 3 --map-dlg attack --shot 경로 --shot-frames 8`(한 장 약 2초). 전장 모양 사진: `-- --jump battle --campaign siege --phase hold --cam 0,13,20,0,3,-60 --shot 경로 --shot-frames 30`.
- 부대 싸움 난이도: `-- --autotest --bot plan|hint|solo|idle --campaign field|siege|ambush|defend --seed N [--fast] [--difficulty 0|1|2]`(plan = 몇 초마다 명령하는 봇, hint = 한신만 싸우다 화면이 짚어 주는 틈(E)만 침, solo = 명령 없이 한신만 싸움, `--fast`는 그림 없이 셈만, 한 판 약 40초). 맞수(`--ratio 1`)·보통에서 plan이 거의 이기고 solo는 자주 지는 것이 목표. 부대 싸움 볼거리 사진: `--shots 폴더 --shots-want 11_view|12_plan|13_hammer|14_duo|15_rescue|16_alone`(먼저 `--no3d`로 돌리면 "볼거리:" 줄에 때가 찍힘 → `--shots-after 초`를 주고 다시). 살펴볼 때 `--foe-hp`·`--foe-pow`·`--our-pow`·`--every`·`--form`. 부대 한 쌍만 붙이기: `--script tests/army_sim.gd -- --case hammer|cav_bow|…`.
- 창 시험은 셋으로 나눠 한꺼번에: `--dialogs --part 1/3`(명부만 `--roster-only`). 입 모양 그림: `--script tests/visual/mouth_view.gd -- --out 폴더 [--who id,id]`, 보물 그림 `tests/visual/relic_view.gd`, 병종은 `crowd_view.gd -- --kinds 3,4 [--lod]`.
- 화면 사진: `apt-get install -y mesa-vulkan-drivers xvfb` 뒤 `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 --fixed-fps 10 -- --autotest --seed 2 --shots 폴더`(한 판 15~20분), 한 장면만은 `-- --jump title --shot 경로`.
- 내보내기: `python3 tools/fetch_templates.py 4.7.2` 뒤 `godot --headless --path . --export-release "Windows Desktop" build/windows/BackToTheRiver.exe`(Linux는 "Linux").
- 내보낸 Windows 실행 파일 확인(12/23): `apt-get install -y --no-install-recommends wine64 wine` 뒤 `tools/win_check.sh 실행파일.exe 결과폴더`(약 1분) — Wine으로 서장 끝까지·지도↔싸움 왕복·처음 화면 사진. Releases에 올린 뒤 그 묶음을 받아 풀어 돌려 볼 것. 진짜 Windows는 아니라 화면 속도와 게임패드는 알 수 없음.
- Releases: main에 푸시하면 Actions(`빌드와 시험`)가 봇 시험과 내보내기를 하고, 커밋 메시지에 `[release]`가 있으면 Releases에 올림. 문서만 바꾼 푸시는 빌드하지 않음. 만드는 중이라 시험이 아직 통과하지 못하는 것을 올릴 때는 맨 위 커밋 메시지에 `[skip ci]`. 시험판 이름은 워크플로의 `STAGE`·`STAGE_TITLE`(묶음 파일 이름·태그·제목), 안내 글은 `.github/release_notes.md`·`.github/README_PLAYTEST.txt`.

## 7. 지난 시도
- 고대 한국풍 판타지 「한돌」(2026-11, 브라우저 시험판 3개 + Godot 실시간판): `archive/handol-prototype` 갈래. 실패 원인 다섯 가지는 DEV_PROMPT 1절. 거기서 다시 쓰는 것은 봇 자동 시험 방식과 글꼴을 넣는 방식뿐.
