import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/engine/engine.dart';
import 'package:hello_marmot/game/game_contract.dart';
import 'package:hello_marmot/game/ui/board_view.dart';
import 'package:hello_marmot/game/ui/game_controller.dart';
import 'package:hello_marmot/services/audio_service.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 실제 연출 속도로 시작 칸까지 연 판.
Future<(GameController, BoardHandle)> _started(WidgetTester t) async {
  await t.binding.setSurfaceSize(const Size(390, 700));
  addTearDown(() => t.binding.setSurfaceSize(null));
  final c = GameController(launch: const StageLaunch(12));
  final handle = BoardHandle();
  await t.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ListenableBuilder(
          listenable: c,
          builder: (_, __) => BoardView(controller: c, handle: handle, onTap: c.tapCell, onLongPress: (_) {}),
        ),
      ),
    ),
  );
  c.tapCell(c.startCell!);
  await t.pump(const Duration(seconds: 2));
  return (c, handle);
}

int _closed(GameController c, bool Function(int weight) ok, {Set<int> not = const {}}) =>
    [
      for (var i = 0; i < c.cellCount; i++)
        if (c.stateAt(i) == CellState.closed && !c.isFedAt(i) && !not.contains(i) && ok(c.weightAt(i))) i,
    ].first;

Future<void> _finish(WidgetTester t, GameController c) async {
  for (var i = 0; i < 30; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  await t.pumpWidget(const SizedBox());
  c.dispose();
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AudioService.instance.disabled = true;
    await SaveService.instance.reset();
  });

  testWidgets('틀려서 도망가는 동안 타이머 숫자가 뜨지 않는다', (t) async {
    final (c, _) = await _started(t);
    final m = _closed(c, (w) => w > 0);
    c.tapCell(m);
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 100));
      expect(c.timerAt(m), isNull, reason: '${i * 100}ms');
      expect(c.timerRunning, isFalse);
    }
    expect(c.stateAt(m), CellState.fled);
    expect(c.hearts, 2);
    await _finish(t, c);
  });

  testWidgets('마멋이 나와 먹는 동안에도 다른 칸을 눌러 열 수 있다', (t) async {
    final (c, handle) = await _started(t);
    final m = _closed(c, (w) => w > 0);
    c.setCookies(m, c.weightAt(m));
    await t.pump(const Duration(milliseconds: 150));
    expect(c.eating, contains(m));

    final empty = _closed(c, (w) => w == 0);
    await t.tapAt(handle.globalRectOf(empty)!.center);
    await t.pump(const Duration(milliseconds: 50));
    expect(c.stateAt(empty), CellState.opened);
    expect(c.eating, contains(m), reason: '먹는 연출은 끊기지 않는다');

    // 먹는 동안 다른 마멋에게도 쌀과자를 놓을 수 있다.
    final m2 = _closed(c, (w) => w > 0);
    expect(c.canOpenMenu(m2), isTrue);
    c.setCookies(m2, c.weightAt(m2));
    await t.pump(const Duration(milliseconds: 150));
    expect(c.isFedAt(m2), isTrue);
    await t.pump(const Duration(milliseconds: 1200));
    expect(c.eating, isEmpty);
    await _finish(t, c);
  });

  testWidgets('틀려서 마멋이 튀어나오고 도망가는 내내 다른 칸을 열 수 있고, 하트는 한 번만 줄어든다', (t) async {
    final (c, handle) = await _started(t);
    final m = _closed(c, (w) => w > 0);
    c.setCookies(m, c.weightAt(m) == 1 ? 2 : 1);
    var opened = 0;
    var sawAwake = false, sawFled = false;
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
      sawAwake |= c.stateAt(m) == CellState.awake;
      sawFled |= c.stateAt(m) == CellState.fled;
      if (c.hearts == 3) expect(c.heartLostSerial, 0);
      if (i == 5) break;
      final empty = _closed(c, (w) => w == 0, not: {m});
      await t.tapAt(handle.globalRectOf(empty)!.center);
      await t.pump();
      expect(c.stateAt(empty), CellState.opened, reason: '$i번째');
      opened++;
    }
    expect(opened, 5);
    expect(sawAwake && sawFled, isTrue, reason: '칸을 열어도 튀어나와 도망가는 연출은 끝까지 보인다');
    await t.pump(const Duration(milliseconds: 600));
    expect(c.hearts, 2);
    expect(c.heartLostSerial, 1);
    expect(c.stateAt(m), CellState.fled);
    await _finish(t, c);
    expect(c.hearts, c.game!.hearts);
  });

  testWidgets('마멋이 먹는 중에 되돌리면 먹던 연출도 함께 사라진다', (t) async {
    final (c, _) = await _started(t);
    final m = _closed(c, (w) => w > 0);
    c.setCookies(m, c.weightAt(m));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 300));
    expect(c.canUndo, isTrue);
    c.undo();
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 300));
      expect(c.isFedAt(m), isFalse);
      expect(c.cookiesAt(m), 0);
      expect(c.eating, isEmpty);
      expect(c.hearts, 3);
    }
    await _finish(t, c);
  });

  testWidgets('연달아 세 번 틀리면 연출이 겹쳐도 실패로 한 번만 끝난다', (t) async {
    final (c, _) = await _started(t);
    var ends = 0;
    c.onEnd = (s) => ends += s == GameStatus.failed ? 1 : 100;
    final wrong = <int>{};
    for (var i = 0; i < 3; i++) {
      final m = _closed(c, (w) => w > 0, not: wrong);
      wrong.add(m);
      c.setCookies(m, c.weightAt(m) == 1 ? 2 : 1);
      await t.pump(const Duration(milliseconds: 100));
    }
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(ends, 1);
    expect(c.heartLostSerial, 3);
    expect(c.hearts, 0);
    await _finish(t, c);
  });
}
