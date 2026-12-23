/// 계약 파일의 [GameLaunch]·[Difficulty]를 받아 판과 게임을 만드는 진입 함수.
library;

import '../game_contract.dart';
import 'board.dart';
import 'daily.dart';
import 'game.dart';
import 'generator.dart';
import 'stages.dart';

/// 무한 모드 기준 시간(초). 같은 크기 스테이지(4·9·12판)와 맞춘다.
int endlessParSeconds(Difficulty d) => switch (d) {
      Difficulty.sprout => 140,
      Difficulty.field => 320,
      Difficulty.forest => 500,
    };

/// 판을 열기 전에 화면이 알아야 할 것: 크기, 마멋 구성, 기준 시간, 미리 정해진 판(무한 모드는 null).
class BoardSpec {
  const BoardSpec({
    required this.cols,
    required this.rows,
    required this.composition,
    required this.parSeconds,
    required this.puzzle,
  });
  final int cols;
  final int rows;
  final Composition composition;
  final int parSeconds;

  /// 스테이지·튜토리얼은 미리 정해진 판. 무한 모드는 첫 탭 뒤에 만들므로 null.
  final Puzzle? puzzle;

  /// 판의 모양. 무한 모드는 늘 네모 판이다.
  BoardLayout get layout => puzzle?.layout ?? BoardLayout(cols, rows);

  bool get needsGeneration => puzzle == null;
}

/// [launch]에 맞는 판 정보.
BoardSpec boardSpecFor(GameLaunch launch) {
  switch (launch) {
    case TutorialLaunch(:final step):
      final p = tutorialDef(step).toPuzzle();
      return BoardSpec(cols: p.cols, rows: p.rows, composition: p.composition, parSeconds: 0, puzzle: p);
    case StageLaunch(:final stage):
      final p = stagePuzzle(stage);
      return BoardSpec(cols: p.cols, rows: p.rows, composition: p.composition, parSeconds: p.parSeconds, puzzle: p);
    case DailyLaunch(:final date):
      final p = dailyPuzzle(date);
      return BoardSpec(cols: p.cols, rows: p.rows, composition: p.composition, parSeconds: p.parSeconds, puzzle: p);
    case EndlessLaunch(:final difficulty):
      final d = difficulty;
      return BoardSpec(
        cols: d.cols,
        rows: d.rows,
        composition: Composition(d.small, d.medium, d.large),
        parSeconds: endlessParSeconds(d),
        puzzle: null,
      );
  }
}

/// 무한 모드 생성 요청. 첫 탭 칸이 시작 칸(그 칸과 주변 8칸은 안전).
/// `compute(generateEndlessPuzzle, endlessRequest(...))`로 isolate에서 돌린다.
GenerateRequest endlessRequest(Difficulty d, {required int startCol, required int startRow, required int seed}) =>
    GenerateRequest(
      cols: d.cols,
      rows: d.rows,
      small: d.small,
      medium: d.medium,
      large: d.large,
      startCol: startCol,
      startRow: startRow,
      seed: seed,
      parSeconds: endlessParSeconds(d),
      name: '무한 ${d.label}',
    );

/// 판으로 게임을 만든다. 무한 모드는 [startCell]과 [seed]로 그 자리에서 생성(동기, 큰 숲도 보통 1초 안).
/// 화면을 멈추지 않으려면 [endlessRequest] + `compute`로 판을 먼저 만들고 [MarmotGame]을 직접 만든다.
MarmotGame createGame(GameLaunch launch, {int? startCell, int seed = 0}) {
  final spec = boardSpecFor(launch);
  final fixed = spec.puzzle;
  if (fixed != null) return MarmotGame(fixed);
  if (startCell == null) throw ArgumentError('무한 모드는 첫 탭 칸(startCell)이 필요합니다');
  final d = (launch as EndlessLaunch).difficulty;
  final p = generateEndlessPuzzle(
    endlessRequest(d, startCol: startCell % d.cols, startRow: startCell ~/ d.cols, seed: seed),
  );
  return MarmotGame(p);
}
