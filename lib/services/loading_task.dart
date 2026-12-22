import 'dart:async';

import 'package:flutter/widgets.dart';

import '../app/app_assets.dart';
import '../app/widgets/hello_marmot.dart';
import 'audio_service.dart';
import 'save_service.dart';

/// 로딩 화면이 차례로 실행하는 작업 하나.
/// 나중에 서버 동기화·추가 다운로드도 `LoadingTask`를 목록에 더하기만 하면 된다.
class LoadingTask {
  const LoadingTask(this.name, this.weight, this.run);

  /// 로딩 화면에 보이는 이름.
  final String name;

  /// 진행률 비중. 전체 무게 합 중 이 작업의 몫만큼 막대가 찬다.
  final int weight;

  final Future<void> Function(BuildContext context) run;
}

/// 지금 앱의 로딩 작업 목록: 저장 데이터 → 이미지 → 소리.
List<LoadingTask> defaultLoadingTasks() => [
      LoadingTask('저장 데이터를 읽는 중', 2, (_) => SaveService.instance.load()),
      LoadingTask('그림을 불러오는 중', 3, (context) async {
        await Future.wait([
          for (final p in [for (final a in AppAssets.titleImages) AssetImage(a), HelloMarmot.titleFirst(context)])
            precacheImage(p, context, onError: (_, __) {}),
        ]);
      }),
      // 소리는 화면을 누른 뒤에야 나므로 기다리지 않고 뒤에서 받는다.
      LoadingTask('소리를 불러오는 중', 1, (_) async => unawaited(AudioService.instance.preload())),
    ];
