import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api/api_client.dart';
import 'firebase/remote_config_service.dart';
import '../widgets/image_ad_overlay.dart';
import 'episode_ads.dart';
import '../core/app_knobs.dart';
import '../core/hero_config.dart';

/// One dashboard-managed IMAGE ad (not video). Separate from the AdMob
/// interstitial in episode_ads.dart.
class ImageAd {
  const ImageAd({
    required this.id,
    required this.imageUrl,
    this.linkUrl = '',
    this.ctaLabel = '',
    this.skipSeconds = 0,
    this.placement = 'home',
    this.everyN = 1,
    this.maxPerDay = 3,
    this.repeatSeconds = 0,
  });
  final String id, imageUrl, linkUrl, placement;

  /// The label on the ad's own button. Empty means the creative supplied none,
  /// and the button falls back to a neutral "Learn more" / "了解更多".
  final String ctaLabel;
  final int skipSeconds, everyN, maxPerDay, repeatSeconds;

  factory ImageAd.fromJson(Map<String, dynamic> j) {
    var img = '${j['imageUrl'] ?? ''}';
    if (img.startsWith('/')) {
      final base =
          RemoteConfigService.instance.apiBaseUrl.replaceAll(RegExp(r'/$'), '');
      img = '$base$img';
    }
    int n(dynamic v, int d) =>
        (v is num) ? v.toInt() : (int.tryParse('$v') ?? d);
    return ImageAd(
      id: '${j['id']}',
      imageUrl: img,
      linkUrl: '${j['linkUrl'] ?? ''}',
      ctaLabel: '${j['ctaLabel'] ?? ''}',
      // The viewer can close it on the first frame, and no creative can buy
      // itself a hold by asking: the server value is clamped to
      // AppKnobs.imageAdSkipSeconds, which is 0. On one-to-two-minute episodes
      // a hold is the fastest way to lose the viewer. The rewarded ad is a
      // different deal and is not this knob.
      skipSeconds:
          n(j['skipSeconds'], AppKnobs.imageAdSkipSeconds).clamp(0, AppKnobs.imageAdSkipSeconds),
      placement: '${j['placement'] ?? 'home'}',
      everyN: n(j['everyN'], 1).clamp(1, 100),
      maxPerDay: n(j['maxPerDay'], 3).clamp(1, 500),
      repeatSeconds: n(j['repeatSeconds'], 0).clamp(0, 86400),
    );
  }
}

class ImageAdService {
  ImageAdService._();
  static final ImageAdService instance = ImageAdService._();

  final Map<String, int> _triggers = {};
  bool _showing = false;

  /// Pure frequency rule (unit-tested): the Nth trigger of a placement shows
  /// an ad, as long as the daily cap is not reached and none is showing.
  static bool shouldShow({
    required int triggerCount,
    required int everyN,
    required int shownToday,
    required int maxPerDay,
    bool showing = false,
  }) {
    if (showing || everyN < 1) return false;
    if (shownToday >= maxPerDay) return false;
    return triggerCount % everyN == 0;
  }

  Future<List<ImageAd>> _fetch(String placement) async {
    try {
      final d = await ApiClient.instance
          .get('/image-ads', query: {'placement': placement});
      final raw = d['ads'];
      if (raw is! List) return const [];
      return raw
          .whereType<Map>()
          .map((e) => ImageAd.fromJson(Map<String, dynamic>.from(e)))
          .where((a) => a.imageUrl.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  String _dayKey() {
    final n = DateTime.now();
    return '${n.year}-${n.month}-${n.day}';
  }

  final Map<String, DateTime> _lastClosed = {};

  /// Frequency gate. An image ad on Home every few seconds made the app look
  /// cheap: one per session, never sooner than [minGap] after the last one,
  /// and never twice on the same Home visit. The slot, the creative and the
  /// fit are unchanged; this is frequency and placement only.
  ///
  /// [minGap] and [maxPerSession] are the documented defaults. The live values
  /// come from the dashboard (`hero.ads.imageMinGapMinutes` /
  /// `hero.ads.imageMaxPerSession`); a missing key, an API outage or an
  /// out-of-range number falls back to exactly these defaults.
  static const Duration minGap = Duration(minutes: 10);
  static const int maxPerSession = 1;

  static int get _maxPerSessionNow => HeroConfig.imageAdMaxPerSession;
  static Duration get _minGapNow =>
      Duration(minutes: HeroConfig.imageAdMinGapMinutes);

  int _shownThisSession = 0;
  DateTime? _lastShownAt;
  int _homeVisits = 0;

  @visibleForTesting
  void debugCountShown() => _countShown();

  @visibleForTesting
  void debugResetFrequency() {
    _shownThisSession = 0;
    _lastShownAt = null;
    _homeVisits = 0;
  }

  /// Called when the viewer arrives on Home (tab tap or app open), so the
  /// "never twice in a row on the same visit" rule has a visit to count.
  void noteHomeVisit() => _homeVisits++;

  /// True when another image ad may be shown right now.
  /// Set by the tab shell: true only while Home is the visible tab with no
  /// route above it. Asked again right before an ad opens, after every await,
  /// so a tab switch during the fetch (to Games, to a Snake run) cancels the ad.
  bool Function()? gate;

  bool get _gateOpen => gate?.call() ?? true;

  bool get mayShowNow {
    if (_shownThisSession >= _maxPerSessionNow) return false;
    final last = _lastShownAt;
    if (last != null && DateTime.now().difference(last) < _minGapNow) {
      return false;
    }
    return true;
  }

  void _countShown() {
    _shownThisSession++;
    _lastShownAt = DateTime.now();
  }

  /// The repeat path's whole frequency rule, in one place so it can be tested
  /// without a widget: due after the ad's own interval, and under its per-day
  /// count. It deliberately does not consult [mayShowNow], whose once-per-session
  /// and ten-minute rules belong to the app-open and Home-entry ads.
  static bool repeatAllowed({
    required int repeatSeconds,
    DateTime? lastClosed,
    required DateTime now,
    required int shownToday,
    required int maxPerDay,
  }) =>
      shownToday < maxPerDay &&
      repeatDue(repeatSeconds: repeatSeconds, lastClosed: lastClosed, now: now);

  /// True when [ad] repeats and enough time passed since it was last closed.
  static bool repeatDue(
      {required int repeatSeconds,
      DateTime? lastClosed,
      required DateTime now}) {
    if (repeatSeconds <= 0) return false;
    return lastClosed == null ||
        now.difference(lastClosed).inSeconds >= repeatSeconds;
  }

  /// Called every few seconds while Home is on screen. Shows the first Home ad
  /// that has a repeat interval, respecting the daily cap.
  ///
  /// The cadence is the ad's own repeatSeconds (dashboard: 40 s), not the
  /// once-per-session and ten-minute rule in [mayShowNow]. Those exist for the
  /// app-open and Home-entry ads, so first contact with the app does not look
  /// cheap; this one is a repeat he set a number for, and a 40-second interval
  /// that the ten-minute gap then swallows is a setting that does nothing.
  /// The daily cap and the Home-visible gate still apply.
  Future<void> triggerRepeat(BuildContext context,
      {VoidCallback? pause, VoidCallback? resume}) async {
    if (_showing || EpisodeAds.instance.isShowing) return;
    try {
      final ads =
          (await _fetch('home')).where((a) => a.repeatSeconds > 0).toList();
      if (ads.isEmpty || !context.mounted) return;
      final ad = ads.first;
      final now = DateTime.now();
      // First sighting starts the clock: the first repeat comes N seconds after
      // Home is reached, never straight after the app-open ad.
      _lastClosed.putIfAbsent(ad.id, () => now);
      if (!repeatDue(
          repeatSeconds: ad.repeatSeconds,
          lastClosed: _lastClosed[ad.id],
          now: now)) {
        return;
      }
      final p = await SharedPreferences.getInstance();
      final key = 'image_ad_${_dayKey()}_${ad.id}';
      final shownToday = p.getInt(key) ?? 0;
      if (!repeatAllowed(
          repeatSeconds: ad.repeatSeconds,
          lastClosed: _lastClosed[ad.id],
          now: now,
          shownToday: shownToday,
          maxPerDay: ad.maxPerDay)) {
        return;
      }
      if (!_gateOpen || !context.mounted) return;
      _showing = true;
      _countShown();
      await p.setInt(key, shownToday + 1);
      pause?.call();
      if (!context.mounted) return;
      await ImageAdOverlay.show(context, ad);
      _lastClosed[ad.id] = DateTime.now();
      resume?.call();
    } catch (_) {
    } finally {
      _showing = false;
    }
  }

  /// Call at a placement. Shows at most one ad. [pause]/[resume] wrap video.
  Future<void> trigger(BuildContext context, String placement,
      {VoidCallback? pause, VoidCallback? resume}) async {
    if (_showing) return;
    if (!mayShowNow) return;
    try {
      final ads = await _fetch(placement);
      if (ads.isEmpty || !context.mounted) return;
      final count = (_triggers[placement] ?? 0) + 1;
      _triggers[placement] = count;
      final p = await SharedPreferences.getInstance();
      final day = _dayKey();
      final ad = ads[(count - 1) % ads.length];
      final key = 'image_ad_${day}_${ad.id}';
      final shownToday = p.getInt(key) ?? 0;
      if (!shouldShow(
          triggerCount: count,
          everyN: ad.everyN,
          shownToday: shownToday,
          maxPerDay: ad.maxPerDay,
          showing: _showing || EpisodeAds.instance.isShowing)) {
        return;
      }
      if (!_gateOpen || !context.mounted) return;
      _showing = true;
      pause?.call();
      if (!context.mounted) return;
      // Count the show only once the overlay is really on screen, so a failed
      // or pre-empted attempt never burns the daily cap.
      _countShown();
      final shown = ImageAdOverlay.show(context, ad);
      await p.setInt(key, shownToday + 1);
      await shown;
      resume?.call();
    } catch (_) {
      // an ad must never break the app
    } finally {
      _showing = false;
    }
  }
}
