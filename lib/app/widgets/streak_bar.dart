import 'package:flutter/material.dart';

import '../../services/win_streak.dart';
import 'wood.dart';

/// 연속 성공 띠: 이은 판 수와 다음 판에 받을 안전한 칸(최대 3칸).
class StreakBar extends StatelessWidget {
  const StreakBar({super.key, required this.streak, required this.nextStage});

  final int streak;

  /// 다음에 할 스테이지(처음 몇 판에는 선물이 없다).
  final int nextStage;

  @override
  Widget build(BuildContext context) {
    final cells = WinStreak.cellsFor(streak);
    final more = WinStreak.toNextStep(streak);
    final sub =
        nextStage < WinStreak.giftFromStage
            ? '스테이지 ${WinStreak.giftFromStage}부터 안전한 칸을 열어 줘요'
            : cells == 0
            ? '$more판 더 이으면 안전한 칸 선물!'
            : '다음 판에 안전한 칸 $cells개 선물!';
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 5, 10, 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFBE3A4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Wood.innerLine, width: 1.5),
      ),
      child: Row(
        children: [
          const Icon(Icons.local_fire_department_rounded, color: Color(0xFFE8894A), size: 28),
          const SizedBox(width: 5),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '연속 성공 $streak판',
                  style: const TextStyle(fontFamily: 'Jua', fontSize: 16, height: 1.15, color: Wood.text),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    sub,
                    style: const TextStyle(fontFamily: 'Jua', fontSize: 13, height: 1.2, color: Wood.textSub),
                  ),
                ),
              ],
            ),
          ),
          for (var i = 0; i < WinStreak.steps.length; i++)
            Container(
              width: 20,
              height: 20,
              margin: const EdgeInsets.only(left: 4),
              decoration: BoxDecoration(
                color: i < cells ? const Color(0xFF9CC45E) : Wood.creamDeep,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Wood.innerLine, width: 1.4),
              ),
              child: i < cells ? const Icon(Icons.check_rounded, size: 15, color: Wood.cream) : null,
            ),
        ],
      ),
    );
  }
}
