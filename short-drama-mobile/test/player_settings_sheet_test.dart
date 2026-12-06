// Defect 124: the playback-settings sheet was a plain Column in a
// showModalBottomSheet with no isScrollControlled and no scroll view. At 320 in
// Chinese it ran 144px over and the whole sleep-timer block sat off screen with
// no way to reach it.
//
// This mounts the real player, opens the real sheet from the gear, and asserts
// the sheet scrolls and that the sleep timer can be brought into view - the
// thing that was unreachable.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'package:drama_now/core/zt.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/drama/episode_model.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/episode_player_screen.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/api/mock_api.dart';

import 'support/render_fonts.dart';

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
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => loadRenderFonts());
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await MockApi.instance.ensureLoaded();
  });

  for (final c in const [(320.0, 568.0, 1.0), (320.0, 568.0, 2.0)]) {
    final (w, h, scale) = c;
    testWidgets('the settings sheet scrolls at $w ${scale}x zh', (t) async {
      VideoPlayerPlatform.instance = _FakeVideo();
      ZT.code = 'zh';
      t.view.physicalSize = Size(w, h);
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
            builder: (_, __, ___) => MediaQuery(
              data: MediaQueryData(
                  size: Size(w, h), textScaler: TextScaler.linear(scale)),
              child: MaterialApp(
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                locale: const Locale('zh'),
                home: EpisodePlayerScreen(
                    series: series,
                    episodes: [_ep('trial-war-god-ep1', 1)],
                    startIndex: 0),
              ),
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

      final gear = find.byIcon(Icons.settings_rounded);
      expect(gear, findsWidgets, reason: 'the settings control is not on screen');
      await t.tap(gear.first, warnIfMissed: false);
      await t.pumpAndSettle(const Duration(milliseconds: 400));

      // The sheet scrolls: without the fix there is no scroll view inside it.
      final sheetTitle = find.textContaining(RegExp('\u64ad\u653e|Playback'),
          findRichText: false);
      // ignore: avoid_print
      print('PLAYERSHEET opened titleFound=${sheetTitle.evaluate().length} '
          'scsv=${find.byType(SingleChildScrollView).evaluate().length}');
      final scroll = find.ancestor(
          of: sheetTitle.first,
          matching: find.byType(SingleChildScrollView));
      // ignore: avoid_print
      print('PLAYERSHEET $w ${scale}x scrollViews=${scroll.evaluate().length} '
          'exception=${t.takeException()}');

      // The sleep timer was off screen and unreachable; scroll to it.
      final sleep = find.textContaining(RegExp('\\u7761\\u7720|sleep|Sleep'),
          findRichText: false);
      var seen = sleep.evaluate().isNotEmpty;
      final sc = find.byType(Scrollable);
      for (var i = 0; i < 6 && !seen; i++) {
        await t.drag(sc.last, const Offset(0, -220));
        await t.pump(const Duration(milliseconds: 200));
        seen = sleep.evaluate().isNotEmpty;
      }
      expect(scroll, findsWidgets,
          reason: 'the settings sheet has no scroll view at $w ${scale}x');
      expect(seen, isTrue,
          reason: 'the sleep timer cannot be reached by scrolling');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 30));
    });
  }
}
