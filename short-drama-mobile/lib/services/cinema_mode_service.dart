import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cinema mode: the player opens with controls hidden and no flying comments.
/// Off by default. The required watermarks stay.
class CinemaModeService extends ChangeNotifier {
  CinemaModeService._();
  static final CinemaModeService instance = CinemaModeService._();
  bool enabled = false;
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      enabled = (await SharedPreferences.getInstance()).getBool('cinema_mode') ?? false;
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setEnabled(bool v) async {
    enabled = v;
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setBool('cinema_mode', v);
    } catch (_) {}
  }
}
