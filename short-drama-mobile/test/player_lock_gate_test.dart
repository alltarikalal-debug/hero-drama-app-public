import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/drama/episode_model.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/episode_player_screen.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sizer/sizer.dart';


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
  t.view.physicalSize = const Size(412, 1600);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  final series = SeriesModel(
      id: 's', slug: 's', title: 'S', coverImageUrl: 'https://x.test/a.jpg');
  await t.pumpWidget(ProviderScope(
    child: ChangeNotifierProvider(
      create: (_) => UserProvider(),
      child: Sizer(
        builder: (_, __, ___) => MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: EpisodePlayerScreen(
              series: series, episodes: eps, startIndex: start),
        ),
      ),
    ),
  ));
  await t.pump();
  await t.pump(const Duration(milliseconds: 200));
  t.takeException(); // the 16px perk-row overflow under the test font
}

/// Pumps until the finder matches, up to two seconds. The offer is pushed one
/// frame behind the load, so a fixed pump count stopped before it was built and
/// the run read as "no unlock surface".
Future<void> _settleUntil(WidgetTester t, Finder f, String what) async {
  for (var i = 0; i < 20; i++) {
    if (f.evaluate().isNotEmpty) return;
    // ignore: avoid_print
    print('SETTLE $what frame=$i matches=${f.evaluate().length}');
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Drops the tree and lets the player's timers run out, or the binding fails
/// the test on a pending timer after the assertions have passed.
Future<void> _dispose(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 30));
  t.takeException();
}

void main() {
  // Every episode is coin-locked so no video plugin is needed: the question is
  // what the screen shows after a tap in the episodes sheet, not the stream.
  testWidgets('tapping a locked episode in the sheet lands on the unlock surface',
      (t) async {
    VideoPlayerPlatform.instance = _FakeVideo();
    await _pump(t, [_ep(1, free: true), _ep(2, free: false), _ep(3, free: false)], 0);
    expect(find.textContaining('Unlock'), findsNothing, reason: 'ep1 is free');
    await t.tap(find.text('Episodes'));
    await t.pump(const Duration(milliseconds: 400));
    t.takeException();
    // The sheet lays out below the test viewport, so call the tile's own
    // onTap: the same closure a finger reaches.
    final tile = find.ancestor(
        of: find.text('3').last, matching: find.byType(GestureDetector)).first;
    (t.widget<GestureDetector>(tile).onTap!)();
    await t.pump(const Duration(milliseconds: 400));
    t.takeException();
    await _settleUntil(t, find.textContaining('Unlock'), 'offer');
    // The locked episode is active and the unlock surface is up: its button
    // names the price, and the player controls (rail, header) are gone.
    expect(find.textContaining('Unlock'), findsWidgets);
    expect(find.textContaining('400'), findsWidgets);
    expect(find.text('Episodes'), findsNothing,
        reason: 'controls are hidden behind the lock overlay');
    await _dispose(t);
  });
}
