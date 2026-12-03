import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';

/// Server actions done while the server could not be reached. The offline
/// layer answers them locally (so the screen shows success from local data);
/// replayable ones are also kept here and sent again, in order, the next time
/// the server answers. Only actions that are safe to repeat are queued:
/// game scores (the server applies its own cap and rules), shares and watch
/// progress. Coin spending, unlocks, purchases and sign-in are never queued.
class OfflineQueue {
  OfflineQueue._();
  static final OfflineQueue instance = OfflineQueue._();

  static const _key = 'offline_action_queue_v1';
  static const maxItems = 200;
  bool _flushing = false;

  /// Whether [method] [path] may be queued for later.
  static bool replayable(String method, String path) {
    if (method.toUpperCase() == 'GET') return false;
    return RegExp(r'^/games/(snake|match3)/score$').hasMatch(path) ||
        RegExp(r'^/series/[^/]+/share$').hasMatch(path) ||
        RegExp(r'^/(progress|history|watch-progress)(/.*)?$').hasMatch(path);
  }

  Future<List<Map<String, dynamic>>> _read() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      return [for (final e in jsonDecode(raw) as List) Map<String, dynamic>.from(e as Map)];
    } catch (_) {
      return [];
    }
  }

  Future<void> _write(List<Map<String, dynamic>> l) async {
    await (await SharedPreferences.getInstance()).setString(_key, jsonEncode(l));
  }

  Future<int> length() async => (await _read()).length;

  Future<void> add(String method, String path, Object? data) async {
    final l = await _read();
    l.add({'m': method.toUpperCase(), 'p': path, 'd': data, 't': DateTime.now().toIso8601String()});
    while (l.length > maxItems) {
      l.removeAt(0);
    }
    await _write(l);
  }

  /// Sends queued actions in order. Stops at the first network failure (keeps
  /// the rest). An item the server refuses (4xx) is dropped, since repeating
  /// it cannot succeed. Returns how many were sent.
  Future<int> flush() async {
    if (_flushing) return 0;
    _flushing = true;
    var sent = 0;
    try {
      final l = await _read();
      while (l.isNotEmpty) {
        final it = l.first;
        try {
          await ApiClient.instance.dio.request(
            it['p'] as String,
            data: it['d'],
            options: Options(method: it['m'] as String, extra: {'replay': true}),
          );
          sent++;
        } on DioException catch (e) {
          final code = e.response?.statusCode ?? 0;
          if (code >= 400 && code < 500) {
            // refused: drop it
          } else {
            break; // still offline or server error: keep the rest
          }
        }
        l.removeAt(0);
        await _write(l);
      }
    } finally {
      _flushing = false;
    }
    return sent;
  }
}
