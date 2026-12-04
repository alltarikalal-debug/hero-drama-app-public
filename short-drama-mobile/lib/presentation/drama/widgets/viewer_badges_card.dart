import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../../services/drama/drama_service.dart';
import 'viewer_achievements.dart';
import '../../../theme/world_theme.dart';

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
        final d = snap.data ?? (eps: 0, favs: 0, series: 0, mins: 0);
        final level = 1 + d.eps ~/ 5;
        final into = d.eps % 5;
        final badges = <(String, String, bool)>[
          ('🎬', 'First episode', d.eps >= 1),
          ('🍿', 'Binge watcher (10 eps)', d.eps >= 10),
          ('🔥', 'Marathoner (50 eps)', d.eps >= 50),
          ('❤️', 'Collector (5 in My List)', d.favs >= 5),
          ('🧭', 'Explorer (5 series)', d.series >= 5),
          ...watchTimeAchievements(d.mins),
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
              Row(children: [
                Text('Level $level',
                    style: TextStyle(
                        color: fg,
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w800)),
                const Spacer(),
                // A viewer with a long history makes this line long enough to
                // push past the card on a 360dp phone; it has to give way, not
                // overflow.
                Flexible(
                  child: Text(
                      '${d.eps} episodes · ${d.series} series · ${d.mins} min',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                          color: fg.withValues(alpha: 0.6), fontSize: 9.sp)),
                ),
              ]),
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
              Text('${5 - into} more episodes to reach level ${level + 1}',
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
                          child: Text(b.$3 ? b.$2 : '${b.$2} · Locked',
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
