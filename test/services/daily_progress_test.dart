import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/services/daily_progress.dart';
import 'package:hello_marmot/services/save_models.dart';

DateTime d(int day) => DateTime(2026, 12, day);

void main() {
  test('날마다 깨면 이어지고, 같은 날 다시 깨면 별만 높아진다', () {
    final p = DailyProgress();
    expect(p.clear(d(1), 1)!.streak, 1);
    expect(p.clear(d(1), 3), isNull);
    expect(p.clear(d(1), 2), isNull);
    expect(p.starsOn(d(1)), 3);
    expect(p.clear(d(2), 1)!.streak, 2);
    expect(p.clear(d(3), 1)!.milestone, isTrue);
    expect(p.streakOn(d(4)), 3);
  });

  test('하루 빠지면 낮잠권이 쓰이고, 더 빠지면 끊긴다', () {
    final p = DailyProgress();
    p.clear(d(1), 1);
    expect(p.streakOn(d(3)), 1);
    expect(p.napsNeeded(d(3)), 1);
    final c = p.clear(d(3), 1)!;
    expect((c.streak, c.napsUsed, p.naps), (2, 1, 0));
    expect(p.isNap(d(2)), isTrue);
    expect(p.isDone(d(2)), isFalse);
    // 낮잠권이 없으면 하루만 빠져도 끊긴다.
    expect(p.streakOn(d(5)), 0);
    expect(p.clear(d(5), 1)!.streak, 1);
    expect(p.isNap(d(4)), isFalse);
    expect(p.bestStreak, 2);
  });

  test('7일마다 낮잠권 한 장, 두 장까지만', () {
    final p = DailyProgress();
    for (var i = 1; i <= 21; i++) {
      final c = p.clear(d(i), 1)!;
      expect(c.gotNap, i == 7, reason: '$i일');
    }
    expect(p.naps, 2);
    expect(p.clear(d(24), 1)!.napsUsed, 2);
    expect(p.bestStreak, 22);
  });

  test('날짜를 뒤로 돌려도 연속 기록은 그대로', () {
    final p = DailyProgress();
    p.clear(d(10), 1);
    expect(p.clear(d(5), 2), isNull);
    expect(p.starsOn(d(5)), 2);
    expect(p.streakOn(d(10)), 1);
    expect(p.clear(d(11), 1)!.streak, 2);
  });

  test('이번 달 선물은 이어서 하지 않아도 도장 수로, 한 달에 한 번씩 받는다', () {
    final p = DailyProgress();
    final got = <int, int>{};
    // 하루 걸러 하루: 연속은 자꾸 끊겨도 도장은 쌓인다.
    for (var i = 1; i <= 31; i += 3) {
      final c = p.clear(d(i), 1)!;
      if (c.gift.month > 0) got[p.stampsInMonth(d(i))] = c.gift.month;
    }
    expect(got, {10: 20});
    expect(p.nextMonthGift(d(31)), (20, 40));
    // 다음 달에는 처음부터 다시.
    expect(p.stampsInMonth(DateTime(2027, 1, 1)), 0);
    expect(p.nextMonthGift(DateTime(2027, 1, 1)), (10, 20));
    expect(p.stampCount, 11);
  });

  test('업데이트 전에 이미 10개를 넘겼으면 다음 도장에서 선물을 받는다', () {
    final p = DailyProgress(stars: {for (var i = 1; i <= 12; i++) DailyProgress.keyOf(d(i)): 1}, last: DailyProgress.keyOf(d(12)));
    expect(p.clear(d(13), 1)!.gift.month, 20);
    expect(p.clear(d(14), 1)!.gift.month, 0);
    // 지난 날짜로 되돌려 깨면 선물이 없다.
    final q = DailyProgress()..clear(d(10), 1);
    expect(q.giftIfCleared(d(5)).total, 0);
  });

  test('저장했다가 읽어도 같고, 예전 저장에는 기본값', () {
    final s = SaveData();
    s.daily
      ..clear(d(1), 2)
      ..clear(d(3), 3)
      ..seen.add('hex');
    final j = jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>;
    final r = SaveData.fromJson(j).daily;
    expect(r.toJson(), s.daily.toJson());
    expect(r.streakOn(d(4)), 2);
    j.remove('daily');
    expect(SaveData.fromJson(j).daily.naps, 1);
  });
}
