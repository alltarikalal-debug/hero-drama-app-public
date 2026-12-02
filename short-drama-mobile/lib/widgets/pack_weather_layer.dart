import 'package:flutter/material.dart';

import '../core/hero_config.dart';
import '../services/weather_service.dart';

/// Muse's painted weather, bundled as a small animated WebP loop.
///
/// The owner approved only the lightning, so `storm_lightning.webp` (120x213,
/// 8 fps) is the single bundled effect: it layers on top of the drawn storm
/// when `weather.art = pack`. Every other kind keeps the drawn painter, which
/// is also the default and the fallback when the loop cannot be decoded.
class PackWeather {
  PackWeather._();

  /// Dashboard: `weather.art` = `pack` (Muse's lightning on top of the drawn
  /// storm) or `drawn` (default, drawn weather only).
  static const String configSection = 'weather';

  static bool get enabled => HeroConfig.weatherArt == 'pack';

  /// The bundled loop for a weather kind, or null when this kind has none.
  static String? assetFor(WxKind kind) {
    // Only the lightning is approved art; every other kind is drawn in code.
    if (kind == WxKind.storm) return 'assets/weather/pack/storm_lightning.webp';
    return null;
  }

  /// Every bundled loop. The tests check each one is really in the bundle.
  static const List<String> allAssets = [
    'assets/weather/pack/storm_lightning.webp',
  ];
}

/// The overlay itself: the bundled loop, faded in and out with the event's
/// envelope, covering the screen without touching layout.
class PackWeatherOverlay extends StatefulWidget {
  const PackWeatherOverlay({
    super.key,
    required this.kind,
    required this.env,
    this.onFailed,
  });

  final WxKind kind;
  final double env;

  /// Called once if the bundled loop cannot be decoded, so the caller can put
  /// the drawn weather back instead of leaving an empty layer.
  final VoidCallback? onFailed;

  @override
  State<PackWeatherOverlay> createState() => _PackWeatherOverlayState();
}

class _PackWeatherOverlayState extends State<PackWeatherOverlay> {
  bool _failed = false;
  bool _warmed = false;

  void _reportFailure() {
    if (_failed) return;
    _failed = true;
    final cb = widget.onFailed;
    if (cb == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => cb());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final asset = PackWeather.assetFor(widget.kind);
    if (asset == null || _warmed) return;
    _warmed = true;
    precacheImage(AssetImage(asset), context).catchError((Object _) {
      if (mounted) setState(_reportFailure);
    });
  }

  @override
  Widget build(BuildContext context) {
    final asset = PackWeather.assetFor(widget.kind);
    if (asset == null || _failed) return const SizedBox.shrink();
    return Opacity(
      opacity: widget.env.clamp(0.0, 1.0),
      child: Image.asset(
        asset,
        fit: BoxFit.cover,
        alignment: Alignment.center,
        filterQuality: FilterQuality.low,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: (_, __, ___) {
          _reportFailure();
          return const SizedBox.shrink();
        },
      ),
    );
  }
}
