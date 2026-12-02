import 'package:drama_now/core/hero_config.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/core/app_knobs.dart';
import 'package:drama_now/services/api/mock_api.dart';

/// End-to-end coin economy: every earn path must credit the one balance, every
/// sink must debit it, and the vault the UI reads must agree with the ledger.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every earn path credits and every spend path debits one balance',
      () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();

    int bal() =>
        (m.respond('GET', '/me/coins', {})!['data']['balance'] as num).toInt();
    Map rewards() => m.respond('GET', '/rewards', {})!['data'] as Map;
    Map post(String p, [Map<String, dynamic> d = const {}]) =>
        m.respond('POST', p, {}, d)!['data'] as Map;

    // The vault the header reads and the rewards screen agree from the start.
    expect(bal(), AppKnobs.startingCoins);
    expect(rewards()['coinBalance'], bal());

    // 1. daily check-in
    final ci = post('/rewards/checkin');
    expect(ci['success'], isNot(false));
    expect(ci['coins'], greaterThan(0));
    expect(bal(), ci['balance']);
    // second claim same day pays nothing
    expect(post('/rewards/checkin')['coins'], 0);

    // 2. rewarded ad
    final before = bal();
    final ad = post('/rewards/ad', {'amount': 5});
    expect(ad['success'], true);
    expect(ad['coins'], 5);
    expect(bal(), before + 5);

    // 3. starter task, one shot
    final t1 = post('/rewards/tasks/connect_email/complete');
    expect(t1['success'], true);
    expect(bal(), greaterThan(ad['balance'] as int));
    expect(post('/rewards/tasks/connect_email/complete')['success'], false);
    final afterTask = bal();

    // 4. lantern
    final lantern = post('/rewards/lantern');
    expect(lantern['success'], true);
    expect(bal(), afterTask + 1);

    // 5. wheel: free spins first, then a paid spin that debits
    final w0 = post('/rewards/wheel/spin');
    expect(w0['success'], true);
    expect(w0['spinsLeft'], 2);
    post('/rewards/wheel/spin');
    post('/rewards/wheel/spin');
    expect(rewards()['wheel']['spinsLeft'], 0);
    final balBeforePaid = bal();
    final w3 = post('/rewards/wheel/spin');
    expect(w3['success'], true);
    expect(w3['paidSpin'], true);
    // balance = previous - 20 + prize
    expect(bal(), balBeforePaid - 20 + (w3['coins'] as int));

    // 6. watch time + watch missions from real playback
    final sid = ((m.respond('GET', '/home', {})!['data']['sections'] as List)
        .firstWhere((s) => (s as Map)['slug'] == 'all-dramas')['series'] as List)
        .first['id'] as String;
    for (var ep = 1; ep <= 4; ep++) {
      for (var p = 50; p <= 300; p += 50) {
        post('/me/watch-history', {
          'seriesId': sid,
          'episodeId': '$sid-ep$ep',
          'episodeNumber': ep,
          'positionSeconds': p,
          'durationSeconds': 300,
        });
      }
    }
    final rw = rewards();
    expect(rw['watchTime']['claimableCoins'], greaterThan(0));
    expect(rw['watchTime']['minutesToday'], greaterThanOrEqualTo(15));
    final balBeforeWatch = bal();
    final wt = post('/rewards/watch-time/claim');
    expect(wt['success'], true);
    expect(bal(), balBeforeWatch + (wt['coins'] as int));
    expect(post('/rewards/watch-time/claim')['success'], false);

    // 7. daily missions now show progress and pay once
    final missions = rewards()['missions'] as List;
    final watch15 =
        missions.firstWhere((x) => (x as Map)['slug'] == 'watch_15_minutes');
    expect(watch15['completed'], true);
    final balBeforeMission = bal();
    final mc = post('/rewards/missions/watch_15_minutes/claim');
    expect(mc['success'], true);
    expect(bal(), balBeforeMission + (mc['coins'] as int));
    expect(post('/rewards/missions/watch_15_minutes/claim')['success'], false);

    // like + share missions move with real taps
    for (var i = 1; i <= 3; i++) {
      post('/series/series-lib-$i/like', {'like': true});
    }
    post('/content/share', {'seriesId': sid});
    final m2 = rewards()['missions'] as List;
    expect(
        m2.firstWhere((x) => (x as Map)['slug'] == 'like_3_series')['completed'],
        true);
    expect(
        m2.firstWhere((x) => (x as Map)['slug'] == 'share_1_series')['completed'],
        true);
    expect(post('/rewards/missions/like_3_series/claim')['success'], true);
    expect(post('/rewards/missions/share_1_series/claim')['success'], true);

    // 8. chests stay locked until the streak reaches them
    expect(post('/rewards/chests/chest_20/claim')['success'], false);

    // 9. referral pays once
    final balBeforeRef = bal();
    final ref = post('/auth/referral', {'code': 'FRIEND123'});
    expect(ref['success'], true);
    expect(bal(), balBeforeRef + (ref['coins'] as int));
    expect(post('/auth/referral', {'code': 'OTHER'})['success'], false);

    // 10. spend: later episodes are locked, cost coins, and stay unlocked
    final eps = m.respond('GET', '/series/$sid/episodes', {})!['data']
        ['episodes'] as List;
    expect(eps[0]['isUnlocked'], true);
    expect(eps[0]['coinCost'], 0);
    final ep4 = eps[3] as Map;
    final ep5 = eps[4] as Map;
    expect(ep5['isUnlocked'], false);
    expect(ep5['coinCost'], greaterThan(0));
    expect(ep5['coinCost'], HeroConfig.episodePrice(5, eps.length));

    // strict order: episode 5 cannot be bought before episode 4, even with coins
    final blocked = post('/episodes/${ep5['id']}/unlock');
    expect(blocked['success'], false);
    expect(blocked['code'], 'PREVIOUS_LOCKED');
    expect(blocked['needEpisode'], 4);
    final b4 = bal();
    expect(post('/episodes/${ep4['id']}/unlock')['success'], true);
    expect(bal(), b4 - (ep4['coinCost'] as int));

    final balBeforeUnlock = bal();
    final u = post('/episodes/${ep5['id']}/unlock');
    expect(u['success'], true);
    expect(bal(), balBeforeUnlock - (ep5['coinCost'] as int));
    final eps2 = m.respond('GET', '/series/$sid/episodes', {})!['data']
        ['episodes'] as List;
    expect((eps2[4] as Map)['isUnlocked'], true);
    // unlocking again is a no-op, not a second charge
    final balAfter = bal();
    final u2 = post('/episodes/${ep5['id']}/unlock');
    expect(u2['alreadyUnlocked'], true);
    expect(bal(), balAfter);

    // 11. insufficient coins is a real, typed refusal with no debit
    var guard = 0;
    while (bal() >= 60 && guard < 60) {
      final n = 6 + guard;
      post('/episodes/$sid-ep$n/unlock');
      guard++;
    }
    // drain to below the next price, then try the next episode in order
    var next = 6 + guard;
    while (bal() >= HeroConfig.episodePrice(next, eps.length) && guard < 80) {
      post('/episodes/$sid-ep$next/unlock');
      guard++;
      next = 6 + guard;
    }
    final broke = bal();
    final denied = post('/episodes/$sid-ep$next/unlock');
    expect(denied['success'], false);
    expect(denied['code'], 'INSUFFICIENT_COINS');
    expect(bal(), broke);

    // 12. the wallet history matches the balance
    final tx = m.respond('GET', '/me/transactions', {'limit': 200})!['data']
        ['items'] as List;
    expect(tx, isNotEmpty);
    expect((tx.first as Map)['balanceAfter'], bal());
    final credits = tx
        .where((t) => ((t as Map)['amount'] as num) > 0)
        .fold<int>(0, (a, t) => a + ((t as Map)['amount'] as num).toInt());
    final debits = tx
        .where((t) => ((t as Map)['amount'] as num) < 0)
        .fold<int>(0, (a, t) => a + ((t as Map)['amount'] as num).toInt());
    expect(credits + debits, bal());
  });
}
