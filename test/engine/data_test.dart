import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/engine/engine.dart';
import 'package:hello_marmot/game/engine/stage_data.dart';
import 'package:hello_marmot/game/game_contract.dart';

void main() {
  group('스테이지 1~12 데이터', () {
    test('12판이 계획서 표와 같다', () {
      expect(storedStages.length, 12);
      expect(stageCount, 12);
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

    for (var stage = 1; stage <= 12; stage++) {
      test('스테이지 $stage는 찍기 없이 풀린다', () {
        final r = solvePuzzle(stagePuzzle(stage));
        expect(r.solved, isTrue);
        // 시작 한 번에 모든 빈 칸이 열리지는 않는다.
        expect(r.steps, greaterThan(1));
      });
    }

    test('없는 스테이지는 RangeError', () {
      expect(() => stagePuzzle(0), throwsRangeError);
      expect(() => stagePuzzle(13), throwsRangeError);
    });
  });

  group('튜토리얼 판', () {
    test('구성이 계획서 5장과 같고 모두 찍기 없이 풀린다', () {
      final want = {
        1: [5, 5, 2, 0, 0],
        2: [6, 6, 2, 1, 0],
        3: [6, 6, 2, 2, 0],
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
      final marmots = [for (var i = 0; i < g.cellCount; i++) if (g.stateOf(i) == CellState.closed) i];
      expect(marmots.length, 2);
      g.setCookies(marmots[0], 1);
      final e = g.setCookies(marmots[1], 1);
      expect(e.last, isA<GameCleared>());
    });

    test('튜토리얼 2: 숫자 2가 작은 둘인 곳과 중간 하나인 곳이 있다', () {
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

    test('튜토리얼 3: 일부러 연 중간 마멋을 3턴 안에 이웃 둘을 먹여 진정시킨다', () {
      final t = tutorialDef(3);
      final g = MarmotGame(t.toPuzzle());
      g.open(g.startCell);
      final w = t.wakeCell!;
      expect(g.puzzle.weights[w], 2);
      expect(g.stateOf(w), CellState.closed);
      final e = g.open(w);
      expect(e.whereType<MarmotWoke>().single.turnsLeft, 3);
      // 이웃 숨은 마멋들.
      final hidden = [
        for (final n in g.layout.neighbors[w])
          if (g.puzzle.weights[n] > 0) n,
      ];
      expect(hidden.length, 2);
      for (final n in hidden) {
        g.setCookies(n, g.puzzle.weights[n]);
      }
      final last = g.pass();
      expect(last.whereType<MarmotCalmed>().single.cell, w);
      expect(g.hearts, 3);

      // 실패 연습: 다시 만들어 아무것도 안 먹이면 도망.
      final g2 = MarmotGame(t.toPuzzle())..open(t.toPuzzle().start);
      g2.open(w);
      g2.pass();
      g2.pass();
      final fail = g2.pass();
      expect(fail.whereType<MarmotFled>(), hasLength(1));
      expect(fail.whereType<MarmotWoke>().map((x) => x.cause), everyElement(WakeCause.chain));
      expect(g2.hearts, 2);
    });
  });

  group('GameLaunch 진입', () {
    test('튜토리얼·스테이지는 정해진 판', () {
      final t = boardSpecFor(const TutorialLaunch(2));
      expect(t.needsGeneration, isFalse);
      expect(t.cols, 6);
      final s = boardSpecFor(const StageLaunch(12));
      expect([s.cols, s.rows, s.parSeconds], [12, 16, 500]);
      expect(s.composition.count, 32);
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
