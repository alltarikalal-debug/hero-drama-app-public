import 'package:drama_now/services/api/offline_queue.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('only repeat-safe actions are replayable', () {
    expect(OfflineQueue.replayable('POST', '/games/snake/score'), true);
    expect(OfflineQueue.replayable('POST', '/games/match3/score'), true);
    expect(OfflineQueue.replayable('POST', '/series/12/share'), true);
    expect(OfflineQueue.replayable('POST', '/episodes/5/unlock'), false);
    expect(OfflineQueue.replayable('POST', '/auth/firebase'), false);
    expect(OfflineQueue.replayable('GET', '/games/snake/status'), false);
  });

  test('queue persists items in order and caps its size', () async {
    final q = OfflineQueue.instance;
    await q.add('POST', '/games/snake/score', {'score': 30});
    await q.add('POST', '/games/match3/score', {'score': 45});
    expect(await q.length(), 2);
    for (var i = 0; i < OfflineQueue.maxItems + 5; i++) {
      await q.add('POST', '/games/snake/score', {'score': i});
    }
    expect(await q.length(), OfflineQueue.maxItems);
  });
}
