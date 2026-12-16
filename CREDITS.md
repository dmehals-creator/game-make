# 출처와 사용 허락

게임에 들어가는 모든 외부 에셋을 적습니다. 항목마다 이름, 만든 이, 출처 주소, 라이선스, 바꾼 점을 씁니다. CC0를 우선하고, CC-BY는 아래에 이름을 밝힙니다.

| 에셋 | 만든 이 | 출처 | 라이선스 | 바꾼 점 |
| --- | --- | --- | --- | --- |
| Noto Serif KR (가변 글꼴, `assets/fonts/NotoSerifKR-VF.ttf`) | Google | https://github.com/google/fonts/tree/main/ofl/notoserifkr | SIL Open Font License 1.1 (`assets/fonts/OFL-NotoSerifKR.txt`) | 파일 이름만 바꿈. 글꼴은 그대로 |
| 나눔손글씨 붓 (Nanum Brush Script, `assets/fonts/NanumBrushScript-Regular.ttf`) | NAVER (NHN Corporation) | https://github.com/google/fonts/tree/main/ofl/nanumbrushscript | SIL Open Font License 1.1 (`assets/fonts/OFL-NanumBrushScript.txt`) | 없음 |

## 직접 만든 것

- **효과음과 음악** (`assets/audio/`): 외부 소리 파일을 쓰지 않고 `tools/gen_audio.py`가 수식으로 합성했습니다(뜯는 현, 북, 징, 바람 소리 등). 생성형 AI는 쓰지 않았습니다.
- **그림·모델·화풍**: 병사·장수·깃발·진영·산은 모두 코드로 만든 도형과 셰이더(`src/render/`)입니다. 외부 그림이나 3D 모델, 생성형 AI 그림은 아직 쓰지 않았습니다.

## 쓰는 도구

- Godot Engine 4.7.2 — MIT License, https://godotengine.org/license
