import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';

/// Country code (ISO 3166 alpha-2) to flag emoji. Unknown or empty gives null.
String? countryFlag(String? code) {
  if (code == null) return null;
  final c = code.trim().toUpperCase();
  if (c.length != 2) return null;
  final a = c.codeUnitAt(0), b = c.codeUnitAt(1);
  if (a < 65 || a > 90 || b < 65 || b > 90) return null;
  return String.fromCharCodes([0x1F1E6 + a - 65, 0x1F1E6 + b - 65]);
}

/// Hero Drama mark for the top-left corner of a poster.
class PosterLogo extends StatelessWidget {
  const PosterLogo({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    // Bare mark: no box, halo or shadow behind it (hero_logo.png is already
    // transparent around the red play-button H).
    return IgnorePointer(
      child: SizedBox(
        key: const ValueKey('poster-logo'),
        width: size,
        height: size,
        child: Image.asset('assets/images/hero_logo.png',
            fit: BoxFit.contain,
            cacheWidth: 128,
            errorBuilder: (_, __, ___) => const SizedBox()),
      ),
    );
  }
}

/// Small nationality flag chip. Renders nothing when the country is unknown.
class CountryFlagChip extends StatelessWidget {
  const CountryFlagChip({super.key, required this.code, this.fontSize = 12});
  final String? code;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final f = countryFlag(code);
    if (f == null) return const SizedBox.shrink();
    return IgnorePointer(
      child: Container(
        key: const ValueKey('country-flag'),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(f, style: TextStyle(fontSize: fontSize, height: 1.2)),
      ),
    );
  }
}

/// "93 EP" chip so the episode count is visible while browsing. Renders
/// nothing when the series has no episode count.
class EpisodeCountChip extends StatelessWidget {
  const EpisodeCountChip({super.key, required this.count, this.fontSize = 10});
  final int count;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    return IgnorePointer(
      child: Container(
        key: const ValueKey('episode-count'),
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
        decoration: BoxDecoration(
          color: const Color(0xCC000000),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white24, width: 0.6),
        ),
        child: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).posterEpisodeCount(count),
            style: TextStyle(
                color: Colors.white,
                fontSize: fontSize,
                fontWeight: FontWeight.w800,
                height: 1.2)),
      ),
    );
  }
}
