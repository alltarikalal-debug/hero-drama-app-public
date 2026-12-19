import 'package:flutter/material.dart';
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

    // CHIC PASS - a poster badge is a quiet hairline tag, not a neon sticker:
    // panel fill, bone letterspaced label, and the kind's own colour kept as a
    // single dot so NEW/HOT/VIP still read apart at a glance.
    return Container(
      padding: EdgeInsets.fromLTRB(
          compact ? 1.4.w : 1.8.w,
          compact ? 0.28.h : 0.4.h,
          compact ? 1.8.w : 2.2.w,
          compact ? 0.28.h : 0.4.h),
      decoration: BoxDecoration(
        color: AppTheme.panel.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppTheme.hairlineOn(context), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 4,
            height: 4,
            decoration: BoxDecoration(
              color: colors.first,
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: compact ? 1.2.w : 1.6.w),
          Text(
            label,
            style: AppType.body(
              color: textColor,
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.1,
              height: 1,
            ),
          ),
        ],
      ),
    );
  }

  /// The height this badge paints at, for a caller that has to reserve room
  /// for it before it is laid out. The hero card's column is measured before
  /// the card is mounted, so it needs the badge's own rule rather than a guess
  /// at its padding: this is the label's line box (measured, because the face
  /// decides it) plus its padding a side plus the 1 px edge.
  static double heightFor(BuildContext context, {required bool compact}) {
    final scaler = MediaQuery.textScalerOf(context);
    final style = AppType.body(
      fontSize: compact ? 7.sp : 8.sp,
      fontWeight: FontWeight.w600,
      letterSpacing: 1.1,
      height: 1,
    );
    final painter = TextPainter(
      text: TextSpan(text: 'NEW', style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final label = painter.height;
    painter.dispose();
    return label + (compact ? 0.56.h : 0.8.h) + 2;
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
