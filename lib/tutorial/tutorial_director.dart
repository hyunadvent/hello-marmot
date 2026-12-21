import 'package:flutter/foundation.dart';

import '../game/ui/game_controller.dart';
import '../game/ui/game_input.dart';
import 'tutorial_script.dart';

/// 튜토리얼 진행 관리. 지금 줄이 허락한 동작만 게임에 넘기고,
/// 연출이 끝날 때마다 다음 줄로 갈지 본다.
class TutorialDirector extends ChangeNotifier {
  TutorialDirector({required this.step, required this.controller, this.onFinish}) : lines = tutorialScript(step) {
    controller
      ..gate = gate
      ..onSettled = _onSettled
      ..onBlocked = _onBlocked;
  }

  final int step;
  final GameController controller;
  final List<TutorialLine> lines;

  /// 마지막 줄의 "다음"을 누르면.
  final VoidCallback? onFinish;

  int index = 0;
  TutorialLine get line => lines[index];

  /// 막힌 입력을 했을 때 말풍선을 흔들 번호.
  int blockedSerial = 0;

  /// 깜짝 타이머 연습에서 마멋이 도망갔다(다시 하기 안내 중).
  bool failed = false;

  bool finished = false;

  /// 게임 입력 관문.
  bool gate(GameInput input) {
    if (failed || finished) return false;
    final allow = line.allow;
    if (allow == null) return false;
    return allow(input, controller);
  }

  /// 막힌 입력(판·버튼을 눌렀지만 이 줄에서 받지 않는 동작). 설명 줄이면 "다음"처럼 넘기고,
  /// 도망 안내 중이면 "다시 해 보기"처럼, 아니면 말풍선을 흔든다.
  void _onBlocked() => tapAnywhere();

  /// 화면 아무 곳이나 눌렀을 때.
  void tapAnywhere() {
    if (finished) return;
    if (failed) {
      retry();
      return;
    }
    if (line.isExplain) {
      next();
      return;
    }
    blockedSerial++;
    notifyListeners();
  }

  void _onSettled() {
    if (failed || finished) return;
    if (line.watchFlee && anyFled(controller)) {
      failed = true;
      notifyListeners();
      return;
    }
    final done = line.done;
    if (done != null && done(controller)) _advance();
  }

  /// "다음" 버튼.
  void next() {
    if (failed || finished) return;
    if (!line.isExplain) return;
    if (line.finish) {
      finished = true;
      notifyListeners();
      onFinish?.call();
      return;
    }
    _advance();
  }

  void _advance() {
    if (index >= lines.length - 1) return;
    index++;
    // 이미 이루어진 줄은 건너뛴다.
    while (index < lines.length - 1) {
      final skip = lines[index].skipIf;
      if (skip == null || !skip(controller)) break;
      index++;
    }
    notifyListeners();
  }

  /// 실패 뒤 "다시 해 보기": 판을 처음으로 돌리고 시작 칸 열기 줄로.
  void retry() {
    failed = false;
    controller.restart();
    final startLine = lines.indexWhere((l) => l.allow != null);
    index = startLine < 0 ? 0 : startLine;
    notifyListeners();
  }

  @override
  void dispose() {
    if (controller.onSettled == _onSettled) controller.onSettled = null;
    super.dispose();
  }
}
