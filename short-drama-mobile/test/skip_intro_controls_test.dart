import 'dart:async';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/models/drama/episode_model.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/episode_player_screen.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sizer/sizer.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// A video platform that initialises instantly and never plays a frame, so the
/// position stays at zero and the skip-intro window is open.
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
    // 180 seconds, a real episode length. The fixture used 75, which is the
    // live skip target: a clip exactly as long as the skip has nothing left to
    // skip to, so the button is correctly absent and the case measured an empty
    // screen instead of the control it is about.
    scheduleMicrotask(() => c.add(VideoEvent(
        eventType: VideoEventType.initialized,
        duration: const Duration(seconds: 180),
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

Future<void> _pumpPlayer(WidgetTester t) async {
  t.view.physicalSize = const Size(412, 1600);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  final ep = EpisodeModel.fromJson({
    'id': 'trial-war-god-ep1',
    'seriesId': 'trial-war-god',
    'episodeNumber': 1,
    'title': 'Episode 1',
    'isFree': true,
    'coinCost': 0,
    'isUnlocked': true,
  });
  final series = SeriesModel(
      id: 'trial-war-god',
      slug: 'trial-war-god',
      title: 'Trial',
      coverImageUrl: 'https://x.test/a.jpg');
  await t.pumpWidget(ProviderScope(
    child: ChangeNotifierProvider(
      create: (_) => UserProvider(),
      child: Sizer(
        builder: (_, __, ___) => MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home:
              EpisodePlayerScreen(series: series, episodes: [ep], startIndex: 0),
        ),
      ),
    ),
  ));
  // The mock library loads asynchronously and the playback route resolves off
  // it, so the controller only exists after real time has passed.
  for (var i = 0; i < 12; i++) {
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)));
    await t.pump(const Duration(milliseconds: 120));
    t.takeException(); // the 16px perk-row overflow under the test font
  }
}

void main() {
  setUp(() async {
    // The first-open gesture coach marks sit above every control and eat taps;
    // this test is about the skip control, so mark them seen.
    SharedPreferences.setMockInitialValues({'player_tutorial_seen': true});
    await MockApi.instance.ensureLoaded();
  });

  testWidgets('the skip-intro control hides and returns with the controls',
      (t) async {
    VideoPlayerPlatform.instance = _FakeVideo();
    await _pumpPlayer(t);
    expect(find.byKey(const ValueKey('skip-intro')), findsOneWidget,
        reason: 'controls start visible, so the skip control is up');

    // A tap on the picture hides the controls. The skip control goes with them.
    // The surface competes with a double-tap seek, so its own tap closure is
    // called directly: the same closure a finger reaches on the device.
    _surface(t).onTap!();
    await t.pump(const Duration(milliseconds: 400));
    t.takeException();
    expect(find.byKey(const ValueKey('skip-intro')), findsNothing,
        reason: 'the skip control must not float over the picture');

    // A second tap brings the controls back, and the skip control with them.
    _surface(t).onTap!();
    await t.pump(const Duration(milliseconds: 400));
    t.takeException();
    expect(find.byKey(const ValueKey('skip-intro')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  });
}

/// The player's full-screen tap surface: the gesture detector that toggles the
/// controls and owns the double-tap seek.
GestureDetector _surface(WidgetTester t) {
  final hits = find
      .byType(GestureDetector)
      .evaluate()
      .map((e) => e.widget as GestureDetector)
      .where((w) => w.onTap != null && w.onDoubleTap != null)
      .toList();
  expect(hits, hasLength(1), reason: 'one full-screen surface toggles the controls');
  return hits.single;
}
