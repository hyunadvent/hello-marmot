import 'dart:async';
import 'dart:js_interop';

@JS('marmotSplash')
external _Splash? get _splash;

extension type _Splash(JSObject _) implements JSObject {
  external void done();
}

/// 웹: 앱이 준비될 때까지 HTML 첫 화면이 앱 위를 덮고 있다.
class BootSplash {
  BootSplash._();

  static bool _done = false;
  static final _cleared = Completer<void>();

  /// 아직 첫 화면이 떠 있는지. 떠 있으면 앱의 로딩 화면은 보이지 않는다.
  static bool get active => !_done && _splash != null;

  /// 앱 화면이 준비됐으니 첫 화면을 스르르 걷는다.
  static void done() {
    if (_done) return;
    _done = true;
    _splash?.done();
    // index.html 의 done(): 막대 채우기 0.2초 + 흐려지기 0.35초.
    Timer(const Duration(milliseconds: 600), _cleared.complete);
  }

  /// 첫 화면이 다 걷힌 때. 그전에 움직이면 겹쳐 보이는 두 그림이 어긋난다.
  static Future<void> get cleared => _splash == null ? Future.value() : _cleared.future;
}
