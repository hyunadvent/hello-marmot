import 'package:flutter/material.dart';

import 'game_art.dart';

/// 길게 누른 칸 위쪽에 뜨는 쌀과자 메뉴(1 · 2 · 3). 놓는 순간 판정이라 회수는 없다.
/// [anchor]는 칸의 사각형(메뉴를 얹은 Stack 좌표).
class CookieMenu extends StatelessWidget {
  const CookieMenu({
    super.key,
    required this.anchor,
    required this.area,
    required this.current,
    required this.onPick,
    required this.onClose,
    this.enabled = const {1, 2, 3},
    this.glow = GameArt.glowRing,
  });

  final Rect anchor;
  final Size area;
  final int current;
  final ValueChanged<int> onPick;
  final VoidCallback onClose;

  /// 고를 수 있는 쌀과자 수(그 판에 있는 덩치의 무게). 나머지는 흐리게, 누를 수 없다.
  final Set<int> enabled;

  /// 고른 칸을 두르는 빛 테 그림(칸 모양에 맞춤).
  final String glow;

  static const double itemSize = 56;
  static const double width = itemSize * 3 + 8 * 2 + 40;
  static const double height = itemSize + 44;

  @override
  Widget build(BuildContext context) {
    // 칸 위에 두되, 화면 위로 넘치면 칸 아래로.
    var top = anchor.top - height - 8;
    final below = top < 4;
    if (below) top = anchor.bottom + 8;
    final left = (anchor.center.dx - width / 2).clamp(6.0, area.width - width - 6);
    final tailX = (anchor.center.dx - left).clamp(24.0, width - 24);
    return Stack(
      children: [
        Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onClose)),
        Positioned(
          left: anchor.left - anchor.width * 0.1,
          top: anchor.top - anchor.height * 0.1,
          width: anchor.width * GameArt.glowRingScale,
          height: anchor.height * GameArt.glowRingScale,
          child: IgnorePointer(child: Image.asset(glow, fit: BoxFit.fill)),
        ),
        Positioned(
          left: left,
          top: top,
          width: width,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.6, end: 1),
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutBack,
            builder:
                (context, k, child) => Transform.scale(
                  scale: k,
                  alignment: Alignment(((tailX / width) * 2 - 1), below ? -1 : 1),
                  child: child,
                ),
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              decoration: const BoxDecoration(
                image: DecorationImage(image: AssetImage(GameArt.hudPill), centerSlice: GameArt.hudPillSlice),
                boxShadow: [BoxShadow(color: Color(0x33000000), offset: Offset(0, 5), blurRadius: 6)],
                borderRadius: BorderRadius.all(Radius.circular(22)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final n in [1, 2, 3]) _item(n, '$n개', current == n, disabled: !enabled.contains(n)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _item(int n, String label, bool selected, {bool disabled = false}) {
    return Semantics(
      button: true,
      label: n == 0 ? '쌀과자 회수' : '쌀과자 $n개',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: disabled ? null : () => onPick(n),
        child: Opacity(
          opacity: disabled ? 0.35 : 1,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: itemSize,
                height: itemSize / GameArt.roundBtnAspect,
                child: Stack(
                  children: [
                    Positioned.fill(child: Image.asset(selected ? GameArt.roundBtnOn : GameArt.roundBtn)),
                    Positioned(
                      left: itemSize * 0.17,
                      top: itemSize * 0.17,
                      width: itemSize * 0.66,
                      height: itemSize * 0.66,
                      child:
                          n == 0
                              ? Padding(padding: EdgeInsets.all(itemSize * 0.08), child: Image.asset(GameArt.iconUndo))
                              : Image.asset(GameArt.rice(n), fit: BoxFit.contain),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: const TextStyle(fontFamily: 'Jua', fontSize: 15, color: Color(0xFF5E3E26), height: 1.1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
