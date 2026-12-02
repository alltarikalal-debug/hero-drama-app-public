import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/hero_config.dart';

/// The owner's cloud, drifting across the top of browse screens.
///
/// One small alpha WebP (139x69, 62 frames at 12 fps, 183 KB) reused for every
/// instance, so the whole effect costs one decoded loop and three composites.
/// `weather.clouds.art = drawn` in the dashboard switches back to the code
/// painter; a missing or broken asset falls back to it too.
class PackClouds {
  PackClouds._();

  static const String asset = 'assets/weather/pack/clouds_drift.webp';

  /// Dashboard: `weather.clouds.art` = `pack` (default) or `drawn`.
  static bool get enabled => HeroConfig.cloudArt == 'pack';

  /// How many clouds drift at once. Three reads as weather without cost; the
  /// dashboard can lower it to 1 or 2 on a weak device.
  static int get instances => HeroConfig.cloudCount.clamp(1, 4);
}

/// Slow drift of the bundled cloud. One ticker for all instances; each has its
/// own scale, height and speed, and wraps around so the loop never jumps.
class PackCloudDrift extends StatefulWidget {
  const PackCloudDrift({
    super.key,
    required this.env,
    required this.seed,
    this.onFailed,
  });

  final double env;
  final int seed;
  final VoidCallback? onFailed;

  @override
  State<PackCloudDrift> createState() => _PackCloudDriftState();
}

class _PackCloudDriftState extends State<PackCloudDrift>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 90),
  )..repeat();
  bool _failed = false;
  bool _warmed = false;

  // scale, top fraction, speed in dp/s, start offset fraction
  static const List<List<double>> _slots = [
    [1.0, 0.10, 5.0, 0.00],
    [0.62, 0.22, 3.4, 0.55],
    [1.35, 0.03, 2.6, 0.30],
    [0.80, 0.30, 4.2, 0.80],
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_warmed) return;
    _warmed = true;
    precacheImage(const AssetImage(PackClouds.asset), context)
        .catchError((Object _) {
      if (!mounted) return;
      setState(() => _failed = true);
      final cb = widget.onFailed;
      if (cb != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => cb());
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      final h = box.maxHeight;
      final count = math.min(PackClouds.instances, _slots.length);
      return IgnorePointer(
        child: Opacity(
          opacity: widget.env.clamp(0.0, 1.0),
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value * _c.duration!.inSeconds;
              final children = <Widget>[];
              for (var i = 0; i < count; i++) {
                final s = _slots[i];
                final cw = 139 * s[0];
                final ch = 69 * s[0];
                final span = w + cw;
                final travelled = (s[3] * span + s[2] * t) % span;
                children.add(Positioned(
                  left: travelled - cw,
                  top: h * s[1],
                  width: cw,
                  height: ch,
                  child: Image.asset(
                    PackClouds.asset,
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.low,
                    gaplessPlayback: true,
                    excludeFromSemantics: true,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ));
              }
              return Stack(children: children);
            },
          ),
        ),
      );
    });
  }
}
