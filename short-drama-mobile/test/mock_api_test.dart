import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/models/drama/series_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  _scoreTests();
  test('offline library serves the trial set, home, detail, playback',
      () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();
    final home = m.respond('GET', '/home', {})!['data']['sections'] as List;
    expect(home.length, 4); // the shelves the trial can actually fill
    final all =
        home.firstWhere((s) => s['slug'] == 'all-dramas')['series'] as List;
    expect(all.length, 4);
    expect(
        SeriesModel.fromJson(Map<String, dynamic>.from(all.first as Map))
            .title
            .isNotEmpty,
        true);
    final d = m.respond('GET', '/series/trial-wolf-king-twins', {})!['data'];
    expect(d['series']['id'], 'trial-wolf-king-twins');
    final eps = m.respond('GET', '/series/trial-wolf-king-twins/episodes',
        {})!['data']['episodes'] as List;
    expect(eps.length, greaterThan(1));
    final pb = m.respond(
        'GET', '/episodes/trial-wolf-king-twins-ep1/playback', {})!['data'];
    expect(pb['videoUrl'], 'asset:assets/episodes/wolf-king-twins_ep01.mp4');
    expect(
        m.respond('GET', '/episodes/trial-wolf-king-twins-ep1/playback', {})!
            ['data']['captionLanguages'],
        // The list is derived from the tracks that actually load, so it
        // changes with the bundled files rather than with a fixed pair. Arabic
        // is shipped again (assets/mock/subs/*_ar.vtt, ten files), so the
        // episode offers all three. This assertion went stale when Arabic came
        // back and nothing ran this file; the gate caught it.
        ['ar', 'en', 'zh']);
    m.respond('POST', '/series/trial-wolf-king-twins/favorite', {},
        {'add': true});
    expect(
        (m.respond('GET', '/me/library/my-list', {})!['data']['series'] as List)
            .length,
        1);
    m.respond('POST', '/me/watch-history', {}, {
      'seriesId': 'trial-wolf-king-twins',
      'episodeNumber': 2,
      'positionSeconds': 10
    });
    expect(
        (m.respond('GET', '/me/library/continue', {})!['data']['history']
                as List)
            .length,
        1);
    m.respond(
        'POST', '/series/trial-wolf-king-twins/comments', {}, {'body': 'hi'});
    expect(
        (m.respond('GET', '/series/trial-wolf-king-twins/comments', {})!['data']
                ['items'] as List)
            .length,
        1);
    // An id the catalogue does not hold is a miss, not an invented entry.
    expect(m.respond('GET', '/series/series-lib-5', {}), isNull);
    // There is no app-wide fallback track any more: a catalogue episode with
    // no uploaded file resolves to nothing in either language, and a bundled
    // trial episode still resolves to its own cues.
    expect(m.vttForEpisode('series-lib-5-ep1', 'en'), isNull);
    expect(m.vttForEpisode('series-lib-5-ep1', 'ar'), isNull);
    expect(m.vttForEpisode('trial-war-god-ep1', 'en'), startsWith('WEBVTT'));
    expect(
        m.respond('POST', '/auth/firebase', {})!['data']['tokens']
            ['accessToken'],
        isNotEmpty);
    expect(m.respond('GET', '/auth/me', {})!['data']['user'], isNotNull);
    expect(
        (m.respond('GET', '/search', {'q': 'Wolf'})!['data']['series'] as List)
            .isNotEmpty,
        true);
    // The Chinese title is searchable too.
    expect(
        (m.respond('GET', '/search', {'q': '福宝'})!['data']['series'] as List)
            .isNotEmpty,
        true);
  });
}

void _scoreTests() {
  test('a fast honest Match-3 run (700 points in 20 s) is accepted and pays', () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();
    final r = m.respond('POST', '/games/match3/score', {},
        {'score': 700, 'durationMs': 20000})!['data'];
    expect(r['success'], true);
    expect(r['coins'], greaterThan(0));
  });
}
