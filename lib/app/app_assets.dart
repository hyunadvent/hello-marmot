import '../art/art_assets.dart';
import '../art/marmot_sprite.dart';
import '../art/sound_assets.dart';
import '../game/ui/game_art.dart';
import '../services/audio_service.dart';
import 'widgets/wood.dart';

/// 그림·소리 파일 경로를 한 곳에 모은다.
/// 소리는 아트·사운드 세션의 `lib/art/sound_assets.dart`(`SoundAssets`) 상수를 그대로 쓴다.
class AppAssets {
  AppAssets._();

  /// 로딩 때 다 읽고 넘어갈 그림: 타이틀 화면에 보이는 것만(첫 화면을 빨리 띄우려고).
  static final titleImages = <String>[
    Wood.meadow,
    Wood.logo,
    Wood.decoMushrooms,
    Wood.decoGrass,
    Wood.decoDandelion,
    Wood.decoClover,
    Wood.decoSprout,
  ];

  /// 타이틀이 뜬 뒤 뒤에서 읽어 둘 그림: 로비·지도·팝업·게임 화면. 화면을 옮길 때 그림이 늦게 튀어나오지 않게 한다.
  /// 지도 구역 그림은 많아서 지금 갈 스테이지 둘레만 따로 읽는다(`MapZone.imagesNearby`).
  static final laterImages = <String>[
    Wood.pill,
    Wood.ribbon,
    Wood.roundBtn,
    Wood.leafPair,
    Wood.iconGear,
    Wood.iconBack,
    Wood.iconMarmotHead,
    Wood.starFull,
    Wood.starEmpty,
    Wood.lock,
    Wood.frame,
    ArtAssets.heartFull,
    ArtAssets.heartEmpty,
    ArtAssets.sparkle,
    ArtAssets.riceBag,
    for (final p in const [MarmotPose.wave, MarmotPose.sleeping, MarmotPose.hiding, MarmotPose.idle, MarmotPose.victory])
      ArtAssets.marmot(MarmotSize.medium, p),
    ArtAssets.fed(MarmotSize.small),
    ...GameArt.all,
  ];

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
    Sfx.sweep: SoundAssets.sweep,
    Sfx.combo1: SoundAssets.combo1,
    Sfx.combo2: SoundAssets.combo2,
    Sfx.combo3: SoundAssets.combo3,
    Sfx.combo4: SoundAssets.combo4,
    Sfx.combo5: SoundAssets.combo5,
    Sfx.combo6: SoundAssets.combo6,
    Sfx.combo7: SoundAssets.combo7,
    Sfx.combo8: SoundAssets.combo8,
    Sfx.revealMany: SoundAssets.revealMany,
    Sfx.peek: SoundAssets.peek,
    Sfx.star1: SoundAssets.star1,
    Sfx.star2: SoundAssets.star2,
    Sfx.star3: SoundAssets.star3,
    Sfx.finale: SoundAssets.finale,
    Sfx.friend: SoundAssets.friend,
    Sfx.gift: SoundAssets.gift,
  };

  static const bgmNormal = SoundAssets.bgmNormal;
  static const bgmFast = SoundAssets.bgmFast;
}
