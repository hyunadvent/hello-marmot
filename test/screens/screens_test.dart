import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/app/app_constants.dart';
import 'package:hello_marmot/app/app.dart';
import 'package:hello_marmot/game/game_contract.dart';
import 'package:hello_marmot/screens/lobby_screen.dart';
import 'package:hello_marmot/screens/settings_screen.dart';
import 'package:hello_marmot/game/engine/engine.dart' show stageSpecs;
import 'package:hello_marmot/screens/map_scenery.dart';
import 'package:hello_marmot/screens/stage_map_screen.dart';
import 'package:hello_marmot/services/audio_service.dart';
import 'package:hello_marmot/services/loading_task.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

GameOutcome _outcome(GameLaunch l, {bool cleared = true, int stars = 2}) => GameOutcome(
  launch: l,
  cleared: cleared,
  stars: stars,
  score: 1000,
  seconds: 75,
  fedMarmots: const {1: 3, 2: 1},
  nextAction: NextAction.toMap,
);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AudioService.instance.disabled = true;
    await SaveService.instance.reset();
    await SaveService.instance.load();
  });

  testWidgets('로딩 작업을 차례로 실행하고 타이틀로 간다', (tester) async {
    final ran = <String>[];
    await tester.pumpWidget(
      MarmotApp(
        tasks: [LoadingTask('가', 1, (_) async => ran.add('가')), LoadingTask('나', 3, (_) async => ran.add('나'))],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));
    expect(ran, ['가', '나']);
    expect(find.text('화면을 터치하세요'), findsOneWidget);
  });

  testWidgets('로비를 켜 둔 채 날이 바뀌면 오늘 할 일이 새로 뽑힌다', (tester) async {
    var now = DateTime(2026, 12, 25, 23, 59, 30);
    SaveService.now = () => now;
    addTearDown(() => SaveService.now = DateTime.now);
    await tester.pumpWidget(const MaterialApp(home: LobbyScreen()));
    await tester.pump();
    expect(SaveService.instance.data.missions.day, '2026-12-25');
    now = DateTime(2026, 12, 26, 0, 0, 30);
    await tester.pump(const Duration(minutes: 1));
    await tester.pump();
    expect(SaveService.instance.data.missions.day, '2026-12-26');
    await tester.pumpWidget(const SizedBox());
  });

  test('결과 반영: 별은 높은 쪽만, 4를 깨면 무한 모드가 열린다', () async {
    final s = SaveService.instance;
    await s.applyOutcome(_outcome(const StageLaunch(1), stars: 3));
    await s.applyOutcome(_outcome(const StageLaunch(1), stars: 1));
    expect(s.data.stageStars[1], 3);
    expect(s.data.currentStage, 2);
    expect(s.data.endlessUnlocked, false);
    for (final n in [2, 3, 4]) {
      await s.applyOutcome(_outcome(StageLaunch(n)));
    }
    expect(s.data.endlessUnlocked, true);
    expect(s.data.dex[1], 15);
    expect(s.data.records.length, 5);
    // 저장했다가 다시 읽어도 같다.
    final before = s.data.totalStars;
    await s.load();
    expect(s.data.totalStars, before);
  });

  testWidgets('로비: 기록 탭과 도감 탭 전환', (tester) async {
    await SaveService.instance.applyOutcome(_outcome(const StageLaunch(1)));
    await tester.pumpWidget(MaterialApp(home: const LobbyScreen()));
    await tester.pump();
    expect(find.text('출발!'), findsOneWidget);
    expect(find.text('오늘 할 일'), findsOneWidget);
    await tester.tap(find.text('기록'));
    await tester.pump();
    expect(find.textContaining('스테이지 1 클리어!'), findsOneWidget);
    await tester.tap(find.text('도감'));
    await tester.pump();
    expect(find.text('찾아온 친구들'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('먹인 수 3'), 150, scrollable: find.byType(Scrollable).last);
    await tester.pump();
    expect(find.text('작은 마멋'), findsOneWidget);
    expect(find.text('먹인 수 3'), findsOneWidget);
  });

  testWidgets('스테이지 지도: 다음 돌만 열리고 나머지는 잠김', (tester) async {
    await tester.pumpWidget(MaterialApp(home: const StageMapScreen()));
    await tester.pump();
    expect(find.byIcon(Icons.lock_rounded), findsWidgets);
    expect(find.text('1'), findsOneWidget);
  });

  test('지도 구역: 표지판이 서는 돌부터 구역이 바뀌고, 엔진의 이름표와 같다', () {
    expect(
      [
        for (final i in [1, 4, 5, 7, 8, 10, 11, 19, 20, 21, 30, 31, 40, 41, 51, 61, 71, 81, 89, 90, 100]) MapZone.of(i),
      ],
      [
        MapZone.meadow, MapZone.meadow, MapZone.sprout, MapZone.sprout, MapZone.field,
        MapZone.field, MapZone.woods, MapZone.woods, MapZone.forest, MapZone.honey, MapZone.honey,
        MapZone.starry, MapZone.starry, MapZone.lake, MapZone.maple, MapZone.snow, MapZone.cherry,
        MapZone.cloud, MapZone.cloud, MapZone.rainbow, MapZone.rainbow, //
      ],
    );
    for (final s in stageSpecs.where((s) => s.label.isNotEmpty)) {
      expect((MapZone.of(s.stage).label, MapZone.of(s.stage).first), (s.label, s.stage));
    }
    for (final p in {for (final z in MapZone.values) ...z.images}) {
      expect(File(p).existsSync(), true, reason: p);
    }
  });

  testWidgets('스테이지 지도: 구역 표지판이 모두 있고, 좁은 화면에서도 넘치지 않는다', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: const StageMapScreen()));
    await tester.pump();
    final pos = tester.state<ScrollableState>(find.byType(Scrollable).last).position;
    final seen = <String>{};
    for (var y = 0.0; ; y += 300) {
      pos.jumpTo(y.clamp(0, pos.maxScrollExtent));
      await tester.pump();
      // 보이는 돌은 빠짐없이 있고, 화면에서 먼 돌은 만들지 않는다.
      final view = tester.getRect(find.byType(SingleChildScrollView));
      final signs = [
        for (final z in MapZone.values)
          if (find.text(z.label).evaluate().isNotEmpty) z.label,
      ];
      seen.addAll(signs);
      final rows =
          tester
              .widgetList<Positioned>(
                find.descendant(of: find.byType(SingleChildScrollView), matching: find.byType(Positioned)),
              )
              .where((w) => w.key is ValueKey<int>)
              .map((w) => (w.key! as ValueKey<int>).value)
              .toList();
      expect(rows.length, lessThan(view.height / 112 + 14));
      final low = ((y.clamp(0, pos.maxScrollExtent) - 70) / 112 + 1).ceil().clamp(1, AppConstants.stageCount);
      final high = ((y.clamp(0, pos.maxScrollExtent) + view.height - 70) / 112 + 1).floor().clamp(
        1,
        AppConstants.stageCount,
      );
      expect(rows.toSet().containsAll([for (var i = low; i <= high; i++) i]), isTrue, reason: '$y: $low~$high');
      expect(tester.takeException(), isNull);
      if (y >= pos.maxScrollExtent) break;
    }
    expect(seen, {for (final z in MapZone.values) z.label});
  });

  testWidgets('설정: 스위치가 저장에 반영되고 초기화는 확인을 거친다', (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: const SettingsScreen()));
    await tester.pump();
    expect(SaveService.instance.settings.sfx, true);
    await tester.tap(find.byType(Switch).at(1));
    await tester.pump();
    expect(SaveService.instance.settings.sfx, false);

    await tester.tap(find.text('데이터 초기화'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('모두 지워져요'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(SaveService.instance.settings.sfx, false); // 취소했으니 그대로
  });
}
