import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

/// Loading indicator in the app's style: a gold ring turning around a 福
/// glyph. Static under reduce-motion.
class GlyphLoader extends StatefulWidget {
  const GlyphLoader({super.key, this.size = 44});
  final double size;

  @override
  State<GlyphLoader> createState() => _GlyphLoaderState();
}

class _GlyphLoaderState extends State<GlyphLoader> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (still) _c.stop();
    // A screen reader used to get the bare character 福 here, in every locale,
    // on every pull-to-refresh, every remote image and the discover and search
    // loading states. The ring announces itself instead and the glyph is
    // excluded from semantics - it is decoration, not text.
    final l10n = AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    return Semantics(
      key: const Key('glyph_loader'),
      container: true,
      liveRegion: true,
      label: l10n.loading,
      excludeSemantics: true,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Stack(alignment: Alignment.center, children: [
          AnimatedBuilder(
            animation: _c,
            builder: (_, __) => CustomPaint(
                size: Size.square(widget.size),
                painter: _RingPainter(still ? 0.0 : _c.value)),
          ),
          ExcludeSemantics(
            // The glyph is decoration sized from the box, so it does not take
            // the user's text scale.
            //
            // It did: fontSize 18.5 doubled to 37 while the box stayed 44, and
            // the 福's ink is about 1.3 em, so 48 px of ink sat in a 37x37
            // paragraph inside a Stack with a hardEdge clip - the mark was cut
            // top and bottom while it spun, on every loading state, every
            // pull-to-refresh and every image placeholder at 200%.
            child: Text('福',
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                    color: const Color(0xFFE8C65A),
                    fontSize: widget.size * 0.42,
                    fontWeight: FontWeight.w900,
                    height: 1)),
          ),
        ]),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size s) {
    final r = Rect.fromLTWH(3, 3, s.width - 6, s.height - 6);
    canvas.drawArc(
        r,
        0,
        math.pi * 2,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0x33E8C65A));
    canvas.drawArc(
        r,
        t * 2 * math.pi,
        math.pi * 0.7,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFFFE9A8));
  }

  @override
  bool shouldRepaint(covariant _RingPainter o) => o.t != t;
}
