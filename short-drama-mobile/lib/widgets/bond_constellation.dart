import '../l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Bond diary card: the journal scroll as a parchment backdrop with the
/// character's constellation on it. The constellation art is fully lit, so
/// the dim base is the same image darkened and the lit copy is revealed from
/// the centre outward as stars are earned.
class BondConstellationCard extends StatelessWidget {
  const BondConstellationCard({
    super.key,
    required this.charId,
    required this.charName,
    required this.stars,
    required this.total,
    required this.title,
  });

  final String charId;
  final String charName;
  final int stars;
  final int total;
  final String title;

  static const _ink = Color(0xFF2B1B10);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'));
    final frac = total <= 0 ? 0.0 : (stars / total).clamp(0.0, 1.0);
    final art = 'assets/art/constellation_$charId.webp';
    return Container(
      key: const ValueKey('bond-card'),
      margin: const EdgeInsets.fromLTRB(18, 4, 18, 12),
      height: 300,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE8C65A).withValues(alpha: 0.7)),
      ),
      child: Stack(fit: StackFit.expand, children: [
        Image.asset('assets/art/journal_scroll.webp',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFFE9DCC6))),
        // Soft wash so the dark text stays readable on busy scroll edges.
        Container(color: const Color(0xFFF3E8D2).withValues(alpha: 0.35)),
        Padding(
          padding: const EdgeInsets.fromLTRB(40, 34, 40, 34),
          child: Column(children: [
            Text(l10n.bondStarMap(charName),
                style: const TextStyle(
                    color: _ink, fontSize: 15, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(l10n.bondStarsLine(stars, total, title),
                key: const ValueKey('bond-stars'),
                style: const TextStyle(color: _ink, fontSize: 12.5)),
            Expanded(
              child: Stack(alignment: Alignment.center, children: [
                Opacity(
                  opacity: 0.35,
                  child: ColorFiltered(
                    colorFilter: const ColorFilter.mode(
                        Color(0xFF5A4A3A), BlendMode.modulate),
                    child: Image.asset(art, fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const SizedBox()),
                  ),
                ),
                if (frac > 0)
                  ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (r) => SweepGradient(
                      center: Alignment.center,
                      startAngle: -1.5708,
                      endAngle: 4.7124,
                      colors: const [
                        Colors.white,
                        Colors.white,
                        Colors.transparent,
                        Colors.transparent
                      ],
                      stops: [
                        0.0,
                        frac,
                        (frac + 0.03).clamp(0.0, 1.0),
                        1.0
                      ],
                    ).createShader(r),
                    child: Image.asset(art, fit: BoxFit.contain,
                        key: const ValueKey('bond-lit'),
                        errorBuilder: (_, __, ___) => const SizedBox()),
                  ),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}
