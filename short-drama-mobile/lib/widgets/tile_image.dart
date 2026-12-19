import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/app_export.dart';
import 'tile_image_shimmer.dart';

enum TileImageStyle {
  /// Full-bleed poster art (series covers) — cover fit.
  cover,

  /// Square logo tile (brand/sponsor marks) — contain fit with padding.
  logo,

  /// Wide landscape tile (4:3 width:height) for horizontal carousels.
  landscape,
}

class TileImage extends StatelessWidget {
  /// Render-harness image override. Null in every normal build.
  ///
  /// This exists for one reason: the headless renderer has no network, and
  /// CachedNetworkImage's cache manager uses its own HTTP client, so neither a
  /// bundled asset nor an HttpOverrides fake can fill a tile there. Without
  /// this hook every poster and hero in a render comes out as shimmer, which
  /// makes a layout review of Home impossible.
  ///
  /// It is deliberately not a general-purpose image backdoor: it is a static
  /// that only a test sets, it is consulted only where a network image would
  /// have been fetched, and `tile_image_override_test.dart` asserts it is null
  /// in a normal build. Do not wire it to app config, remote flags or anything
  /// that ships.
  @visibleForTesting
  static ImageProvider Function(String url)? debugImageProviderOverride;

  const TileImage({
    super.key,
    required this.imageUrl,
    this.style = TileImageStyle.cover,
    this.borderRadius = 12,
    this.fallbackIcon = Icons.movie_rounded,
    this.isDark,
  });

  final String? imageUrl;
  final TileImageStyle style;
  final double borderRadius;
  final IconData fallbackIcon;
  final bool? isDark;

  @override
  Widget build(BuildContext context) {
    final dark = isDark ?? Theme.of(context).brightness == Brightness.dark;
    final surface = dark ? AppTheme.cardDarkBlue : AppTheme.cardLight;
    final iconColor = dark
        ? Colors.white.withValues(alpha: 0.45)
        : AppTheme.textSecondaryLight.withValues(alpha: 0.7);

    if (imageUrl == null || imageUrl!.isEmpty) {
      return _Fallback(
          surface: surface, icon: fallbackIcon, iconColor: iconColor);
    }

    // Bundled art: 'asset:path' (the offline demo library and the user's own
    // posters). CachedNetworkImage cannot load these, which left every cover
    // blank in the installed app.
    if (imageUrl!.startsWith('asset:')) {
      final fb = _Fallback(surface: surface, icon: fallbackIcon, iconColor: iconColor);
      final img = Image.asset(
        imageUrl!.substring(6),
        fit: style == TileImageStyle.logo ? BoxFit.contain : BoxFit.cover,
        alignment: Alignment.center,
        cacheWidth: 480,
        filterQuality: FilterQuality.low,
        errorBuilder: (_, __, ___) => fb,
      );
      return style == TileImageStyle.logo
          ? ColoredBox(color: surface, child: Padding(padding: const EdgeInsets.all(10), child: img))
          : img;
    }

    final override = debugImageProviderOverride;
    if (override != null) {
      final fb = _Fallback(
          surface: surface, icon: fallbackIcon, iconColor: iconColor);
      final img = Image(
        image: override(imageUrl!),
        fit: style == TileImageStyle.logo ? BoxFit.contain : BoxFit.cover,
        alignment: Alignment.center,
        filterQuality: FilterQuality.low,
        errorBuilder: (_, __, ___) => fb,
      );
      return style == TileImageStyle.logo
          ? ColoredBox(
              color: surface,
              child: Padding(padding: const EdgeInsets.all(10), child: img))
          : img;
    }

    if (style == TileImageStyle.logo) {
      return ColoredBox(
        color: surface,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: CachedNetworkImage(
            imageUrl: imageUrl!,
            fit: BoxFit.contain,
            alignment: Alignment.center,
            fadeInDuration: const Duration(milliseconds: 200),
            placeholder: (_, __) => const TileImageShimmer(),
            errorWidget: (_, __, ___) => _Fallback(
                surface: Colors.transparent,
                icon: fallbackIcon,
                iconColor: iconColor),
          ),
        ),
      );
    }

    return CachedNetworkImage(
      imageUrl: imageUrl!,
      fit: BoxFit.cover,
      alignment: Alignment.center,
      fadeInDuration: const Duration(milliseconds: 200),
      // Decode at list-tile size — full JPEGs make Discover feel multi-second slow.
      memCacheWidth: 480,
      filterQuality: FilterQuality.low,
      placeholder: (_, __) => const TileImageShimmer(),
      errorWidget: (_, __, ___) =>
          _Fallback(surface: surface, icon: fallbackIcon, iconColor: iconColor),
    );
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback({
    required this.surface,
    required this.icon,
    required this.iconColor,
  });

  final Color surface;
  final IconData icon;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: surface,
      child: Center(child: Icon(icon, color: iconColor, size: 28)),
    );
  }
}

