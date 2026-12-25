import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/engine/engine.dart';

import 'daily_test.dart' show playHints;

void main() {
  group('냇물', () {
    // 세로 물길: 1열과 2열 사이, 위에서 두 칸.
    final l = BoardLayout(4, 4).withStream(const [(1, 2), (5, 6)]);

    test('물 건너편은 이웃이 아니고, 샘을 돌아가는 대각선은 이웃이다', () {
      expect(l.neighbors[5], isNot(contains(6)));
      expect(l.neighbors[5], isNot(contains(2)));
      expect(l.neighbors[5], contains(10)); // 샘 아래로 돌아갈 수 있다
      expect(l.neighbors[5], containsAll([0, 1, 4, 8, 9]));
      expect(l.neighbors[9], containsAll([6, 10])); // 물이 닿지 않는 줄
      for (var a = 0; a < l.length; a++) {
        for (final b in l.neighbors[a]) {
          expect(l.neighbors[b], contains(a), reason: '$a-$b');
        }
      }
    });

    test('숫자·이어 열기·코드 열기가 물을 건너지 않는다', () {
      final p = Puzzle.fromRows(
        ['0010', '0000', '0000', '0001'],
        startCol: 0,
        startRow: 0,
        stream: const [(1, 2), (5, 6)],
      );
      expect(p.sniff(1), 0);
      expect(p.sniff(5), 0);
      expect(p.sniff(6), 1);
      // 위 줄에서만 물로 막힌 판: 0이 물을 건너 열리지 않는다.
      final wall = Puzzle.fromRows(['0000', '0000', '1111'], startCol: 0, startRow: 0, stream: const [(1, 2), (5, 6)]);
      final g = MarmotGame(wall)..open(0);
      expect(g.stateOf(1), CellState.opened);
      expect(g.stateOf(2), CellState.closed);
    });

    test('육각형 판: 맞닿은 두 칸만 끊긴다', () {
      final h = BoardLayout.hex(5);
      final rnd = Random(3);
      for (var i = 0; i < 30; i++) {
        final stream = randomStream(h, 5, rnd);
        if (stream == null) continue;
        final w = h.withStream(stream);
        for (var a = 0; a < h.length; a++) {
          final lost = h.neighbors[a].toSet().difference(w.neighbors[a].toSet());
          final want = {
            for (final (x, y) in stream)
              if (x == a) y else if (y == a) x,
          };
          expect(lost, want);
        }
      }
    });

    test('스테이지의 물길은 가장자리에서 끊김 없이 이어지고 판을 둘로 나누지 않는다', () {
      for (var n = 1; n <= stageCount; n++) {
        final l = stagePuzzle(n).layout;
        if (l.stream.isEmpty) continue;
        final path = streamPath(l, l.stream);
        expect(path.length, l.stream.length + 1, reason: '$n');
        for (var i = 1; i < path.length; i++) {
          expect(path[i].distanceTo(path[i - 1]), closeTo(l.isHex ? 1 / sqrt(3) : 1, 0.01), reason: '$n');
        }
        final seen = {0}, stack = [0];
        while (stack.isNotEmpty) {
          stack.addAll(l.neighbors[stack.removeLast()].where(seen.add));
        }
        expect(seen.length, l.length, reason: '$n');
      }
    });
  });

  group('짝꿍', () {
    test('마멋마다 이웃한 마멋이 딱 하나여야 한다', () {
      Puzzle make(List<String> rows) => Puzzle.fromRows(rows, startCol: 0, startRow: 0, pairs: true);
      expect(make(['0000', '0000', '0011']).pairsHold, isTrue);
      expect(() => make(['0000', '0000', '0111']), throwsArgumentError);
      expect(() => make(['0000', '0000', '0101']), throwsArgumentError);
    });

    test('검사기는 짝꿍 규칙으로 더 많이 알아낸다', () {
      // 구석 마멋 하나를 알면 그 이웃 가운데 하나가 짝이다.
      for (var n = 61; n <= 100; n++) {
        if (!rulesOf(n).pairs) continue;
        final p = stagePuzzle(n);
        final plain = Puzzle(layout: p.layout, weights: p.weights, start: p.start);
        expect(solvePuzzle(p).solved, isTrue);
        expect(solvePuzzle(p).steps, lessThanOrEqualTo(solvePuzzle(plain).solved ? solvePuzzle(plain).steps + 3 : 99));
      }
    });
  });

  group('안개 숫자', () {
    MarmotGame game() =>
        MarmotGame(Puzzle.fromRows(['0000', '0000', '0000', '0020'], startCol: 0, startRow: 0, fog: const {9: 1}));

    test('두 값으로만 보이고 정확한 값·남은 무게는 새지 않는다', () {
      final g = game()..open(0);
      expect(g.stateOf(9), CellState.opened);
      expect(g.numberAt(9), isNull);
      expect(g.fogAt(9), 1);
      expect(g.numberTextAt(9), '1~2');
      expect(g.remainingAt(9), isNull);
      expect(g.fogAt(10), isNull);
      expect(g.numberTextAt(10), '2');
      final e = g.chord(9);
      expect(e.single, isA<ActionRejected>());
    });

    test('실제 값이 두 값 가운데 하나가 아니면 만들 수 없다', () {
      Puzzle make(int low) =>
          Puzzle.fromRows(['0000', '0000', '0000', '0020'], startCol: 0, startRow: 0, fog: {9: low});
      expect(make(2).fog, {9: 2});
      expect(() => make(3), throwsArgumentError);
      expect(() => make(0), throwsArgumentError);
    });

    test('스테이지의 안개 칸은 빈 칸이고 서로 붙어 있지 않으며, 낮은 값·높은 값이 섞여 있다', () {
      var low = 0, high = 0;
      for (var n = 81; n <= stageCount; n++) {
        final p = stagePuzzle(n);
        for (final e in p.fog.entries) {
          expect(p.weights[e.key], 0);
          expect(p.layout.neighbors[e.key].any(p.fog.containsKey), isFalse, reason: '$n');
          p.sniff(e.key) == e.value ? low++ : high++;
        }
      }
      // 한쪽으로 쏠리면 외워서 맞힐 수 있다.
      expect(min(low, high) / (low + high), greaterThan(0.3), reason: '낮은 값 $low, 높은 값 $high');
    });
  });

  test('모든 판이 힌트만으로 하트를 잃지 않고 풀린다', () {
    for (var n = 1; n <= stageCount; n++) {
      final g = MarmotGame(stagePuzzle(n));
      playHints(g, 2000);
      expect((g.status, g.hearts), (GameStatus.cleared, g.maxHearts), reason: '스테이지 $n');
    }
  });

  test('짝꿍 판에서는 짝꿍 규칙을 까닭으로 드는 힌트가 나온다', () {
    var found = 0;
    for (var n = 61; n <= 100; n++) {
      if (!rulesOf(n).pairs) continue;
      final g = MarmotGame(stagePuzzle(n));
      for (var i = 0; i < 300 && g.status == GameStatus.playing; i++) {
        final h = g.hint()!;
        if (h.message.contains('짝꿍')) found++;
        h.action == HintAction.open || h.action == HintAction.openStart
            ? g.open(h.cell)
            : g.setCookies(h.cell, h.weight);
      }
    }
    expect(found, greaterThan(3));
  });

  test('풀던 판 저장: 규칙까지 같은 판에만 이어진다', () {
    for (final n in [7, 61, 81, 90, 99]) {
      final g = MarmotGame(stagePuzzle(n));
      playHints(g, 6);
      final json = jsonDecode(jsonEncode(g.toSave())) as Map<String, dynamic>;
      final back = MarmotGame.fromSave(json, expected: stagePuzzle(n));
      expect(back, isNotNull, reason: '$n');
      for (var i = 0; i < g.cellCount; i++) {
        expect((back!.stateOf(i), back.numberTextAt(i)), (g.stateOf(i), g.numberTextAt(i)));
      }
      final p = stagePuzzle(n);
      final plain = Puzzle(
        layout: p.layout.isHex ? BoardLayout.hex(p.layout.hexSize) : BoardLayout(p.cols, p.rows),
        weights: p.weights,
        start: p.start,
      );
      expect(MarmotGame.fromSave(json, expected: plain), isNull, reason: '$n: 규칙이 다른 판');
    }
  });
}
