import 'dart:math';

import 'package:flutter/material.dart';

import '../app/palette.dart';
import '../art/marmot_sprite.dart';
import '../game/ui/board_view.dart';
import '../game/ui/game_art.dart';
import '../game/ui/hud.dart';
import '../game/ui/speech_bubble.dart';
import 'tutorial_director.dart';
import 'tutorial_script.dart';

const _jua = TextStyle(fontFamily: 'Jua', color: Palette.outline);

/// 말풍선 마멋: 왼쪽에 마멋, 오른쪽에 말풍선(설명 줄이면 "다음" 버튼).
class TutorialBubble extends StatelessWidget {
  const TutorialBubble({super.key, required this.director});
  final TutorialDirector director;

  @override
  Widget build(BuildContext context) {
    final d = director;
    final line = d.line;
    final failed = d.failed;
    final text = failed ? '앗, 마멋이 도망갔어!\n둘레 쌀과자가 맞지 않으면 도망가. 다시 해 보자.' : line.text;
    final pose = failed ? MarmotPose.fleeing : line.pose;
    final button = failed ? '다시 해 보기' : (line.isExplain ? (line.finish ? '좋아!' : '다음') : null);
    return TweenAnimationBuilder<double>(
      key: ValueKey(d.blockedSerial),
      tween: Tween(begin: d.blockedSerial == 0 ? 1.0 : 0.0, end: 1.0),
      duration: const Duration(milliseconds: 450),
      builder:
          (context, t, child) => Transform.translate(offset: Offset(sin(t * pi * 5) * (1 - t) * 10, 0), child: child),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 0, 10, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: MarmotSprite(key: ValueKey(pose), pose: pose, height: 90),
            ),
            const SizedBox(width: 2),
            Expanded(
              child: SpeechBubble(
                minHeight: 74,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      child: Text(
                        text,
                        key: ValueKey('${d.index}$failed'),
                        textAlign: button == null ? TextAlign.center : TextAlign.start,
                        style: _jua.copyWith(fontSize: 15.5, height: 1.38, color: const Color(0xFF5E3E26)),
                      ),
                    ),
                    if (button != null) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: _NextButton(label: button, onTap: failed ? d.retry : d.next),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NextButton extends StatelessWidget {
  const _NextButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40, minWidth: 84),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
          decoration: BoxDecoration(
            color: Palette.riceCracker,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Palette.outline, width: 3),
            boxShadow: const [BoxShadow(color: Palette.riceCrackerDeep, offset: Offset(0, 3))],
          ),
          child: Text(label, textAlign: TextAlign.center, style: _jua.copyWith(fontSize: 17)),
        ),
      ),
    );
  }
}

/// 손가락 안내: 지금 줄의 대상(칸 또는 HUD) 위에서 통통 튄다. 화면 전체를 덮는 겹이지만 터치는 통과시킨다.
class TutorialPointer extends StatefulWidget {
  const TutorialPointer({super.key, required this.director, required this.board, required this.hud});
  final TutorialDirector director;
  final BoardHandle board;
  final HudKeys hud;

  @override
  State<TutorialPointer> createState() => _TutorialPointerState();
}

class _TutorialPointerState extends State<TutorialPointer> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Rect? _globalRect(TutorialTarget t) {
    if (t.cell != null) return widget.board.globalRectOf(t.cell!);
    final key = switch (t.hud!) {
      HudSpot.pouch => widget.hud.pouch,
      HudSpot.hearts => widget.hud.hearts,
      HudSpot.riceMode => widget.hud.riceMode,
      HudSpot.pass => widget.hud.pass,
      HudSpot.hint => widget.hud.hint,
    };
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final d = widget.director;
          if (d.failed || d.finished) return const SizedBox.expand();
          final target = d.line.target?.call(d.controller);
          final me = context.findRenderObject() as RenderBox?;
          if (target == null || me == null || !me.hasSize) return const SizedBox.expand();
          final g = _globalRect(target);
          if (g == null) return const SizedBox.expand();
          final r = Rect.fromPoints(me.globalToLocal(g.topLeft), me.globalToLocal(g.bottomRight));
          final t = Curves.easeInOut.transform(_c.value);
          final bob = t * 8;
          // 칸이면 마멋 발, HUD면 발 크기를 대상에 맞춘다.
          final pawH = (target.cell != null ? r.height * 1.15 : 60.0).clamp(48.0, 84.0);
          final pawW = pawH * GameArt.pawArmAspect;
          // 목표 그림처럼 손끝은 칸 오른쪽 아래쪽을 짚어 숫자를 가리지 않는다(HUD는 가운데).
          final tip = target.cell != null
              ? Offset(r.left + r.width * 0.78, r.top + r.height * 0.8)
              : Offset(r.center.dx + r.width * 0.1, r.center.dy + r.height * 0.2);
          final ring = r.width * GameArt.glowRingScale;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: r.center.dx - ring / 2,
                top: r.center.dy - ring / 2,
                width: ring,
                height: r.height * GameArt.glowRingScale,
                child: const PulseRing(),
              ),
              // 손끝 물결(누르는 순간 퍼짐)
              Positioned(
                left: tip.dx - 18 - (1 - t) * 6,
                top: tip.dy - 18 - (1 - t) * 6,
                width: 36 + (1 - t) * 12,
                height: 36 + (1 - t) * 12,
                child: Opacity(opacity: 0.4 + (1 - t) * 0.6, child: Image.asset(GameArt.tapRipple)),
              ),
              // 손끝(그림의 pawTip 지점)이 대상 가운데를 가리키게.
              Positioned(
                left: tip.dx - pawW * GameArt.pawTip.dx + bob * 0.5,
                top: tip.dy - pawH * GameArt.pawTip.dy + bob,
                width: pawW,
                height: pawH,
                child: Image.asset(GameArt.pawArm),
              ),
            ],
          );
        },
      ),
    );
  }
}
