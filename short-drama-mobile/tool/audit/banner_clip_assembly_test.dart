// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:io';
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

import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/core/zt.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/character/widgets/character_companion.dart';
import 'package:drama_now/presentation/character/widgets/pack_character.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/services/character/pack_characters.dart';
import 'package:drama_now/theme/app_theme.dart';
import '../../test/fixtures/fonts/cjk_coverage.dart';

/// An assembled clip of the companion card with blaze's twelve clip frames
/// painted into the figure's own box on a real card render.
///
/// This is not a screen recording, and it is not meant to look like one. The
/// test binding will not complete a capture while an animated WebP is running:
/// the first frame encodes and every capture after it stalls until the test
/// times out. So the card is rendered with motion disabled (which draws the
/// still, frame 0 of the same clip in the same framing), the twelve frames are
/// decoded from the asset in the harness, and each one is painted over the
/// figure's measured rect and captured. The card, its gradient, its type and
/// the figure's geometry are the app's; only the twelve frame images come from
/// the decoder rather than from the app's own ticker.
const int kSourceFps = 8;
const int kLoops = 4; // 1.5s clip played four times: six seconds.
const int kHold = 3; // each source frame held three times at 24 fps.
const Rect kCapture = Rect.fromLTWH(0, 0, 320, 236);
final GlobalKey kBoundary = GlobalKey();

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

/// Decode every frame of the clip straight from the asset bytes.
Future<List<ui.Image>> _decodeClip(WidgetTester tester, String asset) async {
  final data = await rootBundle.load(asset);
  final frames = <ui.Image>[];
  final out = await tester.runAsync(() async {
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    for (var i = 0; i < codec.frameCount; i++) {
      final f = await codec.getNextFrame();
      frames.add(f.image);
    }
    return codec.frameCount;
  });
  print('ASSEMBLY decoded $out frames from $asset');
  return frames;
}

Widget _card(Widget frame) => RepaintBoundary(
      key: kBoundary,
      child: frame,
    );

Widget _page({ui.Image? overlay, Rect? rect}) {
  final card = CharacterBanner(
      pose: 'greeting', bubbleSlot: true, height: 140);
  final base = ListView(
    children: [
      const SizedBox(height: 8),
      card,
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
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700)),
        ),
      ),
    ],
  );
  if (overlay == null || rect == null) return _card(base);
  return _card(Stack(children: [
    base,
    Positioned(
      left: rect.left,
      top: rect.top,
      width: rect.width,
      height: rect.height,
      child: IgnorePointer(
        child: RawImage(image: overlay, fit: BoxFit.fill),
      ),
    ),
  ]));
}

Widget _app(Widget page, Locale locale) {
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
            // Motion off so the card draws the still; the frame images come
            // from the decoder, not from the app's ticker.
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: app!,
          ),
          home: Scaffold(
              backgroundColor: const Color(0xFF0E1016), body: page),
        ),
      ),
    ),
  );
}

Future<Uint8List> _raw() async {
  final boundary =
      kBoundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 1);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return bytes!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await _loadFonts();
  });

  testWidgets('assemble_320', (tester) async {
    SharedPreferences.setMockInitialValues(
        <String, Object>{'character_choice_v1': 'shenyue'});
    tester.view.physicalSize = const Size(320, 330);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    _requireGlyphs('立即播放');
    // The card as it reads in a Chinese build: the chip and the strings follow
    // ZT, which the app sets once from the locale.
    ZT.code = 'zh';
    PackCharacters.qaOverride = 'blaze';
    // The pack is on, and the greeting moment draws the character: this pass
    // exists only to measure the box the clip has to fill.
    HeroConfig.apply({
      'characters': {
        'pack': {'enabled': true}
      }
    });
    final clip = await _decodeClip(
        tester, 'assets/characters/pack/blaze/idle.webp');

    // Phase one: the card alone, to read the figure's own box.
    await tester.pumpWidget(_app(_page(), const Locale('zh')));
    await tester.pump(const Duration(milliseconds: 300));
    final fig = tester.getRect(find.byType(PackCharacterView));
    print('ASSEMBLY card=${tester.getRect(find.byType(CharacterBanner))} '
        'figure=${fig.width.toStringAsFixed(1)}x${fig.height.toStringAsFixed(1)} '
        'at ${fig.left.toStringAsFixed(1)},${fig.top.toStringAsFixed(1)}');

    // Phase two: the greeting moment switched off, which the pack already
    // supports and which draws no character while keeping the card's layout,
    // so the frames paint into an empty column instead of over the still.
    HeroConfig.apply({
      'characters': {
        'pack': {
          'enabled': true,
          'moments': {'greeting': false}
        }
      }
    });
    final sink = BytesBuilder(copy: false);
    for (var loop = 0; loop < kLoops; loop++) {
      for (var i = 0; i < clip.length; i++) {
        for (var h = 0; h < kHold; h++) {
          await tester.pumpWidget(
              _app(_page(overlay: clip[i], rect: fig), const Locale('zh')));
          await tester.pump(const Duration(milliseconds: 16));
          sink.add(await tester.runAsync(_raw) ?? Uint8List(0));
        }
      }
    }
    File('/tmp/audit/banner_assembly_320.raw').writeAsBytesSync(sink.takeBytes());
    print('ASSEMBLY wrote /tmp/audit/banner_assembly_320.raw '
        'frames=${clip.length * kLoops * kHold} fps=${kSourceFps * kHold} '
        'size=${kCapture.width.toInt()}x${kCapture.height.toInt()}');
    await tester.pumpWidget(const SizedBox.shrink());
  }, timeout: const Timeout(Duration(seconds: 120)));
}
