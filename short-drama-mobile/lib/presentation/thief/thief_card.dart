// Coin Thief UI: the villain figure, the Rewards card and the slim banner.
// The deadline is a permanent visible state here: stated strike time, live
// countdown and "N of M today". Nothing moves coins without a history line.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../services/time_service.dart';
import '../../l10n/app_localizations.dart';
import '../../services/thief/coin_thief.dart';
import '../../services/thief/thief_runtime.dart';
import '../../services/character/avatar_resolver.dart';

const Color _kInk = Color(0xFF07040D);
const Color _kRed = Color(0xFFD7263D);
const Color _kGold = Color(0xFFE8B04A);

Color _a(Color c, double o) => c.withAlpha((o * 255).round());

String _hhmm(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

String _clock(Duration d) {
  final s = d.inSeconds < 0 ? 0 : d.inSeconds;
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
  final mm = m.toString().padLeft(2, '0'), ss = sec.toString().padLeft(2, '0');
  return h > 0 ? '$h:$mm:$ss' : '$m:$ss';
}

String _mins(AppLocalizations l10n, Duration d) {
  final m = (d.inSeconds / 60).ceil();
  return m <= 1 ? l10n.thiefOneMin : l10n.thiefMinutes(m);
}

/// The villain. Real art when it is in the build, a shadow of a pack
/// character when it is not. Art is a file swap: drop
/// assets/characters/thief/{arriving,threatening,defeated,triumphant}.webp in
/// and nothing here changes. A missing file falls back to the silhouette.
///
/// The arrival moment (mood `arriving`, the warning phase) plays the
/// animated arriving clip instead of the still; the still remains the
/// fallback if the clip is missing from the build, and the silhouette
/// covers both missing.
class ThiefFigure extends StatelessWidget {
  const ThiefFigure({super.key, this.mood = 'threatening', this.height = 150});
  final String mood; // arriving | threatening | defeated | triumphant

  /// Layout height. The figure draws about 1.45x this, so he reads as bigger
  /// and heavier than the five (they are drawn at 1.0x).
  final double height;

  static const String shadowOf = 'viper';

  /// The animated arrival loop (F15), played for the arriving mood.
  static const String arrivingClip = 'assets/characters/thief/arriving_clip.webp';

  @override
  Widget build(BuildContext context) {
    final drawn = height * 1.45;
    return SizedBox(
      width: height * 0.9,
      height: height,
      child: OverflowBox(
        maxHeight: drawn,
        maxWidth: drawn,
        alignment: Alignment.bottomCenter,
        child: mood == 'arriving'
            ? Image.asset(
                arrivingClip,
                height: drawn,
                fit: BoxFit.contain,
                alignment: Alignment.bottomCenter,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, __, ___) => _still(drawn),
              )
            : _still(drawn),
      ),
    );
  }

  /// The mood still — also the arriving clip's fallback.
  Widget _still(double drawn) {
    return Image.asset(
      'assets/characters/thief/$mood.webp',
      height: drawn,
      fit: BoxFit.contain,
      alignment: Alignment.bottomCenter,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, __, ___) => _shadow(drawn),
    );
  }

  Widget _shadow(double h) {
    return Stack(alignment: Alignment.bottomCenter, children: [
      Container(
        width: h * 0.7,
        height: h * 0.7,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [
            _a(_kRed, 0.55),
            _a(_kRed, 0.0),
          ]),
        ),
      ),
      Transform(
        alignment: Alignment.center,
        transform: Matrix4.diagonal3Values(-1, 1, 1), // faces the player
        child: ColorFiltered(
          colorFilter: const ColorFilter.mode(_kInk, BlendMode.srcIn),
          child: Image.asset(
            AvatarResolver.portraitFor(shadowOf)!,
            height: h,
            fit: BoxFit.contain,
            alignment: Alignment.bottomCenter,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, __, ___) => SizedBox(height: h),
          ),
        ),
      ),
    ]);
  }
}

String _moodFor(ThiefPhase p) => switch (p) {
      ThiefPhase.warning => 'arriving',
      ThiefPhase.active => 'threatening',
      ThiefPhase.protectedWin => 'defeated',
      ThiefPhase.robbed => 'triumphant',
      _ => 'threatening',
    };

/// Shared ticking: repaint every second, re-read the state every 20 s.
mixin _ThiefTicker<T extends StatefulWidget> on State<T> {
  Timer? _t;
  int _n = 0;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (++_n % 20 == 0) ThiefRuntime.instance.refresh();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }
}

/// Full card for the Rewards tab. Hidden when there is nothing to say.
class ThiefCard extends StatefulWidget {
  const ThiefCard({super.key});
  @override
  State<ThiefCard> createState() => _ThiefCardState();
}

class _ThiefCardState extends State<ThiefCard> with _ThiefTicker<ThiefCard> {
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThiefState?>(
      valueListenable: ThiefRuntime.instance.state,
      builder: (context, s, _) {
        if (s == null || s.phase == ThiefPhase.none) return const SizedBox.shrink();
        final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
        final cfg = ThiefRuntime.instance.config;
        final now = TimeService.instance.now();
        late String title, line1, line2;
        Color edge = _kRed;
        switch (s.phase) {
          case ThiefPhase.warning:
            final left = (s.spawnAt ?? now).difference(now);
            title = l10n.thiefComingTitle;
            line1 = l10n.thiefArrivesIn(_mins(l10n, left));
            line2 = s.free
                ? l10n.thiefLearningVisitFree
                : l10n.thiefWatchEpisodesKeepCoins(s.needed);
          case ThiefPhase.active:
            final left = (s.strikeAt ?? now).difference(now);
            title = l10n.thiefHereTitle;
            line1 = s.progress == 0
                ? (s.needed == 1
                    ? l10n.thiefWatchOneProtect
                    : l10n.thiefWatchManyProtect(s.needed))
                : l10n.thiefProgressToday(s.progress, s.needed, s.needed - s.progress);
            line2 = l10n.thiefStrikesAt(_hhmm(s.strikeAt ?? now), _clock(left));
          case ThiefPhase.protectedWin:
            edge = _kGold;
            title = l10n.thiefProtectedTitle;
            line1 = l10n.thiefBeatThief(s.amount);
            line2 = l10n.thiefBackTomorrow;
          case ThiefPhase.robbed:
            title = l10n.thiefGotAwayTitle;
            line1 = l10n.thiefTookCoins(s.amount);
            line2 = s.refundAmount > 0
                ? l10n.thiefWinTomorrowRefund(s.refundDay, s.refundAmount)
                : l10n.thiefBackTomorrow;
          default:
            title = l10n.thiefFoundNothingTitle;
            line1 = s.free ? l10n.thiefLearningVisitFreePast : l10n.thiefNothingToTake;
            line2 = l10n.thiefBackTomorrow;
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(
                colors: [Color(0xFF1A0B1F), Color(0xFF2B0E1E)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(color: _a(edge, 0.7), width: 1.2),
            ),
            padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
            child: LayoutBuilder(builder: (context, box) {
              // At 320 the figure and its gap left the text column 147px and
              // every line broke mid-phrase. Below 300px of card width the
              // figure goes above the text instead of beside it: the type size
              // and the win/miss rule stay exactly as they are, and the card
              // reflows rather than reading as a column of fragments.
              final narrow = box.maxWidth < 300;
              final column = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title.toUpperCase(),
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          letterSpacing: 0.8)),
                  const SizedBox(height: 6),
                  Text(line1, style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.25)),
                  const SizedBox(height: 4),
                  Text(line2,
                      style: TextStyle(
                          color: s.phase == ThiefPhase.active ? _kGold : Colors.white70,
                          fontSize: 12.5,
                          fontWeight: s.phase == ThiefPhase.active ? FontWeight.w700 : FontWeight.w400)),
                  if (s.phase == ThiefPhase.active) ...[
                    const SizedBox(height: 8),
                    _Segments(done: s.progress, total: s.needed),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    s.phase == ThiefPhase.active || s.phase == ThiefPhase.warning
                        ? (cfg.stealCap > 0
                            ? l10n.thiefWinMissCapped(cfg.reward, cfg.stealPercent, cfg.stealCap)
                            : l10n.thiefWinMiss(cfg.reward, cfg.stealPercent))
                        : '',
                    style: const TextStyle(color: Colors.white54, fontSize: 11),
                  ),
                  if (ThiefRuntime.instance.history().isNotEmpty)
                    GestureDetector(
                      onTap: () => showThiefHistory(context),
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(l10n.thiefCoinLog,
                            style: const TextStyle(
                                color: _kGold, fontSize: 12, fontWeight: FontWeight.w700)),
                      ),
                    ),
                ]);
              if (!narrow) {
                return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  ThiefFigure(mood: _moodFor(s.phase), height: 118),
                  const SizedBox(width: 6),
                  Expanded(child: column),
                ]);
              }
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ThiefFigure(mood: _moodFor(s.phase), height: 92),
                const SizedBox(height: 8),
                column,
              ]);
            }),
          ),
        );
      },
    );
  }
}

class _Segments extends StatelessWidget {
  const _Segments({required this.done, required this.total});
  final int done, total;
  @override
  Widget build(BuildContext context) {
    return Row(children: [
      for (var i = 0; i < math.max(total, 1); i++)
        Expanded(
          child: Container(
            height: 8,
            margin: EdgeInsets.only(right: i == total - 1 ? 0 : 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              color: i < done ? _kGold : Colors.white24,
            ),
          ),
        ),
    ]);
  }
}

/// Every credit and debit the thief ever made, newest first.
void showThiefHistory(BuildContext context) {
  final items = ThiefRuntime.instance.history();
  showModalBottomSheet<void>(
      isScrollControlled: true,
    context: context,
    backgroundColor: const Color(0xFF14091A),
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).thiefLogTitle,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 10),
          if (items.isEmpty)
            Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).thiefNothingYet, style: const TextStyle(color: Colors.white70)),
          for (final e in items.take(10))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(_logLine(e, AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))),
                  style: TextStyle(
                      color: e.outcome == 'robbed' ? const Color(0xFFFF8A8A) : Colors.white,
                      fontSize: 13,
                      height: 1.3)),
            ),
        ])),
      ),
    ),
  );
}

/// One history line in the viewer's language. The date is the ledger's day
/// string ("2026-12-05"), formatted for the locale when it parses and shown as
/// stored when it does not, so a bad record is visible rather than invented.
String _logLine(ThiefLogEntry e, AppLocalizations l10n) {
  final parsed = DateTime.tryParse(e.day);
  final day = parsed == null
      ? e.day
      : DateFormat.MMMd(l10n.localeName).format(parsed);
  final body = switch (e.outcome) {
    'won' => e.refund > 0
        ? l10n.thiefLogWonRefund(e.coins, e.refund, e.balanceAfter)
        : l10n.thiefLogWon(e.coins, e.balanceAfter),
    'robbed' => l10n.thiefLogRobbed(e.coins, e.balanceAfter),
    _ => l10n.thiefLogSpared(e.balanceAfter),
  };
  return '$day  $body';
}

/// One slim line above the tab body while a thief is coming or here, so the
/// deadline is visible on every tab. Hidden otherwise.
class ThiefBanner extends StatefulWidget {
  const ThiefBanner({super.key, required this.onTap});
  final VoidCallback onTap;
  @override
  State<ThiefBanner> createState() => _ThiefBannerState();
}

class _ThiefBannerState extends State<ThiefBanner> with _ThiefTicker<ThiefBanner> {
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThiefState?>(
      valueListenable: ThiefRuntime.instance.state,
      builder: (context, s, _) {
        if (s == null || (s.phase != ThiefPhase.warning && s.phase != ThiefPhase.active)) {
          return const SizedBox.shrink();
        }
        final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
        final now = TimeService.instance.now();
        // The countdown is the reason the banner exists, so it is not the tail
        // of a sentence that can be ellipsized away: it is drawn in its own
        // slot on the right and the prose truncates instead if it has to.
        // The warning banner used to carry its minutes inside one sentence, so
        // at 320 the ellipsis ate the time and the banner lost the only thing it
        // exists to say. The lead is now a fixed phrase and the time has the same
        // right-hand slot the active phase gives its clock.
        final text = s.phase == ThiefPhase.warning
            ? l10n.thiefBannerLeadWarning
            : l10n.thiefBannerActiveLead(s.progress, s.needed);
        // The time is never inside the sentence: at 320 the ellipsis cut a
        // timestamp in half ("将在 20:0…"), which is the one thing the banner
        // must not do. The sentence is the flexible child and the time is
        // pinned in its own slot, with a clock so a bare time still reads.
        final countdown = s.phase == ThiefPhase.warning
            ? _mins(l10n, (s.spawnAt ?? now).difference(now))
            : _hhmm(s.strikeAt ?? now);
        return GestureDetector(
          onTap: widget.onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            color: s.phase == ThiefPhase.active ? const Color(0xFF8E1630) : const Color(0xFF2B0E1E),
            child: Row(children: [
              const Icon(Icons.warning_amber_rounded, color: _kGold, size: 16),
              const SizedBox(width: 8),
              Expanded(
                child: Text(text,
                    key: const ValueKey('thief-banner-message'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 8),
              if (s.phase != ThiefPhase.warning)
                const Icon(Icons.schedule, color: _kGold, size: 13),
              if (s.phase != ThiefPhase.warning) const SizedBox(width: 3),
              Text(countdown,
                  key: const ValueKey('thief-banner-countdown'),
                  maxLines: 1,
                  softWrap: false,
                  style: const TextStyle(
                      color: _kGold, fontSize: 12, fontWeight: FontWeight.w800)),
            ]),
          ),
        );
      },
    );
  }
}
