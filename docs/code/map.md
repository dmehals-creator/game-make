# 코드 지도 — 천하 지도(규칙 · 막 · 사건 · 계략 · 패왕의 군대)

절을 찾아 그 절만 읽을 것: `grep -n "^## " docs/code/map.md`. 고친 규칙과 새로 알아낸 함정은 여기에 적음(CLAUDE.md에는 적지 않음).

## 천하 지도의 규칙과 화면 `src/strategy/`
`src/strategy/` 천하 지도. 상태는 `world.gd`(World: 땅·길·세력·장수·사건 대기·연대기·저장 `save`/`load_slot`, 한국어 조사 `i_ga`·`eul`·`eun`·`wa`·`ro`), 지도의 곡은 `main.gd`의 `TUNES`, 규칙은 정적 함수: `rules.gd`(시설 짓기·수입·가을걷이·징병·객사 손님, 수치 상수 — 12/19 방침을 없앰, 저장 형식 3) · `battle_calc.gd`(맡기기 싸움 셈·운·승산 `odds`·직접 싸움 설정 `prepare_direct`/결과 `apply_direct`·공과 성장 `_merit`·한신 성장 표 `HERO_PERKS`) · `orders.gd`(명령과 안 되는 까닭, 벗이 가면 등용이 잘 되는 `BONDS`) · `events.gd`(역사 사건·갈림길) · `ai.gd`(적 세력) · `turn.gd`(한 달: `end_month` → 쳐들어옴 `defend` → `finish_month`, 충성·배신, 미리 알리는 다음 달 `ahead` — 여기 적은 일은 꼭 일어나야 함, 모의 시험이 확인). 그림 `map_view.gd`(3D 지도를 SubViewport에 그리고 그 위에 이름표·시설 칸·쪽지를 얹음, 도시로 다가가기 `focus`·물러나기 `overview`, 달 넘김 때 도시 들르기 `tour`, 쪽지 `note`·완공 도장 `stamp`), 화면 `map_screen.gd`(흐름 `_pump`: 쪽지를 보여 주는 `_after_fx` → 이번 달 소식 `_dlg_news` → 새 동료 `_dlg_join` → 사건. 짓기 `_dlg_build`, 인재 명부 `_dlg_roster`, 찾은 장면 `_dlg_found`, 등용 설득 `_dlg_persuade`, 창에서 차례로 말하기 `_say_all`(창을 닫으면 그침), 대화창·고르기 모드·키보드/패드 땅 고르기 `_cycle`(입력 `map_prev`·`map_next`·`map_end`, 온 천하 ↔ 앞줄 `map_wide` = M · 오른쪽 막대 누르기, 지도 밀기 `pan_*` = WASD · 오른쪽 막대 — 화면이 `view.can_pan`으로 켜고 끔. 작은 지도 자리 위에는 아무것도 겹쳐 놓지 말 것: 말풍선이 덮어 눌리지 않던 적이 있음)·`resume_battle`·시험용 `demo`/`trip_direct`). 시나리오 `data/scenarios/hanzhong.json`. `Game.world`·`Game.battle_setup`(지도 → 전투 설정).

## 계략과 기연 `plots.gd` · `encounters.gd`
`src/strategy/plots.gd` 12/23에 더한 계략(반간·군량 끊기·고향 노래·유인·북쪽을 가리킨다, 적이 우리에게 쓰는 것도) · `encounters.gd` 기연과 보물(자료 `data/encounters.json` — `treasures`·`meets`, 지도에 奇 표시, 싸움에 주는 힘은 `battle.gd`의 `relic_perk`·`any_perk`), 보물 그림 `src/ui/relic_art.gd`(코드로 그림). **달 번호는 음수**(`World.key` = 해×12+달, 기원전): 없는 값을 0으로 두고 `w.now()`와 견주지 말 것(`Plots.NEVER`를 씀).

## 온 천하 한 장(12/27)
땅 서른 · 길 48 · 사람 48 · 세력 14 · 명물은 `data/realm.json` 한 곳에만 있고, 시나리오 `data/scenarios/hanzhong.json`(206, 1 · 2막)·`xingyang.json`(205, 3 · 4막)에는 시작할 때 누가 어디를 쥐는지와 사건만 있음(`World`가 합쳐 읽음). 모두 손으로 다듬은 것이라 `tools/map/`의 만드는 도구를 다시 돌리지 말고 자료를 바로 고칠 것(`json.dump(ensure_ascii=False, indent=1)`). `data/encounters.json`은 글자만 바꿀 것. 고르는 화면 `src/ui/eras.gd`(`LIST`, `--jump eras [--era xingyang]`), 저장 자리와 기록첩은 시대마다(`World.auto_slot`·`hand_slot`, `album.gd`의 `scen`). 옛 시험판(형식 2)의 저장은 옛 지도 `data/scenarios/old/`로 끝까지 이어 함(`World.old`).

## 막(幕, 12/27)
`src/strategy/acts.gd`(규칙: 1 관중으로 → 2 동쪽으로 → 3 형양 → 4 해하, `begin`·`march`·`waited`·`enter`) + `acts_view.gd`(막 띠 · 목표 칸 · 「동벌초」 창). 206에서 3막에 들면 `enter()`가 이야기의 자료를 `xingyang.json`으로 바꾸어 달고(`World.start_id`는 그대로, 사건의 날짜는 `World.shift`만큼 밀림) 땅과 사람은 지금 것을 둠. 막 사이의 그림자극은 `src/story/between.gd`(앞서 만든 장면을 이어 붙임, 없는 사람의 말은 뺌). 보기 `--jump map --act 3`, `--jump prologue --era act2|march|act3|act3_all|act3_wait [--gone hanxin]`.

## 사건의 자료
(`events.gd`): 조건 `cond`(on·from·until·flags·owns·`owns_any`{n,of}·`owns_lt`{n,of}·act·act_months·away_done·after …), 효과 `effects`(chu·gold·flag·act·`more`(기한을 열두 달처럼 늘림)·char_join·own·end …), 사건의 다른 열쇠 `alt`(못 일어나면 대신)·`silent`·`chained`·`repeat`·`taken`(막이 시작할 때 이미 이루어져 있으면 지나간 일로 침), 고르기의 `go`(모의 봇이 고름)·`history`, 글의 자리표 `{left}`(아직 남은 목표). 기한이 되면 끝내지 않고 「한 해를 더 싸운다 / 여기서 맺는다」를 물음(12/29). 사신처럼 떠난 사람(`away`)은 돌아오는 사건이 없어도 약속한 달에 돌아옴(`turn.gd`의 `_returns`).

## 벼슬과 책사(12/29, M4-4)
- `court.gd` 여섯 자리(책사 · 승상 · 대장군 · 어사대부 · 태복 · 치속내사 = `ORDER`·`SEATS`): 능력 하나로 재는 값 `worth`, 얻는 것 `gain`·`gain_text`, 나라에 드는 힘 `boon(w, 세력, 자리)`(**플레이어의 나라에만**). 내리고 거두는 데 할 일도 돈도 들지 않음. 처음 벼슬은 시나리오의 `posts`, 이야기에서 정해지는 벼슬과 떠난 사람의 빈자리는 `sync`(사건 뒤 · 달이 바뀔 때 · 싸움 뒤). 상태는 `w.posts`.
- `advice.gd` 책사의 귀띔: `plan(w)` 이번 달 할 만한 일 셋 `{s, text, why, label, do}`, `run`(바로 되는 것), `on_attack · on_land · on_build · on_recruit · on_scheme · on_reward · on_trade · on_move · on_defend` 연 창에 대한 한마디. 지략 `KEEN`(72)부터 셈을, `DEEP`(88)부터 보이지 않는 것(적의 대계 · 떠날 마음)을 말함. **주사위 `w.rng`를 건드리지 않음**(귀띔을 봤다고 결과가 달라지면 안 됨) · 화면을 부르지 않음.
- 화면 `court_view.gd`: 오른쪽 나라 칸의 벼슬 `seats`, 귀띔 `counsel`·`heed`, 창마다의 한 줄 `strip`·`tell`, 고르는 창 `dlg`. 책사가 있으면 창마다 86px이 더 들므로 스크롤의 높이는 `court.room(h)`로 잡을 것(안 하면 1080을 넘침 — `dlg_*` 시험이 잡음).
- 곁에 없는 사람은 말하지 않음: `Court.absent`·`mouth`. 사건의 말은 `events.gd`가 대신할 사람을 세우고, 글 속의 이름은 `{i:사람}`(조사까지 붙음), 떠나 있어도 편지로 말하는 것은 사건의 `"afar"`. 장량은 206년 11월까지 한(韓)에 가 있음(`hanzhong.json`의 `away`).
- 봇: `--bot counsel`은 귀띔대로만 함(지도 모의), 보기 `--posts fill|자리:사람,…`·`--map-dlg court [--seat 자리]`.

## 사람이 찾아오는 고을(12/30, M4-5) `guests.gd` · `tales.gd` · `guests_view.gd`
- 규칙 `guests.gd`(주사위 없음): 자료 `data/guests.json`을 시나리오에 합침(`Guests.dress`). 아직 안 온 사람의 처지(`status`) = `hidden`·`wander`·`free`·`offmap`(`HOPE`)과 `army`(싸움에서 눈에 띔)·`with`(벗이 오면 따라옴)·`guest`(와서 기다림). 뜻 `wishes`가 모두 차면 `due` → 달을 넘길 때 `welcome_all`, 한 달에 하나(글집이 있으면 둘). 벗이 오면 그 사람을 따르는 이는 `coming`에 적혀 다음 달에 옴(같은 달에 창 둘이 뜨지 않게).
- 앞에 뜨는 "다음 달에 온다"(`Turn.ahead`)는 꼭 맞아야 함 → `strategy_sim`이 달마다 견줌. 사건이 땅을 바꾸면 `reseat`로 다시 앉힘. 달 번호는 음수이니 "아직 없음"은 `Plots.NEVER`(-1이나 0을 쓰지 말 것).
- 결 `Rules.style`(땅의 `style`) · 큰 공사 `work`(온 나라에 결마다 하나) · 태수의 버릇 `Rules.gov_way`. 힘의 숫자는 `rules.gd`에 있고 창의 글은 자료에서.
- 사연 `tales.gd`: 누르지 않아도 되는 쪽지. 그대로 넘기면 다음 달 첫머리(`Tales.settle`)에 태수가 제 버릇대로 정함.
- 화면은 모두 `guests_view.gd`(지도 화면의 `m.gv`): 소문 줄 · 결의 도장 · 「누구를 부를까」(`callers`) · 손님 창(`dlg_guest`) · 사연 · 명부의 「천하의 사람」. 얼굴 그림이 없는 사람은 그림자로 보임(`portrait.gd`의 `_silhouette`) — 그림이 들어오면 저절로 바뀜.
- **누르는 수를 늘리지 않기**: 손님 창이나 새 동료 창에 그 달의 소식을 접어 넣음(`folds` · `_folded`, 닫을 때 `unfold`). 물음이 있는 손님 · 긴 이야기 · 배신은 접지 않음. 창의 높이가 1080을 넘기 쉬우니 고친 뒤 `--dialogs --only guest`.

## 민심 올리기(12/29, M4-4)
`rules.gd`의 `RELIEF_*`(곡식 풀기 +15, 80까지, 할 일 하나, 한 땅에 한 달에 한 번) → `orders.gd`의 `can_relief`·`relief`, 맡긴 땅은 태수가 40 아래에서 스스로(`auto_relief`, 곡식이 석 달 치 넘게 남을 때만). 달 번호가 음수라 `p.fed`의 없는 값은 `Plots.NEVER`.

## 성을 치고 지키는 싸움과 잇기(12/29, M4-4)
출병할 때 그 땅의 성벽 `wall`이 있으면 공성(`battle_calc.gd`의 `prepare_direct`가 `wall`·`inside`를 넘김 — `inside`는 그 성에 우리 사람이나 밀정이 있음). 결과의 `opened`(어느 길로 열었나)에 따라 성벽이 덜 상하고(`OPEN_COST`), `duel`은 복기 글에, 맡긴 싸움의 일기토는 `bout()`(무예 `BRAVE` 84부터).

## 땅이 많아도 손이 덜 가게(12/27)
옆 칸은 앞줄만(`Rules.is_front`), 뒤쪽 땅은 태수에게(`auto_new`), 남는 군사는 저절로 앞으로(`Rules.forward`, 모이는 땅 `w.flags["rally"]`), 장수 없는 뒤쪽이 공격받으면 태수가 막음(`map_screen.gd`의 `_govern_defend`), 잃으면 지는 땅에는 늘 `KEY_KEEP`. 인구가 받칠 수 있는 군사 `HOST_PER_POP`, 여러 해 싸움의 살림 `war_years`.

## 패왕의 군대(12/26)
`src/strategy/hegemon.gd`(정적 규칙: 끌림 `pulls`·걸음·지침·밑지침·팽월의 유격 `raid`·거짓 봉화·제후의 약속 `promise`·해하 `finale`) + `hegemon_view.gd`(지도 화면의 눈금·창). 상태는 `World.chu_army`(저절로 저장됨). **주사위가 없음**: 화면이 "다음 달 패왕은 …"이라 한 것은 꼭 그대로 일어나야 하고 모의 시험이 확인함. 지침은 늘 밑지침 이상(`Hegemon.settle`). 패왕이 소식 맨 위에서 하는 말은 `Hegemon.speak(w, 누구, 말 이름)`. 난이도는 `World.level`(지도 화면이 설정에서 넣음, 저장하지 않음)이고 지침이 쌓이는 빠르기 `Hegemon.WEAR`에 들음 — 재기는 모의 시험의 `--level 0|1|2`.

## 진 판에서 되돌아가기(12/26)
저절로 저장은 `World.save_month()`(지금 달 + `past_<시대>_<달>` 열두 달 치, 뒤의 달은 치움), 되돌아갈 달은 `World.past(몇 달)`(같은 씨앗의 판만), 단추는 `map_screen.gd`의 `_end_backs`(판이 끝난 창)와 `_menu`(「지난달로 되돌아가기」) → 신호 `back_to` → `main.gd`. 다음에 해 볼 것은 `src/strategy/lessons.gd`(`w.stats`의 `raids`·`s_<계략>`·`starve`·`b_wall`·`direct`를 봄 — 새 규칙을 만들면 여기에도 한 줄).

## 이름난 싸움(12/26)
`src/strategy/special.gd`: 시나리오의 `special` 목록을 보고 출병 창의 단추와 전투 설정을 바꿈(`find`·`dress`). 전투 설정의 새 열쇠 — `classic`(지도에서 들어온 정형 배수진) · `backs`(적의 등 뒤에서) · `half`(강을 반쯤 건넌 적) · `cards`(앞 이야기) · `sky` · `open`(그 땅이 잠깐 비어 있어야 열림). 해하 결전은 `src/battle/story_hanxia.gd`(네 마디 CLASH·DRAW·SHUT·CRUSH) + `hanxia_field.gd`, 두 군대는 `hegemon_view.gd`의 `finale_setup`.

## 땅의 명물(12/26)
자료 `provinces.<땅>.sight`(name·seal·model·text·quote·effect) → 힘은 `rules.gd`의 `sight_v`·`sight_sum`, 모습은 `src/map3d/sight.gd`(땅 서른에 하나씩, 자리 `SPOTS`, 거기 서는 사람은 `_person` → `Sight.stood` → `city.gd`의 `_sight_folk`), 이름표와 다가가는 카메라는 `map_view.gd`의 `_draw_sight`·`look_sight`, 창은 `map_screen.gd`의 `_dlg_sight`. 싸움터에서도 보임: `src/battle/vista.gd`(먼 성 · 성벽 너머의 거리 · 명물, `Battlefield.scape`로 넘겨줌 — 자리 `PLACE`·`BESIDE`, 나무와 풀이 비켜 설 자리 `spots`, 여는 그림이 처음 비출 곳 `shot`). 보기 `--jump battle --campaign siege --vista palace --shot 경로 --shot-frames 6,24,44`(이름은 모두 `Sight.SPOTS`, 물이나 단처럼 낮은 것은 `vista.gd`의 `LOW`에 넣을 것).
