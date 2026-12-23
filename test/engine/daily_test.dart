import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/engine/daily_data.dart';
import 'package:hello_marmot/game/engine/engine.dart';

/// 힌트만 따라 [max]수까지 둔다.
void playHints(MarmotGame g, int max) {
  for (var i = 0; i < max && g.status == GameStatus.playing; i++) {
    final h = g.hint();
    expect(h, isNotNull, reason: '찍지 않고 풀려야 한다');
    switch (h!.action) {
      case HintAction.openStart || HintAction.open:
        g.open(h.cell);
      case HintAction.feed || HintAction.fixCookies || HintAction.removeCookies:
        g.setCookies(h.cell, h.weight);
    }
  }
}

void main() {
  test('오늘의 마멋 84판 × 뒤집기 4가지: 요일 조건과 같고 힌트만으로 하트를 잃지 않고 풀린다', () {
    expect(storedDailies.length, dailyWeeks * 7);
    for (var i = 0; i < storedDailies.length; i++) {
      final spec = dailySpecs[i % 7];
      for (var v = 0; v < 4; v++) {
        final p = dailyBoard(i, v);
        expect(p.composition.count, spec.marmots, reason: '$i/$v');
        expect(p.composition.medium, spec.medium);
        expect(p.composition.large, spec.large);
        final g = MarmotGame(p);
        playHints(g, 2000);
        expect((g.status, g.hearts), (GameStatus.cleared, g.maxHearts), reason: '$i/$v');
      }
    }
  });

  test('같은 날은 같은 판, 12주 안에는 겹치지 않고, 첫날보다 앞선 날짜도 괜찮다', () {
    String rows(DateTime d) => dailyPuzzle(d).toRows().join('/');
    expect(rows(DateTime(2026, 12, 24, 1)), rows(DateTime(2026, 12, 24, 23)));
    final all = [for (var i = 0; i < 336; i++) rows(DateTime(2026, 12, 21 + i))];
    for (var i = 0; i < 336 - 84; i++) {
      expect(all.sublist(i + 1, i + 84), isNot(contains(all[i])), reason: '$i일째');
    }
    // 좌우가 같은 판이 몇 개 있어 336보다 조금 적다.
    expect(all.toSet().length, greaterThan(320));
    for (var i = -30; i < 0; i++) {
      final d = DateTime(2026, 12, 21 + i);
      expect(dailyPuzzle(d).composition.count, dailySpecOf(d).marmots);
    }
  });

  test('풀던 판 저장: 되살려도 같은 상태이고 끝까지 풀린다', () {
    for (final p in [stagePuzzle(12), stagePuzzle(25), dailyBoard(6, 3)]) {
      final g = MarmotGame(p);
      expect(g.toSave(), isNull, reason: '시작 전');
      playHints(g, 6);
      final j = (jsonDecode(jsonEncode(g.toSave())) as Map).cast<String, dynamic>();
      final r = MarmotGame.fromSave(j, expected: p)!;
      expect(r.toSave(), j);
      expect(r.started, isTrue);
      playHints(r, 2000);
      expect(r.status, GameStatus.cleared);
      expect(r.toSave(), isNull, reason: '끝난 판');
    }
  });

  test('풀던 판 저장: 판이 바뀌었거나 값이 깨졌으면 버린다', () {
    final g = MarmotGame(stagePuzzle(5));
    playHints(g, 3);
    final j = g.toSave()!;
    expect(MarmotGame.fromSave(j, expected: stagePuzzle(6)), isNull);
    expect(MarmotGame.fromSave({...j, 'state': '0'}), isNull);
    expect(MarmotGame.fromSave({...j, 'hearts': 0}), isNull);
    expect(MarmotGame.fromSave(const {}), isNull);
  });
}
