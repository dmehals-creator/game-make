# AI로 만든 얼굴·목소리의 재료

운영자 승인(2026-12-22)에 따라 **인물 얼굴과 목소리에만** 생성형 AI를 씁니다. 도시·건물·지도·음악·효과음에는 쓰지 않습니다. 공개용 목록은 `docs/AI_DISCLOSURE.md`, 라이선스는 `CREDITS.md`.

| 파일 | 하는 일 |
| --- | --- |
| `portraits.py` | 인물마다 그림 주문(얼굴 생김·옷·머리). 고증 근거는 `docs/history.md` 12절 |
| `portrait_fix.json` | 원본에 멋대로 그려진 낙관·글씨를 지울 자리 |
| `alt_jobs.py` | 초상의 얼굴 자리를 잘라 본으로 주고 '눈 감고 입 벌린 같은 얼굴' 주문을 만듦(눈 깜박임과 말할 때 입). 수염 없는 사람은 `BARE`, 콧수염만 있는 사람은 `LIP`에 적어야 없던 수염이 생기지 않음. 결과 PNG는 `finish_portraits.py`의 둘째 인자 폴더에 |
| `finish_portraits.py` | 원본 PNG → `assets/portraits/<인물>.webp`(흰 바탕) + 눈·입 조각 `<인물>_t.webp` + `data/portraits.json`(얼굴·눈·입 자리 — 눈·입은 원본과 달라진 곳을 찾아 정함). 조각의 살빛을 원본에 맞춤. 폴더에 없는 인물의 자리는 그대로 둠 |
| `mouth_marks.py` | 입술의 가운데·위·아래·너비·다문 금(`"lips"`)과 웃어서 이가 보이는 사람(`"grin"`)을 찾아 `data/portraits.json`에 적음(finish_portraits.py가 끝에 부름). 못 찾는 사람은 `portrait_fix.json`에 직접 |
| `voices_src.py` | 대사(인물 → 대사 이름 → 글) → `data/voices.json` |
| `acting.py` | **연기 지시**. `CAST` 초상의 나이에 맞춘 본 목소리와 바라는 높낮이, `BASE`·`ACT` 대사마다의 감정·힘·빠르기. 그냥 돌리면 지시가 없는 대사를 알려 줌 |
| `voice/` | 녹음 도구(VoxCPM2). `cast.py` 본 목소리 주문·고르기 → `act.py` 녹음 → `ear.py`(높이·무게·억양·감정·같은 사람인지) · `check.py`(자연스러움·받아쓰기) → `takes.py` 여러 번 녹음한 것 가운데 고르기 → `lips.py` 소리와 글자를 맞춰 입 모양 표. 전에 쓰던 `design.py`·`clone.py`·`pick.py`(Qwen3-TTS)도 그대로 있음 |
| `voice_refs/` | 고른 **본 목소리**(인물마다 한 개)와 그 글 `refs.json`. 나중에 대사를 더할 때 같은 목소리로 이어 녹음하는 데 씀 |
| `finish_voices.py` | 녹음 WAV → `assets/voice/<인물>/<대사 이름>.ogg`(앞뒤 빈 소리 자르기, 가슴소리·방 울림, 크기 맞추기) |

## 지킬 것
- 실제 사람(배우·성우·유명인)의 얼굴이나 목소리를 흉내 내라고 주문하지 않습니다.
- 다른 게임·만화·드라마·화가의 이름을 주문에 넣지 않습니다.
- 새 그림을 넣으면 `portraits.py`의 주문과 씨앗을 같이 고쳐 둡니다.
- 화가·성우의 작업으로 바꿀 때는 **같은 파일 이름**으로 갈아 끼우면 됩니다. 그림은 640×832(`_t.webp`가 있으면 함께 지움), 소리는 모노 Ogg.

## 대사를 더하거나 바꿀 때
1. `voices_src.py`의 `V`(또는 `SKILL`)에 줄을 넣고 `python3 tools/ai/voices_src.py` → `data/voices.json`. `acting.py`의 `ACT`에 그 줄의 연기 지시(영어)를 넣음.
2. 모델 받기: `openbmb/VoxCPM2`(Apache 2.0)를 `<모델 폴더>/voxcpm2`에. 재는 데 `openai/whisper-large-v3-turbo` → `whisper`, UTMOS → `utmos/utmos_cpu.jit`, WeSpeaker(CC-BY 4.0) → `wespk`, emotion2vec+ large → `e2v`. 파이썬: `torch`, `voxcpm`, `transformers`, `librosa`, `soundfile`, `onnxruntime`, `funasr`. 재는 모델은 게임에 들어가지 않음.
3. `export HF_HUB_OFFLINE=1 AI_MODELS=<모델 폴더>` 뒤 `tools/ai/voice/`에서
   `python takes.py order 주문.json ../voice_refs/refs.json 3 [인물 또는 인물__대사 …]` → `python act.py 주문.json 폴더 16` → `python ear.py 폴더` → `python check.py 폴더 주문.json` → `python takes.py choose 고른폴더 ../voice_refs/refs.json 폴더`.
   글이 틀렸거나 목소리가 멀어진 줄은 `고른폴더/again.json`에 남음 → `TAKE=4 python takes.py order …`처럼 다른 씨앗으로 그 줄만 다시.
4. `python tools/ai/finish_voices.py <고른폴더>` → `python tools/ai/voice/lips.py [인물__대사 …]` → `godot --headless --path . --import`.
- 외치는 말도 "낮은 데서 끌어올린 힘으로(stays low, never shrill)"라고 적을 것. "외친다·신났다"만 적으면 높고 갈라진 소리가 남.
- CPU만으로 1초 말에 약 1~1.5초(네 코어, 16줄 묶음). 모델 하나가 기억 공간 약 7GB를 쓰니 한 번에 하나만.

## 그림을 새로 넣은 뒤
1. `godot --headless --path . --import`
2. 작은 칸에서도 고르게 보이게 밉맵을 켭니다: `sed -i 's/mipmaps\/generate=false/mipmaps\/generate=true/' assets/portraits/*.import`
3. 다시 `--import`
