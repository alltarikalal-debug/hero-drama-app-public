import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_navigator.dart';
import '../core/tab_router.dart';
import '../presentation/drama/drama_navigation.dart';
import 'drama/drama_service.dart';
import '../models/drama/notification_model.dart';

/// Opens the screen named by a push notification's `deepLink` data:
/// `series:<id>` opens that series, `url:https://...` opens the browser,
/// anything else (or empty) just leaves the app open. Waits for the
/// navigator when the app was cold-started by the tap.
///
/// Share links may also carry an episode (`open(..., episode: n)`): the
/// player then opens at that episode instead of the series page.
class NotificationDeepLink {
  /// Parsed target, for tests: ('series', id) | ('url', url) | null.
  static (String, String)? parse(String raw) {
    final s = raw.trim();
    if (s.startsWith('series:') && s.length > 7) {
      return ('series', s.substring(7));
    }
    // A notification about the wallet, a check-in or a game is not about one
    // series: it opens the tab it is about. Before this, a payload of
    // "tab:rewards" parsed to nothing and the tap did nothing at all.
    if (s.startsWith('tab:') && s.length > 4) {
      return ('tab', s.substring(4).toLowerCase());
    }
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
  /// notification tapped while the app resumes, or `getInitialLink()` plus
  /// the link stream both reporting the launch link) and used to push the
  /// same series page twice.
  static String? _lastTarget;
  static DateTime? _lastAt;
  static const Duration _repeatWindow = Duration(milliseconds: 1500);

  /// Cold-start gate. On a cold start the splash screen is still routing
  /// when the launch link arrives; pushing the series page immediately put
  /// it UNDER the splash, whose finishing pushReplacementNamed then
  /// replaced (destroyed) it. Series opens therefore wait until the
  /// splash marks itself settled (SplashScreen.dispose). The wait is
  /// bounded: a link is never held hostage — QA boots skip the splash
  /// entirely and mark the gate settled at startup instead.
  static bool _splashSettled = false;
  static Completer<void>? _splashGate;
  static const Duration _splashWait = Duration(seconds: 15);

  /// Called by SplashScreen when it leaves, and by main() on QA boots
  /// (which never mount the splash).
  static void markSplashSettled() {
    _splashSettled = true;
    final gate = _splashGate;
    if (gate != null && !gate.isCompleted) gate.complete();
  }

  static Future<void> _waitForSplash() async {
    if (_splashSettled) return;
    final gate = _splashGate ??= Completer<void>();
    try {
      await gate.future.timeout(_splashWait);
    } on TimeoutException {
      // Splash never settled (hung or skipped): open anyway rather than
      // dropping the user's link.
    }
  }

  /// Test hook: forget the last opened link.
  @visibleForTesting
  static void resetForTest() {
    _lastTarget = null;
    _lastAt = null;
  }

  static Future<void> open(String raw, {int? episode}) async {
    final target = parse(raw);
    if (target == null) return;
    final ep = (episode != null && episode > 0) ? episode : null;
    final key =
        ep == null ? '${target.$1}:${target.$2}' : '${target.$1}:${target.$2}?ep=$ep';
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
      if (target.$1 == 'tab') {
        final index = _tabIndex(target.$2);
        if (index == null) return;
        final ctx = appNavigatorKey.currentContext;
        if (ctx != null && ctx.mounted) {
          Navigator.of(ctx).popUntil((r) => r.isFirst);
        }
        TabRouter.goTo(index);
        return;
      }
      if (target.$1 == 'url') {
        await launchUrl(Uri.parse(target.$2),
            mode: LaunchMode.externalApplication);
        return;
      }
      await _waitForSplash();
      for (var i = 0; i < 20; i++) {
        final ctx = appNavigatorKey.currentContext;
        if (ctx != null && ctx.mounted) {
          if (ep != null) {
            await _openEpisode(ctx, target.$2, ep);
          } else {
            await DramaNav.openSeriesById(ctx, target.$2);
          }
          return;
        }
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
    } catch (e) {
      debugPrint('[NotificationDeepLink] $e');
    }
  }

  /// What a notification is about, as a target string.
  ///
  /// A payload may carry its own deepLink; when it does not, the type and the
  /// content id say enough to open the thing the notification is about instead
  /// of dropping the tap on a dead row.
  static String? targetFor(UserNotificationModel n) {
    final raw = '${n.payload?['deepLink'] ?? ''}'.trim();
    if (raw.isNotEmpty) return raw;
    final id = (n.contentId ?? '').trim();
    final type = (n.contentType ?? n.type).trim().toLowerCase();
    if (id.isNotEmpty) {
      switch (type) {
        case 'series':
        case 'drama':
          return 'series:$id';
        case 'rewards':
        case 'wallet':
        case 'coins':
          return 'tab:rewards';
        default:
          return 'series:$id';
      }
    }
    switch (type) {
      case 'reward':
      case 'rewards':
      case 'welcome':
      case 'vip_promo':
      case 'promo':
        return 'tab:rewards';
      case 'system':
        return 'tab:profile';
      default:
        return null;
    }
  }

  /// The shell tab a `tab:` target names, or null when it names none.
  static int? _tabIndex(String name) {
    switch (name) {
      case 'discover':
      case 'home':
        return TabRouter.discover;
      case 'shorts':
        return TabRouter.shorts;
      case 'rewards':
      case 'wallet':
        return TabRouter.rewards;
      case 'mylist':
      case 'my-list':
        return TabRouter.myList;
      case 'profile':
      case 'account':
        return TabRouter.profile;
      default:
        return null;
    }
  }

  /// Opens the player at episode [episode] of [seriesId]. Falls back to
  /// the series page when the detail load fails or the series has no
  /// episodes — a shared episode link must never dead-end.
  static Future<void> _openEpisode(
      BuildContext ctx, String seriesId, int episode) async {
    final detail = (await DramaService.instance.fetchSeriesDetail(seriesId))
        .valueOrNull;
    if (detail == null || detail.episodes.isEmpty || !ctx.mounted) {
      if (ctx.mounted) await DramaNav.openSeriesById(ctx, seriesId);
      return;
    }
    var idx =
        detail.episodes.indexWhere((e) => e.episodeNumber == episode);
    if (idx < 0) idx = (episode - 1).clamp(0, detail.episodes.length - 1);
    await DramaNav.openPlayer(ctx,
        series: detail.series, episodes: detail.episodes, startIndex: idx);
  }
}
