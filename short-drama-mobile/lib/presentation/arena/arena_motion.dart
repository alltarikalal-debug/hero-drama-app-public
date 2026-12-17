/// Motion helpers shared by the Arena screens.
library;
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Fades and slides [child] in once, after [delay]. One controller, no timer,
/// so a test that pumps to settle never waits on a pending timer.
class ArenaReveal extends StatefulWidget {
  const ArenaReveal({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.dy = 24,
    this.scaleFrom = 1.0,
  });
  final Widget child;
  final Duration delay;
  final double dy;
  final double scaleFrom;

  @override
  State<ArenaReveal> createState() => _ArenaRevealState();
}

class _ArenaRevealState extends State<ArenaReveal> with SingleTickerProviderStateMixin {
  static const _dur = 520;
  late final AnimationController _c;
  late final Animation<double> _t;

  @override
  void initState() {
    super.initState();
    final total = widget.delay.inMilliseconds + _dur;
    _c = AnimationController(vsync: this, duration: Duration(milliseconds: total));
    _t = CurvedAnimation(
        parent: _c,
        curve: Interval(widget.delay.inMilliseconds / total, 1.0,
            curve: Curves.linear));
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (_, child) {
        final v = _t.value;
        final fade = Curves.easeOutCubic.transform(v).clamp(0.0, 1.0);
        final move = Curves.easeOutBack.transform(v);
        return Opacity(
          opacity: fade,
          child: Transform.translate(
            offset: Offset(0, (1 - move) * widget.dy),
            child: Transform.scale(
                scale: widget.scaleFrom + (1 - widget.scaleFrom) * move,
                child: child),
          ),
        );
      },
    );
  }
}

/// A few pulses of gold-and-character light around the champion, then still.
/// Finite on purpose: an endless animation would stop tests from settling.
class ArenaGoldPulse extends StatefulWidget {
  const ArenaGoldPulse({
    super.key,
    required this.child,
    this.gold = const Color(0xFFF5C451),
    required this.accent,
  });
  final Color gold;
  final Color accent;
  final Widget child;

  @override
  State<ArenaGoldPulse> createState() => _ArenaGoldPulseState();
}

class _ArenaGoldPulseState extends State<ArenaGoldPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 3600))
    ..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (_, child) {
        final fade = 1 - _c.value * 0.5;
        final g = (math.sin(_c.value * math.pi * 6).abs()) * fade;
        return Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                  color: widget.gold.withValues(alpha: 0.25 + 0.4 * g),
                  blurRadius: 10 + 16 * g,
                  spreadRadius: 1 + 3 * g),
              BoxShadow(
                  color: widget.accent.withValues(alpha: 0.15 + 0.3 * g),
                  blurRadius: 18 + 12 * g),
            ],
          ),
          child: child,
        );
      },
    );
  }
}
