// The Coin Thief reads the server's machine in a build that has a server.
//
// The client ran its own copy of the thief's state machine over a device-local
// ledger (MockApi), so a win paid 50 coins the account never received and a
// theft took coins that were not the account's. The server has had the same
// machine, on its own clock and its own ledger, and nothing ever called it.
//
// These two cases are a pair on purpose. The first proves the server branch
// posts and renders the server's numbers. The second is the control: in an
// offline bundle the same runtime must NOT post, and the local machine must be
// the one that answers. A test that only ever saw a zero could not tell a
// working detector from one that cannot see anything.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drama_now/services/api/api_client.dart';
import 'package:drama_now/services/firebase/remote_config_service.dart';
import 'package:drama_now/services/thief/coin_thief.dart';
import 'package:drama_now/services/thief/thief_runtime.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Adapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    if (options.path.contains('/thief/state')) {
      return ResponseBody.fromString(
        jsonEncode({
          'data': {
            'enabled': true,
            'day': '2026-12-19',
            'phase': 'robbed',
            'amount': 50,
            'needed': 3,
            'free': false,
            'refundAmount': 12,
            'refundDay': '2026-12-20',
            'spawnAt': '2026-12-19T18:41:00.000Z',
            'balance': 8,
            'history': [
              {
                'day': '2026-12-19',
                'outcome': 'robbed',
                'coins': 50,
                'refund': 12,
                'balanceAfter': 8,
              }
            ],
          }
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return ResponseBody.fromString(
        jsonEncode({
          'error': {'code': 'UNEXPECTED', 'message': options.path}
        }),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    ApiClient.instance.reset();
    ThiefRuntime.instance.useHeroConfig = false;
    ThiefRuntime.instance.config = const ThiefConfig();
    ThiefRuntime.instance.onBalance = null;
    ThiefRuntime.instance.state.value = null;
  });

  tearDown(() {
    ApiClient.instance.reset();
    RemoteConfigService.offlineBundleOverride = null;
    RemoteConfigService.apiBaseUrlOverride = null;
    ThiefRuntime.instance.onBalance = null;
    ThiefRuntime.instance.useHeroConfig = true;
  });

  test('a server build asks the server, renders its state and shows its '
      'balance, and never writes the local ledger', () async {
    RemoteConfigService.offlineBundleOverride = false;
    RemoteConfigService.apiBaseUrlOverride = 'https://server.test';
    final adapter = _Adapter();
    ApiClient.instance.dio.httpClientAdapter = adapter;
    final balances = <int>[];
    ThiefRuntime.instance.onBalance = balances.add;

    await ThiefRuntime.instance.refresh();

    expect(adapter.requests.map((r) => r.path).where((p) => p.contains('/thief/state')),
        hasLength(1),
        reason: 'a build with a server must ask the server for the state');
    final st = ThiefRuntime.instance.state.value;
    expect(st, isNotNull);
    expect(st!.phase, ThiefPhase.robbed,
        reason: 'the card must show the server\'s phase');
    expect(st.amount, 50, reason: 'the amount is the server\'s');
    expect(st.refundAmount, 12);
    expect(st.refundDay, '2026-12-20');
    expect(balances, [8],
        reason: 'the chip must be told the account balance the server wrote');
    expect(ThiefRuntime.instance.history().single.outcome, 'robbed',
        reason: 'the history is the server\'s log');

    // The local machine writes its own keys when it runs. It must not have.
    final p = await SharedPreferences.getInstance();
    expect(p.getString(CoinThief.kState), isNull,
        reason: 'the local thief machine must never run in a server build');
  });

  test('an offline bundle does not post, and the local machine answers',
      () async {
    RemoteConfigService.offlineBundleOverride = true;
    RemoteConfigService.apiBaseUrlOverride = null;
    final adapter = _Adapter();
    ApiClient.instance.dio.httpClientAdapter = adapter;

    await ThiefRuntime.instance.open();

    expect(adapter.requests, isEmpty,
        reason: 'an offline bundle has no server to ask');
    // The control: the local machine is the one that ran.
    final p = await SharedPreferences.getInstance();
    expect(p.getString(CoinThief.kDay), isNotNull,
        reason: 'the offline bundle must still resolve the local machine');
  });
}
