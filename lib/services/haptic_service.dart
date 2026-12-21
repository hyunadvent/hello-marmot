import 'package:flutter/services.dart';

import 'save_service.dart';

/// 진동. 설정의 "진동"이 꺼져 있으면 아무것도 하지 않는다.
class HapticService {
  HapticService._();
  static final HapticService instance = HapticService._();

  /// 짧게: 마멋이 깨어날 때 등.
  Future<void> light() async {
    if (!SaveService.instance.settings.haptic) return;
    try {
      await HapticFeedback.lightImpact();
    } catch (_) {}
  }

  /// 길게: 마멋이 도망갈 때 등.
  Future<void> heavy() async {
    if (!SaveService.instance.settings.haptic) return;
    try {
      await HapticFeedback.vibrate();
    } catch (_) {}
  }
}
