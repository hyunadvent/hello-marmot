import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/game_contract.dart';
import 'package:hello_marmot/services/friends.dart';
import 'package:hello_marmot/services/missions.dart';
import 'package:hello_marmot/services/save_models.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

GameOutcome _o(GameLaunch l, {bool cleared = true, int stars = 3, int fed = 5, int combo = 0, bool par = false}) =>
    GameOutcome(
      launch: l,
      cleared: cleared,
      stars: stars,
      score: 100,
      seconds: 30,
      fedMarmots: {1: fed},
      nextAction: NextAction.toMap,
      bestCombo: combo,
      beatPar: par,
    );

void main() {
  final save = SaveService.instance;
  var today = DateTime(2026, 12, 20, 12);
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    today = DateTime(2026, 12, 20, 12);
    SaveService.now = () => today;
    await save.reset();
    await save.load();
  });
  tearDown(() => SaveService.now = DateTime.now);

  test('첫 판을 하트 셋으로 깨면 첫 친구가 오고, 로비에 서며, 저장된다', () async {
    await save.applyOutcome(_o(const StageLaunch(1)));
    final step = save.lastFriendStep!;
    expect((step.before, step.after, step.need), (0, 2, 2));
    expect(save.data.friends.met, [step.found]);
    expect(save.data.friends.buddy, step.found);
    await save.load();
    expect(save.data.friends.met, [step.found]);
    expect(save.data.friends.steps, 0);
  });

  test('이미 별 셋인 스테이지를 다시 해도 발자국은 늘지 않고, 별을 늘리면 늘어난다', () async {
    await save.applyOutcome(_o(const StageLaunch(1), stars: 2));
    expect(save.lastFriendStep!.after, 1);
    await save.applyOutcome(_o(const StageLaunch(1), stars: 2));
    expect(save.lastFriendStep, isNull);
    await save.applyOutcome(_o(const StageLaunch(1)));
    expect(save.lastFriendStep!.found, isNotNull);
    await save.applyOutcome(_o(const StageLaunch(1)));
    expect(save.lastFriendStep, isNull);
    await save.applyOutcome(_o(const StageLaunch(2), cleared: false, stars: 0));
    expect(save.lastFriendStep, isNull);
  });

  test('친구는 겹치지 않게 모두 만날 수 있고, 다 만나면 멈춘다', () {
    final b = FriendBook();
    final r = Random(3);
    var walks = 0;
    while (!b.complete) {
      b.walk(2, r);
      expect(++walks, lessThan(100));
    }
    expect(b.met.toSet().length, MarmotFriend.values.length);
    expect(b.walk(2, r), isNull);
  });

  test('할 일: 하루에 한 번 뽑히고, 아직 안 열린 놀이는 나오지 않는다', () async {
    for (var i = 0; i < 60; i++) {
      final b = MissionBoard()..roll(DateTime(2026, 1, 1 + i), dailyOpen: false, endlessOpen: false);
      expect(b.missions.length, 3);
      expect(b.missions.map((m) => m.kind).toSet().length, 3);
      expect(b.missions.any((m) => m.kind == MissionKind.daily || m.kind == MissionKind.endless), isFalse);
      expect(b.roll(DateTime(2026, 1, 1 + i, 23), dailyOpen: true, endlessOpen: true), isFalse);
      expect(b.roll(DateTime(2025, 12, 1), dailyOpen: true, endlessOpen: true), isFalse, reason: '시계를 돌려도 그대로');
    }
  });

  test('할 일을 다 하면 별을 한 번만 받고, 상자까지 모두 6개', () async {
    await save.refreshMissions();
    final b = save.data.missions;
    expect(await save.claimMission(b.missions.first), 0, reason: '아직 안 한 일');
    for (var s = 1; s <= 3; s++) {
      await save.applyOutcome(_o(StageLaunch(s), combo: 9, par: true));
    }
    expect(b.missions.every((m) => m.done), isTrue);
    expect(await save.claimChest(), 0, reason: '하나씩 먼저 받아야 한다');
    final before = save.data.bonus.total;
    for (final m in b.missions) {
      expect(await save.claimMission(m), 1);
      expect(await save.claimMission(m), 0);
    }
    expect(await save.claimChest(), 3);
    expect(await save.claimChest(), 0);
    expect(save.data.bonus.total - before, 6);
    // 저장했다 읽어도 그대로, 다음 날에는 새로.
    final again = SaveData.fromJson(save.data.toJson());
    expect(again.missions.chestClaimed, isTrue);
    today = DateTime(2026, 12, 21, 9);
    await save.refreshMissions();
    expect(save.data.missions.chestClaimed, isFalse);
    expect(save.data.missions.missions.every((m) => m.count == 0), isTrue);
  });
}
