/// 냇물: 칸과 칸 사이를 흐르는 물길. 순수 Dart.
///
/// 물길은 판 가장자리에서 들어와 판 안의 샘에서 끝난다(판을 둘로 나누지 않아 돌아가는 길이 늘 있다).
/// 물을 사이에 둔 두 칸은 이웃이 아니다: 숫자에 더해지지 않고, 0에서 이어 열리지도 않는다.
library;

import 'dart:math';

import 'board.dart';

/// 물길이 지나는 두 칸(맞닿은 면). 가장자리 쪽부터 샘 쪽으로 차례대로 담는다.
typedef StreamEdge = (int, int);

/// 두 칸이 맞닿은 면의 양 끝(칸 너비 1 단위).
(Point<double>, Point<double>) edgeEnds(BoardLayout l, int a, int b) {
  Point<double> center(int c) => Point(l.leftOf(c) + 0.5, l.topOf(c) + l.cellHeight / 2);
  final p = center(a), q = center(b);
  final m = Point((p.x + q.x) / 2, (p.y + q.y) / 2);
  final d = p.distanceTo(q);
  final half = l.isHex ? 0.5 / sqrt(3) : 0.5;
  final nx = -(q.y - p.y) / d * half, ny = (q.x - p.x) / d * half;
  return (Point(m.x + nx, m.y + ny), Point(m.x - nx, m.y - ny));
}

(int, int) _key(Point<double> p) => ((p.x * 1000).round(), (p.y * 1000).round());

/// 물길을 이은 점들(가장자리 → 샘). 화면이 그릴 때 쓴다.
List<Point<double>> streamPath(BoardLayout l, List<StreamEdge> stream) {
  if (stream.isEmpty) return const [];
  final ends = [for (final (a, b) in stream) edgeEnds(l, a, b)];
  if (ends.length == 1) return [ends[0].$1, ends[0].$2];
  final next = {_key(ends[1].$1), _key(ends[1].$2)};
  final out = next.contains(_key(ends[0].$1)) ? [ends[0].$2, ends[0].$1] : [ends[0].$1, ends[0].$2];
  for (final (p, q) in ends.skip(1)) {
    out.add(_key(p) == _key(out.last) ? q : p);
  }
  return out;
}

/// 길이 [length]의 물길을 무작위로 낸다. 가장자리에서 시작해 되도록 곧게, 가끔 굽으며 안쪽에서 끝난다.
/// [length]만큼 못 가면 null.
List<StreamEdge>? randomStream(BoardLayout l, int length, Random rnd) {
  // 꼭짓점 그래프: 꼭짓점 → (이어진 꼭짓점, 그 사이 면).
  final graph = <(int, int), List<((int, int), StreamEdge)>>{};
  final base = l.isHex ? BoardLayout.hex(l.hexSize) : BoardLayout(l.cols, l.rows);
  for (var a = 0; a < base.length; a++) {
    for (final b in base.neighbors[a]) {
      if (b < a || base.distance(a, b) > 1.01) continue;
      final (p, q) = edgeEnds(base, a, b);
      (graph[_key(p)] ??= []).add((_key(q), (a, b)));
      (graph[_key(q)] ??= []).add((_key(p), (a, b)));
    }
  }
  final mouths = [
    for (final e in graph.entries)
      if (e.value.length == 1) e.key,
  ];
  var at = mouths[rnd.nextInt(mouths.length)];
  final seen = {at};
  final out = <StreamEdge>[];
  final trail = [at];
  while (out.length < length) {
    final options = [
      for (final (to, edge) in graph[at]!)
        if (!seen.contains(to) && graph[to]!.length > 1) (to, edge),
    ];
    if (options.isEmpty) return null;
    // 두 걸음 앞 자리에서 멀어지는 쪽이 곧은 길이다.
    double straight((int, int) to) {
      if (trail.length < 2) return 0;
      final back = trail[trail.length - (l.isHex && trail.length > 2 ? 3 : 2)];
      final dx = (to.$1 - back.$1).toDouble(), dy = (to.$2 - back.$2).toDouble();
      return sqrt(dx * dx + dy * dy);
    }

    options.sort((a, b) => straight(b.$1).compareTo(straight(a.$1)));
    final (to, edge) = rnd.nextDouble() < 0.6 ? options.first : options[rnd.nextInt(options.length)];
    out.add(edge);
    seen.add(to);
    trail.add(to);
    at = to;
  }
  return out;
}
