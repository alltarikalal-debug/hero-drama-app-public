import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_navigator.dart';
import '../presentation/drama/drama_navigation.dart';

/// Opens the screen named by a push notification's `deepLink` data:
/// `series:<id>` opens that series, `url:https://...` opens the browser,
/// anything else (or empty) just leaves the app open. Waits for the
/// navigator when the app was cold-started by the tap.
class NotificationDeepLink {
  /// Parsed target, for tests: ('series', id) | ('url', url) | null.
  static (String, String)? parse(String raw) {
    final s = raw.trim();
    if (s.startsWith('series:') && s.length > 7)
      return ('series', s.substring(7));
    if (s.startsWith('url:')) {
      final u = Uri.tryParse(s.substring(4));
      if (u != null &&
          (u.scheme == 'http' || u.scheme == 'https') &&
          u.host.isNotEmpty) {
        return ('url', s.substring(4));
      }
    }
    return null;
  }

  /// The last target opened and when: the same link can arrive twice (a
  /// notification tapped while the app resumes, or `getInitialLink()` plus the
  /// link stream both reporting the launch link) and used to push the same
  /// series page twice.
  static String? _lastTarget;
  static DateTime? _lastAt;
  static const Duration _repeatWindow = Duration(milliseconds: 1500);

  /// Test hook: forget the last opened link.
  @visibleForTesting
  static void resetForTest() {
    _lastTarget = null;
    _lastAt = null;
  }

  static Future<void> open(String raw) async {
    final target = parse(raw);
    if (target == null) return;
    final key = '${target.$1}:${target.$2}';
    final now = DateTime.now();
    final lastAt = _lastAt;
    if (lastAt != null &&
        _lastTarget == key &&
        now.difference(lastAt) < _repeatWindow) {
      return;
    }
    _lastTarget = key;
    _lastAt = now;
    try {
      if (target.$1 == 'url') {
        await launchUrl(Uri.parse(target.$2),
            mode: LaunchMode.externalApplication);
        return;
      }
      for (var i = 0; i < 20; i++) {
        final ctx = appNavigatorKey.currentContext;
        if (ctx != null && ctx.mounted) {
          await DramaNav.openSeriesById(ctx, target.$2);
          return;
        }
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
    } catch (e) {
      debugPrint('[NotificationDeepLink] $e');
    }
  }
}
