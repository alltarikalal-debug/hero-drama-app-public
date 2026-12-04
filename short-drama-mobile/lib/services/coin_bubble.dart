import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/coin_bubble_config.dart';
import '../models/drama/content_type.dart' show DiscoverFilter;
import '../models/drama/series_model.dart';
import 'checkin_streak.dart' show dayKey;
import 'drama/drama_service.dart';

/// Result of one credit on the shared coin ledger. Same fields as the economy
/// lane's CoinGrant (reason: ok | source_cap | daily_ceiling | duplicate).
class CoinGrant {
  const CoinGrant({
    required this.requested,
    required this.granted,
    this.reason = 'ok',
    this.balance,
  });
  final int requested;
  final int granted;
  final String reason;
  final int? balance;
  bool get partial => granted < requested;
}

/// The one seam to the coin ledger. Swap [CoinBubbleService.defaultCredit]
/// for the economy lane's entry point; nothing else changes.
typedef CoinCredit = Future<CoinGrant?> Function({
  required String source,
  required String sourceId,
  required int points,
  int units,
});

/// One dropped bubble.
class CoinBubble {
  CoinBubble({
    required this.id,
    required this.seriesId,
    required this.title,
    required this.posterUrl,
    required this.episodeNumber,
    required this.dropAt,
    this.status = 'open',
  });

  /// Drop time in ms since epoch, as a string. Also the ledger sourceId.
  final String id;
  final String seriesId;
  final String title;
  final String? posterUrl;
  int episodeNumber;
  final int dropAt;

  /// open -> claimed (watch finished, credit pending) -> credited.
  String status;

  DateTime get expiresAt => DateTime.fromMillisecondsSinceEpoch(dropAt)
      .add(const Duration(hours: CoinBubbleConfig.intervalHours));

  Map<String, dynamic> toJson() => {
        'id': id,
        'seriesId': seriesId,
        'title': title,
        'posterUrl': posterUrl,
        'ep': episodeNumber,
        'dropAt': dropAt,
        'status': status,
      };

  static CoinBubble? fromJson(Object? j) {
    if (j is! Map) return null;
    try {
      return CoinBubble(
        id: j['id'] as String,
        seriesId: j['seriesId'] as String,
        title: (j['title'] as String?) ?? '',
        posterUrl: j['posterUrl'] as String?,
        episodeNumber: (j['ep'] as num).toInt(),
        dropAt: (j['dropAt'] as num).toInt(),
        status: (j['status'] as String?) ?? 'open',
      );
    } catch (_) {
      return null;
    }
  }
}

/// What the UI should say after a completion.
class CoinBubbleResult {
  const CoinBubbleResult(this.grant);
  final CoinGrant grant;

  /// Text for the toast, or null when nothing should be shown (duplicate).
  String? get message {
    if (grant.reason == 'duplicate') return null;
    if (grant.granted <= 0) {
      return grant.reason == 'daily_ceiling'
          ? '0 of ${grant.requested} coins · daily max reached'
          : null;
    }
    if (grant.partial) {
      return '+${grant.granted} of ${grant.requested} coins · daily max reached';
    }
    return '+${grant.granted} coins';
  }
}

/// Schedule, pick, claim and persistence for the coin bubble.
class CoinBubbleService {
  CoinBubbleService({
    this.clock = DateTime.now,
    this.catalogue,
    this.credit,
    math.Random? rand,
  }) : _rand = rand ?? math.Random();

  static final CoinBubbleService instance = CoinBubbleService();

  DateTime Function() clock;

  /// Test hook; default reads the app catalogue (same source as Discover).
  Future<List<SeriesModel>> Function()? catalogue;
  CoinCredit? credit;
  final math.Random _rand;

  static const _key = 'coin_bubble_v1';

  /// The bubble on screen, or null.
  final ValueNotifier<CoinBubble?> current = ValueNotifier<CoinBubble?>(null);

  /// Set after a credit lands; the layer shows it once and clears it.
  final ValueNotifier<CoinBubbleResult?> result =
      ValueNotifier<CoinBubbleResult?>(null);

  SharedPreferences? _p;
  CoinBubble? _cur;
  List<String> _seen = [];
  String? _lastSeries;
  int? _lastDrop;
  int? _firstSeen;
  int? _lastOpen;
  String _day = '';
  int _dayN = 0;
  final Set<String> _done = {}; // bubble ids already paid out (idempotence)
  String? _watching; // bubble id the player was opened for
  DateTime? _watchStart;
  bool _ticking = false;
  bool _inited = false;

  @visibleForTesting
  void resetForTest() {
    _p = null;
    _cur = null;
    _seen = [];
    _lastSeries = null;
    _lastDrop = null;
    _firstSeen = null;
    _lastOpen = null;
    _day = '';
    _dayN = 0;
    _done.clear();
    _watching = null;
    _watchStart = null;
    _inited = false;
    current.value = null;
    result.value = null;
  }

  Future<void> init() async {
    if (_inited) return;
    _inited = true;
    _p = await SharedPreferences.getInstance();
    try {
      final m = jsonDecode(_p!.getString(_key) ?? '{}') as Map;
      _cur = CoinBubble.fromJson(m['cur']);
      _seen = [for (final e in (m['seen'] as List? ?? const [])) '$e'];
      _lastSeries = m['last'] as String?;
      _lastDrop = (m['lastDrop'] as num?)?.toInt();
      _firstSeen = (m['firstSeen'] as num?)?.toInt();
      _lastOpen = (m['lastOpen'] as num?)?.toInt();
      _day = (m['day'] as String?) ?? '';
      _dayN = (m['dayN'] as num?)?.toInt() ?? 0;
      _done.addAll([for (final e in (m['done'] as List? ?? const [])) '$e']);
    } catch (_) {}
    final now = clock();
    _firstSeen ??= now.millisecondsSinceEpoch;
    _lastOpen = now.millisecondsSinceEpoch;
    await _save();
    _publish();
  }

  Future<void> _save() async {
    // Keep the idempotence list short: only recent ids matter.
    final done = _done.toList();
    final keep = done.length > 40 ? done.sublist(done.length - 40) : done;
    await _p?.setString(
        _key,
        jsonEncode({
          'cur': _cur?.toJson(),
          'seen': _seen,
          'last': _lastSeries,
          'lastDrop': _lastDrop,
          'firstSeen': _firstSeen,
          'lastOpen': _lastOpen,
          'day': _day,
          'dayN': _dayN,
          'done': keep,
        }));
  }

  /// Only an open, unexpired bubble is shown. A collected one never renders.
  void _publish() {
    final c = _cur;
    final live = c != null &&
        c.status == 'open' &&
        clock().isBefore(c.expiresAt) &&
        !_done.contains(c.id);
    current.value = live ? c : null;
  }

  /// Pure: whether a local notification may fire for a new drop. The app is
  /// quiet for [CoinBubbleConfig.notifyQuietHours] hours before one is sent.
  static bool notifyAllowed(DateTime now, DateTime? lastOpen) =>
      lastOpen == null ||
      now.difference(lastOpen) >=
          const Duration(hours: CoinBubbleConfig.notifyQuietHours);

  bool get notifyDue => notifyAllowed(
      clock(),
      _lastOpen == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(_lastOpen!));

  /// Pure: next series id, cycling the whole library before any repeat and
  /// never repeating the previous pick across the cycle seam.
  static ({String id, List<String> seen}) pickSeries(
      List<String> ids, List<String> seen, String? last, math.Random r) {
    var pool = [
      for (final i in ids)
        if (!seen.contains(i)) i
    ];
    var seenOut = List<String>.from(seen);
    if (pool.isEmpty) {
      seenOut = [];
      pool = [
        for (final i in ids)
          if (ids.length < 2 || i != last) i
      ];
    }
    final id = pool[r.nextInt(pool.length)];
    return (id: id, seen: [...seenOut, id]);
  }

  /// Retry pending credits, then drop a new bubble if one is due.
  Future<void> tick() async {
    if (!_inited || _ticking) return;
    _ticking = true;
    try {
      final c = _cur;
      if (c != null && c.status == 'claimed') await _pay(c);
      final now = clock();
      final cur = _cur;
      final stale = cur == null || !now.isBefore(cur.expiresAt);
      if (stale) {
        final dueAt = _lastDrop == null
            ? _firstSeen! + CoinBubbleConfig.firstDropDelaySeconds * 1000
            : _lastDrop! + CoinBubbleConfig.intervalHours * 3600 * 1000;
        if (now.millisecondsSinceEpoch >= dueAt) {
          await _drop(now);
        } else if (cur != null) {
          // Expired and uncollected: gone until the next drop.
          _cur = null;
          await _save();
        }
      }
      _publish();
    } finally {
      _ticking = false;
    }
  }

  final Map<String, SeriesModel> _cache = {};

  /// Series for the current bubble, from the last catalogue read.
  SeriesModel? seriesFor(String id) => _cache[id];

  Future<List<SeriesModel>> _catalogue() async {
    final f = catalogue;
    if (f != null) return f();
    final out = <SeriesModel>[];
    final seen = <String>{};
    for (var off = 0; off < 2000; off += 100) {
      final res = await DramaService.instance
          .fetchDiscoverPage(DiscoverFilter.popular, limit: 100, offset: off);
      // A failed page stops the crawl with what accumulated; _drop treats
      // a short catalogue as "try again next tick", as it always has.
      if (res.isFailure) break;
      final page = res.requireValue;
      for (final s in page.items) {
        if (seen.add(s.id)) out.add(s);
      }
      if (!page.hasMore) break;
    }
    return out;
  }

  Future<void> _drop(DateTime now) async {
    final cat = await _catalogue();
    if (cat.isEmpty) return; // try again next tick
    for (final s in cat) {
      _cache[s.id] = s;
    }
    final pick = pickSeries([for (final s in cat) s.id], _seen, _lastSeries, _rand);
    final s = _cache[pick.id]!;
    final eps = s.totalEpisodes < 1 ? 1 : s.totalEpisodes;
    _seen = pick.seen;
    _lastSeries = s.id;
    _lastDrop = now.millisecondsSinceEpoch;
    _cur = CoinBubble(
      id: '${now.millisecondsSinceEpoch}',
      seriesId: s.id,
      title: s.title,
      posterUrl: s.posterUrl,
      episodeNumber: 1 + _rand.nextInt(eps),
      dropAt: now.millisecondsSinceEpoch,
    );
    await _save();
  }

  /// The viewer opened the episode inside [b]. Starts the watch clock.
  void beginWatch(CoinBubble b) {
    _watching = b.id;
    _watchStart = clock();
  }

  /// Called by the player when an episode reaches its end. Returns true when it
  /// paid (or queued) the bubble.
  Future<bool> onEpisodeComplete(
      {required String seriesId, required int episodeNumber}) async {
    final c = _cur;
    if (!_inited || c == null) return false;
    if (c.status != 'open' || _done.contains(c.id)) return false;
    if (c.seriesId != seriesId || c.episodeNumber != episodeNumber) return false;
    if (_watching != c.id || _watchStart == null) return false;
    final now = clock();
    // Opened before it expired, and really watched for a while.
    if (!_watchStart!.isBefore(c.expiresAt)) return false;
    if (now.difference(_watchStart!).inSeconds <
        CoinBubbleConfig.minWatchSeconds) {
      return false;
    }
    final today = dayKey(now);
    if (_day != today) {
      _day = today;
      _dayN = 0;
    }
    if (_dayN >= CoinBubbleConfig.maxPerDay) return false;
    // Persist BEFORE paying: a crash between the two cannot pay twice. A
    // 'claimed' bubble is retried by tick().
    c.status = 'claimed';
    _dayN += 1;
    _watching = null;
    await _save();
    _publish();
    await _pay(c);
    return true;
  }

  Future<void> _pay(CoinBubble c) async {
    final f = credit ?? defaultCredit;
    CoinGrant? g;
    try {
      g = await f(
          source: CoinBubbleConfig.source,
          sourceId: c.id,
          points: CoinBubbleConfig.reward,
          units: 1);
    } catch (_) {}
    if (g == null) return; // stays 'claimed', retried on the next tick
    c.status = 'credited';
    _done.add(c.id);
    await _save();
    _publish();
    result.value = CoinBubbleResult(g);
  }

  /// Default: the existing coin ledger (mock_api._credit) through the same
  /// DramaService seam every other earn path uses.
  static Future<CoinGrant?> defaultCredit({
    required String source,
    required String sourceId,
    required int points,
    int units = 0,
  }) async {
    // Null = no grant: a refused claim, or a failed call (the bubble
    // layer retries failed grants — the typed result keeps the two
    // distinguishable for any caller that needs to know).
    final r = (await DramaService.instance
            .claimBubbleCoins(sourceId: sourceId, points: points))
        .valueOrNull;
    if (r == null) return null;
    return CoinGrant(
        requested: points,
        granted: r.coins,
        reason: r.duplicate ? 'duplicate' : 'ok',
        balance: r.balance);
  }
}
