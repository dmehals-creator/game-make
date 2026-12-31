# 코드 지도 — 그림(몸 · 얼굴 · 군영과 성과 백성 · 3D 지도 · 셰이더)

절을 찾아 그 절만 읽을 것: `grep -n "^## " docs/code/look.md`. 고친 규칙과 새로 알아낸 함정은 여기에 적음(CLAUDE.md에는 적지 않음).

## 3D 천하 지도 `src/map3d/`
`src/map3d/` 3D 천하 지도. `terrain.gd`(시나리오 자료의 산줄기·강·길 → 땅 높낮이, 숲, 물) · `kit.gd`(집·성벽·망루·논밭을 면으로 쌓는 재료) · `city.gd`(땅의 시설·성벽·인구·민심을 보고 지은 만큼 도시를 세움, 크기 등급 `grade`, 짓는 모습 `show_build`) · 거리의 사람은 `city.gd`의 `_people`(몸은 `src/render/folk.gd`, 셰이더 `folk_map.gdshader`), 소달구지 `Kit.ox_cart`·`cart.gdshader` · 셰이더(계절·눈은 전역 변수 `map_month`, `map_post` 먹선 — 거칠기 0.07인 것은 사람으로 보고 선을 옅게). Kit 도형의 맨 끝 값(지붕)에 **0.3~0.7을 쓰지 말 것**: 셰이더가 곡식으로 보고 철마다 키와 빛깔을 바꿈(12/28에 무덤과 뽕나무가 갈라져 보인 까닭).

- 결을 이룬 고을의 모습(12/30): `city.gd`의 `_build_style`(성벽과 논밭 사이의 띠 `FRONT`에 곳집 · 천막 · 훈련 · 글방과 큰 나무 · 겹성벽, 큰 공사는 관아 뒤)과 `_style_folk`. 명물이 앞자리를 쓰는 고을에서는 겹치는 것을 빼고 세움. 사진은 `--map-fac … --map-style 倉 --map-work 倉`.
- `Kit`의 마지막 값(roof)은 0.5 언저리면 셰이더가 **작물**로 보고 철에 따라 키를 줄임 → 나무나 집에는 0~0.25나 1만.

## 초상 얼굴(12/25)
`tools/ai/face3d.py`(초상 → `assets/faces/<인물>.webp`·`data/faces3d.json`) → `src/render/face3d.gd`(머리뼈에 붙임, 살빛 `TONE`)·`wardrobe.gd`(사람마다 머리 모양·관·수염·옷깃·긴 옷). `Doll.build`의 모습에 `"face": 인물id`를 주면 됨. 병사는 쓰지 않음. 확인 `tests/visual/face_view.gd`. `doll.gd`에서는 자동 적재 `Game`의 **변수**(font·ours 같은)를 부르지 말 것 — 그림 시험(`--script`)이 깨짐(상수는 됨).

### 157명 모두 제 얼굴로(12/31, M4-9)
- 초상이 있는데 싸움터에서 남의 얼굴로 서던 109명도 `assets/faces/<이름>.webp` · `data/faces3d.json`(모두 159명 — 157명에 왕리와 우희)과 `wardrobe.gd`의 한 줄을 가짐. 사람을 더하면 셋을 함께: 초상 → `tools/ai/face3d.py` → 옷장의 줄(머리쓰개 · 수염 · 옷깃 · 옷의 빛).
- 싸움터의 차림은 `Wardrobe.suit(모습, 누구, 문사인가, 제 편의 빛)` 한 곳에서: 문사는 갑옷 없이 초상의 긴 옷, 무장은 초상의 투구나 관. 투구의 글자는 `CREST`. 머리쓰개의 종류는 `wardrobe.gd`의 `add_head`(북 모양 관 `drum` · 왕관 `kingcap` · 털모자 `furhat` · 삿갓 `straw` · 짧은 머리 `crop` …).
- 겪은 함정: 무늬 번호가 겹치면 남의 무늬로 칠해짐 — 고운 천 40번과 머리채 40번이 겹쳐 책사들의 웃옷과 우희의 저고리가 까맣거나 비쳐 보였음(M4-6부터 12/31까지). 머리채를 41번으로. 새 무늬를 더하면 `garb.gd`의 `P_…`와 `garb_pattern.gdshaderinc`의 번호를 함께 살필 것.
- 여럿을 한 장에 늘어놓고 초상과 견주기: `tests/visual/heads_view.gd -- --out 그림.png --who id,… [--turn -0.5] [--body]`. 남은 흠: 상산의 네 노인의 먼 쪽 눈.

### 얼굴의 이음새(12/30)
- 운영자: "영웅 얼굴은 너무 짤라붙힌 티가 많이 나". 까닭 셋: ① 얼굴 면의 도는 방향이 뒤집혀 있어(고도는 시계 방향이 앞) `cull_disabled` 셰이더가 면의 방향을 거꾸로 돌림 → 얼굴만 해를 등진 빛을 받아 탁했음(`_outward`가 바로잡음). ② 둘레를 머리 속으로 접어 넣어 턱이 짐 → `_melted`가 테두리에서 머리뼈 겉면(`_land`)까지 여덟 줄로 잇고 법선도 이어 줌. ③ 얼굴과 머리의 살 · 머리카락 셈이 달랐음 → `hero_head.gdshaderinc` 하나를 `body.gdshader`(무늬 3.8)와 `face3d.gdshader`가 함께 씀.
- 두건 · 투구 · 머리띠를 쓴 사람(`hat`)은 이은 띠를 타원 안으로 눌러 뚫고 나오지 않게 함. 우희(`BARE`)는 옛 길로 짓되 면의 방향만 바로잡음. 볼수염(`jaw`)은 살 위에 셰이더로 그림.
- 확인: `tests/visual/face_view.gd -- --who … --views headf,headh,heads`(머리만 크게).

## 군영 · 성 · 백성(12/28, M4-3)
— 모두 코드로 짓고, 싸움의 셈에는 들어가지 않음(싸우는 자리 x ±62 밖이거나 싸움이 시작되면 비켜남). 근거는 history.md 29절.
- 목수 `src/render/works.gd`(+ `works.gdshader`: 통나무 · 널 · 기와 · 이엉 · 흙벽 · 천, 눈 · 비 · 그을림 · 등불) → 군영 `src/battle/camp.gd` · 성 `rampart.gd` · 마을 `village.gd` · 성을 치는 병기 `engines.gd`(전세만큼 다가감). 색은 꼭 `ink(색, 무늬)`로(정점의 알파 = 편의 빛깔을 받는 만큼).
- 백성 `src/render/folk.gd`(몸 넷 · 동작 스물하나 · 들고 가는 것 아홉, `folk.gdshaderinc`) → 싸움터 `src/battle/people.gd`(장면 `flight`·`yard`·`on_wall`·`camp`·`hide_out`·`welcome`), 이긴 뒤의 볼거리 `triumph.gd`. 여자와 아이의 옷은 늘 온몸을 덮는 한나라 옷으로.
- 땅의 자리는 `battlefield.gd`: 지키는 싸움의 우리 성 `home`(등 뒤 `HOME_Z`), 성을 칠 때 적의 뒤쪽 진 `SIEGE_CAMP`, 여는 그림 `opening()`(카메라 · 볼 곳 · 머무는 초의 목록), 매 순간 `tend(t, 전세)`. `battlefield.gd`가 vista · camp · rampart · people · engines를 부르므로 거꾸로 부르면 돌고 돎.
- 카메라가 바짝 붙는 장면에서는 셰이더 전역 `near_k`를 낮춤(가까운 것을 솎아 내는 거리 — `battle.gd`의 `_update_camera`).
- 보기: `tests/visual/folk_view.gd -- --out 파일 --who "0:walk:5,1:give:2" [--gap N --turn N --far 1]`(갈래 : 동작 : 들고 가는 것), `tests/visual/works_view.gd`, 싸움터 `--jump battle --campaign siege|defend --at xingyang --phase hold|win --cam …`.

## 그림의 바탕
밤·동틀 녘은 `weather.gd`(`SKY.night`·`dawn()`, `dark`이면 글자가 종이색), 불 `fx.fire(…, glow)`·먼지와 연기 색 `smoke_shade`, 나무 `trees.gd`, 싸운 자리의 흔적 `traces.gd`(땅의 자국 그림 `scar`를 땅·풀 셰이더가 읽음 · 꽂힌 화살·창·방패 · 말 먼지, 셈에는 영향 없음). 잎·풀·갈대는 재질 거칠기 0.25로 두면 먹선이 안 그어짐. 채도가 낮은 밝은 색은 `ink_post`가 종이빛으로 되돌리므로, 눈밭의 갈대처럼 갈려 보여야 하는 것은 짙고 누르게(정점 색은 선형 값). 구름 낀 날(눈 · 비 · 안개)은 `shadow_blur`를 키우고 `shadow_opacity`를 낮춤 — 눈밭에 각진 잿빛 조각이 남지 않게.

## 몸 짓기(12/26, M4-2)
— 사람 모델(Quaternius, CC0)에서는 머리 · 손발 · 뼈대만 쓰고 나머지는 코드가 겹겹이 지음. 자리는 쉬는 자세(T자, +Z 앞 · +X 인물의 왼쪽). 부르는 차례: garb ← gear ← wardrobe ← regalia ← lady ← mannequin ← (cape · banner · ribbon · drape) ← doll(거꾸로 preload하면 돌고 돎).
- `garb.gd` 겉면 짓기(`loft` 고리 잇기 · `hoop` 띠 · `cuff`), 무늬 번호 `P_…`(20부터, `garb_pattern.gdshaderinc`와 같은 값), 늘어지는 천의 표시 `HANG`·`DROOP`. `gear.gd` 무기 · 방패 · 살통, `steed.gd` 말의 마구, `banner.gd` + `flag.gdshader` 깃발(글자는 작은 화면에 그림 — 땅에 붙는 도우미 노드는 꼭 `INTERNAL_MODE_BACK`으로: 열전의 땅들이 `get_child_count()`로 방금 넣은 깃대를 찾음).
- `regalia.gd` 장수와 책사의 차림, `wardrobe.gd` 사람마다의 표(머리 · 관 · 수염 · 옷깃 · `mail`·`tone`·`bulk`·`sash`), `lady.gd` 우희, `face3d.gd`의 `BARE`(이마가 드러난 얼굴은 이마를 입체로 이음).
- 움직이는 천: `cape.gd/.gdshader` 망토, `drape.gd` + `drape.gdshaderinc` 긴 치마와 넓은 소매(다리를 감싼 볼록한 줄), `ribbon.gd/.gdshader` 비단 띠와 묶은 머리(`wall`=치마를 뚫지 않기, `back`=등 뒤에 머물기, `hug`, `tie`).
- 번쩍임(맞을 때 · 피할 때 · 벼를 때)은 `garb_pattern.gdshaderinc`의 `gp_flash`·`gp_glow` 한 곳: 하얗게 지우지 말고 제 빛깔을 밝힐 것(무늬가 남게).
- 가까운/먼 모델을 가르는 거리는 그림 품질을 따름(`Game.QUALITY[..].near` 26 · 21 · 16m → `crowd.near_dist`). 정점 색은 셰이더에서 `pow(c, 2.2)`를 거쳐야 함.
- 보기: `xvfb-run … godot --path . --resolution 1280x720 --script tests/visual/look_view.gd -- --out 폴더 --views close,foe,hero,heroback,ride --kinds 0,1,2,3,4 --heroes hanxin,yuji,foe_crest,kid --pose guard|run --warm 30`(싸움터와 같은 빛 · 먹선. `--warm`은 망토와 띠가 가라앉을 때까지, `--flash 0,0.3,1`은 영웅마다 맞았을 때의 번쩍임). 망토는 `--fixed-fps 60`으로 보아야 제 모습.

## 장수의 무기(12/31, M4-9) `data/arms.json` · `arms.gd` · `gear.gd`
- 표는 `data/arms.json`(kinds 이름과 풀이 · people 누가 무엇을 · own 그 사람 무기의 이름), 모양은 `Arms.forge`(긴 것 일곱은 `gear.gd`가 지음), 몸에 쥐이는 것은 `doll.gd`의 `rearm`. 보물 무기(밤에 우는 검 · 부차의 창 · 철퇴 · 널방패)는 그림과 같은 짜임이고 `Arms.held`가 먼저 고름. 새 무기를 더하면 `mounted.gd`의 `WAY`와 `LONG`에도.
- **날이 한쪽인 무기는 −Y가 날**(과 · 도끼 · 고리칼): 거꾸로 지으면 등으로 벤다. 말 위에서는 `doll.gd`의 `_lead_edge`가 휘두르는 쪽으로 날을 돌려 줌.
- 보기: `tests/visual/arms_view.gd -- --out 그림.png --hold`(쥔 모습 열다섯) · `--ride spear,ji,axe`(말 위의 몸짓, 붉은 토막이 상대의 가슴 — 날이 거기 닿는지) · `--near 2.0`.

## 블렌더로 빚은 몸(12/30, M4-6) `tools/blender/` → `assets/bodies/`
— 지금은 한신 · 항우 · 유방. `assets/bodies/<얼굴 이름>.res`가 있고 `main`(주인공)이면 `doll.gd`의 `carved_body`가 그 몸을 씀. `-- --old-body`를 주면 앞의 몸(견주기).
- 다시 만들기: `pip install bpy==5.3.1 scipy pillow`(python 3.13) → `dump_body.gd`(코드가 지은 몸을 겉면마다의 격자로) → `bake_body.py`(주름 셈 · 비늘 · 그늘, 약 40초) → `pack_body.gd`(.res) → `godot --import`. 망토는 `bake_cape.py`(누구나 함께 씀). 실행법은 파일마다 맨 위에.
- 그림 둘: `_nrm`(굴곡 RG) · `_mix`(R 그늘 · G 밝기 · B 닳음 · A 끈과 금실). 빛깔은 셰이더(`body.gdshader`의 `baked_col`)가 정점 색으로 칠하므로 옷 빛을 바꿔도 다시 굽지 않아도 됨. `.import`는 VRAM 압축(BPTC)과 밉맵을 켜 둠.
- 겪은 함정: 넉넉한 천을 그냥 구기면 잘게 자글거림 → 큰 주름의 길을 먼저 잡고 짧게 가라앉힐 것. 안쪽 몸과의 부딪힘은 천을 안으로 빨아들임(품이 꺼짐) → 제자리로 돌아오려는 약한 힘(`hold`)으로 품을 지킬 것(기록의 「품」 숫자로 확인). `--script`로 도는 도구가 미리 읽는 파일에서는 `Game.함수()`를 부르면 읽히지 않음.

- 항우만의 것: `wardrobe.gd`의 `beast`(어깨의 청동 짐승 얼굴 · 쇠 머리띠와 못 박은 상투관, `regalia.gd`의 `beast_shoulders` · `king_band`)와 `long`(쇳조각을 길게), `heroes.gd`의 `hem`(엮은 끈의 빛). 겉면을 지을 때 `tag`를 주면 `bake_body.py`가 그 이름으로 새김(`beast` · `studs`). 짐승 얼굴은 은 · 주나라 그릇의 무늬에서 떠올린 꾸밈이고, 이런 어깨 갑옷이 그때 있었다고 확인한 것은 아님.
- 옷장(`wardrobe.gd`)의 칸: `rim: "stud"`(못 박은 가죽 테두리 — 못은 셰이더 25번 무늬의 `m.b`), `jade`(허리의 옥패 자리), `low`(갑옷 자락을 얼마나 내릴지). `heroes.gd`의 `torn`(망토가 해진 정도) · `lining`(망토 안감).
- 빗어 올린 머리(`regalia.gd` `combed`): 이마의 머리선은 `ROOT_E`(높이) · `ROOT_R`(이마에서의 반지름 mm), 가닥과 윤기는 `hero_head.gdshaderinc`(`hh_strand` · `hh_shine`), 얼굴 그림 쪽의 머리선은 `face3d.gdshader`의 `swept`. 머리선이 곧은 줄이면 가발처럼, 고르게 번쩍이면 대머리처럼 보인다.
- 함정: 새로 구운 그림의 `.import`를 다른 사람 것에서 베끼면 uid가 겹쳐 그 사람의 그림이 나온다(uid · path 줄을 지우고 `--import`). GDScript에서 배열 속 `PackedVector3Array`에 `append`하면 복사본에만 들어간다. 셰이더의 `PROJECTION_MATRIX[1][1]`은 음수라 크기로 쓸 때 `abs`가 있어야 한다 — `ink_post`의 `foot`에도 같은 흠이 있어 몸 안쪽 먹선(`e2`)이 늘 꺼져 있다. 켜면 온 그림의 모습이 달라지므로 그대로 두었다.

## 붓으로 칠한 영웅(12/31, M4-10) `brush.gdshaderinc` · `brushwork.py` · `outline.gdshader` · `front_face.py`
— 지금은 유방 · 항우 · 한신. 초상의 수묵담채처럼 보이게 몸도 붓으로 칠함(빛나는 인형 느낌을 없애려고). 직접 움직일 때도, 부장이나 적으로 나와도 이 몸(`Heroes.paint`가 차림표에 섞어 줌). 남의 나라 편에 서면 망토만 그 편의 빛으로.
- **물감**: 색 = 종이 × (물감 ÷ 종이)^농담. 번쩍임이 없고, 해를 받는 면 · 가운데 · 그늘의 세 단으로 나누되 경계가 붓자국처럼 일렁임. 그늘에는 푸른 먹(살에는 묽은 대자)을 한 겹 더. 켜는 값은 `brushed`.
- **안쪽 붓선**: `bake_body.py`가 `brushwork.py`로 주름의 골 · 옷 가장자리 · 쇳조각의 테를 찾아 **선까지의 거리**로 `*_ink.png`에 구움(R 굵은 선 · G 가는 선 · B 농담 · A 남긴 종이). 거리라서 코앞에서도 또렷하고 그늘에서 굵어지며, 멀어지면 가는 선부터 거둠. 망토는 `cape_ink.png`(`bake_cape.py`).
- **바깥선**: 몸을 조금 부풀려 뒷면만 먹으로(`outline.gdshader`, 재질의 `next_pass`, 셈은 `ink_hull.gdshaderinc`). 모난 물건(칼 · 창 · 장식)은 `inkline.gd`의 `shell`이 모서리를 둥글린 겉껍질을 씀. 영웅이 타는 말도 같은 셈(`mannequin.gd`의 `_steed_ink`가 `soldier.gdshader`를 `INK_HULL`로 한 번 더 읽음).
- **얼굴**: 정면으로 다시 그린 붓그림(`tools/ai/front_faces.json`의 주문 → `front_face.py`)을 앞에서 비춤(`assets/faces/<이름>_front.webp`, `front_face`). 이마 · 머리선 · 귀밑머리 · 수염까지 그림 그대로라 이어 붙인 티가 없음. 귀밑머리가 끝나는 높이는 `front_burn`, 얼굴과 귀가 나뉘는 자리는 `front_side`(`faces3d.json`의 값).
- **옷의 빛깔은 정점에 구워짐** → `heroes.gd`의 `_look`이나 옷장의 색을 바꾸면 `tools/blender/bake_hero.sh`로 다시 구움(셋에 약 3분). 견주기만 할 때는 `dye.gd`의 표 + `redye.py`(30초), 싸움 화면의 끈 빛은 `look["cord"]`.
- **새 사람을 붓으로 칠하는 차례**: 정면 얼굴 그리기 → `front_face.py` → `heroes.gd`의 색 · `wardrobe.gd`의 줄 → `bake_hero.sh <godot> <bpy python> <폴더> 이름` → `hero_sheet.sh`로 시트를 찍어 네 쪽의 얼굴 · 수염 · 무기 · 손을 봄 → 싸움 화면.
- **시트**: `tools/blender/hero_sheet.sh <godot> <python> <폴더> [이름…]`(셋에 약 2분). 흉상 하나와 전신 네 쪽, 네 쪽이 너비의 70%, 바탕은 한 빛깔(#f5efe2). 자세와 카메라는 `look_view.gd`의 `--sheet`(`STAND` · `hero_full` · `hero_bust`).
- 겪은 함정
  - 셰이더에서 `varying`을 선언만 하고 채우지 않으면 자리가 밀려 **병사와 깃발의 색이 깨짐** → 붓칠의 varying은 `#define BRUSH_ON`을 한 셰이더에서만 생김.
  - 바깥선은 그림자를 그릴 때 꼭 접을 것(`IN_SHADOW_PASS`): 해에서 멀어 굵기가 수십 미터로 부풀어 들판에 어두운 띠가 졌음.
  - 먹선 후처리(`ink_post`)와 겹치면 잿빛 겹선이 생김 → 제 붓선이 있는 몸은 거칠기 0.765로 알리고, 후처리는 그 둘레를 비킴.
  - 함께 바꿀 것: 한 사람의 구운 파일은 넷(`.res` · `_nrm` · `_mix` · `_ink`)이 한 벌이라 하나만 옛것이면 무늬가 어긋남.

## 얼굴 그림의 눈과 입(12/30)
- 초상은 옆으로 비껴 본 얼굴이라 정면으로 펴면 먼 쪽 눈이 콧대에 가려 번짐 → `face3d.py --eyes`(항우 · 조구 · 용저 · 영포 · 주가). 온전한 눈이 없는 장평 · 이필은 이 길로 못 고침.
- 얼굴 점은 다문 입을 바탕으로 하므로 이를 드러낸 입은 입안이 늘어남 → `face3d.py --mouth longju`: 초상의 입을 짝지은 점(`MOUTH`)으로 옮기고, `data/faces3d.json`의 두 입술 사이도 붙임(`shut`). 둘 중 하나만 하면 이가 세로로 늘어남. 한 줄로 웃는 번목 · 하후영 · 낙가는 괜찮아 그대로 둠.
- 고친 뒤 꼭 게임에서 볼 것(`tests/visual/face_view.gd --who … --views headf`): 그림만 보면 늘어남이 안 보임.

## 빛과 재질(12/29, M4-4)
— 그림 재료를 더하지 않고 셈으로만 고급스럽게. 영웅 · 장수 · 병사 · 망토 · 띠 · 얼굴 · 깃발이 **같은 빛**(`sheen.gdshaderinc`의 `light()`)을 받음.
- `sheen.gdshaderinc`: 두 단으로 칠한 듯한 명암, 재질 `SH_CLOTH`·`SH_LACQUER`·`SH_STEEL`·`SH_GILT`…(x 번쩍임 · y 날카로움 · z 비단 윤기 · w 뒤에서 비치는 빛), `sh_bump`(높이로 면을 틀기), `sh_rim`(하늘빛이 도는 테두리), `sh_env`(하늘이 비침), `sh_dome`(아래를 보는 면의 그늘 → `AO`). **쓰는 셰이더의 `fragment()`는 `sh_mat`과 `sh_tan`을 꼭 채울 것**(비우면 쓰레기 값으로 번쩍임).
- `relief.gdshaderinc`의 `gp_height`: 무늬 번호마다의 높이(미터)와 재질. 비늘이 점보다 잘아지면 `sh_px`로 거둠(어른거림 방지). 높이는 조각의 가장자리에서 0으로 이어져야 함(튀면 흰 점이 생김).
- 이름 있는 장수의 꾸밈: 망토의 성(姓) 한 글자 `Wardrobe.CREST` → `cape.gdshader`의 `crest`, 옷단과 소맷부리의 금실 구름무늬 `body.gdshader`의 `sewn`(쉬는 자세의 높이 0.50~0.64 · 팔 0.485~0.580), 칼날의 마름모 암문(`garb_pattern`의 34).
- 후처리 `ink_post.gdshader`: 거칠기 0.7~0.9는 **몸**으로 보고 가까울수록 제 빛깔과 부드러운 명암을 남김(새 재질을 만들 때 사람은 0.8, 땅과 건물은 1.0). 땅안개 · 구름 그늘 · 해무리는 `air`·`air_col`·`sun_dir`·`sun_col`(`weather.gd`의 `_air`, 날씨마다 `AIR`). 지휘 화면(하늘)에서는 `rise`가 안개를 걷음. 테두리 빛의 전역 값 `rim_sky`도 여기서 줌.
- 번짐(glow)은 1을 넘는 밝기에만: 불의 속 · 불티 · 칼빛 · 해를 받은 쇠와 금. 종이빛은 1 아래라 번지지 않음. 그림 품질 '낮음'에서는 끔(`env`의 표시 `glow`를 보고 `Game.fit_view`가).
- 하늘과 먼 산(12/29): 지평선의 빛깔은 배경색(`SKY`의 `bg`), 꼭대기는 `weather.gd`의 `ZENITH`(날씨마다, 하루가 흐르거나 큰 바람이 불면 `_top`), 구름은 `ink_post`가 하늘인 점(z > 600)에만 그림. 산 고리 셋(`_build_mountains`)은 **앞의 두 겹이 낮아야** 싸울 때의 카메라(내려다봄)에서 능선이 보임 — 높으면 산허리만 보여 회색 장막이 됨. 안개가 짙은 날은 `haze`가 산도 묻음(안 그러면 안개에 묻힌 성이 짙은 산 앞에 오려 붙인 듯 뜸). 먼 산(z > 165)은 먹의 농담으로 바꾸지 않고 제 빛깔을 남김.
- 나는 화살은 `fx.gd`의 `bolt_mat`: 멀리서는 굵게, 카메라 곁에서는 진짜 굵기로(굵은 막대처럼 보이던 것).
- 땅에 남은 창 · 방패 · 화살은 `traces.gd`가 짓고 `fallen.gdshader`가 칠함: 정점 색의 알파 = 재질(1 편의 빛깔 · 0.75 쇠 · 0.5 나무 · 0.25 깃), 편의 빛깔은 `INSTANCE_CUSTOM`. 방패의 윤곽은 병사가 든 것(`gear.gd`의 `SHIELD`)을 그대로 씀. 이 셰이더는 뒷면의 법선을 뒤집으므로 **앞면이 시계 방향으로 감기게** 면을 짤 것(거꾸로면 빛이 반대쪽에서 듦).
- 성벽 가까이의 카메라: `works.gdshader`는 화면 가운데를 가리는 벽만 점으로 비우고, 문루 앞을 지날 때만 `cut_wide`로 넓게 비움(`siege.gd`의 `_tower_tick`). 화면 가의 문루까지 비우면 모래처럼 흩어져 보임.
- 일기토의 뒤 흐림은 `battle.lens(거리)`(0 = 끔). 해 그림자 그림은 '높음'에서 4096.

## 병사 굽기 `mannequin.gd` · `soldier.gdshader`
`src/render/mannequin.gd` 위의 것들을 불러 병사(`crowd_mesh`, 다섯 병종 × 가까운 · 먼)와 장수(`body_mesh`)를 짓고, 군중용 애니메이션을 그림 한 장(뼈 행렬)으로 굽기(`bake`, "A+B"는 두 동작 잇기). 병종 표 `CROWD_CLIPS`. `soldier.gdshader`가 그 그림으로 GPU에서 뼈를 움직임(INSTANCE_CUSTOM = 동작·진행·난수·편+번쩍임). 머리·얼굴은 픽셀마다(`body_pattern.gdshaderinc`의 `head_color`).

- 병사의 동작 번호(INSTANCE_CUSTOM.x): 0 서기 · 1 걷기 · 2 공격 · 3 맞음 · 4 쓰러짐 · 5 패주 · 6 날아감 · **7 병기를 민다**(12/30: `folk.gd`의 "shove", 무기는 등에 진다. 진행은 병기가 간 거리 `push_stride`에 맞추므로 발이 미끄러지지 않음).
- **일기토의 말**(12/30, `mannequin.gd`의 `steed_*`): 기병의 메시에서 탄 사람을 뺀 것. 말의 뼈만 따로 굽고(`steed_anim`, 14ms — 기병 굽기에 얹으면 1.8초가 듦) 동작은 서기 0 · 달리기 1 · 앞발 들기 2(원본에 없어 `_rear_pose`로 지음) · 걷기 7. 탄 사람은 `seat(동작, 진행)`이 주는 안장의 자리와 기울기를 따라감.

## 수묵 후처리와 땅의 셰이더 `src/render/*.gdshader`
`src/render/*.gdshader` 수묵 후처리(`ink_post`), 땅(`ground` 질감 섞기·바둑판 무늬 숨기기)·풀(`grass` 바람)·강·산·깃발·병사·몸(`body`). 일기토의 먹 그림자와 붉은 해는 `ink_post`의 `sil · sil_far · sil_sun`, 달릴 때 가장자리의 붓 줄은 `rush`, 부딪는 순간의 번쩍임은 `hot`(`duel.gd`의 `_ink`가 넣고 끝나면 0으로 — 0이 아니면 싸움 화면이 그대로 물듦). 화면 전체 후처리는 불투명 물체 뒤에 그려지므로 반투명 효과는 render_priority 10. 계단 현상은 SMAA로 없앰(MSAA를 켜면 후처리가 읽는 깊이·법선이 비어 먹선이 사라짐). 글자 굵기는 `FontVariation.variation_opentype`에 `name_to_tag("wght")`로 넣어야 먹음.

## 전장의 그림과 그리는 양(12/30, M4-6)
- 땅(`ground.gdshader`): 번진 먹(`damp`, 가장자리가 한 번 더 짙음) · 풀빛(`moss`) · 마른 붓 결(`sweep`). 병사(`soldier.gdshader`): 아래로 갈수록 짙은 먹, 치마의 주름(무늬 21). 흙먼지나 바랜 빛을 세게 섞으면 붉은 옷이 분홍으로 뜨니 조심.
- 맑은 날의 빛은 `battlefield.gd`와 `weather.gd`의 `SKY["clear"]` 두 곳이 같은 값이어야 함.
- 가까운 병사의 그림자는 먼 모델로만 드리움(`crowd.gd`의 `mm_shade`, SHADOWS_ONLY): 들판 싸움의 삼각형 464만 → 338만. 품질마다 해 그림자 거리(`QUALITY`의 `sun`) 110 · 80 · 55m. 처음 품질은 그래픽카드 갈래로 고름(`Game._guess_quality`: 내장 = 보통, 없음 = 낮음).
- 글씨 없는 전장 사진: `--jump battle … --bare --shot`.
- 먼 산(`mountain.gdshader`): 바위 결(부벽준), 옅은 먹 한 겹(없으면 눈 덮인 산처럼 희다), 앞 두 겹에 선 소나무(`pine`: 칸마다 하나, 뿌리가 산마루 아래일 때만), 산허리의 안개 띠. 결을 비탈 기울기로 크게 비틀면 소용돌이 무늬가 된다.
- 들: 풀숲은 제 주사위(`own`)로 심는다 — 온 게임의 `randf`를 더 쓰거나 덜 쓰면 싸움 시험의 우연이 달라진다. 두 진을 잇는 오솔길과 물웅덩이는 셰이더(웅덩이는 낮은 땅에만). 붓 결(`sweep`)은 높이 오르면 걷는다(지휘 화면에서 빗금무늬가 된다).
- 해(12/30): 판이 아니라 `ink_post`가 하늘에 그린다(`sun_at` · `sun_r` · `halo_k`, 구름이 덮는다). 밤의 달만 옛 판. 날씨마다의 황토빛 · 흙먼지는 `weather.gd`의 `GRADE`, 흙먼지 빛깔은 `DUST`, 가장자리는 `vignette`.
- 발밑(`contact.gdshader`): 땅에서는 접지 그늘, 얕은 강에서는 발목의 물무늬. 병사는 부대의 인스턴스 자리를 그대로 받으므로 품이 거의 들지 않는다. 물 높이는 전역 값 `ford` · `ford_line`(`flood.gd`의 `_push`가 넣고 `lay_bed`가 지움). 미리 곱한 섞기라 어둡게도 밝게도 된다.
- 땅의 자국(`ground.gdshader`의 `ruts` · `prints` · `stones`, 모두 `detail`이 0이면 꺼짐 = 「낮음」).
- 강물(`flood.gd`의 `calm`): 값 잡음을 길게 늘이면 네모난 얼룩(회색 위장 무늬)이 되므로 기울기 잡음(`grad`)과 붓 줄(`stroke`)로. 사나운 물은 옛 그림 그대로 `rage`로 섞는다. 물이 불투명해 다리가 잘려 보이므로 여울은 얕게(`LEVEL_FORD` -0.70).
- 가려진 영웅(`xray.gdshader`, `doll.xray`): 앞을 막은 것이 `own`(0.75m)보다 멀면 금빛 그림자를 비춘다. 직접 움직이는 영웅에게만, 볼거리와 일기토에서는 끈다(`battle.gd` `_veil_tick`).
- 한군의 옷은 어두운 쪽으로만 가라앉힐 것: 잿빛을 섞으면 분홍으로 뜬다.
