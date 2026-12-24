import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/game_contract.dart';
import 'package:hello_marmot/services/next_goal.dart';
import 'package:hello_marmot/services/save_models.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:hello_marmot/services/win_streak.dart';
import 'package:shared_preferences/shared_preferences.dart';

GameOutcome _o(int stage, {bool cleared = true, int seconds = 30}) => GameOutcome(
  launch: StageLaunch(stage),
  cleared: cleared,
  stars: 2,
  score: 100,
  seconds: seconds,
  fedMarmots: const {1: 1},
  nextAction: NextAction.toMap,
);

void main() {
  final save = SaveService.instance;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await save.reset();
  });

  test('선물 칸 수: 2판 1칸, 4판 2칸, 6판부터 3칸, 스테이지 5부터', () {
    expect([for (var s = 0; s <= 7; s++) WinStreak.cellsFor(s)], [0, 0, 1, 1, 2, 2, 3, 3]);
    expect(WinStreak.toNextStep(5), 1);
    expect(WinStreak.toNextStep(6), isNull);
    expect(WinStreak.giftAt(stage: 4, highestCleared: 3, streak: 6), 0);
    expect(WinStreak.giftAt(stage: 5, highestCleared: 4, streak: 4), 2);
    expect(WinStreak.giftAt(stage: 5, highestCleared: 5, streak: 4), 0, reason: '이미 깬 판');
  });

  test('새 스테이지를 이어 깨면 늘고, 실패하면 끊긴다. 깬 판을 다시 하는 것은 상관없다', () async {
    await save.applyOutcome(_o(1));
    await save.applyOutcome(_o(2));
    expect(save.data.winStreak, 2);
    await save.applyOutcome(_o(1, cleared: false));
    await save.applyOutcome(_o(1));
    await save.applyOutcome(
      const GameOutcome(
        launch: EndlessLaunch(Difficulty.sprout),
        cleared: false,
        stars: 0,
        score: 10,
        seconds: 9,
        fedMarmots: {},
        nextAction: NextAction.toMap,
      ),
    );
    expect(save.data.winStreak, 2);
    await save.load();
    expect(save.data.winStreak, 2);
    await save.applyOutcome(_o(3, cleared: false));
    expect(save.data.winStreak, 0);
  });

  test('깬 순간 미리 저장한 결과는 화면이 닫힐 때 두 번 반영되지 않는다', () async {
    final o = _o(1);
    await save.applyClearedEarly(o);
    expect((save.data.winStreak, save.data.records.length), (1, 1));
    await save.applyOutcome(o);
    expect((save.data.winStreak, save.data.records.length), (1, 1));
    // 다시 해서 또 깬 것은 새 기록이다.
    await save.applyOutcome(o);
    expect(save.data.records.length, 2);
  });

  NextGoal goal(int cleared, int stage, {int exp = 0, Map<int, int>? dex, Map<int, int> fed = const {}}) =>
      nextGoalAfter(
        SaveData(exp: exp, dex: dex, stageStars: {for (var i = 1; i <= cleared; i++) i: 3}),
        StageLaunch(stage),
        stars: 2,
        fed: fed,
      )!;

  test('다음 목표: 방금 연 것이 먼저, 아니면 가장 가까운 것', () {
    expect(goal(2, 3).text, '로비에 오늘의 마멋이 열렸어요!');
    expect(goal(3, 4).text, '지도에 무한 모드가 열렸어요!');
    expect(goal(6, 7).text, '새 구역 "들판"에 도착했어요!');
    expect(goal(28, 29).text, '1판만 더 깨면 새 구역 "별빛 언덕"');
    expect(goal(28, 29, exp: 60).text, '레벨 2 달성!');
    expect(goal(41, 42, dex: {2: 28}, fed: {2: 1}).text, '중간 마멋 "쿨쿨" 모습까지 1마리');
    expect(goal(41, 42, dex: {2: 28}, fed: {2: 2}).text, '도감에 중간 마멋 "쿨쿨" 모습이 생겼어요!');
    expect(goal(4, 5, exp: 10).text, '로비에 마멋 굴이 열렸어요!');
    expect(goal(5, 6, exp: 10).text, '1판만 더 깨면 새 구역 "들판"');
    expect(goal(7, 8, exp: 40).text, '레벨 2까지 경험치 10');
    // 이미 깬 판에서는 스테이지 목표가 없다.
    expect(goal(41, 3).text, startsWith('레벨'));
    final g = goal(41, 42, exp: 20);
    expect(g.before, lessThan(g.value));
    // 어느 판에서나 막대가 거꾸로 가지 않는다.
    for (var s = 1; s <= 100; s++) {
      final g = goal(s - 1, s, exp: s * 37, dex: {1: s}, fed: {1: 3});
      expect(g.before >= 0 && g.before < g.value && g.target > 0, isTrue, reason: '$s');
    }
  });
}
