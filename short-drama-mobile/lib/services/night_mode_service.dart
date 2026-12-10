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

  /// The subtitle background he asked for as an option: on is the dark pill the
  /// captions have always had, off is bare text over the picture. Kept beside
  /// night mode because both are caption display preferences and the player
  /// already listens to this service for the caption scale, so a change here
  /// repaints the caption on the same frame.
  bool captionBackground = true;

  double scaled(double base) => enabled ? base * captionScale : base;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final p = await SharedPreferences.getInstance();
      enabled = p.getBool('night_mode') ?? false;
      captionBackground = p.getBool('caption_background') ?? true;
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setCaptionBackground(bool v) async {
    captionBackground = v;
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setBool('caption_background', v);
    } catch (_) {}
  }

  Future<void> setEnabled(bool v) async {
    enabled = v;
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setBool('night_mode', v);
    } catch (_) {}
  }
}
