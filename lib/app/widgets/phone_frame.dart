import 'package:flutter/material.dart';

import '../../services/toss_bridge.dart';
import 'wood.dart';

/// 넓은 화면(PC·태블릿)에서 앱을 휴대폰 너비로 가운데에 두고, 양옆은 잔디밭으로 채운다.
/// 휴대폰에서는 아무것도 바꾸지 않는다.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({super.key, required this.child});

  final Widget child;

  static const double maxWidth = 480;

  @override
  Widget build(BuildContext context) {
    if (!TossBridge.active) return _frame(context);
    // 토스: 상태바와 오른쪽 위 더보기·닫기 버튼 줄을 모든 화면의 SafeArea 가 피하게 한다.
    return ValueListenableBuilder(
      valueListenable: TossBridge.insets,
      builder:
          (context, insets, _) => MediaQuery(
            data: MediaQuery.of(context).copyWith(padding: insets, viewPadding: insets),
            child: Builder(builder: _frame),
          ),
    );
  }

  Widget _frame(BuildContext context) {
    final mq = MediaQuery.of(context);
    if (mq.size.width <= maxWidth + 40) return child;
    return MeadowBackdrop(
      child: ColoredBox(
        color: const Color(0x2E4C3A1E),
        child: Center(
          child: Container(
            width: maxWidth,
            decoration: const BoxDecoration(
              boxShadow: [BoxShadow(color: Color(0x553F2E1A), blurRadius: 28, spreadRadius: 2)],
            ),
            child: ClipRect(
              child: MediaQuery(data: mq.copyWith(size: Size(maxWidth, mq.size.height)), child: child),
            ),
          ),
        ),
      ),
    );
  }
}
