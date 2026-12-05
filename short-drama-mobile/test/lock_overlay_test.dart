// Player audit harness (register item 34; player findings 36 onward).
//
// Mounts the app's own EpisodePlayerScreen with the bundled mock, the app's
// fonts loaded, and a fake video_player platform so the control layer renders
// over a black surface. Layout and pixels are measured here; anything about
// playback over time is behavioural and belongs on the emulator.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart' as pv;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/drama/episode_model.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/episode_player_screen.dart';
import 'package:drama_now/presentation/drama/widgets/player/chapter_progress_bar.dart';
import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/app_config_service.dart';
import 'package:drama_now/services/drama/drama_service.dart';
import 'package:drama_now/services/episode_social.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/core/zt.dart';

import 'fake_video_platform.dart';

Future<void> _loadFonts() async {
  const families = <String, List<String>>{
    'Inter': [
      'assets/fonts/Inter-Regular.ttf',
      'assets/fonts/Inter-Medium.ttf',
      'assets/fonts/Inter-SemiBold.ttf',
      'assets/fonts/Inter-Bold.ttf',
      'assets/fonts/Inter-ExtraBold.ttf',
      'assets/fonts/Inter-Black.ttf',
      'assets/fonts/Inter-Light.ttf',
    ],
    'PlayfairDisplay': ['assets/fonts/PlayfairDisplay-Bold.ttf'],
    'Cinzel': ['assets/fonts/Cinzel-Regular.ttf', 'assets/fonts/Cinzel-Bold.ttf'],
    'Poppins': ['assets/fonts/Poppins-ExtraBold.ttf'],
    'JetBrainsMono': [
      'assets/fonts/JetBrainsMono-Regular.ttf',
      'assets/fonts/JetBrainsMono-SemiBold.ttf'
    ],
    // google_fonts asks for weight-suffixed family names; a harness that
    // registers only 'Inter' renders every line as test-font tofu.
    'Inter_300': ['assets/fonts/Inter-Light.ttf'],
    'Inter_regular': ['assets/fonts/Inter-Regular.ttf'],
    'Inter_400': ['assets/fonts/Inter-Regular.ttf'],
    'Inter_500': ['assets/fonts/Inter-Medium.ttf'],
    'Inter_600': ['assets/fonts/Inter-SemiBold.ttf'],
    'Inter_700': ['assets/fonts/Inter-Bold.ttf'],
    'Inter_800': ['assets/fonts/Inter-ExtraBold.ttf'],
    'Cinzel_700': ['assets/fonts/Cinzel-Bold.ttf'],
    'Cinzel_regular': ['assets/fonts/Cinzel-Regular.ttf'],
    'MaterialIcons': [
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
    ],
    'Roboto': [
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf'
    ],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final p in e.value) {
      try {
        final bytes = File(p).readAsBytesSync();
        loader.addFont(Future.value(ByteData.view(bytes.buffer)));
      } catch (_) {}
    }
    await loader.load();
  }
}

Widget _wrap(Widget child, Locale locale, double scale) {
  final base = AppTheme.darkTheme;
  return ProviderScope(
    child: pv.MultiProvider(
      providers: [
        pv.ChangeNotifierProvider(create: (_) => ThemeProvider()),
        pv.ChangeNotifierProvider(create: (_) => UserProvider()),
        pv.ChangeNotifierProvider(create: (_) => LocaleProvider()),
        pv.ChangeNotifierProvider(create: (_) => CharacterService()),
        pv.ChangeNotifierProvider(create: (_) => AccessoryService()),
      ],
      child: Sizer(
        builder: (context, _, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: locale,
          supportedLocales: const [Locale('en'), Locale('zh')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: base.copyWith(
            textTheme: base.textTheme
                .apply(fontFamily: 'Inter', fontFamilyFallback: ['NotoSansSC']),
            primaryTextTheme: base.primaryTextTheme.apply(
                fontFamily: 'Inter', fontFamilyFallback: ['NotoSansSC']),
          ),
          builder: (ctx, nav) => MediaQuery(
            data: MediaQuery.of(ctx)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: nav ?? const SizedBox.shrink(),
          ),
          home: Scaffold(backgroundColor: Colors.black, body: child),
        ),
      ),
    ),
  );
}

String _r(Rect? r) => r == null
    ? 'none'
    : 'x${r.left.toStringAsFixed(1)}..${r.right.toStringAsFixed(1)} '
        'y${r.top.toStringAsFixed(1)}..${r.bottom.toStringAsFixed(1)} '
        '(${r.width.toStringAsFixed(1)}x${r.height.toStringAsFixed(1)})';

Rect? _rectOf(WidgetTester tester, Finder f) {
  final els = f.evaluate();
  if (els.isEmpty) return null;
  final b = els.first.renderObject;
  if (b is! RenderBox || !b.hasSize || !b.attached) return null;
  return b.localToGlobal(Offset.zero) & b.size;
}

Future<void> _run(
  WidgetTester tester,
  String tag,
  double w,
  double h, {
  bool tutorial = false,
  bool failCreate = false,
  bool hideControls = false,
  bool openSettings = false,
  bool openComments = false,
  int seedComments = 0,
  bool skipIntroSeq = false,
  bool locked = false,
  bool openEpisodes = false,
  double scale = 1.0,
}) async {
  ZT.code = 'en';
  tester.view.physicalSize = Size(w, h);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{
    if (!tutorial) 'player_tutorial_seen': true,
  });
  VideoPlayerPlatform.instance = FakeVideoPlayerPlatform(failCreate: failCreate);

  final list = await tester.runAsync(() async =>
      (await DramaService.instance.fetchForYou(limit: 6))
          .valueOr(const <SeriesModel>[]));
  final s = (list ?? const <SeriesModel>[]).first;
  final eps = <EpisodeModel>[
    for (var i = 1; i <= (openEpisodes ? 30 : 3); i++)
      EpisodeModel(
        id: '${s.id}-e$i',
        seriesId: s.id,
        episodeNumber: i,
        title: 'Episode $i',
        isFree: locked ? false : i == 1,
        // The gate reads isUnlocked / isVipOnly / coinCost, not isFree:
        // a priced, unlocked-flag-off episode is what puts the player in
        // coinLocked and renders the coin CTA with the VIP card.
        coinCost: locked ? 400 : 0,
        isUnlocked: locked ? false : true,
        durationSeconds: 95,
      ),
  ];

  if (seedComments > 0) {
    await tester.runAsync(() async {
      await EpisodeSocial.instance.load();
      for (var i = 1; i <= seedComments; i++) {
        await EpisodeSocial.instance.addComment(
            '${s.id}-e1', 'Comment number $i, written on this episode.');
      }
    });
  }

  await tester.pumpWidget(
      _wrap(EpisodePlayerScreen(series: s, episodes: eps), const Locale('en'), scale));
  for (var pass = 0; pass < 3; pass++) {
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 700));
    });
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }
  if (hideControls) {
    await tester.tapAt(Offset(w / 2, h * 0.35));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  if (skipIntroSeq) {
    String pill() => '${find.text('Skip Intro').evaluate().length}';
    String rail() => '${find.byKey(const Key('rail_comment')).evaluate().length}';
    // The harness has already run six seconds of playback with no touch, so
    // this is the idle moment: does the overlay still sit over the video?
    print('PLAYER $tag afterIdle pill=${pill()} rail=${rail()}');
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens_audit/skip_${tag}_idle.png'));
    // One touch, and the chrome plus the pill come back.
    await tester.tapAt(Offset(w / 2, h * 0.45));
    await tester.pump(const Duration(milliseconds: 300));
    print('PLAYER $tag afterTouch pill=${pill()} rail=${rail()}');
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens_audit/skip_${tag}_touch.png'));
    // And it leaves again on its own while the video keeps playing.
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    print('PLAYER $tag secondIdle pill=${pill()} rail=${rail()}');
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens_audit/skip_${tag}_idle2.png'));
  }

  if (openComments) {
    await tester.tap(find.byKey(const Key('rail_comment')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    for (final t in const [
      'Comments',
      'No comments yet. Be the first.',
      'Write a comment',
      'Comment number 1, written on this episode.',
    ]) {
      final f = find.text(t);
      print('PLAYER $tag sheet "$t" n=${f.evaluate().length} ${_r(_rectOf(tester, f))}');
    }
  }

  if (openSettings) {
    // The settings sheet: the only way in is the rail's gear.
    await tester.tap(find.byIcon(Icons.settings_rounded).first);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  print('PLAYER $tag screen=${w.toInt()}x${h.toInt()} tutorial=$tutorial '
      'failCreate=$failCreate hideControls=$hideControls');
  // Cleared so a layout overflow does not stop the frame from being written:
  // the stripes are the evidence for a sheet that does not scroll.
  print('PLAYER $tag exception=${tester.takeException()}');
  for (final k in ['rail_like', 'rail_comment']) {
    print('PLAYER $tag $k=${_r(_rectOf(tester, find.byKey(Key(k))))}');
  }
  print('PLAYER $tag cfgCaptions=${AppConfigService.instance.feature('captions')} '
      'captionsEnabled=${AppConfigService.instance.captionsEnabled} '
      'ccIcons=${find.byIcon(Icons.closed_caption_rounded).evaluate().length} '
      'railButtons=${find.byType(Icon).evaluate().length}');
  for (final ic in [Icons.closed_caption_rounded, Icons.list_rounded, Icons.translate_rounded, Icons.share_rounded, Icons.settings_rounded, Icons.skip_next_rounded, Icons.favorite_border_rounded, Icons.mode_comment_outlined, Icons.favorite_rounded, Icons.comment_rounded]) {
    final n = find.byIcon(ic).evaluate().length;
    if (n == 0) continue;
    print('PLAYER $tag ICON ${ic.codePoint} n=$n ${_r(_rectOf(tester, find.byIcon(ic)))}');
  }
  {
    final anc = find
        .ancestor(
            of: find.byIcon(Icons.closed_caption_rounded),
            matching: find.byType(Column))
        .evaluate();
    if (anc.isNotEmpty) {
      final col = anc.first.widget as Column;
      print('PLAYER $tag RAILCHILDREN ${col.children.length}');
      for (var i = 0; i < col.children.length; i++) {
        final ch = col.children[i];
        final r = find.byWidget(ch).evaluate();
        print('PLAYER $tag RAILKID $i ${ch.runtimeType} '
            '${r.isEmpty ? 'no-rect' : _r(_rectOf(tester, find.byWidget(ch)))}');
      }
    }
  }
  print('PLAYER $tag progressBar=${_r(_rectOf(tester, find.byType(ChapterProgressBar)))}');
  final texts = <String>[];
  for (final e in find.byType(Text).evaluate()) {
    final t = e.widget as Text;
    final d = t.data ?? '';
    final b = e.renderObject;
    if (b is! RenderBox || !b.hasSize || !b.attached) continue;
    final o = b.localToGlobal(Offset.zero);
    if (o.dy + b.size.height < 0 || o.dy > h) continue;
    texts.add('"${d.length > 30 ? '${d.substring(0, 30)}…' : d}" '
        'x${o.dx.toStringAsFixed(1)} y${o.dy.toStringAsFixed(1)} '
        '${b.size.width.toStringAsFixed(1)}x${b.size.height.toStringAsFixed(1)} '
        'sp=${t.style?.fontSize?.toStringAsFixed(2)}');
  }
  print('PLAYER $tag texts=${texts.length}');
  for (final t in texts.take(26)) {
    print('PLAYER $tag T $t');
  }
  if (scale > 1.0 && !locked) {
    // The chrome hides itself; one touch brings the rail back.
    await tester.tapAt(Offset(w / 2, h * 0.45));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    final settings = find.text('Settings');
    print('PLAYER $tag settings=${settings.evaluate().length} '
        'rect=${settings.evaluate().isEmpty ? 'none' : _r(tester.getRect(settings.first))}');
  }
  if (openEpisodes) {
    // The chrome hides itself: one touch brings the rail back.
    await tester.tapAt(Offset(w / 2, h * 0.45));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    final trigger = find.byIcon(Icons.list_rounded);
    print('SHEET $tag trigger=${trigger.evaluate().length}');
    if (trigger.evaluate().isNotEmpty) {
      await tester.tap(trigger.first);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      final rows = <String, int>{};
      var cells = 0;
      for (final e in find.byType(Text).evaluate()) {
        final t = e.widget as Text;
        final data = t.data ?? '';
        if (data.isEmpty || int.tryParse(data) == null) continue;
        final r = tester.getRect(find.byWidget(t));
        if (r.top < 100) continue;
        cells++;
        rows['${r.top.round()}'] = (rows['${r.top.round()}'] ?? 0) + 1;
        if (cells <= 3) {
          print('SHEET $tag cell "$data" x${r.left.toStringAsFixed(1)}..${r.right.toStringAsFixed(1)} '
              'y${r.top.toStringAsFixed(1)}..${r.bottom.toStringAsFixed(1)}');
        }
      }
      print('SHEET $tag cells=$cells rows=${rows.length} perRow=${rows.values.toList()} '
          'exception=${tester.takeException()}');
      await expectLater(find.byType(MaterialApp),
          matchesGoldenFile('goldens_audit/episodes_sheet_$tag.png'));
    }
  }
  if (locked) {
    String rect(Finder f, String name) {
      if (f.evaluate().isEmpty) return 'LOCK $tag $name missing';
      final r = tester.getRect(f.first);
      return 'LOCK $tag $name x${r.left.toStringAsFixed(1)}..${r.right.toStringAsFixed(1)} '
          'y${r.top.toStringAsFixed(1)}..${r.bottom.toStringAsFixed(1)} '
          '(${r.width.toStringAsFixed(1)}x${r.height.toStringAsFixed(1)})';
    }

    print(rect(find.text('VIP'), 'vip-label'));
    print(rect(find.text('Back'), 'back'));
    print('LOCK $tag vipCard=${find.text('VIP').evaluate().length} '
        'back=${find.text('Back').evaluate().length} '
        'freeLine=${find.textContaining('Free').evaluate().length} '
        'exception=${tester.takeException()}');
  }
  await expectLater(find.byType(MaterialApp),
      matchesGoldenFile('goldens_audit/player_$tag.png'));
  // Drain: the player queues a watch checkpoint over the network, and a timer
  // left pending fails the test after the tree is gone.
  await tester.pumpWidget(const SizedBox.shrink());
  for (var i = 0; i < 10; i++) {
    await tester.runAsync(() async =>
        Future<void>.delayed(const Duration(milliseconds: 120)));
    await tester.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await _loadFonts();
    await MockApi.instance.ensureLoaded();
    FallbackAdapter.baseOverride = '';
  });

  testWidgets('p320', (tester) async {
    await _run(tester, '320', 320, 640);
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('p320_200', (tester) async {
    await _run(tester, '320_200', 320, 568, scale: 2.0);
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('p412', (tester) async {
    await _run(tester, '412', 412, 824);
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('p320_hidden', (tester) async {
    await _run(tester, '320_hidden', 320, 640, hideControls: true);
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('p320_tutorial', (tester) async {
    await _run(tester, '320_tutorial', 320, 640, tutorial: true);
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('p320_loadfail', (tester) async {
    await _run(tester, '320_loadfail', 320, 640, failCreate: true);
  }, timeout: const Timeout(Duration(seconds: 120)));

  // Item 36: first run (tutorial not yet seen) AND the stream fails, which is
  // the pair of conditions that put the gestures tutorial on top of the
  // failure overlay.
  testWidgets('skip_intro_320', (tester) async {
    await _run(tester, 'skip_intro_320', 320, 640, skipIntroSeq: true);
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('lock_320', (tester) async {
    await _run(tester, 'lock_320', 320, 568, locked: true);
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('episodes_320', (tester) async {
    await _run(tester, '320', 320, 568, openEpisodes: true);
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('lock_320_200', (tester) async {
    await _run(tester, 'lock_320_200', 320, 568, locked: true, scale: 2.0);
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('lock_412', (tester) async {
    await _run(tester, 'lock_412', 412, 824, locked: true);
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('comments_320', (tester) async {
    await _run(tester, 'comments_320', 320, 640, openComments: true);
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('comments_320_with', (tester) async {
    await _run(tester, 'comments_320_with', 320, 640,
        openComments: true, seedComments: 2);
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('settings_320', (tester) async {
    await _run(tester, 'settings_320', 320, 640, openSettings: true);
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('settings_412', (tester) async {
    await _run(tester, 'settings_412', 412, 824, openSettings: true);
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('p320_tutfail', (tester) async {
    await _run(tester, '320_tutfail', 320, 640,
        tutorial: true, failCreate: true);
  }, timeout: const Timeout(Duration(seconds: 120)));
}
