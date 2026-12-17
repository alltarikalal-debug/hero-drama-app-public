// The Skip Intro button and the caption band.
//
// Owner report follow-up: at 200% text the button sat on top of the caption.
// Measured before the fix on a 320x640 screen with a cue up: the button's bottom
// edge was at y=473.6 and the caption pill's top edge at y=448.0, so the button
// overlapped the pill by 25.6 px. The old offset was a flat 26.h, which does not
// move with the text scale while the pill does.
//
// The player now measures the pill's own box (the same way the toast measures
// the scrubber). This test measures both rects in the widget tree at 1.0 and
// 2.0 and fails if they touch.
//
// Proof this test can fail: on the pre-fix tree the 2.0 case reports the button
// bottom below the pill top, and the assertion at the bottom of each case is
// what catches it. The 1.0 case passed before the fix too (there was room); it
// is here so a future change cannot buy clearance at 200% by pushing the button
// off the screen at 100%.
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
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// A video platform that initialises instantly and holds the position at 8 s.
/// That is inside the skip-intro window and inside the bundled track's first
/// cue ("Traitor!", 00:00:07.740 to 00:00:08.590), so both the button and the
/// caption are on screen at once. At position zero no cue is active and this
/// test would measure an empty screen.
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
  Future<Duration> getPosition(int id) async =>
      const Duration(milliseconds: 8000);
  @override
  Widget buildView(int id) => const SizedBox();
  @override
  Widget buildViewWithOptions(VideoViewOptions o) => const SizedBox();
  @override
  Future<void> setMixWithOthers(bool m) async {}
}

Future<void> _pumpPlayer(WidgetTester t, double textScale) async {
  // The size the owner's report was measured at: the narrowest phone the app
  // supports, where a scaled pill has the least room to grow into.
  t.view.physicalSize = const Size(320, 640);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  final ep = EpisodeModel.fromJson({
    'id': 'trial-wolf-king-twins-ep1',
    'seriesId': 'trial-wolf-king-twins',
    'episodeNumber': 1,
    'title': 'Episode 1',
    'isFree': true,
    'coinCost': 0,
    'isUnlocked': true,
  });
  final series = SeriesModel(
      id: 'trial-wolf-king-twins',
      slug: 'trial-wolf-king-twins',
      title: 'Trial',
      coverImageUrl: 'https://x.test/a.jpg');
  await t.pumpWidget(ProviderScope(
    child: ChangeNotifierProvider(
      create: (_) => UserProvider(),
      child: Sizer(
        builder: (_, __, ___) => MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (ctx, child) => MediaQuery(
            data: MediaQuery.of(ctx).copyWith(
                size: const Size(320, 640),
                textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home:
              EpisodePlayerScreen(series: series, episodes: [ep], startIndex: 0),
        ),
      ),
    ),
  ));
  // The mock library loads asynchronously and the playback route resolves off
  // it, so the controller and the caption track only exist after real time.
  for (var i = 0; i < 16; i++) {
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)));
    await t.pump(const Duration(milliseconds: 120));
    t.takeException(); // the perk-row overflow under the test font
  }
}

Rect _rect(WidgetTester t, Key key) {
  final finder = find.byKey(key);
  expect(finder, findsOneWidget, reason: 'nothing with $key is on screen');
  final box = t.renderObject<RenderBox>(finder);
  return box.localToGlobal(Offset.zero) & box.size;
}

void main() {
  setUp(() async {
    // The first-open coach marks sit above every control and eat taps, and they
    // hide the caption on purpose; this test needs a caption up.
    SharedPreferences.setMockInitialValues({'player_tutorial_seen': true});
    await MockApi.instance.ensureLoaded();
  });

  for (final scale in <double>[1.0, 2.0]) {
    testWidgets('skip intro clears the caption band at ${scale}x', (t) async {
      VideoPlayerPlatform.instance = _FakeVideo();
      await _pumpPlayer(t, scale);

      final pill = _rect(t, EpisodePlayerScreen.captionPillKey);
      final skip = _rect(t, const ValueKey('skip-intro'));

      // A test whose caption never rendered would pass by measuring nothing, so
      // prove the cue is up and inside the screen before measuring anything.
      expect(pill.height, greaterThan(0),
          reason: 'no caption pill rendered, so this case proves nothing');
      expect(pill.bottom, lessThanOrEqualTo(640.0),
          reason: 'the pill is off the bottom of the screen');
      expect(skip.height, greaterThan(0));

      // ignore: avoid_print
      print('at ${scale}x  skip=$skip  pill=$pill  '
          'clearance=${pill.top - skip.bottom}');

      expect(skip.bottom, lessThanOrEqualTo(pill.top),
          reason: 'the Skip Intro button overlaps the caption pill by '
              '${(skip.bottom - pill.top).toStringAsFixed(1)} px at ${scale}x');
      expect(skip.top, greaterThan(0),
          reason: 'the button was pushed off the top of the screen');

      // The player runs playback timers; drain them before the test ends.
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 30));
    });
  }
}
