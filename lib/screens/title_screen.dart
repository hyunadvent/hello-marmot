import 'package:flutter/material.dart';

import '../app/app_assets.dart';
import '../app/app_constants.dart';
import '../app/palette.dart';
import '../app/theme.dart';
import '../app/widgets/widgets.dart';
import '../art/marmot_sprite.dart';
import '../services/audio_service.dart';
import '../services/save_service.dart';
import 'game_flow.dart';
import 'lobby_screen.dart';

/// 타이틀. 화면을 누르면 (첫 실행이면 튜토리얼을 거쳐) 로비로 간다.
class TitleScreen extends StatefulWidget {
  const TitleScreen({super.key});

  @override
  State<TitleScreen> createState() => _TitleScreenState();
}

class _TitleScreenState extends State<TitleScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _blink =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  bool _going = false;

  @override
  void dispose() {
    _blink.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (_going) return;
    _going = true;
    AudioService.instance.playBgm(); // 브라우저는 사용자 터치 뒤에야 소리를 낼 수 있다.
    AudioService.instance.playSfx(Sfx.button);
    final nav = Navigator.of(context);
    if (!SaveService.instance.data.tutorialDone) {
      await GameFlow.playTutorial(context);
    }
    if (!mounted) return;
    nav.pushReplacement(fadeRoute(const LobbyScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _start,
        child: GridBackdrop(
          grassHeight: 110,
          child: SafeArea(
            child: Column(
              children: [
                const Spacer(flex: 2),
                const Icon(Icons.local_florist_rounded, color: Palette.clover, size: 36),
                const SizedBox(height: 4),
                if (AppAssets.logoImage != null)
                  Image.asset(AppAssets.logoImage!, width: 300)
                else ...[
                  const OutlinedText('헬로우', fontSize: 52, fill: Palette.riceCracker),
                  const OutlinedText('마멋', fontSize: 72, fill: Palette.fur),
                ],
                const SizedBox(height: 12),
                const MarmotSprite(pose: MarmotPose.wave, height: 190),
                const Spacer(flex: 2),
                FadeTransition(
                  opacity: Tween(begin: 0.25, end: 1.0).animate(_blink),
                  child: const Text('화면을 터치하세요',
                      style: TextStyle(color: Palette.outline, fontSize: 20, fontWeight: FontWeight.w900)),
                ),
                const SizedBox(height: 120),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: ColoredBox(
        color: Palette.grass,
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 28,
            child: Center(
              child: Text('${AppConstants.appName} 베타 0.1.0',
                  style: AppText.sub.copyWith(color: Palette.cream, fontSize: 12)),
            ),
          ),
        ),
      ),
    );
  }
}
