import 'package:flutter/material.dart';

import '../screens/loading_screen.dart';
import '../screens/title_screen.dart';
import '../screens/game_flow.dart';
import '../services/audio_service.dart';
import '../services/loading_task.dart';
import 'app_constants.dart';
import 'theme.dart';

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
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      AudioService.instance.resumeBgm();
    } else if (state == AppLifecycleState.paused) {
      AudioService.instance.pauseBgm();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      navigatorKey: _navKey,
      home: LoadingScreen(
        tasks: widget.tasks ?? defaultLoadingTasks(),
        onDone: () => _navKey.currentState?.pushReplacement(fadeRoute(const TitleScreen())),
      ),
    );
  }
}
