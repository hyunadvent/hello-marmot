import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/app/app_constants.dart';
import 'package:hello_marmot/game/engine/engine.dart';
import 'package:hello_marmot/game/engine/stage_data.dart';
import 'package:hello_marmot/game/game_contract.dart';

void main() {
  group('스테이지 1~20 데이터', () {
    test('20판이 계획서 표와 같다', () {
      expect(storedStages.length, 20);
      expect(stageCount, 20);
      expect(AppConstants.stageCount, stageCount);
      for (final s in stageSpecs) {
        final p = stagePuzzle(s.stage);
        expect(p.cols, s.cols, reason: '스테이지 ${s.stage}');
        expect(p.rows, s.rows);
        final c = p.composition;
        expect([c.small, c.medium, c.large], [s.small, s.medium, s.large], reason: '스테이지 ${s.stage}');
        expect(p.parSeconds, s.parSeconds);
        expect(p.startZoneSafe, isTrue);
      }
    });

    for (var stage = 1; stage <= 20; stage++) {
      test('스테이지 $stage는 찍기 없이 풀린다', () {
        final r = solvePuzzle(stagePuzzle(stage));
        expect(r.solved, isTrue);
        // 시작 한 번에 모든 빈 칸이 열리지는 않는다.
        expect(r.steps, greaterThan(1));
      });
    }

    test('없는 스테이지는 RangeError', () {
      expect(() => stagePuzzle(0), throwsRangeError);
      expect(() => stagePuzzle(21), throwsRangeError);
    });

    test('난이도가 천천히 오른다: 판·마멋·총무게가 줄지 않고, 한 판에 조금씩만 는다', () {
      for (var i = 1; i < stageSpecs.length; i++) {
        final a = stageSpecs[i - 1], b = stageSpecs[i];
        final wa = a.small + a.medium * 2 + a.large * 3, wb = b.small + b.medium * 2 + b.large * 3;
        final why = '스테이지 ${a.stage} → ${b.stage}';
        expect(b.cols * b.rows, greaterThanOrEqualTo(a.cols * a.rows), reason: why);
        expect(wb, greaterThanOrEqualTo(wa), reason: why);
        expect(wb - wa, lessThanOrEqualTo(5), reason: why);
        expect(b.marmots - a.marmots, inInclusiveRange(0, 3), reason: why);
        expect(b.parSeconds, greaterThan(a.parSeconds), reason: why);
      }
    });
  });

  group('덩치 등장 시점', () {
    test('1~3단계는 작은 마멋만, 4단계에 중간, 9단계에 큰 마멋이 처음 나온다', () {
      for (final s in stageSpecs) {
        if (s.stage <= 3) expect([s.medium, s.large], [0, 0], reason: '스테이지 ${s.stage}');
        if (s.stage < 9) expect(s.large, 0, reason: '스테이지 ${s.stage}');
        if (s.stage >= 4) expect(s.medium, greaterThan(0), reason: '스테이지 ${s.stage}');
        if (s.stage >= 9) expect(s.large, greaterThan(0), reason: '스테이지 ${s.stage}');
      }
      expect([for (var i = 1; i <= stageCount; i++) newWeightAt(i)], [null, null, null, 2, null, null, null, null, 3, for (var i = 10; i <= 20; i++) null]);
      for (final t in tutorialDefs) {
        final c = t.toPuzzle().composition;
        expect([c.medium, c.large], [0, 0], reason: '튜토리얼 ${t.step}');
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
      expect([s.cols, s.rows, s.parSeconds], [12, 16, 520]);
      expect(s.composition.count, 26);
      final g = createGame(const StageLaunch(1));
      expect(g.puzzle.cols, 7);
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
