import 'package:flutter/material.dart';

import '../app/widgets/widgets.dart';
import '../services/audio_service.dart';
import '../services/friends.dart';
import '../services/haptic_service.dart';
import '../services/save_service.dart';

/// 새 친구가 찾아왔다: 그림자로 나타나 똑똑 두드리고, 뿅 하고 모습을 드러낸다.
Future<void> showFriendArrival(BuildContext context, MarmotFriend friend) {
  for (var i = 0; i < MarmotFriend.frames; i++) {
    precacheImage(AssetImage(friend.frame(i)), context, onError: (_, __) {});
  }
  AudioService.instance.playSfx(Sfx.friend);
  final book = SaveService.instance.data.friends;
  return showMarmotPopup<void>(
    context,
    title: '새 친구가 왔어요!',
    barrierDismissible: false,
    child: _Arrival(friend: friend, count: book.met.length),
    actions: (ctx) => [PrimaryButton(label: '반가워!', height: 54, fontSize: 22, onPressed: () => Navigator.pop(ctx))],
  );
}

class _Arrival extends StatefulWidget {
  const _Arrival({required this.friend, required this.count});
  final MarmotFriend friend;
  final int count;

  @override
  State<_Arrival> createState() => _ArrivalState();
}

class _ArrivalState extends State<_Arrival> with SingleTickerProviderStateMixin {
  // 앞 420ms는 그림자가 두 번 들썩이고(똑똑), 그 뒤에 뿅.
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));
  final _sparks = SparkController();
  bool _open = false;

  @override
  void initState() {
    super.initState();
    _c.addListener(() {
      if (_open || _c.value < 0.42) return;
      setState(() => _open = true);
      HapticService.instance.finale();
      _sparks
        ..burst(const Offset(140, 96), reach: 120, count: 18)
        ..burst(const Offset(140, 96), reach: 70, count: 10, delay: 0.12, ring: false);
    });
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    _sparks.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.friend;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 280,
          height: 190,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              if (_open) const SunRays(size: 260),
              AnimatedBuilder(
                animation: _c,
                builder: (_, __) {
                  final v = _c.value;
                  if (!_open) {
                    final knock = (v / 0.42 * 2) % 1;
                    return Transform.translate(
                      offset: Offset(0, -10 * (knock < 0.5 ? knock * 2 : (1 - knock) * 2)),
                      child: FriendShadow(friend: f, height: 168),
                    );
                  }
                  final t = Curves.elasticOut.transform(((v - 0.42) / 0.58).clamp(0.0, 1.0));
                  return Transform.scale(
                    scale: 0.6 + 0.4 * t,
                    alignment: Alignment.bottomCenter,
                    child: FriendSprite(friend: f, height: 172, waving: true),
                  );
                },
              ),
              Positioned.fill(child: SparkLayer(controller: _sparks)),
            ],
          ),
        ),
        const SizedBox(height: 6),
        AnimatedOpacity(
          opacity: _open ? 1 : 0,
          duration: const Duration(milliseconds: 260),
          child: Column(
            children: [
              Text(f.label, style: const TextStyle(fontFamily: 'Jua', fontSize: 26, height: 1.2, color: Wood.text)),
              const SizedBox(height: 4),
              Text(
                '"${f.hello}"',
                textAlign: TextAlign.center,
                style: const TextStyle(fontFamily: 'Jua', fontSize: 16, color: Wood.text),
              ),
              const SizedBox(height: 4),
              Text(
                '친구 도감 ${widget.count}/${MarmotFriend.values.length}',
                style: const TextStyle(fontFamily: 'Jua', fontSize: 14, color: Wood.textSub),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 아직 못 만난 친구의 그림자.
class FriendShadow extends StatelessWidget {
  const FriendShadow({super.key, required this.friend, required this.height, this.color = const Color(0xFFB08D68)});
  final MarmotFriend friend;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) => ColorFiltered(
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    child: Image.asset(friend.frame(0), height: height, gaplessPlayback: true, excludeFromSemantics: true),
  );
}
