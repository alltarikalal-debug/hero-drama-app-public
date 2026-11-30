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
  });

  final String id;
  final String name;
  final String tagline;
  final String subtitle;
  final Color accent;
  final Color accent2;

  String asset(String pose) => 'assets/characters/$id/$pose.webp';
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
        accent2: Color(0xFFE8B04A)),
    HeroCharacter(
        id: 'shenyue',
        name: 'Shen Yue',
        tagline: 'Moon and water',
        subtitle: 'Calm, graceful and a little mysterious',
        accent: Color(0xFF4A5BA8),
        accent2: Color(0xFFC9D2F0)),
    HeroCharacter(
        id: 'fengyu',
        name: 'Feng Yu',
        tagline: 'الريح اللي بتضحك',
        subtitle: 'Playful wind spirit who keeps you smiling',
        accent: Color(0xFF3FA66A),
        accent2: Color(0xFFE8C65A)),
    HeroCharacter(
        id: 'xuelian',
        name: 'Xue Lian',
        tagline: 'الهدوء اللي بيدفي',
        subtitle: 'Gentle snow lotus with a warm heart',
        accent: Color(0xFFA89FD4),
        accent2: Color(0xFFEAF2FF)),
    HeroCharacter(
        id: 'jinlei',
        name: 'Jin Lei',
        tagline: 'الإمبراطورة اللي بتحميك',
        subtitle: 'Thunder empress who guards your binge',
        accent: Color(0xFF6B4FB3),
        accent2: Color(0xFFE8C65A)),
  ];

  late final Future<void> ready;
  bool _loaded = false;
  String? _choice;

  bool get loaded => _loaded;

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
