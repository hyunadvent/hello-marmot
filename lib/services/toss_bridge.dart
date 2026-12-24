/// 토스(앱인토스) 미니앱으로 열렸을 때만 쓰는 연결부. 토스가 아니면 [TossBridge.active]가 false이고 아무것도 하지 않는다.
/// 토스 쪽 구현은 `toss/bridge.ts`.
library;

export 'toss_bridge_stub.dart' if (dart.library.js_interop) 'toss_bridge_web.dart';
