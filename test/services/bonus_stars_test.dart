import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/game_contract.dart';
import 'package:hello_marmot/services/daily_progress.dart';
import 'package:hello_marmot/services/save_models.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final save = SaveService.instance;
  var today = DateTime(2026, 12, 20, 22);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SaveService.now = () => today;
    today = DateTime(2026, 12, 20, 22);
    await save.reset();
    await save.load();
  });
  tearDown(() => SaveService.now = DateTime.now);

  Future<int> play(GameLaunch l, {bool cleared = true}) async {
    final said = cleared ? save.bonusFor(l) : 0;
    final before = save.data.bonus.total;
    await save.applyOutcome(
      GameOutcome(
        launch: l,
        cleared: cleared,
        stars: cleared ? 3 : 0,
        score: 100,
        seconds: 60,
        fedMarmots: const {},
        nextAction: NextAction.toMap,
      ),
    );
    final got = save.data.bonus.total - before;
    expect(got, said, reason: '화면에 알린 별과 실제로 받은 별이 같다');
    return got;
  }

  const endless = EndlessLaunch(Difficulty.sprout);

  test('무한 모드를 깨면 별 1개, 하루 3개까지. 다음 날 다시 받는다', () async {
    expect(await play(endless, cleared: false), 0);
    expect([for (var i = 0; i < 5; i++) await play(endless)], [1, 1, 1, 0, 0]);
    expect((save.data.totalStars, save.data.spendableStars), (0, 3));
    await save.load();
    expect(await play(endless), 0, reason: '껐다 켜도 그대로');
    today = DateTime(2026, 12, 21, 0, 1);
    expect(await play(endless), 1);
    expect(save.data.spendableStars, 4);
  });

  test('스테이지는 굴 별을 따로 주지 않는다', () async {
    expect(await play(const StageLaunch(1)), 0);
    expect((save.data.totalStars, save.data.spendableStars), (3, 3));
  });

  test('오늘의 마멋 7일 연속마다 별 5개. 같은 날 다시 해도 한 번만', () async {
    final got = <int>[];
    for (var d = 1; d <= 14; d++) {
      today = DateTime(2026, 12, d, 12);
      got.add(await play(DailyLaunch(today)));
      expect(await play(DailyLaunch(today)), 0);
    }
    expect(got, [0, 0, 0, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 5]);
    expect(save.data.totalStars, 0);
    expect(save.data.spendableStars, 14 * 3 + 10);
    expect(DailyProgress.weekStars, 5);
  });

  test('굴 별이 없던 예전 저장은 0개로 읽는다', () {
    expect(SaveData.fromJson({'v': 1}).bonus.total, 0);
  });
}
