import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/app/format.dart';
import 'package:hello_marmot/app/widgets/widgets.dart';
import 'package:hello_marmot/game/engine/engine.dart';
import 'package:hello_marmot/game/game_contract.dart';
import 'package:hello_marmot/game/ui/game_controller.dart';
import 'package:hello_marmot/game/ui/game_popups.dart';
import 'package:hello_marmot/game/ui/game_screen.dart';
import 'package:hello_marmot/services/audio_service.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AudioService.instance.disabled = true;
    await SaveService.instance.reset();
  });

  GameOutcome quit(int seconds) => GameOutcome(
    launch: const StageLaunch(1),
    cleared: false,
    stars: 0,
    score: 0,
    seconds: seconds,
    fedMarmots: const {1: 0, 2: 0, 3: 0},
    nextAction: NextAction.toMap,
  );

  test('한 칸도 열지 않고 나간 판은 기록에 남지 않는다', () async {
    final s = SaveService.instance;
    await s.applyOutcome(quit(0));
    expect(s.data.records, isEmpty);
    expect(s.data.exp, 0);
    await s.applyOutcome(quit(12));
    expect(s.data.records.length, 1);
  });

  test('인사하는 마멋 프레임이 배율마다 같은 수로 있다', () {
    final names = [
      for (final sub in const ['', '2.0x/', '3.0x/'])
        {
          for (final f in Directory('assets/images/hello/$sub').listSync().whereType<File>())
            f.uri.pathSegments.last,
        },
    ];
    expect(names[0], hasLength(29));
    expect(names[1], names[0]);
    expect(names[2], names[0]);
  });

  testWidgets('인사하는 마멋: 프레임이 차례로 바뀌고, 움직임 줄이기 설정이면 멈춰 있다', (tester) async {
    final seen = <String>{};
    String current() {
      final image = tester.widget<Image>(find.byType(Image)).image as ResizeImage;
      return (image.imageProvider as AssetImage).assetName;
    }

    Future<void> run(bool still) async {
      seen.clear();
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: still),
            child: Center(child: HelloMarmot(key: ValueKey(still), height: 60)),
          ),
        ),
      );
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1500)));
      for (var i = 0; i < 200; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        seen.add(current());
      }
    }

    await run(false);
    expect(seen.length, greaterThan(20));
    await run(true);
    expect(seen, {HelloMarmot.frame('w00')});
  });

  testWidgets('게임 중 다른 앱으로 넘어가면 저절로 멈춘다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(home: GameScreen(launch: StageLaunch(1), timing: PlaybackTiming.instant)),
    );
    await tester.pump();
    await tester.tap(find.byKey(ValueKey(stagePuzzle(1).start)));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    for (final s in const [AppLifecycleState.inactive, AppLifecycleState.hidden]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    for (final s in const [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('잠깐 쉬어요'), findsOneWidget);
  });

  testWidgets('결과 팝업: 점수를 다 세면 딱지와 총점이 보인다', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    final g = createGame(const StageLaunch(1));
    showResultPopup(
      tester.element(find.byType(Scaffold)),
      stars: 3,
      score: g.score(10),
      seconds: 10,
      parSeconds: 60,
      hasNext: true,
      badge: '새 기록!',
    );
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('새 기록!'), findsOneWidget);
    expect(find.text(formatNumber(g.score(10).total)), findsWidgets);
    expect(find.text('다음 판'), findsOneWidget);
  });
}
