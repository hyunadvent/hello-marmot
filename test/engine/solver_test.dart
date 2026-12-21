import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/engine/board.dart';
import 'package:hello_marmot/game/engine/solver.dart';

/// 완전 추리 기준 검사기: 아직 모르는 칸에 0~3을 모두 넣어 보고,
/// 숫자와 전체 무게 합에 맞는 배치에서 값이 하나뿐인 칸만 확정으로 본다.
bool referenceSolvable(Puzzle p) {
  final layout = p.layout;
  final revealed = <int>{};
  void reveal(int c) {
    final stack = [c];
    while (stack.isNotEmpty) {
      final x = stack.removeLast();
      if (!revealed.add(x)) continue;
      if (p.sniff(x) == 0) stack.addAll(layout.neighbors[x].where((n) => !revealed.contains(n)));
    }
  }

  reveal(p.start);
  while (true) {
    final unknown = [for (var i = 0; i < layout.length; i++) if (!revealed.contains(i)) i];
    if (unknown.isEmpty) return true;
    final possible = {for (final u in unknown) u: <int>{}};
    final assign = List<int>.filled(layout.length, 0);
    final total = p.totalWeight;
    void rec(int k, int sum) {
      if (sum > total) return;
      if (k == unknown.length) {
        if (sum != total) return;
        for (final r in revealed) {
          var s = 0;
          for (final n in layout.neighbors[r]) {
            s += assign[n];
          }
          if (s != p.sniff(r)) return;
        }
        for (final u in unknown) {
          possible[u]!.add(assign[u]);
        }
        return;
      }
      for (var v = 0; v < 4; v++) {
        assign[unknown[k]] = v;
        rec(k + 1, sum + v);
      }
      assign[unknown[k]] = 0;
    }

    rec(0, 0);
    final safe = [for (final u in unknown) if (possible[u]!.length == 1 && possible[u]!.first == 0) u];
    if (safe.isEmpty) return unknown.every((u) => possible[u]!.length == 1);
    for (final s in safe) {
      reveal(s);
    }
  }
}

Puzzle randomPuzzle(Random rnd, int cols, int rows, int marmots, {int maxWeight = 3}) {
  final layout = BoardLayout(cols, rows);
  final start = layout.index(1, 1);
  final safe = layout.zoneAround(start);
  final cand = [for (var i = 0; i < layout.length; i++) if (!safe.contains(i)) i]..shuffle(rnd);
  final w = List<int>.filled(layout.length, 0);
  for (var i = 0; i < marmots && i < cand.length; i++) {
    w[cand[i]] = 1 + rnd.nextInt(maxWeight);
  }
  return Puzzle(layout: layout, weights: w, start: start);
}

void main() {
  group('검사기 정확성(완전 추리와 비교)', () {
    test('4×4 무작위 판 300개에서 완전 추리와 결과가 같다', () {
      final rnd = Random(7);
      var solvable = 0, unsolvable = 0;
      for (var i = 0; i < 300; i++) {
        final p = randomPuzzle(rnd, 4, 4, 1 + rnd.nextInt(4));
        final ref = referenceSolvable(p);
        final got = solvePuzzle(p).solved;
        expect(got, ref, reason: '판:\n$p');
        ref ? solvable++ : unsolvable++;
      }
      // 두 경우가 모두 충분히 나와야 시험이 의미 있다.
      expect(solvable, greaterThan(5));
      expect(unsolvable, greaterThan(5));
    });

    test('5×4 무작위 판 120개에서 완전 추리와 결과가 같다', () {
      final rnd = Random(11);
      for (var i = 0; i < 120; i++) {
        final p = randomPuzzle(rnd, 5, 4, 2 + rnd.nextInt(3));
        expect(solvePuzzle(p).solved, referenceSolvable(p), reason: '판:\n$p');
      }
    });

    test('작은 마멋만 있는 판도 완전 추리와 같다', () {
      final rnd = Random(3);
      for (var i = 0; i < 150; i++) {
        final p = randomPuzzle(rnd, 4, 4, 2 + rnd.nextInt(3), maxWeight: 1);
        expect(solvePuzzle(p).solved, referenceSolvable(p), reason: '판:\n$p');
      }
    });
  });

  group('검사기 안전성(큰 판)', () {
    test('확정한 값은 언제나 정답과 같다', () {
      final rnd = Random(5);
      for (var i = 0; i < 60; i++) {
        final p = randomPuzzle(rnd, 9, 9, 8 + rnd.nextInt(10));
        final r = solvePuzzle(p); // 마멋 칸을 안전하다고 하면 StateError를 던진다.
        for (var c = 0; c < p.layout.length; c++) {
          final v = r.deducer.valueOf(c);
          if (v >= 0) expect(v, p.weights[c], reason: '칸 $c\n$p');
        }
        if (r.solved) expect(r.known, p.layout.length);
      }
    });
  });

  group('손으로 만든 판', () {
    test('숫자 이어 보기로 덩치를 가른다', () {
      // 아래 줄 a,b,c: 위 숫자들이 a+b=2, a+b+c=2, b+c=2 → c=0, a=0, b=2(중간).
      final p = Puzzle.fromRows(['000', '000', '000', '020'], startCol: 1, startRow: 1);
      expect(solvePuzzle(p).solved, isTrue);
      expect(referenceSolvable(p), isTrue);
    });

    test('마멋 뒤에 가린 칸은 주머니 합만으로 위치를 모르면 못 푼다', () {
      // 넷째 줄 작은 마멋 셋은 확정되지만, 그 뒤 다섯째 줄 세 칸은 어떤 숫자에도 안 닿는다.
      // 주머니로 합 1만 알 수 있어 어느 칸인지 찍어야 한다.
      final p = Puzzle.fromRows(['000', '000', '000', '111', '010'], startCol: 1, startRow: 1);
      final r = solvePuzzle(p);
      expect(r.solved, isFalse);
      expect(referenceSolvable(p), isFalse);
      // 넷째 줄 마멋은 확정돼 있어야 한다.
      for (var c = 0; c < 3; c++) {
        expect(r.deducer.valueOf(p.layout.index(c, 3)), 1);
      }
    });

    test('가린 칸이 모두 비었으면 주머니로 풀린다', () {
      final p = Puzzle.fromRows(['000', '000', '000', '111', '000'], startCol: 1, startRow: 1);
      expect(solvePuzzle(p).solved, isTrue);
      expect(referenceSolvable(p), isTrue);
    });

    test('주머니(전체 무게 합)로만 풀리는 판을 푼다', () {
      // 외딴 칸: 4×5 판에서 오른쪽 아래 구석이 다른 숫자에 안 닿게 만든다.
      final rnd = Random(99);
      var foundPouchOnly = false;
      for (var i = 0; i < 400 && !foundPouchOnly; i++) {
        final p = randomPuzzle(rnd, 4, 4, 1 + rnd.nextInt(4));
        final ref = referenceSolvable(p);
        if (!ref) continue;
        // 주머니 없이 풀어 보기: 전체 무게를 엄청 크게 줘서 사실상 끈다.
        final noPouch = _solveWithoutPouch(p);
        if (!noPouch) {
          foundPouchOnly = true;
          expect(solvePuzzle(p).solved, isTrue, reason: '$p');
        }
      }
      expect(foundPouchOnly, isTrue, reason: '주머니가 필요한 판을 하나는 찾아야 한다');
    });

    test('시작 칸이 마멋이면 못 푼다', () {
      final p = Puzzle.fromRows(['000', '010', '000'], startCol: 1, startRow: 1);
      expect(solvePuzzle(p).solved, isFalse);
    });

    test('마멋 없는 판은 시작 한 번으로 풀린다', () {
      final p = Puzzle.fromRows(['0000', '0000', '0000'], startCol: 1, startRow: 1);
      final r = solvePuzzle(p);
      expect(r.solved, isTrue);
      expect(r.steps, 1);
    });
  });
}

/// 주머니 제약 없이 완전 추리로 풀리는지(기준 검사기 변형).
bool _solveWithoutPouch(Puzzle p) {
  final layout = p.layout;
  final revealed = <int>{};
  void reveal(int c) {
    final stack = [c];
    while (stack.isNotEmpty) {
      final x = stack.removeLast();
      if (!revealed.add(x)) continue;
      if (p.sniff(x) == 0) stack.addAll(layout.neighbors[x].where((n) => !revealed.contains(n)));
    }
  }

  reveal(p.start);
  while (true) {
    final unknown = [for (var i = 0; i < layout.length; i++) if (!revealed.contains(i)) i];
    if (unknown.isEmpty) return true;
    final possible = {for (final u in unknown) u: <int>{}};
    final assign = List<int>.filled(layout.length, 0);
    void rec(int k) {
      if (k == unknown.length) {
        for (final r in revealed) {
          var s = 0;
          for (final n in layout.neighbors[r]) {
            s += assign[n];
          }
          if (s != p.sniff(r)) return;
        }
        for (final u in unknown) {
          possible[u]!.add(assign[u]);
        }
        return;
      }
      for (var v = 0; v < 4; v++) {
        assign[unknown[k]] = v;
        rec(k + 1);
      }
      assign[unknown[k]] = 0;
    }

    rec(0);
    final safe = [for (final u in unknown) if (possible[u]!.length == 1 && possible[u]!.first == 0) u];
    if (safe.isEmpty) return unknown.every((u) => possible[u]!.length == 1);
    for (final s in safe) {
      reveal(s);
    }
  }
}
