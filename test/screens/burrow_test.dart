import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/ui/speech_bubble.dart' show keepWords;
import 'package:hello_marmot/art/marmot_acts.dart';
import 'package:hello_marmot/screens/burrow_dig.dart';
import 'package:hello_marmot/screens/burrow_effects.dart';
import 'package:hello_marmot/screens/burrow_fireflies.dart';
import 'package:hello_marmot/screens/burrow_marmot.dart';
import 'package:hello_marmot/screens/burrow_screen.dart';
import 'package:hello_marmot/screens/burrow_stamp.dart';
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

  void stamps(int n) => save.data.daily.stars.addAll({
    for (var i = 0; i < n; i++) '${2020 + i ~/ 28}-01-${(i % 28 + 1).toString().padLeft(2, '0')}': 1,
  });

  Future<void> close(WidgetTester t) => t.pumpWidget(const SizedBox());

  testWidgets('로비 입구: 스테이지 5를 깨기 전에는 잠겨 있다', (t) async {
    clearTo(4);
    await t.pumpWidget(const MaterialApp(home: LobbyScreen()));
    await t.pump();
    expect(find.text('5판 깨면 열려요'), findsOneWidget);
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
      for (final slot in BurrowRoom.living.slots) {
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
    await t.pump(const Duration(milliseconds: 300));
    await t.ensureVisible(find.text('짚 둥지'));
    await t.pump();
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

  /// 거실 열 자리를 채운다. [kitchen]이면 부엌까지, [garden]이면 부엌도 채우고 마당까지 연다.
  Future<void> fill({bool kitchen = false, bool garden = false}) async {
    clearTo(100);
    for (final s in BurrowRoom.living.slots) {
      await save.buyBurrowItem(s.items.first);
    }
    if (kitchen || garden) await save.openBurrowRoom(BurrowRoom.kitchen);
    if (!garden) return;
    for (final s in BurrowRoom.kitchen.slots) {
      await save.buyBurrowItem(s.items.first);
    }
    await save.openBurrowRoom(BurrowRoom.garden);
  }

  /// 굴길을 눌러 [room]까지 간다.
  Future<void> walkTo(WidgetTester t, BurrowRoom room) async {
    for (final r in BurrowRoom.values.where((r) => r.index > 0 && r.index <= room.index)) {
      await t.tap(find.byKey(ValueKey('tunnel_${r.name}')));
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 60));
      }
    }
  }

  for (final s in const [Size(390, 844), Size(320, 568)]) {
    testWidgets('부엌을 채우고 벽을 파내면 꽃 마당이 열리고, 다섯째 가구에 큰 마멋이 온다 $s', (t) async {
      size(t, s);
      await fill(kitchen: true);
      for (final slot in BurrowRoom.kitchen.slots) {
        await save.buyBurrowItem(slot.items.first);
      }
      await t.pumpWidget(const MaterialApp(home: BurrowScreen()));
      await t.pump(const Duration(milliseconds: 800));
      await walkTo(t, BurrowRoom.kitchen);
      await t.pump(const Duration(milliseconds: 800));
      final before = save.data.spendableStars;
      await t.tap(find.byKey(const ValueKey('crack_garden')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.textContaining('햇빛이 새어'), findsOneWidget);
      await t.tap(find.text('별 40개로 파내기'));
      final holes = <String>{};
      for (var i = 0; i < 100; i++) {
        await t.pump(const Duration(milliseconds: 100));
        for (final m in t.widgetList<Image>(
          find.descendant(of: find.byType(BurrowDigScreen), matching: find.byType(Image)),
        )) {
          holes.add((m.image as AssetImage).assetName.split('/').last);
        }
      }
      expect(find.byType(BurrowDigScreen), findsNothing);
      expect(holes, containsAll(['dig_1.webp', 'dig_4.webp', 'gdig_5.webp']));
      expect(holes, isNot(contains('dig_5.webp')));
      expect(save.data.spendableStars, before - 40);
      expect(find.text('꽃 마당'), findsOneWidget);
      expect(find.byType(BurrowMarmot), findsOneWidget);
      for (final slot in BurrowRoom.garden.slots) {
        await t.ensureVisible(find.text(slot.label));
        await t.pump();
        await t.tap(find.text(slot.label));
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        for (final i in slot.items) {
          expect(find.text(i.name), findsOneWidget);
        }
      }
      for (final id in ['gbed_1', 'fence_1', 'gsky_1', 'swing_1']) {
        await save.buyBurrowItem(burrowItems.firstWhere((i) => i.id == id));
      }
      await t.pump();
      expect(find.text('마당에 1가지 더 놓으면 큰 마멋이 와요'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('slot_pond')));
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.text('빗물 웅덩이'));
      await t.pump();
      await t.tap(find.text('별 10개로 놓기'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 1400));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('큰 마멋이 마당에'), findsOneWidget);
      await t.tap(find.text('반가워요!'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(BurrowMarmot), findsNWidgets(2));
      expect(find.byKey(const ValueKey('tunnel_kitchen')), findsOneWidget);
      expect(t.takeException(), isNull);
      await close(t);
    });
  }

  for (final s in const [Size(390, 844), Size(360, 640), Size(320, 568), Size(430, 932)]) {
    testWidgets('금이 간 벽을 파내면 부엌이 열리고, 옆으로 밀어 오간다 $s', (t) async {
      size(t, s);
      await fill();
      final before = save.data.spendableStars;
      await t.pumpWidget(const MaterialApp(home: BurrowScreen()));
      await t.pump(const Duration(milliseconds: 800));
      expect(find.byKey(const ValueKey('tunnel_kitchen')), findsNothing);
      await t.tap(find.byKey(const ValueKey('crack_kitchen')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await t.tap(find.text('별 20개로 파내기'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byType(BurrowDigScreen), findsOneWidget);
      expect(save.data.spendableStars, before - 20);
      for (var i = 0; i < 90; i++) {
        await t.pump(const Duration(milliseconds: 100));
        expect(t.takeException(), isNull);
      }
      expect(find.byType(BurrowDigScreen), findsNothing);
      expect(find.text('부엌'), findsOneWidget);
      for (final slot in BurrowRoom.kitchen.slots) {
        await t.ensureVisible(find.text(slot.label));
        await t.pump();
        await t.tap(find.text(slot.label));
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        for (final i in slot.items) {
          expect(find.text(i.name), findsOneWidget);
        }
      }
      await t.fling(find.byType(PageView), const Offset(250, 0), 1200);
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 60));
      }
      expect(find.text('거실'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('tunnel_kitchen')));
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 60));
      }
      expect(find.text('부엌'), findsOneWidget);
      expect(t.takeException(), isNull);
      await close(t);
    });
  }

  testWidgets('파내는 장면은 누르면 건너뛴다', (t) async {
    size(t, const Size(390, 844));
    await fill();
    await t.pumpWidget(const MaterialApp(home: BurrowScreen()));
    await t.pump(const Duration(milliseconds: 800));
    await t.tap(find.byKey(const ValueKey('crack_kitchen')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.text('별 20개로 파내기'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.byType(BurrowDigScreen));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(BurrowDigScreen), findsNothing);
    expect(find.text('부엌'), findsOneWidget);
    await close(t);
  });

  testWidgets('부엌 마멋은 굽고 나르고 먹으며, 오래 두어도 방 안에서만 움직인다', (t) async {
    size(t, const Size(390, 844));
    await fill(kitchen: true);
    save.data.bonus.total = 400; // 스테이지 별만으로는 두 방을 다 못 채운다
    for (final i in burrowItems) {
      await save.buyBurrowItem(i);
    }
    await t.pumpWidget(const MaterialApp(home: BurrowScreen()));
    await t.pump();
    await t.tap(find.byKey(const ValueKey('tunnel_kitchen')));
    final frames = <String>{};
    for (var i = 0; i < 2000; i++) {
      await t.pump(const Duration(milliseconds: 90));
      if (i < 12) continue; // 넘어가는 동안은 두 방이 함께 있다
      expect(find.byType(BurrowMarmot), findsNWidgets(2));
      for (final p in t.widgetList<AnimatedPositioned>(
        find.descendant(of: find.byType(BurrowMarmot), matching: find.byType(AnimatedPositioned)),
      )) {
        expect(p.left! + BurrowMarmot.frame / 2, inInclusiveRange(56, 334));
      }
      for (final m in t.widgetList<Image>(
        find.descendant(of: find.byType(BurrowMarmot), matching: find.byType(Image)),
      )) {
        if (m.image case final AssetImage a) frames.add(a.assetName.split('/').last.replaceAll('.webp', ''));
      }
    }
    for (final f in MarmotActs.kitchenFrames) {
      expect(frames, contains('m_medium_$f'));
    }
    expect(t.takeException(), isNull);
    await close(t);
  });

  for (final s in const [Size(390, 844), Size(320, 568)]) {
    testWidgets('반딧불 유리등: 대어 보면 반딧불이가 날고, 다른 조명으로 바꾸면 사라진다 $s', (t) async {
      size(t, s);
      clearTo(20);
      await t.pumpWidget(const MaterialApp(home: BurrowScreen()));
      await t.pump();
      expect(find.byType(Fireflies), findsNothing);
      await t.tap(find.byKey(const ValueKey('slot_lamp')));
      await t.pump(const Duration(milliseconds: 400));
      await t.ensureVisible(find.text('반딧불 유리등'));
      await t.pump();
      await t.tap(find.text('반딧불 유리등'));
      await t.pump();
      expect(find.byType(Fireflies), findsOneWidget);
      expect(save.data.burrow.count, 0);
      await t.tap(find.text('별 22개로 놓기'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 700));
      expect(save.data.burrow.at(BurrowSlot.lamp)?.id, 'lamp_4');
      expect(save.data.spendableStars, 38);
      // 한 바퀴(24초) 내내 방 안에서만 난다.
      for (var i = 0; i < 250; i++) {
        await t.pump(const Duration(milliseconds: 100));
        for (final p in t.widgetList<Positioned>(
          find.descendant(of: find.byType(Fireflies), matching: find.byType(Positioned)),
        )) {
          expect(p.left! + p.width! / 2, inInclusiveRange(40, 350));
          expect(p.top! + p.height! / 2, inInclusiveRange(50, 400));
        }
      }
      await t.ensureVisible(find.text('등불'));
      await t.pump();
      await t.tap(find.text('등불'));
      await t.pump();
      expect(find.byType(Fireflies), findsNothing);
      expect(t.takeException(), isNull);
      await close(t);
    });
  }

  for (final (id, size_) in const [
    ('window_4', Size(390, 844)),
    ('shelf_4', Size(320, 568)),
    ('table_4', Size(390, 844)),
    ('stove_4', Size(320, 568)),
    ('gsky_4', Size(390, 844)),
    ('pond_4', Size(320, 568)),
    ('swing_4', Size(390, 844)),
    ('gbed_4', Size(320, 568)),
  ]) {
    testWidgets('움직이는 가구 $id: 대어 보면 효과가 돌고, 쓰는 그림이 모두 미리 읽는 목록에 있다', (t) async {
      size(t, size_);
      final item = burrowItems.firstWhere((i) => i.id == id);
      await fill(kitchen: item.slot.room == BurrowRoom.kitchen, garden: item.slot.room == BurrowRoom.garden);
      final before = save.data.spendableStars;
      await t.pumpWidget(const MaterialApp(home: BurrowScreen()));
      await t.pump();
      await walkTo(t, item.slot.room);
      expect(find.byType(ItemEffect), findsNothing);
      await t.tap(find.byKey(ValueKey('slot_${item.slot.name}')));
      await t.pump(const Duration(milliseconds: 400));
      await t.ensureVisible(find.text(item.name));
      await t.pump();
      await t.tap(find.text(item.name));
      await t.pump();
      expect(find.byType(ItemEffect), findsOneWidget);
      expect(save.data.spendableStars, before, reason: '대어 보기는 별이 들지 않는다');
      await t.tap(find.text('별 ${item.price}개로 놓기'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 700));
      expect(save.data.burrow.at(item.slot), item);
      expect(save.data.spendableStars, before - item.price);
      final seen = <String>{};
      for (var i = 0; i < 500; i++) {
        await t.pump(const Duration(milliseconds: 50));
        for (final m in t.widgetList<Image>(
          find.descendant(of: find.byType(ItemEffect), matching: find.byType(Image)),
        )) {
          seen.add((m.image as AssetImage).assetName);
        }
      }
      expect(seen, ItemEffect.frames(item).toSet());
      expect(t.takeException(), isNull);
      await close(t);
    });
  }

  for (final s in const [Size(390, 844), Size(320, 568)]) {
    for (final item in stampItems) {
      testWidgets('도장 가구 ${item.id}: 모자라면 몇 개인지 알리고, 모이면 도장으로 산다 $s', (t) async {
        size(t, s);
        final kitchen = item.slot.room == BurrowRoom.kitchen;
        await fill(kitchen: kitchen);
        // 다음 도장 가구가 이것이 되도록 더 싼 것은 이미 샀다고 둔다.
        final had = stampItems.where((i) => i.stamps < item.stamps);
        save.data.burrow.owned.addAll(had.map((i) => i.id));
        final used = had.fold(0, (a, i) => a + i.stamps);
        stamps(used + item.stamps - 2);
        final stars = save.data.spendableStars;
        await t.pumpWidget(const MaterialApp(home: BurrowScreen()));
        await t.pump();
        // 가진 도장을 누르면 그 가구가 있는 방과 자리로 가서 대어 보여 준다.
        await t.tap(find.byType(StampPill));
        for (var i = 0; i < 14; i++) {
          await t.pump(const Duration(milliseconds: 60));
        }
        expect(find.byType(RoyalCard), findsOneWidget);
        expect(find.text(item.name), findsOneWidget);
        expect(find.text('미리 보는 중'), findsOneWidget);
        expect(find.byType(ItemEffect), findsOneWidget);
        await t.tap(find.text('도장 2개가 더 필요해요'));
        await t.pump();
        expect(save.data.burrow.has(item), isFalse);
        stamps(used + item.stamps);
        await save.setTutorialDone(true); // 화면을 새로 그리게
        await t.pump();
        final before = save.data.spendableStars;
        await t.tap(find.text('도장 ${item.stamps}개로 놓기'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 700));
        expect(save.data.burrow.at(item.slot), item);
        expect((save.data.spendableStamps, save.data.spendableStars), (0, before));
        expect(before, stars + 2, reason: '도장 두 개를 더 찍은 판의 별만 늘었다');
        expect(find.text('놓았어요'), findsOneWidget);
        final seen = <String>{};
        for (var i = 0; i < 500; i++) {
          await t.pump(const Duration(milliseconds: 50));
          for (final m in t.widgetList<Image>(
            find.descendant(of: find.byType(ItemEffect), matching: find.byType(Image)),
          )) {
            seen.add((m.image as AssetImage).assetName);
          }
        }
        expect(seen, ItemEffect.frames(item).toSet());
        expect(t.takeException(), isNull);
        await close(t);
      });
    }
  }

  testWidgets('거실을 별로 다 채운 뒤 도장 가구를 사도 완성 축하가 다시 나오지 않는다', (t) async {
    size(t, const Size(390, 844));
    clearTo(5);
    save.data.burrow.owned.addAll(starItems.where((i) => i.slot.room == BurrowRoom.living).map((i) => i.id));
    stamps(5);
    await t.pumpWidget(const MaterialApp(home: BurrowScreen()));
    await t.pump();
    expect(find.text('34/34'), findsOneWidget);
    await t.tap(find.byType(StampPill));
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.text('도장 5개로 놓기'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 1500));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('꾸미기 완성'), findsNothing);
    expect(find.text('34/34'), findsOneWidget);
    await close(t);
  });

  for (final id in ['table_4', 'bed_4']) {
    testWidgets('애니메이션을 끈 기기에서는 움직이는 가구가 한 장면으로 멈춰 있다 $id', (t) async {
      size(t, const Size(390, 844));
      clearTo(100);
      stamps(20);
      final item = burrowItems.firstWhere((i) => i.id == id);
      await save.buyBurrowItem(item);
      await t.pumpWidget(
        const MaterialApp(home: MediaQuery(data: MediaQueryData(disableAnimations: true), child: BurrowScreen())),
      );
      await t.pump();
      List<String> now() => [
        for (final m in t.widgetList<Image>(find.descendant(of: find.byType(ItemEffect), matching: find.byType(Image))))
          (m.image as AssetImage).assetName,
      ];
      final first = now();
      expect(first, isNotEmpty);
      await t.pump(const Duration(milliseconds: 730));
      expect(now(), first);
      await close(t);
    });

    testWidgets('마멋은 오래 두어도 방 안에서만 움직인다', (t) async {
      size(t, const Size(390, 844));
      clearTo(100);
      save.data.bonus.total = 200; // 움직이는 가구까지 모두 놓는다
      stamps(50);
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
}
