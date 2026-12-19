import 'package:flutter/material.dart';
import '../../../models/drama/sponsor_model.dart';
import 'package:sizer/sizer.dart';

import '../../../core/app_export.dart';
import '../../../models/drama/episode_model.dart';
import 'coin_balance_header.dart';

/// Compact numbered episode chip (grid) with lock indicator.
class EpisodeGridTile extends StatelessWidget {
  const EpisodeGridTile({
    super.key,
    required this.episode,
    this.selected = false,
    this.onTap,
  });

  final EpisodeModel episode;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    final locked = episode.isLocked;
    final hasPic = (episode.thumbnailUrl ?? '').isNotEmpty;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.signal
              : (isDark ? Colors.transparent : AppTheme.cardLight),
          borderRadius: BorderRadius.circular(AppTheme.radiusPoster),
          border: Border.all(
            color: selected ? AppTheme.signal : AppTheme.hairline,
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasPic) ...[
              sponsorLogoImage(episode.thumbnailUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink()),
              Container(color: Colors.black.withValues(alpha: 0.42)),
            ],
            Center(
              child: Text(
                '${episode.episodeNumber}',
                style: TextStyle(
                  color: (selected || hasPic)
                      ? AppTheme.bone
                      : (isDark ? AppTheme.brass : textColor),
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (locked && !episode.isVipOnly && episode.coinCost > 0)
              Positioned(
                bottom: 2,
                left: 0,
                right: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CoinGlyph(size: 10),
                    const SizedBox(width: 2),
                    Text('${episode.coinCost}',
                        style: TextStyle(
                            color: (selected || hasPic)
                                ? Colors.white
                                : textColor.withValues(alpha: 0.85),
                            fontSize: 8.sp,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            if (locked)
              Positioned(
                top: 1.w,
                right: 1.w,
                child: Icon(
                  episode.isVipOnly
                      ? Icons.workspace_premium_rounded
                      : Icons.lock_rounded,
                  size: 12,
                  color: episode.isVipOnly
                      ? const Color(0xFFFFC107)
                      : textColor.withValues(alpha: 0.6),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

