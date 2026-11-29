import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'package:drama_now/services/firebase/remote_config_service.dart';

/// Offline "mock data" mode.
///
/// The full library (series, genres, home sections, shorts, rewards) ships
/// inside the app as JSON assets captured from the real backend, so the app
/// shows content with no server. Every request goes to the real server when
/// `api_base_url` is set and reachable; otherwise it is answered from here.
const String kSampleVideoUrl = 'asset:assets/mock/sample.mp4';

class MockApi {
  MockApi._();
  static final MockApi instance = MockApi._();

  List<Map<String, dynamic>> _series = const [];
  Map<String, Map<String, dynamic>> _byId = const {};
  List<Map<String, dynamic>> _home = const [];
  final Map<String, dynamic> _raw = {};
  bool _loaded = false;
  Future<void>? _loading;

  Future<void> ensureLoaded() => _loading ??= _load();

  Future<dynamic> _asset(String name) async =>
      jsonDecode(await rootBundle.loadString('assets/mock/$name.json'));

  Future<void> _load() async {
    _series = ((await _asset('series')) as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    _byId = {for (final s in _series) s['id'] as String: s};
    _home = ((await _asset('home')) as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    for (final n in [
      'config', 'genres', 'rewards', 'notifications', 'shorts', 'me', 'auth'
    ]) {
      _raw[n] = await _asset(n);
    }
    _loaded = true;
  }

  Map<String, dynamic> _episode(String seriesId) => {
        'id': '$seriesId-ep1',
        'seriesId': seriesId,
        'seasonId': '$seriesId-s1',
        'seasonNumber': 1,
        'episodeNumber': 1,
        'title': 'Episode 1 (sample)',
        'description': 'Sample episode.',
        'thumbnailUrl': null,
        'durationSeconds': 50,
        'isFree': true,
        'coinCost': 0,
        'isVipOnly': false,
        'isUnlocked': true,
        'publishedAt': '2026-11-29T00:00:00.000Z',
        'viewCount': 0,
        'sortOrder': 1,
      };

  List<Map<String, dynamic>> _take(Iterable<Map<String, dynamic>> it, int n) =>
      it.take(n).toList();

  /// Returns the JSON body for [method] [path], or null when unknown.
  Map<String, dynamic>? respond(
      String method, String path, Map<String, dynamic> query) {
    if (!_loaded) return null;
    final p = path.startsWith('/') ? path : '/$path';
    Map<String, dynamic> ok(Object data) => {'data': data};
    if (method != 'GET') {
      if (p == '/auth/firebase' || p == '/auth/refresh' || p == '/auth/relink') {
        return ok(_raw['auth']);
      }
      if (p == '/auth/logout') return ok({'ok': true});
      if (p == '/rewards/checkin') return ok({'coins': 10, 'balance': 40});
      if (p.endsWith('/rate')) return ok({'myRating': 5, 'ratingAvg': 5, 'ratingCount': 1});
      if (p.endsWith('/comments')) return ok({'comment': null});
      return ok({'ok': true});
    }
    final limit = int.tryParse('${query['limit'] ?? ''}') ?? 40;
    switch (p) {
      case '/config':
        return ok(_raw['config']);
      case '/categories':
        return ok(_raw['genres']);
      case '/auth/me':
        return ok(_raw['me']);
      case '/me/coins':
        return ok({'balance': 30});
      case '/rewards':
        return ok(_raw['rewards']);
      case '/notifications':
        return ok(_raw['notifications']);
      case '/shorts':
        return ok(_raw['shorts']);
      case '/home':
        return ok({
          'sections': [
            for (final s in _home)
              {
                for (final e in s.entries)
                  if (e.key != 'ids') e.key: e.value,
                'series': [
                  for (final id in (s['ids'] as List)) _byId[id as String]
                ]
              }
          ]
        });
      case '/for-you':
      case '/discover':
        return ok({'series': _take(_series, limit)});
      case '/search':
        final q = '${query['q'] ?? ''}'.toLowerCase();
        return ok({
          'series': _take(
              _series.where((s) =>
                  '${s['title']}'.toLowerCase().contains(q) ||
                  '${s['synopsis']}'.toLowerCase().contains(q)),
              limit)
        });
    }
    if (p.startsWith('/series/')) {
      final parts = p.split('/'); // ['', 'series', id, ...]
      final id = parts[2];
      final s = _byId[id];
      if (parts.length == 3) {
        if (s == null) return null;
        final i = _series.indexOf(s);
        return ok({
          'series': s,
          'cast': [],
          'related': _take(_series.skip(i + 1), 6),
          'isFavorite': false,
          'isFollowing': false,
          'isLiked': false,
        });
      }
      if (parts[3] == 'episodes') return ok({'episodes': [_episode(id)]});
      if (parts[3] == 'comments') return ok({'items': []});
      if (parts[3] == 'my-rating') return ok({'myRating': 0});
    }
    if (p.startsWith('/episodes/') && p.endsWith('/playback')) {
      return ok({
        'videoUrl': kSampleVideoUrl,
        'qualities': [
          {'label': '720p', 'url': kSampleVideoUrl}
        ],
        'captionLanguages': [],
      });
    }
    if (p.startsWith('/series') || p.startsWith('/genres')) {
      return ok({'series': _take(_series, limit)});
    }
    if (p == '/me/library/my-list') return ok({'series': []});
    if (p.startsWith('/me/library/history')) return ok({'episodes': []});
    if (p == '/me/library/history' || p == '/me/watch-history') return ok({'items': []});
    if (p == '/user/orders') return ok({'orders': []});
    return null;
  }
}

/// Wraps the real HTTP adapter. With no server address, or when the server
/// cannot be reached, requests are answered by [MockApi].
class FallbackAdapter implements HttpClientAdapter {
  FallbackAdapter(this._real);
  final HttpClientAdapter _real;

  @override
  void close({bool force = false}) => _real.close(force: force);

  ResponseBody? _mock(RequestOptions o) {
    final path = o.path.startsWith('http')
        ? Uri.parse(o.path).path.replaceFirst('/api/v1', '')
        : o.path;
    final body = MockApi.instance
        .respond(o.method.toUpperCase(), path, o.queryParameters);
    final status = body == null ? 404 : 200;
    final map = body ??
        {
          'error': {'code': 'NOT_FOUND', 'message': 'Offline library: no data for $path'}
        };
    return ResponseBody.fromBytes(
      Uint8List.fromList(utf8.encode(jsonEncode(map))),
      status,
      headers: {
        Headers.contentTypeHeader: ['application/json']
      },
    );
  }

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    await MockApi.instance.ensureLoaded();
    if (RemoteConfigService.instance.apiBaseUrl.isEmpty) {
      return _mock(options)!;
    }
    try {
      return await _real.fetch(options, requestStream, cancelFuture);
    } on DioException catch (e) {
      final t = e.type;
      if (t == DioExceptionType.connectionError ||
          t == DioExceptionType.connectionTimeout ||
          t == DioExceptionType.receiveTimeout ||
          t == DioExceptionType.sendTimeout) {
        return _mock(options)!;
      }
      rethrow;
    }
  }
}
