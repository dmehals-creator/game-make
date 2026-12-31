# 코드 지도 — 화면과 이야기(화면 전환 · 그림자극 · 초상 · 목소리 · 소리 · 기록첩)

절을 찾아 그 절만 읽을 것: `grep -n "^## " docs/code/screen.md`. 고친 규칙과 새로 알아낸 함정은 여기에 적음(CLAUDE.md에는 적지 않음).

## 화면 전환과 시험 옵션 `src/main.gd`
`src/main.gd` 화면 전환(제목 → 천하 지도 ↔ 전투 → 결과, 또는 제목 → 영웅 고르기 → 정형 전투), 멈춤. 시험 옵션: `--jump title|settings|album|eras|select|battle|special|pause|results|map|prologue`(서장은 `--beat 말번호`), `--shot 경로 --shot-frames N`, `--autotest [--seed N] [--shots 폴더]`, 전투 안 `--phase hold|flags|chase`, `--cam x,y,z,tx,ty,tz`, `--phase win`(이긴 뒤 백성이 맞는 장면)·`--phase view`(하늘에서 본 지휘 화면). 지도: `--act N`(그 막의 판), `--map-wide`(온 천하를 한눈에), `--map-look x,z --map-zoom N`(그 자리), `--seed N`(새 판), `--map-sel 땅id`, `--map-dlg event|event:<id>|attack|move|scheme|recruit|reward|chronicle|menu|defend|end|pick|cycle|pickcycle|build|facility|join|found|persuade|report|news|fx|roster|endmonth|visit|side`(`join`·`found`·`roster`·`persuade`는 `--join 사람id`, `persuade`는 `--won 0`·`--asker 사람id`도; `recruit`에 `--join id,id`를 주면 그 사람들이 포로로 나옴), `reward|trade|scheme|meet|met`도(계략 종류 `--kind counter|supply|song|bait|north|…`, 기연 `--meet <기연id> [--pick 번호 --won 1|0]`, 지도에 열린 기연 `--open 기연id,…`), 키운 도시 사진 `--map-sel 땅id --map-fac farm,farm,market… --map-wall N --map-pop N`, `--map-months N`, `--map-zoom N`, 커진 나라 `--map-people 명수 --map-nums 돈,곡식,병사`. 형양은 `--scenario xingyang`을 함께 주고 `--map-dlg mind|lords|fief|finale|raid|special|sight`(명물 `--sight 땅id`, 이름난 싸움 `--special anyi|jingxing|lixia|weishui|sishui|sishui_xy`, 무르익은 판 `--rich`). 이름난 싸움의 전투만 `--jump special --special anyi --scenario xingyang`. 전투 `--phase ult`(눈매 띠), `--phase council`(작전 회의), `--ratio N`(적 ÷ 우리 힘, 1이 맞수)·`--sung`(고향 노래를 들은 적)·`--trapped`(유인에 걸린 적)·`--sky clear|rain|mist|snow|sand|dusk`(날씨)·`--relics 사람id:보물id,…`, `--allies id,id`(함께 나갈 동료, `none`이면 혼자), `--phase ally --ally-k N --ally-t 초`(동료 필살기 사진). 지도 싸움 본보기 `--campaign field|siege|ambush|defend`(`--autotest`·`--jump battle`과 함께), 적장 `--leader 이름`, 그 땅의 이름·명물·지키던 나라로 `--at 땅id`(예: `--campaign siege --at chenggao --leader 항우` — 없는 id를 주면 말없이 진창이 됨, 회계는 `kuaiji`). 왕복 시험 `--autotest --trip --seed N [--merit N]`(공을 N으로 두고 성장 효과까지). 이긴 뒤 다시 하기 `--autotest --again N`. 입체 그림 끄기 `--no3d`(소리 녹음용). 봇 사진 하나만 `--shots 폴더 --shots-want 이름`(`07_melee --shots-after 초`는 그 뒤 처음으로 적에게 둘러싸여 크게 베는 순간).

## 가리킨 칸(12/31, M4-9)
처음 화면 쪽의 단추도 가리키면 바탕이 먹빛이 됨. 글을 따로 얹은 칸(해 고르기 · 열전)은 `screens.gd`의 `_paper(칸)`으로 종이빛을 지킬 것. 지도 쪽은 `map_screen.gd`의 `_laid`(map.md). 점검은 `-- --autotest --dialogs --album-only`(처음 화면들, 15초)와 `dlg_*`.

## 막사의 말(12/26)
두 사람이 주고받는 몇 마디는 `tools/ai/voices_talks.py` 한 곳에 글·조건·연기 지시를 적음 → `python3 tools/ai/voices_src.py`가 `data/voices.json`과 `data/talks.json`을 만듦. 언제 나오는지·효과는 `src/strategy/talks.gd`, 아래 띠의 화면은 `src/ui/camp_talk.gd`(`map_screen.gd`의 `_camp_talk`이 `_pump` 끝에서 부름), 싸움에는 `cfg.close`로 넘어감. 보기 `--jump map --map-dlg talk --talk drunk`. 근거는 history.md 24절.

## 서장과 막 사이(그림자극) `src/story/`
`src/story/` 서장(그림자극). 막 사이는 `between.gd`. `xingyang.gd` 유방의 한 해(형양 시나리오를 처음 시작할 때, `main.gd`의 `PROLOGUES`·`seen_key`), `bigwind.gd` 형양을 이긴 판의 끝맺음(시나리오 자료의 `epilogue` → `map_screen.gd`의 신호 `epilogue` → `main.gd`가 틀고 지도로 돌아와 기록 창, 시험 `--prologue --era xingyang_end`), `tiptoe.gd` 한중을 이긴 판의 끝맺음(`--era hanzhong_end`, 한신·소하가 없는 판에서는 그 말을 뺌). 기록 창의 「이어지는 이야기」는 시나리오 자료의 `next` → 신호 `to_next`(지닌 보물은 `Encounters.pack`·`unpack`으로 따라감 — 이긴 판의 기록 창이 `Game.settings.bags[다음 시대]`에 적고 `main.gd`의 `start_campaign`이 읽음). 그림자극은 60fps가 아니어도 되니 사진은 `--jump prologue --era … --beat 말번호 --shot … --shot-frames 20,60`. `prologue.gd` 말 순서 `BEATS`와 장면마다 `_set_이름`(인형·소품 놓기)·`_act_이름`(움직임), 새 이야기를 처음 시작할 때 한 번(`Game.settings.seen_prologue`), 끝나면 `done`. `cut.gd` 납작한 도형 오리기(버드나무·말·수레·집·성문), 셰이더 셋(인형 `shade`·종이 막 `screen`·먹 테두리 `frame`). 생성형 AI 그림 없음.

- 손과 소매(12/29에 고침): 그림자 인형의 소매 · 붓 · 손에 든 것은 꼭 `_limb(인형, "arm"|"elbow"|"hand"|"neck"|"head", "l"|"r")`에 달 것. 옛 관절(`d.j`)은 뼈보다 팔이 길어, 거기에 달면 팔을 굽힐 때마다 손이 소매 속으로 숨었다 나왔다 함. 확인은 `tests/shadow_check.tscn`(장면마다 손이 소매 끝 밖에 있는지, `문제 0`).

## 인물 그림 `portrait.gd`
`src/ui/portrait.gd` 인물 그림(FACE·BUST·EYES, 눈 깜박임·입, `data/portraits.json`의 얼굴 자리) · `battle_faces.gd` 싸움 화면의 얼굴·자막·띠.

## 말하는 입
`data/lips.json`(인물 → 말 → 1초에 25번, 두 글자 = 벌림·모양, `tools/ai/voice/lips.py`가 녹음과 글을 맞춰 만듦) → `Game.voice_mouth()` → `portrait.gd` → `portrait.gdshaderinc`의 `mouth_at`(입술 자리 `lips`는 `tools/ai/mouth_marks.py`). 녹음을 바꾸면 lips.py를 다시 돌려야 함(people_check가 길이를 견줌).

## 목소리
`Game.voice(인물, 말 이름, 우선순위)` → `assets/voice/<인물>/<말>.ogg`를 틀고 글을 돌려줌(파일이 없으면 글만). 글은 `data/voices.json`(원본 `tools/ai/voices_src.py`, 연기 지시 `tools/ai/acting.py`). 만드는 법은 `tools/ai/README.md`. 형양의 대사와 새 사람의 목소리 주문은 `tools/ai/voices_xingyang.py`에 따로 있고 `voices_src.py`·`acting.py`가 합쳐 읽음(`MOOD` = 말의 기분을 손으로 정함).

## 목소리 고르기(12/23~24)
1차 견본에서 장량·번쾌만 골라졌고 나머지 여섯은 다시(까닭: 상황에 맞는 연기 부족, 우락부락한 장수는 걸걸하게·항우와 번쾌는 용맹하게·노인은 노인 목소리로). 본 목소리의 견본 글에는 느낌표·웃음을 넣지 말고 '평소에 하는 말'을 쓸 것(싸움 글을 읽히면 300Hz대로 새된 소리가 됨). 재는 자와 알아낸 것은 `tools/ai/README.md`. 남자 대사는 `tools/ai/voice/man.py`로 여자처럼 들리지 않는지 꼭 잴 것(12/25).

## 효과음
`tools/mix_sfx.py`(CC0 녹음을 섞음, 묶음은 CREDITS.md) → `assets/audio/sfx/`. 같은 이름에 `_1`·`_2`…를 붙이면 `Game.sfx(이름)`이 섞어 냄. 전장 소음은 `Game.din(0~1)`(싸움이 커질수록 커짐), 패드 떨림은 `Game.add_shake`, 칼 가는 쪽으로 화면이 밀리는 것은 `battle.gd`의 `cam_hit(방향, 세기, 당김)`.

## 보물 그림(12/31, M4-9) `src/ui/relic_art.gd` ← `tools/blender/relics.py`
열여덟 가지를 블렌더에서 코드로 빚고 빛을 비춘 뒤 먹선과 번진 물감을 얹은 그림(`assets/relics/<이름>.webp`, 640×640, 생성형 AI 그림 아님). 다시 빚기: `python tools/blender/relics.py [이름,…] [--draft]`(파이썬 3.13 · bpy 5.3.1, 한 점에 20초쯤 · 임시 폴더 `RELIC_TMP`) → `godot --import`. 새긴 글자의 글꼴은 굵기를 고정한 것이어야 함(`RELIC_FONT` — 블렌더는 가변 글꼴의 굵기를 못 고름, `fontTools.varLib.instancer`로 700을 뽑아 씀). `.import`에서 **밉맵을 켤 것**(작은 칸에서 자글거림). 게임에서는 `RelicArt.make(이름, 크기)`만 부름.

## 일기토의 화면(12/31, M4-9) `src/battle/duel_show.gd`
맞서는 화면(찢어진 종이 두 장 `versus.gdshader`) · 위의 두 얼굴과 붓으로 그은 기세 · 고리 · 눈매 두 줄(`brush_band.gdshader`의 `mirror`가 오른쪽 띠를 뒤집음) · 보물이 제 몫을 할 때의 한 줄. 글과 그림을 그리는 손은 `hud.gd`의 것을 빌림. 부르는 창(`draw_ask`)이 차지한 자리는 `duel.panel`에 적어 두고, 동료의 이름표가 그 위에 겹치지 않게 비킴(`hud.gd`의 `_draw_ally_tags`).

## 임금 고르기(12/31, M4-8) `src/ui/lords_view.gd`
해를 고른 다음의 화면(`Screens.show_lords`, 사진 `--jump eras --lords --era hanzhong --lord chu`). 마우스가 **지나가기만 해서는 고른 임금이 바뀌지 않음**(오른쪽 단추로 가는 길에 바뀌던 흠). 첫 누름은 고르기, 두 번째 누름이나 오른쪽 단추가 시작. 하던 이야기가 있는 임금의 카드를 누르면 「이어 하기 · 처음부터」로 옮겨 가고, 물러나기(B · Esc)는 단추 → 카드 → 시대 고르기. 가운데의 작은 지도가 남는 높이를 채우므로 글이 길어도 「돌아가기」가 밀려나지 않음(`dialog_check`의 `_throne`이 잼).

다른 임금의 판에서는 녹음한 말의 글자막을 `Game.retold`(`Lords.retell`)가 그 임금에게 맞게 바꾸어 담. 소리는 유방의 판 그대로라, 글이 바뀐 말은 소리를 내지 않음.

## 기록첩 `src/core/album.gd`
기록첩 `src/core/album.gd`(정적 함수만, `user://album.cfg` — 판을 넘어 남는 사람·갈림길·기연·보물·협공·판의 이름. 저절로 저장할 때 `sync`, 판이 끝나면 `finish`, 협공은 `mark("duos", id)`. 시험·사진은 `Album.live = false`로 파일에 쓰지 않음), 펼친 책 화면 `src/ui/album_view.gd`(처음 화면의 「기록첩」, `--jump album`). 판의 끝 창은 `map_screen.gd`의 `_dlg_end`(`--map-dlg end [--how victory|defeat|timeout]`), 이 판에서 새로 적힌 것은 `World.fresh`, 직접 이긴 수 등은 `World.stats`.

## 오토로드 Game `src/core/game.gd`
`src/core/game.gd`(오토로드 Game): 색·글꼴, 낱말을 지키는 줄바꿈 `_keep_words`(모든 Label·RichTextLabel에 저절로), 입력 지도(키보드·마우스·패드), 멈칫·느린 화면·흔들림, 효과음·음악(장면 이름 → 곡 파일 `MUSIC_FILES`, 같은 파일이면 다시 틀지 않음), F3 화면 속도, 설정(user://settings.cfg: 피·흔들림·소리·목소리 크기·난이도·전체 화면·그림 품질·카메라 빠르기), 그림 품질 `fit_view(화면, 세로 점 수, 환경, 풀)`·느리면 낮추기 `_speed_tick`(시험 옵션이 있으면 재지 않고 전체 화면도 안 함, 사진은 `--quality 1|2|3`), `Game.quit()`(소리를 먼저 멈추고 끝냄 — `get_tree().quit()`을 직접 쓰지 말 것).
