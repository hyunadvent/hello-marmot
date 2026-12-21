import 'dart:async';

import 'package:flutter/material.dart';

import '../app/widgets/wood.dart';
import '../art/marmot_sprite.dart';

/// 광고. 게임 화면은 `AdService.instance.showRewarded(context)`만 부른다.
/// 베타는 가짜 3초 광고 화면. 실제 SDK를 붙일 때 이 클래스를 구현해 `instance`에 끼운다.
abstract class AdService {
  static AdService instance = FakeAdService();

  /// 보상형 광고를 보여 준다. 끝까지 봤으면 true(보상 지급), 중간에 닫으면 false.
  Future<bool> showRewarded(BuildContext context, {String? reason});
}

/// 베타용 가짜 광고(3초 카운트다운 화면).
class FakeAdService implements AdService {
  FakeAdService({this.duration = const Duration(seconds: 3)});
  final Duration duration;

  @override
  Future<bool> showRewarded(BuildContext context, {String? reason}) async {
    final ok = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierLabel: '광고',
      barrierColor: const Color(0xCC2E2214),
      pageBuilder: (_, __, ___) => _FakeAdPage(duration: duration, reason: reason),
    );
    return ok ?? false;
  }
}

class _FakeAdPage extends StatefulWidget {
  const _FakeAdPage({required this.duration, this.reason});
  final Duration duration;
  final String? reason;

  @override
  State<_FakeAdPage> createState() => _FakeAdPageState();
}

class _FakeAdPageState extends State<_FakeAdPage> {
  late int _left = widget.duration.inSeconds.clamp(1, 60);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_left <= 1) {
        t.cancel();
        if (mounted) Navigator.of(context).pop(true);
      } else {
        setState(() => _left--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Material(
        color: Colors.transparent,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 30),
            child: WoodBox(
              radius: 28,
              rimWidth: 6,
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('광고 (베타용 가짜 화면)', style: TextStyle(color: Wood.text, fontSize: 20)),
                  if (widget.reason != null) ...[
                    const SizedBox(height: 4),
                    Text(widget.reason!, style: const TextStyle(color: Wood.textSub, fontSize: 15)),
                  ],
                  const SizedBox(height: 12),
                  const MarmotSprite(pose: MarmotPose.wave, height: 130),
                  const SizedBox(height: 14),
                  Container(
                    width: 74,
                    height: 74,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Wood.yellow,
                      shape: BoxShape.circle,
                      border: Border.all(color: Wood.outline, width: 2.5),
                      boxShadow: const [BoxShadow(color: Wood.rimShade, offset: Offset(0, 4))],
                    ),
                    child: Text('$_left', style: const TextStyle(color: Wood.text, fontSize: 38, height: 1.1)),
                  ),
                  const SizedBox(height: 8),
                  const Text('잠시 뒤 자동으로 닫혀요', style: TextStyle(color: Wood.textSub, fontSize: 13)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
