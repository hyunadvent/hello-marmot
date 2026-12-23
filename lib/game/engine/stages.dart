/// 스테이지 표(계획서 4장)와 튜토리얼 판(5장), 미리 만든 판을 [Puzzle]로 바꾸는 곳.
library;

import 'board.dart';
import 'generator.dart' show BoardRules;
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
  ]) : hexSize = 0;

  /// 육각형 판. [hexSize]는 가장 긴 줄의 칸 수(5면 19칸, 6은 27칸, 7은 37칸, 8은 48칸).
  const StageSpec.hex(
    this.stage,
    this.hexSize,
    this.small,
    this.medium,
    this.large,
    this.parSeconds, [
    this.label = '',
  ]) : cols = hexSize,
       rows = hexSize;

  final int stage;
  final int cols;
  final int rows;

  /// 육각형 판의 크기. 네모 판은 0.
  final int hexSize;
  bool get isHex => hexSize > 0;
  final int small;
  final int medium;
  final int large;
  final int parSeconds;

  /// 난이도 이름(있으면 지도에 표시). 예: 새싹.
  final String label;

  Composition get composition => Composition(small, medium, large);
  int get marmots => small + medium + large;
}

/// 스테이지 100개. 난이도는 차근차근 오른다.
/// - 1~10: 작은 마멋(무게 1)만. 판은 1~4 6×6, 5~7 7×7, 8~10 8×8.
/// - 11~20: 8×8에 중간 마멋(무게 2)이 딱 한 마리, 나머지는 작은 마멋. 큰 마멋은 90판부터 나온다.
/// - 같은 크기 안에서는 마멋을 한 마리씩 늘리고, 생성 스크립트가 뒤 판일수록 더 깊은 추리가 필요한 판을 고른다.
/// - 21~40: 육각형 판. 21~25는 크기 5(19칸), 26~40은 크기 6(27칸).
///   21~30은 작은 마멋만, 31~35는 중간 마멋 한 마리, 36~40은 중간 마멋 두 마리가 섞인다.
///   새 조건이 시작되는 판(21·26·31·36)은 조금 쉽게 시작해 다섯 판에 걸쳐 어려워진다.
/// - 41~100: 네모 판과 육각형 판을 다섯 판쯤씩 번갈아 하며, 스무 판쯤마다 새 규칙([stageRules])을 하나씩 배운다.
///   41 냇물 · 61 짝꿍 · 81 안개. 배우는 판은 작게 시작하고, 사이에는 익숙한 규칙과 섞는다.
///   칸이 너무 작아지지 않게 가로는 8칸까지만 쓴다(네모 8×11, 육각형 크기 8(48칸)까지).
///   큰 마멋(무게 3)은 마지막 90~100판에만: 90~97은 한 마리, 98~100은 두 마리.
const List<StageSpec> stageSpecs = [
  // 네모: 단계, 가로, 세로, 작은, 중간, 큰, 기준 시간(초), 이름
  StageSpec(1, 6, 6, 3, 0, 0, 60),
  StageSpec(2, 6, 6, 4, 0, 0, 70),
  StageSpec(3, 6, 6, 5, 0, 0, 80),
  StageSpec(4, 6, 6, 6, 0, 0, 90),
  StageSpec(5, 7, 7, 6, 0, 0, 100, '새싹'),
  StageSpec(6, 7, 7, 7, 0, 0, 110),
  StageSpec(7, 7, 7, 8, 0, 0, 120),
  StageSpec(8, 8, 8, 8, 0, 0, 130, '들판'),
  StageSpec(9, 8, 8, 9, 0, 0, 140),
  StageSpec(10, 8, 8, 10, 0, 0, 150),
  StageSpec(11, 8, 8, 8, 1, 0, 160, '숲 입구'),
  StageSpec(12, 8, 8, 8, 1, 0, 165),
  StageSpec(13, 8, 8, 9, 1, 0, 170),
  StageSpec(14, 8, 8, 9, 1, 0, 175),
  StageSpec(15, 8, 8, 10, 1, 0, 180),
  StageSpec(16, 8, 8, 10, 1, 0, 185),
  StageSpec(17, 8, 8, 11, 1, 0, 190),
  StageSpec(18, 8, 8, 11, 1, 0, 195),
  StageSpec(19, 8, 8, 12, 1, 0, 200),
  StageSpec(20, 8, 8, 12, 1, 0, 210, '큰 숲'),
  // 육각형: 단계, 크기, 작은, 중간, 큰, 기준 시간(초), 이름
  StageSpec.hex(21, 5, 5, 0, 0, 90, '꿀벌 언덕'),
  StageSpec.hex(22, 5, 5, 0, 0, 95),
  StageSpec.hex(23, 5, 6, 0, 0, 100),
  StageSpec.hex(24, 5, 6, 0, 0, 110),
  StageSpec.hex(25, 5, 7, 0, 0, 120),
  StageSpec.hex(26, 6, 6, 0, 0, 125),
  StageSpec.hex(27, 6, 6, 0, 0, 130),
  StageSpec.hex(28, 6, 7, 0, 0, 135),
  StageSpec.hex(29, 6, 7, 0, 0, 145),
  StageSpec.hex(30, 6, 8, 0, 0, 155),
  StageSpec.hex(31, 6, 6, 1, 0, 160, '별빛 언덕'),
  StageSpec.hex(32, 6, 6, 1, 0, 165),
  StageSpec.hex(33, 6, 7, 1, 0, 170),
  StageSpec.hex(34, 6, 7, 1, 0, 180),
  StageSpec.hex(35, 6, 8, 1, 0, 190),
  StageSpec.hex(36, 6, 6, 2, 0, 195),
  StageSpec.hex(37, 6, 6, 2, 0, 200),
  StageSpec.hex(38, 6, 7, 2, 0, 210),
  StageSpec.hex(39, 6, 7, 2, 0, 220),
  StageSpec.hex(40, 6, 8, 2, 0, 230),
  // 41~45: 냇물 배우기(네모)
  StageSpec(41, 8, 8, 8, 1, 0, 235, '새벽 호수'),
  StageSpec(42, 8, 8, 9, 1, 0, 238),
  StageSpec(43, 8, 8, 9, 2, 0, 241),
  StageSpec(44, 8, 9, 10, 2, 0, 244),
  StageSpec(45, 8, 9, 11, 2, 0, 247),
  // 46~50: 냇물이 흐르는 육각형
  StageSpec.hex(46, 7, 7, 1, 0, 250),
  StageSpec.hex(47, 7, 7, 2, 0, 253),
  StageSpec.hex(48, 7, 8, 2, 0, 256),
  StageSpec.hex(49, 7, 8, 2, 0, 259),
  StageSpec.hex(50, 7, 9, 2, 0, 262),
  // 51~55: 쉬어 가기. 예전 규칙과 냇물을 번갈아
  StageSpec(51, 8, 9, 11, 3, 0, 265, '단풍 골짜기'),
  StageSpec(52, 8, 9, 12, 3, 0, 268),
  StageSpec(53, 8, 9, 12, 3, 0, 271),
  StageSpec(54, 8, 9, 13, 3, 0, 274),
  StageSpec(55, 8, 9, 13, 3, 0, 277),
  // 56~60: 육각형, 예전 규칙과 냇물
  StageSpec.hex(56, 7, 8, 3, 0, 280),
  StageSpec.hex(57, 7, 8, 3, 0, 283),
  StageSpec.hex(58, 7, 9, 3, 0, 286),
  StageSpec.hex(59, 7, 9, 3, 0, 289),
  StageSpec.hex(60, 7, 10, 3, 0, 292),
  // 61~65: 짝꿍 배우기(네모)
  StageSpec(61, 8, 8, 6, 0, 0, 295, '눈꽃 마을'),
  StageSpec(62, 8, 8, 8, 0, 0, 298),
  StageSpec(63, 8, 9, 8, 2, 0, 301),
  StageSpec(64, 8, 9, 8, 2, 0, 304),
  StageSpec(65, 8, 10, 9, 3, 0, 307),
  // 66~70: 짝꿍 육각형
  StageSpec.hex(66, 7, 6, 0, 0, 310),
  StageSpec.hex(67, 7, 4, 2, 0, 313),
  StageSpec.hex(68, 8, 6, 2, 0, 316),
  StageSpec.hex(69, 8, 6, 2, 0, 319),
  StageSpec.hex(70, 8, 7, 3, 0, 322),
  // 71~75: 예전 규칙 · 냇물 · 짝꿍 섞기
  StageSpec(71, 8, 10, 13, 3, 0, 325, '벚꽃 동산'),
  StageSpec(72, 8, 10, 13, 3, 0, 328),
  StageSpec(73, 8, 10, 9, 3, 0, 331),
  StageSpec(74, 8, 10, 13, 4, 0, 334),
  StageSpec(75, 8, 10, 14, 4, 0, 337),
  // 76~80: 육각형으로 섞기
  StageSpec.hex(76, 8, 10, 3, 0, 340),
  StageSpec.hex(77, 8, 7, 3, 0, 343),
  StageSpec.hex(78, 8, 10, 3, 0, 346),
  StageSpec.hex(79, 8, 11, 3, 0, 349),
  StageSpec.hex(80, 8, 11, 4, 0, 352),
  // 81~85: 안개 숫자 배우기(네모)
  StageSpec(81, 8, 8, 9, 1, 0, 355, '구름 나라'),
  StageSpec(82, 8, 9, 11, 2, 0, 358),
  StageSpec(83, 8, 10, 13, 3, 0, 361),
  StageSpec(84, 8, 10, 13, 4, 0, 364),
  StageSpec(85, 8, 11, 15, 4, 0, 367),
  // 86~89: 안개 낀 육각형
  StageSpec.hex(86, 7, 8, 2, 0, 370),
  StageSpec.hex(87, 8, 10, 3, 0, 373),
  StageSpec.hex(88, 8, 10, 4, 0, 376),
  StageSpec.hex(89, 8, 11, 4, 0, 379),
  // 90~94: 큰 마멋 등장 + 배운 규칙 모두
  StageSpec(90, 8, 10, 12, 3, 1, 382, '무지개 정원'),
  StageSpec(91, 8, 11, 14, 4, 1, 385),
  StageSpec(92, 8, 11, 14, 4, 1, 388),
  StageSpec(93, 8, 11, 9, 2, 1, 391),
  StageSpec(94, 8, 11, 15, 4, 1, 394),
  // 95~100: 육각형 마무리
  StageSpec.hex(95, 8, 10, 4, 1, 397),
  StageSpec.hex(96, 8, 6, 3, 1, 400),
  StageSpec.hex(97, 8, 10, 4, 1, 403),
  StageSpec.hex(98, 8, 10, 4, 2, 406),
  StageSpec.hex(99, 8, 10, 4, 2, 409),
  StageSpec.hex(100, 8, 11, 4, 2, 412),
];

/// 스테이지마다 더하는 새 규칙. 여기 없으면 예전 규칙 그대로다.
/// 스무 판쯤마다 하나씩, 작은 판에서 배우고 → 익숙한 규칙과 섞고 → 마지막 구역에서 모두 만난다.
const Map<int, BoardRules> stageRules = {
  // 새벽 호수: 냇물
  41: BoardRules(stream: 5),
  42: BoardRules(stream: 6),
  43: BoardRules(stream: 6),
  44: BoardRules(stream: 7),
  45: BoardRules(stream: 8),
  46: BoardRules(stream: 7),
  47: BoardRules(stream: 8),
  48: BoardRules(stream: 8),
  49: BoardRules(stream: 9),
  50: BoardRules(stream: 10),
  53: BoardRules(stream: 8),
  55: BoardRules(stream: 9),
  57: BoardRules(stream: 9),
  60: BoardRules(stream: 7),
  // 눈꽃 마을: 짝꿍
  61: BoardRules(pairs: true),
  62: BoardRules(pairs: true),
  63: BoardRules(pairs: true),
  64: BoardRules(pairs: true),
  65: BoardRules(pairs: true),
  66: BoardRules(pairs: true),
  67: BoardRules(pairs: true),
  68: BoardRules(pairs: true),
  69: BoardRules(pairs: true),
  70: BoardRules(pairs: true),
  72: BoardRules(stream: 9),
  73: BoardRules(pairs: true),
  75: BoardRules(stream: 10),
  77: BoardRules(pairs: true),
  78: BoardRules(stream: 9),
  80: BoardRules(stream: 9),
  // 구름 나라: 안개
  81: BoardRules(fog: 4),
  82: BoardRules(fog: 5),
  83: BoardRules(fog: 6),
  84: BoardRules(fog: 7),
  85: BoardRules(fog: 8),
  86: BoardRules(fog: 4),
  87: BoardRules(fog: 5),
  88: BoardRules(fog: 6),
  89: BoardRules(fog: 6),
  // 무지개 정원: 모두 섞기
  91: BoardRules(stream: 10),
  92: BoardRules(fog: 7),
  93: BoardRules(pairs: true),
  94: BoardRules(stream: 9, fog: 5),
  96: BoardRules(pairs: true),
  97: BoardRules(fog: 6),
  98: BoardRules(stream: 9),
  99: BoardRules(pairs: true, fog: 4),
  100: BoardRules(stream: 8, fog: 4),
};

BoardRules rulesOf(int stage) => stageRules[stage] ?? const BoardRules();

/// 새 규칙의 종류(소개 팝업·표시용).
enum RuleKind { stream, pairs, fog }

/// 그 스테이지에 쓰이는 새 규칙들.
List<RuleKind> ruleKindsOf(int stage) {
  final r = rulesOf(stage);
  return [if (r.stream > 0) RuleKind.stream, if (r.pairs) RuleKind.pairs, if (r.fog > 0) RuleKind.fog];
}

/// 그 스테이지에서 처음 나오는 새 규칙. 없으면 null.
RuleKind? newRuleAt(int stage) {
  for (final k in ruleKindsOf(stage)) {
    if (!stageRules.keys.any((s) => s < stage && ruleKindsOf(s).contains(k))) return k;
  }
  return null;
}

int get stageCount => stageSpecs.length;

/// 육각형 판이 처음 나오는 스테이지인지(소개 팝업용).
bool isFirstHexStage(int stage) => stageSpecs.indexWhere((s) => s.isHex) == stage - 1;

/// 그 스테이지에서 처음 나오는 덩치(1 작은 · 2 중간 · 3 큰의 무게로). 없으면 null.
int? newWeightAt(int stage) {
  if (stage < 1 || stage > stageSpecs.length) return null;
  final s = stageSpecs[stage - 1];
  final before = stageSpecs.take(stage - 1);
  if (s.large > 0 && before.every((p) => p.large == 0)) return 3;
  if (s.medium > 0 && before.every((p) => p.medium == 0)) return 2;
  return null;
}

/// 미리 생성해 저장한 판 한 개(생성 파일 `stage_data.dart`가 이 모양으로 담는다).
class StoredBoard {
  const StoredBoard(
    this.id,
    this.rows,
    this.startCol,
    this.startRow,
    this.parSeconds, {
    this.hex = false,
    this.stream = const [],
    this.fog = const {},
    this.pairs = false,
  });
  final int id;
  final List<String> rows;
  final int startCol;
  final int startRow;
  final int parSeconds;

  /// 육각형 판(행 길이가 가운데로 갈수록 길어진다).
  final bool hex;

  /// 냇물이 지나는 면, 안개 숫자(칸 → 낮은 쪽 값), 짝꿍 판인지.
  final List<(int, int)> stream;
  final Map<int, int> fog;
  final bool pairs;

  Puzzle toPuzzle(String name) => Puzzle.fromRows(
    rows,
    startCol: startCol,
    startRow: startRow,
    parSeconds: parSeconds,
    name: name,
    hex: hex,
    stream: stream,
    fog: fog,
    pairs: pairs,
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
