import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/app/widgets/marmot_tabs.dart';
import 'package:hello_marmot/app/widgets/wood.dart';

void main() {
  testWidgets('어느 탭을 골라도 두 버튼의 높이와 위치가 같다', (t) async {
    for (final index in const [0, 1]) {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MarmotTabs(
              labels: const ['기록', '마멋 도감'],
              icons: const [Icons.history_rounded, Icons.menu_book_rounded],
              index: index,
              onChanged: (_) {},
            ),
          ),
        ),
      );
      final a = t.getRect(find.byType(WoodBox).first), b = t.getRect(find.byType(WoodBox).last);
      expect(a.top, b.top);
      expect(a.height, b.height);
      expect(a.width, b.width);
    }
  });
}
