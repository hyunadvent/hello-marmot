import 'package:flutter/material.dart';

import '../app/widgets/widgets.dart';
import '../services/audio_service.dart';
import '../services/haptic_service.dart';
import '../services/missions.dart';
import '../services/save_models.dart';
import '../services/save_service.dart';

const _green = Color(0xFF9CC45E);

/// 로비 카드 첫 탭: 오늘 할 일 셋과 선물 상자.
class MissionTab extends StatelessWidget {
  const MissionTab({super.key, required this.data, required this.starKey, this.header});

  /// 자리가 넉넉할 때 맨 위에 보이는 인사말.
  final Widget? header;
  final SaveData data;

  /// 받은 별이 날아갈 곳(위쪽 별 알약).
  final GlobalKey starKey;

  static IconData _icon(MissionKind k) => switch (k) {
    MissionKind.feed => Icons.cookie_rounded,
    MissionKind.clear => Icons.flag_rounded,
    MissionKind.perfect => Icons.favorite_rounded,
    MissionKind.combo => Icons.bolt_rounded,
    MissionKind.fast => Icons.timer_rounded,
    MissionKind.daily => Icons.calendar_month_rounded,
    MissionKind.endless => Icons.all_inclusive_rounded,
  };

  static Offset? _middle(BuildContext? c) {
    final box = c?.findRenderObject() as RenderBox?;
    return box == null || !box.attached ? null : box.localToGlobal(box.size.center(Offset.zero));
  }

  Future<void> _take(BuildContext context, Future<int> Function() claim) async {
    final from = _middle(context), to = _middle(starKey.currentContext);
    final n = await claim();
    if (n == 0) return;
    AudioService.instance.playSfx(n > 1 ? Sfx.star3 : Sfx.gift);
    n > 1 ? HapticService.instance.finale() : HapticService.instance.feed(3);
    if (from != null && to != null && context.mounted) {
      flyStars(context, from: from, to: to, count: n, onLand: HapticService.instance.tick);
    }
  }

  @override
  Widget build(BuildContext context) {
    final board = data.missions;
    final save = SaveService.instance;
    final claimed = board.missions.where((m) => m.claimed).length;
    return LayoutBuilder(
      builder:
          (context, box) => ListView(
            padding: EdgeInsets.zero,
            children: [
              if (header != null && box.maxHeight >= 330) ...[header!, const SizedBox(height: 10)],
              for (final m in board.missions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _Row(
                    icon: _icon(m.kind),
                    text: m.text,
                    count: m.count,
                    goal: m.goal,
                    claimed: m.claimed,
                    ready: m.ready,
                    stars: MissionBoard.starsEach,
                    onTake: (c) => _take(c, () => save.claimMission(m)),
                  ),
                ),
              _Chest(
                claimed: claimed,
                total: board.missions.length,
                ready: board.chestReady,
                opened: board.chestClaimed,
                onTake: (c) => _take(c, save.claimChest),
              ),
            ],
          ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.text,
    required this.count,
    required this.goal,
    required this.claimed,
    required this.ready,
    required this.stars,
    required this.onTake,
  });
  final IconData icon;
  final String text;
  final int count, goal, stars;
  final bool claimed, ready;
  final void Function(BuildContext) onTake;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: ready ? const Color(0xFFFBE3A4) : Wood.creamDeep,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ready ? const Color(0xFFE0A94A) : Wood.innerLine, width: 1.6),
      ),
      child: Opacity(
        opacity: claimed ? 0.55 : 1,
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: Wood.cream,
                shape: BoxShape.circle,
                border: Border.all(color: Wood.innerLine, width: 1.4),
              ),
              child: Icon(icon, size: 20, color: const Color(0xFF8A6240)),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      text,
                      style: const TextStyle(fontFamily: 'Jua', fontSize: 16, height: 1.2, color: Wood.text),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(child: _Progress(value: goal == 0 ? 0 : count / goal)),
                      const SizedBox(width: 7),
                      Text(
                        '$count/$goal',
                        style: const TextStyle(fontFamily: 'Jua', fontSize: 13, height: 1.1, color: Wood.textSub),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 9),
            _TakeButton(stars: stars, ready: ready, claimed: claimed, onTake: onTake),
          ],
        ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.value});
  final double value;

  @override
  Widget build(BuildContext context) => Container(
    height: 10,
    decoration: BoxDecoration(
      color: Wood.cream,
      borderRadius: BorderRadius.circular(5),
      border: Border.all(color: Wood.innerLine, width: 1.2),
    ),
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder:
          (_, v, __) => FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: v,
            child: DecoratedBox(decoration: BoxDecoration(color: _green, borderRadius: BorderRadius.circular(5))),
          ),
    ),
  );
}

/// 별 받기 단추. 받을 수 있으면 노랗게 숨 쉬고, 받았으면 체크만 남는다.
class _TakeButton extends StatelessWidget {
  const _TakeButton({required this.stars, required this.ready, required this.claimed, required this.onTake});
  final int stars;
  final bool ready, claimed;
  final void Function(BuildContext) onTake;

  @override
  Widget build(BuildContext context) {
    if (claimed) {
      return const SizedBox(width: 62, height: 38, child: Icon(Icons.check_circle_rounded, color: _green, size: 30));
    }
    final face = SizedBox(
      width: 62,
      height: 38,
      child: WoodBox(
        radius: 15,
        rimWidth: 4,
        depth: ready ? 3 : 0,
        fill: ready ? Wood.yellow : Wood.cream,
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(Wood.starFull, width: 19),
              const SizedBox(width: 2),
              Text(
                ready ? '받기' : '$stars',
                style: TextStyle(fontFamily: 'Jua', fontSize: 14, height: 1.1, color: ready ? Wood.text : Wood.textSub),
              ),
            ],
          ),
        ),
      ),
    );
    if (!ready) return face;
    return Semantics(
      button: true,
      label: '별 $stars개 받기',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTake(context),
        child: Breathing(amount: 0.07, period: const Duration(milliseconds: 900), child: face),
      ),
    );
  }
}

class _Chest extends StatelessWidget {
  const _Chest({
    required this.claimed,
    required this.total,
    required this.ready,
    required this.opened,
    required this.onTake,
  });
  final int claimed, total;
  final bool ready, opened;
  final void Function(BuildContext) onTake;

  @override
  Widget build(BuildContext context) {
    final now = SaveService.now();
    final left = DateTime(now.year, now.month, now.day + 1).difference(now);
    final wait = left.inHours > 0 ? '${left.inHours}시간' : '${left.inMinutes + 1}분';
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
      decoration: BoxDecoration(
        color: ready ? const Color(0xFFFBE3A4) : const Color(0xFFEAF1CF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ready ? const Color(0xFFE0A94A) : const Color(0xFFB5CC7E), width: 1.8),
      ),
      child: Row(
        children: [
          Icon(Icons.redeem_rounded, size: 34, color: opened ? const Color(0xFFB79B7E) : const Color(0xFFE0705C)),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    opened
                        ? '오늘 할 일 끝! 잘했어요'
                        : ready
                        ? '선물 상자를 열어 보세요!'
                        : '셋 다 하면 선물 상자',
                    style: const TextStyle(fontFamily: 'Jua', fontSize: 16, height: 1.2, color: Wood.text),
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    opened ? '새 할 일까지 $wait' : '$claimed/$total 받음, 새 할 일까지 $wait',
                    style: const TextStyle(fontFamily: 'Jua', fontSize: 13, height: 1.2, color: Wood.textSub),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 9),
          _TakeButton(stars: MissionBoard.chestStars, ready: ready, claimed: opened, onTake: onTake),
        ],
      ),
    );
  }
}
