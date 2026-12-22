# 헬로우 마멋 규칙 엔진 — 규칙 결정과 공개 API

규칙 엔진은 `lib/game/engine/`(순수 Dart, Flutter import 없음). 테스트는 `test/engine/`, 스테이지 생성 스크립트는 `tools/stages/`.
기획서(`docs/reference/헬로우 마멋 기획서.pdf`)의 핵심 규칙·깜짝 타이머·승패·점수를 그대로 따르고, 기획서가 정하지 않은 점은 아래처럼 정했다.

## 1. 기본 규칙 (기획서 그대로)

- 칸 아래는 빈 칸(0) 또는 마멋(작은 1 · 중간 2 · 큰 3).
- 빈 칸을 열면 주변 8칸 마멋 무게 합(킁킁 숫자, 0~24)이 보인다. 0이면 주변을 연쇄로 연다(쌀과자가 놓인 칸은 연쇄로 열지 않음).
- 시작 칸과 그 주변 8칸에는 마멋이 없다.
- **놓는 순간 판정**(엔진 `instantJudge`, 기본 켬): 닫힌 칸에 쌀과자 1~3개를 한 번에 골라 놓으면 바로 판정한다.
  - 마멋 칸에 무게와 같은 수 → 마멋이 나와 먹는다(그 칸 고정, `MarmotFed`).
  - 마멋 칸에 다른 수 → 그 마멋이 바로 도망(하트 −1, −200점, `WakeCause.wrongCookies`).
  - 빈 칸 → 하트 −1(−200점), 쌀과자는 돌려받고 그 칸이 열린다(`EmptyGuessed` 다음 `CellsOpened`).
  - 놓은 뒤에는 개수를 바꾸거나 회수할 수 없다. 하트를 잃은 동작은 실행 취소로 되돌릴 수 없다.
  - 까닭: 예전에는 "숫자로 확정된 칸에서만 먹기"였는데, 1·2·3개를 바꿔 놓아 보며 반응이 없으면 빈 칸이라고 떠볼 수 있었다. 찍을 때마다 하트를 잃게 해 지뢰찾기의 잘못 꽂은 깃발과 같게 했다.
  - 화면: 쌀과자 메뉴에는 그 판에 나오는 덩치의 무게만 고를 수 있다(회수 없음). 쌀과자는 닫힌 칸을 길게 눌러 메뉴로만 놓는다(쌀과자 모드는 없앰). 톡 누르기는 언제나 칸 열기.
  - `instantJudge: false`면 예전 규칙(언제든 바꾸기·회수, 확정된 칸만 먹기, 마감 판정)으로 돈다. 아래 표의 마감 판정·쌀과자 회수 항목은 그 경우에 해당한다.
- **마지막 마멋을 찾으면 클리어**: 숨은 마멋이 하나도 안 남으면(모두 먹였거나 도망감, 하트는 1 이상) 남은 빈 칸이 저절로 모두 열리고(`RestOpened`) 바로 클리어한다. 화면은 마지막 마멋에서 가까운 칸부터 물결처럼 연다. `instantJudge: false`(예전 규칙)에서는 쓰지 않는다.
- 1턴 = 칸 열기 1회(0 연쇄·코드 열기로 여러 칸이 열려도 1턴) 또는 쌀과자 놓기 1회.
- **틀리면 바로 도망**: 마멋 칸을 열거나 쌀과자 수를 틀리게 놓은 마멋은 봐주는 턴 없이 그 자리에서 도망간다(하트 −1, −200점). 그 마멋만 도망가고 이웃 연쇄는 없다. 하트가 0이 되면 실패. (처음엔 3턴 → 1턴 타이머였으나 사용자 요청으로 없앰. 엔진은 `timerTurns` 옵션으로 옛 타이머 규칙도 돌릴 수 있고, 아래 표의 타이머·진정·연쇄·기다리기 항목은 그 옵션을 켰을 때만 해당한다.)
- 하트 3. 0이면 실패. 별 = 클리어 때 남은 하트 수.
- 점수: 정확히 먹인 마멋 무게 × 100, 진정 −50, 도망 −200, 남은 하트 × 300, 기준 시간보다 빠른 1초당 +5. 합계는 0 아래로 안 내려간다.

## 2. 정한 규칙과 이유

| # | 정한 것 | 이유 |
|---|---|---|
| 1 | **깨어난 마멋 자신은 판정 대상이 아니다.** 판정은 주변 8칸 중 아직 닫힌 칸만 본다(닫힌 마멋은 쌀과자 = 무게, 닫힌 빈 칸은 쌀과자 0이면 통과). 이미 열린 칸·다른 깨어난 마멋·진정·도망 칸은 보지 않는다. | 기획서 "주변 8칸을 판정". 깨어난 마멋은 덩치가 이미 드러나 따로 먹일 필요가 없다. |
| 2 | **진정되면 그 마멋은 해결된 것으로 친다**(쌀과자를 먹고 잠듦, 칸은 "진정" 상태로 드러남). 단, "정확히 먹임" 점수(무게 × 100)와 `fedMarmots`에는 넣지 않는다. | 기획서 "성공해도 감점"의 취지: 찔러 보기로 점수를 벌지 못하게. |
| 3 | **쌀과자 주머니 = 아직 숨은(닫힌) 마멋 무게 합 − 닫힌 칸에 놓인 쌀과자 수.** 깨어남·진정·도망으로 드러난 마멋의 무게는 주머니에서 빠진다. 음수도 허용(너무 많이 놓았다는 뜻). | 주머니는 "숨은 칸에 대해 아직 줄 무게"라는 하나의 뜻이 되게. 도망간 마멋 무게를 빼지 않으면 주머니가 영원히 0이 안 된다. |
| 4 | **깨어난 마멋 칸에 놓였던 쌀과자는 주머니로 돌아온다.** 깨어난 칸에는 쌀과자를 놓을 수 없다. | 드러난 칸은 더 고칠 게 없다. |
| 5 | **도망(실패) 때 주변 닫힌 빈 칸에 놓인 쌀과자는 회수한다**(`CookiesReturned`). 칸은 닫힌 채로 둔다. 제대로 먹인 이웃 마멋은 그대로 숨어 있고 쌀과자도 그대로. | 판정이 이미 그 칸이 틀렸다고 알렸으니 남겨 두면 헷갈린다. 하트를 잃은 대가로 얻는 정보라 공정하다. |
| 6 | **연쇄로 깬 마멋의 새 타이머는 깬 그 턴에는 줄지 않는다**(다음 턴부터 3→2→1→0). 마멋 칸을 연 턴도 마찬가지. | 깬 뒤 정확히 3번 동작할 기회. |
| 7 | **동시 타이머는 깬 순서대로 줄고, 같은 턴에 0이 된 것은 깬 순서대로 판정한다.** 앞 판정 결과(도망으로 깬 이웃, 회수된 쌀과자)가 뒤 판정에 반영된다. 하트가 0이 돼도 그 턴의 판정은 끝까지 돌린다. | 결과가 순서에 따라 정해지게(재현 가능). |
| 8 | **마감 판정(클리어 판정)**: ① 동작으로 마지막 빈 칸이 열린 순간, 쌀과자를 **1개 이상 놓았지만 양이 틀린** 숨은 마멋이 깨어난다. ② 그 뒤에는 숨은 마멋 모두에 쌀과자가 있고 **주머니가 0**이 되는 순간(다 놓았을 때) 양이 틀린 마멋이 깨어난다. 쌀과자가 0개인 마멋은 "아직 안 줌"으로 보고 깨우지 않는다. ③ 빈 칸이 다 열리고, 숨은 마멋이 모두 정확히 먹었고, 도는 타이머가 없으면 클리어. | 기획서는 "쌀과자 양이 틀린 마멋이 깨어난다". 안 준 마멋까지 깨우면 시작 칸 연쇄 한 번으로 빈 칸이 다 열리는 판(튜토리얼 1)에서 1턴째에 모두 깨어 버린다. 주머니 0 조건은 1→2→3 순환 중(주머니가 아직 0이 아님)에 깨우지 않기 위해서. |
| 9 | **기다리기(`pass`)**: 타이머가 도는 동안에만 아무것도 바꾸지 않고 1턴을 보낼 수 있다. 닫힌 칸이 하나도 없으면 할 동작이 없으므로 타이머를 저절로 끝까지 돌린다(판정은 모두 성공). | 이웃을 이미 다 먹였는데 열 칸이 없을 때(특히 마감 판정 뒤) 턴을 보낼 방법이 없으면 막힌다. 판정은 여전히 0이 될 때만 공개되므로 시험 찌르기에 쓸 수 없다. |
| 10 | **첫 동작은 시작 칸 열기만** 받는다(스테이지·튜토리얼·무한 모두). 무한 모드는 첫 탭 칸을 시작 칸으로 판을 만든다. | 시작 칸 안전 보장이 판 데이터와 맞도록. |
| 11 | **실행 취소**: 판당 1회. 바로 앞 동작 하나를 되돌린다. 그 동작이 시작될 때와 끝났을 때 모두 타이머가 없어야 한다(깨어남·판정이 얽힌 동작은 못 되돌림). 턴을 쓰지 않는다. 이어 하기 뒤에는 그 전 동작을 되돌릴 수 없다. | 기획서 "깜짝 타이머 중에는 사용 불가". 도망 직후 되돌려 하트를 살리는 꼼수를 막는다. |
| 12 | **힌트**: 횟수 제한·감점 없음(`hintsUsed`만 센다). 턴을 쓰지 않는다. 플레이어가 놓은 쌀과자는 믿지 않고 판에 드러난 사실(열린 숫자, 드러난 마멋, 판 전체 무게)만으로 확정되는 칸을 찾는다. 고르는 순서: 깨어난 마멋 이웃 > 잘못 놓은 쌀과자 고치기 > 열기 > 먹이기. | 베타 기본값. 오늘의 판·순위표가 생기면 거기서만 끈다(기획서). |
| 13 | **이어 하기(`revive`)**: 실패한 판에서 판당 1회, 하트 1개로 이어 간다. 돌던 타이머는 그대로 이어진다. 별은 남은 하트 수라 이어서 깨면 별 1. | 기획서 "하트 1개로 이어 하기(판당 1회)". |
| 14 | **코드 열기**: 열린 숫자 칸에서 주변 (닫힌 칸 쌀과자 + 드러난 마멋 무게) 합이 숫자와 같으면, 쌀과자 없는 닫힌 이웃을 모두 연다. 그중 마멋이 있으면 깨어난다. 합이 다르면 거절(턴 안 씀). | 기존 지뢰찾기 코드 클릭과 같게. |
| 15 | **거절된 동작은 턴을 쓰지 않는다**(같은 쌀과자 수로 바꾸기, 쌀과자 칸 열기 등). 쌀과자가 놓인 칸은 먼저 회수해야 열 수 있다. | 오조작으로 타이머가 줄지 않게. |

## 3. 풀이 검사기

`solvePuzzle(puzzle)`은 시작 칸을 열고, 찍기 없이 확정되는 빈 칸만 계속 열어 모든 칸(빈 칸 위치와 마멋 무게)이 확정되면 "풀림"이다.

- **플레이어가 아는 것**: 열린 칸의 킁킁 숫자, 판 전체 무게 합(주머니). 마멋 수·덩치 비율은 모른다고 보고 미정 칸은 0~3 중 하나로 둔다(가장 보수적). 그래서 작은 마멋만 있는 판도 "2 = 작은 둘 또는 중간 하나"를 가려야 한다.
- **추리 단계**: ① 합 제약 경계 전파(숫자 이어 보기 + 주머니) ② 가정 검사(칸에 값을 가정해 전파 → 모순이면 지움) ③ 소구역 전수 조사(경계 묶음 14칸 이하의 모든 배치 + 주머니 합, 숫자에 안 닿는 내부 칸 포함). 모두 "해가 없는 값만 지운다"라 안전하다(검사기가 틀리게 확정하면 바로 오류를 던진다).
- **정확성 확인**: 테스트에서 4×4·5×4 무작위 판 570개를 "모든 배치를 다 넣어 보는 완전 추리 검사기"와 비교해 결과가 모두 같다. 9×9 판 60개에서 확정한 값이 늘 정답과 같은지도 본다.
- 한 번 풀리는 판은, 플레이어가 어떤 순서로 열어도(사실을 더 알수록) 계속 풀린다(추리가 단조롭기 때문). 힌트가 늘 다음 칸을 찾는 근거다. 테스트에서 스테이지 판을 힌트만 따라 하면 별 3으로 깬다.

## 4. 판 생성기

`generatePuzzle(GenerateRequest)`: 시작 칸과 주변 8칸을 뺀 곳에 작은·중간·큰 마멋을 무작위로 놓고 검사기를 돌린다. 막히면 막힌 경계의 마멋을 숫자에 안 닿는 내부 빈 칸으로 옮기거나 다른 덩치 마멋과 무게를 바꾼다(덩치 비율 유지). 120번 고쳐도 안 되면 처음부터 다시(최대 400번). 같은 요청·시드면 같은 판.
큰 숲(12×16, 32마리)도 보통 수 ms~1초(개발 PC 기준).

무한 모드는 `compute(generateEndlessPuzzle, endlessRequest(d, startCol:, startRow:, seed:))`로 isolate에서 부른다(웹에서는 `compute`가 같은 스레드에서 돈다). 엔진은 `dart:isolate`를 쓰지 않는다.

## 5. 판 데이터

- 스테이지 1~20: `tools/stages/generate_stages.dart`가 `docs/PLAN.md` 4장 표대로 판마다 후보 60개를 만들어(모두 검사기 통과), 그 판에 정한 추리 수준(1~8·11·12판은 숫자 이어 보기까지, 9·13·15판은 가정 검사까지, 10·14·16~20판은 가정 검사가 꼭 필요한 판, 소구역 전수 조사가 필요한 판은 안 씀)에 맞는 후보 중 추리 단계 수가 목표에 가장 가까운 판을 골라 `lib/game/engine/stage_data.dart`에 저장한다. 1~10판은 작은 마멋만, 11~20판은 중간 마멋 한 마리. 다시 만들기: `dart run tools/stages/generate_stages.dart` (결정적이라 같은 결과).
- 튜토리얼 1~3: `lib/game/engine/stages.dart`의 `tutorialDefs`에 손으로 만든 판.
  - 1 킁킁 숫자 5×5, 작은 2: 시작 칸을 열면 0 연쇄로 빈 칸이 다 열리고 양쪽 모서리 마멋만 남는다. 옆 숫자 1을 보고 쌀과자 1개씩.
  - 2 숫자 이어 보기 6×6, 작은 3: 왼쪽 아래 숫자 2 = 작은 둘(위의 1과 이어 보면 확실), 오른쪽 숫자 1 = 작은 하나. 튜토리얼과 1~3판은 작은 마멋만 나온다.
  - 3 조심! 6×6, 작은 4(판: (0,4)·(0,5)·(4,4)·(3,5)): `wakeCell` (4,4) 마멋을 일부러 열게 해, 바로 도망가고 하트가 하나 주는 것을 보여 준다.

## 6. 공개 API 요약 (게임 화면 세션용)

```dart
import 'package:hello_marmot/game/engine/engine.dart';
```

### 판 만들기

| API | 설명 |
|---|---|
| `BoardSpec boardSpecFor(GameLaunch)` | `cols`, `rows`, `composition`(작은·중간·큰), `parSeconds`, `puzzle`(무한 모드는 null → `needsGeneration`) |
| `MarmotGame createGame(GameLaunch, {int? startCell, int seed = 0})` | 튜토리얼·스테이지는 바로, 무한 모드는 첫 탭 칸 `startCell`로 동기 생성 |
| `GenerateRequest endlessRequest(Difficulty, {startCol, startRow, seed})` + `Puzzle generateEndlessPuzzle(GenerateRequest)` | 무한 모드를 `compute`로 isolate에서 생성 → `MarmotGame(puzzle)` |
| `Puzzle stagePuzzle(int stage)`, `stageSpecs`, `stageCount` | 스테이지 판·표 |
| `TutorialDef tutorialDef(int step)` | `.toPuzzle()`, `.wakeCell`(튜토리얼 3에서 일부러 열 칸), `.title` |
| `int endlessParSeconds(Difficulty)` | 무한 모드 기준 시간 |

칸 번호는 `row * cols + col`. `game.layout.index(col, row)`, `colOf`, `rowOf`, `neighbors[cell]`.

### `MarmotGame` 읽기

| 이름 | 뜻 |
|---|---|
| `status` (`playing`/`cleared`/`failed`), `isPlaying`, `isCleared`, `isFailed`, `started` | 판 상태 |
| `stateOf(cell)` → `CellState.closed/opened/awake/calmed/fled` | 칸 모습 |
| `numberAt(cell)` | 열린 칸 킁킁 숫자(아니면 null) |
| `remainingAt(cell)` | 남은 무게 옅게 보기 값(숫자 − 주변 쌀과자 − 드러난 마멋 무게) |
| `cookiesAt(cell)` | 쌀과자 0~3 |
| `revealedWeightAt(cell)` | 깨어남·진정·도망 마멋의 무게(덩치 그림용) |
| `timerAt(cell)`, `activeTimers`(깬 순서), `hasActiveTimer` | 깜짝 타이머 남은 턴 |
| `hearts`, `maxHearts`, `pouch`, `totalWeight`, `turns` | HUD |
| `startCell` | 반짝이는 시작 칸 |
| `canUndo`, `undoUsed`, `canPass`, `canRevive` | 버튼 켜기·끄기 |
| `stars`, `score(elapsedSeconds)` → `ScoreBreakdown`(`fedPoints`, `calmPenalty`, `fleePenalty`, `heartBonus`, `timeBonus`, `total`), `fedMarmots`(무게 → 수), `calmCount`, `fleeCount`, `hintsUsed` | 결과 화면·`GameOutcome` |

### `MarmotGame` 동작 (모두 `List<GameEvent>`를 돌려줌)

| 동작 | 조작 |
|---|---|
| `open(cell)` | 탭 |
| `setCookies(cell, 0..3)` | 길게 누르기 메뉴 1·2·3·회수 |
| `cycleCookies(cell)` | (예전 규칙용) 쌀과자 수 돌리기(0→1→2→3→0) |
| `chord(cell)` | 숫자 칸 두 번 탭 |
| `pass()` | 타이머가 돌 때 "기다리기" 버튼(`canPass`일 때만 보이기) |
| `undo()` | 실행 취소 |
| `revive()` | 광고 본 뒤 이어 하기 |
| `Hint? hint()` | 힌트 → `cell`, `action`(`openStart`/`open`/`feed`/`removeCookies`/`fixCookies`), `weight`, `tier`, `sources`(근거 숫자 칸), `message`(말풍선 한글) |

### 이벤트 (일어난 순서대로)

| 이벤트 | 연출 |
|---|---|
| `ActionRejected(reason)` | 거절(턴 안 씀). 이것만 단독으로 온다 |
| `CellsOpened(cells)` | 풀 부스럭, 연 순서대로 흙바닥 |
| `RestOpened(cells)` | 마지막 마멋 뒤 남은 빈 칸이 촤르르 열림. 바로 뒤 `GameCleared` |
| `CookiesChanged(cell, from, to)` | 쌀과자 놓기·바꾸기·회수 |
| `CookiesReturned(cells)` | 쌀과자가 주머니로 돌아감(깬 칸, 실패 때 빈 칸) |
| `MarmotWoke(cell, weight, cause, turnsLeft)` | "아야!" 튀어나옴, 짧은 진동. `cause`: `opened`/`chain`/`wrongAtEnd` |
| `TimerTicked(cell, turnsLeft)` | 머리 위 숫자 감소, 우리 문 쪽으로 한 발 |
| `MarmotCalmed(cell, weight)` | 오물오물, 다시 잠듦 |
| `MarmotFed(fed)` | 숫자로 확정된 칸에 쌀과자가 맞게 놓여 마멋이 나와 먹음. fed = (칸, 무게) 목록 |
| `MarmotFled(cell, weight, heartsLeft)` | 도망, 긴 진동, 하트 감소. 뒤따라 연쇄 `MarmotWoke` |
| `GameCleared(stars)` | 클리어 |
| `GameFailed(canRevive)` | 실패(이어 하기 버튼) |
| `UndoApplied()`, `Revived(hearts)` | 판 전체 다시 그리기 |

`RejectReason`: `notPlaying`, `mustOpenStart`, `notClosed`, `hasCookies`, `sameCookies`, `badCookieCount`, `notNumber`, `chordMismatch`, `nothingToOpen`, `undoUsed`, `undoUnavailable`, `undoDuringTimer`, `reviveUnavailable`, `noTimer`.

### 결과 넘기기 예

```dart
final s = game.score(elapsedSeconds);
Navigator.pop(context, GameOutcome(
  launch: launch, cleared: game.isCleared, stars: game.stars, score: s.total,
  seconds: elapsedSeconds, fedMarmots: game.fedMarmots, nextAction: action,
));
```
