import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/screens/burrow_screen.dart';
import 'package:hello_marmot/screens/friend_treat.dart';
import 'package:hello_marmot/services/audio_service.dart';
import 'package:hello_marmot/services/friends.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final save = SaveService.instance;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AudioService.instance.disabled = true;
    await save.reset();
    await save.load();
    save.data.stageStars.addAll({for (var i = 1; i <= 5; i++) i: 3});
  });

  Future<void> run(WidgetTester t, int ms) async {
    for (var i = 0; i < ms; i += 50) {
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> open(WidgetTester t, Size s) async {
    t.view.physicalSize = s;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: BurrowScreen()));
    await run(t, 100);
  }

  bool shows(WidgetTester t, String path) =>
      t.widgetList<Image>(find.byType(Image)).any((i) => i.image is AssetImage && (i.image as AssetImage).assetName == path);

  testWidgets('만난 친구가 없으면 간식 단추가 없다', (t) async {
    await open(t, const Size(390, 844));
    expect(find.byType(TreatPill), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  for (final s in const [Size(390, 844), Size(320, 568)]) {
    testWidgets('간식을 주면 먹는 장면이 돌고 별이 줄며 하트가 찬다 $s', (t) async {
      save.data.friends.met.add(MarmotFriend.berry);
      await open(t, s);
      final before = save.data.spendableStars;
      await t.tap(find.byType(TreatPill));
      await run(t, 400);
      expect(find.textContaining('살 별은 남아요'), findsOneWidget);
      await t.tap(find.text('별 5개로 간식 주기'));
      await run(t, 100);
      expect(shows(t, MarmotFriend.berry.eat(0)), isTrue);
      // 먹는 동안 또 눌러도 한 번만 준다.
      await t.tap(find.text('별 5개로 간식 주기'));
      await run(t, 700);
      expect(shows(t, MarmotFriend.berry.eat(1)) || shows(t, MarmotFriend.berry.eat(2)), isTrue);
      expect(t.widget<BondHearts>(find.byType(BondHearts)).bond, Bond.stranger);
      await run(t, 2000);
      expect(shows(t, MarmotFriend.berry.eat(5)), isTrue);
      expect(save.data.spendableStars, before - 5);
      expect(t.widget<BondHearts>(find.byType(BondHearts)).bond, Bond.hello);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('단짝은 춤추고 하트를 내밀며, 별이 모자라면 줄 수 없다', (t) async {
    save.data.friends.met.addAll([MarmotFriend.king, MarmotFriend.bee]);
    save.data.friends.treats.addAll({MarmotFriend.king: 9, MarmotFriend.bee: 9});
    save.data.bonus.total = 82; // 스테이지 별 15 + 82 - 쓴 별 90 = 7
    await open(t, const Size(390, 844));
    await t.tap(find.byType(TreatPill));
    await run(t, 400);
    final first = find.text('임금님').evaluate().isNotEmpty ? MarmotFriend.king : MarmotFriend.bee;
    await t.tap(find.byTooltip('다음 친구'));
    await run(t, 100);
    final f = first == MarmotFriend.king ? MarmotFriend.bee : MarmotFriend.king;
    expect(find.text(f.label), findsOneWidget);
    expect(find.textContaining('까지 별'), findsOneWidget);
    await t.tap(find.text('별 5개로 간식 주기'));
    final seen = <String>{};
    for (var i = 0; i < 160; i++) {
      await t.pump(const Duration(milliseconds: 50));
      seen.addAll([for (final p in [f.dance(0), f.dance(2), f.heart(1)]) if (shows(t, p)) p]);
    }
    expect(seen, hasLength(3));
    expect(find.text('별 3개가 더 필요해요'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });
}
