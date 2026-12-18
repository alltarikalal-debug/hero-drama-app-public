// INST-10 Wave 1, batch 2: Missions.
//
// The missions page lists what can be earned today and asks the wallet for the
// coins when a mission is done. These tests pin the list the app is given and
// the one rule the wallet must never break: a mission that is not finished, or
// does not exist, pays nothing.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/drama/drama_service.dart';
import 'package:drama_now/services/missions/mission_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final service = DramaService.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await MockApi.instance.ensureLoaded();
  });

  Future<int> balance() async => (await service.fetchCoinBalance()).requireValue;

  group('the list', () {
    test('every mission has a slug, a title and a coin value', () async {
      final state = (await service.fetchRewardsState()).requireValue;
      expect(state.missions, isNotEmpty);
      for (final m in state.missions) {
        expect(m.slug, isNotEmpty);
        expect(m.title, isNotEmpty);
        expect(m.coins, greaterThan(0), reason: '${m.slug} pays nothing');
      }
      expect(state.missions.map((m) => m.slug).toSet().length,
          state.missions.length,
          reason: 'two missions share a slug');
    });

    test('the board offers a full set of daily missions with targets',
        () async {
      final board = await MissionService.instance.board();
      expect(board.daily, isNotEmpty);
      expect(board.daily.every((s) => s.def.id.isNotEmpty), isTrue);
      expect(board.daily.every((s) => s.def.target > 0), isTrue,
          reason: 'a mission with no target can never be finished');
      expect(board.daily.every((s) => s.progress == 0), isTrue,
          reason: 'nothing was done, so nothing should show progress');
      expect(board.daily.every((s) => !s.claimable), isTrue);
      expect(board.claimableCoins, 0);
      expect(board.dailyDone, 0);
    });
  });

  group('a claim', () {
    test('an unfinished mission pays nothing and leaves the wallet alone',
        () async {
      final state = (await service.fetchRewardsState()).requireValue;
      final mission = state.missions.first;
      final before = await balance();
      final paid = await service.claimMission(mission.slug);
      expect(paid.valueOrNull, isNull,
          reason: '${mission.slug} paid before it was finished');
      expect(await balance(), before);
    });

    test('an unknown mission pays nothing', () async {
      final before = await balance();
      final paid = await service.claimMission('no-such-mission');
      expect(paid.valueOrNull, isNull);
      expect(await balance(), before);
    });
  });

  group('the board with nothing done', () {
    test('reports zero progress, zero earned and a full count', () async {
      final missions = MissionService.instance;
      final summary = await missions.summary();
      expect(summary.done, 0);
      expect(summary.coins, 0);
      expect(summary.total, greaterThan(0));
      expect(await missions.coinsEarnedToday(), 0);
    });
  });
}
