// Tagged so the sharded suite can leave it out. The survey runs in its own
// job, one size per process, because a size measured after another size in the
// same process reads a state the first one left behind: on 8017e00, 360x640
// read force update 57.0 px as a first mount and clean after 320x640 had run.
@Tags(['survey'])
library;

import 'dart:io';

import 'package:drama_now/presentation/account/coin_history_screen.dart';
import 'package:drama_now/presentation/app_lock/app_lock_screen.dart';
import 'package:drama_now/presentation/arena/arena_lobby_screen.dart';
import 'package:drama_now/presentation/arena/arena_match_screen.dart';
import 'package:drama_now/presentation/arena/arena_screen.dart';
import 'package:drama_now/presentation/arena/arena_social_screen.dart';
import 'package:drama_now/presentation/character/character_choice_screen.dart';
import 'package:drama_now/presentation/drama/discover_content.dart';
import 'package:drama_now/presentation/drama/my_list_content.dart';
import 'package:drama_now/presentation/drama/profile_content.dart';
import 'package:drama_now/presentation/drama/rewards_content.dart';
import 'package:drama_now/presentation/drama/search_screen.dart';
import 'package:drama_now/presentation/drama/shorts_content.dart';
import 'package:drama_now/presentation/games/games_hub.dart';
import 'package:drama_now/presentation/match3/match3_screen.dart';
import 'package:drama_now/presentation/missions/missions_screen.dart';
import 'package:drama_now/presentation/notifications/notifications_screen.dart';
import 'package:drama_now/presentation/snake/snake_screen.dart';
import 'package:drama_now/presentation/trial/trial_screen.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/models/drama/episode_model.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/episode_player_screen.dart';
import 'package:drama_now/presentation/auth/login_screen.dart';
import 'package:drama_now/presentation/maintenance/maintenance_screen.dart';
import 'package:drama_now/models/force_update_status.dart';
import 'package:drama_now/widgets/force_update_dialog.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

/// Register item 1 survey: what large text does to the screens that ship?
///
/// The app used to pin textScaler to 1.0 in main.dart, so nothing was ever
/// laid out at the system scale. This renders each screen at 200% and records
/// every overflow with its pixel amount. The list it prints is the work queue.
///
/// Mount what the app mounts, or the numbers are a different app:
///   - the real font files, registered through FontLoader (a substituted face
///     measures a different string width),
///   - AppTheme.darkTheme (the theme carries the type scale: a bare MaterialApp
///     measured the Arena hub clean where the app theme shows the audit's 53 px),
///   - the app's localizations delegates,
///   - Sizer, which scales type off the screen the way the app does,
///   - the same MultiProvider stack main.dart builds, with CharacterService
///     awaited ready. Without it CharacterChoiceScreen throws on
///     `context.read<CharacterService>()` in initState and an empty widget tree
///     reads as "no overflow".
///
/// A screen that throws anything that is not an overflow prints SURVEY ERROR.
/// An instrument that counts a build failure as a pass is worse than no survey.
///
/// Heights matter as much as widths. A 320x915 surface is tablet-shaped and
/// hides vertical overflow: the audit measured 163 px of bottom overflow on
/// Character choice at 320x568, which a 915-tall viewport never shows. So the
/// survey runs the two phone heights the app ships on (320x568, 360x640) plus
/// the tall 412x915 that shows what is height-driven and what is not.
///
/// Two ways a screen can look clean and still overflow, both live in this
/// run. The weekly offer card sits below the fold at 320, so anything that
/// reads only the visible screen never sees it, and a RenderFlex overflow is
/// reported at layout rather than at paint, so a check that does not hold the
/// state that fails (balance 250 against an offer of 560, the button disabled
/// and reading "Not enough coins", which is 209.7 of the 273.2 px the row
/// has) lays out a different row and calls it clean. Mount the whole tab at
/// the size, pump until the offer loads, and keep every error's creator chain.
///
/// Positive control: the audit filed item 76 against the Arena screens at
/// 200% on a 320 phone (hub 53 px, match 88 px). If the 320x568 row does not
/// reproduce them, the instrument is wrong, not the audit.
class _Overflow {
  _Overflow(this.screen, this.axis, this.pixels, this.text);
  final String screen;
  final String axis;
  final double pixels;
  final String text;

  @override
  String toString() => '$screen: ${pixels.toStringAsFixed(1)} px on the $axis';
}


/// Glyph ink that leaves its own box, or the screen, on a screen that does not
/// scroll.
///
/// Why this exists: the overflow detector below only sees what a RenderFlex
/// complains about. A label cut by its own box, a paragraph painting past the
/// screen edge and a control pushed off the bottom all report "no overflow",
/// and that is how a green 22-screen survey missed nearly every defect of
/// Dec 6. The survey was measuring the wrong thing for the states that matter.
///
/// The ink comes from getBoxesForSelection, not from the paragraph's size: a
/// paragraph's box is clamped to its parent, so a box comparison reports
/// "inside" for ink painting outside it.
///
/// Scrollable content is exempt from the screen bound on the axis it scrolls,
/// because content continuing past the fold is a list being a list, and a
/// horizontal strip's next chip past the right edge is the strip continuing
/// (Main's ruling, Dec 7). What is still asserted for it is ink against its own
/// box, which is where a cut word shows up.
List<String> _inkFindings(WidgetTester t, String screen, Size size) {
  final out = <String>[];
  final screenRect = Offset.zero & size;
  // A glyph's ink can sit a hair outside its box from font metrics and
  // letterSpacing alone; half a dp is not a defect.
  const tol = 0.5;
  for (final p in t.allRenderObjects.whereType<RenderParagraph>()) {
    final plain = p.text.toPlainText();
    if (plain.trim().isEmpty) continue;
    final boxes = p.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: plain.length));
    if (boxes.isEmpty) continue;
    var ink = boxes.first.toRect();
    for (final b in boxes.skip(1)) {
      ink = ink.expandToInclude(b.toRect());
    }
    if (ink.width <= 0 || ink.height <= 0) continue;
    if (ink.left < -tol ||
        ink.top < -tol ||
        ink.right > p.size.width + tol ||
        ink.bottom > p.size.height + tol) {
      out.add('$screen: "$plain" ink ${_rectText(ink)} leaves its own box '
          '${_rectText(Offset.zero & p.size)}');
    }
    if (_inViewport(p)) continue;
    final at = p.localToGlobal(Offset.zero);
    final global = Rect.fromLTRB(at.dx + ink.left, at.dy + ink.top,
        at.dx + ink.right, at.dy + ink.bottom);
    if (!screenRect.inflate(tol).contains(global.topLeft) ||
        !screenRect.inflate(tol).contains(global.bottomRight)) {
      out.add('$screen: "$plain" paints off the screen at ${_rectText(global)} '
          'on a ${size.width.toInt()}x${size.height.toInt()}');
    }
  }
  // Controls: a button's own box off the screen is a control the user cannot
  // reach, even when its label happens to be legible.
  for (final e
      in find.byWidgetPredicate((w) => w is ButtonStyleButton).evaluate()) {
    final ro = e.renderObject;
    if (ro is! RenderBox || !ro.hasSize) continue;
    if (_inViewport(ro)) continue;
    final r = ro.localToGlobal(Offset.zero) & ro.size;
    if (!screenRect.inflate(tol).contains(r.topLeft) ||
        !screenRect.inflate(tol).contains(r.bottomRight)) {
      out.add('$screen: a button paints off the screen at ${_rectText(r)}');
    }
  }
  return out;
}

String _rectText(Rect r) =>
    '${r.left.toStringAsFixed(1)},${r.top.toStringAsFixed(1)} '
    '${r.width.toStringAsFixed(1)}x${r.height.toStringAsFixed(1)}';

/// Whether this render object sits inside a scroll viewport.
bool _inViewport(RenderObject o) {
  var p = o.parent;
  var guard = 0;
  while (p != null && guard++ < 200) {
    if (p is RenderViewport || p is RenderShrinkWrappingViewport) return true;
    p = p.parent;
  }
  return false;
}

/// Families the app declares in pubspec.yaml and renders text in.
const _families = <String, List<String>>{
  'Inter': [
    'assets/fonts/Inter-Regular.ttf',
    'assets/fonts/Inter-Medium.ttf',
    'assets/fonts/Inter-SemiBold.ttf',
    'assets/fonts/Inter-Bold.ttf',
    'assets/fonts/Inter-Light.ttf',
    'assets/fonts/Inter-ExtraBold.ttf',
    'assets/fonts/Inter-Black.ttf',
  ],
  'Cinzel': ['assets/fonts/Cinzel-Regular.ttf', 'assets/fonts/Cinzel-Bold.ttf'],
  'NotoNaskhArabic': [
    'assets/fonts/NotoNaskhArabic-Regular.ttf',
    'assets/fonts/NotoNaskhArabic-Bold.ttf',
  ],
  'JetBrainsMono': [
    'assets/fonts/JetBrainsMono-Regular.ttf',
    'assets/fonts/JetBrainsMono-SemiBold.ttf',
  ],
  'PlayfairDisplay': ['assets/fonts/PlayfairDisplay-Bold.ttf'],
  'Poppins': ['assets/fonts/Poppins-ExtraBold.ttf'],
  // The Chinese frames need a CJK face; the app bundles none and falls back to
  // a system one, so the audit lane's subset stands in, as it does for the
  // audit. 1217 characters, 176 KB, in the tree.
  'Noto Sans SC': ['test/fixtures/fonts/CjkTestSubset.ttf'],
};

/// google_fonts names each weight as its own family: GoogleFonts.inter(
/// fontWeight: FontWeight.w700) asks the engine for 'Inter_700', not 'Inter'.
/// A harness that registers only 'Inter' lays the first frame out in a
/// fallback face with the wrong metrics - that is how this survey reported the
/// force-update Row at 59.0 px on a Row the app does not overflow at all.
/// This maps a bundled file to the variant part of the name google_fonts uses,
/// or null for a file that is not a google_fonts weight (the CJK subset is a
/// stand-in for a system face, not a family the app asks google_fonts for).
String? _variantOf(String path) {
  final file = path.split('/').last;
  final dash = file.indexOf('-');
  if (dash < 0) return null;
  final part = file.substring(dash + 1).replaceAll('.ttf', '');
  const byFilePart = <String, String>{
    'Thin': '100',
    'ExtraLight': '200',
    'Light': '300',
    'Regular': 'regular',
    'Medium': '500',
    'SemiBold': '600',
    'Bold': '700',
    'ExtraBold': '800',
    'Black': '900',
  };
  return byFilePart[part];
}

/// A file inside the Flutter SDK running these tests, or null. Material icons
/// are a font too, and an icon that paints as a box measures wrong.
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

/// The real player needs a video platform. This one initialises instantly and
/// never paints a frame, so the screen mounts for real - the same seam the
/// lock-gate test uses - instead of measuring a stand-in widget that would
/// only measure itself.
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

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // google_fonts resolves a family asynchronously on first use and, with
    // fetching on, may race the first frame. Off, it uses the family name it
    // was configured with, which is the family registered below.
    GoogleFonts.config.allowRuntimeFetching = false;
    VideoPlayerPlatform.instance = _FakeVideo();
    var loaded = 0;
    for (final family in _families.entries) {
      final loader = FontLoader(family.key);
      for (final path in family.value) {
        final file = File(path);
        if (!file.existsSync()) continue;
        final bytes = file.readAsBytesSync();
        loader.addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
        loaded++;
      }
      await loader.load();
    }
    // The same files again under the names google_fonts actually asks for.
    // Without this the first frame of every screen renders in a fallback face,
    // and a survey that measures the first frame reports metrics the app never
    // uses. Registering is the fix; dropping the first frame would hide real
    // first-frame defects along with the artifact.
    for (final family in _families.entries) {
      for (final path in family.value) {
        final file = File(path);
        final variant = _variantOf(path);
        if (!file.existsSync() || variant == null) continue;
        final loader = FontLoader('${family.key}_$variant')
          ..addFont(Future<ByteData>.value(
              ByteData.sublistView(file.readAsBytesSync())));
        await loader.load();
        loaded++;
      }
    }
    final icons = _sdkFile(
        'bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (icons != null) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future<ByteData>.value(
            ByteData.sublistView(File(icons).readAsBytesSync())));
      await loader.load();
      loaded++;
    }
    // ignore: avoid_print
    print('SURVEY FONTS: $loaded files over ${_families.length} families');
    await MockApi.instance.ensureLoaded();
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  // A registration that uses the wrong names registers nothing the app reads,
  // and the survey goes back to measuring a fallback face. Ask google_fonts
  // what it asks the engine for, so this cannot drift.
  test('the survey registers the family names google_fonts asks for', () {
    expect(GoogleFonts.inter(fontWeight: FontWeight.w400).fontFamily,
        'Inter_regular');
    expect(GoogleFonts.inter(fontWeight: FontWeight.w700).fontFamily,
        'Inter_700');
    expect(GoogleFonts.inter(fontWeight: FontWeight.w800).fontFamily,
        'Inter_800');
    expect(_variantOf('assets/fonts/Inter-ExtraBold.ttf'), '800');
    expect(_variantOf('assets/fonts/Inter-Regular.ttf'), 'regular');
  });

  final screens = <String, Widget Function()>{
    'snake': () => const SnakeScreen(),
    'match3': () => const Match3Screen(),
    'arena lobby': () => const ArenaLobbyScreen(),
    // The hub is the screen the audit filed 53 px against: it needs the
    // bundled mock for its rank and opponents, so it is mounted the way that
    // lane mounts it, without a Scaffold wrapper.
    'arena hub': () => const ArenaScreen(),
    'arena match': () => const ArenaMatchScreen(
        opponentName: 'Rival', opponentPower: 240, modeTitle: 'Challenge'),
    'trial': () => const TrialScreen(),
    // The tab screens. Two are Riverpod consumers, so the whole tree is
    // wrapped in a ProviderScope below.
    'missions': () => const MissionsScreen(),
    'discover': () => const DiscoverContent(),
    // The rewards tab mounts DailyHubCard, so the card is covered here in the
    // constraints it actually ships with. Do not re-add DailyHubCard as its
    // own mount: on its own in a bounded Scaffold body it overflows by 273 px
    // at 320, but its only parent is this tab, and this tab is clean. A
    // widget mounted outside its real parent measures the harness, not the app.
    'rewards': () => const RewardsContent(),
    'app lock': () => const AppLockScreen(),
    'profile': () => const ProfileContent(),
    'shorts': () => const ShortsContent(),
    'my list': () => const MyListContent(),
    'search': () => const SearchScreen(),
    'games hub': () => const GamesHub(),
    'notifications': () => const NotificationsScreen(),
    'coin history': () => const CoinHistoryScreen(balance: 120),
    'character choice': () => const CharacterChoiceScreen(),
    // The three screens the 200% work of Dec 6 touched and the survey did not
    // mount: a sign-in screen, the screen that says the app is down, and the
    // dialog that refuses to let you in until you update. Without them a green
    // run said nothing about any of the three.
    'login': () => const LoginScreen(),
    'maintenance': () => const MaintenanceScreen(),
    'force update': () => const ForceUpdateDialog(
          status: ForceUpdateStatus(
            updateType: UpdateType.force,
            currentBuildNumber: 12,
            minBuildNumber: 20,
            latestBuildNumber: 24,
            storeUrl: 'https://example.invalid/app',
          ),
        ),
    'arena social': () => const ArenaSocialScreen(),
    // The screen the app exists for, mounted for real: the actual player with
    // a stubbed video platform, a free first episode so it plays, and the
    // first-run coach marks up because SharedPreferences starts empty. This is
    // the state that produced two of this project's defects, so a 200% table
    // without it is not a gate.
    'player': () => EpisodePlayerScreen(
          series: SeriesModel(
              id: 's', slug: 's', title: 'S', coverImageUrl: 'https://x.test/a.jpg'),
          episodes: [_ep(1, free: true), _ep(2, free: false), _ep(3, free: false)],
        ),
    // The detector's own control, and the only one that is permanent. It has
    // nothing to do with app code: a Row that cannot fit in 40 dp at 2.0 must
    // overflow on every run, so "no overflow on the other screens" means the
    // detector works and found nothing. A control that depends on the app
    // still being broken stops being a control the day the app is fixed.
    'detector fixture': () => const Center(
          child: SizedBox(
            width: 40,
            height: 40,
            child: Row(children: [
              Text('this fixture must overflow at 2.0'),
            ]),
          ),
        ),
  };

  // Two phone heights the app actually ships on, plus the tall surface the
  // first version of this survey used. A screen can pass at 915 and clip at
  // 568; that is the whole point of the extra rows.
  const sizes = <Size>[
    Size(320, 640), // the audit's surface for Character choice
    Size(320, 568),
    Size(360, 640),
    Size(412, 915),
  ];

  for (final size in sizes) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';
    testWidgets('200% text survey at $label', (t) async {
      final found = <_Overflow>[];
      final broken = <String>[];
      final ink = <String>[];

      for (final entry in screens.entries) {
        final errors = <String>[];
        final previous = FlutterError.onError;
        FlutterError.onError = (details) {
          // details.toString(), not exceptionAsString(): the summary line
          // says "a RenderFlex overflowed by 103 px" and drops the creator
          // chain, which is the widget and line that make it fixable. The
          // gate reads the same "overflowed by N pixels" text either way.
          errors.add(details.toString());
        };
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1.0;

        // The screen reads CharacterService in initState; the app creates it
        // at startup and it is ready before the first frame. Same here.
        late CharacterService chars;
        await t.runAsync(() async {
          chars = CharacterService();
          await chars.ready;
        });

        try {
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
                    locale: const Locale('en'),
                    localizationsDelegates: const [
                      AppLocalizations.delegate,
                      GlobalMaterialLocalizations.delegate,
                      GlobalWidgetsLocalizations.delegate,
                    ],
                    supportedLocales: AppLocalizations.supportedLocales,
                    home: Scaffold(body: entry.value()),
                  ),
                ),
              ),
            ),
          ));
          for (var pass = 0; pass < 3; pass++) {
            await t.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 400)));
            for (var i = 0; i < 5; i++) {
              await t.pump(const Duration(milliseconds: 200));
            }
          }
          // Ink pass (Main, Dec 7): the overflow detector cannot see a label
          // cut by its own box, ink past the screen edge, or a control pushed
          // off the bottom. This is the class tonight's defects lived in.
          ink.addAll(_inkFindings(t, entry.key, size));
          final thrown = t.takeException();
          if (thrown != null) errors.add(thrown.toString());
        } catch (e) {
          errors.add(e.toString());
        } finally {
          FlutterError.onError = previous;
        }

        for (final e in errors) {
          for (final m in RegExp(
                  r'overflowed by ([0-9.]+) pixels on the ([a-z]+)')
              .allMatches(e)) {
            found.add(_Overflow(
                entry.key, m.group(2)!, double.parse(m.group(1)!), e));
          }
        }
        // Anything that is not an overflow means the screen did not render as
        // shipped. Say so instead of reporting it clean.
        final others = errors
            .where((e) => !e.contains('overflowed by'))
            .toList();
        if (others.isNotEmpty) {
          broken.add(entry.key);
          // ignore: avoid_print
          print('SURVEY ERROR ${entry.key} @$label: '
              '${others.first.split('\n').first}');
        }
        // One line per screen either way, so the survey shows what it covered.
        final mine = found.where((f) => f.screen == entry.key).toList();
        if (mine.isNotEmpty) {
          final lines = mine.first.text.split('\n');
          final start = lines.indexWhere((l) => l.contains('overflowed by'));
          // ignore: avoid_print
          print('SURVEY TRACE ${entry.key} @$label:\n'
              '${lines.skip(start < 0 ? 0 : start).take(14).join('\n')}');
        }
        // ignore: avoid_print
        print('SURVEY ${entry.key} @$label: '
            '${mine.isEmpty ? 'no overflow' : mine.map((f) => '${f.pixels.toStringAsFixed(1)} px ${f.axis}').join(', ')}');
      }

      // The player owns timers (dwell, watch ticks). Drop the tree and let
      // them run out, or the binding fails the test on a pending timer and
      // the run's numbers are lost with it.
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 30));
      addTearDown(t.view.reset);
      // The fixture is not a finding. Count only the app's own screens.
      final real =
          found.where((f) => f.screen != 'detector fixture').toList();
      // ignore: avoid_print
      print('SURVEY TOTAL @$label: ${real.length} overflows on '
          '${real.map((f) => f.screen).toSet().length} screens, '
          '${broken.length} screens threw');
      for (final f in real) {
        // ignore: avoid_print
        print('SURVEY ITEM @$label: $f');
      }

      // ignore: avoid_print
      print('SURVEY INK TOTAL @$label: ${ink.length} findings on '
          '${ink.map((f) => f.split(':').first).toSet().length} screens');
      for (final f in ink) {
        // ignore: avoid_print
        print('SURVEY INK ITEM @$label: $f');
      }
      expect(ink, isEmpty,
          reason: 'ink leaves its own box or the screen at 200% text: '
              '${ink.join('; ')}');

      // This is a gate, not a report: one real overflow fails the run. The
      // fixture is asserted separately below and is never counted here.
      expect(real, isEmpty,
          reason: 'these screens overflow at 200% text: '
              '${real.map((f) => f.toString()).join('; ')}');

      // Permanent control: the detector must always catch the fixture. The
      // audit's 53 px (hub) and 163 px (character choice at 320x640) were
      // reproduced exactly by this instrument on the pre-fix trees, 43f494f
      // and d866d45; they cannot reproduce on a tree where the fixes have
      // landed, so they are recorded here rather than asserted.
      final fixture =
          found.where((f) => f.screen == 'detector fixture').toList();
      expect(fixture, isNotEmpty,
          reason: 'the fixture overflows by construction; if the detector did '
              'not see it, every "no overflow" line in this run is worthless');
      // ignore: avoid_print
      print('SURVEY CONTROL @$label: detector caught the fixture '
          '(${fixture.map((f) => '${f.pixels.toStringAsFixed(1)} px ${f.axis}').join(', ')})');
      // A screen that threw is not a screen that passed.
      expect(broken, isEmpty,
          reason: 'these screens did not render in the harness: $broken');
    });
  }
}
