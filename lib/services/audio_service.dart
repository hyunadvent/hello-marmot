import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../app/app_assets.dart';
import 'save_service.dart';

/// 효과음 종류. 파일 경로는 `lib/app/app_assets.dart`에서 연결한다.
enum Sfx {
  button, reveal, place, pickup, eat, alarm, calm, flee, heartLose, win, lose, star, sweep, //
  combo1, combo2, combo3, combo4, combo5, combo6, combo7, combo8, //
  revealMany, peek, star1, star2, star3, finale, friend, gift;

  /// 연속으로 [n]번째(1부터) 먹였을 때의 소리. 여덟 번째부터는 가장 높은 음.
  static Sfx combo(int n) => values[combo1.index + n.clamp(1, 8) - 1];

  /// 결과 화면의 [n]번째(1~3) 별.
  static Sfx starAt(int n) => values[star1.index + n.clamp(1, 3) - 1];
}

/// 배경음·효과음. 어디서든 `AudioService.instance`.
/// 파일이 없거나 재생에 실패해도 앱은 멈추지 않고 조용히 넘어간다.
class AudioService {
  AudioService._();
  static final AudioService instance = AudioService._();

  /// 테스트처럼 소리 장치가 없는 곳에서 끈다.
  bool disabled = false;

  AudioPlayer? _bgm;
  bool _wantBgm = false;
  bool _fast = false;
  String? _playing;

  /// 다른 앱으로 넘어가 있는 동안 true. 그동안은 아무 소리도 새로 내지 않는다.
  bool _away = false;
  final _sfx = <AudioPlayer>{};

  /// 로딩 작업 3번: 소리 파일을 미리 읽는다.
  ///
  /// 웹에서는 파일마다 내려받기 한 번이라, 하나씩 기다리면 왕복 시간(약 0.2초)이 파일 수만큼 쌓인다.
  /// 그래서 효과음(작은 파일들)은 한꺼번에 받고, 큰 배경음 두 개는 기다리지 않고 뒤에서 받는다
  /// (배경음은 재생할 때 스트리밍되므로 미리 받기가 끝나지 않아도 된다).
  Future<void> preload() async {
    if (disabled) return;
    Future<void> load(String p) async {
      try {
        await AudioCache.instance.load(p);
      } catch (_) {}
    }

    unawaited(load(AppAssets.bgmNormal).then((_) => load(AppAssets.bgmFast)));
    await Future.wait([for (final p in AppAssets.sfxPaths.values) load(p)]).timeout(
      const Duration(seconds: 3),
      onTimeout: () => const [],
    );
  }

  /// 배경음 시작. [fast] true면 빠른 곡(깜짝 타이머 동안).
  Future<void> playBgm({bool fast = false}) async {
    _wantBgm = true;
    _fast = fast;
    await _syncBgm();
  }

  /// 배경음 속도 전환(보통 ↔ 빠름).
  Future<void> setBgmFast(bool fast) async {
    if (_fast == fast) return;
    _fast = fast;
    if (_wantBgm) await _syncBgm();
  }

  Future<void> stopBgm() async {
    _wantBgm = false;
    _playing = null;
    if (disabled) return;
    try {
      await _bgm?.stop();
    } catch (_) {}
  }

  /// 앱이 가려지면 배경음과 울리던 효과음을 바로 멈춘다.
  Future<void> pause() async {
    _away = true;
    if (disabled) return;
    final ringing = _sfx.toList();
    _sfx.clear();
    await Future.wait([
      _quiet(() async => _bgm?.pause()),
      for (final p in ringing) _quiet(p.dispose),
    ]);
  }

  /// 돌아오면 배경음을 멈춘 자리에서 이어 튼다.
  Future<void> resume() async {
    _away = false;
    if (_wantBgm) await _syncBgm();
  }

  Future<void> _quiet(Future<void> Function() f) async {
    try {
      await f();
    } catch (_) {}
  }

  /// 설정(배경음 켜기/끄기)이 바뀌었을 때 부른다.
  Future<void> applySettings() => _syncBgm();

  Future<void> _syncBgm() async {
    if (disabled) return;
    try {
      final on = _wantBgm && !_away && SaveService.instance.settings.bgm;
      if (!on) {
        await _bgm?.pause();
        return;
      }
      final path = _fast ? AppAssets.bgmFast : AppAssets.bgmNormal;
      if (_playing == path) {
        await _bgm?.resume();
        return;
      }
      _bgm ??= AudioPlayer();
      await _bgm!.setReleaseMode(ReleaseMode.loop);
      await _bgm!.setVolume(0.5);
      await _bgm!.play(AssetSource(path));
      _playing = path;
    } catch (e) {
      if (kDebugMode) debugPrint('배경음 재생 실패: $e');
    }
  }

  /// 효과음 한 번.
  Future<void> playSfx(Sfx sfx) async {
    if (disabled || _away || !SaveService.instance.settings.sfx) return;
    final path = AppAssets.sfxPaths[sfx];
    if (path == null) return;
    try {
      final p = AudioPlayer();
      _sfx.add(p);
      p.onPlayerComplete.listen((_) {
        if (_sfx.remove(p)) p.dispose();
      });
      await p.play(AssetSource(path));
    } catch (e) {
      if (kDebugMode) debugPrint('효과음 재생 실패: $e');
    }
  }
}
