import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/app/app_constants.dart';
import 'package:hello_marmot/art/art_assets.dart';
import 'package:hello_marmot/art/marmot_acts.dart';
import 'package:hello_marmot/game/game_contract.dart';
import 'package:hello_marmot/screens/burrow_effects.dart';
import 'package:hello_marmot/screens/burrow_marmot.dart';
import 'package:hello_marmot/services/burrow.dart';
import 'package:hello_marmot/services/next_goal.dart';
import 'package:hello_marmot/services/save_models.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

BurrowItem _i(String id) => burrowItems.firstWhere((i) => i.id == id);

void main() {
  final save = SaveService.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await save.reset();
    await save.load();
  });

  test('자리마다 별 가구 세 가지(움직이는 가구가 있으면 네 가지), 뒤로 갈수록 비싸고, 방마다 합한 값이 정한 대로다', () {
    expect({for (final i in burrowItems) i.id}.length, burrowItems.length);
    for (final s in BurrowSlot.values) {
      final stars = [
        for (final i in s.items)
          if (!i.isStamp) i,
      ];
      final p = [for (final i in stars) i.price];
      expect(
        [
          for (final i in s.items)
            if (!i.moving) i,
        ].length,
        3,
        reason: s.label,
      );
      expect(s.items.indexWhere((i) => i.moving), anyOf(-1, 3), reason: '움직이는 가구는 맨 뒤 ${s.label}');
      expect(p, [...p]..sort(), reason: s.label);
      expect(p.toSet().length, p.length, reason: s.label);
    }
    int sum(BurrowRoom r) => burrowItems.where((i) => i.slot.room == r && !i.moving).fold(0, (a, i) => a + i.price);
    expect(BurrowRoom.living.slots.length, 10);
    expect(BurrowRoom.kitchen.slots.length, 8);
    expect(sum(BurrowRoom.living), AppConstants.stageCount * 3);
    expect(sum(BurrowRoom.kitchen) + BurrowRoom.kitchen.cost, 150);
    int all(BurrowRoom r) => r.cost + r.slots.expand((s) => s.items).fold(0, (a, i) => a + i.price);
    expect(BurrowRoom.garden.slots.length, 8);
    expect((all(BurrowRoom.living) + all(BurrowRoom.kitchen), all(BurrowRoom.garden)), (608, 608));
    expect(
      {
        for (final i in starItems)
          if (i.moving) i.id: i.price,
      },
      {
        ...{'lamp_4': 22, 'window_4': 28, 'shelf_4': 32, 'stove_4': 36, 'table_4': 40},
        ...{'gbed_4': 34, 'gsky_4': 36, 'swing_4': 40, 'pond_4': 42},
      },
    );
  });

  test('그림이 모두 있다(배율 세 가지)', () {
    final all = [
      for (final i in burrowItems) ...[i.asset, i.card],
      for (final i in burrowItems) ...ItemEffect.frames(i),
      for (final n in [
        'dirt', 'grass_edge', 'rim', 'wall_0', 'floor_0', 'tunnel', 'crack', 'snack', 'dig_bg', 'gwall_0', 'gfloor_0', 'gdig_5', //
        for (var k = 1; k <= 5; k++) 'dig_$k',
        for (var k = 0; k < 3; k++) 'clod_$k',
      ])
        'assets/images/burrow/$n.webp',
      for (final w in [1, 2, 3])
        for (final f in ArtAssets.fedFrames)
          if (f != 'place') BurrowMarmot.asset(w, f),
      for (final w in [1, 2, 3])
        for (final f in MarmotActs.kitchenFrames) BurrowMarmot.asset(w, f),
      for (final f in MarmotActs.digFrames) BurrowMarmot.asset(2, f),
    ];
    for (final p in all) {
      expect(File(p).existsSync(), isTrue, reason: p);
      // 흙벽(dirt)은 처음부터 두 배까지만 있다.
      for (final x in ['2.0x', if (!p.endsWith('/dirt.webp')) '3.0x']) {
        expect(File(p.replaceFirst('burrow/', 'burrow/$x/')).existsSync(), isTrue, reason: '$x $p');
      }
    }
  });

  test('별로 사면 쓸 수 있는 별만 줄고 모은 별은 그대로, 저장해도 남는다', () async {
    save.data.stageStars.addAll({1: 3, 2: 3, 3: 2});
    save.data.daily.stars['2026-12-20'] = 2;
    expect((save.data.totalStars, save.data.spendableStars), (8, 10));
    expect(await save.buyBurrowItem(_i('bed_1')), isTrue);
    expect((save.data.totalStars, save.data.spendableStars), (8, 6));
    expect(save.data.burrow.at(BurrowSlot.bed), _i('bed_1'));
    expect(await save.buyBurrowItem(_i('bed_1')), isFalse, reason: '두 번 사지 않는다');
    expect(await save.buyBurrowItem(_i('bed_2')), isFalse, reason: '별이 모자라다');
    expect(await save.buyBurrowItem(_i('wall_1')), isTrue);
    expect(save.data.spendableStars, 0);
    await save.load();
    expect((save.data.burrow.count, save.data.spendableStars), (2, 0));
    expect(save.data.burrow.at(BurrowSlot.wall), _i('wall_1'));
  });

  test('가진 가구만 바꿔 놓을 수 있고 별이 들지 않는다', () async {
    save.data.stageStars.addAll({for (var s = 1; s <= 10; s++) s: 3});
    await save.buyBurrowItem(_i('bed_1'));
    await save.buyBurrowItem(_i('bed_2'));
    final left = save.data.spendableStars;
    await save.placeBurrowItem(_i('bed_1'));
    expect(save.data.burrow.at(BurrowSlot.bed), _i('bed_1'));
    await save.placeBurrowItem(_i('bed_3'));
    expect(save.data.burrow.at(BurrowSlot.bed), _i('bed_1'));
    expect(save.data.spendableStars, left);
  });

  test('가구가 늘면 작은 마멋과 큰 마멋이 이사 온다', () {
    BurrowData n(int k) => BurrowData(owned: {for (final i in burrowItems.take(k)) i.id});
    expect(n(0).residentsIn(BurrowRoom.living), [2]);
    expect(n(BurrowData.smallMovesInAt).residentsIn(BurrowRoom.living), [2, 1]);
    expect(n(BurrowData.largeMovesInAt).residentsIn(BurrowRoom.living), [2, 1, 3]);
    expect(n(34).residentsIn(BurrowRoom.kitchen), isEmpty);
    expect(n(34).complete, isFalse, reason: '부엌이 남았다');
    expect(n(34).cheapest, isNull, reason: '닫힌 방의 가구는 살 수 없다');
  });

  test('부엌이 열리면 마멋이 방마다 나뉘어 지낸다', () {
    BurrowData n(int living, int kitchen) => BurrowData(
      rooms: {BurrowRoom.kitchen.name},
      owned: {
        for (final i in burrowItems.where((i) => i.slot.room == BurrowRoom.living).take(living)) i.id,
        for (final i in burrowItems.where((i) => i.slot.room == BurrowRoom.kitchen).take(kitchen)) i.id,
      },
    );
    expect(n(10, 0).residentsIn(BurrowRoom.living), [1]);
    expect(n(10, 0).residentsIn(BurrowRoom.kitchen), [2]);
    expect(n(12, 0).residentsIn(BurrowRoom.living), [1, 3]);
    expect(n(12, BurrowData.babyMovesInAt).residentsIn(BurrowRoom.kitchen), [2, 1]);
    expect(n(34, 25).complete, isFalse, reason: '꽃 마당이 남았다');
    expect(n(34, 25).residentsIn(BurrowRoom.garden), isEmpty);
  });

  test('꽃 마당은 부엌 여덟 자리를 채우고 별 40개를 내야 열리고, 다섯 가지를 놓으면 큰 마멋이 온다', () async {
    final b = save.data.burrow;
    b.owned.addAll([for (final s in BurrowRoom.living.slots) s.items.first.id]);
    save.data.bonus.total = 1000;
    expect(await save.openBurrowRoom(BurrowRoom.garden), isFalse, reason: '부엌이 먼저다');
    expect(await save.openBurrowRoom(BurrowRoom.kitchen), isTrue);
    final firsts = [for (final s in BurrowRoom.kitchen.slots) s.items.first];
    for (final i in firsts.skip(1)) {
      await save.buyBurrowItem(i);
    }
    expect(await save.openBurrowRoom(BurrowRoom.garden), isFalse);
    expect(await save.buyBurrowItem(_i('pond_1')), isFalse, reason: '닫힌 방');
    await save.buyBurrowItem(firsts.first);
    expect((b.canDig(BurrowRoom.garden), b.goal?.room), (true, BurrowRoom.garden));
    final left = save.data.spendableStars;
    expect(await save.openBurrowRoom(BurrowRoom.garden), isTrue);
    expect(save.data.spendableStars, left - 40);
    expect(b.nextRoom, isNull);
    expect(b.residentsIn(BurrowRoom.garden), [1]);
    for (final s in BurrowRoom.garden.slots.take(BurrowData.guestMovesInAt)) {
      expect(await save.buyBurrowItem(s.items.first), isTrue);
    }
    expect(b.residentsIn(BurrowRoom.garden), [1, 3]);
    await save.load();
    expect(save.data.burrow.openRooms, BurrowRoom.values);
    expect(save.data.burrow.at(BurrowSlot.fence), _i('fence_1'));
    save.data.burrow.owned.addAll(starItems.map((i) => i.id));
    expect((save.data.burrow.complete, save.data.burrow.goal), (true, null));
  });

  test('부엌은 거실 열 자리를 채우고 별 20개를 내야 열린다. 쓴 별에 들어가고 저장된다', () async {
    save.data.stageStars.addAll({for (var s = 1; s <= 40; s++) s: 3});
    final firsts = [for (final s in BurrowRoom.living.slots) s.items.first];
    for (final i in firsts.skip(1)) {
      expect(await save.buyBurrowItem(i), isTrue);
    }
    expect(save.data.burrow.canDig(BurrowRoom.kitchen), isFalse);
    expect(await save.openBurrowRoom(BurrowRoom.kitchen), isFalse);
    expect(await save.buyBurrowItem(_i('stove_1')), isFalse, reason: '닫힌 방');
    await save.buyBurrowItem(firsts.first);
    expect(save.data.burrow.canDig(BurrowRoom.kitchen), isTrue);
    expect(save.data.burrow.goal?.room, BurrowRoom.kitchen);
    final left = save.data.spendableStars;
    expect(await save.openBurrowRoom(BurrowRoom.kitchen), isTrue);
    expect(await save.openBurrowRoom(BurrowRoom.kitchen), isFalse, reason: '두 번 열지 않는다');
    expect(save.data.spendableStars, left - 20);
    expect(save.data.totalStars, 120);
    expect(await save.buyBurrowItem(_i('stove_1')), isTrue);
    await save.load();
    expect(save.data.burrow.isOpen(BurrowRoom.kitchen), isTrue);
    expect(save.data.burrow.at(BurrowSlot.stove), _i('stove_1'));
    expect(save.data.spendableStars, left - 20 - _i('stove_1').price);
  });

  test('별이 모자라면 부엌이 열리지 않는다', () async {
    final firsts = [for (final s in BurrowRoom.living.slots) s.items.first];
    save.data.burrow.owned.addAll(firsts.map((i) => i.id));
    save.data.bonus.total = save.data.burrow.spent + 19;
    expect(await save.openBurrowRoom(BurrowRoom.kitchen), isFalse);
    save.data.bonus.total++;
    expect(await save.openBurrowRoom(BurrowRoom.kitchen), isTrue);
    expect(save.data.spendableStars, 0);
  });

  group('도장 전용 가구', () {
    void stamps(int n) {
      for (var i = 0; i < n; i++) {
        save
                .data
                .daily
                .stars['2026-${(i ~/ 28 + 1).toString().padLeft(2, '0')}-${(i % 28 + 1).toString().padLeft(2, '0')}'] =
            1;
      }
    }

    test('값은 5·10·15·20개, 자리가 모두 다르고 두 방에 있으며 모두 움직인다', () {
      expect({for (final i in stampItems) i.id: i.stamps}, {'frame_4': 5, 'plant_4': 10, 'counter_4': 15, 'bed_4': 20});
      expect({for (final i in stampItems) i.slot}.length, 4);
      expect({for (final i in stampItems) i.slot.room}, {BurrowRoom.living, BurrowRoom.kitchen});
      for (final i in stampItems) {
        expect((i.moving, i.price), (true, 0));
        expect(ItemEffect.of(i), isNotNull);
        expect(i.slot.items.where((o) => o.moving), [i], reason: '움직이는 별 가구와 자리가 겹치지 않는다');
      }
    });

    test('도장으로만 사고, 도장판·별은 줄지 않으며, 저장한 뒤 다시 읽어도 그대로다', () async {
      stamps(12);
      save.data.stageStars.addAll({for (var s = 1; s <= 10; s++) s: 3});
      final stars = save.data.spendableStars;
      expect((save.data.spendableStamps, save.data.nextStampItem), (12, _i('frame_4')));
      expect(save.data.shortFor(_i('bed_4')), 8);
      expect(await save.buyBurrowItem(_i('bed_4')), isFalse, reason: '별이 많아도 도장이 모자라면 못 산다');
      expect(await save.buyBurrowItem(_i('frame_4')), isTrue);
      expect(await save.buyBurrowItem(_i('frame_4')), isFalse, reason: '두 번 사지 않는다');
      expect(await save.buyBurrowItem(_i('plant_4')), isFalse, reason: '7개로는 모자라다');
      void check() {
        expect((save.data.spendableStamps, save.data.daily.stampCount), (7, 12));
        expect(save.data.daily.stampsInMonth(DateTime(2026)), 12);
        expect((save.data.spendableStars, save.data.burrow.spent, save.data.totalStars), (stars, 0, 30));
        expect(save.data.burrow.at(BurrowSlot.frame), _i('frame_4'));
        expect((save.data.nextStampItem, save.data.shortFor(_i('plant_4'))), (_i('plant_4'), 3));
      }

      check();
      await save.load();
      check();
      // 별 가구를 사도 도장은 그대로고, 한 번 산 도장 가구는 값없이 바꿔 놓는다.
      await save.buyBurrowItem(_i('frame_1'));
      expect((save.data.spendableStamps, save.data.spendableStars), (7, stars - 3));
      await save.placeBurrowItem(_i('frame_4'));
      expect(save.data.burrow.at(BurrowSlot.frame), _i('frame_4'));
      expect((save.data.spendableStamps, save.data.spendableStars), (7, stars - 3));
    });

    test('도장 50개면 넷을 모두 산다. 부엌 것은 부엌을 연 뒤에 산다', () async {
      stamps(50);
      expect(await save.buyBurrowItem(_i('counter_4')), isFalse, reason: '닫힌 방');
      for (final id in ['frame_4', 'plant_4', 'bed_4']) {
        expect(await save.buyBurrowItem(_i(id)), isTrue);
      }
      expect((save.data.spendableStamps, save.data.nextStampItem), (15, null));
      save.data.burrow.rooms.add(BurrowRoom.kitchen.name);
      expect(save.data.nextStampItem, _i('counter_4'));
      expect(await save.buyBurrowItem(_i('counter_4')), isTrue);
      expect((save.data.spendableStamps, save.data.nextStampItem), (0, null));
      expect(await save.openBurrowRoom(BurrowRoom.kitchen), isFalse);
    });

    test('별만 모으는 사람이 막히지 않는다: 다음 목표·방 채우기·완성에 끼지 않는다', () {
      final b = BurrowData();
      expect(b.goal?.item?.isStamp, isFalse);
      expect((BurrowData.totalIn(BurrowRoom.living), BurrowData.totalIn(BurrowRoom.kitchen)), (34, 25));
      b.owned.addAll(starItems.where((i) => i.slot.room == BurrowRoom.living).map((i) => i.id));
      expect(b.collectedIn(BurrowRoom.living), BurrowData.totalIn(BurrowRoom.living));
      expect((b.cheapest, b.canDig(BurrowRoom.kitchen)), (null, true));
      b.rooms.addAll([BurrowRoom.kitchen.name, BurrowRoom.garden.name]);
      b.owned.addAll(starItems.map((i) => i.id));
      expect((b.complete, b.goal), (true, null));
      // 도장 가구만으로는 별 가구를 채운 것으로 치지 않는다.
      final only = BurrowData(owned: {for (final i in stampItems) i.id});
      expect((only.collectedIn(BurrowRoom.living), only.count, only.spent, only.stampsSpent), (0, 4, 0, 50));
    });
  });

  test('예전 저장과 모르는 가구가 섞인 저장도 읽는다', () {
    expect(SaveData.fromJson({'v': 1}).burrow.count, 0);
    final d = SaveData.fromJson({
      'stageStars': {'1': 3},
      'burrow': {
        'owned': ['bed_1', 'bed_9'],
        'placed': {'bed': 'bed_9', 'moon': 'x'},
      },
    });
    expect((d.burrow.count, d.burrow.at(BurrowSlot.bed), d.spendableStars), (1, null, 0));
    // 부엌이 없던 때의 저장: 산 가구, 놓은 자리, 쓴 별이 그대로다.
    final old = SaveData.fromJson({
      'stageStars': {'1': 3, '2': 3, '3': 3, '4': 3},
      'burrow': {
        'owned': ['bed_1', 'wall_1'],
        'placed': {'bed': 'bed_1', 'wall': 'wall_1'},
      },
    });
    expect(old.burrow.openRooms, [BurrowRoom.living]);
    expect((old.burrow.at(BurrowSlot.bed), old.burrow.at(BurrowSlot.wall)), (_i('bed_1'), _i('wall_1')));
    expect((old.bonus.total, old.spendableStars), (0, 2));
    // 도장 가구가 없던 때의 저장: 그동안 찍은 도장을 모두 쓸 수 있다.
    final stamped = SaveData.fromJson({
      'daily': {
        'stars': {for (var i = 1; i <= 6; i++) '2026-12-0$i': 2},
      },
    });
    expect((stamped.spendableStamps, stamped.shortFor(_i('frame_4')), stamped.shortFor(_i('plant_4'))), (6, 0, 4));
  });

  test('다음 목표: 별을 새로 얻은 판에서만 굴 가구를 알려 준다', () {
    // 별 18개 가운데 17개를 쓴 상태(가장 싼 남은 가구는 별 4개짜리 둥지나 깔개).
    SaveData d() => SaveData(
      stageStars: {for (var i = 1; i <= 6; i++) i: 3, 7: 1},
      exp: 20,
      burrow: BurrowData(owned: {'frame_1', 'plant_1', 'wall_1', 'lamp_1'}),
    );
    expect(d().spendableStars, 2);
    NextGoal? again(int stars) => nextGoalAfter(d(), const StageLaunch(7), stars: stars, fed: const {});
    expect(again(3)!.text, '굴에 "짚 둥지" 놓을 별을 모았어요!');
    expect(again(2)!.text, '별 1개 더 모으면 굴에 "짚 둥지"');
    expect(again(1)!.text, startsWith('레벨'));
  });
}
