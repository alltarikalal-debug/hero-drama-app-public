import 'package:flutter/material.dart';

import '../core/hero_config.dart';
import '../services/weather_service.dart';

/// Muse's painted weather, bundled as small animated WebP loops.
///
/// One overlay is on screen at a time (the weather layer shows one event at a
/// time), each is a 120x213 loop at 8 fps, and the whole set is 2 MB. The
/// code-drawn weather in [WeatherOverlayPainter] stays in the app as the
/// fallback: `weather.art = drawn` in the dashboard switches back to it, and a
/// missing or broken asset falls back to it too.
class PackWeather {
  PackWeather._();

  /// Dashboard: `weather.art` = `pack` (default) or `drawn`.
  static const String configSection = 'weather';

  static bool get enabled => HeroConfig.weatherArt == 'pack';

  /// The bundled loop for a weather kind, or null when this kind has none.
  static String? assetFor(WxKind kind) {
    switch (kind) {
      case WxKind.rain:
        return 'assets/weather/pack/rain.webp';
      case WxKind.storm:
        return 'assets/weather/pack/storm_lightning.webp';
      case WxKind.clouds:
        return 'assets/weather/pack/clouds_fog.webp';
      case WxKind.snow:
        return 'assets/weather/pack/snow.webp';
      case WxKind.petals:
        return 'assets/weather/pack/petals.webp';
      case WxKind.sparks:
        return 'assets/weather/pack/embers.webp';
    }
  }

  /// Every bundled loop. The tests check each one is really in the bundle.
  static const List<String> allAssets = [
    'assets/weather/pack/rain.webp',
    'assets/weather/pack/storm_lightning.webp',
    'assets/weather/pack/clouds_fog.webp',
    'assets/weather/pack/snow.webp',
    'assets/weather/pack/petals.webp',
    'assets/weather/pack/embers.webp',
    'assets/weather/pack/sparkles.webp',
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
