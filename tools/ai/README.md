# AI로 만든 얼굴·목소리의 재료

운영자 승인(2026-12-22)에 따라 **인물 얼굴과 목소리에만** 생성형 AI를 씁니다. 도시·건물·지도·음악·효과음에는 쓰지 않습니다. 공개용 목록은 `docs/AI_DISCLOSURE.md`, 라이선스는 `CREDITS.md`.

| 파일 | 하는 일 |
| --- | --- |
| `portraits.py` | 인물마다 그림 주문(얼굴 생김·옷·머리). 고증 근거는 `docs/history.md` 12절 |
| `portrait_fix.json` | 원본에 멋대로 그려진 낙관·글씨를 지울 자리 |
| `alt_jobs.py` | 초상의 얼굴 자리를 잘라 본으로 주고 '눈 감고 입 벌린 같은 얼굴' 주문을 만듦(눈 깜박임과 말할 때 입). 수염 없는 사람은 `BARE`, 콧수염만 있는 사람은 `LIP`에 적어야 없던 수염이 생기지 않음. 결과 PNG는 `finish_portraits.py`의 둘째 인자 폴더에 |
| `finish_portraits.py` | 원본 PNG → `assets/portraits/<인물>.webp`(흰 바탕) + 눈·입 조각 `<인물>_t.webp` + `data/portraits.json`(얼굴·눈·입 자리 — 눈·입은 원본과 달라진 곳을 찾아 정함) |
| `voices_src.py` | 목소리 주문표(나이·높낮이·소리결…)와 대사 → `data/voices.json` |
| `voice/` | 녹음 도구. `castjobs.py` 후보 주문 → `design.py` 목소리 디자인 → `check.py` 재기 → `pick.py` 고르기 → `clone.py` 모든 대사 녹음 → `check.py` 다시 재기 |
| `voice_refs/` | 고른 **본 목소리**(인물마다 한 개)와 그 글 `refs.json`. 나중에 대사를 더할 때 같은 목소리로 이어 녹음하는 데 씀 |
| `finish_voices.py` | 녹음 WAV → `assets/voice/<인물>/<대사 이름>.ogg`(앞뒤 빈 소리 자르기, 크기 맞추기) |

## 지킬 것
- 실제 사람(배우·성우·유명인)의 얼굴이나 목소리를 흉내 내라고 주문하지 않습니다.
- 다른 게임·만화·드라마·화가의 이름을 주문에 넣지 않습니다.
- 새 그림을 넣으면 `portraits.py`의 주문과 씨앗을 같이 고쳐 둡니다.
- 화가·성우의 작업으로 바꿀 때는 **같은 파일 이름**으로 갈아 끼우면 됩니다. 그림은 640×832(`_t.webp`가 있으면 함께 지움), 소리는 모노 Ogg.

## 대사를 더하거나 바꿀 때
1. `voices_src.py`의 `V`(또는 `SKILL`)에 줄을 넣고 `python3 tools/ai/voices_src.py` → `data/voices.json`.
2. 모델 받기(Apache 2.0): `Qwen/Qwen3-TTS-12Hz-1.7B-Base`를 `<모델 폴더>/q3base`에(새 목소리가 필요하면 `…-VoiceDesign`을 `q3vd`에). 재는 데 `openai/whisper-large-v3-turbo` → `whisper`, UTMOS → `utmos/utmos_cpu.jit`. 파이썬: `torch`, `qwen-tts`, `transformers`, `librosa`, `soundfile`.
3. `AI_MODELS=<모델 폴더> python tools/ai/voice/clone.py tools/ai/voice_refs/refs.json <WAV 폴더>` — 이미 있는 파일은 건너뛰므로 새 줄만 넣으려면 `ONLY=목록.json`(`[["hanxin","b_win"],…]`).
4. `python tools/ai/voice/check.py <WAV 폴더>` → 이상한 줄이 `again.json`에 남음. 그 줄만 지우고 다른 씨앗으로 다시.
5. `python tools/ai/finish_voices.py <WAV 폴더>` 뒤 `godot --headless --path . --import`.
- 목소리 주문은 차분하게, 낮은 높이를 못 박아 적을 것. "외친다·신났다"처럼 적으면 높고 갈라진 소리가 남.
- CPU만으로 1초 말에 약 1~1.6초(네 코어). 모델 하나가 기억 공간 약 7GB를 쓰니 한 번에 하나만.

## 그림을 새로 넣은 뒤
1. `godot --headless --path . --import`
2. 작은 칸에서도 고르게 보이게 밉맵을 켭니다: `sed -i 's/mipmaps\/generate=false/mipmaps\/generate=true/' assets/portraits/*.import`
3. 다시 `--import`
