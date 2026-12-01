import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/weather_service.dart';

/// Tint per world so the same weather feels native to each story.
Color weatherTintFor(String worldId) {
  switch (worldId) {
    case 'huoling':
      return const Color(0xFFFFB27A);
    case 'shenyue':
      return const Color(0xFFB9CCF2);
    case 'fengyu':
      return const Color(0xFFBFE6CF);
    case 'xuelian':
      return const Color(0xFFE6F0FF);
    case 'jinlei':
      return const Color(0xFFC9B2FF);
    default:
      return const Color(0xFFE4EAF5);
  }
}

/// True for the kinds this painter draws (clouds, fog-like haze, rain, storm).
bool overlayHandles(WxKind k) =>
    k == WxKind.clouds || k == WxKind.rain || k == WxKind.storm;

/// Fully code-drawn, transparent weather. No painted backdrop: everything is
/// soft alpha on top of whatever screen is underneath.
///
/// Cost: one cached radial-gradient paint reused for every cloud puff and fog
/// bank (no per-frame blur filters, no offscreen layers), plus straight
/// line segments for rain. Zero bundled assets.
class WeatherOverlayPainter extends CustomPainter {
  WeatherOverlayPainter({
    required this.kind,
    required this.secs,
    required this.env,
    required this.seed,
    this.tint = const Color(0xFFE4EAF5),
    this.quality = 1.0,
  });

  final WxKind kind;

  /// Seconds since the event began (continuous, not looped).
  final double secs;

  /// 0..1 fade in/out of the whole effect.
  final double env;
  final int seed;
  final Color tint;

  /// 1.0 normal, lower on slow devices: scales rain lines and cloud count.
  final double quality;

  static final Paint _puff = Paint();

  static double rnd(int seed, int i, int k) {
    final v = math.sin(i * 12.9898 + k * 78.233 + seed * 3.17) * 43758.5453;
    return v - v.floorToDouble();
  }

  double _r(int i, int k) => rnd(seed, i, k);

  /// Period between strikes, seconds.
  static const strikePeriod = 3.2;

  /// Start time (s) of the strike in slot [n].
  static double strikeStart(int seed, int n) =>
      n * strikePeriod + 0.6 + rnd(seed, n, 91) * 1.2;

  /// Strike start times inside an event of [total] seconds. Audio uses the
  /// same list, so thunder follows the flash.
  static List<double> strikeTimes(int seed, double total) {
    final out = <double>[];
    for (var n = 0; strikeStart(seed, n) < total - 0.8; n++) {
      out.add(strikeStart(seed, n));
    }
    return out;
  }

  /// Flash level 0..1 and bolt x position for lightning at time [secs].
  /// Strikes are a double flicker every ~3.2 s, deterministic per seed.
  (double, double, int) lightning(Size size) {
    final n = (secs / strikePeriod).floor();
    final local = secs - n * strikePeriod;
    final start = strikeStart(seed, n) - n * strikePeriod;
    double f = 0;
    double flick(double d, double len) =>
        d >= 0 && d < len ? math.pow(1 - d / len, 1.6).toDouble() : 0;
    f = math.max(flick(local - start, 0.22), 0.7 * flick(local - start - 0.28, 0.3));
    return (f, size.width * (0.15 + _r(n, 92) * 0.7), n);
  }

  /// A cloud puff: soft radial blob drawn with the shared gradient.
  void _blob(Canvas c, double x, double y, double rx, double ry, Color col, double a) {
    if (a <= 0.003) return;
    c.save();
    c.translate(x, y);
    c.scale(rx, ry);
    _puff
      ..shader = RadialGradient(colors: [
        col.withValues(alpha: a),
        col.withValues(alpha: a * 0.55),
        col.withValues(alpha: 0),
      ], stops: const [0, 0.55, 1])
          .createShader(const Rect.fromLTWH(-1, -1, 2, 2));
    c.drawRect(const Rect.fromLTWH(-1, -1, 2, 2), _puff);
    c.restore();
  }

  void _cloudBank(Canvas c, Size s, {required int count, required double top, required double band, required double sizeMin, required double sizeVar, required double speed, required double alpha, required Color col, required int salt, required double lit}) {
    final w = s.width, h = s.height;
    final cnt = math.max(2, (count * (0.5 + 0.5 * quality)).round());
    for (var i = 0; i < cnt; i++) {
      final k = i + salt * 40;
      final sp = speed * (0.7 + _r(k, 5) * 0.6);
      final cx = ((_r(k, 4) + secs * sp / 1.0) % 1.5 - 0.25) * w;
      final cy = h * (top + _r(k, 6) * band);
      final sz = sizeMin + _r(k, 7) * sizeVar;
      // Five overlapping lobes make one cumulus with a flat-ish base.
      final shade = Color.lerp(col, Colors.white, lit)!;
      // Dark underbelly first, then bright tops, so each cloud has shape.
      _blob(c, cx, cy + sz * 0.28, sz * 1.35, sz * 0.38, Color.lerp(col, Colors.black, 0.35)!, alpha * 0.7 * env);
      _blob(c, cx, cy, sz * 0.95, sz * 0.6, shade, alpha * env);
      _blob(c, cx + sz * 0.8, cy + sz * 0.1, sz * 0.7, sz * 0.48, shade, alpha * env);
      _blob(c, cx - sz * 0.8, cy + sz * 0.14, sz * 0.62, sz * 0.44, shade, alpha * env);
      _blob(c, cx + sz * 0.15, cy - sz * 0.3, sz * 0.62, sz * 0.46, Color.lerp(shade, Colors.white, 0.25)!, alpha * 0.9 * env);
    }
  }

  void _fog(Canvas c, Size s, double alpha, Color col, double flash) {
    final w = s.width, h = s.height;
    for (var i = 0; i < 6; i++) {
      final sp = 0.018 + _r(i, 41) * 0.02;
      final dir = i.isEven ? 1.0 : -1.0;
      final cx = ((_r(i, 42) + dir * secs * sp) % 1.6 - 0.3) * w;
      final cy = h * (0.35 + i * 0.12 + math.sin(secs * 0.25 + i) * 0.01);
      final rw = w * (0.7 + _r(i, 43) * 0.5);
      final rh = h * (0.07 + _r(i, 44) * 0.05);
      _blob(c, cx, cy, rw, rh, Color.lerp(col, Colors.white, flash * 0.6)!,
          alpha * env * (0.7 + 0.3 * math.sin(secs * 0.4 + i * 2)));
    }
  }

  void _rain(Canvas c, Size s, int layer, int n, double speed, double len,
      double width, double alpha, double wind) {
    final w = s.width, h = s.height;
    final p = Paint()
      ..color = Color.lerp(const Color(0xFFD6E4FF), tint, 0.25)!
          .withValues(alpha: alpha * env)
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    final cnt = (n * quality).round();
    for (var i = 0; i < cnt; i++) {
      final k = i + layer * 1000;
      final sp = speed * (0.85 + _r(k, 1) * 0.3);
      final y = (((secs * sp * 0.5) + _r(k, 2)) % 1.0) * (h + len * 2) - len;
      final gust = 1 + 0.5 * math.sin(secs * 1.3 + layer);
      final x = _r(k, 3) * (w + 80) - 40 + y * wind * gust;
      c.drawLine(Offset(x, y), Offset(x - len * wind * gust * 1.6, y + len), p);
    }
  }

  void _bolt(Canvas c, Size s, double x0, double flash, int n) {
    final path = Path()..moveTo(x0, 0);
    final branch = Path();
    var x = x0, y = 0.0;
    for (var i = 0; i < 11; i++) {
      x += (_r(i + n * 13, 21) - 0.5) * 56;
      y += s.height * 0.055 + _r(i + n * 13, 22) * 26;
      path.lineTo(x, y);
      if (i == 4 || i == 7) {
        branch.moveTo(x, y);
        branch.lineTo(x + (_r(i + n, 23) - 0.3) * 90, y + 50 + _r(i, 24) * 50);
      }
    }
    final glow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFFBFD0FF).withValues(alpha: 0.28 * flash * env);
    final core = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.white.withValues(alpha: 0.95 * flash * env);
    c.drawPath(path, glow);
    c.drawPath(branch, glow..strokeWidth = 5);
    c.drawPath(path, core);
    c.drawPath(branch, core..strokeWidth = 1.2);
  }

  @override
  void paint(Canvas canvas, Size size) {

    final storm = kind == WxKind.storm;
    final rain = kind == WxKind.rain || storm;
    final (flash, bx, n) = storm ? lightning(size) : (0.0, 0.0, 0);
    // Dim only a little: the screen underneath must stay readable.
    if (rain) {
      canvas.drawRect(
          Offset.zero & size,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFF0B1426).withValues(alpha: (storm ? 0.38 : 0.24) * env),
                const Color(0xFF0B1426).withValues(alpha: (storm ? 0.14 : 0.08) * env),
              ],
            ).createShader(Offset.zero & size));
    }
    final cloudCol = rain
        ? Color.lerp(const Color(0xFF3A4660), tint, 0.18)!
        : Color.lerp(const Color(0xFFDDE5F2), tint, 0.25)!;
    final lit = flash * 0.85;
    // Far, mid, near banks. Storm clouds are denser and sit lower.
    _cloudBank(canvas, size,
        count: 6, top: 0.0, band: 0.2, sizeMin: 60, sizeVar: 45,
        speed: 0.022, alpha: rain ? 0.7 : 0.5, col: cloudCol, salt: 0, lit: lit);
    _cloudBank(canvas, size,
        count: 4, top: 0.06, band: 0.3, sizeMin: 80, sizeVar: 55,
        speed: 0.035, alpha: rain ? 0.65 : 0.45, col: cloudCol, salt: 1, lit: lit);
    if (!rain) {
      _cloudBank(canvas, size,
          count: 3, top: 0.4, band: 0.4, sizeMin: 110, sizeVar: 60,
          speed: 0.05, alpha: 0.2, col: cloudCol, salt: 2, lit: 0);
    }
    _fog(canvas, size, rain ? 0.2 : 0.12, tint, flash);
    if (rain) {
      final wind = storm ? 0.22 : 0.10;
      _rain(canvas, size, 0, storm ? 120 : 100, 0.8, 14, 0.8, 0.25, wind);
      _rain(canvas, size, 1, storm ? 80 : 70, 1.2, 24, 1.3, 0.4, wind);
      _rain(canvas, size, 2, storm ? 34 : 26, 1.9, 44, 2.0, 0.5, wind * 1.2);
    }
    if (flash > 0) {
      // Whole-screen flash: top-weighted wash, never fully opaque.
      canvas.drawRect(
          Offset.zero & size,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFFE4ECFF).withValues(alpha: 0.5 * flash * env),
                const Color(0xFFE4ECFF).withValues(alpha: 0.26 * flash * env),
              ],
            ).createShader(Offset.zero & size));
      _bolt(canvas, size, bx, flash, n);
    }
    if (rain) {
      canvas.drawRect(
          Offset.zero & size,
          Paint()
            ..shader = RadialGradient(
              radius: 1.0,
              colors: [Colors.transparent, Colors.black.withValues(alpha: 0.28 * env)],
              stops: const [0.6, 1],
            ).createShader(Offset.zero & size));
    }
  }

  @override
  bool shouldRepaint(covariant WeatherOverlayPainter o) =>
      o.secs != secs || o.kind != kind || o.env != env || o.tint != tint || o.quality != quality;
}
