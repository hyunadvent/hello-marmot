// 아트 에셋 점검: flutter test tools/art/art_assets_check_test.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/art/art_assets.dart';
import 'package:hello_marmot/art/marmot_sprite.dart';
import 'package:hello_marmot/art/sound_assets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('그림 상수 경로가 모두 번들에 있다', () async {
    final paths = {
      ...ArtAssets.all,
      for (final s in MarmotSize.values)
        for (final p in MarmotPose.values) ArtAssets.marmot(s, p),
      for (final s in MarmotSize.values)
        for (final m in PeekMood.values) ArtAssets.peek(s, m),
      for (final s in MarmotSize.values)
        for (var i = 0; i < ArtAssets.walkFrames; i++) ArtAssets.walk(s, i),
      for (var n = 1; n <= 3; n++) ArtAssets.rice(n),
    };
    for (final p in paths) {
      final data = await rootBundle.load(p);
      expect(data.lengthInBytes, greaterThan(100), reason: p);
    }
  });

  test('소리 상수 경로가 모두 번들에 있다', () async {
    for (final p in SoundAssets.all) {
      final data = await rootBundle.load(SoundAssets.full(p));
      expect(data.lengthInBytes, greaterThan(1000), reason: p);
    }
  });

  testWidgets('MarmotSprite 가 모든 덩치·포즈를 그린다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Wrap(
          children: [
            for (final s in MarmotSize.values)
              for (final p in MarmotPose.values) MarmotSprite(size: s, pose: p, height: 60),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(MarmotSprite), findsNWidgets(MarmotSize.values.length * MarmotPose.values.length));
    final box = tester.getSize(find.byType(MarmotSprite).first);
    expect(box.height, 60);
    expect(box.width, closeTo(60 * ArtAssets.marmotAspect(MarmotPose.idle), 0.01));
    expect(tester.takeException(), isNull);
  });
}
