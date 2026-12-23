import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/engine/engine.dart';

import 'daily_test.dart' show playHints;

void main() {
  test('연속 성공 선물: 모든 스테이지에서 빈 숫자 칸만 열리고, 그 뒤에도 끝까지 풀린다', () {
    var full = 0;
    for (var s = 5; s <= stageCount; s++) {
      final g = MarmotGame(stagePuzzle(s));
      expect(g.openGift(3), isEmpty, reason: '시작 전에는 없다');
      g.open(g.startCell);
      final closed = [for (var i = 0; i < g.cellCount; i++) g.stateOf(i) == CellState.closed];
      final ev = g.openGift(3);
      final cells = ev.isEmpty ? const <int>[] : (ev.single as GiftOpened).cells;
      if (cells.length == 3) full++;
      for (final c in cells) {
        expect(closed[c], isTrue);
        expect(g.puzzle.weights[c], 0);
        expect(g.numberAt(c), greaterThan(0));
      }
      expect((g.turns, g.hearts, g.canUndo), (1, 3, false));
      playHints(g, 2000);
      expect((g.status, g.stars), (GameStatus.cleared, 3), reason: '스테이지 $s');
    }
    expect(full, greaterThan(80), reason: '대부분의 판에서 세 칸을 다 받는다');
  });

  test('한 수라도 더 둔 뒤에는 선물이 없다', () {
    final g = MarmotGame(stagePuzzle(30))..open(stagePuzzle(30).start);
    playHints(g, 1);
    expect(g.openGift(2), isEmpty);
  });
}
