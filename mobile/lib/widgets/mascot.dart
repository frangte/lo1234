import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Mascot moods (file names under assets/mascot/).
class Mood {
  static const vui = 'vui';
  static const cuoi = 'cuoi';
  static const buon = 'buon';
  static const ngacnhien = 'ngacnhien';
  static const yeu = 'yeu';
  static const ngu = 'ngu';
  static const gian = 'gian';
  static const nhay = 'nhay';
}

/// The lo1234 muffin. Pops when [mood] changes; gently bobs when [bob].
class Mascot extends StatefulWidget {
  final String mood;
  final double size;
  final bool bob;
  const Mascot({super.key, this.mood = Mood.vui, this.size = 96, this.bob = false});

  @override
  State<Mascot> createState() => _MascotState();
}

class _MascotState extends State<Mascot> with TickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 320));
  late final AnimationController _bob = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));
  static const _popCurve = Cubic(0.3, 1.6, 0.5, 1);

  @override
  void initState() {
    super.initState();
    _pop.forward();
    if (widget.bob) _bob.repeat();
  }

  @override
  void didUpdateWidget(Mascot old) {
    super.didUpdateWidget(old);
    if (old.mood != widget.mood) _pop.forward(from: 0);
    if (widget.bob && !_bob.isAnimating) {
      _bob.repeat();
    } else if (!widget.bob && _bob.isAnimating) {
      _bob.stop();
      _bob.value = 0;
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final img = SvgPicture.asset(
      'assets/mascot/${widget.mood}.svg',
      width: widget.size,
      height: widget.size,
      excludeFromSemantics: true,
    );
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: Listenable.merge([_pop, _bob]),
        child: img,
        builder: (context, child) {
          final p = _popCurve.transform(_pop.value);
          final scale = 0.8 + 0.2 * p;
          final rot = (-6 * (1 - p)) * math.pi / 180;
          final opacity = (0.4 + 0.6 * _pop.value).clamp(0.0, 1.0);
          // ease-in-out bob: 0 → -6 → 0
          final dy = widget.bob ? -6 * (0.5 - 0.5 * math.cos(2 * math.pi * _bob.value)) : 0.0;
          return Opacity(
            opacity: opacity,
            child: Transform.translate(
              offset: Offset(0, dy),
              child: Transform.rotate(angle: rot, child: Transform.scale(scale: scale, child: child)),
            ),
          );
        },
      ),
    );
  }
}
