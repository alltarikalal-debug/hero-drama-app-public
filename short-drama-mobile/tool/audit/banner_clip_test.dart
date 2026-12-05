// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/character/widgets/character_companion.dart';
import 'package:drama_now/presentation/character/widgets/pack_character.dart';
import 'package:drama_now/widgets/bubble_layer.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/services/character/pack_characters.dart';
import 'package:drama_now/theme/app_theme.dart';
import '../../test/fixtures/fonts/cjk_coverage.dart';
import '../../test/support/audit_shot.dart';

// The source clip is 12 frames in 1.5s, so 8 fps of real motion. Twelve
// frames a second samples it without inventing smoothness it does not have,
// and keeps the capture inside a harness's time budget.
// The clip itself is 12 frames in 1.5s: 8 fps is its own rate, so sampling at
// 8 invents nothing and is the cheapest honest capture.
const int kFps = 8;
const Duration kClipLength = Duration(seconds: 6);

Future<void> _loadFonts() async {
  const families = <String, List<String>>{
    'NotoSansSC': ['test/fixtures/fonts/CjkTestSubset.ttf'],
    'MaterialIcons': [
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
    ],
    'NotoColorEmoji': [
      '/home/sandbox/flutter/engine/src/flutter/txt/third_party/fonts/NotoColorEmoji.ttf'
    ],
    'Inter': [
      'assets/fonts/Inter-Regular.ttf',
      'assets/fonts/Inter-Medium.ttf',
      'assets/fonts/Inter-SemiBold.ttf',
      'assets/fonts/Inter-Bold.ttf',
      'assets/fonts/Inter-ExtraBold.ttf',
      'assets/fonts/Inter-Black.ttf',
    ],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final f in e.value) {
      final bytes = File(f).readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }
}

void _requireGlyphs(String text) {
  final missing = <int>[];
  for (final r in text.runes) {
    if (r < 0x3000) continue;
    if (!cjkCoverage.contains(r)) missing.add(r);
  }
  if (missing.isNotEmpty) {
    throw StateError('CJK face is missing '
        '${missing.map((c) => 'U+${c.toRadixString(16).toUpperCase()}').join(', ')}');
  }
}

Widget _app(Widget Function() child, Locale locale, {bool still = false}) {
  final base = AppTheme.darkTheme;
  return ProviderScope(
    child: MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => UserProvider()),
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ChangeNotifierProvider(create: (_) => CharacterService()),
        ChangeNotifierProvider(create: (_) => AccessoryService()),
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
            textTheme: base.textTheme.apply(
                fontFamily: 'Inter',
                fontFamilyFallback: ['NotoSansSC', 'NotoColorEmoji']),
            primaryTextTheme: base.primaryTextTheme.apply(
                fontFamily: 'Inter',
                fontFamilyFallback: ['NotoSansSC', 'NotoColorEmoji']),
          ),
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: still),
            child: app!,
          ),
          home: Scaffold(
              backgroundColor: const Color(0xFF0E1016),
              body: RepaintBoundary(key: kBoundary, child: child())),
        ),
      ),
    ),
  );
}

/// The Home card as discover_content mounts it, with the row under it so the
/// frame is a screen and not a card floating on black.
Widget _page(BuildContext context) {
  // The height the QA gallery mounts the greeting state at, which is the card
  // as it appears on Home: 140, not the bubble-derived figure.
  // At 320x568 the bubble-derived figure is 188, taller than the 140 the QA
  // gallery mounts the greeting state at, so the card keeps its own 140.0.
  return ListView(
    children: [
      const SizedBox(height: 8),
      CharacterBanner(pose: 'greeting', bubbleSlot: true, height: 140),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Container(
          height: 48,
          decoration: BoxDecoration(
            color: const Color(0xFF2F6BD8),
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: const Text('立即播放',
              style: TextStyle(
                  color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
        ),
      ),
      const SizedBox(height: 4),
      Container(
        height: 44,
        margin: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: const Color(0xFF1A1E28),
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.center,
        child: const Text('竞技场 · 查看你的排名',
            style: TextStyle(color: Colors.white70, fontSize: 13)),
      ),
    ],
  );
}

/// The card and the row under it, not the whole screen: encoding a full
/// 320x568 frame per capture is what put this harness over its time budget.
const Rect kCapture = Rect.fromLTWH(0, 0, 320, 236);

/// The card's own boundary. Capturing the view's layer stalls once an animated
/// WebP is running (the first capture lands, every later one never completes),
/// so the frame is taken from a RepaintBoundary instead, which is the path the
/// golden tests use.
final GlobalKey kBoundary = GlobalKey();

Future<Uint8List> _raw(WidgetTester tester) async {
  final boundary =
      kBoundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final out = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return bytes!.buffer.asUint8List();
  });
  return out!;
}

void _report(WidgetTester tester, String tag) {
  final card = find.byType(CharacterBanner);
  final figure = find.byType(PackCharacterView);
  final cardRect = tester.getRect(card);
  print('CARD $tag card ${cardRect.width.toStringAsFixed(1)}x'
      '${cardRect.height.toStringAsFixed(1)} at ${cardRect.left.toStringAsFixed(1)},'
      '${cardRect.top.toStringAsFixed(1)}');
  if (figure.evaluate().isEmpty) {
    print('CARD $tag NO FIGURE');
    return;
  }
  final fr = tester.getRect(figure);
  print('CARD $tag figure ${fr.width.toStringAsFixed(1)}x'
      '${fr.height.toStringAsFixed(1)} at ${fr.left.toStringAsFixed(1)},'
      '${fr.top.toStringAsFixed(1)}  aspect=${(fr.width / fr.height).toStringAsFixed(3)}'
      '  taller_than_wide=${fr.height > fr.width}'
      '  card_fraction_w=${(fr.width / cardRect.width).toStringAsFixed(3)}');
  // The clip is 240x360: the box it would need at this height, aspect kept.
  final clipW = fr.height * 240 / 360;
  print('CARD $tag clip_at_figure_height ${clipW.toStringAsFixed(1)}x'
      '${fr.height.toStringAsFixed(1)} fits_in_column='
      '${clipW <= cardRect.width * 0.88}');
  for (final e in find.byType(Image).evaluate()) {
    final b = e.renderObject as RenderBox?;
    if (b == null || !b.hasSize) continue;
    final o = b.localToGlobal(Offset.zero);
    print('CARD $tag image ${b.size.width.toStringAsFixed(1)}x'
        '${b.size.height.toStringAsFixed(1)} at ${o.dx.toStringAsFixed(1)},'
        '${o.dy.toStringAsFixed(1)}');
  }
}

Future<void> _run(WidgetTester tester, Size size, String tag,
    {bool still = false, bool capture = false}) async {
  // A chosen cast entry so the card takes the companion branch at all, and the
  // QA override so the pack draws blaze rather than the shipping default.
  SharedPreferences.setMockInitialValues(
      <String, Object>{'character_choice_v1': 'shenyue'});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  _requireGlyphs('立即播放');
  _requireGlyphs('竞技场 · 查看你的排名');
  PackCharacters.qaOverride = 'blaze';
  await tester.pumpWidget(_app(() => Builder(builder: _page), const Locale('zh'),
      still: still));
  await _raw(tester);
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (i % 10 == 0) await _raw(tester);
  }
  print('CARD $tag exception=${tester.takeException()} '
      'packEnabled=${PackCharacters.enabled} active=${PackCharacters.activeId}');
  _report(tester, tag);
  await writeAuditFrame(tester, '/tmp/audit/banner_$tag.png');
  if (!capture) {
    await tester.pumpWidget(const SizedBox.shrink());
    return;
  }
  final frames = kFps * kClipLength.inSeconds;
  final sink = BytesBuilder(copy: false);
  final clock = Stopwatch()..start();
  for (var i = 0; i < frames; i++) {
    if (i % 8 == 0) print('CARD $tag frame $i at ${clock.elapsedMilliseconds} ms');
    await tester.pump(const Duration(milliseconds: 50));
    sink.add(await _raw(tester));
  }
  File('/tmp/audit/banner_clip_$tag.raw').writeAsBytesSync(sink.takeBytes());
  print('CARD $tag clip frames=$frames fps=$kFps size='
      '${kCapture.width.toInt()}x${kCapture.height.toInt()}');
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await _loadFonts();
  });

  testWidgets('banner_320', (tester) async {
    await _run(tester, const Size(320, 568), '320');
  }, timeout: const Timeout(Duration(seconds: 40)));

  testWidgets('banner_412', (tester) async {
    await _run(tester, const Size(412, 732), '412');
  }, timeout: const Timeout(Duration(seconds: 40)));

  testWidgets('banner_clip_320', (tester) async {
    await _run(tester, const Size(320, 330), 'clip320', capture: true);
  }, timeout: const Timeout(Duration(seconds: 85)));

  testWidgets('banner_clip_320_still', (tester) async {
    await _run(tester, const Size(320, 330), 'clip320still',
        still: true, capture: true);
  }, timeout: const Timeout(Duration(seconds: 85)));
}
