import 'dart:async';

import 'package:flutter/material.dart';

import '../app/widgets/widgets.dart';
import '../game/ui/speech_bubble.dart' show keepWords;
import '../services/audio_service.dart';
import '../services/friends.dart';
import '../services/haptic_service.dart';
import '../services/save_service.dart';

const _heartOn = Color(0xFFF0707C), _heartOff = Color(0xFFDCC4A4);

/// 굴 왼쪽 위의 간식 단추. 만난 친구가 있을 때만 놓는다.
class TreatPill extends StatelessWidget {
  const TreatPill({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '친구에게 간식 대접하기',
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: WoodPill(
        padding: const EdgeInsets.fromLTRB(9, 4, 13, 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/images/burrow/snack.webp', height: 24, filterQuality: FilterQuality.medium),
            const SizedBox(width: 5),
            const PillText(Text('친구 간식', style: TextStyle(color: Wood.text, fontSize: 16, height: 1.1))),
          ],
        ),
      ),
    ),
  );
}

/// 친한 정도를 하트 넷으로 보인다.
class BondHearts extends StatelessWidget {
  const BondHearts({super.key, required this.bond, this.size = 22});
  final Bond bond;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 1; i < Bond.values.length; i++)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 1),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: i <= bond.index ? 1.0 : 0.0),
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutBack,
            builder:
                (_, v, __) => Transform.scale(
                  scale: 0.86 + 0.14 * v,
                  child: Icon(
                    Icons.favorite_rounded,
                    size: size,
                    color: Color.lerp(_heartOff, _heartOn, v.clamp(0.0, 1.0)),
                  ),
                ),
          ),
        ),
    ],
  );
}

/// 만난 친구에게 별로 간식을 대접하는 창. 몇 번이든 대접할 수 있다.
Future<void> showFriendTreat(BuildContext context) {
  final met = SaveService.instance.data.friends.met;
  if (met.isEmpty) return Future.value();
  // 날마다 다른 친구가 먼저 나와 있다.
  final now = SaveService.now();
  final day = DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
  return showMarmotPopup<void>(
    context,
    title: '친구에게 간식 대접',
    child: _Treat(first: day % met.length),
    actions: (ctx) => [SecondaryButton(label: '닫기', green: false, onPressed: () => Navigator.pop(ctx))],
  );
}

class _Treat extends StatefulWidget {
  const _Treat({required this.first});
  final int first;

  @override
  State<_Treat> createState() => _TreatState();
}

class _TreatState extends State<_Treat> {
  final _save = SaveService.instance;
  final _sparks = SparkController();
  late int _at = widget.first;

  /// 남은 장면(그림, 밀리초)과 지금 장면. null이면 평소처럼 손을 흔든다.
  final List<(String, int)> _scenes = [];
  String? _scene;
  Timer? _timer;

  /// 간식을 다 먹을 때까지 단추를 쉰다.
  bool _eating = false;
  TreatResult? _last;
  String? _say;

  /// 먹기 전에는 하트를 채우지 않는다.
  Bond? _heldBond;

  MarmotFriend get _friend => _save.data.friends.met[_at];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  void _load() {
    final f = _friend;
    for (final p in [
      for (var i = 0; i < 6; i++) f.eat(i),
      for (var i = 0; i < 3; i++) f.dance(i),
      for (var i = 0; i < 2; i++) f.heart(i),
    ]) {
      precacheImage(AssetImage(p), context, onError: (_, __) {});
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _sparks.dispose();
    super.dispose();
  }

  void _turn(int by) {
    if (_eating) return;
    AudioService.instance.playSfx(Sfx.button);
    _timer?.cancel();
    final n = _save.data.friends.met.length;
    setState(() {
      _at = (_at + by) % n;
      _scenes.clear();
      _scene = _say = null;
      _last = null;
    });
    _load();
  }

  Future<void> _give() async {
    if (_eating) return;
    final f = _friend, still = MediaQuery.disableAnimationsOf(context);
    _timer?.cancel();
    setState(() {
      _eating = true;
      _heldBond = _save.data.friends.bondOf(f);
      _say = null;
    });
    final r = await _save.treatFriend(f);
    if (!mounted) return;
    if (r == null) return setState(() => _eating = false);
    AudioService.instance.playSfx(Sfx.pickup);
    HapticService.instance.light();
    _last = r;
    _scenes
      ..clear()
      ..addAll(
        still
            ? [(f.eat(5), 1200)]
            : [
              (f.eat(0), 520),
              (f.eat(1), 260),
              (f.eat(2), 340),
              for (var i = 0; i < 3; i++) ...[(f.eat(3), 190), (f.eat(4), 190)],
              (f.eat(5), 900),
              if (r.bond.index >= Bond.close.index)
                for (var i = 0; i < 3; i++) ...[
                  (f.dance(0), 230),
                  (f.dance(1), 130),
                  (f.dance(2), 230),
                  (f.dance(1), 130),
                ],
              if (r.bond == Bond.best) ...[(f.heart(0), 380), (f.heart(1), 1300)],
            ],
      );
    _next();
  }

  void _next() {
    if (!mounted) return;
    if (_scenes.isEmpty) return setState(() => _scene = null);
    final f = _friend;
    final (p, ms) = _scenes.removeAt(0);
    setState(() => _scene = p);
    if (p == f.eat(2)) AudioService.instance.playSfx(Sfx.eat);
    if (p == f.eat(5)) _full();
    _timer = Timer(Duration(milliseconds: ms), _next);
  }

  /// 다 먹었다: 말을 하고, 더 친해졌으면 하트가 하나 찬다.
  void _full() {
    final r = _last!;
    setState(() {
      _eating = false;
      _heldBond = null;
      _say = r.say;
    });
    if (!r.levelUp) return;
    AudioService.instance.playSfx(Sfx.friend);
    HapticService.instance.finale();
    if (MediaQuery.disableAnimationsOf(context)) return;
    _sparks.burst(const Offset(140, 90), reach: 120, count: 18);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _save,
      builder: (context, _) {
        final d = _save.data, f = _friend, many = d.friends.met.length > 1;
        final n = d.friends.treatsOf(f), bond = _heldBond ?? Bond.of(n), next = bond.next;
        const cost = FriendBook.treatCost;
        final short = cost - d.spendableStars;
        final left = d.starsToGoal(cost), goal = d.burrow.goal;
        final name = goal?.room?.label ?? goal?.item?.name;
        final note =
            short > 0
                ? '별은 판을 깨거나 오늘 할 일을 하면 모여요.'
                : left == null
                ? '가진 별 ${d.spendableStars}개'
                : left == 0
                ? '대접해도 "$name" 살 별은 남아요.'
                : '대접하면 "$name"까지 별 $left개가 더 필요해요.';
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 178,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  if (_scene != null && !_eating) const SunRays(size: 236),
                  if (_scene case final p?)
                    Image.asset(
                      p,
                      height: 172,
                      gaplessPlayback: true,
                      filterQuality: FilterQuality.medium,
                      excludeFromSemantics: true,
                    )
                  else
                    FriendSprite(key: ValueKey(f), friend: f, height: 172),
                  Positioned.fill(child: IgnorePointer(child: SparkLayer(controller: _sparks))),
                  if (many) ...[
                    Align(alignment: Alignment.centerLeft, child: _arrow(Icons.chevron_left_rounded, '앞 친구', -1)),
                    Align(alignment: Alignment.centerRight, child: _arrow(Icons.chevron_right_rounded, '다음 친구', 1)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(f.label, style: const TextStyle(fontSize: 22, height: 1.2)),
                const SizedBox(width: 8),
                Semantics(
                  label: '친한 정도 ${Bond.values.length - 1}단계 중 ${bond.index}',
                  child: BondHearts(bond: bond),
                ),
              ],
            ),
            const SizedBox(height: 4),
            // 말이 바뀌어도 창 크기가 흔들리지 않게 두 줄 자리를 늘 둔다.
            SizedBox(
              height: 46,
              child: Center(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    keepWords(
                      _eating
                          ? '냠냠...'
                          : _say != null
                          ? '"$_say"'
                          : next == null
                          ? bond.label
                          : '${bond.label}\n간식 ${next.treats - n}번이면 더 친해져요.',
                    ),
                    style: const TextStyle(fontSize: 16, height: 1.35),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            PrimaryButton(
              label: short > 0 ? '별 $short개가 더 필요해요' : '별 $cost개로 간식 주기',
              icon: short > 0 ? null : Icons.star_rounded,
              height: 52,
              fontSize: 20,
              onPressed: short > 0 || _eating ? null : _give,
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(note, maxLines: 1, style: const TextStyle(color: Wood.textSub, fontSize: 14, height: 1.2)),
            ),
          ],
        );
      },
    );
  }

  Widget _arrow(IconData icon, String tip, int by) => Opacity(
    opacity: _eating ? 0.4 : 1,
    child: RoundIconButton(icon: icon, size: 44, tooltip: tip, onPressed: () => _turn(by)),
  );
}
