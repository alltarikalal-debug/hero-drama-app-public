// Sequential unlocking has to actually refuse.
//
// The dashboard setting unlock.sequential says episode n needs episode n-1
// first. The mock enforces it in the unlock route (mock_api.dart, the
// PREVIOUS_LOCKED branch) and the player reads the code back. Nothing pinned
// the refusal, so a route that quietly stopped checking would still have shown
// a green suite.
//
// The positive half matters as much as the refusal: a route that refused every
// unlock would pass a refusal-only test. So this unlocks the prerequisite and
// expects the same request to succeed.
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/services/api/mock_api.dart';

Map<String, dynamic> _data(Map<String, dynamic>? r) =>
    (r?['data'] as Map<String, dynamic>?) ?? const {};

int _balance() => (_data(MockApi.instance.respond('GET', '/me/coins', {})!)[
        'balance'] as num?)
    ?.toInt() ??
    0;

Map<String, dynamic> _unlock(String epId) => _data(MockApi.instance
    .respond('POST', '/episodes/$epId/unlock', {}, {})!);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async => MockApi.instance.ensureLoaded());

  test('unlocking out of order is refused, and only for that reason',
      () async {
    expect(HeroConfig.sequentialUnlock, isTrue,
        reason: 'the setting is off, so there is no refusal to test');
    final free = HeroConfig.freeEpisodes;

    // Any series works: the unlock route prices and gates by episode number,
    // not by how long the series is, so the two episodes this test needs do not
    // have to exist in the catalogue payload.
    final payload = _data(MockApi.instance.respond('GET', '/series', {}));
    final series = payload['series'] as List? ?? const [];
    expect(series, isNotEmpty, reason: 'the mock library loaded no series');
    final sid = (series.first as Map)['id'] as String;
    expect(sid, isNotEmpty);
    final total = HeroConfig.freeEpisodes + 2;

    // Episode free+2 needs free+1 first; make sure free+1 is not already owned.
    final target = '$sid-ep${free + 2}';
    final prerequisite = '$sid-ep${free + 1}';

    final before = _balance();
    final refused = _unlock(target);

    expect(refused['success'], isFalse,
        reason: 'episode ${free + 2} unlocked while ${free + 1} was locked');
    expect(refused['code'], 'PREVIOUS_LOCKED');
    expect(refused['needEpisode'], free + 1,
        reason: 'the refusal must name the episode that is actually missing');
    expect(_balance(), before,
        reason: 'a refused unlock spent coins');

    // Positive control: with the prerequisite owned, the same call goes through
    // (or at worst stops for coins, never for the sequence).
    final pPre = HeroConfig.episodePrice(free + 1, total);
    final pTarget = HeroConfig.episodePrice(free + 2, total);
    if (_balance() < pPre + pTarget) {
      // One check-in is the mock's own top-up route; enough for two unlocks.
      MockApi.instance.respond('POST', '/rewards/checkin', {}, {});
    }
    expect(_balance(), greaterThanOrEqualTo(pPre + pTarget),
        reason: 'the test cannot afford the two unlocks, so the positive '
            'control below would pass for the wrong reason');

    final okPre = _unlock(prerequisite);
    expect(okPre['success'], isTrue,
        reason: 'the prerequisite itself would not unlock: ${okPre['code']}');
    final okTarget = _unlock(target);
    expect(okTarget['success'], isTrue,
        reason: 'still refused after the prerequisite was owned: '
            '${okTarget['code']}');
    expect(okTarget['isUnlocked'], isTrue);
  });
}
