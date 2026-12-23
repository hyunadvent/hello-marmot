/// 힌트: 지금 보이는 정보만으로 확정되는 칸 하나와 그 이유.
library;

import 'dart:typed_data';

import 'game.dart';
import 'solver.dart';

/// 힌트가 권하는 동작.
enum HintAction {
  /// 시작 칸을 연다(첫 동작 전).
  openStart,

  /// 비어 있는 칸이니 연다.
  open,

  /// 마멋이 있으니 쌀과자 [Hint.weight]개를 놓는다.
  feed,

  /// 비어 있는 칸에 쌀과자가 잘못 놓였으니 회수한다.
  removeCookies,

  /// 쌀과자 양이 틀렸으니 [Hint.weight]개로 바꾼다.
  fixCookies,
}

/// 힌트 하나.
class Hint {
  const Hint({
    required this.cell,
    required this.action,
    required this.weight,
    required this.tier,
    required this.sources,
    required this.message,
  });

  /// 가리키는 칸.
  final int cell;
  final HintAction action;

  /// 그 칸의 무게(0 = 빈 칸).
  final int weight;

  /// 어떤 추리로 알았는지.
  final DeductionTier tier;

  /// 근거가 된 숫자 칸들(화면에서 함께 반짝이게).
  final List<int> sources;

  /// 말풍선 문장(한글).
  final String message;

  @override
  String toString() => 'Hint($cell, ${action.name}, w$weight, ${tier.name}, $sources)';
}

const _sizeName = {1: '작은', 2: '중간', 3: '큰'};

/// 게임 상태에서 힌트를 찾는다(힌트 횟수는 세지 않음). 찾을 게 없으면 null.
Hint? findHint(MarmotGame game) {
  if (!game.started) {
    return Hint(
      cell: game.startCell,
      action: HintAction.openStart,
      weight: 0,
      tier: DeductionTier.single,
      sources: const [],
      message: '반짝이는 시작 칸부터 열어 보세요. 시작 칸과 그 주변에는 마멋이 없어요.',
    );
  }
  final layout = game.layout;
  final base = Deducer(layout, game.totalWeight, pairs: game.puzzle.pairs);
  for (var i = 0; i < game.cellCount; i++) {
    final s = game.stateOf(i);
    if (s == CellState.opened) {
      base.addClue(game.puzzle, i);
    } else if (s != CellState.closed) {
      base.fix(i, game.revealedWeightAt(i)!);
    }
  }

  // 할 일이 있는 칸인지: (칸, 값) → 동작.
  HintAction? actionFor(int cell, int v) {
    if (game.stateOf(cell) != CellState.closed) return null;
    final c = game.cookiesAt(cell);
    if (v == 0) return c > 0 ? HintAction.removeCookies : HintAction.open;
    if (c == v) return null;
    return c == 0 ? HintAction.feed : HintAction.fixCookies;
  }

  int priority(HintAction a) => switch (a) {
        HintAction.removeCookies || HintAction.fixCookies => 0,
        HintAction.open => 1,
        HintAction.feed => 2,
        HintAction.openStart => 3,
      };

  // 깜짝 타이머가 돌면 깨어난 마멋 이웃 칸이 급하다.
  final urgent = <int>{
    for (final m in game.activeTimers.keys) ...layout.neighbors[m],
  };
  int rank(int cell, HintAction a) => (urgent.contains(cell) ? 0 : 10) + priority(a);

  // 후보들 중 고르기: 급한 칸 > 실수 고치기 > 열기 > 먹이기, 같으면 칸 번호 작은 것.
  Hint? pickFrom(Uint8List dom, DeductionTier tier, List<int> Function(int cell) sourcesOf, {bool byPair = false}) {
    int? best;
    HintAction? bestA;
    var bestV = 0;
    for (var i = 0; i < dom.length; i++) {
      final v = singleValue(dom[i]);
      if (v < 0) continue;
      final a = actionFor(i, v);
      if (a == null) continue;
      if (bestA == null || rank(i, a) < rank(best!, bestA)) {
        best = i;
        bestA = a;
        bestV = v;
      }
    }
    if (best == null) return null;
    final sources = sourcesOf(best);
    return Hint(
      cell: best,
      action: bestA!,
      weight: bestV,
      tier: tier,
      sources: sources,
      message: _message(tier, bestA, bestV, sources.isEmpty ? null : game.numberTextAt(sources.first), byPair: byPair),
    );
  }

  List<int> adjacentNumbers(int cell) => [
        for (final n in layout.neighbors[cell])
          if (game.stateOf(n) == CellState.opened) n,
      ];

  // 1단계: 숫자 하나만으로.
  {
    Hint? best;
    for (final src in base.numberCells.toList()..sort()) {
      final view = base.singleConstraintView(src);
      final dom = Uint8List(game.cellCount)..fillRange(0, game.cellCount, 0xF);
      view.forEach((c, m) => dom[c] = m);
      final h = pickFrom(dom, DeductionTier.single, (_) => [src]);
      if (h != null && (best == null || rank(h.cell, h.action) < rank(best.cell, best.action))) best = h;
    }
    if (best != null) return best;
  }

  // 2단계: 여러 숫자 이어서(주머니 없이).
  final chain = base.copy(pairs: false);
  if (chain.propagate(useGlobal: false)) {
    final h = pickFrom(chain.dom, DeductionTier.chain, adjacentNumbers);
    if (h != null) return h;
  }
  // 짝꿍 규칙까지.
  if (base.pairs) {
    final paired = base.copy();
    if (paired.propagate(useGlobal: false)) {
      final h = pickFrom(paired.dom, DeductionTier.chain, adjacentNumbers, byPair: true);
      if (h != null) return h;
    }
  }

  // 3단계: 주머니까지.
  final full = base.copy();
  if (!full.propagate()) return null;
  {
    final h = pickFrom(full.dom, DeductionTier.pouch, adjacentNumbers);
    if (h != null) return h;
  }

  // 4단계: 가정해 보면 모순.
  try {
    while (full.probeAll()) {
      final h = pickFrom(full.dom, DeductionTier.contradiction, adjacentNumbers);
      if (h != null) return h;
    }
    // 5단계: 전수 조사.
    while (full.exhaustive()) {
      final h = pickFrom(full.dom, DeductionTier.exhaustive, adjacentNumbers);
      if (h != null) return h;
      while (full.probeAll()) {
        final h2 = pickFrom(full.dom, DeductionTier.exhaustive, adjacentNumbers);
        if (h2 != null) return h2;
      }
    }
  } on StateError {
    return null;
  }

  // 6단계: 처음부터 차근차근 다시 풀기. 위 단계는 지금 보이는 숫자를 한꺼번에 놓고 보므로, 이어진 구역이
  // 전수 조사 한도보다 커지면 판을 검증할 때는 풀렸던 곳도 못 찾는다. 검증 때와 같은 순서로 풀면서
  // 아직 하지 않은 첫 일을 찾는다. 그 전까지 쓴 칸은 모두 이미 연 칸이라 지금 보이는 정보만 쓴다.
  Hint? replay;
  solvePuzzle(
    game.puzzle,
    stopWhen: (d) => (replay = pickFrom(d.dom, DeductionTier.exhaustive, adjacentNumbers)) != null,
  );
  return replay;
}

String _message(DeductionTier tier, HintAction action, int weight, String? number, {bool byPair = false}) {
  final why = switch (tier) {
    _ when byPair => '짝꿍은 꼭 둘씩 붙어 있고 다른 짝과는 닿지 않으니',
    DeductionTier.single => number == null ? '주변 숫자를 보면' : '숫자 $number 칸 주변을 보면',
    DeductionTier.chain => '주변 숫자 몇 개를 이어서 보면',
    DeductionTier.pouch => '쌀과자 주머니에 남은 무게까지 따져 보면',
    DeductionTier.contradiction => weight == 0
        ? '이 칸에 마멋이 있다고 가정하면 주변 숫자가 맞지 않아요. 그래서'
        : '이 칸이 비었거나 다른 덩치라고 가정하면 주변 숫자가 맞지 않아요. 그래서',
    DeductionTier.exhaustive => '이 근처에 마멋을 놓는 방법을 모두 따져 보면',
  };
  final size = _sizeName[weight] ?? '';
  return switch (action) {
    HintAction.open => '$why 이 칸은 비어 있어요. 열어 보세요.',
    HintAction.feed => '$why 이 칸에는 $size 마멋(무게 $weight)이 있어요. 쌀과자 $weight개를 놓아 주세요.',
    HintAction.removeCookies => '$why 이 칸은 비어 있어요. 쌀과자를 회수하세요.',
    HintAction.fixCookies => '$why 이 칸은 $size 마멋(무게 $weight)이에요. 쌀과자를 $weight개로 바꿔 주세요.',
    HintAction.openStart => '반짝이는 시작 칸부터 열어 보세요.',
  };
}
