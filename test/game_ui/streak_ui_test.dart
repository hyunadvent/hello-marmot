import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/engine/engine.dart';
import 'package:hello_marmot/game/game_contract.dart';
import 'package:hello_marmot/game/ui/game_controller.dart';
import 'package:hello_marmot/game/ui/game_popups.dart';
import 'package:hello_marmot/screens/stage_map_screen.dart';
import 'package:hello_marmot/services/audio_service.dart';
import 'package:hello_marmot/services/next_goal.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AudioService.instance.disabled = true;
    await SaveService.instance.reset();
  });

  void size(WidgetTester t, Size s) {
    t.view.physicalSize = s;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  test('첫 칸을 열면 선물 칸도 열리고 보기 상태가 엔진과 같다', () async {
    final c = GameController(launch: const StageLaunch(30), timing: PlaybackTiming.instant, gift: 2);
    c.tapCell(c.game!.startCell);
    await pumpEventQueue(times: 50);
    expect(c.toast, '연속 성공 선물! 안전한 칸 2개를 열었어요.');
    for (var i = 0; i < c.cellCount; i++) {
      expect(c.stateAt(i), c.game!.stateOf(i));
    }
    expect(c.busy, isFalse);
    c.dispose();
  });

  for (final s in const [Size(390, 844), Size(320, 568)]) {
    testWidgets('결과·실패 팝업과 지도 띠가 넘치지 않는다 $s', (tester) async {
      size(tester, s);
      await tester.pumpWidget(const MaterialApp(home: Scaffold()));
      final g = createGame(const StageLaunch(12));
      showResultPopup(
        tester.element(find.byType(Scaffold)),
        stars: 3,
        score: g.score(10),
        seconds: 10,
        parSeconds: 60,
        hasNext: true,
        badge: '첫 클리어!',
        goal: const NextGoal('2판만 더 깨면 새 구역 "꿀벌 언덕"', before: 6, value: 7, target: 9),
        streak: 4,
        nextStage: 13,
        starNote: '굴 꾸미기 별 1개! (오늘 1/3)',
        skillNote: '힌트 없이 한 번에 깼어요! 추가 별 2개',
      );
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.text('굴 꾸미기 별 1개! (오늘 1/3)'), findsOneWidget);
      expect(find.text('연속 성공 4판'), findsOneWidget);
      expect(find.text('다음 판 선물: 안전한 칸 2개'), findsOneWidget);
      expect(tester.takeException(), isNull);
      final next = tester.getRect(find.text('지도로'));
      expect(next.bottom, lessThan(s.height));
      await tester.tap(find.text('지도로'));
      await tester.pump(const Duration(milliseconds: 500));

      FailChoice? choice;
      showFailPopup(
        tester.element(find.byType(Scaffold)),
        canRevive: true,
        left: const {1: 1, 2: 1, 3: 1},
        total: 9,
        streak: 5,
      ).then((v) => choice = v);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('아깝다!'), findsOneWidget);
      expect(find.textContaining('연속 성공 5판도 지켜져요'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('하트 받고 이어 하기'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(choice, FailChoice.revive);

      final d = SaveService.instance.data;
      for (var i = 1; i <= 6; i++) {
        d.stageStars[i] = 3;
      }
      d.winStreak = 3;
      await tester.pumpWidget(const MaterialApp(home: StageMapScreen()));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('연속 성공 3판'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    });
  }
}
