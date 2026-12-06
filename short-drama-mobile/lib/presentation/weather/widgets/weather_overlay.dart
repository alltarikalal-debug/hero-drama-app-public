import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../services/media/weather_service.dart';

/// Tint per world so the same weather feels native to each story.
Color weatherTintFor(String worldId) {
  switch (worldId) {
    case 'huoling':
    case 'blaze':
      return const Color(0xFFFFB27A);
    case 'shenyue':
    case 'luna':
      return const Color(0xFFB9CCF2);
    case 'fengyu':
    case 'viper':
      return const Color(0xFFBFE6CF);
    case 'xuelian':
    case 'frost':
      return const Color(0xFFE6F0FF);
    case 'jinlei':
    case 'thunder':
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
    this.wash = true,
    this.drawnBolt = true,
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

  /// The darkening gradient over the whole screen. Off while Muse's lightning
  /// loop is on screen: the approved asset is the light version with the grey
  /// already stripped, and a wash behind it would put the grey back.
  final bool wash;

  /// The drawn bolt. Off while Muse's lightning loop is on screen, so only one
  /// lightning is ever painted.
  final bool drawnBolt;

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

  /// One cumulus: a dark underbelly, a run of rounded lobes and a lit crown,
  /// so the mass reads as a cloud with a light source above instead of a soft
  /// grey smear. [churn] drifts the lobes slowly so the shape evolves.
  void _cumulus(Canvas c, double cx, double cy, double sz, Color base,
      Color lit, double alpha, int k) {
    final shadow = Color.lerp(base, const Color(0xFF1B2438), 0.45)!;
    // Underbelly: flat base, slightly darker, sits lower.
    _blob(c, cx, cy + sz * 0.26, sz * 1.02, sz * 0.34, shadow, alpha * 0.75);
    // Body lobes across the base.
    for (var j = 0; j < 5; j++) {
      final u = (j / 4 - 0.5) * 2; // -1 .. 1
      final churn = math.sin(secs * 0.22 + k * 1.7 + j * 1.3) * sz * 0.05;
      final r = sz * (0.52 - 0.15 * u.abs());
      _blob(c, cx + u * sz * 0.78, cy + churn, r, r * 0.86, base,
          alpha * (0.9 - 0.22 * u.abs()));
    }
    // Lit crown: smaller, brighter, offset up.
    for (var j = 0; j < 3; j++) {
      final u = (j - 1) * 0.55;
      final churn = math.sin(secs * 0.3 + k * 2.1 + j) * sz * 0.04;
      _blob(c, cx + u * sz * 0.7, cy - sz * 0.34 + churn, sz * 0.4,
          sz * 0.32, Color.lerp(base, lit, 0.55)!, alpha * 0.72);
    }
    // A brighter rim on the sunlit side, and a wispier top edge.
    _blob(c, cx + sz * 0.1, cy - sz * 0.46, sz * 0.55, sz * 0.24,
        Color.lerp(lit, Colors.white, 0.35)!, alpha * 0.5);
    _blob(c, cx - sz * 0.95, cy + sz * 0.02, sz * 0.34, sz * 0.2,
        Color.lerp(base, lit, 0.3)!, alpha * 0.45);
    _blob(c, cx + sz * 0.98, cy + sz * 0.06, sz * 0.3, sz * 0.18,
        Color.lerp(base, lit, 0.3)!, alpha * 0.4);
  }

  void _cloudBank(Canvas c, Size s,
      {required int count,
      required double top,
      required double band,
      required double sizeMin,
      required double sizeVar,
      required double speed,
      required double alpha,
      required Color col,
      required int salt,
      required double lit}) {
    final w = s.width, h = s.height;
    final cnt = math.max(2, (count * (0.5 + 0.5 * quality)).round());
    final litCol = Color.lerp(col, Colors.white, 0.55 + lit * 0.4)!;
    for (var i = 0; i < cnt; i++) {
      final k = i + salt * 40;
      final sp = speed * (0.7 + _r(k, 5) * 0.6);
      final cx = ((_r(k, 4) + secs * sp) % 1.7 - 0.35) * w;
      final cy = h * (top + _r(k, 6) * band);
      final sz = sizeMin + _r(k, 7) * sizeVar;
      // Depth: puffs higher on screen are further away, so smaller and softer.
      final depth = 0.55 + 0.45 * ((cy / h) / (top + band + 0.001)).clamp(0.0, 1.0);
      _cumulus(c, cx, cy, sz, col, litCol, alpha * depth, k);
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

  /// One depth layer of rain. Drops vary in alpha, length and gust so the
  /// fall reads as weather, not as evenly spaced scratches; the nearest layer
  /// is thicker, longer and slightly blurred.
  void _rain(Canvas c, Size s, int layer, int n, double speed, double len,
      double width, double alpha, double wind) {
    final w = s.width, h = s.height;
    final cnt = (n * quality).round();
    final base = Color.lerp(const Color(0xFFD6E4FF), tint, 0.2)!;
    for (var i = 0; i < cnt; i++) {
      final k = i + layer * 1000;
      final sp = speed * (0.8 + _r(k, 1) * 0.45);
      final l = len * (0.55 + _r(k, 8) * 0.9);
      final y = (((secs * sp * 0.5) + _r(k, 2)) % 1.0) * (h + l * 2) - l;
      final gust = 1 + 0.55 * math.sin(secs * 1.1 + layer * 0.7) +
          0.25 * math.sin(secs * 0.37 + _r(k, 9) * 6.28);
      final x = _r(k, 3) * (w + 80) - 40 + y * wind * gust;
      // Some drops are faint, a few catch the light.
      final a = alpha * (0.35 + _r(k, 10) * 0.85);
      final p = Paint()
        ..color = base.withValues(alpha: (a * env).clamp(0.0, 1.0))
        ..strokeWidth = width * (0.75 + _r(k, 11) * 0.6)
        ..strokeCap = StrokeCap.round;
      if (layer == 2) {
        p.maskFilter = MaskFilter.blur(BlurStyle.normal, 0.9);
      }
      final dx = -l * wind * gust * 1.5;
      if (layer == 2) {
        // Nearest drops bend slightly with the gust.
        final path = Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(x + dx * 0.4, y + l * 0.55, x + dx, y + l);
        c.drawPath(path, p);
      } else {
        c.drawLine(Offset(x, y), Offset(x + dx, y + l), p);
      }
    }
  }

  /// Where the drops land: expanding rings plus a tiny upward splash tick,
  /// concentrated in the bottom band of the screen.
  void _splashes(Canvas c, Size s, int n, double alpha) {
    final w = s.width, h = s.height;
    final cnt = (n * quality).round();
    for (var i = 0; i < cnt; i++) {
      final k = i + 5000;
      final period = 0.55 + _r(k, 12) * 0.6;
      final ph = ((secs + _r(k, 13) * period) % period) / period;
      final x = _r(k, 14) * w;
      final y = h - 4 - _r(k, 15) * h * 0.16;
      final r = 1.5 + ph * (5 + _r(k, 16) * 5);
      final a = (1 - ph) * alpha * env;
      final col = Color.lerp(const Color(0xFFD6E4FF), tint, 0.15)!;
      c.drawOval(
          Rect.fromCenter(center: Offset(x, y), width: r * 2.4, height: r * 0.8),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.9
            ..color = col.withValues(alpha: a));
      c.drawLine(Offset(x, y), Offset(x, y - 2.5 * (1 - ph)),
          Paint()
            ..strokeWidth = 0.8
            ..color = col.withValues(alpha: a * 0.7));
    }
  }

  /// Low mist band so rain has atmosphere near the ground.
  void _mist(Canvas c, Size s, double alpha) {
    c.drawRect(
        Offset.zero & s,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.transparent,
              Color.lerp(const Color(0xFF9FB4D6), tint, 0.4)!
                  .withValues(alpha: alpha * env),
            ],
            stops: const [0.62, 1],
          ).createShader(Offset.zero & s));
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
    final (flash, bx, n) =
        storm && drawnBolt ? lightning(size) : (0.0, 0.0, 0);
    // Dim only a little: the screen underneath must stay readable.
    if (rain && wash) {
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
    // Three depths: a high, small, dim bank; a mid bank with shape; and a
    // near bank only for the calm cloud event. Alphas stay low so the screen
    // underneath is never washed out.
    _cloudBank(canvas, size,
        count: 5, top: -0.02, band: 0.22, sizeMin: 46, sizeVar: 38,
        speed: 0.016, alpha: rain ? 0.30 : 0.26, col: cloudCol, salt: 0, lit: lit);
    _cloudBank(canvas, size,
        count: 4, top: 0.05, band: 0.26, sizeMin: 72, sizeVar: 46,
        speed: 0.030, alpha: rain ? 0.40 : 0.30, col: cloudCol, salt: 1, lit: lit);
    if (!rain) {
      _cloudBank(canvas, size,
          count: 2, top: 0.34, band: 0.3, sizeMin: 96, sizeVar: 40,
          speed: 0.048, alpha: 0.22, col: cloudCol, salt: 2, lit: 0);
    }
    _fog(canvas, size, rain ? 0.14 : 0.08, tint, flash);
    if (rain) {
      final wind = storm ? 0.24 : 0.11;
      // Far: thin, faint, many. Mid: readable streaks. Near: few, thick,
      // blurred, fast.
      _rain(canvas, size, 0, storm ? 150 : 120, 0.8, 13, 0.7, 0.30, wind);
      _rain(canvas, size, 1, storm ? 95 : 78, 1.2, 23, 1.15, 0.46, wind);
      _rain(canvas, size, 2, storm ? 40 : 28, 1.9, 46, 1.9, 0.62, wind * 1.25);
      _splashes(canvas, size, storm ? 26 : 18, storm ? 0.5 : 0.42);
      _mist(canvas, size, rain ? 0.16 : 0.1);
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
    if (rain && wash) {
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
