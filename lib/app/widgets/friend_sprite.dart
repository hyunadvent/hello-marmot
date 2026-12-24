import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../services/friends.dart';

/// 마멋 친구. 손을 흔들고, 가만히 있다가 눈을 깜빡인다(장면마다 따로 그린 네 장을 바꿔 끼운다).
class FriendSprite extends StatefulWidget {
  const FriendSprite({super.key, required this.friend, required this.height, this.waving = false, this.still = false});

  final MarmotFriend friend;
  final double height;

  /// 쉬지 않고 계속 손을 흔든다(등장 팝업).
  final bool waving;

  /// 움직이지 않는다(도감 칸).
  final bool still;

  @override
  State<FriendSprite> createState() => _FriendSpriteState();
}

class _FriendSpriteState extends State<FriendSprite> {
  static const _wave = [(2, 170), (3, 170), (2, 170), (3, 170), (2, 170), (3, 170)];

  final _random = Random();
  final List<(int, int)> _queue = [..._wave];
  Timer? _timer;
  int _frame = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.still || _timer != null || MediaQuery.disableAnimationsOf(context)) return;
    _load();
    _timer = Timer(const Duration(milliseconds: 500), _next);
  }

  void _load() {
    for (var i = 0; i < MarmotFriend.frames; i++) {
      precacheImage(AssetImage(widget.friend.frame(i)), context, onError: (_, __) {});
    }
  }

  @override
  void didUpdateWidget(FriendSprite old) {
    super.didUpdateWidget(old);
    if (old.friend != widget.friend && !widget.still) {
      _load();
      _queue
        ..clear()
        ..addAll(_wave);
    }
  }

  void _next() {
    if (!mounted) return;
    if (_queue.isEmpty) {
      if (widget.waving) {
        _queue.addAll(_wave);
      } else {
        for (var i = 0; i < 2 + _random.nextInt(2); i++) {
          _queue
            ..add((0, 1100 + _random.nextInt(1400)))
            ..add((1, 130));
        }
        _queue
          ..add((0, 500))
          ..addAll(_wave);
      }
    }
    final (f, ms) = _queue.removeAt(0);
    if (f != _frame) setState(() => _frame = f);
    _timer = Timer(Duration(milliseconds: ms), _next);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Image.asset(
    widget.friend.frame(_frame),
    height: widget.height,
    fit: BoxFit.contain,
    gaplessPlayback: true,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
  );
}
