import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/app/app_constants.dart';
import 'package:hello_marmot/game/engine/engine.dart';
import 'package:hello_marmot/game/engine/stage_data.dart';
import 'package:hello_marmot/game/game_contract.dart';

void main() {
  group('스테이지 1~100 데이터', () {
    test('100판이 계획서 표와 같다', () {
      expect(storedStages.length, 100);
      expect(stageCount, 100);
      expect(AppConstants.stageCount, stageCount);
      for (final s in stageSpecs) {
        final p = stagePuzzle(s.stage);
        expect(p.cols, s.cols, reason: '스테이지 ${s.stage}');
        expect(p.rows, s.rows);
        expect(p.layout.hexSize, s.hexSize);
        final c = p.composition;
        expect([c.small, c.medium, c.large], [s.small, s.medium, s.large], reason: '스테이지 ${s.stage}');
        expect(p.parSeconds, s.parSeconds);
        expect(p.startZoneSafe, isTrue);
      }
    });

    for (var stage = 1; stage <= 100; stage++) {
      test('스테이지 $stage는 찍기 없이 풀린다', () {
        final r = solvePuzzle(stagePuzzle(stage));
        expect(r.solved, isTrue);
        // 시작 한 번에 모든 빈 칸이 열리지는 않는다.
        expect(r.steps, greaterThan(1));
      });
    }

    test('없는 스테이지는 RangeError', () {
      expect(() => stagePuzzle(0), throwsRangeError);
      expect(() => stagePuzzle(101), throwsRangeError);
    });
  });

  group('새 구성: 덩치 · 판 모양 · 규칙', () {
    test('1~30 작은 마멋만, 31~60 중간 한 마리, 61~90 중간 두 마리, 91~100 큰 마멋 한 마리까지', () {
      for (final s in stageSpecs) {
        final want = switch (s.stage) { <= 30 => (0, 0), <= 60 => (1, 0), <= 90 => (2, 0), _ => (2, 1) };
        expect((s.medium, s.large), want, reason: '스테이지 ${s.stage}');
      }
      expect({for (var i = 1; i <= stageCount; i++) if (newWeightAt(i) != null) i: newWeightAt(i)}, {31: 2, 91: 3});
      for (final t in tutorialDefs) {
        final c = t.toPuzzle().composition;
        expect([c.medium, c.large], [0, 0], reason: '튜토리얼 ${t.step}');
      }
    });

    test('네모 · 육각형 · 냇물을 처음부터 섞는다: 열 판마다 셋 다 있고 같은 종류가 세 판 넘게 이어지지 않는다', () {
      String kind(int n) => '${stageSpecs[n - 1].isHex} ${ruleKindsOf(n).join()}';
      for (var from = 1; from <= stageCount; from += 10) {
        final ten = [for (var n = from; n < from + 10; n++) n];
        expect(ten.where((n) => stageSpecs[n - 1].isHex).length, inInclusiveRange(2, 6), reason: '$from판부터');
        expect(ten.where((n) => rulesOf(n).stream > 0).length, greaterThanOrEqualTo(2), reason: '$from판부터');
      }
      for (var n = 4; n <= stageCount; n++) {
        expect({for (var m = n - 3; m <= n; m++) kind(m)}.length, greaterThan(1), reason: '스테이지 $n');
      }
      for (var n = 1; n <= stageCount; n++) {
        expect(stagePuzzle(n).layout.width, lessThanOrEqualTo(8), reason: '스테이지 $n: 가로가 길면 칸이 너무 작아진다');
      }
    });

    test('처음 만나는 육각형 판(4)은 19칸이고, 가운데에서 시작하고, 숫자 이어 보기로 풀린다', () {
      expect([for (var i = 1; i <= stageCount; i++) if (isFirstHexStage(i)) i], [4]);
      final p = stagePuzzle(4), l = p.layout;
      expect([for (var r = 0; r < l.rows; r++) l.rowLength(r)], [3, 4, 5, 4, 3]);
      expect(p.start, l.length ~/ 2);
    });

    test('새 규칙은 7 냇물 · 61 짝꿍 · 81 안개에서 하나씩 배우고, 판에 표대로 들어 있다', () {
      expect({for (var n = 1; n <= stageCount; n++) if (newRuleAt(n) != null) n: newRuleAt(n)}, {
        7: RuleKind.stream,
        61: RuleKind.pairs,
        81: RuleKind.fog,
      });
      for (var n = 1; n <= stageCount; n++) {
        final p = stagePuzzle(n), r = rulesOf(n);
        expect((p.layout.stream.length, p.pairs, p.fog.length), (r.stream, r.pairs, r.fog), reason: '스테이지 $n');
      }
    });
  });

  group('난이도', () {
    final results = [for (var n = 1; n <= stageCount; n++) solvePuzzle(stagePuzzle(n))];
    int steps(int n) => results[n - 1].steps;
    int tier(int n) => results[n - 1].hardestTier.index;
    int weight(int n) => stageSpecs[n - 1].composition.totalWeight;

    test('처음 만나는 것이 있는 판은 숫자 이어 보기까지만 쓰고, 소구역 전수 조사는 아예 쓰지 않는다', () {
      for (var n = 1; n <= stageCount; n++) {
        expect(tier(n), lessThanOrEqualTo(DeductionTier.contradiction.index), reason: '스테이지 $n');
      }
      for (final n in [1, 2, 3, 4, 5, 6, 7, 8, 31, 61, 81]) {
        expect(tier(n), lessThanOrEqualTo(DeductionTier.chain.index), reason: '스테이지 $n');
      }
      // 앞 묶음에서 가장 어려운 판보다 쉽게 시작한다(1~10판은 모두 배우는 판이라 11판은 뺀다).
      for (final n in [21, 31, 41, 51, 61, 71, 81, 91]) {
        expect(steps(n), lessThan([for (var m = n - 10; m < n; m++) steps(m)].reduce(max)), reason: '스테이지 $n');
      }
    });

    test('열 판 안에서 같은 종류의 판은 마멋 무게와 추리 단계가 줄지 않고, 기준 시간은 늘 는다', () {
      String kind(int n) => '${stageSpecs[n - 1].isHex} ${ruleKindsOf(n).join()}';
      for (var n = 2; n <= stageCount; n++) {
        final why = '스테이지 $n';
        expect(stageSpecs[n - 1].parSeconds, greaterThan(stageSpecs[n - 2].parSeconds), reason: why);
        final from = (n - 1) ~/ 10 * 10 + 1;
        final before = [for (var m = from; m < n; m++) if (kind(m) == kind(n)) m];
        if (before.isEmpty) continue;
        expect(weight(n), greaterThanOrEqualTo(weight(before.last)), reason: why);
        expect(steps(n), greaterThanOrEqualTo(steps(before.last)), reason: why);
      }
    });

    test('덩치가 같은 구간에서는 열 판 묶음의 평균 추리 단계가 뒤로 갈수록 는다', () {
      double avg(int from) => [for (var n = from; n < from + 10; n++) steps(n)].reduce((a, b) => a + b) / 10;
      for (final from in [11, 21, 41, 51, 71]) {
        expect(avg(from), greaterThan(avg(from - 10)), reason: '$from판부터');
      }
    });
  });

  group('튜토리얼 판', () {
    test('구성이 계획서 5장과 같고 모두 찍기 없이 풀린다', () {
      final want = {
        1: [5, 5, 2, 0, 0],
        2: [6, 6, 3, 0, 0],
        3: [6, 6, 4, 0, 0],
      };
      for (final t in tutorialDefs) {
        final p = t.toPuzzle();
        final c = p.composition;
        expect([p.cols, p.rows, c.small, c.medium, c.large], want[t.step], reason: '튜토리얼 ${t.step}');
        expect(p.startZoneSafe, isTrue);
        expect(solvePuzzle(p).solved, isTrue, reason: '튜토리얼 ${t.step}');
      }
    });

    test('튜토리얼 1: 시작 칸을 열면 마멋 칸만 남고, 쌀과자 1개씩 놓으면 클리어', () {
      final t = tutorialDef(1);
      final g = MarmotGame(t.toPuzzle());
      g.open(g.startCell);
      expect(g.allEmptyOpened, isTrue);
      final marmots = [
        for (var i = 0; i < g.cellCount; i++)
          if (g.stateOf(i) == CellState.closed) i,
      ];
      expect(marmots.length, 2);
      g.setCookies(marmots[0], 1);
      final e = g.setCookies(marmots[1], 1);
      expect(e.last, isA<GameCleared>());
    });

    test('튜토리얼 2: 작은 마멋만, 숫자 2가 있고 힌트대로 끝까지 풀린다', () {
      final g = MarmotGame(tutorialDef(2).toPuzzle());
      g.open(g.startCell);
      final twos = [
        for (var i = 0; i < g.cellCount; i++)
          if (g.numberAt(i) == 2) i,
      ];
      expect(twos, isNotEmpty);
      // 힌트만으로 끝까지.
      while (g.isPlaying) {
        final h = g.hint()!;
        if (h.action == HintAction.open) {
          g.open(h.cell);
        } else {
          g.setCookies(h.cell, h.weight);
        }
      }
      expect(g.isCleared, isTrue);
    });

    test('튜토리얼 3: 일부러 연 작은 마멋은 바로 도망가고 하트가 하나 준다', () {
      final t = tutorialDef(3);
      final g = MarmotGame(t.toPuzzle());
      g.open(g.startCell);
      final w = t.wakeCell!;
      expect(g.puzzle.weights[w], 1);
      expect(g.stateOf(w), CellState.closed);
      final e = g.open(w);
      expect(e.whereType<MarmotFled>().single.cell, w);
      expect(g.hearts, 2);
      expect(g.isPlaying, isTrue);
    });
  });

  group('GameLaunch 진입', () {
    test('튜토리얼·스테이지는 정해진 판', () {
      final t = boardSpecFor(const TutorialLaunch(2));
      expect(t.needsGeneration, isFalse);
      expect(t.cols, 6);
      final s = boardSpecFor(const StageLaunch(20));
      expect([s.cols, s.rows, s.parSeconds], [8, 8, 210]);
      expect(s.composition.count, 12);
      final g = createGame(const StageLaunch(1));
      expect(g.puzzle.cols, 6);
    });

    test('무한 모드는 첫 탭 칸에서 생성', () {
      for (final d in Difficulty.values) {
        final spec = boardSpecFor(EndlessLaunch(d));
        expect(spec.needsGeneration, isTrue);
        expect([spec.cols, spec.rows], [d.cols, d.rows]);
        expect(() => createGame(EndlessLaunch(d)), throwsArgumentError);
        final start = d.cols * 3 + 2; // (2,3)
        final g = createGame(EndlessLaunch(d), startCell: start, seed: 42);
        expect(g.startCell, start);
        expect(g.puzzle.startZoneSafe, isTrue);
        expect(g.puzzle.composition.count, d.small + d.medium + d.large);
        expect(isNoGuessSolvable(g.puzzle), isTrue);
        expect(g.open(start).first, isA<CellsOpened>());
      }
    });
  });
}
