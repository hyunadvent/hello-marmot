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
