import 'dart:async';

import 'package:flutter/foundation.dart';

import '../presentation/drama/drama_navigation.dart';
import '../services/drama/drama_service.dart';
import '../core/app_navigator.dart';

/// QA recordings only (dart-define QA_AUTOPILOT=true, never set in shipping):
/// opens the player on its own and swipes episodes on a timer so the
/// emulator run does not depend on fragile screen taps.
class QaAutopilot {
  static const bool enabled = bool.fromEnvironment('QA_AUTOPILOT');

  /// QA only: open this exact series instead of the first For You title, so a
  /// recording can land on a series that actually carries subtitle tracks.
  static const String _seriesId = String.fromEnvironment('QA_SERIES_ID');
  static bool _started = false;

  static void start() {
    if (!enabled || _started) return;
    _started = true;
    Timer(const Duration(seconds: 25), () async {
      try {
        if (_seriesId.isNotEmpty) {
          final d = (await DramaService.instance
                  .fetchSeriesDetail(_seriesId))
              .requireValue;
          final ctx0 = appNavigatorKey.currentContext;
          debugPrint('AUTOPILOT detail series=$_seriesId episodes=${d?.episodes.length}');
          if (d != null && ctx0 != null && ctx0.mounted && d.episodes.isNotEmpty) {
            unawaited(DramaNav.openPlayer(ctx0,
                series: d.series, episodes: d.episodes));
          }
          return;
        }
        final list =
            (await DramaService.instance.fetchForYou(limit: 5)).requireValue;
        if (list.isEmpty) return;
        final s = list.first;
        final eps =
            (await DramaService.instance.fetchEpisodes(s.id)).requireValue;
        debugPrint('AUTOPILOT opening player series=${s.id} episodes=${eps.length}');
        final ctx = appNavigatorKey.currentContext;
        if (ctx != null && ctx.mounted && eps.length >= 3) {
          unawaited(DramaNav.openPlayer(ctx, series: s, episodes: eps));
        }
      } catch (e) {
        debugPrint('AUTOPILOT failed: $e');
      }
    });
  }
}
