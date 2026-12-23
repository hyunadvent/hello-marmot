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

    test('1~20판은 차근차근 어려워진다: 판 크기·총무게·추리 단계가 줄지 않는다', () {
      var prevSteps = 0;
      for (var i = 0; i < 20; i++) {
        final b = stageSpecs[i];
        final steps = solvePuzzle(stagePuzzle(b.stage)).steps;
        if (i > 0) {
          final a = stageSpecs[i - 1];
          final wa = a.small + a.medium * 2, wb = b.small + b.medium * 2;
          final why = '스테이지 ${a.stage} → ${b.stage}';
          expect(b.cols * b.rows, greaterThanOrEqualTo(a.cols * a.rows), reason: why);
          expect(wb - wa, inInclusiveRange(0, 1), reason: why);
          expect(b.parSeconds, greaterThan(a.parSeconds), reason: why);
          // 판 크기나 덩치가 처음 바뀌는 판에서는 한숨 돌리게 단계 수가 조금 줄 수 있다.
          final fresh = a.cols != b.cols || a.medium != b.medium;
          if (!fresh) expect(steps, greaterThanOrEqualTo(prevSteps), reason: why);
        }
        prevSteps = steps;
      }
    });
  });

  group('덩치 등장 시점', () {
    test('1~10단계는 작은 마멋만, 11~20단계는 8×8에 중간 마멋이 딱 한 마리, 큰 마멋은 90~100단계에만', () {
      for (final s in stageSpecs) {
        final why = '스테이지 ${s.stage}';
        expect(s.large, s.stage < 90 ? 0 : greaterThan(0), reason: why);
        if (s.stage > 20) continue;
        expect(s.medium, s.stage <= 10 ? 0 : 1, reason: why);
        final size = s.stage <= 4 ? 6 : s.stage <= 7 ? 7 : 8;
        expect([s.cols, s.rows], [size, size], reason: why);
      }
      expect([for (var i = 1; i <= stageCount; i++) newWeightAt(i)], [for (var i = 1; i <= stageCount; i++) i == 11 ? 2 : i == 90 ? 3 : null]);
      for (final t in tutorialDefs) {
        final c = t.toPuzzle().composition;
        expect([c.medium, c.large], [0, 0], reason: '튜토리얼 ${t.step}');
      }
    });
  });

  group('육각형 판(스테이지 21~40)', () {
    test('19칸이 3·4·5·4·3으로 놓이고, 가운데가 시작 칸이고, 작은 마멋만 나온다', () {
      final p = stagePuzzle(21), l = p.layout;
      expect(l.isHex, isTrue);
      expect([for (var r = 0; r < l.rows; r++) l.rowLength(r)], [3, 4, 5, 4, 3]);
      expect(p.start, l.length ~/ 2);
      expect([p.composition.medium, p.composition.large], [0, 0]);
      expect(solvePuzzle(p).hardestTier.index, lessThanOrEqualTo(DeductionTier.chain.index));
      expect(isFirstHexStage(21), isTrue);
      expect([for (var i = 1; i <= stageCount; i++) if (isFirstHexStage(i)) i], [21]);
    });

    test('21~25는 크기 5, 26~40은 크기 6이고 중간 마멋은 31부터 한 마리, 36부터 두 마리', () {
      for (final s in stageSpecs.skip(20).take(20)) {
        final why = '스테이지 ${s.stage}', l = stagePuzzle(s.stage).layout;
        expect([l.hexSize, l.length], s.stage <= 25 ? [5, 19] : [6, 27], reason: why);
        expect(s.medium, s.stage <= 30 ? 0 : s.stage <= 35 ? 1 : 2, reason: why);
        expect(s.large, 0, reason: why);
      }
    });

    test('다섯 판씩 차근차근 어려워진다: 마멋 수·추리 단계·기준 시간이 줄지 않는다', () {
      for (var n = 22; n <= 40; n++) {
        final a = stageSpecs[n - 2], b = stageSpecs[n - 1], why = '스테이지 ${n - 1} → $n';
        expect(b.parSeconds, greaterThan(a.parSeconds), reason: why);
        if (n % 5 == 1) continue; // 새 조건이 시작되는 판은 조금 쉽게 시작한다.
        final ra = solvePuzzle(stagePuzzle(n - 1)), rb = solvePuzzle(stagePuzzle(n));
        expect(b.marmots, greaterThanOrEqualTo(a.marmots), reason: why);
        expect(rb.hardestTier.index, greaterThanOrEqualTo(ra.hardestTier.index), reason: why);
        if (rb.hardestTier == ra.hardestTier) expect(rb.steps, greaterThanOrEqualTo(ra.steps), reason: why);
      }
    });
  });

  group('스테이지 41~100', () {
    // 네모·육각형 묶음의 첫 판.
    const starts = [41, 46, 51, 56, 61, 66, 71, 76, 81, 86, 90, 95];

    test('네모 판과 육각형 판을 묶음마다 번갈아 하고, 가로는 8칸까지만 쓴다', () {
      for (var g = 0; g < starts.length; g++) {
        final end = g + 1 < starts.length ? starts[g + 1] : stageCount + 1;
        for (var n = starts[g]; n < end; n++) {
          final s = stageSpecs[n - 1], l = stagePuzzle(n).layout;
          expect(s.isHex, g.isOdd, reason: '스테이지 $n');
          expect(l.width, lessThanOrEqualTo(8), reason: '스테이지 $n: 가로가 길면 칸이 너무 작아진다');
        }
      }
      expect(stagePuzzle(94).layout.length, 88);
      expect(stagePuzzle(100).layout.length, 48);
    });

    test('새 규칙은 41 냇물 · 61 짝꿍 · 81 안개에서 하나씩 배우고, 판에 표대로 들어 있다', () {
      expect({for (var n = 1; n <= stageCount; n++) if (newRuleAt(n) != null) n: newRuleAt(n)}, {
        41: RuleKind.stream,
        61: RuleKind.pairs,
        81: RuleKind.fog,
      });
      for (var n = 1; n <= stageCount; n++) {
        final p = stagePuzzle(n), r = rulesOf(n);
        expect((p.layout.stream.length, p.pairs, p.fog.length), (r.stream, r.pairs, r.fog), reason: '스테이지 $n');
      }
    });

    test('같은 규칙끼리는 묶음 안에서 차근차근 어려워지고, 소구역 전수 조사는 쓰지 않는다', () {
      final results = {for (var n = 41; n <= stageCount; n++) n: solvePuzzle(stagePuzzle(n))};
      String kinds(int n) => ruleKindsOf(n).join();
      for (var n = 41; n <= stageCount; n++) {
        final a = stageSpecs[n - 2], b = stageSpecs[n - 1], why = '스테이지 $n';
        final r = results[n]!;
        expect(r.solved, isTrue, reason: why);
        expect(b.parSeconds, greaterThan(a.parSeconds), reason: why);
        expect(r.hardestTier.index, lessThanOrEqualTo(DeductionTier.contradiction.index), reason: why);
        // 묶음 안에서 바로 앞에 나온 같은 규칙의 판과 견준다.
        final from = starts.lastWhere((s) => s <= n);
        final before = [for (var m = from; m < n; m++) if (kinds(m) == kinds(n)) m];
        if (before.isEmpty || n == 60) continue; // 60판은 마멋이 가장 많은 대신 단계가 적다
        int weight(StageSpec s) => s.small + s.medium * 2 + s.large * 3;
        expect(weight(b), greaterThanOrEqualTo(weight(stageSpecs[before.last - 1])), reason: why);
        expect(r.steps, greaterThanOrEqualTo(results[before.last]!.steps), reason: why);
      }
      // 새 규칙을 배우는 판은 바로 앞 판보다 쉽다.
      for (final n in [41, 61, 81]) {
        expect(results[n]!.steps, lessThan(solvePuzzle(stagePuzzle(n - 1)).steps), reason: '스테이지 $n');
      }
    });

    test('큰 마멋은 90~97에 한 마리, 98~100에 두 마리', () {
      expect(
        [for (final s in stageSpecs.skip(89)) stagePuzzle(s.stage).composition.large],
        [1, 1, 1, 1, 1, 1, 1, 1, 2, 2, 2],
      );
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
      expect(s.composition.count, 13);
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
