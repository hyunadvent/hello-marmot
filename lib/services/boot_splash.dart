/// 웹 첫 화면(web/index.html의 로고·마멋·진행 막대)을 앱에서 조종한다. 웹이 아니면 아무것도 하지 않는다.
library;

export 'boot_splash_stub.dart' if (dart.library.js_interop) 'boot_splash_web.dart';
