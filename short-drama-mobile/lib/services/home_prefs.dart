import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Optional Home extras. Viewing comes first: the user can hide the Arena
/// card and the companion banner. Both are on by default.
class HomePrefs {
  HomePrefs._() {
    _load();
  }
  static final HomePrefs instance = HomePrefs._();

  final ValueNotifier<bool> showArena = ValueNotifier(true);
  final ValueNotifier<bool> showCompanion = ValueNotifier(true);

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      showArena.value = p.getBool('home_show_arena') ?? true;
      showCompanion.value = p.getBool('home_show_companion') ?? true;
    } catch (_) {}
  }

  Future<void> setArena(bool v) async {
    showArena.value = v;
    try {
      (await SharedPreferences.getInstance()).setBool('home_show_arena', v);
    } catch (_) {}
  }

  Future<void> setCompanion(bool v) async {
    showCompanion.value = v;
    try {
      (await SharedPreferences.getInstance()).setBool('home_show_companion', v);
    } catch (_) {}
  }
}
