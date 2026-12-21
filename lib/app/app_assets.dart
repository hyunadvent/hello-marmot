import '../art/sound_assets.dart';
import '../services/audio_service.dart';

/// 그림·소리 파일 경로를 한 곳에 모은다.
/// 소리는 아트·사운드 세션의 `lib/art/sound_assets.dart`(`SoundAssets`) 상수를 그대로 쓴다.
class AppAssets {
  AppAssets._();

  /// 로딩 때 미리 읽을 그림. 지금은 비어 있다(임시 그림은 코드로 그린다).
  /// 예: 'assets/images/ui/logo.png'
  static const preloadImages = <String>[];

  /// 로고 그림. 없으면(null) 글자 로고를 쓴다.
  static const String? logoImage = null;

  /// 효과음 파일(assets/ 기준 상대 경로).
  static const sfxPaths = <Sfx, String>{
    Sfx.button: SoundAssets.button,
    Sfx.reveal: SoundAssets.reveal,
    Sfx.place: SoundAssets.place,
    Sfx.pickup: SoundAssets.pickup,
    Sfx.eat: SoundAssets.eat,
    Sfx.alarm: SoundAssets.alarm,
    Sfx.calm: SoundAssets.calm,
    Sfx.flee: SoundAssets.flee,
    Sfx.heartLose: SoundAssets.heartLose,
    Sfx.win: SoundAssets.win,
    Sfx.lose: SoundAssets.lose,
    Sfx.star: SoundAssets.star,
  };

  static const bgmNormal = SoundAssets.bgmNormal;
  static const bgmFast = SoundAssets.bgmFast;
}
