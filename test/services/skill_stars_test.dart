import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/game_contract.dart';
import 'package:hello_marmot/services/board_save.dart';
import 'package:hello_marmot/services/save_models.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final save = SaveService.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await save.reset();
    SaveService.now = () => DateTime(2026, 12, 25, 12);
  });
  tearDown(() => SaveService.now = DateTime.now);

  Future<int> clear(GameLaunch l, {bool hinted = false, bool revived = false}) async {
    final skill = save.skillFor(l, hinted: hinted, revived: revived);
    final before = save.data.bonus.total, own = save.bonusFor(l);
    final o = GameOutcome(
      launch: l,
      cleared: true,
      stars: 3,
      score: 100,
      seconds: 10,
      fedMarmots: const {1: 3},
      nextAction: NextAction.next,
    );
    // 앱처럼 깬 순간 한 번, 화면이 닫히며 한 번 더 온다. 별은 한 번만 는다.
    await save.applyClearedEarly(o, skill: skill);
    await save.applyOutcome(o);
    expect(save.data.bonus.total - before - own, skill.count);
    return skill.count;
  }

  test('첫 시도에 힌트 없이 깨면 2개, 힌트를 봤거나 이어 했으면 하나씩 빠진다', () async {
    for (final (stage, hinted, revived, want) in [(1, false, false, 2), (2, true, false, 1), (3, false, true, 1), (4, true, true, 0)]) {
      await save.markStart(StageLaunch(stage));
      expect(await clear(StageLaunch(stage), hinted: hinted, revived: revived), want, reason: '$stage');
    }
  });

  test('다시 시도해서 깨면 한 번에 별이 없다', () async {
    const l = StageLaunch(1);
    await save.markStart(l);
    await save.markStart(l);
    expect(save.skillFor(l).firstTry, isFalse);
    expect(await clear(l), 1);
    expect(save.data.skill.starts, isEmpty);
  });

  test('이미 깬 스테이지는 힌트 없이 별만, 한 번만 받는다', () async {
    const l = StageLaunch(1);
    expect(await clear(l, hinted: true), 1);
    expect(await clear(l), 1);
    expect(await clear(l), 0);
  });

  test('오늘의 마멋은 그날 처음 깰 때만, 무한 모드는 하루 세 판까지', () async {
    final d = DailyLaunch(SaveService.now());
    await save.markStart(d);
    expect(await clear(d), 2);
    expect(await clear(d), 0);
    const e = EndlessLaunch(Difficulty.sprout);
    expect([for (var i = 0; i < 4; i++) await clear(e)], [2, 2, 2, 0]);
  });

  test('저장했다 읽어도 그대로이고, 예전 저장에는 기록이 없다', () async {
    await save.markStart(const StageLaunch(2));
    await clear(const StageLaunch(1));
    final back = SaveData.fromJson((jsonDecode(jsonEncode(save.data.toJson())) as Map).cast<String, dynamic>());
    expect(back.skill.noHint, {1});
    expect(back.skill.starts, {'2': 1});
    expect(SaveData.fromJson(const {}).skill.noHint, isEmpty);
    await BoardSave.instance.put(const StageLaunch(2), {'a': 1}, 5, hinted: true);
    expect(BoardSave.instance.find(const StageLaunch(2))!.hinted, isTrue);
  });
}
