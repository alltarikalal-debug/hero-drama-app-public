import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_theme.dart';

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

  static const Map<String, String> _fallback = {
    'nextepisode': 'watching',
    'chest': 'greeting',
    'present': 'greeting',
  };
  String asset(String pose) =>
      'assets/characters/$id/${_fallback[pose] ?? pose}.webp';
  String blinkAsset(String pose) =>
      'assets/characters/$id/${_fallback[pose] ?? pose}_blink.webp';
  String talkAsset(String pose) =>
      'assets/characters/$id/${_fallback[pose] ?? pose}_talk.webp';
  String get headAsset => 'assets/characters/$id/head.webp';
  String get avatarAsset => 'assets/characters/$id/avatar.webp';
  String outfitAsset(String key) => 'assets/characters/$id/outfit_$key.webp';
}

class CharacterService extends ChangeNotifier {
  CharacterService() {
    ready = _load();
  }

  static const String classicId = 'classic';
  static const String _key = 'character_choice_v1';

  static const List<HeroCharacter> all = [
    HeroCharacter(
        id: 'huoling',
        name: 'Huo Ling',
        tagline: 'Phoenix fire',
        subtitle: 'Bold, warm and always first to the next episode',
        accent: Color(0xFFC0392B),
        accent2: Color(0xFFE8B04A),
        outfits: []),
    HeroCharacter(
        id: 'shenyue',
        name: 'Shen Yue',
        tagline: 'Moon and water',
        subtitle: 'Calm, graceful and a little mysterious',
        accent: Color(0xFF4A5BA8),
        accent2: Color(0xFFC9D2F0),
        outfits: []),
    HeroCharacter(
        id: 'fengyu',
        name: 'Feng Yu',
        tagline: 'الريح اللي بتضحك',
        subtitle: 'Playful wind spirit who keeps you smiling',
        accent: Color(0xFF3FA66A),
        accent2: Color(0xFFE8C65A),
        outfits: []),
    HeroCharacter(
        id: 'xuelian',
        name: 'Xue Han',
        tagline: 'الهدوء اللي بيدفي',
        subtitle: 'Gentle snow lotus with a warm heart',
        accent: Color(0xFFA89FD4),
        accent2: Color(0xFFEAF2FF),
        outfits: []),
    HeroCharacter(
        id: 'jinlei',
        name: 'Jin Lei',
        tagline: 'الإمبراطورة اللي بتحميك',
        subtitle: 'Thunder empress who guards your binge',
        accent: Color(0xFF6B4FB3),
        accent2: Color(0xFFE8C65A),
        outfits: []),
  ];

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
    final o = _outfit[c.id];
    if (o != null && pose == 'greeting') return c.outfitAsset(o);
    return c.asset(pose);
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

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      _choice = p.getString(_key);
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
    _loaded = true;
    notifyListeners();
  }

  void _applyPalette() {
    final c = current;
    AppTheme.setCharacterPalette(c?.accent, c?.accent2);
  }

  Future<void> choose(String id) async {
    _choice = id;
    _applyPalette();
    notifyListeners();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_key, id);
    } catch (_) {}
  }
}
