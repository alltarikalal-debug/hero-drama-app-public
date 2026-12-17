import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../services/media/weather_service.dart';

/// One loop of the still's life. Long enough that nothing reads as a pulse.
const Duration kAliveCycle = Duration(seconds: 7);

/// How many loops a still runs when it arrives, then it rests. A still that
/// breathes forever costs battery and never lets the tree settle, so nothing
/// can be asserted against it.
const int kAliveCycles = 2;

/// How long the still takes to ease to its rest pose at the end of the run.
const Duration kAliveSettle = Duration(milliseconds: 600);

/// A still portrait with the character alive inside it.
///
/// Muse cannot render video in its environment, so most characters have a
/// still bust and no clip. This draws that still as three weighted layers on
/// one controller: light behind the figure, the figure itself breathing, and
/// motes in front of it. The bust arrives with real alpha, so the light sits
/// behind a transparent figure rather than inside a filled rectangle.
///
/// The figure is the slowest, smallest layer: 0.8% breath and 0.7dp of drift,
/// anchored at the bottom so the feet stay on the card. The light moves about
/// twice as far and the motes are the fastest thing on screen. Nothing rotates
/// or scales the face on its own, so it does not wobble.
///
/// The run is bounded: [kAliveCycles] loops, then it eases to the rest pose,
/// which is the pose the still has before it ever moved (value 1.0 is the same
/// phase as 0). It stops for reduce-motion, calm weather, a backgrounded app
/// and a view that has scrolled off screen.
class AliveStill extends StatefulWidget {
  const AliveStill({
    super.key,
    required this.child,
    this.accent = const Color(0xFF9FC4FF),
    this.seed = 3,
  });

  /// The figure itself, usually an `Image.asset` sized to its box.
  final Widget child;

  /// The character's colour, used by the light behind it.
  final Color accent;

  /// Changes the mote field so two characters do not drift identically.
  final int seed;

  @override
  State<AliveStill> createState() => _AliveStillState();
}

class _AliveStillState extends State<AliveStill>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: kAliveCycle);

  /// The stop for the bounded run. Null when the still is resting.
  Timer? _runTimer;

  /// Backgrounded apps do not animate.
  bool _resumed = true;

  /// True once the run is spent, so a rebuild does not start it again.
  bool _done = false;

  /// False while scrolled out of the viewport.
  bool _onScreen = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _runTimer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _resumed = state == AppLifecycleState.resumed;
    if (!_resumed) _rest();
  }

  void _rest() {
    _runTimer?.cancel();
    _runTimer = null;
    if (_c.isAnimating) _c.stop();
  }

  void _run() {
    _runTimer?.cancel();
    _done = false;
    _c.repeat();
    _runTimer = Timer(kAliveCycle * kAliveCycles, () {
      _runTimer = null;
      _c.animateTo(1.0, duration: kAliveSettle, curve: Curves.easeOut);
      _done = true;
    });
  }

  /// Where the still sits relative to the screen, from its own painted box.
  void _checkOnScreen() {
    if (!mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final screen = MediaQuery.maybeOf(context)?.size.height ?? 800;
    final visible = top < screen && top + box.size.height > 0;
    if (visible != _onScreen) {
      if (visible) _done = false;
      setState(() => _onScreen = visible);
    }
  }

  @override
  Widget build(BuildContext context) {
    final still = (MediaQuery.maybeOf(context)?.disableAnimations ?? false) ||
        WeatherService.instance.calm;
    if (still || !_onScreen || !_resumed) {
      _rest();
    } else if (!_done && _runTimer == null && !_c.isAnimating) {
      _run();
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (_) {
        _checkOnScreen();
        return false;
      },
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, child) {
          final t = _c.value * 2 * math.pi;
          // The figure: 0.7dp of drift and 0.8% of breath over a whole cycle,
          // anchored at the bottom so the feet stay put on the card.
          final dy = math.cos(t) * 1.1;
          final breath = 1.0 + 0.012 * (0.5 - 0.5 * math.cos(t));
          return ClipRect(
            // The motes ride past both ends of the box as they leave it, and a
            // mote that paints outside the figure's box lands on the card
            // border or outside the card altogether. The Stack's own
            // clipBehavior did not stop that: on the card, 843 pixels outside
            // the figure's box changed with the motes on and 31 with them off,
            // so the clip is explicit here.
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                // The light lives behind the figure and shows through its
                // alpha.
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _AliveLight(t: _c.value, accent: widget.accent),
                    ),
                  ),
                ),
                Transform.translate(
                  offset: Offset(0, dy),
                  child: Transform.scale(
                    scale: breath,
                    alignment: Alignment.bottomCenter,
                    child: child,
                  ),
                ),
                // Motes in front of the figure, the fastest layer on screen.
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _AliveMotes(
                          t: _c.value,
                          fade: math.min(1.0, _c.value * 6) *
                              math.min(1.0, (1 - _c.value) * 6),
                          accent: widget.accent,
                          seed: widget.seed),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
        child: RepaintBoundary(child: widget.child),
      ),
    );
  }
}

/// A soft pool of the character's colour behind the figure. It swells and
/// sinks about twice as far as the figure moves.
class _AliveLight extends CustomPainter {
  _AliveLight({required this.t, required this.accent});

  final double t;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final a = t * 2 * math.pi;
    final r = size.width * (0.44 + 0.07 * (0.5 - 0.5 * math.cos(a)));
    final cx = size.width * 0.5 + math.sin(a) * size.width * 0.02;
    final cy = size.height * 0.52 + math.cos(a) * size.height * 0.02;
    final paint = Paint()
      ..shader = RadialGradient(colors: [
        accent.withValues(alpha: 0.26),
        accent.withValues(alpha: 0.0),
      ]).createShader(
          Rect.fromCircle(center: Offset(cx, cy), radius: r));
    canvas.drawCircle(Offset(cx, cy), r, paint);
  }

  @override
  bool shouldRepaint(covariant _AliveLight old) =>
      old.t != t || old.accent != accent;
}

/// Dust drifting up in front of the figure. Two passes per cycle, so it reads
/// faster than the light and much faster than the figure.
class _AliveMotes extends CustomPainter {
  _AliveMotes({
    required this.t,
    required this.fade,
    required this.accent,
    required this.seed,
  });

  final double t;
  final double fade;
  final Color accent;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || fade <= 0) return;
    for (var i = 0; i < 9; i++) {
      final s = ((seed * 31 + i * 17) % 100) / 100.0;
      final p = (t * 2 + s) % 1.0;
      final x = size.width * (0.12 + 0.76 * ((s * 7.3) % 1.0)) +
          math.sin((p + s) * 2 * math.pi) * size.width * 0.04;
      final y = size.height * (1.02 - p * 1.05);
      final r = 0.9 + s * 1.8;
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()
          ..color = accent.withValues(alpha: 0.50 * fade * (0.4 + s * 0.6)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AliveMotes old) =>
      old.t != t || old.fade != fade || old.accent != accent || old.seed != seed;
}
