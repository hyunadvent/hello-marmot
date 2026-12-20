# 헬로우 마멋 (hello-marmot)

지뢰찾기 변형 모바일 퍼즐. Flutter 3.29.3, 세로 화면. 계획은 `docs/PLAN.md`, 원본 기획서·참고 그림은 `docs/reference/`.

## 작업 규칙

- 모든 출력·주석·커밋 메시지는 한글(코드 식별자·경로 제외).
- 여러 세션이 이 폴더를 같이 쓴다. `docs/PLAN.md` 7장의 "맡는 곳"에 있는 파일만 고치고, 커밋할 때도 자기 파일만 골라 `git add <경로>`로 올린다(`git add -A`·`git add .` 금지). stash·reset·checkout으로 남의 변경을 건드리지 않는다.
- 작업이 끝나면 커밋까지 자동. push는 사용자가 요청할 때만.
- 계약 파일(`lib/app/palette.dart`, `lib/art/marmot_sprite.dart`의 공개 모양, `lib/game/game_contract.dart`)은 혼자 바꾸지 않는다.
- 커밋 전 `flutter analyze`(자기 폴더 경고 0)와 관련 `flutter test`.
- 화면 확인은 `flutter build web` 후 미리보기 브라우저 390×844 세로 창.
