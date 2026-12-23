/// 헬로우 마멋 규칙 엔진 공개 API. 화면 쪽은 이 파일 하나만 import 한다.
/// 공개 API 요약은 `docs/rules.md` 끝.
library;

export 'board.dart';
export 'daily.dart';
export 'events.dart';
export 'game.dart';
export 'generator.dart' show BoardRules, GenerateRequest, GenerateResult, generatePuzzle, generateEndlessPuzzle;
export 'hint.dart';
export 'launch.dart';
export 'solver.dart' show DeductionTier, SolveReport, solvePuzzle, isNoGuessSolvable;
export 'stages.dart';
export 'stream.dart';
