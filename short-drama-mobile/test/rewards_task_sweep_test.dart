// The starter block pays only for what the bundled library can check.
//
// The owner's report was that the tasks above the wheel paid the full coins
// without him doing the conditions. The rule now: a task whose condition the
// bundle can verify from its own state is offered and its claim checks that
// state; a task whose condition nothing here can check, or whose target the
// bundle's own catalogue can never reach, is not offered and pays nothing.
// This file walks every task the bundle serves and holds it to that rule, so a
// new task cannot be added with a condition that is only a word.

import 'package:drama_now/services/api/mock_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await MockApi.instance.ensureLoaded();
  });

  Map send(String method, String path, [Map<String, dynamic> body = const {}]) =>
      MockApi.instance.respond(method, path, const {}, body)!['data'] as Map;

  List<Map> tasks() {
    final r = MockApi.instance.respond('GET', '/rewards', const {});
    return ((r!['data'] as Map)['tasks'] as List).cast<Map>();
  }

  Map task(String slug) =>
      tasks().firstWhere((t) => '${t['slug']}' == slug, orElse: () => {});

  test('the tasks the bundle cannot check are not offered', () {
    final slugs = [for (final t in tasks()) '${t['slug']}'];
    // The rate task is proven by a row the server writes when the store
    // listing opens. The email task needs a real account, and the offline
    // library only ever holds the demo guest.
    expect(slugs, isNot(contains('rate_app')));
    expect(slugs, isNot(contains('connect_email')));
    // The bundle holds four series and ten episodes, so a target of five
    // series or twenty-five episodes can never be reached.
    expect(slugs, isNot(contains('series_collect_5')));
    expect(slugs, isNot(contains('series_watch_25')));
    // Everything the bundle can check stays on the board.
    expect(slugs, contains('invite_friend'));
    expect(slugs, contains('enable_notifications'));
    expect(slugs, contains('series_watch_3'));
    expect(slugs, contains('series_watch_10'));
  });

  test('the tasks it cannot check pay nothing when asked anyway', () {
    for (final slug in [
      'rate_app',
      'connect_email',
      'series_collect_5',
      'series_watch_25',
    ]) {
      final r = send('POST', '/rewards/tasks/$slug/complete');
      expect(r['success'], isFalse, reason: '$slug paid without its condition');
      expect((r['coins'] as num).toInt(), 0);
    }
  });

  test('the share task pays after a share, not before', () {
    expect(send('POST', '/rewards/tasks/invite_friend/complete')['success'],
        isFalse, reason: 'the share task paid with nothing shared');
    // An invented series id is not a share of anything the app can show.
    send('POST', '/content/share', {'seriesId': 'no-such-series'});
    expect(send('POST', '/rewards/tasks/invite_friend/complete')['success'],
        isFalse, reason: 'a share of a series that does not exist paid');
    send('POST', '/content/share', {'seriesId': 'trial-wolf-king-twins'});
    final paid = send('POST', '/rewards/tasks/invite_friend/complete');
    expect(paid['success'], isTrue);
    expect((paid['coins'] as num).toInt(), greaterThan(0));
    expect(send('POST', '/rewards/tasks/invite_friend/complete')['success'],
        isFalse, reason: 'a one-shot task paid twice');
  });

  test('the notifications task pays after the app writes the setting', () {
    // The bundled user starts with notifications on, so the setting alone
    // cannot be the evidence: only the app's own write counts.
    expect(
        send('POST', '/rewards/tasks/enable_notifications/complete')['success'],
        isFalse,
        reason: 'the notifications task paid without the app writing anything');
    send('PATCH', '/auth/me', {'notificationsEnabled': true});
    final paid = send('POST', '/rewards/tasks/enable_notifications/complete');
    expect(paid['success'], isTrue);
    expect((paid['coins'] as num).toInt(), greaterThan(0));
  });

  test('a watch milestone counts the episodes actually watched', () {
    expect(task('series_watch_3')['progress'], 0);
    expect(task('series_watch_3')['completed'], isFalse);
    expect(send('POST', '/rewards/tasks/series_watch_3/complete')['success'],
        isFalse, reason: 'a milestone paid before the episodes were watched');

    for (var i = 1; i <= 3; i++) {
      send('POST', '/me/watch-history', {
        'seriesId': 'trial-wolf-king-twins',
        'episodeId': 'trial-wolf-king-twins-ep$i',
        'episodeNumber': i,
        'positionSeconds': 600,
        'durationSeconds': 600,
        'completed': true,
      });
    }
    expect(task('series_watch_3')['progress'], 3);
    final paid = send('POST', '/rewards/tasks/series_watch_3/complete');
    expect(paid['success'], isTrue);
    expect((paid['coins'] as num).toInt(), greaterThan(0));
    // Ten episodes is still out of reach after three.
    expect(send('POST', '/rewards/tasks/series_watch_10/complete')['success'],
        isFalse);
  });

  test('an invented episode id does not count toward a watch milestone', () {
    for (var i = 1; i <= 3; i++) {
      send('POST', '/me/watch-history', {
        'seriesId': 'trial-wolf-king-twins',
        'episodeId': 'trial-wolf-king-twins-ep$i',
        'episodeNumber': i,
      });
    }
    // The series has three episodes; a fourth id is not an episode it holds.
    send('POST', '/me/watch-history', {
      'seriesId': 'trial-wolf-king-twins',
      'episodeId': 'trial-wolf-king-twins-ep99',
      'episodeNumber': 99,
    });
    expect((task('series_watch_3')['progress'] as num).toInt(), 3,
        reason: 'an episode the catalogue does not hold was counted');
  });

  test('a board mission pays its catalogue amount, never the amount asked for',
      () {
    final r = send('POST', '/rewards/missions/d_min20/claim',
        {'key': 'anything', 'coins': 60, 'period': 'x', 'daily': true});
    final paid = (r['coins'] as num).toInt();
    expect(paid, greaterThan(0));
    expect(paid, lessThanOrEqualTo(12),
        reason: 'the claim paid the amount the request named');
  });

  test('a board mission cannot be claimed twice in one period', () {
    send('POST', '/rewards/missions/d_peak/claim',
        {'key': 'k1', 'coins': 8, 'period': '2026-12-06'});
    final again = send('POST', '/rewards/missions/d_peak/claim',
        {'key': 'k2', 'coins': 8, 'period': '2026-12-06'});
    expect(again['success'], isFalse);
    expect((again['coins'] as num).toInt(), 0);
  });

  test('a mission the catalogue does not hold pays nothing', () {
    final r = send('POST', '/rewards/missions/made_up_mission/claim',
        {'key': 'anything', 'coins': 60, 'period': 'x'});
    expect(r['success'], isFalse);
    expect((r['coins'] as num).toInt(), 0);
  });
}
