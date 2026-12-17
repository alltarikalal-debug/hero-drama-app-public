// Item 8: the streak, visible where the viewer is.
//
// The daily reward and the streak already existed inside Rewards. What was
// missing is that a viewer who never opens Rewards never sees either. This
// pins the Home pill: the streak count, today's coins, a tick once claimed,
// and nothing at all while the rewards state is loading or failed.
import 'package:drama_now/models/drama/reward_models.dart';
import 'package:drama_now/presentation/drama/widgets/daily_reward_chip.dart';
import 'package:drama_now/providers/drama/drama_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

RewardsState state({
  int streak = 5,
  bool claimed = false,
  int todayCoins = 20,
}) =>
    RewardsState(
      currentStreak: streak,
      claimedToday: claimed,
      days: [
        CheckinDay(dayIndex: 1, coins: 10, claimed: true),
        CheckinDay(dayIndex: 2, coins: todayCoins, isToday: true),
      ],
    );

Widget host(AsyncValue<RewardsState> value) => ProviderScope(
      overrides: [
        rewardsProvider.overrideWith((ref) async {
          final v = value;
          if (v.hasError) throw v.error!;
          return v.value!;
        }),
      ],
      child: Sizer(
        builder: (_, __, ___) =>
            const MaterialApp(home: Scaffold(body: DailyRewardChip())),
      ),
    );

void main() {
  testWidgets('shows the streak and today\'s coins before the claim',
      (t) async {
    await t.pumpWidget(host(AsyncValue.data(state())));
    await t.pump();

    expect(find.byKey(const Key('home_daily_reward_chip')), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const Key('home_streak_count'))).data, '5');
    expect(t.widget<Text>(find.byKey(const Key('home_daily_reward_label'))).data,
        '+20 today');
  });

  testWidgets('says claimed once today is taken', (t) async {
    await t.pumpWidget(host(AsyncValue.data(state(claimed: true))));
    await t.pump();

    expect(t.widget<Text>(find.byKey(const Key('home_daily_reward_label'))).data,
        'Claimed today');
  });

  testWidgets('renders nothing while the state is loading or failed',
      (t) async {
    await t.pumpWidget(host(const AsyncValue.loading()));
    await t.pump();
    expect(find.byKey(const Key('home_daily_reward_chip')), findsNothing);

    await t.pumpWidget(host(AsyncValue.error('boom', StackTrace.empty)));
    await t.pump();
    expect(find.byKey(const Key('home_daily_reward_chip')), findsNothing);
  });
}
