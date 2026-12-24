import 'package:flutter/widgets.dart';

/// 웹이 아닌 곳: 토스가 없다.
class TossBridge {
  TossBridge._();

  static bool get active => false;

  /// 상태바·토스 버튼·홈 막대를 피할 여백.
  static final ValueNotifier<EdgeInsets> insets = ValueNotifier(EdgeInsets.zero);

  static void onBack(VoidCallback fn) {}
  static void close() {}

  /// 저장 데이터를 토스 저장소에도 한 벌 남긴다.
  static void save(String key, String value) {}
}
