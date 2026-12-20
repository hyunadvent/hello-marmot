import 'package:flutter/material.dart';

import '../game_contract.dart';

/// 게임 화면. 계약: 생성자 `GameScreen({required GameLaunch launch})`,
/// 끝나면 `Navigator.pop(context, GameOutcome)`.
/// 지금은 앱 껍데기 세션이 연결을 시험할 수 있도록 둔 임시 화면이고, 플레이 화면 세션이 다시 만든다.
class GameScreen extends StatelessWidget {
  const GameScreen({super.key, required this.launch});

  final GameLaunch launch;

  @override
  Widget build(BuildContext context) {
    GameOutcome outcome(bool cleared) => GameOutcome(
          launch: launch,
          cleared: cleared,
          stars: cleared ? 3 : 0,
          score: cleared ? 1500 : 0,
          seconds: 60,
          fedMarmots: const {1: 4, 2: 1},
          nextAction: NextAction.toMap,
        );
    return Scaffold(
      appBar: AppBar(title: Text('임시 게임 화면: $launch')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FilledButton(
              onPressed: () => Navigator.pop(context, outcome(true)),
              child: const Text('깬 것으로 하기'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => Navigator.pop(context, outcome(false)),
              child: const Text('나가기'),
            ),
          ],
        ),
      ),
    );
  }
}
