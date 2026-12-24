import 'package:flutter/material.dart';

import 'wood.dart';

/// 카드 아래에 붙는 나무 테 탭(선택은 쌀과자 노랑, 나머지는 크림).
class MarmotTabs extends StatelessWidget {
  const MarmotTabs({super.key, required this.labels, required this.index, required this.onChanged, this.icons});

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
              child: WoodBox(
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
            ),
          ),
        ],
      ],
    );
  }
}
