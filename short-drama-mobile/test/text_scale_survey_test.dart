// Tagged so the sharded suite can leave it out. The survey runs in its own
// job, one size per process, because a size measured after another size in the
// same process reads a state the first one left behind: on 8017e00, 360x640
// read force update 57.0 px as a first mount and clean after 320x640 had run.
@Tags(['survey'])
library;

import 'dart:io';

import 'support/ink_survey.dart';
import 'support/render_fonts.dart';


import 'package:drama_now/core/zt.dart';
import 'package:drama_now/presentation/account/coin_history_screen.dart';
import 'package:drama_now/presentation/app_lock/app_lock_screen.dart';
import 'package:drama_now/presentation/arena/arena_lobby_screen.dart';
import 'package:drama_now/presentation/arena/arena_match_screen.dart';
import 'package:drama_now/presentation/arena/arena_screen.dart';
import 'package:drama_now/presentation/arena/arena_social_screen.dart';
import 'package:drama_now/presentation/character/character_choice_screen.dart';
import 'package:drama_now/presentation/drama/discover_content.dart';
import 'package:drama_now/presentation/drama/my_list_content.dart';
import 'package:drama_now/presentation/drama/series_detail_screen.dart';
import 'package:drama_now/providers/drama/drama_providers.dart';
import 'package:drama_now/services/drama/drama_service.dart';
import 'package:drama_now/presentation/drama/profile_content.dart';
import 'package:drama_now/presentation/drama/rewards_content.dart';
import 'package:drama_now/presentation/drama/search_screen.dart';
import 'package:drama_now/presentation/drama/widgets/player/auto_next_overlay.dart';
import 'package:drama_now/presentation/drama/widgets/player/caption_overlay.dart';
import 'package:drama_now/presentation/drama/widgets/player/lock_overlay.dart';
import 'package:drama_now/presentation/drama/widgets/player_tutorial_overlay.dart';
import 'package:drama_now/presentation/account/delete_account_dialog.dart';
import 'package:drama_now/presentation/character/progress_screen.dart';
import 'package:drama_now/presentation/app_settings/widgets/email_auth_bottom_sheet.dart';
import 'package:drama_now/presentation/app_settings/widgets/language_selection_bottom_sheet.dart';
import 'package:drama_now/presentation/app_settings/widgets/notification_settings_bottom_sheet.dart';
import 'package:drama_now/presentation/app_settings/widgets/sign_in_options_bottom_sheet.dart';
import 'package:drama_now/presentation/drama/shorts_content.dart';
import 'package:drama_now/presentation/games/games_hub.dart';
import 'package:drama_now/presentation/match3/match3_screen.dart';
import 'package:drama_now/presentation/missions/missions_screen.dart';
import 'package:drama_now/presentation/notifications/notifications_screen.dart';
import 'package:drama_now/presentation/snake/snake_screen.dart';
import 'package:drama_now/presentation/trial/trial_screen.dart';
import 'package:drama_now/widgets/main_tab_bar.dart';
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
/// the tall 412x915 that shows what is height-driven and what is not, and the
/// two surfaces the phones in people's hands actually are (360x800, 411x891).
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
/// The instrument lives in test/support/ink_survey.dart so its own test can
/// hold it to known cases. A survey that fails that test must not report.
List<String> _inkFindings(WidgetTester t, String screen, Size size) =>
    inkFindings(t, screen, size);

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
  'Noto Sans CJK SC': ['test/fixtures/fonts/CjkTestSubset.ttf'],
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

/// The series the detail mount draws: long enough a title that the marks and
/// the title have to share the header at 200%.
final SeriesModel _surveySeries = SeriesModel.fromJson({
  'id': 's',
  'slug': 's',
  'title': "I Returned with the Wolf King's Twins",
  'totalEpisodes': 3,
  'releaseYear': 2026,
});

void main() {
  // The instrument's own exam, first. A survey that fails this does not report
  // a list: it has reported confidently and wrongly four times tonight.
  testWidgets('the ink survey passes its own self-test', (t) async {
    await surveySelfTest(t);
  });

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
    // Every card in the app leads here and it was never in the set, which is
    // why the survey could report zero overflows while the action row
    // overflowed by 110 px and the episode chip sat on the title. One screen,
    // three checks: a screen in one is in all of them.
    // No Sizer here: the mount above already has one, and a second one inside
    // it measures a different scale than every other screen on the row.
    'series detail': () => SeriesDetailScreen(
          seriesId: 's',
          initial: _surveySeries,
        ),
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
    // D39, and the hole it exposed: the survey did not mount the overlays, so
    // "zero overflows" was true of the screens it mounts and false about the
    // app. The auto-next overlay overflowed by 61 px in English at 320/200%
    // while Chinese fitted, which is exactly the class a first-launch test in
    // one language never sees.
    // The rest of the overlays, from the design lane's mount recipes. They have
    // no route of their own: they are built over a playing player, so a survey
    // that only mounts screens could never reach them. That is how a 61 px
    // overflow in the auto-next overlay survived three clean gates.
    'tutorial overlay': () => Stack(children: [
          const SizedBox.expand(),
          PlayerTutorialOverlay(onDismiss: () {}),
        ]),
    'lock overlay': () => Stack(children: [
          const SizedBox.expand(),
          LockOverlay(onUnlock: () {}),
        ]),
    'captions overlay': () => Stack(children: [
          const SizedBox.expand(),
          const CaptionOverlay(
            text: 'You think you won? This game was over the moment you walked '
                'in. You just never saw it.',
            fontSize: 14,
          ),
        ]),
    // The dialogs and sheets, each opened through a real route so the surface
    // gets its own Navigator entry and its own constraints.
    'delete dialog': () => _SurfaceHost(
          open: (ctx) => showDialog<void>(
            context: ctx,
            builder: (_) => DeleteAccountDialog(
                onConfirm: (_) async {}, showPasswordField: true),
          ),
        ),
    'level up dialog': () => _SurfaceHost(
          open: (ctx) => showDialog<void>(
            context: ctx,
            builder: (_) => const LevelUpDialog(level: 2),
          ),
        ),
    'email auth sheet': () => _SurfaceHost(
          open: (ctx) => showModalBottomSheet<void>(
            context: ctx,
            isScrollControlled: true,
            builder: (_) => const EmailAuthBottomSheet(),
          ),
        ),
    'sign-in options sheet': () => _SurfaceHost(
          open: (ctx) => SignInOptionsBottomSheet.show(ctx,
              onGoogle: () {},
              onApple: () {},
              onEmail: () {},
              googleLoadingListenable: ValueNotifier<bool>(false),
              appleLoadingListenable: ValueNotifier<bool>(false)),
        ),
    'language sheet': () => _SurfaceHost(
          open: (ctx) => LanguageSelectionBottomSheet.show(ctx),
        ),
    'notification sheet': () => _SurfaceHost(
          open: (ctx) => NotificationSettingsBottomSheet.show(ctx),
        ),
    'auto next': () => AutoNextOverlay(
          nextLabel: 'EP 12 · The Wolf King Returns',
          progress: 0.6,
          secondsLeft: 5,
          onNext: () {},
          onCancel: () {},
        ),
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
    // Clipped, so the ink control fires at 100% as well as 200%: a Row that
    // only overflows threw a RenderFlex error but left no ink outside a clip
    // the user looks through, so at 100% on 412x915 the control produced
    // nothing and the cell reported clean with a dead detector. The ClipRect
    // is the bound, and it is scale-independent by construction.
    // The shell's bottom navigation, mounted the way the shell mounts it. The
    // survey never mounted it, which is why a navigation that broke words at
    // 200% on a device read clean here.
    'main tab bar': () => Column(children: [
          const Expanded(child: SizedBox.shrink()),
          MainTabBar(currentIndex: 0, onTap: (_) {}, isDark: true),
        ]),
    // Proves the word-break detector is alive: nine letters in 40 dp.
    'word-break fixture': () => const Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 40, child: Text('Wonderful')),
        ),
    'detector fixture': () => const Center(
          child: SizedBox(
            width: 40,
            height: 40,
            child: ClipRect(
              child: Row(children: [
                Text('this fixture must overflow at 2.0'),
              ]),
            ),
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
    // The phones the app is actually installed on. A Redmi 10C is about
    // 360x800 logical and most of the audience sits between that and 411x891,
    // so every claim tested by hand lands on a 360 wide screen - and nothing
    // this survey ever rendered was that wide (Main, Dec 9 2026).
    Size(360, 800),
    Size(411, 891),
  ];

  // Two scales, because the APK renders at the phone's own text size: a survey
  // that only ever forces 200% says nothing about the setting every user is on
  // by default, and a screen that passes at 200% can still be wrong at 100%.
  // Both languages, and the en case keeps the label it has always had: the
  // point of adding zh is to measure the app, not to move the numbers the en
  // pass already recorded. ZT.code goes with the locale because this harness
  // mounts screens directly, without main.dart's ZT.sync.
  for (final lang in const ['en', 'zh']) {
  for (final scale in const [2.0, 1.0]) {
  for (final size in sizes) {
    // The size and the scale, both. The first version printed the size alone,
    // so a run's lines could not be told apart from the other scale's - the
    // design lane's transcript carried @320x640@2.0x and this one could not
    // say which of the two scales it had measured.
    final label =
        '${size.width.toInt()}x${size.height.toInt()}@${scale.toStringAsFixed(1)}x'
        '${lang == 'zh' ? ' zh' : ''}';
    final scaleLabel = scale == 1.0 ? '100%' : '200%';
    testWidgets('$scaleLabel text survey at $label', (t) async {
      // The language the case measures. ZT.code is a process global that
      // main.dart sets from the locale, and this harness builds its own
      // MaterialApp, so it has to set it here or every zt() string would stay
      // English inside a zh case and the case would measure nothing new.
      ZT.code = lang;
      addTearDown(() => ZT.code = 'en');
      // The app renders in Inter and Cinzel. Without them the harness draws a
      // fallback face whose metrics are not the app's, so every verdict below
      // would be a claim about a face nobody ships. Same rule as the clip
      // chain and the paint transform, applied to type.
      await t.runAsync(loadRenderFonts);
      final found = <_Overflow>[];
      final broken = <String>[];
      final ink = <String>[];
      // The detector fixture is in this run to prove the ink detector fires.
      // Its finding is the control, not a defect, so it is kept apart - and the
      // gate asserts it was actually here, because an exclusion that matches
      // nothing is the same disease one level up: it would hide a dead detector
      // and report a clean survey.
      final fixtureInk = <String>[];
      final words = <String>[];
      final fixtureWords = <String>[];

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
            overrides: [
              // `initial` only feeds the loading scaffold; the header is built
              // from this provider, so the survey has to answer it.
              seriesDetailProvider('s').overrideWith(
                  (ref) async => SeriesDetailData(series: _surveySeries)),
            ],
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
                    locale: Locale(lang),
                    // The app's own four delegates (lib/main.dart:175-180).
                    // The survey used to pass three and leave Cupertino out;
                    // en survived that, and the zh pass failed every screen
                    // with "a CupertinoLocalizations delegate that supports
                    // zh was not found" - a harness gap that would have read
                    // as 20 app defects.
                    localizationsDelegates: const [
                      AppLocalizations.delegate,
                      GlobalMaterialLocalizations.delegate,
                      GlobalWidgetsLocalizations.delegate,
                      // The app passes this one too (lib/main.dart:179). The
                      // survey left it out, which en survived and zh did not:
                      // every screen failed with "a CupertinoLocalizations
                      // delegate that supports zh was not found" and read as
                      // 20 app defects.
                      GlobalCupertinoLocalizations.delegate,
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
          if (entry.key == 'detector fixture') {
            fixtureInk.addAll(_inkFindings(t, entry.key, size));
          } else {
            ink.addAll(_inkFindings(t, entry.key, size));
          }
          if (entry.key == 'word-break fixture') {
            fixtureWords.addAll(wordBreakFindings(t, entry.key));
          } else {
            words.addAll(wordBreakFindings(t, entry.key));
          }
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
      // Words broken mid-word. A gate since the first count (run 48281539418:
      // en 14 on 4 screens, zh 6 on 1): no Latin word breaks in the middle
      // anywhere in the app. The fixture is asserted so the gate cannot go
      // quiet, and 'main tab bar' stays mounted so the shell's navigation is
      // always in the list.
      // ignore: avoid_print
      print('SURVEY WORD TOTAL @$label: ${words.length} broken words on '
          '${words.map((f) => f.split(':').first).toSet().length} screens');
      for (final f in words) {
        // ignore: avoid_print
        print('SURVEY WORD ITEM @$label: $f');
      }
      expect(fixtureWords, isNotEmpty,
          reason: 'the word-break fixture produced no finding, so the '
              'word-break detector is dead and its count proves nothing');
      expect(words, isEmpty,
          reason: 'a Latin word breaks in the middle at 200% text: '
              '${words.join('; ')}');
      expect(screens.containsKey('main tab bar'), isTrue,
          reason: "the shell's navigation must stay in the survey list");
      // The fixture's own finding is the proof the detector is alive, so it is
      // asserted rather than ignored.
      expect(fixtureInk, isNotEmpty,
          reason: 'the detector fixture produced no ink finding, so the ink '
              'detector is dead and this survey proves nothing at 200% text');
      expect(ink, isEmpty,
          reason: 'ink leaves a clip the user looks through, or the screen, at '
              '200% text: ${ink.join('; ')}');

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
  }
}

/// Opens a surface through a real route after the first frame, so a dialog or
/// a sheet is measured in the constraints it actually ships with.
class _SurfaceHost extends StatefulWidget {
  const _SurfaceHost({required this.open});
  final Future<void> Function(BuildContext) open;

  @override
  State<_SurfaceHost> createState() => _SurfaceHostState();
}

class _SurfaceHostState extends State<_SurfaceHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.open(context);
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
