# AI로 만든 얼굴·목소리의 재료

운영자 승인(2026-12-22)에 따라 그림이나 소리를 만들어 내는 AI는 **인물 얼굴과 목소리에만** 씁니다. 도시·건물·지도·음악·효과음에는 쓰지 않습니다(글·코드·악보는 Claude가 씀). 공개용 목록은 `docs/AI_DISCLOSURE.md`, 라이선스는 `CREDITS.md`.

| 파일 | 하는 일 |
| --- | --- |
| `portraits.py` | 인물마다 그림 주문(얼굴 생김·옷·머리). 고증 근거는 `docs/history.md` 12절 |
| `guest_faces.json` | M4-5의 새 사람 106명의 그림 주문(씨앗과 생김새). `paint.py order`가 `portraits.py`의 화풍 글을 붙여 씀 |
| `paint.py` | 얼굴을 그림(FLUX.2 klein 4B, CPU만으로 한 장 약 40초) |
| `portrait_fix.json` | 원본에 멋대로 그려진 낙관·글씨를 지울 자리. 흰 바탕은 `blank`, 옷 위에 남은 낙서 같은 획은 `ink`(둘레 색으로 메움) |
| `alt_jobs.py` | 초상의 얼굴 자리를 잘라 본으로 주고 '눈 감고 입 벌린 같은 얼굴' 주문을 만듦(눈 깜박임과 말할 때 입). 수염 없는 사람은 `BARE`, 콧수염만 있는 사람은 `LIP`에 적어야 없던 수염이 생기지 않음. 결과 PNG는 `finish_portraits.py`의 둘째 인자 폴더에 |
| `finish_portraits.py` | 원본 PNG → `assets/portraits/<인물>.webp`(흰 바탕) + 눈·입 조각 `<인물>_t.webp` + `data/portraits.json`(얼굴·눈·입 자리 — 눈·입은 원본과 달라진 곳을 찾아 정함). 조각의 살빛을 원본에 맞춤. 폴더에 없는 인물의 자리는 그대로 둠 |
| `mouth_marks.py` | 입술의 가운데·위·아래·너비·다문 금(`"lips"`)과 웃어서 이가 보이는 사람(`"grin"`)을 찾아 `data/portraits.json`에 적음(finish_portraits.py가 끝에 부름). 못 찾는 사람은 `portrait_fix.json`에 직접 |
| `face3d.py` | 초상의 얼굴을 정면으로 펴서 전장 영웅의 입체 얼굴로 → `assets/faces/<인물>.webp` · `data/faces3d.json`. 초상을 바꾸거나 새 사람을 더하면 `src/render/wardrobe.gd`의 표에 한 줄(머리·관·수염·옷)을 적고 다시 돌림. 이마가 드러나는 사람(`BARE`, 지금은 우희)은 이마에 걸친 머리카락을 걷은 그림이 됨 — 이마만 다시 할 때는 `face3d.py --brow yuji`(MediaPipe 없이 됨). 번진 먼 쪽 눈은 `--eyes 이름,…`, 이를 드러낸 입은 `--mouth longju`(역시 MediaPipe 없이). 확인: `tests/visual/face_view.gd` |
| `front_faces.json` · `front_face.py` | (12/31) **붓으로 칠한 영웅의 정면 얼굴**: 초상을 본(`ref`)으로 정면을 다시 그리는 주문과 씨앗 → `paint.py k tools/ai/front_faces.json 원본` → `MP=<mediapipe가 든 폴더> python front_face.py liubang=원본/liubang.png,…` → `assets/faces/<인물>_front.webp`(768×1280, 앞에서 본 머리의 자리 그대로). 이마 · 머리선 · 귀밑머리 · 수염까지 그림 그대로 옮김. 살펴볼 것: 두 눈의 크기가 같은지, 얼굴이 정말 정면인지(기울면 이마가 비뚤어짐) |
| `voices_src.py` | 대사(인물 → 대사 이름 → 글) → `data/voices.json` |
| `acting.py` | **연기 지시**. `CAST`(영어)·`ZH`(중국어) 사람마다 본 목소리의 주문(몸집·나이·소리결·성품)과 사람됨, `TYPE` 사람됨마다 바라는 높이·나이·걸걸함·굵기, `ACT`(영어)·`ACT_ZH`(중국어) 대사마다의 장면·감정·행동, `MOOD` 감정을 잘못 짚는 대사 바로잡기, `BIG` 감정마다 연기를 크게 하는 말. 그냥 돌리면 지시가 없는 대사를 알려 줌 |
| `voice/` | 녹음 도구(VoxCPM2). `cast.py` 본 목소리 주문·고르기와 감정 본보기 → `act.py` 녹음 → 재는 자 다섯: `ear.py`(높이·무게·같은 사람인지) · **`man.py`(남자가 여자처럼 들리지 않는지 — 12/25)** · `match.py`(나이·떨림·걸걸함·굵기·용맹·호탕·슬픔·분노) · `check.py`(자연스러움·받아쓰기) · `traits.py`(성우의 말투, 참고) → `fit.py`(그 사람과 상황에 맞는지 한 점수로) → `takes.py` 여러 번 녹음한 것 가운데 고르기 → `lips.py` 소리와 글자를 맞춰 입 모양 표. `moods.py`는 대사의 감정을 넷(차분·외침·슬픔·웃음)으로 나눔. `accent.py`는 받아쓰기 모델이 그 글을 얼마나 또렷하게 듣는지(외국 말투가 섞였는지) 잼 |
| `voice_refs/` | 고른 **본 목소리**(인물마다 한 개)와 그 글 `refs.json`. 나중에 대사를 더할 때 같은 목소리로 이어 녹음하는 데 씀 |
| `finish_voices.py` | 녹음 WAV → `assets/voice/<인물>/<대사 이름>.ogg`(앞뒤 빈 소리 자르기, 방 울림. **크기·누르기·쉼은 감정마다, 가슴소리는 사람됨마다 다르게** — 모든 대사를 같은 크기로 맞추면 기껏 실은 감정이 사라짐) |

## 지킬 것
- 실제 사람(배우·성우·유명인)의 얼굴이나 목소리를 흉내 내라고 주문하지 않습니다.
- 다른 게임·만화·드라마·화가의 이름을 주문에 넣지 않습니다.
- 새 그림을 넣으면 `portraits.py`의 주문과 씨앗을 같이 고쳐 둡니다.
- 화가·성우의 작업으로 바꿀 때는 **같은 파일 이름**으로 갈아 끼우면 됩니다. 그림은 640×832(`_t.webp`가 있으면 함께 지움), 소리는 모노 Ogg.

## 대사를 더하거나 바꿀 때
1. `voices_src.py`의 `V`(또는 `SKILL`)에 줄을 넣고 `python3 tools/ai/voices_src.py` → `data/voices.json`. `acting.py`의 `ACT`(영어)와 `ACT_ZH`(중국어)에 그 줄의 연기 지시를 넣음 — '어떤 자리에서 무엇을 하며 어떤 마음으로'까지. 웃음·한숨·외침·머뭇거림은 글에도 살려 씀("하하하!", "크윽…", 느낌표, 말 사이의 줄임표와 쉼표) — 지시만으로는 잘 안 나옴.
2. 모델 받기: `openbmb/VoxCPM2`(Apache 2.0)를 `<모델 폴더>/voxcpm2`에. 재는 데 `openai/whisper-large-v3-turbo` → `whisper`, UTMOS → `utmos/utmos_cpu.jit`, WeSpeaker(CC-BY 4.0) → `wespk`, `laion/voiceclap-commercial`(CC BY 4.0) → `vclap`. 파이썬: `torch`, `voxcpm`, `transformers`, `librosa`, `soundfile`, `onnxruntime`. 재는 모델은 게임에 들어가지 않음.
3. `export HF_HUB_OFFLINE=1 AI_MODELS=<모델 폴더>` 뒤 `tools/ai/voice/`에서(본 목소리 표는 `../voice_refs/refs.json`)
   - 주문과 녹음: `python takes.py order 주문.json ../voice_refs/refs.json 3 [인물 또는 인물__대사 …]` → `python act.py 주문.json 폴더 16`. 홀수 번째는 중국어 지시(외침·낮고 늙은 소리에 셈), 짝수 번째는 영어 지시(울음·떨림에 셈), 셋째부터는 본보기에 이어 말하게 함.
   - 재기: `python match.py 폴더` · `python ear.py 폴더` · `python man.py 폴더` · `python check.py 폴더 주문.json --sound`(셋을 함께 돌려도 됨) → 나은 것 둘만 추려 받아쓰기: `python takes.py short ../voice_refs/refs.json 폴더 2` → `python check.py 폴더 주문.json --only 폴더/short.json`(받아쓰기가 가장 느림)
   - 고르기: `python takes.py choose 고른폴더 ../voice_refs/refs.json 폴더 [폴더 …]`. 글이 틀렸거나, 목소리가 멀어졌거나, **감정이 모자란** 줄은 `고른폴더/again.json`에 남음 → `TAKE=3 python takes.py order 주문.json … 2 --again 고른폴더`로 그 줄만 다시.
   - **많은 대사를 새로 녹음할 때는 두 번에 나눔**: ① 모든 대사를 두 번씩(중국어·영어) 녹음해 고르고 `python takes.py bind 본목소리.json 고른폴더`로 사람과 감정마다 가장 잘된 대사를 본보기에 적음 → ② 모자란 줄만(`--again`) 그 본보기에 이어 말하게 함.
   - 본 목소리나 본보기가 바뀌었으면 `python keep.py 본목소리.json`으로 `voice_refs/`에 남김.
4. `python tools/ai/finish_voices.py <고른폴더>` → `python tools/ai/voice/lips.py [인물__대사 …]` → `godot --headless --path . --import`.
   - 480줄 모두의 입 모양을 다시 만들 때는 `lips.py --part 1/2`와 `2/2`를 함께 → `lips.py --join 2`. 한 갈래가 기억 공간을 4.7GB까지 쓰므로 이 환경(13GB까지)에서는 두 갈래가 한도(셋을 돌리다 하나가 꺼진 적이 있음).
- CPU만으로 1초 말에 약 1~1.5초(네 코어, 16줄 묶음). 모델 하나가 기억 공간 약 7GB를 쓰니 한 번에 하나만.

## 새 사람의 목소리를 만들 때 (12/24에 알아낸 것)
`cast.py order` → 녹음 → 재기 → `cast.py pick` → `cast.py moods`(외침·슬픔·웃음을 같은 목소리로 한 번씩) → 녹음 → 재기 → `cast.py bind`.
- **견본 글은 '평소에 하는 말'로, 느낌표와 웃음 없이.** 싸움·자랑·한탄을 읽히면 저절로 외쳐서 소리가 두 배 가까이 높아지고(100Hz대 → 300Hz대) 걸걸한 장수가 새된 목소리가 됨.
- 주문에 loud·booming·roaring·ringing을 쓰지 않음. 몸집·나이·소리결(thick, gravelly, husky)·성품만. 외침은 그 목소리가 정해진 뒤 대사에서.
- 다듬는 걸음(steps)은 22. 10걸음보다 자연스럽고 외침이 덜 새됨.
- **연기 지시는 영어와 중국어로.** 같은 대사 13줄을 셋으로 시켜 재 보니 연기의 크기가 영어 2.2 · 중국어 2.1 · 우리말 0.9(보통 사람보다 몇 배 벗어났는지). 외침과 낮고 늙은 소리는 중국어, 울음과 떨림은 영어가 셈. 우리말 지시는 쓰지 않음.
- 노인은 점잖게 아뢰는 글("이 늙은이가 한 말씀…")과 **중국어 지시**(`acting.py`의 `ZH`)로 뽑은 것이 가장 낮고 늙음. "허어…"로 여는 글이나 우리말 지시는 젊고 높게 나옴. 대사는 언제나 우리말.
- 본 목소리 하나를 고르기 전에 외침·슬픔·웃음 대사를 두세 번씩 시켜 볼 것: 차분할 때 좋은 목소리가 외치면 새되거나, 울면 다른 사람이 되는 일이 많음(후보 넷 가운데 하나둘).
- **이어 말하기**(고른 녹음을 앞에 두고 그다음 말을 하게 함, `prompt`)가 본 목소리만 줄 때보다 자연스럽고 닮음(번쾌: 자연 2.7 → 3.2, 닮음 .69 → .80). 아주 짧은 말("알겠다")은 가끔 딴 사람처럼 나오므로 닮음으로 걸러 내고, 이어 말하지 않은 것도 한 번은 녹음해 둠.
- **운영자가 고른 것**: 1차(차분한 견본)에서는 자연스러움이 높은 쪽(3.1~3.7)이었지만, 연기가 들어간 2차에서는 다섯 사람 모두 **더 거칠고 감정이 큰 쪽**이었고 그래도 "연기를 더 크게"였음. 자연스러움보다 연기에 무게를 둘 것(`takes.py`의 `score`).
- **남자가 여자처럼 들리지 않게**(12/25 운영자: "신양 목소리 얼굴은 남잔데 여자 목소리가 남 조분도"): 높이의 범위만으로는 걸러지지 않음. `man.py`가 높낮이 · 목의 길이 · 지문을 섞어 재고(-0.2를 넘으면 다시), `takes.py`가 고를 때 함께 봄. 본 목소리를 새로 뽑을 때는 주문에 'deep chest voice, thick neck, low pitch'처럼 **목과 가슴**을 적고, 셋 넷을 뽑아 가장 낮은 것이 아니라 man.py가 가장 낮은(남자다운) 것을 고름. 배에 실린 것 모두: `python man.py game`. 같은 본 목소리라도 **지시가 소리를 끌어올리면** 다시 여자 쪽이 됨 — '목이 터지게(声嘶力竭)', '높아졌다 낮아졌다(忽高忽低)', '키득거리며(嘿嘿怪笑)'로 시킨 외침과 웃음이 그랬음. '목소리를 눌러 낮게, 높이지 않고(压低嗓门, 不拔高)', 'low rumbling bark, never raising the pitch'로 바꾸니 열에 여섯이 남자다워짐.
- **외침은 배에서 낮게**(12/26): 외침(e)의 지시에 붙는 "목이 찢어지게(声嘶力竭)"는 목소리에 따라 300Hz까지 높아져 여자처럼 들림(유방의 "자, 다들! 밥값은 해야지!"가 네 번 다 그랬음). 그런 줄은 `voices_xingyang.py`의 `GROWL`에 적어 "배에서 낮게 뿜는다(从丹田里发出低沉沙哑的吼声，绝不尖叫，不拔高)"로 바꾸고, 외침 본보기가 아니라 차분한 본 목소리에 이어 말하게 함. 고르는 자(`takes.py`의 `HEAVY`)도 여자처럼 들림 · 딴 사람 같음 · 글 틀림을 "연기가 조금 작음"보다 훨씬 무겁게 침 — 전에는 연기가 크다는 까닭으로 그런 녹음이 뽑히곤 했음. 이미 실어 좋다는 말을 들은 외침은 -4~+0.9였으니 견줄 때 참고.
- **속삭임 거르기**(12/26): 조용한 대사는 가끔 목청이 아예 울리지 않는 속삭임으로 녹음됨(높이를 재는 자가 엉뚱한 값을 냄). `man.py`의 `low`(60~400Hz에 실린 힘의 몫)가 0.013 아래면 `takes.py`가 "속삭임"으로 거름.
- **울림**(`ear.py`의 `voi`, 소리가 큰 토막 가운데 목청이 울린 몫)이 0.6 아래면 늙은 목소리가 아니라 쉰 숨소리뿐임(나이는 130으로 재어짐). 운영자가 고른 목소리는 .67~.89. 슬픈 대사만 .5까지 봐줌.
- 슬픈 대사에는 '용맹한 대장' 같은 성품을 주문에 넣지 않음(`acting.py`의 `SAD`: 나이와 소리결만). 넣으면 배고픈 이야기도 씩씩하게 읽음.
- 주문을 따르는 세기(cfg)는 2로 넉넉함. 24줄을 짝지어 재 보니 3으로 올려도 연기가 커지지 않음(2.20 → 1.99). 연기를 키우는 것은 글(웃음·한숨·끊어 말하기)과 장면을 그리는 지시.
- 노인을 'frail·thin·shaky·기운 없이'라고 시키면 여자나 아이처럼 높은 소리가 됨. 언제나 'low, hoarse, creaky old MAN's voice'에 떨림과 느림을 더할 것. 늙게 들리는 데는 느린 말이 가장 크고, 소리를 억지로 떨리게 하거나 숨을 섞는 가공은 거의 효과가 없이 부자연스러워지기만 함.

## 얼굴을 새로 그릴 때 (12/30에 다시 갖춤 — 그래픽 카드 없이)
1. 갖추기(약 5분, 디스크 20GB): 빈 폴더에 `python3 -m venv v` → `v/bin/pip install torch diffusers transformers accelerate opencv-python-headless` → `hf download black-forest-labs/FLUX.2-klein-4B --local-dir k`(Apache 2.0). GGUF로 줄인 모델은 이 환경에서 여섯 배 넘게 느려 쓰지 않음.
2. `paint.py order 주문.json` → `paint.py k 주문.json 원본`. 한 장에 약 40초, 백 장이면 한 시간 남짓이니 뒤에서 돌림.
3. **작은 그림으로 모아 눈으로 봄**. 자주 나오는 흠: 단추 달린 옷 · 현대 군모 · 서양 판금 갑옷(→ 주문에 `Qin-dynasty lamellar armor …`과 `guest_faces.json`의 `clothes`를 꼭 붙임), 가짜 낙관(→ `portrait_fix.json`의 `blank`). 짧게 적으면 다른 시대 것이 나오는 말: `cap` · `hat`(야구 모자 · 챙 넓은 모자), `crown`(서양 왕관), `hood`(단추 달린 두건), `books`(종이책), `cup`(손잡이 달린 찻잔), `map`(인쇄한 지도) → `cloth headwrap` · `topknot` · `crossed-collar robe` · `rolled bundles of narrow bamboo slips`처럼 **모양을 적음**(12/30에 스물다섯 장을 다시 그림).
4. 얼굴 자리 재기: `finish_portraits.py 원본 - <haarcascades 폴더>`(폴더는 `cv2.data.haarcascades`) → 눈 감은 얼굴의 주문: `alt_jobs.py 원본 조각 인물…` → `paint.py k 조각/jobs.json 조각` → 다시 `finish_portraits.py 원본 조각 <haarcascades 폴더>`. 수염이 없는 사람은 먼저 `alt_jobs.py`의 `BARE`에. 가는 콧수염만 있으면 `LIP`, 굵은 콧수염만 있으면 `THICK`(가늘다고 적으면 감은 얼굴의 콧수염이 줄어 말할 때마다 깜박임). 얼굴을 못 찾거나 손까지 얼굴로 잡으면 `portrait_fix.json`의 `face`에 네모를 적음. 마무리는 옛 사람의 입 자리도 다시 재서 값이 조금 바뀌니, `data/portraits.json`에서 옛 사람 것은 되돌림.

## 그림을 새로 넣은 뒤
1. `godot --headless --path . --import`
2. 작은 칸에서도 고르게 보이게 밉맵을 켭니다: `sed -i 's/mipmaps\/generate=false/mipmaps\/generate=true/' assets/portraits/*.import`
3. 다시 `--import`
4. 서명·낙관·글씨처럼 보이는 자국이 없는지 봅니다: 그림 아래쪽 4분의 1의 대비를 키워 한 장에 모아 눈으로 확인(12/26에 조구·전광·이좌거에서 하나씩 찾아 지움 — 줄여 놓으면 안 보임).
