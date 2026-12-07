// The unlock offer is a route above the player, not a layer in the player.
//
// Three defects tonight were one mistake. As a Stack child the offer was below
// the brand mark (D31: with the offer open at 320x568/200% the mark's rect was
// 12.8,79.5 to 51.2,117.9, exactly over the offer's headline), below the
// Scaffold that paints the confirmation SnackBar (D33: the purchase went
// through, the coins were debited, the tree held "Episode unlocked" and the
// pixels showed the same offer), and out of reach of the back button. A Stack
// child can never be above the Scaffold's overlay, so no reordering inside
// that Stack could fix any of the three.
//
// The instrument here is the route the widgets resolve to: an offer pushed
// above the player has a different ModalRoute from the player's own children.
// On the old tree both resolve to the same route, which is the defect stated
// as a fact about the tree rather than as a measurement of pixels.
//
// The second case is the short balance: both numbers are local, so the press
// must answer from them instead of waiting on a server to say what the app
// already knows. On the old tree the press went to the network and no
// shortfall dialog appeared.
import 'dart:async';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/drama/episode_model.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/episode_player_screen.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sizer/sizer.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'support/render_fonts.dart';

/// A video platform that initialises instantly and never plays a frame.
class _FakeVideo extends VideoPlayerPlatform {
  final _ctl = <int, StreamController<VideoEvent>>{};
  int _n = 0;
  @override
  Future<void> init() async {}
  @override
  Future<int?> create(DataSource d) async => _make();
  @override
  Future<int?> createWithOptions(VideoCreationOptions o) async => _make();
  int _make() {
    final id = ++_n;
    final c = StreamController<VideoEvent>();
    _ctl[id] = c;
    scheduleMicrotask(() => c.add(VideoEvent(
        eventType: VideoEventType.initialized,
        duration: const Duration(seconds: 75),
        size: const Size(720, 1280))));
    return id;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int id) => _ctl[id]!.stream;
  @override
  Future<void> dispose(int id) async {}
  @override
  Future<void> setLooping(int id, bool l) async {}
  @override
  Future<void> play(int id) async {}
  @override
  Future<void> pause(int id) async {}
  @override
  Future<void> setVolume(int id, double v) async {}
  @override
  Future<void> seekTo(int id, Duration p) async {}
  @override
  Future<void> setPlaybackSpeed(int id, double s) async {}
  @override
  Future<Duration> getPosition(int id) async => Duration.zero;
  @override
  Widget buildView(int id) => const SizedBox();
  @override
  Widget buildViewWithOptions(VideoViewOptions o) => const SizedBox();
  @override
  Future<void> setMixWithOthers(bool m) async {}
}

const _size = Size(320, 568);

EpisodeModel _ep(int n, {required bool free}) => EpisodeModel.fromJson({
      'id': 's-ep$n',
      'seriesId': 's',
      'episodeNumber': n,
      'title': 'Episode $n',
      'isFree': free,
      'coinCost': free ? 0 : 400,
      'isUnlocked': free,
    });

Future<void> _pump(WidgetTester t, List<EpisodeModel> eps, int start) async {
  t.view.physicalSize = _size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  final series = SeriesModel(
      id: 's', slug: 's', title: 'S', coverImageUrl: 'https://x.test/a.jpg');
  await t.pumpWidget(ProviderScope(
    child: ChangeNotifierProvider(
      create: (_) => UserProvider(),
      child: Sizer(
        builder: (_, __, ___) => MediaQuery(
          data: const MediaQueryData(
              size: _size, textScaler: TextScaler.linear(2.0)),
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: EpisodePlayerScreen(
                series: series, episodes: eps, startIndex: start),
          ),
        ),
      ),
    ),
  ));
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
  t.takeException(); // the perk row's overflow under the test font
}

/// The route a widget belongs to.
ModalRoute<dynamic>? _routeOf(WidgetTester t, Finder f) =>
    ModalRoute.of(t.element(f));

void main() {
  setUpAll(() async => loadRenderFonts());

  testWidgets('the unlock offer is a route above the player, not a layer in it',
      (t) async {
    VideoPlayerPlatform.instance = _FakeVideo();
    await t.pumpWidget(const SizedBox.shrink());
    await _pump(t, [_ep(1, free: true), _ep(2, free: false)], 1);

    final offer = find.textContaining('Unlock');
    expect(offer, findsWidgets, reason: 'the locked episode shows no offer');
    final mark = find.byKey(const ValueKey('brand-watermark'));
    expect(mark, findsOneWidget, reason: 'the brand mark is not in the player');

    final offerRoute = _routeOf(t, offer.first);
    final markRoute = _routeOf(t, mark);
    expect(offerRoute, isNotNull);
    expect(markRoute, isNotNull);
    expect(identical(offerRoute, markRoute), isFalse,
        reason: 'the offer and the player are on the same route: the mark and '
            'the confirmation SnackBar can both land on the wrong side of it');
  });

  testWidgets('a short balance answers from the two local numbers', (t) async {
    VideoPlayerPlatform.instance = _FakeVideo();
    // The number the header chip reads, forced to zero: this case is about
    // what the press does with the two local numbers, not about how they were
    // arrived at.
    MockApi.balanceFeed.value = 0;
    final balance = MockApi.balanceFeed.value!;
    // ignore: avoid_print
    print('OFFER cost=${_ep(2, free: false).coinCost} balance=$balance');

    await _pump(t, [_ep(1, free: true), _ep(2, free: false)], 1);
    await t.tap(find.textContaining('Unlock').first);
    await t.pump(const Duration(milliseconds: 400));
    t.takeException();

    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(find.text(l10n.playerNotEnoughCoinsTitle), findsOneWidget,
        reason: 'a press with a short balance said nothing at all');
    expect(find.textContaining('400'), findsWidgets,
        reason: 'the shortfall dialog does not name the price');
  });
}
