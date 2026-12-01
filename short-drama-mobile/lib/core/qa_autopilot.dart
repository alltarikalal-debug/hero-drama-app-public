import 'dart:async';

import 'package:flutter/foundation.dart';

import '../presentation/drama/drama_navigation.dart';
import '../services/drama/drama_service.dart';
import 'app_navigator.dart';

/// QA recordings only (dart-define QA_AUTOPILOT=true, never set in shipping):
/// opens the player on its own and swipes episodes on a timer so the
/// emulator run does not depend on fragile screen taps.
class QaAutopilot {
  static const bool enabled = bool.fromEnvironment('QA_AUTOPILOT');
  static bool _started = false;

  static void start() {
    if (!enabled || _started) return;
    _started = true;
    Timer(const Duration(seconds: 25), () async {
      try {
        final list = await DramaService.instance.fetchForYou(limit: 5);
        if (list.isEmpty) return;
        final s = list.first;
        final eps = await DramaService.instance.fetchEpisodes(s.id);
        debugPrint('AUTOPILOT opening player series=${s.id} episodes=${eps.length}');
        final ctx = appNavigatorKey.currentContext;
        if (ctx != null && eps.length >= 3) {
          unawaited(DramaNav.openPlayer(ctx, series: s, episodes: eps));
        }
      } catch (e) {
        debugPrint('AUTOPILOT failed: $e');
      }
    });
  }
}
