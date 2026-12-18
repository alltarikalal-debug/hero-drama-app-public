import 'package:flutter/foundation.dart';

import 'api/api_client.dart';

/// The links one dashboard card feeds, on both surfaces.
///
/// `GET /site/links` returns the two store URLs and one URL per social network,
/// null for anything the owner has not filled in. The website's end card reads
/// it; the app's social card reads it too, so the owner has one place to put a
/// link instead of two that are supposed to agree with no reason they will.
///
/// The app keeps its own built-in links as the fallback, per link and as a
/// whole. A plane, a dead endpoint or a field the owner cleared must never
/// empty a card that shows links today: an endpoint that answers null for
/// instagram means "nothing in the dashboard", not "stop showing the page the
/// app has always shown".
@immutable
class SiteLinks {
  const SiteLinks({
    this.facebook,
    this.instagram,
    this.x,
    this.tiktok,
    this.youtube,
    this.telegram,
    this.appStore,
    this.googlePlay,
  });

  final String? facebook;
  final String? instagram;
  final String? x;
  final String? tiktok;
  final String? youtube;
  final String? telegram;
  final String? appStore;
  final String? googlePlay;

  /// Reads the payload, keeping only https URLs and turning empty strings into
  /// null. The server already filters both; this is the client refusing to
  /// hand a launcher a `javascript:` or a half-filled field if it ever stops.
  static SiteLinks fromJson(Map<String, dynamic> json) {
    final social = json['social'];
    final s = social is Map ? social : const <String, dynamic>{};
    String? one(Object? v) {
      if (v is! String) return null;
      final t = v.trim();
      if (t.isEmpty) return null;
      return RegExp(r'^https://', caseSensitive: false).hasMatch(t) ? t : null;
    }

    return SiteLinks(
      facebook: one(s['facebook']),
      instagram: one(s['instagram']),
      x: one(s['x']),
      tiktok: one(s['tiktok']),
      youtube: one(s['youtube']),
      telegram: one(s['telegram']),
      appStore: one(json['appStore']),
      googlePlay: one(json['googlePlay']),
    );
  }
}

/// Fetches the links once and tells whoever is listening when they arrive.
///
/// Nothing here throws and nothing blocks a first frame: a failure leaves
/// [links] null, and every reader falls back to its own built-in values.
class SiteLinksService extends ChangeNotifier {
  SiteLinksService._();

  static final SiteLinksService instance = SiteLinksService._();

  SiteLinks? _links;

  /// The endpoint's answer, or null when it has not arrived or did not work.
  SiteLinks? get links => _links;

  Future<void>? _loading;

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final json = await ApiClient.instance
          .get('/site/links')
          .timeout(const Duration(seconds: 4));
      _links = SiteLinks.fromJson(json);
      notifyListeners();
    } catch (e) {
      // Expected offline, and on a build that has no server. The built-in
      // links stay, which is the whole point of the fallback.
      debugPrint('site links unavailable, keeping the built-in ones: $e');
    }
  }

  /// Test hook: forget the answer and the in-flight request.
  @visibleForTesting
  void resetForTest() {
    _links = null;
    _loading = null;
  }
}
