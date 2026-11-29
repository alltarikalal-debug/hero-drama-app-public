import 'package:flutter_test/flutter_test.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/models/drama/series_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('offline library serves 1000 series, home, detail, playback', () async {
    final m = MockApi.instance;
    await m.ensureLoaded();
    final home = m.respond('GET', '/home', {})!['data']['sections'] as List;
    expect(home.length, 8);
    final all = home.firstWhere((s) => s['slug'] == 'all-dramas')['series'] as List;
    expect(all.length, 1000);
    expect(SeriesModel.fromJson(Map<String, dynamic>.from(all.first as Map)).title.isNotEmpty, true);
    final d = m.respond('GET', '/series/series-lib-5', {})!['data'];
    expect(d['series']['id'], 'series-lib-5');
    final eps = m.respond('GET', '/series/series-lib-5/episodes', {})!['data']['episodes'] as List;
    expect(eps.length, 1);
    final pb = m.respond('GET', '/episodes/series-lib-5-ep1/playback', {})!['data'];
    expect(pb['videoUrl'], kSampleVideoUrl);
    expect(m.respond('POST', '/auth/firebase', {})!['data']['tokens']['accessToken'], isNotEmpty);
    expect(m.respond('GET', '/auth/me', {})!['data']['user'], isNotNull);
    expect((m.respond('GET', '/search', {'q': '岁岁'})!['data']['series'] as List).isNotEmpty, true);
  });
}
