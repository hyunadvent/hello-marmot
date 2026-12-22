/// 웹이 아닌 곳: 첫 화면이 따로 없다.
class BootSplash {
  BootSplash._();

  static bool get active => false;
  static void done() {}

  /// 첫 화면이 다 걷힌 때.
  static Future<void> get cleared async {}
}
