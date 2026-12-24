import 'package:flutter/material.dart';

import '../screens/loading_screen.dart';
import '../screens/title_screen.dart';
import '../screens/game_flow.dart';
import '../services/audio_service.dart';
import '../services/boot_splash.dart';
import '../services/loading_task.dart';
import '../services/toss_bridge.dart';
import 'app_constants.dart';
import 'theme.dart';
import 'widgets/phone_frame.dart';

/// 앱 뿌리. 로딩 → 타이틀로 이어진다.
class MarmotApp extends StatefulWidget {
  const MarmotApp({super.key, this.tasks});

  /// 테스트에서 로딩 작업을 바꿔 끼울 때 쓴다.
  final List<LoadingTask>? tasks;

  @override
  State<MarmotApp> createState() => _MarmotAppState();
}

class _MarmotAppState extends State<MarmotApp> with WidgetsBindingObserver {
  final _navKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    TossBridge.onBack(_back);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AudioService.instance.resume();
    } else if (state == AppLifecycleState.hidden || state == AppLifecycleState.paused) {
      // 웹은 탭을 가리면 hidden만 온다(paused는 오지 않는다).
      AudioService.instance.pause();
    }
  }

  /// 토스의 뒤로 가기: 창이나 화면을 하나 닫고, 더 닫을 것이 없으면 종료 확인을 띄운다.
  Future<void> _back() async {
    final nav = _navKey.currentState;
    if (nav == null || !await nav.maybePop()) TossBridge.close();
  }

  /// 타이틀로. 웹은 HTML 첫 화면이 덮고 있으므로 바로 바꿔 끼우고, 다 그려진 뒤 첫 화면을 걷는다.
  void _openTitle() {
    final nav = _navKey.currentState;
    if (nav == null) return;
    if (!BootSplash.active) {
      nav.pushReplacement(fadeRoute<void>(const TitleScreen()));
      return;
    }
    nav.pushReplacement(
      PageRouteBuilder<void>(transitionDuration: Duration.zero, pageBuilder: (_, __, ___) => const TitleScreen()),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) => BootSplash.done());
      WidgetsBinding.instance.scheduleFrame();
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      navigatorKey: _navKey,
      builder: (_, child) => PhoneFrame(child: child!),
      home: LoadingScreen(
        tasks: widget.tasks ?? defaultLoadingTasks(),
        onDone: _openTitle,
      ),
    );
  }
}
