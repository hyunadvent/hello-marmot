import 'dart:js_interop';

@JS('marmotHaptic')
external JSFunction? get _haptic;

@JS('marmotHaptic')
external void _call(JSArray<JSNumber> pattern);

/// 웹: web/index.html의 `marmotHaptic`에 [떨림, 쉼, 떨림 …](ms)을 넘긴다. 처리했으면 true.
/// Flutter 기본 진동은 웹에서 10ms라 휴대폰에서 거의 느껴지지 않는다.
bool webVibrate(List<int> pattern) {
  if (_haptic == null) return false;
  if (pattern.isEmpty) return true;
  _call([for (final v in pattern) v.toJS].toJS);
  return true;
}
