import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../theme/world_theme.dart';
import 'snake_engine.dart';
import 'snake_fx.dart';
import '../../theme/app_theme.dart';

const kSnakeCrimson = AppTheme.crimson;
const kSnakeDeepRed = Color(0xFF7A0A14);
const kSnakeGold = AppTheme.goldBright;
const kSnakeGoldDeep = Color(0xFFD4902A);

/// Fixed colours of the three reward lanterns (state colours, they do not
/// follow the character).
const kSnakePowerColor = AppTheme.amberStrong;
const kSnakeSlowColor = Color(0xFF2BB5C9);
const kSnakeTrapColor = Color(0xFF9A4DDB);

Color snakeBonusColor(SnakeBonusKind k) => switch (k) {
      SnakeBonusKind.power => kSnakePowerColor,
      SnakeBonusKind.slow => kSnakeSlowColor,
      SnakeBonusKind.trap => kSnakeTrapColor,
    };

/// Character colour in Worlds, the original crimson in Classic.
Color snakeMainColor() => WorldTheme.accent ?? kSnakeCrimson;

/// Draws the board: grid, lantern, reward lantern, stone pillars, and ONE
/// continuous tapering dragon body (smoothly interpolated between steps), with
/// scales, dorsal gold ridge, a decorated head, plus the effects layer.
class SnakePainter extends CustomPainter {
  SnakePainter({required this.engine, required this.t, required this.pulse, this.fx});
  final SnakeEngine engine;
  final double t; // 0..1 progress of the current step
  final double pulse; // 0..1 looping, for the lantern glow
  final SnakeFx? fx;

  late Color _main;
  late Color _light;
  late Color _deep;
  double _scale = 1.0;

  @override
  void paint(Canvas canvas, Size size) {
    final cw = size.width / engine.cols;
    final ch = size.height / engine.rows;
    final cell = math.min(cw, ch);
    final ox = (size.width - cell * engine.cols) / 2;
    final oy = (size.height - cell * engine.rows) / 2;
    Offset c(num x, num y) => Offset(ox + (x + 0.5) * cell, oy + (y + 0.5) * cell);

    _main = switch (engine.effect) {
      SnakeBonusKind.power => kSnakePowerColor,
      SnakeBonusKind.slow => kSnakeSlowColor,
      SnakeBonusKind.trap => kSnakePurpleBody,
      null => snakeMainColor(),
    };
    _light = Color.lerp(_main, Colors.white, 0.3)!;
    _deep = Color.lerp(_main, Colors.black, 0.5)!;
    _scale = engine.isBig ? 1.0 + 0.3 * (0.85 + 0.15 * math.sin(pulse * 2 * math.pi * 3)) : 1.0;

    canvas.save();
    final sh = fx?.shakeOffset() ?? Offset.zero;
    canvas.translate(sh.dx, sh.dy);

    _tint(canvas, size);
    _grid(canvas, ox, oy, cell);
    for (final o in engine.obstacles) {
      _pillar(canvas, c(o.x, o.y), cell);
    }
    final b = engine.bonus;
    if (b != null) _bonusLantern(canvas, c(b.cell.x, b.cell.y), cell, b);
    _lantern(canvas, c(engine.food.x, engine.food.y), cell);
    _body(canvas, c, cell);
    fx?.paint(canvas, size, c, cell);
    canvas.restore();
  }

  /// Soft board tint while an effect is active (cyan slow, purple trap, gold power).
  void _tint(Canvas canvas, Size size) {
    final e = engine.effect;
    if (e == null) return;
    final col = snakeBonusColor(e);
    final a = 0.06 + 0.04 * math.sin(pulse * 2 * math.pi * 2);
    canvas.drawRect(Offset.zero & size, Paint()..color = col.withValues(alpha: a));
    if (e == SnakeBonusKind.trap) {
      // dark vignette to make the trap feel dangerous
      canvas.drawRect(
          Offset.zero & size,
          Paint()
            ..shader = ui.Gradient.radial(size.center(Offset.zero), size.longestSide * 0.7,
                [Colors.transparent, kSnakeTrapColor.withValues(alpha: 0.22)]));
    }
  }

  void _grid(Canvas canvas, double ox, double oy, double cell) {
    // The grid has to read at every cell size: a 0.6 px line on a 40 px cell is
    // a faint mesh, which is what a tablet board looked like.
    final p = Paint()
      ..color = (WorldTheme.accent ?? const Color(0xFFFF8A5C)).withValues(alpha: 0.16)
      ..strokeWidth = (cell * 0.045).clamp(0.6, 1.6);
    for (var i = 0; i <= engine.cols; i++) {
      canvas.drawLine(Offset(ox + i * cell, oy), Offset(ox + i * cell, oy + engine.rows * cell), p);
    }
    for (var j = 0; j <= engine.rows; j++) {
      canvas.drawLine(Offset(ox, oy + j * cell), Offset(ox + engine.cols * cell, oy + j * cell), p);
    }
  }

  void _pillar(Canvas canvas, Offset o, double cell) {
    final r = Rect.fromCenter(center: o, width: cell * 0.86, height: cell * 0.86);
    final rr = RRect.fromRectAndRadius(r, Radius.circular(cell * 0.18));
    canvas.drawRRect(rr.shift(const Offset(1.5, 2.5)), Paint()..color = const Color(0x66000000));
    canvas.drawRRect(
        rr,
        Paint()
          ..shader = ui.Gradient.linear(r.topLeft, r.bottomRight, [const Color(0xFF6B5B55), const Color(0xFF2E2522)]));
    canvas.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = kSnakeGoldDeep.withValues(alpha: 0.8));
    // crack
    canvas.drawLine(o.translate(-cell * 0.15, -cell * 0.25), o.translate(cell * 0.05, cell * 0.05),
        Paint()..color = Colors.black.withValues(alpha: 0.5)..strokeWidth = 1);
    // glyph-ish mark
    canvas.drawCircle(o.translate(cell * 0.12, cell * 0.12), cell * 0.07, Paint()..color = kSnakeGold.withValues(alpha: 0.7));
  }

  void _lantern(Canvas canvas, Offset o, double cell) {
    final r = cell * 0.36;
    final glow = 0.55 + 0.35 * math.sin(pulse * 2 * math.pi);
    final lc = snakeMainColor();
    canvas.drawCircle(
        o,
        r * 2.0,
        Paint()
          ..shader = ui.Gradient.radial(o, r * 2.0,
              [kSnakeGold.withValues(alpha: 0.35 * glow), Colors.transparent]));
    // caps
    final cap = Paint()..color = kSnakeGold;
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o.translate(0, -r * 1.0), width: r * 0.8, height: r * 0.3), const Radius.circular(2)), cap);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o.translate(0, r * 1.0), width: r * 0.8, height: r * 0.3), const Radius.circular(2)), cap);
    // body
    final rect = Rect.fromCenter(center: o, width: r * 1.7, height: r * 1.7);
    canvas.drawOval(
        rect,
        Paint()
          ..shader = ui.Gradient.radial(o.translate(-r * 0.3, -r * 0.3), r * 1.2,
              [Color.lerp(lc, Colors.white, 0.3)!, lc, Color.lerp(lc, Colors.black, 0.5)!], [0, 0.6, 1]));
    canvas.drawLine(o.translate(0, -r * 0.8), o.translate(0, r * 0.8),
        Paint()..color = kSnakeGold.withValues(alpha: 0.5)..strokeWidth = 1);
    canvas.drawLine(o.translate(0, r * 1.15), o.translate(0, r * 1.7),
        Paint()..color = kSnakeGold..strokeWidth = 1.4);
  }

  /// Reward lantern: bigger, coloured by kind, with an icon, a spinning halo
  /// and a countdown ring that blinks in the last 3 seconds.
  void _bonusLantern(Canvas canvas, Offset o, double cell, SnakeBonus b) {
    if (b.ttlMs < 3000 && ((b.ttlMs ~/ 150) % 2 == 0)) return; // blink
    final col = snakeBonusColor(b.kind);
    final r = cell * 0.44;
    final glow = 0.6 + 0.4 * math.sin(pulse * 2 * math.pi * 2);
    canvas.drawCircle(
        o, r * 3.0, Paint()..shader = ui.Gradient.radial(o, r * 3.0, [col.withValues(alpha: 0.45 * glow), Colors.transparent]));
    // spinning halo dots
    for (var i = 0; i < 6; i++) {
      final a = pulse * 2 * math.pi * 2 + i * math.pi / 3;
      canvas.drawCircle(o + Offset(math.cos(a), math.sin(a)) * (r * 1.7), cell * 0.06, Paint()..color = col);
    }
    // countdown ring
    canvas.drawArc(
        Rect.fromCircle(center: o, radius: r * 1.35),
        -math.pi / 2,
        2 * math.pi * (b.ttlMs / b.maxMs).clamp(0.0, 1.0),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.85));
    final rect = Rect.fromCenter(center: o, width: r * 1.9, height: r * 1.9);
    canvas.drawOval(
        rect,
        Paint()
          ..shader = ui.Gradient.radial(o.translate(-r * 0.3, -r * 0.3), r * 1.3,
              [Color.lerp(col, Colors.white, 0.55)!, col, Color.lerp(col, Colors.black, 0.5)!], [0, 0.55, 1]));
    canvas.drawOval(rect, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.4..color = kSnakeGold);
    // icon
    final ip = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.4, cell * 0.08)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    switch (b.kind) {
      case SnakeBonusKind.power: // lightning bolt
        final p = Path()
          ..moveTo(o.dx + r * 0.15, o.dy - r * 0.7)
          ..lineTo(o.dx - r * 0.35, o.dy + r * 0.05)
          ..lineTo(o.dx + r * 0.05, o.dy + r * 0.05)
          ..lineTo(o.dx - r * 0.15, o.dy + r * 0.7);
        canvas.drawPath(p, ip);
      case SnakeBonusKind.slow: // snowflake
        for (var i = 0; i < 3; i++) {
          final a = i * math.pi / 3;
          canvas.drawLine(o + Offset(math.cos(a), math.sin(a)) * r * 0.6, o - Offset(math.cos(a), math.sin(a)) * r * 0.6, ip);
        }
      case SnakeBonusKind.trap: // cross-out
        canvas.drawLine(o.translate(-r * 0.45, -r * 0.45), o.translate(r * 0.45, r * 0.45), ip);
        canvas.drawLine(o.translate(r * 0.45, -r * 0.45), o.translate(-r * 0.45, r * 0.45), ip);
    }
  }

  void _body(Canvas canvas, Offset Function(num, num) c, double cell) {
    final b = engine.body;
    // Control points: interpolated head -> cells -> interpolated tail.
    final pts = <Offset>[];
    final h = b.first;
    final h1 = b.length > 1 ? b[1] : h;
    pts.add(Offset.lerp(c(h1.x, h1.y), c(h.x, h.y), t)!);
    for (var i = 1; i < b.length - 1; i++) {
      pts.add(c(b[i].x, b[i].y));
    }
    final tail = b.last;
    final pt = engine.prevTail ?? tail;
    pts.add(engine.ateLast ? c(tail.x, tail.y) : Offset.lerp(c(pt.x, pt.y), c(tail.x, tail.y), t)!);
    if (pts.length < 2) return;

    // Densify into a smooth polyline (Chaikin x2) from head [0] to tail [n].
    var line = pts;
    for (var k = 0; k < 2; k++) {
      final out = <Offset>[line.first];
      for (var i = 0; i < line.length - 1; i++) {
        out.add(Offset.lerp(line[i], line[i + 1], 0.25)!);
        out.add(Offset.lerp(line[i], line[i + 1], 0.75)!);
      }
      out.add(line.last);
      line = out;
    }
    // Resample every ~2.2px.
    final samples = <Offset>[];
    var acc = 0.0;
    samples.add(line.first);
    for (var i = 1; i < line.length; i++) {
      final seg = (line[i] - line[i - 1]).distance;
      var d = 2.2 - acc;
      while (d <= seg) {
        samples.add(Offset.lerp(line[i - 1], line[i], d / seg)!);
        d += 2.2;
      }
      acc = seg - (d - 2.2);
    }
    final n = samples.length;
    if (n < 10) return;
    double radius(int i) {
      final f = i / math.max(1, n - 1); // 0 head .. 1 tail
      final base = cell * 0.46 * _scale;
      if (f < 0.55) return base;
      final k = (f - 0.55) / 0.45;
      return base * (1 - 0.82 * k * k * (3 - 2 * k) * 0.95 - 0.05 * k);
    }

    // Aura under the snake while powered.
    if (engine.isBig) {
      canvas.drawCircle(samples.first, cell * 1.9,
          Paint()..shader = ui.Gradient.radial(samples.first, cell * 1.9, [kSnakePowerColor.withValues(alpha: 0.4), Colors.transparent]));
    }

    // Shadow + body, tail to head so the head overlaps.
    for (var i = n - 1; i >= 0; i--) {
      final o = samples[i];
      final r = radius(i);
      canvas.drawCircle(o.translate(1.5, 2.5), r, Paint()..color = const Color(0x55000000));
    }
    for (var i = n - 1; i >= 0; i--) {
      final o = samples[i];
      final r = radius(i);
      final shade = Paint()
        ..shader = ui.Gradient.radial(o.translate(-r * 0.35, -r * 0.4), r * 1.5, [_light, _main, _deep], [0, 0.55, 1]);
      canvas.drawCircle(o, r, shade);
    }
    // Gold dorsal ridge.
    final ridge = Paint()
      ..color = kSnakeGold.withValues(alpha: 0.85)
      ..strokeCap = StrokeCap.round;
    for (var i = 6; i < n - 2; i++) {
      final f = i / (n - 1);
      ridge.strokeWidth = math.max(0.8, cell * 0.12 * _scale * (1 - f * 0.6));
      canvas.drawLine(samples[i], samples[i - 1], ridge);
    }
    // Scales: gold crescents along the body, every ~7px.
    final scale = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round
      ..color = kSnakeGold.withValues(alpha: 0.6);
    for (var i = 8; i < n - 3; i += 3) {
      final f = i / (n - 1);
      final r = radius(i);
      final dir = (samples[i - 1] - samples[i + 1]);
      if (dir.distance == 0) continue;
      final ang = math.atan2(dir.dy, dir.dx);
      final rect = Rect.fromCircle(center: samples[i], radius: r * 0.62);
      canvas.drawArc(rect, ang - 0.9 + math.pi, 1.8, false, scale..strokeWidth = math.max(0.7, 1.1 * (1 - f * 0.5)));
    }
    // Belly highlight (depth): soft light on the upper-left edge.
    for (var i = 0; i < n; i += 2) {
      final r = radius(i);
      canvas.drawCircle(samples[i].translate(-r * 0.3, -r * 0.34), r * 0.28,
          Paint()..color = Colors.white.withValues(alpha: 0.10));
    }
    // Tail tip: gold bead.
    canvas.drawCircle(samples.last, math.max(2.0, cell * 0.12), Paint()..color = kSnakeGold);

    _head(canvas, samples, cell);
  }

  void _head(Canvas canvas, List<Offset> s, double cell) {
    final head = s.first;
    final nxt = s[math.min(s.length - 1, 7)];
    final v = head - nxt;
    final ang = v.distance == 0 ? 0.0 : math.atan2(v.dy, v.dx); // facing direction
    canvas.save();
    canvas.translate(head.dx, head.dy);
    canvas.rotate(ang);
    final u = cell * _scale; // local units; +x = forward
    // Whiskers
    final wh = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..color = kSnakeGold;
    for (final side in [-1.0, 1.0]) {
      final p = Path()
        ..moveTo(u * 0.35, side * u * 0.18)
        ..quadraticBezierTo(u * 0.9, side * u * 0.55, u * 0.7, side * u * 0.95);
      canvas.drawPath(p, wh);
      // Horns
      final horn = Path()
        ..moveTo(-u * 0.05, side * u * 0.30)
        ..quadraticBezierTo(-u * 0.30, side * u * 0.70, -u * 0.62, side * u * 0.62);
      canvas.drawPath(horn, wh..strokeWidth = 2.0);
      wh.strokeWidth = 1.2;
    }
    // Head shape: rounded snout wider at the back.
    final hp = Path()
      ..moveTo(u * 0.62, 0)
      ..cubicTo(u * 0.55, -u * 0.30, u * 0.15, -u * 0.52, -u * 0.30, -u * 0.44)
      ..lineTo(-u * 0.30, u * 0.44)
      ..cubicTo(u * 0.15, u * 0.52, u * 0.55, u * 0.30, u * 0.62, 0)
      ..close();
    canvas.drawPath(
        hp,
        Paint()
          ..shader = ui.Gradient.radial(Offset(u * 0.1, -u * 0.2), u * 0.9, [_light, _main, _deep], [0, 0.55, 1]));
    canvas.drawPath(hp, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = kSnakeGold);
    // Forehead gold mark (diamond)
    final mark = Path()
      ..moveTo(u * 0.12, 0)
      ..lineTo(u * 0.0, -u * 0.10)
      ..lineTo(-u * 0.12, 0)
      ..lineTo(u * 0.0, u * 0.10)
      ..close();
    canvas.drawPath(mark, Paint()..color = kSnakeGold);
    // Eyes (trap: crossed, dizzy look)
    final dizzy = engine.reversed;
    for (final side in [-1.0, 1.0]) {
      final e = Offset(u * 0.28, side * u * 0.24);
      canvas.drawCircle(e, u * 0.12, Paint()..color = Colors.white);
      if (dizzy) {
        final xp = Paint()..color = Colors.black..strokeWidth = 1.4..strokeCap = StrokeCap.round;
        canvas.drawLine(e.translate(-u * 0.06, -u * 0.06), e.translate(u * 0.06, u * 0.06), xp);
        canvas.drawLine(e.translate(u * 0.06, -u * 0.06), e.translate(-u * 0.06, u * 0.06), xp);
      } else {
        canvas.drawCircle(e.translate(u * 0.03, 0), u * 0.06, Paint()..color = Colors.black);
      }
    }
    // Nostrils
    for (final side in [-1.0, 1.0]) {
      canvas.drawCircle(Offset(u * 0.54, side * u * 0.09), u * 0.03, Paint()..color = _deep);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant SnakePainter old) => true;
}
const kSnakePurpleBody = Color(0xFF8E3BD1);
