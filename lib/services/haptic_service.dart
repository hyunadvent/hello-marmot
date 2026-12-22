import 'package:flutter/services.dart';

import 'haptic_stub.dart' if (dart.library.js_interop) 'haptic_web.dart';
import 'save_service.dart';

/// 진동. 설정의 "진동"이 꺼져 있으면 아무것도 하지 않는다.
class HapticService {
  HapticService._();
  static final HapticService instance = HapticService._();

  /// [web]은 웹에서 쓸 떨림 무늬(ms), [native]는 앱에서 쓸 기기 진동.
  Future<void> _buzz(List<int> web, Future<void> Function() native) async {
    if (!SaveService.instance.settings.haptic) return;
    try {
      if (!webVibrate(web)) await native();
    } catch (_) {}
  }

  /// 칸 열기: 한 칸은 톡, 여러 칸이 이어 열리면 또르르.
  Future<void> open(int cells) =>
      cells <= 1
          ? _buzz(const [22], HapticFeedback.lightImpact)
          : _buzz(const [22, 38, 16, 38, 16], HapticFeedback.mediumImpact);

  /// 짧게: 쌀과자 메뉴, 마멋이 먹을 때 등.
  Future<void> light() => _buzz(const [25], HapticFeedback.lightImpact);

  /// 길게: 마멋이 도망갈 때 등.
  Future<void> heavy() => _buzz(const [90], HapticFeedback.vibrate);

  /// 남은 칸이 촤르르 열리는 동안 [steps]번 톡톡 이어지다가 크게 한 번.
  /// 웹은 무늬를 한 번에 넘기고, 앱은 [sweepTick]을 물결마다 부른다.
  Future<void> sweep(int steps, int stepMs) => _buzz([
    for (var i = 0; i < steps; i++) ...[14, stepMs > 24 ? stepMs - 14 : 10],
    60,
  ], () async {});

  Future<void> sweepTick({bool last = false}) =>
      _buzz(const [], last ? HapticFeedback.heavyImpact : HapticFeedback.selectionClick);
}
