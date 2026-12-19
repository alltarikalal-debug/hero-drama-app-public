import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// A full-bleed backdrop image that drifts against the page scroll.
///
/// Feed it the page's scroll offset; the image moves a fraction of that
/// distance and is scaled up by the same fraction, so no edge is ever
/// exposed. With no offset it behaves like a plain cover image.
class ParallaxBackdrop extends StatelessWidget {
  const ParallaxBackdrop({
    super.key,
    required this.asset,
    this.scroll,
    this.strength = 0.22,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.color,
  });

  final String asset;
  final ValueListenable<double>? scroll;

  /// How far the image drifts per pixel of scroll (0 = still).
  final double strength;
  final BoxFit fit;
  final Alignment alignment;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final s = strength.clamp(0.0, 0.5);
    final image = Transform.scale(
      scale: 1 + 2 * s,
      child: Image.asset(
        asset,
        fit: fit,
        alignment: alignment,
        color: color,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      ),
    );
    final offset = scroll;
    if (offset == null) return ClipRect(child: image);
    return ClipRect(
      child: LayoutBuilder(builder: (context, c) {
        final maxShift = (c.maxHeight.isFinite ? c.maxHeight : 600.0) * s;
        return ValueListenableBuilder<double>(
          valueListenable: offset,
          builder: (context, v, child) => Transform.translate(
            offset: Offset(0, (-v * s).clamp(-maxShift, maxShift)),
            child: child,
          ),
          child: image,
        );
      }),
    );
  }
}
