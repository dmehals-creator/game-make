# 출처와 사용 허락

게임에 들어가는 모든 외부 에셋을 적습니다. 항목마다 이름, 만든 이, 출처 주소, 라이선스, 바꾼 점을 씁니다. CC0를 우선하고, CC-BY는 아래에 이름을 밝힙니다.

| 에셋 | 만든 이 | 출처 | 라이선스 | 바꾼 점 |
| --- | --- | --- | --- | --- |
| Noto Serif KR (가변 글꼴, `assets/fonts/NotoSerifKR-VF.ttf`) | Google | https://github.com/google/fonts/tree/main/ofl/notoserifkr | SIL Open Font License 1.1 (`assets/fonts/OFL-NotoSerifKR.txt`) | 파일 이름만 바꿈. 글꼴은 그대로 |
| Noto Serif CJK KR (가변 글꼴)에서 글자 열셋(濰·眜·賨·嬃·它·朐·筴·緤·荼·邛·邴·齮·鈹)만 떼어 낸 것 (`assets/fonts/NotoSerifCJK-extra-VF.ttf`) | Adobe · Google | https://github.com/notofonts/noto-cjk/tree/main/Serif | SIL Open Font License 1.1 (`assets/fonts/OFL-NotoSerifCJK.txt`) | 본 글꼴에 없는 한자 열셋만 남김 |
| 나눔손글씨 붓 (Nanum Brush Script, `assets/fonts/NanumBrushScript-Regular.ttf`) | NAVER (NHN Corporation) | https://github.com/google/fonts/tree/main/ofl/nanumbrushscript | SIL Open Font License 1.1 (`assets/fonts/OFL-NanumBrushScript.txt`) | 없음 |
| Universal Animation Library [Standard] (`assets/models/ual/UAL1_Standard.glb`) — 사람 마네킹과 동작 | Quaternius | https://opengameart.org/content/universal-animation-library | CC0 1.0 (`assets/models/ual/License.txt`) | 파일 이름만 바꿈. 게임 안에서는 머리와 손발, 뼈대와 동작만 씀 — 옷 · 갑옷 · 투구와 관 · 무기 · 방패 · 망토는 모두 코드로 새로 지어 입히고(`src/render/garb.gd` · `regalia.gd` · `lady.gd` · `gear.gd` · `cape.gd`), 병사용은 다각형을 줄이고 동작을 그림으로 구워 씀(`mannequin.gd`) |
| Universal Animation Library 2 [Standard] (`assets/models/ual/UAL2_Standard.glb`) — 방패 들기·베기·날아가기 동작 | Quaternius | https://opengameart.org/content/universal-animation-library-2 | CC0 1.0 | 파일 이름만 바꿈. 뼈 이름을 첫 묶음에 맞춰 동작만 씀 |
| Farm Animals pack 가운데 말 한 마리(`assets/models/horse/horse.fbx`) — 기병의 말과 달리기·서기·쓰러지기 동작 | Quaternius | https://opengameart.org/content/lowpoly-animated-farm-animal-pack | CC0 1.0 (`assets/models/horse/LICENSE.txt`) | 파일 이름만 바꿈. 게임 안에서 크기를 맞추고 면을 부드럽게 하고, 갈기 · 꼬리 · 굴레 · 안장 · 가슴걸이와 탄 사람을 코드로 지어 얹음(`src/render/steed.gd` · `mannequin.gd`) |
| 음원 MuseScore General (SoundFont) — 음악을 연주한 악기 소리 | S. Christian Collins(편집), Fluid R3: Frank Wen·Michael Cowgill 외, VSCO·VCSL: Sam Gossner 외 | https://musescore.org/en/handbook/3/soundfonts-and-sfz-files#gm_soundfonts (Debian/Ubuntu 패키지 `musescore-general-soundfont`) | MIT(일부 CC0·퍼블릭 도메인) — 전문 `assets/audio/music/LICENSE-MuseScore_General.txt` | 음원 파일은 게임에 넣지 않음. 우리 악보를 이 음원으로 연주해 녹음한 결과만 씀 |
| 37 hits/punches — 칼과 주먹이 살·갑옷에 부딪는 소리(`hit_*`·`hit_heavy_*`) | Independent.nu | https://opengameart.org/content/37-hitspunches | CC0 1.0 | 잘라서 높낮이를 바꾸고 다른 녹음·합성한 낮은 울림과 섞음(`tools/mix_sfx.py`, 아래 여섯 묶음도 같음) |
| 20 Sword Sound Effects (Attacks and Clashes) — 칼 휘두르는 바람과 쇳소리 | StarNinjas | https://opengameart.org/content/20-sword-sound-effects-attacks-and-clashes | CC0 1.0 | 위와 같음 |
| RPG Sound Pack — 칼·방패 소리 | artisticdude | https://opengameart.org/content/rpg-sound-pack | CC0 1.0 | 위와 같음 |
| Battle Sound Effects — 활·칼·방패 소리 | Ogrebane | https://opengameart.org/content/battle-sound-effects | CC0 1.0(여러 허락 가운데 CC0를 고름) | 위와 같음 |
| Medieval sound effects: Weapon impacts — 쇠와 쇠, 방패 막는 소리 | Ben Jaszczak, Brian Nelson (Still North Media) | https://opengameart.org/content/medieval-sound-effects-weapon-impacts | CC0 1.0 | 위와 같음 |
| Male Grunt/Yelling sounds — 함성과 외침(`roar_*`·`officer_shout_*`) | HaelDB | https://opengameart.org/content/male-gruntyelling-sounds | CC0 1.0(OGA-BY 3.0과 함께 준 것 가운데 CC0를 고름) | 위와 같음. 함성은 여러 사람 목소리를 겹쳐 만듦 |
| Grunts (male death and pain) — 쓰러지는 소리(`fall_*`·`hurt_*`) | thebardofblasphemy | https://opengameart.org/content/grunts-male-death-and-pain | CC0 1.0 | 위와 같음 |
| 땅 사진 질감 4종(`assets/textures/ground/`): withered_grass, grass_ground, dry_mud_field_001, brown_mud_02 — 색·법선 1k | Poly Haven | https://polyhaven.com/a/withered_grass · /a/grass_ground · /a/dry_mud_field_001 · /a/brown_mud_02 | CC0 1.0 | 없음(셰이더에서 섞고 밝기를 맞춤) |
| 얼굴 틀(canonical_face_model.obj — 얼굴 점 468개와 잇는 순서). 전장 영웅의 입체 얼굴(`data/faces3d.json`)의 뼈대 | Google (MediaPipe) | https://github.com/google-ai-edge/mediapipe/blob/master/mediapipe/modules/face_geometry/data/canonical_face_model.obj | Apache License 2.0 (전문 `assets/faces/LICENSE-MediaPipe.txt`) | 점을 초상마다의 얼굴 모양으로 옮기고 크기를 맞춤 |

## 직접 만든 것 (코드와 악보는 Claude가 씀 — docs/AI_DISCLOSURE.md)

- **효과음** (`assets/audio/sfx/`): 싸움 소리(베기·막기·함성·화살·쓰러짐·큰 북·전장 소음 `din.ogg`)는 위의 CC0 녹음과 MuseScore General의 큰 북을 `tools/mix_sfx.py`가 섞어 만들었습니다. 회피·징·먹기·단추·말발굽(`gallop` · 한 걸음씩의 `hoof_*`)·동전·비·바람·큰 바람·나무 꺾임·술독·뿔나팔·강물·불길 소리는 외부 소리 없이 `tools/gen_audio.py`가 수식으로 합성했습니다. 소리를 만들어 내는 AI는 쓰지 않았습니다.
- **음악** (`assets/audio/music/`): 「천하」(지도·제목), 「대치」(형양의 지도), 「출진」(전투), 「해하」(해하 결전), 「큰 바람」(형양의 끝맺음), 「개선」(승리), 「초의 노래」. 악보를 코드로 썼고(`tools/music/pieces.py`, Claude 작성), 위 음원으로 연주해 녹음했습니다(`tools/music/render.py`). 12/16 운영자가 듣기 페이지에서 공개 곡 8개와 함께 듣고 이 세 곡을 골랐습니다(「천하」·「출진」·「개선」). 소리를 바로 만들어 내는 음악 AI는 쓰지 않았습니다.
- **그림·모델·화풍**: 사람의 뼈대 · 머리 · 손발과 말의 몸은 위 모델(CC0)이고, 그 위의 옷·갑옷·투구·관·망토·치마·무기·방패·마구, 싸움터의 막사·성벽·문루·성을 치는 병기·마을, 백성의 옷과 짐, 풀·바위·나무·깃발·산은 코드로 만든 도형과 셰이더(`src/render/`, `src/battle/battlefield.gd`)입니다. 도시·지도·전장·병사 그림에는 그림을 만들어 내는 AI를 쓰지 않았습니다(천하 지도의 땅과 도시도 `src/map3d/`의 코드가 만든 도형입니다).

- **보물 그림** (`assets/relics/`, 12/31): 열여덟 가지를 코드로 빚어(`tools/blender/relics.py` · `relic_shapes.py`, Claude 작성) 블렌더로 빛을 비추고 먹선을 얹은 것. 외부 모델 · 사진 · AI 그림 없음. 새긴 글자는 위의 Noto Serif KR.
- **장수의 무기** (`src/render/gear.gd` · `arms.gd`, 12/31): 열한 가지 모두 코드로 지은 도형.

## 생성형 AI로 만든 것 (운영자 승인 12/22, 자세한 기록은 docs/AI_DISCLOSURE.md)

- **인물 얼굴 그림** (`assets/portraits/`): FLUX.2 [klein] 4B — Black Forest Labs, Apache License 2.0, https://huggingface.co/black-forest-labs/FLUX.2-klein-4B . 글은 `tools/ai/portraits.py`와 `tools/ai/guest_faces.json`, 마무리는 `tools/ai/finish_portraits.py`(모두 이 저장소에서 직접 씀). 모델 파일은 게임에 넣지 않음.
- **정면 얼굴 세 장** (`assets/faces/{liubang,xiangyu,hanxin}_front.webp`, 12/31): 위의 초상을 본으로 같은 모델이 정면으로 다시 그림(주문 `tools/ai/front_faces.json`, 옮기기 `tools/ai/front_face.py`).
- **인물 목소리** (`assets/voice/`): VoxCPM2 — OpenBMB, Apache License 2.0, https://huggingface.co/openbmb/VoxCPM2 . 본 목소리의 주문과 대사마다의 연기 지시는 `tools/ai/acting.py`, 대사는 `tools/ai/voices_src.py`(모두 직접 씀). 고를 때 재는 데만 Whisper large-v3-turbo(OpenAI, MIT) · UTMOS(사루와타리 연구실, MIT) · WeSpeaker(CC-BY 4.0) · VoiceCLAP-Commercial(LAION, CC BY 4.0, https://huggingface.co/laion/voiceclap-commercial ) · Humaneness Ears Medium(LAION, CC BY 4.0) · emotion2vec+ large(FunASR 모델 라이선스)를 쓰고, 나이를 재는 눈금은 Mozilla Common Voice 22의 실제 사람 말소리(CC0)로 맞춤. 재는 모델과 녹음은 게임에 넣지 않았고, 실제 사람의 소리를 목소리의 본으로 쓰지도 않음. M3-3까지의 목소리는 Qwen3-TTS 1.7B(Alibaba Qwen, Apache License 2.0)로 만들었고 12/23에 모두 새로 녹음함.

## 쓰는 도구

- Godot Engine 4.7.2(게임을 돌리는 엔진, 실행 파일 안에 들어 있음) — MIT License, https://godotengine.org/license . 엔진과 그 안에 든 부품의 사용 허락 글은 시험판 묶음의 `licenses/LICENSE-GodotEngine.txt`(묶을 때 `tools/licenses.gd`가 엔진이 지닌 글을 그대로 씀)
- Blender 5.3.1의 파이썬 묶음 `bpy`(옷 주름 셈과 굴곡 · 그늘 굽기, 보물 그림 빚기, 게임에 넣지 않음. 스크립트는 `tools/blender/`) — GPL, https://www.blender.org/about/license/
- MediaPipe 0.10.21(초상에서 얼굴 점 찾기, 게임에 넣지 않음) — Apache License 2.0, https://github.com/google-ai-edge/mediapipe
- FluidSynth(악보 연주, 게임에 넣지 않음) — LGPL 2.1, https://www.fluidsynth.org/
- FFmpeg(소리 변환, 게임에 넣지 않음) — LGPL/GPL, https://ffmpeg.org/legal.html
