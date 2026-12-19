import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'tokens.dart';

/// Three blinking dots ("đang gõ").
class TypingDots extends StatefulWidget {
  const TypingDots({super.key});

  @override
  State<TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<TypingDots> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Semantics(
      label: 'đang gõ',
      child: SizedBox(
        height: 19,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Opacity(
                  opacity: _blink(_c.value - i * 0.15),
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(color: t.mut, shape: BoxShape.circle),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // 0 → .25, .5 → 1, 1 → .25
  static double _blink(double x) {
    final p = x - x.floorToDouble();
    return 0.25 + 0.75 * (0.5 - 0.5 * math.cos(2 * math.pi * p));
  }
}
