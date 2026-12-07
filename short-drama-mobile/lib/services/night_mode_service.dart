import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Night reading mode: larger, calmer captions. Off by default. It never adds
/// anything over the playing video.
class NightModeService extends ChangeNotifier {
  NightModeService._();
  static final NightModeService instance = NightModeService._();
  bool enabled = false;
  bool _loaded = false;
  static const captionScale = 1.35;

  double scaled(double base) => enabled ? base * captionScale : base;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      enabled = (await SharedPreferences.getInstance()).getBool('night_mode') ?? false;
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setEnabled(bool v) async {
    enabled = v;
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setBool('night_mode', v);
    } catch (_) {}
  }
}
