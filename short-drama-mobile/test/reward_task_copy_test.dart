import 'dart:convert';
import 'dart:io';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/drama/widgets/reward_task_copy.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The rewards board's copy is the app's copy, not the payload's.
///
/// rewards.json ships an English title and description per task and no Chinese
/// twin, so the board does not use the `titleZh` overlay the other mock files
/// use. Its Chinese lives in the ARB files, reached by slug through
/// [rewardTaskTitle] and [rewardTaskDescription], with the JSON title as the
/// fallback for a slug this build has never seen.
///
/// This is the guard for that contract, and it is stricter than the overlay
/// test it replaces: the overlay could only check strings the payload happened
/// to carry, while this walks the slugs the bundle actually ships. A task
/// added to rewards.json without a translation fails here by slug, instead of
/// rendering English on a Chinese screen until someone notices the frame.
///
/// Missions are deliberately not in this list. The payload's `missions` array
/// is not what the board renders - missions come from the mission catalogue
/// through `presentation/missions/missions_screen.dart`, which is l10n all the
/// way down - and [rewardTaskTitle] returns null for those slugs. The last
/// test pins that boundary, so a mission that starts rendering through the
/// reward tile is named here rather than shipped in English.
final _cjk = RegExp(r'[\u3400-\u9fff]');

void main() {
  final en = lookupAppLocalizations(const Locale('en'));
  final zh = lookupAppLocalizations(const Locale('zh'));

  final payload =
      jsonDecode(File('assets/mock/rewards.json').readAsStringSync()) as Map;

  List<String> slugsOf(String group) => [
        for (final t in (payload[group] as List).cast<Map>())
          t['slug'] as String,
      ];

  final taskSlugs = slugsOf('tasks');
  final missionSlugs = slugsOf('missions');

  test('the bundle still ships the board it is guarding', () {
    expect(taskSlugs, hasLength(8), reason: 'tasks: $taskSlugs');
    expect(taskSlugs.toSet(), hasLength(8), reason: 'a slug repeats');
    expect(missionSlugs, isNotEmpty, reason: 'the missions array went missing');
  });

  test('every shipped task slug has copy in English and in Chinese', () {
    for (final slug in taskSlugs) {
      expect(rewardTaskTitle(en, slug), isNotNull,
          reason: 'rewards/$slug has no English title');
      expect(rewardTaskDescription(en, slug), isNotNull,
          reason: 'rewards/$slug has no English description');
      expect(rewardTaskTitle(zh, slug), isNotNull,
          reason: 'rewards/$slug has no Chinese title');
      expect(rewardTaskDescription(zh, slug), isNotNull,
          reason: 'rewards/$slug has no Chinese description');
    }
  });

  test('the Chinese copy is Chinese and is not the English string', () {
    for (final slug in taskSlugs) {
      final pairs = [
        ('title', rewardTaskTitle(en, slug)!, rewardTaskTitle(zh, slug)!),
        (
          'description',
          rewardTaskDescription(en, slug)!,
          rewardTaskDescription(zh, slug)!,
        ),
      ];
      for (final (field, english, chinese) in pairs) {
        expect(_cjk.hasMatch(chinese), isTrue,
            reason: 'rewards/$slug.$field reads "$chinese" in zh');
        expect(chinese, isNot(english),
            reason: 'rewards/$slug.$field is the English string in zh');
      }
    }
  });

  test('the Chinese copy covers every slug, not just the ones present', () {
    // The map is keyed by slug, so a copy of the JSON cannot pass this: the
    // keys have to exist in the table.
    for (final slug in taskSlugs) {
      expect(rewardTaskTitle(zh, slug), isNot(equals(payloadTitle(slug))),
          reason: 'rewards/$slug.title falls through to the JSON title in zh');
    }
  });

  test('an unknown slug returns null so the JSON copy is the fallback', () {
    expect(rewardTaskTitle(zh, 'a_task_a_newer_build_ships'), isNull);
    expect(rewardTaskDescription(zh, 'a_task_a_newer_build_ships'), isNull);
  });

  test('missions render from the catalogue, not from this tile', () {
    for (final slug in missionSlugs) {
      expect(rewardTaskTitle(zh, slug), isNull,
          reason: 'rewards/$slug now renders through RewardTaskTile: give it '
              'a rewardTask* key and move it off this boundary');
    }
  });
}

/// The English title the payload ships for [slug], for the fall-through check.
String? payloadTitle(String slug) {
  final payload =
      jsonDecode(File('assets/mock/rewards.json').readAsStringSync()) as Map;
  for (final t in (payload['tasks'] as List).cast<Map>()) {
    if (t['slug'] == slug) return t['title'] as String?;
  }
  return null;
}
