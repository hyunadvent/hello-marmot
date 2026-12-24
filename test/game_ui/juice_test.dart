import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/app/theme.dart';
import 'package:hello_marmot/game/engine/engine.dart';
import 'package:hello_marmot/game/game_contract.dart';
import 'package:hello_marmot/game/ui/board_view.dart';
import 'package:hello_marmot/game/ui/clear_banner.dart';
import 'package:hello_marmot/game/ui/game_controller.dart';
import 'package:hello_marmot/game/ui/game_screen.dart';
import 'package:hello_marmot/screens/friend_popup.dart';
import 'package:hello_marmot/services/audio_service.dart';
import 'package:hello_marmot/services/friends.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    await (FontLoader('Jua')..addFont(rootBundle.load('assets/fonts/Jua-Regular.ttf'))).load();
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AudioService.instance.disabled = true;
    await SaveService.instance.reset();
  });

  test('연속: 맞히면 늘고 틀리면 처음부터, 가장 긴 수는 남는다', () async {
    final c = GameController(launch: const StageLaunch(4), timing: PlaybackTiming.instant);
    final seen = <int>[];
    c.onFx = (fx) {
      if (fx is FeedFx) seen.add(fx.combo);
    };
    final p = c.game!.puzzle;
    c.tapCell(c.game!.startCell);
    await pumpEventQueue();
    final marmots = [for (var i = 0; i < p.weights.length; i++) if (p.weights[i] > 0) i];
    for (final m in marmots.take(3)) {
      c.setCookies(m, 1);
      await pumpEventQueue();
    }
    expect(seen, [1, 2, 3]);
    final empty = [
      for (var i = 0; i < p.weights.length; i++)
        if (p.weights[i] == 0 && c.stateAt(i) == CellState.closed) i,
    ];
    c.setCookies(empty.first, 1);
    await pumpEventQueue();
    expect((c.combo, c.bestCombo), (0, 3));
    c.setCookies(marmots[3], 1);
    await pumpEventQueue();
    expect(seen.last, 1);
    expect(c.outcome(NextAction.next).bestCombo, 3);
    c.dispose();
  });

  test('숫자를 한 번 톡 누르면 둘레의 닫힌 칸이 흔들리고 판은 그대로다', () async {
    final c = GameController(launch: const StageLaunch(4), timing: PlaybackTiming.instant);
    c.tapCell(c.game!.startCell);
    await pumpEventQueue();
    final n = [for (var i = 0; i < c.cellCount; i++) if ((c.numberAt(i) ?? 0) > 0) i].first;
    final before = [for (var i = 0; i < c.cellCount; i++) c.stateAt(i)];
    c.tapCell(n);
    final closed = c.layout.neighbors[n].where((x) => c.stateAt(x) == CellState.closed);
    expect(closed, isNotEmpty);
    expect(closed.every((x) => c.nudges[x] == 1), isTrue);
    expect([for (var i = 0; i < c.cellCount; i++) c.stateAt(i)], before);
    c.dispose();
  });

  testWidgets('다 찾으면 큰 글자 → 결과 창 → 새 친구 차례로 나온다', (t) async {
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: buildAppTheme(), home: const GameScreen(launch: StageLaunch(1))));
    await t.pump(const Duration(seconds: 1));
    final c = t.widget<BoardView>(find.byType(BoardView)).controller;
    final p = c.game!.puzzle;
    c.tapCell(c.game!.startCell);
    await t.pump(const Duration(seconds: 1));
    for (var i = 0; i < p.weights.length; i++) {
      if (p.weights[i] == 0) continue;
      c.setCookies(i, 1);
      for (var k = 0; k < 12; k++) {
        await t.pump(const Duration(milliseconds: 120));
      }
    }
    for (var k = 0; k < 30 && find.byType(ClearBanner).evaluate().isEmpty; k++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(ClearBanner), findsOneWidget);
    expect(find.text('완'), findsWidgets);
    await t.tap(find.byType(ClearBanner)); // 누르면 바로 넘어간다
    for (var k = 0; k < 30; k++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('모두 배불러요!'), findsOneWidget);
    expect(find.text('똑똑! 누가 찾아왔나 봐요'), findsOneWidget);
    expect(find.text('정확히 먹인 마멋'), findsNothing);
    await t.tap(find.text('점수'));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('정확히 먹인 마멋'), findsOneWidget);
    await t.tap(find.text('다음 판'));
    for (var k = 0; k < 15; k++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('새 친구가 왔어요!'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.tap(find.text('반가워!'));
    await t.pump(const Duration(milliseconds: 500));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
  });

  for (final f in MarmotFriend.values) {
    testWidgets('친구 그림이 모두 있다: ${f.name}', (t) async {
      await t.pumpWidget(MaterialApp(home: FriendShadow(friend: f, height: 80)));
      await t.runAsync(() async {
        for (var i = 0; i < MarmotFriend.frames; i++) {
          await DefaultAssetBundle.of(t.element(find.byType(FriendShadow))).load(f.frame(i));
        }
      });
    });
  }
}
