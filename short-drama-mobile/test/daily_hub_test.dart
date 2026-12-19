import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/presentation/drama/daily_hub.dart';
import 'package:drama_now/services/api/mock_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await MockApi.instance.ensureLoaded();
  });

  test('weekly quest counts only the quest genre, completes at 3, resets next week', () async {
    SharedPreferences.setMockInitialValues({});
    final now = DateTime(2026, 11, 30);
    // The week's target comes from the catalogue's fillable genres, resolved
    // once and stored (QuestStore.target), so this test asks the store rather
    // than guessing the rotation.
    final g = await QuestStore.target(now);
    expect(g, isNotNull, reason: 'the bundled catalogue has tagged genres');
    final other = 'genre-not-this-week';

    expect(await QuestStore.onSeriesFinished(other, now), isFalse);
    expect(await QuestStore.progress(now), 0);
    expect(await QuestStore.onSeriesFinished(g, now), isFalse);
    expect(await QuestStore.onSeriesFinished(g, now), isFalse);
    expect(await QuestStore.progress(now), 2);
    expect(await QuestStore.onSeriesFinished(g, now), isTrue);
    expect(await QuestStore.progress(now), 3);
    expect(await QuestStore.onSeriesFinished(g, now), isFalse);
    expect(await QuestStore.progress(now.add(const Duration(days: 8))), 0);
  });

  test('a finish with no genre id counts nothing', () async {
    SharedPreferences.setMockInitialValues({});
    final now = DateTime(2026, 11, 30);
    expect(await QuestStore.onSeriesFinished(null, now), isFalse);
    expect(await QuestStore.progress(now), 0);
  });
}
