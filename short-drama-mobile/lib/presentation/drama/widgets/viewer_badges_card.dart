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
class ViewerBadgesCard extends StatefulWidget {
  const ViewerBadgesCard({super.key, this.loader});

  /// Where the stats come from. Production passes nothing and the card reads
  /// the viewer's own history; a test passes a loader so the resolved, the
  /// unresolved and the failed case can each be drawn deliberately.
  final Future<({int eps, int favs, int series, int mins})> Function()? loader;

  @override
  State<ViewerBadgesCard> createState() => _ViewerBadgesCardState();
}

class _ViewerBadgesCardState extends State<ViewerBadgesCard> {
  /// One load per mount, not one per rebuild. A future built inside build()
  /// restarts the history and favourites fetch every time the parent
  /// rebuilds, which on a profile tab is every scroll tick.
  late final Future<({int eps, int favs, int series, int mins})> _future;

  /// The last stats that resolved. A later failure keeps these rather than
  /// falling back to zeros: telling a viewer with 40 episodes behind them
  /// that they have watched nothing is worse than showing nothing new.
  ({int eps, int favs, int series, int mins})? _last;

  @override
  void initState() {
    super.initState();
    _future = (widget.loader ?? _load)();
    // Block bodies, so then() infers void and the error handler does not
    // have to return a value of the future's type.
    _future.then((v) {
      _last = v;
    }, onError: (Object _) {
      // Keep the last resolved stats; the builder decides what to draw.
    });
  }

  Future<({int eps, int favs, int series, int mins})> _load() async {
    // Badges are decoration computed from whatever is available. A failed
    // load does not become the zero-progress card: the caller keeps the last
    // resolved stats, or a quiet placeholder when there are none yet.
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
      future: _future,
      builder: (context, snap) {
        final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
        // Unresolved is not empty. The zero state is a statement about the
        // account, so it may only be drawn when the load succeeded and the
        // account really has no progress.
        final resolved = snap.connectionState == ConnectionState.done;
        final d = resolved ? (snap.data ?? _last) : _last;
        if (d == null) {
          // Unresolved draws nothing at all. A reserved empty card was a
          // 185px blank panel at 412 with no label, which reads as a broken
          // section; the owner's ruling is to collapse it, not to label it.
          return const SizedBox.shrink();
        }
        final level = 1 + d.eps ~/ 5;
        final into = d.eps % 5;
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
              ViewerBadgeArea(
                  eps: d.eps,
                  favs: d.favs,
                  series: d.series,
                  mins: d.mins,
                  foreground: fg),
            ],
          ),
        );
      },
    );
  }

}

/// The badge area: what was earned, what comes next, and one quiet line for the
/// rest. Takes its numbers instead of loading them, so it can be drawn for any
/// account - a fresh one, or one with a few achievements - without the watch
/// history load behind it.
class ViewerBadgeArea extends StatefulWidget {
  const ViewerBadgeArea({
    super.key,
    required this.eps,
    required this.favs,
    required this.series,
    required this.mins,
    required this.foreground,
  });

  final int eps;
  final int favs;
  final int series;
  final int mins;
  final Color foreground;

  @override
  State<ViewerBadgeArea> createState() => _ViewerBadgeAreaState();
}

class _ViewerBadgeAreaState extends State<ViewerBadgeArea> {
  /// False until the quiet "+n" line is tapped: the card shows what was earned
  /// and what comes next, and keeps the rest one tap away.
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final fg = widget.foreground;
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final d = (eps: widget.eps, favs: widget.favs, series: widget.series, mins: widget.mins);
        // Each badge carries how far along it is, so the card can lead with the
        // nearest one instead of listing everything in a fixed order.
        final badges = <({String emoji, String title, bool earned, double progress})>[
          (
            emoji: '🎬',
            title: l10n.badgeFirstEpisode,
            earned: d.eps >= 1,
            progress: (d.eps / 1).clamp(0.0, 1.0)
          ),
          (
            emoji: '🍿',
            title: l10n.badgeBingeWatcher,
            earned: d.eps >= 10,
            progress: (d.eps / 10).clamp(0.0, 1.0)
          ),
          (
            emoji: '🔥',
            title: l10n.badgeMarathoner,
            earned: d.eps >= 50,
            progress: (d.eps / 50).clamp(0.0, 1.0)
          ),
          (
            emoji: '❤️',
            title: l10n.badgeCollector,
            earned: d.favs >= 5,
            progress: (d.favs / 5).clamp(0.0, 1.0)
          ),
          (
            emoji: '🧭',
            title: l10n.badgeExplorer,
            earned: d.series >= 5,
            progress: (d.series / 5).clamp(0.0, 1.0)
          ),
          for (final a in kWatchTimeAchievements)
            (
              emoji: a.$1,
              title: _achievementTitle(l10n, a.$2),
              earned: d.mins >= a.$3,
              progress: (d.mins / a.$3).clamp(0.0, 1.0)
            ),
        ];
        final earned = badges.where((b) => b.earned).toList();
        final locked = badges.where((b) => !b.earned).toList()
          ..sort((a, b) => b.progress.compareTo(a.progress));
        // Nothing earned yet: lead with the two nearest, which is what a new
        // viewer can actually reach, and leave the rest behind the quiet line.
        // With progress: what was earned, then the one that comes next.
        // At most four pills, whatever the state: four is what a 320 card can
        // hold above its level bar without reading as a wall. Fresh account:
        // the two nearest. With progress: the earned ones, then the next to
        // earn if there is room. The expander carries the true count of the
        // rest.
        final shown = <({String emoji, String title, bool earned, double progress})>[];
        if (earned.isEmpty) {
          shown.addAll(locked.take(2));
        } else {
          shown.addAll(earned.take(4));
          if (shown.length < 4 && locked.isNotEmpty) shown.add(locked.first);
        }
        final rest = badges.where((b) => !shown.contains(b)).toList();
        final visible = _all ? [...shown, ...rest] : shown;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 2.w, runSpacing: 1.6.h, children: [
                for (final b in visible)
                  _badgePill(b, fg, l10n,
                      earned: b.earned,
                      next: !b.earned && shown.contains(b)),
              ]),
              if (rest.isNotEmpty) ...[
                SizedBox(height: 0.6.h),
                // One quiet line for everything not shown, and it opens on tap.
                // A count and a chevron, no words: the app is bilingual and this
                // needs no new copy in ten locales to say "+7".
                InkWell(
                  key: const Key('badges_expand'),
                  onTap: () => setState(() => _all = !_all),
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 0.5.h),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('+${rest.length}',
                          style: TextStyle(
                              color: fg.withValues(alpha: 0.45),
                              fontSize: 8.5.sp,
                              fontWeight: FontWeight.w600)),
                      Icon(
                          _all
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          size: 15,
                          color: fg.withValues(alpha: 0.45)),
                    ]),
                  ),
                ),
              ],
    ]);
  }

  /// One badge. Three states, all in the card's existing language: earned (gold
  /// fill, gold ring, the red seal), next (hollow gold ring, the emoji at full
  /// size, no seal - an invitation), and locked (quiet fill, a lock, the label
  /// marked as locked).
  Widget _badgePill(
    ({String emoji, String title, bool earned, double progress}) b,
    Color fg,
    AppLocalizations l10n, {
    required bool earned,
    required bool next,
  }) {
    final gold = const Color(0xFFFFC247);
    return Container(
        padding: EdgeInsets.only(
            left: 2.5.w, right: 2.w, top: 0.7.h, bottom: 0.7.h),
        decoration: BoxDecoration(
          color: earned
              ? const Color(0x33FFC247)
              : next
                  ? gold.withValues(alpha: 0.06)
                  : fg.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: earned
                  ? gold
                  : next
                      ? gold.withValues(alpha: 0.55)
                      : fg.withValues(alpha: 0.25),
              width: earned ? 1.5 : 1),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (earned || next)
            Text(b.emoji, style: TextStyle(fontSize: 9.sp))
          else
            Icon(Icons.lock_outline_rounded,
                size: 14, color: fg.withValues(alpha: 0.55)),
          SizedBox(width: 1.5.w),
          Flexible(
            child: Text(earned || next ? b.title : l10n.badgesLocked(b.title),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 8.5.sp,
                    fontWeight:
                        earned ? FontWeight.w700 : (next ? FontWeight.w600 : FontWeight.w500),
                    color: earned
                        ? fg
                        : next
                            ? fg.withValues(alpha: 0.85)
                            : fg.withValues(alpha: 0.6))),
          ),
          // The seal sits inside the pill at its trailing end, upright and
          // small. It used to be stamped over the corner from outside, so at
          // 320 it hung into the next pill and into the row above.
          if (earned) ...[
            SizedBox(width: 1.5.w),
            const RedSeal(size: 13, tilt: false),
          ],
        ]),
      );
  }
}

/// A small red carved seal (印) tilted like a hand stamp.
class RedSeal extends StatelessWidget {
  const RedSeal({super.key, this.size = 22, this.tilt = true});
  final double size;

  /// The hand-stamp tilt. Off inside a pill, where an upright seal reads as
  /// part of the badge instead of a sticker over it.
  final bool tilt;

  @override
  Widget build(BuildContext context) {
    final seal = Container(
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
      );
    return tilt ? Transform.rotate(angle: -0.2, child: seal) : seal;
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
    final wideScale = MediaQuery.textScalerOf(context).scale(1) > 1.5;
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
        // Below 1.5x the row keeps its single line and ellipsises, so the card
        // does not change shape for the users who never touch text size. Above
        // it the stat line drops maxLines entirely rather than raising it: two
        // is a guess and "as many as it needs" is not. An ellipsis on a stat
        // line is data the user cannot get at, which is worse than a taller
        // card in a view that already scrolls.
        child: Text(statsLabel,
            maxLines: wideScale ? null : 1,
            overflow: wideScale ? null : TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: TextStyle(
                color: foreground.withValues(alpha: 0.6), fontSize: 9.sp)),
      ),
    ]);
  }
}
