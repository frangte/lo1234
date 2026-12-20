import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import 'mascot.dart';

/// The muffin walking and hopping while we look for a stranger (assets/lottie/cho.json).
/// Shows the still mascot when the system asks for less motion or the file can't load.
class WaitWalk extends StatelessWidget {
  final double size;
  const WaitWalk({super.key, this.size = 150});

  @override
  Widget build(BuildContext context) {
    final still = Mascot(mood: Mood.vui, size: size * 0.75);
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return still;
    return ExcludeSemantics(
      child: Lottie.asset(
        'assets/lottie/cho.json',
        width: size,
        height: size,
        repeat: true,
        errorBuilder: (context, error, stack) => still,
      ),
    );
  }
}
