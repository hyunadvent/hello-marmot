import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/app/app_constants.dart';
import 'package:hello_marmot/app/format.dart';
import 'package:hello_marmot/app/theme.dart';
import 'package:hello_marmot/app/widgets/widgets.dart';
import 'package:hello_marmot/screens/lobby_screen.dart';
import 'package:hello_marmot/services/audio_service.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 작은 휴대폰에서 긴 이름·큰 수가 넘치거나 읽을 수 없게 작아지지 않는지 실제 글꼴로 본다.
void main() {
  setUpAll(() async {
    await (FontLoader('Jua')..addFont(rootBundle.load('assets/fonts/Jua-Regular.ttf'))).load();
  });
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

  for (final s in const [Size(320, 568), Size(360, 640), Size(390, 844)]) {
    testWidgets('로비: 긴 이름은 읽히는 크기로, 도감의 큰 수는 넘치지 않게 $s', (t) async {
      size(t, s);
      final d = SaveService.instance.data;
      d.playerName = '여덟글자마멋이름';
      d.exp = 12340;
      d.dex.addAll({1: 12345, 2: 999, 3: 30});
      for (var i = 1; i <= 100; i++) {
        d.stageStars[i] = 3;
      }
      await t.pumpWidget(MaterialApp(theme: buildAppTheme(), home: const LobbyScreen()));
      await t.pump(const Duration(milliseconds: 800));
      expect(t.getRect(find.text('여덟글자마멋이름')).height, greaterThan(10));
      await t.tap(find.text('도감'));
      await t.pump(const Duration(milliseconds: 300));
      await t.dragUntilVisible(find.text('먹인 수 12,345'), find.byType(ListView), const Offset(0, -80));
      expect(find.text('먹인 수 12,345'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 3));
    });

    testWidgets('팝업은 위아래로 노치와 토스 버튼 줄을 비켜난다 $s', (t) async {
      size(t, s);
      t.view.padding = const FakeViewPadding(top: 68, bottom: 20);
      t.view.viewPadding = const FakeViewPadding(top: 68, bottom: 20);
      await t.pumpWidget(MaterialApp(theme: buildAppTheme(), home: const Scaffold()));
      showMarmotPopup<void>(
        t.element(find.byType(Scaffold)),
        title: '제목',
        child: const SizedBox(height: 900, width: 100),
        actions: (_) => [PrimaryButton(label: '확인', onPressed: () {})],
      );
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(t.getRect(find.byType(WoodRibbon)).top, greaterThanOrEqualTo(68));
      expect(t.getRect(find.byType(PrimaryButton)).bottom, lessThanOrEqualTo(s.height - 20));
      expect(t.takeException(), isNull);
    });
  }

  test('쉼표 넣은 수와 화면의 버전', () {
    expect([0, 999, 1000, -1235, 1234567].map(formatNumber), ['0', '999', '1,000', '-1,235', '1,234,567']);
    expect(File('pubspec.yaml').readAsStringSync(), contains('version: ${AppConstants.version}'));
  });
}
