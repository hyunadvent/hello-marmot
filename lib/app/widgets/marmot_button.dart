import 'package:flutter/material.dart';

import '../../services/audio_service.dart';
import '../palette.dart';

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
    final fill = enabled ? widget.fill : Palette.creamDeep;
    final shade = enabled ? widget.shade : Palette.gridLine;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: enabled
          ? () {
              AudioService.instance.playSfx(Sfx.button);
              widget.onPressed!();
            }
          : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 60),
        height: widget.height,
        width: widget.expand ? double.infinity : null,
        margin: EdgeInsets.only(top: 5 - depth, bottom: depth - 1),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(widget.radius),
          border: Border.all(color: Palette.outline, width: 3.5),
          boxShadow: [BoxShadow(color: shade, offset: Offset(0, depth), blurRadius: 0)],
        ),
        child: DefaultTextStyle.merge(
          style: TextStyle(
            color: enabled ? Palette.outline : Palette.textSub,
            fontWeight: FontWeight.w900,
          ),
          child: widget.child,
        ),
      ),
    );
  }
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
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final double height;
  final double fontSize;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    return _ChunkyButton(
      onPressed: onPressed,
      fill: Palette.riceCracker,
      shade: Palette.riceCrackerDeep,
      height: height,
      expand: expand,
      radius: height / 2,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: fontSize + 4), const SizedBox(width: 8)],
          Flexible(child: Text(label, style: TextStyle(fontSize: fontSize), overflow: TextOverflow.ellipsis)),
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
      fill: green ? Palette.grass : Palette.creamDeep,
      shade: green ? Palette.grassDark : Palette.gridLine,
      height: height,
      expand: expand,
      radius: height / 2,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: fontSize + 2), const SizedBox(width: 6)],
          Flexible(child: Text(label, style: TextStyle(fontSize: fontSize), overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
  }
}

/// 둥근 아이콘 버튼(설정·닫기·뒤로).
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.size = 48,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final double size;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final btn = SizedBox(
      width: size,
      child: _ChunkyButton(
        onPressed: onPressed,
        fill: Palette.creamDeep,
        shade: Palette.gridLine,
        height: size,
        expand: true,
        radius: size / 2,
        child: Icon(icon, size: size * 0.55, color: Palette.outline),
      ),
    );
    return tooltip == null ? btn : Tooltip(message: tooltip!, child: btn);
  }
}
