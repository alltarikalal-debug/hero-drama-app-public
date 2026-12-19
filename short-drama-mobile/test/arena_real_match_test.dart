// A real opponent, end to end: the round is the server's, the id settles, and
// the "simulated" line is nowhere on a real pairing.
//
// The old code looked the opponent up by name against the issued cast. The
// names on screen come from the app's own fighters (Thunder, Viper...) and the
// server's cast is its own list (Kairo, Layla...), so the lookup never matched,
// the round went local-only and paid nothing - for every player, every round.
// A real pairing could not match at all, because a real player was never in the
// cast to begin with.
//
// What this pins:
//   * with the round handed down by the lobby, the settle posts that exact id;
//   * with no round handed down, the screen settles the opponent the SERVER
//     sent, not one whose name matches the screen;
//   * a real pairing carries no "simulated" line, and a simulated one does;
//   * the server's opponentPower and outcome replace the local ones, so the card
//     can never end on a win the payout calls a loss;
//   * a duplicate settle repeats the round's numbers, and a 409
//     ROUND_ALREADY_SETTLED leaves the round settled with one post, no retry.

import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/models/user/user_model.dart';
import 'package:drama_now/presentation/arena/arena_duel_stage.dart';
import 'package:drama_now/presentation/arena/arena_lobby_screen.dart';
import 'package:drama_now/presentation/arena/arena_match_screen.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/api/api_client.dart';
import 'package:drama_now/services/arena/arena_watch_clock.dart';
import 'package:drama_now/services/firebase/remote_config_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _simulatedLine = 'The opponent is simulated, not a live player.';

ResponseBody _json(Object body) => ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

/// Answers the two arena routes from a scripted payload and records every
/// request, so a case can assert what actually went on the wire.
class _Adapter implements HttpClientAdapter {
  _Adapter(this.round);

  final Map<String, dynamic> round;
  final List<RequestOptions> requests = [];

  /// The settle body, overridable per case.
  Map<String, dynamic> Function() settleBody = _defaultSettleBody;

  static Map<String, dynamic> _defaultSettleBody() => {
        'success': true,
        'duplicate': false,
        'outcome': 'win',
        'countedViews': 3,
        'minutes': 3,
        'coins': 12,
        'balance': 42,
        'coinsToday': 12,
        'ceiling': 2400,
      };

  int settleStatus = 200;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    if (options.path.contains('/arena/opponents')) return _json({'data': round});
    if (options.path.contains('/arena/matches/settle')) {
      return ResponseBody.fromString(
        jsonEncode({'data': settleBody()}),
        settleStatus,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return _json({
      'error': {'code': 'UNEXPECTED', 'message': options.path}
    });
  }

  @override
  void close({bool force = false}) {}
}

class _AlreadySettledAdapter extends _Adapter {
  _AlreadySettledAdapter() : super(const {});

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    if (options.path.contains('/arena/opponents')) {
      return _json({
        'data': {
          'roundKey': 'rk-9',
          'pairKind': 'real',
          'opponents': [
            {'id': 'u_88', 'name': 'Nour', 'simulated': false, 'finalPower': 11}
          ],
        }
      });
    }
    if (options.path.contains('/arena/matches/settle')) {
      return ResponseBody.fromString(
        jsonEncode({
          'error': {
            'code': 'ROUND_ALREADY_SETTLED',
            'message': 'This round has already been settled.',
          }
        }),
        409,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return _json({
      'error': {'code': 'UNEXPECTED', 'message': options.path}
    });
  }
}

UserModel _profile(int coins) => UserModel.fromApi(
      <String, dynamic>{'id': 'guest-1', 'coinBalance': coins},
      firebaseUid: 'guest',
    );

/// Plays a full round: three episodes, then the pumps the settle needs.
Future<void> _playRound(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 80));
  }
  for (var i = 0; i < 3; i++) {
    ArenaWatchClock.instance.onEpisodeComplete(
        episodeId: 'ep$i', seriesId: 's1', runtimeSeconds: 75, playedSeconds: 75);
  }
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pumpScreen(WidgetTester t, ArenaMatchScreen screen) async {
  t.view.physicalSize = const Size(1080, 2600);
  t.view.devicePixelRatio = 2.5;
  addTearDown(t.view.reset);
  await t.pumpWidget(ChangeNotifierProvider<UserProvider>.value(
    value: UserProvider.withProfile(_profile(30)),
    child: MaterialApp(home: screen),
  ));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await ArenaWatchClock.instance.resetForTest();
    ApiClient.instance.reset();
    RemoteConfigService.offlineBundleOverride = false;
    RemoteConfigService.apiBaseUrlOverride = 'https://server.test';
    ArenaDuelStage.animate = false;
    HeroConfig.apply({
      'arena': {'episodesPerRound': 3}
    });
  });

  tearDown(() {
    ApiClient.instance.reset();
    RemoteConfigService.offlineBundleOverride = null;
    RemoteConfigService.apiBaseUrlOverride = null;
    ArenaDuelStage.animate = true;
    HeroConfig.apply(null);
  });

  testWidgets('a real pairing settles the issued id and carries no simulated '
      'line', (t) async {
    final adapter = _Adapter({
      'roundKey': 'rk-9',
      'simulated': false,
      'matched': 'real',
      'pairKind': 'real',
      'opponents': [
        {
          'id': 'u_88',
          'name': 'Nour',
          'level': 4,
          'country': 'EG',
          'weeklyPoints': 610,
          'simulated': false,
          'real': true,
        }
      ],
    });
    ApiClient.instance.dio.httpClientAdapter = adapter;

    await ArenaWatchClock.instance.ensureLoaded();
    ArenaWatchClock.clock = () => DateTime(2026, 12, 19, 20);

    await _pumpScreen(
      t,
      const ArenaMatchScreen(
        opponentName: 'Nour',
        opponentPower: 11,
        modeTitle: 'Challenge',
        issuedRoundKey: 'rk-9',
        issuedOpponentId: 'u_88',
        opponentSimulated: false,
      ),
    );
    await _playRound(t);

    final settles = adapter.requests
        .where((r) => r.path.contains('/arena/matches/settle'))
        .toList();
    expect(settles, isNotEmpty, reason: 'a real round must settle');
    expect((settles.first.data as Map)['opponentId'], 'u_88');
    expect(find.text(_simulatedLine), findsNothing,
        reason: 'a real opponent must never be labelled simulated');
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('a simulated pairing keeps the line, plainly', (t) async {
    final adapter = _Adapter({
      'roundKey': 'rk-9',
      'simulated': true,
      'matched': 'simulated',
      'pairKind': 'simulated',
      'waiting': true,
      'opponents': [
        {'id': 'p12', 'name': 'Kairo', 'simulated': true, 'level': 3}
      ],
    });
    ApiClient.instance.dio.httpClientAdapter = adapter;

    await ArenaWatchClock.instance.ensureLoaded();
    ArenaWatchClock.clock = () => DateTime(2026, 12, 19, 20);

    await _pumpScreen(
      t,
      const ArenaMatchScreen(
        opponentName: 'Kairo',
        opponentPower: 8,
        issuedRoundKey: 'rk-9',
        issuedOpponentId: 'p12',
        opponentSimulated: true,
      ),
    );
    await t.pump(const Duration(milliseconds: 200));

    expect(find.text(_simulatedLine), findsOneWidget,
        reason: 'a store reviewer reading 模拟对手 must find it said plainly');
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets("with no round handed down, the server's own opponent is the "
      'one that settles', (t) async {
    // The name on screen is an app fighter; the cast row is the server's own
    // name. The old lookup matched neither and paid nothing.
    final adapter = _Adapter({
      'roundKey': 'rk-9',
      'simulated': true,
      'pairKind': 'simulated',
      'opponents': [
        {'id': 'p31', 'name': 'Layla', 'simulated': true},
      ],
    });
    ApiClient.instance.dio.httpClientAdapter = adapter;

    await ArenaWatchClock.instance.ensureLoaded();
    ArenaWatchClock.clock = () => DateTime(2026, 12, 19, 20);

    await _pumpScreen(
      t,
      const ArenaMatchScreen(opponentName: 'Frost', opponentPower: 9),
    );
    await _playRound(t);

    final settles = adapter.requests
        .where((r) => r.path.contains('/arena/matches/settle'))
        .toList();
    expect(settles, isNotEmpty,
        reason: 'the round must settle even though no cast name matched the '
            'name on screen');
    expect((settles.first.data as Map)['opponentId'], 'p31');
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets("the lobby shows the server's real opponent, not a local "
      'fighter, and starts the round with its issued id', (t) async {
    final adapter = _Adapter({
      'roundKey': 'rk-9',
      'simulated': false,
      'matched': 'real',
      'pairKind': 'real',
      'opponents': [
        {
          'id': 'u_88',
          'name': 'Nour',
          'level': 4,
          'country': 'EG',
          'weeklyPoints': 610,
          'simulated': false,
          'real': true,
          'finalPower': 9,
        }
      ],
    });
    ApiClient.instance.dio.httpClientAdapter = adapter;

    await ArenaWatchClock.instance.ensureLoaded();
    ArenaWatchClock.clock = () => DateTime(2026, 12, 19, 20);

    t.view.physicalSize = const Size(320, 2600);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);

    await t.pumpWidget(const MaterialApp(home: ArenaLobbyScreen()));
    await t.pumpAndSettle();

    expect(adapter.requests.any((r) => r.path.contains('/arena/opponents')),
        isTrue, reason: 'the lobby must ask the server for the round');
    expect(find.text('Nour'), findsWidgets,
        reason: 'the row is the player the server paired');
    expect(find.text('Thunder'), findsNothing,
        reason: 'a local fighter must not stand in for a real pairing');
    expect(find.textContaining('610 pts'), findsOneWidget,
        reason: 'a real player shows their weekly points, not an invented '
            'win/loss record');

    await t.tap(find.byKey(const ValueKey('arena-start-round')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));

    expect(find.text(_simulatedLine), findsNothing,
        reason: 'the round that started is the real pairing');
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('a round the server already settled stays settled, not a retry',
      (t) async {
    final adapter = _AlreadySettledAdapter();
    ApiClient.instance.dio.httpClientAdapter = adapter;

    await ArenaWatchClock.instance.ensureLoaded();
    ArenaWatchClock.clock = () => DateTime(2026, 12, 19, 20);

    await _pumpScreen(
      t,
      const ArenaMatchScreen(
        opponentName: 'Nour',
        opponentPower: 11,
        issuedRoundKey: 'rk-9',
        issuedOpponentId: 'u_88',
        opponentSimulated: false,
      ),
    );
    await _playRound(t);

    final settles = adapter.requests
        .where((r) => r.path.contains('/arena/matches/settle'))
        .toList();
    expect(settles, isNotEmpty);
    expect(find.text('Settled'), findsWidgets,
        reason: 'a round the server has already settled is settled: the card '
            'shows it, and the CTA does not offer a retry that cannot work');
    expect(settles.length, 1, reason: 'the 409 must not be retried in a loop');
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets("the server's outcome and power beat the bar on screen",
      (t) async {
    // The bar walks up to the power the lobby showed (3) and the viewer
    // finished three episodes, so the screen would call it a win. The server
    // settled against the power it pinned (20) and says loss. The card must
    // read DEFEAT: the payout is the server's.
    final adapter = _Adapter({
      'roundKey': 'rk-9',
      'pairKind': 'real',
      'opponents': [
        {'id': 'u_88', 'name': 'Nour', 'simulated': false}
      ],
    })
      ..settleBody = (() => {
            'success': true,
            'duplicate': false,
            'outcome': 'loss',
            'opponentPower': 20,
            'countedViews': 3,
            'minutes': 3,
            'coins': 0,
            'balance': 42,
            'coinsToday': 0,
            'ceiling': 2400,
          });
    ApiClient.instance.dio.httpClientAdapter = adapter;

    await ArenaWatchClock.instance.ensureLoaded();
    ArenaWatchClock.clock = () => DateTime(2026, 12, 19, 20);

    await _pumpScreen(
      t,
      const ArenaMatchScreen(
        opponentName: 'Nour',
        opponentPower: 3,
        issuedRoundKey: 'rk-9',
        issuedOpponentId: 'u_88',
        opponentSimulated: false,
      ),
    );
    await _playRound(t);

    expect(find.text('DEFEAT'), findsWidgets,
        reason: 'the server called it a loss, so the card does too');
    expect(find.text('VICTORY'), findsNothing);
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('a duplicate settle repeats the numbers and pays nothing new',
      (t) async {
    final adapter = _Adapter({
      'roundKey': 'rk-9',
      'pairKind': 'real',
      'opponents': [
        {'id': 'u_88', 'name': 'Nour', 'simulated': false}
      ],
    })
      ..settleBody = (() => {
            'success': true,
            'duplicate': true,
            'outcome': 'win',
            'countedViews': 3,
            'minutes': 3,
            'coins': 128,
            'balance': 42,
            'coinsToday': 128,
            'ceiling': 2400,
          });
    ApiClient.instance.dio.httpClientAdapter = adapter;

    await ArenaWatchClock.instance.ensureLoaded();
    ArenaWatchClock.clock = () => DateTime(2026, 12, 19, 20);

    await _pumpScreen(
      t,
      const ArenaMatchScreen(
        opponentName: 'Nour',
        opponentPower: 3,
        issuedRoundKey: 'rk-9',
        issuedOpponentId: 'u_88',
        opponentSimulated: false,
      ),
    );
    await _playRound(t);

    final coins = find.byKey(const ValueKey('arena-result-coins'));
    expect(coins, findsOneWidget);
    expect((coins.evaluate().single.widget as Text).data, contains('128'),
        reason: 'a duplicate repeats the round\'s own numbers');
    await t.pump(const Duration(seconds: 2));
  });
}
