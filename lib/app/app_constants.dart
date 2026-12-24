/// 앱 껍데기 전체에서 쓰는 상수. 스테이지 표는 docs/PLAN.md 4장.
class AppConstants {
  AppConstants._();

  static const appName = '헬로우 마멋';

  /// 화면에 보이는 버전. pubspec.yaml의 version과 맞춘다.
  static const version = '1.0.0';
  static const stageCount = 100;

  /// 이 스테이지를 깨면 무한 모드 입구가 열린다.
  static const endlessUnlockStage = 4;

  /// 이 스테이지를 깨면 오늘의 마멋이 열린다.
  static const dailyUnlockStage = 3;

  /// 이 스테이지를 깨면 마멋 굴 꾸미기가 열린다.
  static const burrowUnlockStage = 5;

  /// 기록 목록에 남기는 최근 판 수.
  static const maxRecords = 30;

  /// 레벨 하나에 필요한 경험치.
  static const expPerLevel = 100;

  static const tutorialSteps = 3;
}
