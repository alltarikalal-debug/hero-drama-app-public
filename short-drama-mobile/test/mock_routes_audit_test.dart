import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/services/api/mock_api.dart';

/// Every endpoint the app calls must be answered offline, otherwise the button
/// behind it shows a red error. This is the offline-mode route audit.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final routes = <List<String>>[
    ['GET', '/config'], ['GET', '/sponsors'], ['GET', '/legal'], ['GET', '/image-ads'], ['GET', '/categories'], ['GET', '/home'], ['GET', '/for-you'],
    ['GET', '/shorts'], ['GET', '/notifications'], ['POST', '/notifications/read'], ['GET', '/me/coins'],
    ['GET', '/rewards'], ['POST', '/rewards/checkin'], ['POST', '/rewards/wheel/spin'], ['POST', '/rewards/wheel/settle'],
    ['POST', '/rewards/watch-time/claim'], ['POST', '/rewards/tasks/x/complete'],
    ['POST', '/rewards/missions/x/claim'], ['POST', '/rewards/chests/x/claim'], ['POST', '/rewards/ad'],
    ['POST', '/rewards/ad/session'],
    ['GET', '/me/library/my-list'], ['GET', '/me/library/history'], ['DELETE', '/me/library/history/series/s1'],
    ['POST', '/me/watch-history'], ['GET', '/user/orders'], ['GET', '/auth/me'], ['PATCH', '/auth/me'],
    ['POST', '/auth/referral'], ['DELETE', '/auth/account'], ['POST', '/content/view'], ['POST', '/content/share'],
    ['GET', '/series/SID'], ['GET', '/series/SID/episodes'], ['GET', '/series/SID/comments'],
    ['POST', '/series/SID/comments'], ['POST', '/series/SID/rate'], ['GET', '/series/SID/my-rating'],
    ['POST', '/episodes/SID-ep1/unlock'], ['DELETE', '/comments/c1'],
  ];
  test('offline mock answers every route the app calls', () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();
    final home = m.respond('GET', '/home', {})!['data'];
    final sid = home['sections'][0]['series'][0]['id'] as String;
    final missing = <String>[];
    for (final r in routes) {
      final path = r[1].replaceAll('SID', sid);
      final res = m.respond(r[0], path, {}, {'name': 'x', 'stars': 5, 'body': 'hi', 'seriesId': sid});
      if (res == null) missing.add('${r[0]} $path');
    }
    expect(missing, isEmpty, reason: 'unanswered offline: $missing');
  });
}
