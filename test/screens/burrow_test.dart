import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/ui/speech_bubble.dart' show keepWords;
import 'package:hello_marmot/screens/burrow_marmot.dart';
import 'package:hello_marmot/screens/burrow_screen.dart';
import 'package:hello_marmot/screens/lobby_screen.dart';
import 'package:hello_marmot/services/audio_service.dart';
import 'package:hello_marmot/services/burrow.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final save = SaveService.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AudioService.instance.disabled = true;
    await save.reset();
    await save.load();
  });

  void size(WidgetTester t, Size s) {
    t.view.physicalSize = s;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  void clearTo(int n, {int stars = 3}) => save.data.stageStars.addAll({for (var i = 1; i <= n; i++) i: stars});

  Future<void> close(WidgetTester t) => t.pumpWidget(const SizedBox());

  testWidgets('로비 입구: 스테이지 5를 깨기 전에는 잠겨 있다', (t) async {
    clearTo(4);
    await t.pumpWidget(const MaterialApp(home: LobbyScreen()));
    await t.pump();
    expect(find.text('스테이지 5를 깨면 열려요'), findsOneWidget);
    await t.tap(find.text('마멋 굴'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(BurrowScreen), findsNothing);
    await close(t);
  });

  for (final s in const [Size(390, 844), Size(360, 640), Size(320, 568), Size(430, 932)]) {
    testWidgets('로비 → 굴 화면이 넘치지 않고, 자리마다 가구가 보인다 $s', (t) async {
      size(t, s);
      clearTo(5, stars: 1);
      await t.pumpWidget(const MaterialApp(home: LobbyScreen()));
      await t.pump();
      await t.tap(find.text('마멋 굴'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(BurrowScreen), findsOneWidget);
      for (final slot in BurrowSlot.values) {
        await t.ensureVisible(find.text(slot.label));
        await t.pump();
        await t.tap(find.text(slot.label));
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        for (final i in slot.items) {
          expect(find.text(i.name), findsOneWidget);
        }
      }
      expect(t.takeException(), isNull);
      await close(t);
    });
  }

  testWidgets('미리 대어 보기는 별이 들지 않고, 놓기를 눌러야 산다', (t) async {
    size(t, const Size(390, 844));
    clearTo(5);
    await t.pumpWidget(const MaterialApp(home: BurrowScreen()));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('slot_bed')));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('짚 둥지'));
    await t.pump();
    expect(find.text('미리 보는 중'), findsOneWidget);
    expect(save.data.burrow.count, 0);
    // 비싼 것은 놓기 단추가 눌리지 않는다.
    await t.tap(find.text('구름 침대'));
    await t.pump();
    await t.tap(find.text('별 6개가 더 필요해요'));
    await t.pump();
    expect(save.data.burrow.count, 0);
    await t.tap(find.text('짚 둥지'));
    await t.pump();
    await t.tap(find.text('별 4개로 놓기'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 700));
    expect(save.data.burrow.at(BurrowSlot.bed)?.name, '짚 둥지');
    expect(save.data.spendableStars, 11);
    expect(find.text('미리 보는 중'), findsNothing);
    expect(find.text(keepWords('폭 파묻히고 싶어요.')), findsOneWidget);
    await close(t);
  });

  testWidgets('다섯 가지째 놓으면 작은 마멋이 이사 온다', (t) async {
    size(t, const Size(390, 844));
    clearTo(20);
    for (final id in ['frame_1', 'plant_1', 'bed_1', 'rug_1']) {
      await save.buyBurrowItem(burrowItems.firstWhere((i) => i.id == id));
    }
    await t.pumpWidget(const MaterialApp(home: BurrowScreen()));
    await t.pump();
    expect(find.byType(BurrowMarmot), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('slot_lamp')));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('등불'));
    await t.pump();
    await t.tap(find.text('별 5개로 놓기'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1400));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('새 식구가 왔어요!'), findsOneWidget);
    await t.tap(find.text('반가워요!'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(BurrowMarmot), findsNWidgets(2));
    await close(t);
  });

  testWidgets('마멋은 오래 두어도 방 안에서만 움직인다', (t) async {
    size(t, const Size(390, 844));
    clearTo(100);
    for (final i in burrowItems) {
      await save.buyBurrowItem(i);
    }
    await t.pumpWidget(const MaterialApp(home: BurrowScreen()));
    await t.pump();
    final xs = <double>{};
    for (var i = 0; i < 1500; i++) {
      await t.pump(const Duration(milliseconds: 110));
      for (final p in t.widgetList<AnimatedPositioned>(
        find.descendant(of: find.byType(BurrowMarmot), matching: find.byType(AnimatedPositioned)),
      )) {
        final x = p.left! + BurrowMarmot.frame / 2;
        expect(x, inInclusiveRange(60, 330));
        xs.add(x);
      }
    }
    expect(xs.length, greaterThan(20));
    expect(t.takeException(), isNull);
    await close(t);
  });
}
