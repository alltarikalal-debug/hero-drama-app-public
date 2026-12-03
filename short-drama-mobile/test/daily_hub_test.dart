import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/presentation/drama/daily_hub.dart';
import 'package:drama_now/services/engagement.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('weekly quest counts only the quest genre, completes at 3, resets next week', () async {
    SharedPreferences.setMockInitialValues({});
    final now = DateTime(2026, 11, 30);
    final genres = ['A', 'B', 'C'];
    final g = questGenre(now, genres);
    final other = genres.firstWhere((x) => x != g);
    expect(await QuestStore.onSeriesFinished(other, genres, now), isFalse);
    expect(await QuestStore.progress(now), 0);
    expect(await QuestStore.onSeriesFinished(g, genres, now), isFalse);
    expect(await QuestStore.onSeriesFinished(g, genres, now), isFalse);
    expect(await QuestStore.progress(now), 2);
    expect(await QuestStore.onSeriesFinished(g, genres, now), isTrue);
    expect(await QuestStore.progress(now), 3);
    expect(await QuestStore.onSeriesFinished(g, genres, now), isFalse);
    expect(await QuestStore.progress(now.add(const Duration(days: 8))), 0);
  });
}
