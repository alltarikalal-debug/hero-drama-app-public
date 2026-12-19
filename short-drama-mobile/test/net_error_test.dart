import 'dart:async';
import 'dart:io';

import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/core/net_error.dart';
import 'package:drama_now/services/api/api_exception.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => HeroConfig.apply(null));

  test('offline, slow and server failures are told apart', () {
    expect(classifyNetError(ApiException('OFFLINE', 'x')),
        NetErrorKind.offline);
    expect(classifyNetError(ApiException('TIMEOUT', 'x')),
        NetErrorKind.slow);
    expect(classifyNetError(ApiException('SERVER', 'x')),
        NetErrorKind.server);
    expect(classifyNetError(ApiException('HTTP_ERROR', 'x', statusCode: 503)),
        NetErrorKind.server);
    expect(classifyNetError(const SocketException('no route')),
        NetErrorKind.offline);
    expect(classifyNetError(TimeoutException('too long')), NetErrorKind.slow);
    expect(classifyNetError(ApiException('NOT_FOUND', 'x', statusCode: 404)),
        NetErrorKind.unknown);
  });

  test('every network state has a plain sentence and a retry label', () {
    expect(HeroConfig.networkOfflineTitle(), isNotEmpty);
    expect(HeroConfig.networkOfflineBody(), isNotEmpty);
    expect(HeroConfig.networkSlowTitle(), isNotEmpty);
    expect(HeroConfig.networkSlowBody(), isNotEmpty);
    expect(HeroConfig.networkServerTitle(), isNotEmpty);
    expect(HeroConfig.networkServerBody(), isNotEmpty);
    expect(HeroConfig.networkRetryLabel(), 'Retry');
    expect(HeroConfig.networkSlowSeconds, 8);
  });

  test('dashboard text replaces the default and empty falls back', () {
    HeroConfig.apply({
      'network': {
        'offlineTitle': 'لا يوجد اتصال',
        'offlineBody': 'اتأكد من الشبكة وجرب تاني',
        'slowSeconds': 15,
        'retryLabel': '',
      },
    });
    expect(HeroConfig.networkOfflineTitle(), 'لا يوجد اتصال');
    expect(HeroConfig.networkOfflineBody(), 'اتأكد من الشبكة وجرب تاني');
    expect(HeroConfig.networkSlowSeconds, 15);
    expect(HeroConfig.networkRetryLabel(), 'Retry');
    expect(HeroConfig.networkServerTitle(), isNotEmpty);
  });
}
