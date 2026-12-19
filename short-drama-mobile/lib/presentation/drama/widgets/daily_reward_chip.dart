import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sizer/sizer.dart';

import '../../../core/tab_router.dart';
import '../../../l10n/app_localizations.dart';
import '../../../models/drama/reward_models.dart';
import '../../../providers/drama/drama_providers.dart';
import '../../../theme/app_theme.dart';

/// Item 8: the streak, where the viewer actually is.
///
/// The daily reward was already real - a seven-day cycle with per-day coins, a
/// grace rule, an automatic claim on launch and a streak chip - but all of it
/// lived inside the Rewards tab, so a viewer who never opened Rewards had a
/// streak they could not see. This is the same state as one small pill on
/// Home: the flame and the streak count, today's coins, a tick once today is
/// claimed, and a tap that opens Rewards.
///
/// It renders nothing at all while the rewards state is loading or failed: a
/// reward teaser must never hold up the feed or show a wrong number.
class DailyRewardChip extends ConsumerWidget {
  const DailyRewardChip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n =
        AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'));
    final async = ref.watch(rewardsProvider);
    final state = async.value;
    if (state == null) return const SizedBox.shrink();
    final claimed = state.claimedToday;
    final today = _todayCoins(state);
    final textColor = Theme.of(context).brightness == Brightness.dark
        ? AppTheme.textPrimaryDark
        : AppTheme.textPrimaryLight;
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 4.w),
        child: Material(
          key: const Key('home_daily_reward_chip'),
          color: const Color(0xFFFF6D00).withValues(alpha: 0.12),
          shape: StadiumBorder(
              side: BorderSide(
                  color: const Color(0xFFFF6D00).withValues(alpha: 0.35))),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => TabRouter.goTo(TabRouter.rewards),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 3.w, vertical: 0.8.h),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.local_fire_department,
                      size: 16, color: Color(0xFFFF6D00)),
                  SizedBox(width: 1.w),
                  Text(
                    '${state.currentStreak}',
                    key: const Key('home_streak_count'),
                    style: TextStyle(
                        color: textColor,
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w800),
                  ),
                  SizedBox(width: 2.w),
                  Text(
                    claimed
                        ? l10n.dailyRewardClaimedToday
                        : l10n.dailyRewardToday(today ?? 0),
                    key: const Key('home_daily_reward_label'),
                    style: TextStyle(
                        color: textColor.withValues(alpha: 0.7),
                        fontSize: 10.sp,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Today's coin value from the same day list the strip draws. Null when the
  /// backend did not mark a day as today; the label then says zero rather than
  /// inventing a number.
  int? _todayCoins(RewardsState state) {
    for (final d in state.days) {
      if (d.isToday) return d.coins;
    }
    return null;
  }
}
