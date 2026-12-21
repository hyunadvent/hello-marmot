import 'package:flutter/material.dart';

import '../palette.dart';

/// 카드 아래에 붙는 탭(선택은 쌀과자 노랑, 나머지는 크림).
class MarmotTabs extends StatelessWidget {
  const MarmotTabs({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    this.icons,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final List<IconData>? icons;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                height: i == index ? 52 : 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i == index ? Palette.riceCracker : Palette.creamDeep,
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(22), top: Radius.circular(8)),
                  border: Border.all(color: Palette.outline, width: 3.5),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icons != null) ...[
                      Icon(icons![i], size: 22, color: i == index ? Palette.outline : Palette.textSub),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      labels[i],
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: i == index ? Palette.outline : Palette.textSub,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
