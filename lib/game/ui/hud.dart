import '../../app/widgets/wood.dart';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/palette.dart';
import '../../art/art_assets.dart';
import '../../art/marmot_sprite.dart';
import '../../services/audio_service.dart';
import 'game_art.dart';
import 'game_controller.dart';

const _jua = 'Jua';

/// 튜토리얼 손가락이 가리킬 HUD 자리.
class HudKeys {
  final pouch = GlobalKey();
  final hearts = GlobalKey();
  final pass = GlobalKey();
  final hint = GlobalKey();
  final undo = GlobalKey();
}

String formatTime(int s) => '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

/// 크림 알약 바탕(굵은 갈색 외곽선).
class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(12, 4, 12, 7)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    // 나무 테 크림 알약(9-조각). 높이 44 고정.
    return Container(
      height: 44,
      padding: padding,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        image: DecorationImage(image: AssetImage(GameArt.hudPill), centerSlice: GameArt.hudPillSlice),
      ),
      child: child,
    );
  }
}

class _Fit extends StatelessWidget {
  const _Fit({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

/// 상단: 하트 3 · 쌀과자 주머니 · 경과 시간 · 일시정지.
class TopHud extends StatelessWidget {
  const TopHud({super.key, required this.controller, required this.keys, required this.title, required this.onPause});

  final GameController controller;
  final HudKeys keys;
  final String title;
  final VoidCallback onPause;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final pouch = c.pouch;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LayoutBuilder(
            // 좁은 화면에서는 한 줄 전체를 같은 비율로 줄인다.
            builder:
                (context, box) => FittedBox(
                  fit: BoxFit.scaleDown,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: box.maxWidth),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _Fit(
                              child: _Pill(
                                key: keys.hearts,
                                padding: const EdgeInsets.fromLTRB(11, 4, 11, 7),
                                child: _ShakeOnChange(
                                  serial: c.heartLostSerial,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      for (var i = 0; i < c.maxHearts; i++)
                                        Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 1),
                                          child: AnimatedSwitcher(
                                            duration: const Duration(milliseconds: 250),
                                            transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
                                            child: Image.asset(
                                              i < c.hearts ? ArtAssets.heartFull : ArtAssets.heartEmpty,
                                              key: ValueKey(i < c.hearts),
                                              width: 27,
                                              height: 27,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            _Fit(
                              child: _Pill(
                                key: keys.pouch,
                                padding: const EdgeInsets.fromLTRB(9, 4, 13, 7),
                                child: _Bump(
                                  value: pouch,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Image.asset(ArtAssets.riceBag, width: 28, height: 30),
                                      const SizedBox(width: 4),
                                      PillText(
                                        Text(
                                          'x$pouch',
                                          style: TextStyle(
                                            fontFamily: _jua,
                                            fontSize: 21,
                                            height: 1.1,
                                            color: pouch < 0 ? Palette.heart : Palette.outline,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 12),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _Fit(
                              child: _Pill(
                                padding: const EdgeInsets.fromLTRB(10, 4, 14, 7),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Image.asset(GameArt.iconStopwatch, width: 26, height: 27),
                                    const SizedBox(width: 5),
                                    ValueListenableBuilder<int>(
                                      valueListenable: c.seconds,
                                      builder:
                                          (_, s, __) => PillText(
                                            Text(
                                              formatTime(s),
                                              style: const TextStyle(
                                                fontFamily: _jua,
                                                fontSize: 20,
                                                height: 1.1,
                                                color: Palette.outline,
                                              ),
                                            ),
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            _RoundButton(icon: GameArt.iconPause, size: 44, onTap: onPause, semantic: '일시정지'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
          ),
          const SizedBox(height: 4),
          _TitleRibbon(title: title),
          const SizedBox(height: 2),
          _RemainingRow(controller: c),
        ],
      ),
    );
  }
}

/// [value]가 바뀔 때마다 통 튀는 자식(주머니·남은 마멋 수).
class _Bump extends StatefulWidget {
  const _Bump({required this.value, required this.child});
  final int value;
  final Widget child;

  @override
  State<_Bump> createState() => _BumpState();
}

class _BumpState extends State<_Bump> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 340), value: 1);
  }

  @override
  void didUpdateWidget(_Bump old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, child) => Transform.scale(scale: 1 + 0.22 * sin(pi * _c.value) * (1 - 0.4 * _c.value), child: child),
    child: widget.child,
  );
}

/// 하단: 실행 취소 · 힌트 · 기다리기(타이머 중에만).
class BottomHud extends StatelessWidget {
  const BottomHud({super.key, required this.controller, required this.keys});

  final GameController controller;
  final HudKeys keys;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final showPass = c.timerRunning && (c.game?.isPlaying ?? false);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _HudButton(
            key: keys.undo,
            asset: GameArt.iconUndo,
            label: '되돌리기',
            badge: c.undoUsed ? 0 : 1,
            enabled: c.canUndo,
            onTap: c.undo,
          ),
          _HudButton(
            key: keys.hint,
            asset: GameArt.iconBulb,
            label: '힌트',
            enabled: !c.busy && !c.cheering && (c.game?.isPlaying ?? true),
            onTap: c.requestHint,
          ),
          if (showPass) SizedBox(key: keys.pass, width: 84, child: _PassButton(enabled: c.canPass, onTap: c.pass)),
        ],
      ),
    );
  }
}

class _HudButton extends StatelessWidget {
  const _HudButton({
    super.key,
    required this.asset,
    required this.label,
    required this.enabled,
    required this.onTap,
    this.badge,
  });

  /// 남은 횟수 딱지(없으면 안 보인다).
  final int? badge;
  final String asset;
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 86,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                _RoundButton(icon: asset, size: 62, onTap: enabled ? onTap : null, semantic: label),
                if (badge != null)
                  Positioned(
                    right: -5,
                    top: -3,
                    child: IgnorePointer(
                      child: Container(
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: badge! > 0 ? const Color(0xFFE0705C) : const Color(0xFFB79B7E),
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFFFFF8EA), width: 2),
                        ),
                        child: Text(
                          '$badge',
                          style: const TextStyle(fontFamily: _jua, fontSize: 14, height: 1.1, color: Color(0xFFFFF8EA)),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 1),
            Text(
              label,
              style: TextStyle(
                fontFamily: _jua,
                fontSize: 15,
                color: const Color(0xFFFFFAF0),
                shadows: _outlineShadows,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 기다리기: 쌀과자 노랑 알약 버튼.
class _PassButton extends StatelessWidget {
  const _PassButton({required this.enabled, required this.onTap});
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Pressable(
          onTap: enabled ? onTap : null,
          child: WoodBox(
            width: 84,
            height: 54,
            radius: 27,
            fill: enabled ? Wood.yellow : Wood.creamDeep,
            child: Center(
              child: Text(
                '기다리기',
                style: TextStyle(fontFamily: _jua, fontSize: 17, color: enabled ? Wood.text : Wood.textSub),
              ),
            ),
          ),
        ),
        const SizedBox(height: 2),
        const Text(
          '한 턴 보내기',
          style: TextStyle(fontFamily: _jua, fontSize: 13.5, color: Color(0xFFFFF8EA), shadows: Wood.outlineShadows),
        ),
      ],
    );
  }
}

const _outlineShadows = [
  Shadow(color: Color(0xFF7A5030), offset: Offset(0, 1.6)),
  Shadow(color: Color(0xFF7A5030), offset: Offset(1.4, 0)),
  Shadow(color: Color(0xFF7A5030), offset: Offset(-1.4, 0)),
  Shadow(color: Color(0xFF7A5030), offset: Offset(0, -1.4)),
  Shadow(color: Color(0xFF7A5030), offset: Offset(1, 1)),
  Shadow(color: Color(0xFF7A5030), offset: Offset(-1, 1)),
];

/// 나무 리본 위 제목(오른쪽 위에 잎 장식).
/// 판 위: 덩치별 남은 마멋 수(그 판에 나오는 덩치만).
class _RemainingRow extends StatelessWidget {
  const _RemainingRow({required this.controller});
  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final weights = [
      for (final w in const [1, 2, 3])
        if (c.totalOf(w) > 0) w,
    ];
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final w in weights)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: _Pill(
                padding: const EdgeInsets.fromLTRB(7, 2, 12, 5),
                child: _Bump(
                  value: c.remainingOf(w),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // 그림 위쪽이 비어 있어 살짝 올려야 알약 가운데에 앉는다.
                      Transform.translate(
                        offset: const Offset(0, -2),
                        child: SizedBox(
                          width: 34,
                          height: 34,
                          child: Image.asset(ArtAssets.fed(MarmotSize.fromWeight(w)), fit: BoxFit.contain),
                        ),
                      ),
                      const SizedBox(width: 3),
                      PillText(
                        Text(
                          'x${c.remainingOf(w)}',
                          style: TextStyle(
                            fontFamily: _jua,
                            fontSize: 19,
                            height: 1.1,
                            color: c.remainingOf(w) == 0 ? Palette.grassDark : Palette.outline,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (c.pairs)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: _Pill(
                padding: const EdgeInsets.fromLTRB(12, 1, 12, 5),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(ArtAssets.heartFull, width: 20),
                    const SizedBox(width: 4),
                    const Text(
                      '둘씩 짝꿍',
                      style: TextStyle(fontFamily: _jua, fontSize: 17, height: 1.1, color: Palette.outline),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TitleRibbon extends StatelessWidget {
  const _TitleRibbon({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          height: 44,
          constraints: const BoxConstraints(minWidth: 236, maxWidth: 330),
          padding: const EdgeInsets.fromLTRB(54, 7, 54, 13),
          decoration: const BoxDecoration(
            image: DecorationImage(image: AssetImage(GameArt.ribbon), centerSlice: GameArt.ribbonSlice),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              title,
              maxLines: 1,
              style: const TextStyle(
                fontFamily: _jua,
                fontSize: 19,
                height: 1.1,
                color: Color(0xFFFFF8EA),
                shadows: _outlineShadows,
              ),
            ),
          ),
        ),
        Positioned(right: 30, top: -9, child: IgnorePointer(child: Image.asset(GameArt.leafPair, height: 22))),
      ],
    );
  }
}

/// 나무 테 둥근 버튼 + 아이콘.
class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.size, required this.onTap, required this.semantic});
  final String icon;
  final double size;
  final VoidCallback? onTap;
  final String semantic;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semantic,
      child: _Pressable(
        onTap: onTap,
        child: SizedBox(
          width: size,
          height: size / GameArt.roundBtnAspect,
          child: Stack(
            children: [
              Positioned.fill(child: Image.asset(GameArt.roundBtn, gaplessPlayback: true)),
              Positioned(
                left: size * 0.2,
                top: size * 0.2,
                width: size * 0.6,
                height: size * 0.6,
                child: Image.asset(icon, gaplessPlayback: true),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pressable extends StatefulWidget {
  const _Pressable({required this.child, required this.onTap});
  final Widget child;
  final VoidCallback? onTap;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap:
          widget.onTap == null
              ? null
              : () {
                AudioService.instance.playSfx(Sfx.button);
                widget.onTap!();
              },
      child: AnimatedScale(scale: _down ? 0.9 : 1, duration: const Duration(milliseconds: 70), child: widget.child),
    );
  }
}

/// [serial]이 바뀌면 좌우로 흔든다(하트 잃음).
class _ShakeOnChange extends StatelessWidget {
  const _ShakeOnChange({required this.serial, required this.child});
  final int serial;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(serial),
      tween: Tween(begin: serial == 0 ? 1.0 : 0.0, end: 1.0),
      duration: const Duration(milliseconds: 500),
      builder:
          (context, t, child) => Transform.translate(offset: Offset(sin(t * pi * 6) * (1 - t) * 8, 0), child: child),
      child: child,
    );
  }
}
