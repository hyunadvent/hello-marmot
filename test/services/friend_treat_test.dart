import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/services/burrow.dart';
import 'package:hello_marmot/services/friends.dart';
import 'package:hello_marmot/services/save_models.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final save = SaveService.instance;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await save.reset();
    await save.load();
  });

  test('간식은 별 5개를 쓰고, 별이 모자라거나 못 만난 친구면 아무 일도 없다', () async {
    save.data.friends.met.add(MarmotFriend.bee);
    save.data.bonus.total = 9;
    expect(await save.treatFriend(MarmotFriend.king), isNull);
    final r = (await save.treatFriend(MarmotFriend.bee))!;
    expect((r.count, r.levelUp, r.bond), (1, true, Bond.hello));
    expect((save.data.spendableStars, save.data.friends.spent), (4, 5));
    expect(await save.treatFriend(MarmotFriend.bee), isNull);
    expect((save.data.spendableStars, save.data.friends.treatsOf(MarmotFriend.bee)), (4, 1));
    // 모은 별 합계는 줄지 않는다.
    expect(save.data.earnedStars, 9);
  });

  test('1·3·6·10번째에 더 친해지며 새 말을 하고, 단짝이 된 뒤에도 계속 대접할 수 있다', () {
    final b = FriendBook(met: [MarmotFriend.clover]);
    const f = MarmotFriend.clover;
    final ups = <int>[], said = <String>[];
    var before = '';
    for (var i = 1; i <= 14; i++) {
      final r = b.treat(f);
      if (r.levelUp) {
        ups.add(i);
        said.add(r.say);
      }
      expect(f.talks(r.bond), contains(r.say));
      // 친한 친구부터는 같은 말을 잇달아 하지 않는다.
      if (r.bond.index >= Bond.close.index) expect(r.say, isNot(before));
      before = r.say;
    }
    expect(ups, [1, 3, 6, 10]);
    expect(said, f.talks(Bond.best));
    expect((b.bondOf(f), b.spent), (Bond.best, 70));
  });

  test('대접한 수는 저장되고, 예전 저장에는 없어도 된다', () {
    final d = SaveData()..bonus.total = 30;
    d.friends.met.add(MarmotFriend.chef);
    d.friends
      ..treat(MarmotFriend.chef)
      ..treat(MarmotFriend.chef);
    final again = SaveData.fromJson(d.toJson());
    expect((again.friends.treatsOf(MarmotFriend.chef), again.spendableStars), (2, 20));
    final old = d.toJson();
    (old['friends'] as Map).remove('treats');
    expect(SaveData.fromJson(old).friends.treats, isEmpty);
  });

  test('다음 가구까지 모자란 별은 간식 값을 뺀 뒤로 센다', () {
    final d = SaveData()..bonus.total = 6;
    final price = d.burrow.goal!.price;
    expect((d.starsToGoal(), d.starsToGoal(5)), (0, price - 1));
    d.burrow.owned.addAll(burrowItems.map((i) => i.id));
    d.burrow.rooms.addAll(['kitchen', 'garden']);
    expect(d.starsToGoal(5), isNull);
  });

  test('친구마다 말이 네 가지이고 먹기·춤·하트 그림이 세 배율로 다 있다', () {
    for (final f in MarmotFriend.values) {
      expect(f.talks(Bond.best).toSet(), hasLength(4), reason: f.name);
      for (final p in [for (var i = 0; i < 6; i++) f.eat(i), for (var i = 0; i < 3; i++) f.dance(i), f.heart(0), f.heart(1)]) {
        for (final s in ['', '2.0x/', '3.0x/']) {
          expect(File(p.replaceFirst('friends/', 'friends/$s')).existsSync(), isTrue, reason: '$s$p');
        }
      }
    }
  });
}
