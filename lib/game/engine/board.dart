/// 판의 모양(열·행·이웃)과 정답 판(마멋 무게 배치) 모델. 순수 Dart.
library;

import 'dart:math';

/// 칸 하나의 종류. 지금은 풀 칸만 쓰고, 이야기 모드의 돌 칸 등은 나중에 추가한다.
/// 돌 칸은 열리지 않고 마멋도 없으며 숫자 계산에서 빠진다(확장용 자리).
enum CellKind { grass, stone }

/// 판의 모양. 칸 번호는 위 행부터, 행 안에서는 왼쪽부터 차례로 붙는다.
///
/// - 네모 판 `BoardLayout(cols, rows)`: 칸 번호는 `row * cols + col`, 이웃 8칸.
/// - 육각형 판 `BoardLayout.hex(size)`: 꼭짓점이 위로 선 육각형 칸이 모여 다시 큰 육각형을 이룬다.
///   [size]는 가장 긴 줄의 칸 수이고, 행 수와 세 방향 대각선의 칸 수도 이와 같다. 이웃 6칸.
///   5면 행마다 3·4·5·4·3칸(19칸), 6이면 3·4·5·6·5·4칸(27칸).
class BoardLayout {
  BoardLayout(this.cols, this.rows)
    : assert(cols > 0 && rows > 0),
      stream = const [],
      hexSize = 0,
      _rowStart = [for (var r = 0; r <= rows; r++) r * cols],
      neighbors = _buildNeighbors(cols, rows);

  BoardLayout.hex(int size)
    : assert(size > 2),
      stream = const [],
      hexSize = size,
      cols = size,
      rows = size,
      _rowStart = _hexRowStart(size),
      neighbors = _buildHexNeighbors(size);

  BoardLayout._stream(BoardLayout base, this.stream)
    : hexSize = base.hexSize,
      cols = base.cols,
      rows = base.rows,
      _rowStart = base._rowStart,
      neighbors = _cutByStream(base, stream);

  /// 같은 모양에 냇물 [stream]이 흐르는 판. 물을 사이에 둔 칸은 이웃에서 빠진다.
  BoardLayout withStream(List<(int, int)> stream) => stream.isEmpty ? this : BoardLayout._stream(this, stream);

  /// 물길이 지나는 면(맞닿은 두 칸). 가장자리에서 샘 쪽으로. 없으면 빈 목록.
  final List<(int, int)> stream;

  /// 가장 긴 행의 칸 수.
  final int cols;
  final int rows;

  /// 육각형 판의 크기(가장 긴 줄의 칸 수). 네모 판은 0.
  final int hexSize;
  bool get isHex => hexSize > 0;

  /// 행마다 첫 칸 번호(끝에 전체 칸 수가 하나 더 있다).
  final List<int> _rowStart;

  /// 칸마다 주변 칸(네모 8 · 육각형 6, 판 밖 제외) 번호 목록.
  final List<List<int>> neighbors;

  int get length => _rowStart.last;
  int rowLength(int row) => _rowStart[row + 1] - _rowStart[row];

  /// [col]은 그 행의 왼쪽부터 센 순서(육각형 판은 행마다 길이가 다르다).
  int index(int col, int row) => _rowStart[row] + col;
  int colOf(int cell) => cell - _rowStart[rowOf(cell)];
  int rowOf(int cell) {
    if (!isHex) return cell ~/ cols;
    var r = 0;
    while (_rowStart[r + 1] <= cell) {
      r++;
    }
    return r;
  }

  bool contains(int col, int row) => col >= 0 && row >= 0 && row < rows && col < rowLength(row);

  // ---- 화면 자리(칸 너비 = 1) ----

  /// 꼭짓점이 위로 선 육각형의 높이 ÷ 너비.
  static final double hexAspect = 2 / sqrt(3);
  static final double _hexRowStep = sqrt(3) / 2;

  /// 칸 하나의 높이.
  double get cellHeight => isHex ? hexAspect : 1;

  /// 판 전체의 너비와 높이.
  double get width => cols.toDouble();
  double get height => isHex ? (rows - 1) * _hexRowStep + hexAspect : rows.toDouble();

  /// 칸을 감싼 사각형의 왼쪽 위.
  double leftOf(int cell) {
    final row = rowOf(cell);
    return colOf(cell) + (cols - rowLength(row)) / 2;
  }

  double topOf(int cell) => rowOf(cell) * (isHex ? _hexRowStep : 1);

  /// 두 칸 중심 사이의 거리.
  double distance(int a, int b) {
    final dx = leftOf(a) - leftOf(b), dy = topOf(a) - topOf(b);
    return sqrt(dx * dx + dy * dy);
  }

  /// 칸과 주변 칸(시작 칸 안전 구역).
  Set<int> zoneAround(int cell) => {cell, ...neighbors[cell]};

  static List<int> _hexRowStart(int size) {
    final longest = size - (size + 1) ~/ 2; // 가장 긴 행
    final out = [0];
    for (var r = 0; r < size; r++) {
      out.add(out.last + size - (r - longest).abs());
    }
    return out;
  }

  static List<List<int>> _buildHexNeighbors(int size) {
    // 칸 중심의 자리 (가로 반 칸 단위, 행). 같은 행이면 2, 위아래 행이면 1만큼 떨어진 칸이 이웃이다.
    final start = _hexRowStart(size);
    final index = <(int, int), int>{};
    for (var r = 0; r < size; r++) {
      final n = start[r + 1] - start[r];
      for (var c = 0; c < n; c++) {
        index[(size - n + c * 2, r)] = index.length;
      }
    }
    const dirs = [(-1, -1), (1, -1), (-2, 0), (2, 0), (-1, 1), (1, 1)];
    return List.unmodifiable([
      for (final (x, r) in index.keys)
        List<int>.unmodifiable([
          for (final (dx, dr) in dirs)
            if (index[(x + dx, r + dr)] case final n?) n,
        ]),
    ]);
  }

  static List<List<int>> _cutByStream(BoardLayout base, List<(int, int)> stream) {
    final wet = {
      for (final (a, b) in stream) ...[(a, b), (b, a)],
    };
    bool open(int a, int b) {
      if (wet.contains((a, b))) return false;
      final dc = base.colOf(b) - base.colOf(a), dr = base.rowOf(b) - base.rowOf(a);
      if (base.isHex || dc == 0 || dr == 0) return true;
      // 대각선: 두 칸을 잇는 ㄱ자 길 둘 가운데 하나라도 물을 건너지 않으면 이웃이다.
      final p = base.index(base.colOf(b), base.rowOf(a)), q = base.index(base.colOf(a), base.rowOf(b));
      return (!wet.contains((a, p)) && !wet.contains((p, b))) || (!wet.contains((a, q)) && !wet.contains((q, b)));
    }

    return List.unmodifiable([
      for (var i = 0; i < base.length; i++)
        List<int>.unmodifiable([
          for (final n in base.neighbors[i])
            if (open(i, n)) n,
        ]),
    ]);
  }

  static List<List<int>> _buildNeighbors(int cols, int rows) {
    final out = <List<int>>[];
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final list = <int>[];
        for (var dr = -1; dr <= 1; dr++) {
          for (var dc = -1; dc <= 1; dc++) {
            if (dr == 0 && dc == 0) continue;
            final nr = r + dr, nc = c + dc;
            if (nr >= 0 && nc >= 0 && nr < rows && nc < cols) list.add(nr * cols + nc);
          }
        }
        out.add(List.unmodifiable(list));
      }
    }
    return List.unmodifiable(out);
  }
}

/// 작은:중간:큰 마멋 수.
class Composition {
  const Composition(this.small, this.medium, this.large);
  final int small;
  final int medium;
  final int large;

  int get count => small + medium + large;
  int get totalWeight => small + medium * 2 + large * 3;

  /// 무게(1~3) → 마리 수.
  Map<int, int> get byWeight => {1: small, 2: medium, 3: large};

  @override
  String toString() => '$small:$medium:$large';
}

/// 정답이 정해진 판 하나: 칸마다 무게(0 = 빈 칸, 1~3 = 마멋), 시작 칸, 기준 시간.
class Puzzle {
  Puzzle({
    required this.layout,
    required List<int> weights,
    required this.start,
    this.parSeconds = 0,
    this.name = '',
    this.fog = const {},
    this.pairs = false,
  })
    : weights = List.unmodifiable(weights) {
    if (weights.length != layout.length) {
      throw ArgumentError('무게 수(${weights.length})가 칸 수(${layout.length})와 다릅니다');
    }
    for (final w in weights) {
      if (w < 0 || w > 3) throw ArgumentError('무게는 0~3이어야 합니다: $w');
    }
    if (start < 0 || start >= layout.length) throw ArgumentError('시작 칸이 판 밖입니다: $start');
    for (final MapEntry(key: cell, value: low) in fog.entries) {
      final s = sniff(cell);
      if (low < 1 || s < low || s > low + 1 || weights[cell] != 0) throw ArgumentError('안개 숫자가 맞지 않습니다: $cell');
    }
    if (pairs && !pairsHold) throw ArgumentError('짝꿍이 맞지 않습니다');
  }

  /// 행 문자열 목록으로 만든다. 예: `['0010', '0200']`. 열 수는 첫 행 길이.
  /// [hex]면 육각형 판: 예 `['001', '0000', '01000', '0000', '100']`.
  factory Puzzle.fromRows(
    List<String> rows, {
    required int startCol,
    required int startRow,
    int parSeconds = 0,
    String name = '',
    bool hex = false,
    List<(int, int)> stream = const [],
    Map<int, int> fog = const {},
    bool pairs = false,
  }) {
    final layout = (hex ? BoardLayout.hex(rows.length) : BoardLayout(rows.first.length, rows.length)).withStream(
      stream,
    );
    if (rows.length != layout.rows) throw ArgumentError('행 수가 맞지 않습니다: ${rows.length}');
    final weights = <int>[];
    for (final (r, row) in rows.indexed) {
      if (row.length != layout.rowLength(r)) throw ArgumentError('행 길이가 맞지 않습니다: $row');
      for (final ch in row.split('')) {
        weights.add(int.parse(ch));
      }
    }
    return Puzzle(
      layout: layout,
      weights: weights,
      start: layout.index(startCol, startRow),
      parSeconds: parSeconds,
      name: name,
      fog: fog,
      pairs: pairs,
    );
  }

  final BoardLayout layout;
  final List<int> weights;
  final int start;
  final int parSeconds;
  final String name;

  /// 안개 숫자: 칸 → 낮은 쪽 값. 화면에는 "낮은 값 또는 그보다 1 큰 값"으로만 보인다.
  final Map<int, int> fog;

  /// 짝꿍 판: 모든 마멋이 꼭 둘씩 이웃해 있고, 다른 짝과는 닿지 않는다.
  final bool pairs;

  /// 마멋마다 이웃한 마멋이 딱 하나인지.
  bool get pairsHold {
    for (var i = 0; i < weights.length; i++) {
      if (weights[i] > 0 && layout.neighbors[i].where((n) => weights[n] > 0).length != 1) return false;
    }
    return true;
  }

  /// 새 규칙(냇물·안개·짝꿍)을 한 줄로 적은 것. 저장해 둔 판이 지금 판과 같은지 볼 때 쓴다.
  String get rulesKey => '${layout.stream}|$fog|$pairs';

  int get cols => layout.cols;
  int get rows => layout.rows;
  int get startCol => layout.colOf(start);
  int get startRow => layout.rowOf(start);

  /// 칸 종류. 지금은 모두 풀 칸.
  CellKind kindAt(int cell) => CellKind.grass;

  bool isMarmot(int cell) => weights[cell] > 0;

  /// 칸 주변(네모 8칸 · 육각형 6칸) 마멋 무게 합(킁킁 숫자).
  int sniff(int cell) {
    var s = 0;
    for (final n in layout.neighbors[cell]) {
      s += weights[n];
    }
    return s;
  }

  int get totalWeight => weights.fold(0, (a, b) => a + b);

  Composition get composition {
    var s = 0, m = 0, l = 0;
    for (final w in weights) {
      if (w == 1) s++;
      if (w == 2) m++;
      if (w == 3) l++;
    }
    return Composition(s, m, l);
  }

  /// 시작 칸과 주변 칸에 마멋이 없는지.
  bool get startZoneSafe => layout.zoneAround(start).every((c) => weights[c] == 0);

  /// 행 문자열 목록(데이터 저장·디버그용).
  List<String> toRows() => [
    for (var r = 0; r < rows; r++) weights.sublist(layout.index(0, r), layout.index(0, r) + layout.rowLength(r)).join(),
  ];

  @override
  String toString() => toRows().join('\n');
}
