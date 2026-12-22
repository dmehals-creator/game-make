# AI로 만든 얼굴·목소리의 재료

운영자 승인(2026-12-22)에 따라 **인물 얼굴과 목소리에만** 생성형 AI를 씁니다. 도시·건물·지도·음악·효과음에는 쓰지 않습니다. 공개용 목록은 `docs/AI_DISCLOSURE.md`, 라이선스는 `CREDITS.md`.

| 파일 | 하는 일 |
| --- | --- |
| `portraits.py` | 인물마다 그림 주문(얼굴 생김·옷·머리). 고증 근거는 `docs/history.md` 12절 |
| `portrait_fix.json` | 원본에 멋대로 그려진 낙관·글씨를 지울 자리 |
| `finish_portraits.py` | 원본 PNG → `assets/portraits/<인물>.webp`(흰 바탕) + `data/portraits.json`(얼굴·눈·입 자리) |
| `voices_src.py` | 목소리 주문표(나이·높낮이·소리결…)와 대사 → `data/voices.json` |
| `finish_voices.py` | 녹음 WAV → `assets/voice/<인물>/<대사 이름>.ogg`(앞뒤 빈 소리 자르기, 크기 맞추기) |

## 지킬 것
- 실제 사람(배우·성우·유명인)의 얼굴이나 목소리를 흉내 내라고 주문하지 않습니다.
- 다른 게임·만화·드라마·화가의 이름을 주문에 넣지 않습니다.
- 새 그림을 넣으면 `portraits.py`의 주문과 씨앗을 같이 고쳐 둡니다.
- 화가·성우의 작업으로 바꿀 때는 **같은 파일 이름**으로 갈아 끼우면 됩니다. 그림은 640×832(`_t.webp`가 있으면 함께 지움), 소리는 모노 Ogg.

## 그림을 새로 넣은 뒤
1. `godot --headless --path . --import`
2. 작은 칸에서도 고르게 보이게 밉맵을 켭니다: `sed -i 's/mipmaps\/generate=false/mipmaps\/generate=true/' assets/portraits/*.import`
3. 다시 `--import`
