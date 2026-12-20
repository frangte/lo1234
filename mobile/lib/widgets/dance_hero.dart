import 'dart:math';

import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import 'mascot.dart';

/// Landing dances (assets/lottie). Each plays once, then another one is picked at random.
const dances = ['dance-moonwalk', 'dance-siuuu', 'dance-quay', 'dance-floss', 'dance-lac', 'cho'];

class DanceHero extends StatefulWidget {
  final double size;
  const DanceHero({super.key, this.size = 132});

  @override
  State<DanceHero> createState() => _DanceHeroState();
}

class _DanceHeroState extends State<DanceHero> with TickerProviderStateMixin {
  static final _rng = Random();
  late final AnimationController _ctrl = AnimationController(vsync: this);
  late String _name = dances[_rng.nextInt(dances.length)];
  int _plays = 0;

  @override
  void initState() {
    super.initState();
    _ctrl.addStatusListener((s) {
      if (s != AnimationStatus.completed || !mounted) return;
      _plays++;
      // The walk loop is short: play it twice before switching.
      if (_name == 'cho' && _plays < 2) {
        _ctrl.forward(from: 0);
        return;
      }
      final pool = dances.where((d) => d != _name).toList();
      setState(() {
        _name = pool[_rng.nextInt(pool.length)];
        _plays = 0;
      });
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = Mascot(mood: Mood.vui, size: widget.size);
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return still;
    return ExcludeSemantics(
      child: Lottie.asset(
        'assets/lottie/$_name.json',
        key: ValueKey(_name),
        controller: _ctrl,
        width: widget.size,
        height: widget.size,
        onLoaded: (comp) {
          _ctrl.duration = comp.duration;
          _ctrl.forward(from: 0);
        },
        errorBuilder: (context, error, stack) => still,
      ),
    );
  }
}
