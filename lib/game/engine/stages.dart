/// 스테이지 표(계획서 4장)와 튜토리얼 판(5장), 미리 만든 판을 [Puzzle]로 바꾸는 곳.
library;

import 'board.dart';
import 'stage_data.dart';

/// 스테이지 한 판의 조건(생성 스크립트와 앱이 같이 쓴다).
class StageSpec {
  const StageSpec(this.stage, this.cols, this.rows, this.small, this.medium, this.large, this.parSeconds,
      [this.label = '']);
  final int stage;
  final int cols;
  final int rows;
  final int small;
  final int medium;
  final int large;
  final int parSeconds;

  /// 난이도 이름(있으면 지도에 표시). 예: 새싹.
  final String label;

  Composition get composition => Composition(small, medium, large);
  int get marmots => small + medium + large;
}

/// 베타 풀밭 지역 12판 (계획서 4장 표).
const List<StageSpec> stageSpecs = [
  StageSpec(1, 7, 7, 5, 0, 0, 90),
  StageSpec(2, 7, 7, 5, 1, 0, 100),
  StageSpec(3, 8, 8, 5, 2, 0, 120),
  StageSpec(4, 8, 8, 6, 2, 0, 140, '새싹'),
  StageSpec(5, 8, 9, 6, 3, 0, 160),
  StageSpec(6, 9, 10, 6, 4, 1, 200),
  StageSpec(7, 9, 11, 6, 5, 2, 240),
  StageSpec(8, 10, 12, 7, 5, 3, 280),
  StageSpec(9, 10, 12, 8, 6, 4, 320, '들판'),
  StageSpec(10, 11, 14, 8, 8, 6, 380),
  StageSpec(11, 12, 15, 9, 10, 8, 440),
  StageSpec(12, 12, 16, 10, 12, 10, 500, '큰 숲'),
];

int get stageCount => stageSpecs.length;

/// 미리 생성해 저장한 판 한 개(생성 파일 `stage_data.dart`가 이 모양으로 담는다).
class StoredBoard {
  const StoredBoard(this.id, this.rows, this.startCol, this.startRow, this.parSeconds);
  final int id;
  final List<String> rows;
  final int startCol;
  final int startRow;
  final int parSeconds;

  Puzzle toPuzzle(String name) => Puzzle.fromRows(
        rows,
        startCol: startCol,
        startRow: startRow,
        parSeconds: parSeconds,
        name: name,
      );
}

/// 스테이지 판(1부터). 없는 번호면 [RangeError].
Puzzle stagePuzzle(int stage) {
  if (stage < 1 || stage > storedStages.length) throw RangeError.range(stage, 1, storedStages.length, 'stage');
  return storedStages[stage - 1].toPuzzle('스테이지 $stage');
}

/// 튜토리얼 판 정의.
class TutorialDef {
  const TutorialDef({
    required this.step,
    required this.title,
    required this.rows,
    required this.startCol,
    required this.startRow,
    this.wakeCol,
    this.wakeRow,
  });

  final int step;
  final String title;
  final List<String> rows;
  final int startCol;
  final int startRow;

  /// 튜토리얼 3: 일부러 열게 할 마멋 칸.
  final int? wakeCol;
  final int? wakeRow;

  Puzzle toPuzzle() => Puzzle.fromRows(rows, startCol: startCol, startRow: startRow, name: '튜토리얼 $step');

  /// 일부러 열 마멋 칸 번호(없으면 null).
  int? get wakeCell => wakeCol == null ? null : wakeRow! * rows.first.length + wakeCol!;
}

/// 손으로 만든 튜토리얼 1~3단계 판. 행 문자열의 숫자는 무게(0 = 빈 칸).
const List<TutorialDef> tutorialDefs = [
  // 1 킁킁 숫자: 5×5, 작은 마멋 2. 시작 칸을 열면 0 연쇄로 거의 다 열리고,
  // 모서리 두 칸만 남는다. 옆 숫자 1을 보고 쌀과자 1개씩 놓으면 끝.
  TutorialDef(
    step: 1,
    title: '킁킁 숫자',
    rows: [
      '10000',
      '00000',
      '00000',
      '00000',
      '00001',
    ],
    startCol: 2,
    startRow: 2,
  ),
  // 2 덩치 조합: 6×6, 작은 2 · 중간 1. 왼쪽 아래 숫자 2 = 작은 둘,
  // 오른쪽 아래 숫자 2 = 중간 하나. 주머니 4로 맞춰 본다.
  TutorialDef(
    step: 2,
    title: '덩치 조합',
    rows: [
      '000000',
      '000000',
      '000000',
      '000000',
      '100020',
      '100000',
    ],
    startCol: 2,
    startRow: 1,
  ),
  // 3 깜짝 타이머: 6×6, 작은 2 · 중간 2. 오른쪽 아래 중간 마멋(4,4)을 일부러 열게 한다.
  // 그 주변 마멋은 (3,5) 중간과 (5,5) 작은 둘뿐이라 3턴 안에 두 번 먹이면 진정된다.
  TutorialDef(
    step: 3,
    title: '깜짝 타이머',
    rows: [
      '000000',
      '000000',
      '000000',
      '000000',
      '100020',
      '000201',
    ],
    startCol: 2,
    startRow: 1,
    wakeCol: 4,
    wakeRow: 4,
  ),
];

/// 튜토리얼 판(1~3).
TutorialDef tutorialDef(int step) {
  if (step < 1 || step > tutorialDefs.length) throw RangeError.range(step, 1, tutorialDefs.length, 'step');
  return tutorialDefs[step - 1];
}
