import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import 'wood.dart';

/// 누르면 살짝 눌리는 둥근 굵은 외곽선 버튼의 바탕. 주 버튼·보조 버튼이 쓴다.
class _ChunkyButton extends StatefulWidget {
  const _ChunkyButton({
    required this.child,
    required this.onPressed,
    required this.fill,
    required this.shade,
    required this.height,
    required this.expand,
    required this.radius,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final Color fill;
  final Color shade;
  final double height;
  final bool expand;
  final double radius;

  @override
  State<_ChunkyButton> createState() => _ChunkyButtonState();
}

class _ChunkyButtonState extends State<_ChunkyButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final depth = _down ? 1.0 : 5.0;
    final fill = enabled ? widget.fill : Wood.creamDeep;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap:
          enabled
              ? () {
                AudioService.instance.playSfx(Sfx.button);
                widget.onPressed!();
              }
              : null,
      // 나무 테 버튼: 바깥 갈색 선 + 나무 테 + 안쪽 색. 누르면 아래 두께가 줄며 내려간다.
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 60),
        height: widget.height,
        width: widget.expand ? double.infinity : null,
        margin: EdgeInsets.only(top: 5 - depth, bottom: depth - 1),
        padding: const EdgeInsets.all(3.5),
        decoration: BoxDecoration(
          color: Wood.rim,
          borderRadius: BorderRadius.circular(widget.radius),
          border: Border.all(color: Wood.outline, width: 2),
          boxShadow: [
            BoxShadow(color: Wood.rimShade, offset: Offset(0, depth)),
            BoxShadow(color: Wood.outline, offset: Offset(0, depth + 1.6)),
          ],
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular((widget.radius - 4).clamp(2.0, widget.radius)),
            border: Border.all(color: Wood.innerLine, width: 1.2),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color.lerp(fill, Colors.white, 0.4)!, fill, fill],
              stops: const [0, 0.4, 1],
            ),
          ),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: enabled ? Wood.text : Wood.textSub),
            child: IconTheme.merge(data: IconThemeData(color: enabled ? Wood.text : Wood.textSub), child: widget.child),
          ),
        ),
      ),
    );
  }
}

/// 버튼 글자. 좁으면 잘리지 않게 조금 줄여 다 보여 준다.
class _Label extends StatelessWidget {
  const _Label(this.text, this.fontSize);
  final String text;
  final double fontSize;

  @override
  Widget build(BuildContext context) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(text, style: TextStyle(fontSize: fontSize), softWrap: false));
}

/// 주 버튼(쌀과자 노랑). 예: 로비의 "출발!".
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.height = 64,
    this.fontSize = 24,
    this.expand = true,
    this.danger = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;
  final double fontSize;
  final bool expand;

  /// 되돌릴 수 없는 일(초기화 등)이면 붉은 색으로.
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return _ChunkyButton(
      onPressed: onPressed,
      fill: danger ? const Color(0xFFF0A48F) : Wood.yellow,
      shade: Wood.rimShade,
      height: height,
      expand: expand,
      radius: height / 2,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: fontSize + 4), const SizedBox(width: 8)],
          Flexible(child: _Label(label, fontSize)),
        ],
      ),
    );
  }
}

/// 보조 버튼(잔디 녹색 또는 크림). 취소·돌아가기·다시 하기 등.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.height = 52,
    this.fontSize = 18,
    this.expand = true,
    this.green = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;
  final double fontSize;
  final bool expand;

  /// true면 잔디 녹색, false면 크림색.
  final bool green;

  @override
  Widget build(BuildContext context) {
    return _ChunkyButton(
      onPressed: onPressed,
      fill: green ? Wood.green : Wood.cream,
      shade: Wood.rimShade,
      height: height,
      expand: expand,
      radius: height / 2,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: fontSize + 2), const SizedBox(width: 6)],
          Flexible(child: _Label(label, fontSize)),
        ],
      ),
    );
  }
}

/// 둥근 아이콘 버튼(설정·닫기·뒤로). 나무 테 둥근 버튼 그림 위에 아이콘을 얹는다.
/// 설정·뒤로는 같은 화풍의 그림 아이콘으로, 나머지는 갈색 아이콘으로 그린다.
class RoundIconButton extends StatefulWidget {
  const RoundIconButton({super.key, required this.icon, required this.onPressed, this.size = 48, this.tooltip});

  final IconData icon;
  final VoidCallback? onPressed;
  final double size;
  final String? tooltip;

  @override
  State<RoundIconButton> createState() => _RoundIconButtonState();
}

class _RoundIconButtonState extends State<RoundIconButton> {
  bool _down = false;

  String? get _asset => switch (widget.icon) {
    Icons.settings_rounded || Icons.settings => Wood.iconGear,
    Icons.arrow_back_rounded || Icons.arrow_back => Wood.iconBack,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final enabled = widget.onPressed != null;
    final asset = _asset;
    final btn = Semantics(
      button: true,
      label: widget.tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap:
            enabled
                ? () {
                  AudioService.instance.playSfx(Sfx.button);
                  widget.onPressed!();
                }
                : null,
        child: AnimatedScale(
          scale: _down ? 0.9 : 1,
          duration: const Duration(milliseconds: 70),
          child: Opacity(
            opacity: enabled ? 1 : 0.5,
            child: SizedBox(
              width: s,
              height: s / Wood.roundBtnAspect,
              child: Stack(
                children: [
                  Positioned.fill(child: Image.asset(Wood.roundBtn, gaplessPlayback: true)),
                  Positioned(
                    left: s * 0.21,
                    top: s * 0.21,
                    width: s * 0.58,
                    height: s * 0.58,
                    child:
                        asset != null
                            ? Image.asset(asset, gaplessPlayback: true)
                            : Icon(widget.icon, size: s * 0.5, color: const Color(0xFF96683F)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return widget.tooltip == null ? btn : Tooltip(message: widget.tooltip!, child: btn);
  }
}
