import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import '../checkin_streak.dart' show dayKey;
import 'mission_board.dart';
import 'mission_catalog.dart';
import 'watch_log.dart';
import 'watch_snapshot.dart';

/// Outcome of a claim tap.
class ClaimResult {
  const ClaimResult({
    required this.paid,
    this.coins = 0,
    this.balance,
    this.message,
  });

  /// True only when coins were credited by this call.
  final bool paid;
  final int coins;
  final int? balance;

  /// Why nothing was paid, when nothing was.
  final String? message;
}

/// Missions: reads the watch seam, builds the board, pays claims into the one
/// coin ledger.
///
/// Coins never live in prefs here. The claim goes through
/// `POST /rewards/missions/:slug/claim`, which the backend serves
/// (backend/src/routes.js) and the offline mock mirrors (mock_api.dart); both
/// pay through the same coin door every other earn path uses, so the header
/// chip, the wallet history and the missions screen all read one balance. A pref balance that nothing displays would be a toast that lies.
///
/// The only thing kept locally is the claims journal: which mission was paid
/// in which period, and how many coins, so the button cannot pay twice and the
/// screen can say how much came from missions today.
class MissionService extends ChangeNotifier {
  MissionService._();

  static final MissionService instance = MissionService._();

  static const String _kClaims = 'missions_claims_v1';

  /// Claim entries kept (newest last). One per mission per period.
  static const int _keepClaims = 200;

  /// The board right now.
  Future<MissionBoard> board({DateTime? at}) async {
    final now = at ?? DateTime.now();
    final p = await SharedPreferences.getInstance();
    final claims = _readClaims(p);
    final source = WatchLog.instance.source;
    final snapshots = <MissionScope, WatchSnapshot>{
      MissionScope.daily: await source.forDay(now),
      MissionScope.weekly: await source.forWeek(now),
      MissionScope.lifetime: await source.lifetime(),
    };
    return buildBoard(
      snapshots: snapshots,
      claimedKeys: claims.keys.toSet(),
      now: now,
      coinsEarnedToday: _coinsPaidOn(claims, dayKey(now)),
    );
  }

  /// Pays a finished mission through the coin ledger.
  ///
  /// Idempotent twice over: the claims journal refuses a second tap, and the
  /// ledger route refuses a second claim for the same period key.
  Future<ClaimResult> claim(MissionStatus status, {DateTime? at}) async {
    final now = at ?? DateTime.now();
    final p = await SharedPreferences.getInstance();
    final claims = _readClaims(p);
    if (claims.containsKey(status.claimKey)) {
      return const ClaimResult(paid: false, message: 'Already claimed.');
    }
    if (!status.claimable) {
      return const ClaimResult(paid: false, message: 'Not finished yet.');
    }

    try {
      // The route the backend actually serves. It pays the mission row it
      // holds and dedupes on slug+today, so nothing about the payout is
      // decided by the client; the mock mirrors it from the same catalogue.
      final Map<String, dynamic> response;
      try {
        final period =
            status.claimKey.substring(status.claimKey.indexOf('|') + 1);
        response = await ApiClient.instance
            .post('/rewards/missions/${Uri.encodeComponent(status.def.id)}/claim', data: {
          // The server pays its own mission row and ignores these; the offline
          // mock needs them to replay the board's claim key and period.
          'slug': status.def.id,
          'key': status.claimKey,
          'coins': status.def.coins,
          'period': period,
          'daily': status.def.scope == MissionScope.daily,
        });
      } on ApiException catch (e) {
        if (e.code == 'ALREADY_CLAIMED') {
          return const ClaimResult(paid: false, message: 'Already claimed.');
        }
        if (e.code == 'MISSION_INCOMPLETE') {
          return const ClaimResult(paid: false, message: 'Not finished yet.');
        }
        rethrow;
      }
      final balance = (response['balance'] as num?)?.toInt();
      // What the ledger actually paid, never the requested amount. Nothing
      // paid means nothing recorded and nothing shown.
      final granted = (response['coins'] as num?)?.toInt() ?? 0;
      if (response['success'] != true || granted <= 0) {
        // Only a cap is worth telling the player about; a duplicate is silent.
        final reason = response['reason'];
        return ClaimResult(
          paid: false,
          balance: balance,
          message: (reason == 'source_cap' || reason == 'daily_ceiling')
              ? 'Daily coin limit reached'
              : null,
        );
      }
      await _writeClaim(p, claims, status.claimKey, granted, dayKey(now));
      notifyListeners();
      return ClaimResult(
        paid: true,
        coins: granted,
        balance: balance,
      );
    } catch (_) {
      // No credit, no claim recorded: the button stays live and nothing is
      // silently marked as paid.
      return const ClaimResult(
        paid: false,
        message: 'Could not reach your coin balance. Try again.',
      );
    }
  }

  /// Mission coins paid today (all scopes).
  Future<int> coinsEarnedToday({DateTime? at}) async {
    final now = at ?? DateTime.now();
    final p = await SharedPreferences.getInstance();
    return _coinsPaidOn(_readClaims(p), dayKey(now));
  }

  /// Compact numbers for the entry card: how much of today is done and how
  /// many coins are waiting.
  Future<({int done, int total, int coins})> summary({DateTime? at}) async {
    final board = await this.board(at: at);
    final daily = board.daily;
    return (
      done: daily.where((s) => s.complete).length,
      total: daily.length,
      coins: board.claimableCoins,
    );
  }

  // --- claims journal ------------------------------------------------------
  // claimKey -> {'coins': int, 'at': 'YYYY-MM-DD'}. A record of what was paid,
  // never a balance: the balance lives in the ledger.

  Map<String, Map<String, dynamic>> _readClaims(SharedPreferences p) {
    final raw = p.getString(_kClaims);
    if (raw == null || raw.isEmpty) return <String, Map<String, dynamic>>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final out = <String, Map<String, dynamic>>{};
        decoded.forEach((k, v) {
          if (v is Map) out['$k'] = Map<String, dynamic>.from(v);
        });
        return out;
      }
    } catch (_) {
      // A truncated journal reads as empty; the ledger route still refuses a
      // second payment for the same period.
    }
    return <String, Map<String, dynamic>>{};
  }

  Future<void> _writeClaim(SharedPreferences p,
      Map<String, Map<String, dynamic>> claims, String key, int coins, String day) async {
    claims[key] = <String, dynamic>{'coins': coins, 'at': day};
    if (claims.length > _keepClaims) {
      final keys = claims.keys.toList();
      for (final old in keys.take(claims.length - _keepClaims)) {
        claims.remove(old);
      }
    }
    await p.setString(_kClaims, jsonEncode(claims));
  }

  int _coinsPaidOn(Map<String, Map<String, dynamic>> claims, String day) {
    var total = 0;
    for (final entry in claims.values) {
      if (entry['at'] == day) {
        total += (entry['coins'] as num?)?.toInt() ?? 0;
      }
    }
    return total;
  }
}
