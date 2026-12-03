import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/models/drama/sponsor_model.dart';
import 'package:drama_now/services/api/mock_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('offline sponsors exist for home, player and 3s overlay', () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();
    for (final a in ['home', 'series', 'player', 'overlay', 'promo']) {
      final r = m.respond('GET', '/sponsors', {'area': a, 'episodeNumber': '2'})!['data']['sponsors'] as List;
      expect(r, isNotEmpty, reason: a);
      final s = SponsorModel.fromJson(Map<String, dynamic>.from(r.first));
      expect(s.launchUri, isNotNull);
      expect(s.logoUrl!.startsWith('asset:'), isTrue);
    }
  });
}
