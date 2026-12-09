// Item 12: levels that unlock scenes, as a rule.
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/core/zt.dart';
import 'package:drama_now/services/companion/scene_unlocks.dart';

void main() {
  test('thresholds are distinct and ascending', () {
    var last = 0;
    for (final s in SceneUnlocks.scenes) {
      expect(s.level, greaterThan(last),
          reason: '${s.id} shares or precedes the level before it');
      last = s.level;
    }
  });

  test('every scene has a title in both languages', () {
    for (final s in SceneUnlocks.scenes) {
      expect(s.zhTitle.trim(), isNotEmpty);
      expect(s.enTitle.trim(), isNotEmpty);
    }
  });

  test('a level opens exactly the scenes at or below it', () {
    expect(SceneUnlocks.unlockedAt(1), isEmpty);
    final atFive = SceneUnlocks.unlockedAt(5);
    expect(atFive.map((s) => s.id), ['first-meeting', 'lantern-night']);
    expect(SceneUnlocks.unlockedAt(5).length +
        SceneUnlocks.lockedAt(5).length, SceneUnlocks.scenes.length);
  });

  test('the next scene is the first one still locked', () {
    expect(SceneUnlocks.nextAt(1)?.id, 'first-meeting');
    expect(SceneUnlocks.nextAt(2)?.id, 'lantern-night');
    expect(SceneUnlocks.nextAt(999), isNull);
  });

  test('a locked scene says how many levels are left', () {
    final first = SceneUnlocks.scenes.first;
    expect(SceneUnlocks.levelsToGo(first, 1), first.level - 1);
    expect(SceneUnlocks.levelsToGo(first, first.level), 0);
    expect(SceneUnlocks.levelsToGo(first, first.level + 5), 0);
  });

  test('the title follows the screen language', () {
    final zhBefore = ZT.code;
    addTearDown(() => ZT.code = zhBefore);
    final s = SceneUnlocks.scenes.first;

    ZT.code = 'en';
    expect(SceneUnlocks.titleOf(s), s.enTitle);
    ZT.code = 'zh';
    expect(SceneUnlocks.titleOf(s), s.zhTitle);
  });
}
