import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:sizer/sizer.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/drama/series_model.dart';
import '../../../theme/app_theme.dart';
import 'package:drama_now/theme/typography.dart';

enum SeriesBadgeKind { newRelease, hot, vip, exclusive, dubbed }

/// Small corner badge (NEW / HOT / VIP / EXCLUSIVE / DUBBED), named in the
/// language of the page: these chips sit on every poster in the catalogue, so
/// an English label here is the first thing a zh viewer reads on every card.
/// VIP stays Latin: it is the plan name, the same word in both languages.
///
/// There is no trial badge: the owner does not want one on the artwork, and the
/// trial set is described in words on the detail page instead.
class SeriesBadge extends StatelessWidget {
  const SeriesBadge({super.key, required this.kind, this.compact = true});

  final SeriesBadgeKind kind;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context) ??
        lookupAppLocalizations(const Locale('en'));
    final (label, colors, textColor) = _style(kind, l10n);
    final fontSize = compact ? 7.sp : 8.sp;

    return Container(
      padding: EdgeInsets.symmetric(
          horizontal: compact ? 1.6.w : 2.w,
          vertical: compact ? 0.25.h : 0.35.h),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors),
        borderRadius: BorderRadius.circular(6),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          color: textColor,
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
          height: 1,
        ).copyWith(fontFamilyFallback: AppType.fallback),
      ),
    );
  }

  static (String, List<Color>, Color) _style(
      SeriesBadgeKind kind, AppLocalizations l10n) {
    switch (kind) {
      case SeriesBadgeKind.newRelease:
        return (
          l10n.seriesBadgeNew,
          const [AppTheme.emerald, Color(0xFF059669)],
          Colors.white
        );
      case SeriesBadgeKind.hot:
        return (
          l10n.seriesBadgeHot,
          const [AppTheme.redBright, Color(0xFFD32F2F)],
          Colors.white
        );
      case SeriesBadgeKind.vip:
        return (
          'VIP',
          const [AppTheme.goldPale, AppTheme.amberStrong],
          Colors.black87
        );
      case SeriesBadgeKind.exclusive:
        return (
          l10n.seriesBadgeExclusive,
          const [Color(0xFFFF6E40), Color(0xFFE64A19)],
          Colors.white
        );
      case SeriesBadgeKind.dubbed:
        return (
          l10n.seriesBadgeDubbed,
          const [Color(0xFFFF7EB3), Color(0xFFFF5E9E)],
          Colors.white
        );
    }
  }
}

/// Picks the single most important badge for a series (VIP > HOT > NEW > …).
///
/// A trial series gets no badge of its own; it falls through to whatever else it
/// is (VIP, hot, new …) and to nothing if it is none of those.
SeriesBadgeKind? primaryBadgeFor(SeriesModel s) {
  if (s.isVipOnly) return SeriesBadgeKind.vip;
  if (s.isHot) return SeriesBadgeKind.hot;
  if (s.isNew) return SeriesBadgeKind.newRelease;
  if (s.isExclusive) return SeriesBadgeKind.exclusive;
  if (s.isDubbed) return SeriesBadgeKind.dubbed;
  return null;
}
