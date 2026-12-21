import 'package:flutter/material.dart';

import '../../app/palette.dart';
import '../../art/art_assets.dart';

/// 길게 누른 칸 위쪽에 뜨는 쌀과자 메뉴(1 · 2 · 3 · 회수).
/// [anchor]는 칸의 사각형(메뉴를 얹은 Stack 좌표).
class CookieMenu extends StatelessWidget {
  const CookieMenu({
    super.key,
    required this.anchor,
    required this.area,
    required this.current,
    required this.onPick,
    required this.onClose,
  });

  final Rect anchor;
  final Size area;
  final int current;
  final ValueChanged<int> onPick;
  final VoidCallback onClose;

  static const double itemSize = 56;
  static const double width = itemSize * 4 + 8 * 3 + 20;
  static const double height = itemSize + 34;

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
          left: anchor.left - 4,
          top: anchor.top - 4,
          width: anchor.width + 8,
          height: anchor.height + 8,
          child: IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Palette.riceCracker, width: 4),
              ),
            ),
          ),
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
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
              decoration: BoxDecoration(
                color: Palette.cream,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Palette.outline, width: 3.5),
                boxShadow: const [BoxShadow(color: Color(0x44000000), offset: Offset(0, 5))],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final n in [1, 2, 3]) _item(n, '$n개', current == n),
                  _item(0, '회수', false, disabled: current == 0),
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
              Container(
                width: itemSize,
                height: itemSize,
                decoration: BoxDecoration(
                  color: selected ? Palette.grassLight : Palette.creamDeep,
                  shape: BoxShape.circle,
                  border: Border.all(color: Palette.outline, width: 3),
                ),
                padding: const EdgeInsets.all(4),
                child:
                    n == 0
                        ? const Icon(Icons.undo_rounded, color: Palette.outline, size: 30)
                        : ClipOval(child: Image.asset(ArtAssets.rice(n), fit: BoxFit.cover)),
              ),
              const SizedBox(height: 2),
              Text(label, style: const TextStyle(fontFamily: 'Jua', fontSize: 15, color: Palette.outline, height: 1.1)),
            ],
          ),
        ),
      ),
    );
  }
}
