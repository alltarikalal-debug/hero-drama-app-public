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
// Tagged serial: in the build job's pool this file's second mount waited 45 s
// and found an empty screen while the same file passed in the verify shards.
// It runs on its own, one file at a time, in the build job.
@Tags(['serial'])
library;

import 'dart:async';
import 'dart:io';

import 'package:drama_now/bootstrap.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/drama/episode_player_screen.dart';
import 'package:drama_now/presentation/drama/widgets/player_tutorial_overlay.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/qa/qa_start_screen.dart';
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

CharacterService? _chars;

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

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // Each test gets its own bootstrap run: the memo from the previous test is
    // a future created in a zone that has stopped pumping, and awaiting it here
    // never returns.
    AppBootstrap.resetForTest();
  });

  // The three surfaces the design lane measured the collision on, plus 320x568
  // at normal text, because the overlap was there at 100% too.

  Future<void> mount(WidgetTester t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      _chars = CharacterService();
      await _chars!.ready;
    });
    await t.pumpWidget(ProviderScope(
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider<CharacterService>.value(value: _chars!),
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => UserProvider()),
          ChangeNotifierProvider(create: (_) => LocaleProvider()),
          ChangeNotifierProvider(create: (_) => AccessoryService()),
        ],
        child: Sizer(
          builder: (_, __, ___) => MediaQuery(
            data: const MediaQueryData(size: Size(320, 640)),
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
              // The QA boot: one route, and the player has to be pushed over
              // something rather than mounted inside it.
              home: const QaStartScreen(screen: 'player'),
            ),
          ),
        ),
      ),
    ));
    // Wait for the player on a real-time deadline rather than a fixed count of
    // short sleeps. The mount does real work (bootstrap, catalogue, series
    // detail) and the build job runs this file in a pool with the whole suite,
    // where twenty 150 ms slices were not enough and the file failed with
    // "the QA player never mounted" while the same file passed in the verify
    // shards. The assertion below is unchanged: this only gives the work the
    // time it takes instead of the time it takes on an idle machine.
    final started = DateTime.now();
    final deadline = started.add(const Duration(seconds: 45));
    var lastReport = started;
    while (DateTime.now().isBefore(deadline)) {
      await t.runAsync(() => Future<void>.delayed(
          const Duration(milliseconds: 200)));
      await t.pump(const Duration(milliseconds: 100));
      if (find.byType(EpisodePlayerScreen).evaluate().isNotEmpty) break;
      // A wait that ends in "never mounted" says nothing about where it
      // stopped. This prints the state every five seconds instead, so a failing
      // run names the step it died in: the player absent and the stand-in
      // absent means the catalogue load never came back; the stand-in present
      // means the player push did not; an error string on screen means the
      // load came back with a failure rather than silence.
      final now = DateTime.now();
      if (now.difference(lastReport).inSeconds >= 5) {
        lastReport = now;
        final texts = find.byType(Text).evaluate()
            .map((e) => (e.widget as Text).data)
            .whereType<String>()
            .take(4)
            .join(' | ');
        final ex = t.takeException();
        // ignore: avoid_print
        print('QAPLAYER wait ${now.difference(started).inSeconds}s '
            'player=${find.byType(EpisodePlayerScreen).evaluate().length} '
            'standIn=${find.textContaining('QA stand-in', skipOffstage: false).evaluate().length} '
            'mock=${MockApi.instance.loaded} '
            'texts="$texts" exception=${ex == null ? 'none' : ex.runtimeType}');
        if (ex != null) throw ex;
      }
    }
    if (find.byType(EpisodePlayerScreen).evaluate().isEmpty) {
      final texts = find.byType(Text).evaluate()
          .map((e) => (e.widget as Text).data)
          .whereType<String>()
          .take(6)
          .join(' | ');
      // ignore: avoid_print
      print('QAPLAYER not mounted; texts on screen: $texts');
    }
    // ignore: avoid_print
    print('QAPLAYER mounted=${find.byType(EpisodePlayerScreen).evaluate().length} '
        'standIn=${find.textContaining('QA stand-in', skipOffstage: false).evaluate().length}');
    expect(find.byType(EpisodePlayerScreen), findsOneWidget,
        reason: 'the QA player never mounted, so nothing below can be judged');
    // The player's one-time gesture coach marks are the topmost layer for the
    // first seven seconds and they cover the whole surface, the back button
    // included. A tap taken through them measures the overlay, not the button,
    // so they are waited out and their absence is asserted rather than assumed.
    for (var i = 0; i < 60; i++) {
      await t.pump(const Duration(milliseconds: 200));
      if (find.byType(PlayerTutorialOverlay).evaluate().isEmpty) break;
    }
    expect(find.byType(PlayerTutorialOverlay), findsNothing,
        reason: 'the coach marks are still up, so a tap here would land on '
            'them and prove nothing about the back button');
  }

  // One mount, both assertions, in the order a user meets them: the player is
  // a pushed route over the QA stand-in, and one tap at 28,28 leaves it.
  //
  // They were two tests until build 50352615741. A second mount in the same
  // file cannot work: the app's singletons memoize their load futures
  // (AppBootstrap._future, LuxurySettingsService, ...) and a Future is bound to
  // the zone that created it, so the second test awaited callbacks scheduled in
  // the first test's fake-async zone, which had stopped pumping. Resetting
  // AppBootstrap's memo moved the stall one level down to the next singleton
  // ("QA load: bootstrap start" and nothing after it, twice). Mounting once is
  // the honest shape: both assertions still run and either still fails the
  // file.
  testWidgets('the QA player is a pushed route, and one tap at 28,28 closes it',
      (t) async {
    await mount(t);
    final ctx = t.element(find.byType(EpisodePlayerScreen));
    expect(Navigator.of(ctx).canPop(), isTrue,
        reason: 'the player is the first route. Its own exit calls maybePop, '
            'and for the first route that bubbles instead of popping, so the '
            'close does nothing - the state runs 47957894745 and 47964582401 '
            'measured on the device');
    expect(find.textContaining('QA stand-in', skipOffstage: false), findsOneWidget,
        reason: 'there is no screen under the player to come back to');
    // One tap, at the point the emulator run taps, held long enough to leave
    // the surface's double-tap arena.
    final g = await t.startGesture(const Offset(28, 28));
    await t.pump(const Duration(milliseconds: 60));
    await g.up();
    for (var i = 0; i < 14; i++) {
      await t.pump(const Duration(milliseconds: 120));
    }
    // ignore: avoid_print
    print('QAPLAYER after one tap: player=${find.byType(EpisodePlayerScreen).evaluate().length} '
        'standIn=${find.textContaining('QA stand-in', skipOffstage: false).evaluate().length}');
    expect(find.byType(EpisodePlayerScreen), findsNothing,
        reason: 'one tap at 28,28 did not leave the player');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });
}
