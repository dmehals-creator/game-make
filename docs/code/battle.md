# 코드 지도 — 싸움(부대 · 책사 · 협공 · 대계 · 열전 · 영웅의 조작)

절을 찾아 그 절만 읽을 것: `grep -n "^## " docs/code/battle.md`. 고친 규칙과 새로 알아낸 함정은 여기에 적음(CLAUDE.md에는 적지 않음).

## 지도 싸움은 부대 싸움(12/23)
`src/battle/war.gd`(군대 세우기·적의 물결 셋·작전 회의(진형 셋·비책 넷)·비책 쓰기·적장 작전 알림·홀로 싸우면 더 아픔·끝·새 조작 귀띔 `lesson` — 해 본 것은 `Game.learned`·결과 화면의 복기 `review` — 사기를 꺾는 새 까닭을 만들면 `CAUSE`에 갈래를 적을 것) · `army.gd`(부대 `Unit`과 명령 HOLD·MOVE·ATTACK·CHARGE·FOLLOW·BACK, 상성 기병>쇠뇌>보병>기병, 망치와 모루 `HAMMER`·옆을 친 보병 `FLANK_SHOCK`·달려오는 기병에 창 세우기 `reflex`, 전세 `tide`, 언덕) · `mind.gd`(적장의 버릇과 작전 flank·hill·hunt·assault·feint, 5초 전에 알림) · `command_view.gd`(Tab 하늘 시점과 작전 회의 화면) · `weather.gd`(날씨 여섯 `SKY`: 빛·안개·내리는 것과 부대·비책에 곱하는 수. 어느 날씨일지는 `BattleCalc.sky(나라, 땅)`이 달과 땅으로 정함, 소리는 `Game.air`). 시작하는 자리는 `battle.gd`의 `line_up`(진형의 줄 속에 영웅이 묻히면 앞으로 나와 섬, 열전이 따로 세우면 그대로). 셈의 바탕은 `crowd.gd`의 `ranks` 규칙(대열·흐트러짐·옆과 뒤). 정형 전투(`war == null`)는 옛 규칙 그대로.

## 책사의 꾀(12/25)
`src/battle/wits.gd`: 책사(자료 `data/skills.json`의 `own`·`book`이 있는 사람)가 늘 지금 가장 알맞은 꾀 하나를 쥐고(`pick` → `_weigh`·`_worth`, 두 책사가 같은 꾀를 쥐지 않게 `_taken`), 부르는 단추로 씀(`take` → `land`). 지휘 화면 왼쪽 칸에서는 꾀와 과녁을 골라 씀(`on_unit` 되나·안 되는 까닭, `foretell` 어떤 결과, `grasp` → `battle.call_ally`; 화면은 `command_view.gd`의 `wit_*`). 적장 지략 70부터는 거짓 전령·헛소문(`_foe_tick`·`_trick_tick`, 다시 명령하면 바로잡힘). 책사는 칼 대신 제 성씨 깃발(`doll.gd`의 무기 "flag", `wit_flag.gdshader`, 글자 `companion.gd`의 `GLYPH`)을 들고 영웅 곁에 섬(`_stand`·"shoo"). 화면은 `hud.gd`의 `_draw_wits`(노린 부대의 붉은 도장)와 동료 카드. 공은 `deeds`·`undone`·`broke`. 새 꾀를 만들면 `war.gd`의 `CAUSE`, 대사 `w_<꾀>`(voices_src.py의 `WIT`), 기록 history.md 22절도 함께. 맡기기의 부장 힘은 `battle_calc.gd`의 `might`(무력과 지략 가운데 높은 쪽), 적의 지략은 `sharpest`.

## 끊기지 않는 화면(12/30, M4-5)
- 때릴 때의 멈춤은 온 세상(`Engine.time_scale`)이 아니라 때린 몸과 맞은 몸만(`battle.stop` · `held`). 온 세상을 늦추는 것은 필살기를 그 싸움에서 처음 쓸 때 · 받아치기 같은 큰 순간의 `slowmo`뿐. 새 필살기를 넣을 때 `Game.hitstop`을 되살리지 말 것.
- 처음 쓰는 효과 · 초상 · 목소리는 싸움을 여는 화면에서 미리 읽음(`fx.gd`의 데우기). 설정 화면에 「지난 싸움」의 가장 긴 끊김이 한 줄로 나옴.

## 화면이 바른말을 하게(12/30, M4-6 — 운영자의 싸움 영상을 보고)
- 전세 막대는 기세(`army.tide`)뿐이라 83명 대 247명에도 「밀고 있다」고 나왔다 → `hud.gd` `_tide_truth`가 남은 부대 · 병사 차이를 먼저 말한다(마지막 부대가 무너지면 기세와 상관없이 진다: `war.gd` `_check_end`).
- 부대가 놀 때의 쪽지 `war.nudge`(`_nudge_tick`): 대장 혼자 24m 넘게 앞섰거나 부대의 절반이 명령을 기다리면 「따르라」 단추를 띄운다. 배움 쪽지(`lesson`)와 같은 자리이고 `card()`가 고른다. 열전과 공성에서는 뜨지 않는다.
- 부대가 무너진 소식은 `hud.broke`(전세 띠 아래 작은 글씨, 잇달으면 한 줄로 묶음). 큰 붓글씨(`banner`)는 싸움의 고비에만.
- 병사들 속에 섞이면 영웅의 머리 위에 금빛 표시(`_draw_here`). 물보라는 `fx.spray` · `battle.gd` `_wade_tick`.
- 아래 줄의 크기는 `hud.gd`의 `ORDER_H` · `ORDER_PX` · `ORDER_A`.
- 공성의 안내(둘째 영상): 빗장을 드는 자리는 `siege.latch_spot(p)`(벽 위면 문루 곁, **마당이면 성문 안쪽** z −97.2 — 장수만)과 바닥의 붉은 원(`_spot_tick` · `spot.gdshader`). 목표 글은 층(zone)을 보고 정하고, 문이 열린 뒤에도 매 프레임 다시 적는다(항우가 물러나며 옛 목표를 되살리던 것). 성 밖이 비면(`_clear`) 고른 길의 병기가 `HASTE`로 나아가고 몇 초 뒤 걸리는지 적는다. 열린 뒤 충차는 `ASIDE`까지 비켜선다(문 앞에 서 있으면 싸움과 승리 장면을 가림). `tests/siege_spot.gd`가 지킨다.
- `hud._draw_marks`: 바로 곁(10m 안)의 표시는 화면 가장자리로 밀지 않는다(엉뚱한 데를 가리킴). 거리 대신 다른 말을 적으려면 `tag`.
- 가리는 것 비우기: 문짝 · 충차는 `near_cut` + `cut_wide 1`, 마당의 집은 무리 `homes`를 `_home_cut`이. 벽에 막힌 카메라는 당겨진 만큼 높이 오른다(`battle.gd` `_off_wall`).

## 협공(12/25)
`src/battle/duo.gd`(전투에서는 `battle.pair`): 동료의 필살기와 영웅의 대기술이 2.8초(`DUO_SEC`) 안에 이어지면 `battle.gd`의 `_duo` → `pair.go(누구)`. 영웅의 칼이 내려앉는 때에 맞춰 둘레가 날아가고(`_land`), 그 뒤는 `skills.json`의 갈래(type)마다 다름 — break 땅 가르기 `_split` · charge 말 떼 `_ride` · arrow 세 겹 화살 `_rain` · plan 꾀의 끈 `_pull`(→ `wits.gd`의 `press`) · rally 북 `_drums` · decoy 등 돌리기 `_turn`. 한 줄 풀이는 `skills.json`의 `_종류`·`duo`(`Companion.duo_text`, 싸움의 귀띔·명부·기록첩이 씀). 화면의 挾 도장은 `duo_cue`. 보기: `--allies 사람id --gauge 100 --link`(동료를 부를 때마다 기세를 채움)와 `--shots-list "c0.3,p0.7,p1.3"`(c = 동료를 부른 뒤, p = 협공이 불린 뒤 초).

## 떨쳐 내기(12/25)
`hero.gd`의 `can_burst`·"burst"(투지 `grit`, 넷 넘게 에워싸인 채 맞으면 세게 치기 단추가 바뀜), `battle.gd`의 `on_burst`·`_riposte`·`FURY`, 한꺼번에 덤비는 수 `crowd.gd`의 `duel_max`·`duel_gap`(난이도마다 battle.gd가 넣음), 칼을 든 병사 표시 `hud.gd`의 `_draw_strikes`. 재는 봇 `--bot mash --mash light|guard|burst|dodge --mash-sec 25`.

## 전투 흐름 `src/battle/battle.gd`
`src/battle/battle.gd` 전투 흐름(intro → hold → signal_ready → flags → chase → victory/defeat), 조군 증원·총공격, 한군 예비대, 쇠뇌(조군·한군), 주먹밥, 카메라, 등급. 지도 싸움이면 물결·남은 힘(`ROUT_AT`)·적장 버릇(`LEADER_STYLE`)·한신 성장(`_apply_perks`). 극병 긴 찌르기 `_thrust_tick`(붉은 띠 예고), 방패 막기 `_shield_blocks`. `battlefield.gd` 땅(Poly Haven 질감 4종 섞기)·풀 14,000포기·갈대·바위·나무·강·산 고리·진영·깃발, 전장 모양 `Battlefield.layout`(""·field·siege 성벽·ambush 산길·defend), `ground_at()` 땅 높이·`camp_wall()` 목책·성벽·벼랑. `crowd.gd` 군중(배열·공간 해시·분대·사기·MultiMesh — 종류마다 가까운/먼 두 벌, 카메라 26m 안은 고운 모델, 찌르기 자세 고정 `lock_t`·막기 `block`·달아날 곳 `rout_goal`). `companion.gd` 함께 나온 동료(스스로 싸움·기운·필살기 여섯 종류, 표 `data/skills.json`; 전투 쪽 함수는 `battle.gd`의 `call_ally`·`ally_*`, 병사가 동료를 노리는 것은 `crowd.gd`의 `ally_pos`·과녁 번호 -3부터, 카드는 `hud.gd`의 `_draw_allies`). `officer.gd` 적장(버릇 mixed·fierce·spear·guard, 막는 자세). 방패병은 1.5초 안에 두 번 막으면 세 번째에 뚫림(`_shield_blocks`), 대기술이 맞으면 느린 화면. `fx.gd` 튐·칼 궤적(붓 획, `trail(누구, …)`)·고리(한 붓 동그라미)·얼룩·예고 원·화살 비 — 셰이더는 `_sh(종류, 코드)`로 한 번만 만들 것.

## 성을 치고 지키는 싸움(12/29, M4-4) `siege.gd` · `bulwark.gd`
- 땅의 셈은 `bulwark.gd`: 자리만으로 높이와 층이 정해짐 — `zone(p)` 0 성 밖 · 1 벽 위 · 2 성안 마당. 밖 ↔ 벽 위는 걸린 운제(`LAD_X` ±30), 벽 위 ↔ 마당은 계단(`STAIR` ±21), 밖 ↔ 마당은 열린 문. 장수만 문루 앞길(`on_gate`)로 벽의 두 쪽을 건너다님. `crowd.gd`는 평면 셈 그대로 두고 `Battlefield.parted(a, b)`(층이 달라 서로 칠 수 없나)만 물음. **땅을 바꾸면 `_rects`를 비울 것**(`open_gate`·`dock`이 비움).
- 여는 길 `WAYS`: gate(충차가 `gate_max`번 치면) · wall(벽에 올라 `LATCH`에서 빗장) · call(문 앞에서 부른 일기토에서 이기면) · ruse(`TORCH` 뒤 횃불, 성안에 우리 사람이 있을 때만). `SORTIE`초까지 닫혀 있으면 적이 열고 나옴(sortie), 성 밖의 적이 모두 무너지면 스스로 엶(yield). 열린 길은 결과의 `opened`로 지도에 돌아가 성벽의 값이 달라짐(`BattleCalc.OPEN_COST`·`OPEN_SAY`).
- 길찾기 `bulwark.gd`의 `way`(어디를 보고 걸을지) · `walk`(막히는 곳) · `_round`(마당의 계단을 돌아감) · `_foot`(성벽 밑에서 걸린 사다리를 돌아가거나 발치로 내려섬 — 매달린 몸은 옆으로 비켜설 수 없음). 성의 모양이나 이 넷을 고치면 `tests/walk_check.gd`(10초)를 돌릴 것: 막힌 길이 하나라도 있으면 마지막 적장과 마주 선 채 싸움이 끝나지 않음.
- 벽으로 연 때만의 덤(`open`): 기세 가득 · 체력 +40% · 우리 사기 +16, 성안의 첫 무리가 7초 뒤에 옴(다른 길은 2.2초). 벽 위에서 혼자 싸운 몸으로 곧바로 셋과 맞붙어 봇이 넷에 하나를 지던 것을 고친 것(12/29: 고친 뒤 8판 모두 이김).
- **병기는 사람이 민다(12/30, M4-7)** `crew.gd`: 병기마다 공병이 딸려 손잡이(`RAM_SEATS` 열 · `LAD_SEATS` 여덟)를 잡고, 잡은 사람(`hands`)이 `RAM_MIN` 넷 · `LAD_MIN` 셋보다 적으면 나아가지도 치지도 않음. 빠르기는 붙은 사람 수(`pace`). 쓰러지면 22m 안의 보병이 저절로 와서 붙음(`_fill`), 아무도 없으면 화면에 「밀 사람이 없다」. 우리 병기는 보병의 앞줄 뒤로만 가고(`_behind`), 막아서면 서고(`_barred`), 성 밖이 비면 뛰어서 밂(`RUN`). 고르지 않은 길의 병기는 `SECOND`의 걸음. 장수가 병기에 부딪히면 `bump`. 장수가 「지켜라」면 `stay`(문이 열리거나 사다리가 걸리는 순간 풀림 — 앞서 지키라 한 부대가 밖에 남지 않게).
- **줄지어 들어가기(12/30)** `route.gd`: 병사가 저마다 길 위의 자리를 받아 앞사람과 벌어진 채 나아감(`crowd.job`의 J_FILE, 차례를 기다리면 J_WAIT). 문은 두 줄(`_lay_gates`, 보병 → 쇠뇌, 말은 가운데로 맨 뒤), 사다리는 한 줄(`_climb`), 벽 위의 사람은 계단으로(`_to_stairs`), 뒤처진 사람은 `_stragglers`. **부대의 닻은 먼저 마당에 옮겨 둠**(`army.plant`): 닻이 벽을 뚫고 가면 병사들이 벽 밑에서 헤맴(전에는 40초에 절반만 들어감). 성안의 적은 우리 `LINE_IN`명이 들 때까지 마당에 줄을 지킴(`posted`) — 문길로 나와 틀어막으면 아무도 못 들어감. 전세가 끝난 뒤에도 줄이 움직이게 `after`. 열린 뒤 충차는 두 줄 사이로 물러나 `RAM_BACK`에 멈춤.
- **에워싸기(12/30)** `ring.gd`: 적장이 혼자 남으면 보병 · 쇠뇌 · 말이 겹겹이 서고(`FIRST` · `STEP`), 장수와 카메라 쪽 길(`LANE`)은 틔우고, 한둘씩 나서서 찌르고 물러남(`crowd.thrust`). 병사들이 깎는 것은 적장 체력의 `SHARE`까지 — 마무리는 장수의 몫. 이기면 `clear`(triumph.gd). **층을 넘어(12/31)**: 성에서는 적장이 선 층(`Bulwark.zone`: 0 성 밖 · 1 벽 위 · 2 마당)의 자리부터 채우고(`_fill`), 마당의 군사는 계단으로 벽에 오름(`_can_reach` · `Bulwark.way`). 벽 위는 좁아 `PARAPET`까지만, 모자란 사람은 제 층에서 가장 가까이. 같은 층만 부르면 벽 위에 홀로 남은 적장 앞에서 마당의 군사가 모두 서 있기만 함.
- 위의 셋을 재는 시험은 `tests/storm_check.gd`(목록의 `storm_*` 넷): 병사 없이 간 거리 0 · 병사 없이 친 것 0 · 40초에 85% 넘게 · 둘레에 45% 넘게.
- 지키는 싸움(`mine`): 벽 위의 `guards`는 적장의 작전에 끌려 나가지 않음. 사다리 밀기(세게 세 번) · 돌과 끓는 물(「틈」 단추 E · RT → `battle.pour()`; 패드의 LB는 지휘 화면이라 쓰지 않음) · 불화살(쇠뇌 단추) · 기병 내보내기(돌격 단추, `sally`). 아래 줄의 단추는 `siege.keys()`, 지휘 화면의 단추 이름도 문이 닫힌 동안은 「기병 나가라」.
- 지키는 싸움의 어려움은 적의 수를 따름(`setup`): `heavy`(0~1)는 문의 단단함 · 사다리와 충차가 다시 오는 때 · 병기를 부쉈을 때 적이 흔들리는 정도, `spare`는 더 오는 충차와 사다리의 수. 잰 값(12/29, 명령하는 봇): 맞수면 이기고, 한 배 반이면 반반, 두 배가 넘으면 짐.
- 지키던 문이 깨지면 밖의 기병도 `_assign`이 차례로 문길로 들여보냄(빼면 셋이 밖에 선 채 구경만 해 세 배의 적도 막게 됨). 많이 몰려온 정도는 `heavy`(두 배까지)와 `flood`(그 위 세 배 반까지): 문의 단단함 · 병기가 다시 오는 때 · 기병이 뒤따르는 때.
- 끝: 문이 버티면 해가 질 때(`HOLD_SEC`), 문이 깨졌으면 `LAST_SEC`(해 질 녘에 깨졌으면 `LAST_MIN`까지 짧아짐)를 더 버틴 뒤 **마당을 차지한 쪽**이 이김. `TIRED`초가 넘으면 밀리던 쪽이 지쳐 무너져 감. 문이 깨진 뒤 아무도 못 이겨 10분을 끌던 것을 고친 것이니 빼지 말 것.
- 무너진 적의 대장은 한신과 같은 층에 세우고(`stand_of`), 벽을 사이에 두고 아홉 숨 넘게 갈라서면 곁으로 옮김(`meet`) — 다른 층에 서면 뒤쫓기가 끝나지 않음(12/29에 겪음).
- 어느 땅이 공성이 되나: 성벽 50부터(`siege.gd`의 `fits`, 출병 창의 「공성전」 한 줄은 `map_screen.gd`의 `_by_wall` — 둘을 함께 고칠 것). 206년의 진창(45)은 들판, 폐구(75)부터 공성.
- 싸움터의 성안은 `battlefield.gd`의 `_build_inner_city`, 벽과 문루 · 여닫는 문짝은 `rampart.gd`.
- **준비와 꾀(1/1, M4-11)** `preps.gd`(고르는 규칙 — 지도의 창도 함께 쓰니 `Game`을 부르지 말 것) · `earthwork.gd`(토산 · 땅굴 · 밑 파기 · 항아리 · 문 뒤 흙). `siege.att`(치는 쪽 둘) · `def`(지키는 쪽) · `seen`(우리가 아는 상대의 것) · `full`(지키는 적이 갖출 수 있는 모두, 한 달 걸리는 것을 고르면 끝의 하나까지). **병기와 일꾼은 작전 회의가 끝난 첫 숨에 `arm()`이 차림** — 그 앞에는 `works`가 비어 있으니(회의 화면의 이름표 · 판) 늘 물어볼 것. 고르지 않은 충차 · 운제는 `dead`로 둔다.
- 우리 쇠뇌대는 일꾼이 떠날 때 함께 불러(`_call_bows`, 성 밖이 비면 `u.spur` 1.7배로 뜀) 벽 높이(`mound.k` 0.82)에 오르면 바로 쏨 — 다 쌓인 뒤에 부르면 사다리가 먼저 걸려 한 번도 오르지 못했음. 사진은 `tests/visual/siege_view.gd`(때마다 바깥의 눈 하나).
- 토산의 높이는 `Bulwark.heap`(w = 쌓인 만큼) → `Battlefield.ground_at`이 더해 주어 사람이 저절로 비탈을 오름. `_hill`의 옆모습과 `heap_at`의 비탈은 같은 줄이라 하나를 고치면 둘 다. 쇠뇌대가 꼭대기에 있는 동안(`manned`)만 `army.cover · parapet`을 바꾸고 내려오면 되돌림(`_shade`).
- 땅굴로 든 병사는 한 사람씩 어귀에서 마당으로 옮겨져(`_pass`) `J_FILE`로 빗장까지 감. 문이 열리거나 끝나면 `finish`가 일을 놓게 함(놓지 않으면 줄지어 들어가기에 들지 못함).
- 병기를 잃으면 `lost`가 남은 길로 돌림. 시험에서 `--way`만 주면 그 길의 병기를 저절로 갖춤. 옵션 `--prep mound,ladder` · `--foe-prep fire,sap` · `--no-foe-prep`.
- 옵션: `--jump battle --campaign siege|defend --wall 0~100 [--inside] [--way gate|wall|call|ruse] [--no-siege]`, 사진은 `--siege-shots --shots-of 이름,…`, `tests/siege_bot.gd`가 봇의 손.

## 일기토(12/30에 새로 지음 M4-7, 흐름과 화면은 12/31 M4-9) `duel.gd` 흐름 · `bout.gd` 셈 · `saddle.gd` 말 탄 몸짓 · `mounted.gd` 무기별 몸짓표 · `duel_cam.gd` 카메라 · `duel_show.gd` 화면
- 처음부터 끝까지 말 위에서 저절로 겨룸. 사람은 **방향(공격 · 방어)과 꾀**만 고름. 손으로 막고 피하던 옛 일기토(M4-4 · M4-5)는 없앰.
- **셈은 `bout.gd`만**(그림도 단추도 모름). 이길 몫은 `BattleCalc.duel_odds`(아흔 넘으면 아흔 못 되는 이에게 98.5% · 차이 5면 6할 · 10이면 8할). 합마다 저울이 오가는데, 한 합을 이길 몫을 `(e^{l·d}−1)/(e^{l·d}−e^{−l·u})`(l = 이길 몫의 로그 승산, u · d = 이번 합에 오를 · 내릴 폭)로 잡으면 폭을 어떻게 바꾸어도 온 판의 이길 몫이 표와 같다 — 폭(`STEP` · `STAKE` · `LONG`)은 마음 놓고 고쳐도 됨. 이길 몫을 바꾸는 것은 숨(`EDGE`)과 들어맞은 꾀(`hurt`)뿐. 깎인 무력은 `duel_odds`의 `la · lb`로 따로 넘김: 아흔 넘는 이를 깎인 값 그대로 표에 넣으면 90 아래로 떨어지는 순간 98%가 5할이 됨(겪은 함정) → `SAP`만큼씩만 기욺. 고친 뒤에는 `tests/duel_check.gd`(6초).
- 숨: 공격은 `SPEND`만큼 쓰고 방어는 `REST`만큼 고름, `WINDED` 아래면 숨참. 상대는 성격(`MIND`)대로 몰아치다 숨이 차면 막음 — 숨찬 이를 몰아치는 것이 요령. 상대가 謀를 보이면 공격으로 틈을 주지 않으면 됨.
- 꾀 `TRICKS`(한 판에 둘): 弓 달아나다 돌아서서 쏘기 · 馬 말을 노리기 · 怒 욕 · 伏 매복. `best`가 그때 가장 들어맞을 것 하나를 권하고 단추에 몫을 보임. 활을 돕는 보물은 `side`의 `aim`.
- **몸짓은 `saddle.gd`**(말 탄 장수 하나): `ride(어디로, 그쪽의 걸음, …)`는 그 자리에 제때 닿게 말을 몰고, 윗몸은 상대 쪽으로 틂. 자루가 긴 무기는 왼손이 늘 자루를 쥐므로 고삐 · 활 · 낙마의 자세에는 `"lh": 0.0`을 넣을 것. 말의 메시와 동작은 `mannequin.gd`의 `steed_*`.
- **판의 흐름 `duel.gd`**: ring(맞서는 화면 2.15초 → 적장이 앞발을 든 말 위에서 외침 → `RING` 3.45초에 달려 나감, 0.8초 뒤부터 넘길 수 있음) → fight → last(마지막 한 칼) → `_settle`. fight는 마당을 잇는다(`AFTER`와 `_follow`): pass(마주 달려 스침) → whirl(맴돎, 셋에 하나는 바로 run) → run(나란히 달림) → 힘겨루기(`_lock_script`, 세 합 뒤 처음, 아홉 합 뒤 한 번 더) → part(갈라섬) → pass. 다음 합에 끝날 수 있으면(`bout.brink()`) part가 final로 바뀌어 북이 멎고 눈매 두 줄이 뜬 뒤 cross(마지막 한 합, 한 판에 두 번까지). 꾀가 끼면 꾀마다의 마당(`_script`). **날이 닿을 때 두 사람이 붙어 있어야** 하므로 `_meet`으로 붙은 뒤에 합을 셈(봇의 끝 줄에 「칼이 닿은 거리」, 3m가 넘으면 「(멀다)」).
- **누가 이겼는지는 날이 부딪고 나서 보인다**: cross의 셈은 날이 닿을 때 이미 났지만 화면은 0.10초 뒤 먹 그림자(`ink_post`의 `sil`)와 붉은 해로 0.7초 멎었다가 풀어 준다(`_crossed("hit" | "dark")`). 순서를 바꾸면 긴장이 사라짐.
- **고리**: 힘겨루기와 마지막 한 합에서 줄어드는 고리가 겹칠 때 아무 단추(공격 · 방어 · 꾀 · 확인). `HIT_PERFECT` 0.085초 · `HIT_GOOD` 0.20초 안이면 그 합의 승산에 `SURGE` 2.4배 · 1.5배. 안 눌러도 셈은 그대로라야 함(손해를 주면 「방향만 정하면 저절로」가 깨짐).
- **숫자를 보이지 않음**: 형세는 `Show.word`의 말 다섯 단계, 나설 사람은 `Show.hope`. 셈은 그대로 숫자(`bout.lean` · `_rehearse`).
- **무기**: 누가 무엇을 쥐는지는 `data/arms.json` → `src/render/arms.gd`(`held(id, 보물들)` — 보물 무기를 지니면 그것을 쥠), 몸짓은 `mounted.gd`의 `WAY` 여섯 갈래. 맛은 작게: 긴 것은 pass에서 `FAR`, 짧은 것은 whirl에서 `CLOSE`, 무거운 것은 폭 1.07배. 바꾸면 `duel_check`에서 무기 다섯 짝이 .42~.45 사이인지 볼 것. 저울이 .55 넘게 기울면 밀린 쪽이 긴 무기나 방패를 놓치고 허리의 검을 뽑음(`DROPS`, 셈은 그대로).
- **보물**: `bout.gd`의 `GEAR`(열다섯 가지, 무엇을 얼마나 · 띄울 한 줄 `say`), 겉모습은 `saddle.gd`(흰 가죽 · 흰 비단 · 먹빛 말)와 `arms.gd`. 새 보물을 더하면 `GEAR` · `data/debate.json`의 `tools` · `gifts_view.uses`에 쓰임이 나오는지 볼 것.
- 카메라 `duel_cam.gd`: 두 사람 가운데의 **오른쪽**에 서야 우리가 왼쪽에 선다. 맴돌 때는 칼이 **닿을 순간의 자리**를 미리 짚어 옆에 서 있음(`_spin · _ang`) — 지금 자리를 따라가면 한 사람이 다른 사람을 가림. 떨어지는 사람은 발밑이 아니라 엉덩이를 볼 것(발밑을 보면 화면 끝에서 잘림). 낙마는 `_clear_side`가 두 말의 길을 비켜 고른 자리에서.
- 겪은 함정: 몸에 붙인 것(가죽 · 방패)은 사람이 떨어질 때 어디에 남을지 정할 것(공중에 남았음). 놓친 무기는 멀리(5.6m/초) 떨어지게 — 가까이 꽂히면 화면 앞을 가림. 느린 화면(`Game.slowmo`)에서는 물리의 시간도 같이 느려지므로 실제 초로 잴 것은 `delta / Engine.time_scale`로(`_ink`).
- 부르고 받기: 적이 부르거나(`_asks`) 우리가 가까이에서 부름(록온 단추, 성문 앞에서는 `siege.taunt()`). 받을 때 **나설 사람마다의 승산**을 말로 보임(「앞선다 · 팽팽하다 …」): 힘만 본 표가 아니라 적의 꾀까지 넣어 속으로 `GUESS`판 겨루어 본 몫(`_weigh`가 셀 사람을 정하고 `_rehearse`가 싸움이 열리자마자 한 그림에 세 판씩 셈, 겨루는 첫머리의 수는 `bout.lean`으로 맞춤, 넘기기도 같은 `play_out`), 동료 단추로 대신 내보냄(책사는 못 나감). 거절하면 우리 사기가 조금 내림(유방만은 아무 일 없음). 싸움 하나에 한 번. 지도에서 맡긴 싸움은 `BattleCalc.bout()`이 같은 표로.
- 옵션: `--duel ask|never|yes`, `--leader 이름`(적장), 봇 `--duel-bot read|mash|ally|refuse`(mash = 아무것도 안 누름), 고리 `--duel-sync perfect|none` · `--duel-skill 0.8`(맞추는 비율), `--duel-only`(일기토만 보고 끝), `--duel-log`(마당마다의 때까지). 사진은 `--shots 폴더 --shots-of 이름,…`: d0_ask 부르는 창 · d1_ring 맞서는 화면 · d1_shout 외침 · d2_pass · d2_past 스침 · d3_run 나란히 · d4_trade · d4_whirl 맴돎 · d5_trick 꾀 · d7_lock · d7_locked · d7_proxy 힘겨루기 · d8_eyes 눈매 · d9_c1 · d9_c2 · d9_c3 · d9_sil 마지막 한 합 · d9_drop 무기를 놓침 · dz_fall · dz_last 끝맺음.

### 사람과 나라를 부르는 말(12/31, M4-9) `src/core/calls.gd`
「한신만 잡으면 된다!」처럼 이름을 부르는 말은 그 사람이, 「한나라 졸개」처럼 나라를 부르는 말은 그 나라가 앞에 있을 때만 함. 표 `TO`에 말 → [부르는 사람이나 `@나라`(적이 부르는 우리 나라) · `#나라`(우리가 부르는 적의 나라), 없을 때 할 말]. `battle.gd`가 말하기 전에 `Calls.fit(누가, 말, [우리 영웅] + Calls.nations(우리 나라, 적의 나라))`로 거름. **새 대사에 이름이나 나라를 넣으면 여기에도 적을 것** — `tests/people_check.gd`가 빠진 것을 찾아냄. 싸움에서 나온 말은 `--log-voice`가 모두 찍음(`[말]`).

### 지도에서 온 일기토와 앞장서는 장수(12/31, M4-8)
- `cfg.trial`: 찾아온 무장과 겨루는 짧은 싸움터(부대 없이 일기토만). 끝나면 `end_trial`이 지도로 돌려보냄. 겨루는 힘과 이길 몫은 지도의 셈(`Contest`)과 같아야 함(`contest_check`).
- 이름난 영웅이 아닌 대장도 몸소 싸울 수 있음(`heroes.gd` `can_front` — 무력 60부터). 무기는 `data/arms.json`의 것, 들판의 몸짓은 짧은 무기와 긴 무기 두 갈래(`Heroes.moves`), 필살기의 이름은 그 사람의 것.
- 고른 부장 둘은 누구든 함께 섬: 필살기 표(`data/skills.json`)에 157명 모두 있어야 하고(`people_check`), 없으면 기본 필살기로라도 세움(`Companion.info`) — 표에 없던 109명을 말없이 빼던 것이 12/31까지의 흠. 장수 없는 성은 「○○ 수비대장」(`Garrison.warden`, 무력 72쯤)이 나와 일기토도 받음.
- 두 길로 온 적(`cfg.with`)은 `war.gd`가 마지막 물결에 붙임 — 오는 쪽과 수는 그대로이고 글만 다름.

## 말을 탄 채 싸우기(12/31, M4-10) `mount.gd`(← `saddle.gd`)
— 운영자: "영웅들은 전장 시작할 때도 거의 다 말에 타 있어야 되지 않아?" 들판에서는 영웅 · 부장 · 적장이 모두 탄 채 시작. `battle.gd`의 `mounts()`가 탈 싸움을, `may_ride(자리)`가 탈 자리를 정함.
- **자리는 땅 그대로**: 탄 사람의 `global_position`은 걸을 때와 같고 **인형(doll)만 안장에 얹음** → 칼이 닿는 셈 · 카메라 · 동료의 자리가 그대로. 말은 탄 사람의 자식이라 함께 옮겨지고 함께 감춰짐. 머리 위의 이름표 · 피가 튀는 자리는 `tall()`만큼 높임.
- **몰기** `steer(가고 싶은 빠르기)`: 말머리는 도는 빠르기가 정해져 있어 달릴수록 크게 돎. 걸을 때의 1.55배(부장 1.5 · 적장 1.75). 구르기 단추는 **박차**(무적 시간은 구를 때와 같음). 방향을 누른 채 치면 달리며 베고, 칼끝은 가까운 적을 좇음. 칼은 0.7m 더 멀리 닿음.
- **몸짓** `mime`: 걸을 때의 몸짓 표(`l1`~`h4` · `ult` · `burst`)를 말 위의 몸짓(`mounted.gd`)으로 바꾸되 **맞는 때는 그대로**. 새 몸짓을 더하면 `MIME`에도 한 줄.
- **짓밟기** `trample`: 5m/s 넘게 달리면 앞의 적을 옆으로 밀쳐 냄(한 사람에 0.8초에 한 번, 약하게). 창을 세운 줄의 앞은 뚫지 못하고 말이 앞발을 듦(`_balk`, 옆과 뒤는 뚫림).
- **떨어지기**: 큰 타격이 짧은 동안 `GRIP`(62)만큼 쌓이면 `throw_off` → 1.3초 구르고 일어나 걸어서 싸움(앞의 몸짓 그대로) → 5초 뒤 둘레가 비면(늦어도 11초) 말이 달려와 저절로 다시 탐(`tend` · `mount_up`). 누를 것이 늘지 않음. 적장은 버팀이 다하거나, 절반 넘게 다친 몸에 강공격을 맞으면 떨어지고 다시 타지 못함(`unhorse`). 벨 수 없는 항우는 떨어지지 않음.
- **성을 칠 때**는 성 밖에서 탄 채 시작해 벽에서 17m 안에 들면 저절로 내리고(`hop_off`), 27m 밖으로 물러나면 다시 탐. 성을 지킬 때와 해하의 밤(우희)은 걸어서. 성 위와 성안의 적장도 걸어서.
- **일기토**가 열리면 들판의 말은 `stable(true)`로 감추고(그쪽 말은 `saddle.gd`가 따로 지음) 끝나면 새 자리에서 다시 탐. 진 사람은 걸어서 돌아옴.
- **말의 털빛**은 `battle.coat_of(사람, 몇째)` 한 곳(들판과 일기토가 같은 말). 항우는 검은 추, 적장은 우리 영웅과 다른 빛. 발밑의 접지 그늘은 탄 동안 말의 것으로 바꿈(`saddle.gd`의 `_ground`).
- 가려진 영웅의 금빛 그림자(`doll.xray`)는 `own` 안쪽을 제 몸으로 봄: 걸을 때 0.75m, 말을 탔을 때 2m(제 말과 망토에 가린 무릎이 비치지 않게).
- 사람을 다른 자리로 한꺼번에 옮기면 말도 따라감(`keep_up`, 4m 넘게 벌어졌을 때). 부장은 `place()`로 옮길 것.
- **비켜서기**: 병사는 말의 몸(앞뒤로 긴 자리)만큼 비킴(`crowd.hero_ride` · `riders`), 말끼리는 `_part_riders`가 밀어냄.
- 어려움(12/31, 맞수 `--ratio 1`, 씨앗 넷): 명령하는 봇 4/4 · 남은 체력 270(걸어서 4/4 · 248), 혼자 싸우는 봇 3/4(걸어서 3/4). 열전 넷(씨앗 둘씩)은 말로도 걸어서도 모두 이김.
- 옵션 `--on-foot`(걸어서 — 견주기), 시험 `tests/ride_check.gd`, 사진은 autotest의 `--shots-list`에 r · k · d · m · y · o(TESTING.md).

## 살아 움직이는 몸(12/29, M4-4) `src/hero/vigor.gd`
디즈니 12법칙을 자세 표 **위에 덧붙이기만** 하는 층: `warp`(예비 동작에 머물다 맞는 순간 가장 빠르게) · `swell`(과장) · `LAG`(몸통 → 팔 → 손) · `carry`(멈추면 쏠렸다 돌아옴, 숨, 사람마다 쉬는 자세 `MANNER`·`EASE`) · `bump`(눌렸다 늘어남, 부피는 그대로). 맞는 때와 닿는 거리는 건드리지 않음 → 난이도가 바뀌지 않음. 병사의 것은 `soldier.gdshader`의 `lively`. 앞뒤 견주기는 `tests/visual/motion_view.gd`(`Vigor.on = false`가 옛 움직임).

## 대계(12/24)
한 싸움에 하나뿐인 큰 꾀: `src/battle/grand.gd`(작전 회의에서 비책 대신 고름, R로 꾀고 R로 터뜨림, 단계 FILL → SURGE → AFTER → DONE, 적이 몰래 꾸민 대계 `foe`·미끼 부대 `_bait`·알림 `_warn`·물러나기 `_pull_out`, 난이도 수치는 맨 위 상수) · `flood.gd`(말린 강·물머리·불어난 강) · `blaze.gd`(갈대 칸 BARE·REED·FIRE·ASH, 불의 벽, 맴도는 새 떼). 강과 갈대밭의 자리와 땅 높이는 `battlefield.gd`의 정적 함수(`lay_bed`·`in_trap`·`water_wall`·`fire_wall`·`parted`), 휩쓸린 병사는 `crowd.gd`의 `S_SWEPT`. 어느 땅에 강·갈대밭이 있는지와 적이 꾀를 쓸 확률은 `battle_calc.gd`의 `GROUND`·`ground`·`foe_grand`. 물·불이 길을 막는 동안에는 `grand.bars(a, b)`를 물어볼 것.
- 갈대의 흔들림(12/30): 셰이더에서 `TIME × 바람`을 쓰지 말 것 — 바람이 바뀔 때마다 물결이 건너뛰어 싸움이 길수록 미친 듯이 떤다(20초에 9번 → 200초 무렵 51번). 물결의 자리는 `blaze.blow(w, delta)`가 쌓아 `roll_t`로 준다. 크기는 `sway`(1). 눈 · 젖음 · 밟힌 자국은 `traces.shade_reeds()`가 알리는데, 갈대밭이 `war.grand.build()`에서 늦게 지어지므로 그 뒤에 불러야 한다(그 전에는 한 번도 전해지지 않아 밟아도 눕지 않았음).

## 몸소 나오는 패왕(12/26)
`src/battle/king.gd`(`war.king`, 적의 대장이 xiangyu인 지도 싸움에만): 끝 물결과 함께 `spawn_champion`으로 나오고, `officer.reeled`(벨 수 없는 장수가 비틀거린 횟수)를 세어 물러남. 추격 단계는 `king.chase`가 맡음. 수치 `BOOK`[쉬움, 보통, 어려움]. 재 보기: `--autotest --bot plan|solo --campaign defend --at xingyang --leader 항우 --ratio 1.0~2.0 --fast`(봇 줄 "패왕:"). `--hero liubang`이면 유방으로, `--log-voice`면 누가 무슨 말을 했는지 찍음. 적장의 말은 `<말>_<영웅>`이 있으면 그것을 함(`battle.gd`의 `_to_hero` — 첫마디 `enter`, 마지막 말 `fall`, 작전 `m_*`, 동료의 협공 `duo`; 지도의 창은 `map_screen.gd`의 `_enter_word`). 새 말에 영웅의 이름을 부르면 다른 영웅일 때의 말도 함께 쓸 것. 벨 수 없는 장수의 칸에 적는 말은 `officer.bar_text`.

## 전공(12/25)
지도 싸움에서 이기면 `war.gd`의 `honors()`가 살린 군사 35 · 읽은 수 20 · 부린 꾀 30 · 빠르기 15로 갑(`FEAT_A`)·을(`FEAT_B`)·병을 매김(정형 전투만 옛 점수 `grade_for`). 지도에 돌아가서 주는 것은 `battle_calc.gd`의 `FEATS`·`_feat`(장수의 공, 포로의 마음 `awed`, 이웃 성 적 장수의 충성). 열전은 저마다 `grade_at()`·`score_how()`이고 가장 높은 기록은 `Game.tales`(settings.cfg). 새 부리기를 만들면 `honors`의 `hits`에 넣을 것. 봇은 "전공"·"부린 것" 줄을 찍음.

## 홀로 싸우기(12/25)
우리 부대와 떨어진 만큼(`crowd.lone`, 0~1) 영웅은 더 아프고(`war.gd`의 `hurt_mult`) 적 부대는 덜 겁먹고(`LONE_FEAR`) 대열도 더 버팀(`LONE_EDGE`). 영웅의 칼이 부대의 사기를 꺾는 만큼은 `AWE`. 난이도를 재 보는 옵션 `--awe`·`--lone-fear`·`--lone-edge`, 기병의 들이받기 `--ram-gap`(다시 들이받기까지 초)·`--ram-top`(가장 센 배수)·`--trot`(걸을 때의 힘).

## 진형(12/24)
상성은 `army.gd`의 `BEATS`·`edge`(이기는 진형의 힘과 버팀)와 저마다의 까닭 — 송곳진의 첫 부딪침 `PIERCE`, 기러기진의 엇갈린 쇠뇌 `_volley_land`, 둥근진은 옆이 없음 `sq_round`. 적의 뒷물결은 앞 물결이 맞붙은 때부터 세고(`war.gd`의 `_met`), 한 물결을 다 깨뜨리면 병사들이 돌아옴(`_rally_tick`, 열전은 빼고). 난이도를 볼 때는 적장의 성격 셋을 다 돌릴 것: `--leader 조분|종리매|장한`(사나움 · 창 · 신중).

## 기병과 창(12/24)
우리 기병은 세운 창에 셋 가운데 하나가 걸리면 스스로 물러남(`army.gd`의 `_rein`, 적 기병은 끝까지 들이받음). 지휘 화면의 귀띔은 `army.outlook`. 접전이 없는 채 마지막 남은 적 기병은 `mind.gd`의 `_last_ride`로 들이침.

## 열전(12/24)
처음 화면의 「열전」 → 영웅 넷(한신은 정형·유수 가운데 고르는 쪽이 하나 더, `screens.gd`의 `BATTLES`). 싸움의 바탕 `src/battle/story.gd`(앞 이야기 `cards`·`shot`, 매 순간 `tick`, 볼거리 `cine`, 점수 `score`, 결과 글 `result_head/end`, 봇 안내 `bot_goal`, 넋 놓은 적 `mindless`, 알림 끄기 `mute`·`mute_foe`, 전세 띠의 글 `tide_say` …; `make(id)`가 `story_<id>.gd`를 부름), 싸움마다 규칙 `story_julu.gd`(항우 거록)·`story_pengcheng.gd`(유방 팽성)·`story_gaixia.gd`(우희 해하)·`story_weishui.gd`(한신 유수 — 그 싸움의 대계를 `grand_plan`·`grand_use`로 이야기가 부림)와 땅 `<id>_field.gd`(`field.extra`). 난이도 수치는 저마다의 `BOOK`[쉬움, 보통, 어려움]. 영웅 표 `src/hero/heroes.gd`(무기·몸짓·대기술·모습), 타고난 것 `src/battle/gift.gd`(command·wanren·deren·jianwu), 우희의 비단 끈 `src/render/ribbon.gd`. 부대에 더한 것: 명령 `PASS`(맞서지 않고 지나감), `army.join_unit`(싸움 중 새 부대)·`leave`·`vanish`·`haste`·`ward`·`brittle`, 적장 `unbeaten`·`withdraw`.

## 영웅의 조작과 몸 `hero.gd` · `doll.gd`, 싸움 화면 `hud.gd`
`src/hero/hero.gd` 한신 조작(행동 표 ACTIONS), `doll.gd` 영웅 · 장수 · 동료의 몸(관절 자세 → 뼈, 망토 · 치마 · 비단 띠 · 무기를 달아 줌). `src/ui/hud.gd`(직접 그림. 가운데 위의 알림은 전세 띠 → 적장 칸 → 적의 작전 → 귀띔 → 큰 글씨 → 짧은 글 → 협공 도장 차례로 비켜 쌓임 — `_top_end`·`_banner_y`·`_pop_y`·`_cue_top`, 새 알림을 더하면 여기에 끼울 것), `screens.gd`(제목·고르기·결과·멈춤).

## 널다리와 나가기(1/1, M4-12) `bulwark.gd` · `earthwork.gd` · `siege.gd`
- 벽에 오르는 자리는 셋: `Bulwark.ladder[0]` 왼쪽 · `[1]` 오른쪽 사다리 · `[SPAN]` 널다리. 걸고 떼는 것은 `Bulwark.dock`. 기어오르는 몸짓은 `on_span`이면 쓰지 않는다.
- 높이는 `Bulwark.height`가 다 안다(토산의 흙 → 다리 → 성가퀴 안 디딤널). `battlefield.gd`의 `ground_at`은 z −75.4 안쪽부터 이것을 본다.
- 다리는 `earthwork.gd` `_span_tick`(걸기) · `hit_span`(치기) · `drop_span`(떨어짐, 토산이 무너질 때도). 줄은 `siege.gd` `cut_climb(k)`로 흩어야 새로 걸릴 때 다시 세운다.
- 시험 `tests/span_check.gd`(치는 쪽 · 지키는 쪽), `tests/sortie_check.gd`(말 타고 나가기). 사진은 `siege_view.gd --eyes "s3:…"`(널다리가 걸리고 3초).

## 일기토의 필살기와 살아 있는 몸(1/1, M4-12) `bout.gd` · `duel.gd` · `duel_show.gd` · `saddle.gd`
- 셈은 `bout.strike("art", 기합, 쓰는 쪽)`. 두 사람이 똑같이 차고(`zeal`) 똑같이 한 번 쓰므로 온 판의 이길 몫은 그대로(`duel_check.gd`: 둘 다 0.526 · 우리만 0.576 · 없으면 0.520).
- 흐름: `_open("art")` 갈라서며 외침 → `_open("pass")`에 `mv.art`가 붙어 달려드는 한 합(고리가 뜸) → `_art_land`. 이름과 갈래는 `art_of`(data/skills.json — 표에 없으면 무력과 특기로).
- 윗몸의 용수철은 `saddle.gd` `_sway`(밀 때는 `push`), 몸짓마다의 크기 `_vary`. 들판의 말에도 걸린다.
- 사진: `--shots-of da_cry,da_cry2,da_rush,da_hit`, 봇이 필살기를 쓰지 않게 `--duel-art no`.
