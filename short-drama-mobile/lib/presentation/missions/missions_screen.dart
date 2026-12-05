import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sizer/sizer.dart';

import '../../core/app_export.dart';
import '../../services/character/character_service.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/typography.dart';
import '../../services/haptics_service.dart';
import '../../services/missions/mission_board.dart';
import '../../services/missions/mission_catalog.dart';
import '../../services/missions/mission_service.dart';
import '../../providers/app/user_provider.dart';
import '../../widgets/top_toast.dart';
import '../drama/widgets/coin_balance_header.dart';

/// Localized mission title for [def]; falls back to the catalog's English
/// title for any id without a key.
String missionTitle(AppLocalizations l10n, MissionDef def) {
  switch (def.id) {
    case 'd_peak':
      return l10n.mission_d_peak_title;
    case 'd_min20':
      return l10n.mission_d_min20_title;
    case 'd_series3':
      return l10n.mission_d_series3_title;
    case 'd_worlds2':
      return l10n.mission_d_worlds2_title;
    case 'd_ep3':
      return l10n.mission_d_ep3_title;
    case 'w_min180':
      return l10n.mission_w_min180_title;
    case 'w_ep15':
      return l10n.mission_w_ep15_title;
    case 'w_days5':
      return l10n.mission_w_days5_title;
    case 'w_series2':
      return l10n.mission_w_series2_title;
    case 'l_min600':
      return l10n.mission_l_min600_title;
    case 'l_ep100':
      return l10n.mission_l_ep100_title;
    case 'l_series10':
      return l10n.mission_l_series10_title;
    default:
      return def.title;
  }
}

/// Localized mission description for [def]; falls back to the catalog's
/// English description for any id without a key.
String missionDescription(AppLocalizations l10n, MissionDef def) {
  switch (def.id) {
    case 'd_peak':
      return l10n.mission_d_peak_desc;
    case 'd_min20':
      return l10n.mission_d_min20_desc;
    case 'd_series3':
      return l10n.mission_d_series3_desc;
    case 'd_worlds2':
      return l10n.mission_d_worlds2_desc;
    case 'd_ep3':
      return l10n.mission_d_ep3_desc;
    case 'w_min180':
      return l10n.mission_w_min180_desc;
    case 'w_ep15':
      return l10n.mission_w_ep15_desc;
    case 'w_days5':
      return l10n.mission_w_days5_desc;
    case 'w_series2':
      return l10n.mission_w_series2_desc;
    case 'l_min600':
      return l10n.mission_l_min600_desc;
    case 'l_ep100':
      return l10n.mission_l_ep100_desc;
    case 'l_series10':
      return l10n.mission_l_series10_desc;
    default:
      return def.description;
  }
}

/// The next-up headline: what unlocks the next claim, in the player's own
/// language. Every word of it is localized - the count, the unit, the scope
/// and the coin figure - because the sentence used to be assembled in English
/// inside the widget, which left a Chinese Missions screen reading "Next: 1
/// episode in the peak hour today" (audit 2). A unit carries its own count, so
/// English pluralizes it and Chinese does not have to.
String missionNextUpLine(AppLocalizations l10n, MissionStatus status) {
  final left = status.def.target - status.progress;
  final n = left < 1 ? 1 : left;
  final when = switch (status.def.scope) {
    MissionScope.daily => l10n.missionsWhenToday,
    MissionScope.weekly => l10n.missionsWhenThisWeek,
    MissionScope.lifetime => l10n.missionsWhenInTotal,
  };
  final unit = switch (status.def.metric) {
    MissionMetric.episodes => l10n.missionsUnitEpisodes(n),
    MissionMetric.minutes => l10n.missionsUnitMinutes(n),
    MissionMetric.distinctSeries => l10n.missionsUnitSeries(n),
    MissionMetric.distinctWorlds => l10n.missionsUnitWorlds(n),
    MissionMetric.peakEpisodes => l10n.missionsUnitPeakHour(n),
    MissionMetric.activeDays => l10n.missionsUnitDays(n),
    MissionMetric.seriesFinished => l10n.missionsUnitSeriesFinished(n),
  };
  return l10n.missionsNextLine(unit, when, status.def.coins);
}

/// The one missions screen, shared by every world and by Classic.
///
/// Same list, same rules, same rewards everywhere; only the accent changes.
/// In a world it wears that world's colour, in Classic it wears the app blue,
/// which is also what a screen pumped without the character service gets.
class MissionsScreen extends StatefulWidget {
  const MissionsScreen({super.key});

  @override
  State<MissionsScreen> createState() => _MissionsScreenState();
}

class _MissionsScreenState extends State<MissionsScreen> {
  late Future<MissionBoard> _board;
  final Set<String> _busy = <String>{};

  @override
  void initState() {
    super.initState();
    _board = MissionService.instance.board();
  }

  void _reload() {
    setState(() => _board = MissionService.instance.board());
  }

  Future<void> _claim(MissionStatus status) async {
    if (!_busy.add(status.claimKey)) return;
    try {
      final result = await MissionService.instance.claim(status);
      if (!mounted) return;
      if (result.paid) {
        HapticsService.instance.success();
        if (result.balance != null) {
          context.read<UserProvider>().applyCoinBalance(result.balance!);
        }
        showTopToastSuccess(context, (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).chestCoins(result.coins));
      } else if (result.message != null) {
        showTopToastInfo(context, result.message!);
      }
      _reload();
    } finally {
      _busy.remove(status.claimKey);
    }
  }

  Color _accent(BuildContext context) {
    try {
      final character =
          Provider.of<CharacterService>(context, listen: true).current;
      if (character != null) return character.accent;
    } catch (_) {
      // No character service (test, preview): Classic styling.
    }
    return AppTheme.accentBlue;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final accent = _accent(context);
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;

    return Scaffold(
      backgroundColor:
          isDark ? AppTheme.backgroundDark : AppTheme.backgroundLight,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: textColor,
        title: Text(
          l10n.missionsTitle,
          style: TextStyle(
            color: textColor,
            fontSize: 14.sp,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: FutureBuilder<MissionBoard>(
        future: _board,
        builder: (context, snapshot) {
          final board = snapshot.data;
          if (board == null) {
            return Center(
              child: snapshot.hasError
                  ? TextButton(
                      onPressed: _reload,
                      child: Text(
                        l10n.missionsLoadFailed,
                        style: TextStyle(color: textColor, fontSize: 10.sp),
                      ),
                    )
                  : CircularProgressIndicator(color: accent),
            );
          }
          return ListView(
            padding: EdgeInsets.fromLTRB(4.w, 0, 4.w, 4.h),
            children: [
              _Header(board: board, accent: accent),
              SizedBox(height: 2.h),
              _SectionTitle(
                title: l10n.sectionToday,
                note: l10n.missionsResetsIn(board.dailyResetLabel),
                accent: accent,
              ),
              for (final status in board.daily)
                _MissionTile(
                  status: status,
                  accent: accent,
                  busy: _busy.contains(status.claimKey),
                  progressText: _progressText(status),
                  onClaim: () => _claim(status),
                ),
              SizedBox(height: 1.6.h),
              _SectionTitle(
                title: l10n.sectionThisWeek,
                note: l10n.missionsResetsIn(board.weeklyResetLabel),
                accent: accent,
              ),
              for (final status in board.weekly)
                _MissionTile(
                  status: status,
                  accent: accent,
                  busy: _busy.contains(status.claimKey),
                  progressText: _progressText(status),
                  onClaim: () => _claim(status),
                ),
              SizedBox(height: 1.6.h),
              _SectionTitle(
                title: l10n.missionsLongGame,
                note: l10n.missionsNeverResets,
                accent: accent,
              ),
              for (final status in board.lifetime)
                _MissionTile(
                  status: status,
                  accent: accent,
                  busy: _busy.contains(status.claimKey),
                  progressText: _progressText(status),
                  onClaim: () => _claim(status),
                ),
              SizedBox(height: 2.h),
              Text(
                l10n.missionsCountingNote,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: textColor.withValues(alpha: 0.45),
                  fontSize: 8.5.sp,
                  height: 1.4,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _progressText(MissionStatus status) {
    switch (status.def.metric) {
      case MissionMetric.minutes:
        return (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')))
            .missionsProgressMin(status.shownProgress, status.def.target);
      case MissionMetric.activeDays:
        return (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')))
            .missionsProgressDays(status.shownProgress, status.def.target);
      default:
        return status.progressLabel;
    }
  }
}

/// Coins already earned today, coins waiting, and both reset times.
class _Header extends StatelessWidget {
  const _Header({required this.board, required this.accent});

  final MissionBoard board;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    final subColor = textColor.withValues(alpha: 0.55);
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));

    return Container(
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          colors: <Color>[
            accent.withValues(alpha: isDark ? 0.28 : 0.16),
            accent.withValues(alpha: isDark ? 0.08 : 0.04),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const CoinGlyph(size: 30),
          SizedBox(width: 3.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _headline(l10n, board),
                  style: TextStyle(
                    color: textColor,
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 0.4.h),
                // Two clauses, not one sentence: the countdown is a duration,
                // and Chinese breaks between any two characters, so inside a
                // sentence it split as "11小" / "时41分". Its own line keeps it
                // whole at every width.
                Text(
                  board.claimableCoins > 0
                      ? l10n.missionsCoinsReady(board.claimableCoins)
                      : l10n.missionsCoinsEarnedLine(board.coinsEarnedToday),
                  style: TextStyle(color: subColor, fontSize: 9.sp),
                ),
                Text(
                  l10n.missionsResetsIn(board.dailyResetLabel),
                  style: TextStyle(
                      color: subColor.withValues(alpha: 0.75),
                      fontSize: 9.sp),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// What unlocks the next claim, in the player's words: the next episode, not
  /// the balance.
  String _headline(AppLocalizations l10n, MissionBoard board) {
    final next = board.nextUp;
    if (next != null) return missionNextUpLine(l10n, next);
    if (board.claimableCoins > 0) {
      return l10n.missionsCoinsReady(board.claimableCoins);
    }
    return l10n.missionsAllDoneToday;
  }

}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    required this.note,
    required this.accent,
  });

  final String title;
  final String note;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    return Padding(
      padding: EdgeInsets.only(bottom: 1.h, top: 0.4.h),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 14,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          SizedBox(width: 2.w),
          Text(
            title,
            style: TextStyle(
              color: textColor,
              fontSize: 11.5.sp,
              fontWeight: FontWeight.w800,
            ),
          ),
          const Spacer(),
          Text(
            note,
            style: TextStyle(
              color: textColor.withValues(alpha: 0.45),
              fontSize: 8.5.sp,
            ),
          ),
        ],
      ),
    );
  }
}

/// One mission: what it asks, how far along it is, what it pays, and the
/// claim step.
class _MissionTile extends StatelessWidget {
  const _MissionTile({
    required this.status,
    required this.accent,
    required this.busy,
    required this.progressText,
    required this.onClaim,
  });

  final MissionStatus status;
  final Color accent;
  final bool busy;
  final String progressText;
  final VoidCallback onClaim;

  static IconData _iconFor(MissionMetric metric) {
    switch (metric) {
      case MissionMetric.episodes:
        return Icons.play_circle_outline;
      case MissionMetric.minutes:
        return Icons.timer_outlined;
      case MissionMetric.distinctSeries:
        return Icons.collections_bookmark_outlined;
      case MissionMetric.distinctWorlds:
        return Icons.public;
      case MissionMetric.peakEpisodes:
        return Icons.nightlight_round;
      case MissionMetric.activeDays:
        return Icons.local_fire_department_outlined;
      case MissionMetric.seriesFinished:
        return Icons.workspace_premium_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    final subColor = textColor.withValues(alpha: 0.55);
    final def = status.def;

    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    // Above 1.3 the coin count and the Claim chip stop sharing the row
    // with the text: they sit as one right-aligned block under it, so the
    // description gets the card's full width instead of wrapping inside a
    // 147dp column.
    final largeText = MediaQuery.textScalerOf(context).scale(1.0) > 1.3;
    final rewardBlock = Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CoinGlyph(size: 14),
            SizedBox(width: 1.w),
            Text(
              '+${def.coins}',
              style: TextStyle(
                color: textColor,
                fontSize: 9.5.sp,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        SizedBox(height: 0.7.h),
        if (status.claimed)
          const Icon(Icons.check_circle, color: AppTheme.success, size: 20)
        else
          SizedBox(
            height: 3.4.h,
            child: ElevatedButton(
              onPressed: status.claimable && !busy ? onClaim : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                disabledBackgroundColor:
                    textColor.withValues(alpha: 0.12),
                padding: EdgeInsets.symmetric(horizontal: 3.w),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                l10n.rewardClaim,
                // The claim label is two Chinese characters under zh.
                // A bare TextStyle here names no fallback, so the label
                // was painted by whatever face the platform happened to
                // pick; naming the app's own fallback list makes the
                // glyphs a property of the app, not of the device.
                style: TextStyle(
                    fontSize: 9.sp,
                    fontWeight: FontWeight.w800,
                    fontFamilyFallback: AppType.fallback),
              ),
            ),
          ),
      ],
    );

    return Container(
      margin: EdgeInsets.only(bottom: 1.2.h),
      padding: EdgeInsets.all(3.w),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.cardDarkBlue : AppTheme.cardLight,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: status.claimable
              ? accent.withValues(alpha: 0.55)
              : textColor.withValues(alpha: 0.06),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 10.5.w,
            height: 10.5.w,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(_iconFor(def.metric), color: accent, size: 5.5.w),
          ),
          SizedBox(width: 3.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  missionTitle(l10n, def),
                  style: TextStyle(
                    color: textColor,
                    fontSize: 10.5.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 0.2.h),
                // Two lines in a slot that is always two lines tall. One
                // ellipsised line hid what the mission asks ("Finish an
                // epis..."); a bare two-line allowance made the cards ragged
                // (95.1 among 82.9). The reserved slot keeps the cards even
                // and grows with the text scaler.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: MediaQuery.textScalerOf(context).scale(8.5.sp) *
                        1.35 *
                        2,
                  ),
                  // No maxLines: at 200% the two-worlds description needs a
                  // third line, and the card grows for it rather than cutting
                  // the sentence. At normal text every description fits the
                  // reserved two-line slot, so the cards stay even.
                  child: Text(
                    missionDescription(l10n, def),
                    softWrap: true,
                    style: TextStyle(color: subColor, fontSize: 8.5.sp),
                  ),
                ),
                SizedBox(height: 0.7.h),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: status.fraction,
                          minHeight: 5,
                          backgroundColor: textColor.withValues(alpha: 0.10),
                          valueColor: AlwaysStoppedAnimation<Color>(accent),
                        ),
                      ),
                    ),
                    SizedBox(width: 2.w),
                    Text(
                      progressText,
                      style: TextStyle(color: subColor, fontSize: 8.5.sp),
                    ),
                  ],
                ),
                if (largeText) ...[
                  SizedBox(height: 0.7.h),
                  Align(
                    alignment: Alignment.centerRight,
                    child: rewardBlock,
                  ),
                ],
              ],
            ),
          ),
          SizedBox(width: 3.w),
          if (!largeText) rewardBlock,
        ],
      ),
    );
  }
}
