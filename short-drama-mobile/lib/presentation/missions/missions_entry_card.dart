import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sizer/sizer.dart';

import '../../core/app_export.dart';
import '../../services/character/character_service.dart';
import '../../l10n/app_localizations.dart';
import '../../services/missions/mission_catalog.dart';
import '../../services/missions/mission_service.dart';
import 'missions_screen.dart';

/// One-tap entry to the missions, on the home of every world and on Classic's
/// home. Same card, same list behind it; only the accent follows the world.
///
/// It shows real numbers, not a teaser: how much of today is done and how many
/// coins are waiting to be claimed. When the numbers are not loaded yet it
/// still opens the screen, because a card that cannot be tapped until a read
/// finishes is a card that feels broken on a cold start.
class MissionsEntryCard extends StatefulWidget {
  const MissionsEntryCard({super.key});

  @override
  State<MissionsEntryCard> createState() => _MissionsEntryCardState();
}

class _MissionsEntryCardState extends State<MissionsEntryCard> {
  ({int done, int total, int coins})? _summary;

  @override
  void initState() {
    super.initState();
    _load();
    MissionService.instance.addListener(_load);
  }

  @override
  void dispose() {
    MissionService.instance.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final summary = await MissionService.instance.summary();
      if (mounted) setState(() => _summary = summary);
    } catch (_) {
      // A card that cannot count is still a card that opens the screen.
    }
  }

  void _open() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const MissionsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = _accent(context);
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final summary = _summary;

    final String subtitle;
    if (summary == null) {
      subtitle =
          l10n.missionsEntryStart(kDailyMissionCoins);
    } else if (summary.done == 0 && summary.coins == 0) {
      // First open of a fresh day: say what to do, never a row of zeros.
      subtitle =
          l10n.missionsEntryStart(kDailyMissionCoins);
    } else if (summary.coins > 0) {
      subtitle = l10n.missionsEntryProgressWaiting(
          summary.done, summary.total, summary.coins);
    } else if (summary.done >= summary.total && summary.total > 0) {
      subtitle = l10n.missionsAllDoneToday;
    } else {
      subtitle = l10n.missionsEntryProgress(summary.done, summary.total);
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(4.w, 0.4.h, 4.w, 0.4.h),
      child: Material(
        color: isDark ? AppTheme.cardDarkBlue : AppTheme.cardLight,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _open,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.6.h),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: accent.withValues(alpha: 0.45)),
              gradient: LinearGradient(
                colors: <Color>[
                  accent.withValues(alpha: isDark ? 0.20 : 0.10),
                  Colors.transparent,
                ],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 10.w,
                  height: 10.w,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.flag_rounded, color: accent, size: 5.2.w),
                ),
                SizedBox(width: 3.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.missionsTitle,
                        style: TextStyle(
                          color: textColor,
                          fontSize: 10.5.sp,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 0.2.h),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: textColor.withValues(alpha: 0.55),
                          fontSize: 8.5.sp,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded,
                    color: textColor.withValues(alpha: 0.5)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The current world's colour, or the app blue in Classic.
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
}
