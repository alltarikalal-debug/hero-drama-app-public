import 'package:flutter/widgets.dart';

import 'music_mute_button.dart';

/// Hides the floating music button on every full page pushed above the main
/// tabs (Taste quiz, My coins, Settings...). Those pages have their own titles
/// at the top, and the button used to sit on them.
///
/// It counts page routes. The depth when the main tabs mounted is the
/// baseline ([markBase]); anything deeper hides the button.
class MusicRouteObserver extends NavigatorObserver {
  static int _depth = 0;
  static int _base = 0;

  static void markBase() {
    _base = _depth;
    _apply();
  }

  static NavigatorState? _nav;

  static void _apply() {
    // Counting page routes missed pages opened as other route types (My coins
    // stayed visible) and broke whenever the base was recorded mid-transition.
    // The navigator itself answers the question: is anything above the tabs?
    final hide = _nav?.canPop() ?? (_depth > _base);
    // Never notify mid-build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      MusicMuteButton.hiddenByRoute.value = hide;
    });
  }

  @visibleForTesting
  static void reset() {
    _depth = 0;
    _base = 0;
  }

  @visibleForTesting
  static int get depth => _depth;

  bool _page(Route<dynamic>? r) => r is PageRoute;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _nav = navigator;
    if (_page(route)) _depth++;
    _apply();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _nav = navigator;
    if (_page(route) && _depth > 0) _depth--;
    _apply();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _nav = navigator;
    if (_page(route) && _depth > 0) _depth--;
    _apply();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _nav = navigator;
    if (_page(oldRoute) && _depth > 0) _depth--;
    if (_page(newRoute)) _depth++;
    _apply();
  }
}
