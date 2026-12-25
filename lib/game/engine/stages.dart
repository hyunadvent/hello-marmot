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

/// 스테이지 100개. 네모·육각형·냇물을 처음부터 섞어 하고, 난이도는 마멋 덩치와 함께 차근차근 오른다.
/// - 덩치: 1~30 작은 마멋(무게 1)만 · 31~60 중간 마멋(무게 2) 한 마리 · 61~90 중간 두 마리 ·
///   91~100 중간 두 마리에 큰 마멋(무게 3) 한 마리.
/// - 판 모양: 4판에 육각형, 7판에 냇물이 처음 나오고, 그 뒤로 네모 · 육각형 · 냇물 네모 · 냇물 육각형을 번갈아 한다.
///   짝꿍은 61판, 안개는 81판부터 섞는다([stageRules]).
/// - 열 판이 한 묶음이다. 묶음의 첫 판은 쉽게 시작하고, 같은 종류의 판은 뒤로 갈수록 마멋과 추리 단계가 는다.
/// - 칸이 너무 작아지지 않게 가로는 8칸까지만 쓴다(네모 8×11, 육각형 크기 8(48칸)까지).
const List<StageSpec> stageSpecs = [
  // 네모: 단계, 가로, 세로, 작은, 중간, 큰, 기준 시간(초), 이름
  // 육각형(hex): 단계, 크기, 작은, 중간, 큰, 기준 시간(초), 이름
  // 1~10
  StageSpec(1, 6, 6, 3, 0, 0, 60),
  StageSpec(2, 6, 6, 4, 0, 0, 70),
  StageSpec(3, 6, 6, 5, 0, 0, 80),
  StageSpec.hex(4, 5, 4, 0, 0, 90),
  StageSpec(5, 7, 7, 6, 0, 0, 100, '새싹'),
  StageSpec.hex(6, 5, 5, 0, 0, 110),
  StageSpec(7, 7, 7, 6, 0, 0, 120),
  StageSpec(8, 7, 7, 8, 0, 0, 130, '들판'),
  StageSpec.hex(9, 6, 6, 0, 0, 140),
  StageSpec(10, 7, 7, 7, 0, 0, 150),
  // 11~20
  StageSpec(11, 8, 8, 8, 0, 0, 160, '숲 입구'),
  StageSpec.hex(12, 6, 6, 0, 0, 165),
  StageSpec(13, 8, 8, 8, 0, 0, 170),
  StageSpec(14, 8, 8, 10, 0, 0, 175),
  StageSpec.hex(15, 6, 6, 0, 0, 180),
  StageSpec.hex(16, 6, 7, 0, 0, 185),
  StageSpec(17, 8, 8, 9, 0, 0, 190),
  StageSpec(18, 8, 8, 11, 0, 0, 195),
  StageSpec.hex(19, 6, 7, 0, 0, 200),
  StageSpec(20, 8, 8, 12, 0, 0, 210, '큰 숲'),
  // 21~30
  StageSpec.hex(21, 6, 7, 0, 0, 212, '꿀벌 언덕'),
  StageSpec(22, 8, 8, 9, 0, 0, 215),
  StageSpec(23, 8, 8, 11, 0, 0, 217),
  StageSpec.hex(24, 6, 7, 0, 0, 220),
  StageSpec.hex(25, 7, 9, 0, 0, 222),
  StageSpec(26, 8, 8, 10, 0, 0, 225),
  StageSpec(27, 8, 9, 12, 0, 0, 227),
  StageSpec.hex(28, 7, 8, 0, 0, 230),
  StageSpec.hex(29, 7, 10, 0, 0, 232),
  StageSpec(30, 8, 9, 12, 0, 0, 235),
  // 31~40
  StageSpec(31, 8, 8, 8, 1, 0, 237, '별빛 언덕'),
  StageSpec.hex(32, 6, 6, 1, 0, 240),
  StageSpec(33, 8, 8, 8, 1, 0, 242),
  StageSpec.hex(34, 6, 6, 1, 0, 245),
  StageSpec(35, 8, 8, 10, 1, 0, 247),
  StageSpec.hex(36, 7, 7, 1, 0, 250),
  StageSpec(37, 8, 9, 10, 1, 0, 252),
  StageSpec.hex(38, 7, 7, 1, 0, 255),
  StageSpec.hex(39, 7, 8, 1, 0, 257),
  StageSpec(40, 8, 9, 12, 1, 0, 260),
  // 41~50
  StageSpec(41, 8, 8, 9, 1, 0, 262, '새벽 호수'),
  StageSpec.hex(42, 7, 8, 1, 0, 265),
  StageSpec(43, 8, 9, 11, 1, 0, 267),
  StageSpec.hex(44, 7, 8, 1, 0, 270),
  StageSpec(45, 8, 9, 11, 1, 0, 272),
  StageSpec.hex(46, 7, 9, 1, 0, 275),
  StageSpec(47, 8, 9, 12, 1, 0, 277),
  StageSpec.hex(48, 7, 9, 1, 0, 280),
  StageSpec(49, 8, 9, 12, 1, 0, 282),
  StageSpec.hex(50, 7, 10, 1, 0, 285),
  // 51~60
  StageSpec(51, 8, 9, 11, 1, 0, 287, '단풍 골짜기'),
  StageSpec.hex(52, 7, 8, 1, 0, 290),
  StageSpec.hex(53, 7, 9, 1, 0, 292),
  StageSpec(54, 8, 9, 11, 1, 0, 295),
  StageSpec(55, 8, 10, 13, 1, 0, 297),
  StageSpec.hex(56, 7, 9, 1, 0, 300),
  StageSpec.hex(57, 8, 10, 1, 0, 302),
  StageSpec(58, 8, 10, 13, 1, 0, 305),
  StageSpec(59, 8, 10, 14, 1, 0, 307),
  StageSpec.hex(60, 8, 10, 1, 0, 310),
  // 61~70
  StageSpec(61, 8, 8, 4, 2, 0, 312, '눈꽃 마을'),
  StageSpec(62, 8, 8, 6, 2, 0, 315),
  StageSpec.hex(63, 7, 8, 2, 0, 317),
  StageSpec.hex(64, 7, 4, 2, 0, 320),
  StageSpec(65, 8, 9, 10, 2, 0, 322),
  StageSpec(66, 8, 9, 8, 2, 0, 325),
  StageSpec.hex(67, 7, 8, 2, 0, 327),
  StageSpec.hex(68, 8, 6, 2, 0, 330),
  StageSpec(69, 8, 10, 13, 2, 0, 332),
  StageSpec(70, 8, 10, 10, 2, 0, 335),
  // 71~80
  StageSpec(71, 8, 10, 12, 2, 0, 337, '벚꽃 동산'),
  StageSpec.hex(72, 8, 6, 2, 0, 340),
  StageSpec(73, 8, 10, 12, 2, 0, 342),
  StageSpec.hex(74, 8, 10, 2, 0, 345),
  StageSpec(75, 8, 10, 8, 2, 0, 347),
  StageSpec.hex(76, 8, 9, 2, 0, 350),
  StageSpec(77, 8, 10, 14, 2, 0, 352),
  StageSpec.hex(78, 8, 8, 2, 0, 355),
  StageSpec(79, 8, 10, 14, 2, 0, 357),
  StageSpec.hex(80, 8, 12, 2, 0, 360),
  // 81~90
  StageSpec(81, 8, 8, 8, 2, 0, 362, '구름 나라'),
  StageSpec(82, 8, 9, 10, 2, 0, 365),
  StageSpec(83, 8, 9, 11, 2, 0, 367),
  StageSpec.hex(84, 7, 8, 2, 0, 370),
  StageSpec(85, 8, 10, 10, 2, 0, 372),
  StageSpec.hex(86, 8, 9, 2, 0, 375),
  StageSpec.hex(87, 8, 10, 2, 0, 377),
  StageSpec(88, 8, 10, 14, 2, 0, 380),
  StageSpec.hex(89, 8, 8, 2, 0, 382),
  StageSpec(90, 8, 10, 13, 2, 0, 385, '무지개 정원'),
  // 91~100
  StageSpec(91, 8, 10, 11, 2, 1, 387),
  StageSpec.hex(92, 8, 8, 2, 1, 390),
  StageSpec(93, 8, 10, 12, 2, 1, 392),
  StageSpec(94, 8, 11, 9, 2, 1, 395),
  StageSpec.hex(95, 8, 9, 2, 1, 397),
  StageSpec(96, 8, 11, 15, 2, 1, 400),
  StageSpec.hex(97, 8, 9, 2, 1, 402),
  StageSpec(98, 8, 11, 14, 2, 1, 405),
  StageSpec.hex(99, 8, 7, 2, 1, 407),
  StageSpec.hex(100, 8, 10, 2, 1, 410),
];

/// 스테이지마다 더하는 새 규칙. 여기 없으면 기본 규칙 그대로다.
/// 냇물은 7판, 짝꿍은 61판, 안개는 81판에서 배우고, 90판부터는 둘을 겹치기도 한다.
const Map<int, BoardRules> stageRules = {
  7: BoardRules(stream: 4),
  10: BoardRules(stream: 5),
  13: BoardRules(stream: 5),
  15: BoardRules(stream: 5),
  17: BoardRules(stream: 6),
  19: BoardRules(stream: 6),
  22: BoardRules(stream: 6),
  24: BoardRules(stream: 6),
  26: BoardRules(stream: 7),
  28: BoardRules(stream: 7),
  30: BoardRules(stream: 8),
  33: BoardRules(stream: 6),
  34: BoardRules(stream: 6),
  37: BoardRules(stream: 7),
  38: BoardRules(stream: 7),
  41: BoardRules(stream: 7),
  44: BoardRules(stream: 8),
  45: BoardRules(stream: 8),
  48: BoardRules(stream: 8),
  49: BoardRules(stream: 9),
  52: BoardRules(stream: 8),
  54: BoardRules(stream: 8),
  56: BoardRules(stream: 9),
  58: BoardRules(stream: 9),
  60: BoardRules(stream: 9),
  61: BoardRules(pairs: true),
  62: BoardRules(pairs: true),
  64: BoardRules(pairs: true),
  65: BoardRules(stream: 8),
  66: BoardRules(pairs: true),
  67: BoardRules(stream: 8),
  68: BoardRules(pairs: true),
  70: BoardRules(pairs: true),
  72: BoardRules(pairs: true),
  73: BoardRules(stream: 9),
  75: BoardRules(pairs: true),
  76: BoardRules(stream: 8),
  78: BoardRules(pairs: true),
  79: BoardRules(stream: 10),
  81: BoardRules(fog: 4),
  82: BoardRules(fog: 5),
  83: BoardRules(stream: 8),
  84: BoardRules(fog: 4),
  85: BoardRules(pairs: true),
  86: BoardRules(fog: 5),
  87: BoardRules(stream: 9),
  88: BoardRules(fog: 7),
  89: BoardRules(pairs: true),
  90: BoardRules(stream: 8, fog: 4),
  93: BoardRules(stream: 9),
  94: BoardRules(pairs: true),
  95: BoardRules(fog: 5),
  97: BoardRules(stream: 8),
  98: BoardRules(fog: 7),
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
