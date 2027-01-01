# 코드 지도 — 천하 지도(규칙 · 막 · 사건 · 계략 · 패왕의 군대)

절을 찾아 그 절만 읽을 것: `grep -n "^## " docs/code/map.md`. 고친 규칙과 새로 알아낸 함정은 여기에 적음(CLAUDE.md에는 적지 않음).

## 천하 지도의 규칙과 화면 `src/strategy/`
`src/strategy/` 천하 지도. 상태는 `world.gd`(World: 땅·길·세력·장수·사건 대기·연대기·저장 `save`/`load_slot`, 한국어 조사 `i_ga`·`eul`·`eun`·`wa`·`ro`), 지도의 곡은 `main.gd`의 `TUNES`, 규칙은 정적 함수: `rules.gd`(시설 짓기·수입·가을걷이·징병·객사 손님, 수치 상수 — 12/19 방침을 없앰, 저장 형식 3) · `battle_calc.gd`(맡기기 싸움 셈·운·승산 `odds`·직접 싸움 설정 `prepare_direct`/결과 `apply_direct`·공과 성장 `_merit`·한신 성장 표 `HERO_PERKS`) · `orders.gd`(명령과 안 되는 까닭, 벗이 가면 등용이 잘 되는 `BONDS`) · `events.gd`(역사 사건·갈림길) · `ai.gd`(적 세력) · `turn.gd`(한 달: `end_month` → 쳐들어옴 `defend` → `finish_month`, 충성·배신, 미리 알리는 다음 달 `ahead` — 여기 적은 일은 꼭 일어나야 함, 모의 시험이 확인). 그림 `map_view.gd`(3D 지도를 SubViewport에 그리고 그 위에 이름표·시설 칸·쪽지를 얹음, 도시로 다가가기 `focus`·물러나기 `overview`, 달 넘김 때 도시 들르기 `tour`, 쪽지 `note`·완공 도장 `stamp`), 화면 `map_screen.gd`(흐름 `_pump`: 쪽지를 보여 주는 `_after_fx` → 이번 달 소식 `_dlg_news` → 새 동료 `_dlg_join` → 사건. 짓기 `_dlg_build`, 인재 명부 `_dlg_roster`, 찾은 장면 `_dlg_found`, 등용 설득 `_dlg_persuade`, 창에서 차례로 말하기 `_say_all`(창을 닫으면 그침), 대화창·고르기 모드·키보드/패드 땅 고르기 `_cycle`(입력 `map_prev`·`map_next`·`map_end`, 온 천하 ↔ 앞줄 `map_wide` = M · 오른쪽 막대 누르기, 지도 밀기 `pan_*` = WASD · 오른쪽 막대 — 화면이 `view.can_pan`으로 켜고 끔. 작은 지도 자리 위에는 아무것도 겹쳐 놓지 말 것: 말풍선이 덮어 눌리지 않던 적이 있음)·`resume_battle`·시험용 `demo`/`trip_direct`). 시나리오 `data/scenarios/hanzhong.json`. `Game.world`·`Game.battle_setup`(지도 → 전투 설정).

## 계략과 기연 `plots.gd` · `encounters.gd`
`src/strategy/plots.gd` 12/23에 더한 계략(반간·군량 끊기·고향 노래·유인·북쪽을 가리킨다, 적이 우리에게 쓰는 것도) · `encounters.gd` 기연과 보물(자료 `data/encounters.json` — `treasures`·`meets`, 지도에 奇 표시, 싸움에 주는 힘은 `battle.gd`의 `relic_perk`·`any_perk`), 보물 그림 `src/ui/relic_art.gd`(`assets/relics/*.webp`, 빚는 도구는 screen.md). **달 번호는 음수**(`World.key` = 해×12+달, 기원전): 없는 값을 0으로 두고 `w.now()`와 견주지 말 것(`Plots.NEVER`를 씀).

## 나라를 한눈에(12/31, M4-9) `terrain.gdshader` · `map_view.gd`
- 나라의 색은 세 자료(`data/realm.json` · `data/scenarios/old/hanzhong.json` · `xingyang.json`)에 **같은 값**으로. 색을 바꾸거나 나라를 더하면 모든 짝의 ΔE2000이 20 위, 색약인 눈으로도 11 위인지 잴 것(12/31까지 하남과 제가 5.2로 거의 같은 색이었음). 옛 저장의 색은 `World.from_dict`가 지금 자료로 덮음.
- 땅 물들이기 `_terr_prepare`(칸마다 가까운 땅) → `_territory`(그림 한 장) → 셰이더의 `territory · rim`(두 나라의 색을 맞댄 경계 띠). 큰 나라 이름은 `_name_lands`가 도시와 이름표를 비켜 자리를 잡고, 강과 산의 이름이 거기를 비킴(`_lay_names`). 왼쪽 목록 `_draw_legend`, 누르면 그 나라만 밝게(`_pick_nation`). 오른쪽 칸의 색 띠는 `map_screen.gd`의 `_nation_band`.
- **나라의 색으로 글씨를 쓸 때는 `Game.on_paper(색)`**(밝은 제 · 은의 색을 종이 위에서 읽히게 진하게), 그 색 바탕 위의 글씨는 `Game.over(색)`. 짧은 나라 이름은 `w.nick(id)`.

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

## 다른 임금의 판(12/31, M4-8) `lords.gd` · `realm_view.gd` · `src/ui/lords_view.gd`
- `Lords.on(w)` = 유방이 아닌 판. 자료 `data/lords.json`: 해마다 `lords`(임금마다 `tag · line · good · bad · hard · posts · with · purse · lands · steps · intro · last · truth · events`), 함께 겪는 `events`, 원전의 물결 `tides`, 화친 `envoy`. `World.new_game(해, 씨, 임금)`이 이야기의 땅과 사람 위에 이것을 얹음(`Lords.scene`). 저장 자리는 `slot`↔`of_slot`, 유방은 예전 자리 그대로.
- 물결 `_tides`: 땅의 임자와 이웃이 역사 그대로일 때만 흐르고, 우리 땅이면 저절로 바뀌는 대신 군사가 옴. **물결의 글에 나오는 「한」은 진짜 한나라** — 유방의 판에 맞춘 글을 우리 임금의 말로 바꾸는 `tongue`를 여기에 쓰면 「조의 대장군 한신」이 됨(12/31에 고침). `tongue`는 기연 · 사연 · 장수의 말에만.
- 사건의 새 효과: `levy · truce · yield · stat · thin · revive · bait`(`Lords.effect`). 고르는 글의 숫자와 효과의 숫자는 `lords_check`가 견주므로 한쪽만 고치면 걸림.
- 기욺 `_tilt`(스물두 곳을 여섯 달), 제후의 이반 `_rift`(항우의 판 — 60에 하나씩, 85에 모두), 화친 `envoy · break_truce`.
- 직접 싸울 사람: `_fronts`(치러 갈 때) · `_defenders`(지킬 때) — 이름난 영웅이 없으면 무력 60부터의 대장(`Heroes.can_front`).

## 겨루어 얻는 사람(12/31, M4-8) `contest.gd` · `contest_view.gd`
- 규칙 `contest.gd`(자료 `data/contest.json` — 사람마다 잘 듣는 말과 싫어하는 말, 주고받는 말): `kind`(일기토 · 설전 · 겨루지 않음), `plan`(누가 어느 방향으로, 이길 몫), `Match`(합마다 저울). 이길 몫은 `BattleCalc.duel_odds` 하나로 셈하고, 창의 말과 실제가 같은지는 `contest_check`가 봄. 사람을 더하면 말과 방향도 함께 적을 것(없으면 시험이 걸림). 세 번 겨루어 못 얻으면(`LAST`) `depart`가 다른 나라로 보냄.
- **직접 하는 설전은 `Contest.Talk`**(12/31 M4-9, 여섯 마디): 상대의 말 하나에 답 셋(`ANSWER`: 理→志 · 利→理 · 志→利). 겉말 `now.word`와 속뜻 `now.real`이 다를 수 있고, 나선 사람이나 책사의 지략이 높으면 낯빛(`now.face`)으로 속이 보임. 마음 `heart`가 1에 닿으면 이김, 여섯 마디가 끝나면 짐. 이기는 몫을 고치는 곳은 `START · HIT · MISS · TOOL`, 고친 뒤에는 `contest_check`의 「직접 하는 설전」 줄에서 잘 읽음 .60~.95 · 가끔 잘못 읽음 .35~.80 · 아무렇게나 .2 아래인지 볼 것. 맡기는 설전만 예전의 `Match`.
- 설전의 말은 `tools/debate_data.py`에서 고치고 돌려 `data/debate.json`을 만듦(json을 바로 고치지 말 것). 근거는 history.md 34절.
- **이길 몫을 숫자로 보이지 말 것**: `weigh`(화면의 말) · `weigh_said`(책사의 말). 운영자가 「확률 표시가 있으니 쉬운 것 같다」고 함.
- 화면 `contest_view.gd`: 손님 창 · 등용 창 아래에 `offer`로 붙음. 겨루는 동안 `live()`, 끝나고 저절로 닫힐 때까지(`STAY`) `closing()`. 말을 몰고 나가는 일기토는 `cfg.trial` → `battle.gd`의 `end_trial` → `back`.
- 이름나지 않은 손님은 `guests_view.hush`가 창 없이 겨루게 하고 쪽지로 알림.

## 보물(12/31, M4-8) `gifts.gd` · `gifts_view.gd`
곳간 `w.vault`(저장하는 칸), 건네기 `give`, 돌려받기 `take`, 떠난 사람의 보물 거두기 `keepsake`(사람이 죽거나 떠나는 곳을 새로 만들면 여기도 부를 것 — `battle_calc · orders · events`에서 부름). 붙은 능력은 `c.gifts[보물]`에 적어 두었다가 돌려받을 때 그만큼 뺌. 말은 `line`(인연 있는 말 → 임금의 말 → 어울리는 말 → 보통 말). 자료는 `data/encounters.json`의 `treasures`(`fit · glad · own`)와 `gifts`. 일기토와 설전에서 하는 일은 보물 창에 한 줄로 나옴(`gifts_view.uses` — `bout.gd`의 `GEAR`와 `data/debate.json`의 `tools`에서 읽음). 기연의 `key`는 녹음 이름, `not`은 그 기연이 열리지 않는 임금(홍문의 옥결은 항우에게 열리지 않음).

## 적의 장수를 성마다(12/31, M4-9) `garrison.gd`
- `open`(판을 열 때)과 `month`(달마다 몇 사람씩)가 앞줄에 많이 · 도읍에 그다음 · 뒤의 성에 하나씩 나누어 세움(`wants`). 한 성에 많아야 일곱. 임금과 지략 85부터의 책사는 도읍을 떠나지 않고, 우리 사람 · 패왕의 본군 · 묶인 사람은 건드리지 않음. 주사위 없음.
- 사람이 성보다 적은 나라의 남는 성은 `warden`(「○○ 수비대장」), 밖에서 치러 오는 이름 없는 군사는 `vanguard`(「○○군 선봉장」). 사람을 새 나라에 넣거나 땅의 임자를 바꾸는 규칙을 만들면 `lords_check --part seat`를 돌려 볼 것(장수 없는 성 · 몰린 성을 셈).

## 잦은 침입과 낌새(12/31, M4-8) `raids.gd`
- **임금들의 판에서 적이 정말 오게 하는 것**(M4-9): ① 싸우는 나라가 하나도 없이 석 달이 조용하면 이웃이 싸움을 걸어옴(`Lords._pick_fight`, 206년의 항우가 아홉 달을 그렇게 지냈음) ② 앞줄 한 성으로 모자라면 제 땅만 밟고 두 걸음 안의 성에서 군사와 가장 나은 장수를 모음(`gather · STEPS`) ③ 우리가 훨씬 크면 문턱을 낮춰 얇은 데를 찌름(`BIG · DARE`) ④ 노린 땅이 차 있으면 옆의 얇은 땅으로 길을 틂(`swerve`) — 어디로 틀지도 미리 보임(`turning`) ⑤ 우리보다 작은 나라는 쌓인 금으로 달마다 군사를 모음(`AI._levy`). 가만히 두어도 한 해에 세 번 넘게 오는지는 `lords_check --part raid`(시험 이름 `lords_raid`).
- **굳은 마음 `o.bent`**(1/1, M4-11): `lull`(돌려보낸 것은 치지 않는, 큰 군사가 정말 온 지 몇 달)이 `pace`를 넘으면 `due` → `scout`의 문턱이 `floor_of`까지 내려가고 `ripen`이 군사의 수를 보지 않음. 모자라면 `muster`가 금으로 모음. 그때의 `enough`는 「돌아서는 수」가 아니라 `_safe`(싸움을 굴려 본 「넉넉히 막는 수」)이므로 말을 새로 쓸 때 `bent`를 꼭 갈라 쓸 것. 얼마나 오는지는 `strategy_sim.gd --big`(「침입 N달」은 약탈까지 친 수라 이것으로 보면 속음).
- 낌새 `w.omens` = `{by, from, to, with, need, made, rushed?, ask}`. 달 끝에 `ripen`이 다시 재어 모자라면 `w.incoming`에 넣고, `enough(w, 낌새)`만큼 찼으면 돌아섬. **화면이 말하는 「군사 얼마면 오지 못한다」가 참말이어야 함** — `lords_check`가 두 갈래로 돌려 봄(500명 위로 맞춘 수). `ask`는 알려 준 수: 달이 열릴 때 `pledge`가 새로 세고, 그 뒤로는 줄기만 함(12/31에 봇이 6,000을 채운 뒤 곁의 땅을 빼앗자 적이 불어나 그대로 쳐들어와 진 것을 보고 고침). 「노린다」는 **낌새에만** 쓰는 말이고, 책사의 말(`Advice.on_land · on_move · on_attack · must_keep · helper`)도 `enough`와 같은 셈을 씀. 둘째 길은 `Raids.other`로만 물을 것(그 성을 빼앗았으면 빈 것).
- 약탈 `raid`는 땅과 군사를 바꾸지 않음. 두 길로 온 싸움의 둘째 군사는 `a.with` → `_scene_setup`의 `cfg.with` → `war.gd`의 마지막 물결.
- 패왕의 본군과 이야기가 부르는 싸움(`Events.strike`)은 이 규칙을 거치지 않음.

## 소식 창과 쪽지(12/31, M4-8) `map_screen.gd`
- 연대기 한 줄의 종류(`kind`) 가운데 `BIG_NEWS`만 「이번 달 소식」 창을 엶. **작은 소식은 `omen`(나쁜) · `luck`(좋은)** — `_small_news`가 왼쪽 위에 몇 초 띄움. 새 소식을 더할 때 꼭 눌러야 할 일이 아니면 이 둘을 쓸 것.
- 창이나 쪽지로 이미 본 줄은 `_known`에 적어 소식 창을 또 열지 않음(막는 싸움은 `_defend`가 적음). 맡겨 지켜 낸 싸움은 `_held`가 쪽지로.
- 지도의 단추는 가리키면 바탕이 먹빛, 글이 종이빛으로 바뀜. **글을 따로 얹은 단추**(이름 아래 작은 글씨 · 설전의 답)는 얹은 글의 색이 따라 바뀌지 않으므로 `_laid(단추)`로 밝은 종이를 줄 것(12/31: 「출병 · 이동」과 설전의 답이 가리키면 먹 위의 먹이 되어 안 읽혔음). `dialog_check`의 `_dim`이 모든 창의 단추를 봄.
- 얼굴과 말이 잠깐 뜨는 것(`_toast_say` · `gv._tell`)은 모두 `_float_say`로 띄울 것: 안의 칸 하나라도 마우스를 받으면 그 밑의 단추가 몇 초 동안 눌리지 않음(12/31까지 그랬음). 창이 열리면 아래 띠로 내려가고, 창이 띠까지 크면 창 밑에 깔림(`_say_tuck`).
- 소식 창이 왜 열렸는지는 `--why`가 기록에 찍음. 꼭 눌러야 하는 수는 `tests/long_run.gd --calm`으로 잼.
- 사람이 많은 나라에서는 출병 창이 1080을 넘칠 수 있어 `_squeeze`가 사람 칸을 넘친 만큼 낮춤. 창을 새로 만들면 `--dialogs --lord all`로도 볼 것.

## 민심 올리기(12/29, M4-4)
`rules.gd`의 `RELIEF_*`(곡식 풀기 +15, 80까지, 할 일 하나, 한 땅에 한 달에 한 번) → `orders.gd`의 `can_relief`·`relief`, 맡긴 땅은 태수가 40 아래에서 스스로(`auto_relief`, 곡식이 석 달 치 넘게 남을 때만). 달 번호가 음수라 `p.fed`의 없는 값은 `Plots.NEVER`.

## 성을 치고 지키는 싸움과 잇기(12/29, M4-4)
출병할 때 그 땅의 성벽 `wall`이 있으면 공성(`battle_calc.gd`의 `prepare_direct`가 `wall`·`inside`를 넘김 — `inside`는 그 성에 우리 사람이나 밀정이 있음). 결과의 `opened`(어느 길로 열었나)에 따라 성벽이 덜 상하고(`OPEN_COST`), `duel`은 복기 글에, 맡긴 싸움의 일기토는 `bout()`(무예 `BRAVE` 84부터).

**준비(1/1, M4-11)**: 적이 갖춘 것은 `BattleCalc.prep_seed`(땅 · 나라 · 떠난 곳 · 달)로 정해져 출병 · 침입 창(`_prep_line`)과 싸움터가 같은 답. 값은 싸움이 끝나 돌아올 때 `result.spent`를 `BattleCalc.pay`가 냄 — 도중에 그만두어 맡기면 들지 않음. 금 · 곡식은 `cfg.purse`로 넘어가 모자라면 고를 수 없음.

## 땅이 많아도 손이 덜 가게(12/27)
옆 칸은 앞줄만(`Rules.is_front`), 뒤쪽 땅은 태수에게(`auto_new`), 남는 군사는 저절로 앞으로(`Rules.forward`, 모이는 땅 `w.flags["rally"]`), 장수 없는 뒤쪽이 공격받으면 태수가 막음(`map_screen.gd`의 `_govern_defend`), 잃으면 지는 땅에는 늘 `KEY_KEEP`. 인구가 받칠 수 있는 군사 `HOST_PER_POP`, 여러 해 싸움의 살림 `war_years`.

## 패왕의 군대(12/26)
`src/strategy/hegemon.gd`(정적 규칙: 끌림 `pulls`·걸음·지침·밑지침·팽월의 유격 `raid`·거짓 봉화·제후의 약속 `promise`·해하 `finale`) + `hegemon_view.gd`(지도 화면의 눈금·창). 상태는 `World.chu_army`(저절로 저장됨). **주사위가 없음**: 화면이 "다음 달 패왕은 …"이라 한 것은 꼭 그대로 일어나야 하고 모의 시험이 확인함. 지침은 늘 밑지침 이상(`Hegemon.settle`). 패왕이 소식 맨 위에서 하는 말은 `Hegemon.speak(w, 누구, 말 이름)`. 난이도는 `World.level`(지도 화면이 설정에서 넣음, 저장하지 않음)이고 지침이 쌓이는 빠르기 `Hegemon.WEAR`에 들음 — 재기는 모의 시험의 `--level 0|1|2`.

## 저장 여러 개(12/31, M4-9) `saves.gd` · `src/ui/saves_view.gd`
자리마다 파일 하나(`user://saves/`): 손으로 한 것 `hand_1…40`(옛 `save1…`도 같은 목록에), 달마다 저절로 `auto_<판>`, 덮여 사라질 뻔한 판 `kept_<판>`, 지난 달들 `past_…`(목록에 안 보임). 목록은 판을 세우지 않고 적힌 것만 읽으며(`peek`), 깨진 파일은 건너뜀. 저장 칸을 더하면 옛 저장 열아홉(`tests/saves/`)이 이어지는지 `sim_saves`로. 사진 `--map-dlg save|load`, 처음 화면의 것은 `--jump saves`.

## 진 판에서 되돌아가기(12/26)
저절로 저장은 `World.save_month()`(지금 달 + `past_<시대>_<달>` 열두 달 치, 뒤의 달은 치움), 되돌아갈 달은 `World.past(몇 달)`(같은 씨앗의 판만), 단추는 `map_screen.gd`의 `_end_backs`(판이 끝난 창)와 `_menu`(「지난달로 되돌아가기」) → 신호 `back_to` → `main.gd`. 다음에 해 볼 것은 `src/strategy/lessons.gd`(`w.stats`의 `raids`·`s_<계략>`·`starve`·`b_wall`·`direct`를 봄 — 새 규칙을 만들면 여기에도 한 줄).

## 이름난 싸움(12/26)
`src/strategy/special.gd`: 시나리오의 `special` 목록을 보고 출병 창의 단추와 전투 설정을 바꿈(`find`·`dress`). 전투 설정의 새 열쇠 — `classic`(지도에서 들어온 정형 배수진) · `backs`(적의 등 뒤에서) · `half`(강을 반쯤 건넌 적) · `cards`(앞 이야기) · `sky` · `open`(그 땅이 잠깐 비어 있어야 열림). 해하 결전은 `src/battle/story_hanxia.gd`(네 마디 CLASH·DRAW·SHUT·CRUSH) + `hanxia_field.gd`, 두 군대는 `hegemon_view.gd`의 `finale_setup`.

## 땅의 명물(12/26)
자료 `provinces.<땅>.sight`(name·seal·model·text·quote·effect) → 힘은 `rules.gd`의 `sight_v`·`sight_sum`, 모습은 `src/map3d/sight.gd`(땅 서른에 하나씩, 자리 `SPOTS`, 거기 서는 사람은 `_person` → `Sight.stood` → `city.gd`의 `_sight_folk`), 이름표와 다가가는 카메라는 `map_view.gd`의 `_draw_sight`·`look_sight`, 창은 `map_screen.gd`의 `_dlg_sight`. 싸움터에서도 보임: `src/battle/vista.gd`(먼 성 · 성벽 너머의 거리 · 명물, `Battlefield.scape`로 넘겨줌 — 자리 `PLACE`·`BESIDE`, 나무와 풀이 비켜 설 자리 `spots`, 여는 그림이 처음 비출 곳 `shot`). 보기 `--jump battle --campaign siege --vista palace --shot 경로 --shot-frames 6,24,44`(이름은 모두 `Sight.SPOTS`, 물이나 단처럼 낮은 것은 `vista.gd`의 `LOW`에 넣을 것).

## 먼 길 · 성장 · 항복 · 상대의 꾀(1/1, M4-12) `orders.gd` · `growth.gd` · `events.gd` · `intrigue.gd`
- `Orders.trip_months` 달 수, `travel` 떠나기(상태 `away` + `dest`), 닿는 것은 `turn.gd`. 길 떠난 벼슬아치는 자리를 지킨 채 그 힘만 쉰다(`Court.sync`가 `travelers`를 봄 — 안 보면 벼슬이 지워진다).
- 능력은 꼭 `Growth.by_merit` · `learn` · `lift`로만 올린다(바로 더하면 끝 값 98 · 항우 110을 넘는다). 보물 몫을 뺀 제 힘은 `Gifts.bare`. 옛 저장은 `settle`이 한 번 줄인다.
- `Events.faction_join`은 충성 85가 넘거나 `whole`일 때만 통째로 온다. 나머지는 `_split`.
- `Intrigue.month`는 `w.roll`만 쓴다(같은 씨면 같은 판). 벌어지는 꾀는 `w.flags["_intrigue"]`에 있어 저장에 담긴다.
- 책사와 임금의 달마다 한마디: `map_screen.gd` `_month_words`(무엇을) · `_words_tick`(창이 다 닫히고 조용할 때). `advice.gd`는 `Game`을 쓰면 안 된다 — `--script` 시험(rules_check)에 자동 불러오기가 없어 읽히지 않는다.
- 고른 답에 `"play": 이름`이 있으면 짧은 그림자극(`interlude` → `between.gd` PLAYS). 이미 본 것은 `Game.settings.seen`을 보고 바로 지도로.

## 강물(1/1, M4-12) `src/map3d/water.gdshader` · `terrain.gd`
강마다의 흙빛은 `terrain.gd`의 `SILT` 표 → 꼭짓점 색(황토 · 굽이 · 너비). 싸움터의 `sight.gd`도 같은 셰이더를 쓰므로 꼭짓점 색이 없는 면을 넣을 때는 흙빛을 꼭 줄 것.
