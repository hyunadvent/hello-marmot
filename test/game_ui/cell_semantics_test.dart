import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/engine/engine.dart';
import 'package:hello_marmot/game/game_contract.dart';
import 'package:hello_marmot/game/ui/board_view.dart';
import 'package:hello_marmot/game/ui/game_controller.dart';
import 'package:hello_marmot/services/audio_service.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AudioService.instance.disabled = true;
    await SaveService.instance.reset();
  });

  // 네모 · 육각형 · 냇물
  for (final stage in const [1, 4, 7]) {
    testWidgets('화면 읽기: $stage판의 모든 칸에 다른 이름이 있고, 이름으로 열고 쌀과자 메뉴를 부를 수 있다', (t) async {
      final semantics = t.ensureSemantics();
      final c = GameController(launch: StageLaunch(stage), timing: PlaybackTiming.instant);
      final pressed = <int>[];
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListenableBuilder(
              listenable: c,
              builder: (_, __) => BoardView(controller: c, handle: BoardHandle(), onTap: c.tapCell, onLongPress: pressed.add),
            ),
          ),
        ),
      );
      final weights = c.game!.puzzle.weights;
      void act(int i, SemanticsAction a) =>
          t.semantics.performAction(find.semantics.byLabel(cellLabel(c, i)), a);

      void checkAll() {
        expect({for (var i = 0; i < c.cellCount; i++) cellLabel(c, i)}.length, c.cellCount);
        for (var i = 0; i < c.cellCount; i++) {
          final label = cellLabel(c, i);
          expect(find.semantics.byLabel(label), findsOne, reason: label);
          if (c.stateAt(i) == CellState.closed && !c.isFedAt(i)) expect(label, isNot(contains('마멋')));
        }
      }

      await t.pump(const Duration(seconds: 2));
      checkAll();
      expect(cellLabel(c, c.startCell!), contains('닫힘, 시작 칸'));
      act(c.startCell!, SemanticsAction.tap);
      await t.pump(const Duration(milliseconds: 600));
      checkAll();
      final first = weights.indexWhere((w) => w > 0);
      act(first, SemanticsAction.longPress);
      expect(pressed, [first]);
      c.setCookies(first, weights[first]);
      await t.pump(const Duration(milliseconds: 600));
      expect(cellLabel(c, first), contains('작은 마멋 찾음'));
      checkAll();
      final empty = [for (var i = 0; i < c.cellCount; i++) if (weights[i] == 0 && c.stateAt(i) == CellState.closed) i].first;
      act(empty, SemanticsAction.tap);
      await t.pump(const Duration(milliseconds: 600));
      expect(c.stateAt(empty), CellState.opened);
      if (stage == 7) expect([for (var i = 0; i < c.cellCount; i++) cellLabel(c, i)].where((s) => s.contains('냇물 건너')).length, 8);
      await t.pumpWidget(const SizedBox());
      c.dispose();
      semantics.dispose();
    });
  }
}
