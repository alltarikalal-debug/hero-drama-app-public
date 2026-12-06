// The rate task is the one starter task whose condition leaves a trace the
// app writes to the server: opening the store listing posts to
// /rewards/tasks/rate_app/evidence and the claim reads that row back.
//
// A build served by the bundled library has no evidence store and no route to
// write one, so offering the task there is offering five coins for a tap. The
// owner reported exactly that - the starter block above the wheel paid the
// full coins without the action - and the honest fix is that the task is not
// offered where its condition cannot be recorded, rather than offered and
// paid blind.

import 'package:drama_now/services/api/mock_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await MockApi.instance.ensureLoaded();
  });

  List<String> starterSlugs() {
    final r = MockApi.instance.respond('GET', '/rewards', const {});
    final data = r!['data'] as Map;
    return [
      for (final t in (data['tasks'] as List)) '${(t as Map)['slug']}',
    ];
  }

  int balance() {
    final r = MockApi.instance.respond('GET', '/me/coins', const {});
    return ((r!['data'] as Map)['balance'] as num).toInt();
  }

  test('the bundle does not offer the task whose condition it cannot record',
      () {
    final slugs = starterSlugs();
    expect(slugs, isNot(contains('rate_app')),
        reason: 'the rate task pays on a tap where no evidence can be written');
    // The tasks it can prove stay: a share is recorded and the app writes the
    // notifications setting itself.
    expect(slugs, contains('invite_friend'));
    expect(slugs, contains('enable_notifications'));
  });

  test('a claim for the rate task pays nothing', () async {
    final before = balance();
    final r = MockApi.instance
        .respond('POST', '/rewards/tasks/rate_app/complete', const {});
    final data = r!['data'] as Map;
    expect(data['success'], isFalse,
        reason: 'the rate task paid a claim with no evidence behind it');
    expect((data['coins'] as num).toInt(), 0);
    expect(balance(), before, reason: 'the wallet moved on an unproven claim');
  });
}
