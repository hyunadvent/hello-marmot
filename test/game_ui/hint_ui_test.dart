import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/art/art_assets.dart';
import 'package:hello_marmot/game/engine/engine.dart';
import 'package:hello_marmot/game/game_contract.dart';
import 'package:hello_marmot/game/ui/board_view.dart';
import 'package:hello_marmot/game/ui/game_controller.dart';
import 'package:hello_marmot/game/ui/game_screen.dart';
import 'package:hello_marmot/game/ui/hud.dart';
import 'package:hello_marmot/services/audio_service.dart';
import 'package:hello_marmot/services/board_save.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:hello_marmot/tutorial/tutorial_script.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AudioService.instance.disabled = true;
    await SaveService.instance.reset();
    await BoardSave.instance.clear();
  });

  testWidgets('힌트 단추의 별은 힌트를 보면 사라지고, 되돌리기 단추는 없다. 껐다 켜도 힌트를 본 것이 남는다', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    Future<void> open() async {
      await t.pumpWidget(
        MaterialApp(
          home: GameScreen(key: UniqueKey(), launch: const StageLaunch(2), timing: PlaybackTiming.instant),
        ),
      );
      await t.pump(const Duration(seconds: 1));
    }

    final star = find.descendant(
      of: find.byType(BottomHud),
      matching: find.byWidgetPredicate(
        (w) => w is Image && w.image is AssetImage && (w.image as AssetImage).assetName == ArtAssets.starFull,
      ),
    );
    await open();
    expect(find.text('되돌리기'), findsNothing);
    expect(star, findsOneWidget);
    await t.tap(find.byKey(ValueKey(stagePuzzle(2).start)));
    await t.pump(const Duration(milliseconds: 600));
    expect(SaveService.instance.data.skill.starts, {'2': 1});
    await t.tap(find.bySemanticsLabel(RegExp('^힌트, ')));
    await t.pump(const Duration(milliseconds: 100));
    expect(star, findsNothing);
    // 가리키는 칸 하나와 근거 숫자들이 함께 반짝인다.
    final c = t.widget<BottomHud>(find.byType(BottomHud)).controller;
    expect(c.hint!.sources, isNotEmpty);
    expect(find.byType(PulseRing), findsNWidgets(1 + c.hint!.sources.length));
    expect(cellLabel(c, c.hint!.sources.first), contains('힌트의 근거 숫자'));
    await open();
    expect(star, findsNothing);
    expect(SaveService.instance.data.skill.starts, {'2': 1}, reason: '이어서 하면 같은 시도');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('튜토리얼 말은 모두 "해요"이고, 한두 글자만 남는 줄이 없다', (t) async {
    await (FontLoader('Jua')..addFont(rootBundle.load('assets/fonts/Jua-Regular.ttf'))).load();
    for (var step = 1; step <= 3; step++) {
      for (final line in tutorialScript(step)) {
        // 390 너비 말풍선에서 글이 놓이는 폭.
        for (final part in line.text.split('\n')) {
          final p = TextPainter(
            text: TextSpan(text: part, style: const TextStyle(fontFamily: 'Jua', fontSize: 15.5)),
            textDirection: TextDirection.ltr,
          )..layout();
          expect(p.width, lessThan(232), reason: part);
        }
        expect(RegExp(r'(요|끝|까)[!.?]$').hasMatch(line.text) || line.text.endsWith('개!'), isTrue, reason: line.text);
      }
    }
  });
}
