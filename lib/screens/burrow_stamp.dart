import 'package:flutter/material.dart';

import '../app/widgets/widgets.dart';

/// 도장판과 같은 모양의 발자국 도장. 도장 값과 가진 도장 수 앞에 붙인다.
class StampMark extends StatelessWidget {
  const StampMark({super.key, this.size = 20, this.dim = false});
  final double size;

  /// 도장이 모자랄 때 흐리게.
  final bool dim;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: dim ? const Color(0xFF9A8A86) : const Color(0xFF7FA040),
      shape: BoxShape.circle,
      border: Border.all(color: Wood.cream, width: size * 0.07),
    ),
    child: Icon(Icons.pets, size: size * 0.6, color: Wood.cream),
  );
}

/// 지금 가진 도장 수. 누르면 다음 도장 가구를 보여 준다.
class StampPill extends StatelessWidget {
  const StampPill({super.key, required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '가진 도장 $count개, 도장 가구 보기',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: WoodPill(
        padding: const EdgeInsets.fromLTRB(9, 4, 13, 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const StampMark(size: 24),
            const SizedBox(width: 5),
            PillText(Text('$count', style: const TextStyle(color: Wood.text, fontSize: 18, height: 1.1))),
          ],
        ),
      ),
    ),
  );
}

/// 도장 가구 카드의 황금 테두리와 벨벳 바탕.
class RoyalCard extends StatelessWidget {
  const RoyalCard({super.key, required this.selected, required this.child});
  final bool selected;
  final Widget child;

  static const text = Color(0xFFFFF3D2);
  static const textSub = Color(0xFFD9C3E6);

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 120),
    height: 112,
    padding: EdgeInsets.all(selected ? 3.4 : 2.6),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFF3BE), Color(0xFFE9A93C), Color(0xFFFFE28C), Color(0xFFC07E2A), Color(0xFFFFE9A6)],
        stops: [0, 0.3, 0.52, 0.76, 1],
      ),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Wood.outline, width: 1.2),
      boxShadow: [if (selected) const BoxShadow(color: Color(0xCCFFD95E), blurRadius: 7, spreadRadius: 1)],
    ),
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.35),
          radius: 0.95,
          colors:
              selected ? const [Color(0xFFB07AC4), Color(0xFF6A3F86)] : const [Color(0xFF8E5FA8), Color(0xFF4C2C66)],
        ),
        borderRadius: BorderRadius.circular(11.5),
        border: Border.all(color: const Color(0xFF7A4A1E), width: 0.8),
      ),
      child: Padding(padding: const EdgeInsets.fromLTRB(3, 4, 3, 4), child: child),
    ),
  );
}
