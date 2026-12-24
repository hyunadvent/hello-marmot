# 토스(앱인토스) 미니앱 묶음

같은 게임을 토스 안에서 열리게 묶는 도구. GitHub Pages 배포에는 영향을 주지 않는다.

| 명령(`toss/`에서) | 하는 일 |
| --- | --- |
| `npm install` | 처음 한 번 |
| `npm run build` | `hello-marmot.ait` 만들기(콘솔에 올릴 파일). 올리지는 않는다 |
| `npm run preview` | 흉내 SDK를 끼워 `build/toss_preview`에 만들기. `python tools/serve_web.py 8770 build/toss_preview`로 연다 |
| `npm run measure` | 느린 휴대폰 조건에서 첫 화면 시간 재기(preview 먼저) |

게임을 고치지 않았으면 `npm run build -- --skip-flutter`로 게임 빌드를 건너뛴다.

## 이어지는 곳

- `bridge.ts`: 토스 SDK ↔ `window.marmotToss`. 여백, 뒤로 가기, 진동, 저장, 사용자 식별키.
- `lib/services/toss_bridge*.dart`: 게임 쪽 연결부. 토스가 아니면 아무것도 하지 않는다.
- 여백: `SafeArea` 값 + 더보기·닫기 버튼 줄 44(`NAV_ROW`). 문서에 버튼 크기가 없어 어림한 값이라 실제 기기에서 확인한다.
- 저장: 웹뷰 `localStorage`가 기본, 토스 `Storage`에 한 벌 더. 비어 있으면 되살린다.
- 그리기 엔진(CanvasKit)은 묶음에 들어 있다. 외부 코드를 받아 실행하면 검수에서 반려된다.

## 콘솔에 등록하기 전에

- `apps-in-toss.config.ts`의 `appName`은 콘솔에 등록한 이름과 같아야 한다.
- 앱 유형은 **게임**으로 등록한다(더보기·닫기 버튼만 있는 상단 바).
- 토스 앱에서 QR로 열어 볼 것: 버튼 겹침, 진동, 뒤로 가기, 앱을 넘겼을 때 소리, 껐다 켰을 때 기록, 첫 화면 시간.
