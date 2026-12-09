// A mock that cannot load must never stop a request to a configured server.
//
// The preview build strips assets/mock, so every rootBundle read of them throws
// "Unable to load asset". FallbackAdapter.fetch awaited ensureLoaded() as its
// first statement, so the throw escaped before the real adapter was reached:
// Dio wrapped it as a DioException with a null message, _fromDio turned it into
// ApiException('HTTP_ERROR', 'Request failed') with no status, and the screen
// said "Could not reach the server" while the base was a real origin and
// nothing appeared on the wire.
//
// The same code runs in the release APK, where one missing or corrupt mock
// asset would take out every network call on a user's device.
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:flutter_test/flutter_test.dart';

/// A real adapter that records whether it was reached at all.
class _Recording implements HttpClientAdapter {
  int calls = 0;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    calls++;
    return ResponseBody.fromString('{"ok":true}', 200, headers: {
      Headers.contentTypeHeader: ['application/json'],
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a mock that cannot load does not stop a request to a configured server',
      () async {
    // Every asset read fails, which is what a build without assets/mock does.
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (message) async => null);
    addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));

    FallbackAdapter.baseOverride = 'https://api.example.test';
    addTearDown(() => FallbackAdapter.baseOverride = null);

    final real = _Recording();
    final adapter = FallbackAdapter(real);
    final res = await adapter.fetch(
        RequestOptions(path: 'https://api.example.test/api/v1/me'),
        null,
        null);

    expect(real.calls, 1,
        reason: 'the real adapter was never reached: the mock load threw first, '
            'which is the defect this file exists for');
    expect(res.statusCode, 200);
  });
}
