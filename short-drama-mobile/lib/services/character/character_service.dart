import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../theme/app_theme.dart';
import '../level_service.dart';
import 'pack_characters.dart';

/// One companion character. Characters are a visual layer only: they never
/// change features, navigation or the Hero Drama logo.
class HeroCharacter {
  const HeroCharacter({
    required this.id,
    required this.name,
    required this.tagline,
    required this.subtitle,
    required this.accent,
    required this.accent2,
    this.outfits = const [],
  });

  final String id;
  final String name;
  final String tagline;
  final String subtitle;
  final Color accent;
  final Color accent2;

  /// Two unlockable outfits: (file key, label). Unlock at day 3 and day 7.
  final List<(String, String)> outfits;

  static final Map<String, String> _fallback = {
    'nextepisode': 'watching',
    'chest': 'greeting',
    'present': 'greeting',
  };
  /// Files the pack really has. Anything else a caller asks for (crying,
  /// watching, touched...) maps to the nearest one, never to a missing file.
  static const Set<String> _packFiles = {
    'angry', 'celebrate', 'greeting', 'guide', 'idle', 'joyful', 'portrait',
    'sad', 'sleepy', 'still', 'surprised', 'talk',
  };
  static const Map<String, String> _packPose = {
    'crying': 'sad',
    'touched': 'joyful',
    'watching': 'idle',
    'nextepisode': 'idle',
    'chest': 'greeting',
    'present': 'greeting',
  };
  bool get _isPack => PackCharacters.byIdOrNull(id) != null;
  String get _base => _isPack ? 'assets/characters/pack/$id' : 'assets/characters/$id';
  String _poseFile(String pose) {
    if (_isPack) {
      final m = _packPose[pose] ?? pose;
      return _packFiles.contains(m) ? m : 'idle';
    }
    return _fallback[pose] ?? pose;
  }

  String asset(String pose) => '$_base/${_poseFile(pose)}.webp';
  // The pack has no blink or talk frames; callers load these with a
  // try-load, so a missing file is skipped, not drawn.
  String blinkAsset(String pose) => '$_base/${_poseFile(pose)}_blink.webp';
  String talkAsset(String pose) => '$_base/${_poseFile(pose)}_talk.webp';
  String get headAsset => _isPack ? '$_base/portrait.webp' : 'assets/characters/$id/head.webp';
  /// The avatar for this character: the pack portrait when the pack owns the
  /// id, otherwise the cast art. One rule for every surface, so a face and a
  /// name cannot come from different sets.
  String get avatarAsset =>
      PackCharacters.avatarOf(id) ?? 'assets/characters/$id/avatar.webp';
  String outfitAsset(String key) => 'assets/characters/$id/outfit_$key.webp';
}

class CharacterService extends ChangeNotifier {
  CharacterService() {
    ready = _load();
  }

  static final String classicId = 'classic';
  static final String _key = 'character_choice_v1';

  /// The five companions are the pack characters, so the chooser, the arena,
  /// the watch-party lobby, the taste quiz and every avatar draw and name the
  /// same characters. The older cast (Huo Ling and the rest) is gone from the
  /// list; its ids only survive as the legacy-choice map below.
  static final List<HeroCharacter> all = [
    for (final c in PackCharacters.all)
      HeroCharacter(
          id: c.id,
          name: c.name,
          tagline: c.tagline,
          subtitle: c.description.isEmpty ? c.tagline : c.description,
          accent: _hex(c.accent),
          accent2: Color.lerp(_hex(c.accent), Colors.white, 0.6)!,
          outfits: const []),
  ];

  static Color _hex(String h) =>
      Color(0xFF000000 | int.parse(h.replaceFirst('#', ''), radix: 16));

  /// Old cast id -> the pack character that now stands in its world, so a
  /// saved choice, a quiz vote or a stored arena profile keeps working.
  static const Map<String, String> legacyToPack = {
    'huoling': 'blaze',
    'shenyue': 'luna',
    'fengyu': 'viper',
    'xuelian': 'frost',
    'jinlei': 'thunder',
  };
  static String? migrate(String? id) => id == null ? null : (legacyToPack[id] ?? id);

  late final Future<void> ready;
  bool _loaded = false;
  String? _choice;
  int _openDays = 1;
  final Map<String, String> _outfit = {};

  bool get loaded => _loaded;
  int get openDays => _openDays;
  static const List<int> unlockDays = [3, 7];

  bool outfitUnlocked(int index) =>
      index < 0 || _openDays >= unlockDays[index.clamp(0, 1)];

  /// Equipped outfit key for a character, or null for the default look.
  String? equipped(String charId) => _outfit[charId];

  /// Pose asset, using the equipped outfit for the greeting/hero pose.
  String poseAsset(HeroCharacter c, String pose) {
    final lv = levelLook(c);
    if (lv != null) return lv;
    final o = _outfit[c.id];
    if (o != null && pose == 'greeting') return c.outfitAsset(o);
    return c.asset(pose);
  }

  int _level = 1;
  int get level => _level;

  /// Level 5 and 10 evolution looks are the permanent look from that level on.
  /// Poses do not change them (sway and breathing only).
  String? levelLook(HeroCharacter c) {
    // Only the old cast has lv5/lv10 art. The pack characters do not, so they
    // keep their normal pose art at every level instead of a missing file.
    if (PackCharacters.byIdOrNull(c.id) != null) return null;
    if (_level >= 10) return 'assets/characters/${c.id}/lv10.webp';
    if (_level >= 5) return 'assets/characters/${c.id}/lv5.webp';
    return null;
  }

  /// True when accessory overlays would double items drawn into the look.
  bool get leveledLook => _level >= 5;

  void setLevel(int l) {
    if (l == _level) return;
    _level = l;
    notifyListeners();
  }

  Future<void> refreshLevel() async {
    try {
      setLevel((await LevelService().current()).level);
    } catch (_) {}
  }

  Future<void> equip(String charId, String? key) async {
    if (key == null) {
      _outfit.remove(charId);
    } else {
      _outfit[charId] = key;
    }
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('character_outfit_$charId', key ?? '');
    } catch (_) {}
  }

  /// null = the user has not chosen yet (show the launch choice screen).
  String? get choice => _choice;
  bool get needsChoice => _loaded && _choice == null;
  bool get isClassic => _choice == null || _choice == classicId;

  HeroCharacter? get current {
    if (_choice == null) return null;
    for (final c in all) {
      if (c.id == _choice) return c;
    }
    return null;
  }

  static const String _qaCompanion = String.fromEnvironment('QA_COMPANION');

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      _choice = migrate(p.getString(_key));
      // QA builds only: pre-pick a companion so the emulator skips the chooser.
      if (const bool.fromEnvironment('QA_CAPTURE') && _qaCompanion.isNotEmpty) {
        _choice = migrate(_qaCompanion);
      }
      for (final c in all) {
        final o = p.getString('character_outfit_${c.id}');
        if (o != null && o.isNotEmpty) _outfit[c.id] = o;
      }
      // Local open-day counter: counts distinct calendar days the app opened.
      final today = DateTime.now().toIso8601String().substring(0, 10);
      final last = p.getString('character_last_open');
      _openDays = p.getInt('character_open_days') ?? 1;
      if (last != null && last != today) _openDays += 1;
      await p.setString('character_last_open', today);
      await p.setInt('character_open_days', _openDays);
    } catch (_) {}
    _applyPalette();
    PackCharacters.chosenId = (_choice == classicId) ? null : _choice;
    await refreshLevel();
    _loaded = true;
    notifyListeners();
  }

  void _applyPalette() {
    final c = current;
    AppTheme.setCharacterPalette(c?.accent, c?.accent2);
  }

  Future<void> choose(String id) async {
    _choice = migrate(id);
    PackCharacters.chosenId = (_choice == classicId) ? null : _choice;
    _applyPalette();
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_key, _choice!);
    } catch (_) {}
  }
}
