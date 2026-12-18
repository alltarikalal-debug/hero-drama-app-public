import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/services/api/mock_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // The demo payload used to carry five invented brands so the strip had
  // something to draw. Those names and logos were never bought, and a build
  // that ships them shows a viewer a brand nobody paid for, so the payload
  // now carries none and this asserts the empty contract. Parsing a real
  // sponsor is still covered above.
  test('the offline payload carries no sponsors in any placement', () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();
    for (final a in ['home', 'series', 'player', 'overlay', 'promo']) {
      final r = m.respond('GET', '/sponsors', {'area': a, 'episodeNumber': '2'})!['data']['sponsors'] as List;
      expect(r, isEmpty, reason: a);
    }
  });
}
