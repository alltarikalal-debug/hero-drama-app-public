// The weekly quest points at a genre that can actually fill it, and it picks
// once per week.
//
// Two rules from the owner: never rotate over a genre with nothing behind it (a
// bar frozen at 0/3 with no reason reads as a broken app), and hold the week's
// target even if a third genre becomes fillable on Wednesday - a quest that
// changes its target mid-week is worse than one that repeats.
//
// It is keyed by genre id, not name, so a rename changes the label and nothing
// else: keyed by name it survived a rename only by accident, and a deleted row
// killed it silently.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/presentation/drama/daily_hub.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/engagement.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await MockApi.instance.ensureLoaded();
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  final monday = DateTime(2026, 11, 30);

  /// The last day of the week [day] falls in: the Sunday.
  ///
  /// The quest's week is Monday to Sunday. These tests still ask the key where
  /// the week ends instead of assuming it, so a date that happens to line up
  /// cannot make a wrong premise look green - which is how the old rolling key
  /// (blocks counted from 1 January) went unnoticed until it reset a target on
  /// a Thursday.
  DateTime lastDayOfWeekBlock(DateTime day) {
    var d = day;
    while (questWeekKey(d.add(const Duration(days: 1))) == questWeekKey(day)) {
      d = d.add(const Duration(days: 1));
    }
    return d;
  }

  group('only genres that can fill the quest are chosen', () {
    test('a genre with no tagged series is never the week\'s target', () {
      // Mafia has a row and zero series. With it in the list the rotation used
      // to land on it one week in five, and that week could not be completed.
      const fillable = ['genre-romance', 'genre-thriller'];
      for (var w = 0; w < 12; w++) {
        final day = monday.add(Duration(days: 7 * w));
        final pick = questGenreForWeek(day: day, fillableIds: fillable);
        expect(fillable, contains(pick));
        expect(pick, isNot('genre-mafia'));
      }
    });

    test('one fillable genre is the target every week', () {
      const fillable = ['genre-romance'];
      for (var w = 0; w < 6; w++) {
        expect(
            questGenreForWeek(
                day: monday.add(Duration(days: 7 * w)), fillableIds: fillable),
            'genre-romance');
      }
    });

    test('nothing fillable means no quest at all', () {
      expect(questGenreForWeek(day: monday, fillableIds: const []), isNull);
      // Which is what the hub reads to hide the line rather than draw a bar
      // that cannot move.
      expect(questGenreForWeek(day: monday, fillableIds: const []), isNull);
    });
  });

  group('the week\'s target is picked once and held', () {
    test('a genre becoming fillable mid-week does not move the target', () {
      final week = questWeekKey(monday);
      // Monday: two fillable genres, the rotation landed on Thriller.
      final first = questGenreForWeek(
          day: monday,
          fillableIds: const ['genre-romance', 'genre-thriller'],
          storedWeek: week,
          storedId: 'genre-thriller');
      // Wednesday: Revenge joins the catalogue and would shift the rotation.
      final wednesday = questGenreForWeek(
          day: monday.add(const Duration(days: 2)),
          fillableIds: const [
            'genre-romance',
            'genre-thriller',
            'genre-revenge'
          ],
          storedWeek: week,
          storedId: 'genre-thriller');
      expect(first, 'genre-thriller');
      expect(wednesday, 'genre-thriller');
    });

    test('the target is stable across the whole week', () {
      final week = questWeekKey(monday);
      final last = lastDayOfWeekBlock(monday);
      const fillable = ['genre-romance', 'genre-thriller'];
      final days = <DateTime>[];
      for (var d = monday;
          !d.isAfter(last);
          d = d.add(const Duration(days: 1))) {
        days.add(d);
      }
      // The days are in one block, which is the premise of the test.
      expect(days.map(questWeekKey).toSet(), {week});
      final picks = {
        for (final day in days)
          questGenreForWeek(
              day: day,
              fillableIds: fillable,
              storedWeek: week,
              storedId: 'genre-romance')
      };
      expect(picks, {'genre-romance'});
    });

    test('a stored pick from an earlier week does not hold', () {
      final pick = questGenreForWeek(
          day: monday,
          fillableIds: const ['genre-romance', 'genre-thriller'],
          storedWeek: '2025-1',
          storedId: 'genre-thriller');
      // Fresh pick for this week, from this week's list.
      expect(pick, questGenre(monday, const ['genre-romance', 'genre-thriller']));
    });
  });

  group('the store keeps the target and the progress together', () {
    test('the target is written down the first time and read back after',
        () async {
      final first = await QuestStore.target(monday);
      expect(first, isNotNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('quest_pick_week'), questWeekKey(monday));
      expect(prefs.getString('quest_pick_id'), first);

      // A later call in the same week answers from the store, even though the
      // catalogue is the same and the rotation has not moved. The last day of
      // the week, not a guessed "three days later": the boundary is the key's.
      final later = lastDayOfWeekBlock(monday);
      expect(questWeekKey(later), questWeekKey(monday));
      expect(await QuestStore.target(later), first);
    });

    test('finishing a series in another genre is not progress', () async {
      final target = await QuestStore.target(monday);
      expect(target, isNotNull);
      expect(await QuestStore.onSeriesFinished('genre-not-the-target', monday),
          isFalse);
      expect(await QuestStore.progress(monday), 0);
      expect(await QuestStore.onSeriesFinished(target, monday), isFalse);
      expect(await QuestStore.progress(monday), 1);
    });

    test('a series with no genre id is not progress', () async {
      expect(await QuestStore.onSeriesFinished(null, monday), isFalse);
      expect(await QuestStore.onSeriesFinished('', monday), isFalse);
      expect(await QuestStore.progress(monday), 0);
    });
  });
}
