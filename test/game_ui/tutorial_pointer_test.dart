import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/engine/engine.dart';
import 'package:hello_marmot/game/game_contract.dart';
import 'package:hello_marmot/game/ui/game_art.dart';
import 'package:hello_marmot/game/ui/game_controller.dart';
import 'package:hello_marmot/game/ui/game_screen.dart';
import 'package:hello_marmot/game/ui/speech_bubble.dart';
import 'package:hello_marmot/services/audio_service.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AudioService.instance.disabled = true;
    await SaveService.instance.reset();
  });

  for (final size in const [Size(390, 844), Size(320, 568)]) {
    testWidgets('튜토리얼 2: 손가락이 설명 중인 쌀과자 수를 가리지 않는다 $size', (t) async {
      await t.binding.setSurfaceSize(size);
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(
        const MaterialApp(home: GameScreen(launch: TutorialLaunch(2), timing: PlaybackTiming.instant)),
      );
      await t.pump(const Duration(seconds: 1));
      await t.tap(find.text('다음'));
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(find.byKey(ValueKey(tutorialDef(2).toPuzzle().start)));
      await t.pump(const Duration(milliseconds: 600));
      expect(find.text(keepWords('위의 주머니는 숨은 마멋에게\n아직 줄 쌀과자 수예요. 지금은 3개!')), findsOneWidget);
      final paw = find.byWidgetPredicate(
        (w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == GameArt.pawArm,
      );
      final count = find.textContaining('3').evaluate().map((e) => t.getRect(find.byWidget(e.widget)));
      // 통통 튀는 내내 위쪽 표시줄의 글자와 겹치지 않는다.
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 160));
        for (final r in count.where((r) => r.bottom < 60)) {
          expect(t.getRect(paw).overlaps(r), isFalse, reason: '$r');
        }
      }
      expect(count.where((r) => r.bottom < 60), isNotEmpty);
      await t.pumpWidget(const SizedBox());
    });
  }
}
