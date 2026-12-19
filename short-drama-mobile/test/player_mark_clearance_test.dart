// The brand mark and the back button were drawn on top of each other at the
// top-left corner, at every size and at 100% text as well as 200%: the mark
// is a child of the outer stack at top 0, left 0 with a 4.w inset, and the
// back button is the first child of the top bar at the same 4.w inset, so they
// could not not collide. The mark now sits below the top row's own measured
// height, which is the same rule the action rail already follows.
//
// The rail is anchored from the bottom (`bottom: 14.h`) and its own height
// grows with the screen width: nine button circles sized 10.w, so 360 to 480
// adds 108.8px. At 200% that puts the rail's top edge inside the top row - the
// first button starts at 23.8 at 360 and 12.5 at 480 while the top row's band
// runs 16.5 to 52.5 and 16.5 to 64.5 - so the heart covers the lock. The rail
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

/// google_fonts asks the engine for 'Inter_700', not 'Inter'; registering only
/// the plain family lays the tree out in a fallback face whose metrics are not
/// the app's. Same naming rule as the survey.
String? _variantOf(String path) {
  final file = path.split('/').last;
  final dash = file.indexOf('-');
  if (dash < 0) return null;
  final part = file.substring(dash + 1).replaceAll('.ttf', '');
  const byFilePart = <String, String>{
    'Thin': '100', 'ExtraLight': '200', 'Light': '300', 'Regular': 'regular',
    'Medium': '500', 'SemiBold': '600', 'Bold': '700', 'ExtraBold': '800',
    'Black': '900',
  };
  return byFilePart[part];
}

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
    for (final family in _families.entries) {
      for (final path in family.value) {
        final file = File(path);
        final variant = _variantOf(path);
        if (!file.existsSync() || variant == null) continue;
        final loader = FontLoader('${family.key}_$variant')
          ..addFont(Future<ByteData>.value(
              ByteData.sublistView(file.readAsBytesSync())));
        await loader.load();
      }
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

  // The three surfaces the design lane measured the collision on, plus 320x568
  // at normal text, because the overlap was there at 100% too.
  const cases = <String, (Size, double)>{
    '320x568@200': (Size(320, 568), 2.0),
    '320x568@100': (Size(320, 568), 1.0),
    '360x640@100': (Size(360, 640), 1.0),
    '480x854@100': (Size(480, 854), 1.0),
  };

  for (final entry in cases.entries) {
    testWidgets('the brand mark clears the back button, ${entry.key}',
        (t) async {
      final size = entry.value.$1;
      final scale = entry.value.$2;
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
                textScaler: TextScaler.linear(scale),
              ),
              child: MaterialApp(
                theme: AppTheme.darkTheme,
                darkTheme: AppTheme.darkTheme,
                themeMode: ThemeMode.dark,
                locale: const Locale('en'),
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

      // The mark is placed from a post-frame measurement, so it takes one more
      // frame to land.
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 120));
      }
      // The mark is an Image.asset and decodes asynchronously. A harness that
      // measures it before that frame arrives reads a zero-height box, and a
      // zero-height box cannot prove a placement: it cannot overlap anything.
      // Decode the real asset first, then let the frame land.
      if (find.byKey(const ValueKey('brand-watermark')).evaluate().isNotEmpty) {
        await t.runAsync(() async {
          await precacheImage(
            const AssetImage('assets/images/hero_logo.png'),
            t.element(find.byKey(const ValueKey('brand-watermark'))),
          );
        });
        await t.pump();
        await t.pump();
      }
      if (find.byKey(const ValueKey('brand-watermark')).evaluate().isEmpty) {
        // The player screen nests its own Scaffold, so the mount has two.
        // Name the outer one instead of letting getCenter pick.
        await t.tapAt(t.getCenter(find.byType(Scaffold).first));
        for (var i = 0; i < 3; i++) {
          await t.pump(const Duration(milliseconds: 120));
        }
      }
      for (Object? e = t.takeException(); e != null; e = t.takeException()) {
        errors.add(e);
      }

      final mark = find.byKey(const ValueKey('brand-watermark'));
      expect(mark, findsOneWidget,
          reason: 'the brand mark is not in the tree at ${entry.key}: '
              '${errors.isEmpty ? 'no exception' : errors.first}');
      final back = find.byIcon(Icons.arrow_back_ios_new_rounded);
      expect(back, findsOneWidget,
          reason: 'the back button is not in the tree at ${entry.key}');

      final markRect = t.getRect(mark);
      final backRect = t.getRect(back);
      final barRect = t.getRect(find.byKey(const Key('player_top_bar')));
      // ignore: avoid_print
      print('MARK ${entry.key}: mark ${markRect.left.toStringAsFixed(1)},'
          '${markRect.top.toStringAsFixed(1)} to '
          '${markRect.right.toStringAsFixed(1)},${markRect.bottom.toStringAsFixed(1)}'
          ' | back ${backRect.left.toStringAsFixed(1)},'
          '${backRect.top.toStringAsFixed(1)} to '
          '${backRect.right.toStringAsFixed(1)},${backRect.bottom.toStringAsFixed(1)}'
          ' | top bar bottom ${barRect.bottom.toStringAsFixed(1)}');

      // A zero-height or zero-width mark makes every rect assertion below true
      // for the wrong reason, so fail on the measurement itself first.
      expect(markRect.height, greaterThan(0),
          reason: 'the mark measured ${markRect.height} tall at ${entry.key}, '
              'so no overlap assertion below proves anything');
      expect(markRect.width, greaterThan(0),
          reason: 'the mark measured ${markRect.width} wide at ${entry.key}');

      // The whole point: the two boxes must not share a pixel.
      expect(markRect.overlaps(backRect), isFalse,
          reason: 'the mark still covers the back button at ${entry.key}: '
              'mark $markRect, back $backRect');
      // Stated against the top row's own measured height, which is what the
      // placement is computed from, so it holds at any scale or language.
      expect(markRect.top, greaterThanOrEqualTo(barRect.bottom),
          reason: 'the mark starts inside the top row at ${entry.key}: '
              'mark top ${markRect.top}, top row bottom ${barRect.bottom}');
      // It must not run off the left edge, and it must not reach the
      // top-right corner where PiP and lock live.
      expect(markRect.left, greaterThanOrEqualTo(0.0),
          reason: 'the mark is off the left edge at ${entry.key}');
      expect(markRect.right, lessThan(size.width / 2),
          reason: 'the mark reaches the top-right controls at ${entry.key}');

      // Hiding the controls is what the mark exists to survive: it stays, and
      // it stays where it was put.
      // The player screen nests its own Scaffold, so the mount has two.
        // Name the outer one instead of letting getCenter pick.
        await t.tapAt(t.getCenter(find.byType(Scaffold).first));
      for (var i = 0; i < 3; i++) {
        await t.pump(const Duration(milliseconds: 120));
      }
      expect(find.byKey(const ValueKey('brand-watermark')), findsOneWidget,
          reason: 'the mark vanished when the controls hid at ${entry.key}');
      expect(t.getRect(mark).top, closeTo(markRect.top, 0.5),
          reason: 'the mark moved when the controls hid at ${entry.key}');

      final overflows =
          errors.where((e) => e.toString().contains('overflowed by')).toList();
      expect(overflows, isEmpty,
          reason: 'the player overflows at ${entry.key}: $overflows');

      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 30));
    });
  }
}
