import 'package:flutter/material.dart';

import 'poster_marks.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:sizer/sizer.dart';

import '../../../core/app_export.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/drama/series_model.dart';
import '../../../widgets/tile_image.dart';
import 'series_badge.dart';
import 'series_meta_label.dart';
import 'package:drama_now/theme/typography.dart';

/// A Top-10 ranking row: big rank number + poster + title/meta + views.
class RankingListTile extends StatelessWidget {
  const RankingListTile({
    super.key,
    required this.rank,
    required this.series,
    this.onTap,
  });

  final int rank;
  final SeriesModel series;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    final badge = primaryBadgeFor(series);

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 0.8.h),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ConstrainedBox(
              // A floor, not a width (D51). In a fixed 35.2 dp box at 26.sp the
              // digit spilled 1.1 dp each side into the poster at rank 8, and
              // rank 128 wrapped: "12" painted across the poster with "8"
              // under it, 110 dp tall against 55. The column takes the width
              // the number needs, and the number never wraps.
              constraints: BoxConstraints(minWidth: 11.w),
              child: Text(
                '$rank',
                textAlign: TextAlign.center,
                maxLines: 1,
                softWrap: false,
                style: GoogleFonts.inter(
                  fontSize: 26.sp,
                  fontWeight: FontWeight.w900,
                  height: 1,
                  color: rank <= 3
                      ? AppTheme.accentBlue
                      : textColor.withValues(alpha: 0.35),
                ).copyWith(fontFamilyFallback: AppType.fallback),
              ),
            ),
            SizedBox(width: 2.w),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 15.w,
                height: 15.w * 4 / 3,
                child: Stack(fit: StackFit.expand, children: [
                  TileImage(
                    imageUrl: series.posterUrl,
                    fallbackIcon: Icons.movie_rounded,
                    isDark: isDark,
                  ),
                  const Positioned(
                      left: 2, top: 2, child: PosterLogo(size: 18)),
                  Positioned(
                      right: 2,
                      bottom: 2,
                      child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            CountryFlagChip(code: series.country, fontSize: 10),
                            EpisodeCountChip(
                                count: series.totalEpisodes, fontSize: 8),
                          ])),
                ]),
              ),
            ),
            SizedBox(width: 3.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      if (badge != null) ...[
                        SeriesBadge(kind: badge),
                        SizedBox(width: 1.5.w),
                      ],
                      Expanded(
                        child: Text(
                          series.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: textColor,
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 0.4.h),
                  Text(
                    series.metaLine.isNotEmpty
                        ? series.metaLine
                        : seriesEpisodesLabel(
                            AppLocalizations.of(context) ??
                                lookupAppLocalizations(const Locale('en')),
                            series),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: textColor.withValues(alpha: 0.55),
                      fontSize: 9.sp,
                    ),
                  ),
                  if (series.viewCount > 0) SizedBox(height: 0.4.h),
                  if (series.viewCount > 0)
                    Row(
                      children: [
                        Icon(Icons.play_arrow_rounded,
                            size: 14, color: textColor.withValues(alpha: 0.55)),
                        SizedBox(width: 0.5.w),
                        Text(
                          (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).seriesViewsCount(series.viewCountLabel),
                          style: TextStyle(
                            color: textColor.withValues(alpha: 0.55),
                            fontSize: 8.5.sp,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
