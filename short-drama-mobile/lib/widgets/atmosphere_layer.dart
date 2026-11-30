import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/weather_service.dart';

enum DayPart { dawn, day, dusk, night }

class Atmosphere {
  const Atmosphere(this.part, this.autumn, this.newYear);
  final DayPart part;

  /// Falling leaves (Sep to Nov).
  final bool autumn;

  /// Red lantern frame and sparkles around Chinese New Year (late Jan to Feb).
  final bool newYear;
}

/// Pure rule: what the app looks like at [t]. Unit-tested.
Atmosphere atmosphereFor(DateTime t) {
  final h = t.hour;
  final part = h >= 5 && h < 8
      ? DayPart.dawn
      : h >= 8 && h < 17
          ? DayPart.day
          : h >= 17 && h < 20
              ? DayPart.dusk
              : DayPart.night;
  final autumn = t.month >= 9 && t.month <= 11;
  // Approximate festival window; the dashboard can override later.
  final ny = (t.month == 1 && t.day >= 20) || (t.month == 2 && t.day <= 25);
  return Atmosphere(part, autumn, ny);
}

Color tintFor(DayPart p) => switch (p) {
      DayPart.dawn => const Color(0x22FFB36B),
      DayPart.day => const Color(0x00000000),
      DayPart.dusk => const Color(0x22C0502B),
      DayPart.night => const Color(0x3A0A1340),
    };

/// Soft time-of-day tint, autumn leaves and a festival frame. Touch-free and
/// light: one slow controller, a few painted shapes. Hidden wherever
/// [WeatherService.blocked] is true and in calm mode.
class AtmosphereLayer extends StatefulWidget {
  const AtmosphereLayer({super.key, this.now});
  final DateTime? now;

  @override
  State<AtmosphereLayer> createState() => _AtmosphereLayerState();
}

class _AtmosphereLayerState extends State<AtmosphereLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 20));
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = WeatherService.instance;
    if (w.blocked) return const SizedBox.shrink();
    final a = atmosphereFor(widget.now ?? DateTime.now());
    final animate = !w.calm && !(MediaQuery.maybeOf(context)?.disableAnimations ?? false);
    if (animate && (a.autumn || a.newYear)) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
    return Positioned.fill(
      child: IgnorePointer(
        child: Stack(key: const ValueKey('atmosphere'), children: [
          Container(color: tintFor(a.part)),
          if (a.autumn || a.newYear)
            AnimatedBuilder(
              animation: _c,
              builder: (_, __) =>
                  CustomPaint(size: Size.infinite, painter: _AtmoPainter(a, _c.value)),
            ),
        ]),
      ),
    );
  }
}

class _AtmoPainter extends CustomPainter {
  _AtmoPainter(this.a, this.t);
  final Atmosphere a;
  final double t;

  @override
  void paint(Canvas canvas, Size s) {
    if (a.autumn) {
      final cols = [const Color(0xFFD9822B), const Color(0xFFB5472A), const Color(0xFFE0B040)];
      for (var i = 0; i < 9; i++) {
        final sp = 0.5 + (i % 3) * 0.25;
        final y = (((t * sp) + i / 9) % 1.0) * (s.height + 30) - 15;
        final x = ((i * 0.113 + 0.05) % 1.0) * s.width + math.sin(t * 6.28 * 2 + i) * 18;
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(t * 6.28 + i);
        canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 12, height: 7),
            Paint()..color = cols[i % 3].withValues(alpha: 0.8));
        canvas.restore();
      }
    }
    if (a.newYear) {
      // Hanging lanterns in the top corners and a soft red edge glow.
      final glow = Paint()
        ..shader = RadialGradient(colors: [
          const Color(0x00C0211B),
          const Color(0x33C0211B),
        ], stops: const [0.7, 1.0])
            .createShader(Offset.zero & s);
      canvas.drawRect(Offset.zero & s, glow);
      for (final x in [s.width * 0.08, s.width * 0.92]) {
        final sway = math.sin(t * 6.28 * 2) * 3;
        canvas.drawLine(Offset(x, 0), Offset(x + sway, 30),
            Paint()..color = const Color(0xFFE8B04A)..strokeWidth = 1.5);
        canvas.drawOval(
            Rect.fromCenter(center: Offset(x + sway, 44), width: 22, height: 28),
            Paint()..color = const Color(0xFFC0211B));
        canvas.drawRect(Rect.fromCenter(center: Offset(x + sway, 29), width: 10, height: 3),
            Paint()..color = const Color(0xFFE8B04A));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AtmoPainter o) => o.t != t;
}
