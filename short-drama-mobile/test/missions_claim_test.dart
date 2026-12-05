// INST-8: the missions claim contract.
//
// Two halves:
//   1. the pure board maths (period keys, rollover, what is claimable), so a
//      period boundary can never make last period's claim block this one;
//   2. MissionService.claim's guards, which decide whether a tap can pay at
//      all: no double pay, no pay for unfinished work, and a failed ledger
//      call must not record or show a claim.
//
// The paid path runs through the bundled offline mock, which serves
// POST /missions/claim (mock_api.dart), so the success branch is pinned here
// too: a claim pays once, the journal records it, and the board stops
// offering it. The transport-failure branch (unreachable ledger) cannot be
// reached while the mock answers, so it is not pinned.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/services/checkin_streak.dart' show dayKey;
import 'package:drama_now/services/missions/mission_board.dart';
import 'package:drama_now/services/missions/mission_catalog.dart';
import 'package:drama_now/services/missions/mission_service.dart';
import 'package:drama_now/services/missions/watch_snapshot.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final monday = DateTime(2026, 12, 7, 10, 0); // Monday
  final sunday = DateTime(2026, 12, 6, 10, 0); // Sunday of the previous week
  final lateNight = DateTime(2026, 12, 7, 23, 59);
  final afterMidnight = DateTime(2026, 12, 8, 0, 1);

  MissionDef def(String id) => kMissions.firstWhere((d) => d.id == id);

  MissionStatus statusOf(String id,
      {required int progress, bool claimed = false, DateTime? at}) {
    final d = def(id);
    final now = at ?? monday;
    return MissionStatus(
      def: d,
      progress: progress,
      claimed: claimed,
      claimKey: claimKeyFor(d, now),
    );
  }

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('period keys', () {
    test('daily is the calendar day, weekly is the Monday, lifetime is all',
        () {
      expect(periodKeyFor(MissionScope.daily, monday), dayKey(monday));
      expect(periodKeyFor(MissionScope.weekly, monday), 'W${dayKey(monday)}');
      expect(periodKeyFor(MissionScope.lifetime, monday), 'all');
    });

    test('a daily claim key changes at local midnight', () {
      final d = def('d_ep3');
      expect(claimKeyFor(d, lateNight), isNot(claimKeyFor(d, afterMidnight)));
    });

    test('a weekly claim key changes when Monday arrives', () {
      final weekly = kMissions
          .firstWhere((d) => d.scope == MissionScope.weekly);
      expect(claimKeyFor(weekly, sunday), isNot(claimKeyFor(weekly, monday)));
    });

    test('the claim key is missionId|period', () {
      final d = def('d_ep3');
      expect(claimKeyFor(d, monday), '${d.id}|${dayKey(monday)}');
    });

    test('resets land on the next midnight and the next Monday', () {
      expect(nextDailyReset(monday), DateTime(2026, 12, 8));
      expect(nextWeeklyReset(sunday), DateTime(2026, 12, 7));
      expect(nextWeeklyReset(monday), DateTime(2026, 12, 14));
    });
  });

  group('board', () {
    test('nothing watched means nothing claimable', () {
      final board = buildBoard(
        snapshots: const <MissionScope, WatchSnapshot>{},
        claimedKeys: const <String>{},
        now: monday,
      );

      expect(board.statuses.length, kMissions.length);
      expect(board.claimableCount, 0);
      expect(board.claimableCoins, 0);
    });

    test('a finished mission becomes claimable and is counted once', () {
      final board = buildBoard(
        snapshots: <MissionScope, WatchSnapshot>{
          MissionScope.daily:
              const WatchSnapshot(peakEpisodes: 1, episodeIds: ['ep-1']),
        },
        claimedKeys: const <String>{},
        now: monday,
      );

      final peak = board.statuses.firstWhere((s) => s.def.id == 'd_peak');
      expect(peak.claimable, isTrue);
      expect(board.claimableCoins, greaterThanOrEqualTo(peak.def.coins));
      expect(
          board.statuses.where((s) => s.def.id == 'd_peak').length, 1);
    });

    test('an already paid mission is complete but not claimable', () {
      final d = def('d_peak');
      final key = claimKeyFor(d, monday);
      final board = buildBoard(
        snapshots: <MissionScope, WatchSnapshot>{
          MissionScope.daily: const WatchSnapshot(peakEpisodes: 1),
        },
        claimedKeys: <String>{key},
        now: monday,
      );

      final peak = board.statuses.firstWhere((s) => s.def.id == 'd_peak');
      expect(peak.complete, isTrue);
      expect(peak.claimed, isTrue);
      expect(peak.claimable, isFalse);
      expect(
          board.statuses
              .where((s) => s.def.id == 'd_peak' && s.claimable)
              .isEmpty,
          isTrue);
    });

    test('the claim key rolls over, so last period cannot block this one', () {
      final d = def('d_peak');
      final lastPeriod = buildBoard(
        snapshots: <MissionScope, WatchSnapshot>{
          MissionScope.daily: const WatchSnapshot(peakEpisodes: 1),
        },
        claimedKeys: <String>{claimKeyFor(d, lateNight)},
        now: afterMidnight,
      );

      final peak =
          lastPeriod.statuses.firstWhere((s) => s.def.id == 'd_peak');
      expect(peak.claimable, isTrue);
    });
  });

  group('claim guards', () {
    test('a mission already in the journal is refused', () async {
      final status = statusOf('d_peak', progress: 1);
      SharedPreferences.setMockInitialValues(<String, Object>{
        'missions_claims_v1': jsonEncode(<String, dynamic>{
          status.claimKey: <String, dynamic>{'coins': 8, 'at': dayKey(monday)},
        }),
      });

      final result = await MissionService.instance.claim(status, at: monday);

      expect(result.paid, isFalse);
      expect(result.message, 'Already claimed.');
      expect(result.coins, 0);
    });

    test('an unfinished mission is refused before any request', () async {
      final status = statusOf('d_peak', progress: 0);

      final result = await MissionService.instance.claim(status, at: monday);

      expect(result.paid, isFalse);
      expect(result.message, 'Not finished yet.');
      expect(await MissionService.instance.coinsEarnedToday(at: monday), 0);
    });

    test('a claim pays once through the ledger and is then refused', () async {
      final status = statusOf('d_peak', progress: 1);

      // The bundled offline mock serves POST /missions/claim (mock_api.dart),
      // so this exercises the paid path end to end in the harness.
      final result = await MissionService.instance.claim(status, at: monday);

      expect(result.paid, isTrue);
      expect(result.coins, greaterThan(0));
      expect(await MissionService.instance.coinsEarnedToday(at: monday),
          result.coins);

      // The journal refuses a second tap for the same period.
      final again = await MissionService.instance.claim(status, at: monday);
      expect(again.paid, isFalse);
      expect(again.message, 'Already claimed.');
      expect(await MissionService.instance.coinsEarnedToday(at: monday),
          result.coins);
    });

    test('the board stops offering a mission once it is paid', () async {
      // A different period from the previous test: the offline mock keeps its
      // own server-side claim ledger for the whole file, so reusing the same
      // claim key would be refused as a duplicate before the board is read.
      final tuesday = DateTime(2026, 12, 8, 10, 0);
      final status = statusOf('d_peak', progress: 1, at: tuesday);
      expect(status.claimable, isTrue);

      final result = await MissionService.instance.claim(status, at: tuesday);
      expect(result.paid, isTrue);

      final board = await MissionService.instance.board(at: tuesday);
      final peak = board.statuses.firstWhere((s) => s.def.id == 'd_peak');
      expect(peak.claimed, isTrue);
      expect(peak.claimable, isFalse);
    });
  });
}
