/// 오늘의 마멋: 날짜 → 판. 서버 없이도 모두에게 같은 판이 나온다.
library;

import 'dart:math';

import 'board.dart';
import 'daily_data.dart';
import 'stages.dart';

/// 요일마다 판의 조건(월요일부터). 월요일은 쉽고 주말로 갈수록 어렵다. 모두 2~4분 안에 풀리는 크기.
const List<StageSpec> dailySpecs = [
  StageSpec(1, 7, 7, 8, 0, 0, 120, '가볍게 몸풀기'),
  StageSpec.hex(2, 5, 6, 0, 0, 100, '작은 벌집'),
  StageSpec(3, 8, 8, 9, 1, 0, 150, '한가운데 고비'),
  StageSpec.hex(4, 6, 6, 1, 0, 150, '벌집 산책'),
  StageSpec(5, 8, 8, 10, 2, 0, 180, '금요일의 추리'),
  StageSpec.hex(6, 7, 8, 2, 0, 220, '큰 벌집'),
  StageSpec(7, 8, 9, 11, 2, 1, 240, '큰 마멋의 날'),
];

/// 저장해 둔 주 수. 다 쓰면 뒤집거나 돌린 모양으로 다시 돈다([_variants]배).
const int dailyWeeks = 12;
const int _variants = 4;

/// 첫 주의 월요일.
final DateTime _epoch = DateTime.utc(2026, 12, 21);

/// 그날의 판. 뒤집어도 규칙이 같아 찍지 않고 풀리는 것은 그대로다.
Puzzle dailyPuzzle(DateTime date) {
  // 서머타임에 흔들리지 않게 UTC 자정끼리 뺀다.
  final days = DateTime.utc(date.year, date.month, date.day).difference(_epoch).inDays;
  final week = (days / 7).floor();
  return dailyBoard((week % dailyWeeks) * 7 + days % 7, (week / dailyWeeks).floor() % _variants, name: dailyName(date));
}

/// 저장한 판 [index]를 [variant]만큼 바꾼 판([varyBoard]).
Puzzle dailyBoard(int index, int variant, {String name = ''}) {
  final b = storedDailies[index];
  final (rows, col, row) = varyBoard(b.rows, b.startCol, b.startRow, variant, hex: b.hex);
  return Puzzle.fromRows(rows, startCol: col, startRow: row, parSeconds: b.parSeconds, name: name, hex: b.hex);
}

/// 판과 시작 칸을 [variant]만큼 바꾼다(1 좌우 뒤집기, 2 위아래 뒤집기, 3 둘 다).
/// 육각형 판은 짝수 크기면 위아래 모양이 달라, 위아래 뒤집기 대신 1/3바퀴를 돌린다.
(List<String>, int, int) varyBoard(List<String> board, int startCol, int startRow, int variant, {required bool hex}) {
  var rows = board;
  var col = startCol, row = startRow;
  if (variant & 1 != 0) {
    col = rows[row].length - 1 - col;
    rows = [for (final r in rows) r.split('').reversed.join()];
  }
  if (variant & 2 != 0 && hex) {
    (rows, col, row) = _turnHex(rows, col, row);
  } else if (variant & 2 != 0) {
    row = rows.length - 1 - row;
    rows = rows.reversed.toList();
  }
  return (rows, col, row);
}

/// 육각형 판을 1/3바퀴 돌린다. 칸을 세 방향 좌표(합이 일정)로 적고 순서를 한 칸씩 민다.
(List<String>, int, int) _turnHex(List<String> rows, int startCol, int startRow) {
  final widest = rows.fold(0, (m, r) => max(m, r.length));
  final cells = [
    for (final (r, line) in rows.indexed)
      for (var c = 0; c < line.length; c++) (r, c),
  ];
  List<int> raw((int, int) at) {
    final (r, c) = at;
    final x = widest - rows[r].length + 2 * c; // 반 칸 단위 가로 위치
    return [2 * r, x - r, -x - r];
  }

  final low = [for (var i = 0; i < 3; i++) cells.map((at) => raw(at)[i]).reduce(min)];
  (int, int, int) key((int, int) at) {
    final v = raw(at);
    return (v[0] - low[0], v[1] - low[1], v[2] - low[2]);
  }

  final byKey = {for (final at in cells) key(at): at};
  (int, int) from((int, int) at) {
    final (u, v, w) = key(at);
    return byKey[(v, w, u)]!;
  }

  final start = cells.firstWhere((at) => from(at) == (startRow, startCol));
  final turned = [
    for (final (r, line) in rows.indexed)
      [
        for (var c = 0; c < line.length; c++)
          if (from((r, c)) case (final fr, final fc)) rows[fr][fc],
      ].join(),
  ];
  return (turned, start.$2, start.$1);
}

StageSpec dailySpecOf(DateTime date) => dailySpecs[date.weekday - 1];

String dailyName(DateTime date) => '오늘의 마멋 ${date.month}월 ${date.day}일';
