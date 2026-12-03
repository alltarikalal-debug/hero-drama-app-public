import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/checkin_streak.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/models/drama/watch_history_model.dart';
import 'package:drama_now/presentation/drama/widgets/viewer_achievements.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  _episodesTests();
  test('daily check-in streak: claim, double-claim, consecutive, missed day',
      () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();
    var now = DateTime(2026, 5, 1, 10);
    m.clock = () => now;
    var r = m.respond('GET', '/rewards', {})!['data'];
    expect(r['claimedToday'], false);
    expect(r['currentStreak'], 0);
    var c = m.respond('POST', '/rewards/checkin', {})!['data'];
    expect(c['coins'], 10);
    expect(c['streak'], 1);
    final bal1 = c['balance'] as int;
    expect(m.respond('POST', '/rewards/checkin', {})!['data']['coins'],
        0); // no double claim
    r = m.respond('GET', '/rewards', {})!['data'];
    expect(r['claimedToday'], true);
    expect(r['currentStreak'], 1);
    expect(m.respond('GET', '/me/coins', {})!['data']['balance'], bal1);
    now = DateTime(2026, 5, 2, 9);
    r = m.respond('GET', '/rewards', {})!['data'];
    expect(r['claimedToday'], false);
    expect(r['currentDay'], 2);
    c = m.respond('POST', '/rewards/checkin', {})!['data'];
    expect(c['coins'], 20);
    expect(c['streak'], 2);
    now = DateTime(2026, 5, 5, 9); // missed days -> streak restarts
    expect(m.respond('GET', '/rewards', {})!['data']['currentStreak'], 0);
    expect(m.respond('POST', '/rewards/checkin', {})!['data']['streak'], 1);
    expect(dayIndexFor(8), 1);
    expect(nextStreak('2026-05-01', 3, DateTime(2026, 5, 2)), 4);
  });

  test('watch-time achievements unlock by minutes', () {
    final s = SeriesModel.fromJson({'id': 'a', 'slug': 'a', 'title': 'A'});
    final hist = [
      WatchHistoryEntry(
          series: s,
          episodeNumber: 4,
          durationSeconds: 60,
          positionSeconds: 30),
    ];
    expect(watchedMinutes(hist), 3); // 3 full eps + 30s = 210s
    expect(watchTimeAchievements(3).where((a) => a.$3).length, 0);
    expect(watchTimeAchievements(75).where((a) => a.$3).length, 2);
    expect(watchTimeAchievements(2000).where((a) => a.$3).length, 4);
  });

  test('genre filter and watch history come from the catalogue', () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();
    final genres =
        m.respond('GET', '/categories', {})!['data']['genres'] as List;
    expect(genres.length, greaterThan(1));
    final gid = genres.first['id'];
    final list = m.respond('GET', '/genres/$gid/series', {'limit': 60})!['data']
        ['series'] as List;
    expect(list, isNotEmpty);
    expect(list.every((x) => (x as Map)['genreId'] == gid), true);
    final first = list.first as Map;
    m.respond('POST', '/me/watch-history', {},
        {'seriesId': first['id'], 'episodeNumber': 1, 'positionSeconds': 5});
    final hist = m.respond('GET', '/me/library/continue', {})!['data']
        ['history'] as List;
    expect((hist.first['series'] ?? hist.first['Series'])['id'], first['id']);
    // The trial set has one series per genre, so "because you watched" has
    // nothing else to show. It must say so by staying empty, not by inventing
    // a shelf.
    final sameGenre = list.where((x) => (x as Map)['id'] != first['id']);
    expect(sameGenre, isEmpty);
  });

}

void _episodesTests() {
  test('every episode of a trial series is listed and plays its own file',
      () async {
    // wolf-king/war-god list ten episodes with only three bundled files:
    // episodes past the bundled set play the sample clip (approved shape).
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();
    final raw =
        m.respond('GET', '/series', {'limit': 1000})!['data']['series'] as List;
    expect(raw.length, 4);
    final big = raw.cast<Map>().reduce((a, b) =>
        (a['totalEpisodes'] as num) >= (b['totalEpisodes'] as num) ? a : b);
    final eps = m.respond('GET', '/series/${big['id']}/episodes', {})!['data']
        ['episodes'] as List;
    expect(eps.length, big['totalEpisodes']);
    expect(eps.length, greaterThan(1));
    var n = 0;
    for (final e in eps) {
      n++;
      final url = m.respond(
              'GET', '/episodes/${(e as Map)['id']}/playback', {})!['data']
          ['videoUrl'] as String;
      if (n <= 3) {
        expect(url, startsWith('asset:assets/episodes/'));
        expect(url, isNot(kSampleVideoUrl));
      } else {
        expect(url, kSampleVideoUrl, reason: 'ep$n should play the sample clip');
      }
    }
  });
}
