import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/palette.dart';
import '../../art/art_assets.dart';
import 'game_controller.dart';

const _jua = 'Jua';

/// 튜토리얼 손가락이 가리킬 HUD 자리.
class HudKeys {
  final pouch = GlobalKey();
  final hearts = GlobalKey();
  final riceMode = GlobalKey();
  final pass = GlobalKey();
  final hint = GlobalKey();
  final undo = GlobalKey();
}

String formatTime(int s) => '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

/// 크림 알약 바탕(굵은 갈색 외곽선).
class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.child, this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 4)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Palette.cream,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Palette.outline, width: 3),
        boxShadow: const [BoxShadow(color: Color(0x33000000), offset: Offset(0, 3))],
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
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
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
                                              width: 30,
                                              height: 30,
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
                                padding: const EdgeInsets.fromLTRB(4, 3, 10, 3),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Image.asset(ArtAssets.riceBag, width: 30, height: 30),
                                    const SizedBox(width: 2),
                                    Text(
                                      'x$pouch',
                                      style: TextStyle(
                                        fontFamily: _jua,
                                        fontSize: 22,
                                        height: 1.1,
                                        color: pouch < 0 ? Palette.heart : Palette.outline,
                                      ),
                                    ),
                                  ],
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
                                padding: const EdgeInsets.fromLTRB(4, 3, 10, 3),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Image.asset(ArtAssets.clock, width: 28, height: 28),
                                    const SizedBox(width: 3),
                                    ValueListenableBuilder<int>(
                                      valueListenable: c.seconds,
                                      builder:
                                          (_, s, __) => Text(
                                            formatTime(s),
                                            style: const TextStyle(
                                              fontFamily: _jua,
                                              fontSize: 20,
                                              height: 1.1,
                                              color: Palette.outline,
                                            ),
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            _ImageButton(asset: ArtAssets.pause, size: 46, onTap: onPause, semantic: '일시정지'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(
              fontFamily: _jua,
              fontSize: 18,
              color: Palette.cream,
              shadows: [
                Shadow(color: Palette.outline, offset: Offset(0, 2), blurRadius: 0),
                Shadow(color: Palette.outline, offset: Offset(1.5, 0), blurRadius: 0),
                Shadow(color: Palette.outline, offset: Offset(-1.5, 0), blurRadius: 0),
                Shadow(color: Palette.outline, offset: Offset(0, -1.5), blurRadius: 0),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 하단: 실행 취소 · 힌트 · 쌀과자 모드 · 기다리기(타이머 중에만).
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
            asset: ArtAssets.undo,
            label: c.undoUsed ? '취소 0' : '취소 1',
            enabled: c.canUndo,
            onTap: c.undo,
          ),
          _HudButton(key: keys.hint, asset: ArtAssets.hint, label: '힌트', enabled: !c.busy, onTap: c.requestHint),
          _HudButton(
            key: keys.riceMode,
            asset: c.riceMode ? ArtAssets.crackerModeOn : ArtAssets.crackerMode,
            label: c.riceMode ? '쌀과자 켬' : '쌀과자 모드',
            enabled: true,
            highlight: c.riceMode,
            onTap: c.toggleRiceMode,
          ),
          SizedBox(
            key: keys.pass,
            width: 84,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
              child:
                  showPass
                      ? _PassButton(key: const ValueKey('pass'), enabled: c.canPass, onTap: c.pass)
                      : const SizedBox(key: ValueKey('none'), height: 70),
            ),
          ),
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
    this.highlight = false,
  });

  final String asset;
  final String label;
  final bool enabled;
  final bool highlight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 78,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ImageButton(asset: asset, size: 54, onTap: enabled ? onTap : null, semantic: label),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontFamily: _jua,
                fontSize: 14,
                color: highlight ? Palette.riceCracker : Palette.cream,
                shadows: const [
                  Shadow(color: Palette.outline, offset: Offset(0, 1.5)),
                  Shadow(color: Palette.outline, offset: Offset(1.2, 0)),
                  Shadow(color: Palette.outline, offset: Offset(-1.2, 0)),
                  Shadow(color: Palette.outline, offset: Offset(0, -1.2)),
                ],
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
  const _PassButton({super.key, required this.enabled, required this.onTap});
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Pressable(
          onTap: enabled ? onTap : null,
          child: Container(
            height: 54,
            width: 80,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: enabled ? Palette.riceCracker : Palette.creamDeep,
              borderRadius: BorderRadius.circular(27),
              border: Border.all(color: Palette.outline, width: 3.5),
              boxShadow: const [BoxShadow(color: Palette.riceCrackerDeep, offset: Offset(0, 4))],
            ),
            child: const Text('기다리기', style: TextStyle(fontFamily: _jua, fontSize: 17, color: Palette.outline)),
          ),
        ),
        const SizedBox(height: 2),
        const Text(
          '한 턴 보내기',
          style: TextStyle(
            fontFamily: _jua,
            fontSize: 12,
            color: Palette.cream,
            shadows: [
              Shadow(color: Palette.outline, offset: Offset(0, 1.5)),
              Shadow(color: Palette.outline, offset: Offset(1, 0)),
            ],
          ),
        ),
      ],
    );
  }
}

/// 그림 버튼(눌리면 살짝 작아짐).
class _ImageButton extends StatelessWidget {
  const _ImageButton({required this.asset, required this.size, required this.onTap, required this.semantic});
  final String asset;
  final double size;
  final VoidCallback? onTap;
  final String semantic;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semantic,
      child: _Pressable(onTap: onTap, child: Image.asset(asset, width: size, height: size, gaplessPlayback: true)),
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
      onTap: widget.onTap,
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
