import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drama_now/services/api/api_client.dart';
import 'package:drama_now/services/drama/drama_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// The rewarded-ad claim presents a single-use session token minted when the
/// ad starts. The client used to drop that token before sending the claim, so
/// a claim that never reached the server (offline, timeout) lost it: the user
/// had watched the ad, got nothing, and the retry could only be a bare claim
/// the server refuses. The token is now dropped only once the claim settles.
class _Adapter implements HttpClientAdapter {
  _Adapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions) handler;
  final List<Map<String, dynamic>> bodies = [];

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) {
    final data = options.data;
    bodies.add(data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{});
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _json(Object body) => ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(ApiClient.instance.reset);
  tearDown(ApiClient.instance.reset);

  test('the session token survives a claim that never reached the server',
      () async {
    ApiClient.instance.dio.httpClientAdapter =
        _Adapter((_) async => _json({
              'data': {'success': true, 'adToken': 'tok-1'},
            }));
    await DramaService.instance.beginAdSession();

    // The claim cannot be sent at all.
    ApiClient.instance.dio.httpClientAdapter = _Adapter((o) async {
      throw DioException(
        requestOptions: o,
        type: DioExceptionType.connectionError,
        message: 'offline',
      );
    });
    final failed = await DramaService.instance.claimAdReward(5);
    expect(failed.isFailure, isTrue, reason: 'no answer means no credit');

    // The retry still holds the token the ad session minted.
    final retry = _Adapter((_) async => _json({
          'data': {'success': true, 'coins': 5},
        }));
    ApiClient.instance.dio.httpClientAdapter = retry;
    final ok = await DramaService.instance.claimAdReward(5);
    expect(ok.isSuccess, isTrue);
    expect(ok.valueOrNull, 5);
    expect(retry.bodies.single['adToken'], 'tok-1',
        reason: 'the token must be presented by the retry that earns the coins');

    // Once the claim settled the token is spent and is not replayed.
    final next = _Adapter((_) async => _json({
          'data': {'success': true, 'coins': 5},
        }));
    ApiClient.instance.dio.httpClientAdapter = next;
    await DramaService.instance.claimAdReward(5);
    expect(next.bodies.single.containsKey('adToken'), isFalse);
  });
}
