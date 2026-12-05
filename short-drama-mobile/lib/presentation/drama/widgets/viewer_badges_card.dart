import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../l10n/app_localizations.dart';
import '../../../services/drama/drama_service.dart';
import 'viewer_achievements.dart';
import '../../../theme/world_theme.dart';

/// Localizes a canonical watch-time achievement title (the titles in
/// viewer_achievements.dart are internal canonical English values).
String _achievementTitle(AppLocalizations l10n, String title) => switch (title) {
      'Warm-up: 10 min watched' => l10n.achievementWarmUp,
      'Hooked: 1 hour watched' => l10n.achievementHooked,
      'Night owl: 5 hours watched' => l10n.achievementNightOwl,
      'Drama king: 24 hours watched' => l10n.achievementDramaKing,
      _ => title,
    };

/// Viewer level + badges, computed from the viewer's own watch history and
/// My List. Works offline and with the server (no external accounts).
class ViewerBadgesCard extends StatelessWidget {
  const ViewerBadgesCard({super.key});

  Future<({int eps, int favs, int series, int mins})> _load() async {
    // Badges are decoration computed from whatever is available: a failed
    // load deliberately degrades to the zero-progress card (the failure is
    // a typed ApiFailure now, not a silent empty inside the service).
    final hist = (await DramaService.instance.fetchWatchHistory(limit: 200))
        .valueOr(const []);
    final favs =
        (await DramaService.instance.fetchFavorites()).valueOr(const []);
    var eps = 0;
    for (final h in hist) {
      eps += h.episodeNumber;
    }
    return (
      eps: eps,
      favs: favs.length,
      series: hist.length,
      mins: watchedMinutes(hist)
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = isDark ? Colors.white : Colors.black87;
    return FutureBuilder<({int eps, int favs, int series, int mins})>(
      future: _load(),
      builder: (context, snap) {
        final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
        final d = snap.data ?? (eps: 0, favs: 0, series: 0, mins: 0);
        final level = 1 + d.eps ~/ 5;
        final into = d.eps % 5;
        final badges = <(String, String, bool)>[
          ('🎬', l10n.badgeFirstEpisode, d.eps >= 1),
          ('🍿', l10n.badgeBingeWatcher, d.eps >= 10),
          ('🔥', l10n.badgeMarathoner, d.eps >= 50),
          ('❤️', l10n.badgeCollector, d.favs >= 5),
          ('🧭', l10n.badgeExplorer, d.series >= 5),
          for (final a in watchTimeAchievements(d.mins))
            (a.$1, _achievementTitle(l10n, a.$2), a.$3),
        ];
        return Container(
          key: const Key('viewer_badges_card'),
          margin: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.h),
          padding: EdgeInsets.all(4.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1B1E26) : const Color(0xFFF4F4F7),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ViewerLevelRow(
                levelLabel: l10n.badgesLevel(level),
                statsLabel: l10n.badgesStats(d.eps, d.series, d.mins),
                foreground: fg,
              ),
              SizedBox(height: 1.h),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: into / 5,
                  minHeight: 8,
                  color: WorldTheme.accent ?? const Color(0xFFE63A6E),
                  backgroundColor: fg.withValues(alpha: 0.1),
                ),
              ),
              SizedBox(height: 0.6.h),
              Text(l10n.badgesMoreToLevel(5 - into, level + 1),
                  style: TextStyle(
                      color: fg.withValues(alpha: 0.55), fontSize: 8.5.sp)),
              SizedBox(height: 1.4.h),
              Wrap(spacing: 2.w, runSpacing: 1.h, children: [
                for (final b in badges)
                  Stack(clipBehavior: Clip.none, children: [
                    Container(
                      padding: EdgeInsets.symmetric(
                          horizontal: 2.5.w, vertical: 0.7.h),
                      decoration: BoxDecoration(
                        color: b.$3
                            ? const Color(0x33FFC247)
                            : fg.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: b.$3
                                ? const Color(0xFFFFC247)
                                : fg.withValues(alpha: 0.25),
                            width: b.$3 ? 1.5 : 1),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (b.$3)
                          Text(b.$1, style: TextStyle(fontSize: 9.sp))
                        else
                          Icon(Icons.lock_outline_rounded,
                              size: 14, color: fg.withValues(alpha: 0.55)),
                        SizedBox(width: 1.5.w),
                        // The longest badge label overran the card and clipped
                        // its own text; the pill now shrinks instead.
                        Flexible(
                          child: Text(b.$3 ? b.$2 : l10n.badgesLocked(b.$2),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 8.5.sp,
                                  fontWeight:
                                      b.$3 ? FontWeight.w700 : FontWeight.w500,
                                  color: b.$3
                                      ? fg
                                      : fg.withValues(alpha: 0.6))),
                        ),
                      ]),
                    ),
                    // Red seal stamped on every earned badge.
                    if (b.$3)
                      const Positioned(
                        right: -6,
                        top: -8,
                        child: RedSeal(),
                      ),
                  ]),
              ]),
            ],
          ),
        );
      },
    );
  }
}

/// A small red carved seal (印) tilted like a hand stamp.
class RedSeal extends StatelessWidget {
  const RedSeal({super.key, this.size = 22});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.2,
      child: Container(
        key: const Key('red_seal'),
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFC0211B),
          borderRadius: BorderRadius.circular(3),
          border: Border.all(color: const Color(0xFFFFD9D0), width: 1),
          boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 3)],
        ),
        child: Text('印',
            style: TextStyle(
                color: const Color(0xFFFFE9E5),
                fontSize: size * 0.62,
                height: 1,
                fontWeight: FontWeight.w900)),
      ),
    );
  }
}

/// The card's level line: the level label and the watch stats, on one row.
///
/// Public so the space between the two is testable at any width and with any
/// digit count, without standing up the watch-history load behind the card.
class ViewerLevelRow extends StatelessWidget {
  const ViewerLevelRow({
    super.key,
    required this.levelLabel,
    required this.statsLabel,
    required this.foreground,
  });

  final String levelLabel;
  final String statsLabel;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    // No Spacer here: a Spacer and a Flexible split the leftover width
    // EQUALLY, so the stats line was starved into ellipsizing even the short
    // "0 episodes · 0 series · 0 min" (V2 audit D8). The Flexible alone takes
    // all the room the level label leaves, and its end alignment keeps the
    // stats right-aligned exactly as before.
    return Row(children: [
      Text(levelLabel,
          style: TextStyle(
              color: foreground, fontSize: 14.sp, fontWeight: FontWeight.w800)),
      // A fixed gap and a hairline rule, not a guess at font metrics. At 800 the
      // level digit ended at x=160 and "0 episodes" began at x=172, so the line
      // read "Level 10 episodes" - a wrong number, not a spacing taste. Real
      // widgets between the two keep them apart at any width, and the gap does
      // not shrink when the level gains a digit.
      SizedBox(width: 2.5.w),
      Container(
        width: 1,
        height: 1.6.h,
        color: foreground.withValues(alpha: 0.25),
      ),
      SizedBox(width: 2.5.w),
      Flexible(
        child: Text(statsLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: TextStyle(
                color: foreground.withValues(alpha: 0.6), fontSize: 9.sp)),
      ),
    ]);
  }
}
