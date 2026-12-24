import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/app/widgets/widgets.dart';
import 'package:hello_marmot/game/game_contract.dart';
import 'package:hello_marmot/game/ui/game_screen.dart';
import 'package:hello_marmot/screens/burrow_screen.dart';
import 'package:hello_marmot/screens/daily_screen.dart';
import 'package:hello_marmot/screens/lobby_screen.dart';
import 'package:hello_marmot/screens/settings_screen.dart';
import 'package:hello_marmot/screens/stage_map_screen.dart';
import 'package:hello_marmot/screens/title_screen.dart';
import 'package:hello_marmot/services/audio_service.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 토스 안에서는 상태바 + 더보기·닫기 버튼 줄(44)만큼 위가 줄어든다. 그래도 모든 화면이 넘치지 않아야 한다.
void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AudioService.instance.disabled = true;
    await SaveService.instance.reset();
    await SaveService.instance.load();
    SaveService.instance.data.tutorialDone = true;
    SaveService.instance.data.playerName = '여덟글자마멋이름';
    for (var i = 1; i <= 60; i++) {
      SaveService.instance.data.stageStars[i] = 3;
    }
  });

  for (final (size, top, bottom) in const [
    (Size(360, 640), 24.0 + 44, 0.0),
    (Size(375, 667), 20.0 + 44, 0.0),
    (Size(393, 852), 59.0 + 44, 34.0),
  ]) {
    final screens = <String, Widget Function()>{
      '타이틀': () => const TitleScreen(),
      '로비': () => const LobbyScreen(),
      '지도': () => const StageMapScreen(),
      '설정': () => const SettingsScreen(),
      '오늘의 마멋': () => const DailyScreen(),
      '마멋 굴': () => const BurrowScreen(),
      for (final s in const [1, 5, 20, 21, 40, 60, 80, 100]) '스테이지 $s': () => GameScreen(launch: StageLaunch(s)),
      for (final s in const [1, 2, 3]) '튜토리얼 $s': () => GameScreen(launch: TutorialLaunch(s)),
    };
    for (final e in screens.entries) {
      testWidgets('${e.key}: 토스 여백에서 넘치지 않고 위 버튼 줄을 비워 둔다 $size', (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = size;
        t.view.padding = FakeViewPadding(top: top, bottom: bottom);
        t.view.viewPadding = FakeViewPadding(top: top, bottom: bottom);
        addTearDown(t.view.reset);
        await t.pumpWidget(MaterialApp(builder: (_, c) => PhoneFrame(child: c!), home: e.value()));
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
        expect(t.takeException(), isNull);
        for (final f in find.byType(GestureDetector).hitTestable().evaluate()) {
          final r = t.getRect(find.byElementPredicate((x) => x == f));
          // 화면 전체를 덮는 누름 판은 버튼이 아니다.
          if (r.width > size.width * .9) continue;
          expect(r.top, greaterThanOrEqualTo(top), reason: '${f.widget} 가 토스 버튼 줄에 걸쳐요');
        }
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 5));
      });
    }
  }
}
