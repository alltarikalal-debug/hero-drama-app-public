// The Arena settles on the server, and the card and the chip show the server's
// numbers.
//
// The Arena used to settle into MockApi, the offline ledger, in a build with a
// server: the coins never reached the account, died with a reinstall, and the
// mock feed then pinned the header chip to a device-local number. The server's
// route already worked - GET /arena/opponents issues the match, POST
// /arena/matches/settle derives the outcome from its own credited-watch ledger
// and pays through grantCoins - and the client simply never called it.
//
// This drives the real widget against a fake transport and asserts four things
// that are only true if the round went through the server:
//   * the settle request was actually sent, with the round the server issued;
//   * the coins on the card are the server's number, not a local rate;
//   * the account balance is the server's balance;
//   * the local coin door was never called.
// The first and the last are the ones that fail on the old code.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/models/user/user_model.dart';
import 'package:drama_now/presentation/arena/arena_duel_stage.dart';
import 'package:drama_now/presentation/arena/arena_match_screen.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/api/api_client.dart';
import 'package:drama_now/services/arena/arena_watch_clock.dart';
import 'package:drama_now/services/firebase/remote_config_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Records every request and answers the two Arena routes. Anything else is a
/// failure the test will see, not an empty success.
class _Adapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    if (options.path.contains('/arena/opponents')) {
      return _json({
        'data': {
          'roundKey': 'rk-9',
          'opponents': [
            {'id': 'op-7', 'name': 'Frost', 'charId': 'frost'},
          ],
        },
      });
    }
    if (options.path.contains('/arena/matches/settle')) {
      return _json({
        'data': {
          'success': true,
          'duplicate': false,
          'outcome': 'win',
          'countedViews': 3,
          'minutes': 3,
          // Deliberately unlike anything a local rate would produce: the old
          // code paid episodes x rate from the mock ledger, so a card reading
          // 128 can only have come from this response.
          'coins': 128,
          'balance': 58,
          'coinsToday': 128,
          'ceiling': 2400,
        },
      });
    }
    return _json({
      'error': {'code': 'UNEXPECTED', 'message': options.path}
    });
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

UserModel _profile(int coins) => UserModel.fromApi(
      <String, dynamic>{'id': 'guest-1', 'coinBalance': coins},
      firebaseUid: 'guest',
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    ApiClient.instance.reset();
    // A build that names a server, which is the case this test is about.
    RemoteConfigService.offlineBundleOverride = false;
    RemoteConfigService.apiBaseUrlOverride = 'https://server.test';
    ArenaDuelStage.animate = false;
  });

  tearDown(() {
    ApiClient.instance.reset();
    RemoteConfigService.offlineBundleOverride = null;
    RemoteConfigService.apiBaseUrlOverride = null;
    ArenaDuelStage.animate = true;
  });

  testWidgets('a round in a server build posts to the settle route and shows '
      'the server\'s coins and balance', (t) async {
    final adapter = _Adapter();
    ApiClient.instance.dio.httpClientAdapter = adapter;

    HeroConfig.apply({
      'arena': {'episodesPerRound': 3}
    });
    t.view.physicalSize = const Size(1080, 2600);
    t.view.devicePixelRatio = 2.5;
    addTearDown(t.view.reset);

    await ArenaWatchClock.instance.ensureLoaded();
    final now = DateTime(2026, 12, 19, 20);
    ArenaWatchClock.clock = () => now;

    // The account as it stands before the round: 30 coins, the mock default.
    final provider = UserProvider.withProfile(_profile(30));
    // Every call of the local coin door is recorded. In a server build there
    // must be none.
    final localPaid = <String>[];

    await t.pumpWidget(ChangeNotifierProvider<UserProvider>.value(
      value: provider,
      child: MaterialApp(
        home: ArenaMatchScreen(
          opponentName: 'Frost',
          opponentPower: 0,
          modeTitle: 'Groups',
          modeId: 'groups',
          credit: ({
            required String source,
            required String sourceId,
            required int points,
            required String type,
          }) {
            localPaid.add(source);
            return (granted: points, ceiling: 2400, totalToday: points);
          },
        ),
      ),
    ));

    // Let the deal land before the round ends, so the settle has a round to
    // settle rather than finding none.
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 80));
    }
    expect(
        adapter.requests.any((r) => r.path.contains('/arena/opponents')), isTrue,
        reason: 'the screen must ask the server for the round it is playing');

    // The viewer finishes the round.
    for (var i = 0; i < 3; i++) {
      ArenaWatchClock.instance.onEpisodeComplete(
          episodeId: 'ep$i',
          seriesId: 's1',
          runtimeSeconds: 75,
          playedSeconds: 75);
    }
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }

    final settles = adapter.requests
        .where((r) => r.path.contains('/arena/matches/settle'))
        .toList();
    expect(settles, isNotEmpty,
        reason: 'a round in a server build must settle through the server');
    final body = settles.first.data as Map;
    expect(body['roundKey'], 'rk-9',
        reason: 'the settle must name the round the server issued');
    expect(body['sourceId'], 'arena-round:rk-9');
    expect(body['opponentId'], 'op-7',
        reason: 'settling a different opponent would be a different round');
    expect(body['mode'], 'groups');

    expect(localPaid, isEmpty,
        reason: 'the local coin door must never pay in a server build');

    // The card renders the server's coins.
    final coins = find.byKey(const ValueKey('arena-result-coins'));
    expect(coins, findsOneWidget,
        reason: 'the settled card must show what the round paid');
    expect((coins.evaluate().single.widget as Text).data, contains('128'),
        reason: 'the coins on the card are the server\'s, not a local rate');

    // And the account holds the server's balance, not a local sum of it.
    expect(provider.user?.coinBalance, 58,
        reason: 'the account balance must be the number the server wrote');

    await t.pump(const Duration(seconds: 2));
  });
}
