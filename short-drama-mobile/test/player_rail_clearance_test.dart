// The player's action rail must clear the top row at 200% text.
//
// The rail is anchored from the bottom (`bottom: 14.h`) and its own height
// grows with the screen width: seven button circles sized 10.w, so 360 to 480
// adds about 85px. At 200% that puts the rail's top edge inside the top row -
// the first button starts inside the top row's band, which runs 16.5 to 52.5 at
// 360 and 16.5 to 64.5 at 480 - so the first button covers the lock. The rail
// is now pushed down by the measured difference against the top bar's own
// height, and this case pins that at both widths in both languages: a fix that
// works at 360 and not at 480, or in English and not in Chinese, is the exact
// failure this file exists to catch.
import 'dart:async';
import 'dart:io';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/drama/episode_model.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/episode_player_screen.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/widgets/danmaku_layer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// The real player needs a video platform; this one initialises and never
/// paints, the same seam the survey and the lock-gate test use.
class _FakeVideo extends VideoPlayerPlatform {
  final _ctl = <int, StreamController<VideoEvent>>{};
  int _n = 0;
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
  Future<void> init() async {}
  @override
  Future<int?> create(DataSource d) async => _make();
  @override
  Future<int?> createWithOptions(VideoCreationOptions o) async => _make();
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

const _families = <String, List<String>>{
  'Inter': [
    'assets/fonts/Inter-Regular.ttf',
    'assets/fonts/Inter-Medium.ttf',
    'assets/fonts/Inter-SemiBold.ttf',
    'assets/fonts/Inter-Bold.ttf',
  ],
  'Cinzel': ['assets/fonts/Cinzel-Regular.ttf', 'assets/fonts/Cinzel-Bold.ttf'],
  'NotoNaskhArabic': ['assets/fonts/NotoNaskhArabic-Regular.ttf'],
  'JetBrainsMono': ['assets/fonts/JetBrainsMono-Regular.ttf'],
  'PlayfairDisplay': ['assets/fonts/PlayfairDisplay-Bold.ttf'],
  'Poppins': ['assets/fonts/Poppins-ExtraBold.ttf'],
  // The Chinese frames need a CJK face; the app bundles none, so the audit
  // lane's subset stands in, exactly as it does for the survey.
  'Noto Sans CJK SC': ['test/fixtures/fonts/CjkTestSubset.ttf'],
};

String? _sdkFile(String relative) {
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 8; i++) {
    final candidate = File('${dir.path}/$relative');
    if (candidate.existsSync()) return candidate.path;
    if (dir.parent.path == dir.path) break;
    dir = dir.parent;
  }
  return null;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
    VideoPlayerPlatform.instance = _FakeVideo();
    for (final family in _families.entries) {
      final loader = FontLoader(family.key);
      for (final path in family.value) {
        final file = File(path);
        if (!file.existsSync()) continue;
        loader.addFont(Future<ByteData>.value(
            ByteData.sublistView(file.readAsBytesSync())));
      }
      await loader.load();
    }
    final icons =
        _sdkFile('bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (icons != null) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future<ByteData>.value(
            ByteData.sublistView(File(icons).readAsBytesSync())));
      await loader.load();
    }
    await MockApi.instance.ensureLoaded();
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  // 360 and 480 are the two widths the rail's geometry was measured at: the
  // buttons are 36px at the first and 48px at the second, so a fix tuned to one
  // of them is wrong on the other. English and Chinese differ in label widths,
  // which is what decides where the rail's own top edge lands.
  const cases = <String, Size>{
    'en@360': Size(360, 740),
    'zh@360': Size(360, 740),
    'en@480': Size(480, 854),
    'zh@480': Size(480, 854),
  };

  for (final entry in cases.entries) {
    testWidgets('200% rail clears the top row, ${entry.key}', (t) async {
      final locale = entry.key.split('@').first;
      final size = entry.value;
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);

      final errors = <Object>[];
      late CharacterService chars;
      await t.runAsync(() async {
        chars = CharacterService();
        await chars.ready;
      });

      await t.pumpWidget(ProviderScope(
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<CharacterService>.value(value: chars),
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
            ChangeNotifierProvider(create: (_) => UserProvider()),
            ChangeNotifierProvider(create: (_) => LocaleProvider()),
            ChangeNotifierProvider(create: (_) => AccessoryService()),
          ],
          child: Sizer(
            builder: (_, __, ___) => MediaQuery(
              data: MediaQueryData(
                size: size,
                textScaler: const TextScaler.linear(2.0),
              ),
              child: MaterialApp(
                theme: AppTheme.darkTheme,
                darkTheme: AppTheme.darkTheme,
                themeMode: ThemeMode.dark,
                locale: Locale(locale),
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                ],
                supportedLocales: AppLocalizations.supportedLocales,
                home: Scaffold(
                  body: EpisodePlayerScreen(
                    series: SeriesModel(
                        id: 's',
                        slug: 's',
                        title: 'S',
                        coverImageUrl: 'https://x.test/a.jpg'),
                    episodes: [
                      _ep(1, free: true),
                      _ep(2, free: false),
                      _ep(3, free: false),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ));

      // The shift is applied from a post-frame callback, so it takes one more
      // frame to land. The taps show the controls if they auto-hid.
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 120));
      }
      if (find.byKey(const Key('player_action_rail')).evaluate().isEmpty) {
        await t.tapAt(t.getCenter(find.byType(Scaffold)));
        for (var i = 0; i < 3; i++) {
          await t.pump(const Duration(milliseconds: 120));
        }
      }
      for (Object? e = t.takeException(); e != null; e = t.takeException()) {
        errors.add(e);
      }

      final railFinder = find.byKey(const Key('player_action_rail'));
      expect(railFinder, findsOneWidget,
          reason: 'the action rail is not in the tree at ${entry.key}: '
              '${errors.isEmpty ? 'no exception' : errors.first}');

      // The rail has no social buttons in v1. Inverted, not deleted: a guard
      // that says "the like button is absent" catches it coming back, which a
      // guard that said "the like button is present" never would.
      expect(find.byKey(const Key('rail_like')), findsNothing,
          reason: 'a like button came back into the rail at ${entry.key}');
      expect(find.byKey(const Key('rail_comment')), findsNothing,
          reason: 'a comment button came back into the rail at ${entry.key}');
      // Danmaku is off in both places that can turn it on, so the player must
      // not mount the layer at all: canned reactions over the video are the one
      // social surface a viewer cannot tell from a real audience.
      expect(find.byType(DanmakuLayer), findsNothing,
          reason: 'the player mounted the danmaku layer on a fresh install '
              'at ${entry.key}');

      final topRect = t.getRect(find.byKey(const Key('player_top_bar')));
      final railRect = t.getRect(railFinder);
      final lastRect = t.getRect(find.byKey(const Key('rail_last')));
      // ignore: avoid_print
      print('RAIL ${entry.key}: top row ${topRect.bottom.toStringAsFixed(1)}'
          '..${topRect.top.toStringAsFixed(1)}, rail '
          '${railRect.top.toStringAsFixed(1)}..${railRect.bottom.toStringAsFixed(1)}'
          ', last bottom ${lastRect.bottom.toStringAsFixed(1)} of '
          '${size.height.toInt()}');

      // The rule, stated against the top bar's own measured height: the rail's
      // first button starts below the bottom of the top row, with margin.
      expect(railRect.top, greaterThanOrEqualTo(topRect.bottom + 7.0),
          reason: 'the rail starts inside the top row at ${entry.key}: rail '
              'top ${railRect.top}, top row bottom ${topRect.bottom}');
      // The rail's own top edge is its first button's top edge (the Column
      // shrink-wraps), so this states the same rule the like button used to
      // pin, against the first button that still exists.
      expect(railRect.top, greaterThanOrEqualTo(topRect.bottom),
          reason: 'the first rail button overlaps the top row at ${entry.key}');

      // The push must not have cost the last button: the slack below it was
      // 135.3px at 360 and 151.8px at 480, so there is no reason for it to
      // leave the screen.
      expect(lastRect.bottom, lessThanOrEqualTo(size.height),
          reason: 'the last rail button is off the bottom at ${entry.key}: '
              '${lastRect.bottom} on ${size.height}');
      expect(railRect.top, lessThan(lastRect.top),
          reason: 'the rail was pushed past its own content');

      // A rect assertion cannot see an oscillating shift: the rail still clears
      // the top row, it just never stops moving, and the screen times out on
      // pumpAndSettle somewhere else. That is exactly what happened when this
      // shift was first written with the wrong sign. Pump once more and require
      // the same top edge.
      final settledTop = t.getRect(railFinder).top;
      await t.pump(const Duration(milliseconds: 200));
      expect(t.getRect(railFinder).top, settledTop,
          reason: 'the rail moved between two frames at ${entry.key}: the '
              'clearance shift is feeding itself instead of settling');

      final overflows =
          errors.where((e) => e.toString().contains('overflowed by')).toList();
      expect(overflows, isEmpty,
          reason: 'the player overflows at ${entry.key}: $overflows');

      // The player owns timers (dwell, watch ticks). Drop the tree and let them
      // run out, or the binding fails the test on a pending timer.
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 30));
    });
  }
}
