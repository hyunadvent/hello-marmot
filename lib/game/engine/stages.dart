/// 스테이지 표(계획서 4장)와 튜토리얼 판(5장), 미리 만든 판을 [Puzzle]로 바꾸는 곳.
library;

import 'board.dart';
import 'stage_data.dart';

/// 스테이지 한 판의 조건(생성 스크립트와 앱이 같이 쓴다).
class StageSpec {
  const StageSpec(
    this.stage,
    this.cols,
    this.rows,
    this.small,
    this.medium,
    this.large,
    this.parSeconds, [
    this.label = '',
  ]);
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

/// 풀밭 지역 20판. 난이도는 천천히 오른다.
/// - 1~3: 작은 마멋만. 4: 중간 마멋 첫 등장(1마리). 9: 큰 마멋 첫 등장(1마리).
/// - 그 뒤로는 한 판에 판 크기 한 줄 또는 마멋 한두 마리씩만 늘린다.
/// - 판은 휴대폰 세로 화면에 칸이 너무 작아지지 않게 12×16까지만.
const List<StageSpec> stageSpecs = [
  // 단계, 가로, 세로, 작은, 중간, 큰, 기준 시간(초), 이름
  StageSpec(1, 7, 7, 5, 0, 0, 90),
  StageSpec(2, 7, 7, 6, 0, 0, 100),
  StageSpec(3, 7, 8, 7, 0, 0, 110),
  StageSpec(4, 8, 8, 6, 1, 0, 130, '새싹'),
  StageSpec(5, 8, 8, 6, 2, 0, 140),
  StageSpec(6, 8, 9, 7, 2, 0, 150),
  StageSpec(7, 8, 9, 7, 3, 0, 165),
  StageSpec(8, 9, 10, 8, 3, 0, 190),
  StageSpec(9, 9, 10, 7, 3, 1, 210, '들판'),
  StageSpec(10, 9, 11, 8, 3, 1, 230),
  StageSpec(11, 10, 11, 8, 4, 1, 250),
  StageSpec(12, 10, 12, 8, 4, 2, 280),
  StageSpec(13, 10, 12, 9, 5, 2, 300),
  StageSpec(14, 10, 13, 9, 5, 3, 330),
  StageSpec(15, 11, 13, 9, 6, 3, 360, '숲 입구'),
  StageSpec(16, 11, 14, 10, 6, 3, 390),
  StageSpec(17, 11, 14, 10, 7, 4, 420),
  StageSpec(18, 12, 15, 11, 7, 4, 450),
  StageSpec(19, 12, 15, 11, 8, 5, 480),
  StageSpec(20, 12, 16, 11, 9, 6, 520, '큰 숲'),
];

int get stageCount => stageSpecs.length;

/// 그 스테이지에서 처음 나오는 덩치(1 작은 · 2 중간 · 3 큰의 무게로). 없으면 null.
int? newWeightAt(int stage) {
  if (stage < 1 || stage > stageSpecs.length) return null;
  final s = stageSpecs[stage - 1];
  final prev = stage == 1 ? null : stageSpecs[stage - 2];
  if (s.large > 0 && (prev == null || prev.large == 0)) return 3;
  if (s.medium > 0 && (prev == null || prev.medium == 0)) return 2;
  return null;
}

/// 미리 생성해 저장한 판 한 개(생성 파일 `stage_data.dart`가 이 모양으로 담는다).
class StoredBoard {
  const StoredBoard(this.id, this.rows, this.startCol, this.startRow, this.parSeconds);
  final int id;
  final List<String> rows;
  final int startCol;
  final int startRow;
  final int parSeconds;

  Puzzle toPuzzle(String name) =>
      Puzzle.fromRows(rows, startCol: startCol, startRow: startRow, parSeconds: parSeconds, name: name);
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
  TutorialDef(step: 1, title: '킁킁 숫자', rows: ['10000', '00000', '00000', '00000', '00001'], startCol: 2, startRow: 2),
  // 2 숫자 이어 보기: 6×6, 작은 마멋 3(튜토리얼·1~3단계는 작은 마멋만).
  // 왼쪽 아래 숫자 2 = 작은 둘(위의 1과 이어 보면 확실), 오른쪽 숫자 1 = 작은 하나.
  TutorialDef(
    step: 2,
    title: '숫자 이어 보기',
    rows: ['000000', '000000', '000000', '000000', '100010', '100000'],
    startCol: 2,
    startRow: 1,
  ),
  // 3 조심!: 6×6, 작은 마멋 4. 오른쪽 아래 마멋(4,4)을 일부러 열게 해,
  // 마멋 칸을 열면 바로 도망가고 하트가 준다는 것을 보여 준다.
  TutorialDef(
    step: 3,
    title: '조심!',
    rows: ['000000', '000000', '000000', '000000', '100010', '100100'],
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
