# 진행 기록

새 세션은 이 파일의 맨 아래 "다음 할 일"부터 이어 갑니다.

## 2026-12-16
- 운영자: 한돌 시험판은 "다시 하고 싶다"는 느낌이 약했다 → 지금까지 개발한 것을 초기화하고, 초한지를 배경으로 한 액션 시뮬레이션 RPG로 새로 시작. 개발 지시서(docs/DEV_PROMPT.md) 승인("새 개발 바로 시작").
- M0 정리
  - 한돌 시험판을 `archive/handol-prototype` 갈래로 보관(git 태그 푸시는 403으로 막혀 갈래로 대신함).
  - main을 비우고 문서 뼈대를 만듦: README, CLAUDE.md, CREDITS.md, docs/(DEV_PROMPT, PROGRESS, AI_DISCLOSURE).
  - 클라우드 환경에 에셋 사이트 허용 추가(운영자 승인). kenney.nl은 사이트 쪽 403.
  - 소프트웨어 Vulkan(mesa-vulkan-drivers) 설치 → Godot 4.7.2 Forward+로 그림자·SSAO·볼류메트릭 안개가 그려지는 것을 사진으로 확인.

## 다음 할 일
- M1: docs/history.md(고증), docs/design.md(설계), 제목 후보 3개 → 운영자 질문 3개(구조, 주인공, 제목).
