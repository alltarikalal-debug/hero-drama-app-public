import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/services/api/mock_api.dart';

/// A host that is not our API: 405 for PATCH, 404 html for GET.
class _WrongHost implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}
  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s,
      Future<void>? c) async {
    final patch = o.method == 'PATCH';
    return ResponseBody.fromString('<html>no</html>', patch ? 405 : 404,
        headers: {
          Headers.contentTypeHeader: ['text/html']
        });
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FallbackAdapter.baseOverride = 'https://static.example.com';
  });
  tearDown(() => FallbackAdapter.baseOverride = null);

  Dio dio() {
    final d = Dio(BaseOptions(baseUrl: 'https://static.example.com/api/v1'));
    d.httpClientAdapter = FallbackAdapter(_WrongHost());
    return d;
  }

  test('PATCH /auth/me on a host answering 405 saves locally (avatar fix)',
      () async {
    final r = await dio().patch('/auth/me',
        data: {'name': 'Hero', 'image': 'assets/images/hero_logo.png'});
    expect(r.statusCode, 200);
    expect(r.data['data']['user']['photoUrl'], 'assets/images/hero_logo.png');
  });

  test('GET /sponsors on a host answering 404 html serves offline sponsors',
      () async {
    final r = await dio().get('/sponsors', queryParameters: {'area': 'home'});
    expect((r.data['data']['sponsors'] as List).length, 5);
  });

  test('a real JSON API error is not masked', () {
    expect(
        FallbackAdapter.looksLikeApi(400, {
          Headers.contentTypeHeader: ['application/json']
        }),
        isTrue);
    expect(FallbackAdapter.looksLikeApi(405, {}), isFalse);
    expect(
        FallbackAdapter.looksLikeApi(200, {
          Headers.contentTypeHeader: ['text/html']
        }),
        isFalse);
  });
  // jsonEncode import kept for clarity of body shapes
  test('sanity', () => expect(jsonEncode({'a': 1}), '{"a":1}'));
}
