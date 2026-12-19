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
  /// The dark pill behind the captions. Off by default: the owner asked for
  /// captions with no box on them, on the app as well as the site. The option
  /// stays, because the pill is still the honest answer on a scene the text
  /// cannot survive, and turning it back on is one tap.
  bool captionBackground = false;

  double scaled(double base) => enabled ? base * captionScale : base;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final p = await SharedPreferences.getInstance();
      enabled = p.getBool('night_mode') ?? false;
      captionBackground = p.getBool('caption_background') ?? false;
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
