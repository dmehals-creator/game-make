# 출처와 사용 허락

게임에 들어가는 모든 외부 에셋을 적습니다. 항목마다 이름, 만든 이, 출처 주소, 라이선스, 바꾼 점을 씁니다. CC0를 우선하고, CC-BY는 아래에 이름을 밝힙니다.

| 에셋 | 만든 이 | 출처 | 라이선스 | 바꾼 점 |
| --- | --- | --- | --- | --- |
| Noto Serif KR (가변 글꼴, `assets/fonts/NotoSerifKR-VF.ttf`) | Google | https://github.com/google/fonts/tree/main/ofl/notoserifkr | SIL Open Font License 1.1 (`assets/fonts/OFL-NotoSerifKR.txt`) | 파일 이름만 바꿈. 글꼴은 그대로 |
| 나눔손글씨 붓 (Nanum Brush Script, `assets/fonts/NanumBrushScript-Regular.ttf`) | NAVER (NHN Corporation) | https://github.com/google/fonts/tree/main/ofl/nanumbrushscript | SIL Open Font License 1.1 (`assets/fonts/OFL-NanumBrushScript.txt`) | 없음 |
| Universal Animation Library [Standard] (`assets/models/ual/UAL1_Standard.glb`) — 사람 마네킹과 동작 | Quaternius | https://opengameart.org/content/universal-animation-library | CC0 1.0 (`assets/models/ual/License.txt`) | 파일 이름만 바꿈. 게임 안에서 옷·갑옷·관·무기를 코드로 입히고(`src/render/mannequin.gd`), 병사용은 다각형을 줄이고 동작을 그림으로 구워 씀 |
| Universal Animation Library 2 [Standard] (`assets/models/ual/UAL2_Standard.glb`) — 방패 들기·베기·날아가기 동작 | Quaternius | https://opengameart.org/content/universal-animation-library-2 | CC0 1.0 | 파일 이름만 바꿈. 뼈 이름을 첫 묶음에 맞춰 동작만 씀 |
| Farm Animals pack 가운데 말 한 마리(`assets/models/horse/horse.fbx`) — 기병의 말과 달리기·서기·쓰러지기 동작 | Quaternius | https://opengameart.org/content/lowpoly-animated-farm-animal-pack | CC0 1.0 (`assets/models/horse/LICENSE.txt`) | 파일 이름만 바꿈. 게임 안에서 크기를 맞추고 면을 부드럽게 하고, 안장 천과 탄 사람을 코드로 얹음(`src/render/mannequin.gd`) |
| 음원 MuseScore General (SoundFont) — 음악을 연주한 악기 소리 | S. Christian Collins(편집), Fluid R3: Frank Wen·Michael Cowgill 외, VSCO·VCSL: Sam Gossner 외 | https://musescore.org/en/handbook/3/soundfonts-and-sfz-files#gm_soundfonts (Debian/Ubuntu 패키지 `musescore-general-soundfont`) | MIT(일부 CC0·퍼블릭 도메인) — 전문 `assets/audio/music/LICENSE-MuseScore_General.txt` | 음원 파일은 게임에 넣지 않음. 직접 쓴 악보를 이 음원으로 연주해 녹음한 결과만 씀 |
| 땅 사진 질감 4종(`assets/textures/ground/`): withered_grass, grass_ground, dry_mud_field_001, brown_mud_02 — 색·법선 1k | Poly Haven | https://polyhaven.com/a/withered_grass · /a/grass_ground · /a/dry_mud_field_001 · /a/brown_mud_02 | CC0 1.0 | 없음(셰이더에서 섞고 밝기를 맞춤) |

## 직접 만든 것

- **효과음** (`assets/audio/sfx/`): 외부 소리 파일을 쓰지 않고 `tools/gen_audio.py`가 수식으로 합성했습니다(뜯는 현, 북, 징, 바람 소리 등). 생성형 AI는 쓰지 않았습니다.
- **음악** (`assets/audio/music/`): 「천하」(지도·제목), 「출진」(전투), 「개선」(승리). 악보를 코드로 직접 썼고(`tools/music/pieces.py`), 위 음원으로 연주해 녹음했습니다(`tools/music/render.py`). 12/16 운영자가 듣기 페이지에서 공개 곡 8개와 함께 듣고 이 세 곡을 골랐습니다. 생성형 AI는 쓰지 않았습니다.
- **그림·모델·화풍**: 사람 몸은 위 마네킹(CC0)이고, 옷·찰갑·관·무기·방패·풀·바위·나무·깃발·진영·산은 코드로 만든 도형과 셰이더(`src/render/`, `src/battle/battlefield.gd`)입니다. 도시·지도·전장·병사 그림에는 생성형 AI를 쓰지 않았습니다(천하 지도의 땅과 도시도 `src/map3d/`의 코드가 만든 도형입니다).

## 생성형 AI로 만든 것 (운영자 승인 12/22, 자세한 기록은 docs/AI_DISCLOSURE.md)

- **인물 얼굴 그림** (`assets/portraits/`): FLUX.2 [klein] 4B — Black Forest Labs, Apache License 2.0, https://huggingface.co/black-forest-labs/FLUX.2-klein-4B . 글은 `tools/ai/portraits.py`, 마무리는 `tools/ai/finish_portraits.py`(모두 이 저장소에서 직접 씀). 모델 파일은 게임에 넣지 않음.
- **인물 목소리** (`assets/voice/`): VoxCPM2 — OpenBMB, Apache License 2.0, https://huggingface.co/openbmb/VoxCPM2 . 본 목소리의 주문과 대사마다의 연기 지시는 `tools/ai/acting.py`, 대사는 `tools/ai/voices_src.py`(모두 직접 씀). 고를 때 재는 데만 Whisper large-v3-turbo(OpenAI, MIT) · UTMOS(사루와타리 연구실, MIT) · WeSpeaker(CC-BY 4.0) · emotion2vec+ large(FunASR 모델 라이선스)를 씀. 모델 파일은 게임에 넣지 않음. M3-3까지의 목소리는 Qwen3-TTS 1.7B(Alibaba Qwen, Apache License 2.0)로 만들었고 12/23에 모두 새로 녹음함.

## 쓰는 도구

- Godot Engine 4.7.2 — MIT License, https://godotengine.org/license
- FluidSynth(악보 연주, 게임에 넣지 않음) — LGPL 2.1, https://www.fluidsynth.org/
- FFmpeg(소리 변환, 게임에 넣지 않음) — LGPL/GPL, https://ffmpeg.org/legal.html
