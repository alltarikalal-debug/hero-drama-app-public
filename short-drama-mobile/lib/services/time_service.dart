import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

/// Server-anchored clock (U4 upgrade wave).
///
/// Every daily mechanic in the client economy — coin caps, check-in
/// streaks, mission days, the Coin Thief spawn window — used to read the
/// device clock directly (`dayKey(DateTime.now())`), so setting the phone
/// date forward farmed a fresh day. This service is the single time
/// authority those mechanics now read instead:
///
/// * The backend stamps every response with an `X-Server-Time-Ms` header
///   (and exposes `GET /time`); [ApiClient] feeds each stamp to
///   [recordServerEpochMs].
/// * Inside a session, [now] is computed from the last server stamp plus
///   a monotonic [Stopwatch], so changing the device clock mid-session
///   moves nothing.
/// * Across restarts, the persisted offset (server stamp minus the
///   device wall clock at sync time) is restored from SharedPreferences
///   until the first response of the new session re-anchors it.
///
/// When no server has ever answered (pure offline/mock mode) the offset
/// is zero and [now] is the device time — there is no other authority to
/// anchor to, and the real backend remains the final arbiter of its own
/// economy whenever one is connected.
class TimeService {
  TimeService._();

  static final TimeService instance = TimeService._();

  static const String _kOffsetMs = 'time_service_offset_ms';
  static const String _kServerMs = 'time_service_server_ms';

  /// How far a later stamp may lag the anchored expectation before it
  /// counts as stale/replayed. Stamps arrive on live responses, so a
  /// fresh one is generated within moments of its receipt; two minutes
  /// of slack absorbs in-flight and clock-granularity jitter without
  /// letting an old stamp rewind the anchored clock.
  static const int _replayToleranceMs = 2 * 60 * 1000;

  static final Stopwatch _mono = Stopwatch()..start();

  /// Server epoch (ms) at the last accepted stamp, and the monotonic
  /// reading at the same moment.
  int? _syncServerMs;
  int? _syncMonoMs;

  /// Fallback for cold starts: server-minus-device offset at sync time.
  Duration _offset = Duration.zero;

  bool _loadInFlight = false;
  bool _loaded = false;

  /// True once any server stamp has been accepted (this session or a
  /// persisted one).
  bool get hasServerSync => _syncServerMs != null || _offset != Duration.zero;

  /// The current server-anchored instant, as a device-local [DateTime]
  /// (so `dayKey(...)` and hour-of-day logic keep their local meaning,
  /// but the instant itself cannot be farmed by changing the clock).
  DateTime now() {
    _ensureLoaded();
    final serverMs = _syncServerMs;
    if (serverMs != null) {
      final elapsed = _mono.elapsedMilliseconds - (_syncMonoMs ?? 0);
      return DateTime.fromMillisecondsSinceEpoch(serverMs + elapsed);
    }
    return DateTime.now().add(_offset);
  }

  /// Tear-off with the exact shape of [DateTime.now], so existing
  /// `DateTime Function()` clock fields (MockApi, CoinThief) can be
  /// re-pointed at the anchor with no call-site changes.
  static DateTime nowAnchored() => instance.now();

  /// Record a server timestamp (epoch milliseconds) observed just now —
  /// from the `X-Server-Time-Ms` response header or a `GET /time` body.
  ///
  /// Acceptance is about the stamp's FRESHNESS, never the size of its
  /// offset from the device clock (C1 repair): the old rule rejected
  /// any stamp whose offset exceeded 24 h, which permanently locked
  /// out exactly the devices that need anchoring most — a phone
  /// clocked more than a day wrong could never accept a server stamp
  /// again, so its "anchored" clock stayed farmable forever.
  ///
  /// * The first stamp of a session is always accepted, however large
  ///   its offset: it arrives on a live response from our own backend,
  ///   and it is the recovery path for a wrong device clock.
  /// * A later stamp must not move the anchor BACKWARDS: measured
  ///   against the last accepted stamp advanced by the monotonic
  ///   clock, anything older than that (beyond [_replayToleranceMs])
  ///   is a stale or replayed stamp and is rejected. Forward movement
  ///   is always accepted — the monotonic clock can undercount across
  ///   deep sleep, and re-syncing forward is the correct response.
  /// * A non-positive stamp is not a plausible epoch and is rejected.
  void recordServerEpochMs(int serverMs) {
    if (serverMs <= 0) return;
    final last = _syncServerMs;
    if (last != null) {
      final expected =
          last + (_mono.elapsedMilliseconds - (_syncMonoMs ?? 0));
      if (serverMs < expected - _replayToleranceMs) return;
    }
    final deviceMs = DateTime.now().millisecondsSinceEpoch;
    final offsetMs = serverMs - deviceMs;
    _syncServerMs = serverMs;
    _syncMonoMs = _mono.elapsedMilliseconds;
    _offset = Duration(milliseconds: offsetMs);
    unawaited(_persist(serverMs, offsetMs));
  }

  /// Feed a Dio response's headers in; silently ignores responses that
  /// carry no server stamp (e.g. MockApi-synthesized ones).
  void captureFromHeaders(Map<String, List<String>> headers) {
    final values = headers['x-server-time-ms'];
    if (values == null || values.isEmpty) return; // .first on an empty
    // list would throw inside the Dio interceptor (C1 S3).
    final serverMs = int.tryParse(values.first);
    if (serverMs != null) recordServerEpochMs(serverMs);
  }

  Future<void> _persist(int serverMs, int offsetMs) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_kServerMs, serverMs);
      await prefs.setInt(_kOffsetMs, offsetMs);
    } catch (_) {
      // Persistence is a cold-start nicety; a failed write only means the
      // next cold start runs unanchored until its first response lands.
    }
  }

  void _ensureLoaded() {
    if (_loaded || _loadInFlight) return;
    _loadInFlight = true;
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final offsetMs = prefs.getInt(_kOffsetMs);
      // The persisted offset was written only by an accepted live
      // stamp, so it is adopted at ANY size — the >24 h cap that used
      // to gate this was the other half of the C1 inversion, throwing
      // away the saved anchor of exactly the far-wrong devices. Only
      // adopt it if no live stamp has already landed in this session
      // (the live one is fresher by definition).
      if (offsetMs != null && _syncServerMs == null) {
        _offset = Duration(milliseconds: offsetMs);
      }
      _loaded = true;
    } catch (_) {
      // NOT latched (C1 repair): a failed load used to flip the one
      // "started" flag and never retry, leaving the whole session
      // unanchored. _loaded stays false here, so the next now()
      // retries the load.
    } finally {
      _loadInFlight = false;
    }
  }
}
