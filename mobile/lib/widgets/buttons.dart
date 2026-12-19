import 'package:flutter/material.dart';
import 'tokens.dart';

/// Port of web `.btn` / `.btn.solid` / `.btn.lg`: outlined by default, ink-filled when [solid].
class AloButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool solid;
  final bool large;
  final Widget? icon;
  final Widget? trailing;
  final bool expand;

  const AloButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.solid = false,
    this.large = false,
    this.icon,
    this.trailing,
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final h = large ? 48.0 : 36.0;
    final r = large ? 14.0 : 10.0;
    final fg = solid ? t.bg : t.fg;
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      softWrap: false,
      style: TextStyle(color: fg, fontWeight: FontWeight.w600, fontSize: large ? 16 : 15),
    );
    final child = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          IconTheme.merge(data: IconThemeData(color: fg, size: 16), child: icon!),
          const SizedBox(width: 6),
        ],
        // Flexible only when the width is bounded (expand); buttons also sit in unbounded Rows (app bar).
        if (expand) Flexible(child: text) else text,
        if (trailing != null) ...[const SizedBox(width: 6), trailing!],
      ],
    );
    final disabled = onPressed == null;
    return Opacity(
      opacity: disabled ? 0.35 : 1,
      child: SizedBox(
        height: h,
        width: expand ? double.infinity : null,
        child: Material(
          color: solid ? t.fg : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(r),
            side: BorderSide(color: solid ? t.fg : t.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: large ? 22 : 16),
              child: Center(widthFactor: 1, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Port of web `.icon-btn`: 40x40 square-ish tap target.
class AloIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;
  final double size;
  const AloIconButton({super.key, required this.icon, required this.onPressed, required this.tooltip, this.size = 22});

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon, size: size, color: t.fg),
      style: IconButton.styleFrom(
        fixedSize: const Size(40, 40),
        minimumSize: const Size(40, 40),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
