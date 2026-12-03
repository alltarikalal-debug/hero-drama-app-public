import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../theme/typography.dart';

class _Spark {
  _Spark(this.x, this.y, this.vx, this.vy, this.max, this.color, this.size) : life = max;
  double x, y, vx, vy, life;
  final double max;
  final Color color;
  final double size;
}

class _Popup {
  _Popup(this.x, this.y, this.text, this.color, this.size, this.max) : life = max;
  double x, y, life;
  final String text;
  final Color color;
  final double size;
  final double max;
}

class _Ring {
  _Ring(this.x, this.y, this.color, this.max) : life = max;
  final double x, y;
  final Color color;
  double life;
  final double max;
}

/// Visual effects layer. Positions are in board cells (x + 0.5 = cell centre),
/// so it is independent of screen size. All time in milliseconds.
class SnakeFx {
  final List<_Spark> _sparks = [];
  final List<_Popup> _popups = [];
  final List<_Ring> _rings = [];
  final math.Random _r = math.Random();
  double shake = 0; // 0..1
  double flash = 0; // 0..1 full-board colour flash
  Color flashColor = Colors.white;
  String bannerText = '';
  Color bannerColor = Colors.white;
  double bannerLife = 0;
  static const double _bannerMax = 1400;

  void clear() {
    _sparks.clear();
    _popups.clear();
    _rings.clear();
    shake = 0;
    flash = 0;
    bannerLife = 0;
  }

  void burst(double cx, double cy, Color color, {int count = 14, double speed = 5}) {
    for (var i = 0; i < count; i++) {
      final a = _r.nextDouble() * math.pi * 2;
      final s = speed * (0.35 + _r.nextDouble() * 0.65);
      _sparks.add(_Spark(cx, cy, math.cos(a) * s, math.sin(a) * s, 380 + _r.nextDouble() * 360, color, 1.4 + _r.nextDouble() * 2.2));
    }
  }

  /// A single ember, used for the trail while the power lantern is active.
  void ember(double cx, double cy, Color color) {
    _sparks.add(_Spark(cx + (_r.nextDouble() - 0.5) * 0.4, cy + (_r.nextDouble() - 0.5) * 0.4, (_r.nextDouble() - 0.5) * 0.8, -0.6 - _r.nextDouble(), 500, color, 1.6));
  }

  void ring(double cx, double cy, Color color) => _rings.add(_Ring(cx, cy, color, 650));

  void popup(double cx, double cy, String text, Color color, {double size = 16}) =>
      _popups.add(_Popup(cx, cy - 0.4, text, color, size, 950));

  void banner(String text, Color color) {
    bannerText = text;
    bannerColor = color;
    bannerLife = _bannerMax;
  }

  void doShake(double amount) => shake = math.max(shake, amount);
  void doFlash(Color c, double amount) {
    flashColor = c;
    flash = math.max(flash, amount);
  }

  void update(double dtMs) {
    final dt = dtMs / 1000.0;
    for (final s in _sparks) {
      s.life -= dtMs;
      s.x += s.vx * dt;
      s.y += s.vy * dt;
      s.vx *= 0.96;
      s.vy *= 0.96;
    }
    _sparks.removeWhere((s) => s.life <= 0);
    for (final p in _popups) {
      p.life -= dtMs;
      p.y -= 1.6 * dt; // floats up
    }
    _popups.removeWhere((p) => p.life <= 0);
    for (final r in _rings) {
      r.life -= dtMs;
    }
    _rings.removeWhere((r) => r.life <= 0);
    shake = math.max(0, shake - dtMs / 450);
    flash = math.max(0, flash - dtMs / 380);
    if (bannerLife > 0) bannerLife = math.max(0, bannerLife - dtMs);
  }

  /// Camera shake offset in pixels for this frame.
  Offset shakeOffset() {
    if (shake <= 0) return Offset.zero;
    final m = shake * shake * 9;
    return Offset((_r.nextDouble() - 0.5) * 2 * m, (_r.nextDouble() - 0.5) * 2 * m);
  }

  void paint(Canvas canvas, Size size, Offset Function(num, num) c, double cell) {
    for (final r in _rings) {
      final k = 1 - r.life / r.max;
      canvas.drawCircle(
          c(r.x, r.y),
          cell * (0.4 + 2.6 * k),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(0.8, 3 * (1 - k))
            ..color = r.color.withValues(alpha: 0.8 * (1 - k)));
    }
    for (final s in _sparks) {
      final k = (s.life / s.max).clamp(0.0, 1.0);
      final o = c(s.x - 0.5, s.y - 0.5);
      canvas.drawCircle(o, s.size * (0.4 + 0.6 * k), Paint()..color = s.color.withValues(alpha: k));
    }
    for (final p in _popups) {
      final k = (p.life / p.max).clamp(0.0, 1.0);
      final grow = k > 0.8 ? 0.6 + (1 - k) / 0.2 * 0.4 : 1.0; // quick pop-in
      final tp = TextPainter(
        text: TextSpan(
          text: p.text,
          style: TextStyle(
            fontFamily: AppType.bodyFamily,
            fontFamilyFallback: AppType.fallback,
            color: p.color.withValues(alpha: math.min(1.0, k * 1.6)),
            fontSize: p.size * grow,
            fontWeight: FontWeight.w900,
            shadows: [Shadow(color: Colors.black.withValues(alpha: 0.85), blurRadius: 4, offset: const Offset(0, 1))],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      var o = c(p.x - 0.5, p.y - 0.5);
      o = Offset((o.dx - tp.width / 2).clamp(2.0, math.max(2.0, size.width - tp.width - 2)).toDouble(), o.dy - tp.height / 2);
      tp.paint(canvas, o);
    }
    if (flash > 0) {
      canvas.drawRect(Offset.zero & size, Paint()..color = flashColor.withValues(alpha: 0.28 * flash));
    }
    if (bannerLife > 0) {
      final k = 1 - bannerLife / _bannerMax; // 0..1
      final a = k < 0.15 ? k / 0.15 : (k > 0.75 ? (1 - k) / 0.25 : 1.0);
      final sc = 0.8 + 0.25 * math.min(1.0, k / 0.2);
      final tp = TextPainter(
        text: TextSpan(
          text: bannerText,
          style: TextStyle(
            fontFamily: AppType.bodyFamily,
            fontFamilyFallback: AppType.fallback,
            color: bannerColor.withValues(alpha: a.clamp(0.0, 1.0)),
            fontSize: 34 * sc,
            fontWeight: FontWeight.w900,
            letterSpacing: 2,
            shadows: [Shadow(color: Colors.black.withValues(alpha: 0.9 * a), blurRadius: 10)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset((size.width - tp.width) / 2, size.height * 0.2));
    }
  }
}
