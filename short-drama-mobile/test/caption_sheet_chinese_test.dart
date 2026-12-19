// The sheet must list Chinese on an episode that ships a Chinese track.
//
// This mounts the real player, taps the CC control and reads the sheet, which
// is how the audit found the defect: a unit assertion on the mock says the
// track is offered, and that is not the same claim as the sheet showing it.
import 'dart:async';

import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/drama/episode_model.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/episode_player_screen.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:sizer/sizer.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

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

EpisodeModel _ep(String id, int n) => EpisodeModel.fromJson({
      'id': id,
      'seriesId': 'trial-war-god',
      'episodeNumber': n,
      'title': 'Episode $n',
      'isFree': true,
      'coinCost': 0,
      'isUnlocked': true,
    });

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    // The mock library is a singleton with an async load. Await it here so a
    // case that runs second does not race a load a first case already started.
    await MockApi.instance.ensureLoaded();
  });

  // The audit mounted a catalogue episode rather than one of the ten bundled
  // trial episodes and saw a caption sheet with Off and English on it. That
  // English was the app-wide demo file standing in for a track nobody had
  // uploaded ("Demo subtitles: this is where the series subtitles appear"),
  // and the fallback is now gone: an episode with no uploaded track offers no
  // languages, so there is no CC control to open and no sheet to read. The
  // expectation below changed for that reason, not to make a red test green.
  testWidgets('an episode with no uploaded track has no CC control at all',
      (t) async {
    VideoPlayerPlatform.instance = _FakeVideo();
    t.view.physicalSize = const Size(412, 915);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final series = SeriesModel(
        id: 'series-lib-1', slug: 'series-lib-1', title: 'Catalogue',
        coverImageUrl: 'https://x.test/a.jpg');
    await t.pumpWidget(ProviderScope(
      child: ChangeNotifierProvider(
        create: (_) => UserProvider(),
        child: Sizer(
          builder: (_, __, ___) => MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: EpisodePlayerScreen(
                series: series,
                episodes: [_ep('series-lib-1-ep1', 1)],
                startIndex: 0),
          ),
        ),
      ),
    ));
    for (var i = 0; i < 12; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await t.pump(const Duration(milliseconds: 120));
      t.takeException();
    }
    await t.tap(find.byType(EpisodePlayerScreen));
    await t.pump(const Duration(milliseconds: 300));
    t.takeException();
    // No track was uploaded for this episode, so the rail carries no CC
    // control and the demo placeholder can no longer be reached from here.
    expect(find.byIcon(Icons.closed_caption_rounded), findsNothing,
        reason: 'no caption language is offered for this episode, so a CC '
            'control would open a sheet with nothing behind it');
    expect(find.text('Demo subtitles: this is where the series subtitles appear'),
        findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  });

  testWidgets('the caption sheet lists Chinese on an episode with a zh track',
      (t) async {
    VideoPlayerPlatform.instance = _FakeVideo();
    t.view.physicalSize = const Size(412, 915);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final series = SeriesModel(
        id: 'trial-war-god', slug: 'trial-war-god', title: 'War God',
        coverImageUrl: 'https://x.test/a.jpg');
    await t.pumpWidget(ProviderScope(
      child: ChangeNotifierProvider(
        create: (_) => UserProvider(),
        child: Sizer(
          builder: (_, __, ___) => MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: EpisodePlayerScreen(
                series: series,
                episodes: [_ep('trial-war-god-ep2', 1)],
                startIndex: 0),
          ),
        ),
      ),
    ));
    // Playback resolves through the offline mock, which loads the bundled
    // tracks from the asset bundle: let real async I/O run.
    for (var i = 0; i < 12; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await t.pump(const Duration(milliseconds: 120));
      t.takeException();
    }
    // Show the controls, then open the caption sheet from the CC control.
    await t.tap(find.byType(EpisodePlayerScreen));
    await t.pump(const Duration(milliseconds: 300));
    t.takeException();
    final cc = find.byIcon(Icons.closed_caption_rounded);
    expect(cc, findsWidgets, reason: 'the CC control is not on the rail');
    await t.tap(cc.first);
    await t.pump(const Duration(milliseconds: 400));
    t.takeException();
    expect(find.text('Captions'), findsWidgets, reason: 'the sheet did not open');
    expect(find.text('中文'), findsWidgets,
        reason: 'the sheet does not list Chinese on an episode that ships a zh track');
    expect(find.text('English'), findsWidgets);
    // The player owns timers; drop the tree and let them run out, or the
    // binding fails the test on a pending timer and the assertions are lost.
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  });
}
