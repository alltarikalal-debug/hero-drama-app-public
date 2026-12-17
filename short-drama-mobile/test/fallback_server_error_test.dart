// D7: with a real server configured, a 404/405/5xx on an API path must reach
// the caller as an error. It used to be answered from the bundled data, so a
// wrong route looked like a successful claim (that is how /missions/claim and
// /rewards/bubble appeared to work while the backend had neither route).
// The other half must not move: with no server address the app runs on the
// bundle, exactly as the shipped build does. Since the build guard landed,
// "no server address" is only legal in a build that opted in with
// OFFLINE_BUNDLE=true, so the bundle cases below say so out loud; the last
// case is the build that names a server and must not fall back at all.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/firebase/remote_config_service.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.status, this.contentType, this.body);
  final int status;
  final String contentType;
  final String body;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream,
          Future<void>? cancelFuture) async =>
      ResponseBody.fromBytes(Uint8List.fromList(utf8.encode(body)), status, headers: {
        Headers.contentTypeHeader: [contentType],
      });

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async => MockApi.instance.ensureLoaded());
  tearDown(() {
    FallbackAdapter.baseOverride = null;
    RemoteConfigService.offlineBundleOverride = null;
  });

  RequestOptions get(String path) => RequestOptions(path: path, method: 'GET');

  test('no server configured: the bundle answers, as it does today', () async {
    // A build with no address answers from the bundle only when it opted in.
    RemoteConfigService.offlineBundleOverride = true;
    FallbackAdapter.baseOverride = null;
    final adapter = FallbackAdapter(_FakeAdapter(500, 'application/json', '{}'));
    final res = await adapter.fetch(get('/config'), null, null);
    final bytes = <int>[];
    await for (final chunk in res.stream) {
      bytes.addAll(chunk);
    }
    final body = jsonDecode(utf8.decode(bytes)) as Map;
    expect(res.statusCode, 200);
    expect(body, isNotEmpty, reason: 'the bundled /config payload');
  });

  test('a configured server answering 404 in JSON is an error, not the bundle',
      () async {
    FallbackAdapter.baseOverride = 'http://127.0.0.1:9';
    final adapter = FallbackAdapter(_FakeAdapter(
        404, 'application/json', '{"error":{"code":"NOT_FOUND","message":"no such route"}}'));
    // /config is a route the bundle answers, so on the old code this 404 came
    // back as a 200 bundled payload.
    final res = await adapter.fetch(get('/config'), null, null);
    expect(res.statusCode, 404,
        reason: 'the server error must reach the caller, not a bundled success');
  });

  test('a configured server answering 5xx in JSON is an error too', () async {
    FallbackAdapter.baseOverride = 'http://127.0.0.1:9';
    final adapter =
        FallbackAdapter(_FakeAdapter(503, 'application/json', '{"error":{"code":"DOWN"}}'));
    final res = await adapter.fetch(get('/home'), null, null);
    expect(res.statusCode, 503);
  });
}
