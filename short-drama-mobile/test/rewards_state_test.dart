// INST-10 Wave 1, batch 2: Rewards.
//
// The rewards page reads one payload and then acts on it: a seven-day
// check-in, a wheel with a fixed number of free spins, chests that open only
// after a run of days, watch-time blocks and a list of starter tasks. These
// tests pin what the payload has to look like and what each claim does to the
// wallet, so a claim that pays nothing can never look like one that paid.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/models/drama/reward_models.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/drama/drama_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final service = DramaService.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await MockApi.instance.ensureLoaded();
  });

  Future<int> balance() async => (await service.fetchCoinBalance()).requireValue;

  group('the payload', () {
    test('a seven-day check-in with exactly one day marked today', () async {
      final state = (await service.fetchRewardsState()).requireValue;
      expect(state.days.length, 7);
      expect(state.days.map((d) => d.dayIndex).toList(), [1, 2, 3, 4, 5, 6, 7]);
      expect(state.days.where((d) => d.isToday).length, 1);
      expect(state.days.every((d) => d.coins > 0), isTrue,
          reason: 'a check-in day pays nothing');
      expect(state.currentDay, inInclusiveRange(1, 7));
    });

    test('the starter tasks carry a slug, a title and a coin value', () async {
      final state = (await service.fetchRewardsState()).requireValue;
      expect(state.tasks, isNotEmpty);
      for (final t in state.tasks) {
        expect(t.slug, isNotEmpty);
        expect(t.title, isNotEmpty);
        expect(t.coins, greaterThan(0), reason: '${t.slug} pays nothing');
      }
      expect(state.tasks.map((t) => t.slug).toSet().length, state.tasks.length,
          reason: 'two tasks share a slug, so one can never be claimed');
    });

    test('the wheel offers free spins over a non-empty segment list', () async {
      final state = (await service.fetchRewardsState()).requireValue;
      expect(state.wheel.enabled, isTrue);
      expect(state.wheel.spinsLeft, greaterThan(0));
      expect(state.wheel.spinsLeft,
          lessThanOrEqualTo(state.wheel.freeSpinsPerDay));
      expect(state.wheel.segments, isNotEmpty);
      expect(state.wheel.segments.every((s) => s >= 0), isTrue);
    });

    test('chests open later and later, and none is open on day one', () async {
      final state = (await service.fetchRewardsState()).requireValue;
      expect(state.chests, isNotEmpty);
      final thresholds = state.chests.map((c) => c.threshold).toList();
      expect(thresholds, [...thresholds]..sort(),
          reason: 'chests are not ordered by threshold');
      for (final c in state.chests) {
        expect(c.coins, greaterThan(0));
        if (c.threshold > state.currentStreak) {
          expect(c.unlocked, isFalse, reason: '${c.id} opened too early');
        }
      }
    });
  });

  group('claims move the wallet and nothing else', () {
    test('the daily check-in pays once and a second tap pays nothing',
        () async {
      final before = await balance();
      await service.claimDailyCheckin();
      final afterFirst = await balance();
      expect(afterFirst, greaterThan(before),
          reason: 'the first check-in of the day paid nothing');

      await service.claimDailyCheckin();
      final afterSecond = await balance();
      expect(afterSecond, afterFirst,
          reason: 'a second check-in on the same day paid again');

      final state = (await service.fetchRewardsState()).requireValue;
      expect(state.claimedToday, isTrue);
      expect(state.currentStreak, greaterThanOrEqualTo(1));
    });

    test('a free spin reports a real segment and never takes coins', () async {
      final before = await balance();
      final state = (await service.fetchRewardsState()).requireValue;
      final spinsBefore = state.wheel.spinsLeft;
      final spin = (await service.spinWheel()).requireValue;
      expect(spin, isNotNull);
      expect(spin!.success, isTrue);
      expect(spin.segmentIndex,
          inInclusiveRange(0, state.wheel.segments.length - 1));
      expect(spin.coins, greaterThanOrEqualTo(0));
      expect(await balance(), greaterThanOrEqualTo(before),
          reason: 'a free spin cost coins');
      expect(spin.spinsLeft, lessThan(spinsBefore),
          reason: 'a spin did not use up a spin');
    });

    test('a chest below its threshold refuses and pays nothing', () async {
      final state = (await service.fetchRewardsState()).requireValue;
      final locked = state.chests.firstWhere(
          (c) => !c.unlocked && c.threshold > state.currentStreak,
          orElse: () => state.chests.first);
      final before = await balance();
      final paid = await service.claimChest(locked.id);
      expect(paid.valueOrNull, isNull,
          reason: '${locked.id} paid before it opened');
      expect(await balance(), before);
    });

    test('watch time pays nothing before a block is complete', () async {
      final before = await balance();
      final paid = await service.claimWatchTime();
      expect(paid.valueOrNull, isNull,
          reason: 'watch time paid with no minutes watched');
      expect(await balance(), before);
    });

    test('an unknown chest id is refused, not paid', () async {
      final before = await balance();
      final paid = await service.claimChest('no-such-chest');
      expect(paid.valueOrNull, isNull);
      expect(await balance(), before);
    });
  });

  group('models read a sparse payload without inventing values', () {
    test('an empty wheel and watch-time block are safe', () {
      final wheel = WheelState.fromJson(const {});
      expect(wheel.enabled, isFalse);
      expect(wheel.spinsLeft, 0);
      expect(wheel.segments, isEmpty);

      final watch = WatchTimeState.fromJson(const {});
      expect(watch.blockMinutes, 0);
      expect(watch.minutesIntoCurrentBlock, 0);
      expect(watch.blockProgress, 0.0);
    });

    test('wheel segments drop anything that is not a number', () {
      final wheel = WheelState.fromJson(const {
        'segments': [5, 'x', 10, null, 2.7],
      });
      expect(wheel.segments, [5, 10, 2]);
    });

    test('a chest with no id is unusable but does not throw', () {
      final chest = ChestState.fromJson(const {});
      expect(chest.id, '');
      expect(chest.threshold, 0);
      expect(chest.unlocked, isFalse);
      expect(chest.claimed, isFalse);
    });
  });
}
