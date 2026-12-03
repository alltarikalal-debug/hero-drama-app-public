import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../theme/typography.dart';

/// Lightweight particle + floating-text + screen-shake layer for Match-3.
/// One controller per screen, driven by a single Ticker; everything is
/// time-based so no AnimationControllers pile up. Pure Flutter, no assets.
class Match3Fx extends ChangeNotifier {
  final math.Random _rnd = math.Random();
  final List<FxParticle> particles = [];
  final List<FxText> texts = [];
  double _time = 0;
  double _shake = 0;

  double get time => _time;

  /// Current shake offset in logical pixels (decays to 0).
  Offset get shakeOffset {
    if (_shake < 0.2) return Offset.zero;
    return Offset((_rnd.nextDouble() - 0.5) * 2 * _shake, (_rnd.nextDouble() - 0.5) * 2 * _shake);
  }

  void tick(double dtSeconds) {
    _time += dtSeconds;
    if (_shake > 0) _shake = math.max(0, _shake - dtSeconds * 26);
    var alive = false;
    for (final p in particles) {
      p.age += dtSeconds;
      if (p.age < p.life) alive = true;
    }
    for (final t in texts) {
      t.age += dtSeconds;
      if (t.age < t.life) alive = true;
    }
    if (alive || _shake > 0) {
      // keep lists from growing unbounded
      if (particles.length > 400) particles.removeRange(0, particles.length - 400);
      notifyListeners();
    } else if (particles.isNotEmpty || texts.isNotEmpty) {
      particles.clear();
      texts.clear();
    }
  }

  void shake(double strength) {
    _shake = math.max(_shake, strength);
    notifyListeners();
  }

  /// Burst of [count] sparks at [at] (pixel position), coloured by [color].
  void burst(Offset at, Color color, {int count = 10, double speed = 90}) {
    for (var i = 0; i < count; i++) {
      final a = _rnd.nextDouble() * math.pi * 2;
      final s = speed * (0.4 + _rnd.nextDouble() * 0.9);
      particles.add(FxParticle(
        pos: at,
        vel: Offset(math.cos(a) * s, math.sin(a) * s - speed * 0.35),
        color: color,
        size: 2.2 + _rnd.nextDouble() * 3.2,
        age: 0,
        life: 0.45 + _rnd.nextDouble() * 0.4,
        spark: _rnd.nextBool(),
      ));
    }
    notifyListeners();
  }

  /// Ring flash for bombs and rainbow blasts.
  void ring(Offset at, Color color, {double maxRadius = 90}) {
    particles.add(FxParticle(
      pos: at,
      vel: Offset.zero,
      color: color,
      size: maxRadius,
      age: 0,
      life: 0.4,
      ring: true,
    ));
    notifyListeners();
  }

  /// Floating score text rising from [at].
  void popup(Offset at, String text, Color color, {double fontSize = 16, double life = 0.9}) {
    texts.add(FxText(pos: at, text: text, color: color, fontSize: fontSize, age: 0, life: life));
    notifyListeners();
  }
}

class FxParticle {
  FxParticle({required this.pos, required this.vel, required this.color, required this.size, required this.age, required this.life, this.spark = false, this.ring = false});
  final Offset pos, vel;
  final Color color;
  final double size, life;
  final bool spark, ring;
  double age;
}

class FxText {
  FxText({required this.pos, required this.text, required this.color, required this.fontSize, required this.age, required this.life});
  final Offset pos;
  final String text;
  final Color color;
  final double fontSize, life;
  double age;
}

class Match3FxPainter extends CustomPainter {
  Match3FxPainter(this.fx) : super(repaint: fx);
  final Match3Fx fx;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in fx.particles) {
      final t = (p.age / p.life).clamp(0.0, 1.0);
      if (t >= 1) continue;
      if (p.ring) {
        final r = p.size * (0.15 + 0.85 * Curves.easeOut.transform(t));
        canvas.drawCircle(
          p.pos,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5 * (1 - t) + 1
            ..color = p.color.withValues(alpha: 0.85 * (1 - t)),
        );
        continue;
      }
      final pos = p.pos + p.vel * p.age + Offset(0, 160 * p.age * p.age);
      final alpha = (1 - t) * 0.95;
      if (p.spark) {
        final d = p.vel * 0.03;
        canvas.drawLine(
          pos - d,
          pos + d,
          Paint()
            ..strokeWidth = p.size * 0.5 * (1 - t) + 0.6
            ..strokeCap = StrokeCap.round
            ..color = p.color.withValues(alpha: alpha),
        );
      } else {
        canvas.drawCircle(pos, p.size * (1 - t * 0.6), Paint()..color = p.color.withValues(alpha: alpha));
      }
    }
    for (final t in fx.texts) {
      final k = (t.age / t.life).clamp(0.0, 1.0);
      if (k >= 1) continue;
      final rise = 34 * Curves.easeOut.transform(k);
      final scale = k < 0.18 ? 0.6 + 2.6 * k : 1.0 + 0.15 * k;
      final tp = TextPainter(
        text: TextSpan(
          text: t.text,
          style: TextStyle(
            fontFamily: AppType.bodyFamily,
            fontFamilyFallback: AppType.fallback,
            color: t.color.withValues(alpha: k > 0.6 ? (1 - k) / 0.4 : 1.0),
            fontSize: t.fontSize * scale,
            fontWeight: FontWeight.w900,
            shadows: const [Shadow(color: Colors.black87, blurRadius: 6)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, t.pos - Offset(tp.width / 2, tp.height / 2 + rise));
    }
  }

  @override
  bool shouldRepaint(covariant Match3FxPainter old) => true;
}
