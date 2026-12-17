import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/media/weather_service.dart';

/// Page transition: an ink-and-cloud circle opens from the centre and reveals
/// the new page. Cheap (one clip, one fade). Calm mode and reduce-motion fall
/// back to a plain fade.
class InkTransitionsBuilder extends PageTransitionsBuilder {
  const InkTransitionsBuilder();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context,
      Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (WeatherService.instance.calm || reduce || route.isFirst) {
      return FadeTransition(opacity: animation, child: child);
    }
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, c) {
        final t = Curves.easeOutCubic.transform(animation.value);
        // Once the ink has covered the page, drop both layers: a ClipPath
        // stays a clip on every repaint of the pushed route (every scroll
        // frame of a detail page) for as long as the route is on the stack.
        if (t >= 1) return c!;
        return ClipPath(
          clipper: _InkClipper(t),
          child: Opacity(opacity: (0.4 + 0.6 * t).clamp(0.0, 1.0), child: c),
        );
      },
    );
  }
}

class _InkClipper extends CustomClipper<Path> {
  _InkClipper(this.t);
  final double t;

  @override
  Path getClip(Size s) {
    if (t >= 1) return Path()..addRect(Offset.zero & s);
    final c = s.center(Offset.zero);
    final r = math.sqrt(s.width * s.width + s.height * s.height) / 2 * 1.05 * t;
    final p = Path();
    // Slightly irregular blot so it reads as ink, not a perfect circle.
    p.addOval(Rect.fromCircle(center: c, radius: r));
    p.addOval(Rect.fromCircle(center: c + Offset(r * 0.18, -r * 0.12), radius: r * 0.92));
    p.addOval(Rect.fromCircle(center: c + Offset(-r * 0.15, r * 0.14), radius: r * 0.9));
    return p;
  }

  @override
  bool shouldReclip(covariant _InkClipper o) => o.t != t;
}

const kInkPageTransitions = PageTransitionsTheme(builders: {
  TargetPlatform.android: InkTransitionsBuilder(),
  TargetPlatform.iOS: InkTransitionsBuilder(),
});
