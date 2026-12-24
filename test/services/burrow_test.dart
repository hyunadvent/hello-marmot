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

  test('자리마다 가구 세 가지(움직이는 가구가 있으면 네 가지), 뒤로 갈수록 비싸고, 방마다 합한 값이 정한 대로다', () {
    expect({for (final i in burrowItems) i.id}.length, burrowItems.length);
    for (final s in BurrowSlot.values) {
      final p = [for (final i in s.items) i.price];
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
    expect(
      {
        for (final i in burrowItems)
          if (i.moving) i.id: i.price,
      },
      {'lamp_4': 22, 'window_4': 28, 'shelf_4': 32, 'stove_4': 36, 'table_4': 40},
    );
  });

  test('그림이 모두 있다(배율 세 가지)', () {
    final all = [
      for (final i in burrowItems) i.asset,
      for (final i in burrowItems) ...ItemEffect.frames(i),
      for (final n in [
        'dirt', 'grass_edge', 'rim', 'wall_0', 'floor_0', 'tunnel', 'crack', 'snack', 'dig_bg', //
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
    expect(n(34, 25).complete, isTrue);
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
