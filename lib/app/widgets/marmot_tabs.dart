import 'package:flutter/material.dart';

import 'wood.dart';

/// 카드 아래에 붙는 나무 테 탭(선택은 쌀과자 노랑, 나머지는 크림).
class MarmotTabs extends StatelessWidget {
  const MarmotTabs({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    this.icons,
    this.badges = const {},
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final List<IconData>? icons;

  /// 받을 것이 있는 탭: 번호 → 개수(빨간 딱지).
  final Map<int, int> badges;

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
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  WoodBox(
                    height: 52,
                    radius: 22,
                    depth: 4,
                    fill: i == index ? Wood.yellow : Wood.cream,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (icons != null) ...[
                          Icon(icons![i], size: 22, color: i == index ? Wood.text : Wood.textSub),
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              labels[i],
                              style: TextStyle(fontSize: 18, color: i == index ? Wood.text : Wood.textSub),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if ((badges[i] ?? 0) > 0)
                    Positioned(
                      right: 2,
                      top: -7,
                      child: Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE0705C),
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFFFFF8EA), width: 2),
                        ),
                        child: Text(
                          '${badges[i]}',
                          style: const TextStyle(fontSize: 14, height: 1.1, color: Color(0xFFFFF8EA)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
