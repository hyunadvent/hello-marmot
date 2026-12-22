import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/engine/engine.dart';
import 'package:hello_marmot/game/game_contract.dart';

/// 판 문자열로 게임을 만든다. 타이머 흐름(연쇄·여러 타이머)을 넉넉히 보려고
/// 여기서는 기본값과 달리 3턴 타이머, 마멋이 나와 먹는 규칙 끔. 실제 기본값은 "기본 규칙" 묶음에서 따로 본다.
MarmotGame gameOf(List<String> rows, {int sc = 1, int sr = 1, int par = 100, int timer = 3, bool fed = false, bool instant = false}) =>
    MarmotGame(Puzzle.fromRows(rows, startCol: sc, startRow: sr, parSeconds: par), timerTurns: timer, revealFed: fed, instantJudge: instant);

int ix(MarmotGame g, int c, int r) => g.layout.index(c, r);

T only<T>(List<GameEvent> ev) => ev.whereType<T>().single;

void main() {
  // 5×5, 오른쪽 아래에 마멋 몇 마리.
  //   col 0 1 2 3 4
  // r0    0 0 0 0 0
  // r1    0 0 0 0 0
  // r2    0 0 0 0 0
  // r3    0 0 0 2 1
  // r4    0 0 0 1 0
  const board = ['00000', '00000', '00000', '00021', '00010'];

  group('열기', () {
    test('첫 동작은 시작 칸 열기만 된다', () {
      final g = gameOf(board);
      expect(only<ActionRejected>(g.open(ix(g, 0, 0))).reason, RejectReason.mustOpenStart);
      expect(only<ActionRejected>(g.setCookies(ix(g, 3, 3), 2)).reason, RejectReason.mustOpenStart);
      expect(g.turns, 0);
      final ev = g.open(g.startCell);
      expect(ev.first, isA<CellsOpened>());
      expect(g.started, isTrue);
      expect(g.turns, 1);
    });

    test('0 칸은 주변을 연쇄로 연다', () {
      final g = gameOf(board);
      final ev = g.open(g.startCell);
      final opened = only<CellsOpened>(ev).cells;
      expect(opened.first, g.startCell);
      // 마멋 칸과 (4,4)는 닫혀 있다. (4,4)는 숫자 3이지만 주변 0이 없어 안 열린다.
      expect(g.stateOf(ix(g, 3, 3)), CellState.closed);
      expect(g.stateOf(ix(g, 4, 4)), CellState.closed);
      expect(g.stateOf(ix(g, 0, 0)), CellState.opened);
      expect(g.numberAt(ix(g, 2, 2)), 2);
      expect(g.numberAt(ix(g, 2, 3)), 3);
      expect(g.numberAt(ix(g, 4, 2)), 3);
      expect(g.numberAt(ix(g, 3, 3)), isNull);
      expect(opened.length, 25 - 4);
    });

    test('열린 칸·쌀과자 칸은 열 수 없다', () {
      final g = gameOf(board)..open(4 * 0 + 6);
      expect(only<ActionRejected>(g.open(0)).reason, RejectReason.notClosed);
      g.setCookies(ix(g, 4, 4), 1);
      expect(only<ActionRejected>(g.open(ix(g, 4, 4))).reason, RejectReason.hasCookies);
    });
  });

  group('쌀과자', () {
    test('놓기·바꾸기·회수와 주머니', () {
      final g = gameOf(board)..open(6);
      expect(g.totalWeight, 4);
      expect(g.pouch, 4);
      final ev = g.setCookies(ix(g, 3, 3), 2);
      expect(only<CookiesChanged>(ev).to, 2);
      expect(g.pouch, 2);
      expect(only<ActionRejected>(g.setCookies(ix(g, 3, 3), 2)).reason, RejectReason.sameCookies);
      expect(only<ActionRejected>(g.setCookies(ix(g, 3, 3), 4)).reason, RejectReason.badCookieCount);
      g.setCookies(ix(g, 3, 3), 0);
      expect(g.pouch, 4);
      expect(g.turns, 3);
    });

    test('탭 순환 0→1→2→3→회수', () {
      final g = gameOf(board)..open(6);
      final c = ix(g, 4, 4);
      for (final want in [1, 2, 3, 0]) {
        g.cycleCookies(c);
        expect(g.cookiesAt(c), want);
      }
    });

    test('남은 무게 옅게 보기', () {
      final g = gameOf(board)..open(6);
      final n = ix(g, 2, 2); // 숫자 2, 주변 마멋 (3,3)=2
      expect(g.remainingAt(n), 2);
      g.setCookies(ix(g, 3, 3), 1);
      expect(g.remainingAt(n), 1);
      g.setCookies(ix(g, 3, 3), 3);
      expect(g.remainingAt(n), -1);
    });

    test('열린 칸에는 못 놓는다', () {
      final g = gameOf(board)..open(6);
      expect(only<ActionRejected>(g.setCookies(0, 1)).reason, RejectReason.notClosed);
    });
  });

  group('코드 열기', () {
    test('합이 다르면 거절, 열 칸이 없으면 거절', () {
      // 마멋 (2,3)=1, (4,4)=1. 시작 열기로 빈 칸은 다 열린다.
      final g = gameOf(['00000', '00000', '00000', '00100', '00001'], sc: 1, sr: 1);
      g.open(6);
      expect(g.stateOf(ix(g, 2, 3)), CellState.closed);
      expect(only<ActionRejected>(g.chord(ix(g, 1, 2))).reason, RejectReason.chordMismatch);
      expect(only<ActionRejected>(g.chord(ix(g, 2, 3))).reason, RejectReason.notNumber);
      g.setCookies(ix(g, 2, 3), 1);
      expect(only<ActionRejected>(g.chord(ix(g, 1, 2))).reason, RejectReason.nothingToOpen);
    });

    test('쌀과자 합이 숫자와 같으면 닫힌 이웃을 한 번에(1턴) 연다', () {
      // 마멋 (3,3)=1, (4,3)=1. (3,4)·(4,4)는 빈 칸이지만 0 칸과 닿지 않아 닫혀 있다.
      final g = gameOf(['00000', '00000', '00000', '00011', '00000'], sc: 1, sr: 1);
      g.open(6);
      expect(g.stateOf(ix(g, 3, 4)), CellState.closed);
      final n = ix(g, 2, 4); // 숫자 1, 닫힌 이웃 (3,3),(3,4)
      expect(g.numberAt(n), 1);
      g.setCookies(ix(g, 3, 3), 1);
      final turns = g.turns;
      final ev = g.chord(n);
      expect(only<CellsOpened>(ev).cells, [ix(g, 3, 4)]);
      expect(g.turns, turns + 1);
      expect(ev.whereType<MarmotWoke>(), isEmpty);
    });

    test('코드 열기에서 마멋을 열면 깨어난다', () {
      // 숫자 칸 옆에 쌀과자를 잘못 놓고 코드 열기 → 진짜 마멋 칸이 열려 깨어남.
      final g = gameOf(['00000', '00000', '00000', '00011', '00000'], sc: 1, sr: 1);
      g.open(6);
      // (3,3),(4,3)이 마멋. (2,2)는 (3,3)만 봐서 1.
      final n = ix(g, 2, 2);
      expect(g.numberAt(n), 1);
      // (4,2)는 숫자 2, 닫힌 이웃 (3,3),(4,3). (3,3)에 쌀과자 2개를 놓으면 합 2 → (4,3) 열림.
      final n2 = ix(g, 4, 2);
      expect(g.numberAt(n2), 2);
      g.setCookies(ix(g, 3, 3), 2);
      final ev = g.chord(n2);
      final woke = only<MarmotWoke>(ev);
      expect(woke.cell, ix(g, 4, 3));
      expect(woke.cause, WakeCause.opened);
      expect(g.timerAt(ix(g, 4, 3)), 3);
    });
  });

  group('깜짝 타이머', () {
    // 깨울 마멋 (3,3)=2, 이웃 마멋 (4,3)=1, (3,4)=1. (4,4)는 빈 칸(숫자 4).
    test('마멋을 열면 깨어나고 3턴 뒤 판정, 성공하면 진정(−50)', () {
      final g = gameOf(board)..open(6);
      final m = ix(g, 3, 3);
      final ev = g.open(m);
      expect(only<MarmotWoke>(ev).weight, 2);
      expect(g.stateOf(m), CellState.awake);
      expect(g.timerAt(m), 3);
      expect(g.revealedWeightAt(m), 2);
      expect(g.pouch, 2); // 드러난 마멋 무게는 주머니에서 빠진다
      expect(g.canUndo, isFalse);
      expect(only<ActionRejected>(g.undo()).reason, RejectReason.undoDuringTimer);

      var e = g.setCookies(ix(g, 4, 3), 1);
      expect(only<TimerTicked>(e).turnsLeft, 2);
      e = g.setCookies(ix(g, 3, 4), 1);
      expect(only<TimerTicked>(e).turnsLeft, 1);
      // 셋째 턴: 빈 칸 (4,4)를 연다 → 타이머 0 → 판정 성공. 빈 칸이 모두 열려 클리어.
      e = g.open(ix(g, 4, 4));
      expect(e.whereType<TimerTicked>().single.turnsLeft, 0);
      expect(only<MarmotCalmed>(e).cell, m);
      expect(g.stateOf(m), CellState.calmed);
      expect(g.calmCount, 1);
      expect(g.hearts, 3);
      expect(e.last, isA<GameCleared>());
      expect(g.stars, 3);
      final s = g.score(50);
      expect(s.fedPoints, 200); // 정확히 먹인 작은 둘. 진정된 마멋은 점수 없음
      expect(s.calmPenalty, -50);
      expect(s.heartBonus, 900);
      expect(s.timeBonus, 250);
      expect(s.total, 200 - 50 + 900 + 250);
      expect(g.fedMarmots, {1: 2, 2: 0, 3: 0});
    });

    test('실패하면 도망(하트 −1), 잘못 먹은 이웃이 연쇄로 깨고 빈 칸 쌀과자는 돌아온다', () {
      final g = gameOf(board)..open(6);
      final m = ix(g, 3, 3);
      g.open(m);
      g.setCookies(ix(g, 4, 3), 1); // 맞음
      g.setCookies(ix(g, 4, 4), 1); // 빈 칸에 잘못 놓음
      final e = g.setCookies(ix(g, 3, 4), 2); // 틀린 양
      final fled = only<MarmotFled>(e);
      expect(fled.cell, m);
      expect(fled.heartsLeft, 2);
      expect(g.stateOf(m), CellState.fled);
      expect(
        only<CookiesReturned>(e.where((x) => x is CookiesReturned && x.cells.contains(ix(g, 4, 4))).toList()).cells,
        contains(ix(g, 4, 4)),
      );
      expect(g.cookiesAt(ix(g, 4, 4)), 0);
      final chain = e.whereType<MarmotWoke>().toList();
      expect(chain.map((w) => w.cell), [ix(g, 3, 4)]);
      expect(chain.single.cause, WakeCause.chain);
      expect(g.timerAt(ix(g, 3, 4)), 3);
      // 제대로 먹은 (4,3)은 그대로 숨어 있다.
      expect(g.stateOf(ix(g, 4, 3)), CellState.closed);
      expect(g.cookiesAt(ix(g, 4, 3)), 1);
      expect(g.fleeCount, 1);
      expect(g.score(0).fleePenalty, -200);
      // 연쇄 타이머는 같은 턴에 줄지 않는다: 다음 턴에 2.
      final e2 = g.open(ix(g, 4, 4));
      expect(only<TimerTicked>(e2).turnsLeft, 2);
    });

    test('타이머 여러 개가 동시에 돈다', () {
      final g = gameOf(board)..open(6);
      g.open(ix(g, 3, 3));
      final e = g.open(ix(g, 4, 3));
      expect(only<TimerTicked>(e).turnsLeft, 2);
      expect(only<MarmotWoke>(e).turnsLeft, 3);
      expect(g.activeTimers.keys, [ix(g, 3, 3), ix(g, 4, 3)]);
    });

    test('하트를 모두 잃으면 실패하고, 이어 하기 뒤 계속한다', () {
      // 큰 판에서 외딴 마멋 셋을 차례로 깨우고 이웃을 틀리게 둔다.
      final g = gameOf(['0000000', '0000000', '0000000', '0000000', '1010100', '1010100'], sc: 1, sr: 1)..open(8);
      final tops = [ix(g, 0, 4), ix(g, 2, 4), ix(g, 4, 4)];
      // 각 마멋 아래칸은 숨은 작은 마멋. 쌀과자 0개라 판정 실패.
      List<GameEvent> last = [];
      for (final t in tops) {
        last = g.open(t);
      }
      // 턴 보내기: 닫힌 빈 칸 (1,5)에 쌀과자를 넣고 빼며 턴만 쓴다(아래 마멋은 안 먹임).
      final spare = ix(g, 1, 5);
      expect(g.stateOf(spare), CellState.closed);
      final events = <GameEvent>[...last];
      while (g.isPlaying) {
        events.addAll(g.cycleCookies(spare));
      }
      expect(g.isFailed, isTrue);
      expect(g.hearts, 0);
      expect(events.whereType<MarmotFled>().length, 3);
      final failed = events.whereType<GameFailed>().single;
      expect(failed.canRevive, isTrue);
      expect(only<ActionRejected>(g.open(spare)).reason, RejectReason.notPlaying);

      final r = g.revive();
      expect(only<Revived>(r).hearts, 1);
      expect(g.isPlaying, isTrue);
      expect(g.hearts, 1);
      expect(g.canRevive, isFalse);
      // 연쇄로 깬 아래 마멋 셋의 타이머가 남아 있다.
      expect(g.activeTimers.length, 3);
      while (g.isPlaying) {
        g.cycleCookies(spare);
      }
      expect(g.isFailed, isTrue);
      expect(only<ActionRejected>(g.revive()).reason, RejectReason.reviveUnavailable);
      expect(g.stars, 0);
    });
  });

  group('클리어 판정', () {
    test('마지막 빈 칸을 열 때 쌀과자 양이 틀린 마멋은 깨어나고, 이웃이 맞으면 진정 뒤 클리어', () {
      final g = gameOf(board)..open(6);
      g.setCookies(ix(g, 3, 3), 3); // 틀림(정답 2)
      g.setCookies(ix(g, 4, 3), 1);
      g.setCookies(ix(g, 3, 4), 1);
      final e = g.open(ix(g, 4, 4)); // 마지막 빈 칸
      final w = only<MarmotWoke>(e);
      expect(w.cell, ix(g, 3, 3));
      expect(w.cause, WakeCause.wrongAtEnd);
      expect(only<CookiesReturned>(e).cells, [ix(g, 3, 3)]);
      expect(g.isPlaying, isTrue);
      expect(g.canPass, isTrue);
      g.pass();
      g.pass();
      final e2 = g.pass();
      expect(only<MarmotCalmed>(e2).cell, ix(g, 3, 3));
      expect(e2.last, isA<GameCleared>());
      expect(g.stars, 3);
      expect(g.calmCount, 1);
    });

    test('쌀과자를 안 준 마멋은 마지막 빈 칸을 열어도 깨지 않는다', () {
      // 시작 열기 한 번에 빈 칸이 모두 열려도 바로 깨지 않는다.
      final g = gameOf(['00000', '00000', '00000', '00000', '00001'], sc: 1, sr: 1);
      final e = g.open(6);
      expect(g.allEmptyOpened, isTrue);
      expect(e.whereType<MarmotWoke>(), isEmpty);
      expect(g.isPlaying, isTrue);
      final e2 = g.setCookies(ix(g, 4, 4), 1);
      expect(e2.last, isA<GameCleared>());
    });

    test('다 놓았을 때(주머니 0) 틀린 마멋이 깬다', () {
      final g = gameOf(board)..open(6);
      g.open(ix(g, 4, 4)); // 빈 칸 끝. 아직 아무도 안 줌 → 아무도 안 깸
      expect(g.isPlaying, isTrue);
      expect(g.setCookies(ix(g, 3, 3), 1).whereType<MarmotWoke>(), isEmpty);
      expect(g.setCookies(ix(g, 4, 3), 2).whereType<MarmotWoke>(), isEmpty);
      final e = g.setCookies(ix(g, 3, 4), 1); // 모두 줌, 주머니 0 → 판정
      expect(g.pouch, 0);
      expect(e.whereType<MarmotWoke>().map((w) => w.cell), [ix(g, 3, 3), ix(g, 4, 3)]);
    });

    test('주머니가 0이 아니면 다 놓아도 판정하지 않는다(1→2→3 순환 중)', () {
      final g = gameOf(['0000000', '0000000', '0000000', '0000000', '0000003'], sc: 1, sr: 1)..open(8);
      final m = ix(g, 6, 4);
      expect(g.allEmptyOpened, isTrue);
      expect(g.cycleCookies(m).whereType<MarmotWoke>(), isEmpty); // 1
      expect(g.cycleCookies(m).whereType<MarmotWoke>(), isEmpty); // 2
      expect(g.cycleCookies(m).last, isA<GameCleared>()); // 3
    });

    test('모든 빈 칸을 열고 모두 맞게 먹이면 바로 클리어(별 3)', () {
      final g = gameOf(board)..open(6);
      g.setCookies(ix(g, 3, 3), 2);
      g.setCookies(ix(g, 4, 3), 1);
      g.setCookies(ix(g, 3, 4), 1);
      final e = g.open(ix(g, 4, 4));
      expect(e.last, isA<GameCleared>());
      expect((e.last as GameCleared).stars, 3);
      expect(g.isCleared, isTrue);
      final s = g.score(130);
      expect(s.fedPoints, 400);
      expect(s.heartBonus, 900);
      expect(s.timeBonus, 0);
      expect(s.total, 1300);
      expect(g.fedMarmots, {1: 2, 2: 1, 3: 0});
    });

    test('도망간 뒤 클리어하면 별은 남은 하트 수, 닫힌 칸이 없으면 타이머가 저절로 끝난다', () {
      final g = gameOf(board)..open(6);
      g.open(ix(g, 3, 3));
      g.setCookies(ix(g, 4, 4), 1);
      g.setCookies(ix(g, 4, 4), 2);
      final e = g.setCookies(ix(g, 4, 4), 3); // 판정 실패
      expect(only<MarmotFled>(e).heartsLeft, 2);
      expect(e.whereType<MarmotWoke>().length, 2); // (4,3),(3,4) 연쇄
      expect(g.cookiesAt(ix(g, 4, 4)), 0);
      // 남은 닫힌 칸은 빈 칸 (4,4)뿐. 열면 닫힌 칸이 없으니 두 타이머가 저절로 끝나 진정.
      final e2 = g.open(ix(g, 4, 4));
      expect(e2.whereType<MarmotCalmed>().length, 2);
      expect(e2.last, isA<GameCleared>());
      expect(g.stars, 2);
      final s = g.score(0);
      expect(s.fedPoints, 0);
      expect(s.calmPenalty, -100);
      expect(s.fleePenalty, -200);
      expect(s.heartBonus, 600);
    });

    test('기다리기는 타이머가 돌 때만', () {
      final g = gameOf(board)..open(6);
      expect(only<ActionRejected>(g.pass()).reason, RejectReason.noTimer);
      g.open(ix(g, 3, 3));
      expect(only<TimerTicked>(g.pass()).turnsLeft, 2);
    });
  });

  group('실행 취소', () {
    test('판당 1회, 타이머 없는 동작만', () {
      final g = gameOf(board)..open(6);
      expect(g.canUndo, isTrue); // 시작 열기도 되돌릴 수 있다
      g.setCookies(ix(g, 3, 3), 2);
      expect(g.pouch, 2);
      final e = g.undo();
      expect(e.single, isA<UndoApplied>());
      expect(g.cookiesAt(ix(g, 3, 3)), 0);
      expect(g.pouch, 4);
      expect(g.turns, 1);
      g.setCookies(ix(g, 3, 3), 2);
      expect(only<ActionRejected>(g.undo()).reason, RejectReason.undoUsed);
    });

    test('타이머가 끝난(도망) 동작은 되돌릴 수 없다', () {
      final g = gameOf(board)..open(6);
      g.open(ix(g, 3, 3));
      g.setCookies(ix(g, 4, 4), 1);
      g.setCookies(ix(g, 4, 4), 2);
      g.setCookies(ix(g, 4, 4), 3); // 판정 실패 → 도망, 연쇄
      expect(g.fleeCount, 1);
      // 연쇄 타이머가 돌면 불가, 끝나도 이 동작은 타이머가 얽혀 불가.
      expect(g.canUndo, isFalse);
    });
  });

  group('힌트', () {
    test('시작 전에는 시작 칸을 가리킨다', () {
      final g = gameOf(board);
      final h = g.hint()!;
      expect(h.action, HintAction.openStart);
      expect(h.cell, g.startCell);
      expect(g.hintsUsed, 1);
    });

    test('숫자 하나로 확정되는 칸과 이유', () {
      final g = gameOf(board)..open(6);
      final h = g.hint()!;
      // (2,2)=2는 닫힌 이웃이 (3,3) 하나 → 무게 2.
      expect(h.tier, DeductionTier.single);
      expect(h.action, HintAction.feed);
      expect(h.sources, isNotEmpty);
      expect(h.message, contains('쌀과자'));
      // 근거 숫자 칸이 가리킨 칸의 이웃이다.
      expect(g.layout.neighbors[h.cell], contains(h.sources.first));
    });

    test('타이머가 돌면 깨어난 마멋 이웃을 먼저 가리킨다', () {
      final g = gameOf(['00001', '00000', '00000', '00021', '00010'])..open(6);
      g.open(ix(g, 3, 3));
      final h = g.hint()!;
      expect(g.layout.neighbors[ix(g, 3, 3)], contains(h.cell));
    });

    test('잘못 놓은 쌀과자를 먼저 고치라고 한다', () {
      final g = gameOf(board)..open(6);
      g.setCookies(ix(g, 3, 3), 1);
      final h = g.hint()!;
      expect(h.cell, ix(g, 3, 3));
      expect(h.action, HintAction.fixCookies);
      expect(h.weight, 2);
    });
  });

  group('힌트만 따라 하면 스테이지를 깬다', () {
    for (var stage = 1; stage <= stageCount; stage++) {
      test('스테이지 $stage', () {
        final g = MarmotGame(stagePuzzle(stage));
        var guard = 0;
        while (g.isPlaying && guard++ < 2000) {
          final h = g.hint();
          expect(h, isNotNull, reason: '힌트가 없어 막힘 (턴 ${g.turns})');
          final ev = switch (h!.action) {
            HintAction.openStart || HintAction.open => g.open(h.cell),
            HintAction.feed || HintAction.fixCookies => g.setCookies(h.cell, h.weight),
            HintAction.removeCookies => g.setCookies(h.cell, 0),
          };
          expect(ev.whereType<ActionRejected>(), isEmpty, reason: '$h');
          expect(ev.whereType<MarmotWoke>(), isEmpty, reason: '힌트대로 했는데 마멋이 깸: $h');
        }
        expect(g.isCleared, isTrue);
        expect(g.stars, 3);
        expect(g.fedMarmots.values.fold(0, (a, b) => a + b), stagePuzzle(stage).composition.count);
      });
    }
  });

  group('이어진 구역이 커도 힌트가 끊기지 않는다(무한 들판)', () {
    // 예전에 마멋이 남았는데도 힌트가 없던 판들.
    for (final seed in [1290, 2160, 2196]) {
      test('씨앗 $seed', () {
        const d = Difficulty.field;
        final g = createGame(const EndlessLaunch(d), startCell: (seed * 7) % (d.cols * d.rows), seed: seed);
        while (g.isPlaying) {
          final h = g.hint();
          expect(h, isNotNull, reason: '힌트가 없어 막힘 (턴 ${g.turns})');
          expect(g.puzzle.weights[h!.cell], h.weight);
          h.weight == 0 ? g.open(h.cell) : g.setCookies(h.cell, h.weight);
        }
        expect(g.stars, 3);
      });
    }
  });

  group('기본 규칙(틀리면 바로 도망 · 놓는 순간 판정)', () {
    MarmotGame real(List<String> rows, {int sc = 1, int sr = 0}) =>
        MarmotGame(Puzzle.fromRows(rows, startCol: sc, startRow: sr, parSeconds: 100));

    test('마멋 칸을 열면 봐주는 턴 없이 그 마멋만 바로 도망(하트 −1, 연쇄 없음)', () {
      final g = real(['0000', '0000', '1100'], sc: 3);
      g.open(g.startCell);
      final e = g.open(ix(g, 0, 2));
      expect(only<MarmotWoke>(e).turnsLeft, 0);
      expect(only<MarmotFled>(e).cell, ix(g, 0, 2));
      expect(g.stateOf(ix(g, 0, 2)), CellState.fled);
      expect(g.stateOf(ix(g, 1, 2)), CellState.closed, reason: '이웃은 연쇄로 깨지 않는다');
      expect(g.activeTimers, isEmpty);
      expect(g.canPass, isFalse);
      expect(g.hearts, 2);
    });

    test('하트 3개를 모두 잃으면 바로 실패', () {
      final g = real(['0000', '0000', '1111'], sc: 1);
      g.open(g.startCell);
      g.open(ix(g, 0, 2));
      g.open(ix(g, 1, 2));
      final e = g.open(ix(g, 2, 2));
      expect(e.last, isA<GameFailed>());
      expect(g.isFailed, isTrue);
    });

    test('놓는 순간 판정: 틀린 수를 놓으면 그 마멋이 바로 도망(하트 −1)', () {
      final g = real(['0000', '0000', '2001']);
      g.open(g.startCell);
      final e = g.setCookies(ix(g, 0, 2), 1); // 무게 2
      expect(only<MarmotWoke>(e).cause, WakeCause.wrongCookies);
      expect(only<MarmotFled>(e).cell, ix(g, 0, 2));
      expect(g.hearts, 2);
      expect(g.cookiesAt(ix(g, 0, 2)), 0);
      expect(g.canUndo, isFalse, reason: '하트를 잃은 동작은 되돌릴 수 없다');
    });

    test('놓는 순간 판정: 마멋이 없는 칸에 놓으면 하트 −1, 쌀과자는 돌려받고 칸이 열린다', () {
      final g = real(['0000', '0000', '2001']);
      g.open(g.startCell);
      final empty = ix(g, 1, 2);
      expect(g.stateOf(empty), CellState.closed);
      final e = g.setCookies(empty, 1);
      expect(only<EmptyGuessed>(e).heartsLeft, 2);
      expect(e.indexWhere((x) => x is CookiesChanged), lessThan(e.indexWhere((x) => x is CellsOpened)));
      expect(g.stateOf(empty), CellState.opened);
      expect(g.cookiesAt(empty), 0);
      expect(g.hearts, 2);
      expect(g.canUndo, isFalse);
    });

    test('놓는 순간 판정: 확정되지 않은 칸이라도 맞는 수면 바로 나와 먹는다', () {
      final g = real(['00', '00', '10'], sc: 0);
      g.open(g.startCell);
      final m = ix(g, 0, 2);
      final e = g.setCookies(m, 1);
      expect(only<MarmotFed>(e).fed, [(m, 1)]);
      expect(e.last, isA<GameCleared>());
    });

    test('마지막 마멋을 먹이면 남은 빈 칸이 모두 열리고 클리어', () {
      final g = real(['0000', '0000', '2001']);
      g.open(g.startCell);
      final first = g.setCookies(ix(g, 0, 2), 2);
      expect(first.whereType<RestOpened>(), isEmpty, reason: '아직 한 마리 남았다');
      expect(g.isPlaying, isTrue);
      final e = g.setCookies(ix(g, 3, 2), 1);
      expect(only<RestOpened>(e).cells, [ix(g, 1, 2), ix(g, 2, 2)]);
      expect(e.last, isA<GameCleared>());
      expect(g.allEmptyOpened, isTrue);
      expect(g.stars, 3);
      expect(g.fedMarmots, {1: 1, 2: 1, 3: 0});
    });

    test('마지막 마멋이 도망가도 하트가 남았으면 남은 칸이 열리고 클리어, 하트가 0이면 실패', () {
      final g = real(['0000', '0000', '2001']);
      g.open(g.startCell);
      g.setCookies(ix(g, 0, 2), 2);
      final e = g.open(ix(g, 3, 2));
      expect(e.whereType<RestOpened>().length, 1);
      expect(e.last, isA<GameCleared>());
      expect(g.stars, 2);

      final f = real(['0000', '0000', '1011'], sc: 1);
      f.open(f.startCell);
      for (final c in [0, 2, 3]) {
        f.open(ix(f, c, 2));
      }
      expect(f.isFailed, isTrue);
      expect(f.stateOf(ix(f, 1, 2)), CellState.closed);
    });

    test('놓는 순간 판정: 맞게 다 먹이고 빈 칸을 다 열면 클리어(별 = 남은 하트)', () {
      final g = real(['0000', '0000', '2001']);
      g.open(g.startCell);
      g.setCookies(ix(g, 1, 2), 1); // 빈 칸 실수: 하트 2, 칸 열림
      g.setCookies(ix(g, 0, 2), 2);
      g.open(ix(g, 2, 2));
      final e = g.setCookies(ix(g, 3, 2), 1);
      expect(e.last, isA<GameCleared>());
      expect(g.stars, 2);
    });

    test('숫자로 확정된 칸에 무게만큼 놓으면 마멋이 나와 먹고, 그 칸은 더 못 바꾼다', () {
      final g = real(['0000', '0000', '1001']);
      g.open(g.startCell);
      final m = ix(g, 0, 2);
      final e = g.setCookies(m, 1);
      expect(only<MarmotFed>(e).fed, [(m, 1)]);
      expect(g.isFed(m), isTrue);
      expect(g.isPlaying, isTrue);
      expect(only<ActionRejected>(g.setCookies(m, 0)).reason, RejectReason.alreadyFed);
      expect(only<ActionRejected>(g.setCookies(m, 2)).reason, RejectReason.alreadyFed);
    });

    test('예전 규칙(instantJudge: false): 확정될 때까지 기다렸다가 먹고, 끝에 몰아 판정', () {
      final g = MarmotGame(Puzzle.fromRows(['00', '00', '10'], startCol: 0, startRow: 0, parSeconds: 100), instantJudge: false);
      g.open(g.startCell);
      final m = ix(g, 0, 2);
      expect(g.setCookies(m, 1).whereType<MarmotFed>(), isEmpty);
      final opened = g.open(ix(g, 1, 2));
      expect(only<MarmotFed>(opened).fed, [(m, 1)]);
      expect(opened.last, isA<GameCleared>());
    });

    test('먹은 칸은 실행 취소로 되돌아간다', () {
      final g = real(['0000', '0000', '1001']);
      g.open(g.startCell);
      final m = ix(g, 0, 2);
      g.setCookies(m, 1);
      expect(g.isFed(m), isTrue);
      g.undo();
      expect(g.isFed(m), isFalse);
      expect(g.cookiesAt(m), 0);
    });
  });
}
