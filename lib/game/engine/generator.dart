/// 찍기 없이 풀리는 판 생성기. 순수 Dart.
///
/// 무작위로 마멋을 놓고 풀이 검사기를 돌린다. 막히면 막힌 경계의 마멋을 내부로 옮기거나
/// 덩치를 다른 마멋과 바꿔 다시 검사한다(덩치 비율은 그대로). 일정 횟수 안에 안 되면 새로 놓는다.
library;

import 'dart:math';

import 'board.dart';
import 'solver.dart';

/// 판 생성 요청. isolate(`compute`)로 넘길 수 있게 단순한 값만 담는다.
class GenerateRequest {
  const GenerateRequest({
    required this.cols,
    required this.rows,
    required this.small,
    required this.medium,
    required this.large,
    required this.startCol,
    required this.startRow,
    this.seed = 0,
    this.parSeconds = 0,
    this.name = '',
    this.maxRestarts = 400,
    this.maxRepairs = 120,
    this.hexSize = 0,
  });

  final int cols;
  final int rows;
  final int small;
  final int medium;
  final int large;
  final int startCol;
  final int startRow;
  final int seed;
  final int parSeconds;
  final String name;

  /// 처음부터 다시 놓는 최대 횟수.
  final int maxRestarts;

  /// 한 번 놓은 판을 고쳐 보는 최대 횟수.
  final int maxRepairs;

  /// 0보다 크면 이 크기(가장 긴 줄의 칸 수)의 육각형 판([cols]·[rows]는 쓰지 않음).
  final int hexSize;
}

/// 생성 결과와 통계.
class GenerateResult {
  GenerateResult(this.puzzle, this.restarts, this.repairs, this.report);
  final Puzzle puzzle;
  final int restarts;
  final int repairs;
  final SolveReport report;
}

/// 조건에 맞고 검사기를 통과하는 판을 만든다. 끝내 못 만들면 [StateError].
GenerateResult generatePuzzle(GenerateRequest req) {
  final layout = req.hexSize > 0 ? BoardLayout.hex(req.hexSize) : BoardLayout(req.cols, req.rows);
  final start = layout.index(req.startCol, req.startRow);
  final safe = layout.zoneAround(start);
  final rnd = Random(req.seed);
  final candidates = [for (var i = 0; i < layout.length; i++) if (!safe.contains(i)) i];
  final count = req.small + req.medium + req.large;
  if (count > candidates.length) throw ArgumentError('마멋이 놓일 칸이 모자랍니다');

  var totalRepairs = 0;
  for (var restart = 0; restart < req.maxRestarts; restart++) {
    final weights = List<int>.filled(layout.length, 0);
    candidates.shuffle(rnd);
    var k = 0;
    for (var i = 0; i < req.small; i++) {
      weights[candidates[k++]] = 1;
    }
    for (var i = 0; i < req.medium; i++) {
      weights[candidates[k++]] = 2;
    }
    for (var i = 0; i < req.large; i++) {
      weights[candidates[k++]] = 3;
    }

    for (var repair = 0; repair <= req.maxRepairs; repair++) {
      final puzzle = Puzzle(
        layout: layout,
        weights: weights,
        start: start,
        parSeconds: req.parSeconds,
        name: req.name,
      );
      final report = solvePuzzle(puzzle);
      if (report.solved) return GenerateResult(puzzle, restart, totalRepairs, report);
      if (repair == req.maxRepairs) break;
      totalRepairs++;
      if (!_repair(weights, layout, safe, report, rnd)) break;
    }
  }
  throw StateError('판 생성 실패: ${req.cols}×${req.rows} ${req.small}:${req.medium}:${req.large}');
}

/// 막힌 판을 조금 바꾼다. 바꿀 수 없으면 false.
bool _repair(List<int> weights, BoardLayout layout, Set<int> safe, SolveReport report, Random rnd) {
  final d = report.deducer;
  final undetermined = [for (var i = 0; i < layout.length; i++) if (!d.isKnown(i)) i];
  if (undetermined.isEmpty) return false;
  final front = d.frontier().toSet();
  final interior = [for (final c in undetermined) if (!front.contains(c)) c];
  final frontMarmots = [for (final c in front) if (weights[c] > 0) c];

  // 옮길 곳: 내부의 빈 칸(없으면 열리지 않은 빈 칸 아무 곳).
  List<int> targets = [for (final c in interior) if (weights[c] == 0 && !safe.contains(c)) c];
  if (targets.isEmpty) {
    targets = [
      for (var i = 0; i < layout.length; i++)
        if (weights[i] == 0 && !safe.contains(i) && !report.revealed.contains(i) && !front.contains(i)) i,
    ];
  }

  int pick(List<int> l) => l[rnd.nextInt(l.length)];

  if (frontMarmots.isNotEmpty) {
    final m = pick(frontMarmots);
    final others = [for (var i = 0; i < layout.length; i++) if (weights[i] > 0 && weights[i] != weights[m]) i];
    final doSwap = others.isNotEmpty && (targets.isEmpty || rnd.nextDouble() < 0.4);
    if (doSwap) {
      final o = pick(others);
      final t = weights[m];
      weights[m] = weights[o];
      weights[o] = t;
      return true;
    }
    if (targets.isEmpty) return false;
    final t = pick(targets);
    weights[t] = weights[m];
    weights[m] = 0;
    return true;
  }

  // 경계의 미정 칸이 모두 빈 칸이면, 그 옆 미정 마멋을 내부로 옮긴다.
  final near = <int>{};
  for (final f in front) {
    for (final n in layout.neighbors[f]) {
      if (weights[n] > 0 && !d.isKnown(n)) near.add(n);
    }
  }
  if (near.isEmpty || targets.isEmpty) return false;
  final m = pick(near.toList());
  final t = pick(targets);
  weights[t] = weights[m];
  weights[m] = 0;
  return true;
}

/// isolate에서 부르는 무한 모드 판 생성 함수(Flutter `compute(generateEndlessPuzzle, req)`).
/// 웹에서는 `compute`가 같은 스레드에서 돌린다.
Puzzle generateEndlessPuzzle(GenerateRequest req) => generatePuzzle(req).puzzle;
