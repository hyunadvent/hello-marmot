import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/app/app_constants.dart';
import 'package:hello_marmot/game/engine/engine.dart';
import 'package:hello_marmot/game/game_contract.dart';
import 'package:hello_marmot/game/ui/game_controller.dart';
import 'package:hello_marmot/services/audio_service.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 플레이 테스트 세션: 스테이지 1~100과 무한 모드 3난이도를 힌트만 따라 끝까지 깨고,
/// 결과를 저장에 반영해 징검다리가 차례로 열리는지 확인한다.
GameController _controller(GameLaunch l) => GameController(launch: l, timing: PlaybackTiming.instant);

Future<void> _settle() => pumpEventQueue(times: 50);

Future<void> _solveByHints(GameController c) async {
  for (var guard = 0; guard < 3000 && c.status == GameStatus.playing; guard++) {
    final h = c.game!.hint();
    expect(h, isNotNull, reason: '힌트가 끊기면 안 된다');
    switch (h!.action) {
      case HintAction.openStart || HintAction.open:
        c.tapCell(h.cell);
      case HintAction.feed || HintAction.fixCookies || HintAction.removeCookies:
        c.setCookies(h.cell, h.weight);
    }
    await _settle();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AudioService.instance.disabled = true;
    await SaveService.instance.reset();
  });

  test('스테이지 1~100을 차례로 깨면 별이 저장되고 기록이 쌓인다', () async {
    for (var n = 1; n <= stageCount; n++) {
      final c = _controller(StageLaunch(n));
      await _solveByHints(c);
      expect(c.status, GameStatus.cleared, reason: '스테이지 $n');
      final o = c.outcome(NextAction.next);
      expect(o.stars, 3, reason: '스테이지 $n 별');
      expect(o.fedMarmots.values.fold(0, (a, b) => a + b), stagePuzzle(n).composition.count, reason: '스테이지 $n 먹인 수');
      await SaveService.instance.applyOutcome(o);
      c.dispose();
    }
    final d = SaveService.instance.data;
    expect(d.stageStars.length, stageCount);
    expect(d.records.length, math.min(stageCount, AppConstants.maxRecords)); // 최근 기록만 남긴다
  });

  for (final diff in Difficulty.values) {
    test('무한 모드 ${diff.label}: 여러 번 생성해도 힌트만으로 깬다', () async {
      for (var i = 0; i < 3; i++) {
        final c = _controller(EndlessLaunch(diff));
        final cell = (i * 7 + 3) % c.cellCount;
        c.tapCell(cell);
        for (var k = 0; k < 400 && c.game == null; k++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        await _settle();
        expect(c.game, isNotNull, reason: '${diff.label} 생성');
        await _solveByHints(c);
        expect(c.status, GameStatus.cleared, reason: '${diff.label} #$i');
        await SaveService.instance.applyOutcome(c.outcome(NextAction.next));
        c.dispose();
      }
      expect(SaveService.instance.data.endlessBest[diff.name], isNotNull);
    });
  }
}
