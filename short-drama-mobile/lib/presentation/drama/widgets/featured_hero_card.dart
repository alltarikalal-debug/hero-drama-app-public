import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../l10n/app_localizations.dart';
import '../../../models/drama/series_model.dart';
import '../../../widgets/tile_image.dart';
import 'series_badge.dart';

/// Fraction of the card height from which the scrim is at least 0.6 black.
const double kHeroScrimSolidFrom = 0.3;

/// Lowest scrim opacity below [kHeroScrimSolidFrom].
const double kHeroScrimFloor = 0.6;

/// Full-bleed spotlight banner for the Discover featured pager.
class FeaturedHeroCard extends StatelessWidget {
  const FeaturedHeroCard({
    super.key,
    required this.series,
    this.onTap,
    this.height,
  });

  final SeriesModel series;
  final VoidCallback? onTap;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final badge = primaryBadgeFor(series);
    final h = height ?? 26.h;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          height: h,
          child: Stack(
            fit: StackFit.expand,
            children: [
              TileImage(
                imageUrl: series.bannerUrl,
                style: TileImageStyle.cover,
                borderRadius: 18,
                fallbackIcon: Icons.movie_rounded,
              ),
              // Scrim for text legibility. It does not depend on the art: from
              // [kHeroScrimSolidFrom] down it is at least [kHeroScrimFloor]
              // black, and white text on art that is itself pure white still
              // clears 4.5:1 at that floor (0.6 black over white is #666,
              // 5.7:1). The old ramp reached 0.6 only near the bottom edge, so
              // a title sitting higher on the card had bright art behind it.
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x00000000),
                      Color(0x99000000),
                      Color(0xE0000000),
                    ],
                    stops: [0.0, kHeroScrimSolidFrom, 1.0],
                  ),
                ),
              ),
              Positioned(
                left: 4.w,
                right: 4.w,
                bottom: 2.h,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (badge != null) ...[
                      SeriesBadge(kind: badge, compact: false),
                      SizedBox(height: 1.h),
                    ],
                    Text(
                      series.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w800,
                        height: 1.1,
                        shadows: const [
                          Shadow(color: Colors.black87, blurRadius: 6)
                        ],
                      ),
                    ),
                    if (series.tagline != null) ...[
                      SizedBox(height: 0.6.h),
                      Text(
                        series.tagline!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 10.sp,
                          shadows: const [
                            Shadow(color: Colors.black87, blurRadius: 6)
                          ],
                        ),
                      ),
                    ],
                    SizedBox(height: 1.4.h),
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 5.w, vertical: 1.h),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.play_arrow_rounded,
                                  color: Colors.black, size: 20),
                              SizedBox(width: 1.w),
                              Text(
                                (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).featuredWatchNow,
                                style: TextStyle(
                                  color: Colors.black,
                                  fontSize: 10.5.sp,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (series.viewCount > 0) SizedBox(width: 3.w),
                        if (series.viewCount > 0)
                          Text(
                            (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).seriesViewsCount(series.viewCountLabel),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 9.5.sp,
                              fontWeight: FontWeight.w600,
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
      ),
    );
  }
}
