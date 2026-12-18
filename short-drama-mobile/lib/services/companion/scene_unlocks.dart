import '../../core/zt.dart';

/// Item 12: levels that unlock scenes.
///
/// A scene is a short companion moment the viewer can open once their level is
/// high enough: a fixed list of level thresholds, each with a scene id and its
/// title in both languages. The mechanism is the point here - what a scene
/// looks like is art, and art is Muse's.
///
/// The rules are deliberately simple and total: a scene is unlocked when the
/// level reaches its threshold, thresholds are distinct and ascending, and the
/// list always answers "what is next" so a locked row can say what it waits
/// for. Nothing here reads storage or the network; the level comes from the
/// same LevelService the rest of the app uses.
class SceneUnlocks {
  SceneUnlocks._();

  /// The scenes, in unlock order. Thresholds must stay distinct and ascending:
  /// a test pins that, because two scenes on one level would silently hide one.
  static const List<SceneUnlock> scenes = [
    SceneUnlock(
      id: 'first-meeting',
      level: 2,
      zhTitle: '初见',
      enTitle: 'First meeting',
    ),
    SceneUnlock(
      id: 'lantern-night',
      level: 5,
      zhTitle: '灯下夜话',
      enTitle: 'Lantern night',
    ),
    SceneUnlock(
      id: 'rain-shelter',
      level: 8,
      zhTitle: '雨中同伞',
      enTitle: 'Under one umbrella',
    ),
    SceneUnlock(
      id: 'arena-cheer',
      level: 12,
      zhTitle: '擂台助威',
      enTitle: 'Cheering at the arena',
    ),
    SceneUnlock(
      id: 'golden-seal',
      level: 20,
      zhTitle: '金印之约',
      enTitle: 'The golden seal',
    ),
  ];

  static bool isUnlocked(SceneUnlock scene, int level) => level >= scene.level;

  static List<SceneUnlock> unlockedAt(int level) =>
      [for (final s in scenes) if (isUnlocked(s, level)) s];

  static List<SceneUnlock> lockedAt(int level) =>
      [for (final s in scenes) if (!isUnlocked(s, level)) s];

  /// The next scene to work toward, or null when everything is open.
  static SceneUnlock? nextAt(int level) {
    for (final s in scenes) {
      if (!isUnlocked(s, level)) return s;
    }
    return null;
  }

  /// How many levels are left before [scene] opens. Zero when it is open.
  static int levelsToGo(SceneUnlock scene, int level) =>
      level >= scene.level ? 0 : scene.level - level;

  static String titleOf(SceneUnlock scene) =>
      ZT.code == 'zh' ? scene.zhTitle : scene.enTitle;
}

/// One scene and the level that opens it.
class SceneUnlock {
  const SceneUnlock({
    required this.id,
    required this.level,
    required this.zhTitle,
    required this.enTitle,
  });

  final String id;
  final int level;
  final String zhTitle;
  final String enTitle;
}
