/// 판의 모양(열·행·이웃)과 정답 판(마멋 무게 배치) 모델. 순수 Dart.
library;

/// 칸 하나의 종류. 지금은 풀 칸만 쓰고, 이야기 모드의 돌 칸 등은 나중에 추가한다.
/// 돌 칸은 열리지 않고 마멋도 없으며 숫자 계산에서 빠진다(확장용 자리).
enum CellKind { grass, stone }

/// 열×행 판의 모양. 칸 번호는 `row * cols + col`.
class BoardLayout {
  BoardLayout(this.cols, this.rows)
      : assert(cols > 0 && rows > 0),
        neighbors = _buildNeighbors(cols, rows);

  final int cols;
  final int rows;

  /// 칸마다 주변 8칸(판 밖 제외) 번호 목록.
  final List<List<int>> neighbors;

  int get length => cols * rows;
  int index(int col, int row) => row * cols + col;
  int colOf(int cell) => cell % cols;
  int rowOf(int cell) => cell ~/ cols;
  bool contains(int col, int row) => col >= 0 && row >= 0 && col < cols && row < rows;

  /// 칸과 주변 8칸(시작 칸 안전 구역).
  Set<int> zoneAround(int cell) => {cell, ...neighbors[cell]};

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
  }) : weights = List.unmodifiable(weights) {
    if (weights.length != layout.length) {
      throw ArgumentError('무게 수(${weights.length})가 칸 수(${layout.length})와 다릅니다');
    }
    for (final w in weights) {
      if (w < 0 || w > 3) throw ArgumentError('무게는 0~3이어야 합니다: $w');
    }
    if (start < 0 || start >= layout.length) throw ArgumentError('시작 칸이 판 밖입니다: $start');
  }

  /// 행 문자열 목록으로 만든다. 예: `['0010', '0200']`. 열 수는 첫 행 길이.
  factory Puzzle.fromRows(
    List<String> rows, {
    required int startCol,
    required int startRow,
    int parSeconds = 0,
    String name = '',
  }) {
    final layout = BoardLayout(rows.first.length, rows.length);
    final weights = <int>[];
    for (final row in rows) {
      if (row.length != layout.cols) throw ArgumentError('행 길이가 서로 다릅니다: $row');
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
    );
  }

  final BoardLayout layout;
  final List<int> weights;
  final int start;
  final int parSeconds;
  final String name;

  int get cols => layout.cols;
  int get rows => layout.rows;
  int get startCol => layout.colOf(start);
  int get startRow => layout.rowOf(start);

  /// 칸 종류. 지금은 모두 풀 칸.
  CellKind kindAt(int cell) => CellKind.grass;

  bool isMarmot(int cell) => weights[cell] > 0;

  /// 칸 주변 8칸 마멋 무게 합(킁킁 숫자).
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

  /// 시작 칸과 주변 8칸에 마멋이 없는지.
  bool get startZoneSafe => layout.zoneAround(start).every((c) => weights[c] == 0);

  /// 행 문자열 목록(데이터 저장·디버그용).
  List<String> toRows() => [
        for (var r = 0; r < rows; r++)
          weights.sublist(r * cols, (r + 1) * cols).join(),
      ];

  @override
  String toString() => toRows().join('\n');
}
