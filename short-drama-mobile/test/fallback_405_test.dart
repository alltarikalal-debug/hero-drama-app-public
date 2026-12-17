import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/firebase/remote_config_service.dart';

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
    // Bundled data may only answer in a build that says it is an offline
    // bundle. These cases are about that build; the last case is about the
    // other one.
    RemoteConfigService.offlineBundleOverride = true;
  });
  tearDown(() {
    FallbackAdapter.baseOverride = null;
    RemoteConfigService.offlineBundleOverride = null;
  });

  Dio dio() {
    final d = Dio(BaseOptions(baseUrl: 'https://static.example.com/api/v1'));
    d.httpClientAdapter = FallbackAdapter(_WrongHost());
    return d;
  }

  // F1 contract (R15-C1/R15-C2), per C2 (c): auth paths are EXEMPT from
  // mock substitution. The pre-F1 version of this case expected the
  // adapter to silently save the profile locally on a 405 host — that
  // "avatar fix" fabricated account state on a wrong host and was
  // removed on purpose. On a wrong host an auth request must fail
  // honestly with the host's real response; no demo identity is ever
  // substituted. (Content paths keep the offline fallback — see the
  // /sponsors case below.)
  test('PATCH /auth/me on a host answering 405 fails honestly (F1: auth '
      'paths are never mock-substituted)', () async {
    await expectLater(
      dio().patch('/auth/me',
          data: {'name': 'Hero', 'image': 'assets/images/hero_logo.png'}),
      throwsA(isA<DioException>()
          .having((e) => e.response?.statusCode, 'statusCode', 405)
          .having((e) => e.response?.data, 'body', '<html>no</html>')),
    );
  });

  // The content path still falls back offline, but the offline payload no
  // longer invents brands: a viewer on a broken host sees no sponsor rather
  // than a made-up one. This asserted 5 while the demo brands existed.
  test('GET /sponsors on a host answering 404 html falls back to no sponsors '
      '(offline bundle only)', () async {
    final r = await dio().get('/sponsors', queryParameters: {'area': 'home'});
    expect(r.data['data']['sponsors'], isA<List>());
    expect((r.data['data']['sponsors'] as List), isEmpty);
  });

  // The other side of the same decision, and the reason it exists: in a build
  // that names a server, a wrong or broken host must surface its own failure.
  // Answering from the bundle is what let a dead backend look like a working
  // app.
  test('a build with a server does NOT answer a failed content request from '
      'the bundle', () async {
    RemoteConfigService.offlineBundleOverride = false;
    await expectLater(
      dio().get('/sponsors', queryParameters: {'area': 'home'}),
      throwsA(isA<DioException>()
          .having((e) => e.response?.statusCode, 'statusCode', 404)),
    );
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
