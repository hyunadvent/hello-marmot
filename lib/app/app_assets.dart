import '../services/audio_service.dart';

/// 그림·소리 파일 경로를 한 곳에 모은다.
/// 아트·사운드 세션이 `lib/art/art_assets.dart`, `lib/art/sound_assets.dart`를 만들면
/// 이 파일의 값만 그쪽 상수로 바꿔 끼운다(다른 코드는 손대지 않는다).
class AppAssets {
  AppAssets._();

  /// 로딩 때 미리 읽을 그림. 지금은 비어 있다(임시 그림은 코드로 그린다).
  /// 예: 'assets/images/ui/logo.png'
  static const preloadImages = <String>[];

  /// 로고 그림. 없으면(null) 글자 로고를 쓴다.
  static const String? logoImage = null;

  /// 효과음 파일(assets/ 기준 상대 경로).
  static const sfxPaths = <Sfx, String>{
    Sfx.button: 'audio/sfx_button.wav',
    Sfx.reveal: 'audio/sfx_reveal.wav',
    Sfx.eat: 'audio/sfx_eat.wav',
    Sfx.alarm: 'audio/sfx_alarm.wav',
    Sfx.flee: 'audio/sfx_flee.wav',
    Sfx.win: 'audio/sfx_win.wav',
    Sfx.lose: 'audio/sfx_lose.wav',
    Sfx.star: 'audio/sfx_star.wav',
  };

  static const bgmNormal = 'audio/bgm_normal.wav';
  static const bgmFast = 'audio/bgm_fast.wav';
}
