import 'dart:js_interop';

import 'package:flutter/widgets.dart';

@JS('marmotToss')
external _Toss? get _toss;

extension type _Toss(JSObject _) implements JSObject {
  external double top();
  external double bottom();
  external double left();
  external double right();
  external void onInsets(JSFunction fn);
  external void onBack(JSFunction fn);
  external void close();
  external void save(String key, String value);
}

/// 웹: 토스 묶음에만 있는 `window.marmotToss`를 부른다.
class TossBridge {
  TossBridge._();

  static bool get active => _toss != null;

  static EdgeInsets _read() {
    final t = _toss;
    return t == null ? EdgeInsets.zero : EdgeInsets.fromLTRB(t.left(), t.top(), t.right(), t.bottom());
  }

  /// 상태바·토스 버튼·홈 막대를 피할 여백.
  static final ValueNotifier<EdgeInsets> insets = () {
    final n = ValueNotifier(_read());
    _toss?.onInsets((() {
      n.value = _read();
    }).toJS);
    return n;
  }();

  static void onBack(VoidCallback fn) => _toss?.onBack(fn.toJS);
  static void close() => _toss?.close();

  /// 저장 데이터를 토스 저장소에도 한 벌 남긴다.
  static void save(String key, String value) => _toss?.save(key, value);
}
