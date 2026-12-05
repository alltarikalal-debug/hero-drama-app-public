import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The app's one coin, drawn rather than set as a glyph.
///
/// A coin is a disc with a raised rim and a visible edge, not a ball: the edge
/// gives the profile, the rim gives the strike, one specular arc gives the
/// metal, and a soft contact shadow puts it on the surface. The face carries an
/// embossed play mark - the glyph this app uses everywhere for "watch" - and,
/// when a count is given, that count on a recessed face plate so the number is
/// part of the coin and not a label floating over it.
///
/// No currency sign: the app is for Chinese viewers, and the dollar coin it
/// used to show (the `coin.png` asset and the Material `monetization_on` glyph
/// behind it) put a "$" on the currency. Every surface that shows a coin as an
/// icon uses this widget, so the Match-3 COINS chip and the coin bubble are the
/// same coin.
class CoinFace extends StatelessWidget {
  const CoinFace({super.key, required this.size, this.count, this.showMark = true});

  final double size;
  final int? count;
  final bool showMark;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _CoinPainter(count: count, showMark: showMark)),
      );
}

class _CoinPainter extends CustomPainter {
  _CoinPainter({this.count, required this.showMark});

  final int? count;
  final bool showMark;

  static const Color _light = Color(0xFFF8E39B);
  static const Color _gold = Color(0xFFE2B143);
  static const Color _deep = Color(0xFFB37D1E);
  static const Color _shadow = Color(0xFF6E4712);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    // The edge is the coin's thickness. It takes the bottom of the box so the
    // disc sits a little high: a coin resting on a surface shows its rim, not a
    // perfect circle.
    final edge = s * 0.06;
    final r = (s - edge * 1.6) / 2;
    final c = Offset(size.width / 2, r + edge * 0.5);

    // Contact shadow: widest at the base of the disc, gone by the box edge.
    final shadowRect = Rect.fromCenter(
        center: Offset(c.dx, c.dy + r * 0.98), width: r * 1.9, height: r * 0.6);
    canvas.drawOval(
      shadowRect,
      Paint()
        ..shader = RadialGradient(colors: [
          Colors.black.withValues(alpha: 0.42),
          Colors.black.withValues(alpha: 0.0),
        ]).createShader(shadowRect),
    );

    final face = Rect.fromCircle(center: c, radius: r);

    // The edge, seen as the band under the face.
    canvas.drawCircle(c.translate(0, edge), r, Paint()..color = _shadow);
    canvas.drawCircle(
      c.translate(0, edge * 0.6),
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_deep, _shadow],
        ).createShader(face),
    );

    // The face: metal, lit from the upper left, warm and dark at the lower
    // right. Three stops read as a struck surface; two read as flat yellow.
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment(-0.75, -1),
          end: Alignment(0.65, 1),
          colors: [_light, _gold, _deep],
          stops: [0.0, 0.52, 1.0],
        ).createShader(face),
    );

    // Raised rim: light where the light hits the inner bevel, dark opposite.
    final rimW = r * 0.13;
    canvas.drawCircle(
      c,
      r - rimW / 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = rimW
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_light, _gold, _shadow],
          stops: [0.0, 0.45, 1.0],
        ).createShader(face),
    );
    canvas.drawCircle(
      c,
      r - rimW,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.03
        ..color = _shadow.withValues(alpha: 0.55),
    );

    // One specular arc across the upper left, inside the rim.
    canvas.save();
    canvas.clipPath(Path()..addOval(face));
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r * 0.74),
      math.pi * 1.12,
      math.pi * 0.34,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.11
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Colors.white.withValues(alpha: 0.0),
            Colors.white.withValues(alpha: 0.62),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(face),
    );
    canvas.restore();

    final n = count;
    final inner = r - rimW * 1.35;
    // Where the mark and the plate sit inside the rim.
    final hasPlate = n != null;
    final markCy = hasPlate ? c.dy - inner * 0.30 : c.dy;
    final markSize = inner * (hasPlate ? 0.62 : 0.86);

    if (showMark) _playMark(canvas, Offset(c.dx, markCy), markSize);

    if (hasPlate) {
      final plateW = inner * 1.42;
      final plateH = inner * 0.62;
      final plate = RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: Offset(c.dx, c.dy + inner * 0.36), width: plateW, height: plateH),
        Radius.circular(plateH * 0.42),
      );
      // Recessed: darker than the face, shadowed along the top lip and lit
      // along the bottom one. A light outline all the way round read as a
      // raised button, which is the opposite of a struck face.
      canvas.drawRRect(plate, Paint()..color = _shadow.withValues(alpha: 0.40));
      final lip = math.max(0.7, r * 0.03);
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = lip;
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(
          plate.left - lip, plate.center.dy, plate.right + lip, plate.bottom + lip));
      canvas.drawRRect(plate, stroke..color = _light.withValues(alpha: 0.55));
      canvas.restore();
      canvas.save();
      canvas.clipRect(Rect.fromLTRB(
          plate.left - lip, plate.top - lip, plate.right + lip, plate.center.dy));
      canvas.drawRRect(plate, stroke..color = _shadow.withValues(alpha: 0.55));
      canvas.restore();
      _engraved(canvas, '$n', Offset(c.dx, c.dy + inner * 0.36), plateH * 0.72, plateW * 0.86);
    }
  }

  /// The play mark, embossed: a dark copy below and a light face on top, which
  /// is how a raised shape reads on metal.
  void _playMark(Canvas canvas, Offset c, double s) {
    final tri = Path()
      ..moveTo(c.dx - s * 0.26, c.dy - s * 0.34)
      ..lineTo(c.dx + s * 0.38, c.dy)
      ..lineTo(c.dx - s * 0.26, c.dy + s * 0.34)
      ..close();
    final down = Matrix4.translationValues(0, s * 0.045, 0);
    canvas.drawPath(tri.transform(down.storage), Paint()..color = _shadow.withValues(alpha: 0.55));
    // Filled in the deeper metal with a lit upper edge: a light-on-gold mark
    // alone was too faint to read as a strike at 108dp.
    final markRect = Rect.fromCenter(center: c, width: s, height: s);
    canvas.drawPath(
      tri,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_gold, _deep],
        ).createShader(markRect),
    );
    canvas.drawPath(
      tri,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.6, s * 0.022)
        ..color = _light.withValues(alpha: 0.85),
    );
  }

  /// Engraved numerals: a light cut edge under dark ink, so the number looks
  /// pressed into the metal instead of printed on it.
  void _engraved(Canvas canvas, String text, Offset c, double fontSize, double maxW) {
    TextPainter make(Color color, double dy) => TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(
              color: color,
              fontSize: fontSize,
              fontWeight: FontWeight.w900,
              fontFamily: 'Inter',
              height: 1.0,
              letterSpacing: -0.2,
            ),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout(maxWidth: maxW);

    final light = make(_light.withValues(alpha: 0.85), 0);
    light.paint(canvas, Offset(c.dx - light.width / 2, c.dy - light.height / 2 + fontSize * 0.055));
    final dark = make(_shadow, 0);
    dark.paint(canvas, Offset(c.dx - dark.width / 2, c.dy - dark.height / 2));
  }

  @override
  bool shouldRepaint(covariant _CoinPainter old) =>
      old.count != count || old.showMark != showMark;
}
