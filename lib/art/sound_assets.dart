// 이 파일은 tools/art/gen_dart.py 가 만든다. 손으로 고치지 말고 스크립트를 다시 돌린다.

/// 소리 에셋 경로. audioplayers `AssetSource`에 그대로 넘기는 `assets/` 기준 상대 경로다.
/// (`Image.asset`처럼 전체 경로가 필요하면 [full].) 모두 22050Hz 16bit 모노 WAV.
class SoundAssets {
  SoundAssets._();

  /// 버튼 탭(나무 똑), 0.07초
  static const button = 'audio/sfx_button.wav';
  /// 칸 열기(풀 부스럭), 0.20초
  static const reveal = 'audio/sfx_reveal.wav';
  /// 쌀과자 놓기(뾱), 0.12초
  static const place = 'audio/sfx_place.wav';
  /// 쌀과자 회수(쏙), 0.12초
  static const pickup = 'audio/sfx_pickup.wav';
  /// 먹이기(오물오물), 0.42초
  static const eat = 'audio/sfx_eat.wav';
  /// 마멋 깨어남(깜짝), 0.40초
  static const alarm = 'audio/sfx_alarm.wav';
  /// 진정 성공(따뜻한 종 두 음), 1.00초
  static const calm = 'audio/sfx_calm.wav';
  /// 도망(다다닥 + 휙), 0.60초
  static const flee = 'audio/sfx_flee.wav';
  /// 하트 잃음(퉁), 0.35초
  static const heartLose = 'audio/sfx_heart_lose.wav';
  /// 별 획득(반짝), 0.70초
  static const star = 'audio/sfx_star.wav';
  /// 승리 징글, 1.70초
  static const win = 'audio/sfx_win.wav';
  /// 마지막 마멋 뒤 남은 칸이 촤르르 열림(올라가는 마림바), 1.50초
  static const sweep = 'audio/sfx_sweep.wav';
  /// 실패(처지는 네 음), 1.70초
  static const lose = 'audio/sfx_lose.wav';

  /// 배경음 보통(104 BPM), 18.46초 — 끝과 처음이 이어지게 만들어 ReleaseMode.loop 로 반복
  static const bgmNormal = 'audio/bgm_normal.wav';
  /// 배경음 빠름(140 BPM, 깜짝 타이머 동안), 13.71초 — 끝과 처음이 이어지게 만들어 ReleaseMode.loop 로 반복
  static const bgmFast = 'audio/bgm_fast.wav';

  /// 효과음 전부(미리 읽기용).
  static const effects = <String>[button, reveal, place, pickup, eat, alarm, calm, flee, heartLose, star, win, sweep, lose];

  /// 미리 읽을 소리 전부.
  static const all = <String>[...effects, bgmNormal, bgmFast];

  /// `assets/` 를 붙인 전체 경로.
  static String full(String path) => 'assets/$path';
}
