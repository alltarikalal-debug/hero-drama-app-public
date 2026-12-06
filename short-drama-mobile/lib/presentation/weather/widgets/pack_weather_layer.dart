import 'package:flutter/material.dart';

import '../../../core/hero_config.dart';
import '../../../services/media/weather_service.dart';

/// Muse's painted weather, bundled as animated WebP loops.
///
/// Painted loops ship for storm (`storm_lightning.webp`, 120x213) and, since
/// the U5 art pass, for rain, snow, petals and sparks (540x960, 24 fps,
/// seamless particle loops with no full-frame tint).
///
/// Single-layer rule (enforced in `weather_layer.dart`): while a kind's
/// loop is on screen it is the ONLY rendering of that kind — the drawn
/// painter and the sprite drift stand down, so no effect is ever painted
/// twice. Storm is the one exception by design: its loop is only the
/// lightning bolt and its glow, so the drawn storm keeps painting the rain
/// and sky underneath with its wash and drawn bolt switched off. Clouds
/// keep their own PackClouds system and return null here. The drawn painter
/// remains the default and the fallback when a loop cannot be decoded.
///
/// Materialization: the four U5 loops travel as `.webp.b64` sidecars next
/// to their target `.webp` paths; F16 decodes them over those paths when
/// the branch merges. Until then the overlay's decode fails, `onFailed`
/// fires and the drawn weather stays — the wiring is safe before and after
/// the decode step, but the loops only appear once it has run.
class PackWeather {
  PackWeather._();

  /// Dashboard: `weather.art` = `pack` (Muse's painted loops take over —
  /// each loop replaces the drawn weather for its kind, storm's lightning
  /// excepted, see the class doc) or `drawn` (default, drawn weather only).
  static const String configSection = 'weather';

  static bool get enabled => HeroConfig.weatherArt == 'pack';

  /// The bundled loop for a weather kind, or null when this kind has none.
  static String? assetFor(WxKind kind) {
    switch (kind) {
      case WxKind.storm:
        return 'assets/weather/pack/storm_lightning.webp';
      case WxKind.rain:
        return 'assets/weather/pack/rain.webp';
      case WxKind.snow:
        return 'assets/weather/pack/snow.webp';
      case WxKind.petals:
        return 'assets/weather/pack/petals.webp';
      case WxKind.sparks:
        return 'assets/weather/pack/sparks.webp';
      case WxKind.clouds:
        // Clouds are served by PackClouds (assets/weather/pack/muse/* and
        // clouds_drift.webp), not by this overlay.
        return null;
    }
  }

  /// Every bundled loop. The tests check each one is really in the bundle.
  static const List<String> allAssets = [
    'assets/weather/pack/storm_lightning.webp',
    'assets/weather/pack/rain.webp',
    'assets/weather/pack/snow.webp',
    'assets/weather/pack/petals.webp',
    'assets/weather/pack/sparks.webp',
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
