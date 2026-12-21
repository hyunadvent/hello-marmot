import 'package:flutter/material.dart';

import '../app/app_constants.dart';
import '../game/game_contract.dart';
import '../game/ui/game_screen.dart';
import '../services/save_service.dart';

/// 부드럽게 나타나는 화면 전환.
Route<T> fadeRoute<T>(Widget page) => PageRouteBuilder<T>(
      pageBuilder: (_, __, ___) => page,
      transitionDuration: const Duration(milliseconds: 220),
      transitionsBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
    );

/// 게임 화면을 띄우고 돌아온 결과를 저장에 반영하는 곳.
class GameFlow {
  GameFlow._();

  static Future<GameOutcome?> _play(BuildContext context, GameLaunch launch) async {
    final outcome = await Navigator.of(context).push<GameOutcome>(
      fadeRoute(GameScreen(launch: launch)),
    );
    if (outcome != null) await SaveService.instance.applyOutcome(outcome);
    return outcome;
  }

  /// 스테이지 하나. "다음/다시"를 고르면 이어서 하고, "지도"면 돌아온다.
  static Future<void> playStage(BuildContext context, int stage) async {
    var n = stage;
    while (context.mounted) {
      final o = await _play(context, StageLaunch(n));
      if (o == null) return;
      switch (o.nextAction) {
        case NextAction.retry:
          continue;
        case NextAction.next:
          if (o.cleared && n < AppConstants.stageCount) {
            n++;
            continue;
          }
          return;
        case NextAction.toMap:
          return;
      }
    }
  }

  /// 무한 모드. "다음"과 "다시"는 같은 난이도로 새 판.
  static Future<void> playEndless(BuildContext context, Difficulty d) async {
    while (context.mounted) {
      final o = await _play(context, EndlessLaunch(d));
      if (o == null || o.nextAction == NextAction.toMap) return;
    }
  }

  /// 튜토리얼 1→2→3 연속. 끝까지 마치면 true.
  /// 중간에 나가면 false(첫 실행이면 다음에 또 보여 준다).
  static Future<bool> playTutorial(BuildContext context) async {
    var step = 1;
    while (context.mounted && step <= AppConstants.tutorialSteps) {
      final o = await _play(context, TutorialLaunch(step));
      if (o == null || o.nextAction == NextAction.toMap) return false;
      if (o.nextAction == NextAction.next && o.cleared) step++;
      // retry면 같은 단계를 다시.
      if (o.nextAction == NextAction.next && !o.cleared) return false;
    }
    if (step > AppConstants.tutorialSteps) {
      await SaveService.instance.setTutorialDone(true);
      return true;
    }
    return false;
  }
}
