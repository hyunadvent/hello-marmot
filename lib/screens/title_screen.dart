import 'package:flutter/material.dart';

import '../app/app_assets.dart';
import '../app/app_constants.dart';
import '../app/widgets/widgets.dart';
import '../services/audio_service.dart';
import '../services/save_service.dart';
import 'game_flow.dart';
import 'lobby_screen.dart';
import 'map_scenery.dart';

/// 타이틀. 화면을 누르면 (첫 실행이면 튜토리얼을 거쳐) 로비로 간다.
class TitleScreen extends StatefulWidget {
  const TitleScreen({super.key});

  @override
  State<TitleScreen> createState() => _TitleScreenState();
}

class _TitleScreenState extends State<TitleScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _blink = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);
  bool _going = false;

  @override
  void initState() {
    super.initState();
    // 타이틀을 보는 동안 다음 화면들의 그림을 읽어 둔다.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      for (final p in [
        ...AppAssets.laterImages,
        ...MapZone.of(SaveService.instance.data.currentStage).imagesNearby,
      ]) {
        if (!mounted) return;
        precacheImage(AssetImage(p), context, onError: (_, __) {});
      }
    });
  }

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
      backgroundColor: Wood.meadowColor,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _start,
        child: MeadowBackdrop(
          child: SafeArea(
            child: Column(
              children: [
                const Spacer(flex: 3),
                // 아래 자리(로고·마멋·버튼)는 web/index.html 의 첫 화면과 같다. 바꾸면 함께 고친다.
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: AspectRatio(aspectRatio: 931 / 220, child: Image.asset(Wood.logo, fit: BoxFit.contain)),
                  ),
                ),
                const Spacer(flex: 2),
                const _MarmotStage(),
                const Spacer(flex: 2),
                // 높이를 못박아 글꼴에 따라 위 그림들의 자리가 달라지지 않게 한다(첫 화면 막대 자리와 같은 54).
                SizedBox(
                  height: 54,
                  child: OverflowBox(
                    maxHeight: double.infinity,
                    child: FadeTransition(
                      opacity: Tween(begin: 0.35, end: 1.0).animate(_blink),
                      child: const WoodBox(
                        radius: 26,
                        depth: 4,
                        padding: EdgeInsets.fromLTRB(26, 8, 26, 10),
                        child: Text('화면을 터치하세요', style: TextStyle(color: Wood.text, fontSize: 21, height: 1.1)),
                      ),
                    ),
                  ),
                ),
                const Spacer(flex: 2),
                SizedBox(
                  height: 30,
                  child: const Text(
                    '버전 ${AppConstants.version}',
                    style: TextStyle(color: Color(0xFFFFF8EA), fontSize: 15, shadows: Wood.outlineShadows),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 손 흔드는 마멋과 발밑 그림자, 둘레 풀밭 장식.
class _MarmotStage extends StatelessWidget {
  const _MarmotStage();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 330,
      height: 236,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          Positioned(
            bottom: 2,
            left: 70,
            child: Container(
              width: 170,
              height: 26,
              decoration: const BoxDecoration(
                color: Color(0x335E7A2E),
                borderRadius: BorderRadius.all(Radius.elliptical(85, 13)),
              ),
            ),
          ),
          const Positioned(bottom: 10, child: HelloMarmot(height: 220)),
          Positioned(left: 0, bottom: 0, child: Image.asset(Wood.decoMushrooms, height: 58)),
          Positioned(left: 64, bottom: 0, child: Image.asset(Wood.decoGrass, height: 28)),
          Positioned(right: 10, bottom: 4, child: Image.asset(Wood.decoDandelion, height: 72)),
          Positioned(right: 64, bottom: 0, child: Image.asset(Wood.decoClover, height: 34)),
          Positioned(left: 30, top: 40, child: Image.asset(Wood.decoSprout, height: 34)),
        ],
      ),
    );
  }
}
