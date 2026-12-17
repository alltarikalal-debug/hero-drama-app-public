import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Explicit glow colours per world (not the palette accents).
/// base = dim track colour, line = the travelling light.
class WorldGlow {
  const WorldGlow(this.base, this.line);
  final Color base, line;
  static const Map<String, WorldGlow> byId = {
    'huoling': WorldGlow(Color(0xFF8E1B12), Color(0xFFFF4A2E)), // red / fire
    'blaze': WorldGlow(Color(0xFF8E1B12), Color(0xFFFF4A2E)),
    'shenyue': WorldGlow(Color(0xFF14224F), Color(0xFFC8D4EA)), // navy / moon-silver
    // Luna's own light is her purple accent (#6B4A9C), not the old navy: the
    // pack character replaced the moon cast and the table was left behind, so
    // her tab bar and world cards glowed in the wrong hue.
    'luna': WorldGlow(Color(0xFF302146), Color(0xFFAE9BC9)),
    'fengyu': WorldGlow(Color(0xFF14663A), Color(0xFF3CE08A)), // green
    'viper': WorldGlow(Color(0xFF14663A), Color(0xFF3CE08A)),
    'xuelian': WorldGlow(Color(0xFF6FA8C8), Color(0xFFE6F6FF)), // ice white-blue
    'frost': WorldGlow(Color(0xFF6FA8C8), Color(0xFFE6F6FF)),
    'jinlei': WorldGlow(Color(0xFF4B2390), Color(0xFFB66BFF)), // purple
    // Thunder's accent is blue (#3B6FD4). The purple here was the old gold
    // world's light and made Thunder the only blue world with a purple glow.
    'thunder': WorldGlow(Color(0xFF1B325F), Color(0xFF80A1E3)),
    'classic': WorldGlow(Color(0xFF6B7380), Color(0xFFE2E7EF)),
  };
  static WorldGlow of(String id) => byId[id] ?? byId['classic']!;
}

/// A short light segment that travels around a rounded rectangle. One
/// controller, one RepaintBoundary, two stroked paths: cheap enough for a
/// low-end phone. Stops when animations are disabled.
class GlowBorder extends StatefulWidget {
  const GlowBorder({
    super.key,
    required this.glow,
    required this.child,
    this.radius = 14,
    this.period = const Duration(milliseconds: 3600),
    this.phase = 0,
    this.strong = false,
  });
  final WorldGlow glow;
  final Widget child;
  final double radius;
  final Duration period;
  final double phase; // 0..1 so neighbouring cards are not in sync
  final bool strong;

  @override
  State<GlowBorder> createState() => _GlowBorderState();
}

class _GlowBorderState extends State<GlowBorder> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.period);
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final off = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (off) {
      _c.stop();
      _started = false;
    } else if (!_started) {
      _started = true;
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(fit: StackFit.passthrough, children: [
      widget.child,
      Positioned.fill(
        child: IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _GlowPainter(_c, widget.glow, widget.radius, widget.phase, widget.strong),
            ),
          ),
        ),
      ),
    ]);
  }
}

class _GlowPainter extends CustomPainter {
  _GlowPainter(this.anim, this.glow, this.radius, this.phase, this.strong) : super(repaint: anim);
  final Animation<double> anim;
  final WorldGlow glow;
  final double radius, phase;
  final bool strong;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(1), Radius.circular(radius));
    final path = Path()..addRRect(rect);
    final m = path.computeMetrics().first;
    final len = m.length;
    final head = ((anim.value + phase) % 1.0) * len;
    final seg = len * 0.22;
    // Dim track.
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = glow.base.withValues(alpha: strong ? 0.9 : 0.55));
    // Travelling light: a few slices fading toward the tail (no blur filter).
    const slices = 6;
    for (var i = 0; i < slices; i++) {
      final t0 = i / slices, t1 = (i + 1) / slices;
      final a = head - seg + seg * t0, b = head - seg + seg * t1;
      final alpha = (t1 * t1);
      _arc(canvas, m, len, a, b, Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 5
        ..color = glow.line.withValues(alpha: 0.16 * alpha));
      _arc(canvas, m, len, a, b, Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.0
        ..color = glow.line.withValues(alpha: 0.95 * alpha));
    }
  }

  void _arc(Canvas c, ui.PathMetric m, double len, double a, double b, Paint p) {
    double wrap(double x) => ((x % len) + len) % len;
    final s = wrap(a), e = wrap(b);
    if (s <= e) {
      c.drawPath(m.extractPath(s, e), p);
    } else {
      c.drawPath(m.extractPath(s, len), p);
      c.drawPath(m.extractPath(0, e), p);
    }
  }

  @override
  bool shouldRepaint(_GlowPainter o) => o.glow != glow || o.radius != radius || o.strong != strong;
}
