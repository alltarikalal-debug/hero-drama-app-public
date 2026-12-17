import 'daily_hub.dart';
import '../../l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import '../character/widgets/character_companion.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:provider/provider.dart' show ReadContext, WatchContext;
import 'package:sizer/sizer.dart';

import '../../core/app_export.dart';
import '../../core/date_format.dart';
import '../../qa/test_flags.dart';
import '../../models/drama/reward_models.dart';
import '../../providers/drama/drama_providers.dart';
import '../../services/admob_service.dart';
import '../../services/app_config_service.dart';
import '../../services/character/character_expression.dart';
import '../../services/drama/drama_service.dart';
import '../../services/firebase/remote_config_service.dart';
import '../../services/haptics_service.dart';
import '../../providers/app/user_provider.dart';
import '../../widgets/ad_banner_widget.dart';
import '../../widgets/async_refresh_builder.dart';
import '../../widgets/confetti_burst.dart';
import '../../widgets/top_toast.dart';
import 'widgets/chest_row.dart';
import 'widgets/coin_balance_header.dart';
import '../thief/thief_card.dart';
import 'widgets/daily_checkin_strip.dart';
import 'widgets/weekly_offer_card.dart';
import 'widgets/drama_section.dart';
import '../missions/missions_entry_card.dart';
import 'widgets/reward_task_tile.dart';
import 'widgets/rewards_premium_banner.dart';
import '../../services/paywall_preload_service.dart';
import 'widgets/series_reward_tile.dart';
import 'widgets/streak_level_header.dart';
import 'widgets/wheel_widget.dart';
import '../../widgets/bubble_keepout.dart';

class RewardsContent extends ConsumerStatefulWidget {
  const RewardsContent({super.key});

  @override
  ConsumerState<RewardsContent> createState() => _RewardsContentState();
}

class _RewardsContentState extends ConsumerState<RewardsContent> {
  final GlobalKey<ConfettiBurstState> _confettiKey =
      GlobalKey<ConfettiBurstState>();
  final TextEditingController _referralController = TextEditingController();
  bool _referralBusy = false;

  /// Last observed `claimedToday`, so a check-in that lands while this tab
  /// is alive (the claim itself is auto-fired from the splash flow) still
  /// gets its celebration at the refresh point.
  bool? _lastClaimedToday;

  @override
  void dispose() {
    _referralController.dispose();
    super.dispose();
  }

  /// Confetti + success haptic for any successful coin claim on this tab.
  void _celebrate() {
    _confettiKey.currentState?.play();
    HapticsService.instance.success();
    // Coins landed: the companion is delighted.
    CharacterExpression.instance.trigger(CharacterMood.joyful);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final async = ref.watch(rewardsProvider);
    final isPro =
        TestFlags.forceProForTest || context.watch<UserProvider>().isPro;
    final config = AppConfigService.instance;

    Future<void> refresh() async {
      ref.invalidate(rewardsProvider);
      await ref.read(rewardsProvider.future);
    }

    // Whole page keep-out, the rule My List already follows: every card here
    // carries a line the poster bubbles were covering ("Keep your streak going
    // to open the chest", "Peak hour today").
    return BubbleKeepOutZone(
      child: Stack(
        children: [
          AsyncRefreshBuilder(
            asyncValue: async,
            onRefresh: () => ref.refresh(rewardsProvider.future),
            builder: (context, state) {
              // Celebrate a daily check-in that transitions to claimed while
              // this tab is mounted (see _lastClaimedToday).
              if (_lastClaimedToday == false && state.claimedToday) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) _celebrate();
                });
              }
              _lastClaimedToday = state.claimedToday;

              // Split on the shape of the task, not on an action type. The API
              // never sends 'series_milestone' — its action types are the concrete
              // verbs (`watch_episodes`, `connect_email`, …) — so the old filter put
              // every task in the starter list and left Series Rewards permanently
              // empty. A target above 1 is what actually makes a task goal-shaped.
              final seriesTasks =
                  state.tasks.where((t) => t.isMilestone).toList();
              final starterTasks =
                  state.tasks.where((t) => !t.isMilestone).toList();
              final event = state.activeEvent;
              return ListView(
                padding: EdgeInsets.only(top: 1.h, bottom: 4.h + 32),
                children: [
                  BubbleKeepOutZone(
                      child: CoinBalanceHeader(balance: state.coinBalance)),
                  // The earn-coins sentence lived only in the player's
                  // insufficient-coins dialog, so a player standing on this
                  // screen looking at a balance had nothing telling them where
                  // coins come from. One visible line under the balance - not a
                  // dialog, not a tooltip. Same words as the dialog's tail, so
                  // the two cannot drift apart.
                  Padding(
                    padding: EdgeInsets.fromLTRB(4.w, 0.6.h, 4.w, 0),
                    child: Text(
                      l10n.rewardsEarnCoinsLine,
                      key: const Key('rewards_earn_coins_line'),
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.3,
                        color: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.color
                            ?.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
                  const ThiefCard(),
                  CharacterBanner(
                      pose: 'celebrate',
                      height: 140,
                      message: l10n.rewardsStreakChestMessage),
                  SizedBox(height: 1.6.h),
                  BubbleKeepOutZone(
                    child: StreakLevelHeader(
                      streak: state.currentStreak,
                      level: state.level,
                      xp: state.xp,
                      nextLevelXp: state.nextLevelXp,
                    ),
                  ),
                  const BubbleKeepOutZone(child: DailyHubCard()),
                  if (event != null) ...[
                    SizedBox(height: 1.4.h),
                    BubbleKeepOutZone(child: _EventBanner(event: event)),
                  ],
                  // Round 2 wiring: the backend's streak-grace fields (round 1
                  // item 5) were never parsed by the app, so this warning could
                  // never show. streakAtRisk = the streak dies without a
                  // check-in today.
                  if (state.streakAtRisk && !state.claimedToday) ...[
                    SizedBox(height: 1.4.h),
                    const BubbleKeepOutZone(child: _StreakRiskBanner()),
                  ],
                  SizedBox(height: 2.h),
                  // Item 9: the week's coin offer, priced from the same
                  // function the unlock route charges with.
                  BubbleKeepOutZone(
                      child: WeeklyOfferCard(balance: state.coinBalance)),
                  BubbleKeepOutZone(
                      child: DailyCheckinStrip(
                    days: state.days,
                    bonusCoins: RemoteConfigService.instance.rewardAdCoins,
                    onBonus: () async {
                      final amount = RemoteConfigService.instance.rewardAdCoins;
                      final outcome =
                          await AdmobService.instance.showRewardedAd();
                      if (!context.mounted) return;
                      // Three ways an ad attempt can end, three different
                      // things to tell the user. All three used to say
                      // "ad not available", which was wrong twice: closing
                      // the ad early is not a broken ad, and a claim that
                      // failed after a real view is not one either.
                      switch (outcome) {
                        case RewardedAdOutcome.unavailable:
                          showAppToastInfo(context, l10n.rewardsAdUnavailable);
                          return;
                        case RewardedAdOutcome.dismissedEarly:
                          showAppToastInfo(
                              context, l10n.rewardsAdFinishToEarn);
                          return;
                        case RewardedAdOutcome.earned:
                          break;
                      }
                      final claim =
                          await DramaService.instance.claimAdReward(amount);
                      if (!context.mounted) return;
                      final coins = claim.valueOrNull;
                      if (claim.isSuccess && coins != null) {
                        _celebrate();
                        showAppToastSuccess(context, l10n.rewardsBonusCoins(coins));
                        context.read<UserProvider>().refreshUserInBackground();
                      } else if (claim.isSuccess) {
                        // The server answered and paid nothing: the daily cap.
                        showAppToastInfo(context, l10n.rewardsDailyBonusLimit);
                      } else {
                        // No answer (offline, timeout) or a refused session
                        // token. Nothing was credited; the session token is
                        // kept when the request never got an answer, so a
                        // retry can still present it. The viewer watched the
                        // whole ad, so this cannot read as "ad not available":
                        // it says the coins did not arrive and to try again.
                        showAppToastInfo(context, l10n.rewardsAdCreditFailed);
                      }
                      await refresh();
                    },
                  )),
                  SizedBox(height: 1.h),
                  if (!isPro) ...[
                    Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 4.w),
                        child: const BubbleKeepOutZone(child: AdBannerWidget()),
                      ),
                    ),
                    SizedBox(height: 1.h),
                  ],
                  DramaSectionHeader(
                      title: l10n.rewardsStarterTasks,
                      subtitle: l10n.rewardsStarterTasksSubtitle),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4.w),
                    child: Column(
                      children: [
                        for (final RewardTaskModel task in starterTasks)
                          RewardTaskTile(
                            task: task,
                            onAction: () async {
                              final coins = (await DramaService.instance
                                      .completeRewardTask(task.slug))
                                  .valueOrNull;
                              if (!context.mounted) return;
                              if (coins != null) {
                                _celebrate();
                                showAppToastSuccess(context, l10n.rewardsCoinsEarned(coins));
                                context
                                    .read<UserProvider>()
                                    .refreshUserInBackground();
                              } else {
                                showAppToastInfo(context, l10n.rewardsAlreadyCompleted);
                              }
                              await refresh();
                            },
                          ),
                      ],
                    ),
                  ),
                  // Nothing to sell means no upgrade banner at all: a
                  // present-and-empty upgrade surface opens a paywall with no
                  // plan and no price. Same rule as settings_promo_banner:39.
                  if (!isPro &&
                      PaywallPreloadService.instance.showsUpgradeControls) ...[
                    SizedBox(height: 2.h),
                    const RewardsPremiumBanner(),
                  ],
                  if (seriesTasks.isNotEmpty) ...[
                    SizedBox(height: 1.h),
                    DramaSectionHeader(
                        title: l10n.rewardsSeriesRewards,
                        subtitle: l10n.rewardsSeriesRewardsSubtitle),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4.w),
                      child: Column(
                        children: [
                          for (final RewardTaskModel task in seriesTasks)
                            SeriesRewardTile(
                              task: task,
                              target: task.target,
                              progress: task.progress,
                              onClaim: () async {
                                final coins = (await DramaService.instance
                                        .completeRewardTask(task.slug))
                                    .valueOrNull;
                                if (!context.mounted) return;
                                if (coins != null) {
                                  _celebrate();
                                  showAppToastSuccess(
                                      context, l10n.rewardsCoinsEarned(coins));
                                  context
                                      .read<UserProvider>()
                                      .refreshUserInBackground();
                                } else {
                                  showAppToastInfo(context, l10n.rewardsAlreadyClaimed);
                                }
                                await refresh();
                              },
                            ),
                        ],
                      ),
                    ),
                  ],
                  // ── Phase 2 sections ──────────────────────────────────────────
                  if (config.feature('wheel') &&
                      state.wheel.enabled &&
                      state.wheel.segments.isNotEmpty) ...[
                    SizedBox(height: 1.h),
                    DramaSectionHeader(
                        title: l10n.rewardsLuckyWheel,
                        subtitle: l10n.rewardsLuckyWheelSubtitle),
                    // Overlays must not cover the card a viewer came here to
                    // use: its title, its pick button and its prize line.
                    BubbleKeepOutZone(
                      child: WheelWidget(
                        wheel: state.wheel,
                        balance: state.coinBalance,
                        onWin: (coins) {
                          _celebrate();
                          showAppToastSuccess(
                              context, l10n.rewardsWheelCoins(coins));
                          context.read<UserProvider>().refreshUserInBackground();
                        },
                        onRefresh: refresh,
                      ),
                    ),
                  ],
                  if (config.feature('chests') && state.chests.isNotEmpty) ...[
                    SizedBox(height: 1.h),
                    DramaSectionHeader(
                        title: l10n.rewardsTreasureChests,
                        subtitle: l10n.rewardsTreasureChestsSubtitle),
                    ChestRow(
                      chests: state.chests,
                      onClaim: (chest) async {
                        final coins = (await DramaService.instance
                                .claimChest(chest.id))
                            .valueOrNull;
                        if (!context.mounted) return;
                        if (coins != null) {
                          _celebrate();
                          showAppToastSuccess(context, l10n.rewardsCoinsEarned(coins));
                          context
                              .read<UserProvider>()
                              .refreshUserInBackground();
                        } else {
                          showAppToastInfo(context, l10n.rewardsChestNotReady);
                        }
                        await refresh();
                      },
                    ),
                  ],
                  if (config.feature('watch_time') &&
                      state.watchTime.enabled) ...[
                    SizedBox(height: 1.h),
                    DramaSectionHeader(
                        title: l10n.rewardsWatchTime,
                        subtitle: l10n.rewardsWatchTimeSubtitle),
                    _WatchTimeCard(
                      watchTime: state.watchTime,
                      onClaim: () async {
                        final coins = (await DramaService.instance
                                .claimWatchTime())
                            .valueOrNull;
                        if (!context.mounted) return;
                        if (coins != null) {
                          _celebrate();
                          showAppToastSuccess(context, l10n.rewardsCoinsEarned(coins));
                          context
                              .read<UserProvider>()
                              .refreshUserInBackground();
                        } else {
                          showAppToastInfo(context, l10n.rewardsNothingToClaim);
                        }
                        await refresh();
                      },
                    ),
                  ],
                  // One missions list in the app: the watch board on Home.
                  // This tab used to render a second one from GET /rewards
                  // that paid for the same watching again. No header here -
                  // the card says "Missions" itself.
                  if (config.feature('missions')) ...[
                    SizedBox(height: 1.h),
                    const BubbleKeepOutZone(child: MissionsEntryCard()),
                  ],
                  if (config.feature('referrals')) ...[
                    SizedBox(height: 1.h),
                    DramaSectionHeader(
                        title: l10n.rewardsInviteFriends,
                        subtitle: l10n.rewardsInviteFriendsSubtitle),
                    _ReferralCard(
                      referralCode: state.referralCode,
                      controller: _referralController,
                      busy: _referralBusy,
                      applyBy: state.referralApplyBy,
                      hasReferred: state.hasReferred,
                      onApply: () async {
                        final code = _referralController.text.trim();
                        if (code.isEmpty || _referralBusy) return;
                        setState(() => _referralBusy = true);
                        final outcome = (await DramaService.instance
                                .applyReferral(code))
                            .valueOrNull;
                        if (!context.mounted) return;
                        setState(() => _referralBusy = false);
                        if (outcome != null && outcome.applied) {
                          _celebrate();
                          _referralController.clear();
                          showAppToastSuccess(context,
                              l10n.rewardsReferralBonus(outcome.coins));
                          context
                              .read<UserProvider>()
                              .refreshUserInBackground();
                        } else {
                          // Each refusal says what happened. They all read
                          // "Invalid referral code" before, so an account
                          // that had already referred, a closed window and a
                          // request that never left the device were reported
                          // as a bad code.
                          final failure =
                              outcome?.failure ?? ReferralFailure.network;
                          showAppToastInfo(
                              context,
                              switch (failure) {
                                ReferralFailure.alreadyReferred =>
                                  l10n.rewardsReferralAlreadyApplied,
                                ReferralFailure.windowClosed =>
                                  l10n.rewardsReferralWindowClosed,
                                ReferralFailure.invalidCode =>
                                  l10n.rewardsInvalidReferral,
                                ReferralFailure.network => l10n.authErrorNetwork,
                              });
                        }
                        await refresh();
                      },
                    ),
                  ],
                ],
              );
            },
          ),
          // Confetti overlay — ignores pointers, fired via _celebrate().
          Positioned.fill(child: ConfettiBurst(key: _confettiKey)),
        ],
      ),
    );
  }
}

/// "Event name — rewards ×N!" banner chip shown while an event is active.
/// Warning shown when the backend reports the streak will die without a
/// check-in today (round 2 wiring of the round-1 grace fields).
class _StreakRiskBanner extends StatelessWidget {
  const _StreakRiskBanner();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 4.w),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 3.5.w, vertical: 1.1.h),
        decoration: BoxDecoration(
          color: const Color(0xFFFF6D00).withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFFFF6D00).withValues(alpha: 0.45),
          ),
        ),
        child: Row(
          children: [
            const Icon(Icons.local_fire_department,
                color: Color(0xFFFF6D00), size: 18),
            SizedBox(width: 2.w),
            Expanded(
              child: Text(
                (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).rewardsStreakRisk,
                style: TextStyle(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.white
                      : Colors.black87,
                  fontSize: 10.5.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EventBanner extends StatelessWidget {
  const _EventBanner({required this.event});

  final ActiveEventState event;

  @override
  Widget build(BuildContext context) {
    final multiplier = event.multiplier;
    final multiplierLabel = multiplier == multiplier.roundToDouble()
        ? '${multiplier.toInt()}'
        : multiplier.toStringAsFixed(1);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 4.w),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 3.5.w, vertical: 1.1.h),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [AppTheme.accentBlue, AppTheme.accentBlueLight],
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.celebration, color: Colors.white, size: 18),
            SizedBox(width: 2.w),
            Expanded(
              child: Text(
                (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).rewardsEventBanner(event.name, multiplierLabel),
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 10.5.sp,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Watch-time card: minutes watched today, progress toward the next block,
/// claimable coins and a Claim button.
class _WatchTimeCard extends StatefulWidget {
  const _WatchTimeCard({required this.watchTime, required this.onClaim});

  final WatchTimeState watchTime;
  final Future<void> Function() onClaim;

  @override
  State<_WatchTimeCard> createState() => _WatchTimeCardState();
}

class _WatchTimeCardState extends State<_WatchTimeCard> {
  bool _busy = false;

  Future<void> _claim() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onClaim();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final watchTime = widget.watchTime;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    final subColor = textColor.withValues(alpha: 0.55);
    final canClaim = watchTime.claimableCoins > 0;

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 4.w),
      padding: EdgeInsets.all(3.w),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.cardDarkBlue : AppTheme.cardLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: textColor.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Text is the requirement, the layout gives way: above 1.5x text the
          // counter drops to its own line under the minutes, so both strings are
          // whole. Below that the row is one line with the counter flush right,
          // exactly as it was.
          if (MediaQuery.textScalerOf(context).scale(1.0) >= 1.5) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.schedule, color: AppTheme.accentBlue, size: 5.5.w),
                SizedBox(width: 2.w),
                Expanded(
                  child: Text(
                    l10n.rewardsMinWatchedToday(watchTime.minutesToday),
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
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                l10n.rewardsTodayProgress(
                    watchTime.claimedCoinsToday, watchTime.dailyCapCoins),
                style: TextStyle(color: subColor, fontSize: 8.5.sp),
              ),
            ),
          ] else
            Row(
              children: [
                Icon(Icons.schedule, color: AppTheme.accentBlue, size: 5.5.w),
                SizedBox(width: 2.w),
                Expanded(
                  child: Text(
                    l10n.rewardsMinWatchedToday(watchTime.minutesToday),
                    style: TextStyle(
                      color: textColor,
                      fontSize: 11.sp,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                SizedBox(width: 2.w),
                Text(
                  l10n.rewardsTodayProgress(
                      watchTime.claimedCoinsToday, watchTime.dailyCapCoins),
                  style: TextStyle(color: subColor, fontSize: 8.5.sp),
                ),
              ],
            ),
          if (watchTime.blockMinutes > 0) ...[
            SizedBox(height: 1.1.h),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: watchTime.blockProgress,
                minHeight: 6,
                backgroundColor: textColor.withValues(alpha: 0.10),
                valueColor: AlwaysStoppedAnimation<Color>(AppTheme.accentBlue),
              ),
            ),
            SizedBox(height: 0.5.h),
            Text(
              l10n.rewardsWatchProgress(watchTime.minutesIntoCurrentBlock, watchTime.blockMinutes, watchTime.coinsPerBlock),
              style: TextStyle(color: subColor, fontSize: 8.5.sp),
            ),
          ],
          SizedBox(height: 1.2.h),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: canClaim && !_busy ? _claim : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.accentBlue,
                foregroundColor: Colors.white,
                disabledBackgroundColor: textColor.withValues(alpha: 0.12),
                padding: EdgeInsets.symmetric(vertical: 1.2.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                canClaim
                    ? l10n.rewardsClaimCoins(watchTime.claimableCoins)
                    : l10n.rewardsNoCoinsToClaim,
                style:
                    TextStyle(fontSize: 10.5.sp, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Referral card: the user's own copyable code + a field to apply a friend's.
class _ReferralCard extends StatelessWidget {
  const _ReferralCard({
    required this.referralCode,
    required this.controller,
    required this.busy,
    required this.onApply,
    this.applyBy,
    this.hasReferred = false,
  });

  final String referralCode;
  final TextEditingController controller;
  final bool busy;
  final Future<void> Function() onApply;

  /// Round 2: the 24h apply-window deadline from the backend. It used to be
  /// invisible until applying failed with REFERRAL_WINDOW_CLOSED.
  final DateTime? applyBy;
  final bool hasReferred;

  @override
  Widget build(BuildContext context) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    final subColor = textColor.withValues(alpha: 0.55);

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 4.w),
      padding: EdgeInsets.all(3.w),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.cardDarkBlue : AppTheme.cardLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: textColor.withValues(alpha: 0.06)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.rewardsYourReferralCode,
            style: TextStyle(color: subColor, fontSize: 9.5.sp),
          ),
          SizedBox(height: 0.7.h),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: referralCode.isEmpty
                ? null
                : () async {
                    await Clipboard.setData(ClipboardData(text: referralCode));
                    if (!context.mounted) return;
                    HapticsService.instance.light();
                    showAppToastSuccess(context, l10n.rewardsReferralCopied);
                  },
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 3.w, vertical: 1.1.h),
              decoration: BoxDecoration(
                color: textColor.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: textColor.withValues(alpha: 0.10)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      referralCode.isEmpty ? '—' : referralCode,
                      style: TextStyle(
                        color: textColor,
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  Icon(Icons.copy_rounded, color: subColor, size: 18),
                ],
              ),
            ),
          ),
          SizedBox(height: 1.4.h),
          if (hasReferred)
            Text(
              l10n.rewardsReferralAlreadyApplied,
              style: TextStyle(color: subColor, fontSize: 9.5.sp),
            )
          else ...[
          Text(
            l10n.rewardsHaveFriendCode,
            style: TextStyle(color: subColor, fontSize: 9.5.sp),
          ),
          SizedBox(height: 0.7.h),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  textCapitalization: TextCapitalization.characters,
                  style: TextStyle(color: textColor, fontSize: 11.sp),
                  decoration: InputDecoration(
                    hintText: l10n.rewardsEnterCode,
                    hintStyle: TextStyle(color: subColor, fontSize: 11.sp),
                    isDense: true,
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 3.w, vertical: 1.2.h),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              SizedBox(width: 2.w),
              ElevatedButton(
                onPressed: busy ? null : onApply,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentBlue,
                  foregroundColor: Colors.white,
                  padding:
                      EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.2.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        l10n.rewardsApply,
                        style: TextStyle(
                            fontSize: 10.5.sp, fontWeight: FontWeight.w800),
                      ),
              ),
            ],
          ),
          ],
          // Round 2: surface the 24h apply window instead of letting the
          // apply fail silently after it closes.
          if (!hasReferred && applyBy != null) ...[
            SizedBox(height: 1.h),
            Text(
              applyBy!.isAfter(DateTime.now())
                  ? l10n.rewardsReferralWindowOpen(
                      formatDeadline(applyBy!, l10n.localeName))
                  : l10n.rewardsReferralWindowClosed,
              style: TextStyle(color: subColor, fontSize: 9.sp),
            ),
          ],
        ],
      ),
    );
  }

}
